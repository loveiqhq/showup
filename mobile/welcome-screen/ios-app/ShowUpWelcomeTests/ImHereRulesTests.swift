// ImHereRulesTests.swift
// ShowUp · I'm here's numbers, the window, the clock label, the footer and the registry sets (SHOWUP-211). Android's
// `ImHereRulesTest.kt`, case for case.
//
// The registry sets are read from `design_handoff_showup/tracking/enums.json` (1.4.45), so a value added or retired
// there fails here rather than in a dashboard.

import XCTest
@testable import ShowUpWelcome

final class ImHereRulesTests: XCTestCase {
    /// 2026-12-08T18:00:00Z: 19:00 in Berlin.
    private let meet = Date(timeIntervalSince1970: 1_796_752_800)

    private func berlin() throws -> TimeZone { try XCTUnwrap(TimeZone(identifier: "Europe/Berlin")) }

    /// `meet` moved by `seconds`.
    private func at(_ seconds: TimeInterval) -> Date { meet.addingTimeInterval(seconds) }

    func testTheNumbersAreTheTickets() {
        XCTAssertEqual(opensMinutesBefore, 10)
        XCTAssertEqual(closesMinutesAfter, 30)
        XCTAssertEqual(reachMetres, 50)
        XCTAssertEqual(clientClockToleranceMs, 60_000)
        XCTAssertEqual(imHereRefreshMs, 5_000)
        XCTAssertEqual(locationFixTimeoutMs, 10_000)
        XCTAssertEqual(maxFixAge, 30)
        XCTAssertEqual(maxCodeLength, 4096)
    }

    func testTheWindowIsMeetMinus10ToMeetPlus30BothEdgesInclusive() {
        let opens = opensAt(meet)
        let closes = closesAt(meet)
        XCTAssertEqual(opens, at(-10 * 60))
        XCTAssertEqual(closes, at(30 * 60))
        // 18:49:59 / 18:50:00 / 19:30:00 / 19:30:01 on a 19:00 date (Berlin), the review's table.
        XCTAssertEqual(windowAt(opens, closes, at(-10 * 60 - 1)), .before)
        XCTAssertEqual(windowAt(opens, closes, at(-10 * 60)), .open)
        XCTAssertEqual(windowAt(opens, closes, at(30 * 60)), .open)
        XCTAssertEqual(windowAt(opens, closes, at(30 * 60 + 1)), .closed)
    }

    func testTheDateIsOverFromMeetPlus2HoursOnTheServersOwnEdge() {
        // The server's rule is `now < meet + 2 h` (imHereActive): the second before is live, the instant itself is over.
        XCTAssertFalse(dateOver(meet, now: at(2 * 3600 - 1)))
        XCTAssertTrue(dateOver(meet, now: at(2 * 3600)))
        XCTAssertTrue(dateOver(meet, now: at(2 * 3600 + 1)))
        XCTAssertFalse(dateOver(meet, now: opensAt(meet)))
    }

    func testADateWithNoBlockHasNobodyHereItsWindowFromTheMeetTime() {
        let initial = ImHere.initial(meet)
        XCTAssertEqual(initial.state, ImHereState.none)
        XCTAssertFalse(initial.met)
        XCTAssertFalse(initial.partnerHere)
        XCTAssertNil(initial.partnerHereAt)
        XCTAssertEqual(initial.opensAt, opensAt(meet))
        XCTAssertEqual(initial.closesAt, closesAt(meet))
    }

    func testTheWindowLabelIs24HourZeroPaddedInThePhonesZoneAndNoLocales() throws {
        let zone = try berlin()
        XCTAssertEqual(imHereClock(opensAt(meet), zone: zone), "18:50")
        XCTAssertEqual(imHereClock(closesAt(meet), zone: zone), "19:30")
        XCTAssertEqual(imHereClock(at(-10 * 3600 + 5 * 60), zone: zone), "09:05") // 08:05Z
        XCTAssertEqual(imHereClock(at(5 * 3600), zone: zone), "00:00") // 23:00Z
        XCTAssertEqual(ImHereCopy.barBeforeText(imHereClock(opensAt(meet), zone: zone)), "From 18:50")
        XCTAssertEqual(ImHereCopy.barLineText(opens: imHereClock(opensAt(meet), zone: zone),
                                              closes: imHereClock(closesAt(meet), zone: zone)),
                       "Tap at your meeting point — from 18:50 to 19:30.")
    }

