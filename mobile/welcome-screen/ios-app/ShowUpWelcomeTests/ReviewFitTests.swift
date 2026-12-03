// ReviewFitTests.swift
// ShowUp · Review 01, "Rate the date", on every phone at every Dynamic Type size (SHOWUP-203). Android's `ReviewFitTest.kt`,
// frame for frame, on the harness iOS has (`FitAnchorID` frames and `fitTapArea` touch areas, read from a hosted window).
//
// The matrix is `fitDevices` + `edgeFitDevices` (every phone, a Display Zoom iPhone, a split-screen half, both Fold cover
// screens, both unfolded foldables, a tablet) and all twelve Dynamic Type sizes, xSmall to AX5, as `DateFitTests`.
//
// Nine frames, the ones that change the screen's length included: A (empty), the tallest (Place = No and Time = No open,
// vibe row 1, charms picked), the tallest typed, answered through to Send, vibe row 3 (no charms), you No, the match No, B (the
// send failed, EndErrorBox) and A with Why we ask open.
//
// NO RULE MAY PASS BY ABSENCE. Every part a frame must show is looked up by its anchor and a missing one fails with its name
// (`need`); every part a frame must NOT show is checked absent, so a frame that quietly draws the wrong set fails as loudly.
// The sweep also counts the parts it looked up, so a harness that stopped finding anything cannot pass: a test proves it can fail.
//
// WHAT THIS DOES NOT MEASURE (the iOS harness has no accessibility tree and no text-break access): that no charm label breaks
// inside a word (`FitWords` is built to prevent it; Android's test measures it), and the four tab buttons one by one (the bar
// publishes itself as a whole). Both are listed in the task report.
//
// THE RUNNER CUTS A TEST OFF AT TEN MINUTES, so the sweep is six tests of two sizes each, every layout in an `autoreleasepool`.

import XCTest
import SwiftUI
@testable import ShowUpWelcome

@MainActor
final class ReviewFitTests: XCTestCase {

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

    /// What a frame must show, spelled out so the rules compare against facts and not against the screen's own logic.
    private struct Frame {
        let label: String
        let ui: ReviewUi
        /// Place, time, vibe and charms are asked at all (neither person answered No).
        let rest: Bool
        let charms: Bool
        let hint: Bool
        let error: Bool
        var placeInput = false
        var timeInput = false
        var whyOpen = false
    }

    private var frames: [Frame] {
        [
            Frame(label: "A empty", ui: ReviewSamples.empty, rest: true, charms: false, hint: true, error: false),
            Frame(label: "A tallest", ui: ReviewSamples.tallest, rest: true, charms: true, hint: true, error: false,
                  placeInput: true, timeInput: true),
            Frame(label: "A tallest typed", ui: ReviewSamples.tallestTyped, rest: true, charms: true, hint: false, error: false,
                  placeInput: true, timeInput: true),
            Frame(label: "A answered to Send", ui: ReviewSamples.answered, rest: true, charms: true, hint: false, error: false),
            Frame(label: "vibe 3, no charms", ui: ReviewSamples.vibeThree, rest: true, charms: false, hint: false, error: false),
            Frame(label: "you No", ui: ReviewSamples.selfNo, rest: false, charms: false, hint: false, error: false),
            Frame(label: "match No", ui: ReviewSamples.partnerNo, rest: false, charms: false, hint: false, error: false),
            Frame(label: "B send failed", ui: ReviewSamples.failed, rest: true, charms: true, hint: false, error: true),
            Frame(label: "A why open", ui: ReviewSamples.empty, rest: true, charms: false, hint: true, error: false, whyOpen: true),
        ]
    }

    private let slack: CGFloat = 0.75

    /// Parts looked up and rule runs completed, counted inside the rules so the totals are the run's and not an estimate.
    private var lookups = 0
    private var ruleRuns = 0

    private func inside(_ a: CGRect, _ b: CGRect) -> Bool { a.insetBy(dx: -0.5, dy: -0.5).contains(b) }

