/*
 * ReviewViewModelTest.kt
 * ShowUp · the review's model: the send and its failures, and the events (SHOWUP-203)
 */
package com.showup.review

import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.ViewModelStore
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import com.showup.analytics.RecordingAnalytics
import com.showup.api.CallFailure
import com.showup.api.Outcome
import com.showup.api.generated.model.SubmitReviewDto
import com.showup.profile.ProfileScreen
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.test.setMain
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotSame
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test

private class FakeReviewRepository : ReviewRepository {
    val calls = mutableListOf<Pair<String, SubmitReviewDto>>()
    val answers = mutableListOf<Outcome<Unit>>()

    /** When set, the next call waits on it: a send in flight. */
    var gate: CompletableDeferred<Unit>? = null

    override suspend fun submit(dateId: String, body: SubmitReviewDto): Outcome<Unit> {
        calls += dateId to body
        gate?.await()
        return if (answers.isEmpty()) Outcome.Ok(Unit) else answers.removeAt(0)
    }
}

@OptIn(ExperimentalCoroutinesApi::class)
class ReviewViewModelTest {
    private val dispatcher = StandardTestDispatcher()
    private val repo = FakeReviewRepository()
    private val analytics = RecordingAnalytics()
    private val subject = ReviewSubject("d1", "acct-1", "Leonie", "Cafe Krone", "19:00", "met")

    @Before
    fun setUp() = Dispatchers.setMain(dispatcher)

    @After
    fun tearDown() = Dispatchers.resetMain()

    private fun vm(): ReviewViewModel = ReviewViewModel(repo, analytics).also { it.load(subject) }

    private fun ReviewViewModel.answerAll() {
        selfAttendance(Attendance.OnTime); partnerAttendance(Attendance.OnTime)
        metPlace(YesNo.Yes); metTime(YesNo.Yes); vibe(0)
    }

    @Test
    fun `it opens empty with Send review off`() {
        val m = vm()
        assertEquals(ReviewAnswers(), m.ui.value.answers)
        assertFalse(m.ui.value.sendEnabled)
        assertFalse(m.ui.value.errorShown)
        assertEquals(WhatHappensCase.Pending, m.ui.value.case)
    }

    @Test
    fun `a send success posts the shown answers, marks sent and routes once`() = runTest(dispatcher) {
        val m = vm()
        var routed = 0
        m.onSent = { routed++ }
        m.answerAll()
        m.send(); runCurrent()
        assertEquals(1, repo.calls.size)
        assertEquals("d1", repo.calls[0].first)
        assertEquals(toSubmitBody(m.ui.value.answers), repo.calls[0].second)
        assertTrue(m.ui.value.sent)
        assertEquals(SendState.Idle, m.ui.value.sendState)
        assertEquals(1, routed)
        m.send(); runCurrent()
        assertEquals("a sent review sends nothing more", 1, repo.calls.size)
        assertEquals(1, routed)
    }

    @Test
    fun `a tap on an incomplete review does nothing`() = runTest(dispatcher) {
        val m = vm()
        m.selfAttendance(Attendance.OnTime)
        m.send(); runCurrent()
        assertTrue(repo.calls.isEmpty())
        assertEquals(SendState.Idle, m.ui.value.sendState)
    }

    @Test
    fun `a second tap while sending does nothing`() = runTest(dispatcher) {
        val m = vm()
        m.answerAll()
        repo.gate = CompletableDeferred()
        m.send()
        m.send() // the same frame, before the first launch even ran
        runCurrent()
        m.send() // while the call is in flight
        runCurrent()
        assertEquals(SendState.Sending, m.ui.value.sendState)
        assertFalse(m.ui.value.sendEnabled)
        assertEquals(1, repo.calls.size)
        repo.gate!!.complete(Unit); runCurrent()
        assertEquals(1, repo.calls.size)
        assertTrue(m.ui.value.sent)
    }

    @Test
    fun `a failure keeps every answer, re-enables Send and shows the error`() = runTest(dispatcher) {
        val m = vm()
        m.answerAll(); m.toggleCharm("spark")
        val before = m.ui.value.answers
        repo.answers += Outcome.Failed(CallFailure.Server)
        m.send(); runCurrent()
        assertEquals(before, m.ui.value.answers)
        assertEquals(SendState.Failed, m.ui.value.sendState)
        assertTrue(m.ui.value.errorShown)
        assertTrue(m.ui.value.sendEnabled)
        assertFalse(m.ui.value.sent)
    }

