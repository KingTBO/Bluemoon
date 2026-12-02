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
 * That layout is why it is not a Live Update on Android 16 and newer: only Android's own styles may be one, and with it
 * goes the chip in the status bar. Tengbo chose the curve over the chip (CURVE_EVERYWHERE); the Live Update, with
 * Android's straight bar and marks at sunrise and sunset, is still here behind that switch.
 * Quiet at the start, a countdown near the end: with more than 4 hours left nothing counts; in the last 4 hours the
 * notification's own countdown runs (it counts by itself). The line and the moon or sun move when the app ticks (every minute while it is open) or when a quiet alarm
 * wakes it (about every 15 minutes, when the last 4 hours begin, and at the goal). At the goal it changes to "Goal
 * reached" and counts up, without a sound (pick 3A: the goal is shown once, then quiet).
 * End fast opens Today (<app id>://today), where ending stays a hold. Only the start, the goal and the language are kept.
 */
object LiveFast {
    private const val CHANNEL = "live_fast"
    private const val ID = 7301
    private const val PREFS = "lightly_live"
    private const val ASK_CODE = 7302
    private const val MAX = 1000
    /** The last stretch before the goal, when the countdown shows. */
    private const val NEAR = 4 * 60 * 60 * 1000L
    /**
     * The app's own curved line on Android 16 and newer too, which gives up the Live Update and its status bar chip.
     * Tengbo's pick on 2 Dec 2026 ("B · Curved line everywhere", knowing the chip goes). False brings the chip back,
     * with Android's straight bar and a dot at each end.
     */
    private const val CURVE_EVERYWHERE = true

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

    private class Fast(val start: Long, val goal: Long, val goalH: Double, val zh: Boolean, val sky: List<Pair<Long, Boolean>>)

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
            .put("sky", sky)
        prefs(ctx).edit().putString("fast", o.toString()).apply()
    }

    private fun saved(ctx: Context): Fast? {
        val s = prefs(ctx).getString("fast", null) ?: return null
        return try {
            val o = JSONObject(s)
            val arr = o.getJSONArray("sky")
            val sky = (0 until arr.length()).map { arr.getJSONArray(it).let { p -> p.getLong(0) to (p.getInt(1) == 1) } }
            Fast(o.getLong("start"), o.getLong("goal"), o.getDouble("goalH"), o.getString("lang") == "zh", sky)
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
    private fun today(ctx: Context, code: Int): PendingIntent {
        val i = Intent(ctx, MainActivity::class.java).apply {
            action = Intent.ACTION_VIEW
            data = Uri.parse("${ctx.packageName}://today")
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
            .setContentTitle(if (reached) l(zh, "Goal reached", "目标达成") else l(zh, "Goal at ${hm(f.goal)}", "目标 ${hm(f.goal)}"))
            .setContentText(
                if (reached) l(zh, "Goal ${hours(f.goalH, zh)} · reached ${hm(f.goal)}", "目标 ${hours(f.goalH, zh)} · ${hm(f.goal)} 达成")
                else l(zh, "Started ${hm(f.start)}", "${hm(f.start)} 开始")
            )
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(Notification.CATEGORY_PROGRESS)
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setPublicVersion(pub)
            .setContentIntent(today(ctx, 1))
            .addAction(Notification.Action.Builder(Icon.createWithResource(ctx, icon), l(zh, "End fast", "结束断食"), today(ctx, 2)).build())

        if (Build.VERSION.SDK_INT >= 36 && !CURVE_EVERYWHERE) {
            // Android 16: a Live Update (status bar chip + the bar on the lock screen), promoted by Android when allowed
            val points = f.sky
                .filter { it.first > f.start && it.first < f.goal }
                .map { (t, rise) ->
                    Notification.ProgressStyle.Point(((t - f.start) * MAX / total).toInt().coerceIn(1, MAX - 1))
                        .setColor(if (rise) Color.rgb(0xFF, 0xD0, 0x45) else Color.rgb(0x8E, 0x8E, 0x93))
                }
            b.setStyle(
                Notification.ProgressStyle()
                    .setStyledByProgress(true)
                    .setProgressSegments(listOf(Notification.ProgressStyle.Segment(MAX).setColor(accent)))
                    .setProgressPoints(points)
                    .setProgress(p)
                    // the sun or moon rides the line, between a dot at each end (Tengbo, 2 Dec 2026)
                    .setProgressTrackerIcon(ball)
                    .setProgressStartIcon(Icon.createWithResource(ctx, R.drawable.live_dot).setTint(accent))
                    .setProgressEndIcon(Icon.createWithResource(ctx, R.drawable.live_dot).setTint(accent))
            )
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
            val said = if (reached) l(zh, "Goal reached, ${hm(f.goal)}. Started ${hm(f.start)}.", "目标达成，${hm(f.goal)}。${hm(f.start)} 开始。")
                else l(zh, "Goal at ${hm(f.goal)}. Started ${hm(f.start)}.", "目标 ${hm(f.goal)}。${hm(f.start)} 开始。")
            fun views(layout: Int, width: Int, rise: Int) = RemoteViews(ctx.packageName, layout).apply {
                setImageViewBitmap(R.id.live_curve, curve(ctx, width, rise, p / MAX.toFloat(), night, ballRes))
                setTextViewText(R.id.live_start, hm(f.start))
                setTextViewText(R.id.live_goal, hm(f.goal))
                setContentDescription(R.id.live_root, said)
            }
            val big = views(R.layout.live_curve_big, wide, 14).apply {
                setTextViewText(R.id.live_start_label, l(zh, "Started", "开始"))
                setTextViewText(R.id.live_goal_label, l(zh, "Goal", "目标"))
            }
            b.setStyle(Notification.DecoratedCustomViewStyle())
                // the closed notification has the times beside the line, so the line is shorter and flatter
                .setCustomContentView(views(R.layout.live_curve_small, wide - 112, 8))
                .setCustomBigContentView(big)
                // the moon or sun is on the line; beside it, it would only take the line's room
                .setLargeIcon(null as Icon?)
            if (reached) b.setSubText(l(zh, "Goal reached", "目标达成"))
        }
        nm.notify(ID, b.build())
    }

    /**
     * Lightly's own curved line, as a picture (a notification can't draw): both ends low, the middle lifted by [riseDp],
     * a dot at each end, lit as far as the fast has got ([p], 0 to 1), with the moon or sun riding the lit end.
     * A curve like this moves evenly from left to right, so "lit up to the ball" is a straight cut at the ball.
     */
    private fun curve(ctx: Context, widthDp: Int, riseDp: Int, p: Float, night: Boolean, ballRes: Int): Bitmap {
        val d = ctx.resources.displayMetrics.density
        val r = 10 * d // the ball
        val w = widthDp * d
        val h = (riseDp + 2) * d + 2 * r
        val bmp = Bitmap.createBitmap(Math.round(w), Math.round(h), Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        // the ends leave room for the ball, which rests on them at the start and at the goal
        val x0 = r
        val x1 = w - r
        val y = h - r - d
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
        return bmp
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
     * At the goal (as close as Android allows without the exact-alarm permission), when its last 4 hours begin, else in
     * 15 minutes; 30 after the goal.
     */
    private fun schedule(ctx: Context, f: Fast) {
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val now = System.currentTimeMillis()
        val pi = alarm(ctx)
        if (f.goal > now && f.goal - now <= 15 * 60 * 1000L) {
            // the goal moment: the countdown turns into "Goal reached"
            if (Build.VERSION.SDK_INT < 31 || am.canScheduleExactAlarms()) am.setExactAndAllowWhileIdle(AlarmManager.RTC, f.goal, pi)
            else am.setWindow(AlarmManager.RTC, f.goal, 60 * 1000L, pi)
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
