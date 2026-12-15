// ImHereRoutingTests.swift
// ShowUp · the host's decisions around I'm here (SHOWUP-211): the date as the screen shows it (the footer, the cancel
// link, the change tiles), K or M, the chat chip, the bar's window, N's visibility, and Date 06's problem route waiting
// on I'm here -- through a process death. Android's `ImHereRoutingTest.kt`, case for case.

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

    @MainActor
    func testAfterAProcessDeathTheRestoredStepSurvivesTheModelArrivingLateAndTheDateReadReopensIt() {
        var saved = ""
        let first = DateEndModel(store: FakeEndStore())
        first.attach(stored: "") { saved = $0 }
        first.bind(date(), now: inside)
        first.openReport()
        first.pick(.uncomfortable)
        XCTAssertEqual(first.ui.gated, .uncomfortable)

        // The process dies on I'm here's check: the end model comes back with its waiting step, no ask and no date yet.
        let restored = DateEndModel(store: FakeEndStore())
        restored.attach(stored: saved) { saved = $0 }
        XCTAssertEqual(restored.ui.gated, .uncomfortable)
        var awaiting = false
        func host(_ model: ImHereUi?) {
            routeReportGate(waiting: restored.ui.gated != nil, ask: restored.ui.openGate,
                            consumeAsk: { restored.consumeGate() }, imHere: model, sheetClosed: false,
                            awaiting: &awaiting, tap: { _ in true }, stored: { restored.gateCommitted() },
                            notStored: { restored.gateNotYet() })
        }
        // The first frame: no model yet.
        host(nil)
        XCTAssertEqual(restored.ui.gated, .uncomfortable, "not cleared with no model")
        // The model exists before the read reaches it: a fresh state, no sheet.
        host(ImHereUi())
        XCTAssertEqual(restored.ui.gated, .uncomfortable, "not cleared by a fresh model either")
        // The read: the I'm here landed before the death, so the sheet reopens at the picked step.
        restored.bind(date(hereAt(meet, you: true)), now: inside)
        XCTAssertNil(restored.ui.gated)
        XCTAssertEqual(restored.ui.route, .report)
        XCTAssertEqual(restored.ui.step, .uncomfortable)
        XCTAssertTrue(restored.ui.visible)
        // The route runs again on the cleared step and changes nothing.
        host(ui(.you))
        XCTAssertEqual(restored.ui.step, .uncomfortable)
    }
}
