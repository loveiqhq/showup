// DateEndModelTests.swift
// ShowUp · Date 06's model: every frame from its entry, K, the re-validation on every bind (R3), the end and every
// refusal (R5), the events and their order, and process death (SHOWUP-213, R1 to R5, R11, R12). Android's
// `DateEndViewModelTest.kt`, case for case.
//
// The store is a fake the test steers; the clock is passed to `bind`, as the host's 1 s tick does. Process death is a
// second model attached to the string the first one wrote.

import XCTest
@testable import ShowUpWelcome

/// Answers from values the test sets; records every call.
actor FakeEndStore: DateEndStoring {
    struct Call: Equatable, Sendable {
        let dateId: String
        let reason: EndReason
        let entry: EndEntry
    }

    private(set) var calls: [Call] = []
    private var answers: [EndDateResult] = []
    private(set) var flags = 0
    private var holdSeconds: Double = 0

    func queue(_ answer: EndDateResult) { answers.append(answer) }
    func hold(_ seconds: Double) { holdSeconds = seconds }

    func end(dateId: String, reason: EndReason, entry: EndEntry) async -> EndDateResult {
        calls.append(Call(dateId: dateId, reason: reason, entry: entry))
        if holdSeconds > 0 { try? await Task.sleep(nanoseconds: UInt64(holdSeconds * 1_000_000_000)) }
        return answers.isEmpty ? .ended(Self.outcome(reason)) : answers.removeFirst()
    }

    func flagDiscomfort(dateId: String) async -> Bool {
        flags += 1
        return true
    }

    static func outcome(_ reason: EndReason) -> EndedOutcome {
        let how: OutcomeReason
        switch reason {
        case .met: how = .met
        case .partnerNoShow: how = .partnerNoShow
        case .uncomfortable: how = .uncomfortable
        }
        return EndedOutcome(dateId: "d1", name: "Leonie", endedByYou: true, reason: how)
    }
}

@MainActor
final class DateEndModelTests: XCTestCase {
    private let meet = Date(timeIntervalSince1970: 1_795_024_800) // 2026-11-21T18:00:00Z
    /// 17:55: inside I'm here's window (opens meet - 10), before the meet time.
    private var before: Date { meet.addingTimeInterval(-5 * 60) }
    /// 18:04: past the meet time, before meet + 10.
    private var between: Date { meet.addingTimeInterval(4 * 60) }
    /// 18:11: past meet + 10.
    private var after: Date { meet.addingTimeInterval(11 * 60) }
    private let analytics = RecordingAnalytics()
    private let store = FakeEndStore()
    private var rereads = 0

    private final class Draft {
        var value = ""
    }

    private func date(checkedIn: Bool = true, met: Bool = false, endsEnabled: Bool = true, id: String = "d1",
                      chatOpen: Bool = true, meetAt: Date? = nil) -> ActiveDate {
        var d = DateSamples.date
        d.id = id
        d.meetAt = meetAt ?? meet
        d.unlockAt = d.meetAt.addingTimeInterval(-90 * 60)
        d.coordinateOpen = chatOpen
        let state: ImHereState = !checkedIn ? ImHereState.none : (met ? .both : .you)
        d = ImHereSamples.here(d, state, met: met)
        d.endsEnabled = endsEnabled
        return d
    }

    /// A model as the host builds it: attached to the draft, then bound.
    private func fresh(_ draft: Draft = Draft()) -> DateEndModel {
        let m = DateEndModel(store: store, analytics: analytics)
        m.reread = { self.rereads += 1 }
        m.attach(stored: draft.value) { draft.value = $0 }
        return m
    }

    private func model(checkedIn: Bool = true, met: Bool = false, now: Date? = nil, draft: Draft = Draft(),
                       endsEnabled: Bool = true) -> DateEndModel {
        let m = fresh(draft)
        m.bind(date(checkedIn: checkedIn, met: met, endsEnabled: endsEnabled), now: now ?? between)
        return m
    }

    private func settle(_ seconds: Double = 0.12) async {
        try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
    }

    private func names() -> [String] { analytics.names() }

    /// The event names fired after the first `count`.
    private func names(after count: Int) -> [String] { Array(names().dropFirst(count)) }

    private func toNoShowConfirm(_ m: DateEndModel, route: EndRoute = .wrap) {
        if route == .wrap { m.openWrap() } else { m.openReport() }
        m.pick(.noShow)
        m.confirmWait()
    }

    // MARK: A and the entries

