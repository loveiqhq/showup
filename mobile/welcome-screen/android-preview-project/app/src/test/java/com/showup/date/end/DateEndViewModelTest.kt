/*
 * DateEndViewModelTest.kt
 * ShowUp · Date 06's model: every frame from its entry, met for a fact, K, the end and its failures, every server
 * refusal, the events and their order, R3's re-validation and process death (SHOWUP-213, R1-R5, R11, R12)
 */
package com.showup.date.end

import com.showup.designsystem.ShowUpRecord

import androidx.lifecycle.SavedStateHandle
import com.showup.analytics.RecordingAnalytics
import com.showup.api.CallFailure
import com.showup.imhere.ImHereEntry
import com.showup.imhere.hereAt
import com.showup.date.ActiveDate
import com.showup.date.DateEndStore
import com.showup.date.DateMatch
import com.showup.date.DatePlace
import com.showup.date.EndDateResult
import com.showup.date.EndEntry
import com.showup.date.EndReason
import com.showup.date.EndedOutcome
import com.showup.date.OutcomeReason
import com.showup.date.REFUSED_NOT_FOUND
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

class FakeEndStore : DateEndStore {
    data class Call(val dateId: String, val reason: EndReason, val entry: EndEntry)

    val calls = mutableListOf<Call>()
    val answers = mutableListOf<EndDateResult>()
    var flags = 0
    var holdMs = 0L

    override suspend fun end(dateId: String, reason: EndReason, entry: EndEntry): EndDateResult {
        calls += Call(dateId, reason, entry)
        if (holdMs > 0) delay(holdMs)
        return if (answers.isEmpty()) EndDateResult.Ended(outcome(reason)) else answers.removeAt(0)
    }

    override suspend fun flagDiscomfort(dateId: String): Result<Boolean> {
        flags++
        return Result.success(true)
    }

    companion object {
        fun outcome(reason: EndReason) = EndedOutcome(
            "d1", "Leonie", endedByYou = true,
            reason = when (reason) {
                EndReason.Met -> OutcomeReason.Met
                EndReason.PartnerNoShow -> OutcomeReason.PartnerNoShow
                EndReason.Uncomfortable -> OutcomeReason.Uncomfortable
            },
        )
    }
}

@OptIn(ExperimentalCoroutinesApi::class)
class DateEndViewModelTest {
    private val dispatcher = StandardTestDispatcher()
    private val meet = Instant.parse("2026-11-21T18:00:00Z")
    private val before = meet.minusSeconds(5 * 60)
    private val after = meet.plusSeconds(4 * 60)
    private val late = meet.plusSeconds(11 * 60)
    private val analytics = RecordingAnalytics()
    private val store = FakeEndStore()
    private var rereads = 0

    private fun date(
        checkedIn: Boolean = true,
        endsEnabled: Boolean = true,
        id: String = "d1",
        chatOpen: Boolean = true,
        met: Boolean = false,
        meetAt: Instant = meet,
    ) = ActiveDate(
        id = id, meetAt = meetAt, meetDay = "today", unlockAt = meetAt.minusSeconds(90 * 60), coordinateOpen = chatOpen,
        place = DatePlace("Cafe Krone", null),
        match = DateMatch("u2", "Leonie", 28, null, 1, null, ShowUpRecord(4, 5)),
        motivationYou = null, motivationThem = null, sharedVibes = emptyList(), sharedInterests = emptyList(),
        unread = null, chatTutorialSeen = true, endsEnabled = endsEnabled,
        imHere = hereAt(meetAt, you = checkedIn, partnerAt = if (met) meetAt else null, met = met),
    )

    /** What survives the process: the saved keys, handed to a model that has never seen them. */
    private fun SavedStateHandle.copy() = SavedStateHandle(keys().associateWith { get<Any>(it) })

    private fun fresh(saved: SavedStateHandle = SavedStateHandle()) =
        DateEndViewModel(store, analytics, saved, reread = { rereads++ })

    private fun TestScope.vm(
        checkedIn: Boolean = true,
        now: Instant = after,
        saved: SavedStateHandle = SavedStateHandle(),
        endsEnabled: Boolean = true,
        met: Boolean = false,
    ): DateEndViewModel {
        val vm = fresh(saved)
        vm.bind(date(checkedIn, endsEnabled, met = met), now)
        runCurrent()
        return vm
    }

