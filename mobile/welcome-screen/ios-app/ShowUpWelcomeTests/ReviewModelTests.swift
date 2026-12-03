// ReviewModelTests.swift
// ShowUp · the review's model: the send and its failures, and the events (SHOWUP-203). Android's `ReviewViewModelTest.kt`,
// case for case.
//
// The store is a fake the test steers; a send held in flight waits on a `ReadGate` the test opens. The model is held in a
// local for the whole test: its send task holds it weakly, so a temporary would be gone before the reply came back.

import XCTest
@testable import ShowUpWelcome

/// Answers from values the test sets; records every call.
actor FakeReviewStore: ReviewStoring {
    struct Call: Equatable, Sendable {
        let dateId: String
        let body: ReviewBody
    }

    private(set) var calls: [Call] = []
    private var answers: [ReviewSendResult] = []
    private var gate: ReadGate?

    func queue(_ answer: ReviewSendResult) { answers.append(answer) }
    func hold(_ gate: ReadGate?) { self.gate = gate }

    func submit(dateId: String, body: ReviewBody) async -> ReviewSendResult {
        calls.append(Call(dateId: dateId, body: body))
        if let gate { await gate.wait() }
        return answers.isEmpty ? .sent : answers.removeFirst()
    }
}

@MainActor
final class ReviewModelTests: XCTestCase {
    private let store = FakeReviewStore()
    private let analytics = RecordingAnalytics()
    private let subject = ReviewSubject(dateId: "d1", accountId: "acct-1", name: "Leonie", place: "Cafe Krone", time: "19:00",
                                        endReason: "met")

    private func model(_ subject: ReviewSubject? = nil) -> ReviewModel {
        let m = ReviewModel(store: store, analytics: analytics)
        m.load(subject ?? self.subject)
        return m
    }

    private func answerAll(_ m: ReviewModel) {
        m.selfAttendance(.onTime)
        m.partnerAttendance(.onTime)
        m.metPlace(.yes)
        m.metTime(.yes)
        m.vibe(0)
    }

    private func callCount() async -> Int { await store.calls.count }

    // MARK: the screen's state

    func testItOpensEmptyWithSendReviewOff() {
        let m = model()
        XCTAssertEqual(m.ui.answers, ReviewAnswers())
        XCTAssertFalse(m.ui.sendEnabled)
        XCTAssertFalse(m.ui.errorShown)
        XCTAssertEqual(m.ui.kase, .pending)
    }

    func testASendSuccessPostsTheShownAnswersMarksSentAndRoutesOnce() async {
        let m = model()
        var routed = 0
        m.onSent = { routed += 1 }
        answerAll(m)
        m.send()
        await eventually("the send landed") { m.ui.sent }
        let calls = await store.calls
        XCTAssertEqual(calls.count, 1)
        XCTAssertEqual(calls.first?.dateId, "d1")
        XCTAssertEqual(calls.first?.body, toSubmitBody(m.ui.answers))
        XCTAssertEqual(m.ui.sendState, .idle)
        XCTAssertEqual(routed, 1)
        m.send()
        await letCancelledWorkUnwind()
        let again = await callCount()
        XCTAssertEqual(again, 1, "a sent review sends nothing more")
        XCTAssertEqual(routed, 1)
    }

    func testATapOnAnIncompleteReviewDoesNothing() async {
        let m = model()
        m.selfAttendance(.onTime)
        m.send()
        await letCancelledWorkUnwind()
        let count = await callCount()
        XCTAssertEqual(count, 0)
        XCTAssertEqual(m.ui.sendState, .idle)
    }

    func testASecondTapWhileSendingDoesNothing() async {
        let m = model()
        answerAll(m)
        let gate = ReadGate()
        await store.hold(gate)
        m.send()
        m.send() // the same frame, before the first task even ran
        await eventually("the first call is in flight") { await self.callCount() == 1 }
        m.send() // while the call is in flight
        await letCancelledWorkUnwind()
        XCTAssertEqual(m.ui.sendState, .sending)
        XCTAssertFalse(m.ui.sendEnabled)
        let inFlight = await callCount()
        XCTAssertEqual(inFlight, 1)
        await gate.open()
        await eventually("the send landed") { m.ui.sent }
        let done = await callCount()
        XCTAssertEqual(done, 1)
    }

    func testAFailureKeepsEveryAnswerReEnablesSendAndShowsTheError() async {
        let m = model()
        answerAll(m)
        m.toggleCharm("spark")
        let before = m.ui.answers
        await store.queue(.failed(.server))
        m.send()
        await eventually("the failure landed") { m.ui.sendState == .failed }
        XCTAssertEqual(m.ui.answers, before)
        XCTAssertTrue(m.ui.errorShown)
        XCTAssertTrue(m.ui.sendEnabled)
        XCTAssertFalse(m.ui.sent)
    }

