// ImHereBar.swift
// ShowUp · A, B and C, the I'm here bar (SHOWUP-211, Date 03), from `ImHereBar` in `screen-imhere-reference.jsx`.
// Android's `ImHereBar.kt`.
//
// The Date screen's footer slot until the person's own I'm here (R15: swapped on the state, never by Y). It replaces
// the Check-in bar (SHOWUP-195, retired): no guard, no End date link -- End date needs your own I'm here, so it lives on
// the date status bar.
//
// NO BACKDROP BLUR. The reference's `rgba(29,17,41,.86)` + `blur(20px)` is composited here: the ink at 86 % over the
// cream, opaque, so what scrolls behind the bar never shows through it (the 193 rule for the TabBar's glass, kept from
// the Check-in bar).
//
// THE EXTREME SIZES. The text column never goes below its longest word: where pin + text + button cannot share one
// row, the button goes under the text, full width, 12 below (the bar's own column gap) -- the Check-in bar's R12
// answer, kept. C's two buttons are under the text at every size, side by side where both labels fit (addendum 2).

import SwiftUI
import UIKit

/// `0 -6px 24px rgba(29,17,41,.22)`, cast up.
private let imHereBarLift = [ShadowLayer(color: Color.liqFg.opacity(0.22), y: -6, blur: 24)]

/// Padding 16 16 14, column gap 12, top corners 22. The row is centred, gap 14: the pin tile 46 (radius 14, white 12 %,
/// `map-pin` 22 / 2.2), the text (Lora 700 18 / 1.15 over Manrope 12.5 / 1.4, 3 below, pretty) and, unless the window
/// has closed, the button (min-h 46, pad 0 18, pill, Manrope 800 15, nowrap): A sunset under `--liq-shadow-cta`,
/// `I’m here`; B white 16 % with `#E8DCF5` ink, no glow, disabled, `From {meet − 10}`. C has no button in the row:
/// `Show my code` (`users`) and `Scan {name}’s code` (`camera`) share the row under it, gap 8 (min-h 46, pill, white 12 %
/// under a 1 pt white 28 % border, the icon 17 / 2.2 and Manrope 700 14.5, gap 8).
///
/// `opens` and `closes` are the window's two times as the bar prints them (`imHereClock`).
struct ImHereBar: View {
    let name: String
    let window: ImHereWindow
    let opens: String
    let closes: String
    let onTap: () -> Void
    let onShowCode: () -> Void
    let onScan: () -> Void
    /// False from the date's end on (meet + 2 h): the server refuses a scan then, so neither button is offered.
    var scanShown: Bool = true

    @ScaledMetric(relativeTo: .body) private var typeScale: CGFloat = 1

    private var titleFont: UIFont { chatFont(PS.loraBold, 18, .bold) }
    private var lineFont: UIFont { chatFont(PS.manropeRegular, 12.5, .regular) }
    private static let wrapSlack: CGFloat = 2
    private var closed: Bool { window == .closed }
    private var title: String { ImHereCopy.named(ImHereCopy.barTitle, name) }
    private var line: String {
        closed ? ImHereCopy.named(ImHereCopy.barClosedBothWays, name) : ImHereCopy.barLineText(opens: opens, closes: closes)
    }

    /// The longest word of the two paragraphs, at the type size the person chose.
    private var longestWord: CGFloat {
        max(widestWordWidth(title, titleFont), widestWordWidth(line, lineFont)) * typeScale
    }

    var body: some View {
        let shape = UnevenRoundedRectangle(topLeadingRadius: 22, topTrailingRadius: 22)
        VStack(spacing: 12) {
            if closed {
                HStack(alignment: .center, spacing: 14) {
                    pin
                    text.frame(maxWidth: .infinity, alignment: .leading)
                }
                if scanShown {
                    // Two equal halves: both pills carry the same 1 pt border on each side.
                    StatusFlexPair(gap: 8, firstBase: 2, secondBase: 2) {
                        closedButton(.users, ImHereCopy.showMyCode, FitAnchorID.imHereBarShow, onShowCode)
                        closedButton(.camera, ImHereCopy.named(ImHereCopy.scanCode, name), FitAnchorID.imHereBarScan, onScan)
                    }
                }
            } else {
                ImHereBarRow(minTextWidth: longestWord) {
                    pin
                    text
                    if window == .before { beforeButton } else { tapButton }
                }
            }
        }
        .padding(EdgeInsets(top: 16, leading: 16, bottom: 14, trailing: 16))
        .frame(maxWidth: .infinity)
        .fitAnchor(FitAnchorID.imHereBar)
        .background {
            // The shadow's fill is the bar's own, so the rounded bottom corners it draws are covered.
            ZStack {
                ShadowedShape(shape: shape, fill: Color.liqFg, shadows: imHereBarLift)
                shape.fill(Color.liqCream)
                shape.fill(Color.liqFg.opacity(0.86))
            }
        }
    }

    private var pin: some View {
        BrandIconView(icon: .mapPin, size: 22, stroke: 2.2, tint: .white)
            .frame(width: 46, height: 46)
            .background(RoundedRectangle(cornerRadius: 14).fill(Color.white.opacity(0.12)))
            .accessibilityHidden(true)
    }

