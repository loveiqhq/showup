// CancelSamples.swift
// ShowUp · SHOWUP-214's frames A to H drawn still, with nothing wired: the Cancel my date sheet in its states (A to E) and
// the outcomes F (you cancelled), G and H (what the other person sees). One copy for the previews (`CancelPreviews`),
// the debug States page and the evidence harness. Android's `CancelSamples.kt`.
//
// The values are the kit's (`screen-cancel-my-date-reference.jsx`): Leonie, 19:00 at Cafe Krone on the Date screen's sample
// day (3 Nov 2026). The sheet's clock is 15:55 while the chat is locked (A, B), 17:42 with it open (C, E) and 25 minutes
// before the meet time, past Date 05's cutoff, for D.

import SwiftUI

enum CancelSamples {
    static let zone = DateSamples.zone
    private static let name = DateSamples.date.match.name

    /// D: twenty minutes past Date 05's cutoff (meet minus 0:45), the chat open.
    static let closedNow = DateSamples.meet.addingTimeInterval(-25 * 60)

    /// B and E type this one (68 units, so E's Cancel my date is enabled); G and H quote the long one below.
    static let typedNote = "I'm so sorry — my daughter got sick and I need to stay home tonight."

    /// G and H's quote: Esma's reference sample, 113 units.
    static let note = "I'm so sorry — my daughter got sick and I need to stay home tonight. I was really looking forward to meeting you."

    /// The date, no I'm here of this person's yet, the cancel link on, and Date 05's block.
    private static func date(chatOpen: Bool) -> ActiveDate {
        var d = ChangeSamples.date
        d.coordinateOpen = chatOpen
        d.chatTutorialSeen = true
        d.endsEnabled = true
        return ImHereSamples.here(d, ImHereState.none)
    }

    private static func ui(now: Date, chatOpen: Bool, note: String = "", failed: Bool = false) -> CancelUi {
        var u = CancelUi()
        u.open = true
        u.note = note
        u.failed = failed
        u.date = date(chatOpen: chatOpen)
        u.now = now
        return u
    }

    private static func dateScreen(_ date: ActiveDate, now: Date) -> some View {
        DateScreen(ui: DateUi(date: date, now: now, loading: false), zone: zone,
                   imHereBar: { ImHereSamples.bar(now: now, date: date) },
                   statusBar: { ImHereSamples.statusBar() })
    }

    /// `scrollToEnd` is the evidence harness's: the sheet is taller than the 375 x 667 frame, and its message, choices and
    /// error sit below the fold.
    private static func sheet(_ ui: CancelUi, scrollToEnd: Bool) -> some View {
        DateEndOver(visible: true, name: name, zone: zone, ui: DateEndUi(), actions: EndActions(), cancelUi: ui,
                    cancelActions: CancelActions()) {
            dateScreen(ui.date ?? date(chatOpen: ui.chatOpen), now: ui.now)
        }
        .environment(\.sheetScrollsToEnd, scrollToEnd)
    }

    /// The outcome the other person's cancel leaves: with the message, and H with this person's I'm here already.
    static func partnerOutcome(youWereHere: Bool) -> EndedOutcome {
        EndedOutcome(dateId: "sample-date", name: name, endedByYou: false, reason: .cancelled, cancelMessage: note,
                     youWereHere: youWereHere)
    }

    /// Frame `id` ("A" to "H"). `scrollToEnd` drives the sheet's scroll to its end (A to E) and the outcome's (F to H).
    @ViewBuilder
    static func frame(_ id: String, scrollToEnd: Bool = false) -> some View {
        switch id {
        case "A": sheet(ui(now: DateSamples.aNow, chatOpen: false), scrollToEnd: scrollToEnd)
        case "B": sheet(ui(now: DateSamples.aNow, chatOpen: false, note: typedNote), scrollToEnd: scrollToEnd)
        case "C": sheet(ui(now: DateSamples.bNow, chatOpen: true), scrollToEnd: scrollToEnd)
        case "D": sheet(ui(now: closedNow, chatOpen: true), scrollToEnd: scrollToEnd)
        case "E": sheet(ui(now: DateSamples.bNow, chatOpen: true, note: typedNote, failed: true), scrollToEnd: scrollToEnd)
        case "F":
            CancelledByYouScreen(outcome: EndedOutcome(dateId: "sample-date", name: name, endedByYou: true,
                                                       reason: .cancelled))
                .environment(\.proofOutcomeScrollsToEnd, scrollToEnd)
        case "G":
            PartnerCancelledScreen(outcome: partnerOutcome(youWereHere: false))
                .environment(\.proofOutcomeScrollsToEnd, scrollToEnd)
        case "H":
            PartnerCancelledScreen(outcome: partnerOutcome(youWereHere: true))
                .environment(\.proofOutcomeScrollsToEnd, scrollToEnd)
        default: Text("Unknown cancel frame \(id)")
        }
    }

    /// The ticket's frame letters, in order.
    static let letters = ["A", "B", "C", "D", "E", "F", "G", "H"]
}
