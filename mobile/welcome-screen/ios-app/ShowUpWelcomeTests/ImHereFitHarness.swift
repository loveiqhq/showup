// ImHereFitHarness.swift
// ShowUp · Date 03's frames and the rules they are held to, on every phone at every Dynamic Type size (SHOWUP-211,
// Task 7). Android's `ImHereFitFrames.kt`, rule for rule where iOS can measure it; the sweeps are `ImHereFitSweeps.swift`.
//
// THE FRAMES ARE THE DEV FRAMES. Every render is `ImHereSamples.frame(id)` -- the ticket's kit props, the picture the
// States page opens and the evidence photographs -- except the gate's six states, which differ by more than the dev
// frame's one. Beside A to Q: the dev-only Report entry in and before the window (R15), the states the app draws between
// the table's frames (`ImHereSamples.variants`), and the date location gate in the six states 195's sweep held it to
// (its fit left with `ArrivalFitTests` in 6b and comes back here). 35 frames including the four addendum states.
//
// THE RULES, as Android's, measured through the views' fit anchors (iOS has no element tree to walk -- see the note at
// the end of `FitDevices.swift`, so "nothing clipped" is held only where an anchor can say it):
//
//  1. every touch area 44 both ways, none partly on another (with a sheet or the scanner up, only its own controls);
//  2. no word broken between two letters -- the widest word of each paragraph the surface draws, at the type size,
//     inside its column: the bars' at every size (their layouts reserve it); the sheets' and the scanner's up to AX2,
//     the size nearest Android's 200 %, its largest. Past AX2 iOS goes on to 310 %, where a 26 pt headline is 81 pt
//     and a word like `location…` is wider than a 320 phone: the I'm here sheets draw their copy with `PrettyText`,
//     not `FitWords`, so AX3 to AX5 are not asserted there (task-7-report.md);
//  3. the footer bar (A, B, C; K, M) inside the screen, its buttons inside it, on the TabBar: ALWAYS on the three
//     evidence phones up to AX2 (the ticket: "the footer grows and the scroll above absorbs it", Android's rule at all
//     its sizes), elsewhere unless bar + TabBar pass 70 % of the screen (`dateBarInFlow`), where it ends the column;
//  4. the Date screen scrolled to its end rests its last item above the footer, and a bar in the column above the
//     TabBar; the cards in the 16 gutters, none on the next (N's included);
//  5. the frame's primary actions are drawn, and what the ticket has none of is not; on the three evidence phones at the
//     default type the primary actions and the surface's copy lie wholly inside what is visible -- under the sheet's
//     88 % cap and its own top, above the foot; N's card and buttons above the footer (`ImHereFitEvidencePhoneTests`);
//  6. SCROLL ONLY WHERE THE TICKET ALLOWS: the Date screen's column; a sheet only at its 88 % cap; the scanner's middle
//     only once the viewfinder has given way to its 160;
//  7. the viewfinder never under 160, and the reference's 250 at the default type on every `fitDevices` phone;
//  8. the gate's CTA whole on the screen and above the TabBar, its date card in the gutters, the late pill inside it,
//     the headline's widest word (as `FitWords` draws it) inside its box.
//
// THE RUNNER CUTS A TEST OFF AT ABOUT TEN MINUTES, so the sweep is twelve small classes -- four groups of frames times
// three bands of type sizes, each band two tests of two sizes -- and every layout runs inside an `autoreleasepool`.

import SwiftUI
import XCTest
@testable import ShowUpWelcome

// Use the same safe area in the addendum screenshots and the fit measurements.
@MainActor
func imHereInsetView(_ view: AnyView, on device: FitDevice) -> AnyView {
    AnyView(view
        .safeAreaInset(edge: .top, spacing: 0) { Color.clear.frame(height: device.top) }
        .safeAreaInset(edge: .bottom, spacing: 0) { Color.clear.frame(height: device.bottom) })
}

private final class ImHereFitScale {
    var value: CGFloat = 1
}

/// Reads the `@ScaledMetric(relativeTo: .body)` factor at the environment's type size: what every `PrettyText` multiplies
/// its font by.
private struct ImHereFitScaleProbe: View {
    let box: ImHereFitScale
    @ScaledMetric(relativeTo: .body) private var factor: CGFloat = 1

