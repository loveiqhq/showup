// DateEndRules.swift
// ShowUp · Date 06's plain rules (SHOWUP-213, the 9 Dec 2026 rebuild + the 14 Dec rule). Android's `DateEndRules.kt`.
//
// `minutesVsStart` is I'm here's (`ImHereRules.swift`, SHOWUP-211): the same whole minutes from the agreed meet time,
// negative before, so the end events and I'm here's agree and the server's `date_ended` matches.

import Foundation

/// R1: flow 10 (the reviews) is not built. While `reviewsShipped` is false, C / D's CTA reads `End date` and its whole
/// "What happens next" card is hidden (both its lines are review lines, and a heading with no lines is not drawn), and
/// L's second line is hidden. Flip it when flow 10 ships; every string stays in `DateEndCopy` so the checker can read it.
enum DateEndRules {
    static let reviewsShipped = false

    /// The minutes after the agreed meet time from which `partner_no_show` can end the date (R12).
    static let noShowMinutes = 10
}

/// Which sheet is up: B (and its steps) from the date status bar, or I / J (and its steps) from the Report card.
enum EndRoute: String, CaseIterable, Codable, Sendable { case wrap, report }

/// The step inside the sheet: the menu (B, I or J), C / D, the guide (E or F), G, L, or K (Date 03's `Tap I'm here first`).
/// A raw value this build does not know decodes to no draft (`DateEndDraft.decode`), never to a wrong step.
enum EndStep: String, CaseIterable, Codable, Sendable { case menu, met, guide, noShow, uncomfortable, first }

/// What a menu row picks. `met` / `noShow` are B's Yes / No, `noShow` / `uncomfortable` are Report's.
enum EndOption: String, CaseIterable, Sendable { case met, noShow, uncomfortable }

/// R11: End date unlocks at the AGREED meet time, to the second.
func pastMeet(_ meetAt: Date, _ now: Date) -> Bool { now >= meetAt }

/// `{meet + 10}`, the instant the guide's end button names.
func noShowAt(_ meetAt: Date) -> Date { meetAt.addingTimeInterval(TimeInterval(DateEndRules.noShowMinutes * 60)) }

/// R12: the guide's end button unlocks at meet + 10 minutes, to the second.
func noShowOpen(_ meetAt: Date, _ now: Date) -> Bool { now >= noShowAt(meetAt) }

/// The steps each sheet can show: a step outside its route's set is not drawn, a restored one is sent to the menu.
func stepBelongs(_ route: EndRoute, _ step: EndStep) -> Bool {
    switch route {
    case .wrap: return step != .uncomfortable && step != .first
    case .report: return step != .met
    }
}

/// Where a menu pick leads once its conditions hold: B's Yes to C, either No to the guide, `I don't feel comfortable` to L.
func endStepFor(_ option: EndOption) -> EndStep {
    switch option {
    case .met: return .met
    case .noShow: return .guide
    case .uncomfortable: return .uncomfortable
    }
}

/// I / J's rows: `My date isn't showing up` is absent once the two met for a fact, and (Philipp, 21 Dec 2026, SHOWUP-213)
/// once I'm here's window has closed with no I'm here of your own: after meet + 30 "I'm waiting" makes no sense any
/// more. `I don't feel comfortable` always stays, and still leads to K. The defaults are the earlier two-argument shape.
func reportOptions(met: Bool, checkedIn: Bool = false, window: ImHereWindow = .before) -> [EndOption] {
    if met || (!checkedIn && window == .closed) { return [.uncomfortable] }
    return [.noShow, .uncomfortable]
}

/// What the scrim, back and a swipe-down do on `step`. The reference draws C inside `ModalShell onCancel={onClose}`: a
/// dismiss there CLOSES the sheet, and only C's own `Cancel` button goes back to B (and, met for a fact, closes). E / F, G,
/// K and L are `onCancel={onBack}`: one step up.
func scrimClosesSheet(_ step: EndStep) -> Bool { step == .menu || step == .met }

/// Date 06 lands once per ended date: the host's guard, so a read that sees the end before navigation cannot route
/// twice. A value, held in the host's `@State`.
struct LandedOnce: Equatable, Sendable {
    private var last: String?

    /// True the first time `dateId` is seen, false for every later call with it.
    mutating func first(_ dateId: String) -> Bool {
        if last == dateId { return false }
        last = dateId
        return true
    }
}

/// The reason the CTA of `step` ends the date with; nil where no CTA ends it.
func endReasonFor(_ step: EndStep) -> EndReason? {
    switch step {
    case .met: return .met
    case .noShow: return .partnerNoShow
    case .uncomfortable: return .uncomfortable
    case .menu, .guide, .first: return nil
    }
}

/// The guide's end button: its label, whether it answers a tap, and whether it leads with the clock icon.
struct GuideEnd: Equatable, Sendable {
    let label: String
    let enabled: Bool
    let clock: Bool
}

/// `endFrom` is `{meet + 10}` formatted; `open` is `noShowOpen` on the screen's clock.
func guideEnd(open: Bool, endFrom: String) -> GuideEnd {
    open
        ? GuideEnd(label: DateEndCopy.endOpen, enabled: true, clock: false)
        : GuideEnd(label: DateEndCopy.endLocked(endFrom), enabled: false, clock: true)
}

/// `Message {name}` is hidden while the chat is locked; the end button moves up.
func messageShown(chatOpen: Bool) -> Bool { chatOpen }

/// C / D's CTA: `End date and review`, or `End date` until flow 10 ships (R1).
func metCta(reviews: Bool = DateEndRules.reviewsShipped) -> String {
    reviews ? DateEndCopy.cCta : DateEndCopy.endDate
}

/// C / D's "What happens next" lines, empty (the card is hidden) until flow 10 ships (R1).
func metSteps(reviews: Bool = DateEndRules.reviewsShipped) -> [String] {
    reviews ? [DateEndCopy.cStep1, DateEndCopy.cStep2] : []
}

/// L's "What happens next" lines: the home line always, the review line once flow 10 ships (R1).
func headOutSteps(reviews: Bool = DateEndRules.reviewsShipped) -> [String] {
    reviews ? [DateEndCopy.lStep1, DateEndCopy.lStep2] : [DateEndCopy.lStep1]
}

/// K's `I'm here` answers only inside I'm here's window on the screen's clock (R4); outside it K says when it opens.
func firstCanTap(opensAt: Date, closesAt: Date, now: Date) -> Bool {
    windowAt(opensAt, closesAt, now) == .open
}
