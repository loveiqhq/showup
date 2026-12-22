/*
 * CancelViewModelTest.kt
 * ShowUp · Date 07's model: the sheet's open and its exits, the message, the picker over it, the cancel in flight, E and
 * its retry, the 409s, the landing and process death (SHOWUP-214)
 */
package com.showup.date.cancel

import com.showup.designsystem.ShowUpRecord

import androidx.lifecycle.SavedStateHandle
import com.showup.analytics.RecordingAnalytics
import com.showup.api.CallFailure
import com.showup.change.DateChange
import com.showup.date.ActiveDate
import com.showup.date.CancelLinkGone
import com.showup.date.CancelResult
import com.showup.date.CancelStore
import com.showup.date.DateMatch
import com.showup.date.DatePlace
import com.showup.date.EndedOutcome
import com.showup.date.OutcomeReason
import com.showup.imhere.hereAt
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

class FakeCancelStore : CancelStore {
    val calls = mutableListOf<Pair<String, String>>()
    val answers = mutableListOf<CancelResult>()
    var holdMs = 0L

    override suspend fun cancel(dateId: String, message: String): CancelResult {
        calls += dateId to message
        if (holdMs > 0) delay(holdMs)
        return if (answers.isEmpty()) CancelResult.Cancelled(outcome()) else answers.removeAt(0)
    }

    companion object {
        fun outcome() = EndedOutcome("d1", "Leonie", endedByYou = true, reason = OutcomeReason.Cancelled)
    }
}

@OptIn(ExperimentalCoroutinesApi::class)
class CancelViewModelTest {
    private val dispatcher = StandardTestDispatcher()
    private val meet = Instant.parse("2026-11-21T18:00:00Z")
    private val early = meet.minusSeconds(3 * 3600)
    private val cutoff = meet.minusSeconds(45 * 60)
    private val analytics = RecordingAnalytics()
    private val store = FakeCancelStore()
    private var rereads = 0
    private val note = "I'm so sorry, something came up tonight."

    private fun change(allowed: Boolean = true, slots: List<Instant> = listOf(meet.plusSeconds(900))) = DateChange(
        cutoffAt = cutoff, allowed = allowed, slots = slots, timeWas = null, placeWas = null, pending = emptyList(),
    )

    private fun date(
        id: String = "d1",
        checkedIn: Boolean = false,
        endsEnabled: Boolean = true,
        chatOpen: Boolean = false,
        change: DateChange? = change(),
        gone: CancelLinkGone? = null,
    ) = ActiveDate(
        id = id, meetAt = meet, meetDay = "today", unlockAt = meet.minusSeconds(90 * 60), coordinateOpen = chatOpen,
        place = DatePlace("Cafe Krone", null),
        match = DateMatch("u2", "Leonie", 28, null, 1, null, ShowUpRecord(4, 5)),
        motivationYou = null, motivationThem = null, sharedVibes = emptyList(), sharedInterests = emptyList(),
        unread = null, chatTutorialSeen = true, endsEnabled = endsEnabled, imHere = hereAt(meet, you = checkedIn),
        change = change, cancelLinkGone = gone,
    )

    private fun SavedStateHandle.copy() = SavedStateHandle(keys().associateWith { get<Any>(it) })

    private fun fresh(saved: SavedStateHandle = SavedStateHandle()) =
        CancelViewModel(store, analytics, saved, reread = { rereads++ })

    private fun TestScope.vm(
        date: ActiveDate = date(),
        now: Instant = early,
        saved: SavedStateHandle = SavedStateHandle(),
    ): CancelViewModel {
        val vm = fresh(saved)
        vm.bind(date, now)
        runCurrent()
        return vm
    }

    /** An open sheet with a valid message typed. */
    private fun TestScope.typed(date: ActiveDate = date(), now: Instant = early): CancelViewModel {
        val vm = vm(date, now)
        vm.open()
        vm.setNote(note)
        return vm
    }

    @Before
    fun setUp() = Dispatchers.setMain(dispatcher)

    @After
    fun tearDown() = Dispatchers.resetMain()

