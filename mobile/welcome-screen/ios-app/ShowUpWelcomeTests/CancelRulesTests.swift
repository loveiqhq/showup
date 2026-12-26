// CancelRulesTests.swift
// ShowUp · Date 07's plain rules: the message's 20 to 300, the counter, the tile and chat gates, the link, the pill and
// where an ended cancel lands (SHOWUP-214). Android's `CancelRulesTest.kt`.

import XCTest
@testable import ShowUpWelcome

final class CancelRulesTests: XCTestCase {
    private let berlin = TimeZone(identifier: "Europe/Berlin")!
    private let meet = Date(timeIntervalSince1970: 1_795_024_800)

    private func date(checkedIn: Bool = false, endsEnabled: Bool = true, chatOpen: Bool = false, timeChange: Bool = true,
                      place: DatePlace? = DatePlace(name: "Cafe Krone", address: nil)) -> ActiveDate {
        var d = DateSamples.date
        d.meetAt = meet
        d.unlockAt = meet.addingTimeInterval(-90 * 60)
        d.coordinateOpen = chatOpen
        d.place = place
        d = ImHereSamples.here(d, checkedIn ? .you : ImHereState.none)
        d.endsEnabled = endsEnabled
        d.changeAllowed = timeChange
        return d
    }

    // MARK: the message

    func testTwentyTrimmedCharactersEnableTheButton() {
        XCTAssertFalse(canCancelWith(String(repeating: "a", count: 19)))
        XCTAssertTrue(canCancelWith(String(repeating: "a", count: 20)))
        XCTAssertFalse(canCancelWith(String(repeating: "a", count: 19) + "   \n "))
        XCTAssertTrue(canCancelWith("   " + String(repeating: "a", count: 20) + "  "))
    }

    func testTheCounterCountsRawUtf16UnitsAndTurnsAtTwoHundredEighty() {
        XCTAssertEqual(cancelNoteCount("ab "), 3)
        XCTAssertEqual(cancelNoteCount("\u{1F600}"), 2)
        XCTAssertFalse(cancelCounterDanger(String(repeating: "a", count: 279)))
        XCTAssertTrue(cancelCounterDanger(String(repeating: "a", count: 280)))
    }

    func testACapCutsAtThreeHundredUnitsWithoutSplittingACharacter() {
        XCTAssertEqual(cappedNote(String(repeating: "a", count: 300)).utf16.count, 300)
        XCTAssertEqual(cappedNote(String(repeating: "a", count: 301)).utf16.count, 300)
        let pair = cappedNote(String(repeating: "a", count: 299) + "\u{1F600}")
        XCTAssertEqual(pair.utf16.count, 299)
        XCTAssertEqual(cappedNote("short"), "short")
    }

    // MARK: the sheet's parts

    func testTheTileFollowsTheDateScreensPillAndClosesFromMeetMinus45() {
        let d = date()
        XCTAssertTrue(cancelTimeTileShown(d, now: meet.addingTimeInterval(-46 * 60)))
        XCTAssertFalse(cancelTimeTileShown(d, now: meet.addingTimeInterval(-45 * 60)))
        XCTAssertFalse(cancelTimeTileShown(date(timeChange: false), now: meet.addingTimeInterval(-3600)))
        XCTAssertEqual(cancelTimeTileShown(d, now: meet.addingTimeInterval(-3600)),
                       timeChangePossible(d, now: meet.addingTimeInterval(-3600)))
    }

    func testTheChatFollowsTheClockAndNotAnythingElse() {
        XCTAssertFalse(cancelChatOpen(date(chatOpen: false), now: meet.addingTimeInterval(-3 * 3600)))
        XCTAssertTrue(cancelChatOpen(date(chatOpen: true), now: meet.addingTimeInterval(-80 * 60)))
    }

    func testTheSolutionBoxNeedsTheTileOrTheChat() {
        XCTAssertTrue(cancelSolutionShown(timeTile: true, chatOpen: false))
        XCTAssertTrue(cancelSolutionShown(timeTile: false, chatOpen: true))
        XCTAssertFalse(cancelSolutionShown(timeTile: false, chatOpen: false))
    }

    // MARK: the link

    func testTheLinkShowsUntilYourOwnImHereAndNotWhileTheEndsAreOff() {
        XCTAssertTrue(cancelLinkShown(date()))
        XCTAssertFalse(cancelLinkShown(date(checkedIn: true)))
        XCTAssertFalse(cancelLinkShown(date(endsEnabled: false)))
    }

