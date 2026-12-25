// CallOffRulesTests.swift
// ShowUp · Date 11's rules as plain functions (SHOWUP-215): which mode the one card shows, when the offer shows, where an end
// goes, what the cancel carries, the frame ids and the copy. Android's `CallOffRulesTest.kt`, case for case.

import XCTest
@testable import ShowUpWelcome

final class CallOffRulesTests: XCTestCase {
    private let meet = Date(timeIntervalSince1970: 1_793_728_800) // 2026-11-03T18:00:00Z
    private var now: Date { meet.addingTimeInterval(-78 * 60) }

    private func date(_ callOff: CallOff? = nil, canCallOff: Bool = false, open: Bool = true) -> ActiveDate {
        var d = DateSamples.date
        d.meetAt = meet
        d.unlockAt = meet.addingTimeInterval(-90 * 60)
        d.coordinateOpen = open
        d.canCallOff = canCallOff
        d.callOff = callOff
        return d
    }

    private func asked(byYou: Bool, kept: Bool = false) -> CallOff {
        CallOff(sentAt: meet.addingTimeInterval(-81 * 60), deadline: meet, requestedByYou: byYou, status: kept ? .kept : .open)
    }

    // MARK: the card's mode

    func testTheOfferNeedsTheServersWordTheChatOpenAndTheClockBeforeTheMeetTime() {
        XCTAssertEqual(callOffMode(date(canCallOff: true), now: now, keptByYou: false, guideShown: false), .offer)
        XCTAssertNil(callOffMode(date(canCallOff: false), now: now, keptByYou: false, guideShown: false))
        XCTAssertNil(callOffMode(date(canCallOff: true), now: meet, keptByYou: false, guideShown: false), "from the meet time on")
        XCTAssertNil(callOffMode(date(canCallOff: true), now: meet.addingTimeInterval(60), keptByYou: false, guideShown: false))
        XCTAssertNil(callOffMode(date(canCallOff: true, open: false), now: meet.addingTimeInterval(-120 * 60), keptByYou: false,
                                 guideShown: false), "never before the chat opens")
    }

    func testDeclinedReadsAsKeptOnceYourOwnImHereStands() {
        var d = date(asked(byYou: true, kept: true))
        XCTAssertEqual(callOffMode(d, now: now, keptByYou: false, guideShown: false), .declined)
        d.imHere.state = .you
        XCTAssertEqual(callOffMode(d, now: now, keptByYou: false, guideShown: false), .kept, "Cancel my date would be a 409")
    }

    func testAnOpenRequestIsNotLiveAfterTheMeetTime() {
        for byYou in [true, false] {
            let d = date(asked(byYou: byYou))
            XCTAssertNotNil(callOffMode(d, now: meet.addingTimeInterval(-1), keptByYou: false, guideShown: false))
            XCTAssertNil(callOffMode(d, now: meet, keptByYou: false, guideShown: false), "Keep and Agree are dead from the meet time")
            XCTAssertNil(callOffMode(d, now: meet.addingTimeInterval(60), keptByYou: false, guideShown: false))
        }
    }

    func testAnOutcomeIsShowingOnlyWhenItIsTheLastRouteForThatDate() {
        let o = EndedOutcome(dateId: "d1", name: "Leonie", endedByYou: false, reason: .calledOff)
        XCTAssertTrue(outcomeShowing([.dateEnded(o, photoURL: nil)], dateId: "d1"))
        XCTAssertFalse(outcomeShowing([.dateEnded(o, photoURL: nil)], dateId: "d2"))
        XCTAssertFalse(outcomeShowing([], dateId: "d1"))
    }

    func testEveryRequestStateHasItsOwnMode() {
        XCTAssertEqual(callOffMode(date(asked(byYou: true)), now: now, keptByYou: false, guideShown: false), .waiting)
        XCTAssertEqual(callOffMode(date(asked(byYou: false)), now: now, keptByYou: false, guideShown: false), .request)
        XCTAssertEqual(callOffMode(date(asked(byYou: true, kept: true)), now: now, keptByYou: false, guideShown: false), .declined)
        XCTAssertEqual(callOffMode(date(asked(byYou: false, kept: true)), now: now, keptByYou: false, guideShown: false), .kept)
    }

