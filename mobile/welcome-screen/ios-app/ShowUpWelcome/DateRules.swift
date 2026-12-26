// DateRules.swift
// ShowUp · the Date screen's rules, as plain functions (SHOWUP-193)
//
// Which state the screen is in, the minutes every event carries, where a launch opens, and every
// string built from values. No view, so each is tested without one (`DateRulesTests`); Android has
// the same functions under the same names (`DateRules.kt`, `DateRouting.kt`).

import Foundation

/// The three time states. D, the full scroll, is not a state -- it is the same screen, scrolled.
///
/// UNREAD ONLY ONCE OPEN. A message cannot arrive before the chat opens, and if one somehow had, the
/// locked card has nothing to hoist: it is not tappable and has no reply.
enum DateState: Equatable, Sendable { case locked, available, unread }

/// `coordinateOpen` is the server's word at the last read: the device clock flips the card at
/// `unlockAt`, and the foreground re-read corrects a clock that is behind (spec section 3).
func dateState(now: Date, unlockAt: Date, unread: DateUnread?, coordinateOpen: Bool = false) -> DateState {
    if !coordinateOpen && now < unlockAt { return .locked }
    return unread != nil ? .unread : .available
}

/// Whether a card is hoisted under the hero: the other person's "{name} is here" (Date 03 N), the other person's call-off
/// request (Date 11, SHOWUP-212 R12), the match's change request (Date 05) or an unread message, in that order (the
/// reference's `CoordinateModule`: a call-off ends the date, a request has a deadline, a message does not). The slot
/// holds one. `arrival` is `arrivalCard`'s answer.
func hoisted(_ state: DateState, _ arrival: Date?, _ request: ChangeSuggestion? = nil, _ callOff: CallOff? = nil) -> Bool {
    arrival != nil || callOff != nil || request != nil || state == .unread
}

/// The call-off card shows: the server sent one and N, which outranks it, is not in the slot.
func callOffShown(_ date: ActiveDate, arrival: Date?) -> Bool { arrival == nil && date.callOffForYou != nil }

/// The request card shows: the server sent one and neither N nor a call-off, which outrank it, is in the slot.
func requestShown(_ date: ActiveDate, arrival: Date?) -> Bool {
    arrival == nil && date.callOffForYou == nil && date.changeRequest != nil
}

/// Minutes before the meet time at which the Change meet time pill hides in place: the server's cutoff (R3). Android's
/// `CHANGE_PILL_CLOSES_MIN`.
let changePillClosesMin = 45

/// The locked card's one `Change meet time` pill, and the line over it (R3): in A only (nothing hoisted: a request or a
/// call-off takes the slot), while the server says a change is allowed (no stored I'm here, a later slot exists) and the
/// device clock is before meet - 0:45, so it hides in place as the clock passes. In B and C the chat's chip does the job.
func changePillShown(date: ActiveDate, state: DateState, now: Date) -> Bool {
    state == .locked
        && date.changeRequest == nil && date.callOffForYou == nil
        && timeChangePossible(date, now: now)
}

/// A later time can still be asked for: the server's three conditions (`changeAllowed`: nobody has a stored I'm here, a
/// later slot exists) and the clock before meet - 0:45. ONE check for the Date screen's pill and Date 07's `Change meet
/// time` tile (SHOWUP-214 R6), so the sheet never offers what the screen has already taken away. Android's tile reads
/// Date 05's `changeKindAvailable` instead; the server builds `changeAllowed` and `change` from the same facts (no I'm
/// here, a later slot, before meet - 0:45), so the two agree.
func timeChangePossible(_ date: ActiveDate, now: Date) -> Bool {
    date.changeAllowed && now < date.meetAt.addingTimeInterval(-TimeInterval(changePillClosesMin * 60))
}

/// What the end of the scroll holds in place of Date 07's old link (R6 to R8).
enum CancelSlot: Equatable, Sendable {
    /// The red `Cancel my date` link.
    case link
    /// The link is gone for good: the quiet line says why and where to go instead.
    case quietLine(String)
    /// Nothing: the ends are off, or the viewer's own I'm here is stored (G).
    case none
}

