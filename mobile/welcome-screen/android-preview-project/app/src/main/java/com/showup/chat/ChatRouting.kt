/*
 * ChatRouting.kt
 * ShowUp · where the Date screen's chat entry points lead, and what the host reports on the way
 * (SHOWUP-194)
 *
 * Plain functions and one small reporter, so the host in `MainActivity` only wires them: which screen
 * `Open chat` and `Read & reply` open, the entry each is, where an ended date goes, and the three
 * screen views and two tutorial events no model owns.
 */
package com.showup.chat

import com.showup.AppRoute
import com.showup.analytics.AnalyticsTracker
import com.showup.date.ActiveDate
import com.showup.date.EndedOutcome
import com.showup.date.OutcomeReason
import com.showup.date.PartnerScreen
import com.showup.date.cancel.cancelledByYou
import com.showup.date.partnerend.partnerEndedScreenId
import com.showup.profile.ProfileAnalytics
import com.showup.profile.ProfileScreen
import com.showup.profile.report
import java.time.Duration
import java.time.Instant

/** The tutorial until `Open the chat` has been tapped once for this date, then the chat itself. */
fun chatRoute(date: ActiveDate, entry: ChatEntry): AppRoute =
    if (date.chatTutorialSeen) AppRoute.Chat(entry.wire) else AppRoute.ChatTutorial

/**
 * Which button opened the chat. The Date screen shows `Open chat` (B) or `Read & reply` (C), never
 * both: C is B with an unread message, so the waiting message says which it was. The match's change
 * request card (Date 05 E) is read-and-answer too, so its `Open chat` is `read_reply`. The other person's
 * "{name} is here" card (Date 03 N, [arrival] as `DateUi.arrival` has it) says `Open chat` whatever else waits.
 */
fun chatEntryFor(date: ActiveDate, arrival: Instant?): ChatEntry =
    if (arrival == null && (date.unread != null || date.changeRequest != null)) ChatEntry.ReadReply else ChatEntry.OpenChat

/**
 * `Open chat` on the other person's "{name} is here" card. The route and the entry are decided from the screen AS
 * THE CARD SHOWED IT, before [arrivalSeen] clears the card: read after, there is no card and an unread message would
 * make the entry `read_reply` for a button that said `Open chat`.
 */
fun openChatFromArrivalCard(date: ActiveDate, arrival: Instant?, arrivalSeen: () -> Unit, open: (AppRoute) -> Unit) {
    val route = chatRoute(date, chatEntryFor(date, arrival))
    arrivalSeen()
    open(route)
}

/** Date 07's F, G or H, with everything they draw: the outcome's own photo first. */
fun cancelledRoute(outcome: EndedOutcome, photoUrl: String?): AppRoute.DateCancelled =
    AppRoute.DateCancelled(
        outcome.dateId, outcome.name, byYou = cancelledByYou(outcome), photoUrl = outcome.photoUrl ?: photoUrl,
        message = outcome.cancelMessage, youWereHere = outcome.youWereHere,
    )

/**
 * Date 08's screen: for the match of a Date 06 end (which has a `partnerScreen`, [endedRoute]) and, with Date 09, for both
 * people of a timed-out date. A timed-out outcome may carry no `partnerScreen` (an older server, or the one that sends it
 * to one person only), so Date 09's is derived from the reason. [meetAt] rides the route as an ISO string so a restored
 * route keeps Date 09's `{time}`: the outcome's own, else the held date's.
 */
fun partnerEndedRoute(outcome: EndedOutcome, photoUrl: String?, heldDate: ActiveDate? = null): AppRoute.PartnerEnded {
    val screen = outcome.partnerScreen ?: PartnerScreen.DateTimedOut.takeIf { outcome.reason == OutcomeReason.TimedOut }
    return AppRoute.PartnerEnded(
        outcome.dateId, outcome.name, checkNotNull(screen).wire,
        // The outcome's own photo first, as H does: at the next launch no date is held.
        outcome.photoUrl ?: photoUrl,
        (outcome.meetAt ?: heldDate?.meetAt)?.toString(),
        outcome.metConfirmed,
    )
}

