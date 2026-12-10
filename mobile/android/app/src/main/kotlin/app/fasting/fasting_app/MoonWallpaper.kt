package app.fasting.fasting_app

import android.app.KeyguardManager
import android.app.WallpaperManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.SharedPreferences
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.service.wallpaper.WallpaperService
import android.view.SurfaceHolder
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import kotlin.math.acos
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.sin
import kotlin.math.sqrt

/// The Moon wallpaper (Tengbo picked "C · Android live wallpaper" from pictures, 2026-12-11): the real Moon, or the Sun by
/// day, behind the lock screen and the home screen, lit as far as the fast has come, as in the app's close-up
/// (lib/ui/moon_closeup.dart). It runs without the app: the app hands it the fast's start and goal, how full the last fast
/// left the moon and until when, the language and the next sunrises and sunsets (lib/native/wallpaper.dart), and it works
/// out the light from the clock, once a minute while it shows. On the lock screen alone a small "Time left" sits low down.
/// The pictures are NASA's maps in the app's colours (tool/standby/render_discs.py).
class MoonWallpaper : WallpaperService() {
    override fun onCreateEngine(): Engine = MoonEngine()

    inner class MoonEngine : Engine(), SharedPreferences.OnSharedPreferenceChangeListener {
        private val main = Handler(Looper.getMainLooper())
        private var visible = false
        private var w = 0
        private var h = 0
        private var albedo: IntArray? = null
        private var albedoN = 0
        private var lit: Bitmap? = null
        private var litKey = ""
        private var sunBmp: Bitmap? = null
        private val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        private val text = Paint(Paint.ANTI_ALIAS_FLAG)
        private val tick = object : Runnable {
            override fun run() {
                draw()
                if (visible) main.postDelayed(this, 60_000)
            }
        }
        private val wake = object : BroadcastReceiver() {
            override fun onReceive(c: Context?, i: Intent?) = draw()
        }

        override fun onCreate(holder: SurfaceHolder) {
            super.onCreate(holder)
            prefs(this@MoonWallpaper).registerOnSharedPreferenceChangeListener(this)
            val f = IntentFilter().apply {
                addAction(Intent.ACTION_USER_PRESENT)
                addAction(Intent.ACTION_SCREEN_ON)
                addAction(Intent.ACTION_TIME_CHANGED)
                addAction(Intent.ACTION_TIMEZONE_CHANGED)
            }
            if (Build.VERSION.SDK_INT >= 33) registerReceiver(wake, f, Context.RECEIVER_NOT_EXPORTED) else registerReceiver(wake, f)
            text.typeface = try {
                Typeface.createFromAsset(assets, "flutter_assets/assets/fonts/InstrumentSans-Medium.ttf")
            } catch (e: Exception) {
                Typeface.DEFAULT
            }
        }

        override fun onDestroy() {
            main.removeCallbacks(tick)
            prefs(this@MoonWallpaper).unregisterOnSharedPreferenceChangeListener(this)
            try { unregisterReceiver(wake) } catch (_: Exception) {}
            lit?.recycle(); sunBmp?.recycle()
            super.onDestroy()
        }

        override fun onSharedPreferenceChanged(p: SharedPreferences?, key: String?) = draw()

        override fun onVisibilityChanged(v: Boolean) {
            visible = v
            main.removeCallbacks(tick)
            if (v) tick.run()
        }

        override fun onSurfaceChanged(holder: SurfaceHolder, format: Int, width: Int, height: Int) {
            super.onSurfaceChanged(holder, format, width, height)
            w = width; h = height
            draw()
        }

        override fun onSurfaceDestroyed(holder: SurfaceHolder) {
            visible = false
            main.removeCallbacks(tick)
            super.onSurfaceDestroyed(holder)
        }

        private fun draw() {
            if (w == 0 || h == 0) return
            val holder = surfaceHolder
            val c = try { holder.lockCanvas() } catch (_: Exception) { null } ?: return
            try {
                paintSky(c, now = System.currentTimeMillis())
            } finally {
                try { holder.unlockCanvasAndPost(c) } catch (_: Exception) {}
            }
        }

        private fun paintSky(c: Canvas, now: Long) {
            val s = Sky.read(prefs(this@MoonWallpaper), now)
            // the night blue of the close-up, a little lighter in the middle
            val bg = Paint().apply {
                shader = LinearGradient(0f, 0f, 0f, h.toFloat(), intArrayOf(0xFF0A0E26.toInt(), 0xFF141B3F.toInt(), 0xFF0A0E26.toInt()), floatArrayOf(0f, .55f, 1f), Shader.TileMode.CLAMP)
            }
            c.drawRect(0f, 0f, w.toFloat(), h.toFloat(), bg)
            // as in the pictures: the ball's middle on the left edge, so its lit side (the right) fills the screen
            val r = w * .86f
            val cx = 0f
            val cy = h * .40f
            val dst = RectF(cx - r, cy - r, cx + r, cy + r)
            val bmp = if (s.sun) sun() else moon(s.p)
            if (bmp != null) c.drawBitmap(bmp, null, dst, paint)
            // the lock screen alone says how long is left; the home screen keeps the Moon alone, for its icons
            val km = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
            val words = s.words()
            if (km.isKeyguardLocked && words != null) {
                text.textAlign = Paint.Align.CENTER
                text.color = Color.argb(150, 244, 239, 226)
                text.textSize = w * .038f
                c.drawText(words.first, w / 2f, h * .84f, text)
                text.color = Color.rgb(244, 239, 226)
                text.textSize = w * .085f
                c.drawText(words.second, w / 2f, h * .84f + w * .1f, text)
            }
        }

        /// The Sun has no phase (as in the close-up): whole and lit.
        private fun sun(): Bitmap? {
            if (sunBmp == null) sunBmp = BitmapFactory.decodeResource(resources, R.drawable.wp_sun)
            return sunBmp
        }

        /// The Moon lit from the right as far as [p] (0 dark, 1 full), worked out again only when the light moves by 1/250
        /// (a 16 hour fast: about every 4 minutes; the eye can't see a smaller step on the terminator): the
        /// close-up's moonlight (shaders/orb.frag, "real moonlight") on NASA's whole Moon, and the dark part in faint night blue.
        private fun moon(p: Double): Bitmap? {
            val q = Math.round(p * 250) / 250.0
            val key = q.toString()
            if (key == litKey && lit != null) return lit
            if (albedo == null) {
                val b = BitmapFactory.decodeResource(resources, R.drawable.wp_moon) ?: return null
                albedoN = b.width
                albedo = IntArray(b.width * b.height).also { b.getPixels(it, 0, b.width, 0, 0, b.width, b.height) }
                b.recycle()
            }
            val n = albedoN
            val src = albedo!!
            val out = IntArray(n * n)
            val th = acos((2 * q - 1).coerceIn(-1.0, 1.0))
            val lx = sin(th)
            val lz = cos(th)
            val half = n / 2.0
            for (j in 0 until n) {
                val ny = (j + .5 - half) / half
                for (i in 0 until n) {
                    val k = j * n + i
                    val a = src[k]
                    val alpha = a ushr 24
                    if (alpha == 0) continue
                    val nx = (i + .5 - half) / half
                    val nz = sqrt(max(0.0, 1 - nx * nx - ny * ny))
                    val m0 = nx * lx + nz * lz
                    val mu = max(m0, 0.0)
                    val day = .25 * mu + .75 * min(2 * mu / (mu + nz + 1e-4), 1.6)
                    val on = day.pow(.72) * smooth(-.02, .07, m0)
                    val off = 1 - smooth(-.02, .12, m0)
                    val rr = (a shr 16 and 255) / 255.0
                    val gg = (a shr 8 and 255) / 255.0
                    val bb = (a and 255) / 255.0
                    val r = rr * on + rr * .17 * off
                    val g = gg * on + gg * .21 * off
                    val bl = bb * on + bb * .40 * off
                    out[k] = (alpha shl 24) or (ch(r) shl 16) or (ch(g) shl 8) or ch(bl)
                }
            }
            val bmp = lit?.takeIf { it.width == n } ?: Bitmap.createBitmap(n, n, Bitmap.Config.ARGB_8888)
            bmp.setPixels(out, 0, n, 0, 0, n, n)
            lit = bmp
            litKey = key
            return bmp
        }
    }

