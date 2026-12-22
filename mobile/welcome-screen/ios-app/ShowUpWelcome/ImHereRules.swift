// ImHereRules.swift
// ShowUp · I'm here's plain rules and its one state, in the app's own types (SHOWUP-211, Date 03). Android's
// `ImHereRules.kt`, value for value.
//
// Pure: every value here is a number from the ticket, the reference (`screen-imhere-reference.jsx`) or the proof
// rules §4–§5, and every function is tested with no screen. The checks that decide whether an I'm here counts (50 m,
// the window, the 60 s clock rule) live on the SERVER; the app only enables the bar on its own clock and sends what it
// read.
//
// ONE MODULE, ONE NAME. `isFresh`, `minutesVsStart` and the two fix constants moved here from the retired check-in's
// `ArrivalRules.swift` (SHOWUP-211): Date 06's events and I'm here's read the same minutes.

import Foundation

// MARK: - the numbers

/// The window opens this many minutes before the latest agreed meet time (proof rules §4) ...
let opensMinutesBefore = 10

/// The date ends this many minutes after the latest agreed meet time (Date 09's +2 h close; the server refuses every
/// I'm here call from then on, and the code expires). Until the close ships, nothing in the app may offer what the
/// server now refuses.
let dateEndsMinutesAfter = 120

/// From the date's end on (the server's rule is `now < meet + 2 h`, so the instant itself is over).
func dateOver(_ meetAt: Date, now: Date) -> Bool { now >= meetAt.addingTimeInterval(TimeInterval(dateEndsMinutesAfter * 60)) }

/// ... and closes this many minutes after it. Scan and "{name} is here" stay possible after it, until the date ends.
let closesMinutesAfter = 30

/// How far from the meeting point an I'm here may be. Measured on the server only; the app never shows a distance.
let reachMetres = 50

/// A phone clock further than this from the server's is ignored and the server's time decides (8 Dec 2026). The app
/// sends its clock with every tap; it does not apply this rule itself.
let clientClockToleranceMs = 60_000

/// While the Date screen or one of its I'm here overlays is open, the date is read again this often (D1).
let imHereRefreshMs = 5_000

/// How long one location read may take before the person sees E (R14).
let locationFixTimeoutMs = 10_000

/// The worst reported accuracy, in metres, an I'm here fix may have (Date 03 addendum 1, A3). A fix reporting MORE than
/// this is no fix: frame E, nothing sent. Exactly this is allowed, and so is a fix that reported no accuracy (nil).
/// The server holds the same number (`ACCURACY_LIMIT_METRES`) and answers `inaccurate` past it.
let accuracyLimitMetres: Double = 100

/// Whether a fix's reported accuracy is good enough to send: nil (none reported) and exactly the limit pass.
func accuracyAllowed(_ accuracyM: Double?) -> Bool {
    guard let accuracyM else { return true }
    return accuracyM.isFinite && accuracyM >= 0 && accuracyM <= accuracyLimitMetres
}

/// The oldest a location fix may be (R14), in seconds: a cached answer is not where the person is now. Android's
/// `MAX_FIX_AGE_MS`; CoreLocation stamps a fix with a `Date`, so the age is a `TimeInterval` here.
let maxFixAge: TimeInterval = 30

/// The longest code the server reads (`ImHereScanDto.code`, maxLength): anything longer is not ours, and is P at once.
let maxCodeLength = 4096

/// The Q-once slot's key prefix (R10): `su.imhere.q.<dateId>`, one per person per date on a device.
let bothHereSlotPrefix = "su.imhere.q."

/// The slot that remembers Q was shown for `dateId` on this device.
func bothHereSlot(_ dateId: String) -> String { bothHereSlotPrefix + dateId }

// MARK: - the registry's value sets (enums.json 1.4.44)

/// §41 `arrival_entry`: where the tap started. `wrapup` is RETIRED (End date now needs your own I'm here, so it never
/// starts one) and has no case here, so nothing can send it. The raw value is the wire value.
enum ImHereEntry: String, CaseIterable, Sendable {
    /// The I'm here bar.
    case dateScreen = "date_screen"
    /// I'm here on the other person's "{name} is here" card (frame N).
    case coordinateCard = "coordinate_card"
    /// The chat's I arrived chip (Date 02 wires it).
    case chatChip = "chat_chip"
    /// Report a problem → "Tap I'm here first" (Date 06 wires it).
    case report = "report"

    var wire: String { rawValue }
}

/// §53 `arrival_fail_reason`: why an attempt stored nothing. Never a distance.
enum ImHereFailReason: String, CaseIterable, Sendable {
    case noFix = "no_fix"
    case tooFar = "too_far"
    case notSaved = "not_saved"
    case scanFailed = "scan_failed"
    /// Precise location is off (Date 03 addendum 1, registry 1.4.49); sent by the approximate-location sheet.
    case approximate = "approximate"

    var wire: String { rawValue }
}

/// §54 `arrival_code_reason`: why the viewer's code is shown.
enum ImHereCodeReason: String, CaseIterable, Sendable {
    /// H: after your own I'm here, confirmed, waiting for the scan.
    case first = "first"
    /// I: Show your code instead, after E or G (not confirmed yet).
    case fallback = "fallback"
    /// L: from the date status bar's "{name} is here".
    case partnerHere = "partner_here"

    var wire: String { rawValue }
}

// MARK: - the one state

/// The viewer's I'm here: none until stored (a tap, a scan, or being confirmed), you alone, both once the other is too.
/// Declared in the order the facts move, which `laterState` relies on.
enum ImHereState: String, CaseIterable, Sendable {
    case none
    case you
    case both

