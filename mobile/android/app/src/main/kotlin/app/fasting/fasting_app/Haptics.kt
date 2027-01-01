package app.fasting.fasting_app

import android.app.Activity
import android.content.Context
import android.media.AudioAttributes
import android.os.Build
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.view.HapticFeedbackConstants
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * Vibration that behaves like the system keyboard (docs/haptics.md, TEEBO 2026-11-03): it keeps working when the phone is
 * on silent, and only the app's own Vibration switch (checked in lib/native/haptics.dart) turns it off.
 * Short taps use the system touch-feedback path (View.performHapticFeedback); patterns use the vibrator with TOUCH usage.
 * Neither looks at the ringer, so silent and vibrate-only modes do not stop them. The phone's own "touch feedback" setting still applies.
 */
object Haptics {
    fun attach(activity: Activity, messenger: BinaryMessenger) {
        MethodChannel(messenger, "app.fasting/haptics").setMethodCallHandler { call, result ->
            when (call.method) {
                "play" -> {
                    val kind = call.argument<String>("kind") ?: ""
                    val pattern = call.argument<List<Int>>("pattern") ?: emptyList()
                    activity.runOnUiThread {
                        try {
                            if (!tap(activity, kind)) wave(activity, pattern)
                        } catch (_: Exception) {
                        }
                    }
                    result.success(null)
                }
                "info" -> result.success(mapOf("sdk" to Build.VERSION.SDK_INT, "hasVibrator" to (vibrator(activity)?.hasVibrator() ?: false)))
                else -> result.notImplemented()
            }
        }
    }

    /** One of the fixed kinds (select, light, hour, medium). Returns false for the patterned ones. */
    private fun tap(activity: Activity, kind: String): Boolean {
        val c = when (kind) {
            "select" -> if (Build.VERSION.SDK_INT >= 34) HapticFeedbackConstants.SEGMENT_FREQUENT_TICK else HapticFeedbackConstants.CLOCK_TICK
            "light" -> HapticFeedbackConstants.KEYBOARD_TAP
            "hour" -> HapticFeedbackConstants.CLOCK_TICK
            "medium" -> if (Build.VERSION.SDK_INT >= 30) HapticFeedbackConstants.CONFIRM else HapticFeedbackConstants.LONG_PRESS
            else -> return false
        }
        val view = activity.window?.decorView ?: return false
        return view.performHapticFeedback(c)
    }

    /** success, nope, warn and any other pattern: [on, off, on, ...] in milliseconds. */
    private fun wave(ctx: Context, pattern: List<Int>) {
        if (pattern.isEmpty()) return
        val vib = vibrator(ctx) ?: return
        if (!vib.hasVibrator()) return
        val timings = LongArray(pattern.size + 1)
        timings[0] = 0 // start at once
        pattern.forEachIndexed { i, ms -> timings[i + 1] = ms.coerceIn(0, 1000).toLong() }
        if (Build.VERSION.SDK_INT < 26) {
            @Suppress("DEPRECATION")
            vib.vibrate(timings, -1)
            return
        }
        val fx = VibrationEffect.createWaveform(timings, -1)
        if (Build.VERSION.SDK_INT >= 33) {
            vib.vibrate(fx, VibrationAttributes.createForUsage(VibrationAttributes.USAGE_TOUCH))
        } else {
            @Suppress("DEPRECATION")
            vib.vibrate(
                fx,
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )
        }
    }

    private fun vibrator(ctx: Context): Vibrator? =
        if (Build.VERSION.SDK_INT >= 31) {
            (ctx.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager)?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            ctx.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }
}
