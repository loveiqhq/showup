// ChangePickerModel.swift
// ShowUp · the time picker's asynchronous work (SHOWUP-196, Date 05 A and K; time only since SHOWUP-221)
//
// It sends, and its selection and its send outlive the screen, which is when a screen gets an `@Observable`
// (ios-app/CLAUDE.md). The sheet stays a function from `ChangePickerUi` to pixels. Android's
// `ChangePickerViewModel.kt`, rule for rule:
//
//  - NOTHING CHANGES UNTIL THE SERVER CONFIRMS. A send that fails (K) leaves the picker open with the selection
//    kept; `done` is set only on the server's answer, and the host closes and re-reads on it.
//  - A RETRY IS THE SAME SEND. The clientId is made on the first Suggest and reused while the selected value is
//    the same, so a suggestion the server stored whose answer was lost is answered with that copy, never stored
//    twice (R14). Another value is another suggestion: a new id.
//  - A 409 IS NOT K. The server refuses a suggestion that can no longer be made, and a retry cannot change that:
//    `ui.stale` closes the picker and the host reads the date again. No error, no event.
//  - THE SELECTION AND THE SEND'S ID ARE HANDED TO THE HOST AS ONE STRING (`ChangePickerDraft`), which keeps them in
//    `@SceneStorage` scoped to the session epoch. iOS does not restore a pushed destination after the process dies
//    (the stack is `@State`), so what survives is this: opening the picker again on the same date finds the selection
//    and the retry's id where they were. A restored slot is kept only if the server still offers it. The draft is
//    cleared when the picker ends.

import Foundation

/// Everything a picker renders.
struct ChangePickerUi: Equatable, Sendable {
    var entry: ChangeEntry
    var slot: Date?
    /// A send is in flight: both buttons are inert and the primary sits at alpha .6.
    var sending = false
    /// K: the last send got no server OK.
    var sendFailed = false
    /// The server confirmed: the host closes the picker and re-reads.
    var done = false
    /// Cancel or back: the host closes the picker.
    var closed = false
    /// 409: the suggestion can no longer be made. The host closes the picker and reads the date again; no K.
    var stale = false

    var hasSelection: Bool { slot != nil }
}

/// What must outlive the process for one picker: the selection and the id of the send in progress. One JSON string,
/// because `@SceneStorage` takes primitives (as the profile drafts do). Nothing here goes to analytics: it is the
/// phone's own scene storage.
struct ChangePickerDraft: Codable, Equatable, Sendable {
    var dateId: String
    /// The suggestion `Suggest another` answers: a retry's id belongs to that send only.
    var answersId: String?
    /// The selected slot, seconds since 1970.
    var slot: Double?
    var attemptValue: String?
    var attemptId: String?

    var encoded: String {
        DraftEncoding.string(self)
    }

    /// Anything that does not decode is no draft: a value from another build is a shape this one never saw.
    static func decode(_ raw: String) -> ChangePickerDraft? {
        guard !raw.isEmpty, let data = raw.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(ChangePickerDraft.self, from: data)
    }
}

@MainActor
@Observable
final class ChangePickerModel {
    private(set) var ui: ChangePickerUi

    @ObservationIgnored private let entry: ChangeEntry
    @ObservationIgnored private let store: any ChangeStoring
    @ObservationIgnored private let analytics: (any AnalyticsTracking)?
    @ObservationIgnored private let clock: () -> Date
    @ObservationIgnored private let newId: () -> String
    @ObservationIgnored private let zone: () -> TimeZone
    /// `Suggest another`: the suggestion this one answers.
    @ObservationIgnored private let answersId: String?

    @ObservationIgnored private var date: ActiveDate?
    /// The value last sent and the id it went with, kept for the retry.
    @ObservationIgnored private var attempt: (value: String, id: String)?
    /// Hands the host the draft as a string, or "" when the picker has ended.
    @ObservationIgnored private let persistDraft: (String) -> Void

