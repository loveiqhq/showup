// ArrivalRules.swift
// ShowUp · the arrival check-in's plain rules (SHOWUP-195). Android's `ArrivalRules.kt`.

import Foundation

/// `enums.json` section 41 `arrival_entry`: where the person tapped. `report` and `wrapup` are Date 06's: the gate its
/// problem routes run first.
enum ArrivalEntry: String, CaseIterable, Sendable {
    case dateScreen = "date_screen"
    case chatChip = "chat_chip"
    case report = "report"
    case wrapup = "wrapup"

    var wire: String { rawValue }
}

// `locationFixTimeoutMs`, `maxFixAge`, `isFresh` and `minutesVsStart` moved to `ImHereRules.swift` (SHOWUP-211): one
// module has one name for each, and I'm here owns them now.

/// The wait before retry number `attempt` (0-based) of an undo or commit: 2 s, doubling, held at 30 s.
func retryDelayMs(_ attempt: Int) -> Int {
    let doubled = 2_000 << min(max(attempt, 0), 10)
    return min(doubled, 30_000)
}
