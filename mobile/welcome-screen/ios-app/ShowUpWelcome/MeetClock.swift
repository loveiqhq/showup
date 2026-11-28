// MeetClock.swift
// ShowUp · Date 09's `{time}`: the latest agreed meet time in the device's 12 / 24 h setting (SHOWUP-200, R9). Android's
// `MeetClock.kt`.

import Foundation

/// `19:00` on a 24 h clock, `7:00 PM` on a 12 h one. Pure: the host passes the zone and the device's setting
/// (`deviceUses24h`). The locale is pinned because the copy is English: the device's own would write "19 Uhr" or
/// "nachm." around an English sentence, and `en_US_POSIX` never follows the user's 12 / 24 h override on its own.
func meetClock(_ meetAt: Date, timeZone: TimeZone, is24h: Bool) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = timeZone
    formatter.dateFormat = is24h ? "HH:mm" : "h:mm a"
    return formatter.string(from: meetAt)
}

/// Whether the device shows a 24 h clock: the `j` template of the locale resolves to a pattern with an `a` (the AM / PM
/// marker) for a 12 h clock and without one for a 24 h clock. Text in single quotes is a literal ("HH 'Uhr'") and is
/// not read.
func deviceUses24h(locale: Locale = .current) -> Bool {
    let pattern = DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: locale) ?? ""
    var unquoted = ""
    var inQuote = false
    for character in pattern {
        if character == "'" { inQuote.toggle() } else if !inQuote { unquoted.append(character) }
    }
    return !unquoted.contains("a")
}

/// An ISO 8601 instant, with or without fractional seconds; nil when it does not parse.
func parseMeetAt(_ iso: String) -> Date? {
    let plain = ISO8601DateFormatter()
    if let date = plain.date(from: iso) { return date }
    let fractional = ISO8601DateFormatter()
    fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return fractional.date(from: iso)
}

/// `meetClock` for the route's ISO string: nil when there is none or it does not parse, so Date 09 drops ` ({time})`
/// rather than show a placeholder (R9).
func meetClockOf(_ iso: String?, timeZone: TimeZone, is24h: Bool) -> String? {
    guard let iso, let meetAt = parseMeetAt(iso) else { return nil }
    return meetClock(meetAt, timeZone: timeZone, is24h: is24h)
}
