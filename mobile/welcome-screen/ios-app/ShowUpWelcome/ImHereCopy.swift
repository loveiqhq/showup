// ImHereCopy.swift
// ShowUp · I'm here's strings, exactly the ticket's (SHOWUP-211, Date 03). Android's `ImHereCopy.kt`, string for string.
//
// Every template is the ticket's *Copy — final strings*, character for character, with its placeholders kept as the
// ticket writes them (`{name}`, `{place}`, `{meet − 10}`, `{meet + 30}`, `{time}`) so a test can compare the two
// directly. The one change is the one the ticket asks for: typographic apostrophes (’). `{name}` is repeated, never a
// pronoun (8 Dec 2026), and the UI says I’m here, never "check-in" (that is the 48 h Check-In).
//
// `ImHereCopyTests` reads the ticket and checks both directions.

import Foundation

enum ImHereCopy {
    // MARK: A–C · the I'm here bar
    static let barTitle = "Your date with {name}"
    static let barLine = "Tap at your meeting point — from {meet − 10} to {meet + 30}."
    static let imHere = "I’m here"
    /// B: the disabled button before the window.
    static let barBefore = "From {meet − 10}"
    /// C: after + 30, not tapped.
    static let barClosed = "The I’m here window has closed. If {name} is with you, scan {name}’s code."
    static let scanCode = "Scan {name}’s code"

    // MARK: C · after + 30, not tapped (addendum 2, 2 Jan 2027): either person shows, the other scans. `barClosed` stays
    // the card's line.
    static let barClosedBothWays = "The I’m here window has closed. With {name}? One of you shows a code, the other scans it."
    static let showMyCode = "Show my code"
    /// Under `qrFallbackTitle`, with no I’m here of your own.
    static let qrClosedBody = "The I’m here window has closed, but a scan still works. When {name} scans this, you’re both confirmed."

    // MARK: D · checking
    static let locatingTitle = "Checking your location…"
    static let locatingBody = "Stay at your meeting point, {place}. This takes a few seconds."
    static let cancel = "Cancel"

    // MARK: E · no fix
    static let noFixTitle = "We couldn’t find your location"
    static let noFixBody = "Check your signal, then try again."
    static let tryAgain = "Try again"
    static let showCodeInstead = "Show your code instead"
    static let notNow = "Not now"

    // MARK: F · not saved
    static let notSavedTitle = "Couldn’t save your I’m here"
    static let notSavedBody = "Check your connection and try again."

    // MARK: G · too far (no distance, ever: 6 Dec 2026)
    static let tooFarTitle = "You’re too far away from the meeting point"
    static let tooFarBody = "Move closer to {place} and try again."

    // MARK: A · precise location is off (Date 03 addendum 1, 13 Dec 2026; the addendum comment, not the ticket's section)
    static let approxTitle = "Precise location is off"
    static let approxBody = "I’m here needs your precise location to check you’re at {place}. Turn it on for Show Up, or show your code instead."
    static let openSettings = "Open settings"

    // MARK: H · your code, first to tap
    static let confirmed = "Confirmed"
    static let qrFirstTitle = "You’re here"
    static let qrFirstBody = "We’ve let {name} know. When {name} arrives, let {name} scan this."
    static let qrNote = "Only works for this date, tonight."
    static let done = "Done"
    static let confirmInstead = "Confirm {name} is here instead"

    // MARK: I · show your code instead
    static let qrFallbackTitle = "Show {name} your code"
    static let qrFallbackBody = "Your location couldn’t confirm you. When {name} scans this, you’re both confirmed."

    // MARK: L · from the bar's "{name} is here"
    static let qrArrivedTitle = "Let {name} scan your code"
    static let qrArrivedBody = "When {name} scans this, you’re both confirmed."

    // MARK: J · the guard
    static let guardTitle = "Confirm {name} is here?"
    static let guardBody = "This confirms {name} came. It can’t be undone."
    static let notYet = "Not yet"
    static let guardYes = "Yes, {name} is here"

    // MARK: K / M · the date status bar
    /// K's line (the title is `barTitle`).
    static let statusWaitingLine = "Is {name} with you? Tap {name} is here."
    static let partnerIsHere = "{name} is here"
    static let endDate = "End date"
    /// M's line.
    static let statusBothLine = "Tap End date when your date is finished."

    // MARK: N · the other person's card
    static let cardPill = "Is here"
    static let cardTime = "is here · {time}"
    static let cardBody = "{name} is here at your meeting point."
    static let openChat = "Open chat"

