package app.fasting.fasting_app

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.net.Uri
import android.os.Build
import android.view.View
import android.widget.RemoteViews
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import kotlin.math.max
import kotlin.math.min

/**
 * Bluemoon's Home Screen widgets on Android (docs/widgets.md; Tengbo, 2026-12-11: 轻伴's first, then Bluemoon's in the
 * native-app work). Two sizes, the same as on iPhone: small (2 by 2) and medium (4 by 2). Today's night or day sky, the
 * real Moon or Sun filling with Today's wedge, and the time left. The app hands over what Today knows
 * (lib/native/home_widgets.dart, HomeWidgets.payload, the same words the iPhone extension reads) on the channel
 * app.fasting/widgets; it is kept in the phone's own settings file bluemoon_widgets and never leaves it.
 *
 * The time is written in minutes, never seconds ("4 h 12 m left", as on the iPhone widgets), so while a fast runs the
 * widget is drawn again by a quiet alarm on each minute its words change (not a wake-up alarm: with the screen off
 * nothing is drawn). Otherwise the disc, the words and the sky are redrawn at the moments they change: sunrise,
 * sunset, the goal, the end of the eating window, the planned start, and every six hours.
 *
 * Rules kept from the design (docs/widgets.md): no End button anywhere (ending is a hold in the app); Start only on the
 * medium widget and only when nothing runs; nothing changes colour after the goal; the eating window shows the clock
 * time of the next fast, never a countdown; the whole widget opens Today.
 */
object HomeWidgets {
    private const val PREFS = "bluemoon_widgets"
    const val ACTION_TICK = "app.fasting.widgets.TICK"
    private const val TICK_CODE = 41
    private const val IDLE_REFRESH = 6 * 60 * 60 * 1000L

