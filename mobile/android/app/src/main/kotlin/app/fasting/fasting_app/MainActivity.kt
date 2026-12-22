package app.fasting.fasting_app

import android.app.NotificationChannel
import android.app.NotificationManager
import android.media.AudioAttributes
import android.net.Uri
import android.os.Build
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.TimeZone

// FlutterFragmentActivity: Health Connect's permission screen opens through registerForActivityResult (the health package)
class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        Haptics.attach(this, flutterEngine.dartExecutor.binaryMessenger)
        // the app's own sounds (lib/native/sounds.dart, docs/sounds.md)
        Sounds.attach(this, flutterEngine.dartExecutor.binaryMessenger)
        // the running fast in the status bar and on the lock screen (lib/native/live.dart)
        LiveFast.attach(this, flutterEngine.dartExecutor.binaryMessenger)
        // the compass and gyroscope for the Qibla in Ramadan mode (lib/native/compass.dart)
        Compass.attach(this, flutterEngine.dartExecutor.binaryMessenger)
        // the Moon wallpaper: the state it draws from, and opening Android's preview (lib/native/wallpaper.dart)
        MoonWallpaper.attach(this, flutterEngine.dartExecutor.binaryMessenger)
        // the Home Screen widgets: the state they draw from (lib/native/home_widgets.dart)
        HomeWidgets.attach(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        // Cheer notifications (lib/native/push.dart): their channel, named in the app's language. Firebase posts them on
        // the channel "cheers2" (supabase/functions/cheer-push); before this runs once, Android would use its "Other" channel
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.fasting/push").setMethodCallHandler { call, result ->
            when (call.method) {
                "channel" -> {
                    cheerChannel(call.argument<String>("lang") == "zh")
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        // the phone's time zone name (Europe/Oslo): without a shared location the sky follows the zone's own city
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.fasting/device").setMethodCallHandler { call, result ->
            when (call.method) {
                "zone" -> result.success(TimeZone.getDefault().id)
                // the moon clock (0.288.0, lib/native/device.dart): the screen stays on while the close-up is a screensaver
                "awake" -> {
                    val on = call.argument<Boolean>("on") == true
                    runOnUiThread {
                        if (on) window.addFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        else window.clearFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    }
                    result.success(null)
                }
                // the stars of a night sky stand still while the phone saves its battery (0.294.0, lib/ui/qb_stars.dart)
                "lowPower" -> result.success((getSystemService(POWER_SERVICE) as? android.os.PowerManager)?.isPowerSaveMode ?: false)
                "charging" -> result.success((getSystemService(BATTERY_SERVICE) as? android.os.BatteryManager)?.isCharging ?: false)
                // the maker and model ("Google Pixel 9") and the system, for a feedback message (lib/native/device.dart)
                "model" -> result.success("${Build.MANUFACTURER.replaceFirstChar { it.uppercase() }} ${Build.MODEL} · Android ${Build.VERSION.RELEASE}")
                // how much room the phone has (0.241.1): a low-RAM phone gets the flat moon at first, a small one the
                // close-up's maps at half the points; the same test as the Moon wallpaper's (MoonRenderer.small)
                "memory" -> {
                    val am = getSystemService(ACTIVITY_SERVICE) as? android.app.ActivityManager
                    val low = am?.isLowRamDevice ?: false
                    result.success(mapOf("lowRam" to low, "small" to (am == null || low || am.memoryClass < 192)))
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun cheerChannel(zh: Boolean) {
        if (Build.VERSION.SDK_INT < 26) return
        val nm = getSystemService(NotificationManager::class.java)
        // Android never changes a channel's sound once it exists, so each cheer sound has a channel of its own, which the
        // cheer push names (supabase/functions/cheer-push): "cheers" (0.149.0) the phone's default sound, "cheers_light"
        // (0.165.0) the first set's star, "cheers2" (0.171.0) Tengbo's pick, a felt bell rising a major third with a soft hum
        // (res/raw/bm_cheer2.wav). Phones keep the older channels for pushes sent before the function names "cheers2".
        for (id in listOf("cheers2")) {
            val ch = NotificationChannel(id, if (zh) "好友加油" else "Cheers from friends", NotificationManager.IMPORTANCE_DEFAULT).apply {
                description = if (zh) "朋友在群组里为你加油时" else "When a friend in a group cheers you on"
                setShowBadge(false)
                run {
                    setSound(
                        Uri.parse("android.resource://$packageName/${R.raw.bm_cheer2}"),
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                            .build()
                    )
                }
            }
            nm.createNotificationChannel(ch)
        }
        // Ramadan's suhoor wake-up from a group (0.200.0, supabase/functions/cheer-push, kind 'suhoor'): its own channel,
        // high importance so it sounds before dawn, with the reminder sound (a ceramic bowl and a water drop, bm_checkin2)
        val wake = NotificationChannel("suhoor", if (zh) "封斋叫醒" else "Suhoor wake-up", NotificationManager.IMPORTANCE_HIGH).apply {
            description = if (zh) "斋月里，小组里有人在黎明前叫醒大家时" else "In Ramadan, when someone in a group wakes the table before dawn"
            setShowBadge(false)
            setSound(
                Uri.parse("android.resource://$packageName/${R.raw.bm_checkin2}"),
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )
        }
        nm.createNotificationChannel(wake)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        LiveFast.onPermission(requestCode)
    }
}
