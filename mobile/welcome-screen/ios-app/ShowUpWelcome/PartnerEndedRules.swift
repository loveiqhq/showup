// PartnerEndedRules.swift
// ShowUp · Date 08: which payload each `PartnerScreen` draws, every number that differs between them, the words each
// one reads, and where the screen sits in the app's stack (SHOWUP-199). Android's `PartnerEndedRules.kt`, with the
// routing helpers of its `ChatRouting.kt` that are Date 08's alone.
//
// The four frames share one layout; only the payload's values change (spec §4). The tests pin them so a payload cannot
// drift into another's layout. The headline and the sub are built here, not in the view, because a SwiftUI test cannot
// read text back out of a hosted view: what the tests compare with the ticket is what the screen draws.

import CoreGraphics
import Foundation
import SwiftUI

enum HeroTone: Equatable, Sendable { case blush, lilac }

/// The row accent: orange for the two accountability frames, violet for the thank-you.
enum RowAccent: Equatable, Sendable { case orange, violet }

/// The badge disc's colour: orange for the two accountability frames, green for C's check, violet for the clock of D.
/// Named apart from `StatusBadge`'s own `BadgeTone`.
enum PartnerBadgeTone: Equatable, Sendable { case orange, success, violet }

/// The badge disc's fill for `tone`: orange, the success green, or violet (`liqPurple`).
func partnerBadgeColor(_ tone: PartnerBadgeTone) -> Color {
    switch tone {
    case .orange: return .liqOrange
    case .success: return .liqSuccessFg
    case .violet: return .liqPurple
    }
}

/// What stays equal across the four payloads.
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
    /// The match's photo (A, B, D), or (C has none) the white disc with the violet heart.
    let usesPhoto: Bool
    let badgeIcon: BrandIcon
    let badgeIconSize: CGFloat
    let badgeStroke: CGFloat
    let badgeTone: PartnerBadgeTone
    let rowsTop: CGFloat
    let rowIcons: [BrandIcon]
    let rows: [[Run]]
    let accent: RowAccent
}

func partnerEndedPayload(_ screen: PartnerScreen) -> PartnerEndedPayload {
    switch screen {
    case .youNoShowed:
        return PartnerEndedPayload(
            tone: .blush, heroPadH: 24, heroPadV: 30, avatarGap: 18, usesPhoto: true,
            badgeIcon: .clock, badgeIconSize: 16, badgeStroke: 2.6, badgeTone: .orange,
            rowsTop: 18, rowIcons: [.userX, .messageCircle, .shieldCheck],
            rows: PartnerEndedCopy.aRows, accent: .orange)
    case .dateEndedDiscomfort:
        return PartnerEndedPayload(
            tone: .blush, heroPadH: 22, heroPadV: 28, avatarGap: 16, usesPhoto: true,
            badgeIcon: .hand, badgeIconSize: 15, badgeStroke: 2.6, badgeTone: .orange,
            rowsTop: 16, rowIcons: [.hand, .messageCircle, .shieldCheck],
            rows: PartnerEndedCopy.bRows, accent: .orange)
    case .dateClosedPositive:
        return PartnerEndedPayload(
            tone: .lilac, heroPadH: 24, heroPadV: 30, avatarGap: 18, usesPhoto: false,
            badgeIcon: .check, badgeIconSize: 15, badgeStroke: 3, badgeTone: .success,
            rowsTop: 18, rowIcons: [.heart, .search],
            rows: PartnerEndedCopy.cRows, accent: .violet)
    // D is C's rows and anatomy with A's photo and a violet clock (spec R8); no layout value is its own.
    case .dateTimedOut:
        return PartnerEndedPayload(
            tone: .lilac, heroPadH: 24, heroPadV: 30, avatarGap: 18, usesPhoto: true,
            badgeIcon: .clock, badgeIconSize: 15, badgeStroke: 2.6, badgeTone: .violet,
            rowsTop: 18, rowIcons: [.heart, .search],
            rows: PartnerEndedCopy.dRows, accent: .violet)
    }
}