    companion object {
        private fun prefs(c: Context): SharedPreferences = c.getSharedPreferences("bluemoon_wallpaper", Context.MODE_PRIVATE)

        private fun smooth(e0: Double, e1: Double, x: Double): Double {
            val t = ((x - e0) / (e1 - e0)).coerceIn(0.0, 1.0)
            return t * t * (3 - 2 * t)
        }

        private fun ch(v: Double): Int = (v.coerceIn(0.0, 1.0) * 255 + .5).toInt()

        /// The app's side (lib/native/wallpaper.dart): it keeps the state here, asks whether this is the phone's wallpaper,
        /// and opens Android's own preview with its Set wallpaper button.
        fun attach(c: Context, m: BinaryMessenger) {
            MethodChannel(m, "app.fasting/wallpaper").setMethodCallHandler { call, result ->
                when (call.method) {
                    "state" -> {
                        prefs(c).edit().putString("state", call.arguments as? String ?: "").apply()
                        result.success(null)
                    }
                    "active" -> {
                        val info = try { WallpaperManager.getInstance(c).wallpaperInfo } catch (_: Exception) { null }
                        result.success(info?.packageName == c.packageName)
                    }
                    "open" -> {
                        val i = Intent(WallpaperManager.ACTION_CHANGE_LIVE_WALLPAPER)
                            .putExtra(WallpaperManager.EXTRA_LIVE_WALLPAPER_COMPONENT, ComponentName(c, MoonWallpaper::class.java))
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        try {
                            c.startActivity(i)
                            result.success(true)
                        } catch (_: Exception) {
                            // a phone without the live wallpaper picker: its own list of wallpapers
                            try {
                                c.startActivity(Intent(WallpaperManager.ACTION_LIVE_WALLPAPER_CHOOSER).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                                result.success(true)
                            } catch (_: Exception) {
                                result.success(false)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }
}

/// What the wallpaper shows at a moment, from what the app last handed it.
class Sky(val p: Double, val sun: Boolean, private val left: Long?, private val zh: Boolean, private val ram: Boolean) {
    /// The lock screen's two lines, or none between fasts. Hours and minutes: the picture is redrawn once a minute.
    fun words(): Pair<String, String>? {
        val l = left ?: return null
        if (l <= 0) return Pair(if (zh) (if (ram) "开斋时间到" else "目标达成") else (if (ram) "Iftar time" else "Goal reached"), "")
        val m = (l + 59_999) / 60_000
        val top = if (ram) (if (zh) "离开斋还有" else "Iftar in") else (if (zh) "剩余时间" else "Time left")
        return Pair(top, "%d:%02d".format(m / 60, m % 60))
    }

    companion object {
        fun read(prefs: SharedPreferences, now: Long): Sky {
            val j = try { JSONObject(prefs.getString("state", null) ?: "{}") } catch (_: Exception) { JSONObject() }
            val zh = j.optString("lang") == "zh"
            // moon or sun: the last sunrise or sunset before now (a day ago to three days ahead); none known, the moon
            var sun = false
            val sky = j.optJSONArray("sky")
            if (sky != null) {
                for (i in 0 until sky.length()) {
                    val t = sky.optJSONArray(i) ?: continue
                    if (t.optLong(0) <= now) sun = t.optInt(1) == 1
                }
            }
            val ram = j.optBoolean("ram", false)
            if (j.has("start") && j.has("goal")) {
                val a = j.getLong("start")
                val b = j.getLong("goal")
                val p = if (b > a) ((now - a).toDouble() / (b - a)).coerceIn(0.0, 1.0) else 1.0
                return Sky(p, sun, b - now, zh, ram)
            }
            // the eating window: the moon rests as full as the last fast made it; after it, whole and lit (as on Today)
            if (j.has("rest") && now < j.optLong("restUntil", 0)) return Sky(j.getDouble("rest").coerceIn(0.0, 1.0), sun, null, zh, false)
            return Sky(1.0, sun, null, zh, false)
        }
    }
}
