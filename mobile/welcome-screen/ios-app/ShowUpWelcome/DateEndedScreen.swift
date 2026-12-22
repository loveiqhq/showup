// DateEndedScreen.swift
// ShowUp · G and H, after a date is ended in the chat (SHOWUP-194): the reference's `ScreenPartnerCancelled`
// with its `viaChat` variant -- G when you ended it, H when the match did. Android's `DateEndedScreen.kt`.
//
// Date 07's cancel outcomes (F, G, H) are `ProofOutcomeScreen`'s, not this one's (SHOWUP-214): this screen is Date 02's
// alone. No review follows; `Find your next date` opens Search.

import SwiftUI

/// The hero atmosphere; pad 4 20 0. The lilac card (radius 28, pad 26 24 24, centred): the avatar 72 with the
/// orange `x` badge 28 (white 3 ring, the md shadow) at its corner, the headline (Lora 700 26, −0.01em, 1.15,
/// balanced, the one word washed), and the line (14 / 1.55 muted). Then the one row (14 below): white, the
/// soft border, radius 14, pad 13, the shield tile 34 / 11 in green, the line 13 / 1.42. The flexible space,
/// then `Find your next date` with `search` 18 / 2.4. It scrolls only when it must.
struct DateEndedScreen: View {
    let outcome: EndedOutcome
    var photoURL: URL?
    var onFindNext: () -> Void = {}

    var body: some View {
        let g = outcome.endedByYou
        let name = outcome.name
        ZStack {
            Color.liqCream.ignoresSafeArea()
            WelcomeBackdrop(peachWash: false, placement: .atmosphere, orangeAlpha: 0.26, violetAlpha: 0.22)
                .ignoresSafeArea()
            // The CTA is pinned, as the reference draws it at the foot once the flexible space has taken the rest;
            // what is above it scrolls only when it must (a split screen, the largest type) -- the CTA never does.
            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: 0) {
                        hero(g: g, name: name)
                        rows(g: g).padding(.top, 14)
                    }
                    .padding(EdgeInsets(top: 4, leading: 20, bottom: 12, trailing: 20))
                }
                .scrollBounceBehavior(.basedOnSize)
                PrimaryButton(label: ChatCopy.findNext, action: onFindNext) {
                    BrandIconView(icon: .search, size: 18, stroke: 2.4, tint: .white)
                }
                .fitTapArea()
                .fitAnchor("chat:cta")
                .padding(EdgeInsets(top: 0, leading: 20, bottom: 6, trailing: 20))
            }
        }
    }

    /// The headline's runs for the variant -- one `if` chain, not a nested ternary of literals, which the Swift type
    /// checker can give up on ("expression too complex").
    private func headlineParts(g: Bool, name: String) -> [(String, Bool)] {
        if g {
            return [(ChatCopy.gHeadlineLead, false), (ChatCopy.gHeadlineItalic, true), (ChatCopy.gHeadlineRest, false)]
        }
        return [(ChatCopy.hHeadlineLead(name), false), (ChatCopy.hHeadlineItalic, true), (ChatCopy.hHeadlineRest, false)]
    }

    private func hero(g: Bool, name: String) -> some View {
        VStack(spacing: 0) {
            MatchPhoto(name: name, photoURL: photoURL, size: 72)
                .overlay(alignment: .bottomTrailing) {
                    BrandIconView(icon: .close, size: 15, stroke: 2.6, tint: .white)
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(Color.liqOrange))
                        .padding(3)
                        .background(ShadowedShape(shape: Circle(), fill: Color.white, shadows: shadowMd))
                        .offset(x: 3, y: 3)
                        .accessibilityHidden(true)
                }
            WashHeadline(
                parts: headlineParts(g: g, name: name),
                fontSize: 26, lineHeightMultiple: 1.15, trackingEm: -0.01, balance: true, centered: true, heading: true)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 16)
            PrettyText(runs: boldRuns(g ? ChatCopy.gBody(name) : ChatCopy.hBody, ChatCopy.outcomeBold),
                       font: chatFont(PS.manropeRegular, 14, .regular), lineHeight: 14 * 1.55, color: .liqMuted,
                       emphasisFont: chatFont(PS.manropeBold, 14, .bold), emphasisColor: .liqFg, centered: true)
                .padding(.top, 12)
        }
        .padding(EdgeInsets(top: 26, leading: 24, bottom: 24, trailing: 24))
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 28).fill(Gradients.lilac()))
    }

    /// The chat's G and H keep their one row.
    private func rows(g: Bool) -> some View {
        row(icon: .shieldCheck, fill: Color.liqSuccess.opacity(0.12), tint: .liqSuccessFg,
            runs: boldRuns(g ? ChatCopy.gRow(outcome.name) : ChatCopy.hRow, ChatCopy.outcomeBold), index: 0)
    }

    /// Date 02's one row keeps its centred tile.
    private func row(icon: BrandIcon, fill: Color, tint: Color, runs: [(String, Bool)], index: Int) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14)
        return HStack(alignment: .center, spacing: 12) {
            IconTile(size: 34, radius: 11, fill: fill, icon: icon, iconSize: 17, tint: tint, stroke: 2)
                .fitAnchor("outcome:tile:\(index)")
            PrettyText(runs: runs,
                       font: chatFont(PS.manropeRegular, 13, .regular), lineHeight: 13 * 1.42, color: .liqFg,
                       emphasisFont: chatFont(PS.manropeBold, 13, .bold), emphasisColor: .liqFg)
                .frame(maxWidth: .infinity, alignment: .leading)
                // Only the text is centred on the 34 tile when it is a line or two; taller, it fills the row.
                .frame(minHeight: 0, alignment: .center)
        }
        // Pad 13 plus the 1 px border, which CSS counts in the box.
        .padding(14)
        .background(shape.fill(Color.liqElevated))
        .overlay(shape.strokeBorder(Color.liqBorderSoft, lineWidth: 1))
        .fitAnchor("outcome:row:\(index)")
    }
}