    var body: some View {
        let _ = box.value = factor
        Color.clear
    }
}

/// One render: its label and what is drawn.
struct ImHereFitFrame {
    let label: String
    let view: AnyView
}

/// The frames and the rules' tables.
@MainActor
enum ImHereFit {
    static let screens = ["A", "B", "C", "K", "K-no-end", "M", "N", "N-you-here", "N-closed"]
    static let sheetsOverA = ["D", "E", "F", "G", "G-partner", "I", "approx", "approx-partner", "code-closed"]
    static let sheetsAfter = ["H", "H-loading", "J", "J-busy", "L", "Q", "Q-no-list", "first", "first-closed"]
    static let scanner = ["O", "P"]

    /// The type sizes, in the pairs each test sweeps: Small, Mid and Large are two pairs each.
    static let small: [[DynamicTypeSize]] = [[.xSmall, .small], [.medium, .large]]
    static let mid: [[DynamicTypeSize]] = [[.xLarge, .xxLarge], [.xxxLarge, .accessibility1]]
    static let large: [[DynamicTypeSize]] = [[.accessibility2, .accessibility3], [.accessibility4, .accessibility5]]

    static func frames(_ ids: [String]) -> [ImHereFitFrame] {
        ids.map { ImHereFitFrame(label: $0, view: AnyView(ImHereSamples.frame($0))) }
    }

    private static func gate(_ label: String, _ state: LocationState, now: Date, day: String = "today",
                             place: String? = "Cafe Krone") -> ImHereFitFrame {
        ImHereFitFrame(label: label, view: AnyView(
            ProfileLocationView(state: state, context: .date(LocationDateContext(
                name: "Leonie", meetDay: day, meetAt: DateSamples.meet, place: place, photoUrl: nil, now: now,
                zone: DateSamples.zone, onTab: { _ in })))))
    }

    /// The date location gate, 195 G's six: not determined, denied, services off; today, after the meet, tomorrow; no
    /// place. The dev frame `gate` is the second of them at the sheet's clock.
    static var gates: [ImHereFitFrame] {
        let meet = DateSamples.meet
        return [gate("gate not determined, today", .ask, now: DateSamples.bNow),
                gate("gate denied, today", .denied, now: DateSamples.bNow),
                gate("gate services off, today", .servicesOff, now: DateSamples.bNow),
                gate("gate denied, after the meet", .denied, now: meet.addingTimeInterval(10 * 60)),
                gate("gate denied, tomorrow", .denied, now: meet.addingTimeInterval(-20 * 3600), day: "tomorrow"),
                gate("gate denied, no place", .denied, now: DateSamples.bNow, place: nil)]
    }

