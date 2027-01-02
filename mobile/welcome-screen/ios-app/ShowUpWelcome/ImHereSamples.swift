// ImHereSamples.swift
// ShowUp · I'm here's sample values and still frames (SHOWUP-211, Date 03): for the previews, the other stories' samples
// that draw the Date screen's footer, and the frames A to Q (`frame`) that the debug States page, the fit sweep and the
// evidence all draw -- one copy, as `DateEndSamples` is for 197. Android's `ImHereSamples.kt`, frame for frame. The unit
// tests keep their own values, so a sample edited for a picture never changes what a test asserts.
//
// The values are the kit's: Leonie at Cafe Krone, the window 18:50–19:30 around the Date screen's sample 19:00
// (`DateSamples`), a code shaped like the server's. Nothing here is wired: every tap does nothing (a dev frame's
// close leaves it).

import SwiftUI

enum ImHereSamples {
    static let name = DateSamples.date.match.name
    static let place = DateSamples.date.place?.name ?? ""
    static let zone = DateSamples.zone

    /// A code shaped like the server's (71 characters of base64url), for H, I and L drawn still.
    static let token = "AQ5kZW1vLWRhdGUtMDAwMDAxdXNlci0wMDAwMDF4eHh4eHh4eHgAAAGVk1Oq8Kq4yN2Ze0Q"

    /// Q's question: the first of Date 10's sample list.
    static let question: String? = MatchMateSamples.all.first?.text

    /// `date` with this person's I'm here at `state`; the other person's at `partnerAt` (`both` has one two minutes
    /// before the meet time when none is given); the window from the date's own meet time.
    static func here(_ date: ActiveDate, _ state: ImHereState, met: Bool = false, partnerAt: Date? = nil) -> ActiveDate {
        var shown = date
        var block = ImHere.initial(date.meetAt)
        block.state = state
        block.met = met
        if let partner = partnerAt ?? (state == .both ? date.meetAt.addingTimeInterval(-120) : nil) {
            block.partnerHere = true
            block.partnerHereAt = partner
        }
        shown.imHere = block
        return shown
    }

    /// 18:56, inside the window: the sheet's clock on every frame from A.
    static let openNow = DateSamples.meet.addingTimeInterval(-4 * 60)

    /// 19:31, the window closed (C).
    static let closedNow = closesAt(DateSamples.meet).addingTimeInterval(60)

    /// When Leonie's I'm here was stored: 18:52 (N's `is here · 18:52`).
    static let partnerAt = DateSamples.meet.addingTimeInterval(-8 * 60)

    /// Addendum 1 frame B (216B): 19:34, Leonie here at 18:58. Its own pair, so the other variants keep 19:31 and 18:52;
    /// `DevDateDemo`'s live 216B uses the same two offsets.
    static let addendumClosedNow = DateSamples.meet.addingTimeInterval(34 * 60)
    static let addendumPartnerAt = DateSamples.meet.addingTimeInterval(-2 * 60)

