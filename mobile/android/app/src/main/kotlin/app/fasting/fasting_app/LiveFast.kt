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
import android.graphics.Color
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.Build
import android.os.Bundle
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * The Android side of lib/native/live.dart: the running fast as an ongoing notification. On Android 16 it is a Live Update,
 * with a chip in the status bar and a progress bar that fills to the goal (with marks at sunrise and sunset). On older phones
 * it is an ordinary ongoing notification with a progress bar.
 *
 * It is drawn as a journey (Tengbo's pick "A · Route", 2 Dec 2026): the bar runs from the start to the goal, the moon or
 * sun rides along it, and the full sun or moon of the goal's hour waits at its end. Quiet at the start, a countdown near
 * the end: with more than 4 hours left it says "Goal at 11:00" and the chip shows that time, with nothing counting; in
 * the last 4 hours the notification's own countdown runs (it counts by itself). The bar and the moon or sun move when the
 * app ticks (every minute while it is open) or when a quiet alarm wakes it (about every 15 minutes, when the last 4 hours
 * begin, and at the goal). At the goal it changes to "Goal reached" and counts up, without a sound (pick 3A: the goal is
 * shown once, then quiet).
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
        // the full sun or moon that will be in the sky at the goal: the end of the line
        val goalBall = Icon.createWithResource(ctx, if (sun(f, f.goal)) R.drawable.live_sun_3d else R.drawable.live_moon_3d)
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

        if (Build.VERSION.SDK_INT >= 36) {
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
                    .setProgressTrackerIcon(ball)
                    .setProgressEndIcon(goalBall)
            )
            // the chip: the goal time while it is far; near it Android shows the countdown there by itself
            if (far) b.setShortCriticalText(hm(f.goal))
            b.addExtras(Bundle().apply { putBoolean("android.requestPromotedOngoing", true) })
        } else {
            b.setProgress(MAX, p, false)
        }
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
