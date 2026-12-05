// CharmGrid.swift
// ShowUp · "Send {name} a charm?": sixteen tiles in four equal columns (SHOWUP-203). Android's `CharmGrid.kt`.
//
// A REAL GRID, never a wrapped flow: `repeat(4, 1fr)` is four equal columns whatever the tiles hold, and a row's tiles
// stretch to the tallest in it, as CSS grid items do (`FourColumnGrid`). Shown only after vibe row 1 or 2; the model removes
// it on row 3. The caller wraps it in the `su-mismatch-in` entrance.
//
// GREEN FLAG'S GREEN is `Color.liqCharmGreenFlag` (`oklch(0.62 0.13 155)`, #349D62).

import SwiftUI

/// The label's size and line height: 11 / 700 / 1.15.
private let charmLabelSize: CGFloat = 11
private let charmLabelLineHeight: CGFloat = 11 * 1.15

struct CharmGrid: View {
    let name: String
    let selected: Set<String>
    let onToggle: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(ReviewCopy.charmTitle(name))
                .font(F.manrope(15, .semibold))
                .foregroundColor(.liqFg)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                // `marginBottom: 4`
                .padding(.bottom, 4)
            Text(ReviewCopy.charmSub(name))
                .font(F.manrope(12, .regular))
                .foregroundColor(.liqSubtle)
                .fixedSize(horizontal: false, vertical: true)
                // `marginBottom: 10`
                .padding(.bottom, 10)
            // `gap: 8`
            FourColumnGrid(columns: 4, spacing: 8) {
                ForEach(ReviewCopy.charms, id: \.id) { charm in
                    CharmTile(charm: charm, selected: selected.contains(charm.id), onTap: { onToggle(charm.id) })
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct CharmTile: View {
    let charm: ReviewCharm
    let selected: Bool
    let onTap: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 16)
        let iconInk: Color = selected ? .liqOrange : (charm.tinted ? .liqCharmGreenFlag : .liqFg)
        let labelInk: Color = selected ? .liqOrange : .liqFg
        Button(action: onTap) {
            VStack(spacing: 8) {
                BrandIconView(icon: charm.icon, size: 22, stroke: 2, tint: iconInk)
                    .frame(width: 22, height: 22)
                    .accessibilityHidden(true)
                // A word wider than the tile is shrunk to it instead of broken in two (`Butterflies` on a 320 phone); CSS
                // keeps a word whole, and the grid stays four columns. `text-wrap: balance`, as `PrettyText` draws it.
                FitWords(text: charm.label, font: { s in F.manrope(charmLabelSize * s, .bold) }) { s in
                    PrettyText(charm.label,
                               font: chatFont(PS.manropeBold, charmLabelSize * s, .bold),
                               lineHeight: charmLabelLineHeight * s, color: labelInk, centered: true, balance: true)
                }
                .accessibilityHidden(true)
            }
            // `padding: 12px 4px` plus the 1.5 border CSS counts inside the box.
            .padding(EdgeInsets(top: 13.5, leading: 5.5, bottom: 13.5, trailing: 5.5))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .frame(minHeight: 88)
            .background(
                ZStack {
                    shape.fill(Color.liqElevated)
                    // `--su-grad-blush`, 180deg, faded in over the white as the background transition does.
                    shape.fill(LinearGradient(colors: Color.suGradBlush, startPoint: .top, endPoint: .bottom))
                        .opacity(selected ? 1 : 0)
                }
                // `transition: border-color 160ms, background 160ms`, no curve named: CSS `ease`. On the fill and border.
                .animation(reduceMotion ? nil : Motion.cssEase(Motion.tint), value: selected)
            )
            .overlay(
                shape.strokeBorder(selected ? Color.liqOrange : Color.liqBorder, lineWidth: 1.5)
                    .animation(reduceMotion ? nil : Motion.cssEase(Motion.tint), value: selected)
            )
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .fitTapArea()
        .fitAnchor(FitAnchorID.reviewCharm(charm.id))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(charm.label))
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}
