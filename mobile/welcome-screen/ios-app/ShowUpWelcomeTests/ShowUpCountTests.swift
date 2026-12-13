// ShowUpCountTests.swift
// ShowUp · the show-up record's pill: the dots and the number, as the reference's `ShowUpCount` (SHOWUP-212, R9)
//
// Android's `ShowUpCountTest.kt`, the same cases and values. `showUpPill` is the plain rule; the view is checked for
// its size and for what it must not be yet: a button (the info sheet it would open is Search 01's, not built).

import SwiftUI
import XCTest
@testable import ShowUpWelcome

@MainActor
final class ShowUpCountTests: XCTestCase {
    func testNoCountedDateIsNewWhateverTheConfirmedCountSays() {
        XCTAssertEqual(showUpPill(ShowUpRecord(confirmed: 0, counted: 0)), ShowUpPill(isNew: true, total: 0, filled: 0))
        XCTAssertEqual(showUpPill(ShowUpRecord(confirmed: 3, counted: 0)), ShowUpPill(isNew: true, total: 0, filled: 0))
    }

    func testFewerThanFiveCountedDatesDrawOnlyAsManyDotsAsDates() {
        XCTAssertEqual(showUpPill(ShowUpRecord(confirmed: 2, counted: 2)), ShowUpPill(isNew: false, total: 2, filled: 2))
        XCTAssertEqual(showUpPill(ShowUpRecord(confirmed: 0, counted: 1)), ShowUpPill(isNew: false, total: 1, filled: 0))
    }

    func testFourOfFive() {
        XCTAssertEqual(showUpPill(ShowUpRecord(confirmed: 4, counted: 5)), ShowUpPill(isNew: false, total: 5, filled: 4))
    }

    func testATotalPastFiveClampsToTheLastFiveAndTheFilledNeverPassTheTotal() {
        XCTAssertEqual(showUpPill(ShowUpRecord(confirmed: 7, counted: 9)), ShowUpPill(isNew: false, total: 5, filled: 5))
        XCTAssertEqual(showUpPill(ShowUpRecord(confirmed: 4, counted: 3)), ShowUpPill(isNew: false, total: 3, filled: 3))
    }

    func testAScreenReaderHearsTheSentence() {
        XCTAssertEqual(showUpPillDescription(showUpPill(ShowUpRecord(confirmed: 4, counted: 5))), "4 of 5 dates confirmed")
        XCTAssertEqual(showUpPillDescription(showUpPill(ShowUpRecord(confirmed: 0, counted: 0))), "New")
    }

    private func size(_ view: some View) -> CGSize {
        let controller = UIHostingController(rootView: view.environment(\.dynamicTypeSize, .large))
        return controller.sizeThatFits(in: CGSize(width: 390, height: 844))
    }

    func testThePillIsAsTallAsTheReferenceDrawsItNoTaller() {
        // `7 + 14 + 7` at 12 (the info glyph is fs + 2), `4 + 13 + 4` at 11.
        XCTAssertEqual(size(ShowUpRecordCount(record: ShowUpRecord(confirmed: 4, counted: 5), size: .sm)).height, 28, accuracy: 0.5)
        XCTAssertEqual(size(ShowUpRecordCount(record: ShowUpRecord(confirmed: 4, counted: 5), size: .xs)).height, 21, accuracy: 0.5)
        XCTAssertGreaterThan(size(ShowUpRecordCount(record: ShowUpRecord(confirmed: 4, counted: 5), size: .sm)).width, 0)
    }

    /// The pill at `width` in a hosting controller at `type`: what ViewThatFits kept.
    private func pillWidth(_ width: CGFloat, type: DynamicTypeSize) -> CGFloat {
        let view = ShowUpRecordCount(record: ShowUpRecord(confirmed: 4, counted: 5), size: .xs)
            .environment(\.dynamicTypeSize, type)
        return UIHostingController(rootView: view).sizeThatFits(in: CGSize(width: width, height: 844)).width
    }

    func testTheScalesStartAtTheReferenceAndEndAtTheSixtyPercentFloor() {
        XCTAssertEqual(showUpRecordScales.first, 1)
        XCTAssertEqual(showUpRecordScales.last, 0.6)
        XCTAssertEqual(showUpRecordScales, showUpRecordScales.sorted(by: >))
    }

    func testAtNormalSizeInAWideRowThePillIsItsNaturalWidthScaleOne() {
        XCTAssertEqual(pillWidth(390, type: .large), pillWidth(4000, type: .large), accuracy: 0.5)
    }

    func testAtTheLargestTextInARowNarrowerThanThePillItIsNotCutAndShrinksBetweenSixtyAndOneHundredPercent() {
        let natural = pillWidth(4000, type: .accessibility5)
        let room = natural * 0.85
        let squeezed = pillWidth(room, type: .accessibility5)
        XCTAssertLessThanOrEqual(squeezed, room + 0.5, "the pill fits the row: not cut")
        XCTAssertLessThan(squeezed, natural, "shrunk")
        XCTAssertGreaterThan(squeezed, natural * 0.6, "never under 60 %")
    }

    func testTheCountPillSearchKeepsIsUnchanged() {
        XCTAssertEqual(showUpCountLabel(4), "4 dates attended")
        XCTAssertEqual(showUpCountLabel(0), "New in the App")
    }
}
