package app.vektor

import android.database.sqlite.SQLiteDatabase
import androidx.test.platform.app.InstrumentationRegistry
import java.util.concurrent.ConcurrentLinkedQueue
import kotlin.concurrent.thread
import org.json.JSONArray
import org.json.JSONObject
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
        now: Long = caughtAt,
    ) = inbox.save(packageName, key, text, postedAt, caughtAt, now)

    /** The apps are chosen at 0, with the threshold of 3 days. */
    private fun config(
        vararg packages: String,
        isHidden: Boolean = false,
        silenceDays: Int = 3,
    ) = JSONObject()
        .put("language", "ru")
        .put(
            "items",
            JSONArray(
                packages.map {
                    JSONObject()
                        .put("package", it)
                        .put("appLabel", "App")
                        .put("silenceDays", silenceDays)
                        .put("chosenAt", "1970-01-01T00:00:00.000Z")
                        .put("warningHidden", isHidden)
                },
            ),
        )
        .toString()

    /** How many days an app is silent on the day [day], and since when. */
    private fun silentOn(day: Long) = inbox.silentApps(day * 86_400_000 + 1).second
        .map { it.days to it.heardAt }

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
        assertFalse(save("paid 30", caughtAt = now - 500, now = now))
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
    fun takesNothingFromBeforeTheChoiceWhenTheClockComesToItAgain() {
        val hour = 3_600_000L
        val minute = 60_000L
        inbox.setWatched(listOf(BANK), 5 * hour)
        assertTrue(inbox.save(BANK, "key", "new", 1, caughtAt = 3 * hour, now = 3 * hour))

        // It was shown at 4 before the choice, and the system gives it again.
        for (now in listOf(4 * hour + minute, 6 * hour)) {
            assertFalse(inbox.canBeMissed(BANK, 4 * hour, now))
            assertFalse(inbox.save(BANK, "key", "old", 1, caughtAt = 4 * hour, now = now))
        }
        // New ones, also at a time that comes twice.
        assertTrue(inbox.save(BANK, "key", "at 4", 1, caughtAt = 4 * hour, now = 4 * hour))
        assertTrue(inbox.canBeMissed(BANK, 5 * hour + minute, now = 6 * hour))
    }

    @Test
    fun keepsTheEarlierChoiceWhenItIsCleared() {
        val hour = 3_600_000L
        inbox.setWatched(listOf(BANK), 5 * hour)

        inbox.clear(3 * hour)

        assertFalse(inbox.save(BANK, "key", "old", 1, caughtAt = 4 * hour, now = 6 * hour))
        assertTrue(inbox.save(BANK, "key", "new", 1, caughtAt = 6 * hour, now = 6 * hour))
    }

    @Test
    fun deletesWhatNobodyTakes() {
        val day = 24 * 3_600_000L
        inbox.setWatched(listOf(BANK), 0)
        inbox.save(BANK, "key", "old", 1, caughtAt = day, now = day)
        inbox.save(BANK, "key", "newer", 1, caughtAt = 2 * day, now = 2 * day)

        inbox.deleteOld(91 * day)
        assertEquals("old", inbox.next(null)!!.text)
        // Nothing more comes, only the time goes by.
        inbox.deleteOld(91 * day + 1)
        assertEquals("newer", inbox.next(null)!!.text)

        repeat(1000) { inbox.save(BANK, "key", "$it", 1, caughtAt = 3 * day, now = 3 * day) }
        val texts = takeAll()
        assertEquals(1000, texts.size)
        assertEquals("0", texts.first())
    }

    @Test
    fun keepsTheRowsOfTheVersionBefore() {
        inbox.close()
        context.deleteDatabase(FILE)
        SQLiteDatabase.openOrCreateDatabase(context.getDatabasePath(FILE), null).use {
            it.execSQL(
                "CREATE TABLE inbox (id INTEGER PRIMARY KEY AUTOINCREMENT, " +
                    "package TEXT NOT NULL, key TEXT NOT NULL, text TEXT NOT NULL, " +
                    "posted_at INTEGER NOT NULL, UNIQUE (package, key, text, posted_at))",
            )
            it.execSQL(
                "CREATE TABLE watched (package TEXT PRIMARY KEY, " +
                    "since INTEGER NOT NULL, last_caught_at INTEGER)",
            )
            it.execSQL("CREATE TABLE silence (id INTEGER PRIMARY KEY, config TEXT NOT NULL)")
            it.execSQL("INSERT INTO watched VALUES ('$BANK', 0, NULL)")
            it.execSQL("INSERT INTO inbox VALUES (1, '$BANK', 'key', 'paid 30', 5000)")
            it.version = 1
        }
        inbox = RawInbox(context, FILE)

        inbox.deleteOld(6000)

        assertTrue(save("paid 31"))
        assertEquals(listOf("paid 30", "paid 31"), takeAll())
    }

    @Test
    fun tellsOfASilenceThatBeganInTheVersionBefore() {
        inbox.setWatched(listOf(BANK), 0)
        inbox.setSilenceConfig(config(BANK))
        inbox.writableDatabase.run {
            execSQL("ALTER TABLE watched DROP COLUMN notified")
            version = 3
        }
        inbox.close()
        inbox = RawInbox(context, FILE)

        assertEquals(listOf(4 to 0L), silentOn(4))
    }

    @Test
    fun knowsTheSummariesButNotOfTheVersionBefore() {
        inbox.setWatched(listOf(BANK), 0)
        save("before")
        inbox.writableDatabase.run {
            execSQL("ALTER TABLE inbox RENAME TO old")
            execSQL(
                "CREATE TABLE inbox (id INTEGER PRIMARY KEY AUTOINCREMENT, " +
                    "package TEXT NOT NULL, key TEXT NOT NULL, text TEXT NOT NULL, " +
                    "posted_at INTEGER NOT NULL, caught_at INTEGER NOT NULL DEFAULT 0, " +
                    "UNIQUE (package, key, text, posted_at))",
            )
            execSQL(
                "INSERT INTO inbox " +
                    "SELECT id, package, key, text, posted_at, caught_at FROM old",
            )
            execSQL("DROP TABLE old")
            execSQL("DROP TABLE watched")
            execSQL(
                "CREATE TABLE watched (package TEXT PRIMARY KEY, since INTEGER NOT NULL, " +
                    "last_caught_at INTEGER, earlier INTEGER NOT NULL DEFAULT 0)",
            )
            execSQL("INSERT INTO watched (package, since) VALUES ('$BANK', 0)")
            version = 2
        }
        inbox.close()
        inbox = RawInbox(context, FILE)

        save("one")
        inbox.save(BANK, "group", "summary", 1, 2000, now = 2000, isSummary = true)

        val rows = buildList {
            var row = inbox.next(null)
            while (row != null) {
                add(row.text to row.isSummary)
                row = inbox.next(row.id)
            }
        }
        assertEquals(listOf("before" to null, "one" to false, "summary" to true), rows)
    }

    @Test
    fun knowsTheFirstApp() {
        assertFalse(inbox.setSilenceConfig(config()))
        assertTrue(inbox.setSilenceConfig(config(BANK)))
        assertFalse(inbox.setSilenceConfig(config(BANK, SHOP)))
        assertFalse(inbox.setSilenceConfig(config()))
        assertTrue(inbox.setSilenceConfig(config(SHOP)))
    }

    @Test
    fun tellsOfAnEpisodeOnce() {
        assertTrue(inbox.silentApps(0).second.isEmpty())
        inbox.setWatched(listOf(BANK), 0)
        inbox.setSilenceConfig(config(BANK))

        // Nothing was caught: since the choice.
        assertEquals(listOf(3 to 0L), silentOn(3))
        assertEquals("ru", inbox.silentApps(0).first)
        inbox.setNotified(inbox.silentApps(3 * 86_400_000L + 1).second.single())
        assertTrue(silentOn(4).isEmpty())

        val caughtAt = 5 * 86_400_000L
        save("paid 30", caughtAt = caughtAt)
        assertTrue(silentOn(7).isEmpty())
        assertEquals(listOf(4 to caughtAt), silentOn(9))
    }

    @Test
    fun countsTheSilenceFromTheStartOfTheReading() {
        // Chosen on the day 0, signed in again on the day 90.
        val signedInAt = 90 * 86_400_000L
        inbox.setWatched(listOf(BANK), signedInAt)
        inbox.setSilenceConfig(config(BANK))

        assertTrue(silentOn(91).isEmpty())
        assertEquals(listOf(3 to signedInAt), silentOn(93))
    }

    @Test
    fun aClockThatWasPutBackDoesNotStopTheSilence() {
        val day = 86_400_000L
        inbox.setWatched(listOf(BANK), 0)
        // The clock was 100 days ahead, and the warning was hidden then.
        assertTrue(save("paid 30", caughtAt = 100 * day))
        inbox.setSilenceConfig(config(BANK))
        inbox.setSilenceConfig(config(BANK, isHidden = true))

        assertTrue(save("paid 31", caughtAt = 5 * day))
        inbox.setSilenceConfig(config(BANK))

        assertTrue(silentOn(7).isEmpty())
        assertEquals(listOf(4 to 5 * day), silentOn(9))

        // One that comes late does not move it back.
        assertTrue(save("paid 32", caughtAt = 4 * day, now = 5 * day))
        assertEquals(listOf(4 to 5 * day), silentOn(9))
    }

    @Test
    fun anotherThresholdBringsAHiddenSilenceBack() {
        inbox.setWatched(listOf(BANK), 0)
        inbox.setSilenceConfig(config(BANK, isHidden = true))
        inbox.setSilenceConfig(config(BANK))
        assertTrue(silentOn(4).isEmpty())

        inbox.setSilenceConfig(config(BANK, isHidden = true))
        inbox.setSilenceConfig(config(BANK, silenceDays = 2))
        assertEquals(listOf(4 to 0L), silentOn(4))
    }

    @Test
    fun aSilenceIsToldUntilItEndsOrIsHidden() {
        inbox.setWatched(listOf(BANK, SHOP), 0)
        inbox.setSilenceConfig(config(BANK, SHOP))
        assertTrue(inbox.toldSilences().isEmpty())

        inbox.silentApps(4 * 86_400_000L).second.forEach(inbox::setNotified)
        assertEquals(setOf(BANK, SHOP), inbox.toldSilences())

        save("paid 30", packageName = SHOP, caughtAt = 4 * 86_400_000L)
        assertEquals(setOf(BANK), inbox.toldSilences())

        inbox.setSilenceConfig(config(BANK, SHOP, isHidden = true))
        assertTrue(inbox.toldSilences().isEmpty())
    }

    @Test
    fun hidesTheSilenceUntilTheNextNotification() {
        inbox.setWatched(listOf(BANK), 0)
        inbox.setSilenceConfig(config(BANK))
        inbox.setSilenceConfig(config(BANK, isHidden = true))
        assertTrue(silentOn(4).isEmpty())

        val caughtAt = 5 * 86_400_000L
        save("paid 30", caughtAt = caughtAt)
        // The app has not heard of it from the server yet.
        inbox.setSilenceConfig(config(BANK, isHidden = true))
        assertEquals(listOf(4 to caughtAt), silentOn(9))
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
