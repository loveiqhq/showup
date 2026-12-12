/*
 * DateEndRules.kt
 * ShowUp · Date 06's plain rules (SHOWUP-197)
 *
 * `minutesVsStart` is I'm here's (`imhere/ImHereRules.kt`, SHOWUP-211): the same whole minutes from the agreed meet
 * time, negative before, so the end events and I'm here's agree and the server's `date_ended` matches.
 */
package com.showup.date.end

import com.showup.date.EndReason
import com.showup.imhere.ImHereEntry
import java.time.Instant

/** Which sheet is up: B (and its steps) from the End Date bar or the link, or H (and its steps) from the Report card. */
enum class EndRoute { Wrap, Report }

/** The step inside the sheet: the menu (B or H), C, the guide (E or F), G, or I. */
enum class EndStep { Menu, Met, Guide, NoShow, Uncomfortable }

/** What a menu row picks. `We met` exists on B only, `I don't feel comfortable` on H only. */
enum class EndOption { Met, NoShow, Uncomfortable }

/** R11: the no-show end unlocks at the AGREED meet time, to the second. */
fun pastMeet(meetAt: Instant, now: Instant): Boolean = !now.isBefore(meetAt)

/** Where the picked option leads: with no I'm here needed, or once one is stored (R9). */
fun endStepAfterGate(option: EndOption): EndStep = when (option) {
    EndOption.Met -> EndStep.Met
    EndOption.NoShow -> EndStep.Guide
    EndOption.Uncomfortable -> EndStep.Uncomfortable
}

/** `We met` needs no I'm here (both confirming in the review counts); the two problem routes need your own. */
fun optionNeedsCheckIn(option: EndOption): Boolean = option != EndOption.Met

/**
 * What the scrim, back and a swipe-down do on [step]. The reference draws C inside `ModalShell onCancel={onClose}`:
 * a dismiss there CLOSES the sheet, and only C's own `Cancel` button goes back to B. E / F, G and I are
 * `onCancel={onBack}`: one step up.
 */
fun scrimClosesSheet(step: EndStep): Boolean = step == EndStep.Menu || step == EndStep.Met

/** Date 06 lands once per ended date: the host's guard, so a read that sees the end before navigation cannot route twice. */
class LandedOnce {
    private var last: String? = null

    /** True the first time [dateId] is seen, false for every later call with it. */
    fun first(dateId: String): Boolean {
        if (last == dateId) return false
        last = dateId
        return true
    }
}

/** The reason the CTA of [step] ends the date with; null where no CTA ends it. */
fun endReasonFor(step: EndStep): EndReason? = when (step) {
    EndStep.Met -> EndReason.Met
    EndStep.NoShow -> EndReason.PartnerNoShow
    EndStep.Uncomfortable -> EndReason.Uncomfortable
    EndStep.Menu, EndStep.Guide -> null
}

/** The guide's end button: its label, whether it answers a tap, and whether it leads with the clock icon. */
data class GuideEnd(val label: String, val enabled: Boolean, val clock: Boolean)

fun guideEnd(pastMeet: Boolean, meetTime: String): GuideEnd =
    if (pastMeet) {
        GuideEnd(DateEndCopy.END_OPEN, enabled = true, clock = false)
    } else {
        GuideEnd(DateEndCopy.END_LOCKED.format(meetTime), enabled = false, clock = true)
    }

/** `Message {name}` is hidden while the chat is locked; the end button moves up. */
fun messageShown(chatOpen: Boolean): Boolean = chatOpen

/**
 * The I'm here entry a problem route asks for before your own I'm here (SHOWUP-211, §41): `report` from H. B has none:
 * `wrapup` is retired, because End date -- B's only way in -- is drawn only after your own I'm here; were B reached
 * without one, its problem rows go back to the menu, as a `not_checked_in` refusal does.
 */
fun gateEntryFor(route: EndRoute): ImHereEntry? = when (route) {
    EndRoute.Wrap -> null
    EndRoute.Report -> ImHereEntry.Report
}
