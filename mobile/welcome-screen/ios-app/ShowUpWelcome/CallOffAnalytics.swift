// CallOffAnalytics.swift
// ShowUp · Date 11's one client event (SHOWUP-215; registry 1.4.48 on). Android's `CallOffAnalytics.kt`.
//
// ONLY `calloff_cancel_confirm_shown`. The server owns calloff_requested, calloff_answered, date_called_off, match_again_answered
// and date_cancelled (entries calloff_card and calloff_expired). Never fired from here: date_ended_in_chat (retired) or
// cancel_guard_shown (that is Date 07's own sheet). No payload carries the message, a place or the match's user id.

import Foundation

enum CallOffAnalytics {
    static let confirmShownName = "calloff_cancel_confirm_shown"

    /// G opens, every time. `minutesBeforeStart` is from the latest agreed meet time; negative after it.
    static func cancelConfirmShown(dateId: String, minutesBeforeStart: Int) -> ChatAnalytics.Event {
        (confirmShownName, [
            "date_id": dateId,
            "minutes_before_start": minutesBeforeStart,
        ].merging(Stamp.of(0)) { a, _ in a })
    }
}
