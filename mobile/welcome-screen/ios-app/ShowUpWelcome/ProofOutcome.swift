// ProofOutcome.swift
// ShowUp · `ProofOutcome` and `proofRow`, the ONE outcome screen of the proof rework (SHOWUP-214), from
// `screen-cancel-my-date-reference.jsx`. Android's `ProofOutcome.kt`.
//
// Built once, here, for Date 07's F (you cancelled), G and H ({name} had to cancel): a hero card, an optional slot under
// it (the quote), the rows, a flexible space, one CTA. Dates 06, 09, 11 and 12 reuse it when their own update stories
// migrate them. Date 08's frames A to E are on it (SHOWUP-217); Date 09's `PartnerEndedScreen` keeps its own layout. The
// rows held are only the ones the shared frames use; Date 08's review rows live in its own copy.
//
// The hero, the top slot and the rows scroll, and only when they overflow; the 14 floor and the CTA are pinned under them,
// so a tall phone sees the CTA at the foot and a short one never loses it (SHOWUP-217). No absolute Y.
// The words are `CancelCopy`'s: every literal of the flow lives in the one file the checker reads.

import SwiftUI

/// The ids the tests read, one place.
extension FitAnchorID {
    static let proofHero = "proof:hero"
    static let proofQuote = "proof:quote"
    static let proofCta = "proof:cta"
    /// The rows' column, so the fit test can ask that the CTA lies below the last of them.
    static let proofRows = "proof:rows"
    static let proofColumn = "proof:column"
    static let proofViewport = "proof:viewport"
    static func proofRow(_ index: Int) -> String { "proof:row:\(index)" }
    static func proofTile(_ index: Int) -> String { "proof:tile:\(index)" }
}

/// `lilac` is "not on you / thank-you", `blush` is "counts as not confirmed": the hero's gradient, the badge's and the
/// tiles' accent.
enum ProofTone: Equatable, Sendable { case lilac, blush }

/// One outcome row: its mark, its words (bold runs in the ink), and whether it is a `good` row (a green tile).
struct ProofRow: Equatable, Sendable {
    let icon: BrandIcon
    let runs: [Run]
    var good = false
}

/// The shared rows, as the reference's `proofRow`. A function where the words carry the match's name.
enum ProofRows {
    static let notConfirmed = ProofRow(icon: .calendar, runs: CancelCopy.rowNotConfirmed)
    static func neverAgain(_ name: String) -> ProofRow { ProofRow(icon: .userX, runs: CancelCopy.rowNeverAgain(name)) }
    static let searchOpen = ProofRow(icon: .search, runs: CancelCopy.rowSearchOpen)
    static let confirmed = ProofRow(icon: .shieldCheck, runs: CancelCopy.rowConfirmed, good: true)
    static let doesntCount = ProofRow(icon: .shieldCheck, runs: CancelCopy.rowDoesntCount, good: true)
}

/// The id at the very end of the column, for `proofOutcomeScrollsToEnd`. A file-scope `let` String, as ModalShell's.
private let proofEnd = "proof.outcome.end"

private struct ProofOutcomeScrollsToEndKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// EVIDENCE ONLY, false in the app: the column comes to rest at its end, so a still picture at 375 x 667 shows the CTA
    /// reached by scrolling. Only the sample frames and the evidence harness set it.
    var proofOutcomeScrollsToEnd: Bool {
        get { self[ProofOutcomeScrollsToEndKey.self] }
        set { self[ProofOutcomeScrollsToEndKey.self] = newValue }
    }
}

/// The hero atmosphere (0.26 / 0.22), column pad 8 20 0 inside the safe area. The hero card (padding 28 24, radius 28,
/// centred): the avatar 76 with its badge, the title (Lora 700 27 / 1.15, -0.01em, balanced, the italic run washed) and
/// the body (14 / 1.55 muted). Then `top` (16 below), the rows (16 below, gap 10), and pinned under them a floor of 14 and
/// the CTA, 6 above the foot.
struct ProofOutcomeScreen: View {
    let name: String
    let photoURL: URL?
    var tone: ProofTone = .lilac
    /// (text, isTheWashedRun): one washed word or phrase per title.
    let title: [(String, Bool)]
    var bodyText: String? = nil
    /// The slot under the hero: G and H's quote card.
    var top: AnyView? = nil
    let rows: [ProofRow]
    /// The slot between the rows and the CTA (the reference's `extra`): Date 11's Match again card, which draws its own 10 above.
    /// Nil leaves Date 07 and Date 08 exactly as they were.
    var extra: AnyView? = nil
    var cta: String = CancelCopy.cta
    var onCta: () -> Void = {}
    /// The badge glyph on the avatar: `x` by default.
    var badgeIcon: BrandIcon = .close
    /// The reference's `ctaIcon`: the search glyph by default, nil for a text-only CTA (Date 08's review CTAs).
    var ctaIcon: BrandIcon? = .search
    /// The hero's side padding: 24, and 22 on Date 08's E (the reference's own number for it).
    var heroPadH: CGFloat = 24

