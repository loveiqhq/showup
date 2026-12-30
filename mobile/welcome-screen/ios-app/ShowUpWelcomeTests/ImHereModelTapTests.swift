// ImHereModelTapTests.swift
// ShowUp · `ImHereModel`: the bar on the phone's clock, the tap through D to H, Q, E, F or G, Try again, and Show your
// code instead (SHOWUP-211). The first third of Android's `ImHereViewModelTest.kt`, case for case; the harness says how
// the suites wait.

import XCTest
@testable import ShowUpWelcome

final class ImHereModelTapTests: ImHereModelHarness {

    // MARK: A · B · C: the bar on the phone's clock

    func testTheBarFollowsThePhonesClockBothEdgesInclusiveWithNoEvent() {
        now = imHereMeet.addingTimeInterval(-10 * 60 - 1) // 18:49:59 Berlin
        let m = ready()
        XCTAssertEqual(m.ui.window, .before)
        XCTAssertFalse(m.ui.canTap)
        XCTAssertEqual(m.ui.footer, .bar)
        now = imHereMeet.addingTimeInterval(-10 * 60)
        m.tick()
        XCTAssertEqual(m.ui.window, .open)
        XCTAssertTrue(m.ui.canTap)
        now = imHereMeet.addingTimeInterval(30 * 60)
        m.tick()
        XCTAssertEqual(m.ui.window, .open)
        now = imHereMeet.addingTimeInterval(30 * 60 + 1)
        m.tick()
        XCTAssertEqual(m.ui.window, .closed)
        XCTAssertFalse(m.ui.canTap)
        XCTAssertEqual(analytics.names(), [])
    }

    func testATapOutsideTheWindowDoesNothingAtAll() async {
        now = imHereMeet.addingTimeInterval(-11 * 60)
        let m = ready()
        XCTAssertFalse(m.tap(.dateScreen))
        now = imHereMeet.addingTimeInterval(31 * 60)
        m.tick()
        XCTAssertFalse(m.tap(.dateScreen))
        await letCancelledWorkUnwind()
        XCTAssertNil(m.ui.popup)
        let readCount = await reads()
        let sent = await taps()
        XCTAssertEqual(readCount, 0)
        XCTAssertEqual(sent, [])
        XCTAssertEqual(analytics.names(), [])
    }

    func testATimeChangeMovesTheWindow() {
        let m = ready()
        XCTAssertEqual(m.ui.window, .open)
        let later = imHereMeet.addingTimeInterval(3_600)
        m.bind(imHereDate(imHere: imHereBlock(meetAt: later), meetAt: later))
        XCTAssertEqual(m.ui.window, .before)
        XCTAssertFalse(m.tap(.dateScreen))
    }

    func testATapOnceYourOwnImHereIsStoredDoesNothing() {
        let m = ready(imHereBlock(.you))
        XCTAssertFalse(m.tap(.chatChip))
        XCTAssertEqual(m.ui.footer, .statusWaiting)
        XCTAssertEqual(analytics.names(), [])
    }

    // MARK: tap → D → H / Q / E / F / G

    func testTapIsDAtOnceWithItsEventThenTheFixIsSentAndTheFirstToTapSeesHWithTheCode() async {
        let m = ready()
        XCTAssertTrue(m.tap(.coordinateCard))
        XCTAssertEqual(m.ui.popup, .locating)
        XCTAssertEqual(lines, [submittedLine(.coordinateCard)])
        await eventually("H with the code") { m.ui.popup == .qrFirst && m.ui.code == .ready(imHereTestToken) }
        let sent = await taps()
        XCTAssertEqual(sent, [FakeImHereStore.Tap(dateId: "d1", fix: imHereTestFix, entry: .coordinateCard, clientTime: now,
                                                  clientId: "id-1")])
        XCTAssertEqual(m.ui.state, .you)
        XCTAssertEqual(m.ui.footer, .statusWaiting)
        XCTAssertEqual(lines, [submittedLine(.coordinateCard), codeShownLine(.first)])
    }

    func testTheSecondGpsTapIsBothQOnceAndMetStaysFalse() async {
        await store.queueTaps([.stored(imHereBlock(.both, iceBreakerId: "ib_007"))])
        let m = ready(imHereBlock(partnerHere: true))
        m.tap(.dateScreen)
        await eventually("Q") { m.ui.popup == .bothHere }
        XCTAssertEqual(m.ui.state, .both)
        XCTAssertFalse(m.ui.met)
        XCTAssertEqual(m.ui.iceBreakerId, "ib_007")
        XCTAssertTrue(ledger.seen("d1"))
        XCTAssertEqual(m.ui.footer, .statusBoth)
        XCTAssertEqual(lines, [submittedLine()])
    }

