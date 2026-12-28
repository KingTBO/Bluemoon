package app.fasting.fasting_app

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject
import kotlin.math.min

/**
 * The group's Home Screen widget on Android (0.263.0; Tengbo, 2026-12-14: "不打开App也看到朋友", picked "W2 头像" from
 * pictures; docs/widgets.md): the faces of one group, a gold ring round who is fasting, dim for who is not, over the
 * group's name and one line ("3 fasting now"). Small (2 by 2) and medium (4 by 2), beside the fast's own widgets
 * (HomeWidgets.kt), the same picture as on iPhone (GroupWidget in ios/LightlyLive/HomeWidgets.swift).
 *
 * The app hands over the group's name and, per person, a picture's name and one of four states
 * (lib/native/group_widget.dart) on the widgets' channel; never a name, hours, times or days in a row. It is kept in
 * the phone's settings file bluemoon_widgets. The phone cannot read the group without the app, so after "until" (three
 * hours after the app's last look, or midnight) nobody is marked and the line says how many people; one quiet alarm
 * redraws it then. The whole widget opens Friends.
 */
object GroupWidgets {
    private const val PREFS = "bluemoon_widgets"
    private const val TICK_CODE = 42

    private val faces = mapOf(
        "redsun" to R.drawable.face_redsun, "sunrise" to R.drawable.face_sunrise, "lantern" to R.drawable.face_lantern,
        "star" to R.drawable.face_star, "crescent" to R.drawable.face_crescent, "blue1" to R.drawable.face_blue1,
        "blue2" to R.drawable.face_blue2, "blue3" to R.drawable.face_blue3, "blue4" to R.drawable.face_blue4,
        "full" to R.drawable.face_full, "moon1" to R.drawable.face_moon1, "moon2" to R.drawable.face_moon2,
        "moon3" to R.drawable.face_moon3,
        // what an app before 0.329.0 left here, until the app is opened again (avatarOld in lib/core/avatar.dart)
        "stars" to R.drawable.face_star, "tea" to R.drawable.face_redsun, "drop" to R.drawable.face_blue4,
        "eclipse" to R.drawable.face_moon3,
    )

    /** What the app sent; [people]: a picture and f (fasting), r (goal reached), d (fasted today) or n. */
    class State(json: String?) {
        val ok: Boolean
        val zh: Boolean
        val name: String
        val until: Long
        val people: List<Pair<String, String>>

        init {
            val o = try { JSONObject(json ?: "") } catch (_: Exception) { JSONObject() }
            zh = o.optString("lang") == "zh"
            name = o.optString("name")
            until = o.optLong("until", 0L)
            val a = o.optJSONArray("people") ?: JSONArray()
            people = (0 until a.length()).mapNotNull { i ->
                val e = a.optJSONArray(i) ?: return@mapNotNull null
                if (e.length() < 2) null else Pair(e.optString(0), e.optString(1))
            }
            ok = people.isNotEmpty()
        }

        /** The line under the name at [t]: who is fasting while the look is fresh, else how many people. */
        fun line(t: Long, long: Boolean): String {
            val n = people.size
            if (t >= until) return if (zh) "$n 位朋友" else if (n == 1) "1 person" else "$n people"
            val f = people.count { it.second == "f" }
            val r = people.count { it.second == "r" }
            if (f + r == 0) return if (zh) "现在没人在断食" else "No one fasting right now"
            if (long && r > 0 && f == 0) return if (zh) "$r 人已到目标" else "$r reached goal"
            if (!long || r == 0) return if (zh) "${f + r} 人断食中" else "${f + r} fasting now"
            return if (zh) "$f 人断食中 · $r 人已到目标" else "$f fasting · $r reached goal"
        }
    }

    fun save(ctx: Context, json: String) {
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString("group", json).apply()
        update(ctx)
    }

    private fun ids(ctx: Context, am: AppWidgetManager) =
        listOf(GroupWidgetSmall::class.java to false, GroupWidgetMedium::class.java to true).map { (c, m) -> am.getAppWidgetIds(ComponentName(ctx, c)) to m }

    /** Whether a group widget is on the home screen: the app reads the group for it only then. */
    fun placed(ctx: Context): Boolean {
        val am = AppWidgetManager.getInstance(ctx) ?: return false
        return ids(ctx, am).any { it.first.isNotEmpty() }
    }

