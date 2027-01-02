/*
 * DateViewModelTest.kt
 * ShowUp · the Date screen's loading, unlock and tracking (SHOWUP-193)
 *
 * The clock is injected, so "A → B at meet − 1:30 with the screen open" is a step of the clock and
 * not a wait. Tracking is asserted against the registry's exact payloads.
 */
package com.showup.date

import com.showup.designsystem.ShowUpRecord

import com.showup.imhere.hereAt
import com.showup.chat.ChatReason
import com.showup.analytics.RecordingAnalytics
import com.showup.api.CallFailure
import com.showup.api.Outcome
import com.showup.designsystem.Motion
import com.showup.profile.ProfileScreen
import com.showup.search.SearchProfile
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.advanceTimeBy
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.test.setMain
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import java.time.Instant
import java.time.ZoneId

@OptIn(ExperimentalCoroutinesApi::class)
class DateViewModelTest {
    private val dispatcher = StandardTestDispatcher()
    private val meet = Instant.parse("2026-11-03T18:00:00Z")
    private val unlock = Instant.parse("2026-11-03T16:30:00Z")
    private var now = Instant.parse("2026-11-03T15:00:00Z") // 3 h before: state A
    private val analytics = RecordingAnalytics()
    private val store = FakeDateStore()

    private fun date(unread: DateUnread? = null, checkedIn: Boolean = false, arrival: Instant? = null) = ActiveDate(
        id = "d1", meetAt = meet, meetDay = "today", unlockAt = unlock, coordinateOpen = false,
        place = DatePlace("Cafe Krone", "Oranienstrasse 42, Kreuzberg"),
        match = DateMatch("u2", "Leonie", 28, "Neukölln", 1, null, ShowUpRecord(4, 5)),
        motivationYou = "long_term", motivationThem = "long_term",
        sharedVibes = emptyList(), sharedInterests = emptyList(), unread = unread, chatTutorialSeen = false,
        imHere = hereAt(meet, you = checkedIn, partnerAt = arrival),
    )

    private fun vm() = DateViewModel(store, analytics, clock = { now }, zone = { ZoneId.of("Europe/Berlin") })

    @Before
    fun setUp() = Dispatchers.setMain(dispatcher)

    @After
    fun tearDown() = Dispatchers.resetMain()

    // ── Date 11 E (SHOWUP-215) ───────────────────────────────────────────────────────────────

    private val calloffs = com.showup.chat.FakeCallOffStore()
    private fun callOffVm() = DateViewModel(store, analytics, clock = { now }, zone = { ZoneId.of("Europe/Berlin") }, callOffs = calloffs)
    private fun received() = date().copy(callOff = CallOff(Instant.parse("2026-11-03T14:50:00Z"), meet))

    @Test
    fun `a failed answer shows the send error, and the retry sends the same answer again`() = runTest(dispatcher) {
        val vm = callOffVm()
        vm.seed(received())
        calloffs.result = com.showup.date.calloff.CallOffResult.Failed(CallFailure.Network)
        vm.answerCallOff(com.showup.date.calloff.CallOffAnswerKind.Agree)
        advanceUntilIdle()
        assertTrue(vm.state.value.callOffFailed)
        assertFalse(vm.state.value.callOffSending)
        calloffs.result = com.showup.date.calloff.CallOffResult.Ended(EndedOutcome("d1", "Leonie", false, reason = OutcomeReason.CalledOff))
        store.read = Outcome.Ok(DateRead.Ended(EndedOutcome("d1", "Leonie", false, reason = OutcomeReason.CalledOff)))
        vm.retryCallOff()
        advanceUntilIdle()
        assertEquals(listOf("answer:agree:date_screen", "answer:agree:date_screen"), calloffs.calls)
        assertFalse(vm.state.value.callOffFailed)
        assertEquals(OutcomeReason.CalledOff, vm.state.value.ended?.reason)
    }

    @Test
    fun `a date found after an older end replaces that end, so its outcome never covers the new date`() = runTest(dispatcher) {
        val vm = callOffVm()
        store.read = Outcome.Ok(DateRead.Ended(EndedOutcome("d0", "Mia", false)))
        vm.foreground()
        advanceUntilIdle()
        assertEquals("d0", vm.state.value.ended?.dateId)
        vm.seed(date())
        assertEquals(null, vm.state.value.ended)
    }

