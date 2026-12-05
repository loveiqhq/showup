// ScreenRating.swift
// ShowUp · Review 01, "Rate the date": the one screen every review is (SHOWUP-203). Android's `ScreenRating.kt`.
//
// `ScreenRating` in `screen-rating-reference.jsx`. It takes VALUES and callbacks, never a navigator: the host
// (`ReviewRoute`) owns the model and the routing. One scroll holds the header, the blocks and the 80 above the tab bar;
// Send review is the last block, not a sticky footer. A hidden block is REMOVED from the column, so the 14 gap never doubles
// around a hole (a `VStack`'s spacing sits between the views that exist).
//
// ONE COMPONENT FOR EVERY REVIEW: `hero` takes another payload (Reviews 02 and 03), and `youFollowUp` / `partnerFollowUp`
// are the slots under the two attendance questions that Review 02's Late and No answers fill. A nil slot is removed and
// leaves the reference's gap of 0; a slot that is given opens at 10 and enters with `su-mismatch-in`.
//
// NO EXIT. No back, no close, no skip: the header has no leading control, the screen takes no gesture to dismiss
// (`interactiveDismissDisabled`), it is pushed, never presented, so there is no swipe-down, and iOS has no hardware back.
//
// ANIMATIONS (spec R3). Only these move: the entrances (`mismatchIn`), Why we ask's chevron, each segment's fill and ink,
// the vibe tile's border and the charm tile's border and fill. NO `.animation` OR `.transition` SITS ABOVE THE QUESTION TEXT
// OR THE WHAT-HAPPENS-NEXT CARD: every `.animation(_:value:)` in these files is attached to the one layer it animates, so a
// change of answers changes the card's lines instantly, as the ticket says.

import SwiftUI

/// Search, Likes and Instant stay locked until the review is in; Settings opens (the reference's `disabled`).
let reviewLockedTabs: Set<AppTab> = [.search, .likes, .instant]

/// Every callback the screen reports to its owner. All default to nothing, so a picture (samples, previews, fit tests) is
/// `ScreenRating(ui:name:place:time:)`.
struct ReviewCallbacks {
    var selfAttendance: (Attendance) -> Void = { _ in }
    var partnerAttendance: (Attendance) -> Void = { _ in }
    var metPlace: (YesNo) -> Void = { _ in }
    var placeText: (String) -> Void = { _ in }
    var metTime: (YesNo) -> Void = { _ in }
    var timeText: (String) -> Void = { _ in }
    var vibe: (Int) -> Void = { _ in }
    var charm: (String) -> Void = { _ in }
    var send: () -> Void = {}
    var settings: () -> Void = {}
}

private struct ReviewScrollsToEndKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// EVIDENCE ONLY, false in the app: the column comes to rest at its end, so a still picture at 375 x 667 shows Send review
    /// reached by scrolling. Android hoists a `ScrollState`.
    var reviewScrollsToEnd: Bool {
        get { self[ReviewScrollsToEndKey.self] }
        set { self[ReviewScrollsToEndKey.self] = newValue }
    }
}

/// The id at the very end of the column, for `reviewScrollsToEnd`.
private let reviewEnd = "review.end"

struct ScreenRating: View {
    let ui: ReviewUi
    let name: String
    let place: String
    let time: String
    var actions = ReviewCallbacks()
    /// The hero's payload; nil draws this ticket's. Reviews 02 and 03 pass theirs.
    var hero: AnyView? = nil
    /// Under "Did you show up to {name}?": Review 02's Late / No follow-ups. Nil removes the slot.
    var youFollowUp: AnyView? = nil
    /// Under "Did {name} show up?": Review 02's. Nil removes the slot.
    var partnerFollowUp: AnyView? = nil

    @Environment(\.reviewScrollsToEnd) private var scrollsToEnd
    /// Why we ask is collapsed in the product; the fit tests and the evidence draw it open, its three paragraphs being the
    /// longest text on the screen. Local and disposable: a killed process reopens it collapsed.
    @State private var whyOpen: Bool

