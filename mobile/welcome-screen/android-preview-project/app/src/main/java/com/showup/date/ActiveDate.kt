/*
 * ActiveDate.kt
 * ShowUp · the Date screen's data, in the app's own types (SHOWUP-193)
 *
 * Read from `GET /me/date` by [DateRepository]. The screen takes these and returns pixels; nothing
 * here knows about HTTP or the generated client.
 */
package com.showup.date

import com.showup.change.ChangeSuggestion
import com.showup.change.DateChange
import com.showup.chat.ChatReason
import com.showup.designsystem.ShowUpRecord
import com.showup.imhere.ImHere
import com.showup.imhere.ImHereState
import java.time.Instant

/** The agreed meeting place. [address] is null for a venue stored without one. */
data class DatePlace(val name: String, val address: String?)

/**
 * The person the viewer is meeting. A hidden age, an unknown district or distance and a missing
 * photo are null: no value, no text on the screen.
 */
data class DateMatch(
    val userId: String,
    val name: String,
    val age: Int?,
    val district: String?,
    /** Whole km rounded by the server; 0 is "< 1 km". */
    val distanceKm: Int?,
    /** A loadable URL. */
    val photoUrl: String?,
    /** Their last 5 counted dates (proof rules §2): the intent card's and About's 4/5 pill. Replaces `attendedCount`. */
    val showUp: ShowUpRecord = ShowUpRecord(0, 0),
)

/** The newest unread message from the match. [reason] is its chip, null for a message sent with none. */
data class DateUnread(val count: Int, val reason: ChatReason?, val body: String?, val sentAt: Instant)

/** Why Cancel my date is gone for good (R7): the quiet line says which. `cant_make_it` wins when both happened. */
enum class CancelLinkGone(val wire: String) {
    SuggestedTime("suggested_time"),
    CantMakeIt("cant_make_it");

    companion object {
        fun fromWire(wire: String?): CancelLinkGone? = entries.firstOrNull { it.wire == wire }
    }
}

/** `open` waits for an answer; `kept` means the other person answered Keep the date (the server's `CallOffStatus`). */
enum class CallOffStatus { Open, Kept }

/**
 * The date's one call-off request (Date 11, SHOWUP-215), from either side: when it was asked, the agreed meet time after which
 * no answer counts as the requester's cancel, who asked, and whether it still waits. [requestedByYou] false is the request
 * the viewer received (D, E).
 */
data class CallOff(
    val sentAt: Instant,
    val deadline: Instant,
    val requestedByYou: Boolean = false,
    val status: CallOffStatus = CallOffStatus.Open,
    val answeredAt: Instant? = null,
) {
    /** The other person asked and nobody has answered: the viewer owes an answer (D and E). */
    val awaitsYourAnswer: Boolean get() = !requestedByYou && status == CallOffStatus.Open
}