    func testNoFixIsETheServerIsNeverCalledAndTheStateIsAsItWas() async {
        await reader.setAnswer { nil }
        let m = ready()
        m.tap(.dateScreen)
        await eventually("E") { m.ui.popup == .noFix }
        XCTAssertEqual(m.ui.state, ImHereState.none)
        let sent = await taps()
        XCTAssertEqual(sent, [])
        XCTAssertEqual(lines, [submittedLine(), failedLine(.noFix)])
    }

    func testAFixThatTakesLongerThanTheBoundIsEAndALateOneIsDropped() async {
        // The reader outlasts the bound; the model cancels it, and whatever it then returns is ignored.
        await reader.setAnswer {
            try? await Task.sleep(nanoseconds: 60_000_000_000)
            return imHereTestFix
        }
        let m = ready(fixTimeoutMs: 80)
        m.tap(.dateScreen)
        XCTAssertEqual(m.ui.popup, .locating)
        await eventually("E") { m.ui.popup == .noFix }
        await letCancelledWorkUnwind()
        let sent = await taps()
        XCTAssertEqual(sent, [])
    }

    func testMoreThan50mIsGAndNothingIsStored() async {
        await store.queueTaps([.refused(.tooFar)])
        let m = ready()
        m.tap(.dateScreen)
        await eventually("G") { m.ui.popup == .tooFar }
        XCTAssertEqual(m.ui.state, ImHereState.none)
        XCTAssertEqual(lines, [submittedLine(), failedLine(.tooFar)])
    }

    func testNoAnswerOrAFailingOneIsF() async {
        await store.queueTaps([.failed(.network), .failed(.server)])
        let m = ready()
        m.tap(.dateScreen)
        await eventually("F") { m.ui.popup == .notSaved }
        m.retry()
        await eventually("F again") {
            let sent = await self.taps()
            return sent.count == 2 && m.ui.popup == .notSaved
        }
        XCTAssertEqual(m.ui.state, ImHereState.none)
        XCTAssertEqual(lines, [submittedLine(), failedLine(.notSaved), submittedLine(), failedLine(.notSaved)])
    }

    func testTheServersClockRefusingTheTapShowsNoErrorSheetAndReadsTheDateAgain() async {
        await store.queueTaps([.refused(.outsideWindow)])
        let m = ready()
        m.tap(.dateScreen)
        await eventually("the date read again") { self.rereads == 1 }
        XCTAssertNil(m.ui.popup)
        XCTAssertEqual(lines, [submittedLine()])
    }

    func testADateThatEndedUnderTheSheetClosesItAndReadsTheDateAgain() async {
        await store.queueTaps([.refused(.notActive)])
        let m = ready()
        m.tap(.dateScreen)
        await eventually("the date read again") { self.rereads == 1 }
        XCTAssertNil(m.ui.popup)
    }

    func testCancelOnDDropsTheReadAndNothingIsSent() async {
        await reader.setAnswer {
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            return imHereTestFix
        }
        let m = ready()
        m.tap(.dateScreen)
        m.close()
        XCTAssertNil(m.ui.popup)
        await letCancelledWorkUnwind()
        XCTAssertNil(m.ui.popup)
        let sent = await taps()
        XCTAssertEqual(sent, [])
        XCTAssertEqual(lines, [submittedLine()])
    }

    // MARK: Try again

    func testTryAgainOnGIsANewCheckUnderANewTapIdFromTheSameEntry() async {
        await store.queueTaps([.refused(.tooFar)])
        let m = ready()
        m.tap(.report)
        await eventually("G") { m.ui.popup == .tooFar }
        m.retry()
        await eventually("H") { m.ui.popup == .qrFirst }
        let sent = await taps()
        let readCount = await reads()
        XCTAssertEqual(sent.map(\.clientId), ["id-1", "id-2"])
        XCTAssertEqual(sent.map(\.entry), [.report, .report])
        XCTAssertEqual(readCount, 2)
        XCTAssertEqual(lines, [submittedLine(.report), failedLine(.tooFar), submittedLine(.report), codeShownLine(.first)])
    }

