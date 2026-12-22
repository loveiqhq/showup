/*
 * CancelViewModel.kt
 * ShowUp · Date 07's sheet: open or not, the message typed into it, the cancel in flight (SHOWUP-214)
 *
 * The sheet stays a function from [CancelUi] to pixels; this owns what must outlive a redraw: the cancel is a
 * server request, and the sheet and the message survive process death.
 *
 * ─────────────────────────────────────────────────────────────────────────────
 * THE RULES THIS FILE ENFORCES
 * ─────────────────────────────────────────────────────────────────────────────
 *
 * THE DATE IS NOT CANCELLED UNTIL THE SERVER CONFIRMS. A failure (no network, 5xx, 400, a timeout) leaves the sheet up
 * with [CancelUi.failed] set and the message kept; Cancel my date retries and Keep my date still works. The box
 * clears when a retry starts. Both buttons are inert while a request runs, so a double tap sends one.
 *
 * A 409 IS NOT E. Whatever its code (`date_not_active`, `checked_in`, `cancel_link_gone`) the screen is out of date:
 * the sheet closes and the date is read again, and the read decides where the person lands (the other person's cancel
 * G or H, an end's outcome, or the refreshed Date screen). Nothing is fired: the person did not choose that close.
 *
 * THE MESSAGE lives here, not in the field: it survives the picker opening and closing over the sheet, a failed cancel,
 * a rotation and process death (the SavedStateHandle). It is discarded when the sheet closes without a cancel.
 *
 * TRACKING. `cancel_guard_shown` fires on every open; `cancel_abandoned_at_guard` once per close the person chose
 * (Keep my date, the scrim or a swipe, Message {name}, a time sent from the picker). Opening the picker, or closing it
 * without sending, is not an exit. `date_cancelled` is the server's and is never reported from here. A restore is not an
 * open: no second `cancel_guard_shown`.
 */
package com.showup.date.cancel

import androidx.lifecycle.SavedStateHandle
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.showup.analytics.AnalyticsTracker
import com.showup.date.ActiveDate
import com.showup.date.CancelResult
import com.showup.date.CancelStore
import com.showup.date.EndedOutcome
import com.showup.date.minutesBeforeStart
import com.showup.profile.report
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import java.time.Instant

/** Everything the sheet renders, and the one-shot asks the host acts on. */
data class CancelUi(
    val open: Boolean = false,
    /** What was typed, raw: the server trims it. Never longer than 300. */
    val note: String = "",
    /** The cancel is in flight: both buttons and the field are inert. */
    val cancelling: Boolean = false,
    /** E: the last cancel got no server OK. */
    val failed: Boolean = false,
    /** The tile was tapped: the host opens Date 05's time picker over the sheet (then [CancelViewModel.consumePicker]). */
    val openPicker: Boolean = false,
    /** Message {name} was tapped: the host opens the chat (then [CancelViewModel.consumeOpenChat]). */
    val openChat: Boolean = false,
    /** The server confirmed the cancel: the host lands the canceller on F (then [CancelViewModel.consumeLanded]). */
    val landed: EndedOutcome? = null,
    val date: ActiveDate? = null,
    val now: Instant = Instant.EPOCH,
) {
    /** `Change meet time` and its line: shown while a time change is possible, evaluated with the screen's clock (D when it goes). */
    val changeTile: Boolean get() = changeTileShown(date, now)

    /** `Message {name}` and its line: only while the chat is open. */
    val messageShown: Boolean get() = messageShown(date, now)

    val solutionBox: Boolean get() = solutionBoxShown(changeTile, messageShown)

    val canCancel: Boolean get() = canCancel(note)
}

private const val KEY_OPEN = "open"
private const val KEY_NOTE = "note"
private const val KEY_DATE = "date_id"

