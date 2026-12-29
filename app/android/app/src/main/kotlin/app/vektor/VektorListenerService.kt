package app.vektor

import android.annotation.SuppressLint
import android.app.Notification
import android.content.res.Resources
import android.database.sqlite.SQLiteException
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import android.util.Log

/** Saves the notifications of the watched packages, also with the UI closed. */
class VektorListenerService : NotificationListenerService() {
    /** At every start of the process, and when the access is given back. */
    override fun onListenerConnected() {
        connected = this
        val inbox = RawInbox.of(this)
        val missed = activeNotifications.orEmpty()
            .filter { inbox.canBeMissed(it.packageName, it.postTime) }
            .sortedBy { it.postTime }

        for (notification in missed) save(notification)
        SilenceWorker.hideExcept(this, inbox.toldSilences())
        inbox.deleteOld(System.currentTimeMillis())
        // Some can be left from the time before the process was killed.
        if (!inbox.isEmpty()) CaptureEngine.wake(this)
    }

    override fun onListenerDisconnected() {
        connected = null
    }

    override fun onNotificationPosted(notification: StatusBarNotification) {
        val inbox = RawInbox.of(this)
        if (!inbox.isWatched(notification.packageName)) return

        if (save(notification)) CaptureEngine.wake(this)
        SilenceWorker.hideExcept(this, inbox.toldSilences())
    }

    private fun save(shown: StatusBarNotification): Boolean {
        val text = textOf(shown.notification) ?: return false
        if (isSummaryOfOthers(shown)) return false

        return try {
            RawInbox.of(this).save(
                packageName = shown.packageName,
                key = shown.key,
                text = text,
                // A repeated notification keeps it, unlike `postTime`.
                postedAt = shown.notification.`when`.takeIf { it > 0 } ?: shown.postTime,
                caughtAt = shown.postTime,
                isSummary = shown.isSummary,
            )
        } catch (error: SQLiteException) {
            // Such as a full disk. Nothing of the notification goes to the log.
            Log.w("Vektor", "A notification is not saved: ${error.javaClass.simpleName}")
            false
        }
    }

    companion object {
        @Volatile
        private var connected: VektorListenerService? = null

        /**
         * How many notifications of each watched app are shown now, with the
         * summary that Android makes by itself: it counts in its limit too. Empty
         * without the access.
         */
        fun countShown(): Map<String, Int> {
            val service = connected ?: return emptyMap()
            val watched = RawInbox.of(service).watchedPackages()

            return service.activeNotifications.orEmpty()
                .filter { it.packageName in watched }
                .groupingBy { it.packageName }
                .eachCount()
        }
    }
}

/**
 * The others are saved themselves. A bank can also send a summary alone: that is
 * not lost.
 */
private fun NotificationListenerService.isSummaryOfOthers(shown: StatusBarNotification) =
    shown.isSummary && activeNotifications.orEmpty().any {
        it.isOfGroup(shown) && !it.isSummary && textOf(it.notification) != null
    }

/** By the group of the app: Android 16 changes `groupKey` after some seconds. */
private fun StatusBarNotification.isOfGroup(other: StatusBarNotification) =
    notification.group != null && notification.group == other.notification.group &&
        packageName == other.packageName && user == other.user

private val StatusBarNotification.isSummary: Boolean
    get() = notification.flags and Notification.FLAG_GROUP_SUMMARY != 0

/** The title and the text, null when there is none or the system has hidden it. */
fun textOf(notification: Notification): String? {
    val extras = notification.extras
    fun read(key: String) = extras.getCharSequence(key)?.toString()?.trim().orEmpty()

    val short = read(Notification.EXTRA_TEXT)
    val text = read(Notification.EXTRA_BIG_TEXT).ifEmpty { short }
    if (text.isEmpty() || hiddenText in listOf(text, short)) return null

    return listOf(read(Notification.EXTRA_TITLE), text)
        .filter { it.isNotEmpty() }
        .joinToString("\n")
}

/**
 * What Android 15 and newer write instead of a text with a one-time code. There
 * is no public way to ask; null on older versions.
 */
@get:SuppressLint("DiscouragedApi")
private val hiddenText: String?
    get() {
        val system = Resources.getSystem()
        val id = system.getIdentifier("redacted_notification_message", "string", "android")

        return if (id == 0) null else system.getString(id)
    }
