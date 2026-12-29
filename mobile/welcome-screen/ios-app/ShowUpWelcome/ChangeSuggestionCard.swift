// ChangeSuggestionCard.swift
// ShowUp · the suggestion in the thread (SHOWUP-196, Date 05 C, F, H, L), `ChangeSuggestionCard` of
// `screen-change-update-reference.jsx`, with its numbers (SHOWUP-221: Keep the original, kept, retired). Android's
// `ChangeSuggestionCard.kt`.
//
// A structured message, not a text one: mine right, theirs left, 84 % of the thread, radius 20, a 1.5 violet border
// at 22 %, the small shadow. The header names who and what, the value is Lora 24 with the old one struck beside it,
// and the footer is the status: waiting (with the compact binding note), the deadline box with `Suggest another`,
// `I agree` and `Keep the original`, agreed, kept, replaced, expired or retired. The last four sit at .55.
//
// The card holds no state: `agreeing` (the request is on its way: every button inert, `I agree` at .6), `keeping` (the
// same for `Keep the original`) and `failed` (L: the red line, which retries) come from the chat's model, which changes
// nothing else until the server confirms. `bindingTime` is the date's CURRENT meet time -- a pending suggestion does
// not move it.

import SwiftUI

/// A label's room to its pill's end: the browser button's own 6 and the 1 px border. At 10 the pair stacked on a 375 phone.
private let changeLabelPad: CGFloat = 7

struct ChangeSuggestionCard: View {
    let suggestion: ChangeSuggestion
    let name: String
    let bindingTime: Date
    let zone: TimeZone
    /// The thread's width: the card is 84 % of it.
    let width: CGFloat
    let agreeing: Bool
    let keeping: Bool
    /// The red line under the buttons, or nil: which answer did not land, and what a tap sends again.
    let failed: (line: String, retry: () -> Void)?
    let onAgree: () -> Void
    let onKeep: () -> Void
    /// Nil once a new suggestion can no longer be made (cutoff, an I'm here): `I agree` and `Keep the original` are left.
    let onCounter: (() -> Void)?

    var body: some View {
        let mine = suggestion.byYou
        let isTime = suggestion.kind == .time
        let faded = suggestion.status != .pending && suggestion.status != .agreed
        let value = isTime ? suggestion.time.map { changeClock($0, zone: zone) } ?? "" : suggestion.place?.name ?? ""
        let was = isTime ? changeClock(suggestion.wasTime, zone: zone) : suggestion.wasPlaceName ?? ""
        let deadline = changeClock(suggestion.deadline, zone: zone)
        let shape = RoundedRectangle(cornerRadius: 20)
        HStack(spacing: 0) {
            if mine { Spacer(minLength: 0) }
            VStack(alignment: .leading, spacing: 0) {
                head(mine: mine, isTime: isTime, value: value, was: was)
                footer(mine: mine, deadline: deadline)
                Rectangle().fill(Color.liqBorderSoft).frame(height: 1)
                Text(messageTime(suggestion.createdAt, zone: zone))
                    .font(F.manrope(11, .semibold)).foregroundColor(.liqSubtle)
                    .frame(maxWidth: .infinity, alignment: mine ? .trailing : .leading)
                    .padding(.horizontal, 14).padding(.vertical, 7)
            }
            // CSS counts the 1.5 border in the box: everything inside starts 1.5 in.
            .padding(1.5)
            .frame(width: width * 0.84, alignment: .leading)
            .background(ShadowedShape(shape: shape, fill: Color.liqElevated, shadows: shadowSm))
            .clipShape(shape)
            .overlay(shape.strokeBorder(Color.liqPurple.opacity(0.22), lineWidth: 1.5))
            .opacity(faded ? 0.55 : 1)
            // One element to VoiceOver, its two buttons still reachable on their own.
            .accessibilityElement(children: .contain)
            if !mine { Spacer(minLength: 0) }
        }
        .fitAnchor("change:card")
    }

