/*
 * DevDateDemo.kt
 * ShowUp · an in-memory date server, so Date 05's frames open live on a phone with no backend (debug only)
 *
 * The States page draws every frame as a still picture: right pixels, nothing wired. Date 05's frames are a flow --
 * pick a time, suggest it, agree, tap I'm here -- and a picture of a flow reads as a broken app. This stands in for the
 * date, chat, change and I'm here calls so each frame opens in its state with every tap working: the real host
 * routing, the real view models, only the server swapped, as [DevCheckInStore] does for the Check-In.
 *
 * The values are the kit's (ChangeSamples): Leonie, Cafe Krone, the slots. The TIMES are the kit's
 * moved to today: the sheet's clock (17:42, or 15:55 while the chat is locked) is now, so 19:00 is 1h18 away and
 * every rule that counts from the clock -- the unlock, the 45-minute cutoff, the expiry -- runs for real.
 *
 * Reached only through `MainActivity`'s debug launch extra (see [DevDateLaunch]); its construction sits behind
 * `BuildConfig.DEBUG`, a constant the compiler folds, so a release build never makes one. The rules are the server's
 * (`change-suggestions.service.ts`), mirrored loosely.
 */
package com.showup.dev

import com.showup.api.CallFailure
import com.showup.api.Outcome
import com.showup.imhere.CodeResult
import com.showup.imhere.ImHere
import com.showup.imhere.ImHereEntry
import com.showup.imhere.ImHereRefusal
import com.showup.imhere.ImHereResult
import com.showup.imhere.ImHereState
import com.showup.imhere.ImHereStore
import com.showup.imhere.ImHereWindow
import com.showup.imhere.LocationFix
import com.showup.imhere.LocationFixReader
import com.showup.imhere.closesAt
import com.showup.imhere.opensAt
import com.showup.imhere.windowAt
import com.showup.change.AnswerResult
import com.showup.change.AgreeSurface
import com.showup.change.ChangeKind
import com.showup.change.ChangeSamples
import com.showup.change.ChangeStatus
import com.showup.change.ChangeStore
import com.showup.change.ChangeSuggestion
import com.showup.change.DateChange
import com.showup.change.SuggestRequest
import com.showup.change.SuggestResult
import com.showup.chat.ChatMessage
import com.showup.chat.ChatReason
import com.showup.chat.ChatStore
import com.showup.chat.ChatUpdateSamples
import com.showup.date.ActiveDate
import com.showup.date.CancelResult
import com.showup.date.CancelStore
import com.showup.date.DateEndStore
import com.showup.date.DatePlace
import com.showup.date.DateRead
import com.showup.date.DateSamples
import com.showup.date.DateStore
import com.showup.date.CallOff
import com.showup.date.CallOffStatus
import com.showup.date.CancelOrigin
import com.showup.date.MatchAnswer
import com.showup.date.calloff.AnswerEntry
import com.showup.date.calloff.CallOffAnswerKind
import com.showup.date.calloff.CallOffResult
import com.showup.date.calloff.CallOffStore
import com.showup.date.CancelLinkGone
import com.showup.date.DateUnread
import com.showup.date.EndDateResult
import com.showup.date.EndEntry
import com.showup.date.EndReason
import com.showup.date.EndCase
import com.showup.date.PartnerScreen
import com.showup.date.EndedOutcome
import com.showup.date.OutcomeReason
import com.showup.date.cancel.CancelSamples
import com.showup.date.end.DateEndSamples
import com.showup.search.SearchProfile
import com.showup.search.SearchSamples
import kotlinx.coroutines.delay
import java.time.Duration
import java.time.Instant

/** Where a frame opens once its date is read: the screen the sheet draws it on. */
enum class DemoLanding { DateScreen, Chat, TimePicker }

/**
 * What the host does after landing so a SHOWUP-213 or 214 frame shows its sheet at its step. Each is one public call
 * on the real view models (`DateEndViewModel`, `CancelViewModel`), the call the same tap makes: no second code path.
 */
enum class DemoStep { PickCantMakeIt, OpenCallOffCancel, ConfirmCallOffCancel, OpenWrap, OpenReport, PickMet, PickNoShow, PickUncomfortable, ConfirmWait, OpenCancel, TypeNote, ConfirmCancel }

/** The steps a frame performs, in order, once its date is read; empty for a frame that is the Date screen itself. */
fun demoSteps(frame: String): List<DemoStep> = when (frame) {
    "213B", "213D", "213E", "213F", "213G", "213H" -> listOf(DemoStep.OpenWrap) + when (frame) {
        "213E", "213F" -> listOf(DemoStep.PickNoShow)
        "213G", "213H" -> listOf(DemoStep.PickNoShow, DemoStep.ConfirmWait)
        else -> emptyList()
    }
    // C is B's Yes. D is met for a fact (a scan): End date opens straight on Thanks for showing up, no question.
    "213C" -> listOf(DemoStep.OpenWrap, DemoStep.PickMet)
    // K is Report before your own I'm here: either option leads to Date 03's `Tap I'm here first`.
    "213K" -> listOf(DemoStep.OpenReport, DemoStep.PickNoShow)
    "213I", "213J" -> listOf(DemoStep.OpenReport)
    "213L" -> listOf(DemoStep.OpenReport, DemoStep.PickUncomfortable)
    // SHOWUP-214: A, C and D are the sheet as the link opens it; B has the sample message typed; E and F type it and press Cancel my
    // date, E's first answer failing so the retry is walked, F's succeeding so the app routes to F itself. G and H are the other
    // person's first read: the outcome.
    "214A", "214C", "214D" -> listOf(DemoStep.OpenCancel)
    "214B" -> listOf(DemoStep.OpenCancel, DemoStep.TypeNote)
    "214E", "214F" -> listOf(DemoStep.OpenCancel, DemoStep.TypeNote, DemoStep.ConfirmCancel)
    // SHOWUP-215: G is F with Cancel my date asked once; H confirms it, the first answer failing so H is seen and retried.
    "215G" -> listOf(DemoStep.OpenCallOffCancel)
    // SHOWUP-220: C and D are the start grid with I can't make it today tapped, before and after meet - 0:45.
    "220C", "220D" -> listOf(DemoStep.PickCantMakeIt)
    "215H" -> listOf(DemoStep.OpenCallOffCancel, DemoStep.ConfirmCallOffCancel)
    else -> emptyList()
}

/**
 * SHOWUP-217's frames (Date 08, A to E): the demo date is opened with this phone's I'm here as the frame needs it, then
 * Leonie ends it with the frame's reason, so the screen is reached by the app's own routing -- the same call as the
 * developer menu's. `217C-chat` waits in the chat and lets her end it three seconds later: the poll finds it and the
 * screen switches live, as it would for a real match.
 */
