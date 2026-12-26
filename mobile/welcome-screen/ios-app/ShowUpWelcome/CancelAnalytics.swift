// CancelAnalytics.swift
// ShowUp · Date 07's client events (SHOWUP-214; family K, registry 1.4.50). Android's `CancelAnalytics.kt`.
//
// NOT FROM HERE: `date_cancelled` (the server's, on success only), the retired cancel_link_tapped /
// partner_cancellation_received / rematch_started, `date_ended`, `date_ended_in_chat` (retired, never fired), the server's `calloff_*` and `match_again_answered` and any flow 10
// event -- and nothing carrying the message, a place, a coordinate, free text or the match's id. The removed
// `penalty_points` and `change_requested` are gone from both payloads.

import Foundation

/// Registry section 46 `exit`: how the sheet closed without a cancel. The raw value is the wire value. `change_sent` is
/// a time sent from the sheet: the send closes it, so it is an exit.
enum CancelExit: String, CaseIterable, Sendable { case keep, dismissed, message, changeSent = "change_sent" }

enum CancelAnalytics {
    static let guardShownName = "cancel_guard_shown"
    static let abandonedName = "cancel_abandoned_at_guard"

    /// The sheet opens, every time. There is no separate link-tap event. `changeAllowed`: the time tile is on the sheet.
    static func guardShown(dateId: String, chatOpen: Bool, changeAllowed: Bool, minutesBeforeStart: Int) -> ChatAnalytics.Event {
        (guardShownName, [
            "date_id": dateId,
            "chat_open": chatOpen,
            "change_allowed": changeAllowed,
            "minutes_before_start": minutesBeforeStart,
        ].merging(Stamp.of(0)) { a, _ in a })
    }

    /// The sheet closes without a cancel, once.
    static func abandoned(dateId: String, exit: CancelExit) -> ChatAnalytics.Event {
        (abandonedName, [
            "date_id": dateId,
            "exit": exit.rawValue,
        ].merging(Stamp.of(0)) { a, _ in a })
    }
}
