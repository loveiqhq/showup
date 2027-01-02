/*
 * ImHereViewModelTest.kt
 * ShowUp · `useImHere`: every transition of the ticket's Behaviour (SHOWUP-211)
 *
 * Fake store, fake reader, an in-memory Q slot, an injected clock and virtual time. A 19:00 date (18:00 UTC), the
 * window 18:50–19:30. Events are asserted whole; no test reads a coordinate or the code out of an event.
 */
package com.showup.imhere

import com.showup.designsystem.ShowUpRecord

import com.showup.analytics.RecordingAnalytics
import com.showup.api.CallFailure
import com.showup.date.ActiveDate
import com.showup.date.DateMatch
import com.showup.date.DatePlace
import com.showup.profile.Stamp
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.delay
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.advanceTimeBy
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.test.setMain
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import java.time.Instant

private val MEET: Instant = Instant.parse("2026-12-08T18:00:00Z")

/** The viewer's block as the server would answer it. */
fun imHereBlock(
    state: ImHereState = ImHereState.None,
    met: Boolean = false,
    partnerHere: Boolean = state == ImHereState.Both,
    meetAt: Instant = MEET,
    iceBreakerId: String? = null,
) = ImHere(
    state = state,
    met = met,
    window = ImHereWindow.Open,
    opensAt = opensAt(meetAt),
    closesAt = closesAt(meetAt),
    partnerHere = partnerHere,
    partnerHereAt = if (partnerHere) meetAt.minusSeconds(120) else null,
    iceBreakerId = iceBreakerId,
)

class FakeImHereStore : ImHereStore {
    data class Tap(val dateId: String, val fix: LocationFix, val entry: ImHereEntry, val clientTime: Instant, val clientId: String)

    val taps = mutableListOf<Tap>()
    val scans = mutableListOf<String>()
    var confirms = 0
    var codes = 0
    val tapAnswers = ArrayDeque<ImHereResult>()
    val scanAnswers = ArrayDeque<ImHereResult>()
    val confirmAnswers = ArrayDeque<ImHereResult>()
    val codeAnswers = ArrayDeque<CodeResult>()

    /** When set, a scan or confirm waits for it: the request is "on its way". */
    var hold: CompletableDeferred<Unit>? = null

    override suspend fun tap(dateId: String, fix: LocationFix, entry: ImHereEntry, clientTime: Instant, clientId: String): ImHereResult {
        taps += Tap(dateId, fix, entry, clientTime, clientId)
        return tapAnswers.removeFirstOrNull() ?: ImHereResult.Stored(imHereBlock(ImHereState.You))
    }

    override suspend fun code(dateId: String): CodeResult {
        codes++
        return codeAnswers.removeFirstOrNull() ?: CodeResult.Issued(TOKEN, MEET.plusSeconds(7200))
    }

    override suspend fun scan(dateId: String, code: String): ImHereResult {
        scans += code
        hold?.await()
        return scanAnswers.removeFirstOrNull() ?: ImHereResult.Stored(imHereBlock(ImHereState.Both, met = true))
    }

    override suspend fun confirmPartner(dateId: String): ImHereResult {
        confirms++
        hold?.await()
        return confirmAnswers.removeFirstOrNull() ?: ImHereResult.Stored(imHereBlock(ImHereState.Both, met = true))
    }

    companion object {
        const val TOKEN = "AQ8xYz-0123456789_abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXY"
    }
}

@OptIn(ExperimentalCoroutinesApi::class)
class ImHereViewModelTest {
    private val dispatcher = StandardTestDispatcher()
    private var now = MEET.minusSeconds(5 * 60) // 18:55 Berlin, inside the window
    private val analytics = RecordingAnalytics()
    private val store = FakeImHereStore()
    private val ledger = InMemoryBothHereLedger()
    private val fix = LocationFix(52.5186, 13.3761, 8.0)
    private var reads = 0
    private var readAnswer: suspend () -> LocationFix? = { fix }
    private var approximate = false
    private var ids = 0
    private var rereads = 0

    private fun date(id: String = "d1", imHere: ImHere = imHereBlock(), meetAt: Instant = MEET) = ActiveDate(
        id = id, meetAt = meetAt, meetDay = "today", unlockAt = meetAt.minusSeconds(90 * 60), coordinateOpen = true,
        place = DatePlace("Cafe Krone", null),
        match = DateMatch("u2", "Leonie", 28, null, 1, null, ShowUpRecord(4, 5)),
        motivationYou = null, motivationThem = null, sharedVibes = emptyList(), sharedInterests = emptyList(),
        unread = null, chatTutorialSeen = true,
        imHere = imHere,
    )

    private fun vm() = ImHereViewModel(
        store = store,
        reader = { reads++; readAnswer() },
        precise = { approximate },
        ledger = ledger,
        analytics = analytics,
        clock = { now },
        newId = { "id-${++ids}" },
        reread = { rereads++ },
    )

    private fun TestScope.ready(imHere: ImHere = imHereBlock()): ImHereViewModel {
        val vm = vm()
        vm.bind(date(imHere = imHere))
        runCurrent()
        return vm
    }

    private val ImHereViewModel.popup get() = ui.value.popup
    private val ImHereViewModel.state get() = ui.value.state

    private fun stamped(vararg pairs: Pair<String, Any>) = mapOf(*pairs) + Stamp.of(0)

    private fun submitted(entry: ImHereEntry = ImHereEntry.DateScreen, minutes: Int = -5) =
        RecordingAnalytics.Entry(
            ImHereAnalytics.ARRIVAL_CONFIRM_SUBMITTED,
            stamped("date_id" to "d1", "entry" to entry.wire, "minutes_vs_start" to minutes),
        )

    private fun failed(reason: ImHereFailReason, minutes: Int = -5) =
        RecordingAnalytics.Entry(
            ImHereAnalytics.ARRIVAL_CHECK_FAILED,
            stamped("date_id" to "d1", "reason" to reason.wire, "minutes_vs_start" to minutes),
        )

    private fun codeShown(reason: ImHereCodeReason, minutes: Int = -5) =
        RecordingAnalytics.Entry(
            ImHereAnalytics.ARRIVAL_CODE_SHOWN,
            stamped("date_id" to "d1", "reason" to reason.wire, "minutes_vs_start" to minutes),
        )

    @Before
    fun setUp() = Dispatchers.setMain(dispatcher)

