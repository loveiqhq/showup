// DateUpdateFitTests.swift
// ShowUp · the Date 01 update's frames on every phone at every Dynamic Type size (SHOWUP-212)
//
// Android's `DateFitTest.kt` 212 frames: A (the Change meet time pill), B, G (your own I'm here), J (the call-off request),
// H (your own pending time) and I (your "I can't make it today"), each drawn as the dev frames draw them
// (`DateUpdateSamples.frame`, Match Mate's card on ib_017 in its slot) -- and D is A at the end of its scroll, which the
// end-of-scroll rule below holds every frame to.
//
// THE RULES, as `DateFitTests`' sweep: every card inside the 16 gutters and none on the next, the screen exactly the
// phone's width, the footer on the screen, the end of the scroll resting its last item above the footer, every touch area
// 44 both ways and none partly on another. Beside them what the update itself promises: the pill drawn in A and H and
// nowhere else, the card between How the date works and the link, the link or its quiet line last.
//
// THREE CLASSES, ONE TEST PER TWO SIZES. The runner cuts a test off at about ten minutes and reports the class failed with
// every assertion passing (CI, 2026), so no test lays out more than six frames at two sizes on the 33 phones: Small is
// xSmall to the default, Mid xLarge to AX1, Large AX2 to AX5 -- all twelve sizes once, as `ImHereFitSweeps`.

import XCTest
import SwiftUI
@testable import ShowUpWelcome

@MainActor
class DateUpdateFitCase: XCTestCase {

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

    /// The frames the sweep holds: A, B, G, J, H and I. D is A at the end of its scroll.
    static let frames = ["A", "B", "G", "J", "H", "I"]

    /// Where the pill is drawn: the locked card with the server's `changeAllowed` on, and no request or call-off over it.
    private static let pillFrames: Set<String> = ["A", "H"]

    static let small: [[DynamicTypeSize]] = [[.xSmall, .small], [.medium, .large]]
    static let mid: [[DynamicTypeSize]] = [[.xLarge, .xxLarge], [.xxxLarge, .accessibility1]]
    static let large: [[DynamicTypeSize]] = [[.accessibility2, .accessibility3], [.accessibility4, .accessibility5]]

    private var phones: [FitDevice] { fitDevices + edgeFitDevices }

    private let cards = ["date:hero", "date:time-card", "date:coordinate", "date:report", "date:intent",
                         "date:actions", "date:about", "date:common", "date:works", FitAnchorID.matchMate]

    /// Each layout's window and controller let go at once: a sweep lays out thousands (the 8 Nov 2026 CI run).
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

    /// Every touch area at least 44 both ways, none partly on another (one inside another is a nested control; a control
    /// in the scroll passing under the pinned footer is not an overlap).
    private func tapFailures(_ taps: [FitTap], _ tag: String) -> [String] {
        var failures: [String] = []
        let areas = taps.filter { $0.frame.width > 0 && $0.frame.height > 0 }
        for tap in areas where tap.frame.width < 43.5 || tap.frame.height < 43.5 {
            failures.append("\(tag): a touch area \(tap.frame.width) x \(tap.frame.height) at \(tap.frame.origin), under 44")
        }
        func holds(_ a: CGRect, _ b: CGRect) -> Bool { a.insetBy(dx: -0.5, dy: -0.5).contains(b) }
        for i in areas.indices {
            for j in areas.indices where j > i {
                if areas[i].pinned != areas[j].pinned { continue }
                let a = areas[i].frame, b = areas[j].frame
                if holds(a, b) || holds(b, a) { continue }
                let both = a.intersection(b)
                if !both.isNull, both.width > 0.5, both.height > 0.5 {
                    failures.append("\(tag): touch areas at \(a.origin) and \(b.origin) overlap by \(both.width) x \(both.height)")
                }
            }
        }
        return failures
    }

