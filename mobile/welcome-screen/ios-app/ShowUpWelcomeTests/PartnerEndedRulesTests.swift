// PartnerEndedRulesTests.swift
// ShowUp · Dates 08, 09 and 12: each PartnerScreen and EndCase draws its own frame, where Proceed leads, the screen ids
// (SHOWUP-217 to 219). Android's `PartnerEndedRulesTest.kt`, case for case.

import XCTest
@testable import ShowUpWelcome

final class PartnerEndedRulesTests: XCTestCase {

    private func icons(_ f: PartnerFrame) -> [BrandIcon] { f.rows.map(\.icon) }

    func testEachFrameDrawsItsToneBadgeAndPadding() {
        let a = partnerFrame(.endedNotConfirmed, name: "Leonie", reviews: false)
        XCTAssertEqual(a.tone, .blush)
        XCTAssertEqual(a.badge, .clock)
        XCTAssertEqual(a.heroPadH, 24)
        let b = partnerFrame(.endedDidntFind, name: "Leonie", reviews: false)
        XCTAssertEqual(b.tone, .lilac)
        XCTAssertEqual(b.badge, .users)
        let c = partnerFrame(.endedMet, name: "Leonie", reviews: false)
        XCTAssertEqual(c.tone, .lilac)
        XCTAssertEqual(c.badge, .check)
        let d = partnerFrame(.confirmedYou, name: "Leonie", reviews: false)
        XCTAssertEqual(d.tone, .lilac)
        XCTAssertEqual(d.badge, .check)
        let e = partnerFrame(.endedUncomfortable, name: "Leonie", reviews: false)
        XCTAssertEqual(e.tone, .blush)
        XCTAssertEqual(e.badge, .hand)
        XCTAssertEqual(e.heroPadH, 22)
    }

    func testRowsUntilFlow10Ships() {
        XCTAssertEqual(partnerFrame(.endedNotConfirmed, name: "Leonie", reviews: false).rows.count, 2)
        XCTAssertEqual(partnerFrame(.endedDidntFind, name: "Leonie", reviews: false).rows.count, 2)
        for screen in [PartnerScreen.endedMet, .confirmedYou] {
            let f = partnerFrame(screen, name: "Leonie", reviews: false)
            XCTAssertEqual(f.rows.count, 1, screen.rawValue)
            XCTAssertEqual(plain(f.rows[0].runs), "Search is open again.", screen.rawValue)
        }
        let e = partnerFrame(.endedUncomfortable, name: "Leonie", reviews: false)
        XCTAssertEqual(icons(e).count, 4)
        XCTAssertEqual(Array(icons(e).suffix(3)), [.hand, .messageCircle, .shieldCheck])
    }

    func testRowsWithFlow10() {
        for screen in [PartnerScreen.endedMet, .confirmedYou] {
            let f = partnerFrame(screen, name: "Leonie", reviews: true)
            XCTAssertEqual(icons(f), [.heart, .search], screen.rawValue)
            XCTAssertEqual(plain(f.rows[0].runs), "Head into the review and tell us how it went — it takes a minute.")
            XCTAssertEqual(plain(f.rows[1].runs), "Once the review is done, you're free to search for your next date.")
        }
        XCTAssertEqual(partnerFrame(.endedUncomfortable, name: "Leonie", reviews: true).rows.count, 4)
    }

    func testCtaAndIcon() {
        for screen in [PartnerScreen.endedNotConfirmed, .endedDidntFind] {
            for reviews in [false, true] {
                let f = partnerFrame(screen, name: "Leonie", reviews: reviews)
                XCTAssertEqual(f.cta, "Find your next date")
                XCTAssertEqual(f.ctaIcon, .search)
            }
        }
        for screen in [PartnerScreen.endedMet, .confirmedYou, .endedUncomfortable] {
            let shipped = partnerFrame(screen, name: "Leonie", reviews: false)
            XCTAssertEqual(shipped.cta, "Find your next date", screen.rawValue)
            XCTAssertEqual(shipped.ctaIcon, .search, screen.rawValue)
            let flow10 = partnerFrame(screen, name: "Leonie", reviews: true)
            XCTAssertEqual(flow10.cta, "Proceed to review", screen.rawValue)
            XCTAssertNil(flow10.ctaIcon, screen.rawValue)
        }
    }

