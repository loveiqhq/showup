// ReviewRoutingTests.swift
// ShowUp · when a closed date opens Review 01, what it binds, and the once-per-date guards (SHOWUP-203). Android's
// `ReviewRoutingTest.kt`, case for case, plus the Swift route's own shape.

import XCTest
@testable import ShowUpWelcome

final class ReviewRoutingTests: XCTestCase {

    private let meet = Date(timeIntervalSince1970: 1_796_234_400) // 2026-12-02T18:00:00Z
    private let meetISO = "2026-12-02T18:00:00Z"

    private func heldDate(_ id: String, place: String) -> ActiveDate {
        var d = DateSamples.date
        d.id = id
        d.meetAt = meet
        d.place = DatePlace(name: place, address: nil)
        return d
    }

    private func outcome(variant: ReviewVariant? = .normal, sent: Bool = false, endedByYou: Bool = true,
                         screen: PartnerScreen? = nil, reason: OutcomeReason = .met, placeName: String? = nil) -> EndedOutcome {
        EndedOutcome(dateId: "d1", name: "Leonie", endedByYou: endedByYou, reason: reason, partnerScreen: screen, meetAt: meet,
                     placeName: placeName, reviewVariant: variant, reviewSent: sent)
    }

    func testAnEpochConstantIsWhatTheTestsAssume() {
        XCTAssertEqual(meet.formatted(.iso8601), meetISO)
    }

    func testANormalReviewThatIsOwedOpensTheReviewWithTheDatesOwnValues() throws {
        let route = try XCTUnwrap(reviewTicketFor(outcome(), heldDate: nil, referrer: .dateScreen))
        XCTAssertEqual(route.dateId, "d1")
        XCTAssertEqual(route.name, "Leonie")
        XCTAssertEqual(route.endReason, "met")
        XCTAssertEqual(route.meetAt, meetISO)
        XCTAssertEqual(route.referrer, "date_screen")
        XCTAssertNil(route.place, "an ended outcome without a place name carries none and none was held")
    }

    func testANonNormalUnknownAbsentOrAlreadySentVariantKeepsTheOldBehaviour() {
        XCTAssertNil(reviewTicketFor(outcome(variant: .unknown), heldDate: nil, referrer: nil))
        XCTAssertNil(reviewTicketFor(outcome(variant: nil), heldDate: nil, referrer: nil))
        XCTAssertNil(reviewTicketFor(outcome(sent: true), heldDate: nil, referrer: nil))
        XCTAssertNil(ReviewVariant.fromWire(nil))
        XCTAssertEqual(ReviewVariant.fromWire("a_variant_from_next_year"), .unknown)
    }

    func testTheHeldDateSuppliesThePlaceOnlyWhenItIsThisDate() {
        let date = heldDate("d1", place: "Cafe Krone")
        XCTAssertEqual(reviewTicketFor(outcome(), heldDate: date, referrer: nil)?.place, "Cafe Krone")
        XCTAssertNil(reviewTicketFor(outcome(), heldDate: heldDate("other", place: "Elsewhere"), referrer: nil)?.place)
    }

    func testDate08And09CarryTheReviewAndNameTheirOwnScreenAsTheReferrer() {
        func review(_ route: AppRoute) -> ReviewTicket? {
            if case .partnerEnded(_, _, _, _, _, let review) = route { return review }
            return nil
        }
        let met = partnerEndedRoute(outcome(endedByYou: false, screen: .dateClosedPositive), screen: .dateClosedPositive, photoURL: nil)
        XCTAssertEqual(review(met)?.referrer, "date_partner_ended_met")
        let timedOut = partnerEndedRoute(outcome(endedByYou: false, reason: .timedOut), screen: .dateTimedOut, photoURL: nil)
        XCTAssertEqual(review(timedOut)?.referrer, "date_timed_out")
        // Another variant: no review in the route, so Proceed to review does what it always did.
        let claimed = partnerEndedRoute(outcome(variant: .unknown, endedByYou: false, screen: .youNoShowed), screen: .youNoShowed,
                                        photoURL: nil)
        XCTAssertNil(review(claimed))
        let none = partnerEndedRoute(outcome(variant: nil, endedByYou: false, screen: .youNoShowed), screen: .youNoShowed, photoURL: nil)
        XCTAssertNil(review(none))
    }

    func testTheRouteIsHashableAndTwoReviewsOfOneDateAreOneRoute() throws {
        let a = try XCTUnwrap(reviewTicketFor(outcome(), heldDate: nil, referrer: .dateScreen))
        let b = try XCTUnwrap(reviewTicketFor(outcome(), heldDate: nil, referrer: .dateScreen))
        XCTAssertEqual(AppRoute.review(a), AppRoute.review(b))
        XCTAssertEqual(Set([AppRoute.review(a), AppRoute.review(b)]).count, 1)
        // The review has no way back, as Date 08 has none.
        XCTAssertFalse(canGoBack(from: .review(a)))
        XCTAssertTrue(canGoBack(from: .chatTutorial))
    }

