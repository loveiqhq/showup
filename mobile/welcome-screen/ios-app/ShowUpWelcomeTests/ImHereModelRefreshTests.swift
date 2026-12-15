// ImHereModelRefreshTests.swift
// ShowUp · `ImHereModel`: what a read changes (the other phone's tap, scan or confirm), the code, the 5 s refresh, and
// what is never sent (SHOWUP-211). The last third of Android's `ImHereViewModelTest.kt`, case for case, plus the date
// going under a sheet (Android's `PartnerEndedRoutingTest` case); the harness says how the suites wait.

import XCTest
@testable import ShowUpWelcome

final class ImHereModelRefreshTests: ImHereModelHarness {

    // MARK: the refresh: the other phone's tap, scan or confirm

    func testTheOtherPersonsScanOfYourCodeReplacesHWithQOncePerDevice() async {
        let m = ready()
        m.tap(.dateScreen)
        await eventually("H") { m.ui.popup == .qrFirst }
        m.bind(imHereDate(imHere: imHereBlock(.both, met: true)))
        XCTAssertEqual(m.ui.popup, .bothHere)
        m.close()
        m.bind(imHereDate(imHere: imHereBlock(.both, met: true)))
        XCTAssertNil(m.ui.popup)
        // A new model on the same device (the app reopened): Q is not shown again.
        let reopened = ready(imHereBlock(.both, met: true))
        XCTAssertNil(reopened.ui.popup)
    }

    func testBothByGpsWhileTheAppWasAwayIsQOnTheNextOpenMetFalse() {
        let m = ready(imHereBlock(.both))
        XCTAssertEqual(m.ui.popup, .bothHere)
        XCTAssertFalse(m.ui.met)
    }

    func testAReadNeverInterruptsACheckOrARequestOnItsWay() async {
        await holdTheRead()
        let m = ready(fixTimeoutMs: 60_000)
        m.tap(.dateScreen)
        await eventually("the read started") { await self.reads() == 1 }
        m.bind(imHereDate(imHere: imHereBlock(.both, met: true)))
        XCTAssertEqual(m.ui.popup, .locating)
        // The tap lands: the server answers the stored state (both), and Q shows then.
        await store.queueTaps([.stored(imHereBlock(.both, met: true))])
        await gate.open()
        await eventually("Q") { m.ui.popup == .bothHere }
    }

    func testALostAnswerUnderFThatDidStoreShowsHOnTheNextRead() async {
        await store.queueTaps([.failed(.network)])
        let m = ready()
        m.tap(.dateScreen)
        await eventually("F") { m.ui.popup == .notSaved }
        let before = analytics.entries.count
        m.bind(imHereDate(imHere: imHereBlock(.you)))
        XCTAssertEqual(m.ui.popup, .qrFirst)
        XCTAssertEqual(linesAfter(before), [codeShownLine(.first)])
    }

    func testFAfterAFailedYesStaysFOnTheNextReadWithNoCodeReported() async {
        await store.queueConfirms([.failed(.network)])
        let m = ready(imHereBlock(.you))
        m.partnerArrived()
        m.openPartnerGuard()
        m.confirmPartner()
        await eventually("F") { m.ui.popup == .notSaved }
        let before = analytics.entries.count
        m.bind(imHereDate(imHere: imHereBlock(.you)))
        XCTAssertEqual(m.ui.popup, .notSaved)
        XCTAssertEqual(linesAfter(before), [])
        // Its Try again is still the resend.
        m.retry()
        await eventually("Q") { m.ui.popup == .bothHere }
        let confirmCount = await confirms()
        XCTAssertEqual(confirmCount, 2)
    }

    func testFAfterAFailedScanStaysFOnTheNextReadWithNoCodeReported() async {
        await store.queueScans([.failed(.network)])
        let m = ready(imHereBlock(.you))
        m.openScanner()
        m.scan(imHereTestToken)
        await eventually("F") { m.ui.popup == .notSaved }
        let before = analytics.entries.count
        m.bind(imHereDate(imHere: imHereBlock(.you)))
        XCTAssertEqual(m.ui.popup, .notSaved)
        XCTAssertEqual(linesAfter(before), [])
        let codeCount = await codes()
        XCTAssertEqual(codeCount, 0)
        m.retry()
        await eventually("Q") { m.ui.popup == .bothHere }
        let scanned = await scans()
        XCTAssertEqual(scanned, [imHereTestToken, imHereTestToken])
    }

    func testFactsOnlyMoveForwardAndAnotherDateStartsClean() {
        let m = ready(imHereBlock(.you))
        m.bind(imHereDate(imHere: imHereBlock(ImHereState.none)))
        XCTAssertEqual(m.ui.state, .you)
        m.bind(imHereDate(id: "d2", imHere: imHereBlock(ImHereState.none)))
        XCTAssertEqual(m.ui.state, ImHereState.none)
        XCTAssertNil(m.ui.popup)
        XCTAssertEqual(m.ui.code, QrCode.none)
    }

