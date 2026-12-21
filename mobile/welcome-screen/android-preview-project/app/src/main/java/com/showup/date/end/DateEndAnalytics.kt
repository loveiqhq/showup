/*
 * DateEndAnalytics.kt
 * ShowUp · Date 06's client events (SHOWUP-213; family N, registry 1.4.50)
 *
 * NOT FROM HERE: `date_ended` and `problem_stay_flagged` (the server's), `screen_viewed` for B to J (they are
 * sheets on `date_screen`), the retired wrapup_prompted / wrapup_confirmed / grace_period_* /
 * no_penalty_exit_granted, and anything carrying a coordinate, a distance, a place or free text.
 */
package com.showup.date.end

import com.showup.date.EndEntry
import com.showup.profile.Stamp

object DateEndAnalytics {
    const val WRAPUP_OPENED = "wrapup_opened"
    const val WRAPUP_OUTCOME_SELECTED = "wrapup_outcome_selected"
    const val PROBLEM_REPORT_OPENED = "problem_report_opened"
    const val PROBLEM_CATEGORY_SELECTED = "problem_category_selected"

    /**
     * End date opens (B, or D when met for a fact). The entry is always `end_date_bar` (section 45): `checkin_bar_link` is
     * retired with the check-in bar, so there is no parameter to pass it in.
     */
    fun wrapupOpened(dateId: String, checkedIn: Boolean, metConfirmed: Boolean, minutesVsStart: Int) =
        WRAPUP_OPENED to buildMap<String, Any> {
            put("date_id", dateId)
            put("entry", EndEntry.EndDateBar.wire)
            put("checked_in", checkedIn)
            put("met_confirmed", metConfirmed)
            put("minutes_vs_start", minutesVsStart)
            putAll(Stamp.of(0))
        }

    /** B's Yes or No tapped (registry section 43 `outcome`: met or partner_no_show). Never fired when met for a fact: B is not shown then. */
    fun wrapupOutcomeSelected(dateId: String, option: EndOption, checkedIn: Boolean) =
        WRAPUP_OUTCOME_SELECTED to buildMap<String, Any> {
            put("date_id", dateId)
            put("outcome", if (option == EndOption.Met) "met" else "partner_no_show")
            put("checked_in", checkedIn)
            putAll(Stamp.of(0))
        }

    /** Report opens (I, or J when met for a fact). */
    fun problemReportOpened(dateId: String, checkedIn: Boolean, metConfirmed: Boolean, minutesVsStart: Int) =
        PROBLEM_REPORT_OPENED to buildMap<String, Any> {
            put("date_id", dateId)
            put("checked_in", checkedIn)
            put("met_confirmed", metConfirmed)
            put("minutes_vs_start", minutesVsStart)
            putAll(Stamp.of(0))
        }

    /** A Report option tapped, before K (Tap I'm here first) (section 44 `category`: partner_no_show or uncomfortable). */
    fun problemCategorySelected(dateId: String, option: EndOption, checkedIn: Boolean) =
        PROBLEM_CATEGORY_SELECTED to buildMap<String, Any> {
            put("date_id", dateId)
            put("category", if (option == EndOption.Uncomfortable) "uncomfortable" else "partner_no_show")
            put("checked_in", checkedIn)
            putAll(Stamp.of(0))
        }
}