/**
 * Where the person was when Date 08 opened, for `referrer_screen_id` (R7). [from] is the chat when the chat found
 * the end. Otherwise it was a read of the Date screen: [heldDate] is what that screen was showing, and a read that
 * finds an end leaves it as it was. None held means this read is the launch's first and nothing was on screen yet.
 * `cameFrom` cannot say this: a launch sets the screen without a `goTo`, so it stays null all session, and a
 * process-death restore brings back a non-null one on what is effectively a relaunch.
 */
fun partnerEndedReferrer(heldDate: ActiveDate?, from: ProfileScreen?): ProfileScreen? =
    from ?: ProfileScreen.DateScreen.takeIf { heldDate != null }

/**
 * The events the host reports for the chat's destinations: `screen_viewed` for the tutorial, the chat
 * (B and C to E are one screen, one view per open); the tutorial's
 * `chat_tutorial_shown` and `chat_tutorial_acknowledged`, the second carrying how long it was read.
 */
class ChatHostEvents(
    private val analytics: AnalyticsTracker?,
    private val clock: () -> Instant = Instant::now,
) {
    private var tutorialAt: Instant? = null

    /** The tutorial is on screen, over the Date screen. */
    fun tutorialShown(date: ActiveDate) {
        tutorialAt = clock()
        analytics?.report(ProfileAnalytics.screenViewed(ProfileScreen.DateChatTutorial, ProfileScreen.DateScreen))
        analytics?.report(ChatAnalytics.chatTutorialShown(date.id))
    }

    /** `Open the chat`. */
    fun tutorialAcknowledged(date: ActiveDate) {
        val now = clock()
        val seconds = Duration.between(tutorialAt ?: now, now).seconds.coerceAtLeast(0).toInt()
        analytics?.report(ChatAnalytics.chatTutorialAcknowledged(date.id, seconds))
    }

    /** The chat is shown, from the Date screen or the tutorial. */
    fun chatShown(referrer: ProfileScreen) {
        analytics?.report(ProfileAnalytics.screenViewed(ProfileScreen.DateChat, referrer))
    }

    /** Date 11's J / K (`date_called_off`) or L (`date_calloff_expired`) is shown, one view per showing. */
    fun calledOffShown(expired: Boolean, referrer: ProfileScreen?) {
        val screen = if (expired) ProfileScreen.DateCalloffExpired else ProfileScreen.DateCalledOff
        analytics?.report(ProfileAnalytics.screenViewed(screen, referrer))
    }

    /** Date 07's F (`date_cancelled_by_you`) or G / H (`date_partner_cancelled`) is shown. */
    fun cancelledShown(byYou: Boolean, referrer: ProfileScreen) {
        val screen = if (byYou) ProfileScreen.DateCancelledByYou else ProfileScreen.DatePartnerCancelled
        analytics?.report(ProfileAnalytics.screenViewed(screen, referrer))
    }

    /**
     * Date 08 is shown, one view per showing. [referrer] is where the person was; null on a launch, when nothing led
     * there. Proceed to review reports nothing, and `date_ended` is the server's, never the match's phone.
     */
    fun partnerEndedShown(screen: PartnerScreen, referrer: ProfileScreen?) {
        analytics?.report(ProfileAnalytics.screenViewed(partnerEndedScreenId(screen), referrer))
    }
}

/** Date 11's J or K, with everything it draws: the outcome's own photo first, as [cancelledRoute] does. */
fun calledOffRoute(outcome: EndedOutcome, photoUrl: String?): AppRoute.CalledOff =
    AppRoute.CalledOff(outcome.dateId, outcome.name, outcome.photoUrl ?: photoUrl, outcome.youWereHere, outcome.matchAgain?.wire)

/**
 * Date 11's L; [heldDate] gives the meet time when the outcome carries none. Null when there is no meet time at all (`meetAt` is
 * optional on an ended outcome): L's body would read "by , so", so the host shows Date 07's cancel, which it counts as anyway.
 */
fun callOffExpiredRoute(outcome: EndedOutcome, photoUrl: String?, heldDate: ActiveDate? = null): AppRoute.CallOffExpired? {
    val meet = outcome.meetAt ?: heldDate?.meetAt ?: return null
    return AppRoute.CallOffExpired(outcome.dateId, outcome.name, outcome.photoUrl ?: photoUrl, meet.toString())
}