    func testEndDateOpensBAndFiresWrapupOpenedWithTheBarEntryAndMetConfirmedFalse() {
        let m = model(now: between)
        m.openWrap()
        XCTAssertEqual(m.ui.route, .wrap)
        XCTAssertEqual(m.ui.step, .menu)
        XCTAssertTrue(m.ui.visible)
        let e = analytics.of("wrapup_opened")
        XCTAssertEqual(e.count, 1)
        let p = e[0].properties
        XCTAssertEqual(p["date_id"] as? String, "d1")
        XCTAssertEqual(p["entry"] as? String, "end_date_bar")
        XCTAssertEqual(p["checked_in"] as? Bool, true)
        XCTAssertEqual(p["met_confirmed"] as? Bool, false)
        XCTAssertEqual(p["minutes_vs_start"] as? Int, 4)
    }

    func testALocksUntilTheMeetTimeATapBeforeItOpensNothingAndAtTheSecondItOpens() {
        let m = model(now: meet.addingTimeInterval(-1))
        m.openWrap()
        XCTAssertNil(m.ui.route)
        XCTAssertEqual(names(), [])
        m.bind(date(), now: meet)
        m.openWrap()
        XCTAssertEqual(m.ui.route, .wrap)
        XCTAssertEqual(names(), ["wrapup_opened"])
    }

    func testEndDateNeedsYourOwnImHere() {
        let m = model(checkedIn: false, now: between)
        m.openWrap()
        XCTAssertNil(m.ui.route)
        XCTAssertEqual(names(), [])
    }

    func testMetForAFactOpensDStraightOnCWithMetConfirmedTrueAndNoOutcomeEverFires() {
        let m = model(met: true, now: between)
        m.openWrap()
        XCTAssertEqual(m.ui.route, .wrap)
        XCTAssertEqual(m.ui.step, .met)
        XCTAssertEqual(analytics.of("wrapup_opened")[0].properties["met_confirmed"] as? Bool, true)
        m.pick(.met)
        m.pick(.noShow)
        XCTAssertEqual(m.ui.step, .met)
        XCTAssertEqual(names(), ["wrapup_opened"])
        XCTAssertFalse(names().contains("wrapup_outcome_selected"))
    }

    func testTheReportCardOpensIAnyTimeAndFiresProblemReportOpenedWithMetConfirmed() {
        let m = model(now: before)
        m.openReport()
        XCTAssertEqual(m.ui.route, .report)
        XCTAssertEqual(m.ui.step, .menu)
        let p = analytics.of("problem_report_opened")[0].properties
        XCTAssertEqual(p["date_id"] as? String, "d1")
        XCTAssertEqual(p["checked_in"] as? Bool, true)
        XCTAssertEqual(p["met_confirmed"] as? Bool, false)
        XCTAssertEqual(p["minutes_vs_start"] as? Int, -5)
        XCTAssertEqual(names(), ["problem_report_opened"])
    }

    func testReportMetForAFactFiresMetConfirmedTrue() {
        let m = model(met: true)
        m.openReport()
        XCTAssertEqual(analytics.of("problem_report_opened")[0].properties["met_confirmed"] as? Bool, true)
    }

    func testASecondOpenWhileASheetIsUpDoesNothing() {
        let m = model()
        m.openWrap()
        m.openReport()
        m.openWrap()
        XCTAssertEqual(m.ui.route, .wrap)
        XCTAssertEqual(names(), ["wrapup_opened"])
    }

    func testNothingOpensWhenTheDateHasTheEndsSwitchedOffOrNoneIsBound() {
        let off = model(endsEnabled: false)
        off.openWrap()
        off.openReport()
        XCTAssertNil(off.ui.route)
        let unbound = fresh()
        unbound.openWrap()
        XCTAssertNil(unbound.ui.route)
        XCTAssertEqual(names(), [])
    }

    // MARK: B and the picks

    func testYesGoesToCAndNoToTheGuideEachFiringItsOutcomeOnTheTap() {
        let yes = model()
        yes.openWrap()
        yes.pick(.met)
        XCTAssertEqual(yes.ui.step, .met)
        var p = analytics.of("wrapup_outcome_selected")[0].properties
        XCTAssertEqual(p["date_id"] as? String, "d1")
        XCTAssertEqual(p["outcome"] as? String, "met")
        XCTAssertEqual(p["checked_in"] as? Bool, true)

        let no = fresh()
        no.bind(date(), now: between)
        no.openWrap()
        no.pick(.noShow)
        XCTAssertEqual(no.ui.step, .guide)
        p = analytics.of("wrapup_outcome_selected")[1].properties
        XCTAssertEqual(p["outcome"] as? String, "partner_no_show")
    }

