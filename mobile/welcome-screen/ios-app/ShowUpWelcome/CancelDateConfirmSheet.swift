// CancelDateConfirmSheet.swift
// ShowUp · A to E, the Cancel my date sheet (SHOWUP-214), from `CancelDateConfirmSheet` in
// `screen-cancel-my-date-reference.jsx`. Android's `CancelDateConfirmSheet.kt`.
//
// ONE MODAL SHELL. The chat not open yet (A), a message written (B), the chat open (C), from meet - 0:45 (D) and a cancel
// that did not go through (E) are one sheet whose parts are replaced in place -- never a second sheet. The shell scrolls
// inside, so the buttons are reached by scrolling on every phone. There is no in-sheet "requested" state: a time sent
// from the sheet closes it.
//
// The screen takes values and closures (`CancelUi`, `CancelActions`); it never receives a navigator, so every frame
// renders in every state at every size with no device.
//
// Numbers are the reference's, with CSS's border-in-the-box counted into the padding where SwiftUI only draws a border
// inside (a row's 13 + its 1 pt), and the line boxes as `PrettyText`'s. Colours are the reference's own too (R12, the
// contrast swaps, was withdrawn on 21 Dec 2026): `Message {name}` in the CTA orange and the counter in the subtle ink. The
// placeholder is muted, the lightness the spec sheet draws it at (the reference leaves it to the browser).

import SwiftUI

/// The ids the fit tests read, one place.
extension FitAnchorID {
    static let cancelSheet = "cancel-sheet"
    static let cancelPortrait = "cancel-portrait"
    static let cancelPill = "cancel-pill"
    static let cancelHeadline = "cancel-headline"
    static let cancelReason = "cancel-reason"
    static let cancelSolution = "cancel-solution"
    static let cancelSolutionBody = "cancel-solution-body"
    static let cancelTileTime = "cancel-tile-time"
    static let cancelMessage = "cancel-message"
    static let cancelCounts = "cancel-counts"
    static let cancelNote = "cancel-note"
    static let cancelNoteCount = "cancel-note-count"
    static let cancelKeep = "cancel-keep"
    static let cancelConfirm = "cancel-confirm"
    static let cancelWarning = "cancel-warning"
}

/// Every tap the sheet can send. The host binds them to the model; a test records them.
struct CancelActions {
    var onKeep: () -> Void = {}
    var onDismiss: () -> Void = {}
    var onMessage: () -> Void = {}
    var onChangeTime: () -> Void = {}
    var onNote: (String) -> Void = { _ in }
    var onCancel: () -> Void = {}
}

// MARK: text

/// One paragraph as the reference sets it: Manrope, a CSS line box, pretty-wrapped. The marks are the runs': `<strong>`
/// is 700 in the ink. The reference's `<em>` is drawn plain: CLAUDE.md never uses Manrope italics.
private func cancelPara(_ runs: [Run], size: CGFloat, lineHeight: CGFloat, color: Color, centered: Bool = false,
                        pretty: Bool = true) -> PrettyText {
    return PrettyText(runs: runs.map { ($0.text, $0.style != .plain) },
                      font: chatFont(PS.manropeRegular, size, .regular), lineHeight: size * lineHeight, color: color,
                      emphasisFont: chatFont(PS.manropeBold, size, .bold), emphasisColor: .liqFg,
                      centered: centered, pretty: pretty)
}

private func cancelPara(_ text: String, size: CGFloat, lineHeight: CGFloat, color: Color, centered: Bool = false,
                        pretty: Bool = true) -> PrettyText {
    cancelPara([Run(text: text)], size: size, lineHeight: lineHeight, color: color, centered: centered, pretty: pretty)
}

// MARK: the shell

