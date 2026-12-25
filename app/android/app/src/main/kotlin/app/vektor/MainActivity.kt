package app.vektor

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        notificationChannel(applicationContext, flutterEngine.dartExecutor)

        // Without the access no listener does it.
        if (!RawInbox.of(this).isEmpty()) CaptureEngine.wake(this)
    }
}
