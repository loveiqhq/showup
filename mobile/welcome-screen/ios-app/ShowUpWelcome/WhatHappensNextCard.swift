// WhatHappensNextCard.swift
// ShowUp · what the answers mean for the person, directly above Send review (SHOWUP-203). Android's `WhatHappensNextCard.kt`.
//
// `WhatHappensNext` in `screen-rating-reference.jsx`. Static: no tap, no tracking, NO ANIMATION when its lines change (the
// ticket says so), so nothing here animates, and the screen puts no `.animation` or `.transition` above it. The lines come
// from `whatHappensLines` and the closing line is always last and bold.

import SwiftUI

struct WhatHappensNextCard: View {
    let kase: WhatHappensCase
    let name: String

    var body: some View {
        // `padding: 14` plus the 1 px border CSS counts inside the box; `background: --liq-bg-raised`.
        Card(fill: AnyShapeStyle(Color.liqRaised), padding: EdgeInsets(top: 15, leading: 15, bottom: 15, trailing: 15)) {
            HStack(spacing: 8) {
                BrandIconView(icon: .shieldCheck, size: 16, stroke: 2.2, tint: .liqPurple)
                    .accessibilityHidden(true)
                Text(ReviewCopy.whatNextLabel.uppercased())
                    .font(F.manrope(12, .bold))
                    .tracking(0.08)
                    .foregroundColor(.liqPurple)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            // `marginBottom: 8`
            .padding(.bottom, 8)
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(whatHappensLines(kase, name: name).enumerated()), id: \.offset) { _, line in
                    paragraph(line, bold: false)
                }
                paragraph(ReviewCopy.whatNextClosing, bold: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// 14 / 1.5, `text-wrap: pretty`.
    private func paragraph(_ text: String, bold: Bool) -> some View {
        PrettyText(text, font: chatFont(bold ? PS.manropeBold : PS.manropeRegular, 14, bold ? .bold : .regular),
                   lineHeight: 14 * 1.5, color: .liqFg)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
