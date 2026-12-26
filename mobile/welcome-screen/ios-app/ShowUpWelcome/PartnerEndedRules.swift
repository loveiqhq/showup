// PartnerEndedRules.swift
// ShowUp · Date 08: which frame each `PartnerScreen` draws, where Proceed leads, the screen ids, Date 09's payload, and
// where the screen sits in the app's stack (SHOWUP-217). Android's `PartnerEndedRules.kt`, with the routing helpers of its
// `ChatRouting.kt` that are Date 08's alone.
//
// Frames A to E are `ProofOutcomeScreen`'s (Date 07's shared screen): this file holds only what differs between them. The
// tests pin each so a payload cannot drift into another's frame. Until flow 10 ships (`DateEndRules.reviewsShipped`),
// every CTA reads `Find your next date`, C and D's two review rows become the one `Search is open again.`, and Search
// opens; E keeps its four rows. Both variants are drawn, so the shipped one is proven too. The frame is built here, not in
// the view, because a SwiftUI test cannot read text back out of a hosted view: what the tests compare with the ticket is
// what the screen draws.

import CoreGraphics
import Foundation
import SwiftUI

/// What one of frames A to E draws on `ProofOutcomeScreen`.
struct PartnerFrame {
    let tone: ProofTone
    let badge: BrandIcon
    let title: [(String, Bool)]
    let body: String
    let rows: [ProofRow]
    let cta: String
    /// The search glyph on `Find your next date`; the review CTA is text only (the reference's `ctaIcon={null}`).
    let ctaIcon: BrandIcon?
    /// The hero's side padding: E's own 22 in the reference, 24 on the others.
    let heroPadH: CGFloat
}

/// Frames A to E (the server's choice); Date 09's is drawn by its own layout.
func isOutcomeFrame(_ screen: PartnerScreen) -> Bool { screen != .dateTimedOut }

/// E's four rows, always (the ticket keeps them whether or not flow 10 ships).
private func uncomfortableRows() -> [ProofRow] {
    [ProofRows.confirmed,
     ProofRow(icon: .hand, runs: PartnerEndedCopy.eRowRespect),
     ProofRow(icon: .messageCircle, runs: PartnerEndedCopy.eRowOneSide),
     ProofRow(icon: .shieldCheck, runs: PartnerEndedCopy.eRowReviewEvery)]
}

/// C and D's rows: the two review rows, or `Search is open again.` until flow 10 ships.
private func reviewRows(_ reviews: Bool) -> [ProofRow] {
    reviews
        ? [ProofRow(icon: .heart, runs: PartnerEndedCopy.rowReview), ProofRow(icon: .search, runs: PartnerEndedCopy.rowAfterReview)]
        : [ProofRows.searchOpen]
}

/// The frame for `screen` (A to E) with the other person's first `name`.
func partnerFrame(_ screen: PartnerScreen, name: String, reviews: Bool = DateEndRules.reviewsShipped) -> PartnerFrame {
    let review = reviews && screen != .endedNotConfirmed && screen != .endedDidntFind
    let cta = review ? PartnerEndedCopy.cta : PartnerEndedCopy.ctaSearch
    let ctaIcon: BrandIcon? = review ? nil : .search
    switch screen {
    case .endedNotConfirmed:
        return PartnerFrame(tone: .blush, badge: .clock, title: PartnerEndedCopy.aTitle(name), body: PartnerEndedCopy.aBody,
                            rows: [ProofRows.notConfirmed, ProofRows.searchOpen], cta: cta, ctaIcon: ctaIcon, heroPadH: 24)
    case .endedDidntFind:
        return PartnerFrame(tone: .lilac, badge: .users, title: PartnerEndedCopy.bTitle(name), body: PartnerEndedCopy.bBody,
                            rows: [ProofRows.confirmed, ProofRows.searchOpen], cta: cta, ctaIcon: ctaIcon, heroPadH: 24)
    case .endedMet:
        return PartnerFrame(tone: .lilac, badge: .check, title: PartnerEndedCopy.cTitle(name), body: PartnerEndedCopy.cBody,
                            rows: reviewRows(reviews), cta: cta, ctaIcon: ctaIcon, heroPadH: 24)
    case .confirmedYou:
        return PartnerFrame(tone: .lilac, badge: .check, title: PartnerEndedCopy.dTitle(name), body: PartnerEndedCopy.dBody(name),
                            rows: reviewRows(reviews), cta: cta, ctaIcon: ctaIcon, heroPadH: 24)
    case .endedUncomfortable:
        return PartnerFrame(tone: .blush, badge: .hand, title: PartnerEndedCopy.eTitle(name), body: PartnerEndedCopy.eBody(name),
                            rows: uncomfortableRows(), cta: cta, ctaIcon: ctaIcon, heroPadH: 22)
    case .dateTimedOut:
        preconditionFailure("Date 09's screen is drawn by its own layout")
    }
}

