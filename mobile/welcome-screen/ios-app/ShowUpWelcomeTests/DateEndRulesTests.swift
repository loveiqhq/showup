// DateEndRulesTests.swift
// ShowUp · Date 06's plain rules (SHOWUP-213, R1, R4, R11, R12). Android's `DateEndRulesTest.kt`, case for case.

import XCTest
@testable import ShowUpWelcome

final class DateEndRulesTests: XCTestCase {
    private let meet = Date(timeIntervalSince1970: 1_795_024_800) // 2026-11-21T18:00:00Z

    // A, R11: the lock flips at the agreed meet time, to the second.
    func testALocksUntilTheAgreedMeetTimeToTheSecond() {
        XCTAssertFalse(pastMeet(meet, meet.addingTimeInterval(-1)))
        XCTAssertTrue(pastMeet(meet, meet))
        XCTAssertTrue(pastMeet(meet, meet.addingTimeInterval(1)))
    }

    // E / F, R12: the guide's end button unlocks at meet + 10, to the second.
    func testTheGuideUnlocksAtMeetPlusTenToTheSecond() {
        let at = meet.addingTimeInterval(10 * 60)
        XCTAssertEqual(noShowAt(meet), at)
        XCTAssertFalse(noShowOpen(meet, meet))
        XCTAssertFalse(noShowOpen(meet, at.addingTimeInterval(-1)))
        XCTAssertTrue(noShowOpen(meet, at))
        XCTAssertTrue(noShowOpen(meet, at.addingTimeInterval(1)))
    }

    func testTheUiReadsTheSameAnswersAsTheFreeFunctions() {
        var date = DateSamples.date
        date.meetAt = meet
        for offset in [-1.0, 0, 1, 599, 600, 601] {
            let now = meet.addingTimeInterval(offset)
            let ui = DateEndUi(date: date, now: now)
            XCTAssertEqual(ui.pastMeet, pastMeet(meet, now), "\(offset)")
            XCTAssertEqual(ui.noShowOpen, noShowOpen(meet, now), "\(offset)")
        }
        XCTAssertFalse(DateEndUi().pastMeet)
        XCTAssertFalse(DateEndUi().noShowOpen)
        XCTAssertFalse(DateEndUi().met)
    }

    func testMinutesVsStartIsNegativeBeforeTheMeetTimeAndPositiveAfter() {
        XCTAssertEqual(minutesVsStart(meet, meet.addingTimeInterval(-600)), -10)
        XCTAssertEqual(minutesVsStart(meet, meet), 0)
        XCTAssertEqual(minutesVsStart(meet, meet.addingTimeInterval(12 * 60 + 5)), 12)
    }

    func testAPickLeadsNoShowToTheGuideUncomfortableToLAndYesToC() {
        XCTAssertEqual(endStepFor(.noShow), .guide)
        XCTAssertEqual(endStepFor(.uncomfortable), .uncomfortable)
        XCTAssertEqual(endStepFor(.met), .met)
    }

    // J has one option.
    func testReportOffersTwoRowsAndOnlyUncomfortableOnceMet() {
        XCTAssertEqual(reportOptions(met: false), [.noShow, .uncomfortable])
        XCTAssertEqual(reportOptions(met: true), [.uncomfortable])
        // SHOWUP-213, 21 Dec 2026: before meet + 30 both; after it with no I'm here of your own only Uncomfortable.
        XCTAssertEqual(reportOptions(met: false, checkedIn: false, window: .before), [.noShow, .uncomfortable])
        XCTAssertEqual(reportOptions(met: false, checkedIn: false, window: .open), [.noShow, .uncomfortable])
        XCTAssertEqual(reportOptions(met: false, checkedIn: false, window: .closed), [.uncomfortable])
        XCTAssertEqual(reportOptions(met: false, checkedIn: true, window: .closed), [.noShow, .uncomfortable])
        XCTAssertEqual(reportOptions(met: true, checkedIn: true, window: .closed), [.uncomfortable])
    }

    func testEachSheetShowsOnlyItsOwnSteps() {
        for step in EndStep.allCases {
            XCTAssertEqual(stepBelongs(.wrap, step), step != .uncomfortable && step != .first, "wrap \(step)")
            XCTAssertEqual(stepBelongs(.report, step), step != .met, "report \(step)")
        }
    }

    func testEachEndingStepEndsTheDateWithItsReasonTheMenusTheGuideAndKEndNothing() {
        XCTAssertEqual(endReasonFor(.met), .met)
        XCTAssertEqual(endReasonFor(.noShow), .partnerNoShow)
        XCTAssertEqual(endReasonFor(.uncomfortable), .uncomfortable)
        XCTAssertNil(endReasonFor(.menu))
        XCTAssertNil(endReasonFor(.guide))
        XCTAssertNil(endReasonFor(.first))
    }

