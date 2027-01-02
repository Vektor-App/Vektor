package app.vektor

import android.app.Activity
import android.app.NotificationManager
import android.content.ComponentName
import android.content.Intent
import android.content.pm.LauncherApps
import android.content.pm.PackageManager
import android.os.Process
import android.os.SystemClock
import androidx.test.platform.app.InstrumentationRegistry
import androidx.test.runner.lifecycle.ActivityLifecycleMonitorRegistry
import androidx.test.runner.lifecycle.Stage
import androidx.test.uiautomator.UiDevice
import androidx.work.WorkManager
import androidx.work.testing.WorkManagerTestInitHelper
import io.flutter.FlutterInjector
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.dart.DartExecutor.DartCallback
import io.flutter.view.FlutterCallbackInformation
import java.io.File
import java.net.InetAddress
import java.net.ServerSocket
import kotlin.concurrent.thread

private const val LISTENER = "app.vektor/app.vektor.VektorListenerService"

/** The package whose notifications the shell shows. */
const val SHELL = "com.android.shell"

/** The app of `tool/notification_poster`. */
const val POSTER = "app.vektor.poster"

private val ICONS = listOf("MainActivity", "IconSea", "IconForest", "IconGraphite")

/** The name of an engine that outlives its activity. */
private const val ENGINE = "test"

/** What the user and the other apps do. Also for the Dart tests, see [serve]. */
object TestPhone {
    private val instrumentation get() = InstrumentationRegistry.getInstrumentation()
    private val context get() = instrumentation.targetContext
    private val inbox get() = RawInbox.of(context)
    private var secondEngine: FlutterEngine? = null

    /** The words of [command] cannot have spaces in them. */
    fun shell(command: String): String =
        UiDevice.getInstance(instrumentation).executeShellCommand(command)

    /** The notifications of the last test are not shown any more. */
    fun clear() {
        for (app in listOf(SHELL, POSTER)) shell("am force-stop $app")
    }

    /**
     * The capture deletes nothing: a session is saved, but the keyring does not
     * give its token. Before the preferences are read.
     */
    fun keepInbox() = savePreferences("sessionId" to "1")

    /** Texts and booleans, as the whole file. Before it is read for the first time. */
    fun savePreferences(vararg values: Pair<String, Any>) {
        fun field(tag: Int, bytes: ByteArray) = byteArrayOf(tag.toByte(), bytes.size.toByte()) + bytes
        val entries = values.map { (name, value) ->
            val saved = when (value) {
                is Boolean -> byteArrayOf(0x08, if (value) 1 else 0)
                else -> field(0x2A, "$value".toByteArray())
            }
            field(0x0A, field(0x0A, name.toByteArray()) + field(0x12, saved))
        }

        File(context.filesDir, "datastore/FlutterSharedPreferences.preferences_pb").run {
            parentFile!!.mkdirs()
            writeBytes(entries.reduce(ByteArray::plus))
        }
    }

    /** What a launcher shows of Vektor: the names of the pictures. */
    fun icons(): List<String> = context.getSystemService(LauncherApps::class.java)
        .getActivityList(context.packageName, Process.myUserHandle())
        .map {
            // It can be off by now.
            val info = context.packageManager
                .getActivityInfo(it.componentName, PackageManager.MATCH_DISABLED_COMPONENTS)
            context.resources.getResourceEntryName(info.iconResource)
        }

    /** Only these aliases are on; without any it is as after the installation. */
    fun setIcons(vararg enabled: String) {
        for (alias in ICONS) {
            context.packageManager.setComponentEnabledSetting(
                ComponentName(context, "app.vektor.$alias"),
                when {
                    enabled.isEmpty() -> PackageManager.COMPONENT_ENABLED_STATE_DEFAULT
                    alias in enabled -> PackageManager.COMPONENT_ENABLED_STATE_ENABLED
                    else -> PackageManager.COMPONENT_ENABLED_STATE_DISABLED
                },
                PackageManager.DONT_KILL_APP,
            )
        }
    }

    /** The activity that the user sees. */
    fun shownActivity(): Activity? = onMain {
        ActivityLifecycleMonitorRegistry.getInstance()
            .getActivitiesInStage(Stage.RESUMED)
            .singleOrNull()
    }

