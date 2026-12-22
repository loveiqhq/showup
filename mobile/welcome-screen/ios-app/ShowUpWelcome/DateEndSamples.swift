// DateEndSamples.swift
// ShowUp · SHOWUP-213's frames A to L drawn still, with nothing wired -- the date status bar's locked End date, the wrap
// sheet's menu and steps, the report sheet, Date 03's `Tap I'm here first`, and the failed end. One copy for the previews
// (`DateEndPreviews`), the debug States page and the evidence harness, as `ChangeSamples` is for 196. Android's
// `DateEndSamples.kt`.
//
// The values are the kit's (`screen-end-report-reference.jsx`): Leonie, 19:00 at Cafe Krone on the Date screen's sample
// day (3 Nov 2026, 19:00 Berlin = 18:00Z). The clocks are the kit's: 18:56 for A and K (inside I'm here's window, before
// the meet time), 19:04 for the rest, and 19:14 (past meet + 10) for F, G and H.

import SwiftUI

enum DateEndSamples {
    static let zone = DateSamples.zone
    private static let name = DateSamples.date.match.name

    /// 18:56: A and K, the bar's window open and the meet time not yet reached.
    static let beforeNow = DateSamples.meet.addingTimeInterval(-4 * 60)

    /// 19:04: B to E, I, J and L, past the meet time and before meet + 10.
    static let afterNow = DateSamples.meet.addingTimeInterval(4 * 60)

    /// 19:14: past meet + 10, where F's end button is live.
    static let pastNow = DateSamples.meet.addingTimeInterval(14 * 60)

    /// The date these frames draw: the chat open, the end routes on, `checkedIn` this person's own I'm here, `met` a scan on top.
    private static func date(checkedIn: Bool = true, met: Bool = false) -> ActiveDate {
        var d = DateSamples.date
        d.coordinateOpen = true
        d.chatTutorialSeen = true
        d.endsEnabled = true
        let state: ImHereState = !checkedIn ? ImHereState.none : (met ? .both : .you)
        return ImHereSamples.here(d, state, met: met)
    }

    private static func ui(_ step: EndStep, route: EndRoute = .wrap, now: Date = afterNow, failed: Bool = false,
                           checkedIn: Bool = true, met: Bool = false) -> DateEndUi {
        var u = DateEndUi()
        u.route = route
        u.step = step
        u.date = date(checkedIn: checkedIn, met: met)
        u.now = now
        u.failed = failed
        u.checkedIn = checkedIn
        return u
    }

    /// The date status bar: K, or M once met for a fact, with End date locked before the meet time.
    private static func bar(met: Bool, now: Date) -> AnyView {
        let from = pastMeet(DateSamples.meet, now) ? nil : imHereClock(DateSamples.meet, zone: zone)
        if met { return AnyView(DateStatusBar(name: name, onEnd: {}, endFrom: from)) }
        return AnyView(DateStatusBar(name: name, onEnd: {}, onPartnerHere: {}, endFrom: from))
    }

    /// The Date screen the sheet is drawn over: Date 03's status bar once this person is here, its I'm here bar before.
    private static func dateScreen(checkedIn: Bool = true, met: Bool = false, now: Date = afterNow) -> some View {
        DateScreen(ui: DateUi(date: date(checkedIn: checkedIn, met: met), now: now, loading: false), zone: zone,
                   imHereBar: { ImHereSamples.bar(now: now) },
                   statusBar: { bar(met: met, now: now) })
    }

    /// `scrollToEnd` is the evidence harness's: a sheet taller than the 375 x 667 frame scrolls inside its shell, and the
    /// picture is taken at the end of that scroll where what tells the frame apart (E, F and L's buttons) sits.
    private static func sheet(_ ui: DateEndUi, scrollToEnd: Bool) -> some View {
        DateEndOver(visible: true, name: name, zone: zone, ui: ui, actions: EndActions()) {
            dateScreen(checkedIn: ui.checkedIn, met: ui.met, now: ui.now)
        }
        .environment(\.sheetScrollsToEnd, scrollToEnd)
    }

    /// Frame `id` ("A" to "L"), drawn as the ticket's kit props draw it.
    @ViewBuilder
    static func frame(_ id: String, scrollToEnd: Bool = false) -> some View {
        switch id {
        // A: your own I'm here, the window open at 18:56, End date locked in K's stacked bar.
        case "A": dateScreen(checkedIn: true, met: false, now: beforeNow)
        case "B": sheet(ui(.menu), scrollToEnd: scrollToEnd)
        case "C": sheet(ui(.met), scrollToEnd: scrollToEnd)
        // D: met for a fact, End date opens straight on C with Cancel closing it.
        case "D": sheet(ui(.met, met: true), scrollToEnd: scrollToEnd)
        case "E": sheet(ui(.guide), scrollToEnd: scrollToEnd)
        case "F": sheet(ui(.guide, now: pastNow), scrollToEnd: scrollToEnd)
        case "G": sheet(ui(.noShow, now: pastNow), scrollToEnd: scrollToEnd)
        case "H": sheet(ui(.noShow, now: pastNow, failed: true), scrollToEnd: scrollToEnd)
        case "I": sheet(ui(.menu, route: .report), scrollToEnd: scrollToEnd)
        case "J": sheet(ui(.menu, route: .report, met: true), scrollToEnd: scrollToEnd)
        // K is Date 03's sheet, Report before your own I'm here (18:56: inside the window).
        case "K": sheet(ui(.first, route: .report, now: beforeNow, checkedIn: false), scrollToEnd: scrollToEnd)
        case "L": sheet(ui(.uncomfortable, route: .report), scrollToEnd: scrollToEnd)
        default: Text("Unknown end frame \(id)")
        }
    }

    /// The ticket's frame letters, in order.
    static let letters = ["A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L"]

    /// The frames the evidence shoots: K is Date 03's, so the ticket's 33 images are these 11 at three sizes.
    static let evidenceLetters = letters.filter { $0 != "K" }
}
