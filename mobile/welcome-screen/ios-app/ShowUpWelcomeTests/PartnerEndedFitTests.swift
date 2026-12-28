// PartnerEndedFitTests.swift
// ShowUp · Date 08's frames A to E, Date 09's five cases and Date 12's three on every phone at every Dynamic Type size
// (SHOWUP-217 to 219). Android's `PartnerEndedFitTest.kt`, frame for frame.
//
// Each frame on every phone of `fitDevices` and `edgeFitDevices` at all twelve Dynamic Type sizes, xSmall to AX5, under the
// shared checks (every touch area 44 both ways, and here exactly one: the CTA) and these tickets' own. Every frame is on
// `ProofOutcomeScreen`, whose CTA is PINNED under the scrolling hero and rows: the CTA is drawn, inside the screen's width,
// wholly inside the safe area with 6 above the foot, 14 below the scroll region, and so tappable without a scroll; where the
// content fits, the CTA sits at the foot. On 375 x 667 at the default size only Date 08's E may scroll
// (`testOnlyEScrollsOn375x667`); what each frame measures there is attached to the run (`XCTAttachment`).
//
// THE RUNNER CUTS A TEST OFF AT TEN MINUTES (the 8 Nov 2026 CI runs), so the sweep is cut small: each frame and variant
// (shipped; with flow 10 where it differs) times six pairs of two Dynamic Type sizes, every layout inside an
// `autoreleasepool`.

import XCTest
import SwiftUI
@testable import ShowUpWelcome

@MainActor
final class PartnerEndedFitTests: XCTestCase {

    private final class Sink {
        var frames: [String: CGRect] = [:]
        var taps: [FitTap] = []
        func record(_ value: [String: CGRect]) -> Bool {
            frames = value
            return true
        }
        func record(taps value: [FitTap]) -> Bool {
            taps = value
            return true
        }
    }

    private struct Shot {
        let frames: [String: CGRect]
        let taps: [FitTap]
    }

    private func layout(_ view: some View, on device: FitDevice, type: DynamicTypeSize) -> Shot {
        autoreleasepool { shot(view, on: device, type: type) }
    }

    private func shot(_ view: some View, on device: FitDevice, type: DynamicTypeSize) -> Shot {
        let sink = Sink()
        let root = view
            .environment(\.dynamicTypeSize, type)
            .overlayPreferenceValue(FitFrameKey.self) { frames in
                let _ = sink.record(frames)
                Color.clear
            }
            .overlayPreferenceValue(FitTapKey.self) { taps in
                let _ = sink.record(taps: taps)
                Color.clear
            }
        let controller = UIHostingController(rootView: root)
        controller.overrideUserInterfaceStyle = .light
        let window = FixedInsetWindow(frame: CGRect(x: 0, y: 0, width: device.width, height: device.height))
        window.fixedInsets = UIEdgeInsets(top: device.top, left: 0, bottom: device.bottom, right: 0)
        window.rootViewController = controller
        window.isHidden = false
        window.layoutIfNeeded()
        controller.view.setNeedsLayout()
        controller.view.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        controller.view.layoutIfNeeded()
        window.isHidden = true
        window.rootViewController = nil
        return Shot(frames: sink.frames, taps: sink.taps)
    }

    private var phones: [FitDevice] { fitDevices + edgeFitDevices }

    /// Two Dynamic Type sizes a test, every size once.
    private static let pairs: [[DynamicTypeSize]] = [
        [.xSmall, .small], [.medium, .large], [.xLarge, .xxLarge],
        [.xxxLarge, .accessibility1], [.accessibility2, .accessibility3], [.accessibility4, .accessibility5],
    ]

    /// The longer of the two clocks the sub can carry (Android's `MEET`).
    private let meet = "7:00 PM"

    /// The shipped variant (`reviews: false`) and the one flow 10 turns on are both swept: `reviews` is the second sweep.
    private func screen(_ payload: PartnerScreen, _ endCase: EndCase? = nil, reviews: Bool = false) -> some View {
        PartnerEndedScreen(screen: payload, name: "Leonie", photoURL: nil, meetTime: meet, reviews: reviews, endCase: endCase)
    }

    // MARK: the rules

