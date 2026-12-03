// ReviewModel.swift
// ShowUp · Review 01's owner, one per date and account (SHOWUP-203). Android's `ReviewViewModel.kt`, rule for rule.
//
// Holds the answers, the send and its failure. The screen is a function from `ReviewUi` to pixels.
//
// RULES THIS FILE ENFORCES
//
//  - ANSWERS ARE NOT PERSISTED. "App killed mid-review: nothing is stored until Send review; the review reopens empty." No
//    scene storage, no disk: a new process builds a new model. The host keeps the model for the session, so a trip to
//    Settings keeps the answers.
//  - ONE SEND AT A TIME. A tap while `.sending` does nothing, and so does a tap on an incomplete review or one already
//    sent. The check and the move to `.sending` are one synchronous step on the main actor, so two taps in one frame can
//    never both pass it.
//  - A FAILURE KEEPS EVERY ANSWER and the button live. `ReviewUi.errorShown` is true only while the last send failed, so
//    the box goes on the NEXT tap of Send review (which moves to `.sending`) and comes back only on a second failure. Like
//    the reference it shows only while the review is complete.
//  - TRACKING: `onShown` is the only event source. An answer tap, a charm, Why we ask, What happens next and a failure
//    fire nothing.
//  - ONE MODEL SERVES ONE ACCOUNT AND ONE DATE. `load` compares both, so a model reached with another account's subject
//    starts empty. The host also keys the model by both.
//  - THE MOUNT EVENTS FIRE ONCE PER MOUNT, AND THE FLAG LIVES HERE: a redraw keeps the model (nothing refires), a process
//    kill loses it (a reopen fires again, as the ticket says), and the screen calls `resetShown` when the route is
//    genuinely left, so coming back fires again.
//  - `onSent` is the routing seam: the host sets it to land on Search (D1). It is called once per successful send.

import Foundation

enum ReviewSendState: Equatable, Sendable { case idle, sending, failed }

/// The closed date's own values the copy binds to: the match's first name, the latest agreed place and meet time.
struct ReviewSubject: Equatable, Sendable {
    let dateId: String
    /// The signed-in account: answers belong to one account and one date.
    let accountId: String
    let name: String
    let place: String
    /// The meet time as the person reads it, already in the device's 12 h / 24 h setting.
    let time: String
    /// Registry section 43 `end_reason`, for `review_variant_shown`.
    let endReason: String
}

struct ReviewUi: Equatable, Sendable {
    var subject: ReviewSubject? = nil
    var answers = ReviewAnswers()
    var sendState: ReviewSendState = .idle
    /// The server stored the review: the host routes on.
    var sent = false

    var complete: Bool { reviewComplete(answers) }

    /// Send review is live when everything shown is answered and nothing is in flight.
    var sendEnabled: Bool { complete && sendState != .sending && !sent }

    /// The error box above the button: the last send failed and the review is still complete.
    var errorShown: Bool { sendState == .failed && complete }

    var kase: WhatHappensCase { whatHappensCase(answers) }
}

@MainActor
@Observable
final class ReviewModel {
    private(set) var ui = ReviewUi()

    @ObservationIgnored private let store: any ReviewStoring
    @ObservationIgnored private let analytics: (any AnalyticsTracking)?
    /// Where Send review lands (D1). Set by the host; called once, after the server stored the review.
    @ObservationIgnored var onSent: (() -> Void)?
    /// True once this mount's events went out; see `onShown`.
    @ObservationIgnored private var shownFired = false

    init(store: any ReviewStoring, analytics: (any AnalyticsTracking)? = nil) {
        self.store = store
        self.analytics = analytics
    }

    /// The host's view is gone: drop the callback so a late reply cannot route a screen that is no longer there.
    func clearOnSent() {
        onSent = nil
    }

    /// The review of `subject`'s date is up. The same account and date again keeps what is typed (a redraw is not a new
    /// review); another date or another account starts empty, and its mount events are due again.
    func load(_ subject: ReviewSubject) {
        if let held = ui.subject, held.dateId == subject.dateId, held.accountId == subject.accountId {
            ui.subject = subject
        } else {
            shownFired = false
            ui = ReviewUi(subject: subject)
        }
    }

    /// The review route is genuinely left: the next `onShown` fires again.
    func resetShown() {
        shownFired = false
    }

    /// The screen was mounted: `screen_viewed` and `review_variant_shown`, on EVERY mount, a reopen before sending
    /// included. "A mount" is the route's first appearance (`onFirstAppear`): leaving and coming back fires again, a redraw
    /// does not. `referrer` is the Date 06 / 08 / 09 screen, nil on a cold start. Nothing before `load`.
    func onShown(referrer: ProfileScreen?) {
        guard let subject = ui.subject, !shownFired else { return }
        shownFired = true
        analytics?.report(ReviewAnalytics.screenViewed(referrer: referrer))
        analytics?.report(ReviewAnalytics.variantShown(dateId: subject.dateId, endReason: subject.endReason))
    }

    private func change(_ block: (ReviewAnswers) -> ReviewAnswers) {
        ui.answers = block(ui.answers)
    }

    func selfAttendance(_ value: Attendance) { change { $0.withSelfAttendance(value) } }
    func partnerAttendance(_ value: Attendance) { change { $0.withPartnerAttendance(value) } }
    func metPlace(_ value: YesNo) { change { $0.withMetPlace(value) } }
    func placeText(_ value: String) { change { $0.withPlaceText(value) } }
    func metTime(_ value: YesNo) { change { $0.withMetTime(value) } }
    func timeText(_ value: String) { change { $0.withTimeText(value) } }
    func vibe(_ row: Int) { change { $0.withVibe(row) } }
    func toggleCharm(_ id: String) { change { $0.withCharmToggled(id) } }

    /// Send review. Inert while a send is in flight, when the review is not complete or when it is already sent.
    func send() {
        guard let subject = ui.subject, ui.sendEnabled, let body = toSubmitBody(ui.answers) else { return }
        ui.sendState = .sending
        let store = self.store
        let dateId = subject.dateId
        Task { [weak self] in
            let result = await store.submit(dateId: dateId, body: body)
            self?.finished(result)
        }
    }

    private func finished(_ result: ReviewSendResult) {
        switch result {
        case .sent:
            ui.sendState = .idle
            ui.sent = true
            onSent?()
        case .failed:
            ui.sendState = .failed
        }
    }
}
