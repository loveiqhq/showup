//  DevDateDemo.swift
//  ShowUp · an in-memory date server, so Date 05's frames open live on a phone with no backend (debug only)
//
//  The Swift twin of `dev/DevDateDemo.kt`. The States page draws every frame as a still picture: right pixels, nothing
//  wired. Date 05's frames are a flow -- pick a time, suggest it, agree, tap I'm here -- and a picture of a flow reads as
//  a broken app. This stands in for the date, chat, change and I'm here calls so each frame opens in its state with every
//  tap working: the real host routing, the real models, only the server swapped, as `DevCheckInStore` does.
//
//  The values are the kit's (ChangeSamples): Leonie, Cafe Krone, the slots. The TIMES are the kit's
//  moved to today: the sheet's clock (17:42, or 15:55 while the chat is locked) is now, so 19:00 is 1h18 away and every
//  rule that counts from the clock -- the unlock, the 45-minute cutoff, the expiry -- runs for real.
//
//  DEBUG BUILDS ONLY. The whole file is inside `#if DEBUG`. The rules are the server's (`change-suggestions.service.ts`),
//  mirrored loosely.

#if DEBUG
import Foundation

/// Where a frame opens once its date is read: the screen the sheet draws it on.
enum DemoLanding: Equatable { case dateScreen, chat, timePicker }

func demoLanding(_ frame: String) -> DemoLanding {
    switch frame {
    case "221A", "K": return .timePicker
    case "220A", "220B", "220C", "220D", "220E", "220F": return .chat
    case "C", "221B", "221C", "221D", "221E", "221G", "221H", "217C-chat", "218C-chat": return .chat
    // SHOWUP-215: A to D and F to I are the chat; E is the Date screen, J to L land on their outcome by the app's own routing.
    case "215A", "215B", "215C", "215D", "215F", "215G", "215H", "215I", "215-agree", "215-expire": return .chat
    default: return .dateScreen
    }
}

/// The chat frames drawn with no earlier message: the start grid (220 A to D), and the early card first (221 G).
/// Android's `NO_SEED`.
private let noSeed: Set<String> = ["220A", "220B", "220C", "220D", "221G"]

/// SHOWUP-217's frames (Date 08, A to E): the demo date is opened with this phone's I'm here as the frame needs it, then
/// Leonie ends it with the frame's reason, so the screen is reached by the app's own routing -- the same call as the
/// developer menu's. `217C-chat` waits in the chat and lets her end it three seconds later: the chat's poll finds it and
/// the screen switches live, as it would for a real match. Android's `DemoPartnerEnd`.
struct DemoPartnerEnd: Equatable, Sendable {
    /// Nil: nobody ends it, the +2 h switch (SHOWUP-218, Date 09) or Leonie's blocked account (SHOWUP-219, Date 12) does.
    let reason: EndReason?
    let afterMs: Int
    var accountGone = false

    var timesOut: Bool { reason == nil && !accountGone }
}

/// 218: Date 09's A to E, and C landing in the chat. 219: Date 12's A to C. The demo date holds the facts; the case follows.
let partnerEndFrames: Set<String> = ["217A", "217B", "217C", "217D", "217E", "217C-chat",
                                     "218A", "218B", "218C", "218D", "218E", "218C-chat", "219A", "219B", "219C"]

func demoPartnerEnd(_ frame: String) -> DemoPartnerEnd? {
    switch frame {
    // A: you never tapped. B: you had tapped. C: Yes, we met. D: Leonie confirmed you ("Leonie is here"), then ended it.
    // E: uncomfortable.
    case "217A", "217B": return DemoPartnerEnd(reason: .partnerNoShow, afterMs: 0)
    case "217C", "217D": return DemoPartnerEnd(reason: .met, afterMs: 0)
    case "217E": return DemoPartnerEnd(reason: .uncomfortable, afterMs: 0)
    case "217C-chat": return DemoPartnerEnd(reason: .met, afterMs: 3_000)
    // SHOWUP-218: the switch lands on the Date screen at once, or three seconds into the chat (the draft goes).
    case "218A", "218B", "218C", "218D", "218E": return DemoPartnerEnd(reason: nil, afterMs: 0)
    case "218C-chat": return DemoPartnerEnd(reason: nil, afterMs: 3_000)
    // SHOWUP-219: Leonie's account is blocked.
    case "219A", "219B", "219C": return DemoPartnerEnd(reason: nil, afterMs: 0, accountGone: true)
    default: return nil
    }
}

/// What the host does after landing so a SHOWUP-213 or 214 frame shows its sheet at its step. Each is one call on the
/// real models (`DateEndModel`, `CancelModel`), the call the same tap makes: no second code path. Android's `DemoStep`.
enum DemoStep: Equatable, Sendable {
    case openWrap, openReport, pickMet, pickNoShow, pickUncomfortable, confirmWait, openCancel, typeNote, confirmCancel
    /// SHOWUP-215: Cancel my date on the declined call-off card (G), and Cancel my date inside its sheet (H).
    case openCallOffCancel, confirmCallOffCancel
    /// SHOWUP-220 C and D: the tap on the chip.
    case pickCantMakeIt
}

/// What 214 B, E and F type into the sheet (68 units), so E's Cancel my date is enabled.
let demoTypedNote = "I'm so sorry — my daughter got sick and I need to stay home tonight."
/// Esma's reference sample (113 units): the message the ended seeds (214 G and H) quote.
let demoCancelNote = "I'm so sorry — my daughter got sick and I need to stay home tonight. I was really looking forward to meeting you."


/// The steps a frame performs, in order, once its date is read; empty for a frame that is the Date screen itself.
func demoSteps(_ frame: String) -> [DemoStep] {
    switch frame {
    // B, D (met for a fact: straight to Thanks), E to H: End date, then the picks. C is B's Yes.
    case "213B", "213D": return [.openWrap]
    case "213C": return [.openWrap, .pickMet]
    case "213E", "213F": return [.openWrap, .pickNoShow]
    case "213G", "213H": return [.openWrap, .pickNoShow, .confirmWait]
    // K is Report before your own I'm here: either option leads to Date 03's `Tap I'm here first`.
    case "213K": return [.openReport, .pickNoShow]
    case "213I", "213J": return [.openReport]
    case "213L": return [.openReport, .pickUncomfortable]
    // A, C, D: the sheet as it opens. B: a message typed. E and F: typed and sent; E's first send fails once, F's succeeds.
    case "214A", "214C", "214D": return [.openCancel]
    case "214B": return [.openCancel, .typeNote]
    case "214E", "214F": return [.openCancel, .typeNote, .confirmCancel]
    // SHOWUP-215: G is F with Cancel my date asked once; H confirms it, the first answer failing so H is seen and retried.
    case "215G": return [.openCallOffCancel]
    // SHOWUP-220: C and D are the start grid with I can't make it today tapped, before and after meet - 0:45.
    case "220C", "220D": return [.pickCantMakeIt]
    case "215H": return [.openCallOffCancel, .confirmCallOffCancel]
    default: return []
    }
}