    private func head(mine: Bool, isTime: Bool, value: String, was: String) -> some View {
        let who = mine ? ChangeCopy.cardYou : ChangeCopy.cardThey(name)
        let what = isTime ? ChangeCopy.cardTime : ChangeCopy.cardPlace
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                BrandIconView(icon: isTime ? .clock : .mapPin, size: 13, stroke: 2.4, tint: .liqPurple)
                Text("\(who) · \(what)".uppercased())
                    .font(F.manrope(11, .heavy)).tracking(0.06).foregroundColor(.liqPurple)
            }
            valueRow(value: value, was: was)
                .padding(.top, 6)
            if !isTime, let place = suggestion.place {
                Text("\(placeTypeLabel(place.type)) · \(place.address)")
                    .font(F.manrope(12.5, .regular)).foregroundColor(.liqMuted)
                    .padding(.top, 3)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(EdgeInsets(top: 12, leading: 14, bottom: 13, trailing: 14))
    }

    /// The reference's `align-items: baseline; flex-wrap: wrap; gap: 10`: the old value on the new one's baseline,
    /// dropping to its own line under a long name instead of squeezing or truncating. `ViewThatFits` takes the
    /// one-line form when both fit (the same answer the Date screen's `BaselineWrap` gives) and the stack when not.
    private func valueRow(value: String, was: String) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                valueText(value).fixedSize()
                wasText(was).fixedSize()
            }
            VStack(alignment: .leading, spacing: 10) {
                valueText(value).fixedSize(horizontal: false, vertical: true)
                wasText(was).fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func valueText(_ value: String) -> some View {
        Text(value).font(F.lora(24, bold: true)).foregroundColor(.liqFg).cssLineBox(24 * 1.1)
    }

    private func wasText(_ was: String) -> some View {
        Text(was).font(F.manrope(13, .regular)).foregroundColor(.liqSubtle).strikethrough()
    }

    @ViewBuilder private func footer(mine: Bool, deadline: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            switch suggestion.status {
            case .agreed:
                status(icon: .check, size: 15, stroke: 2.8, ink: .liqSuccessFg, font: F.manrope(13, .bold),
                       text: suggestion.answeredAt.map { ChangeCopy.agreedAt(changeClock($0, zone: zone)) } ?? ChangeCopy.agreed)
            case .replaced:
                settled(ChangeCopy.replaced)
            case .retired:
                settled(ChangeCopy.retired)
            case .kept:
                settled(mine ? ChangeCopy.keptThey(name) : ChangeCopy.keptYou)
            case .expired:
                status(icon: .clock, size: 13, stroke: 2.4, ink: .liqMuted, font: F.manrope(12.5, .bold),
                       text: ChangeCopy.expired(deadline))
            case .pending:
                if mine {
                    status(icon: .clock, size: 13, stroke: 2.4, ink: .liqMuted, font: F.manrope(12.5, .bold),
                           text: ChangeCopy.waitingFor(name))
                    BindingNote(name: name, time: changeClock(bindingTime, zone: zone), deadline: deadline, compact: true)
                } else {
                    DeadlineBox(deadline: deadline, time: changeClock(bindingTime, zone: zone))
                    buttons
                    keepButton
                    if let failed { ChangeRetryLine(message: failed.line, onRetry: failed.retry) }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(EdgeInsets(top: 0, leading: 14, bottom: 13, trailing: 14))
    }

    /// Kept, replaced and retired: one quiet line, 12.5 / 600.
    private func settled(_ text: String) -> some View {
        Text(text).font(F.manrope(12.5, .semibold)).foregroundColor(.liqMuted)
    }

    private func status(icon: BrandIcon, size: CGFloat, stroke: CGFloat, ink: Color, font: Font, text: String) -> some View {
        HStack(spacing: 6) {
            BrandIconView(icon: icon, size: size, stroke: stroke, tint: ink)
            Text(text).font(font).foregroundColor(ink)
        }
    }

    private var busy: Bool { agreeing || keeping }

    /// `Suggest another` first, `I agree` second: h 44 pills, gap 8. While `busy` both are inert; `agreeing` puts
    /// `I agree` at .6. With no `onCounter` (Date 05: no new suggestion after the cutoff or an I'm here, while this one stays
    /// answerable until its deadline) `I agree` stands alone, full width.
    ///
    /// Side by side while both labels fit a half, stacked full width (Suggest another on top, the binding I agree below)
    /// when one does not; a pill is at least 44 and grows with its text, so nothing is cut at any type size.
    @ViewBuilder private var buttons: some View {
        if let onCounter {
            // The reference's two `flex: 1` siblings: the outlined one is wider by its own 1 px border on each side.
            StatusFlexPair(gap: 8, firstBase: 2, secondBase: 0) {
                Button(action: onCounter) {
                    Text(ChangeCopy.suggestAnother).font(F.manrope(13.5, .bold)).foregroundColor(.liqFg)
                        .padding(.horizontal, changeLabelPad).padding(.vertical, 8)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Capsule().fill(Color.liqElevated))
                        .overlay(Capsule().strokeBorder(Color.liqBorder, lineWidth: 1))
                }
                .buttonStyle(PressScale())
                .fitTapArea()
                .disabled(busy)
                agreeButton
            }
        } else {
            agreeButton
        }
    }

    /// The binding `I agree`: sunset pill, the CTA shadow, at least 44 and growing with its text; inert while
    /// `busy`, .6 while `agreeing`.
    private var agreeButton: some View {
        Button(action: onAgree) {
            Text(ChangeCopy.iAgree).font(F.manrope(14, .bold)).foregroundColor(.liqElevated)
                .padding(.horizontal, changeLabelPad).padding(.vertical, 8)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(SunsetFill(shape: Capsule(), shadows: shadowCta))
                .opacity(agreeing ? 0.6 : 1)
        }
        .buttonStyle(PressScale())
        .fitTapArea()
        .disabled(busy)
    }

    /// The third answer (SHOWUP-221): quiet text, 13.5 / 700 muted, pad 0 14, centred, drawn 40 high and answering at 44;
    /// .6 while `keeping`.
    private var keepButton: some View {
        Button(action: onKeep) {
            Text(ChangeCopy.keep).font(F.manrope(13.5, .bold)).foregroundColor(.liqMuted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 14)
                .frame(minHeight: 40)
                .opacity(keeping ? 0.6 : 1)
        }
        .buttonStyle(PressScale())
        .disabled(busy)
        .overflowTapTarget()
        .fitAnchor("change:keep")
        .frame(maxWidth: .infinity)
    }
}

/// The one amber note: clock, then the content (pad 9 11, radius 12, gap 9). Every amber row on the Date screen, the
/// request card and the change-suggestion card draws through this, so the numbers live in one place. Android's `AmberNote`.
struct AmberNote<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) { self.content = content() }

    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            BrandIconView(icon: .clock, size: 15, stroke: 2.4, tint: DeadlineBox.icon)
                .padding(.top, 1)
                .accessibilityHidden(true)
            content
        }
        .padding(EdgeInsets(top: 9, leading: 11, bottom: 9, trailing: 11))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.liqAmberWash))
        .accessibilityElement(children: .combine)
    }
}

/// The amber box: `Answer by {deadline}` and what stays binding until then. Shared with the request card on the Date
/// screen, which draws the same box (the ticket: "deadline box as on the card above").
struct DeadlineBox: View {
    let deadline: String
    let time: String

    static let ink = Color.liqAmberTitle
    static let bodyInk = Color.liqAmberBody
    static let icon = Color.liqAmberIcon

    var body: some View {
        AmberNote {
            VStack(alignment: .leading, spacing: 2) {
                Text(ChangeCopy.answerBy(deadline)).font(F.manrope(13.5, .bold)).foregroundColor(Self.ink)
                PrettyText(runs: [(ChangeCopy.untilYouAgree, false), (ChangeCopy.untilBinding(time), true)],
                           font: chatFont(PS.manropeMedium, 12.5, .medium), lineHeight: 12.5 * 1.4, color: Self.bodyInk,
                           emphasisFont: chatFont(PS.manropeBold, 12.5, .bold), emphasisColor: Self.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}
