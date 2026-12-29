/*
 * ChatUpdateSamples.kt
 * ShowUp · the Date 02 update's frames A to G as the spec sheet's kit props draw them (SHOWUP-220)
 *
 * One source for the previews, the fit sweep, the evidence and the gallery. E is Date 11's card, G Date 05's early card.
 */
package com.showup.chat

import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import com.showup.change.ChangeSamples
import com.showup.date.DateSamples
import com.showup.date.calloff.CallOffSamples
import com.showup.imhere.ImHerePopup
import com.showup.imhere.ImHereSamples
import com.showup.imhere.ImHereState
import java.time.Instant

object ChatUpdateSamples {
    private val MEET: Instant = ChatSamples.DATE.meetAt

    /** D: 18:30, so no later time can be suggested and the guide says the other second paragraph. */
    val D = ChatSamples.D.copy(now = MEET.minusSeconds(30 * 60))

    /** F: two minutes after the meet time: Change meet time and I can't make it today are gone. */
    val F = ChatSamples.B.copy(now = MEET.plusSeconds(2 * 60), messages = listOf(ChangeSamples.SEED))

    /** B under its sheet: 18:56, your own I'm here just stored. */
    private val B = ChatSamples.B.copy(
        now = ImHereSamples.OPEN_NOW,
        date = ImHereSamples.here(ChatSamples.DATE.copy(changeAllowed = false), ImHereState.You),
    )

    @Composable
    private fun chat(ui: ChatUi) = ChatScreen(ui, DateSamples.ZONE, {}, { _, _ -> }, {}, {}, {}, {}, {}, {}, {})

    /** Frame [id], one of [FRAMES] or "220G". */
    @Composable
    fun frame(id: String) {
        when (id) {
            "220A" -> chat(ChatSamples.B)
            "220B" -> ImHereSamples.over(ImHereSamples.ui(ImHerePopup.QrFirst, ImHereState.You)) { chat(B) }
            "220C" -> chat(ChatSamples.D)
            "220D" -> chat(D)
            "220E" -> CallOffSamples.frame("A")
            "220F" -> chat(F)
            "220G" -> ChangeSamples.frame("221G")
            else -> Text("Unknown chat frame $id")
        }
    }

    /** The States rows; G is SHOWUP-221's row. */
    val FRAMES = ('A'..'F').map { "220$it" }
}