    /// `18:50`, the window's opening as the bar prints it.
    static let opens = imHereClock(opensAt(DateSamples.meet), zone: DateSamples.zone)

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
                          onTap: {}, onShowCode: {}, onScan: {}))
    }

    /// The date status bar: K (`{name} is here` over End date), or M with `waiting` false.
    static func statusBar(waiting: Bool = true) -> AnyView {
        if waiting { return AnyView(DateStatusBar(name: name, onEnd: {}, onPartnerHere: {})) }
        return AnyView(DateStatusBar(name: name, onEnd: {}))
    }

    /// `screen` with `ui`'s sheet or the scanner (with no camera) over it; `actions` the frame's (a dev frame's leave its
    /// close).
    static func over<Screen: View>(_ ui: ImHereUi, question: String? = ImHereSamples.question,
                                   actions: ImHereActions = ImHereActions(),
                                   @ViewBuilder screen: @escaping () -> Screen) -> some View {
        ImHereOver(ui: ui, name: name, place: place, question: question, actions: actions,
                   scanner: {
                       ImHereScanner(name: name, error: ui.popup == .scanFailed, onCancel: actions.onClose, onRetry: {})
                   },
                   content: screen)
    }

    // MARK: - the ticket's frames A to Q (Task 7)

    /// The ticket's frame letters, in order: its table A to Q.
    static let letters = ["A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M", "N", "O", "P", "Q"]

    /// What the dev frames add beside A to Q: `Tap I’m here first` inside the window and before it (built here, shown only
    /// in the dev frames until Date 06 wires it to Report, R15), and the date location gate -- not this ticket's (Search
    /// 04 / Profile 12, `context="date"`), but what stands before every frame here when location is off, so it keeps the
    /// States row and the fit sweep 195 G gave it.
    static let extras = ["first", "first-closed", "gate"]

    /// States the app draws between the table's frames, for the fit sweep (no States row: they are not the ticket's): G
    /// once Leonie is here, H while the code loads, J while Yes is on its way, K with the end routes off, N once this
    /// person is here too, Q with no list.
    static let variants = ["G-partner", "H-loading", "J-busy", "K-no-end", "N-you-here", "Q-no-list", "approx",
                           "approx-partner", "N-closed", "code-closed"]

    /// The date every frame draws: the kit's `coordOpen` (the chat open, its tutorial seen), the end routes on, at the
    /// viewer's `state`; `partnerAt` Leonie's I'm here.
    private static func frameDate(_ state: ImHereState = ImHereState.none, met: Bool = false, partnerAt: Date? = nil,
                                  ends: Bool = true) -> ActiveDate {
        var d = DateSamples.date
        d.coordinateOpen = true
        d.chatTutorialSeen = true
        d.endsEnabled = ends
        return here(d, state, met: met, partnerAt: partnerAt)
    }

    /// The Date screen at `now` as the host draws it: A, B or C until the viewer's own I'm here, then K or M (End date
    /// only, so nothing with the end routes off). `cleared` is a card N this phone already cleared: the kit's frames
    /// with no `coordUnread` draw none.
    private static func screen(_ date: ActiveDate, now: Date, cleared: Bool = false) -> some View {
        var ui = DateUi(date: date, now: now, loading: false)
        ui.arrivalSeenAt = cleared ? date.imHere.partnerHereAt : nil
        return DateScreen(ui: ui, zone: zone, showReport: date.endsEnabled,
                          imHereBar: { bar(now: now, date: date) },
                          statusBar: { status(date) })
    }

    /// K (`{name} is here` while Leonie is not confirmed) or M, End date only while the end routes are on.
    private static func status(_ date: ActiveDate) -> AnyView {
        let waiting = partnerButtonShown(date)
        if waiting && date.endsEnabled { return AnyView(DateStatusBar(name: name, onEnd: {}, onPartnerHere: {})) }
        if waiting { return AnyView(DateStatusBar(name: name, onEnd: nil, onPartnerHere: {})) }
        if date.endsEnabled { return AnyView(DateStatusBar(name: name, onEnd: {})) }
        return AnyView(EmptyView())
    }

    /// `Tap I’m here first` over the Date screen, blurred as a `ModalShell` blurs what is under it.
    private static func first(window: ImHereWindow, now: Date, leave: @escaping () -> Void) -> some View {
        ZStack {
            screen(frameDate(), now: now).blur(radius: modalShellBlur)
            ImHereFirstSheet(window: window, opens: opens, onImHere: {}, onNotNow: leave)
        }
    }

    /// The date location gate over the Date screen, denied, on the sheet's clock: what location off shows instead.
    private static func gate() -> some View {
        ProfileLocationView(state: .denied, context: .date(LocationDateContext(
            name: name, meetDay: DateSamples.date.meetDay, meetAt: DateSamples.date.meetAt, place: place, photoUrl: nil,
            now: openNow, zone: zone, onTab: { _ in })))
    }

    /// Addendum 1 frame C: the real location step asking, with its four rows (the fourth keeps Precise on). Every tap
    /// leaves the frame; the screen is the shipped `ProfileLocationView`, not a copy.
    static func locationStep(leave: @escaping () -> Void = {}) -> some View {
        ProfileLocationView(state: .ask, onAllow: leave, onOpenSettings: leave, onNotNow: leave)
    }

    /// Frame `id` -- a letter of `letters`, an `extras` or a `variants` name -- drawn as the ticket's kit props draw it
    /// (`ScreenMatchCoord`): A to C and N the bar at 18:56, 17:42 or 19:31; K and the sheets from it (H, J, L) after
    /// this person's own I'm here; M and Q both here; D to G, I, O and P over A; O and P with Leonie here. `leave` is what
    /// a close does in the dev frames.
    @ViewBuilder
    static func frame(_ id: String, leave: @escaping () -> Void = {}) -> some View {
        let acts = ImHereActions(onClose: leave, onNotYet: leave)
        let none = frameDate()
        let you = frameDate(.you)
        let both = frameDate(.both, met: true, partnerAt: partnerAt)
        let partner = frameDate(partnerAt: partnerAt)
        switch id {
        // A · B · C, the bar in the footer slot.
        case "A": screen(none, now: openNow)
        case "B": screen(none, now: DateSamples.bNow)
        case "C": screen(none, now: closedNow)
        // D to G and I, over A: the tap's check and its three ways of storing nothing, and the code instead.
        case "D": over(ui(.locating), actions: acts) { screen(none, now: openNow) }
        case "E": over(ui(.noFix), actions: acts) { screen(none, now: openNow) }
        case "F": over(ui(.notSaved), actions: acts) { screen(none, now: openNow) }
        case "G": over(ui(.tooFar), actions: acts) { screen(none, now: openNow) }
        case "G-partner": over(ui(.tooFar, partnerHere: true), actions: acts) { screen(partner, now: openNow) }
        case "I": over(ui(.qrFallback), actions: acts) { screen(none, now: openNow) }
        // Addendum 1: frame A (Precise location is off) over the bar, and with Leonie here (Scan replaces Show your code).
        case "approx": over(ui(.approx), actions: acts) { screen(none, now: openNow) }
        case "approx-partner": over(ui(.approx, partnerHere: true), actions: acts) { screen(partner, now: openNow) }
        // H, J, L over K: your own I'm here stored, Leonie not confirmed.
        case "H": over(ui(.qrFirst, state: .you), actions: acts) { screen(you, now: openNow) }
        case "H-loading": over(ui(.qrFirst, state: .you, code: .loading), actions: acts) { screen(you, now: openNow) }
        case "J": over(ui(.partnerGuard, state: .you), actions: acts) { screen(you, now: openNow) }
        case "J-busy": over(ui(.partnerGuard, state: .you, busy: true), actions: acts) { screen(you, now: openNow) }
        case "L": over(ui(.qrArrived, state: .you), actions: acts) { screen(you, now: openNow) }
        // K and M, the date status bar.
        case "K": screen(you, now: openNow)
        case "K-no-end": screen(frameDate(.you, ends: false), now: openNow)
        case "M": screen(both, now: openNow, cleared: true)
        // N: Leonie's I'm here, hoisted under the hero, while this person is not here yet -- and once they are.
        case "N": screen(partner, now: openNow)
        case "N-you-here": screen(frameDate(.both, partnerAt: partnerAt), now: openNow)
        // Addendum 1 frame B: the same card after meet + 30, no I'm here.
        case "N-closed": screen(frameDate(partnerAt: addendumPartnerAt), now: addendumClosedNow)
        // Addendum 2: `Show my code` over C.
        case "code-closed": over(ui(.qrClosed), actions: acts) { screen(none, now: addendumClosedNow) }
        // O and P, the scanner, full screen.
        case "O": over(ui(.scanner, partnerHere: true), actions: acts) { screen(partner, now: openNow, cleared: true) }
        case "P": over(ui(.scanFailed, partnerHere: true), actions: acts) { screen(partner, now: openNow, cleared: true) }
        // Q over M.
        case "Q": over(ui(.bothHere, state: .both, partnerHere: true), actions: acts) { screen(both, now: openNow, cleared: true) }
        case "Q-no-list":
            over(ui(.bothHere, state: .both, partnerHere: true), question: nil, actions: acts) {
                screen(both, now: openNow, cleared: true)
            }
        // The dev frames' extras.
        case "first": first(window: .open, now: openNow, leave: leave)
        case "first-closed": first(window: .before, now: DateSamples.bNow, leave: leave)
        case "gate": gate()
        // Loud, never a quiet fallback: a row with no frame must be seen.
        default:
            Text("Unknown state \(id) (I'm here)")
                .font(F.manrope(15, .bold))
                .foregroundColor(.liqDanger)
        }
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
        ImHereFirstSheet(window: .open, opens: "18:50", onImHere: {}, onNotNow: {})
    }
    .frame(width: 430, height: 932)
}

