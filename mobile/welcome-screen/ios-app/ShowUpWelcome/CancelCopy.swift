// CancelCopy.swift
// ShowUp · Date 07's strings, exactly the ticket's (SHOWUP-214, `07-cancel-my-date.md`). Android's `CancelCopy.kt`.
//
// A template is a function of the match's first name, which is always the live value. The runs the reference draws as
// `<strong>` / `<em>` are split into `Run`s so a screen styles them without re-typing a word; `plain` is the string with
// the marks removed, which the tests compare with the ticket. No pronouns anywhere (10 Dec 2026). The apostrophes are
// the ticket's own and are not normalised.
//
// EVERY literal of the sheet and of F, G and H lives in this file, in the ticket's order: `audit/verify-cancel.py`
// reads this file's literals as one stream and looks the ticket's strings up in it, so a sentence drawn in pieces
// (a bold run is its own constant) must have its pieces next to each other here.

import Foundation

/// How a run of copy is drawn.
enum RunStyle: Equatable, Sendable { case plain, bold }

/// One styled stretch of a string.
struct Run: Equatable, Sendable {
    let text: String
    var style: RunStyle = .plain
}

private func plainRun(_ text: String) -> Run { Run(text: text) }
private func boldRun(_ text: String) -> Run { Run(text: text, style: .bold) }

/// The string a list of runs reads as.
func plain(_ runs: [Run]) -> String { runs.map(\.text).joined() }

/// `(text, bold)` pairs for `PrettyText`, for copy whose only mark is `<strong>` (the outcome rows).
func boldPairs(_ runs: [Run]) -> [(String, Bool)] { runs.map { ($0.text, $0.style == .bold) } }

enum CancelCopy {
    // ① The portrait
    static func counting(_ name: String) -> String { "\(name) is counting on you." }

    // ② Title and body. One italic run in the title, with the orange wash.
    static let titleLead = "Cancel "
    static let titleItalic = "your date?"
    /// ① The pill's `{day}` for an evening date today, as the ticket's example `Tonight · 19:00 · Cafe Krone` has it.
    static let tonight = "Tonight"
    static func body(_ name: String) -> [Run] {
        [
            // The reference sets "you" in <em>; plain here, as CLAUDE.md never uses Manrope italics (Esma, 21 Dec 2026).
            plainRun("\(name) cleared the evening and is looking forward to meeting you. Cancelling lands on \(name)'s side of the screen."),
        ]
    }

    // ③ The three reasons, in order.
    static func reasons(_ name: String) -> [[Run]] {
        [
            [plainRun("Almost every date leaves you "), boldRun("glad you went"), plainRun(". The hard part is only the front door.")],
            [plainRun("\(name) chose you out of everyone. That's rare — showing up honours it.")],
            [plainRun("You'll go to sleep "), boldRun("proud you stayed real"), plainRun(" and kept your word.")],
        ]
    }

    // ④ ⑤ The solution box
    static func solutionTitle(_ name: String) -> String { "Sometimes life happens — find a solution with \(name)!" }
    static func solutionBody(_ name: String) -> String {
        "Would a later time work? Request it — if \(name) agrees, your date goes ahead."
    }
    static let changeTime = "Change meet time"
    static func talkFirst(_ name: String) -> String { "Talk to \(name) first — if you both agree, it won't count for either of you." }
    static func message(_ name: String) -> String { "Message \(name)" }

    // ⑥ What it counts
    static let counts = "Counts as one of your last 5 dates, not confirmed."

    // ⑦ The message
    static func noteLabel(_ name: String) -> String { "Tell \(name) why" }
    static func noteHelper(_ name: String) -> String {
        "Required, at least 20 characters. \(name) sees this message with your cancellation."
    }
    static func notePlaceholder(_ name: String) -> String { "Explain why and say sorry to \(name)…" }
    static func counter(_ count: Int) -> String { "\(count)/300" }

    // ⑧ ⑨ The choices
    static let keep = "Keep my date"
    static let confirm = "Cancel my date"
    static func warning(_ name: String) -> String {
        "This can't be undone — your date is off and you and \(name) won't see each other in Search again."
    }

    // ⑩ E
    static let cancelFailed = "Couldn't cancel the date. Check your connection and try again."

    // ⑪ F · you cancelled
    static let fTitleLead = "Date "
    static let fTitleItalic = "cancelled"
    static func fBody(_ name: String) -> String { "We've let \(name) know and shown \(name) your message." }
    static let rowNotConfirmed: [Run] = [plainRun("Counts as "), boldRun("1 of your last 5 dates, not confirmed.")]
    static func rowNeverAgain(_ name: String) -> [Run] { [plainRun("You and \(name) won't see each other in Search again.")] }
    static let rowSearchOpen: [Run] = [boldRun("Search is open again.")]
    static let cta = "Find your next date"

    // ⑫ G / H · {name} had to cancel
    static func gTitleLead(_ name: String) -> String { "\(name) " }
    static let gTitleItalic = "had to cancel"
    static let gBody = "You made room in your day and were ready to show up."
    static let hBody = "You were already at the meeting point."
    static func quoteLabel(_ name: String) -> String { "\(name)'s message" }
    static func quote(_ message: String) -> String { "“\(message)”" }
    static let rowDoesntCount: [Run] = [boldRun("This date doesn't count for you.")]
    static let rowConfirmed: [Run] = [plainRun("Your I'm here stays — "), boldRun("this date counts as confirmed for you.")]
}
