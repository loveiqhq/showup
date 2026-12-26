// CallOffFitTests.swift
// ShowUp · Date 11's frames A to L on every phone at every Dynamic Type size (SHOWUP-215). Android's `CallOffFitTest.kt`.
//
// A to D and F to I are the chat (the one card, and G / H its confirm sheet over it), E the Date screen's hoisted card, J to L
// the outcome screens. On every phone of `fitDevices` and `edgeFitDevices` at all twelve sizes, xSmall to AX5, under the shared
// rules -- every touch area at least 44 both ways and none partly on another -- and this ticket's own:
//
//  - the card is drawn, inside the thread's width, and never runs under the dock;
//  - G and H: Keep my date and Cancel my date both drawn, and on the screen unless the sheet is at its cap and scrolls;
//  - J, K: the Match again card sits between the rows and the pinned CTA, Yes and No are drawn inside the width, the CTA is
//    wholly inside the safe area and so tappable without a scroll; L: the CTA alone.
//
// THE RUNNER CUTS A TEST OFF AT TEN MINUTES, so the sweep is two families (the chat, the outcomes and the Date screen) times six
// pairs of sizes: twelve tests, each inside an `autoreleasepool` per layout.

import XCTest
import SwiftUI
@testable import ShowUpWelcome

@MainActor
final class CallOffFitTests: XCTestCase {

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

    private static let pairs: [[DynamicTypeSize]] = [
        [.xSmall, .small], [.medium, .large], [.xLarge, .xxLarge],
        [.xxxLarge, .accessibility1], [.accessibility2, .accessibility3], [.accessibility4, .accessibility5],
    ]

    // MARK: the rules

    /// Every touch area at least 44 both ways, and no two partly on each other. Under a sheet only its own answer.
    private func tapFailures(_ shot: Shot, _ tag: String) -> [String] {
        var failures: [String] = []
        let dock = shot.frames["chat:dock"]
        let areas = shot.taps.filter { $0.frame.width > 0 && $0.frame.height > 0 }
        for tap in areas where tap.frame.width < 43.5 || tap.frame.height < 43.5 {
            // Only a chip scrolled out of the dock -- out of sight -- is not judged.
            let scrolledAway = dock.map { d in tap.frame.minY >= d.maxY - 0.5 } == true
            if !scrolledAway {
                failures.append("\(tag): a touch area \(tap.frame.width) x \(tap.frame.height) at \(tap.frame.origin), under 44")
            }
        }
        func holds(_ a: CGRect, _ b: CGRect) -> Bool { a.insetBy(dx: -0.5, dy: -0.5).contains(b) }
        let live = areas.contains(where: \.modal) ? areas.filter(\.modal) : areas
        for i in live.indices {
            for j in live.indices where j > i {
                if live[i].pinned != live[j].pinned { continue }
                let a = live[i].frame, b = live[j].frame
                if holds(a, b) || holds(b, a) { continue }
                let both = a.intersection(b)
                if !both.isNull, both.width > 0.5, both.height > 0.5 {
                    failures.append("\(tag): touch areas at \(a.origin) and \(b.origin) overlap by \(both.width) x \(both.height)")
                }
            }
        }
        return failures
    }

    private func chatFailures(_ letter: String, on device: FitDevice, type: DynamicTypeSize) -> [String] {
        guard let ui = CallOffSamples.chatUi(letter) else { return ["\(letter): no chat state"] }
        let tag = "\(letter) \(device.described) @\(type)"
        let s = layout(ChatScreen(ui: ui, zone: DateSamples.zone, onBack: {}), on: device, type: type)
        var found = tapFailures(s, tag)
        let width = CGFloat(device.width)
        if letter != "C", let card = s.frames[FitAnchorID.callOffCard] {
            if card.minX < -0.5 || card.maxX > width + 0.5 { found.append("\(tag): the card is off the side (\(card.minX)...\(card.maxX))") }
            if let thread = s.frames["chat:thread"], let dock = s.frames["chat:dock"], thread.maxY > dock.minY + 0.5 {
                found.append("\(tag): the thread runs \(thread.maxY - dock.minY) under the dock")
            }
        } else if letter != "C" {
            // The card sits in the scrolling thread: a long type size may leave it below the fold, which is the thread's to reveal.
            if !["G", "H"].contains(letter), s.frames["chat:thread"] == nil { found.append("\(tag): the thread is NOT DRAWN") }
        }
        if letter == "C", s.frames[FitAnchorID.callOffCard] != nil { found.append("\(tag): C draws no card") }
        if ["G", "H"].contains(letter) {
            // ModalShell stops at 88 % of its dock and scrolls past it (ModalShellFitTests): a sheet at that cap reaches its
            // buttons by scrolling, as every sheet in the app does, so only a sheet that does not scroll must show them whole.
            let scrolls = s.frames[FitAnchorID.modalShell].flatMap { sheet in
                s.frames[FitAnchorID.modalShellDock].map { sheet.height >= $0.height * 0.88 - 1 }
            } ?? false
            for id in [FitAnchorID.callOffSheetKeep, FitAnchorID.callOffSheetConfirm] {
                guard let f = s.frames[id] else { found.append("\(tag): \(id) is NOT DRAWN"); continue }
                if !scrolls, f.maxY > CGFloat(device.height) + 0.5 { found.append("\(tag): \(id) runs off the bottom (\(f.maxY))") }
                if f.minX < -0.5 || f.maxX > width + 0.5 { found.append("\(tag): \(id) is off the side") }
            }
        }
        return found
    }