/// Where `Proceed to review` / `Find your next date` leads.
enum PartnerReview: Equatable, Sendable {
    /// Search: A and B always, and every frame until flow 10 ships.
    case search
    /// Flow 10's met review: D, and C when the two met for a fact.
    case metReview
    /// Flow 10's "Did you meet {name}?" review: C when they did not.
    case didYouMeet
    /// Flow 10's "Tell us your side": E, required, never shown to the other person.
    case tellUsYourSide
}

/// The review `screen` opens. `metConfirmed` is the server's flag on C. Pure; the host sends every value but `.search`
/// to flow 10 once it exists. Until `reviews`, everything goes to Search.
func partnerReviewRoute(_ screen: PartnerScreen, metConfirmed: Bool, reviews: Bool = DateEndRules.reviewsShipped) -> PartnerReview {
    if !reviews { return .search }
    switch screen {
    case .endedMet: return metConfirmed ? .metReview : .didYouMeet
    case .confirmedYou: return .metReview
    case .endedUncomfortable: return .tellUsYourSide
    case .endedNotConfirmed, .endedDidntFind, .dateTimedOut: return .search
    }
}

/// The §11 screen each frame reports its `screen_viewed` as. B and D never use A's or C's id.
func partnerEndedScreenID(_ screen: PartnerScreen) -> ProfileScreen {
    switch screen {
    case .endedNotConfirmed: return .datePartnerEndedNoShow
    case .endedDidntFind: return .datePartnerEndedDidntFind
    case .endedMet: return .datePartnerEndedMet
    case .confirmedYou: return .datePartnerConfirmedYou
    case .endedUncomfortable: return .datePartnerEndedUncomfortable
    case .dateTimedOut: return .dateTimedOut
    }
}

// MARK: Date 09's payload: its own layout, unchanged

enum HeroTone: Equatable, Sendable { case blush, lilac }

/// The row accent: violet for Date 09's thank-you rows.
enum RowAccent: Equatable, Sendable { case orange, violet }

/// The badge disc's colour. Named apart from `StatusBadge`'s own `BadgeTone`.
enum PartnerBadgeTone: Equatable, Sendable { case orange, success, violet }

/// The badge disc's fill for `tone`: orange, the success green, or violet (`liqPurple`).
func partnerBadgeColor(_ tone: PartnerBadgeTone) -> Color {
    switch tone {
    case .orange: return .liqOrange
    case .success: return .liqSuccessFg
    case .violet: return .liqPurple
    }
}

/// What Date 09's layout holds.
enum PartnerEndedLayout {
    static let heroRadius: CGFloat = 28
    static let avatarSize: CGFloat = 76
    static let badgeSize: CGFloat = 30
    static let tileSize: CGFloat = 36
    static let tileRadius: CGFloat = 12
    static let rowGap: CGFloat = 10
}

