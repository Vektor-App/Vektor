package app.vektor

import android.database.sqlite.SQLiteDatabase
import androidx.test.platform.app.InstrumentationRegistry
import java.util.concurrent.ConcurrentLinkedQueue
import kotlin.concurrent.thread
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test

private const val BANK = "com.example.bank"
private const val SHOP = "com.example.shop"
private const val FILE = "raw_inbox_test.db"

class RawInboxTest {
    private val context = InstrumentationRegistry.getInstrumentation().targetContext
    private lateinit var inbox: RawInbox

    @Before
    fun open() {
        inbox = RawInbox(context, FILE)
    }

    @After
    fun delete() {
        inbox.close()
        context.deleteDatabase(FILE)
    }

    private fun save(
        text: String,
        packageName: String = BANK,
        key: String = "key",
        postedAt: Long = 1000,
        caughtAt: Long = 2000,
    ) = inbox.save(packageName, key, text, postedAt, caughtAt)

    private fun takeAll(): List<String> = buildList {
        var row = inbox.next(null)
        while (row != null) {
            add(row.text)
            row = inbox.next(row.id)
        }
    }

    @Test
    fun savesOnlyWatchedPackages() {
        assertFalse(save("before"))
        inbox.setWatched(listOf(BANK), 0)

        assertFalse(save("other", packageName = SHOP))
        assertTrue(save("paid 30"))
        assertEquals(listOf("paid 30"), takeAll())
        assertTrue(inbox.isEmpty())
    }

    @Test
    fun keepsTheRowsWhenTheProcessDies() {
        inbox.setWatched(listOf(BANK), 0)
        save("paid 30")
        save("paid 31")
        val taken = inbox.next(null)!!

        inbox.close()
        inbox = RawInbox(context, FILE)

        // The first one was taken, but nobody has said that it is done.
        assertEquals(taken.id, inbox.next(null)!!.id)
        assertEquals(listOf("paid 30", "paid 31"), takeAll())
        assertTrue(inbox.isWatched(BANK))
    }

    @Test
    fun clearsEverythingAndCatchesNothingFromBefore() {
        val now = System.currentTimeMillis()
        inbox.setWatched(listOf(BANK), now - 1000)
        assertTrue(save("paid 30", caughtAt = now - 500))

        inbox.clear(now)

        assertTrue(inbox.isEmpty())
        assertTrue(inbox.isWatched(BANK))
        // It is still shown.
        assertFalse(inbox.canBeMissed(BANK, now - 500))
        assertFalse(save("paid 30", caughtAt = now - 500))
        assertTrue(save("paid 31", caughtAt = now))
    }

    @Test
    fun hasARepeatedNotificationOnce() {
        inbox.setWatched(listOf(BANK), 0)

        assertTrue(save("paid 30", caughtAt = 2000))
        assertFalse(save("paid 30", caughtAt = 3000))
        assertTrue(save("paid 31"))
        assertTrue(save("paid 30", postedAt = 1001))
        assertTrue(save("paid 30", key = "other"))
        assertEquals(4, takeAll().size)
    }

    @Test
    fun givesUpAPackageWithAllThatIsOfIt() {
        inbox.setWatched(listOf(BANK, SHOP), 0)
        save("paid 30")
        save("ordered", packageName = SHOP)

        inbox.setWatched(listOf(SHOP), 5000)

        assertFalse(save("paid 31"))
        assertEquals(listOf("ordered"), takeAll())
        // Another user of the phone starts anew.
        inbox.setWatched(listOf(SHOP, BANK), 6000)
        assertFalse(inbox.canBeMissed(BANK, 5999))
        assertTrue(inbox.canBeMissed(BANK, 6000))
        assertTrue(inbox.canBeMissed(SHOP, 2000))
    }

    @Test
    fun aLateAnswerDeletesNothingOfTheNextUser() {
        inbox.setWatched(listOf(BANK), 0)
        save("of anna")
        val taken = inbox.next(null)!!
        inbox.setWatched(emptyList(), 0)
        inbox.setWatched(listOf(BANK), 0)
        save("of bob")

        assertEquals("of bob", inbox.next(taken.id)!!.text)
    }

