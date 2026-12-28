// CancelRules.swift
// ShowUp · Date 07's plain rules (SHOWUP-214; the 198 penalty guard is retired). Android's `CancelRules.kt`.
//
// The message's 20 to 300 rule, the counter's danger threshold, the surrogate-safe cut, and which parts of the sheet
// show. Lengths are UTF-16 code units (`utf16.count`), as the server's JS `.length` and Kotlin's `String.length` count
// them, never Swift's `String.count` (R3, R7): an emoji is two units here and one `Character`.
//
// The time tile follows `timeChangePossible` -- the Date screen's pill and Date 05's gate, one check, never a copy --
// and `Message {name}` follows the chat alone. `minutesBeforeStart` is the Date screen's (`DateRules.swift`).

import Foundation

/// The message's bounds (the ticket's 10 Dec 2026 decision): at least 20 once trimmed, at most 300 as typed.
let cancelNoteMin = 20
let cancelNoteMax = 300
/// The counter turns to the danger ink from here, counting the raw text.
let cancelNoteWarnAt = 280

/// The message as the server will read it: trimmed of whitespace and newlines at both ends.
func cancelNoteTrimmed(_ note: String) -> String { note.trimmingCharacters(in: .whitespacesAndNewlines) }

/// `Cancel my date` is enabled only from 20 characters of the TRIMMED text: nineteen plus spaces stays disabled.
func canCancelWith(_ note: String) -> Bool { cancelNoteTrimmed(note).utf16.count >= cancelNoteMin }

/// The counter's `{n}`: the RAW length, spaces included.
func cancelNoteCount(_ note: String) -> Int { note.utf16.count }

/// The counter's danger ink from 280.
func cancelCounterDanger(_ note: String) -> Bool { note.utf16.count >= cancelNoteWarnAt }

/// `note` cut to 300 UTF-16 units, never inside a character: a paste that runs past it keeps what fits, and a
/// surrogate pair (or any grapheme) that would straddle the limit is dropped whole, so the text stays valid.
func cappedNote(_ note: String) -> String {
    guard note.utf16.count > cancelNoteMax else { return note }
    var out = ""
    for character in note {
        if out.utf16.count + String(character).utf16.count > cancelNoteMax { break }
        out.append(character)
    }
    return out
}

/// The sheet's chat state at `now`: the chat opens at meet - 1:30 and only then, so the screen's own clock decides, with
/// the server's word (`coordinateOpen`) as the Date screen reads it (`dateState`).
func cancelChatOpen(_ date: ActiveDate, now: Date) -> Bool {
    dateState(now: now, unlockAt: date.unlockAt, unread: date.unread, coordinateOpen: date.coordinateOpen) != .locked
}

/// `Change meet time` and its line show while a time change is possible: before meet - 0:45, neither person here, a later
/// slot in the other person's availability. The Date screen's own check (`timeChangePossible`).
func cancelTimeTileShown(_ date: ActiveDate, now: Date) -> Bool { timeChangePossible(date, now: now) }

/// The solution box holds the tile (with its line), `Message {name}` (with its line), or both; with neither there is
/// no box -- a heading with nothing under it is never drawn (decided 21 Dec 2026, reported to Esma).
func cancelSolutionShown(timeTile: Bool, chatOpen: Bool) -> Bool { timeTile || chatOpen }

/// The red link shows while the date is active (a date is only passed here while it is), until THIS user's own I'm here
/// is stored (SHOWUP-211: the cancel block reads `imHere`, R3) -- the other person's does not hide it -- and the end
/// routes are on (R1: a cancel with nowhere to land stays hidden in production).
func cancelLinkShown(_ date: ActiveDate) -> Bool { date.endsEnabled && !date.youHere }

/// ① `{day} · {meet} · {place}`. The ticket draws `Tonight · 19:00 · Cafe Krone` for a 19:00 date today (Esma, 21 Dec 2026:
/// follow the ticket). "Tonight" only fits an evening, so a date today before `tonightFromHour` reads `Today`, and a date
/// tomorrow reads `Tomorrow`, as the Date screen's header line does. Android's `guardPill`.
func guardPill(_ date: ActiveDate, zone: TimeZone) -> String {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = zone
    let day: String
    if date.meetDay == "tomorrow" {
        day = ChatCopy.tomorrow
    } else if calendar.component(.hour, from: date.meetAt) >= tonightFromHour {
        day = CancelCopy.tonight
    } else {
        day = ChatCopy.today
    }
    return [day, meetTime(date.meetAt, zone: zone), date.place?.name].compactMap { $0 }.joined(separator: " · ")
}

/// The local hour from which a date today is "Tonight" on the pill.
let tonightFromHour = 17

/// G or H: the other person called the date off.
func cancelledOnYou(_ outcome: EndedOutcome) -> Bool { outcome.reason == .cancelled && !outcome.endedByYou }

/// Where an ended date goes for the person who finds it ended: Date 07's F (the canceller) or G / H (the one cancelled on), Date 11's
/// J / K (called off together, both people) or L (the requester's expired request), Date 08's screen (with the payload the server
/// picked), or the landing after an end. Android's `EndedRoute`; the screen rides in the case, so no caller unwraps it.
enum EndedRoute: Equatable { case cancelledByYou, partnerCancelled, calledOff, callOffExpired, partnerEnded(PartnerScreen), land }

/// ONE decision for every way an end reaches a person (the Date screen's read, the chat's poll and its 409 re-read).
/// A date the SERVER closed is Date 09's or 12's screen by its case. Then: both agreed to call it off is J / K, the requester's expired request is L, a
/// cancel by you is F, a cancel by the other person is G or H, a Date 06 end by the other person is Date 08 (the server sends
/// `EndedOutcome.partnerScreen` only to the match; an older server sends none, so that end lands), everything else -- Date 06's
/// own end, and an old date that ended in the chat (retired, SHOWUP-215: nothing to show) -- lands (flow 10 plugs in there).
func endedRoute(_ outcome: EndedOutcome) -> EndedRoute {
    // A date the server closed comes FIRST (Date 09, SHOWUP-218; Date 12, SHOWUP-219): nobody on it ended it, so its screen shows
    // whatever `endedByYou` or `partnerScreen` say. One with no case this build knows lands: the screen states whether the date
    // counts, and that is never guessed.
    if outcome.reason == .timedOut || outcome.reason == .accountGone {
        return outcome.endCase.map { EndedRoute.partnerEnded($0.screen) } ?? .land
    }
    if outcome.reason == .calledOff { return .calledOff }
    if isCallOffExpired(outcome) { return .callOffExpired }
    if outcome.reason == .cancelled { return outcome.endedByYou ? .cancelledByYou : .partnerCancelled }
    if let screen = outcome.partnerScreen, !outcome.endedByYou { return .partnerEnded(screen) }
    return .land
}

/// Date 08's once-per-ended-date gate, in one place for the Date screen's hook. The hook runs on appear (an end a
/// Settings read stored before the Date screen existed) and on every change, so it sees one end several times: the
/// screen to show the first time, nil after.
func partnerEndedToShow(_ outcome: EndedOutcome, once: inout LandedOnce) -> PartnerScreen? {
    guard case .partnerEnded(let screen) = endedRoute(outcome), once.first(outcome.dateId) else { return nil }
    return screen
}

/// The field's VoiceOver label: its title and the counter's state, so the person hears how much is typed and what is left
/// as they land on it. Not ticket copy: it is spoken, never drawn.
func cancelNoteAccessibilityLabel(name: String, count: Int) -> String {
    "\(CancelCopy.noteLabel(name)), \(count) of \(cancelNoteMax) characters"
}