    func testTheRequestersMoveFromFToIIsTheirOwnAndNothingElseMovesIt() {
        XCTAssertEqual(callOffMode(date(asked(byYou: true, kept: true)), now: now, keptByYou: true, guideShown: false), .kept)
        // The flag changes only the declined card.
        XCTAssertEqual(callOffMode(date(asked(byYou: true)), now: now, keptByYou: true, guideShown: false), .waiting)
        XCTAssertEqual(callOffMode(date(asked(byYou: false)), now: now, keptByYou: true, guideShown: false), .request)
    }

    func testAnExistingRequestNeverLetsTheOfferBack() {
        for callOff in [asked(byYou: true), asked(byYou: true, kept: true), asked(byYou: false, kept: true)] {
            XCTAssertNotEqual(callOffMode(date(callOff, canCallOff: true), now: now, keptByYou: false, guideShown: false), .offer)
        }
    }

    func testTheGuideTakesTheCardsPlaceWhileItIsUp() {
        XCTAssertNil(callOffMode(date(canCallOff: true), now: now, keptByYou: false, guideShown: true))
        XCTAssertNil(callOffMode(date(asked(byYou: false)), now: now, keptByYou: false, guideShown: true))
    }

    func testOnlyTheOtherPersonsOpenRequestIsHoistedOnTheDateScreen() {
        XCTAssertNotNil(date(asked(byYou: false)).callOffForYou)
        XCTAssertNil(date(asked(byYou: true)).callOffForYou)
        XCTAssertNil(date(asked(byYou: false, kept: true)).callOffForYou)
        XCTAssertNil(date().callOffForYou)
        XCTAssertTrue(callOffShown(date(asked(byYou: false)), arrival: nil))
        XCTAssertFalse(callOffShown(date(asked(byYou: true)), arrival: nil))
        XCTAssertFalse(requestShown(date(asked(byYou: false)), arrival: nil), "a request never beats the call-off")
    }

    // MARK: where an end goes

    private func outcome(_ reason: OutcomeReason, byYou: Bool = true, entry: CancelEntry? = nil, here: Bool = false,
                         meetAt: Date? = Date(timeIntervalSince1970: 1_793_728_800)) -> EndedOutcome {
        EndedOutcome(dateId: "d1", name: "Leonie", endedByYou: byYou, reason: reason, meetAt: meetAt, youWereHere: here, cancelEntry: entry)
    }

    func testCalledOffAndAnExpiredRequestEachHaveTheirOwnScreen() {
        XCTAssertEqual(endedRoute(outcome(.calledOff)), .calledOff)
        XCTAssertEqual(endedRoute(outcome(.cancelled, entry: .calloffExpired)), .callOffExpired)
        XCTAssertEqual(calledOffScreenID(outcome(.calledOff)), .dateCalledOff)
        XCTAssertEqual(calledOffScreenID(outcome(.cancelled, entry: .calloffExpired)), .dateCalloffExpired)
    }

    func testTheCardSitsAfterTheRequestersLastICantMakeItToday() {
        let mine1 = msg("a"), theirs = msg("b", fromYou: false), failedOwn = msg("c", failed: true)
        let items: [ThreadItem] = [.message(mine1), .message(theirs), .message(failedOwn), .message(msg("d", fromYou: false, reason: nil))]
        let own = date(asked(byYou: true))
        XCTAssertEqual(callOffCardAfter(items, mode: .waiting, date: own), 0, "yours, and a failed one does not count")
        XCTAssertEqual(callOffCardAfter(items, mode: .request, date: date(asked(byYou: false))), 1, "the other person's for D")
        XCTAssertEqual(callOffCardAfter([], mode: .offer, date: own), -1, "no message: after the whole thread")
        XCTAssertEqual(callOffCardAfter(items, mode: nil, date: own), -1)
        XCTAssertTrue(callOffRequesterIsYou(.declined, own))
        XCTAssertFalse(callOffRequesterIsYou(.declined, date(asked(byYou: false))))
    }

    func testAnExpiredRequestWithNoMeetTimeTakesDate07sCancelScreen() {
        let bare = outcome(.cancelled, entry: .calloffExpired, meetAt: nil)
        XCTAssertFalse(isCallOffExpired(bare))
        XCTAssertEqual(endedRoute(bare), .cancelledByYou)
        XCTAssertNil(calledOffScreenID(bare))
    }

