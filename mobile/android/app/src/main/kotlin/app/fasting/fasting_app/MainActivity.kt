package app.fasting.fasting_app

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.TimeZone

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        Haptics.attach(this, flutterEngine.dartExecutor.binaryMessenger)
        // the phone's time zone name (Europe/Oslo): without a shared location the sky follows the zone's own city
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.fasting/device").setMethodCallHandler { call, result ->
            when (call.method) {
                "zone" -> result.success(TimeZone.getDefault().id)
                else -> result.notImplemented()
            }
        }
    }
}