    @After
    fun tearDown() = Dispatchers.resetMain()

    // ── A · B · C: the bar on the phone's clock ──────────────────────────────────────────────

    @Test
    fun `the bar follows the phone's clock, both edges inclusive, with no event`() = runTest(dispatcher) {
        now = Instant.parse("2026-12-08T17:49:59Z")
        val vm = ready()
        assertEquals(ImHereWindow.Before, vm.ui.value.window)
        assertFalse(vm.ui.value.canTap)
        assertEquals(ImHereFooter.Bar, vm.ui.value.footer)
        now = Instant.parse("2026-12-08T17:50:00Z"); vm.tick()
        assertEquals(ImHereWindow.Open, vm.ui.value.window)
        assertTrue(vm.ui.value.canTap)
        now = Instant.parse("2026-12-08T18:30:00Z"); vm.tick()
        assertEquals(ImHereWindow.Open, vm.ui.value.window)
        now = Instant.parse("2026-12-08T18:30:01Z"); vm.tick()
        assertEquals(ImHereWindow.Closed, vm.ui.value.window)
        assertFalse(vm.ui.value.canTap)
        assertEquals(emptyList<String>(), analytics.names())
    }

    @Test
    fun `a tap outside the window does nothing at all`() = runTest(dispatcher) {
        now = MEET.minusSeconds(11 * 60)
        val vm = ready()
        assertFalse(vm.tap(ImHereEntry.DateScreen))
        now = MEET.plusSeconds(31 * 60); vm.tick()
        assertFalse(vm.tap(ImHereEntry.DateScreen))
        runCurrent()
        assertNull(vm.popup)
        assertEquals(0, reads)
        assertEquals(emptyList<FakeImHereStore.Tap>(), store.taps)
        assertEquals(emptyList<String>(), analytics.names())
    }

    @Test
    fun `a time change moves the window`() = runTest(dispatcher) {
        val vm = ready()
        assertEquals(ImHereWindow.Open, vm.ui.value.window)
        val later = MEET.plusSeconds(3600)
        vm.bind(date(imHere = imHereBlock(meetAt = later), meetAt = later))
        assertEquals(ImHereWindow.Before, vm.ui.value.window)
        assertFalse(vm.tap(ImHereEntry.DateScreen))
    }

    @Test
    fun `a tap once your own I'm here is stored does nothing`() = runTest(dispatcher) {
        val vm = ready(imHereBlock(ImHereState.You))
        assertFalse(vm.tap(ImHereEntry.ChatChip))
        assertEquals(ImHereFooter.StatusWaiting, vm.ui.value.footer)
        assertEquals(emptyList<String>(), analytics.names())
    }

    // ── tap → D → H / Q / E / F / G ──────────────────────────────────────────────────────────

    @Test
    fun `tap is D at once with its event, then the fix is sent and the first to tap sees H with the code`() = runTest(dispatcher) {
        val vm = ready()
        assertTrue(vm.tap(ImHereEntry.CoordinateCard))
        assertEquals(ImHerePopup.Locating, vm.popup)
        assertEquals(listOf(submitted(ImHereEntry.CoordinateCard)), analytics.all())
        runCurrent()
        assertEquals(listOf(FakeImHereStore.Tap("d1", fix, ImHereEntry.CoordinateCard, now, "id-1")), store.taps)
        assertEquals(ImHereState.You, vm.state)
        assertEquals(ImHerePopup.QrFirst, vm.popup)
        assertEquals(QrCode.Ready(FakeImHereStore.TOKEN), vm.ui.value.code)
        assertEquals(ImHereFooter.StatusWaiting, vm.ui.value.footer)
        assertEquals(listOf(submitted(ImHereEntry.CoordinateCard), codeShown(ImHereCodeReason.First)), analytics.all())
    }

    @Test
    fun `the second GPS tap is both, Q once, and met stays false`() = runTest(dispatcher) {
        store.tapAnswers += ImHereResult.Stored(imHereBlock(ImHereState.Both, iceBreakerId = "ib_007"))
        val vm = ready(imHereBlock(partnerHere = true))
        vm.tap(ImHereEntry.DateScreen); runCurrent()
        assertEquals(ImHereState.Both, vm.state)
        assertFalse(vm.ui.value.met)
        assertEquals(ImHerePopup.BothHere, vm.popup)
        assertEquals("ib_007", vm.ui.value.iceBreakerId)
        assertTrue(ledger.seen("d1"))
        assertEquals(ImHereFooter.StatusBoth, vm.ui.value.footer)
        assertEquals(listOf(submitted()), analytics.all())
    }

    @Test
    fun `no fix is E, the server is never called, and the state is as it was`() = runTest(dispatcher) {
        readAnswer = { null }
        val vm = ready()
        vm.tap(ImHereEntry.DateScreen); runCurrent()
        assertEquals(ImHerePopup.NoFix, vm.popup)
        assertEquals(ImHereState.None, vm.state)
        assertEquals(emptyList<FakeImHereStore.Tap>(), store.taps)
        assertEquals(listOf(submitted(), failed(ImHereFailReason.NoFix)), analytics.all())
    }

    // ── Addendum 1 (SHOWUP-216): Precise location off, and the 100 m accuracy rule ───────────────

    @Test
    fun `Precise off is the approximate sheet before any fix is read or the server is called, on every entry`() = runTest(dispatcher) {
        approximate = true
        for (entry in ImHereEntry.entries) {
            reads = 0
            analytics.clear()
            val vm = ready()
            assertTrue(vm.tap(entry)); runCurrent()
            assertEquals("$entry", ImHerePopup.Approx, vm.popup)
            assertEquals("$entry: no fix read", 0, reads)
            assertEquals("$entry: no server call", emptyList<FakeImHereStore.Tap>(), store.taps)
            assertEquals(ImHereState.None, vm.state)
            assertEquals(listOf(submitted(entry), failed(ImHereFailReason.Approximate)), analytics.all())
        }
    }