/// SHOWUP-201's frames (Date 10): the Date screen with Match Mate's card, scrolled to it. `201` serves the seed's 40
/// questions, `201-long` starts the deck on the longest (ib_024), `201-three` serves 3 so a few taps reach the reshuffle,
/// and `201-none` fails the list so no card is drawn. Android's `MATCH_MATE_FRAMES`.
let matchMateFrames: Set<String> = ["201", "201-long", "201-three", "201-none"]

/// Frames drawn after both were already confirmed (a scan or "{name} is here" earlier on): "You're both here" was seen
/// then, so the frame's in-memory Q slot starts marked and the frame opens on its own sheet, not under Q (Esma, 23 Dec
/// 2026: 213J opened on Q instead of Report a problem). 217C-chat met by a scan too, before its chat opens. 211Q is not
/// here: Leonie taps after the frame opens.
/// Android's `BOTH_HERE_SEEN_FRAMES`.
let bothHereSeenFrames: Set<String> = ["213D", "213J", "217C-chat", "218A", "218B"]

/// The deck a frame starts with, or nil for a fresh shuffle. Only `201-long` is positioned: on ib_024. It goes in the
/// frame's own in-memory ledger, so the phone's real `su.icebreakers` slot is never touched by a demo. Android's `demoDeck`.
func demoDeck(frame: String, dateId: String) -> Deck? {
    let ids = MatchMateSamples.all.map(\.id)
    // 212's frames carry the question the sheet shows first (ib_017), as a real date's deck would hold one.
    if dateUpdateFrames.contains(frame) {
        return Deck(dateId: dateId, order: ["ib_017"] + ids.filter { $0 != "ib_017" }, pos: 0)
    }
    guard frame == "201-long" else { return nil }
    return Deck(dateId: dateId, order: ["ib_024"] + ids.filter { $0 != "ib_024" }, pos: 0)
}

/// SHOWUP-212's frames (Date 01 update), live like 196's. A the locked chat at 15:55, B the window open at 18:56, G your own
/// I'm here, J the chat open with Leonie's call-off request sent 17:39 (its buttons answer live since SHOWUP-215), H your own
/// pending 19:30 and I your "I can't make it today" sent, D (`212D-end`) A scrolled to the end. The server's rules for the
/// link and the pill are mirrored in the demo itself, so suggesting a time from A takes the link away as the server would.
/// Android's `DATE_UPDATE_FRAMES`.
let dateUpdateFrames: Set<String> = ["212A", "212B", "212G", "212J", "212H", "212I", "212D-end"]

/// SHOWUP-216's frames (Date 03 addendum 1), live on the demo date. A and A-partner are the Date screen at 18:56 with the
/// "Precise location is off" sheet seeded over it (the real precise reader is the phone's own setting and is never
/// faked, so a recording of Precise off uses the ordinary tap); A-partner has Leonie here already. B is the card after
/// meet + 30: now 19:34, Leonie here at 18:58, this person not. Android's `ADDENDUM_FRAMES`.
let imHereAddendumFrames: Set<String> = ["216A", "216A-partner", "216B"]

/// SHOWUP-215's frames (Date 11, Call it off together), live on the demo date: A to L as the ticket letters them, each opening
/// on the real screen in its state with every tap working. Two more walk a recording: `215-agree` (B, Leonie agrees five seconds
/// in: both land on J) and `215-expire` (B, no answer: L five seconds in, as the meet-time job would write it). Android's
/// `CALL_OFF_FRAMES`.
let callOffFrames: Set<String> = Set(CallOffFrames.ids).union(["215-agree", "215-expire"])

/// Every frame id a launch can carry: Date 05's letters, and the tickets' prefixed ids. Android's `DEV_LIVE_FRAMES`.
let devLiveFrames: Set<String> =
    Set(ChangeSamples.letters + ChangeSamples.updateFrames + ChatUpdateSamples.frames + DateEndSamples.letters.map { "213" + $0 } + CancelSamples.letters.map { "214" + $0 })
        .union(partnerEndFrames).union(matchMateFrames).union(dateUpdateFrames)
        .union(imHereAddendumFrames).union(callOffFrames)

/// The frame id a States row opens LIVE, or nil for a picture. Date 05's, 06's and 07's frames are a flow, and a still
/// picture of one reads as a broken app, so they open on `DevDateDemo` with every tap working. The other tickets' frames
/// stay pictures. 196's frames are named by their letter alone; 213's and 214's keep the ticket number, which says which
/// is which. Android's `devLiveFrame`.
func devLiveFrame(_ state: DevState) -> String? {
    // 217's to 219's frames are the real thing: the demo date is opened, then Leonie, the switch or her blocked account ends it and the app's own routing shows the
    // screen.
    if state.id.hasPrefix("217") || state.id.hasPrefix("218") || state.id.hasPrefix("219") { return partnerEndFrames.contains(state.id) ? state.id : nil }
    // 201's frames are live too: the card's Next card works on the demo date.
    if state.id.hasPrefix("201") { return matchMateFrames.contains(state.id) ? state.id : nil }
    // 212's frames are live too: the pill, the call-off card and the link's quiet lines all answer on the demo date.
    if state.id.hasPrefix("212") { return dateUpdateFrames.contains(state.id) ? state.id : nil }
    // 215's frames are the real screens in their states, live on the demo date: Match again, Agree, Keep and Cancel all answer.
    if state.id.hasPrefix("215") { return callOffFrames.contains(state.id) ? state.id : nil }
    // 216's A and B rows are live too; C is the location step itself, a picture here.
    if state.id.hasPrefix("216") { return imHereAddendumFrames.contains(state.id) ? state.id : nil }
    if state.id.hasPrefix("220") { return ChatUpdateSamples.frames.contains(state.id) ? state.id : nil }
    if state.id.hasPrefix("221") { return ChangeSamples.updateFrames.contains(state.id) ? state.id : nil }
    let letter = String(state.id.dropFirst(3))
    if state.id.hasPrefix("196") { return ChangeSamples.letters.contains(letter) ? letter : nil }
    if state.id.hasPrefix("213") { return DateEndSamples.letters.contains(letter) ? state.id : nil }
    if state.id.hasPrefix("214") { return CancelSamples.letters.contains(letter) ? state.id : nil }
    return nil
}

