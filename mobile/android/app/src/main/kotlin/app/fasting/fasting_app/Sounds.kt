package app.fasting.fasting_app

import android.app.Activity
import android.content.Context
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.SoundPool
import android.os.Handler
import android.os.Looper
import io.flutter.FlutterInjector
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * The Android side of lib/native/sounds.dart: the app's short sounds (the set "Light", docs/sounds.md), played with
 * SoundPool as interface sounds (USAGE_ASSISTANCE_SONIFICATION), so they follow the phone's own sound settings.
 * They stay silent when the phone is on silent or vibrate, like a keyboard click (unlike the haptics, which keep working).
 * The notification versions live in res/raw (bm_*.wav, bm_cheer.ogg) and are set on the notification channels instead.
 */
object Sounds {
    private var pool: SoundPool? = null
    private val ids = HashMap<String, Int>()
    private val streams = HashMap<String, Int>()
    private val main = Handler(Looper.getMainLooper())

    fun attach(activity: Activity, messenger: BinaryMessenger) {
        MethodChannel(messenger, "app.fasting/sounds").setMethodCallHandler { call, result ->
            when (call.method) {
                "load" -> {
                    val files = call.argument<Map<String, String>>("files") ?: emptyMap()
                    Thread { load(activity.applicationContext, files) }.start()
                    result.success(null)
                }
                "play" -> {
                    play(activity, call.argument<String>("name") ?: "")
                    result.success(null)
                }
                "stop" -> {
                    stop(call.argument<String>("name") ?: "", call.argument<Int>("fadeMs") ?: 0)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun load(ctx: Context, files: Map<String, String>) {
        try {
            val p = pool ?: SoundPool.Builder()
                .setMaxStreams(4)
                .setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build()
                )
                .build().also { pool = it }
            val loader = FlutterInjector.instance().flutterLoader()
            // copied out of the APK once per app version, so SoundPool reads a plain file on every Android version and an
            // update that changes a sound (0.171.0) is heard at once; copies from older versions are removed
            @Suppress("DEPRECATION")
            val ver = ctx.packageManager.getPackageInfo(ctx.packageName, 0).let {
                if (android.os.Build.VERSION.SDK_INT >= 28) it.longVersionCode else it.versionCode.toLong()
            }
            val dir = File(ctx.cacheDir, "sounds/$ver").apply { mkdirs() }
            dir.parentFile?.listFiles()?.forEach { if (it != dir) it.deleteRecursively() }
            for ((name, asset) in files) {
                if (ids.containsKey(name)) continue
                val f = File(dir, "$name.wav")
                if (!f.exists() || f.length() == 0L) {
                    ctx.assets.open(loader.getLookupKeyForAsset(asset)).use { input -> f.outputStream().use { input.copyTo(it) } }
                }
                ids[name] = p.load(f.path, 1)
            }
        } catch (_: Exception) {
            // no sound rather than a crash
        }
    }

    private fun silent(ctx: Context): Boolean {
        val am = ctx.getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return true
        return am.ringerMode != AudioManager.RINGER_MODE_NORMAL
    }

    private fun play(ctx: Context, name: String) {
        val p = pool ?: return
        val id = ids[name] ?: return
        if (silent(ctx)) return
        streams[name]?.let { p.stop(it) }
        val s = p.play(id, 1f, 1f, 1, 0, 1f)
        if (s != 0) streams[name] = s
    }

    private fun stop(name: String, fadeMs: Int) {
        val p = pool ?: return
        val s = streams.remove(name) ?: return
        val steps = (fadeMs / 20).coerceAtLeast(1)
        for (i in 1..steps) {
            main.postDelayed({
                val v = 1f - i.toFloat() / steps
                if (i == steps) p.stop(s) else p.setVolume(s, v, v)
            }, (i * 20).toLong())
        }
    }
}