    @Test
    fun `the error goes on the next tap of Send and a retry works`() = runTest(dispatcher) {
        val m = vm()
        m.answerAll()
        repo.answers += Outcome.Failed(CallFailure.Network)
        m.send(); runCurrent()
        assertTrue(m.ui.value.errorShown)
        repo.gate = CompletableDeferred()
        m.send(); runCurrent()
        assertFalse("the box leaves on the next tap", m.ui.value.errorShown)
        assertEquals(SendState.Sending, m.ui.value.sendState)
        repo.gate!!.complete(Unit); runCurrent()
        assertTrue(m.ui.value.sent)
        assertEquals(2, repo.calls.size)
        assertEquals("the retry sends the same body", repo.calls[0].second, repo.calls[1].second)
    }

    @Test
    fun `a second failure shows the box again`() = runTest(dispatcher) {
        val m = vm()
        m.answerAll()
        repo.answers += Outcome.Failed(CallFailure.Server)
        repo.answers += Outcome.Failed(CallFailure.Network)
        m.send(); runCurrent()
        m.send(); runCurrent()
        assertTrue(m.ui.value.errorShown)
        assertEquals(2, repo.calls.size)
    }

    @Test
    fun `an offline failure is a failure, not sent`() = runTest(dispatcher) {
        val m = vm()
        var routed = false
        m.onSent = { routed = true }
        m.answerAll()
        repo.answers += Outcome.Failed(CallFailure.Network)
        m.send(); runCurrent()
        assertFalse(routed)
        assertEquals(SendState.Failed, m.ui.value.sendState)
    }

    @Test
    fun `an already-sent reply counts as sent`() = runTest(dispatcher) {
        // The repository answers Ok for a second send (see ReviewRepositoryTest): the model cannot tell it from a first.
        val m = vm()
        var routed = 0
        m.onSent = { routed++ }
        m.answerAll()
        repo.answers += Outcome.Ok(Unit)
        m.send(); runCurrent()
        assertTrue(m.ui.value.sent)
        assertEquals(1, routed)
    }

    @Test
    fun `the error box shows only while the review is still complete`() = runTest(dispatcher) {
        val m = vm()
        m.answerAll()
        repo.answers += Outcome.Failed(CallFailure.Server)
        m.send(); runCurrent()
        m.vibe(1)
        assertTrue(m.ui.value.errorShown)
        m.selfAttendance(Attendance.OnTime)
        m.metPlace(YesNo.No) // follow-up opens, blank: incomplete
        assertFalse(m.ui.value.errorShown)
    }

    /** The factory the host uses (MainActivity: `viewModel(key, factory = viewModelFactory { initializer { ... } })`). */
    private fun factory() = viewModelFactory { initializer { ReviewViewModel(repo, analytics) } }

    private fun key(subject: ReviewSubject) = "review-${subject.accountId}-${subject.dateId}"

    @Test
    fun `a rotation keeps the answers and a process restart does not, through the hosts factory path`() {
        val subjectKey = key(subject)
        // Process 1: the store is what the host's lifecycle owner holds; a rotation re-asks it with the same key.
        val store1 = ViewModelStore()
        val a = ViewModelProvider(store1, factory())[subjectKey, ReviewViewModel::class.java]
        a.load(subject)
        a.answerAll(); a.toggleCharm("spark"); a.metPlace(YesNo.No); a.placeText("Cafe Mitte Hinterhof")
        val typed = a.ui.value.answers
        assertTrue(typed.charms.isNotEmpty())
        val rotated = ViewModelProvider(store1, factory())[subjectKey, ReviewViewModel::class.java]
        assertSame("a rotation gets the same model", a, rotated)
        assertEquals(typed, rotated.ui.value.answers)

        // Process 2: the old store died with the process, so a new store means a new instance for the SAME account and date.
        val store2 = ViewModelStore()
        val b = ViewModelProvider(store2, factory())[subjectKey, ReviewViewModel::class.java]
        b.load(subject)
        assertNotSame(a, b)
        assertEquals(ReviewAnswers(), b.ui.value.answers)
        assertFalse(b.ui.value.complete)
        // Nothing is shared or static: typing into B does not touch A, and A still holds only what A was given.
        b.selfAttendance(Attendance.No)
        assertEquals(typed, a.ui.value.answers)
        // And nothing was written for B to find: a third model on a fresh store is empty too.
        val c = ViewModelProvider(ViewModelStore(), factory())[subjectKey, ReviewViewModel::class.java]
        c.load(subject)
        assertEquals(ReviewAnswers(), c.ui.value.answers)
    }

    @Test
    fun `the same account and date keeps what is typed, another date or another account starts empty`() {
        val m = vm()
        m.answerAll()
        m.load(subject.copy(name = "Leonie B")) // a recomposition is not a new review
        assertTrue(m.ui.value.complete)
        m.load(subject.copy(dateId = "d2"))
        assertEquals(ReviewAnswers(), m.ui.value.answers)
    }

