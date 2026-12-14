package app.fasting.fasting_app

import android.app.KeyguardManager
import android.app.WallpaperColors
import android.app.WallpaperManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.SharedPreferences
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Shader
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.HandlerThread
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.provider.Settings
import android.util.Log
import android.service.wallpaper.WallpaperService
import android.view.Choreographer
import android.view.SurfaceHolder
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.min
import kotlin.math.sin
import kotlin.random.Random

/// The Moon wallpaper (Tengbo, 2026-12-11: "this shall be the live wallpaper ... and it shall be moving by itself"): the
/// app's close-up behind the lock screen and the home screen, drawn by the close-up's own light (MoonRenderer.kt,
/// res/raw/moon_wall.frag) on NASA's maps. On the lock screen the Moon rises from below, close; unlocked it pulls back
/// into the sky as a whole Moon, so the apps sit on dark sky. It sways slowly, its stars breathe and now and then one
/// falls, a turn of the home pages nudges it and it settles back in the middle of the screen, and by day it is the Sun.
/// It runs without the app: the app hands it the fast's start and goal, how full the last fast left the moon and until
/// when, and the next sunrises and sunsets (lib/native/wallpaper.dart), and the light follows the clock. While a fast
/// runs the lock screen has one quiet line under the clock, "4 h 12 m left" over "Ends at 02:00", counting by the minute
/// (0.217.0; Tengbo, 2026-12-11: "there's no timers or anything that I can check ... shouldn't we build a timer ... as a
/// live update, part of this live wallpaper on the lock screen?"; picked "A · Time left, one quiet line"); past the goal
/// it says so and counts the hours fasted. Nothing at home, and nothing in the eating window. It draws only while it
/// shows, and stands still when the phone's animations are off or it saves battery.
///
/// Before a fast starts (Tengbo, 2026-12-11: "they get to know that ... this is from blue moon and you haven't started
/// fasting yet, get ready for your next fasting or your first fasting"; picked "B · The words come and go"): the Moon
/// waits dark, none of it lit, in the middle of the screen, and the light arrives when the fast starts. When the screen
/// wakes or the phone unlocks, "Bluemoon · Ready for your first fast" (or "next fast") rises on its dark face, stays
/// five seconds and fades; at home the short form sits inside the small Moon, and a tap on the Moon brings it back.
/// The words say how things stand, never to start, and the rest of the time the Moon is clean.
class MoonWallpaper : WallpaperService() {
    override fun onCreateEngine(): Engine = MoonEngine()

