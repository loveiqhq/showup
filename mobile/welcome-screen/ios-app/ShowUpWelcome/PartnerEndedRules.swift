// PartnerEndedRules.swift
// ShowUp · Dates 08, 09 and 12: which frame each `PartnerScreen` or `EndCase` draws, where Proceed leads, the screen ids, and
// where the screen sits in the app's stack (SHOWUP-217 to 219). Android's `PartnerEndedRules.kt`, with the routing helpers of its
// `ChatRouting.kt` that are Date 08's alone.
//
// Every frame is `ProofOutcomeScreen`'s (Date 07's shared screen): this file holds only what differs between them. The
// tests pin each so a payload cannot drift into another's frame. Until flow 10 ships (`DateEndRules.reviewsShipped`),
// every CTA reads `Find your next date`, the rows about a review become the one `Search is open again.`, and Search
// opens; Date 08's E keeps its four rows. Both variants are drawn, so the shipped one is proven too. The frame is built here, not in
// the view, because a SwiftUI test cannot read text back out of a hosted view: what the tests compare with the ticket is
// what the screen draws.

import CoreGraphics
import Foundation

/// What one frame draws on `ProofOutcomeScreen`.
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

/// Date 08's frame for `screen` (A to E) with the other person's first `name`.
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
    case .dateTimedOut, .datePartnerAccountGone:
        preconditionFailure("a date the server closed is drawn by its case: closedFrame")
    }
}

/// The frame for a date the server closed. Date 09 (SHOWUP-218): one title and body, the rows and the CTA by `endCase`;
/// `meetTime` is its `{meet}`. Date 12 (SHOWUP-219): no review ever. D, E and Date 12 are the same whether or not flow 10 ships.
func closedFrame(_ endCase: EndCase, name: String, meetTime: String?, reviews: Bool = DateEndRules.reviewsShipped) -> PartnerFrame {
    func frame(_ body: String, _ rows: [ProofRow], tone: ProofTone = .lilac, review: Bool = false,
               title: [(String, Bool)] = PartnerEndedCopy.closedTitle) -> PartnerFrame {
        PartnerFrame(tone: tone, badge: .clock, title: title, body: body, rows: rows,
                     cta: review ? PartnerEndedCopy.cta : PartnerEndedCopy.ctaSearch, ctaIcon: review ? nil : .search, heroPadH: 24)
    }
    let timedOut = PartnerEndedCopy.timedOutBody(name, time: meetTime)
    func review(_ row: ProofRow) -> [ProofRow] {
        reviews ? [row, ProofRow(icon: .search, runs: PartnerEndedCopy.rowAfterReview)] : [ProofRows.searchOpen]
    }
    switch endCase {
    case .met:
        return frame(timedOut, review(ProofRow(icon: .heart, runs: PartnerEndedCopy.rowMet(name), good: true)), review: reviews)
    case .both:
        return frame(timedOut, review(ProofRow(icon: .heart, runs: PartnerEndedCopy.rowBoth)), review: reviews)
    case .you:
        return frame(timedOut, [ProofRows.confirmed] + review(ProofRow(icon: .heart, runs: PartnerEndedCopy.rowDidYouMeet(name))),
                     review: reviews)
    case .other:
        return frame(timedOut, [ProofRow(icon: .calendar, runs: PartnerEndedCopy.rowOther(name)), ProofRows.searchOpen], tone: .blush)
    case .nobody:
        return frame(timedOut, [ProofRow(icon: .calendar, runs: PartnerEndedCopy.rowNobody), ProofRows.searchOpen], tone: .blush)
    case .goneBeforeMeet:
        return frame(PartnerEndedCopy.goneOffBody(name), [ProofRows.doesntCount, ProofRows.searchOpen], title: PartnerEndedCopy.goneOffTitle)
    case .goneHere:
        return frame(PartnerEndedCopy.goneBody(name), [ProofRows.confirmed, ProofRows.searchOpen])
    case .goneNotHere:
        return frame(PartnerEndedCopy.goneBody(name), [ProofRows.doesntCount, ProofRows.searchOpen])
    }
}

/// Where `Proceed to review` / `Find your next date` leads.
enum PartnerReview: Equatable, Sendable {
    /// Search: Date 08 A and B, Date 09 D and E and Date 12 always, and every frame until flow 10 ships.
    case search
    /// Flow 10's met review: Date 08 D, and C when the two met for a fact; Date 09 A.
    case metReview
    /// Flow 10's "Did you meet {name}?" review: Date 08 C when they did not; Date 09 B and C.
    case didYouMeet
    /// Flow 10's "Tell us your side": E, required, never shown to the other person.
    case tellUsYourSide
}

/// The review `screen` opens. `metConfirmed` is the server's flag on Date 08's C, `endCase` Date 09's or 12's case. Pure; the
/// host sends every value but `.search` to flow 10 once it exists. Until `reviews`, everything goes to Search.
func partnerReviewRoute(_ screen: PartnerScreen, metConfirmed: Bool, reviews: Bool = DateEndRules.reviewsShipped,
                        endCase: EndCase? = nil) -> PartnerReview {
    if !reviews { return .search }
    if endCase == .met { return .metReview }
    if endCase == .both || endCase == .you { return .didYouMeet }
    switch screen {
    case .endedMet: return metConfirmed ? .metReview : .didYouMeet
    case .confirmedYou: return .metReview
    case .endedUncomfortable: return .tellUsYourSide
    case .endedNotConfirmed, .endedDidntFind, .dateTimedOut, .datePartnerAccountGone: return .search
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
    case .datePartnerAccountGone: return .datePartnerAccountGone
    }
}

// MARK: routing

/// Date 08, for the match of a Date 06 end: everything it draws rides in the route, so a relaunch draws the same screen.
/// The outcome's own photo first, as H's: at the next launch no date is held.
///
/// It is also the screen of a date the server closed (Date 09, SHOWUP-218; Date 12, SHOWUP-219); the caller passes the `screen`
/// `endedRoute` chose, which there is the case's own. `meetAt` rides the route as an ISO string so
/// Date 09's `{time}` survives with the route: the outcome's own, else `heldDate`'s, else none.
func partnerEndedRoute(_ outcome: EndedOutcome, screen: PartnerScreen, photoURL: URL?, heldDate: ActiveDate? = nil) -> AppRoute {
    .partnerEnded(dateId: outcome.dateId, name: outcome.name, screen: screen, photoURL: outcome.photoUrl ?? photoURL,
                  meetAt: (outcome.meetAt ?? heldDate?.meetAt)?.formatted(.iso8601), metConfirmed: outcome.metConfirmed, endCase: outcome.endCase)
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
