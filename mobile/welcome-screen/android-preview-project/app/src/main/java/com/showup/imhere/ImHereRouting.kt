/*
 * ImHereRouting.kt
 * ShowUp · what the host decides around I'm here (SHOWUP-211, Date 03)
 *
 * Pure, so the wiring's rules are tested without a screen: the date as the screen shows it once the one state knows
 * more than the last read, which footer and which status-bar state, the chat chip, and the bar's window.
 */
package com.showup.imhere

import com.showup.chat.ChatReason
import com.showup.date.ActiveDate
import java.time.Instant

/**
 * The date as the Date screen, the cancel link and Date 06 see it: the payload's `imHere` block with what the one
 * state ([ui], `useImHere`) already holds merged FORWARD -- a tap, a scan or a confirm this phone just stored is on
 * screen at once, before the next read (the footer swaps the moment H opens, not 5 s later), and a read that is behind
 * never takes a fact back. Either person's stored I'm here also closes new change suggestions at once, as the server's
 * change block does (R3: any confirmed row), so the tiles and chips do not outlive the moment.
 */
fun imHereView(date: ActiveDate, ui: ImHereUi): ActiveDate {
    val read = date.imHere
    val state = laterState(read.state, ui.state)
    val partnerHere = read.partnerHere || ui.partnerHere
    val here = read.copy(
        state = state,
        met = read.met || ui.met,
        partnerHere = partnerHere,
        partnerHereAt = read.partnerHereAt ?: ui.partnerHereAt,
        iceBreakerId = read.iceBreakerId ?: ui.iceBreakerId,
    )
    if (here == read) return date
    val anyone = state != ImHereState.None || partnerHere
    val change = date.change?.let { if (anyone && it.allowed) it.copy(allowed = false) else it }
    return date.copy(imHere = here, change = change)
}

/**
 * K: your own I'm here is stored and {name} is not confirmed -- `{name} is here` over End date. M otherwise. From the
 * date's end on ([dateOver], when [now] is given) the server refuses the confirmation, so the button is gone.
 */
fun partnerButtonShown(date: ActiveDate, now: Instant? = null): Boolean =
    date.imHere.state == ImHereState.You && !date.imHere.met && (now == null || !dateOver(date.meetAt, now))

/**
 * The chat's `I arrived` chip runs the one tap (`entry: chat_chip`, R4) when the tap can run: this person not here yet
 * and the window open on the phone's clock. Otherwise it is an ordinary chip (it selects its draft), as every chip is.
 */
fun chipTaps(reason: ChatReason, ui: ImHereUi): Boolean = reason == ChatReason.Arrived && ui.canTap

/** The bar's B · A · C: the one state's window once it has read the date, the payload's times on [now] before that. */
fun barWindow(ui: ImHereUi, date: ActiveDate, now: Instant): ImHereWindow =
    if (ui.opensAt != null) ui.window else windowAt(date.imHere.opensAt, date.imHere.closesAt, now)