    @Test
    fun knowsWhatCanHaveBeenMissed() {
        assertFalse(inbox.canBeMissed(BANK, 9000))
        inbox.setWatched(listOf(BANK), 1500)
        assertFalse(inbox.canBeMissed(BANK, 1499))

        save("paid 30", caughtAt = 2000)

        assertFalse(inbox.canBeMissed(BANK, 1999))
        assertTrue(inbox.canBeMissed(BANK, 2000))
        assertTrue(inbox.canBeMissed(BANK, 2001))
    }

    @Test
    fun takesNothingFromBeforeTheChoice() {
        inbox.setWatched(listOf(BANK), 5000)

        assertFalse(inbox.save(BANK, "key", "old", 1, caughtAt = 4999, now = 5000))
        assertTrue(inbox.save(BANK, "key", "new", 1, caughtAt = 5000, now = 5000))
        assertFalse(inbox.canBeMissed(BANK, 4999, now = 5000))
    }

    @Test
    fun startsAnewWhenTheClockWasPutBack() {
        val hour = 3_600_000L
        inbox.setWatched(listOf(BANK), 5 * hour)
        val now = 3 * hour

        // Shown before the choice, one of them at a time that comes again.
        for (caughtAt in listOf(hour, 4 * hour)) {
            assertFalse(inbox.canBeMissed(BANK, caughtAt, now))
            assertFalse(inbox.save(BANK, "key", "old", 1, caughtAt, now))
        }
        // The system gives a new one a moment later.
        assertTrue(inbox.save(BANK, "key", "new", 1, caughtAt = now - 100, now = now))
        assertTrue(inbox.canBeMissed(BANK, now, now))
        assertFalse(inbox.save(BANK, "key", "old", 1, caughtAt = hour, now = 6 * hour))
    }

    @Test
    fun aSmallCorrectionOfTheClockLosesNothing() {
        inbox.setWatched(listOf(BANK), 0)

        assertTrue(inbox.save(BANK, "key", "new", 1, caughtAt = 50_000, now = 49_900))
    }

    @Test
    fun knowsWhatWasMissedWhenTheClockWasPutBack() {
        val hour = 3_600_000L
        inbox.setWatched(listOf(BANK), hour)
        inbox.save(BANK, "key", "paid 30", 1, caughtAt = 5 * hour, now = 5 * hour)

        assertTrue(inbox.canBeMissed(BANK, 2 * hour, now = 3 * hour))
    }

    @Test
    fun keepsNoTextsInAJournal() {
        fun mode(db: SQLiteDatabase) = db.rawQuery("PRAGMA journal_mode", null).use {
            it.moveToFirst()
            it.getString(0)
        }

        assertEquals("truncate", mode(inbox.readableDatabase))
        assertEquals("truncate", mode(inbox.writableDatabase))
    }

    @Test
    fun leavesNoTextInTheFiles() {
        inbox.setWatched(listOf(BANK), 0)
        save("a secret of the bank")
        fun files() = context.getDatabasePath(FILE).parentFile!!
            .listFiles { file -> file.name.startsWith(FILE) }!!
            .joinToString { it.readBytes().toString(Charsets.ISO_8859_1) }
        assertTrue(files().contains("a secret"))

        takeAll()

        assertFalse(files().contains("a secret"))
    }

    @Test
    fun takesAndSavesAtTheSameTime() {
        inbox.setWatched(listOf(BANK), 0)
        val taken = ConcurrentLinkedQueue<String>()
        val writers = List(2) { writer ->
            thread { repeat(100) { save("$writer/$it") } }
        }
        val reader = thread {
            while (taken.size < 200) taken.addAll(takeAll())
        }

        (writers + reader).forEach { it.join(30_000) }

        assertEquals(200, taken.size)
        assertEquals(200, taken.toSet().size)
        assertNull(inbox.next(null))
    }
}
