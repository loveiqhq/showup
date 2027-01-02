/*
 * DateViewModel.kt
 * ShowUp · the Date screen's asynchronous work (SHOWUP-193)
 *
 * The screen loads, re-reads on every foreground and changes state with the clock, which is the
 * trigger CLAUDE.md names for a ViewModel. The screen itself stays a function from [DateUi] to
 * pixels.
 *
 * ─────────────────────────────────────────────────────────────────────────────
 * THE RULES THIS FILE ENFORCES
 * ─────────────────────────────────────────────────────────────────────────────
 *
 * A VISIT IS REPORTED ONCE, WHEN THE DATE IS KNOWN. `screen_viewed` and `date_screen_viewed` need the
 * date's id and state, so [arrived] marks a visit and the first read that lands reports it. A second
 * [arrived] before that does not report twice.
 *
 * THE UNLOCK IS THE CLOCK'S, AND IT IS SILENT. [tick] moves `now`; the state is derived from it, so
 * A becomes B at meet − 1:30 in place, with no reload and no event -- the server's
 * `coordinate_unlocked` is the record of that moment.
 *
 * EVERY FOREGROUND RE-READS, so an agreed change of time or place (Date 05) lands in place, and no
 * date on the re-read means it ended elsewhere: [DateUi.left] tells the host to leave. A FAILED
 * re-read keeps what is on screen -- a dropped connection is not a cancelled date.
 */
package com.showup.date

import com.showup.change.AnswerResult
import com.showup.change.AgreeSurface
import com.showup.change.ChangeStore
import com.showup.chat.ChipSurface
import com.showup.chat.ChatReason
import com.showup.chat.ChatAnalytics
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.showup.analytics.AnalyticsTracker
import com.showup.api.CallFailure
import com.showup.api.Outcome
import com.showup.designsystem.Motion
import com.showup.profile.ProfileAnalytics
import com.showup.profile.ProfileScreen
import com.showup.profile.report
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import java.time.Instant
import java.time.ZoneId

/** Everything the Date screen renders, in one value. */
data class DateUi(
    val date: ActiveDate? = null,
    val now: Instant,
    val loading: Boolean = true,
    /** Why the last read failed, while nothing is on screen; null once a date is shown. */
    val failed: CallFailure? = null,
    /** The Copy pill reads `Copied`. */
    val copied: Boolean = false,
    /** The date is gone (ended or cancelled elsewhere): the host leaves the screen. */
    val left: Boolean = false,
    /**
     * The date ended in the chat and the viewer has not seen it (SHOWUP-194): the host shows G or H.
     * [date] stays as it was, for the match's face on that screen.
     */
    val ended: EndedOutcome? = null,
    /** `I agree` on the request card is on its way (Date 05 L): both buttons are inert and `I agree` sits at .6. */
    val agreeing: Boolean = false,
    /** Date 11 E: `Keep the date` or `Agree` is on its way; both buttons are inert. */
    val callOffSending: Boolean = false,
    /** E: the last answer got no server OK; the card shows the chat's send error and the tap that sends it again. */
    val callOffFailed: Boolean = false,
    /** The last `I agree` on the card got no server OK: the red line shows, and nothing else has changed. */
    val agreeFailed: Boolean = false,
    /** Date 03 N: the other person's I'm here this phone cleared (`Open chat` on the card), for [date]; null is none. */
    val arrivalSeenAt: Instant? = null,
) {
    val state: DateState? get() = date?.let { dateState(now, it.unlockAt, it.unread, it.coordinateOpen) }

    /** Date 03 N: when the other person's I'm here was stored, while its card shows ([arrivalCard]); null: no card. */
    val arrival: Instant? get() = date?.let { arrivalCard(it, arrivalSeenAt) }
}

