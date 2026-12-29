// ChangePickerModelTests.swift
// ShowUp · the picker's selection and sending (SHOWUP-196, 221, Date 05 A and K)
// Android's `ChangePickerViewModelTest.kt`, case for case. The clock, the id source and the store are injected.

import XCTest
@testable import ShowUpWelcome

func sampleSuggestion() -> ChangeSuggestion {
    ChangeSuggestion(id: "s1", kind: .time, byYou: true, time: Date(timeIntervalSince1970: 1_794_940_200), place: nil,
                     wasTime: Date(timeIntervalSince1970: 1_794_938_400), wasPlaceName: nil,
                     deadline: Date(timeIntervalSince1970: 1_794_936_600), createdAt: Date(timeIntervalSince1970: 1_794_927_600))
}

/// Answers from values the test sets; records every call.
actor FakeChangeStore: ChangeStoring {
    private(set) var suggests: [SuggestRequest] = []
    private(set) var agrees: [String] = []
    private(set) var keeps: [String] = []
    private var suggestAnswer: SuggestResult = .sent(sampleSuggestion())
    private var agreeAnswer: AnswerResult = .done(sampleSuggestion())
    private var keepAnswer: AnswerResult = .done(sampleSuggestion())
    private var suggestionsAnswer: Result<[ChangeSuggestion], CallFailure> = .success([])
    /// How long an agree or a keep takes to answer: the request on its way.
    private var agreeDelay: Double = 0
    private(set) var suggestionReads = 0

    func setSuggest(_ answer: SuggestResult) { suggestAnswer = answer }
    func setAgree(_ answer: AnswerResult) { agreeAnswer = answer }
    func setKeep(_ answer: AnswerResult) { keepAnswer = answer }
    func setSuggestions(_ answer: Result<[ChangeSuggestion], CallFailure>) { suggestionsAnswer = answer }
    func setAgreeDelay(_ seconds: Double) { agreeDelay = seconds }

    func suggest(dateId: String, request: SuggestRequest) async -> SuggestResult {
        suggests.append(request)
        return suggestAnswer
    }
    func agree(dateId: String, suggestionId: String, surface: AgreeSurface) async -> AnswerResult {
        agrees.append("\(dateId)/\(suggestionId)/\(surface.rawValue)")
        if agreeDelay > 0 { try? await Task.sleep(nanoseconds: UInt64(agreeDelay * 1_000_000_000)) }
        return agreeAnswer
    }
    func keep(dateId: String, suggestionId: String) async -> AnswerResult {
        keeps.append("\(dateId)/\(suggestionId)")
        if agreeDelay > 0 { try? await Task.sleep(nanoseconds: UInt64(agreeDelay * 1_000_000_000)) }
        return keepAnswer
    }
    func suggestions(dateId: String) async -> Result<[ChangeSuggestion], CallFailure> {
        suggestionReads += 1
        return suggestionsAnswer
    }
}

@MainActor
final class ChangePickerModelTests: XCTestCase {
    private let meet = Date(timeIntervalSince1970: 1_794_938_400) // 2026-11-17T18:00:00Z
    private var now: Date { meet.addingTimeInterval(-3 * 3600) }
    private var slot: Date { meet.addingTimeInterval(1800) }

    private func date() -> ActiveDate {
        ActiveDate(id: "d1", meetAt: meet, meetDay: "today", unlockAt: meet.addingTimeInterval(-5400), coordinateOpen: false,
                   place: DatePlace(name: "Cafe Krone", address: "Oranienstrasse 42, Kreuzberg"),
                   match: DateMatch(userId: "u2", name: "Leonie", age: 28, district: "Neukölln", distanceKm: 1,
                                    photoUrl: nil, showUp: ShowUpRecord(confirmed: 4, counted: 5)),
                   motivationYou: "long_term", motivationThem: "long_term",
                   sharedVibes: [], sharedInterests: [], unread: nil, chatTutorialSeen: false,
                   change: DateChange(slots: [slot, slot.addingTimeInterval(900)], timeWas: nil, pending: []),
                   changeAllowed: true)
    }