    // ── the sheet opens ─────────────────────────────────────────────────────────────────────

    @Test
    fun `open shows the sheet and fires cancel_guard_shown with the chat, change_allowed and the minutes`() = runTest(dispatcher) {
        val vm = vm(date(chatOpen = true))
        vm.open()
        assertTrue(vm.ui.value.open)
        val e = analytics.of("cancel_guard_shown").single().properties
        assertEquals("d1", e["date_id"])
        assertEquals(true, e["chat_open"])
        assertEquals(true, e["change_allowed"])
        assertEquals(180, e["minutes_before_start"])
        assertFalse("penalty_points is retired", e.containsKey("penalty_points"))
    }

    @Test
    fun `change_allowed is false from the cutoff and chat_open follows the Date screen's reading`() = runTest(dispatcher) {
        // meet - 0:45 is past unlockAt (meet - 1:30): the clock says the chat is open although the last read said locked.
        val vm = vm(date(chatOpen = false), now = cutoff)
        vm.open()
        val e = analytics.of("cancel_guard_shown").single().properties
        assertEquals(false, e["change_allowed"])
        assertEquals(true, e["chat_open"])
        assertEquals(45, e["minutes_before_start"])
    }

    @Test
    fun `chat_open is false before the chat opens on both the flag and the clock`() = runTest(dispatcher) {
        val vm = vm(date(chatOpen = false), now = early)
        vm.open()
        assertEquals(false, analytics.of("cancel_guard_shown").single().properties["chat_open"])
    }

    @Test
    fun `minutes_before_start is negative after the meet time`() = runTest(dispatcher) {
        val vm = vm(date(), now = meet.plusSeconds(10 * 60))
        vm.open()
        assertEquals(-10, analytics.of("cancel_guard_shown").single().properties["minutes_before_start"])
    }

    @Test
    fun `it fires once per open, and again for the next open`() = runTest(dispatcher) {
        val vm = vm()
        vm.open()
        vm.open()
        assertEquals(1, analytics.of("cancel_guard_shown").size)
        vm.keep()
        vm.open()
        assertEquals(2, analytics.of("cancel_guard_shown").size)
    }

    @Test
    fun `it does not open without the link, after the person's own I'm here, or once the link is gone for good`() = runTest(dispatcher) {
        for (d in listOf(date(endsEnabled = false), date(checkedIn = true), date(gone = CancelLinkGone.SuggestedTime), date(gone = CancelLinkGone.CantMakeIt))) {
            val vm = vm(d)
            vm.open()
            assertFalse(vm.ui.value.open)
        }
        assertEquals(emptyList<String>(), analytics.names())
    }

    @Test
    fun `it does not open before a date is bound`() = runTest(dispatcher) {
        val vm = fresh()
        vm.open()
        assertFalse(vm.ui.value.open)
    }

    // ── the exits store nothing ─────────────────────────────────────────────────────────────

    @Test
    fun `Keep my date closes, discards the message, stores nothing and fires keep once`() = runTest(dispatcher) {
        val vm = typed()
        vm.keep()
        runCurrent()
        assertFalse(vm.ui.value.open)
        assertEquals("", vm.ui.value.note)
        assertTrue(store.calls.isEmpty())
        val e = analytics.of("cancel_abandoned_at_guard").single().properties
        assertEquals("keep", e["exit"])
        assertFalse("change_requested is retired", e.containsKey("change_requested"))
    }

    @Test
    fun `the scrim and a swipe are dismissed`() = runTest(dispatcher) {
        val vm = typed()
        vm.dismiss()
        assertFalse(vm.ui.value.open)
        assertEquals("dismissed", analytics.of("cancel_abandoned_at_guard").single().properties["exit"])
        assertTrue(store.calls.isEmpty())
    }

    @Test
    fun `a second close fires nothing more`() = runTest(dispatcher) {
        val vm = typed()
        vm.keep()
        vm.dismiss()
        vm.keep()
        assertEquals(1, analytics.of("cancel_abandoned_at_guard").size)
    }

