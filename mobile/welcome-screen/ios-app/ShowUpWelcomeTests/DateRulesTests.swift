// DateRulesTests.swift
// ShowUp · the Date screen's rules and where a launch opens, with no UI (SHOWUP-193)
//
// Android's `DateRulesTest.kt` and `DateRoutingTest.kt`: the same cases, the same values.

import XCTest
@testable import ShowUpWelcome

final class DateRulesTests: XCTestCase {
    private let berlin = TimeZone(identifier: "Europe/Berlin")!
    private let meet = Date(timeIntervalSince1970: 1_793_728_800) // 2026-11-03T18:00:00Z, 19:00 Berlin
    private var unlock: Date { meet.addingTimeInterval(-90 * 60) } // 17:30 Berlin
    private let place = DatePlace(name: "Cafe Krone", address: "Oranienstrasse 42, Kreuzberg")

    private func unread() -> DateUnread {
        DateUnread(count: 1, reason: .runningLate, body: "Ten minutes late!", sentAt: meet.addingTimeInterval(-50 * 60))
    }

    /// `place` nil uses the sample place; `.some(nil)` is a date with none.
    private func date(place: DatePlace?? = nil, meetDay: String = "today", name: String = "Leonie") -> ActiveDate {
        ActiveDate(id: "d1", meetAt: meet, meetDay: meetDay, unlockAt: unlock, coordinateOpen: false,
                   place: place ?? self.place,
                   match: DateMatch(userId: "u2", name: name, age: 28, district: "Neukölln", distanceKm: 1,
                                    photoUrl: nil, showUp: ShowUpRecord(confirmed: 4, counted: 5)),
                   motivationYou: "long_term", motivationThem: "long_term",
                   sharedVibes: [], sharedInterests: [], unread: nil, chatTutorialSeen: false)
    }

    // MARK: - the state

    func testAHyphenatedNameOrDistrictMayBreakAfterItsHyphenAsCSSAndAndroidNowDo() {
        XCTAssertEqual(breakAfterHyphens("Maximiliana-Konstantina"), "Maximiliana-\u{200B}Konstantina")
        XCTAssertEqual(breakAfterHyphens("Friedrichshain-Kreuzberg"), "Friedrichshain-\u{200B}Kreuzberg")
        XCTAssertEqual(breakAfterHyphens("Leonie"), "Leonie")
        // Already breakable: never a second mark.
        XCTAssertEqual(breakAfterHyphens("Anna-\u{200B}Lena"), "Anna-\u{200B}Lena")
    }

    func testTheStateFlipsExactlyAtMeetMinus1h30() {
        XCTAssertEqual(dateState(now: unlock.addingTimeInterval(-1), unlockAt: unlock, unread: nil), .locked)
        XCTAssertEqual(dateState(now: unlock, unlockAt: unlock, unread: nil), .available)
        XCTAssertEqual(dateState(now: unlock, unlockAt: unlock, unread: unread()), .unread)
    }

    func testAnUnreadMessageNeverHoistsTheCardWhileItIsStillLocked() {
        XCTAssertEqual(dateState(now: unlock.addingTimeInterval(-60), unlockAt: unlock, unread: unread()), .locked)
    }

    func testMinutesBeforeStartCountFromTheAgreedTimeNegativeAfterTowardZero() {
        XCTAssertEqual(minutesBeforeStart(meetAt: meet, now: unlock), 90)
        XCTAssertEqual(minutesBeforeStart(meetAt: meet, now: meet), 0)
        XCTAssertEqual(minutesBeforeStart(meetAt: meet, now: meet.addingTimeInterval(15 * 60)), -15)
        XCTAssertEqual(minutesBeforeStart(meetAt: meet, now: meet.addingTimeInterval(-(89 * 60 + 30))), 89)
        XCTAssertEqual(minutesBeforeStart(meetAt: meet, now: meet.addingTimeInterval(30)), 0)
    }

    // MARK: - the copy that depends on values

    func testTheLockedLineNamesTheUnlockTimeAndTomorrowWhenTheDateIsTomorrow() {
        // "If the date is tomorrow" -- the date's own day, the same `{day}` the headline shows.
        XCTAssertEqual(lockedLine(meetDay: "today", unlockAt: unlock, zone: berlin), "Messaging available from 17:30")
        XCTAssertEqual(lockedLine(meetDay: "tomorrow", unlockAt: unlock, zone: berlin),
                       "Messaging available tomorrow from 17:30")
    }