    // MARK: O / P · the scanner
    /// The scanner's title is `scanCode`.
    static let scannerHint = "Point your camera at the code on {name}’s phone."
    static let scanError = "That code didn’t work. Make sure it’s {name}’s code for tonight, then try again."

    // MARK: Q · both here
    static let bothTitle = "You’re both here"
    static let bothBody = "Enjoy your date with {name}."
    static let iceBreaker = "Your ice breaker"
    static let iceBreakerOther = "{name} gets a different one."
    static let letsGo = "Let’s go"

    // MARK: the Report entry (built here, wired by Date 06)
    static let firstTitle = "Tap I’m here first."
    static let firstBody = "So we know you made it to the meeting point."
    /// Outside the window.
    static let firstBodyClosed = "I’m here opens at {meet − 10}."

    /// The italic run of each headline the reference wraps in `<em>` -- a plain `<em>` in an `h3`, so italic and no
    /// orange wash (the h3s are not `.su-underlined`): always the headline's end, so a screen styles it without
    /// re-typing a word. `ImHereCopyTests` checks each is the suffix of its title.
    static let emphasis: [String: String] = [
        qrFirstTitle: "here",
        qrFallbackTitle: "your code",
        qrArrivedTitle: "scan your code",
        bothTitle: "both here",
    ]

    /// The addendum's own strings, tested against `03-addendum-1-comment.md`. Kept out of `all`: that list is the ticket's
    /// copy section, held to it in both directions by `ImHereCopyTests` and `verify-im-here.py`, and the section does not
    /// carry the addendum.
    static let addendum: [String] = [approxTitle, approxBody, openSettings]

    /// Addendum 2's, checked against `2027-01-02-copy-and-addendum-2.md` the same way.
    static let addendum2: [String] = [barClosedBothWays, showMyCode, qrClosedBody]

    /// Every template, for the tests and the checker: no string a screen shows lives outside this list.
    static let all: [String] = [
        barTitle, barLine, imHere, barBefore, barClosed, scanCode,
        locatingTitle, locatingBody, cancel,
        noFixTitle, noFixBody, tryAgain, showCodeInstead, notNow,
        notSavedTitle, notSavedBody,
        tooFarTitle, tooFarBody,
        confirmed, qrFirstTitle, qrFirstBody, qrNote, done, confirmInstead,
        qrFallbackTitle, qrFallbackBody,
        qrArrivedTitle, qrArrivedBody,
        guardTitle, guardBody, notYet, guardYes,
        statusWaitingLine, partnerIsHere, endDate, statusBothLine,
        cardPill, cardTime, cardBody, openChat,
        scannerHint, scanError,
        bothTitle, bothBody, iceBreaker, iceBreakerOther, letsGo,
        firstTitle, firstBody, firstBodyClosed,
    ]

    // MARK: filling the placeholders
    //
    // Android's `barLine`, `barBefore`, `firstBodyClosed` and `cardTime` are `...Text` here: Kotlin tells the constant
    // (`BAR_LINE`) and the filler apart by case, and Swift's names for both would be the same word.

    static let name = "{name}"
    static let place = "{place}"
    static let opens = "{meet − 10}"
    static let closes = "{meet + 30}"
    static let time = "{time}"

    /// `template` with every `{name}` replaced: the live first name, repeated wherever the ticket repeats it.
    static func named(_ template: String, _ name: String) -> String {
        template.replacingOccurrences(of: ImHereCopy.name, with: name)
    }

    /// `Tap at your meeting point — from 18:50 to 19:30.` -- times from `imHereClock`.
    static func barLineText(opens: String, closes: String) -> String {
        barLine.replacingOccurrences(of: ImHereCopy.opens, with: opens)
            .replacingOccurrences(of: ImHereCopy.closes, with: closes)
    }

    /// `From 18:50`.
    static func barBeforeText(_ opens: String) -> String { barBefore.replacingOccurrences(of: ImHereCopy.opens, with: opens) }

    /// `I’m here opens at 18:50.`
    static func firstBodyClosedText(_ opens: String) -> String {
        firstBodyClosed.replacingOccurrences(of: ImHereCopy.opens, with: opens)
    }

    /// D and G name the meeting point.
    static func placed(_ template: String, _ place: String) -> String {
        template.replacingOccurrences(of: ImHereCopy.place, with: place)
    }

    /// `is here · 18:52`.
    static func cardTimeText(_ time: String) -> String { cardTime.replacingOccurrences(of: ImHereCopy.time, with: time) }
}
