// ActiveDate.swift
// ShowUp · the Date screen's data, in the app's own types (SHOWUP-193)
//
// Read from `GET /me/date` by `DateRepository`. The screen takes these and returns pixels; nothing
// here knows about HTTP or the generated client. Android's `ActiveDate.kt`, field for field.

import Foundation

/// The agreed meeting place. `address` is nil for a venue stored without one.
struct DatePlace: Equatable, Sendable {
    var name: String
    var address: String?
}

/// The person the viewer is meeting. A hidden age, an unknown district or distance and a missing photo
/// are nil: no value, no text on the screen.
struct DateMatch: Equatable, Sendable {
    var userId: String
    var name: String
    var age: Int?
    var district: String?
    /// Whole km rounded by the server; 0 is "< 1 km".
    var distanceKm: Int?
    /// A loadable URL.
    var photoUrl: URL?
    /// Their last 5 counted dates (proof rules section 2): the intent card's and About's 4/5 pill. Replaces `attendedCount`.
    var showUp: ShowUpRecord = ShowUpRecord(confirmed: 0, counted: 0)
}

/// The newest unread message from the match. `reason` is its chip, nil for a message sent with none.
struct DateUnread: Equatable, Sendable {
    var count: Int
    var reason: ChatReason?
    var body: String?
    var sentAt: Date
}

/// Why Cancel my date is gone for good (R7): the quiet line says which. `cant_make_it` wins when both happened. The raw
/// value is the wire value, as Android's `CancelLinkGone.wire`.
enum CancelLinkGone: String, CaseIterable, Hashable, Sendable {
    case suggestedTime = "suggested_time"
    case cantMakeIt = "cant_make_it"

    static func fromWire(_ wire: String?) -> CancelLinkGone? { wire.flatMap(CancelLinkGone.init(rawValue:)) }

    /// The boolean is the server's word that Cancel my date is gone for good; the cause only says which quiet line.
    /// A true with a cause this build cannot name keeps the link gone and falls to the generic line, so a newer
    /// server can never bring the red link back; a false wins over any cause. Same rule as Android `linkGone`.
    static func resolve(gone: Bool, cause: String?) -> CancelLinkGone? {
        gone ? (fromWire(cause) ?? .suggestedTime) : nil
    }
}

/// Where a call-off request stands (Date 11): `open` waits for an answer; `kept` means the other person answered Keep the
/// date. An agreed request is no longer an active date -- it is an outcome. The raw value is the wire value.
enum CallOffStatus: String, CaseIterable, Hashable, Sendable {
    case open, kept

    static func fromWire(_ wire: String?) -> CallOffStatus? { wire.flatMap(CallOffStatus.init(rawValue:)) }
}

/// The date's call-off request (Date 11, SHOWUP-215), from either side: when it was sent and the time after which no answer
/// counts as the requester's cancel. `requestedByYou` says whose it is. Android's `CallOff`.
struct CallOff: Equatable, Sendable {
    var sentAt: Date
    var deadline: Date
    /// The viewer sent the request (A, B, F, I) rather than received it (D, E).
    var requestedByYou: Bool = false
    var status: CallOffStatus = .open
    /// When the other person answered Keep the date; set with `kept`.
    var answeredAt: Date? = nil

    /// The request waits for the viewer's answer: the Date screen's hoisted card (E) and the chat's D.
    var awaitsYou: Bool { !requestedByYou && status == .open }
}