    /// Every rule for one frame on one phone at one size; the failures, each naming its frame, phone and size.
    private func problems(_ fr: Frame, _ device: FitDevice, _ type: DynamicTypeSize) -> [String] {
        let sh = layout(ReviewSamples.screen(fr.ui, whyOpen: fr.whyOpen), on: device, type: type)
        let f = sh.frames
        let tag = "\(fr.label) \(device.described) @\(type)"
        var found: [String] = []
        let w = device.width

        func need(_ id: String, _ name: String) -> CGRect? {
            lookups += 1
            if let r = f[id] { return r }
            found.append("\(tag): \(name) is MISSING (no anchor \(id))")
            return nil
        }
        func absent(_ id: String, _ name: String) {
            if f[id] != nil { found.append("\(tag): \(name) is DRAWN WHEN NOT SHOWN") }
        }
        func gutters(_ name: String, _ r: CGRect) {
            if r.minX < 16 - slack || r.maxX > w - 16 + slack {
                found.append("\(tag): \(name) is OUTSIDE THE 16 GUTTERS (\(r.minX)...\(r.maxX) of \(w))")
            }
        }
        func touch(_ name: String, _ r: CGRect) {
            if r.width < 44 - slack || r.height < 44 - slack { found.append("\(tag): \(name) touch area \(r.width) x \(r.height), under 44") }
        }
        func shownOrNot(_ shown: Bool, _ id: String, _ name: String) -> CGRect? {
            if shown { return need(id, name) }
            absent(id, name)
            return nil
        }

        // 1. The parts that are always there, and the parts that must not be.
        let hero = need(FitAnchorID.reviewHero, "the hero")
        if let hero, hero.height < 150 { found.append("\(tag): the hero is COLLAPSED (\(hero.height))") }
        let why = need(FitAnchorID.reviewWhy, "Why we ask")
        let own = need(FitAnchorID.reviewSegmentSelf, "the self segment")
        let partner = need(FitAnchorID.reviewSegmentPartner, "the partner segment")
        let place = shownOrNot(fr.rest, FitAnchorID.reviewSegmentPlace, "the place segment")
        let time = shownOrNot(fr.rest, FitAnchorID.reviewSegmentTime, "the time segment")
        let vibe = shownOrNot(fr.rest, FitAnchorID.reviewVibe, "the vibe card")
        let charms = shownOrNot(fr.charms, FitAnchorID.reviewCharms, "the charm grid")
        let next = need(FitAnchorID.reviewNext, "What happens next")
        let send = need(FitAnchorID.reviewSend, "Send review")
        let placeIn = shownOrNot(fr.placeInput, FitAnchorID.reviewPlaceInput, "the place input")
        let timeIn = shownOrNot(fr.timeInput, FitAnchorID.reviewTimeInput, "the time input")
        let hint = shownOrNot(fr.hint, FitAnchorID.reviewHint, "the hint")
        let error = shownOrNot(fr.error, FitAnchorID.reviewError, "the error box")
        if !fr.rest { for i in 0..<3 { absent(FitAnchorID.reviewVibeTile(i), "vibe tile \(i)") } }
        if !fr.charms { for id in ReviewCopy.charmIds { absent(FitAnchorID.reviewCharm(id), "charm \(id)") } }
        let bar = need(FitAnchorID.tabBar, "the TabBar")
        let column = need(FitAnchorID.reviewColumn, "the column")
        let viewport = need(FitAnchorID.reviewViewport, "the viewport")

        // 2. The blocks form one column: every one inside the 16 gutters, none on the next.
        let candidates: [(String, CGRect?)] = [
            ("hero", hero), ("Why we ask", why), ("self", own), ("partner", partner), ("place", place), ("time", time),
            ("vibe", vibe), ("charms", charms), ("next", next), ("send", send),
        ]
        var blocks: [(String, CGRect)] = []
        for (name, rect) in candidates { if let rect { blocks.append((name, rect)) } }
        for (name, r) in blocks { gutters(name, r) }
        let ordered = blocks.sorted { $0.1.minY < $1.1.minY }
        for (a, b) in zip(ordered, ordered.dropFirst()) where b.1.minY < a.1.maxY - slack {
            found.append("\(tag): \(a.0) / \(b.0) BLOCKS OVERLAP by \(a.1.maxY - b.1.minY)")
        }

        // 3. Every touch area 44 both ways and none partly on another; no exit on a screen with none.
        let taps = sh.taps.filter { $0.frame.width > 0 && $0.frame.height > 0 }
        for t in taps { touch("a control at \(t.frame.origin)", t.frame) }
        for i in taps.indices {
            for j in taps.indices where j > i {
                let a = taps[i].frame, b = taps[j].frame
                if inside(a, b) || inside(b, a) { continue }
                let both = a.intersection(b)
                if !both.isNull, both.width > 0.5, both.height > 0.5 {
                    found.append("\(tag): touch areas at \(a.origin) and \(b.origin) overlap by \(both.width) x \(both.height)")
                }
            }
        }
        // The segments: each holds exactly its options, every one a 44 touch area.
        let segmentOptions: [(String, CGRect?, Int)] = [("self", own, 3), ("partner", partner, 3), ("place", place, 2), ("time", time, 2)]
        for (n, seg, options) in segmentOptions {
            guard let seg else { continue }
            let held = taps.filter { inside(seg, $0.frame) }
            if held.count != options { found.append("\(tag): the \(n) segment holds \(held.count) touch areas, expected \(options)") }
        }
        if let vibe {
            for i in 0..<3 {
                guard let r = need(FitAnchorID.reviewVibeTile(i), "vibe tile \(i)") else { continue }
                touch("vibe tile \(i)", r)
                gutters("vibe tile \(i)", r)
                if !inside(vibe, r) { found.append("\(tag): vibe tile \(i) is OUTSIDE THE VIBE CARD") }
            }
        }
        // The two inputs: 2 px chrome and 14 / 14 padding around a 21 line is 53 at the default type; never shorter after.
        let inputs: [(String, CGRect?)] = [("place", placeIn), ("time", timeIn)]
        for (n, r) in inputs {
            guard let r else { continue }
            touch("the \(n) input", r)
            gutters("the \(n) input", r)
            if type == .large, abs(r.height - 53) > 1.5 { found.append("\(tag): the \(n) input is \(r.height) high, expected about 53 at the default type") }
            if r.height < 53 - 1.5 { found.append("\(tag): the \(n) input is SHORTER THAN AT THE DEFAULT (\(r.height))") }
        }
        if let send { touch("Send review", send) }

        // 4. The charm grid: 16 tiles, exactly 4 columns, 4 rows, equal widths, every one inside the grid.
        if let charms {
            let tiles = ReviewCopy.charms.compactMap { c in need(FitAnchorID.reviewCharm(c.id), "charm \(c.label)").map { (c, $0) } }
            if tiles.count != 16 { found.append("\(tag): the charm grid draws \(tiles.count) tiles, not 16") }
            for (c, r) in tiles {
                touch("charm \(c.label)", r)
                gutters("charm \(c.label)", r)
                if !inside(charms, r) { found.append("\(tag): charm \(c.label) is OUTSIDE THE GRID") }
            }
            let lefts = Set(tiles.map { Int(($0.1.minX * 2).rounded()) })
            let tops = Set(tiles.map { Int(($0.1.minY * 2).rounded()) })
            if lefts.count != 4 { found.append("\(tag): the charm grid has \(lefts.count) columns, not 4") }
            if tops.count != 4 { found.append("\(tag): the charm grid has \(tops.count) rows, not 4") }
            let widths = tiles.map { $0.1.width }
            if let lo = widths.min(), let hi = widths.max(), hi - lo > 1 { found.append("\(tag): the charm tiles are of UNEQUAL WIDTH (\(lo)...\(hi))") }
            // A row's tiles stretch to the tallest: every tile of a row has one height.
            for top in tops {
                let row = tiles.filter { Int(($0.1.minY * 2).rounded()) == top }.map { $0.1.height }
                if let lo = row.min(), let hi = row.max(), hi - lo > 1 { found.append("\(tag): a charm row's tiles differ in height (\(lo)...\(hi))") }
            }
        }

        // 5. The error box sits DIRECTLY above Send review: its bottom is the button's top, the same column, nothing between.
        if let error, let send {
            if abs(error.maxY - send.minY) > 1.5 { found.append("\(tag): the error box is NOT DIRECTLY ABOVE SEND (\(send.minY - error.maxY) between)") }
            if abs(error.minX - send.minX) > slack || abs(error.maxX - send.maxX) > slack {
                found.append("\(tag): the error box is NOT IN SEND'S COLUMN")
            }
            for (n, r) in blocks where n != "send" && r.maxY > error.minY + slack && r.minY < send.maxY - slack {
                found.append("\(tag): \(n) lies BETWEEN THE ERROR AND SEND")
            }
        }

        // 6. The screen is the phone's width, and the TabBar is inside it.
        if let viewport, abs(viewport.width - w) > 0.5 { found.append("\(tag): the scroll is \(viewport.width) wide on a \(w) phone") }
        if let bar, bar.minX < -slack || bar.maxX > w + slack || bar.maxY > device.height + slack {
            found.append("\(tag): the TabBar is off the screen (\(bar))")
        }
        if let bar, let viewport, viewport.maxY > bar.minY + slack { found.append("\(tag): the scroll runs UNDER THE TABBAR") }

        // 7. Scrolled to the very end, Send review (and the hint under it) rest above the end with the 14, the 80 and the 16
        // under them, and Send can be brought wholly into the viewport: "reached by scrolling", measured, not assumed.
        if let column, let viewport, let send {
            let last = hint ?? send
            let below = column.maxY - last.maxY
            if abs(below - (14 + 80 + 16)) > 1.5 { found.append("\(tag): \(below) below the last action, expected 14 + 80 + 16") }
            let shift = max(0, column.maxY - viewport.maxY)
            if send.minY - shift < viewport.minY - slack { found.append("\(tag): Send review cannot be scrolled wholly into view") }
            if send.maxY - shift > viewport.maxY + slack { found.append("\(tag): Send review is under the viewport's end at the end of the scroll") }
            if send.height < 44 - slack { found.append("\(tag): Send review is \(send.height) high") }
        }

        ruleRuns += 1
        return found
    }

