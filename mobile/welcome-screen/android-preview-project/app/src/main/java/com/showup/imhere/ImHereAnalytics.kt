/*
 * ImHereAnalytics.kt
 * ShowUp · I'm here's client events (SHOWUP-211; family M, taxonomy events.json 1.4.38, registry 1.4.44)
 *
 * Family M has five live events for this story. Four are the client's and built here:
 *   arrival_confirm_submitted (RESPECIFIED: the tap, the GPS check starts) · arrival_check_failed (NEW, §53)
 *   arrival_code_shown (NEW, §54) · partner_confirm_shown (NEW)
 * The fifth, `arrival_confirmed`, is the SERVER's (one per person stored; a scan fires it for both) and is never sent
 * from the app. `arrival_confirm_shown` and `arrival_undone` are RETIRED: there is no guard and no undo, so neither
 * has a constant here and nothing can send them. `wrapup` is not an entry ([ImHereEntry] has no such value).
 *
 * NEVER IN A PAYLOAD: a coordinate, an accuracy, a distance, the code, or the other person's id. Every builder takes
 * only the date id, a registry value and the minute, so none of them can carry one. `screen_viewed` fires for no
 * sheet and not for the scanner: they are overlays on the Date screen.
 */
package com.showup.imhere

import com.showup.profile.Stamp

object ImHereAnalytics {
    const val ARRIVAL_CONFIRM_SUBMITTED = "arrival_confirm_submitted"
    const val ARRIVAL_CHECK_FAILED = "arrival_check_failed"
    const val ARRIVAL_CODE_SHOWN = "arrival_code_shown"
    const val PARTNER_CONFIRM_SHOWN = "partner_confirm_shown"

    /** Every event this file can build, for the tests and the checker. */
    val EVENTS = listOf(ARRIVAL_CONFIRM_SUBMITTED, ARRIVAL_CHECK_FAILED, ARRIVAL_CODE_SHOWN, PARTNER_CONFIRM_SHOWN)

    /** The I'm here tap from [entry] (and `Try again` on E, F or G, which repeats the check): the GPS check starts. */
    fun confirmSubmitted(dateId: String, entry: ImHereEntry, minutesVsStart: Int) =
        ARRIVAL_CONFIRM_SUBMITTED to payload(dateId, minutesVsStart) { put("entry", entry.wire) }

    /** An attempt stored nothing: no fix (E), too far (G), the server not reached (F), or a wrong or unreadable code (P). */
    fun checkFailed(dateId: String, reason: ImHereFailReason, minutesVsStart: Int) =
        ARRIVAL_CHECK_FAILED to payload(dateId, minutesVsStart) { put("reason", reason.wire) }

    /** The viewer's code is shown: H ([ImHereCodeReason.First]), I (Fallback) or L (PartnerHere). */
    fun codeShown(dateId: String, reason: ImHereCodeReason, minutesVsStart: Int) =
        ARRIVAL_CODE_SHOWN to payload(dateId, minutesVsStart) { put("reason", reason.wire) }

    /** J is shown. Not yet fires nothing: shown without a following `arrival_confirmed` (partner) is the Not yet count. */
    fun partnerConfirmShown(dateId: String, minutesVsStart: Int) =
        PARTNER_CONFIRM_SHOWN to payload(dateId, minutesVsStart) {}

    /** The registry's key order: `date_id`, the event's own key, `minutes_vs_start`, then the stamp (class 0). */
    private inline fun payload(dateId: String, minutesVsStart: Int, own: MutableMap<String, Any>.() -> Unit) =
        buildMap<String, Any> {
            put("date_id", dateId)
            own()
            put("minutes_vs_start", minutesVsStart)
            putAll(Stamp.of(0))
        }
}