    func testReviewRoute() {
        XCTAssertEqual(partnerReviewRoute(.endedMet, metConfirmed: true, reviews: true), .metReview)
        XCTAssertEqual(partnerReviewRoute(.endedMet, metConfirmed: false, reviews: true), .didYouMeet)
        XCTAssertEqual(partnerReviewRoute(.confirmedYou, metConfirmed: false, reviews: true), .metReview)
        XCTAssertEqual(partnerReviewRoute(.endedUncomfortable, metConfirmed: false, reviews: true), .tellUsYourSide)
        XCTAssertEqual(partnerReviewRoute(.endedNotConfirmed, metConfirmed: false, reviews: true), .search)
        XCTAssertEqual(partnerReviewRoute(.endedDidntFind, metConfirmed: true, reviews: true), .search)
        for screen in PartnerScreen.allCases {
            XCTAssertEqual(partnerReviewRoute(screen, metConfirmed: true, reviews: false), .search, screen.rawValue)
        }
    }

    func testScreenIds() {
        XCTAssertEqual(partnerEndedScreenID(.endedNotConfirmed).rawValue, "date_partner_ended_no_show")
        XCTAssertEqual(partnerEndedScreenID(.endedDidntFind).rawValue, "date_partner_ended_didnt_find")
        XCTAssertEqual(partnerEndedScreenID(.endedMet).rawValue, "date_partner_ended_met")
        XCTAssertEqual(partnerEndedScreenID(.confirmedYou).rawValue, "date_partner_confirmed_you")
        XCTAssertEqual(partnerEndedScreenID(.endedUncomfortable).rawValue, "date_partner_ended_uncomfortable")
        XCTAssertEqual(partnerEndedScreenID(.dateTimedOut), .dateTimedOut)
        XCTAssertEqual(ProfileScreen.datePartnerEndedDidntFind.screenName, "Date - Partner ended, didn't find each other")
        XCTAssertEqual(ProfileScreen.datePartnerConfirmedYou.screenName, "Date - Partner confirmed you")
    }

    // MARK: Date 09 (SHOWUP-218) and Date 12 (SHOWUP-219)

    private let reviewed: Set<EndCase> = [.met, .both, .you]
    private func c(_ endCase: EndCase, _ reviews: Bool) -> PartnerFrame {
        closedFrame(endCase, name: "Leonie", meetTime: "19:00", reviews: reviews)
    }

    func testAClosedDateHasTheClockBadgeOneWashedWordAndHero24BlushOnlyWhenItCountsAgainstYou() {
        for reviews in [false, true] {
            for endCase in EndCase.allCases {
                let f = c(endCase, reviews)
                XCTAssertEqual(f.badge, .clock, endCase.rawValue)
                XCTAssertEqual(f.heroPadH, 24, endCase.rawValue)
                XCTAssertEqual(f.tone, endCase == .other || endCase == .nobody ? .blush : .lilac, endCase.rawValue)
                XCTAssertEqual(f.title.filter(\.1).map(\.0), [endCase == .goneBeforeMeet ? "off." : "ended."], endCase.rawValue)
            }
        }
    }

    func testWithFlow10Date09AToCHaveTheirRowsIconsAndTilesAndProceedToReviewWithNoIcon() {
        let want: [(EndCase, [BrandIcon], [Bool])] = [
            (.met, [.heart, .search], [true, false]), (.both, [.heart, .search], [false, false]),
            (.you, [.shieldCheck, .heart, .search], [true, false, false]),
        ]
        for (endCase, iconsWanted, good) in want {
            let f = c(endCase, true)
            XCTAssertEqual(icons(f), iconsWanted, endCase.rawValue)
            XCTAssertEqual(f.rows.map(\.good), good, endCase.rawValue)
            XCTAssertEqual(f.cta, "Proceed to review", endCase.rawValue)
            XCTAssertNil(f.ctaIcon, endCase.rawValue)
        }
    }