    init(
        entry: ChangeEntry,
        store: any ChangeStoring,
        analytics: (any AnalyticsTracking)? = nil,
        clock: @escaping () -> Date = { Date() },
        newId: @escaping () -> String = { UUID().uuidString.lowercased() },
        zone: @escaping () -> TimeZone = { TimeZone.current },
        answersId: String? = nil,
        restoring: ChangePickerDraft? = nil,
        persist: @escaping (String) -> Void = { _ in }
    ) {
        self.entry = entry
        self.store = store
        self.analytics = analytics
        self.clock = clock
        self.newId = newId
        self.zone = zone
        self.answersId = answersId
        self.persistDraft = persist
        let draft = restoring.flatMap { $0.answersId == answersId ? $0 : nil }
        self.ui = ChangePickerUi(entry: entry, slot: draft?.slot.map { Date(timeIntervalSince1970: $0) })
        if let value = draft?.attemptValue, let id = draft?.attemptId { attempt = (value, id) }
    }

    /// A picker that has ended writes nothing more: a late answer must not bring a finished send's draft back.
    private var ended: Bool { ui.closed || ui.done || ui.stale }

    private func save() {
        guard let date, !ended else { return }
        persistDraft(ChangePickerDraft(dateId: date.id, answersId: answersId, slot: ui.slot?.timeIntervalSince1970,
                                       attemptValue: attempt?.value, attemptId: attempt?.id).encoded)
    }

    /// The picker is on screen: `change_picker_opened`, once however many times the host builds it. Suggest another
    /// calls this too and fires only this.
    func open(_ date: ActiveDate) {
        guard self.date == nil else { return }
        self.date = date
        // A restored slot is only as good as the list the server offers now: it may have been taken, or the cutoff may
        // have moved it out. Not offered: dropped, so the primary reads `Pick a time` and no slot is lit.
        if let restored = ui.slot, !(date.change?.slots ?? []).contains(restored) { ui.slot = nil }
        analytics?.report(ChangeAnalytics.pickerOpened(dateId: date.id, entry: entry, meetAt: date.meetAt, now: clock()))
        save()
    }

    func selectSlot(_ slot: Date) {
        if ui.slot != slot { ui.sendFailed = false }
        ui.slot = slot
        save()
    }

    /// `Suggest {value}`, and K's retry. Inert while one is in flight, and with nothing selected.
    func suggest() {
        guard let dateId = date?.id, !ui.sending, !ui.done, !ui.stale, let slot = ui.slot else { return }
        let value = "\(Int(slot.timeIntervalSince1970))"
        let id: String
        if let attempt, attempt.value == value {
            id = attempt.id
        } else {
            id = newId()
            attempt = (value, id)
        }
        save()
        ui.sending = true
        ui.sendFailed = false
        let request = SuggestRequest(time: slot, entry: entry, clientId: id, tz: zone().identifier, answersId: answersId)
        Task { [weak self, store] in
            let answer = await store.suggest(dateId: dateId, request: request)
            self?.ui.sending = false
            switch answer {
            case .sent:
                self?.ui.done = true
                self?.persistDraft("")
            case .stale:
                // 409: nothing a retry can fix. No K, no event: the host closes and reads the date again.
                self?.ui.stale = true
                self?.persistDraft("")
            case .failed:
                self?.ui.sendFailed = true
            }
        }
    }

    /// The other person ended the date (Date 08, SHOWUP-199): the picker ends with nothing sent, and its draft goes, so
    /// opening it again after a process death finds nothing. Not the person's Cancel: no `change_picker_dismissed`. A send
    /// already on its way finishes on its own; an ended picker writes no draft again.
    func discardForPartnerEnd() {
        ui.closed = true
        persistDraft("")
    }

    /// Cancel or back: nothing was stored or sent. Ignored while a send is in flight (both buttons are inert).
    func cancel() {
        guard !ui.sending, !ui.closed, !ui.done, !ui.stale else { return }
        if let date {
            analytics?.report(ChangeAnalytics.pickerDismissed(dateId: date.id, entry: entry, hadSelection: ui.hasSelection))
        }
        ui.closed = true
        persistDraft("")
    }
}
