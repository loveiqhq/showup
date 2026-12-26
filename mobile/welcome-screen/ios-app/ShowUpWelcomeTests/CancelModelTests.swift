// CancelModelTests.swift
// ShowUp · Date 07's model: the sheet's open and its exits, the message, the picker over it, the cancel in flight, E and
// its retry, the 409s, the landing and process death (SHOWUP-214). Android's `CancelViewModelTest.kt`, case for case.
//
// The store is a fake the test steers; the clock is passed to `bind`, as the host's 1 s tick does. Process death is a
// second model attached to the string the first one wrote.

import XCTest
@testable import ShowUpWelcome

/// Answers from values the test sets; records every call with the message it was sent.
actor FakeCancelStore: CancelStoring {
    private(set) var calls: [String] = []
    private(set) var messages: [String] = []
    private var answers: [CancelResult] = []
    private var holdSeconds: Double = 0

    func queue(_ answer: CancelResult) { answers.append(answer) }
    func hold(_ seconds: Double) { holdSeconds = seconds }

    func cancel(dateId: String, message: String) async -> CancelResult {
        calls.append(dateId)
        messages.append(message)
        if holdSeconds > 0 { try? await Task.sleep(nanoseconds: UInt64(holdSeconds * 1_000_000_000)) }
        return answers.isEmpty ? .cancelled(Self.outcome()) : answers.removeFirst()
    }

    static func outcome() -> EndedOutcome {
        EndedOutcome(dateId: "d1", name: "Leonie", endedByYou: true, reason: .cancelled)
    }
}

@MainActor
final class CancelModelTests: XCTestCase {
    private let meet = Date(timeIntervalSince1970: 1_795_024_800)
    private var early: Date { meet.addingTimeInterval(-3 * 3600) }
    private var chatNow: Date { meet.addingTimeInterval(-80 * 60) }
    private let analytics = RecordingAnalytics()
    private let store = FakeCancelStore()
    private var rereads = 0
    private let note = "I'm so sorry, something came up and I cannot make it tonight."

    private final class Draft {
        var value = ""
    }

    private func date(id: String = "d1", checkedIn: Bool = false, endsEnabled: Bool = true, chatOpen: Bool = false,
                      timeChange: Bool = true, gone: CancelLinkGone? = nil) -> ActiveDate {
        var d = DateSamples.date
        d.id = id
        d.meetAt = meet
        d.unlockAt = meet.addingTimeInterval(-90 * 60)
        d.coordinateOpen = chatOpen
        d = ImHereSamples.here(d, checkedIn ? .you : ImHereState.none)
        d.endsEnabled = endsEnabled
        d.changeAllowed = timeChange
        d.cancelLinkGone = gone
        return d
    }

    private func fresh(_ draft: Draft = Draft()) -> CancelModel {
        let m = CancelModel(store: store, analytics: analytics)
        m.reread = { self.rereads += 1 }
        m.attach(stored: draft.value) { draft.value = $0 }
        return m
    }

    private func model(_ d: ActiveDate? = nil, now: Date? = nil, draft: Draft = Draft()) -> CancelModel {
        let m = fresh(draft)
        m.bind(d ?? date(), now: now ?? early)
        return m
    }

    private func settle(_ seconds: Double = 0.12) async {
        try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
    }

    private func names() -> [String] { analytics.names() }

    // MARK: the sheet opens

    func testOpenShowsTheSheetAndFiresGuardShownWithoutAPenalty() {
        let m = model(date(chatOpen: true), now: chatNow)
        m.open()
        XCTAssertTrue(m.ui.open)
        let p = analytics.of("cancel_guard_shown").first?.properties ?? [:]
        XCTAssertEqual(p["date_id"] as? String, "d1")
        XCTAssertEqual(p["chat_open"] as? Bool, true)
        XCTAssertEqual(p["change_allowed"] as? Bool, true)
        XCTAssertEqual(p["minutes_before_start"] as? Int, 80)
        XCTAssertNil(p["penalty_points"])
    }

    func testItFiresOnEveryOpenAndASecondOpenWhileUpFiresNothing() {
        let m = model()
        m.open()
        m.open()
        m.keep()
        m.open()
        XCTAssertEqual(analytics.of("cancel_guard_shown").count, 2)
    }

    func testNothingOpensWithTheEndsOffAfterYourImHereOnceTheLinkIsGoneOrWithNoDate() {
        let off = model(date(endsEnabled: false))
        let checked = model(date(checkedIn: true))
        let gone = model(date(gone: .cantMakeIt))
        let unbound = fresh()
        for m in [off, checked, gone, unbound] { m.open() }
        XCTAssertFalse(off.ui.open || checked.ui.open || gone.ui.open || unbound.ui.open)
        XCTAssertEqual(names(), [])
    }

