// ImHereScannerTests.swift
// ShowUp · I'm here's scanner, O and P (SHOWUP-211): the viewfinder at the reference's 250 and the hint, or the error
// box and Try again with no line; the frame giving way before the type does; the scanner over the whole screen, no sheet
// with it. Laid out without a camera (the reference's empty frame). Android's `ImHereScreensTest.kt`, its scanner
// cases, and `scannerFrameSide`'s.

import SwiftUI
import XCTest
@testable import ShowUpWelcome

@MainActor
final class ImHereScannerTests: XCTestCase {
    private func scanner(error: Bool, height: CGFloat = 844) -> ImHereShot {
        imHereShot(ImHereScanner(name: "Leonie", error: error, onCancel: {}, onRetry: {}), height: height)
    }

    func testOTheTitleTheViewfinderAtTwoFiftyTheLineAndTheHint() throws {
        XCTAssertEqual(ImHereCopy.named(ImHereCopy.scannerHint, "Leonie"), "Point your camera at the code on Leonie’s phone.")
        let shot = scanner(error: false)
        let frame = try XCTUnwrap(shot.frames[FitAnchorID.imHereViewfinder])
        XCTAssertEqual(frame.width, 250, accuracy: 0.5)
        XCTAssertEqual(frame.height, 250, accuracy: 0.5)
        let hint = try XCTUnwrap(shot.frames[FitAnchorID.imHereScanHint])
        XCTAssertGreaterThanOrEqual(hint.minY, frame.maxY + 21.5, "22 under the frame")
        XCTAssertTrue(shot.has(FitAnchorID.imHereScanLine))
        XCTAssertFalse(shot.has(FitAnchorID.imHereScanError))
        XCTAssertFalse(shot.has(FitAnchorID.imHereScanRetry))
        XCTAssertTrue(shot.has(FitAnchorID.imHereScannerClose))
        assertImHereTouchFloor(shot, "O")
    }

    func testPTheErrorBoxAndTryAgainUnderTheViewfinderNoHintAndNoLine() throws {
        XCTAssertEqual(ImHereCopy.named(ImHereCopy.scanError, "Leonie"),
                       "That code didn’t work. Make sure it’s Leonie’s code for tonight, then try again.")
        let shot = scanner(error: true)
        let error = try XCTUnwrap(shot.frames[FitAnchorID.imHereScanError])
        let retry = try XCTUnwrap(shot.frames[FitAnchorID.imHereScanRetry])
        XCTAssertGreaterThanOrEqual(retry.minY, error.maxY + 11.5, "Try again 12 under the box")
        XCTAssertFalse(shot.has(FitAnchorID.imHereScanLine), "P draws no line")
        XCTAssertFalse(shot.has(FitAnchorID.imHereScanHint))
        assertImHereTouchFloor(shot, "P")
    }

    func testTheViewfinderGivesWayBeforeTheTypeDoesAndNeverUnderOneSixty() {
        XCTAssertEqual(scannerFrameSide(room: 600, below: 50), 250, "room to spare: the reference's 250")
        XCTAssertEqual(scannerFrameSide(room: 400, below: 178), 200, "what is left after the 22 and the block")
        XCTAssertEqual(scannerFrameSide(room: 300, below: 200), 160, "never under 160: the middle scrolls instead")
    }

    func testOnAShortPhoneTryAgainIsStillInsideTheScreen() throws {
        // 667 tall with no insets: the frame gives way and the middle scrolls only if it must.
        let shot = scanner(error: true, height: 560)
        let frame = try XCTUnwrap(shot.frames[FitAnchorID.imHereViewfinder])
        XCTAssertGreaterThanOrEqual(frame.width, 159.5)
        XCTAssertLessThanOrEqual(frame.width, 250.5)
        XCTAssertTrue(shot.has(FitAnchorID.imHereScanRetry))
    }

    func testTheScannerIsFullScreenOverTheScreenWithNoSheetAndTheScreenHidden() throws {
        var ui = ImHereUi()
        ui.popup = .scanner
        let over = ImHereOver(ui: ui, name: "Leonie", place: "Cafe Krone", question: nil, actions: ImHereActions(),
                              scanner: { ImHereScanner(name: "Leonie", error: false, onCancel: {}, onRetry: {}) },
                              content: { Color.liqCream.fitAnchor("test:screen") })
        let shot = imHereShot(over)
        let whole = try XCTUnwrap(shot.frames[FitAnchorID.imHereScanner])
        XCTAssertEqual(whole.width, 390, accuracy: 0.5)
        XCTAssertFalse(shot.has(FitAnchorID.imHereSheet), "no sheet with it")
        XCTAssertEqual(imHereScannerPopups, [.scanner, .scanFailed])
    }

    func testWithNothingUpTheScreenAloneIsDrawn() {
        let over = ImHereOver(ui: ImHereUi(), name: "Leonie", place: "Cafe Krone", question: nil, actions: ImHereActions(),
                              scanner: { ImHereScanner(name: "Leonie", error: false, onCancel: {}, onRetry: {}) },
                              content: { Color.liqCream.fitAnchor("test:screen") })
        let shot = imHereShot(over)
        XCTAssertTrue(shot.has("test:screen"))
        XCTAssertFalse(shot.has(FitAnchorID.imHereScanner))
        XCTAssertFalse(shot.has(FitAnchorID.imHereSheet))
    }
}
