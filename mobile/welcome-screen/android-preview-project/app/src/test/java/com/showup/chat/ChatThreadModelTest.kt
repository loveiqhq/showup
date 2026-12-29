/*
 * ChatThreadModelTest.kt
 * ShowUp · the chat model's Date 05 half: the suggestions read with the thread, and `I agree` in it
 * (SHOWUP-196 C, F, H, L)
 *
 * Same scaffolding as ChatViewModelTest: injected clock, the poll on the test scheduler, every model stopped.
 */
package com.showup.chat

import com.showup.analytics.JsonNull
import com.showup.analytics.RecordingAnalytics
import com.showup.api.CallFailure
import com.showup.api.Outcome
import com.showup.change.AnswerResult
import com.showup.change.AgreeSurface
import com.showup.change.ChangeStatus
import com.showup.change.FakeChangeStore
import com.showup.date.DateRead
import com.showup.date.FakeDateStore
import com.showup.imhere.hereAt
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.advanceTimeBy
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.test.setMain
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import java.time.Instant
import java.time.ZoneId

@OptIn(ExperimentalCoroutinesApi::class)
class ChatThreadModelTest {
    private val dispatcher = StandardTestDispatcher()
    private var now = Instant.parse("2026-11-03T16:42:00Z")
    private val analytics = RecordingAnalytics()
    private val store = FakeChatStore()
    private val dates = FakeDateStore()
    private val changes = FakeChangeStore()
    private val date = ChatSamples.DATE
    private val s = ThreadSamples
    private val models = mutableListOf<ChatViewModel>()

    @Before
    fun setUp() = Dispatchers.setMain(dispatcher)

    @After
    fun tearDown() = Dispatchers.resetMain()

    private fun chatTest(body: suspend TestScope.() -> Unit) = runTest(dispatcher) {
        try {
            body()
        } finally {
            models.forEach { it.onScreen(false) }
        }
    }

    private fun TestScope.opened(): ChatViewModel {
        dates.read = Outcome.Ok(DateRead.Active(date))
        val vm = ChatViewModel(store, dates, analytics = analytics, clock = { now }, zone = { ZoneId.of("Europe/Berlin") }, changes = changes)
        models += vm
        vm.open(date, ChatEntry.OpenChat)
        runCurrent()
        return vm
    }

    @Test
    fun `the suggestions are read with every poll and held beside the messages, not among them`() = chatTest {
        changes.suggestionList = Outcome.Ok(listOf(s.THEIRS_TIME))
        store.thread = Outcome.Ok(listOf(s.message("a", "17:00", false)))
        val vm = opened()
        assertEquals(listOf(s.THEIRS_TIME), vm.ui.value.suggestions)
        assertEquals(1, vm.ui.value.messages.size)
        assertEquals(1, changes.suggestionReads)
    }

    @Test
    fun `a suggestion is not a message, so it fires no message event`() = chatTest {
        changes.suggestionList = Outcome.Ok(listOf(s.THEIRS_TIME, s.MINE_TIME))
        val vm = opened()
        assertEquals(2, vm.ui.value.suggestions.size)
        assertTrue(analytics.names().none { it == "message_received" || it == "message_sent" })
    }

    @Test
    fun `a card with no message is not the start grid`() = chatTest {
        changes.suggestionList = Outcome.Ok(listOf(s.MINE_TIME))
        assertFalse(opened().ui.value.start)
    }

    @Test
    fun `a failed suggestions read keeps the cards on screen`() = chatTest {
        changes.suggestionList = Outcome.Ok(listOf(s.THEIRS_TIME))
        val vm = opened()
        changes.suggestionList = Outcome.Failed(CallFailure.Network)
        vm.retry()
        runCurrent()
        assertEquals(listOf(s.THEIRS_TIME), vm.ui.value.suggestions)
    }

    @Test
    fun `I agree sends the thread surface, then reads the date, the thread and the suggestions again`() = chatTest {
        changes.suggestionList = Outcome.Ok(listOf(s.THEIRS_TIME))
        val vm = opened()
        val dateReads = dates.reads
        val threadReads = store.calls.count { it == "thread" }
        changes.suggestionList = Outcome.Ok(listOf(s.AGREED_TIME))
        vm.agree("t1")
        runCurrent()
        assertEquals(listOf(Triple(date.id, "t1", AgreeSurface.Thread)), changes.agrees)
        assertEquals(dateReads + 1, dates.reads)
        assertEquals(threadReads + 1, store.calls.count { it == "thread" })
        assertEquals(ChangeStatus.Agreed, vm.ui.value.suggestions.single().status)
        assertTrue(vm.ui.value.agreeing.isEmpty())
        assertTrue(vm.ui.value.agreeFailed.isEmpty())
    }

    @Test
    fun `while I agree is on its way both buttons are inert and a second tap sends nothing`() = chatTest {
        changes.suggestionList = Outcome.Ok(listOf(s.THEIRS_TIME))
        val vm = opened()
        changes.agreeGate = CompletableDeferred()
        vm.agree("t1")
        runCurrent()
        assertEquals(setOf("t1"), vm.ui.value.agreeing)
        vm.agree("t1")
        runCurrent()
        assertEquals(1, changes.agrees.size)
        changes.agreeGate!!.complete(Unit)
        runCurrent()
        assertTrue(vm.ui.value.agreeing.isEmpty())
    }

