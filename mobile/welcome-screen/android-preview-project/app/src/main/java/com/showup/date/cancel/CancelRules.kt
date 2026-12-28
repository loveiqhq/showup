/*
 * CancelRules.kt
 * ShowUp · Date 07's plain rules (SHOWUP-214, rebuilding 198's)
 *
 * The sheet follows Date 05's gate and never a copy of it: [changeTileShown] IS `changeKindAvailable(Time)`, the check
 * Date 01's pill and Date 05's tiles share. `minutesBeforeStart` is the Date screen's (`date/DateRules.kt`), so this
 * sheet's events agree with Date 05's and the server's.
 */
package com.showup.date.cancel

import com.showup.change.ChangeKind
import com.showup.change.changeKindAvailable
import com.showup.chat.ChatCopy
import com.showup.search.meetTime
import com.showup.date.ActiveDate
import com.showup.date.DateState
import com.showup.date.dateState
import com.showup.date.EndedOutcome
import com.showup.date.CancelOrigin
import com.showup.date.OutcomeReason
import java.time.Instant
import java.time.ZoneId

/**
 * The red link shows while the date is active (a date is only passed here while it is), until THIS person's own I'm
 * here is stored -- the other person's does not hide it -- and the end routes are on.
 */
fun cancelLinkShown(date: ActiveDate): Boolean = date.endsEnabled && !date.youHere

/**
 * The link opens the sheet only while it shows, and it is gone for good once this person suggested a time or sent
 * "I can't make it today" (Date 01's `cancelLinkGone`; the server refuses the cancel as well).
 */
fun cancelSheetOpens(date: ActiveDate): Boolean = cancelLinkShown(date) && date.cancelLinkGone == null

/**
 * `Change meet time` and its line: ONE check, the one Date 01's pill and Date 05's tiles use. Before meet - 0:45,
 * neither person has an I'm here (the server's `allowed`), and a later slot exists in the other person's availability.
 * Evaluated with the screen's clock, so the tile goes in place when meet - 0:45 passes while the sheet is open (D).
 */
fun changeTileShown(date: ActiveDate?, now: Instant): Boolean = changeKindAvailable(date?.change, ChangeKind.Time, now)

/**
 * `Message {name}` and its line: only while the chat is open (from meet - 1:30). The ticket wins over the canvas's
 * shortcut. "Open" is the Date screen's own reading ([dateState]: the server's flag OR the device clock past `unlockAt`),
 * so the sheet never hides the button on a screen that already draws the chat open.
 */
fun messageShown(date: ActiveDate?, now: Instant): Boolean =
    date != null && dateState(now, date.unlockAt, date.unread, date.coordinateOpen) != DateState.Locked

/**
 * The blush box shows only with something under its heading: a heading with nothing beneath it would promise a way out
 * the person does not have. (A decision, reported to design.)
 */
fun solutionBoxShown(tile: Boolean, message: Boolean): Boolean = tile || message

/** The note's trimmed length: what the 20 minimum and the server's 20-300 are counted on. */
fun trimmedLength(note: String): Int = note.trim().length

/** Cancel my date is enabled only at 20 or more characters once trimmed: 19 and spaces stays disabled. */
fun canCancel(note: String): Boolean = trimmedLength(note) >= CancelCopy.NOTE_MIN

/** The counter turns to the danger ink from 280, counted on the RAW length. */
fun counterWarns(note: String): Boolean = note.length >= CancelCopy.NOTE_WARN_FROM

/**
 * Input stops at 300, counted raw in UTF-16 units as the server counts. A paste is cut at 300, and a cut that would
 * land between the two halves of a surrogate pair backs off one unit, so an emoji is never split into a lone half.
 */
fun clampNote(raw: String): String {
    val max = CancelCopy.NOTE_MAX
    if (raw.length <= max) return raw
    val cut = if (Character.isHighSurrogate(raw[max - 1])) max - 1 else max
    return raw.substring(0, cut)
}

/**
 * ① `{day} · {meet} · {place}`. The ticket draws `Tonight · 19:00 · Cafe Krone` for a 19:00 date today (Esma, 21 Dec 2026:
 * follow the ticket). "Tonight" only fits an evening, so a date today before [TONIGHT_FROM_HOUR] reads `Today`, and a date
 * tomorrow reads `Tomorrow`, as the Date screen's header line does.
 */
fun guardPill(date: ActiveDate, zone: ZoneId): String {
    val day = when {
        date.meetDay == "tomorrow" -> ChatCopy.TOMORROW
        date.meetAt.atZone(zone).hour >= TONIGHT_FROM_HOUR -> CancelCopy.TONIGHT
        else -> ChatCopy.TODAY
    }
    return listOfNotNull(day, meetTime(date.meetAt, zone), date.place?.name).joinToString(" · ")
}

/** The local hour from which a date today is "Tonight" on the pill. */
const val TONIGHT_FROM_HOUR = 17

/** G and H: the other person cancelled the date. */
fun cancelledOnYou(outcome: EndedOutcome): Boolean = outcome.reason == OutcomeReason.Cancelled && !outcome.endedByYou

/** F: this person's own cancel, found on a read (a cancel the server took whose answer never arrived). */
fun cancelledByYou(outcome: EndedOutcome): Boolean = outcome.reason == OutcomeReason.Cancelled && outcome.endedByYou

/** Where an ended date goes for the person who finds it ended. */
enum class EndedRoute { CancelledByYou, PartnerCancelled, PartnerEnded, CalledOff, CallOffExpired, Land }

/**
 * ONE decision for every way an end reaches a person (the Date screen's read, the chat's poll and its 409 re-read).
 * A date the SERVER closed comes FIRST (Date 09, SHOWUP-218; Date 12, SHOWUP-219): nobody on it ended it, so its screen shows
 * whatever [EndedOutcome.endedByYou] or [EndedOutcome.partnerScreen] say. One with no case this build knows lands: the
 * screen states whether the date counts, and that is never guessed. Then: a date called off together is Date 11's J or K, an unanswered call-off is its L (an end in the chat is retired and lands), a cancel is
 * F for the canceller and G or H for the other person, a Date 06 end by the other person is Date 08 (the server sends
 * [EndedOutcome.partnerScreen] only to the match; an older server sends none, so that end lands), everything else --
 * Date 06's own end -- lands (flow 10 plugs in there).
 */
fun endedRoute(outcome: EndedOutcome): EndedRoute = when {
    outcome.reason == OutcomeReason.TimedOut || outcome.reason == OutcomeReason.AccountGone ->
        if (outcome.endCase != null) EndedRoute.PartnerEnded else EndedRoute.Land
    // Date 11: both people agreed (J or K), or the requester's call-off went unanswered (L, ahead of the plain cancel it counts as).
    outcome.reason == OutcomeReason.CalledOff -> EndedRoute.CalledOff
    cancelledByYou(outcome) && outcome.cancelEntry == CancelOrigin.CallOffExpired -> EndedRoute.CallOffExpired
    cancelledByYou(outcome) -> EndedRoute.CancelledByYou
    cancelledOnYou(outcome) -> EndedRoute.PartnerCancelled
    outcome.partnerScreen != null && !outcome.endedByYou -> EndedRoute.PartnerEnded
    else -> EndedRoute.Land
}
