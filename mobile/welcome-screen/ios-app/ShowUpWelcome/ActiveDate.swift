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
    var attendedCount: Int
}

/// The newest unread message from the match. `reason` is its chip, nil for a message sent with none.
struct DateUnread: Equatable, Sendable {
    var count: Int
    var reason: ChatReason?
    var body: String?
    var sentAt: Date
}

/// The match's committed arrival (SHOWUP-195): shown until the viewer opens the chat or taps the card.
struct DateArrival: Equatable, Sendable {
    var checkedInAt: Date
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
    /// The viewer has a committed arrival check-in (Date 03).
    var checkedIn: Bool
    /// The viewer has opened the chat past its tutorial on this date (Date 02); false shows the tutorial.
    var chatTutorialSeen: Bool
    /// The match's committed check-in the viewer has not seen; nil once seen (Date 03).
    var arrival: DateArrival? = nil
    /// Date 05: the cutoff, the later slots and the open suggestions. Nil from a server before Date 05, which shows
    /// no change tile or chip (the one gate, `ChangeRules`).
    var change: DateChange? = nil
    /// Date 05: the match's open suggestion with the earliest deadline, for the hoisted request card.
    var changeRequest: ChangeSuggestion? = nil
    /// Date 06 / 07: the end and cancel routes are on (the server's `DATE_ENDS_ENABLED`). False renders no entry for either.
    var endsEnabled: Bool = false
    /// Date 07: the Show-up Rate points a cancel costs, as the server's rate config says; never a number written in the app.
    var cancelPenaltyPoints: Int = 0
}

/// A date that ended -- in the chat (Date 02), by a cancel (Date 07) or by an end (Date 06) -- that the viewer has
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
    /// The latest agreed meet time, for Date 09's `{time}`; nil from a server that does not send it.
    var meetAt: Date? = nil
    /// The NAME of the latest agreed place, for the review's `{place}` (SHOWUP-203); nil when the date had no venue or the
    /// server does not send it.
    var placeName: String? = nil
    /// Which review the viewer owes, as the server picked it; nil when the date carries none. Read leniently (R5).
    var reviewVariant: ReviewVariant? = nil
    /// The viewer's own review of this date is sent.
    var reviewSent: Bool = false
}

/// How an ended date ended, the server's `reason`. The raw value is the wire value.
enum OutcomeReason: String, CaseIterable, Hashable, Sendable {
    case chat, cancelled, met, partnerNoShow = "partner_no_show", uncomfortable
    /// The +2 h switch closed the date; nobody ended it (Date 09).
    case timedOut = "timed_out"

    /// A payload with no reason is an older server's, from when the chat was the only way a date ended.
    static func fromWire(_ wire: String?) -> OutcomeReason { wire.flatMap(OutcomeReason.init(rawValue:)) ?? .chat }
}

/// Which screen the MATCH of a Date 06 end sees (Date 08), as the server picked it.
enum PartnerScreen: String, CaseIterable, Hashable, Sendable {
    case dateClosedPositive = "date_closed_positive"
    case youNoShowed = "you_no_showed"
    case dateEndedDiscomfort = "date_ended_discomfort"
    case dateTimedOut = "date_timed_out"

    static func fromWire(_ wire: String?) -> PartnerScreen? { wire.flatMap(PartnerScreen.init(rawValue:)) }
}

/// What `GET /me/date` found: a date, an ended-in-chat outcome to show, or neither. A failed call is the
/// `Result`'s.
enum DateRead: Equatable, Sendable {
    case active(ActiveDate)
    case ended(EndedOutcome)
    case none
}