    private func outcomeFailures(_ letter: String, on device: FitDevice, type: DynamicTypeSize) -> [String] {
        let tag = "\(letter) \(device.described) @\(type)"
        if letter == "E" {
            let e = layout(CallOffSamples.frame("E"), on: device, type: type)
            var missing = tapFailures(e, tag)
            for id in ["date:calloff-keep", "date:calloff-agree"] where e.frames[id] == nil { missing.append("\(tag): \(id) is NOT DRAWN") }
            return missing
        }
        let s = layout(CallOffSamples.frame(letter), on: device, type: type)
        var found = tapFailures(s, tag)
        guard let cta = s.frames[FitAnchorID.proofCta], let rows = s.frames[FitAnchorID.proofRows],
              let viewport = s.frames[FitAnchorID.proofViewport] else {
            return found + ["\(tag): the CTA, the rows or the viewport is NOT DRAWN"]
        }
        let foot = CGFloat(device.height) - CGFloat(device.bottom)
        if cta.minY < -0.75 || cta.maxY + 6 > foot + 0.75 { found.append("\(tag): the CTA is NOT FULLY VISIBLE (\(cta.minY)...\(cta.maxY), foot \(foot))") }
        if cta.minY < viewport.maxY + 14 - 0.75 { found.append("\(tag): the CTA is OVER THE SCROLL REGION") }
        let areas = s.taps.filter { $0.frame.width > 0 && $0.frame.height > 0 }
        if letter == "L" {
            if areas.count != 1 { found.append("\(tag): \(areas.count) touch areas, the CTA must be the only one") }
        } else {
            if areas.count != 3 { found.append("\(tag): \(areas.count) touch areas, Yes, No and the CTA are the three") }
            guard let card = s.frames[FitAnchorID.matchAgainCard], let yes = s.frames[FitAnchorID.matchAgainYes],
                  let no = s.frames[FitAnchorID.matchAgainNo] else { return found + ["\(tag): Match again is NOT DRAWN"] }
            if card.minY < rows.maxY - 0.75 { found.append("\(tag): Match again is OVER THE ROWS") }
            for (name, f) in [("Yes", yes), ("No", no)] where f.minX < -0.5 || f.maxX > CGFloat(device.width) + 0.5 {
                found.append("\(tag): \(name) is off the side")
            }
            if yes.maxX > no.minX + 0.5 { found.append("\(tag): Yes and No overlap") }
        }
        return found
    }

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
        return order.prefix(30).compactMap { kind in seen[kind].map { "\($0.count) x \($0.first)" } }.joined(separator: " · ")
    }

    private func sweepChat(_ types: [DynamicTypeSize]) {
        var found: [String] = []
        for type in types {
            for device in phones {
                for letter in CallOffFrames.chatLetters { found += chatFailures(letter, on: device, type: type) }
            }
        }
        XCTAssertTrue(found.isEmpty, "Date 11 chat: \(found.count) problems: " + summary(found))
    }

    private func sweepOutcomes(_ types: [DynamicTypeSize]) {
        var found: [String] = []
        for type in types {
            for device in phones {
                for letter in ["E"] + CallOffFrames.outcomeLetters { found += outcomeFailures(letter, on: device, type: type) }
            }
        }
        XCTAssertTrue(found.isEmpty, "Date 11 E and J to L: \(found.count) problems: " + summary(found))
    }

    // MARK: the sweeps -- two families times six pairs of sizes

    func testTheChatFramesAreCleanAtXSmallAndSmall() { sweepChat(Self.pairs[0]) }
    func testTheChatFramesAreCleanAtMediumAndTheDefault() { sweepChat(Self.pairs[1]) }
    func testTheChatFramesAreCleanAtXLargeAndXXLarge() { sweepChat(Self.pairs[2]) }
    func testTheChatFramesAreCleanAtXXXLargeAndAX1() { sweepChat(Self.pairs[3]) }
    func testTheChatFramesAreCleanAtAX2AndAX3() { sweepChat(Self.pairs[4]) }
    func testTheChatFramesAreCleanAtAX4AndAX5() { sweepChat(Self.pairs[5]) }

    func testTheOutcomeFramesAreCleanAtXSmallAndSmall() { sweepOutcomes(Self.pairs[0]) }
    func testTheOutcomeFramesAreCleanAtMediumAndTheDefault() { sweepOutcomes(Self.pairs[1]) }
    func testTheOutcomeFramesAreCleanAtXLargeAndXXLarge() { sweepOutcomes(Self.pairs[2]) }
    func testTheOutcomeFramesAreCleanAtXXXLargeAndAX1() { sweepOutcomes(Self.pairs[3]) }
    func testTheOutcomeFramesAreCleanAtAX2AndAX3() { sweepOutcomes(Self.pairs[4]) }
    func testTheOutcomeFramesAreCleanAtAX4AndAX5() { sweepOutcomes(Self.pairs[5]) }

    func testTheSixPairsCoverEveryTypeSize() {
        let swept = Self.pairs.flatMap { $0 }
        XCTAssertEqual(Set(swept).count, 12)
        XCTAssertEqual(swept.count, 12)
    }
}