    init(ui: ReviewUi, name: String, place: String, time: String, actions: ReviewCallbacks = ReviewCallbacks(),
         hero: AnyView? = nil, youFollowUp: AnyView? = nil, partnerFollowUp: AnyView? = nil,
         whyInitiallyOpen: Bool = false) {
        self.ui = ui
        self.name = name
        self.place = place
        self.time = time
        self.actions = actions
        self.hero = hero
        self.youFollowUp = youFollowUp
        self.partnerFollowUp = partnerFollowUp
        _whyOpen = State(initialValue: whyInitiallyOpen)
    }

    var body: some View {
        // The bar is pinned BELOW the scroll, as the kit's sticky bar sits in flow at the end of its container: the content
        // never scrolls under it and nothing can be tapped through it.
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 0) {
                        // The kit's Phone scrolls its AppHeader with the content; no leading control, so no way back.
                        AppHeader(title: ReviewCopy.header, leading: .none, titleIsHeading: true)
                        column
                    }
                    .fitAnchor(FitAnchorID.reviewColumn)
                }
                .modifier(NoBounceWhenItFits())
                .onAppear {
                    guard scrollsToEnd else { return }
                    proxy.scrollTo(reviewEnd, anchor: .bottom)
                    // Again once laid out, as the other scrolls do: the first call can run before the column has its height.
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 120_000_000)
                        proxy.scrollTo(reviewEnd, anchor: .bottom)
                    }
                }
            }
            .fitAnchor(FitAnchorID.reviewViewport)
            tabBar
        }
        .background(Color.liqCream.ignoresSafeArea())
        .interactiveDismissDisabled(true)
    }

    private var tabBar: some View {
        // Cream under the .92 glass, as the Date screen's bar.
        TabBar(active: nil, onTab: { tab in if tab == .settings { actions.settings() } }, likes: 0,
               disabled: reviewLockedTabs, disabledHint: ReviewCopy.tabBarHint)
            .background(Color.liqCream.ignoresSafeArea(edges: .bottom))
            .fitAnchor(FitAnchorID.tabBar)
    }

    // MARK: the column

    private var column: some View {
        // `padding: 0 16px 16px`, `gap: 14`.
        VStack(spacing: ReviewMetrics.columnGap) {
            heroBlock
            WhyWeAsk(name: name, open: whyOpen, onToggle: { whyOpen.toggle() })
                .fitAnchor(FitAnchorID.reviewWhy)
            selfQuestion
            partnerQuestion
            if ui.answers.showRest { rest }
            WhatHappensNextCard(kase: ui.kase, name: name)
                .fitAnchor(FitAnchorID.reviewNext)
            sendBlock
            if !ui.complete { hint }
            // So the tab bar never covers the last action.
            Color.clear.frame(height: ReviewMetrics.tabBarSpacer)
                .id(reviewEnd)
        }
        .padding(EdgeInsets(top: 0, leading: ReviewMetrics.gutter, bottom: ReviewMetrics.gutter, trailing: ReviewMetrics.gutter))
    }

    private var heroBlock: some View {
        Group {
            if let hero { hero } else { ReviewHero() }
        }
        .fitAnchor(FitAnchorID.reviewHero)
    }

    /// Q1: did you show up. The gap opens to 10 only while a follow-up is drawn.
    private var selfQuestion: some View {
        VStack(spacing: youFollowUp == nil ? 0 : ReviewMetrics.followUpGap) {
            RatingSegment(icon: .navigation, label: ReviewCopy.selfQuestion(name), options: ReviewCopy.attendanceOptions,
                          value: ui.answers.selfAttendance.map(ReviewCopy.attendanceLabel),
                          onChange: { label in
                              if let answer = attendance(label) { actions.selfAttendance(answer) }
                          },
                          dangerValue: ReviewCopy.no, anchor: FitAnchorID.reviewSegmentSelf)
            if let slot = youFollowUp { slot.mismatchIn() }
        }
    }

    /// Q2: did the match show up.
    private var partnerQuestion: some View {
        VStack(spacing: partnerFollowUp == nil ? 0 : ReviewMetrics.followUpGap) {
            RatingSegment(icon: .user, label: ReviewCopy.partnerQuestion(name), options: ReviewCopy.attendanceOptions,
                          value: ui.answers.partnerAttendance.map(ReviewCopy.attendanceLabel),
                          onChange: { label in
                              if let answer = attendance(label) { actions.partnerAttendance(answer) }
                          },
                          dangerValue: ReviewCopy.no, anchor: FitAnchorID.reviewSegmentPartner)
            if let slot = partnerFollowUp { slot.mismatchIn() }
        }
    }

    /// Place, time, vibe and charms: asked only when neither person answered No.
    @ViewBuilder private var rest: some View {
        placeQuestion
        timeQuestion
        if ui.answers.showVibe {
            VibeCard(name: name, vibe: ui.answers.vibe, onVibe: actions.vibe)
                .fitAnchor(FitAnchorID.reviewVibe)
        }
        if ui.answers.showCharms {
            CharmGrid(name: name, selected: ui.answers.charms, onToggle: actions.charm)
                .mismatchIn()
                .fitAnchor(FitAnchorID.reviewCharms)
        }
    }

    /// Q3: the place. A No opens where you met instead.
    private var placeQuestion: some View {
        VStack(spacing: ui.answers.showPlaceFollowUp ? ReviewMetrics.followUpGap : 0) {
            RatingSegment(icon: .mapPin, label: ReviewCopy.placeQuestion(place), options: ReviewCopy.yesNoOptions,
                          value: ui.answers.metPlace?.label,
                          onChange: { label in
                              if let answer = yesNo(label) { actions.metPlace(answer) }
                          },
                          anchor: FitAnchorID.reviewSegmentPlace)
            if ui.answers.showPlaceFollowUp {
                FollowUpBlock(label: ReviewCopy.placeFollowUp) {
                    PlaceInput(value: ui.answers.placeText, onChange: actions.placeText)
                }
                .mismatchIn()
            }
        }
    }

    /// Q4: the time. A No opens the system's time picker.
    private var timeQuestion: some View {
        VStack(spacing: ui.answers.showTimeFollowUp ? ReviewMetrics.followUpGap : 0) {
            RatingSegment(icon: .clock, label: ReviewCopy.timeQuestion(time), options: ReviewCopy.yesNoOptions,
                          value: ui.answers.metTime?.label,
                          onChange: { label in
                              if let answer = yesNo(label) { actions.metTime(answer) }
                          },
                          anchor: FitAnchorID.reviewSegmentTime)
            if ui.answers.showTimeFollowUp {
                FollowUpBlock(label: ReviewCopy.timeFollowUp) {
                    TimeInput(value: ui.answers.timeText, onChange: actions.timeText)
                }
                .mismatchIn()
            }
        }
    }

    /// The error box sits DIRECTLY above the button, inside the same block as the reference's wrapper div.
    private var sendBlock: some View {
        VStack(spacing: 0) {
            if ui.errorShown {
                EndErrorBox(text: ReviewCopy.sendFailed)
                    .fitAnchor(FitAnchorID.reviewError)
            }
            // The struct's MEMBERWISE init, every closure labelled (the convenience inits' trailing-closure forms are
            // ambiguous with each other).
            PrimaryButton(label: ReviewCopy.send, variant: .sunset,
                          // Disabled until the review is complete; a send in flight keeps the look and ignores taps (the model).
                          enabled: ui.complete && !ui.sent,
                          action: actions.send,
                          leading: { if ui.sendState == .sending { CheckInSpinner() } },
                          trailing: { EmptyView() })
                .accessibilityValue(Text(ui.sendState == .sending ? "Sending" : ""))
                .fitTapArea()
                .fitAnchor(FitAnchorID.reviewSend)
        }
    }

    private var hint: some View {
        PrettyText(ReviewCopy.sendHint, font: chatFont(PS.manropeRegular, 12, .regular), lineHeight: 12 * 1.4,
                   color: .liqSubtle, centered: true)
            .frame(maxWidth: .infinity)
            .fitAnchor(FitAnchorID.reviewHint)
    }

    private func attendance(_ label: String) -> Attendance? {
        Attendance.allCases.first { ReviewCopy.attendanceLabel($0) == label }
    }

    private func yesNo(_ label: String) -> YesNo? {
        YesNo.allCases.first { $0.label == label }
    }
}