class DemoPartnerEnd(val reason: EndReason?, val afterMs: Long, val accountGone: Boolean = false) {
    /** No reason: nobody ends it, the +2 h switch does (SHOWUP-218, Date 09). */
    val timesOut: Boolean get() = reason == null && !accountGone
}

/** 218: Date 09's A to E, and C landing in the chat. 219: Date 12's A to C. The demo date holds the facts; the case follows from them. */
val PARTNER_END_FRAMES: Set<String> = setOf(
    "217A", "217B", "217C", "217D", "217E", "217C-chat",
    "218A", "218B", "218C", "218D", "218E", "218C-chat", "219A", "219B", "219C",
)

fun demoPartnerEnd(frame: String): DemoPartnerEnd? = when (frame) {
    // A: you never tapped. B: you had tapped. C: Yes, we met. D: Leonie confirmed you ("Leonie is here"), then ended it. E: uncomfortable.
    "217A", "217B" -> DemoPartnerEnd(EndReason.PartnerNoShow, 0)
    "217C", "217D" -> DemoPartnerEnd(EndReason.Met, 0)
    "217E" -> DemoPartnerEnd(EndReason.Uncomfortable, 0)
    "217C-chat" -> DemoPartnerEnd(EndReason.Met, 3_000)
    // SHOWUP-218: the switch lands on the Date screen at once, or three seconds into the chat (the draft goes).
    "218A", "218B", "218C", "218D", "218E" -> DemoPartnerEnd(null, 0)
    "218C-chat" -> DemoPartnerEnd(null, 3_000)
    // SHOWUP-219: Leonie's account is blocked.
    "219A", "219B", "219C" -> DemoPartnerEnd(null, 0, accountGone = true)
    else -> null
}

/**
 * SHOWUP-201's frames (Date 10): the Date screen with Match Mate's card, scrolled to it. `201` serves the seed's 40
 * questions, `201-long` starts the deck on the longest (ib_024), `201-three` serves 3 so a few taps reach the
 * reshuffle, and `201-none` fails the list so no card is drawn.
 */
val MATCH_MATE_FRAMES: Set<String> = setOf("201", "201-long", "201-three", "201-none")

/**
 * SHOWUP-211's frames, live (Esma, 12 Dec 2026: a picture whose buttons do nothing reads as a broken app). Each opens the
 * demo date where its letter starts and every tap works: A the open window, B before it, C and O after it (the scan
 * button), E and I no location once (I: then "Show your code instead"), F the save failing once, G too far once, J nobody here yet (tap, then "Confirm Leonie is here instead"), M with Leonie already here, K, L and Q
 * after your own tap (Q: Leonie arrives four seconds in), N Leonie arriving four seconds in. D is the one frame a
 * picture must stay: it is the 600 ms between the tap and its answer.
 */
val IM_HERE_FRAMES: Set<String> = ('A'..'Q').map { "211$it" }.toSet() - "211D"

/**
 * SHOWUP-212's frames (Date 01 update), live like 211's. A the locked chat at 15:55, B the window open at 18:56, G your own
 * I'm here, J the chat open with Leonie's call-off request sent 17:39 (its buttons answer, as SHOWUP-215's), H your own
 * pending 19:30 and I your "I can't make it today" sent, D (`212D-end`) A scrolled to the end. The server's rules for the
 * link and the pill are mirrored in the demo itself, so suggesting a time from A takes the link away as the server would.
 */
val DATE_UPDATE_FRAMES: Set<String> = setOf("212A", "212B", "212G", "212J", "212H", "212I", "212D-end")

/**
 * SHOWUP-216's frames (Date 03 addendum 1), live on the demo date. A and A-partner the window open at 18:56 with the
 * Precise location is off sheet already up (the host seeds it: the OS's Precise switch is never faked, so the sheet
 * cannot come from a tap on a phone that has Precise on); A-partner has Leonie here already (`Scan {name}'s code`). B
 * the clock at 19:34 with Leonie here since 18:58 and this person not: the closed line, Scan and Open chat. C, the
 * location step, is a picture (it belongs to sign-up and Search).
 */
val ADDENDUM_FRAMES: Set<String> = setOf("216A", "216A-partner", "216B")

/**
 * SHOWUP-215's frames (Date 11, Call it off together), live on the demo date: A to L as the ticket letters them, each opening
 * on the real screen in its state with every tap working. Two more walk a recording: `215-agree` (B, Leonie agrees five
 * seconds in: both land on J) and `215-expire` (B, no answer: L five seconds in, as the meet-time job would write it).
 */
val CALL_OFF_FRAMES: Set<String> = ('A'..'L').map { "215$it" }.toSet() + setOf("215-agree", "215-expire")

/** Every frame id a launch can carry: Date 05's letters, and the tickets' prefixed ids. */
val DEV_LIVE_FRAMES: Set<String> =
    (ChangeSamples.LETTERS + ChangeSamples.UPDATE_FRAMES + ChatUpdateSamples.FRAMES + DateEndSamples.LETTERS.map { "213$it" } + CancelSamples.LETTERS.map { "214$it" } + PARTNER_END_FRAMES + MATCH_MATE_FRAMES + IM_HERE_FRAMES + DATE_UPDATE_FRAMES + ADDENDUM_FRAMES + CALL_OFF_FRAMES).toSet()

/**
 * Frames drawn after both were already confirmed (a scan or "{name} is here" earlier on): "You're both here" was seen
 * then, so the frame's in-memory Q slot starts marked and the frame opens on its own sheet, not under Q (Esma, 23 Dec
 * 2026: 213J opened on Q instead of Report a problem). 217C-chat met by a scan too, before its chat opens. 211Q is not
 * here: Leonie taps after the frame opens.
 */
val BOTH_HERE_SEEN_FRAMES: Set<String> = setOf("213D", "213J", "217C-chat", "218A", "218B")

/**
 * The deck a frame starts with, or null for a fresh shuffle. Only `201-long` is positioned: on ib_024. It goes in
 * the frame's own in-memory ledger, so the phone's real `su.icebreakers` slot is never touched by a demo.
 */
fun demoDeck(frame: String, dateId: String): com.showup.date.matchmate.Deck? {
    // 212's frames carry the question the sheet shows first (ib_017), as a real date's deck would hold one.
    if (frame in DATE_UPDATE_FRAMES) {
        val all = com.showup.date.matchmate.MatchMateSamples.ALL.map { it.id }
        return com.showup.date.matchmate.Deck(dateId, listOf("ib_017") + all.filter { it != "ib_017" }, 0)
    }
    if (frame != "201-long") return null
    val ids = com.showup.date.matchmate.MatchMateSamples.ALL.map { it.id }
    val order = listOf("ib_024") + ids.filter { it != "ib_024" }
    return com.showup.date.matchmate.Deck(dateId, order, 0)
}

