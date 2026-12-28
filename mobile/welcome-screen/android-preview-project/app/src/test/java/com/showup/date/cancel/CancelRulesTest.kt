/*
 * CancelRulesTest.kt
 * ShowUp · Date 07's plain rules: the message's 20 / 300 / 280 numbers, the trim and the surrogate-safe cut, the tile's
 * visibility matrix (Date 05's gate, the same function), `Message {name}` only with the chat open, the link's
 * visibility and where an ended cancel lands (SHOWUP-214)
 */
package com.showup.date.cancel

import com.showup.designsystem.ShowUpRecord

import com.showup.imhere.hereAt
import com.showup.change.DateChange
import com.showup.change.ChangeKind
import com.showup.change.changeKindAvailable
import com.showup.date.ActiveDate
import com.showup.date.CancelLinkGone
import com.showup.date.DateMatch
import com.showup.date.DateState
import com.showup.date.dateState
import com.showup.date.DatePlace
import com.showup.date.EndedOutcome
import com.showup.date.OutcomeReason
import com.showup.date.PartnerScreen
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.Instant
import java.time.ZoneId

class CancelRulesTest {
    private val berlin = ZoneId.of("Europe/Berlin")
    private val meet = Instant.parse("2026-11-21T18:00:00Z")
    private val cutoff = meet.minusSeconds(45 * 60)

    private fun change(allowed: Boolean = true, slots: List<Instant> = listOf(meet.plusSeconds(900))) =
        DateChange(cutoffAt = cutoff, allowed = allowed, slots = slots, timeWas = null, placeWas = null, pending = emptyList())

    private fun date(
        checkedIn: Boolean = false, endsEnabled: Boolean = true, chatOpen: Boolean = false, place: DatePlace? = DatePlace("Cafe Krone", null),
        change: DateChange? = change(), gone: CancelLinkGone? = null,
    ) = ActiveDate(
        id = "d1", meetAt = meet, meetDay = "today", unlockAt = meet.minusSeconds(90 * 60), coordinateOpen = chatOpen,
        place = place, match = DateMatch("u2", "Leonie", 28, null, 1, null, ShowUpRecord(4, 5)),
        motivationYou = null, motivationThem = null, sharedVibes = emptyList(), sharedInterests = emptyList(),
        unread = null, chatTutorialSeen = true, endsEnabled = endsEnabled, imHere = hereAt(meet, you = checkedIn),
        change = change, cancelLinkGone = gone,
    )

    // ── the message: 20 trimmed, 300 raw, 280 warns ─────────────────────────────────────────────

    @Test
    fun `Cancel my date needs 20 trimmed characters`() {
        assertFalse(canCancel("a".repeat(19)))
        assertTrue(canCancel("a".repeat(20)))
        assertTrue(canCancel("a".repeat(300)))
        assertFalse(canCancel(""))
    }

    @Test
    fun `19 characters plus spaces stays disabled, and spaces alone count for nothing`() {
        assertFalse(canCancel("   " + "a".repeat(19) + "   "))
        assertFalse(canCancel(" ".repeat(40)))
        assertFalse(canCancel("\n\n" + "a".repeat(19) + "\t"))
        assertTrue(canCancel("   " + "a".repeat(20) + "   "))
        assertEquals(20, trimmedLength("  " + "a".repeat(20) + "  "))
    }

    @Test
    fun `the counter warns from 280 on the raw length`() {
        assertFalse(counterWarns("a".repeat(279)))
        assertTrue(counterWarns("a".repeat(280)))
        assertTrue(counterWarns("a".repeat(300)))
        // Raw: 280 spaces warn although the trimmed text is empty.
        assertTrue(counterWarns(" ".repeat(280)))
    }

    @Test
    fun `input stops at 300 and a paste is cut there`() {
        assertEquals("a".repeat(300), clampNote("a".repeat(300)))
        assertEquals("a".repeat(300), clampNote("a".repeat(450)))
        assertEquals("short", clampNote("short"))
    }