// MARK: - the hero

/// This ticket's hero: the sunset badge, the headline with its underlined emphasis and the sub.
struct ReviewHero: View {
    var body: some View {
        // `padding: 24 18 22` plus the 1 px border CSS counts inside the box; `--su-grad-lilac` fill, 1 px
        // `rgba(129,42,236,0.10)`.
        Card(fill: AnyShapeStyle(Gradients.lilac()), borderColor: Color.liqPurple.opacity(0.10),
             padding: EdgeInsets(top: 25, leading: 19, bottom: 23, trailing: 19)) {
            VStack(spacing: 0) {
                // 60 round, `--su-grad-sunset` under `--liq-shadow-violet`, 14 below; the kit's Icon draws heart-filled with
                // fill AND stroke.
                SunsetFill(shape: Circle(), shadows: shadowViolet)
                    .frame(width: 60, height: 60)
                    .overlay(BrandIconView(icon: .heartFilled, size: 26, stroke: 1.7, tint: .white, fillAndStroke: true))
                    .padding(.bottom, 14)
                    .accessibilityHidden(true)
                // Lora 700 26, `-0.01em` (-0.26 pt at 26), balanced. The h2 sets no line-height: `normal`, Lora's 1.28.
                WashHeadline(
                    parts: [(ReviewCopy.heroBefore, false), (ReviewCopy.heroItalic, true), (ReviewCopy.heroAfter, false)],
                    fontSize: 26, lineHeightMultiple: 1.28, trackingEm: -0.01, balance: true, centered: true,
                    cssLineBox: true)
                    .fixedSize(horizontal: false, vertical: true)
                // 14 / 1.5 muted, max 280, `margin: 10px auto 0`, pretty.
                PrettyText(runs: [(ReviewCopy.heroBody, false), (ReviewCopy.heroBodyBold, true)],
                           font: chatFont(PS.manropeRegular, 14, .regular), lineHeight: 14 * 1.5, color: .liqMuted,
                           emphasisFont: chatFont(PS.manropeBold, 14, .bold), emphasisColor: .liqFg, centered: true)
                    .frame(maxWidth: 280)
                    .padding(.top, 10)
            }
            .frame(maxWidth: .infinity)
        }
    }
}

