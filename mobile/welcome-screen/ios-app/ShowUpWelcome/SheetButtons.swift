// SheetButtons.swift
// ShowUp · the date flow's sheet buttons: a sunset primary (radius 18) and a white secondary (radius 16)
//
// NOT `PrimaryButton`: that one is a pill, and these two are the rounded-rectangle pair the date sheets draw (the
// arrival confirm, the Date 05 pickers). The arrival sheet held the primary privately; a second private copy for the
// pickers would be the drift this project has paid for, so it lives here and both call it. Android's
// `SheetButtons.kt`.

import SwiftUI

/// The sunset button, radius 18, h 56, 16.5 / 700 white, under `--liq-shadow-cta`. `enabled` false reads at alpha
/// .45 with no glow (the picker's `Pick a time`); `waiting` reads at .6 with the glow, inert, as a send in flight
/// does (the 194 End date and 195 guard waits). Neither is tappable.
struct SheetPrimaryButton: View {
    let label: String
    var enabled = true
    var waiting = false
    /// The fit tests' name for this button's frame, when one is measured.
    var anchor: String? = nil
    /// A mark before the label, 9 from it (Date 06's `Message {name}`: `message-circle` 20 / 2.2, white).
    var leadingIcon: BrandIcon? = nil
    /// 56 by `PROOF_BTN.primary`; Date 07's `Keep my date` overrides it to 54 (`minHeight: 54`).
    var minHeight: CGFloat = 56
    /// The glow under it while enabled: `--liq-shadow-cta` by default; Date 07's `Keep my date` is `--liq-shadow-violet`.
    var glow: [ShadowLayer] = shadowCta
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                if let leadingIcon {
                    BrandIconView(icon: leadingIcon, size: 20, stroke: 2.2, tint: .white).accessibilityHidden(true)
                }
                Text(label).font(F.manrope(16.5, .bold)).foregroundColor(.white)
                    .multilineTextAlignment(.center)
            }
                // A label that wraps (a long name, the largest type) keeps clear of the rounded ends; one line never reaches them.
                .padding(EdgeInsets(top: Spacing.xs, leading: Spacing.xxl, bottom: Spacing.xs, trailing: Spacing.xxl))
                .frame(maxWidth: .infinity, minHeight: minHeight)
                // The glow behind, then the reference's 135deg sunset clipped to the radius-18 shape.
                .background(SunsetFill(shape: RoundedRectangle(cornerRadius: 18), shadows: enabled ? glow : []))
                .opacity(enabled ? (waiting ? 0.6 : 1) : 0.45)
        }
        .buttonStyle(PressScale())
        .fitTapArea()
        .fitAnchor(ifGiven: anchor)
        .disabled(!enabled || waiting)
    }
}

/// A shape filled with the reference's `--su-grad-sunset` at CSS's 135deg for ITS box (not the corner to corner
/// of `Gradients.sunset`), under `shadows`. Shared by the bars' pills and the sheets' buttons. It sat in the retired
/// Check-in bar's file (SHOWUP-195) until SHOWUP-211: a shared primitive never lives in a screen file.
struct SunsetFill<S: Shape>: View {
    let shape: S
    let shadows: [ShadowLayer]

    var body: some View {
        ZStack {
            ShadowedShape(shape: shape, fill: Color.liqPurple, shadows: shadows)
            CSSLinearGradient(angle: 135, colors: Color.suGradSunsetStops.map(\.color),
                              stops: Color.suGradSunsetStops.map(\.location))
                .clipShape(shape)
        }
    }
}

/// The white secondary, h 50 (a minimum, so the largest type grows it), radius 16, the soft border, 14.5 / 700 muted.
///
/// Date 06 draws it in four more ways, all defaults here: B and H's `Cancel` (h 52, 15), `Stay for now` in the ink,
/// and the guide's end button, which `locked` greys (the raised fill, the subtle ink, inert) and may lead with a mark
/// (`leadingIcon`, 7 from the label: `clock` 16 / 2.2 in the subtle ink).
struct SheetSecondaryButton: View {
    let label: String
    var inert = false
    /// The fit tests' name for this button's frame, when one is measured.
    var anchor: String? = nil
    var minHeight: CGFloat = 50
    var fontSize: CGFloat = 14.5
    var textColor: Color = .liqMuted
    var locked = false
    var leadingIcon: BrandIcon? = nil
    /// The mark's size and its gap to the label: Date 06's 16 and 7 by default; I'm here's sheets (SHOWUP-211,
    /// `PROOF_BTN.secondary`) lead with a 17 mark, 8 before the label. Android's `leadingGap`.
    var leadingIconSize: CGFloat = 16
    var leadingGap: CGFloat = 7
    let action: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 16)
        let ink = locked ? Color.liqSubtle : textColor
        Button(action: action) {
            HStack(spacing: leadingGap) {
                if let leadingIcon {
                    BrandIconView(icon: leadingIcon, size: leadingIconSize, stroke: 2.2, tint: ink).accessibilityHidden(true)
                }
                Text(label).font(F.manrope(fontSize, .bold)).foregroundColor(ink)
                    .multilineTextAlignment(.center)
            }
                // A label that wraps (a long name, the largest type) keeps clear of the rounded ends; one line never reaches them.
                .padding(EdgeInsets(top: Spacing.xs, leading: Spacing.xxl, bottom: Spacing.xs, trailing: Spacing.xxl))
                .frame(maxWidth: .infinity, minHeight: minHeight)
                .background(shape.fill(locked ? Color.liqRaised : Color.liqElevated))
                .overlay(shape.strokeBorder(Color.liqBorderSoft, lineWidth: 1))
        }
        .buttonStyle(PressScale())
        .fitTapArea()
        .fitAnchor(ifGiven: anchor)
        .disabled(inert || locked)
    }
}