/// A to E while the model's sheet is open, nothing otherwise. The scrim and a swipe close it (the model's `dismiss`);
/// nothing is stored and the message is discarded. `endOnKeyboard`: with the keys up, the sheet comes to its end, so the
/// field, the counter and the buttons show together; `endAgain` brings it back there when E's box appears (Android
/// re-pins on the grown scroll range).
struct CancelDateSheetHost: View {
    let ui: CancelUi
    var zone: TimeZone = .current
    var actions = CancelActions()

    var body: some View {
        if ui.open, let date = ui.date {
            ModalShell(label: CancelCopy.titleLead + CancelCopy.titleItalic, onDismiss: { _ in actions.onDismiss() },
                       endOnKeyboard: true, endAgain: ui.failed, contentPadding: EdgeInsets()) {
                CancelDateConfirmSheet(ui: ui, name: date.match.name, pill: guardPill(date, zone: zone),
                                       photoUrl: date.match.photoUrl, actions: actions)
            }
            .fitModal()
        }
    }
}

/// The sheet's content, padding `10 0 26`, in the reference's order: the portrait, the title and body, the three reasons,
/// the solution box (while it has a part), the amber count box, the message and the choices.
struct CancelDateConfirmSheet: View {
    let ui: CancelUi
    let name: String
    let pill: String
    let photoUrl: URL?
    var actions = CancelActions()

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            CancelPortrait(name: name, pill: pill, photoUrl: photoUrl)
            CancelTitle(name: name)
            CancelReasons(name: name)
            // Neither the tile nor `Message {name}`: no box at all, rather than a heading with nothing under it.
            if ui.solutionShown { CancelSolution(ui: ui, name: name, actions: actions) }
            CancelCountsBox()
            CancelNoteBlock(ui: ui, name: name, actions: actions)
            CancelChoices(ui: ui, name: name, actions: actions)
        }
        .padding(EdgeInsets(top: 10, leading: 0, bottom: 26, trailing: 0))
        .frame(maxWidth: .infinity)
        .fitAnchor(FitAnchorID.cancelSheet)
    }
}

// MARK: the portrait

/// {name}, made real: the match's photo 244 tall, radius 24, `center 22%`, the ink gradient, the pill and the line.
private struct CancelPortrait: View {
    let name: String
    let pill: String
    let photoUrl: URL?

    var body: some View {
        // rgba(29,17,41,0) at 38% to rgba(29,17,41,.78): the ink at both ends, so the ramp never passes through grey.
        let ramp = LinearGradient(stops: [.init(color: Color.liqFg.opacity(0), location: 0.38),
                                          .init(color: Color.liqFg.opacity(0.78), location: 1)],
                                  startPoint: .top, endPoint: .bottom)
        // 244 is a floor: at the largest type the caption sets the height instead of being cut at the top.
        caption
            .frame(maxWidth: .infinity, minHeight: 244, alignment: .bottomLeading)
            .background { ramp }
            .background { PhotoBackdrop(url: photoUrl, index: 0, focusTop22: true) }
            .clipShape(RoundedRectangle(cornerRadius: 24))
            // The anchor is the portrait itself, inside its 6 / 20 margin.
            .fitAnchor(FitAnchorID.cancelPortrait)
            .padding(EdgeInsets(top: 6, leading: 20, bottom: 0, trailing: 20))
    }

    private var caption: some View {
        VStack(alignment: .leading, spacing: 0) {
            // The reference's `backdrop-filter: blur(6px)` is dropped, as on Android: over the gradient the 16 % white
            // tint reads the same without it.
            HStack(spacing: 6) {
                BrandIconView(icon: .calendar, size: 13, stroke: 2.4, tint: .white).accessibilityHidden(true)
                Text(pill).font(F.manrope(11.5, .bold)).foregroundColor(.white)
                    .fixedSize(horizontal: false, vertical: true)
            }
            // Pad 5 11, plus the 1 pt border, which CSS counts in the box.
            .padding(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
            .background(Capsule().fill(Color.white.opacity(0.16)))
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.28), lineWidth: 1))
            .fitAnchor(FitAnchorID.cancelPill)
            Color.clear.frame(height: 8)
            counting
        }
        .padding(EdgeInsets(top: 0, leading: 18, bottom: 16, trailing: 18))
    }

    /// Lora 700 24 / 1.1, -0.01em, white.
    private var counting: PrettyText {
        var text = PrettyText(CancelCopy.counting(name), font: chatFont(PS.loraBold, 24, .bold), lineHeight: 24 * 1.1,
                              color: .white)
        text.tracking = -0.01 * 24
        text.pretty = false
        return text
    }
}