// MARK: - Why we ask

/// *Why we ask*: collapsed by default; the chevron turns over 200 ms and the body arrives with `su-mismatch-in`.
private struct WhyWeAsk: View {
    let name: String
    let open: Bool
    let onToggle: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // `padding: 0` plus the 1 px border CSS counts inside the box; `background: --liq-bg-raised`.
        Card(fill: AnyShapeStyle(Color.liqRaised), padding: EdgeInsets(top: 1, leading: 1, bottom: 1, trailing: 1)) {
            Button(action: onToggle) {
                HStack(spacing: 10) {
                    Text(ReviewCopy.whyLabel.uppercased())
                        .font(F.manrope(12, .bold))
                        .tracking(0.08)
                        .foregroundColor(.liqPurple)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    // `transform 200ms` on the brand curve; instant under reduced motion.
                    BrandIconView(icon: .chevronDown, size: 18, stroke: 2.2, tint: .liqPurple)
                        .rotationEffect(.degrees(open ? 180 : 0))
                        .animation(reduceMotion ? nil : Motion.brand(Motion.reveal), value: open)
                }
                .padding(14)
                .frame(maxWidth: .infinity, minHeight: ComponentSizes.minTapTarget, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(Text(open ? "Expanded" : "Collapsed"))
            .fitTapArea()
            if open {
                paragraphs
                    // `animation: su-mismatch-in 200ms`.
                    .mismatchIn(Motion.mismatchInWhy)
            }
        }
    }

    private var paragraphs: some View {
        VStack(alignment: .leading, spacing: 10) {
            paragraph(Text(ReviewCopy.whyP1).font(F.manrope(13, .regular)))
            paragraph(Text(ReviewCopy.whyP2Bold).font(F.manrope(13, .bold))
                + Text(ReviewCopy.whyP2Rest(name)).font(F.manrope(13, .regular)))
            paragraph(Text(ReviewCopy.whyP3).font(F.manrope(13, .regular)))
        }
        .padding(EdgeInsets(top: 0, leading: 14, bottom: 14, trailing: 14))
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// 13 / 1.5, ink.
    private func paragraph(_ text: Text) -> some View {
        text
            .foregroundColor(.liqFg)
            .lineSpacing(TypeMetrics.lineSpacing(PS.manropeRegular, size: 13, multiple: 1.5))
            .fixedSize(horizontal: false, vertical: true)
            .cssLineBox(13 * 1.5)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
