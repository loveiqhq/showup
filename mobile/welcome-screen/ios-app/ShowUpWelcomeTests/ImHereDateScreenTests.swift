// ImHereDateScreenTests.swift
// ShowUp · the Date screen on I'm here (SHOWUP-211): the footer slot swapped on the viewer's own I'm here, never by Y
// (R15), and the other person's card N in the hoisted slot -- above the time card, `I’m here` over `Scan {name}’s
// code` until you are here too, then `Open chat`, and gone for the session once cleared. Android's `DateScreenTest.kt`,
// its I'm here cases.

import SwiftUI
import XCTest
@testable import ShowUpWelcome

@MainActor
final class ImHereDateScreenTests: XCTestCase {
    private let barId = "test:im-here-bar"
    private let statusId = "test:status-bar"
    private var partnerAt: Date { DateSamples.bNow.addingTimeInterval(-120) }

    private func date(you: Bool = false, partner: Bool = false) -> ActiveDate {
        var d = DateSamples.date
        d.imHere = hereAt(d.meetAt, you: you, partnerAt: partner ? partnerAt : nil)
        return d
    }

    /// The Date screen with a stand-in for each footer bar, so the test reads which the slot draws.
    private func screen(_ date: ActiveDate, seenAt: Date? = nil) -> ImHereShot {
        var ui = DateUi(date: date, now: DateSamples.bNow, loading: false)
        ui.arrivalSeenAt = seenAt
        let bar = barId
        let status = statusId
        return imHereShot(DateScreen(ui: ui, zone: DateSamples.zone,
                                     imHereBar: { AnyView(Color.clear.frame(height: 60).fitAnchor(bar)) },
                                     statusBar: { AnyView(Color.clear.frame(height: 60).fitAnchor(status)) }))
    }

    func testTheFooterIsTheImHereBarUntilYourOwnImHereThenTheStatusBar() {
        let none = screen(date())
        XCTAssertTrue(none.has(barId))
        XCTAssertFalse(none.has(statusId))
        let you = screen(date(you: true))
        XCTAssertFalse(you.has(barId))
        XCTAssertTrue(you.has(statusId))
        let both = screen(date(you: true, partner: true))
        XCTAssertTrue(both.has(statusId), "M is the same slot")
        XCTAssertFalse(both.has(barId))
    }

    func testNIsHoistedAboveTheTimeCardWithImHereOverScanWhileYouAreNotHere() throws {
        let shot = screen(date(partner: true))
        let card = try XCTUnwrap(shot.frames["date:arrival-card"], "N in the hoisted slot")
        let time = try XCTUnwrap(shot.frames["date:time-card"])
        XCTAssertLessThan(card.maxY, time.minY, "above the time card")
        let tap = try XCTUnwrap(shot.frames[FitAnchorID.imHereCardTap])
        let scan = try XCTUnwrap(shot.frames[FitAnchorID.imHereCardScan])
        XCTAssertEqual(scan.minY - tap.maxY, 8, accuracy: 0.5, "I'm here over Scan, 8 apart")
        XCTAssertGreaterThanOrEqual(tap.height, 47.5)
        XCTAssertGreaterThanOrEqual(scan.height, 45.5)
        XCTAssertFalse(shot.has("date:coordinate"), "one card in the slot")
    }

    func testOnceYouAreHereTooNsButtonsGiveWayToOpenChat() throws {
        let shot = screen(date(you: true, partner: true))
        XCTAssertNotNil(shot.frames["date:arrival-card"])
        XCTAssertFalse(shot.has(FitAnchorID.imHereCardTap))
        XCTAssertFalse(shot.has(FitAnchorID.imHereCardScan))
    }

    func testACardClearedThisSessionIsNotDrawnTheCoordinateCardIsBack() {
        let shot = screen(date(partner: true), seenAt: partnerAt)
        XCTAssertFalse(shot.has("date:arrival-card"))
        XCTAssertTrue(shot.has("date:coordinate"))
    }

    func testTheFooterStaysPinnedUntilItAndTheTabBarPassSeventyPercentOfTheScreen() {
        // Android's evidence phone, 375 x 667 at 200 %: A and the TabBar take 66 % and stay on the TabBar (the ticket's
        // "the footer grows and the scroll above absorbs it"); past 70 % the bar ends the scroll instead.
        XCTAssertEqual(footerMaxShare, 0.7)
        XCTAssertFalse(dateBarInFlow(bar: 347.5, tab: 79.5, frame: 647))
        XCTAssertTrue(dateBarInFlow(bar: 400, tab: 80, frame: 647))
        XCTAssertFalse(dateBarInFlow(bar: 400, tab: 80, frame: 0), "nothing measured yet")
    }

