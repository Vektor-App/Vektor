package app.vektor

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/** When [SilenceWorker] tells of an app. */
class SilenceWorkerTest {
    private val hour = 60L * 60 * 1000
    private val heardAt = 1_000 * hour

    private fun after(hours: Long, silenceDays: Int = 3, notified: Long? = null) =
        silentDays(heardAt, silenceDays, notified, heardAt + hours * hour)

    @Test
    fun `S-14a says nothing until the threshold`() {
        assertNull(after(71))
        assertNull(after(72))
        assertEquals(3, silentDays(heardAt, 3, null, heardAt + 72 * hour + 1))
        assertEquals(4, after(96))
    }

    @Test
    fun `S-14a uses the threshold of the app`() {
        assertEquals(1, after(25, silenceDays = 1))
        assertNull(after(7 * 24, silenceDays = 7))
        // More milliseconds than an Int has.
        assertNull(after(364 * 24, silenceDays = 365))
    }

    @Test
    fun `S-14a says it once for an episode`() {
        assertNull(after(78, notified = heardAt))
        assertNull(after(1_000, notified = heardAt))
    }

    @Test
    fun `S-14a a new notification starts a new episode`() {
        val before = heardAt - 200 * hour

        assertNull(after(72, notified = before))
        assertEquals(3, after(73, notified = before))
    }
}