    private func model(_ store: FakeChangeStore, _ analytics: RecordingAnalytics,
                       entry: ChangeEntry = .coordinateTile, answers: String? = nil, saved: ChangePickerDraft? = nil,
                       persist: @escaping (String) -> Void = { _ in }) -> ChangePickerModel {
        let counter = IdCounter()
        return ChangePickerModel(entry: entry, store: store, analytics: analytics, clock: { self.now },
                                 newId: { counter.next() },
                                 zone: { TimeZone(identifier: "Europe/Berlin")! }, answersId: answers,
                                 restoring: saved, persist: persist)
    }

    private final class DraftBox {
        var value = ""
    }

    private final class IdCounter {
        private var n = 0
        func next() -> String {
            n += 1
            return "id-\(n)"
        }
    }

    private func settle(_ seconds: Double = 0.12) async {
        try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
    }

    private func names(_ analytics: RecordingAnalytics) -> [String] { analytics.entries.map(\.event) }

    func testOpeningReportsChangePickerOpenedOnceWithTheEntryAndTheMinutesToTheStart() async {
        let analytics = RecordingAnalytics()
        let m = model(FakeChangeStore(), analytics, entry: .counterCard)
        m.open(date())
        m.open(date())
        await settle()
        XCTAssertEqual(names(analytics), ["change_picker_opened"])
        let p = analytics.entries[0].properties
        XCTAssertEqual(p["date_id"] as? String, "d1")
        XCTAssertEqual(p["kind"] as? String, "time")
        XCTAssertEqual(p["entry"] as? String, "counter_card")
        XCTAssertEqual(p["minutes_before_start"] as? Int, 180)
    }

    func testASlotIsSelectedAndAnotherReplacesIt() async {
        let t = model(FakeChangeStore(), RecordingAnalytics())
        t.open(date())
        t.selectSlot(slot)
        XCTAssertEqual(t.ui.slot, slot)
        t.selectSlot(slot.addingTimeInterval(900))
        XCTAssertEqual(t.ui.slot, slot.addingTimeInterval(900))
    }

    func testSuggestWithNothingSelectedSendsNothing() async {
        let store = FakeChangeStore()
        let m = model(store, RecordingAnalytics())
        m.open(date())
        m.suggest()
        await settle()
        let sent = await store.suggests
        XCTAssertTrue(sent.isEmpty)
    }

    func testASuggestedTimeGoesWithTheEntryAFreshIdAndTheZoneAndOnSuccessThePickerIsDone() async {
        let store = FakeChangeStore()
        let analytics = RecordingAnalytics()
        let m = model(store, analytics, entry: .chatChip)
        m.open(date())
        m.selectSlot(slot)
        m.suggest()
        XCTAssertTrue(m.ui.sending, "both buttons are inert while it is in flight")
        await settle()
        let sent = await store.suggests
        XCTAssertEqual(sent, [SuggestRequest(time: slot, entry: .chatChip, clientId: "id-1", tz: "Europe/Berlin")])
        XCTAssertTrue(m.ui.done)
        XCTAssertFalse(m.ui.sending)
        XCTAssertEqual(names(analytics), ["change_picker_opened"], "a successful send fires nothing client-side")
    }

    func testAFailedSendIsKThePickerStaysOpenWithTheSelectionAndNothingIsDone() async {
        let store = FakeChangeStore()
        await store.setSuggest(.failed(.network))
        let m = model(store, RecordingAnalytics())
        m.open(date())
        m.selectSlot(slot)
        m.suggest()
        await settle()
        XCTAssertTrue(m.ui.sendFailed)
        XCTAssertFalse(m.ui.sending)
        XCTAssertFalse(m.ui.done)
        XCTAssertEqual(m.ui.slot, slot)
    }

