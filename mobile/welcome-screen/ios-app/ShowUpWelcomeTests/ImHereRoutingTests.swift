// ImHereRoutingTests.swift
// ShowUp · the host's decisions around I'm here (SHOWUP-211): the date as the screen shows it (the footer, the cancel
// link, the change tiles), K or M, the chat chip, the bar's window and N's visibility. Date 06's problem route no longer
// waits on I'm here (SHOWUP-213 R4): K closes the sheet and the host starts it. Android's `ImHereRoutingTest.kt`, case for case.

import XCTest
@testable import ShowUpWelcome

final class ImHereRoutingTests: XCTestCase {
    private let meet = imHereMeet
    private var inside: Date { meet.addingTimeInterval(-5 * 60) }

    private func date(_ imHere: ImHere? = nil, allowed: Bool = true) -> ActiveDate {
        imHereDate(imHere: imHere ?? hereAt(meet),
                   change: DateChange(cutoffAt: meet.addingTimeInterval(-1_800), allowed: allowed,
                                      slots: [meet.addingTimeInterval(900)], timeWas: nil, placeWas: nil, pending: []),
                   endsEnabled: true)
    }

    private func ui(_ state: ImHereState = ImHereState.none, met: Bool = false, partnerAt: Date? = nil) -> ImHereUi {
        ImHereUi(state: state, met: met, window: .open, opensAt: opensAt(meet), closesAt: closesAt(meet),
                 partnerHere: partnerAt != nil, partnerHereAt: partnerAt)
    }

    // MARK: - the date as the screen shows it

    func testAStoredTapIsOnScreenAtOnceTheFooterSwapsTheCancelLinkGoesTheChangeTilesClose() {
        let read = date()
        XCTAssertEqual(footerFor(read.imHere.state), .bar)
        XCTAssertTrue(cancelLinkShown(read))
        let shown = imHereView(read, ui(.you))
        XCTAssertEqual(shown.imHere.state, .you)
        XCTAssertTrue(shown.youHere)
        XCTAssertEqual(footerFor(shown.imHere.state), .statusWaiting)
        XCTAssertFalse(cancelLinkShown(shown), "the link goes with your own I'm here")
        XCTAssertEqual(shown.change?.allowed, false)
    }

    func testAReadThatIsBehindNeverTakesAFactBack() {
        let read = date(hereAt(meet, you: true, partnerAt: inside, met: true))
        let shown = imHereView(read, ui())
        XCTAssertEqual(shown.imHere.state, .both)
        XCTAssertTrue(shown.imHere.met)
        XCTAssertEqual(shown.imHere.partnerHereAt, inside)
    }

    func testNothingNewLeavesTheReadAsItIs() {
        let read = date()
        XCTAssertEqual(imHereView(read, ImHereUi()), read)
    }

    func testTheOtherPersonsImHereAloneClosesNewSuggestionsAsTheServersBlockDoes() {
        let shown = imHereView(date(), ui(partnerAt: inside))
        XCTAssertEqual(shown.change?.allowed, false)
        XCTAssertEqual(shown.imHere.state, ImHereState.none, "not your own")
        XCTAssertFalse(shown.youHere)
        XCTAssertTrue(shown.imHere.partnerHere)
        XCTAssertTrue(cancelLinkShown(shown), "the link stays for the other's")
    }

    // MARK: - K or M

    func testKWhileYourOwnImHereWaitsForLeonieMOnceSheIsConfirmedAndNoneBeforeYours() {
        XCTAssertFalse(partnerButtonShown(date()))
        XCTAssertTrue(partnerButtonShown(date(hereAt(meet, you: true))))
        XCTAssertFalse(partnerButtonShown(date(hereAt(meet, you: true, partnerAt: inside))), "both by GPS")
        XCTAssertFalse(partnerButtonShown(date(hereAt(meet, you: true, partnerAt: inside, met: true))), "met")
    }

    func testKLosesLeonieIsHereFromTheDatesEndOnTheServerRefusesItThen() {
        let waiting = date(hereAt(meet, you: true))
        XCTAssertTrue(partnerButtonShown(waiting, now: meet.addingTimeInterval(2 * 3600 - 1)))
        XCTAssertFalse(partnerButtonShown(waiting, now: meet.addingTimeInterval(2 * 3600)))
        XCTAssertTrue(partnerButtonShown(waiting), "no clock given: unchanged")
    }

    // MARK: - the chat chip

    func testIArrivedTapsOnlyWhileTheTapCanRunEveryOtherChipAndIArrivedAfterIsAChip() {
        XCTAssertTrue(chipTaps(.arrived, ui()))
        XCTAssertFalse(chipTaps(.runningLate, ui()))
        XCTAssertFalse(chipTaps(.arrived, ui(.you)), "already here")
        var before = ui()
        before.window = .before
        XCTAssertFalse(chipTaps(.arrived, before), "before the window")
        var after = ui()
        after.window = .closed
        XCTAssertFalse(chipTaps(.arrived, after), "after it")
    }

    /// The chip as the host runs it, its calls in order.
    private func chip(_ reason: ChatReason, _ model: ImHereUi?) -> [String] {
        var calls: [String] = []
        routeChatChip(reason, ui: model, pick: { gated in calls.append(gated ? "pick gated" : "pick") },
                      hideKeyboard: { calls.append("keyboard away") }, tap: { calls.append("tap chat_chip") })
        return calls
    }

    func testIArrivedWhileTheTapCanRunFiresTheChipsEventFirstThenTheKeyboardGoesThenImHere() {
        XCTAssertEqual(chip(.arrived, ui()), ["pick gated", "keyboard away", "tap chat_chip"])
    }

    func testEveryOtherChipAndIArrivedWhenNoTapCanRunAreOrdinaryChips() {
        XCTAssertEqual(chip(.runningLate, ui()), ["pick"])
        XCTAssertEqual(chip(.arrived, ui(.you)), ["pick"], "already here")
        XCTAssertEqual(chip(.arrived, nil), ["pick"], "no model yet")
    }

    // MARK: - the bar's window

    func testTheBarFollowsTheOneStateOnceBoundThePayloadsTimesOnTheScreensClockBefore() {
        let d = date()
        XCTAssertEqual(barWindow(ImHereUi(), d, now: meet.addingTimeInterval(-11 * 60)), .before)
        XCTAssertEqual(barWindow(ImHereUi(), d, now: meet.addingTimeInterval(-10 * 60)), .open)
        XCTAssertEqual(barWindow(ImHereUi(), d, now: meet.addingTimeInterval(30 * 60 + 1)), .closed)
        var closed = ui()
        closed.window = .closed
        XCTAssertEqual(barWindow(closed, d, now: inside), .closed)
    }

    // MARK: - N's visibility

    func testNShowsFromTheOtherPersonsStoredImHereUntilThisPhoneClearsItAndALaterOneShowsAgain() {
        XCTAssertNil(arrivalCard(date(), seenAt: nil))
        let here = date(hereAt(meet, partnerAt: inside))
        XCTAssertEqual(arrivalCard(here, seenAt: nil), inside)
        XCTAssertNil(arrivalCard(here, seenAt: inside), "cleared")
        XCTAssertNil(arrivalCard(here, seenAt: inside.addingTimeInterval(1)), "cleared later than it")
        XCTAssertEqual(arrivalCard(here, seenAt: inside.addingTimeInterval(-1)), inside, "a newer one")
    }
}