// MARK: the title

/// `Cancel your date?` (Lora 700 27 / 1.14, -0.01em, the italic run with the orange wash) and the line under it.
private struct CancelTitle: View {
    let name: String

    var body: some View {
        VStack(spacing: 0) {
            WashHeadline(parts: [(CancelCopy.titleLead, false), (CancelCopy.titleItalic, true)],
                         fontSize: 27, lineHeightMultiple: 1.14, trackingEm: -0.01, centered: true, cssLineBox: true,
                         heading: true)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .fitAnchor(FitAnchorID.cancelHeadline)
            Color.clear.frame(height: 10)
            cancelPara(CancelCopy.body(name), size: 15, lineHeight: 1.55, color: .liqMuted, centered: true)
                .frame(maxWidth: 330)
        }
        .padding(EdgeInsets(top: 20, leading: 24, bottom: 0, trailing: 24))
        .frame(maxWidth: .infinity)
    }
}

// MARK: the reasons

private struct CancelReasons: View {
    let name: String
    private let icons: [BrandIcon] = [.smile, .heart, .star]

    var body: some View {
        let reasons = CancelCopy.reasons(name)
        VStack(spacing: 10) {
            ForEach(reasons.indices, id: \.self) { index in
                let shape = RoundedRectangle(cornerRadius: 16)
                HStack(alignment: .top, spacing: 13) {
                    BrandIconView(icon: icons[index], size: 18, stroke: 2.2, tint: .liqPurple)
                        .frame(width: 34, height: 34)
                        .background(RoundedRectangle(cornerRadius: 11).fill(Color.liqPurple.opacity(0.10)))
                        .padding(.top, 1)
                        .accessibilityHidden(true)
                    cancelPara(reasons[index], size: 13.5, lineHeight: 1.5, color: .liqMuted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                // Pad 13 15, plus the 1 pt border, which CSS counts in the box.
                .padding(EdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16))
                .frame(maxWidth: .infinity)
                .background(shape.fill(Gradients.lilac()))
                .overlay(shape.strokeBorder(Color.liqBorderSoft, lineWidth: 1))
                .fitAnchor("\(FitAnchorID.cancelReason)-\(index)")
            }
        }
        .padding(EdgeInsets(top: 20, leading: 24, bottom: 0, trailing: 24))
    }
}

// MARK: the solution box

/// `Sometimes life happens`, with what is left to try: `Change meet time` and its line while a later time can still be
/// agreed (the same check as the Date screen's pill), `Message {name}` and its line while the chat is open. Children
/// 10 apart. Both inert while the cancel is in flight.
private struct CancelSolution: View {
    let ui: CancelUi
    let name: String
    let actions: CancelActions

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 18)
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 9) {
                BrandIconView(icon: .messageCircle, size: 17, stroke: 2.3, tint: .liqOrange).accessibilityHidden(true)
                title.frame(maxWidth: .infinity, alignment: .leading)
            }
            if ui.timeTile {
                cancelPara(CancelCopy.solutionBody(name), size: 13, lineHeight: 1.5, color: .liqMuted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fitAnchor(FitAnchorID.cancelSolutionBody)
                CancelTimeTile(inert: ui.cancelling, action: actions.onChangeTime)
            }
            if ui.showMessage {
                cancelPara(CancelCopy.talkFirst(name), size: 13, lineHeight: 1.5, color: .liqMuted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                CancelMessageButton(name: name, inert: ui.cancelling, action: actions.onMessage)
            }
        }
        // Pad 16 16 15, plus the 1 pt border, which CSS counts in the box.
        .padding(EdgeInsets(top: 17, leading: 17, bottom: 16, trailing: 17))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(shape.fill(LinearGradient(colors: Color.suGradBlush, startPoint: .top, endPoint: .bottom)))
        .overlay(shape.strokeBorder(Color.liqOrange.opacity(0.18), lineWidth: 1))
        .fitAnchor(FitAnchorID.cancelSolution)
        .padding(EdgeInsets(top: 18, leading: 24, bottom: 0, trailing: 24))
    }

    /// 13.5 / 800, the ink, the line box Manrope's own.
    private var title: PrettyText {
        PrettyText(CancelCopy.solutionTitle(name), font: chatFont(PS.manropeXBold, 13.5, .heavy),
                   lineHeight: 13.5 * 1.366, color: .liqFg)
    }
}

