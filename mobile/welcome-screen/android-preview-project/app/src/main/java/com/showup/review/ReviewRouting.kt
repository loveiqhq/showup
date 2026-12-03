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
        // The ended outcome's own place first (the server sends the latest agreed one), then the held date's.
        place = outcome.placeName?.takeIf { it.isNotBlank() } ?: held?.place?.name,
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
 * It does NOT track whether the review is on screen: a flag for that went stale when anything else popped the route (a
 * `popBackStack(Flow)`, a deep link) and then locked the person out. Opening the same review twice is harmless instead,
 * because the host navigates `launchSingleTop`: the second open reuses the entry on top, and when the route is gone it
 * opens again.
 *
 *  - [open]: false once the review of [dateId] was sent; true otherwise.
 *  - [inProgress]: the review was opened this session and not yet sent, so a read that finds the end again goes straight
 *    back to it (and not to Date 08 a second time).
 *  - [landed]: true once, when Send review succeeded.
 */
class ReviewOnce {
    private val started = mutableSetOf<String>()
    private val sent = mutableSetOf<String>()

    fun open(dateId: String): Boolean {
        if (dateId in sent) return false
        started.add(dateId)
        return true
    }

    fun inProgress(dateId: String): Boolean = dateId in started && dateId !in sent

    fun landed(dateId: String): Boolean = sent.add(dateId)
}

/**
 * What a successful Send review does, as one small decision the host calls: mark the end SEEN (the ended outcome stops being
 * returned after it), then land through the flow 11 slot, once per date. Opening the review marks nothing seen: until the
 * send succeeds a re-read or a relaunch returns to the review.
 */
class ReviewLanding(
    private val once: ReviewOnce,
    private val markSeen: (String) -> Unit,
    private val flow11: () -> Unit,
) {
    /** The review of [dateId] is being opened. Marks nothing. */
    fun open(dateId: String): Boolean = once.open(dateId)

    /** Send review succeeded. */
    fun sent(dateId: String) {
        if (!once.landed(dateId)) return
        markSeen(dateId)
        flow11()
    }
}
