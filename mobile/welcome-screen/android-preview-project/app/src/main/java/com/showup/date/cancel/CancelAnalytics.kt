/*
 * CancelAnalytics.kt
 * ShowUp · Date 07's client events (SHOWUP-214; family K, registry 1.4.50)
 *
 * NOT FROM HERE: `date_cancelled` (the server's, on success only), `date_ended`, any `calloff_*` or flow 10 event, the
 * retired cancel_link_tapped / partner_cancellation_received / rematch_started -- and never a payload carrying the
 * message, a place, a coordinate, free text or the match's user id. `penalty_points` and `change_requested` are gone.
 */
package com.showup.date.cancel

import com.showup.profile.Stamp

/** Registry section 46 `exit`: how the sheet closed without a cancel. `change_sent`: a time sent from it closed it. */
enum class CancelExit(val wire: String) { Keep("keep"), Dismissed("dismissed"), Message("message"), ChangeSent("change_sent") }

object CancelAnalytics {
    const val CANCEL_GUARD_SHOWN = "cancel_guard_shown"
    const val CANCEL_ABANDONED_AT_GUARD = "cancel_abandoned_at_guard"

    /** The sheet opens, every time. There is no separate link-tap event. [changeAllowed]: the tile was offered. */
    fun guardShown(dateId: String, chatOpen: Boolean, changeAllowed: Boolean, minutesBeforeStart: Int) =
        CANCEL_GUARD_SHOWN to buildMap<String, Any> {
            put("date_id", dateId)
            put("chat_open", chatOpen)
            put("change_allowed", changeAllowed)
            put("minutes_before_start", minutesBeforeStart)
            putAll(Stamp.of(0))
        }

    /** The sheet closes without a cancel. */
    fun abandoned(dateId: String, exit: CancelExit) =
        CANCEL_ABANDONED_AT_GUARD to buildMap<String, Any> {
            put("date_id", dateId)
            put("exit", exit.wire)
            putAll(Stamp.of(0))
        }
}