    @Test
    fun `a refusal re-reads with no error, and Keep turns the card to I at once`() = runTest(dispatcher) {
        val vm = callOffVm()
        vm.seed(received())
        calloffs.result = com.showup.date.calloff.CallOffResult.Refused("call_off_answered")
        store.read = Outcome.Ok(DateRead.Active(received().copy(callOff = CallOff(Instant.EPOCH, meet, status = CallOffStatus.Kept))))
        vm.answerCallOff(com.showup.date.calloff.CallOffAnswerKind.Keep)
        advanceUntilIdle()
        assertFalse(vm.state.value.callOffFailed)
        assertEquals(CallOffStatus.Kept, vm.state.value.date?.callOff?.status)
        assertEquals(1, store.reads)
    }

    @Test
    fun `a late poll cannot bring Cancel my date back after a suggestion`() = runTest(dispatcher) {
        val vm = vm()
        val old = CompletableDeferred<Outcome<DateRead>>()
        store.nextRead = old
        vm.arrived(referrer = null)
        advanceUntilIdle()
        store.read = Outcome.Ok(DateRead.Active(date().copy(cancelLinkGone = CancelLinkGone.SuggestedTime)))
        vm.foreground()
        advanceUntilIdle()
        assertEquals(CancelLinkGone.SuggestedTime, vm.state.value.date?.cancelLinkGone)
        old.complete(Outcome.Ok(DateRead.Active(date())))
        advanceUntilIdle()
        assertEquals(CancelLinkGone.SuggestedTime, vm.state.value.date?.cancelLinkGone)
        assertEquals(1, analytics.of("date_screen_viewed").size)
    }

    @Test
    fun `a new seed supersedes a delayed visit and lets the next visit load`() = runTest(dispatcher) {
        val vm = vm()
        val old = CompletableDeferred<Outcome<DateRead>>()
        store.nextRead = old
        vm.arrived(referrer = null)
        advanceUntilIdle()
        val current = date().copy(cancelLinkGone = CancelLinkGone.CantMakeIt)
        vm.seed(current)
        old.complete(Outcome.Ok(DateRead.None))
        advanceUntilIdle()
        assertFalse(vm.state.value.left)
        store.read = Outcome.Ok(DateRead.Active(current))
        vm.arrived(referrer = null)
        advanceUntilIdle()
        assertEquals(2, store.reads)
        assertEquals(1, analytics.of("date_screen_viewed").size)
    }

    @Test
    fun `the chat's newer date is held for the picker, an older read in flight does not undo it, and another date is not taken`() = runTest(dispatcher) {
        val vm = vm()
        vm.seed(date())
        val old = CompletableDeferred<Outcome<DateRead>>()
        store.nextRead = old
        vm.foreground()
        advanceUntilIdle()
        val moved = date().copy(meetAt = date().meetAt.plusSeconds(1800))
        vm.hold(moved)
        old.complete(Outcome.Ok(DateRead.Active(date())))
        advanceUntilIdle()
        assertEquals(moved.meetAt, vm.state.value.date?.meetAt)
        vm.hold(date().copy(id = "other"))
        assertEquals(moved.id, vm.state.value.date?.id)
    }

    @Test
    fun `an old active date cannot reopen after a newer read says it ended`() = runTest(dispatcher) {
        val vm = vm()
        vm.seed(date())
        val old = CompletableDeferred<Outcome<DateRead>>()
        store.nextRead = old
        vm.foreground()
        advanceUntilIdle()
        store.read = Outcome.Ok(DateRead.None)
        vm.foreground()
        advanceUntilIdle()
        old.complete(Outcome.Ok(DateRead.Active(date())))
        advanceUntilIdle()
        assertTrue(vm.state.value.left)
    }

