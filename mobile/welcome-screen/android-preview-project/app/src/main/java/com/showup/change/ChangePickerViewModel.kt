/*
 * ChangePickerViewModel.kt
 * ShowUp · the time picker's asynchronous work (SHOWUP-196, Date 05 A and K; time only since SHOWUP-221)
 *
 * It sends, and its selection and its send outlive the screen, which is what a ViewModel is for. The sheet stays a
 * function from [ChangePickerUi] to pixels.
 *
 * THE RULES THIS FILE ENFORCES
 *
 * NOTHING CHANGES UNTIL THE SERVER CONFIRMS. A send that fails (K) leaves the picker open with the
 * selection kept; `done` is set only on the server's answer, and the host closes and re-reads on it.
 *
 * A RETRY IS THE SAME SEND. The clientId is made on the first Suggest and reused while the selected value
 * is the same, so a suggestion the server stored whose answer was lost is answered with that copy, never
 * stored twice (R14). Another value is another suggestion: a new id.
 *
 * A 409 IS NOT K. The server refuses a suggestion that can no longer be made, and a retry cannot change that:
 * [ChangePickerUi.stale] closes the picker and the host reads the date again. No error, no event.
 *
 * THE SELECTION AND THE SEND'S ID SURVIVE PROCESS DEATH, in the [SavedStateHandle] -- the Definition of
 * Done's "survives process death". A restored slot is kept only if the server still offers it.
 */
package com.showup.change

import androidx.lifecycle.SavedStateHandle
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.showup.analytics.AnalyticsTracker
import com.showup.date.ActiveDate
import com.showup.profile.report
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import java.time.Instant
import java.time.ZoneId

/** Everything a picker renders. */
data class ChangePickerUi(
    val entry: ChangeEntry,
    val slot: Instant? = null,
    /** A send is in flight: both buttons are inert and the primary sits at alpha .6. */
    val sending: Boolean = false,
    /** K: the last send got no server OK. */
    val sendFailed: Boolean = false,
    /** The server confirmed: the host closes the picker and re-reads. */
    val done: Boolean = false,
    /** Cancel or back: the host closes the picker. */
    val closed: Boolean = false,
    /** 409: the suggestion can no longer be made. The host closes the picker and reads the date again; no K. */
    val stale: Boolean = false,
) {
    val hasSelection: Boolean get() = slot != null
}

private const val KEY_SLOT = "slot"
private const val KEY_ATTEMPT_VALUE = "attempt_value"
private const val KEY_ATTEMPT_ID = "attempt_id"

class ChangePickerViewModel(
    private val entry: ChangeEntry,
    private val store: ChangeStore,
    private val analytics: AnalyticsTracker? = null,
    private val clock: () -> Instant = Instant::now,
    private val newId: () -> String = { java.util.UUID.randomUUID().toString() },
    private val zone: () -> ZoneId = ZoneId::systemDefault,
    private val saved: SavedStateHandle = SavedStateHandle(),
    /** `Suggest another`: the suggestion this one answers. */
    private val answersId: String? = null,
) : ViewModel() {

    private val _ui = MutableStateFlow(
        ChangePickerUi(
            entry = entry,
            slot = saved.get<Long>(KEY_SLOT)?.let(Instant::ofEpochSecond),
        ),
    )
    val ui: StateFlow<ChangePickerUi> = _ui.asStateFlow()

    private var date: ActiveDate? = null

    /** The value last sent and the id it went with, kept for the retry -- and for a retry after process death. */
    private var attempt: Pair<String, String>? =
        saved.get<String>(KEY_ATTEMPT_VALUE)?.let { value -> saved.get<String>(KEY_ATTEMPT_ID)?.let { value to it } }

    /** What must outlive the process: the selection and the id of the send in progress. */
    private fun persist() {
        val u = _ui.value
        // A picker that has ended writes nothing more: a late answer must not bring a finished send back.
        if (u.closed || u.done || u.stale) return
        saved[KEY_SLOT] = u.slot?.epochSecond
        saved[KEY_ATTEMPT_VALUE] = attempt?.first
        saved[KEY_ATTEMPT_ID] = attempt?.second
    }

    /**
     * The picker is on screen: `change_picker_opened`, once however many times the host composes it. Suggest another
     * calls this too and fires only this.
     */
    fun open(date: ActiveDate) {
        if (this.date != null) return
        this.date = date
        // A restored slot is only as good as the list the server offers now: it may have been taken, or the cutoff
        // may have moved it out. Not offered: dropped, so the primary reads `Pick a time` and no slot is lit.
        _ui.value.slot?.let { restored ->
            if (restored !in date.change?.slots.orEmpty()) {
                _ui.update { it.copy(slot = null) }
                persist()
            }
        }
        analytics?.report(ChangeAnalytics.pickerOpened(date.id, entry, date.meetAt, clock()))
    }

    fun selectSlot(slot: Instant) {
        _ui.update { it.copy(slot = slot, sendFailed = if (it.slot == slot) it.sendFailed else false) }
        persist()
    }

    /** `Suggest {value}`, and K's retry. Inert while one is in flight, and with nothing selected. */
    fun suggest() {
        val state = _ui.value
        val dateId = date?.id ?: return
        if (state.sending || state.done || state.stale) return
        val slot = state.slot ?: return
        val value = slot.epochSecond.toString()
        val id = attempt?.takeIf { it.first == value }?.second ?: newId().also { attempt = value to it }
        persist()
        _ui.update { it.copy(sending = true, sendFailed = false) }
        val request = SuggestRequest(
            time = slot,
            entry = entry,
            clientId = id,
            tz = zone().id,
            answersId = answersId,
        )
        viewModelScope.launch {
            when (store.suggest(dateId, request)) {
                is SuggestResult.Sent -> _ui.update { it.copy(sending = false, done = true) }
                // 409: nothing a retry can fix. No K, no event: the host closes and reads the date again.
                SuggestResult.Stale -> _ui.update { it.copy(sending = false, stale = true) }
                is SuggestResult.Failed -> _ui.update { it.copy(sending = false, sendFailed = true) }
            }
        }
    }

    /** Cancel or back: nothing was stored or sent. Ignored while a send is in flight (both buttons are inert). */
    fun cancel() {
        val state = _ui.value
        if (state.sending || state.closed || state.done || state.stale) return
        date?.let { analytics?.report(ChangeAnalytics.pickerDismissed(it.id, entry, state.hasSelection)) }
        _ui.update { it.copy(closed = true) }
    }
}