    // MARK: the exits store nothing

    func testKeepTheScrimAndASwipeCloseDiscardTheMessageAndSendNothing() async {
        for how in 0..<2 {
            let m = model()
            m.open()
            m.setNote(note)
            if how == 0 { m.keep() } else { m.dismiss() }
            XCTAssertFalse(m.ui.open)
            XCTAssertEqual(m.ui.note, "")
            m.open()
            XCTAssertEqual(m.ui.note, "")
        }
        let calls = await store.calls
        XCTAssertEqual(calls, [])
        XCTAssertEqual(analytics.of("cancel_abandoned_at_guard").compactMap { $0.properties["exit"] as? String },
                       ["keep", "dismissed"])
        XCTAssertNil(analytics.of("cancel_abandoned_at_guard").first?.properties["change_requested"])
    }

    func testMessageClosesTheSheetAsksForTheChatAndFiresExitMessageOnlyWhileTheChatIsOpen() async {
        let locked = model(date(chatOpen: false))
        locked.open()
        locked.messageName()
        XCTAssertTrue(locked.ui.open)
        XCTAssertFalse(locked.ui.openChat)

        let m = model(date(chatOpen: true), now: chatNow)
        m.open()
        m.messageName()
        XCTAssertFalse(m.ui.open)
        XCTAssertTrue(m.ui.openChat)
        XCTAssertEqual(analytics.of("cancel_abandoned_at_guard").first?.properties["exit"] as? String, "message")
        let calls = await store.calls
        XCTAssertEqual(calls, [])
        m.consumeOpenChat()
        XCTAssertFalse(m.ui.openChat)
    }

    func testMessageFollowsTheClockNotOnlyTheServersFlag() {
        // coordinateOpen is false (the last read was before the chat opened), but the device clock is past unlockAt.
        let m = model(date(chatOpen: false), now: meet.addingTimeInterval(-80 * 60))
        XCTAssertTrue(m.ui.showMessage)
        m.open()
        XCTAssertEqual(analytics.of("cancel_guard_shown").first?.properties["chat_open"] as? Bool, true)
        m.messageName()
        XCTAssertTrue(m.ui.openChat)
        XCTAssertFalse(model(date(chatOpen: false), now: early).ui.showMessage)
    }

    // MARK: the tile

    func testTheTileMatrixFollowsTheDateScreensPill() {
        let before = meet.addingTimeInterval(-46 * 60)
        let atCutoff = meet.addingTimeInterval(-45 * 60)
        XCTAssertTrue(model(date(), now: before).ui.timeTile)
        XCTAssertFalse(model(date(), now: atCutoff).ui.timeTile)
        // Either person's I'm here, or no later slot, makes the server send changeAllowed false.
        XCTAssertFalse(model(date(timeChange: false), now: before).ui.timeTile)
    }

    func testTheTileDisappearsInPlaceWhenTheClockPassesTheCutoff() {
        let m = model(date(), now: meet.addingTimeInterval(-46 * 60))
        m.open()
        XCTAssertTrue(m.ui.timeTile)
        m.bind(date(), now: meet.addingTimeInterval(-44 * 60))
        XCTAssertTrue(m.ui.open)
        XCTAssertFalse(m.ui.timeTile)
        m.picker()
        XCTAssertFalse(m.ui.openPicker)
    }

    func testTheSolutionBoxIsGoneWithNeitherThePartsNorTheChat() {
        XCTAssertFalse(model(date(chatOpen: false, timeChange: false), now: early).ui.solutionShown)
        XCTAssertTrue(model(date(timeChange: true), now: early).ui.solutionShown)
        XCTAssertTrue(model(date(chatOpen: true, timeChange: false), now: chatNow).ui.solutionShown)
    }

    func testTheTileAsksForThePickerKeepsTheMessageAndIsNotAnExit() {
        let m = model()
        m.open()
        m.setNote(note)
        m.picker()
        XCTAssertTrue(m.ui.openPicker)
        XCTAssertTrue(m.ui.open)
        m.consumePicker()
        // The picker closed without sending: the sheet and the text are as they were.
        XCTAssertTrue(m.ui.open)
        XCTAssertEqual(m.ui.note, note)
        XCTAssertEqual(analytics.of("cancel_abandoned_at_guard").count, 0)
    }