    func testTheOptionThatDoesNotBelongToASheetIsIgnored() {
        let wrap = model()
        wrap.openWrap()
        wrap.pick(.uncomfortable)
        XCTAssertEqual(wrap.ui.step, .menu)
        let report = fresh()
        report.bind(date(), now: between)
        report.openReport()
        report.pick(.met)
        XCTAssertEqual(report.ui.step, .menu)
        XCTAssertEqual(names(), ["wrapup_opened", "problem_report_opened"])
    }

    func testReportReachesTheGuideAndLWithTheCategoryFiredOnTheTap() {
        let m = model()
        m.openReport()
        m.pick(.noShow)
        XCTAssertEqual(m.ui.step, .guide)
        m.back()
        m.pick(.uncomfortable)
        XCTAssertEqual(m.ui.step, .uncomfortable)
        let cats = analytics.of("problem_category_selected").map(\.properties)
        XCTAssertEqual(cats.map { $0["category"] as? String }, ["partner_no_show", "uncomfortable"])
        XCTAssertTrue(cats.allSatisfy { $0["date_id"] as? String == "d1" && $0["checked_in"] as? Bool == true })
    }

    // J has one option.
    func testReportMetForAFactOffersOnlyUncomfortableTheNoShowRowIsIgnored() {
        let m = model(met: true)
        m.openReport()
        m.pick(.noShow)
        XCTAssertEqual(m.ui.step, .menu)
        XCTAssertEqual(analytics.of("problem_category_selected").count, 0)
        m.pick(.uncomfortable)
        XCTAssertEqual(m.ui.step, .uncomfortable)
        XCTAssertEqual(analytics.of("problem_category_selected").count, 1)
    }

    // D skips B: End date opens on C, and Cancel closes it; C's Cancel goes back to B.
    func testDSkipsBAndItsCancelClosesTheSheetWhileCsGoesBackToB() {
        let d = model(met: true)
        d.openWrap()
        XCTAssertEqual(d.ui.step, .met)
        d.back()
        XCTAssertNil(d.ui.route)

        let c = fresh()
        c.bind(date(), now: between)
        c.openWrap()
        c.pick(.met)
        c.back()
        XCTAssertEqual(c.ui.step, .menu)
        XCTAssertEqual(c.ui.route, .wrap)
    }

    // MARK: the guide and G

    func testTheGuidesEndButtonOpensGOnlyFromMeetPlusTenToTheSecondAndATapBeforeItFiresNothing() {
        let m = model(now: between)
        m.openWrap()
        m.pick(.noShow)
        let fired = names().count
        m.confirmWait()
        XCTAssertEqual(m.ui.step, .guide)
        m.bind(date(), now: meet.addingTimeInterval(10 * 60 - 1))
        m.confirmWait()
        XCTAssertEqual(m.ui.step, .guide)
        m.bind(date(), now: meet.addingTimeInterval(10 * 60))
        XCTAssertTrue(m.ui.noShowOpen)
        m.confirmWait()
        XCTAssertEqual(m.ui.step, .noShow)
        XCTAssertEqual(names(after: fired), [])
    }

    func testBackWalksOneStepUpAndCancelOnBOrCClosesNoneOfThemFiringAnything() async {
        let m = model(now: after)
        m.openWrap()
        m.pick(.noShow)
        m.confirmWait()
        var fired = names().count
        m.back()
        XCTAssertEqual(m.ui.step, .guide)
        m.back()
        XCTAssertEqual(m.ui.step, .menu)
        m.pick(.met)
        fired = names().count
        m.back() // Cancel on C returns to B
        XCTAssertEqual(m.ui.step, .menu)
        m.close()
        XCTAssertNil(m.ui.route)
        XCTAssertEqual(names(after: fired), [])
        await settle()
        let calls = await store.calls
        XCTAssertEqual(calls.count, 0)
    }

