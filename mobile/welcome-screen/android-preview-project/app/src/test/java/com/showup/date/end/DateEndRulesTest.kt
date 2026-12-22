/*
 * DateEndRulesTest.kt
 * ShowUp · Date 06's plain rules (SHOWUP-213, R1, R4, R11, R12) and its copy, which is the ticket's
 */
package com.showup.date.end

import com.showup.imhere.ImHereWindow
import com.showup.date.EndEntry
import com.showup.date.EndReason
import com.showup.imhere.ImHereEntry
import com.showup.imhere.closesAt
import com.showup.imhere.minutesVsStart
import com.showup.imhere.opensAt
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.Instant

class DateEndRulesTest {
    private val meet = Instant.parse("2026-11-21T18:00:00Z")

    @Test
    fun `A's lock flips at the agreed meet time, to the second`() {
        assertFalse(pastMeet(meet, meet.minusSeconds(1)))
        assertTrue(pastMeet(meet, meet))
        assertTrue(pastMeet(meet, meet.plusSeconds(1)))
    }

    @Test
    fun `the guide unlocks at meet + 10, to the second`() {
        val at = meet.plusSeconds(10 * 60)
        assertFalse(noShowOpen(meet, at.minusSeconds(1)))
        assertTrue(noShowOpen(meet, at))
        assertEquals(at, noShowAt(meet))
    }

    @Test
    fun `minutes vs start is negative before the meet time and positive after`() {
        assertEquals(-10, minutesVsStart(meet, meet.minusSeconds(600)))
        assertEquals(0, minutesVsStart(meet, meet))
        assertEquals(12, minutesVsStart(meet, meet.plusSeconds(12 * 60 + 5)))
    }

    @Test
    fun `a pick leads no-show to the guide, uncomfortable to L and Yes to C`() {
        assertEquals(EndStep.Guide, endStepFor(EndOption.NoShow))
        assertEquals(EndStep.Uncomfortable, endStepFor(EndOption.Uncomfortable))
        assertEquals(EndStep.Met, endStepFor(EndOption.Met))
    }

    @Test
    fun `Report offers two rows, and only uncomfortable once met`() {
        assertEquals(listOf(EndOption.NoShow, EndOption.Uncomfortable), reportOptions(false))
        assertEquals(listOf(EndOption.Uncomfortable), reportOptions(true))
    }

    @Test
    fun `Report hides My date isn't showing up after meet plus 30 without your own I'm here (Philipp, 21 Dec 2026)`() {
        val both = listOf(EndOption.NoShow, EndOption.Uncomfortable)
        val only = listOf(EndOption.Uncomfortable)
        // Before meet + 30, no I'm here: both rows, in either earlier window state.
        assertEquals(both, reportOptions(met = false, checkedIn = false, window = ImHereWindow.Before))
        assertEquals(both, reportOptions(met = false, checkedIn = false, window = ImHereWindow.Open))
        // After it, no I'm here: only uncomfortable.
        assertEquals(only, reportOptions(met = false, checkedIn = false, window = ImHereWindow.Closed))
        // After it, with your own I'm here: both again, unless met for a fact.
        assertEquals(both, reportOptions(met = false, checkedIn = true, window = ImHereWindow.Closed))
        assertEquals(only, reportOptions(met = true, checkedIn = true, window = ImHereWindow.Closed))
        assertEquals(only, reportOptions(met = true, checkedIn = false, window = ImHereWindow.Open))
    }

    @Test
    fun `each sheet shows only its own steps`() {
        assertTrue(EndStep.entries.filter { stepBelongs(EndRoute.Wrap, it) }.containsAll(listOf(EndStep.Menu, EndStep.Met, EndStep.Guide, EndStep.NoShow)))
        assertFalse(stepBelongs(EndRoute.Wrap, EndStep.Uncomfortable))
        assertFalse(stepBelongs(EndRoute.Wrap, EndStep.First))
        assertFalse(stepBelongs(EndRoute.Report, EndStep.Met))
        assertTrue(stepBelongs(EndRoute.Report, EndStep.First))
    }

    @Test
    fun `each ending step ends the date with its reason, the menus, the guide and K end nothing`() {
        assertEquals(EndReason.Met, endReasonFor(EndStep.Met))
        assertEquals(EndReason.PartnerNoShow, endReasonFor(EndStep.NoShow))
        assertEquals(EndReason.Uncomfortable, endReasonFor(EndStep.Uncomfortable))
        assertNull(endReasonFor(EndStep.Menu))
        assertNull(endReasonFor(EndStep.Guide))
        assertNull(endReasonFor(EndStep.First))
    }

