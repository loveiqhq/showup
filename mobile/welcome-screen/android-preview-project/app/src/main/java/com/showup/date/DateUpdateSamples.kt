/*
 * DateUpdateSamples.kt
 * ShowUp · the Date 01 update's frames A, B, G, J, H, I and D as the spec sheet's kit props draw them (SHOWUP-212)
 *
 * One source for the gallery's picture fallback and the evidence harness, so the two never show different frames.
 * The States rows open live on the demo date; these are what the gallery draws if one is opened there.
 */
package com.showup.date

import androidx.compose.foundation.ScrollState
import androidx.compose.runtime.Composable
import androidx.compose.ui.unit.dp
import androidx.compose.material3.Text
import com.showup.change.ChangeSamples
import com.showup.date.matchmate.MatchMateCard
import com.showup.date.matchmate.MatchMateSamples
import com.showup.imhere.ImHereSamples
import com.showup.imhere.ImHereState
import java.time.Instant

object DateUpdateSamples {
    val LETTERS: List<String> = listOf("A", "B", "G", "J", "H", "I", "D-end")

    private val QUESTION: String = MatchMateSamples.ALL.first { it.id == "ib_017" }.text

    private val MEET: Instant = DateSamples.DATE.meetAt
    private val AT_1555: Instant = DateSamples.A_NOW
    private val AT_1742: Instant = DateSamples.B_NOW
    private val AT_1856: Instant = MEET.minusSeconds(4 * 60)

    private val BASE = DateSamples.DATE.copy(endsEnabled = true)
    private val OPEN = BASE.copy(coordinateOpen = true, chatTutorialSeen = true)
    private val LOCKED = BASE.copy(changeAllowed = true)

    /** H: your own 19:30 waiting at 15:55; the pill stays, the link is gone for good. */
    private val MINE = ChangeSamples.DATE.copy(
        endsEnabled = true, changeAllowed = true, cancelLinkGone = CancelLinkGone.SuggestedTime,
        change = ChangeSamples.DATE.change!!.copy(pending = listOf(ChangeSamples.MINE_TIME)),
    )

    @Composable
    private fun screen(date: ActiveDate, now: Instant, scroll: ScrollState?, here: Boolean = false) {
        DateScreen(
            DateUi(date, now, loading = false), DateSamples.ZONE, showReport = true,
            imHereBar = { ImHereSamples.bar(now) },
            statusBar = { if (here) ImHereSamples.statusBar() },
            // Match Mate's card in its slot, on the question the sheet shows (ib_017), as a real date's deck would.
            matchMate = { MatchMateCard(QUESTION, onNext = {}) },
            scroll = scroll ?: androidx.compose.foundation.rememberScrollState(),
        )
    }

    /** Frame [id], a letter of [LETTERS]; [scroll] is the Date screen's, which D's end drives. */
    @Composable
    fun frame(id: String, scroll: ScrollState? = null) {
        when (id) {
            "A", "D-end" -> screen(LOCKED, AT_1555, scroll)
            // A scrolled until the line and the Change meet time pill clear the pinned bar: the ticket's subject, in view.
            "A-pill" -> {
                val state = scroll ?: androidx.compose.foundation.rememberScrollState()
                val px = with(androidx.compose.ui.platform.LocalDensity.current) { 150.dp.roundToPx() }
                androidx.compose.runtime.LaunchedEffect(state.maxValue) { if (state.maxValue > 0) state.scrollTo(px) }
                screen(LOCKED, AT_1555, state)
            }
            "B" -> screen(OPEN, AT_1856, scroll)
            "G" -> screen(OPEN.copy(imHere = OPEN.imHere.copy(state = ImHereState.You)), AT_1856, scroll, here = true)
            "J" -> screen(OPEN.copy(callOff = CallOff(MEET.minusSeconds(81 * 60), MEET)), AT_1742, scroll)
            "H" -> screen(MINE, AT_1555, scroll)
            "I" -> screen(OPEN.copy(cancelLinkGone = CancelLinkGone.CantMakeIt), AT_1742, scroll)
            else -> Text("Unknown state $id (Date update)")
        }
    }
}
