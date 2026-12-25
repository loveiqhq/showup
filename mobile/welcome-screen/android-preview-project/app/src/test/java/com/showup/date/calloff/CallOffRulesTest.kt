/*
 * CallOffRulesTest.kt
 * ShowUp · what the card shows and where an end goes, with no UI (SHOWUP-215)
 */
package com.showup.date.calloff

import com.showup.date.ActiveDate
import com.showup.date.CallOff
import com.showup.date.CallOffStatus
import com.showup.date.CancelOrigin
import com.showup.date.DateSamples
import com.showup.date.EndedOutcome
import com.showup.date.OutcomeReason
import com.showup.date.cancel.EndedRoute
import com.showup.date.cancel.endedRoute
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.Instant

class CallOffRulesTest {
    private val meet = DateSamples.DATE.meetAt
    private val before = meet.minusSeconds(78 * 60)
    private val base: ActiveDate = DateSamples.DATE.copy(coordinateOpen = true)
    private fun open(byYou: Boolean) = CallOff(before, meet, requestedByYou = byYou)
    private fun kept(byYou: Boolean) = CallOff(before, meet, requestedByYou = byYou, status = CallOffStatus.Kept)

    @Test
    fun `the offer is the server's word, never from the meet time on`() {
        assertNull(CallOffRules.mode(base, before, false))
        assertEquals(CardMode.Offer, CallOffRules.mode(base.copy(canCallOff = true), before, false))
        assertNull(CallOffRules.mode(base.copy(canCallOff = true), meet, false))
        assertNull(CallOffRules.mode(base.copy(canCallOff = true), meet.plusSeconds(1), false))
    }

    @Test
    fun `the requester sees B while open, F once kept, I after moving on, and the offer never returns`() {
        assertEquals(CardMode.Waiting, CallOffRules.mode(base.copy(callOff = open(true), canCallOff = true), before, false))
        assertEquals(CardMode.Declined, CallOffRules.mode(base.copy(callOff = kept(true), canCallOff = true), before, false))
        assertEquals(CardMode.Kept, CallOffRules.mode(base.copy(callOff = kept(true), canCallOff = true), before, true))
        // The local flag alone never makes a card: nothing was kept.
        assertEquals(CardMode.Waiting, CallOffRules.mode(base.copy(callOff = open(true)), before, true))
    }

    @Test
    fun `the other person sees D while open and I once they kept`() {
        assertEquals(CardMode.Request, CallOffRules.mode(base.copy(callOff = open(false)), before, false))
        assertEquals(CardMode.Kept, CallOffRules.mode(base.copy(callOff = kept(false)), before, false))
    }

    @Test
    fun `only the received open request is the Date screen's hoisted card`() {
        assertTrue(open(false).awaitsYourAnswer)
        assertFalse(open(true).awaitsYourAnswer)
        assertFalse(kept(false).awaitsYourAnswer)
        assertNull(base.copy(callOff = open(true)).callOffRequest)
        assertEquals(open(false), base.copy(callOff = open(false)).callOffRequest)
    }

    @Test
    fun `an agreed call-off is J, an unanswered one L, and a cancel from G is Date 07's F`() {
        val agreed = EndedOutcome("d1", "Leonie", endedByYou = true, reason = OutcomeReason.CalledOff)
        assertEquals(EndedRoute.CalledOff, endedRoute(agreed))
        assertEquals(EndedRoute.CalledOff, endedRoute(agreed.copy(endedByYou = false)))
        val expired = EndedOutcome("d1", "Leonie", true, reason = OutcomeReason.Cancelled, cancelEntry = CancelOrigin.CallOffExpired)
        assertEquals(EndedRoute.CallOffExpired, endedRoute(expired))
        val fromCard = expired.copy(cancelEntry = CancelOrigin.CallOffCard)
        assertEquals(EndedRoute.CancelledByYou, endedRoute(fromCard))
        // The other person of an expired call-off gets Date 07's "had to cancel".
        assertEquals(EndedRoute.PartnerCancelled, endedRoute(expired.copy(endedByYou = false)))
    }

    @Test
    fun `J is the doesn't-count row, K is the confirmed row, both with Search open`() {
        assertEquals("This date doesn't count for either of you.", CallOffRules.rows(false)[0].runs.joinToString("") { it.text })
        assertEquals("Your I'm here stays — this date counts as confirmed for you.", CallOffRules.rows(true)[0].runs.joinToString("") { it.text })
        assertEquals("Search is open again.", CallOffRules.rows(true)[1].runs.joinToString("") { it.text })
        assertEquals(3, CallOffRules.expiredRows("Leonie").size)
    }

