// ImHereSamples.swift
// ShowUp · I'm here's sample values and still frames (SHOWUP-211, Date 03), for the previews, the other stories'
// samples that draw the Date screen's footer, and later the States page and the evidence. Android's `ImHereSamples.kt`.
//
// The values are the kit's: Leonie at Cafe Krone, the window 18:50–19:30 around the Date screen's sample 19:00
// (`DateSamples`), a code shaped like the server's. Nothing here is wired: every tap does nothing.

import SwiftUI

enum ImHereSamples {
    static let name = DateSamples.date.match.name
    static let place = DateSamples.date.place?.name ?? ""
    static let zone = DateSamples.zone

    /// A code shaped like the server's (71 characters of base64url), for H, I and L drawn still.
    static let token = "AQ5kZW1vLWRhdGUtMDAwMDAxdXNlci0wMDAwMDF4eHh4eHh4eHgAAAGVk1Oq8Kq4yN2Ze0Q"

    /// Q's question: the first of Date 10's sample list.
    static let question: String? = MatchMateSamples.all.first?.text

    /// `date` with this person's I'm here at `state`: `both` also has the other person's, two minutes before the meet
    /// time; the window from the date's own meet time.
    static func here(_ date: ActiveDate, _ state: ImHereState, met: Bool = false) -> ActiveDate {
        var shown = date
        var block = ImHere.initial(date.meetAt)
        block.state = state
        block.met = met
        if state == .both {
            block.partnerHere = true
            block.partnerHereAt = date.meetAt.addingTimeInterval(-120)
        }
        shown.imHere = block
        return shown
    }

    /// The one state as a sheet or the scanner draws it, over a date whose window is open.
    static func ui(_ popup: ImHerePopup?, state: ImHereState = ImHereState.none, code: QrCode = .ready(token),
                   partnerHere: Bool = false, busy: Bool = false) -> ImHereUi {
        var ui = ImHereUi()
        ui.state = state
        ui.window = .open
        ui.opensAt = opensAt(DateSamples.meet)
        ui.closesAt = closesAt(DateSamples.meet)
        ui.partnerHere = partnerHere
        ui.popup = popup
        ui.code = code
        ui.busy = busy
        return ui
    }

    /// The I'm here bar as the Date screen's footer draws it at `now`: B before meet − 10, A inside, C after meet + 30.
    static func bar(now: Date, date: ActiveDate = DateSamples.date) -> AnyView {
        AnyView(ImHereBar(name: date.match.name, window: windowAt(opensAt(date.meetAt), closesAt(date.meetAt), now),
                          opens: imHereClock(opensAt(date.meetAt), zone: zone),
                          closes: imHereClock(closesAt(date.meetAt), zone: zone),
                          onTap: {}, onScan: {}))
    }

    /// The date status bar: K (`{name} is here` over End date), or M with `waiting` false.
    static func statusBar(waiting: Bool = true) -> AnyView {
        if waiting { return AnyView(DateStatusBar(name: name, onEnd: {}, onPartnerHere: {})) }
        return AnyView(DateStatusBar(name: name, onEnd: {}))
    }

    /// `screen` with `ui`'s sheet or the scanner (with no camera) over it.
    static func over<Screen: View>(_ ui: ImHereUi, question: String? = ImHereSamples.question,
                                   @ViewBuilder screen: @escaping () -> Screen) -> some View {
        ImHereOver(ui: ui, name: name, place: place, question: question, actions: ImHereActions(),
                   scanner: { ImHereScanner(name: name, error: ui.popup == .scanFailed, onCancel: {}, onRetry: {}) },
                   content: screen)
    }
}

#Preview("I'm here · H over K · 320") {
    ImHereSamples.over(ImHereSamples.ui(.qrFirst, state: .you)) {
        VStack {
            Spacer()
            ImHereSamples.statusBar()
        }
        .background(Color.liqCream)
    }
    .frame(width: 320, height: 686)
}

#Preview("I'm here · E · 430") {
    ImHereSamples.over(ImHereSamples.ui(.noFix)) {
        VStack {
            Spacer()
            ImHereSamples.bar(now: DateSamples.meet.addingTimeInterval(-4 * 60))
        }
        .background(Color.liqCream)
    }
    .frame(width: 430, height: 932)
}

#Preview("I'm here · G, Leonie here · 320") {
    ImHereSamples.over(ImHereSamples.ui(.tooFar, partnerHere: true)) { Color.liqCream }
        .frame(width: 320, height: 686)
}

#Preview("I'm here · O over the screen · 430") {
    ImHereSamples.over(ImHereSamples.ui(.scanner, partnerHere: true)) { Color.liqCream }
        .frame(width: 430, height: 932)
}

#Preview("I'm here · J busy · 320") {
    ImHereSamples.over(ImHereSamples.ui(.partnerGuard, state: .you, busy: true)) { Color.liqCream }
        .frame(width: 320, height: 686)
}

#Preview("I'm here · Q · 430") {
    ImHereSamples.over(ImHereSamples.ui(.bothHere, state: .both)) { Color.liqCream }
        .frame(width: 430, height: 932)
}

#Preview("I'm here · Q, no list · 320") {
    ImHereSamples.over(ImHereSamples.ui(.bothHere, state: .both), question: nil) { Color.liqCream }
        .frame(width: 320, height: 686)
}

#Preview("I'm here · I loading · 320") {
    ImHereSamples.over(ImHereSamples.ui(.qrFallback, code: .loading)) { Color.liqCream }
        .frame(width: 320, height: 686)
}

#Preview("I'm here · Tap I'm here first · 430") {
    ZStack {
        Color.liqCream
        ImHereFirstSheet(canTap: true, opens: "18:50", onImHere: {}, onNotNow: {})
    }
    .frame(width: 430, height: 932)
}