    @Environment(\.proofOutcomeScrollsToEnd) private var scrollsToEnd

    private var accent: Color { tone == .blush ? .liqOrange : .liqPurple }

    var body: some View {
        ZStack {
            Color.liqCream.ignoresSafeArea()
            WelcomeBackdrop(peachWash: false, placement: .atmosphere, orangeAlpha: 0.26, violetAlpha: 0.22)
                .ignoresSafeArea()
            // The hero, the optional card and the rows are the one region that scrolls, and only when it overflows; the 14 floor
            // and the CTA are pinned under it, so the primary action is reachable on every phone (SHOWUP-217: E's four rows
            // overflow 375 x 667). When everything fits the region fills the space and the CTA sits at the foot, as before.
            ScrollViewReader { proxy in
                VStack(spacing: 0) {
                    ScrollView {
                        // Spacing 0: SwiftUI's spacing would be added on both sides of a flexible space.
                        VStack(spacing: 0) {
                            hero
                            if let top {
                                top.padding(.top, 16)
                            }
                            rowsColumn.padding(.top, 16)
                                .fitAnchor(FitAnchorID.proofRows)
                            if let extra { extra }
                            Color.clear.frame(height: 0).id(proofEnd)
                        }
                        .padding(EdgeInsets(top: 8, leading: 20, bottom: 0, trailing: 20))
                        .frame(maxWidth: .infinity, alignment: .top)
                        .fitAnchor(FitAnchorID.proofColumn)
                    }
                    .modifier(NoBounceWhenItFits())
                    .fitAnchor(FitAnchorID.proofViewport)
                    // The memberwise init, as MatchMateCard's, for `cssGradient`: the reference's 135deg runs corner to
                    // corner of a square only (PIXEL-201, PIXEL-217), as Android's ProofOutcome draws it.
                    PrimaryButton(label: cta, action: onCta, leading: {
                        if let ctaIcon {
                            BrandIconView(icon: ctaIcon, size: 18, stroke: 2.4, tint: .white).accessibilityHidden(true)
                        }
                    }, trailing: { EmptyView() }, cssGradient: true)
                    .fitTapArea()
                    .fitAnchor(FitAnchorID.proofCta)
                    // Pinned under the scroll, which clips: a Match again button scrolled below the fold passes beneath it.
                    .fitPinnedBar()
                    .padding(EdgeInsets(top: 14, leading: 20, bottom: 6, trailing: 20))
                }
                .onAppear {
                    guard scrollsToEnd else { return }
                    proxy.scrollTo(proofEnd, anchor: .bottom)
                    // Again once laid out, as ModalShell does: the first call can run before the column has its height.
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 120_000_000)
                        proxy.scrollTo(proofEnd, anchor: .bottom)
                    }
                }
            }
        }
    }

    /// The hero card. The title's 12 below is the reference's own margin, drawn whether or not a body follows.
    private var hero: some View {
        VStack(spacing: 0) {
            MatchPhoto(name: name, photoURL: photoURL, size: 76)
                .overlay(alignment: .bottomTrailing) { badge }
            WashHeadline(parts: title, fontSize: 27, lineHeightMultiple: 1.15, trackingEm: -0.01, balance: true,
                         centered: true, cssLineBox: true, heading: true)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 16)
            Color.clear.frame(height: 12)
            if let bodyText {
                PrettyText(bodyText, font: chatFont(PS.manropeRegular, 14, .regular), lineHeight: 14 * 1.55, color: .liqMuted,
                           centered: true)
            }
        }
        .padding(EdgeInsets(top: 28, leading: heroPadH, bottom: 28, trailing: heroPadH))
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 28).fill(heroFill))
        .fitAnchor(FitAnchorID.proofHero)
    }

    /// `--su-grad-blush` or `--su-grad-lilac`, top to bottom.
    private var heroFill: LinearGradient {
        LinearGradient(colors: tone == .lilac ? Color.suGradLilac : Color.suGradBlush, startPoint: .top, endPoint: .bottom)
    }

    /// The badge 30 at right -3 / bottom -3: the reference's 3 px white border sits inside its 30 box, so the coloured disc
    /// is 24 in a 3 white ring under `--liq-shadow-md`, with `x` 15 / 2.6.
    private var badge: some View {
        BrandIconView(icon: badgeIcon, size: 15, stroke: 2.6, tint: .white)
            .frame(width: 24, height: 24)
            .background(Circle().fill(accent))
            .padding(3)
            .background(ShadowedShape(shape: Circle(), fill: Color.white, shadows: shadowMd))
            .offset(x: 3, y: 3)
            .accessibilityHidden(true)
    }

    private var rowsColumn: some View {
        VStack(spacing: 10) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                rowView(row, index: index)
            }
        }
    }

    /// One row: padding 14, radius 14, white, 1 px `border-soft`, gap 12; the tile 36 / 12 coloured by the tone (green on a
    /// `good` row) with its 18 / 2 icon; the text 13.5 / 1.45 in the ink, bold runs 700.
    private func rowView(_ row: ProofRow, index: Int) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14)
        let tint = row.good ? Color.liqSuccessFg : accent
        let fill = row.good ? Color.liqSuccess.opacity(0.12) : accent.opacity(0.12)
        // No `alignItems` in the reference: the tile tops the row and only the text is centred on it.
        return HStack(alignment: .top, spacing: 12) {
            IconTile(size: 36, radius: 12, fill: fill, icon: row.icon, iconSize: 18, tint: tint, stroke: 2)
                .fitAnchor(FitAnchorID.proofTile(index))
                .accessibilityHidden(true)
            PrettyText(runs: boldPairs(row.runs),
                       font: chatFont(PS.manropeRegular, 13.5, .regular), lineHeight: 13.5 * 1.45, color: .liqFg,
                       emphasisFont: chatFont(PS.manropeBold, 13.5, .bold), emphasisColor: .liqFg, pretty: false)
                .frame(maxWidth: .infinity, alignment: .leading)
                // A line or two is centred on the 36 tile; taller, the text sets the row's height.
                .frame(minHeight: 36, alignment: .center)
        }
        // The reference's 14 inside its 1 px border: CSS counts the border in the box, SwiftUI only draws it.
        .padding(15)
        .background(shape.fill(Color.liqElevated))
        .overlay(shape.strokeBorder(Color.liqBorderSoft, lineWidth: 1))
        .accessibilityElement(children: .combine)
        .fitAnchor(FitAnchorID.proofRow(index))
    }
}

