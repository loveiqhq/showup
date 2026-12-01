/*
 * ShownClock.kt
 * ShowUp · how long a question has been in front of the person, foreground time only (SHOWUP-201, R5)
 *
 * `seconds_shown` feeds "which questions get read": a phone left in a pocket for an hour must not
 * count as an hour of reading. So the clock runs only while the app is in front. Pure, with the
 * time source injected.
 */
package com.showup.date.matchmate

import java.time.Duration
import java.time.Instant

class ShownClock(private val now: () -> Instant) {
    private var accumulated: Duration = Duration.ZERO
    private var runningSince: Instant? = null

    /** A new card, in front now: zero, running. */
    fun start() {
        accumulated = Duration.ZERO
        runningSince = now()
    }

    /** The app left the front. */
    fun pause() {
        runningSince?.let { accumulated += interval(it) }
        runningSince = null
    }

    /** The app is back in front. */
    fun resume() {
        if (runningSince == null) runningSince = now()
    }

    /** A new card: zero again, and running only if the app is in front. */
    fun restart() {
        accumulated = Duration.ZERO
        if (runningSince != null) runningSince = now()
    }

    fun elapsedWholeSeconds(): Long {
        val live = runningSince?.let { interval(it) } ?: Duration.ZERO
        return (accumulated + live).seconds.coerceAtLeast(0)
    }

    /** Wall-clock time can step backwards; an interval never reads below zero. */
    private fun interval(since: Instant): Duration =
        Duration.between(since, now()).coerceAtLeast(Duration.ZERO)
}