    @Test
    fun `the message does not come back on the next open`() = runTest(dispatcher) {
        val vm = typed()
        vm.keep()
        vm.open()
        assertEquals("", vm.ui.value.note)
    }

    // ── Message {name} ──────────────────────────────────────────────────────────────────────

    @Test
    fun `Message closes the sheet, asks for the chat, cancels nothing and fires message`() = runTest(dispatcher) {
        val vm = typed(date(chatOpen = true))
        vm.message()
        runCurrent()
        assertFalse(vm.ui.value.open)
        assertTrue(vm.ui.value.openChat)
        assertTrue(store.calls.isEmpty())
        assertEquals("message", analytics.of("cancel_abandoned_at_guard").single().properties["exit"])
        vm.consumeOpenChat()
        assertFalse(vm.ui.value.openChat)
    }

    @Test
    fun `Message follows the clock - the server flag still false, the clock past unlock, the button shows and the tap works`() = runTest(dispatcher) {
        val vm = typed(date(chatOpen = false), now = meet.minusSeconds(80 * 60))
        assertTrue(vm.ui.value.messageShown)
        vm.message()
        assertFalse(vm.ui.value.open)
        assertTrue(vm.ui.value.openChat)
        assertEquals("message", analytics.of("cancel_abandoned_at_guard").single().properties["exit"])
    }

    @Test
    fun `Message does nothing while the chat is locked`() = runTest(dispatcher) {
        val vm = typed(date(chatOpen = false))
        vm.message()
        assertTrue(vm.ui.value.open)
        assertFalse(vm.ui.value.openChat)
        assertEquals(emptyList<String>(), analytics.names().filter { it == "cancel_abandoned_at_guard" })
    }

    // ── Change meet time ────────────────────────────────────────────────────────────────────

    @Test
    fun `the tile asks for the picker and is not an exit`() = runTest(dispatcher) {
        val vm = typed()
        vm.picker()
        assertTrue(vm.ui.value.openPicker)
        assertTrue(vm.ui.value.open)
        assertEquals(emptyList<String>(), analytics.names().filter { it == "cancel_abandoned_at_guard" })
        vm.consumePicker()
        assertFalse(vm.ui.value.openPicker)
    }

    @Test
    fun `closing the picker without sending keeps the sheet and the typed message`() = runTest(dispatcher) {
        val vm = typed()
        vm.picker()
        vm.consumePicker()
        assertTrue(vm.ui.value.open)
        assertEquals(note, vm.ui.value.note)
        assertTrue(analytics.of("cancel_abandoned_at_guard").isEmpty())
    }

    @Test
    fun `the tile asks for nothing once a time change is no longer possible`() = runTest(dispatcher) {
        val vm = typed(now = cutoff)
        vm.picker()
        assertFalse(vm.ui.value.openPicker)
    }

    @Test
    fun `a time sent from the picker closes the sheet, discards the message and fires change_sent`() = runTest(dispatcher) {
        val vm = typed()
        vm.picker()
        vm.consumePicker()
        vm.pickerSent()
        assertFalse(vm.ui.value.open)
        assertEquals("", vm.ui.value.note)
        assertTrue(store.calls.isEmpty())
        assertEquals("change_sent", analytics.of("cancel_abandoned_at_guard").single().properties["exit"])
    }

    @Test
    fun `a time sent from the picker fires change_sent once, the picker's request carries cancel_sheet, and the client fires no change_suggested`() = runTest(dispatcher) {
        val slot = meet.plusSeconds(900)
        val changeStore = com.showup.change.FakeChangeStore()
        val picker = com.showup.change.ChangePickerViewModel(
            kind = com.showup.change.ChangeKind.Time, entry = com.showup.change.ChangeEntry.CancelSheet, store = changeStore,
            analytics = analytics, clock = { early }, newId = { "id-1" }, zone = { java.time.ZoneId.of("Europe/Berlin") },
            saved = SavedStateHandle(),
        )
        val cancel = typed()
        cancel.picker()
        cancel.consumePicker()
        picker.open(date())
        picker.selectSlot(slot)
        picker.suggest()
        runCurrent()
        advanceTimeBy(1000)
        runCurrent()
        assertTrue(picker.ui.value.done)
        // What the host does on `done` for entry `cancel_sheet`:
        cancel.pickerSent()
        assertEquals("cancel_sheet", changeStore.suggests.single().entry.wire)
        // `change_suggested` is the server's (it fires on its own side of the same call); the client fires exactly one exit.
        assertTrue(analytics.of("change_suggested").isEmpty())
        assertEquals(1, analytics.of("cancel_abandoned_at_guard").size)
        assertEquals("change_sent", analytics.of("cancel_abandoned_at_guard").single().properties["exit"])
        assertEquals(1, analytics.of("change_picker_opened").size)
    }

