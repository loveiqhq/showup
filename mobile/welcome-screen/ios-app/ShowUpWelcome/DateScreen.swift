// DateScreen.swift
// ShowUp · the Date screen, Date 01 (SHOWUP-193): the screen both people live on from the match until
// the date ends. `ScreenMatchCoord` in `screen-date-reference.jsx`; Android's `DateScreen.kt`.
//
// ─────────────────────────────────────────────────────────────────────────────
// LAYOUT -- one scroll, one sticky footer, no absolute Y
// ─────────────────────────────────────────────────────────────────────────────
//
// One scroll holds the content column (padding 0 16 24, gap 8, ending in an 80 spacer) with the sunset
// wash over it. The footer -- the bar and the TabBar -- is one container at the bottom; the scroll ends
// with a spacer of its measured height, so the last card clears it by the 80.
//
// ORDER IS FIXED (the ticket): hero → time + place → Coordinate → Report → intent → quick actions →
// About → common → How the date works → Match Mate (Date 10 adds it here) → Cancel this date. In C the
// SAME Coordinate card moves above time + place; nothing else moves. No header, no back.
//
// THE WASH IS OVER THE CARDS, NOT UNDER THEM. It is `position: absolute` in the kit and the cards are
// not, so CSS paints it above them at its .18 -- the sheet's time card is deeper lilac at its top, and
// C's card lavender, for that reason. The hero and the unread avatar are positioned and come after the
// wash, so they paint above it: they report their frames (`aboveWash`) and the wash leaves them out.
//
// THE BAR GIVES WAY AT THE LARGEST TYPE. Unless the bar and the TabBar together would cover more than
// 70% of the screen, they are one sticky footer; past that the bar ends the scroll instead and the
// TabBar alone stays pinned. Everything stays reachable, nothing is cut.

import SwiftUI

/// Search, Likes and Instant are disabled from the match until the date ends; Settings stays open.
let dateLockedTabs: Set<AppTab> = [.search, .likes, .instant]

// MARK: - the wash and what paints above it

/// A shape the wash leaves out, in the content's coordinates.
struct WashHole: Equatable, Sendable {
    enum Outline: Equatable, Sendable {
        case circle
        case rounded(CGFloat)
    }

    let outline: Outline
    let frame: CGRect
}

struct WashHoleKey: PreferenceKey {
    static let defaultValue: [WashHole] = []
    static func reduce(value: inout [WashHole], nextValue: () -> [WashHole]) { value += nextValue() }
}

/// The coordinate space the holes are reported in: the content column the wash lies over.
private let dateContentSpace = "date-content"

extension View {
    /// Paint this above the wash, as CSS does a positioned element after it.
    func aboveWash(_ outline: WashHole.Outline) -> some View {
        background(GeometryReader { g in
            Color.clear.preference(key: WashHoleKey.self,
                                   value: [WashHole(outline: outline, frame: g.frame(in: .named(dateContentSpace)))])
        })
    }
}

/// ① The sunset wash: top 0, h 320, opacity .18, `blur(40px)`. The blur is DRAWN as the fade it makes at
/// the bottom edge (the top and sides are the screen's): full until 2σ above the 320 edge, gone 2σ below.
private struct DateWash: View {
    let holes: [WashHole]

    var body: some View {
        CSSLinearGradient(angle: 135, colors: Color.suGradSunsetStops.map(\.color),
                          stops: Color.suGradSunsetStops.map(\.location), boxHeight: 320)
            .frame(height: 400)
            .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 240.0 / 400.0),
                                         .init(color: .clear, location: 1)],
                                 startPoint: .top, endPoint: .bottom))
            .opacity(0.18)
            .mask(alignment: .topLeading) {
                Canvas { context, size in
                    context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black))
                    context.blendMode = .destinationOut
                    for hole in holes {
                        let path: Path
                        switch hole.outline {
                        case .circle: path = Path(ellipseIn: hole.frame)
                        case .rounded(let r): path = Path(roundedRect: hole.frame, cornerRadius: r)
                        }
                        context.fill(path, with: .color(.black))
                    }
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// The measured heights the footer rule reads.
private struct DateHeightsKey: PreferenceKey {
    static let defaultValue: [String: CGFloat] = [:]
    static func reduce(value: inout [String: CGFloat], nextValue: () -> [String: CGFloat]) {
        value.merge(nextValue()) { _, new in new }
    }
}

