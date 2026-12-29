/*
 * ChatThreadTest.kt
 * ShowUp · the thread's order and the system lines' copy (SHOWUP-196, 221, Date 05 R9)
 */
package com.showup.chat

import com.showup.change.ChangeStatus
import com.showup.change.ChangeSuggestion
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import java.time.ZoneId

class ChatThreadTest {
    private val berlin = ZoneId.of("Europe/Berlin")
    private val s = ThreadSamples

    private fun keys(items: List<ThreadItem>) = items.map { it.key }

    @Test
    fun `messages, cards and system lines interleave by time, oldest first`() {
        val items = buildThread(
            messages = listOf(s.message("a", "17:00", false), s.message("b", "17:15", true), s.message("c", "17:40", false)),
            suggestions = listOf(s.REPLACED, s.THEIRS_TIME.copy(status = ChangeStatus.Agreed, answeredAt = s.AGREED_TIME.answeredAt)),
            name = "Leonie", zone = berlin,
        )
        // card t0 at 17:05, card t1 at 17:10, message b 17:15, its line at 17:20, message c 17:40.
        assertEquals(listOf("message:a", "card:t0", "card:t1", "message:b", "system:t1", "message:c"), keys(items))
    }

    private fun thread(suggestions: List<ChangeSuggestion>, messages: List<ChatMessage> = emptyList()) = buildThread(messages, suggestions, "Leonie", berlin)

    private fun line(suggestion: ChangeSuggestion) = systemLineFor(suggestion, "Leonie", berlin)

    @Test
    fun `an answer's line sits at answeredAt and an expired one at expiredAt, the card keeps createdAt`() {
        // card t2 17:10, card p1 17:12, line p1 17:25, line t2 17:30, message 17:32.
        assertEquals(
            listOf("card:t2", "card:p1", "system:p1", "system:t2", "message:x"),
            keys(thread(listOf(s.EXPIRED, s.RETIRED), listOf(s.message("x", "17:32", false)))),
        )
        assertEquals(listOf("card:k1", "message:m", "system:k1"), keys(thread(listOf(s.YOU_KEPT), listOf(s.message("m", "17:15", true)))))
    }

    @Test
    fun `a replaced card stays in place and leaves no system line`() {
        assertEquals(listOf("card:t0", "card:t1"), keys(thread(listOf(s.REPLACED, s.THEIRS_TIME))))
        assertNull(line(s.REPLACED))
        assertNull(line(s.THEIRS_TIME))
    }

    @Test
    fun `messages that failed to send stay at the foot, after every card`() {
        val failed = s.message("f", "17:00", true).copy(failed = true)
        assertEquals(listOf("message:a", "card:t1", "message:f"), keys(thread(listOf(s.THEIRS_TIME), listOf(failed, s.message("a", "17:01", false)))))
    }

    @Test
    fun `the early card is first with its line under it, whatever the messages' times are`() {
        val items = thread(listOf(s.MINE_TIME, s.EARLY), listOf(s.message("a", "14:00", false)))
        assertEquals(listOf("card:e1", "system:e1:opened", "message:a", "card:m1"), keys(items))
        val opened = items[1] as ThreadItem.System
        assertEquals("Messaging opened at 16:45 — answer Leonie's suggestion here or on the main screen.", opened.text)
        assertEquals(false, opened.agreed)
    }

    @Test
    fun `my own early card is first and posts no opened line`() {
        assertEquals(listOf("card:e1", "message:a"), keys(thread(listOf(s.EARLY.copy(byYou = true)), listOf(s.message("a", "16:50", true)))))
    }

    @Test
    fun `an early card answered later keeps its place and its line, and the answer's line goes by time`() {
        val kept = s.EARLY.copy(status = ChangeStatus.Kept, answeredAt = s.YOU_KEPT.answeredAt)
        val items = thread(listOf(kept), listOf(s.message("a", "17:00", false)))
        assertEquals(listOf("card:e1", "system:e1:opened", "message:a", "system:e1"), keys(items))
        assertEquals("keys are unique for the list", items.size, items.map { it.key }.toSet().size)
    }

    @Test
    fun `each answer's line is the ticket's copy, only an agreement in the success tone`() {
        assertEquals("Meet time is now 18:30" to true, line(s.AGREED_TIME)!!.let { it.text to it.agreed })
        assertEquals("No answer by 17:30 — 18:15 stays." to false, line(s.EXPIRED)!!.let { it.text to it.agreed })
        assertEquals("You kept 18:15." to false, line(s.YOU_KEPT)!!.let { it.text to it.agreed })
        assertEquals("Leonie kept 18:15." to false, line(s.THEY_KEPT)!!.let { it.text to it.agreed })
        assertEquals("Place changes are no longer possible, so Cafe Krone stays." to false, line(s.RETIRED)!!.let { it.text to it.agreed })
    }

    @Test
    fun `an answer missing its fact posts no line rather than a wrong one`() {
        assertNull(line(s.EXPIRED.copy(expiredBindingTime = null)))
        assertNull(line(s.YOU_KEPT.copy(answeredAt = null)))
        assertNull(line(s.RETIRED.copy(wasPlaceName = null)))
    }
}
