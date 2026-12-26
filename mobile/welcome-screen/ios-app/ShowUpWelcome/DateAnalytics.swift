// DateAnalytics.swift
// ShowUp · the Date screen's events (SHOWUP-193; family K, registry 1.4.32 / taxonomy 1.4.25)
//
// Builders only: each returns the name and the payload, and the model reports them. Names and values
// are the registry's, never typed at a call site. Android's `DateAnalytics.kt`.
//
// NOT FROM HERE: `coordinate_viewed` (Date 02), `arrival_*` (Date 03),
// `date_status_*` (Date 06), `date_cancelled` (Date 07). Their entry points are on this screen; their
// events belong to their tickets. `coordinate_unlocked` is the server's.

import Foundation

/// `enums.json` §38 `date_quick_action`, minus `ride`: Order Ride is hidden until a ride-app API exists,
/// so `ride` is reserved and never emitted.
enum QuickAction: String, CaseIterable, Sendable {
    case directions = "directions"
    case share = "share"
    case calendar = "calendar"
    case copyAddress = "copy_address"

    var wire: String { rawValue }
}

enum DateAnalytics {
    static let dateScreenViewedName = "date_screen_viewed"
    static let quickActionTappedName = "date_quick_action_tapped"
    static let iceBreakerNextTappedName = "ice_breaker_next_tapped"

    /// Once per visit, beside `screen_viewed` -- never on the in-place unlock. `state` is the Coordinate
    /// card's (`locked` / `available`); C is `available` with `has_unread`. `arrival` is Date 03's N as the screen shows
    /// it (`arrivalCard`); `checked_in` is the viewer's own I'm here (SHOWUP-211: a stored I'm here is what this
    /// property means now).
    static func dateScreenViewed(_ date: ActiveDate, state: DateState, now: Date,
                                 arrival: Date?) -> (String, [String: any Sendable]) {
        (dateScreenViewedName, [
            "date_id": date.id,
            "state": state == .locked ? "locked" : "available",
            // True while the change request card shows too (Date 05: the ticket's tracking rule), and while a call-off request is
            // present: the reference counts it as `coordUnread`, though the call-off card outranks the request card.
            "has_unread": state == .unread || requestShown(date, arrival: arrival) || date.callOffForYou != nil,
            "checked_in": date.youHere,
            "minutes_before_start": minutesBeforeStart(meetAt: date.meetAt, now: now),
        ].merging(Stamp.of(0)) { a, _ in a })
    }

    /// On the tap, before the OS hand-off. Whether the OS sheet is completed is not ours.
    static func quickActionTapped(_ date: ActiveDate, action: QuickAction, now: Date) -> (String, [String: any Sendable]) {
        (quickActionTappedName, [
            "date_id": date.id,
            "action": action.wire,
            "minutes_before_start": minutesBeforeStart(meetAt: date.meetAt, now: now),
        ].merging(Stamp.of(0)) { a, _ in a })
    }

    /// Match Mate's Next card (SHOWUP-201): on the tap, once. `iceBreakerId` is the question being LEFT, `secondsShown`
    /// the whole foreground seconds it was in front. Never the question's text and never the match's id: what is asked
    /// is the content's, who it is asked of is not.
    static func iceBreakerNextTapped(dateId: String, iceBreakerId: String, secondsShown: Int) -> (String, [String: any Sendable]) {
        (iceBreakerNextTappedName, [
            "date_id": dateId,
            "ice_breaker_id": iceBreakerId,
            "seconds_shown": secondsShown,
        ].merging(Stamp.of(0)) { a, _ in a })
    }
}