/// The most of the screen the sticky footer may cover before the bar moves into the scroll (Android's `FOOTER_MAX_SHARE`).
/// 70 %, not the 60 % Date 01 chose: the slot holds only Date 03's bars, and Date 03's ticket says that at the largest
/// text size "the footer grows and the scroll above absorbs it" -- on its own evidence phone, 375 x 667 at 200 %, the
/// I'm here bar and the TabBar take 66 %, which 60 % moved into the column (SHOWUP-211, Android's Task 5 fix round 1).
let footerMaxShare: CGFloat = 0.7

/// Whether the footer bar gives way and ends the scroll instead of sticking over the TabBar: the two together would
/// cover more than 70 % of `frame`, the screen's height. THE ONE DECISION: the layout and the fit tests both call it,
/// so a rule held to a different threshold or tolerance cannot disagree with the screen.
func dateBarInFlow(bar: CGFloat, tab: CGFloat, frame: CGFloat) -> Bool {
    frame > 0 && bar + tab > frame * footerMaxShare
}

/// The id at the very end of the Date screen's scroll, for `dateScrollsToEnd`.
private let dateScrollEnd = "date.scroll.end"

private struct DateScrollsToEndKey: EnvironmentKey {
    static let defaultValue = false
}

/// The id of the Coordinate card, for `dateScrollsToCoordinate`.
private let dateScrollCoordinate = "date.scroll.coordinate"

private struct DateScrollsToCoordinateKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// EVIDENCE ONLY, false in the app (see `DateScreen.scrollsToEnd`). Android's sample frames scroll the screen.
    var dateScrollsToEnd: Bool {
        get { self[DateScrollsToEndKey.self] }
        set { self[DateScrollsToEndKey.self] = newValue }
    }

    /// EVIDENCE ONLY, false in the app: the scroll comes to rest with the Coordinate card at its top, so the Change meet
    /// time pill and the line above it clear the pinned bar (SHOWUP-212's `A-pill-visible`; Android scrolls 150 dp).
    var dateScrollsToCoordinate: Bool {
        get { self[DateScrollsToCoordinateKey.self] }
        set { self[DateScrollsToCoordinateKey.self] = newValue }
    }
}

private extension View {
    func measuredHeight(_ id: String) -> some View {
        background(GeometryReader { g in Color.clear.preference(key: DateHeightsKey.self, value: [id: g.size.height]) })
    }
}

// MARK: - the screen

struct DateScreen: View {
    let ui: DateUi
    var zone: TimeZone = .current
    var onOpenChat: () -> Void = {}
    var onReport: () -> Void = {}
    /// The Report card shows only while the end routes are on (Date 06, R1: hidden until real).
    var showReport = true
    var onDirections: () -> Void = {}
    var onShare: () -> Void = {}
    var onCalendar: () -> Void = {}
    var onCopy: () -> Void = {}
    var onSeeProfile: () -> Void = {}
    /// The red `Cancel my date` link's tap: Date 07's sheet (SHOWUP-214). Whether the link or its quiet line shows is
    /// `cancelSlot`'s.
    /// Nil until then: the link is drawn but not actionable (`CancelLink`).
    var onCancel: (() -> Void)? = nil
    /// ⑯ The footer until this user's own I'm here: Date 03's `ImHereBar` (A · B · C).
    var imHereBar: () -> AnyView = { AnyView(EmptyView()) }
    /// ⑯ The footer after it: Date 03's `DateStatusBar` (K, then M once both are here).
    var statusBar: () -> AnyView = { AnyView(EmptyView()) }
    var onTab: (AppTab) -> Void = { _ in }
    /// `Try again` when the first read failed and there is nothing to show.
    var onRetry: () -> Void = {}
    /// The locked card's `Change meet time` pill was tapped: Date 05's time picker opens (the host's route). Shown by
    /// `changePillShown`, evaluated with `DateUi.now` so it hides in place at the cutoff.
    var onChangeMeetTime: () -> Void = {}
    /// `Keep the date` / `Agree` on the call-off card (Date 11, SHOWUP-215): the host's answers; nil keeps the pills drawn but not enabled.
    var onKeepDate: (() -> Void)? = nil
    var onAgreeCallOff: (() -> Void)? = nil
    var onRetryCallOff: () -> Void = {}
    /// `I agree` on the request card (Date 05): the model agrees with surface `coordinate_card`.
    var onAgree: () -> Void = {}
    /// `Suggest another` on the request card while the chat is locked: the picker of that kind, entry `counter_card`.
    var onSuggestAnother: (ChangeKind) -> Void = { _ in }
    /// Date 03 N's `I’m here`: the host's `tap(.coordinateCard)`.
    var onImHere: () -> Void = {}
    /// Date 03 N's `Scan {name}’s code`: the host opens the scanner.
    var onScan: () -> Void = {}
    /// ⑮ Match Mate's slot, between How the date works and Cancel (Date 10, SHOWUP-201). LAST, because the memberwise
    /// init is positional (`audit/check-swift-arg-order.py`). Whatever it draws carries its own 8 above it
    /// (`matchMateSlot`), so a slot with no question reserves nothing at all.
    var matchMate: () -> AnyView = { AnyView(EmptyView()) }

