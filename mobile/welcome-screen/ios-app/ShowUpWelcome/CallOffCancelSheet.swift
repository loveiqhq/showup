// CallOffCancelSheet.swift
// ShowUp · G and H, the short confirm before Cancel my date on the declined call-off card (SHOWUP-215), from
// `CallOffCancelSheet` in `screen-call-off-reference.jsx`. Android's `CallOffCancelSheet.kt`.
//
// ONE `ModalShell` bottom sheet over the chat. H is G with Date 06's `EndErrorBox` above the buttons: the sheet grows upward, so
// the buttons keep their order, size and label. `Keep my date` or the scrim closes it (the requester stays: card I); `Cancel my
// date` is Date 07's cancel with entry `calloff_card`, and both are inert while it runs. No new message: the other person sees the
// requester's "I can't make it today" message on "had to cancel".

import SwiftUI

/// The sheet's content, padding `14 22 24`, gap 14: the title (Lora 700 26 / 1.15, -0.01em, 4 above, the italic run washed), the
/// line (14.5 / 1.55 muted), the amber box (pad 14 16, radius 14, `calendar` 17 / 2.3, 13 / 600 / 1.5), H's error box, `Keep my date`
/// (sunset, h 54, the violet glow), the quiet red `Cancel my date` link (min 44, underlined) and the warning (12 / 700 / 1.4, red,
/// centred, pad 0 8).
struct CallOffCancelSheet: View {
    let name: String
    /// The cancel is on its way: both buttons are inert.
    var cancelling = false
    /// H: the last cancel did not land.
    var failed = false
    let onKeep: () -> Void
    let onConfirm: () -> Void

    var body: some View {
        let title = CallOffCopy.confirmTitleLead + CallOffCopy.confirmTitleItalic
        ModalShell(label: title, onDismiss: { _ in onKeep() },
                   contentPadding: EdgeInsets(top: 14, leading: 22, bottom: 24, trailing: 22)) {
            VStack(alignment: .leading, spacing: 14) {
                WashHeadline(parts: [(CallOffCopy.confirmTitleLead, false), (CallOffCopy.confirmTitleItalic, true)],
                             fontSize: 26, lineHeightMultiple: 1.15, trackingEm: -0.01, cssLineBox: true, heading: true)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
                PrettyText(CallOffCopy.confirmBody(name), font: chatFont(PS.manropeRegular, 14.5, .regular),
                           lineHeight: 14.5 * 1.55, color: .liqMuted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                countsBox
                if failed { EndErrorBox(text: CallOffCopy.cancelFailed) }
                SheetPrimaryButton(label: CallOffCopy.keepMyDate, waiting: cancelling, anchor: FitAnchorID.callOffSheetKeep,
                                   minHeight: 54, glow: shadowViolet, action: onKeep)
                confirm
                PrettyText(CallOffCopy.confirmWarning(name), font: chatFont(PS.manropeBold, 12, .bold), lineHeight: 12 * 1.4,
                           color: .liqCancelRed, centered: true)
                    .padding(.horizontal, 8)
                    .frame(maxWidth: .infinity)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .fitModal()
    }

    /// `Counts as one of your last 5 dates, not confirmed.`: amber at .09, its hairline at .28, `calendar` 17 / 2.3, 13 / 600.
    private var countsBox: some View {
        let shape = RoundedRectangle(cornerRadius: 14)
        return HStack(alignment: .top, spacing: 11) {
            BrandIconView(icon: .calendar, size: 17, stroke: 2.3, tint: .liqAmberIcon)
                .padding(.top, 1)
                .accessibilityHidden(true)
            PrettyText(CallOffCopy.confirmCounts, font: chatFont(PS.manropeSemi, 13, .semibold), lineHeight: 13 * 1.5,
                       color: .liqAmberTitle)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        // Pad 14 16, plus the 1 pt border, which CSS counts in the box.
        .padding(EdgeInsets(top: 15, leading: 17, bottom: 15, trailing: 17))
        .frame(maxWidth: .infinity)
        .background(shape.fill(Color.liqAmberWash))
        .overlay(shape.strokeBorder(Color.liqAmberBorder.opacity(0.28), lineWidth: 1))
    }

    /// `Cancel my date`: min 44, 14.5 / 600 in the red, underlined; inert while the cancel is in flight.
    private var confirm: some View {
        Button(action: onConfirm) {
            Text(CallOffCopy.confirmCancel).font(F.manrope(14.5, .semibold)).foregroundColor(.liqCancelRed)
                .underline(true, color: .liqCancelRed)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 44)
                .opacity(cancelling ? 0.6 : 1)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressScale())
        .fitTapArea()
        .fitAnchor(FitAnchorID.callOffSheetConfirm)
        .disabled(cancelling)
    }
}
