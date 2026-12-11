// QrCameraTests.swift
// ShowUp · the scanner's camera, the half a test can run with no camera (SHOWUP-211, the 6b review's I1): one start per
// opening and only while the scanner is up, a stop on every close, and the starts and stops run in the order sent -- a
// stop sent while a start is still blocking runs after it, so a quick ✕ cannot leave the camera on. The device half
// (the green indicator going out) is on the device list.

import XCTest
import os
@testable import ShowUpWelcome

@MainActor
final class QrCameraTests: XCTestCase {
    func testOneStartPerOpeningOnlyWhileTheScannerIsUpAndAStopOnEveryClose() {
        var life = QrCameraLifecycle()
        XCTAssertNil(life.grant(), "not up yet: a permission answered before the scanner opened starts nothing")
        life.begin()
        XCTAssertEqual(life.grant(), .start)
        XCTAssertNil(life.grant(), "a second grant (the alert's return to active) starts nothing")
        XCTAssertEqual(life.close(), .stop)
        XCTAssertNil(life.grant(), "answered after the scanner left: nothing")
        XCTAssertEqual(life.close(), .stop, "a stop is always safe")
        life.begin()
        XCTAssertEqual(life.grant(), .start, "opened again, it starts again")
    }

    func testAStopSentWhileAStartIsStillBlockingRunsAfterIt() async {
        let log = OSAllocatedUnfairLock(initialState: [String]())
        let runner = QrCameraRunner(start: {
            // `startRunning` blocks for a while on a phone.
            Thread.sleep(forTimeInterval: 0.2)
            log.withLock { $0.append("start") }
        }, stop: { log.withLock { $0.append("stop") } })
        runner.send(.start)
        runner.send(.stop)
        await runner.drained()
        XCTAssertEqual(log.withLock { $0 }, ["start", "stop"])
    }

    func testANewLineWaitsForTheLastOnesStop() async {
        let log = OSAllocatedUnfairLock(initialState: [String]())
        let runner = QrCameraRunner(start: { log.withLock { $0.append("start") } }, stop: {
            Thread.sleep(forTimeInterval: 0.2)
            log.withLock { $0.append("stop") }
        })
        runner.send(.start)
        runner.send(.stop)
        runner.finish()
        runner.send(.start)
        await runner.drained()
        XCTAssertEqual(log.withLock { $0 }, ["start", "stop", "start"])
    }
}
