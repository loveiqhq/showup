/*
 * ChangeCopy.kt
 * ShowUp · every string Date 05 draws, the ticket's "Copy -- final strings" (SHOWUP-196, updated by SHOWUP-221)
 *
 * One home, so `audit/verify-change.py` quotes the ticket against one file per platform. `%s` are the
 * ticket's `{name}`, `{time}`, `{place}`, `{deadline}`, `{latest}`, `{slot}` and `{opensAt}`.
 */
package com.showup.change

object ChangeCopy {
    // A · time picker
    const val TIME_TITLE = "Suggest a new time"
    const val TIME_CURRENT = "Your current meet time: "
    const val TIME_CHOOSE = "Choose a time within %s's availability. Latest possible meet time: %s."
    const val PICK_TIME = "Pick a time"

    const val AGREE_BY = "%s has to agree by %s, so you both still arrive on time. If not, %s stays."
    const val SUGGEST = "Suggest %s"
    const val CANCEL = "Cancel"

    /** The binding note, one bold sentence. */
    const val BINDING = "%s stays unless %s agrees by %s."

    // The suggestion got no server OK
    const val SEND_FAILED = "Couldn't send your suggestion. Check your connection and try again."

    // C · F · H · L · the suggestion card in the thread, and the system lines the server's facts turn into
    const val CARD_YOU = "You suggested"
    const val CARD_THEY = "%s suggested"
    const val CARD_TIME = "Meet time"
    const val CARD_PLACE = "Meeting point"
    const val WAITING_FOR = "Waiting for %s"
    const val AGREED = "Agreed"
    const val AGREED_AT = "Agreed · %s"
    const val REPLACED = "Replaced by a new suggestion"
    const val EXPIRED = "Expired · not agreed by %s"
    const val ANSWER_BY = "Answer by %s"
    const val UNTIL_YOU_AGREE = "Until you agree, "
    const val UNTIL_BINDING = "%s stays."
    const val SUGGEST_ANOTHER = "Suggest another"
    const val I_AGREE = "I agree"
    const val KEEP = "Keep the original"
    const val KEPT_YOU = "You kept the original"
    const val KEPT_THEY = "%s kept the original"
    const val RETIRED = "No longer possible"
    const val AGREE_FAILED = "Couldn't agree. Check your connection and try again."
    const val SYSTEM_TIME = "Meet time is now %s"
    const val SYSTEM_EXPIRED = "No answer by %s — %s stays."
    const val SYSTEM_KEPT_YOU = "You kept %s."
    const val SYSTEM_KEPT_THEY = "%s kept %s."
    const val SYSTEM_OPENED = "Messaging opened at %s — answer %s's suggestion here or on the main screen."
    const val SYSTEM_RETIRED = "Place changes are no longer possible, so %s stays."

    // D · G · E · J · the Date screen's purple card and the hoisted request card
    const val WAITING_TO_AGREE = "Waiting for %s to agree"
    const val YOU_SUGGESTED = "You suggested"
    const val CHANGED = "Changed"
    const val CHANGED_WAS = " · was "
    const val REQUEST_TAG = "Change request"
    const val NEEDS_ANSWER = "needs your answer · %s"
    const val MESSAGING_OPENS = "Messaging opens at %s"
}