class DateViewModel(
    private val repo: DateStore,
    private val analytics: AnalyticsTracker? = null,
    private val clock: () -> Instant = Instant::now,
    private val zone: () -> ZoneId = ZoneId::systemDefault,
    /** Date 05's calls; null where nothing agrees (the card's `I agree` then does nothing). */
    private val changes: ChangeStore? = null,
    /** Date 11's calls; null where nothing answers (E's buttons then do nothing). */
    private val callOffs: com.showup.date.calloff.CallOffStore? = null,
) : ViewModel() {

    private val _state = MutableStateFlow(DateUi(now = clock()))
    val state: StateFlow<DateUi> = _state.asStateFlow()

    /** A visit waiting for its first read, and where it came from. */
    private var pendingVisit: Visit? = null

    /** The screen this one opened over itself -- the match's profile, the chat -- for the next arrival. */
    private var opened: ProfileScreen? = null
    private var copiedJob: Job? = null
    private var poll: Job? = null
    // A poll started before a suggestion may finish after the foreground refresh.
    // Order successful reads so the old response cannot restore Cancel my date.
    private var issuedRead = 0L
    private var appliedRead = 0L

    /** N's I'm here this phone cleared, by date: a read that brings no newer one never shows the card again. */
    private var cleared: Pair<String, Instant>? = null

    private class Visit(val referrer: ProfileScreen?)

    /**
     * The screen is on screen (from launch, a match, or back from a pushed screen): one visit. [referrer]
     * is the flow screen the host came from; back from a screen this one opened ([leftFor]), that screen
     * is the one before instead -- the host's flow screen is still the one before the Date screen.
     */
    fun arrived(referrer: ProfileScreen?) {
        // An arrival is never a leave: whether the date is gone is the read's to say. Without this a
        // second date in the same process arrived with the last one's `left` and was bounced off.
        _state.update { it.copy(left = false) }
        val before = opened ?: referrer
        opened = null
        if (pendingVisit != null) return
        pendingVisit = Visit(before)
        read()
    }

    /**
     * The Date screen opened [screen] over itself: the match's read-only profile, the chat's tutorial or the
     * chat. Coming back, that is `screen_viewed`'s `referrer_screen_id` (the SHOWUP-193 review).
     */
    fun leftFor(screen: ProfileScreen) {
        opened = screen
    }

    /** The app came back to the foreground: re-read, report nothing. */
    fun foreground() = read()

    /**
     * The launch read already found [date]: draw it at once rather than a blank frame while the
     * screen reads it again. Reports nothing -- the visit is [arrived]'s, from its own read.
     */
    fun seed(date: ActiveDate) {
        appliedRead = ++issuedRead
        pendingVisit = null
        // Replaces a stale date (the one before, after it went away): the seed is the newer read.
        _state.update { it.copy(date = date, arrivalSeenAt = seenFor(date), now = clock(), loading = false, failed = null, left = false, ended = null) }
    }

    /** The chat read [date] later than this model did: its picker opens on the time that binds now (SHOWUP-221). */
    fun hold(date: ActiveDate) {
        if (_state.value.date?.id != date.id) return
        appliedRead = ++issuedRead
        _state.update { it.copy(date = date) }
        // The read a visit was waiting for is now an older one: ask again, or the visit is never reported.
        if (pendingVisit != null) read()
    }

    /** `Try again` on the failed state: read again, the visit still waiting for it. */
    fun retry() {
        // The message stays up while it reads, and a second tap meanwhile reads nothing (9 Nov 2026).
        if (_state.value.loading) return
        _state.update { it.copy(loading = true) }
        read()
    }

    /**
     * The screen is on screen, or not. While it is, the date is read again every [DATE_POLL_MS], so the
     * match's End date reaches this phone within seconds. Reads report nothing.
     */
    fun onScreen(visible: Boolean) {
        poll?.cancel()
        poll = if (visible) {
            viewModelScope.launch {
                while (true) {
                    delay(DATE_POLL_MS)
                    read()
                }
            }
        } else {
            null
        }
    }

    /** `Open the chat` stamped the tutorial seen on the server; the held date says so at once. */
    fun chatTutorialSeen() = _state.update { it.copy(date = it.date?.copy(chatTutorialSeen = true)) }

    /**
     * `Open chat` on the other person's "{name} is here" card (Date 03 N): it clears now and stays cleared for this
     * session -- the server keeps the fact (`imHere.partnerHereAt` never goes away), so the clearing is this phone's.
     * The chat-read stamp is sent once (one try is enough: opening the chat stamps the same field). [shown] is the
     * card's time as the screen drew it -- the host's view may know of the other person's I'm here before this
     * model's next read does (a scan just stored it) -- and defaults to this model's own.
     */
    fun arrivalSeen(shown: Instant? = null) {
        val ui = _state.value
        val date = ui.date ?: return
        val at = shown ?: ui.arrival ?: return
        cleared = date.id to at
        _state.update { it.copy(arrivalSeenAt = at) }
        viewModelScope.launch { repo.markArrivalSeen(date.id) }
    }

    /** What this phone cleared of [date]'s N, if anything: another date clears nothing. */
    private fun seenFor(date: ActiveDate): Instant? = cleared?.takeIf { it.first == date.id }?.second

    /** G or H has been seen and left: no date is held, so Search, Likes and Instant open again. */
    fun outcomeShown() {
        appliedRead = ++issuedRead
        pendingVisit = null
        _state.update { it.copy(date = null, ended = null, left = false, failed = null) }
    }

    /**
     * `I agree` on the request card (Date 05 R22): the server decides, and NOTHING on screen changes until it has.
     * Agreed or 409 (it is no longer pending): read the date again, which clears the card or shows its real state --
     * no error and no event here, the server fired its own. No response or 5xx: the red line, retried by a tap on it
     * or on `I agree`. Both buttons stay inert while it is on its way, through the re-read.
     */
    fun agreeRequest() {
        val store = changes ?: return
        val ui = _state.value
        val date = ui.date ?: return
        val request = date.changeRequest ?: return
        if (ui.agreeing) return
        _state.update { it.copy(agreeing = true, agreeFailed = false) }
        viewModelScope.launch {
            try {
                when (store.agree(date.id, request.id, AgreeSurface.CoordinateCard)) {
                    is AnswerResult.Done, AnswerResult.Stale -> readNow(++issuedRead)
                    is AnswerResult.Failed -> _state.update { it.copy(agreeFailed = true) }
                }
            } finally {
                _state.update { it.copy(agreeing = false) }
            }
        }
    }

    /**
     * `Keep the date` or `Agree` on the call-off card (E), entry `date_screen`. Inert while it is on its way. Whatever the server
     * answers -- the new state, the end, or a 409 for a state it holds already -- the date is read again and shows what it says.
     */
    fun answerCallOff(answer: com.showup.date.calloff.CallOffAnswerKind) {
        val store = callOffs ?: return
        val ui = _state.value
        val date = ui.date ?: return
        if (ui.callOffSending || date.callOffRequest == null) return
        _state.update { it.copy(callOffSending = true, callOffFailed = false) }
        lastCallOffAnswer = answer
        viewModelScope.launch {
            try {
                when (val result = store.answer(date.id, answer, com.showup.date.calloff.AnswerEntry.DateScreen)) {
                    // Keep: the card turns to I at once, then the read confirms it.
                    is com.showup.date.calloff.CallOffResult.Request ->
                        _state.update { it.copy(date = it.date?.copy(callOff = result.callOff)) }
                    // Agree lands on J or K through the read (the ended outcome); a refusal (any 409 or 404): the server holds
                    // another state, and the read shows it with no error.
                    is com.showup.date.calloff.CallOffResult.Ended, is com.showup.date.calloff.CallOffResult.Refused -> Unit
                    is com.showup.date.calloff.CallOffResult.Failed -> {
                        _state.update { it.copy(callOffFailed = true) }
                        return@launch
                    }
                }
                readNow(++issuedRead)
            } finally {
                _state.update { it.copy(callOffSending = false) }
            }
        }
    }

    private var lastCallOffAnswer: com.showup.date.calloff.CallOffAnswerKind? = null

    /** The send error's tap: the same answer again. */
    fun retryCallOff() {
        val last = lastCallOffAnswer ?: return
        if (_state.value.callOffFailed) answerCallOff(last)
    }

    /** The clock moved. The state follows it; nothing is reported. */
    fun tick() = _state.update { it.copy(now = clock()) }

    /**
     * A change tile on the locked card (5 Nov 2026): `action_chip_used` with `surface: coordinate_card`, the
     * same event as the chat's chips -- never `date_quick_action_tapped`. The Date 05 picker opens after it.
     */
    fun changeTile(reason: ChatReason) {
        val date = _state.value.date ?: return
        analytics?.report(ChatAnalytics.actionChipUsed(date, reason, ChipSurface.CoordinateCard, clock()))
    }

    fun quickAction(action: QuickAction) {
        val date = _state.value.date ?: return
        analytics?.report(DateAnalytics.quickActionTapped(date, action, clock()))
    }

    /** Copy was tapped: `Copied` for [Motion.COPIED], restarted by another tap. */
    fun copied() {
        copiedJob?.cancel()
        _state.update { it.copy(copied = true) }
        copiedJob = viewModelScope.launch {
            delay(Motion.COPIED.toLong())
            _state.update { it.copy(copied = false) }
        }
    }

    private fun read() {
        val request = ++issuedRead
        viewModelScope.launch { readNow(request) }
    }

    private suspend fun readNow(request: Long) {
        val answer = repo.active(zone().id)
        if (request <= appliedRead) return
        if (answer is Outcome.Ok) appliedRead = request
        val now = clock()
        when (answer) {
            is Outcome.Ok -> when (val read = answer.value) {
                is DateRead.Active -> {
                    // `left` back to false: a new date after one that went away is shown, not left. The red line
                    // belongs to the request it failed on: a read that brings none, or another, drops it.
                    _state.update {
                        it.copy(
                            date = read.date, arrivalSeenAt = seenFor(read.date), now = now, loading = false, failed = null, left = false, ended = null,
                            agreeFailed = it.agreeFailed && read.date.changeRequest?.id == it.date?.changeRequest?.id,
                        )
                    }
                    reportVisit(read.date, now)
                }
                is DateRead.Ended -> _state.update { it.copy(now = now, loading = false, failed = null, ended = read.outcome) }
                DateRead.None -> _state.update { it.copy(now = now, loading = false, failed = null, left = true) }
            }
            // A failure is shown only where nothing else is: a dropped poll under a date on screen
            // left one behind, and after the date the next visit opened on `Couldn't load your date`.
            is Outcome.Failed -> _state.update { it.copy(now = now, loading = false, failed = if (it.date == null) answer.why else null) }
        }
    }

    private fun reportVisit(date: ActiveDate, now: Instant) {
        val visit = pendingVisit ?: return
        pendingVisit = null
        analytics?.report(ProfileAnalytics.screenViewed(ProfileScreen.DateScreen, visit.referrer))
        val state = dateState(now, date.unlockAt, date.unread, date.coordinateOpen)
        analytics?.report(DateAnalytics.dateScreenViewed(date, state, now, arrivalCard(date, seenFor(date))))
    }
}
