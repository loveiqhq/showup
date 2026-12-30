// DateFitTests.swift
// ShowUp · the Date screen on every phone at every type size (SHOWUP-193)
//
// Android's `DateFitTest.kt`: the sheet's three states, after check-in, tomorrow, a date with nothing
// optional (no venue, no age, no district, no distance), the longest names, and the failed first read
// -- each must keep its cards inside the 16 gutters, in the ticket's order (C and J above
// time + place), and the footer bar on the screen.
//
// THE 4 NOV 2026 DEVICE AUDIT widened it to every phone and every type size there is -- the shared
// list plus `edgeFitDevices` (Display Zoom, split screen, foldables open and folded, 16:9, budget HD+,
// the smallest display size, a tablet) and, since 8 Nov 2026, all twelve Dynamic Type sizes from xSmall
// to AX5 -- and added Android's new rules:
// every touch area 44 both ways and none partly on another, cards that never overlap, the screen
// exactly the phone's width, and the end of the scroll resting above the footer.

import XCTest
import SwiftUI
@testable import ShowUpWelcome

@MainActor
final class DateFitTests: XCTestCase {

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

    /// Every anchor's frame and every touch area, in the window's coordinates.
    private struct Shot {
        let frames: [String: CGRect]
        let taps: [FitTap]
    }

    /// `view` laid out on `device` at `type`. Each layout's window and controller let go at once: a sweep lays
    /// out thousands, and held to the end of the test they ran the runner out (the 8 Nov 2026 CI run).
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

    /// Every phone: the shared list and the edge cases it does not hold yet.
    private var phones: [FitDevice] { fitDevices + edgeFitDevices }

    /// Every Dynamic Type size there is, xSmall to AX5: the seven standard and the five accessibility sizes.
    private let types = DynamicTypeSize.allCases

    /// The sample date with the end routes on, so the red link (or its quiet line) is part of the column: since SHOWUP-212
    /// the link is `cancelSlot`'s and `endsEnabled` is one of its conditions (it was drawn by default before).
    private var linked: ActiveDate {
        var d = DateSamples.date
        d.endsEnabled = true
        return d
    }

    private var frames: [(String, DateUi)] {
        var long = linked
        long.place = DatePlace(name: "The Very Long Name Café and Wine Bar Berlin",
                               address: "Am Kupfergraben 6a, Hinterhaus, 3. Etage, 10117 Berlin-Mitte")
        long.match.name = "Maximiliana-Konstantina"
        long.match.district = "Friedrichshain-Kreuzberg"
        var sparse = linked
        sparse.place = nil
        sparse.match = DateMatch(userId: "u2", name: "Leonie", age: nil, district: nil, distanceKm: nil,
                                 photoUrl: nil, showUp: ShowUpRecord(confirmed: 0, counted: 0))
        sparse.motivationThem = "casual"
        sparse.sharedVibes = []
        sparse.sharedInterests = []
        var unread = linked
        unread.unread = DateSamples.unread
        var tomorrow = linked
        tomorrow.meetDay = "tomorrow"
        let checkedIn = ImHereSamples.here(linked, .you)
        // Date 01 update (SHOWUP-212): the pill (A), the quiet lines (H before the chat opens, I after) and the call-off (J).
        var pill = linked
        pill.changeAllowed = true
        pill.endsEnabled = true
        var quietH = pill
        quietH.cancelLinkGone = .suggestedTime
        var quietI = pill
        quietI.cancelLinkGone = .cantMakeIt
        var callOff = linked
        callOff.callOff = CallOff(sentAt: DateSamples.bNow.addingTimeInterval(-3 * 60), deadline: DateSamples.meet)
        return [
            ("A locked", DateUi(date: linked, now: DateSamples.aNow, loading: false)),
            ("B open", DateUi(date: linked, now: DateSamples.bNow, loading: false)),
            ("C unread", DateUi(date: unread, now: DateSamples.bNow, loading: false)),
            ("long names", DateUi(date: long, now: DateSamples.bNow, loading: false)),
            ("sparse", DateUi(date: sparse, now: DateSamples.aNow, loading: false)),
            ("tomorrow", DateUi(date: tomorrow, now: DateSamples.aNow.addingTimeInterval(-20 * 3600), loading: false)),
            ("checked in", DateUi(date: checkedIn, now: DateSamples.bNow, loading: false)),
            ("A change pill", DateUi(date: pill, now: DateSamples.aNow, loading: false)),
            ("H quiet line", DateUi(date: quietH, now: DateSamples.aNow, loading: false)),
            ("I quiet line", DateUi(date: quietI, now: DateSamples.bNow, loading: false)),
            ("J call-off", DateUi(date: callOff, now: DateSamples.bNow, loading: false)),
        ]
    }