    func testUntilFlow10ShipsAAndBHaveOnlySearchIsOpenAgainAndCKeepsItsConfirmedRow() {
        XCTAssertEqual(c(.met, false).rows, [ProofRows.searchOpen])
        XCTAssertEqual(c(.both, false).rows, [ProofRows.searchOpen])
        XCTAssertEqual(c(.you, false).rows, [ProofRows.confirmed, ProofRows.searchOpen])
        for endCase in EndCase.allCases {
            XCTAssertEqual(c(endCase, false).cta, "Find your next date", endCase.rawValue)
            XCTAssertEqual(c(endCase, false).ctaIcon, .search, endCase.rawValue)
        }
    }

    func testDAndEAndDate12NeverOfferAReviewAndAreTheSameWhetherOrNotFlow10Ships() {
        for endCase in EndCase.allCases where !reviewed.contains(endCase) {
            XCTAssertEqual(c(endCase, true).rows, c(endCase, false).rows, endCase.rawValue)
            XCTAssertEqual(c(endCase, true).cta, "Find your next date", endCase.rawValue)
            XCTAssertEqual(c(endCase, true).ctaIcon, .search, endCase.rawValue)
            XCTAssertEqual(partnerReviewRoute(endCase.screen, metConfirmed: true, reviews: true, endCase: endCase), .search, endCase.rawValue)
        }
        for endCase in [EndCase.other, .nobody] { XCTAssertEqual(icons(c(endCase, true)), [.calendar, .search], endCase.rawValue) }
        XCTAssertEqual(c(.goneBeforeMeet, true).rows, [ProofRows.doesntCount, ProofRows.searchOpen])
        XCTAssertEqual(c(.goneHere, true).rows, [ProofRows.confirmed, ProofRows.searchOpen])
        XCTAssertEqual(c(.goneNotHere, true).rows, [ProofRows.doesntCount, ProofRows.searchOpen])
    }

    func testAOpensTheMetReviewBAndCDidYouMeetAndNothingUntilFlow10Ships() {
        XCTAssertEqual(partnerReviewRoute(.dateTimedOut, metConfirmed: false, reviews: true, endCase: .met), .metReview)
        XCTAssertEqual(partnerReviewRoute(.dateTimedOut, metConfirmed: false, reviews: true, endCase: .both), .didYouMeet)
        XCTAssertEqual(partnerReviewRoute(.dateTimedOut, metConfirmed: false, reviews: true, endCase: .you), .didYouMeet)
        for endCase in EndCase.allCases {
            XCTAssertEqual(partnerReviewRoute(endCase.screen, metConfirmed: true, reviews: false, endCase: endCase), .search, endCase.rawValue)
        }
    }

    func testTheCaseWiresAreTheServersEachOnItsOwnScreen() {
        XCTAssertEqual(EndCase.allCases.map(\.rawValue),
                       ["met", "both", "you", "other", "none", "gone_before_meet", "gone_here", "gone_not_here"])
        XCTAssertEqual(EndCase.allCases.map(\.screen),
                       Array(repeating: PartnerScreen.dateTimedOut, count: 5) + Array(repeating: .datePartnerAccountGone, count: 3))
        XCTAssertNil(EndCase.fromWire("something_new"))
        XCTAssertNil(EndCase.fromWire(nil))
        XCTAssertEqual(partnerEndedScreenID(.datePartnerAccountGone).rawValue, "date_partner_account_gone")
        XCTAssertEqual(ProfileScreen.datePartnerAccountGone.screenName, "Date - Partner account gone")
    }

    func testMeetClockOfGivesNilForNoneOrGarbageAndTheFormattedClockForAnISOInstant() {
        let zone = TimeZone(identifier: "Europe/Berlin")!
        XCTAssertNil(meetClockOf(nil, timeZone: zone, is24h: true))
        XCTAssertNil(meetClockOf("not a time", timeZone: zone, is24h: true))
        XCTAssertNil(meetClockOf("", timeZone: zone, is24h: false))
        XCTAssertEqual(meetClockOf("2026-11-28T18:00:00Z", timeZone: zone, is24h: true), "19:00")
        XCTAssertEqual(meetClockOf("2026-11-28T18:00:00Z", timeZone: zone, is24h: false), "7:00 PM")
        XCTAssertEqual(meetClockOf("2026-11-28T18:00:00.000Z", timeZone: zone, is24h: true), "19:00")
    }
}
