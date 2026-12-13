// DateUpdateSamples.swift
// ShowUp · the Date 01 update's frames A, B, G, J, H, I and D as the spec sheet's kit props draw them (SHOWUP-212)
//
// The Swift twin of `date/DateUpdateSamples.kt`: one source for the States page's picture fallback, the fit sweep and the
// evidence harness, so the three never show different frames. The States rows open LIVE on `DevDateDemo`; these are what
// the gallery draws if one is opened there. Nothing here is wired: every tap does nothing.

import SwiftUI

enum DateUpdateSamples {
    static let letters = ["A", "B", "G", "J", "H", "I", "D-end"]

    /// The question the sheet shows first on every frame, as a real date's deck would hold one.
    private static let question: String? = MatchMateSamples.all.first { $0.id == "ib_017" }?.text

    private static let meet = DateSamples.meet
    /// 15:55 (the chat locked), 17:42 and 18:56 (the I'm here window open).
    private static let at1555 = DateSamples.aNow
    private static let at1742 = DateSamples.bNow
    private static let at1856 = DateSamples.meet.addingTimeInterval(-4 * 60)

    private static func base() -> ActiveDate {
        var d = DateSamples.date
        d.endsEnabled = true
        return d
    }

    private static func chatOpen() -> ActiveDate {
        var d = base()
        d.coordinateOpen = true
        d.chatTutorialSeen = true
        return d
    }

    private static func locked() -> ActiveDate {
        var d = base()
        d.changeAllowed = true
        return d
    }

    /// H: your own 19:30 waiting at 15:55; the pill stays, the link is gone for good.
    private static func mine() -> ActiveDate {
        var d = ChangeSamples.date
        d.endsEnabled = true
        d.changeAllowed = true
        d.cancelLinkGone = .suggestedTime
        d.change?.pending = [ChangeSamples.mineTime]
        return d
    }

    /// J: Leonie asked at 17:39 to call the date off together; no answer by the meet time counts as her cancel.
    private static func callingOff() -> ActiveDate {
        var d = chatOpen()
        d.callOff = CallOff(sentAt: meet.addingTimeInterval(-81 * 60), deadline: meet)
        return d
    }

    private static func cantMakeIt() -> ActiveDate {
        var d = chatOpen()
        d.cancelLinkGone = .cantMakeIt
        return d
    }

    private static func hereYou() -> ActiveDate { ImHereSamples.here(chatOpen(), .you) }

    private static func screen(_ date: ActiveDate, now: Date, here: Bool = false) -> some View {
        DateScreen(ui: DateUi(date: date, now: now, loading: false), zone: DateSamples.zone, showReport: true,
                   imHereBar: { ImHereSamples.bar(now: now, date: date) },
                   statusBar: { here ? ImHereSamples.statusBar() : AnyView(EmptyView()) },
                   // Match Mate's card in its slot, on the question the sheet shows (ib_017).
                   matchMate: { matchMateSlot(question: question, onNext: {}) })
    }

    /// Frame `id`, a letter of `letters`; `A-pill` is A scrolled until the line and the Change meet time pill clear the
    /// pinned bar (the evidence's `A-pill-visible`). D-end is A: the caller scrolls it to the end
    /// (`\.dateScrollsToEnd`), as the host does for the live frame.
    @ViewBuilder
    static func frame(_ id: String) -> some View {
        switch id {
        case "A", "D-end": screen(locked(), now: at1555)
        case "A-pill": screen(locked(), now: at1555).environment(\.dateScrollsToCoordinate, true)
        case "B": screen(chatOpen(), now: at1856)
        case "G": screen(hereYou(), now: at1856, here: true)
        case "J": screen(callingOff(), now: at1742)
        case "H": screen(mine(), now: at1555)
        case "I": screen(cantMakeIt(), now: at1742)
        // Loud, never a quiet fallback: a row with no frame must be seen.
        default:
            Text("Unknown state \(id) (Date update)")
                .font(F.manrope(15, .bold))
                .foregroundColor(.liqDanger)
        }
    }
}
