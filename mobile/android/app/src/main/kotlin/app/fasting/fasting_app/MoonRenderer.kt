package app.fasting.fasting_app

import android.app.ActivityManager
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BitmapRegionDecoder
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.Typeface
import android.opengl.EGL14
import android.opengl.EGLConfig
import android.opengl.EGLContext
import android.opengl.EGLDisplay
import android.opengl.EGLSurface
import android.opengl.GLES30
import android.opengl.GLUtils
import android.os.Build
import android.util.Log
import android.view.Surface
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.acos
import kotlin.math.ceil
import kotlin.math.cos
import kotlin.math.floor
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin
import kotlin.math.sqrt

/// One picture of the wallpaper: where the ball is (pixels, y down), how it is lit and what is behind it.
internal class MoonFrame {
    var w = 0
    var h = 0
    var cx = 0f
    var cy = 0f
    var r = 1f
    var libX = 0f
    var libY = 0f
    /// 0 none of the ball lit, 1 all of it.
    var p = 1.0
    /// 1 the Moon, 0 the Sun, between the two while one turns into the other.
    var moon = 1f
    var time = 0f
    var glow = 0f
    var halo = 0f
    val sky0 = FloatArray(3)
    val sky1 = FloatArray(3)
    var stars = 1f
    var dp = 1f
    var dim = 1f
    val shoot = FloatArray(4)
    var earth = .7f
    /// The Moon's words and, at home the first three times, the line about the double tap under them: how clear each
    /// is (0 none, 1 all there), where the middle of each stands (pixels, y down), and their colour.
    var sayLock = 0f
    var sayHome = 0f
    var lockX = 0f
    var lockY = 0f
    var homeX = 0f
    var homeY = 0f
    val ink = FloatArray(3)
    /// How much firmer than on the dark Moon the letters stand (1 = as drawn): on the Sun they need it.
    var firm = 1f
}

/// Draws the wallpaper with OpenGL ES 3 (res/raw/moon_wall.frag): the app's close-up, with the same maps of the Moon and
/// the Sun as the app (the Flutter pictures inside the app's package, NASA's maps). Every call is made on the thread that
/// owns the GL context. Only the near side of each map is loaded, and only the maps the sky needs now.
internal class MoonRenderer(private val ctx: Context) {
    private var prog = 0
    private val u = HashMap<String, Int>()
    private val tex = IntArray(3)
    private val have = BooleanArray(3)
    // the waiting Moon's words, drawn over the picture: a small program of their own and one picture for each form
    private var say = 0
    private val su = HashMap<String, Int>()
    private val sayTex = IntArray(2)
    private val sayW = IntArray(2)
    private val sayH = IntArray(2)
    private var crop0 = 0f
    private var cropK = 1f
    private var aniso = false
    private var maxTex = 2048

