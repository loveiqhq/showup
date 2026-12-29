/*
 * ChatThread.kt
 * ShowUp · what the thread shows: messages, suggestion cards and system lines in one time order (SHOWUP-196)
 *
 * The server keeps messages and suggestions apart (a suggestion is NOT a message: no `message_sent`, no
 * unread), so the phone merges them for the eye only, oldest first. A card sits at `createdAt`; the system
 * line an answer leaves sits at `answeredAt` (agreed, kept, retired) or `expiredAt` (expired) -- the card keeps its own
 * place. A card from before messaging opened, still open then, is the thread's FIRST item, its line under it (SHOWUP-221).
 * A replaced card stays where it was and posts no line. Messages that failed to send stay at the foot, as
 * before: they were never in the server's order.
 */
package com.showup.chat

import com.showup.change.ChangeCopy
import com.showup.change.ChangeStatus
import com.showup.change.ChangeSuggestion
import com.showup.change.changeClock
import java.time.Instant
import java.time.ZoneId

sealed interface ThreadItem {
    val key: String
    val at: Instant

    data class Message(val message: ChatMessage) : ThreadItem {
        override val key get() = "message:${message.id}"
        override val at get() = message.sentAt
    }

    data class Card(val suggestion: ChangeSuggestion) : ThreadItem {
        override val key get() = "card:${suggestion.id}"
        override val at get() = suggestion.createdAt
    }

    /** [agreed]: the success tone and `check`; otherwise the muted tone and `clock`. */
    data class System(val id: String, val text: String, val agreed: Boolean, override val at: Instant) : ThreadItem {
        override val key get() = "system:$id"
    }
}

/**
 * The line a suggestion's answer leaves, in the client's words from the server's facts; null when it left
 * none (pending, replaced) or the facts are missing. All times are `HH:mm` on [zone].
 */
fun systemLineFor(s: ChangeSuggestion, name: String, zone: ZoneId): ThreadItem.System? {
    fun line(text: String, at: Instant, agreed: Boolean = false) = ThreadItem.System(s.id, text, agreed, at)
    return when (s.status) {
        ChangeStatus.Agreed -> {
            val at = s.answeredAt
            val time = s.time
            if (at != null && time != null) line(ChangeCopy.SYSTEM_TIME.format(changeClock(time, zone)), at, agreed = true) else null
        }
        ChangeStatus.Expired -> {
            val at = s.expiredAt
            val time = s.expiredBindingTime
            if (at != null && time != null) line(ChangeCopy.SYSTEM_EXPIRED.format(changeClock(s.deadline, zone), changeClock(time, zone)), at) else null
        }
        // An open suggestion's `wasTime` is the binding time, so it is the time that was kept.
        ChangeStatus.Kept -> s.answeredAt?.let { at ->
            val time = changeClock(s.wasTime, zone)
            line(if (s.byYou) ChangeCopy.SYSTEM_KEPT_THEY.format(name, time) else ChangeCopy.SYSTEM_KEPT_YOU.format(time), at)
        }
        ChangeStatus.Retired -> {
            val at = s.answeredAt
            val place = s.wasPlaceName
            if (at != null && place != null) line(ChangeCopy.SYSTEM_RETIRED.format(place), at) else null
        }
        ChangeStatus.Pending, ChangeStatus.Replaced -> null
    }
}

/** Under the match's early card: messaging opened, and it can be answered here (SHOWUP-221 G). Theirs only: it says "answer". */
private fun openedLineFor(s: ChangeSuggestion, name: String, zone: ZoneId): ThreadItem.System? =
    s.messagingOpenedAt?.takeIf { !s.byYou }?.let {
        ThreadItem.System("${s.id}:opened", ChangeCopy.SYSTEM_OPENED.format(changeClock(it, zone), name), agreed = false, at = it)
    }

/** Rank on a tie: what was said, then the card, then what the answer left. */
private fun ThreadItem.rank() = when (this) {
    is ThreadItem.Message -> 0
    is ThreadItem.Card -> 1
    is ThreadItem.System -> 2
}

/** The early card and its line, then messages and suggestions by time, oldest first (stable), then the messages that failed to send. */
fun buildThread(messages: List<ChatMessage>, suggestions: List<ChangeSuggestion>, name: String, zone: ZoneId): List<ThreadItem> {
    val sent = messages.filter { !it.failed }.map { ThreadItem.Message(it) }
    val (early, later) = suggestions.partition { it.messagingOpenedAt != null }
    val lines = suggestions.mapNotNull { systemLineFor(it, name, zone) }
    val first = early.flatMap { listOfNotNull(ThreadItem.Card(it), openedLineFor(it, name, zone)) }
    val merged = (sent + later.map { ThreadItem.Card(it) } + lines).sortedWith(compareBy<ThreadItem> { it.at }.thenBy { it.rank() })
    return first + merged + messages.filter { it.failed }.map { ThreadItem.Message(it) }
}