/// The link or its quiet line, from the date (R6 to R8). Shown only while the ends are on and the viewer's own I'm here is
/// not stored (being confirmed counts: `youHere`); `cancelLinkGone` swaps the link for the line. `{meet - 1:30}` is the
/// `unlockAt`; the chat-open variant follows `state`, which already honours the server's `coordinateOpen`.
func cancelSlot(date: ActiveDate, state: DateState, zone: TimeZone) -> CancelSlot {
    guard cancelLinkShown(date) else { return CancelSlot.none }
    switch date.cancelLinkGone {
    case nil: return .link
    case .cantMakeIt?: return .quietLine(DateCopy.quietCantMakeIt(date.match.name))
    case .suggestedTime?:
        return .quietLine(state == .locked
            ? DateCopy.quietSuggestedLocked(meetTime(date.unlockAt, zone: zone))
            : DateCopy.quietSuggestedOpen)
    }
}

/// How the date works, row 2's `From {meet - 10} to {meet + 30}.`: the I'm here window the bar reads, one source.
func worksWindowLine(date: ActiveDate, zone: TimeZone) -> String {
    DateCopy.worksImHereSub(meetTime(date.imHere.opensAt, zone: zone), meetTime(date.imHere.closesAt, zone: zone))
}

/// Date 03 N, the other person's "{name} is here" card: when their I'm here was stored (`imHere.partnerHereAt`), unless
/// this phone cleared it this session (`seenAt`: `Open chat` on the card) and no later one has come since. The server
/// keeps the fact forever; whether the card still shows is this phone's (SHOWUP-211). Nil: no card. Android's
/// `arrivalCard`.
func arrivalCard(_ date: ActiveDate, seenAt: Date?) -> Date? {
    guard date.imHere.partnerHere, let at = date.imHere.partnerHereAt else { return nil }
    if let seenAt, at <= seenAt { return nil }
    return at
}

/// Date 03 addendum 1 (A4), frame B: the I'm here window is closed on `now`. Derived from the bar's own `windowAt`, which
/// keeps meet + 30 itself open: closed strictly after `imHere.closesAt`, so the bar and the card never disagree about a
/// second the server would still take. The "{name} is here" card then has no `I'm here`: it would be a button the server
/// refuses. Evaluated with the screen's clock (`DateUi.now`), so the card flips in place while it is open.
/// Android's `hereClosed`.
func hereClosed(date: ActiveDate, now: Date) -> Bool {
    windowAt(date.imHere.opensAt, date.imHere.closesAt, now) == .closed
}

/// Whole minutes from `now` to the latest agreed meet time, negative after it, rounded toward zero --
/// the server's `minutesBeforeStart`, so the client's and the server's events agree.
func minutesBeforeStart(meetAt: Date, now: Date) -> Int {
    let seconds = Int(meetAt.timeIntervalSince1970.rounded(.down)) - Int(now.timeIntervalSince1970.rounded(.down))
    return seconds / 60
}

/// `Messaging available from 17:30`, or `… tomorrow from …` "if the date is tomorrow" -- by `meetDay`,
/// the date's own day that the headline shows, so the two never disagree.
func lockedLine(meetDay: String, unlockAt: Date, zone: TimeZone) -> String {
    let time = meetTime(unlockAt, zone: zone)
    return meetDay == "tomorrow" ? DateCopy.coordLockedLineTomorrow(time) : DateCopy.coordLockedLine(time)
}

/// `{place}, {address}` -- what Copy writes, and where Calendar says the event is.
func placeText(_ place: DatePlace) -> String {
    place.address.map { "\(place.name), \($0)" } ?? place.name
}

/// The Share Date sentence. Without a place it ends at the time.
func shareText(_ date: ActiveDate, zone: TimeZone) -> String {
    let time = meetTime(date.meetAt, zone: zone)
    if let place = date.place {
        return DateCopy.shareText(date.match.name, date.meetDay, time, placeText(place))
    }
    return DateCopy.shareTextNoPlace(date.match.name, date.meetDay, time)
}

/// What the OS calendar sheet is pre-filled with. One hour, as the ticket says.
struct CalendarEvent: Equatable, Sendable {
    let title: String
    let start: Date
    let end: Date
    let location: String?
}

func calendarEvent(_ date: ActiveDate) -> CalendarEvent {
    CalendarEvent(
        title: DateCopy.calendarTitle(date.match.name),
        start: date.meetAt,
        end: date.meetAt.addingTimeInterval(3600),
        location: date.place.map(placeText))
}

