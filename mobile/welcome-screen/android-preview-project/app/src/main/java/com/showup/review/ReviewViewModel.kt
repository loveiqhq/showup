/*
 * ReviewViewModel.kt
 * ShowUp · Review 01's owner, one per date and account (SHOWUP-203)
 *
 * Holds the answers, the send and its failure. The screen is a function from [ReviewUi] to pixels.
 *
 * RULES THIS FILE ENFORCES
 *
 *  - ANSWERS ARE NOT PERSISTED. "App killed mid-review: nothing is stored until Send review; the review reopens empty." No
 *    SavedStateHandle, no disk: a new process builds a new model. A configuration change keeps the model, so a rotation keeps
 *    the answers.
 *  - ONE SEND AT A TIME. A tap while [SendState.Sending] does nothing, and so does a tap on an incomplete review or one
 *    already sent.
 *  - A FAILURE KEEPS EVERY ANSWER and the button live. [ReviewUi.errorShown] is true only while the last send failed, so the
 *    box goes on the NEXT tap of Send review (which moves to Sending) and comes back only on a second failure. Like the
 *    reference it shows only while the review is complete.
 *  - TRACKING: [onShown] is the only event source. An answer tap, a charm, Why we ask, What happens next and a failure fire
 *    nothing.
 *  - ONE MODEL SERVES ONE ACCOUNT AND ONE DATE. [load] compares both, so a model reached with another account's subject
 *    starts empty and the first account's typed answers are gone from its view. The host also keys the model by both.
 *  - THE MOUNT EVENTS FIRE ONCE PER MOUNT, AND THE FLAG LIVES HERE: a rotation keeps the model (nothing refires), a process
 *    kill loses it (a reopen fires again, as the ticket says), and the screen calls [resetShown] when the route is genuinely
 *    left, so coming back fires again.
 *  - [onSent] is the routing seam: the host sets it to land on Search (D1). It is called once per successful send.
 */
package com.showup.review

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.showup.analytics.AnalyticsTracker
import com.showup.api.Outcome
import com.showup.profile.ProfileScreen
import com.showup.profile.report
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

enum class SendState { Idle, Sending, Failed }

/** The closed date's own values the copy binds to: the match's first name, the latest agreed place and meet time. */
data class ReviewSubject(
    val dateId: String,
    /** The signed-in account: answers belong to one account and one date. */
    val accountId: String,
    val name: String,
    val place: String,
    /** The meet time as the person reads it, already in the device's 12 h / 24 h setting. */
    val time: String,
    /** Registry section 43 `end_reason`, for `review_variant_shown`. */
    val endReason: String,
)

data class ReviewUi(
    val subject: ReviewSubject? = null,
    val answers: ReviewAnswers = ReviewAnswers(),
    val sendState: SendState = SendState.Idle,
    /** The server stored the review: the host routes on. */
    val sent: Boolean = false,
) {
    val complete: Boolean get() = complete(answers)

    /** Send review is live when everything shown is answered and nothing is in flight. */
    val sendEnabled: Boolean get() = complete && sendState != SendState.Sending && !sent

    /** The error box above the button: the last send failed and the review is still complete. */
    val errorShown: Boolean get() = sendState == SendState.Failed && complete

    val case: WhatHappensCase get() = whatHappensCase(answers)
}

class ReviewViewModel(
    private val repository: ReviewRepository,
    private val analytics: AnalyticsTracker? = null,
) : ViewModel() {

    private val _ui = MutableStateFlow(ReviewUi())
    val ui: StateFlow<ReviewUi> = _ui.asStateFlow()

    /** Where Send review lands (D1). Set by the host; called once, after the server stored the review. */
    var onSent: (() -> Unit)? = null

    /** The host's composition is gone: drop the callback so a late reply cannot route a screen that is no longer there. Task 5 calls it on dispose. */
    fun clearOnSent() {
        onSent = null
    }

    /**
     * The review of [subject]'s date is up. The same account and date again keeps what is typed (a recomposition is not a
     * new review); another date or another account starts empty, and its mount events are due again.
     */
    fun load(subject: ReviewSubject) {
        _ui.update {
            val held = it.subject
            if (held != null && held.dateId == subject.dateId && held.accountId == subject.accountId) {
                it.copy(subject = subject)
            } else {
                shownFired = false
                ReviewUi(subject = subject)
            }
        }
    }

    /** True once this mount's events went out; see [onShown]. */
    private var shownFired = false

    /** The review route is genuinely left (not a rotation): the next [onShown] fires again. */
    fun resetShown() {
        shownFired = false
    }

    /**
     * The screen was mounted: `screen_viewed` and `review_variant_shown`, on EVERY mount, a reopen before sending included.
     * "A mount" is the screen entering composition: the screen calls this once from a `LaunchedEffect(dateId)` guarded by a
     * `rememberSaveable` flag, so leaving and coming back fires again and a rotation does not. [referrer] is the Date
     * 06 / 08 / 09 screen, null on a cold start. Nothing before [load].
     */
    fun onShown(referrer: ProfileScreen?) {
        val subject = _ui.value.subject ?: return
        if (shownFired) return
        shownFired = true
        analytics?.report(ReviewAnalytics.screenViewed(referrer))
        analytics?.report(ReviewAnalytics.variantShown(subject.dateId, subject.endReason))
    }

    private fun change(block: (ReviewAnswers) -> ReviewAnswers) = _ui.update { it.copy(answers = block(it.answers)) }

    fun selfAttendance(v: Attendance) = change { it.withSelfAttendance(v) }
    fun partnerAttendance(v: Attendance) = change { it.withPartnerAttendance(v) }
    fun metPlace(v: YesNo) = change { it.withMetPlace(v) }
    fun placeText(v: String) = change { it.withPlaceText(v) }
    fun metTime(v: YesNo) = change { it.withMetTime(v) }
    fun timeText(v: String) = change { it.withTimeText(v) }
    fun vibe(row: Int) = change { it.withVibe(row) }
    fun toggleCharm(id: String) = change { it.withCharmToggled(id) }

    /** Send review. Inert while a send is in flight, when the review is not complete or when it is already sent. */
    fun send() {
        // One atomic step: the check and the move to Sending are the same update, so two taps can never both pass it.
        var started: ReviewUi? = null
        _ui.update { cur ->
            if (cur.subject != null && cur.sendEnabled) {
                started = cur
                cur.copy(sendState = SendState.Sending)
            } else {
                started = null
                cur
            }
        }
        val begun = started ?: return
        val subject = begun.subject ?: return
        val body = toSubmitBody(begun.answers)
        if (body == null) {
            _ui.update { it.copy(sendState = SendState.Idle) }
            return
        }
        viewModelScope.launch {
            when (repository.submit(subject.dateId, body)) {
                is Outcome.Ok -> {
                    _ui.update { it.copy(sendState = SendState.Idle, sent = true) }
                    onSent?.invoke()
                }
                is Outcome.Failed -> _ui.update { it.copy(sendState = SendState.Failed) }
            }
        }
    }
}
