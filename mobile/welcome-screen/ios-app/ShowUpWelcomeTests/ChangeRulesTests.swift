// ChangeRulesTests.swift
// ShowUp · Date 05's pure rules (SHOWUP-196, 220, 221): the deadline, when Change meet time shows, the chat's chips.
// Android's `ChangeRulesTest.kt`, case for case.

import XCTest
@testable import ShowUpWelcome

final class ChangeRulesTests: XCTestCase {
    private let date = ChatSamples.date
    private var meet: Date { date.meetAt }
    private var cutoff: Date { meet.addingTimeInterval(-45 * 60) }

    private func date(_ edit: (inout ActiveDate) -> Void) -> ActiveDate {
        var d = date
        edit(&d)
        return d
    }

    func testThePlaceTypesReadCafeBarAndRestaurant() {
        XCTAssertEqual([PlaceType.cafe, .bar, .restaurant].map(placeTypeLabel), ["Café", "Bar", "Restaurant"])
    }

    func testTheDeadlineIsTheBindingTimeLess45MinutesAndTheTimesAreLocal() {
        let berlin = TimeZone(identifier: "Europe/Berlin")!
        let seven = Date(timeIntervalSince1970: 1_794_938_400) // 2026-11-17T18:00:00Z, 19:00 in Berlin
        XCTAssertEqual(changeClock(seven, zone: berlin), "19:00")
        XCTAssertEqual(changeClock(changeDeadline(binding: seven), zone: berlin), "18:15")
    }

    func testTheLatestSlotIsTheLastTheServerSentAndNilWhenItSentNone() {
        XCTAssertEqual(latestSlot([meet, meet.addingTimeInterval(1800), meet.addingTimeInterval(900)]), meet.addingTimeInterval(1800))
        XCTAssertNil(latestSlot([]))
    }

    func testAChangeIsOpenWhileTheServerAllowsItAndOnlyUntilMeetMinus45ToTheSecond() {
        XCTAssertTrue(changeOpen(date, now: cutoff.addingTimeInterval(-1)))
        XCTAssertFalse(changeOpen(date, now: cutoff))
        XCTAssertFalse(changeOpen(date { $0.changeAllowed = false }, now: cutoff.addingTimeInterval(-3600)))
        XCTAssertFalse(changeOpen(nil, now: cutoff.addingTimeInterval(-3600)))
    }

    func testThePhoneNeverOpensAChangeTheServerClosedHoweverManySlotsThePayloadLists() {
        let closed = date {
            $0.changeAllowed = false
            $0.change = DateChange(slots: [meet.addingTimeInterval(900)], timeWas: nil, pending: [])
        }
        XCTAssertFalse(changeOpen(closed, now: cutoff.addingTimeInterval(-3600)))
    }

    private let all = ChatReason.allCases

    func testAllSevenChipsWhileAChangeIsPossibleInTheGridsOrder() {
        XCTAssertEqual(all.count, 7)
        XCTAssertEqual(visibleReasons(date, now: cutoff.addingTimeInterval(-1)), all)
    }

    func testChangeMeetTimeGoesAtMeetMinus45LeavingNoGapInTheOrder() {
        XCTAssertEqual(visibleReasons(date, now: cutoff), all.filter { $0 != .changeTime })
    }

    func testICantMakeItTodayGoesAtTheMeetTimeToTheSecond() {
        XCTAssertTrue(visibleReasons(date, now: meet.addingTimeInterval(-1)).contains(.cantMakeIt))
        XCTAssertEqual(visibleReasons(date, now: meet), all.filter { $0 != .changeTime && $0 != .cantMakeIt })
    }

    func testICantMakeItTodayGoesWithTheViewersOwnImHereAndStaysWithTheOtherPersons() {
        let now = meet.addingTimeInterval(-300)
        XCTAssertFalse(visibleReasons(date { $0.imHere = hereAt(meet, you: true) }, now: now).contains(.cantMakeIt))
        XCTAssertTrue(visibleReasons(date { $0.imHere = hereAt(meet, partnerAt: now) }, now: now).contains(.cantMakeIt))
    }

    func testAChipOrThePillOpensTheTimePickerWithTheEntryThatNamesWhereItWasTapped() {
        XCTAssertEqual(changePickerRoute(.changeTime, surface: .entry), AppRoute.changePicker(entry: .chatChip, answers: nil))
        XCTAssertEqual(changePickerRoute(.changeTime, surface: .dock), AppRoute.changePicker(entry: .chatChip, answers: nil))
        XCTAssertEqual(changePickerRoute(.changeTime, surface: .coordinateCard),
                       AppRoute.changePicker(entry: .coordinateTile, answers: nil))
        XCTAssertNil(changePickerRoute(.runningLate, surface: .dock))
    }

    func testSuggestAnotherCarriesTheSuggestionItAnswersFromTheThreadAndFromTheRequestCard() {
        XCTAssertEqual(counterThreadRoute("s1"), AppRoute.changePicker(entry: .counterThread, answers: "s1"))
        XCTAssertEqual(counterCardRoute("s1"), AppRoute.changePicker(entry: .counterCard, answers: "s1"))
    }
}