/// The unread card's `{time}`: `now` within the minute, then the clock time it was sent.
func unreadTime(sentAt: Date, now: Date, zone: TimeZone) -> String {
    now.timeIntervalSince(sentAt) < 60 ? DateCopy.now : meetTime(sentAt, zone: zone)
}

/// `New message` for one, `{n} new` for more.
func unreadTag(_ count: Int) -> String { count == 1 ? DateCopy.unreadOne : DateCopy.unreadMany(count) }

/// About's line: `{area} · {distance} away`. The ticket's `{job}` has no source -- no profile question
/// asks for one -- so the line starts at the area; whatever is missing is left out, never a placeholder.
func aboutLine(district: String?, distanceKm: Int?) -> String? {
    let parts = [district, distanceKm.map { "\(searchDistance($0)) away" }].compactMap { $0 }
    return parts.isEmpty ? nil : parts.joined(separator: " · ")
}

/// Only what matches is shown: the intent line only when both motivations are the same.
func intentShared(_ you: String?, _ them: String?) -> Bool { you != nil && you == them }

/// ⑬'s chips in order -- the shared motivation, then the shared interests -- each with the icon the sheet
/// draws: the kit's `heart` on the motivation; none on an interest, whose reference names (`reading`,
/// `brunch`, `hiking`, `festivals`) are not in the kit's icon set and render nothing.
struct CommonChip: Equatable, Sendable {
    let label: String
    let icon: BrandIcon?
}

func commonChips(_ date: ActiveDate) -> [CommonChip] {
    var chips: [CommonChip] = []
    if intentShared(date.motivationYou, date.motivationThem) {
        chips.append(CommonChip(label: motivationOf(date.motivationThem)?.title ?? date.motivationThem ?? "", icon: .heart))
    }
    chips += date.sharedInterests.map { CommonChip(label: interestLabel($0) ?? $0, icon: nil) }
    return chips
}

/// ⑩ `You both want`: the icon the reference gives a vibe's chip. It names four -- `coffee`,
/// `navigation`, `flame`, and `reading` for Deep conversation, which the kit does not have and so
/// draws nothing -- and no other vibe has one. No icon is invented for the rest.
func vibeIcon(_ id: String) -> BrandIcon? {
    switch id {
    case "coffee_chat": return .coffee
    case "nature_walk": return .navigation
    case "playful": return .flame
    default: return nil
    }
}

/// How the date works, row 1: the agreed place and time, or the time alone with no place.
func worksMeetLine(_ date: ActiveDate, zone: TimeZone) -> String {
    let time = meetTime(date.meetAt, zone: zone)
    return date.place.map { DateCopy.worksMeet($0.name, time) } ?? DateCopy.worksMeetNoPlace(time)
}

/// The time + place card's headline, split so the day can be set italic and violet.
func meetingHeadline(name: String, day: String) -> (lead: String, day: String) { (DateCopy.meetingLead(name), day) }

// MARK: - routing

/// Where a finished profile opens: the Date screen while a date is active, else the Search tab's rule.
///
/// "Signed in → profile complete → active date? → Date screen → otherwise the existing Check-In / Search
/// resume." The date wins over the Check-In gate because an active date blocks Search anyway (the
/// server's `dateLocksUser`). A date read that failed is no date: the launch never opens on a guess.
func launchTarget(date: Result<DateRead, CallFailure>, checkInActive: Bool?) -> FlowScreen {
    if activeDate(date) != nil { return .date }
    // A date ended in the chat and not yet seen (SHOWUP-194): the Date screen's read finds it and shows G
    // or H, which must be seen before Search.
    if endedOutcome(date) != nil { return .date }
    return checkInActive == true ? .checkInSearch : .checkInGate
}

/// The date this read found, or nil for none and for a failed read.
func activeDate(_ read: Result<DateRead, CallFailure>) -> ActiveDate? {
    if case .success(.active(let date)) = read { return date }
    return nil
}

/// The ended-in-chat outcome this read found and the viewer has not seen, or nil.
func endedOutcome(_ read: Result<DateRead, CallFailure>) -> EndedOutcome? {
    if case .success(.ended(let outcome)) = read { return outcome }
    return nil
}

/// How often the Date screen re-reads the date while it is up (SHOWUP-194, the design's §3): the match's End
/// date lands on H within seconds when the app is open. Polling, as the chat's; there is no socket.
let datePollSeconds: TimeInterval = 15

