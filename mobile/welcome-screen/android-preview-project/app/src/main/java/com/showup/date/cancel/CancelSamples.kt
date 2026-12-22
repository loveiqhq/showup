/*
 * CancelSamples.kt
 * ShowUp · SHOWUP-214's frames A to H drawn still, with nothing wired: the sheet over the Date screen in its five states
 * (A to E) and the three outcome screens (F, G, H). One copy for the previews ([CancelPreviews]), the debug States page
 * and the evidence harness.
 *
 * The values are the kit's (`screen-cancel-my-date-reference.jsx`): Leonie, 19:00 at Cafe Krone on the Date screen's
 * sample day (3 Nov 2026). The sheet's clock is 15:55 while the chat is locked (A, B), 17:42 with it open (C, E) and
 * 18:35 Berlin (17:35Z), twenty minutes past Date 05's 18:15 cutoff, for D.
 */
package com.showup.date.cancel

import androidx.compose.foundation.ScrollState
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.remember
import com.showup.change.ChangeSamples
import com.showup.date.ActiveDate
import com.showup.date.DateSamples
import com.showup.date.DateScreen
import com.showup.date.DateUi
import com.showup.date.end.DateEndOver
import com.showup.designsystem.LocalSheetScroll
import com.showup.imhere.ImHereSamples
import com.showup.imhere.ImHereState
import java.time.Instant

object CancelSamples {
    private val ZONE = DateSamples.ZONE

    /** The kit's frame B: what Leonie's person wrote. */
    const val SAMPLE_NOTE = "I'm so sorry — my daughter got sick and I need to stay home tonight. I was really looking forward to meeting you."

    /** B and E's message (68 characters, the counter reads 68/300): the spec sheet's own sample for the sheet frames. */
    const val SHEET_NOTE = "I'm so sorry — my daughter got sick and I need to stay home tonight."

    /** D: twenty minutes past Date 05's cutoff (meet minus 0:45), the chat open. */
    val CLOSED_NOW: Instant = Instant.parse("2026-11-03T17:35:00Z")

    /** The date, no I'm here of this person's yet, the cancel link on, and Date 05's block. */
    private fun date(chatOpen: Boolean): ActiveDate =
        ImHereSamples.here(ChangeSamples.DATE.copy(coordinateOpen = chatOpen, chatTutorialSeen = true, endsEnabled = true), ImHereState.None)

    private fun ui(now: Instant, chatOpen: Boolean, note: String = "", failed: Boolean = false) =
        CancelUi(open = true, note = note, failed = failed, date = date(chatOpen), now = now)

    @Composable
    private fun sheet(ui: CancelUi, scroll: ScrollState?) =
        CompositionLocalProvider(LocalSheetScroll provides scroll) {
            DateEndOver(
                visible = true,
                sheets = { CancelDateSheetHost(ui, ZONE, CancelActions()) },
                content = {
                    DateScreen(
                        DateUi(ui.date!!, ui.now, loading = false), ZONE,
                        imHereBar = { ImHereSamples.bar(ui.now) },
                        statusBar = { ImHereSamples.statusBar() },
                        scroll = remember { ScrollState(0) },
                    )
                },
            )
        }

    /**
     * Frame [id] ("A" to "H"). [scroll] is the one the evidence harness drives to its end: the sheet's for A to E (the
     * solution box, the message and the buttons sit below a short phone's fold), the column's for F, G and H.
     */
    @Composable
    fun frame(id: String, scroll: ScrollState? = null) {
        when (id) {
            "A" -> sheet(ui(DateSamples.A_NOW, chatOpen = false), scroll)
            "B" -> sheet(ui(DateSamples.A_NOW, chatOpen = false, note = SHEET_NOTE), scroll)
            "C" -> sheet(ui(DateSamples.B_NOW, chatOpen = true), scroll)
            "D" -> sheet(ui(CLOSED_NOW, chatOpen = true), scroll)
            // E: the failure can only follow a send, so the message is there and Cancel my date is enabled.
            "E" -> sheet(ui(DateSamples.B_NOW, chatOpen = true, failed = true, note = SHEET_NOTE), scroll)
            "F" -> CancelledByYouScreen("Leonie", null, onFindNext = {}, scroll = scroll ?: remember { ScrollState(0) })
            "G" -> PartnerCancelledScreen("Leonie", null, SAMPLE_NOTE, youWereHere = false, onFindNext = {}, scroll = scroll ?: remember { ScrollState(0) })
            "H" -> PartnerCancelledScreen("Leonie", null, SAMPLE_NOTE, youWereHere = true, onFindNext = {}, scroll = scroll ?: remember { ScrollState(0) })
            else -> Text("Unknown cancel frame $id")
        }
    }

    /** The ticket's frame letters, in order. */
    val LETTERS = listOf("A", "B", "C", "D", "E", "F", "G", "H")
}
