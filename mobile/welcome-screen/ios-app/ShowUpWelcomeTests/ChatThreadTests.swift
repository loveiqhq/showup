// ChatThreadTests.swift
// ShowUp · the thread's order, the system lines' copy, and the chat model's Date 05 half: the suggestions read
// with the thread, and `I agree` and `Keep the original` in it (SHOWUP-196, 221). Android's `ChatThreadTest.kt` and
// `ChatThreadModelTest.kt`, case for case.

import XCTest
@testable import ShowUpWelcome

/// The Date 05 suggestions the thread tests share: 18:15 in Berlin on 2026-11-03.
enum ThreadSamples {
    static let berlin = TimeZone(identifier: "Europe/Berlin")!

    /// `hhmm` is Berlin time (CET, one hour ahead of UTC).
    static func at(_ hour: Int, _ minute: Int) -> Date {
        Date(timeIntervalSince1970: 1_793_664_000 + Double((hour - 1) * 3600 + minute * 60)) // 2026-11-03T00:00:00Z
    }

    /// Leonie's pending time suggestion: 18:30, answer by 17:30, sent 17:10.
    static let theirsTime = ChangeSuggestion(
        id: "t1", kind: .time, byYou: false, time: at(18, 30), place: nil,
        wasTime: at(18, 15), wasPlaceName: nil, deadline: at(17, 30), createdAt: at(17, 10))

    /// My pending time suggestion: 18:45, sent 17:12.
    static let mineTime = edited(theirsTime, "m1") {
        $0.byYou = true
        $0.time = at(18, 45)
        $0.createdAt = at(17, 12)
    }

    /// I kept Leonie's 18:15; and Leonie kept mine.
    static let youKept = edited(theirsTime, "k1") {
        $0.status = .kept
        $0.answeredAt = at(17, 21)
    }
    static let theyKept = edited(mineTime, "k2") {
        $0.status = .kept
        $0.answeredAt = at(17, 22)
    }

    /// Leonie's from before messaging opened at 16:45, still open then.
    static let early = edited(theirsTime, "e1") {
        $0.createdAt = at(15, 2)
        $0.messagingOpenedAt = at(16, 45)
    }

    /// Leonie's place, still open when places were retired.
    static let retired = ChangeSuggestion(
        id: "p1", kind: .place, byYou: false, time: nil,
        place: ChangePlace(placeId: "pl1", name: "Bar Lenz", type: .bar, address: "Reichenberger Str. 9"),
        wasTime: at(18, 15), wasPlaceName: "Cafe Krone", deadline: at(17, 30), createdAt: at(17, 12), status: .retired,
        answeredAt: at(17, 25))

    static func edited(_ from: ChangeSuggestion, _ id: String, _ edit: (inout ChangeSuggestion) -> Void) -> ChangeSuggestion {
        var s = from
        s.id = id
        edit(&s)
        return s
    }

    static var agreedTime: ChangeSuggestion {
        var s = theirsTime
        s.status = .agreed
        s.answeredAt = at(17, 20)
        return s
    }

    static var replaced: ChangeSuggestion {
        var s = theirsTime
        s.id = "t0"
        s.status = .replaced
        s.createdAt = at(17, 5)
        return s
    }

    static var expired: ChangeSuggestion {
        var s = theirsTime
        s.id = "t2"
        s.status = .expired
        s.expiredAt = at(17, 30)
        s.expiredBindingTime = at(18, 15)
        return s
    }

    static func message(_ id: String, _ hour: Int, _ minute: Int, fromYou: Bool) -> ChatMessage {
        ChatMessage(id: id, reason: nil, body: "m\(id)", fromYou: fromYou, sentAt: at(hour, minute),
                    read: fromYou ? false : nil)
    }
}

final class ChatThreadTests: XCTestCase {
    private let berlin = ThreadSamples.berlin
    private typealias S = ThreadSamples

    private func ids(_ items: [ThreadItem]) -> [String] { items.map { $0.id } }