fun demoLanding(frame: String): DemoLanding = when (frame) {
    "221A", "K" -> DemoLanding.TimePicker
    in ChatUpdateSamples.FRAMES -> DemoLanding.Chat
    "C", "221B", "221C", "221D", "221E", "221G", "221H", "217C-chat", "218C-chat" -> DemoLanding.Chat
    "215A", "215B", "215C", "215D", "215F", "215G", "215H", "215I", "215-agree", "215-expire" -> DemoLanding.Chat
    else -> DemoLanding.DateScreen
}

/** The chat frames drawn with no earlier message: the start grid (220 A to D), and the early card first (221 G). */
private val NO_SEED = setOf("220A", "220B", "220C", "220D", "221G")

/** The launch extra that opens a frame live: its id in [DEV_LIVE_FRAMES]. */
data class DevDateLaunch(val frame: String) {
    companion object {
        const val EXTRA_FRAME = "dev_date_frame"

        fun from(intent: android.content.Intent?): DevDateLaunch? =
            intent?.getStringExtra(EXTRA_FRAME)?.takeIf { it in DEV_LIVE_FRAMES }?.let(::DevDateLaunch)
    }
}

/** Holds one launch's demo for the Activity's whole life, so a rebuild (dark mode, font size) keeps its state. */
class DevDateDemoHolder(val demo: DevDateDemo) : androidx.lifecycle.ViewModel()

