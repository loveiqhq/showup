/*
 * ImHereCopy.kt
 * ShowUp · I'm here's strings, exactly the ticket's (SHOWUP-211, Date 03)
 *
 * Every template is the ticket's *Copy — final strings*, character for character, with its placeholders kept
 * as the ticket writes them (`{name}`, `{place}`, `{meet − 10}`, `{meet + 30}`, `{time}`) so a test can compare
 * the two directly. The one change is the one the ticket asks for: typographic apostrophes (’). `{name}` is
 * repeated, never a pronoun (8 Dec 2026), and the UI says I’m here, never "check-in" (that is the 48 h Check-In).
 *
 * `ImHereCopyTest` reads the ticket and checks both directions; `audit/verify-im-here.py` (Task 8) and iOS's
 * `ImHereCopy.swift` are the twins.
 */
package com.showup.imhere

object ImHereCopy {
    // ── A–C · the I'm here bar ───────────────────────────────────────────────────────────────
    const val BAR_TITLE = "Your date with {name}"
    const val BAR_LINE = "Tap at your meeting point — from {meet − 10} to {meet + 30}."
    const val IM_HERE = "I’m here"

    /** B: the disabled button before the window. */
    const val BAR_BEFORE = "From {meet − 10}"

    /** The {name}-is-here card after + 30 (N). The bar says [BAR_CLOSED_BOTH_WAYS] since addendum 2. */
    const val BAR_CLOSED = "The I’m here window has closed. If {name} is with you, scan {name}’s code."
    const val SCAN_CODE = "Scan {name}’s code"

    // ── Addendum 2 (2 Jan 2027) · C: after + 30, not tapped: either person shows, the other scans ──
    const val BAR_CLOSED_BOTH_WAYS = "The I’m here window has closed. With {name}? One of you shows a code, the other scans it."
    const val SHOW_MY_CODE = "Show my code"

    /** Under [QR_FALLBACK_TITLE], with no I’m here of your own. */
    const val QR_CLOSED_BODY = "The I’m here window has closed, but a scan still works. When {name} scans this, you’re both confirmed."

    // ── D · checking ─────────────────────────────────────────────────────────────────────────
    const val LOCATING_TITLE = "Checking your location…"
    const val LOCATING_BODY = "Stay at your meeting point, {place}. This takes a few seconds."
    const val CANCEL = "Cancel"

    // ── E · no fix ───────────────────────────────────────────────────────────────────────────
    const val NO_FIX_TITLE = "We couldn’t find your location"
    const val NO_FIX_BODY = "Check your signal, then try again."
    const val TRY_AGAIN = "Try again"
    const val SHOW_CODE_INSTEAD = "Show your code instead"
    const val NOT_NOW = "Not now"

    // ── F · not saved ────────────────────────────────────────────────────────────────────────
    const val NOT_SAVED_TITLE = "Couldn’t save your I’m here"
    const val NOT_SAVED_BODY = "Check your connection and try again."

    // ── G · too far (no distance, ever: 6 Dec 2026) ──────────────────────────────────────────
    const val TOO_FAR_TITLE = "You’re too far away from the meeting point"
    const val TOO_FAR_BODY = "Move closer to {place} and try again."

    // ── Addendum 1 (13 Dec 2026) · the approximate-location sheet, after the too-far group ──
    const val APPROX_TITLE = "Precise location is off"
    const val APPROX_BODY = "I’m here needs your precise location to check you’re at {place}. Turn it on for Show Up, or show your code instead."
    const val OPEN_SETTINGS = "Open settings"

    // ── H · your code, first to tap ──────────────────────────────────────────────────────────
    const val CONFIRMED = "Confirmed"
    const val QR_FIRST_TITLE = "You’re here"
    const val QR_FIRST_BODY = "We’ve let {name} know. When {name} arrives, let {name} scan this."
    const val QR_NOTE = "Only works for this date, tonight."
    const val DONE = "Done"
    const val CONFIRM_INSTEAD = "Confirm {name} is here instead"

    // ── I · show your code instead ───────────────────────────────────────────────────────────
    const val QR_FALLBACK_TITLE = "Show {name} your code"
    const val QR_FALLBACK_BODY = "Your location couldn’t confirm you. When {name} scans this, you’re both confirmed."

    // ── L · from the bar's "{name} is here" ──────────────────────────────────────────────────
    const val QR_ARRIVED_TITLE = "Let {name} scan your code"
    const val QR_ARRIVED_BODY = "When {name} scans this, you’re both confirmed."

    // ── J · the guard ────────────────────────────────────────────────────────────────────────
    const val GUARD_TITLE = "Confirm {name} is here?"
    const val GUARD_BODY = "This confirms {name} came. It can’t be undone."
    const val NOT_YET = "Not yet"
    const val GUARD_YES = "Yes, {name} is here"

    // ── K / M · the date status bar ──────────────────────────────────────────────────────────
    /** K's line (the title is [BAR_TITLE]). */
    const val STATUS_WAITING_LINE = "Is {name} with you? Tap {name} is here."
    const val PARTNER_IS_HERE = "{name} is here"
    const val END_DATE = "End date"

    /** M's line. */
    const val STATUS_BOTH_LINE = "Tap End date when your date is finished."