    private var text: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Greedy wrapping, not pretty: the reference's title sets no `text-wrap` (only the line under it does), so it
            // breaks `Your date with` / `Leonie`, as Android's plain text does.
            titleText
                // Two points of slack: CoreText and the Android text engine disagree by a fraction of a point, and
                // the title is 187 of the 188 the row leaves it at 390, so a strict break put `Leonie` on a second
                // line here and not on Android. The overflow lands in the 14 point gap and is never drawn.
                .padding(.trailing, -Self.wrapSlack)
                .accessibilityAddTraits(.isHeader)
            PrettyText(line, font: lineFont, lineHeight: 12.5 * 1.4, color: .white)
                .padding(.top, 3)
        }
        .fitAnchor(FitAnchorID.imHereBarText)
    }

    private var titleText: PrettyText {
        var title = PrettyText(self.title, font: titleFont, lineHeight: 18 * 1.15, color: .white)
        title.pretty = false
        return title
    }

    /// A's `I’m here`: the sunset pill with its glow.
    private var tapButton: some View {
        Button(action: onTap) {
            Text(ImHereCopy.imHere)
                .font(F.manrope(15, .heavy))
                .foregroundColor(.white)
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, 18)
                .frame(maxWidth: .infinity, minHeight: 46)
                // The glow behind, then the reference's 135deg sunset clipped to the pill.
                .background(SunsetFill(shape: Capsule(), shadows: shadowCta))
                .fitTapArea()
        }
        .buttonStyle(PressScale())
        .fitAnchor(FitAnchorID.imHereBarButton)
    }

    /// B's `From {meet − 10}`: the same pill, white 16 % with lilac ink, no glow, and disabled (`aria-disabled`).
    private var beforeButton: some View {
        Button(action: {}) {
            Text(ImHereCopy.barBeforeText(opens))
                .font(F.manrope(15, .heavy))
                .foregroundColor(.liqLilacCard)
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, 18)
                .frame(maxWidth: .infinity, minHeight: 46)
                .background(Capsule().fill(Color.white.opacity(0.16)))
        }
        .buttonStyle(PressScale())
        .disabled(true)
        .fitAnchor(FitAnchorID.imHereBarButton)
    }

    /// One of C's two buttons.
    private func closedButton(_ icon: BrandIcon, _ label: String, _ anchor: String,
                              _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                BrandIconView(icon: icon, size: 17, stroke: 2.2, tint: .white)
                    .accessibilityHidden(true)
                Text(label)
                    .font(F.manrope(14.5, .bold))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
            }
            // The 1 pt border CSS draws inside the 46, and only 2 more at the sides, so the pair shares one row at 375.
            .padding(.horizontal, 3)
            .frame(maxWidth: .infinity, minHeight: 46)
            .background(Capsule().fill(Color.white.opacity(0.12)))
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.28), lineWidth: 1))
            .fitTapArea()
        }
        .buttonStyle(PressScale())
        .fitAnchor(anchor)
    }
}

/// The pin, the text and the button in one row (gap 14, centred) where the text keeps at least its longest word;
/// otherwise the pin and the text share the first row and the button runs full width under them, 12 below. Three
/// subviews, in that order. The Check-in bar's layout (SHOWUP-195 R12), with the I'm here bar's own 12.
private struct ImHereBarRow: Layout {
    let minTextWidth: CGFloat
    private let gap: CGFloat = 14
    private let under: CGFloat = 12

    /// Where each subview goes, and the size the row takes, for `width`.
    private struct Plan {
        var size: CGSize
        var frames: [CGRect]
    }

    private func plan(_ width: CGFloat, _ subviews: Subviews) -> Plan {
        guard subviews.count == 3 else { return Plan(size: .zero, frames: []) }
        let pin = subviews[0].sizeThatFits(.unspecified)
        let button = subviews[2].sizeThatFits(.unspecified)
        if pin.width + gap + minTextWidth + gap + button.width <= width {
            let text = subviews[1].sizeThatFits(ProposedViewSize(width: width - pin.width - button.width - 2 * gap, height: nil))
            let h = max(pin.height, text.height, button.height)
            return Plan(size: CGSize(width: width, height: h), frames: [
                CGRect(x: 0, y: (h - pin.height) / 2, width: pin.width, height: pin.height),
                CGRect(x: pin.width + gap, y: (h - text.height) / 2, width: text.width, height: text.height),
                CGRect(x: width - button.width, y: (h - button.height) / 2, width: button.width, height: button.height),
            ])
        }
        let text = subviews[1].sizeThatFits(ProposedViewSize(width: max(0, width - pin.width - gap), height: nil))
        let full = subviews[2].sizeThatFits(ProposedViewSize(width: width, height: nil))
        let h = max(pin.height, text.height)
        return Plan(size: CGSize(width: width, height: h + under + full.height), frames: [
            CGRect(x: 0, y: (h - pin.height) / 2, width: pin.width, height: pin.height),
            CGRect(x: pin.width + gap, y: (h - text.height) / 2, width: text.width, height: text.height),
            CGRect(x: 0, y: h + under, width: width, height: full.height),
        ])
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        plan(proposal.width ?? 320, subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let laid = plan(bounds.width, subviews)
        for (subview, frame) in zip(subviews, laid.frames) {
            subview.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), anchor: .topLeading,
                          proposal: ProposedViewSize(width: frame.width, height: frame.height))
        }
    }
}

#Preview("I'm here bar · A · 320") {
    VStack {
        Spacer()
        ImHereBar(name: "Leonie", window: .open, opens: "18:50", closes: "19:30", onTap: {}, onShowCode: {}, onScan: {})
    }
    .frame(width: 320)
    .background(Color.liqCream)
}

#Preview("I'm here bar · B · 430") {
    VStack {
        Spacer()
        ImHereBar(name: "Leonie", window: .before, opens: "18:50", closes: "19:30", onTap: {}, onShowCode: {}, onScan: {})
    }
    .frame(width: 430)
    .background(Color.liqCream)
}

#Preview("I'm here bar · C · 320") {
    VStack {
        Spacer()
        ImHereBar(name: "Leonie", window: .closed, opens: "18:50", closes: "19:30", onTap: {}, onShowCode: {}, onScan: {})
    }
    .frame(width: 320)
    .background(Color.liqCream)
}