    func testMessageClosesTheSheetAndAsksTheHostForTheChatOnlyWhileTheChatIsOpenAndFiresNothing() {
        let m = model()
        m.openWrap()
        m.pick(.noShow)
        let fired = names().count
        m.message()
        XCTAssertNil(m.ui.route)
        XCTAssertTrue(m.ui.openChat)
        XCTAssertEqual(names(after: fired), [])
        m.consumeOpenChat()
        XCTAssertFalse(m.ui.openChat)

        let locked = fresh()
        locked.bind(date(chatOpen: false), now: between)
        locked.openWrap()
        locked.pick(.noShow)
        locked.message()
        XCTAssertEqual(locked.ui.step, .guide)
        XCTAssertFalse(locked.ui.chatOpen)
    }

    // MARK: K (R4)

    func testReportWithoutYourOwnImHereLeadsEitherOptionToKAndTheCategoryFiresBeforeIt() {
        for option in [EndOption.noShow, .uncomfortable] {
            let rec = RecordingAnalytics()
            let m = DateEndModel(store: store, analytics: rec)
            m.attach(stored: "") { _ in }
            m.bind(date(checkedIn: false), now: before)
            m.openReport()
            m.pick(option)
            XCTAssertEqual(m.ui.step, .first, "\(option)")
            XCTAssertEqual(m.ui.route, .report)
            XCTAssertEqual(rec.names(), ["problem_report_opened", "problem_category_selected"])
            let p = rec.of("problem_category_selected")[0].properties
            XCTAssertEqual(p["category"] as? String, option == .noShow ? "partner_no_show" : "uncomfortable")
            XCTAssertEqual(p["checked_in"] as? Bool, false)
        }
    }

    func testKsImHereInsideTheWindowClosesTheWholeSheetAndAsksForImHereWithEntryReportNothingResumes() {
        let m = model(checkedIn: false, now: before)
        m.openReport()
        m.pick(.noShow)
        let fired = names().count
        XCTAssertTrue(m.ui.firstCanTap)
        m.imHereFirst()
        XCTAssertNil(m.ui.route)
        XCTAssertEqual(m.ui.openImHere, .report)
        XCTAssertEqual(names(after: fired), [])
        m.consumeImHere()
        XCTAssertNil(m.ui.openImHere)
        // Nothing resumes: once your I'm here is stored the sheet stays closed.
        m.bind(date(checkedIn: true), now: before)
        XCTAssertNil(m.ui.route)
    }

    func testKsImHereOutsideTheWindowDoesNothing() {
        let m = model(checkedIn: false, now: meet.addingTimeInterval(-11 * 60))
        m.openReport()
        m.pick(.uncomfortable)
        XCTAssertEqual(m.ui.step, .first)
        XCTAssertFalse(m.ui.firstCanTap)
        m.imHereFirst()
        XCTAssertEqual(m.ui.step, .first)
        XCTAssertNil(m.ui.openImHere)
    }

    func testNotNowOnKReturnsToTheMenuAndFiresNothing() {
        let m = model(checkedIn: false, now: before)
        m.openReport()
        m.pick(.noShow)
        let fired = names().count
        m.back()
        XCTAssertEqual(m.ui.step, .menu)
        XCTAssertEqual(m.ui.route, .report)
        XCTAssertEqual(names(after: fired), [])
    }

    // MARK: R3: re-validated on every bind

    func testMetTurningTrueTurnsWrapsBTheGuideAndGIntoDWithCancelClosing() {
        let builds: [(DateEndModel) -> Void] = [
            { _ in },
            { $0.pick(.noShow) },
            { $0.pick(.noShow); $0.confirmWait() },
        ]
        for build in builds {
            let m = model(now: after)
            m.openWrap()
            build(m)
            m.bind(date(met: true), now: after)
            XCTAssertEqual(m.ui.route, .wrap)
            XCTAssertEqual(m.ui.step, .met)
            m.back()
            XCTAssertNil(m.ui.route)
        }
    }

    func testMetTurningTrueSendsReportsGuideAndGBackToItsMenuWhichThenOffersOnlyUncomfortable() {
        let builds: [(DateEndModel) -> Void] = [
            { $0.pick(.noShow) },
            { $0.pick(.noShow); $0.confirmWait() },
        ]
        for build in builds {
            let m = model(now: after)
            m.openReport()
            build(m)
            m.bind(date(met: true), now: after)
            XCTAssertEqual(m.ui.route, .report)
            XCTAssertEqual(m.ui.step, .menu)
            XCTAssertTrue(m.ui.met)
            m.pick(.noShow)
            XCTAssertEqual(m.ui.step, .menu)
        }
    }

    func testReportsLStaysWhenMetTurnsTrue() {
        let m = model()
        m.openReport()
        m.pick(.uncomfortable)
        m.bind(date(met: true), now: between)
        XCTAssertEqual(m.ui.step, .uncomfortable)
    }