    private fun DateEndViewModel.openFor(route: EndRoute) = if (route == EndRoute.Wrap) openWrap() else openReport()

    private fun DateEndViewModel.toGuide(route: EndRoute = EndRoute.Wrap) {
        openFor(route)
        pick(EndOption.NoShow)
    }

    private fun DateEndViewModel.toNoShowConfirm(route: EndRoute = EndRoute.Wrap) {
        toGuide(route)
        confirmWait()
    }

    @Before
    fun setUp() = Dispatchers.setMain(dispatcher)

    @After
    fun tearDown() = Dispatchers.resetMain()

    // ── every frame from its entry ──────────────────────────────────────────────────────────

    @Test
    fun `End date from the meet time opens B and fires wrapup_opened with end_date_bar, check-in, met_confirmed and minutes`() = runTest(dispatcher) {
        val vm = vm(now = after)
        vm.openWrap()
        val ui = vm.ui.value
        assertEquals(EndRoute.Wrap, ui.route)
        assertEquals(EndStep.Menu, ui.step)
        val e = analytics.of("wrapup_opened").single().properties
        assertEquals("d1", e["date_id"])
        assertEquals("end_date_bar", e["entry"])
        assertEquals(true, e["checked_in"])
        assertEquals(false, e["met_confirmed"])
        assertEquals(4, e["minutes_vs_start"])
    }

    @Test
    fun `End date opens only from the meet time, to the second, and a tap before it fires and opens nothing`() = runTest(dispatcher) {
        val vm = vm(now = meet.minusSeconds(1))
        vm.openWrap()
        assertNull(vm.ui.value.route)
        assertEquals(emptyList<String>(), analytics.names())
        vm.bind(date(), meet)
        vm.openWrap()
        assertEquals(EndRoute.Wrap, vm.ui.value.route)
    }

    @Test
    fun `End date needs your own I'm here, and the ends switch`() = runTest(dispatcher) {
        val noHere = vm(checkedIn = false)
        noHere.openWrap()
        val off = vm(endsEnabled = false)
        off.openWrap()
        off.openReport()
        val unbound = fresh()
        unbound.openWrap()
        assertNull(noHere.ui.value.route)
        assertNull(off.ui.value.route)
        assertNull(unbound.ui.value.route)
        assertEquals(emptyList<String>(), analytics.names())
    }

    @Test
    fun `met for a fact opens End date straight on C in its D form, with no B and no outcome event`() = runTest(dispatcher) {
        val vm = vm(met = true)
        vm.openWrap()
        assertEquals(EndStep.Met, vm.ui.value.step)
        assertTrue(vm.ui.value.met)
        assertEquals(true, analytics.of("wrapup_opened").single().properties["met_confirmed"])
        vm.pick(EndOption.Met)
        vm.pick(EndOption.NoShow)
        assertEquals(EndStep.Met, vm.ui.value.step)
        assertEquals(listOf("wrapup_opened"), analytics.names())
        // Cancel on D closes the sheet: there is no B behind it.
        vm.back()
        assertNull(vm.ui.value.route)
    }

    @Test
    fun `not met, Yes goes to C and Cancel on C goes back to B, firing nothing`() = runTest(dispatcher) {
        val vm = vm()
        vm.openWrap()
        vm.pick(EndOption.Met)
        assertEquals(EndStep.Met, vm.ui.value.step)
        assertEquals("met", analytics.of("wrapup_outcome_selected").single().properties["outcome"])
        analytics.clear()
        vm.back()
        assertEquals(EndStep.Menu, vm.ui.value.step)
        assertEquals(emptyList<String>(), analytics.names())
    }

    @Test
    fun `No goes from B to the guide with the outcome fired on the tap`() = runTest(dispatcher) {
        val vm = vm()
        vm.openWrap()
        vm.pick(EndOption.NoShow)
        assertEquals(EndStep.Guide, vm.ui.value.step)
        val e = analytics.of("wrapup_outcome_selected").single().properties
        assertEquals("partner_no_show", e["outcome"])
        assertEquals("d1", e["date_id"])
        assertEquals(true, e["checked_in"])
    }

    @Test
    fun `the Report card opens I and fires problem_report_opened with met_confirmed`() = runTest(dispatcher) {
        val vm = vm()
        vm.openReport()
        assertEquals(EndRoute.Report, vm.ui.value.route)
        assertEquals(EndStep.Menu, vm.ui.value.step)
        val e = analytics.of("problem_report_opened").single().properties
        assertEquals("d1", e["date_id"])
        assertEquals(true, e["checked_in"])
        assertEquals(false, e["met_confirmed"])
        assertEquals(4, e["minutes_vs_start"])
        assertEquals(listOf("problem_report_opened"), analytics.names())
    }