    @Test
    fun `Precise on goes on to the fix, and turning it on after the sheet lets the next tap through with no auto-retry`() = runTest(dispatcher) {
        approximate = true
        val vm = ready()
        vm.tap(ImHereEntry.DateScreen); runCurrent()
        assertEquals(ImHerePopup.Approx, vm.popup)
        // Open settings: the sheet closes; nothing is read or sent until the person taps again.
        var opened = 0
        vm.actions(openSettings = { opened++ }).onOpenSettings()
        runCurrent()
        assertEquals(1, opened)
        assertEquals(null, vm.popup)
        assertEquals(0, reads)
        approximate = false
        vm.tap(ImHereEntry.DateScreen); runCurrent()
        assertEquals(ImHerePopup.QrFirst, vm.popup)
        assertEquals(1, store.taps.size)
    }

    @Test
    fun `back in front with Precise now on closes a stale approximate sheet, with no retry, no event and nothing stored`() = runTest(dispatcher) {
        approximate = true
        val vm = ready()
        vm.tap(ImHereEntry.DateScreen); runCurrent()
        assertEquals(ImHerePopup.Approx, vm.popup)
        // Home gesture, Settings, back with Precise still off: the sheet still holds.
        vm.foregrounded(); runCurrent()
        assertEquals(ImHerePopup.Approx, vm.popup)
        // Precise switched on this time: the sheet goes, and the person taps again.
        analytics.clear()
        approximate = false
        vm.foregrounded(); runCurrent()
        assertEquals(null, vm.popup)
        assertEquals(0, reads)
        assertEquals(emptyList<FakeImHereStore.Tap>(), store.taps)
        assertEquals(emptyList<String>(), analytics.names())
        assertEquals(ImHereState.None, vm.state)
    }

    @Test
    fun `coming back in front leaves every other sheet as it was`() = runTest(dispatcher) {
        val vm = ready()
        readAnswer = { null }
        vm.tap(ImHereEntry.DateScreen); runCurrent()
        assertEquals(ImHerePopup.NoFix, vm.popup)
        vm.foregrounded(); runCurrent()
        assertEquals(ImHerePopup.NoFix, vm.popup)
        vm.close()
        vm.openScanner()
        vm.foregrounded(); runCurrent()
        assertEquals(ImHerePopup.Scanner, vm.popup)
        vm.close()
        vm.foregrounded(); runCurrent()
        assertEquals(null, vm.popup)
    }

    @Test
    fun `the approximate sheet's second button is Show your code, or the scanner once the other person is here, and Try again does nothing`() = runTest(dispatcher) {
        approximate = true
        val vm = ready()
        vm.tap(ImHereEntry.DateScreen); runCurrent()
        vm.retry(); runCurrent()
        assertEquals(ImHerePopup.Approx, vm.popup)
        assertEquals(0, reads)
        vm.alternative(); runCurrent()
        assertEquals(ImHerePopup.QrFallback, vm.popup)

        val there = ready(imHereBlock(partnerHere = true))
        there.tap(ImHereEntry.CoordinateCard); runCurrent()
        assertEquals(ImHerePopup.Approx, there.popup)
        there.alternative(); runCurrent()
        assertEquals(ImHerePopup.Scanner, there.popup)
    }

    @Test
    fun `Show my code opens the code only after the window and without an own I'm here, and a read of both becomes Q`() = runTest(dispatcher) {
        val vm = ready()
        assertFalse("inside the window", vm.showMyCode())
        now = MEET.plusSeconds(34 * 60)
        vm.tick()
        assertTrue(vm.showMyCode()); runCurrent()
        assertEquals(ImHerePopup.QrClosed, vm.popup)
        assertEquals(QrCode.Ready(FakeImHereStore.TOKEN), vm.ui.value.code)
        assertEquals(0, store.taps.size)
        assertFalse("the other person is not confirmed from here", vm.openPartnerGuard())
        vm.bind(date(imHere = imHereBlock(ImHereState.Both, met = true))); runCurrent()
        assertEquals(ImHerePopup.BothHere, vm.popup)

        val here = ready(imHereBlock(ImHereState.You))
        assertFalse("your own I'm here is stored", here.showMyCode())
    }

    @Test
    fun `an accuracy worse than 100 m is E with no_fix and no server call, exactly 100 and no accuracy go through`() = runTest(dispatcher) {
        for ((accuracy, sent) in listOf(99.9 to true, 100.0 to true, null to true, 100.1 to false, 250.0 to false)) {
            store.taps.clear()
            analytics.clear()
            readAnswer = { LocationFix(52.5186, 13.3761, accuracy) }
            val vm = ready()
            vm.tap(ImHereEntry.DateScreen); runCurrent()
            assertEquals("accuracy $accuracy sent", sent, store.taps.isNotEmpty())
            if (!sent) {
                assertEquals("accuracy $accuracy", ImHerePopup.NoFix, vm.popup)
                assertEquals(listOf(submitted(), failed(ImHereFailReason.NoFix)), analytics.all())
            }
        }
    }

    @Test
    fun `the server's 409 inaccurate is the same E with no_fix, nothing stored`() = runTest(dispatcher) {
        store.tapAnswers += ImHereResult.Refused(ImHereRefusal.Inaccurate)
        val vm = ready()
        vm.tap(ImHereEntry.DateScreen); runCurrent()
        assertEquals(ImHerePopup.NoFix, vm.popup)
        assertEquals(ImHereState.None, vm.state)
        assertEquals(listOf(submitted(), failed(ImHereFailReason.NoFix)), analytics.all())
        assertEquals(ImHereRefusal.Inaccurate, ImHereRefusal.fromWire("inaccurate"))
    }

    @Test
    fun `a fix that takes longer than 10 s is E, and a late one is dropped`() = runTest(dispatcher) {
        readAnswer = { delay(LOCATION_FIX_TIMEOUT_MS + 1); fix }
        val vm = ready()
        vm.tap(ImHereEntry.DateScreen); runCurrent()
        advanceTimeBy(LOCATION_FIX_TIMEOUT_MS - 1); runCurrent()
        assertEquals(ImHerePopup.Locating, vm.popup)
        advanceTimeBy(2); runCurrent()
        assertEquals(ImHerePopup.NoFix, vm.popup)
        advanceTimeBy(60_000); runCurrent()
        assertEquals(emptyList<FakeImHereStore.Tap>(), store.taps)
    }

    @Test
    fun `a check that fails after the other person confirmed you shows Q, never an error over it`() = runTest(dispatcher) {
        readAnswer = { delay(LOCATION_FIX_TIMEOUT_MS + 1); fix }
        val vm = ready()
        vm.tap(ImHereEntry.DateScreen); runCurrent()
        vm.bind(date(imHere = imHereBlock(ImHereState.Both, met = true)))
        assertEquals(ImHerePopup.Locating, vm.popup)
        advanceTimeBy(LOCATION_FIX_TIMEOUT_MS + 1); runCurrent()
        assertEquals(ImHerePopup.BothHere, vm.popup)
        assertEquals(listOf(submitted()), analytics.all())
    }