    func testStateOnlyMovesForward() {
        XCTAssertEqual(laterState(ImHereState.none, .you), .you)
        XCTAssertEqual(laterState(.you, ImHereState.none), .you)
        XCTAssertEqual(laterState(.you, .both), .both)
        XCTAssertEqual(laterState(.both, .you), .both)
        XCTAssertEqual(laterState(.both, ImHereState.none), .both)
    }

    func testTheFooterSwapsOnTheStateNeverByPosition() {
        XCTAssertEqual(footerFor(ImHereState.none), .bar)
        XCTAssertEqual(footerFor(.you), .statusWaiting)
        XCTAssertEqual(footerFor(.both), .statusBoth)
    }

    func testMinutesVsStartAreWholeMinutesTruncatedTowardZeroNegativeBefore() {
        XCTAssertEqual(minutesVsStart(meet, at(-600)), -10)
        XCTAssertEqual(minutesVsStart(meet, at(-59)), 0)
        XCTAssertEqual(minutesVsStart(meet, at(59)), 0)
        XCTAssertEqual(minutesVsStart(meet, at(60)), 1)
        XCTAssertEqual(minutesVsStart(meet, at(30 * 60 + 30)), 30)
    }

    func testAFixOlderThan30sIsRefused30sItselfAndAStampAheadAreFresh() {
        XCTAssertTrue(isFresh(meet, now: meet))
        XCTAssertTrue(isFresh(at(-30), now: meet))
        XCTAssertFalse(isFresh(at(-30.001), now: meet))
        XCTAssertTrue(isFresh(at(5), now: meet))
    }

    func testTheQSlotIsOnePerDate() {
        XCTAssertEqual(bothHereSlot("d1"), "su.imhere.q.d1")
    }

    func testAnUnknownWireStateIsNoneAnUnknownWindowIsNoWindow() {
        XCTAssertEqual(ImHereState.fromWire("both"), .both)
        XCTAssertEqual(ImHereState.fromWire("something_new"), ImHereState.none)
        XCTAssertEqual(ImHereState.fromWire(nil), ImHereState.none)
        XCTAssertEqual(ImHereWindow.fromWire("closed"), .closed)
        XCTAssertNil(ImHereWindow.fromWire("later"))
    }

    // MARK: - the registry

    /// The values of the registry set named `name`, in order.
    private func values(_ name: String, in enums: [String: Any]) throws -> [String] {
        let sets = try XCTUnwrap(enums["sets"] as? [[String: Any]])
        let set = try XCTUnwrap(sets.first { $0["name"] as? String == name }, name)
        return try XCTUnwrap(set["values"] as? [String], name)
    }

    func testTheRegistryIs1_4_44AndTheFourSetsAreItsOwnWrapupNowhere() throws {
        let enums = try handoffJSON("tracking/enums.json")
        XCTAssertEqual(enums["registry_version"] as? String, "1.4.45")
        XCTAssertEqual(try values("arrival_entry", in: enums), ImHereEntry.allCases.map(\.wire))
        XCTAssertEqual(try values("arrival_method", in: enums), ["gps", "scan", "partner"])
        XCTAssertEqual(try values("arrival_fail_reason", in: enums), ImHereFailReason.allCases.map(\.wire))
        XCTAssertEqual(try values("arrival_code_reason", in: enums), ImHereCodeReason.allCases.map(\.wire))
        XCTAssertFalse(ImHereEntry.allCases.contains { $0.wire == "wrapup" })
    }
}
