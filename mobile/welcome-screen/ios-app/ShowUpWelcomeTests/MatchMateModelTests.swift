// MatchMateModelTests.swift
// ShowUp · the per-date ice-breaker model: load, Next card, the kept deck and its one event (SHOWUP-201).
// Android's `MatchMateViewModelTest.kt`, case for case. Waits poll for the state an assertion needs (`eventually`),
// and a negative ("nothing happened") lets cancelled and runnable work unwind first.

import XCTest
@testable import ShowUpWelcome

actor FakeIceBreakerStore: IceBreakerStoring {
    private var result: Result<[IceBreaker], CallFailure>
    private(set) var calls = 0

    init(_ result: Result<[IceBreaker], CallFailure>) { self.result = result }

    func set(_ result: Result<[IceBreaker], CallFailure>) { self.result = result }

    func list() async -> Result<[IceBreaker], CallFailure> {
        calls += 1
        return result
    }
}

@MainActor
final class MatchMateModelTests: XCTestCase {
    private var now = Date(timeIntervalSince1970: 1_795_251_600)
    private let analytics = RecordingAnalytics()
    private let ledger = InMemoryDeckLedger()
    private let list = Array(MatchMateSamples.all.prefix(3))
    private lazy var store = FakeIceBreakerStore(.success(list))

    private func advance(_ ms: Int) { now = now.addingTimeInterval(Double(ms) / 1000) }

    private func model(seed: Int = 1, ledger led: (any DeckLedger)? = nil) -> MatchMateModel {
        MatchMateModel(store: store, ledger: led ?? ledger, analytics: analytics,
                       clock: ShownClock { [unowned self] in self.now }, random: seeded(seed))
    }

    private func loaded(_ m: MatchMateModel, _ id: String = "d1") async {
        m.load(dateId: id)
        await eventually("a question shows") { m.question != nil }
    }

    private func id(of text: String?) -> String? { list.first { $0.text == text }?.id }

    func testAFailingStoreGivesNoCardAndNoRetryUntilTheNextLoad() async {
        await store.set(.failure(.network))
        let m = model()
        m.load(dateId: "d1")
        await eventually("asked once") { await store.calls == 1 }
        await letCancelledWorkUnwind()
        XCTAssertNil(m.question)
        await letCancelledWorkUnwind()
        let calls = await store.calls
        XCTAssertEqual(calls, 1, "no retry on its own")
        await store.set(.success(list))
        m.load(dateId: "d1")
        await eventually("a question shows") { m.question != nil }
        let again = await store.calls
        XCTAssertEqual(again, 2)
    }

    func testAnEmptyListGivesNoCard() async {
        await store.set(.success([]))
        let m = model()
        m.load(dateId: "d1")
        await eventually("asked") { await store.calls == 1 }
        await letCancelledWorkUnwind()
        XCTAssertNil(m.question)
    }

    func testQsQuestionIsReadFromTheSameCachedListNoneWithNoListOrAnUnknownId() async {
        // Date 03's Q (SHOWUP-211): the viewer's ice-breaker id resolved in the one cached list.
        let m = model()
        XCTAssertNil(m.iceBreakerText(list[1].id), "no list yet")
        await loaded(m)
        XCTAssertEqual(m.iceBreakerText(list[1].id), list[1].text)
        XCTAssertNil(m.iceBreakerText("ib_999"))
        XCTAssertNil(m.iceBreakerText(nil))
        m.dateGone()
        XCTAssertNil(m.iceBreakerText(list[1].id), "the list goes with the date")
    }

    func testTheQuestionIsShownExactlyAsStored() async {
        let m = model()
        await loaded(m)
        XCTAssertTrue(list.map(\.text).contains(m.question ?? ""))
    }

    func testASecondLoadForADateThatAlreadyShowsAQuestionDoesNotAskAgain() async {
        let m = model()
        await loaded(m)
        let q = m.question
        m.load(dateId: "d1")
        await letCancelledWorkUnwind()
        let calls = await store.calls
        XCTAssertEqual(calls, 1)
        XCTAssertEqual(m.question, q)
    }

    func testANewLoadWhileTheFirstIsInFlightDoesNotAskTwice() async {
        let m = model()
        m.load(dateId: "d1")
        m.load(dateId: "d1")
        await eventually("a question shows") { m.question != nil }
        let calls = await store.calls
        XCTAssertEqual(calls, 1)
    }

    func testNextReportsOneEventPerTapWithTheIdThatWasOnScreenAndTheForegroundSeconds() async throws {
        let m = model()
        await loaded(m)
        let onScreen = try XCTUnwrap(id(of: m.question))
        advance(5_000)
        m.onForeground(false); advance(60_000)
        m.onForeground(true); advance(3_000)
        m.next()
        XCTAssertEqual(analytics.entries.map(\.event), ["ice_breaker_next_tapped"])
        let p = try XCTUnwrap(analytics.entries.first?.properties)
        XCTAssertEqual(p["date_id"] as? String, "d1")
        XCTAssertEqual(p["ice_breaker_id"] as? String, onScreen)
        XCTAssertEqual(p["seconds_shown"] as? Int, 8)
        // The privacy line: the payload never carries the question or the match.
        let text = try XCTUnwrap(list.first { $0.id == onScreen }?.text)
        XCTAssertFalse(p.values.contains { ($0 as? String) == text })
        XCTAssertFalse(p.keys.contains { $0.contains("match") || $0.contains("text") || $0.contains("question") })
    }

