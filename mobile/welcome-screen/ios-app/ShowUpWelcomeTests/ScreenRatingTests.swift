// ScreenRatingTests.swift
// ShowUp · what Review 01's screen draws for the answers it is given (SHOWUP-203). Android's `ScreenRatingTest.kt` and
// `ScreenRatingHitAreaAndMutationTest.kt`, as far as an iOS unit test can go: the hosted screen publishes its parts' frames and
// touch areas, and there is no accessibility tree to tap through (`FitDevices.swift` says why), so taps on a control are not
// simulated; what a tap would reach is read from its touch area.
//
// Not reproduced, and said so: the Compose tests that click a node and read its semantics (a chosen segment announcing itself,
// Android back consumed, the picker dialog opening). On iOS the same facts are held by the destination's modifiers
// (`navigationBarBackButtonHidden`, `interactiveDismissDisabled`, `canGoBack`), which no unit test here can drive.

import XCTest
import SwiftUI
@testable import ShowUpWelcome

@MainActor
final class ScreenRatingTests: XCTestCase {

    private final class Sink {
        var frames: [String: CGRect] = [:]
        var taps: [FitTap] = []
        func record(_ value: [String: CGRect]) -> Bool {
            frames = value
            return true
        }
        func record(taps value: [FitTap]) -> Bool {
            taps = value
            return true
        }
    }

    private struct Shot {
        let frames: [String: CGRect]
        let taps: [FitTap]
    }

    private let phone = FitDevice(name: "iPhone 12 / 13 / 14", width: 390, height: 844, top: 47, bottom: 34)

    private func shot(_ view: some View, type: DynamicTypeSize = .large) -> Shot {
        let sink = Sink()
        let root = view
            .environment(\.dynamicTypeSize, type)
            .overlayPreferenceValue(FitFrameKey.self) { frames in
                let _ = sink.record(frames)
                Color.clear
            }
            .overlayPreferenceValue(FitTapKey.self) { taps in
                let _ = sink.record(taps: taps)
                Color.clear
            }
        let controller = UIHostingController(rootView: root)
        controller.overrideUserInterfaceStyle = .light
        let window = FixedInsetWindow(frame: CGRect(x: 0, y: 0, width: phone.width, height: phone.height))
        window.fixedInsets = UIEdgeInsets(top: phone.top, left: 0, bottom: phone.bottom, right: 0)
        window.rootViewController = controller
        window.isHidden = false
        window.layoutIfNeeded()
        controller.view.setNeedsLayout()
        controller.view.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        controller.view.layoutIfNeeded()
        window.isHidden = true
        window.rootViewController = nil
        return Shot(frames: sink.frames, taps: sink.taps)
    }

    private func screen(_ ui: ReviewUi, whyOpen: Bool = false) -> Shot { shot(ReviewSamples.screen(ui, whyOpen: whyOpen)) }

    // MARK: the opening state

    func testNothingIsPreselectedSendIsDisabledWithItsHintAndWhyWeAskIsCollapsed() {
        let ui = ReviewSamples.empty
        XCTAssertNil(ui.answers.selfAttendance)
        XCTAssertNil(ui.answers.partnerAttendance)
        XCTAssertFalse(ui.complete)
        XCTAssertFalse(ui.sendEnabled)
        let closed = screen(ui)
        XCTAssertNotNil(closed.frames[FitAnchorID.reviewHint], "Send review's hint is drawn while the review is incomplete")
        XCTAssertNil(closed.frames[FitAnchorID.reviewError])
        XCTAssertNil(closed.frames[FitAnchorID.reviewCharms])
        XCTAssertNil(closed.frames[FitAnchorID.reviewPlaceInput])
        XCTAssertNil(closed.frames[FitAnchorID.reviewTimeInput])
    }

    func testOpeningWhyWeAskShowsItsThreeParagraphsAndClosingRemovesThem() throws {
        let closed = try XCTUnwrap(screen(ReviewSamples.empty).frames[FitAnchorID.reviewWhy])
        let open = try XCTUnwrap(screen(ReviewSamples.empty, whyOpen: true).frames[FitAnchorID.reviewWhy])
        XCTAssertEqual(closed.height, 15 + 15 + 14, accuracy: 6, "collapsed: the 44 row inside the 1 pt border")
        XCTAssertGreaterThan(open.height, closed.height + 150, "three paragraphs of 13 / 1.5")
    }

