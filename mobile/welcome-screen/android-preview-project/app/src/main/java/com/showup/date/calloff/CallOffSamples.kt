/*
 * CallOffSamples.kt
 * ShowUp · SHOWUP-215's frames A to L drawn still, for the previews, the evidence harness and the gallery
 *
 * The values are the kit's: Leonie, 19:00 Cafe Krone on the Date screen's sample day, the chat's clock 17:42. A to D, F to I are
 * the REAL chat screen in a [ChatUi]; E is the Date screen's hoisted card (212J); J, K and L are the real outcome screens.
 * The live twins (every tap working) are the demo's `215A` to `215L`.
 */
package com.showup.date.calloff

import androidx.compose.foundation.ScrollState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import com.showup.chat.ChatMessage
import com.showup.chat.ChatReason
import com.showup.chat.ChatSamples
import com.showup.chat.ChatScreen
import com.showup.chat.ChatUi
import com.showup.date.CallOff
import com.showup.date.CallOffStatus
import com.showup.date.DateSamples
import com.showup.date.DateUpdateSamples
import com.showup.date.MatchAnswer
import com.showup.date.partnerend.meetClock
import java.time.Instant

object CallOffSamples {
    private val ZONE = DateSamples.ZONE
    private val MEET: Instant = ChatSamples.DATE.meetAt
    private val ASKED: Instant = MEET.minusSeconds(81 * 60)

    /** The other person's "I can't make it today", for the chats where the viewer is the one asked. */
    private val LEONIE_CANT = ChatMessage(
        "c2", ChatReason.CantMakeIt, ChatSamples.MATCH_CANT_MAKE_IT, fromYou = false,
        sentAt = ASKED, read = null,
    )

    private fun chat(
        messages: List<ChatMessage>,
        callOff: CallOff? = null,
        canCallOff: Boolean = false,
        kept: Boolean = false,
    ) = ChatUi(
        date = ChatSamples.DATE.copy(callOff = callOff, canCallOff = canCallOff),
        now = ChatSamples.NOW, loading = false, messages = messages, callOffKept = kept,
    )

    private val MINE = listOf(ChatSamples.CANCEL_SENT)
    private fun mine(open: Boolean = true, kept: Boolean = false) =
        CallOff(ASKED, MEET, requestedByYou = true, status = if (open) CallOffStatus.Open else CallOffStatus.Kept)
    private val RECEIVED = CallOff(ASKED, MEET)

    val A = chat(MINE, canCallOff = true)
    val B = chat(MINE, callOff = mine())
    val C = chat(listOf(LEONIE_CANT))
    val D = chat(listOf(LEONIE_CANT), callOff = RECEIVED)
    val F = chat(MINE, callOff = mine(open = false))
    val G = F.copy(cancelSheet = true)
    val H = G.copy(cancelFailed = true)
    val I = F.copy(callOffKept = true)

    @Composable
    private fun screen(ui: ChatUi) = ChatScreen(ui, ZONE, {}, { _, _ -> }, {}, {}, {}, {})

    /** Frame [id], "A" to "L". [scroll] is the outcome screens' column, which the evidence harness drives to its end. */
    @Composable
    fun frame(id: String, scroll: ScrollState? = null) {
        val meet = meetClock(MEET, ZONE, is24h = true)
        val state = scroll ?: remember { ScrollState(0) }
        when (id) {
            "A" -> screen(A)
            "B" -> screen(B)
            "C" -> screen(C)
            "D" -> screen(D)
            "E" -> DateUpdateSamples.frame("J")
            "F" -> screen(F)
            "G" -> screen(G)
            "H" -> screen(H)
            "I" -> screen(I)
            "J" -> CalledOffTogetherScreen("Leonie", null, youWereHere = false, matchAgain = null, onMatchAgain = {}, onFindNext = {}, scroll = state)
            "K" -> CalledOffTogetherScreen("Leonie", null, youWereHere = true, matchAgain = MatchAnswer.Yes, onMatchAgain = {}, onFindNext = {}, scroll = state)
            "L" -> CallOffExpiredScreen("Leonie", null, meet, onFindNext = {}, scroll = state)
            else -> androidx.compose.material3.Text("Unknown call-off frame $id")
        }
    }

    val LETTERS = ('A'..'L').map { it.toString() }
}
