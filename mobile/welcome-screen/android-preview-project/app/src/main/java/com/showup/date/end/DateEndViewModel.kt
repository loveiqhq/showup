/*
 * DateEndViewModel.kt
 * ShowUp · Date 06's sheets: which is up, its step, the end in flight (SHOWUP-213, the 9 Dec 2026 rebuild + the 14 Dec rule)
 *
 * The sheets stay functions from [DateEndUi] to pixels; this owns what must outlive a redraw: the end is a
 * server request, and the discomfort flag is one.
 *
 * ─────────────────────────────────────────────────────────────────────────────
 * THE RULES THIS FILE ENFORCES
 * ─────────────────────────────────────────────────────────────────────────────
 *
 * THE DATE IS NOT ENDED UNTIL THE SERVER CONFIRMS. An end that fails (H) leaves the sheet on the same step with
 * [DateEndUi.failed] set; the CTA keeps its label and retries. [DateEndUi.landed] is set only on the server's
 * answer, and the host leaves the Date screen on it (`landAfterEnd`).
 *
 * MET FOR A FACT (R2) is the date payload's `imHere.met`, read live on every [bind]. End date opens straight on C in its D
 * form (no question, Cancel closes); B never shows and `wrapup_outcome_selected` never fires when met. Report shows only
 * `I don't feel comfortable`.
 *
 * RE-EVALUATED ON EVERY BIND (R3, [validate]): a step the date no longer supports moves to where it is allowed. Met turns
 * true: B, the guide and G become D; Report's guide and G become its menu. No own I'm here: the steps that need one go
 * back to the menu (the Wrap sheet closes: its bar is gone). The no-show confirm before meet + 10 goes back to the guide.
 * The meet time moved later while End date is open: the sheet closes, the bar reads `From {meet}` again.
 *
 * K IS DATE 03's (R4). Either Report option without your own I'm here shows `ImHereFirstSheet`'s content ([EndStep.First])
 * in the one sheet. `problem_category_selected` fires on the tap, before K. K's `I'm here` closes the whole sheet and asks
 * the host to start Date 03's I'm here with entry `report` ([DateEndUi.openImHere]); nothing resumes afterwards, the person
 * picks again. `Not now` is the menu. Nothing fires from K.
 *
 * TRACKING FIRES ON THE TAP. Cancel, the scrim, Back, `Message {name}`, a tap on a disabled button and `Not now` fire
 * nothing. `date_ended` and `problem_stay_flagged` are the server's and are never reported from here.
 *
 * A 409 IS NOT H ([refused], R5): `date_not_active`, `met_for_a_fact`, `before_meet` and a switch-off 404 close the sheet
 * and re-read; `not_checked_in` is Report's menu / the Wrap sheet closed, with a re-read; `before_no_show_time` is the
 * guide, with a re-read. An unknown code is H, and the CTA retries.
 *
 * THE SHEET AND ITS STEP SURVIVE PROCESS DEATH in the [SavedStateHandle], and are re-validated against the date read.
 */
package com.showup.date.end

import androidx.lifecycle.SavedStateHandle
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.showup.analytics.AnalyticsTracker
import com.showup.date.ActiveDate
import com.showup.date.DateEndStore
import com.showup.date.EndDateResult
import com.showup.date.EndEntry
import com.showup.date.EndedOutcome
import com.showup.date.REFUSED_NOT_FOUND
import com.showup.imhere.ImHereEntry
import com.showup.imhere.ImHereWindow
import com.showup.imhere.windowAt
import com.showup.imhere.minutesVsStart
import com.showup.profile.report
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import java.time.Instant