    /// Every touch area at least 44 both ways, and only one of them: Proceed to review is the screen's one control.
    private func tapFailures(_ shot: Shot, _ tag: String) -> [String] {
        var failures: [String] = []
        let areas = shot.taps.filter { $0.frame.width > 0 && $0.frame.height > 0 }
        if areas.count != 1 { failures.append("\(tag): \(areas.count) touch areas, the CTA must be the only one") }
        for tap in areas where tap.frame.width < 43.5 || tap.frame.height < 43.5 {
            failures.append("\(tag): a touch area \(tap.frame.width) x \(tap.frame.height) at \(tap.frame.origin), under 44")
        }
        return failures
    }

    private func failures(_ shot: Shot, _ payload: PartnerScreen, _ endCase: EndCase? = nil, on device: FitDevice, type: DynamicTypeSize) -> [String] {
        let f = shot.frames
        let tag = "\(payload.rawValue) \(endCase?.rawValue ?? "") \(device.described) @\(type)"
        var found = tapFailures(shot, tag)
        guard let cta = f[FitAnchorID.proofCta], f[FitAnchorID.proofRows] != nil,
              let column = f[FitAnchorID.proofColumn], let viewport = f[FitAnchorID.proofViewport] else {
            return found + ["\(tag): the CTA, the rows, the column or the viewport is NOT DRAWN"]
        }
        if cta.minX < -0.5 || cta.maxX > device.width + 0.5 {
            found.append("\(tag): the CTA is off the side (\(cta.minX)...\(cta.maxX))")
        }
        if abs(column.minY - viewport.minY) > 0.75 {
            found.append("\(tag): the column does NOT START AT THE TOP (column \(column.minY), viewport \(viewport.minY))")
        }
        // Pinned CTA: wholly inside the safe area, 6 above its foot, 14 under the scroll region.
        let foot = CGFloat(device.height) - CGFloat(device.bottom)
        if cta.minY < -0.75 || cta.maxY + 6 > foot + 0.75 {
            found.append("\(tag): the CTA is NOT FULLY VISIBLE (CTA \(cta.minY)...\(cta.maxY), the safe area ends \(foot) less 6)")
        }
        if cta.minY < viewport.maxY + 14 - 0.75 {
            found.append("\(tag): the CTA is OVER THE SCROLL REGION (region ends \(viewport.maxY), CTA starts \(cta.minY))")
        }
        if column.height <= viewport.height + 0.75, abs(foot - 6 - cta.maxY) > 0.75 {
            found.append("\(tag): the CTA is NOT AT THE FOOT where the content fits (CTA ends \(cta.maxY), foot \(foot))")
        }
        return found
    }

    /// One entry per kind of problem, with how often it came and its first case.
    private func summary(_ failures: [String]) -> String {
        var order: [String] = []
        var seen: [String: (count: Int, first: String)] = [:]
        for failure in failures {
            let detail = failure.split(separator: ":", maxSplits: 1).last.map(String.init) ?? failure
            let kind = detail.replacingOccurrences(of: "[0-9.]+", with: "#", options: .regularExpression)
            if let entry = seen[kind] {
                seen[kind] = (entry.count + 1, entry.first)
            } else {
                seen[kind] = (1, failure)
                order.append(kind)
            }
        }
        return order.prefix(30).compactMap { kind in seen[kind].map { "\($0.count) x \($0.first)" } }
            .joined(separator: " · ")
    }

    private func sweep(_ payload: PartnerScreen, _ types: [DynamicTypeSize], reviews: Bool = false, endCase: EndCase? = nil) {
        var found: [String] = []
        for type in types {
            for device in phones {
                found += failures(layout(screen(payload, endCase, reviews: reviews), on: device, type: type), payload, endCase,
                                  on: device, type: type)
            }
        }
        XCTAssertTrue(found.isEmpty, "\(payload.rawValue) \(endCase?.rawValue ?? "") (reviews \(reviews)): \(found.count) problems: " + summary(found))
    }

    private func sweep(_ endCase: EndCase, _ pair: Int, reviews: Bool = false) {
        sweep(endCase.screen, Self.pairs[pair], reviews: reviews, endCase: endCase)
    }

    // MARK: the sweeps -- every screen and variant times six pairs of sizes