    @Test
    fun `a cut never splits a surrogate pair`() {
        // 299 letters then an emoji (two UTF-16 units): the cut at 300 would leave its high half alone.
        val emoji = "\uD83D\uDE00"
        val pasted = "a".repeat(299) + emoji + "tail"
        val cut = clampNote(pasted)
        assertEquals("a".repeat(299), cut)
        assertFalse(Character.isHighSurrogate(cut.last()))
        // Exactly 300 with the pair whole is kept as it is.
        val whole = "a".repeat(298) + emoji
        assertEquals(300, whole.length)
        assertEquals(whole, clampNote(whole))
    }

    // ── the tile: Date 05's gate, the same function ─────────────────────────────────────────────

    @Test
    fun `the tile shows before meet minus 0 45 with a later slot and nobody here`() {
        assertTrue(changeTileShown(date(), cutoff.minusSeconds(1)))
    }

    @Test
    fun `the tile is gone from meet minus 0 45, to the second`() {
        assertFalse(changeTileShown(date(), cutoff))
        assertFalse(changeTileShown(date(), meet.plusSeconds(60)))
    }

    @Test
    fun `the tile is gone once either person has an I'm here, before the cutoff`() {
        // The server's `allowed` is false once either I'm here is stored.
        assertFalse(changeTileShown(date(change = change(allowed = false)), cutoff.minusSeconds(3600)))
    }

    @Test
    fun `the tile is gone with no later slot`() {
        assertFalse(changeTileShown(date(change = change(slots = emptyList())), cutoff.minusSeconds(60)))
    }

    @Test
    fun `no change block from the server is no tile`() {
        assertFalse(changeTileShown(date(change = null), cutoff.minusSeconds(3600)))
        assertFalse(changeTileShown(null, cutoff.minusSeconds(3600)))
    }

    @Test
    fun `the tile is Date 05's own check, not a copy`() {
        for (now in listOf(cutoff.minusSeconds(1), cutoff, meet)) for (c in listOf(change(), change(false), change(slots = emptyList()), null)) {
            assertEquals(changeKindAvailable(c, ChangeKind.Time, now), changeTileShown(date(change = c), now))
        }
    }

    // ── Message {name}: only while the chat is open ─────────────────────────────────────────────

    private val beforeUnlock = meet.minusSeconds(3 * 3600)
    private val pastUnlock = meet.minusSeconds(60 * 60)

    @Test
    fun `Message shows only while the chat is open`() {
        assertFalse(messageShown(date(chatOpen = false), beforeUnlock))
        assertTrue(messageShown(date(chatOpen = true), beforeUnlock))
        assertFalse(messageShown(null, beforeUnlock))
    }

    @Test
    fun `Message follows the device clock like the Date screen, not only the server's flag`() {
        // The server's last read said locked, but the clock is past meet - 1:30: the Date screen draws the chat open.
        val d = date(chatOpen = false)
        assertFalse(messageShown(d, d.unlockAt.minusSeconds(1)))
        assertTrue(messageShown(d, d.unlockAt))
        assertTrue(messageShown(d, pastUnlock))
        assertEquals(dateState(pastUnlock, d.unlockAt, d.unread, d.coordinateOpen) != DateState.Locked, messageShown(d, pastUnlock))
    }

    @Test
    fun `the cutoff alone does not open Message, the chat does`() {
        // meet - 0:45 is the tile's edge; Message is the chat's (from meet - 1:30), a different clock.
        val d = date(chatOpen = false)
        assertFalse(changeTileShown(d, cutoff))
        assertFalse(messageShown(d, d.unlockAt.minusSeconds(1)))
    }

    @Test
    fun `the solution box is drawn only with something under its heading`() {
        assertTrue(solutionBoxShown(tile = true, message = false))
        assertTrue(solutionBoxShown(tile = false, message = true))
        assertTrue(solutionBoxShown(tile = true, message = true))
        assertFalse(solutionBoxShown(tile = false, message = false))
    }

    // ── the link ────────────────────────────────────────────────────────────────────────────────

    @Test
    fun `the link shows until this person's own I'm here`() {
        assertTrue(cancelLinkShown(date()))
        assertFalse(cancelLinkShown(date(checkedIn = true)))
    }

