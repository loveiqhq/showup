/*
 * DevReviewDemo.kt
 * ShowUp · Review 01's States frames, live on a phone with no backend (debug only)
 *
 * The review is one screen with a model, so a frame is the real route opened over the flow with this stand-in for the
 * server: the real host, the real model, the real Send review button. Nothing here reaches the network, the account or the
 * phone's stored state: the demo repository answers from memory, the launch reports only through the shared tracker, and the demo date server
 * the launch already builds answers the end-seen call.
 *
 * Reached only through `MainActivity`'s debug launch extra `dev_date_frame` (see [DevDateLaunch]); its construction sits
 * behind `BuildConfig.DEBUG`, a constant the compiler folds, so a release build never makes one.
 *
 *   adb shell am start -n com.showup/.MainActivity --es dev_date_frame 203
 */
package com.showup.dev

import com.showup.AppRoute
import com.showup.api.CallFailure
import com.showup.api.Outcome
import com.showup.api.generated.model.SubmitReviewDto
import com.showup.review.Attendance
import com.showup.review.ReviewAnswers
import com.showup.review.ReviewRepository
import com.showup.review.ReviewSamples
import com.showup.review.ReviewViewModel
import com.showup.review.YesNo
import kotlinx.coroutines.delay
import java.time.ZoneId
import java.time.ZonedDateTime

/**
 * `203` is Frame A, empty; `203-answered` is answered through to Send (vibe row 1, three charms), its Send succeeds after
 * a moment; `203-send-failed` is Frame B, answered with Send already tapped and refused; `203-long` is the tallest.
 */
val REVIEW_FRAMES: Set<String> = setOf("203", "203-answered", "203-send-failed", "203-long")

/** The frames whose send is refused (a network failure), so Send review shows the error box every time it is tapped. */
private val FAILING_FRAMES = setOf("203-send-failed")

/** What a frame holds before the person touches anything: null is the empty review. */
fun demoReviewAnswers(frame: String): ReviewAnswers? = when (frame) {
    "203-answered", "203-send-failed" -> ReviewSamples.ANSWERED.answers
    "203-long" -> ReviewSamples.TALLEST.answers
    else -> null
}

/** Frame B opens with Send review already tapped. */
fun demoTapsSend(frame: String): Boolean = frame in FAILING_FRAMES

/** The route the frame opens: Leonie, Cafe Krone and 19:00 today (the sample's own values), ended by a `met` date. */
fun demoReviewRoute(frame: String, zone: ZoneId = ZoneId.systemDefault()): AppRoute.Review {
    val meet = ZonedDateTime.now(zone).withHour(19).withMinute(0).withSecond(0).withNano(0)
    return AppRoute.Review(
        dateId = "dev-review-$frame",
        name = ReviewSamples.NAME,
        place = ReviewSamples.PLACE,
        meetAt = meet.toInstant().toString(),
        endReason = "met",
        referrer = null,
    )
}

class DevReviewDemo(
    val frame: String,
    /** Milliseconds a send takes: long enough to see the spinner, short enough to walk. */
    private val latencyMs: Long = 900,
) : ReviewRepository {

    override suspend fun submit(dateId: String, body: SubmitReviewDto): Outcome<Unit> {
        delay(latencyMs)
        return if (frame in FAILING_FRAMES) Outcome.Failed(CallFailure.Network) else Outcome.Ok(Unit)
    }

    /**
     * Fills the model the way the person's taps would, through its own public calls (no second code path). Only into an
     * empty review: after a rotation or a second visit the person's own answers stand.
     */
    fun prefill(vm: ReviewViewModel) {
        val answers = demoReviewAnswers(frame) ?: return
        if (vm.ui.value.answers != ReviewAnswers()) return
        answers.selfAttendance?.let(vm::selfAttendance)
        answers.partnerAttendance?.let(vm::partnerAttendance)
        answers.metPlace?.let(vm::metPlace)
        answers.metTime?.let(vm::metTime)
        answers.vibe?.let(vm::vibe)
        ReviewSamples.CHARMS_PICKED.forEach(vm::toggleCharm)
        if (demoTapsSend(frame)) vm.send()
    }
}