    /// The ticket places C and J above time + place. Keep this expectation independent of `hoisted()`.
    private let hoistedFrames: Set<String> = ["C unread", "J call-off"]

    private let cards = ["date:hero", "date:time-card", "date:coordinate", "date:report", "date:intent",
                         "date:actions", "date:about", "date:common", "date:works"]

    /// Every touch area at least 44 both ways, and no two partly on each other -- where a tap could land
    /// on the wrong one. One inside another is a nested control; a control in the scroll passing under
    /// the pinned footer is not an overlap, the footer is on top and the control scrolls clear.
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

    // Every state on every phone at all twelve sizes, in six tests of two sizes each: one test of all twelve
    // ran past the runner's ten minutes a test and was cut off (the 8 Nov 2026 CI run).
    func testEveryStateOfTheDateScreenIsCleanAtXSmallAndSmall() { sweep([.xSmall, .small]) }
    func testEveryStateOfTheDateScreenIsCleanAtMediumAndTheDefault() { sweep([.medium, .large]) }
    func testEveryStateOfTheDateScreenIsCleanAtXLargeAndXXLarge() { sweep([.xLarge, .xxLarge]) }
    func testEveryStateOfTheDateScreenIsCleanAtXXXLargeAndAX1() { sweep([.xxxLarge, .accessibility1]) }
    func testEveryStateOfTheDateScreenIsCleanAtAX2AndAX3() { sweep([.accessibility2, .accessibility3]) }
    func testEveryStateOfTheDateScreenIsCleanAtAX4AndAX5() { sweep([.accessibility4, .accessibility5]) }

    func testTheSixSweepsCoverEveryTypeSize() {
        let swept: [DynamicTypeSize] = [.xSmall, .small, .medium, .large, .xLarge, .xxLarge, .xxxLarge,
                                        .accessibility1, .accessibility2, .accessibility3, .accessibility4, .accessibility5]
        XCTAssertEqual(Set(swept), Set(types))
    }