    var wire: String { rawValue }

    /// An unknown value is `none`: the bar shows, and the server decides what a tap does.
    static func fromWire(_ wire: String?) -> ImHereState {
        wire.flatMap(ImHereState.init(rawValue:)) ?? ImHereState.none
    }

    /// The position in none → you → both.
    fileprivate var rank: Int { ImHereState.allCases.firstIndex(of: self) ?? 0 }
}

/// Where a clock is against the window: before meet − 10, inside it (both edges count), after meet + 30.
enum ImHereWindow: String, CaseIterable, Sendable {
    case before
    case open
    case closed

    var wire: String { rawValue }

    static func fromWire(_ wire: String?) -> ImHereWindow? { wire.flatMap(ImHereWindow.init(rawValue:)) }
}

/// The date payload's `imHere` block, in the app's own types. Never a method, a place, a distance or the other
/// person's id: the server sends none, and nothing here could hold one.
struct ImHere: Equatable, Sendable {
    var state: ImHereState
    /// They met for a fact: a code scan, or one confirmed the other. Both GPS taps alone leave it false.
    var met: Bool
    /// The SERVER's clock against the window at the read. The bar uses the phone's own clock (`windowAt`).
    var window: ImHereWindow
    var opensAt: Date
    var closesAt: Date
    /// The other person's I'm here is stored.
    var partnerHere: Bool
    /// When it was stored: the time on the "{name} is here" card (N). Nil while `partnerHere` is false.
    var partnerHereAt: Date?
    /// Once both are here: the viewer's Match Mate question id for Q. Nil before, or with too few questions.
    var iceBreakerId: String?

    /// Nobody here yet, for a date read with no block (samples, previews): the window from `meetAt`.
    ///
    /// The edges are computed through `windowEdge`, not `opensAt(_:)` / `closesAt(_:)`: inside this type those names
    /// are its own properties, which hide the module's functions of the same name.
    static func initial(_ meetAt: Date) -> ImHere {
        ImHere(state: ImHereState.none, met: false, window: .before,
               opensAt: windowEdge(meetAt, minutes: -opensMinutesBefore),
               closesAt: windowEdge(meetAt, minutes: closesMinutesAfter),
               partnerHere: false, partnerHereAt: nil, iceBreakerId: nil)
    }
}

/// meet − 10.
func opensAt(_ meetAt: Date) -> Date { windowEdge(meetAt, minutes: -opensMinutesBefore) }

/// meet + 30.
func closesAt(_ meetAt: Date) -> Date { windowEdge(meetAt, minutes: closesMinutesAfter) }

private func windowEdge(_ meetAt: Date, minutes: Int) -> Date { meetAt.addingTimeInterval(TimeInterval(minutes * 60)) }

/// Where `now` is against the window, both edges inclusive as on the server: 18:50:00 and 19:30:00 are open for a
/// 19:00 date. The phone enables the bar by this; a tap the server's clock refuses comes back `outside_window` and the
/// date is read again (ruling T1-1).
func windowAt(_ opensAt: Date, _ closesAt: Date, _ now: Date) -> ImHereWindow {
    if now < opensAt { return .before }
    if now > closesAt { return .closed }
    return .open
}

/// The two facts only ever move forward (a fact stands, proof rules §4): a read that started before a write landed
/// must not take the footer back. The farther of `held` and `read`.
func laterState(_ held: ImHereState, _ read: ImHereState) -> ImHereState { read.rank > held.rank ? read : held }

// MARK: - what the footer shows (R15)

/// The Date screen's footer slot: swapped on the state, never positioned by Y.
enum ImHereFooter: Equatable, Sendable {
    /// `ImHereBar` (A · B · C): until your own I'm here.
    case bar
    /// `DateStatusBar` K: you are here, {name} not confirmed -- `{name} is here` over `End date`, stacked.
    case statusWaiting
    /// `DateStatusBar` M: both confirmed -- `End date` only.
    case statusBoth
}

func footerFor(_ state: ImHereState) -> ImHereFooter {
    switch state {
    case .none: return .bar
    case .you: return .statusWaiting
    case .both: return .statusBoth
    }
}

// MARK: - times and the analytics minute

/// `18:50`: a window time on the phone's clock, 24-hour and zero-padded, built from the hour and minute with no locale's
/// formatter, so no device language turns it into `18.50` or adds `Uhr` (Android formats in `Locale.ROOT` for the same
/// reason). The ticket draws every `{meet − 10}` / `{meet + 30}` this way.
func imHereClock(_ at: Date, zone: TimeZone) -> String {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = zone
    let parts = calendar.dateComponents([.hour, .minute], from: at)
    return twoDigits(parts.hour ?? 0) + ":" + twoDigits(parts.minute ?? 0)
}

private func twoDigits(_ value: Int) -> String { value < 10 ? "0" + String(value) : String(value) }

/// Whole minutes from the latest agreed meet time to `now`: negative before, truncated toward zero -- the server's
/// `minutes_vs_start`, so both sides' events agree.
func minutesVsStart(_ meetAt: Date, _ now: Date) -> Int {
    let seconds = Int(now.timeIntervalSince1970.rounded(.down)) - Int(meetAt.timeIntervalSince1970.rounded(.down))
    return seconds / 60
}

/// Whether a position stamped `timestamp` is fresh enough to send (R14). CoreLocation may answer from a recent cache,
/// so the fix's own clock is checked: inclusive at 30 s; a stamp a hair ahead of now counts as fresh.
func isFresh(_ timestamp: Date, now: Date) -> Bool { now.timeIntervalSince(timestamp) <= maxFixAge }