    func testATimeSentFromTheSheetClosesItWithChangeSentOnceAndFiresNoSuggestionFromHere() {
        let m = model()
        m.open()
        m.setNote(note)
        m.changeSent()
        m.changeSent()
        // `change_suggested` is the server's; the client fires only the exit.
        XCTAssertEqual(analytics.of("cancel_abandoned_at_guard").count, 1)
        XCTAssertTrue(analytics.of("change_suggested").isEmpty)
        XCTAssertFalse(m.ui.open)
        XCTAssertEqual(m.ui.note, "")
        XCTAssertEqual(analytics.of("cancel_abandoned_at_guard").first?.properties["exit"] as? String, "change_sent")
    }

    // MARK: the message

    func testTheButtonNeedsTwentyTrimmedCharactersAndNineteenPlusSpacesIsNotEnough() async {
        let m = model()
        m.open()
        m.setNote(String(repeating: "a", count: 19) + "     ")
        XCTAssertFalse(m.ui.canCancel)
        m.cancel()
        await settle()
        let calls = await store.calls
        XCTAssertEqual(calls, [])
        m.setNote(String(repeating: "a", count: 20))
        XCTAssertTrue(m.ui.canCancel)
    }

    func testInputStopsAtThreeHundredUnitsAndAPasteIsCutNeverInsideACharacter() {
        let m = model()
        m.open()
        m.setNote(String(repeating: "a", count: 300))
        XCTAssertEqual(m.ui.note.utf16.count, 300)
        m.setNote(String(repeating: "a", count: 299) + "\u{1F600}")
        XCTAssertEqual(m.ui.note.utf16.count, 299)
        m.setNote(String(repeating: "a", count: 400))
        XCTAssertEqual(m.ui.note.utf16.count, 300)
        // A 301st character at exactly 300 leaves the model unchanged: the sheet's editor writes the cap back itself.
        let at300 = m.ui.note
        m.setNote(at300 + "b")
        XCTAssertEqual(m.ui.note, at300)
    }

    // MARK: the cancel

    func testSuccessSendsTheMessageAsTypedLandsTheCancellerAndFiresNoAbandoned() async {
        let m = model()
        m.open()
        m.setNote("  " + note + "  ")
        m.cancel()
        await settle()
        let messages = await store.messages
        XCTAssertEqual(messages, ["  " + note + "  "])
        XCTAssertFalse(m.ui.open)
        XCTAssertEqual(m.ui.landed?.dateId, "d1")
        XCTAssertEqual(analytics.of("cancel_abandoned_at_guard").count, 0)
        m.consumeLanded()
        XCTAssertNil(m.ui.landed)
    }

    func testBothButtonsAreInertWhileTheCancelIsInFlightAndASecondTapSendsNothing() async {
        await store.hold(0.2)
        let m = model(date(chatOpen: true), now: chatNow)
        m.open()
        m.setNote(note)
        m.cancel()
        XCTAssertTrue(m.ui.cancelling)
        m.cancel()
        m.keep()
        m.dismiss()
        m.messageName()
        m.picker()
        XCTAssertTrue(m.ui.open)
        XCTAssertFalse(m.ui.openChat || m.ui.openPicker)
        await settle(0.4)
        let calls = await store.calls
        XCTAssertEqual(calls.count, 1)
    }

    func testTheMessageIsReadOnlyWhileTheCancelIsInFlightSoTheRetrySendsTheSameText() async {
        await store.queue(.failed(.network))
        await store.hold(0.2)
        let m = model()
        m.open()
        m.setNote(note)
        m.cancel()
        m.setNote(note + " Edited while sending.")
        XCTAssertEqual(m.ui.note, note)
        await settle(0.4)
        XCTAssertTrue(m.ui.failed)
        XCTAssertEqual(m.ui.note, note)
    }

    func testARereadThatDropsTheLinkMidCancelLeavesTheSheetForTheAnswerSoEStillShows() async {
        await store.queue(.failed(.network))
        await store.hold(0.2)
        let m = model()
        m.open()
        m.setNote(note)
        m.cancel()
        m.bind(date(gone: .suggestedTime), now: early)
        XCTAssertTrue(m.ui.open)
        await settle(0.4)
        XCTAssertTrue(m.ui.open)
        XCTAssertTrue(m.ui.failed)
        // The next read after the answer closes it, as before.
        m.bind(date(gone: .suggestedTime), now: early)
        XCTAssertFalse(m.ui.open)
    }

    func testAFailureShowsEKeepsTheTextFiresNothingAndTheRetrySucceeds() async {
        await store.queue(.failed(.network))
        let m = model()
        m.open()
        m.setNote(note)
        let before = names().count
        m.cancel()
        await settle()
        XCTAssertTrue(m.ui.open)
        XCTAssertTrue(m.ui.failed)
        XCTAssertFalse(m.ui.cancelling)
        XCTAssertEqual(m.ui.note, note)
        XCTAssertEqual(names().count, before)
        m.cancel()
        XCTAssertFalse(m.ui.failed)
        await settle()
        XCTAssertNotNil(m.ui.landed)
        let messages = await store.messages
        XCTAssertEqual(messages, [note, note])
    }