    @Test
    fun `a visit in state A fires screen_viewed and date_screen_viewed once, with the registry's payloads`() = runTest(dispatcher) {
        store.read = Outcome.Ok(DateRead.Active(date()))
        val vm = vm()
        vm.arrived(referrer = null)
        advanceUntilIdle()

        assertEquals(listOf("screen_viewed", "date_screen_viewed"), analytics.names())
        val view = analytics.of("screen_viewed").single().properties
        assertEquals("date_screen", view["screen_id"])
        assertEquals("Date - Date screen", view["screen_name"])
        assertEquals("", view["referrer_screen_id"])
        val state = analytics.of("date_screen_viewed").single().properties
        assertEquals("d1", state["date_id"])
        assertEquals("locked", state["state"])
        assertEquals(false, state["has_unread"])
        assertEquals(false, state["checked_in"])
        assertEquals(180, state["minutes_before_start"])
        assertEquals(DateState.Locked, vm.state.value.state)
    }

    @Test
    fun `being confirmed by the other person counts as checked in on date_screen_viewed`() = runTest(dispatcher) {
        // "{name} is here" confirmation (the `partner` method) stores the viewer's own I'm here: `youHere` is true.
        store.read = Outcome.Ok(DateRead.Active(date().copy(imHere = hereAt(meet, you = true, met = true))))
        val vm = vm()
        vm.arrived(referrer = null)
        advanceUntilIdle()
        assertEquals(true, analytics.of("date_screen_viewed").single().properties["checked_in"])
    }

    @Test
    fun `back from the match's profile or the chat, the screen before is that one, not the one before the Date screen`() = runTest(dispatcher) {
        store.read = Outcome.Ok(DateRead.Active(date()))
        val vm = vm()
        // The host only knows the flow screen the Date screen was reached from.
        val flowBefore = ProfileScreen.CheckinSearchUnavailable
        vm.arrived(referrer = flowBefore)
        advanceUntilIdle()
        for (pushed in listOf(ProfileScreen.SearchProfile, ProfileScreen.DateChatTutorial, ProfileScreen.DateChat)) {
            vm.leftFor(pushed)
            vm.arrived(referrer = flowBefore)
            advanceUntilIdle()
            assertEquals(pushed.screenId, analytics.of("screen_viewed").last().properties["referrer_screen_id"])
        }
        // Spent once used: a later arrival names what the host says.
        vm.arrived(referrer = flowBefore)
        advanceUntilIdle()
        assertEquals(flowBefore.screenId, analytics.of("screen_viewed").last().properties["referrer_screen_id"])
    }

    @Test
    fun `a visit in C reports available with has_unread, and the referrer`() = runTest(dispatcher) {
        now = unlock.plusSeconds(60)
        store.read = Outcome.Ok(DateRead.Active(date(unread = DateUnread(1, ChatReason.RunningLate, "Late!", now))))
        val vm = vm()
        vm.arrived(referrer = ProfileScreen.SearchProfile)
        advanceUntilIdle()

        assertEquals("search_profile", analytics.of("screen_viewed").single().properties["referrer_screen_id"])
        val state = analytics.of("date_screen_viewed").single().properties
        assertEquals("available", state["state"])
        assertEquals(true, state["has_unread"])
        assertEquals(89, state["minutes_before_start"])
        assertEquals(DateState.Unread, vm.state.value.state)
    }

    @Test
    fun `the unlock happens in place as the clock passes meet minus 1h30, with no event`() = runTest(dispatcher) {
        store.read = Outcome.Ok(DateRead.Active(date()))
        val vm = vm()
        vm.arrived(referrer = null)
        advanceUntilIdle()
        analytics.clear()

        now = unlock.minusSeconds(1)
        vm.tick()
        assertEquals(DateState.Locked, vm.state.value.state)
        now = unlock
        vm.tick()
        assertEquals(DateState.Available, vm.state.value.state)
        assertEquals(emptyList<String>(), analytics.names())
    }

    @Test
    fun `foreground after the unlock shows B without a visit event`() = runTest(dispatcher) {
        store.read = Outcome.Ok(DateRead.Active(date()))
        val vm = vm()
        vm.arrived(referrer = null)
        advanceUntilIdle()
        analytics.clear()

        now = unlock.plusSeconds(600)
        vm.foreground()
        advanceUntilIdle()
        assertEquals(DateState.Available, vm.state.value.state)
        assertEquals(emptyList<String>(), analytics.names())
        assertEquals(2, store.reads)
    }

    @Test
    fun `a visit that starts before the read lands reports once, when it lands`() = runTest(dispatcher) {
        store.read = Outcome.Ok(DateRead.Active(date()))
        val vm = vm()
        vm.arrived(referrer = null)
        vm.arrived(referrer = null)
        advanceUntilIdle()
        assertEquals(1, analytics.of("date_screen_viewed").size)
    }

