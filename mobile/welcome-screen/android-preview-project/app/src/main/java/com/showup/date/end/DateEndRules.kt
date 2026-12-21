/*
 * DateEndRules.kt
 * ShowUp · Date 06's plain rules (SHOWUP-213, the 9 Dec 2026 rebuild + the 14 Dec rule)
 *
 * `minutesVsStart` is I'm here's (`imhere/ImHereRules.kt`, SHOWUP-211): the same whole minutes from the agreed meet
 * time, negative before, so the end events and I'm here's agree and the server's `date_ended` matches.
 */
package com.showup.date.end

import com.showup.date.EndReason
import com.showup.imhere.ImHereWindow
import com.showup.imhere.windowAt
import java.time.Instant

/**
 * R1: flow 10 (the reviews) is not built. While false, C / D's CTA reads `End date` and its whole "What happens next"
 * card is hidden (both its lines are review lines, and a heading with no lines is not drawn), and L's second line is
 * hidden. Flip it when flow 10 ships; every string stays in [DateEndCopy] so the checker can read it.
 */
const val REVIEWS_SHIPPED = false

/** Which sheet is up: B (and its steps) from the date status bar, or I / J (and its steps) from the Report card. */
enum class EndRoute { Wrap, Report }

/** The step inside the sheet: the menu (B, I or J), C / D, the guide (E or F), G, L, or K (Date 03's `Tap I'm here first`). */
enum class EndStep { Menu, Met, Guide, NoShow, Uncomfortable, First }

/** What a menu row picks. `Yes` / `No` are B's, `No-show` / `Uncomfortable` are Report's. */
enum class EndOption { Met, NoShow, Uncomfortable }

/** The minutes after the agreed meet time from which `partner_no_show` can end the date (R12). */
const val NO_SHOW_MINUTES = 10L

/** R11: End date unlocks at the AGREED meet time, to the second. */
fun pastMeet(meetAt: Instant, now: Instant): Boolean = !now.isBefore(meetAt)

/** R12: the guide's end button unlocks at meet + 10 minutes, to the second. */
fun noShowOpen(meetAt: Instant, now: Instant): Boolean = !now.isBefore(meetAt.plusSeconds(NO_SHOW_MINUTES * 60))

/** `{meet + 10}`, the instant the guide's end button names. */
fun noShowAt(meetAt: Instant): Instant = meetAt.plusSeconds(NO_SHOW_MINUTES * 60)

/** The steps each sheet can show: a step outside its route's set is not drawn, a restored one is sent to the menu. */
fun stepBelongs(route: EndRoute, step: EndStep): Boolean = when (route) {
    EndRoute.Wrap -> step != EndStep.Uncomfortable && step != EndStep.First
    EndRoute.Report -> step != EndStep.Met
}

/** Where a menu pick leads once its conditions hold: B's Yes to C, either No to the guide, `I don't feel comfortable` to L. */
fun endStepFor(option: EndOption): EndStep = when (option) {
    EndOption.Met -> EndStep.Met
    EndOption.NoShow -> EndStep.Guide
    EndOption.Uncomfortable -> EndStep.Uncomfortable
}

/**
 * I / J's rows. `My date isn't showing up` is absent once the two met for a fact, and (Philipp, 21 Dec 2026: "Hide the
 * cause") once meet + 30 has passed with no I'm here of your own: waiting makes no sense any more, and the I'm here
 * window is closed, so the only thing left to report is `I don't feel comfortable`.
 */
fun reportOptions(met: Boolean, checkedIn: Boolean = true, window: ImHereWindow = ImHereWindow.Open): List<EndOption> =
    if (met || (!checkedIn && window == ImHereWindow.Closed)) listOf(EndOption.Uncomfortable)
    else listOf(EndOption.NoShow, EndOption.Uncomfortable)

/**
 * What the scrim, back and a swipe-down do on [step]. The reference draws C inside `ModalShell onCancel={onClose}`: a
 * dismiss there CLOSES the sheet, and only C's own `Cancel` button goes back to B (and, met for a fact, closes). E / F, G,
 * K and L are `onCancel={onBack}`: one step up.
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
    EndStep.Menu, EndStep.Guide, EndStep.First -> null
}

/** The guide's end button: its label, whether it answers a tap, and whether it leads with the clock icon. */
data class GuideEnd(val label: String, val enabled: Boolean, val clock: Boolean)

/** [endFrom] is `{meet + 10}` formatted; [open] is [noShowOpen] on the screen's clock. */
fun guideEnd(open: Boolean, endFrom: String): GuideEnd =
    if (open) {
        GuideEnd(DateEndCopy.END_OPEN, enabled = true, clock = false)
    } else {
        GuideEnd(DateEndCopy.END_LOCKED.format(endFrom), enabled = false, clock = true)
    }

/** `Message {name}` is hidden while the chat is locked; the end button moves up. */
fun messageShown(chatOpen: Boolean): Boolean = chatOpen

/** C / D's CTA: `End date and review`, or `End date` until flow 10 ships (R1). */
fun metCta(reviews: Boolean = REVIEWS_SHIPPED): String = if (reviews) DateEndCopy.C_CTA else DateEndCopy.END_DATE

/** C / D's "What happens next" lines, empty (the card is hidden) until flow 10 ships (R1). */
fun metSteps(reviews: Boolean = REVIEWS_SHIPPED): List<String> =
    if (reviews) listOf(DateEndCopy.C_STEP_1, DateEndCopy.C_STEP_2) else emptyList()

/** L's "What happens next" lines: the home line always, the review line once flow 10 ships (R1). */
fun headOutSteps(reviews: Boolean = REVIEWS_SHIPPED): List<String> =
    if (reviews) listOf(DateEndCopy.L_STEP_1, DateEndCopy.L_STEP_2) else listOf(DateEndCopy.L_STEP_1)

/** K's `I'm here` answers only inside I'm here's window on the screen's clock (R4); outside it K says when it opens. */
fun firstCanTap(opensAt: Instant, closesAt: Instant, now: Instant): Boolean =
    windowAt(opensAt, closesAt, now) == ImHereWindow.Open