    func testTheErrorGoesOnTheNextTapOfSendAndARetryWorks() async {
        let m = model()
        answerAll(m)
        await store.queue(.failed(.network))
        m.send()
        await eventually("the failure landed") { m.ui.sendState == .failed }
        XCTAssertTrue(m.ui.errorShown)
        let gate = ReadGate()
        await store.hold(gate)
        m.send()
        await eventually("the retry is in flight") { await self.callCount() == 2 }
        XCTAssertFalse(m.ui.errorShown, "the box leaves on the next tap")
        XCTAssertEqual(m.ui.sendState, .sending)
        await gate.open()
        await eventually("the retry landed") { m.ui.sent }
        let calls = await store.calls
        XCTAssertEqual(calls.count, 2)
        XCTAssertEqual(calls[0].body, calls[1].body, "the retry sends the same body")
    }

    func testASecondFailureShowsTheBoxAgain() async {
        let m = model()
        answerAll(m)
        await store.queue(.failed(.server))
        await store.queue(.failed(.network))
        m.send()
        await eventually("the first failure") { m.ui.sendState == .failed }
        m.send()
        await eventually("the second call went out") { await self.callCount() == 2 }
        await eventually("the second failure") { m.ui.sendState == .failed }
        XCTAssertTrue(m.ui.errorShown)
    }

    func testAnOfflineFailureIsAFailureNotSent() async {
        let m = model()
        var routed = false
        m.onSent = { routed = true }
        answerAll(m)
        await store.queue(.failed(.network))
        m.send()
        await eventually("the failure landed") { m.ui.sendState == .failed }
        XCTAssertFalse(routed)
        XCTAssertFalse(m.ui.sent)
    }

    func testAnAlreadySentReplyCountsAsSent() async {
        // The repository answers `.sent` for a second send (ReviewRepositoryTests): the model cannot tell it from a first.
        let m = model()
        var routed = 0
        m.onSent = { routed += 1 }
        answerAll(m)
        await store.queue(.sent)
        m.send()
        await eventually("the send landed") { m.ui.sent }
        XCTAssertEqual(routed, 1)
    }

    func testTheErrorBoxShowsOnlyWhileTheReviewIsStillComplete() async {
        let m = model()
        answerAll(m)
        await store.queue(.failed(.server))
        m.send()
        await eventually("the failure landed") { m.ui.sendState == .failed }
        m.vibe(1)
        XCTAssertTrue(m.ui.errorShown)
        m.selfAttendance(.onTime)
        m.metPlace(.no) // follow-up opens, blank: incomplete
        XCTAssertFalse(m.ui.errorShown)
    }

    // MARK: one model per account and date, and nothing persisted

    func testAProcessRestartReopensEmptyAndNothingIsSharedOrWritten() {
        let keysBefore = Set(UserDefaults.standard.dictionaryRepresentation().keys)
        let a = model()
        answerAll(a)
        a.toggleCharm("spark")
        a.metPlace(.no)
        a.placeText("Cafe Mitte Hinterhof")
        let typed = a.ui.answers
        XCTAssertFalse(typed.charms.isEmpty)
        // The host keeps the model for the session, so a trip to Settings keeps the answers; a new process builds a new one.
        let b = model()
        XCTAssertNotEqual(a.ui.answers, b.ui.answers)
        XCTAssertEqual(b.ui.answers, ReviewAnswers())
        XCTAssertFalse(b.ui.complete)
        // Nothing is shared or static: typing into B does not touch A.
        b.selfAttendance(.no)
        XCTAssertEqual(a.ui.answers, typed)
        // And nothing was written for another model to find: a third one is empty too.
        XCTAssertEqual(model().ui.answers, ReviewAnswers())
        XCTAssertEqual(Set(UserDefaults.standard.dictionaryRepresentation().keys), keysBefore, "nothing was persisted")
    }

    func testTheSameAccountAndDateKeepsWhatIsTypedAnotherDateOrAccountStartsEmpty() {
        let m = model()
        answerAll(m)
        m.load(ReviewSubject(dateId: "d1", accountId: "acct-1", name: "Leonie B", place: "Cafe Krone", time: "19:00", endReason: "met"))
        XCTAssertTrue(m.ui.complete, "a redraw is not a new review")
        m.load(ReviewSubject(dateId: "d2", accountId: "acct-1", name: "Leonie", place: "Cafe Krone", time: "19:00", endReason: "met"))
        XCTAssertEqual(m.ui.answers, ReviewAnswers())
    }

    func testASecondAccountOnTheSameDateNeverSeesTheFirstAccountsAnswers() {
        let m = model()
        answerAll(m)
        m.toggleCharm("spark")
        XCTAssertTrue(m.ui.complete)
        m.load(ReviewSubject(dateId: "d1", accountId: "acct-2", name: "Leonie", place: "Cafe Krone", time: "19:00", endReason: "met"))
        XCTAssertEqual(m.ui.answers, ReviewAnswers())
        XCTAssertEqual(m.ui.subject?.accountId, "acct-2")
        XCTAssertFalse(m.ui.complete)
    }

