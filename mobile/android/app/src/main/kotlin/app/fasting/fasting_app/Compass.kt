package app.fasting.fasting_app

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.SystemClock
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * The Android side of lib/native/compass.dart (0.189.0, Qibla in Ramadan mode). Two ways to know where the phone points:
 *  - "mag": the compass, from the rotation vector (or the accelerometer and magnetometer), in degrees from MAGNETIC north
 *    (the app turns it to true north with the World Magnetic Model), with Android's accuracy 0..3;
 *  - "gyro": for phones with no compass (the Galaxy A12 and others), the gyroscope alone, in degrees from wherever the
 *    phone pointed when it started; the app ties that to the sun or moon when the person faces it.
 * "has" says which the phone has. Nothing is stored and nothing leaves the phone.
 */
object Compass : SensorEventListener {
    private var sm: SensorManager? = null
    private var sink: EventChannel.EventSink? = null
    private var mode = "mag"
    private val rot = FloatArray(9)
    private val ori = FloatArray(3)
    private var grav: FloatArray? = null
    private var mag: FloatArray? = null
    private var yaw = 0.0 // integrated gyroscope, when the phone has no game rotation vector
    private var lastGyro = 0L
    private var lastSent = 0L
    private var acc = 3

    fun attach(context: Context, messenger: BinaryMessenger) {
        sm = context.getSystemService(Context.SENSOR_SERVICE) as SensorManager?
        MethodChannel(messenger, "app.fasting/compass").setMethodCallHandler { call, result ->
            when (call.method) {
                "has" -> {
                    val s = sm
                    result.success(
                        mapOf(
                            "mag" to (s?.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD) != null),
                            "gyro" to (s?.getDefaultSensor(Sensor.TYPE_GAME_ROTATION_VECTOR) != null || s?.getDefaultSensor(Sensor.TYPE_GYROSCOPE) != null),
                        )
                    )
                }
                else -> result.notImplemented()
            }
        }
        EventChannel(messenger, "app.fasting/compass/events").setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                stop()
                sink = events
                mode = ((arguments as? Map<*, *>)?.get("mode") as? String) ?: "mag"
                start()
            }

            override fun onCancel(arguments: Any?) {
                stop()
                sink = null
            }
        })
    }

    private fun start() {
        val s = sm ?: return
        grav = null
        mag = null
        yaw = 0.0
        lastGyro = 0L
        acc = 3
        val rate = SensorManager.SENSOR_DELAY_GAME
        if (mode == "gyro") {
            val g = s.getDefaultSensor(Sensor.TYPE_GAME_ROTATION_VECTOR)
            if (g != null) s.registerListener(this, g, rate) else s.getDefaultSensor(Sensor.TYPE_GYROSCOPE)?.let { s.registerListener(this, it, rate) }
            s.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)?.let { s.registerListener(this, it, rate) }
            return
        }
        val rv = s.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
        if (rv != null) {
            s.registerListener(this, rv, rate)
            // the rotation vector's own accuracy is often left at "unreliable"; the magnetometer's says when it needs a figure 8
            s.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD)?.let { s.registerListener(this, it, SensorManager.SENSOR_DELAY_UI) }
        } else {
            s.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)?.let { s.registerListener(this, it, rate) }
            s.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD)?.let { s.registerListener(this, it, rate) }
        }
    }

    private fun stop() {
        sm?.unregisterListener(this)
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {
        if (sensor?.type == Sensor.TYPE_MAGNETIC_FIELD) acc = accuracy
    }

    override fun onSensorChanged(e: SensorEvent) {
        val out = sink ?: return
        when (e.sensor.type) {
            Sensor.TYPE_ROTATION_VECTOR, Sensor.TYPE_GAME_ROTATION_VECTOR -> {
                SensorManager.getRotationMatrixFromVector(rot, e.values)
                SensorManager.getOrientation(rot, ori)
                send(out, Math.toDegrees(ori[0].toDouble()), ori[1].toDouble(), ori[2].toDouble())
            }
            Sensor.TYPE_ACCELEROMETER -> {
                grav = e.values.clone()
                if (mode == "mag") fromAccMag(out)
            }
            Sensor.TYPE_MAGNETIC_FIELD -> {
                acc = e.accuracy
                if (sm?.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR) == null) {
                    mag = e.values.clone()
                    fromAccMag(out)
                }
            }
            Sensor.TYPE_GYROSCOPE -> {
                // turning about the axis through the screen: positive is anticlockwise seen from above, so a turn to the
                // right lowers it; the heading grows clockwise like a compass
                if (lastGyro != 0L) yaw -= Math.toDegrees(e.values[2].toDouble()) * (e.timestamp - lastGyro) / 1e9
                lastGyro = e.timestamp
                val g = grav
                val pitch = if (g != null) Math.atan2(-g[1].toDouble(), g[2].toDouble()) else 0.0
                send(out, yaw, pitch, 0.0)
            }
        }
    }

    private fun fromAccMag(out: EventChannel.EventSink) {
        val g = grav ?: return
        val m = mag ?: return
        if (!SensorManager.getRotationMatrix(rot, null, g, m)) return
        SensorManager.getOrientation(rot, ori)
        send(out, Math.toDegrees(ori[0].toDouble()), ori[1].toDouble(), ori[2].toDouble())
    }

    private fun send(out: EventChannel.EventSink, deg: Double, pitch: Double, roll: Double) {
        val now = SystemClock.uptimeMillis()
        if (now - lastSent < 30) return
        lastSent = now
        val h = ((deg % 360) + 360) % 360
        // flat enough to read: within about 55 degrees of lying face up
        val flat = Math.abs(Math.toDegrees(pitch)) < 55 && Math.abs(Math.toDegrees(roll)) < 55
        out.success(mapOf("h" to h, "acc" to (if (mode == "mag") acc else 3), "flat" to flat))
    }
}
