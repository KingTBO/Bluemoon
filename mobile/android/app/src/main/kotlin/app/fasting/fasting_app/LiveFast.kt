package app.fasting.fasting_app

import android.Manifest
import android.app.Activity
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.widget.RemoteViews
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * The Android side of lib/native/live.dart: the running fast as an ongoing notification.
 *
 * It is drawn as a journey (Tengbo's pick "A · Route", 2 Dec 2026), from the time the fast started to its goal: the app's
 * own curved line, as on iPhone, with a dot at each end and the moon or sun riding it, between the start and goal times.
 * A notification can't draw, so the line is a picture made here and shown in the app's own layout.
 * Only Android's own styles may be a Live Update, so on Android 16 and newer the fast is one instead (Tengbo, 12 Dec
 * 2026, picked "A · Pill, Android's own bar" after asking how people get back to the app from the lock screen): a pill
 * in the status bar and on the lock screen that opens the app, and Android's straight bar in one colour, from the start
 * to the goal (0.256.0; no sunrise and sunset marks, no amber for the stage). Older phones keep the curved line
 * (CURVE_EVERYWHERE).
 * Quiet at the start, a countdown near the end: with more than 4 hours left nothing counts; in the last 4 hours the
 * notification's own countdown runs (it counts by itself). The line and the moon or sun move when the app ticks (every minute while it is open) or when a quiet alarm
 * wakes it (about every 15 minutes, when the last 4 hours begin, and at the goal). At the goal it changes to "Goal
 * reached" and counts up, without a sound (pick 3A: the goal is shown once, then quiet).
 * End fast opens Today (<app id>://today), where ending stays a hold. Only the start, the goal and the language are kept.
 * "Your body now" comes along (Tengbo's pick "B", 3 Dec 2026; redone 0.247.0 with Tengbo, 13 Dec 2026: the three signs
 * under the line could not be read at that size, and the stage is said as a clock time, the way the goal is): the
 * header says "Fat burning from 09:14" until the flame lights, then "Fat burning speeds up" (the app's own words) until
 * the fast ends (past the goal too since 0.250.0), and a small point marks the 12-hour moment on the curved line. No flame on a plan of 12 hours or less, and
 * none in Care mode or for a Ramadan fast: the app sends none then. The notification opens Today (a notification has no
 * tappable line of its own; the widget's stage line opens "Your body now", HomeWidgets.kt).
 */
object LiveFast {
    private const val CHANNEL = "live_fast"
    private const val ID = 7301
    /// Marks the running fast's notification (the eating window's shares its id).
    private const val FAST_EXTRA = "bluemoon.fast"

    /// The running fast's card is up as a real Live Update (Android 16+, promoted by the phone): the Moon wallpaper then
    /// leaves its time-left line out (MoonWallpaper.kt). A phone that keeps the card an ordinary notification (Samsung
    /// One UI 8 promotes only apps on its own list, 0.263.1) keeps the line. Only this app's own notifications are
    /// looked at; no notification access is needed.
    fun cardUp(ctx: Context): Boolean {
        if (Build.VERSION.SDK_INT < 36) return false
        return try {
            (ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).activeNotifications.any {
                it.id == ID && (it.notification.flags and Notification.FLAG_PROMOTED_ONGOING) != 0 && it.notification.extras.getBoolean(FAST_EXTRA, false)
            }
        } catch (_: Exception) {
            false
        }
    }
    private const val PREFS = "lightly_live"
    private const val ASK_CODE = 7302
    private const val MAX = 1000
    /** The last stretch before the goal, when the countdown shows. */
    private const val NEAR = 4 * 60 * 60 * 1000L
    /**
     * True would draw the app's own curved line on Android 16 and newer too, giving up the Live Update and its status
     * bar pill (Tengbo's pick of 2 Dec 2026, "B · Curved line everywhere"). Tengbo turned that round on 12 Dec 2026 and
     * picked "A · Pill, Android's own bar": the pill is the way back to the app from the lock screen.
     */
    private const val CURVE_EVERYWHERE = false

    private var activity: Activity? = null

    fun attach(a: Activity, messenger: BinaryMessenger) {
        activity = a
        val ctx = a.applicationContext
        MethodChannel(messenger, "app.fasting/live").setMethodCallHandler { call, result ->
            @Suppress("UNCHECKED_CAST")
            val args = call.arguments as? Map<String, Any?> ?: emptyMap()
            when (call.method) {
                "show" -> {
                    save(ctx, args)
                    askOnce(a)
                    post(ctx)
                }
                "tick" -> post(ctx)
                "end" -> ended(ctx, args)
                "clear" -> clear(ctx)
                else -> return@setMethodCallHandler result.notImplemented()
            }
            result.success(null)
        }
    }

    /** Called from MainActivity when the person answers Android's notification question. */
    fun onPermission(requestCode: Int) {
        if (requestCode == ASK_CODE) activity?.let { post(it.applicationContext) }
    }

    // the saved fast

    /**
     * [flame]: when the flame lights (12 hours in), 0 where there is none. [marks]: where the stage signs sit on the
     * line, 0 to 1 (-1: not on this plan), empty where there are none (gone 0.247.0 to 0.249.0, back in 0.250.0).
     */
    private class Fast(
        val start: Long, val goal: Long, val goalH: Double, val zh: Boolean, val sky: List<Pair<Long, Boolean>>,
        val flame: Long, val marks: List<Double> = emptyList(), val ram: Boolean = false,
        /** The eating window (0.212.0): [start] = the last fast's end, [goal] = the next fast's planned start. */
        val win: Boolean = false, val lastH: Double = 0.0, val until: Long = 0L,
    )

    private fun prefs(ctx: Context) = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    private fun save(ctx: Context, a: Map<String, Any?>) {
        val sky = JSONArray()
        (a["sky"] as? List<*>)?.forEach { t ->
            val p = t as? List<*> ?: return@forEach
            if (p.size == 2) sky.put(JSONArray().put((p[0] as Number).toLong()).put((p[1] as Number).toInt()))
        }
        val o = JSONObject()
            .put("start", (a["start"] as Number).toLong())
            .put("goal", (a["goal"] as Number).toLong())
            .put("goalH", (a["goalH"] as? Number)?.toDouble() ?: 16.0)
            .put("lang", a["lang"] as? String ?: "en")
            .put("ram", a["ram"] == true)
            .put("sky", sky)
            .put("flame", (a["flame"] as? Number)?.toLong() ?: 0L)
            .put("marks", JSONArray().apply { (a["marks"] as? List<*>)?.forEach { put(((it as? Number)?.toDouble()) ?: -1.0) } })
            .put("win", a["win"] == true)
            .put("lastH", (a["lastH"] as? Number)?.toDouble() ?: 0.0)
            .put("until", (a["until"] as? Number)?.toLong() ?: 0L)
        prefs(ctx).edit().putString("fast", o.toString()).apply()
    }

    private fun saved(ctx: Context): Fast? {
        val s = prefs(ctx).getString("fast", null) ?: return null
        return try {
            val o = JSONObject(s)
            val arr = o.getJSONArray("sky")
            val sky = (0 until arr.length()).map { arr.getJSONArray(it).let { p -> p.getLong(0) to (p.getInt(1) == 1) } }
            // a fast saved by a build before 0.141.0 has neither flame nor marks (and 0.247.0 to 0.249.0 no marks)
            val marks = o.optJSONArray("marks")?.let { m -> (0 until m.length()).map { m.optDouble(it, -1.0) } } ?: emptyList()
            Fast(
                o.getLong("start"), o.getLong("goal"), o.getDouble("goalH"), o.getString("lang") == "zh", sky, o.optLong("flame", 0L), marks,
                o.optBoolean("ram", false), o.optBoolean("win", false), o.optDouble("lastH", 0.0), o.optLong("until", 0L),
            )
        } catch (e: Exception) {
            null
        }
    }

    /** Sun between the last sunrise and the next sunset, from the turns the app sent (polar day or night: the one marker). */
    private fun sun(f: Fast, now: Long): Boolean {
        f.sky.lastOrNull { it.first <= now }?.let { return it.second }
        val h = java.util.Calendar.getInstance().get(java.util.Calendar.HOUR_OF_DAY)
        return h in 6..17
    }

    // the words, as in lib/ (L(en, zh))

    private fun l(zh: Boolean, en: String, cn: String) = if (zh) cn else en

    private fun hm(ms: Long) = SimpleDateFormat("HH:mm", Locale.ROOT).format(Date(ms))

    private fun hours(h: Double, zh: Boolean): String {
        val n = if (h == Math.rint(h)) h.toLong().toString() else String.format(Locale.ROOT, "%.1f", h)
        return l(zh, "$n h", "$n 小时")
    }

    private fun duration(ms: Long, zh: Boolean): String {
        val m = maxOf(0L, ms / 60000)
        return l(zh, "${m / 60} h ${m % 60} min", "${m / 60} 小时 ${m % 60} 分")
    }

    // showing it

    private fun channel(ctx: Context, zh: Boolean) {
        if (Build.VERSION.SDK_INT < 26) return
        val ch = NotificationChannel(CHANNEL, l(zh, "Running fast", "进行中的断食"), NotificationManager.IMPORTANCE_DEFAULT).apply {
            description = l(zh, "The time left in your fast, in the status bar and on the lock screen", "断食剩余时间，显示在状态栏和锁屏上")
            setSound(null, null)
            enableVibration(false)
            setShowBadge(false)
        }
        ctx.getSystemService(NotificationManager::class.java).createNotificationChannel(ch)
    }

    private fun builder(ctx: Context): Notification.Builder =
        if (Build.VERSION.SDK_INT >= 26) Notification.Builder(ctx, CHANNEL) else @Suppress("DEPRECATION") Notification.Builder(ctx)

    /** Today, where End fast is a hold: the app's own link, handled in lib/native/live.dart. */
    private fun today(ctx: Context, code: Int, host: String = "today"): PendingIntent {
        val i = Intent(ctx, MainActivity::class.java).apply {
            action = Intent.ACTION_VIEW
            data = Uri.parse("${ctx.packageName}://$host")
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        return PendingIntent.getActivity(ctx, code, i, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
    }

    private fun allowed(ctx: Context) =
        Build.VERSION.SDK_INT < 33 || ctx.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED

    /** Android 13 and later asks before an app may show notifications: asked once, when the first fast starts. */
    private fun askOnce(a: Activity) {
        if (Build.VERSION.SDK_INT < 33 || allowed(a)) return
        val p = prefs(a)
        if (p.getBoolean("asked", false)) return
        p.edit().putBoolean("asked", true).apply()
        a.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), ASK_CODE)
    }

    fun post(ctx: Context) {
        val f = saved(ctx) ?: return
        if (f.win) return postWindow(ctx, f)
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        schedule(ctx, f)
        if (!allowed(ctx)) return
        channel(ctx, f.zh)
        val now = System.currentTimeMillis()
        val reached = now >= f.goal
        val far = !reached && f.goal - now > NEAR
        val total = (f.goal - f.start).coerceAtLeast(1)
        val p = if (reached) MAX else ((now - f.start) * MAX / total).toInt().coerceIn(0, MAX)
        val sun = sun(f, now)
        val icon = if (sun) R.drawable.ic_live_sun else R.drawable.ic_live_moon
        // the colour 3D moon or sun (rendered from Today's own shader) beside the words and on the Live Update's bar;
        // the status bar keeps the one-colour icon, as Android requires
        val ball = Icon.createWithResource(ctx, if (sun) R.drawable.live_sun_3d else R.drawable.live_moon_3d)
        val accent = if (sun) Color.rgb(0xF2, 0xA2, 0x1F) else Color.rgb(0xCF, 0xC3, 0xA6)
        val zh = f.zh
        val ram = f.ram
        // the flame of "Your body now": lit from 12 hours until the fast ends, past the goal too (0.250.0, Tengbo,
        // 2026-12-13: "就算达到目标了之后 也继续把火焰持续放在上面 直到结束"); until it lights, the clock time it will
        val lit = f.flame > 0 && now >= f.flame
        val stage = if (lit) l(zh, "Fat burning speeds up", "脂肪燃烧加快")
            else if (!reached && f.flame > 0 && f.flame < f.goal) l(zh, "Fat burning from ${hm(f.flame)}", "${hm(f.flame)} 起，脂肪燃烧加快")
            else null

        // far from the goal nothing counts; in the last 4 hours the countdown to the goal; after it the time fasted, counting up
        fun timer(b: Notification.Builder) = if (far) b.setShowWhen(false).setUsesChronometer(false) else b.setShowWhen(true).setUsesChronometer(true).apply {
            if (reached) setWhen(f.start) else setWhen(f.goal)
            if (Build.VERSION.SDK_INT >= 24) setChronometerCountDown(!reached)
        }

        // the lock screen of a locked phone shows only the app and the time
        val pub = timer(builder(ctx))
            .setSmallIcon(icon)
            .setContentTitle(ctx.getString(R.string.app_name))
            .build()

        val b = timer(builder(ctx))
            .setSmallIcon(icon)
            .setColor(accent)
            .setLargeIcon(ball)
            .setContentTitle(
                if (ram) (if (reached) l(zh, "Iftar time", "开斋时间到") else l(zh, "Iftar at ${hm(f.goal)}", "开斋 ${hm(f.goal)}"))
                else if (reached) l(zh, "Goal reached", "目标达成") else l(zh, "Ends at ${hm(f.goal)}", "结束于 ${hm(f.goal)}")
            )
            .setContentText(
                if (ram) l(zh, "Fajr ${hm(f.start)} · Iftar ${hm(f.goal)}", "晨礼 ${hm(f.start)} · 开斋 ${hm(f.goal)}")
                else if (reached) l(zh, "Goal ${hours(f.goalH, zh)} · reached ${hm(f.goal)}", "目标 ${hours(f.goalH, zh)} · ${hm(f.goal)} 达成")
                else l(zh, "Started ${hm(f.start)}", "${hm(f.start)} 开始")
            )
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(Notification.CATEGORY_PROGRESS)
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setPublicVersion(pub)
            .setContentIntent(today(ctx, 1))
        // a Ramadan fast is not ended by hand: sunset ends it, so it has no End fast
        if (!ram) b.addAction(Notification.Action.Builder(Icon.createWithResource(ctx, icon), l(zh, "End fast", "结束断食"), today(ctx, 2)).build())
        // the header: the stage of "Your body now" as a clock time, then the flame's words, which stay past the goal while
        // the flame is lit; "Goal reached" past the goal otherwise
        if (reached && !lit) b.setSubText(if (ram) l(zh, "Iftar time", "开斋时间到") else l(zh, "Goal reached", "目标达成")) else if (stage != null) b.setSubText(stage)

        if (Build.VERSION.SDK_INT >= 36 && !CURVE_EVERYWHERE) {
            // Android 16: a Live Update (status bar chip + the card on the lock screen), promoted by Android when allowed.
            // Redrawn 0.255.0 (Tengbo, 13 Dec 2026: "The lock screen widget on Android looks so bad"; picked "A · One Moon,
            // the stage on the bar", then had the Moon off the bar as on iPhone): two lines of words, one Moon (beside the
            // words, where iPhone has its disc; the bar is a plain line between two dots), no squares for sunrise and
            // sunset (the Moon turning into the Sun says it). Only Android's own card may be a Live Update, so the words,
            // the bar's colour and the Moon are all we draw. One colour since 0.256.0 (Tengbo, 14 Dec 2026: "I cant tell
            // which part of the line means which or what"; picked "A · One colour, one meaning"): the line only says how
            // far the fast has come from its start to its goal, as on iPhone; the stage is said in words.
            val first = if (sun) Color.rgb(0xF5, 0xD2, 0x8C) else Color.rgb(0xCF, 0xC3, 0xA6)
            b.setStyle(
                Notification.ProgressStyle()
                    .setStyledByProgress(true)
                    .setProgressSegments(listOf(Notification.ProgressStyle.Segment(MAX).setColor(first)))
                    .setProgress(p)
                    // a plain line between a dot at each end, as on iPhone's Lock Screen: nothing rides it (Tengbo, 13 Dec
                    // 2026: "why we use the moon on the Android bar tho, on iOS, its nothing")
                    .setProgressStartIcon(Icon.createWithResource(ctx, R.drawable.live_dot).setTint(first))
                    .setProgressEndIcon(Icon.createWithResource(ctx, R.drawable.live_dot).setTint(first))
            )
                // the Moon or Sun beside the words, where iPhone has its disc
                .setLargeIcon(ball)
                // the second line is the stage (as a clock time until the flame lights, then the app's own words); the
                // start time is the bar's left end, so it is not said again; the header keeps only the app's name
                .setSubText(null)
            if (ram) b.setContentText(l(zh, "Fajr ${hm(f.start)} · Iftar ${hm(f.goal)}", "晨礼 ${hm(f.start)} · 开斋 ${hm(f.goal)}"))
            else if (stage != null) b.setContentText(stage)
            else if (reached) b.setContentText(l(zh, "Goal ${hours(f.goalH, zh)} · reached ${hm(f.goal)}", "目标 ${hours(f.goalH, zh)} · ${hm(f.goal)} 达成"))
            else b.setContentText(l(zh, "Started ${hm(f.start)}", "${hm(f.start)} 开始"))
            // the chip: the goal time while it is far; near it Android shows the countdown there by itself
            if (far) b.setShortCriticalText(hm(f.goal))
            b.addExtras(Bundle().apply { putBoolean("android.requestPromotedOngoing", true) })
        } else {
            // Lightly's own curved line, between the start and goal times. Android keeps its own top line (the app's
            // name and the countdown) and the End fast button around it.
            val night = (ctx.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES
            val ballRes = if (sun) R.drawable.live_sun_3d else R.drawable.live_moon_3d
            // about as wide as the notification's content, so the picture is hardly scaled; the layout fits it to the real width
            val wide = (ctx.resources.configuration.screenWidthDp - 64).coerceIn(240, 420)
            val said = (if (stage != null) l(zh, "$stage. ", "$stage。") else "") +
                if (ram) l(zh, "Fajr ${hm(f.start)}. Iftar ${hm(f.goal)}.", "晨礼 ${hm(f.start)}。开斋 ${hm(f.goal)}。")
                else if (reached) l(zh, "Goal reached, ${hm(f.goal)}. Started ${hm(f.start)}.", "目标达成，${hm(f.goal)}。${hm(f.start)} 开始。")
                else l(zh, "Ends at ${hm(f.goal)}. Started ${hm(f.start)}.", "结束于 ${hm(f.goal)}。${hm(f.start)} 开始。")
            // the signs only in the opened notification (the closed one has no room under its line); past the goal too,
            // the flame lit, until the fast ends (0.250.0)
            fun views(layout: Int, width: Int, rise: Int, marks: List<Double>? = null) = RemoteViews(ctx.packageName, layout).apply {
                setImageViewBitmap(R.id.live_curve, curve(ctx, width, rise, p / MAX.toFloat(), night, ballRes, marks, lit))
                setTextViewText(R.id.live_start, hm(f.start))
                setTextViewText(R.id.live_goal, hm(f.goal))
                setContentDescription(R.id.live_root, said)
            }
            val big = views(R.layout.live_curve_big, wide, 14, f.marks.takeIf { it.isNotEmpty() }).apply {
                setTextViewText(R.id.live_start_label, if (ram) l(zh, "Fajr", "晨礼") else l(zh, "Started", "开始"))
                setTextViewText(R.id.live_goal_label, if (ram) l(zh, "Iftar", "开斋") else if (reached) l(zh, "Reached", "达成") else l(zh, "Ends", "结束"))
            }
            b.setStyle(Notification.DecoratedCustomViewStyle())
                // the closed notification has the times beside the line, so the line is shorter and flatter
                .setCustomContentView(views(R.layout.live_curve_small, wide - 112, 8))
                .setCustomBigContentView(big)
                // the moon or sun is on the line; beside it, it would only take the line's room
                .setLargeIcon(null as Icon?)
        }
        b.addExtras(Bundle().apply { putBoolean(FAST_EXTRA, true) })
        nm.notify(ID, b.build())
    }

    /**
     * Lightly's own curved line, as a picture (a notification can't draw): both ends low, the middle lifted by [riseDp],
     * a dot at each end, lit as far as the fast has got ([p], 0 to 1), with the moon or sun riding the lit end.
     * A curve like this moves evenly from left to right, so "lit up to the ball" is a straight cut at the ball.
     * With [marks] (0 to 1 along the line, -1 for none) the stage signs of "Your body now" hang under it, clear of the
     * ball: the calm waves, the sugar ring and the flame, which is filled once [flameLit] and an outline before (0.247.0
     * put a point on the line in their place; Tengbo, 2026-12-13, had them back: "还是把之前的图标加上来吧").
     */
    private fun curve(ctx: Context, widthDp: Int, riseDp: Int, p: Float, night: Boolean, ballRes: Int, marks: List<Double>? = null, flameLit: Boolean = false): Bitmap {
        val d = ctx.resources.displayMetrics.density
        val r = 10 * d // the ball
        val w = widthDp * d
        // room under the line for the signs, beyond the ball's own
        val below = if (marks != null) 14 * d else 0f
        val h = (riseDp + 2) * d + 2 * r + below
        val bmp = Bitmap.createBitmap(Math.round(w), Math.round(h), Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        // the ends leave room for the ball, which rests on them at the start and at the goal
        val x0 = r
        val x1 = w - r
        val y = h - r - d - below
        val t = p.coerceIn(0f, 1f)
        val bx = x0 + (x1 - x0) * t
        val by = y - 4 * riseDp * d * t * (1 - t)
        val path = Path().apply {
            moveTo(x0, y)
            // a quadratic curve passes halfway between its ends and its control point
            quadTo(w / 2, y - 2 * riseDp * d, x1, y)
        }
        val lit = if (night) Color.rgb(0xF4, 0xEF, 0xE2) else Color.rgb(0x1C, 0x1C, 0x1E)
        val line = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 4 * d
            strokeCap = Paint.Cap.ROUND
            color = if (night) Color.argb(0x40, 0xFF, 0xFF, 0xFF) else Color.argb(0x26, 0, 0, 0)
        }
        c.drawPath(path, line)
        line.color = lit
        c.save()
        c.clipRect(0f, 0f, bx, h)
        c.drawPath(path, line)
        c.restore()
        val dot = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = lit }
        c.drawCircle(x0, y, 4 * d, dot)
        c.drawCircle(x1, y, 4 * d, dot)
        // a clear gap around the ball, so it sits on the line on any notification colour
        c.drawCircle(bx, by, r + 2.5f * d, Paint(Paint.ANTI_ALIAS_FLAG).apply { xfermode = PorterDuffXfermode(PorterDuff.Mode.CLEAR) })
        ctx.getDrawable(ballRes)?.apply {
            setBounds(Math.round(bx - r), Math.round(by - r), Math.round(bx + r), Math.round(by + r))
            draw(c)
        }
        marks?.take(3)?.forEachIndexed { i, m ->
            if (m <= 0 || m >= 1) return@forEachIndexed
            val s = m.toFloat()
            val sx = x0 + (x1 - x0) * s
            // far enough under the line that the ball passes above them
            val sy = y - 4 * riseDp * d * s * (1 - s) + 21 * d
            // a sign the fast has passed is in the fire's colour, like Today's lit signs (0.251.0, Tengbo, 2026-12-13:
            // "小组件的图标 pass了之后 也要被点亮"); the ones ahead stay quiet
            val passed = p >= s
            val ink = if (passed) (if (night) Color.rgb(0xFF, 0xB0, 0x4A) else Color.rgb(0xB8, 0x56, 0x00))
                else if (night) Color.argb(0x8C, 0xF4, 0xEF, 0xE2) else Color.argb(0x73, 0x1C, 0x1C, 0x1E)
            if (i == 2 && (flameLit || passed)) {
                val size = 16 * d
                val fill = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.rgb(0xF2, 0x8A, 0x1B) }
                sign(c, sx, sy, size) { drawPath(flameSign(), fill) }
                fill.color = Color.rgb(0xFF, 0xD8, 0x4A)
                sign(c, sx, sy, size) { drawPath(flameHeart(), fill) }
            } else {
                val size = 13 * d
                val pen = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    style = Paint.Style.STROKE
                    strokeCap = Paint.Cap.ROUND
                    strokeJoin = Paint.Join.ROUND
                    // 1.35 dp on the screen: the sign is drawn in its own 24 by 24 box
                    strokeWidth = (if (passed) 1.6f else 1.35f) * d * 24 / size
                    color = ink
                }
                val (main, soft) = when (i) {
                    0 -> wavesSign() to null
                    1 -> sugarSign(false) to sugarSign(true)
                    else -> flameSign() to flameHeart()
                }
                sign(c, sx, sy, size) { drawPath(main, pen) }
                if (soft != null) {
                    pen.alpha = Math.round(Color.alpha(ink) * .55f)
                    sign(c, sx, sy, size) { drawPath(soft, pen) }
                }
            }
        }
        return bmp
    }

    // The stage signs of "Your body now": the same drawings as the app's (lib/ui/body_signs.dart), in a 24 by 24 box.
    // Drawn under the line here, and for the medium Home Screen widget's caption (HomeWidgets.kt).

    /**
     * One stage sign as a picture [sizeDp] across: "waves", "sugar" or "flame" (filled, in its own colours, as the
     * app's); the others an outline in [ink].
     */
    fun stageSign(ctx: Context, kind: String, ink: Int, sizeDp: Float): Bitmap {
        val d = ctx.resources.displayMetrics.density
        val size = sizeDp * d
        val bmp = Bitmap.createBitmap(Math.round(size), Math.round(size), Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        val cx = size / 2
        if (kind == "flame") {
            val fill = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.rgb(0xF2, 0x8A, 0x1B) }
            sign(c, cx, cx, size) { drawPath(flameSign(), fill) }
            fill.color = Color.rgb(0xFF, 0xD8, 0x4A)
            sign(c, cx, cx, size) { drawPath(flameHeart(), fill) }
            return bmp
        }
        val pen = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeCap = Paint.Cap.ROUND
            strokeJoin = Paint.Join.ROUND
            // 1.3 dp on the screen: the sign is drawn in its own 24 by 24 box
            strokeWidth = 1.3f * d * 24 / size
            color = ink
        }
        if (kind == "sugar") {
            sign(c, cx, cx, size) { drawPath(sugarSign(false), pen) }
            pen.alpha = Math.round(Color.alpha(ink) * .55f)
            sign(c, cx, cx, size) { drawPath(sugarSign(true), pen) }
        } else {
            sign(c, cx, cx, size) { drawPath(wavesSign(), pen) }
        }
        return bmp
    }

    /** Draws in a 24 by 24 box that is [size] across on the picture, centred on ([cx], [cy]). */
    private fun sign(c: Canvas, cx: Float, cy: Float, size: Float, draw: Canvas.() -> Unit) {
        c.save()
        c.translate(cx - size / 2, cy - size / 2)
        c.scale(size / 24, size / 24)
        c.draw()
        c.restore()
    }

    /** Two calm waves. */
    private fun wavesSign() = Path().apply {
        for (dy in listOf(0f, 6f)) {
            moveTo(3f, 9f + dy)
            cubicTo(6f, 6f + dy, 8f, 6f + dy, 11f, 9f + dy)
            cubicTo(14f, 12f + dy, 16f, 12f + dy, 21f, 9f + dy)
        }
    }

    /** The six-sided ring of a sugar, and the smaller ring inside it. */
    private fun sugarSign(inner: Boolean) = Path().apply {
        val pts = if (inner) floatArrayOf(12f, 8.5f, 15.5f, 10.5f, 15.5f, 14.5f, 12f, 16.5f, 8.5f, 14.5f, 8.5f, 10.5f)
            else floatArrayOf(12f, 3f, 19.5f, 7.5f, 19.5f, 16.5f, 12f, 21f, 4.5f, 16.5f, 4.5f, 7.5f)
        moveTo(pts[0], pts[1])
        for (k in 2 until pts.size step 2) lineTo(pts[k], pts[k + 1])
        close()
    }

    private fun flameSign() = Path().apply {
        moveTo(12f, 21f)
        cubicTo(8.4f, 21f, 5.5f, 18.3f, 5.5f, 14.7f)
        cubicTo(5.5f, 12.1f, 7.1f, 10.4f, 8.5f, 8.5f)
        cubicTo(9.8f, 6.6f, 10.8f, 5f, 11f, 3f)
        cubicTo(14f, 4.8f, 17.5f, 8.6f, 18.5f, 12.5f)
        cubicTo(19.4f, 16.8f, 16.2f, 21f, 12f, 21f)
        close()
    }

    /** The flame's heart. */
    private fun flameHeart() = Path().apply {
        moveTo(12f, 21f)
        cubicTo(10.3f, 21f, 9f, 19.7f, 9f, 18f)
        cubicTo(9f, 16.4f, 10.2f, 15.4f, 12f, 13f)
        cubicTo(13.8f, 15.4f, 15f, 16.4f, 15f, 18f)
        cubicTo(15f, 19.7f, 13.7f, 21f, 12f, 21f)
        close()
    }

    /**
     * The eating window (0.212.0; Tengbo, 2026-12-11: testers "forgot to go back to the app and to start fasting", picked
     * "A · Moon rests"): "Next fast 20:00" as a clock time, never a countdown, over "Last fast 16 h", with Start (starting
     * early is fine). At the planned time a quiet alarm turns it into "Time to fast" with Start, without a sound or buzz.
     * It goes once the fast it leads to would have reached its goal. Start opens the app with the fast running.
     */
    private fun postWindow(ctx: Context, f: Fast) {
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val now = System.currentTimeMillis()
        if (f.until in 1..now) return clear(ctx)
        schedule(ctx, f)
        if (!allowed(ctx)) return
        channel(ctx, f.zh)
        val zh = f.zh
        val due = now >= f.goal
        val sun = sun(f, now)
        val icon = if (sun) R.drawable.ic_live_sun else R.drawable.ic_live_moon
        val ball = Icon.createWithResource(ctx, if (sun) R.drawable.live_sun_3d else R.drawable.live_moon_3d)
        val accent = if (sun) Color.rgb(0xF2, 0xA2, 0x1F) else Color.rgb(0xCF, 0xC3, 0xA6)
        val pub = builder(ctx).setSmallIcon(icon).setShowWhen(false).setContentTitle(ctx.getString(R.string.app_name)).build()
        val last = if (f.lastH > 0) l(zh, "Last fast ${hours(f.lastH, zh)}", "上次断食 ${hours(f.lastH, zh)}") else ""
        val b = builder(ctx)
            .setSmallIcon(icon)
            .setColor(accent)
            .setLargeIcon(ball)
            .setShowWhen(false)
            .setUsesChronometer(false)
            .setContentTitle(if (due) l(zh, "Time to fast", "该开始断食了") else l(zh, "Next fast ${hm(f.goal)}", "下次断食 ${hm(f.goal)}"))
            .setContentText(if (due) l(zh, "Planned ${hm(f.goal)}", "计划 ${hm(f.goal)}") else last)
            .setSubText(if (due) null else l(zh, "Eating window", "进食时间"))
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(Notification.CATEGORY_REMINDER)
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setPublicVersion(pub)
            .setContentIntent(today(ctx, 1))
            .addAction(Notification.Action.Builder(Icon.createWithResource(ctx, icon), l(zh, "Start", "开始"), today(ctx, 3, "start")).build())
        nm.notify(ID, b.build())
    }

    /** The fast ended and was kept: how long it was, for 15 minutes, then it goes by itself. */
    private fun ended(ctx: Context, a: Map<String, Any?>) {
        prefs(ctx).edit().remove("fast").apply()
        cancelAlarm(ctx)
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val start = (a["start"] as? Number)?.toLong()
        val end = (a["end"] as? Number)?.toLong()
        if (start == null || end == null || !allowed(ctx)) return nm.cancel(ID)
        val zh = a["lang"] == "zh"
        channel(ctx, zh)
        val b = builder(ctx)
            .setSmallIcon(R.drawable.ic_live_moon)
            .setContentTitle(l(zh, "Fasted ${duration(end - start, zh)}", "已断食 ${duration(end - start, zh)}"))
            .setContentText("${hm(start)} – ${hm(end)}")
            .setShowWhen(false)
            .setOnlyAlertOnce(true)
            .setAutoCancel(true)
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setPublicVersion(builder(ctx).setSmallIcon(R.drawable.ic_live_moon).setContentTitle(ctx.getString(R.string.app_name)).build())
            .setContentIntent(today(ctx, 1))
        if (Build.VERSION.SDK_INT >= 26) b.setTimeoutAfter(15 * 60 * 1000L)
        nm.notify(ID, b.build())
    }

    private fun clear(ctx: Context) {
        prefs(ctx).edit().remove("fast").apply()
        cancelAlarm(ctx)
        (ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).cancel(ID)
    }

    // the quiet alarm that moves the bar while the app sleeps

    private fun alarm(ctx: Context) =
        PendingIntent.getBroadcast(ctx, 0, Intent(ctx, LiveTick::class.java), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)

    private fun cancelAlarm(ctx: Context) = (ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager).cancel(alarm(ctx))

    /**
     * At the goal and when the flame lights (as close as Android allows without the exact-alarm permission), when the
     * last 4 hours begin, else in 15 minutes; 30 after the goal.
     */
    private fun schedule(ctx: Context, f: Fast) {
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val now = System.currentTimeMillis()
        val pi = alarm(ctx)
        if (f.win) {
            // the eating window: on time at the planned start ("Time to fast"), then when it goes
            val at = listOf(f.goal, f.until).filter { it > now }.minOrNull() ?: return
            if (Build.VERSION.SDK_INT < 31 || am.canScheduleExactAlarms()) am.setExactAndAllowWhileIdle(AlarmManager.RTC, at, pi)
            else am.setWindow(AlarmManager.RTC, at, 60 * 1000L, pi)
            return
        }
        // the next moment that should show on time: the flame lighting, or the goal (the countdown turns into "Goal reached")
        val moment = listOf(f.flame, f.goal).filter { it > now }.minOrNull()
        if (moment != null && moment - now <= 15 * 60 * 1000L) {
            if (Build.VERSION.SDK_INT < 31 || am.canScheduleExactAlarms()) am.setExactAndAllowWhileIdle(AlarmManager.RTC, moment, pi)
            else am.setWindow(AlarmManager.RTC, moment, 60 * 1000L, pi)
        } else {
            var next = now + if (f.goal > now) 15 * 60 * 1000L else 30 * 60 * 1000L
            val near = f.goal - NEAR
            if (near > now && near < next) next = near // the countdown begins
            am.set(AlarmManager.RTC, next, pi)
        }
    }
}

/** Wakes quietly to move the running fast's bar and moon or sun (LiveFast.post). */
class LiveTick : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = LiveFast.post(context)
}
