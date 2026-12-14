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
        SuggestRequest(kind: .time, time: at, placeId: nil, entry: .chatChip, fromSearch: nil, clientId: clientId,
                       tz: "Europe/Berlin")
    }

    // ── where each frame opens ──────────────────────────────────────────────────────────────

    func testEveryFrameLandsWhereItsPictureIsDrawn() {
        XCTAssertEqual(demoLanding("A"), .timePicker)
        XCTAssertEqual(demoLanding("K"), .timePicker)
        for f in ["B", "M", "N"] { XCTAssertEqual(demoLanding(f), .placePicker, f) }
        for f in ["C", "F", "H"] { XCTAssertEqual(demoLanding(f), .chat, f) }
        for f in ["D", "E", "G", "I", "J", "L"] { XCTAssertEqual(demoLanding(f), .dateScreen, f) }
    }

    func testTheStatesPageOpensEveryDate05FrameLiveAndEveryOtherAsAPicture() {
        let live = devStates.compactMap { state in devLiveFrame(state).map { "\(state.id)=\($0)" } }
        // 196's frames are named by their letter, 197's and 198's keep the ticket number (the letters would collide).
        var expected: [String] = ChangeSamples.letters.map { "196\($0)=\($0)" }
        expected += DateEndSamples.letters.map { "197\($0)=197\($0)" }
        expected += CancelSamples.letters.map { "198\($0)=198\($0)" }
        // 199's and 200's keep their whole id: the chat variant of A is not a letter.
        expected += ["199A", "199B", "199C", "199A-chat", "200", "200-chat", "201", "201-long", "201-three", "201-none"].map { "\($0)=\($0)" }
        // 211's rows are pictures here (Android's are live); 212's are live: A, B, G, J, H, I and D at the end of the scroll.
        expected += ["212A", "212B", "212G", "212J", "212H", "212I", "212D-end"].map { "\($0)=\($0)" }
        // 216's A rows and B are live; C is the location step, a picture.
        expected += ["216A", "216A-partner", "216B"].map { "\($0)=\($0)" }
        XCTAssertEqual(live, expected)
        XCTAssertNil(devLiveFrame(DevState(id: "199D", ticket: "SHOWUP-199", label: "D")))
        XCTAssertNil(devLiveFrame(DevState(id: "195A", ticket: "SHOWUP-195", label: "A")))
        XCTAssertNil(devLiveFrame(DevState(id: "198G", ticket: "SHOWUP-198", label: "G")))
        XCTAssertNil(devLiveFrame(DevState(id: "196Z", ticket: "SHOWUP-196", label: "Z")))
    }

    // ── each frame's state, at today's times ────────────────────────────────────────────────

    func testTheSheetsClockIsNowWithTheChatOpenOrLocked() async throws {
        let open = try await read(demo("A"))
        XCTAssertEqual(open.meetAt.timeIntervalSince(now), 78 * 60)
        XCTAssertTrue(open.coordinateOpen)
        XCTAssertEqual(open.change?.allowed, true)
        XCTAssertEqual(open.change?.slots.count, 10)

        let locked = try await read(demo("I"))
        XCTAssertEqual(locked.meetAt.timeIntervalSince(now), 185 * 60)
        XCTAssertFalse(locked.coordinateOpen)
    }

    func testDHoldsMineAndERequestsLeoniesTime() async throws {
        let d = try await read(demo("D"))
        XCTAssertEqual(d.change?.pending.map(\.kind), [.time, .place])
        XCTAssertNil(d.changeRequest)
        let e = try await read(demo("E"))
        XCTAssertEqual(e.changeRequest?.byYou, false)
    }

    func testGIsAgreedWithTheChatOpenAndHIsExpired() async throws {
        let g = try await read(demo("G"))
        XCTAssertEqual(g.change?.timeWas?.addingTimeInterval(30 * 60), g.meetAt)
        XCTAssertTrue(g.coordinateOpen)

        let h = demo("H")
        let hRead = try await read(h)
        XCTAssertEqual(hRead.change?.allowed, false)
        guard case .success(let cards) = await h.suggestions(dateId: "x") else { return XCTFail("no cards") }
        XCTAssertEqual(cards.map(\.status), [.expired])
    }

    func testEAndLShowLeoniesUnreadMessageAndJsLockedChatHasNone() async throws {
        for f in ["E", "L"] {
            let unread = try await read(demo(f)).unread
            XCTAssertEqual(unread?.count, 1, f)
            XCTAssertEqual(unread?.body, DateSamples.unread.body, f)
        }
        let j = try await read(demo("J"))
        XCTAssertNil(j.unread)
    }

    func testNOpensOnItsSearchAndATestDateStartsOver() async throws {
        XCTAssertEqual(demoQuery("N"), "sushi")
        XCTAssertNil(demoQuery("B"))
        let demo = demo("E")
        _ = await demo.createTestDate(minutes: 200)
        let fresh = try await read(demo)
        XCTAssertFalse(fresh.coordinateOpen)
        XCTAssertNil(fresh.changeRequest)
    }

    // ── suggesting and agreeing ─────────────────────────────────────────────────────────────

    func testASuggestedSlotWaitsAndASecondReplacesIt() async throws {
        let demo = demo("A")
        let slots = try await read(demo).change?.slots ?? []
        guard case .sent(let first) = await demo.suggest(dateId: "x", request: time(slots[1])) else { return XCTFail() }
        guard case .sent(let again) = await demo.suggest(dateId: "x", request: time(slots[1])) else { return XCTFail() }
        XCTAssertEqual(first, again)
        _ = await demo.suggest(dateId: "x", request: time(slots[3], clientId: "c9"))
        guard case .success(let all) = await demo.suggestions(dateId: "x") else { return XCTFail() }
        XCTAssertEqual(all.map(\.status), [.replaced, .pending])
    }

    func testAnyListedPlaceCanBeSuggested() async throws {
        let demo = demo("B")
        let request = SuggestRequest(kind: .place, time: nil, placeId: "p-nove", entry: .chatChip, fromSearch: false,
                                     clientId: "c2", tz: "Europe/Berlin")
        guard case .sent(let sent) = await demo.suggest(dateId: "x", request: request) else { return XCTFail() }
        XCTAssertEqual(sent.place?.name, "Osteria Nove")
    }

    func testKFailsOnceAndTheRetrySends() async throws {
        let demo = demo("K")
        let at = try await read(demo).change?.slots[1] ?? now
        guard case .failed = await demo.suggest(dateId: "x", request: time(at)) else { return XCTFail("K did not fail") }
        guard case .sent = await demo.suggest(dateId: "x", request: time(at)) else { return XCTFail("retry did not send") }
    }

    func testMFailsItsFirstPlacesReadAndNFindsNoSushi() async {
        let m = demo("M")
        guard case .failure = await m.places(dateId: "x", query: nil) else { return XCTFail("M did not fail") }
        guard case .success(let list) = await m.places(dateId: "x", query: nil) else { return XCTFail() }
        XCTAssertEqual(list.places.count, 5)
        guard case .success(let none) = await demo("N").places(dateId: "x", query: "sushi") else { return XCTFail() }
        XCTAssertTrue(none.places.isEmpty)
    }

    func testIAgreeMakesTheTimeBindingAndTheChatStaysOpen() async throws {
        let demo = demo("E")
        let before = try await read(demo)
        guard let request = before.changeRequest else { return XCTFail("no request") }
        guard case .agreed = await demo.agree(dateId: "x", suggestionId: request.id, surface: .coordinateCard) else {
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
        guard case .agreed = await demo.agree(dateId: "x", suggestionId: id, surface: .coordinateCard) else { return XCTFail() }
    }

    // ── I'm here (SHOWUP-211) ───────────────────────────────────────────────────────────────

    func testImHereIsRefusedOutsideTheWindowStoredInsideItAndClosesNewSuggestions() async throws {
        let demo = demo("B")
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
        XCTAssertEqual(after.change?.allowed, false)
        guard case .issued = await demo.code(dateId: "x") else { return XCTFail("expected a code") }
    }

    func testLeoniesCodeConfirmsBothAndMetAnotherCodeStoresNothingAndAConfirmNeedsYourOwnImHereFirst() async throws {
        let demo = demo("B")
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
        let demo = demo("B")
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

    func testAnActiveDateReadsWithTheEndsSwitchOnAndThePenalty() async throws {
        let date = try await read(demo("B"))
        XCTAssertTrue(date.endsEnabled)
        XCTAssertGreaterThan(date.cancelPenaltyPoints, 0)
    }

    func testAnEndIsRefusedBeforeTheMeetTimeAndWithoutACommittedCheckIn() async {
        let demo = demo("B")
        let early = await demo.end(dateId: "x", reason: .partnerNoShow, entry: .endDateBar)
        XCTAssertEqual(early, .refused(code: "before_meet"))
        let unchecked = await demo.end(dateId: "x", reason: .uncomfortable, entry: .report)
        XCTAssertEqual(unchecked, .refused(code: "not_checked_in"))
    }

    func testMetNeedsNoCheckInAndTheNextReadReportsTheOutcomeUntilItIsSeen() async {
        let demo = demo("B")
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

    func testUncomfortableAndANoShowEndOnceCheckedInANoShowOnlyFromTheMeetTime() async {
        let demo = demo("B")
        _ = await demo.createTestDate(minutes: 0)
        await checkedIn(demo)
        let noShow = await demo.end(dateId: "x", reason: .partnerNoShow, entry: .checkinBarLink)
        guard case .ended(let ended) = noShow else { return XCTFail("expected an end") }
        XCTAssertEqual(ended.reason, .partnerNoShow)

        let other = self.demo("B")
        await checkedIn(other)
        let early = await other.end(dateId: "x", reason: .partnerNoShow, entry: .checkinBarLink)
        XCTAssertEqual(early, .refused(code: "before_meet"))
        let uncomfortable = await other.end(dateId: "x", reason: .uncomfortable, entry: .report)
        guard case .ended(let outcome) = uncomfortable else { return XCTFail("expected an end") }
        XCTAssertEqual(outcome.reason, .uncomfortable)
    }

    func testStayForNowSucceedsAndLeavesTheDateActive() async throws {
        let demo = demo("B")
        let landed = await demo.flagDiscomfort(dateId: "x")
        XCTAssertTrue(landed)
        _ = try await read(demo)
    }

    func testACancelEndsTheDateAsCancelledAndIsRefusedOnceCheckedInOrOnceOver() async {
        let demo = demo("B")
        let result = await demo.cancel(dateId: "x")
        guard case .cancelled(let outcome) = result else { return XCTFail("expected a cancel") }
        XCTAssertEqual(outcome.reason, .cancelled)
        let again = await demo.cancel(dateId: "x")
        XCTAssertEqual(again, .refused(code: "date_not_active"))
        guard case .success(.ended(let read)) = await demo.active(zone: "UTC") else { return XCTFail("expected ended") }
        XCTAssertEqual(read.reason, .cancelled)

        let checked = self.demo("B")
        await checkedIn(checked)
        let refused = await checked.cancel(dateId: "x")
        XCTAssertEqual(refused, .refused(code: "checked_in"))
    }

    func testTheDevMenusEndTheDateMakesAnyLaterEndOrCancelDateNotActive() async {
        let demo = demo("B")
        _ = await demo.endTestDate()
        let end = await demo.end(dateId: "x", reason: .met, entry: .endDateBar)
        XCTAssertEqual(end, .refused(code: "date_not_active"))
        let cancel = await demo.cancel(dateId: "x")
        XCTAssertEqual(cancel, .refused(code: "date_not_active"))
    }

    // ── SHOWUP-197 and 198: each frame's seed, landing and once-failing call ────────────────

    func testEvery197And198FrameCanBeLaunchedAndOnlyThey() {
        for id in DateEndSamples.letters.map({ "197" + $0 }) + CancelSamples.letters.map({ "198" + $0 }) {
            XCTAssertTrue(devLiveFrames.contains(id), id)
        }
        XCTAssertFalse(devLiveFrames.contains("198G"))
        XCTAssertFalse(devLiveFrames.contains("197K"))
    }

    func testTheSheetFramesOpenTheirSheetAtTheirStepTheRestLandOnTheDateScreen() {
        XCTAssertEqual(demoSteps("197B"), [.openWrap])
        XCTAssertEqual(demoSteps("197C"), [.openWrap, .pickMet])
        // D is a problem route before this person's own I'm here: from Report (End date needs your own I'm here).
        XCTAssertEqual(demoSteps("197D"), [.openReport, .pickNoShow])
        for f in ["197E", "197F"] { XCTAssertEqual(demoSteps(f), [.openWrap, .pickNoShow], f) }
        for f in ["197G", "197J"] { XCTAssertEqual(demoSteps(f), [.openWrap, .pickNoShow, .confirmWait], f) }
        XCTAssertEqual(demoSteps("197H"), [.openReport])
        XCTAssertEqual(demoSteps("197I"), [.openReport, .pickUncomfortable])
        for f in ["198B", "198C", "198E", "198I"] { XCTAssertEqual(demoSteps(f), [.openCancel], f) }
        XCTAssertEqual(demoSteps("198D"), [.openCancel, .cancelSent])
        for f in ["197A", "198A", "198F", "198H"] { XCTAssertEqual(demoSteps(f), [], f) }
        for f in devLiveFrames where f.hasPrefix("19") && !f.hasPrefix("199") { XCTAssertEqual(demoLanding(f), .dateScreen, f) }
        // 199's frames do no sheet step: Leonie's end is the step, and the chat frame waits in the chat for it.
        for f in partnerEndFrames { XCTAssertEqual(demoSteps(f), [], f) }
        for f in ["199A", "199B", "199C"] { XCTAssertEqual(demoLanding(f), .dateScreen, f) }
        XCTAssertEqual(demoLanding("199A-chat"), .chat)
    }

    func test199FramesHaveLeonieEndTheDateWithTheirReasonTheChatFrameThreeSecondsIn() {
        XCTAssertEqual(demoPartnerEnd("199A"), DemoPartnerEnd(reason: .partnerNoShow, afterMs: 0))
        XCTAssertEqual(demoPartnerEnd("199B"), DemoPartnerEnd(reason: .uncomfortable, afterMs: 0))
        XCTAssertEqual(demoPartnerEnd("199C"), DemoPartnerEnd(reason: .met, afterMs: 0))
        XCTAssertEqual(demoPartnerEnd("199A-chat"), DemoPartnerEnd(reason: .partnerNoShow, afterMs: 3_000))
        XCTAssertNil(demoPartnerEnd("197A"))
        for f in partnerEndFrames { XCTAssertTrue(devLiveFrames.contains(f), f) }
    }

    func test200FramesAreLiveTheSwitchLandingAtOnceOnTheDateScreenAndThreeSecondsIntoTheChat() {
        XCTAssertTrue(devLiveFrames.contains("200") && devLiveFrames.contains("200-chat"))
        XCTAssertEqual(demoPartnerEnd("200")?.timesOut, true)
        XCTAssertEqual(demoPartnerEnd("200")?.afterMs, 0)
        XCTAssertEqual(demoPartnerEnd("200-chat")?.timesOut, true)
        XCTAssertEqual(demoPartnerEnd("200-chat")?.afterMs, 3_000)
        XCTAssertEqual(demoPartnerEnd("199A")?.timesOut, false)
        XCTAssertEqual(demoLanding("200"), .dateScreen)
        XCTAssertEqual(demoLanding("200-chat"), .chat)
        XCTAssertEqual(demoSteps("200"), [])
        XCTAssertEqual(demoSteps("200-chat"), [])
        XCTAssertEqual(devLiveFrame(DevState(id: "200", ticket: "SHOWUP-200 Your date has ended", label: "200 · Your date has ended")), "200")
        XCTAssertEqual(devLiveFrame(DevState(id: "200-chat", ticket: "SHOWUP-200 Your date has ended",
                                             label: "200-chat · In the chat when the switch lands")), "200-chat")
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
        let other = await ids("A")
        XCTAssertEqual(other?.count, 40)
        XCTAssertNil(demoDeck(frame: "201", dateId: DevDateDemo.demoDateId))
        XCTAssertNil(demoDeck(frame: "A", dateId: DevDateDemo.demoDateId))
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
        let d = demo("200")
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
        let expected: [(EndReason, PartnerScreen)] = [
            (.met, .dateClosedPositive), (.partnerNoShow, .youNoShowed), (.uncomfortable, .dateEndedDiscomfort),
        ]
        for (reason, screen) in expected {
            let d = demo("199C")
            _ = await d.partnerEnds(reason: reason)
            guard case .success(.ended(let o)) = await d.active(zone: "Europe/Berlin") else { return XCTFail("expected ended") }
            XCTAssertEqual(o.partnerScreen, screen, reason.rawValue)
            XCTAssertFalse(o.endedByYou)
            // The app's one routing sends it to Date 08 with that payload.
            XCTAssertEqual(endedRoute(o), .partnerEnded(screen), reason.rawValue)
        }
    }

    func test197FramesAreCheckedInExceptDAndFGAndJAreTenMinutesPastTheMeetTime() async throws {
        for f in DateEndSamples.letters.map({ "197" + $0 }) {
            let d = try await read(demo(f))
            XCTAssertEqual(d.youHere, f != "197D", f)
        }
        for f in ["197A", "197E"] {
            let d = try await read(demo(f))
            XCTAssertEqual(d.meetAt.timeIntervalSince(now), 78 * 60, f)
        }
        for f in ["197F", "197G", "197J"] {
            let d = try await read(demo(f))
            XCTAssertEqual(d.meetAt.timeIntervalSince(now), -10 * 60, f)
            XCTAssertTrue(d.coordinateOpen, f)
        }
    }

    func testJFailsItsFirstEndAndThenEndsTheDateEFailsItsFirstCancelAndThenCancels() async {
        let j = demo("197J")
        let first = await j.end(dateId: "x", reason: .partnerNoShow, entry: .checkinBarLink)
        XCTAssertEqual(first, .failed(.network))
        let second = await j.end(dateId: "x", reason: .partnerNoShow, entry: .checkinBarLink)
        guard case .ended(let outcome) = second else { return XCTFail("expected an end") }
        XCTAssertEqual(outcome.reason, .partnerNoShow)

        let e = demo("198E")
        let failed = await e.cancel(dateId: "x")
        XCTAssertEqual(failed, .failed(.network))
        let cancelled = await e.cancel(dateId: "x")
        guard case .cancelled(let out) = cancelled else { return XCTFail("expected a cancel") }
        XCTAssertEqual(out.reason, .cancelled)
    }

    func testTheEndFollowsTheServersRulesBeforeMeetAndNotCheckedInRefuseWeMetNeedsNoCheckIn() async {
        let e = demo("197E")
        let early = await e.end(dateId: "x", reason: .partnerNoShow, entry: .endDateBar)
        XCTAssertEqual(early, .refused(code: "before_meet"))
        let uncomfortable = await e.end(dateId: "x", reason: .uncomfortable, entry: .report)
        guard case .ended = uncomfortable else { return XCTFail("expected an end") }

        let d = demo("197D")
        let gated = await d.end(dateId: "x", reason: .uncomfortable, entry: .report)
        XCTAssertEqual(gated, .refused(code: "not_checked_in"))
        let met = await d.end(dateId: "x", reason: .met, entry: .endDateBar)
        guard case .ended = met else { return XCTFail("expected an end") }
    }

    func test198FramesOpenWithTheChatLockedFarOutOpenNearAndTheChangeWindowClosedAtI() async throws {
        let b = try await read(demo("198B"))
        XCTAssertFalse(b.coordinateOpen)
        XCTAssertGreaterThanOrEqual(b.meetAt.timeIntervalSince(now), 91 * 60)
        XCTAssertFalse(b.youHere)

        let c = try await read(demo("198C"))
        XCTAssertTrue(c.coordinateOpen)
        XCTAssertLessThanOrEqual(c.meetAt.timeIntervalSince(now), 90 * 60)

        let i = try await read(demo("198I"))
        XCTAssertTrue(i.coordinateOpen)
        XCTAssertEqual(i.change?.allowed, false)
        XCTAssertEqual(i.meetAt.timeIntervalSince(now), 25 * 60)

        let f = try await read(demo("198F"))
        XCTAssertTrue(f.youHere)
        let a = try await read(demo("198A"))
        XCTAssertFalse(a.youHere)
    }

    func testDHoldsMyTimeRequestOnTheServerAndACheckedInCancelIsRefused() async throws {
        let d = try await read(demo("198D"))
        XCTAssertEqual(d.change?.pending.filter(\.byYou).map(\.kind), [.time])
        let f = demo("198F")
        let refused = await f.cancel(dateId: "x")
        XCTAssertEqual(refused, .refused(code: "checked_in"))
    }

    func test198HOpensOnTheMatchHavingCancelledOnThisPerson() async {
        guard case .success(.ended(let outcome)) = await demo("198H").active(zone: "Europe/Berlin") else {
            return XCTFail("expected an ended read")
        }
        XCTAssertEqual(outcome.reason, .cancelled)
        XCTAssertFalse(outcome.endedByYou)
    }

    func testLeonieCancellingEndsTheDateOnHerSideLeonieEndingItReportsHerReasonAndASecondEndFindsItOver() async {
        let c = demo("198C")
        let first = await c.partnerCancels()
        XCTAssertTrue(first)
        guard case .success(.ended(let out)) = await c.active(zone: "Europe/Berlin") else { return XCTFail("expected ended") }
        XCTAssertEqual(out.reason, .cancelled)
        XCTAssertFalse(out.endedByYou)
        let again = await c.partnerCancels()
        XCTAssertFalse(again)

        let expected: [(EndReason, OutcomeReason)] = [(.met, .met), (.partnerNoShow, .partnerNoShow), (.uncomfortable, .uncomfortable)]
        for (reason, outcome) in expected {
            let d = demo("197A")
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
        let d = demo("198A")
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
        XCTAssertEqual(imHereAddendumFrames, ["216A", "216A-partner", "216B"])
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

    func testAPlaceSuggestionLeoniesSuggestionAndAPlainMessageNeverTakeTheLinkAway() async throws {
        let b = demo("212B")
        guard case .success = await b.send(dateId: "demo-date", reason: nil, body: "See you soon", clientId: "m1") else {
            return XCTFail("not sent")
        }
        let plain = try await read(b)
        XCTAssertNil(plain.cancelLinkGone)
        let a = demo("212A")
        let theirTime = await a.matchSuggests(kind: .time)
        let theirPlace = await a.matchSuggests(kind: .place)
        XCTAssertTrue(theirTime && theirPlace)
        let theirs = try await read(a)
        XCTAssertNil(theirs.cancelLinkGone)
        let request = SuggestRequest(kind: .place, time: nil, placeId: "p-nove", entry: .chatChip, fromSearch: false,
                                     clientId: "c2", tz: "Europe/Berlin")
        guard case .sent = await a.suggest(dateId: "demo-date", request: request) else { return XCTFail("not sent") }
        let mine = try await read(a)
        XCTAssertNil(mine.cancelLinkGone)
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