    /// What each frame is for: the anchors that must be drawn (and wholly visible on the evidence phones at the default
    /// type).
    static func primary(_ label: String) -> [String] {
        switch label {
        case "A", "B": return [FitAnchorID.imHereBarButton]
        case "C": return [FitAnchorID.imHereBarShow, FitAnchorID.imHereBarScan]
        case "K": return [FitAnchorID.statusBarPartner, FitAnchorID.endBarButton]
        case "K-no-end": return [FitAnchorID.statusBarPartner]
        case "M": return [FitAnchorID.endBarButton]
        case "N": return ["date:arrival-card", FitAnchorID.imHereCardTap, FitAnchorID.imHereCardScan,
                          FitAnchorID.imHereBarButton]
        case "N-you-here": return ["date:arrival-card", FitAnchorID.endBarButton]
        // Addendum 1 frame B: no I'm here on the card, the scan and Open chat in its place, the bar under it is C's.
        case "N-closed": return ["date:arrival-card", FitAnchorID.imHereCardClosedLine, FitAnchorID.imHereCardScan,
                                 FitAnchorID.imHereCardOpen, FitAnchorID.imHereBarShow, FitAnchorID.imHereBarScan]
        case "D": return [FitAnchorID.imHereSecondary]
        case "E", "G", "G-partner", "approx", "approx-partner": return [FitAnchorID.imHerePrimary, FitAnchorID.imHereSecondary, FitAnchorID.imHereQuiet]
        case "F": return [FitAnchorID.imHerePrimary, FitAnchorID.imHereQuiet]
        case "H", "L": return [FitAnchorID.imHereCode, FitAnchorID.imHerePrimary, FitAnchorID.imHereQuiet]
        case "H-loading": return [FitAnchorID.imHereCodePending, FitAnchorID.imHerePrimary, FitAnchorID.imHereQuiet]
        case "I", "code-closed": return [FitAnchorID.imHereCode, FitAnchorID.imHerePrimary]
        case "J", "J-busy": return [FitAnchorID.imHereSecondary, FitAnchorID.imHerePrimary]
        case "Q": return [FitAnchorID.imHereIceBreaker, FitAnchorID.imHerePrimary]
        case "Q-no-list": return [FitAnchorID.imHerePrimary]
        case "first": return [FitAnchorID.imHerePrimary, FitAnchorID.imHereSecondary]
        case "first-closed": return [FitAnchorID.imHereSecondary]
        case "O": return [FitAnchorID.imHereScannerClose, FitAnchorID.imHereViewfinder]
        case "P": return [FitAnchorID.imHereScannerClose, FitAnchorID.imHereViewfinder, FitAnchorID.imHereScanError,
                          FitAnchorID.imHereScanRetry]
        default: return label.hasPrefix("gate") ? [FitAnchorID.gateCta] : ["NO PRIMARY ACTION NAMED FOR \(label)"]
        }
    }

    /// What a frame must NOT draw: H's `Confirmed` only on H, no secondary on F, I's one button, no card without a list,
    /// K's End date only while the end routes are on, M's card cleared, the first sheet's I'm here only in the window,
    /// the scanner's hint or its error.
    static func absent(_ label: String) -> [String] {
        switch label {
        case "I", "code-closed": return [FitAnchorID.imHereConfirmed, FitAnchorID.imHereQuiet]
        case "N-closed": return [FitAnchorID.imHereCardTap]
        case "L": return [FitAnchorID.imHereConfirmed]
        case "F": return [FitAnchorID.imHereSecondary]
        case "Q-no-list": return [FitAnchorID.imHereIceBreaker]
        case "K-no-end": return [FitAnchorID.endBarButton]
        case "M": return [FitAnchorID.statusBarPartner, "date:arrival-card"]
        case "first-closed": return [FitAnchorID.imHerePrimary]
        case "O": return [FitAnchorID.imHereScanRetry, FitAnchorID.imHereScanError]
        case "P": return [FitAnchorID.imHereScanHint]
        default: return []
        }
    }

    /// The surface's copy each frame draws, for rule 5's visibility on the evidence phones.
    static func copy(_ label: String) -> [String] {
        switch label {
        case "A", "B", "C", "N", "N-closed": return [FitAnchorID.imHereBarText]
        case "K", "K-no-end", "M", "N-you-here": return [FitAnchorID.statusBarText]
        case "O": return [FitAnchorID.imHereScanHint]
        case "P": return [FitAnchorID.imHereScanError]
        default: return label.hasPrefix("gate") ? [] : [FitAnchorID.imHereTitle, FitAnchorID.imHereBody]
        }
    }

    /// A paragraph a frame draws: the anchor whose width is its column (less `inset`), its text, and its font.
    struct Paragraph {
        let anchor: String
        let text: String
        let font: UIFont
        var inset: CGFloat = 0
    }

    private static let name = "Leonie"
    private static let place = "Cafe Krone"

    private static func named(_ template: String) -> String { ImHereCopy.named(template, name) }