/// The headline's runs, `(text, isTheWashedRun)`, for `WashHeadline`.
func partnerEndedHeadline(_ screen: PartnerScreen, name: String) -> [(String, Bool)] {
    switch screen {
    case .youNoShowed:
        return [(PartnerEndedCopy.aHeadlineLead(name), false), (PartnerEndedCopy.aHeadlineItalic, true)]
    case .dateEndedDiscomfort:
        return [(PartnerEndedCopy.bHeadlineLead(name), false), (PartnerEndedCopy.bHeadlineItalic, true),
                (PartnerEndedCopy.bHeadlineRest, false)]
    case .dateClosedPositive:
        return [(PartnerEndedCopy.cHeadlineLead(name), false), (PartnerEndedCopy.cHeadlineItalic, true)]
    case .dateTimedOut:
        return [(PartnerEndedCopy.dHeadlineLead, false), (PartnerEndedCopy.dHeadlineItalic, true)]
    }
}

/// The line under the headline, its `<strong>` runs bold. Only A's carries one. `meetTime` is Date 09's `{time}`, already
/// in the device's clock: nil drops it from D's sub (an older server sent none).
func partnerEndedSub(_ screen: PartnerScreen, name: String, meetTime: String? = nil) -> [Run] {
    switch screen {
    case .youNoShowed: return PartnerEndedCopy.aSub(name)
    case .dateEndedDiscomfort: return [Run(text: PartnerEndedCopy.bSub)]
    case .dateClosedPositive: return [Run(text: PartnerEndedCopy.cSub)]
    case .dateTimedOut:
        return [Run(text: meetTime.map { PartnerEndedCopy.dSub(name, time: $0) } ?? PartnerEndedCopy.dSubNoTime(name))]
    }
}

/// The §11 screen each payload reports its `screen_viewed` as.
func partnerEndedScreenID(_ screen: PartnerScreen) -> ProfileScreen {
    switch screen {
    case .youNoShowed: return .datePartnerEndedNoShow
    case .dateEndedDiscomfort: return .datePartnerEndedUncomfortable
    case .dateClosedPositive: return .datePartnerEndedMet
    case .dateTimedOut: return .dateTimedOut
    }
}

/// Date 08, for the match of a Date 06 end: everything it draws rides in the route, so a relaunch draws the same screen.
/// The outcome's own photo first, as H's: at the next launch no date is held.
///
/// With Date 09 (SHOWUP-200) the screen is also the timed-out date's, for both people. A timed-out outcome may carry no
/// `partnerScreen`, so the caller passes the `screen` `endedRoute` chose. `meetAt` rides the route as an ISO string so
/// Date 09's `{time}` survives with the route: the outcome's own, else `heldDate`'s, else none.
func partnerEndedRoute(_ outcome: EndedOutcome, screen: PartnerScreen, photoURL: URL?, heldDate: ActiveDate? = nil) -> AppRoute {
    .partnerEnded(dateId: outcome.dateId, name: outcome.name, screen: screen, photoURL: outcome.photoUrl ?? photoURL,
                  meetAt: (outcome.meetAt ?? heldDate?.meetAt)?.formatted(.iso8601),
                  // Review 01: when a `normal` review is owed, `Proceed to review` opens it, and the review names this screen as
                  // the one it came from. Any other variant carries none, so the button does what it always did.
                  review: reviewTicketFor(outcome, heldDate: heldDate, referrer: partnerEndedScreenID(screen)))
}

/// The stack once Date 08 is up: Date 08 alone over the flow. The chat, a Date 05 picker, G or H leave it, so no back
/// can ever reopen them (Android pops to the flow the same way).
func pathAfterPartnerEnd(_ path: [AppRoute], showing route: AppRoute) -> [AppRoute] { [route] }

/// Whether a back -- the edge swipe, or the system shortening the path -- may leave `top`. Never Date 08 (R6): the date
/// is over and the person owes a review, so there is nothing to go back to.
func canGoBack(from top: AppRoute?) -> Bool {
    if case .partnerEnded? = top { return false }
    // Review 01 (SHOWUP-203): the person owes this review and has nowhere to go back to either.
    if case .review? = top { return false }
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
