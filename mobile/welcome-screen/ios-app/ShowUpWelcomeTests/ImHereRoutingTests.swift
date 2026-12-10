// ImHereRoutingTests.swift
// ShowUp · the host's decisions around I'm here (SHOWUP-211): the date as the screen shows it, K or M, the chat chip,
// the bar's window, and Date 06's problem route waiting on I'm here. Android's `ImHereRoutingTest.kt`, case for case
// where iOS has the reader already: the cancel link, N's card and the end model's restore move onto `imHere` with the
// iOS screens, and their cases come with them.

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

    func testAStoredTapIsOnScreenAtOnceTheFooterSwapsTheChangeTilesClose() {
        let read = date()
        XCTAssertEqual(footerFor(read.imHere.state), .bar)
        let shown = imHereView(read, ui(.you))
        XCTAssertEqual(shown.imHere.state, .you)
        XCTAssertEqual(footerFor(shown.imHere.state), .statusWaiting)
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
        XCTAssertTrue(shown.imHere.partnerHere)
    }

    // MARK: - K or M

    func testKWhileYourOwnImHereWaitsForLeonieMOnceSheIsConfirmedAndNoneBeforeYours() {
        XCTAssertFalse(partnerButtonShown(date()))
        XCTAssertTrue(partnerButtonShown(date(hereAt(meet, you: true))))
        XCTAssertFalse(partnerButtonShown(date(hereAt(meet, you: true, partnerAt: inside))), "both by GPS")
        XCTAssertFalse(partnerButtonShown(date(hereAt(meet, you: true, partnerAt: inside, met: true))), "met")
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

    // MARK: - Date 06's problem route waiting on I'm here (routeReportGate)

    /// What the route did, in order, and the host's `awaiting`.
    private final class Gate {
        var ask: ImHereEntry?
        var calls: [String] = []
        var awaiting = false
        init(ask: ImHereEntry? = .report) { self.ask = ask }
    }

    /// One run of the route, as the host's `onChange` makes it. The default tap starts the check: D goes up.
    private func run(_ gate: Gate, _ model: ImHereUi?, waiting: Bool = true, sheetClosed: Bool = false,
                     tap: ((ImHereEntry) -> Bool)? = nil) {
        let starts: (ImHereEntry) -> Bool = { entry in
            gate.calls.append("tap \(entry.wire)")
            return true
        }
        routeReportGate(
            waiting: waiting, ask: gate.ask,
            consumeAsk: {
                gate.calls.append("consume")
                gate.ask = nil
            },
            imHere: model, sheetClosed: sheetClosed, awaiting: &gate.awaiting,
            tap: tap ?? starts,
            stored: { gate.calls.append("stored") },
            notStored: { gate.calls.append("notStored") })
    }

    func testTheAskStartsImHereWithEntryReportAndAStoredOneReopensTheStepOnceItsSheetsClose() {
        let gate = Gate()
        var model = ui()
        run(gate, model)
        XCTAssertEqual(gate.calls, ["consume", "tap report"])
        model.popup = .locating
        run(gate, model)
        model.state = .you
        model.popup = .qrFirst
        run(gate, model)
        XCTAssertEqual(gate.calls, ["consume", "tap report"], "H is up - still waiting")
        model.popup = nil
        run(gate, model, sheetClosed: true)
        XCTAssertEqual(gate.calls, ["consume", "tap report", "stored"])
    }

    func testItsSheetsClosedWithNothingStoredGoBackToTheMenu() {
        let gate = Gate()
        var model = ui()
        run(gate, model)
        model.popup = .noFix
        run(gate, model)
        model.popup = nil
        run(gate, model, sheetClosed: true)
        XCTAssertEqual(gate.calls, ["consume", "tap report", "notStored"])
    }

    func testAlreadyHereIsStoredAtOnceWithNoTapAndATapThatCannotRunIsNotStoredAtOnce() {
        let here = Gate()
        run(here, ui(.you))
        XCTAssertEqual(here.calls, ["consume", "stored"])

        let outside = Gate()
        var closed = ui()
        closed.window = .closed
        run(outside, closed, tap: { _ in
            outside.calls.append("tap")
            return false
        })
        XCTAssertEqual(outside.calls, ["consume", "tap", "notStored"])
    }

    func testNothingWaitingDoesNothingAndNoModelYetDoesNothingTheAskKeptForWhenItExists() {
        let idle = Gate()
        run(idle, ui(), waiting: false)
        let early = Gate()
        run(early, nil)
        XCTAssertEqual(idle.calls, [])
        XCTAssertEqual(early.calls, [])
        XCTAssertEqual(early.ask, .report)
    }

    func testASheetThatClosesWithNoAskResolvesItAndWithNoSheetClosingARestoreIsLeftAlone() {
        // The model existed before the ask was taken (the host built again mid-check): the sheet's closing decides.
        let rebuilt = Gate(ask: nil)
        var model = ui()
        model.popup = .locating
        run(rebuilt, model)
        XCTAssertEqual(rebuilt.calls, [])
        model.state = .you
        model.popup = nil
        run(rebuilt, model, sheetClosed: true)
        XCTAssertEqual(rebuilt.calls, ["stored"])

        // A step restored after a process death, no sheet up and none closing: the end model decides once it reads.
        let restored = Gate(ask: nil)
        run(restored, ImHereUi())
        XCTAssertEqual(restored.calls, [])
        XCTAssertFalse(restored.awaiting)
    }

    func testAfterARestoreASheetThePersonOpensLaterIsNotTheRoutesAndItsClosingDecidesNothing() {
        // Review M1: Android's effect returns for good on a restore with no sheet; it never waits on a later sheet.
        let restored = Gate(ask: nil)
        run(restored, ImHereUi())
        var later = ui()
        later.popup = .scanner
        later.popup = nil
        run(restored, later, sheetClosed: true)
        later.state = .you
        run(restored, later, sheetClosed: true)
        XCTAssertEqual(restored.calls, [])
    }
}