    @Test
    fun `a tap that was stored but whose answer was lost shows H when a read already brought it`() = runTest(dispatcher) {
        readAnswer = { delay(LOCATION_FIX_TIMEOUT_MS + 1); fix }
        val vm = ready()
        vm.tap(ImHereEntry.DateScreen); runCurrent()
        vm.bind(date(imHere = imHereBlock(ImHereState.You)))
        advanceTimeBy(LOCATION_FIX_TIMEOUT_MS + 1); runCurrent()
        assertEquals(ImHerePopup.QrFirst, vm.popup)
        assertEquals(listOf(submitted(), codeShown(ImHereCodeReason.First)), analytics.all())
    }

    @Test
    fun `more than 50 m is G and nothing is stored`() = runTest(dispatcher) {
        store.tapAnswers += ImHereResult.Refused(ImHereRefusal.TooFar)
        val vm = ready()
        vm.tap(ImHereEntry.DateScreen); runCurrent()
        assertEquals(ImHerePopup.TooFar, vm.popup)
        assertEquals(ImHereState.None, vm.state)
        assertEquals(listOf(submitted(), failed(ImHereFailReason.TooFar)), analytics.all())
    }

    @Test
    fun `no answer, or a failing one, is F`() = runTest(dispatcher) {
        store.tapAnswers += ImHereResult.Failed(CallFailure.Network)
        store.tapAnswers += ImHereResult.Failed(CallFailure.Server)
        val vm = ready()
        vm.tap(ImHereEntry.DateScreen); runCurrent()
        assertEquals(ImHerePopup.NotSaved, vm.popup)
        vm.retry(); runCurrent()
        assertEquals(ImHerePopup.NotSaved, vm.popup)
        assertEquals(ImHereState.None, vm.state)
        assertEquals(
            listOf(submitted(), failed(ImHereFailReason.NotSaved), submitted(), failed(ImHereFailReason.NotSaved)),
            analytics.all(),
        )
    }

    @Test
    fun `the server's clock refusing the tap shows no error sheet and reads the date again`() = runTest(dispatcher) {
        store.tapAnswers += ImHereResult.Refused(ImHereRefusal.OutsideWindow)
        val vm = ready()
        vm.tap(ImHereEntry.DateScreen); runCurrent()
        assertNull(vm.popup)
        assertEquals(1, rereads)
        assertEquals(listOf(submitted()), analytics.all())
    }

    @Test
    fun `a date that ended under the sheet closes it and reads the date again`() = runTest(dispatcher) {
        store.tapAnswers += ImHereResult.Refused(ImHereRefusal.NotActive)
        val vm = ready()
        vm.tap(ImHereEntry.DateScreen); runCurrent()
        assertNull(vm.popup)
        assertEquals(1, rereads)
    }

    @Test
    fun `Cancel on D drops the read, and nothing is sent`() = runTest(dispatcher) {
        readAnswer = { delay(3_000); fix }
        val vm = ready()
        vm.tap(ImHereEntry.DateScreen); runCurrent()
        vm.close()
        assertNull(vm.popup)
        advanceTimeBy(20_000); runCurrent()
        assertNull(vm.popup)
        assertEquals(emptyList<FakeImHereStore.Tap>(), store.taps)
        assertEquals(listOf(submitted()), analytics.all())
    }

    // ── Try again ────────────────────────────────────────────────────────────────────────────

    @Test
    fun `Try again on G is a new check under a new tap id, from the same entry`() = runTest(dispatcher) {
        store.tapAnswers += ImHereResult.Refused(ImHereRefusal.TooFar)
        val vm = ready()
        vm.tap(ImHereEntry.Report); runCurrent()
        assertEquals(ImHerePopup.TooFar, vm.popup)
        vm.retry(); runCurrent()
        assertEquals(listOf("id-1", "id-2"), store.taps.map { it.clientId })
        assertEquals(listOf(ImHereEntry.Report, ImHereEntry.Report), store.taps.map { it.entry })
        assertEquals(ImHerePopup.QrFirst, vm.popup)
        assertEquals(2, reads)
        assertEquals(
            listOf(submitted(ImHereEntry.Report), failed(ImHereFailReason.TooFar), submitted(ImHereEntry.Report), codeShown(ImHereCodeReason.First)),
            analytics.all(),
        )
    }

    @Test
    fun `Try again on E reads the place again under a new tap id`() = runTest(dispatcher) {
        readAnswer = { null }
        val vm = ready()
        vm.tap(ImHereEntry.DateScreen); runCurrent()
        assertEquals(ImHerePopup.NoFix, vm.popup)
        readAnswer = { fix }
        vm.retry(); runCurrent()
        assertEquals(listOf("id-2"), store.taps.map { it.clientId })
        assertEquals(ImHerePopup.QrFirst, vm.popup)
    }

    @Test
    fun `the second GPS tap with Q already seen on this device closes D`() = runTest(dispatcher) {
        ledger.markSeen("d1")
        store.tapAnswers += ImHereResult.Stored(imHereBlock(ImHereState.Both))
        val vm = ready(imHereBlock(partnerHere = true))
        vm.tap(ImHereEntry.DateScreen); runCurrent()
        assertEquals(ImHereState.Both, vm.state)
        assertNull(vm.popup)
    }

    @Test
    fun `Try again on F reads the place again and RESENDS the same tap`() = runTest(dispatcher) {
        store.tapAnswers += ImHereResult.Failed(CallFailure.Network)
        val vm = ready()
        vm.tap(ImHereEntry.DateScreen); runCurrent()
        vm.retry(); runCurrent()
        assertEquals(listOf("id-1", "id-1"), store.taps.map { it.clientId })
        assertEquals(2, reads)
        assertEquals(ImHereState.You, vm.state)
        assertEquals(ImHerePopup.QrFirst, vm.popup)
    }

