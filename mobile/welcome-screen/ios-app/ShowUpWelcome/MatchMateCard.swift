//  MatchMateCard.swift
//  ShowUp · Date 10, Match Mate's ice-breaker card: one question and Next card (SHOWUP-201, R4)
//
//  `design_handoff_showup/date/screen-match-mate-reference.jsx` wins on every number. Mounted in the Date screen's
//  Match Mate slot, after How the date works and before Cancel. The caller draws NOTHING when there is no question,
//  so the card never appears empty. Android's `MatchMateCard.kt`.
//
//  NO MOTION BUT THE BUTTON'S PRESS. Esma, 29 Nov: "Exactly the reference". The question swaps instantly and the
//  panel's height steps with it; nothing animates here, so nothing here is allowed to: no `withAnimation`, no
//  `.animation`, no `.transition`, no `.contentTransition`. The one motion is `PrimaryButton`'s own 0.98 press.

import SwiftUI

/// The ticket's copy, verbatim (`design_handoff_showup/date/tickets/10-match-mate.md`). The eyebrow is drawn uppercase.
enum MatchMateCopy {
    static let eyebrow = "Match Mate"
    static let title = "Ice breakers"
    static let next = "Next card"
}

struct MatchMateCard: View {
    /// Exactly as stored: no quotes, no line limit.
    let question: String
    var onNext: () -> Void = {}

    var body: some View {
        // 16 inside the 1 px border, as DateWorksCard.
        Card(padding: EdgeInsets(top: 17, leading: 17, bottom: 17, trailing: 17)) {
            eyebrow(MatchMateCopy.eyebrow, color: .liqOrange, weight: .heavy)
                .fitAnchor(FitAnchorID.matchMateEyebrow)
            Text(MatchMateCopy.title)
                .font(F.lora(18, bold: true))
                .foregroundColor(.liqFg)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 0) {
                // Lora italic 500 22 / 1.3, pretty wrap, a 3-line minimum of 86. The text sits at the top of that
                // minimum; a longer question grows the panel (no clip, no fixed height).
                PrettyText(question, font: chatFont(PS.loraMediumItalic, 22, .medium), lineHeight: 22 * 1.3, color: .liqFg)
                    .frame(maxWidth: .infinity, minHeight: 86, alignment: .topLeading)
                    .fitAnchor(FitAnchorID.matchMateQuestion)
                // The struct's MEMBERWISE init, every closure labelled: the convenience inits' trailing-closure forms are
                // ambiguous with each other (DateEndedScreen's single trailing closure is a `leading`).
                PrimaryButton(label: MatchMateCopy.next, variant: .sunset, height: ComponentSizes.controlHeightMedium,
                              labelSize: 15, horizontalPadding: 22, action: onNext,
                              leading: { EmptyView() },
                              trailing: { BrandIconView(icon: .arrowRight, size: 14, stroke: 2.4, tint: .white) },
                              fillWidth: false, cssGradient: true)
                    .fitAnchor(FitAnchorID.matchMateButton)
                    .padding(.top, 16)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            // The shape is on the background alone and the panel is NOT clipped: the reference's panel has no overflow
            // hidden, and Next card's glow (0 8 20) reaches past the 18 of padding onto the white card.
            .background(RoundedRectangle(cornerRadius: 16)
                .fill(LinearGradient(colors: Color.suGradBlush, startPoint: .top, endPoint: .bottom)))
            .fitAnchor(FitAnchorID.matchMatePanel)
            .padding(.top, 12)
        }
        // Published by the card itself, not by the slot: a slot with no question then has no anchor at all.
        .fitAnchor(FitAnchorID.matchMate)
    }
}

/// What the Date screen's slot is given: the card under its 8 of column spacing, or NOTHING when there is no question
/// (`EmptyView`, so the slot's group has no child to space). The host calls this and nothing else.
func matchMateSlot(question: String?, onNext: @escaping () -> Void) -> AnyView {
    guard let question else { return AnyView(EmptyView()) }
    return AnyView(MatchMateCard(question: question, onNext: onNext).padding(.top, 8))
}