    func testTryAgainOnEReadsThePlaceAgainUnderANewTapId() async {
        await reader.setAnswer { nil }
        let m = ready()
        m.tap(.dateScreen)
        await eventually("E") { m.ui.popup == .noFix }
        await reader.setAnswer { imHereTestFix }
        m.retry()
        await eventually("H") { m.ui.popup == .qrFirst }
        let sent = await taps()
        XCTAssertEqual(sent.map(\.clientId), ["id-2"])
    }

    func testTheSecondGpsTapWithQAlreadySeenOnThisDeviceClosesD() async {
        ledger.markSeen("d1")
        await store.queueTaps([.stored(imHereBlock(.both))])
        let m = ready(imHereBlock(partnerHere: true))
        m.tap(.dateScreen)
        await eventually("both") { m.ui.state == .both }
        XCTAssertNil(m.ui.popup)
    }

    func testTryAgainOnFReadsThePlaceAgainAndResendsTheSameTap() async {
        await store.queueTaps([.failed(.network)])
        let m = ready()
        m.tap(.dateScreen)
        await eventually("F") { m.ui.popup == .notSaved }
        m.retry()
        await eventually("H") { m.ui.popup == .qrFirst }
        let sent = await taps()
        let readCount = await reads()
        XCTAssertEqual(sent.map(\.clientId), ["id-1", "id-1"])
        XCTAssertEqual(readCount, 2)
        XCTAssertEqual(m.ui.state, .you)
    }

    func testTryAgainAfterTheWindowClosedClosesTheSheetAndSendsNothing() async {
        await store.queueTaps([.refused(.tooFar)])
        now = imHereMeet.addingTimeInterval(29 * 60)
        let m = ready()
        m.tap(.dateScreen)
        await eventually("G") { m.ui.popup == .tooFar }
        let before = analytics.entries.count
        now = imHereMeet.addingTimeInterval(31 * 60)
        m.retry()
        await letCancelledWorkUnwind()
        XCTAssertNil(m.ui.popup)
        XCTAssertEqual(m.ui.window, .closed)
        let sent = await taps()
        XCTAssertEqual(sent.count, 1)
        XCTAssertEqual(linesAfter(before), [])
    }

    func testACheckThatFailsAfterTheOtherPersonConfirmedYouShowsQNeverAnErrorOverIt() async {
        let gate = self.gate
        await reader.setAnswer {
            await gate.wait()
            return nil
        }
        let m = ready()
        XCTAssertTrue(m.tap(.dateScreen))
        await eventually("the location asked for") { await self.reads() == 1 }
        m.bind(imHereDate(imHere: imHereBlock(.both, met: true)))
        XCTAssertEqual(m.ui.popup, .locating)
        await gate.open()
        await eventually("Q") { m.ui.popup == .bothHere }
        XCTAssertEqual(lines, [submittedLine()])
    }

    func testATapStoredWithItsAnswerLostShowsHWhenAReadAlreadyBroughtIt() async {
        let gate = self.gate
        await reader.setAnswer {
            await gate.wait()
            return nil
        }
        let m = ready()
        XCTAssertTrue(m.tap(.dateScreen))
        await eventually("the location asked for") { await self.reads() == 1 }
        m.bind(imHereDate(imHere: imHereBlock(.you)))
        await gate.open()
        await eventually("H") { m.ui.popup == .qrFirst }
        XCTAssertEqual(lines, [submittedLine(), codeShownLine(.first)])
    }

    // MARK: the tap's time (window edges, 8 Dec 2026)

    func testASlowFixAcrossTheWindowsCloseStillSendsTheInstantOfTheTap() async {
        let tappedAt = imHereMeet.addingTimeInterval(30 * 60 - 5) // 19:29:55 Berlin
        now = tappedAt
        await holdTheRead()
        let m = ready()
        XCTAssertTrue(m.tap(.dateScreen))
        await eventually("the location asked for") { await self.reads() == 1 }
        now = imHereMeet.addingTimeInterval(30 * 60 + 1) // the fix lands at 19:30:01
        await gate.open()
        await eventually("H") { m.ui.popup == .qrFirst }
        let sent = await taps()
        XCTAssertEqual(sent, [FakeImHereStore.Tap(dateId: "d1", fix: imHereTestFix, entry: .dateScreen,
                                                  clientTime: tappedAt, clientId: "id-1")])
    }