    func testTheWrapSheetClosesWhenYourOwnImHereIsGoneOrTheMeetTimeMovesLater() {
        let noHere = model()
        noHere.openWrap()
        noHere.bind(date(checkedIn: false), now: between)
        XCTAssertNil(noHere.ui.route)

        let later = fresh()
        later.bind(date(), now: between)
        later.openWrap()
        later.pick(.noShow)
        later.bind(date(meetAt: meet.addingTimeInterval(3600)), now: between)
        XCTAssertNil(later.ui.route)
        // The bar reads From {meet} again: End date does not open.
        later.openWrap()
        XCTAssertNil(later.ui.route)
    }

    func testReportStepsThatNeedYourOwnImHereGoBackToTheMenuWithoutOne() {
        for option in [EndOption.noShow, .uncomfortable] {
            let m = model()
            m.openReport()
            m.pick(option)
            m.bind(date(checkedIn: false), now: between)
            XCTAssertEqual(m.ui.step, .menu, "\(option)")
            XCTAssertEqual(m.ui.route, .report)
        }
    }

    func testKGoesToTheMenuOnceYourOwnImHereIsStored() {
        let m = model(checkedIn: false, now: before)
        m.openReport()
        m.pick(.noShow)
        XCTAssertEqual(m.ui.step, .first)
        m.bind(date(checkedIn: true), now: before)
        XCTAssertEqual(m.ui.step, .menu)
    }

    func testGBeforeMeetPlusTenGoesBackToTheGuide() {
        let m = model(now: after)
        toNoShowConfirm(m)
        XCTAssertEqual(m.ui.step, .noShow)
        // The time moved later: meet + 10 is now 18:15 and the clock reads 18:11.
        m.bind(date(meetAt: meet.addingTimeInterval(5 * 60)), now: after)
        XCTAssertEqual(m.ui.step, .guide)
    }

    func testTheSwitchBeingTurnedOffClosesAnyOpenSheet() {
        let m = model()
        m.openReport()
        m.bind(date(endsEnabled: false), now: between)
        XCTAssertNil(m.ui.route)
    }

    // MARK: ending

    func testEndDateEndsWithReasonMetAndTheBarsEntryThenLands() async {
        let m = model()
        m.openWrap()
        m.pick(.met)
        m.end()
        XCTAssertTrue(m.ui.ending)
        await settle()
        let calls = await store.calls
        XCTAssertEqual(calls, [FakeEndStore.Call(dateId: "d1", reason: .met, entry: .endDateBar)])
        XCTAssertEqual(m.ui.landed?.reason, .met)
        XCTAssertNil(m.ui.route)
        XCTAssertFalse(m.ui.ending)
        m.consumeLanded()
        XCTAssertNil(m.ui.landed)
    }

    func testDEndsAsMetWithTheBarsEntryWithoutAnyOutcomeEvent() async {
        let m = model(met: true)
        m.openWrap()
        m.end()
        await settle()
        let calls = await store.calls
        XCTAssertEqual(calls, [FakeEndStore.Call(dateId: "d1", reason: .met, entry: .endDateBar)])
        XCTAssertEqual(names(), ["wrapup_opened"])
    }

    func testTheReportsEntryAndTheBarsEntryGoOnTheWire() async {
        let a = model(now: after)
        a.openWrap()
        a.pick(.met)
        a.end()
        await settle()
        let b = fresh()
        b.bind(date(), now: after)
        toNoShowConfirm(b, route: .report)
        b.end()
        await settle()
        let calls = await store.calls
        XCTAssertEqual(calls.map(\.entry), [.endDateBar, .report])
        XCTAssertEqual(calls.map(\.reason), [.met, .partnerNoShow])
    }

    func testHeadOutNowEndsWithUncomfortable() async {
        let m = model()
        m.openReport()
        m.pick(.uncomfortable)
        m.end()
        await settle()
        let calls = await store.calls
        XCTAssertEqual(calls.map(\.reason), [.uncomfortable])
        XCTAssertEqual(m.ui.landed?.reason, .uncomfortable)
    }

    // uncomfortable needs only your own I'm here: it is not held to the meet time.
    func testHeadOutNowIsNotHeldToTheMeetTime() async {
        let m = model(now: before)
        m.openReport()
        m.pick(.uncomfortable)
        m.end()
        await settle()
        let calls = await store.calls
        XCTAssertEqual(calls.map(\.reason), [.uncomfortable])
    }