    /** As a launcher does it. The app runs in [engine]. */
    fun tapIcon(alias: String, engine: FlutterEngine): Activity {
        FlutterEngineCache.getInstance().put(ENGINE, engine)
        shell(
            "am start -a android.intent.action.MAIN -c android.intent.category.LAUNCHER " +
                "-f 0x10200000 -n app.vektor/.$alias --es cached_engine_id $ENGINE",
        )
        waitFor("app", 60) { shownActivity() != null }

        return shownActivity()!!
    }

    /** As `SilenceWorker` does it: by no alias. The app runs in [engine]. */
    fun openFromNotification(engine: FlutterEngine): Activity {
        FlutterEngineCache.getInstance().put(ENGINE, engine)
        context.startActivity(
            Intent(context, VektorActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                .putExtra("cached_engine_id", ENGINE),
        )
        waitFor("app", 60) { shownActivity() != null }

        return shownActivity()!!
    }

    /**
     * The user leaves the app, the icon becomes [icon], and Android closes the
     * activity. The Dart test in it goes on.
     */
    private fun leaveUntilIcon(icon: String) {
        // The question about notifications covers it for a moment.
        waitFor("app") { shownActivity() != null }
        val activity = shownActivity()!!
        secondEngine = onMain {
            activity.intent.putExtra("destroy_engine_with_activity", false)
            FlutterActivity::class.java.getDeclaredMethod("getFlutterEngine")
                .apply { isAccessible = true }
                .invoke(activity) as FlutterEngine
        }

        shell("input keyevent KEYCODE_HOME")
        waitFor(icon) { icons() == listOf(icon) }
        waitFor("end of the activity") { onMain { activity.isDestroyed } }
    }

    fun isStopped(activity: Activity): Boolean = onMain {
        ActivityLifecycleMonitorRegistry.getInstance()
            .getLifecycleStageOf(activity) == Stage.STOPPED
    }

    /** Shows a notification of [SHELL], or updates the one with this [tag]. */
    fun post(tag: String, title: String, text: String) {
        val isExpected = isListening() && inbox.isWatched(SHELL)
        shell("cmd notification post -t $title $tag $text")

        // The system can hold it back for a moment.
        waitFor("notification $tag") { "|$tag|" in shell("cmd notification list") }
        if (isExpected) waitFor("row of $text") { isInInbox(text) }
    }

    /**
     * [POSTER] shows [notification], see its `PostReceiver`. Gives the time of it
     * when it is shown.
     */
    fun show(notification: String): String {
        val answer = shell(
            "am broadcast --include-stopped-packages -n $POSTER/.PostReceiver " +
                "--es notification $notification",
        )
        val (id, time) = checkNotNull(
            Regex("""result=1, data="(\d+) (\d+)"""").find(answer),
        ) { answer }.destructured
        waitFor("notification $id") { "|$POSTER|$id|" in shell("cmd notification list") }

        return time
    }

    /** Something is caught, and the process dies before anybody is told. */
    fun leave(packageName: String, text: String) {
        val now = System.currentTimeMillis()
        check(inbox.save(packageName, "left", text, postedAt = now, caughtAt = now))
    }

    /** Nothing was caught from [packageName] for so many [days]. */
    fun setSilent(packageName: String, days: Long) =
        inbox.writableDatabase.execSQL(
            "UPDATE watched SET last_caught_at = ? WHERE package = ?",
            arrayOf<Any>(System.currentTimeMillis() - days * 24 * 60 * 60 * 1000, packageName),
        )

    /**
     * The time of the periodic work [name] has come. Gives what Vektor shows after
     * it.
     */
    fun runWork(name: String): String {
        WorkManagerTestInitHelper.initializeTestWorkManager(context)
        SilenceWorker.schedule(context)
        PurgeWorker.schedule(context)
        val work = WorkManager.getInstance(context).getWorkInfosForUniqueWork(name).get().single()
        WorkManagerTestInitHelper.getTestDriver(context)!!.run {
            setInitialDelayMet(work.id)
            setPeriodDelayMet(work.id)
        }
        settle()

        return ownShown()
    }

    /** What Vektor shows. */
    private fun ownShown(): String =
        context.getSystemService(NotificationManager::class.java).activeNotifications
            .joinToString("|") { textOf(it.notification).orEmpty().replace('\n', '/') }

    /** A disabled app is for the others like one that is not on the phone. */
    private fun setInstalled(packageName: String, isInstalled: Boolean) {
        shell(
            if (isInstalled) "pm enable $packageName"
            else "pm disable-user --user 0 $packageName",
        )
    }

    /** The number of the rows, then the watched packages. */
    private fun inboxState(): String = inbox.readableDatabase
        .rawQuery("SELECT (SELECT COUNT(*) FROM inbox), group_concat(package) FROM watched", null)
        .use {
            it.moveToFirst()
            "${it.getInt(0)} ${it.getString(1).orEmpty()}"
        }

    /** What must not come has no end to wait for. */
    fun settle() = SystemClock.sleep(1000)

    fun setAccess(isGranted: Boolean) {
        shell("cmd notification ${if (isGranted) "allow" else "disallow"}_listener $LISTENER")
        waitFor("the access $isGranted") { isListening() == isGranted }
        instrumentation.waitForIdleSync()
    }

    fun waitFor(what: String, seconds: Int = 20, condition: () -> Boolean) {
        val end = SystemClock.uptimeMillis() + seconds * 1000

        while (!condition()) {
            check(SystemClock.uptimeMillis() < end) { "No $what" }
            SystemClock.sleep(50)
        }
    }

    /** One command a connection, for `support.dart` of the Dart tests. */
    @JvmStatic
    fun serve() {
        // A phone keeps the icon of the last test.
        setIcons()
        // Turns the accessibility on. During the first test that would look like
        // something that the test has left behind.
        UiDevice.getInstance(instrumentation)
        val server = ServerSocket(47613, 10, InetAddress.getByName("127.0.0.1"))

        thread(isDaemon = true) {
            while (true) {
                server.accept().use { socket ->
                    val command = socket.getInputStream().bufferedReader().readLine()
                    val answer = runCatching { answer(command.split(' ')) }
                        .fold({ "ok $it" }, { "failed $it" })
                    socket.getOutputStream().write(answer.toByteArray())
                }
            }
        }
    }

    private fun answer(words: List<String>): Any = when (words.first()) {
        "post" -> post(words[1], words[2], words[3])
        "show" -> show(words[1])
        "leave" -> leave(words[1], words[2])
        "inbox" -> inboxState()
        "setSilent" -> setSilent(words[1], words[2].toLong())
        "runWork" -> runWork(words[1])
        "ownShown" -> ownShown()
        "setInstalled" -> setInstalled(words[1], words[2].toBoolean())
        "clearOwn" ->
            context.getSystemService(NotificationManager::class.java).cancelAll()
        "openShade" -> shell("cmd statusbar expand-notifications")
        "closeShade" -> shell("cmd statusbar collapse")
        "letPost" ->
            shell("pm grant ${context.packageName} android.permission.POST_NOTIFICATIONS")
        "icons" -> icons().joinToString(",")
        "leaveUntilIcon" -> leaveUntilIcon(words[1])
        "tapIcon" -> tapIcon(words[1], secondEngine!!)
        "settle" -> settle()
        "clear" -> clear()
        "keepInbox" -> keepInbox()
        "access" -> setAccess(words[1].toBoolean())
        "allow" -> shell("cmd notification allow_listener $LISTENER")
        "back" -> shell("input keyevent KEYCODE_BACK")
        "isCapturing" -> onMain { CaptureEngine.isRunning }
        "startEngine" -> onMain { startEngine(words[1].toLong()) }
        "stopEngine" -> onMain { secondEngine!!.destroy() }
        else -> error(words)
    }

    private fun startEngine(callback: Long) {
        val engine = FlutterEngine(context)
        secondEngine = engine
        engine.dartExecutor.executeDartCallback(
            DartCallback(
                context.assets,
                FlutterInjector.instance().flutterLoader().findAppBundlePath(),
                FlutterCallbackInformation.lookupCallbackInformation(callback),
            ),
        )
    }

    fun <T> onMain(block: () -> T): T {
        var result: Result<T>? = null
        instrumentation.runOnMainSync { result = runCatching(block) }

        return result!!.getOrThrow()
    }

    fun isInInbox(text: String): Boolean = inbox.readableDatabase
        .rawQuery("SELECT 1 FROM inbox WHERE text LIKE ?", arrayOf("%$text"))
        .use { it.moveToFirst() }

    /** Whether Android has bound the service. */
    private fun isListening(): Boolean = shell("dumpsys notification")
        .substringAfter("Live notification listeners", "")
        .substringBefore("Snoozed notification listeners")
        .contains("VektorListenerService")
}
