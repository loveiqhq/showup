//  DevDateDemoTests.swift
//  ShowUp · the in-memory date server behind Date 05's live States frames (debug only)
//
//  Android twin: `DevDateDemoTest.kt`. What the States page promises: each frame opens in the state its picture
//  shows, at today's times, and every tap then does what the real server would.

#if DEBUG
import os
import XCTest
@testable import ShowUpWelcome

final class DevDateDemoTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_795_251_600) // 2026-11-21T09:00:00Z

    private func demo(_ frame: String, latencyMs: Int = 0) -> DevDateDemo {
        let fixed = now
        return DevDateDemo(frame: frame, clock: { fixed }, latencyMs: latencyMs)
    }

    private func read(_ demo: DevDateDemo) async throws -> ActiveDate {
        guard case .success(.active(let date)) = await demo.active(zone: "Europe/Berlin") else {
            XCTFail("no active date")
            throw CancellationError()
        }
        return date
    }

    private func time(_ at: Date, clientId: String = "c1") -> SuggestRequest {
        SuggestRequest(time: at, entry: .chatChip, clientId: clientId, tz: "Europe/Berlin")
    }

    // ── where each frame opens ──────────────────────────────────────────────────────────────

    func testEveryFrameLandsWhereItsPictureIsDrawn() {
        for f in ["221A", "K"] { XCTAssertEqual(demoLanding(f), .timePicker, f) }
        for f in ["C", "221B", "221C", "221D", "221E", "221G"] + ChatUpdateSamples.frames { XCTAssertEqual(demoLanding(f), .chat, f) }
        for f in ["D", "E", "G", "I", "L", "221F"] { XCTAssertEqual(demoLanding(f), .dateScreen, f) }
    }

    func testTheStatesPageOpensEveryDate05FrameLiveAndEveryOtherAsAPicture() {
        let live = devStates.compactMap { state in devLiveFrame(state).map { "\(state.id)=\($0)" } }
        // 196's frames are named by their letter, 213's and 214's keep the ticket number (the letters would collide).
        var expected: [String] = ChangeSamples.letters.map { "196\($0)=\($0)" }
        expected += (ChatUpdateSamples.frames + ChangeSamples.updateFrames).map { "\($0)=\($0)" }
        expected += DateEndSamples.letters.map { "213\($0)=213\($0)" }
        expected += CancelSamples.letters.map { "214\($0)=214\($0)" }
        // 217's to 219's keep their whole id: the chat variants of C are not letters. 219's alert is a picture.
        expected += ["217A", "217B", "217C", "217D", "217E", "217C-chat",
                     "218A", "218B", "218C", "218D", "218E", "218C-chat", "219A", "219B", "219C", "201", "201-long", "201-three", "201-none"].map { "\($0)=\($0)" }
        // 211's rows are pictures here (Android's are live); 212's are live: A, B, G, J, H, I and D at the end of the scroll.
        expected += ["212A", "212B", "212G", "212J", "212H", "212I", "212D-end"].map { "\($0)=\($0)" }
        // 216's A rows, B and D are live; C is the location step, a picture.
        expected += ["216A", "216A-partner", "216B", "216D"].map { "\($0)=\($0)" }
        // 215's twelve frames and its two walks (Agree, and a request left to expire) are all live.
        expected += (CallOffFrames.ids + ["215-agree", "215-expire"]).map { "\($0)=\($0)" }
        XCTAssertEqual(live, expected)
        XCTAssertNil(devLiveFrame(DevState(id: "217F", ticket: "SHOWUP-217", label: "F")))
        XCTAssertNil(devLiveFrame(DevState(id: "195A", ticket: "SHOWUP-195", label: "A")))
        XCTAssertNil(devLiveFrame(DevState(id: "198G", ticket: "SHOWUP-198", label: "G")))
        XCTAssertNil(devLiveFrame(DevState(id: "196Z", ticket: "SHOWUP-196", label: "Z")))
    }

    // ── each frame's state, at today's times ────────────────────────────────────────────────

    func testTheSheetsClockIsNowWithTheChatOpenOrLocked() async throws {
        let open = try await read(demo("221A"))
        XCTAssertEqual(open.meetAt.timeIntervalSince(now), 78 * 60)
        XCTAssertTrue(open.coordinateOpen)
        XCTAssertTrue(open.changeAllowed)
        XCTAssertEqual(open.change?.slots.count, 10)

        let locked = try await read(demo("I"))
        XCTAssertEqual(locked.meetAt.timeIntervalSince(now), 185 * 60)
        XCTAssertFalse(locked.coordinateOpen)
    }

    func testDHoldsMineAndERequestsLeoniesTime() async throws {
        let d = try await read(demo("D"))
        XCTAssertEqual(d.change?.pending.map(\.byYou), [true])
        XCTAssertNil(d.changeRequest)
        for f in ["E", "L", "221B", "221F"] {
            let e = try await read(demo(f))
            XCTAssertEqual(e.changeRequest?.byYou, false, f)
        }
    }

    func testGIsAgreedWithTheChatOpenAndHIsExpired() async throws {
        let g = try await read(demo("G"))
        XCTAssertEqual(g.change?.timeWas?.addingTimeInterval(30 * 60), g.meetAt)
        XCTAssertTrue(g.coordinateOpen)

        let h = demo("221E")
        let hRead = try await read(h)
        XCTAssertFalse(changeOpen(hRead, now: now))
        guard case .success(let cards) = await h.suggestions(dateId: "x") else { return XCTFail("no cards") }
        XCTAssertEqual(cards.map(\.status), [.expired])
    }

    func testEAndLShowLeoniesUnreadMessageAndJsLockedChatHasNone() async throws {
        for f in ["E", "L"] {
            let unread = try await read(demo(f)).unread
            XCTAssertEqual(unread?.count, 1, f)
            XCTAssertEqual(unread?.body, DateSamples.unread.body, f)
        }
        let j = try await read(demo("221F"))
        XCTAssertNil(j.unread)
    }

    func testATestDateStartsOver() async throws {
        let demo = demo("E")
        _ = await demo.createTestDate(minutes: 200)
        let fresh = try await read(demo)
        XCTAssertFalse(fresh.coordinateOpen)
        XCTAssertNil(fresh.changeRequest)
    }

    // ── suggesting and agreeing ─────────────────────────────────────────────────────────────

    func testASuggestedSlotWaitsAndASecondReplacesIt() async throws {
        let demo = demo("221A")
        let slots = try await read(demo).change?.slots ?? []
        guard case .sent(let first) = await demo.suggest(dateId: "x", request: time(slots[1])) else { return XCTFail() }
        guard case .sent(let again) = await demo.suggest(dateId: "x", request: time(slots[1])) else { return XCTFail() }
        XCTAssertEqual(first, again)
        _ = await demo.suggest(dateId: "x", request: time(slots[3], clientId: "c9"))
        guard case .success(let all) = await demo.suggestions(dateId: "x") else { return XCTFail() }
        XCTAssertEqual(all.map(\.status), [.replaced, .pending])
    }

    func testKFailsOnceAndTheRetrySends() async throws {
        let demo = demo("K")
        let at = try await read(demo).change?.slots[1] ?? now
        guard case .failed = await demo.suggest(dateId: "x", request: time(at)) else { return XCTFail("K did not fail") }
        guard case .sent = await demo.suggest(dateId: "x", request: time(at)) else { return XCTFail("retry did not send") }
    }

    func testIAgreeMakesTheTimeBindingAndTheChatStaysOpen() async throws {
        let demo = demo("E")
        let before = try await read(demo)
        guard let request = before.changeRequest else { return XCTFail("no request") }
        guard case .done = await demo.agree(dateId: "x", suggestionId: request.id, surface: .coordinateCard) else {
            return XCTFail()
        }
        let after = try await read(demo)
        XCTAssertEqual(after.meetAt, request.time)
        XCTAssertEqual(after.change?.timeWas, before.meetAt)
        XCTAssertNil(after.changeRequest)
        XCTAssertTrue(after.coordinateOpen)
    }

    func testLFailsItsFirstAgreeAndAgreesOnTheRetry() async throws {
        let demo = demo("L")
        guard let id = try await read(demo).changeRequest?.id else { return XCTFail() }
        guard case .failed = await demo.agree(dateId: "x", suggestionId: id, surface: .coordinateCard) else { return XCTFail() }
        guard case .done = await demo.agree(dateId: "x", suggestionId: id, surface: .coordinateCard) else { return XCTFail() }
    }

    func testKeepTheOriginalClosesLeoniesSuggestionAndLeonieCanKeepMine() async throws {
        let theirs = demo("221B")
        let before = try await read(theirs)
        guard let id = before.changeRequest?.id else { return XCTFail("no request") }
        guard case .done = await theirs.keep(dateId: "x", suggestionId: id) else { return XCTFail("not kept") }
        let again = await theirs.keep(dateId: "x", suggestionId: id)
        XCTAssertEqual(again, .stale)
        let after = try await read(theirs)
        XCTAssertEqual(after.meetAt, before.meetAt)
        XCTAssertNil(after.changeRequest)
        // A counter to a suggestion already settled is refused.
        var counter = time(before.change?.slots[2] ?? now)
        counter.answersId = id
        let late = await theirs.suggest(dateId: "x", request: counter)
        XCTAssertEqual(late, .stale)

        let mine = demo("C")
        let kept = await mine.matchKeeps()
        let nothingLeft = await mine.matchKeeps()
        XCTAssertTrue(kept)
        XCTAssertFalse(nothingLeft)
    }

    func test221GIsLeoniesEarlyCardAlone() async throws {
        let g = demo("221G")
        let gRead = try await read(g)
        XCTAssertTrue(gRead.coordinateOpen)
        guard case .success(let early) = await g.suggestions(dateId: "x") else { return XCTFail() }
        XCTAssertEqual(early.map(\.status), [.pending])
        XCTAssertNotNil(early.first?.messagingOpenedAt)
        guard case .success(let messages) = await g.thread(dateId: "x") else { return XCTFail() }
        XCTAssertTrue(messages.isEmpty)
    }

    // ── I'm here (SHOWUP-211) ───────────────────────────────────────────────────────────────

    func testImHereIsRefusedOutsideTheWindowStoredInsideItAndClosesNewSuggestions() async throws {
        let demo = demo("220A")
        guard let fix = await demo.fix() else { return XCTFail("no fix") }
        let early = await demo.tap(dateId: "x", fix: fix, entry: .dateScreen, clientTime: now, clientId: "k1")
        XCTAssertEqual(early, .refused(.outsideWindow))
        let before = try await read(demo)
        XCTAssertFalse(before.youHere)

        // Meeting in five minutes: the window is open.
        _ = await demo.createTestDate(minutes: 5)
        guard case .stored(let here) = await demo.tap(dateId: "x", fix: fix, entry: .dateScreen, clientTime: now,
                                                      clientId: "k2") else { return XCTFail("expected it stored") }
        XCTAssertEqual(here.state, .you)
        let after = try await read(demo)
        XCTAssertTrue(after.youHere)
        XCTAssertFalse(after.changeAllowed)
        guard case .issued = await demo.code(dateId: "x") else { return XCTFail("expected a code") }
    }

    func testLeoniesCodeConfirmsBothAndMetAnotherCodeStoresNothingAndAConfirmNeedsYourOwnImHereFirst() async throws {
        let demo = demo("220A")
        let early = await demo.confirmPartner(dateId: "x")
        XCTAssertEqual(early, .refused(.notYetHere))
        let own = await demo.scan(dateId: "x", code: DevDateDemo.demoCode)
        XCTAssertEqual(own, .refused(.badCode))
        let before = try await read(demo)
        XCTAssertEqual(before.imHere.state, ImHereState.none)

        guard case .stored(let both) = await demo.scan(dateId: "x", code: DevDateDemo.demoPartnerCode) else {
            return XCTFail("expected both stored")
        }
        XCTAssertEqual(both.state, .both)
        XCTAssertTrue(both.met)
        let after = try await read(demo)
        XCTAssertTrue(after.imHere.partnerHere)
        XCTAssertNotNil(after.imHere.iceBreakerId)
    }

    func testLeoniesImHereFromTheDevMenuIsHerCardAndYourOwnConfirmOfHerIsMet() async throws {
        let demo = demo("220A")
        _ = await demo.createTestDate(minutes: 5)
        let ok = await demo.partnerChecksIn()
        XCTAssertTrue(ok)
        let first = try await read(demo)
        XCTAssertTrue(first.imHere.partnerHere)
        XCTAssertEqual(first.imHere.partnerHereAt, now)
        XCTAssertEqual(first.imHere.state, ImHereState.none)
        XCTAssertEqual(arrivalCard(first, seenAt: nil), now, "her card, N")

        guard let fix = await demo.fix() else { return XCTFail("no fix") }
        _ = await demo.tap(dateId: "x", fix: fix, entry: .coordinateCard, clientTime: now, clientId: "k1")
        let both = try await read(demo)
        XCTAssertEqual(both.imHere.state, .both)
        XCTAssertFalse(both.imHere.met, "both by GPS is not met")
        guard case .stored(let confirmed) = await demo.confirmPartner(dateId: "x") else {
            return XCTFail("expected the confirm stored")
        }
        XCTAssertTrue(confirmed.met)
    }

    func testAnImHereNeverOpensTheChat() async throws {
        let demo = demo("I")
        await checkedIn(demo)
        let date = try await read(demo)
        XCTAssertTrue(date.youHere)
        XCTAssertFalse(date.coordinateOpen, "the chat opens at meet − 1:30 and only then (R4)")
    }

    // ── end and cancel (Date 06, 07): the server's refusals, then the outcome the next read reports ──

    /// This person's own I'm here, by scanning Leonie's code: a scan counts outside the window too.
    private func checkedIn(_ demo: DevDateDemo) async {
        _ = await demo.scan(dateId: "x", code: DevDateDemo.demoPartnerCode)
    }

    func testAnActiveDateReadsWithTheEndsSwitchOn() async throws {
        let date = try await read(demo("220A"))
        XCTAssertTrue(date.endsEnabled)
    }

    // Android's `DevDateDemoTest` end block, case for case. The server's order (SHOWUP-213 R5): not active, then no
    // I'm here of your own, then the reason's own rule.

    func testAnEndIsRefusedWithoutYourOwnImHereFirstThenByTheReasonsOwnRule() async throws {
        let demo = demo("220A")
        for reason in EndReason.allCases {
            let refused = await demo.end(dateId: "x", reason: reason, entry: .report)
            XCTAssertEqual(refused, .refused(code: "not_checked_in"))
        }
        await checkedIn(demo)
        let early = await demo.end(dateId: "x", reason: .met, entry: .endDateBar)
        XCTAssertEqual(early, .refused(code: "before_meet"))
        let endsEnabled = try await read(demo).endsEnabled
        XCTAssertTrue(endsEnabled)
    }

    func testMetNeedsYourOwnImHereAndTheMeetTimeAndTheNextReadReportsTheOutcomeUntilItIsSeen() async throws {
        let (demo, clock) = movable("220A")
        await checkedIn(demo)
        let meetAt = try await read(demo).meetAt
        clock.withLock { $0 = meetAt }
        let result = await demo.end(dateId: "x", reason: .met, entry: .endDateBar)
        guard case .ended(let outcome) = result else { return XCTFail("expected an end") }
        XCTAssertEqual(outcome.reason, .met)
        guard case .success(.ended(let read)) = await demo.active(zone: "UTC") else { return XCTFail("expected ended") }
        XCTAssertEqual(read.reason, .met)
        let again = await demo.end(dateId: "x", reason: .met, entry: .endDateBar)
        XCTAssertEqual(again, .refused(code: "date_not_active"))
        await demo.markEndSeen(dateId: "x")
        guard case .success(.none) = await demo.active(zone: "UTC") else { return XCTFail("expected none") }
    }

    func testUncomfortableEndsOnceCheckedInANoShowOnlyFromMeetPlus10AndNeverWhenMetForAFact() async throws {
        let (demo, clock) = movable("220A")
        let meetAt = try await read(demo).meetAt
        clock.withLock { $0 = meetAt }
        // Your own I'm here by the tap, inside the window: a scan of Leonie's code would make it met for a fact.
        guard let fix = await demo.fix() else { return XCTFail("no fix") }
        guard case .stored = await demo.tap(dateId: "x", fix: fix, entry: .dateScreen, clientTime: meetAt, clientId: "k1") else {
            return XCTFail("expected the tap stored")
        }
        let early = await demo.end(dateId: "x", reason: .partnerNoShow, entry: .endDateBar)
        XCTAssertEqual(early, .refused(code: "before_no_show_time"))
        clock.withLock { $0 = meetAt.addingTimeInterval(10 * 60) }
        guard case .ended(let noShow) = await demo.end(dateId: "x", reason: .partnerNoShow, entry: .endDateBar) else {
            return XCTFail("expected a no-show end")
        }
        XCTAssertEqual(noShow.reason, .partnerNoShow)

        let other = self.demo("220A")
        await checkedIn(other)
        guard case .ended(let uncomfortable) = await other.end(dateId: "x", reason: .uncomfortable, entry: .report) else {
            return XCTFail("expected an end")
        }
        XCTAssertEqual(uncomfortable.reason, .uncomfortable)

        let (met, metClock) = movable("213D")
        let metAt = try await read(met).meetAt
        metClock.withLock { $0 = metAt.addingTimeInterval(10 * 60) }
        let refused = await met.end(dateId: "x", reason: .partnerNoShow, entry: .endDateBar)
        XCTAssertEqual(refused, .refused(code: "met_for_a_fact"))
    }

    func testStayForNowSucceedsAndLeavesTheDateActive() async throws {
        let demo = demo("220A")
        let landed = await demo.flagDiscomfort(dateId: "x")
        XCTAssertTrue(landed)
        _ = try await read(demo)
    }

    func testACancelEndsTheDateAsCancelledAndIsRefusedOnceCheckedInOrOnceOver() async {
        let demo = demo("220A")
        let result = await demo.cancel(dateId: "x", message: demoCancelNote)
        guard case .cancelled(let outcome) = result else { return XCTFail("expected a cancel") }
        XCTAssertEqual(outcome.reason, .cancelled)
        let again = await demo.cancel(dateId: "x", message: demoCancelNote)
        XCTAssertEqual(again, .refused(code: "date_not_active"))
        guard case .success(.ended(let read)) = await demo.active(zone: "UTC") else { return XCTFail("expected ended") }
        XCTAssertEqual(read.reason, .cancelled)

        let checked = self.demo("220A")
        await checkedIn(checked)
        let refused = await checked.cancel(dateId: "x", message: demoCancelNote)
        XCTAssertEqual(refused, .refused(code: "checked_in"))
        // The server checks the message too: under 20 trimmed characters is a 400, which the app never sends.
        let short = await self.demo("220A").cancel(dateId: "x", message: "too short")
        XCTAssertEqual(short, .failed(.server))
    }

    func testTheDevMenusEndTheDateMakesAnyLaterEndOrCancelDateNotActive() async {
        let demo = demo("220A")
        _ = await demo.endTestDate()
        let end = await demo.end(dateId: "x", reason: .met, entry: .endDateBar)
        XCTAssertEqual(end, .refused(code: "date_not_active"))
        let cancel = await demo.cancel(dateId: "x", message: demoCancelNote)
        XCTAssertEqual(cancel, .refused(code: "date_not_active"))
    }

    // ── SHOWUP-213 and 214: each frame's seed, landing and once-failing call ────────────────

    func testEvery213And214FrameCanBeLaunchedAndOnlyThey() {
        for id in DateEndSamples.letters.map({ "213" + $0 }) + CancelSamples.letters.map({ "214" + $0 }) {
            XCTAssertTrue(devLiveFrames.contains(id), id)
        }
        XCTAssertFalse(devLiveFrames.contains("198G"))
        XCTAssertTrue(devLiveFrames.contains("214G"))
        XCTAssertTrue(devLiveFrames.contains("213K"))
    }

    func testTheSheetFramesOpenTheirSheetAtTheirStepTheRestLandOnTheDateScreen() {
        for f in ["213B", "213D"] { XCTAssertEqual(demoSteps(f), [.openWrap], f) }
        XCTAssertEqual(demoSteps("213C"), [.openWrap, .pickMet])
        for f in ["213E", "213F"] { XCTAssertEqual(demoSteps(f), [.openWrap, .pickNoShow], f) }
        for f in ["213G", "213H"] { XCTAssertEqual(demoSteps(f), [.openWrap, .pickNoShow, .confirmWait], f) }
        // K is a report route before this person's own I'm here.
        XCTAssertEqual(demoSteps("213K"), [.openReport, .pickNoShow])
        for f in ["213I", "213J"] { XCTAssertEqual(demoSteps(f), [.openReport], f) }
        XCTAssertEqual(demoSteps("213L"), [.openReport, .pickUncomfortable])
        for f in ["214A", "214C", "214D"] { XCTAssertEqual(demoSteps(f), [.openCancel], f) }
        XCTAssertEqual(demoSteps("214B"), [.openCancel, .typeNote])
        for f in ["214E", "214F"] { XCTAssertEqual(demoSteps(f), [.openCancel, .typeNote, .confirmCancel], f) }
        for f in ["213A", "214G", "214H"] { XCTAssertEqual(demoSteps(f), [], f) }
        for f in devLiveFrames where f.hasPrefix("19") { XCTAssertEqual(demoLanding(f), .dateScreen, f) }
        // 217's frames do no sheet step: Leonie's end is the step, and the chat frame waits in the chat for it.
        for f in partnerEndFrames { XCTAssertEqual(demoSteps(f), [], f) }
        for f in ["217A", "217B", "217C", "217D", "217E"] { XCTAssertEqual(demoLanding(f), .dateScreen, f) }
        XCTAssertEqual(demoLanding("217C-chat"), .chat)
    }

    func test217FramesHaveLeonieEndTheDateWithTheirReasonTheChatFrameThreeSecondsIn() {
        XCTAssertEqual(demoPartnerEnd("217A"), DemoPartnerEnd(reason: .partnerNoShow, afterMs: 0))
        XCTAssertEqual(demoPartnerEnd("217B"), DemoPartnerEnd(reason: .partnerNoShow, afterMs: 0))
        XCTAssertEqual(demoPartnerEnd("217C"), DemoPartnerEnd(reason: .met, afterMs: 0))
        XCTAssertEqual(demoPartnerEnd("217D"), DemoPartnerEnd(reason: .met, afterMs: 0))
        XCTAssertEqual(demoPartnerEnd("217E"), DemoPartnerEnd(reason: .uncomfortable, afterMs: 0))
        XCTAssertEqual(demoPartnerEnd("217C-chat"), DemoPartnerEnd(reason: .met, afterMs: 3_000))
        XCTAssertNil(demoPartnerEnd("213A"))
        for f in partnerEndFrames { XCTAssertTrue(devLiveFrames.contains(f), f) }
    }

    func test218And219FramesAreLiveEachReachingItsCaseByTheFactsAndCsChatFrameThreeSecondsIn() async {
        let cases: [(String, EndCase)] = [
            ("218A", .met), ("218B", .both), ("218C", .you), ("218D", .other), ("218E", .nobody), ("218C-chat", .you),
            ("219A", .goneBeforeMeet), ("219B", .goneHere), ("219C", .goneNotHere),
        ]
        for (frame, endCase) in cases {
            guard let end = demoPartnerEnd(frame) else { return XCTFail("\(frame) ends nothing") }
            XCTAssertEqual(end.afterMs, frame == "218C-chat" ? 3_000 : 0, frame)
            XCTAssertEqual(end.accountGone, frame.hasPrefix("219"), frame)
            XCTAssertEqual(end.timesOut, frame.hasPrefix("218"), frame)
            XCTAssertEqual(demoLanding(frame), frame == "218C-chat" ? .chat : .dateScreen, frame)
            XCTAssertEqual(devLiveFrame(DevState(id: frame, ticket: "t", label: "l")), frame)
            let d = demo(frame)
            let closed = end.accountGone ? await d.accountGone() : await d.timesOut()
            XCTAssertTrue(closed, frame)
            guard case .success(.ended(let o)) = await d.active(zone: "Europe/Berlin") else { return XCTFail("expected ended: \(frame)") }
            XCTAssertEqual(o.endCase, endCase, frame)
            XCTAssertEqual(o.reason, end.accountGone ? .accountGone : .timedOut, frame)
            XCTAssertEqual(endedRoute(o), .partnerEnded(endCase.screen), frame)
            // The date is over: a second close does nothing.
            let again = await d.accountGone()
            XCTAssertFalse(again, frame)
        }
        XCTAssertEqual(demoPartnerEnd("217A")?.timesOut, false)
        XCTAssertNil(devLiveFrame(DevState(id: "219-alert", ticket: "t", label: "l")))
    }

    func test201FramesAreLiveOnTheDateScreenEachWithItsOwnListAndOnlyTheLongOneStartsOnIb024() async throws {
        let frames = ["201", "201-long", "201-three", "201-none"]
        XCTAssertEqual(Set(frames), matchMateFrames)
        for f in frames {
            XCTAssertTrue(devLiveFrames.contains(f), f)
            XCTAssertEqual(demoLanding(f), .dateScreen, f)
            XCTAssertEqual(demoSteps(f), [], f)
            XCTAssertNil(demoPartnerEnd(f), f)
            XCTAssertEqual(devLiveFrame(DevState(id: f, ticket: "SHOWUP-201 Match Mate", label: f)), f)
        }
        func ids(_ frame: String) async -> [String]? {
            if case .success(let list) = await demo(frame).list() { return list.map(\.id) }
            return nil
        }
        let fortyA = await ids("201"), fortyB = await ids("201-long")
        XCTAssertEqual(fortyA?.count, 40)
        XCTAssertEqual(fortyB?.count, 40)
        let three = await ids("201-three")
        XCTAssertEqual(three, ["ib_001", "ib_002", "ib_003"])
        let none = await demo("201-none").list()
        XCTAssertEqual(none, .failure(.network))
        // A frame that is not Match Mate's keeps the full list and no kept deck.
        let other = await ids("221A")
        XCTAssertEqual(other?.count, 40)
        XCTAssertNil(demoDeck(frame: "201", dateId: DevDateDemo.demoDateId))
        XCTAssertNil(demoDeck(frame: "221A", dateId: DevDateDemo.demoDateId))
        let long = try XCTUnwrap(demoDeck(frame: "201-long", dateId: DevDateDemo.demoDateId))
        XCTAssertEqual(long.dateId, DevDateDemo.demoDateId)
        XCTAssertEqual(long.order[long.pos], "ib_024")
        XCTAssertEqual(Set(long.order), Set(MatchMateSamples.all.map(\.id)))
    }

    func testThe201FrameOnTheDemoThreeCardsDeepReshufflesWithTheCardJustShownNotFirst() {
        let ids = ["ib_001", "ib_002", "ib_003"]
        var deck = Deck(dateId: "d", order: ids, pos: 0)
        for _ in 0..<2 { deck = IceBreakerDeck.next(deck, ids: ids, random: seeded(7)) }
        XCTAssertEqual(deck.order[deck.pos], "ib_003")
        deck = IceBreakerDeck.next(deck, ids: ids, random: seeded(7))
        XCTAssertEqual(deck.pos, 0)
        XCTAssertNotEqual(deck.order[0], "ib_003")
    }

    func testTheDemosSwitchEndsTheDateForBothWithDate09sPayloadTheMeetTimeAndUnseen() async throws {
        let d = demo("218E")
        let meetAt = try await read(d).meetAt
        let switched = await d.timesOut()
        XCTAssertTrue(switched)
        guard case .success(.ended(let o)) = await d.active(zone: "Europe/Berlin") else { return XCTFail("expected ended") }
        XCTAssertEqual(o.reason, .timedOut)
        XCTAssertEqual(o.partnerScreen, .dateTimedOut)
        XCTAssertFalse(o.endedByYou)
        XCTAssertEqual(o.meetAt, meetAt)
        // The app's one routing sends it to Date 09 for either person.
        XCTAssertEqual(endedRoute(o), .partnerEnded(.dateTimedOut))
        // A second switch does nothing: the date is over.
        let again = await d.timesOut()
        XCTAssertFalse(again)
        // Late actions are refused with the shared code, so the sheets re-read.
        let late = await d.end(dateId: o.dateId, reason: .met, entry: .endDateBar)
        XCTAssertEqual(late, .refused(code: "date_not_active"))
    }

    func testTheDemosDate06EndCarriesTheScreenTheRealServerSendsTheMatch() async {
        // The server's table, from this phone's I'm here and how it came: (frame the demo opens, reason, screen, metConfirmed).
        let expected: [(String, EndReason, PartnerScreen, Bool)] = [
            ("217C", .met, .endedMet, false), ("217A", .partnerNoShow, .endedNotConfirmed, false),
            ("217B", .partnerNoShow, .endedDidntFind, false), ("217D", .met, .confirmedYou, true),
            ("217E", .uncomfortable, .endedUncomfortable, false),
            ("217C-chat", .met, .endedMet, true),
        ]
        for (frame, reason, screen, met) in expected {
            let d = demo(frame)
            _ = await d.partnerEnds(reason: reason)
            guard case .success(.ended(let o)) = await d.active(zone: "Europe/Berlin") else { return XCTFail("expected ended") }
            XCTAssertEqual(o.partnerScreen, screen, frame)
            XCTAssertEqual(o.metConfirmed, met, frame)
            XCTAssertFalse(o.endedByYou)
            // The app's one routing sends it to Date 08 with that frame.
            XCTAssertEqual(endedRoute(o), .partnerEnded(screen), frame)
        }
    }

    func test213FramesAreCheckedInExceptKAndRunOnTheKitsClocks() async throws {
        for f in DateEndSamples.letters.map({ "213" + $0 }) {
            let d = try await read(demo(f))
            XCTAssertEqual(d.youHere, f != "213K", f)
        }
        for f in ["213A", "213K"] {
            let d = try await read(demo(f))
            XCTAssertEqual(d.meetAt.timeIntervalSince(now), 4 * 60, f)
        }
        for f in ["213F", "213G", "213H"] {
            let d = try await read(demo(f))
            XCTAssertEqual(d.meetAt.timeIntervalSince(now), -14 * 60, f)
            XCTAssertTrue(d.coordinateOpen, f)
        }
        for f in ["213B", "213C", "213D", "213E", "213I", "213J", "213L"] {
            let d = try await read(demo(f))
            XCTAssertEqual(d.meetAt.timeIntervalSince(now), -4 * 60, f)
        }
    }

    func testHFailsItsFirstEndAndThenEndsTheDateEFailsItsFirstCancelAndThenCancels() async {
        let j = demo("213H")
        let first = await j.end(dateId: "x", reason: .partnerNoShow, entry: .report)
        XCTAssertEqual(first, .failed(.network))
        let second = await j.end(dateId: "x", reason: .partnerNoShow, entry: .report)
        guard case .ended(let outcome) = second else { return XCTFail("expected an end") }
        XCTAssertEqual(outcome.reason, .partnerNoShow)

        let e = demo("214E")
        let failed = await e.cancel(dateId: "x", message: demoCancelNote)
        XCTAssertEqual(failed, .failed(.network))
        let cancelled = await e.cancel(dateId: "x", message: demoCancelNote)
        guard case .cancelled(let out) = cancelled else { return XCTFail("expected a cancel") }
        XCTAssertEqual(out.reason, .cancelled)
    }

    func testTheEndFollowsTheServersRulesNotCheckedInBeforeMeetBeforeNoShowTimeAndMetForAFact() async {
        let e = demo("213K")
        let unchecked = await e.end(dateId: "x", reason: .uncomfortable, entry: .report)
        XCTAssertEqual(unchecked, .refused(code: "not_checked_in"))

        let a = demo("213A")
        let early = await a.end(dateId: "x", reason: .met, entry: .endDateBar)
        XCTAssertEqual(early, .refused(code: "before_meet"))
        let noShow = await a.end(dateId: "x", reason: .partnerNoShow, entry: .report)
        XCTAssertEqual(noShow, .refused(code: "before_no_show_time"))
        let uncomfortable = await a.end(dateId: "x", reason: .uncomfortable, entry: .report)
        guard case .ended = uncomfortable else { return XCTFail("expected an end") }

        let d = demo("213D")
        let met = await d.end(dateId: "x", reason: .partnerNoShow, entry: .report)
        XCTAssertEqual(met, .refused(code: "met_for_a_fact"))
        let ends = await d.end(dateId: "x", reason: .met, entry: .endDateBar)
        guard case .ended = ends else { return XCTFail("expected an end") }
    }

    func test214FramesOpenWithTheChatLockedFarOutOpenNearAndTheTimeChangeClosedAtD() async throws {
        let a = try await read(demo("214A"))
        XCTAssertFalse(a.coordinateOpen)
        XCTAssertGreaterThanOrEqual(a.meetAt.timeIntervalSince(now), 91 * 60)
        XCTAssertFalse(a.youHere)

        let c = try await read(demo("214C"))
        XCTAssertTrue(c.coordinateOpen)
        XCTAssertLessThanOrEqual(c.meetAt.timeIntervalSince(now), 90 * 60)

        let d = try await read(demo("214D"))
        XCTAssertTrue(d.coordinateOpen)
        XCTAssertFalse(d.changeAllowed)
        XCTAssertEqual(d.meetAt.timeIntervalSince(now), 25 * 60)
    }

    func test214GAndHOpenOnTheOtherPersonsCancelWithHerMessageAndHKnowsYouWereHere() async {
        for (frame, here) in [("214G", false), ("214H", true)] {
            guard case .success(.ended(let outcome)) = await demo(frame).active(zone: "Europe/Berlin") else {
                return XCTFail("expected an ended read")
            }
            XCTAssertEqual(outcome.reason, .cancelled)
            XCTAssertFalse(outcome.endedByYou)
            XCTAssertEqual(outcome.cancelMessage, demoCancelNote)
            XCTAssertEqual(outcome.youWereHere, here, frame)
        }
    }

    func testLeonieCancellingEndsTheDateOnHerSideLeonieEndingItReportsHerReasonAndASecondEndFindsItOver() async {
        let c = demo("214C")
        let first = await c.partnerCancels()
        XCTAssertTrue(first)
        guard case .success(.ended(let out)) = await c.active(zone: "Europe/Berlin") else { return XCTFail("expected ended") }
        XCTAssertEqual(out.reason, .cancelled)
        XCTAssertFalse(out.endedByYou)
        let again = await c.partnerCancels()
        XCTAssertFalse(again)

        let expected: [(EndReason, OutcomeReason)] = [(.met, .met), (.partnerNoShow, .partnerNoShow), (.uncomfortable, .uncomfortable)]
        for (reason, outcome) in expected {
            let d = demo("213A")
            let ended = await d.partnerEnds(reason: reason)
            XCTAssertTrue(ended)
            guard case .success(.ended(let o)) = await d.active(zone: "Europe/Berlin") else { return XCTFail("expected ended") }
            XCTAssertEqual(o.reason, outcome)
            XCTAssertFalse(o.endedByYou)
            let second = await d.partnerEnds(reason: reason)
            XCTAssertFalse(second)
        }
    }

    func testATestDateMadeAfterLeonieEndedTheFirstOneStartsOver() async throws {
        let d = demo("214A")
        _ = await d.partnerEnds(reason: .partnerNoShow)
        _ = await d.createTestDate(minutes: 60)
        _ = try await read(d)
    }

    // ── SHOWUP-212's frames, live: the kit props, and the server's rules for the pill and the link ──
    // Android's `DevDateDemoTest` 212 block, case for case.

    /// A demo whose clock the test can move, as Android's `now`.
    private func movable(_ frame: String) -> (DevDateDemo, OSAllocatedUnfairLock<Date>) {
        let clock = OSAllocatedUnfairLock(initialState: now)
        return (DevDateDemo(frame: frame, clock: { clock.withLock { $0 } }, latencyMs: 0), clock)
    }

    func testThe212FramesOpenOnTheirKitProps() async throws {
        XCTAssertTrue(dateUpdateFrames.allSatisfy { devLiveFrames.contains($0) })
        XCTAssertEqual(dateUpdateFrames, ["212A", "212B", "212G", "212J", "212H", "212I", "212D-end"])
        // A and D: locked, the pill, the link there. D is A at the end of the scroll (the host scrolls).
        for f in ["212A", "212D-end"] {
            let a = try await read(demo(f))
            XCTAssertFalse(a.coordinateOpen, f)
            XCTAssertTrue(a.changeAllowed, f)
            XCTAssertNil(a.cancelLinkGone, f)
            XCTAssertNil(a.callOff, f)
            XCTAssertEqual(a.match.showUp, ShowUpRecord(confirmed: 4, counted: 5), f)
        }
        // B: window open at 18:56, the chat open, no pill (inside meet - 0:45), the link there.
        let b = try await read(demo("212B"))
        XCTAssertEqual(b.imHere.window, .open)
        XCTAssertTrue(b.coordinateOpen)
        XCTAssertFalse(b.changeAllowed)
        XCTAssertNil(b.cancelLinkGone)
        // G: your own I'm here, the link and the pill gone.
        let g = try await read(demo("212G"))
        XCTAssertEqual(g.imHere.state, .you)
        XCTAssertFalse(g.changeAllowed)
        // J: the chat open at 17:42, Leonie's call-off sent 17:39 with the meet time as its deadline.
        let j = try await read(demo("212J"))
        XCTAssertTrue(j.coordinateOpen)
        let callOff = try XCTUnwrap(j.callOff)
        XCTAssertEqual(now.timeIntervalSince(callOff.sentAt), 3 * 60)
        XCTAssertEqual(callOff.deadline, j.meetAt)
        // H: your own pending 19:30 at 15:55, chat locked, the link gone for suggesting; the pill stays.
        let h = try await read(demo("212H"))
        XCTAssertFalse(h.coordinateOpen)
        XCTAssertEqual(h.cancelLinkGone, .suggestedTime)
        XCTAssertTrue(h.changeAllowed)
        XCTAssertEqual(h.change?.pending.filter(\.byYou).count, 1)
        // I: the chat open at 17:42, your can't-make-it sent.
        let i = try await read(demo("212I"))
        XCTAssertTrue(i.coordinateOpen)
        XCTAssertEqual(i.cancelLinkGone, .cantMakeIt)
    }

    // ── SHOWUP-216's frames (Date 03 addendum 1), live ──

    func testThe216FramesOpenOnTheirKitProps() async throws {
        XCTAssertEqual(imHereAddendumFrames, ["216A", "216A-partner", "216B", "216D"])
        XCTAssertTrue(imHereAddendumFrames.allSatisfy { devLiveFrames.contains($0) })
        // A: 18:56, the window open, nobody here; A-partner has Leonie here already.
        let a = try await read(demo("216A"))
        XCTAssertEqual(a.imHere.window, .open)
        XCTAssertEqual(a.imHere.state, ImHereState.none)
        XCTAssertFalse(a.imHere.partnerHere)
        let ap = try await read(demo("216A-partner"))
        XCTAssertEqual(ap.imHere.window, .open)
        XCTAssertTrue(ap.imHere.partnerHere)
        // B: 19:34, four minutes after the window closed; Leonie here since 18:58, this person never was.
        let b = try await read(demo("216B"))
        XCTAssertEqual(b.imHere.window, .closed)
        XCTAssertEqual(b.imHere.state, ImHereState.none)
        XCTAssertTrue(b.imHere.partnerHere)
        XCTAssertEqual(b.imHere.partnerHereAt.map { b.meetAt.timeIntervalSince($0) }, 2 * 60)
        XCTAssertEqual(now.timeIntervalSince(b.meetAt), 34 * 60)
        XCTAssertTrue(b.coordinateOpen)
        // The picture's clock and Leonie's time are the live frame's, so the two cannot drift apart.
        XCTAssertEqual(ImHereSamples.addendumClosedNow.timeIntervalSince(DateSamples.meet), now.timeIntervalSince(b.meetAt))
        XCTAssertEqual(DateSamples.meet.timeIntervalSince(ImHereSamples.addendumPartnerAt), b.meetAt.timeIntervalSince(try XCTUnwrap(b.imHere.partnerHereAt)))
        // Their own tap is refused outside the window, as the server does; the scan still works after it.
        let d = demo("216B")
        guard case .refused(.outsideWindow) = await d.tap(dateId: "demo-date", fix: LocationFix(latitude: 52.5008, longitude: 13.4194, accuracyM: 12),
                                                         entry: .dateScreen, clientTime: now, clientId: "c1") else {
            return XCTFail("a tap after meet + 30 is stored")
        }
    }

    func test216DIsAfterTheWindowWithNobodyHereAndTheCodeAndTheScanBothWork() async throws {
        let d = demo("216D")
        let before = try await read(d)
        XCTAssertEqual(before.imHere.window, .closed)
        XCTAssertEqual(before.imHere.state, ImHereState.none)
        XCTAssertFalse(before.imHere.partnerHere)
        guard case .issued = await d.code(dateId: "demo-date") else { return XCTFail("no code after meet + 30") }
        guard case .stored = await d.scan(dateId: "demo-date", code: DevDateDemo.demoPartnerCode) else { return XCTFail("the scan is refused") }
        let after = try await read(d)
        XCTAssertEqual(after.imHere.state, .both)
        XCTAssertTrue(after.imHere.met)
    }

    func testSuggestingATimeFromATakesTheLinkAwayForGoodAndLeonieAgreeingLeavesItGone() async throws {
        let d = demo("212A")
        let before = try await read(d)
        XCTAssertNil(before.cancelLinkGone)
        let slot = try XCTUnwrap(before.change?.slots[1])
        guard case .sent = await d.suggest(dateId: "demo-date", request: time(slot)) else { return XCTFail("not sent") }
        let suggested = try await read(d)
        XCTAssertEqual(suggested.cancelLinkGone, .suggestedTime)
        let agreed = await d.matchAgrees()
        XCTAssertTrue(agreed)
        let after = try await read(d)
        XCTAssertEqual(after.meetAt, slot)
        XCTAssertEqual(after.cancelLinkGone, .suggestedTime)
    }

    func testLeoniesSuggestionAndAPlainMessageNeverTakeTheLinkAway() async throws {
        let b = demo("212B")
        guard case .success = await b.send(dateId: "demo-date", reason: nil, body: "See you soon", clientId: "m1") else {
            return XCTFail("not sent")
        }
        let plain = try await read(b)
        XCTAssertNil(plain.cancelLinkGone)
        let a = demo("212A")
        let asked = await a.matchSuggests()
        XCTAssertTrue(asked)
        let theirs = try await read(a)
        XCTAssertNil(theirs.cancelLinkGone)
    }

    func testACantMakeItSendFlipsTheCauseAndItWinsOverASuggestedTime() async throws {
        let h = demo("212H") // already suggested_time
        _ = await h.send(dateId: "demo-date", reason: .cantMakeIt, body: ChatReason.cantMakeIt.label, clientId: "c1")
        let first = try await read(h)
        XCTAssertEqual(first.cancelLinkGone, .cantMakeIt)
        let slot = try XCTUnwrap(first.change?.slots[2])
        _ = await h.suggest(dateId: "demo-date", request: time(slot, clientId: "c9"))
        let second = try await read(h)
        XCTAssertEqual(second.cancelLinkGone, .cantMakeIt)
        let b = demo("212B")
        _ = await b.send(dateId: "demo-date", reason: .cantMakeIt, body: ChatReason.cantMakeIt.label, clientId: "c2")
        let sent = try await read(b)
        XCTAssertEqual(sent.cancelLinkGone, .cantMakeIt)
    }

    func testThePillsGateFollowsTheServersThreeConditions() async throws {
        let (d, clock) = movable("212A")
        let early = try await read(d)
        XCTAssertTrue(early.changeAllowed)
        // 18:25 on the kit's clock: inside meet - 0:45.
        clock.withLock { $0 = $0.addingTimeInterval(150 * 60) }
        let late = try await read(d)
        XCTAssertFalse(late.changeAllowed)
        let g = try await read(demo("212G"))
        XCTAssertFalse(g.changeAllowed)
        // Leonie's I'm here closes it too, on a frame that is otherwise open for it.
        let a = demo("212A")
        let arrived = await a.partnerChecksIn()
        XCTAssertTrue(arrived)
        let after = try await read(a)
        XCTAssertFalse(after.changeAllowed)
    }

    func testEvery212FrameHasMatchMatesDeckStartingOnTheQuestionTheSheetShows() throws {
        for f in dateUpdateFrames {
            let deck = try XCTUnwrap(demoDeck(frame: f, dateId: DevDateDemo.demoDateId), f)
            XCTAssertEqual(deck.order[deck.pos], "ib_017", f)
            XCTAssertEqual(deck.order.count, MatchMateSamples.all.count, f)
            XCTAssertEqual(deck.dateId, DevDateDemo.demoDateId, f)
        }
    }

    func testTheyAreTheDateScreenItselfSoNoPickerOrSheetOpensOnLanding() {
        for f in dateUpdateFrames {
            XCTAssertEqual(demoLanding(f), .dateScreen, f)
            XCTAssertEqual(demoSteps(f), [], f)
            XCTAssertNil(demoPartnerEnd(f), f)
        }
    }
}
#endif