    /** Draws every placed group widget again, and sets the alarm for the moment the look goes stale. */
    fun update(ctx: Context) {
        val am = AppWidgetManager.getInstance(ctx) ?: return
        val s = State(ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString("group", null))
        val now = System.currentTimeMillis()
        var any = false
        for ((list, medium) in ids(ctx, am)) {
            for (id in list) {
                any = true
                am.updateAppWidget(id, views(ctx, s, now, medium))
            }
        }
        val alarm = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pi = PendingIntent.getBroadcast(
            ctx, TICK_CODE, Intent(ctx, GroupTick::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        if (any && s.ok && s.until > now) alarm.setAndAllowWhileIdle(AlarmManager.RTC, s.until + 500, pi) else alarm.cancel(pi)
    }

    fun views(ctx: Context, s: State, now: Long, medium: Boolean): RemoteViews {
        val v = RemoteViews(ctx.packageName, if (medium) R.layout.widget_group_medium else R.layout.widget_group_small)
        if (!s.ok) {
            v.setViewVisibility(R.id.gw_faces, View.INVISIBLE)
            v.setTextViewText(R.id.gw_cap, if (s.zh) "朋友" else "FRIENDS")
            v.setTextViewText(R.id.gw_line, if (s.zh) "打开 App 看看小组" else "Open the app to see your group")
            v.setInt(R.id.gw_line, "setMaxLines", 2)
        } else {
            v.setViewVisibility(R.id.gw_faces, View.VISIBLE)
            v.setImageViewBitmap(R.id.gw_faces, picture(ctx, s, now, medium))
            v.setTextViewText(R.id.gw_cap, if (s.zh) s.name else s.name.uppercase())
            v.setTextViewText(R.id.gw_line, s.line(now, medium))
            v.setInt(R.id.gw_line, "setMaxLines", 1)
        }
        val i = Intent(ctx, MainActivity::class.java).apply {
            action = Intent.ACTION_VIEW
            data = Uri.parse("${ctx.packageName}://friends")
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        v.setOnClickPendingIntent(R.id.gw_root, PendingIntent.getActivity(ctx, 4, i, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT))
        return v
    }

    /**
     * The faces as one picture, 310 by 44 dp for the medium widget (one row; smaller faces past six people) and 126 by
     * 77 dp for the small one (two rows of three; past six people the sixth place says how many more). At most 3x.
     */
    fun picture(ctx: Context, s: State, now: Long, medium: Boolean): Bitmap {
        val d = min(ctx.resources.displayMetrics.density, 3f)
        val stale = now >= s.until
        val people = if (stale) s.people.map { Pair(it.first, "d") } else s.people
        val w = if (medium) 310 else 126
        val h = if (medium) 44 else 77
        val b = Bitmap.createBitmap((w * d).toInt(), (h * d).toInt(), Bitmap.Config.ARGB_8888)
        val c = Canvas(b)
        val img = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        val ring = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeWidth = 1.6f * d; color = 0xFFF2C94C.toInt() }
        fun face(p: Pair<String, String>, x: Float, y: Float, size: Float) {
            // a cell is the face plus 3 dp all round for the ring
            val r = RectF((x + 3) * d, (y + 3) * d, (x + 3 + size) * d, (y + 3 + size) * d)
            val bmp = BitmapFactory.decodeResource(ctx.resources, faces[p.first] ?: R.drawable.face_crescent)
            img.alpha = if (p.second == "n") 87 else 255
            c.drawBitmap(bmp, null, r, img)
            bmp.recycle()
            if (p.second == "f" || p.second == "r") {
                val o = (3 - 0.8f) * d
                c.drawOval(RectF(r.left - o, r.top - o, r.right + o, r.bottom + o), ring)
            }
        }
        fun plus(n: Int, cx: Float, cy: Float, r: Float, ts: Float) {
            c.drawCircle(cx * d, cy * d, r * d, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = 0x1FFFFFFF })
            val t = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = 0xB3FFFFFF.toInt()
                textSize = ts * d
                textAlign = Paint.Align.CENTER
                typeface = ctx.resources.getFont(R.font.instrument_sans_semibold)
            }
            c.drawText("+$n", cx * d, cy * d - (t.ascent() + t.descent()) / 2, t)
        }
        if (medium) {
            // one row: past six the faces are smaller, and past eight the eighth place says how many more,
            // so the row (8 x 32 dp) fits the narrowest widget and the last face is never cut
            val size = if (people.size > 6) 24f else 38f
            val gap = if (people.size > 6) 2f else 8f
            val more = if (people.size > 8) people.size - 7 else 0
            val shown = if (more > 0) people.take(7) else people
            shown.forEachIndexed { i, p -> face(p, i * (size + 6 + gap), 0f, size) }
            if (more > 0) plus(more, 7 * (size + 6 + gap) + 3 + size / 2, 3 + size / 2, size / 2, 10f)
        } else {
            val more = if (people.size > 6) people.size - 5 else 0
            val shown = if (more > 0) people.take(5) else people
            shown.forEachIndexed { i, p -> face(p, (i % 3) * 42f, (i / 3) * 41f, 30f) }
            if (more > 0) plus(more, 2 * 42f + 18, 41f + 18, 15f, 12f)
        }
        return b
    }
}

/** The group's small widget (2 by 2). */
class GroupWidgetSmall : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) = GroupWidgets.update(context)
}

/** The group's medium widget (4 by 2). */
class GroupWidgetMedium : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) = GroupWidgets.update(context)
}

/** Redraws the group's widgets when the app's last look goes stale. */
class GroupTick : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = GroupWidgets.update(context)
}