    @Test
    fun `Try again after the window closed closes the sheet and sends nothing`() = runTest(dispatcher) {
        store.tapAnswers += ImHereResult.Refused(ImHereRefusal.TooFar)
        now = MEET.plusSeconds(29 * 60)
        val vm = ready()
        vm.tap(ImHereEntry.DateScreen); runCurrent()
        analytics.clear()
        now = MEET.plusSeconds(31 * 60)
        vm.retry(); runCurrent()
        assertNull(vm.popup)
        assertEquals(ImHereWindow.Closed, vm.ui.value.window)
        assertEquals(1, store.taps.size)
        assertEquals(emptyList<String>(), analytics.names())
    }

    // ── the tap's time (window edges, 8 Dec 2026) ────────────────────────────────────────────

    @Test
    fun `a slow fix across the window's close still sends the instant of the tap`() = runTest(dispatcher) {
        val tappedAt = MEET.plusSeconds(30 * 60 - 5) // 19:29:55 Berlin
        now = tappedAt
        readAnswer = { delay(6_000); now = now.plusSeconds(6); fix } // the fix lands at 19:30:01
        val vm = ready()
        assertTrue(vm.tap(ImHereEntry.DateScreen))
        runCurrent()
        advanceTimeBy(6_001); runCurrent()
        assertEquals(MEET.plusSeconds(30 * 60 + 1), now)
        assertEquals(listOf(FakeImHereStore.Tap("d1", fix, ImHereEntry.DateScreen, tappedAt, "id-1")), store.taps)
        assertEquals(ImHerePopup.QrFirst, vm.popup)
    }

    @Test
    fun `Try again on F resends the tap's own time and id, after the window closed too`() = runTest(dispatcher) {
        val tappedAt = MEET.plusSeconds(30 * 60 - 10) // 19:29:50 Berlin
        now = tappedAt
        store.tapAnswers += ImHereResult.Failed(CallFailure.Network)
        val vm = ready()
        vm.tap(ImHereEntry.ChatChip); runCurrent()
        assertEquals(ImHerePopup.NotSaved, vm.popup)
        now = MEET.plusSeconds(30 * 60 + 5) // 19:30:05: closed on the phone, 15 s from the tap
        vm.tick()
        assertEquals(ImHereWindow.Closed, vm.ui.value.window)
        vm.retry(); runCurrent()
        assertEquals(
            listOf(Triple("id-1", tappedAt, ImHereEntry.ChatChip), Triple("id-1", tappedAt, ImHereEntry.ChatChip)),
            store.taps.map { Triple(it.clientId, it.clientTime, it.entry) },
        )
        assertEquals(ImHereState.You, vm.state)
        assertEquals(ImHerePopup.QrFirst, vm.popup)
    }

    @Test
    fun `Try again on E or G is a new tap at a new time`() = runTest(dispatcher) {
        val tappedAt = now
        readAnswer = { null }
        store.tapAnswers += ImHereResult.Refused(ImHereRefusal.TooFar)
        val vm = ready()
        vm.tap(ImHereEntry.DateScreen); runCurrent()
        assertEquals(ImHerePopup.NoFix, vm.popup)
        readAnswer = { fix }
        now = tappedAt.plusSeconds(20)
        vm.retry(); runCurrent()
        assertEquals(ImHerePopup.TooFar, vm.popup)
        now = tappedAt.plusSeconds(40)
        vm.retry(); runCurrent()
        assertEquals(ImHerePopup.QrFirst, vm.popup)
        assertEquals(
            listOf("id-2" to tappedAt.plusSeconds(20), "id-3" to tappedAt.plusSeconds(40)),
            store.taps.map { it.clientId to it.clientTime },
        )
    }

    @Test
    fun `the phone checks the window at the tap, not at F's resend - the server decides that`() = runTest(dispatcher) {
        now = MEET.plusSeconds(30 * 60 - 10)
        store.tapAnswers += ImHereResult.Failed(CallFailure.Network)
        store.tapAnswers += ImHereResult.Refused(ImHereRefusal.OutsideWindow)
        val vm = ready()
        vm.tap(ImHereEntry.DateScreen); runCurrent()
        analytics.clear()
        now = MEET.plusSeconds(32 * 60) // past the close, and more than 60 s from the tap
        vm.retry()
        assertEquals(ImHerePopup.Locating, vm.popup)
        runCurrent()
        // The resend left the phone and the server's clock refused it: D closes quietly, the date is read again.
        assertEquals(2, store.taps.size)
        assertNull(vm.popup)
        assertEquals(1, rereads)
        assertEquals(listOf(submitted(minutes = 32)), analytics.all())
    }

    @Test
    fun `Not now closes E, F or G and stores nothing`() = runTest(dispatcher) {
        readAnswer = { null }
        val vm = ready()
        vm.tap(ImHereEntry.DateScreen); runCurrent()
        vm.close()
        assertNull(vm.popup)
        assertEquals(ImHereState.None, vm.state)
        assertEquals(ImHereFooter.Bar, vm.ui.value.footer)
    }

    // ── Show your code instead (E, G → I) ────────────────────────────────────────────────────

    @Test
    fun `Show your code instead is I, without confirming you`() = runTest(dispatcher) {
        readAnswer = { null }
        val vm = ready()
        vm.tap(ImHereEntry.DateScreen); runCurrent()
        analytics.clear()
        vm.alternative(); runCurrent()
        assertEquals(ImHerePopup.QrFallback, vm.popup)
        assertEquals(ImHereState.None, vm.state)
        assertEquals(QrCode.Ready(FakeImHereStore.TOKEN), vm.ui.value.code)
        assertEquals(listOf(codeShown(ImHereCodeReason.Fallback)), analytics.all())
        // The other person scans it: the refresh says both, met -- Q.
        vm.bind(date(imHere = imHereBlock(ImHereState.Both, met = true)))
        assertEquals(ImHerePopup.BothHere, vm.popup)
        assertTrue(vm.ui.value.met)
    }

    @Test
    fun `once the other person is here, E and G offer the scan instead`() = runTest(dispatcher) {
        store.tapAnswers += ImHereResult.Refused(ImHereRefusal.TooFar)
        val vm = ready(imHereBlock(partnerHere = true))
        vm.tap(ImHereEntry.CoordinateCard); runCurrent()
        assertTrue(vm.ui.value.partnerHere)
        analytics.clear()
        vm.alternative()
        assertEquals(ImHerePopup.Scanner, vm.popup)
        assertEquals(emptyList<String>(), analytics.names())
    }