    func testTheGuidesEndButtonIsDisabledAndNamesMeetPlusTenBeforeItLiveAfterIt() {
        let before = guideEnd(open: false, endFrom: "19:10")
        XCTAssertFalse(before.enabled)
        XCTAssertEqual(before.label, "You can end the date from 19:10")
        XCTAssertTrue(before.clock)
        let after = guideEnd(open: true, endFrom: "19:10")
        XCTAssertTrue(after.enabled)
        XCTAssertEqual(after.label, "It’s been 10+ minutes — end date")
        XCTAssertFalse(after.clock)
    }

    func testTheScrimClosesTheSheetOnAMenuAndOnCAndStepsBackOnTheGuideGKAndL() {
        XCTAssertTrue(scrimClosesSheet(.menu))
        XCTAssertTrue(scrimClosesSheet(.met))
        XCTAssertFalse(scrimClosesSheet(.guide))
        XCTAssertFalse(scrimClosesSheet(.noShow))
        XCTAssertFalse(scrimClosesSheet(.first))
        XCTAssertFalse(scrimClosesSheet(.uncomfortable))
    }

    func testLandingRunsOncePerEndedDate() {
        var once = LandedOnce()
        XCTAssertTrue(once.first("d1"))
        XCTAssertFalse(once.first("d1"))
        XCTAssertTrue(once.first("d2"))
    }

    func testMessageIsOfferedOnlyWhileTheChatIsOpen() {
        XCTAssertTrue(messageShown(chatOpen: true))
        XCTAssertFalse(messageShown(chatOpen: false))
    }

    // R1: the flow 10 switch.
    func testWhileReviewsShippedIsFalseCAndDReadEndDateWithNoNextCardAndLKeepsOnlyItsHomeLine() {
        XCTAssertFalse(DateEndRules.reviewsShipped)
        XCTAssertEqual(metCta(), "End date")
        XCTAssertEqual(metSteps(), [])
        XCTAssertEqual(headOutSteps(), ["Head out whenever you're ready — no need to say goodbye."])
    }

    func testOnceFlow10ShipsTheCtaReadsEndDateAndReviewAndEveryReviewLineComesBack() {
        XCTAssertEqual(metCta(reviews: true), "End date and review")
        XCTAssertEqual(metSteps(reviews: true), ["Please review your date now.", "Search for new dates resumes after the review."])
        XCTAssertEqual(headOutSteps(reviews: true), [
            "Head out whenever you're ready — no need to say goodbye.",
            "Review your date next. What you tell us stays confidential.",
        ])
    }

    // R4: K's I'm here answers only inside the window, from meet - 10 to meet + 30.
    func testKsImHereAnswersOnlyInsideTheWindowFromMeetMinusTenToMeetPlusThirty() {
        let opens = opensAt(meet)
        let closes = closesAt(meet)
        XCTAssertEqual(opens, meet.addingTimeInterval(-600))
        XCTAssertFalse(firstCanTap(opensAt: opens, closesAt: closes, now: opens.addingTimeInterval(-1)))
        XCTAssertTrue(firstCanTap(opensAt: opens, closesAt: closes, now: opens))
        XCTAssertTrue(firstCanTap(opensAt: opens, closesAt: closes, now: meet.addingTimeInterval(29 * 60)))
        XCTAssertFalse(firstCanTap(opensAt: opens, closesAt: closes, now: closes.addingTimeInterval(1)))
    }

    func testTheImHereEntryKAsksWithIsReportAndTheRetiredEntriesAreGone() {
        XCTAssertEqual(ImHereEntry.report.wire, "report")
        XCTAssertFalse(ImHereEntry.allCases.map(\.wire).contains("wrapup"))
        XCTAssertEqual(EndEntry.allCases.map(\.rawValue), ["end_date_bar", "report"])
        XCTAssertFalse(EndEntry.allCases.map(\.rawValue).contains("checkin_bar_link"))
    }

    func testTheTicketsStrings() {
        XCTAssertEqual(DateEndCopy.endFrom("19:00"), "From 19:00")
        XCTAssertEqual(DateEndCopy.bTitle("Leonie"), "Did you meet Leonie?")
        XCTAssertEqual(DateEndCopy.bNoSub("Leonie"), "Leonie isn't here, or you couldn't find each other.")
        XCTAssertEqual(DateEndCopy.noShowSub("Leonie"), "Leonie isn't here yet — here's what to do and how the wait works.")
        XCTAssertEqual(
            DateEndCopy.guideA + DateEndCopy.guideBold1 + DateEndCopy.guideB + DateEndCopy.guideBold2("Leonie") + DateEndCopy.guideC,
            "Give it 10 minutes and message Leonie — a quick “on my way?” clears up most late arrivals.")
        XCTAssertEqual(DateEndCopy.gBodyA("Leonie") + DateEndCopy.gBodyBold,
                       "You gave Leonie time. This date counts as confirmed for you.")
        XCTAssertEqual(DateEndCopy.lBodyA + DateEndCopy.lBodyBold,
                       "You don't have to explain a thing — you're free to head out now.")
        XCTAssertEqual(DateEndCopy.endFailed, "Couldn't end the date. Check your connection and try again.")
    }
}
