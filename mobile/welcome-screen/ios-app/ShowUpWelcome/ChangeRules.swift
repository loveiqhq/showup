// ChangeRules.swift
// ShowUp · Date 05's rules, as plain functions (SHOWUP-196)
//
// When Change meet time shows, the chat's chips, the deadline, the labels. No view, so each is tested
// without one (`ChangeRulesTests`). Android's `ChangeRules.kt`, name for name.

import Foundation

/// How long before the BINDING meet time a suggestion can no longer be answered. Meet - 0:45 since the proof rules (3) and
/// Date 01's update; it was 0:30 under Date 05, and the Date screen's pill already closed at 0:45.
private let deadlineMinutes: TimeInterval = 45

/// The answer deadline: the binding meet time less 0:45, counted from the binding time, never the suggested one.
func changeDeadline(binding: Date) -> Date { binding.addingTimeInterval(-deadlineMinutes * 60) }

/// The last slot the server sent, `{latest}`; nil when it sent none.
func latestSlot(_ slots: [Date]) -> Date? { slots.max() }

/// `HH:mm` on the phone's clock: every `{time}`, `{deadline}`, `{latest}` and slot (R19), as `meetTime` reads it.
func changeClock(_ at: Date, zone: TimeZone) -> String { meetTime(at, zone: zone) }

/// Whether a new meet time can still be suggested: the one check behind Date 01's pill, the chat's chip and its cancel
/// guide, Date 07's sheet and the card's `Suggest another`. The answer is the SERVER's (`ActiveDate.changeAllowed`: before
/// the cutoff, nobody here yet, a later slot exists); the phone only lets it lapse as the clock passes meet - 0:45, so
/// every one of them hides in place between two reads.
func changeOpen(_ date: ActiveDate?, now: Date) -> Bool {
    guard let date else { return false }
    return date.changeAllowed && now < changeDeadline(binding: date.meetAt)
}

/// The chips the start grid and the dock show (SHOWUP-220): one that can do nothing any more is hidden, never dead.
/// `Change meet time` while `changeOpen`; `I can't make it today` until the meet time and the viewer's own I'm here (after
/// either, sending it would take Cancel my date away and leave no way out); every other chip always.
func visibleReasons(_ date: ActiveDate?, now: Date) -> [ChatReason] {
    ChatReason.allCases.filter { reason in
        switch reason {
        case .changeTime: return changeOpen(date, now: now)
        case .cantMakeIt: return date.map { now < $0.meetAt && !$0.youHere } ?? false
        default: return true
        }
    }
}

/// The picker a chip or the Date screen's pill opens, with its §42 entry -- `coordinate_tile` for the pill, `chat_chip` for
/// the grid and the dock. Nil for a chip that opens no picker.
func changePickerRoute(_ reason: ChatReason, surface: ChipSurface) -> AppRoute? {
    guard reason == .changeTime else { return nil }
    return .changePicker(entry: surface == .coordinateCard ? .coordinateTile : .chatChip, answers: nil)
}

/// `Suggest another` on the card `answersId` in the thread: the picker, entry `counter_thread` (§42).
func counterThreadRoute(_ answersId: String) -> AppRoute { .changePicker(entry: .counterThread, answers: answersId) }

/// `Suggest another` on the request card while the chat is locked: the picker, entry `counter_card` (§42).
func counterCardRoute(_ answersId: String) -> AppRoute { .changePicker(entry: .counterCard, answers: answersId) }

/// `Café`, `Bar`, `Restaurant`: a retired place card reads `{Type} · {address}`.
func placeTypeLabel(_ type: PlaceType) -> String {
    switch type {
    case .cafe: return "Café"
    case .bar: return "Bar"
    case .restaurant: return "Restaurant"
    }
}
