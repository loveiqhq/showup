//
//  EvidenceShots.swift
//  ShowUp · the iOS half of a ticket's "evidence of done", rendered on CI's Mac
//
//  The tickets ask for screenshots on iOS and Android at 375 x 667, 390 x 844 and 430 x 932. Android's
//  come from `EvidenceScreenshots.kt`; nobody building these screens has a Mac, so these come from
//  the macOS runner: each frame is hosted in a window with that iPhone's exact insets, drawn through
//  the window's layer tree at 3x, and written as a PNG.
//
//  ON SCREEN FIRST, THE LAYER TREE AS A FALLBACK. Offscreen there are no screen updates to be after,
//  so `drawHierarchy(afterScreenUpdates:)` draws nothing -- `ScreenFitTests` found that first, and
//  the first CI run of this file wrote twelve pure-white PNGs and passed. The layer tree draws, but
//  not as the phone composites: it ignores blend modes (the Premium tag's inset shadows, cut with
//  `destinationOut`, came out as a black capsule) and draws a capsule's border square-cornered. So
//  the window joins the host app's scene and is drawn on screen; only if that draws nothing is the
//  layer tree used, and that picture's name ends `-layers`. A flat picture fails either way.
//
//  ONLY WHEN ASKED: the folder comes from `SHOWUP_EVIDENCE_DIR` (CI passes it as
//  `TEST_RUNNER_SHOWUP_EVIDENCE_DIR`). Without it the test is skipped, so an ordinary run writes
//  nothing anywhere.
//

import XCTest
import SwiftUI
@testable import ShowUpWelcome

@MainActor
final class EvidenceShots: XCTestCase {

    /// The three frames the tickets name.
    private let frames: [FitDevice] = fitDevices.filter {
        ($0.width, $0.height) == (375, 667) || ($0.width, $0.height) == (390, 844) || ($0.width, $0.height) == (430, 932)
    }