    /// Every frame on every phone at `types`, held to the rules.
    func sweep(_ types: [DynamicTypeSize]) {
        var failures: [String] = []
        for name in Self.frames {
            for type in types {
                for device in phones {
                    let shot = layout(DateUpdateSamples.frame(name), on: device, type: type)
                    let f = shot.frames
                    let tag = "\(name) \(device.described) @\(type)"
                    guard let coordinate = f["date:coordinate"], let works = f["date:works"],
                          let mate = f[FitAnchorID.matchMate], let bar = f["date:footer-bar"], let screen = f["date:screen"],
                          let footer = f["date:footer"], let content = f["date:content"] else {
                        failures.append("\(tag): an anchor is missing"); continue
                    }
                    // The pill in A and H, and nowhere else.
                    let pill = f["date:change-pill"]
                    if Self.pillFrames.contains(name) {
                        guard let pill else { failures.append("\(tag): the Change meet time pill is not drawn"); continue }
                        if pill.height < 43.5 { failures.append("\(tag): the pill is \(pill.height) high, under 44") }
                        if pill.minX < coordinate.minX - 0.5 || pill.maxX > coordinate.maxX + 0.5
                            || pill.minY < coordinate.minY - 0.5 || pill.maxY > coordinate.maxY + 0.5 {
                            failures.append("\(tag): the pill is outside its card")
                        }
                    } else if pill != nil {
                        failures.append("\(tag): a pill is drawn where the chat's chip does its job")
                    }
                    // The 4/5 pills and the quiet line are never clipped: each sits wholly inside its card (the quiet line
                    // inside the column's gutters and its own slot), whatever the width or the type size.
                    func inside(_ id: String, _ outer: CGRect?, _ what: String) {
                        guard let inner = f[id] else { failures.append("\(tag): \(id) is not drawn"); return }
                        guard let outer else { return }
                        if inner.width < 1 || inner.height < 1 { failures.append("\(tag): \(id) has no size") }
                        if inner.minX < outer.minX - 0.5 || inner.maxX > outer.maxX + 0.5
                            || inner.minY < outer.minY - 0.5 || inner.maxY > outer.maxY + 0.5 {
                            failures.append("\(tag): \(id) \(inner) is clipped by \(what) \(outer)")
                        }
                    }
                    inside("date:intent-record", f["date:intent"], "the intent card")
                    inside("date:about-record", f["date:about"], "the About card")
                    if f["date:cancel"] != nil, f["date:quiet-text"] != nil {
                        inside("date:quiet-text", f["date:cancel"], "the quiet line's slot")
                        if let q = f["date:quiet-text"], q.minX < 15.5 || q.maxX > device.width - 15.5 {
                            failures.append("\(tag): the quiet line is outside the column's gutters (\(q.minX)...\(q.maxX))")
                        }
                    }
                    // Match Mate's card under How the date works, 8 below it, and above the link or its line.
                    if abs(mate.minY - (works.maxY + 8)) > 0.75 { failures.append("\(tag): the card is not 8 under How the date works") }
                    // A column: every card inside the 16 gutters, none on the next.
                    let column = cards.compactMap { id in f[id].map { (id, $0) } }.sorted { $0.1.minY < $1.1.minY }
                    for (id, card) in column where card.minX < 15.5 || card.maxX > device.width - 15.5 {
                        failures.append("\(tag): \(id) outside the 16 gutters (\(card.minX)...\(card.maxX))")
                    }
                    for (a, b) in zip(column, column.dropFirst()) where b.1.minY < a.1.maxY - 0.5 {
                        failures.append("\(tag): \(a.0) and \(b.0) overlap by \(a.1.maxY - b.1.minY)")
                    }
                    if abs(screen.width - device.width) > 0.5 || abs(footer.width - device.width) > 0.5 {
                        failures.append("\(tag): widths screen \(screen.width) footer \(footer.width) on a \(device.width) phone")
                    }
                    if bar.minX < -0.5 || bar.maxX > device.width + 0.5 { failures.append("\(tag): the bar is wider than the phone") }
                    if bar.minY < 0 { failures.append("\(tag): the bar starts above the screen") }
                    if footer.maxY > device.height + 0.5 { failures.append("\(tag): the footer runs off the bottom") }
                    // Scrolled to the very end (D), the content's bottom meets the scroll's: the last item (the link or its
                    // quiet line, or the card when your own I'm here took the link away) must rest above the footer.
                    let last = f["date:cancel"] ?? mate
                    if let cancel = f["date:cancel"], cancel.minY < mate.maxY {
                        failures.append("\(tag): the link or its line is above the card's end")
                    }
                    let shift = max(0, content.maxY - screen.maxY)
                    if last.maxY - shift > footer.minY + 0.5 {
                        failures.append("\(tag): the last item ends \(last.maxY - shift - footer.minY) under the footer at the end of the scroll")
                    }
                    let barPinned = bar.minY >= footer.minY - 0.5
                    if !barPinned, bar.maxY - shift > footer.minY + 0.5 {
                        failures.append("\(tag): the bar in the scroll ends \(bar.maxY - shift - footer.minY) under the TabBar")
                    }
                    failures += tapFailures(shot.taps, tag)
                }
            }
        }
        XCTAssertTrue(failures.isEmpty, "\(failures.count) problems: " + failures.prefix(40).joined(separator: " | "))
    }
}

// MARK: - Small: xSmall to the default

@MainActor
final class DateUpdateFitSmallTests: DateUpdateFitCase {
    func testTheUpdateFramesAreCleanAtXSmallAndSmall() { sweep(Self.small[0]) }
    func testTheUpdateFramesAreCleanAtMediumAndTheDefault() { sweep(Self.small[1]) }
}

// MARK: - Mid: xLarge to AX1

@MainActor
final class DateUpdateFitMidTests: DateUpdateFitCase {
    func testTheUpdateFramesAreCleanAtXLargeAndXXLarge() { sweep(Self.mid[0]) }
    func testTheUpdateFramesAreCleanAtXXXLargeAndAX1() { sweep(Self.mid[1]) }
}

// MARK: - Large: AX2 to AX5

@MainActor
final class DateUpdateFitLargeTests: DateUpdateFitCase {
    func testTheUpdateFramesAreCleanAtAX2AndAX3() { sweep(Self.large[0]) }
    func testTheUpdateFramesAreCleanAtAX4AndAX5() { sweep(Self.large[1]) }
}

// MARK: - the tables

@MainActor
final class DateUpdateFitTablesTests: XCTestCase {
    func testTheThreeBandsAreEveryTypeSizeOnce() {
        let types = (DateUpdateFitCase.small + DateUpdateFitCase.mid + DateUpdateFitCase.large).flatMap { $0 }
        XCTAssertEqual(types.count, Set(types).count)
        XCTAssertEqual(Set(types), Set(DynamicTypeSize.allCases))
    }

    /// Every dev frame's letter is swept (D as A's end of scroll) and every swept frame is one the samples draw.
    func testTheSweepCoversEveryLetterOfTheUpdateFrames() {
        XCTAssertEqual(Set(DateUpdateFitCase.frames + ["D-end"]), Set(DateUpdateSamples.letters))
    }
}