    /// Compiles the shader. False when this phone cannot run it.
    fun start(): Boolean {
        val fsSrc = try {
            ctx.resources.openRawResource(R.raw.moon_wall).bufferedReader().use { it.readText() }
        } catch (e: Exception) {
            return false
        }
        val vs = shader(GLES30.GL_VERTEX_SHADER, "#version 300 es\nin vec2 aPos;\nvoid main(){gl_Position=vec4(aPos,0.,1.);}")
        val fs = shader(GLES30.GL_FRAGMENT_SHADER, fsSrc)
        if (vs == 0 || fs == 0) return false
        prog = GLES30.glCreateProgram()
        GLES30.glAttachShader(prog, vs)
        GLES30.glAttachShader(prog, fs)
        GLES30.glBindAttribLocation(prog, 0, "aPos")
        GLES30.glLinkProgram(prog)
        val ok = IntArray(1)
        GLES30.glGetProgramiv(prog, GLES30.GL_LINK_STATUS, ok, 0)
        if (ok[0] == 0) {
            Log.w(TAG, "link: " + GLES30.glGetProgramInfoLog(prog))
            return false
        }
        GLES30.glUseProgram(prog)
        val quad = ByteBuffer.allocateDirect(32).order(ByteOrder.nativeOrder()).asFloatBuffer()
        quad.put(floatArrayOf(-1f, -1f, 1f, -1f, -1f, 1f, 1f, 1f)).position(0)
        val buf = IntArray(1)
        GLES30.glGenBuffers(1, buf, 0)
        GLES30.glBindBuffer(GLES30.GL_ARRAY_BUFFER, buf[0])
        GLES30.glBufferData(GLES30.GL_ARRAY_BUFFER, 32, quad, GLES30.GL_STATIC_DRAW)
        GLES30.glEnableVertexAttribArray(0)
        GLES30.glVertexAttribPointer(0, 2, GLES30.GL_FLOAT, false, 0, 0)
        for (n in NAMES) u[n] = GLES30.glGetUniformLocation(prog, n)
        aniso = (GLES30.glGetString(GLES30.GL_EXTENSIONS) ?: "").contains("GL_EXT_texture_filter_anisotropic")
        val m = IntArray(1)
        GLES30.glGetIntegerv(GLES30.GL_MAX_TEXTURE_SIZE, m, 0)
        maxTex = max(m[0], 2048)
        GLES30.glGenTextures(3, tex, 0)
        // until a map is in, its place holds one grey point, so a picture is never read from nothing
        for (i in 0..2) {
            GLES30.glActiveTexture(GLES30.GL_TEXTURE0 + i)
            GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, tex[i])
            blank()
        }
        GLES30.glUniform1i(u["uAlb"]!!, 0)
        GLES30.glUniform1i(u["uRel"]!!, 1)
        GLES30.glUniform1i(u["uSun"]!!, 2)
        GLES30.glDisable(GLES30.GL_BLEND)
        GLES30.glDisable(GLES30.GL_DEPTH_TEST)
        startWords()
        GLES30.glUseProgram(prog)
        return true
    }

    /// The words' own small program: a picture of them laid over the sky where [MoonFrame] says. A phone that cannot
    /// build it shows the Moon without words.
    private fun startWords() {
        val vs = shader(
            GLES30.GL_VERTEX_SHADER,
            "#version 300 es\nin vec2 aPos;uniform vec4 uRect;uniform vec2 uSize;out vec2 vUv;\n" +
                "void main(){vec2 t=vec2(aPos.x*.5+.5,.5-aPos.y*.5);vUv=t;vec2 p=mix(uRect.xy,uRect.zw,t);" +
                "gl_Position=vec4(p.x/uSize.x*2.-1.,1.-p.y/uSize.y*2.,0.,1.);}",
        )
        val fs = shader(
            GLES30.GL_FRAGMENT_SHADER,
            "#version 300 es\nprecision mediump float;in vec2 vUv;uniform sampler2D uTex;uniform vec4 uInk;uniform float uFirm;out vec4 o;\n" +
                "void main(){float a=min(texture(uTex,vUv).a*uFirm,1.)*uInk.a;o=vec4(uInk.rgb*a,a);}",
        )
        if (vs == 0 || fs == 0) return
        val p = GLES30.glCreateProgram()
        GLES30.glAttachShader(p, vs)
        GLES30.glAttachShader(p, fs)
        GLES30.glBindAttribLocation(p, 0, "aPos")
        GLES30.glLinkProgram(p)
        val ok = IntArray(1)
        GLES30.glGetProgramiv(p, GLES30.GL_LINK_STATUS, ok, 0)
        if (ok[0] == 0) {
            Log.w(TAG, "words: " + GLES30.glGetProgramInfoLog(p))
            return
        }
        say = p
        for (n in arrayOf("uRect", "uSize", "uTex", "uInk", "uFirm")) su[n] = GLES30.glGetUniformLocation(p, n)
        GLES30.glGenTextures(2, sayTex, 0)
        GLES30.glUseProgram(p)
        GLES30.glUniform1i(su["uTex"]!!, 3)
    }

    /// Takes the words' two pictures (the words, and the home screen's line about the double tap), or none: the Moon
    /// has nothing to say.
    fun words(lock: Bitmap?, home: Bitmap?) {
        val both = arrayOf(lock, home)
        for (i in 0..1) {
            val b = both[i]
            sayW[i] = 0
            sayH[i] = 0
            if (b == null || say == 0) {
                b?.recycle()
                continue
            }
            GLES30.glActiveTexture(GLES30.GL_TEXTURE3)
            GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, sayTex[i])
            GLUtils.texImage2D(GLES30.GL_TEXTURE_2D, 0, b, 0)
            GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_MIN_FILTER, GLES30.GL_LINEAR)
            GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_MAG_FILTER, GLES30.GL_LINEAR)
            GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_WRAP_S, GLES30.GL_CLAMP_TO_EDGE)
            GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_WRAP_T, GLES30.GL_CLAMP_TO_EDGE)
            sayW[i] = b.width
            sayH[i] = b.height
            b.recycle()
        }
    }

    /// One form of the words, its middle at ([x], [y]), on whole pixels so the letters stay sharp.
    private fun drawWords(f: MoonFrame, i: Int, x: Float, y: Float, a: Float) {
        if (say == 0 || sayW[i] == 0 || a < .004f) return
        val x0 = Math.round(x - sayW[i] / 2f).toFloat()
        val y0 = Math.round(y - sayH[i] / 2f).toFloat()
        GLES30.glUseProgram(say)
        GLES30.glEnable(GLES30.GL_BLEND)
        GLES30.glBlendFunc(GLES30.GL_ONE, GLES30.GL_ONE_MINUS_SRC_ALPHA)
        GLES30.glActiveTexture(GLES30.GL_TEXTURE3)
        GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, sayTex[i])
        GLES30.glUniform2f(su["uSize"]!!, f.w.toFloat(), f.h.toFloat())
        GLES30.glUniform4f(su["uRect"]!!, x0, y0, x0 + sayW[i], y0 + sayH[i])
        GLES30.glUniform4f(su["uInk"]!!, f.ink[0], f.ink[1], f.ink[2], a.coerceIn(0f, 1f))
        GLES30.glUniform1f(su["uFirm"]!!, f.firm)
        GLES30.glDrawArrays(GLES30.GL_TRIANGLE_STRIP, 0, 4)
        GLES30.glDisable(GLES30.GL_BLEND)
        GLES30.glUseProgram(prog)
    }

    /// Has the Moon's maps in memory when [moon], the Sun's when [sun], and lets go of the ones not asked for.
    fun need(moon: Boolean, sun: Boolean) {
        val want = booleanArrayOf(moon, moon, sun)
        for (i in 0..2) {
            if (want[i] == have[i]) continue
            GLES30.glActiveTexture(GLES30.GL_TEXTURE0 + i)
            GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, tex[i])
            if (want[i]) load(FILES[i]) else blank()
            have[i] = want[i]
        }
    }

    fun has(moon: Boolean, sun: Boolean): Boolean = (!moon || (have[0] && have[1])) && (!sun || have[2])

    private fun blank() {
        val one = ByteBuffer.allocateDirect(4).put(byteArrayOf(127, 127, 127, -1))
        one.position(0)
        GLES30.glTexImage2D(GLES30.GL_TEXTURE_2D, 0, GLES30.GL_RGBA, 1, 1, 0, GLES30.GL_RGBA, GLES30.GL_UNSIGNED_BYTE, one)
        GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_MIN_FILTER, GLES30.GL_NEAREST)
        GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_MAG_FILTER, GLES30.GL_NEAREST)
    }

    /// The near side of one map: the middle six tenths of its width, which is all the wallpaper's slow sway can show.
    private fun load(name: String) {
        var bmp: Bitmap? = null
        try {
            ctx.assets.open("flutter_assets/assets/$name").use { ins ->
                val dec = if (Build.VERSION.SDK_INT >= 31) {
                    BitmapRegionDecoder.newInstance(ins)
                } else {
                    @Suppress("DEPRECATION")
                    BitmapRegionDecoder.newInstance(ins, false)
                }
                if (dec != null) {
                    val w = dec.width
                    val h = dec.height
                    val x0 = floor(w * NEAR0).toInt()
                    val x1 = ceil(w * NEAR1).toInt()
                    crop0 = x0.toFloat() / w
                    cropK = w.toFloat() / (x1 - x0)
                    // half the points on a phone with little memory, or where the map would be more than the chip takes
                    var sample = if (small()) 2 else 1
                    while ((x1 - x0) / sample > maxTex || h / sample > maxTex) sample *= 2
                    val o = BitmapFactory.Options().apply {
                        inSampleSize = sample
                        inPreferredConfig = Bitmap.Config.ARGB_8888
                    }
                    bmp = dec.decodeRegion(Rect(x0, 0, x1, h), o)
                    dec.recycle()
                }
            }
        } catch (e: Throwable) {
            // no picture, or no room for it: the ball stays grey and the next sky tries again
            Log.w(TAG, "map $name: $e")
        }
        val b = bmp
        if (b == null) {
            blank()
            return
        }
        GLUtils.texImage2D(GLES30.GL_TEXTURE_2D, 0, b, 0)
        b.recycle()
        GLES30.glGenerateMipmap(GLES30.GL_TEXTURE_2D)
        GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_MIN_FILTER, GLES30.GL_LINEAR_MIPMAP_LINEAR)
        GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_MAG_FILTER, GLES30.GL_LINEAR)
        GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_WRAP_S, GLES30.GL_CLAMP_TO_EDGE)
        GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_WRAP_T, GLES30.GL_CLAMP_TO_EDGE)
        if (aniso) GLES30.glTexParameterf(GLES30.GL_TEXTURE_2D, 0x84FE /* TEXTURE_MAX_ANISOTROPY_EXT */, 4f)
    }

    private fun small(): Boolean {
        val am = ctx.getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager ?: return true
        return am.isLowRamDevice || am.memoryClass < 192
    }

    fun draw(f: MoonFrame) {
        GLES30.glViewport(0, 0, f.w, f.h)
        GLES30.glUniform2f(u["uSize"]!!, f.w.toFloat(), f.h.toFloat())
        GLES30.glUniform2f(u["uC"]!!, f.cx, f.cy)
        GLES30.glUniform1f(u["uR"]!!, f.r)
        GLES30.glUniform2f(u["uLib"]!!, f.libX, f.libY)
        GLES30.glUniform1f(u["uMoon"]!!, f.moon)
        GLES30.glUniform1f(u["uTime"]!!, f.time)
        GLES30.glUniform1f(u["uGlow"]!!, f.glow)
        GLES30.glUniform1f(u["uHalo"]!!, f.halo)
        val l = light(f.p)
        GLES30.glUniform3f(u["uL"]!!, l[0], l[1], l[2])
        GLES30.glUniform3f(u["uSky0"]!!, f.sky0[0], f.sky0[1], f.sky0[2])
        GLES30.glUniform3f(u["uSky1"]!!, f.sky1[0], f.sky1[1], f.sky1[2])
        GLES30.glUniform1f(u["uStars"]!!, f.stars)
        GLES30.glUniform1f(u["uDp"]!!, f.dp)
        GLES30.glUniform1f(u["uDim"]!!, f.dim)
        GLES30.glUniform4f(u["uShoot"]!!, f.shoot[0], f.shoot[1], f.shoot[2], f.shoot[3])
        GLES30.glUniform1f(u["uEarth"]!!, f.earth)
        GLES30.glUniform2f(u["uCrop"]!!, crop0, cropK)
        GLES30.glDrawArrays(GLES30.GL_TRIANGLE_STRIP, 0, 4)
        // the wake's dimming takes the words with it
        drawWords(f, 0, f.lockX, f.lockY, f.sayLock * f.dim)
        drawWords(f, 1, f.homeX, f.homeY, f.sayHome * f.dim)
    }

    private fun shader(type: Int, src: String): Int {
        val s = GLES30.glCreateShader(type)
        GLES30.glShaderSource(s, src)
        GLES30.glCompileShader(s)
        val ok = IntArray(1)
        GLES30.glGetShaderiv(s, GLES30.GL_COMPILE_STATUS, ok, 0)
        if (ok[0] == 0) {
            Log.w(TAG, "shader: " + GLES30.glGetShaderInfoLog(s))
            return 0
        }
        return s
    }

    companion object {
        private const val TAG = "MoonWallpaper"
        private const val NEAR0 = .2
        private const val NEAR1 = .8
        private val FILES = arrayOf("moon_albedo_hi.jpg", "moon_relief_hi.jpg", "sun_hi.jpg")
        private val NAMES = arrayOf(
            "uSize", "uC", "uR", "uLib", "uMoon", "uTime", "uGlow", "uHalo", "uL", "uSky0", "uSky1", "uStars", "uDp", "uDim",
            "uShoot", "uEarth", "uCrop", "uAlb", "uRel", "uSun",
        )

        /// The close-up's light (lib/ui/orb.dart, paintOrb): a real phase from the right, none of the ball lit at 0 and all
        /// of it at 1.
        fun light(p: Double): FloatArray {
            val ph = acos(1 - 2 * min(max(p, 0.0), 1.0))
            val sp = sin(ph)
            val x = sp * .985
            val y = .17 * sp
            val z = -cos(ph)
            val n = sqrt(x * x + y * y + z * z)
            return floatArrayOf((x / n).toFloat(), (y / n).toFloat(), (z / n).toFloat())
        }
    }
}

