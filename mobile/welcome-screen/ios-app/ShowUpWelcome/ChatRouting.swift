// ChatRouting.swift
// ShowUp · where the Date screen's chat entry points lead, and what the app reports on the way (SHOWUP-194)
//
// Plain functions and one small reporter, so the app only wires them: which screen `Open chat` and `Read &
// reply` open, the entry each is, where an ended date goes, and the three screen views and two tutorial
// events no model owns. Android's `ChatRouting.kt`.

import Foundation

/// The tutorial until `Open the chat` has been tapped once for this date, then the chat itself.
func chatRoute(_ date: ActiveDate, entry: ChatEntry) -> AppRoute {
    date.chatTutorialSeen ? .chat(entry) : .chatTutorial
}

/// Which button opened the chat. The Date screen shows `Open chat` (B) or `Read & reply` (C), never both: C
/// is B with an unread message, so the waiting message says which it was. The match's change request card (Date 05 E)
/// is read-and-answer too, so its `Open chat` is `read_reply`. The other person's "{name} is here" card (Date 03 N,
/// `arrival` as `DateUi.arrival` has it) says `Open chat` whatever else waits.
func chatEntryFor(_ date: ActiveDate, arrival: Date?) -> ChatEntry {
    arrival == nil && (date.unread != nil || date.changeRequest != nil) ? .readReply : .openChat
}

/// F, G, H, J, K or L, with everything they draw. The outcome's own photo first: at the next launch no date is held, and
/// `photoURL` -- the held date's -- is nil, so H drew an initial (the SHOWUP-194 review).
func outcomeRoute(_ outcome: EndedOutcome, photoURL: URL?) -> AppRoute {
    .dateEnded(outcome, photoURL: outcome.photoUrl ?? photoURL)
}

/// The `screen_viewed` id of an outcome screen: Date 11's J / K or L, a cancel by you is F, a cancel by the other person is G / H.
/// Date 02's `date_ended_in_chat` is retired with End the date in the chat (SHOWUP-215) and is never returned.
/// Nil for any other reason (an old end in the chat, Date 06's ends): those have no screen of this family.
func outcomeScreen(_ outcome: EndedOutcome) -> ProfileScreen? {
    if let calledOff = calledOffScreenID(outcome) { return calledOff }
    guard outcome.reason == .cancelled else { return nil }
    return outcome.endedByYou ? .dateCancelledByYou : .datePartnerCancelled
}

/// Where the person was when the Date screen's read found an end, for the `referrer_screen_id` of G, H and Date 08 (R7):
/// the chat (or its tutorial) when it is on the stack over the Date screen, nil when the Date screen itself was on top.
/// The Date model reads again on every return to the foreground, even with the chat pushed over it, so on that return
/// its read and the chat's own race for the same end; read from the stack, either one reports where the person really
/// was. Not Android's `onTop` guard: SwiftUI's `onChange` does not fire again when the chat pops, so an end held back
/// here would be lost.
func endFoundFrom(_ path: [AppRoute]) -> ProfileScreen? {
    for route in path.reversed() {
        switch route {
        case .chat: return ProfileScreen.dateChat
        case .chatTutorial: return ProfileScreen.dateChatTutorial
        default: continue
        }
    }
    return nil
}

/// Whether the date is still read every 15 s with `top` over the Date screen, so its end shows live there too (SHOWUP-218,
/// 219): under nothing, the tutorial and the time picker. The chat has its own poll; an outcome has nothing left to read.
func pollsDateUnder(_ top: AppRoute?) -> Bool {
    switch top {
    case nil, .chatTutorial?, .changePicker?, .dateProfile?: return true
    default: return false
    }
}

/// The events the app reports for the chat's destinations: `screen_viewed` for the tutorial, the chat (B and
/// C to E are one screen, one view per open) and the outcome (G and H are one); the tutorial's
/// `chat_tutorial_shown` and `chat_tutorial_acknowledged`, the second carrying how long it was read.
@MainActor
final class ChatHostEvents {
    private let analytics: (any AnalyticsTracking)?
    private let clock: () -> Date
    private var tutorialAt: Date?

    init(analytics: (any AnalyticsTracking)?, clock: @escaping () -> Date = { Date() }) {
        self.analytics = analytics
        self.clock = clock
    }

    /// The tutorial is on screen, over the Date screen.
    func tutorialShown(_ date: ActiveDate) {
        tutorialAt = clock()
        analytics?.report(ProfileAnalytics.screenViewed(.dateChatTutorial, referrer: .dateScreen))
        analytics?.report(ChatAnalytics.chatTutorialShown(dateId: date.id))
    }

    /// `Open the chat`.
    func tutorialAcknowledged(_ date: ActiveDate) {
        let now = clock()
        let seconds = max(0, Int(now.timeIntervalSince(tutorialAt ?? now)))
        analytics?.report(ChatAnalytics.chatTutorialAcknowledged(dateId: date.id, readTimeS: seconds))
    }

    /// The chat is shown, from the Date screen or the tutorial.
    func chatShown(referrer: ProfileScreen) {
        analytics?.report(ProfileAnalytics.screenViewed(.dateChat, referrer: referrer))
    }

    /// An outcome is shown, from the chat or the Date screen, one view per showing: Date 07's F (`date_cancelled_by_you`) or
    /// G / H (`date_partner_cancelled`), or Date 11's J / K (`date_called_off`) or L (`date_calloff_expired`).
    func outcomeShown(referrer: ProfileScreen, outcome: EndedOutcome) {
        guard let screen = outcomeScreen(outcome) else { return }
        analytics?.report(ProfileAnalytics.screenViewed(screen, referrer: referrer))
    }

    /// Date 08 is shown, one view per showing. `referrer` is where the person was; nil on a launch, when nothing led
    /// there. Proceed to review reports nothing, and `date_ended` is the server's, never the match's phone.
    func partnerEndedShown(_ screen: PartnerScreen, referrer: ProfileScreen?) {
        analytics?.report(ProfileAnalytics.screenViewed(partnerEndedScreenID(screen), referrer: referrer))
    }
}