    @Test
    fun `a date ended in the chat shows its outcome instead of leaving, the date kept for its face`() = runTest(dispatcher) {
        store.read = Outcome.Ok(DateRead.Active(date()))
        val vm = vm()
        vm.arrived(referrer = null)
        advanceUntilIdle()
        store.read = Outcome.Ok(DateRead.Ended(EndedOutcome("d1", "Leonie", endedByYou = false)))
        vm.foreground()
        advanceUntilIdle()
        assertEquals(EndedOutcome("d1", "Leonie", endedByYou = false), vm.state.value.ended)
        assertFalse(vm.state.value.left)
        assertEquals("the match's photo stays for the outcome screen", date(), vm.state.value.date)
    }

    @Test
    fun `once the outcome has been seen, no date is held and the tabs unlock`() = runTest(dispatcher) {
        store.read = Outcome.Ok(DateRead.Ended(EndedOutcome("d1", "Leonie", endedByYou = true)))
        val vm = vm()
        vm.arrived(referrer = null)
        advanceUntilIdle()
        vm.outcomeShown()
        assertEquals(null, vm.state.value.ended)
        assertEquals(null, vm.state.value.date)
    }

    @Test
    fun `while on screen the date is read again every 15 s, and not once it is off screen`() = runTest(dispatcher) {
        store.read = Outcome.Ok(DateRead.Active(date()))
        val vm = vm()
        vm.arrived(referrer = null)
        advanceTimeBy(1)
        val reads = store.reads
        vm.onScreen(true)
        advanceTimeBy(15_001)
        assertTrue("re-read within 15 s", store.reads >= reads + 1)
        vm.onScreen(false)
        val after = store.reads
        advanceTimeBy(60_000)
        assertEquals(after, store.reads)
    }

    @Test
    fun `Open the chat marks the held date's tutorial as seen at once`() = runTest(dispatcher) {
        store.read = Outcome.Ok(DateRead.Active(date()))
        val vm = vm()
        vm.arrived(referrer = null)
        advanceUntilIdle()
        vm.chatTutorialSeen()
        assertEquals(true, vm.state.value.date?.chatTutorialSeen)
    }

    @Test
    fun `a change tile fires action_chip_used on the coordinate card, never a quick action`() = runTest(dispatcher) {
        store.read = Outcome.Ok(DateRead.Active(date()))
        val vm = vm()
        vm.arrived(referrer = null)
        advanceUntilIdle()
        analytics.clear()
        vm.changeTile(ChatReason.ChangeTime)
        val used = analytics.of("action_chip_used").single().properties
        assertEquals("d1", used["date_id"])
        assertEquals("change_time", used["reason"])
        assertEquals("coordinate_card", used["surface"])
        assertEquals(180, used["minutes_before_start"])
        assertTrue(analytics.of("date_quick_action_tapped").isEmpty())
    }

    @Test
    fun `no date on a re-read leaves the screen`() = runTest(dispatcher) {
        store.read = Outcome.Ok(DateRead.Active(date()))
        val vm = vm()
        vm.arrived(referrer = null)
        advanceUntilIdle()
        store.read = Outcome.Ok(DateRead.None)
        vm.foreground()
        advanceUntilIdle()
        assertTrue(vm.state.value.left)
    }

    @Test
    fun `a failed re-read keeps the date on screen`() = runTest(dispatcher) {
        store.read = Outcome.Ok(DateRead.Active(date()))
        val vm = vm()
        vm.arrived(referrer = null)
        advanceUntilIdle()
        store.read = Outcome.Failed(CallFailure.Network)
        vm.foreground()
        advanceUntilIdle()
        assertEquals("d1", vm.state.value.date?.id)
        assertFalse(vm.state.value.left)
    }

    @Test
    fun `a failed re-read while the date is on screen leaves no failure to show once the date goes`() = runTest(dispatcher) {
        store.read = Outcome.Ok(DateRead.Active(date()))
        val vm = vm()
        vm.arrived(referrer = null)
        advanceUntilIdle()
        store.read = Outcome.Failed(CallFailure.Network)
        vm.foreground()
        advanceUntilIdle()
        // The screen showed the date throughout: "Couldn't load your date" is for a screen with nothing.
        assertEquals(null, vm.state.value.failed)
        vm.outcomeShown()
        assertEquals(null, vm.state.value.failed)
    }