/// The Moon's words as a picture: the app's name small and spaced out, one line under it, and for the running fast a
/// third small line (the goal time), all centred,
/// white on nothing (the wallpaper gives them their colour). Instrument Sans, the app's own type, for Latin letters;
/// the phone's own font for Chinese, as in the app.
internal object MoonWords {
    fun make(ctx: Context, brand: String, line: String, dp: Float, small: Float, big: Float, gap: Float, foot: String? = null): Bitmap? {
        return try {
            val cjk = (brand + line + (foot ?: "")).any { it.code >= 0x2E80 }
            val top = if (cjk) brand else brand.uppercase(java.util.Locale.ROOT)
            val a = Paint(Paint.ANTI_ALIAS_FLAG or Paint.SUBPIXEL_TEXT_FLAG).apply {
                color = Color.WHITE
                alpha = 158
                // Chinese characters need a point more at this size than capitals do
                textSize = small * (if (cjk) 1.1f else 1f) * dp
                typeface = face(ctx, cjk, true)
                letterSpacing = .2f
                textAlign = Paint.Align.CENTER
            }
            val b = Paint(Paint.ANTI_ALIAS_FLAG or Paint.SUBPIXEL_TEXT_FLAG).apply {
                color = Color.WHITE
                alpha = 240
                textSize = big * dp
                typeface = face(ctx, cjk, false)
                letterSpacing = if (cjk) .04f else -.005f
                textAlign = Paint.Align.CENTER
            }
            // a third, small line under the big one (the running fast's goal time): the small type, plainly spaced
            val d = if (foot == null) null else Paint(a).apply {
                textSize = (small + 2) * dp
                typeface = face(ctx, cjk, false)
                letterSpacing = .02f
            }
            val ma = a.fontMetrics
            val mb = b.fontMetrics
            val md = d?.fontMetrics
            val pad = ceil(2 * dp)
            val wide = ceil(max(max(a.measureText(top), b.measureText(line)), d?.measureText(foot!!) ?: 0f)) + 2 * pad
            val baseA = pad - ma.ascent
            val baseB = baseA + ma.descent + gap * dp - mb.ascent
            val baseD = if (md == null) baseB else baseB + mb.descent + gap * dp - md.ascent
            val tall = if (md == null) baseB + mb.descent + pad else baseD + md.descent + pad
            val bmp = Bitmap.createBitmap(wide.toInt(), ceil(tall).toInt(), Bitmap.Config.ARGB_8888)
            val c = Canvas(bmp)
            c.drawText(top, wide / 2f, baseA, a)
            c.drawText(line, wide / 2f, baseB, b)
            if (d != null) c.drawText(foot!!, wide / 2f, baseD, d)
            bmp
        } catch (e: Throwable) {
            Log.w("MoonWallpaper", "words: $e")
            null
        }
    }

