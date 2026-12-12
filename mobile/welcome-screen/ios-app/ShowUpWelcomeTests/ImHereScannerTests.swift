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

    func testOnAShortWindowTheViewfinderGivesWayAndTryAgainStaysOnScreen() throws {
        // 480 tall with no insets: P's box and Try again keep their size, the frame takes what is left (under 250, at
        // least 160), and Try again ends above the reference's 40 at the foot.
        let height: CGFloat = 480
        let shot = scanner(error: true, height: height)
        let frame = try XCTUnwrap(shot.frames[FitAnchorID.imHereViewfinder])
        XCTAssertGreaterThanOrEqual(frame.width, 159.5)
        XCTAssertLessThan(frame.width, 249.5, "the frame gave way")
        XCTAssertEqual(frame.width, frame.height, accuracy: 0.5)
        let retry = try XCTUnwrap(shot.frames[FitAnchorID.imHereScanRetry])
        XCTAssertLessThanOrEqual(retry.maxY, height - 40 + 0.5, "Try again on screen, above the foot")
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
        // What is under it is hidden from VoiceOver (and not blurred: it is covered); a sheet blurs and hides nothing.
        XCTAssertTrue(imHereCovers(.scanner))
        XCTAssertTrue(imHereCovers(.scanFailed))
        XCTAssertFalse(imHereBlurs(.scanner))
        for popup in imHereSheetPopups {
            XCTAssertFalse(imHereCovers(popup), "\(popup)")
            XCTAssertTrue(imHereBlurs(popup), "\(popup)")
        }
        XCTAssertFalse(imHereCovers(nil))
        XCTAssertFalse(imHereBlurs(nil))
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
