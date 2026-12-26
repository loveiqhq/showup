// CallOffCopyTests.swift
// ShowUp · Date 11's words, character for character from the ticket, and no pronoun anywhere (SHOWUP-215). Android's
// `CallOffCopyTest.kt`. Names are the live value, so every sentence is built with a name that is not the sample's.

import XCTest
@testable import ShowUpWelcome

final class CallOffCopyTests: XCTestCase {
    private func text(_ runs: [Run]) -> String { runs.map(\.text).joined() }

    func testTheOfferWaitingRequestDeclinedAndKeptSentencesAreTheTickets() {
        XCTAssertEqual(CallOffCopy.offerHead, "Not meeting today?")
        XCTAssertEqual(CallOffCopy.offerButton, "Call it off together")
        XCTAssertEqual(CallOffCopy.waitingHead, "You asked to call it off together")
        XCTAssertEqual(CallOffCopy.receivedHead("Mara"), "Mara asks to call it off together")
        XCTAssertEqual(CallOffCopy.keepTheDate, "Keep the date")
        XCTAssertEqual(CallOffCopy.agree, "Agree")
        XCTAssertEqual(CallOffCopy.declinedHead("Mara"), "Mara wants to keep the date")
        XCTAssertEqual(CallOffCopy.cancelMyDate, "Cancel my date")
        XCTAssertEqual(CallOffCopy.kept(meet: "19:00"), "You kept the date — 19:00 stays.")
    }

    func testTheConfirmSheetIsTheTickets() {
        XCTAssertEqual(CallOffCopy.confirmTitleLead + CallOffCopy.confirmTitleItalic, "Cancel your date?")
        XCTAssertEqual(CallOffCopy.confirmCounts, "Counts as one of your last 5 dates, not confirmed.")
        XCTAssertEqual(CallOffCopy.keepMyDate, "Keep my date")
        XCTAssertEqual(CallOffCopy.confirmCancel, "Cancel my date")
        XCTAssertEqual(CallOffCopy.cancelFailed, "Couldn't cancel the date. Check your connection and try again.")
    }

    func testTheOutcomeScreensAreTheTickets() {
        XCTAssertEqual(CallOffCopy.doneTitleLead + CallOffCopy.doneTitleItalic, "You called it off together")
        XCTAssertEqual(CallOffCopy.doneBody("Mara"), "Your chat with Mara is closed.")
        XCTAssertEqual(text(CallOffCopy.rowDoesntCountEither), "This date doesn't count for either of you.")
        XCTAssertEqual(text(CallOffCopy.rowSearchOpen), "Search is open again.")
        XCTAssertEqual(CallOffCopy.matchAgainQuestion("Mara"), "Are you open to matching with Mara again in the future?")
        XCTAssertEqual(CallOffCopy.yes, "Yes")
        XCTAssertEqual(CallOffCopy.no, "No")
        XCTAssertEqual(CallOffCopy.cta, "Find your next date")
        XCTAssertEqual(CallOffCopy.expiredTitleLead, "No answer from ")
        XCTAssertEqual(CallOffCopy.expiredBody("Mara", meet: "19:00"), "Mara didn't answer by 19:00, so the date counts as your cancel.")
        XCTAssertEqual(text(CallOffCopy.rowNotConfirmed), "Counts as 1 of your last 5 dates, not confirmed.")
        XCTAssertEqual(text(CallOffCopy.rowNeverAgain("Mara")), "You and Mara won't see each other in Search again.")
    }

    func testEverySentenceUsesTheLiveNameAndNoPronounAndNoEmoji() {
        let name = "Mara"
        var all: [String] = [
            CallOffCopy.offerHead, CallOffCopy.offerButton, text(CallOffCopy.offerBody(name, meet: "19:00")), CallOffCopy.waitingHead,
            text(CallOffCopy.waitingBody(name, meet: "19:00")), CallOffCopy.receivedHead(name),
            text(CallOffCopy.receivedBody(name, meet: "19:00")), CallOffCopy.declinedHead(name),
            CallOffCopy.declinedBody(meet: "19:00"), CallOffCopy.confirmBody(name), CallOffCopy.confirmWarning(name),
            CallOffCopy.kept(meet: "19:00"), CallOffCopy.doneBody(name), CallOffCopy.matchAgainQuestion(name),
            CallOffCopy.matchAgainPrivate(name), CallOffCopy.expiredBody(name, meet: "19:00"),
            text(CallOffCopy.rowNeverAgain(name)), text(CallOffCopy.rowYourHereStays),
        ]
        all += [text(CallOffCopy.rowDoesntCountEither), text(CallOffCopy.rowNotConfirmed), text(CallOffCopy.rowSearchOpen)]
        for sentence in all {
            for pronoun in ["he", "him", "his", "she", "her", "hers", "they", "them", "their"] {
                let words = sentence.lowercased().split { !$0.isLetter && $0 != "'" }.map(String.init)
                XCTAssertFalse(words.contains(pronoun), "\(pronoun) in: \(sentence)")
            }
            XCTAssertFalse(sentence.unicodeScalars.contains { $0.properties.isEmojiPresentation }, sentence)
        }
        // A named sentence carries the name it was given, never the sample's.
        for sentence in [CallOffCopy.receivedHead(name), CallOffCopy.declinedHead(name), CallOffCopy.doneBody(name)] {
            XCTAssertTrue(sentence.contains(name))
            XCTAssertFalse(sentence.contains("Leonie"))
        }
    }
}
