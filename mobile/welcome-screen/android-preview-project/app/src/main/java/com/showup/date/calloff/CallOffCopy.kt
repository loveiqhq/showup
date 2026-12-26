/*
 * CallOffCopy.kt
 * ShowUp · every string of Date 11, Call it off together (SHOWUP-215), verbatim from the ticket's "Copy — final strings"
 *
 * `%s` is `{name}` (the live value) or `{meet}` (the latest agreed meet time). Frame E's strings are `DateCopy`'s (SHOWUP-212).
 * No pronoun anywhere: `{name}` is repeated.
 */
package com.showup.date.calloff

object CallOffCopy {
    // A · Offer
    const val OFFER_HEAD = "Not meeting today?"
    const val OFFER_BODY = "Call it off together — if %1\$s agrees, it won't count for either of you, and this chat closes. No answer by %2\$s counts as your cancel."
    const val OFFER_BUTTON = "Call it off together"

    // B · Waiting
    const val WAITING_HEAD = "You asked to call it off together"
    const val WAITING_BODY = "Waiting for %1\$s. Once %1\$s agrees, this chat closes. No answer by %2\$s counts as your cancel."

    // D · Request in the chat
    const val REQUEST_HEAD = "%s asks to call it off together"
    const val REQUEST_BODY = "If you agree, it won't count for either of you, and this chat closes. No answer by %2\$s counts as %1\$s's cancel."
    const val KEEP_THE_DATE = "Keep the date"
    const val AGREE = "Agree"

    // F · Declined
    const val DECLINED_HEAD = "%s wants to keep the date"
    const val DECLINED_BODY = "The date stays at %s. If you still can't make it, you can cancel your date."
    const val CANCEL_MY_DATE = "Cancel my date"

    // G · Confirm
    const val G_TITLE_LEAD = "Cancel "
    const val G_TITLE_ITALIC = "your date?"
    const val G_BODY = "%1\$s wants to keep the date. If you cancel now, %1\$s sees your “I can't make it today” message."
    const val G_COUNTS = "Counts as one of your last 5 dates, not confirmed."
    const val G_KEEP = "Keep my date"
    const val G_CONFIRM = "Cancel my date"
    const val G_WARNING = "This can't be undone — your date is off and you and %s won't see each other in Search again."
    const val G_LABEL = "Cancel your date"

    // H · Failed
    const val H_FAILED = "Couldn't cancel the date. Check your connection and try again."

    // I · Kept
    const val KEPT = "You kept the date — %s stays."

    // J / K · Called off together
    const val CALLED_OFF_LEAD = "You called it off "
    const val CALLED_OFF_ITALIC = "together"
    const val ROW_DOESNT_COUNT_EITHER = "This date doesn't count for either of you."
    const val CALLED_OFF_BODY = "Your chat with %s is closed."
    const val MATCH_QUESTION = "Are you open to matching with %s again in the future?"
    const val YES = "Yes"
    const val NO = "No"
    const val MATCH_FOOTNOTE = "%s won't see your answer. You'll only match again if you both say yes."
    const val FIND_NEXT = "Find your next date"

    // L · No answer
    const val EXPIRED_LEAD = "No answer from "
    const val EXPIRED_BODY = "%1\$s didn't answer by %2\$s, so the date counts as your cancel."
}