/// `Change meet time`: white, the soft border, radius 16, pad 14 8, `clock` 18 / 2 in the violet over 13 / 600.
private struct CancelTimeTile: View {
    let inert: Bool
    let action: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 16)
        Button(action: action) {
            VStack(spacing: 6) {
                BrandIconView(icon: .clock, size: 18, stroke: 2, tint: .liqPurple).accessibilityHidden(true)
                Text(CancelCopy.changeTime).font(F.manrope(13, .semibold)).foregroundColor(.liqFg)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            // Pad 14 8, plus the 1 pt border, which CSS counts in the box.
            .padding(EdgeInsets(top: 15, leading: 9, bottom: 15, trailing: 9))
            .frame(maxWidth: .infinity)
            .background(shape.fill(Color.liqElevated))
            .overlay(shape.strokeBorder(Color.liqBorderSoft, lineWidth: 1))
            .opacity(inert ? 0.6 : 1)
        }
        .buttonStyle(PressScale())
        .fitTapArea()
        .fitAnchor(FitAnchorID.cancelTileTime)
        .disabled(inert)
    }
}

/// `Message {name}`: white, h 48, radius 14, the orange hairline, `message-circle` 17 / 2.4, 15 / 700, in the CTA orange.
private struct CancelMessageButton: View {
    let name: String
    let inert: Bool
    let action: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14)
        Button(action: action) {
            HStack(spacing: 8) {
                BrandIconView(icon: .messageCircle, size: 17, stroke: 2.4, tint: .liqOrange).accessibilityHidden(true)
                Text(CancelCopy.message(name)).font(F.manrope(15, .bold)).foregroundColor(.liqOrange)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(shape.fill(Color.liqElevated))
            .overlay(shape.strokeBorder(Color.liqOrange.opacity(0.35), lineWidth: 1))
            .opacity(inert ? 0.6 : 1)
        }
        .buttonStyle(PressScale())
        .fitTapArea()
        .fitAnchor(FitAnchorID.cancelMessage)
        .disabled(inert)
    }
}

// MARK: what it counts

/// `Counts as one of your last 5 dates, not confirmed.`: amber at .09, its hairline at .28, `calendar` 17 / 2.3, 13 / 600.
private struct CancelCountsBox: View {
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14)
        HStack(alignment: .top, spacing: 11) {
            BrandIconView(icon: .calendar, size: 17, stroke: 2.3, tint: .liqAmberIcon)
                .padding(.top, 1)
                .accessibilityHidden(true)
            PrettyText(CancelCopy.counts, font: chatFont(PS.manropeSemi, 13, .semibold), lineHeight: 13 * 1.5,
                       color: .liqAmberTitle)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        // Pad 14 16, plus the 1 pt border, which CSS counts in the box.
        .padding(EdgeInsets(top: 15, leading: 17, bottom: 15, trailing: 17))
        .frame(maxWidth: .infinity)
        .background(shape.fill(Color.liqAmberWash))
        .overlay(shape.strokeBorder(Color.liqAmberBorder.opacity(0.28), lineWidth: 1))
        .fitAnchor(FitAnchorID.cancelCounts)
        .padding(EdgeInsets(top: 16, leading: 24, bottom: 0, trailing: 24))
    }
}