    func testNsCopyIsTheTickets() {
        XCTAssertEqual(ImHereCopy.cardPill.uppercased(), "IS HERE")
        XCTAssertEqual(ImHereCopy.cardTimeText("18:58"), "is here · 18:58")
        XCTAssertEqual(ImHereCopy.named(ImHereCopy.cardBody, "Leonie"), "Leonie is here at your meeting point.")
        XCTAssertEqual(ImHereCopy.openChat, "Open chat")
    }

    // MARK: - Date 01 update (SHOWUP-212): the pill, the link and its quiet line, the call-off card
    //
    // Android's `DateScreenTest` cases, laid out as the screen lays them: the anchors say what is drawn. The pill's hide
    // at meet - 0:45 is `changePillShown`'s rule (`DateRulesTests`): by then the chat is open and A is no longer showing.

    private func updated(allowed: Bool = false, gone: CancelLinkGone? = nil, callOff: CallOff? = nil) -> ActiveDate {
        var d = DateSamples.date
        d.endsEnabled = true
        d.changeAllowed = allowed
        d.cancelLinkGone = gone
        d.callOff = callOff
        return d
    }

    private func updatedScreen(_ date: ActiveDate, now: Date) -> ImHereShot {
        imHereShot(DateScreen(ui: DateUi(date: date, now: now, loading: false), zone: DateSamples.zone))
    }

    /// Walks the accessibility tree SwiftUI publishes for `root`, as VoiceOver does, to the element labelled `label`.
    private func accessibilityElement(labelled label: String, in root: NSObject, depth: Int = 0) -> NSObject? {
        if depth > 40 { return nil }
        if root.accessibilityLabel == label { return root }
        var children: [NSObject] = (root.accessibilityElements ?? []).compactMap { $0 as? NSObject }
        if let view = root as? UIView { children += view.subviews }
        let count = root.accessibilityElementCount()
        if count != NSNotFound && count > 0 {
            children += (0..<count).compactMap { root.accessibilityElement(at: $0) as? NSObject }
        }
        for child in children {
            if let found = accessibilityElement(labelled: label, in: child, depth: depth + 1) { return found }
        }
        return nil
    }

    /// Activating `Cancel my date` calls `onCancel` once (SHOWUP-214 wires the sheet to it; the component fires already).
    /// Android's `DateScreenTest`.
    func testTappingCancelMyDateCallsOnCancelExactlyOnce() throws {
        var calls = 0
        let screen = DateScreen(ui: DateUi(date: updated(), now: DateSamples.aNow, loading: false), zone: DateSamples.zone,
                                onCancel: { calls += 1 })
        let controller = UIHostingController(rootView: screen)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = controller
        window.isHidden = false
        window.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        let link = try XCTUnwrap(accessibilityElement(labelled: DateCopy.cancelDate, in: controller.view), "the link")
        XCTAssertTrue(link.accessibilityActivate())
        window.isHidden = true
        window.rootViewController = nil
        XCTAssertEqual(calls, 1)
    }

    /// The element VoiceOver reaches for `label` in `screen`, with the window kept alive for the caller's closure.
    private func withElement(labelled label: String, in screen: DateScreen, _ body: (NSObject) throws -> Void) throws {
        let controller = UIHostingController(rootView: screen)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = controller
        window.isHidden = false
        window.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        defer { window.isHidden = true; window.rootViewController = nil }
        let element = try XCTUnwrap(accessibilityElement(labelled: label, in: controller.view), label)
        try body(element)
    }

    /// With no `onCancel` (until SHOWUP-214) the link is drawn the same but VoiceOver hears it as not enabled; with one it
    /// is enabled. Android's twin asserts the node's disabled semantics.
    func testCancelMyDateIsNotEnabledWithoutACallbackAndEnabledWithOne() throws {
        let ui = DateUi(date: updated(), now: DateSamples.aNow, loading: false)
        try withElement(labelled: DateCopy.cancelDate, in: DateScreen(ui: ui, zone: DateSamples.zone, onCancel: nil)) {
            XCTAssertTrue($0.accessibilityTraits.contains(.notEnabled), "no callback: not enabled for VoiceOver")
        }
        try withElement(labelled: DateCopy.cancelDate, in: DateScreen(ui: ui, zone: DateSamples.zone, onCancel: {})) {
            XCTAssertFalse($0.accessibilityTraits.contains(.notEnabled), "a callback: enabled")
        }
    }

