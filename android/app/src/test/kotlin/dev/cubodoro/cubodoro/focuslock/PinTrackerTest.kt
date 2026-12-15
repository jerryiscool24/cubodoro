package dev.cubodoro.cubodoro.focuslock

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * Telling from the pinned state alone what the user did: Android reports
 * neither an accepted nor a declined prompt, nor an unpin.
 */
class PinTrackerTest {
    private val pinning = FakePinning()
    private var time = 0L
    private var unpins = 0
    private val answers = mutableListOf<Boolean>()
    private val tracker =
        PinTracker(pinning, now = { time }, onUserUnpinned = { unpins++ }).apply { inFront = true }

    private fun lock() = tracker.lock(END) { answers += it }

    private fun lockAndAccept() {
        lock()
        pinning.isPinned = true
        tracker.check()
    }

    @Test
    fun `a lock holds once the user accepts the prompt`() {
        lock()
        tracker.check()
        assertEquals(1, pinning.prompts)
        assertEquals(emptyList<Boolean>(), answers)

        pinning.isPinned = true
        tracker.check()

        assertEquals(listOf(true), answers)
    }

    @Test
    fun `a lock the system refuses fails`() {
        pinning.refuses = true
        lock()

        assertEquals(listOf(false), answers)
        assertFalse(tracker.needsCheck)
    }

    @Test
    fun `a declined prompt is a failed lock and not an unpin`() {
        lock()
        tracker.check()
        tracker.unlock()
        tracker.check()

        assertEquals(listOf(false), answers)
        assertEquals(0, unpins)
    }

    @Test
    fun `the user's unpin is reported once`() {
        lockAndAccept()

        pinning.isPinned = false
        repeat(2) { tracker.check() }

        assertEquals(1, unpins)
        assertFalse(tracker.needsCheck)
    }

    @Test
    fun `unlocking unpins and is not reported`() {
        pinning.stopsLate = true
        lockAndAccept()

        tracker.unlock()
        tracker.check()
        pinning.isPinned = false
        tracker.check()

        assertEquals(0, unpins)
        assertFalse(tracker.needsCheck)
    }

    @Test
    fun `an unpin just before the unlock is still reported`() {
        lockAndAccept()

        pinning.isPinned = false
        tracker.unlock()

        assertEquals(1, unpins)
    }

    @Test
    fun `a prompt accepted just before the unlock held, and is undone`() {
        lock()
        pinning.isPinned = true
        tracker.unlock()

        assertEquals(listOf(true), answers)
        assertFalse(pinning.isPinned)
        assertEquals(0, unpins)
    }

    @Test
    fun `a prompt accepted after the unlock does not leave the app pinned`() {
        lock()
        tracker.unlock()
        repeat(3) { tracker.check() }
        assertTrue(tracker.needsCheck)

        pinning.isPinned = true
        tracker.check()
        tracker.check()

        assertFalse(pinning.isPinned)
        assertFalse(tracker.needsCheck)
        assertEquals(0, unpins)
    }

    @Test
    fun `locking right after an unlock waits for the old pin to go`() {
        pinning.stopsLate = true
        lockAndAccept()
        tracker.unlock()
        lock()
        tracker.check()
        assertEquals(1, pinning.prompts)

        pinning.isPinned = false
        tracker.check()

        assertEquals(2, pinning.prompts)
        assertEquals(listOf(true), answers)
        assertEquals(0, unpins)
    }

    @Test
    fun `locking again while pinned keeps the pin and takes the new end`() {
        lockAndAccept()
        tracker.lock(END + 1) { answers += it }

        time = END
        tracker.check()

        assertEquals(1, pinning.prompts)
        assertEquals(listOf(true, true), answers)
        assertTrue(pinning.isPinned)
    }

    @Test
    fun `the prompt waits until the app is in front`() {
        tracker.inFront = false
        lock()
        assertEquals(0, pinning.prompts)

        tracker.inFront = true
        tracker.check()

        assertEquals(1, pinning.prompts)
    }

    @Test
    fun `the lock ends at its time without being told`() {
        lockAndAccept()

        time = END
        tracker.check()

        assertFalse(pinning.isPinned)
        assertEquals(0, unpins)
    }

    @Test
    fun `a lock replaced while the user is asked fails`() {
        lock()
        lock()
        pinning.isPinned = true
        tracker.check()

        assertEquals(listOf(false, true), answers)
    }

    @Test
    fun `unlocking clears a pin left by a killed session, unreported`() {
        pinning.isPinned = true
        tracker.unlock()
        tracker.check()

        assertFalse(pinning.isPinned)
        assertFalse(tracker.needsCheck)
        assertEquals(0, unpins)
    }

    @Test
    fun `unlocking with no lock does nothing`() {
        tracker.unlock()

        assertEquals(0, pinning.stops)
        assertFalse(tracker.needsCheck)
    }

    @Test
    fun `behind another app only a pin in place is worth checking`() {
        lock()
        tracker.inFront = false
        assertFalse(tracker.needsCheck)

        pinning.isPinned = true
        tracker.check()

        assertTrue(tracker.needsCheck)
    }

    private companion object {
        const val END = 1_000L
    }
}