    @Test
    fun `Report is available the whole time the date is active, before the meet time too, and J reports met_confirmed`() = runTest(dispatcher) {
        val early = vm(now = meet.minusSeconds(3600))
        early.openReport()
        assertEquals(EndRoute.Report, early.ui.value.route)
        analytics.clear()
        val met = vm(met = true)
        met.openReport()
        assertEquals(true, analytics.of("problem_report_opened").single().properties["met_confirmed"])
    }

    @Test
    fun `a second open while a sheet is up does nothing`() = runTest(dispatcher) {
        val vm = vm()
        vm.openWrap()
        vm.openReport()
        vm.openWrap()
        assertEquals(EndRoute.Wrap, vm.ui.value.route)
        assertEquals(listOf("wrapup_opened"), analytics.names())
    }

    @Test
    fun `Report's two rows reach the guide and L with the category fired on the tap`() = runTest(dispatcher) {
        val vm = vm()
        vm.openReport()
        vm.pick(EndOption.NoShow)
        assertEquals(EndStep.Guide, vm.ui.value.step)
        vm.back()
        vm.pick(EndOption.Uncomfortable)
        assertEquals(EndStep.Uncomfortable, vm.ui.value.step)
        val cats = analytics.of("problem_category_selected").map { it.properties }
        assertEquals(listOf("partner_no_show", "uncomfortable"), cats.map { it["category"] })
        assertTrue(cats.all { it["date_id"] == "d1" && it["checked_in"] == true })
    }

    @Test
    fun `after meet plus 30 with no I'm here, Report has one option and a no-show pick is ignored, then Uncomfortable leads to K`() = runTest(dispatcher) {
        val vm = vm(checkedIn = false, now = meet.plusSeconds(31 * 60))
        vm.openReport()
        assertEquals(listOf(EndOption.Uncomfortable), reportOptions(vm.ui.value.met, vm.ui.value.checkedIn, vm.ui.value.firstWindow))
        vm.pick(EndOption.NoShow)
        assertEquals(EndStep.Menu, vm.ui.value.step)
        assertTrue(analytics.of("problem_category_selected").isEmpty())
        vm.pick(EndOption.Uncomfortable)
        assertEquals(EndStep.First, vm.ui.value.step)
    }

    @Test
    fun `the row goes when the clock passes meet plus 30 while the menu is open`() = runTest(dispatcher) {
        val vm = vm(checkedIn = false, now = meet.plusSeconds(29 * 60))
        vm.openReport()
        assertEquals(2, reportOptions(vm.ui.value.met, vm.ui.value.checkedIn, vm.ui.value.firstWindow).size)
        vm.bind(date(checkedIn = false), meet.plusSeconds(31 * 60))
        assertEquals(1, reportOptions(vm.ui.value.met, vm.ui.value.checkedIn, vm.ui.value.firstWindow).size)
        vm.pick(EndOption.NoShow)
        assertEquals(EndStep.Menu, vm.ui.value.step)
    }

    @Test
    fun `with your own I'm here after meet plus 30 both rows stay`() = runTest(dispatcher) {
        val vm = vm(checkedIn = true, now = meet.plusSeconds(31 * 60))
        vm.openReport()
        assertEquals(2, reportOptions(vm.ui.value.met, vm.ui.value.checkedIn, vm.ui.value.firstWindow).size)
        vm.pick(EndOption.NoShow)
        assertEquals(EndStep.Guide, vm.ui.value.step)
    }

    @Test
    fun `J has one option - once met, My date isn't showing up is ignored and only uncomfortable goes on`() = runTest(dispatcher) {
        val vm = vm(met = true)
        vm.openReport()
        assertEquals(listOf(EndOption.Uncomfortable), reportOptions(vm.ui.value.met))
        vm.pick(EndOption.NoShow)
        assertEquals(EndStep.Menu, vm.ui.value.step)
        vm.pick(EndOption.Uncomfortable)
        assertEquals(EndStep.Uncomfortable, vm.ui.value.step)
        assertEquals(1, analytics.of("problem_category_selected").size)
    }