    func testTheOtherPersonsImHereDoesNotHideTheLink() {
        var d = date()
        d.imHere = hereAt(d.meetAt, partnerAt: meet.addingTimeInterval(-600))
        XCTAssertTrue(cancelLinkShown(d))
    }

    func testThePillReadsTonightForAnEveningDateToday() {
        XCTAssertEqual(guardPill(date(), zone: berlin), "Tonight · 19:00 · Cafe Krone")
        XCTAssertEqual(guardPill(date(place: nil), zone: berlin), "Tonight · 19:00")
    }

    func testThePillReadsTodayBefore17AndTomorrowForADateTomorrow() {
        var morning = date()
        morning.meetAt = meet.addingTimeInterval(-9 * 3600) // 10:00
        XCTAssertEqual(guardPill(morning, zone: berlin), "Today · 10:00 · Cafe Krone")
        var fiveSharp = date()
        fiveSharp.meetAt = meet.addingTimeInterval(-2 * 3600) // 17:00, the first "Tonight"
        XCTAssertEqual(guardPill(fiveSharp, zone: berlin), "Tonight · 17:00 · Cafe Krone")
        var tomorrow = date()
        tomorrow.meetDay = "tomorrow"
        XCTAssertEqual(guardPill(tomorrow, zone: berlin), "Tomorrow · 19:00 · Cafe Krone")
    }

    // MARK: where a cancel lands

    func testWhereAnEndRoutes() {
        func outcome(_ reason: OutcomeReason, byYou: Bool) -> EndedOutcome {
            EndedOutcome(dateId: "d1", name: "Leonie", endedByYou: byYou, reason: reason)
        }
        // An end in the chat is retired (SHOWUP-215): an old one only lands. Date 11's two ends have their own screens.
        XCTAssertEqual(endedRoute(outcome(.chat, byYou: false)), .land)
        XCTAssertEqual(endedRoute(outcome(.chat, byYou: true)), .land)
        XCTAssertEqual(endedRoute(outcome(.calledOff, byYou: false)), .calledOff)
        XCTAssertEqual(endedRoute(outcome(.calledOff, byYou: true)), .calledOff)
        XCTAssertEqual(endedRoute(outcome(.cancelled, byYou: false)), .partnerCancelled)
        XCTAssertEqual(endedRoute(outcome(.cancelled, byYou: true)), .cancelledByYou)
        for reason in [OutcomeReason.met, .partnerNoShow, .uncomfortable] {
            XCTAssertEqual(endedRoute(outcome(reason, byYou: false)), .land)
            XCTAssertEqual(endedRoute(outcome(reason, byYou: true)), .land)
        }
    }

    func testTheOutcomeScreenIdIsFBeforeGOrHAndDate02sOtherwise() {
        func outcome(_ reason: OutcomeReason, byYou: Bool) -> EndedOutcome {
            EndedOutcome(dateId: "d1", name: "Leonie", endedByYou: byYou, reason: reason)
        }
        XCTAssertEqual(outcomeScreen(outcome(.cancelled, byYou: true))?.rawValue, "date_cancelled_by_you")
        XCTAssertEqual(outcomeScreen(outcome(.cancelled, byYou: false))?.rawValue, "date_partner_cancelled")
        XCTAssertEqual(outcomeScreen(outcome(.calledOff, byYou: true))?.rawValue, "date_called_off")
        var expired = outcome(.cancelled, byYou: true)
        expired.cancelEntry = .calloffExpired
        expired.meetAt = Date(timeIntervalSince1970: 1_793_728_800)
        XCTAssertEqual(outcomeScreen(expired)?.rawValue, "date_calloff_expired")
        XCTAssertNil(outcomeScreen(outcome(.chat, byYou: false)))
        XCTAssertNil(outcomeScreen(outcome(.met, byYou: false)))
        XCTAssertEqual(endedRoute(expired), .callOffExpired)
    }

    func testACancelByTheOtherPersonIsGOrHAndNothingElseIs() {
        func outcome(_ reason: OutcomeReason, byYou: Bool) -> EndedOutcome {
            EndedOutcome(dateId: "d1", name: "Leonie", endedByYou: byYou, reason: reason)
        }
        XCTAssertTrue(cancelledOnYou(outcome(.cancelled, byYou: false)))
        XCTAssertFalse(cancelledOnYou(outcome(.cancelled, byYou: true)))
        XCTAssertFalse(cancelledOnYou(outcome(.chat, byYou: false)))
    }

    func testTheSheetsPickerEntryIsCancelSheetOnTheWire() {
        XCTAssertEqual(ChangeEntry.cancelSheet.rawValue, "cancel_sheet")
    }
}
