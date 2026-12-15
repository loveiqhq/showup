// ImHereCopyTests.swift
// ShowUp · I'm here's strings against the ticket's own text (SHOWUP-211). Android's `ImHereCopyTest.kt`, case for case.
//
// Reads `design_handoff_showup/date/tickets/03-im-here.md` (the Jira description, synced verbatim), takes every
// backticked string of *Copy — final strings*, makes its apostrophes typographic (the ticket's own instruction), and
// checks both directions: every ticket string is in `ImHereCopy.all` and nothing in it is not in the ticket.

import XCTest
@testable import ShowUpWelcome

final class ImHereCopyTests: XCTestCase {

    /// The section's backticked strings, apostrophes typographic, the bare `{name}` (the card's name line) left out.
    private func ticketStrings(file: StaticString = #filePath, line: UInt = #line) throws -> Set<String> {
        let ticket = try String(contentsOf: handoff("date/tickets/03-im-here.md"), encoding: .utf8)
        let start = try XCTUnwrap(ticket.range(of: "## Copy — final strings"), "the ticket has its copy section",
                                  file: file, line: line)
        let rest = ticket[start.upperBound...]
        let end = try XCTUnwrap(rest.range(of: "\n## "), "the copy section ends", file: file, line: line)
        let section = String(ticket[start.lowerBound..<end.lowerBound])
        let strings = regexMatches("`([^`]+)`", in: section).map { $0.replacingOccurrences(of: "'", with: "’") }
        return Set(strings).subtracting(["{name}"])
    }

    func testEveryStringOfTheTicketIsInTheCopyCharacterForCharacter() throws {
        let missing = try ticketStrings().subtracting(ImHereCopy.all)
        XCTAssertEqual(missing, [], "ticket strings with no constant")
    }

    func testEveryStringOfTheCopyIsTheTickets() throws {
        let extra = Set(ImHereCopy.all).subtracting(try ticketStrings())
        XCTAssertEqual(extra, [], "constants the ticket does not have")
        XCTAssertEqual(ImHereCopy.all.count, Set(ImHereCopy.all).count, "no template twice")
    }

    func testApostrophesAreTypographicAndNothingSaysCheckIn() {
        for s in ImHereCopy.all {
            XCTAssertFalse(s.contains("'"), "straight apostrophe in: \(s)")
            // check-in, check in, checked in, checkin -- but not "Checking your location…".
            XCTAssertFalse(regexFinds("(?i)\\bcheck(ed)?[- ]?in\\b", in: s), "check-in wording in: \(s)")
        }
    }

    func testNoPronounStandsInForTheName() {
        let pronoun = "(?i)\\b(he|she|him|her|his|hers|they|them|their|theirs|they’re)\\b"
        for s in ImHereCopy.all {
            XCTAssertFalse(regexFinds(pronoun, in: s), "pronoun in: \(s)")
        }
    }

    func testTheNameIsRepeatedWhereverTheTicketRepeatsIt() {
        XCTAssertEqual(ImHereCopy.named(ImHereCopy.barClosed, "Leonie"),
                       "The I’m here window has closed. If Leonie is with you, scan Leonie’s code.")
        XCTAssertEqual(ImHereCopy.named(ImHereCopy.qrFirstBody, "Leonie"),
                       "We’ve let Leonie know. When Leonie arrives, let Leonie scan this.")
        XCTAssertEqual(ImHereCopy.named(ImHereCopy.statusWaitingLine, "Leonie"), "Is Leonie with you? Tap Leonie is here.")
        XCTAssertEqual(ImHereCopy.named(ImHereCopy.scanError, "Leonie"),
                       "That code didn’t work. Make sure it’s Leonie’s code for tonight, then try again.")
    }

    func testEveryPlaceholderHasAFillerAndFillingLeavesNoneBehind() {
        let placeholders = Set(ImHereCopy.all.flatMap { regexMatches("\\{[^}]+\\}", in: $0) })
        XCTAssertEqual(placeholders, [ImHereCopy.name, ImHereCopy.place, ImHereCopy.opens, ImHereCopy.closes, ImHereCopy.time])
        XCTAssertEqual(ImHereCopy.barLineText(opens: "18:50", closes: "19:30"), "Tap at your meeting point — from 18:50 to 19:30.")
        XCTAssertEqual(ImHereCopy.barBeforeText("18:50"), "From 18:50")
        XCTAssertEqual(ImHereCopy.placed(ImHereCopy.locatingBody, "Cafe Krone"),
                       "Stay at your meeting point, Cafe Krone. This takes a few seconds.")
        XCTAssertEqual(ImHereCopy.placed(ImHereCopy.tooFarBody, "Cafe Krone"), "Move closer to Cafe Krone and try again.")
        XCTAssertEqual(ImHereCopy.firstBodyClosedText("18:50"), "I’m here opens at 18:50.")
        XCTAssertEqual(ImHereCopy.cardTimeText("18:52"), "is here · 18:52")
    }

    func testEachItalicRunIsTheEndOfItsHeadline() {
        XCTAssertEqual(ImHereCopy.emphasis.count, 4)
        for (title, run) in ImHereCopy.emphasis {
            XCTAssertTrue(title.hasSuffix(run), "\(run) ends \(title)")
            XCTAssertTrue(ImHereCopy.all.contains(title))
        }
    }
}
