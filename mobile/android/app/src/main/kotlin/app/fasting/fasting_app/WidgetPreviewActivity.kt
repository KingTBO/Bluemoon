package app.fasting.fasting_app

import android.app.Activity
import android.graphics.Color
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.view.Gravity
import android.view.ViewGroup
import android.widget.FrameLayout
import android.widget.LinearLayout

/**
 * The widgets' own views (HomeWidgets.views, the RemoteViews the launcher draws) on a plain screen, for the emulator
 * pictures (tool/widget_shot.sh): a script cannot put a widget on a launcher's home screen, so this draws the same
 * views at their design sizes, the small one over the medium one, on a dark wallpaper. Started with
 * `am start --es state '<json>' [--ei when <ms>]` (or `--es group '<json>'` for the group's widgets); the json is what the app hands over (HomeWidgets.State). Not
 * exported: only adb as root reaches it. It is never opened by the app.
 */
class WidgetPreviewActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val json = intent.getStringExtra("state")
        val now = intent.getLongExtra("when", 0L).takeIf { it > 0 } ?: System.currentTimeMillis()
        val d = resources.displayMetrics.density
        val s = HomeWidgets.State(json)
        val col = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            background = GradientDrawable(GradientDrawable.Orientation.TL_BR, intArrayOf(0xFF6C7A8F.toInt(), 0xFF3B4357.toInt(), 0xFF2A2F3F.toInt()))
            setPadding(0, (90 * d).toInt(), 0, 0)
        }
        fun add(medium: Boolean) {
            val box = FrameLayout(this).apply {
                clipToOutline = true
                background = GradientDrawable().apply { cornerRadius = 22 * d; setColor(Color.BLACK) }
            }
            val v = HomeWidgets.views(this, s, now, medium).apply(this, box)
            box.addView(v, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
            col.addView(box, LinearLayout.LayoutParams(((if (medium) 338 else 158) * d).toInt(), (158 * d).toInt()).apply { topMargin = (22 * d).toInt() })
        }
        // --es group '<json>' draws the group's widgets instead (GroupWidgets.views, lib/native/group_widget.dart)
        val group = intent.getStringExtra("group")
        fun addGroup(medium: Boolean) {
            val box = FrameLayout(this).apply {
                clipToOutline = true
                background = GradientDrawable().apply { cornerRadius = 22 * d; setColor(Color.BLACK) }
            }
            val v = GroupWidgets.views(this, GroupWidgets.State(group), now, medium).apply(this, box)
            box.addView(v, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
            col.addView(box, LinearLayout.LayoutParams(((if (medium) 338 else 158) * d).toInt(), (158 * d).toInt()).apply { topMargin = (22 * d).toInt() })
        }
        if (group != null) {
            addGroup(false)
            addGroup(true)
        } else {
            add(false)
            add(true)
        }
        setContentView(col)
    }
}