    @Test
    fun `the option that does not belong to a sheet is ignored`() = runTest(dispatcher) {
        val wrap = vm()
        wrap.openWrap()
        wrap.pick(EndOption.Uncomfortable)
        assertEquals(EndStep.Menu, wrap.ui.value.step)
        val report = fresh()
        report.bind(date(), after)
        report.openReport()
        report.pick(EndOption.Met)
        assertEquals(EndStep.Menu, report.ui.value.step)
        assertEquals(listOf("wrapup_opened", "problem_report_opened"), analytics.names())
    }

    // ── K: Tap I'm here first (R4) ───────────────────────────────────────────────────────────

    @Test
    fun `either Report option without your own I'm here shows K, and the category fires BEFORE it`() = runTest(dispatcher) {
        for (option in listOf(EndOption.NoShow, EndOption.Uncomfortable)) {
            analytics.clear()
            val vm = vm(checkedIn = false, now = before)
            vm.openReport()
            vm.pick(option)
            assertEquals(EndStep.First, vm.ui.value.step)
            assertEquals(EndRoute.Report, vm.ui.value.route)
            val e = analytics.of("problem_category_selected").single().properties
            assertEquals(false, e["checked_in"])
            assertEquals(listOf("problem_report_opened", "problem_category_selected"), analytics.names())
        }
    }

    @Test
    fun `K's I'm here closes the whole sheet and asks the host for I'm here with entry report, resuming nothing`() = runTest(dispatcher) {
        val vm = vm(checkedIn = false, now = before)
        vm.openReport()
        vm.pick(EndOption.Uncomfortable)
        analytics.clear()
        vm.imHereFirst()
        assertNull(vm.ui.value.route)
        assertEquals(ImHereEntry.Report, vm.ui.value.openImHere)
        assertEquals("report", vm.ui.value.openImHere?.wire)
        vm.consumeImHere()
        assertNull(vm.ui.value.openImHere)
        // Your I'm here landing afterwards reopens nothing.
        vm.bind(date(checkedIn = true), before)
        assertNull(vm.ui.value.route)
        assertEquals(emptyList<String>(), analytics.names())
    }

    @Test
    fun `K's I'm here does nothing outside I'm here's window, where K has no button`() = runTest(dispatcher) {
        val vm = vm(checkedIn = false, now = meet.minusSeconds(11 * 60))
        vm.openReport()
        vm.pick(EndOption.NoShow)
        assertFalse(vm.ui.value.firstCanTap)
        vm.imHereFirst()
        assertEquals(EndRoute.Report, vm.ui.value.route)
        assertNull(vm.ui.value.openImHere)
    }

    @Test
    fun `K's window reads Before ahead of meet minus 10 and Closed after meet plus 30`() = runTest(dispatcher) {
        val early = vm(checkedIn = false, now = meet.minusSeconds(11 * 60))
        assertEquals(com.showup.imhere.ImHereWindow.Before, early.ui.value.firstWindow)
        val late = vm(checkedIn = false, now = meet.plusSeconds(31 * 60))
        assertEquals(com.showup.imhere.ImHereWindow.Closed, late.ui.value.firstWindow)
        assertFalse(late.ui.value.firstCanTap)
    }

    @Test
    fun `Not now on K is the menu and fires nothing`() = runTest(dispatcher) {
        val vm = vm(checkedIn = false, now = before)
        vm.openReport()
        vm.pick(EndOption.NoShow)
        analytics.clear()
        vm.back()
        assertEquals(EndStep.Menu, vm.ui.value.step)
        assertEquals(EndRoute.Report, vm.ui.value.route)
        assertEquals(emptyList<String>(), analytics.names())
    }

    @Test
    fun `your I'm here landing while K is up sends it back to the menu`() = runTest(dispatcher) {
        val vm = vm(checkedIn = false, now = before)
        vm.openReport()
        vm.pick(EndOption.NoShow)
        vm.bind(date(checkedIn = true), before)
        assertEquals(EndStep.Menu, vm.ui.value.step)
    }

    // ── the guide: unlocked at meet + 10 (R12) ───────────────────────────────────────────────