/// Everything the Date screen renders. Time and place are the latest AGREED values.
struct ActiveDate: Equatable, Sendable {
    var id: String
    var meetAt: Date
    /// `today` or `tomorrow`, by the Check-In's 7am day, from the server -- as Search's.
    var meetDay: String
    /// meetAt − 1:30: when Coordinate opens.
    var unlockAt: Date
    var coordinateOpen: Bool
    var place: DatePlace?
    var match: DateMatch
    var motivationYou: String?
    var motivationThem: String?
    /// §31 vibes both chose, in the match's order.
    var sharedVibes: [String]
    var sharedInterests: [String]
    var unread: DateUnread?
    /// The viewer has opened the chat past its tutorial on this date (Date 02); false shows the tutorial.
    var chatTutorialSeen: Bool
    /// Date 05: the cutoff, the later slots and the open suggestions. Nil from a server before Date 05, which shows
    /// no change tile or chip (the one gate, `ChangeRules`).
    var change: DateChange? = nil
    /// Date 05: the match's open suggestion with the earliest deadline, for the hoisted request card.
    var changeRequest: ChangeSuggestion? = nil
    /// Date 06 / 07: the end and cancel routes are on (the server's `DATE_ENDS_ENABLED`). False renders no entry for either.
    var endsEnabled: Bool = false
    /// The payload's Date 03 `imHere` block as read (SHOWUP-211); nil for a date built without one (samples, previews,
    /// tests). Read it through `imHere`.
    var imHereBlock: ImHere? = nil
    /// Date 01 update (SHOWUP-212): the Change meet time pill may show (the server's three conditions; false from a
    /// server with no `change` block).
    var changeAllowed: Bool = false
    /// Date 01 update: Cancel my date is gone for good, and why. Nil while the link is there.
    var cancelLinkGone: CancelLinkGone? = nil
    /// Date 11: the call-off request of this date, from either side, while it is `open` or `kept`.
    var callOff: CallOff? = nil
    /// Date 11: the viewer may ask to call the date off together now (they sent "I can't make it today", it is before the
    /// meet time, no request exists and the date is confirmed). Absent from an older server: false.
    var canCallOff: Bool = false

    /// Date 03 I'm here (SHOWUP-211): the viewer's state, `met`, the window and whether the other person is here -- the
    /// one source for everything that used to read the arrival check-in (the footer, cancel, End date, the other
    /// person's card). A date built without a block has nobody here yet, its window taken from `meetAt`. Android's
    /// `ActiveDate.imHere`, whose default is `ImHere.initial(meetAt)`; a Swift memberwise init cannot default one field
    /// from another, so the block is stored optional and defaulted here.
    var imHere: ImHere {
        get { imHereBlock ?? ImHere.initial(meetAt) }
        set { imHereBlock = newValue }
    }

    /// The other person's request, waiting for the viewer: what the Date screen hoists (E). The viewer's own request, and one
    /// the other person answered Keep on, are the chat's alone.
    var callOffForYou: CallOff? { callOff.flatMap { $0.awaitsYou ? $0 : nil } }

    /// The viewer's own I'm here is stored (a tap, a scan, or being confirmed): `imHere.state` is not `none`.
    var youHere: Bool { imHere.state != ImHereState.none }
}

/// A date that ended -- by a cancel (Date 07) or by an end (Date 06) -- that the viewer has
/// not seen yet: the other person's first name and whether the viewer ended it. Shown once; after it is marked
/// seen the read is `.none`. `reason` says how it ended; `partnerScreen` is set only for the match of a Date 06 end.
struct EndedOutcome: Hashable, Sendable {
    var dateId: String
    var name: String
    var endedByYou: Bool
    /// The match's first photo, as the server sent it: G or H drawn with no date held, at the next launch.
    var photoUrl: URL? = nil
    var reason: OutcomeReason = .chat
    var partnerScreen: PartnerScreen? = nil
    /// Date 08: the two met for a fact when a Date 06 end landed. Flow 10 picks frame C's review by it.
    var metConfirmed: Bool = false
    /// The latest agreed meet time, for Date 09's `{time}`; nil from a server that does not send it.
    var meetAt: Date? = nil
    /// Date 07 G / H: the other person's message, as the server stored it (trimmed). Set only for the person cancelled
    /// on; nil for the canceller, for a legacy cancel with no message and after the canceller's account was deleted.
    var cancelMessage: String? = nil
    /// Date 07: the viewer had their own I'm here when the date was cancelled on them, which picks H over G.
    var youWereHere: Bool = false
    /// Date 11, reason `called_off`: the viewer's OWN stored Match again answer, so the toggle survives process death. Never
    /// the other person's.
    var matchAgain: MatchAgainAnswer? = nil
    /// Date 11, reason `cancelled`: where the cancel started. `calloffExpired` with `endedByYou` is frame L.
    var cancelEntry: CancelEntry? = nil
    /// Set when the server closed the date (Date 09, Date 12): which case this person sees.
    var endCase: EndCase? = nil
}

