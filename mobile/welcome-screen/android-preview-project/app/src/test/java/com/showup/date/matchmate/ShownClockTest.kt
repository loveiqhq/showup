/*
 * ShownClockTest.kt
 * ShowUp · seconds_shown counts foreground time only (SHOWUP-201, R5)
 */
package com.showup.date.matchmate

import org.junit.Assert.assertEquals
import org.junit.Test
import java.time.Duration
import java.time.Instant

class ShownClockTest {
    private var now = Instant.parse("2026-11-29T10:00:00Z")
    private fun clock() = ShownClock { now }
    private fun advance(ms: Long) { now = now.plus(Duration.ofMillis(ms)) }

    @Test
    fun `foreground time accumulates across pause and resume, background time does not`() {
        val c = clock()
        c.start(); advance(5_000)
        c.pause(); advance(60_000)
        c.resume(); advance(3_000)
        assertEquals(8L, c.elapsedWholeSeconds())
    }

    @Test
    fun `whole seconds round down`() {
        val c = clock()
        c.start(); advance(2_999)
        assertEquals(2L, c.elapsedWholeSeconds())
        advance(1)
        assertEquals(3L, c.elapsedWholeSeconds())
    }

    @Test
    fun `restart zeroes it and keeps counting while in front`() {
        val c = clock()
        c.start(); advance(9_000)
        c.restart()
        assertEquals(0L, c.elapsedWholeSeconds())
        advance(4_000)
        assertEquals(4L, c.elapsedWholeSeconds())
    }

    @Test
    fun `restart while paused stays paused`() {
        val c = clock()
        c.start(); advance(2_000); c.pause()
        c.restart(); advance(30_000)
        assertEquals(0L, c.elapsedWholeSeconds())
        c.resume(); advance(1_000)
        assertEquals(1L, c.elapsedWholeSeconds())
    }

    @Test
    fun `pause twice and resume twice do not double count`() {
        val c = clock()
        c.start(); advance(1_000)
        c.pause(); c.pause(); advance(5_000)
        c.resume(); c.resume(); advance(1_000)
        assertEquals(2L, c.elapsedWholeSeconds())
    }

    @Test
    fun `a clock that steps back reads zero, never negative`() {
        val c = clock()
        c.start(); advance(-10_000)
        assertEquals(0L, c.elapsedWholeSeconds())
        advance(4_000) // still before the start
        assertEquals(0L, c.elapsedWholeSeconds())
        c.pause()
        assertEquals(0L, c.elapsedWholeSeconds())
        c.resume(); advance(2_000)
        assertEquals(2L, c.elapsedWholeSeconds())
    }

    @Test
    fun `pause before start is a no-op and the clock reads zero`() {
        val c = clock()
        c.pause(); advance(5_000)
        assertEquals(0L, c.elapsedWholeSeconds())
    }
}