    func testMessagesCardsAndSystemLinesInterleaveByTimeOldestFirst() {
        var agreed = S.theirsTime
        agreed.status = .agreed
        agreed.answeredAt = S.at(17, 20)
        let items = buildThread(
            messages: [S.message("a", 17, 0, fromYou: false), S.message("b", 17, 15, fromYou: true),
                       S.message("c", 17, 40, fromYou: false)],
            suggestions: [S.replaced, agreed], name: "Leonie", zone: berlin)
        XCTAssertEqual(ids(items), ["message:a", "card:t0", "card:t1", "message:b", "system:t1", "message:c"])
    }

    private func thread(_ suggestions: [ChangeSuggestion], _ messages: [ChatMessage] = []) -> [String] {
        ids(buildThread(messages: messages, suggestions: suggestions, name: "Leonie", zone: berlin))
    }

    private func line(_ s: ChangeSuggestion) -> (text: String, agreed: Bool)? {
        guard case .system(_, let text, let agreed, _)? = systemLine(for: s, name: "Leonie", zone: berlin) else { return nil }
        return (text, agreed)
    }

    func testAnAnswersLineSitsAtAnsweredAtAndAnExpiredOneAtExpiredAtTheCardKeepsCreatedAt() {
        XCTAssertEqual(thread([S.expired, S.retired], [S.message("x", 17, 32, fromYou: false)]),
                       ["card:t2", "card:p1", "system:p1", "system:t2", "message:x"])
        XCTAssertEqual(thread([S.youKept], [S.message("m", 17, 15, fromYou: true)]), ["card:k1", "message:m", "system:k1"])
    }

    func testAReplacedCardStaysInPlaceAndLeavesNoSystemLine() {
        XCTAssertEqual(thread([S.replaced, S.theirsTime]), ["card:t0", "card:t1"])
        XCTAssertNil(line(S.replaced))
        XCTAssertNil(line(S.theirsTime))
    }

    func testMessagesThatFailedToSendStayAtTheFootAfterEveryCard() {
        var failed = S.message("f", 17, 0, fromYou: true)
        failed.failed = true
        XCTAssertEqual(thread([S.theirsTime], [failed, S.message("a", 17, 1, fromYou: false)]),
                       ["message:a", "card:t1", "message:f"])
    }

    func testTheEarlyCardIsFirstWithItsLineUnderItWhateverTheMessagesTimesAre() {
        let items = buildThread(messages: [S.message("a", 14, 0, fromYou: false)], suggestions: [S.mineTime, S.early],
                                name: "Leonie", zone: berlin)
        XCTAssertEqual(ids(items), ["card:e1", "system:e1:opened", "message:a", "card:m1"])
        guard case .system(_, let text, let agreed, _) = items[1] else { return XCTFail("expected the opened line") }
        XCTAssertEqual(text, "Messaging opened at 16:45 — answer Leonie's suggestion here or on the main screen.")
        XCTAssertFalse(agreed)
    }

    func testMyOwnEarlyCardIsFirstAndPostsNoOpenedLine() {
        let mine = S.edited(S.early, "e1") { $0.byYou = true }
        XCTAssertEqual(thread([mine], [S.message("a", 16, 50, fromYou: true)]), ["card:e1", "message:a"])
    }

    func testAnEarlyCardAnsweredLaterKeepsItsPlaceAndItsLineAndTheAnswersLineGoesByTime() {
        let kept = S.edited(S.early, "e1") {
            $0.status = .kept
            $0.answeredAt = S.at(17, 21)
        }
        let items = thread([kept], [S.message("a", 17, 0, fromYou: false)])
        XCTAssertEqual(items, ["card:e1", "system:e1:opened", "message:a", "system:e1"])
        XCTAssertEqual(Set(items).count, items.count, "ids are unique for the list")
    }

    func testEachAnswersLineIsTheTicketsCopyOnlyAnAgreementInTheSuccessTone() {
        XCTAssertEqual(line(S.agreedTime)?.text, "Meet time is now 18:30")
        XCTAssertEqual(line(S.agreedTime)?.agreed, true)
        for (s, text) in [(S.expired, "No answer by 17:30 — 18:15 stays."), (S.youKept, "You kept 18:15."),
                          (S.theyKept, "Leonie kept 18:15."),
                          (S.retired, "Place changes are no longer possible, so Cafe Krone stays.")] {
            XCTAssertEqual(line(s)?.text, text)
            XCTAssertEqual(line(s)?.agreed, false, text)
        }
    }

