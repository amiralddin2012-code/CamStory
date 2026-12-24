package app.camstory.camera

import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val audioWorker = Executors.newSingleThreadExecutor()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "camstory/audio_effects"
        ).setMethodCallHandler { call, result ->
            if (call.method != "processVideoAudio") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val path = call.argument<String>("path")
            val effectId = call.argument<String>("effectId") ?: "original"
            if (path.isNullOrBlank()) {
                result.error("invalid_path", "A source video path is required.", null)
                return@setMethodCallHandler
            }
            audioWorker.execute {
                try {
                    val processed = AudioVideoProcessor.process(this, path, effectId)
                    Handler(Looper.getMainLooper()).post { result.success(processed) }
                } catch (error: Throwable) {
                    Handler(Looper.getMainLooper()).post {
                        result.error("audio_processing_failed", error.message, null)
                    }
                }
            }
        }
    }

    override fun onDestroy() {
        audioWorker.shutdown()
        super.onDestroy()
    }
}
