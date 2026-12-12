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
}
