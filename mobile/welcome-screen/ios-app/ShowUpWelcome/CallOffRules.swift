// CallOffRules.swift
// ShowUp · Date 11's rules as plain functions, tested with no UI (SHOWUP-215): which mode the one card shows, whether the offer
// shows, which outcome screen an ended date opens, and the frame ids. The chat and the Date screen read them to draw and to
// decide, so the two can never disagree. Android's `CallOffRules.kt`, name for name.

import Foundation

/// The one card's five modes (the reference's `mode`). C -- the other person's thread with the message only -- has no card.
enum CardMode: String, CaseIterable, Sendable {
    /// A: the sender of "I can't make it today", before the meet time, with no request yet.
    case offer
    /// B: the viewer asked; no buttons.
    case waiting
    /// D: the other person asked; Keep the date and Agree.
    case request
    /// F: the viewer asked and the other person kept the date; Keep the date and Cancel my date.
    case declined
    /// I: the date stays -- the other person after Keep, or the requester after Keep the date (F) or Keep my date / the scrim (G).
    case kept
}

/// The offer (A): the server's `canCallOff` (the viewer sent "I can't make it today", it is before the meet time, no request
/// exists, the date is confirmed), with the chat open and the clock before the meet time. Never before the chat opens and
/// never from the meet time on; and it never comes back, because a request -- answered or not -- is on the date for good.
func callOffOfferShown(_ date: ActiveDate, now: Date) -> Bool {
    date.canCallOff && date.callOff == nil && (date.coordinateOpen || now >= date.unlockAt) && now < date.meetAt
}

/// The mode the card is in, or nil for no card. `keptByYou` is the requester's client-only move from F to I (persisted per date
/// id); `guideShown` is the "I can't make it today" guide at the thread's foot, which takes the card's place while it is up.
func callOffMode(_ date: ActiveDate, now: Date, keptByYou: Bool, guideShown: Bool) -> CardMode? {
    if guideShown { return nil }
    if let callOff = date.callOff {
        switch (callOff.requestedByYou, callOff.status) {
        // Open requests end at the meet time: nothing is live after it (the server answers 409 `call_off_expired`).
        case (true, .open): return now < callOff.deadline ? .waiting : nil
        case (false, .open): return now < callOff.deadline ? .request : nil
        // Your own I'm here stands: Cancel my date would be refused (409 `checked_in`), so F reads as I.
        case (true, .kept): return keptByYou || date.youHere ? .kept : .declined
        case (false, .kept): return .kept
        }
    }
    return callOffOfferShown(date, now: now) ? .offer : nil
}

/// Whose "I can't make it today" the card follows: the requester's. Yours for A, B and I (and F, which is the requester's own),
/// the other person's for D. Android's `requesterIsYou`.
func callOffRequesterIsYou(_ mode: CardMode?, _ date: ActiveDate) -> Bool {
    switch mode {
    case .request?: return false
    case .declined?, .kept?: return date.callOff?.requestedByYou ?? true
    case .offer?, .waiting?, nil: return true
    }
}

/// Where the card sits in the thread: right after the requester's last "I can't make it today" that went through, or -1 when
/// there is none (the card then follows the whole thread). -1 too when there is no card. Android's `cardAfter`.
func callOffCardAfter(_ items: [ThreadItem], mode: CardMode?, date: ActiveDate) -> Int {
    guard mode != nil else { return -1 }
    let requesterIsYou = callOffRequesterIsYou(mode, date)
    return items.lastIndex { item in
        if case .message(let message) = item {
            return !message.failed && message.reason == .cantMakeIt && message.fromYou == requesterIsYou
        }
        return false
    } ?? -1
}

/// The message Date 07's cancel carries from G: the requester's own "I can't make it today" text, which the other person reads on
/// "had to cancel". The server holds a cancel message to 20 to 300 UTF-16 units once trimmed, and a chat message may be shorter
/// (the chip alone) or longer: a short one falls back to the chip's own words (21 units), a long one is cut where `cappedNote` cuts.
func calloffCancelMessage(_ messages: [ChatMessage]) -> String {
    let own = messages.last { $0.reason == .cantMakeIt && $0.fromYou && !$0.failed }
    let text = cancelNoteTrimmed(own?.body ?? "")
    if text.utf16.count >= cancelNoteMin { return cappedNote(text) }
    return ChatReason.cantMakeIt.label
}

/// The line under J / K's title: the person with a stored I'm here at the Agree keeps it (K), the other sees J.
func calledOffHere(_ outcome: EndedOutcome) -> Bool { outcome.youWereHere }

/// L: the requester's own cancel by the server's expiry. {name} sees Date 07's G / H instead.
/// An expired request with no meet time (the server always sets one) has no L to draw: it takes Date 07's cancel screen.
func isCallOffExpired(_ outcome: EndedOutcome) -> Bool {
    outcome.reason == .cancelled && outcome.endedByYou && outcome.cancelEntry == .calloffExpired && outcome.meetAt != nil
}

/// The `screen_viewed` id of J / K and of L.
func calledOffScreenID(_ outcome: EndedOutcome) -> ProfileScreen? {
    if outcome.reason == .calledOff { return .dateCalledOff }
    if isCallOffExpired(outcome) { return .dateCalloffExpired }
    return nil
}

// MARK: the frames, A to L

/// The States page's and the evidence harness's frame letters, in the ticket's order.
enum CallOffFrames {
    static let letters = ["A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L"]
    static let prefix = "215"
    static func id(_ letter: String) -> String { prefix + letter }
    static let ids: [String] = letters.map { prefix + $0 }
    /// The ids the chat opens on (A to D, F to I), the Date screen (E), the outcome screens (J to L).
    static let chatLetters = ["A", "B", "C", "D", "F", "G", "H", "I"]
    static let outcomeLetters = ["J", "K", "L"]
}

/// The ids the tests read, one place.
extension FitAnchorID {
    static let callOffCard = "calloff:card"
    static let callOffPrimary = "calloff:primary"
    static let callOffSecondary = "calloff:secondary"
    static let callOffError = "calloff:error"
    static let callOffSheetKeep = "calloff:sheet-keep"
    static let callOffSheetConfirm = "calloff:sheet-confirm"
    static let matchAgainCard = "matchagain:card"
    static let matchAgainYes = "matchagain:yes"
    static let matchAgainNo = "matchagain:no"
}

/// The path already shows `dateId`'s outcome screen: J, K and L stay unseen until the CTA, so every later read sees the same end
/// (perhaps with a different `matchAgain`), and none of them may rebuild the route or report the screen again.
func outcomeShowing(_ path: [AppRoute], dateId: String) -> Bool {
    if case .dateEnded(let outcome, _)? = path.last { return outcome.dateId == dateId }
    return false
}