    @Test
    fun `a second account on the same date never sees the first accounts answers`() {
        val m = vm()
        m.answerAll(); m.toggleCharm("spark")
        assertTrue(m.ui.value.complete)
        m.load(subject.copy(accountId = "acct-2")) // same dateId
        assertEquals(ReviewAnswers(), m.ui.value.answers)
        assertEquals("acct-2", m.ui.value.subject?.accountId)
        assertFalse(m.ui.value.complete)
    }

    @Test
    fun `no send before the review is loaded`() = runTest(dispatcher) {
        val m = ReviewViewModel(repo, analytics)
        m.selfAttendance(Attendance.No); m.partnerAttendance(Attendance.OnTime)
        m.send(); runCurrent()
        assertTrue(repo.calls.isEmpty())
        assertNull(m.ui.value.subject)
    }

    // ── analytics ─────────────────────────────────────────────────────────────────────────────

    @Test
    fun `both events fire on a mount, once, and again after the route is left or on a new model`() {
        val m = vm()
        m.onShown(ProfileScreen.DateScreen)
        assertEquals(listOf("screen_viewed", "review_variant_shown"), analytics.names())
        m.onShown(ProfileScreen.DateScreen) // a rotation: the same model, the screen mounts again
        assertEquals(2, analytics.all().size)
        m.resetShown() // the review route was genuinely left
        m.onShown(ProfileScreen.DateScreen)
        assertEquals(4, analytics.all().size)
        vm().onShown(null) // killed and reopened: a new model, a reopen before sending
        assertEquals(6, analytics.all().size)
        val e = analytics.of("review_variant_shown").first().properties
        assertEquals("d1", e["date_id"]); assertEquals("normal", e["variant"]); assertEquals("met", e["end_reason"])
    }

    @Test
    fun `another date or account on the same model is a new mount`() {
        val m = vm()
        m.onShown(null)
        m.load(subject.copy(accountId = "acct-2"))
        m.onShown(null)
        assertEquals(4, analytics.all().size)
    }

    @Test
    fun `clearOnSent drops the routing callback so a late reply routes nothing`() = runTest(dispatcher) {
        val m = vm()
        var routed = 0
        m.onSent = { routed++ }
        m.answerAll()
        repo.gate = CompletableDeferred()
        m.send(); runCurrent()
        m.clearOnSent()
        repo.gate!!.complete(Unit); runCurrent()
        assertTrue(m.ui.value.sent)
        assertEquals(0, routed)
    }

    @Test
    fun `nothing fires for taps, charms, the failure or the send`() = runTest(dispatcher) {
        val m = vm()
        m.onShown(null)
        val shown = analytics.all().size
        m.answerAll(); m.toggleCharm("spark"); m.vibe(2); m.vibe(0)
        repo.answers += Outcome.Failed(CallFailure.Network)
        m.send(); runCurrent()
        m.send(); runCurrent()
        assertEquals(shown, analytics.all().size)
    }

    @Test
    fun `no mount event before the review is loaded`() {
        ReviewViewModel(repo, analytics).onShown(null)
        assertTrue(analytics.all().isEmpty())
    }

    @Test
    fun `the referrer is absent on a cold start and the id of the screen before otherwise`() {
        val m = vm()
        m.onShown(null)
        m.resetShown()
        m.onShown(ProfileScreen.DatePartnerEndedMet)
        val viewed = analytics.of("screen_viewed")
        assertFalse(viewed[0].properties.containsKey("referrer_screen_id"))
        assertEquals("date_partner_ended_met", viewed[1].properties["referrer_screen_id"])
        assertEquals("review_rate_date", viewed[0].properties["screen_id"])
        assertEquals("Review - Rate the date", viewed[0].properties["screen_name"])
    }

    @Test
    fun `no payload carries the place, the time typed or any other id`() = runTest(dispatcher) {
        val m = vm()
        m.onShown(ProfileScreen.DateScreen)
        m.selfAttendance(Attendance.OnTime); m.partnerAttendance(Attendance.OnTime)
        m.metPlace(YesNo.No); m.placeText("Cafe Mitte Hinterhof"); m.metTime(YesNo.No); m.timeText("19:35"); m.vibe(0)
        m.send(); runCurrent()
        val all = analytics.all().joinToString { it.properties.toString() }
        for (secret in listOf("Cafe Mitte", "19:35", "Cafe Krone", "Leonie", "u2")) assertFalse("$secret in $all", all.contains(secret))
        val allowed = setOf("screen_id", "screen_name", "referrer_screen_id", "date_id", "variant", "end_reason", "sensitivity_class", "field_registry_version")
        for (entry in analytics.all()) assertTrue(entry.properties.keys.toString(), allowed.containsAll(entry.properties.keys))
    }
}
