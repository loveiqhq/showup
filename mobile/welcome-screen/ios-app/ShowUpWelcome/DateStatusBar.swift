// DateStatusBar.swift
// ShowUp · K and M, the date status bar (SHOWUP-211, Date 03), from `DateStatusBar` in `screen-imhere-reference.jsx`.
// Android's `DateStatusBar.kt`.
//
// The Date screen's footer slot once the person's own I'm here is stored (R15: the swap is on the state, never by Y).
// Date 06 built its one state as `EndDateBar` (SHOWUP-197, from the same kit component); this is that bar EXTENDED,
// never forked: M is exactly it, and K stacks the question over `{name} is here` and `End date`, because two buttons do
// not fit one row at 390 (the reference's 4 Dec 2026 note). `EndDateBar` now draws M through here.
//
// NO BACKDROP BLUR. `rgba(255,251,247,.96)` + `blur(20px)` is composited: the tint at 96 % over the cream, opaque, so
// what scrolls behind never shows through (the 193 rule for glass bars, as `EndDateBar` had it).
//
// END DATE IS LOCKED BEFORE THE MEET TIME (SHOWUP-213 A, R11): `endFrom` draws it disabled as `From {meet}`, in M and K alike.
//
// END DATE WAITS FOR THE SWITCH. Date 06's end routes are behind the server's `DATE_ENDS_ENABLED`; with them off
// `onEnd` is nil and no End date is drawn. K keeps `{name} is here` (this ticket's), full width; M, whose one line and
// one button are both about End date, is the host's to leave out.

import SwiftUI
import UIKit

/// `{name} is here`'s side padding (`0 14px`, no border) and End date's (`0 16px` inside the 1.5 border).
let statusPartnerPad: CGFloat = 14
let statusEndPad: CGFloat = 17.5

/// The locked End date's side padding: `0 16px` inside a 1 pt border, not the 1.5 one.
let statusLockedPad: CGFloat = 17

/// K's two buttons as CSS lays out two `flex: 1` siblings (`flex-basis: 0%`, border-box): each starts from its own
/// padding and border -- `firstBase` for `{name} is here`, `secondBase` for End date -- and they share the rest of the
/// row equally, so End date is the wider by the difference (the Task 5 pixel audit: equal halves put End date's edge off
/// by its half of the difference). Returns the two widths for a row `width` wide with `gap` between them.
func flexPairWidths(width: CGFloat, gap: CGFloat, firstBase: CGFloat, secondBase: CGFloat) -> (first: CGFloat, second: CGFloat) {
    let share = (width - gap - firstBase - secondBase) / 2
    let first = max(0, firstBase + share)
    return (first, max(0, width - gap - first))
}

/// Padding 10 14 under a 1 pt `border-top` (the soft border). M: one row, centred, gap 12 -- the calendar tile (38,
/// radius 12, violet 10 %, `calendar` 19 / 2.1), the text (13.5 / 700 over 11.5 / 1.35 muted, pretty) and `End date`
/// (h 40, pad 0 16, pill, white, 1.5 violet border, 14 / 700, nowrap); `End date` goes under the text, full width, 10
/// below, only where the text would otherwise break a word. K (`onPartnerHere` given): a column, gap 10, the tile and
/// text on top, then the two buttons in a row, gap 8, each `flex: 1` -- `{name} is here` (h 40, pad 0 14, violet,
/// `--liq-shadow-violet`, `users` 16 / 2.3, gap 7, white 14 / 700) and `End date`. Every button is drawn at 40 and
/// answers at 44; a pair that no longer fits one row at the largest type stacks, in the same order.
struct DateStatusBar: View {
    let name: String
    /// End date (Date 06's B); nil while the end routes are off, and then no End date is drawn.
    let onEnd: (() -> Void)?
    /// K: `{name} is here`, which opens L. Nil is M.
    var onPartnerHere: (() -> Void)? = nil
    /// Date 06 (SHOWUP-213, R11): the agreed meet time, formatted, while the screen's clock is before it. End date is then
    /// locked -- disabled, `From {meet}` with a clock icon, in both bar states -- and `onEnd` is not called. Nil: from the
    /// meet time on. The host re-evaluates it on every clock tick, so the button enables at the meet time to the second.
    var endFrom: String? = nil

    @ScaledMetric(relativeTo: .body) private var typeScale: CGFloat = 1

    private var line: String {
        onPartnerHere != nil ? ImHereCopy.named(ImHereCopy.statusWaitingLine, name) : ImHereCopy.statusBothLine
    }

    /// The narrowest the tile and its text can be without breaking a word: the tile, its 12, and the longest word.
    private var infoMinWidth: CGFloat {
        let title = widestWordWidth(ImHereCopy.named(ImHereCopy.barTitle, name), chatFont(PS.manropeBold, 13.5, .bold))
        let words = widestWordWidth(line, chatFont(PS.manropeRegular, 11.5, .regular))
        return 38 + 12 + max(title, words) * typeScale
    }

