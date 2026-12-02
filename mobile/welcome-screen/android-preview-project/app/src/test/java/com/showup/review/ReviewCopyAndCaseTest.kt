/*
 * ReviewCopyAndCaseTest.kt
 * ShowUp · the copy constants, the no-pronoun rule and `whatHappensCase` (SHOWUP-203)
 *
 * A checker reads the strings from the ticket in Task 9; this pins the rule and a few key strings.
 */
package com.showup.review

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class ReviewCopyAndCaseTest {

    private val banned = Regex("\\b(she|he|her|hers|his|him)\\b", RegexOption.IGNORE_CASE)

    @Test
    fun `no string holds a pronoun`() {
        // A name that is itself "He"-like is not the point: the sample names are not pronouns.
        for (s in ReviewCopy.allStrings("Leonie", "Cafe Krone", "19:00")) {
            assertFalse("pronoun in: $s", banned.containsMatchIn(s))
        }
    }

    @Test
    fun `the charms are the 16 of section 51, in order`() {
        assertEquals(
            listOf(
                "spark", "butterflies", "greenflag", "laugh", "listener", "vibes", "safe", "curious",
                "easytalk", "seen", "connection", "kind", "energy", "easygoing", "romantic", "confident",
            ),
            ReviewCopy.charmIds,
        )
        assertEquals(
            listOf(
                "Spark", "Butterflies", "Green flag", "Made me laugh", "Great listener", "Good vibes", "Felt safe", "Curious mind",
                "Easy to talk to", "Made me feel seen", "Felt a connection", "Genuinely kind", "Great energy", "Easygoing",
                "Felt romantic", "Confident",
            ),
            ReviewCopy.charms.map { it.label },
        )
    }

    @Test
    fun `key strings are the tickets`() {
        assertEquals("Review your date", ReviewCopy.HEADER)
        assertEquals("Did you show up to Leonie?", ReviewCopy.selfQuestion("Leonie"))
        assertEquals("Did Leonie show up?", ReviewCopy.partnerQuestion("Leonie"))
        assertEquals("Did you meet at Cafe Krone?", ReviewCopy.placeQuestion("Cafe Krone"))
        assertEquals("Did you meet at 7:00 PM?", ReviewCopy.timeQuestion("7:00 PM"))
        assertEquals("How was your time with Leonie?", ReviewCopy.vibeQuestion("Leonie"))
        assertEquals("I'd love to see Leonie again", ReviewCopy.vibeRows("Leonie")[0].title)
        assertEquals("Positive impact: You can match again in the future.", ReviewCopy.vibeRows("Leonie")[0].sub)
        assertEquals("Positive impact · no rematch with this person", ReviewCopy.vibeRows("Leonie")[1].sub)
        assertEquals("No impact · no rematch", ReviewCopy.vibeRows("Leonie")[2].sub)
        assertEquals("Send Leonie a charm?", ReviewCopy.charmTitle("Leonie"))
        assertEquals("Send review", ReviewCopy.SEND)
        assertEquals("Answer every question above to send your review.", ReviewCopy.SEND_HINT)
        assertEquals("Couldn't send your review. Check your connection and try again.", ReviewCopy.SEND_FAILED)
        assertEquals("Search reopens after your review and your Show-up Rate.", ReviewCopy.TAB_BAR_HINT)
        assertEquals("Send your review. Then check your Show-up Rate, and Search reopens.", ReviewCopy.WHAT_NEXT_CLOSING)
        assertEquals("How your Show-up Rate changes.", ReviewCopy.WHY_P2_BOLD)
        assertTrue(ReviewCopy.whyP2Rest("Leonie").contains("reached out to Leonie in Chat before the date"))
        assertTrue(ReviewCopy.WHY_P1.contains("Show-up Rate of your date — please provide honest answers."))
    }

    @Test
    fun `no string holds an emoji or a curly quote`() {
        for (s in ReviewCopy.allStrings("Leonie", "Cafe Krone", "19:00")) {
            assertTrue(s, s.none { it.code > 0x2FFF || it == '’' || it == '‘' })
        }
    }

    // ── whatHappensCase ───────────────────────────────────────────────────────────────────────

    private val att = listOf<Attendance?>(null, Attendance.OnTime, Attendance.Late, Attendance.No)
    private val vibes = listOf<Int?>(null, 0, 1, 2)

    @Test
    fun `every combination follows the reference`() {
        for (s in att) for (p in att) for (v in vibes) {
            val expected = when {
                s == Attendance.No || p == Attendance.No -> WhatHappensCase.Pending // Review 02's cases
                s == null || p == null -> WhatHappensCase.Pending
                v == 0 -> WhatHappensCase.SeeAgain
                v == 1 || v == 2 -> WhatHappensCase.NoRematch
                else -> WhatHappensCase.Pending
            }
            assertEquals("$s/$p/$v", expected, whatHappensCase(ReviewAnswers(s, p, vibe = v)))
        }
    }

    @Test
    fun `the vibe changes the card`() {
        val both = ReviewAnswers(Attendance.OnTime, Attendance.OnTime).withMetPlace(YesNo.Yes)
        assertEquals(WhatHappensCase.SeeAgain, whatHappensCase(both.withVibe(0)))
        assertEquals(WhatHappensCase.NoRematch, whatHappensCase(both.withVibe(1)))
        assertEquals(WhatHappensCase.NoRematch, whatHappensCase(both.withVibe(2)))
        assertEquals(WhatHappensCase.Pending, whatHappensCase(both))
    }

    @Test
    fun `the lines per case`() {
        assertEquals(
            listOf(
                "We're happy to hear you had a great time. Tell your friends about Show Up.",
                "You and Leonie can match again if Leonie would also love to see you again.",
            ),
            lines(WhatHappensCase.SeeAgain, "Leonie"),
        )
        assertEquals(listOf("You and Leonie will not match again."), lines(WhatHappensCase.NoRematch, "Leonie"))
        assertEquals(emptyList<String>(), lines(WhatHappensCase.Pending, "Leonie"))
    }

    @Test
    fun `the see again line never says the match chose it`() {
        for (l in lines(WhatHappensCase.SeeAgain, "Leonie")) assertFalse(l.contains("chose"))
    }
}
