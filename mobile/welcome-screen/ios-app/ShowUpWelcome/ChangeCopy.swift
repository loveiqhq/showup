// ChangeCopy.swift
// ShowUp · every string Date 05 draws, the ticket's "Copy -- final strings" (SHOWUP-196, updated by SHOWUP-221)
//
// One home, so `audit/verify-change.py` quotes the ticket against one file per platform. Android's
// `ChangeCopy.kt`, string for string.

import Foundation

enum ChangeCopy {
    // A · time picker
    static let timeTitle = "Suggest a new time"
    static let timeCurrent = "Your current meet time: "
    static func timeChoose(name: String, latest: String) -> String {
        "Choose a time within \(name)'s availability. Latest possible meet time: \(latest)."
    }
    static let pickTime = "Pick a time"
    static func agreeBy(name: String, deadline: String, time: String) -> String {
        "\(name) has to agree by \(deadline), so you both still arrive on time. If not, \(time) stays."
    }
    static func suggest(_ value: String) -> String { "Suggest \(value)" }
    static let cancel = "Cancel"

    /// The binding note, one bold sentence.
    static func binding(time: String, name: String, deadline: String) -> String {
        "\(time) stays unless \(name) agrees by \(deadline)."
    }

    // The suggestion got no server OK
    static let sendFailed = "Couldn't send your suggestion. Check your connection and try again."

    // C · F · H · L · the suggestion card in the thread, and the system lines the server's facts turn into
    static let cardYou = "You suggested"
    static func cardThey(_ name: String) -> String { "\(name) suggested" }
    static let cardTime = "Meet time"
    static let cardPlace = "Meeting place"
    static func waitingFor(_ name: String) -> String { "Waiting for \(name)" }
    static let agreed = "Agreed"
    static func agreedAt(_ time: String) -> String { "Agreed · \(time)" }
    static let replaced = "Replaced by a new suggestion"
    static func expired(_ deadline: String) -> String { "Expired · not agreed by \(deadline)" }
    static func answerBy(_ deadline: String) -> String { "Answer by \(deadline)" }
    static let untilYouAgree = "Until you agree, "
    static func untilBinding(_ time: String) -> String { "\(time) stays." }
    static let suggestAnother = "Suggest another"
    static let iAgree = "I agree"
    static let keep = "Keep the original"
    static let keptYou = "You kept the original"
    static func keptThey(_ name: String) -> String { "\(name) kept the original" }
    static let retired = "No longer possible"
    static let agreeFailed = "Couldn't agree. Check your connection and try again."
    static func systemTime(_ time: String) -> String { "Meet time is now \(time)" }
    static func systemExpired(deadline: String, time: String) -> String {
        "No answer by \(deadline) \u{2014} \(time) stays."
    }
    static func systemKeptYou(_ time: String) -> String { "You kept \(time)." }
    static func systemKeptThey(name: String, time: String) -> String { "\(name) kept \(time)." }
    static func systemOpened(_ opensAt: String, name: String) -> String {
        "Messaging opened at \(opensAt) \u{2014} answer \(name)'s suggestion here or on the main screen."
    }
    static func systemRetired(_ place: String) -> String { "Place changes are no longer possible, so \(place) stays." }

    // D · G · E · J · the Date screen's purple card and the hoisted request card
    static func waitingToAgree(_ name: String) -> String { "Waiting for \(name) to agree" }
    static let youSuggested = "You suggested"
    static let changed = "Changed"
    static let changedWas = " \u{00B7} was "
    static let requestTag = "Change request"
    static func needsAnswer(_ time: String) -> String { "needs your answer \u{00B7} \(time)" }
    static func messagingOpens(_ time: String) -> String { "Messaging opens at \(time)" }
}
