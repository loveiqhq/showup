// ReviewAnswers.swift
// ShowUp · Review 01's answers and the rules over them (SHOWUP-203). Android's `ReviewAnswers.kt`, rule for rule.
//
// Pure: no UI, no clock, no network. Ported from `screen-rating-reference.jsx` for the branches Review 01 builds:
// `complete`, the shown-block flags (`selfNo`, `showRest`, `showCharms`) and the follow-up removal the ticket asks for
// ("changing an answer removes the follow-ups it no longer asks for and clears their answers").
//
// LATE AND NO ARE STORED AS GIVEN. What opens under them (how late, the heads-up question, the waiting branch) is
// Review 02's; the slots are the `REVIEW 02` markers below and nothing is built in them. Until then a Late or a No is a
// complete answer by itself, exactly as the server (`review-rules.ts`) accepts it.

import Foundation

/// Registry section 48 `attendance`. The raw value is the wire value.
enum Attendance: String, CaseIterable, Sendable { case onTime = "on_time", late, no }

/// A Yes / No question; an unanswered one is nil in `ReviewAnswers`. `label` is what the segment shows.
enum YesNo: CaseIterable, Sendable {
    case yes, no

    var label: String { self == .yes ? "Yes" : "No" }
}

/// The most a "where did you meet" answer may hold: the server's `MAX_PLACE_TEXT`. UTF-16 units, as the server counts.
let maxPlaceText = 200

/// The time picker's value as the server takes it (`HH:mm`, zero padded, 24 h). Anything else is no answer.
func isHHmm(_ text: String) -> Bool {
    let bytes = Array(text.utf8)
    guard bytes.count == 5, bytes[2] == UInt8(ascii: ":") else { return false }
    func digit(_ b: UInt8) -> Int? { (UInt8(ascii: "0")...UInt8(ascii: "9")).contains(b) ? Int(b) - 48 : nil }
    guard let h1 = digit(bytes[0]), let h2 = digit(bytes[1]), let m1 = digit(bytes[3]), digit(bytes[4]) != nil else {
        return false
    }
    return h1 * 10 + h2 <= 23 && m1 <= 5
}

/// Registry section 50 `review_vibe`, by the row's index on the card: 0 see again, 1 no spark, 2 not my vibe.
let reviewVibeWire = ["see_again", "no_spark", "not_my_vibe"]

/// Row 1 and row 2 of the vibe card open the charms; row 3 closes and clears them.
private func charmsOpen(for vibe: Int?) -> Bool { vibe == 0 || vibe == 1 }

/// At most `max` UTF-16 units, never ending between the two halves of a surrogate pair (the server counts what it
/// receives). On the units themselves, so a lone lead surrogate -- which a Swift `String` cannot hold -- is testable.
func cutUTF16(_ units: [UInt16], max: Int) -> [UInt16] {
    if units.count <= max { return units }
    let end = UTF16.isLeadSurrogate(units[max - 1]) ? max - 1 : max
    return Array(units[0..<end])
}

extension String {
    /// This text cut to `max` UTF-16 units without splitting a surrogate pair.
    func cutAtCodePoint(_ max: Int) -> String {
        let units = Array(utf16)
        if units.count <= max { return self }
        return String(decoding: cutUTF16(units, max: max), as: UTF16.self)
    }
}

/// What the person has answered so far. A value: every change goes through a `with...` function, which also applies
/// the reset rules, so a state that holds a hidden answer cannot be built from the screen.
struct ReviewAnswers: Equatable, Sendable {
    var selfAttendance: Attendance? = nil
    var partnerAttendance: Attendance? = nil
    var metPlace: YesNo? = nil
    var placeText: String = ""
    var metTime: YesNo? = nil
    /// HH:mm from the time picker; empty is unanswered.
    var timeText: String = ""
    /// 0, 1 or 2 (the card's rows); nil is nothing chosen yet.
    var vibe: Int? = nil
    /// §51 charm ids.
    var charms: Set<String> = []

    /// The reference's `selfNo`: you were not there, so nothing about the meeting is asked.
    var selfNo: Bool { selfAttendance == .no }

    /// Place, time, vibe and charms are asked only when NEITHER person answered No: `selfNo` hides them and a No for
    /// the partner is Review 02's waiting branch, which hides them too (`showNoShow`). Late still asks them. This is
    /// the server's `shownQuestions`; the two must not disagree.
    var showRest: Bool { selfAttendance != .no && partnerAttendance != .no }

    var showPlaceFollowUp: Bool { showRest && metPlace == .no }
    var showTimeFollowUp: Bool { showRest && metTime == .no }

    /// `showVibe` (the claimed-discomfort variant that hides it is Review 03's).
    var showVibe: Bool { showRest }

    /// `showCharms`: after row 1 or 2 only.
    var showCharms: Bool { showVibe && charmsOpen(for: vibe) }

    // REVIEW 02: the follow-ups under Late and No (how late, the heads-up question) open here, in place.

    /// Everything the shown block no longer asks goes, with its answers.
    private func withoutHiddenBlocks() -> ReviewAnswers {
        var next = self
        if !showRest {
            next.metPlace = nil
            next.placeText = ""
            next.metTime = nil
            next.timeText = ""
            next.vibe = nil
            next.charms = []
        } else {
            if metPlace != .no { next.placeText = "" }
            if metTime != .no { next.timeText = "" }
            if !charmsOpen(for: vibe) { next.charms = [] }
        }
        return next
    }