    func testAIsCleanOnEveryPhoneAtXSmallAndSmall() { sweep(.endedNotConfirmed, Self.pairs[0]) }
    func testAIsCleanOnEveryPhoneAtMediumAndTheDefault() { sweep(.endedNotConfirmed, Self.pairs[1]) }
    func testAIsCleanOnEveryPhoneAtXLargeAndXXLarge() { sweep(.endedNotConfirmed, Self.pairs[2]) }
    func testAIsCleanOnEveryPhoneAtXXXLargeAndAX1() { sweep(.endedNotConfirmed, Self.pairs[3]) }
    func testAIsCleanOnEveryPhoneAtAX2AndAX3() { sweep(.endedNotConfirmed, Self.pairs[4]) }
    func testAIsCleanOnEveryPhoneAtAX4AndAX5() { sweep(.endedNotConfirmed, Self.pairs[5]) }

    func testBIsCleanOnEveryPhoneAtXSmallAndSmall() { sweep(.endedDidntFind, Self.pairs[0]) }
    func testBIsCleanOnEveryPhoneAtMediumAndTheDefault() { sweep(.endedDidntFind, Self.pairs[1]) }
    func testBIsCleanOnEveryPhoneAtXLargeAndXXLarge() { sweep(.endedDidntFind, Self.pairs[2]) }
    func testBIsCleanOnEveryPhoneAtXXXLargeAndAX1() { sweep(.endedDidntFind, Self.pairs[3]) }
    func testBIsCleanOnEveryPhoneAtAX2AndAX3() { sweep(.endedDidntFind, Self.pairs[4]) }
    func testBIsCleanOnEveryPhoneAtAX4AndAX5() { sweep(.endedDidntFind, Self.pairs[5]) }

    func testCIsCleanOnEveryPhoneAtXSmallAndSmall() { sweep(.endedMet, Self.pairs[0]) }
    func testCIsCleanOnEveryPhoneAtMediumAndTheDefault() { sweep(.endedMet, Self.pairs[1]) }
    func testCIsCleanOnEveryPhoneAtXLargeAndXXLarge() { sweep(.endedMet, Self.pairs[2]) }
    func testCIsCleanOnEveryPhoneAtXXXLargeAndAX1() { sweep(.endedMet, Self.pairs[3]) }
    func testCIsCleanOnEveryPhoneAtAX2AndAX3() { sweep(.endedMet, Self.pairs[4]) }
    func testCIsCleanOnEveryPhoneAtAX4AndAX5() { sweep(.endedMet, Self.pairs[5]) }
    func testCWithFlow10IsCleanOnEveryPhoneAtXSmallAndSmall() { sweep(.endedMet, Self.pairs[0], reviews: true) }
    func testCWithFlow10IsCleanOnEveryPhoneAtMediumAndTheDefault() { sweep(.endedMet, Self.pairs[1], reviews: true) }
    func testCWithFlow10IsCleanOnEveryPhoneAtXLargeAndXXLarge() { sweep(.endedMet, Self.pairs[2], reviews: true) }
    func testCWithFlow10IsCleanOnEveryPhoneAtXXXLargeAndAX1() { sweep(.endedMet, Self.pairs[3], reviews: true) }
    func testCWithFlow10IsCleanOnEveryPhoneAtAX2AndAX3() { sweep(.endedMet, Self.pairs[4], reviews: true) }
    func testCWithFlow10IsCleanOnEveryPhoneAtAX4AndAX5() { sweep(.endedMet, Self.pairs[5], reviews: true) }

    func testDIsCleanOnEveryPhoneAtXSmallAndSmall() { sweep(.confirmedYou, Self.pairs[0]) }
    func testDIsCleanOnEveryPhoneAtMediumAndTheDefault() { sweep(.confirmedYou, Self.pairs[1]) }
    func testDIsCleanOnEveryPhoneAtXLargeAndXXLarge() { sweep(.confirmedYou, Self.pairs[2]) }
    func testDIsCleanOnEveryPhoneAtXXXLargeAndAX1() { sweep(.confirmedYou, Self.pairs[3]) }
    func testDIsCleanOnEveryPhoneAtAX2AndAX3() { sweep(.confirmedYou, Self.pairs[4]) }
    func testDIsCleanOnEveryPhoneAtAX4AndAX5() { sweep(.confirmedYou, Self.pairs[5]) }
    func testDWithFlow10IsCleanOnEveryPhoneAtXSmallAndSmall() { sweep(.confirmedYou, Self.pairs[0], reviews: true) }
    func testDWithFlow10IsCleanOnEveryPhoneAtMediumAndTheDefault() { sweep(.confirmedYou, Self.pairs[1], reviews: true) }
    func testDWithFlow10IsCleanOnEveryPhoneAtXLargeAndXXLarge() { sweep(.confirmedYou, Self.pairs[2], reviews: true) }
    func testDWithFlow10IsCleanOnEveryPhoneAtXXXLargeAndAX1() { sweep(.confirmedYou, Self.pairs[3], reviews: true) }
    func testDWithFlow10IsCleanOnEveryPhoneAtAX2AndAX3() { sweep(.confirmedYou, Self.pairs[4], reviews: true) }
    func testDWithFlow10IsCleanOnEveryPhoneAtAX4AndAX5() { sweep(.confirmedYou, Self.pairs[5], reviews: true) }