    @Test
    fun `each quick action reports its section 38 value, and ride is never one`() = runTest(dispatcher) {
        store.read = Outcome.Ok(DateRead.Active(date()))
        val vm = vm()
        vm.arrived(referrer = null)
        advanceUntilIdle()
        analytics.clear()

        QuickAction.entries.forEach(vm::quickAction)
        val sent = analytics.of("date_quick_action_tapped").map { it.properties }
        assertEquals(listOf("directions", "share", "calendar", "copy_address"), sent.map { it["action"] })
        assertTrue(sent.all { it["date_id"] == "d1" && it["minutes_before_start"] == 180 })
        assertFalse(QuickAction.entries.any { it.wire == "ride" })
    }

    @Test
    fun `Copied shows for 1600 ms`() = runTest(dispatcher) {
        store.read = Outcome.Ok(DateRead.Active(date()))
        val vm = vm()
        vm.copied()
        assertTrue(vm.state.value.copied)
        advanceTimeBy(Motion.COPIED - 1L)
        assertTrue(vm.state.value.copied)
        advanceTimeBy(2L)
        assertFalse(vm.state.value.copied)
        assertEquals(1600, Motion.COPIED)
    }

    @Test
    fun `a date seeded from the launch read draws at once, and the visit reports from the re-read`() = runTest(dispatcher) {
        store.read = Outcome.Ok(DateRead.Active(date()))
        val vm = vm()
        vm.seed(date())
        assertEquals(date(), vm.state.value.date)
        assertFalse(vm.state.value.loading)
        assertTrue("seeding reports nothing", analytics.names().isEmpty())
        vm.arrived(referrer = null)
        advanceUntilIdle()
        assertEquals(listOf("screen_viewed", "date_screen_viewed"), analytics.names())
    }

    @Test
    fun `a new arrival after the date went away does not leave before its read lands`() = runTest(dispatcher) {
        store.read = Outcome.Ok(DateRead.Active(date()))
        val vm = vm()
        vm.arrived(referrer = null)
        advanceUntilIdle()
        store.read = Outcome.Ok(DateRead.None)
        vm.foreground()
        advanceUntilIdle()
        assertTrue(vm.state.value.left)
        // A second date in the same process (or End test date, then a new one): the screen arrives
        // with the old `left` -- the host's leave rule must not see it before the new read.
        store.read = Outcome.Ok(DateRead.Active(date().copy(id = "d2")))
        vm.arrived(referrer = null)
        assertFalse("whether the date is gone is the read's to say", vm.state.value.left)
        advanceUntilIdle()
        assertEquals("d2", vm.state.value.date?.id)
    }

    @Test
    fun `seeding a new date replaces a stale one and clears a leave`() = runTest(dispatcher) {
        store.read = Outcome.Ok(DateRead.Active(date()))
        val vm = vm()
        vm.arrived(referrer = null)
        advanceUntilIdle()
        store.read = Outcome.Ok(DateRead.None)
        vm.foreground()
        advanceUntilIdle()
        vm.seed(date().copy(id = "d2"))
        assertEquals("d2", vm.state.value.date?.id)
        assertFalse(vm.state.value.left)
    }

    @Test
    fun `a new date read after one went away is shown, not left`() = runTest(dispatcher) {
        store.read = Outcome.Ok(DateRead.None)
        val vm = vm()
        vm.arrived(referrer = null)
        advanceUntilIdle()
        assertTrue(vm.state.value.left)
        store.read = Outcome.Ok(DateRead.Active(date()))
        vm.foreground()
        advanceUntilIdle()
        assertFalse(vm.state.value.left)
        assertEquals(date(), vm.state.value.date)
    }

