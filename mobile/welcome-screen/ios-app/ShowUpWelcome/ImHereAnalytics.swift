// ImHereAnalytics.swift
// ShowUp · I'm here's client events (SHOWUP-211; family M, taxonomy events.json 1.4.38, registry 1.4.44). Android's
// `ImHereAnalytics.kt`, event for event.
//
// Family M has five live events for this story. Four are the client's and built here:
//   arrival_confirm_submitted (RESPECIFIED: the tap, the GPS check starts) · arrival_check_failed (NEW, §53)
//   arrival_code_shown (NEW, §54) · partner_confirm_shown (NEW)
// The fifth, `arrival_confirmed`, is the SERVER's (one per person stored; a scan fires it for both) and is never sent
// from the app. `arrival_confirm_shown` and `arrival_undone` are RETIRED: there is no guard and no undo, so neither has
// a constant here and nothing here can send them. `wrapup` is not an entry (`ImHereEntry` has no such case).
//
// NEVER IN A PAYLOAD: a coordinate, an accuracy, a distance, the code, or the other person's id. Every builder takes
// only the date id, a registry value and the minute, so none of them can carry one. `screen_viewed` fires for no sheet
// and not for the scanner: they are overlays on the Date screen.

import Foundation

enum ImHereAnalytics {
    // `...Name`, as `ChatAnalytics` names its constants: `partnerConfirmShown` is the builder's name (Android's), and one
    // name for a constant and a function is a redeclaration waiting to happen.
    static let arrivalConfirmSubmittedName = "arrival_confirm_submitted"
    static let arrivalCheckFailedName = "arrival_check_failed"
    static let arrivalCodeShownName = "arrival_code_shown"
    static let partnerConfirmShownName = "partner_confirm_shown"

    /// Every event this file can build, for the tests.
    static let events = [arrivalConfirmSubmittedName, arrivalCheckFailedName, arrivalCodeShownName, partnerConfirmShownName]

    /// The I'm here tap from `entry` (and `Try again` on E, F or G, which repeats the check): the GPS check starts.
    static func confirmSubmitted(dateId: String, entry: ImHereEntry, minutesVsStart: Int) -> ChatAnalytics.Event {
        (arrivalConfirmSubmittedName, payload(dateId, minutesVsStart, ["entry": entry.wire]))
    }

    /// An attempt stored nothing: no fix (E), too far (G), the server not reached (F), or a wrong or unreadable code (P).
    static func checkFailed(dateId: String, reason: ImHereFailReason, minutesVsStart: Int) -> ChatAnalytics.Event {
        (arrivalCheckFailedName, payload(dateId, minutesVsStart, ["reason": reason.wire]))
    }

    /// The viewer's code is shown: H (`first`), I (`fallback`) or L (`partnerHere`).
    static func codeShown(dateId: String, reason: ImHereCodeReason, minutesVsStart: Int) -> ChatAnalytics.Event {
        (arrivalCodeShownName, payload(dateId, minutesVsStart, ["reason": reason.wire]))
    }

    /// J is shown. Not yet fires nothing: shown without a following `arrival_confirmed` (partner) is the Not yet count.
    static func partnerConfirmShown(dateId: String, minutesVsStart: Int) -> ChatAnalytics.Event {
        (partnerConfirmShownName, payload(dateId, minutesVsStart, [:]))
    }

    /// The registry's keys: `date_id`, the event's own key, `minutes_vs_start`, then the stamp (class 0). A Swift
    /// dictionary keeps no order; the tests compare the key SET with events.json's, where Android also checks the order.
    private static func payload(_ dateId: String, _ minutes: Int, _ own: [String: any Sendable]) -> [String: any Sendable] {
        var properties: [String: any Sendable] = ["date_id": dateId, "minutes_vs_start": minutes]
        properties.merge(own) { first, _ in first }
        return properties.merging(Stamp.of(0)) { first, _ in first }
    }
}