    @Test
    fun `the tile goes in place when meet minus 0 45 passes while the sheet is open`() = runTest(dispatcher) {
        val vm = typed(now = cutoff.minusSeconds(1))
        assertTrue(vm.ui.value.changeTile)
        vm.bind(date(), cutoff)
        assertFalse(vm.ui.value.changeTile)
        assertTrue(vm.ui.value.open)
        assertEquals(note, vm.ui.value.note)
    }

    @Test
    fun `the tile is gone when either person has an I'm here, or no later slot is left`() = runTest(dispatcher) {
        assertFalse(typed(date(change = change(allowed = false))).ui.value.changeTile)
        assertFalse(typed(date(change = change(slots = emptyList()))).ui.value.changeTile)
    }

    // ── the message ─────────────────────────────────────────────────────────────────────────

    @Test
    fun `the field stops at 300 and a paste is cut there`() = runTest(dispatcher) {
        val vm = vm()
        vm.open()
        vm.setNote("a".repeat(450))
        assertEquals(300, vm.ui.value.note.length)
    }

    @Test
    fun `a pasted emoji at the cut is not split`() = runTest(dispatcher) {
        val vm = vm()
        vm.open()
        vm.setNote("a".repeat(299) + "\uD83D\uDE00")
        assertEquals(299, vm.ui.value.note.length)
    }

    @Test
    fun `Cancel my date is enabled from 20 trimmed characters`() = runTest(dispatcher) {
        val vm = vm()
        vm.open()
        vm.setNote("a".repeat(19) + "     ")
        assertFalse(vm.ui.value.canCancel)
        vm.setNote("a".repeat(20))
        assertTrue(vm.ui.value.canCancel)
    }

    @Test
    fun `a typed message is ignored while no sheet is open`() = runTest(dispatcher) {
        val vm = vm()
        vm.setNote(note)
        assertEquals("", vm.ui.value.note)
    }

    // ── Cancel my date ──────────────────────────────────────────────────────────────────────

    @Test
    fun `it sends nothing below 20 trimmed characters`() = runTest(dispatcher) {
        val vm = vm()
        vm.open()
        vm.setNote("a".repeat(19) + "   ")
        vm.cancel()
        runCurrent()
        assertTrue(store.calls.isEmpty())
        assertFalse(vm.ui.value.cancelling)
    }

    @Test
    fun `it sends the raw message and lands the canceller only after the server confirms`() = runTest(dispatcher) {
        store.holdMs = 500
        val raw = "  $note  "
        val vm = vm()
        vm.open()
        vm.setNote(raw)
        vm.cancel()
        runCurrent()
        // In flight: the date is not cancelled yet.
        assertTrue(vm.ui.value.cancelling)
        assertNull(vm.ui.value.landed)
        assertTrue(vm.ui.value.open)
        advanceTimeBy(600)
        runCurrent()
        assertEquals(listOf("d1" to raw), store.calls)
        assertFalse(vm.ui.value.open)
        assertEquals(FakeCancelStore.outcome(), vm.ui.value.landed)
        // The success fires nothing from the phone: `date_cancelled` is the server's, and the sheet did not "abandon".
        assertTrue(analytics.of("cancel_abandoned_at_guard").isEmpty())
        assertTrue(analytics.of("date_cancelled").isEmpty())
        vm.consumeLanded()
        assertNull(vm.ui.value.landed)
    }