    func testAnAnswerMissingItsFactPostsNoLineRatherThanAWrongOne() {
        XCTAssertNil(line(S.edited(S.expired, "a") { $0.expiredBindingTime = nil }))
        XCTAssertNil(line(S.edited(S.youKept, "b") { $0.answeredAt = nil }))
        XCTAssertNil(line(S.edited(S.retired, "c") { $0.wasPlaceName = nil }))
    }

    func testTheCardCopyIsTheTicketsWordForWord() {
        XCTAssertEqual(ChangeCopy.cardYou, "You suggested")
        XCTAssertEqual(ChangeCopy.cardThey("Leonie"), "Leonie suggested")
        XCTAssertEqual(ChangeCopy.waitingFor("Leonie"), "Waiting for Leonie")
        XCTAssertEqual(ChangeCopy.agreedAt("17:20"), "Agreed · 17:20")
        XCTAssertEqual(ChangeCopy.replaced, "Replaced by a new suggestion")
        XCTAssertEqual(ChangeCopy.expired("17:30"), "Expired · not agreed by 17:30")
        XCTAssertEqual(ChangeCopy.answerBy("17:30"), "Answer by 17:30")
        XCTAssertEqual(ChangeCopy.untilYouAgree + ChangeCopy.untilBinding("18:15"), "Until you agree, 18:15 stays.")
        XCTAssertEqual(ChangeCopy.keep, "Keep the original")
        XCTAssertEqual(ChangeCopy.keptYou, "You kept the original")
        XCTAssertEqual(ChangeCopy.keptThey("Leonie"), "Leonie kept the original")
        XCTAssertEqual(ChangeCopy.retired, "No longer possible")
        XCTAssertEqual(ChangeCopy.agreeFailed, "Couldn't agree. Check your connection and try again.")
    }

}

@MainActor
final class ChatThreadModelTests: XCTestCase {
    private typealias S = ThreadSamples
    private let meet = ThreadSamples.at(18, 0)
    private let clock = TestClock(ThreadSamples.at(17, 42))
    private var models: [ChatModel] = []

    private var date: ActiveDate {
        ActiveDate(id: "d1", meetAt: meet, meetDay: "today", unlockAt: meet.addingTimeInterval(-90 * 60), coordinateOpen: true,
                   place: DatePlace(name: "Cafe Krone", address: "Oranienstrasse 42, Kreuzberg"),
                   match: DateMatch(userId: "u2", name: "Leonie", age: 28, district: "Neukölln", distanceKm: 1,
                                    photoUrl: nil, showUp: ShowUpRecord(confirmed: 4, counted: 5)),
                   motivationYou: "long_term", motivationThem: "long_term",
                   sharedVibes: [], sharedInterests: [], unread: nil, chatTutorialSeen: true, changeAllowed: true)
    }

    /// A clock a test moves while the chat is open.
    private final class TestClock {
        var now: Date
        init(_ now: Date) { self.now = now }
    }

    override func tearDown() async throws {
        models.forEach { $0.onScreen(false) }
        models = []
    }

    private func settle(_ seconds: Double = 0.08) async {
        try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
    }

    private func opened(_ store: FakeChatStore, _ dates: FakeDateStore, _ changes: FakeChangeStore,
                        _ analytics: RecordingAnalytics, pollEvery: TimeInterval = 5) async -> ChatModel {
        await dates.setRead(.success(.active(date)))
        let model = ChatModel(store: store, dates: dates, analytics: analytics, clock: { [clock] in clock.now },
                              zone: { TimeZone(identifier: "Europe/Berlin")! }, pollEvery: pollEvery, received: nil,
                              changes: changes)
        models.append(model)
        model.open(date, entry: .openChat)
        await settle()
        return model
    }

    func testTheSuggestionsAreReadWithTheThreadAndHeldBesideTheMessagesNotAmongThem() async {
        let store = FakeChatStore(), dates = FakeDateStore(), changes = FakeChangeStore()
        await changes.setSuggestions(.success([S.theirsTime]))
        await store.setThread(.success([S.message("a", 17, 0, fromYou: false)]))
        let model = await opened(store, dates, changes, RecordingAnalytics())
        XCTAssertEqual(model.ui.suggestions, [S.theirsTime])
        XCTAssertEqual(model.ui.messages.count, 1)
        let reads = await changes.suggestionReads
        XCTAssertEqual(reads, 1)
    }

