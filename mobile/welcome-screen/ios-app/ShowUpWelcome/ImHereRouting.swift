// ImHereRouting.swift
// ShowUp · what the host decides around I'm here (SHOWUP-211, Date 03). Android's `ImHereRouting.kt`.
//
// Pure, so the wiring's rules are tested without a screen: the date as the screen shows it once the one state knows more
// than the last read, which footer and which status-bar state, the chat chip, the bar's window, and Date 06's problem
// route waiting on your own I'm here. Nothing here is wired yet: the iOS screens take it up when the Date screen moves
// onto I'm here.

import Foundation

/// The date as the Date screen, the cancel link and Date 06 see it: the payload's `imHere` block with what the one state
/// (`ui`, `useImHere`) already holds merged FORWARD -- a tap, a scan or a confirm this phone just stored is on screen at
/// once, before the next read (the footer swaps the moment H opens, not 5 s later), and a read that is behind never
/// takes a fact back. Either person's stored I'm here also closes new change suggestions at once, as the server's change
/// block does (R3: any confirmed row), so the tiles and chips do not outlive the moment.
///
/// The date's interim `checkedIn` / `arrival` (read from the block until the iOS screens move their readers) are left as
/// read: their readers move onto `imHere`, and they go.
func imHereView(_ date: ActiveDate, _ ui: ImHereUi) -> ActiveDate {
    let read = date.imHere
    let state = laterState(read.state, ui.state)
    let partnerHere = read.partnerHere || ui.partnerHere
    var here = read
    here.state = state
    here.met = read.met || ui.met
    here.partnerHere = partnerHere
    here.partnerHereAt = read.partnerHereAt ?? ui.partnerHereAt
    here.iceBreakerId = read.iceBreakerId ?? ui.iceBreakerId
    if here == read { return date }
    var shown = date
    shown.imHere = here
    let anyone = state != ImHereState.none || partnerHere
    if anyone, shown.change?.allowed == true { shown.change?.allowed = false }
    return shown
}

/// K: your own I'm here is stored and {name} is not confirmed -- `{name} is here` over End date. M otherwise.
func partnerButtonShown(_ date: ActiveDate) -> Bool { date.imHere.state == .you && !date.imHere.met }

/// The chat's `I arrived` chip runs the one tap (`entry: chat_chip`, R4) when the tap can run: this person not here yet
/// and the window open on the phone's clock. Otherwise it is an ordinary chip (it selects its draft), as every chip is.
func chipTaps(_ reason: ChatReason, _ ui: ImHereUi) -> Bool { reason == .arrived && ui.canTap }

/// The bar's B · A · C: the one state's window once it has read the date, the payload's times on `now` before that.
func barWindow(_ ui: ImHereUi, _ date: ActiveDate, now: Date) -> ImHereWindow {
    ui.opensAt != nil ? ui.window : windowAt(date.imHere.opensAt, date.imHere.closesAt, now)
}

/// Date 06's problem route waiting on your own I'm here (its R9 gate, SHOWUP-211's interim: entry `report`, straight to
/// the check -- `Tap I'm here first` in front of it is Date 06's to wire), as the host runs it from `onChange`: when the
/// waiting step or its ask changes, when the model is made, and when I'm here's sheet changes. `waiting` is
/// `DateEndUi.gated != nil`; `ask` its `openGate`, not yet started; `imHere` the one state, nil until the date's model
/// exists; `sheetClosed` is true only for the change that took a sheet away (a popup before, none now).
///
/// Android's `routeReportGate` suspends until the sheets close; SwiftUI hands the host each change instead, so the wait is
/// the `sheetClosed` call. The decisions are Android's:
/// - No model yet: nothing. Above all it does not answer "not yet": a waiting step restored before the first read would
///   be thrown away (Android's fix round 1, I2). The end model's own validation decides that case once the date is read.
/// - An ask: taken (`consumeAsk`); already here is `stored`; a tap that cannot run (outside the window) is `notStored`;
///   otherwise the tap's sheets are up, and their closing decides.
/// - No ask: only a sheet that just closed decides -- your I'm here stored is `stored` (the sheet reopens at the picked
///   step), none is `notStored` (back to the menu). No sheet closing is a restore, or nothing of I'm here's: nothing.
func routeReportGate(waiting: Bool, ask: ImHereEntry?, consumeAsk: () -> Void, imHere: ImHereUi?, sheetClosed: Bool,
                     tap: (ImHereEntry) -> Bool, stored: () -> Void, notStored: () -> Void) {
    guard waiting, let ui = imHere else { return }
    if let ask {
        consumeAsk()
        if ui.state != ImHereState.none { return stored() }
        if !tap(ask) { return notStored() }
        return
    }
    guard sheetClosed, ui.popup == nil else { return }
    if ui.state != ImHereState.none { stored() } else { notStored() }
}
