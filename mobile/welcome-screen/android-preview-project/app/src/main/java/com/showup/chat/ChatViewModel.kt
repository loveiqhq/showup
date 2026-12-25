/*
 * ChatViewModel.kt
 * ShowUp · the coordinate chat's asynchronous work (SHOWUP-194)
 *
 * One per date, held by the host for the app session, so the thread, a typed draft, the selected chip
 * and the guide survive leaving the chat and coming back. The screens take [ChatUi] and return pixels.
 *
 * ─────────────────────────────────────────────────────────────────────────────
 * THE RULES THIS FILE ENFORCES
 * ─────────────────────────────────────────────────────────────────────────────
 *
 * THE DOCK IS THE PERSON'S. A poll replaces the thread and the date and nothing else: the draft, the
 * selected chip and the guide change only by what the person does. Text typed while a message was
 * sending is kept when it lands.
 *
 * A SEND THAT FAILS STAYS IN THE THREAD (Date 02 J, 9 Nov 2026), unsent, at its foot, and the field is
 * free for the next message. Tapping its line resends it with the same reason and the same id, which
 * the server answers with the first copy if it already has it -- the match receives it once. A poll
 * that finds it sent anyway takes it out of the outbox. `message_sent` fires once, when it is sent.
 *
 * NEW MESSAGES ARRIVE BY POLLING, while the chat is on screen: the date and the thread every
 * [CHAT_POLL_MS], and at once on showing, after a send and on retry. A read that brings the match's
 * messages marks the thread read; so does opening the chat.
 *
 * AN END FROM ANYWHERE SHOWS THE OUTCOME. Agree on the call-off card, Cancel my date on G, the other
 * person's end (found by a poll) or a 409: the sheet closes, the draft goes, the poll stops and
 * [ChatUi.outcome] carries it. A date gone some other way sets [ChatUi.left]. There is no End the date here (SHOWUP-215).
 *
 * NO TEXT IN ANY EVENT. Payloads carry lengths, the chip and whether its draft was edited -- never the
 * text, the draft or the guide.
 */
package com.showup.chat

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.showup.analytics.AnalyticsTracker
import com.showup.change.AgreeResult
import com.showup.change.AgreeSurface
import com.showup.change.ChangeStatus
import com.showup.change.ChangeStore
import com.showup.change.ChangeSuggestion
import com.showup.change.changeKindOf
import com.showup.api.CallFailure
import com.showup.api.Outcome
import com.showup.date.ActiveDate
import com.showup.date.DateRead
import com.showup.date.DateStore
import com.showup.date.EndedOutcome
import com.showup.date.CancelResult
import com.showup.date.CancelStore
import com.showup.date.calloff.AnswerEntry
import com.showup.date.calloff.CallOffAnalytics
import com.showup.date.calloff.CallOffAnswerKind
import com.showup.date.calloff.CallOffLedger
import com.showup.date.calloff.CallOffResult
import com.showup.date.calloff.CallOffStore
import com.showup.date.calloff.InMemoryCallOffLedger
import com.showup.profile.report
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import java.time.Duration
import java.time.Instant
import java.time.ZoneId
import java.util.UUID