    private func sweep(_ types: [DynamicTypeSize]) {
        var failures: [String] = []
        for (name, ui) in frames {
            for type in types {
                for device in phones {
                    let shot = layout(DateScreen(ui: ui, zone: DateSamples.zone), on: device, type: type)
                    let f = shot.frames
                    let tag = "\(name) \(device.described) @\(type)"
                    guard let time = f["date:time-card"], let coordinate = f["date:coordinate"],
                          let bar = f["date:footer-bar"], let cancel = f["date:cancel"] ?? (name == "checked in" ? f["date:works"] : nil), let screen = f["date:screen"],
                          let footer = f["date:footer"], let content = f["date:content"] else {
                        failures.append("\(tag): an anchor is missing"); continue
                    }
                    if hoistedFrames.contains(name) {
                        if coordinate.maxY > time.minY + 0.5 { failures.append("\(tag): the hoisted card is not above time + place") }
                    } else if coordinate.minY < time.maxY - 0.5 {
                        failures.append("\(tag): Coordinate is not under time + place")
                    }
                    // A column: every card inside the 16 gutters, none on the next.
                    let column = cards.compactMap { id in f[id].map { (id, $0) } }.sorted { $0.1.minY < $1.1.minY }
                    for (id, card) in column where card.minX < 15.5 || card.maxX > device.width - 15.5 {
                        failures.append("\(tag): \(id) outside the 16 gutters (\(card.minX)...\(card.maxX))")
                    }
                    for (a, b) in zip(column, column.dropFirst()) where b.1.minY < a.1.maxY - 0.5 {
                        failures.append("\(tag): \(a.0) and \(b.0) overlap by \(a.1.maxY - b.1.minY)")
                    }
                    // The screen is the phone's width, exactly -- a point wider moved every card (3 Nov 2026).
                    if abs(screen.width - device.width) > 0.5 || abs(footer.width - device.width) > 0.5 {
                        failures.append("\(tag): widths screen \(screen.width) footer \(footer.width) on a \(device.width) phone")
                    }
                    if bar.minX < -0.5 || bar.maxX > device.width + 0.5 { failures.append("\(tag): the bar is wider than the phone") }
                    if bar.minY < 0 { failures.append("\(tag): the bar starts above the screen") }
                    if footer.maxY > device.height + 0.5 { failures.append("\(tag): the footer runs off the bottom") }
                    // Scrolled to the very end, the content's bottom meets the scroll's: everything moves up
                    // by the overflow. Cancel must then rest above the footer, and a bar that moved into the
                    // scroll above the TabBar -- nothing reachable only behind them.
                    let shift = max(0, content.maxY - screen.maxY)
                    if cancel.maxY - shift > footer.minY + 0.5 {
                        failures.append("\(tag): Cancel ends \(cancel.maxY - shift - footer.minY) under the footer at the end of the scroll")
                    }
                    let barPinned = bar.minY >= footer.minY - 0.5
                    if !barPinned, bar.maxY - shift > footer.minY + 0.5 {
                        failures.append("\(tag): the bar in the scroll ends \(bar.maxY - shift - footer.minY) under the TabBar")
                    }
                    failures += tapFailures(shot.taps, tag)
                }
            }
        }
        XCTAssertTrue(failures.isEmpty, "\(failures.count) problems: " + failures.prefix(40).joined(separator: " · "))
    }

    /// A with the Change meet time pill on (the server's `changeAllowed`): the card a column inside the gutters, the pill
    /// never cut and its 48 over the 44 floor, no touch area on another, on every phone at every size.
    func testTheChangePillIsCleanOnEveryPhoneAtEveryTypeSize() {
        var failures: [String] = []
        var withPill = linked
        withPill.changeAllowed = true
        let ui = DateUi(date: withPill, now: DateSamples.aNow, loading: false)
        for type in types {
            for device in phones {
                let shot = layout(DateScreen(ui: ui, zone: DateSamples.zone),
                                  on: device, type: type)
                let tag = "A change pill \(device.described) @\(type)"
                guard let coordinate = shot.frames["date:coordinate"] else { failures.append("\(tag): no Coordinate card"); continue }
                if coordinate.minX < 15.5 || coordinate.maxX > device.width - 15.5 {
                    failures.append("\(tag): the card is outside the 16 gutters")
                }
                failures += tapFailures(shot.taps, tag)
            }
        }
        XCTAssertTrue(failures.isEmpty, "\(failures.count) problems: " + failures.prefix(40).joined(separator: " · "))
    }

    /// The first read failed with nothing to show: the statement and the locked TabBar, on every phone.
    func testTheFailedFirstReadIsCleanOnEveryPhoneAtEveryTypeSize() {
        var failures: [String] = []
        let ui = DateUi(date: nil, now: DateSamples.aNow, loading: false, failed: .network)
        for type in types {
            for device in phones {
                let shot = layout(DateScreen(ui: ui, zone: DateSamples.zone), on: device, type: type)
                let tag = "failed \(device.described) @\(type)"
                guard let tab = shot.frames[FitAnchorID.tabBar] else { failures.append("\(tag): no TabBar"); continue }
                if tab.minX < -0.5 || tab.maxX > device.width + 0.5 || tab.maxY > device.height + 0.5 {
                    failures.append("\(tag): the TabBar is off the screen (\(tab))")
                }
                failures += tapFailures(shot.taps, tag)
            }
        }
        XCTAssertTrue(failures.isEmpty, "\(failures.count) problems: " + failures.prefix(40).joined(separator: " · "))
    }