    /// One quiet line on its own (the one about the double tap at home), centred, white on nothing.
    fun one(ctx: Context, text: String, dp: Float, size: Float): Bitmap? {
        return try {
            val cjk = text.any { it.code >= 0x2E80 }
            val a = Paint(Paint.ANTI_ALIAS_FLAG or Paint.SUBPIXEL_TEXT_FLAG).apply {
                color = Color.WHITE
                alpha = 200
                textSize = size * (if (cjk) 1.05f else 1f) * dp
                typeface = face(ctx, cjk, false)
                letterSpacing = if (cjk) .04f else .01f
                textAlign = Paint.Align.CENTER
            }
            val m = a.fontMetrics
            val pad = ceil(2 * dp)
            val wide = ceil(a.measureText(text)) + 2 * pad
            val bmp = Bitmap.createBitmap(wide.toInt(), ceil(pad * 2 - m.ascent + m.descent).toInt(), Bitmap.Config.ARGB_8888)
            Canvas(bmp).drawText(text, wide / 2f, pad - m.ascent, a)
            bmp
        } catch (e: Throwable) {
            Log.w("MoonWallpaper", "words: $e")
            null
        }
    }

    private fun face(ctx: Context, cjk: Boolean, strong: Boolean): Typeface {
        if (!cjk) {
            try {
                return Typeface.createFromAsset(ctx.assets, "flutter_assets/assets/fonts/InstrumentSans-" + (if (strong) "SemiBold" else "Medium") + ".ttf")
            } catch (_: Exception) {
            }
        }
        return if (Build.VERSION.SDK_INT >= 28) Typeface.create(Typeface.DEFAULT, if (strong) 600 else 500, false) else Typeface.create("sans-serif-medium", Typeface.NORMAL)
    }
}

