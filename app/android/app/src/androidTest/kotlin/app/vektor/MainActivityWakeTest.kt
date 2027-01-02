package app.vektor

import android.app.Activity
import android.content.Intent
import androidx.test.platform.app.InstrumentationRegistry
import androidx.test.runner.lifecycle.ActivityLifecycleCallback
import androidx.test.runner.lifecycle.ActivityLifecycleMonitorRegistry
import androidx.test.runner.lifecycle.Stage
import java.util.concurrent.CompletableFuture
import java.util.concurrent.TimeUnit
import org.junit.After
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test

/** The access is off, so no listener starts the capture. */
class MainActivityWakeTest {
    private val instrumentation = InstrumentationRegistry.getInstrumentation()
    private val context = instrumentation.targetContext
    private val inbox = RawInbox.of(context)

    @Before
    fun reset() {
        TestPhone.setAccess(false)
        TestPhone.onMain { CaptureEngine.stop() }
        inbox.setWatched(listOf(SHELL), 0)
    }

    @After
    fun stop() {
        inbox.setWatched(emptyList(), 0)
        TestPhone.onMain { CaptureEngine.stop() }
    }

    /** Not `startActivitySync`: Flutter keeps the main thread busy. */
    private fun openAndClose() {
        val shown = CompletableFuture<Activity>()
        val callback = ActivityLifecycleCallback { activity, stage ->
            if (stage == Stage.RESUMED) shown.complete(activity)
        }
        val monitor = ActivityLifecycleMonitorRegistry.getInstance()
        TestPhone.onMain { monitor.addLifecycleCallback(callback) }

        try {
            context.startActivity(
                Intent(context, VektorActivity::class.java)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK),
            )
            val activity = shown.get(60, TimeUnit.SECONDS)
            TestPhone.onMain { activity.finish() }
        } finally {
            TestPhone.onMain { monitor.removeLifecycleCallback(callback) }
        }
    }

    @Test
    fun wakesTheCaptureForWhatWasLeft() {
        TestPhone.keepInbox()
        inbox.save(SHELL, "key", "from before", 1, System.currentTimeMillis())

        openAndClose()

        assertTrue(TestPhone.onMain { CaptureEngine.isRunning })
    }

    @Test
    fun startsNoCaptureForAnEmptyInbox() {
        openAndClose()

        assertFalse(TestPhone.onMain { CaptureEngine.isRunning })
    }
}
