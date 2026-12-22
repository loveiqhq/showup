/*
 * ImHereRoutingTest.kt
 * ShowUp · the host's decisions around I'm here (SHOWUP-211): the date as the screen shows it, K or M, the chat chip,
 * the bar's window, and the other person's card N's visibility
 */
package com.showup.imhere

import com.showup.designsystem.ShowUpRecord

import com.showup.change.DateChange
import com.showup.chat.ChatReason
import com.showup.date.ActiveDate
import com.showup.date.DateMatch
import com.showup.date.DatePlace
import com.showup.date.arrivalCard
import com.showup.date.cancel.cancelLinkShown
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.setMain
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import java.time.Instant

@OptIn(ExperimentalCoroutinesApi::class)
class ImHereRoutingTest {
    private val dispatcher = StandardTestDispatcher()

    @Before
    fun setUp() = Dispatchers.setMain(dispatcher)

    @After
    fun tearDown() = Dispatchers.resetMain()

    private val meet = Instant.parse("2026-12-08T18:00:00Z") // 19:00 Berlin
    private val inside = meet.minusSeconds(5 * 60)

    private fun date(imHere: ImHere = hereAt(meet), allowed: Boolean = true) = ActiveDate(
        id = "d1", meetAt = meet, meetDay = "today", unlockAt = meet.minusSeconds(90 * 60), coordinateOpen = true,
        place = DatePlace("Cafe Krone", null), match = DateMatch("u2", "Leonie", 28, null, 1, null, ShowUpRecord(4, 5)),
        motivationYou = null, motivationThem = null, sharedVibes = emptyList(), sharedInterests = emptyList(),
        unread = null, chatTutorialSeen = true, endsEnabled = true, imHere = imHere,
        change = DateChange(meet.minusSeconds(1800), allowed, listOf(meet.plusSeconds(900)), null, null, emptyList()),
    )

    private fun ui(state: ImHereState = ImHereState.None, met: Boolean = false, partnerAt: Instant? = null) = ImHereUi(
        state = state, met = met, window = ImHereWindow.Open, opensAt = opensAt(meet), closesAt = closesAt(meet),
        partnerHere = partnerAt != null, partnerHereAt = partnerAt,
    )

    // ── the date as the screen shows it ─────────────────────────────────────────────────────────

    @Test
    fun `a stored tap is on screen at once - the footer swaps, the cancel link goes, the change tiles close`() {
        val read = date()
        assertTrue(cancelLinkShown(read))
        val shown = imHereView(read, ui(ImHereState.You))
        assertTrue(shown.youHere)
        assertFalse(cancelLinkShown(shown))
        assertFalse(shown.change!!.allowed)
    }

    @Test
    fun `a read that is behind never takes a fact back`() {
        val read = date(hereAt(meet, you = true, partnerAt = inside, met = true))
        val shown = imHereView(read, ui(ImHereState.None))
        assertEquals(ImHereState.Both, shown.imHere.state)
        assertTrue(shown.imHere.met)
        assertEquals(inside, shown.imHere.partnerHereAt)
    }

    @Test
    fun `nothing new leaves the read as it is`() {
        val read = date()
        assertSame(read, imHereView(read, ImHereUi()))
    }

    @Test
    fun `the other person's I'm here alone closes new suggestions, as the server's block does`() {
        val shown = imHereView(date(), ui(partnerAt = inside))
        assertFalse(shown.change!!.allowed)
        assertFalse("not your own", shown.youHere)
        assertTrue("the link stays for the other's", cancelLinkShown(shown))
    }

    // ── K or M ──────────────────────────────────────────────────────────────────────────────────

    @Test
    fun `K while your own I'm here waits for Leonie, M once she is confirmed, and none before yours`() {
        assertFalse(partnerButtonShown(date()))
        assertTrue(partnerButtonShown(date(hereAt(meet, you = true))))
        assertFalse("both by GPS", partnerButtonShown(date(hereAt(meet, you = true, partnerAt = inside))))
        assertFalse("met", partnerButtonShown(date(hereAt(meet, you = true, partnerAt = inside, met = true))))
    }

    @Test
    fun `K loses Leonie is here from the date's end on, the server refuses it then`() {
        val waiting = date(hereAt(meet, you = true))
        assertTrue(partnerButtonShown(waiting, meet.plusSeconds(2 * 3600 - 1)))
        assertFalse(partnerButtonShown(waiting, meet.plusSeconds(2 * 3600)))
        assertTrue("no clock given: unchanged", partnerButtonShown(waiting))
    }

    // ── the chat chip ───────────────────────────────────────────────────────────────────────────

    @Test
    fun `I arrived taps only while the tap can run, every other chip, and I arrived after, is a chip`() {
        assertTrue(chipTaps(ChatReason.Arrived, ui()))
        assertFalse(chipTaps(ChatReason.RunningLate, ui()))
        assertFalse("already here", chipTaps(ChatReason.Arrived, ui(ImHereState.You)))
        assertFalse("before the window", chipTaps(ChatReason.Arrived, ui().copy(window = ImHereWindow.Before)))
        assertFalse("after it", chipTaps(ChatReason.Arrived, ui().copy(window = ImHereWindow.Closed)))
    }

    // ── the bar's window ────────────────────────────────────────────────────────────────────────

    @Test
    fun `the bar follows the one state once bound, the payload's times on the screen's clock before`() {
        val d = date()
        assertEquals(ImHereWindow.Before, barWindow(ImHereUi(), d, meet.minusSeconds(11 * 60)))
        assertEquals(ImHereWindow.Open, barWindow(ImHereUi(), d, meet.minusSeconds(10 * 60)))
        assertEquals(ImHereWindow.Closed, barWindow(ImHereUi(), d, meet.plusSeconds(30 * 60 + 1)))
        assertEquals(ImHereWindow.Closed, barWindow(ui().copy(window = ImHereWindow.Closed), d, inside))
    }

    // ── N's visibility ──────────────────────────────────────────────────────────────────────────

    @Test
    fun `N shows from the other person's stored I'm here until this phone clears it, and a later one shows again`() {
        assertNull(arrivalCard(date(), null))
        val here = date(hereAt(meet, partnerAt = inside))
        assertEquals(inside, arrivalCard(here, null))
        assertNull("cleared", arrivalCard(here, inside))
        assertNull("cleared later than it", arrivalCard(here, inside.plusSeconds(1)))
        assertEquals("a newer one", inside, arrivalCard(here, inside.minusSeconds(1)))
    }
}