    func testThePlaceAndTimeFollowUpsOpenOnNoAndAreRemovedFromTheColumnOnYes() {
        let yes = screen(ReviewSamples.answered)
        XCTAssertNil(yes.frames[FitAnchorID.reviewPlaceInput])
        XCTAssertNil(yes.frames[FitAnchorID.reviewTimeInput])
        let no = screen(ReviewSamples.tallest)
        XCTAssertNotNil(no.frames[FitAnchorID.reviewPlaceInput])
        XCTAssertNotNil(no.frames[FitAnchorID.reviewTimeInput])
        // Removed, not collapsed: the column is shorter by the two inputs and their labels and 10 gaps.
        XCTAssertGreaterThan(no.frames[FitAnchorID.reviewColumn]?.height ?? 0, (yes.frames[FitAnchorID.reviewColumn]?.height ?? 0) + 100)
    }

    func testCharmsShowOnlyAfterVibeRow1Or2AndRow3ClearsThem() {
        var a = ReviewSamples.answered.answers
        XCTAssertNotNil(screen(ReviewUi(answers: a)).frames[FitAnchorID.reviewCharms])
        a = a.withVibe(1)
        XCTAssertNotNil(screen(ReviewUi(answers: a)).frames[FitAnchorID.reviewCharms])
        a = a.withVibe(2)
        XCTAssertTrue(a.charms.isEmpty)
        XCTAssertNil(screen(ReviewUi(answers: a)).frames[FitAnchorID.reviewCharms])
        XCTAssertNotNil(screen(ReviewUi(answers: a)).frames[FitAnchorID.reviewVibe])
    }

    func testSendIsEnabledExactlyWhenTheReviewIsCompleteAndTheHintGoesWithIt() {
        for (ui, complete) in [(ReviewSamples.empty, false), (ReviewSamples.tallest, false), (ReviewSamples.tallestTyped, true),
                               (ReviewSamples.answered, true), (ReviewSamples.vibeThree, true), (ReviewSamples.selfNo, true),
                               (ReviewSamples.partnerNo, true)] {
            XCTAssertEqual(ui.complete, complete)
            XCTAssertEqual(ui.sendEnabled, complete)
            XCTAssertEqual(screen(ui).frames[FitAnchorID.reviewHint] != nil, !complete, "the hint is drawn exactly while incomplete")
        }
    }

    func testAFailedSendPutsTheErrorBoxDirectlyAboveSendReview() throws {
        let f = screen(ReviewSamples.failed).frames
        let error = try XCTUnwrap(f[FitAnchorID.reviewError])
        let send = try XCTUnwrap(f[FitAnchorID.reviewSend])
        XCTAssertEqual(error.maxY, send.minY, accuracy: 1.5)
        XCTAssertEqual(error.minX, send.minX, accuracy: 0.75)
        XCTAssertEqual(error.maxX, send.maxX, accuracy: 0.75)
        XCTAssertNil(screen(ReviewSamples.answered).frames[FitAnchorID.reviewError])
        // Like the reference it shows only while the review is complete.
        var incomplete = ReviewSamples.failed
        incomplete.answers = incomplete.answers.withMetPlace(.no)
        XCTAssertFalse(incomplete.errorShown)
        XCTAssertNil(screen(incomplete).frames[FitAnchorID.reviewError])
    }

    // MARK: no exit, and the tab bar

    func testSearchLikesAndInstantAreLockedAndSettingsIsOpen() {
        XCTAssertEqual(reviewLockedTabs, [.search, .likes, .instant])
        XCTAssertFalse(reviewLockedTabs.contains(.settings))
        XCTAssertEqual(ReviewCopy.tabBarHint, "Search reopens after your review and your Show-up Rate.")
        XCTAssertNotNil(screen(ReviewSamples.empty).frames[FitAnchorID.tabBar])
    }

    func testTheHeaderHoldsNoControlSoThereIsNoWayBackAndNoClose() throws {
        let s = screen(ReviewSamples.empty)
        let hero = try XCTUnwrap(s.frames[FitAnchorID.reviewHero])
        XCTAssertTrue(s.taps.allSatisfy { $0.frame.minY >= hero.minY - 0.5 }, "no touch area above the hero: nothing in the header")
        XCTAssertFalse(AppHeader(title: "x").titleIsHeading, "the heading trait is opt-in: no other screen's header changes")
    }

    func testEveryControlIsAtLeast44By44() {
        for ui in [ReviewSamples.empty, ReviewSamples.tallest, ReviewSamples.answered] {
            for tap in screen(ui).taps { XCTAssertGreaterThanOrEqual(min(tap.frame.width, tap.frame.height), 43.5, "\(tap.frame)") }
        }
    }

    // MARK: hit areas