    /// The sheets' headline and body by frame, the scanner's hint or error, the bars' two lines -- in the fonts the views
    /// draw them in (`ImHereSheets.swift`, `ImHereBar.swift`, `DateStatusBar.swift`, `ImHereScanner.swift`).
    static func paragraphs(_ label: String) -> [Paragraph] {
        let lora26 = chatFont(PS.loraBold, 26, .bold)
        let body15 = chatFont(PS.manropeRegular, 15, .regular)
        let body145 = chatFont(PS.manropeRegular, 14.5, .regular)
        func sheet(_ title: String, _ body: String, _ font: UIFont = body15) -> [Paragraph] {
            [Paragraph(anchor: FitAnchorID.imHereTitle, text: title, font: lora26),
             Paragraph(anchor: FitAnchorID.imHereBody, text: body, font: font)]
        }
        let barTitle = Paragraph(anchor: FitAnchorID.imHereBarText, text: named(ImHereCopy.barTitle),
                                 font: chatFont(PS.loraBold, 18, .bold))
        let barLine = chatFont(PS.manropeRegular, 12.5, .regular)
        let statusTitle = Paragraph(anchor: FitAnchorID.statusBarText, text: named(ImHereCopy.barTitle),
                                    font: chatFont(PS.manropeBold, 13.5, .bold))
        let statusLine = chatFont(PS.manropeRegular, 11.5, .regular)
        switch label {
        case "A", "B", "N":
            return [barTitle, Paragraph(anchor: FitAnchorID.imHereBarText,
                                        text: ImHereCopy.barLineText(opens: "18:50", closes: "19:30"), font: barLine)]
        case "C", "N-closed":
            return [barTitle, Paragraph(anchor: FitAnchorID.imHereBarText, text: named(ImHereCopy.barClosedBothWays), font: barLine)]
        case "K", "K-no-end":
            return [statusTitle, Paragraph(anchor: FitAnchorID.statusBarText, text: named(ImHereCopy.statusWaitingLine),
                                           font: statusLine)]
        case "M", "N-you-here":
            return [statusTitle, Paragraph(anchor: FitAnchorID.statusBarText, text: ImHereCopy.statusBothLine,
                                           font: statusLine)]
        case "D": return sheet(ImHereCopy.locatingTitle, ImHereCopy.placed(ImHereCopy.locatingBody, place))
        case "E": return sheet(ImHereCopy.noFixTitle, ImHereCopy.noFixBody)
        case "F": return sheet(ImHereCopy.notSavedTitle, ImHereCopy.notSavedBody)
        case "approx", "approx-partner": return sheet(ImHereCopy.approxTitle, ImHereCopy.placed(ImHereCopy.approxBody, place))
        case "G", "G-partner": return sheet(ImHereCopy.tooFarTitle, ImHereCopy.placed(ImHereCopy.tooFarBody, place))
        case "H", "H-loading": return sheet(ImHereCopy.qrFirstTitle, named(ImHereCopy.qrFirstBody), body145)
        case "I": return sheet(named(ImHereCopy.qrFallbackTitle), named(ImHereCopy.qrFallbackBody), body145)
        case "code-closed": return sheet(named(ImHereCopy.qrFallbackTitle), named(ImHereCopy.qrClosedBody), body145)
        case "L": return sheet(named(ImHereCopy.qrArrivedTitle), named(ImHereCopy.qrArrivedBody), body145)
        case "J", "J-busy": return sheet(named(ImHereCopy.guardTitle), named(ImHereCopy.guardBody))
        case "Q", "Q-no-list": return sheet(ImHereCopy.bothTitle, named(ImHereCopy.bothBody))
        case "first": return sheet(ImHereCopy.firstTitle, ImHereCopy.firstBody)
        case "first-closed": return sheet(ImHereCopy.firstTitle, ImHereCopy.firstBodyClosedText("18:50"))
        case "O": return [Paragraph(anchor: FitAnchorID.imHereScanHint, text: named(ImHereCopy.scannerHint), font: body15)]
        case "P":
            // The box's 15 padding each side (14 + the 1 pt border), the mark's 17 and its 9.
            return [Paragraph(anchor: FitAnchorID.imHereScanError, text: named(ImHereCopy.scanError),
                              font: chatFont(PS.manropeSemi, 14, .semibold), inset: 30 + 17 + 9)]
        default: return []
        }
    }

    static let cards = ["date:hero", "date:arrival-card", "date:time-card", "date:coordinate", "date:report",
                        "date:intent", "date:actions", "date:about", "date:common", "date:works"]

