/*
 * ChangePickerViewModelTest.kt
 * ShowUp · the time picker's selection and sending (SHOWUP-196, Date 05 A and K)
 *
 * The clock, the id source and the store are injected, so a retry's id is read off the recorded request.
 */
package com.showup.change

import com.showup.designsystem.ShowUpRecord

import androidx.lifecycle.SavedStateHandle
import com.showup.analytics.RecordingAnalytics
import com.showup.api.CallFailure
import com.showup.api.Outcome
import com.showup.date.ActiveDate
import com.showup.date.DateMatch
import com.showup.date.DatePlace
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.resetMain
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
import java.time.ZoneId

class FakeChangeStore : ChangeStore {
    val suggests = mutableListOf<SuggestRequest>()
    var suggest: SuggestResult = SuggestResult.Sent(sampleSuggestion())
    val agrees = mutableListOf<Triple<String, String, AgreeSurface>>()
    var agree: AnswerResult = AnswerResult.Done(sampleSuggestion())
    val keeps = mutableListOf<Pair<String, String>>()
    var keep: AnswerResult = AnswerResult.Done(sampleSuggestion())

    /** What GET suggestions returns; the thread tests change it between reads, as the server would. */
    var suggestionList: Outcome<List<ChangeSuggestion>> = Outcome.Ok(emptyList())
    var suggestionReads = 0

    /** While set, an agree or a keep waits on it: the request is on its way. */
    var agreeGate: kotlinx.coroutines.CompletableDeferred<Unit>? = null

    override suspend fun suggest(dateId: String, request: SuggestRequest): SuggestResult {
        suggests += request
        return suggest
    }

    override suspend fun agree(dateId: String, suggestionId: String, surface: AgreeSurface): AnswerResult {
        agrees += Triple(dateId, suggestionId, surface)
        agreeGate?.await()
        return agree
    }

    override suspend fun keep(dateId: String, suggestionId: String): AnswerResult {
        keeps += dateId to suggestionId
        agreeGate?.await()
        return keep
    }

    override suspend fun suggestions(dateId: String): Outcome<List<ChangeSuggestion>> {
        suggestionReads++
        return suggestionList
    }
}

fun sampleSuggestion() = ChangeSuggestion(
    id = "s1", kind = ChangeKind.Time, byYou = true, time = Instant.parse("2026-11-17T18:30:00Z"), place = null,
    wasTime = Instant.parse("2026-11-17T18:00:00Z"), wasPlaceName = null,
    deadline = Instant.parse("2026-11-17T17:30:00Z"), createdAt = Instant.parse("2026-11-17T15:00:00Z"),
)

@OptIn(ExperimentalCoroutinesApi::class)
class ChangePickerViewModelTest {
    private val dispatcher = StandardTestDispatcher()
    private val meet = Instant.parse("2026-11-17T18:00:00Z")
    private val now = Instant.parse("2026-11-17T15:00:00Z")
    private val slot = Instant.parse("2026-11-17T18:30:00Z")
    private val analytics = RecordingAnalytics()
    private val store = FakeChangeStore()
    private var ids = 0

    private fun date() = ActiveDate(
        id = "d1", meetAt = meet, meetDay = "today", unlockAt = meet.minusSeconds(5400), coordinateOpen = false,
        place = DatePlace("Cafe Krone", "Oranienstrasse 42, Kreuzberg"),
        match = DateMatch("u2", "Leonie", 28, "Neukölln", 1, null, ShowUpRecord(4, 5)),
        motivationYou = "long_term", motivationThem = "long_term",
        sharedVibes = emptyList(), sharedInterests = emptyList(), unread = null, chatTutorialSeen = false,
        change = DateChange(
            slots = listOf(slot, slot.plusSeconds(900)), timeWas = null, pending = emptyList(),
        ),
        changeAllowed = true,
    )

    private fun vm(entry: ChangeEntry = ChangeEntry.CoordinateTile, saved: SavedStateHandle = SavedStateHandle(), answersId: String? = null) = ChangePickerViewModel(
        entry = entry, store = store, analytics = analytics, clock = { now },
        newId = { "id-${++ids}" }, zone = { ZoneId.of("Europe/Berlin") }, saved = saved, answersId = answersId,
    )

    @Before
    fun setUp() = Dispatchers.setMain(dispatcher)

    @After
    fun tearDown() = Dispatchers.resetMain()