/// The Match again answer (registry Date 11). The raw value is the wire value.
enum MatchAgainAnswer: String, CaseIterable, Hashable, Sendable {
    case yes, no

    static func fromWire(_ wire: String?) -> MatchAgainAnswer? { wire.flatMap(MatchAgainAnswer.init(rawValue:)) }
}

/// How an ended date ended, the server's `reason`. The raw value is the wire value.
enum OutcomeReason: String, CaseIterable, Hashable, Sendable {
    case chat, cancelled, met, partnerNoShow = "partner_no_show", uncomfortable
    /// Both agreed to call the date off together (Date 11): J, or K for the person with a stored I'm here.
    case calledOff = "called_off"
    /// The +2 h switch closed the date; nobody ended it (Date 09).
    case timedOut = "timed_out"
    /// The other person's account was blocked or deleted while the date was on (Date 12). Never says which.
    case accountGone = "account_gone"

    /// A payload with no reason is an older server's, from when the chat was the only way a date ended.
    static func fromWire(_ wire: String?) -> OutcomeReason { wire.flatMap(OutcomeReason.init(rawValue:)) ?? .chat }
}

/// Which screen the MATCH of a Date 06 end sees (Date 08, frames A to E), as the server picked it from both people's
/// facts at the end, or Date 09's for both people of a timed-out date. Android's `PartnerScreen`.
enum PartnerScreen: String, CaseIterable, Hashable, Sendable {
    /// A: the other person ended with No and you never tapped I'm here.
    case endedNotConfirmed = "ended_not_confirmed"
    /// B: the same end, and you had tapped I'm here.
    case endedDidntFind = "ended_didnt_find"
    /// C: the other person ended with Yes, we met, or after you had met for a fact.
    case endedMet = "ended_met"
    /// D: the other person confirmed you with "{name} is here", then ended the date.
    case confirmedYou = "confirmed_you"
    /// E: the other person did not feel comfortable.
    case endedUncomfortable = "ended_uncomfortable"
    case dateTimedOut = "date_timed_out"
    /// Date 12: the other person's account is gone. Only the person left on the date gets it.
    case datePartnerAccountGone = "date_partner_account_gone"

    static func fromWire(_ wire: String?) -> PartnerScreen? { wire.flatMap(PartnerScreen.init(rawValue:)) }
}

/// What a date the SERVER closed is for this person, fixed at the close from the facts (never derived here). Date 09's five
/// cases (SHOWUP-218) and Date 12's three (SHOWUP-219), each with the `screen` it belongs to. Android's `EndCase`.
enum EndCase: String, CaseIterable, Hashable, Sendable {
    /// 09 A: met for a fact.
    case met
    /// 09 B: both tapped I'm here, no scan.
    case both
    /// 09 C: only this person tapped.
    case you
    /// 09 D: only the other person tapped.
    case other
    /// 09 E: nobody tapped. Not named `none`: on an `EndCase?` that would read as `Optional.none`.
    case nobody = "none"
    /// 12 A: the account went before the meet time.
    case goneBeforeMeet = "gone_before_meet"
    /// 12 B: from the meet time, with this person's own I'm here.
    case goneHere = "gone_here"
    /// 12 C: from the meet time, without it.
    case goneNotHere = "gone_not_here"

    var screen: PartnerScreen {
        switch self {
        case .met, .both, .you, .other, .nobody: return .dateTimedOut
        case .goneBeforeMeet, .goneHere, .goneNotHere: return .datePartnerAccountGone
        }
    }

    static func fromWire(_ wire: String?) -> EndCase? { wire.flatMap(EndCase.init(rawValue:)) }
}

/// What `GET /me/date` found: a date, an ended-in-chat outcome to show, or neither. A failed call is the
/// `Result`'s.
enum DateRead: Equatable, Sendable {
    case active(ActiveDate)
    case ended(EndedOutcome)
    case none
}
