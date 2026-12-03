// RatingSegmentScaleTests.swift
// ShowUp · the size a segment option's label is drawn at (SHOWUP-203). Android's `RatingSegmentScaleTest.kt`, case for case.
//
// The numbers are Manrope Bold 14: `On time` is 53.06 wide, the option is (width - 32 - 28 - 10 - 12) / 3 wide.

import XCTest
@testable import ShowUpWelcome

final class RatingSegmentScaleTests: XCTestCase {

    private func option(_ screenWidth: CGFloat) -> CGFloat { (screenWidth - 32 - 28 - 10 - 12) / 3 }

    func testAt320WideAndTheDefaultTypeOnTimeShrinksToAbout0967SoItFitsOneLineWithTheCheck() {
        XCTAssertEqual(option(320), 79.33, accuracy: 0.01)
        XCTAssertEqual(segmentLabelScale(buttonWidth: option(320), labelWidth: 53.06), 0.967, accuracy: 0.002)
    }

    func testAt360WideTheLabelIsUntouchedAt115TypeTooAndAt13TypeItShrinks() {
        XCTAssertEqual(segmentLabelScale(buttonWidth: option(360), labelWidth: 53.06), 1)
        XCTAssertEqual(segmentLabelScale(buttonWidth: option(360), labelWidth: 53.06 * 1.15), 1)
        XCTAssertLessThan(segmentLabelScale(buttonWidth: option(360), labelWidth: 53.06 * 1.3), 1)
    }

    func testTheScaleNeverGoesBelowThe08FloorWhateverTheWidthOrTheType() {
        XCTAssertEqual(segmentLabelScale(buttonWidth: option(320), labelWidth: 53.06 * 2), 0.8)
        XCTAssertEqual(segmentLabelScale(buttonWidth: 10, labelWidth: 53.06), 0.8)
        XCTAssertEqual(segmentLabelScale(buttonWidth: 0, labelWidth: 53.06), 0.8)
    }

    func testAnEmptyLabelAndALabelThatExactlyFitsAreUntouched() {
        XCTAssertEqual(segmentLabelScale(buttonWidth: option(320), labelWidth: 0), 1)
        XCTAssertEqual(segmentLabelScale(buttonWidth: option(320), labelWidth: option(320) - segmentFixed), 1)
    }

    func testTheRoomIsAlwaysCountedForThePaddingTheCheckAndTheGap() {
        XCTAssertEqual(segmentFixed, 4 + 4 + 14 + 6)
        XCTAssertEqual(segmentFloor, 0.8)
        // 320 wide: 79.33 - 28 = 51.33 of room, which `On time` (53.06) does not fit at its size and fits at 0.967 of it.
        let available = option(320) - segmentFixed
        XCTAssertEqual(53.06 * segmentLabelScale(buttonWidth: option(320), labelWidth: 53.06), available, accuracy: 0.01)
    }
}
