// ReviewCopyAndCaseTests.swift
// ShowUp · the copy constants, the no-pronoun rule and `whatHappensCase` (SHOWUP-203). Android's `ReviewCopyAndCaseTest.kt`,
// case for case.
//
// A checker reads the strings from the ticket; this pins the rule and the key strings.

import XCTest
@testable import ShowUpWelcome

final class ReviewCopyAndCaseTests: XCTestCase {

    private var all: [String] { ReviewCopy.allStrings(name: "Leonie", place: "Cafe Krone", time: "19:00") }

    func testNoStringHoldsAPronoun() throws {
        let banned = try NSRegularExpression(pattern: "\\b(she|he|her|hers|his|him)\\b", options: [.caseInsensitive])
        for s in all {
            let range = NSRange(s.startIndex..., in: s)
            XCTAssertNil(banned.firstMatch(in: s, options: [], range: range), "pronoun in: \(s)")
        }
    }

    func testTheCharmsAreThe16OfSection51InOrder() {
        XCTAssertEqual(ReviewCopy.charmIds, [
            "spark", "butterflies", "greenflag", "laugh", "listener", "vibes", "safe", "curious",
            "easytalk", "seen", "connection", "kind", "energy", "easygoing", "romantic", "confident",
        ])
        XCTAssertEqual(ReviewCopy.charms.map(\.label), [
            "Spark", "Butterflies", "Green flag", "Made me laugh", "Great listener", "Good vibes", "Felt safe", "Curious mind",
            "Easy to talk to", "Made me feel seen", "Felt a connection", "Genuinely kind", "Great energy", "Easygoing",
            "Felt romantic", "Confident",
        ])
        XCTAssertEqual(ReviewCopy.charms.filter(\.tinted).map(\.id), ["greenflag"])
    }

    func testKeyStringsAreTheTickets() {
        XCTAssertEqual(ReviewCopy.header, "Review your date")
        XCTAssertEqual(ReviewCopy.selfQuestion("Leonie"), "Did you show up to Leonie?")
        XCTAssertEqual(ReviewCopy.partnerQuestion("Leonie"), "Did Leonie show up?")
        XCTAssertEqual(ReviewCopy.placeQuestion("Cafe Krone"), "Did you meet at Cafe Krone?")
        XCTAssertEqual(ReviewCopy.timeQuestion("7:00 PM"), "Did you meet at 7:00 PM?")
        XCTAssertEqual(ReviewCopy.vibeQuestion("Leonie"), "How was your time with Leonie?")
        XCTAssertEqual(ReviewCopy.vibeRows("Leonie")[0].title, "I'd love to see Leonie again")
        XCTAssertEqual(ReviewCopy.vibeRows("Leonie")[0].sub, "Positive impact: You can match again in the future.")
        XCTAssertEqual(ReviewCopy.vibeRows("Leonie")[1].sub, "Positive impact \u{00B7} no rematch with this person")
        XCTAssertEqual(ReviewCopy.vibeRows("Leonie")[2].sub, "No impact \u{00B7} no rematch")
        XCTAssertEqual(ReviewCopy.charmTitle("Leonie"), "Send Leonie a charm?")
        XCTAssertEqual(ReviewCopy.send, "Send review")
        XCTAssertEqual(ReviewCopy.sendHint, "Answer every question above to send your review.")
        XCTAssertEqual(ReviewCopy.sendFailed, "Couldn't send your review. Check your connection and try again.")
        XCTAssertEqual(ReviewCopy.tabBarHint, "Search reopens after your review and your Show-up Rate.")
        XCTAssertEqual(ReviewCopy.whatNextClosing, "Send your review. Then check your Show-up Rate, and Search reopens.")
        XCTAssertEqual(ReviewCopy.whyP2Bold, "How your Show-up Rate changes.")
        XCTAssertTrue(ReviewCopy.whyP2Rest("Leonie").contains("reached out to Leonie in Chat before the date"))
        XCTAssertTrue(ReviewCopy.whyP1.contains("Show-up Rate of your date \u{2014} please provide honest answers."))
    }

    func testTheStringsAreTheTicketsQuoted() {
        // Quoted from design_handoff_showup/review/tickets/01-rate-the-date.md, "Copy - final strings".
        XCTAssertEqual(ReviewCopy.heroBefore + ReviewCopy.heroItalic + ReviewCopy.heroAfter, "You're amazing for showing up.")
        XCTAssertEqual(ReviewCopy.heroItalic, "showing up")
        XCTAssertEqual(ReviewCopy.heroBody + ReviewCopy.heroBodyBold,
                       "Every real-life meeting is a step toward finding what you're looking for. Thank you for being real.")
        XCTAssertEqual(ReviewCopy.heroBodyBold, "Thank you for being real.")
        XCTAssertEqual(ReviewCopy.placePlaceholder, "Enter location name")
        XCTAssertEqual(ReviewCopy.whyP1,
                       "We use your feedback to make sure only reliable and honest people remain in our app. Your feedback can impact the "
                           + "Show-up Rate of your date \u{2014} please provide honest answers. Your responses stay private.")
        XCTAssertEqual(ReviewCopy.whyP2Bold + ReviewCopy.whyP2Rest("Leonie"),
                       "How your Show-up Rate changes. When you both confirm you attended, your Show-up Rate goes up. If your answers "
                           + "don't match, we check your Check-In at the meeting place and whether you reached out to Leonie in Chat before "
                           + "the date. We never read your messages. It can go down if you didn't attend, didn't reach out and didn't "
                           + "explain what happened. Reaching out gives Leonie the chance to use the time differently \u{2014} it's simply a "
                           + "matter of respect.")
        XCTAssertEqual(ReviewCopy.whyP3,
                       "We also use your answers to fine-tune our meeting time and location suggestions \u{2014} so every future date "
                           + "starts somewhere that just works. It's all part of keeping the experience effortless and making dating as "
                           + "simple as possible.")
        let seeAgain = whatHappensLines(.seeAgain, name: "Leonie")
        XCTAssertEqual(seeAgain[0], "We're happy to hear you had a great time. Tell your friends about Show Up.")
        XCTAssertEqual(seeAgain[1], "You and Leonie can match again if Leonie would also love to see you again.")
        XCTAssertEqual(whatHappensLines(.noRematch, name: "Leonie"), ["You and Leonie will not match again."])
        XCTAssertEqual(ReviewCopy.attendanceOptions, ["On time", "Late", "No"])
        XCTAssertEqual(ReviewCopy.yesNoOptions, ["Yes", "No"])
    }