    func testTheReadOnlyProfileHasNoActionBarOnAnyPhone() {
        var failures: [String] = []
        var profile = SearchSamples.full
        profile.showUp = ShowUpRecord(confirmed: 4, counted: 5)
        let state = SearchUiState(loading: false, queue: [profile])
        for type in [DynamicTypeSize.large, .accessibility5] {
            for device in phones {
                let f = layout(SearchProfileView(state: state, zone: DateSamples.zone, readOnly: true,
                                                 backLabel: DateCopy.profileBack, disabledTabs: dateLockedTabs,
                                                 disabledHint: DateCopy.tabHint),
                               on: device, type: type).frames
                let tag = "\(device.described) @\(type)"
                if f[FitAnchorID.searchActionBar] != nil { failures.append("\(tag): an action bar") }
                if f[FitAnchorID.searchTopBar] == nil { failures.append("\(tag): no top bar") }
                if let tab = f[FitAnchorID.tabBar], tab.maxX > device.width + 0.5 || tab.minX < -0.5 {
                    failures.append("\(tag): the TabBar is wider than the phone")
                }
            }
        }
        XCTAssertTrue(failures.isEmpty, failures.joined(separator: " · "))
    }

    // MARK: - Match Mate (SHOWUP-201). Android's DateFitTest.kt Match Mate frames, and DateScreenTest's slot case.

    /// The Date screen with the slot given `question`, through the host's own `matchMateSlot`.
    private func mateScreen(_ question: String?) -> DateScreen {
        DateScreen(ui: DateUi(date: linked, now: DateSamples.bNow, loading: false), zone: DateSamples.zone,
                   matchMate: { matchMateSlot(question: question, onNext: {}) })
    }

    /// The card must be THERE, everything in it inside its panel, the card inside the 16 gutters and under How the date
    /// works, on every phone at the default and the largest type. Android asserts a positive tag first: the cards rule
    /// only looks at anchors that exist, so a card that never rendered would otherwise pass.
    func testMatchMateIsThereAndEverythingInItIsInsideItsPanelOnEveryPhone() {
        var failures: [String] = []
        for question in [MatchMateSamples.longest.text, MatchMateSamples.short.text] {
            for type in [DynamicTypeSize.large, .accessibility5] {
                for device in phones {
                    let f = layout(mateScreen(question), on: device, type: type).frames
                    let tag = "match mate \(question.count) chars \(device.described) @\(type)"
                    guard let card = f[FitAnchorID.matchMate], let panel = f[FitAnchorID.matchMatePanel],
                          let q = f[FitAnchorID.matchMateQuestion], let button = f[FitAnchorID.matchMateButton],
                          let works = f["date:works"], let cancel = f["date:cancel"] else {
                        failures.append("\(tag): the card or a part of it is MISSING"); continue
                    }
                    for (name, r) in [("the question", q), ("Next card", button)]
                    where r.minX < panel.minX - 0.75 || r.maxX > panel.maxX + 0.75
                        || r.minY < panel.minY - 0.75 || r.maxY > panel.maxY + 0.75 {
                        failures.append("\(tag): \(name) is OUTSIDE THE PANEL (\(r) in \(panel))")
                    }
                    if button.maxY > card.maxY + 0.75 { failures.append("\(tag): Next card is outside the card") }
                    if card.minX < 15.5 || card.maxX > device.width - 15.5 { failures.append("\(tag): the card is outside the 16 gutters") }
                    // Between How the date works and Cancel, 8 under the first.
                    if abs(card.minY - (works.maxY + 8)) > 0.75 { failures.append("\(tag): the card is not 8 under How the date works") }
                    if cancel.minY < card.maxY { failures.append("\(tag): Cancel is above the card's end") }
                    if button.height < 43.5 { failures.append("\(tag): Next card is \(button.height) high, under 44") }
                }
            }
        }
        XCTAssertTrue(failures.isEmpty, "\(failures.count) problems: " + failures.prefix(40).joined(separator: " | "))
    }

