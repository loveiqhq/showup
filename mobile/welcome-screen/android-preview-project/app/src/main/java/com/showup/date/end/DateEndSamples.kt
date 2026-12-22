/*
 * DateEndSamples.kt
 * ShowUp · SHOWUP-213's frames A to L drawn still, with nothing wired -- the date status bar's locked End date, the wrap
 * sheet's menu and steps, the report sheet, Date 03's `Tap I'm here first`, and the failed end. One copy for the previews
 * ([DateEndPreviews]), the debug States page and the evidence harness, as [com.showup.change.ChangeSamples] is for 196.
 *
 * The values are the kit's (`screen-end-report-reference.jsx`): Leonie, 19:00 at Cafe Krone on the Date screen's sample
 * day (3 Nov 2026, 19:00 Berlin = 18:00Z). The clocks are the kit's: 18:56 for A and K (inside I'm here's window, before
 * the meet time), 19:04 for the rest, and 19:14 (past meet + 10) for F, G and H.
 */
package com.showup.date.end

import androidx.compose.foundation.ScrollState
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import com.showup.designsystem.LocalSheetScroll
import com.showup.imhere.DateStatusBar
import com.showup.imhere.imHereClock
import com.showup.imhere.ImHereSamples
import com.showup.imhere.ImHereState
import com.showup.date.ActiveDate
import com.showup.date.DateSamples
import com.showup.date.DateScreen
import com.showup.date.DateUi
import java.time.Instant

object DateEndSamples {
    private val ZONE = DateSamples.ZONE
    private const val NAME = "Leonie"

    /** 18:56: A and K, the bar's window open and the meet time not yet reached. */
    val BEFORE_NOW: Instant = Instant.parse("2026-11-03T17:56:00Z")

    /** 19:04: B to E, I, J and L, past the meet time and before meet + 10. */
    val AFTER_NOW: Instant = Instant.parse("2026-11-03T18:04:00Z")

    /** 19:14: past meet + 10, where F's end button is live. */
    val PAST_NOW: Instant = Instant.parse("2026-11-03T18:14:00Z")

    /** 19:31: past meet + 30, where I'm here never opens again and K says nothing about it. */
    val LATE_NOW: Instant = Instant.parse("2026-11-03T18:31:00Z")

    /** The date these frames draw: the chat open, the end routes on, [checkedIn] this person's own I'm here, [met] a scan on top. */
    private fun date(checkedIn: Boolean = true, met: Boolean = false): ActiveDate =
        ImHereSamples.here(
            DateSamples.DATE.copy(coordinateOpen = true, chatTutorialSeen = true, endsEnabled = true),
            when {
                !checkedIn -> ImHereState.None
                met -> ImHereState.Both
                else -> ImHereState.You
            },
            met = met,
        )

    private fun ui(
        step: EndStep,
        route: EndRoute = EndRoute.Wrap,
        now: Instant = AFTER_NOW,
        failed: Boolean = false,
        checkedIn: Boolean = true,
        met: Boolean = false,
    ) = DateEndUi(route = route, step = step, date = date(checkedIn, met), now = now, failed = failed, checkedIn = checkedIn)

    /** The Date screen the sheet is drawn over: the status bar (K, or M once met) with End date locked before the meet time. */
    @Composable
    private fun dateScreen(checkedIn: Boolean = true, met: Boolean = false, now: Instant = AFTER_NOW) {
        val d = date(checkedIn, met)
        DateScreen(
            DateUi(d, now, loading = false), ZONE,
            imHereBar = { ImHereSamples.bar(now) },
            statusBar = { bar(met, now) },
        )
    }

    @Composable
    private fun bar(met: Boolean, now: Instant) =
        DateStatusBar(
            NAME, onEnd = {}, onPartnerHere = if (met) null else ({}),
            endFrom = if (pastMeet(DateSamples.DATE.meetAt, now)) null else imHereClock(DateSamples.DATE.meetAt, ZONE),
        )

    @Composable
    private fun sheet(ui: DateEndUi, scroll: ScrollState?) =
        CompositionLocalProvider(LocalSheetScroll provides scroll) {
            DateEndOver(
                visible = true,
                sheets = { DateEndSheetHost(ui, NAME, ZONE, EndActions()) },
                content = { dateScreen(ui.checkedIn, ui.met, ui.now) },
            )
        }

    /**
     * Frame [id] ("A" to "L"), drawn as the ticket's kit props draw it. [scroll] is the sheet's, which the evidence
     * harness drives to its end where what tells the frame apart (E, F and L's buttons) is below a short phone's fold.
     */
    @Composable
    fun frame(id: String, scroll: ScrollState? = null) {
        when (id) {
            // A: your own I'm here, the window open at 18:56, End date locked in K's stacked bar.
            "A" -> dateScreen(checkedIn = true, met = false, now = BEFORE_NOW)
            "B" -> sheet(ui(EndStep.Menu), scroll)
            "C" -> sheet(ui(EndStep.Met), scroll)
            // D: met for a fact, End date opens straight on C with Cancel closing it.
            "D" -> sheet(ui(EndStep.Met, met = true), scroll)
            "E" -> sheet(ui(EndStep.Guide), scroll)
            "F" -> sheet(ui(EndStep.Guide, now = PAST_NOW), scroll)
            "G" -> sheet(ui(EndStep.NoShow, now = PAST_NOW), scroll)
            "H" -> sheet(ui(EndStep.NoShow, now = PAST_NOW, failed = true), scroll)
            "I" -> sheet(ui(EndStep.Menu, route = EndRoute.Report), scroll)
            "J" -> sheet(ui(EndStep.Menu, route = EndRoute.Report, met = true), scroll)
            // K is Date 03's sheet, Report before your own I'm here (18:56: inside the window).
            "K" -> sheet(ui(EndStep.First, route = EndRoute.Report, now = BEFORE_NOW, checkedIn = false), scroll)
            // Not a ticket letter (so not in [LETTERS]): K after meet + 30, title and Not now only (SHOWUP-213, Esma).
            "K-late" -> sheet(ui(EndStep.First, route = EndRoute.Report, now = LATE_NOW, checkedIn = false), scroll)
            // Not a ticket letter either: I after meet + 30 with no I'm here of yours -- `My date isn't showing up` is hidden
            // (Philipp, 21 Dec 2026), only `I don't feel comfortable` stays.
            "I-late" -> sheet(ui(EndStep.Menu, route = EndRoute.Report, now = LATE_NOW, checkedIn = false), scroll)
            "L" -> sheet(ui(EndStep.Uncomfortable, route = EndRoute.Report), scroll)
            else -> Text("Unknown end frame $id")
        }
    }

    /** The ticket's frame letters, in order. */
    val LETTERS = listOf("A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L")

    /** The frames the evidence shoots: K is Date 03's, so the ticket's 33 images are these 11 at three sizes. */
    val EVIDENCE_LETTERS = LETTERS - "K"
}