    @Test
    fun `the guide's end button opens G from meet + 10 to the second, and a tap before it fires nothing`() = runTest(dispatcher) {
        val vm = vm(now = after)
        vm.toGuide()
        analytics.clear()
        vm.confirmWait()
        assertEquals(EndStep.Guide, vm.ui.value.step)
        vm.bind(date(), meet.plusSeconds(10 * 60 - 1))
        assertFalse(vm.ui.value.noShowOpen)
        vm.confirmWait()
        assertEquals(EndStep.Guide, vm.ui.value.step)
        vm.bind(date(), meet.plusSeconds(10 * 60))
        assertTrue(vm.ui.value.noShowOpen)
        vm.confirmWait()
        assertEquals(EndStep.NoShow, vm.ui.value.step)
        assertEquals(emptyList<String>(), analytics.names())
    }

    @Test
    fun `Back walks one step up and Cancel on B closes, none of them firing anything`() = runTest(dispatcher) {
        val vm = vm(now = late)
        vm.toNoShowConfirm()
        analytics.clear()
        vm.back()
        assertEquals(EndStep.Guide, vm.ui.value.step)
        vm.back()
        assertEquals(EndStep.Menu, vm.ui.value.step)
        vm.close()
        assertNull(vm.ui.value.route)
        assertEquals(emptyList<String>(), analytics.names())
        assertEquals(0, store.calls.size)
    }

    @Test
    fun `Message closes the sheet and asks the host for the chat, only while the chat is open`() = runTest(dispatcher) {
        val vm = vm()
        vm.toGuide()
        analytics.clear()
        vm.message()
        assertNull(vm.ui.value.route)
        assertTrue(vm.ui.value.openChat)
        assertEquals(emptyList<String>(), analytics.names())
        vm.consumeOpenChat()
        assertFalse(vm.ui.value.openChat)

        val locked = fresh()
        locked.bind(date(chatOpen = false), after)
        locked.toGuide()
        locked.message()
        assertEquals(EndStep.Guide, locked.ui.value.step)
    }

    // ── R3: re-validation on every bind ──────────────────────────────────────────────────────

    @Test
    fun `met turning true on B, the guide or G moves the Wrap sheet to D, whose Cancel closes`() = runTest(dispatcher) {
        for (stop in listOf(EndStep.Menu, EndStep.Guide, EndStep.NoShow)) {
            val vm = vm(now = late)
            vm.openWrap()
            if (stop != EndStep.Menu) vm.pick(EndOption.NoShow)
            if (stop == EndStep.NoShow) vm.confirmWait()
            assertEquals(stop, vm.ui.value.step)
            vm.bind(date(met = true), late)
            assertEquals("from $stop", EndStep.Met, vm.ui.value.step)
            vm.back()
            assertNull(vm.ui.value.route)
        }
    }

    @Test
    fun `met turning true on Report's guide or G moves it to the menu, and L is not held back`() = runTest(dispatcher) {
        for (stop in listOf(EndStep.Guide, EndStep.NoShow)) {
            val vm = vm(now = late)
            vm.toGuide(EndRoute.Report)
            if (stop == EndStep.NoShow) vm.confirmWait()
            vm.bind(date(met = true), late)
            assertEquals(EndStep.Menu, vm.ui.value.step)
            assertEquals(EndRoute.Report, vm.ui.value.route)
        }
        val l = vm(now = late)
        l.openReport()
        l.pick(EndOption.Uncomfortable)
        l.bind(date(met = true), late)
        assertEquals(EndStep.Uncomfortable, l.ui.value.step)
    }

    @Test
    fun `a step that needs your own I'm here goes back to the menu without one, and the Wrap sheet closes`() = runTest(dispatcher) {
        val report = vm(now = late)
        report.toGuide(EndRoute.Report)
        report.bind(date(checkedIn = false), late)
        assertEquals(EndStep.Menu, report.ui.value.step)
        val l = vm(now = late)
        l.openReport()
        l.pick(EndOption.Uncomfortable)
        l.bind(date(checkedIn = false), late)
        assertEquals(EndStep.Menu, l.ui.value.step)
        val wrap = vm(now = late)
        wrap.openWrap()
        wrap.bind(date(checkedIn = false), late)
        assertNull(wrap.ui.value.route)
    }

    @Test
    fun `G before meet + 10 goes back to the guide, and the meet time moved later closes End date`() = runTest(dispatcher) {
        val vm = vm(now = late)
        vm.toNoShowConfirm()
        vm.bind(date(meetAt = late), late) // the meet time is now "now": not yet meet + 10
        assertEquals(EndStep.Guide, vm.ui.value.step)
        vm.bind(date(meetAt = late.plusSeconds(60)), late) // and later than the clock
        assertNull(vm.ui.value.route)
    }

