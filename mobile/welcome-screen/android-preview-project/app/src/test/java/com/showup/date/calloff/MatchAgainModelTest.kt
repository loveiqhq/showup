/*
 * MatchAgainModelTest.kt
 * ShowUp · Match again's toggle: every tap sent in order, a failed tap put back, leaving waiting for the taps on their way (SHOWUP-215)
 */
package com.showup.date.calloff

import com.showup.date.MatchAnswer
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.launch
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

@OptIn(ExperimentalCoroutinesApi::class)
class MatchAgainModelTest {
    private class Store : CallOffStore {
        val sent = mutableListOf<MatchAnswer>()
        val gates = ArrayDeque<CompletableDeferred<Boolean>>()
        override suspend fun request(dateId: String) = error("not used")
        override suspend fun answer(dateId: String, answer: CallOffAnswerKind, entry: AnswerEntry) = error("not used")
        override suspend fun matchAgain(dateId: String, answer: MatchAnswer): Boolean {
            sent += answer
            return gates.removeFirstOrNull()?.await() ?: true
        }
    }

    private fun TestScope.model(store: Store, initial: MatchAnswer? = null) = MatchAgainModel("d1", initial, store, this)

    @Test
    fun `every tap is sent, in order, and shown at once`() = runTest(StandardTestDispatcher()) {
        val store = Store()
        val m = model(store)
        m.tap(MatchAnswer.Yes)
        assertEquals("shown before it is stored", MatchAnswer.Yes, m.answer)
        m.tap(MatchAnswer.No)
        m.tap(MatchAnswer.Yes)
        runCurrent()
        assertEquals(listOf(MatchAnswer.Yes, MatchAnswer.No, MatchAnswer.Yes), store.sent)
        assertEquals(MatchAnswer.Yes, m.answer)
    }

    @Test
    fun `taps are serialised, the second waits for the first`() = runTest(StandardTestDispatcher()) {
        val store = Store()
        val first = CompletableDeferred<Boolean>()
        store.gates += first
        val m = model(store)
        m.tap(MatchAnswer.Yes)
        m.tap(MatchAnswer.No)
        runCurrent()
        assertEquals("only the first is on the wire", listOf(MatchAnswer.Yes), store.sent)
        first.complete(true)
        runCurrent()
        assertEquals(listOf(MatchAnswer.Yes, MatchAnswer.No), store.sent)
    }

    @Test
    fun `a failed tap puts back the stored answer, unless a later tap replaced it`() = runTest(StandardTestDispatcher()) {
        val store = Store()
        val m = model(store, initial = MatchAnswer.No)
        store.gates += CompletableDeferred(false)
        m.tap(MatchAnswer.Yes)
        runCurrent()
        assertEquals("back to what the server holds", MatchAnswer.No, m.answer)
        val failing = CompletableDeferred<Boolean>()
        store.gates += failing
        store.gates += CompletableDeferred(true)
        m.tap(MatchAnswer.Yes)
        m.tap(MatchAnswer.No)
        failing.complete(false)
        runCurrent()
        assertEquals("the later tap stands", MatchAnswer.No, m.answer)
    }

    @Test
    fun `leaving waits for a tap on its way`() = runTest(StandardTestDispatcher()) {
        val store = Store()
        val gate = CompletableDeferred<Boolean>()
        store.gates += gate
        val m = model(store)
        m.tap(MatchAnswer.Yes)
        var settled = false
        val waiting = launch { m.settle(); settled = true }
        runCurrent()
        assertFalse(settled)
        gate.complete(true)
        runCurrent()
        assertTrue(settled)
        waiting.join()
    }

    @Test
    fun `settle with no tap returns at once`() = runTest(StandardTestDispatcher()) {
        model(Store()).settle()
    }
}