    func testTheDateGoneUnderACheckClosesItAndNothingMoreReachesTheStore() async {
        await holdTheRead()
        let m = ready(fixTimeoutMs: 60_000)
        m.tap(.dateScreen)
        await eventually("the read started") { await self.reads() == 1 }
        m.dateGone()
        XCTAssertNil(m.ui.popup)
        await gate.open()
        await letCancelledWorkUnwind()
        let sent = await taps()
        XCTAssertEqual(sent, [])
        XCTAssertNil(m.ui.popup)
        XCTAssertFalse(m.tap(.dateScreen), "no date is held")
    }

    // MARK: the code

    func testACodeThatFailedToLoadIsAskedAgainByTheRefreshAndFetchedOncePerDate() async {
        await store.queueCodes([.failed(.network)])
        let m = ready(imHereBlock(.you))
        m.partnerArrived()
        await eventually("the code failed") { m.ui.code == .failed }
        m.bind(imHereDate(imHere: imHereBlock(.you)))
        await eventually("the code") { m.ui.code == .ready(imHereTestToken) }
        m.close()
        m.partnerArrived()
        await letCancelledWorkUnwind()
        let codeCount = await codes()
        XCTAssertEqual(codeCount, 2)
        XCTAssertEqual(m.ui.code, .ready(imHereTestToken))
        XCTAssertFalse(String(describing: m.ui).contains(imHereTestToken), "the token is never printed")
        XCTAssertFalse(String(reflecting: m.ui).contains(imHereTestToken), "the token is never printed")
    }

    func testRetryCodeAsksAgainOnlyForAFailedCodeOnACodeSheet() async {
        await store.queueCodes([.failed(.server)])
        let m = ready(imHereBlock(.you))
        m.retryCode()
        await letCancelledWorkUnwind()
        var codeCount = await codes()
        XCTAssertEqual(codeCount, 0)
        m.partnerArrived()
        await eventually("the code failed") { m.ui.code == .failed }
        m.retryCode()
        await eventually("the code") { m.ui.code == .ready(imHereTestToken) }
        codeCount = await codes()
        XCTAssertEqual(codeCount, 2)
    }

    func testACodeRefusedBecauseTheDateEndedReadsTheDateAgain() async {
        await store.queueCodes([.refused(.notActive)])
        let m = ready(imHereBlock(.you))
        m.partnerArrived()
        await eventually("the code failed") { m.ui.code == .failed }
        XCTAssertEqual(rereads, 1)
    }

    // MARK: the 5 s refresh

    func testWhileOnScreenTheDateIsReadEvery5sAndNotAfter() async {
        let m = ready()
        m.onScreen(true)
        for expected in 1...3 {
            await eventually("waiting 5 s") { await self.sleeper.pending == 1 }
            await sleeper.step()
            await eventually("read \(expected)") { self.rereads == expected }
        }
        let asked = await sleeper.asked
        XCTAssertEqual(Set(asked), [imHereRefreshMs])
        m.onScreen(false)
        await eventually("the last wait") { await self.sleeper.pending == 1 }
        await sleeper.step()
        await letCancelledWorkUnwind()
        XCTAssertEqual(rereads, 3)
    }

    // MARK: what is never sent

    func testAWholeEveningSendsOnlyTheFourEventsNeverAPlaceACodeOrTheOtherPerson() async {
        await store.queueTaps([.refused(.tooFar)])
        await store.queueScans([.refused(.badCode)])
        let m = ready()
        m.tap(.chatChip)
        await eventually("G") { m.ui.popup == .tooFar }
        m.alternative()
        await eventually("I with the code") { m.ui.code == .ready(imHereTestToken) }
        m.close()
        m.openScanner()
        m.scan(imHereTestToken)
        await eventually("P") { m.ui.popup == .scanFailed }
        m.retry()
        m.close()
        m.tap(.dateScreen)
        await eventually("H") { m.ui.popup == .qrFirst }
        m.openPartnerGuard()
        m.confirmPartner()
        await eventually("Q") { m.ui.popup == .bothHere }
        m.close()
        XCTAssertEqual(m.ui.state, .both)

        let names = analytics.names()
        XCTAssertTrue(Set(names).isSubset(of: Set(ImHereAnalytics.events)), "\(names)")
        for retired in ["arrival_confirm_shown", "arrival_undone", "arrival_confirmed", "screen_viewed"] {
            XCTAssertFalse(names.contains(retired), retired)
        }
        let values = analytics.entries.flatMap { $0.properties.values.map { "\($0)" } }
        XCTAssertFalse(values.contains { $0.contains(imHereTestToken) })
        XCTAssertFalse(values.contains("wrapup"))
        XCTAssertFalse(values.contains { $0.contains("52.5186") || $0.contains("13.3761") || $0 == "8.0" })
        XCTAssertFalse(values.contains("u2"))
    }
}
