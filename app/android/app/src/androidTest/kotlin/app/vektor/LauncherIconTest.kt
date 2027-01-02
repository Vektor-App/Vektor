package app.vektor

import android.app.Activity
import android.app.ActivityManager
import android.app.ActivityManager.AppTask
import android.content.Intent
import android.os.SystemClock
import androidx.test.platform.app.InstrumentationRegistry
import androidx.test.uiautomator.By
import androidx.test.uiautomator.UiDevice
import androidx.test.uiautomator.Until
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor.DartEntrypoint
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertSame
import org.junit.Before
import org.junit.Test

private val WARM_ROAD = listOf("ic_launcher")
private val FOREST = listOf("ic_launcher_forest")

/**
 * S-34, S-34c. The real `main()` runs here with a look that was chosen before, in
 * an engine that outlives the activity. Nobody is signed in.
 */
class LauncherIconTest {
    private val instrumentation = InstrumentationRegistry.getInstrumentation()
    private val context = instrumentation.targetContext
    private val device = UiDevice.getInstance(instrumentation)
    private val inbox = RawInbox.of(context)
    private val engine = TestPhone.onMain { FlutterEngine(context) }

    @Before
    fun reset() {
        TestPhone.setAccess(false)
        TestPhone.setIcons()
    }

    @After
    fun stop() {
        device.wakeUp()
        TestPhone.shell("wm dismiss-keyguard")
        TestPhone.shownActivity()?.let { TestPhone.onMain(it::finish) }
        TestPhone.setIcons()
        inbox.setWatched(emptyList(), 0)
    }

    private fun start(alias: String): Activity = runMain(TestPhone.tapIcon(alias, engine))

    /** With the first frame the icon has been asked for. */
    private fun runMain(activity: Activity): Activity {
        TestPhone.onMain {
            engine.dartExecutor.executeDartEntrypoint(
                DartEntrypoint(
                    FlutterInjector.instance().flutterLoader().findAppBundlePath(),
                    "package:vektor_app/main.dart",
                    "main",
                ),
            )
        }
        TestPhone.waitFor("frame", 60) { engine.renderer.isDisplayingFlutterUi }
        TestPhone.settle()

        return activity
    }

    private fun waitForIcon(icon: List<String>) {
        TestPhone.waitFor("$icon, but ${TestPhone.icons()}") { TestPhone.icons() == icon }
        TestPhone.settle()
        assertEquals(icon, TestPhone.icons())
    }

    private fun assertStillOpen(activity: Activity, icon: List<String>) {
        assertEquals(icon, TestPhone.icons())
        assertSame(activity, TestPhone.shownActivity())
    }

    private fun followForest() =
        TestPhone.savePreferences("palette" to "forest", "iconFollowsTheme" to true)

    /** S-34: nothing closes while the app is open. */
    @Test
    fun changesWhenTheAppIsLeft() {
        followForest()
        val activity = start("MainActivity")
        assertStillOpen(activity, WARM_ROAD)

        device.pressHome()
        waitForIcon(FOREST)

        assertNotNull(TestPhone.tapIcon("IconForest", engine))
    }

    /** S-34 */
    @Test
    fun changesWhenTheScreenIsLocked() {
        followForest()
        start("MainActivity")

        device.sleep()

        waitForIcon(FOREST)
    }

    /** S-34: without a pause, so Android has not closed the old screen yet. */
    @Test
    fun staysWhenTheUserIsBackAtOnce() {
        followForest()
        start("MainActivity")

        device.pressHome()
        TestPhone.waitFor("icon") { TestPhone.icons() == FOREST }
        val activity = TestPhone.tapIcon("IconForest", engine)

        // Android closes it a second after the change.
        SystemClock.sleep(3000)
        assertStillOpen(activity, FOREST)
    }

    /** S-34: else the user could go back to a screen that is about to be closed. */
    @Test
    fun isNotAmongTheRecentAppsAfterTheChange() {
        followForest()
        start("MainActivity")

        device.pressHome()
        TestPhone.waitFor("icon") { TestPhone.icons() == FOREST }

        val manager = context.getSystemService(ActivityManager::class.java)
        assertEquals(emptyList<AppTask>(), manager.appTasks)
    }