    @Test
    fun `the guide's end button is disabled and names meet + 10 before it, live after it`() {
        val before = guideEnd(open = false, endFrom = "19:10")
        assertFalse(before.enabled)
        assertEquals("You can end the date from 19:10", before.label)
        assertTrue(before.clock)
        val after = guideEnd(open = true, endFrom = "19:10")
        assertTrue(after.enabled)
        assertEquals("It’s been 10+ minutes — end date", after.label)
        assertFalse(after.clock)
    }

    @Test
    fun `the scrim closes the sheet on a menu and on C, and steps back on the guide, G, K and L`() {
        assertTrue(scrimClosesSheet(EndStep.Menu))
        assertTrue(scrimClosesSheet(EndStep.Met))
        assertFalse(scrimClosesSheet(EndStep.Guide))
        assertFalse(scrimClosesSheet(EndStep.NoShow))
        assertFalse(scrimClosesSheet(EndStep.Uncomfortable))
        assertFalse(scrimClosesSheet(EndStep.First))
    }

    @Test
    fun `landing runs once per ended date`() {
        val once = LandedOnce()
        assertTrue(once.first("d1"))
        assertFalse(once.first("d1"))
        assertTrue(once.first("d2"))
    }

    @Test
    fun `Message is offered only while the chat is open`() {
        assertTrue(messageShown(chatOpen = true))
        assertFalse(messageShown(chatOpen = false))
    }

    // ── R1: flow 10 is not built ─────────────────────────────────────────────────────────────

    @Test
    fun `while REVIEWS_SHIPPED is false C and D read End date with no What happens next card, and L keeps only its home line`() {
        assertFalse(REVIEWS_SHIPPED)
        assertEquals("End date", metCta())
        assertEquals(emptyList<String>(), metSteps())
        assertEquals(listOf("Head out whenever you're ready — no need to say goodbye."), headOutSteps())
    }

    @Test
    fun `once flow 10 ships the CTA reads End date and review and every review line comes back`() {
        assertEquals("End date and review", metCta(reviews = true))
        assertEquals(listOf("Please review your date now.", "Search for new dates resumes after the review."), metSteps(reviews = true))
        assertEquals(
            listOf("Head out whenever you're ready — no need to say goodbye.", "Review your date next. What you tell us stays confidential."),
            headOutSteps(reviews = true),
        )
    }

    // ── R4: K ────────────────────────────────────────────────────────────────────────────────

    @Test
    fun `K's I'm here answers only inside the window, from meet - 10 to meet + 30`() {
        val opens = opensAt(meet)
        val closes = closesAt(meet)
        assertEquals(meet.minusSeconds(600), opens)
        assertFalse(firstCanTap(opens, closes, opens.minusSeconds(1)))
        assertTrue(firstCanTap(opens, closes, opens))
        assertTrue(firstCanTap(opens, closes, meet.plusSeconds(29 * 60)))
        assertFalse(firstCanTap(opens, closes, closes.plusSeconds(1)))
    }

    @Test
    fun `the I'm here entry K asks with is report, and the retired entries are gone`() {
        assertEquals("report", ImHereEntry.Report.wire)
        assertTrue(ImHereEntry.entries.none { it.wire == "wrapup" })
        assertEquals(listOf("end_date_bar", "report"), EndEntry.entries.map { it.wire })
        assertTrue(EndEntry.entries.none { it.wire == "checkin_bar_link" })
    }

    // ── copy: exactly the ticket's (verify-end.py reads the ticket itself) ───────────────────

    @Test
    fun `the ticket's strings`() {
        assertEquals("From 19:00", DateEndCopy.END_FROM.format("19:00"))
        assertEquals("Did you meet Leonie?", DateEndCopy.B_TITLE.format("Leonie"))
        assertEquals("Leonie isn't here, or you couldn't find each other.", DateEndCopy.B_NO_SUB.format("Leonie"))
        assertEquals("Leonie isn't here yet — here's what to do and how the wait works.", DateEndCopy.NO_SHOW_SUB.format("Leonie"))
        assertEquals(
            "Give it 10 minutes and message Leonie — a quick “on my way?” clears up most late arrivals.",
            DateEndCopy.GUIDE_A + DateEndCopy.GUIDE_BOLD_1 + DateEndCopy.GUIDE_B + DateEndCopy.GUIDE_BOLD_2.format("Leonie") + DateEndCopy.GUIDE_C,
        )
        assertEquals(
            "You gave Leonie time. This date counts as confirmed for you.",
            DateEndCopy.G_BODY_A.format("Leonie") + DateEndCopy.G_BODY_BOLD,
        )
        assertEquals(
            "You don't have to explain a thing — you're free to head out now.",
            DateEndCopy.L_BODY_A + DateEndCopy.L_BODY_BOLD,
        )
        assertEquals("Couldn't end the date. Check your connection and try again.", DateEndCopy.END_FAILED)
    }
}