    @Test
    fun `a failed first read shows the failure, and Try again reads again and reports the visit`() = runTest(dispatcher) {
        store.read = Outcome.Failed(CallFailure.Network)
        val vm = vm()
        vm.arrived(referrer = null)
        advanceUntilIdle()
        assertEquals(CallFailure.Network, vm.state.value.failed)
        assertEquals(null, vm.state.value.date)
        assertTrue(analytics.names().isEmpty())

        store.read = Outcome.Ok(DateRead.Active(date()))
        val reads = store.reads
        vm.retry()
        assertTrue("loading again while it reads", vm.state.value.loading)
        // 9 Nov 2026: the message stays while it reloads, and a second tap does nothing.
        assertEquals(CallFailure.Network, vm.state.value.failed)
        vm.retry()
        advanceUntilIdle()
        assertEquals(reads + 1, store.reads)
        assertEquals(null, vm.state.value.failed)
        assertEquals(date(), vm.state.value.date)
        assertEquals(listOf("screen_viewed", "date_screen_viewed"), analytics.names())
    }

    @Test
    fun `a cleared I'm here card stays cleared this session until a newer one, while the fact stays in the date`() = runTest(dispatcher) {
        val first = Instant.parse("2026-11-03T17:50:00Z")
        store.read = Outcome.Ok(DateRead.Active(date(arrival = first)))
        val vm = vm()
        vm.arrived(referrer = null)
        advanceUntilIdle()
        assertEquals(first, vm.state.value.arrival)

        vm.arrivalSeen()
        assertEquals("cleared at once", null, vm.state.value.arrival)
        assertEquals("the fact itself stays", first, vm.state.value.date?.imHere?.partnerHereAt)
        advanceUntilIdle()
        assertEquals(listOf("d1"), store.seen)

        vm.foreground()
        advanceUntilIdle()
        assertEquals("the same I'm here does not come back", null, vm.state.value.arrival)

        val later = Instant.parse("2026-11-03T17:59:00Z")
        store.read = Outcome.Ok(DateRead.Active(date(arrival = later)))
        vm.foreground()
        advanceUntilIdle()
        assertEquals(later, vm.state.value.arrival)
    }

    @Test
    fun `a card cleared at the time the screen showed clears the read that catches up with it`() = runTest(dispatcher) {
        store.read = Outcome.Ok(DateRead.Active(date()))
        val vm = vm()
        vm.arrived(referrer = null)
        advanceUntilIdle()
        // The host's view knew of it first (a scan just stored it); this model's read has not caught up.
        val at = Instant.parse("2026-11-03T17:55:00Z")
        vm.arrivalSeen(at)
        store.read = Outcome.Ok(DateRead.Active(date(arrival = at)))
        vm.foreground()
        advanceUntilIdle()
        assertEquals(null, vm.state.value.arrival)
    }

    @Test
    fun `seeing a card that is not there tells nobody`() = runTest(dispatcher) {
        store.read = Outcome.Ok(DateRead.Active(date()))
        val vm = vm()
        vm.arrived(referrer = null)
        advanceUntilIdle()
        vm.arrivalSeen()
        advanceUntilIdle()
        assertEquals(emptyList<String>(), store.seen)
    }
}

/** Answers from fields the test sets; counts the reads. */
class FakeDateStore : DateStore {
    var nextRead: CompletableDeferred<Outcome<DateRead>>? = null
    var read: Outcome<DateRead> = Outcome.Ok(DateRead.None)
    var reads = 0
    var profile: Outcome<SearchProfile> = Outcome.Failed(CallFailure.Server)

    override suspend fun active(zone: String): Outcome<DateRead> {
        reads++
        nextRead?.let {
            nextRead = null
            return it.await()
        }
        return read
    }

    override suspend fun partnerProfile(zone: String): Outcome<SearchProfile> = profile
    override suspend fun createTestDate(minutes: Int) = Result.success(true)
    override suspend fun messageFromMatch(reason: ChatReason?, body: String) = Result.success(true)
    override suspend fun endTestDate() = Result.success(true)

    val seen = mutableListOf<String>()
    var partnerCheckIns = 0

    override suspend fun markArrivalSeen(dateId: String) {
        seen += dateId
    }

    override suspend fun partnerChecksIn(): Result<Boolean> {
        partnerCheckIns++
        return Result.success(true)
    }

    override suspend fun matchSuggests() = Result.success(true)
    override suspend fun matchKeeps() = Result.success(true)
    override suspend fun matchAgrees() = Result.success(true)
    override suspend fun expireSuggestions() = Result.success(true)
}
