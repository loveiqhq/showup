// CallOffCard.swift
// ShowUp · Date 11's ONE card in the chat thread (SHOWUP-215), from `CallOffCard` in `screen-call-off-reference.jsx`.
// Android's `CallOffCard.kt`.
//
// Five modes -- offer, waiting, received, declined, kept -- in one place: it changes in place, never as a second card, scrolls
// with the thread, and the thread reveals it when its mode changes (`ThreadScroll`'s `footKey`). The decisions are
// `CallOffRules`'; this draws. Its buttons are inert while an answer is sending, and a failure shows the chat's own send
// error under them, which tries the same action again.

import SwiftUI

/// The card. `meet` is the latest agreed meet time in the device's clock; `width` is the thread's, for the `kept` line.
///
/// The container: radius 16, pad 12 13, gap 10, ink 4 % -- and, in `received`, the dark-red 9 % with a 1.5 border in the tone's
/// chip border, which CSS counts in the box (so 13.5 / 14.5 there). The header: the tile 28 / 9 (white, `calendar` 15 / 2.3, or
/// `clock` while waiting) 10 before the head (14 / 700 / 1.3 in the ink) and the body (12.5 / 1.4 muted, bold runs 700 in the ink)
/// 3 below it. The buttons: pills, at least 44, 14 / 700, filled in the tone or white with a 1.5 border in it.
struct CallOffCard: View {
    let mode: CardMode
    let name: String
    let meet: String
    var width: CGFloat = 343
    var sending = false
    var failed = false
    var onRequest: () -> Void = {}
    var onAgree: () -> Void = {}
    var onKeep: () -> Void = {}
    var onCancelAlone: () -> Void = {}
    var onRetry: () -> Void = {}

    private let tone = ReasonTone.darkRed

    var body: some View {
        Group {
            if mode == .kept {
                SystemLine(text: CallOffCopy.kept(meet: meet), icon: .check, success: true, width: width)
                    .fitAnchor(FitAnchorID.callOffCard)
            } else {
                card
            }
        }
        // The card changes in place: VoiceOver hears the new title, as a polite live region does on Android.
        .onChange(of: mode) { _, _ in AccessibilityNotification.Announcement(head).post() }
    }

    private var received: Bool { mode == .request }

    private var card: some View {
        let shape = RoundedRectangle(cornerRadius: 16)
        let pad: CGFloat = received ? 1.5 : 0
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                IconTile(size: 28, radius: 9, fill: Color.liqElevated, icon: mode == .waiting ? .clock : .calendar,
                         iconSize: 15, tint: tone.fg, stroke: 2.3)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    PrettyText(head, font: chatFont(PS.manropeBold, 14, .bold), lineHeight: 14 * 1.3, color: .liqFg)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityAddTraits(.isHeader)
                    PrettyText(runs: boldPairs(bodyRuns), font: chatFont(PS.manropeRegular, 12.5, .regular),
                               lineHeight: 12.5 * 1.4, color: .liqMuted,
                               emphasisFont: chatFont(PS.manropeBold, 12.5, .bold), emphasisColor: .liqFg)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 3)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            buttons
            if failed {
                ChangeRetryLine(message: ChatCopy.sendFailed, onRetry: { if !sending { onRetry() } })
                    .fitAnchor(FitAnchorID.callOffError)
            }
        }
        .padding(EdgeInsets(top: 12 + pad, leading: 13 + pad, bottom: 12 + pad, trailing: 13 + pad))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(shape.fill(received ? tone.bg : Color.liqFg.opacity(0.04)))
        .overlay { if received { shape.strokeBorder(tone.chipBorder, lineWidth: 1.5) } }
        .fitAnchor(FitAnchorID.callOffCard)
    }

    private var head: String {
        switch mode {
        case .offer: return CallOffCopy.offerHead
        case .waiting: return CallOffCopy.waitingHead
        case .request: return CallOffCopy.receivedHead(name)
        case .declined: return CallOffCopy.declinedHead(name)
        case .kept: return CallOffCopy.kept(meet: meet)
        }
    }

    private var bodyRuns: [Run] {
        switch mode {
        case .offer: return CallOffCopy.offerBody(name, meet: meet)
        case .waiting: return CallOffCopy.waitingBody(name, meet: meet)
        case .request: return CallOffCopy.receivedBody(name, meet: meet)
        case .declined: return [Run(text: CallOffCopy.declinedBody(meet: meet))]
        case .kept: return []
        }
    }

    @ViewBuilder private var buttons: some View {
        switch mode {
        case .offer:
            CallOffPill(label: CallOffCopy.offerButton, filled: true, tone: tone, inert: sending,
                        anchor: FitAnchorID.callOffPrimary, action: onRequest)
        case .request:
            StatusFlexPair(gap: 8, firstBase: 3, secondBase: 0) {
                CallOffPill(label: CallOffCopy.keepTheDate, filled: false, tone: tone, inert: sending,
                            anchor: FitAnchorID.callOffSecondary, action: onKeep)
                CallOffPill(label: CallOffCopy.agree, filled: true, tone: tone, inert: sending,
                            anchor: FitAnchorID.callOffPrimary, action: onAgree)
            }
        case .declined:
            StatusFlexPair(gap: 8, firstBase: 0, secondBase: 3) {
                CallOffPill(label: CallOffCopy.keepTheDate, filled: true, tone: tone, inert: sending,
                            anchor: FitAnchorID.callOffPrimary, action: onKeep)
                CallOffPill(label: CallOffCopy.cancelMyDate, filled: false, tone: tone, inert: sending,
                            anchor: FitAnchorID.callOffSecondary, action: onCancelAlone)
            }
        case .waiting, .kept:
            EmptyView()
        }
    }
}

/// One of the card's pills: at least 44 tall, 14 / 700, padding 0 12, filled in the tone with white words or white with the
/// tone's words and a 1.5 border. Inert (disabled, no fade) while an answer is on its way.
private struct CallOffPill: View {
    let label: String
    let filled: Bool
    let tone: ReasonTone
    let inert: Bool
    let anchor: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label).font(F.manrope(14, .bold)).foregroundColor(filled ? Color.liqElevated : tone.fg)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12).padding(.vertical, 8)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Capsule().fill(filled ? tone.fg : Color.liqElevated))
                .overlay { if !filled { Capsule().strokeBorder(tone.chipBorder, lineWidth: 1.5) } }
        }
        .buttonStyle(PressScale())
        .fitTapArea()
        .fitAnchor(anchor)
        .disabled(inert)
    }
}