    func testEIsCleanOnEveryPhoneAtXSmallAndSmall() { sweep(.endedUncomfortable, Self.pairs[0]) }
    func testEIsCleanOnEveryPhoneAtMediumAndTheDefault() { sweep(.endedUncomfortable, Self.pairs[1]) }
    func testEIsCleanOnEveryPhoneAtXLargeAndXXLarge() { sweep(.endedUncomfortable, Self.pairs[2]) }
    func testEIsCleanOnEveryPhoneAtXXXLargeAndAX1() { sweep(.endedUncomfortable, Self.pairs[3]) }
    func testEIsCleanOnEveryPhoneAtAX2AndAX3() { sweep(.endedUncomfortable, Self.pairs[4]) }
    func testEIsCleanOnEveryPhoneAtAX4AndAX5() { sweep(.endedUncomfortable, Self.pairs[5]) }
    func testEWithFlow10IsCleanOnEveryPhoneAtXSmallAndSmall() { sweep(.endedUncomfortable, Self.pairs[0], reviews: true) }
    func testEWithFlow10IsCleanOnEveryPhoneAtMediumAndTheDefault() { sweep(.endedUncomfortable, Self.pairs[1], reviews: true) }
    func testEWithFlow10IsCleanOnEveryPhoneAtXLargeAndXXLarge() { sweep(.endedUncomfortable, Self.pairs[2], reviews: true) }
    func testEWithFlow10IsCleanOnEveryPhoneAtXXXLargeAndAX1() { sweep(.endedUncomfortable, Self.pairs[3], reviews: true) }
    func testEWithFlow10IsCleanOnEveryPhoneAtAX2AndAX3() { sweep(.endedUncomfortable, Self.pairs[4], reviews: true) }
    func testEWithFlow10IsCleanOnEveryPhoneAtAX4AndAX5() { sweep(.endedUncomfortable, Self.pairs[5], reviews: true) }

    func testNineAIsCleanOnEveryPhoneAtXSmallAndSmall() { sweep(.met, 0) }
    func testNineAIsCleanOnEveryPhoneAtMediumAndTheDefault() { sweep(.met, 1) }
    func testNineAIsCleanOnEveryPhoneAtXLargeAndXXLarge() { sweep(.met, 2) }
    func testNineAIsCleanOnEveryPhoneAtXXXLargeAndAX1() { sweep(.met, 3) }
    func testNineAIsCleanOnEveryPhoneAtAX2AndAX3() { sweep(.met, 4) }
    func testNineAIsCleanOnEveryPhoneAtAX4AndAX5() { sweep(.met, 5) }

    func testNineAWithFlow10IsCleanOnEveryPhoneAtXSmallAndSmall() { sweep(.met, 0, reviews: true) }
    func testNineAWithFlow10IsCleanOnEveryPhoneAtMediumAndTheDefault() { sweep(.met, 1, reviews: true) }
    func testNineAWithFlow10IsCleanOnEveryPhoneAtXLargeAndXXLarge() { sweep(.met, 2, reviews: true) }
    func testNineAWithFlow10IsCleanOnEveryPhoneAtXXXLargeAndAX1() { sweep(.met, 3, reviews: true) }
    func testNineAWithFlow10IsCleanOnEveryPhoneAtAX2AndAX3() { sweep(.met, 4, reviews: true) }
    func testNineAWithFlow10IsCleanOnEveryPhoneAtAX4AndAX5() { sweep(.met, 5, reviews: true) }

    func testNineBIsCleanOnEveryPhoneAtXSmallAndSmall() { sweep(.both, 0) }
    func testNineBIsCleanOnEveryPhoneAtMediumAndTheDefault() { sweep(.both, 1) }
    func testNineBIsCleanOnEveryPhoneAtXLargeAndXXLarge() { sweep(.both, 2) }
    func testNineBIsCleanOnEveryPhoneAtXXXLargeAndAX1() { sweep(.both, 3) }
    func testNineBIsCleanOnEveryPhoneAtAX2AndAX3() { sweep(.both, 4) }
    func testNineBIsCleanOnEveryPhoneAtAX4AndAX5() { sweep(.both, 5) }

