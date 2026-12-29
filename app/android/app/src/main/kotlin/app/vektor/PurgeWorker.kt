package app.vektor

import android.content.Context
import android.os.Handler
import android.os.Looper
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import java.util.concurrent.TimeUnit

/**
 * Deletes the texts that are older than 90 days, also when nothing is caught and
 * nobody opens Vektor. The capture does it with its own whenever it wakes.
 */
class PurgeWorker(context: Context, parameters: WorkerParameters) : Worker(context, parameters) {
    override fun doWork(): Result {
        RawInbox.of(applicationContext).deleteOld(System.currentTimeMillis())
        Handler(Looper.getMainLooper()).post { CaptureEngine.wake(applicationContext) }

        return Result.success()
    }

    companion object {
        /** Does nothing the second time. */
        fun schedule(context: Context) {
            WorkManager.getInstance(context).enqueueUniquePeriodicWork(
                "purge",
                ExistingPeriodicWorkPolicy.KEEP,
                PeriodicWorkRequestBuilder<PurgeWorker>(1, TimeUnit.DAYS)
                    // The app that is open now has done it.
                    .setInitialDelay(1, TimeUnit.DAYS)
                    .build(),
            )
        }
    }
}