    @Test
    fun `the ends switch going off closes whatever is open`() = runTest(dispatcher) {
        val vm = vm()
        vm.openReport()
        vm.bind(date(endsEnabled = false), after)
        assertNull(vm.ui.value.route)
    }

    @Test
    fun `another date resets the sheet`() = runTest(dispatcher) {
        val vm = vm()
        vm.openWrap()
        vm.bind(date(id = "d2"), after)
        assertNull(vm.ui.value.route)
    }

    // ── ending ───────────────────────────────────────────────────────────────────────────────

    @Test
    fun `End date from C ends with reason met and the bar's entry, then lands`() = runTest(dispatcher) {
        val vm = vm()
        vm.openWrap()
        vm.pick(EndOption.Met)
        vm.end()
        assertTrue(vm.ui.value.ending)
        runCurrent()
        assertEquals(listOf(FakeEndStore.Call("d1", EndReason.Met, EndEntry.EndDateBar)), store.calls)
        assertEquals(OutcomeReason.Met, vm.ui.value.landed?.reason)
        assertNull(vm.ui.value.route)
        assertFalse(vm.ui.value.ending)
        vm.consumeLanded()
        assertNull(vm.ui.value.landed)
        // No date_ended from the app, ever.
        assertEquals(listOf("wrapup_opened", "wrapup_outcome_selected"), analytics.names())
    }

    @Test
    fun `met for a fact, D's CTA ends with met and fires no outcome event`() = runTest(dispatcher) {
        val vm = vm(met = true)
        vm.openWrap()
        vm.end()
        runCurrent()
        assertEquals(EndReason.Met, store.calls.single().reason)
        assertEquals(listOf("wrapup_opened"), analytics.names())
    }

    @Test
    fun `the no-show end carries the bar's entry from B, the report's entry from Report, and the reasons`() = runTest(dispatcher) {
        val a = vm(now = late)
        a.toNoShowConfirm()
        a.end()
        runCurrent()
        val b = fresh()
        b.bind(date(), late)
        b.toNoShowConfirm(EndRoute.Report)
        b.end()
        runCurrent()
        assertEquals(listOf(EndEntry.EndDateBar, EndEntry.Report), store.calls.map { it.entry })
        assertEquals(listOf(EndReason.PartnerNoShow, EndReason.PartnerNoShow), store.calls.map { it.reason })
    }

    @Test
    fun `Head out now ends with uncomfortable and the report entry, before the meet time too`() = runTest(dispatcher) {
        val vm = vm(now = before)
        vm.openReport()
        vm.pick(EndOption.Uncomfortable)
        vm.end()
        runCurrent()
        assertEquals(FakeEndStore.Call("d1", EndReason.Uncomfortable, EndEntry.Report), store.calls.single())
        assertEquals(OutcomeReason.Uncomfortable, vm.ui.value.landed?.reason)
    }

    @Test
    fun `the end from a menu, the guide or K sends nothing`() = runTest(dispatcher) {
        val vm = vm(now = late)
        vm.openWrap()
        vm.end()
        vm.pick(EndOption.NoShow)
        vm.end()
        val k = vm(checkedIn = false, now = before)
        k.openReport()
        k.pick(EndOption.NoShow)
        k.end()
        runCurrent()
        assertEquals(0, store.calls.size)
    }

    @Test
    fun `an end in flight disables both buttons, a second tap sends nothing, and Back and Cancel are inert`() = runTest(dispatcher) {
        store.holdMs = 1_000
        val vm = vm(now = late)
        vm.toNoShowConfirm()
        vm.end()
        runCurrent()
        vm.end()
        vm.back()
        vm.close()
        assertTrue(vm.ui.value.ending)
        assertEquals(EndStep.NoShow, vm.ui.value.step)
        assertEquals(1, store.calls.size)
        advanceTimeBy(1_001)
        runCurrent()
        assertFalse(vm.ui.value.ending)
        assertEquals(1, store.calls.size)
    }

