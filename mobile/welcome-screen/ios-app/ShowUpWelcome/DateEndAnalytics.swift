// DateEndAnalytics.swift
// ShowUp · Date 06's client events (SHOWUP-213; family N, registry 1.4.50). Android's `DateEndAnalytics.kt`.
//
// NOT FROM HERE: `date_ended` and `problem_stay_flagged` (the server's), `screen_viewed` for B to L (they are sheets
// on `date_screen`), the retired wrapup_prompted / wrapup_confirmed / grace_period_* / no_penalty_exit_granted, and
// anything carrying a coordinate, a distance, a place or free text.

import Foundation

enum DateEndAnalytics {
    static let wrapupOpenedName = "wrapup_opened"
    static let wrapupOutcomeSelectedName = "wrapup_outcome_selected"
    static let problemReportOpenedName = "problem_report_opened"
    static let problemCategorySelectedName = "problem_category_selected"

    /// End date opens (B, or D when met for a fact). The entry is always `end_date_bar` (section 45): `checkin_bar_link`
    /// is retired with the check-in bar, so there is no parameter to pass it in.
    static func wrapupOpened(dateId: String, checkedIn: Bool, metConfirmed: Bool, minutesVsStart: Int) -> ChatAnalytics.Event {
        (wrapupOpenedName, [
            "date_id": dateId,
            "entry": EndEntry.endDateBar.rawValue,
            "checked_in": checkedIn,
            "met_confirmed": metConfirmed,
            "minutes_vs_start": minutesVsStart,
        ].merging(Stamp.of(0)) { a, _ in a })
    }

    /// B's Yes or No tapped (registry section 43 `outcome`: met or partner_no_show). Never fired when met for a fact:
    /// B is not shown then.
    static func wrapupOutcomeSelected(dateId: String, option: EndOption, checkedIn: Bool) -> ChatAnalytics.Event {
        (wrapupOutcomeSelectedName, [
            "date_id": dateId,
            "outcome": option == .met ? "met" : "partner_no_show",
            "checked_in": checkedIn,
        ].merging(Stamp.of(0)) { a, _ in a })
    }

    /// Report opens (I, or J when met for a fact).
    static func problemReportOpened(dateId: String, checkedIn: Bool, metConfirmed: Bool, minutesVsStart: Int) -> ChatAnalytics.Event {
        (problemReportOpenedName, [
            "date_id": dateId,
            "checked_in": checkedIn,
            "met_confirmed": metConfirmed,
            "minutes_vs_start": minutesVsStart,
        ].merging(Stamp.of(0)) { a, _ in a })
    }

    /// A Report option tapped, before K (Tap I'm here first) (section 44 `category`: partner_no_show or uncomfortable).
    static func problemCategorySelected(dateId: String, option: EndOption, checkedIn: Bool) -> ChatAnalytics.Event {
        (problemCategorySelectedName, [
            "date_id": dateId,
            "category": option == .uncomfortable ? "uncomfortable" : "partner_no_show",
            "checked_in": checkedIn,
        ].merging(Stamp.of(0)) { a, _ in a })
    }
}