    // Every frame on every phone at all twelve sizes, in six tests of two sizes each (the runner's ten minutes a test).
    func testEveryStateOfReview01IsCleanAtXSmallAndSmall() { sweep([.xSmall, .small]) }
    func testEveryStateOfReview01IsCleanAtMediumAndTheDefault() { sweep([.medium, .large]) }
    func testEveryStateOfReview01IsCleanAtXLargeAndXXLarge() { sweep([.xLarge, .xxLarge]) }
    func testEveryStateOfReview01IsCleanAtXXXLargeAndAX1() { sweep([.xxxLarge, .accessibility1]) }
    func testEveryStateOfReview01IsCleanAtAX2AndAX3() { sweep([.accessibility2, .accessibility3]) }
    func testEveryStateOfReview01IsCleanAtAX4AndAX5() { sweep([.accessibility4, .accessibility5]) }

    func testTheSixSweepsCoverEveryTypeSize() {
        let swept: [DynamicTypeSize] = [.xSmall, .small, .medium, .large, .xLarge, .xxLarge, .xxxLarge,
                                        .accessibility1, .accessibility2, .accessibility3, .accessibility4, .accessibility5]
        XCTAssertEqual(Set(swept), Set(DynamicTypeSize.allCases))
    }

    private func sweep(_ types: [DynamicTypeSize]) {
        var failures: [String] = []
        for fr in frames { for type in types { for device in phones { failures += problems(fr, device, type) } } }
        let expected = frames.count * types.count * phones.count
        XCTAssertEqual(ruleRuns, expected, "the rules ran to their end for every frame x phone x size")
        // Each run looks up at least the nine parts every frame must show (hero, Why we ask, two segments, What happens next,
        // Send, the TabBar, the column and the viewport), counted inside the rules.
        XCTAssertGreaterThanOrEqual(lookups, expected * 9, "part lookups made: \(lookups)")
        XCTAssertTrue(failures.isEmpty, "\(failures.count) problems: " + failures.prefix(40).joined(separator: " | "))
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

    // MARK: a segment keeps its height whichever option is selected

    /// Selecting an option must not change its row: every segment card is the same height whichever option is selected, on
    /// every phone at every type size (within half a point), and no option label wraps up to the type size that matches
    /// Android's 115 %, which is `.xLarge` (the scale there is about 1.12). Five states cover every option of every segment:
    /// none picked, On time / Yes, Late / No (the follow-ups open), you No, the match No.
    func testASegmentKeepsItsHeightWhicheverOptionIsSelectedOnEveryPhoneAtEveryTypeSize() {
        var both = ReviewAnswers(selfAttendance: .onTime, partnerAttendance: .onTime)
        both.metPlace = .yes
        both.metTime = .yes
        both.vibe = 2
        var lateNo = both
        lateNo.selfAttendance = .late
        lateNo.partnerAttendance = .late
        lateNo.metPlace = .no
        lateNo.metTime = .no
        var youNo = both
        youNo.selfAttendance = .no
        var matchNo = both
        matchNo.partnerAttendance = .no
        let variants: [(String, ReviewUi)] = [
            ("none", ReviewSamples.empty), ("on time, yes", ReviewUi(answers: both)), ("late, no", ReviewUi(answers: lateNo)),
            ("you no", ReviewUi(answers: youNo)), ("match no", ReviewUi(answers: matchNo)),
        ]
        let segments: [(String, [String], Int)] = [
            (FitAnchorID.reviewSegmentSelf, ReviewCopy.attendanceOptions, 5),
            (FitAnchorID.reviewSegmentPartner, ReviewCopy.attendanceOptions, 5),
            (FitAnchorID.reviewSegmentPlace, ReviewCopy.yesNoOptions, 3),
            (FitAnchorID.reviewSegmentTime, ReviewCopy.yesNoOptions, 3),
        ]
        let oneLineUpTo: Set<DynamicTypeSize> = [.xSmall, .small, .medium, .large, .xLarge]
        var failures: [String] = []
        var measured = 0
        for type in DynamicTypeSize.allCases {
            for device in phones {
                var heights: [String: [(String, CGFloat)]] = [:]
                for (label, ui) in variants {
                    let f = layout(ReviewSamples.screen(ui), on: device, type: type).frames
                    measured += 1
                    for (id, options, _) in segments {
                        guard let r = f[id] else { continue }
                        heights[id, default: []].append((label, r.height))
                        if oneLineUpTo.contains(type) {
                            for option in options where f[SegmentOption.lineAnchorID(id, option)] == nil {
                                failures.append("\(device.described) @\(type) '\(option)' in \(id) WRAPS or is missing (\(label))")
                            }
                        }
                    }
                }
                for (id, _, expectedIn) in segments {
                    let seen = heights[id] ?? []
                    if seen.count != expectedIn { failures.append("\(device.described) @\(type): \(id) measured in \(seen.count) states, expected \(expectedIn)") }
                    if let lo = seen.map(\.1).min(), let hi = seen.map(\.1).max(), hi - lo > 0.5 {
                        failures.append("\(device.described) @\(type) \(id) CHANGES HEIGHT WITH THE SELECTION: " + seen.map { "\($0.0) \($0.1)" }.joined(separator: ", "))
                    }
                }
            }
        }
        XCTAssertEqual(measured, DynamicTypeSize.allCases.count * phones.count * variants.count)
        XCTAssertTrue(failures.isEmpty, "\(failures.count) problems: " + failures.prefix(40).joined(separator: " | "))
    }
}
