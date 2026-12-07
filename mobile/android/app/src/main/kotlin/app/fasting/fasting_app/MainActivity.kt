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
        // Cheer notifications (lib/native/push.dart): their channel, named in the app's language. Firebase posts them on
        // the channel "cheers_light" (supabase/functions/cheer-push); before this runs once, Android would use its "Other" channel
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
                else -> result.notImplemented()
            }
        }
    }

    private fun cheerChannel(zh: Boolean) {
        if (Build.VERSION.SDK_INT < 26) return
        val nm = getSystemService(NotificationManager::class.java)
        // "cheers" (0.149.0) rang with the phone's default sound, and Android never changes a channel's sound once it
        // exists, so the Bluemoon cheer sound (0.165.0, res/raw/bm_cheer.ogg) has a channel of its own, "cheers_light",
        // which the cheer push names (supabase/functions/cheer-push). Phones that had "cheers" keep it for older pushes.
        for (id in listOf("cheers_light")) {
            val ch = NotificationChannel(id, if (zh) "好友加油" else "Cheers from friends", NotificationManager.IMPORTANCE_DEFAULT).apply {
                description = if (zh) "朋友在群组里为你加油时" else "When a friend in a group cheers you on"
                setShowBadge(false)
                run {
                    setSound(
                        Uri.parse("android.resource://$packageName/${R.raw.bm_cheer}"),
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                            .build()
                    )
                }
            }
            nm.createNotificationChannel(ch)
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        LiveFast.onPermission(requestCode)
    }
}