    func testASuggestionIsNotAMessageSoItFiresNoMessageEvent() async {
        let store = FakeChatStore(), dates = FakeDateStore(), changes = FakeChangeStore()
        let analytics = RecordingAnalytics()
        await changes.setSuggestions(.success([S.theirsTime, S.mineTime]))
        let model = await opened(store, dates, changes, analytics)
        XCTAssertEqual(model.ui.suggestions.count, 2)
        XCTAssertTrue(analytics.entries.filter { $0.event == "message_received" || $0.event == "message_sent" }.isEmpty)
    }

    func testACardWithNoMessageIsNotTheStartGrid() async {
        let changes = FakeChangeStore()
        await changes.setSuggestions(.success([S.mineTime]))
        let model = await opened(FakeChatStore(), FakeDateStore(), changes, RecordingAnalytics())
        XCTAssertFalse(model.ui.start)
    }

    func testIAgreeSendsTheThreadSurfaceThenReadsTheDateTheThreadAndTheSuggestionsAgain() async {
        let store = FakeChatStore(), dates = FakeDateStore(), changes = FakeChangeStore()
        await changes.setSuggestions(.success([S.theirsTime]))
        let model = await opened(store, dates, changes, RecordingAnalytics())
        let dateReads = await dates.reads
        let threadReads = await store.calls.filter { $0 == "thread" }.count
        await changes.setSuggestions(.success([S.agreedTime]))
        model.agree("t1")
        await settle()
        let agrees = await changes.agrees
        XCTAssertEqual(agrees, ["d1/t1/thread"])
        let datesAfter = await dates.reads
        XCTAssertEqual(datesAfter, dateReads + 1)
        let threadAfter = await store.calls.filter { $0 == "thread" }.count
        XCTAssertEqual(threadAfter, threadReads + 1)
        XCTAssertEqual(model.ui.suggestions.first?.status, ChangeStatus.agreed)
        XCTAssertTrue(model.ui.agreeing.isEmpty)
        XCTAssertTrue(model.ui.agreeFailed.isEmpty)
    }

    func testWhileIAgreeIsOnItsWayBothButtonsAreInertAndASecondTapSendsNothing() async {
        let changes = FakeChangeStore()
        await changes.setSuggestions(.success([S.theirsTime]))
        let model = await opened(FakeChatStore(), FakeDateStore(), changes, RecordingAnalytics())
        await changes.setAgreeDelay(0.2)
        model.agree("t1")
        await settle(0.05)
        XCTAssertEqual(model.ui.agreeing, ["t1"])
        model.agree("t1")
        await settle(0.05)
        let agrees = await changes.agrees
        XCTAssertEqual(agrees.count, 1)
        await settle(0.3)
        XCTAssertTrue(model.ui.agreeing.isEmpty)
    }

    func testAFailureShowsTheLineAndChangesNothingElseAndARetryIsTheSameCall() async {
        let changes = FakeChangeStore()
        await changes.setSuggestions(.success([S.theirsTime]))
        let model = await opened(FakeChatStore(), FakeDateStore(), changes, RecordingAnalytics())
        let before = model.ui
        await changes.setAgree(.failed(.network))
        model.agree("t1")
        await settle()
        XCTAssertEqual(model.ui.agreeFailed, ["t1"])
        XCTAssertEqual(model.ui.suggestions, before.suggestions)
        XCTAssertEqual(model.ui.date, before.date)
        XCTAssertEqual(model.ui.messages, before.messages)
        await changes.setAgree(.done(S.agreedTime))
        await changes.setSuggestions(.success([S.agreedTime]))
        model.agree("t1")
        await settle()
        let agrees = await changes.agrees
        XCTAssertEqual(agrees.count, 2)
        XCTAssertTrue(model.ui.agreeFailed.isEmpty)
        XCTAssertEqual(model.ui.suggestions.first?.status, ChangeStatus.agreed)
    }

