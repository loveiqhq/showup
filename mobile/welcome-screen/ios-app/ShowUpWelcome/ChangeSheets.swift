// ChangeSheets.swift
// ShowUp · the time picker, Date 05 A and K (SHOWUP-196, 221), from `screen-change-update-reference.jsx`
//
// One shell, `ChangeFullSheet`: a full screen with one scrolling list and a footer pinned to the bottom of the
// column -- the binding note (or K's error) over the two buttons. The footer is always above the fold; the list
// ends above it, so its last row scrolls clear. Android's `ChangeSheets.kt`.
//
// The screen takes values and closures: `ChangePickerUi` in, taps out. It never receives a navigator, so every
// frame renders in every state at every size with no device.

import SwiftUI

/// The values the picker reads from the date, already the date's own: the match's first name, the BINDING time (a
/// pending suggestion moves nothing), the server's later slots and the phone's zone.
struct ChangeSheetContext: Equatable, Sendable {
    var name: String
    var bindingTime: Date
    var slots: [Date]
    var zone: TimeZone

    var time: String { changeClock(bindingTime, zone: zone) }
    var deadline: String { changeClock(changeDeadline(binding: bindingTime), zone: zone) }
}

// MARK: the shell

/// The full-screen shell: the list scrolls (pad 0 20), the footer sits at the bottom of the column (pad 14 20, gap
/// 10, the soft rule above, a violet-free ink shadow cast up). The footer's fill is the reference's 94% cream, drawn
/// as the opaque cream it composites to over the cream page and WITHOUT backdrop blur: the 193 rule for pinned
/// bars -- a translucent bar over white rows would show their text through it.
///
/// It is a `safeAreaInset`, so it rides the keyboard and the home indicator instead of being placed by a Y, and the
/// list ends above it. The reference's 30 bottom padding is the mock home indicator; here the real inset replaces it.
private struct ChangeNoteCapKey: EnvironmentKey {
    static let defaultValue: CGFloat = .infinity
}

extension EnvironmentValues {
    /// The tallest the footer's note may be before it scrolls (a quarter of the sheet): the buttons stay pinned.
    fileprivate var changeNoteCap: CGFloat {
        get { self[ChangeNoteCapKey.self] }
        set { self[ChangeNoteCapKey.self] = newValue }
    }
}

/// The reference's `ChangeFullSheet` top spacer (`height: 62`), under the status bar. Local: the picker's own
/// geometry, not a spacing step.
private let sheetTopSpacer: CGFloat = 62

struct ChangeFullSheet<Content: View, Footer: View>: View {
    @ViewBuilder let content: () -> Content
    @ViewBuilder let footer: () -> Footer

    var body: some View {
        // A quarter of the screen caps the footer's note, which scrolls inside it, so at the largest type on a short
        // phone the note never pushes the buttons off the screen. Android's `ChangeFooter`.
        GeometryReader { proxy in
            sheet(footerCap: proxy.size.height * 0.25)
        }
    }

    private func sheet(footerCap: CGFloat) -> some View {
        ScrollView {
            VStack(spacing: 0) { content() }
                .padding(EdgeInsets(top: 0, leading: 20, bottom: 16, trailing: 20))
                .fitAnchor("change:list")
        }
        // The reference's fixed 62 spacer above the list, under the status bar: the kit's phone frame lays the sheet
        // out below its 54 status bar, so the 62 is space under it, not a mock of it (spec sheet frame A).
        .padding(.top, sheetTopSpacer)
        .background(Color.liqCream.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            footer()
                .environment(\.changeNoteCap, footerCap)
                // Pad 14 20 plus the 1 pt rule CSS counts in the box.
                .padding(EdgeInsets(top: 15, leading: 20, bottom: 14, trailing: 20))
                .frame(maxWidth: .infinity)
                .background(
                    Color.liqCream
                        .shadow(color: Color.liqFg.opacity(0.08), radius: 14, y: -10)
                        .ignoresSafeArea(edges: .bottom))
                .overlay(alignment: .top) { Rectangle().fill(Color.liqBorderSoft).frame(height: 1) }
                .fitAnchor("change:footer")
                .fitPinnedBar()
        }
    }
}