    func testTheEndFromTheMenuOrTheGuideSendsNothing() async {
        let m = model(now: after)
        m.openWrap()
        m.end()
        m.pick(.noShow)
        m.end()
        await settle()
        let calls = await store.calls
        XCTAssertEqual(calls.count, 0)
    }

    func testAnEndInFlightDisablesBothButtonsASecondTapSendsNothingAndBackAndCancelAreInert() async {
        await store.hold(0.3)
        let m = model(now: after)
        toNoShowConfirm(m)
        m.end()
        await settle(0.05)
        m.end()
        m.back()
        m.close()
        XCTAssertTrue(m.ui.ending)
        XCTAssertEqual(m.ui.step, .noShow)
        var calls = await store.calls
        XCTAssertEqual(calls.count, 1)
        await settle(0.5)
        XCTAssertFalse(m.ui.ending)
        calls = await store.calls
        XCTAssertEqual(calls.count, 1)
    }

    func testAFailureKeepsTheStepWithTheErrorBackStillWorksAndARetrySucceedsOnce() async {
        await store.queue(.failed(.network))
        let m = model(now: after)
        toNoShowConfirm(m)
        m.end()
        await settle()
        XCTAssertEqual(m.ui.step, .noShow)
        XCTAssertTrue(m.ui.failed)
        XCTAssertFalse(m.ui.ending)
        XCTAssertNil(m.ui.landed)
        m.end()
        await settle()
        var calls = await store.calls
        XCTAssertEqual(calls.count, 2)
        XCTAssertEqual(m.ui.landed?.reason, .partnerNoShow)
        XCTAssertFalse(m.ui.failed)

        await store.queue(.failed(.server))
        let other = fresh()
        other.bind(date(), now: after)
        toNoShowConfirm(other)
        other.end()
        await settle()
        XCTAssertTrue(other.ui.failed)
        other.back()
        XCTAssertEqual(other.ui.step, .guide)
        XCTAssertFalse(other.ui.failed)
        calls = await store.calls
        XCTAssertEqual(calls.count, 3)
    }

    func testARetryKeepsTheErrorBoxUpUntilTheResultAndASecondFailureKeepsIt() async {
        await store.queue(.failed(.network))
        let m = model(now: after)
        toNoShowConfirm(m)
        m.end()
        await settle()
        XCTAssertTrue(m.ui.failed)
        await store.hold(0.3)
        await store.queue(.failed(.server))
        m.end()
        await settle(0.05)
        XCTAssertTrue(m.ui.ending)
        XCTAssertTrue(m.ui.failed, "the box stays while the retry is in flight")
        await settle(0.5)
        XCTAssertTrue(m.ui.failed, "a second failure keeps it")
        XCTAssertFalse(m.ui.ending)
        m.end()
        await settle(0.5)
        XCTAssertFalse(m.ui.failed)
        XCTAssertEqual(m.ui.landed?.reason, .partnerNoShow)
    }

    // MARK: every refusal (R5)

    /// A model that ends with `step` as its CTA and is refused with `code`.
    private func refusal(_ code: String, route: EndRoute = .wrap, step: EndOption = .met, now: Date? = nil) async -> DateEndModel {
        await store.queue(.refused(code: code))
        let m = fresh()
        m.bind(date(), now: now ?? after)
        if route == .wrap { m.openWrap() } else { m.openReport() }
        m.pick(step)
        if step == .noShow { m.confirmWait() }
        m.end()
        await settle()
        return m
    }

    func test409DateNotActiveBeforeMeetAndMetForAFactEachCloseTheSheetAndReadTheDateAgain() async {
        for (i, code) in ["date_not_active", "before_meet", "met_for_a_fact"].enumerated() {
            let m = await refusal(code)
            XCTAssertNil(m.ui.route, code)
            XCTAssertNil(m.ui.landed, code)
            XCTAssertFalse(m.ui.failed, code)
            XCTAssertFalse(m.ui.ending, code)
            XCTAssertEqual(rereads, i + 1, code)
        }
    }

    func test409NotCheckedInGoesToReportsMenuAndClosesTheWrapSheetEachReadingAgain() async {
        let report = await refusal("not_checked_in", route: .report, step: .uncomfortable)
        XCTAssertEqual(report.ui.route, .report)
        XCTAssertEqual(report.ui.step, .menu)
        XCTAssertFalse(report.ui.checkedIn)
        XCTAssertEqual(rereads, 1)

        let wrap = await refusal("not_checked_in")
        XCTAssertNil(wrap.ui.route)
        XCTAssertEqual(rereads, 2)
    }

