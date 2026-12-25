/*
 * ChatRoutingTest.kt
 * ShowUp · where the Date screen's entry points lead, and what the host reports on the way (SHOWUP-194)
 */
package com.showup.chat

import com.showup.date.CancelOrigin
import com.showup.date.MatchAnswer
import com.showup.date.OutcomeReason
import com.showup.AppRoute
import com.showup.analytics.RecordingAnalytics
import com.showup.date.DateUnread
import com.showup.date.EndedOutcome
import com.showup.profile.ProfileScreen
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import java.time.Instant

class ChatRoutingTest {
    private val date = ChatSamples.DATE
    private var now = Instant.parse("2026-11-03T16:42:00Z")

    @Test
    fun `the tutorial comes first until Open the chat has been tapped for this date`() {
        assertEquals(AppRoute.ChatTutorial, chatRoute(date.copy(chatTutorialSeen = false), ChatEntry.OpenChat))
        assertEquals(AppRoute.Chat(ChatEntry.OpenChat.wire), chatRoute(date.copy(chatTutorialSeen = true), ChatEntry.OpenChat))
    }

    @Test
    fun `Read and reply is the entry when a message waits, Open chat otherwise`() {
        assertEquals(ChatEntry.OpenChat, chatEntryFor(date, null))
        assertEquals(ChatEntry.ReadReply, chatEntryFor(date.copy(unread = DateUnread(1, ChatReason.RunningLate, "Late", now)), null))
        assertEquals(AppRoute.Chat("read_reply"), chatRoute(date, chatEntryFor(date.copy(unread = DateUnread(1, null, "Hi", now)), null)))
    }

    @Test
    fun `the other person's I'm here card says Open chat, whatever else waits`() {
        assertEquals(ChatEntry.OpenChat, chatEntryFor(date, now))
        assertEquals(ChatEntry.OpenChat, chatEntryFor(date.copy(unread = DateUnread(1, null, "Hi", now)), now))
    }

    @Test
    fun `Open chat on the I'm here card is open_chat even when a message also waits, and the card is cleared after`() {
        val both = date.copy(unread = DateUnread(1, null, "Hi", now), chatTutorialSeen = true)
        val calls = mutableListOf<String>()
        var routed: AppRoute? = null
        openChatFromArrivalCard(both, now, arrivalSeen = { calls += "seen" }) { routed = it; calls += "open" }
        assertEquals(AppRoute.Chat("open_chat"), routed)
        assertEquals(listOf("seen", "open"), calls)
        // What the host used to do: read the screen after the card was cleared.
        assertEquals(ChatEntry.ReadReply, chatEntryFor(both, null))
    }

    @Test
    fun `an entry reads back from its wire value, an unknown one as none`() {
        assertEquals(ChatEntry.Tutorial, ChatEntry.fromWire("tutorial"))
        assertEquals(ChatEntry.Notification, ChatEntry.fromWire("notification"))
        assertNull(ChatEntry.fromWire("somewhere"))
    }

    @Test
    fun `a called-off outcome routes to J or K with everything it draws, the outcome's own photo first`() {
        val o = EndedOutcome("d1", "Leonie", endedByYou = true, reason = OutcomeReason.CalledOff, youWereHere = true, matchAgain = MatchAnswer.Yes, photoUrl = "https://x/own.jpg")
        assertEquals(AppRoute.CalledOff("d1", "Leonie", "https://x/own.jpg", youWereHere = true, matchAgain = "yes"), calledOffRoute(o, "https://x/held.jpg"))
        assertEquals("https://x/held.jpg", calledOffRoute(o.copy(photoUrl = null), "https://x/held.jpg").photoUrl)
    }

    @Test
    fun `an expired call-off routes to L with the meet time from the outcome, else the held date`() {
        val at = Instant.parse("2026-11-03T18:00:00Z")
        val o = EndedOutcome("d1", "Leonie", endedByYou = true, reason = OutcomeReason.Cancelled, cancelEntry = CancelOrigin.CallOffExpired, meetAt = at)
        assertEquals(AppRoute.CallOffExpired("d1", "Leonie", null, at.toString()), callOffExpiredRoute(o, null))
        assertEquals(at.toString(), callOffExpiredRoute(o.copy(meetAt = null), null, date.copy(meetAt = at))!!.meetAt)
    }

    @Test
    fun `the host reports the tutorial's view and shown, then its acknowledgement with the read time`() {
        val analytics = RecordingAnalytics()
        val events = ChatHostEvents(analytics, clock = { now })
        events.tutorialShown(date)
        now = now.plusSeconds(9)
        events.tutorialAcknowledged(date)
        assertEquals(listOf("screen_viewed", "chat_tutorial_shown", "chat_tutorial_acknowledged"), analytics.names())
        val view = analytics.of("screen_viewed").single().properties
        assertEquals("date_chat_tutorial", view["screen_id"])
        assertEquals("Date - Chat tutorial", view["screen_name"])
        assertEquals("date_screen", view["referrer_screen_id"])
        assertEquals(date.id, analytics.of("chat_tutorial_shown").single().properties["date_id"])
        val ack = analytics.of("chat_tutorial_acknowledged").single().properties
        assertEquals(date.id, ack["date_id"])
        assertEquals(9, ack["read_time_s"])
    }

    @Test
    fun `the chat is one screen view per open, the call-off outcomes one each`() {
        val analytics = RecordingAnalytics()
        val events = ChatHostEvents(analytics, clock = { now })
        events.chatShown(referrer = ProfileScreen.DateChatTutorial)
        events.chatShown(referrer = ProfileScreen.DateScreen)
        events.calledOffShown(expired = false, referrer = ProfileScreen.DateChat)
        events.calledOffShown(expired = true, referrer = ProfileScreen.DateScreen)
        val views = analytics.of("screen_viewed").map { it.properties }
        assertEquals(listOf("date_chat", "date_chat", "date_called_off", "date_calloff_expired"), views.map { it["screen_id"] })
        assertEquals(listOf("Date - Coordinate chat", "Date - Coordinate chat", "Date - Called off together", "Date - Call-off not answered"), views.map { it["screen_name"] })
        assertEquals(listOf("date_chat_tutorial", "date_screen", "date_chat", "date_screen"), views.map { it["referrer_screen_id"] })
    }
}
