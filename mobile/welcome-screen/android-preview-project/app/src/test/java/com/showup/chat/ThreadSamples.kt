/*
 * ThreadSamples.kt
 * ShowUp · the Date 05 suggestions the thread tests share (SHOWUP-196, 221): 18:15 in Berlin, answer by 17:30, read at
 * 17:25 ([NOW]).
 */
package com.showup.chat

import com.showup.change.ChangeKind
import com.showup.change.ChangePlace
import com.showup.change.ChangeStatus
import com.showup.change.ChangeSuggestion
import com.showup.change.PlaceType
import java.time.Instant

object ThreadSamples {
    /** Five minutes before the answer deadline: a new time can still be suggested. */
    val NOW: Instant = at("17:25")

    /** The sample date at 18:15 Berlin, the time the suggestions below are measured against; `changeAllowed` is on. */
    val DATE = ChatSamples.DATE.copy(meetAt = at("18:15"), changeAllowed = true)

    private fun at(hhmmBerlin: String) = Instant.parse("2026-11-03T$hhmmBerlin:00Z").minusSeconds(3600)

    /** Leonie's pending time suggestion: 18:30, answer by 17:30, sent 17:10. */
    val THEIRS_TIME = ChangeSuggestion(
        id = "t1", kind = ChangeKind.Time, byYou = false, time = at("18:30"), place = null,
        wasTime = at("18:15"), wasPlaceName = null, deadline = at("17:30"), createdAt = at("17:10"),
    )

    /** My pending time suggestion: 18:45, sent 17:12. */
    val MINE_TIME = THEIRS_TIME.copy(id = "m1", byYou = true, time = at("18:45"), createdAt = at("17:12"))

    val AGREED_TIME = THEIRS_TIME.copy(status = ChangeStatus.Agreed, answeredAt = at("17:20"))
    val REPLACED = THEIRS_TIME.copy(id = "t0", status = ChangeStatus.Replaced, createdAt = at("17:05"))
    val EXPIRED = THEIRS_TIME.copy(id = "t2", status = ChangeStatus.Expired, expiredAt = at("17:30"), expiredBindingTime = at("18:15"))

    /** I kept Leonie's 18:15; and Leonie kept mine. */
    val YOU_KEPT = THEIRS_TIME.copy(id = "k1", status = ChangeStatus.Kept, answeredAt = at("17:21"))
    val THEY_KEPT = MINE_TIME.copy(id = "k2", status = ChangeStatus.Kept, answeredAt = at("17:22"))

    /** Leonie's from before messaging opened at 16:45, still open then. */
    val EARLY = THEIRS_TIME.copy(id = "e1", createdAt = at("15:02"), messagingOpenedAt = at("16:45"))

    /** Leonie's place, still open when places were retired. */
    val RETIRED = ChangeSuggestion(
        id = "p1", kind = ChangeKind.Place, byYou = false, time = null,
        place = ChangePlace("pl1", "Bar Lenz", PlaceType.Bar, "Reichenberger Str. 9"),
        wasTime = at("18:15"), wasPlaceName = "Cafe Krone", deadline = at("17:30"), createdAt = at("17:12"),
        status = ChangeStatus.Retired, answeredAt = at("17:25"),
    )

    fun message(id: String, hhmm: String, fromYou: Boolean) =
        ChatMessage(id, null, "m$id", fromYou, sentAt = at(hhmm), read = if (fromYou) false else null)
}
