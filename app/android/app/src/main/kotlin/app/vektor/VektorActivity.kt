package app.vektor

import android.Manifest
import android.content.Context
import android.content.ContextWrapper
import android.content.Intent
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** Opened by one of the aliases of the manifest, see [LauncherIcon]. */
class VektorActivity : FlutterActivity() {
    /** The palette of the icon, see `AndroidAppIcon`. */
    private var wantedIcon: String? = null

    /** By something that the app has opened: the file picker, the settings. */
    @Volatile
    private var isCovered = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        notificationChannel(
            Opener(applicationContext),
            flutterEngine.dartExecutor,
            ::askForNotifications,
        )
        MethodChannel(flutterEngine.dartExecutor, "vektor/app_icon")
            .setMethodCallHandler { call, result ->
                if (call.method == "show") {
                    showIcon(call.arguments<String>()!!)
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }

        // Without the access no listener does it.
        if (!RawInbox.of(this).isEmpty()) CaptureEngine.wake(this)

        SilenceWorker.schedule(this)
        PurgeWorker.schedule(this)
    }

    override fun startActivityForResult(intent: Intent, requestCode: Int, options: Bundle?) {
        super.startActivityForResult(intent, requestCode, options)
        isCovered = true
    }

    override fun onResume() {
        super.onResume()
        isCovered = false
    }

    /** The user has left the app, so nothing closes in front of them (D-22). */
    override fun onStop() {
        super.onStop()
        val palette = wantedIcon

        if (palette != null && !isChangingConfigurations && !isCovered) {
            val icon = LauncherIcon(this)

            // Android does it a second after the change, when the user can be back.
            if (intent.component?.className in icon.toDisable(palette)) finishAndRemoveTask()
            icon.change(palette)
        }
    }

    private fun showIcon(palette: String) {
        // At the start of the app.
        if (wantedIcon == null) {
            LauncherIcon(this).finishChange(palette, intent.component?.className)
        }
        wantedIcon = palette
    }

    /** For the warning that an app is silent. After a refusal nothing else changes. */
    private fun askForNotifications() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return

        runOnUiThread { requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1) }
    }

    /** The settings open in a task of their own, without [startActivityForResult]. */
    private inner class Opener(context: Context) : ContextWrapper(context) {
        override fun startActivity(intent: Intent) {
            super.startActivity(intent)
            isCovered = true
        }
    }
}
