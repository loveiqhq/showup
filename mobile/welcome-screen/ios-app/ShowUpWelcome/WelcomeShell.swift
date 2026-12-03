//  WelcomeShell.swift
//  ShowUp · shared chrome for the welcome & sign-up flow (SHOWUP-140 / 142 / 143)
//
//  Startup and Welcome back are one visual space: the same three backdrop layers, value for value,
//  and the same wordmark at 26. The handoff is explicit that building them separately makes them
//  drift, so everything shared lives here and neither screen owns a copy.
//
//  Values come from design_handoff_showup/tokens/colors_and_type.css and components/shared.jsx,
//  which are authoritative, plus the two reference .jsx files which win on numbers.

import SwiftUI
import UIKit

// MARK: - ① Backdrop — full-bleed, BEHIND the status bar and home indicator

/// The ambient backdrop.
///
/// Startup and Welcome back carry all three layers; phone verification carries two (no peach wash)
/// at lower intensity, because its keyboard owns the bottom half and nothing should glow behind it.
/// Where the two orbs sit, and how big they are.
///
/// Four recipes, because four groups of screens ask for four. They were a boolean until 15
/// September 2026, when "The real you" arrived with two more — and a second backdrop component
/// would have been the primary button all over again. The differences are small and deliberate:
/// every one of them is a number the reference file for that screen sets, and none of them mean
/// anything on their own, which is why they live here as named recipes rather than as five
/// properties a call site has to get right.
enum OrbPlacement {
    /// The voice capture screen: orange 520 at top -25% / right -30%, violet 520 at BOTTOM -22% /
    /// left -30%, both a touch more saturated than elsewhere (SHOWUP-161).
    ///
    /// A fifth placement rather than the nearest existing one, because this is the only screen in
    /// the app with no chrome at all — no header, no progress bar, no footer — so the orbs ARE the
    /// composition rather than atmosphere behind one, and 40pt of orb radius is visible where it
    /// would not be on a screen with content over it.
    case voiceCapture

    /// Startup and Welcome back: orange 520 at top -15% / right -25%, violet 600 at bottom -20% / left -30%.
    case startup
    /// Phone verification: orange 460 at top -18% / right -30%, violet 420 at top -10% / left -25%.
    case phoneVerify
    /// Profile photos: orange 460 at top -22% / right -30%, violet 420 at top -12% / left -28%.
    ///
    /// Both orbs at the top, because the screen below them scrolls: an orb anchored to the bottom
    /// of a scrolling screen sits behind the sticky footer, where it reads as a smudge under the
    /// CTA rather than as atmosphere.
    case realYouTop
    /// Profile prompts: orange 460 at top -20% / right -25%, violet 420 at BOTTOM -12% / left -28%.
    ///
    /// The one split pair. This screen's footer is a bare CTA row with no gradient mask over it, so
    /// there is nothing for a low violet to muddy — and the suggestion cards fill the middle, which
    /// a second top orb would sit behind.
    case realYouSplit

    /// `Atmosphere` from `components/shared.jsx`: orange 460 at top -18% / right -25%, violet 460 at
    /// bottom -16% / left -26%. "Share some details" draws it at the `form` intensity, 0.13 / 0.11.
    case atmosphere

    /// Embrace 2 (SHOWUP-166): orange 480 at top -18% / right -20%, and the violet as a broad glow
    /// CENTRED at the bottom — `radial-gradient(ellipse at 50% 70%)` over a box 120% wide and 540
    /// tall, 10% below the bottom edge. Its peach wash is 320 tall and fades out by 60%. A placement
    /// of the ONE backdrop, which is what the ticket asks for, not a second component.
    case embraceDetails
}