    // ── O · P: the scan ──────────────────────────────────────────────────────────────────────

    @Test
    fun `a valid scan confirms both, met for a fact, and shows Q`() = runTest(dispatcher) {
        now = MEET.plusSeconds(45 * 60) // after + 30: the scan still works
        val vm = ready(imHereBlock(partnerHere = true))
        assertTrue(vm.openScanner())
        assertTrue(vm.ui.value.scanning)
        assertTrue(vm.scan("  ${FakeImHereStore.TOKEN}\n"))
        assertTrue(vm.ui.value.busy)
        assertFalse("nothing more while one is on its way", vm.scan("another"))
        runCurrent()
        assertEquals(listOf(FakeImHereStore.TOKEN), store.scans)
        assertEquals(ImHereState.Both, vm.state)
        assertTrue(vm.ui.value.met)
        assertEquals(ImHerePopup.BothHere, vm.popup)
        assertFalse(vm.ui.value.busy)
        assertEquals(emptyList<String>(), analytics.names())
    }

    @Test
    fun `a wrong code is P, nothing stored, and Try again scans again`() = runTest(dispatcher) {
        store.scanAnswers += ImHereResult.Refused(ImHereRefusal.BadCode)
        val vm = ready()
        vm.openScanner()
        vm.scan("someone-else's"); runCurrent()
        assertEquals(ImHerePopup.ScanFailed, vm.popup)
        assertEquals(ImHereState.None, vm.state)
        assertFalse(vm.ui.value.scanning)
        assertEquals(listOf(failed(ImHereFailReason.ScanFailed)), analytics.all())
        vm.retry()
        assertEquals(ImHerePopup.Scanner, vm.popup)
        assertTrue(vm.ui.value.scanning)
    }

    @Test
    fun `an empty or overlong code is P at once, with no call`() = runTest(dispatcher) {
        val vm = ready()
        vm.openScanner()
        vm.scan("   "); runCurrent()
        assertEquals(ImHerePopup.ScanFailed, vm.popup)
        vm.retry()
        vm.scan("x".repeat(MAX_CODE_LENGTH + 1)); runCurrent()
        assertEquals(ImHerePopup.ScanFailed, vm.popup)
        assertEquals(emptyList<String>(), store.scans)
        assertEquals(listOf(failed(ImHereFailReason.ScanFailed), failed(ImHereFailReason.ScanFailed)), analytics.all())
    }

    @Test
    fun `a scan that did not reach the server is F, and Try again resends the same code`() = runTest(dispatcher) {
        store.scanAnswers += ImHereResult.Failed(CallFailure.Network)
        val vm = ready()
        vm.openScanner()
        vm.scan(FakeImHereStore.TOKEN); runCurrent()
        assertEquals(ImHerePopup.NotSaved, vm.popup)
        assertEquals(listOf(failed(ImHereFailReason.NotSaved)), analytics.all())
        vm.retry(); runCurrent()
        assertEquals(listOf(FakeImHereStore.TOKEN, FakeImHereStore.TOKEN), store.scans)
        assertEquals(ImHerePopup.BothHere, vm.popup)
        assertEquals(0, reads)
    }

    @Test
    fun `a scan before the window, or on an ended date, closes quietly and reads again`() = runTest(dispatcher) {
        store.scanAnswers += ImHereResult.Refused(ImHereRefusal.OutsideWindow)
        val vm = ready()
        vm.openScanner()
        vm.scan(FakeImHereStore.TOKEN); runCurrent()
        assertNull(vm.popup)
        assertEquals(1, rereads)
        assertEquals(emptyList<String>(), analytics.names())
    }

    @Test
    fun `a code is taken only while the scanner is up, and the scanner not once both are here`() = runTest(dispatcher) {
        val vm = ready()
        assertFalse(vm.scan(FakeImHereStore.TOKEN))
        val both = ready(imHereBlock(ImHereState.Both))
        ledger.markSeen("d1")
        both.close()
        assertFalse(both.openScanner())
        assertEquals(emptyList<String>(), store.scans)
    }

    @Test
    fun `the scanner's Cancel drops a scan on its way, and the next read shows what it stored`() = runTest(dispatcher) {
        store.hold = CompletableDeferred()
        val vm = ready()
        vm.openScanner()
        vm.scan(FakeImHereStore.TOKEN); runCurrent()
        vm.close()
        assertNull(vm.popup)
        assertFalse(vm.ui.value.busy)
        store.hold!!.complete(Unit); runCurrent()
        assertNull(vm.popup)
        vm.bind(date(imHere = imHereBlock(ImHereState.Both, met = true)))
        assertEquals(ImHerePopup.BothHere, vm.popup)
    }

    // ── K → L → J ────────────────────────────────────────────────────────────────────────────

    @Test
    fun `K's button is L with your code, and only after your own I'm here`() = runTest(dispatcher) {
        val none = ready()
        assertFalse(none.partnerArrived())
        val vm = ready(imHereBlock(ImHereState.You))
        assertTrue(vm.partnerArrived()); runCurrent()
        assertEquals(ImHerePopup.QrArrived, vm.popup)
        assertEquals(QrCode.Ready(FakeImHereStore.TOKEN), vm.ui.value.code)
        assertEquals(listOf(codeShown(ImHereCodeReason.PartnerHere)), analytics.all())
    }

    @Test
    fun `J opens from H's and L's link only, with its event`() = runTest(dispatcher) {
        val vm = ready(imHereBlock(ImHereState.You))
        assertFalse("not from the bare footer", vm.openPartnerGuard())
        vm.partnerArrived(); runCurrent()
        analytics.clear()
        assertTrue(vm.openPartnerGuard())
        assertEquals(ImHerePopup.PartnerGuard, vm.popup)
        assertEquals(
            listOf(RecordingAnalytics.Entry(ImHereAnalytics.PARTNER_CONFIRM_SHOWN, stamped("date_id" to "d1", "minutes_vs_start" to -5))),
            analytics.all(),
        )

        val first = ready()
        first.tap(ImHereEntry.DateScreen); runCurrent()
        assertEquals(ImHerePopup.QrFirst, first.popup)
        assertTrue(first.openPartnerGuard())
    }