    inner class MoonEngine : Engine(), SharedPreferences.OnSharedPreferenceChangeListener {
        private val main = Handler(Looper.getMainLooper())
        private val thread = HandlerThread("moon-wallpaper")
        private lateinit var gl: Handler

        // everything below is touched on the drawing thread only
        private val egl = MoonEgl()
        private var paint: MoonRenderer? = null
        private var plain = false
        private var ch: Choreographer? = null
        private val f = MoonFrame()
        private var w = 0
        private var h = 0
        private var sky = Sky.parse(null)
        private var showing = false
        private var still = false
        private var home = 0.0
        private var homeV = 0.0
        private var homeT = 0.0
        private var moon = 1.0
        private var moonV = 0.0
        private var wake = 0.0
        private var wakeV = 0.0
        private var par = 0.0
        private var parV = 0.0
        // how much of the ball is lit, 1 while the Moon waits for a fast, and how far its words have risen
        private var lit = 1.0
        private var litV = 0.0
        private var rest = 0.0
        private var restV = 0.0
        private var say = 0.0
        private var sayV = 0.0
        private var sayUntil = 0.0
        private var tapAt = 0L
        private var tapX = 0
        private var tapY = 0
        private var words: Array<String>? = null
        // the line that tells people a double tap on the Moon opens Bluemoon: under the words, the first three times
        // the home screen shows (Tengbo picked "B · The Moon tells you", 2026-12-12)
        private var hint = 0.0
        private var hintV = 0.0
        private var hintUntil = 0.0
        private var hintSaid: String? = null
        private var wordsTall = 0
        private var hintTall = 0
        // a running fast's time left is on the lock screen (it sits higher than the waiting Moon's words)
        private var ticking = false
        private var lastOff = Float.NaN
        private var last = 0L
        private var lockSeen = 0L
        private var unlockAt = 0L
        private var shootAt = 0.0
        private var shootT0 = -1.0
        private val shoot = FloatArray(3)
        private var first = true
        @Volatile private var day = false

        private val frame = object : Choreographer.FrameCallback {
            override fun doFrame(nanos: Long) {
                if (!showing || paint == null || !egl.attached) return
                val dt = if (last == 0L) 0.0 else min((nanos - last) / 1e9, .05)
                last = nanos
                // On the lock screen Android is asked ten times a second whether it is still locked: it says no as the
                // unlock begins, while the "user present" broadcast only comes once the lock screen has gone, often half
                // a second later, and the Moon waited for it (Tengbo, 2026-12-11: "there's a lag from lock screen to
                // home screen"). At home, once every two seconds is enough.
                if (nanos - lockSeen > (if (homeT < .5) 100_000_000L else 2_000_000_000L)) {
                    lockSeen = nanos
                    if (locked()) homeT = 0.0 else unlocked("poll")
                }
                val moving = step(dt)
                paint?.draw(f)
                egl.swap()
                when {
                    // standing still: one picture a minute, and one more when the words are due to go
                    still -> gl.postDelayed(minute, due().let { if (it > 0.0) ((it - clock()) * 1000).toLong().coerceIn(50L, 60_000L) else 60_000L })
                    moving -> ch?.postFrameCallback(this)
                    // nothing but the slow sway and the stars: some twenty pictures a second are enough
                    else -> ch?.postFrameCallbackDelayed(this, 34)
                }
            }
        }
        private val minute = Runnable { kick() }

        private val events = object : BroadcastReceiver() {
            override fun onReceive(c: Context?, i: Intent?) {
                val a = i?.action ?: return
                gl.post {
                    when (a) {
                        // the screen comes back from black: there is nothing to pull back from, only to wake into
                        Intent.ACTION_SCREEN_OFF -> { wake = 0.0; wakeV = 0.0; say = 0.0; sayV = 0.0; sayUntil = 0.0; hint = 0.0; hintV = 0.0; hintUntil = 0.0 }
                        Intent.ACTION_SCREEN_ON -> {
                            homeT = if (locked()) 0.0 else 1.0
                            home = homeT; homeV = 0.0
                            hello()
                            if (homeT > .5) tellTap()
                        }
                        Intent.ACTION_USER_PRESENT -> { unlocked("user present"); hello() }
                    }
                    calm()
                    kick()
                }
            }
        }

        override fun onCreate(holder: SurfaceHolder) {
            super.onCreate(holder)
            thread.start()
            gl = Handler(thread.looper)
            gl.post {
                ch = Choreographer.getInstance()
                sky = Sky.parse(prefs(this@MoonWallpaper).getString("state", null))
            }
            prefs(this@MoonWallpaper).registerOnSharedPreferenceChangeListener(this)
            val on = IntentFilter().apply {
                addAction(Intent.ACTION_USER_PRESENT)
                addAction(Intent.ACTION_SCREEN_ON)
                addAction(Intent.ACTION_SCREEN_OFF)
                addAction(Intent.ACTION_TIME_CHANGED)
                addAction(Intent.ACTION_TIMEZONE_CHANGED)
                addAction(PowerManager.ACTION_POWER_SAVE_MODE_CHANGED)
            }
            if (Build.VERSION.SDK_INT >= 33) registerReceiver(events, on, Context.RECEIVER_NOT_EXPORTED) else registerReceiver(events, on)
            setOffsetNotificationsEnabled(true)
        }

        override fun onDestroy() {
            prefs(this@MoonWallpaper).unregisterOnSharedPreferenceChangeListener(this)
            try { unregisterReceiver(events) } catch (_: Exception) {}
            onGl {
                showing = false
                ch?.removeFrameCallback(frame)
                gl.removeCallbacks(minute)
                egl.stop()
                paint = null
            }
            thread.quitSafely()
            super.onDestroy()
        }

        override fun onSharedPreferenceChanged(p: SharedPreferences?, key: String?) {
            val s = p?.getString("state", null)
            gl.post {
                sky = Sky.parse(s)
                kick()
            }
        }

        override fun onVisibilityChanged(v: Boolean) {
            gl.post {
                showing = v
                if (v) {
                    homeT = if (locked()) 0.0 else 1.0
                    // back on the home screen from an app: one of the first three times, the line about the double tap
                    if (homeT > .5) tellTap()
                    calm()
                    last = 0L
                    kick()
                } else {
                    ch?.removeFrameCallback(frame)
                    gl.removeCallbacks(minute)
                }
            }
            if (v && plain) plainSky()
        }

        override fun onSurfaceChanged(holder: SurfaceHolder, format: Int, width: Int, height: Int) {
            super.onSurfaceChanged(holder, format, width, height)
            onGl {
                w = width
                h = height
                if (!plain && paint == null) {
                    if (egl.start() && egl.attach(holder.surface)) {
                        val r = MoonRenderer(this@MoonWallpaper)
                        if (r.start()) paint = r else { egl.stop(); plain = true }
                    } else {
                        egl.stop()
                        plain = true
                    }
                } else if (!plain) {
                    egl.attach(holder.surface)
                }
                kick()
            }
            if (plain) plainSky()
        }

        override fun onSurfaceDestroyed(holder: SurfaceHolder) {
            // the window must be let go before this returns
            onGl {
                ch?.removeFrameCallback(frame)
                gl.removeCallbacks(minute)
                egl.detach()
            }
            super.onSurfaceDestroyed(holder)
        }

        override fun onOffsetsChanged(xOffset: Float, yOffset: Float, xStep: Float, yStep: Float, xPixels: Int, yPixels: Int) {
            if (isPreview) return
            gl.post {
                // The Moon rests in the middle of every page. Turning a page only nudges it the way the page goes, and
                // it settles back. (Until 0.211.1 it leaned with the pages for good, counted from the middle page, so
                // on the first page, where phones open, it rested 7% of the width right of the middle.) A home
                // screen of one page says .5 or 0 for ever: nothing to nudge then.
                val pages = if (xStep > 0f && xStep < 1f && !lastOff.isNaN()) ((xOffset - lastOff) / xStep).toDouble() else 0.0
                lastOff = xOffset
                if (pages != 0.0 && !still) {
                    par = (par + pages * .5).coerceIn(-1.0, 1.0)
                    kick()
                }
            }
        }

        /// A tap on the waiting Moon at home brings its words back for another five seconds; two quick taps on the
        /// Moon at home open Bluemoon (Tengbo, 2026-12-12, after double-tapping it on his own phone and nothing opened).
        override fun onCommand(action: String?, x: Int, y: Int, z: Int, extras: Bundle?, resultRequested: Boolean): Bundle? {
            // some versions of Android tell the wallpaper as the lock screen starts to go: the earliest word of an unlock
            if (action == KEYGUARD_GOING_AWAY) {
                gl.post {
                    unlocked("keyguard going away")
                    kick()
                }
            }
            if (action == WallpaperManager.COMMAND_TAP) {
                val now = SystemClock.uptimeMillis()
                val near = 48 * resources.displayMetrics.density
                val second = now - tapAt < DOUBLE_TAP_MS && abs(x - tapX) < near && abs(y - tapY) < near
                tapAt = if (second) 0L else now
                tapX = x
                tapY = y
                gl.post {
                    val dx = x - f.cx
                    val dy = y - f.cy
                    val onMoon = home > .9 && dx * dx + dy * dy < f.r * f.r * 1.3f
                    if (onMoon && second) {
                        openApp()
                    } else if (onMoon && words != null) {
                        hello()
                        kick()
                    }
                }
            }
            return super.onCommand(action, x, y, z, extras, resultRequested)
        }

        override fun onComputeColors(): WallpaperColors? {
            if (Build.VERSION.SDK_INT < 27) return null
            val a = Color.valueOf(if (day) 0xFF1D3E66.toInt() else 0xFF0B1030.toInt())
            val b = Color.valueOf(if (day) 0xFFE8A23C.toInt() else 0xFF9A968C.toInt())
            return if (Build.VERSION.SDK_INT >= 31) WallpaperColors(a, b, null, 2 /* HINT_SUPPORTS_DARK_THEME */) else WallpaperColors(a, b, null)
        }

        /// Runs [work] on the drawing thread and waits for it, a second at most.
        private fun onGl(work: () -> Unit) {
            if (!thread.isAlive) return
            val done = CountDownLatch(1)
            gl.post {
                try { work() } finally { done.countDown() }
            }
            try { done.await(1, TimeUnit.SECONDS) } catch (_: InterruptedException) {}
        }

        /// Opens Bluemoon where it was. Android lets a wallpaper that is showing start its app; if a phone refuses, the
        /// log says so and nothing else happens.
        private fun openApp() {
            val go = packageManager.getLaunchIntentForPackage(packageName) ?: return
            go.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED)
            try {
                startActivity(go)
                Log.i(TAG, "double tap: opening the app")
                // found it: the line about the double tap is not needed again
                prefs(this@MoonWallpaper).edit().putInt(TAP_HINT, HINT_TIMES).apply()
                hintUntil = 0.0
            } catch (e: Exception) {
                Log.w(TAG, "double tap: the app could not be opened: $e")
            }
        }