/** Everything the Date screen renders. Time and place are the latest AGREED values. */
data class ActiveDate(
    val id: String,
    val meetAt: Instant,
    /** `today` or `tomorrow`, by the Check-In's 7am day, from the server -- as Search's. */
    val meetDay: String,
    /** meetAt − 1:30: when Coordinate opens. */
    val unlockAt: Instant,
    val coordinateOpen: Boolean,
    val place: DatePlace?,
    val match: DateMatch,
    val motivationYou: String?,
    val motivationThem: String?,
    /** §31 vibes both chose, in the match's order. */
    val sharedVibes: List<String>,
    val sharedInterests: List<String>,
    val unread: DateUnread?,
    /** The viewer has opened the chat past its tutorial on this date (Date 02); false shows the tutorial. */
    val chatTutorialSeen: Boolean,
    /**
     * Date 05: the cutoff, the later slots and the open suggestions. Null from a server before Date 05, which
     * shows no change tile or chip (the one gate, `ChangeRules`).
     */
    val change: DateChange? = null,
    /** Date 05: the match's open suggestion with the earliest deadline, for the hoisted request card. */
    val changeRequest: ChangeSuggestion? = null,
    /** Date 06 / 07: the end and cancel routes are on (the server's `DATE_ENDS_ENABLED`). False renders no entry for either. */
    val endsEnabled: Boolean = false,
    /**
     * Date 03 I'm here (SHOWUP-211): the viewer's state, `met`, the window and whether the other person is here --
     * the one source for everything that used to read the arrival check-in (the footer, cancel, End date, the other
     * person's card). A date built without one (samples, previews) has nobody here yet, its window from [meetAt].
     */
    val imHere: ImHere = ImHere.initial(meetAt),
    /** Date 01 update (SHOWUP-212): the Change meet time pill may show (the server's three conditions; false from a server with no `change` block). */
    val changeAllowed: Boolean = false,
    /** Date 01 update: Cancel my date is gone for good, and why. Null while the link is there. */
    val cancelLinkGone: CancelLinkGone? = null,
    /** Date 11: the date's call-off request, from either side (A to I). The Date screen hoists only the one that awaits the viewer. */
    val callOff: CallOff? = null,
    /** Date 11: the viewer may ask to call the date off together now (the server's word; absent from an older server is false). */
    val canCallOff: Boolean = false,
) {
    /** The request that awaits the viewer's answer, for the Date screen's hoisted card (E): never the viewer's own. */
    val callOffRequest: CallOff? get() = callOff?.takeIf { it.awaitsYourAnswer }

    /** The viewer's own I'm here is stored (a tap, a scan, or being confirmed): `imHere.state` is not `none`. */
    val youHere: Boolean get() = imHere.state != ImHereState.None
}

/**
 * A date that ended -- in the chat (Date 02), by a cancel (Date 07) or by an end (Date 06) -- that the viewer
 * has not seen yet: the other person's first name and whether the viewer ended it. Shown once; after it is
 * marked seen the read is [DateRead.None]. [reason] says how it ended; [partnerScreen] is set only for the
 * match of a Date 06 end.
 */
data class EndedOutcome(
    val dateId: String,
    val name: String,
    val endedByYou: Boolean,
    /** The match's first photo, as the server sent it: G or H drawn with no date held, at the next launch. */
    val photoUrl: String? = null,
    val reason: OutcomeReason = OutcomeReason.Chat,
    val partnerScreen: PartnerScreen? = null,
    /** Date 08: the two met for a fact when a Date 06 end landed. Flow 10 picks frame C's review by it. */
    val metConfirmed: Boolean = false,
    /** The latest agreed meet time, for Date 09's `{time}`; null from a server that does not send it. */
    val meetAt: Instant? = null,
    /**
     * Date 07 G / H: what the canceller wrote, for the person cancelled on only. Null for the canceller, for a legacy
     * cancel, and when the canceller's account is gone: the quote card is then not drawn.
     */
    val cancelMessage: String? = null,
    /** Date 07: the person cancelled on had their own I'm here at the moment of the cancel, which picks H over G. */
    val youWereHere: Boolean = false,
    /** Date 11 J / K: the viewer's OWN stored Match again answer, so the toggle survives process death. Never the other person's. */
    val matchAgain: MatchAnswer? = null,
    /** Date 11: where a cancel started. [CancelOrigin.CallOffExpired] with [endedByYou] is frame L. Null from an older server. */
    val cancelEntry: CancelOrigin? = null,
    /** Set when the server closed the date (Date 09, Date 12): which case this person sees. */
    val endCase: EndCase? = null,
)

/** The Match again answer (registry `match_again_answered.answer`). */
enum class MatchAnswer(val wire: String) {
    Yes("yes"),
    No("no"),
    ;

    companion object {
        fun fromWire(wire: String?): MatchAnswer? = entries.firstOrNull { it.wire == wire }
    }
}

/** `date_cancelled.entry` (registry section 55): where a cancel started. A client sends only the first two. */
enum class CancelOrigin(val wire: String) {
    Link("cancel_link"),
    CallOffCard("calloff_card"),
    CallOffExpired("calloff_expired"),
    ;

