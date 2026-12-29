package app.vektor

import android.Manifest
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        notificationChannel(applicationContext, flutterEngine.dartExecutor, ::askForNotifications)

        // Without the access no listener does it.
        if (!RawInbox.of(this).isEmpty()) CaptureEngine.wake(this)

        SilenceWorker.schedule(this)
        PurgeWorker.schedule(this)
    }

    /** For the warning that an app is silent. After a refusal nothing else changes. */
    private fun askForNotifications() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return

        runOnUiThread { requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1) }
    }
}