    var body: some View {
        content
            // 10 14, and the 1 pt rule above the content: CSS counts a border in the box.
            .padding(EdgeInsets(top: 11, leading: 14, bottom: 10, trailing: 14))
            .frame(maxWidth: .infinity)
            .background {
                ZStack {
                    Color.liqCream
                    Color.liqCream.opacity(0.96)
                }
            }
            .overlay(alignment: .top) { Rectangle().fill(Color.liqBorderSoft).frame(height: 1) }
            .fitAnchor(FitAnchorID.endBar)
    }

    @ViewBuilder private var content: some View {
        if let onPartnerHere {
            VStack(alignment: .leading, spacing: 10) {
                info
                if let onEnd {
                    StatusFlexPair(gap: 8, firstBase: statusPartnerPad * 2, secondBase: (endFrom != nil ? statusLockedPad : statusEndPad) * 2) {
                        partnerButton(onPartnerHere)
                        endButton(onEnd)
                    }
                } else {
                    partnerButton(onPartnerHere)
                }
            }
        } else if let onEnd {
            StatusInfoBesideEnd(minInfoWidth: infoMinWidth) {
                info
                endButton(onEnd)
            }
        } else {
            info
        }
    }

    /// The tile and the two lines, gap 12, centred.
    private var info: some View {
        HStack(alignment: .center, spacing: 12) {
            BrandIconView(icon: .calendar, size: 19, stroke: 2.1, tint: .liqPurple)
                .frame(width: 38, height: 38)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.liqPurple.opacity(0.10)))
                .fitAnchor(FitAnchorID.endBarTile)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(ImHereCopy.named(ImHereCopy.barTitle, name))
                    .font(F.manrope(13.5, .bold)).foregroundColor(.liqFg)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                PrettyText(line, font: chatFont(PS.manropeRegular, 11.5, .regular), lineHeight: 11.5 * 1.35,
                           color: .liqMuted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .fitAnchor(FitAnchorID.statusBarText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// `End date`: white, the 1.5 violet border, violet 14 / 700. It fills the width its parent gives it: K's `flex: 1`
    /// share, M's own width (its ideal), or the full row once M stacks. `endFrom` set is the locked state (SHOWUP-213 A):
    /// the raised fill, the subtle ink, a 1 pt soft border, `clock` 15 / 2.2 and `From {meet}`, gap 7. A disabled
    /// `Button`, as the bar's `From {meet − 10}` is: nothing to tap, no press, no event, and VoiceOver reads it "dimmed"
    /// (Android's disabled role). A plain view with the button trait read as a live button: `.disabled` only dims a control.
    @ViewBuilder private func endButton(_ onEnd: @escaping () -> Void) -> some View {
        if let endFrom {
            Button(action: {}) {
                HStack(spacing: 7) {
                    BrandIconView(icon: .clock, size: 15, stroke: 2.2, tint: .liqSubtle)
                        .accessibilityHidden(true)
                    // One line, as the reference's nowrap draws it, until the largest type on the narrowest phone, where
                    // it wraps inside the pill rather than running out of it (as `{name} is here` already does).
                    Text(DateEndCopy.endFrom(endFrom))
                        .font(F.manrope(14, .bold)).foregroundColor(.liqSubtle)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                // Pad 0 16 plus the 1 pt border CSS counts in the width.
                .padding(.horizontal, statusLockedPad)
                .frame(maxWidth: .infinity, minHeight: 40)
                .background(Capsule().fill(Color.liqRaised))
                .overlay(Capsule().strokeBorder(Color.liqBorderSoft, lineWidth: 1))
            }
            .buttonStyle(PressScale())
            .disabled(true)
            .fitAnchor(FitAnchorID.endBarButton)
        } else {
            liveEndButton(onEnd)
        }
    }

    private func liveEndButton(_ onEnd: @escaping () -> Void) -> some View {
        Button(action: onEnd) {
            Text(ImHereCopy.endDate)
                .font(F.manrope(14, .bold)).foregroundColor(.liqPurple)
                .lineLimit(1)
                .fixedSize()
                // Pad 0 16 plus the 1.5 border CSS counts in the width.
                .padding(.horizontal, statusEndPad)
                .frame(maxWidth: .infinity, minHeight: 40)
                .background(Capsule().fill(Color.liqElevated))
                .overlay(Capsule().strokeBorder(Color.liqPurple, lineWidth: 1.5))
                .overflowTapTarget(wide: true)
        }
        .buttonStyle(PressScale())
        .fitAnchor(FitAnchorID.endBarButton)
    }

    /// K's `{name} is here`: violet, its glow, `users` before the name. One line wherever it fits, which is every size
    /// Android has (to 200 %); past it, at iOS's largest sizes on a 320 phone, the one line is wider than the bar (CI's
    /// fit sweep, 12 Dec 2026: 313 in 292 at AX5, and with no End date it pushed the bar and the column off the screen),
    /// so there it wraps between words, centred, rather than leave the screen. The type is never shrunk.
    private func partnerButton(_ onPartnerHere: @escaping () -> Void) -> some View {
        Button(action: onPartnerHere) {
            HStack(spacing: 7) {
                BrandIconView(icon: .users, size: 16, stroke: 2.3, tint: .white)
                    .accessibilityHidden(true)
                Text(ImHereCopy.named(ImHereCopy.partnerIsHere, name))
                    .font(F.manrope(14, .bold)).foregroundColor(.white)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, statusPartnerPad)
            .frame(maxWidth: .infinity, minHeight: 40)
            .background(ShadowedPill(fill: Color.liqPurple, shadows: shadowViolet))
            .overflowTapTarget(wide: true)
        }
        .buttonStyle(PressScale())
        .fitAnchor(FitAnchorID.statusBarPartner)
    }
}

/// M's one row: the tile and the line beside `End date` (gap 12, centred, the button at its own width on the right)
/// while the line keeps its longest word whole (`minInfoWidth`). Past that -- 200 % type on a 320 phone, where
/// `finished.` broke in two (Android's Task 5 fit sweep) -- `End date` goes under the text, full width, 10 below: K's own
/// gap, and the I'm here bar's answer to the same squeeze. The type is never shrunk and no word is ever broken. Two
/// subviews: the info, then End date.
private struct StatusInfoBesideEnd: Layout {
    let minInfoWidth: CGFloat
    private let gap: CGFloat = 12
    private let under: CGFloat = 10

    private struct Plan {
        var size: CGSize
        var frames: [CGRect]
    }

    private func plan(_ width: CGFloat, _ subviews: Subviews) -> Plan {
        guard subviews.count == 2 else { return Plan(size: .zero, frames: []) }
        let end = subviews[1].sizeThatFits(.unspecified)
        if minInfoWidth + gap + end.width <= width {
            let info = subviews[0].sizeThatFits(ProposedViewSize(width: max(0, width - gap - end.width), height: nil))
            let h = max(info.height, end.height)
            return Plan(size: CGSize(width: width, height: h), frames: [
                CGRect(x: 0, y: (h - info.height) / 2, width: max(0, width - gap - end.width), height: info.height),
                CGRect(x: width - end.width, y: (h - end.height) / 2, width: end.width, height: end.height),
            ])
        }
        let info = subviews[0].sizeThatFits(ProposedViewSize(width: width, height: nil))
        let full = subviews[1].sizeThatFits(ProposedViewSize(width: width, height: nil))
        return Plan(size: CGSize(width: width, height: info.height + under + full.height), frames: [
            CGRect(x: 0, y: 0, width: width, height: info.height),
            CGRect(x: 0, y: info.height + under, width: width, height: full.height),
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

/// K's two buttons at `flexPairWidths` in one row, centred on each other; a pair whose label does not fit its share
/// stacks, full width, in the same order, `gap` apart, as `ButtonPair` does. Two subviews.
struct StatusFlexPair: Layout {
    let gap: CGFloat
    let firstBase: CGFloat
    let secondBase: CGFloat

    private struct Plan {
        var size: CGSize
        var frames: [CGRect]
    }

    private func plan(_ width: CGFloat, _ subviews: Subviews) -> Plan {
        guard subviews.count == 2 else { return Plan(size: .zero, frames: []) }
        let widths = flexPairWidths(width: width, gap: gap, firstBase: firstBase, secondBase: secondBase)
        // A label "fits" when its button's single-line width does: the button's own ideal width.
        let a = subviews[0].sizeThatFits(.unspecified)
        let b = subviews[1].sizeThatFits(.unspecified)
        if a.width <= widths.first && b.width <= widths.second {
            let ha = subviews[0].sizeThatFits(ProposedViewSize(width: widths.first, height: nil)).height
            let hb = subviews[1].sizeThatFits(ProposedViewSize(width: widths.second, height: nil)).height
            let h = max(ha, hb)
            return Plan(size: CGSize(width: width, height: h), frames: [
                CGRect(x: 0, y: (h - ha) / 2, width: widths.first, height: ha),
                CGRect(x: width - widths.second, y: (h - hb) / 2, width: widths.second, height: hb),
            ])
        }
        let ha = subviews[0].sizeThatFits(ProposedViewSize(width: width, height: nil)).height
        let hb = subviews[1].sizeThatFits(ProposedViewSize(width: width, height: nil)).height
        return Plan(size: CGSize(width: width, height: ha + gap + hb), frames: [
            CGRect(x: 0, y: 0, width: width, height: ha),
            CGRect(x: 0, y: ha + gap, width: width, height: hb),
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

#Preview("Date status bar · K · 320") {
    VStack {
        Spacer()
        DateStatusBar(name: "Leonie", onEnd: {}, onPartnerHere: {})
    }
    .frame(width: 320)
    .background(Color.liqCream)
}

#Preview("Date status bar · M · 430") {
    VStack {
        Spacer()
        DateStatusBar(name: "Leonie", onEnd: {})
    }
    .frame(width: 430)
    .background(Color.liqCream)
}