    func testTheRetryReusesTheSameClientIdAndADifferentValueGetsANewOne() async {
        let store = FakeChangeStore()
        await store.setSuggest(.failed(.network))
        let m = model(store, RecordingAnalytics())
        m.open(date())
        m.selectSlot(slot)
        m.suggest()
        await settle()
        m.suggest()
        await settle()
        var sent = await store.suggests
        XCTAssertEqual(sent.map(\.clientId), ["id-1", "id-1"])

        m.selectSlot(slot.addingTimeInterval(900))
        m.suggest()
        await settle()
        sent = await store.suggests
        XCTAssertEqual(sent.last?.clientId, "id-2")

        await store.setSuggest(.sent(sampleSuggestion()))
        m.suggest()
        await settle()
        sent = await store.suggests
        XCTAssertEqual(sent.last?.clientId, "id-2")
        XCTAssertTrue(m.ui.done)
    }

    func testASecondTapWhileItIsInFlightSendsNothingMore() async {
        let store = FakeChangeStore()
        let m = model(store, RecordingAnalytics())
        m.open(date())
        m.selectSlot(slot)
        m.suggest()
        m.suggest()
        await settle()
        let sent = await store.suggests
        XCTAssertEqual(sent.count, 1)
    }

    // MARK: 409, 503

    func testA409IsNotKThePickerIsStaleNothingIsShownAsFailedAndNoEventFires() async {
        let store = FakeChangeStore()
        await store.setSuggest(.stale)
        let analytics = RecordingAnalytics()
        let m = model(store, analytics)
        m.open(date())
        m.selectSlot(slot)
        m.suggest()
        await settle()
        XCTAssertTrue(m.ui.stale, "the host closes the picker and reads the date again")
        XCTAssertFalse(m.ui.sendFailed, "no K")
        XCTAssertFalse(m.ui.sending)
        XCTAssertFalse(m.ui.done)
        XCTAssertEqual(names(analytics), ["change_picker_opened"])
        m.cancel()
        XCTAssertTrue(analytics.entries.filter { $0.event == "change_picker_dismissed" }.isEmpty,
                      "a stale picker is not dismissed")
    }

    func testA503StaysKWithTheSelectionKeptAndTheSameClientIdOnTheRetry() async {
        let store = FakeChangeStore()
        await store.setSuggest(.failed(.server))
        let m = model(store, RecordingAnalytics())
        m.open(date())
        m.selectSlot(slot)
        m.suggest()
        await settle()
        XCTAssertTrue(m.ui.sendFailed)
        XCTAssertFalse(m.ui.stale)
        XCTAssertEqual(m.ui.slot, slot)
        m.suggest()
        await settle()
        let sent = await store.suggests
        XCTAssertEqual(sent.map(\.clientId), ["id-1", "id-1"])
    }

    // MARK: process death

    func testTheSelectionAndTheRetrysIdComeBackFromTheStoredDraft() async {
        let store = FakeChangeStore()
        await store.setSuggest(.failed(.network))
        let box = DraftBox()
        let first = model(store, RecordingAnalytics(), persist: { box.value = $0 })
        first.open(date())
        first.selectSlot(slot)
        first.suggest()
        await settle()
        XCTAssertFalse(box.value.isEmpty)

        // The process dies: a new model, from what the host kept.
        let restored = model(store, RecordingAnalytics(), saved: ChangePickerDraft.decode(box.value))
        XCTAssertEqual(restored.ui.slot, slot)
        restored.open(date())
        restored.suggest()
        await settle()
        let sent = await store.suggests
        XCTAssertEqual(sent.map(\.clientId), ["id-1", "id-1"], "the retry is the same send")
    }