    func testTheSubjectBindsTheNameThePlaceAndTheTimeAndFallsBackToNeutralWords() {
        let route = ReviewTicket(dateId: "d1", name: "Leonie", place: "Cafe Krone", meetAt: meetISO, endReason: "met", referrer: nil)
        let utc = TimeZone(identifier: "UTC") ?? .current
        let s = reviewSubjectOf(route, account: 3, zone: utc, is24h: true)
        XCTAssertEqual(s.place, "Cafe Krone")
        XCTAssertEqual(s.time, "18:00")
        XCTAssertEqual(s.accountId, "3")
        var bareTicket = route
        bareTicket.place = nil
        bareTicket.meetAt = nil
        let bare = reviewSubjectOf(bareTicket, account: 3, zone: utc, is24h: true)
        XCTAssertEqual(bare.place, placeUnknown)
        XCTAssertEqual(bare.time, timeUnknown)
        XCTAssertNil(referrerOf(route))
        var withReferrer = route
        withReferrer.referrer = "date_screen"
        XCTAssertEqual(referrerOf(withReferrer), .dateScreen)
        var unknownReferrer = route
        unknownReferrer.referrer = "not_a_screen"
        XCTAssertNil(referrerOf(unknownReferrer))
        XCTAssertFalse((placeUnknown + timeUnknown).lowercased().contains(" she "), "no pronoun in the fallbacks")
    }

    func testTheEndedOutcomesOwnPlaceWinsOverTheHeldDateWhichWinsOverTheFallback() throws {
        let withPlace = outcome(placeName: "Bar Centrale")
        XCTAssertEqual(reviewTicketFor(withPlace, heldDate: heldDate("d1", place: "Cafe Krone"), referrer: nil)?.place, "Bar Centrale")
        XCTAssertEqual(reviewTicketFor(withPlace, heldDate: nil, referrer: nil)?.place, "Bar Centrale")
        XCTAssertEqual(reviewTicketFor(outcome(), heldDate: heldDate("d1", place: "Cafe Krone"), referrer: nil)?.place, "Cafe Krone")
        XCTAssertEqual(reviewTicketFor(outcome(placeName: "  "), heldDate: heldDate("d1", place: "Cafe Krone"), referrer: nil)?.place,
                       "Cafe Krone")
        // Only when BOTH are absent does the subject read the fallback.
        let bare = try XCTUnwrap(reviewTicketFor(outcome(), heldDate: nil, referrer: nil))
        XCTAssertNil(bare.place)
        let utc = TimeZone(identifier: "UTC") ?? .current
        XCTAssertEqual(reviewSubjectOf(bare, account: 1, zone: utc, is24h: true).place, placeUnknown)
        let named = try XCTUnwrap(reviewTicketFor(withPlace, heldDate: nil, referrer: nil))
        XCTAssertEqual(reviewSubjectOf(named, account: 1, zone: utc, is24h: true).place, "Bar Centrale")
    }

    func testTheMeetTimeComesFromTheOutcomeInTheDevicesTwelveOrTwentyFourHourClock() throws {
        let route = try XCTUnwrap(reviewTicketFor(outcome(), heldDate: nil, referrer: nil))
        let utc = TimeZone(identifier: "UTC") ?? .current
        XCTAssertEqual(reviewSubjectOf(route, account: 1, zone: utc, is24h: true).time, "18:00")
        XCTAssertEqual(reviewSubjectOf(route, account: 1, zone: utc, is24h: false).time, "6:00 PM")
        var none = route
        none.meetAt = nil
        XCTAssertEqual(reviewSubjectOf(none, account: 1, zone: utc, is24h: true).time, timeUnknown)
    }

    func testTheReviewIsNotBlockedByARouteAnotherPathReplacedAndASentOneNeverReopens() {
        var once = ReviewOnce()
        XCTAssertFalse(once.inProgress("d1"))
        XCTAssertTrue(once.open("d1"))
        XCTAssertTrue(once.open("d1")) // replaced elsewhere, read again: it opens again (the same path value dedups a live one)
        XCTAssertTrue(once.inProgress("d1"))
        XCTAssertTrue(once.landed("d1"))
        XCTAssertFalse(once.landed("d1")) // the model's callback and the route's effect both report
        XCTAssertFalse(once.inProgress("d1"))
        XCTAssertFalse(once.open("d1")) // sent: never again
        XCTAssertTrue(once.open("d2")) // another date is its own
    }

    func testOpeningTheReviewMarksNothingSeenAndASuccessfulSendMarksItOnceThenLands() {
        var calls: [String] = []
        var landing = ReviewLanding()
        XCTAssertTrue(landing.open("d1"))
        XCTAssertTrue(landing.open("d1"))
        XCTAssertEqual(calls, []) // a re-read or a relaunch before the send returns to the review
        landing.sent("d1", markSeen: { calls.append("seen:\($0)") }, flow11: { calls.append("flow11") })
        XCTAssertEqual(calls, ["seen:d1", "flow11"]) // seen FIRST, then the slot
        landing.sent("d1", markSeen: { calls.append("seen:\($0)") }, flow11: { calls.append("flow11") })
        XCTAssertEqual(calls.count, 2) // once per date
        XCTAssertFalse(landing.open("d1"))
        landing.sent("d2", markSeen: { calls.append("seen:\($0)") }, flow11: { calls.append("flow11") })
        XCTAssertEqual(calls, ["seen:d1", "flow11", "seen:d2", "flow11"])
    }

    func testEveryNonNormalEndRoutesExactlyAsItDidBeforeTheReview() {
        // The decision the host makes first: no ticket, so `landAfterEnd` and `startReview` run as they always did.
        let variants: [ReviewVariant?] = [.unknown, nil]
        for variant in variants {
            for byYou in [true, false] {
                XCTAssertNil(reviewTicketFor(outcome(variant: variant, endedByYou: byYou), heldDate: nil, referrer: nil))
            }
        }
        XCTAssertFalse(outcome(variant: .normal, sent: true).reviewDue)
        XCTAssertTrue(outcome(variant: .normal, sent: false).reviewDue)
    }
}