    /// THE EMPTY-SLOT TRAP, measured. A slot with no question must leave Cancel exactly where the default empty slot does:
    /// whether the host gives `nothing` (`matchMateSlot(nil)`), or a view that is present and draws nothing (an `if` that
    /// yields an empty `Group` inside an `AnyView`, which in a spaced VStack takes the spacing on both sides).
    func testNoQuestionLeavesCancelExactlyWhereTheDefaultEmptySlotPutsIt() {
        var failures: [String] = []
        let ui = DateUi(date: linked, now: DateSamples.bNow, loading: false)
        let present = false
        for type in [DynamicTypeSize.large, .accessibility3] {
            for device in phones {
                let tag = "\(device.described) @\(type)"
                let byDefault = layout(DateScreen(ui: ui, zone: DateSamples.zone), on: device, type: type).frames
                let none = layout(mateScreen(nil), on: device, type: type).frames
                let drawsNothing = layout(DateScreen(ui: ui, zone: DateSamples.zone,
                                                     matchMate: { AnyView(Group { if present { Text("never") } }) }),
                                          on: device, type: type).frames
                guard let base = byDefault["date:cancel"], let a = none["date:cancel"], let b = drawsNothing["date:cancel"] else {
                    failures.append("\(tag): Cancel is missing"); continue
                }
                if abs(a.minY - base.minY) > 0.5 { failures.append("\(tag): Cancel sits at \(a.minY) with no list, \(base.minY) by default") }
                if abs(b.minY - base.minY) > 0.5 { failures.append("\(tag): Cancel sits at \(b.minY) with a slot that draws nothing, \(base.minY) by default") }
                for f in [none, drawsNothing] where f[FitAnchorID.matchMate] != nil || f[FitAnchorID.matchMateQuestion] != nil {
                    failures.append("\(tag): a card is DRAWN WITH NO LIST")
                }
            }
        }
        XCTAssertTrue(failures.isEmpty, "\(failures.count) problems: " + failures.prefix(40).joined(separator: " | "))
    }

    /// With a question the card pushes Cancel down by its own height and its 8: nothing else moves.
    func testTheCardPushesCancelDownByItsHeightAndItsEight() throws {
        let device = try XCTUnwrap(phones.first { $0.width == 390 })
        let without = layout(mateScreen(nil), on: device, type: .large).frames
        let with = layout(mateScreen(MatchMateSamples.short.text), on: device, type: .large).frames
        let card = try XCTUnwrap(with[FitAnchorID.matchMate])
        let moved = try XCTUnwrap(with["date:cancel"]).minY - (try XCTUnwrap(without["date:cancel"])).minY
        XCTAssertEqual(moved, card.height + 8, accuracy: 0.75, "the card and its 8 above it; the column's own 8 below was already there")
    }

    /// At 320 wide the longest question wraps past the short one's lines and the panel grows with it: no clip, no fixed height.
    func testAt320WideTheLongestQuestionPanelIsTallerThanAOneLineQuestionPanel() throws {
        let narrow = phones.filter { $0.width == 320 }
        XCTAssertFalse(narrow.isEmpty, "a 320-wide device is in the list")
        for type in [DynamicTypeSize.large, .accessibility2] {
            for device in narrow {
                let long = layout(mateScreen(MatchMateSamples.longest.text), on: device, type: type).frames
                let short = layout(mateScreen(MatchMateSamples.short.text), on: device, type: type).frames
                let l = try XCTUnwrap(long[FitAnchorID.matchMatePanel]).height
                let s = try XCTUnwrap(short[FitAnchorID.matchMatePanel]).height
                XCTAssertGreaterThan(l, s + 0.75, "\(device.described) @\(type): the longest question's panel (\(l)) is not taller than the short one's (\(s))")
            }
        }
    }
}