    func testTheDraftIsClearedWhenThePickerEndsAndACountersDraftIsOnlyForTheSuggestionItAnswers() async {
        let box = DraftBox()
        let m = model(FakeChangeStore(), RecordingAnalytics(), answers: "s1", persist: { box.value = $0 })
        m.open(date())
        m.selectSlot(slot)
        let draft = ChangePickerDraft.decode(box.value)
        XCTAssertNotNil(draft)
        m.cancel()
        XCTAssertEqual(box.value, "")

        XCTAssertEqual(model(FakeChangeStore(), RecordingAnalytics(), answers: "s1", saved: draft).ui.slot, slot)
        XCTAssertNil(model(FakeChangeStore(), RecordingAnalytics(), answers: "s2", saved: draft).ui.slot)
        XCTAssertNil(model(FakeChangeStore(), RecordingAnalytics(), saved: draft).ui.slot)
        XCTAssertNil(ChangePickerDraft.decode("not json"))
    }

    func testACounterNamesTheSuggestionItAnswers() async {
        let store = FakeChangeStore()
        let m = model(store, RecordingAnalytics(), entry: .counterThread, answers: "s1")
        m.open(date())
        m.selectSlot(slot)
        m.suggest()
        await settle()
        let sent = await store.suggests
        XCTAssertEqual(sent.map(\.answersId), ["s1"])
    }

    func testARestoredSlotTheServerNoLongerOffersIsDroppedOneStillOfferedIsKept() async {
        let box = DraftBox()
        let first = model(FakeChangeStore(), RecordingAnalytics(), persist: { box.value = $0 })
        first.open(date())
        first.selectSlot(slot.addingTimeInterval(900))

        let kept = model(FakeChangeStore(), RecordingAnalytics(), saved: ChangePickerDraft.decode(box.value))
        XCTAssertEqual(kept.ui.slot, slot.addingTimeInterval(900))
        kept.open(date())
        XCTAssertEqual(kept.ui.slot, slot.addingTimeInterval(900), "still offered: kept")

        // The slot list moved on while the process was gone.
        var moved = date()
        moved.change = DateChange(slots: [slot], timeWas: nil, pending: [])
        let dropped = model(FakeChangeStore(), RecordingAnalytics(), saved: ChangePickerDraft.decode(box.value))
        dropped.open(moved)
        XCTAssertNil(dropped.ui.slot, "not offered: dropped, the primary reads Pick a time")
        XCTAssertFalse(dropped.ui.hasSelection)
    }

    func testCancelOrBackReportsChangePickerDismissedWithWhetherAnythingWasSelectedAndSendsNothing() async {
        let store = FakeChangeStore()
        let analytics = RecordingAnalytics()
        let empty = model(store, analytics, entry: .chatChip)
        empty.open(date())
        empty.cancel()
        let p = analytics.entries.first { $0.event == "change_picker_dismissed" }?.properties ?? [:]
        XCTAssertEqual(p["date_id"] as? String, "d1")
        XCTAssertEqual(p["kind"] as? String, "time")
        XCTAssertEqual(p["entry"] as? String, "chat_chip")
        XCTAssertEqual(p["had_selection"] as? Bool, false)
        XCTAssertTrue(empty.ui.closed)

        let chosen = model(store, analytics)
        chosen.open(date())
        chosen.selectSlot(slot)
        chosen.cancel()
        let last = analytics.entries.last { $0.event == "change_picker_dismissed" }?.properties ?? [:]
        XCTAssertEqual(last["had_selection"] as? Bool, true)
        let sent = await store.suggests
        XCTAssertTrue(sent.isEmpty)
    }

    func testCancelWhileASendIsInFlightIsIgnored() async {
        let analytics = RecordingAnalytics()
        let m = model(FakeChangeStore(), analytics)
        m.open(date())
        m.selectSlot(slot)
        m.suggest()
        m.cancel()
        XCTAssertFalse(m.ui.closed)
        XCTAssertTrue(analytics.entries.filter { $0.event == "change_picker_dismissed" }.isEmpty)
    }

    /// One draft must encode to one string however many times it is encoded.
    func testADraftEncodesToOneStringEveryTime() {
        let draft = ChangePickerDraft(dateId: "d1", answersId: "s1", slot: 1_800_000_000, attemptValue: "v", attemptId: "a1")
        XCTAssertEqual(Set((0..<50).map { _ in draft.encoded }).count, 1)
    }
}