        private fun kick() {
            ch?.removeFrameCallback(frame)
            gl.removeCallbacks(minute)
            if (showing && egl.attached) ch?.postFrameCallback(frame)
        }

        private fun clock() = SystemClock.elapsedRealtime() / 1000.0

        /// The screen woke, the phone was unlocked or the Moon was tapped: the waiting Moon says its words (if it has
        /// any to say) for five seconds, and the time they take to rise.
        private fun unlocked(by: String) {
            val now = SystemClock.uptimeMillis()
            if (homeT < .5) {
                unlockAt = now
                Log.i(TAG, "unlock seen ($by)")
                homeT = 1.0
                tellTap()
            } else if (by != "poll" && unlockAt > 0 && now - unlockAt < 5000) {
                Log.i(TAG, "unlock also seen ($by), ${now - unlockAt} ms later")
            }
            homeT = 1.0
        }

        private fun hello() {
            sayUntil = clock() + SAY
        }

        /// The home screen shows: the first three times on this phone, the line about the double tap rises under the
        /// words, stays as long as they do and fades; then never again, and never once the double tap has been used.
        private fun tellTap() {
            if (isPreview || sky.tap == null) return
            val t = clock()
            // the screen waking, the unlock and the wallpaper coming back into view all say the same arrival
            if (hintUntil > t) return
            val pr = prefs(this@MoonWallpaper)
            val n = pr.getInt(TAP_HINT, 0)
            if (n >= HINT_TIMES) return
            pr.edit().putInt(TAP_HINT, n + 1).apply()
            hintUntil = t + SAY
            Log.i(TAG, "double tap hint shown (${n + 1} of $HINT_TIMES)")
        }