    // ── opening ─────────────────────────────────────────────────────────────

    @Test
    fun `opening reports change_picker_opened once, with the entry and the minutes to the start`() = runTest(dispatcher) {
        val vm = vm(ChangeEntry.CounterCard)
        vm.open(date())
        vm.open(date())
        advanceUntilIdle()
        assertEquals(listOf("change_picker_opened"), analytics.names())
        val p = analytics.of("change_picker_opened").single().properties
        assertEquals("d1", p["date_id"])
        assertEquals("time", p["kind"])
        assertEquals("counter_card", p["entry"])
        assertEquals(180, p["minutes_before_start"])
    }

    // ── selection ───────────────────────────────────────────────────────────

    @Test
    fun `a slot is selected, and another replaces it`() = runTest(dispatcher) {
        val t = vm()
        t.open(date())
        t.selectSlot(slot)
        assertEquals(slot, t.ui.value.slot)
        t.selectSlot(slot.plusSeconds(900))
        assertEquals(slot.plusSeconds(900), t.ui.value.slot)
    }

    // ── sending ─────────────────────────────────────────────────────────────

    @Test
    fun `Suggest with nothing selected sends nothing`() = runTest(dispatcher) {
        val vm = vm()
        vm.open(date())
        vm.suggest()
        advanceUntilIdle()
        assertTrue(store.suggests.isEmpty())
    }

    @Test
    fun `a suggested time goes with the entry, a fresh id and the zone, and on success the picker is done`() = runTest(dispatcher) {
        val vm = vm(ChangeEntry.ChatChip)
        vm.open(date())
        vm.selectSlot(slot)
        vm.suggest()
        assertTrue("both buttons are inert while it is in flight", vm.ui.value.sending)
        advanceUntilIdle()
        val sent = store.suggests.single()
        assertEquals(SuggestRequest(slot, ChangeEntry.ChatChip, "id-1", "Europe/Berlin"), sent)
        assertTrue(vm.ui.value.done)
        assertFalse(vm.ui.value.sending)
        assertEquals("a successful send fires nothing client-side", listOf("change_picker_opened"), analytics.names())
    }

    @Test
    fun `a failed send is K -- the picker stays open with the selection, and nothing is done`() = runTest(dispatcher) {
        store.suggest = SuggestResult.Failed(CallFailure.Network)
        val vm = vm()
        vm.open(date())
        vm.selectSlot(slot)
        vm.suggest()
        advanceUntilIdle()
        val ui = vm.ui.value
        assertTrue(ui.sendFailed)
        assertFalse(ui.sending)
        assertFalse(ui.done)
        assertEquals(slot, ui.slot)
    }

    @Test
    fun `the retry reuses the same clientId, and a different value gets a new one`() = runTest(dispatcher) {
        store.suggest = SuggestResult.Failed(CallFailure.Network)
        val vm = vm()
        vm.open(date())
        vm.selectSlot(slot)
        vm.suggest()
        advanceUntilIdle()
        vm.suggest()
        advanceUntilIdle()
        assertEquals(listOf("id-1", "id-1"), store.suggests.map { it.clientId })

        vm.selectSlot(slot.plusSeconds(900))
        vm.suggest()
        advanceUntilIdle()
        assertEquals("id-2", store.suggests.last().clientId)

        store.suggest = SuggestResult.Sent(sampleSuggestion())
        vm.suggest()
        advanceUntilIdle()
        assertEquals("id-2", store.suggests.last().clientId)
        assertTrue(vm.ui.value.done)
    }

    @Test
    fun `a second tap while it is in flight sends nothing more`() = runTest(dispatcher) {
        val vm = vm()
        vm.open(date())
        vm.selectSlot(slot)
        vm.suggest()
        vm.suggest()
        advanceUntilIdle()
        assertEquals(1, store.suggests.size)
    }

    @Test
    fun `Suggest another sends which suggestion it answers, on the retry too`() = runTest(dispatcher) {
        store.suggest = SuggestResult.Failed(CallFailure.Network)
        val vm = vm(ChangeEntry.CounterThread, answersId = "s9")
        vm.open(date())
        vm.selectSlot(slot)
        repeat(2) { vm.suggest(); advanceUntilIdle() }
        assertEquals(listOf("s9", "s9"), store.suggests.map { it.answersId })
    }