    func testNineBWithFlow10IsCleanOnEveryPhoneAtXSmallAndSmall() { sweep(.both, 0, reviews: true) }
    func testNineBWithFlow10IsCleanOnEveryPhoneAtMediumAndTheDefault() { sweep(.both, 1, reviews: true) }
    func testNineBWithFlow10IsCleanOnEveryPhoneAtXLargeAndXXLarge() { sweep(.both, 2, reviews: true) }
    func testNineBWithFlow10IsCleanOnEveryPhoneAtXXXLargeAndAX1() { sweep(.both, 3, reviews: true) }
    func testNineBWithFlow10IsCleanOnEveryPhoneAtAX2AndAX3() { sweep(.both, 4, reviews: true) }
    func testNineBWithFlow10IsCleanOnEveryPhoneAtAX4AndAX5() { sweep(.both, 5, reviews: true) }

    func testNineCIsCleanOnEveryPhoneAtXSmallAndSmall() { sweep(.you, 0) }
    func testNineCIsCleanOnEveryPhoneAtMediumAndTheDefault() { sweep(.you, 1) }
    func testNineCIsCleanOnEveryPhoneAtXLargeAndXXLarge() { sweep(.you, 2) }
    func testNineCIsCleanOnEveryPhoneAtXXXLargeAndAX1() { sweep(.you, 3) }
    func testNineCIsCleanOnEveryPhoneAtAX2AndAX3() { sweep(.you, 4) }
    func testNineCIsCleanOnEveryPhoneAtAX4AndAX5() { sweep(.you, 5) }

    func testNineCWithFlow10IsCleanOnEveryPhoneAtXSmallAndSmall() { sweep(.you, 0, reviews: true) }
    func testNineCWithFlow10IsCleanOnEveryPhoneAtMediumAndTheDefault() { sweep(.you, 1, reviews: true) }
    func testNineCWithFlow10IsCleanOnEveryPhoneAtXLargeAndXXLarge() { sweep(.you, 2, reviews: true) }
    func testNineCWithFlow10IsCleanOnEveryPhoneAtXXXLargeAndAX1() { sweep(.you, 3, reviews: true) }
    func testNineCWithFlow10IsCleanOnEveryPhoneAtAX2AndAX3() { sweep(.you, 4, reviews: true) }
    func testNineCWithFlow10IsCleanOnEveryPhoneAtAX4AndAX5() { sweep(.you, 5, reviews: true) }

    func testNineDIsCleanOnEveryPhoneAtXSmallAndSmall() { sweep(.other, 0) }
    func testNineDIsCleanOnEveryPhoneAtMediumAndTheDefault() { sweep(.other, 1) }
    func testNineDIsCleanOnEveryPhoneAtXLargeAndXXLarge() { sweep(.other, 2) }
    func testNineDIsCleanOnEveryPhoneAtXXXLargeAndAX1() { sweep(.other, 3) }
    func testNineDIsCleanOnEveryPhoneAtAX2AndAX3() { sweep(.other, 4) }
    func testNineDIsCleanOnEveryPhoneAtAX4AndAX5() { sweep(.other, 5) }

    func testNineEIsCleanOnEveryPhoneAtXSmallAndSmall() { sweep(.nobody, 0) }
    func testNineEIsCleanOnEveryPhoneAtMediumAndTheDefault() { sweep(.nobody, 1) }
    func testNineEIsCleanOnEveryPhoneAtXLargeAndXXLarge() { sweep(.nobody, 2) }
    func testNineEIsCleanOnEveryPhoneAtXXXLargeAndAX1() { sweep(.nobody, 3) }
    func testNineEIsCleanOnEveryPhoneAtAX2AndAX3() { sweep(.nobody, 4) }
    func testNineEIsCleanOnEveryPhoneAtAX4AndAX5() { sweep(.nobody, 5) }