    func testTryAgainOnFResendsTheTapsOwnTimeAndIdAfterTheWindowClosedToo() async {
        let tappedAt = imHereMeet.addingTimeInterval(30 * 60 - 10) // 19:29:50 Berlin
        now = tappedAt
        await store.queueTaps([.failed(.network)])
        let m = ready()
        m.tap(.chatChip)
        await eventually("F") { m.ui.popup == .notSaved }
        now = imHereMeet.addingTimeInterval(30 * 60 + 5) // 19:30:05: closed on the phone, 15 s from the tap
        m.tick()
        XCTAssertEqual(m.ui.window, .closed)
        m.retry()
        await eventually("H") { m.ui.popup == .qrFirst }
        let sent = await taps()
        XCTAssertEqual(sent.map(\.clientId), ["id-1", "id-1"])
        XCTAssertEqual(sent.map(\.clientTime), [tappedAt, tappedAt])
        XCTAssertEqual(sent.map(\.entry), [.chatChip, .chatChip])
        XCTAssertEqual(m.ui.state, .you)
    }

    func testTryAgainOnEOrGIsANewTapAtANewTime() async {
        let tappedAt = now
        await reader.setAnswer { nil }
        await store.queueTaps([.refused(.tooFar)])
        let m = ready()
        m.tap(.dateScreen)
        await eventually("E") { m.ui.popup == .noFix }
        await reader.setAnswer { imHereTestFix }
        now = tappedAt.addingTimeInterval(20)
        m.retry()
        await eventually("G") { m.ui.popup == .tooFar }
        now = tappedAt.addingTimeInterval(40)
        m.retry()
        await eventually("H") { m.ui.popup == .qrFirst }
        let sent = await taps()
        XCTAssertEqual(sent.map(\.clientId), ["id-2", "id-3"])
        XCTAssertEqual(sent.map(\.clientTime), [tappedAt.addingTimeInterval(20), tappedAt.addingTimeInterval(40)])
    }

    func testThePhoneChecksTheWindowAtTheTapNotAtFsResendTheServerDecidesThat() async {
        now = imHereMeet.addingTimeInterval(30 * 60 - 10)
        await store.queueTaps([.failed(.network), .refused(.outsideWindow)])
        let m = ready()
        m.tap(.dateScreen)
        await eventually("F") { m.ui.popup == .notSaved }
        let before = analytics.entries.count
        now = imHereMeet.addingTimeInterval(32 * 60) // past the close, and more than 60 s from the tap
        m.retry()
        XCTAssertEqual(m.ui.popup, .locating)
        // The resend left the phone and the server's clock refused it: D closes quietly, the date is read again.
        await eventually("the date read again") { self.rereads == 1 }
        let sent = await taps()
        XCTAssertEqual(sent.count, 2)
        XCTAssertNil(m.ui.popup)
        XCTAssertEqual(linesAfter(before), [submittedLine(minutes: 32)])
    }

    func testNotNowClosesEFOrGAndStoresNothing() async {
        await reader.setAnswer { nil }
        let m = ready()
        m.tap(.dateScreen)
        await eventually("E") { m.ui.popup == .noFix }
        m.close()
        XCTAssertNil(m.ui.popup)
        XCTAssertEqual(m.ui.state, ImHereState.none)
        XCTAssertEqual(m.ui.footer, .bar)
    }

    // MARK: Show your code instead (E, G → I)

    func testShowYourCodeInsteadIsIWithoutConfirmingYou() async {
        await reader.setAnswer { nil }
        let m = ready()
        m.tap(.dateScreen)
        await eventually("E") { m.ui.popup == .noFix }
        let before = analytics.entries.count
        m.alternative()
        XCTAssertEqual(m.ui.popup, .qrFallback)
        XCTAssertEqual(m.ui.state, ImHereState.none)
        await eventually("the code") { m.ui.code == .ready(imHereTestToken) }
        XCTAssertEqual(linesAfter(before), [codeShownLine(.fallback)])
        // The other person scans it: the refresh says both, met -- Q.
        m.bind(imHereDate(imHere: imHereBlock(.both, met: true)))
        XCTAssertEqual(m.ui.popup, .bothHere)
        XCTAssertTrue(m.ui.met)
    }

    func testOnceTheOtherPersonIsHereEAndGOfferTheScanInstead() async {
        await store.queueTaps([.refused(.tooFar)])
        let m = ready(imHereBlock(partnerHere: true))
        m.tap(.coordinateCard)
        await eventually("G") { m.ui.popup == .tooFar }
        XCTAssertTrue(m.ui.partnerHere)
        let before = analytics.entries.count
        m.alternative()
        XCTAssertEqual(m.ui.popup, .scanner)
        XCTAssertEqual(linesAfter(before), [])
    }
}
