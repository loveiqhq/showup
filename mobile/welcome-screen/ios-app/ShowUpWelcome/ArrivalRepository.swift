// ArrivalRepository.swift
// ShowUp · the retired arrival check-in's store (SHOWUP-195, retired by SHOWUP-211). Android's `ArrivalRepository.kt`.
//
// The contract lost the check-in's three routes (`POST /dates/:id/arrival`, its `DELETE` and `/commit`) when I'm here
// replaced it, so the generated client no longer has the calls `ArrivalRepository` made, and it is gone with its tests.
// The old gate and its sheets stay compiled until the iOS screens move onto I'm here; until then the Check-in bar's Yes
// is answered by `RetiredArrivalStore`. I'm here's own calls are `ImHereRepository`.

import Foundation

/// What a check-in came back with.
enum CheckInResult: Equatable, Sendable {
    case stored
    /// 409: a committed check-in exists already (or the date is no longer on). The next date read says how.
    case alreadyCheckedIn
    case failed(CallFailure)
}

/// What a settled undo or commit says about the date. 409 `date_not_active` is the only refusal that matters to the
/// screen: the date is over (Date 08's partner end, Date 09's +2 h switch), so the gate reads it again (SHOWUP-200 M-1).
/// Every other 4xx is `done`: retrying it forever helps nobody.
enum ArrivalSettled: Equatable, Sendable {
    case done
    case dateNotActive
}

/// The arrival calls, behind a protocol so the gate is tested with no network.
protocol ArrivalStoring: Sendable {
    /// Stores the fix; the same `clientId` on a resend is stored once. A new one replaces an uncommitted check-in.
    func checkIn(dateId: String, fix: LocationFix, entry: ArrivalEntry, clientId: String) async -> CheckInResult
    /// Deletes an uncommitted check-in. Every 4xx (409: already committed, among them) is success: there is
    /// nothing left to retry; 409 `date_not_active` is `.dateNotActive`. Only no answer or a 5xx is a failure.
    func undo(dateId: String) async -> Result<ArrivalSettled, CallFailure>
    /// Tells the match. Every 4xx (404: nothing to commit) is success for the same reason.
    func commit(dateId: String) async -> Result<ArrivalSettled, CallFailure>
}

/// The old bar's store while it is still compiled (SHOWUP-211's interim, Android's `RetiredArrivalStore`): a Yes is C2
/// -- the location was read and the check-in did not save, which is true, as there is nowhere left to save it -- and an
/// undo or a commit has nothing left to do. Nothing ships between this and the iOS retirement of the old bar.
struct RetiredArrivalStore: ArrivalStoring {
    func checkIn(dateId: String, fix: LocationFix, entry: ArrivalEntry, clientId: String) async -> CheckInResult {
        .failed(.server)
    }

    func undo(dateId: String) async -> Result<ArrivalSettled, CallFailure> { .success(.done) }

    func commit(dateId: String) async -> Result<ArrivalSettled, CallFailure> { .success(.done) }
}
