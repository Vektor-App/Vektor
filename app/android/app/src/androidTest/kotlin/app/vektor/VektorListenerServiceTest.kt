package app.vektor

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.res.Resources
import android.os.Build
import android.os.Process
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeTrue
import org.junit.Before
import org.junit.Test

/** No activity is open here. The notifications are real ones of the shell. */
class VektorListenerServiceTest {
    private val context = InstrumentationRegistry.getInstrumentation().targetContext
    private val inbox = RawInbox.of(context)

    @Before
    fun reset() {
        TestPhone.setAccess(false)
        TestPhone.clear()
    }

    @After
    fun stop() {
        TestPhone.setAccess(false)
        inbox.setWatched(emptyList(), 0)
        TestPhone.onMain { CaptureEngine.stop() }
    }

    private fun watch() = inbox.setWatched(listOf(SHELL), System.currentTimeMillis())

    private fun takeAll(): List<String> = buildList {
        var row = inbox.next(null)
        while (row != null) {
            add(row.text)
            row = inbox.next(row.id)
        }
    }

    @Test
    fun emptiesTheInboxWhenNobodyIsSignedIn() {
        watch()
        inbox.save(SHELL, "key", "of the user before", 1, System.currentTimeMillis())

        TestPhone.setAccess(true)

        TestPhone.waitFor("end") { !inbox.isWatched(SHELL) }
        assertTrue(inbox.isEmpty())
        TestPhone.waitFor("stop") { !TestPhone.onMain { CaptureEngine.isRunning } }
    }

    @Test
    fun startsTheCaptureWithoutTheUi() {
        TestPhone.keepInbox()
        watch()
        TestPhone.setAccess(true)
        assertFalse(TestPhone.onMain { CaptureEngine.isRunning })

        TestPhone.post("one", "Bank", "paid_30")
        TestPhone.settle()

        TestPhone.waitFor("engine") { TestPhone.onMain { CaptureEngine.isRunning } }
        TestPhone.settle()
        val log = TestPhone.shell("logcat -d --pid=${Process.myPid()} UiDevice:S TestRunner:S")
        assertFalse(log.contains("Could not resolve main entrypoint"))
        assertFalse(log.contains("paid_30"))
        assertEquals(listOf("Bank\npaid_30"), takeAll())
    }

    @Test
    fun startsNothingForAnotherApp() {
        inbox.setWatched(listOf("com.example.bank"), 0)
        TestPhone.setAccess(true)

        TestPhone.post("one", "Shop", "ordered")
        TestPhone.settle()

        assertTrue(inbox.isEmpty())
        assertFalse(TestPhone.onMain { CaptureEngine.isRunning })
    }

    @Test
    fun catchesWhatCameWhileTheAccessWasOff() {
        TestPhone.keepInbox()
        TestPhone.post("zero", "Bank", "before_the_choice")
        watch()
        TestPhone.setAccess(true)
        TestPhone.post("one", "Bank", "paid_30")
        TestPhone.post("two", "Bank", "paid_31")
        TestPhone.settle()
        assertEquals(listOf("Bank\npaid_30", "Bank\npaid_31"), takeAll())

        TestPhone.setAccess(false)
        TestPhone.post("three", "Bank", "paid_32")
        TestPhone.settle()
        assertTrue(inbox.isEmpty())
        TestPhone.setAccess(true)
        TestPhone.waitFor("missed one") { !inbox.isEmpty() }
        TestPhone.settle()

        // Only the last one of before is repeated.
        assertEquals(listOf("Bank\npaid_31", "Bank\npaid_32"), takeAll())
    }

    @Test
    fun wakesTheCaptureForWhatWasLeft() {
        TestPhone.keepInbox()
        watch()
        inbox.save(SHELL, "key", "from before the kill", 1, System.currentTimeMillis())

        TestPhone.setAccess(true)

        TestPhone.waitFor("engine") { TestPhone.onMain { CaptureEngine.isRunning } }
    }

    /** The shell cannot group, so they are of this app. */
    @Test
    fun takesASummaryOnlyWhenItIsAlone() {
        TestPhone.keepInbox()
        val manager = context.getSystemService(NotificationManager::class.java)
        TestPhone.shell("pm grant ${context.packageName} android.permission.POST_NOTIFICATIONS")
        manager.createNotificationChannel(
            NotificationChannel("test", "Test", NotificationManager.IMPORTANCE_LOW),
        )
        fun show(id: Int, group: String, text: String, isSummary: Boolean) = manager.notify(
            id,
            Notification.Builder(context, "test")
                .setSmallIcon(android.R.drawable.ic_dialog_info)
                .setContentTitle("Bank")
                .setContentText(text)
                .setGroup(group)
                .setGroupSummary(isSummary)
                .build(),
        )
        inbox.setWatched(listOf(context.packageName), System.currentTimeMillis())
        TestPhone.setAccess(true)

        try {
            show(1, "alone", "paid 30", isSummary = true)
            show(2, "both", "paid 31", isSummary = false)
            TestPhone.waitFor("row") { TestPhone.isInInbox("paid 31") }
            // Android 16 puts what is alone in its group into one of its own.
            if (Build.VERSION.SDK_INT >= 36) {
                TestPhone.waitFor("other group") {
                    manager.activeNotifications.any { it.id == 2 && "both" !in it.groupKey }
                }
            }
            show(3, "both", "1 new: paid 31", isSummary = true)
            // They come one after the other.
            show(4, "last", "paid 32", isSummary = false)
            TestPhone.waitFor("row") { TestPhone.isInInbox("paid 32") }

            assertEquals(true, inbox.next(null)!!.isSummary)
            assertEquals(
                listOf("Bank\npaid 30", "Bank\npaid 31", "Bank\npaid 32"),
                takeAll(),
            )
        } finally {
            manager.cancelAll()
            manager.deleteNotificationChannel("test")
        }
    }

    @Test
    fun readsTheWholeText() {
        fun build(change: Notification.Builder.() -> Unit) =
            textOf(Notification.Builder(context, "test").apply(change).build())

        assertEquals("Bank\npaid 30", build { setContentTitle("Bank").setContentText("paid 30") })
        assertEquals(
            "Bank\npaid 30, balance 70",
            build {
                setContentTitle("Bank")
                setContentText("paid 30")
                setStyle(Notification.BigTextStyle().bigText("paid 30, balance 70"))
            },
        )
        assertEquals("paid 30", build { setContentText("paid 30") })
        assertNull(build { setContentTitle("Bank") })
        assertNull(build { setContentTitle("Bank").setContentText("  ") })
    }

    /** What the system does with a one-time code cannot be started from a test. */
    @Test
    fun dropsWhatTheSystemHides() {
        val system = Resources.getSystem()
        val id = system.getIdentifier("redacted_notification_message", "string", "android")
        assumeTrue(id != 0)

        assertNull(
            textOf(
                Notification.Builder(context, "test")
                    .setContentTitle("Bank")
                    .setContentText(system.getString(id))
                    .setStyle(Notification.BigTextStyle().bigText("Your code is 1234"))
                    .build(),
            ),
        )
    }
}
