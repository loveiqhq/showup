// QrScanSessionTests.swift
// ShowUp · camera reads to one scan(token): only while scanning, read at most every 150 ms, the same code not sent twice
// inside 2 s (SHOWUP-211). Android's `QrScanSessionTest.kt`, case for case; its analyzer case has no twin (the iOS
// camera hands over text, not planes).

import XCTest
@testable import ShowUpWelcome

@MainActor
final class QrScanSessionTests: XCTestCase {
    private var now: Int64 = 1_000
    private var accepting = true
    private var delivered: [String] = []
    private var answers: [String?] = []
    private var reads = 0

    private func session() -> QrScanSession {
        QrScanSession(now: { [unowned self] in self.now }, accepting: { [unowned self] in self.accepting },
                      deliver: { [unowned self] in self.delivered.append($0) })
    }

    /// One frame whose read is the next queued answer (nil when none is queued), counted.
    @discardableResult
    private func frame(_ s: QrScanSession) -> Bool {
        s.onFrame {
            reads += 1
            return answers.isEmpty ? nil : answers.removeFirst()
        }
    }

    func testNothingIsReadWhileTheScannerTakesNoCode() {
        let s = session()
        accepting = false
        answers = ["code"]
        XCTAssertFalse(frame(s))
        XCTAssertEqual(reads, 0)
        XCTAssertEqual(delivered, [])
    }

    func testACodeIsDeliveredOnceTrimmedAndAFrameWithNoneDeliversNothing() {
        let s = session()
        answers = [nil]
        XCTAssertFalse(frame(s))
        now += scanDecodeIntervalMs
        answers = ["  code\n"]
        XCTAssertTrue(frame(s))
        XCTAssertEqual(delivered, ["code"])
        now += scanDecodeIntervalMs
        answers = ["   "]
        XCTAssertFalse(frame(s))
        XCTAssertEqual(delivered, ["code"])
    }

    func testFramesInside150msOfTheLastReadAreSkipped() {
        let s = session()
        answers = [nil, "code"]
        frame(s)
        now += scanDecodeIntervalMs - 1
        XCTAssertFalse(frame(s))
        XCTAssertEqual(reads, 1)
        now += 1
        XCTAssertTrue(frame(s))
        XCTAssertEqual(reads, 2)
    }

    func testTheSameCodeIsNotSentAgainInside2sAnotherCodeIs() {
        let s = session()
        answers = ["code"]
        XCTAssertTrue(frame(s))
        now += 1_000
        answers = ["code"]
        XCTAssertFalse(frame(s))
        now += 200
        answers = ["other"]
        XCTAssertTrue(frame(s))
        now += 200
        answers = ["code"]
        XCTAssertTrue(frame(s), "other came between")
        now += scanRepeatMs
        answers = ["code"]
        XCTAssertTrue(frame(s))
        XCTAssertEqual(delivered, ["code", "other", "code", "code"])
    }

    func testResetLetsTheSameCodeThroughAtOnce() {
        let s = session()
        answers = ["code"]
        frame(s)
        s.reset()
        answers = ["code"]
        XCTAssertTrue(frame(s))
        XCTAssertEqual(delivered, ["code", "code"])
    }

    func testTheSessionDeliversToTheModelWhichTakesOneCodeAndGoesBusy() throws {
        var calls: [String] = []
        var scanning = true
        let s = QrScanSession(now: { [unowned self] in self.now }, accepting: { scanning }, deliver: {
            calls.append($0)
            scanning = false
        })
        let token = sampleToken(3)
        let size = 43 * 5
        let code = try ImHereQr.image(try ImHereQr.encode(token), sizePx: size, quietModules: 3, dark: qrInk, light: qrWhite)
        XCTAssertTrue(s.onFrame { ImHereQr.decode(code) })
        now += scanDecodeIntervalMs
        XCTAssertFalse(s.onFrame { ImHereQr.decode(code) })
        XCTAssertEqual(calls, [token])
    }

    func testTheSessionFeedsARealModelOneCode() async {
        // The host's wiring: `accepting` is the model's `scanning`, `deliver` its `scan`. The store holds the request, so
        // the model stays busy and the next frame is not read.
        let store = FakeImHereStore()
        let gate = ReadGate()
        await store.holdRequests(on: gate)
        let model = ImHereModel(store: store, reader: FakeImHereFixReader(), ledger: InMemoryBothHereLedger(),
                                clock: { imHereMeet.addingTimeInterval(-5 * 60) })
        model.bind(imHereDate())
        model.openScanner()
        let s = QrScanSession(now: { [unowned self] in self.now }, accepting: { model.ui.scanning },
                              deliver: { model.scan($0) })
        XCTAssertTrue(s.onFrame { "  \(imHereTestToken)  " })
        XCTAssertTrue(model.ui.busy)
        now += scanRepeatMs
        XCTAssertFalse(s.onFrame { imHereTestToken }, "busy: the scanner takes nothing")
        await gate.open()
        await eventually("Q") { model.ui.popup == .bothHere }
        let scanned = await store.scans
        XCTAssertEqual(scanned, [imHereTestToken])
    }
}
