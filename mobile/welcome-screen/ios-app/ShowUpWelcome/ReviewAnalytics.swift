// ReviewAnalytics.swift
// ShowUp · Review 01's client events (SHOWUP-203; registry 1.4.41 / taxonomy 1.4.36). Android's `ReviewAnalytics.kt`.
//
// TWO EVENTS, BOTH ON EVERY MOUNT, a reopen before sending included. Nothing for an answer tap, a charm, Why we ask, What
// happens next or the failure. NOT FROM HERE: `rating_submitted` (the server's), and `rating_skipped`, `rating_dismissed`,
// `rating_prompted` and `review_field_locked_shown`, which are retired or other tickets'.
//
// NEVER IN A PAYLOAD: the place, the time typed, the match's id. `date_id` is the date's, not the match's.

import Foundation

enum ReviewAnalytics {
    static let screenViewedName = "screen_viewed"
    static let variantShownName = "review_variant_shown"

    /// Registry section 47 `review_variant`: the only value this ticket shows.
    static let variantNormal = "normal"

    /// `referrer_screen_id` is ABSENT on a cold start (the ticket), not an empty string.
    static func screenViewed(referrer: ProfileScreen?) -> ChatAnalytics.Event {
        var properties: [String: any Sendable] = [
            "screen_id": ProfileScreen.reviewRateDate.screenId,
            "screen_name": ProfileScreen.reviewRateDate.screenName,
        ]
        if let referrer { properties["referrer_screen_id"] = referrer.screenId }
        return (screenViewedName, properties.merging(Stamp.of(0)) { a, _ in a })
    }

    /// `endReason` is the §43 value the date ended with.
    static func variantShown(dateId: String, endReason: String) -> ChatAnalytics.Event {
        (variantShownName, [
            "date_id": dateId,
            "variant": variantNormal,
            "end_reason": endReason,
        ].merging(Stamp.of(0)) { a, _ in a })
    }
}
