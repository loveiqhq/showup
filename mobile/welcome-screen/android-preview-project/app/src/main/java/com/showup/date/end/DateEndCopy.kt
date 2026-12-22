/*
 * DateEndCopy.kt
 * ShowUp · Date 06's strings, exactly the ticket's (SHOWUP-213, the 9 Dec 2026 rebuild + the 14 Dec rule)
 *
 * `%s` is the match's first name, or a clock time where the ticket says `{meet}` / `{meet + 10}`. The apostrophes are the
 * ticket's own, straight in some strings and typographic in others; they are not normalised.
 * `audit/verify-end.py` compares these with the ticket. The bold runs the reference draws (`<b>`, `<strong>`) are split
 * into pieces here so a screen can style them without re-typing a word.
 *
 * K (`Tap I'm here first`) is Date 03's `ImHereFirstSheet` and its strings live in `ImHereCopy`; they are not repeated here.
 * No pronouns: every `{name}` is the live first name.
 */
package com.showup.date.end

object DateEndCopy {
    // A: the date status bar before the meet time (the bar is Date 03's, `DateStatusBar`; its own three strings are in
    // `ImHereCopy`). Locked: disabled, a clock icon, the agreed meet time.
    const val END_FROM = "From %s"

    /** From the meet time the bar's button reads this (it is `ImHereCopy.END_DATE`) and, until flow 10, C / D's CTA. */
    const val END_DATE = "End date"

    // B: Did you meet {name}?
    const val B_TITLE = "Did you meet %s?"
    const val B_YES = "Yes, we met"
    const val B_YES_SUB = "End the date, then a short review."
    const val B_NO = "No, we didn't meet"
    const val B_NO_SUB = "%s isn't here, or you couldn't find each other."
    const val CANCEL = "Cancel"

    // C / D: Thanks for showing up
    const val C_TITLE = "Thanks for showing up"
    const val C_BODY_1 = "You are wonderful for showing up to %s."
    const val C_BODY_2 = "We hope you had a great time together."
    const val C_STEP_1 = "Please review your date now."
    const val C_STEP_2 = "Search for new dates resumes after the review."
    const val C_CTA = "End date and review"

    // What happens next
    const val WHAT_NEXT = "What happens next"

    // E / F: Not here yet?
    const val BACK = "Back"
    const val GUIDE_TITLE = "Not here yet?"
    const val GUIDE_A = "Give it "
    const val GUIDE_BOLD_1 = "10 minutes"
    const val GUIDE_B = " and "
    const val GUIDE_BOLD_2 = "message %s"
    const val GUIDE_C = " — a quick “on my way?” clears up most late arrivals."
    const val MESSAGE = "Message %s"
    const val END_LOCKED = "You can end the date from %s"
    const val END_OPEN = "It’s been 10+ minutes — end date"

    // G: Thanks for waiting
    const val G_TITLE = "Thanks for waiting"
    const val G_BODY_A = "You gave %s time. "
    const val G_BODY_BOLD = "This date counts as confirmed for you."
    const val G_STEP_1 = "Your I’m here stays — nothing changes that."
    const val G_STEP_2 = "Search is open again — no review needed."
    const val G_CTA = "End date"

    // I / J: Report a problem
    const val REPORT_CARD_TITLE = "Report a problem"
    const val REPORT_CARD_LINE = "If you feel unsafe or uncomfortable, let us know."
    const val H_TITLE = "Report a problem"
    const val H_LINE = "Everything here is confidential. We've got you."
    const val NO_SHOW_TITLE = "My date isn't showing up"
    const val NO_SHOW_SUB = "%s isn't here yet — here's what to do and how the wait works."
    const val UNCOMFORTABLE_TITLE = "I don't feel comfortable"
    const val UNCOMFORTABLE_SUB = "If you don't feel comfortable in the situation - head out now. That's ok!"

    // L: I don't feel comfortable
    const val L_TITLE = "We're sorry to hear that."
    const val L_BODY_A = "You don't have to explain a thing — "
    const val L_BODY_BOLD = "you're free to head out now."
    const val L_STEP_1 = "Head out whenever you're ready — no need to say goodbye."
    const val L_STEP_2 = "Review your date next. What you tell us stays confidential."
    const val HEAD_OUT = "Head out now"
    const val STAY = "Stay for now"

    // H: the end failed
    const val END_FAILED = "Couldn't end the date. Check your connection and try again."
}