    @Test
    fun `both buttons, the tile, Message and the field are inert while it runs`() = runTest(dispatcher) {
        store.holdMs = 500
        val vm = typed(date(chatOpen = true))
        vm.cancel()
        runCurrent()
        vm.cancel()
        vm.keep()
        vm.dismiss()
        vm.message()
        vm.picker()
        vm.setNote("changed while sending, still long enough")
        runCurrent()
        assertEquals(1, store.calls.size)
        assertTrue(vm.ui.value.open)
        assertFalse(vm.ui.value.openChat)
        assertFalse(vm.ui.value.openPicker)
        assertEquals(note, vm.ui.value.note)
        assertTrue(analytics.of("cancel_abandoned_at_guard").isEmpty())
    }

    // ── E ───────────────────────────────────────────────────────────────────────────────────

    @Test
    fun `no network keeps the sheet, shows E and keeps the message`() = runTest(dispatcher) {
        store.answers += CancelResult.Failed(CallFailure.Network)
        val vm = typed()
        vm.cancel()
        runCurrent()
        assertTrue(vm.ui.value.open)
        assertTrue(vm.ui.value.failed)
        assertFalse(vm.ui.value.cancelling)
        assertEquals(note, vm.ui.value.note)
        assertNull(vm.ui.value.landed)
        assertEquals(0, rereads)
    }

    @Test
    fun `a server error, a 400 and a timeout are E as well`() = runTest(dispatcher) {
        store.answers += CancelResult.Failed(CallFailure.Server)
        val vm = typed()
        vm.cancel()
        runCurrent()
        assertTrue(vm.ui.value.failed)
        assertEquals(note, vm.ui.value.note)
    }

    @Test
    fun `the retry clears the box when it starts and lands on success`() = runTest(dispatcher) {
        store.holdMs = 300
        store.answers += CancelResult.Failed(CallFailure.Network)
        val vm = typed()
        vm.cancel()
        advanceTimeBy(400)
        runCurrent()
        assertTrue(vm.ui.value.failed)
        vm.cancel()
        runCurrent()
        assertFalse("the box leaves when a retry starts", vm.ui.value.failed)
        assertTrue(vm.ui.value.cancelling)
        advanceTimeBy(400)
        runCurrent()
        assertEquals(2, store.calls.size)
        assertEquals(FakeCancelStore.outcome(), vm.ui.value.landed)
        assertFalse(vm.ui.value.open)
    }

    @Test
    fun `a second failure shows the box again`() = runTest(dispatcher) {
        store.answers += CancelResult.Failed(CallFailure.Network)
        store.answers += CancelResult.Failed(CallFailure.Network)
        val vm = typed()
        vm.cancel()
        runCurrent()
        vm.cancel()
        runCurrent()
        assertTrue(vm.ui.value.failed)
        assertEquals(note, vm.ui.value.note)
    }

    @Test
    fun `Keep my date still works after a failure and fires nothing for the failure`() = runTest(dispatcher) {
        store.answers += CancelResult.Failed(CallFailure.Network)
        val vm = typed()
        vm.cancel()
        runCurrent()
        assertTrue(analytics.of("cancel_abandoned_at_guard").isEmpty())
        vm.keep()
        assertFalse(vm.ui.value.open)
        assertEquals("keep", analytics.of("cancel_abandoned_at_guard").single().properties["exit"])
    }

    // ── a 409 is not E ──────────────────────────────────────────────────────────────────────

    @Test
    fun `every 409 closes the sheet, reads the date again and fires nothing`() = runTest(dispatcher) {
        for ((i, code) in listOf("date_not_active", "checked_in", "cancel_link_gone", "unknown_code").withIndex()) {
            store.answers += CancelResult.Refused(code)
            val vm = typed()
            analytics.clear()
            vm.cancel()
            runCurrent()
            assertFalse(code, vm.ui.value.open)
            assertFalse(code, vm.ui.value.failed)
            assertNull(code, vm.ui.value.landed)
            assertEquals(code, i + 1, rereads)
            assertEquals(code, emptyList<String>(), analytics.names())
        }
    }

