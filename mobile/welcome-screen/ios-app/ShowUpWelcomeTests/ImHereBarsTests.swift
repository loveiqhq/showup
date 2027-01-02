// ImHereBarsTests.swift
// ShowUp · I'm here's footer bars, A B C and K M (SHOWUP-211): the copy each draws, what it holds and where, laid out in
// a 390 window. Android's `ImHereScreensTest.kt`, its bar cases. The footer's swap and N are in `ImHereDateScreenTests`,
// the host's decisions in `ImHereRoutingTests`.

import SwiftUI
import XCTest
@testable import ShowUpWelcome

@MainActor
final class ImHereBarsTests: XCTestCase {
    private func bar(_ window: ImHereWindow) -> ImHereShot {
        imHereShot(ImHereBar(name: "Leonie", window: window, opens: "18:50", closes: "19:30", onTap: {}, onShowCode: {}, onScan: {}))
    }

    func testCHasNoScanFromTheDatesEndOnOnlyTheClosedLine() {
        let shot = imHereShot(ImHereBar(name: "Leonie", window: .closed, opens: "18:50", closes: "19:30",
                                        onTap: {}, onShowCode: {}, onScan: {}, scanShown: false))
        XCTAssertFalse(shot.has(FitAnchorID.imHereBarScan), "the server refuses a scan from meet + 2 h")
        XCTAssertFalse(shot.has(FitAnchorID.imHereBarShow))
        XCTAssertFalse(shot.has(FitAnchorID.imHereBarButton))
        XCTAssertTrue(shot.has(FitAnchorID.imHereBar))
    }

    // MARK: A · B · C

    func testAReadsTheWindowsTimesAndItsButtonSitsInTheRowInsideTheBar() throws {
        XCTAssertEqual(ImHereCopy.named(ImHereCopy.barTitle, "Leonie"), "Your date with Leonie")
        XCTAssertEqual(ImHereCopy.barLineText(opens: "18:50", closes: "19:30"),
                       "Tap at your meeting point — from 18:50 to 19:30.")
        XCTAssertEqual(ImHereCopy.imHere, "I’m here")
        let shot = bar(.open)
        let whole = try XCTUnwrap(shot.frames[FitAnchorID.imHereBar])
        let button = try XCTUnwrap(shot.frames[FitAnchorID.imHereBarButton])
        let text = try XCTUnwrap(shot.frames[FitAnchorID.imHereBarText])
        XCTAssertFalse(shot.has(FitAnchorID.imHereBarScan), "A has no scan")
        XCTAssertTrue(whole.insetBy(dx: 15.5, dy: 0).contains(button), "inside the 16 padding")
        XCTAssertGreaterThanOrEqual(button.height, 45.5)
        XCTAssertGreaterThan(button.minX, text.maxX, "beside the text, at 390")
        XCTAssertEqual(button.midY, text.midY, accuracy: 0.5, "one row, centred")
        assertImHereTouchFloor(shot, "A")
    }

    func testBBeforeTheWindowReadsFromItsOpeningAndIsNoTapTarget() throws {
        XCTAssertEqual(ImHereCopy.barBeforeText("18:50"), "From 18:50")
        let shot = bar(.before)
        XCTAssertTrue(shot.has(FitAnchorID.imHereBarButton), "the disabled pill in the same place")
        XCTAssertFalse(shot.has(FitAnchorID.imHereBarScan))
        XCTAssertTrue(shot.taps.isEmpty, "B answers nothing: disabled")
    }

    func testCAfterTheWindowTheClosedLineAndTwoEqualButtonsInOneRowUnderIt() throws {
        XCTAssertEqual(ImHereCopy.named(ImHereCopy.barClosedBothWays, "Leonie"),
                       "The I’m here window has closed. With Leonie? One of you shows a code, the other scans it.")
        XCTAssertEqual(ImHereCopy.showMyCode, "Show my code")
        XCTAssertEqual(ImHereCopy.named(ImHereCopy.scanCode, "Leonie"), "Scan Leonie’s code")
        let shot = bar(.closed)
        let whole = try XCTUnwrap(shot.frames[FitAnchorID.imHereBar])
        let scan = try XCTUnwrap(shot.frames[FitAnchorID.imHereBarScan])
        let text = try XCTUnwrap(shot.frames[FitAnchorID.imHereBarText])
        XCTAssertFalse(shot.has(FitAnchorID.imHereBarButton), "no I'm here in the row")
        let show = try XCTUnwrap(shot.frames[FitAnchorID.imHereBarShow])
        XCTAssertEqual(show.minY, scan.minY, accuracy: 0.5, "one row")
        XCTAssertEqual(show.width, scan.width, accuracy: 1, "equal halves")
        XCTAssertEqual(scan.minX - show.maxX, 8, accuracy: 0.5)
        XCTAssertEqual(scan.maxX - show.minX, whole.width - 32, accuracy: 0.5, "full width inside the 16 padding")
        XCTAssertGreaterThanOrEqual(scan.minY, text.maxY + 11.5, "under the text, 12 below")
        XCTAssertGreaterThanOrEqual(scan.height, 45.5)
        assertImHereTouchFloor(shot, "C")
    }

