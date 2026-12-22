// ImHereRouting.swift
// ShowUp · what the host decides around I'm here (SHOWUP-211, Date 03). Android's `ImHereRouting.kt`.
//
// Pure, so the wiring's rules are tested without a screen: the date as the screen shows it once the one state knows more
// than the last read, which footer and which status-bar state, the chat chip and the bar's window. `ShowUpWelcomeApp` wires them.

import Foundation

/// The date as the Date screen, the cancel link and Date 06 see it: the payload's `imHere` block with what the one state
/// (`ui`, `useImHere`) already holds merged FORWARD -- a tap, a scan or a confirm this phone just stored is on screen at
/// once, before the next read (the footer swaps the moment H opens, not 5 s later), and a read that is behind never
/// takes a fact back. Either person's stored I'm here also closes new change suggestions at once, as the server's change
/// block does (R3: any confirmed row), so the tiles and chips do not outlive the moment.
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

/// K: your own I'm here is stored and {name} is not confirmed -- `{name} is here` over End date. M otherwise. From the
/// date's end on (`dateOver`, when `now` is given) the server refuses the confirmation, so the button is gone.
func partnerButtonShown(_ date: ActiveDate, now: Date? = nil) -> Bool {
    date.imHere.state == .you && !date.imHere.met && !(now.map { dateOver(date.meetAt, now: $0) } ?? false)
}

/// The chat's `I arrived` chip runs the one tap (`entry: chat_chip`, R4) when the tap can run: this person not here yet
/// and the window open on the phone's clock. Otherwise it is an ordinary chip (it selects its draft), as every chip is.
func chipTaps(_ reason: ChatReason, _ ui: ImHereUi) -> Bool { reason == .arrived && ui.canTap }

/// The chat's chip tap, as the host runs it (the 6b review's M6): the chip's event first (`pick`, gated when I'm here
/// answers it, so nothing is selected or drafted), then -- only when the tap can run -- the keyboard away and I'm here's
/// one tap with entry `chat_chip` (R4). `ui` is nil before the date's model exists: an ordinary chip.
func routeChatChip(_ reason: ChatReason, ui: ImHereUi?, pick: (_ gated: Bool) -> Void, hideKeyboard: () -> Void,
                   tap: () -> Void) {
    let taps = ui.map { chipTaps(reason, $0) } ?? false
    pick(taps)
    guard taps else { return }
    hideKeyboard()
    tap()
}

/// The bar's B · A · C: the one state's window once it has read the date, the payload's times on `now` before that.
func barWindow(_ ui: ImHereUi, _ date: ActiveDate, now: Date) -> ImHereWindow {
    ui.opensAt != nil ? ui.window : windowAt(date.imHere.opensAt, date.imHere.closesAt, now)
}
