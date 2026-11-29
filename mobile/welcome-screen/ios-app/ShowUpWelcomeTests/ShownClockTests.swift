// ShownClockTests.swift
// ShowUp · seconds_shown counts foreground time only (SHOWUP-201, R6). Android's `ShownClockTest.kt`, case for case,
// plus the clamp Android's review deferred: a clock that steps back reads zero, never a negative.

import XCTest
@testable import ShowUpWelcome

@MainActor
final class ShownClockTests: XCTestCase {
    private var now = Date(timeIntervalSince1970: 1_795_251_600)

    private func clock() -> ShownClock { ShownClock { [unowned self] in self.now } }
    private func advance(_ ms: Int) { now = now.addingTimeInterval(Double(ms) / 1000) }

    func testForegroundTimeAccumulatesAcrossPauseAndResumeBackgroundTimeDoesNot() {
        let c = clock()
        c.start(); advance(5_000)
        c.pause(); advance(60_000)
        c.resume(); advance(3_000)
        XCTAssertEqual(c.elapsedWholeSeconds(), 8)
    }

    func testWholeSecondsRoundDown() {
        let c = clock()
        c.start(); advance(2_999)
        XCTAssertEqual(c.elapsedWholeSeconds(), 2)
        advance(1)
        XCTAssertEqual(c.elapsedWholeSeconds(), 3)
    }

    func testRestartZeroesItAndKeepsCountingWhileInFront() {
        let c = clock()
        c.start(); advance(9_000)
        c.restart()
        XCTAssertEqual(c.elapsedWholeSeconds(), 0)
        advance(4_000)
        XCTAssertEqual(c.elapsedWholeSeconds(), 4)
    }

    func testRestartWhilePausedStaysPaused() {
        let c = clock()
        c.start(); advance(2_000); c.pause()
        c.restart(); advance(30_000)
        XCTAssertEqual(c.elapsedWholeSeconds(), 0)
        c.resume(); advance(1_000)
        XCTAssertEqual(c.elapsedWholeSeconds(), 1)
    }

    func testPauseTwiceAndResumeTwiceDoNotDoubleCount() {
        let c = clock()
        c.start(); advance(1_000)
        c.pause(); c.pause(); advance(5_000)
        c.resume(); c.resume(); advance(1_000)
        XCTAssertEqual(c.elapsedWholeSeconds(), 2)
    }

    func testOnlyBackgroundPausesTheClockInactiveDoesNot() {
        XCTAssertTrue(isForeground(.active))
        XCTAssertTrue(isForeground(.inactive))
        XCTAssertFalse(isForeground(.background))
        // Through a clock: an .inactive blip (Control Center) keeps counting; .background does not.
        let c = clock()
        c.start(); advance(2_000)
        if !isForeground(.inactive) { c.pause() }
        advance(3_000)
        if !isForeground(.background) { XCTFail("background must pause") } else { c.pause() }
        advance(60_000)
        XCTAssertEqual(c.elapsedWholeSeconds(), 5)
    }

    func testAClockThatStepsBackReadsZeroNeverNegative() {
        let c = clock()
        c.start(); advance(-10_000)
        XCTAssertEqual(c.elapsedWholeSeconds(), 0)
        advance(4_000) // still before the start
        XCTAssertEqual(c.elapsedWholeSeconds(), 0)
        c.pause()
        XCTAssertEqual(c.elapsedWholeSeconds(), 0)
        // After a backwards step, an interval later counts from where the clock now is.
        c.resume(); advance(3_000)
        XCTAssertEqual(c.elapsedWholeSeconds(), 3)
    }
}