    func testA409ReadsAgainShowsNoErrorAndFiresNoEvent() async {
        let changes = FakeChangeStore()
        let analytics = RecordingAnalytics()
        await changes.setSuggestions(.success([S.theirsTime]))
        let model = await opened(FakeChatStore(), FakeDateStore(), changes, analytics)
        let before = analytics.entries.count
        let reads = await changes.suggestionReads
        var expired = S.expired
        expired.id = "t1"
        await changes.setAgree(.stale)
        await changes.setSuggestions(.success([expired]))
        model.agree("t1")
        await settle()
        XCTAssertTrue(model.ui.agreeFailed.isEmpty)
        let after = await changes.suggestionReads
        XCTAssertEqual(after, reads + 1)
        XCTAssertEqual(model.ui.suggestions.first?.status, ChangeStatus.expired)
        XCTAssertEqual(analytics.entries.count, before)
    }

    func testMyOwnCardAndACardThatIsNoLongerPendingCannotBeAgreedOrKept() async {
        let changes = FakeChangeStore()
        await changes.setSuggestions(.success([S.mineTime, S.replaced]))
        let model = await opened(FakeChatStore(), FakeDateStore(), changes, RecordingAnalytics())
        for id in ["m1", "t0", "unknown"] { model.keep(id) }
        model.agree("m1")
        model.agree("t0")
        model.agree("unknown")
        await settle()
        let agrees = await changes.agrees
        let keeps = await changes.keeps
        XCTAssertTrue(agrees.isEmpty && keeps.isEmpty)
    }

    // MARK: Keep the original (SHOWUP-221)

    func testKeepTheOriginalAsksOnceThenReadsAgainWithNoMessageEvent() async {
        let dates = FakeDateStore(), changes = FakeChangeStore()
        let analytics = RecordingAnalytics()
        await changes.setSuggestions(.success([S.theirsTime]))
        let model = await opened(FakeChatStore(), dates, changes, analytics)
        let before = analytics.entries.count
        let reads = await dates.reads
        await changes.setAgreeDelay(0.2)
        model.keep("t1")
        await settle(0.05)
        XCTAssertEqual(model.ui.keeping, ["t1"])
        // Neither answer goes out while one is on its way.
        model.keep("t1")
        model.agree("t1")
        await changes.setSuggestions(.success([S.edited(S.youKept, "t1") { _ in }]))
        await settle(0.4)
        let keeps = await changes.keeps
        let agrees = await changes.agrees
        XCTAssertEqual(keeps, ["d1/t1"])
        XCTAssertTrue(agrees.isEmpty)
        let after = await dates.reads
        XCTAssertEqual(after, reads + 1)
        XCTAssertEqual(model.ui.suggestions.first?.status, ChangeStatus.kept)
        XCTAssertTrue(model.ui.keeping.isEmpty)
        XCTAssertEqual(analytics.entries.count, before, "change_kept is the server's")
    }

    func testAFailedKeepShowsItsOwnLineAndTheOtherAnswerClearsIt() async {
        let changes = FakeChangeStore()
        await changes.setSuggestions(.success([S.theirsTime]))
        let model = await opened(FakeChatStore(), FakeDateStore(), changes, RecordingAnalytics())
        await changes.setKeep(.failed(.network))
        model.keep("t1")
        await settle()
        XCTAssertEqual(model.ui.keepFailed, ["t1"])
        XCTAssertTrue(model.ui.agreeFailed.isEmpty)
        await changes.setAgree(.failed(.network))
        model.agree("t1")
        await settle()
        XCTAssertTrue(model.ui.keepFailed.isEmpty, "one line at a time")
        XCTAssertEqual(model.ui.agreeFailed, ["t1"])
    }

    func testAKeepThatLostTheRaceShowsTheRealStateWithNoErrorAndNoEvent() async {
        let changes = FakeChangeStore()
        let analytics = RecordingAnalytics()
        await changes.setSuggestions(.success([S.theirsTime]))
        let model = await opened(FakeChatStore(), FakeDateStore(), changes, analytics)
        let before = analytics.entries.count
        await changes.setKeep(.stale)
        await changes.setSuggestions(.success([S.edited(S.expired, "t1") { _ in }]))
        model.keep("t1")
        await settle()
        XCTAssertEqual(model.ui.suggestions.first?.status, ChangeStatus.expired)
        XCTAssertTrue(model.ui.keepFailed.isEmpty)
        XCTAssertEqual(analytics.entries.count, before)
    }

