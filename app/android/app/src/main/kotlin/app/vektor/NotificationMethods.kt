package app.vektor

import android.app.NotificationManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.app.NotificationManagerCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import java.text.Collator

/**
 * Answers the `NotificationChannel` of one engine. [onFirstApp] asks the user for
 * the permission to show notifications, where there is a screen for that.
 */
fun notificationChannel(
    context: Context,
    messenger: BinaryMessenger,
    onFirstApp: () -> Unit = {},
): MethodChannel {
    val channel = MethodChannel(
        messenger,
        "vektor/notifications",
        StandardMethodCodec.INSTANCE,
        // The names of all apps take a while.
        messenger.makeBackgroundTaskQueue(),
    )
    val methods = NotificationMethods(context, onFirstApp)
    channel.setMethodCallHandler { call, result ->
        if (call.method in methods.names) result.success(methods.answer(call))
        else result.notImplemented()
    }

    return channel
}

private class NotificationMethods(
    private val context: Context,
    private val onFirstApp: () -> Unit,
) {
    val names = setOf(
        "next",
        "isAccessGranted",
        "openAccessSettings",
        "openAppSettings",
        "listApps",
        "countShown",
        "clear",
        "setWatchedPackages",
        "setSilenceConfig",
    )

    private val inbox get() = RawInbox.of(context)

    fun answer(call: MethodCall): Any? {
        when (call.method) {
            "next" -> return next(call.arguments<Number>()?.toLong())
            "isAccessGranted" -> return isAccessGranted()
            "openAccessSettings" -> context.startActivity(
                Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            )
            "openAppSettings" -> context.startActivity(
                Intent(
                    Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                    Uri.fromParts("package", context.packageName, null),
                ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            )
            "listApps" -> return listApps()
            "countShown" -> return VektorListenerService.countShown()
            "clear" -> {
                inbox.clear(System.currentTimeMillis())
                // With the name of a bank, for whoever has the phone next.
                SilenceWorker.hideExcept(context, emptySet())
            }
            "setWatchedPackages" -> setWatchedPackages(call.arguments<List<String>>()!!)
            "setSilenceConfig" -> {
                if (inbox.setSilenceConfig(call.arguments<String>()!!)) onFirstApp()
                SilenceWorker.hideExcept(context, inbox.toldSilences())
            }
        }

        return null
    }

    private fun next(done: Long?): Map<String, Any?>? = inbox.next(done)?.let {
        mapOf(
            "id" to it.id,
            "package" to it.packageName,
            "key" to it.key,
            "text" to it.text,
            "postedAt" to it.postedAt,
            "isSummary" to it.isSummary,
        )
    }

    private fun isAccessGranted(): Boolean =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            context.getSystemService(NotificationManager::class.java)
                .isNotificationListenerAccessGranted(
                    ComponentName(context, VektorListenerService::class.java),
                )
        } else {
            context.packageName in NotificationManagerCompat.getEnabledListenerPackages(context)
        }

    /** Without a package there is nothing to capture: the user has signed out. */
    private fun setWatchedPackages(packages: List<String>) {
        inbox.setWatched(packages, System.currentTimeMillis())
        if (packages.isEmpty()) Handler(Looper.getMainLooper()).post(CaptureEngine::stop)
    }

    private fun listApps(): List<Map<String, String>> {
        val manager = context.packageManager
        val launcher = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)

        return manager.queryIntentActivities(launcher, 0)
            .map { it.activityInfo.applicationInfo }
            .distinctBy { it.packageName }
            .filter { it.packageName != context.packageName }
            .map { it.packageName to "${it.loadLabel(manager)}" }
            .sortedWith(compareBy(Collator.getInstance()) { it.second })
            .map { (name, label) -> mapOf("package" to name, "appLabel" to label) }
    }
}