/** Everything the sheets render, and the one-shot asks the host acts on. */
data class DateEndUi(
    /** The sheet that is open; null is closed. */
    val route: EndRoute? = null,
    val step: EndStep = EndStep.Menu,
    /** Ask the host to start I'm here with this entry (then [DateEndViewModel.consumeImHere]). Set by K's `I'm here`. */
    val openImHere: ImHereEntry? = null,
    /** An end is in flight: both buttons are inert. */
    val ending: Boolean = false,
    /** H: the last end got no server OK. */
    val failed: Boolean = false,
    /** `Message {name}` was tapped: the host opens the chat (then [DateEndViewModel.consumeOpenChat]). */
    val openChat: Boolean = false,
    /** The server confirmed an end: the host lands (then [DateEndViewModel.consumeLanded]). */
    val landed: EndedOutcome? = null,
    val date: ActiveDate? = null,
    val now: Instant = Instant.EPOCH,
    /** Your own I'm here is stored (the events' `checked_in`). */
    val checkedIn: Boolean = false,
) {
    /** The sheet is on screen: open. */
    val visible: Boolean get() = route != null

    /** R11: the screen's clock has reached the agreed meet time. */
    val pastMeet: Boolean get() = date?.let { pastMeet(it.meetAt, now) } ?: false

    /** R12: the screen's clock has reached meet + 10. */
    val noShowOpen: Boolean get() = date?.let { noShowOpen(it.meetAt, now) } ?: false

    val chatOpen: Boolean get() = date?.coordinateOpen == true

    /** R2: the two met for a fact (a scan, or one confirmed the other), read live from the date payload. */
    val met: Boolean get() = date?.imHere?.met == true

    /** K's `I'm here` answers: inside I'm here's window on the screen's clock. */
    val firstWindow: ImHereWindow get() = date?.let { windowAt(it.imHere.opensAt, it.imHere.closesAt, now) } ?: ImHereWindow.Before
    val firstCanTap: Boolean get() = firstWindow == ImHereWindow.Open
}

private const val KEY_ROUTE = "route"
private const val KEY_STEP = "step"
private const val KEY_DATE = "date_id"