    // MARK: a chip that disappears while it is selected (SHOWUP-220)

    private func openedJustBeforeTheMeetTime(_ store: FakeChatStore = FakeChatStore()) async -> ChatModel {
        clock.now = meet.addingTimeInterval(-5)
        return await opened(store, FakeDateStore(), FakeChangeStore(), RecordingAnalytics(), pollEvery: 0.05)
    }

    func testICantMakeItTodayGoesAtTheMeetTimeWhileSelectedAndTheFieldOpens() async {
        let model = await openedJustBeforeTheMeetTime()
        model.pick(.cantMakeIt, surface: .dock)
        XCTAssertEqual(model.ui.guide, .locked)
        model.onScreen(true)
        clock.now = meet
        await settle(0.3)
        XCTAssertNil(model.ui.selected)
        XCTAssertEqual(model.ui.guide, .none)
        XCTAssertFalse(model.ui.locked)
    }

    func testWhatWasTypedAfterGotItStaysInTheFieldWhenTheChipGoes() async {
        let model = await openedJustBeforeTheMeetTime()
        model.pick(.cantMakeIt, surface: .dock)
        model.ackGuide()
        model.edit("so sorry")
        var held = date
        held.imHere = hereAt(meet, you: true)
        model.hold(held)
        XCTAssertNil(model.ui.selected)
        XCTAssertEqual(model.ui.draft, "so sorry")
        XCTAssertTrue(model.ui.sendEnabled)
    }

    func testCantMakeItSentInTheSecondItsChipClosesGoesAsAnOrdinaryMessage() async {
        let store = FakeChatStore()
        let model = await openedJustBeforeTheMeetTime(store)
        model.onScreen(false)
        model.pick(.cantMakeIt, surface: .dock)
        model.ackGuide()
        model.edit("so sorry")
        clock.now = meet
        model.send()
        await settle()
        let sent = await store.sent
        XCTAssertEqual(sent, ["none:so sorry"])
        XCTAssertEqual(model.ui.draft, "")
    }

    func testCantMakeItResentAfterTheMeetTimeGoesWithNoReasonSoTheRedLinkStays() async {
        let store = FakeChatStore()
        let model = await openedJustBeforeTheMeetTime(store)
        await store.setSendFails(.network)
        model.pick(.cantMakeIt, surface: .dock)
        model.ackGuide()
        model.edit("so sorry")
        model.send()
        await settle()
        await store.setSendFails(nil)
        clock.now = meet.addingTimeInterval(60)
        let ids = await store.clientIds
        model.resend(ids.first ?? "")
        await settle()
        let sent = await store.sent
        XCTAssertEqual(sent, ["none:so sorry"])
    }

    func testMessageSentReportsTheReasonTheServerStoredNotTheOneThisPhoneSent() async {
        let store = FakeChatStore()
        await store.setStoresNoReason(true)
        let analytics = RecordingAnalytics()
        clock.now = meet.addingTimeInterval(-60)
        let model = await opened(store, FakeDateStore(), FakeChangeStore(), analytics)
        model.pick(.cantMakeIt, surface: .dock)
        model.ackGuide()
        model.edit("so sorry")
        model.send()
        await settle()
        let event = analytics.entries.first { $0.event == "message_sent" }
        XCTAssertNotNil(event)
        XCTAssertNil(event?.properties["reason"] as? String)
    }

    func testAnotherSelectedChipStaysWhenTheClockPasses() async {
        let model = await openedJustBeforeTheMeetTime()
        model.pick(.runningLate, surface: .dock)
        model.onScreen(true)
        clock.now = meet
        await settle(0.3)
        XCTAssertEqual(model.ui.selected, .runningLate)
    }

    func testAnImHereHeldForAnotherDateChangesNothing() async {
        let model = await openedJustBeforeTheMeetTime()
        var other = date
        other.id = "other"
        model.hold(other)
        XCTAssertEqual(model.ui.date?.id, "d1")
    }
}
