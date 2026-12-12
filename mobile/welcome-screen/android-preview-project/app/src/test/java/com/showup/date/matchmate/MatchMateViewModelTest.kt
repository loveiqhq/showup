/*
 * MatchMateViewModelTest.kt
 * ShowUp · the per-date ice-breaker model: load, Next card, the kept deck and its one event (SHOWUP-201)
 */
package com.showup.date.matchmate

import com.showup.analytics.RecordingAnalytics
import com.showup.api.CallFailure
import com.showup.api.Outcome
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
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import java.time.Duration
import java.time.Instant
import kotlin.random.Random

@OptIn(ExperimentalCoroutinesApi::class)
class MatchMateViewModelTest {
    private val dispatcher = StandardTestDispatcher()
    private var now = Instant.parse("2026-11-29T10:00:00Z")
    private val analytics = RecordingAnalytics()
    private val ledger = InMemoryDeckLedger()
    private val list = MatchMateSamples.ALL.take(3)
    private var result: Outcome<List<IceBreaker>> = Outcome.Ok(list)
    private var calls = 0
    private val store = object : IceBreakerStore {
        override suspend fun list(): Outcome<List<IceBreaker>> { calls++; return result }
    }

    private fun advance(ms: Long) { now = now.plus(Duration.ofMillis(ms)) }
    private fun vm(seed: Int = 1, led: DeckLedger = ledger) =
        MatchMateViewModel(store, led, analytics, ShownClock { now }, Random(seed))

    @Before
    fun setUp() = Dispatchers.setMain(dispatcher)

    @After
    fun tearDown() = Dispatchers.resetMain()

    private fun MatchMateViewModel.shown(): String? = state.value.question

    @Test
    fun `a failing store gives no card and no retry until the next load`() = runTest(dispatcher) {
        result = Outcome.Failed(CallFailure.Network)
        val m = vm()
        m.load("d1"); advanceUntilIdle()
        assertNull(m.shown()); assertEquals(1, calls)
        advanceUntilIdle()
        assertEquals("no retry on its own", 1, calls)
        result = Outcome.Ok(list)
        m.load("d1"); advanceUntilIdle()
        assertNotNull(m.shown()); assertEquals(2, calls)
    }

    @Test
    fun `an empty list gives no card`() = runTest(dispatcher) {
        result = Outcome.Ok(emptyList())
        val m = vm()
        m.load("d1"); advanceUntilIdle()
        assertNull(m.shown())
    }

    @Test
    fun `Date 03's Q resolves its question id in the cached list, and nothing without a list or for an unknown id`() = runTest(dispatcher) {
        val m = vm()
        assertNull("no list yet", m.iceBreakerText(list[1].id))
        m.load("d1"); advanceUntilIdle()
        assertEquals(list[1].text, m.iceBreakerText(list[1].id))
        assertNull(m.iceBreakerText("ib_unknown"))
        assertNull(m.iceBreakerText(null))
        assertEquals("one read of the list for both stories", 1, calls)
    }

    @Test
    fun `the question is shown exactly as stored`() = runTest(dispatcher) {
        val m = vm()
        m.load("d1"); advanceUntilIdle()
        assertTrue(list.map { it.text }.contains(m.shown()))
    }

    @Test
    fun `a second load for a date that already shows a question does not ask again`() = runTest(dispatcher) {
        val m = vm()
        m.load("d1"); advanceUntilIdle()
        val q = m.shown()
        m.load("d1"); advanceUntilIdle()
        assertEquals(1, calls); assertEquals(q, m.shown())
    }

    @Test
    fun `next reports one event per tap with the id that was on screen and the foreground seconds`() = runTest(dispatcher) {
        val m = vm()
        m.load("d1"); advanceUntilIdle()
        val onScreen = list.first { it.text == m.shown() }.id
        advance(5_000)
        m.onForeground(false); advance(60_000)
        m.onForeground(true); advance(3_000)
        m.next()
        val all = analytics.all()
        assertEquals(listOf("ice_breaker_next_tapped"), analytics.names())
        val p = all.single().properties
        assertEquals("d1", p["date_id"]); assertEquals(onScreen, p["ice_breaker_id"]); assertEquals(8L, (p["seconds_shown"] as Number).toLong())
        // The privacy line: the payload never carries the question or the match.
        assertFalse(p.values.any { it == list.first { q -> q.id == onScreen }.text })
        assertFalse(p.keys.any { it.contains("match") || it.contains("text") || it.contains("question") })
    }

