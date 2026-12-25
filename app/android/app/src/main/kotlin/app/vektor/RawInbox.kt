package app.vektor

import android.content.ContentValues
import android.content.Context
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteDatabase.CONFLICT_IGNORE
import android.database.sqlite.SQLiteOpenHelper

/**
 * In milliseconds: a new notification comes here a moment after its time, and a
 * phone corrects its clock by itself.
 */
private const val CLOCK_SLACK = 10_000L

/** A notification as it is in the inbox. */
class RawRow(
    val id: Long,
    val packageName: String,
    val key: String,
    val text: String,
    val postedAt: Long,
)

/**
 * Keeps the notifications of the watched packages until Dart has taken them, so
 * they survive the death of the process. What to watch is in the same database:
 * a notification is saved and a package is given up one after the other.
 */
class RawInbox(context: Context, name: String = "raw_inbox.db") :
    SQLiteOpenHelper(context, name, null, 1) {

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
                UNIQUE (package, key, text, posted_at)
            )
            """,
        )
        db.execSQL(
            """
            CREATE TABLE watched (
                package TEXT PRIMARY KEY,
                since INTEGER NOT NULL,
                last_caught_at INTEGER
            )
            """,
        )
        db.execSQL("CREATE TABLE silence (id INTEGER PRIMARY KEY, config TEXT NOT NULL)")
    }

    override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) = Unit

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
    ): Boolean = inTransaction {
        // The system gives an old one again when it groups them.
        val since = choiceOf(packageName, now) ?: return@inTransaction false
        execSQL(
            "UPDATE watched SET since = ? WHERE package = ? AND since <> ?",
            arrayOf<Any>(since, packageName, since),
        )
        if (caughtAt !in since..now + CLOCK_SLACK) return@inTransaction false

        val row = ContentValues().apply {
            put("package", packageName)
            put("key", key)
            put("text", text)
            put("posted_at", postedAt)
        }
        val id = insertWithOnConflict("inbox", null, row, CONFLICT_IGNORE)
        execSQL(
            "UPDATE watched SET last_caught_at = MAX(COALESCE(last_caught_at, 0), ?) " +
                "WHERE package = ?",
            arrayOf<Any>(caughtAt, packageName),
        )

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
        val since = readableDatabase.choiceOf(packageName, now) ?: return false

        return caughtAt in since..now + CLOCK_SLACK && readableDatabase.has(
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
            "SELECT id, package, key, text, posted_at FROM inbox ORDER BY id LIMIT 1",
            null,
        ).use {
            if (!it.moveToFirst()) return@inTransaction null

            RawRow(it.getLong(0), it.getString(1), it.getString(2), it.getString(3), it.getLong(4))
        }
    }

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
     * shown is from before [now], so it is not caught again.
     */
    fun clear(now: Long) = inTransaction {
        delete("inbox", null, null)
        execSQL("UPDATE watched SET since = ?", arrayOf<Any>(now))
    }

    /** The JSON of `SilenceConfig`. */
    fun setSilenceConfig(config: String) = inTransaction {
        execSQL("INSERT OR REPLACE INTO silence (id, config) VALUES (1, ?)", arrayOf(config))
    }

    private fun SQLiteDatabase.watched(): Set<String> =
        rawQuery("SELECT package FROM watched", null).use {
            buildSet { while (it.moveToNext()) add(it.getString(0)) }
        }

    /**
     * Since when the package is watched, null when it is not. When the clock was
     * put back before the choice, that counts from now on. What is still to come
     * then is from before that too.
     */
    private fun SQLiteDatabase.choiceOf(packageName: String, now: Long): Long? =
        rawQuery("SELECT since FROM watched WHERE package = ?", arrayOf(packageName)).use {
            if (!it.moveToFirst()) return null
            val since = it.getLong(0)

            if (since > now + CLOCK_SLACK) now - CLOCK_SLACK else since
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
