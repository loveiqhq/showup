// PartnerEndedCopy.swift
// ShowUp · the strings of Date 08 (SHOWUP-217), Date 09 (SHOWUP-218) and Date 12 (SHOWUP-219), exactly each ticket's
// `## Copy`. Android's `PartnerEndedCopy.kt`.
//
// A template is a function of the other person's first name, the live value. The apostrophes are the ticket's own,
// straight, and are not normalised. A headline is a list of parts, the `true` one italic with the orange wash. The runs the
// reference draws as `<strong>` are split into `Run`s so the screen styles them without re-typing a word. The literals sit
// in the ticket's order, so a verifier reading them in file order reads the ticket's sentences. Rows the shared frames take
// from Date 07 (`notConfirmed`, `searchOpen`, `confirmed`, `doesntCount`) are `ProofRows`'.

import Foundation

private func partnerPlain(_ text: String) -> Run { Run(text: text) }
private func partnerBold(_ text: String) -> Run { Run(text: text, style: .bold) }

enum PartnerEndedCopy {
    /// C, D and E's CTA once flow 10 ships.
    static let cta = "Proceed to review"

    /// Every CTA until flow 10 ships, and A and B's always.
    static let ctaSearch = "Find your next date"

    // Frame A: {name} ended the date, you never tapped I'm here
    static func aTitle(_ name: String) -> [(String, Bool)] { [("\(name) ", false), ("ended", true), (" the date", false)] }
    static let aBody = "You didn't tap I'm here, so this date counts as not confirmed."

    // Frame B: you didn't find each other
    static func bTitle(_ name: String) -> [(String, Bool)] {
        [("\(name) ended the date — you ", false), ("didn't find each other", true)]
    }
    static let bBody = "You were both at the meeting point."

    // Frame C: {name} ended the date, stating you both have met
    static func cTitle(_ name: String) -> [(String, Bool)] {
        [("\(name) ended the date, stating ", false), ("you both have met", true)]
    }
    static let cBody = "Your date counts as confirmed — thank you for showing up."

    // Frame D: {name} confirmed you were there
    static func dTitle(_ name: String) -> [(String, Bool)] { [("\(name) confirmed ", false), ("you were there", true)] }
    static func dBody(_ name: String) -> String {
        "\(name) ended the date. Your date counts as confirmed — thank you for showing up."
    }

    /// C and D's two review rows, replaced by `Search is open again.` until flow 10 ships.
    static let rowReview: [Run] = [partnerBold("Head into the review"), partnerPlain(" and tell us how it went — it takes a minute.")]
    static let rowAfterReview: [Run] = [partnerPlain("Once the review is done, you're free to "),
                                        partnerBold("search for your next date.")]

    // Frame E: {name} didn't feel comfortable
    static func eTitle(_ name: String) -> [(String, Bool)] {
        [("\(name) ", false), ("didn't feel comfortable", true), (" and ended the date.", false)]
    }
    static func eBody(_ name: String) -> String { "The date is now closed. You and \(name) won't match again." }
    static let eRowRespect: [Run] = [
        partnerBold("Respect is non-negotiable"), partnerPlain(" at Show Up. Behaviour that leaves someone feeling "),
        partnerBold("uncomfortable"), partnerPlain(" is not accepted here.")]
    static let eRowOneSide: [Run] = [
        partnerPlain("So far we only have "), partnerBold("one side of the story."), partnerPlain(" In the next step, tell us "),
        partnerBold("what happened from your point of view.")]
    static let eRowReviewEvery: [Run] = [
        partnerPlain("We "), partnerBold("review every report"), partnerPlain(" and "), partnerBold("act on it where it's needed.")]

    // Date 09 (SHOWUP-218), one title and body for its five cases, and Date 12 (SHOWUP-219)
    static let closedTitle: [(String, Bool)] = [("Your date has ", false), ("ended.", true)]

    /// `time` is the meet time already formatted for the device's clock (see `meetClock`); an older server sends none, and the
    /// parenthesis goes with it.
    static func timedOutBody(_ name: String, time: String?) -> String {
        if let time { return "We closed your date with \(name) automatically, 2 hours after the meet time (\(time))." }
        return "We closed your date with \(name) automatically, 2 hours after the meet time."
    }

    static func rowMet(_ name: String) -> [Run] { [partnerPlain("You and \(name) met. "), partnerBold("Tell us how your time together was.")] }
    static let rowBoth: [Run] = [partnerPlain("You both tapped I'm here. "), partnerBold("Tell us in the review whether you met.")]
    static func rowDidYouMeet(_ name: String) -> [Run] {
        [partnerPlain("Did you meet \(name)? "), partnerBold("Tell us in the review"),
         partnerPlain(" — if you did, \(name)'s date counts as confirmed too.")]
    }
    static func rowOther(_ name: String) -> [Run] {
        [partnerPlain("You didn't tap I'm here, so "), partnerBold("this date counts as not confirmed"),
         partnerPlain(" — unless \(name) confirms in the review that you met.")]
    }
    static let rowNobody: [Run] = [partnerPlain("You didn't tap I'm here, so "), partnerBold("this date counts as not confirmed.")]

    // Date 12: {name}'s account is gone. Never says why (blocked or deleted).
    static let goneOffTitle: [(String, Bool)] = [("Your date is ", false), ("off.", true)]
    static func goneOffBody(_ name: String) -> String {
        "We're sorry to tell you that \(name)'s account is no longer active, so we had to cancel your date."
    }
    static func goneBody(_ name: String) -> String {
        "We're sorry to tell you that \(name)'s account is no longer active, so we had to close your date."
    }
}