    func test409BeforeNoShowTimeStepsTheGuideAndReadsAgain() async {
        let m = await refusal("before_no_show_time", step: .noShow)
        XCTAssertEqual(m.ui.route, .wrap)
        XCTAssertEqual(m.ui.step, .guide)
        XCTAssertFalse(m.ui.failed)
        XCTAssertEqual(rereads, 1)
    }

    func testASwitchedOffRouteClosesTheSheetAnUnknownCodeIsTheErrorBoxAndTheCtaRetries() async {
        let off = await refusal(refusedNotFound)
        XCTAssertNil(off.ui.route)
        XCTAssertEqual(rereads, 1)

        let unknown = await refusal(refusedUnknown, step: .met, now: between)
        XCTAssertTrue(unknown.ui.failed)
        XCTAssertEqual(unknown.ui.step, .met)
        XCTAssertFalse(unknown.ui.ending)
        XCTAssertEqual(rereads, 1, "an unknown code does not read again")
        unknown.end()
        await settle()
        let calls = await store.calls
        XCTAssertEqual(calls.count, 3, "the switched-off call, the unknown refusal and the retry")
        XCTAssertEqual(unknown.ui.landed?.reason, .met)
    }

    // MARK: Stay for now

    func testStayForNowFlagsTheDiscomfortClosesTheSheetAndEachTapFlagsAgain() async {
        let m = model()
        m.openReport()
        m.pick(.uncomfortable)
        let fired = names().count
        m.stay()
        await settle()
        var flags = await store.flags
        XCTAssertEqual(flags, 1)
        XCTAssertNil(m.ui.route)
        XCTAssertEqual(names(after: fired), []) // problem_stay_flagged is the server's
        m.openReport()
        m.pick(.uncomfortable)
        m.stay()
        await settle()
        flags = await store.flags
        XCTAssertEqual(flags, 2)
    }

    func testStayForNowOutsideTheUncomfortableStepDoesNothing() async {
        let m = model()
        m.openReport()
        m.stay()
        await settle()
        let flags = await store.flags
        XCTAssertEqual(flags, 0)
    }

    // MARK: events: the whole list, in order

    func testAFullNoShowWalkFiresTheClientEventsInTapOrderAndNeverDateEnded() async {
        let m = model(now: after)
        m.openReport()
        m.pick(.noShow)
        m.confirmWait()
        m.end()
        await settle()
        XCTAssertEqual(names(), ["problem_report_opened", "problem_category_selected"])
        XCTAssertFalse(names().contains { $0 == "date_ended" || $0 == "problem_stay_flagged" })
    }

    func testCancelTheScrimBackMessageADisabledTapAndNotNowFireNothing() {
        let m = model(checkedIn: false, now: before)
        m.openReport()
        m.pick(.noShow) // K
        let fired = names().count
        m.imHereFirst() // inside the window: this one asks the host, still nothing
        XCTAssertEqual(names(after: fired), [])

        let n = fresh()
        n.bind(date(), now: between)
        n.openWrap()
        n.pick(.noShow)
        let afterPick = names().count
        n.confirmWait() // disabled before meet + 10
        n.message()
        n.back()
        n.back()
        n.close()
        XCTAssertEqual(names(after: afterPick), [])
    }

    func testNoPayloadCarriesACoordinateAPlaceOrFreeText() {
        let m = model()
        m.openWrap()
        m.pick(.noShow)
        let keys = analytics.entries.flatMap { $0.properties.keys }
        XCTAssertTrue(keys.allSatisfy { !($0.contains("lat") || $0.contains("lon") || $0.contains("place") || $0.contains("text")) })
    }

    func testNoEventCarriesCheckinBarLink() {
        let m = model()
        m.openWrap()
        for e in analytics.entries {
            XCTAssertNotEqual(e.properties["entry"] as? String, "checkin_bar_link")
        }
    }

    // MARK: process death

    func testARestoredNoShowConfirmIsKeptAfterMeetPlusTenAndReturnsToTheGuideBeforeIt() {
        let draft = Draft()
        let first = model(now: after, draft: draft)
        toNoShowConfirm(first)
        XCTAssertEqual(first.ui.step, .noShow)

        let second = fresh(draft)
        second.bind(date(), now: after)
        XCTAssertEqual(second.ui.route, .wrap)
        XCTAssertEqual(second.ui.step, .noShow)

        let third = fresh(draft)
        third.bind(date(), now: between)
        XCTAssertEqual(third.ui.step, .guide)
    }