    func testTheServersOpenChatOpensTheCardEvenWhenThePhonesClockIsBehind() {
        XCTAssertEqual(dateState(now: unlock.addingTimeInterval(-600), unlockAt: unlock, unread: nil, coordinateOpen: true), .available)
        XCTAssertEqual(dateState(now: unlock.addingTimeInterval(-600), unlockAt: unlock, unread: unread(), coordinateOpen: true), .unread)
        XCTAssertEqual(dateState(now: unlock.addingTimeInterval(-600), unlockAt: unlock, unread: nil, coordinateOpen: false), .locked)
    }

    func testTheServersOpenChatOpensTheCardWhateverTheDeviceClockSays() {
        // The card follows the server's `coordinateOpen`, whatever the clock says: three hours before the meet it is
        // still `available` when the server opened the chat, and `locked` when it did not.
        let threeHoursBefore = meet.addingTimeInterval(-3 * 3600)
        XCTAssertEqual(dateState(now: threeHoursBefore, unlockAt: unlock, unread: nil, coordinateOpen: true), .available)
        XCTAssertEqual(dateState(now: threeHoursBefore, unlockAt: unlock, unread: nil, coordinateOpen: false), .locked)
    }

    func testTheShareTextIsTheTicketsSentenceAndDropsThePlaceWhenThereIsNone() {
        XCTAssertEqual(shareText(date(place: .some(place)), zone: berlin),
                       "I'm meeting Leonie today at 19:00 at Cafe Krone, Oranienstrasse 42, Kreuzberg.")
        XCTAssertEqual(shareText(date(place: .some(DatePlace(name: "Cafe Krone", address: nil)), meetDay: "tomorrow"), zone: berlin),
                       "I'm meeting Leonie tomorrow at 19:00 at Cafe Krone.")
        XCTAssertEqual(shareText(date(place: .some(nil)), zone: berlin), "I'm meeting Leonie today at 19:00.")
    }

    func testTheCalendarEventIsDateWithNameOneHourAtThePlaceAndAddress() {
        XCTAssertEqual(calendarEvent(date(place: .some(place))),
                       CalendarEvent(title: "Date with Leonie", start: meet, end: meet.addingTimeInterval(3600),
                                     location: "Cafe Krone, Oranienstrasse 42, Kreuzberg"))
        XCTAssertNil(calendarEvent(date(place: .some(nil))).location)
    }

    func testCopyWritesPlaceCommaAddressOrTheNameAlone() {
        XCTAssertEqual(placeText(place), "Cafe Krone, Oranienstrasse 42, Kreuzberg")
        XCTAssertEqual(placeText(DatePlace(name: "Cafe Krone", address: nil)), "Cafe Krone")
    }

    func testDirectionsOpenAppleMapsWithThePlaceAsTheDestination() {
        XCTAssertEqual(directionsURL(place)?.absoluteString,
                       "https://maps.apple.com/?daddr=Cafe%20Krone,%20Oranienstrasse%2042,%20Kreuzberg")
    }

    func testTheUnreadTimeIsNowUnderAMinuteThenTheClockTime() {
        let sent = meet.addingTimeInterval(-50 * 60) // 18:10 Berlin
        XCTAssertEqual(unreadTime(sentAt: sent, now: sent.addingTimeInterval(59), zone: berlin), "now")
        XCTAssertEqual(unreadTime(sentAt: sent, now: sent.addingTimeInterval(60), zone: berlin), "18:10")
    }

    func testTheAboutLineIsAreaAndDistanceRoundedAsSearchRoundsAndAbsentWithNeither() {
        XCTAssertEqual(aboutLine(district: "Neukölln", distanceKm: 1), "Neukölln · ~1 km away")
        XCTAssertEqual(aboutLine(district: "Neukölln", distanceKm: 0), "Neukölln · < 1 km away")
        XCTAssertEqual(aboutLine(district: nil, distanceKm: 3), "~3 km away")
        XCTAssertEqual(aboutLine(district: "Neukölln", distanceKm: nil), "Neukölln")
        XCTAssertNil(aboutLine(district: nil, distanceKm: nil))
    }