    /// Measured, local and disposable: what the footer rule needs.
    @State private var heights: [String: CGFloat] = [:]
    /// EVIDENCE ONLY, false in the app: the scroll comes to rest at its end, where the red link sits (Date 07's A and F).
    @Environment(\.dateScrollsToEnd) private var scrollsToEnd
    @Environment(\.dateScrollsToCoordinate) private var scrollsToCoordinate


    var body: some View {
        let frame = heights["frame"] ?? 0
        let bar = heights["bar"] ?? 0
        let tab = heights["tab"] ?? 0
        let barInFlow = dateBarInFlow(bar: bar, tab: tab, frame: frame)
        // THE SCREEN IS THE PHONE'S WIDTH, EXACTLY. A ZStack takes the width of its widest child, so a
        // footer a point too rigid (a long name at the 402-wide phone's exact width) widened the scroll
        // with it and moved every card off its 16 gutter. Pinned here, nothing inside can.
        GeometryReader { g in
        ZStack(alignment: .bottom) {
            // Names and districts breakable after their hyphens, as Android's (the 4 Nov 2026 audit).
            if let date = ui.date.map(withBreakableNames), let state = ui.state {
                ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 0) {
                        content(date, state)
                            .coordinateSpace(name: dateContentSpace)
                            .overlayPreferenceValue(WashHoleKey.self) { holes in
                                DateWash(holes: holes)
                            }
                        if barInFlow { barView(date) }
                        Color.clear.frame(height: tab + (barInFlow ? 0 : bar)).id(dateScrollEnd)
                    }
                    // The whole scroll, reserve included: where its end comes to rest (DateFitTests).
                    .fitAnchor("date:content")
                    // So a scroll resting at its end follows content that grows after the first layout (a card that
                    // arrives with its list, a panel that steps taller): the evidence and the dev frames.
                    .measuredHeight("content")
                }
                .fitAnchor("date:screen")
                // Follows the measured footer: its reserve lengthens the scroll after the first layout.
                .onAppear { rest(proxy) }
                .onChange(of: heights) { _, _ in rest(proxy) }
                }
                VStack(spacing: 0) {
                    if !barInFlow { barView(date) }
                    tabBar
                }
                .fitAnchor("date:footer")
                .fitPinnedBar()
            } else {
                // The first read failed with nothing to show (offline as a match lands; 9 Nov 2026): the
                // message and Try again in place of the content over the locked TabBar -- the lock holds
                // whatever the network. It stays while Try again reloads, the button waiting. Loading is cream
                // and the bar alone: the screen is reached only once a read found a date.
                if ui.failed != nil {
                    // Centred above the TabBar, scrolling where it is taller than that room -- at the
                    // largest type in split screen it pushed the TabBar off the screen (the 4 Nov 2026
                    // device audit).
                    ScrollView {
                        LoadFailed(text: DateCopy.loadFailed, action: SearchCopy.tryAgain, onAction: onRetry, busy: ui.loading)
                            .frame(maxWidth: .infinity, minHeight: max(0, g.size.height - tab))
                    }
                    .padding(.bottom, tab)
                }
                tabBar
            }
        }
        .frame(width: g.size.width, height: g.size.height)
        }
        .measuredHeight("frame")
        .background(Color.liqCream.ignoresSafeArea())
        .onPreferenceChange(DateHeightsKey.self) { heights = $0 }
    }

    /// Where an evidence or dev frame comes to rest; neither flag is ever set in the app.
    private func rest(_ proxy: ScrollViewProxy) {
        if scrollsToEnd {
            proxy.scrollTo(dateScrollEnd, anchor: .bottom)
        } else if scrollsToCoordinate {
            proxy.scrollTo(dateScrollCoordinate, anchor: .top)
        }
    }

    private var tabBar: some View {
        // Cream under the .92 glass: the kit blurs what scrolls behind the bar, which over these cards
        // reads as cream; without a backdrop blur the cards' text showed through it.
        TabBar(active: nil, onTab: onTab, likes: 0, disabled: dateLockedTabs, disabledHint: DateCopy.tabHint)
            .background(Color.liqCream.ignoresSafeArea(edges: .bottom))
            .measuredHeight("tab")
            .fitAnchor(FitAnchorID.tabBar)
    }

    private func barView(_ date: ActiveDate) -> some View {
        FooterSlot(youHere: date.youHere, imHereBar: imHereBar, statusBar: statusBar)
            .measuredHeight("bar")
    }

    /// The content column: padding 0 16 24, gap 8, in the ticket's fixed order, ending in the 80.
    private func content(_ date: ActiveDate, _ state: DateState) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            DateHero(photoUrl: date.match.photoUrl)
                .aboveWash(.rounded(24))
                .padding(.top, 8)
                .fitAnchor("date:hero")
            Color.clear.frame(height: 12)
            // The other person's I'm here, their call-off request, the match's change request and an unread message are
            // hoisted under the hero, in that order (R11, R12, R8).
            let hoist = hoisted(state, ui.arrival, date.changeRequest, date.callOffForYou)
            if hoist { coordinate(date, state) }
            TimePlaceCard(date: date, zone: zone, copied: ui.copied, onCopy: onCopy, now: ui.now).fitAnchor("date:time-card")
            if !hoist { coordinate(date, state) }
            if showReport { ReportRow(onReport: onReport).fitAnchor("date:report") }
            IntentCard(date: date).fitAnchor("date:intent")
            QuickActions(hasPlace: date.place != nil, onDirections: onDirections, onShare: onShare, onCalendar: onCalendar)
                .fitAnchor("date:actions")
            Color.clear.frame(height: 2)
            AboutCard(match: date.match, onSeeProfile: onSeeProfile).fitAnchor("date:about")
            CommonCard(date: date).fitAnchor("date:common")
            // ⑮ Match Mate sits right under How the date works, in a group whose own spacing is 0. THE EMPTY-SLOT TRAP:
            // an `AnyView(EmptyView())`, or any view that is present and draws nothing, is still a child of this column,
            // and the column's 8 would then be added on both sides of it (Cancel 16 lower with no card). Inside a
            // 0-spaced group the slot adds nothing when empty, and the card brings its own 8 above itself.
            VStack(alignment: .leading, spacing: 0) {
                DateWorksCard(date: date, zone: zone).fitAnchor("date:works")
                matchMate()
            }
            Color.clear.frame(height: 24)
            // The last item of the scroll: 24 above, 80 below. The link, its quiet line once it is gone for good, or nothing
            // after this user's own I'm here (the 24 kept) -- swapped in place, no animation.
            // Bare conditionals, not a wrapper view: a slot that is present and draws nothing would take the column's 8 on both
            // sides (the empty-slot trap `matchMate` documents).
            let slot = cancelSlot(date: date, state: state, zone: zone)
            if slot == CancelSlot.link { CancelLink(onCancel: onCancel).fitAnchor("date:cancel") }
            if case .quietLine(let text) = slot { QuietLine(text: text).fitAnchor("date:cancel") }
            Color.clear.frame(height: 80)
        }
        .padding(EdgeInsets(top: 0, leading: 16, bottom: 24, trailing: 16))
    }

    private func coordinate(_ date: ActiveDate, _ state: DateState) -> some View {
        // The pill only in A: from B on, the chat's chip does the same job.
        CoordinateModule(state: state, date: date, now: ui.now, zone: zone, onOpenChat: onOpenChat,
                         changePill: changePillShown(date: date, state: state, now: ui.now),
                         onChangeMeetTime: onChangeMeetTime, onKeepDate: onKeepDate, onAgreeCallOff: onAgreeCallOff,
                         callOffFailed: ui.callOffFailed, callOffSending: ui.callOffSending, onRetryCallOff: onRetryCallOff,
                         agreeing: ui.agreeing, agreeFailed: ui.agreeFailed,
                         onAgree: onAgree, onSuggestAnother: onSuggestAnother, arrival: ui.arrival,
                         youHere: date.youHere, onImHere: onImHere, onScan: onScan)
            .fitAnchor(ui.arrival != nil ? "date:arrival-card" : "date:coordinate")
            .id(dateScrollCoordinate)
    }
}