    /// 375 x 667, 390 x 844 and 430 x 932: the ticket's evidence phones.
    static func isEvidencePhone(_ device: FitDevice) -> Bool {
        [(CGFloat(375), CGFloat(667)), (390, 844), (430, 932)].contains { $0.0 == device.width && $0.1 == device.height }
    }
}

/// The sweeps' base: layout, the rules, the summary. Subclasses only name their frames and sizes.
@MainActor
class ImHereFitCase: XCTestCase {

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

    struct Shot {
        let frames: [String: CGRect]
        let taps: [FitTap]
    }

    var phones: [FitDevice] { fitDevices + edgeFitDevices }

    /// `view` on `device` at `type`, given `settle` seconds (a sheet's rise is 28 pt over 0.36 s; the sweep's rules are
    /// sizes and relative places, which do not wait for it; rule 5's absolute places do).
    ///
    /// `exactInsets`: the device's own safe-area insets, set from SwiftUI. `FixedInsetWindow` overrides only the public
    /// getter, which UIKit's own safe-area propagation does not read, so the hosted view gets the simulator's instead --
    /// 54 on top (the CI phone's status bar) and none below, whatever `device` says (CI, 12 Dec 2026: N's card and H's
    /// sheet 34 lower on the 375 x 667 than that phone draws them). The sweep's relative rules do not depend on it;
    /// rule 5's absolute places, measured against `device.top` and its foot, do.
    func layout(_ view: AnyView, on device: FitDevice, type: DynamicTypeSize, settle: TimeInterval = 0.05,
                exactInsets: Bool = false) -> Shot {
        autoreleasepool { shot(view, on: device, type: type, settle: settle, exactInsets: exactInsets) }
    }

