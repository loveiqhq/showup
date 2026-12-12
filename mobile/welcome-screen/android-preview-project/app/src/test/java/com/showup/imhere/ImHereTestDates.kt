/*
 * ImHereTestDates.kt
 * ShowUp · the `imHere` block for the tests' own dates (SHOWUP-211)
 *
 * Every test that used to set `checkedIn` or `arrival` on an `ActiveDate` now says the same thing through the one
 * block those two fields were read from: the viewer's own I'm here ([you]) and the other person's ([partnerAt]).
 */
package com.showup.imhere

import java.time.Instant

/**
 * The block of a date meeting at [meetAt]: the window from it, the viewer's own I'm here stored when [you], the other
 * person's at [partnerAt]. Both stored is `both`; [met] is a scan or a confirm.
 */
fun hereAt(meetAt: Instant, you: Boolean = false, partnerAt: Instant? = null, met: Boolean = false): ImHere =
    ImHere.initial(meetAt).copy(
        state = when {
            !you -> ImHereState.None
            partnerAt != null -> ImHereState.Both
            else -> ImHereState.You
        },
        met = met,
        partnerHere = partnerAt != null,
        partnerHereAt = partnerAt,
    )
