/*
 * DateCopy.kt
 * ShowUp · every string the Date screen draws (SHOWUP-193)
 *
 * From the ticket's "Copy — final strings", verbatim; `audit/verify-date.py` quotes the ticket at
 * run time against this file and its Swift twin. `%s` is filled by [DateRules] / the screen.
 *
 * No footer bar strings: the bars are Date 03's and Date 06's, which write them (9 Nov 2026).
 */
package com.showup.date

object DateCopy {
    const val HERO = "It's a date."

    // ── time + place ────────────────────────────────────────────────────────
    const val MEETING_LEAD = "You and %s are meeting "
    const val MEETING_TIME = "Meeting time:"
    const val MEETING_POINT = "Your meeting point:"

    /** The clipboard entry's label (Android 13 names it in its confirmation), the heading without its colon. */
    const val MEETING_POINT_CLIP = "Your meeting point"
    const val COPY = "Copy"
    const val COPIED = "Copied"

    // ── Coordinate ──────────────────────────────────────────────────────────
    const val COORD_TITLE = "Coordinate with %s"
    const val COORD_LOCKED_SUB = "Sort last-minute details before you meet"
    const val COORD_LOCKED_LINE = "Messaging available from %s"
    const val COORD_LOCKED_LINE_TOMORROW = "Messaging available tomorrow from %s"

    /** The locked card's change line, over the one Change meet time pill (8 Dec 2026: the place no longer changes). */
    const val COORD_CHANGE_LINE = "Request to change the meet time."
    const val COORD_OPEN_SUB = "Running late / Can't find your date at the meeting point? Tell %s here!"
    const val OPEN_CHAT = "Open chat"
    const val UNREAD_ONE = "New message"
    const val UNREAD_MANY = "%d new"
    const val NEEDS_RESPONSE = "needs a response · %s"
    const val NOW = "now"
    const val READ_AND_REPLY = "Read & reply"

    // ── the rest of the column ──────────────────────────────────────────────
    const val REPORT_TITLE = "Report a problem"
    const val REPORT_BODY = "If you feel unsafe or uncomfortable, let us know."
    const val MUTUAL_INTENT = "Mutual intent"
    const val THEIR_SHOW_UP = "%s's Show-up"
    const val YOU_BOTH_WANT = "You both want"
    const val DIRECTIONS = "Directions"
    const val SHARE_DATE = "Share Date"
    const val CALENDAR = "Calendar"
    const val NAME_AGE = "%s, %d"
    const val SEE_PROFILE = "See %s's full profile"
    const val IN_COMMON = "What you have in common"
    const val CANCEL_DATE = "Cancel my date"

    /** The link's quiet lines (R8), in its place once it is gone for good. */
    const val QUIET_CANT_MAKE_IT = "You told %s you can't make it today. To end the date, call it off together in the chat."
    const val QUIET_SUGGESTED_OPEN = "You suggested another time. If you can't make it after all, call it off together in the chat."
    const val QUIET_SUGGESTED_LOCKED = "You suggested another time. If you can't make it after all, call it off together in the chat once it opens at %s."
    const val TAB_HINT = "Available again once your date is finished."

    // ── How the date works ──────────────────────────────────────────────────
    const val WORKS_TITLE = "How the date works"
    const val WORKS_MEET = "Meet at %s at %s"
    const val WORKS_MEET_NO_PLACE = "Meet at %s"
    const val WORKS_MEET_SUB = "Halfway between you."
    const val WORKS_IM_HERE = "Tap I'm here at the meeting point"
    const val WORKS_IM_HERE_SUB = "From %s to %s."
    const val WORKS_THIRTY = "30 minutes, no pressure"
    const val WORKS_THIRTY_SUB = "Stay if you're vibing, leave with a smile."
    const val WORKS_END = "End the date in the app when you’re done"
    const val WORKS_END_SUB = "Tap End date when your date is over."

    // ── the call-off slot (R12; Date 11 gives the buttons their meaning) ───────
    const val CALLOFF_TAG = "Call it off?"
    const val CALLOFF_BODY = "%1\$s can't make it today and asks to call the date off together. If you agree, it won't count for either of you, and your chat with %1\$s closes."
    const val CALLOFF_DEADLINE_LEAD = "No answer by "
    const val CALLOFF_DEADLINE_TAIL = " counts as %s's cancel."
    const val KEEP_THE_DATE = "Keep the date"
    const val AGREE_CALLOFF = "Agree"

    // ── the OS hand-offs ────────────────────────────────────────────────────
    const val SHARE_TEXT = "I'm meeting %s %s at %s at %s."
    const val SHARE_TEXT_NO_PLACE = "I'm meeting %s %s at %s."
    const val CALENDAR_TITLE = "Date with %s"

    // ── 9 Nov 2026 ──────────────────────────────────────────────────────────
    /** The first read failed, with nothing to show; beside Search's `Try again`. */
    const val LOAD_FAILED = "Couldn't load your date. Check your connection and try again."

    /** The read-only profile's back pill. */
    const val PROFILE_BACK = "Your date"
}