    @Test
    fun `the clock restarts at each card, and the reshuffling tap reports too`() = runTest(dispatcher) {
        val m = vm()
        m.load("d1"); advanceUntilIdle()
        val seen = mutableListOf(list.first { it.text == m.shown() }.id)
        advance(2_000); m.next()
        seen += list.first { it.text == m.shown() }.id
        advance(7_000); m.next()
        seen += list.first { it.text == m.shown() }.id
        advance(1_000); m.next() // past the last of three: reshuffled
        val events = analytics.all()
        assertEquals(3, events.size)
        assertEquals(seen, events.map { it.properties["ice_breaker_id"] })
        assertEquals(listOf(2L, 7L, 1L), events.map { (it.properties["seconds_shown"] as Number).toLong() })
        assertTrue(list.map { it.text }.contains(m.shown()))
        assertTrue("never the one just left", list.first { it.text == m.shown() }.id != seen.last())
    }

    @Test
    fun `next keeps the new position in the ledger`() = runTest(dispatcher) {
        val m = vm()
        m.load("d1"); advanceUntilIdle()
        assertEquals(0, ledger.load()?.pos)
        m.next()
        assertEquals(1, ledger.load()?.pos); assertEquals("d1", ledger.load()?.dateId)
    }

    @Test
    fun `a new model on the same ledger and date shows the same question`() = runTest(dispatcher) {
        val first = vm(seed = 1)
        first.load("d1"); advanceUntilIdle(); first.next()
        val again = vm(seed = 99)
        again.load("d1"); advanceUntilIdle()
        assertEquals(first.shown(), again.shown())
    }

    @Test
    fun `a stored deck of another date is swept on load, even when the list fails`() = runTest(dispatcher) {
        ledger.save(Deck("old", listOf("a"), 0))
        result = Outcome.Failed(CallFailure.Server)
        vm().load("d2"); advanceUntilIdle()
        assertNull(ledger.load())
    }

    @Test
    fun `dateGone clears the ledger and the card`() = runTest(dispatcher) {
        val m = vm()
        m.load("d1"); advanceUntilIdle()
        assertNotNull(ledger.load())
        m.dateGone()
        assertNull(ledger.load()); assertNull(m.shown())
    }

    @Test
    fun `it never reports screen_viewed, match_mate_tab_opened or match_mate_item_used`() = runTest(dispatcher) {
        val m = vm()
        m.load("d1"); advanceUntilIdle(); m.next(); m.onForeground(false); m.onForeground(true); m.dateGone()
        assertEquals(listOf("ice_breaker_next_tapped"), analytics.names())
    }

    @Test
    fun `an ended date is not loaded again, the model writes nothing and shows nothing`() = runTest(dispatcher) {
        val m = vm()
        m.load("d1"); advanceUntilIdle()
        m.dateGone()
        assertNull(ledger.load())
        val before = calls
        m.load("d1"); advanceUntilIdle()
        assertNull(m.shown()); assertNull(ledger.load()); assertEquals(before, calls)
    }

    @Test
    fun `another date still loads after dateGone`() = runTest(dispatcher) {
        val m = vm()
        m.load("d1"); advanceUntilIdle(); m.dateGone()
        m.load("d2"); advanceUntilIdle()
        assertNotNull(m.shown()); assertEquals("d2", ledger.load()?.dateId)
    }

    @Test
    fun `an old model told dateGone after the next date saved its deck leaves that deck alone`() = runTest(dispatcher) {
        val old = vm(); old.load("d1"); advanceUntilIdle()
        val fresh = vm(seed = 2); fresh.load("d2"); advanceUntilIdle()
        old.dateGone()
        assertEquals("d2", ledger.load()?.dateId)
        assertNotNull(fresh.shown())
    }

    @Test
    fun `next with no card does nothing`() = runTest(dispatcher) {
        result = Outcome.Failed(CallFailure.Network)
        val m = vm()
        m.load("d1"); advanceUntilIdle(); m.next()
        assertTrue(analytics.all().isEmpty())
    }

    @Test
    fun `a list that lands after dateGone is dropped, no question and nothing in the ledger`() = runTest(dispatcher) {
        val m = vm()
        m.load("d1")
        m.dateGone() // before the list lands
        advanceUntilIdle()
        assertNull(m.shown())
        assertNull(ledger.load())
    }

    @Test
    fun `a second load while the first is in flight does not ask twice`() = runTest(dispatcher) {
        val m = vm()
        m.load("d1")
        m.load("d1")
        advanceUntilIdle()
        assertEquals(1, calls)
        assertNotNull(m.shown())
    }

    @Test
    fun `a model loaded while in the background starts its clock paused`() = runTest(dispatcher) {
        val m = vm()
        m.onForeground(false)
        m.load("d1"); advanceUntilIdle()
        advance(30_000)
        m.onForeground(true); advance(2_000)
        m.next()
        assertEquals(2L, (analytics.all().single().properties["seconds_shown"] as Number).toLong())
    }
}