/** Everything the chat's screens render, in one value. */
data class ChatUi(
    /** The date, as the last read found it: the header's latest agreed time and place. */
    val date: ActiveDate? = null,
    val now: Instant,
    /**
     * Oldest first: the server's thread, plus anything sent that a read has not returned yet, then the
     * messages whose send failed ([ChatMessage.failed]), at the foot.
     */
    val messages: List<ChatMessage> = emptyList(),
    /** The thread's first read has not landed. */
    val loading: Boolean = true,
    /** Why the first read failed, while there is no thread to show; null once one is. */
    val failed: CallFailure? = null,
    val selected: ChatReason? = null,
    val draft: String = "",
    val guide: Guide = Guide.None,
    val sending: Boolean = false,
    /** The failed messages being resent, by [ChatMessage.clientId]: their line waits. */
    val resending: Set<String> = emptySet(),
    /** Date 11: a call-off request or answer is on its way; the card's buttons are inert. */
    val callOffSending: Boolean = false,
    /** Date 11: the last send did not land; the card shows the chat's send error and retries. */
    val callOffFailed: Boolean = false,
    /** Date 11: the requester moved F to I (Keep the date, Keep my date or the scrim). */
    val callOffKept: Boolean = false,
    /** Date 11 G is open. */
    val cancelSheet: Boolean = false,
    /** G's Cancel my date is on its way. */
    val cancelling: Boolean = false,
    /** H: the last cancel did not land. */
    val cancelFailed: Boolean = false,
    /** The date ended (called off, cancelled from G, or found over): the host routes it. */
    val outcome: EndedOutcome? = null,
    /** The date is gone some other way: the host goes back to the Date screen. */
    val left: Boolean = false,
    /**
     * Date 05: every suggestion of the date, oldest first, from the last read of GET suggestions. Never
     * messages: they send no `message_sent`, arrive with no `message_received` and are not unread.
     */
    val suggestions: List<ChangeSuggestion> = emptyList(),
    /** `I agree` in the thread is on its way, by suggestion id: both buttons are inert. */
    val agreeing: Set<String> = emptySet(),
    /** L: the last `I agree` got no server OK, by suggestion id; the card shows the red line. */
    val agreeFailed: Set<String> = emptySet(),
) {
    val locked: Boolean get() = fieldLocked(selected, guide)
    val canSend: Boolean get() = !sending && com.showup.chat.canSend(draft, locked)

    /**
     * The card the thread draws, or null: the offer only to the sender once she has sent the message (the server's `canCallOff`).
     * None while the "I can't make it today" guide is up or that chip is picked: the guide owns the foot of the thread then.
     */
    val callOffMode: com.showup.date.calloff.CardMode?
        get() = if (guide != Guide.None || selected == ChatReason.CantMakeIt) null
        else date?.let { com.showup.date.calloff.CallOffRules.mode(it, now, callOffKept) }

    /** B, the start grid: no message yet and nothing picked or typed. A chip tap moves to the thread. */
    val start: Boolean get() = messages.isEmpty() && suggestions.isEmpty() && selected == null && draft.isEmpty() && guide == Guide.None

    val countdown: String? get() = date?.let { com.showup.chat.countdown(now, it.meetAt) }
}

