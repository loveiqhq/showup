// MatchAgainQuestion.swift
// ShowUp · the Match again card on J and K (SHOWUP-215), from `MatchAgainQuestion` in `screen-call-off-reference.jsx`.
// Android's `MatchAgainQuestion.kt`.
//
// One card for both people, private: Yes and No are a toggle until the person leaves the screen, and only a mutual Yes lets the
// two see each other in Search again. The card holds no state -- the answer comes in and every tap goes out (`MatchAgainModel`
// sends it) -- so it draws in every state with no device.

import SwiftUI

/// Margin 10 above, pad 16, radius 16, white, the soft hairline: the question (Lora 700 18 / 1.3), 12 below it two pills (min 46,
/// gap 8, 15 / 700: the chosen one in the violet with `check` 16 / 2.6, the other white with a 1.5 border), and 10 below them the
/// private line (12.5 / 1.45 muted).
struct MatchAgainQuestion: View {
    let name: String
    var answer: MatchAgainAnswer? = nil
    var onAnswer: (MatchAgainAnswer) -> Void = { _ in }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 16)
        VStack(alignment: .leading, spacing: 0) {
            PrettyText(CallOffCopy.matchAgainQuestion(name), font: chatFont(PS.loraBold, 18, .bold), lineHeight: 18 * 1.3,
                       color: .liqFg)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 8) {
                option(.yes, label: CallOffCopy.yes, anchor: FitAnchorID.matchAgainYes)
                option(.no, label: CallOffCopy.no, anchor: FitAnchorID.matchAgainNo)
            }
            .padding(.top, 12)
            PrettyText(CallOffCopy.matchAgainPrivate(name), font: chatFont(PS.manropeRegular, 12.5, .regular),
                       lineHeight: 12.5 * 1.45, color: .liqMuted)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 10)
        }
        // Pad 16, plus the 1 pt border, which CSS counts in the box.
        .padding(17)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(shape.fill(Color.liqElevated))
        .overlay(shape.strokeBorder(Color.liqBorderSoft, lineWidth: 1))
        .padding(.top, 10)
        .fitAnchor(FitAnchorID.matchAgainCard)
    }

    private func option(_ value: MatchAgainAnswer, label: String, anchor: String) -> some View {
        let on = answer == value
        return Button(action: { onAnswer(value) }) {
            HStack(spacing: 6) {
                if on { BrandIconView(icon: .check, size: 16, stroke: 2.6, tint: .liqElevated).accessibilityHidden(true) }
                Text(label).font(F.manrope(15, .bold)).foregroundColor(on ? Color.liqElevated : .liqFg)
            }
            .frame(maxWidth: .infinity, minHeight: 46)
            .background(Capsule().fill(on ? Color.liqPurple : Color.liqElevated))
            .overlay(Capsule().strokeBorder(on ? Color.liqPurple : Color.liqBorder, lineWidth: 1.5))
        }
        .buttonStyle(PressScale())
        .fitTapArea()
        .fitAnchor(anchor)
        .accessibilityAddTraits(on ? AccessibilityTraits.isSelected : AccessibilityTraits())
    }
}