// MARK: the message

/// `Tell {name} why`, its helper, the field and the counter. The field is 3 rows (Manrope 14.5 / 1.45), radius 16, a 1.5
/// border in `--liq-border`, white, pad 12 14, and never takes more than 300 units: the model cuts a paste.
private struct CancelNoteBlock: View {
    let ui: CancelUi
    let name: String
    let actions: CancelActions
    /// What the editor shows. Local, because the model's capped value can equal what it already holds (a 301st character
    /// typed at exactly 300), and an unchanged model value would never redraw the editor: it would keep the extra
    /// character while the counter said 300. The editor takes this first, then `onChange` writes the cap back.
    @State private var typed: String

    init(ui: CancelUi, name: String, actions: CancelActions) {
        self.ui = ui
        self.name = name
        self.actions = actions
        _typed = State(initialValue: ui.note)
    }

    /// UITextView's own text inset under `TextEditor`: 5 of line-fragment padding at the sides, 8 above and below. Taken off
    /// the field's padding so the first character lands where the reference puts it.
    private let editorInsetX: CGFloat = 5
    private let editorInsetY: CGFloat = 8
    private let size: CGFloat = 14.5
    private let multiple: CGFloat = 1.45
    /// `F.manrope` grows with Dynamic Type (relative to body), so the three rows and their pitch grow with it: a fixed
    /// 3 x 14.5 x 1.45 showed about one line at the accessibility sizes. Android's `minLines = 3` does this by itself.
    @ScaledMetric(relativeTo: .body) private var typeScale: CGFloat = 1

    var body: some View {
        let count = cancelNoteCount(ui.note)
        VStack(alignment: .leading, spacing: 0) {
            Text(CancelCopy.noteLabel(name)).font(F.manrope(14, .bold)).foregroundColor(.liqFg)
                .accessibilityHidden(true)
            Color.clear.frame(height: 4)
            cancelPara(CancelCopy.noteHelper(name), size: 12.5, lineHeight: 1.45, color: .liqMuted)
                .frame(maxWidth: .infinity, alignment: .leading)
            Color.clear.frame(height: 8)
            field(count: count)
            Color.clear.frame(height: 6)
            HStack {
                Spacer(minLength: 0)
                Text(CancelCopy.counter(count)).font(F.manrope(12, .semibold)).monospacedDigit()
                    .foregroundColor(cancelCounterDanger(ui.note) ? .liqDangerFg : .liqSubtle)
                    // The field's label already says "{n} of 300 characters" (as Android's state description), so the
                    // counter is not read a second time.
                    .accessibilityHidden(true)
                    .fitAnchor(FitAnchorID.cancelNoteCount)
            }
        }
        .padding(EdgeInsets(top: 18, leading: 24, bottom: 0, trailing: 24))
    }