class DateEndViewModel(
    private val store: DateEndStore,
    private val analytics: AnalyticsTracker? = null,
    private val saved: SavedStateHandle = SavedStateHandle(),
    /** The date must be read again: a 409 says the screen is out of date. */
    private val reread: () -> Unit = {},
    /** Where Stay for now runs, so its flag outlives this model; null is [viewModelScope]. */
    work: CoroutineScope? = null,
) : ViewModel() {

    private val workScope: CoroutineScope = work ?: viewModelScope

    private val _ui = MutableStateFlow(restored())
    val ui: StateFlow<DateEndUi> = _ui.asStateFlow()

    /** The date this model has been bound to, and the one a restored sheet belongs to. */
    private var boundId: String? = null
    private val savedDateId: String? = saved.get<String>(KEY_DATE)

    private fun restored(): DateEndUi {
        val route = EndRoute.entries.firstOrNull { it.name == saved.get<String>(KEY_ROUTE) } ?: return DateEndUi()
        return DateEndUi(
            route = route,
            step = EndStep.entries.firstOrNull { it.name == saved.get<String>(KEY_STEP) } ?: EndStep.Menu,
        )
    }

    /** What must outlive the process: the open sheet and its step. A closed sheet leaves nothing. */
    private fun persist() {
        val u = _ui.value
        saved[KEY_ROUTE] = u.route?.name
        saved[KEY_STEP] = u.route?.let { u.step.name }
        saved[KEY_DATE] = u.route?.let { boundId }
    }

    private fun change(block: (DateEndUi) -> DateEndUi) {
        _ui.update(block)
        persist()
    }

    /** Every date read, and every clock tick, goes through here: another date resets everything. */
    fun bind(date: ActiveDate, now: Instant) {
        val previous = boundId
        val other = if (previous != null) previous != date.id else _ui.value.route != null && savedDateId != date.id
        if (other) _ui.value = DateEndUi()
        boundId = date.id
        change { it.copy(date = date, now = now, checkedIn = date.youHere) }
        validate()
    }

    private fun closed(it: DateEndUi) = it.copy(route = null, step = EndStep.Menu, ending = false, failed = false)

    /** R3: a step the date no longer supports goes to where it is allowed. Runs on every bind, so the clock tick is covered. */
    private fun validate() {
        val u = _ui.value
        val route = u.route ?: return
        val date = u.date ?: return
        // The Wrap sheet is closed under its own feet by: the switch, a meet time moved later (the bar reads From {meet}
        // again), or no I'm here of your own (End date is not drawn without one).
        if (!date.endsEnabled || (route == EndRoute.Wrap && (!u.pastMeet || !u.checkedIn))) {
            change { closed(it) }
            return
        }
        val target: EndStep? = when {
            !stepBelongs(route, u.step) -> EndStep.Menu
            route == EndRoute.Wrap && u.met && u.step != EndStep.Met -> EndStep.Met
            route == EndRoute.Report && u.met && (u.step == EndStep.Guide || u.step == EndStep.NoShow) -> EndStep.Menu
            u.step == EndStep.First && u.checkedIn -> EndStep.Menu
            (u.step == EndStep.Guide || u.step == EndStep.NoShow || u.step == EndStep.Uncomfortable) && !u.checkedIn -> EndStep.Menu
            u.step == EndStep.NoShow && !u.noShowOpen -> EndStep.Guide
            else -> null
        }
        if (target != null) change { it.copy(step = target, failed = false) }
    }

    /** The date status bar's End date, from the meet time. Before it the button is disabled and fires nothing. */
    fun openWrap() {
        val u = _ui.value
        val date = u.date ?: return
        if (u.route != null || !date.endsEnabled || !u.pastMeet || !u.checkedIn) return
        change { it.copy(route = EndRoute.Wrap, step = if (it.met) EndStep.Met else EndStep.Menu, failed = false) }
        analytics?.report(DateEndAnalytics.wrapupOpened(date.id, u.checkedIn, u.met, minutesVsStart(date.meetAt, u.now)))
    }

    /** The Report card: I, or J when met for a fact. */
    fun openReport() {
        val u = _ui.value
        val date = u.date ?: return
        if (u.route != null || !date.endsEnabled) return
        change { it.copy(route = EndRoute.Report, step = EndStep.Menu, failed = false) }
        analytics?.report(DateEndAnalytics.problemReportOpened(date.id, u.checkedIn, u.met, minutesVsStart(date.meetAt, u.now)))
    }

    /**
     * A menu row. The event goes out on the tap, before K; then the step. B's Yes and No fire `wrapup_outcome_selected`
     * (never when met for a fact: B is not drawn then); Report's rows fire `problem_category_selected`, and without your own
     * I'm here lead to K instead of their step.
     */
    fun pick(option: EndOption) {
        val u = _ui.value
        val date = u.date ?: return
        val route = u.route ?: return
        if (u.step != EndStep.Menu || u.ending) return
        when (route) {
            EndRoute.Wrap -> {
                if (u.met || option == EndOption.Uncomfortable) return
                analytics?.report(DateEndAnalytics.wrapupOutcomeSelected(date.id, option, u.checkedIn))
                change { it.copy(step = endStepFor(option), failed = false) }
            }
            EndRoute.Report -> {
                if (option !in reportOptions(u.met, u.checkedIn, u.firstWindow)) return
                analytics?.report(DateEndAnalytics.problemCategorySelected(date.id, option, u.checkedIn))
                change { it.copy(step = if (u.checkedIn) endStepFor(option) else EndStep.First, failed = false) }
            }
        }
    }

    /** The guide's end button: G, from meet + 10. Before it the button is disabled and this is a no-op. */
    fun confirmWait() {
        val u = _ui.value
        if (!u.visible || u.step != EndStep.Guide || u.ending || !u.noShowOpen) return
        change { it.copy(step = EndStep.NoShow, failed = false) }
    }

    /** `Message {name}`: the sheet closes and the host opens the chat. Hidden while the chat is locked. */
    fun message() {
        val u = _ui.value
        if (!u.visible || u.step != EndStep.Guide || u.ending || !messageShown(u.chatOpen)) return
        change { closed(it).copy(openChat = true) }
    }

    /**
     * `Back`, C's `Cancel` (D's closes: nothing is behind it), G's `Back`, `Not now` and the scrim on E / F, G, K and L: one step
     * up. On a menu it is [close].
     */
    fun back() {
        val u = _ui.value
        if (u.route == null || u.ending) return
        when (u.step) {
            EndStep.Menu -> close()
            EndStep.Met -> if (u.met) close() else change { it.copy(step = EndStep.Menu, failed = false) }
            EndStep.NoShow -> change { it.copy(step = EndStep.Guide, failed = false) }
            EndStep.Guide, EndStep.Uncomfortable, EndStep.First -> change { it.copy(step = EndStep.Menu, failed = false) }
        }
    }

    /** `Cancel`, the scrim or a swipe-down on a menu or C / D. Nothing is stored. Inert while an end is in flight. */
    fun close() {
        val u = _ui.value
        if (u.route == null || u.ending) return
        change { closed(it) }
    }

    /**
     * The other person ended this date (Date 08): the sheet closes whatever it is doing, including while an end of ours is in
     * flight (that call finishes on its own: a 409 re-reads into the same screen), and nothing of it stays saved, so it cannot come
     * back after a process death. Not a dismissal: nothing is reported.
     */
    fun discardForPartnerEnd() {
        if (_ui.value.route == null) return
        change { closed(it).copy(failed = false) }
    }

    /** The CTA of C / D, G or L: end the date. Inert while one is already in flight. */
    fun end() {
        val u = _ui.value
        val date = u.date ?: return
        val route = u.route ?: return
        if (u.ending) return
        val reason = endReasonFor(u.step) ?: return
        val entry = if (route == EndRoute.Report) EndEntry.Report else EndEntry.EndDateBar
        // `failed` stays set while a retry is in flight: the box above the CTA does not leave and come back, and the
        // layout does not jump. It goes with the success (the sheet closes) and a second failure keeps it.
        change { it.copy(ending = true) }
        viewModelScope.launch {
            when (val r = store.end(date.id, reason, entry)) {
                is EndDateResult.Ended -> change { closed(it).copy(landed = r.outcome) }
                is EndDateResult.Refused -> refused(r.code)
                is EndDateResult.Failed -> change { it.copy(ending = false, failed = true) }
            }
        }
    }

    /** R5: each server refusal and what the client does with it. Every one but an unknown code re-reads the date. */
    private fun refused(code: String) {
        val route = _ui.value.route
        when (code) {
            "before_no_show_time" -> {
                change { it.copy(ending = false, failed = false, step = EndStep.Guide) }
                reread()
            }
            "not_checked_in" -> {
                // Report goes back to its menu, Wrap (whose bar needs your own I'm here) closes.
                if (route == EndRoute.Report) change { it.copy(ending = false, failed = false, step = EndStep.Menu, checkedIn = false) }
                else change { closed(it).copy(checkedIn = false) }
                reread()
            }
            "date_not_active", "before_meet", "met_for_a_fact", REFUSED_NOT_FOUND -> {
                change { closed(it) }
                reread()
            }
            // Unknown: the person cannot tell it from a failure, and a retry is the honest answer.
            else -> change { it.copy(ending = false, failed = true) }
        }
    }

    /** `Stay for now` on L: an internal flag, one more each tap; the sheet closes and the date continues. */
    fun stay() {
        val u = _ui.value
        val date = u.date ?: return
        if (!u.visible || u.step != EndStep.Uncomfortable || u.ending) return
        change { closed(it) }
        // Not awaited: the person is not kept waiting on evidence, and a failed flag shows nothing (the ticket).
        workScope.launch { store.flagDiscomfort(date.id) }
    }

    /**
     * K's `I'm here`, inside the window: the whole sheet closes and the host starts Date 03's I'm here with entry `report`.
     * Nothing resumes afterwards (the reference: `onClose(); onImHere()`). Outside the window K has no button.
     */
    fun imHereFirst() {
        val u = _ui.value
        if (u.step != EndStep.First || u.ending || !u.firstCanTap) return
        change { closed(it).copy(openImHere = ImHereEntry.Report) }
    }

    /** The host has started I'm here. */
    fun consumeImHere() = change { it.copy(openImHere = null) }

    fun consumeOpenChat() = change { it.copy(openChat = false) }

    fun consumeLanded() = change { it.copy(landed = null) }
}