/// The GL context of the wallpaper and the window it draws into.
internal class MoonEgl {
    private var display: EGLDisplay = EGL14.EGL_NO_DISPLAY
    private var context: EGLContext = EGL14.EGL_NO_CONTEXT
    private var surface: EGLSurface = EGL14.EGL_NO_SURFACE
    private var config: EGLConfig? = null

    val ready: Boolean get() = context != EGL14.EGL_NO_CONTEXT
    val attached: Boolean get() = surface != EGL14.EGL_NO_SURFACE

    /// False on a phone without OpenGL ES 3.
    fun start(): Boolean {
        if (ready) return true
        display = EGL14.eglGetDisplay(EGL14.EGL_DEFAULT_DISPLAY)
        if (display == EGL14.EGL_NO_DISPLAY) return false
        val v = IntArray(2)
        if (!EGL14.eglInitialize(display, v, 0, v, 1)) return false
        val want = intArrayOf(
            EGL14.EGL_RENDERABLE_TYPE, 0x40 /* EGL_OPENGL_ES3_BIT */,
            EGL14.EGL_SURFACE_TYPE, EGL14.EGL_WINDOW_BIT,
            EGL14.EGL_RED_SIZE, 8, EGL14.EGL_GREEN_SIZE, 8, EGL14.EGL_BLUE_SIZE, 8,
            EGL14.EGL_NONE,
        )
        val got = arrayOfNulls<EGLConfig>(1)
        val n = IntArray(1)
        if (!EGL14.eglChooseConfig(display, want, 0, got, 0, 1, n, 0) || n[0] == 0) return false
        config = got[0]
        context = EGL14.eglCreateContext(display, config, EGL14.EGL_NO_CONTEXT, intArrayOf(EGL14.EGL_CONTEXT_CLIENT_VERSION, 3, EGL14.EGL_NONE), 0)
        return ready
    }

    fun attach(s: Surface): Boolean {
        detach()
        if (!ready || !s.isValid) return false
        surface = try {
            EGL14.eglCreateWindowSurface(display, config, s, intArrayOf(EGL14.EGL_NONE), 0)
        } catch (e: Exception) {
            EGL14.EGL_NO_SURFACE
        }
        if (!attached) return false
        if (!EGL14.eglMakeCurrent(display, surface, surface, context)) {
            detach()
            return false
        }
        return true
    }

    fun detach() {
        if (!attached) return
        EGL14.eglMakeCurrent(display, EGL14.EGL_NO_SURFACE, EGL14.EGL_NO_SURFACE, EGL14.EGL_NO_CONTEXT)
        EGL14.eglDestroySurface(display, surface)
        surface = EGL14.EGL_NO_SURFACE
    }

    fun swap(): Boolean = attached && EGL14.eglSwapBuffers(display, surface)

    /// The display itself is left alone: the app draws through the same one.
    fun stop() {
        detach()
        if (ready) EGL14.eglDestroyContext(display, context)
        context = EGL14.EGL_NO_CONTEXT
        EGL14.eglReleaseThread()
    }
}
