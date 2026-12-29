/*
 * ChangeSamples.kt
 * ShowUp · Date 05's frames drawn still, with nothing wired: SHOWUP-221's A to H ([UPDATE_FRAMES]) and those of
 * SHOWUP-196 it left as built ([LETTERS]). One copy for the previews
 * ([ChangePreviews]), the debug States page and the fit sweep, as [com.showup.imhere.ImHereSamples] is for 211.
 *
 * The values are the kit's (`screen-change-update-reference.jsx`): Leonie, 19:00 at Cafe Krone, Oranienstrasse 42,
 * Kreuzberg; the slots 19:15 to 21:30. Times are the Date screen's sample day (3 Nov 2026,
 * 19:00 Berlin = 18:00Z), the answer-by is 18:15 (binding time - 0:45) and the clock is the sheet's 17:42 (chat open)
 * or 15:55 (chat locked).
 */
package com.showup.change

import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import com.showup.imhere.ImHereSamples
import com.showup.chat.ChatMessage
import com.showup.chat.ChatReason
import com.showup.chat.ChatSamples
import com.showup.chat.ChatScreen
import com.showup.chat.ChatUi
import com.showup.date.ActiveDate
import com.showup.date.DateSamples
import com.showup.date.DateScreen
import com.showup.date.DateUi
import java.time.Instant
import java.time.ZoneId

object ChangeSamples {
    val ZONE: ZoneId = DateSamples.ZONE
    private val MEET: Instant = Instant.parse("2026-11-03T18:00:00Z")
    private val DEADLINE: Instant = MEET.minusSeconds(2700)

    private fun berlin(hhmm: String): Instant = Instant.parse("2026-11-03T$hhmm:00Z").minusSeconds(3600)

    /** The kit's slot list, 19:15 to 21:30 in 15-minute steps. */
    val SLOTS: List<Instant> = (0..9).map { MEET.plusSeconds(900L * (it + 1)) }

    val CTX = ChangeSheetContext(name = "Leonie", bindingTime = MEET, slots = SLOTS, zone = ZONE)

    /** My 19:30 suggestion, sent 17:41. */
    val MINE_TIME = ChangeSuggestion(
        id = "s-mine-time", kind = ChangeKind.Time, byYou = true, time = berlin("19:30"), place = null,
        wasTime = MEET, wasPlaceName = null, deadline = DEADLINE, createdAt = berlin("17:41"),
    )

    /** Leonie's 19:30 suggestion, sent 17:38. */
    val THEIRS_TIME = MINE_TIME.copy(id = "s-theirs-time", byYou = false, createdAt = berlin("17:38"))

    /** 221 E: mine, not agreed by 18:15 -- the server's snapshot of the binding time then. */
    val EXPIRED_TIME = MINE_TIME.copy(id = "s-expired", status = ChangeStatus.Expired, expiredAt = DEADLINE, expiredBindingTime = MEET)

    /** 221 C: Leonie's, and you kept 19:00. */
    val YOU_KEPT = THEIRS_TIME.copy(id = "s-you-kept", status = ChangeStatus.Kept, answeredAt = berlin("17:40"))

    /** 221 D: mine, and Leonie kept 19:00. */
    val THEY_KEPT = MINE_TIME.copy(id = "s-they-kept", status = ChangeStatus.Kept, answeredAt = berlin("17:42"))

    /** 221 G: Leonie's, made at 16:02 and still open when messaging opened at 17:30. */
    val EARLY_TIME = THEIRS_TIME.copy(id = "s-early", createdAt = berlin("16:02"), messagingOpenedAt = berlin("17:30"))

    /** 221 H: Leonie's Bar Lenz suggestion from 16:58, still open when places were retired. */
    val RETIRED_PLACE = ChangeSuggestion(
        id = "s-retired", kind = ChangeKind.Place, byYou = false, time = null,
        place = ChangePlace("p-lenz", "Bar Lenz", PlaceType.Bar, "Lausitzer Platz 9, Kreuzberg"),
        wasTime = MEET, wasPlaceName = "Cafe Krone", status = ChangeStatus.Retired, deadline = DEADLINE,
        createdAt = berlin("16:58"), answeredAt = berlin("17:30"),
    )

    private val CHANGE = DateChange(slots = SLOTS, timeWas = null, pending = emptyList())