    @Test
    fun `a failure shows the line and changes nothing else, and a retry is the same call`() = chatTest {
        changes.suggestionList = Outcome.Ok(listOf(s.THEIRS_TIME))
        val vm = opened()
        val before = vm.ui.value
        changes.agree = AnswerResult.Failed(CallFailure.Network)
        vm.agree("t1")
        runCurrent()
        assertEquals(setOf("t1"), vm.ui.value.agreeFailed)
        assertEquals(before.suggestions, vm.ui.value.suggestions)
        assertEquals(before.date, vm.ui.value.date)
        assertEquals(before.messages, vm.ui.value.messages)
        // Retry: the line goes while it is on its way, and stays gone once the server confirms.
        changes.agree = AnswerResult.Done(s.AGREED_TIME)
        changes.suggestionList = Outcome.Ok(listOf(s.AGREED_TIME))
        vm.agree("t1")
        runCurrent()
        assertEquals(2, changes.agrees.size)
        assertTrue(vm.ui.value.agreeFailed.isEmpty())
        assertEquals(ChangeStatus.Agreed, vm.ui.value.suggestions.single().status)
    }

    @Test
    fun `a 409 reads again, shows no error and fires no event`() = chatTest {
        changes.suggestionList = Outcome.Ok(listOf(s.THEIRS_TIME))
        val vm = opened()
        analytics.clear()
        val reads = changes.suggestionReads
        changes.agree = AnswerResult.Stale
        changes.suggestionList = Outcome.Ok(listOf(s.EXPIRED.copy(id = "t1")))
        vm.agree("t1")
        runCurrent()
        assertTrue(vm.ui.value.agreeFailed.isEmpty())
        assertEquals(reads + 1, changes.suggestionReads)
        assertEquals(ChangeStatus.Expired, vm.ui.value.suggestions.single().status)
        assertTrue(analytics.names().isEmpty())
    }

    @Test
    fun `my own card, and a card that is no longer pending, cannot be agreed or kept`() = chatTest {
        changes.suggestionList = Outcome.Ok(listOf(s.MINE_TIME, s.REPLACED))
        val vm = opened()
        vm.agree("m1")
        vm.agree("t0")
        vm.agree("unknown")
        for (id in listOf("m1", "t0", "unknown")) vm.keep(id)
        runCurrent()
        assertTrue(changes.agrees.isEmpty() && changes.keeps.isEmpty())
    }

    @Test
    fun `a failure line is dropped once a read finds the card answered`() = chatTest {
        changes.suggestionList = Outcome.Ok(listOf(s.THEIRS_TIME))
        val vm = opened()
        changes.agree = AnswerResult.Failed(CallFailure.Server)
        vm.agree("t1")
        runCurrent()
        assertEquals(setOf("t1"), vm.ui.value.agreeFailed)
        changes.suggestionList = Outcome.Ok(listOf(s.AGREED_TIME))
        vm.retry()
        runCurrent()
        assertTrue(vm.ui.value.agreeFailed.isEmpty())
    }

    // ── Keep the original (SHOWUP-221) ─────────────────────────────────────────────────────────

    @Test
    fun `Keep the original asks once, then reads the date, the thread and the suggestions again, with no message event`() = chatTest {
        changes.suggestionList = Outcome.Ok(listOf(s.THEIRS_TIME))
        val vm = opened()
        analytics.clear()
        val reads = dates.reads
        changes.agreeGate = CompletableDeferred()
        vm.keep("t1")
        runCurrent()
        assertEquals(setOf("t1"), vm.ui.value.keeping)
        // Neither answer goes out while one is on its way.
        vm.keep("t1")
        vm.agree("t1")
        runCurrent()
        assertEquals(listOf(date.id to "t1"), changes.keeps)
        assertTrue(changes.agrees.isEmpty())
        changes.suggestionList = Outcome.Ok(listOf(s.YOU_KEPT.copy(id = "t1")))
        changes.agreeGate!!.complete(Unit)
        runCurrent()
        assertEquals(reads + 1, dates.reads)
        assertEquals(ChangeStatus.Kept, vm.ui.value.suggestions.single().status)
        assertTrue(vm.ui.value.keeping.isEmpty())
        assertTrue("change_kept is the server's", analytics.names().isEmpty())
    }