    // MARK: K · M

    func testKTheQuestionOverLeonieIsHereAndEndDateInOneRowUnderTheTextAtCssFlexWidths() throws {
        XCTAssertEqual(ImHereCopy.named(ImHereCopy.statusWaitingLine, "Leonie"), "Is Leonie with you? Tap Leonie is here.")
        XCTAssertEqual(ImHereCopy.named(ImHereCopy.partnerIsHere, "Leonie"), "Leonie is here")
        XCTAssertEqual(ImHereCopy.endDate, "End date")
        let shot = imHereShot(DateStatusBar(name: "Leonie", onEnd: {}, onPartnerHere: {}))
        let whole = try XCTUnwrap(shot.frames[FitAnchorID.endBar])
        let tile = try XCTUnwrap(shot.frames[FitAnchorID.endBarTile])
        let partner = try XCTUnwrap(shot.frames[FitAnchorID.statusBarPartner])
        let end = try XCTUnwrap(shot.frames[FitAnchorID.endBarButton])
        XCTAssertGreaterThanOrEqual(partner.minY, tile.maxY + 9.5, "under the text, 10 below")
        XCTAssertEqual(partner.midY, end.midY, accuracy: 0.5, "one row")
        XCTAssertLessThan(partner.maxX, end.minX, "Leonie is here first")
        let widths = flexPairWidths(width: whole.width - 28, gap: 8, firstBase: 28, secondBase: 35)
        XCTAssertEqual(partner.width, widths.first, accuracy: 0.5)
        XCTAssertEqual(end.width, widths.second, accuracy: 0.5)
        XCTAssertGreaterThanOrEqual(partner.height, 39.5)
        assertImHereTouchFloor(shot, "K")
    }

    func testCssFlexGivesEndDateTheWiderShareByItsPaddingAndBorder() {
        // 375 less the 14 padding each side: the reference's own numbers, with the 1.5 borders.
        let widths = flexPairWidths(width: 347, gap: 8, firstBase: 28, secondBase: 35)
        XCTAssertEqual(widths.first, 166, accuracy: 0.001)
        XCTAssertEqual(widths.second, 173, accuracy: 0.001)
        XCTAssertEqual(widths.first + 8 + widths.second, 347, accuracy: 0.001)
    }

    func testCallOffButtonsShareTheRowAsCssFlexDoes() {
        // The call-off card's row is 308 wide in the 343 column (the card's border and 16 padding); Keep the date has a
        // 1.5 border each side and Agree none, so 3 and 0 -- 151.5 and 148.5 as Chrome draws them (PIXEL-212).
        let widths = flexPairWidths(width: 308, gap: 8, firstBase: 3, secondBase: 0)
        XCTAssertEqual(widths.first, 151.5, accuracy: 0.001)
        XCTAssertEqual(widths.second, 148.5, accuracy: 0.001)
    }

    func testMEndDateOnlyBesideItsLine() throws {
        XCTAssertEqual(ImHereCopy.statusBothLine, "Tap End date when your date is finished.")
        let shot = imHereShot(DateStatusBar(name: "Leonie", onEnd: {}))
        let tile = try XCTUnwrap(shot.frames[FitAnchorID.endBarTile])
        let end = try XCTUnwrap(shot.frames[FitAnchorID.endBarButton])
        XCTAssertFalse(shot.has(FitAnchorID.statusBarPartner))
        XCTAssertEqual(end.midY, tile.midY, accuracy: 0.5, "one row at the default type")
        // Date 06's name for M draws the same bar.
        XCTAssertTrue(imHereShot(EndDateBar(name: "Leonie", onEnd: {})).has(FitAnchorID.endBarButton))
        assertImHereTouchFloor(shot, "M")
    }

    func testKWithTheEndRoutesOffKeepsLeonieIsHereAndDrawsNoEndDate() throws {
        let shot = imHereShot(DateStatusBar(name: "Leonie", onEnd: nil, onPartnerHere: {}))
        let whole = try XCTUnwrap(shot.frames[FitAnchorID.endBar])
        let partner = try XCTUnwrap(shot.frames[FitAnchorID.statusBarPartner])
        XCTAssertFalse(shot.has(FitAnchorID.endBarButton))
        XCTAssertEqual(partner.width, whole.width - 28, accuracy: 0.5, "full width")
    }
}
