/*
 * ArrivalRepository.kt
 * ShowUp · what the arrival check-in asked the backend (SHOWUP-195) -- RETIRED by I'm here (SHOWUP-211)
 *
 * The create / undo / commit routes are gone from the contract (Date 03 I'm here, R2), so the generated client no
 * longer has them and `ApiArrivalStore` went with them. What is left is the interface the old gate and the dev demo
 * still compile against, and [RetiredArrivalStore], which the app uses until Task 4 swaps the footer to `ImHereBar`
 * and removes this package with its call sites. I'm here's own calls are `com.showup.imhere.ImHereStore`.
 */
package com.showup.arrival

import com.showup.api.CallFailure
import com.showup.api.Outcome
import com.showup.imhere.LocationFix

/** What a check-in came back with. */
sealed interface CheckInResult {
    data object Stored : CheckInResult

    /** 409: a committed check-in exists already (or the date is no longer on). The next date read says how. */
    data object AlreadyCheckedIn : CheckInResult

    data class Failed(val why: CallFailure) : CheckInResult
}

/**
 * What a settled undo or commit says about the date. 409 `date_not_active` is the only refusal that matters to the
 * screen: the date is over (Date 08's partner end, Date 09's +2 h switch), so the gate re-reads it (SHOWUP-200 M-1).
 * Every other 4xx is [Done]: retrying it forever helps nobody.
 */
enum class Settled { Done, DateNotActive }

/** The arrival calls, behind an interface so the gate is tested with no network. */
interface ArrivalStore {
    /** Stores the fix; the same [clientId] on a resend is stored once. A new one replaces an uncommitted check-in. */
    suspend fun checkIn(dateId: String, fix: LocationFix, entry: ArrivalEntry, clientId: String): CheckInResult

    /**
     * Deletes an uncommitted check-in. Every 4xx (409: already committed, among them) is [Outcome.Ok]: there is
     * nothing left to retry; 409 `date_not_active` is [Settled.DateNotActive]. Only no answer or a 5xx is [Outcome.Failed].
     */
    suspend fun undo(dateId: String): Outcome<Settled>

    /** Tells the match. Every 4xx (404: nothing to commit) is [Outcome.Ok] for the same reason. */
    suspend fun commit(dateId: String): Outcome<Settled>
}

/**
 * SHOWUP-211 interim, until Task 4 removes the old Check-in bar: the server has no arrival routes any more, so a
 * check-in can store nothing. It answers what the gate already shows for a store that did not land (C2, the error
 * box and Try again) rather than pretending to succeed; undo and commit have nothing to settle.
 */
object RetiredArrivalStore : ArrivalStore {
    override suspend fun checkIn(dateId: String, fix: LocationFix, entry: ArrivalEntry, clientId: String): CheckInResult =
        CheckInResult.Failed(CallFailure.Server)

    override suspend fun undo(dateId: String): Outcome<Settled> = Outcome.Ok(Settled.Done)

    override suspend fun commit(dateId: String): Outcome<Settled> = Outcome.Ok(Settled.Done)
}