    @Test
    fun `a failure keeps the step with the error, Back still works, and a retry succeeds once`() = runTest(dispatcher) {
        store.answers += EndDateResult.Failed(CallFailure.Network)
        val vm = vm(now = late)
        vm.toNoShowConfirm()
        vm.end()
        runCurrent()
        val ui = vm.ui.value
        assertEquals(EndStep.NoShow, ui.step)
        assertTrue(ui.failed)
        assertFalse(ui.ending)
        assertNull(ui.landed)
        vm.end()
        runCurrent()
        assertEquals(2, store.calls.size)
        assertEquals(OutcomeReason.PartnerNoShow, vm.ui.value.landed?.reason)
        assertFalse(vm.ui.value.failed)

        store.answers += EndDateResult.Failed(CallFailure.Server)
        val other = fresh()
        other.bind(date(), late)
        other.toNoShowConfirm()
        other.end()
        runCurrent()
        assertTrue(other.ui.value.failed)
        other.back()
        assertEquals(EndStep.Guide, other.ui.value.step)
        assertFalse(other.ui.value.failed)
    }

    @Test
    fun `a retry keeps the error box up until the result, and a second failure keeps it`() = runTest(dispatcher) {
        store.answers += EndDateResult.Failed(CallFailure.Network)
        val vm = vm(now = late)
        vm.toNoShowConfirm()
        vm.end()
        runCurrent()
        assertTrue(vm.ui.value.failed)
        store.holdMs = 1_000
        store.answers += EndDateResult.Failed(CallFailure.Server)
        vm.end()
        runCurrent()
        assertTrue(vm.ui.value.ending)
        assertTrue("the box stays while the retry is in flight", vm.ui.value.failed)
        advanceTimeBy(1_001)
        runCurrent()
        assertTrue("a second failure keeps it", vm.ui.value.failed)
        assertFalse(vm.ui.value.ending)
        vm.end()
        advanceTimeBy(1_001)
        runCurrent()
        assertFalse(vm.ui.value.failed)
        assertEquals(OutcomeReason.PartnerNoShow, vm.ui.value.landed?.reason)
    }

    // ── every server refusal (R5) ────────────────────────────────────────────────────────────

    private fun TestScope.refuse(code: String, route: EndRoute = EndRoute.Wrap, toStep: DateEndViewModel.() -> Unit): DateEndViewModel {
        store.answers += EndDateResult.Refused(code)
        val vm = vm(now = late)
        vm.openFor(route)
        vm.toStep()
        vm.end()
        runCurrent()
        return vm
    }

    @Test
    fun `409 date_not_active closes the sheet and reads the date again`() = runTest(dispatcher) {
        val vm = refuse("date_not_active") { pick(EndOption.Met) }
        assertNull(vm.ui.value.route)
        assertNull(vm.ui.value.landed)
        assertFalse(vm.ui.value.failed)
        assertEquals(1, rereads)
    }

    @Test
    fun `409 before_meet closes the sheet and reads the date again`() = runTest(dispatcher) {
        val vm = refuse("before_meet") { pick(EndOption.Met) }
        assertNull(vm.ui.value.route)
        assertFalse(vm.ui.value.failed)
        assertEquals(1, rereads)
    }

    @Test
    fun `409 met_for_a_fact closes the sheet and reads the date again`() = runTest(dispatcher) {
        val vm = refuse("met_for_a_fact") { pick(EndOption.NoShow); confirmWait() }
        assertNull(vm.ui.value.route)
        assertFalse(vm.ui.value.failed)
        assertEquals(1, rereads)
    }

    @Test
    fun `409 before_no_show_time returns to the guide and reads the date again`() = runTest(dispatcher) {
        val vm = refuse("before_no_show_time") { pick(EndOption.NoShow); confirmWait() }
        assertEquals(EndStep.Guide, vm.ui.value.step)
        assertEquals(EndRoute.Wrap, vm.ui.value.route)
        assertFalse(vm.ui.value.failed)
        assertFalse(vm.ui.value.ending)
        assertEquals(1, rereads)
    }

    @Test
    fun `409 not_checked_in is Report's menu and closes the Wrap sheet, each with a re-read`() = runTest(dispatcher) {
        val report = refuse("not_checked_in", EndRoute.Report) { pick(EndOption.Uncomfortable) }
        assertEquals(EndStep.Menu, report.ui.value.step)
        assertEquals(EndRoute.Report, report.ui.value.route)
        assertFalse(report.ui.value.failed)
        val wrap = refuse("not_checked_in") { pick(EndOption.Met) }
        assertNull(wrap.ui.value.route)
        assertEquals(2, rereads)
    }

    @Test
    fun `a switch-off 404 closes the sheet and reads the date again`() = runTest(dispatcher) {
        val vm = refuse(REFUSED_NOT_FOUND) { pick(EndOption.Met) }
        assertNull(vm.ui.value.route)
        assertEquals(1, rereads)
    }

