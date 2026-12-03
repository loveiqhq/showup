// VibeCard.swift
// ShowUp · "How was your time with {name}?": three tiles, one answer (SHOWUP-203). Android's `VibeCard.kt`.
//
// The vibe card of `screen-rating-reference.jsx`. Only the tile border follows the choice, over 180 ms; the radio at the end
// has no transition in the reference and none here.

import SwiftUI

/// The row's background, per the reference: blush, lilac, then `--liq-bg-raised`.
private func vibeFill(_ row: Int) -> AnyShapeStyle {
    switch row {
    case 0: return AnyShapeStyle(LinearGradient(colors: Color.suGradBlush, startPoint: .top, endPoint: .bottom))
    case 1: return AnyShapeStyle(LinearGradient(colors: Color.suGradLilac, startPoint: .top, endPoint: .bottom))
    default: return AnyShapeStyle(Color.liqRaised)
    }
}

struct VibeCard: View {
    let name: String
    let vibe: Int?
    let onVibe: (Int) -> Void

    var body: some View {
        // `padding: 14` plus the 1 px border CSS counts inside the box.
        Card(padding: EdgeInsets(top: 15, leading: 15, bottom: 15, trailing: 15)) {
            Text(ReviewCopy.vibeQuestion(name))
                .font(F.manrope(15, .semibold))
                .foregroundColor(.liqFg)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                // `marginBottom: 12`
                .padding(.bottom, 12)
            VStack(spacing: 8) {
                ForEach(Array(ReviewCopy.vibeRows(name).enumerated()), id: \.offset) { index, row in
                    VibeTile(row: row, index: index, selected: vibe == index, onTap: { onVibe(index) })
                }
            }
        }
    }
}

private struct VibeTile: View {
    let row: VibeRow
    let index: Int
    let selected: Bool
    let onTap: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 16)
        Button(action: onTap) {
            // `padding: 14px 16px` plus the 1.5 border CSS counts inside the box; gap 14.
            HStack(spacing: 14) {
                BrandIconView(icon: row.icon, size: 18, stroke: 2.2, tint: .liqOrange)
                    .frame(width: 36, height: 36)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color.liqElevated))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Text(row.title)
                        .font(F.manrope(15, .bold))
                        .foregroundColor(.liqFg)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(row.sub)
                        .font(F.manrope(12, .regular))
                        .foregroundColor(.liqSubtle)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                // The radio is decorative: the tile's selected state carries the answer. No transition in the reference.
                ZStack {
                    Circle().fill(selected ? Color.liqPurple : Color.clear)
                    Circle().strokeBorder(selected ? Color.liqPurple : Color.liqBorder, lineWidth: 1.5)
                    if selected { BrandIconView(icon: .check, size: 14, stroke: 3, tint: .white) }
                }
                .frame(width: 22, height: 22)
                .accessibilityHidden(true)
            }
            .padding(EdgeInsets(top: 15.5, leading: 17.5, bottom: 15.5, trailing: 17.5))
            .frame(maxWidth: .infinity, minHeight: ComponentSizes.minTapTarget, alignment: .leading)
            .background(shape.fill(vibeFill(index)))
            // `transition: border-color 180ms`, no curve named: CSS `ease`. On the border alone.
            .overlay(
                shape.strokeBorder(selected ? Color.liqPurple : Color.clear, lineWidth: 1.5)
                    .animation(reduceMotion ? nil : Motion.cssEase(Motion.fast), value: selected)
            )
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .fitTapArea()
        .fitAnchor(FitAnchorID.reviewVibeTile(index))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}
