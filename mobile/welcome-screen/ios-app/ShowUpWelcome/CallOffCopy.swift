// CallOffCopy.swift
// ShowUp · Date 11's strings, exactly the ticket's (SHOWUP-215, `11-call-it-off-together.md`, "Copy — final strings").
// Android's `CallOffCopy.kt`.
//
// A template is a function of the other person's first name -- always the live value -- and of `{meet}`, the latest AGREED
// meet time, already in the device's clock. A sentence with a bold run is split into `Run`s so a screen styles them without
// re-typing a word. No pronouns anywhere. The apostrophes, the em dashes and G's curly quotes are the ticket's own and are not
// normalised. E's strings are the Date screen's (`DateCopy.callOff*`, built in SHOWUP-212): the ticket's E copy is those.
//
// EVERY literal of A, B, D, F, G, H, I, J, K and L lives in this file, in the ticket's order: `audit/verify-call-off.py`
// reads this file's literals as one stream and looks the ticket's strings up in it.

import Foundation

enum CallOffCopy {
    private static func plain(_ text: String) -> Run { Run(text: text) }
    private static func bold(_ text: String) -> Run { Run(text: text, style: .bold) }

    // MARK: A · Offer
    static let offerHead = "Not meeting today?"
    static func offerBody(_ name: String, meet: String) -> [Run] {
        [plain("Call it off together — if \(name) agrees, it won't count for either of you, and "), bold("this chat closes"),
         plain(". No answer by \(meet) counts as your cancel.")]
    }
    static let offerButton = "Call it off together"

    // MARK: B · Waiting
    static let waitingHead = "You asked to call it off together"
    static func waitingBody(_ name: String, meet: String) -> [Run] {
        [plain("Waiting for \(name). Once \(name) agrees, "), bold("this chat closes"),
         plain(". No answer by \(meet) counts as your cancel.")]
    }

    // MARK: D · Request in the chat
    static func receivedHead(_ name: String) -> String { "\(name) asks to call it off together" }
    static func receivedBody(_ name: String, meet: String) -> [Run] {
        [plain("If you agree, it won't count for either of you, and "), bold("this chat closes"),
         plain(". No answer by \(meet) counts as \(name)'s cancel.")]
    }
    static let keepTheDate = "Keep the date"
    static let agree = "Agree"

    // MARK: F · Declined
    static func declinedHead(_ name: String) -> String { "\(name) wants to keep the date" }
    static func declinedBody(meet: String) -> String {
        "The date stays at \(meet). If you still can't make it, you can cancel your date."
    }
    static let cancelMyDate = "Cancel my date"

    // MARK: G · Confirm
    static let confirmTitleLead = "Cancel "
    static let confirmTitleItalic = "your date?"
    static func confirmBody(_ name: String) -> String {
        "\(name) wants to keep the date. If you cancel now, \(name) sees your “I can't make it today” message."
    }
    static let confirmCounts = "Counts as one of your last 5 dates, not confirmed."
    static let keepMyDate = "Keep my date"
    static let confirmCancel = "Cancel my date"
    static func confirmWarning(_ name: String) -> String {
        "This can't be undone — your date is off and you and \(name) won't see each other in Search again."
    }

    // MARK: H · Failed
    static let cancelFailed = "Couldn't cancel the date. Check your connection and try again."

    // MARK: I · Kept
    static func kept(meet: String) -> String { "You kept the date — \(meet) stays." }

    // MARK: J / K · Called off together
    static let doneTitleLead = "You called it off "
    static let doneTitleItalic = "together"
    static func doneBody(_ name: String) -> String { "Your chat with \(name) is closed." }
    static let rowDoesntCountEither: [Run] = [bold("This date doesn't count for either of you.")]
    static let rowYourHereStays: [Run] = [plain("Your I'm here stays — "), bold("this date counts as confirmed for you.")]
    static let rowSearchOpen: [Run] = [bold("Search is open again.")]
    static func matchAgainQuestion(_ name: String) -> String { "Are you open to matching with \(name) again in the future?" }
    static let yes = "Yes"
    static let no = "No"
    static func matchAgainPrivate(_ name: String) -> String {
        "\(name) won't see your answer. You'll only match again if you both say yes."
    }
    static let cta = "Find your next date"

    // MARK: L · No answer
    static let expiredTitleLead = "No answer from "
    static func expiredBody(_ name: String, meet: String) -> String {
        "\(name) didn't answer by \(meet), so the date counts as your cancel."
    }
    static let rowNotConfirmed: [Run] = [plain("Counts as "), bold("1 of your last 5 dates, not confirmed.")]
    static func rowNeverAgain(_ name: String) -> [Run] { [plain("You and \(name) won't see each other in Search again.")] }
}