/// `s` with a zero-width space after each hyphen, so a long hyphenated name or district may break after
/// its hyphen, as CSS breaks it -- Android's twin (`DateRules.kt`), where the line breaker would not
/// (the 4 Nov 2026 device audit). Invisible, and silent to VoiceOver.
func breakAfterHyphens(_ s: String) -> String {
    s.replacingOccurrences(of: "-(?!\u{200B})", with: "-\u{200B}", options: .regularExpression)
}

/// `date` with its match's name and district breakable after their hyphens (`breakAfterHyphens`).
func withBreakableNames(_ date: ActiveDate) -> ActiveDate {
    var shown = date
    shown.match.name = breakAfterHyphens(date.match.name)
    shown.match.district = date.match.district.map(breakAfterHyphens)
    return shown
}

// MARK: - Date 05: the purple card's change tags and note, and the request card's text

/// What sits under the time or place value on the purple card: the viewer's own waiting suggestion, or the agreed change.
enum ChangeTagText: Equatable, Sendable {
    /// `Waiting for {name} to agree` / `You suggested {value}`: amber, the BINDING value stays big above it.
    case waiting(String)
    /// `Changed · was {original}`: the ORIGINAL only, never a chain.
    case changed(String)
}

/// The tag under the `kind`'s value (the reference's `shownTag`). The match's pending suggestion never gets one: purple
/// is what is real, orange what needs a reaction (3 Nov 2026). The viewer's own waiting suggestion wins over an earlier
/// agreed change of the same kind: it is the one that needs an answer from the match. `Changed` is hidden after the
/// meet time, and appears only once a change was agreed (the server sends the original then).
func changeTagFor(_ date: ActiveDate, kind: ChangeKind, now: Date, zone: TimeZone) -> ChangeTagText? {
    guard let change = date.change else { return nil }
    if let own = change.pending.first(where: { $0.byYou && $0.kind == kind && $0.status == .pending }) {
        let value = kind == .time ? own.time.map { changeClock($0, zone: zone) } : own.place?.name
        return value.map { ChangeTagText.waiting($0) }
    }
    let was = kind == .time ? change.timeWas.map { changeClock($0, zone: zone) } : change.placeWas
    if let was, now < date.meetAt { return ChangeTagText.changed(was) }
    return nil
}

/// The compact binding note's values: the CURRENT binding time and place and the binding deadline (D).
struct BindingNoteValues: Equatable, Sendable {
    var time: String
    var place: String
    var deadline: String
}

/// One note at the card's bottom while the viewer has ANY own pending suggestion -- one, even with a time and a place.
func bindingNoteFor(_ date: ActiveDate, zone: TimeZone) -> BindingNoteValues? {
    let pending = date.change?.pending.contains { $0.byYou && $0.status == .pending } ?? false
    guard pending else { return nil }
    return BindingNoteValues(time: changeClock(date.meetAt, zone: zone), place: date.place?.name ?? "",
                             deadline: changeClock(changeDeadline(binding: date.meetAt), zone: zone))
}

/// Every string the request card (E, J) draws from the date and the request.
struct RequestCardText: Equatable, Sendable {
    var reason: ChatReason
    var needs: String
    var value: String
    var was: String
    /// `{Type} · {address}`, a place's only.
    var placeLine: String?
    var deadline: String
    var bindingTime: String
    var bindingPlace: String
    /// J's `Messaging opens at {opensAt}`: the unlock, meet - 1:30.
    var opensLine: String
}

func requestCardText(_ date: ActiveDate, request: ChangeSuggestion, now: Date, zone: TimeZone) -> RequestCardText {
    let isTime = request.kind == .time
    return RequestCardText(
        reason: isTime ? .changeTime : .changePlace,
        needs: ChangeCopy.needsAnswer(unreadTime(sentAt: request.createdAt, now: now, zone: zone)),
        value: isTime ? request.time.map { changeClock($0, zone: zone) } ?? "" : request.place?.name ?? "",
        was: isTime ? changeClock(request.wasTime, zone: zone) : request.wasPlaceName ?? "",
        placeLine: isTime ? nil : request.place.map { "\(placeTypeLabel($0.type)) \u{00B7} \($0.address)" },
        deadline: changeClock(request.deadline, zone: zone),
        bindingTime: changeClock(date.meetAt, zone: zone),
        bindingPlace: date.place?.name ?? "",
        opensLine: ChangeCopy.messagingOpens(changeClock(date.unlockAt, zone: zone)))
}