// MARK: the three frames

/// F · the canceller after Cancel my date: blush, no review (proof rules 9).
struct CancelledByYouScreen: View {
    let outcome: EndedOutcome
    var photoURL: URL? = nil
    var onFindNext: () -> Void = {}

    var body: some View {
        ProofOutcomeScreen(
            name: outcome.name, photoURL: photoURL, tone: .blush,
            title: [(CancelCopy.fTitleLead, false), (CancelCopy.fTitleItalic, true)],
            bodyText: CancelCopy.fBody(outcome.name),
            rows: [ProofRows.notConfirmed, ProofRows.neverAgain(outcome.name), ProofRows.searchOpen],
            onCta: onFindNext)
    }
}

/// G and H · what the person cancelled on sees: lilac, the other person's message in a quote card (only when the server
/// sent one), H's confirmed row when this person had tapped I'm here already.
struct PartnerCancelledScreen: View {
    let outcome: EndedOutcome
    var photoURL: URL? = nil
    var onFindNext: () -> Void = {}

    var body: some View {
        let name = outcome.name
        let here = outcome.youWereHere
        ProofOutcomeScreen(
            name: name, photoURL: photoURL, tone: .lilac,
            title: [(CancelCopy.gTitleLead(name), false), (CancelCopy.gTitleItalic, true)],
            bodyText: here ? CancelCopy.hBody : CancelCopy.gBody,
            top: quote(name),
            rows: [here ? ProofRows.confirmed : ProofRows.doesntCount, ProofRows.neverAgain(name), ProofRows.searchOpen],
            onCta: onFindNext)
    }

    /// The quote card: padding 14 16, radius 18, white, 1 px `border-soft`, gap 6. The label 11 / 800, tracking .06em,
    /// uppercase; then the message in curly quotes, 14.5 / 1.5 in the ink. Absent when no message is stored (a legacy
    /// cancel, or the canceller's account was deleted).
    private func quote(_ name: String) -> AnyView? {
        guard let message = outcome.cancelMessage, !message.isEmpty else { return nil }
        let shape = RoundedRectangle(cornerRadius: 18)
        var label = PrettyText(CancelCopy.quoteLabel(name).uppercased(), font: chatFont(PS.manropeXBold, 11, .heavy),
                               lineHeight: 11 * 1.366, color: .liqSubtle)
        label.tracking = 0.06 * 11
        label.pretty = false
        return AnyView(
            VStack(alignment: .leading, spacing: 6) {
                // Drawn in capitals as CSS `text-transform` does; VoiceOver reads the ticket's own string.
                label.frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityLabel(Text(CancelCopy.quoteLabel(name)))
                PrettyText(CancelCopy.quote(message), font: chatFont(PS.manropeRegular, 14.5, .regular),
                           lineHeight: 14.5 * 1.5, color: .liqFg)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            // Pad 14 16, plus the 1 pt border, which CSS counts in the box.
            .padding(EdgeInsets(top: 15, leading: 17, bottom: 15, trailing: 17))
            .frame(maxWidth: .infinity)
            .background(shape.fill(Color.liqElevated))
            .overlay(shape.strokeBorder(Color.liqBorderSoft, lineWidth: 1))
            .accessibilityElement(children: .combine)
            .fitAnchor(FitAnchorID.proofQuote))
    }
}