    // ── N · the other person's card ──────────────────────────────────────────────────────────
    const val CARD_PILL = "Is here"
    const val CARD_TIME = "is here · {time}"
    const val CARD_BODY = "{name} is here at your meeting point."
    const val OPEN_CHAT = "Open chat"

    // ── O / P · the scanner ──────────────────────────────────────────────────────────────────
    /** The scanner's title is [SCAN_CODE]. */
    const val SCANNER_HINT = "Point your camera at the code on {name}’s phone."
    const val SCAN_ERROR = "That code didn’t work. Make sure it’s {name}’s code for tonight, then try again."

    // ── Q · both here ────────────────────────────────────────────────────────────────────────
    const val BOTH_TITLE = "You’re both here"
    const val BOTH_BODY = "Enjoy your date with {name}."
    const val ICE_BREAKER = "Your ice breaker"
    const val ICE_BREAKER_OTHER = "{name} gets a different one."
    const val LETS_GO = "Let’s go"

    // ── the Report entry (built here, wired by Date 06) ──────────────────────────────────────
    const val FIRST_TITLE = "Tap I’m here first."
    const val FIRST_BODY = "So we know you made it to the meeting point."

    /** Outside the window. */
    const val FIRST_BODY_CLOSED = "I’m here opens at {meet − 10}."

    /**
     * The italic run of each headline the reference wraps in `<em>` -- a plain `<em>` in an `h3`, so italic and no
     * orange wash (the h3s are not `.su-underlined`): always the headline's end, so a screen styles it without
     * re-typing a word. `ImHereCopyTest` checks each is the suffix of its title.
     */
    val EMPHASIS: Map<String, String> = mapOf(
        QR_FIRST_TITLE to "here",
        QR_FALLBACK_TITLE to "your code",
        QR_ARRIVED_TITLE to "scan your code",
        BOTH_TITLE to "both here",
    )

    /**
     * Addendum 1's new strings, held OUT of [ALL] (which is checked against the ticket's *Copy — final strings* both
     * ways) and checked against `03-addendum-1-comment.md` instead. The card's closed line is [BAR_CLOSED] and its
     * buttons are [SCAN_CODE] and [OPEN_CHAT], already above.
     */
    val ADDENDUM: List<String> = listOf(APPROX_TITLE, APPROX_BODY, OPEN_SETTINGS)

    /** Addendum 2's, checked against `2027-01-02-copy-and-addendum-2.md` the same way. */
    val ADDENDUM_2: List<String> = listOf(BAR_CLOSED_BOTH_WAYS, SHOW_MY_CODE, QR_CLOSED_BODY)

    /** Every template, for the tests and the checker: no string a screen shows lives outside this list. */
    val ALL: List<String> = listOf(
        BAR_TITLE, BAR_LINE, IM_HERE, BAR_BEFORE, BAR_CLOSED, SCAN_CODE,
        LOCATING_TITLE, LOCATING_BODY, CANCEL,
        NO_FIX_TITLE, NO_FIX_BODY, TRY_AGAIN, SHOW_CODE_INSTEAD, NOT_NOW,
        NOT_SAVED_TITLE, NOT_SAVED_BODY,
        TOO_FAR_TITLE, TOO_FAR_BODY,
        CONFIRMED, QR_FIRST_TITLE, QR_FIRST_BODY, QR_NOTE, DONE, CONFIRM_INSTEAD,
        QR_FALLBACK_TITLE, QR_FALLBACK_BODY,
        QR_ARRIVED_TITLE, QR_ARRIVED_BODY,
        GUARD_TITLE, GUARD_BODY, NOT_YET, GUARD_YES,
        STATUS_WAITING_LINE, PARTNER_IS_HERE, END_DATE, STATUS_BOTH_LINE,
        CARD_PILL, CARD_TIME, CARD_BODY, OPEN_CHAT,
        SCANNER_HINT, SCAN_ERROR,
        BOTH_TITLE, BOTH_BODY, ICE_BREAKER, ICE_BREAKER_OTHER, LETS_GO,
        FIRST_TITLE, FIRST_BODY, FIRST_BODY_CLOSED,
    )

    // ── filling the placeholders ─────────────────────────────────────────────────────────────

    const val NAME = "{name}"
    const val PLACE = "{place}"
    const val OPENS = "{meet − 10}"
    const val CLOSES = "{meet + 30}"
    const val TIME = "{time}"

    /** [template] with every `{name}` replaced: the live first name, repeated wherever the ticket repeats it. */
    fun named(template: String, name: String): String = template.replace(NAME, name)

    /** `Tap at your meeting point — from 18:50 to 19:30.` -- times from [imHereClock]. */
    fun barLine(opens: String, closes: String): String = BAR_LINE.replace(OPENS, opens).replace(CLOSES, closes)

    /** `From 18:50`. */
    fun barBefore(opens: String): String = BAR_BEFORE.replace(OPENS, opens)

    /** `I’m here opens at 18:50.` */
    fun firstBodyClosed(opens: String): String = FIRST_BODY_CLOSED.replace(OPENS, opens)

    /** D and G name the meeting point. */
    fun placed(template: String, place: String): String = template.replace(PLACE, place)

    /** `is here · 18:52`. */
    fun cardTime(time: String): String = CARD_TIME.replace(TIME, time)
}