        /// When the words or the line about the double tap are next due to go (0: nothing is waiting to go).
        private fun due(): Double = listOf(sayUntil, hintUntil).filter { it > 0.0 }.minOrNull() ?: 0.0

        /// The lock screen is up (Android's own preview shows that look too, and so does a wallpaper set for the lock
        /// screen alone).
        private fun locked(): Boolean {
            if (isPreview) return true
            if (Build.VERSION.SDK_INT >= 34 && wallpaperFlags == WallpaperManager.FLAG_LOCK) return true
            val km = getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager ?: return false
            return km.isKeyguardLocked
        }

        private var cardAt = 0L
        private var cardOn = false

        /// The running fast's Live Update card is showing (Android 16+, LiveFast.cardUp), looked at every 10 seconds.
        private fun cardUp(now: Long): Boolean {
            if (Build.VERSION.SDK_INT < 36) return false
            if (now - cardAt > 10_000 || now < cardAt) {
                cardAt = now
                cardOn = LiveFast.cardUp(this@MoonWallpaper)
            }
            return cardOn
        }

        /// Still when the phone's animations are turned off or it is saving battery: one picture a minute.
        private fun calm() {
            val off = try {
                Settings.Global.getFloat(contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f
            } catch (_: Exception) {
                false
            }
            val save = (getSystemService(Context.POWER_SERVICE) as? PowerManager)?.isPowerSaveMode == true
            still = off || save
        }

        /// Moves everything on by [dt] seconds and fills in the picture. True while something is on its way somewhere.
        private fun step(dt: Double): Boolean {
            val p = paint ?: return false
            val now = System.currentTimeMillis()
            val sun = sky.sun(now)
            val moonT = if (sun) 0.0 else 1.0
            if (sun != day) {
                day = sun
                if (Build.VERSION.SDK_INT >= 27) main.post { notifyColorsChanged() }
            }
            // only the maps of what is in the sky, or on its way there
            p.need(moon = !sun || moon > .001, sun = sun || moon < .999)
            // before a fast starts the Moon waits dark, and has a few words for when the screen wakes
            val waits = sky.waits(now)
            val litT = sky.p(now)
            val restT = if (waits) 1.0 else 0.0
            val says = if (waits) sky.say else null
            // while a fast runs the lock screen has the time left under the clock, worded again each minute; on Android
            // 16 and newer the fast's own Live Update card (and Samsung's Now Bar) already says it there, so the Moon
            // keeps quiet while that card is up (Tengbo picked "1 + 3 · Tip, card on Android 16+", 2026-12-14: Samsung's
            // notification cards covered the Moon's words)
            val tick = if (says == null && !cardUp(now)) sky.tick(now) else null
            val want = says ?: tick
            ticking = tick != null
            if (!want.contentEquals(words) || sky.tap != hintSaid) {
                words = want
                hintSaid = sky.tap
                val dp = resources.displayMetrics.density
                val lock = says?.let { MoonWords.make(this@MoonWallpaper, it[0], it[1], dp, 11f, 17f, 7f) }
                    ?: tick?.let { MoonWords.make(this@MoonWallpaper, it[0], it[1], dp, 11f, 19f, 7f, it[2]) }
                // the second picture, once the waiting Moon's words inside the small Moon at home (the Moon no longer
                // moves there, 0.242.0), is the line about the double tap
                val tap = sky.tap?.let { MoonWords.one(this@MoonWallpaper, it, dp, 13f) }
                wordsTall = lock?.height ?: 0
                hintTall = tap?.height ?: 0
                p.words(lock, tap)
            }
            val t = clock()
            // a wallpaper just set (or Android's preview of it) says its words once, too
            if (first && says != null && sayUntil == 0.0) hello()
            if (sayUntil > 0.0 && t >= sayUntil) sayUntil = 0.0
            if (hintUntil > 0.0 && t >= hintUntil) hintUntil = 0.0
            val hintT = if (hintUntil > 0.0 && homeT > .5 && hintTall > 0) 1.0 else 0.0
            // the waiting Moon's words come and go; the running fast's stay (and rise in when the screen wakes)
            val sayT = if (says != null && sayUntil > 0.0 || tick != null) 1.0 else 0.0
            if (first) {
                // straight to where things are, then wake into it
                first = false
                home = homeT
                moon = moonT
                lit = litT
                rest = restT
                wake = 0.0
            }
            if (still) {
                home = homeT; homeV = 0.0
                moon = moonT; moonV = 0.0
                lit = litT; litV = 0.0
                rest = restT; restV = 0.0
                say = sayT; sayV = 0.0
                hint = hintT; hintV = 0.0
                wake = 1.0; wakeV = 0.0
                par = 0.0; parV = 0.0
            } else {
                spring(home, homeV, homeT, .5, dt).let { home = it[0]; homeV = it[1] }
                spring(moon, moonV, moonT, 1.1, dt).let { moon = it[0]; moonV = it[1] }
                spring(lit, litV, litT, 1.4, dt).let { lit = it[0]; litV = it[1] }
                spring(rest, restV, restT, 1.1, dt).let { rest = it[0]; restV = it[1] }
                spring(say, sayV, sayT, .9, dt).let { say = it[0]; sayV = it[1] }
                spring(hint, hintV, hintT, .9, dt).let { hint = it[0]; hintV = it[1] }
                spring(wake, wakeV, 1.0, .9, dt).let { wake = it[0]; wakeV = it[1] }
                spring(par, parV, 0.0, .28, dt).let { par = it[0]; parV = it[1] }
            }
            val m = moon.coerceIn(0.0, 1.0)
            val k = home.coerceIn(0.0, 1.0)
            val light = lit.coerceIn(0.0, 1.0)
            val idle = rest.coerceIn(0.0, 1.0)
            // the Moon rises from below, its limb across the lower part, sky and clock above it, on the lock screen and
            // at home alike: it no longer pulls back to a small whole Moon above the apps (Tengbo, 2026-12-12: "to them
            // its just a sun with no information ... maybe we shall just keep it below as always?"). A turned home page
            // only nudges it.
            val s = min(w.toDouble(), h * .56)
            val r = 1.02 * s
            // a Moon with a fast leans away from its light; the waiting one has none and sits in the middle
            val ax = w * .5 - .16 * s * (1 - 2 * light) * m * (1 - idle)
            f.w = w
            f.h = h
            f.r = r.toFloat()
            f.cx = (ax - par * .07 * w * k).toFloat()
            f.cy = (h * .40 + r + (1 - wake) * .05 * h).toFloat()
            f.p = light
            f.moon = m.toFloat()
            f.glow = ((1 - m) * .8).toFloat()
            f.halo = (((light - .985) / .015).coerceIn(0.0, 1.0) * .5 * m).toFloat()
            for (i in 0..2) {
                f.sky0[i] = (DAY0[i] + (NIGHT0[i] - DAY0[i]) * m).toFloat()
                f.sky1[i] = (DAY1[i] + (NIGHT1[i] - DAY1[i]) * m).toFloat()
            }
            f.stars = m.toFloat()
            f.dp = resources.displayMetrics.density
            // the dark of the Moon is a little clearer while there is next to no light on it: the waiting Moon, and the
            // first hour of a fast, so that Start never makes the Moon darker
            f.earth = (.7 + .45 * (1 - light / .08).coerceIn(0.0, 1.0)).toFloat()
            // the words: below the clock, on the Moon's face, on the lock screen and at home.
            // They rise a few points as they come, and by day they are dark on the Sun
            val up = say.coerceIn(0.0, 1.0)
            val drop = if (still) 0.0 else (1 - up) * 6 * f.dp
            // the same words in the same place at home as on the lock screen, since the Moon no longer moves
            f.sayLock = up.toFloat()
            val tell = hint.coerceIn(0.0, 1.0)
            f.sayHome = (tell * k).toFloat()
            f.lockX = w * .5f
            // every word sits on the Moon's upper face at 55%, the waiting Moon's too: at 76% they were under the
            // fingerprint reader (Tengbo, 2026-12-12: "its also covered by the fingerprint") and, at home, on the apps
            f.lockY = (h * WORDS_AT + (1 - wake) * .05 * h + drop).toFloat()
            // the line about the double tap: under the words (on its own where there are none, in the eating window),
            // rising a few points as it comes, as they do
            f.homeX = f.lockX
            f.homeY = (h * WORDS_AT + (1 - wake) * .05 * h + (if (words != null) wordsTall / 2.0 + 8 * f.dp + hintTall / 2.0 else 0.0) +
                (if (still) 0.0 else (1 - tell) * 6 * f.dp)).toFloat()
            for (i in 0..2) f.ink[i] = (INK_DAY[i] + (INK_NIGHT[i] - INK_DAY[i]) * m).toFloat()
            f.firm = (1.3 - .3 * m).toFloat()
            f.dim = (.35 + .65 * wake.coerceIn(0.0, 1.0)).toFloat()
            f.time = if (still) 0f else (t % 3600.0).toFloat()
            f.libX = (.03 + (if (still) 0.0 else .075 * sin(2 * PI * t / 47)) + par * .12 * k).toFloat()
            f.libY = if (still) 0f else (.045 * sin(2 * PI * t / 61 + 1.3)).toFloat()
            // a falling star, now and then, at night
            f.shoot[3] = 0f
            if (!still && m > .6) {
                if (shootAt == 0.0) shootAt = t + 6 + 30 * Random.nextDouble()
                if (shootT0 < 0 && t > shootAt) {
                    shootT0 = t
                    shoot[0] = (w * (.1 + .5 * Random.nextDouble())).toFloat()
                    shoot[1] = (h * (.04 + .16 * Random.nextDouble())).toFloat()
                    shoot[2] = (.35 + .3 * Random.nextDouble()).toFloat()
                }
                if (shootT0 >= 0) {
                    val age = (t - shootT0) / .9
                    if (age >= 1) {
                        shootT0 = -1.0
                        shootAt = t + 40 + 50 * Random.nextDouble()
                    } else {
                        val gone = 300 * f.dp * age
                        f.shoot[0] = (shoot[0] + cos(shoot[2].toDouble()) * gone).toFloat()
                        f.shoot[1] = (shoot[1] + sin(shoot[2].toDouble()) * gone).toFloat()
                        f.shoot[2] = shoot[2]
                        f.shoot[3] = age.toFloat()
                    }
                }
            }
            return shootT0 >= 0 || far(home, homeV, homeT) || far(moon, moonV, moonT) || far(wake, wakeV, 1.0) || far(par, parV, 0.0) ||
                far(lit, litV, litT) || far(rest, restV, restT) || far(say, sayV, sayT) || far(hint, hintV, hintT)
        }

        private fun far(x: Double, v: Double, to: Double) = abs(x - to) > .0005 || abs(v) > .0005

        /// A phone that cannot run the picture (no OpenGL ES 3) still gets the close-up's night sky.
        private fun plainSky() {
            val holder = surfaceHolder
            val c: Canvas = try { holder.lockCanvas() } catch (_: Exception) { null } ?: return
            try {
                val bg = Paint().apply {
                    shader = LinearGradient(0f, 0f, 0f, c.height.toFloat(), rgb(NIGHT0), rgb(NIGHT1), Shader.TileMode.CLAMP)
                }
                c.drawRect(0f, 0f, c.width.toFloat(), c.height.toFloat(), bg)
            } finally {
                try { holder.unlockCanvasAndPost(c) } catch (_: Exception) {}
            }
        }
    }