    @Test
    fun `a 404 (the switch is off) closes it too`() = runTest(dispatcher) {
        store.answers += CancelResult.Refused("not_found")
        val vm = typed()
        vm.cancel()
        runCurrent()
        assertFalse(vm.ui.value.open)
        assertEquals(1, rereads)
    }

    // ── the date moves under the sheet ──────────────────────────────────────────────────────

    @Test
    fun `an I'm here on another device, the link gone, or the route off close the sheet silently`() = runTest(dispatcher) {
        for (changed in listOf(date(checkedIn = true), date(gone = CancelLinkGone.SuggestedTime), date(endsEnabled = false))) {
            val vm = typed()
            analytics.clear()
            vm.bind(changed, early)
            assertFalse(vm.ui.value.open)
            assertEquals("", vm.ui.value.note)
            assertEquals(emptyList<String>(), analytics.names())
        }
    }

    @Test
    fun `another date resets the sheet`() = runTest(dispatcher) {
        val vm = typed()
        vm.bind(date(id = "d2"), early)
        assertFalse(vm.ui.value.open)
        assertEquals("", vm.ui.value.note)
    }

    @Test
    fun `the other person ending the date discards the sheet without an exit event`() = runTest(dispatcher) {
        val vm = typed()
        analytics.clear()
        vm.discardForPartnerEnd()
        assertFalse(vm.ui.value.open)
        assertEquals(emptyList<String>(), analytics.names())
    }

    // ── process death ───────────────────────────────────────────────────────────────────────

    @Test
    fun `the open sheet and the message survive process death, with no second guard_shown`() = runTest(dispatcher) {
        val saved = SavedStateHandle()
        val first = vm(saved = saved)
        first.open()
        first.setNote(note)
        analytics.clear()

        val restored = fresh(saved.copy())
        assertTrue(restored.ui.value.open)
        assertEquals(note, restored.ui.value.note)
        restored.bind(date(), early)
        runCurrent()
        assertTrue(restored.ui.value.open)
        assertEquals(note, restored.ui.value.note)
        assertEquals(emptyList<String>(), analytics.names())
    }

    @Test
    fun `a restored sheet for a date that is now checked in, gone or another date closes`() = runTest(dispatcher) {
        val saved = SavedStateHandle()
        val first = vm(saved = saved)
        first.open()
        first.setNote(note)
        for (changed in listOf(date(checkedIn = true), date(id = "d9"), date(gone = CancelLinkGone.CantMakeIt))) {
            val restored = fresh(saved.copy())
            restored.bind(changed, early)
            assertFalse(restored.ui.value.open)
        }
    }

    @Test
    fun `a closed sheet leaves nothing to restore, message included`() = runTest(dispatcher) {
        val saved = SavedStateHandle()
        val vm = vm(saved = saved)
        vm.open()
        vm.setNote(note)
        vm.keep()
        val restored = fresh(saved.copy())
        assertFalse(restored.ui.value.open)
        assertEquals("", restored.ui.value.note)
    }

    // ── what is never sent ──────────────────────────────────────────────────────────────────

    @Test
    fun `no retired event, no server event and never the message or the other person's id`() = runTest(dispatcher) {
        store.answers += CancelResult.Failed(CallFailure.Network)
        val vm = typed(date(chatOpen = true))
        vm.picker()
        vm.consumePicker()
        vm.cancel()
        runCurrent()
        vm.cancel()
        runCurrent()
        val banned = setOf("date_cancelled", "cancel_link_tapped", "partner_cancellation_received", "rematch_started", "date_ended", "date_ended_in_chat", "change_suggested")
        assertTrue(analytics.names().none { it in banned || it.startsWith("calloff_") })
        analytics.all().forEach { e ->
            assertFalse(e.properties.keys.any { it in setOf("initiator", "reason", "match_id", "user_id", "message", "note", "penalty_points", "change_requested", "reached_out") })
            assertFalse(e.properties.values.any { it.toString().contains("so sorry") })
            assertFalse(e.properties.values.any { it == "u2" })
        }
    }
}
