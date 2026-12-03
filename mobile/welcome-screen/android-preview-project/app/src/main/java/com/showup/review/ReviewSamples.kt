/*
 * ReviewSamples.kt
 * ShowUp · Review 01 as plain values, for the States frames, the fit sweeps and the evidence (SHOWUP-203)
 *
 * Every frame the ticket names, built from [ReviewUi] the way the model would hold it, so a picture and a live screen can
 * never differ in what they are given. Leonie, Cafe Krone and 19:00 are the kit's own values.
 */
package com.showup.review

import androidx.compose.foundation.ScrollState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember

object ReviewSamples {
    const val NAME = "Leonie"
    const val PLACE = "Cafe Krone"
    const val TIME = "19:00"

    /** Three charms picked: enough to show the selected state without hiding the unselected one. */
    val CHARMS_PICKED = setOf("spark", "butterflies", "greenflag")

    private val BOTH_ON_TIME = ReviewAnswers(
        selfAttendance = Attendance.OnTime,
        partnerAttendance = Attendance.OnTime,
    )

    /** Frame A, the normal state: nothing answered, Send review disabled with its hint. */
    val EMPTY = ReviewUi()

    /** Answered through to Send: vibe row 1 with three charms, place and time both Yes. Complete, so no hint. */
    val ANSWERED = ReviewUi(
        answers = BOTH_ON_TIME.copy(metPlace = YesNo.Yes, metTime = YesNo.Yes, vibe = 0, charms = CHARMS_PICKED),
    )

    /** The tallest frame: Place = No and Time = No both open and unanswered, vibe row 1 and the charm grid with three picked. */
    val TALLEST = ReviewUi(
        answers = BOTH_ON_TIME.copy(metPlace = YesNo.No, metTime = YesNo.No, vibe = 0, charms = CHARMS_PICKED),
    )

    /** The tallest frame with both follow-ups typed: complete, so the hint is gone and Send is live. */
    val TALLEST_TYPED = ReviewUi(
        answers = TALLEST.answers.copy(placeText = "Bar Zentral, by the old cinema", timeText = "19:30"),
    )

    /** Vibe row 3: no charm grid. */
    val VIBE_THREE = ReviewUi(
        answers = BOTH_ON_TIME.copy(metPlace = YesNo.Yes, metTime = YesNo.Yes, vibe = 2),
    )

    /** You were not there: nothing about the meeting is asked. */
    val SELF_NO = ReviewUi(answers = BOTH_ON_TIME.copy(selfAttendance = Attendance.No))

    /** The match was not there: Review 02's waiting branch, which this ticket draws as the two attendance answers alone. */
    val PARTNER_NO = ReviewUi(answers = BOTH_ON_TIME.copy(partnerAttendance = Attendance.No))

    /** Frame B: the review is complete, Send review was tapped and the send failed. */
    val FAILED = ANSWERED.copy(sendState = SendState.Failed)

    /** The screen for [ui], with the sample's name, place and time and nothing wired. */
    @Composable
    fun screen(
        ui: ReviewUi,
        scroll: ScrollState? = null,
        whyOpen: Boolean = false,
        hero: (@Composable () -> Unit)? = null,
    ) {
        ScreenRating(
            ui = ui, name = NAME, place = PLACE, time = TIME,
            onSelfAttendance = {}, onPartnerAttendance = {}, onMetPlace = {}, onPlaceText = {}, onMetTime = {}, onTimeText = {},
            onVibe = {}, onCharm = {}, onSend = {}, onSettings = {},
            hero = hero, scroll = scroll ?: remember { ScrollState(0) }, whyInitiallyOpen = whyOpen,
        )
    }
}