    func testTheIntentLineShowsOnlyWhenBothMotivationsAreTheSame() {
        XCTAssertTrue(intentShared("long_term", "long_term"))
        XCTAssertFalse(intentShared("long_term", "casual"))
        XCTAssertFalse(intentShared(nil, nil))
        XCTAssertFalse(intentShared("long_term", nil))
    }

    func testHowTheDateWorksOpensWithTheAgreedPlaceAndTime() {
        XCTAssertEqual(worksMeetLine(date(place: .some(place)), zone: berlin), "Meet at Cafe Krone at 19:00")
        XCTAssertEqual(worksMeetLine(date(place: .some(nil)), zone: berlin), "Meet at 19:00")
    }

    func testTheMeetingHeadlinePutsTheDayInItsOwnRun() {
        let headline = meetingHeadline(name: "Leonie", day: "today")
        XCTAssertEqual(headline.lead, "You and Leonie are meeting ")
        XCTAssertEqual(headline.day, "today")
    }

    func testTheUnreadTagSaysNewMessageForOneAndNNewForMore() {
        XCTAssertEqual(unreadTag(1), "New message")
        XCTAssertEqual(unreadTag(3), "3 new")
    }

    // MARK: - the chips' icons, as the sheet draws them

    func testInCommonTheSharedIntentCarriesTheHeartAndTheInterestsCarryNone() {
        var d = date()
        d.sharedInterests = ["reading", "hiking"]
        XCTAssertEqual(commonChips(d), [CommonChip(label: "Long-term partner", icon: .heart),
                                        CommonChip(label: "Reading", icon: nil),
                                        CommonChip(label: "Hiking", icon: nil)])
    }

    func testInCommonHasNoIntentChipWhenTheMotivationsDiffer() {
        var d = date()
        d.motivationThem = "casual"
        d.sharedInterests = ["reading"]
        XCTAssertEqual(commonChips(d), [CommonChip(label: "Reading", icon: nil)])
    }

    func testOnlyTheThreeVibesTheReferenceDrawsCarryAnIcon() {
        XCTAssertEqual(vibeIcon("coffee_chat"), .coffee)
        XCTAssertEqual(vibeIcon("nature_walk"), .navigation)
        XCTAssertEqual(vibeIcon("playful"), .flame)
        XCTAssertNil(vibeIcon("deep_talk"))
        XCTAssertNil(vibeIcon("sunset"))
    }

    func testRideIsNeverAQuickAction() {
        XCTAssertEqual(QuickAction.allCases.map(\.wire), ["directions", "share", "calendar", "copy_address"])
    }

    // MARK: - where a launch opens

    func testAnActiveDateOpensTheDateScreenBeforeAnyCheckInTarget() {
        let active: Result<DateRead, CallFailure> = .success(.active(date()))
        XCTAssertEqual(launchTarget(date: active, checkInActive: true), .date)
        XCTAssertEqual(launchTarget(date: active, checkInActive: false), .date)
        XCTAssertEqual(launchTarget(date: active, checkInActive: nil), .date)
    }

    func testNoDateKeepsTheSearchTabsRule() {
        let none: Result<DateRead, CallFailure> = .success(.none)
        XCTAssertEqual(launchTarget(date: none, checkInActive: true), .checkInSearch)
        XCTAssertEqual(launchTarget(date: none, checkInActive: false), .checkInGate)
        XCTAssertEqual(launchTarget(date: none, checkInActive: nil), .checkInGate, "an unknown Check-In is the gate")
    }

    func testAFailedDateReadIsNoDate() {
        let failed: Result<DateRead, CallFailure> = .failure(.network)
        XCTAssertEqual(launchTarget(date: failed, checkInActive: true), .checkInSearch)
        XCTAssertEqual(launchTarget(date: failed, checkInActive: nil), .checkInGate)
    }

    func testTheDateScreenIsNotACheckInScreenAndAMatchFromSearchReadsForward() {
        XCTAssertFalse(FlowScreen.date.isCheckIn, "the Check-In foreground re-read must not cover it")
        XCTAssertTrue(FlowScreen.date > FlowScreen.checkInSearch)
    }

    // MARK: - Date 01 update (SHOWUP-212): the pill, the link or its quiet line, the call-off slot
    //
    // Android's `DateRulesTest`, the same cases and values: meet 19:00 Berlin, unlock 17:30.