    func withSelfAttendance(_ value: Attendance) -> ReviewAnswers {
        var next = self
        next.selfAttendance = value
        return next.withoutHiddenBlocks()
    }

    func withPartnerAttendance(_ value: Attendance) -> ReviewAnswers {
        var next = self
        next.partnerAttendance = value
        return next.withoutHiddenBlocks()
    }

    /// Ignored while the block is hidden: an answer the screen did not ask is never stored.
    func withMetPlace(_ value: YesNo) -> ReviewAnswers {
        guard showRest else { return self }
        var next = self
        next.metPlace = value
        return next.withoutHiddenBlocks()
    }

    func withPlaceText(_ value: String) -> ReviewAnswers {
        guard showPlaceFollowUp else { return self }
        var next = self
        next.placeText = value.cutAtCodePoint(maxPlaceText)
        return next
    }

    func withMetTime(_ value: YesNo) -> ReviewAnswers {
        guard showRest else { return self }
        var next = self
        next.metTime = value
        return next.withoutHiddenBlocks()
    }

    func withTimeText(_ value: String) -> ReviewAnswers {
        guard showTimeFollowUp else { return self }
        var next = self
        next.timeText = value
        return next
    }

    /// Row 3 clears the charms; a row outside 0...2 is not a row.
    func withVibe(_ row: Int) -> ReviewAnswers {
        guard showVibe, reviewVibeWire.indices.contains(row) else { return self }
        var next = self
        next.vibe = row
        return next.withoutHiddenBlocks()
    }

    /// Tap toggles. A charm is a gift after row 1 or 2 only, and only a §51 id is one.
    func withCharmToggled(_ id: String) -> ReviewAnswers {
        guard showCharms, ReviewCopy.charmIds.contains(id) else { return self }
        var next = self
        if next.charms.contains(id) { next.charms.remove(id) } else { next.charms.insert(id) }
        return next
    }
}

/// The Send review rule: every SHOWN question answered, follow-ups included. Charms never block it.
/// Reference lines (`complete`): both attendance answered; `selfNo` is complete; a place `No` needs non-blank text; a
/// time `No` needs a time; the vibe is answered. A partner `No` is the waiting branch (Review 02), where this ticket asks
/// nothing more, so it is complete on the two attendance answers, as the server accepts it.
///
/// Named `reviewComplete`, not `complete`: `ReviewUi` has a member `complete`, and a member of that name hides a free
/// function of it inside the type (the same trap `DateEndUi.pastMeet` documents).
func reviewComplete(_ a: ReviewAnswers) -> Bool {
    guard a.selfAttendance != nil, a.partnerAttendance != nil else { return false }
    if a.selfNo { return true }
    // REVIEW 02: the waiting branch's questions join here.
    if a.partnerAttendance == .no { return true }
    let placeDone = a.metPlace != nil
        && (a.metPlace != .no || !a.placeText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    let timeDone = a.metTime != nil && (a.metTime != .no || isHHmm(a.timeText))
    return placeDone && timeDone && a.vibe != nil
}

/// The body of `POST /dates/:id/review`: the SHOWN answers only, in the server's camelCase, an unasked key omitted (never
/// null, never false). Plain values, so the repository maps them to the generated type by wire value and a test reads
/// the JSON it would send. Which key is present is the whole contract.
struct ReviewBody: Equatable, Sendable {
    var partnerAttendance: String
    var selfAttendance: String
    var metAtPlace: Bool? = nil
    var metAtTime: Bool? = nil
    var metPlaceText: String? = nil
    var metTime: String? = nil
    var vibe: String? = nil
    var charmIds: [String]? = nil

    /// The JSON object these values send: a nil key is left out.
    var json: [String: Any] {
        var out: [String: Any] = ["partnerAttendance": partnerAttendance, "selfAttendance": selfAttendance]
        if let metAtPlace { out["metAtPlace"] = metAtPlace }
        if let metAtTime { out["metAtTime"] = metAtTime }
        if let metPlaceText { out["metPlaceText"] = metPlaceText }
        if let metTime { out["metTime"] = metTime }
        if let vibe { out["vibe"] = vibe }
        if let charmIds { out["charmIds"] = charmIds }
        return out
    }
}

/// The body for `a`, or nil when the answers are not `reviewComplete`: an incomplete body is a 400 and is never built.
/// The place is trimmed as the server trims it; the charms go in the §51 order the screen shows them.
func toSubmitBody(_ a: ReviewAnswers) -> ReviewBody? {
    guard reviewComplete(a), let selfA = a.selfAttendance, let partner = a.partnerAttendance else { return nil }
    guard a.showRest else {
        return ReviewBody(partnerAttendance: partner.rawValue, selfAttendance: selfA.rawValue)
    }
    let vibe = a.vibe.flatMap { reviewVibeWire.indices.contains($0) ? reviewVibeWire[$0] : nil }
    let charms = a.showCharms ? ReviewCopy.charmIds.filter { a.charms.contains($0) } : []
    return ReviewBody(
        partnerAttendance: partner.rawValue,
        selfAttendance: selfA.rawValue,
        metAtPlace: a.metPlace == .yes,
        metAtTime: a.metTime == .yes,
        metPlaceText: a.showPlaceFollowUp ? a.placeText.trimmingCharacters(in: .whitespacesAndNewlines) : nil,
        metTime: a.showTimeFollowUp ? a.timeText : nil,
        vibe: vibe,
        charmIds: charms.isEmpty ? nil : charms)
}