    /** The date with a later time still possible and nothing open. */
    val DATE: ActiveDate = DateSamples.DATE.copy(change = CHANGE, changeAllowed = true)

    private fun withPending(vararg open: ChangeSuggestion) = DATE.copy(change = CHANGE.copy(pending = open.toList()))

    /** Leonie's earlier message, which the thread frames seed (the kit's `CHANGE_SEED`). */
    val SEED = ChatMessage("seed", ChatReason.OnMyWay, "Looking forward to tonight!", fromYou = false, sentAt = berlin("17:20"), read = null)

    private val CHAT_DATE = DATE.copy(coordinateOpen = true, chatTutorialSeen = true)

    /** A thread over [DATE] holding [suggestions]. */
    fun chatUi(vararg suggestions: ChangeSuggestion, failed: Set<String> = emptySet(), messages: List<ChatMessage> = listOf(SEED)): ChatUi =
        ChatSamples.B.copy(date = CHAT_DATE, messages = messages, suggestions = suggestions.toList(), agreeFailed = failed)

    /** The Date screen at [now] (locked before 16:30Z, open after). */
    fun dateUi(date: ActiveDate, now: Instant = DateSamples.B_NOW, agreeFailed: Boolean = false) =
        DateUi(date = date, now = now, loading = false, agreeFailed = agreeFailed)

    /** A: the time picker with 19:30 picked. */
    val A = ChangePickerUi(ChangeEntry.CoordinateTile, slot = SLOTS[1])

    /** K: A with the send error. */
    val K = A.copy(sendFailed = true)

    /** D: my time, open. */
    val D_DATE = withPending(MINE_TIME)

    /** E, L and 221 F: Leonie's time request, with her unread message under it. */
    val E_DATE = withPending(THEIRS_TIME).copy(changeRequest = THEIRS_TIME, unread = DateSamples.UNREAD)

    /** G: the time agreed, 19:30 now binding, `Changed · was 19:00`. */
    val G_DATE = DATE.copy(meetAt = SLOTS[1], change = CHANGE.copy(timeWas = MEET))

    @Composable
    private fun picker(ui: ChangePickerUi) = ChangePickerScreen(CTX, ui, {}, {}, {})

    @Composable
    private fun chat(ui: ChatUi) = ChatScreen(ui, ZONE, {}, { _, _ -> }, {}, {}, {}, {}, {}, {}, {})

    /** The Date screen with Date 03's I'm here bar in its footer (before the window, at the frame's clock). */
    @Composable
    private fun date(ui: DateUi) = DateScreen(ui, ZONE, imHereBar = { ImHereSamples.bar(ui.now) })

    /** Frame [id] -- one of [UPDATE_FRAMES], [LETTERS], or "L-thread" -- drawn as the ticket's kit props draw it. */
    @Composable
    fun frame(id: String) {
        when (id) {
            "221A" -> picker(A)
            "221B" -> chat(chatUi(THEIRS_TIME))
            "221C" -> chat(chatUi(YOU_KEPT))
            "221D" -> chat(chatUi(THEY_KEPT))
            "221E" -> chat(chatUi(EXPIRED_TIME))
            "221F" -> date(dateUi(E_DATE.copy(unread = null), DateSamples.A_NOW))
            "221G" -> chat(chatUi(EARLY_TIME, messages = emptyList()))
            "221H" -> chat(chatUi(RETIRED_PLACE))
            "C" -> chat(chatUi(MINE_TIME))
            "D" -> date(dateUi(D_DATE))
            "E" -> date(dateUi(E_DATE))
            "G" -> date(dateUi(G_DATE))
            "I" -> date(dateUi(DATE, DateSamples.A_NOW))
            "K" -> picker(K)
            "L" -> date(dateUi(E_DATE, agreeFailed = true))
            "L-thread" -> chat(chatUi(THEIRS_TIME, failed = setOf(THEIRS_TIME.id)))
            else -> Text("Unknown change frame $id")
        }
    }

    /** SHOWUP-221's frames, in the ticket's order. */
    val UPDATE_FRAMES = ('A'..'H').map { "221$it" }

    /** SHOWUP-196's frames that 221 did not redraw. */
    val LETTERS = listOf("C", "D", "E", "G", "I", "K", "L")
}
