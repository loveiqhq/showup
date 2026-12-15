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
import androidx.lifecycle.SavedStateHandle
import com.showup.date.end.DateEndViewModel
import com.showup.date.end.EndOption
import com.showup.date.end.EndRoute
import com.showup.date.end.EndStep
import com.showup.date.end.FakeEndStore
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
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

    // ── Date 06's problem route waiting on I'm here (routeReportGate) ───────────────────────────

    /** What the route did, in order. */
    private class Gate(var ask: ImHereEntry? = ImHereEntry.Report) {
        val calls = mutableListOf<String>()
        val consume: () -> Unit = { calls += "consume"; ask = null }
        val stored: () -> Unit = { calls += "stored" }
        val notStored: () -> Unit = { calls += "notStored" }
    }

    private fun TestScope.run(
        gate: Gate,
        ui: MutableStateFlow<ImHereUi>?,
        waiting: Boolean = true,
        tap: (ImHereEntry) -> Boolean = { entry ->
            gate.calls += "tap ${entry.wire}"
            ui?.let { it.value = it.value.copy(popup = ImHerePopup.Locating) }
            true
        },
    ) = launch { routeReportGate(waiting, gate.ask, gate.consume, ui, tap, gate.stored, gate.notStored) }

    @Test
    fun `the ask starts I'm here with entry report, and a stored one reopens the step once its sheets close`() = runTest(dispatcher) {
        val gate = Gate()
        val ui = MutableStateFlow(ui())
        run(gate, ui)
        runCurrent()
        assertEquals(listOf("consume", "tap report"), gate.calls)
        ui.value = ui.value.copy(state = ImHereState.You, popup = ImHerePopup.QrFirst)
        runCurrent()
        assertEquals("H is up - still waiting", listOf("consume", "tap report"), gate.calls)
        ui.value = ui.value.copy(popup = null)
        runCurrent()
        assertEquals(listOf("consume", "tap report", "stored"), gate.calls)
    }

    @Test
    fun `its sheets closed with nothing stored go back to the menu`() = runTest(dispatcher) {
        val gate = Gate()
        val ui = MutableStateFlow(ui())
        run(gate, ui)
        runCurrent()
        ui.value = ui.value.copy(popup = ImHerePopup.NoFix)
        runCurrent()
        ui.value = ui.value.copy(popup = null)
        runCurrent()
        assertEquals(listOf("consume", "tap report", "notStored"), gate.calls)
    }

    @Test
    fun `already here is stored at once with no tap, and a tap that cannot run is not stored at once`() = runTest(dispatcher) {
        val here = Gate()
        run(here, MutableStateFlow(ui(ImHereState.You)))
        runCurrent()
        assertEquals(listOf("consume", "stored"), here.calls)

        val outside = Gate()
        run(outside, MutableStateFlow(ui().copy(window = ImHereWindow.Closed)), tap = { outside.calls += "tap"; false })
        runCurrent()
        assertEquals(listOf("consume", "tap", "notStored"), outside.calls)
    }

    @Test
    fun `nothing waiting does nothing, and no model yet does nothing, the ask kept for when it exists`() = runTest(dispatcher) {
        val idle = Gate()
        run(idle, MutableStateFlow(ui()), waiting = false)
        val early = Gate()
        run(early, null)
        runCurrent()
        assertEquals(emptyList<String>(), idle.calls)
        assertEquals(emptyList<String>(), early.calls)
        assertEquals(ImHereEntry.Report, early.ask)
    }

    @Test
    fun `rebuilt mid-check it waits for the sheet, and with no sheet up it leaves a restore alone`() = runTest(dispatcher) {
        val rebuilt = Gate(ask = null)
        val ui = MutableStateFlow(ui().copy(popup = ImHerePopup.Locating))
        run(rebuilt, ui)
        runCurrent()
        assertEquals(emptyList<String>(), rebuilt.calls)
        ui.value = ui.value.copy(state = ImHereState.You, popup = null)
        runCurrent()
        assertEquals(listOf("stored"), rebuilt.calls)

        val restored = Gate(ask = null)
        run(restored, MutableStateFlow(ImHereUi()))
        runCurrent()
        assertEquals(emptyList<String>(), restored.calls)
    }

    @Test
    fun `after a process death the restored step survives the model arriving late, and the date read reopens it`() = runTest(dispatcher) {
        val saved = SavedStateHandle()
        val first = DateEndViewModel(FakeEndStore(), saved = saved)
        first.bind(date(), inside)
        first.openReport()
        first.pick(EndOption.Uncomfortable)
        assertEquals(EndStep.Uncomfortable, first.ui.value.gated)

        // The process dies on I'm here's check: the end model comes back with its waiting step, no ask and no date yet.
        val restored = DateEndViewModel(FakeEndStore(), saved = SavedStateHandle(saved.keys().associateWith { saved.get<Any>(it) }))
        assertEquals(EndStep.Uncomfortable, restored.ui.value.gated)
        fun host(model: MutableStateFlow<ImHereUi>?) = launch {
            routeReportGate(
                waiting = restored.ui.value.gated != null,
                ask = restored.ui.value.openGate,
                consumeAsk = restored::consumeGate,
                imHere = model,
                tap = { true },
                stored = restored::gateCommitted,
                notStored = restored::gateNotYet,
            )
        }
        // The first frame: no model yet.
        host(null)
        runCurrent()
        assertEquals("not cleared with no model", EndStep.Uncomfortable, restored.ui.value.gated)
        // The model exists before the read reaches it: a fresh state, no sheet.
        host(MutableStateFlow(ImHereUi()))
        runCurrent()
        assertEquals("not cleared by a fresh model either", EndStep.Uncomfortable, restored.ui.value.gated)
        // The read: the I'm here landed before the death, so the sheet reopens at the picked step.
        restored.bind(date(hereAt(meet, you = true)), inside)
        assertNull(restored.ui.value.gated)
        assertEquals(EndRoute.Report, restored.ui.value.route)
        assertEquals(EndStep.Uncomfortable, restored.ui.value.step)
        assertTrue(restored.ui.value.visible)
        // The effect runs again on the cleared step and changes nothing.
        host(MutableStateFlow(ui(ImHereState.You)))
        runCurrent()
        assertEquals(EndStep.Uncomfortable, restored.ui.value.step)
    }
}