    private func folder(_ ticket: String) throws -> URL {
        guard let root = ProcessInfo.processInfo.environment["SHOWUP_EVIDENCE_DIR"], !root.isEmpty else {
            throw XCTSkip("SHOWUP_EVIDENCE_DIR is not set: evidence is rendered on CI only")
        }
        let dir = URL(fileURLWithPath: root).appendingPathComponent(ticket, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// `view` on `device` at `type`, saved as `<state>-<w>x<h>.png` in `dir`; a picture of one flat
    /// colour fails.
    private func shoot(_ view: some View, _ state: String, on device: FitDevice, type: DynamicTypeSize = .large,
                       into dir: URL, exactInsets: Bool = false, checkSheet: Bool = false) throws {
        let placed = exactInsets ? imHereInsetView(AnyView(view), on: device) : AnyView(view)
        let root = placed.environment(\.dynamicTypeSize, type)
        let controller = UIHostingController(rootView: checkSheet ? AnyView(root.transaction {
            $0.disablesAnimations = true
            $0.animation = nil
        }) : AnyView(root))
        if exactInsets { controller.safeAreaRegions = [] }
        controller.overrideUserInterfaceStyle = .light
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        let window = scene.map { FixedInsetWindow(windowScene: $0) }
            ?? FixedInsetWindow(frame: CGRect(x: 0, y: 0, width: device.width, height: device.height))
        window.frame = CGRect(x: 0, y: 0, width: device.width, height: device.height)
        window.windowLevel = .alert + 1
        window.fixedInsets = UIEdgeInsets(top: device.top, left: 0, bottom: device.bottom, right: 0)
        window.rootViewController = controller
        window.isHidden = false
        window.layoutIfNeeded()
        controller.view.setNeedsLayout()
        controller.view.layoutIfNeeded()
        let settle = exactInsets ? Motion.sheet + 0.3 : 0.3
        RunLoop.main.run(until: Date().addingTimeInterval(settle))
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 3
        // 8-bit sRGB, as Android's evidence and the spec sheets are. The simulator's default is a
        // 16-bit Display P3 PNG, which a viewer that ignores its profile shows with paler greens --
        // the 189 switch read as a different colour from Android's though both are #00AB55.
        format.preferredRange = .standard
        let renderer = UIGraphicsImageRenderer(size: window.bounds.size, format: format)
        var drawn = false
        var image = renderer.image { _ in
            drawn = window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        // On a cold host the first draw can start presentation, even after a long wait.
        // Redraw the same window after the entrance and verify the actual PNG surface.
        if checkSheet {
            for _ in 0..<3 {
                if drawn, let frame = image.cgImage, sheetIsOpaque(frame) { break }
                RunLoop.main.run(until: Date().addingTimeInterval(Motion.sheet + 0.1))
                image = renderer.image { _ in
                    drawn = window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
                }
            }
        }
        var suffix = ""
        if !drawn || image.cgImage.map { isOneColour($0) } ?? true {
            image = renderer.image { ctx in window.layer.render(in: ctx.cgContext) }
            suffix = "-layers"
        }
        window.isHidden = true
        let picture = try XCTUnwrap(image.cgImage, "\(state) on \(device.described): nothing rendered")
        XCTAssertFalse(isOneColour(picture), "\(state) on \(device.described): one flat colour, nothing drawn")
        if checkSheet {
            XCTAssertTrue(sheetIsOpaque(picture), "\(state) on \(device.described): sheet is still entering")
        }
        let data = try XCTUnwrap(image.pngData(), "\(state) on \(device.described): nothing rendered")
        try data.write(to: dir.appendingPathComponent(
            "\(state)-\(Int(device.width))x\(Int(device.height))\(suffix).png"))
    }

    /// The cream below the quiet button is #fffbf7. During the 28-point entrance the
    /// scrim shows through it (#f1ecea on the 375 × 667 capture). Images are drawn at 3x.
    private func sheetIsOpaque(_ image: CGImage) -> Bool {
        let sample = CGRect(x: 90, y: image.height - 12, width: 1, height: 1)
        guard let pixel = image.cropping(to: sample) else { return false }
        var rgba = [UInt8](repeating: 0, count: 4)
        let ok = rgba.withUnsafeMutableBytes { raw -> Bool in
            guard let context = CGContext(data: raw.baseAddress, width: 1, height: 1, bitsPerComponent: 8,
                                          bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.draw(pixel, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            return true
        }
        return ok && rgba[0] >= 252 && rgba[1] >= 248 && rgba[2] >= 244
    }

    private final class FrameSink {
        var frames: [String: CGRect] = [:]
        func record(_ value: [String: CGRect]) -> Bool {
            frames = value
            return true
        }
    }

    /// The whole scroll column's height on `device`: `view` is laid out in a window far taller than any column, with that
    /// phone's insets, and `date:content` (the scroll's content, footer reserve included) is read back. The bottom inset
    /// is added because the pinned footer stands above it while the content runs down to it. Rounded up to a whole point
    /// so nothing is clipped. Measured again at the result: it must agree, or the layout depended on the height given.
    private func contentHeight(of view: some View, on device: FitDevice) -> CGFloat {
        func measure(_ height: CGFloat) -> CGFloat {
            let sink = FrameSink()
            let root = view.overlayPreferenceValue(FitFrameKey.self) { value in
                let _ = sink.record(value)
                Color.clear
            }
            let controller = UIHostingController(rootView: root)
            controller.overrideUserInterfaceStyle = .light
            let window = FixedInsetWindow(frame: CGRect(x: 0, y: 0, width: device.width, height: height))
            window.fixedInsets = UIEdgeInsets(top: device.top, left: 0, bottom: device.bottom, right: 0)
            window.rootViewController = controller
            window.isHidden = false
            window.layoutIfNeeded()
            controller.view.layoutIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.3))
            controller.view.layoutIfNeeded()
            window.isHidden = true
            window.rootViewController = nil
            return ceil((sink.frames["date:content"]?.maxY ?? 0) + device.bottom)
        }
        let first = measure(4000)
        XCTAssertEqual(measure(first), first, accuracy: 1, "the column's height must not depend on the frame it is laid out in")
        return first
    }

    /// Whether `image`, sampled on a 24 x 24 grid, is a single colour -- what a failed draw leaves.
    private func isOneColour(_ image: CGImage) -> Bool {
        let side = 24
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        let drawn = pixels.withUnsafeMutableBytes { raw -> Bool in
            guard let ctx = CGContext(data: raw.baseAddress, width: side, height: side, bitsPerComponent: 8,
                                      bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.interpolationQuality = .none
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        guard drawn else { return true }
        let first = Array(pixels[0..<4])
        return stride(from: 0, to: pixels.count, by: 4).allSatisfy { Array(pixels[$0..<($0 + 4)]) == first }
    }

    /// SHOWUP-193: the Date screen's A, B and C at the three ticket frames, D as the sheet's full scroll,
    /// and the two states the sheet does not draw -- the match's read-only profile and a failed first read.
    /// SHOWUP-194's evidence: A to H at the three frames the acceptance criteria name -- 24 images -- and C to E
    /// again with the bottom taken by a keyboard-sized inset (the harness has no keyboard; only the evidence
    /// simulates one).
    func testCoordinateChatEvidence() throws {
        let dir = try folder("194-coordinate-chat")
        XCTAssertEqual(frames.count, 3, "the three ticket frames")
        let chats: [(String, ChatUi)] = [("B-start", ChatSamples.b), ("C-thread", ChatSamples.c),
                                         ("D-cancel-guide", ChatSamples.d)]
        for device in frames {
            try shoot(ChatTutorialScreen(name: "Leonie"), "A-tutorial", on: device, into: dir)
            for (name, ui) in chats {
                try shoot(ChatScreen(ui: ui, zone: DateSamples.zone), name, on: device, into: dir)
            }
            for (name, ui) in chats where ["C-thread", "D-cancel-guide"].contains(name) {
                try shoot(ChatScreen(ui: ui, zone: DateSamples.zone).safeAreaInset(edge: .bottom, spacing: 0) {
                    Color(white: 0.82).frame(height: 291)
                }, name + "-keyboard", on: device, into: dir)
            }
        }
        // 9 Nov 2026: I, J and K at 390 x 844, and D at 375 x 667 at the largest text size.
        let mid = frames.filter { $0.width == 390 && $0.height == 844 }
        let small = frames.filter { $0.width == 375 && $0.height == 667 }
        XCTAssertEqual([mid.count, small.count], [1, 1], "the 390 x 844 and 375 x 667 frames")
        for device in mid {
            for (name, ui) in [("I-load-failed", ChatSamples.i), ("J-send-failed", ChatSamples.j)] {
                try shoot(ChatScreen(ui: ui, zone: DateSamples.zone), name, on: device, into: dir)
            }
        }
        for device in small {
            try shoot(ChatScreen(ui: ChatSamples.d, zone: DateSamples.zone), "D-cancel-guide-largest", on: device,
                      type: .accessibility5, into: dir)
        }
    }

    func testDateScreenEvidence() throws {
        let dir = try folder("193-date-screen")
        var unread = DateSamples.date
        unread.unread = DateSamples.unread
        let shots: [(String, DateUi)] = [
            ("A-announced", DateUi(date: DateSamples.date, now: DateSamples.aNow, loading: false)),
            ("B-available", DateUi(date: DateSamples.date, now: DateSamples.bNow, loading: false)),
            ("C-unread", DateUi(date: unread, now: DateSamples.bNow, loading: false)),
            ("F-failed", DateUi(now: DateSamples.aNow, loading: false, failed: .network)),
        ]
        XCTAssertEqual(frames.count, 3, "the three ticket frames")
        for device in frames {
            for (name, ui) in shots {
                try shoot(DateScreen(ui: ui, zone: DateSamples.zone), name, on: device, into: dir)
            }
            // Date 01 update (SHOWUP-212): A with the one Change meet time pill (the server's `changeAllowed`).
            var withPill = DateSamples.date
            withPill.changeAllowed = true
            try shoot(DateScreen(ui: DateUi(date: withPill, now: DateSamples.aNow, loading: false), zone: DateSamples.zone),
                      "A-change-pill", on: device, into: dir)
            var matched = SearchSamples.full
            matched.showUp = ShowUpRecord(confirmed: 4, counted: 5)
            try shoot(SearchProfileView(state: SearchUiState(loading: false, queue: [matched]),
                                        zone: DateSamples.zone, readOnly: true, backLabel: DateCopy.profileBack,
                                        disabledTabs: dateLockedTabs, disabledHint: DateCopy.tabHint),
                      "E-profile", on: device, into: dir)
        }
        // D: every section in order, the footer at the foot of the scroll -- a frame as tall as the content.
        let tall = FitDevice(name: "full length", width: 390, height: 2350, top: 0, bottom: 0)
        try shoot(DateScreen(ui: DateUi(date: DateSamples.date, now: DateSamples.aNow, loading: false),
                             zone: DateSamples.zone), "D-full", on: tall, into: dir)

        // THE EXTREMES (the 4 Nov 2026 device audit), to be looked at, not only measured: the smallest
        // screen a supported iPhone shows (an SE with Display Zoom) at the largest type, its whole scroll
        // at that size, and the widest phone (an unfolded Fold 7) at the default.
        let smallest = try XCTUnwrap(edgeFitDevices.first { $0.width == 320 })
        let widest = try XCTUnwrap(edgeFitDevices.first { $0.width == 984 })
        let checkedIn = ImHereSamples.here(DateSamples.date, .you)
        let extremes: [(String, DateUi)] = [
            ("G-A-AX5", DateUi(date: DateSamples.date, now: DateSamples.aNow, loading: false)),
            ("G-C-AX5", DateUi(date: unread, now: DateSamples.bNow, loading: false)),
            ("G-checked-in-AX5", DateUi(date: checkedIn, now: DateSamples.bNow, loading: false)),
        ]
        for (name, ui) in extremes {
            try shoot(DateScreen(ui: ui, zone: DateSamples.zone), name, on: smallest, type: .accessibility5, into: dir)
        }
        // 5450 tall, not more: at the shots' 3x a taller window passes the 16384 px a drawn image may
        // have, and the fallback renderer draws shapes wrong -- capsule chips grew straight edges.
        let smallTall = FitDevice(name: "full length, smallest", width: 320, height: 5450, top: 0, bottom: 0)
        try shoot(DateScreen(ui: DateUi(date: DateSamples.date, now: DateSamples.aNow, loading: false),
                             zone: DateSamples.zone), "H-full-AX5", on: smallTall, type: .accessibility5, into: dir)
        // AX3, the largest size every other screen is held to, on the same phone.
        let smallAX3 = FitDevice(name: "full length, smallest, AX3", width: 320, height: 4200, top: 0, bottom: 0)
        try shoot(DateScreen(ui: DateUi(date: DateSamples.date, now: DateSamples.aNow, loading: false),
                             zone: DateSamples.zone), "H-full-AX3", on: smallAX3, type: .accessibility3, into: dir)
        // The two chip cards on their own at the largest type, drawn by the ordinary renderer.
        let cards = FitDevice(name: "chip cards", width: 320, height: 1800, top: 0, bottom: 0)
        try shoot(VStack(spacing: 8) {
            IntentCard(date: DateSamples.date)
            CommonCard(date: DateSamples.date)
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(Color.liqCream), "J-chips-AX5", on: cards, type: .accessibility5, into: dir)
        try shoot(DateScreen(ui: DateUi(date: DateSamples.date, now: DateSamples.aNow, loading: false),
                             zone: DateSamples.zone), "I-widest", on: widest, into: dir)
    }

    /// SHOWUP-188: A, B and C on the Search tab, D over a Likes profile in B as the sheet draws it.
    func testLocationGateEvidence() throws {
        let dir = try folder("188-location-gate")
        let shots: [(String, LocationState, Bool)] = [
            ("A-never-granted", .ask, false),
            ("B-off-for-show-up", .denied, false),
            ("C-off-on-the-phone", .servicesOff, false),
            ("D-from-likes", .denied, true),
        ]
        XCTAssertEqual(frames.count, 3, "the three ticket frames")
        for device in frames {
            for (name, state, fromLikes) in shots {
                try shoot(LocationGateView(state: state, tab: fromLikes ? .likes : .search, likes: 2,
                                           onTab: { _ in }, onLikes: {}, onBack: fromLikes ? {} : nil),
                          name, on: device, into: dir)
            }
        }
    }

    /// SHOWUP-189: Filters v2 -- A both off, B two genders with age a dealbreaker, C both on; and A with
    /// the remote flag off at 390 x 844, Check-In 05's layout plus the gender change.
    func testFiltersV2Evidence() throws {
        let dir = try folder("189-filters-v2")
        let shots: [(String, CheckInFilters)] = [
            ("A-both-off", CheckInFilters(genders: ["woman"])),
            ("B-two-genders-age-strict", CheckInFilters(genders: ["woman", "non_binary"], minAge: 28, maxAge: 35,
                                                        ageDealbreaker: true)),
            ("C-both-strict", CheckInFilters(genders: ["woman", "man", "non_binary"], minAge: 25, maxAge: 40,
                                             distanceKm: 15, ageDealbreaker: true, distanceDealbreaker: true)),
        ]
        for device in frames {
            for (name, filters) in shots {
                try shoot(CheckInFiltersView(filters: filters, dealbreakers: true), name, on: device, into: dir)
            }
        }
        let mid = try XCTUnwrap(frames.first { $0.width == 390 })
        try shoot(CheckInFiltersView(filters: CheckInFilters(genders: ["woman"])), "A-flag-off", on: mid, into: dir)
    }

    /// SHOWUP-184: the interim no-results screen (27 Oct 2026), the kit's search-empty in normal mode,
    /// in the Freemium queue and the Premium grid.
    func testSearchNoResultsEvidence() throws {
        let dir = try folder("184-no-results")
        var queue = SearchUiState()
        queue.loading = false
        var grid = SearchSamples.gridRest()
        grid.grid = PremiumList(loading: false)
        for device in frames {
            try shoot(SearchProfileView(state: queue, zone: SearchSamples.zone), "queue", on: device, into: dir)
            try shoot(SearchGridView(state: grid, zone: SearchSamples.zone), "grid", on: device, into: dir)
        }
    }

    /// Date 05's and the Date 02 update's evidence at the three ticket frames, named `<letter>-<name>-<w>x<h>.png` as
    /// Android's: the SHOWUP-196 frames SHOWUP-221 left as built, SHOWUP-220 A to F, SHOWUP-221 A to H.
    func testChangeTimeAndPlaceEvidence() throws {
        XCTAssertEqual(frames.count, 3, "the three ticket frames")
        let kept: [(String, String)] = [
            ("C", "sent-waiting"), ("D", "date-yours-waiting"), ("E", "request-chat-open"), ("G", "agreed"),
            ("I", "locked-pill"), ("K", "suggest-failed"), ("L", "agree-failed"), ("L-thread", "agree-failed-in-chat"),
        ]
        let chat: [(String, String)] = [
            ("A", "start-seven-chips"), ("B", "arrived-runs-im-here"), ("C", "guide-time-open"), ("D", "guide-time-closed"),
            ("E", "call-off-card"), ("F", "after-meet-time"),
        ]
        let change: [(String, String)] = [
            ("A", "time-picker"), ("B", "received"), ("C", "you-kept"), ("D", "they-kept"), ("E", "expired"),
            ("F", "request-chat-locked"), ("G", "early-card-first"),
        ]
        let dir196 = try folder("196-change-time"), dir220 = try folder("220-coordinate-chat"), dir221 = try folder("221-change-time")
        for device in frames {
            for (letter, name) in kept { try shoot(ChangeSamples.frame(letter), "\(letter)-\(name)", on: device, into: dir196) }
            for (letter, name) in chat { try shoot(ChatUpdateSamples.frame("220\(letter)"), "\(letter)-\(name)", on: device, into: dir220) }
            for (letter, name) in change { try shoot(ChangeSamples.frame("221\(letter)"), "\(letter)-\(name)", on: device, into: dir221) }
        }
    }

    /// SHOWUP-213's evidence: A to J and L at the three frames the acceptance criteria name -- 33 images, named
    /// `<letter>-<name>.png` as Android's. K is Date 03's sheet, which that ticket's evidence holds. E, F and L are taller
    /// than the 375 x 667 frame: the sheet scrolls inside its shell and the picture is taken at the end of that scroll,
    /// where the end button's state and Head out now and Stay for now sit.
    func testEndAndReportEvidence() throws {
        let dir = try folder("213-end-report")
        XCTAssertEqual(frames.count, 3, "the three ticket frames")
        let names: [(String, String)] = [
            ("A", "end-date-locked"), ("B", "did-you-meet"), ("C", "thanks-for-showing-up"), ("D", "met-for-a-fact"),
            ("E", "not-here-before-meet-10"), ("F", "not-here-after-meet-10"), ("G", "thanks-for-waiting"),
            ("H", "end-failed"), ("I", "report-a-problem"), ("J", "report-met-for-a-fact"), ("L", "not-comfortable"),
        ]
        XCTAssertEqual(names.map(\.0), DateEndSamples.evidenceLetters)
        for device in frames {
            for (letter, name) in names {
                try shoot(DateEndSamples.frame(letter, scrollToEnd: ["E", "F", "L"].contains(letter)),
                          "\(letter)-\(name)", on: device, into: dir)
            }
        }
    }

    /// SHOWUP-214's evidence: A to H at the three frames -- 24 images. The sheet (A to E) is taller than the 375 x 667
    /// frame and is taken at the end of its own scroll, where the message, choices and error sit; F, G and H come to rest
    /// at the end of their column, where the CTA is.
    func testCancelDateEvidence() throws {
        let dir = try folder("214-cancel")
        XCTAssertEqual(frames.count, 3, "the three ticket frames")
        let names: [(String, String)] = [
            ("A", "sheet-chat-locked"), ("B", "message-written"), ("C", "sheet-chat-open"), ("D", "from-meet-minus-45"),
            ("E", "cancel-failed"), ("F", "you-cancelled"), ("G", "they-cancelled"), ("H", "they-cancelled-you-were-here"),
        ]
        for device in frames {
            for (letter, name) in names {
                try shoot(CancelSamples.frame(letter, scrollToEnd: true), "\(letter)-\(name)", on: device, into: dir)
            }
        }
    }

    /// SHOWUP-217's evidence: Date 08's frames A to E at the three frames the ticket names -- 15 images -- and E again at
    /// 375 x 667 scrolled to the end (1 more): E is the only frame whose rows run past that phone (A to D need no scroll there,
    /// `PartnerEndedFitTests` asserts it), and its CTA stays pinned under them. Android's `SHOWUP-217` block, shot for shot.
    func testPartnerEndedEvidence() throws {
        let dir = try folder("217-partner-ended")
        XCTAssertEqual(frames.count, 3, "the three ticket frames")
        let payloads: [(String, PartnerScreen, Bool)] = [
            ("A-not-confirmed", .endedNotConfirmed, false), ("B-didnt-find", .endedDidntFind, false),
            ("C-met", .endedMet, false), ("D-confirmed-you", .confirmedYou, false),
            ("E-uncomfortable", .endedUncomfortable, true),
        ]
        for device in frames {
            for (name, screen, _) in payloads {
                try shoot(PartnerEndedSamples.frame(screen), name, on: device, into: dir)
            }
        }
        for device in frames where (device.width, device.height) == (375, 667) {
            for (name, screen, scrolled) in payloads where scrolled {
                try shoot(PartnerEndedSamples.frame(screen, scrollToEnd: true), "\(name)-scrolled-end", on: device, into: dir)
            }
        }
    }

    /// SHOWUP-201's evidence: Date 10, Match Mate's card on the Date screen scrolled to it, at the three frames the ticket
    /// names -- 3 images -- and once more at 375 x 667 with the longest question of the seed (ib_024), the one that grows the
    /// panel, to show nothing clipped (1 more), then the Definition of Done's two extremes: the longest at 320 x 686 and the
    /// default card at 440 x 956 (2 more) -- 6 in all, as Android's.
    func testMatchMateEvidence() throws {
        let dir = try folder("201-match-mate")
        XCTAssertEqual(frames.count, 3, "the three ticket frames")
        for device in frames {
            try shoot(MatchMateSamples.dateFrame(question: MatchMateSamples.short.text), "match-mate", on: device, into: dir)
        }
        for device in frames where (device.width, device.height) == (375, 667) {
            try shoot(MatchMateSamples.dateFrame(question: MatchMateSamples.longest.text), "ib_024", on: device, into: dir)
        }
        let narrowest = try XCTUnwrap(fitDevices.first { ($0.width, $0.height) == (320, 686) })
        let widest = try XCTUnwrap(fitDevices.first { ($0.width, $0.height) == (440, 956) })
        try shoot(MatchMateSamples.dateFrame(question: MatchMateSamples.longest.text), "ib_024", on: narrowest, into: dir)
        try shoot(MatchMateSamples.dateFrame(question: MatchMateSamples.short.text), "match-mate", on: widest, into: dir)
        let written = try FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.hasSuffix(".png") }
        XCTAssertEqual(written.count, 6, "the card at the three sizes, ib_024 at 375 x 667 and 320 x 686, the card at 440 x 956")
    }

    /// SHOWUP-218's evidence: Date 09's A to E at the three frames the ticket names, as shipped (15) and with flow 10, the
    /// variant the design draws (15); and SHOWUP-219's: Date 12's A to C at 390 x 844 (3). Android's block, shot for shot. The
    /// delete refusal is a system alert, which a hosted view does not draw: it is seen on a phone from the States page.
    func testClosedDateEvidence() throws {
        let nine = try folder("218-closed-at-plus-2h")
        XCTAssertEqual(frames.count, 3, "the three ticket frames")
        let cases: [(String, EndCase)] = [("A-met", .met), ("B-both-tapped", .both), ("C-only-you", .you), ("D-only-other", .other), ("E-nobody", .nobody)]
        for device in frames {
            for (name, endCase) in cases {
                try shoot(PartnerEndedSamples.closed(endCase, reviews: false), name, on: device, into: nine)
                try shoot(PartnerEndedSamples.closed(endCase, reviews: true), "\(name)-with-reviews", on: device, into: nine)
            }
        }
        let twelve = try folder("219-account-gone")
        let gone: [(String, EndCase)] = [("A-before-meet", .goneBeforeMeet), ("B-was-here", .goneHere), ("C-was-not", .goneNotHere)]
        for device in frames where (device.width, device.height) == (390, 844) {
            for (name, endCase) in gone {
                try shoot(PartnerEndedSamples.closed(endCase), name, on: device, into: twelve)
            }
        }
    }

    /// SHOWUP-212's evidence, the Date 01 update, named as Android's `SHOWUP-212` block with `ios-` for `android-`, twelve
    /// images: A (the Change meet time pill; the pinned bar covers the card from its line down, as the sheet's A has it),
    /// A with the pill, its line and the Report card clear of the bar, B, G and J at 390 x 844; H and I at 390 x 844
    /// scrolled to the end, where the quiet line and the card are, and again at the top (`-top`); D, A at the end of its
    /// scroll, at 375 x 667, 390 x 844 and 430 x 932. The frames are the States page's (`DateUpdateSamples.frame`), Match
    /// Mate's card on ib_017.
    func testDateUpdateEvidence() throws {
        let dir = try folder("212-date-update")
        XCTAssertEqual(frames.count, 3, "the three ticket frames")
        let phone = try XCTUnwrap(frames.first { ($0.width, $0.height) == (390, 844) })
        let toEnd: (String) -> AnyView = { AnyView(DateUpdateSamples.frame($0).environment(\.dateScrollsToEnd, true)) }
        try shoot(DateUpdateSamples.frame("A"), "ios-A-locked-pill", on: phone, into: dir)
        try shoot(DateUpdateSamples.frame("A-pill"), "ios-A-pill-visible", on: phone, into: dir)
        try shoot(DateUpdateSamples.frame("B"), "ios-B-available-im-here-bar", on: phone, into: dir)
        try shoot(DateUpdateSamples.frame("G"), "ios-G-after-your-im-here", on: phone, into: dir)
        try shoot(DateUpdateSamples.frame("J"), "ios-J-call-off-request", on: phone, into: dir)
        try shoot(toEnd("H"), "ios-H-you-suggested-another-time", on: phone, into: dir)
        try shoot(DateUpdateSamples.frame("H"), "ios-H-top", on: phone, into: dir)
        try shoot(toEnd("I"), "ios-I-you-cant-make-it", on: phone, into: dir)
        try shoot(DateUpdateSamples.frame("I"), "ios-I-top", on: phone, into: dir)
        for device in frames { try shoot(toEnd("D-end"), "ios-D-end", on: device, into: dir) }
        // D as a full-page capture (the ticket): ONE tall image of the whole column, hero to the end, the footer and the
        // TabBar at its bottom and nothing scrolling. The frame is the column's own measured height (Android's probe does
        // the same), never a fixed one: a fixed 2800 left blank cream above the footer.
        for device in frames {
            let height = contentHeight(of: DateUpdateSamples.frame("D-end"), on: device)
            XCTAssertGreaterThan(height, device.height, "D scrolls on \(device.described): its full page is taller than the phone")
            let tall = FitDevice(name: "full page", width: device.width, height: height, top: device.top, bottom: device.bottom)
            try shoot(DateUpdateSamples.frame("D-end"), "ios-D-full", on: tall, into: dir)
        }
        let written = try FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.hasSuffix(".png") }
        XCTAssertEqual(written.count, 15, "A, A-pill-visible, B, G, J, H, H-top, I, I-top, D-end at the three frames and D-full at the three")
    }

    /// SHOWUP-211's evidence, Date 03 I'm here, named as Android's with `ios-` for `android-`: A, E, H, J, K, N, O and Q at
    /// the three frames the ticket names (24); A and K at the largest text on 375 x 667 and 390 x 844 -- at AX2, the size
    /// nearest Android's 200 % and so the pair to compare, and at AX5, iOS's own largest (8); and A at both scrolled to
    /// the end of the column on 375 x 667, where Cancel this date has to clear the grown footer (2). 34 in all. The frames
    /// are the States page's (`ImHereSamples.frame`); O and P draw the scanner without a camera, its ground where the
    /// picture would be.
    func testImHereEvidence() throws {
        let dir = try folder("211-im-here")
        XCTAssertEqual(frames.count, 3, "the three ticket frames")
        let names: [(String, String)] = [
            ("A", "im-here-bar"), ("E", "no-location-fix"), ("H", "your-code-first-to-tap"),
            ("J", "partner-is-here-guard"), ("K", "after-your-im-here"), ("N", "what-the-other-person-sees"),
            ("O", "scan-their-code"), ("Q", "you-are-both-here"),
        ]
        for device in frames {
            for (letter, name) in names {
                try shoot(ImHereSamples.frame(letter), "ios-\(letter)-\(name)", on: device, into: dir)
            }
        }
        let largest: [(DynamicTypeSize, String)] = [(.accessibility2, "ax2"), (.accessibility5, "ax5")]
        for device in frames where device.width < 430 {
            for (type, size) in largest {
                for (letter, name) in names where letter == "A" || letter == "K" {
                    try shoot(ImHereSamples.frame(letter), "ios-\(letter)-\(name)-largest-text-\(size)", on: device,
                              type: type, into: dir)
                }
            }
        }
        for device in frames where (device.width, device.height) == (375, 667) {
            for (type, size) in largest {
                try shoot(ImHereSamples.frame("A").environment(\.dateScrollsToEnd, true),
                          "ios-A-im-here-bar-largest-text-scrolled-end-\(size)", on: device, type: type, into: dir)
            }
        }
        let written = try FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.hasSuffix(".png") }
        XCTAssertEqual(written.count, 34, "24 at the three frames, 8 at the largest text, 2 scrolled to the end")
    }

    /// SHOWUP-216's evidence (Date 03 addendum 1), named as Android's with `ios-`: A, Precise location is off, at 375 x 667
    /// and 390 x 844; A-partner (Leonie here, `Scan` as the second button) at 390 x 844; B, the card after meet + 30, and C,
    /// the four-row location step, at 375 x 667 and 390 x 844; then addendum 2's D (the bar after meet + 30, nobody here)
    /// and E (`Show my code`) at both. Eleven in all. The frames are the States page's pictures
    /// (`ImHereSamples.frame`, `locationStep`).
    func testAddendumEvidence() throws {
        let dir = try folder("216-addendum")
        XCTAssertEqual(frames.count, 3, "the three ticket frames")
        let small = try XCTUnwrap(frames.first { ($0.width, $0.height) == (375, 667) })
        let phone = try XCTUnwrap(frames.first { ($0.width, $0.height) == (390, 844) })
        for device in [small, phone] {
            try shoot(ImHereSamples.locationStep(), "ios-C-location-step", on: device, into: dir, exactInsets: true)
            try shoot(ImHereSamples.frame("approx"), "ios-A-precise-off", on: device, into: dir,
                      exactInsets: true, checkSheet: true)
            // Scrolled to rest with the card at the top: unscrolled, Scan and Open chat sit under the pinned footer at
            // 375 x 667 (the same device-size trap as SHOWUP-212's A-pill-visible).
            try shoot(ImHereSamples.frame("N-closed").environment(\.dateScrollsToCoordinate, true),
                      "ios-B-after-meet-30", on: device, into: dir, exactInsets: true)
            try shoot(ImHereSamples.frame("C"), "ios-D-bar-after-window", on: device, into: dir, exactInsets: true)
            try shoot(ImHereSamples.frame("code-closed"), "ios-E-show-my-code", on: device, into: dir,
                      exactInsets: true, checkSheet: true)
        }
        try shoot(ImHereSamples.frame("approx-partner"), "ios-A-partner", on: phone, into: dir,
                  exactInsets: true, checkSheet: true)
        let written = try FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.hasSuffix(".png") }
        XCTAssertEqual(written.count, 11, "A at two frames, A-partner at one, B to E at two each")
    }

    /// SHOWUP-215's evidence: Date 11's frames A to L at the three frames the ticket names -- 36 images. A to D and F to I are the
    /// chat (G and H with their sheet), E the Date screen, J to L the outcomes scrolled to rest so the pinned CTA is seen. The
    /// frames are the States page's pictures (`CallOffSamples.frame`); every letter is also a live row on the demo date.
    func testCallOffEvidence() throws {
        let dir = try folder("215-call-off")
        XCTAssertEqual(frames.count, 3, "the three ticket frames")
        for device in frames {
            for letter in CallOffFrames.letters {
                let sheet = letter == "G" || letter == "H"
                try shoot(CallOffSamples.frame(letter, scrollToEnd: CallOffFrames.outcomeLetters.contains(letter)),
                          "ios-\(letter)", on: device, into: dir, exactInsets: true, checkSheet: sheet)
            }
        }
        let written = try FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.hasSuffix(".png") }
        XCTAssertEqual(written.count, 36, "twelve frames at three sizes")
    }
}