// SHOWUP-216: the approximate-location sheet with each second button, the closed card, and the four-row step, at the
// smallest and the largest phone.
#Preview("I'm here · approx, Show your code · 320") {
    ImHereSamples.frame("approx").frame(width: 320, height: 568)
}

#Preview("I'm here · approx, Show your code · 430") {
    ImHereSamples.frame("approx").frame(width: 430, height: 932)
}

#Preview("I'm here · approx, Scan · 320") {
    ImHereSamples.frame("approx-partner").frame(width: 320, height: 568)
}

#Preview("I'm here · approx, Scan · 430") {
    ImHereSamples.frame("approx-partner").frame(width: 430, height: 932)
}

#Preview("I'm here · closed card · 320") {
    ImHereSamples.frame("N-closed").frame(width: 320, height: 568)
}

#Preview("I'm here · closed card · 430") {
    ImHereSamples.frame("N-closed").frame(width: 430, height: 932)
}

#Preview("I'm here · Show my code · 320") {
    ImHereSamples.frame("code-closed").frame(width: 320, height: 568)
}

#Preview("I'm here · Show my code · 430") {
    ImHereSamples.frame("code-closed").frame(width: 430, height: 932)
}

#Preview("Location step · four rows · 320") {
    ImHereSamples.locationStep().frame(width: 320, height: 568)
}

#Preview("Location step · four rows · 430") {
    ImHereSamples.locationStep().frame(width: 430, height: 932)
}