    func testTheClockRestartsAtEachCardAndTheReshufflingTapReportsToo() async throws {
        let m = model()
        await loaded(m)
        var seen = [try XCTUnwrap(id(of: m.question))]
        advance(2_000); m.next()
        seen.append(try XCTUnwrap(id(of: m.question)))
        advance(7_000); m.next()
        seen.append(try XCTUnwrap(id(of: m.question)))
        advance(1_000); m.next() // past the last of three: reshuffled
        let events = analytics.entries
        XCTAssertEqual(events.count, 3)
        XCTAssertEqual(events.map { $0.properties["ice_breaker_id"] as? String }, seen)
        XCTAssertEqual(events.map { $0.properties["seconds_shown"] as? Int }, [2, 7, 1])
        XCTAssertTrue(list.map(\.text).contains(m.question ?? ""))
        XCTAssertNotEqual(id(of: m.question), seen.last, "never the one just left")
    }

    func testNextKeepsTheNewPositionInTheLedger() async {
        let m = model()
        await loaded(m)
        XCTAssertEqual(ledger.load()?.pos, 0)
        m.next()
        XCTAssertEqual(ledger.load()?.pos, 1)
        XCTAssertEqual(ledger.load()?.dateId, "d1")
    }

    func testANewModelOnTheSameLedgerAndDateShowsTheSameQuestion() async {
        let first = model(seed: 1)
        await loaded(first)
        first.next()
        let again = model(seed: 99)
        await loaded(again)
        XCTAssertEqual(first.question, again.question)
    }

    func testAStoredDeckOfAnotherDateIsSweptOnLoadEvenWhenTheListFails() async {
        ledger.save(Deck(dateId: "old", order: ["a"], pos: 0))
        await store.set(.failure(.server))
        // Held, not a temporary: `load` runs its fetch in a `[weak self]` Task, so a model nobody keeps is gone
        // before the store is asked (CI, 29 Nov: "timed out waiting for: asked").
        let m = model()
        m.load(dateId: "d2")
        await eventually("asked") { await store.calls == 1 }
        await letCancelledWorkUnwind()
        XCTAssertNil(ledger.load())
        XCTAssertNil(m.question)
    }

    func testDateGoneClearsTheLedgerAndTheCard() async {
        let m = model()
        await loaded(m)
        XCTAssertNotNil(ledger.load())
        m.dateGone()
        XCTAssertNil(ledger.load())
        XCTAssertNil(m.question)
    }

    func testItNeverReportsScreenViewedMatchMateTabOpenedOrMatchMateItemUsed() async {
        let m = model()
        await loaded(m)
        m.next(); m.onForeground(false); m.onForeground(true); m.dateGone()
        XCTAssertEqual(analytics.entries.map(\.event), ["ice_breaker_next_tapped"])
    }

    func testAnEndedDateIsNotLoadedAgainTheModelWritesNothingAndShowsNothing() async {
        let m = model()
        await loaded(m)
        m.dateGone()
        XCTAssertNil(ledger.load())
        let before = await store.calls
        m.load(dateId: "d1")
        await letCancelledWorkUnwind()
        XCTAssertNil(m.question)
        XCTAssertNil(ledger.load())
        let after = await store.calls
        XCTAssertEqual(before, after)
    }

    func testAListThatLandsAfterDateGoneIsDropped() async {
        let m = model()
        m.load(dateId: "d1")
        m.dateGone() // before the list lands
        await eventually("asked") { await store.calls == 1 }
        await letCancelledWorkUnwind()
        XCTAssertNil(m.question)
        XCTAssertNil(ledger.load(), "a list that lands for a gone date makes no deck")
    }

    func testAnotherDateStillLoadsAfterDateGone() async {
        let m = model()
        await loaded(m)
        m.dateGone()
        await loaded(m, "d2")
        XCTAssertNotNil(m.question)
        XCTAssertEqual(ledger.load()?.dateId, "d2")
    }

    func testAnOldModelToldDateGoneAfterTheNextDateSavedItsDeckLeavesThatDeckAlone() async {
        let old = model()
        await loaded(old)
        let fresh = model(seed: 2)
        await loaded(fresh, "d2")
        old.dateGone()
        XCTAssertEqual(ledger.load()?.dateId, "d2")
        XCTAssertNotNil(fresh.question)
    }

    func testNextWithNoCardDoesNothing() async {
        await store.set(.failure(.network))
        let m = model()
        m.load(dateId: "d1")
        await eventually("asked") { await store.calls == 1 }
        await letCancelledWorkUnwind()
        m.next()
        XCTAssertTrue(analytics.entries.isEmpty)
    }

    func testAModelLoadedWhileInTheBackgroundStartsItsClockPaused() async {
        let m = model()
        m.onForeground(false)
        await loaded(m)
        advance(30_000)
        m.onForeground(true); advance(2_000)
        m.next()
        XCTAssertEqual(analytics.entries.first?.properties["seconds_shown"] as? Int, 2)
    }
}