// MARK: the head

private struct ChangeSheetHead: View {
    let title: String
    let currentLabel: String
    let currentValue: String
    let line2: String
    let line3: String

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14)
        VStack(spacing: 0) {
            // Margin 4 0 6.
            Text(title)
                .font(F.lora(24, bold: true)).tracking(-0.01 * 24)
                .foregroundColor(.liqFg)
                .multilineTextAlignment(.center)
                // Lora 24 in CSS line boxes of 1.15, which only UIKit sets: the title's lines sit as drawn.
                .cssLineBox(24 * 1.15)
                .padding(.top, 4).padding(.bottom, 6)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 0) {
                (Text(currentLabel).foregroundColor(.liqMuted)
                    + Text(currentValue).fontWeight(.bold).foregroundColor(.liqFg))
                    .font(F.manrope(13.5, .regular))
                    .frame(maxWidth: .infinity, alignment: .leading)
                subLine(line2)
                subLine(line3).padding(.top, 6)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // Pad 12 14 plus the 1 pt border, which CSS counts in the box.
            .padding(EdgeInsets(top: 13, leading: 15, bottom: 13, trailing: 15))
            .background(shape.fill(Color.liqPurple.opacity(0.07)))
            .overlay(shape.strokeBorder(Color.liqPurple.opacity(0.14), lineWidth: 1))
        }
        .padding(.bottom, 16)
    }

    private func subLine(_ text: String) -> some View {
        PrettyText(text, font: chatFont(PS.manropeRegular, 13.5, .regular), lineHeight: 13.5 * 1.45, color: .liqMuted)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: the binding note and the error

/// The binding rule (A, B, C, D): the amber box 12 14 (compact 9 11), radius 14, `alert-circle` 17 (15), its one
/// sentence bold. Strings in, so the card, the purple card and the picker each pass the values they hold.
///
/// The amber is the kit's warning tone for this one note (`rgba(245,158,11,.09)`, `#78350f`), which no colour token
/// holds -- it is Date 05's alone, so it stays here.
struct BindingNote: View {
    let name: String
    let time: String
    let deadline: String
    var compact = false

    private static let ink = Color.liqAmberTitle
    private static let icon = Color.liqAmberIcon

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14)
        let size: CGFloat = compact ? 12 : 13
        HStack(alignment: .top, spacing: 10) {
            BrandIconView(icon: .alertCircle, size: compact ? 15 : 17, stroke: 2.2, tint: Self.icon)
                .padding(.top, 1)
                .accessibilityHidden(true)
            PrettyText(ChangeCopy.binding(time: time, name: name, deadline: deadline),
                       font: chatFont(PS.manropeBold, size, .bold), lineHeight: size * 1.45, color: Self.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        // No frame, like every other amber box (Esma, 23 Dec 2026; the reference draws a 1 pt one). The padding keeps
        // the reference's 12 14 (compact 9 11) plus that 1 pt, so the text does not move.
        .padding(EdgeInsets(top: compact ? 10 : 13, leading: compact ? 12 : 15, bottom: compact ? 10 : 13, trailing: compact ? 12 : 15))
        .background(shape.fill(Color.liqAmberWash))
        .accessibilityElement(children: .combine)
    }
}

/// K's box, the Date 02 / 194 `SheetErrorBox` look with the ticket's string: it replaces the binding note.
struct ChangeError: View {
    let message: String

    var body: some View { SheetErrorBox(message: message) }
}

// MARK: the footer

private struct ChangeFooter: View {
    let ctx: ChangeSheetContext
    let ui: ChangePickerUi
    let primary: String
    let onSuggest: () -> Void
    let onCancel: () -> Void
    @Environment(\.changeNoteCap) private var noteCap

    @ViewBuilder private var note: some View {
        if ui.sendFailed {
            ChangeError(message: ChangeCopy.sendFailed)
        } else {
            BindingNote(name: ctx.name, time: ctx.time, deadline: ctx.deadline)
        }
    }

    var body: some View {
        VStack(spacing: 10) {
            ViewThatFits(in: .vertical) {
                note
                ScrollView(.vertical, showsIndicators: false) { note }
            }
            .frame(maxHeight: noteCap)
            SheetPrimaryButton(label: primary, enabled: ui.hasSelection, waiting: ui.sending, anchor: "change:primary", action: onSuggest)
                .accessibilityIdentifier("change-primary")
            SheetSecondaryButton(label: ChangeCopy.cancel, inert: ui.sending, anchor: "change:cancel", action: onCancel)
                .accessibilityIdentifier("change-cancel")
        }
    }
}

// MARK: A · the time picker

/// A, and K when `ChangePickerUi.sendFailed`: the head, then a 4-column grid of the server's slots (gap 6, h 44,
/// radius 12). The primary reads `Pick a time` (disabled) until one is selected, then `Suggest {slot}`.
struct ChangePickerScreen: View {
    let ctx: ChangeSheetContext
    let ui: ChangePickerUi
    let onSelect: (Date) -> Void
    let onSuggest: () -> Void
    let onCancel: () -> Void

    var body: some View {
        let latest = latestSlot(ctx.slots).map { changeClock($0, zone: ctx.zone) } ?? ""
        ChangeFullSheet {
            ChangeSheetHead(
                title: ChangeCopy.timeTitle,
                currentLabel: ChangeCopy.timeCurrent, currentValue: ctx.time,
                line2: ChangeCopy.timeChoose(name: ctx.name, latest: latest),
                line3: ChangeCopy.agreeBy(name: ctx.name, deadline: ctx.deadline, time: ctx.time))
            slotGrid
        } footer: {
            ChangeFooter(
                ctx: ctx, ui: ui,
                primary: ui.slot.map { ChangeCopy.suggest(changeClock($0, zone: ctx.zone)) } ?? ChangeCopy.pickTime,
                onSuggest: onSuggest, onCancel: onCancel)
        }
    }

    /// The largest of 4, 3, 2 columns at which the widest label stays on one line: `ViewThatFits` takes the first grid
    /// whose one-line ideal width fits the column (each label is `fixedSize` and padded), so the choice follows the
    /// measured text at the current type size. A cell is at least 44 and grows with its text; the gap stays 6.
    private var slotGrid: some View {
        ViewThatFits(in: .horizontal) {
            slotRows(columns: 4)
            slotRows(columns: 3)
            slotRows(columns: 2)
        }
        .padding(.bottom, 16)
    }

    private func slotRows(columns: Int) -> some View {
        let rows = stride(from: 0, to: ctx.slots.count, by: columns).map { Array(ctx.slots[$0..<min($0 + columns, ctx.slots.count)]) }
        return VStack(spacing: 6) {
            ForEach(rows.indices, id: \.self) { r in
                HStack(spacing: 6) {
                    ForEach(rows[r], id: \.self) { slot in slotCell(slot) }
                    // A short last row keeps its columns: the grid is equal tracks, not a stretched row.
                    ForEach(0..<(columns - rows[r].count), id: \.self) { _ in Color.clear.frame(maxWidth: .infinity, minHeight: 0) }
                }
            }
        }
    }

    private func slotCell(_ slot: Date) -> some View {
        let on = slot == ui.slot
        let shape = RoundedRectangle(cornerRadius: 12)
        return Button { onSelect(slot) } label: {
            Text(changeClock(slot, zone: ctx.zone))
                .font(F.manrope(15, .bold)).monospacedDigit()
                .foregroundColor(on ? .liqElevated : .liqFg)
                .lineLimit(1).fixedSize(horizontal: true, vertical: false)
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(shape.fill(on ? Color.liqPurple : Color.liqElevated))
                .overlay { if !on { shape.strokeBorder(Color.liqBorder, lineWidth: 1) } }
        }
        .buttonStyle(PressScale())
        .fitTapArea()
        .fitAnchor(ifGiven: slot == ctx.slots.last ? "change:last-row" : nil)
        .disabled(ui.sending)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
