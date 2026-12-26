// DateCards.swift
// ShowUp · the Date screen's cards (SHOWUP-193 ② to ⑭, ⑱)
//
// Each card is `ScreenMatchCoord`'s, from `screen-date-reference.jsx`, with its numbers; Android's
// `DateCards.kt` is the twin, card for card. Where CSS counts a border in a box's size and SwiftUI only
// draws it, the padding here is the reference's plus the border -- the comment says so each time.

import SwiftUI

// MARK: - tones and small parts

/// One layer of a CSS `box-shadow`, as Card.swift draws `--liq-shadow-md`: each layer on its own copy of
/// the shape, so neither is a shadow of the other. A SwiftUI shadow radius is the CSS blur / 2.
struct ShadowLayer {
    let color: Color
    let y: CGFloat
    let blur: CGFloat
}

/// `--liq-shadow-cta`: `0 8 20` at .32 and `0 2 6` at .20 of the CTA orange.
let shadowCta = [ShadowLayer(color: Color.liqOrange.opacity(0.32), y: 8, blur: 20),
                 ShadowLayer(color: Color.liqOrange.opacity(0.20), y: 2, blur: 6)]
/// `--liq-shadow-violet`: `0 8 20` at .28 and `0 2 6` at .18 of the violet.
let shadowViolet = [ShadowLayer(color: Color.liqPurple.opacity(0.28), y: 8, blur: 20),
                    ShadowLayer(color: Color.liqPurple.opacity(0.18), y: 2, blur: 6)]

/// `--liq-shadow-sm`: `0 1 2` at .04 of the shadow ink -- the outlined buttons' and chips' lift (SHOWUP-194).
let shadowSm = [ShadowLayer(color: Color.liqShadowInk.opacity(0.04), y: 1, blur: 2)]
/// `--liq-shadow-md`: `0 4 12` at .06 and `0 1 3` at .04 of the shadow ink -- the kit's `Card` (SHOWUP-194).
let shadowMd = [ShadowLayer(color: Color.liqShadowInk.opacity(0.06), y: 4, blur: 12),
                ShadowLayer(color: Color.liqShadowInk.opacity(0.04), y: 1, blur: 3)]

/// Any shape filled with `fill` under `shadows`, each layer on its own copy of the shape so neither is a
/// shadow of the other (SHOWUP-194: the chat's bubbles and chips). CSS's first layer is listed last.
struct ShadowedShape<S: Shape, Fill: ShapeStyle>: View {
    let shape: S
    let fill: Fill
    let shadows: [ShadowLayer]

    var body: some View {
        ZStack {
            ForEach(Array(shadows.reversed().enumerated()), id: \.offset) { _, layer in
                shape.fill(fill).shadow(color: layer.color, radius: layer.blur / 2, y: layer.y)
            }
            if shadows.isEmpty { shape.fill(fill) }
        }
    }
}

/// A full pill filled with `fill` under `shadows`.
struct ShadowedPill<Fill: ShapeStyle>: View {
    let fill: Fill
    let shadows: [ShadowLayer]

    var body: some View {
        ZStack {
            Capsule().fill(fill)
            ForEach(shadows.indices, id: \.self) { i in
                Capsule().fill(fill).shadow(color: shadows[i].color, radius: shadows[i].blur / 2, y: shadows[i].y)
            }
        }
    }
}

/// A square icon tile: the reference's `width/height N, borderRadius r, background, centred icon`.
struct IconTile<Fill: ShapeStyle>: View {
    let size: CGFloat
    let radius: CGFloat
    let fill: Fill
    let icon: BrandIcon
    let iconSize: CGFloat
    let tint: Color
    let stroke: CGFloat

    var body: some View {
        BrandIconView(icon: icon, size: iconSize, stroke: stroke, tint: tint)
            .frame(width: size, height: size)
            .background(RoundedRectangle(cornerRadius: radius).fill(fill))
            .accessibilityHidden(true)
    }
}

/// A Lora / Manrope UIFont for `PrettyText`, which lays out through UIKit.
private func uiFont(_ name: String, _ size: CGFloat, _ weight: UIFont.Weight) -> UIFont {
    TypeMetrics.uiFont(name, size, fallback: .systemFont(ofSize: size, weight: weight))
}

// MARK: - ② hero

/// The match's first photo, h 196, radius 24, `object-position: center 24%`, with `It's a date.` --
/// Lora 700 italic 30, −0.02em, white, centred, 14 from the top, `text-shadow: 0 2 12 rgba(0,0,0,.18)`.
struct DateHero: View {
    let photoUrl: URL?

    var body: some View {
        ZStack(alignment: .top) {
            PhotoBackdrop(url: photoUrl, index: 0, focusTop24: true)
            // One line, as the sheet: at the largest type it shrinks to the photo's width instead of
            // being cut to `It's a...` (the 4 Nov 2026 device audit).
            Text(DateCopy.hero)
                .font(F.lora(30, bold: true, italic: true))
                .tracking(-0.02 * 30)
                .foregroundColor(.liqElevated)
                .multilineTextAlignment(.center)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .shadow(color: Color.black.opacity(0.18), radius: 6, y: 2)
                .frame(maxWidth: .infinity)
                .padding(.top, 14)
                .accessibilityAddTraits(.isHeader)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 196)
        .clipShape(RoundedRectangle(cornerRadius: 24))
    }
}

// MARK: - ③ time + place

