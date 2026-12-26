package de.insulink

import android.content.Context
import android.os.VibrationEffect
import android.os.Vibrator
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * MethodChannel bridge to the phone's vibrator, for a pattern Flutter's
 * HapticFeedback cannot play: that one is touch feedback on the focused
 * window, a faint click that never fires once the app is in the background.
 *
 * Only the UI engine calls it (the meal camera's "analysis done" buzz), so it
 * is registered in [MainActivity] alone.
 */
class VibrationPlugin(private val context: Context) {
    companion object {
        private const val CHANNEL = "insulink/vibration"
    }

    fun register(engine: FlutterEngine) {
        MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "pattern" -> {
                        vibrate(call.arguments as List<*>)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    /** Plays [timings] once: milliseconds of pause and buzz in turn, pause first. */
    private fun vibrate(timings: List<*>) {
        val waveform = timings.map { (it as Number).toLong() }.toLongArray()
        context.getSystemService(Vibrator::class.java)
            ?.vibrate(VibrationEffect.createWaveform(waveform, -1))
    }
}