    /** S-34c: no icon has opened it, so Android does not close it either. */
    @Test
    fun staysWhenANotificationHasOpenedIt() {
        followForest()
        val activity = runMain(TestPhone.openFromNotification(engine))

        device.pressHome()
        waitForIcon(FOREST)

        TestPhone.tapIcon("IconForest", engine)

        SystemClock.sleep(3000)
        assertStillOpen(activity, FOREST)
    }

    /** S-34: the switch is off, whatever the palette is. */
    @Test
    fun isOfWarmRoadWithoutTheSwitch() {
        TestPhone.savePreferences("palette" to "forest", "iconFollowsTheme" to false)
        TestPhone.setIcons("IconForest")
        val activity = start("IconForest")
        assertStillOpen(activity, FOREST)

        device.pressHome()

        waitForIcon(WARM_ROAD)
    }

    /** S-34: a change that was cut off is finished at the next start. */
    @Test
    fun finishesAChangeThatWasCutOff() {
        followForest()
        TestPhone.setIcons("MainActivity", "IconForest")

        val activity = start("IconForest")

        waitForIcon(FOREST)
        assertStillOpen(activity, FOREST)
    }

    /** S-34: unless that would close the app that has just been opened. */
    @Test
    fun keepsTheIconThatHasOpenedTheApp() {
        followForest()
        TestPhone.setIcons("MainActivity", "IconForest")

        val activity = start("MainActivity")
        assertEquals(2, TestPhone.icons().size)
        assertSame(activity, TestPhone.shownActivity())
        device.pressHome()

        waitForIcon(FOREST)
    }

    /** S-34: the file picker is a part of the app for the user. */
    @Test
    fun staysWhileTheFilePickerIsOnTop() {
        followForest()
        val activity = start("MainActivity")
        TestPhone.onMain {
            activity.startActivityForResult(
                Intent(Intent.ACTION_OPEN_DOCUMENT)
                    .addCategory(Intent.CATEGORY_OPENABLE)
                    .setType("*/*"),
                1,
            )
        }
        TestPhone.waitFor("picker", 60) { TestPhone.isStopped(activity) }
        TestPhone.settle()
        assertEquals(WARM_ROAD, TestPhone.icons())

        device.pressBack()
        TestPhone.waitFor("app") { TestPhone.shownActivity() === activity }
        device.pressHome()

        waitForIcon(FOREST)
    }

    /** S-34: the system makes the activity anew, the user has not left. */
    @Test
    fun staysWhenTheConfigurationChanges() {
        followForest()
        val activity = start("MainActivity")

        TestPhone.onMain(activity::recreate)
        TestPhone.waitFor("new activity") {
            TestPhone.shownActivity().let { it != null && it !== activity }
        }
        TestPhone.settle()

        assertEquals(WARM_ROAD, TestPhone.icons())
        assertNotNull(TestPhone.shownActivity())
    }

    /** S-34c: it was shown before the change, and opens the app that is there. */
    @Test
    fun theNotificationAboutSilenceStillOpensTheApp() {
        followForest()
        TestPhone.shell("pm grant ${context.packageName} android.permission.POST_NOTIFICATIONS")
        start("MainActivity")
        inbox.setWatched(listOf(POSTER), 0)
        inbox.setSilenceConfig(
            """{"language": "en", "items": [{"package": "$POSTER", "appLabel": "Test bank",
                "silenceDays": 3, "chosenAt": "2026-01-01T00:00:00.000Z",
                "warningHidden": false}]}""",
        )
        TestPhone.setSilent(POSTER, 4)
        val title = "No notifications from Test bank for 4 days"
        assertEquals("$title/Check access or enter the balance.", TestPhone.runWork("silence"))
        device.pressHome()
        waitForIcon(FOREST)
        val activity = TestPhone.tapIcon("IconForest", engine)
        device.pressHome()
        TestPhone.waitFor("home") { TestPhone.isStopped(activity) }

        device.openNotification()
        device.wait(Until.findObject(By.text(title)), 20_000).click()

        TestPhone.waitFor("app") { TestPhone.shownActivity() != null }
        assertStillOpen(activity, FOREST)
    }
}