    fun attach(ctx: Context, messenger: BinaryMessenger) {
        MethodChannel(messenger, "app.fasting/widgets").setMethodCallHandler { call, result ->
            when (call.method) {
                "state" -> {
                    prefs(ctx).edit().putString("state", call.arguments as? String ?: "").apply()
                    update(ctx)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun prefs(ctx: Context): SharedPreferences = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    /** What the app sent, as lib/native/home_widgets.dart writes it (times in milliseconds since 1970). */
    class State(json: String?) {
        val zh: Boolean
        val first: Boolean
        val start: Long
        val goal: Long
        val ram: Boolean
        val rest: Double
        val restUntil: Long
        val lastMin: Int
        val next: Long
        val plan: String
        val planH: Int
        val quiet: Boolean
        /** the sunrises (true) and sunsets (false), oldest first */
        val sky: List<Pair<Long, Boolean>>
        /**
         * the stages of "Your body now" inside this fast (0.247.0): when each begins, its sign ("waves", "sugar",
         * "flame") and its name in the app's language; empty where the app sends none (Care mode, Ramadan, no fast)
         */
        val stages: List<Triple<Long, String, String>>

        init {
            val o = try { JSONObject(json ?: "") } catch (_: Exception) { JSONObject() }
            zh = o.optString("lang") == "zh"
            first = o.has("first")
            start = o.optLong("start", 0L)
            goal = o.optLong("goal", 0L)
            ram = o.has("ram")
            rest = o.optDouble("rest", 0.0)
            restUntil = o.optLong("restUntil", 0L)
            lastMin = o.optInt("lastMin", 0)
            next = o.optLong("next", 0L)
            plan = o.optString("plan", "16:8")
            planH = o.optInt("planH", 16)
            quiet = o.has("quiet")
            val arr = o.optJSONArray("sky") ?: JSONArray()
            sky = (0 until arr.length()).mapNotNull { i ->
                val e = arr.optJSONArray(i) ?: return@mapNotNull null
                if (e.length() < 2) null else Pair(e.getLong(0), e.getInt(1) == 1)
            }
            val st = o.optJSONArray("stages") ?: JSONArray()
            stages = (0 until st.length()).mapNotNull { i ->
                val e = st.optJSONObject(i) ?: return@mapNotNull null
                if (!e.has("at") || !e.has("k") || !e.has("n")) null else Triple(e.getLong("at"), e.getString("k"), e.getString("n"))
            }
        }

        /** The stage at [t] (the last one begun): its sign and name; null before the first, or with none. */
        fun stage(t: Long): Pair<String, String>? = stages.lastOrNull { it.first <= t }?.let { Pair(it.second, it.third) }

        /** Night or day at [t]: the last turn of the sky before it (none known: 6 in the evening to 6 in the morning). */
        fun night(t: Long): Boolean {
            val last = sky.lastOrNull { it.first <= t }
            if (last != null) return !last.second
            val h = ((t + java.util.TimeZone.getDefault().getOffset(t)) / 3600000L % 24).toInt()
            return h < 6 || h >= 18
        }
    }

    /** What the widget shows at [t], the same four cases as the iPhone extension (WidgetPhase). */
    sealed class Phase {
        /** a running fast: how full the disc is, done = past the goal */
        class Fast(val p: Double, val done: Boolean) : Phase()
        /** the eating window: the disc rests as full as the last fast left it, the next fast at a clock time */
        class Eat(val p: Double, val next: Long) : Phase()
        object Ready : Phase()
        object Quiet : Phase()

        companion object {
            fun of(s: State, t: Long): Phase {
                if (s.start > 0 && s.goal > s.start) {
                    val p = min(max((t - s.start).toDouble() / (s.goal - s.start), 0.0), 1.0)
                    return Fast(p, t >= s.goal)
                }
                if (s.quiet) return Quiet
                if (s.rest > 0 && s.restUntil > t) {
                    val n = if (s.next > 0) s.next else s.restUntil
                    if (t < n) return Eat(s.rest, n)
                }
                return Ready
            }
        }
    }

    /** Draws every placed widget again and sets the alarm for the next change. */
    fun update(ctx: Context) {
        val am = AppWidgetManager.getInstance(ctx) ?: return
        val s = State(prefs(ctx).getString("state", null))
        val now = System.currentTimeMillis()
        var any = false
        for ((cls, medium) in listOf(HomeWidgetSmall::class.java to false, HomeWidgetMedium::class.java to true)) {
            for (id in am.getAppWidgetIds(ComponentName(ctx, cls))) {
                any = true
                am.updateAppWidget(id, views(ctx, s, now, medium))
            }
        }
        schedule(ctx, s, now, any)
    }

    /** The next moment the picture changes, by a quiet alarm (none while no widget is placed). */
    private fun schedule(ctx: Context, s: State, now: Long, any: Boolean) {
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pi = PendingIntent.getBroadcast(
            ctx, TICK_CODE, Intent(ctx, WidgetTick::class.java).setAction(ACTION_TICK),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        if (!any) {
            am.cancel(pi)
            return
        }
        val fasting = s.start > 0 && s.goal > s.start
        // while a fast runs the time is written in minutes (never seconds), so the widget is drawn again on each minute
        // the words change; otherwise at the next turn of the sky, the end of the eating window or the next start
        var next = if (fasting) now + 60_000L - Math.floorMod(now - s.goal, 60_000L) + 500 else now + IDLE_REFRESH
        val events = s.sky.map { it.first } + listOf(s.goal, s.restUntil, s.next)
        for (e in events) if (e > now + 1000 && e < next) next = e
        // RTC, not a wake-up alarm: while the screen is off nothing is drawn, and the first alarm after it comes on
        // brings the widget up to date
        if (fasting && (Build.VERSION.SDK_INT < 31 || am.canScheduleExactAlarms())) {
            am.setExact(AlarmManager.RTC, next, pi)
        } else if (fasting) {
            am.setWindow(AlarmManager.RTC, next, 20_000L, pi)
        } else {
            am.setAndAllowWhileIdle(AlarmManager.RTC, next, pi)
        }
    }

    private fun l(zh: Boolean, en: String, cn: String) = if (zh) cn else en

    private fun hm(ms: Long) = SimpleDateFormat("HH:mm", Locale.ROOT).format(Date(ms))

    /** "16 h 30 m" / "16 小时 30 分" */
    private fun span(min: Int, zh: Boolean) = if (min < 60) l(zh, "$min m", "$min 分") else l(zh, "${min / 60} h ${min % 60} m", "${min / 60} 小时 ${min % 60} 分")

    /**
     * Today, where End fast is a hold; Start in the eating window (lib/native/live.dart, startFromLink); or "body": the
     * "Your body now" sheet over Today while a fast runs, Today alone otherwise (0.247.0, openBody).
     */
    private fun open(ctx: Context, code: Int, host: String): PendingIntent {
        val i = Intent(ctx, MainActivity::class.java).apply {
            action = Intent.ACTION_VIEW
            data = Uri.parse("${ctx.packageName}://$host")
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        return PendingIntent.getActivity(ctx, code, i, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
    }

    /** The widget at [now]: the sky and the disc as one picture, the words over it. */
    fun views(ctx: Context, s: State, now: Long, medium: Boolean): RemoteViews {
        val zh = s.zh
        val ph = Phase.of(s, now)
        val night = s.night(now)
        val v = RemoteViews(ctx.packageName, if (medium) R.layout.widget_medium else R.layout.widget_small)
        val p: Double? = when (ph) {
            is Phase.Fast -> ph.p
            is Phase.Eat -> ph.p
            else -> null
        }
        // the sky is a drawable and only the disc is a picture: the whole sky drawn as one bitmap was up to 2 MB on a
        // sharp screen, over Android's limit for one widget update (about 1 MB), sent each minute, and the widgets
        // flashed, went blank or stopped (Tengbo, 2026-12-12: "they are all very glitching")
        v.setImageViewResource(R.id.wg_sky, if (!night) R.drawable.widget_sky_day else if (medium) R.drawable.widget_sky_night_medium else R.drawable.widget_sky_night_small)
        v.setImageViewBitmap(R.id.wg_disc, disc(ctx, medium, night, p))
        val ink = if (night) 0xFFF4EFE2.toInt() else 0xFF1C1C1E.toInt()
        for (id in listOf(R.id.wg_cap, R.id.wg_big, R.id.wg_sub, R.id.wg_line)) v.setTextColor(id, ink)
        // before the goal's clock time: "Ends at 02:00", past it "Reached 02:00"; never "Goal 02:00", which reads like a
        // timer (Tengbo, 2026-12-12, picked "Ends at 13:35")
        val done = ph is Phase.Fast && ph.done
        val goalWord = if (done) l(zh, "Reached", "达成于") else if (s.ram) l(zh, "Iftar at", "开斋") else l(zh, "Ends at", "结束于")
        var cap: String
        var big: String? = null
        var sub: String
        var line: String? = null
        // the stage of "Your body now" under the time (0.247.0): its sign and name, a link to the sheet in the app
        var stage: Pair<String, String>? = null
        var startButton = false
        when (ph) {
            is Phase.Fast -> {
                // minutes, never seconds: "4 h 12 m left", then past the goal "16 h 48 m fasted" (the minute rounds up
                // before the goal, so it never says 0 m left while time is left)
                val mins = if (ph.done) ((now - s.start) / 60_000L).toInt() else ((s.goal - now + 59_999L) / 60_000L).toInt()
                val t = span(mins, zh)
                cap = if (ph.done) l(zh, "GOAL REACHED", "已到目标 · 已断食") else l(zh, "FASTING", "断食中 · 还剩")
                if (medium) {
                    big = t
                    sub = if (zh) "$goalWord ${hm(s.goal)}" else "${if (ph.done) "fasted" else "left"} · $goalWord ${hm(s.goal)}"
                } else {
                    big = if (zh) t else if (ph.done) "$t fasted" else "$t left"
                    sub = "$goalWord ${hm(s.goal)}"
                }
                val h = ((s.goal - s.start) / 3600000.0)
                val same = h == Math.rint(h) && h.toInt() == s.planH
                line = if (same) l(zh, "Started ${hm(s.start)} · ${s.plan}", "${hm(s.start)} 开始 · ${s.plan}") else l(zh, "Started ${hm(s.start)}", "${hm(s.start)} 开始")
                // until the goal only, and never a stage beyond the plan (the app sends none)
                if (!ph.done) stage = s.stage(now)
            }
            is Phase.Eat -> {
                big = hm(ph.next)
                if (medium) {
                    cap = l(zh, "EATING WINDOW", "进食窗口")
                    sub = l(zh, "Next fast", "下一次断食")
                } else {
                    cap = l(zh, "NEXT FAST", "下一次断食")
                    sub = if (s.lastMin > 0) l(zh, "Last fast ${span(s.lastMin, false)}", "上次 ${span(s.lastMin, true)}") else ""
                }
                startButton = true
            }
            Phase.Ready -> {
                cap = if (s.first) l(zh, "FIRST FAST", "首次断食") else l(zh, "READY", "准备好了")
                big = s.plan
                sub = l(zh, "${s.planH} hours", "${s.planH} 小时")
                startButton = true
            }
            Phase.Quiet -> {
                cap = l(zh, "TODAY", "今天")
                big = l(zh, "Rest", "休息")
                sub = l(zh, "No fast today", "今天不用断食")
            }
        }
        v.setTextViewText(R.id.wg_big, big ?: "")
        v.setTextViewText(R.id.wg_cap, cap)
        v.setTextViewText(R.id.wg_sub, sub)
        v.setViewVisibility(R.id.wg_sub, if (sub.isEmpty()) View.GONE else View.VISIBLE)
        if (medium) {
            val st = stage
            if (st != null) {
                // Tengbo picked "A · tap the stage line only" (2026-12-13): this row opens "Your body now", the rest Today
                val lit = st.first == "flame"
                val fire = if (night) 0xFFFFB04A.toInt() else 0xFFB85600.toInt()
                v.setTextViewText(R.id.wg_line, st.second)
                v.setTextColor(R.id.wg_line, if (lit) fire else ink)
                v.setFloat(R.id.wg_line, "setAlpha", if (lit) 1f else 0.6f)
                v.setImageViewBitmap(R.id.wg_sign, LiveFast.stageSign(ctx, st.first, if (night) 0x99F4EFE2.toInt() else 0x991C1C1E.toInt(), if (lit) 14f else 13f))
                v.setViewVisibility(R.id.wg_sign, View.VISIBLE)
                v.setViewVisibility(R.id.wg_stage, View.VISIBLE)
                v.setOnClickPendingIntent(R.id.wg_stage, open(ctx, 3, "body"))
            } else {
                v.setTextViewText(R.id.wg_line, line ?: "")
                v.setFloat(R.id.wg_line, "setAlpha", 0.55f)
                v.setViewVisibility(R.id.wg_sign, View.GONE)
                v.setViewVisibility(R.id.wg_stage, if (line == null) View.GONE else View.VISIBLE)
            }
            v.setViewVisibility(R.id.wg_start, if (startButton) View.VISIBLE else View.GONE)
            v.setTextViewText(R.id.wg_start, l(zh, "Start fast", "开始断食"))
            v.setOnClickPendingIntent(R.id.wg_start, open(ctx, 2, "start"))
        }
        v.setOnClickPendingIntent(R.id.wg_root, open(ctx, 1, "today"))
        return v
    }

    /**
     * The Moon or the Sun, the small widget's 68 dp across (its centre at (114, 44) of the design's 158), the medium's 112
     * (at (84, 79)); the layouts place it. [p] = how far the fast has come (lit from 12 o'clock back round, as on Today);
     * null = the waiting disc, whole and dim. Drawn at the screen's sharpness, at most 3x: 0.17 MB small, 0.45 MB medium.
     */
    fun disc(ctx: Context, medium: Boolean, night: Boolean, p: Double?): Bitmap {
        val d = min(ctx.resources.displayMetrics.density, 3f)
        val r = (if (medium) 56 else 34) * d
        val size = (2 * r).toInt()
        val b = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val c = Canvas(b)
        val cx = size / 2f
        val cy = size / 2f
        val rect = RectF(cx - r, cy - r, cx + r, cy + r)
        val lit = BitmapFactory.decodeResource(ctx.resources, if (night) R.drawable.widget_moon else R.drawable.widget_sun)
        val dark = BitmapFactory.decodeResource(ctx.resources, if (night) R.drawable.widget_moon_dark else R.drawable.widget_sun_dark)
        val img = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        if (p == null) {
            img.alpha = 66
            c.drawBitmap(lit, null, rect, img)
        } else {
            c.drawBitmap(dark, null, rect, img)
            if (p >= 0.999) {
                c.drawBitmap(lit, null, rect, img)
            } else if (p > 0.001) {
                // lit from 12 o'clock, counterclockwise, as far as the fast has got
                val wedge = Path().apply {
                    moveTo(cx, cy)
                    arcTo(RectF(cx - r - 2, cy - r - 2, cx + r + 2, cy + r + 2), (-90 - 360 * p).toFloat(), (360 * p).toFloat())
                    close()
                }
                c.save()
                c.clipPath(wedge)
                c.drawBitmap(lit, null, rect, img)
                c.restore()
            }
        }
        lit.recycle()
        dark.recycle()
        return b
    }
}

/** The small widget (2 by 2). */
class HomeWidgetSmall : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) = HomeWidgets.update(context)
    override fun onDisabled(context: Context) = HomeWidgets.update(context)
}

/** The medium widget (4 by 2), the one with Start. */
class HomeWidgetMedium : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) = HomeWidgets.update(context)
    override fun onDisabled(context: Context) = HomeWidgets.update(context)
}

/** Wakes quietly to move the disc and the words (HomeWidgets.update). */
class WidgetTick : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = HomeWidgets.update(context)
}
