package app.vektor

import android.content.ContentValues
import android.content.Context
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteDatabase.CONFLICT_IGNORE
import android.database.sqlite.SQLiteOpenHelper
import org.json.JSONObject

/**
 * In milliseconds: a new notification comes here a moment after its time, and a
 * phone corrects its clock by itself.
 */
private const val CLOCK_SLACK = 10_000L

/** Of what nobody has taken: as long as the app keeps a text, and not without end. */
private const val KEPT_FOR = 90L * 24 * 60 * 60 * 1000
private const val KEPT_ROWS = 1000

/** A notification as it is in the inbox. */
class RawRow(
    val id: Long,
    val packageName: String,
    val key: String,
    val text: String,
    val postedAt: Long,
    /** Of a group. Null: saved before that was written down. */
    val isSummary: Boolean?,
)

/**
 * Keeps the notifications of the watched packages until Dart has taken them, so
 * they survive the death of the process. What to watch is in the same database:
 * a notification is saved and a package is given up one after the other.
 */
class RawInbox(context: Context, name: String = "raw_inbox.db") :
    SQLiteOpenHelper(context, name, null, 3) {

    init {
        // A second file would keep the texts after they are deleted here.
        setWriteAheadLoggingEnabled(false)
    }

    override fun onConfigure(db: SQLiteDatabase) {
        db.rawQuery("PRAGMA secure_delete = ON", null).use { it.moveToFirst() }
        // That does not clean the journal, which a phone can keep as it is.
        db.rawQuery("PRAGMA journal_mode = TRUNCATE", null).use { it.moveToFirst() }
    }

    override fun onCreate(db: SQLiteDatabase) {
        // Without AUTOINCREMENT an id is used again after its row is deleted.
        db.execSQL(
            """
            CREATE TABLE inbox (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                package TEXT NOT NULL,
                key TEXT NOT NULL,
                text TEXT NOT NULL,
                posted_at INTEGER NOT NULL,
                caught_at INTEGER NOT NULL DEFAULT 0,
                is_summary INTEGER,
                UNIQUE (package, key, text, posted_at)
            )
            """,
        )
        db.execSQL(
            """
            CREATE TABLE watched (
                package TEXT PRIMARY KEY,
                since INTEGER NOT NULL,
                last_caught_at INTEGER,
                earlier INTEGER NOT NULL DEFAULT 0
            )
            """,
        )
        db.execSQL("CREATE TABLE silence (id INTEGER PRIMARY KEY, config TEXT NOT NULL)")
    }

    override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) {
        if (oldVersion < 2) {
            db.execSQL("ALTER TABLE inbox ADD COLUMN caught_at INTEGER NOT NULL DEFAULT 0")
            db.execSQL("UPDATE inbox SET caught_at = posted_at")
            db.execSQL("ALTER TABLE watched ADD COLUMN earlier INTEGER NOT NULL DEFAULT 0")
        }
        db.execSQL("ALTER TABLE inbox ADD COLUMN is_summary INTEGER")
    }

    /**
     * [postedAt] is of the bank, [caughtAt] of the system. False when it is not
     * of a watched package, is from before that was chosen, or is in the inbox
     * already.
     */
    fun save(
        packageName: String,
        key: String,
        text: String,
        postedAt: Long,
        caughtAt: Long,
        now: Long = System.currentTimeMillis(),
        isSummary: Boolean = false,
    ): Boolean = inTransaction {
        // The system gives an old one again when it groups them.
        val choice = choiceOf(packageName, now) ?: return@inTransaction false
        execSQL(
            "UPDATE watched SET since = ?, earlier = ? WHERE package = ?",
            arrayOf<Any>(choice.since, choice.earlier, packageName),
        )
        if (!choice.includes(caughtAt, now)) return@inTransaction false

        val row = ContentValues().apply {
            put("package", packageName)
            put("key", key)
            put("text", text)
            put("posted_at", postedAt)
            put("caught_at", caughtAt)
            put("is_summary", isSummary)
        }
        val id = insertWithOnConflict("inbox", null, row, CONFLICT_IGNORE)
        execSQL(
            "UPDATE watched SET last_caught_at = MAX(COALESCE(last_caught_at, 0), ?) " +
                "WHERE package = ?",
            arrayOf<Any>(caughtAt, packageName),
        )
        purge(now)

        id != -1L
    }

    fun isWatched(packageName: String): Boolean =
        readableDatabase.has("SELECT 1 FROM watched WHERE package = ?", packageName)

    /**
     * Whether a notification that is still shown can have come while nobody
     * listened. The last one that was caught is included: another one can have
     * the same time, and a repeated one is recognized later.
     */
    fun canBeMissed(
        packageName: String,
        caughtAt: Long,
        now: Long = System.currentTimeMillis(),
    ): Boolean {
        val choice = readableDatabase.choiceOf(packageName, now) ?: return false

        return choice.includes(caughtAt, now) && readableDatabase.has(
            // One that is still to come is from before the clock was put back.
            "SELECT 1 FROM watched WHERE package = ? " +
                "AND (COALESCE(last_caught_at, 0) <= CAST(? AS INTEGER) " +
                "OR last_caught_at > CAST(? AS INTEGER))",
            packageName,
            "$caughtAt",
            "$now",
        )
    }

    /** Deletes the row [done] and gives the oldest one that is left. */
    fun next(done: Long?): RawRow? = inTransaction {
        if (done != null) delete("inbox", "id = ?", arrayOf("$done"))

        rawQuery(
            "SELECT id, package, key, text, posted_at, is_summary FROM inbox ORDER BY id LIMIT 1",
            null,
        ).use {
            if (!it.moveToFirst()) return@inTransaction null

            RawRow(
                id = it.getLong(0),
                packageName = it.getString(1),
                key = it.getString(2),
                text = it.getString(3),
                postedAt = it.getLong(4),
                isSummary = if (it.isNull(5)) null else it.getInt(5) != 0,
            )
        }
    }

    /** Also when nothing more comes. */
    fun deleteOld(now: Long) = inTransaction { purge(now) }

    fun isEmpty(): Boolean = !readableDatabase.has("SELECT 1 FROM inbox LIMIT 1")

    /** Also deletes everything of the packages that are not in [packages]. */
    fun setWatched(packages: Collection<String>, now: Long) = inTransaction {
        for (packageName in watched() - packages.toSet()) {
            delete("watched", "package = ?", arrayOf(packageName))
            delete("inbox", "package = ?", arrayOf(packageName))
        }
        for (packageName in packages) {
            val row = ContentValues().apply {
                put("package", packageName)
                put("since", now)
            }
            insertWithOnConflict("watched", null, row, CONFLICT_IGNORE)
        }
    }

    /**
     * Deletes everything that was caught, for the end of a session. What is still
     * shown is from before [now], so it is not caught again unless its app shows
     * it anew.
     */
    fun clear(now: Long) = inTransaction {
        delete("inbox", null, null)
        execSQL("UPDATE watched SET earlier = MAX(earlier, since), since = ?", arrayOf<Any>(now))
    }

    /** The JSON of `SilenceConfig`. True: it has the first app in it. */
    fun setSilenceConfig(config: String): Boolean = inTransaction {
        val before = rawQuery("SELECT config FROM silence", null).use {
            if (it.moveToFirst()) it.getString(0) else null
        }
        execSQL("INSERT OR REPLACE INTO silence (id, config) VALUES (1, ?)", arrayOf(config))

        hasItems(config) && (before == null || !hasItems(before))
    }

    private fun hasItems(config: String) = JSONObject(config).getJSONArray("items").length() > 0

    private fun SQLiteDatabase.purge(now: Long) {
        delete("inbox", "caught_at < ?", arrayOf("${now - KEPT_FOR}"))
        execSQL(
            "DELETE FROM inbox WHERE id <= " +
                "(SELECT id FROM inbox ORDER BY id DESC LIMIT 1 OFFSET $KEPT_ROWS)",
        )
    }

    private fun SQLiteDatabase.watched(): Set<String> =
        rawQuery("SELECT package FROM watched", null).use {
            buildSet { while (it.moveToNext()) add(it.getString(0)) }
        }

    /**
     * Since when a package is watched. When the clock was put back before that,
     * [since] is the moment of now, and until [earlier] the clock has times for the
     * second time: something from before the choice can have them too.
     */
    private class Choice(val since: Long, val earlier: Long) {
        /** At a time that comes twice only what is given at once is new. */
        fun includes(caughtAt: Long, now: Long): Boolean =
            caughtAt in since..now + CLOCK_SLACK &&
                (caughtAt > earlier || caughtAt >= now - CLOCK_SLACK)
    }

    /** Null when the package is not watched. */
    private fun SQLiteDatabase.choiceOf(packageName: String, now: Long): Choice? =
        rawQuery(
            "SELECT since, earlier FROM watched WHERE package = ?",
            arrayOf(packageName),
        ).use {
            if (!it.moveToFirst()) return null
            val (since, earlier) = it.getLong(0) to it.getLong(1)

            if (since > now + CLOCK_SLACK) Choice(now - CLOCK_SLACK, maxOf(since, earlier))
            else Choice(since, earlier)
        }

    private fun SQLiteDatabase.has(sql: String, vararg args: String): Boolean =
        rawQuery(sql, args).use { it.moveToFirst() }

    private fun <T> inTransaction(block: SQLiteDatabase.() -> T): T {
        val db = writableDatabase
        db.beginTransaction()

        try {
            return db.block().also { db.setTransactionSuccessful() }
        } finally {
            db.endTransaction()
        }
    }

    companion object {
        private var instance: RawInbox? = null

        /** One for the process: the listener and both engines use it. */
        @Synchronized
        fun of(context: Context): RawInbox =
            instance ?: RawInbox(context.applicationContext).also { instance = it }
    }
}