    func testAny409ClosesTheSheetReadsTheDateAgainAndFiresNothing() async {
        for code in ["date_not_active", "checked_in", "cancel_link_gone"] {
            await store.queue(.refused(code: code))
        }
        for _ in 0..<3 {
            let m = model()
            m.open()
            m.setNote(note)
            let before = names().count
            m.cancel()
            await settle()
            XCTAssertFalse(m.ui.open)
            XCTAssertNil(m.ui.landed)
            XCTAssertEqual(names().count, before)
        }
        XCTAssertEqual(rereads, 3)
    }

    // MARK: the date changes under the sheet

    func testYourImHereTheLinkGoneOrTheEndsOffCloseItWithoutAnExitEvent() {
        let m = model()
        m.open()
        m.bind(date(checkedIn: true), now: early)
        XCTAssertFalse(m.ui.open)
        let g = model()
        g.open()
        g.bind(date(gone: .suggestedTime), now: early)
        XCTAssertFalse(g.ui.open)
        let o = model()
        o.open()
        o.bind(date(endsEnabled: false), now: early)
        XCTAssertFalse(o.ui.open)
        XCTAssertEqual(analytics.of("cancel_abandoned_at_guard").count, 0)
    }

    func testAnotherDateResetsTheSheet() {
        let m = model()
        m.open()
        m.setNote(note)
        m.bind(date(id: "d2"), now: early)
        XCTAssertFalse(m.ui.open)
        XCTAssertEqual(m.ui.note, "")
    }

    // MARK: process death

    func testTheOpenSheetAndTheMessageSurviveWithNoSecondGuardShown() {
        let draft = Draft()
        let first = model(draft: draft)
        first.open()
        first.setNote(note)
        let before = names().count
        let restored = fresh(draft)
        XCTAssertTrue(restored.ui.open)
        XCTAssertEqual(restored.ui.note, note)
        restored.bind(date(), now: early)
        XCTAssertTrue(restored.ui.open)
        XCTAssertEqual(names().count, before)
    }

    func testARestoredSheetForACheckedInOrAnotherDateClosesAndAClosedOneLeavesNothing() {
        let draft = Draft()
        model(draft: draft).open()
        let checked = fresh(draft)
        checked.bind(date(checkedIn: true), now: early)
        XCTAssertFalse(checked.ui.open)

        let draft2 = Draft()
        let m = model(draft: draft2)
        m.open()
        m.keep()
        XCTAssertEqual(draft2.value, "")
        XCTAssertFalse(fresh(draft2).ui.open)
    }

    func testAClockTickWritesNothingToTheDraft() {
        var writes = 0
        let m = CancelModel(store: store, analytics: analytics)
        m.attach(stored: "") { _ in writes += 1 }
        m.bind(date(), now: early)
        m.open()
        let before = writes
        m.bind(date(), now: early.addingTimeInterval(1))
        XCTAssertEqual(writes, before)
    }

    func testTheDraftRoundTripsAndOneOfAnotherBuildIsNoDraft() {
        XCTAssertNil(CancelDraft.decode("not json"))
        XCTAssertNil(CancelDraft.decode(""))
        let draft = CancelDraft(note: note, dateId: "d1")
        XCTAssertEqual(CancelDraft.decode(draft.encoded), draft)
        XCTAssertEqual(Set((0..<50).map { _ in draft.encoded }).count, 1)
    }

    // MARK: what is never sent

    func testNoRetiredEventNoServerEventAndNeverTheMessageIsFiredFromHere() async {
        await store.queue(.failed(.network))
        let m = model()
        m.open()
        m.setNote(note)
        m.cancel()
        await settle()
        m.cancel()
        await settle()
        let banned: Set<String> = ["date_cancelled", "cancel_link_tapped", "partner_cancellation_received", "rematch_started",
                                   "date_ended", "date_ended_in_chat"]
        XCTAssertTrue(names().allSatisfy { !banned.contains($0) })
        for entry in analytics.entries {
            XCTAssertTrue(Set(entry.properties.keys).isDisjoint(with: ["initiator", "reason", "match_id", "user_id", "message",
                                                                        "note", "penalty_points", "change_requested"]))
            for value in entry.properties.values {
                XCTAssertNotEqual(value as? String, note)
            }
        }
    }
}
