// CallOffModelTests.swift
// ShowUp · Date 11's models (SHOWUP-215): the chat's card and sheet, the Date screen's answer (entry `date_screen`) and Match
// again's toggle. Each call is answered from values the test sets; every 409 is read as "the server holds a different state".

import XCTest
@testable import ShowUpWelcome

actor FakeCallOffStore: CallOffStoring {
    var requestResult: CallOffRequestResult
    var answerResult: CallOffAnswerResult
    var matchResult: MatchAgainResult = .stored
    private(set) var calls: [String] = []
    private(set) var entries: [CallOffEntry] = []
    private(set) var matchTaps: [MatchAgainAnswer] = []
    var delay: Double = 0
    /// One delay per Match again call, taken in the order the calls START.
    var matchDelays: [Double] = []

    init(requested: CallOff, answered: CallOffAnswerResult) {
        requestResult = .requested(requested)
        answerResult = answered
    }

    func set(request value: CallOffRequestResult) { requestResult = value }
    func set(answer value: CallOffAnswerResult) { answerResult = value }
    func set(match value: MatchAgainResult) { matchResult = value }
    func set(delay value: Double) { delay = value }
    func set(matchDelays value: [Double]) { matchDelays = value }

    /// The server's own read after a stored request or Keep, as the real server answers the chat's next poll. Without it the
    /// poll (every 0.05 s here) reads the date as it was before the call and the card goes back to the old mode.
    private var server: (store: FakeDateStore, date: ActiveDate)?
    func mirror(into store: FakeDateStore, date: ActiveDate) { server = (store, date) }

    private func store(_ callOff: CallOff) async {
        guard var date = server?.date else { return }
        date.callOff = callOff
        date.canCallOff = false
        await server?.store.setRead(.success(.active(date)))
    }

    func request(dateId: String) async -> CallOffRequestResult {
        calls.append("request")
        if delay > 0 { try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000)) }
        if case .requested(let callOff) = requestResult { await store(callOff) }
        return requestResult
    }

    func answer(dateId: String, choice: CallOffChoice, entry: CallOffEntry) async -> CallOffAnswerResult {
        calls.append("answer:\(choice.rawValue)")
        entries.append(entry)
        if delay > 0 { try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000)) }
        if case .kept(let callOff) = answerResult { await store(callOff) }
        return answerResult
    }

    func matchAgain(dateId: String, answer: MatchAgainAnswer) async -> MatchAgainResult {
        let wait = matchDelays.isEmpty ? 0 : matchDelays.removeFirst()
        if wait > 0 { try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000)) }
        matchTaps.append(answer)
        return matchResult
    }
}

actor FakeCallOffCancelStore: CancelStoring {
    var result: CancelResult
    private(set) var sent: [(message: String, entry: CancelEntry)] = []
    init(_ result: CancelResult) { self.result = result }
    func set(_ value: CancelResult) { result = value }
    func cancel(dateId: String, message: String) async -> CancelResult {
        await cancel(dateId: dateId, message: message, entry: .cancelLink)
    }
    func cancel(dateId: String, message: String, entry: CancelEntry) async -> CancelResult {
        sent.append((message, entry))
        return result
    }
}

@MainActor
final class CallOffModelTests: XCTestCase {
    private let meet = Date(timeIntervalSince1970: 1_793_728_800)
    private var now: Date { meet.addingTimeInterval(-78 * 60) }
    private var models: [ChatModel] = []

    override func tearDown() {
        models.forEach { $0.onScreen(false) }
        models = []
    }

    private func date(_ callOff: CallOff? = nil, canCallOff: Bool = false) -> ActiveDate {
        var d = DateSamples.date
        d.id = "d1"
        d.meetAt = meet
        d.unlockAt = meet.addingTimeInterval(-90 * 60)
        d.coordinateOpen = true
        d.chatTutorialSeen = true
        d.canCallOff = canCallOff
        d.callOff = callOff
        return d
    }

    private func asked(byYou: Bool, kept: Bool = false) -> CallOff {
        CallOff(sentAt: meet.addingTimeInterval(-81 * 60), deadline: meet, requestedByYou: byYou, status: kept ? .kept : .open)
    }