    private func field(count: Int) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16)
        // Three lines of 14.5 x 1.45, then the editor's own 8 above and below.
        let editorHeight = 3 * size * typeScale * multiple + 2 * editorInsetY
        return ZStack(alignment: .topLeading) {
            if typed.isEmpty {
                // Muted, as Android: the spec sheet draws the placeholder at muted's lightness (117 vs muted 115; subtle is 151).
                Text(CancelCopy.notePlaceholder(name))
                    .font(F.manrope(size, .regular))
                    .foregroundColor(.liqMuted)
                    .lineSpacing(TypeMetrics.lineSpacing(PS.manropeRegular, size: size * typeScale, multiple: multiple))
                    .padding(.horizontal, editorInsetX)
                    .padding(.vertical, editorInsetY)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            TextEditor(text: $typed)
                .font(F.manrope(size, .regular))
                .foregroundColor(.liqFg)
                .lineSpacing(TypeMetrics.lineSpacing(PS.manropeRegular, size: size * typeScale, multiple: multiple))
                .scrollContentBackground(.hidden)
                .textInputAutocapitalization(.sentences)
                .tint(.liqPurple)
                .frame(height: editorHeight)
                // The label carries the counter's state, so the field says how much is left to type.
                .accessibilityLabel(Text(cancelNoteAccessibilityLabel(name: name, count: count)))
                .onChange(of: typed) { _, raw in
                    // Read-only while the cancel is in flight (Android's `readOnly`), without dropping the keyboard as
                    // `.disabled` would: a keystroke is put back.
                    if ui.cancelling {
                        if raw != ui.note { typed = ui.note }
                        return
                    }
                    let capped = cappedNote(raw)
                    if capped != raw { typed = capped }
                    actions.onNote(capped)
                }
                // A restore, or the model changing the text itself.
                .onChange(of: ui.note) { _, note in
                    if note != typed { typed = note }
                }
        }
        // Pad 12 14 plus the 1.5 border, less the editor's own inset.
        .padding(.horizontal, 15.5 - editorInsetX)
        .padding(.vertical, 13.5 - editorInsetY)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(shape.fill(Color.liqElevated))
        .overlay(shape.strokeBorder(Color.liqBorder, lineWidth: 1.5))
        .fitAnchor(FitAnchorID.cancelNote)
    }
}

// MARK: the choices

/// Padding `20 24 0`, gap 10: E's box (when the cancel failed), `Keep my date` (sunset, h 54, radius 18, the violet glow),
/// the quiet red link, and the warning.
private struct CancelChoices: View {
    let ui: CancelUi
    let name: String
    let actions: CancelActions

    var body: some View {
        VStack(spacing: 10) {
            // The box carries its own 14 below (`margin 0 0 14`) beside the column's 10, as the reference does.
            if ui.failed { EndErrorBox(text: CancelCopy.cancelFailed) }
            SheetPrimaryButton(label: CancelCopy.keep, waiting: ui.cancelling, anchor: FitAnchorID.cancelKeep,
                               minHeight: 54, glow: shadowViolet, action: actions.onKeep)
            confirm
            warningText
                .padding(.horizontal, 8)
                .fitAnchor(FitAnchorID.cancelWarning)
        }
        .padding(EdgeInsets(top: 20, leading: 24, bottom: 0, trailing: 24))
    }

    /// 12 / 700 / 1.4, centred, in the red.
    private var warningText: PrettyText {
        PrettyText(CancelCopy.warning(name), font: chatFont(PS.manropeBold, 12, .bold), lineHeight: 12 * 1.4,
                   color: .liqCancelRed, centered: true)
    }

    /// `Cancel my date`: min 44, 14.5 / 600 in the red, underlined. Disabled below 20 trimmed characters (alpha .45, no
    /// tap, and VoiceOver hears it dimmed through `.disabled`); inert while a cancel is in flight. The kit's underline
    /// offset of 3 is not reproduced: SwiftUI's `underline` takes no offset.
    private var confirm: some View {
        let enabled = ui.canCancel
        return Button(action: actions.onCancel) {
            Text(CancelCopy.confirm).font(F.manrope(14.5, .semibold)).foregroundColor(.liqCancelRed)
                .underline(true, color: .liqCancelRed)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 44)
                .opacity(enabled ? (ui.cancelling ? 0.6 : 1) : 0.45)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressScale())
        .fitTapArea()
        .fitAnchor(FitAnchorID.cancelConfirm)
        .disabled(!enabled || ui.cancelling)
    }
}
