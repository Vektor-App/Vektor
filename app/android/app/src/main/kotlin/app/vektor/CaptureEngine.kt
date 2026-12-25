package app.vektor

import android.content.Context
import androidx.annotation.UiThread
import androidx.annotation.VisibleForTesting
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor.DartEntrypoint
import io.flutter.plugin.common.MethodChannel

/** Runs `captureMain`, also without a UI. */
@UiThread
object CaptureEngine {
    private var running: Pair<FlutterEngine, MethodChannel>? = null

    @get:VisibleForTesting
    val isRunning: Boolean get() = running != null

    /** Something is in the inbox. */
    fun wake(context: Context) {
        val channel = running?.second ?: start(context.applicationContext)
        // Before Dart listens the engine keeps the message.
        channel.invokeMethod("caught", null)
    }

    fun stop() {
        running?.first?.destroy()
        running = null
    }

    private fun start(context: Context): MethodChannel {
        val engine = FlutterEngine(context)
        val channel = notificationChannel(context, engine.dartExecutor)
        running = engine to channel
        engine.dartExecutor.executeDartEntrypoint(
            DartEntrypoint(
                FlutterInjector.instance().flutterLoader().findAppBundlePath(),
                "package:vektor_app/capture_main.dart",
                "captureMain",
            ),
        )

        return channel
    }
}
