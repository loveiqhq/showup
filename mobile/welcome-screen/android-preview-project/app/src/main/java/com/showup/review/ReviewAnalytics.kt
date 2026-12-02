/*
 * ReviewAnalytics.kt
 * ShowUp · Review 01's client events (SHOWUP-203; registry 1.4.41 / taxonomy 1.4.36)
 *
 * TWO EVENTS, BOTH ON EVERY MOUNT, a reopen before sending included. Nothing for an answer tap, a charm, Why we ask, What
 * happens next or the failure. NOT FROM HERE: `rating_submitted` (the server's), and `rating_skipped`, `rating_dismissed`,
 * `rating_prompted` and `review_field_locked_shown`, which are retired or other tickets'.
 *
 * NEVER IN A PAYLOAD: the place, the time typed, the match's id. `date_id` is the date's, not the match's.
 */
package com.showup.review

import com.showup.profile.ProfileScreen
import com.showup.profile.Stamp

object ReviewAnalytics {
    const val SCREEN_VIEWED = "screen_viewed"
    const val REVIEW_VARIANT_SHOWN = "review_variant_shown"

    /** Registry section 47 `review_variant`: the only value this ticket shows. */
    const val VARIANT_NORMAL = "normal"

    /** `referrer_screen_id` is ABSENT on a cold start (the ticket), not an empty string. */
    fun screenViewed(referrer: ProfileScreen?) = SCREEN_VIEWED to buildMap<String, Any> {
        put("screen_id", ProfileScreen.ReviewRateDate.screenId)
        put("screen_name", ProfileScreen.ReviewRateDate.screenName)
        if (referrer != null) put("referrer_screen_id", referrer.screenId)
        putAll(Stamp.of(0))
    }

    /** [endReason] is the §43 value the date ended with. */
    fun variantShown(dateId: String, endReason: String) = REVIEW_VARIANT_SHOWN to buildMap<String, Any> {
        put("date_id", dateId)
        put("variant", VARIANT_NORMAL)
        put("end_reason", endReason)
        putAll(Stamp.of(0))
    }
}