    private let calledOff = EndedOutcome(dateId: "d1", name: "Leonie", endedByYou: false, reason: .calledOff)

    private func chat(_ d: ActiveDate, thread: [ChatMessage] = [], callOffs: FakeCallOffStore? = nil,
                      cancels: FakeCallOffCancelStore? = nil, dates: FakeDateStore = FakeDateStore(),
                      ledger: InMemoryCallOffLedger = InMemoryCallOffLedger(),
                      analytics: RecordingAnalytics = RecordingAnalytics()) async -> ChatModel {
        let store = FakeChatStore()
        await store.setThread(.success(thread))
        await dates.setRead(.success(.active(d)))
        let model = ChatModel(store: store, dates: dates, analytics: analytics, clock: { [unowned self] in self.now },
                              zone: { TimeZone(identifier: "Europe/Berlin")! }, pollEvery: 0.05,
                              callOffs: callOffs, cancels: cancels, ledger: ledger)
        models.append(model)
        model.open(d, entry: .openChat)
        await settle()
        return model
    }

    private func settle(_ seconds: Double = 0.1) async { try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000)) }

    private var mine: ChatMessage {
        ChatMessage(id: "m1", reason: .cantMakeIt, body: ChatSamples.callOffCantMakeIt, fromYou: true, sentAt: now, read: false)
    }

    // MARK: the chat's card

    func testRequestingStoresTheCallOffAndTheCardGoesFromTheOfferToWaiting() async {
        let store = FakeCallOffStore(requested: asked(byYou: true), answered: .failed(.server))
        let dates = FakeDateStore()
        await store.mirror(into: dates, date: date(canCallOff: true))
        let m = await chat(date(canCallOff: true), thread: [mine], callOffs: store, dates: dates)
        XCTAssertEqual(m.ui.cardMode, .offer)
        m.requestCallOff()
        await settle()
        XCTAssertEqual(m.ui.cardMode, .waiting)
        XCTAssertFalse(m.ui.callOffSending)
        let calls = await store.calls
        XCTAssertEqual(calls, ["request"])
    }

    func testAFailedRequestShowsTheSendErrorAndATapOnItTriesTheSameCallAgain() async {
        let store = FakeCallOffStore(requested: asked(byYou: true), answered: .failed(.server))
        await store.set(request: .failed(.network))
        let dates = FakeDateStore()
        await store.mirror(into: dates, date: date(canCallOff: true))
        let m = await chat(date(canCallOff: true), thread: [mine], callOffs: store, dates: dates)
        m.requestCallOff()
        await settle()
        XCTAssertTrue(m.ui.callOffFailed)
        XCTAssertEqual(m.ui.cardMode, .offer, "nothing changed on screen")
        await store.set(request: .requested(asked(byYou: true)))
        m.retryCallOff()
        await settle()
        XCTAssertFalse(m.ui.callOffFailed)
        XCTAssertEqual(m.ui.cardMode, .waiting)
        let calls = await store.calls
        XCTAssertEqual(calls, ["request", "request"])
    }

    func testTheButtonsAreInertWhileACallIsOnItsWay() async {
        let store = FakeCallOffStore(requested: asked(byYou: true), answered: .failed(.server))
        await store.set(delay: 0.3)
        let m = await chat(date(canCallOff: true), thread: [mine], callOffs: store)
        m.requestCallOff()
        m.requestCallOff()
        await settle(0.05)
        XCTAssertTrue(m.ui.callOffSending)
        await settle(0.4)
        let calls = await store.calls
        XCTAssertEqual(calls, ["request"], "a second tap while the first is on its way does nothing")
    }

    func testAgreeEndsTheDateForBothThroughTheOutcomeAndSendsTheChatEntry() async {
        let store = FakeCallOffStore(requested: asked(byYou: true), answered: .agreed(calledOff))
        let m = await chat(date(asked(byYou: false)), callOffs: store)
        XCTAssertEqual(m.ui.cardMode, .request)
        m.agreeCallOff()
        await settle()
        XCTAssertEqual(m.ui.outcome, calledOff)
        let entries = await store.entries
        XCTAssertEqual(entries, [.chat])
    }

    func testKeepFromTheRequestTurnsTheCardToKept() async {
        let kept = CallOff(sentAt: meet.addingTimeInterval(-81 * 60), deadline: meet, requestedByYou: false, status: .kept)
        let store = FakeCallOffStore(requested: asked(byYou: true), answered: .kept(kept))
        let dates = FakeDateStore()
        await store.mirror(into: dates, date: date(asked(byYou: false)))
        let m = await chat(date(asked(byYou: false)), callOffs: store, dates: dates)
        m.keepFromRequest()
        await settle()
        XCTAssertEqual(m.ui.cardMode, .kept)
        let calls = await store.calls
        XCTAssertEqual(calls, ["answer:keep"])
    }

    func testARedLineGoesWhenAReadMovesTheCardToAnotherMode() async {
        let store = FakeCallOffStore(requested: asked(byYou: true), answered: .failed(.server))
        await store.set(request: .failed(.network))
        let dates = FakeDateStore()
        let m = await chat(date(canCallOff: true), thread: [mine], callOffs: store, dates: dates)
        m.requestCallOff()
        await settle()
        XCTAssertTrue(m.ui.callOffFailed)
        await dates.setRead(.success(.active(date(asked(byYou: true)))))
        await settle(0.3)
        XCTAssertEqual(m.ui.cardMode, .waiting, "the server had stored it after all")
        XCTAssertFalse(m.ui.callOffFailed, "no stale red line under B")
    }

    func testARefusedAnswerReadsTheDateAgainAndShowsWhatTheServerSaysNow() async {
        let store = FakeCallOffStore(requested: asked(byYou: true), answered: .refused(code: "call_off_expired"))
        let dates = FakeDateStore()
        let m = await chat(date(asked(byYou: false)), callOffs: store, dates: dates)
        await dates.setRead(.success(.ended(EndedOutcome(dateId: "d1", name: "Leonie", endedByYou: true, reason: .cancelled))))
        m.agreeCallOff()
        await settle(0.2)
        XCTAssertNotNil(m.ui.outcome, "the end the server holds is shown")
        XCTAssertFalse(m.ui.callOffFailed, "a 409 is no error")
    }

    func testTheRequestersFToIMoveIsKeptOnThePhoneAndSurvivesAReopen() async {
        let ledger = InMemoryCallOffLedger()
        let m = await chat(date(asked(byYou: true, kept: true)), thread: [mine], callOffs: nil, ledger: ledger)
        XCTAssertEqual(m.ui.cardMode, .declined)
        m.keepDeclined()
        XCTAssertEqual(m.ui.cardMode, .kept)
        XCTAssertTrue(ledger.kept("d1"))
        let again = await chat(date(asked(byYou: true, kept: true)), thread: [mine], ledger: ledger)
        XCTAssertEqual(again.ui.cardMode, .kept)
    }

    // MARK: G and H

    func testCancelMyDateOpensGAndFiresItsEventOnce() async {
        let analytics = RecordingAnalytics()
        let m = await chat(date(asked(byYou: true, kept: true)), thread: [mine], cancels: FakeCallOffCancelStore(.failed(.network)),
                           analytics: analytics)
        m.openCancelSheet()
        XCTAssertTrue(m.ui.cancelSheet)
        let shown = analytics.entries.filter { $0.event == "calloff_cancel_confirm_shown" }
        XCTAssertEqual(shown.count, 1)
        XCTAssertEqual(shown[0].properties["date_id"] as? String, "d1")
        XCTAssertEqual(shown[0].properties["minutes_before_start"] as? Int, 78)
        XCTAssertNil(shown[0].properties["message"], "no payload carries the message")
    }

    func testKeepMyDateAndTheScrimCloseTheSheetAndTheRequesterStays() async {
        let m = await chat(date(asked(byYou: true, kept: true)), thread: [mine], cancels: FakeCallOffCancelStore(.failed(.network)))
        m.openCancelSheet()
        m.keepFromSheet()
        XCTAssertFalse(m.ui.cancelSheet)
        XCTAssertEqual(m.ui.cardMode, .kept)
    }

    func testConfirmingCancelsWithTheCallOffCardEntryAndTheICantMakeItTodayMessage() async {
        let cancelled = EndedOutcome(dateId: "d1", name: "Leonie", endedByYou: true, reason: .cancelled, cancelEntry: .calloffCard)
        let cancels = FakeCallOffCancelStore(.cancelled(cancelled))
        let m = await chat(date(asked(byYou: true, kept: true)), thread: [mine], cancels: cancels)
        m.openCancelSheet()
        m.confirmCancel()
        await settle()
        XCTAssertEqual(m.ui.outcome, cancelled)
        let sent = await cancels.sent
        XCTAssertEqual(sent.count, 1)
        XCTAssertEqual(sent[0].entry, .calloffCard)
        XCTAssertEqual(sent[0].message, ChatSamples.callOffCantMakeIt)
    }

    func testAFailedCancelIsHAndTheSameButtonTriesAgain() async {
        let cancelled = EndedOutcome(dateId: "d1", name: "Leonie", endedByYou: true, reason: .cancelled)
        let cancels = FakeCallOffCancelStore(.failed(.network))
        let m = await chat(date(asked(byYou: true, kept: true)), thread: [mine], cancels: cancels)
        m.openCancelSheet()
        m.confirmCancel()
        await settle()
        XCTAssertTrue(m.ui.cancelSheet)
        XCTAssertTrue(m.ui.cancelFailed)
        XCTAssertFalse(m.ui.cancelling)
        XCTAssertNil(m.ui.outcome)
        await cancels.set(.cancelled(cancelled))
        m.confirmCancel()
        await settle()
        XCTAssertEqual(m.ui.outcome, cancelled)
    }

    func testARefusedCancelClosesTheSheetAndReadsTheDateInsteadOfLoopingOnH() async {
        let cancels = FakeCallOffCancelStore(.refused(code: "date_not_active"))
        let m = await chat(date(asked(byYou: true, kept: true)), thread: [mine], cancels: cancels)
        m.openCancelSheet()
        m.confirmCancel()
        await settle()
        XCTAssertFalse(m.ui.cancelSheet)
        XCTAssertFalse(m.ui.cancelFailed)
        XCTAssertFalse(m.ui.cancelling)
    }

    func testTheSheetOnlyOpensOnTheDeclinedCard() async {
        let m = await chat(date(asked(byYou: true)), thread: [mine], cancels: FakeCallOffCancelStore(.failed(.network)))
        m.openCancelSheet()
        XCTAssertFalse(m.ui.cancelSheet)
    }

    // MARK: the Date screen's card (E)

    func testTheDateScreensAgreeSendsTheDateScreenEntryAndLandsOnTheEnd() async {
        let store = FakeCallOffStore(requested: asked(byYou: true), answered: .agreed(calledOff))
        let dates = FakeDateStore()
        await dates.setRead(.success(.active(date(asked(byYou: false)))))
        let model = DateModel(store: dates, clock: { [unowned self] in self.now }, pollEvery: 60, callOffs: store)
        model.arrived(referrer: nil)
        await settle()
        model.answerCallOff(.agree)
        await settle()
        XCTAssertEqual(model.state.ended, calledOff)
        let entries = await store.entries
        XCTAssertEqual(entries, [.dateScreen])
    }

    func testTheDateScreensKeepTurnsTheRequestIntoKeptAndAFailureShowsTheRetry() async {
        let kept = CallOff(sentAt: meet.addingTimeInterval(-81 * 60), deadline: meet, requestedByYou: false, status: .kept)
        let store = FakeCallOffStore(requested: asked(byYou: true), answered: .failed(.network))
        let dates = FakeDateStore()
        await dates.setRead(.success(.active(date(asked(byYou: false)))))
        let model = DateModel(store: dates, clock: { [unowned self] in self.now }, pollEvery: 60, callOffs: store)
        model.arrived(referrer: nil)
        await settle()
        model.answerCallOff(.keep)
        await settle()
        XCTAssertTrue(model.state.callOffFailed)
        await store.set(answer: .kept(kept))
        model.retryCallOff()
        await settle()
        XCTAssertFalse(model.state.callOffFailed)
        XCTAssertNil(model.state.date?.callOffForYou, "kept leaves the Date screen's slot")
    }

    func testAReadAskedBeforeKeepDoesNotBringTheRequestBack() async {
        let kept = CallOff(sentAt: meet.addingTimeInterval(-81 * 60), deadline: meet, requestedByYou: false, status: .kept)
        let store = FakeCallOffStore(requested: asked(byYou: true), answered: .kept(kept))
        let dates = FakeDateStore()
        let before = date(asked(byYou: false))
        await dates.setRead(.success(.active(before)))
        let model = DateModel(store: dates, clock: { [unowned self] in self.now }, pollEvery: 60, callOffs: store)
        model.arrived(referrer: nil)
        await settle()
        await dates.pauseNextRead()
        model.foreground() // a read on its way
        await settle(0.05)
        model.answerCallOff(.keep)
        await settle(0.05)
        await dates.resumeRead(.success(.active(before)))
        await settle(0.05)
        XCTAssertNil(model.state.date?.callOffForYou)
    }

    // MARK: Match again

    func testEveryTapIsSentAndShownAtOnceAndAFailedTapPutsTheStoredAnswerBack() async {
        let store = FakeCallOffStore(requested: asked(byYou: true), answered: .failed(.server))
        let model = MatchAgainModel(dateId: "d1", initial: nil, store: store)
        model.tap(.yes)
        XCTAssertEqual(model.answer, .yes)
        await settle()
        model.tap(.no)
        XCTAssertEqual(model.answer, .no, "a toggle: the tap shows at once")
        await settle()
        await store.set(match: .failed(.network))
        model.tap(.yes)
        await settle()
        XCTAssertEqual(model.answer, .no, "the failed tap is put back")
        let taps = await store.matchTaps
        XCTAssertEqual(taps, [.yes, .no, .yes])
    }

    func testALockedAnswerShowsTheStoredOneAgain() async {
        let store = FakeCallOffStore(requested: asked(byYou: true), answered: .failed(.server))
        await store.set(match: .refused(code: "match_again_closed"))
        let model = MatchAgainModel(dateId: "d1", initial: .yes, store: store)
        model.tap(.no)
        await settle()
        XCTAssertEqual(model.answer, .yes)
    }

    func testTwoQuickTapsReachTheServerInTheOrderTheyWereMade() async {
        let store = FakeCallOffStore(requested: asked(byYou: true), answered: .failed(.server))
        await store.set(matchDelays: [0.2, 0])
        let model = MatchAgainModel(dateId: "d1", initial: nil, store: store)
        model.tap(.yes)
        model.tap(.no)
        await model.settle()
        let taps = await store.matchTaps
        XCTAssertEqual(taps, [.yes, .no], "the first tap's slow request does not let the second overtake it")
        XCTAssertEqual(model.answer, .no)
    }

    func testSettleWaitsForATapInFlight() async {
        let store = FakeCallOffStore(requested: asked(byYou: true), answered: .failed(.server))
        await store.set(matchDelays: [0.2])
        let model = MatchAgainModel(dateId: "d1", initial: nil, store: store)
        model.tap(.yes)
        let before = await store.matchTaps
        XCTAssertTrue(before.isEmpty, "the request is still in flight")
        await model.settle()
        let after = await store.matchTaps
        XCTAssertEqual(after, [.yes])
    }

    func testTheAppKeepsOneModelPerDateSoARebuiltScreenShowsTheLatestTap() async {
        let store = FakeCallOffStore(requested: asked(byYou: true), answered: .failed(.server))
        let models = MatchAgainModels()
        let outcome = EndedOutcome(dateId: "d1", name: "Leonie", endedByYou: false, reason: .calledOff, matchAgain: .yes)
        let first = models.model(for: outcome, store: store)
        first.tap(.no)
        await first.settle()
        let again = models.model(for: outcome, store: store)
        XCTAssertTrue(first === again)
        XCTAssertEqual(again.answer, .no, "not the outcome's stale yes")
    }
}