    func testTheOtherPersonOfAnExpiredRequestSeesDate07sHadToCancel() {
        let theirs = outcome(.cancelled, byYou: false, entry: .calloffExpired)
        XCTAssertFalse(isCallOffExpired(theirs))
        XCTAssertEqual(endedRoute(theirs), .partnerCancelled)
        XCTAssertNil(calledOffScreenID(theirs))
    }

    func testEveryOtherCancelEntryAndReasonKeepsDate07sScreens() {
        XCTAssertEqual(endedRoute(outcome(.cancelled, entry: .cancelLink)), .cancelledByYou)
        XCTAssertEqual(endedRoute(outcome(.cancelled, entry: .calloffCard)), .cancelledByYou)
        XCTAssertEqual(endedRoute(outcome(.cancelled, byYou: false, entry: .calloffCard)), .partnerCancelled)
        XCTAssertNil(calledOffScreenID(outcome(.cancelled, entry: .calloffCard)))
        XCTAssertEqual(endedRoute(outcome(.timedOut)), .partnerEnded(.dateTimedOut), "the +2 h switch still comes first")
    }

    func testRowsFollowWhetherTheViewersImHereStands() {
        XCTAssertTrue(calledOffHere(outcome(.calledOff, here: true)))
        XCTAssertFalse(calledOffHere(outcome(.calledOff)))
    }

    // MARK: the message the cancel carries

    private func msg(_ body: String, fromYou: Bool = true, failed: Bool = false, reason: ChatReason? = .cantMakeIt) -> ChatMessage {
        var m = ChatMessage(id: "m", reason: reason, body: body, fromYou: fromYou, sentAt: meet, read: fromYou ? false : nil)
        m.failed = failed
        return m
    }

    func testTheCancelCarriesTheViewersOwnICantMakeItTodayMessage() {
        XCTAssertEqual(calloffCancelMessage([msg(ChatSamples.callOffCantMakeIt)]), ChatSamples.callOffCantMakeIt)
        XCTAssertEqual(calloffCancelMessage([msg("  \(ChatSamples.callOffCantMakeIt)  ")]), ChatSamples.callOffCantMakeIt)
    }

    func testTheCancelMessageFallsBackToTheChipAndNeverBreaksTheServersBounds() {
        for thread in [[], [msg("Sorry")], [msg(ChatSamples.callOffCantMakeIt, fromYou: false)], [msg(ChatSamples.callOffCantMakeIt, failed: true)]] {
            let sent = calloffCancelMessage(thread)
            XCTAssertEqual(sent, "I can't make it today")
            XCTAssertGreaterThanOrEqual(cancelNoteTrimmed(sent).utf16.count, cancelNoteMin)
        }
        let long = calloffCancelMessage([msg(String(repeating: "a", count: 500))])
        XCTAssertEqual(long.utf16.count, cancelNoteMax)
    }

    // MARK: Match again, frames and the ids tests read

    func testTheTwelveFramesAreTheTicketsAndTheOnesTheChatOpensOnAreNamed() {
        XCTAssertEqual(CallOffFrames.ids, ["215A", "215B", "215C", "215D", "215E", "215F", "215G", "215H", "215I", "215J", "215K", "215L"])
        XCTAssertEqual(CallOffFrames.chatLetters + ["E"] + CallOffFrames.outcomeLetters, CallOffFrames.letters)
        XCTAssertEqual(callOffFrames.count, 14, "A to L and the two walks")
        for letter in CallOffFrames.chatLetters { XCTAssertNotNil(CallOffSamples.chatUi(letter), letter) }
        for letter in ["E"] + CallOffFrames.outcomeLetters { XCTAssertNil(CallOffSamples.chatUi(letter), letter) }
    }

    func testEveryChatFrameDrawsTheModeItsLetterNames() {
        let expected: [String: CardMode?] = ["A": .offer, "B": .waiting, "C": nil, "D": .request, "F": .declined, "G": .declined,
                                              "H": .declined, "I": .kept]
        for (letter, mode) in expected {
            XCTAssertEqual(CallOffSamples.chatUi(letter)?.cardMode, mode, letter)
        }
        XCTAssertEqual(CallOffSamples.chatUi("G")?.cancelSheet, true)
        XCTAssertEqual(CallOffSamples.chatUi("H")?.cancelFailed, true)
    }

    func testTheCardModesAreUniqueRawValuesTheThreadKeysOn() {
        XCTAssertEqual(CardMode.allCases.map(\.rawValue), ["offer", "waiting", "request", "declined", "kept"])
    }
}