    func testARestoredStepThatNeedsAnImHereGoesToTheMenuWhenThereIsNone() {
        let draft = Draft()
        let first = model(draft: draft)
        first.openReport()
        first.pick(.uncomfortable)
        let restored = fresh(draft)
        restored.bind(date(checkedIn: false), now: between)
        XCTAssertEqual(restored.ui.step, .menu)
    }

    func testARestoredKIsKeptWithoutAnImHereAndGoesToTheMenuWithOne() {
        let draft = Draft()
        let first = model(checkedIn: false, now: before, draft: draft)
        first.openReport()
        first.pick(.noShow)
        XCTAssertEqual(first.ui.step, .first)
        let snapshot = Draft()
        snapshot.value = draft.value

        let without = fresh(draft)
        without.bind(date(checkedIn: false), now: before)
        XCTAssertEqual(without.ui.step, .first)

        let with = fresh(snapshot)
        with.bind(date(checkedIn: true), now: before)
        XCTAssertEqual(with.ui.step, .menu)
    }

    func testARestoredSheetIsClosedWhenTheEndsAreSwitchedOffOrItIsAnotherDate() {
        let draft = Draft()
        model(draft: draft).openWrap()
        let off = fresh(draft)
        off.bind(date(endsEnabled: false), now: between)
        XCTAssertNil(off.ui.route)
        let other = fresh(draft)
        other.bind(date(id: "d2"), now: between)
        XCTAssertNil(other.ui.route)
    }

    func testARestoreFiresNoEvent() {
        let draft = Draft()
        model(draft: draft).openWrap()
        let fired = names().count
        let restored = fresh(draft)
        restored.bind(date(), now: between)
        XCTAssertEqual(names(after: fired), [])
    }

    func testADateReadThatCameBeforeTheRestoreStillRestoresItsOwnDraftAndDropsAnotherDates() {
        let draft = Draft()
        model(draft: draft).openWrap()
        let late = DateEndModel(store: store, analytics: analytics)
        late.bind(date(), now: between)
        late.attach(stored: draft.value) { draft.value = $0 }
        XCTAssertEqual(late.ui.route, .wrap)

        let stale = DateEndModel(store: store, analytics: analytics)
        stale.bind(date(id: "d2"), now: between)
        stale.attach(stored: draft.value) { _ in }
        XCTAssertNil(stale.ui.route)
    }

    func testAClosedSheetLeavesNothingToRestore() {
        let draft = Draft()
        let first = model(draft: draft)
        first.openWrap()
        first.close()
        XCTAssertEqual(draft.value, "")
        let restored = fresh(draft)
        restored.bind(date(), now: between)
        XCTAssertNil(restored.ui.route)
    }

    func testADraftThatDoesNotDecodeIsNoDraftAndAStepThisBuildDoesNotKnowIsNotAWrongOne() {
        let draft = Draft()
        draft.value = "{\"route\":\"nowhere\"}"
        let m = fresh(draft)
        m.bind(date(), now: between)
        XCTAssertNil(m.ui.route)

        let unknown = Draft()
        unknown.value = "{\"route\":\"wrap\",\"step\":\"someFutureStep\",\"dateId\":\"d1\"}"
        let n = fresh(unknown)
        n.bind(date(), now: between)
        XCTAssertNil(n.ui.route)
    }

    func testADraftFromTheBuildBeforeThisOneStillDecodesItsExtraFieldsAreIgnored() {
        let old = Draft()
        old.value = "{\"route\":\"wrap\",\"step\":\"menu\",\"entry\":\"end_date_bar\",\"dateId\":\"d1\"}"
        let m = fresh(old)
        m.bind(date(), now: between)
        XCTAssertEqual(m.ui.route, .wrap)
    }

    func testAnotherDateResetsTheModel() {
        let m = model()
        m.openWrap()
        m.bind(date(id: "d2"), now: between)
        XCTAssertNil(m.ui.route)
    }

    /// The dedupe compares strings, so one draft must encode to one string however many times it is encoded.
    func testADraftEncodesToOneStringEveryTime() {
        let draft = DateEndDraft(route: .wrap, step: .guide, dateId: "d1")
        XCTAssertEqual(Set((0..<50).map { _ in draft.encoded }).count, 1)
    }
}