    func testTheEmDashIsU2014AndTheMiddleDotIsU00B7WhereverTheTicketUsesThem() {
        // The ticket has an em dash in Why we ask 1, 2 (rest) and 3 only: three strings.
        let dashes = all.filter { $0.unicodeScalars.contains { $0.value == 0x2014 } }
        XCTAssertEqual(dashes.count, 3)
        func scalar(after marker: String, in text: String) -> UInt32? {
            guard let range = text.range(of: marker), range.upperBound < text.endIndex else { return nil }
            return text[range.upperBound...].unicodeScalars.first?.value
        }
        XCTAssertEqual(scalar(after: "date ", in: ReviewCopy.whyP1), 0x2014)
        XCTAssertEqual(scalar(after: "suggestions ", in: ReviewCopy.whyP3), 0x2014)
        XCTAssertEqual(scalar(after: "differently ", in: ReviewCopy.whyP2Rest("Leonie")), 0x2014)
        // The two vibe subs hold the middle dot, and only those.
        let dots = all.filter { $0.unicodeScalars.contains { $0.value == 0x00B7 } }
        XCTAssertEqual(dots.count, 2)
        XCTAssertEqual(scalar(after: "impact ", in: ReviewCopy.vibeRows("Leonie")[1].sub), 0x00B7)
        // No stand-in dash or dot is used where the ticket has these two.
        let stand: Set<UInt32> = [0x2013, 0x2022, 0x2219, 0x30FB]
        for s in all { XCTAssertFalse(s.unicodeScalars.contains { stand.contains($0.value) }, s) }
    }

    func testNoCurlyQuoteAppearsInAnyString() {
        let curly: Set<UInt32> = [0x2018, 0x2019, 0x201C, 0x201D]
        for s in all {
            XCTAssertFalse(s.unicodeScalars.contains { curly.contains($0.value) }, "a curly quote in: \(s)")
        }
    }

    func testNoStringHoldsAnEmojiOrAnythingAboveTheGeneralPunctuationBlock() {
        for s in all {
            XCTAssertTrue(s.unicodeScalars.allSatisfy { $0.value <= 0x2FFF }, s)
        }
    }

    // MARK: whatHappensCase

    private let att: [Attendance?] = [nil, .onTime, .late, .no]
    private let vibes: [Int?] = [nil, 0, 1, 2]

    func testEveryCombinationFollowsTheReference() {
        for s in att {
            for p in att {
                for v in vibes {
                    let expected: WhatHappensCase
                    if s == .no || p == .no {
                        expected = .pending // Review 02's cases
                    } else if s == nil || p == nil {
                        expected = .pending
                    } else if v == 0 {
                        expected = .seeAgain
                    } else if v == 1 || v == 2 {
                        expected = .noRematch
                    } else {
                        expected = .pending
                    }
                    XCTAssertEqual(whatHappensCase(ReviewAnswers(selfAttendance: s, partnerAttendance: p, vibe: v)), expected,
                                   "\(String(describing: s))/\(String(describing: p))/\(String(describing: v))")
                }
            }
        }
    }

    func testTheVibeChangesTheCard() {
        let both = ReviewAnswers(selfAttendance: .onTime, partnerAttendance: .onTime).withMetPlace(.yes)
        XCTAssertEqual(whatHappensCase(both.withVibe(0)), .seeAgain)
        XCTAssertEqual(whatHappensCase(both.withVibe(1)), .noRematch)
        XCTAssertEqual(whatHappensCase(both.withVibe(2)), .noRematch)
        XCTAssertEqual(whatHappensCase(both), .pending)
    }

    func testTheLinesPerCase() {
        XCTAssertEqual(whatHappensLines(.seeAgain, name: "Leonie"), [
            "We're happy to hear you had a great time. Tell your friends about Show Up.",
            "You and Leonie can match again if Leonie would also love to see you again.",
        ])
        XCTAssertEqual(whatHappensLines(.noRematch, name: "Leonie"), ["You and Leonie will not match again."])
        XCTAssertEqual(whatHappensLines(.pending, name: "Leonie"), [])
    }

    func testTheSeeAgainLineNeverSaysTheMatchChoseIt() {
        for line in whatHappensLines(.seeAgain, name: "Leonie") { XCTAssertFalse(line.contains("chose"), line) }
    }
}