class DevDateDemo(
    val frame: String,
    private val clock: () -> Instant = Instant::now,
    /** Milliseconds a write takes: long enough to see the sending state, short enough to walk. */
    private val latencyMs: Long = 600,
) : DateStore, ChatStore, ChangeStore, ImHereStore, LocationFixReader, DateEndStore, CancelStore, CallOffStore, com.showup.date.matchmate.IceBreakerStore {

    private val start = clock()

    /** The sheet's clock for this frame: 15:55 while the chat is locked (I, 221F), past the 18:15 deadline in 221E. */
    private val kitNow: Instant = when (frame) {
        "I", "221F", "214A", "214B" -> DateSamples.A_NOW
        "221E" -> KIT_MEET.minusSeconds(29 * 60)
        // SHOWUP-213 (the kit's clocks): A and K at 18:56, inside I'm here's window and before the meet time; F, G and H at 19:14,
        // past meet + 10 where the guide's end button is open; the rest at 19:04. 214D is 25 minutes before the meet time, past the cutoff.
        "213A", "213K" -> KIT_MEET.minusSeconds(4 * 60)
        "213F", "213G", "213H" -> KIT_MEET.plusSeconds(14 * 60)
        "213B", "213C", "213D", "213E", "213I", "213J", "213L" -> KIT_MEET.plusSeconds(4 * 60)
        // SHOWUP-220: B inside I'm here's window, D past meet - 0:45, F just after the meet time.
        "220B" -> KIT_MEET.minusSeconds(4 * 60)
        "220D" -> KIT_MEET.minusSeconds(30 * 60)
        "220F" -> KIT_MEET.plusSeconds(2 * 60)
        "214D" -> KIT_MEET.minusSeconds(25 * 60)
        // SHOWUP-211: B is before the window (meet - 30), C, O and P after it (meet + 40), the rest inside it (meet - 5).
        "211B" -> KIT_MEET.minusSeconds(30 * 60)
        "211C", "211O", "211P" -> KIT_MEET.plusSeconds(40 * 60)
        in IM_HERE_FRAMES -> KIT_MEET.minusSeconds(5 * 60)
        // SHOWUP-212: A, H and D at 15:55 (chat locked), B and G at 18:56 (window open), I and J at 17:42 (the default).
        "212A", "212H", "212D-end" -> DateSamples.A_NOW
        "212B", "212G", "216A", "216A-partner" -> KIT_MEET.minusSeconds(4 * 60)
        // SHOWUP-218: the switch's own moment, meet + 2 h. SHOWUP-219 B and C: from the meet time (A keeps the default, before it).
        "218A", "218B", "218C", "218D", "218E", "218C-chat" -> KIT_MEET.plusSeconds(2 * 3600)
        "219B", "219C" -> KIT_MEET.plusSeconds(4 * 60)
        // SHOWUP-216 B: 19:34, four minutes after the window closed.
        "216B" -> KIT_MEET.plusSeconds(34 * 60)
        else -> DateSamples.B_NOW
    }
    /** The frames drawn with the chat still locked (nothing unlocked it yet, nothing could have been sent). */
    private val chatLocked = frame in setOf("I", "221F", "214A", "214B", "212A", "212H", "212D-end")
    private val shift: Duration = Duration.between(kitNow, start)

    /** A kit time, moved to today. */
    private fun kit(t: Instant): Instant = t.plus(shift)

    private var meetAt = kit(KIT_MEET)
    private var place: DatePlace = DateSamples.DATE.place!!
    private var timeWas: Instant? = null
    /** Leonie's availability ends at the kit's 22:00, so the last slot is 21:30. */
    private val availableUntil = kit(KIT_MEET.plusSeconds(3 * 3600))

    private val suggestions = mutableListOf<ChangeSuggestion>()
    private val clientIds = mutableMapOf<String, String>()
    private val messages = mutableListOf<ChatMessage>()
    /** Read up to two minutes ago: Leonie's earlier message is read, the one E and L show under her request is not. */
    private var readAt: Instant = start.minusSeconds(120)
    /**
     * The server's `coordinate_unlocked_at`: once the chat has opened it stays open, even when a later time is agreed.
     * Every frame but I and 221F is drawn with the chat open, so it has opened already (G's at the original 19:00).
     */
    private var unlockStamped = !chatLocked
    private var tutorialSeen = true
    /** Date 06's frames except K and Date 07's F are drawn after this person's own I'm here (SHOWUP-211). */
    private var myHereAt: Instant? =
        if (frame.startsWith("213") && frame != "213K" || frame in setOf("211K", "211L", "211Q", "212G", "217B", "217D", "217C-chat", "218A", "218B", "218C", "218C-chat", "219B")) start else null
    /** 217D: the tap on this phone is Leonie's "Leonie is here" (method `partner`), so a Yes from her draws D, not C. */
    private val myHereByPartner = frame == "217D"
    private var partnerArrivedAt: Instant? = when (frame) {
        "211M" -> start
        // SHOWUP-213 D and J: they met for a fact (a scan), so both are here.
        "213D", "213J", "217C-chat" -> start
        // SHOWUP-218: both here (A, B), or only Leonie (D).
        "218A", "218B", "218D" -> start
        // 216: Leonie's I'm here was stored at 18:52 (A-partner, as the 211 sheet's N) or 18:58 (B).
        "216A-partner" -> kit(KIT_MEET.minusSeconds(8 * 60))
        "216B" -> kit(KIT_MEET.minusSeconds(2 * 60))
        else -> null
    }
    /** N and Q: Leonie taps four seconds in, so the card and the both-here sheet appear by themselves. */
    private val partnerLate: Boolean = frame in setOf("211N", "211Q")
    /** E, F and G fail their first answer, so the sheet is seen and the retry walked. */
    private var failFix = frame == "211E" || frame == "211I"
    private var failTap: ImHereResult? = when (frame) {
        "211F" -> ImHereResult.Failed(CallFailure.Network)
        "211G" -> ImHereResult.Refused(ImHereRefusal.TooFar)
        else -> null
    }
    /** A scan or "Yes, {name} is here": they met for a fact. */
    private var met = frame == "213D" || frame == "213J" || frame == "217D" || frame == "217C-chat" || frame == "218A"
    /** 214G and 214H: the match cancelled on this person, so the first read is the outcome, with her message; H had tapped I'm here. */
    private var ended: EndedOutcome? =
        if (frame == "215J" || frame == "215K") {
            EndedOutcome(
                DEMO_DATE_ID, DateSamples.DATE.match.name, endedByYou = true, reason = OutcomeReason.CalledOff,
                youWereHere = frame == "215K", meetAt = kit(KIT_MEET),
            )
        } else if (frame == "215L") {
            EndedOutcome(
                DEMO_DATE_ID, DateSamples.DATE.match.name, endedByYou = true, reason = OutcomeReason.Cancelled,
                cancelEntry = CancelOrigin.CallOffExpired, meetAt = kit(KIT_MEET),
            )
        } else if (frame == "214G" || frame == "214H") {
            EndedOutcome(
                DEMO_DATE_ID, DateSamples.DATE.match.name, endedByYou = false, reason = OutcomeReason.Cancelled,
                cancelMessage = CancelSamples.SAMPLE_NOTE, youWereHere = frame == "214H",
            )
        } else null
    private var endSeen = false
    private var gone = false
    private fun calledOffOutcome(youHere: Boolean) = EndedOutcome(
        DEMO_DATE_ID, DateSamples.DATE.match.name, endedByYou = true, reason = OutcomeReason.CalledOff,
        youWereHere = youHere, matchAgain = matchAgainAnswer, meetAt = meetAt,
    )
    private var discomfortFlagged = false

    /** Why Cancel my date is gone for good: the server sets it on the first own time suggestion or "I can't make it today". */
    private var cancelGone: CancelLinkGone? = when (frame) {
        "212H" -> CancelLinkGone.SuggestedTime
        "212I" -> CancelLinkGone.CantMakeIt
        else -> null
    }

    /** J: Leonie asked at 17:39 to call the date off together; no answer by the meet time counts as her cancel. */
    private var callOff: CallOff? = when (frame) {
        "212J", "215D", "215E" -> CallOff(sentAt = kit(KIT_MEET.minusSeconds(81 * 60)), deadline = kit(KIT_MEET))
        // B: your own request, open. F and G and H: Leonie kept the date. I: you kept it when she asked.
        "215B", "215-agree", "215-expire" -> CallOff(kit(KIT_MEET.minusSeconds(81 * 60)), kit(KIT_MEET), requestedByYou = true)
        "215F", "215G", "215H" -> CallOff(kit(KIT_MEET.minusSeconds(81 * 60)), kit(KIT_MEET), requestedByYou = true, status = CallOffStatus.Kept, answeredAt = kit(KIT_MEET.minusSeconds(70 * 60)))
        "215I" -> CallOff(kit(KIT_MEET.minusSeconds(81 * 60)), kit(KIT_MEET), status = CallOffStatus.Kept, answeredAt = kit(KIT_MEET.minusSeconds(70 * 60)))
        else -> null
    }

    /** Date 11's answers to Match again, by this person; the outcome carries them back, as the server's does. */
    private var matchAgainAnswer: MatchAnswer? = null

    /** 215H: the first Cancel my date from G fails, so H is seen and the retry walked. */
    private var failCallOffCancel = frame == "215H"

    /** The seconds into `215-agree` and `215-expire` at which Leonie answers (or the meet-time job runs). */
    private val leonieActsAt: Instant? = if (frame == "215-agree" || frame == "215-expire") start.plusSeconds(5) else null

    /** `cant_make_it` wins when both happened; a later suggestion never downgrades it. */
    private fun markGone(cause: CancelLinkGone) {
        if (cancelGone != CancelLinkGone.CantMakeIt) cancelGone = cause
    }
    private var nextId = 0

    // The failure frames fail once, so the retry is walked too.
    private var failSuggest = frame == "K"
    private var failAgree = frame == "L"
    /** J's end and E's cancel fail once, so the retry is walked too. */
    private var failEnd = frame == "213H"
    private var failCancel = frame == "214E"

    init {
        if (!chatLocked && frame !in NO_SEED) messages += ChangeSamples.SEED.copy(sentAt = kit(ChangeSamples.SEED.sentAt))
        // E and L draw her running-late message, unread, under the request (ChangeSamples.E_DATE). 221F's chat is still
        // locked, so nothing could have been sent yet.
        if (frame in setOf("E", "L")) {
            messages += ChatMessage("demo-unread", ChatReason.RunningLate, DateSamples.UNREAD_BODY, fromYou = false, sentAt = start.minusSeconds(60), read = null)
        }
        // I: your own "I can't make it today", sent at 17:40. J: Leonie's, sent 17:39 with the call-off request.
        if (frame == "212I") {
            messages += ChatMessage("demo-cant", ChatReason.CantMakeIt, ChatReason.CantMakeIt.label, fromYou = true, sentAt = kit(KIT_MEET.minusSeconds(80 * 60)), read = false)
        }
        if (frame == "212J") {
            messages += ChatMessage("demo-cant-leonie", ChatReason.CantMakeIt, com.showup.chat.ChatSamples.MATCH_CANT_MAKE_IT, fromYou = false, sentAt = kit(KIT_MEET.minusSeconds(81 * 60)), read = null)
        }
        // SHOWUP-215: your own "I can't make it today" (A, B, F, G, H and the two walks), or Leonie's (C, D, E, I).
        if (frame in setOf("220E", "215A", "215B", "215F", "215G", "215H", "215-agree", "215-expire")) {
            messages += ChatMessage("demo-cant", ChatReason.CantMakeIt, CALL_OFF_CANT_MAKE_IT, fromYou = true, sentAt = kit(KIT_MEET.minusSeconds(82 * 60)), read = false)
        }
        if (frame in setOf("215C", "215D", "215E", "215I")) {
            messages += ChatMessage("demo-cant-leonie", ChatReason.CantMakeIt, com.showup.chat.ChatSamples.MATCH_CANT_MAKE_IT, fromYou = false, sentAt = kit(KIT_MEET.minusSeconds(82 * 60)), read = null)
        }
        when (frame) {
            "212H" -> suggestions += ChangeSamples.MINE_TIME.moved()
            "C" -> suggestions += ChangeSamples.MINE_TIME.moved()
            "D" -> suggestions += ChangeSamples.MINE_TIME.moved()
            "221C" -> suggestions += ChangeSamples.YOU_KEPT.moved()
            "221D" -> suggestions += ChangeSamples.THEY_KEPT.moved()
            "221G" -> suggestions += ChangeSamples.EARLY_TIME.moved()
            "221H" -> suggestions += ChangeSamples.RETIRED_PLACE.moved()
            "E", "221B", "221F", "L" -> suggestions += ChangeSamples.THEIRS_TIME.moved()
            "G" -> {
                suggestions += ChangeSamples.MINE_TIME.moved().copy(status = ChangeStatus.Agreed, answeredAt = start.minusSeconds(60))
                timeWas = meetAt
                meetAt = kit(ChangeSamples.SLOTS[1])
            }
            "221E" -> suggestions += ChangeSamples.EXPIRED_TIME.moved()
        }
    }

    private fun ChangeSuggestion.moved() = copy(
        time = time?.let(::kit),
        wasTime = kit(wasTime),
        deadline = kit(deadline),
        createdAt = kit(createdAt),
        answeredAt = answeredAt?.let(::kit),
        expiredAt = expiredAt?.let(::kit),
        expiredBindingTime = expiredBindingTime?.let(::kit),
        messagingOpenedAt = messagingOpenedAt?.let(::kit),
    )

    private fun id(prefix: String) = "demo-$prefix-${nextId++}"

    // ── the rules the server applies on every read ──────────────────────────────────────────

    private val cutoff: Instant get() = meetAt.minusSeconds(45 * 60)
    private val unlockAt: Instant get() = meetAt.minusSeconds(90 * 60)
    private val committed: Boolean get() = myHereAt != null

    /** The server's `change_allowed`: before meet - 0:45, nobody here, a later slot left. */
    private fun allowed(now: Instant) = now.isBefore(cutoff) && !committed && partnerArrivedAt == null && slots().isNotEmpty()

    /** Every 15 minutes after the binding time, until 30 minutes before Leonie's availability ends. */
    private fun slots(): List<Instant> =
        generateSequence(meetAt.plusSeconds(15 * 60)) { it.plusSeconds(15 * 60) }
            .takeWhile { !it.isAfter(availableUntil.minusSeconds(30 * 60)) }
            .toList()

    /** The expiry job: an open suggestion past its deadline expires, with the binding values then. */
    private fun expireDue(now: Instant) {
        suggestions.replaceAll {
            if (it.status == ChangeStatus.Pending && !now.isBefore(it.deadline)) expired(it, it.deadline) else it
        }
    }

    private fun expired(s: ChangeSuggestion, at: Instant) = s.copy(
        status = ChangeStatus.Expired, expiredAt = at, expiredBindingTime = meetAt,
    )

    private fun pending() = suggestions.filter { it.status == ChangeStatus.Pending }

    private fun dateNow(now: Instant): ActiveDate {
        val pending = pending()
        val theirs = messages.filter { !it.fromYou && it.sentAt.isAfter(readAt) }
        if (!now.isBefore(unlockAt)) unlockStamped = true
        return DateSamples.DATE.copy(
            id = DEMO_DATE_ID,
            meetAt = meetAt,
            meetDay = "today",
            unlockAt = unlockAt,
            // The chat opens at meet − 1:30 and only then: an I'm here never opens it (SHOWUP-211 R4).
            coordinateOpen = unlockStamped,
            place = place,
            unread = theirs.lastOrNull()?.let { DateUnread(theirs.size, it.reason, it.body, it.sentAt) },
            chatTutorialSeen = tutorialSeen,
            endsEnabled = true,
            change = DateChange(slots(), timeWas, pending),
            changeRequest = pending.filter { !it.byYou }.minByOrNull { it.deadline },
            imHere = imHere(now),
            changeAllowed = allowed(now),
            cancelLinkGone = cancelGone,
            callOff = callOff,
            // The server's rule: the sender of "I can't make it today", no request yet, the chat open, before the meet time.
            canCallOff = callOff == null && unlockStamped && now.isBefore(meetAt) &&
                messages.any { it.reason == ChatReason.CantMakeIt && it.fromYou && !it.failed },
        )
    }

    /** The viewer's `imHere` block, as the server builds it: the two facts, `met`, the window on the server's clock. */
    private fun imHere(now: Instant): ImHere {
        val state = when {
            myHereAt == null -> ImHereState.None
            partnerArrivedAt == null -> ImHereState.You
            else -> ImHereState.Both
        }
        val opens = opensAt(meetAt)
        val closes = closesAt(meetAt)
        return ImHere(
            state = state,
            met = met,
            window = windowAt(opens, closes, now),
            opensAt = opens,
            closesAt = closes,
            partnerHere = partnerArrivedAt != null,
            partnerHereAt = partnerArrivedAt,
            // Q's question once both are here: one of Date 10's seed, as the server derives one per person.
            iceBreakerId = if (state == ImHereState.Both) com.showup.date.matchmate.MatchMateSamples.ALL.firstOrNull()?.id else null,
        )
    }

    private fun agreed(s: ChangeSuggestion, now: Instant): ChangeSuggestion {
        s.time?.let {
            if (timeWas == null) timeWas = meetAt
            meetAt = it
        }
        val done = s.copy(status = ChangeStatus.Agreed, answeredAt = now)
        suggestions.replaceAll { if (it.id == s.id) done else it }
        return done
    }

    /** The receiver keeps the original: the suggestion closes, the binding time stays. */
    private fun kept(s: ChangeSuggestion, now: Instant): ChangeSuggestion {
        val done = s.copy(status = ChangeStatus.Kept, answeredAt = now)
        suggestions.replaceAll { if (it.id == s.id) done else it }
        return done
    }

    /** A new suggestion replaces the open one, from either side (one is open at a time, the newest). */
    private fun add(byYou: Boolean, time: Instant, now: Instant): ChangeSuggestion {
        suggestions.replaceAll {
            if (it.status == ChangeStatus.Pending) it.copy(status = ChangeStatus.Replaced) else it
        }
        val s = ChangeSuggestion(
            id = id("s"), kind = ChangeKind.Time, byYou = byYou, time = time, place = null,
            wasTime = meetAt, wasPlaceName = null,
            deadline = cutoff, createdAt = now,
        )
        suggestions += s
        return s
    }

    private fun <T> locked(block: (Instant) -> T): T = synchronized(this) {
        val now = clock()
        expireDue(now)
        if (leonieActsAt != null && !now.isBefore(leonieActsAt) && callOff?.status == CallOffStatus.Open && !over) {
            if (frame == "215-agree") {
                ended = calledOffOutcome(committed)
                endSeen = false
            } else {
                ended = EndedOutcome(
                    DEMO_DATE_ID, DateSamples.DATE.match.name, endedByYou = true, reason = OutcomeReason.Cancelled,
                    cancelEntry = CancelOrigin.CallOffExpired, meetAt = meetAt,
                )
                endSeen = false
            }
        }
        if (partnerLate && partnerArrivedAt == null && !now.isBefore(start.plusSeconds(4))) partnerArrivedAt = start.plusSeconds(4)
        block(now)
    }

    // ── DateStore ───────────────────────────────────────────────────────────────────────────

    override suspend fun active(zone: String): Outcome<DateRead> {
        delay(latencyMs / 3)
        return Outcome.Ok(
            locked { now ->
                when {
                    gone -> DateRead.None
                    ended != null -> if (endSeen) DateRead.None else DateRead.Ended(ended!!)
                    else -> DateRead.Active(dateNow(now))
                }
            },
        )
    }

    override suspend fun partnerProfile(zone: String): Outcome<SearchProfile> {
        delay(latencyMs / 3)
        return Outcome.Ok(SearchSamples.FULL)
    }

    override suspend fun createTestDate(minutes: Int): Result<Boolean> = Result.success(
        locked { now ->
            meetAt = now.plusSeconds(minutes * 60L)
            place = DateSamples.DATE.place!!
            timeWas = null
            suggestions.clear()
            messages.clear()
            myHereAt = null
            partnerArrivedAt = null
            met = false
            unlockStamped = false
            ended = null
            endSeen = false
            gone = false
            discomfortFlagged = false
            true
        },
    )

    override suspend fun messageFromMatch(reason: ChatReason?, body: String): Result<Boolean> = Result.success(
        locked { now ->
            messages += ChatMessage(id("m"), reason, body, fromYou = false, sentAt = now, read = null)
            true
        },
    )

    override suspend fun endTestDate(): Result<Boolean> = Result.success(locked { gone = true; true })

    override suspend fun partnerCancels(): Result<Boolean> = Result.success(
        locked {
            if (over) return@locked false
            // The message and the I'm here are the server's: the canceller's words, and whether THIS person had tapped.
            ended = EndedOutcome(
                DEMO_DATE_ID, DateSamples.DATE.match.name, endedByYou = false, reason = OutcomeReason.Cancelled,
                cancelMessage = CancelSamples.SAMPLE_NOTE, youWereHere = committed,
            )
            endSeen = false
            true
        },
    )

    override suspend fun partnerEnds(reason: EndReason): Result<Boolean> = Result.success(
        locked { now ->
            if (over) return@locked false
            // The server has her tap I'm here first for the two problem reasons, so her card stands behind it.
            if (reason != EndReason.Met) partnerArrivedAt = partnerArrivedAt ?: now
            ended = EndedOutcome(
                DEMO_DATE_ID, DateSamples.DATE.match.name, endedByYou = false,
                reason = when (reason) {
                    EndReason.Met -> OutcomeReason.Met
                    EndReason.PartnerNoShow -> OutcomeReason.PartnerNoShow
                    EndReason.Uncomfortable -> OutcomeReason.Uncomfortable
                },
                // What the real server sends the match of a Date 06 end, so the app's routing reaches Date 08.
                // The server's table (Date 08): from the facts, this phone's I'm here and how it came.
                partnerScreen = when (reason) {
                    EndReason.Met -> if (myHereAt != null && myHereByPartner) PartnerScreen.ConfirmedYou else PartnerScreen.EndedMet
                    EndReason.PartnerNoShow -> if (myHereAt != null) PartnerScreen.EndedDidntFind else PartnerScreen.EndedNotConfirmed
                    EndReason.Uncomfortable -> PartnerScreen.EndedUncomfortable
                },
                metConfirmed = met,
            )
            endSeen = false
            true
        },
    )

    override suspend fun timesOut(): Result<Boolean> = Result.success(
        locked {
            if (over) return@locked false
            // What the server's +2 h switch writes: no ender, the case from the two facts, the meet time for `{meet}`.
            val case = when {
                met -> EndCase.Met
                myHereAt != null && partnerArrivedAt != null -> EndCase.Both
                myHereAt != null -> EndCase.You
                partnerArrivedAt != null -> EndCase.Other
                else -> EndCase.None
            }
            ended = EndedOutcome(
                DEMO_DATE_ID, DateSamples.DATE.match.name, endedByYou = false,
                reason = OutcomeReason.TimedOut, partnerScreen = PartnerScreen.DateTimedOut, meetAt = meetAt, endCase = case,
            )
            endSeen = false
            true
        },
    )

    override suspend fun accountGone(): Result<Boolean> = Result.success(
        locked { now ->
            if (over) return@locked false
            val case = if (now.isBefore(meetAt)) EndCase.GoneBeforeMeet else if (myHereAt != null) EndCase.GoneHere else EndCase.GoneNotHere
            ended = EndedOutcome(
                DEMO_DATE_ID, DateSamples.DATE.match.name, endedByYou = false,
                reason = OutcomeReason.AccountGone, partnerScreen = PartnerScreen.DatePartnerAccountGone, meetAt = meetAt, endCase = case,
            )
            endSeen = false
            true
        },
    )

    /** The chat-read stamp: the card N is cleared by the phone (SHOWUP-211), so nothing here changes. */
    override suspend fun markArrivalSeen(dateId: String) = Unit

    override suspend fun partnerChecksIn(): Result<Boolean> = Result.success(
        locked { now ->
            partnerArrivedAt = partnerArrivedAt ?: now
            true
        },
    )

    override suspend fun matchSuggests(): Result<Boolean> = Result.success(
        locked { now ->
            if (!allowed(now)) return@locked false
            add(byYou = false, time = slots().let { it.getOrNull(1) ?: it.first() }, now = now)
            true
        },
    )

    override suspend fun matchKeeps(): Result<Boolean> = Result.success(
        locked { now ->
            val mine = pending().firstOrNull { it.byYou } ?: return@locked false
            kept(mine, now)
            true
        },
    )

    override suspend fun matchAgrees(): Result<Boolean> = Result.success(
        locked { now ->
            val mine = pending().filter { it.byYou }.minByOrNull { it.deadline } ?: return@locked false
            agreed(mine, now)
            true
        },
    )

    override suspend fun expireSuggestions(): Result<Boolean> = Result.success(
        locked { now ->
            suggestions.replaceAll { if (it.status == ChangeStatus.Pending) expired(it, now) else it }
            true
        },
    )

    // ── ChatStore ───────────────────────────────────────────────────────────────────────────

    override suspend fun thread(dateId: String): Outcome<List<ChatMessage>> {
        delay(latencyMs / 3)
        return Outcome.Ok(locked { messages.sortedBy { it.sentAt } })
    }

    override suspend fun send(dateId: String, reason: ChatReason?, body: String, clientId: String): Outcome<ChatMessage> {
        delay(latencyMs)
        return Outcome.Ok(
            locked { now ->
                messages.firstOrNull { it.clientId == clientId }
                    ?: ChatMessage(id("m"), reason, body.trim(), fromYou = true, sentAt = now, read = false, clientId = clientId)
                        .also {
                            messages += it
                            if (reason == ChatReason.CantMakeIt) markGone(CancelLinkGone.CantMakeIt)
                        }
            },
        )
    }

    override suspend fun markRead(dateId: String) {
        locked { now -> readAt = now }
    }

    override suspend fun markTutorialSeen(dateId: String) {
        locked { tutorialSeen = true }
    }

    override suspend fun markEndSeen(dateId: String) {
        locked { endSeen = true }
    }

    // ── DateEndStore and CancelStore: the server's refusals, then the outcome the next read reports ──

    /** The date is over for both, by [reason]; the next `active` read says how, until it is seen. */
    private fun finish(reason: OutcomeReason): EndedOutcome {
        val outcome = EndedOutcome(DEMO_DATE_ID, DateSamples.DATE.match.name, endedByYou = true, reason = reason)
        ended = outcome
        endSeen = false
        return outcome
    }

    private val over: Boolean get() = gone || ended != null

    override suspend fun end(dateId: String, reason: EndReason, entry: EndEntry): EndDateResult {
        delay(latencyMs)
        return locked { now ->
            when {
                over -> EndDateResult.Refused("date_not_active")
                failEnd -> {
                    failEnd = false
                    EndDateResult.Failed(CallFailure.Network)
                }
                // The server's order (SHOWUP-213 R5): not active, then no I'm here of your own, then the reason's own rule.
                !committed -> EndDateResult.Refused("not_checked_in")
                reason == EndReason.Met && now.isBefore(meetAt) -> EndDateResult.Refused("before_meet")
                reason == EndReason.PartnerNoShow && met -> EndDateResult.Refused("met_for_a_fact")
                reason == EndReason.PartnerNoShow && now.isBefore(meetAt.plusSeconds(10 * 60)) -> EndDateResult.Refused("before_no_show_time")
                else -> EndDateResult.Ended(
                    finish(
                        when (reason) {
                            EndReason.Met -> OutcomeReason.Met
                            EndReason.PartnerNoShow -> OutcomeReason.PartnerNoShow
                            EndReason.Uncomfortable -> OutcomeReason.Uncomfortable
                        },
                    ),
                )
            }
        }
    }

    override suspend fun flagDiscomfort(dateId: String): Result<Boolean> = Result.success(
        locked { discomfortFlagged = true; true },
    )

    override suspend fun cancel(dateId: String, message: String): CancelResult {
        delay(latencyMs)
        return locked {
            when {
                // The server's order (SHOWUP-214 R3): not active, I'm here, the link gone for good; then the message's own rule (a 400).
                over -> CancelResult.Refused("date_not_active")
                committed -> CancelResult.Refused("checked_in")
                cancelGone != null -> CancelResult.Refused("cancel_link_gone")
                message.trim().length !in 20..300 -> CancelResult.Failed(CallFailure.Server)
                failCancel -> {
                    failCancel = false
                    CancelResult.Failed(CallFailure.Network)
                }
                else -> CancelResult.Cancelled(finish(OutcomeReason.Cancelled))
            }
        }
    }

    override suspend fun cancelFromCallOff(dateId: String, message: String): CancelResult {
        delay(latencyMs)
        return locked {
            when {
                over -> CancelResult.Refused("date_not_active")
                failCallOffCancel -> {
                    failCallOffCancel = false
                    CancelResult.Failed(CallFailure.Network)
                }
                else -> CancelResult.Cancelled(finish(OutcomeReason.Cancelled).also { callOff = null })
            }
        }
    }

    // ── CallOffStore (SHOWUP-215): the server's rules, mirrored loosely ──────────────────────

    override suspend fun request(dateId: String): CallOffResult {
        delay(latencyMs)
        return locked { now ->
            when {
                over -> CallOffResult.Refused("date_not_active")
                callOff != null -> CallOffResult.Refused("call_off_exists")
                !now.isBefore(meetAt) -> CallOffResult.Refused("call_off_closed")
                messages.none { it.reason == ChatReason.CantMakeIt && it.fromYou } -> CallOffResult.Refused("call_off_not_sender")
                else -> CallOffResult.Request(CallOff(now, meetAt, requestedByYou = true).also { callOff = it })
            }
        }
    }

    override suspend fun answer(dateId: String, answer: CallOffAnswerKind, entry: AnswerEntry): CallOffResult {
        delay(latencyMs)
        return locked { now ->
            val c = callOff
            when {
                over -> CallOffResult.Refused("date_not_active")
                c == null -> CallOffResult.Refused("call_off_not_found")
                c.requestedByYou -> CallOffResult.Refused("call_off_requester")
                c.status != CallOffStatus.Open -> CallOffResult.Refused("call_off_answered")
                !now.isBefore(meetAt) -> CallOffResult.Refused("call_off_expired")
                answer == CallOffAnswerKind.Keep -> CallOffResult.Request(c.copy(status = CallOffStatus.Kept, answeredAt = now).also { callOff = it })
                else -> CallOffResult.Ended(calledOffOutcome(committed).also { ended = it; endSeen = false; callOff = null })
            }
        }
    }

    override suspend fun matchAgain(dateId: String, answer: MatchAnswer): Boolean {
        delay(latencyMs / 3)
        locked { matchAgainAnswer = answer }
        return true
    }

    // ── ChangeStore ─────────────────────────────────────────────────────────────────────────

    override suspend fun suggest(dateId: String, request: SuggestRequest): SuggestResult {
        delay(latencyMs)
        return locked { now ->
            clientIds[request.clientId]?.let { sent -> suggestions.firstOrNull { it.id == sent }?.let { return@locked SuggestResult.Sent(it) } }
            if (!allowed(now)) return@locked SuggestResult.Stale
            if (failSuggest) {
                failSuggest = false
                return@locked SuggestResult.Failed(CallFailure.Network)
            }
            // Suggest another answers one suggestion: refused once that one is settled.
            if (request.answersId != null && pending().none { it.id == request.answersId }) return@locked SuggestResult.Stale
            if (request.time !in slots()) return@locked SuggestResult.Stale
            val s = add(byYou = true, time = request.time, now = now)
            clientIds[request.clientId] = s.id
            markGone(CancelLinkGone.SuggestedTime)
            SuggestResult.Sent(s)
        }
    }

    override suspend fun agree(dateId: String, suggestionId: String, surface: AgreeSurface): AnswerResult {
        delay(latencyMs)
        return locked { now ->
            val s = suggestions.firstOrNull { it.id == suggestionId }
            if (s?.status == ChangeStatus.Agreed && !s.byYou) return@locked AnswerResult.Done(s)
            if (s == null || s.status != ChangeStatus.Pending || s.byYou) return@locked AnswerResult.Stale
            if (failAgree) {
                failAgree = false
                return@locked AnswerResult.Failed(CallFailure.Network)
            }
            AnswerResult.Done(agreed(s, now))
        }
    }

    override suspend fun keep(dateId: String, suggestionId: String): AnswerResult {
        delay(latencyMs)
        return locked { now ->
            val s = pending().firstOrNull { it.id == suggestionId && !it.byYou } ?: return@locked AnswerResult.Stale
            AnswerResult.Done(kept(s, now))
        }
    }

    override suspend fun suggestions(dateId: String): Outcome<List<ChangeSuggestion>> {
        delay(latencyMs / 3)
        return Outcome.Ok(locked { now -> suggestions.map { it.copy(messagingOpenedAt = it.messagingOpenedAt ?: openedAt(it, now)) }.sortedBy { it.createdAt } })
    }

    /** The server's `messagingOpenedAt`: made before meet - 1:30 and still open at that moment. */
    private fun openedAt(s: ChangeSuggestion, now: Instant): Instant? {
        val opens = s.wasTime.minusSeconds(90 * 60)
        val settled = s.answeredAt ?: s.expiredAt
        return opens.takeIf {
            chatLocked && s.kind == ChangeKind.Time && s.status != ChangeStatus.Replaced &&
                s.createdAt < opens && now >= opens && (settled == null || settled >= opens)
        }
    }

    // ── ImHereStore and the fix (SHOWUP-211) ─────────────────────────────────────────────────

    /** The tap: refused outside the window on the demo's clock; the demo stands at the meeting point, so never too far. */
    override suspend fun tap(dateId: String, fix: LocationFix, entry: ImHereEntry, clientTime: Instant, clientId: String): ImHereResult {
        delay(latencyMs)
        synchronized(this) { failTap?.also { failTap = null } }?.let { return it }
        return locked { now ->
            when {
                over -> ImHereResult.Refused(ImHereRefusal.NotActive)
                myHereAt == null && windowAt(opensAt(meetAt), closesAt(meetAt), now) != ImHereWindow.Open ->
                    ImHereResult.Refused(ImHereRefusal.OutsideWindow)
                else -> {
                    myHereAt = myHereAt ?: now
                    ImHereResult.Stored(imHere(now))
                }
            }
        }
    }

    override suspend fun code(dateId: String): CodeResult {
        delay(latencyMs / 3)
        return locked { if (over) CodeResult.Refused(ImHereRefusal.NotActive) else CodeResult.Issued(DEMO_CODE, meetAt.plusSeconds(2 * 3600)) }
    }

    /** Leonie's code ([DEMO_PARTNER_CODE]) confirms both and `met`; anything else is not her code for tonight. */
    override suspend fun scan(dateId: String, code: String): ImHereResult {
        delay(latencyMs)
        return locked { now ->
            when {
                over -> ImHereResult.Refused(ImHereRefusal.NotActive)
                code != DEMO_PARTNER_CODE -> ImHereResult.Refused(ImHereRefusal.BadCode)
                else -> {
                    myHereAt = myHereAt ?: now
                    partnerArrivedAt = partnerArrivedAt ?: now
                    met = true
                    ImHereResult.Stored(imHere(now))
                }
            }
        }
    }

    override suspend fun confirmPartner(dateId: String): ImHereResult {
        delay(latencyMs)
        return locked { now ->
            when {
                over -> ImHereResult.Refused(ImHereRefusal.NotActive)
                myHereAt == null -> ImHereResult.Refused(ImHereRefusal.NotYetHere)
                else -> {
                    partnerArrivedAt = partnerArrivedAt ?: now
                    met = true
                    ImHereResult.Stored(imHere(now))
                }
            }
        }
    }

    /** Standing at the meeting place: the demo has no phone location to read. */
    override suspend fun fix(): LocationFix? {
        delay(latencyMs)
        if (synchronized(this) { failFix.also { failFix = false } }) return null
        return LocationFix(CAFE_KRONE_LAT, CAFE_KRONE_LNG, 12.0)
    }

    /** Match Mate (SHOWUP-201): the seed's 40 questions, as the server would return them. */
    override suspend fun list(): Outcome<List<com.showup.date.matchmate.IceBreaker>> = when (frame) {
        "201-three" -> Outcome.Ok(com.showup.date.matchmate.MatchMateSamples.ALL.take(3))
        "201-none" -> Outcome.Failed(CallFailure.Network)
        else -> Outcome.Ok(com.showup.date.matchmate.MatchMateSamples.ALL)
    }

    companion object {
        const val DEMO_DATE_ID = "demo-date"

        /** This phone's code, as the demo server issues it (the shape of a real one). */
        const val DEMO_CODE = "AQ5kZW1vLWRhdGUtMDAwMDAxdXNlci0wMDAwMDF4eHh4eHh4eHgAAAGVk1Oq8Kq4yN2Ze0Q"

        /** Leonie's code: the one a scan on the demo accepts. */
        const val DEMO_PARTNER_CODE = "AQ5kZW1vLWRhdGUtMDAwMDAybGVvbmllLTAwMDAwMnh4eHh4eHgAAAGVk1Oq8Kq4yN2Ze0Q"

        /** What this stand-in server says a cancel costs; the apps only ever show the number a server sends. */

        /** The body of the demo person's "I can't make it today" (the cancel message must be 20 to 300 characters). */
        const val CALL_OFF_CANT_MAKE_IT = "I'm so sorry, something came up and I can't make it today."

        /** The kit's binding meet time, 19:00 Berlin on the sample day. */
        private val KIT_MEET: Instant = DateSamples.DATE.meetAt

        private const val CAFE_KRONE_LAT = 52.5008
        private const val CAFE_KRONE_LNG = 13.4194
    }
}