    @Test
    fun `an unknown code is the error box, and the CTA retries`() = runTest(dispatcher) {
        val vm = refuse("something_new") { pick(EndOption.Met) }
        assertTrue(vm.ui.value.failed)
        assertEquals(EndStep.Met, vm.ui.value.step)
        assertEquals(0, rereads)
        vm.end()
        runCurrent()
        assertEquals(2, store.calls.size)
        assertEquals(OutcomeReason.Met, vm.ui.value.landed?.reason)
    }

    // ── Stay for now ─────────────────────────────────────────────────────────────────────────

    @Test
    fun `Stay for now stores one flag per tap, closes the sheet and fires nothing`() = runTest(dispatcher) {
        val scope = TestScope(dispatcher)
        val vm = DateEndViewModel(store, analytics, SavedStateHandle(), reread = {}, work = scope)
        vm.bind(date(), after)
        vm.openReport()
        vm.pick(EndOption.Uncomfortable)
        analytics.clear()
        vm.stay()
        scope.runCurrent()
        assertNull(vm.ui.value.route)
        assertEquals(1, store.flags)
        assertEquals(emptyList<String>(), analytics.names())
        vm.openReport()
        vm.pick(EndOption.Uncomfortable)
        vm.stay()
        scope.runCurrent()
        assertEquals(2, store.flags)
        assertEquals(0, store.calls.size)
    }

    @Test
    fun `Stay for now does nothing off L`() = runTest(dispatcher) {
        val vm = vm()
        vm.openReport()
        vm.stay()
        assertEquals(EndRoute.Report, vm.ui.value.route)
        assertEquals(0, store.flags)
    }

    // ── nothing else fires ───────────────────────────────────────────────────────────────────

    @Test
    fun `Cancel, the scrim and Back fire nothing but the opens`() = runTest(dispatcher) {
        val vm = vm(now = late)
        vm.openWrap()
        vm.close()
        vm.openReport()
        vm.back()
        assertEquals(listOf("wrapup_opened", "problem_report_opened"), analytics.names())
    }

    // ── process death ────────────────────────────────────────────────────────────────────────

    @Test
    fun `the sheet and its step survive process death and are re-validated by the first read`() = runTest(dispatcher) {
        val saved = SavedStateHandle()
        val a = vm(saved = saved, now = late)
        a.toNoShowConfirm()
        val b = fresh(saved.copy())
        assertEquals(EndRoute.Wrap, b.ui.value.route)
        assertEquals(EndStep.NoShow, b.ui.value.step)
        // The read arrives before meet + 10 (the meet time moved): G goes back to the guide.
        b.bind(date(meetAt = late), late)
        assertEquals(EndStep.Guide, b.ui.value.step)
    }

    @Test
    fun `a restored K whose I'm here landed meanwhile is the menu, and a restored step outside its route is the menu`() = runTest(dispatcher) {
        val saved = SavedStateHandle()
        val a = vm(checkedIn = false, now = before, saved = saved)
        a.openReport()
        a.pick(EndOption.NoShow)
        val b = fresh(saved.copy())
        assertEquals(EndStep.First, b.ui.value.step)
        b.bind(date(checkedIn = true), before)
        assertEquals(EndStep.Menu, b.ui.value.step)

        val odd = SavedStateHandle(mapOf("route" to "Wrap", "step" to "Uncomfortable", "date_id" to "d1"))
        val c = fresh(odd)
        c.bind(date(), after)
        assertEquals(EndStep.Menu, c.ui.value.step)
    }

    @Test
    fun `a sheet restored for another date is dropped, and a closed sheet saves nothing`() = runTest(dispatcher) {
        val saved = SavedStateHandle()
        val a = vm(saved = saved)
        a.openWrap()
        val b = fresh(saved.copy())
        b.bind(date(id = "other"), after)
        assertNull(b.ui.value.route)
        a.close()
        assertNull(saved.get<String>("route"))
    }

    @Test
    fun `the partner ending the date closes the sheet and its saved state, nothing reported`() = runTest(dispatcher) {
        val saved = SavedStateHandle()
        val vm = vm(saved = saved)
        vm.openWrap()
        analytics.clear()
        vm.discardForPartnerEnd()
        assertNull(vm.ui.value.route)
        assertNull(fresh(saved.copy()).ui.value.route)
        assertEquals(emptyList<String>(), analytics.names())
    }
}