struct PartnerEndedPayload: Equatable {
    let tone: HeroTone
    let heroPadH: CGFloat
    let heroPadV: CGFloat
    let avatarGap: CGFloat
    let badgeIcon: BrandIcon
    let badgeIconSize: CGFloat
    let badgeStroke: CGFloat
    let badgeTone: PartnerBadgeTone
    let rowsTop: CGFloat
    let rowIcons: [BrandIcon]
    let rows: [[Run]]
    let accent: RowAccent
}

/// Date 09: C's rows and anatomy with the match's photo and a violet clock (spec R8).
let timedOutPayload = PartnerEndedPayload(
    tone: .lilac, heroPadH: 24, heroPadV: 30, avatarGap: 18,
    badgeIcon: .clock, badgeIconSize: 15, badgeStroke: 2.6, badgeTone: .violet,
    rowsTop: 18, rowIcons: [.heart, .search],
    rows: PartnerEndedCopy.d9Rows, accent: .violet)

/// Date 09's headline's runs, `(text, isTheWashedRun)`, for `WashHeadline`.
func timedOutHeadline() -> [(String, Bool)] {
    [(PartnerEndedCopy.d9HeadlineLead, false), (PartnerEndedCopy.d9HeadlineItalic, true)]
}

/// Date 09's line under the headline. `meetTime` is its `{time}`, already in the device's clock: nil drops it (an older
/// server sent none).
func timedOutSub(name: String, meetTime: String? = nil) -> [Run] {
    [Run(text: meetTime.map { PartnerEndedCopy.d9Sub(name, time: $0) } ?? PartnerEndedCopy.d9SubNoTime(name))]
}

// MARK: routing

/// Date 08, for the match of a Date 06 end: everything it draws rides in the route, so a relaunch draws the same screen.
/// The outcome's own photo first, as H's: at the next launch no date is held.
///
/// With Date 09 (SHOWUP-200) the screen is also the timed-out date's, for both people. A timed-out outcome may carry no
/// `partnerScreen`, so the caller passes the `screen` `endedRoute` chose. `meetAt` rides the route as an ISO string so
/// Date 09's `{time}` survives with the route: the outcome's own, else `heldDate`'s, else none.
func partnerEndedRoute(_ outcome: EndedOutcome, screen: PartnerScreen, photoURL: URL?, heldDate: ActiveDate? = nil) -> AppRoute {
    .partnerEnded(dateId: outcome.dateId, name: outcome.name, screen: screen, photoURL: outcome.photoUrl ?? photoURL,
                  meetAt: (outcome.meetAt ?? heldDate?.meetAt)?.formatted(.iso8601), metConfirmed: outcome.metConfirmed)
}

/// The stack once Date 08 is up: Date 08 alone over the flow. The chat, a Date 05 picker, G or H leave it, so no back
/// can ever reopen them (Android pops to the flow the same way).
func pathAfterPartnerEnd(_ path: [AppRoute], showing route: AppRoute) -> [AppRoute] { [route] }

/// Whether a back -- the edge swipe, or the system shortening the path -- may leave `top`. Never Date 08 (R6): the date
/// is over and the person owes a review, so there is nothing to go back to.
func canGoBack(from top: AppRoute?) -> Bool {
    if case .partnerEnded? = top { return false }
    return true
}

/// Where the person was when Date 08 opened, for `referrer_screen_id` (R7). `from` is the chat when the chat found the
/// end, or was on top when the Date screen's read did (`endFoundFrom`). Otherwise the Date screen was on top: `heldDate`
/// is what that screen was showing, and a read that finds an end leaves it as it was. None held means this read is the launch's first and nothing was on screen yet. Android's
/// `partnerEndedReferrer`.
func partnerEndedReferrer(heldDate: ActiveDate?, from: ProfileScreen?) -> ProfileScreen? {
    if let from { return from }
    return heldDate == nil ? nil : ProfileScreen.dateScreen
}
