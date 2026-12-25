// CallOffLedger.swift
// ShowUp · the requester's move from F to I is this phone's alone (SHOWUP-215, Date 11). Android's `CallOffLedger.kt`.
//
// The server knows the other person answered Keep the date; it does not know the requester then chose to stay (Keep the date on F,
// Keep my date or the scrim on G). That choice is a client flag, one boolean slot per date id, `su.calloff.kept.<dateId>`, like
// `BothHereLedger`'s slot, so the card is still I after a relaunch.

import Foundation

/// The slot's key for `dateId`.
func callOffKeptSlot(_ dateId: String) -> String { "su.calloff.kept." + dateId }

@MainActor
protocol CallOffLedger {
    func kept(_ dateId: String) -> Bool
    func markKept(_ dateId: String)
}

/// The phone's slots, in `UserDefaults` (the standard store in the app; a suite of its own in a test).
struct UserDefaultsCallOffLedger: CallOffLedger {
    var defaults: UserDefaults = .standard

    // A slot of the wrong type is read as not kept: the card shows F once more rather than the screen failing.
    func kept(_ dateId: String) -> Bool { (defaults.object(forKey: callOffKeptSlot(dateId)) as? Bool) == true }

    func markKept(_ dateId: String) { defaults.set(true, forKey: callOffKeptSlot(dateId)) }
}

/// A ledger in memory. Previews, tests and the dev frames (a frame never writes the phone's real slot).
@MainActor
final class InMemoryCallOffLedger: CallOffLedger {
    private var ids: Set<String> = []

    /// `nonisolated`, as `InMemoryBothHereLedger`'s is: a test case builds one in a stored-property initialiser.
    nonisolated init() {}

    func kept(_ dateId: String) -> Bool { ids.contains(dateId) }
    func markKept(_ dateId: String) { ids.insert(dateId) }
}
