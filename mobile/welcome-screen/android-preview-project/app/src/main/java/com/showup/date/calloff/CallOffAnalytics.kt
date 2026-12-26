/*
 * CallOffAnalytics.kt
 * ShowUp · Date 11's client event (SHOWUP-215; registry 1.4.48 on)
 *
 * ONLY `calloff_cancel_confirm_shown`. The server owns calloff_requested, calloff_answered, date_called_off,
 * match_again_answered and date_cancelled (entries calloff_card and calloff_expired). Never fired from here: date_ended_in_chat
 * (retired) or cancel_guard_shown (that is Date 07's own sheet). No payload carries the message, a place or the match's user id.
 */
package com.showup.date.calloff

import com.showup.profile.Stamp

object CallOffAnalytics {
    const val CALLOFF_CANCEL_CONFIRM_SHOWN = "calloff_cancel_confirm_shown"

    /** G opens, every time. [minutesBeforeStart] is from the latest agreed meet time; negative after it. */
    fun cancelConfirmShown(dateId: String, minutesBeforeStart: Int) =
        CALLOFF_CANCEL_CONFIRM_SHOWN to buildMap<String, Any> {
            put("date_id", dateId)
            put("minutes_before_start", minutesBeforeStart)
            putAll(Stamp.of(0))
        }
}
