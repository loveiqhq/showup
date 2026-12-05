// ReviewSegmentHeightTests.swift
// ShowUp · selecting an option never changes its row (SHOWUP-203). Android's `ReviewFitTest` segment-height rule, on the four
// `RatingSegment` cards alone.
//
// Every segment card is the same height whichever option is selected (within half a point) on every phone at every Dynamic Type
// size, and up to `.xLarge` (about 1.12, the step nearest to Android's 115 %) no option label wraps: each option publishes a
// one-line anchor only while it is drawn on one line, and a missing anchor fails by name. Four states cover every option of
// every card: nothing picked, the first option, the second, the third (a Yes / No card has two, so its fourth state is
// nothing picked again).
//
// WHY ITS OWN CLASS AND NOT WHOLE SCREENS. The first version laid out five whole screens per (phone, size): 1980 layouts of the
// longest view in the app, in one method, past the runner's ten minutes. Here one layout holds the four cards stacked, four
// states per (phone, size): 12 x 33 x 4 = 1584 small layouts in two methods of 792, a few seconds of view each plus the same
// 50 ms wait `DateFitTests` uses, about 2 to 3 minutes a method at 0.2 s a layout.
//
// A mutation proof (forcing a row to change height and watching this fail) is not possible without a Mac.

import XCTest
import SwiftUI
@testable import ShowUpWelcome

/// The four cards as the screen draws them (same labels, options, danger value and gutters), with `state` picking one option in
/// each: 0 nothing, 1 to 3 the option of that number where the card has one.
private struct SegmentCards: View {
    let state: Int

    private func pick(_ options: [String]) -> String? {
        state >= 1 && state - 1 < options.count ? options[state - 1] : nil
    }

    var body: some View {
        VStack(spacing: ReviewMetrics.columnGap) {
            RatingSegment(icon: .navigation, label: ReviewCopy.selfQuestion("Leonie"), options: ReviewCopy.attendanceOptions,
                          value: pick(ReviewCopy.attendanceOptions), onChange: { _ in },
                          dangerValue: ReviewCopy.no, anchor: FitAnchorID.reviewSegmentSelf)
            RatingSegment(icon: .user, label: ReviewCopy.partnerQuestion("Leonie"), options: ReviewCopy.attendanceOptions,
                          value: pick(ReviewCopy.attendanceOptions), onChange: { _ in },
                          dangerValue: ReviewCopy.no, anchor: FitAnchorID.reviewSegmentPartner)
            RatingSegment(icon: .mapPin, label: ReviewCopy.placeQuestion("Cafe Krone"), options: ReviewCopy.yesNoOptions,
                          value: pick(ReviewCopy.yesNoOptions), onChange: { _ in }, anchor: FitAnchorID.reviewSegmentPlace)
            RatingSegment(icon: .clock, label: ReviewCopy.timeQuestion("19:00"), options: ReviewCopy.yesNoOptions,
                          value: pick(ReviewCopy.yesNoOptions), onChange: { _ in }, anchor: FitAnchorID.reviewSegmentTime)
        }
        .padding(.horizontal, ReviewMetrics.gutter)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color.liqCream)
    }
}

/// The largest difference between the heights in `heights`; 0 for none.
func heightSpread(_ heights: [CGFloat]) -> CGFloat {
    guard let lo = heights.min(), let hi = heights.max() else { return 0 }
    return hi - lo
}

@MainActor
final class ReviewSegmentHeightTests: ReviewFitHarness {

    private static let cards: [(id: String, options: [String])] = [
        (FitAnchorID.reviewSegmentSelf, ReviewCopy.attendanceOptions),
        (FitAnchorID.reviewSegmentPartner, ReviewCopy.attendanceOptions),
        (FitAnchorID.reviewSegmentPlace, ReviewCopy.yesNoOptions),
        (FitAnchorID.reviewSegmentTime, ReviewCopy.yesNoOptions),
    ]

    /// Up to this size every label is on one line.
    private static let oneLineUpTo: Set<DynamicTypeSize> = [.xSmall, .small, .medium, .large, .xLarge]

    func testASegmentKeepsItsHeightWhicheverOptionIsSelectedFromXSmallToMedium() { sweepHeights([.xSmall, .small, .medium]) }
    func testASegmentKeepsItsHeightWhicheverOptionIsSelectedAtTheDefaultAndXLarge() { sweepHeights([.large, .xLarge, .xxLarge]) }
    func testASegmentKeepsItsHeightWhicheverOptionIsSelectedFromXXXLargeToAX2() {
        sweepHeights([.xxxLarge, .accessibility1, .accessibility2])
    }
    func testASegmentKeepsItsHeightWhicheverOptionIsSelectedFromAX3ToAX5() {
        sweepHeights([.accessibility3, .accessibility4, .accessibility5])
    }

    func testTheFourSweepsCoverEveryTypeSizeOnce() {
        let covered: [DynamicTypeSize] = [.xSmall, .small, .medium, .large, .xLarge, .xxLarge, .xxxLarge,
                                          .accessibility1, .accessibility2, .accessibility3, .accessibility4, .accessibility5]
        XCTAssertEqual(Set(covered), Set(DynamicTypeSize.allCases))
        XCTAssertEqual(covered.count, DynamicTypeSize.allCases.count)
    }

    func testTheSpreadHelperSeesAChangeOfHeight() {
        XCTAssertEqual(heightSpread([]), 0)
        XCTAssertEqual(heightSpread([44, 44, 44]), 0)
        XCTAssertEqual(heightSpread([44, 60.5, 44]), 16.5, accuracy: 0.001, "the 16 pt jump the 320 phone's selected On time had on Android")
    }

    private func sweepHeights(_ types: [DynamicTypeSize]) {
        var failures: [String] = []
        var measured = 0
        for type in types {
            for device in phones {
                var heights: [String: [CGFloat]] = [:]
                for state in 0...3 {
                    let f = layout(SegmentCards(state: state), on: device, type: type).frames
                    measured += 1
                    for (id, options) in Self.cards {
                        guard let card = f[id] else {
                            failures.append("\(device.described) @\(type) state \(state): \(id) is MISSING")
                            continue
                        }
                        heights[id, default: []].append(card.height)
                        guard Self.oneLineUpTo.contains(type) else { continue }
                        for option in options where f[SegmentOption.lineAnchorID(id, option)] == nil {
                            failures.append("\(device.described) @\(type) state \(state): '\(option)' in \(id) WRAPS or is missing")
                        }
                    }
                }
                for (id, _) in Self.cards {
                    let seen = heights[id] ?? []
                    if seen.count != 4 { failures.append("\(device.described) @\(type): \(id) measured in \(seen.count) of 4 states") }
                    if heightSpread(seen) > 0.5 {
                        failures.append("\(device.described) @\(type) \(id) CHANGES HEIGHT WITH THE SELECTION: \(seen)")
                    }
                }
            }
        }
        XCTAssertEqual(measured, types.count * phones.count * 4, "every layout was measured")
        XCTAssertTrue(failures.isEmpty, "\(failures.count) problems: " + failures.prefix(40).joined(separator: " | "))
    }
}