    @Test
    fun `the card follows the requester's message, yours for A, B and your own request, theirs for D`() {
        assertTrue(CallOffRules.requesterIsYou(CardMode.Offer, base))
        assertTrue(CallOffRules.requesterIsYou(CardMode.Waiting, base.copy(callOff = open(true))))
        assertFalse(CallOffRules.requesterIsYou(CardMode.Request, base.copy(callOff = open(false))))
        assertTrue(CallOffRules.requesterIsYou(CardMode.Declined, base.copy(callOff = kept(true))))
        assertFalse(CallOffRules.requesterIsYou(CardMode.Kept, base.copy(callOff = kept(false))))
    }

    @Test
    fun `an unknown wire value of the answer or the entry is no value, not a wrong one`() {
        assertNull(com.showup.date.MatchAnswer.fromWire("maybe"))
        assertNull(CancelOrigin.fromWire("elsewhere"))
        assertEquals(CancelOrigin.CallOffExpired, CancelOrigin.fromWire("calloff_expired"))
        assertEquals(OutcomeReason.CalledOff, OutcomeReason.fromWire("called_off"))
    }

    @Test
    fun `F reads as I once your own I'm here is stored, so Cancel my date is never offered into a 409`() {
        val here = base.copy(callOff = kept(true), imHere = base.imHere.copy(state = com.showup.imhere.ImHereState.You))
        assertEquals(CardMode.Kept, CallOffRules.mode(here, meet.minusSeconds(60), false))
        assertEquals(CardMode.Declined, CallOffRules.mode(base.copy(callOff = kept(true)), meet.minusSeconds(60), false))
        // The other person's kept request is I either way.
        assertEquals(CardMode.Kept, CallOffRules.mode(here.copy(callOff = kept(false)), meet.minusSeconds(60), false))
    }

    @Test
    fun `B and D show no card from the deadline on, F and I are unaffected`() {
        val d = base.copy(callOff = open(true))
        assertEquals(CardMode.Waiting, CallOffRules.mode(d, meet.minusSeconds(1), false))
        assertNull(CallOffRules.mode(d, meet, false))
        assertNull(CallOffRules.mode(base.copy(callOff = open(false)), meet.plusSeconds(60), false))
        assertEquals(CardMode.Declined, CallOffRules.mode(base.copy(callOff = kept(true)), meet.plusSeconds(60), false))
        assertEquals(CardMode.Kept, CallOffRules.mode(base.copy(callOff = kept(false)), meet.plusSeconds(60), false))
    }

    @Test
    fun `L's meet time is the outcome's own, a held date only when it carries none`() {
        val held = base.copy(meetAt = Instant.parse("2026-11-03T17:00:00Z"))
        val o = EndedOutcome("d1", "Leonie", true, reason = OutcomeReason.Cancelled, cancelEntry = CancelOrigin.CallOffExpired, meetAt = Instant.parse("2026-11-03T18:00:00Z"))
        assertEquals("2026-11-03T18:00:00Z", com.showup.chat.callOffExpiredRoute(o, null, held)!!.meetAt)
        assertEquals("2026-11-03T18:00:00Z", com.showup.chat.callOffExpiredRoute(o, null, null)!!.meetAt)
        assertEquals("2026-11-03T17:00:00Z", com.showup.chat.callOffExpiredRoute(o.copy(meetAt = null), null, held)!!.meetAt)
        // No meet time anywhere: no L (it would read "by , so"); the host shows Date 07's cancel.
        assertNull(com.showup.chat.callOffExpiredRoute(o.copy(meetAt = null), null, null))
    }

    @Test
    fun `a later read of the same ended date with another matchAgain routes once`() {
        val once = com.showup.date.end.LandedOnce()
        val first = EndedOutcome("d1", "Leonie", false, reason = OutcomeReason.CalledOff)
        assertTrue(once.first(first.dateId))
        assertFalse(once.first(first.copy(matchAgain = com.showup.date.MatchAnswer.Yes).dateId))
    }

    private fun own(body: String, failed: Boolean = false) =
        com.showup.chat.ChatMessage("m", com.showup.chat.ChatReason.CantMakeIt, body, true, Instant.EPOCH, null, failed = failed)

    @Test
    fun `the card's cancel sends the own text, or the chip's words when it is blank or under 20`() {
        val long = "I am so sorry, something came up."
        assertEquals(long, CallOffRules.cancelMessage(listOf(own(long))))
        assertEquals(com.showup.chat.ChatReason.CantMakeIt.label, CallOffRules.cancelMessage(listOf(own("   "))))
        assertEquals(com.showup.chat.ChatReason.CantMakeIt.label, CallOffRules.cancelMessage(listOf(own("Sorry, can't."))))
        assertEquals(com.showup.chat.ChatReason.CantMakeIt.label, CallOffRules.cancelMessage(listOf(own(long, failed = true))))
        assertEquals(300, CallOffRules.cancelMessage(listOf(own("x".repeat(400)))).length)
    }
}
