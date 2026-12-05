// ReviewRouting.swift
// ShowUp · when a closed date opens Review 01, and the guards that keep it to once per date (SHOWUP-203). Android's
// `ReviewRouting.kt`.
//
// Pure, so the host's rules are tested with no UI. The host (`ShowUpWelcomeApp`) calls these and does the navigating.
//
// THE RULES
//  - An end opens the review only when the SERVER says the viewer owes a `normal` review that is not sent
//    (`EndedOutcome.reviewDue`). Any other variant, an unknown one or none keeps today's behaviour exactly.
//  - The end is marked SEEN only after Send review succeeded (`ReviewLanding.sent`); until then the ended outcome keeps
//    coming back from the server, so a re-read or a relaunch returns to the review.
//  - Once per date at each step: a re-read that sees the end twice opens the review once, and a send that reports twice
//    lands once.

import Foundation

/// What the review's `{place}` reads when no place is known: a phone that starts after the end holds no date, and the
/// ended outcome from an older server carries no place name. Neutral on purpose: it names no place and no pronoun.
let placeUnknown = "the agreed place"

/// The same for `{time}`, for a server that sent no meet time.
let timeUnknown = "the agreed time"

/// Everything Review 01 draws that is not an answer, as it rides in a route. `place` is the agreed place, nil when none is
/// known; `meetAt` an ISO instant; `endReason` is registry section 43; `referrer` a `screen_id`, nil on a cold start.
struct ReviewTicket: Hashable, Sendable {
    let dateId: String
    let name: String
    var place: String? = nil
    var meetAt: String? = nil
    let endReason: String
    var referrer: String? = nil

    /// THE ROUTE'S IDENTITY IS THE DATE ALONE. A re-read that finds the same end with a value changed (the place name arrives, the
    /// meet time moves) must update the review in place, not make a different route: a different route re-creates the view,
    /// `mounted` resets and `screen_viewed` fires a second time. The host keeps the latest ticket beside the path and draws the
    /// review from it.
    static func == (a: ReviewTicket, b: ReviewTicket) -> Bool { a.dateId == b.dateId }

    func hash(into hasher: inout Hasher) { hasher.combine(dateId) }
}

/// `text` unless it is nil or only whitespace.
private func nonBlank(_ text: String?) -> String? {
    guard let text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
    return text
}

/// The review for `outcome`, or nil when the end keeps today's behaviour. `heldDate` is the date the phone was showing,
/// used only when it is THIS outcome's date. `referrer` is the screen the person came from (`referrer_screen_id`), nil on a
/// cold start. Android's `reviewRouteFor`.
func reviewTicketFor(_ outcome: EndedOutcome, heldDate: ActiveDate?, referrer: ProfileScreen?) -> ReviewTicket? {
    guard outcome.reviewDue else { return nil }
    var held: ActiveDate?
    if let heldDate, heldDate.id == outcome.dateId { held = heldDate }
    // The ended outcome's own place first (the server sends the latest agreed one), then the held date's.
    let place: String? = nonBlank(outcome.placeName) ?? held?.place?.name
    return ReviewTicket(
        dateId: outcome.dateId,
        name: outcome.name,
        place: place,
        meetAt: (outcome.meetAt ?? held?.meetAt)?.formatted(.iso8601),
        endReason: outcome.reason.rawValue,
        referrer: referrer?.screenId)
}

/// The subject the model binds to, from a ticket: the time in the device's 12 h / 24 h clock. `account` is the host's
/// account generation (its session epoch).
func reviewSubjectOf(_ ticket: ReviewTicket, account: Int, zone: TimeZone, is24h: Bool) -> ReviewSubject {
    ReviewSubject(
        dateId: ticket.dateId,
        accountId: String(account),
        name: ticket.name,
        place: nonBlank(ticket.place) ?? placeUnknown,
        time: meetClockOf(ticket.meetAt, timeZone: zone, is24h: is24h) ?? timeUnknown,
        endReason: ticket.endReason)
}

/// The screen a ticket's `referrer` names, or nil when it names none this app knows.
func referrerOf(_ ticket: ReviewTicket) -> ProfileScreen? {
    ticket.referrer.flatMap { ProfileScreen(rawValue: $0) }
}

/// The review's once-per-date guards, a value held in the host's `@State` (as `LandedOnce` is).
///
/// It does NOT track whether the review is on screen: a flag for that went stale when anything else replaced the path and
/// then locked the person out. Opening the same review twice is harmless instead: the host sets the path to the one route,
/// which is the same value, and when the route is gone it opens again.
///
///  - `open`: false once the review of `dateId` was sent; true otherwise.
///  - `inProgress`: the review was opened this session and not yet sent, so a read that finds the end again goes straight
///    back to it (and not to Date 08 a second time).
///  - `landed`: true once, when Send review succeeded.
struct ReviewOnce: Equatable, Sendable {
    private var started: Set<String> = []
    private var sent: Set<String> = []

    mutating func open(_ dateId: String) -> Bool {
        if sent.contains(dateId) { return false }
        started.insert(dateId)
        return true
    }

    func inProgress(_ dateId: String) -> Bool { started.contains(dateId) && !sent.contains(dateId) }

    mutating func landed(_ dateId: String) -> Bool { sent.insert(dateId).inserted }
}

/// What a successful Send review does, as one small decision the host calls: mark the end SEEN (the ended outcome stops
/// being returned after it), then land through the flow 11 slot, once per date. Opening the review marks nothing seen:
/// until the send succeeds a re-read or a relaunch returns to the review.
struct ReviewLanding: Equatable, Sendable {
    private(set) var once = ReviewOnce()

    /// The review of `dateId` is being opened. Marks nothing.
    mutating func open(_ dateId: String) -> Bool { once.open(dateId) }

    func inProgress(_ dateId: String) -> Bool { once.inProgress(dateId) }

    /// Send review succeeded. `markSeen` runs first, then `flow11`; neither runs a second time for the same date.
    mutating func sent(_ dateId: String, markSeen: (String) -> Void, flow11: () -> Void) {
        guard once.landed(dateId) else { return }
        markSeen(dateId)
        flow11()
    }
}
