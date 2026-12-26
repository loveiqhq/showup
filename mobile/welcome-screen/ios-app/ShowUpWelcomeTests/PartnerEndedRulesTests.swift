// PartnerEndedRulesTests.swift
// ShowUp · Date 08: each PartnerScreen draws its own frame, where Proceed leads, the screen ids, and Date 09's payload
// (SHOWUP-217, SHOWUP-200). Android's `PartnerEndedRulesTest.kt`, case for case.

import SwiftUI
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

    func testOnlyDate09IsNotAnOutcomeFrame() {
        for screen in PartnerScreen.allCases { XCTAssertEqual(isOutcomeFrame(screen), screen != .dateTimedOut) }
    }

    func testDate09PayloadIsUnchanged() {
        let d = timedOutPayload
        XCTAssertEqual(d.tone, .lilac)
        XCTAssertEqual(d.heroPadV, 30)
        XCTAssertEqual(d.heroPadH, 24)
        XCTAssertEqual(d.avatarGap, 18)
        XCTAssertEqual(d.rowsTop, 18)
        XCTAssertEqual(d.badgeIcon, .clock)
        XCTAssertEqual(d.badgeIconSize, 15)
        XCTAssertEqual(d.badgeStroke, 2.6)
        XCTAssertEqual(d.badgeTone, .violet)
        XCTAssertEqual(d.rowIcons, [.heart, .search])
        XCTAssertEqual(d.rows.count, 2)
        XCTAssertEqual(d.accent, .violet)
    }

    func testLayoutValuesAreOneSet() {
        XCTAssertEqual(PartnerEndedLayout.heroRadius, 28)
        XCTAssertEqual(PartnerEndedLayout.avatarSize, 76)
        XCTAssertEqual(PartnerEndedLayout.badgeSize, 30)
        XCTAssertEqual(PartnerEndedLayout.tileSize, 36)
        XCTAssertEqual(PartnerEndedLayout.tileRadius, 12)
        XCTAssertEqual(PartnerEndedLayout.rowGap, 10)
        XCTAssertEqual(timedOutPayload.rowIcons.count, timedOutPayload.rows.count)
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

    func testTheBadgeDiscTakesItsColourFromTheToneOneTokenEach() {
        XCTAssertEqual(partnerBadgeColor(.orange), Color.liqOrange)
        XCTAssertEqual(partnerBadgeColor(.success), Color.liqSuccessFg)
        XCTAssertEqual(partnerBadgeColor(.violet), Color.liqPurple)
    }
}
