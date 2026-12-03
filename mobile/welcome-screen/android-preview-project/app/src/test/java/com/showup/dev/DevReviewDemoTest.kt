/*
 * DevReviewDemoTest.kt
 * ShowUp · Review 01's debug frames: what each opens with, and that the demo repository never needs a server (SHOWUP-203)
 */
package com.showup.dev

import com.showup.AppRoute
import com.showup.api.CallFailure
import com.showup.api.Outcome
import com.showup.api.generated.model.SubmitReviewDto
import com.showup.review.ReviewAnswers
import com.showup.review.ReviewRepository
import com.showup.review.ReviewSamples
import com.showup.review.ReviewSubject
import com.showup.review.ReviewViewModel
import com.showup.review.complete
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

@OptIn(ExperimentalCoroutinesApi::class)
class DevReviewDemoTest {
    private val subject = ReviewSubject("dev-review-203", "0", "Leonie", "Cafe Krone", "19:00", "met")
    private val body = SubmitReviewDto(
        partnerAttendance = com.showup.api.generated.model.ReviewAttendance.on_time,
        selfAttendance = com.showup.api.generated.model.ReviewAttendance.on_time,
    )

    @Before fun main() = Dispatchers.setMain(StandardTestDispatcher())

    @After fun reset() = Dispatchers.resetMain()

    @Test
    fun `the four frames are live, listed and launchable, and no other id is a review frame`() {
        assertEquals(setOf("203", "203-answered", "203-send-failed", "203-long"), REVIEW_FRAMES)
        REVIEW_FRAMES.forEach {
            assertTrue(it in DEV_LIVE_FRAMES)
            assertEquals(it, devLiveFrame(DevState(it, "SHOWUP-203 Review 01", it)))
        }
        assertNull(devLiveFrame(DevState("203-nope", "SHOWUP-203", "x")))
        assertEquals(REVIEW_FRAMES, DEV_STATES.filter { it.id.startsWith("203") }.map { it.id }.toSet())
    }

    @Test
    fun `each frame opens with its own answers and only the failed one taps Send`() {
        assertNull(demoReviewAnswers("203"))
        assertTrue(complete(demoReviewAnswers("203-answered")!!))
        assertEquals(ReviewSamples.ANSWERED.answers, demoReviewAnswers("203-send-failed"))
        assertFalse("the tallest has two follow-ups open and unanswered", complete(demoReviewAnswers("203-long")!!))
        assertEquals(setOf("203-send-failed"), REVIEW_FRAMES.filter(::demoTapsSend).toSet())
    }

    @Test
    fun `the route carries the sample's name, place and a meet time of today`() {
        val route: AppRoute.Review = demoReviewRoute("203")
        assertEquals("Leonie", route.name)
        assertEquals("Cafe Krone", route.place)
        assertEquals("met", route.endReason)
        assertTrue(route.meetAt!!.endsWith("Z"))
    }

    @Test
    fun `a send succeeds on every frame but the failing one, which fails with a network failure`() = runTest(StandardTestDispatcher()) {
        for (frame in REVIEW_FRAMES) {
            val demo = DevReviewDemo(frame, latencyMs = 0)
            val out = demo.submit("d", body)
            if (frame == "203-send-failed") assertEquals(Outcome.Failed(CallFailure.Network), out) else assertTrue(frame, out is Outcome.Ok)
        }
    }

    @Test
    fun `prefill answers through the model, Frame B lands on the failure and a review already begun is left alone`() = runTest(StandardTestDispatcher()) {
        val failed = ReviewViewModel(DevReviewDemo("203-send-failed", latencyMs = 0)).also { it.load(subject) }
        DevReviewDemo("203-send-failed", latencyMs = 0).prefill(failed)
        advanceUntilIdle()
        assertEquals(ReviewSamples.ANSWERED.answers, failed.ui.value.answers)
        assertTrue(failed.ui.value.errorShown)

        val long = ReviewViewModel(DevReviewDemo("203-long")).also { it.load(subject) }
        DevReviewDemo("203-long").prefill(long)
        assertEquals(ReviewSamples.TALLEST.answers.copy(placeText = "", timeText = ""), long.ui.value.answers)

        val empty = ReviewViewModel(DevReviewDemo("203")).also { it.load(subject) }
        DevReviewDemo("203").prefill(empty)
        assertEquals(ReviewAnswers(), empty.ui.value.answers)

        val begun = ReviewViewModel(DevReviewDemo("203-answered")).also { it.load(subject); it.selfAttendance(com.showup.review.Attendance.Late) }
        DevReviewDemo("203-answered").prefill(begun)
        assertEquals(com.showup.review.Attendance.Late, begun.ui.value.answers.selfAttendance)
        assertNull(begun.ui.value.answers.partnerAttendance)
    }
}