    @Test
    fun `the other person's I'm here does not hide the link`() {
        val d = date().copy(imHere = hereAt(meet, partnerAt = meet.minusSeconds(300)))
        assertTrue(cancelLinkShown(d))
        assertTrue(cancelSheetOpens(d))
    }

    @Test
    fun `the link is off with the end routes`() {
        assertFalse(cancelLinkShown(date(endsEnabled = false)))
    }

    @Test
    fun `the sheet does not open once the link is gone for good`() {
        assertFalse(cancelSheetOpens(date(gone = CancelLinkGone.SuggestedTime)))
        assertFalse(cancelSheetOpens(date(gone = CancelLinkGone.CantMakeIt)))
        assertTrue(cancelSheetOpens(date(gone = null)))
    }

    // ── the pill ────────────────────────────────────────────────────────────────────────────────

    @Test
    fun `the pill reads Tonight for an evening date today, as the ticket's example does`() {
        assertEquals("Tonight · 19:00 · Cafe Krone", guardPill(date(), berlin))
        assertEquals("Tonight · 19:00", guardPill(date(place = null), berlin))
    }

    @Test
    fun `the pill reads Today before 17 00 and Tomorrow for a date tomorrow`() {
        val morning = date().copy(meetAt = meet.minusSeconds(9 * 3600)) // 10:00
        assertEquals("Today · 10:00 · Cafe Krone", guardPill(morning, berlin))
        val fiveSharp = date().copy(meetAt = meet.minusSeconds(2 * 3600)) // 17:00, the first "Tonight"
        assertEquals("Tonight · 17:00 · Cafe Krone", guardPill(fiveSharp, berlin))
        assertEquals("Tomorrow · 19:00 · Cafe Krone", guardPill(date().copy(meetDay = "tomorrow"), berlin))
    }

    // ── where an ended date lands ───────────────────────────────────────────────────────────────

    private fun o(reason: OutcomeReason, byYou: Boolean, screen: PartnerScreen? = null) =
        EndedOutcome("d1", "Leonie", endedByYou = byYou, reason = reason, partnerScreen = screen)

    @Test
    fun `a cancel is F for the canceller and G or H for the other person`() {
        assertEquals(EndedRoute.CancelledByYou, endedRoute(o(OutcomeReason.Cancelled, byYou = true)))
        assertEquals(EndedRoute.PartnerCancelled, endedRoute(o(OutcomeReason.Cancelled, byYou = false)))
    }

    @Test
    fun `Date 09's timeout keeps its own route, and a retired chat end lands`() {
        assertEquals(EndedRoute.Land, endedRoute(o(OutcomeReason.Chat, byYou = false)))
        assertEquals(EndedRoute.Land, endedRoute(o(OutcomeReason.Chat, byYou = true)))
        for (byYou in listOf(true, false)) for (reason in listOf(OutcomeReason.TimedOut, OutcomeReason.AccountGone)) {
            assertEquals(EndedRoute.PartnerEnded, endedRoute(o(reason, byYou = byYou).copy(endCase = com.showup.date.EndCase.You)))
        }
    }

    @Test
    fun `a Date 06 end still lands for the one who ended it and goes to Date 08 for the match`() {
        for (r in listOf(OutcomeReason.Met, OutcomeReason.PartnerNoShow, OutcomeReason.Uncomfortable)) {
            assertEquals(EndedRoute.Land, endedRoute(o(r, byYou = true)))
            assertEquals(EndedRoute.PartnerEnded, endedRoute(o(r, byYou = false, screen = PartnerScreen.EndedMet)))
        }
    }

    @Test
    fun `cancelledOnYou and cancelledByYou are exclusive and only for a cancel`() {
        assertTrue(cancelledOnYou(o(OutcomeReason.Cancelled, byYou = false)))
        assertFalse(cancelledOnYou(o(OutcomeReason.Cancelled, byYou = true)))
        assertTrue(cancelledByYou(o(OutcomeReason.Cancelled, byYou = true)))
        assertFalse(cancelledByYou(o(OutcomeReason.Chat, byYou = true)))
        assertFalse(cancelledOnYou(o(OutcomeReason.Met, byYou = false)))
    }
}
