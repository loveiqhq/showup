// ReviewFitTests.swift
// ShowUp · Review 01 on every phone at every Dynamic Type size, in three classes (SHOWUP-203). The harness and every rule are in
// `ReviewFitHarness.swift`; this file only chooses which sizes each class sweeps.
//
// THE CI CUT. A long iOS test class is cut off at about ten minutes and exits 65 with every test passing (CI watch notes). One
// class of twelve sizes was 9 frames x 33 phones x 12 sizes = 3564 layouts. Each layout is a hosted window plus the harness's
// 50 ms run-loop wait (the value `DateFitTests` uses), which I take as at most 0.25 s all in on a loaded runner; each class
// below is 9 x 33 x 4 = 1188 layouts, about 5 minutes at that bound and about 2 at the 0.1 s I expect, and the three are
// near-equal in cost by construction (four sizes each, two test methods of two sizes). The type sizes are grouped small to
// large, so the AX group, whose layouts are the tallest, carries no more layouts than the others.

import XCTest
import SwiftUI
@testable import ShowUpWelcome

/// xSmall to large.
@MainActor
final class ReviewFitSmallTypeTests: ReviewFitHarness {
    static let sizes: [DynamicTypeSize] = [.xSmall, .small, .medium, .large]

    func testEveryStateOfReview01IsCleanAtXSmallAndSmall() { sweep([.xSmall, .small]) }
    func testEveryStateOfReview01IsCleanAtMediumAndTheDefault() { sweep([.medium, .large]) }

    /// The three classes together sweep every type size there is, once.
    func testTheThreeFitClassesCoverEveryTypeSizeOnce() {
        let all = ReviewFitSmallTypeTests.sizes + ReviewFitMidTypeTests.sizes + ReviewFitLargeTypeTests.sizes
        XCTAssertEqual(all.count, DynamicTypeSize.allCases.count)
        XCTAssertEqual(Set(all), Set(DynamicTypeSize.allCases))
    }

    // MARK: the harness can fail

    /// A rule that cannot fail proves nothing: a frame that must show the charms, given a screen without them, must be
    /// reported, and so must a frame that must NOT show them, given a screen with them.
    func testTheHarnessReportsAMissingPartAndAPartDrawnWhenNotShown() {
        let device = phones.first { $0.width == 390 } ?? phones[0]
        let wanted = Frame(label: "tallest expected", ui: ReviewSamples.vibeThree, rest: true, charms: true, hint: false, error: false)
        let missing = problems(wanted, device, .large)
        XCTAssertTrue(missing.contains { $0.contains("the charm grid is MISSING") }, "\(missing)")
        let unwanted = Frame(label: "vibe 3 expected", ui: ReviewSamples.tallest, rest: true, charms: false, hint: true, error: false)
        let extra = problems(unwanted, device, .large)
        XCTAssertTrue(extra.contains { $0.contains("the charm grid is DRAWN WHEN NOT SHOWN") }, "\(extra)")
        // And the real frame on the same phone is clean: the two reports above are the harness's, not the screen's.
        let real = Frame(label: "tallest", ui: ReviewSamples.tallest, rest: true, charms: true, hint: true, error: false,
                         placeInput: true, timeInput: true)
        XCTAssertEqual(problems(real, device, .large), [])
    }
}

/// xLarge to AX1.
@MainActor
final class ReviewFitMidTypeTests: ReviewFitHarness {
    static let sizes: [DynamicTypeSize] = [.xLarge, .xxLarge, .xxxLarge, .accessibility1]

    func testEveryStateOfReview01IsCleanAtXLargeAndXXLarge() { sweep([.xLarge, .xxLarge]) }
    func testEveryStateOfReview01IsCleanAtXXXLargeAndAX1() { sweep([.xxxLarge, .accessibility1]) }
}

/// AX2 to AX5.
@MainActor
final class ReviewFitLargeTypeTests: ReviewFitHarness {
    static let sizes: [DynamicTypeSize] = [.accessibility2, .accessibility3, .accessibility4, .accessibility5]

    func testEveryStateOfReview01IsCleanAtAX2AndAX3() { sweep([.accessibility2, .accessibility3]) }
    func testEveryStateOfReview01IsCleanAtAX4AndAX5() { sweep([.accessibility4, .accessibility5]) }
}
