/*
 * CallOffRules.kt
 * ShowUp · what Call it off together shows and where it goes (SHOWUP-215): pure functions, no UI
 */
package com.showup.date.calloff

import com.showup.date.ActiveDate
import com.showup.date.CallOffStatus
import com.showup.date.EndedOutcome
import com.showup.date.cancel.Run
import com.showup.date.cancel.RunStyle
import com.showup.date.proof.ProofRow
import com.showup.welcome.BrandIcon
import java.time.Instant

/** The chat card's modes (the ticket's A, B, D, F, I). C is the other thread: no card. */
enum class CardMode { Offer, Waiting, Request, Declined, Kept }

object CallOffRules {
    /**
     * The message the card's Cancel my date sends: the own newest "I can't make it today" text, or the chip's own words when it is blank
     * or under the server's 20 once trimmed (iOS's `calloffCancelMessage`). The server ignores it for `calloff_card`; this is parity.
     */
    fun cancelMessage(messages: List<com.showup.chat.ChatMessage>): String {
        val own = messages.lastOrNull { it.reason == com.showup.chat.ChatReason.CantMakeIt && it.fromYou && !it.failed }?.body?.trim().orEmpty()
        return if (own.length >= com.showup.date.cancel.CancelCopy.NOTE_MIN) com.showup.date.cancel.clampNote(own) else com.showup.chat.ChatReason.CantMakeIt.label
    }

    /**
     * The card for [date], or null for none. [keptLocally] is the requester's own F to I move (Keep the date on F, Keep my
     * date or the scrim on G): the server keeps `kept` either way, and the offer never returns after a request exists.
     */
    fun mode(date: ActiveDate, now: Instant, keptLocally: Boolean): CardMode? {
        val c = date.callOff
        // B and D offer actions only until the deadline (the live agreed meet time): after it the server ends the request on its own.
        if (c != null && c.status == CallOffStatus.Open && !now.isBefore(c.deadline)) return null
        if (c != null) return when {
            c.requestedByYou && c.status == CallOffStatus.Open -> CardMode.Waiting
            // Your own I'm here is stored: the date goes ahead, and the server refuses a cancel (409 checked_in), so F reads as I.
            c.requestedByYou -> if (keptLocally || date.youHere) CardMode.Kept else CardMode.Declined
            c.status == CallOffStatus.Open -> CardMode.Request
            else -> CardMode.Kept
        }
        // The offer: the server's word, never from the meet time on (the screen's clock lifts it in place).
        return if (date.canCallOff && now.isBefore(date.meetAt)) CardMode.Offer else null
    }

    /** Whose "I can't make it today" the card follows: the requester's. Yours for A and B, the other person's for D. */
    fun requesterIsYou(mode: CardMode?, date: ActiveDate): Boolean = when (mode) {
        CardMode.Request -> false
        CardMode.Declined, CardMode.Kept -> date.callOff?.requestedByYou ?: true
        else -> true
    }

    /** J's row, or K's when the viewer's I'm here stands. */
    fun rows(youWereHere: Boolean): List<ProofRow> = listOf(
        if (youWereHere) com.showup.date.proof.ProofRows.confirmed else DOESNT_COUNT_EITHER,
        com.showup.date.proof.ProofRows.searchOpen,
    )

    val DOESNT_COUNT_EITHER = ProofRow(BrandIcon.ShieldCheck, listOf(Run(CallOffCopy.ROW_DOESNT_COUNT_EITHER, RunStyle.Bold)), good = true)

    fun expiredRows(name: String): List<ProofRow> = listOf(
        com.showup.date.proof.ProofRows.notConfirmed,
        com.showup.date.proof.ProofRows.neverAgain(name),
        com.showup.date.proof.ProofRows.searchOpen,
    )
}
