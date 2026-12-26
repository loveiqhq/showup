// PartnerEndedFitTests.swift
// ShowUp · Date 08's frames A to E and Date 09 on every phone at every Dynamic Type size (SHOWUP-217, SHOWUP-200).
// Android's `PartnerEndedFitTest.kt`, frame for frame. A to E are `ProofOutcomeScreen`'s anchors (`proof...`), Date 09's
// its own (`partnerEnded...`).
//
// Each payload on every phone of `fitDevices` and `edgeFitDevices` at all twelve Dynamic Type sizes, xSmall to AX5,
// under the shared checks (every touch area 44 both ways, and here exactly one: the CTA) and this ticket's own (R5,
// ruling R-b):
//
//  - A to E (on `ProofOutcomeScreen`, whose CTA is PINNED under the scrolling hero and rows): the CTA is drawn, inside the
//    screen's width, wholly inside the safe area with 6 above the foot, 14 below the scroll region, and so tappable without a
//    scroll; where the content fits, the CTA sits at the foot;
//  - Date 09 (its own layout): the CTA lies below the last row with 14 between them and is the column's last item, 6 above its
//    end, so scrolling to the end reaches it;
//  - on 375 x 667 at the default size A, B, C, D and Date 09 need no scroll; only E may (`testOnlyEScrollsOn375x667`).
//
// What E measures there is attached to the run (`XCTAttachment`).
//
// THE RUNNER CUTS A TEST OFF AT TEN MINUTES (the 8 Nov 2026 CI runs), so the sweep is cut small: each screen and variant
// (shipped; with flow 10 for C, D and E) times six pairs of two Dynamic Type sizes, every layout inside an
// `autoreleasepool`. That is 54 tests, none longer than the old 36 were.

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
    private func screen(_ payload: PartnerScreen, reviews: Bool = false) -> some View {
        PartnerEndedScreen(screen: payload, name: "Leonie", photoURL: nil, meetTime: meet, reviews: reviews)
    }

    private struct Ids {
        let cta: String
        let rows: String
        let column: String
        let viewport: String
    }

    private func ids(_ payload: PartnerScreen) -> Ids {
        isOutcomeFrame(payload)
            ? Ids(cta: FitAnchorID.proofCta, rows: FitAnchorID.proofRows, column: FitAnchorID.proofColumn,
                  viewport: FitAnchorID.proofViewport)
            : Ids(cta: FitAnchorID.partnerEndedCta, rows: FitAnchorID.partnerEndedRows, column: FitAnchorID.partnerEndedColumn,
                  viewport: FitAnchorID.partnerEndedViewport)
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

    private func failures(_ shot: Shot, _ payload: PartnerScreen, on device: FitDevice, type: DynamicTypeSize) -> [String] {
        let f = shot.frames
        let id = ids(payload)
        let tag = "\(payload.rawValue) \(device.described) @\(type)"
        var found = tapFailures(shot, tag)
        guard let cta = f[id.cta], let rows = f[id.rows], let column = f[id.column], let viewport = f[id.viewport] else {
            return found + ["\(tag): the CTA, the rows, the column or the viewport is NOT DRAWN"]
        }
        if cta.minX < -0.5 || cta.maxX > device.width + 0.5 {
            found.append("\(tag): the CTA is off the side (\(cta.minX)...\(cta.maxX))")
        }
        if abs(column.minY - viewport.minY) > 0.75 {
            found.append("\(tag): the column does NOT START AT THE TOP (column \(column.minY), viewport \(viewport.minY))")
        }
        if isOutcomeFrame(payload) {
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
        if cta.minY < rows.maxY + 14 - 0.75 {
            found.append("\(tag): the CTA is OVER THE ROWS (rows end \(rows.maxY), CTA starts \(cta.minY))")
        }
        if abs(column.maxY - 6 - cta.maxY) > 0.75 {
            found.append("\(tag): the CTA is NOT THE LAST ITEM (CTA ends \(cta.maxY), column ends \(column.maxY))")
        }
        if column.height < viewport.height - 0.75 {
            found.append("\(tag): the column is SHORTER THAN THE VIEWPORT (\(column.height) of \(viewport.height))")
        }
        if column.height <= viewport.height + 0.75, abs(viewport.maxY - 6 - cta.maxY) > 0.75 {
            found.append("\(tag): the CTA is NOT AT THE FOOT where the column fits (CTA ends \(cta.maxY), viewport ends \(viewport.maxY))")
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

    private func sweep(_ payload: PartnerScreen, _ types: [DynamicTypeSize], reviews: Bool = false) {
        var found: [String] = []
        for type in types {
            for device in phones {
                found += failures(layout(screen(payload, reviews: reviews), on: device, type: type), payload,
                                  on: device, type: type)
            }
        }
        XCTAssertTrue(found.isEmpty, "Date 08 / 09 \(payload.rawValue) (reviews \(reviews)): \(found.count) problems: " + summary(found))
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

    func testNineIsCleanOnEveryPhoneAtXSmallAndSmall() { sweep(.dateTimedOut, Self.pairs[0]) }
    func testNineIsCleanOnEveryPhoneAtMediumAndTheDefault() { sweep(.dateTimedOut, Self.pairs[1]) }
    func testNineIsCleanOnEveryPhoneAtXLargeAndXXLarge() { sweep(.dateTimedOut, Self.pairs[2]) }
    func testNineIsCleanOnEveryPhoneAtXXXLargeAndAX1() { sweep(.dateTimedOut, Self.pairs[3]) }
    func testNineIsCleanOnEveryPhoneAtAX2AndAX3() { sweep(.dateTimedOut, Self.pairs[4]) }
    func testNineIsCleanOnEveryPhoneAtAX4AndAX5() { sweep(.dateTimedOut, Self.pairs[5]) }

    /// A, B, C, D and Date 09 need no scroll on 375 x 667 at the default size, in both variants; only E may.
    func testOnlyEScrollsOn375x667() throws {
        let phone = try XCTUnwrap(fitDevices.first { $0.width == 375 && $0.height == 667 })
        var scrolling: [String] = []
        for payload in PartnerScreen.allCases where payload != .endedUncomfortable {
            for reviews in [false, true] {
                let f = layout(screen(payload, reviews: reviews), on: phone, type: .large).frames
                guard let column = f[ids(payload).column], let viewport = f[ids(payload).viewport] else {
                    scrolling.append("\(payload.rawValue): not drawn")
                    continue
                }
                if column.height > viewport.height + 0.75 {
                    scrolling.append("\(payload.rawValue)/\(reviews): content \(column.height) in a region \(viewport.height)")
                }
            }
        }
        XCTAssertTrue(scrolling.isEmpty, "these need a scroll on 375 x 667: \(scrolling)")
    }

    /// What E measures on 375 x 667 at the default size, attached to the run.
    func testReportWhetherTheCtaNeedsAScrollOn375x667() throws {
        let phone = try XCTUnwrap(fitDevices.first { $0.width == 375 && $0.height == 667 })
        let lines = PartnerScreen.allCases.map { payload -> String in
            let f = layout(screen(payload), on: phone, type: .large).frames
            guard let cta = f[ids(payload).cta], let column = f[ids(payload).column], let viewport = f[ids(payload).viewport] else {
                return "\(payload.rawValue): not drawn"
            }
            return "\(payload.rawValue): CTA bottom \(cta.maxY), content \(column.height) in a region \(viewport.height), scroll needed: \(column.height > viewport.height + 0.75)"
        }
        let attachment = XCTAttachment(string: lines.joined(separator: "\n"))
        attachment.name = "partner-ended-scroll"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testTheSixPairsCoverEveryTypeSize() {
        XCTAssertEqual(Set(Self.pairs.flatMap { $0 }), Set(DynamicTypeSize.allCases))
        XCTAssertEqual(Self.pairs.flatMap { $0 }.count, DynamicTypeSize.allCases.count)
    }
}