    func testTheFollowUpInputsAreTheWholeVisibleBoxAtLeast44High() throws {
        let s = screen(ReviewSamples.tallest)
        for id in [FitAnchorID.reviewPlaceInput, FitAnchorID.reviewTimeInput] {
            let box = try XCTUnwrap(s.frames[id])
            XCTAssertGreaterThanOrEqual(box.height, 44, id)
            let tap = try XCTUnwrap(s.taps.first { abs($0.frame.minX - box.minX) < 1 && abs($0.frame.minY - box.minY) < 1 }, id)
            XCTAssertEqual(tap.frame.width, box.width, accuracy: 1, "\(id): the touch area is the whole box, padding and border included")
            XCTAssertEqual(tap.frame.height, box.height, accuracy: 1, id)
        }
        let time = try XCTUnwrap(s.frames[FitAnchorID.reviewTimeInput])
        XCTAssertGreaterThanOrEqual(time.width, 140)
    }

    // MARK: the slots

    func testAGivenSlotRendersUnderItsQuestionAndANilSlotIsAbsent() throws {
        let base = screen(ReviewSamples.empty).frames
        let slotHeight: CGFloat = 60
        let slotted = shot(ScreenRating(ui: ReviewSamples.empty, name: "Leonie", place: "Cafe Krone", time: "19:00",
                                        youFollowUp: AnyView(Color.clear.frame(height: slotHeight)))
            .environment(\.reviewEntranceInstant, true)).frames
        let selfBase = try XCTUnwrap(base[FitAnchorID.reviewSegmentSelf])
        let selfSlotted = try XCTUnwrap(slotted[FitAnchorID.reviewSegmentSelf])
        XCTAssertEqual(selfSlotted.minY, selfBase.minY, accuracy: 0.5, "the question does not move")
        let partnerBase = try XCTUnwrap(base[FitAnchorID.reviewSegmentPartner])
        let partnerSlotted = try XCTUnwrap(slotted[FitAnchorID.reviewSegmentPartner])
        XCTAssertEqual(partnerSlotted.minY - partnerBase.minY, slotHeight + 10, accuracy: 0.75, "the slot opens at 10 and pushes what is below")
        // The match's slot is its own: with only the first given, the match's question stays 0 under its card.
        let both = shot(ScreenRating(ui: ReviewSamples.empty, name: "Leonie", place: "Cafe Krone", time: "19:00",
                                     partnerFollowUp: AnyView(Color.clear.frame(height: slotHeight)))
            .environment(\.reviewEntranceInstant, true)).frames
        let selfOnly = try XCTUnwrap(both[FitAnchorID.reviewSegmentSelf])
        XCTAssertEqual(selfOnly.minY, selfBase.minY, accuracy: 0.5)
        let next = try XCTUnwrap(both[FitAnchorID.reviewNext])
        let nextBase = try XCTUnwrap(base[FitAnchorID.reviewNext])
        XCTAssertEqual(next.minY - nextBase.minY, slotHeight + 10, accuracy: 0.75)
    }

    func testAHeroPayloadReplacesThisTicketsHero() throws {
        let base = try XCTUnwrap(screen(ReviewSamples.empty).frames[FitAnchorID.reviewHero])
        let replaced = shot(ScreenRating(ui: ReviewSamples.empty, name: "Leonie", place: "Cafe Krone", time: "19:00",
                                         hero: AnyView(Color.clear.frame(height: 40)))
            .environment(\.reviewEntranceInstant, true)).frames
        let hero = try XCTUnwrap(replaced[FitAnchorID.reviewHero])
        XCTAssertEqual(hero.height, 40, accuracy: 0.5)
        XCTAssertGreaterThan(base.height, 150, "the default hero is the badge, the headline and the sub")
    }

    // MARK: the time wheel answers only on Done

    private let wheelSubject = ReviewSubject(dateId: "d1", accountId: "a", name: "Leonie", place: "Cafe Krone", time: "19:00",
                                             endReason: "met")