    @Test
    fun `a failed keep shows its own line, a retry clears it, and I agree clears it too`() = chatTest {
        changes.suggestionList = Outcome.Ok(listOf(s.THEIRS_TIME))
        val vm = opened()
        changes.keep = AnswerResult.Failed(CallFailure.Network)
        vm.keep("t1")
        runCurrent()
        assertEquals(setOf("t1"), vm.ui.value.keepFailed)
        assertTrue(vm.ui.value.agreeFailed.isEmpty())
        changes.agree = AnswerResult.Failed(CallFailure.Network)
        vm.agree("t1")
        runCurrent()
        assertTrue("one line at a time", vm.ui.value.keepFailed.isEmpty())
        assertEquals(setOf("t1"), vm.ui.value.agreeFailed)
        changes.keep = AnswerResult.Done(s.YOU_KEPT)
        changes.suggestionList = Outcome.Ok(listOf(s.YOU_KEPT.copy(id = "t1")))
        vm.keep("t1")
        runCurrent()
        assertTrue(vm.ui.value.keepFailed.isEmpty() && vm.ui.value.agreeFailed.isEmpty())
    }

    @Test
    fun `a keep that lost the race shows the real state, with no error and no event`() = chatTest {
        changes.suggestionList = Outcome.Ok(listOf(s.THEIRS_TIME))
        val vm = opened()
        analytics.clear()
        changes.keep = AnswerResult.Stale
        changes.suggestionList = Outcome.Ok(listOf(s.EXPIRED.copy(id = "t1")))
        vm.keep("t1")
        runCurrent()
        assertEquals(ChangeStatus.Expired, vm.ui.value.suggestions.single().status)
        assertTrue(vm.ui.value.keepFailed.isEmpty())
        assertTrue(analytics.names().isEmpty())
    }

    // ── a chip that disappears while it is selected (SHOWUP-220) ────────────────────────────────

    @Test
    fun `I can't make it today goes at the meet time while selected, and the field opens`() = chatTest {
        now = date.meetAt.minusSeconds(5)
        val vm = opened()
        vm.pick(ChatReason.CantMakeIt, ChipSurface.Dock)
        assertEquals(Guide.Locked, vm.ui.value.guide)
        now = date.meetAt
        advanceTimeBy(CHAT_CLOCK_MS + 1)
        runCurrent()
        assertNull(vm.ui.value.selected)
        assertEquals(Guide.None, vm.ui.value.guide)
        assertFalse(vm.ui.value.locked)
    }

    @Test
    fun `what was typed after Got it stays in the field when the chip goes, and is sent with no reason`() = chatTest {
        now = date.meetAt.minusSeconds(5)
        val vm = opened()
        vm.pick(ChatReason.CantMakeIt, ChipSurface.Dock)
        vm.ackGuide()
        vm.edit("so sorry")
        vm.hold(date.copy(imHere = hereAt(date.meetAt, you = true)))
        assertNull(vm.ui.value.selected)
        assertEquals("so sorry", vm.ui.value.draft)
        assertTrue(vm.ui.value.canSend)
    }

    @Test
    fun `can't make it sent in the second its chip closes goes as an ordinary message`() = chatTest {
        now = date.meetAt.minusSeconds(1)
        val vm = opened()
        vm.pick(ChatReason.CantMakeIt, ChipSurface.Dock)
        vm.ackGuide()
        vm.edit("so sorry")
        now = date.meetAt
        vm.send()
        runCurrent()
        assertEquals(listOf<Pair<ChatReason?, String>>(null to "so sorry"), store.sent)
        assertEquals("", vm.ui.value.draft)
    }

    @Test
    fun `can't make it resent after the meet time goes with no reason, so the red link stays`() = chatTest {
        now = date.meetAt.minusSeconds(60)
        val vm = opened()
        vm.pick(ChatReason.CantMakeIt, ChipSurface.Dock)
        vm.ackGuide()
        vm.edit("so sorry")
        store.sendFails = CallFailure.Network
        vm.send()
        runCurrent()
        store.sendFails = null
        now = date.meetAt.plusSeconds(60)
        vm.resend(store.clientIds.single())
        runCurrent()
        assertEquals(listOf<Pair<ChatReason?, String>>(null to "so sorry"), store.sent)
        assertEquals(listOf<Any?>(JsonNull), analytics.of("message_sent").map { it.properties["reason"] })
    }

    @Test
    fun `message_sent reports the reason the server stored, not the one this phone sent`() = chatTest {
        now = date.meetAt.minusSeconds(60)
        val vm = opened()
        vm.pick(ChatReason.CantMakeIt, ChipSurface.Dock)
        vm.ackGuide()
        vm.edit("so sorry")
        store.storesNoReason = true
        vm.send()
        runCurrent()
        assertEquals(listOf<Any?>(JsonNull), analytics.of("message_sent").map { it.properties["reason"] })
    }

    @Test
    fun `another selected chip stays when the clock passes`() = chatTest {
        now = date.meetAt.minusSeconds(5)
        val vm = opened()
        vm.pick(ChatReason.RunningLate, ChipSurface.Dock)
        now = date.meetAt
        advanceTimeBy(CHAT_POLL_MS + 1)
        runCurrent()
        assertEquals(ChatReason.RunningLate, vm.ui.value.selected)
    }

    @Test
    fun `an I'm here held for another date changes nothing`() = chatTest {
        val vm = opened()
        vm.hold(date.copy(id = "other", imHere = hereAt(date.meetAt, you = true)))
        assertEquals(date.id, vm.ui.value.date?.id)
    }
}
