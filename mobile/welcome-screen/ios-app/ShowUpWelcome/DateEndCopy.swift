// DateEndCopy.swift
// ShowUp · Date 06's strings, exactly the ticket's (SHOWUP-213, the 9 Dec 2026 rebuild + the 14 Dec rule). Android's
// `DateEndCopy.kt`.
//
// Templated strings are functions of the match's first name (or a clock time where the ticket says `{meet}` /
// `{meet + 10}`). The apostrophes are the ticket's own, straight in some strings and typographic in others; they are
// not normalised. `audit/verify-end.py` compares these with the ticket. The bold runs the reference draws (`<b>`,
// `<strong>`) are split into pieces so a screen can style them without re-typing a word.
//
// K (`Tap I'm here first`) is Date 03's `ImHereFirstSheet` and its strings live in `ImHereCopy`; they are not repeated
// here. No pronouns: every `{name}` is the live first name.

import Foundation

enum DateEndCopy {

    // A: the date status bar before the meet time (the bar is Date 03's, `DateStatusBar`; its own three strings are in
    // `ImHereCopy`). Locked: disabled, a clock icon, the agreed meet time.
    static func endFrom(_ meet: String) -> String { "From \(meet)" }

    /// From the meet time the bar's button reads this (it is `ImHereCopy.endDate`) and, until flow 10, C / D's CTA.
    static let endDate = "End date"

    // B: Did you meet {name}?
    static func bTitle(_ name: String) -> String { "Did you meet \(name)?" }
    static let bYes = "Yes, we met"
    static let bYesSub = "End the date, then a short review."
    static let bNo = "No, we didn't meet"
    static func bNoSub(_ name: String) -> String { "\(name) isn't here, or you couldn't find each other." }
    static let cancel = "Cancel"

    // C / D: Thanks for showing up
    static let cTitle = "Thanks for showing up"
    static func cBody1(_ name: String) -> String { "You are wonderful for showing up to \(name)." }
    static let cBody2 = "We hope you had a great time together."
    static let cStep1 = "Please review your date now."
    static let cStep2 = "Search for new dates resumes after the review."
    static let cCta = "End date and review"

    // What happens next
    static let whatNext = "What happens next"

    // E / F: Not here yet?
    static let back = "Back"
    static let guideTitle = "Not here yet?"
    static let guideA = "Give it "
    static let guideBold1 = "10 minutes"
    static let guideB = " and "
    static func guideBold2(_ name: String) -> String { "message \(name)" }
    static let guideC = " — a quick “on my way?” clears up most late arrivals."
    static func message(_ name: String) -> String { "Message \(name)" }
    static func endLocked(_ time: String) -> String { "You can end the date from \(time)" }
    static let endOpen = "It’s been 10+ minutes — end date"

    // G: Thanks for waiting
    static let gTitle = "Thanks for waiting"
    static func gBodyA(_ name: String) -> String { "You gave \(name) time. " }
    static let gBodyBold = "This date counts as confirmed for you."
    static let gStep1 = "Your I’m here stays — nothing changes that."
    static let gStep2 = "Search is open again — no review needed."
    static let gCta = "End date"

    // I / J: Report a problem
    static let reportCardTitle = "Report a problem"
    static let reportCardLine = "If you feel unsafe or uncomfortable, let us know."
    static let hTitle = "Report a problem"
    static let hLine = "Everything here is confidential. We've got you."
    static let noShowTitle = "My date isn't showing up"
    static func noShowSub(_ name: String) -> String { "\(name) isn't here yet — here's what to do and how the wait works." }
    static let uncomfortableTitle = "I don't feel comfortable"
    static let uncomfortableSub = "If you don't feel comfortable in the situation - head out now. That's ok!"

    // L: I don't feel comfortable
    static let lTitle = "We're sorry to hear that."
    static let lBodyA = "You don't have to explain a thing — "
    static let lBodyBold = "you're free to head out now."
    static let lStep1 = "Head out whenever you're ready — no need to say goodbye."
    static let lStep2 = "Review your date next. What you tell us stays confidential."
    static let headOut = "Head out now"
    static let stay = "Stay for now"

    // H: the end failed
    static let endFailed = "Couldn't end the date. Check your connection and try again."
}
