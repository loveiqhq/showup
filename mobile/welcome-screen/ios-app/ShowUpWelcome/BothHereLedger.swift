// BothHereLedger.swift
// ShowUp · Q is shown once per person per date on a device (SHOWUP-211, R10). Android's `BothHereLedger.kt`.
//
// One boolean slot per date, `su.imhere.q.<dateId>` (`bothHereSlot`), the same idea as Match Mate's deck slot
// (`DeckLedger`). Kept so a reopen, a refresh or the other phone's late scan never shows "You’re both here" a second
// time; a Q that was open when the app went away is not restored (the slot is written when Q is shown, not when it is
// closed).

import Foundation

@MainActor
protocol BothHereLedger {
    /// Q was already shown for `dateId` on this device.
    func seen(_ dateId: String) -> Bool
    func markSeen(_ dateId: String)
}

/// The phone's slots, in `UserDefaults` (the standard store in the app; a suite of its own in a test).
struct UserDefaultsBothHereLedger: BothHereLedger {
    var defaults: UserDefaults = .standard

    // A slot of the wrong type is read as not seen: Q shows once more rather than the screen failing.
    func seen(_ dateId: String) -> Bool { (defaults.object(forKey: bothHereSlot(dateId)) as? Bool) == true }

    func markSeen(_ dateId: String) { defaults.set(true, forKey: bothHereSlot(dateId)) }
}

/// A ledger in memory. Previews, tests and the dev frames (a frame never writes the phone's real slot).
@MainActor
final class InMemoryBothHereLedger: BothHereLedger {
    private var seenIds: Set<String> = []

    /// `nonisolated`, as `RecordingAnalytics`'s is: a test case builds one in a stored-property initialiser.
    nonisolated init() {}

    func seen(_ dateId: String) -> Bool { seenIds.contains(dateId) }
    func markSeen(_ dateId: String) { seenIds.insert(dateId) }
}
