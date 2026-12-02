/*
 * ReviewRouting.kt
 * ShowUp · when a closed date opens Review 01, and the guards that keep it to once per date (SHOWUP-203)
 *
 * Pure, so the host's rules are tested with no UI. The host (`MainActivity`) calls these and does the navigating.
 *
 * THE RULES
 *  - An end opens the review only when the SERVER says the viewer owes a `normal` review that is not sent
 *    ([com.showup.date.EndedOutcome.reviewDue]). Any other variant, an unknown one or none keeps today's behaviour exactly.
 *  - The end is marked SEEN only after Send review succeeded ([ReviewOnce.landed]); until then the ended outcome keeps
 *    coming back from the server, so a re-read or a relaunch returns to the review.
 *  - Once per date at each step: a re-read that sees the end twice opens the review once, and a send that reports twice
 *    lands once.
 */
package com.showup.review

import com.showup.AppRoute
import com.showup.date.ActiveDate
import com.showup.date.EndedOutcome
import com.showup.date.partnerend.meetClockOf
import com.showup.profile.ProfileScreen
import java.time.ZoneId

/**
 * What the review's `{place}` reads when no place is known: an ended outcome carries no place, so a phone that starts
 * after the end (no date held) has none to bind. Neutral on purpose: it names no place and no pronoun.
 */
internal const val PLACE_UNKNOWN = "the agreed place"

/** The same for `{time}`, for a server that sent no meet time. */
internal const val TIME_UNKNOWN = "the agreed time"

/**
 * The review route for [outcome], or null when the end keeps today's behaviour. [heldDate] is the date the phone was
 * showing, the only place the agreed place name lives; it is used only when it is THIS outcome's date.
 * [referrer] is the screen the person came from (`referrer_screen_id`), null on a cold start.
 */
fun reviewRouteFor(outcome: EndedOutcome, heldDate: ActiveDate?, referrer: ProfileScreen?): AppRoute.Review? {
    if (!outcome.reviewDue) return null
    val held = heldDate?.takeIf { it.id == outcome.dateId }
    return AppRoute.Review(
        dateId = outcome.dateId,
        name = outcome.name,
        place = held?.place?.name,
        meetAt = (outcome.meetAt ?: held?.meetAt)?.toString(),
        endReason = outcome.reason.wire,
        referrer = referrer?.screenId,
    )
}

/** The subject the model binds to, from a route: the time in the device's 12 h / 24 h clock. */
fun reviewSubjectOf(route: AppRoute.Review, account: Int, zone: ZoneId, is24h: Boolean): ReviewSubject = ReviewSubject(
    dateId = route.dateId,
    accountId = account.toString(),
    name = route.name,
    place = route.place?.takeIf { it.isNotBlank() } ?: PLACE_UNKNOWN,
    time = meetClockOf(route.meetAt, zone, is24h) ?: TIME_UNKNOWN,
    endReason = route.endReason,
)

/** The screen a route's `referrer` names, or null when it names none this app knows. */
fun referrerOf(route: AppRoute.Review): ProfileScreen? = route.referrer?.let { id -> ProfileScreen.entries.firstOrNull { it.screenId == id } }

/**
 * The review's once-per-date guards, held by the host for the session.
 *
 *  - [open]: true the first time the review is asked for while it is not already up. A person who leaves for Settings
 *    ([leftForSettings]) can be sent back to it.
 *  - [inProgress]: the review was opened this session and not yet sent, so a read that finds the end again goes straight
 *    back to it (and not to Date 08 a second time).
 *  - [landed]: true once, when Send review succeeded.
 */
class ReviewOnce {
    private val showing = mutableSetOf<String>()
    private val started = mutableSetOf<String>()
    private val sent = mutableSetOf<String>()

    fun open(dateId: String): Boolean {
        if (dateId in sent || !showing.add(dateId)) return false
        started.add(dateId)
        return true
    }

    fun inProgress(dateId: String): Boolean = dateId in started && dateId !in sent

    /** The review route was left for Settings: it may be opened again when the Date screen reads the end. */
    fun leftForSettings(dateId: String) {
        showing.remove(dateId)
    }

    fun landed(dateId: String): Boolean = sent.add(dateId)
}