    companion object {
        fun fromWire(wire: String?): CancelOrigin? = entries.firstOrNull { it.wire == wire }
    }
}

/** How an ended date ended, the server's `reason`. */
enum class OutcomeReason(val wire: String) {
    Chat("chat"),
    Cancelled("cancelled"),

    /** Both agreed to call it off together (Date 11): counts for neither, the chat is closed. */
    CalledOff("called_off"),
    Met("met"),
    PartnerNoShow("partner_no_show"),
    Uncomfortable("uncomfortable"),

    /** The +2 h switch closed the date; nobody ended it (Date 09). */
    TimedOut("timed_out"),

    /** The other person's account was blocked or deleted while the date was on (Date 12). Never says which. */
    AccountGone("account_gone");

    companion object {
        /** A payload with no reason is an older server's, from when the chat was the only way a date ended. */
        fun fromWire(wire: String?): OutcomeReason = entries.firstOrNull { it.wire == wire } ?: Chat
    }
}

/**
 * Which screen the MATCH of a Date 06 end sees (Date 08, frames A to E), as the server picked it from both people's
 * facts at the end, or Date 09's for both people of a timed-out date.
 */
enum class PartnerScreen(val wire: String) {
    /** A: the other person ended with No and you never tapped I'm here. */
    EndedNotConfirmed("ended_not_confirmed"),

    /** B: the same end, and you had tapped I'm here. */
    EndedDidntFind("ended_didnt_find"),

    /** C: the other person ended with Yes, we met, or after you had met for a fact. */
    EndedMet("ended_met"),

    /** D: the other person confirmed you with "{name} is here", then ended the date. */
    ConfirmedYou("confirmed_you"),

    /** E: the other person did not feel comfortable. */
    EndedUncomfortable("ended_uncomfortable"),
    DateTimedOut("date_timed_out"),

    /** Date 12: the other person's account is gone. Only the person left on the date gets it. */
    DatePartnerAccountGone("date_partner_account_gone");

    companion object {
        fun fromWire(wire: String?): PartnerScreen? = entries.firstOrNull { it.wire == wire }
    }
}

/**
 * What a date the SERVER closed is for this person, fixed at the close from the facts (never derived here). Date 09's five
 * cases (SHOWUP-218) and Date 12's three (SHOWUP-219), each with the [screen] it belongs to.
 */
enum class EndCase(val wire: String, val screen: PartnerScreen) {
    /** 09 A: met for a fact. */
    Met("met", PartnerScreen.DateTimedOut),

    /** 09 B: both tapped I'm here, no scan. */
    Both("both", PartnerScreen.DateTimedOut),

    /** 09 C: only this person tapped. */
    You("you", PartnerScreen.DateTimedOut),

    /** 09 D: only the other person tapped. */
    Other("other", PartnerScreen.DateTimedOut),

    /** 09 E: nobody tapped. */
    None("none", PartnerScreen.DateTimedOut),

    /** 12 A: the account went before the meet time. */
    GoneBeforeMeet("gone_before_meet", PartnerScreen.DatePartnerAccountGone),

    /** 12 B: from the meet time, with this person's own I'm here. */
    GoneHere("gone_here", PartnerScreen.DatePartnerAccountGone),

    /** 12 C: from the meet time, without it. */
    GoneNotHere("gone_not_here", PartnerScreen.DatePartnerAccountGone);

    companion object {
        fun fromWire(wire: String?): EndCase? = entries.firstOrNull { it.wire == wire }
    }
}

/**
 * What `GET /me/date` found: a date, an ended-in-chat outcome to show, or neither. A failed call is the
 * [com.showup.api.Outcome]'s.
 */
sealed interface DateRead {
    data class Active(val date: ActiveDate) : DateRead
    data class Ended(val outcome: EndedOutcome) : DateRead
    data object None : DateRead
}