    // ── 409, 503 ────────────────────────────────────────────────────────────

    @Test
    fun `a 409 is not K -- the picker is stale, nothing is shown as failed, and no event fires`() = runTest(dispatcher) {
        store.suggest = SuggestResult.Stale
        val vm = vm()
        vm.open(date())
        vm.selectSlot(slot)
        vm.suggest()
        advanceUntilIdle()
        val ui = vm.ui.value
        assertTrue("the host closes the picker and reads the date again", ui.stale)
        assertFalse("no K", ui.sendFailed)
        assertFalse(ui.sending)
        assertFalse(ui.done)
        assertEquals(listOf("change_picker_opened"), analytics.names())
        vm.cancel()
        assertTrue("a stale picker is not dismissed", analytics.of("change_picker_dismissed").isEmpty())
    }

    @Test
    fun `a 503 stays K, with the selection kept and the same clientId on the retry`() = runTest(dispatcher) {
        store.suggest = SuggestResult.Failed(CallFailure.Server)
        val vm = vm()
        vm.open(date())
        vm.selectSlot(slot)
        vm.suggest()
        advanceUntilIdle()
        assertTrue(vm.ui.value.sendFailed)
        assertFalse(vm.ui.value.stale)
        assertEquals(slot, vm.ui.value.slot)
        vm.suggest()
        advanceUntilIdle()
        assertEquals(listOf("id-1", "id-1"), store.suggests.map { it.clientId })
    }

    // ── process death ───────────────────────────────────────────────────────

    @Test
    fun `a selected slot and the retry's id come back from the saved state`() = runTest(dispatcher) {
        store.suggest = SuggestResult.Failed(CallFailure.Network)
        val handle = SavedStateHandle()
        val first = vm(saved = handle)
        first.open(date())
        first.selectSlot(slot)
        first.suggest()
        advanceUntilIdle()

        // The process dies: a new model over the same saved state.
        val restored = vm(saved = handle)
        assertEquals(slot, restored.ui.value.slot)
        restored.open(date())
        restored.suggest()
        advanceUntilIdle()
        assertEquals("the retry is the same send", listOf("id-1", "id-1"), store.suggests.map { it.clientId })
    }

    @Test
    fun `a restored slot that the server no longer offers is dropped, one still offered is kept`() = runTest(dispatcher) {
        val handle = SavedStateHandle()
        val first = vm(saved = handle)
        first.open(date())
        first.selectSlot(slot.plusSeconds(900))

        val kept = vm(saved = handle)
        assertEquals(slot.plusSeconds(900), kept.ui.value.slot)
        kept.open(date())
        assertEquals("still offered: kept", slot.plusSeconds(900), kept.ui.value.slot)

        // The slot list moved on while the process was gone.
        val moved = date().let { it.copy(change = it.change!!.copy(slots = listOf(slot))) }
        val dropped = vm(saved = handle)
        dropped.open(moved)
        assertNull("not offered: dropped, the primary reads Pick a time", dropped.ui.value.slot)
        assertFalse(dropped.ui.value.hasSelection)
        // And it stays dropped for the next restore.
        assertNull(vm(saved = handle).ui.value.slot)
    }

    // ── cancel ──────────────────────────────────────────────────────────────

    @Test
    fun `Cancel or back reports change_picker_dismissed with whether anything was selected, and sends nothing`() = runTest(dispatcher) {
        val empty = vm(ChangeEntry.ChatChip)
        empty.open(date())
        empty.cancel()
        val p = analytics.of("change_picker_dismissed").single().properties
        assertEquals("d1", p["date_id"])
        assertEquals("time", p["kind"])
        assertEquals("chat_chip", p["entry"])
        assertEquals(false, p["had_selection"])
        assertTrue(empty.ui.value.closed)

        val chosen = vm()
        chosen.open(date())
        chosen.selectSlot(slot)
        chosen.cancel()
        assertEquals(true, analytics.of("change_picker_dismissed").last().properties["had_selection"])
        assertTrue(store.suggests.isEmpty())
    }

    @Test
    fun `Cancel while a send is in flight is ignored`() = runTest(dispatcher) {
        val vm = vm()
        vm.open(date())
        vm.selectSlot(slot)
        vm.suggest()
        vm.cancel()
        assertFalse(vm.ui.value.closed)
        assertTrue(analytics.of("change_picker_dismissed").isEmpty())
    }
}