    func testNoSendBeforeTheReviewIsLoaded() async {
        let m = ReviewModel(store: store, analytics: analytics)
        m.selfAttendance(.no)
        m.partnerAttendance(.onTime)
        m.send()
        await letCancelledWorkUnwind()
        let count = await callCount()
        XCTAssertEqual(count, 0)
        XCTAssertNil(m.ui.subject)
    }

    // MARK: analytics

    func testBothEventsFireOnAMountOnceAndAgainAfterTheRouteIsLeftOrOnANewModel() {
        let m = model()
        m.onShown(referrer: .dateScreen)
        XCTAssertEqual(analytics.names(), ["screen_viewed", "review_variant_shown"])
        m.onShown(referrer: .dateScreen) // a redraw: the same model, the screen appears again
        XCTAssertEqual(analytics.entries.count, 2)
        m.resetShown() // the review route was genuinely left
        m.onShown(referrer: .dateScreen)
        XCTAssertEqual(analytics.entries.count, 4)
        model().onShown(referrer: nil) // killed and reopened: a new model, a reopen before sending
        XCTAssertEqual(analytics.entries.count, 6)
        let e = analytics.of("review_variant_shown").first?.properties ?? [:]
        XCTAssertEqual(e["date_id"] as? String, "d1")
        XCTAssertEqual(e["variant"] as? String, "normal")
        XCTAssertEqual(e["end_reason"] as? String, "met")
    }

    func testAnotherDateOrAccountOnTheSameModelIsANewMount() {
        let m = model()
        m.onShown(referrer: nil)
        m.load(ReviewSubject(dateId: "d1", accountId: "acct-2", name: "Leonie", place: "Cafe Krone", time: "19:00", endReason: "met"))
        m.onShown(referrer: nil)
        XCTAssertEqual(analytics.entries.count, 4)
    }

    func testClearOnSentDropsTheRoutingCallbackSoALateReplyRoutesNothing() async {
        let m = model()
        var routed = 0
        m.onSent = { routed += 1 }
        answerAll(m)
        let gate = ReadGate()
        await store.hold(gate)
        m.send()
        await eventually("the call is in flight") { await self.callCount() == 1 }
        m.clearOnSent()
        await gate.open()
        await eventually("the send landed") { m.ui.sent }
        XCTAssertEqual(routed, 0)
    }

    func testNothingFiresForTapsChartsTheFailureOrTheSend() async {
        let m = model()
        m.onShown(referrer: nil)
        let shown = analytics.entries.count
        answerAll(m)
        m.toggleCharm("spark")
        m.vibe(2)
        m.vibe(0)
        await store.queue(.failed(.network))
        m.send()
        await eventually("the failure landed") { m.ui.sendState == .failed }
        m.send()
        await eventually("the retry landed") { m.ui.sent }
        XCTAssertEqual(analytics.entries.count, shown)
    }

    func testNoMountEventBeforeTheReviewIsLoaded() {
        ReviewModel(store: store, analytics: analytics).onShown(referrer: nil)
        XCTAssertTrue(analytics.entries.isEmpty)
    }

    func testTheReferrerIsAbsentOnAColdStartAndTheIdOfTheScreenBeforeOtherwise() {
        let m = model()
        m.onShown(referrer: nil)
        m.resetShown()
        m.onShown(referrer: .datePartnerEndedMet)
        let viewed = analytics.of("screen_viewed")
        XCTAssertEqual(viewed.count, 2)
        XCTAssertNil(viewed[0].properties["referrer_screen_id"], "absent, not an empty string")
        XCTAssertEqual(viewed[1].properties["referrer_screen_id"] as? String, "date_partner_ended_met")
        XCTAssertEqual(viewed[0].properties["screen_id"] as? String, "review_rate_date")
        XCTAssertEqual(viewed[0].properties["screen_name"] as? String, "Review - Rate the date")
    }

    func testNoPayloadCarriesThePlaceTheTimeTypedOrAnyOtherId() async {
        let m = model()
        m.onShown(referrer: .dateScreen)
        m.selfAttendance(.onTime)
        m.partnerAttendance(.onTime)
        m.metPlace(.no)
        m.placeText("Cafe Mitte Hinterhof")
        m.metTime(.no)
        m.timeText("19:35")
        m.vibe(0)
        m.send()
        await eventually("the send landed") { m.ui.sent }
        let all = analytics.entries.map { "\($0.properties)" }.joined(separator: " ")
        for secret in ["Cafe Mitte", "19:35", "Cafe Krone", "Leonie", "u2"] { XCTAssertFalse(all.contains(secret), "\(secret) in \(all)") }
        let allowed: Set<String> = ["screen_id", "screen_name", "referrer_screen_id", "date_id", "variant", "end_reason",
                                    "sensitivity_class", "field_registry_version"]
        for entry in analytics.entries {
            XCTAssertTrue(allowed.isSuperset(of: Set(entry.properties.keys)), "\(entry.properties.keys)")
        }
    }
}