struct WelcomeBackdrop: View {
    var peachWash: Bool = true
    var placement: OrbPlacement = .startup
    var orangeAlpha: Double = 0.32
    var violetAlpha: Double = 0.28
    /// The peach wash's top alpha. 0.55 everywhere but the Search location gate's blocked states
    /// (SHOWUP-188 ①), which dial Profile 12's backdrop back to orbs .16 / .14 and a .28 wash.
    var washAlpha: Double = 0.55

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack(alignment: .topLeading) {
                switch placement {
                case .phoneVerify:
                    orb(460, .liqOrange, orangeAlpha)
                        .position(x: w * 1.30 - 230, y: -0.18 * h + 230)
                    orb(420, .liqPurple, violetAlpha)
                        .position(x: -0.25 * w + 210, y: -0.10 * h + 210)
                case .realYouTop:
                    orb(460, .liqOrange, orangeAlpha)
                        .position(x: w * 1.30 - 230, y: -0.22 * h + 230)
                    orb(420, .liqPurple, violetAlpha)
                        .position(x: -0.28 * w + 210, y: -0.12 * h + 210)
                case .realYouSplit:
                    orb(460, .liqOrange, orangeAlpha)
                        .position(x: w * 1.25 - 230, y: -0.20 * h + 230)
                    orb(420, .liqPurple, violetAlpha)
                        .position(x: -0.28 * w + 210, y: h * 1.12 - 210)
                case .voiceCapture:
                    orb(520, .liqOrange, orangeAlpha)
                        .position(x: w * 1.30 - 260, y: -0.25 * h + 260)
                    orb(520, .liqPurple, violetAlpha)
                        .position(x: -0.30 * w + 260, y: h * 1.22 - 260)
                case .startup:
                    orb(520, .liqOrange, orangeAlpha)
                        .position(x: w * 1.25 - 260, y: -0.15 * h + 260)
                    orb(600, .liqPurple, violetAlpha)
                        .position(x: -0.30 * w + 300, y: h * 1.20 - 300)
                case .atmosphere:
                    orb(460, .liqOrange, orangeAlpha)
                        .position(x: w * 1.25 - 230, y: -0.18 * h + 230)
                    orb(460, .liqPurple, violetAlpha)
                        .position(x: -0.26 * w + 230, y: h * 1.16 - 230)
                case .embraceDetails:
                    orb(480, .liqOrange, orangeAlpha)
                        .position(x: w * 1.20 - 240, y: -0.18 * h + 240)
                    // THE ELLIPSE, derived rather than eyeballed — the same arithmetic as the Kotlin
                    // twin: a vertical radius of 411.25 whatever the width, a horizontal one 1.523
                    // times the width, centred at half the width and 162 above 110% of the height.
                    // `EllipticalGradient` fills its frame with an ellipse whose edge is the 0.5
                    // radius fraction, so the frame is the full ellipse and the stops run 0 -> 0.6.
                    EllipticalGradient(
                        gradient: Gradient(stops: [
                            .init(color: Color.liqPurple.opacity(violetAlpha), location: 0.0),
                            .init(color: Color.liqPurple.opacity(0.0), location: 0.6),
                            .init(color: .clear, location: 1.0),
                        ]),
                        center: .center
                    )
                    .frame(width: 1.5231 * w * 2, height: 411.25 * 2)
                    .position(x: w / 2, y: 1.1 * h - 162)
                }
                if peachWash {
                    // linear-gradient(180deg, rgba(255,229,210,.55) 0%, rgba(255,251,247,0) 70%) ·
                    // 360 tall — Embrace 2 draws its own at 320, transparent by 60%.
                    let embrace2 = placement == .embraceDetails
                    LinearGradient(
                        stops: [
                            .init(color: Color(hex: 0xFFE5D2).opacity(washAlpha), location: 0.0),
                            .init(color: Color(hex: 0xFFFBF7).opacity(0.0), location: embrace2 ? 0.6 : 0.7),
                            .init(color: .clear, location: 1.0),
                        ],
                        startPoint: .top, endPoint: .bottom
                    )
                    .frame(height: embrace2 ? 320 : 360)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// One orb. 65% is where the reference puts full transparency.
    private func orb(_ size: CGFloat, _ color: Color, _ alpha: Double) -> some View {
        RadialGradient(
            gradient: Gradient(stops: [
                .init(color: color.opacity(alpha), location: 0.0),
                .init(color: color.opacity(0.0), location: 0.65),
            ]),
            center: .center, startRadius: 0, endRadius: size / 2
        )
        .frame(width: size, height: size)
    }
}

/// The launch-screen scaffold. Insets apply to the content only, so the backdrop runs full-bleed
/// behind the status bar and home indicator with no seam — an acceptance criterion on 140 and 142.
struct WelcomeScaffold<Content: View, Footer: View>: View {
    var peachWash: Bool = true
    var placement: OrbPlacement = .startup
    var orangeAlpha: Double = 0.32
    var violetAlpha: Double = 0.28
    var topPadding: CGFloat = 20
    /// The side gutter.
    ///
    /// `Spacing.screenGutter` on every screen this scaffold was written for. A property because
    /// the embrace bridge (SHOWUP-155) draws at 28 — its reference sets `padding: '64px 28px 0'`
    /// on the headline and `'28px 28px 0'` on the body, and a bridge is a wider, quieter beat than
    /// the screens either side of it. Not a token: 28 means "this one screen", which is exactly
    /// the case the design-system rules say to keep local.
    var gutter: CGFloat = Spacing.screenGutter
    /// Scroll only as a last resort, for screens that share the frame with a keyboard.
    ///
    /// The handoff says these screens never scroll, and once the SHOWUP-143 design decisions land
    /// they will not: the content fits and this does nothing. But "never scroll" and "the CTA is
    /// always visible and accessible" are both requirements, and when the keyboard takes half a
    /// small screen only one can hold. Between a CTA the user cannot reach and a few points of
    /// scroll, the scroll is the right failure.
    ///
    /// The inner stack is floored at the viewport height, so when everything fits there is nothing
    /// to scroll and the bottom spacer still does its job — the layout is unchanged.
    ///
    /// SCROLLING ALONE IS NOT ENOUGH FOR A SCREEN WHOSE CONTENT REALLY OVERFLOWS — it makes the CTA
    /// reachable, not visible, and on the notifications ask (SHOWUP-162) that meant a Galaxy Fold
    /// opening on a permission screen with no button drawn on it at all. Pass `footer` as well.
    var scrollWhenTight: Bool = false
    /// A full-bleed layer ABOVE the backdrop and BELOW the content — Embrace 2's confetti
    /// (SHOWUP-166): "the confetti passes behind the copy and the CTA, never over them". Nil
    /// everywhere else. Type-erased because exactly one screen passes one, and a third generic on
    /// this scaffold would ripple through every call site for that one screen.
    var behindContent: AnyView? = nil
    /// A fixed band below the scrolling region — the CTA, and nothing else so far.
    ///
    /// `EmptyView` on every screen but one, through the convenience init below, and that path is
    /// the old layout unchanged: one stack, the content filling it, nothing pinned.
    ///
    /// The notifications ask passes it because its content does not fit three of the seventeen
    /// frames at the default font and none of them at 2.0× type, and "the primary action is
    /// reachable" is the one guarantee that has to hold on all of them. With the CTA in here the
    /// scroll viewport is the screen minus this band, so the list scrolls and the button does not.
    ///
    /// On the frames where the content fits this changes nothing: the content's own
    /// `Spacer` still takes the slack and the button still lands at the bottom of the screen,
    /// because that is where the band already is.
    ///
    /// It takes the same `gutter` as the content — it is the bottom of the same column, not a
    /// separate surface — and it clears the home indicator, because the whole stack respects the
    /// safe area. A screen that wants a gradient mask over scrolling content wants
    /// `RealYouScaffold` instead: that footer is a band drawn OVER the content, this is its end.
    ///
    /// DECLARED BEFORE `content` ON PURPOSE. Two `@ViewBuilder` properties means the unlabelled
    /// trailing closure binds to the LAST one, so with the order reversed every existing call site
    /// would silently hand its whole screen to the footer and render an empty body. Content last,
    /// footer always labelled — the same rule the iOS notes give for `PrimaryButton`'s slots.
    @ViewBuilder let footer: () -> Footer
    @ViewBuilder let content: () -> Content

    var body: some View {
        ZStack {
            Color.liqCream.ignoresSafeArea()
            WelcomeBackdrop(peachWash: peachWash, placement: placement,
                            orangeAlpha: orangeAlpha, violetAlpha: violetAlpha)
                .ignoresSafeArea()

            if let behindContent {
                behindContent
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }

            VStack(spacing: 0) {
                if scrollWhenTight {
                    GeometryReader { geo in
                        ScrollView(.vertical, showsIndicators: false) {
                            VStack(alignment: .leading, spacing: 0) { content() }
                                .padding(.horizontal, gutter)
                                .padding(.top, topPadding)
                                .frame(minHeight: geo.size.height, alignment: .top)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        // Bounce off means a screen that fits does not rubber-band, so it reads
                        // as a fixed layout rather than a scroll view that happens to be full.
                        .modifier(NoBounceWhenItFits())
                    }
                } else {
                    VStack(alignment: .leading, spacing: 0) { content() }
                        .padding(.horizontal, gutter)
                        .padding(.top, topPadding)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                }

                // Nothing at all on the screens that pass no footer: an `EmptyView` in a
                // zero-spacing stack occupies no height, and the region above it still fills the
                // frame — `GeometryReader` and a `maxHeight: .infinity` frame are both greedy.
                footer()
                    .padding(.horizontal, gutter)
                    // Explicit rather than inherited: the stack above centres its children, and a
                    // footer whose control did not expand on its own would sit centred at its
                    // intrinsic width instead of spanning the gutters like the content does.
                    .frame(maxWidth: .infinity)
            }
        }
    }
}

extension WelcomeScaffold where Footer == EmptyView {
    /// The screens with no pinned band, and the shape this scaffold had before there was one.
    ///
    /// An init rather than a default value because a generic closure property cannot carry one,
    /// and `AnyView` to dodge that would erase the footer's type for every caller, including the
    /// four screens where there is nothing in it.
    init(
        peachWash: Bool = true,
        placement: OrbPlacement = .startup,
        orangeAlpha: Double = 0.32,
        violetAlpha: Double = 0.28,
        topPadding: CGFloat = 20,
        gutter: CGFloat = Spacing.screenGutter,
        scrollWhenTight: Bool = false,
        behindContent: AnyView? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.init(
            peachWash: peachWash, placement: placement, orangeAlpha: orangeAlpha,
            violetAlpha: violetAlpha, topPadding: topPadding, gutter: gutter,
            scrollWhenTight: scrollWhenTight, behindContent: behindContent,
            footer: { EmptyView() }, content: content
        )
    }
}

/// `scrollBounceBehavior(.basedOnSize)` -- no scroll bounce when the content already fits.
///
/// This used to carry an `if #available(iOS 16.4)` fork, because the project deployed to 16.0.
/// At a 17.0 floor the modifier is simply always there, so the fork and the second branch that had
/// to be kept identical to the first are both gone.
/// Internal since 22 Oct 2026: `BasicsScaffold`'s last-resort scroll uses it too.
struct NoBounceWhenItFits: ViewModifier {
    func body(content: Content) -> some View {
        content.scrollBounceBehavior(.basedOnSize)
    }
}

// MARK: - ② Wordmark

/// `.su-wordmark` — Lora 700, tracking -0.02em, baseline-aligned, and the gap is 0.04em, not the 0.18em this carried for months.
///
/// Measured rather than chosen. Against the Startup spec sheet the rendered wordmark showed ink
/// gaps of 0.058em between "Show" and "Up" and 0.117em before the dot; 0.18em spacing produced
/// 0.203em and 0.239em -- three times and twice too wide, which is what made the mark read as
/// three loose words instead of one lockup. 0.04em lands at 0.074em and 0.092em, inside the ±0.03em
/// a measurement off a screenshot of the sheet can actually resolve.
///
/// The two gaps differ from each other on their own: the period carries far more side bearing than
/// "U" does, so one spacing value reproduces the sheet's uneven pair without being told to.
///
/// "Up" takes `--su-grad-wordmark` clipped to the glyphs, not flat violet.
///
/// It used to get there through `LinearGradient().mask(Text("Up")).frame(width:height:)`, which is
/// the usual SwiftUI spelling of CSS `background-clip: text` and was wrong here for one reason: a
/// masked gradient is not text, so it has no text baseline. `HStack(alignment: .lastTextBaseline)`
/// fell back to the frame's bottom edge, and because the glyphs sat centred inside a `size * 1.2`
/// box, "Up" floated above the line "Show" and the dot sat on — visible in the render as a raised,
/// oversized "Up" and a trailing dot adrift to the right, the latter also carrying the hand-measured
/// `upWidth + 2` that the frame needed and the text does not.
///
/// `Text.foregroundStyle` takes a ShapeStyle directly, and a gradient given to a STANDALONE Text
/// resolves across that text's own bounds — so "Up" still ramps violet to orange over "Up" alone,
/// not over the whole wordmark, which is what concatenating the three runs would have done. The
/// text stays text, so the baseline is real and the widths are the font's.
/// `.su-wordmark { gap: 0.18em }` as the October sheets render it: the tab screens' top bar. The
/// launch screens keep the 0.04em measured off the Startup sheet; `WelcomeShell.kt`'s `Wordmark`
/// holds the reasoning for both.
let wordmarkTabGap: CGFloat = 0.18

struct Wordmark: View {
    var size: CGFloat = 26
    /// The gap between `Show`, `Up` and the dot, in ems: 0.04 by default, `wordmarkTabGap` on the
    /// Check-In gate and Search, whose shared top bar their sheets draw at the kit's 0.18em.
    var gapEm: CGFloat = 0.04

    var body: some View {
        HStack(alignment: .lastTextBaseline, spacing: size * gapEm) {
            Text("Show").foregroundColor(.liqFg)
            Text("Up")
                .font(loraItalic)
                .foregroundStyle(
                    LinearGradient(
                        stops: [
                            .init(color: .liqPurple, location: 0.0),
                            .init(color: Color(hex: 0xD05976), location: 0.55),
                            .init(color: .liqOrange, location: 1.0),
                        ],
                        startPoint: .leading, endPoint: .trailing
                    )
                )
            Text(".").foregroundColor(.liqOrange)
        }
        .font(lora)
        .tracking(-0.02 * size)
        .accessibilityElement()
        .accessibilityLabel("Show Up")
    }

    private var lora: Font { F.lora(size, bold: true) }
    private var loraItalic: Font { .custom(PS.loraBoldItalic, size: size) }
}

// MARK: - ③ The underline wash

/// A headline whose italic run carries the orange wash.
///
/// From `tokens/colors_and_type.css`, `.su-underlined em::after`:
///   left/right -2 · bottom -0.08em · height 0.32em · z-index -1
///   radial-gradient(ellipse at 50% 100%, rgba(254,104,57,0.55) 0%, rgba(254,104,57,0) 70%)
/// and the em itself is italic at **weight 500**, not the surrounding 700.
///
/// SwiftUI's `Text` cannot report where a run landed after wrapping, so this drops to TextKit —
/// the same thing the Compose side does with `getPathForRange`. A fixed-width wash only ever looks
/// right at one frame size, which is what an earlier build shipped.
struct WashHeadline: UIViewRepresentable {
    /// (text, isTheItalicRun)
    let parts: [(String, Bool)]
    let fontSize: CGFloat
    var lineHeightMultiple: CGFloat = 1.05
    var trackingEm: CGFloat = -0.02
    /// An icon that trails the headline, sitting on the baseline of whatever line the text ends on.
    ///
    /// Part of the text, not a sibling in an HStack. The sheet and the ticket both put the heart on
    /// SHOWUP-144 "on the baseline" at the end of the headline, and being in the flow is the only
    /// way it lands there whichever line the text happens to end on. It also removes a whole class
    /// of bug: a sibling in an HStack reserves its width against every line, so the headline had
    /// less room than it appeared to, wrapped badly, and pushed the icon past the edge.
    /// `text-wrap: balance`, which CSS has and SwiftUI does not.
    ///
    /// The references set it on these headlines and the criteria name it. A greedy wrap fills each
    /// line to the edge and leaves whatever is left on the last one; balance evens them. On the
    /// notifications ask at 390 the two disagree and the artboard shows the balanced form.
    ///
    /// HOW. Balance is "the narrowest width that still fits in the same number of lines". The
    /// UILabel this wraps already reports its height at a given width, so the search is over that:
    /// measure at the full width to learn the line count, then binary-search downward for the
    /// narrowest width whose height is unchanged -- never below the widest word, the em run counting
    /// as one, or the run splits (`WashHost.balancedWidth`). Eight measurements, not three hundred.
    ///
    /// OFF BY DEFAULT: it moves where existing headlines break.
    var balance: Bool = false
    var trailing: BrandIcon? = nil
    var trailingSize: CGFloat = 30
    var trailingTint: Color = .liqOrange
    var trailingGap: CGFloat = 12
    /// The run's weight: 700 on every headline. The Check-In intro's closing line (SHOWUP-178) is
    /// the same `.su-underlined` rule on Lora 400. Android's `fontWeight`.
    var bold: Bool = true
    /// The run's ink: `liqFg` on every headline; the intro's closing line is `--liq-fg-muted`.
    var color: Color = .liqFg
    /// Centred lines -- the Check-In gate's statement and the No hours today? title.
    var centered: Bool = false
    /// Whether the em carries the orange wash, i.e. the text is `.su-underlined`. The No hours
    /// today? title (SHOWUP-179) is a plain `<em>`: italic in the run's own weight, no wash.
    var wash: Bool = true
    /// `text-wrap: pretty`, Chrome's rule, measured -- see `CSSTextLayout.swift`. The Check-In step
    /// headlines set it: `When can you` over `date today?`, never `When can you date` over a lone
    /// `today?`. OFF BY DEFAULT, like `balance`, for the same reason; `balance` wins when both are on.
    var pretty: Bool = false
    /// Lay the block out as CSS does -- n lines of the line height, the first baseline where CSS
    /// puts it (`CSSTextLayout.swift`), and the wash anchored at the em's baseline plus the font's
    /// descent plus 0.08em, as CSS anchors it to the em's content box. OFF BY DEFAULT: turning it on
    /// moves every headline that has not asked for it, on screens reviewed with the offset in them.
    var cssLineBox: Bool = false
    /// A heading for VoiceOver, ON THE TEXT ITSELF. The headline is one accessibility element --
    /// the host below, labelled with the text -- so the trait cannot land on an empty container,
    /// which is what Android's merged semantics fixed on its side.
    var heading: Bool = false
    /// The emphasis run wraps like the words around it, its spaces ordinary ones, instead of `white-space: nowrap`.
    /// The date gate's kit headline sets no nowrap on its `<em>`: `date information.` may break between the words, and
    /// the wash follows it onto the second line, one band a line. OFF BY DEFAULT: every other headline holds its run.
    var emphasisBreaks: Bool = false

    func makeUIView(context: Context) -> WashHost {
        WashHost()
    }

    /// The trailing mark as a bitmap, so it can travel inside an attributed string.
    ///
    /// Only the filled marks are supported, because only those are ever used here. An unhandled
    /// icon returns nil and the headline simply renders without a trailing mark rather than
    /// drawing something wrong.
    private func rasterisedIcon(_ icon: BrandIcon) -> UIImage? {
        let path: Path
        switch icon {
        // The rasterised trailing mark is Connect's, and Connect draws the FILLED heart.
        case .heartFilled: path = BrandIconView.heartPath
        default: return nil
        }
        return BrandIconView.filledImage(path, size: trailingSize, tint: UIColor(trailingTint))
    }

    /// Report the size this headline needs **at the width it is being offered**.
    ///
    /// Without this, SwiftUI falls back to the UILabel's intrinsicContentSize, and a label with
    /// numberOfLines = 0 and no preferredMaxLayoutWidth reports its ONE-LINE width -- however long
    /// that is. On its own in a VStack nothing goes wrong, because the full width is offered
    /// anyway. Inside an HStack next to the heart on Connect, the label claims the whole row, the
    /// heart gets pushed past the edge and the text is clipped.
    ///
    /// Under `pretty` or `cssLineBox` the headline takes the whole width offered and the host
    /// places the label inside it at the width it breaks at -- so no rounding of a reported width
    /// can re-wrap the last word.
    func sizeThatFits(_ proposal: ProposedViewSize, uiView host: WashHost, context: Context) -> CGSize? {
        guard let width = proposal.width, width > 0, width < .infinity else {
            // No width offered yet: this is the "how big would you like to be" pass, and the
            // honest answer is one line. SwiftUI then offers a real width and asks again.
            return nil
        }
        let v = host.label
        host.useText(within: width)
        let used = host.lineWidth(within: width)
        v.preferredMaxLayoutWidth = used
        let fit = v.sizeThatFits(CGSize(width: used, height: .greatestFiniteMagnitude))
        guard host.managesLayout else {
            return CGSize(width: min(fit.width, width), height: fit.height)
        }
        if let line = host.cssLineHeight, let text = v.attributedText {
            return CGSize(width: width, height: CGFloat(CSSTextLayout.lines(text, width: used).count) * line)
        }
        return CGSize(width: width, height: fit.height)
    }

    func updateUIView(_ host: WashHost, context: Context) {
        let v = host.label
        let regular = TypeMetrics.uiFont(bold ? PS.loraBold : PS.loraRegular, fontSize,
                                         fallback: .systemFont(ofSize: fontSize, weight: bold ? .bold : .regular))
        // Weight 500 under the wash, as the token file specifies. The handoff shipped 400 and 700
        // only, so this cut was interpolated from those two masters — a real 500, not a synthetic
        // embolden. See fonts/README-medium-italic.md. A plain `<em>` (no wash) keeps the run's own
        // weight, as a browser draws it.
        let italicName = wash ? PS.loraMediumItalic : (bold ? PS.loraBoldItalic : PS.loraItalic)
        let italic = TypeMetrics.uiFont(italicName, fontSize, fallback: TypeMetrics.italicSystem(fontSize))
        let para = NSMutableParagraphStyle()
        // The spec's 1.05 is a CSS line-height: a multiple of the FONT SIZE. NSParagraphStyle's
        // lineHeightMultiple is a multiple of the FONT'S OWN line height, which for Lora is about
        // 1.28em -- so assigning 1.05 straight across asked for 1.05 x 1.28 = 1.34em and put a
        // third of a line of air between "What's your" and "number?" that the design never had.
        // Measured against the sheet: 51pt between line tops where it draws the equivalent of 40.
        //
        // TypeMetrics.attributed already did this conversion; this is the same arithmetic, and the
        // Compose twin never needed it because Compose's lineHeight is absolute to begin with.
        para.lineHeightMultiple = (fontSize * lineHeightMultiple) / regular.lineHeight
        if centered { para.alignment = .center }

        let out = NSMutableAttributedString()
        // The same text with the run's spaces ordinary, for a run wider than the box itself
        // (`WashHost.useText`).
        let loose = NSMutableAttributedString()
        var italicRange = NSRange(location: NSNotFound, length: 0)
        for (rawText, isItalic) in parts {
            // `white-space: nowrap` on the emphasis span, expressed the only way an attributed
            // string can: a space that is not a break opportunity. Without it "Show Up" can split
            // across two lines and the wash paints under two disconnected fragments.
            let text = isItalic && !emphasisBreaks ? rawText.replacingOccurrences(of: " ", with: "\u{00A0}") : rawText
            let attributes: [NSAttributedString.Key: Any] = [
                .font: isItalic ? italic : regular,
                .foregroundColor: UIColor(color),
                .kern: trackingEm * fontSize,
                .paragraphStyle: para,
            ]
            let start = out.length
            out.append(NSAttributedString(string: text, attributes: attributes))
            loose.append(NSAttributedString(string: rawText, attributes: attributes))
            if isItalic && italicRange.location == NSNotFound {
                italicRange = NSRange(location: start, length: (text as NSString).length)
            }
        }
        // The trailing icon rides in the string as an attachment, so the line breaker treats
        // it as part of the last word. bounds.origin.y = 0 puts its bottom on the baseline,
        // which is what "on the baseline" means for a solid shape with no descender. The gap
        // is a NON-BREAKING space, so the icon can never be pulled onto a line by itself.
        if let trailing, let mark = rasterisedIcon(trailing) {
            let gap = NSAttributedString(string: "\u{00A0}", attributes: [.font: UIFont.systemFont(ofSize: trailingGap)])
            let attachment = NSTextAttachment()
            attachment.image = mark
            attachment.bounds = CGRect(x: 0, y: 0, width: trailingSize, height: trailingSize)
            for text in [out, loose] {
                text.append(gap)
                text.append(NSAttributedString(attachment: attachment))
            }
        }

        host.setText(out, loose: emphasisBreaks ? nil : loose, run: italicRange)
        v.italicRange = italicRange
        v.emSize = fontSize
        v.washEnabled = wash
        v.cssWashAnchor = cssLineBox
        v.descentEm = -regular.descender / fontSize
        host.balance = balance
        host.pretty = pretty
        host.centered = centered
        host.cssLineHeight = cssLineBox ? fontSize * lineHeightMultiple : nil
        host.cssFont = regular
        // One element for VoiceOver, read as the words: the no-break spaces of the em run are
        // spaces to a listener.
        host.accessibilityLabel = parts.map(\.0).joined()
        host.accessibilityTraits = heading ? [.staticText, .header] : .staticText
        host.invalidateIntrinsicContentSize()
        host.setNeedsLayout()
        v.setNeedsDisplay()
    }
}

/// `WashHeadline`'s view: the label, placed inside the box SwiftUI gives the headline.
///
/// A HOST RATHER THAN THE LABEL ITSELF since the Check-In (SHOWUP-178), for the CSS line box: CSS
/// puts the first baseline lower than TextKit does, so the label is offset inside a box that reports
/// n lines of line height, and the host does not clip -- glyphs may overhang the box, as they do in
/// CSS. With neither `pretty` nor `cssLineBox` the label fills the host exactly: the old layout,
/// unchanged. The host is the one accessibility element, so a trait set on the headline lands on
/// its text.
final class WashHost: UIView {
    let label = WashLabel()
    var balance = false
    var pretty = false
    var centered = false
    /// The CSS line height, when the block is laid out as a CSS line box.
    var cssLineHeight: CGFloat?
    /// The run's font, whose ascent and descent CSS centres in each line.
    var cssFont: UIFont?
    /// The text with the em run joined by no-break spaces, the same text with the run's spaces
    /// ordinary (nil under `emphasisBreaks`, whose run is never joined), and the run's range.
    private var joinedText: NSAttributedString?
    private var looseText: NSAttributedString?
    private var runRange = NSRange(location: NSNotFound, length: 0)
    private var showingLoose = false

    /// Whether this host places the label itself rather than letting it fill the box.
    var managesLayout: Bool { pretty || cssLineHeight != nil }

    /// The headline's text, the run joined, as `WashHeadline` builds it.
    func setText(_ joined: NSAttributedString, loose: NSAttributedString?, run: NSRange) {
        joinedText = joined
        looseText = loose
        runRange = run
        showingLoose = false
        label.attributedText = joined
    }

    /// `white-space: nowrap` holds the em run in one piece -- until the run is wider than the box
    /// itself. Then no width keeps it whole and the label broke a word between two letters (Android's
    /// Date 08 B at 320: `didn't feel comforta` / `ble ...`), and no word may ever break inside
    /// (SHOWUP-199 ruling R-e, 22 Nov 2026): the run wraps between its own words instead, the wash
    /// under each line of it. A run that fits keeps its join, so nothing else moves. Balanced and
    /// pretty headlines only, as on Android, where only those know their width before they draw.
    func useText(within width: CGFloat) {
        guard balance || pretty, width > 0, let joined = joinedText, let loose = looseText,
              runRange.location != NSNotFound else { return }
        let wide = CSSTextLayout.pieceWidth(joined, around: runRange) > width
        guard wide != showingLoose else { return }
        showingLoose = wide
        label.attributedText = wide ? loose : joined
        label.setNeedsDisplay()
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        clipsToBounds = false
        backgroundColor = .clear
        isOpaque = false
        label.numberOfLines = 0
        label.isAccessibilityElement = false
        addSubview(label)
        isAccessibilityElement = true
        setContentCompressionResistancePriority(.required, for: .vertical)
        setContentHuggingPriority(.required, for: .vertical)
    }

    required init?(coder: NSCoder) { nil }

    override var intrinsicContentSize: CGSize { label.intrinsicContentSize }

    /// The width the text breaks at inside `full`: balanced, pretty, or all of it.
    func lineWidth(within full: CGFloat) -> CGFloat {
        if balance { return balancedWidth(within: full) }
        if pretty, let text = label.attributedText { return CSSTextLayout.prettyWidth(text, within: full) }
        return full
    }

    /// The narrowest width that still fits in the same number of lines. See `balance`.
    ///
    /// Searched over HEIGHT rather than line count, because the label reports height and height is
    /// a faithful proxy: one more line is one more line's worth of points, and nothing else here
    /// changes it. Binary search over whole points, so eight probes settle a 400-point range.
    ///
    /// NEVER BELOW THE WIDEST UNBREAKABLE PIECE -- a word, or the em run whose spaces are no-break:
    /// CSS's min-content width, which Chrome never balances below. Under it the label breaks INSIDE
    /// the piece, by character, often at the same height, so a search from 1 settled there and split
    /// it -- Android's Date 08 B drew `didn't feel comforta` / `ble in the situation.` (SHOWUP-199,
    /// 22 Nov 2026), and this is the same search. `full` where the piece is wider than it.
    private func balancedWidth(within full: CGFloat) -> CGFloat {
        let minContent = label.attributedText.map(CSSTextLayout.widestUnbreakable) ?? 0
        if minContent >= full { return full }
        let tallest = label.sizeThatFits(CGSize(width: full, height: .greatestFiniteMagnitude)).height
        // `low` is the last width known NOT to be the answer: the whole point under the floor rounded
        // up, so every probe is a whole point at or above the floor.
        var low: CGFloat = max(1, minContent.rounded(.up) - 1)
        var high = full
        while high - low > 1 {
            let mid = ((low + high) / 2).rounded()
            let h = label.sizeThatFits(CGSize(width: mid, height: .greatestFiniteMagnitude)).height
            if h <= tallest { high = mid } else { low = mid }
        }
        return high
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        useText(within: bounds.width)
        guard managesLayout else {
            label.bottomRoom = 0
            label.frame = bounds
            return
        }
        let used = min(lineWidth(within: bounds.width), bounds.width)
        let natural = label.sizeThatFits(CGSize(width: used, height: .greatestFiniteMagnitude)).height
        var shift: CGFloat = 0
        var room: CGFloat = 0
        if let line = cssLineHeight, let font = cssFont, let text = label.attributedText {
            // Read off the laid-out text's own first baseline, so nothing about the font is assumed
            // beyond the ascent and descent CSS itself centres.
            let laid = CSSTextLayout.lines(text, width: used)
            shift = CSSTextLayout.cssFirstBaseline(lineHeight: line, font: font) - laid.firstBaseline
            // The wash under a last-line em reaches 0.08em past the descent; the label's bounds
            // include room for it, kept empty of text, so the bounds do not cut it off.
            room = label.emSize * 0.2
        }
        label.bottomRoom = room
        let x = centered ? (bounds.width - used) / 2 : 0
        label.frame = CGRect(x: x, y: shift, width: used, height: natural + room)
    }
}

/// Draws the wash behind the italic run, then lets the label draw the text over it.
final class WashLabel: UILabel {
    var italicRange = NSRange(location: NSNotFound, length: 0)
    var emSize: CGFloat = 44
    /// False for a plain `<em>`: italic, no wash.
    var washEnabled = true
    /// Anchor the wash as CSS does under the line box: the em's baseline, plus the font's descent,
    /// plus 0.08em. Off, the old anchor stays -- the line fragment's bottom plus 0.08em -- until the
    /// screens drawn with it are reviewed against their sheets.
    var cssWashAnchor = false
    /// The run font's descent in ems. Lora's is 0.274.
    var descentEm: CGFloat = 0.274
    /// Points at the bottom of the bounds kept free of text, for the wash -- see `WashHost`.
    var bottomRoom: CGFloat = 0

    override func draw(_ rect: CGRect) {
        drawWash()
        super.draw(rect)     // text paints over the wash, matching z-index: -1
    }

    override func drawText(in rect: CGRect) {
        guard bottomRoom > 0 else { return super.drawText(in: rect) }
        super.drawText(in: CGRect(x: rect.minX, y: rect.minY, width: rect.width,
                                  height: max(0, rect.height - bottomRoom)))
    }

    private func drawWash() {
        guard washEnabled,
              italicRange.location != NSNotFound,
              let attributed = attributedText,
              let ctx = UIGraphicsGetCurrentContext() else { return }

        // A TextKit stack matching this label, so the rect is where the glyphs actually are.
        let storage = NSTextStorage(attributedString: attributed)
        let manager = NSLayoutManager()
        let container = NSTextContainer(size: CGSize(width: bounds.width, height: .greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        container.maximumNumberOfLines = numberOfLines
        container.lineBreakMode = lineBreakMode
        storage.addLayoutManager(manager)
        manager.addTextContainer(container)
        manager.ensureLayout(for: container)

        let glyphRange = manager.glyphRange(forCharacterRange: italicRange, actualCharacterRange: nil)
        let segments = Self.washSegments(manager, run: glyphRange, in: attributed.string as NSString)
        for segment in segments.isEmpty ? [glyphRange] : segments {
            paintWash(manager: manager, container: container, glyphRange: segment, ctx: ctx)
        }
    }

    /// One band a line: the glyphs of `run` on each line it lies on, the space the line broke at left
    /// out -- a run that wraps (`emphasisBreaks`, or one wider than its box, `WashHost.useText`) is
    /// painted under each of its lines. A run on one line is one segment, painted exactly as before.
    static func washSegments(_ manager: NSLayoutManager, run glyphRange: NSRange, in string: NSString) -> [NSRange] {
        var segments: [NSRange] = []
        manager.enumerateLineFragments(forGlyphRange: glyphRange) { _, _, _, lineGlyphs, _ in
            var part = NSIntersectionRange(lineGlyphs, glyphRange)
            guard part.length > 0 else { return }
            if NSMaxRange(part) < NSMaxRange(glyphRange), part.length > 1 {
                let last = manager.characterIndexForGlyph(at: NSMaxRange(part) - 1)
                if string.substring(with: NSRange(location: last, length: 1))
                    .trimmingCharacters(in: .whitespaces).isEmpty { part.length -= 1 }
            }
            segments.append(part)
        }
        return segments
    }

    private func paintWash(manager: NSLayoutManager, container: NSTextContainer, glyphRange: NSRange,
                           ctx: CGContext) {
        var box = CGRect.null
        manager.enumerateEnclosingRects(forGlyphRange: glyphRange,
                                        withinSelectedGlyphRange: NSRange(location: NSNotFound, length: 0),
                                        in: container) { r, _ in
            box = box.isNull ? r : box.union(r)
        }
        guard !box.isNull, box.width > 0, glyphRange.length > 0 else { return }

        // left/right -2 · bottom -0.08em · height 0.32em
        let left = box.minX - 2
        let right = box.maxX + 2
        let bottom: CGFloat
        if cssWashAnchor {
            // From the bottom of the em's CONTENT BOX, which in CSS is the font's descent below
            // the baseline whatever the line height -- the line fragment's bottom moves with it.
            let last = NSMaxRange(glyphRange) - 1
            let line = manager.lineFragmentRect(forGlyphAt: last, effectiveRange: nil)
            let baseline = line.minY + manager.location(forGlyphAt: last).y
            bottom = baseline + emSize * (descentEm + 0.08)
        } else {
            bottom = box.maxY + emSize * 0.08
        }
        let h = emSize * 0.32
        let w = right - left
        let rx = w / 2

        ctx.saveGState()
        // Clipped to the band, which the CSS gets for free and this did not.
        //
        // The gradient is an ellipse centred on the BOTTOM edge with a vertical radius of h, so it
        // spans h above that edge and h below it. In CSS the ::after box is only the h above, and
        // the rest is clipped away -- which is what makes the wash read as a band with an edge.
        // Unclipped, the lower half bled into the line below and it looked like a smudge.
        ctx.clip(to: CGRect(x: left, y: bottom - h, width: w, height: h))
        // ellipse at 50% 100%: horizontal radius w/2, vertical radius h
        ctx.translateBy(x: left + rx, y: bottom)
        ctx.scaleBy(x: 1, y: h / rx)
        let colors = [UIColor(Color.liqOrange).withAlphaComponent(0.55).cgColor,
                      UIColor(Color.liqOrange).withAlphaComponent(0.0).cgColor] as CFArray
        // Transparent at 1.0, not at 0.7. The stop is a fraction of the radius, and the radius is
        // half the phrase -- so stopping at 0.7 put the last ink at 70% of the way out, and
        // because alpha falls off the whole way the eye lost it around 56%. Measured against the
        // design's own render, which reaches about 78%: the wash sat under the middle of the
        // emphasised phrase rather than under all of it.
        if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                              colors: colors, locations: [0.0, 1.0]) {
            ctx.drawRadialGradient(g, startCenter: .zero, startRadius: 0,
                                   endCenter: .zero, endRadius: rx, options: [])
        }
        ctx.restoreGState()
    }
}

// MARK: - ⑤ Icons — Lucide geometry, 24×24, stroke 1.7, currentColor

/// Drawn rather than imported: CLAUDE.md requires inline stroke-only SVG at Lucide geometry and
/// forbids icon fonts, PNGs and unicode glyphs as icons.
enum BrandIcon { case phone, apple, google, facebook, calendar, chevronDown, chevronLeft,
                 chevronRight, arrowLeft, arrowRight, pencil, pen, edit, close, check,
                 shield, heart, eyeOff, plus, image, camera, lock, sliders,
                 // The media step (SHOWUP-161).
                 video, mic, play, refresh, trash,
                 // The notifications ask (SHOWUP-162). `x` is `close`, already at the kit's
                 // geometry. `heartFilled` is the kit's own second heart -- see heartPath.
                 sparkles, messageCircle, clock, heartFilled,
                 // Stay reachable (SHOWUP-163). `bell` is also 09's pip on the confirm dialog.
                 //
                 // `whatsApp` IS NOT THE WHATSAPP BRAND ASSET. It is the kit's own line icon --
                 // a speech bubble with a handset inside it -- because putting the real mark on
                 // the screen would put a third party's branding rules on it too, and this row
                 // is a demand test for a channel that does not exist yet.
                 bell, phoneCall, whatsApp, alertCircle,
                 // The location ask (SHOWUP-165): `compass · map-pin · navigation`, at the kit's
                 // exact 24-grid geometry. `lock`, for its privacy note, already existed.
                 compass, mapPin, navigation,
                 // Life and Future (SHOWUP-175 / 176): the medallions name `heart · users · home`
                 // and `users · heart · compass`; these two are new, at the kit's geometry.
                 users, home,
                 // The 48hrs Check-In (SHOWUP-178 to 183): the tab bar's `search · zap · settings`
                 // and Motivation's `flame`, read from the kit's own `d` strings (SVGPath.swift).
                 search, zap, settings, flame,
                 // Date search 01 (SHOWUP-184): the kit's filter, send, shield-check, user, star,
                 // gift and pause, and SEARCH_ICONS' section marks -- each from its `d` string.
                 filter, send, shieldCheck, user, star, gift, pause,
                 globe, bookOpen, faith, vote, wine, cigarette, leaf,
                 // The Date screen (SHOWUP-193): `copy` is the time + place card's Copy pill, `share`
                 // the Share Date tile; `hourglass`, `binoculars` and `frown` the unread card's reason
                 // badges; `coffee` the Coffee & a chat vibe's chip. Each from its `d` string.
                 copy, share, hourglass, binoculars, frown, coffee,
                 // The chat (SHOWUP-194): `walking` is the "When will you arrive?" chip's mark,
                 // from its `circle` and `d` strings.
                 walking,
                 // Date 06 (SHOWUP-197): `hand` is the "I don't feel comfortable" option's mark,
                 // `shield-alert` the We-met note's. From `components/shared.jsx` as path data,
                 // verbatim -- the same strings as Android's `KitPaths`.
                 hand, shieldAlert,
                 // Date 07 (SHOWUP-198): `smile` is the guard sheet's first reason, `user-x` the match's third row on H.
                 // The same strings as Android's `KitPaths`.
                 smile, userX,
                 // Review 01 (SHOWUP-203): the charm grid and the vibe card name `sun · butterfly · flag · ear · lightbulb ·
                 // eye`, which the set lacked. From `components/shared.jsx` as path data, the same strings as Android's
                 // `KitPaths`; a circle is written as the two half-arcs it is.
                 sun, butterfly, flag, ear, lightbulb, eye }

struct BrandIconView: View {
    let icon: BrandIcon
    var size: CGFloat = 20
    var stroke: CGFloat = 1.7
    var tint: Color = .liqFg
    /// Centre the mark on its own ink rather than on its 24-unit artboard.
    ///
    /// The provider logos are drawn to sit optically correct BESIDE a text label, which leaves them
    /// a little high in their own box -- Apple's occupies y 3.8..16.5, so its centre is ~1.8 units
    /// above the artboard's. Against a label that is invisible. Alone inside a 120pt ring it is
    /// not, which is exactly where the linking and success heroes put it. Measured from the path
    /// rather than tabulated per icon, so it stays right if the artwork is ever replaced.
    ///
    /// Declared LAST: Swift's memberwise init is positional, and every existing call site passes
    /// icon / size / stroke / tint in that order.
    var opticalCentre: Bool = false
    /// Draw a FILLED mark as the kit's SVG does: fill AND stroke. The kit's `Icon` sets `stroke="currentColor"` on the
    /// `<svg>`, a filled path inherits it, so `heart-filled` at size 34 / stroke 2.2 is 2.2 points fatter all round
    /// than its fill alone (66 against 60 on the 390 sheet, measured on Android). OFF BY DEFAULT: every other filled
    /// mark in the app was reviewed against its sheet as a plain fill. Declared after `opticalCentre` for the same
    /// positional-init reason.
    var fillAndStroke: Bool = false

    var body: some View {
        Canvas { ctx, _ in
            let s = size / 24
            let nudge = opticalCentre ? Self.inkOffset(icon) : .zero
            // Every path below is authored on a 24-unit grid; this scales it to the requested size.
            // Nudge in 24-grid units first, then scale the whole thing to the requested size.
            // `concatenating` reads left to right, so this is translate-then-scale.
            let t = CGAffineTransform(translationX: nudge.x, y: nudge.y)
                .concatenating(CGAffineTransform(scaleX: s, y: s))
            let filled: Bool
            let p: Path
            switch icon {
            case .calendar:
                filled = false
                p = Path { b in
                    b.addRoundedRect(in: CGRect(x: 3, y: 4, width: 18, height: 18),
                                     cornerSize: CGSize(width: 2, height: 2))
                    b.move(to: .init(x: 16, y: 2)); b.addLine(to: .init(x: 16, y: 6))
                    b.move(to: .init(x: 8, y: 2)); b.addLine(to: .init(x: 8, y: 6))
                    b.move(to: .init(x: 3, y: 10)); b.addLine(to: .init(x: 21, y: 10))
                }
            case .chevronDown:
                filled = false
                p = Path { b in
                    b.move(to: .init(x: 6, y: 9)); b.addLine(to: .init(x: 12, y: 15))
                    b.addLine(to: .init(x: 18, y: 9))
                }
            // The back control, per the handoff's AppHeader: chevron-left, NOT arrow-left. Both
            // icons exist in the design's set and they are not interchangeable -- the arrow has a
            // shaft and reads much heavier at the top of a screen.
            case .chevronLeft:
                filled = false
                p = Path { b in
                    b.move(to: .init(x: 15, y: 18)); b.addLine(to: .init(x: 9, y: 12))
                    b.addLine(to: .init(x: 15, y: 6))
                }

            // ── added for "The real you" (SHOWUP-156 / SHOWUP-158) ────────────────
            //
            // Every one is copied from `components/shared.jsx`, the design system's own icon set,
            // at its exact 24-grid geometry — not from a screen's inline SVG and not from memory.
            // The back control was drawn `arrow-left` where the design says `chevron-left` once
            // already, and no test catches that.
            case .chevronRight:
                filled = false
                p = Path { b in
                    b.move(to: .init(x: 9, y: 18)); b.addLine(to: .init(x: 15, y: 12))
                    b.addLine(to: .init(x: 9, y: 6))
                }
            case .plus:
                filled = false
                p = Path { b in
                    b.move(to: .init(x: 12, y: 5)); b.addLine(to: .init(x: 12, y: 19))
                    b.move(to: .init(x: 5, y: 12)); b.addLine(to: .init(x: 19, y: 12))
                }
            case .image:
                filled = false
                p = Path { b in
                    b.addRoundedRect(in: CGRect(x: 3, y: 3, width: 18, height: 18),
                                     cornerSize: CGSize(width: 2, height: 2))
                    b.addEllipse(in: CGRect(x: 6.9, y: 6.9, width: 3.2, height: 3.2))
                    b.move(to: .init(x: 21, y: 15)); b.addLine(to: .init(x: 16, y: 10))
                    b.addLine(to: .init(x: 5, y: 21))
                }
            case .camera:
                filled = false
                p = Path { b in
                    // The body: a 2-radius rounded rect with a notch cut into its top edge for the
                    // lens housing. One path rather than a rect plus a trapezium, so the stroke has
                    // no join artefacts where the notch meets the edge.
                    b.move(to: .init(x: 23, y: 19))
                    b.addArc(center: .init(x: 21, y: 19), radius: 2,
                             startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)
                    b.addLine(to: .init(x: 3, y: 21))
                    b.addArc(center: .init(x: 3, y: 19), radius: 2,
                             startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)
                    b.addLine(to: .init(x: 1, y: 8))
                    b.addArc(center: .init(x: 3, y: 8), radius: 2,
                             startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
                    b.addLine(to: .init(x: 7, y: 6)); b.addLine(to: .init(x: 9, y: 3))
                    b.addLine(to: .init(x: 15, y: 3)); b.addLine(to: .init(x: 17, y: 6))
                    b.addLine(to: .init(x: 21, y: 6))
                    b.addArc(center: .init(x: 21, y: 8), radius: 2,
                             startAngle: .degrees(270), endAngle: .degrees(360), clockwise: false)
                    b.closeSubpath()
                    b.addEllipse(in: CGRect(x: 8, y: 9, width: 8, height: 8))
                }
            case .lock:
                filled = false
                p = Path { b in
                    b.addRoundedRect(in: CGRect(x: 3, y: 11, width: 18, height: 11),
                                     cornerSize: CGSize(width: 2, height: 2))
                    // The shackle: up, over the top as a true semicircle, back down.
                    b.move(to: .init(x: 7, y: 11)); b.addLine(to: .init(x: 7, y: 7))
                    b.addArc(center: .init(x: 12, y: 7), radius: 5,
                             startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
                    b.addLine(to: .init(x: 17, y: 11))
                }
            case .sliders:
                filled = false
                p = Path { b in
                    b.move(to: .init(x: 4, y: 21)); b.addLine(to: .init(x: 4, y: 14))
                    b.move(to: .init(x: 4, y: 10)); b.addLine(to: .init(x: 4, y: 3))
                    b.move(to: .init(x: 12, y: 21)); b.addLine(to: .init(x: 12, y: 12))
                    b.move(to: .init(x: 12, y: 8)); b.addLine(to: .init(x: 12, y: 3))
                    b.move(to: .init(x: 20, y: 21)); b.addLine(to: .init(x: 20, y: 16))
                    b.move(to: .init(x: 20, y: 12)); b.addLine(to: .init(x: 20, y: 3))
                    b.move(to: .init(x: 1, y: 14)); b.addLine(to: .init(x: 7, y: 14))
                    b.move(to: .init(x: 9, y: 8)); b.addLine(to: .init(x: 15, y: 8))
                    b.move(to: .init(x: 17, y: 16)); b.addLine(to: .init(x: 23, y: 16))
                }
            // `edit` from the shared set: a pen over a baseline stroke. The arc in the source path
            // — `a2.121 2.121 0 0 1 3 3` — is a true semicircle, because the chord (3, 3) has
            // length 4.243 and the radius is 2.121, so 2r is the chord. Centre is the midpoint.
            case .edit:
                filled = false
                p = Path { b in
                    b.move(to: .init(x: 12, y: 20)); b.addLine(to: .init(x: 21, y: 20))
                    b.move(to: .init(x: 16.5, y: 3.5))
                    b.addArc(center: .init(x: 18, y: 5), radius: 2.121,
                             startAngle: .degrees(225), endAngle: .degrees(45), clockwise: false)
                    b.addLine(to: .init(x: 7, y: 19)); b.addLine(to: .init(x: 3, y: 20))
                    b.addLine(to: .init(x: 4, y: 16))
                    b.closeSubpath()
                }
            // The prompts card's edit pip. A pen with NO baseline stroke, which is what makes it a
            // different glyph from `edit` rather than the same one at another size — SHOWUP-158's
            // reference draws this one inline.
            case .pen:
                filled = false
                p = Path { b in
                    b.move(to: .init(x: 17, y: 3))
                    b.addArc(center: .init(x: 19, y: 5), radius: 2.83,
                             startAngle: .degrees(225), endAngle: .degrees(45), clockwise: false)
                    b.addLine(to: .init(x: 7.5, y: 20.5)); b.addLine(to: .init(x: 2, y: 22))
                    b.addLine(to: .init(x: 3.5, y: 16.5))
                    b.closeSubpath()
                    b.move(to: .init(x: 15, y: 5)); b.addLine(to: .init(x: 19, y: 9))
                }
            case .arrowLeft:
                filled = false
                p = Path { b in
                    b.move(to: .init(x: 19, y: 12)); b.addLine(to: .init(x: 5, y: 12))
                    b.move(to: .init(x: 12, y: 19)); b.addLine(to: .init(x: 5, y: 12))
                    b.addLine(to: .init(x: 12, y: 5))
                }
            case .arrowRight:
                filled = false
                p = Path { b in
                    b.move(to: .init(x: 5, y: 12)); b.addLine(to: .init(x: 19, y: 12))
                    b.move(to: .init(x: 12, y: 5)); b.addLine(to: .init(x: 19, y: 12))
                    b.addLine(to: .init(x: 12, y: 19))
                }
            case .close:
                filled = false
                p = Path { b in
                    b.move(to: .init(x: 18, y: 6)); b.addLine(to: .init(x: 6, y: 18))
                    b.move(to: .init(x: 6, y: 6)); b.addLine(to: .init(x: 18, y: 18))
                }
            case .check:
                filled = false
                p = Path { b in
                    b.move(to: .init(x: 20, y: 6)); b.addLine(to: .init(x: 9, y: 17))
                    b.addLine(to: .init(x: 4, y: 12))
                }
            // ── the media step (SHOWUP-161) ─────────────────────────────────
            //
            // All five copied from `components/shared.jsx` at its exact 24-grid geometry, like the
            // rest of the set and for the same reason: an icon redrawn from memory is a real icon,
            // faithfully drawn, and the wrong one -- which no test catches. The Kotlin twin carries
            // the identical coordinates.
            case .video:
                filled = false
                p = Path { b in
                    // polygon 23 7 -> 16 12 -> 23 17, the lens flare.
                    b.move(to: .init(x: 23, y: 7)); b.addLine(to: .init(x: 16, y: 12))
                    b.addLine(to: .init(x: 23, y: 17)); b.closeSubpath()
                    b.addRoundedRect(in: .init(x: 1, y: 5, width: 15, height: 14),
                                     cornerSize: .init(width: 2, height: 2))
                }
            case .mic:
                filled = false
                p = Path { b in
                    // The capsule is a 6x12 rect at radius 3 -- a rounded rect whose radius is half
                    // its width, which is a capsule exactly.
                    b.addRoundedRect(in: .init(x: 9, y: 2, width: 6, height: 12),
                                     cornerSize: .init(width: 3, height: 3))
                    // `M5 11 a7 7 0 0 0 14 0` -- the lower half of a circle centred (12,11) r 7.
                    b.move(to: .init(x: 5, y: 11))
                    b.addArc(center: .init(x: 12, y: 11), radius: 7,
                             startAngle: .degrees(180), endAngle: .degrees(0), clockwise: true)
                    b.move(to: .init(x: 12, y: 18)); b.addLine(to: .init(x: 12, y: 22))
                    b.move(to: .init(x: 8, y: 22)); b.addLine(to: .init(x: 16, y: 22))
                }
            // FILLED, not stroked. The design draws it as a solid polygon in every size it appears
            // at, the same way the provider marks are filled paths in the source.
            case .play:
                filled = true
                p = Path { b in
                    b.move(to: .init(x: 6, y: 4)); b.addLine(to: .init(x: 20, y: 12))
                    b.addLine(to: .init(x: 6, y: 20)); b.closeSubpath()
                }
            case .refresh:
                filled = false
                p = Path { b in
                    b.move(to: .init(x: 23, y: 4)); b.addLine(to: .init(x: 23, y: 10))
                    b.addLine(to: .init(x: 17, y: 10))
                    b.move(to: .init(x: 1, y: 20)); b.addLine(to: .init(x: 1, y: 14))
                    b.addLine(to: .init(x: 7, y: 14))
                    // Both 9-unit arcs run on the circle centred (12,12) -- solved from the SVG's
                    // endpoints rather than eyeballed, which is why the sweeps are the same 115.5
                    // degrees in opposite directions.
                    b.move(to: .init(x: 3.51, y: 9))
                    b.addArc(center: .init(x: 12, y: 12), radius: 9,
                             startAngle: .degrees(-160.5), endAngle: .degrees(-45), clockwise: true)
                    b.addLine(to: .init(x: 23, y: 10))
                    b.move(to: .init(x: 1, y: 14))
                    b.addLine(to: .init(x: 5.64, y: 18.36))
                    b.addArc(center: .init(x: 12, y: 12), radius: 9,
                             startAngle: .degrees(135), endAngle: .degrees(19.5), clockwise: false)
                }
            case .trash:
                filled = false
                p = Path { b in
                    b.move(to: .init(x: 3, y: 6)); b.addLine(to: .init(x: 21, y: 6))
                    // The can. Its lower corners are 2-unit rounds, drawn as quadratics with the
                    // control point at the corner the curve replaces -- indistinguishable from the
                    // SVG arc at every size this is drawn at, and far less arithmetic.
                    b.move(to: .init(x: 19, y: 6)); b.addLine(to: .init(x: 18, y: 20))
                    b.addQuadCurve(to: .init(x: 16, y: 22), control: .init(x: 18, y: 22))
                    b.addLine(to: .init(x: 8, y: 22))
                    b.addQuadCurve(to: .init(x: 6, y: 20), control: .init(x: 6, y: 22))
                    b.addLine(to: .init(x: 5, y: 6))
                    b.move(to: .init(x: 10, y: 11)); b.addLine(to: .init(x: 10, y: 17))
                    b.move(to: .init(x: 14, y: 11)); b.addLine(to: .init(x: 14, y: 17))
                    // The lid's handle, 1-unit rounds.
                    b.move(to: .init(x: 9, y: 6)); b.addLine(to: .init(x: 9, y: 4))
                    b.addQuadCurve(to: .init(x: 10, y: 3), control: .init(x: 9, y: 3))
                    b.addLine(to: .init(x: 14, y: 3))
                    b.addQuadCurve(to: .init(x: 15, y: 4), control: .init(x: 15, y: 3))
                    b.addLine(to: .init(x: 15, y: 6))
                }
            // The visibility band's mark (SHOWUP-154 callout 11). Feather's eye-off: the eye's
            // two arcs with the pupil, struck through corner to corner. Same 24 grid as the rest.
            case .eyeOff:
                filled = false
                p = Path { b in
                    b.move(to: .init(x: 17.94, y: 17.94))
                    b.addCurve(to: .init(x: 12, y: 20),
                               control1: .init(x: 16.23, y: 19.24), control2: .init(x: 14.15, y: 19.97))
                    b.addCurve(to: .init(x: 1, y: 12),
                               control1: .init(x: 5, y: 20), control2: .init(x: 1, y: 12))
                    b.addCurve(to: .init(x: 6.06, y: 6.06),
                               control1: .init(x: 2.24, y: 9.68), control2: .init(x: 3.97, y: 7.65))
                    b.move(to: .init(x: 9.9, y: 4.24))
                    b.addCurve(to: .init(x: 12, y: 4),
                               control1: .init(x: 10.59, y: 4.08), control2: .init(x: 11.29, y: 4))
                    b.addCurve(to: .init(x: 23, y: 12),
                               control1: .init(x: 19, y: 4), control2: .init(x: 23, y: 12))
                    b.addCurve(to: .init(x: 20.84, y: 15.19),
                               control1: .init(x: 22.39, y: 13.13), control2: .init(x: 21.68, y: 14.2))
                    b.move(to: .init(x: 14.12, y: 14.12))
                    b.addCurve(to: .init(x: 11.93, y: 15.1),
                               control1: .init(x: 13.55, y: 14.73), control2: .init(x: 12.76, y: 15.09))
                    b.addCurve(to: .init(x: 8.87, y: 12.04),
                               control1: .init(x: 10.24, y: 15.1), control2: .init(x: 8.87, y: 13.73))
                    b.addCurve(to: .init(x: 9.85, y: 9.85),
                               control1: .init(x: 8.88, y: 11.21), control2: .init(x: 9.24, y: 10.42))
                    b.move(to: .init(x: 1, y: 1))
                    b.addLine(to: .init(x: 23, y: 23))
                }
            case .shield:
                filled = false
                p = Path { b in
                    b.move(to: .init(x: 12, y: 22))
                    b.addCurve(to: .init(x: 20, y: 12), control1: .init(x: 12, y: 22), control2: .init(x: 20, y: 18))
                    b.addLine(to: .init(x: 20, y: 5)); b.addLine(to: .init(x: 12, y: 2))
                    b.addLine(to: .init(x: 4, y: 5)); b.addLine(to: .init(x: 4, y: 12))
                    b.addCurve(to: .init(x: 12, y: 22), control1: .init(x: 4, y: 18), control2: .init(x: 12, y: 22))
                    b.closeSubpath()
                }
            case .heart:
                filled = false; p = Self.heartPath
            case .heartFilled:
                filled = true; p = Self.heartPath
            // ── the notifications ask (SHOWUP-162) ───────────────────────────────
            //
            // From `components/shared.jsx` at its 24-grid geometry. `sparkles` IS NOT A LUCIDE
            // SPARKLE: the kit draws an eight-ray starburst, four axis rays and four diagonals,
            // not the familiar four-point twinkle. Copied as drawn.
            case .sparkles:
                filled = false
                p = Path { b in
                    for (from, to) in [
                        (CGPoint(x: 12, y: 3), CGPoint(x: 12, y: 6)),
                        (CGPoint(x: 12, y: 18), CGPoint(x: 12, y: 21)),
                        (CGPoint(x: 3, y: 12), CGPoint(x: 6, y: 12)),
                        (CGPoint(x: 18, y: 12), CGPoint(x: 21, y: 12)),
                        (CGPoint(x: 5.6, y: 5.6), CGPoint(x: 7.6, y: 7.6)),
                        (CGPoint(x: 16.4, y: 16.4), CGPoint(x: 18.4, y: 18.4)),
                        (CGPoint(x: 5.6, y: 18.4), CGPoint(x: 7.6, y: 16.4)),
                        (CGPoint(x: 16.4, y: 7.6), CGPoint(x: 18.4, y: 5.6)),
                    ] {
                        b.move(to: from); b.addLine(to: to)
                    }
                }
            case .messageCircle:
                filled = false
                p = Path { b in
                    b.move(to: .init(x: 21, y: 11.5))
                    b.addCurve(to: .init(x: 20.1, y: 15.3),
                               control1: .init(x: 21, y: 12.84), control2: .init(x: 20.69, y: 14.15))
                    b.addCurve(to: .init(x: 12.5, y: 20),
                               control1: .init(x: 18.66, y: 18.18), control2: .init(x: 15.72, y: 20))
                    b.addCurve(to: .init(x: 8.7, y: 19.1),
                               control1: .init(x: 11.18, y: 20), control2: .init(x: 9.88, y: 19.69))
                    b.addLine(to: .init(x: 3, y: 21))
                    b.addLine(to: .init(x: 4.9, y: 15.3))
                    b.addCurve(to: .init(x: 4, y: 11.5),
                               control1: .init(x: 4.31, y: 14.12), control2: .init(x: 4, y: 12.82))
                    b.addCurve(to: .init(x: 8.7, y: 3.9),
                               control1: .init(x: 4, y: 8.28), control2: .init(x: 5.82, y: 5.34))
                    b.addCurve(to: .init(x: 12.5, y: 3),
                               control1: .init(x: 9.85, y: 3.31), control2: .init(x: 11.16, y: 3))
                    b.addLine(to: .init(x: 13, y: 3))
                    b.addCurve(to: .init(x: 21, y: 11),
                               control1: .init(x: 17.4, y: 3.25), control2: .init(x: 20.75, y: 6.6))
                    b.closeSubpath()
                }
            case .clock:
                filled = false
                p = Path { b in
                    b.addEllipse(in: .init(x: 3, y: 3, width: 18, height: 18))
                    b.move(to: .init(x: 12, y: 7))
                    b.addLine(to: .init(x: 12, y: 12))
                    b.addLine(to: .init(x: 15, y: 14))
                }
            case .pencil:
                filled = false
                p = Path { b in
                    b.move(to: .init(x: 11, y: 4)); b.addLine(to: .init(x: 4, y: 4))
                    b.addCurve(to: .init(x: 2, y: 6), control1: .init(x: 2.9, y: 4), control2: .init(x: 2, y: 4.9))
                    b.addLine(to: .init(x: 2, y: 20))
                    b.addCurve(to: .init(x: 4, y: 22), control1: .init(x: 2, y: 21.1), control2: .init(x: 2.9, y: 22))
                    b.addLine(to: .init(x: 18, y: 22))
                    b.addCurve(to: .init(x: 20, y: 20), control1: .init(x: 19.1, y: 22), control2: .init(x: 20, y: 21.1))
                    b.addLine(to: .init(x: 20, y: 13))
                    b.move(to: .init(x: 18.5, y: 2.5))
                    b.addCurve(to: .init(x: 21.5, y: 5.5), control1: .init(x: 19.3, y: 1.7), control2: .init(x: 22.3, y: 2.5))
                    b.addLine(to: .init(x: 12, y: 15)); b.addLine(to: .init(x: 8, y: 16))
                    b.addLine(to: .init(x: 9, y: 12)); b.closeSubpath()
                }
            case .bell:
                filled = false
                p = Path { b in
                    b.move(to: .init(x: 18, y: 8))
                    // `a6 6 0 1 0-12 0` -- the large-arc flag is what makes this the TOP half of
                    // the circle rather than the bottom, and it is the difference between a bell
                    // and a bowl.
                    b.addArc(center: .init(x: 12, y: 8), radius: 6,
                             startAngle: .degrees(0), endAngle: .degrees(180), clockwise: true)
                    b.addCurve(to: .init(x: 3, y: 17),
                               control1: .init(x: 6, y: 15), control2: .init(x: 3, y: 17))
                    b.addLine(to: .init(x: 21, y: 17))
                    b.addCurve(to: .init(x: 18, y: 8),
                               control1: .init(x: 21, y: 17), control2: .init(x: 18, y: 15))
                    // The clapper, a separate subpath so it is not joined to the dome.
                    b.move(to: .init(x: 13.73, y: 21))
                    b.addCurve(to: .init(x: 11.98, y: 22.03),
                               control1: .init(x: 13.37, y: 21.64), control2: .init(x: 12.7, y: 22.03))
                    b.addCurve(to: .init(x: 10.27, y: 21),
                               control1: .init(x: 11.26, y: 22.03), control2: .init(x: 10.6, y: 21.64))
                }
            case .phoneCall:
                // The handset plus the two signal arcs. Drawn as arc SWEEPS rather than as the
                // source's `a` commands: the geometry is the same and an arc is the one path
                // command whose endpoint form is easy to get subtly wrong in two languages.
                filled = false
                p = Path { b in
                    b.addPath(Self.phonePath)
                    b.addArc(center: .init(x: 19.05, y: 8.95), radius: 5,
                             startAngle: .degrees(-90), endAngle: .degrees(-29), clockwise: false)
                    b.addArc(center: .init(x: 23.05, y: 8.94), radius: 9,
                             startAngle: .degrees(-90), endAngle: .degrees(-29), clockwise: false)
                }
            case .whatsApp:
                filled = false
                p = Path { b in
                    // The bubble is `messageCircle`'s outline exactly -- one shape, two uses --
                    // with the handset inside it instead of nothing.
                    b.move(to: .init(x: 21, y: 11.5))
                    b.addCurve(to: .init(x: 20.1, y: 15.3),
                               control1: .init(x: 21, y: 12.83), control2: .init(x: 20.69, y: 14.14))
                    b.addCurve(to: .init(x: 12.5, y: 20),
                               control1: .init(x: 18.66, y: 18.18), control2: .init(x: 15.72, y: 20))
                    b.addCurve(to: .init(x: 8.7, y: 19.1),
                               control1: .init(x: 11.17, y: 20), control2: .init(x: 9.86, y: 19.69))
                    b.addLine(to: .init(x: 3, y: 21))
                    b.addLine(to: .init(x: 4.9, y: 15.3))
                    b.addCurve(to: .init(x: 4, y: 11.5),
                               control1: .init(x: 4.31, y: 14.14), control2: .init(x: 4, y: 12.83))
                    b.addCurve(to: .init(x: 8.7, y: 3.9),
                               control1: .init(x: 4, y: 8.28), control2: .init(x: 5.82, y: 5.34))
                    b.addCurve(to: .init(x: 12.5, y: 3),
                               control1: .init(x: 9.86, y: 3.31), control2: .init(x: 11.17, y: 3))
                    b.addLine(to: .init(x: 13, y: 3))
                    b.addCurve(to: .init(x: 21, y: 11),
                               control1: .init(x: 17.5, y: 3.25), control2: .init(x: 20.75, y: 6.5))
                    b.addLine(to: .init(x: 21, y: 11.5))
                    b.closeSubpath()

                    b.move(to: .init(x: 9.4, y: 8.2))
                    b.addCurve(to: .init(x: 8.2, y: 9.6),
                               control1: .init(x: 8.8, y: 8.2), control2: .init(x: 8.2, y: 8.8))
                    b.addCurve(to: .init(x: 9.2, y: 12.4),
                               control1: .init(x: 8.2, y: 10.9), control2: .init(x: 9.1, y: 12.2))
                    b.addCurve(to: .init(x: 13.7, y: 16.4),
                               control1: .init(x: 9.4, y: 12.6), control2: .init(x: 11, y: 15.3))
                    b.addCurve(to: .init(x: 15.4, y: 16.6),
                               control1: .init(x: 14.4, y: 16.7), control2: .init(x: 15, y: 16.7))
                    b.addCurve(to: .init(x: 17, y: 15.4),
                               control1: .init(x: 15.9, y: 16.5), control2: .init(x: 16.8, y: 16))
                    b.addCurve(to: .init(x: 17.1, y: 14.2),
                               control1: .init(x: 17.2, y: 14.8), control2: .init(x: 17.2, y: 14.3))
                    b.addCurve(to: .init(x: 16.6, y: 13.9),
                               control1: .init(x: 17.1, y: 14.1), control2: .init(x: 16.9, y: 14))
                    b.addLine(to: .init(x: 15.2, y: 13.2))
                    b.addCurve(to: .init(x: 14.7, y: 13.3),
                               control1: .init(x: 15, y: 13.1), control2: .init(x: 14.8, y: 13.2))
                    b.addLine(to: .init(x: 14.1, y: 14.1))
                    b.addCurve(to: .init(x: 13.6, y: 14.2),
                               control1: .init(x: 14, y: 14.2), control2: .init(x: 13.8, y: 14.3))
                    b.addCurve(to: .init(x: 11.7, y: 12.9),
                               control1: .init(x: 12.9, y: 13.9), control2: .init(x: 12.2, y: 13.5))
                    b.addCurve(to: .init(x: 10.7, y: 11.5),
                               control1: .init(x: 11.3, y: 12.5), control2: .init(x: 10.9, y: 12))
                    b.addCurve(to: .init(x: 10.8, y: 11),
                               control1: .init(x: 10.6, y: 11.3), control2: .init(x: 10.7, y: 11.1))
                    b.addLine(to: .init(x: 11.3, y: 10.4))
                    b.addCurve(to: .init(x: 11.4, y: 10),
                               control1: .init(x: 11.4, y: 10.3), control2: .init(x: 11.4, y: 10.1))
                    b.addLine(to: .init(x: 10.8, y: 8.5))
                    b.addCurve(to: .init(x: 10.2, y: 8),
                               control1: .init(x: 10.6, y: 8), control2: .init(x: 10.4, y: 8))
                    b.closeSubpath()
                }
            case .alertCircle:
                // `circle r10` + a stem and a dot. The dot is a zero-length round-capped line,
                // which is how the source authors it (`x1="12" y1="16" x2="12.01" y2="16"`) and
                // what makes it a dot rather than a second stem.
                filled = false
                p = Path { b in
                    b.addEllipse(in: .init(x: 2, y: 2, width: 20, height: 20))
                    b.move(to: .init(x: 12, y: 8)); b.addLine(to: .init(x: 12, y: 12))
                    b.move(to: .init(x: 12, y: 16)); b.addLine(to: .init(x: 12.01, y: 16))
                }
            // ── added for the location ask (SHOWUP-165) ───────────────────────────
            case .compass:
                // `circle 12,12 r10` + `polygon 16.24 7.76 14.12 14.12 7.76 16.24 9.88 9.88`.
                filled = false
                p = Path { b in
                    b.addEllipse(in: .init(x: 2, y: 2, width: 20, height: 20))
                    b.move(to: .init(x: 16.24, y: 7.76))
                    b.addLine(to: .init(x: 14.12, y: 14.12))
                    b.addLine(to: .init(x: 7.76, y: 16.24))
                    b.addLine(to: .init(x: 9.88, y: 9.88))
                    b.closeSubpath()
                }
            case .mapPin:
                // `M21 10c0 7-9 13-9 13s-9-6-9-13a9 9 0 0 1 18 0z` + `circle 12,10 r3`.
                filled = false
                p = Path { b in
                    b.move(to: .init(x: 21, y: 10))
                    b.addCurve(to: .init(x: 12, y: 23),
                               control1: .init(x: 21, y: 17), control2: .init(x: 12, y: 23))
                    b.addCurve(to: .init(x: 3, y: 10),
                               control1: .init(x: 12, y: 23), control2: .init(x: 3, y: 17))
                    // a9 9 0 0 1 18 0 — the TOP half, left to right; the same arc the lock's
                    // shackle draws.
                    b.addArc(center: .init(x: 12, y: 10), radius: 9,
                             startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
                    b.closeSubpath()
                    b.addEllipse(in: .init(x: 9, y: 7, width: 6, height: 6))
                }
            case .navigation:
                // `polygon 3 11 22 2 13 21 11 13`.
                filled = false
                p = Path { b in
                    b.move(to: .init(x: 3, y: 11))
                    b.addLine(to: .init(x: 22, y: 2))
                    b.addLine(to: .init(x: 13, y: 21))
                    b.addLine(to: .init(x: 11, y: 13))
                    b.closeSubpath()
                }
            case .users:
                // `M17 21v-2a4 4 0 0 0-4-4H5a4 4 0 0 0-4 4v2` + `circle 9,7 r4` +
                // `M23 21v-2a4 4 0 0 0-3-3.87` + `M16 3.13a4 4 0 0 1 0 7.75`.
                //
                // SVG names an arc by its end, SwiftUI by its centre; each centre is the one the SVG
                // flags pick (the Kotlin twin shows the working). `clockwise` is in SwiftUI's
                // flipped sense: `true` runs the angle DOWN on a y-down canvas, which is SVG's
                // sweep 0; `false` runs it up, which is sweep 1.
                filled = false
                p = Path { b in
                    b.move(to: .init(x: 17, y: 21))
                    b.addLine(to: .init(x: 17, y: 19))
                    b.addArc(center: .init(x: 13, y: 19), radius: 4,
                             startAngle: .degrees(0), endAngle: .degrees(-90), clockwise: true)
                    b.addLine(to: .init(x: 5, y: 15))
                    b.addArc(center: .init(x: 5, y: 19), radius: 4,
                             startAngle: .degrees(270), endAngle: .degrees(180), clockwise: true)
                    b.addLine(to: .init(x: 1, y: 21))
                    b.addEllipse(in: .init(x: 5, y: 3, width: 8, height: 8))
                    b.move(to: .init(x: 23, y: 21))
                    b.addLine(to: .init(x: 23, y: 19))
                    b.addArc(center: .init(x: 19, y: 19), radius: 4,
                             startAngle: .degrees(0), endAngle: .degrees(-75.51), clockwise: true)
                    b.move(to: .init(x: 16, y: 3.13))
                    b.addArc(center: .init(x: 15.0078, y: 7.005), radius: 4,
                             startAngle: .degrees(-75.64), endAngle: .degrees(75.64), clockwise: false)
                }
            case .home:
                // `M3 12 12 3l9 9` + `M5 10v10h14V10` — the roof, then the open-topped walls.
                filled = false
                p = Path { b in
                    b.move(to: .init(x: 3, y: 12))
                    b.addLine(to: .init(x: 12, y: 3))
                    b.addLine(to: .init(x: 21, y: 12))
                    b.move(to: .init(x: 5, y: 10))
                    b.addLine(to: .init(x: 5, y: 20))
                    b.addLine(to: .init(x: 19, y: 20))
                    b.addLine(to: .init(x: 19, y: 10))
                }
            case .search:
                // `circle 11,11 r7` + `line 21,21 16.65,16.65`.
                filled = false
                p = Path { b in
                    b.addEllipse(in: CGRect(x: 4, y: 4, width: 14, height: 14))
                    b.move(to: .init(x: 16.65, y: 16.65))
                    b.addLine(to: .init(x: 21, y: 21))
                }
            case .zap:
                filled = false
                p = Self.zapPath
            case .settings:
                // `circle 12,12 r3` + the gear's outline.
                filled = false
                var gear = Self.gearPath
                gear.addEllipse(in: CGRect(x: 9, y: 9, width: 6, height: 6))
                p = gear
            case .flame:
                filled = false
                p = Self.flamePath
            case .filter:
                filled = false
                p = Self.filterPath
            case .send:
                filled = false
                p = Self.sendPath
            case .shieldCheck:
                filled = false
                p = Self.shieldCheckPath
            case .user:
                filled = false
                p = Self.userPath
            case .star:
                filled = false
                p = Self.starPath
            case .gift:
                filled = false
                p = Self.giftPath
            case .pause:
                filled = false
                p = Self.pausePath
            case .globe:
                filled = false
                p = Self.globePath
            case .bookOpen:
                filled = false
                p = Self.bookOpenPath
            case .faith:
                filled = false
                p = Self.faithPath
            case .vote:
                filled = false
                p = Self.votePath
            case .wine:
                filled = false
                p = Self.winePath
            case .cigarette:
                filled = false
                p = Self.cigarettePath
            case .leaf:
                filled = false
                p = Self.leafPath
            case .copy:
                filled = false
                p = Self.copyPath
            case .share:
                filled = false
                p = Self.sharePath
            case .hourglass:
                filled = false
                p = Self.hourglassPath
            case .binoculars:
                filled = false
                p = Self.binocularsPath
            case .frown:
                filled = false
                p = Self.frownPath
            case .coffee:
                filled = false
                p = Self.coffeePath
            case .walking:
                filled = false
                p = Self.walkingPath
            case .hand:
                filled = false
                p = Self.handPath
            case .shieldAlert:
                filled = false
                p = Self.shieldAlertPath
            case .smile:
                filled = false
                p = Self.smilePath
            case .userX:
                filled = false
                p = Self.userXPath
            case .sun:
                filled = false
                p = Self.sunPath
            case .butterfly:
                filled = false
                p = Self.butterflyPath
            case .flag:
                filled = false
                p = Self.flagPath
            case .ear:
                filled = false
                p = Self.earPath
            case .lightbulb:
                filled = false
                p = Self.lightbulbPath
            case .eye:
                filled = false
                p = Self.eyePath
            case .phone:
                filled = false
                p = Self.phonePath
            case .apple:
                filled = true; p = Self.applePath
            case .google:
                // The four-colour G, drawn as four fills. It ignores `tint` by design — recolouring
                // it is the thing the branding guidelines forbid most explicitly.
                ctx.fill(Self.googleBlue.applying(t), with: .color(Color(hex: 0x4285F4)))
                ctx.fill(Self.googleGreen.applying(t), with: .color(Color(hex: 0x34A853)))
                ctx.fill(Self.googleYellow.applying(t), with: .color(Color(hex: 0xFBBC05)))
                ctx.fill(Self.googleRed.applying(t), with: .color(Color(hex: 0xEA4335)))
                return
            case .facebook:
                filled = true; p = Self.facebookPath
            }
            let scaled = p.applying(t)
            if filled {
                ctx.fill(scaled, with: .color(tint))
                if fillAndStroke {
                    ctx.stroke(scaled, with: .color(tint), style: StrokeStyle(lineWidth: stroke, lineCap: .round, lineJoin: .round))
                }
            } else {
                ctx.stroke(scaled, with: .color(tint), style: StrokeStyle(lineWidth: stroke, lineCap: .round, lineJoin: .round))
            }
        }
        .frame(width: size, height: size)
    }

    /// On the same 24-unit grid as every other icon here. Hoisted to a static because the
    /// headline's trailing mark rasterises it through UIKit -- one copy of the geometry, drawn two
    /// ways, so the two cannot drift.
    /// `polygon 13 2 3 14 12 14 11 22 21 10 12 10 13 2` -- the Instant tab's `zap`.
    static let zapPath = SVGPath.parse("M13 2L3 14L12 14L11 22L21 10L12 10L13 2Z")

    /// The Settings tab's gear outline; its centre is the `circle 12,12 r3` drawn beside it.
    static let gearPath = SVGPath.parse(
        "M19.4 15a1.65 1.65 0 0 0 .33 1.82l.06.06a2 2 0 0 1-2.83 2.83l-.06-.06a1.65 1.65 0 0 0-1.82-.33 " +
        "1.65 1.65 0 0 0-1 1.51V21a2 2 0 0 1-4 0v-.09A1.65 1.65 0 0 0 9 19.4a1.65 1.65 0 0 0-1.82.33l-.06.06" +
        "a2 2 0 0 1-2.83-2.83l.06-.06a1.65 1.65 0 0 0 .33-1.82 1.65 1.65 0 0 0-1.51-1H3a2 2 0 0 1 0-4h.09" +
        "A1.65 1.65 0 0 0 4.6 9a1.65 1.65 0 0 0-.33-1.82l-.06-.06a2 2 0 0 1 2.83-2.83l.06.06a1.65 1.65 0 0 0 " +
        "1.82.33H9a1.65 1.65 0 0 0 1-1.51V3a2 2 0 0 1 4 0v.09a1.65 1.65 0 0 0 1 1.51 1.65 1.65 0 0 0 " +
        "1.82-.33l.06-.06a2 2 0 0 1 2.83 2.83l-.06.06a1.65 1.65 0 0 0-.33 1.82V9c.36.16.66.42.88.74.22.32" +
        ".34.7.34 1.09 0 .39-.12.77-.34 1.09-.22.32-.52.58-.88.74z"
    )

    /// Motivation's `flame` (Short-term fun).
    /// `filter`.
    static let filterPath = SVGPath.parse("M22 3L2 3L10 12.46L10 19L14 21L14 12.46L22 3Z")
    /// `send`.
    static let sendPath = SVGPath.parse("M22 2L11 13M22 2L15 22L11 13L2 9L22 2Z")
    /// `shield-check`.
    static let shieldCheckPath = SVGPath.parse("M12 2L4 5V11C4 16 7.4 20.5 12 22C16.6 20.5 20 16 20 11V5L12 2ZM9 12L11 14L15 10")
    /// `user`.
    static let userPath = SVGPath.parse("M20 21v-2a4 4 0 0 0-4-4H8a4 4 0 0 0-4 4v2M16 7a4 4 0 1 1-8 0a4 4 0 1 1 8 0Z")
    /// `star`.
    static let starPath = SVGPath.parse("M12 2L15.09 8.26L22 9.27L17 14.14L18.18 21.02L12 17.77L5.82 21.02L7 14.14L2 9.27L8.91 8.26L12 2Z")
    /// `gift`.
    static let giftPath = SVGPath.parse("M20 12L20 22L4 22L4 12M2 7H22V12H2ZM12 22L12 7M12 7H7.5a2.5 2.5 0 1 1 0-5C11 2 12 7 12 7ZM12 7h4.5a2.5 2.5 0 0 0 0-5C13 2 12 7 12 7Z")
    /// `pause`.
    static let pausePath = SVGPath.parse("M6 4H10V20H6ZM14 4H18V20H14Z")
    /// `globe`.
    static let globePath = SVGPath.parse("M22 12a10 10 0 1 1-20 0a10 10 0 1 1 20 0ZM2 12L22 12M12 2a15.3 15.3 0 0 1 4 10 15.3 15.3 0 0 1-4 10 15.3 15.3 0 0 1-4-10 15.3 15.3 0 0 1 4-10Z")
    /// `book-open`.
    static let bookOpenPath = SVGPath.parse("M2 4h6a4 4 0 0 1 4 4v12a3 3 0 0 0-3-3H2ZM22 4h-6a4 4 0 0 0-4 4v12a3 3 0 0 1 3-3h7Z")
    /// `faith`.
    static let faithPath = SVGPath.parse("M12 3L12 21M7 9L17 9")
    /// `vote`.
    static let votePath = SVGPath.parse("M3 19h18M5 19V9l7-5 7 5v10M9 14L11 16L15 12")
    /// `wine`.
    static let winePath = SVGPath.parse("M7 3h10l-1 6a4 4 0 0 1-8 0ZM12 13L12 20M8 20L16 20")
    /// `cigarette`.
    static let cigarettePath = SVGPath.parse("M3 12H15a1 1 0 0 1 1 1V15a1 1 0 0 1-1 1H3a1 1 0 0 1-1-1V13a1 1 0 0 1 1-1ZM6 12L6 16M18 8c0-2 1-3 2-3M22 8c0-2-1-3-2-3M18 12L22 12M18 16L22 16")
    /// `leaf`.
    static let leafPath = SVGPath.parse("M11 20A7 7 0 0 1 9.8 6.1C15.5 5 17 4.48 19.2 2c1 3.5.5 8-3 11-2.5 2.5-6 2.5-7.5 1M2 21c0-3 1.85-5.36 5.08-6")
    static let flamePath = SVGPath.parse(
        "M8.5 14.5A2.5 2.5 0 0 0 11 12c0-1.38-.5-2-1-3-1.072-2.143-.224-4.054 2-6 .5 2.5 2 4.9 4 6.5 2 " +
        "1.6 3 3.5 3 5.5a7 7 0 1 1-14 0c0-1.153.433-2.294 1-3a2.5 2.5 0 0 0 2.5 2.5z"
    )
    // The Date screen's (SHOWUP-193), from `components/shared.jsx` as path data, VERBATIM -- the same
    // strings as Android's `KitPaths`; circles and rects written as path commands.
    /// `rect 9,9 13x13 rx2` and the back sheet's path.
    static let copyPath = SVGPath.parse(
        "M11 9H20A2 2 0 0 1 22 11V20A2 2 0 0 1 20 22H11A2 2 0 0 1 9 20V11A2 2 0 0 1 11 9Z" +
        "M5 15H4a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v1"
    )
    /// Three circles r3 and the two links.
    static let sharePath = SVGPath.parse(
        "M21 5A3 3 0 1 1 15 5A3 3 0 1 1 21 5ZM9 12A3 3 0 1 1 3 12A3 3 0 1 1 9 12Z" +
        "M21 19A3 3 0 1 1 15 19A3 3 0 1 1 21 19ZM8.59 13.51L15.42 17.49M15.41 6.51L8.59 10.49"
    )
    static let hourglassPath = SVGPath.parse("M6 3h12M6 21h12M6 3c0 4 4 7 6 9 2-2 6-5 6-9M6 21c0-4 4-7 6-9 2 2 6 5 6 9")
    /// Two `rect 6x13 rx3` at x 3 and 15, the bridge path, and `line 9,13.5 15,13.5`.
    static let binocularsPath = SVGPath.parse(
        "M6 7A3 3 0 0 1 9 10V17A3 3 0 0 1 6 20A3 3 0 0 1 3 17V10A3 3 0 0 1 6 7Z" +
        "M18 7A3 3 0 0 1 21 10V17A3 3 0 0 1 18 20A3 3 0 0 1 15 17V10A3 3 0 0 1 18 7Z" +
        "M9 6.5a1.5 1.5 0 0 1 3 0v3.5M15 6.5a1.5 1.5 0 0 0-3 0M9 13.5L15 13.5"
    )
    /// `circle 12,12 r10`, the mouth, and the two eye dots (zero-length lines under a round cap).
    static let frownPath = SVGPath.parse(
        "M22 12A10 10 0 1 1 2 12A10 10 0 1 1 22 12ZM16 16s-1.5-2-4-2-4 2-4 2M9 9.2L9.01 9.2M15 9.2L15.01 9.2"
    )
    /// The cup and its handle, and the three steam `line`s at x 6, 10 and 14.
    static let coffeePath = SVGPath.parse("M18 8h1a4 4 0 0 1 0 8h-1M2 8h16v9a4 4 0 0 1-4 4H6a4 4 0 0 1-4-4V8zM6 1L6 4M10 1L10 4M14 1L14 4")
    /// `walking` (SHOWUP-194): the head (`circle 13,4 r1.7`), the body, the two legs and the two arms --
    /// the same string as Android's `KitPaths.walking`.
    static let walkingPath = SVGPath.parse(
        "M14.7 4A1.7 1.7 0 1 1 11.3 4A1.7 1.7 0 1 1 14.7 4ZM13 6v6M13 12l3 4v5M13 12l-3 4-1 5M13 8l4 1.2M13 8l-3-1"
    )

    /// `hand` (SHOWUP-197): four paths, the same string as Android's `KitPaths.hand`.
    static let handPath = SVGPath.parse(
        "M18 11V6a2 2 0 0 0-2-2 2 2 0 0 0-2 2M14 10V4a2 2 0 0 0-2-2 2 2 0 0 0-2 2v2M10 10.5V6a2 2 0 0 0-2-2 2 2 0 0 0-2 2v8" +
        "M18 8a2 2 0 1 1 4 0v6a8 8 0 0 1-8 8h-2c-2.8 0-4.5-.86-5.99-2.34l-3.6-3.6a2 2 0 0 1 2.83-2.82L7 15"
    )
    /// `shield-alert`: the shield, the bar and the dot (`line 12,15.5 12.01,15.5` under a round cap), the same
    /// string as Android's `KitPaths.shieldAlert`.
    static let shieldAlertPath = SVGPath.parse("M12 2L4 5V11C4 16 7.4 20.5 12 22C16.6 20.5 20 16 20 11V5L12 2ZM12 8L12 12M12 15.5L12.01 15.5")
    /// `smile` (SHOWUP-198): the face, the mouth and the two eye dots (zero-length lines under a round cap).
    static let smilePath = SVGPath.parse(
        "M22 12A10 10 0 1 1 2 12A10 10 0 1 1 22 12ZM8 14s1.5 2 4 2 4-2 4-2M9 9.2L9.01 9.2M15 9.2L15.01 9.2"
    )
    /// `user-x`: the shoulders, the head (`circle 9,7 r4`) and the cross.
    static let userXPath = SVGPath.parse(
        "M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2M13 7A4 4 0 1 1 5 7A4 4 0 1 1 13 7ZM17 8L22 13M22 8L17 13"
    )
    /// `sun`: the disc (`circle 12,12 r4`) and the eight rays. Review 01's; the same string as Android's `KitPaths.sun`.
    static let sunPath = SVGPath.parse(
        "M16 12A4 4 0 1 1 8 12A4 4 0 1 1 16 12ZM12 2v2M12 20v2M4.93 4.93l1.41 1.41M17.66 17.66l1.41 1.41M2 12h2M20 12h2"
            + "M4.93 19.07l1.41-1.41M17.66 6.34l1.41-1.41"
    )
    /// `butterfly`: the body and the two wings.
    static let butterflyPath = SVGPath.parse(
        "M12 7v11M12 9C10.5 5.5 7 4 4.5 5.5S3 10 6 11c-3 1-3.5 4.5-1 6s5.5-.5 7-3.5"
            + "M12 9c1.5-3.5 5-5 7.5-3.5S21 10 18 11c3 1 3.5 4.5 1 6s-5.5-.5-7-3.5"
    )
    /// `flag`: the pennant and the pole (`line 4,22 -> 4,15`).
    static let flagPath = SVGPath.parse("M4 15s1-1 4-1 5 2 8 2 4-1 4-1V3s-1 1-4 1-5-2-8-2-4 1-4 1zM4 22L4 15")
    /// `ear`: the outer ear and the inner curl.
    static let earPath = SVGPath.parse(
        "M6 8.5a6.5 6.5 0 1 1 13 0c0 6-6 6-6 10a3.5 3.5 0 0 1-7 0v-1M6.5 12.5a3.5 3.5 0 1 1 7 0c0 1.6-1 2.4-1.5 3"
    )
    /// `lightbulb`: the base lines and the bulb.
    static let lightbulbPath = SVGPath.parse("M9 18h6M10 22h4M12 2a7 7 0 0 0-4 12.74V17h8v-2.26A7 7 0 0 0 12 2z")
    /// `eye`: the lid and the pupil (`circle 12,12 r3`).
    static let eyePath = SVGPath.parse("M1 12s4-8 11-8 11 8 11 8-4 8-11 8-11-8-11-8zM15 12A3 3 0 1 1 9 12A3 3 0 1 1 15 12Z")

    /// How far a mark's ink is from the centre of its artboard, in 24-grid units.
    ///
    /// Only the provider logos are handled: they are the only marks ever shown standing alone.
    /// Anything else returns zero, so an un-tabulated icon is drawn exactly as authored rather
    /// than nudged by a guess.
    static func inkOffset(_ icon: BrandIcon) -> CGPoint {
        let paths: [Path]
        switch icon {
        case .apple: paths = [applePath]
        case .facebook: paths = [facebookPath]
        case .google: paths = [googleBlue, googleGreen, googleYellow, googleRed]
        default: return .zero
        }
        let box = paths.map(\.boundingRect).reduce(CGRect.null) { $0.union($1) }
        guard !box.isNull, !box.isEmpty else { return .zero }
        return CGPoint(x: 12 - box.midX, y: 12 - box.midY)
    }

    /// `heart` / `heart-filled` from `components/shared.jsx`: one path, drawn two ways.
    ///
    /// `M20.84 4.61 a5.5 5.5 0 0 0-7.78 0 L12 5.67 l-1.06-1.06 a5.5 5.5 0 0 0-7.78 7.78 l1.06 1.06
    /// L12 21.23 l7.78-7.78 1.06-1.06 a5.5 5.5 0 0 0 0-7.78z`
    ///
    /// THE THREE ARCS ARE NOT THE SAME ARC. A chord of length c across radius r subtends
    /// 2 asin(c/2r):
    ///
    ///   arc 1  (20.84, 4.61) to (13.06, 4.61)   chord 7.78 = 5.5 root 2   ->  90 degrees
    ///   arc 2  (10.94, 4.61) to (3.16, 12.39)   chord 11.0 = 2r           -> 180, a semicircle
    ///   arc 3  (20.84, 12.39) to (20.84, 4.61)  chord 7.78                ->  90 degrees
    ///
    /// Arcs 1 and 3 are two pieces of ONE circle, the right lobe centred (16.95, 8.50), separated
    /// in the path by the notch and the point; arc 2 is the left lobe, centred on its own chord's
    /// midpoint (7.05, 8.50) because that is where a semicircle's centre is. Both radii are 5.5.
    ///
    /// REPLACED A HAND-DRAWN ONE. The previous path was neither of the kit's two hearts -- it was
    /// filled, which is `heart-filled`, but drawn from memory. The notifications ask needs the
    /// stroked outline, so both are now the kit's own path under the kit's own names.
    static let heartPath = Path { b in
        b.move(to: .init(x: 20.84, y: 4.61))
        // Right lobe, over the top: anticlockwise from -45 to -135 degrees.
        b.addArc(center: .init(x: 16.95, y: 8.50), radius: 5.5,
                 startAngle: .degrees(-45), endAngle: .degrees(-135), clockwise: true)
        b.addLine(to: .init(x: 12, y: 5.67))
        b.addLine(to: .init(x: 10.94, y: 4.61))
        // Left lobe: a true semicircle, -45 to 135 the long way round the top.
        b.addArc(center: .init(x: 7.05, y: 8.50), radius: 5.5,
                 startAngle: .degrees(-45), endAngle: .degrees(135), clockwise: true)
        b.addLine(to: .init(x: 4.22, y: 13.45))
        b.addLine(to: .init(x: 12, y: 21.23))
        b.addLine(to: .init(x: 19.78, y: 13.45))
        b.addLine(to: .init(x: 20.84, y: 12.39))
        // The right lobe's outer side, closing back to the start.
        b.addArc(center: .init(x: 16.95, y: 8.50), radius: 5.5,
                 startAngle: .degrees(45), endAngle: .degrees(-45), clockwise: true)
        b.closeSubpath()
    }

    /// The same path, rasterised through UIKit for use as a text attachment.
    ///
    /// Deliberately NOT ImageRenderer: that is @MainActor, `updateUIView` is not annotated as such
    /// in the Swift 5 language mode this target builds in, and the resulting isolation error would
    /// only surface on the Mac. UIGraphicsImageRenderer has no such constraint.
    static func filledImage(_ path: Path, size: CGFloat, tint: UIColor) -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: size, height: size)).image { _ in
            let scaled = path.applying(CGAffineTransform(scaleX: size / 24, y: size / 24))
            tint.setFill()
            UIBezierPath(cgPath: scaled.cgPath).fill()
        }
    }

    static let phonePath = Path { b in
        b.move(to: .init(x: 22, y: 16.92)); b.addLine(to: .init(x: 22, y: 19.92))
        b.addCurve(to: .init(x: 19.82, y: 21.92), control1: .init(x: 22, y: 21.02), control2: .init(x: 20.92, y: 21.99))
        b.addCurve(to: .init(x: 11.19, y: 18.85), control1: .init(x: 16.7, y: 21.6), control2: .init(x: 13.7, y: 20.6))
        b.addCurve(to: .init(x: 5.19, y: 12.85), control1: .init(x: 8.85, y: 17.25), control2: .init(x: 6.87, y: 15.27))
        b.addCurve(to: .init(x: 2.12, y: 4.18), control1: .init(x: 3.43, y: 10.3), control2: .init(x: 2.44, y: 7.3))
        b.addCurve(to: .init(x: 4.11, y: 2), control1: .init(x: 2.05, y: 3.08), control2: .init(x: 3.01, y: 2))
        b.addLine(to: .init(x: 7.11, y: 2))
        b.addCurve(to: .init(x: 9.11, y: 3.72), control1: .init(x: 8.11, y: 2), control2: .init(x: 8.98, y: 2.72))
        b.addCurve(to: .init(x: 9.83, y: 6.53), control1: .init(x: 9.24, y: 4.68), control2: .init(x: 9.48, y: 5.62))
        b.addCurve(to: .init(x: 9.38, y: 8.64), control1: .init(x: 10.06, y: 7.24), control2: .init(x: 9.86, y: 8.02))
        b.addLine(to: .init(x: 8.09, y: 9.91))
        b.addCurve(to: .init(x: 14.09, y: 15.91), control1: .init(x: 9.53, y: 12.36), control2: .init(x: 11.64, y: 14.47))
        b.addLine(to: .init(x: 15.36, y: 14.64))
        b.addCurve(to: .init(x: 17.47, y: 14.19), control1: .init(x: 15.98, y: 14.16), control2: .init(x: 16.76, y: 13.96))
        b.addCurve(to: .init(x: 20.28, y: 14.91), control1: .init(x: 18.38, y: 14.54), control2: .init(x: 19.32, y: 14.78))
        b.addCurve(to: .init(x: 22, y: 16.92), control1: .init(x: 21.29, y: 15.05), control2: .init(x: 22, y: 15.92))
        b.closeSubpath()
    }

    // The Apple mark, on the 24 grid, in two subpaths: the body and the leaf.
    //
    // REDRAWN 11 September 2026, because the previous one was not the Apple logo. It was a
    // hand-drawn approximation and it showed: the body had no bite, the shoulders were square,
    // and the leaf sat as a lens floating clear of the fruit. On a 16pt mark inside a black pill
    // it read as a smudge.
    //
    // Apple's Sign in with Apple guidelines say the mark may be scaled but not redrawn, so the
    // one thing this must not be is somebody's impression of an apple. Same geometry as
    // `applePath()` in WelcomeShell.kt, and the same argument as Google's G beside it.
    //
    // Two subpaths, non-zero winding. The bite is not a hole to be subtracted -- it is part of
    // the body's own outline, curving inward on the right.
    static let applePath = Path { b in
        // The body. Starts at the top of the bite and runs anticlockwise around the fruit.
        b.move(to: .init(x: 17.05, y: 12.54))
        b.addCurve(to: .init(x: 19.07, y: 9.01), control1: .init(x: 17.04, y: 10.2), control2: .init(x: 18.98, y: 9.07))
        b.addCurve(to: .init(x: 15.65, y: 7.17), control1: .init(x: 17.97, y: 7.41), control2: .init(x: 16.26, y: 7.19))
        b.addCurve(to: .init(x: 12.06, y: 8.03), control1: .init(x: 14.2, y: 7.02), control2: .init(x: 12.8, y: 8.03))
        b.addCurve(to: .init(x: 8.93, y: 7.21), control1: .init(x: 11.31, y: 8.03), control2: .init(x: 10.16, y: 7.19))
        b.addCurve(to: .init(x: 5.08, y: 9.56), control1: .init(x: 7.35, y: 7.23), control2: .init(x: 5.89, y: 8.14))
        b.addCurve(to: .init(x: 6.27, y: 18.99), control1: .init(x: 3.42, y: 12.43), control2: .init(x: 4.66, y: 16.67))
        b.addCurve(to: .init(x: 9.22, y: 21.36), control1: .init(x: 7.06, y: 20.13), control2: .init(x: 7.99, y: 21.4))
        b.addCurve(to: .init(x: 12.3, y: 20.59), control1: .init(x: 10.41, y: 21.31), control2: .init(x: 10.86, y: 20.59))
        b.addCurve(to: .init(x: 15.39, y: 21.33), control1: .init(x: 13.73, y: 20.59), control2: .init(x: 14.14, y: 21.36))
        b.addCurve(to: .init(x: 18.25, y: 19.04), control1: .init(x: 16.67, y: 21.31), control2: .init(x: 17.47, y: 20.18))
        b.addCurve(to: .init(x: 19.55, y: 16.37), control1: .init(x: 19.16, y: 17.72), control2: .init(x: 19.53, y: 16.44))
        b.addCurve(to: .init(x: 17.05, y: 12.54), control1: .init(x: 19.52, y: 16.36), control2: .init(x: 17.07, y: 15.42))
        b.closeSubpath()
        // The leaf, meeting the body at the stem rather than floating above it.
        b.move(to: .init(x: 14.7, y: 5.64))
        b.addCurve(to: .init(x: 15.68, y: 2.64), control1: .init(x: 15.36, y: 4.85), control2: .init(x: 15.8, y: 3.74))
        b.addCurve(to: .init(x: 12.92, y: 4.06), control1: .init(x: 14.74, y: 2.68), control2: .init(x: 13.6, y: 3.27))
        b.addCurve(to: .init(x: 11.92, y: 6.96), control1: .init(x: 12.31, y: 4.76), control2: .init(x: 11.78, y: 5.89))
        b.addCurve(to: .init(x: 14.7, y: 5.64), control1: .init(x: 12.97, y: 7.04), control2: .init(x: 14.04, y: 6.42))
        b.closeSubpath()
    }

    // Google's own path data, one shape per colour. Not redrawn or simplified: the guidelines
    // forbid altering the mark, and "close enough" is altering it.
    static let googleBlue = Path { b in
        b.move(to: .init(x: 22.56, y: 12.25))
        b.addCurve(to: .init(x: 22.36, y: 10), control1: .init(x: 22.56, y: 11.47), control2: .init(x: 22.49, y: 10.72))
        b.addLine(to: .init(x: 12, y: 10)); b.addLine(to: .init(x: 12, y: 14.26))
        b.addLine(to: .init(x: 17.92, y: 14.26))
        b.addCurve(to: .init(x: 15.71, y: 17.57), control1: .init(x: 17.66, y: 15.63), control2: .init(x: 16.88, y: 16.79))
        b.addLine(to: .init(x: 15.71, y: 20.34)); b.addLine(to: .init(x: 19.28, y: 20.34))
        b.addCurve(to: .init(x: 22.56, y: 12.25), control1: .init(x: 21.36, y: 18.42), control2: .init(x: 22.56, y: 15.6))
        b.closeSubpath()
    }
    static let googleGreen = Path { b in
        b.move(to: .init(x: 12, y: 23))
        b.addCurve(to: .init(x: 19.28, y: 20.34), control1: .init(x: 14.97, y: 23), control2: .init(x: 17.46, y: 22.02))
        b.addLine(to: .init(x: 15.71, y: 17.57))
        b.addCurve(to: .init(x: 12, y: 18.63), control1: .init(x: 14.73, y: 18.23), control2: .init(x: 13.48, y: 18.63))
        b.addCurve(to: .init(x: 5.84, y: 14.1), control1: .init(x: 9.14, y: 18.63), control2: .init(x: 6.71, y: 16.7))
        b.addLine(to: .init(x: 2.18, y: 14.1)); b.addLine(to: .init(x: 2.18, y: 16.94))
        b.addCurve(to: .init(x: 12, y: 23), control1: .init(x: 3.99, y: 20.53), control2: .init(x: 7.7, y: 23))
        b.closeSubpath()
    }
    static let googleYellow = Path { b in
        b.move(to: .init(x: 5.84, y: 14.09))
        b.addCurve(to: .init(x: 5.49, y: 12), control1: .init(x: 5.62, y: 13.43), control2: .init(x: 5.49, y: 12.73))
        b.addCurve(to: .init(x: 5.84, y: 9.91), control1: .init(x: 5.49, y: 11.27), control2: .init(x: 5.62, y: 10.57))
        b.addLine(to: .init(x: 5.84, y: 7.07)); b.addLine(to: .init(x: 2.18, y: 7.07))
        b.addCurve(to: .init(x: 1, y: 12), control1: .init(x: 1.43, y: 8.55), control2: .init(x: 1, y: 10.22))
        b.addCurve(to: .init(x: 2.18, y: 16.93), control1: .init(x: 1, y: 13.78), control2: .init(x: 1.43, y: 15.45))
        b.addLine(to: .init(x: 5.03, y: 14.71))
        b.closeSubpath()
    }
    static let googleRed = Path { b in
        b.move(to: .init(x: 12, y: 5.38))
        b.addCurve(to: .init(x: 16.21, y: 7.02), control1: .init(x: 13.62, y: 5.38), control2: .init(x: 15.06, y: 5.94))
        b.addLine(to: .init(x: 19.36, y: 3.87))
        b.addCurve(to: .init(x: 12, y: 1), control1: .init(x: 17.45, y: 2.09), control2: .init(x: 14.97, y: 1))
        b.addCurve(to: .init(x: 2.18, y: 7.07), control1: .init(x: 7.7, y: 1), control2: .init(x: 3.99, y: 3.47))
        b.addLine(to: .init(x: 5.84, y: 9.91))
        b.addCurve(to: .init(x: 12, y: 5.38), control1: .init(x: 6.71, y: 7.31), control2: .init(x: 9.14, y: 5.38))
        b.closeSubpath()
    }

    static let facebookPath = Path { b in
        b.move(to: .init(x: 22, y: 12))
        b.addCurve(to: .init(x: 12, y: 2), control1: .init(x: 22, y: 6.48), control2: .init(x: 17.52, y: 2))
        b.addCurve(to: .init(x: 2, y: 12), control1: .init(x: 6.48, y: 2), control2: .init(x: 2, y: 6.48))
        b.addCurve(to: .init(x: 10.44, y: 21.88), control1: .init(x: 2, y: 16.84), control2: .init(x: 5.44, y: 20.87))
        b.addLine(to: .init(x: 10.44, y: 14.89)); b.addLine(to: .init(x: 7.9, y: 14.89))
        b.addLine(to: .init(x: 7.9, y: 12)); b.addLine(to: .init(x: 10.44, y: 12))
        b.addLine(to: .init(x: 10.44, y: 9.8))
        b.addCurve(to: .init(x: 14.22, y: 5.9), control1: .init(x: 10.44, y: 7.29), control2: .init(x: 11.93, y: 5.9))
        b.addCurve(to: .init(x: 16.46, y: 6.1), control1: .init(x: 15.32, y: 5.9), control2: .init(x: 16.46, y: 6.1))
        b.addLine(to: .init(x: 16.46, y: 8.56)); b.addLine(to: .init(x: 15.2, y: 8.56))
        b.addCurve(to: .init(x: 13.57, y: 10.12), control1: .init(x: 13.96, y: 8.56), control2: .init(x: 13.57, y: 9.33))
        b.addLine(to: .init(x: 13.57, y: 12)); b.addLine(to: .init(x: 16.35, y: 12))
        b.addLine(to: .init(x: 15.9, y: 14.89)); b.addLine(to: .init(x: 13.57, y: 14.89))
        b.addLine(to: .init(x: 13.57, y: 21.88))
        b.addCurve(to: .init(x: 22, y: 12), control1: .init(x: 18.56, y: 20.87), control2: .init(x: 22, y: 16.84))
        b.closeSubpath()
    }
}