    companion object {
        // the close-up's night (lib/ui/moon_closeup.dart): Today's night taken toward the deep; by day a deep daylight
        // blue, so the clock and the names of the apps stay white
        private val NIGHT0 = doubleArrayOf(.0337, .0484, .1212)
        private val NIGHT1 = doubleArrayOf(.0738, .0968, .2314)
        private val DAY0 = doubleArrayOf(.0627, .1608, .2902)
        private val DAY1 = doubleArrayOf(.2275, .4157, .5961)

        // the waiting Moon's words: warm white on the dark Moon, deep brown on the Sun
        private val INK_NIGHT = doubleArrayOf(.957, .937, .886)
        private val INK_DAY = doubleArrayOf(.118, .039, 0.0)

        /// How long the words stay once called: five seconds, and the time they take to rise.
        private const val SAY = 5.6

        /// How many times the home screen tells of the double tap, and where the phone counts them (in the wallpaper's
        /// own settings file, never in the backup).
        private const val HINT_TIMES = 3
        private const val TAP_HINT = "tapHint"

        /// Two taps closer together than this open the app.
        private const val DOUBLE_TAP_MS = 350L

        private const val TAG = "MoonWallpaper"

        /// Not in the SDK's list, but sent to the wallpaper by Android's lock screen on some versions as it starts to go.
        private const val KEYGUARD_GOING_AWAY = "android.wallpaper.keyguardgoingaway"

        /// Where the words sit, as a share of the height (0.218.1 for the time left, 0.242.0 for the waiting Moon; Tengbo's
        /// phone put its fingerprint icon over them at 76%): on the Moon's upper dark face, clear of every phone's
        /// under-screen fingerprint reader (about 69% to 87%). Phones put the lock-screen clock at the top (with any
        /// notification up, and on Tengbo's phone always); only stock Android's big two-line clock, with nothing in
        /// the notifications, comes down this far.
        private const val WORDS_AT = .555

        private fun rgb(c: DoubleArray): Int = Color.rgb((c[0] * 255 + .5).toInt(), (c[1] * 255 + .5).toInt(), (c[2] * 255 + .5).toInt())

        /// One step of a spring that never overshoots and can be turned round at any moment: [resp] is how many seconds it
        /// takes, about. Gives back where it is now and how fast it goes.
        internal fun spring(x: Double, v: Double, to: Double, resp: Double, dt: Double): DoubleArray {
            if (dt <= 0) return doubleArrayOf(x, v)
            val o = 2 * PI / resp
            val g = 1 + 2 * dt * o
            val hoo = dt * o * o
            val det = 1 / (g + dt * hoo)
            return doubleArrayOf((g * x + dt * v + dt * hoo * to) * det, (v + hoo * (to - x)) * det)
        }

        private fun prefs(c: Context): SharedPreferences = c.getSharedPreferences("bluemoon_wallpaper", Context.MODE_PRIVATE)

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
                    // Me's tip about Samsung's "Icons only" (lib/native/wallpaper.dart, Wallpaper.samsungTip)
                    "samsung" -> result.success(Build.MANUFACTURER.equals("samsung", ignoreCase = true))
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

/// What the app last handed the wallpaper (lib/native/wallpaper.dart, Wallpaper.payload), and what the sky is at a moment.
internal class Sky(
    private val start: Long,
    private val goal: Long,
    private val rest: Double,
    private val restUntil: Long,
    private val turns: LongArray,
    private val suns: BooleanArray,
    private val wait: Boolean = false,
    /// The waiting Moon's words: the app's name, the line for the lock screen and the short one for the home screen.
    val say: Array<String>? = null,
    /// The app's language, for the running fast's words.
    private val zh: Boolean = false,
    /// A Ramadan fast: its goal is iftar.
    private val ram: Boolean = false,
    /// The line that tells people a double tap on the Moon at home opens the app, in the app's language.
    val tap: String? = null,
) {
    /// The running fast's words for the lock screen, or none: the app's name, "4 h 12 m left" (past the goal, "Goal
    /// reached") and "Ends at 02:00" (past it, the hours fasted; never "Goal 02:00", which reads like a timer, Tengbo
    /// 2026-12-12). Minutes, never seconds, so they change once a minute.
    fun tick(now: Long): Array<String>? {
        if (start <= 0 || goal <= 0) return null
        val brand = if (zh) "轻伴" else "Bluemoon"
        val left = goal - now
        val at = java.text.SimpleDateFormat("HH:mm", java.util.Locale.ROOT).format(java.util.Date(goal))
        return if (left > 0) {
            val m = ((left + 59_999) / 60_000).toInt()
            val span = if (zh) (if (m >= 60) "还剩 ${m / 60} 小时 ${m % 60} 分" else "还剩 $m 分") else (if (m >= 60) "${m / 60} h ${m % 60} m left" else "$m m left")
            arrayOf(brand, span, (if (ram) (if (zh) "开斋 " else "Iftar at ") else (if (zh) "结束于 " else "Ends at ")) + at)
        } else {
            val m = ((now - start) / 60_000).toInt()
            val done = if (ram) (if (zh) "开斋时间到" else "Iftar time") else (if (zh) "目标达成" else "Goal reached")
            arrayOf(brand, done, if (zh) "已断食 ${m / 60} 小时 ${m % 60} 分" else "${m / 60} h ${m % 60} m fasted")
        }
    }

    /// No fast runs and none has just ended: the Moon waits, dark (when the app says so: not in Ramadan mode, and not
    /// from a state an older version of the app left behind).
    fun waits(now: Long): Boolean = wait && !(start > 0 && goal > 0) && !(rest >= 0 && now < restUntil)

    /// How much of the ball is lit: as far as the running fast has come; in the eating window as full as the last fast
    /// made it; none of it while the Moon waits for a fast; otherwise whole.
    fun p(now: Long): Double {
        if (start > 0 && goal > 0) return if (goal > start) ((now - start).toDouble() / (goal - start)).coerceIn(0.0, 1.0) else 1.0
        if (rest >= 0 && now < restUntil) return rest.coerceIn(0.0, 1.0)
        return if (wait) 0.0 else 1.0
    }

    /// Moon or sun: the last sunrise or sunset before now (the app sends a day back to three days ahead); none known, the moon.
    fun sun(now: Long): Boolean {
        var s = false
        for (i in turns.indices) if (turns[i] <= now) s = suns[i]
        return s
    }

    companion object {
        fun parse(state: String?): Sky {
            val j = try { JSONObject(state ?: "{}") } catch (_: Exception) { JSONObject() }
            val sky = j.optJSONArray("sky")
            val n = sky?.length() ?: 0
            val turns = LongArray(n)
            val suns = BooleanArray(n)
            for (i in 0 until n) {
                val t = sky?.optJSONArray(i)
                turns[i] = t?.optLong(0) ?: Long.MAX_VALUE
                suns[i] = t?.optInt(1) == 1
            }
            val running = j.has("start") && j.has("goal")
            val w = j.optJSONArray("say")
            val say = if (w != null && w.length() >= 3) Array(3) { w.optString(it) } else null
            return Sky(
                if (running) j.optLong("start") else 0,
                if (running) j.optLong("goal") else 0,
                if (j.has("rest")) j.optDouble("rest", -1.0) else -1.0,
                j.optLong("restUntil", 0),
                turns,
                suns,
                j.optInt("wait", 0) == 1,
                if (say != null && say.all { it.isNotBlank() }) say else null,
                j.optString("lang") == "zh",
                j.optInt("ram", 0) == 1,
                j.optString("tap").takeIf { it.isNotBlank() },
            )
        }
    }
}