    private func shot(_ view: AnyView, on device: FitDevice, type: DynamicTypeSize, settle: TimeInterval,
                      exactInsets: Bool) -> Shot {
        let sink = Sink()
        let placed = exactInsets ? imHereInsetView(view, on: device) : view
        let root = placed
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
        // With exact insets UIKit's are ignored altogether: the two `safeAreaInset`s above are the only ones.
        if exactInsets { controller.safeAreaRegions = [] }
        let window = FixedInsetWindow(frame: CGRect(x: 0, y: 0, width: device.width, height: device.height))
        window.fixedInsets = UIEdgeInsets(top: device.top, left: 0, bottom: device.bottom, right: 0)
        window.rootViewController = controller
        window.isHidden = false
        window.layoutIfNeeded()
        controller.view.setNeedsLayout()
        controller.view.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(settle))
        controller.view.layoutIfNeeded()
        window.isHidden = true
        window.rootViewController = nil
        return Shot(frames: sink.frames, taps: sink.taps)
    }

    private var scaleCache: [DynamicTypeSize: CGFloat] = [:]

    /// What `@ScaledMetric(relativeTo: .body)` reads as at `type`, read from a hosted view.
    func scale(_ type: DynamicTypeSize) -> CGFloat {
        if let known = scaleCache[type] { return known }
        let box = ImHereFitScale()
        let controller = UIHostingController(rootView: ImHereFitScaleProbe(box: box).environment(\.dynamicTypeSize, type))
        let window = FixedInsetWindow(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
        window.rootViewController = controller
        window.isHidden = false
        window.layoutIfNeeded()
        controller.view.layoutIfNeeded()
        window.isHidden = true
        window.rootViewController = nil
        scaleCache[type] = box.value
        return box.value
    }

    // MARK: the rules

    /// Rule 1: every touch area 44 both ways, and no two partly on each other. With a sheet or the scanner up nothing
    /// under it answers, so only its own controls are compared; a control in the column passing under the pinned footer
    /// is not an overlap (the footer is on top and the control scrolls clear).
    private func tapFailures(_ shot: Shot, _ tag: String) -> [String] {
        var failures: [String] = []
        let areas = shot.taps.filter { $0.frame.width > 0 && $0.frame.height > 0 }
        for tap in areas where tap.frame.width < 43.5 || tap.frame.height < 43.5 {
            failures.append("\(tag): TAP AREA UNDER 44 (\(tap.frame.width) x \(tap.frame.height) at \(tap.frame.origin))")
        }
        func holds(_ a: CGRect, _ b: CGRect) -> Bool { a.insetBy(dx: -0.5, dy: -0.5).contains(b) }
        let live = areas.contains(where: \.modal) ? areas.filter(\.modal) : areas
        for i in live.indices {
            for j in live.indices where j > i {
                if live[i].pinned != live[j].pinned { continue }
                let a = live[i].frame
                let b = live[j].frame
                if holds(a, b) || holds(b, a) { continue }
                let both = a.intersection(b)
                if !both.isNull, both.width > 0.5, both.height > 0.5 {
                    failures.append("\(tag): TAP AREAS OVERLAP at \(a.origin) and \(b.origin) by \(both.width) x \(both.height)")
                }
            }
        }
        return failures
    }

    /// Rules 1 to 4 and 6 to 8, and 5's drawn / not drawn, for one layout.
    func failures(_ shot: Shot, _ frame: ImHereFitFrame, on device: FitDevice, type: DynamicTypeSize) -> [String] {
        let f = shot.frames
        let label = frame.label
        let tag = "\(label) \(device.described) @\(type)"
        var found = tapFailures(shot, tag)
        let sheet = f[FitAnchorID.imHereSheet]
        let scanner = f[FitAnchorID.imHereScanner]
        let tab = f[FitAnchorID.tabBar]
        let footer = f["date:footer"]
        let screen = f["date:screen"]

        // 5. The primary actions drawn, and what the ticket has none of, absent.
        for id in ImHereFit.primary(label) where f[id] == nil { found.append("\(tag): \(id) is NOT DRAWN") }
        for id in ImHereFit.absent(label) where f[id] != nil { found.append("\(tag): \(id) is DRAWN WHERE THE TICKET HAS NONE") }

        // 2. No word broken between two letters: the bars' two lines at every size (their layouts reserve the widest
        // word, `ImHereBarRow` and `DateStatusBar.infoMinWidth`), the sheets' and the scanner's copy up to AX2.
        do {
            let s = scale(type)
            let bars: Set<String> = [FitAnchorID.imHereBarText, FitAnchorID.statusBarText]
            for paragraph in ImHereFit.paragraphs(label) where type <= .accessibility2 || bars.contains(paragraph.anchor) {
                guard let box = f[paragraph.anchor] else { continue }
                let widest = widestWordWidth(paragraph.text, paragraph.font) * s
                let column = box.width - paragraph.inset
                if widest > column + 0.5 {
                    found.append("\(tag): WORD BROKEN, a word of \"\(paragraph.text.prefix(30))\" is \(widest) wide in \(column)")
                }
            }
        }

        // 3. The footer bar, with no sheet or scanner over it.
        let bar = f[FitAnchorID.imHereBar] ?? f[FitAnchorID.endBar]
        var pinned = false
        if sheet == nil, scanner == nil, let bar {
            if bar.minX < -0.5 || bar.maxX > device.width + 0.5 {
                found.append("\(tag): the bar is OUTSIDE THE SCREEN (\(bar.minX)...\(bar.maxX))")
            }
            for id in [FitAnchorID.imHereBarButton, FitAnchorID.imHereBarShow, FitAnchorID.imHereBarScan,
                       FitAnchorID.statusBarPartner, FitAnchorID.endBarButton] {
                if let button = f[id], !bar.insetBy(dx: -0.5, dy: -0.5).contains(button) {
                    found.append("\(tag): \(id) is OUTSIDE THE BAR (\(button) in \(bar))")
                }
            }
            if let tab, let footer, let screen {
                pinned = footer.height > tab.height + 0.5
                // The screen decides on its own measurements (`DateHeightsKey`); these are the anchors'. Within 2 pt of
                // the 70 % line either answer is the screen's to give.
                let clearlyFits = !dateBarInFlow(bar: bar.height + 2, tab: tab.height, frame: screen.height)
                let clearlyOver = dateBarInFlow(bar: bar.height - 2, tab: tab.height, frame: screen.height)
                let evidencePin = ImHereFit.isEvidencePhone(device) && type <= .accessibility2
                if (evidencePin || clearlyFits) && !pinned {
                    found.append("\(tag): the bar is NOT ON THE TABBAR (bar \(bar.height) + TabBar \(tab.height) of \(screen.height))")
                }
                if !evidencePin && clearlyOver && pinned {
                    found.append("\(tag): the bar is PINNED THOUGH IT TAKES OVER 70 % (\(bar.height) + \(tab.height) of \(screen.height))")
                }
            }
        }

        // 4. The Date screen: the cards in the gutters and apart; scrolled to its end, the last item above the footer.
        if sheet == nil, scanner == nil, f["date:hero"] != nil {
            let column = ImHereFit.cards.compactMap { id in f[id].map { (id, $0) } }.sorted { $0.1.minY < $1.1.minY }
            for (id, card) in column where card.minX < 15.5 || card.maxX > device.width - 15.5 {
                found.append("\(tag): \(id) OUTSIDE THE 16 GUTTERS (\(card.minX)...\(card.maxX))")
            }
            for (a, b) in zip(column, column.dropFirst()) where b.1.minY < a.1.maxY - 0.5 {
                found.append("\(tag): \(a.0) and \(b.0) OVERLAP by \(a.1.maxY - b.1.minY)")
            }
            if let screen, let footer, let content = f["date:content"] {
                // Scrolled to the very end the content's bottom meets the scroll's: everything moves up by the overflow.
                let shift = max(0, content.maxY - screen.maxY)
                if let last = f["date:cancel"] ?? f["date:works"] {
                    if last.maxY - shift > footer.minY + 0.5 {
                        found.append("\(tag): the column's last item is HIDDEN BEHIND THE FOOTER by \(last.maxY - shift - footer.minY)")
                    }
                } else {
                    found.append("\(tag): the column's last item is NOT DRAWN")
                }
                if let bar, !pinned, bar.maxY - shift > footer.minY + 0.5 {
                    found.append("\(tag): the bar, in the column, is HIDDEN BEHIND THE TABBAR by \(bar.maxY - shift - footer.minY)")
                }
            } else {
                found.append("\(tag): the Date screen's scroll anchors are NOT DRAWN")
            }
        }

        // 6. Scroll only where the ticket allows: a sheet only at its 88 % cap, the scanner only past its 160.
        if let sheet, let surface = f[FitAnchorID.modalShell], let dock = f[FitAnchorID.modalShellDock],
           sheet.maxY > surface.maxY + 0.5, abs(surface.height - dock.height * 0.88) > 1.5 {
            found.append("\(tag): the sheet SCROLLS BELOW ITS 88 % CAP (\(surface.height) of \(dock.height))")
        }
        let viewfinder = f[FitAnchorID.imHereViewfinder]
        if let middle = f[FitAnchorID.imHereScanMiddle], let content = f[FitAnchorID.imHereScanContent],
           content.height > middle.height + 0.5, let viewfinder, viewfinder.width > 160.5 {
            found.append("\(tag): the scanner SCROLLS BEFORE THE VIEWFINDER GAVE WAY (\(viewfinder.width))")
        }

        // 7. The viewfinder.
        if let viewfinder {
            if viewfinder.width < 159.5 { found.append("\(tag): the viewfinder is UNDER 160 (\(viewfinder.width))") }
            let listed = fitDevices.contains { $0.width == device.width && $0.height == device.height && $0.top == device.top }
            if type == .large, listed, abs(viewfinder.width - 250) > 0.5 {
                found.append("\(tag): the viewfinder is NOT THE REFERENCE'S 250 (\(viewfinder.width))")
            }
        }

        // 8. The gate.
        if label.hasPrefix("gate") {
            if let cta = f[FitAnchorID.gateCta] {
                if cta.maxY > device.height + 0.5 { found.append("\(tag): the gate's CTA is OFF THE BOTTOM by \(cta.maxY - device.height)") }
                if let tab, cta.maxY > tab.minY + 0.5 { found.append("\(tag): the gate's CTA is BEHIND THE TABBAR by \(cta.maxY - tab.minY)") }
            }
            if let card = f[FitAnchorID.dateGateCard] {
                if card.minX < 15.5 || card.maxX > device.width - 15.5 {
                    found.append("\(tag): the date card is OUTSIDE THE GUTTERS (\(card.minX)...\(card.maxX))")
                }
                if let pill = f[FitAnchorID.dateGatePill], pill.maxX > card.maxX - 14 + 0.5 {
                    found.append("\(tag): the pill runs \(pill.maxX - (card.maxX - 14)) PAST THE CARD'S PADDING")
                }
            } else {
                found.append("\(tag): the date card is NOT DRAWN")
            }
            if let headline = f[FitAnchorID.gateHeadline], let word = f[FitAnchorID.dateGateHeadlineWord] {
                if word.width > headline.width + 0.5 {
                    found.append("\(tag): WORD BROKEN, the gate headline's widest word is \(word.width) wide in \(headline.width)")
                }
            } else {
                found.append("\(tag): the gate headline's anchors are NOT DRAWN")
            }
        }

        // Every primary action inside the screen's width.
        for id in ImHereFit.primary(label) {
            if let r = f[id], r.minX < -0.5 || r.maxX > device.width + 0.5 {
                found.append("\(tag): \(id) is OFF THE SIDE (\(r.minX)...\(r.maxX))")
            }
        }
        return found
    }

    /// Rule 5, the ticket's evidence line: on an evidence phone at the default type, after the rise, the primary actions
    /// and the surface's copy wholly inside what is visible -- a sheet's between its own top (under the 88 % cap) and
    /// the lower of its foot and the screen's; the scanner's inside its middle, its ✕ under the status bar; N's card and
    /// buttons above the footer; a bar's inside the screen.
    func evidenceFailures(_ shot: Shot, _ frame: ImHereFitFrame, on device: FitDevice) -> [String] {
        let f = shot.frames
        let tag = "\(frame.label) \(device.described)"
        var found: [String] = []
        let foot = device.height - device.bottom
        let surface = f[FitAnchorID.modalShell]
        let middle = f[FitAnchorID.imHereScanMiddle]
        let footerTop = f["date:footer"]?.minY ?? foot
        let inColumn: Set<String> = ["date:arrival-card", FitAnchorID.imHereCardTap, FitAnchorID.imHereCardScan,
                                     FitAnchorID.imHereCardOpen, FitAnchorID.imHereCardClosedLine]
        // N's card box is not held whole, as Android's rule does not hold it (`ImHereFitFrames.kt`): its buttons are,
        // and its bottom padding may pass under the footer.
        let held = ImHereFit.primary(frame.label).filter { $0 != "date:arrival-card" } + ImHereFit.copy(frame.label)
        for id in held {
            guard let r = f[id] else { continue }
            var top = device.top
            var bottom = foot
            if let surface {
                top = max(device.height * 0.12, surface.minY)
                bottom = min(foot, surface.maxY)
            } else if let middle, id != FitAnchorID.imHereScannerClose {
                top = middle.minY
                bottom = middle.maxY
            } else if inColumn.contains(id) {
                bottom = footerTop
            }
            if r.minY < top - 0.5 || r.maxY > bottom + 0.5 || r.minX < -0.5 || r.maxX > device.width + 0.5 {
                found.append("\(tag): \(id) is NOT FULLY VISIBLE ON AN EVIDENCE PHONE (\(r.minY)...\(r.maxY), visible \(top)...\(bottom))")
            }
        }
        return found
    }

    /// One entry per kind of problem -- device and type size aside -- with how often it came and its first case.
    func summary(_ failures: [String]) -> String {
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

    /// `frames` at `types` on all 35 phones.
    func sweep(_ frames: [ImHereFitFrame], _ types: [DynamicTypeSize], file: StaticString = #filePath,
               line: UInt = #line) {
        var found: [String] = []
        for frame in frames {
            for type in types {
                for device in phones {
                    found += failures(layout(frame.view, on: device, type: type), frame, on: device, type: type)
                }
            }
        }
        XCTAssertTrue(found.isEmpty, "\(found.count) problems: " + summary(found), file: file, line: line)
    }
}