    @Test
    fun `Yes confirms the other person, met for a fact, Q -- and there is no undo`() = runTest(dispatcher) {
        val vm = ready(imHereBlock(ImHereState.You))
        vm.partnerArrived(); runCurrent()
        vm.openPartnerGuard()
        assertTrue(vm.confirmPartner())
        assertTrue(vm.ui.value.busy)
        assertFalse(vm.confirmPartner())
        runCurrent()
        assertEquals(1, store.confirms)
        assertEquals(ImHereState.Both, vm.state)
        assertTrue(vm.ui.value.met)
        assertEquals(ImHerePopup.BothHere, vm.popup)
        assertEquals(ImHereFooter.StatusBoth, vm.ui.value.footer)
        // A stale read never takes it back.
        vm.close()
        vm.bind(date(imHere = imHereBlock(ImHereState.You)))
        assertEquals(ImHereState.Both, vm.state)
        assertTrue(vm.ui.value.met)
    }

    @Test
    fun `Not yet closes J and stores nothing, with no event`() = runTest(dispatcher) {
        val vm = ready(imHereBlock(ImHereState.You))
        vm.partnerArrived(); runCurrent()
        vm.openPartnerGuard()
        analytics.clear()
        vm.notYet()
        assertNull(vm.popup)
        assertEquals(0, store.confirms)
        assertEquals(ImHereState.You, vm.state)
        assertEquals(emptyList<String>(), analytics.names())
    }

    @Test
    fun `a confirm that did not reach the server is F, and Try again resends it`() = runTest(dispatcher) {
        store.confirmAnswers += ImHereResult.Failed(CallFailure.Network)
        val vm = ready(imHereBlock(ImHereState.You))
        vm.partnerArrived(); runCurrent()
        vm.openPartnerGuard()
        analytics.clear()
        vm.confirmPartner(); runCurrent()
        assertEquals(ImHerePopup.NotSaved, vm.popup)
        assertEquals(ImHereState.You, vm.state)
        assertEquals(listOf(failed(ImHereFailReason.NotSaved)), analytics.all())
        vm.retry(); runCurrent()
        assertEquals(2, store.confirms)
        assertEquals(ImHerePopup.BothHere, vm.popup)
    }

    @Test
    fun `a confirm the server refuses as not yet here closes quietly and reads again`() = runTest(dispatcher) {
        store.confirmAnswers += ImHereResult.Refused(ImHereRefusal.NotYetHere)
        val vm = ready(imHereBlock(ImHereState.You))
        vm.partnerArrived(); runCurrent()
        vm.openPartnerGuard()
        vm.confirmPartner(); runCurrent()
        assertNull(vm.popup)
        assertEquals(1, rereads)
    }

    // ── the refresh: the other phone's tap, scan or confirm ─────────────────────────────────

    @Test
    fun `the other person's scan of your code replaces H with Q, once per device`() = runTest(dispatcher) {
        val vm = ready()
        vm.tap(ImHereEntry.DateScreen); runCurrent()
        assertEquals(ImHerePopup.QrFirst, vm.popup)
        vm.bind(date(imHere = imHereBlock(ImHereState.Both, met = true)))
        assertEquals(ImHerePopup.BothHere, vm.popup)
        vm.close()
        vm.bind(date(imHere = imHereBlock(ImHereState.Both, met = true)))
        assertNull(vm.popup)
        // A new model on the same device (the app reopened): Q is not shown again.
        val reopened = ready(imHereBlock(ImHereState.Both, met = true))
        assertNull(reopened.popup)
    }

    @Test
    fun `both by GPS while the app was away is Q on the next open, met false`() = runTest(dispatcher) {
        val vm = ready(imHereBlock(ImHereState.Both))
        assertEquals(ImHerePopup.BothHere, vm.popup)
        assertFalse(vm.ui.value.met)
    }

    @Test
    fun `a read never interrupts a check or a request on its way`() = runTest(dispatcher) {
        readAnswer = { delay(2_000); fix }
        val vm = ready()
        vm.tap(ImHereEntry.DateScreen); runCurrent()
        vm.bind(date(imHere = imHereBlock(ImHereState.Both, met = true)))
        assertEquals(ImHerePopup.Locating, vm.popup)
        // The tap lands: the server answers the stored state (both), and Q shows then.
        store.tapAnswers += ImHereResult.Stored(imHereBlock(ImHereState.Both, met = true))
        advanceTimeBy(2_001); runCurrent()
        assertEquals(ImHerePopup.BothHere, vm.popup)
    }

    @Test
    fun `a lost answer under F that did store shows H on the next read`() = runTest(dispatcher) {
        store.tapAnswers += ImHereResult.Failed(CallFailure.Network)
        val vm = ready()
        vm.tap(ImHereEntry.DateScreen); runCurrent()
        assertEquals(ImHerePopup.NotSaved, vm.popup)
        analytics.clear()
        vm.bind(date(imHere = imHereBlock(ImHereState.You)))
        runCurrent()
        assertEquals(ImHerePopup.QrFirst, vm.popup)
        assertEquals(listOf(codeShown(ImHereCodeReason.First)), analytics.all())
    }

    @Test
    fun `F after a failed Yes stays F on the next read, with no code reported`() = runTest(dispatcher) {
        store.confirmAnswers += ImHereResult.Failed(CallFailure.Network)
        val vm = ready(imHereBlock(ImHereState.You))
        vm.partnerArrived(); runCurrent()
        vm.openPartnerGuard()
        vm.confirmPartner(); runCurrent()
        assertEquals(ImHerePopup.NotSaved, vm.popup)
        analytics.clear()
        vm.bind(date(imHere = imHereBlock(ImHereState.You))); runCurrent()
        assertEquals(ImHerePopup.NotSaved, vm.popup)
        assertEquals(emptyList<String>(), analytics.names())
        // Its Try again is still the resend.
        vm.retry(); runCurrent()
        assertEquals(2, store.confirms)
        assertEquals(ImHerePopup.BothHere, vm.popup)
    }

    @Test
    fun `F after a failed scan stays F on the next read, with no code reported`() = runTest(dispatcher) {
        store.scanAnswers += ImHereResult.Failed(CallFailure.Network)
        val vm = ready(imHereBlock(ImHereState.You))
        vm.openScanner()
        vm.scan(FakeImHereStore.TOKEN); runCurrent()
        assertEquals(ImHerePopup.NotSaved, vm.popup)
        analytics.clear()
        vm.bind(date(imHere = imHereBlock(ImHereState.You))); runCurrent()
        assertEquals(ImHerePopup.NotSaved, vm.popup)
        assertEquals(emptyList<String>(), analytics.names())
        assertEquals(0, store.codes)
        vm.retry(); runCurrent()
        assertEquals(listOf(FakeImHereStore.TOKEN, FakeImHereStore.TOKEN), store.scans)
        assertEquals(ImHerePopup.BothHere, vm.popup)
    }

