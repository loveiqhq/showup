// MeetClockTests.swift
// ShowUp · Date 09: the meet time in the device's 12 / 24 h clock, in the viewer's zone (SHOWUP-200, R9). Android's
// `MeetClockTest.kt`, case for case, plus the iOS-only `deviceUses24h`.

import XCTest
@testable import ShowUpWelcome

final class MeetClockTests: XCTestCase {
    private let utc = TimeZone(identifier: "UTC")!

    private func at(_ hour: Int, _ minute: Int, _ zone: TimeZone? = nil) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone ?? utc
        return calendar.date(from: DateComponents(year: 2026, month: 11, day: 28, hour: hour, minute: minute))!
    }

    func test1900Reads1900In24HAnd700PMIn12H() {
        XCTAssertEqual(meetClock(at(19, 0), timeZone: utc, is24h: true), "19:00")
        XCTAssertEqual(meetClock(at(19, 0), timeZone: utc, is24h: false), "7:00 PM")
    }

    func testJustAfterMidnight() {
        XCTAssertEqual(meetClock(at(0, 5), timeZone: utc, is24h: true), "00:05")
        XCTAssertEqual(meetClock(at(0, 5), timeZone: utc, is24h: false), "12:05 AM")
    }

    func testNoon() {
        XCTAssertEqual(meetClock(at(12, 0), timeZone: utc, is24h: true), "12:00")
        XCTAssertEqual(meetClock(at(12, 0), timeZone: utc, is24h: false), "12:00 PM")
    }

    func testAZoneOtherThanUTCIsHonoured() {
        let berlin = TimeZone(identifier: "Europe/Berlin")!
        let newYork = TimeZone(identifier: "America/New_York")!
        let instant = at(19, 0, berlin)
        XCTAssertEqual(meetClock(instant, timeZone: berlin, is24h: true), "19:00")
        XCTAssertEqual(meetClock(instant, timeZone: newYork, is24h: true), "13:00")
        XCTAssertEqual(meetClock(instant, timeZone: newYork, is24h: false), "1:00 PM")
    }

    /// The copy is English: a German device would write "nachm." around an English sentence if the clock followed the
    /// device's locale. The formatter pins its own, so the answer does not depend on `Locale.current` (which a test
    /// cannot change); `deviceUses24h` is where the device's setting comes in.
    func testAMAndPMStayEnglishWhateverTheDevicesLocale() {
        XCTAssertEqual(meetClock(at(19, 0), timeZone: utc, is24h: false), "7:00 PM")
        XCTAssertEqual(meetClock(at(7, 0), timeZone: utc, is24h: false), "7:00 AM")
        XCTAssertEqual(meetClock(at(19, 0), timeZone: utc, is24h: true), "19:00", "digits stay Western too")
    }

    func testDeviceUses24hIsTrueForGermanAndFalseForUSEnglish() {
        XCTAssertTrue(deviceUses24h(locale: Locale(identifier: "de_DE")))
        XCTAssertFalse(deviceUses24h(locale: Locale(identifier: "en_US")))
    }

    /// zh_Hant writes its 12 h clock with a `B` day period ("Bh時"), which has no `a` in it: the hour field `h` says 12 h.
    func testDeviceUses24hReadsTheHourFieldSoADayPeriodWrittenWithBIsStill12h() {
        XCTAssertFalse(deviceUses24h(locale: Locale(identifier: "zh_Hant")))
    }
}
