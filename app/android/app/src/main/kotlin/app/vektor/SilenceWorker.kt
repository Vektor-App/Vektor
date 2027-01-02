package app.vektor

import android.annotation.SuppressLint
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import androidx.core.app.NotificationChannelCompat
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import java.util.Locale
import java.util.concurrent.TimeUnit

private const val CHANNEL = "silence"
private const val DAY = 24L * 60 * 60 * 1000

/**
 * For how many days an app is silent, null when there is nothing to say: one
 * notification for an episode. An episode is known by [heardAt], the time of the
 * last notification of the app; [notified] is the last one that is over with.
 */
fun silentDays(heardAt: Long, silenceDays: Int, notified: Long?, now: Long): Int? {
    val age = now - heardAt

    return if (age > silenceDays * DAY && heardAt != notified) (age / DAY).toInt() else null
}

/** Tells the user which apps are silent, also when nobody opens Vektor (UC-13). */
class SilenceWorker(context: Context, parameters: WorkerParameters) :
    Worker(context, parameters) {

    // The permission is checked.
    @SuppressLint("MissingPermission")
    override fun doWork(): Result {
        val manager = NotificationManagerCompat.from(applicationContext)
        if (!manager.areNotificationsEnabled()) return Result.success()

        val inbox = RawInbox.of(applicationContext)
        val (language, apps) = inbox.silentApps(System.currentTimeMillis())
        val resources = applicationContext.createConfigurationContext(
            Configuration(applicationContext.resources.configuration)
                .apply { setLocale(Locale.forLanguageTag(language)) },
        ).resources

        for (app in apps) {
            // The user has removed it from the phone.
            if (applicationContext.packageManager
                    .getLaunchIntentForPackage(app.packageName) == null
            ) {
                continue
            }

            manager.createNotificationChannel(
                NotificationChannelCompat
                    .Builder(CHANNEL, NotificationManagerCompat.IMPORTANCE_DEFAULT)
                    .setName(resources.getString(R.string.silence_channel))
                    .build(),
            )
            val notification = NotificationCompat.Builder(applicationContext, CHANNEL)
                .setSmallIcon(R.drawable.ic_silence)
                .setContentTitle(
                    resources.getQuantityString(
                        R.plurals.silence_title,
                        app.days,
                        app.appLabel,
                        app.days,
                    ),
                )
                .setContentText(resources.getString(R.string.silence_text))
                .setContentIntent(openApp())
                .setAutoCancel(true)
                .build()
            // First, else `hideExcept` can take it away at once.
            inbox.setNotified(app)
            manager.notify(app.packageName, 1, notification)
        }

        return Result.success()
    }

    /** Not by an alias: the next icon has another one (D-22). */
    private fun openApp(): PendingIntent = PendingIntent.getActivity(
        applicationContext,
        0,
        Intent(applicationContext, VektorActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
        PendingIntent.FLAG_IMMUTABLE,
    )

    companion object {
        /** Takes away what is not true any more: all but those of [packages]. */
        fun hideExcept(context: Context, packages: Set<String>) {
            val manager = context.getSystemService(NotificationManager::class.java)

            for (shown in manager.activeNotifications) {
                if (shown.tag != null && shown.tag !in packages) manager.cancel(shown.tag, shown.id)
            }
        }

        /** Again and again until the app is removed. Does nothing the second time. */
        fun schedule(context: Context) {
            WorkManager.getInstance(context).enqueueUniquePeriodicWork(
                "silence",
                ExistingPeriodicWorkPolicy.KEEP,
                PeriodicWorkRequestBuilder<SilenceWorker>(6, TimeUnit.HOURS).build(),
            )
        }
    }
}