    /// The call-off card's two pills, as above (SHOWUP-215): not enabled with nil, each firing its own callback once.
    func testCallOffPillsAreNotEnabledWithoutCallbacksAndFireOnceWithThem() throws {
        let off = CallOff(sentAt: DateSamples.bNow.addingTimeInterval(-3 * 60), deadline: DateSamples.meet)
        let ui = DateUi(date: updated(callOff: off), now: DateSamples.bNow, loading: false)
        for label in [DateCopy.keepTheDate, DateCopy.agreeCallOff] {
            try withElement(labelled: label, in: DateScreen(ui: ui, zone: DateSamples.zone)) {
                XCTAssertTrue($0.accessibilityTraits.contains(.notEnabled), "\(label): no callback, not enabled")
            }
        }
        var keep = 0, agree = 0
        let live = DateScreen(ui: ui, zone: DateSamples.zone, onKeepDate: { keep += 1 }, onAgreeCallOff: { agree += 1 })
        try withElement(labelled: DateCopy.keepTheDate, in: live) {
            XCTAssertFalse($0.accessibilityTraits.contains(.notEnabled))
            XCTAssertTrue($0.accessibilityActivate())
        }
        try withElement(labelled: DateCopy.agreeCallOff, in: live) {
            XCTAssertFalse($0.accessibilityTraits.contains(.notEnabled))
            XCTAssertTrue($0.accessibilityActivate())
        }
        XCTAssertEqual(keep, 1)
        XCTAssertEqual(agree, 1)
    }

    func testThePillIsFullWidthAndFortyEightHighWhileTheServerAllowsIt() throws {
        let shot = updatedScreen(updated(allowed: true), now: DateSamples.aNow)
        let pill = try XCTUnwrap(shot.frames["date:change-pill"], "the pill")
        let card = try XCTUnwrap(shot.frames["date:coordinate"])
        XCTAssertEqual(pill.height, 48, accuracy: 0.5)
        XCTAssertEqual(pill.width, card.width - 2 * 19.5, accuracy: 0.75, "the card's padding and its border either side")
    }

    func testNoPillWhenTheServerSaysNoOrInB() {
        XCTAssertFalse(updatedScreen(updated(allowed: false), now: DateSamples.aNow).has("date:change-pill"))
        XCTAssertFalse(updatedScreen(updated(allowed: true), now: DateSamples.bNow).has("date:change-pill"),
                       "B: the chat's chip does the job")
    }

    func testTheLinkIsTheLastItemAndAGoneLinkIsTheQuietLineInItsPlace() throws {
        let link = updatedScreen(updated(), now: DateSamples.aNow)
        let works = try XCTUnwrap(link.frames["date:works"])
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(link.frames["date:cancel"]).minY, works.maxY)
        let quiet = updatedScreen(updated(gone: .suggestedTime), now: DateSamples.aNow)
        let line = try XCTUnwrap(quiet.frames["date:cancel"], "the quiet line takes the link's place")
        XCTAssertLessThanOrEqual(line.width, 320.5, "max-width 320 including the padding")
    }

    /// THE EMPTY-SLOT TRAP: a slot that is present and draws nothing is still a child of the 8-spaced column. The link adds
    /// exactly its own height and one 8; if the empty slot were a child too, the difference would be one 8 short.
    func testAnEmptyCancelSlotAddsNothingToTheColumn() throws {
        var off = updated()
        off.endsEnabled = false
        let withLink = updatedScreen(updated(), now: DateSamples.aNow)
        let without = updatedScreen(off, now: DateSamples.aNow)
        XCTAssertNil(without.frames["date:cancel"])
        let link = try XCTUnwrap(withLink.frames["date:cancel"])
        let grown = try XCTUnwrap(withLink.frames["date:content"]).height - (try XCTUnwrap(without.frames["date:content"])).height
        XCTAssertEqual(grown, link.height + 8, accuracy: 0.75)
    }

    func testNothingAtTheEndOnceYourOwnImHereIsStored() {
        var d = updated(gone: .cantMakeIt)
        d.imHere = hereAt(d.meetAt, you: true)
        XCTAssertFalse(updatedScreen(d, now: DateSamples.bNow).has("date:cancel"))
    }

    func testTheCallOffCardIsInTheHoistedSlotAboveTimeAndPlaceWithTwoFortyEightPills() throws {
        let off = CallOff(sentAt: DateSamples.bNow.addingTimeInterval(-3 * 60), deadline: DateSamples.meet)
        let shot = updatedScreen(updated(callOff: off), now: DateSamples.bNow)
        let card = try XCTUnwrap(shot.frames["date:coordinate"])
        let time = try XCTUnwrap(shot.frames["date:time-card"])
        XCTAssertLessThan(card.maxY, time.minY, "hoisted above time + place")
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(shot.frames["date:calloff-keep"]).height, 47.5)
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(shot.frames["date:calloff-agree"]).height, 47.5)
    }
}