    func testTwelveAIsCleanOnEveryPhoneAtXSmallAndSmall() { sweep(.goneBeforeMeet, 0) }
    func testTwelveAIsCleanOnEveryPhoneAtMediumAndTheDefault() { sweep(.goneBeforeMeet, 1) }
    func testTwelveAIsCleanOnEveryPhoneAtXLargeAndXXLarge() { sweep(.goneBeforeMeet, 2) }
    func testTwelveAIsCleanOnEveryPhoneAtXXXLargeAndAX1() { sweep(.goneBeforeMeet, 3) }
    func testTwelveAIsCleanOnEveryPhoneAtAX2AndAX3() { sweep(.goneBeforeMeet, 4) }
    func testTwelveAIsCleanOnEveryPhoneAtAX4AndAX5() { sweep(.goneBeforeMeet, 5) }

    func testTwelveBIsCleanOnEveryPhoneAtXSmallAndSmall() { sweep(.goneHere, 0) }
    func testTwelveBIsCleanOnEveryPhoneAtMediumAndTheDefault() { sweep(.goneHere, 1) }
    func testTwelveBIsCleanOnEveryPhoneAtXLargeAndXXLarge() { sweep(.goneHere, 2) }
    func testTwelveBIsCleanOnEveryPhoneAtXXXLargeAndAX1() { sweep(.goneHere, 3) }
    func testTwelveBIsCleanOnEveryPhoneAtAX2AndAX3() { sweep(.goneHere, 4) }
    func testTwelveBIsCleanOnEveryPhoneAtAX4AndAX5() { sweep(.goneHere, 5) }

    func testTwelveCIsCleanOnEveryPhoneAtXSmallAndSmall() { sweep(.goneNotHere, 0) }
    func testTwelveCIsCleanOnEveryPhoneAtMediumAndTheDefault() { sweep(.goneNotHere, 1) }
    func testTwelveCIsCleanOnEveryPhoneAtXLargeAndXXLarge() { sweep(.goneNotHere, 2) }
    func testTwelveCIsCleanOnEveryPhoneAtXXXLargeAndAX1() { sweep(.goneNotHere, 3) }
    func testTwelveCIsCleanOnEveryPhoneAtAX2AndAX3() { sweep(.goneNotHere, 4) }
    func testTwelveCIsCleanOnEveryPhoneAtAX4AndAX5() { sweep(.goneNotHere, 5) }

    /// Every frame, both variants: Date 08's five and the eight closed cases.
    private var everyFrame: [(PartnerScreen, EndCase?)] {
        let date08: [(PartnerScreen, EndCase?)] = PartnerScreen.allCases.filter { $0 != .dateTimedOut && $0 != .datePartnerAccountGone }.map { ($0, nil) }
        let closedCases: [(PartnerScreen, EndCase?)] = EndCase.allCases.map { ($0.screen, $0) }
        return date08 + closedCases
    }

    /// Only Date 08's E may scroll on 375 x 667 at the default size, in both variants. What each measures is attached to the run.
    func testOnlyEScrollsOn375x667() throws {
        let phone = try XCTUnwrap(fitDevices.first { $0.width == 375 && $0.height == 667 })
        var scrolling: [String] = []
        var lines: [String] = []
        for (payload, endCase) in everyFrame {
            for reviews in [false, true] {
                let tag = "\(payload.rawValue) \(endCase?.rawValue ?? "") reviews \(reviews)"
                let f = layout(screen(payload, endCase, reviews: reviews), on: phone, type: .large).frames
                guard let cta = f[FitAnchorID.proofCta], let column = f[FitAnchorID.proofColumn],
                      let viewport = f[FitAnchorID.proofViewport] else {
                    scrolling.append("\(tag): not drawn")
                    continue
                }
                let scrolls = column.height > viewport.height + 0.75
                lines.append("\(tag): CTA bottom \(cta.maxY), content \(column.height) in a region \(viewport.height), scrolls: \(scrolls)")
                if scrolls, payload != .endedUncomfortable { scrolling.append(lines[lines.count - 1]) }
            }
        }
        let attachment = XCTAttachment(string: lines.joined(separator: "\n"))
        attachment.name = "partner-ended-scroll"
        attachment.lifetime = .keepAlways
        add(attachment)
        XCTAssertTrue(scrolling.isEmpty, "these need a scroll on 375 x 667: \(scrolling)")
    }

    func testTheSixPairsCoverEveryTypeSize() {
        XCTAssertEqual(Set(Self.pairs.flatMap { $0 }), Set(DynamicTypeSize.allCases))
        XCTAssertEqual(Self.pairs.flatMap { $0 }.count, DynamicTypeSize.allCases.count)
    }
}