class CancelViewModel(
    private val store: CancelStore,
    private val analytics: AnalyticsTracker? = null,
    private val saved: SavedStateHandle = SavedStateHandle(),
    /** The date must be read again: a 409 says the screen is out of date. */
    private val reread: () -> Unit = {},
) : ViewModel() {

    private val _ui = MutableStateFlow(restored())
    val ui: StateFlow<CancelUi> = _ui.asStateFlow()

    private var boundId: String? = null
    private val savedDateId: String? = saved.get<String>(KEY_DATE)

    private fun restored(): CancelUi {
        if (saved.get<Boolean>(KEY_OPEN) != true) return CancelUi()
        return CancelUi(open = true, note = clampNote(saved.get<String>(KEY_NOTE).orEmpty()))
    }

    /** What must outlive the process: the open sheet and what was typed. A closed sheet leaves nothing. */
    private fun persist() {
        val u = _ui.value
        write(KEY_OPEN, u.open.takeIf { it })
        write(KEY_NOTE, u.note.takeIf { u.open && it.isNotEmpty() })
        write(KEY_DATE, boundId.takeIf { u.open })
    }

    /** `bind` runs on every clock tick: a value that has not changed is not written again. */
    private fun write(key: String, value: Any?) {
        if (saved.get<Any>(key) != value) saved[key] = value
    }

    private fun change(block: (CancelUi) -> CancelUi) {
        _ui.update(block)
        persist()
    }

    private fun closed(u: CancelUi) = u.copy(open = false, note = "", cancelling = false, failed = false, openPicker = false)

    /** Every date read and every clock tick goes through here: another date resets everything. */
    fun bind(date: ActiveDate, now: Instant) {
        val previous = boundId
        val other = if (previous != null) previous != date.id else _ui.value.open && savedDateId != date.id
        if (other) _ui.value = CancelUi()
        boundId = date.id
        change { it.copy(date = date, now = now) }
        // The link is gone and the route may be off: a sheet over a date that no longer allows it closes, silently.
        val u = _ui.value
        if (u.open && !u.cancelling && !cancelSheetOpens(date)) change(::closed)
    }

    /**
     * The other person ended this date (Date 08): the sheet closes and its saved state goes with it, so it cannot
     * restore after a process death. Not a dismissal: `cancel_abandoned_at_guard` is for the person's own exit.
     */
    fun discardForPartnerEnd() {
        if (!_ui.value.open) return
        change(::closed)
    }

    /** The red link. */
    fun open() {
        val u = _ui.value
        val date = u.date ?: return
        if (u.open || !cancelSheetOpens(date)) return
        change { closed(it).copy(open = true) }
        analytics?.report(CancelAnalytics.guardShown(date.id, messageShown(date, u.now), changeTileShown(date, u.now), minutesBeforeStart(date.meetAt, u.now)))
    }

    private fun exit(how: CancelExit) {
        val u = _ui.value
        val date = u.date ?: return
        if (!u.open || u.cancelling) return
        change { closed(it) }
        analytics?.report(CancelAnalytics.abandoned(date.id, how))
    }

    /** `Keep my date`. Nothing is stored and the message is discarded. */
    fun keep() = exit(CancelExit.Keep)

    /** The scrim or a swipe-down. */
    fun dismiss() = exit(CancelExit.Dismissed)

    /** `Message {name}`: the sheet closes and the host opens the chat. Nothing is cancelled. */
    fun message() {
        val u = _ui.value
        if (!u.open || u.cancelling || !u.messageShown) return
        exit(CancelExit.Message)
        change { it.copy(openChat = true) }
    }

    /** `Change meet time`: Date 05's picker over the sheet. Not an exit. */
    fun picker() {
        val u = _ui.value
        if (!u.open || u.cancelling || !u.changeTile) return
        change { it.copy(openPicker = true) }
    }

    /** A time sent from the picker: it closes the sheet too, and that is an exit (`change_sent`). */
    fun pickerSent() = exit(CancelExit.ChangeSent)

    /** The message field. Input stops at 300; a paste is cut there. Inert while the cancel runs. */
    fun setNote(raw: String) {
        val u = _ui.value
        if (!u.open || u.cancelling) return
        val next = clampNote(raw)
        if (next != u.note) change { it.copy(note = next) }
    }

    /** `Cancel my date`, and E's retry. Needs 20 trimmed characters, and is inert while one is in flight. */
    fun cancel() {
        val u = _ui.value
        val date = u.date ?: return
        if (!u.open || u.cancelling || !u.canCancel) return
        // The box leaves when a retry starts, and comes back if it fails again.
        change { it.copy(cancelling = true, failed = false) }
        viewModelScope.launch {
            when (val r = store.cancel(date.id, u.note)) {
                is CancelResult.Cancelled -> change { closed(it).copy(landed = r.outcome) }
                is CancelResult.Refused -> {
                    // Any refusal: the screen is out of date, and the read says where the person belongs.
                    change(::closed)
                    reread()
                }
                is CancelResult.Failed -> change { it.copy(cancelling = false, failed = true) }
            }
        }
    }

    fun consumePicker() = change { it.copy(openPicker = false) }

    fun consumeOpenChat() = change { it.copy(openChat = false) }

    fun consumeLanded() = change { it.copy(landed = null) }
}
