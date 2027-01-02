// ImHereModelScanTests.swift
// ShowUp · `ImHereModel`: the scan (O, P) and "{name} is here" (K → L → J) (SHOWUP-211). The second third of Android's
// `ImHereViewModelTest.kt`, case for case; the harness says how the suites wait.

import XCTest
@testable import ShowUpWelcome

final class ImHereModelScanTests: ImHereModelHarness {

    // MARK: O · P: the scan

    func testAValidScanConfirmsBothMetForAFactAndShowsQ() async {
        now = imHereMeet.addingTimeInterval(45 * 60) // after + 30: the scan still works
        let m = ready(imHereBlock(partnerHere: true))
        XCTAssertTrue(m.openScanner())
        XCTAssertTrue(m.ui.scanning)
        XCTAssertTrue(m.scan("  \(imHereTestToken)\n"))
        XCTAssertTrue(m.ui.busy)
        XCTAssertFalse(m.scan("another"), "nothing more while one is on its way")
        await eventually("Q") { m.ui.popup == .bothHere }
        let scanned = await scans()
        XCTAssertEqual(scanned, [imHereTestToken])
        XCTAssertEqual(m.ui.state, .both)
        XCTAssertTrue(m.ui.met)
        XCTAssertFalse(m.ui.busy)
        XCTAssertEqual(analytics.names(), [])
    }

    func testShowMyCodeOpensOnlyAfterTheWindowAndWithoutAnOwnImHere() async {
        let m = ready()
        XCTAssertFalse(m.showMyCode(), "inside the window")
        now = imHereMeet.addingTimeInterval(34 * 60)
        XCTAssertTrue(m.showMyCode())
        XCTAssertEqual(m.ui.popup, .qrClosed)
        await eventually("the code") { m.ui.code == .ready(imHereTestToken) }
        let sent = await taps()
        XCTAssertEqual(sent, [], "no I'm here is stored")
        XCTAssertFalse(m.openPartnerGuard(), "the other person is not confirmed from here")
        XCTAssertFalse(ready(imHereBlock(.you)).showMyCode(), "your own I'm here is stored")
    }

    func testAWrongCodeIsPNothingStoredAndTryAgainScansAgain() async {
        await store.queueScans([.refused(.badCode)])
        let m = ready()
        m.openScanner()
        m.scan("someone-else's")
        await eventually("P") { m.ui.popup == .scanFailed }
        XCTAssertEqual(m.ui.state, ImHereState.none)
        XCTAssertFalse(m.ui.scanning)
        XCTAssertEqual(lines, [failedLine(.scanFailed)])
        m.retry()
        XCTAssertEqual(m.ui.popup, .scanner)
        XCTAssertTrue(m.ui.scanning)
    }

    func testAnEmptyOrOverlongCodeIsPAtOnceWithNoCall() async {
        let m = ready()
        m.openScanner()
        m.scan("   ")
        XCTAssertEqual(m.ui.popup, .scanFailed)
        m.retry()
        m.scan(String(repeating: "x", count: maxCodeLength + 1))
        XCTAssertEqual(m.ui.popup, .scanFailed)
        await letCancelledWorkUnwind()
        let scanned = await scans()
        XCTAssertEqual(scanned, [])
        XCTAssertEqual(lines, [failedLine(.scanFailed), failedLine(.scanFailed)])
    }

    func testAScanThatDidNotReachTheServerIsFAndTryAgainResendsTheSameCode() async {
        await store.queueScans([.failed(.network)])
        let m = ready()
        m.openScanner()
        m.scan(imHereTestToken)
        await eventually("F") { m.ui.popup == .notSaved }
        XCTAssertEqual(lines, [failedLine(.notSaved)])
        m.retry()
        await eventually("Q") { m.ui.popup == .bothHere }
        let scanned = await scans()
        let readCount = await reads()
        XCTAssertEqual(scanned, [imHereTestToken, imHereTestToken])
        XCTAssertEqual(readCount, 0)
    }

    func testAScanBeforeTheWindowOrOnAnEndedDateClosesQuietlyAndReadsAgain() async {
        await store.queueScans([.refused(.outsideWindow)])
        let m = ready()
        m.openScanner()
        m.scan(imHereTestToken)
        await eventually("the date read again") { self.rereads == 1 }
        XCTAssertNil(m.ui.popup)
        XCTAssertEqual(analytics.names(), [])
    }

    func testACodeIsTakenOnlyWhileTheScannerIsUpAndTheScannerNotOnceBothAreHere() async {
        let m = ready()
        XCTAssertFalse(m.scan(imHereTestToken))
        let both = ready(imHereBlock(.both))
        ledger.markSeen("d1")
        both.close()
        XCTAssertFalse(both.openScanner())
        await letCancelledWorkUnwind()
        let scanned = await scans()
        XCTAssertEqual(scanned, [])
    }

