package app.fasting.fasting_app

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.TimeZone

// FlutterFragmentActivity: Health Connect's permission screen opens through registerForActivityResult (the health package)
class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        Haptics.attach(this, flutterEngine.dartExecutor.binaryMessenger)
        // the running fast in the status bar and on the lock screen (lib/native/live.dart)
        LiveFast.attach(this, flutterEngine.dartExecutor.binaryMessenger)
        // the phone's time zone name (Europe/Oslo): without a shared location the sky follows the zone's own city
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.fasting/device").setMethodCallHandler { call, result ->
            when (call.method) {
                "zone" -> result.success(TimeZone.getDefault().id)
                else -> result.notImplemented()
            }
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        LiveFast.onPermission(requestCode)
    }
}