    private func updateDate(changeAllowed: Bool = false, endsEnabled: Bool = true, you: Bool = false,
                            gone: CancelLinkGone? = nil, callOff: CallOff? = nil, coordinateOpen: Bool = false) -> ActiveDate {
        var d = date()
        d.changeAllowed = changeAllowed
        d.endsEnabled = endsEnabled
        d.cancelLinkGone = gone
        d.callOff = callOff
        d.coordinateOpen = coordinateOpen
        d.imHere = hereAt(meet, you: you)
        return d
    }

    private var request: ChangeSuggestion {
        ChangeSuggestion(id: "s1", kind: .time, byYou: false, time: meet.addingTimeInterval(1800), place: nil, wasTime: meet,
                         wasPlaceName: nil, deadline: meet.addingTimeInterval(-45 * 60), createdAt: unlock)
    }

    private var callOff: CallOff {
        CallOff(sentAt: Date(timeIntervalSince1970: 1_793_728_800 - 81 * 60), deadline: meet)
    }

    func testThePillShowsInAWhileTheServerAllowsItUpToButNotAtMeetMinus45() {
        let d = updateDate(changeAllowed: true)
        XCTAssertEqual(changePillClosesMin, 45)
        XCTAssertTrue(changePillShown(date: d, state: .locked, now: meet.addingTimeInterval(-(45 * 60 + 1))))
        XCTAssertFalse(changePillShown(date: d, state: .locked, now: meet.addingTimeInterval(-45 * 60)))
        XCTAssertFalse(changePillShown(date: d, state: .locked, now: meet))
    }

    func testDateScreenViewedHasUnreadIsTrueWhileACallOffIsPresent() {
        // The reference counts a call-off as `coordUnread`, though the request card is hidden under it.
        let now = meet.addingTimeInterval(-3 * 3600)
        let with = DateAnalytics.dateScreenViewed(updateDate(callOff: callOff), state: .locked, now: now, arrival: nil).1
        XCTAssertEqual(with["has_unread"] as? Bool, true)
        let without = DateAnalytics.dateScreenViewed(updateDate(), state: .locked, now: now, arrival: nil).1
        XCTAssertEqual(without["has_unread"] as? Bool, false)
    }

    func testThePillIsAsAloneAndTheServersWord() {
        let now = meet.addingTimeInterval(-3 * 3600)
        XCTAssertFalse(changePillShown(date: updateDate(changeAllowed: true), state: .available, now: now))
        XCTAssertFalse(changePillShown(date: updateDate(changeAllowed: true), state: .unread, now: now))
        XCTAssertFalse(changePillShown(date: updateDate(changeAllowed: false), state: .locked, now: now))
    }

    func testAHoistedRequestOrCallOffTakesTheSlotAndThePillWithIt() {
        let now = meet.addingTimeInterval(-3 * 3600)
        var asked = updateDate(changeAllowed: true)
        asked.changeRequest = request
        XCTAssertFalse(changePillShown(date: asked, state: .locked, now: now))
        XCTAssertFalse(changePillShown(date: updateDate(changeAllowed: true, callOff: callOff), state: .locked, now: now))
    }

    func testTheLinkShowsWhileTheEndsAreOnNobodyIsYetHereForYouAndItIsNotGone() {
        XCTAssertEqual(cancelSlot(date: updateDate(), state: .locked, zone: berlin), CancelSlot.link)
        XCTAssertEqual(cancelSlot(date: updateDate(), state: .available, zone: berlin), CancelSlot.link)
    }

    func testNoLinkAndNoLineOnceYourOwnImHereIsStored() {
        for d in [updateDate(you: true), updateDate(you: true, gone: .cantMakeIt)] {
            XCTAssertEqual(cancelSlot(date: d, state: .available, zone: berlin), CancelSlot.none)
        }
    }

    func testNoLinkAndNoLineWhileTheEndsAreOff() {
        XCTAssertEqual(cancelSlot(date: updateDate(endsEnabled: false), state: .locked, zone: berlin), CancelSlot.none)
        XCTAssertEqual(cancelSlot(date: updateDate(endsEnabled: false, gone: .suggestedTime), state: .locked, zone: berlin),
                       CancelSlot.none)
    }

    func testIYouToldTheMatchYouCannotMakeIt() {
        XCTAssertEqual(
            cancelSlot(date: updateDate(gone: .cantMakeIt), state: .available, zone: berlin),
            CancelSlot.quietLine("You told Leonie you can't make it today. To end the date, call it off together in the chat."))
    }