    func testTheScannersCancelDropsAScanOnItsWayAndTheNextReadShowsWhatItStored() async {
        await store.holdRequests(on: gate)
        let m = ready()
        m.openScanner()
        m.scan(imHereTestToken)
        await eventually("the scan reached the store") { await self.scans().count == 1 }
        m.close()
        XCTAssertNil(m.ui.popup)
        XCTAssertFalse(m.ui.busy)
        await gate.open()
        await letCancelledWorkUnwind()
        XCTAssertNil(m.ui.popup)
        m.bind(imHereDate(imHere: imHereBlock(.both, met: true)))
        XCTAssertEqual(m.ui.popup, .bothHere)
    }

    // MARK: K → L → J

    func testKsButtonIsLWithYourCodeAndOnlyAfterYourOwnImHere() async {
        let none = ready()
        XCTAssertFalse(none.partnerArrived())
        let m = ready(imHereBlock(.you))
        XCTAssertTrue(m.partnerArrived())
        XCTAssertEqual(m.ui.popup, .qrArrived)
        await eventually("the code") { m.ui.code == .ready(imHereTestToken) }
        XCTAssertEqual(lines, [codeShownLine(.partnerHere)])
    }

    func testJOpensFromHsAndLsLinkOnlyWithItsEvent() async {
        let m = ready(imHereBlock(.you))
        XCTAssertFalse(m.openPartnerGuard(), "not from the bare footer")
        m.partnerArrived()
        let before = analytics.entries.count
        XCTAssertTrue(m.openPartnerGuard())
        XCTAssertEqual(m.ui.popup, .partnerGuard)
        XCTAssertEqual(linesAfter(before), [partnerShownLine()])

        let first = ready()
        first.tap(.dateScreen)
        await eventually("H") { first.ui.popup == .qrFirst }
        XCTAssertTrue(first.openPartnerGuard())
    }

    func testYesConfirmsTheOtherPersonMetForAFactQAndThereIsNoUndo() async {
        let m = ready(imHereBlock(.you))
        m.partnerArrived()
        m.openPartnerGuard()
        XCTAssertTrue(m.confirmPartner())
        XCTAssertTrue(m.ui.busy)
        XCTAssertFalse(m.confirmPartner())
        await eventually("Q") { m.ui.popup == .bothHere }
        let confirmCount = await confirms()
        XCTAssertEqual(confirmCount, 1)
        XCTAssertEqual(m.ui.state, .both)
        XCTAssertTrue(m.ui.met)
        XCTAssertEqual(m.ui.footer, .statusBoth)
        // A stale read never takes it back.
        m.close()
        m.bind(imHereDate(imHere: imHereBlock(.you)))
        XCTAssertEqual(m.ui.state, .both)
        XCTAssertTrue(m.ui.met)
    }

    func testNotYetClosesJAndStoresNothingWithNoEvent() async {
        let m = ready(imHereBlock(.you))
        m.partnerArrived()
        m.openPartnerGuard()
        let before = analytics.entries.count
        m.notYet()
        XCTAssertNil(m.ui.popup)
        await letCancelledWorkUnwind()
        let confirmCount = await confirms()
        XCTAssertEqual(confirmCount, 0)
        XCTAssertEqual(m.ui.state, .you)
        XCTAssertEqual(linesAfter(before), [])
    }

    func testAConfirmThatDidNotReachTheServerIsFAndTryAgainResendsIt() async {
        await store.queueConfirms([.failed(.network)])
        let m = ready(imHereBlock(.you))
        m.partnerArrived()
        m.openPartnerGuard()
        let before = analytics.entries.count
        m.confirmPartner()
        await eventually("F") { m.ui.popup == .notSaved }
        XCTAssertEqual(m.ui.state, .you)
        XCTAssertEqual(linesAfter(before), [failedLine(.notSaved)])
        m.retry()
        await eventually("Q") { m.ui.popup == .bothHere }
        let confirmCount = await confirms()
        XCTAssertEqual(confirmCount, 2)
    }

    func testAConfirmTheServerRefusesAsNotYetHereClosesQuietlyAndReadsAgain() async {
        await store.queueConfirms([.refused(.notYetHere)])
        let m = ready(imHereBlock(.you))
        m.partnerArrived()
        m.openPartnerGuard()
        m.confirmPartner()
        await eventually("the date read again") { self.rereads == 1 }
        XCTAssertNil(m.ui.popup)
    }
}