    @Test
    fun `facts only move forward, and another date starts clean`() = runTest(dispatcher) {
        val vm = ready(imHereBlock(ImHereState.You))
        vm.bind(date(imHere = imHereBlock(ImHereState.None)))
        assertEquals(ImHereState.You, vm.state)
        vm.bind(date(id = "d2", imHere = imHereBlock(ImHereState.None)))
        assertEquals(ImHereState.None, vm.state)
        assertNull(vm.popup)
        assertEquals(QrCode.None, vm.ui.value.code)
    }

    // ── the code ─────────────────────────────────────────────────────────────────────────────

    @Test
    fun `a code that failed to load is asked again by the refresh, and fetched once per date`() = runTest(dispatcher) {
        store.codeAnswers += CodeResult.Failed(CallFailure.Network)
        val vm = ready(imHereBlock(ImHereState.You))
        vm.partnerArrived(); runCurrent()
        assertEquals(QrCode.Failed, vm.ui.value.code)
        vm.bind(date(imHere = imHereBlock(ImHereState.You))); runCurrent()
        assertEquals(QrCode.Ready(FakeImHereStore.TOKEN), vm.ui.value.code)
        vm.close()
        vm.partnerArrived(); runCurrent()
        assertEquals(2, store.codes)
        assertEquals(QrCode.Ready(FakeImHereStore.TOKEN), vm.ui.value.code)
        assertFalse("the token is never printed", vm.ui.value.toString().contains(FakeImHereStore.TOKEN))
    }

    @Test
    fun `retryCode asks again only for a failed code on a code sheet`() = runTest(dispatcher) {
        store.codeAnswers += CodeResult.Failed(CallFailure.Server)
        val vm = ready(imHereBlock(ImHereState.You))
        vm.retryCode(); runCurrent()
        assertEquals(0, store.codes)
        vm.partnerArrived(); runCurrent()
        vm.retryCode(); runCurrent()
        assertEquals(2, store.codes)
        assertEquals(QrCode.Ready(FakeImHereStore.TOKEN), vm.ui.value.code)
    }

    @Test
    fun `a code refused because the date ended reads the date again`() = runTest(dispatcher) {
        store.codeAnswers += CodeResult.Refused(ImHereRefusal.NotActive)
        val vm = ready(imHereBlock(ImHereState.You))
        vm.partnerArrived(); runCurrent()
        assertEquals(QrCode.Failed, vm.ui.value.code)
        assertEquals(1, rereads)
    }

    // ── the 5 s refresh ──────────────────────────────────────────────────────────────────────

    @Test
    fun `while on screen the date is read every 5 s, and not after`() = runTest(dispatcher) {
        val vm = ready()
        vm.onScreen(true)
        advanceTimeBy(IM_HERE_REFRESH_MS * 3); runCurrent()
        assertEquals(3, rereads)
        vm.onScreen(false)
        advanceTimeBy(IM_HERE_REFRESH_MS * 3); runCurrent()
        assertEquals(3, rereads)
    }

    // ── what is never sent ───────────────────────────────────────────────────────────────────

    @Test
    fun `a whole evening sends only the four events, never a place, a code or the other person`() = runTest(dispatcher) {
        store.tapAnswers += ImHereResult.Refused(ImHereRefusal.TooFar)
        store.scanAnswers += ImHereResult.Refused(ImHereRefusal.BadCode)
        val vm = ready()
        vm.tap(ImHereEntry.ChatChip); runCurrent()
        vm.alternative(); runCurrent()
        vm.close()
        vm.openScanner()
        vm.scan(FakeImHereStore.TOKEN); runCurrent()
        vm.retry()
        vm.close()
        vm.tap(ImHereEntry.DateScreen); runCurrent()
        vm.openPartnerGuard()
        vm.confirmPartner(); runCurrent()
        vm.close()
        assertEquals(ImHereState.Both, vm.state)

        assertTrue(analytics.names().toSet().all { it in ImHereAnalytics.EVENTS })
        for (retired in listOf("arrival_confirm_shown", "arrival_undone", "arrival_confirmed", "screen_viewed")) {
            assertFalse(retired, retired in analytics.names())
        }
        val values = analytics.all().flatMap { it.properties.values }.map { it.toString() }
        assertFalse(values.any { it.contains(FakeImHereStore.TOKEN) })
        assertFalse(values.any { it == "wrapup" })
        assertFalse(values.any { it.contains("52.5186") || it.contains("13.3761") || it == "8.0" })
        assertFalse(values.any { it == "u2" })
    }

    @Test
    fun `the dev seam raises Approx, emits nothing, and is a no-op while a check is running or a sheet is up`() = runTest(dispatcher) {
        val vm = ready()
        vm.devShowApproxSheet()
        assertEquals(ImHerePopup.Approx, vm.popup)
        assertEquals(emptyList<String>(), analytics.names())
        // A sheet already up stays as it is.
        vm.close()
        readAnswer = { null }
        assertTrue(vm.tap(ImHereEntry.DateScreen)); runCurrent()
        assertEquals(ImHerePopup.NoFix, vm.popup)
        vm.devShowApproxSheet()
        assertEquals(ImHerePopup.NoFix, vm.popup)
        // A check in flight (the read never answers) keeps its Locating sheet.
        vm.close()
        readAnswer = { kotlinx.coroutines.awaitCancellation() }
        assertTrue(vm.tap(ImHereEntry.DateScreen)); runCurrent()
        assertEquals(ImHerePopup.Locating, vm.popup)
        vm.devShowApproxSheet()
        assertEquals(ImHerePopup.Locating, vm.popup)
        // A confirm on its way (busy, its guard sheet still up): the request's own sheet stays.
        val busy = ready(imHereBlock(ImHereState.You))
        busy.partnerArrived(); runCurrent()
        busy.openPartnerGuard()
        busy.confirmPartner()
        assertTrue(busy.ui.value.busy)
        busy.devShowApproxSheet()
        assertEquals(ImHerePopup.PartnerGuard, busy.popup)
    }
}