    func testHYouSuggestedAnotherTimeBeforeAndAfterTheChatOpens() {
        XCTAssertEqual(
            cancelSlot(date: updateDate(gone: .suggestedTime), state: .locked, zone: berlin),
            CancelSlot.quietLine("You suggested another time. If you can't make it after all, call it off together in the chat once it opens at 17:30."))
        let open = "You suggested another time. If you can't make it after all, call it off together in the chat."
        XCTAssertEqual(cancelSlot(date: updateDate(gone: .suggestedTime), state: .available, zone: berlin), CancelSlot.quietLine(open))
        XCTAssertEqual(cancelSlot(date: updateDate(gone: .suggestedTime), state: .unread, zone: berlin), CancelSlot.quietLine(open))
    }

    func testTheServersOpenChatGivesTheChatOpenLineEvenWhileThePhonesClockIsBeforeTheUnlock() {
        let d = updateDate(gone: .suggestedTime, coordinateOpen: true)
        let state = dateState(now: unlock.addingTimeInterval(-60), unlockAt: unlock, unread: nil, coordinateOpen: d.coordinateOpen)
        XCTAssertEqual(state, .available)
        XCTAssertEqual(
            cancelSlot(date: d, state: state, zone: berlin),
            CancelSlot.quietLine("You suggested another time. If you can't make it after all, call it off together in the chat."))
    }

    func testHowTheDateWorksRow2ReadsTheImHereWindowTheBarReads() {
        XCTAssertEqual(worksWindowLine(date: date(), zone: berlin), "From 18:50 to 19:30.")
    }

    func testTheCallOffRanksAfterTheOtherPersonsImHereAndBeforeTheRequest() {
        XCTAssertTrue(hoisted(DateState.available, nil, nil, callOff))
        XCTAssertTrue(hoisted(DateState.locked, Date(timeIntervalSince1970: 0), nil, callOff))
        XCTAssertTrue(hoisted(DateState.locked, nil, request, callOff))
        XCTAssertFalse(hoisted(DateState.available, nil, nil, nil))
        var both = updateDate(callOff: callOff)
        both.changeRequest = request
        XCTAssertTrue(callOffShown(both, arrival: nil))
        XCTAssertFalse(callOffShown(updateDate(callOff: callOff), arrival: Date(timeIntervalSince1970: 0)))
        XCTAssertFalse(callOffShown(updateDate(), arrival: nil))
        XCTAssertFalse(requestShown(both, arrival: nil))
        var asked = updateDate()
        asked.changeRequest = request
        XCTAssertTrue(requestShown(asked, arrival: nil))
    }

    func testEveryDate01StringIsTheTickets() {
        XCTAssertEqual(DateCopy.meetingPoint, "Your meeting point:")
        XCTAssertEqual(DateCopy.coordChangeLine, "Request to change the meet time.")
        XCTAssertEqual(DateCopy.cancelDate, "Cancel my date")
        XCTAssertEqual(DateCopy.worksMeetSub, "Halfway between you.")
        XCTAssertEqual(DateCopy.worksImHere, "Tap I'm here at the meeting point")
        XCTAssertEqual(DateCopy.worksImHereSub("18:50", "19:30"), "From 18:50 to 19:30.")
        XCTAssertEqual(DateCopy.worksThirty, "30 minutes, no pressure")
        XCTAssertEqual(DateCopy.worksThirtySub, "Stay if you're vibing, leave with a smile.")
        XCTAssertEqual(DateCopy.worksEnd, "End the date in the app when you\u{2019}re done")
        XCTAssertEqual(DateCopy.worksEndSub, "Tap End date when your date is over.")
        XCTAssertEqual(DateCopy.callOffTag, "Call it off?")
        XCTAssertEqual(DateCopy.keepTheDate, "Keep the date")
        XCTAssertEqual(DateCopy.agreeCallOff, "Agree")
        XCTAssertEqual(
            DateCopy.callOffBody("Leonie"),
            "Leonie can't make it today and asks to call the date off together. If you agree, it won't count for either of you, and your chat with Leonie closes.")
        XCTAssertEqual(DateCopy.callOffDeadlineLead + "19:00" + DateCopy.callOffDeadlineTail("Leonie"),
                       "No answer by 19:00 counts as Leonie's cancel.")
        XCTAssertEqual(ChatReason.changeTime.label, "Change meet time")
    }
}