/// A label and a value on one baseline, gap 8, the value dropping to its own line when the two do not
/// fit -- `display: flex; align-items: baseline; flex-wrap: wrap; gap: 8`. A long place name wraps.
private struct BaselineWrap: View {
    let label: String
    let value: String

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 8) { labelText; valueText.fixedSize() }
            VStack(alignment: .leading, spacing: 8) {
                Text(label).font(F.manrope(14, .bold)).tracking(0.02).foregroundColor(.liqPurple)
                    .fixedSize(horizontal: false, vertical: true)
                // Wrapped, a word wider than the column shrinks rather than breaks (`FitWords`).
                FitWords(text: value, font: { s in F.lora(20 * s, bold: true) }) { s in
                    Text(value).font(F.lora(20 * s, bold: true)).foregroundColor(.liqFg)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var labelText: some View {
        Text(label).font(F.manrope(14, .bold)).tracking(0.02).foregroundColor(.liqPurple).fixedSize()
    }

    private var valueText: some View {
        Text(value).font(F.lora(20, bold: true)).foregroundColor(.liqFg)
    }
}

/// ③ The time + place card: `#E8DCF5`, padding 13 / 14, the latest AGREED time and place.
struct TimePlaceCard: View {
    let date: ActiveDate
    let zone: TimeZone
    let copied: Bool
    let onCopy: () -> Void
    /// The clock tick: `Changed · was` is hidden after the meet time.
    var now: Date = .distantPast
    @ScaledMetric(relativeTo: .body) private var typeScale: CGFloat = 1

    var body: some View {
        let headline = meetingHeadline(name: date.match.name, day: date.meetDay)
        // 13 / 14 inside the card's 1 px border.
        Card(fill: AnyShapeStyle(Color.liqLilacCard), padding: EdgeInsets(top: 14, leading: 15, bottom: 14, trailing: 15)) {
            HStack(alignment: .center, spacing: 9) {
                IconTile(size: 26, radius: 9, fill: Color.liqPurple, icon: .heartFilled, iconSize: 14, tint: .liqElevated, stroke: 2)
                // Two lines of Lora 20 / 1.15 -- tighter than the font, which only UIKit sets.
                PrettyText(runs: [(headline.lead, false), (headline.day, true)],
                           font: uiFont(PS.loraBold, 20, .bold), lineHeight: 20 * 1.15, color: .liqFg,
                           emphasisFont: uiFont(PS.loraBoldItalic, 20, .bold), emphasisColor: .liqPurple,
                           pretty: false)
                    .accessibilityAddTraits(.isHeader)
            }
            .padding(.bottom, 13)
            let timeTag = changeTagFor(date, kind: .time, now: now, zone: zone)
            HStack(alignment: .top, spacing: 12) {
                IconTile(size: 40, radius: 13, fill: Color.liqElevated, icon: .clock, iconSize: 19, tint: .liqPurple, stroke: 2.2)
                VStack(alignment: .leading, spacing: 0) {
                    BaselineWrap(label: DateCopy.meetingTime, value: meetTime(date.meetAt, zone: zone))
                    if let tag = timeTag, !tag.isWaiting {
                        ChangeTag(tag: tag, name: date.match.name).fitAnchor("date:time-change-tag")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if let tag = timeTag, tag.isWaiting {
                ChangeTag(tag: tag, name: date.match.name).fitAnchor("date:time-change-tag")
            }
            if let place = date.place {
                Rectangle().fill(Color.liqFg.opacity(0.10)).frame(height: 1).padding(.vertical, 10)
                let placeTag = changeTagFor(date, kind: .place, now: now, zone: zone)
                HStack(alignment: .top, spacing: 12) {
                    IconTile(size: 40, radius: 13, fill: Color.liqElevated, icon: .mapPin, iconSize: 19, tint: .liqPurple, stroke: 2.2)
                    VStack(alignment: .leading, spacing: 0) {
                        BaselineWrap(label: DateCopy.meetingPoint, value: place.name)
                        // The address wraps beside Copy while its widest word fits there; where it does not
                        // (the largest type on a narrow phone) Copy goes under it, rather than the address
                        // breaking inside a word -- `Oran` / `iens` / `tras` / `se` (the 4 Nov 2026 audit).
                        Group {
                            if let address = place.address {
                                ViewThatFits(in: .horizontal) {
                                    HStack(alignment: .center, spacing: 8) {
                                        addressText(address)
                                        CopyAddress(copied: copied, onCopy: onCopy)
                                    }
                                    VStack(alignment: .leading, spacing: 6) {
                                        addressText(address)
                                        CopyAddress(copied: copied, onCopy: onCopy)
                                    }
                                }
                            } else {
                                CopyAddress(copied: copied, onCopy: onCopy)
                            }
                        }
                        .padding(.top, 3)
                        if let tag = placeTag, !tag.isWaiting {
                            ChangeTag(tag: tag, name: date.match.name).fitAnchor("date:place-change-tag")
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                if let tag = placeTag, tag.isWaiting {
                    ChangeTag(tag: tag, name: date.match.name).fitAnchor("date:place-change-tag")
                }
            }
            // ONE compact note while the viewer has any own suggestion waiting, with the CURRENT binding values.
            if let note = bindingNoteFor(date, zone: zone) {
                BindingNote(name: date.match.name, time: note.time, place: note.place, deadline: note.deadline, compact: true)
                    .padding(.top, 12)
                    .fitAnchor("date:binding-note")
            }
        }
    }
}

private extension ChangeTagText {
    var isWaiting: Bool { if case .waiting = self { return true } else { return false } }
}

/// The line under the time or place value while a change is live (`ChangeTag`). Waiting: the amber box (pad 9 11,
/// radius 12, `clock` 15 / 2.4, gap 9), `Waiting for {name} to agree` 13.5 / 700 over `You suggested {value}`
/// 12.5 / 500 with the value bold. Changed: `refresh` 12 / 2.4, gap 6, 4 above, 12.5 muted, `Changed` bold in ink and
/// `was {original}` struck. Changed sits under the value, in the text column. Waiting is the card's full width under
/// the row, 12 below it, so it lines up with the icon and the binding note (Esma, 23 Dec 2026; the reference indents
/// it to the text column). Android's `ChangeTag`.
private struct ChangeTag: View {
    let tag: ChangeTagText
    let name: String

    var body: some View {
        switch tag {
        case .waiting(let value):
            AmberNote {
                VStack(alignment: .leading, spacing: 2) {
                    Text(ChangeCopy.waitingToAgree(name)).font(F.manrope(13.5, .bold)).foregroundColor(DeadlineBox.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    PrettyText(runs: [(ChangeCopy.youSuggested + " ", false), (value, true)],
                               font: chatFont(PS.manropeMedium, 12.5, .medium), lineHeight: 12.5 * 1.4, color: DeadlineBox.bodyInk,
                               emphasisFont: chatFont(PS.manropeBold, 12.5, .bold), emphasisColor: DeadlineBox.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.top, 12)
        case .changed(let was):
            HStack(spacing: 6) {
                BrandIconView(icon: .refresh, size: 12, stroke: 2.4, tint: .liqMuted)
                    .accessibilityHidden(true)
                changedText(was)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 4)
            .accessibilityElement(children: .combine)
        }
    }

    private func changedText(_ was: String) -> Text {
        Text(ChangeCopy.changed).font(F.manrope(12.5, .bold)).foregroundColor(.liqFg)
            + Text(ChangeCopy.changedWas).font(F.manrope(12.5, .regular)).foregroundColor(.liqMuted)
            + Text(was).font(F.manrope(12.5, .regular)).foregroundColor(.liqMuted).strikethrough()
    }
}

extension TimePlaceCard {
    /// The address, 12.5 / 1.35 muted, its line box growing with the type; a word wider than its
    /// column shrinks (`FitWords`).
    fileprivate func addressText(_ address: String) -> some View {
        FitWords(text: address, font: { s in F.manrope(12.5 * s, .regular) }) { s in
            Text(address)
                .font(F.manrope(12.5 * s, .regular))
                .foregroundColor(.liqMuted)
                .lineSpacing(TypeMetrics.lineSpacing(PS.manropeRegular, size: 12.5 * s, multiple: 1.35))
                .fixedSize(horizontal: false, vertical: true)
                .cssLineBox(12.5 * 1.35 * s * typeScale)
        }
    }
}

/// ④ The Copy pill: padding 4 10 4 8, white, 1 px border-soft, violet 11.5 / 700, copy icon 13.
/// `Copied` + check in the success tint while `copied`; the colours cross over 160 ms. No toast.
/// Drawn at its own size, answering at 44 (`overflowTapTarget`): the floor grew the time card by 18.
struct CopyAddress: View {
    let copied: Bool
    let onCopy: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: onCopy) {
            HStack(spacing: 5) {
                BrandIconView(icon: copied ? .check : .copy, size: 13, stroke: 2.4, tint: ink)
                Text(copied ? DateCopy.copied : DateCopy.copy)
                    .font(F.manrope(11.5, .bold))
                    .foregroundColor(ink)
                    .fixedSize()
            }
            // 4 10 4 8 inside the 1 px border, which CSS counts in the pill's size.
            .padding(EdgeInsets(top: 5, leading: 9, bottom: 5, trailing: 11))
            .background(Capsule().fill(copied ? Color.liqSuccess.opacity(0.14) : Color.liqElevated))
            .overlay(Capsule().strokeBorder(copied ? Color.liqSuccess.opacity(0.32) : Color.liqBorderSoft, lineWidth: 1))
            .animation(reduceMotion ? nil : .easeInOut(duration: Motion.tint), value: copied)
            .overflowTapTarget()
        }
        .buttonStyle(PressScale())
        .fixedSize()
        .accessibilityLabel(Text(copied ? DateCopy.copied : DateCopy.copy))
    }

    private var ink: Color { copied ? .liqSuccessFg : .liqPurple }
}

// MARK: - ⑥ ⑦ ⑧ Coordinate

/// A 48-tall pill CTA with a message icon -- `Open chat` and `Read & reply`. 48 is a floor, not a height: at the
/// largest text a label that wraps grows the pill instead of being clipped (the change pill does the same).
private struct CoordinateCta: View {
    let label: String
    let fill: Color
    let shadows: [ShadowLayer]
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                BrandIconView(icon: .messageCircle, size: 18, stroke: 2.2, tint: .liqElevated)
                Text(label).font(F.manrope(15, .bold)).foregroundColor(.liqElevated)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            // A label that wraps keeps clear of the rounded ends; one line never reaches them.
            .padding(EdgeInsets(top: Spacing.xs, leading: Spacing.xxl, bottom: Spacing.xs, trailing: Spacing.xxl))
            .frame(maxWidth: .infinity)
            .frame(minHeight: 48)
            .background(ShadowedPill(fill: fill, shadows: shadows))
            .fitTapArea()
        }
        .buttonStyle(PressScale())
    }
}

private func coordinateTitle(_ name: String) -> some View {
    CoordinateTitle(name: name)
}

/// Lora 20 / 1.1. The line box grows with the type, as the font does -- unscaled, each line past the
/// first ran over the sub line under it at the largest sizes (the 4 Nov 2026 device audit). A word
/// wider than the column shrinks rather than breaks (`FitWords`).
private struct CoordinateTitle: View {
    let name: String
    @ScaledMetric(relativeTo: .body) private var typeScale: CGFloat = 1

    var body: some View {
        let title = DateCopy.coordTitle(name)
        FitWords(text: title, font: { s in F.lora(20 * s, bold: true) }) { s in
            Text(title)
                .font(F.lora(20 * s, bold: true))
                .foregroundColor(.liqFg)
                .fixedSize(horizontal: false, vertical: true)
                .cssLineBox(20 * 1.1 * s * typeScale)
        }
    }
}

/// The sub line: 14 / 1.35 muted, `textWrap: 'pretty'` -- the sheet's A reads `… before` / `you meet`.
private func coordinateSub(_ text: String) -> some View {
    // At 390 pt the open chat hint needs two lines without narrowing. UILabel reserved
    // both but painted only the first in B, G and I. Use the locked hint's TextKit path.
    PrettyText(text, font: uiFont(PS.manropeRegular, 14, .regular), lineHeight: 14 * 1.35,
               color: .liqMuted, textKitAtFullWidth: true)
}

/// ⑥ locked · ⑦ available · ⑧ unread: ONE card in three states, never a second one. The state is the
/// screen's (`dateState`); this draws it.
struct CoordinateModule: View {
    let state: DateState
    let date: ActiveDate
    let now: Date
    let zone: TimeZone
    let onOpenChat: () -> Void
    /// The locked card's one `Change meet time` pill and the line over it (`changePillShown`); the host decides, this draws.
    var changePill = false
    /// The pill was tapped: Date 05's time picker opens (the host's route).
    var onChangeMeetTime: () -> Void = {}
    /// The call-off card's answers (Date 11, SHOWUP-215): the host's answers. Nil keeps the pills
    /// exactly as drawn but not enabled for VoiceOver, so no live button is announced that does nothing.
    var onKeepDate: (() -> Void)? = nil
    var onAgreeCallOff: (() -> Void)? = nil
    /// Date 11 E: the last answer got no server OK: the send error shows under the buttons, and a tap on it sends it again.
    var callOffFailed = false
    /// The answer is on its way: Keep the date and Agree are inert (and not enabled for VoiceOver) until the server has answered.
    var callOffSending = false
    var onRetryCallOff: () -> Void = {}
    /// Date 05 L: `I agree` is on its way / got no server OK. The card holds neither: the Date screen's model does.
    var agreeing = false
    var agreeFailed = false
    var onAgree: () -> Void = {}
    /// `Suggest another` while the chat is locked: the picker of the request's kind (the host's route).
    var onSuggestAnother: (ChangeKind) -> Void = { _ in }
    /// Date 03 N: when the other person's I'm here was stored, while this phone has not cleared the card
    /// (`DateUi.arrival`); nil draws no N.
    var arrival: Date? = nil
    /// This person's own I'm here is stored: N's two buttons give way to `Open chat` (the reference's `youHere`).
    var youHere = false
    /// N's `I’m here`: the one tap, entry `coordinate_card`.
    var onImHere: () -> Void = {}
    /// N's `Scan {name}’s code`: the scanner.
    var onScan: () -> Void = {}

    var body: some View {
        // Date 03 N: the other person's I'm here outranks an unread message and a change request (R11), locked or not.
        if let arrival {
            // The scan goes at meet + 2 h, as the bar's does (`scanShown`): the server refuses every scan from then on.
            ImHereCoordinate(match: date.match, at: arrival, now: now, zone: zone, youHere: youHere,
                             closed: hereClosed(date: date, now: now), scanShown: !dateOver(date.meetAt, now: now),
                             onImHere: onImHere, onScan: onScan, onOpenChat: onOpenChat)
        } else if callOffShown(date, arrival: arrival), let callOff = date.callOffForYou {
            // Date 11 J: the other person's call-off request outranks a change request and a message, locked or not (R12).
            CallOffCoordinate(match: date.match, callOff: callOff, now: now, zone: zone,
                              failed: callOffFailed, sending: callOffSending, onRetry: onRetryCallOff,
                              onKeep: onKeepDate, onAgree: onAgreeCallOff)
        } else if requestShown(date, arrival: arrival), let request = date.changeRequest {
            // Date 05 E / J: the match's change request outranks an unread message (R8), locked or not.
            RequestCoordinate(date: date, request: request, locked: state == .locked, now: now, zone: zone,
                              agreeing: agreeing, agreeFailed: agreeFailed, onOpenChat: onOpenChat, onAgree: onAgree,
                              onSuggestAnother: { onSuggestAnother(request.kind) })
        } else if state == .unread, let unread = date.unread {
            UnreadCoordinate(match: date.match, unread: unread, now: now, zone: zone, onOpenChat: onOpenChat)
        } else {
            // 18 inside the 1.5 border.
            Card(borderColor: .liqLavender100, borderWidth: 1.5,
                 padding: EdgeInsets(top: 19.5, leading: 19.5, bottom: 19.5, trailing: 19.5)) {
                if state == .locked {
                    HStack(alignment: .center, spacing: 14) {
                        IconTile(size: 48, radius: 14, fill: Color.liqPurple.opacity(0.10), icon: .messageCircle,
                                 iconSize: 22, tint: .liqPurple, stroke: 2.1)
                        VStack(alignment: .leading, spacing: 4) {
                            coordinateTitle(date.match.name)
                            coordinateSub(DateCopy.coordLockedSub)
                        }
                        // The column takes the width it is given, as Android's `weight(1f)`: a word wider than
                        // it (a long name at a phone's exact width) wraps or overflows by a hair -- it must
                        // never widen the card (the 402-wide fit sweep, 3 Nov 2026).
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    // No progress bar (2 Nov 2026): the time alone says it. Not tappable.
                    Text(lockedLine(meetDay: date.meetDay, unlockAt: date.unlockAt, zone: zone))
                        .font(F.manrope(14, .bold))
                        .foregroundColor(.liqPurple)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 14)
                    if changePill { ChangePill(onTap: onChangeMeetTime) }
                } else {
                    HStack(alignment: .top, spacing: 14) {
                        IconTile(size: 48, radius: 14, fill: Color.liqPurple, icon: .messageCircle,
                                 iconSize: 22, tint: .liqElevated, stroke: 2.1)
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(alignment: .center, spacing: 9) {
                                Circle().fill(Color.liqSuccess).frame(width: 9, height: 9).accessibilityHidden(true)
                                coordinateTitle(date.match.name)
                            }
                            coordinateSub(DateCopy.coordOpenSub(date.match.name))
                        }
                        // The column takes the width it is given, as Android's `weight(1f)`: a word wider than
                        // it (a long name at a phone's exact width) wraps or overflows by a hair -- it must
                        // never widen the card (the 402-wide fit sweep, 3 Nov 2026).
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    CoordinateCta(label: DateCopy.openChat, fill: .liqPurple, shadows: shadowViolet, action: onOpenChat)
                        .padding(.top, 16)
                }
            }
        }
    }
}

/// The one 48-tall CTA under a hoisted card's panel, 14 below it, in the card's tone.
private struct ToneCta: View {
    let tone: ReasonTone
    let label: String
    let action: () -> Void

    var body: some View {
        CoordinateCta(label: label, fill: tone.fg,
                      shadows: tone == .orange ? shadowCta : (tone == .danger ? [] : shadowViolet),
                      action: action)
            .padding(.top, 14)
    }
}

/// The hoisted card's ONE frame (⑧ and Date 03's H): a 1.5 border and a 4 top rail in the tone, the avatar with
/// its count badge, the name and the tag, the `{line} · {time}` line, the tinted snippet panel and the CTA in the
/// same tone. The unread and the arrival variants differ only in the words and the panel's content, so they
/// share this and never fork a second card.
private struct HoistedCoordinate<Footer: View, Snippet: View>: View {
    let match: DateMatch
    let count: Int
    let tone: ReasonTone
    let tag: String
    let line: String
    /// What sits under the panel: the single CTA of the unread and arrival cards, the request's answers.
    @ViewBuilder let footer: () -> Footer
    @ViewBuilder let snippet: () -> Snippet
    @ScaledMetric(relativeTo: .body) private var typeScale: CGFloat = 1

    var body: some View {
        // The rail and the body sit inside the 1.5 border, as CSS's `overflow: hidden` card has them.
        Card(borderColor: tone.chipBorder, borderWidth: 1.5, padding: EdgeInsets(top: 1.5, leading: 1.5, bottom: 1.5, trailing: 1.5)) {
            // The clip is the CARD's inner shape (20 - 1.5 border = 18.5) on the rail and the body together, as CSS's
            // `overflow: hidden` clips them: a rail clipped on its own 4-tall shape shrinks the 18.5 radius to fit and
            // runs out square past the card's rounded corners (found against the spec sheet's H, 13 Nov 2026).
            VStack(alignment: .leading, spacing: 0) {
                Rectangle()
                    .fill(tone.fg)
                    .frame(height: 4)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .center, spacing: 12) {
                        MatchAvatar(match: match, count: count, tone: tone.fg)
                        VStack(alignment: .leading, spacing: 2) {
                            ViewThatFits(in: .horizontal) {
                                HStack(alignment: .center, spacing: 8) { name; tagView }
                                VStack(alignment: .leading, spacing: 4) { name; tagView }
                            }
                            Text(line)
                                .font(F.manrope(12.5, .regular))
                                .foregroundColor(.liqMuted)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    VStack(alignment: .leading, spacing: 7) { snippet() }
                        .padding(EdgeInsets(top: 11, leading: 13, bottom: 11, trailing: 13))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 14).fill(tone.bg))
                        .padding(.top, 13)
                    footer()
                }
                .padding(16)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .clipShape(RoundedRectangle(cornerRadius: 18.5))
        }
    }

    private var name: some View {
        FitWords(text: match.name, font: { s in F.lora(19 * s, bold: true) }) { s in
            Text(match.name).font(F.lora(19 * s, bold: true)).foregroundColor(.liqFg)
                .cssLineBox(19 * 1.1 * s * typeScale)
        }
    }

    private var tagView: some View {
        HStack(spacing: 4) {
            Circle().fill(tone.fg).frame(width: 5, height: 5)
            // Shrinks rather than widens the card where even the stacked form leaves it too little room
            // (AX5 on a 320 phone pushed the whole screen 35 wider, the 4 Nov 2026 device audit).
            Text(tag.uppercased())
                .font(F.manrope(10, .heavy))
                .tracking(0.05)
                .foregroundColor(tone.fg)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 2)
        .background(Capsule().fill(tone.bg))
    }
}

/// ⑧ The unread card: the reason's tone, the avatar with its count, the tag, `needs a response · {time}`, the
/// preview clamped to two lines, and `Read & reply` in the tone.
private struct UnreadCoordinate: View {
    let match: DateMatch
    let unread: DateUnread
    let now: Date
    let zone: TimeZone
    let onOpenChat: () -> Void

    var body: some View {
        let reason = unread.reason
        // A message sent with no chip draws no badge; its card keeps the orange the reference's
        // `reasonFor` falls back to, so it still reads as waiting for a reply.
        let tone = reason?.tone ?? .orange
        HoistedCoordinate(match: match, count: unread.count, tone: tone, tag: unreadTag(unread.count),
                          line: DateCopy.needsResponse(unreadTime(sentAt: unread.sentAt, now: now, zone: zone)),
                          footer: { ToneCta(tone: tone, label: DateCopy.readAndReply, action: onOpenChat) }) {
            if let reason { ReasonBadge(reason: reason, onLight: true) }
            if let body = unread.body {
                // `textWrap: 'pretty'` before the 2-line clamp: the sheet's `... sorry!` / `Almost there.`.
                PrettyText("\u{201C}\(body)\u{201D}", font: uiFont(PS.manropeMedium, 14, .medium), lineHeight: 14 * 1.4,
                           color: .liqFg)
                    .lines(2)
            }
        }
    }
}

/// Date 05 E and J: the match suggested a new time or place. The hoisted card's frame in orange whatever the reason (one
/// look for every "needs a reaction" card; the badge inside keeps its own tone), count 1 with the pulse, the 4 rail.
/// Panel: the reason badge, `{name} suggested`, the value (Lora 700 22 / 1.15) with the old one struck on its baseline,
/// a place's `{Type} · {address}`. Under it the amber deadline box, then two 48 pills, gap 8: the first `Open chat`
/// (the chat is open, E) or `Suggest another` (locked, J), the second `I agree` -- the binding action sits second, so a
/// quick tap on the first never agrees. L's red line retries; J adds `Messaging opens at {opensAt}`. Android's
/// `RequestCoordinate`.
private struct RequestCoordinate: View {
    let date: ActiveDate
    let request: ChangeSuggestion
    let locked: Bool
    let now: Date
    let zone: TimeZone
    let agreeing: Bool
    let agreeFailed: Bool
    let onOpenChat: () -> Void
    let onAgree: () -> Void
    let onSuggestAnother: () -> Void

    var body: some View {
        let tone = ReasonTone.orange
        let text = requestCardText(date, request: request, now: now, zone: zone)
        HoistedCoordinate(match: date.match, count: 1, tone: tone, tag: ChangeCopy.requestTag, line: text.needs,
                          footer: {
            VStack(alignment: .leading, spacing: 0) {
                DeadlineBox(deadline: text.deadline, time: text.bindingTime, place: text.bindingPlace)
                    .padding(.top, 10)
                RequestButtons(tone: tone, locked: locked, agreeing: agreeing,
                               onFirst: locked ? onSuggestAnother : onOpenChat, onAgree: onAgree)
                    .padding(.top, 14)
                if agreeFailed {
                    // Date 02's tappable red line, 4 under the buttons; a tap retries.
                    ChangeRetryLine(message: ChangeCopy.agreeFailed, onRetry: onAgree)
                        .padding(.top, 4)
                }
                if locked {
                    Text(text.opensLine)
                        .font(F.manrope(12.5, .regular))
                        .foregroundColor(.liqMuted)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 10)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }) {
            ReasonBadge(reason: text.reason, onLight: true)
            VStack(alignment: .leading, spacing: 2) {
                Text(ChangeCopy.cardThey(date.match.name)).font(F.manrope(13, .regular)).foregroundColor(.liqMuted)
                valueRow(text)
                if let line = text.placeLine {
                    Text(line).font(F.manrope(12.5, .regular)).foregroundColor(.liqMuted)
                }
            }
        }
    }

    /// `align-items: baseline; flex-wrap: wrap; gap: 10`: the old value on the new one's baseline, dropping to its own
    /// line under a long name instead of squeezing (the same answer as the thread card's).
    private func valueRow(_ text: RequestCardText) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                valueText(text.value).fixedSize()
                wasText(text.was).fixedSize()
            }
            VStack(alignment: .leading, spacing: 10) {
                valueText(text.value).fixedSize(horizontal: false, vertical: true)
                wasText(text.was).fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func valueText(_ value: String) -> some View {
        Text(value).font(F.lora(22, bold: true)).foregroundColor(.liqFg).cssLineBox(22 * 1.15)
    }

    private func wasText(_ was: String) -> some View {
        Text(was).font(F.manrope(13, .regular)).foregroundColor(.liqSubtle).strikethrough()
    }
}

/// The request card's two answers (h 48, pills, gap 8). While `agreeing` both are inert and `I agree` sits at .6, as the
/// 194 End date and 195 waits do.
private struct RequestButtons: View {
    let tone: ReasonTone
    let locked: Bool
    let agreeing: Bool
    let onFirst: () -> Void
    let onAgree: () -> Void

    var body: some View {
        // Side by side while both labels fit a half, stacked full width (the first on top, the binding I agree below)
        // when one does not: a pill is 48 as drawn and grows with its text, never truncated (the 196 fit sweep).
        ButtonPair(gap: 8) {
            Button(action: onFirst) {
                HStack(spacing: 7) {
                    BrandIconView(icon: locked ? .refresh : .messageCircle, size: 17, stroke: 2.2, tint: tone.fg)
                    Text(locked ? ChangeCopy.suggestAnother : DateCopy.openChat)
                        .font(F.manrope(15, .bold)).foregroundColor(tone.fg)
                }
                .padding(.horizontal, pairButtonPadding).padding(.vertical, 8)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(Capsule().fill(Color.liqElevated))
                .overlay(Capsule().strokeBorder(tone.chipBorder, lineWidth: 1.5))
            }
            .buttonStyle(PressScale())
            .fitTapArea()
            .fitAnchor("date:request-first")
            .disabled(agreeing)
            .accessibilityIdentifier("date:request-first")
            Button(action: onAgree) {
                HStack(spacing: 7) {
                    BrandIconView(icon: .check, size: 17, stroke: 2.6, tint: .liqElevated)
                    Text(ChangeCopy.iAgree).font(F.manrope(15, .bold)).foregroundColor(.liqElevated)
                }
                .padding(.horizontal, pairButtonPadding).padding(.vertical, 8)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(ShadowedPill(fill: tone.fg, shadows: shadowCta))
                .opacity(agreeing ? 0.6 : 1)
            }
            .buttonStyle(PressScale())
            .fitTapArea()
            .fitAnchor("date:request-agree")
            .disabled(agreeing)
            .accessibilityIdentifier("date:request-agree")
        }
    }
}

/// Date 03 N (SHOWUP-211): the other person is here. The unread card's frame in orange with a count of 1 and the pulse
/// ring, `IS HERE`, `is here · {time}` (the unread card's formatter, from `imHere.partnerHereAt`), and one line in the
/// panel: `map-pin` 17 / 2.2 in the tone, gap 9, `{name} is here at your meeting point.` (Manrope 600 14 / 1.4). Under
/// it, 14 below, while this person is not here yet: `I’m here` (min-h 48, pill, the tone's fill, `--liq-shadow-cta`,
/// `map-pin` 18 / 2.2, Manrope 700 15) over `Scan {name}’s code` (min-h 46, white, a 1.5 border in the tone's chip
/// border, `camera` 17 / 2.2, 14.5), gap 8 -- the main action first (Q5). Once this person is here too (`youHere`):
/// the card's `Open chat` instead, which clears it. Android's `ImHereCoordinate`.
private struct ImHereCoordinate: View {
    let match: DateMatch
    let at: Date
    let now: Date
    let zone: TimeZone
    let youHere: Bool
    /// The I'm here window has closed (`hereClosed`) and this person has no I'm here: no `I'm here` button, frame B.
    let closed: Bool
    /// False from meet + 2 h (`dateOver`): the closed card keeps its line and `Open chat`, and drops the scan.
    let scanShown: Bool
    let onImHere: () -> Void
    let onScan: () -> Void
    let onOpenChat: () -> Void

    var body: some View {
        let tone = ReasonTone.orange
        HoistedCoordinate(match: match, count: 1, tone: tone, tag: ImHereCopy.cardPill,
                          line: ImHereCopy.cardTimeText(unreadTime(sentAt: at, now: now, zone: zone)),
                          footer: { footer(tone) }) {
            HStack(alignment: .center, spacing: 9) {
                BrandIconView(icon: .mapPin, size: 17, stroke: 2.2, tint: tone.fg)
                    .accessibilityHidden(true)
                PrettyText(ImHereCopy.named(ImHereCopy.cardBody, match.name), font: uiFont(PS.manropeSemi, 14, .semibold),
                           lineHeight: 14 * 1.4, color: .liqFg)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    @ViewBuilder private func footer(_ tone: ReasonTone) -> some View {
        if youHere {
            ToneCta(tone: tone, label: ImHereCopy.openChat, action: onOpenChat)
        } else if closed {
            // After meet + 30 (addendum 1, A4): the window line, then the scan in the I'm here button's place and look, then
            // `Open chat`. A scan still counts as this person's own I'm here until the date ends.
            VStack(alignment: .leading, spacing: Spacing.md) {
                PrettyText(ImHereCopy.named(ImHereCopy.barClosed, match.name), font: uiFont(PS.manropeRegular, 12.5, .regular),
                           lineHeight: 12.5 * 1.45, color: .liqMuted)
                    .padding(.horizontal, 2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fitAnchor(FitAnchorID.imHereCardClosedLine)
                // Dropped, not reserved: the card sits in the scroll and nothing below it is pinned to its height, so
                // it closes up as the bar does once its own scan goes.
                if scanShown {
                    let scanLabel = ImHereCopy.named(ImHereCopy.scanCode, match.name)
                    Button(action: onScan) {
                        HStack(spacing: 8) {
                            BrandIconView(icon: .camera, size: 18, stroke: 2.2, tint: .liqElevated)
                                .accessibilityHidden(true)
                            Text(scanLabel)
                                .font(F.manrope(15, .bold)).foregroundColor(.liqElevated)
                                .multilineTextAlignment(.center)
                        }
                        .padding(EdgeInsets(top: Spacing.xs, leading: Spacing.xxl, bottom: Spacing.xs, trailing: Spacing.xxl))
                        .frame(maxWidth: .infinity, minHeight: ComponentSizes.controlHeightMedium)
                        .background(ShadowedPill(fill: tone.fg, shadows: shadowCta))
                        .fitTapArea()
                    }
                    .buttonStyle(PressScale())
                    #if DEBUG
                    .modifier(FitButtonProbe(title: scanLabel, action: onScan))
                    #endif
                    .fitAnchor(FitAnchorID.imHereCardScan)
                }
                Button(action: onOpenChat) {
                    HStack(spacing: 8) {
                        BrandIconView(icon: .messageCircle, size: 17, stroke: 2.2, tint: tone.fg)
                            .accessibilityHidden(true)
                        Text(ImHereCopy.openChat).font(F.manrope(14.5, .bold)).foregroundColor(tone.fg)
                            .multilineTextAlignment(.center)
                    }
                    .padding(EdgeInsets(top: Spacing.xs, leading: Spacing.xxl, bottom: Spacing.xs, trailing: Spacing.xxl))
                    .frame(maxWidth: .infinity, minHeight: 46)
                    .background(Capsule().fill(Color.liqElevated))
                    .overlay(Capsule().strokeBorder(tone.chipBorder, lineWidth: 1.5))
                    .fitTapArea()
                }
                .buttonStyle(PressScale())
                #if DEBUG
                .modifier(FitButtonProbe(title: ImHereCopy.openChat, action: onOpenChat))
                #endif
                .fitAnchor(FitAnchorID.imHereCardOpen)
            }
            .padding(.top, 14)
        } else {
            VStack(spacing: 8) {
                Button(action: onImHere) {
                    HStack(spacing: 8) {
                        BrandIconView(icon: .mapPin, size: 18, stroke: 2.2, tint: .liqElevated)
                            .accessibilityHidden(true)
                        Text(ImHereCopy.imHere).font(F.manrope(15, .bold)).foregroundColor(.liqElevated)
                            .multilineTextAlignment(.center)
                    }
                    .padding(EdgeInsets(top: Spacing.xs, leading: Spacing.xxl, bottom: Spacing.xs, trailing: Spacing.xxl))
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(ShadowedPill(fill: tone.fg, shadows: shadowCta))
                    .fitTapArea()
                }
                .buttonStyle(PressScale())
                .fitAnchor(FitAnchorID.imHereCardTap)
                Button(action: onScan) {
                    HStack(spacing: 8) {
                        BrandIconView(icon: .camera, size: 17, stroke: 2.2, tint: tone.fg)
                            .accessibilityHidden(true)
                        Text(ImHereCopy.named(ImHereCopy.scanCode, match.name))
                            .font(F.manrope(14.5, .bold)).foregroundColor(tone.fg)
                            .multilineTextAlignment(.center)
                    }
                    .padding(EdgeInsets(top: Spacing.xs, leading: Spacing.xxl, bottom: Spacing.xs, trailing: Spacing.xxl))
                    .frame(maxWidth: .infinity, minHeight: 46)
                    .background(Capsule().fill(Color.liqElevated))
                    .overlay(Capsule().strokeBorder(tone.chipBorder, lineWidth: 1.5))
                    .fitTapArea()
                }
                .buttonStyle(PressScale())
                .fitAnchor(FitAnchorID.imHereCardScan)
            }
            .padding(.top, 14)
        }
    }
}

/// The locked card's change line and its one pill (3 Dec 2026, replacing the two tiles): `Request to change the meet time.`
/// (13.5 / 1.4 muted, 4 below the locked line), then, 14 below it, the kit's `Button variant="soft" size="md" fullWidth`
/// with a 1.5 hairline of violet at .35 and the `clock` 18 / 2 leading: 48 tall, 15 / 700 violet on raised, gap 8, pill
/// radius, press 0.98 -- all `PrimaryButton`'s. The card is still not tappable; only the pill is, and it opens the Date 05
/// time picker. A label too wide at the largest type wraps and the pill grows: never cut. Android's `ChangePill`.
///
/// The memberwise init with a labelled `leading:` closure, not a convenience one: a parameter after a trailing
/// `@ViewBuilder` closure made an unrelated call ambiguous before.
private struct ChangePill: View {
    let onTap: () -> Void

    var body: some View {
        PrettyText(DateCopy.coordChangeLine, font: uiFont(PS.manropeRegular, 13.5, .regular), lineHeight: 13.5 * 1.4,
                   color: .liqMuted)
            .padding(.top, 4)
        PrimaryButton(label: ChatReason.changeTime.label, variant: .soft, height: 48, labelSize: 15,
                      // Three words at the largest type on the narrowest phone: three lines, never an ellipsis.
                      labelLineLimit: 3, horizontalPadding: 22, action: onTap,
                      leading: { BrandIconView(icon: .clock, size: 18, stroke: 2, tint: .liqPurple).accessibilityHidden(true) },
                      trailing: { EmptyView() },
                      border: PillBorder(color: Color.liqPurple.opacity(0.35), width: 1.5))
            .fitTapArea()
            .fitAnchor("date:change-pill")
            .accessibilityIdentifier("date:change-pill")
            // The gap above the pill is outside its 48-point touch area.
            .padding(.top, 14)
    }
}

/// Date 11 J (SHOWUP-212 R12, the reference's `calloff` branch): the other person asked to call the date off together. The
/// hoisted card's frame in orange with a count of 1 and the pulse ring, the tag `Call it off?`, `needs your answer · {time}`;
/// the panel's `calendar` 17 / 2.2 in the tone over the sentence (14 / 600 / 1.4); the amber row, `clock` 15 / 2.4, with the
/// deadline bold; 14 below it two 48 pills, gap 8: `Keep the date` (white, a 1.5 border in the tone) and `Agree` (the tone's
/// fill, `check` 17 / 2.6, `--liq-shadow-cta`). Both answer since SHOWUP-215 (entry `date_screen`). Android's `CallOffCoordinate`.
private struct CallOffCoordinate: View {
    let match: DateMatch
    let callOff: CallOff
    let now: Date
    let zone: TimeZone
    var failed = false
    var sending = false
    var onRetry: () -> Void = {}
    let onKeep: (() -> Void)?
    let onAgree: (() -> Void)?

    var body: some View {
        let tone = ReasonTone.orange
        HoistedCoordinate(match: match, count: 1, tone: tone, tag: DateCopy.callOffTag,
                          line: ChangeCopy.needsAnswer(unreadTime(sentAt: callOff.sentAt, now: now, zone: zone)),
                          footer: {
            VStack(alignment: .leading, spacing: 0) {
                CallOffDeadline(name: match.name, deadline: changeClock(callOff.deadline, zone: zone)).padding(.top, 10)
                CallOffButtons(tone: tone, onKeep: sending ? nil : onKeep, onAgree: sending ? nil : onAgree).padding(.top, 14)
                if failed { ChangeRetryLine(message: ChatCopy.sendFailed, onRetry: onRetry).padding(.top, 10) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }) {
            HStack(alignment: .top, spacing: 9) {
                BrandIconView(icon: .calendar, size: 17, stroke: 2.2, tint: tone.fg)
                    .padding(.top, 1)
                    .accessibilityHidden(true)
                PrettyText(DateCopy.callOffBody(match.name), font: uiFont(PS.manropeSemi, 14, .semibold),
                           lineHeight: 14 * 1.4, color: .liqFg)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

/// The amber row under the call-off panel: `No answer by {deadline} counts as {name}'s cancel.` (pad 9 11, radius 12, gap 9),
/// the deadline bold. Same inks as the request card's `DeadlineBox`.
private struct CallOffDeadline: View {
    let name: String
    let deadline: String

    var body: some View {
        AmberNote {
            PrettyText(runs: [(DateCopy.callOffDeadlineLead, false), (deadline, true), (DateCopy.callOffDeadlineTail(name), false)],
                       font: uiFont(PS.manropeMedium, 12.5, .medium), lineHeight: 12.5 * 1.4, color: DeadlineBox.bodyInk,
                       emphasisFont: uiFont(PS.manropeBold, 12.5, .bold), emphasisColor: DeadlineBox.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// These controls keep their styling while their destination is unavailable (SHOWUP-214 and SHOWUP-215).
@MainActor
private func dateActionButton<Label: View>(_ title: String, action: (() -> Void)?,
                                          @ViewBuilder label: (Text) -> Label) -> some View {
    let perform = action ?? {}
    let text = Text(title)
    return Button(action: perform) { label(text) }
        .buttonStyle(PressScale())
        .accessibilityLabel(text)
        #if DEBUG
        .modifier(FitButtonProbe(title: title, action: perform))
        #endif
        .disabled(action == nil)
}

/// `Keep the date` and `Agree` (min-h 48, pills, gap 8) as CSS lays out two `flex: 1` siblings (`flex-basis: 0%`,
/// border-box): Keep starts from its 1.5 border either side (3), Agree from nothing, and they share the rest equally --
/// 151.5 and 148.5 of the 300 in a 343 column, not halves (Android's `FlexPair`, PIXEL-212). Stacked where a label does
/// not fit its share, as `StatusFlexPair` does.
private struct CallOffButtons: View {
    let tone: ReasonTone
    /// Nil: the pill keeps its look (the custom style reads no enabled state, so `.disabled` dims nothing) but is not
    /// actionable and VoiceOver hears it as not enabled.
    let onKeep: (() -> Void)?
    let onAgree: (() -> Void)?

    var body: some View {
        StatusFlexPair(gap: 8, firstBase: 3, secondBase: 0) {
            dateActionButton(DateCopy.keepTheDate, action: onKeep) { title in
                title.font(F.manrope(15, .bold)).foregroundColor(tone.fg)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, pairButtonPadding).padding(.vertical, 8)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(Capsule().fill(Color.liqElevated))
                    .overlay(Capsule().strokeBorder(tone.chipBorder, lineWidth: 1.5))
            }
            .fitTapArea()
            .fitAnchor("date:calloff-keep")
            .accessibilityIdentifier("date:calloff-keep")
            dateActionButton(DateCopy.agreeCallOff, action: onAgree) { title in
                HStack(spacing: 7) {
                    BrandIconView(icon: .check, size: 17, stroke: 2.6, tint: .liqElevated)
                    title.font(F.manrope(15, .bold)).foregroundColor(.liqElevated)
                }
                .padding(.horizontal, pairButtonPadding).padding(.vertical, 8)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(ShadowedPill(fill: tone.fg, shadows: shadowCta))
            }
            .fitTapArea()
            .fitAnchor("date:calloff-agree")
            .accessibilityIdentifier("date:calloff-agree")
        }
    }
}

/// The pulse ring's two values over one beat.
private struct PulseRing {
    var scale: CGFloat = 1
    var opacity: Double = 0.55
}

/// The kit's `Avatar` at 46 with the unread count badge (18 across in the border-box kit: a 2.5 white ring INSIDE it, the
/// tone's disc 13; Android's, PIXEL-212 -- it was drawn 23 across with the ring outside) and the
/// pulsing ring behind it (`su-pulse-ring`: 1 → 2.6 scale, .55 → 0 by 70%, 1.8 s, the brand curve).
/// Under reduced motion the ring is not drawn.
private struct MatchAvatar: View {
    let match: DateMatch
    let count: Int
    let tone: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .topTrailing) {
            MatchPhoto(name: match.name, photoURL: match.photoUrl, size: 46)
                .aboveWash(.circle)
            if !reduceMotion {
                Circle()
                    .fill(tone)
                    .frame(width: 18, height: 18)
                    .keyframeAnimator(initialValue: PulseRing(), repeating: true) { ring, v in
                        ring.scaleEffect(v.scale).opacity(v.opacity)
                    } keyframes: { _ in
                        let rise = Motion.pulseRing * 0.7
                        let curve = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.22, y: 1),
                                                     endControlPoint: UnitPoint(x: 0.36, y: 1))
                        KeyframeTrack(\.scale) {
                            LinearKeyframe(2.6, duration: rise, timingCurve: curve)
                            LinearKeyframe(2.6, duration: Motion.pulseRing - rise)
                        }
                        KeyframeTrack(\.opacity) {
                            LinearKeyframe(0, duration: rise, timingCurve: curve)
                            LinearKeyframe(0, duration: Motion.pulseRing - rise)
                        }
                    }
                    .offset(x: 3, y: -3)
                    .accessibilityHidden(true)
            }
            // A fixed-size mark, as the TabBar's badge: the count is spoken in the card's text.
            Text("\(count)")
                .font(F.manrope(10.5, .heavy))
                .foregroundColor(.liqElevated)
                .lineLimit(1)
                .frame(width: 13, height: 13)
                .background(Circle().fill(tone))
                .padding(2.5)
                .background(Circle().fill(Color.liqElevated))
                .aboveWash(.circle)
                .offset(x: 3, y: -3)
                .accessibilityHidden(true)
        }
        .frame(width: 46, height: 46)
    }
}

// MARK: - ⑨ Report a problem

/// ⑨ Always present while the date is active. Danger 6 % fill, 1 px danger 20 %, shield tile 40.
struct ReportRow: View {
    let onReport: () -> Void
    @ScaledMetric(relativeTo: .body) private var typeScale: CGFloat = 1

    var body: some View {
        Button(action: onReport) {
            HStack(alignment: .center, spacing: 13) {
                IconTile(size: 40, radius: 12, fill: Color.liqElevated, icon: .shield, iconSize: 19, tint: .liqDanger, stroke: 2.1)
                (Text(DateCopy.reportTitle).font(F.manrope(13.5, .bold)).foregroundColor(.liqFg)
                    + Text(" " + DateCopy.reportBody).font(F.manrope(13.5, .regular)).foregroundColor(.liqMuted))
                    .lineSpacing(TypeMetrics.lineSpacing(PS.manropeRegular, size: 13.5, multiple: 1.4))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .cssLineBox(13.5 * 1.4 * typeScale)
                    .frame(maxWidth: .infinity, alignment: .leading)
                BrandIconView(icon: .chevronRight, size: 18, stroke: 2.2, tint: .liqSubtle)
            }
            // 13 / 15 inside the 1 px border.
            .padding(EdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16))
            .background(RoundedRectangle(cornerRadius: 16).fill(Color.liqDanger.opacity(0.06)))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.liqDanger.opacity(0.20), lineWidth: 1))
            .fitTapArea()
        }
        .buttonStyle(PressScale())
    }
}

// MARK: - ⑩ intent + Show-up count

/// The eyebrow on one line, as the intent row measures it beside the count.
private func oneLineEyebrow(_ text: String, size: CGFloat = 11) -> some View {
    Text(text.uppercased())
        .font(F.manrope(size, .bold))
        .tracking(0.08)
        .foregroundColor(.liqSubtle)
}

/// The eyebrow, wrapping; a word wider than its column shrinks rather than being cut -- it read
/// `MUTUAL INTE...` at AX5 (the 4 Nov 2026 device audit).
///
/// `color` and `weight` default to the Date cards' own (subtle, 700); Match Mate's is orange 500 at 800 (SHOWUP-201),
/// the one other tone this label has. Tracking is the reference's numeric 0.08, which is px.
func eyebrow(_ text: String, size: CGFloat = 11, color: Color = .liqSubtle, weight: Font.Weight = .bold) -> some View {
    let upper = text.uppercased()
    return FitWords(text: upper, font: { s in F.manrope(size * s, weight) }) { s in
        Text(upper)
            .font(F.manrope(size * s, weight))
            .tracking(0.08)
            .foregroundColor(color)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// A shared value as a selected chip, with the icon the sheet draws (`vibeIcon`, `commonChips`).
private func sharedChip(_ label: String, icon: BrandIcon?, tone: ChipTone, size: ChipSize, iconSize: CGFloat,
                        stroke: CGFloat) -> some View {
    Chip(label: label, selected: true, tone: tone, size: size) { ink in
        if let icon { BrandIconView(icon: icon, size: iconSize, stroke: stroke, tint: ink) }
    }
}

/// ⑩ Only what matches: the intent line when both motivations are equal, otherwise the row keeps the
/// count under `{name}'s Show-up`; `You both want` with the shared vibes only, absent when none.
struct IntentCard: View {
    let date: ActiveDate

    var body: some View {
        let shared = intentShared(date.motivationYou, date.motivationThem)
        // 11 / 13 inside the 1 px border.
        Card(padding: EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14)) {
            VStack(alignment: .leading, spacing: 8) {
                // The count beside the intent where both fit on one line; under it where they do not
                // (the largest type, or the narrowest phone) -- fitted to the card, never past it.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: 12) {
                        intentLine(shared, fitted: false)
                        ShowUpRecordCount(record: date.match.showUp, size: .sm).fitAnchor("date:intent-record")
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        intentLine(shared, fitted: true)
                        ShowUpRecordCount(record: date.match.showUp, size: .sm).fitAnchor("date:intent-record")
                    }
                }
                if !date.sharedVibes.isEmpty {
                    Rectangle().fill(Color.liqBorderSoft).frame(height: 1)
                    VStack(alignment: .leading, spacing: 5) {
                        eyebrow(DateCopy.youBothWant)
                        WrapLayout(spacing: 6, lineSpacing: 6) {
                            ForEach(date.sharedVibes, id: \.self) { id in
                                sharedChip(vibeLabel(id) ?? id, icon: vibeIcon(id), tone: .orange, size: .sm, iconSize: 11, stroke: 2.4)
                            }
                        }
                    }
                }
            }
        }
    }
}

extension IntentCard {
    /// The heart (shared) or the shield, and the eyebrow over the shared motivation.
    /// `fitted`: wrapping, its words shrunk to the column (`FitWords`) -- under the count. Beside it, the
    /// one-line texts, so the row picks "beside" only where the whole intent fits on one line, as
    /// Android's `BesideOrUnder` does.
    fileprivate func intentLine(_ shared: Bool, fitted: Bool) -> some View {
        HStack(alignment: .center, spacing: 12) {
            if shared {
                BrandIconView(icon: .heartFilled, size: 20, tint: .liqOrange)
            } else {
                BrandIconView(icon: .shieldCheck, size: 20, tint: .liqPurple)
            }
            VStack(alignment: .leading, spacing: 0) {
                let label = shared ? DateCopy.mutualIntent : DateCopy.theirShowUp(date.match.name)
                if fitted { eyebrow(label) } else { oneLineEyebrow(label) }
                if shared {
                    let title = motivationOf(date.motivationThem)?.title ?? date.motivationThem ?? ""
                    if fitted {
                        FitWords(text: title, font: { s in F.manrope(15 * s, .semibold) }) { s in
                            Text(title).font(F.manrope(15 * s, .semibold)).foregroundColor(.liqFg)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    } else {
                        Text(title).font(F.manrope(15, .semibold)).foregroundColor(.liqFg)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - ⑪ quick actions

/// ⑪ Three tiles, gap 8 (Order Ride hidden until a ride-app API exists). Directions needs a place, so
/// with none there are two.
struct QuickActions: View {
    let hasPlace: Bool
    let onDirections: () -> Void
    let onShare: () -> Void
    let onCalendar: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            if hasPlace { tile(.navigation, DateCopy.directions, onDirections) }
            tile(.share, DateCopy.shareDate, onShare)
            tile(.calendar, DateCopy.calendar, onCalendar)
        }
    }

    private func tile(_ icon: BrandIcon, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                BrandIconView(icon: icon, size: 18, stroke: 2, tint: .liqPurple)
                // Wraps between words (`Share / Date`) at a large type on a narrow phone; a single word
                // wider than the tile (`Directions` at the largest size) shrinks rather than breaks.
                Text(label)
                    .font(F.manrope(12, .semibold))
                    .foregroundColor(.liqFg)
                    .multilineTextAlignment(.center)
                    .lineLimit(label.contains(" ") ? 2 : 1)
                    .minimumScaleFactor(0.5)
            }
            // 14 / 0 inside the 1 px border.
            .padding(EdgeInsets(top: 15, leading: 1, bottom: 15, trailing: 1))
            .frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: 16).fill(Color.liqElevated))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.liqBorderSoft, lineWidth: 1))
            .fitTapArea()
        }
        .buttonStyle(PressScale())
    }
}

// MARK: - ⑫ About

/// ⑫ The mini profile: photo 92 r16, `{name}, {age}`, area · distance, `ShowUpCount` xs, and the link.
struct AboutCard: View {
    let match: DateMatch
    let onSeeProfile: () -> Void

    var body: some View {
        // Padding 0, its contents inside the 1 px border.
        Card(padding: EdgeInsets(top: 1, leading: 1, bottom: 1, trailing: 1)) {
            HStack(alignment: .center, spacing: 14) {
                PhotoBackdrop(url: match.photoUrl, index: 0)
                    .frame(width: 92, height: 92)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 6) {
                    // A word wider than the column beside the photo shrinks: it was cut to `Leo...`.
                    let title = match.age.map { DateCopy.nameAge(match.name, $0) } ?? match.name
                    FitWords(text: title, font: { s in F.lora(20 * s, bold: true) }) { s in
                        Text(title).font(F.lora(20 * s, bold: true)).foregroundColor(.liqFg)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let line = aboutLine(district: match.district, distanceKm: match.distanceKm) {
                        Text(line).font(F.manrope(12, .medium)).foregroundColor(.liqSubtle)
                    }
                    // The record pill, one line: its type steps down where the column is too narrow (`ShowUpRecordCount`).
                    ShowUpRecordCount(record: match.showUp, size: .xs).fitAnchor("date:about-record")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(14)
            // Drawn 43 tall, as the reference's 12 / 12 around a 13 line under its 1 px `border-top`,
            // which CSS counts in the height -- hence 13 above. It answers at 44.
            Button(action: onSeeProfile) {
                HStack(spacing: 6) {
                    Text(DateCopy.seeProfile(match.name)).font(F.manrope(13, .semibold)).foregroundColor(.liqPurple)
                    BrandIconView(icon: .chevronRight, size: 14, stroke: 2.4, tint: .liqPurple)
                }
                .frame(maxWidth: .infinity)
                .padding(EdgeInsets(top: 13, leading: 16, bottom: 12, trailing: 16))
                .background(Color.liqRaised)
                .overlay(alignment: .top) { Rectangle().fill(Color.liqBorderSoft).frame(height: 1) }
                .overflowTapTarget()
            }
            .buttonStyle(PressScale())
            .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 19, bottomTrailingRadius: 19))
        }
    }
}

// MARK: - ⑬ in common

/// ⑬ Only what both filled in: the motivation when it is shared, then the shared interests. No overlap,
/// no card (Search's rule).
struct CommonCard: View {
    let date: ActiveDate

    var body: some View {
        let chips = commonChips(date)
        if !chips.isEmpty {
            // 16 inside the 1 px border.
            Card(padding: EdgeInsets(top: 17, leading: 17, bottom: 17, trailing: 17)) {
                eyebrow(DateCopy.inCommon, size: 13).padding(.bottom, 10)
                WrapLayout(spacing: 8, lineSpacing: 8) {
                    ForEach(chips.indices, id: \.self) { i in
                        sharedChip(chips[i].label, icon: chips[i].icon, tone: .lavender, size: .md, iconSize: 13, stroke: 2.2)
                    }
                }
            }
        }
    }
}

// MARK: - ⑭ How the date works

/// ⑭ Four rows, gap 14. Rows 1, 2 and 4 rewritten 8 Dec 2026 for the proof rework: a fixed meeting point, I'm here, an end without a review.
struct DateWorksCard: View {
    let date: ActiveDate
    let zone: TimeZone
    @ScaledMetric(relativeTo: .body) private var typeScale: CGFloat = 1

    var body: some View {
        let rows: [(BrandIcon, String, String)] = [
            (.mapPin, worksMeetLine(date, zone: zone), DateCopy.worksMeetSub),
            (.navigation, DateCopy.worksImHere, worksWindowLine(date: date, zone: zone)),
            (.clock, DateCopy.worksThirty, DateCopy.worksThirtySub),
            (.check, DateCopy.worksEnd, DateCopy.worksEndSub),
        ]
        // 16 inside the 1 px border.
        Card(padding: EdgeInsets(top: 17, leading: 17, bottom: 17, trailing: 17)) {
            Text(DateCopy.worksTitle)
                .font(F.lora(18, bold: true))
                .foregroundColor(.liqFg)
                .accessibilityAddTraits(.isHeader)
                .padding(.bottom, 14)
            VStack(alignment: .leading, spacing: 14) {
                ForEach(rows.indices, id: \.self) { i in
                    HStack(alignment: .top, spacing: 14) {
                        IconTile(size: 32, radius: 10,
                                 fill: LinearGradient(colors: Color.suGradBlush, startPoint: .top, endPoint: .bottom),
                                 icon: rows[i].0, iconSize: 16, tint: .liqOrange, stroke: 2.2)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(rows[i].1).font(F.manrope(15, .bold)).foregroundColor(.liqFg)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(rows[i].2)
                                .font(F.manrope(13, .regular))
                                .foregroundColor(.liqMuted)
                                .lineSpacing(TypeMetrics.lineSpacing(PS.manropeRegular, size: 13, multiple: 1.4))
                                .fixedSize(horizontal: false, vertical: true)
                                .cssLineBox(13 * 1.4 * typeScale)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
    }
}

// MARK: - ⑱ Cancel my date

/// ⑧ The quiet line in the link's place: 12.5 / 1.5 subtle, as the ticket says (Esma, 22 Dec 2026), centred,
/// `max-width: 320` as a centred box, padding 10 28 0
/// (CSS `border-box`: the 320 counts the padding), `text-wrap: pretty`. Not tappable, no role.
/// Drawn by `DateScreen`'s column under a bare `if case`, as the link is: a view that is present and draws nothing would
/// take the column's 8 on both sides (the empty-slot trap).
struct QuietLine: View {
    let text: String

    var body: some View {
        PrettyText(text, font: uiFont(PS.manropeRegular, 12.5, .regular), lineHeight: 12.5 * 1.5, color: .liqSubtle,
                   centered: true)
            // The text alone, before the padding: the fit sweep holds it inside the column and its slot.
            .fitAnchor("date:quiet-text")
            .padding(EdgeInsets(top: 10, leading: 28, bottom: 0, trailing: 28))
            .frame(maxWidth: 320)
            // Measure the padded box before the full-width slot centres it.
            .fitAnchor("date:quiet-box")
            .frame(maxWidth: .infinity)
    }
}

/// ⑦ The link: danger 13 / 600, centred, padding 10 0. Date 07's sheet (SHOWUP-214) gives its tap a meaning.
struct CancelLink: View {
    /// Nil until SHOWUP-214: the link looks as drawn but is not actionable and VoiceOver hears it as not enabled
    /// (`PressScale` reads no enabled state, so `.disabled` restyles nothing).
    let onCancel: (() -> Void)?

    var body: some View {
        dateActionButton(DateCopy.cancelDate, action: onCancel) { title in
            title
                .font(F.manrope(13, .semibold))
                .foregroundColor(.liqDanger)
                .padding(.vertical, 10)
                .overflowTapTarget()
        }
        .frame(maxWidth: .infinity)
    }
}