class ChatViewModel(
    private val store: ChatStore,
    private val dates: DateStore,
    private val analytics: AnalyticsTracker? = null,
    private val clock: () -> Instant = Instant::now,
    private val zone: () -> ZoneId = ZoneId::systemDefault,
    private val received: ReceivedLedger = InMemoryReceivedLedger(),
    /** Date 05's calls; null where the host has none (the suggestions then stay empty). */
    private val changes: ChangeStore? = null,
    /** Date 11's calls and ledger; null where the host has none (no card then answers anything). */
    private val callOffs: CallOffStore? = null,
    private val cancels: CancelStore? = null,
    private val callOffLedger: CallOffLedger = InMemoryCallOffLedger(),
) : ViewModel() {

    private val _ui = MutableStateFlow(ChatUi(now = clock()))
    val ui: StateFlow<ChatUi> = _ui.asStateFlow()

    private var poll: Job? = null

    /** The last read of the thread. */
    private var read: List<ChatMessage> = emptyList()

    /** Sent this session and not yet in a read: a poll that left before the send must not drop them. */
    private val unconfirmed = mutableListOf<ChatMessage>()

    /** Failed sends, oldest first, until one is resent or a read finds it sent after all. */
    private val outbox = mutableListOf<Unsent>()

    private var visit: Visit? = null
    private var guideShownAt: Instant? = null

    private class Visit(val start: Instant, val entry: ChatEntry) {
        var sent = 0

        /** `chat_opened` has fired: once per visit, once the chat has loaded. */
        var opened = false
    }

    /** A message whose send failed, with what `message_sent` will need once it is sent. */
    private class Unsent(
        val clientId: String,
        val reason: ChatReason?,
        val body: String,
        val prefillEdited: Boolean?,
        val at: Instant,
    ) {
        fun shown() = ChatMessage("unsent:$clientId", reason, body, fromYou = true, sentAt = at, read = null, clientId = clientId, failed = true)
    }

    /**
     * The chat is shown: a visit begins. [date] is what the opening screen read; the first poll
     * replaces it with the latest. A different date than the one held starts afresh.
     */
    fun open(date: ActiveDate, entry: ChatEntry) {
        if (_ui.value.date?.id.let { it != null && it != date.id }) reset()
        val now = clock()
        _ui.update { it.copy(date = date, now = now, left = false, callOffKept = callOffLedger.kept(date.id)) }
        visit = Visit(now, entry)
        // A thread already on screen from an earlier visit is loaded; otherwise the first read reports it.
        if (!_ui.value.loading && _ui.value.failed == null) reportOpened()
        viewModelScope.launch { store.markRead(date.id) }
        onScreen(true)
    }

    /** The chat is on screen, or not (backgrounded, covered). The poll runs only while it is. */
    fun onScreen(visible: Boolean) {
        if (!visible) {
            poll?.cancel()
            poll = null
            return
        }
        val ui = _ui.value
        val id = ui.date?.id ?: return
        if (poll?.isActive == true || ui.outcome != null || ui.left) return
        poll = viewModelScope.launch {
            while (true) {
                // The countdown moves with the clock whether or not the reads land: offline near the
                // meet time it kept `in 0h 3m` after it (the SHOWUP-194 review).
                _ui.update { it.copy(now = clock()) }
                refresh(id)
                delay(CHAT_POLL_MS)
            }
        }
    }

    /** `Try again` on a failed first read. The failure stays on screen until the read answers. */
    fun retry() {
        val id = _ui.value.date?.id ?: return
        if (_ui.value.loading) return
        _ui.update { it.copy(loading = true) }
        viewModelScope.launch { refresh(id) }
    }

    /** The person leaves the chat (back, or a hand-off that replaces it). The visit ends; the dock stays. */
    fun close() {
        onScreen(false)
        val visit = visit ?: return
        this.visit = null
        val id = _ui.value.date?.id ?: return
        analytics?.report(ChatAnalytics.chatClosed(id, visit.sent, seconds(visit.start, clock())))
    }

    /**
     * A chip tap, on the start grid or the dock: selects it and REPLACES the field with its draft.
     * "I can't make it today" has none: it empties the field and locks it behind the guide.
     * [gated]: only the event fires -- `I arrived` before your own I'm here runs the I'm here tap instead (SHOWUP-211).
     */
    fun pick(reason: ChatReason, surface: ChipSurface, gated: Boolean = false) {
        val date = _ui.value.date ?: return
        val now = clock()
        analytics?.report(ChatAnalytics.actionChipUsed(date, reason, surface, now))
        // Gated (Date 03): I'm here answers the tap; nothing is selected, drafted or sent.
        // Date 05's two change chips are the same: a tap opens the picker (the host's route), it is not a
        // draft -- a suggestion is not a message, and the field and the selected chip stay as they were.
        if (gated || changeKindOf(reason) != null) return
        if (reason == ChatReason.CantMakeIt) {
            guideShownAt = now
            _ui.update { it.copy(selected = reason, draft = "", guide = Guide.Locked) }
        } else {
            _ui.update { it.copy(selected = reason, draft = reason.draft.orEmpty(), guide = Guide.None) }
        }
    }

    /** The field changed. A locked field takes nothing; the server's limit is the field's. */
    fun edit(text: String) {
        if (_ui.value.locked) return
        _ui.update { it.copy(draft = text.take(MESSAGE_MAX)) }
    }

    /** `Got it`: the guide collapses to one line and the field opens. The screen focuses it. */
    fun ackGuide() {
        val ui = _ui.value
        val date = ui.date ?: return
        if (ui.guide != Guide.Locked) return
        val now = clock()
        _ui.update { it.copy(guide = Guide.Acked) }
        analytics?.report(ChatAnalytics.cancelGuideAcknowledged(date, seconds(guideShownAt ?: now, now), now))
    }

    /** Send: the trimmed text with the selected chip's reason, or none. */
    fun send() {
        val ui = _ui.value
        val date = ui.date ?: return
        if (!ui.canSend) return
        val draft = ui.draft
        val body = draft.trim()
        val reason = ui.selected
        val isFirst = sentNone(ui)
        val clientId = UUID.randomUUID().toString()
        _ui.update { it.copy(sending = true) }
        viewModelScope.launch {
            val sent = store.send(date.id, reason, body, clientId)
            var landed = sent is Outcome.Ok
            // Refused because the date ended meanwhile: the date read shows the outcome at once, not
            // `Couldn't send` until the next poll. Still on, it was the send that failed: it stays in the
            // thread, and the field is free for the next message -- as after a send that landed. Unless a
            // poll meanwhile brought it: the answer was lost, the message was not, and it shows once.
            if (sent is Outcome.Failed) {
                if (!readDate(date.id)) return@launch
                landed = read.any { it.clientId == clientId }
                if (!landed) outbox += Unsent(clientId, reason, body, prefillEdited(reason, body), clock())
            } else if (sent is Outcome.Ok) {
                unconfirmed += sent.value
            }
            _ui.update { now ->
                // Text typed while it was sending is the person's: only what was sent is cleared.
                val untouched = now.draft == draft && now.selected == reason
                now.copy(
                    messages = shown(),
                    sending = false,
                    selected = if (untouched) null else now.selected,
                    draft = if (untouched) "" else now.draft,
                    guide = if (untouched) Guide.None else now.guide,
                )
            }
            if (landed) reportSent(date, reason, body, prefillEdited(reason, body), isFirst)
            if (sent is Outcome.Ok) refresh(date.id)
        }
    }

    /**
     * A tap on a failed message's line: sends it again with the same reason and id. Once at a time --
     * a second tap while it is on its way sends nothing.
     */
    fun resend(clientId: String) {
        val ui = _ui.value
        val date = ui.date ?: return
        val unsent = outbox.firstOrNull { it.clientId == clientId } ?: return
        if (clientId in ui.resending) return
        val isFirst = sentNone(ui)
        _ui.update { it.copy(resending = it.resending + clientId) }
        viewModelScope.launch {
            val sent = store.send(date.id, unsent.reason, unsent.body, clientId)
            if (sent is Outcome.Failed && !readDate(date.id)) return@launch
            // Sent -- or failed, but a poll meanwhile brought it (see [send]).
            val landed = sent is Outcome.Ok || read.any { it.clientId == clientId }
            if (landed && outbox.remove(unsent)) {
                if (sent is Outcome.Ok) unconfirmed += sent.value
                reportSent(date, unsent.reason, unsent.body, unsent.prefillEdited, isFirst)
            }
            _ui.update { it.copy(messages = shown(), resending = it.resending - clientId) }
            if (sent is Outcome.Ok) refresh(date.id)
        }
    }

    /**
     * `I agree` on a theirs-pending card (L): the server decides, and NOTHING on screen changes until it has.
     * While it is on its way a second tap does nothing. 200: the date, the thread and the suggestions are read
     * again (the system line comes from the server). 409 (no longer pending): the same re-read, no error, no
     * event -- the card shows its real state. No response or 5xx: the red line, and a tap on it or on `I agree`
     * sends it again (a repeat by the receiver is answered 200).
     */
    fun agree(suggestionId: String) {
        val ui = _ui.value
        val date = ui.date ?: return
        val changes = changes ?: return
        val card = ui.suggestions.firstOrNull { it.id == suggestionId } ?: return
        if (card.byYou || card.status != ChangeStatus.Pending || suggestionId in ui.agreeing) return
        _ui.update { it.copy(agreeing = it.agreeing + suggestionId, agreeFailed = it.agreeFailed - suggestionId) }
        viewModelScope.launch {
            when (changes.agree(date.id, suggestionId, AgreeSurface.Thread)) {
                is AgreeResult.Agreed, AgreeResult.Stale -> refresh(date.id)
                is AgreeResult.Failed -> _ui.update { it.copy(agreeFailed = it.agreeFailed + suggestionId) }
            }
            _ui.update { it.copy(agreeing = it.agreeing - suggestionId) }
        }
    }

    // ── Date 11, Call it off together (SHOWUP-215) ───────────────────────────────────────────────

    /** `Call it off together` on the offer: the request is stored; the card turns to B. Inert while sending. */
    fun requestCallOff() {
        val ui = _ui.value
        val date = ui.date ?: return
        val store = callOffs ?: return
        if (ui.callOffSending || ui.callOffMode != com.showup.date.calloff.CardMode.Offer) return
        _ui.update { it.copy(callOffSending = true, callOffFailed = false) }
        lastCallOff = ::requestCallOff
        viewModelScope.launch { settle(date.id, store.request(date.id)) }
    }

    /** `Agree` or `Keep the date` on the received card (D): the server decides, and both places read it. */
    fun answerCallOff(answer: CallOffAnswerKind) {
        val ui = _ui.value
        val date = ui.date ?: return
        val store = callOffs ?: return
        if (ui.callOffSending || ui.callOffMode != com.showup.date.calloff.CardMode.Request) return
        _ui.update { it.copy(callOffSending = true, callOffFailed = false) }
        lastCallOff = { answerCallOff(answer) }
        viewModelScope.launch { settle(date.id, store.answer(date.id, answer, AnswerEntry.Chat)) }
    }

    /** The last request or answer, for the red line's tap to send again. */
    private var lastCallOff: (() -> Unit)? = null

    private suspend fun settle(id: String, result: CallOffResult) {
        when (result) {
            is CallOffResult.Ended -> {
                _ui.update { it.copy(callOffSending = false) }
                ended(result.outcome)
            }
            // The server holds a state: ours is stale (a 409). Show what it says now, with no error.
            // A stored request is applied at once -- no stale offer with live buttons -- and the sending flag stays up until the
            // read has settled.
            is CallOffResult.Request -> {
                _ui.update { it.copy(date = it.date?.copy(callOff = result.callOff, canCallOff = false)) }
                refresh(id)
                _ui.update { it.copy(callOffSending = false) }
            }
            is CallOffResult.Refused -> {
                refresh(id)
                _ui.update { it.copy(callOffSending = false) }
            }
            is CallOffResult.Failed -> _ui.update { it.copy(callOffSending = false, callOffFailed = true) }
        }
    }

    /** The card's red line: sends the last request or answer again. */
    fun retryCallOff() {
        if (!_ui.value.callOffFailed) return
        val again = lastCallOff
        if (again == null) { dismissCallOffFailure(); return }
        again()
        // The guarded action declined to run (the mode moved on): the line has nothing to retry.
        if (!_ui.value.callOffSending) dismissCallOffFailure()
    }

    fun dismissCallOffFailure() = _ui.update { it.copy(callOffFailed = false) }

    /** `Keep the date` on F: the card moves to I; the date goes ahead and the offer never returns. */
    fun keepAfterDecline() {
        val date = _ui.value.date ?: return
        callOffLedger.markKept(date.id)
        _ui.update { it.copy(callOffKept = true, cancelSheet = false, cancelFailed = false) }
    }

    /** `Cancel my date` on F: G opens. */
    fun openCancelSheet() {
        val ui = _ui.value
        val date = ui.date ?: return
        if (ui.callOffMode != com.showup.date.calloff.CardMode.Declined || ui.cancelSheet) return
        _ui.update { it.copy(cancelSheet = true, cancelFailed = false) }
        val minutes = Duration.between(clock(), date.meetAt).toMinutes().toInt()
        analytics?.report(CallOffAnalytics.cancelConfirmShown(date.id, minutes))
    }

    /** `Keep my date`, the scrim or back on G: closes it and the requester has kept the date (I). Not while a cancel runs. */
    fun keepFromSheet() {
        if (_ui.value.cancelling) return
        keepAfterDecline()
    }

    /** `Cancel my date` on G: Date 07's cancel with `calloff_card` and the requester's own message. Inert while it runs. */
    fun confirmCancel() {
        val ui = _ui.value
        val date = ui.date ?: return
        val store = cancels ?: return
        if (!ui.cancelSheet || ui.cancelling) return
        val message = com.showup.date.calloff.CallOffRules.cancelMessage(ui.messages)
        _ui.update { it.copy(cancelling = true, cancelFailed = false) }
        viewModelScope.launch {
            when (val result = store.cancelFromCallOff(date.id, message)) {
                is CancelResult.Cancelled -> {
                    _ui.update { it.copy(cancelling = false, cancelSheet = false) }
                    ended(result.outcome)
                }
                // A refusal: the server holds another state (the other person agreed, or the time passed). Close G, show it.
                is CancelResult.Refused -> {
                    _ui.update { it.copy(cancelling = false, cancelSheet = false) }
                    refresh(date.id)
                }
                is CancelResult.Failed -> _ui.update { it.copy(cancelling = false, cancelFailed = true) }
            }
        }
    }

    /** The date, then the thread. The dock is never touched. */
    private suspend fun refresh(id: String) {
        if (!readDate(id)) return
        when (val thread = store.thread(id)) {
            is Outcome.Ok -> {
                val read = thread.value
                this.read = read
                unconfirmed.removeAll { sent -> read.any { it.id == sent.id } }
                // A failed send the server has after all: its answer was lost, the message was not.
                val landed = outbox.filter { unsent -> read.any { it.clientId == unsent.clientId } }
                outbox -= landed.toSet()
                val messages = shown()
                // Not yet reported on this phone, in an earlier launch either: once per message.
                val reported = received.reported(id)
                val arrived = messages.filter { !it.fromYou && it.id !in reported }
                _ui.update { it.copy(messages = messages, loading = false, failed = null, now = clock()) }
                reportOpened()
                val date = _ui.value.date
                if (date != null) landed.forEach { reportSent(date, it.reason, it.body, it.prefillEdited, isFirst = null) }
                arrived.forEach { analytics?.report(ChatAnalytics.messageReceived(id, it.reason, it.body.length)) }
                received.record(id, arrived.map { it.id })
                if (arrived.isNotEmpty()) store.markRead(id)
            }
            // A failed re-read keeps the thread on screen: a dropped connection is not an empty chat.
            is Outcome.Failed -> _ui.update { if (it.loading) it.copy(loading = false, failed = thread.why) else it }
        }
        readSuggestions(id)
    }

    /** One more request per poll. A failed read keeps the cards on screen, as a failed thread read does. */
    private suspend fun readSuggestions(id: String) {
        val read = changes?.suggestions(id) as? Outcome.Ok ?: return
        _ui.update { ui ->
            val pending = read.value.filter { it.status == ChangeStatus.Pending }.map { it.id }.toSet()
            ui.copy(suggestions = read.value, agreeFailed = ui.agreeFailed intersect pending)
        }
    }

    /**
     * Reads the date: the latest agreed time and place, or its end. False once the chat is over -- ended
     * (the outcome shows) or gone some other way ([ChatUi.left]). A failed read changes nothing.
     */
    private suspend fun readDate(id: String): Boolean {
        val read = dates.active(zone().id)
        if (read is Outcome.Ok) {
            when (val found = read.value) {
                is DateRead.Active -> if (found.date.id == id) {
                    _ui.update {
                        val next = it.copy(date = found.date, now = clock(), callOffKept = callOffLedger.kept(found.date.id))
                        // A failure belongs to the mode it happened in: the server moved the card on, so the red line goes.
                        if (next.callOffMode != it.callOffMode) next.copy(callOffFailed = false) else next
                    }
                } else {
                    leave()
                }
                is DateRead.Ended -> if (found.outcome.dateId == id) ended(found.outcome) else leave()
                DateRead.None -> leave()
            }
        }
        return _ui.value.outcome == null && !_ui.value.left
    }

    private fun ended(outcome: EndedOutcome) {
        poll?.cancel()
        poll = null
        _ui.update {
            it.copy(
                outcome = outcome, cancelSheet = false, cancelling = false, callOffSending = false,
                draft = "", selected = null, guide = Guide.None, sending = false,
            )
        }
    }

    /**
     * The Date screen found the end first (Date 08 / 09 over a chat that never saw it): what was being written goes, as
     * [ended] does, and nothing is sent. The chat is left through navigation; this model is the host's for the session.
     */
    fun discardForPartnerEnd() {
        _ui.update {
            it.copy(
                cancelSheet = false, cancelling = false, callOffSending = false,
                draft = "", selected = null, guide = Guide.None, sending = false,
            )
        }
    }

    private fun leave() {
        poll?.cancel()
        poll = null
        _ui.update { it.copy(left = true, cancelSheet = false, cancelling = false, sending = false) }
    }

    /** What the thread shows: the last read, what was sent since, then the failed sends. */
    private fun shown(): List<ChatMessage> =
        read + unconfirmed.filter { sent -> read.none { it.id == sent.id } } + outbox.map { it.shown() }

    /** No message of this person's has been sent yet: `is_first` for the next. */
    private fun sentNone(ui: ChatUi): Boolean = ui.messages.none { it.fromYou && !it.failed }

    /**
     * `message_sent`, once per message, when it was actually sent. [isFirst] null: worked out now, for a
     * failed send a read found landed -- the first of this person's if it is the only one.
     */
    private fun reportSent(date: ActiveDate, reason: ChatReason?, body: String, edited: Boolean?, isFirst: Boolean?) {
        visit?.let { it.sent++ }
        val latest = _ui.value.date ?: date
        val first = isFirst ?: (read.count { it.fromYou } <= 1)
        analytics?.report(ChatAnalytics.messageSent(latest, reason, body.length, edited, first, clock()))
    }

    /** `chat_opened`, once per visit, once the chat has loaded -- never for a failed first load. */
    private fun reportOpened() {
        val visit = visit ?: return
        val date = _ui.value.date ?: return
        if (visit.opened) return
        visit.opened = true
        // The tutorial comes before the first open of each date's chat, so arriving from it is the first.
        analytics?.report(ChatAnalytics.chatOpened(date, visit.entry, isFirst = visit.entry == ChatEntry.Tutorial, clock()))
    }

    private fun reset() {
        poll?.cancel()
        poll = null
        read = emptyList()
        unconfirmed.clear()
        outbox.clear()
        visit = null
        guideShownAt = null
        _ui.value = ChatUi(now = clock())
    }

    private fun seconds(from: Instant, to: Instant): Int = Duration.between(from, to).seconds.coerceAtLeast(0).toInt()
}