    /// Everything answered but the time: place No with text, time No, vibe row 1.
    private func modelWaitingForATime() -> ReviewModel {
        let m = ReviewModel(store: FakeReviewStore())
        m.load(wheelSubject)
        m.selfAttendance(.onTime)
        m.partnerAttendance(.onTime)
        m.metPlace(.no)
        m.placeText("Bar Zentral")
        m.metTime(.no)
        m.vibe(0)
        return m
    }

    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        return calendar
    }

    func testOpeningAndCancellingTheTimeWheelLeavesTheTimeEmptyAndSendOff() {
        let m = modelWaitingForATime()
        XCTAssertEqual(m.ui.answers.timeText, "")
        XCTAssertFalse(m.ui.complete)
        // Opening: the wheel holds a draft that starts on now; nothing is reported.
        var reported: [String] = []
        var draft = TimeWheelDraft(value: m.ui.answers.timeText, now: Date(timeIntervalSince1970: 1_796_234_400), calendar: utc)
        // The wheel is turned, then Cancel (and a swipe-down is the same): nothing is reported.
        draft.picked = pickerDate(for: "21:15", now: draft.picked, calendar: utc)
        draft.commit(.cancel, calendar: utc) { reported.append($0) }
        XCTAssertEqual(reported, [])
        XCTAssertNil(draft.result(.cancel, calendar: utc))
        XCTAssertEqual(m.ui.answers.timeText, "")
        XCTAssertFalse(m.ui.complete, "Send review stays off: nobody chose a time")
        XCTAssertFalse(m.ui.sendEnabled)
    }

    func testDoneCommitsThePickedValueZeroPaddedTwentyFourHour() {
        let m = modelWaitingForATime()
        var draft = TimeWheelDraft(value: "", now: Date(timeIntervalSince1970: 1_796_234_400), calendar: utc)
        XCTAssertEqual(draft.result(.done, calendar: utc), "18:00", "the wheel starts on now, and only Done turns that into an answer")
        draft.picked = pickerDate(for: "07:05", now: draft.picked, calendar: utc)
        draft.commit(.done, calendar: utc) { m.timeText($0) }
        XCTAssertEqual(m.ui.answers.timeText, "07:05")
        XCTAssertTrue(m.ui.complete)
        XCTAssertTrue(m.ui.sendEnabled)
        // A time already answered starts the wheel on it.
        let again = TimeWheelDraft(value: "19:30", now: Date(timeIntervalSince1970: 1_796_234_400), calendar: utc)
        XCTAssertEqual(again.result(.done, calendar: utc), "19:30")
    }

    // MARK: the route's identity is the date alone

    func testAChangedTicketForTheSameDateIsTheSameRouteSoTheViewIsNotRecreated() {
        let first = ReviewTicket(dateId: "d1", name: "Leonie", place: nil, meetAt: nil, endReason: "met", referrer: nil)
        let later = ReviewTicket(dateId: "d1", name: "Leonie", place: "Bar Centrale", meetAt: "2026-12-02T18:00:00Z",
                                 endReason: "met", referrer: "date_screen")
        XCTAssertEqual(AppRoute.review(first), AppRoute.review(later))
        XCTAssertEqual(AppRoute.review(first).hashValue, AppRoute.review(later).hashValue)
        XCTAssertEqual(Set([AppRoute.review(first), AppRoute.review(later)]).count, 1)
        // Another date is another route.
        let other = ReviewTicket(dateId: "d2", name: "Leonie", place: nil, meetAt: nil, endReason: "met", referrer: nil)
        XCTAssertNotEqual(AppRoute.review(first), AppRoute.review(other))
        // The new values still reach the model, which keeps what was typed and reports `screen_viewed` once.
        let analytics = RecordingAnalytics()
        let m = ReviewModel(store: FakeReviewStore(), analytics: analytics)
        let utc = TimeZone(identifier: "UTC") ?? .current
        m.load(reviewSubjectOf(first, account: 1, zone: utc, is24h: true))
        m.onShown(referrer: nil)
        m.selfAttendance(.onTime)
        m.load(reviewSubjectOf(later, account: 1, zone: utc, is24h: true))
        m.onShown(referrer: nil)
        XCTAssertEqual(m.ui.subject?.place, "Bar Centrale")
        XCTAssertEqual(m.ui.answers.selfAttendance, .onTime)
        XCTAssertEqual(analytics.of("screen_viewed").count, 1)
    }

    // MARK: the pure helpers the entrance and the time rely on

    func testTheEntranceConstantsAreTheReferencesAndTheRiseIsSixPoints() {
        XCTAssertEqual(Motion.mismatchIn, 0.22, accuracy: 0.0001)
        XCTAssertEqual(Motion.mismatchInWhy, 0.2, accuracy: 0.0001)
        XCTAssertEqual(Motion.reveal, 0.2, accuracy: 0.0001, "the chevron turns over 200 ms")
        XCTAssertEqual(Motion.tint, 0.16, accuracy: 0.0001, "segment and charm: 160 ms")
        XCTAssertEqual(Motion.fast, 0.18, accuracy: 0.0001, "vibe tile border: 180 ms")
    }
}