actor DevDateDemo: DateStoring, ChatStoring, ChangeStoring, ImHereStoring, LocationFixReading, DateEndStoring, CancelStoring, CallOffStoring, IceBreakerStoring {
    static let demoDateId = "demo-date"

    /// This phone's code, as the demo server issues it (the shape of a real one).
    static let demoCode = "AQ5kZW1vLWRhdGUtMDAwMDAxdXNlci0wMDAwMDF4eHh4eHh4eHgAAAGVk1Oq8Kq4yN2Ze0Q"

    /// Leonie's code: the one a scan on the demo accepts.
    static let demoPartnerCode = "AQ5kZW1vLWRhdGUtMDAwMDAybGVvbmllLTAwMDAwMnh4eHh4eHgAAAGVk1Oq8Kq4yN2Ze0Q"

    let frame: String
    private let clock: @Sendable () -> Date
    /// Milliseconds a write takes: long enough to see the sending state, short enough to walk.
    private let latencyMs: Int

    /// The kit's binding meet time, 19:00 Berlin on the sample day.
    private static let kitMeet = DateSamples.meet
    private static let minute: TimeInterval = 60
    /// The sample "I can't make it today" message the 215 frames hold from this person: 58 units, so Date 07's cancel accepts it.
    static let callOffCantMakeIt = ChatSamples.callOffCantMakeIt

    private let start: Date
    private let shift: TimeInterval

    private var meetAt: Date
    private var place: DatePlace
    private var timeWas: Date?
    /// Leonie's availability ends at the kit's 22:00, so the last slot is 21:30.
    private let availableUntil: Date

    private var suggestions: [ChangeSuggestion] = []
    private var clientIds: [String: String] = [:]
    private var messages: [ChatMessage] = []
    private var readAt: Date
    /// The server's `coordinate_unlocked_at`: once the chat has opened it stays open, even when a later time is agreed.
    /// Every frame but I and 221F is drawn with the chat open, so it has opened already (G's at the original 19:00).
    private var unlockStamped: Bool
    /// The frame opened before the chat did: a suggestion from then can become the thread's first card.
    private let startedLocked: Bool
    private var tutorialSeen = true
    /// Date 06's frames except K and Date 07's F are drawn after this person's own I'm here (SHOWUP-211).
    private var myHereAt: Date?
    private var partnerArrivedAt: Date?
    /// A scan or "Yes, {name} is here": they met for a fact.
    private var met = false
    /// 217D: the tap on this phone is Leonie's "Leonie is here" (method `partner`), so a Yes from her draws D, not C.
    private var myHereByPartner = false
    private var ended: EndedOutcome?
    private var endSeen = false
    private var gone = false
    private var discomfortFlagged = false
    /// Why Cancel my date is gone for good: the server sets it on the first own time suggestion or "I can't make it today".
    /// A place suggestion, Leonie's suggestion and a plain send never set it. Android's `cancelGone`.
    private var cancelGone: CancelLinkGone?
    /// J: Leonie asked at 17:39 to call the date off together; no answer by the meet time counts as her cancel.
    private var callOff: CallOff?
    /// Date 11's Match again answer by this person; the outcome carries it back, as the server's does.
    private var matchAgainAnswer: MatchAgainAnswer?
    /// 215H: the first Cancel my date from G fails, so H is seen and the retry walked.
    private var failCallOffCancel: Bool
    /// The second `215-agree` and `215-expire` act at: Leonie answers (or the meet-time job runs) five seconds in.
    private let leonieActsAt: Date?
    private var nextId = 0

    // The failure frames fail once, so the retry is walked too.
    private var failSuggest: Bool
    private var failAgree: Bool
    /// 213 H's end and 214 E's cancel fail once, so the retry is walked too.
    private var failEnd: Bool
    private var failCancel: Bool

    init(frame: String, clock: @escaping @Sendable () -> Date = { Date() }, latencyMs: Int = 600) {
        self.frame = frame
        self.clock = clock
        self.latencyMs = latencyMs
        let start = clock()
        self.start = start
        // The sheet's clock for this frame: 15:55 while the chat is locked (I, 221F, 214A, 214B), past the 18:15 deadline in 221E.
        let kitNow: Date
        switch frame {
        case "I", "221F", "214A", "214B": kitNow = DateSamples.aNow
        case "221E": kitNow = Self.kitMeet.addingTimeInterval(-29 * Self.minute)
        // SHOWUP-220: B inside I'm here's window, D past meet - 0:45, F just after the meet time.
        case "220B": kitNow = Self.kitMeet.addingTimeInterval(-4 * Self.minute)
        case "220D": kitNow = Self.kitMeet.addingTimeInterval(-30 * Self.minute)
        case "220F": kitNow = Self.kitMeet.addingTimeInterval(2 * Self.minute)
        // SHOWUP-213 (the kit's clocks): A and K at 18:56, inside I'm here's window and before the meet time; F, G and H at
        // 19:14, past meet + 10 where the guide's end button is open; the rest at 19:04. 214D is 25 minutes before the
        // meet time, past the cutoff.
        case "213A", "213K": kitNow = Self.kitMeet.addingTimeInterval(-4 * Self.minute)
        case "213F", "213G", "213H": kitNow = Self.kitMeet.addingTimeInterval(14 * Self.minute)
        case "213B", "213C", "213D", "213E", "213I", "213J", "213L": kitNow = Self.kitMeet.addingTimeInterval(4 * Self.minute)
        case "214D": kitNow = Self.kitMeet.addingTimeInterval(-25 * Self.minute)
        // SHOWUP-212: A, H and D at 15:55 (chat locked), B and G at 18:56 (window open), I and J at 17:42 (the default).
        case "212A", "212H", "212D-end": kitNow = DateSamples.aNow
        case "212B", "212G", "216A", "216A-partner": kitNow = Self.kitMeet.addingTimeInterval(-4 * Self.minute)
        // SHOWUP-218: the switch's own moment, meet + 2 h. SHOWUP-219 B and C: from the meet time (A keeps the default, before it).
        case "218A", "218B", "218C", "218D", "218E", "218C-chat": kitNow = Self.kitMeet.addingTimeInterval(120 * Self.minute)
        case "219B", "219C": kitNow = Self.kitMeet.addingTimeInterval(4 * Self.minute)
        // SHOWUP-216 B: 19:34, four minutes past the window's close (meet + 30).
        case "216B": kitNow = Self.kitMeet.addingTimeInterval(34 * Self.minute)
        default: kitNow = DateSamples.bNow
        }
        // The frames drawn with the chat still locked (nothing unlocked it yet, nothing could have been sent).
        let chatLocked = ["I", "221F", "214A", "214B", "212A", "212H", "212D-end"].contains(frame)
        let shift = start.timeIntervalSince(kitNow)
        self.shift = shift
        func kit(_ t: Date) -> Date { t.addingTimeInterval(shift) }
        meetAt = kit(Self.kitMeet)
        place = DateSamples.date.place ?? DatePlace(name: "Cafe Krone", address: nil)
        availableUntil = kit(Self.kitMeet.addingTimeInterval(3 * 3600))
        // Read up to two minutes ago: Leonie's earlier message is read, the one E and L show under her request is not.
        readAt = start.addingTimeInterval(-2 * Self.minute)
        unlockStamped = !chatLocked
        startedLocked = chatLocked
        failSuggest = frame == "K"
        failAgree = frame == "L"
        failEnd = frame == "213H"
        failCancel = frame == "214E"
        failCallOffCancel = frame == "215H"
        leonieActsAt = (frame == "215-agree" || frame == "215-expire") ? start.addingTimeInterval(5) : nil
        if (frame.hasPrefix("213") && frame != "213K") || frame == "212G" || frame == "214H" || frame == "217B" || frame == "217D" || frame == "217C-chat"
            || ["218A", "218B", "218C", "218C-chat", "219B"].contains(frame) {
            myHereAt = start
        }
        if frame == "217D" {
            myHereByPartner = true
            met = true
        }
        // 213 D and J: they met for a fact (a scan), so both are here.
        // 217C-chat: the ticket's recording scenario, both at the cafe, scan, the other ends: met for a fact, metConfirmed true.
        if frame == "213D" || frame == "213J" || frame == "217C-chat" {
            partnerArrivedAt = start
            met = true
        }
        // 218: both here (A, by a scan; B, each on their own), or only Leonie (D).
        if ["218A", "218B", "218D"].contains(frame) { partnerArrivedAt = start }
        if frame == "218A" { met = true }
        // H: your own 19:30 is waiting, so the link is gone already. I: your own "I can't make it today" is sent.
        if frame == "212H" { cancelGone = .suggestedTime }
        if frame == "212I" { cancelGone = .cantMakeIt }
        // 216: Leonie is here already -- 18:52 under A-partner's open window, 18:58 on B (this person never tapped).
        if frame == "216A-partner" { partnerArrivedAt = kit(Self.kitMeet.addingTimeInterval(-8 * Self.minute)) }
        if frame == "216B" { partnerArrivedAt = kit(Self.kitMeet.addingTimeInterval(-2 * Self.minute)) }
        if frame == "212J" {
            callOff = CallOff(sentAt: kit(Self.kitMeet.addingTimeInterval(-81 * Self.minute)), deadline: kit(Self.kitMeet))
        }
        // SHOWUP-215: D and E are Leonie's open request; B and the two walks your own; F, G and H your own after Leonie kept the
        // date; I you kept it when she asked. J, K and L are the outcomes themselves.
        let askedAt = kit(Self.kitMeet.addingTimeInterval(-81 * Self.minute))
        let answeredAt = kit(Self.kitMeet.addingTimeInterval(-70 * Self.minute))
        switch frame {
        case "215D", "215E": callOff = CallOff(sentAt: askedAt, deadline: kit(Self.kitMeet))
        case "215B", "215-agree", "215-expire":
            callOff = CallOff(sentAt: askedAt, deadline: kit(Self.kitMeet), requestedByYou: true)
        case "215F", "215G", "215H":
            callOff = CallOff(sentAt: askedAt, deadline: kit(Self.kitMeet), requestedByYou: true, status: .kept, answeredAt: answeredAt)
        case "215I": callOff = CallOff(sentAt: askedAt, deadline: kit(Self.kitMeet), status: .kept, answeredAt: answeredAt)
        default: break
        }
        if frame == "215J" || frame == "215K" {
            ended = EndedOutcome(dateId: Self.demoDateId, name: DateSamples.date.match.name, endedByYou: false, reason: .calledOff,
                                 meetAt: kit(Self.kitMeet), youWereHere: frame == "215K")
        }
        if frame == "215L" {
            ended = EndedOutcome(dateId: Self.demoDateId, name: DateSamples.date.match.name, endedByYou: true, reason: .cancelled,
                                 meetAt: kit(Self.kitMeet), cancelEntry: .calloffExpired)
        }
        // 214G and 214H: Leonie cancelled on this person, so the first read is the outcome, with her message; H is the
        // frame where this person had tapped I'm here already.
        if frame == "214G" || frame == "214H" {
            ended = EndedOutcome(dateId: Self.demoDateId, name: DateSamples.date.match.name, endedByYou: false,
                                 reason: .cancelled, cancelMessage: demoCancelNote, youWereHere: frame == "214H")
        }

        func moved(_ s: ChangeSuggestion) -> ChangeSuggestion {
            var m = s
            m.time = s.time.map(kit)
            m.wasTime = kit(s.wasTime)
            m.deadline = kit(s.deadline)
            m.createdAt = kit(s.createdAt)
            m.answeredAt = s.answeredAt.map(kit)
            m.expiredAt = s.expiredAt.map(kit)
            m.expiredBindingTime = s.expiredBindingTime.map(kit)
            m.messagingOpenedAt = s.messagingOpenedAt.map(kit)
            return m
        }
        if !chatLocked, !noSeed.contains(frame) {
            var seed = ChangeSamples.seed
            seed.sentAt = kit(seed.sentAt)
            messages = [seed]
        }
        // E and L draw her running-late message, unread, under the request (ChangeSamples' E date). 221F's chat is still
        // locked, so nothing could have been sent yet.
        if ["E", "L"].contains(frame) {
            messages.append(ChatMessage(id: "demo-unread", reason: .runningLate, body: DateSamples.unread.body ?? "",
                                        fromYou: false, sentAt: start.addingTimeInterval(-Self.minute), read: nil))
        }
        // I: your own "I can't make it today", sent 17:40. J: Leonie's, sent 17:39 with the call-off request.
        if frame == "212I" {
            messages.append(ChatMessage(id: "demo-cant", reason: .cantMakeIt, body: ChatReason.cantMakeIt.label, fromYou: true,
                                        sentAt: kit(Self.kitMeet.addingTimeInterval(-80 * Self.minute)), read: false))
        }
        if frame == "212J" {
            messages.append(ChatMessage(id: "demo-cant-leonie", reason: .cantMakeIt, body: ChatSamples.matchCantMakeIt,
                                        fromYou: false, sentAt: kit(Self.kitMeet.addingTimeInterval(-81 * Self.minute)),
                                        read: nil))
        }
        // SHOWUP-215: your own "I can't make it today" (A, B, F, G, H and the two walks), or Leonie's (C, D, E, I).
        if ["220E", "215A", "215B", "215F", "215G", "215H", "215-agree", "215-expire"].contains(frame) {
            messages.append(ChatMessage(id: "demo-cant", reason: .cantMakeIt, body: Self.callOffCantMakeIt, fromYou: true,
                                        sentAt: kit(Self.kitMeet.addingTimeInterval(-82 * Self.minute)), read: false))
        }
        if ["215C", "215D", "215E", "215I"].contains(frame) {
            messages.append(ChatMessage(id: "demo-cant-leonie", reason: .cantMakeIt, body: ChatSamples.matchCantMakeIt,
                                        fromYou: false, sentAt: kit(Self.kitMeet.addingTimeInterval(-82 * Self.minute)), read: nil))
        }
        switch frame {
        case "212H": suggestions = [moved(ChangeSamples.mineTime)]
        case "C": suggestions = [moved(ChangeSamples.mineTime)]
        case "D": suggestions = [moved(ChangeSamples.mineTime)]
        case "221C": suggestions = [moved(ChangeSamples.youKept)]
        case "221D": suggestions = [moved(ChangeSamples.theyKept)]
        case "221G": suggestions = [moved(ChangeSamples.earlyTime)]
        case "221H": suggestions = [moved(ChangeSamples.retiredPlace)]
        case "E", "221B", "221F", "L": suggestions = [moved(ChangeSamples.theirsTime)]
        case "G":
            var agreed = moved(ChangeSamples.mineTime)
            agreed.status = .agreed
            agreed.answeredAt = start.addingTimeInterval(-Self.minute)
            suggestions = [agreed]
            timeWas = meetAt
            meetAt = kit(ChangeSamples.slots[1])
        case "221E": suggestions = [moved(ChangeSamples.expiredTime)]
        default: break
        }
    }

    private func newId(_ prefix: String) -> String {
        nextId += 1
        return "demo-\(prefix)-\(nextId)"
    }

    private func pause(_ ms: Int) async {
        try? await Task.sleep(nanoseconds: UInt64(ms) * 1_000_000)
    }

    // ── the rules the server applies on every read ──────────────────────────────────────────

    private var cutoff: Date { meetAt.addingTimeInterval(-45 * Self.minute) }
    private var unlockAt: Date { meetAt.addingTimeInterval(-90 * Self.minute) }
    private var committed: Bool { myHereAt != nil }

    /// New suggestions close at the cutoff and after either person's I'm here.
    private func allowed(_ now: Date) -> Bool { now < cutoff && !committed && partnerArrivedAt == nil && !slots().isEmpty }

    /// Every 15 minutes after the binding time, until 30 minutes before Leonie's availability ends.
    private func slots() -> [Date] {
        var out: [Date] = []
        var t = meetAt.addingTimeInterval(15 * Self.minute)
        let last = availableUntil.addingTimeInterval(-30 * Self.minute)
        while t <= last {
            out.append(t)
            t = t.addingTimeInterval(15 * Self.minute)
        }
        return out
    }

    private func expired(_ s: ChangeSuggestion, at: Date) -> ChangeSuggestion {
        var e = s
        e.status = .expired
        e.expiredAt = at
        e.expiredBindingTime = meetAt
        return e
    }

    /// The expiry job: an open suggestion past its deadline expires, with the binding values then.
    private func tick() -> Date {
        let now = clock()
        suggestions = suggestions.map { $0.status == .pending && now >= $0.deadline ? expired($0, at: $0.deadline) : $0 }
        if let at = leonieActsAt, now >= at, callOff?.status == .open, !over {
            if frame == "215-agree" {
                ended = calledOffOutcome(youHere: committed)
            } else {
                ended = EndedOutcome(dateId: Self.demoDateId, name: DateSamples.date.match.name, endedByYou: true,
                                     reason: .cancelled, meetAt: meetAt, cancelEntry: .calloffExpired)
            }
            endSeen = false
        }
        return now
    }

    private func pending() -> [ChangeSuggestion] { suggestions.filter { $0.status == .pending } }

    private func dateNow(_ now: Date) -> ActiveDate {
        let open = pending()
        let theirs = messages.filter { !$0.fromYou && $0.sentAt > readAt }
        if now >= unlockAt { unlockStamped = true }
        var d = DateSamples.date
        d.id = Self.demoDateId
        d.meetAt = meetAt
        d.meetDay = "today"
        d.unlockAt = unlockAt
        // The chat opens at meet − 1:30 and only then: an I'm here never opens it (SHOWUP-211 R4).
        d.coordinateOpen = unlockStamped
        d.place = place
        d.unread = theirs.last.map { DateUnread(count: theirs.count, reason: $0.reason, body: $0.body, sentAt: $0.sentAt) }
        d.chatTutorialSeen = tutorialSeen
        d.endsEnabled = true
        d.imHere = imHere(now)
        d.change = DateChange(slots: slots(), timeWas: timeWas, pending: open)
        d.changeRequest = open.filter { !$0.byYou }.min { $0.deadline < $1.deadline }
        d.changeAllowed = allowed(now)
        d.cancelLinkGone = cancelGone
        d.callOff = callOff
        // The server's rule: the sender of "I can't make it today", no request yet, the chat open, before the meet time.
        d.canCallOff = callOff == nil && unlockStamped && now < meetAt
            && messages.contains { $0.reason == .cantMakeIt && $0.fromYou && !$0.failed }
        return d
    }

    /// `cant_make_it` wins when both happened; a later suggestion never downgrades it.
    private func markGone(_ cause: CancelLinkGone) {
        if cancelGone != .cantMakeIt { cancelGone = cause }
    }

    /// The viewer's `imHere` block, as the server builds it: the two facts, `met`, the window on the server's clock.
    private func imHere(_ now: Date) -> ImHere {
        let state: ImHereState
        if myHereAt == nil {
            state = ImHereState.none
        } else {
            state = partnerArrivedAt == nil ? .you : .both
        }
        let opens = opensAt(meetAt)
        let closes = closesAt(meetAt)
        return ImHere(state: state, met: met, window: windowAt(opens, closes, now), opensAt: opens, closesAt: closes,
                      partnerHere: partnerArrivedAt != nil, partnerHereAt: partnerArrivedAt,
                      // Q's question once both are here: one of Date 10's seed, as the server derives one per person.
                      iceBreakerId: state == .both ? MatchMateSamples.all.first?.id : nil)
    }

    @discardableResult
    private func agreed(_ s: ChangeSuggestion, _ now: Date) -> ChangeSuggestion {
        if let t = s.time {
            if timeWas == nil { timeWas = meetAt }
            meetAt = t
        }
        var done = s
        done.status = .agreed
        done.answeredAt = now
        suggestions = suggestions.map { $0.id == s.id ? done : $0 }
        return done
    }

    /// The receiver keeps the original: the suggestion closes, the binding time stays.
    @discardableResult
    private func kept(_ s: ChangeSuggestion, _ now: Date) -> ChangeSuggestion {
        var done = s
        done.status = .kept
        done.answeredAt = now
        suggestions = suggestions.map { $0.id == s.id ? done : $0 }
        return done
    }

    /// A new suggestion replaces the open one, from either side (one is open at a time, the newest).
    @discardableResult
    private func add(byYou: Bool, time: Date, _ now: Date) -> ChangeSuggestion {
        suggestions = suggestions.map {
            guard $0.status == .pending else { return $0 }
            var r = $0
            r.status = .replaced
            return r
        }
        let s = ChangeSuggestion(id: newId("s"), kind: .time, byYou: byYou, time: time, place: nil, wasTime: meetAt,
                                 wasPlaceName: nil, deadline: cutoff, createdAt: now)
        suggestions.append(s)
        return s
    }

    // ── DateStoring ─────────────────────────────────────────────────────────────────────────

    func active(zone: String) async -> Result<DateRead, CallFailure> {
        await pause(latencyMs / 3)
        let now = tick()
        if gone { return .success(.none) }
        if let ended { return .success(endSeen ? .none : .ended(ended)) }
        return .success(.active(dateNow(now)))
    }

    func partnerProfile(zone: String) async -> Result<SearchProfile, CallFailure> {
        await pause(latencyMs / 3)
        return .success(SearchSamples.full)
    }

    func createTestDate(minutes: Int) async -> Bool {
        let now = tick()
        meetAt = now.addingTimeInterval(TimeInterval(minutes) * Self.minute)
        place = DateSamples.date.place ?? place
        timeWas = nil
        suggestions = []
        messages = []
        myHereAt = nil
        partnerArrivedAt = nil
        met = false
        myHereByPartner = false
        unlockStamped = false
        ended = nil
        endSeen = false
        gone = false
        discomfortFlagged = false
        cancelGone = nil
        callOff = nil
        return true
    }

    func messageFromMatch(reason: ChatReason?, body: String) async -> Bool {
        messages.append(ChatMessage(id: newId("m"), reason: reason, body: body, fromYou: false, sentAt: tick(), read: nil))
        return true
    }

    func endTestDate() async -> Bool {
        gone = true
        return true
    }

    private func calledOffOutcome(youHere: Bool) -> EndedOutcome {
        EndedOutcome(dateId: Self.demoDateId, name: DateSamples.date.match.name, endedByYou: false, reason: .calledOff,
                     meetAt: meetAt, youWereHere: youHere, matchAgain: matchAgainAnswer)
    }

    /// Leonie sends the request (D, E): needs this person's chat open and no request yet.
    func partnerCallsOff() async -> Bool {
        let now = tick()
        guard !over, callOff == nil, now < meetAt else { return false }
        callOff = CallOff(sentAt: now, deadline: meetAt)
        return true
    }

    /// Leonie answers this person's open request: Keep the date (F) or Agree (J / K).
    func partnerAnswersCallOff(_ answer: CallOffChoice) async -> Bool {
        let now = tick()
        guard !over, let c = callOff, c.requestedByYou, c.status == .open else { return false }
        switch answer {
        case .keep:
            callOff = CallOff(sentAt: c.sentAt, deadline: c.deadline, requestedByYou: true, status: .kept, answeredAt: now)
        case .agree:
            ended = calledOffOutcome(youHere: committed)
            callOff = nil
            endSeen = false
        }
        return true
    }

    /// The meet-time job: an open request nobody answered counts as the requester's cancel (L for this person's own).
    func expireCallOff() async -> Bool {
        _ = tick()
        guard !over, let c = callOff, c.status == .open else { return false }
        if c.requestedByYou {
            ended = EndedOutcome(dateId: Self.demoDateId, name: DateSamples.date.match.name, endedByYou: true, reason: .cancelled,
                                 meetAt: meetAt, cancelEntry: .calloffExpired)
        } else {
            ended = EndedOutcome(dateId: Self.demoDateId, name: DateSamples.date.match.name, endedByYou: false,
                                 reason: .cancelled, cancelMessage: ChatSamples.matchCantMakeIt, youWereHere: myHereAt != nil)
        }
        callOff = nil
        endSeen = false
        return true
    }

    func partnerCancels() async -> Bool {
        if over { return false }
        ended = EndedOutcome(dateId: Self.demoDateId, name: DateSamples.date.match.name, endedByYou: false,
                             reason: .cancelled, cancelMessage: demoCancelNote, youWereHere: myHereAt != nil)
        endSeen = false
        return true
    }

    func partnerEnds(reason: EndReason) async -> Bool {
        if over { return false }
        let now = tick()
        // The server has her tap I'm here first for the two problem reasons, so her card stands behind it.
        if reason != .met { partnerArrivedAt = partnerArrivedAt ?? now }
        let outcome: OutcomeReason
        switch reason {
        case .met: outcome = .met
        case .partnerNoShow: outcome = .partnerNoShow
        case .uncomfortable: outcome = .uncomfortable
        }
        // What the real server sends the match of a Date 06 end, so the app's routing reaches Date 08: the server's table,
        // from this phone's I'm here and how it came.
        let screen: PartnerScreen
        switch reason {
        case .met: screen = myHereAt != nil && myHereByPartner ? .confirmedYou : .endedMet
        case .partnerNoShow: screen = myHereAt != nil ? .endedDidntFind : .endedNotConfirmed
        case .uncomfortable: screen = .endedUncomfortable
        }
        ended = EndedOutcome(dateId: Self.demoDateId, name: DateSamples.date.match.name, endedByYou: false, reason: outcome,
                             partnerScreen: screen, metConfirmed: met)
        endSeen = false
        return true
    }

    func timesOut() async -> Bool {
        if over { return false }
        // What the server's +2 h switch writes: no ender, the case from the two facts, the meet time for `{meet}`.
        let endCase: EndCase
        switch (myHereAt != nil, partnerArrivedAt != nil) {
        case _ where met: endCase = .met
        case (true, true): endCase = .both
        case (true, false): endCase = .you
        case (false, true): endCase = .other
        case (false, false): endCase = .nobody
        }
        ended = EndedOutcome(dateId: Self.demoDateId, name: DateSamples.date.match.name, endedByYou: false,
                             reason: .timedOut, partnerScreen: .dateTimedOut, meetAt: meetAt, endCase: endCase)
        endSeen = false
        return true
    }

    func accountGone() async -> Bool {
        let now = tick()
        if over { return false }
        let endCase: EndCase = now < meetAt ? .goneBeforeMeet : myHereAt != nil ? .goneHere : .goneNotHere
        ended = EndedOutcome(dateId: Self.demoDateId, name: DateSamples.date.match.name, endedByYou: false,
                             reason: .accountGone, partnerScreen: .datePartnerAccountGone, meetAt: meetAt, endCase: endCase)
        endSeen = false
        return true
    }

    /// The chat-read stamp: the card N is cleared by the phone (SHOWUP-211), so nothing here changes.
    func markArrivalSeen(dateId: String) async {}

    func partnerChecksIn() async -> Bool {
        partnerArrivedAt = partnerArrivedAt ?? tick()
        return true
    }

    func matchSuggests() async -> Bool {
        let now = tick()
        let offered = slots()
        guard allowed(now), let first = offered.first else { return false }
        add(byYou: false, time: offered.count > 1 ? offered[1] : first, now)
        return true
    }

    func matchKeeps() async -> Bool {
        let now = tick()
        guard let mine = pending().first(where: \.byYou) else { return false }
        kept(mine, now)
        return true
    }

    func matchAgrees() async -> Bool {
        let now = tick()
        guard let mine = pending().filter(\.byYou).min(by: { $0.deadline < $1.deadline }) else { return false }
        agreed(mine, now)
        return true
    }

    func expireSuggestions() async -> Bool {
        let now = tick()
        suggestions = suggestions.map { $0.status == .pending ? expired($0, at: now) : $0 }
        return true
    }

    // ── ChatStoring ─────────────────────────────────────────────────────────────────────────

    func thread(dateId: String) async -> Result<[ChatMessage], CallFailure> {
        await pause(latencyMs / 3)
        return .success(messages.sorted { $0.sentAt < $1.sentAt })
    }

    func send(dateId: String, reason: ChatReason?, body: String, clientId: String) async -> Result<ChatMessage, CallFailure> {
        await pause(latencyMs)
        if let sent = messages.first(where: { $0.clientId == clientId }) { return .success(sent) }
        let m = ChatMessage(id: newId("m"), reason: reason, body: body.trimmingCharacters(in: .whitespacesAndNewlines),
                            fromYou: true, sentAt: tick(), read: false, clientId: clientId)
        messages.append(m)
        if reason == .cantMakeIt { markGone(.cantMakeIt) }
        return .success(m)
    }

    func markRead(dateId: String) async { readAt = tick() }

    func markTutorialSeen(dateId: String) async { tutorialSeen = true }

    func markEndSeen(dateId: String) async { endSeen = true }

    // ── DateEndStoring and CancelStoring: the server's refusals, then the outcome the next read reports ──

    /// The date is over for both, by `reason`; the next `active` read says how, until it is seen.
    private func finish(_ reason: OutcomeReason) -> EndedOutcome {
        let outcome = EndedOutcome(dateId: Self.demoDateId, name: DateSamples.date.match.name, endedByYou: true,
                                   reason: reason)
        ended = outcome
        endSeen = false
        return outcome
    }

    private var over: Bool { gone || ended != nil }

    func end(dateId: String, reason: EndReason, entry: EndEntry) async -> EndDateResult {
        await pause(latencyMs)
        let now = tick()
        if over { return .refused(code: "date_not_active") }
        if failEnd {
            failEnd = false
            return .failed(.network)
        }
        // The server's order (SHOWUP-213 R5): not active, then no I'm here of your own, then the reason's own rule.
        if !committed { return .refused(code: "not_checked_in") }
        if reason == .met, now < meetAt { return .refused(code: "before_meet") }
        if reason == .partnerNoShow, met { return .refused(code: "met_for_a_fact") }
        if reason == .partnerNoShow, now < noShowAt(meetAt) { return .refused(code: "before_no_show_time") }
        switch reason {
        case .met: return .ended(finish(.met))
        case .partnerNoShow: return .ended(finish(.partnerNoShow))
        case .uncomfortable: return .ended(finish(.uncomfortable))
        }
    }

    func flagDiscomfort(dateId: String) async -> Bool {
        discomfortFlagged = true
        return true
    }

    func cancel(dateId: String, message: String) async -> CancelResult {
        await pause(latencyMs)
        _ = tick()
        if over { return .refused(code: "date_not_active") }
        if failCancel {
            failCancel = false
            return .failed(.network)
        }
        // The server's order (SHOWUP-214 R3): not active, then your own I'm here, then the link gone for good.
        if committed { return .refused(code: "checked_in") }
        if cancelGone != nil { return .refused(code: "cancel_link_gone") }
        // 400 on a message outside 20 to 300 once trimmed, counted in UTF-16 units: the app never sends one.
        let length = message.trimmingCharacters(in: .whitespacesAndNewlines).utf16.count
        if length < cancelNoteMin || length > cancelNoteMax { return .failed(.server) }
        return .cancelled(finish(.cancelled))
    }

    /// Date 07's cancel from a call-off card (entry `calloff_card`): no I'm here or link rule, only the first answer failing on 215H.
    func cancel(dateId: String, message: String, entry: CancelEntry) async -> CancelResult {
        guard entry == .calloffCard else { return await cancel(dateId: dateId, message: message) }
        await pause(latencyMs)
        _ = tick()
        if over { return .refused(code: "date_not_active") }
        let length = message.trimmingCharacters(in: .whitespacesAndNewlines).utf16.count
        if length < cancelNoteMin || length > cancelNoteMax { return .failed(.server) }
        if failCallOffCancel {
            failCallOffCancel = false
            return .failed(.network)
        }
        let outcome = finish(.cancelled)
        callOff = nil
        return .cancelled(outcome)
    }

    // ── CallOffStoring (SHOWUP-215): the server's rules, mirrored loosely ───────────────────

    func request(dateId: String) async -> CallOffRequestResult {
        await pause(latencyMs)
        let now = tick()
        if over { return .refused(code: "date_not_active") }
        if callOff != nil { return .refused(code: "call_off_exists") }
        if now >= meetAt { return .refused(code: "call_off_closed") }
        if !messages.contains(where: { $0.reason == .cantMakeIt && $0.fromYou }) { return .refused(code: "call_off_not_sender") }
        let made = CallOff(sentAt: now, deadline: meetAt, requestedByYou: true)
        callOff = made
        return .requested(made)
    }

    func answer(dateId: String, choice: CallOffChoice, entry: CallOffEntry) async -> CallOffAnswerResult {
        await pause(latencyMs)
        let now = tick()
        if over { return .refused(code: "date_not_active") }
        guard let c = callOff else { return .refused(code: "call_off_not_found") }
        if c.requestedByYou { return .refused(code: "call_off_requester") }
        if c.status != .open { return .refused(code: "call_off_answered") }
        if now >= meetAt { return .refused(code: "call_off_expired") }
        switch choice {
        case .keep:
            let kept = CallOff(sentAt: c.sentAt, deadline: c.deadline, requestedByYou: false, status: .kept, answeredAt: now)
            callOff = kept
            return .kept(kept)
        case .agree:
            let outcome = calledOffOutcome(youHere: committed)
            ended = outcome
            endSeen = false
            callOff = nil
            return .agreed(outcome)
        }
    }

    func matchAgain(dateId: String, answer: MatchAgainAnswer) async -> MatchAgainResult {
        await pause(latencyMs / 3)
        matchAgainAnswer = answer
        // The outcome a later read returns carries the tap, as the server's does.
        if var e = ended, e.reason == .calledOff { e.matchAgain = answer; ended = e }
        return .stored
    }

    // ── ChangeStoring ───────────────────────────────────────────────────────────────────────

    func suggest(dateId: String, request: SuggestRequest) async -> SuggestResult {
        await pause(latencyMs)
        let now = tick()
        if let sentId = clientIds[request.clientId], let sent = suggestions.first(where: { $0.id == sentId }) {
            return .sent(sent)
        }
        guard allowed(now) else { return .stale }
        if failSuggest {
            failSuggest = false
            return .failed(.network)
        }
        // Suggest another answers one suggestion: refused once that one is settled.
        if let answers = request.answersId, !pending().contains(where: { $0.id == answers }) { return .stale }
        guard slots().contains(request.time) else { return .stale }
        let s = add(byYou: true, time: request.time, now)
        clientIds[request.clientId] = s.id
        markGone(.suggestedTime)
        return .sent(s)
    }

    func agree(dateId: String, suggestionId: String, surface: AgreeSurface) async -> AnswerResult {
        await pause(latencyMs)
        let now = tick()
        let s = suggestions.first { $0.id == suggestionId }
        if let s, s.status == .agreed, !s.byYou { return .done(s) }
        guard let s, s.status == .pending, !s.byYou else { return .stale }
        if failAgree {
            failAgree = false
            return .failed(.network)
        }
        return .done(agreed(s, now))
    }

    func keep(dateId: String, suggestionId: String) async -> AnswerResult {
        await pause(latencyMs)
        let now = tick()
        guard let s = pending().first(where: { $0.id == suggestionId && !$0.byYou }) else { return .stale }
        return .done(kept(s, now))
    }

    func suggestions(dateId: String) async -> Result<[ChangeSuggestion], CallFailure> {
        await pause(latencyMs / 3)
        let now = tick()
        return .success(suggestions.map {
            var s = $0
            s.messagingOpenedAt = s.messagingOpenedAt ?? openedAt(s, now)
            return s
        }.sorted { $0.createdAt < $1.createdAt })
    }

    /// The server's `messagingOpenedAt`: made before meet - 1:30 and still open at that moment.
    private func openedAt(_ s: ChangeSuggestion, _ now: Date) -> Date? {
        let opens = s.wasTime.addingTimeInterval(-90 * Self.minute)
        guard startedLocked, s.kind == .time, s.status != .replaced, s.createdAt < opens, now >= opens else { return nil }
        if let settled = s.answeredAt ?? s.expiredAt, settled < opens { return nil }
        return opens
    }

    // ── ImHereStoring and the fix (SHOWUP-211) ──────────────────────────────────────────────

    /// The tap: refused outside the window on the demo's clock; the demo stands at the meeting point, so never too far.
    func tap(dateId: String, fix: LocationFix, entry: ImHereEntry, clientTime: Date, clientId: String) async -> ImHereResult {
        await pause(latencyMs)
        let now = tick()
        if over { return .refused(.notActive) }
        if myHereAt == nil && windowAt(opensAt(meetAt), closesAt(meetAt), now) != .open { return .refused(.outsideWindow) }
        myHereAt = myHereAt ?? now
        return .stored(imHere(now))
    }

    func code(dateId: String) async -> ImHereCodeResult {
        await pause(latencyMs / 3)
        if over { return .refused(.notActive) }
        return .issued(code: Self.demoCode, expiresAt: meetAt.addingTimeInterval(2 * 3600))
    }

    /// Leonie's code (`demoPartnerCode`) confirms both and `met`; anything else is not her code for tonight.
    func scan(dateId: String, code: String) async -> ImHereResult {
        await pause(latencyMs)
        let now = tick()
        if over { return .refused(.notActive) }
        if code != Self.demoPartnerCode { return .refused(.badCode) }
        myHereAt = myHereAt ?? now
        partnerArrivedAt = partnerArrivedAt ?? now
        met = true
        return .stored(imHere(now))
    }

    func confirmPartner(dateId: String) async -> ImHereResult {
        await pause(latencyMs)
        let now = tick()
        if over { return .refused(.notActive) }
        if myHereAt == nil { return .refused(.notYetHere) }
        partnerArrivedAt = partnerArrivedAt ?? now
        met = true
        return .stored(imHere(now))
    }

    /// Standing at the meeting place: the demo has no phone location to read.
    func fix() async -> LocationFix? {
        await pause(latencyMs)
        return LocationFix(latitude: 52.5008, longitude: 13.4194, accuracyM: 12)
    }

    // -- IceBreakerStoring (SHOWUP-201) --

    /// Match Mate: the seed's 40 questions, as the server would return them; `201-three` serves 3, `201-none` fails.
    func list() async -> Result<[IceBreaker], CallFailure> {
        switch frame {
        case "201-three": return .success(Array(MatchMateSamples.all.prefix(3)))
        case "201-none": return .failure(.network)
        default: return .success(MatchMateSamples.all)
        }
    }
}
#endif
