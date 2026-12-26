// CancelModel.swift
// ShowUp · Date 07's sheet: open or not, the message typed in it, the cancel in flight (SHOWUP-214). Android's
// `CancelViewModel.kt`, rule for rule.
//
// The sheet stays a function from `CancelUi` to pixels; this owns what must outlive a redraw: the cancel is a server
// request, and the sheet and the message typed into it survive process death.
//
// ─────────────────────────────────────────────────────────────────────────────
// THE RULES THIS FILE ENFORCES
// ─────────────────────────────────────────────────────────────────────────────
//
// THE DATE IS NOT CANCELLED UNTIL THE SERVER CONFIRMS. A failure leaves the sheet up with `failed` set and the message
// kept; `Cancel my date` retries and `Keep my date` still works. `landed` is set only on the server's answer, and the
// host takes the canceller to F with it. Both buttons are inert while the request runs, and the error box clears when
// a retry starts.
//
// THE MESSAGE: input stops at 300 UTF-16 units (a paste is cut, never inside a character), the button needs 20 once
// trimmed, and the text is sent as typed -- the server trims. It lives in this model while the sheet is open, so a
// picker opened over the sheet, a failed cancel and a rotation keep it; it is discarded with the sheet. It goes into the
// scene-storage draft below and NOWHERE else: not an event, not a log line.
//
// TRACKING. `cancel_guard_shown` fires on every open; `cancel_abandoned_at_guard` once per close without a cancel
// (keep, the scrim or a swipe, Message {name}, a time sent from the sheet). Opening the picker, or closing it without
// sending, is not an exit. A close the server forced (a 409, an I'm here on another device, the link gone, a switch
// turned off) is no exit either: the person did not choose it. `date_cancelled` is the server's and is never
// reported from here.
//
// A 409 IS NOT E. Whatever its code (`date_not_active`, `checked_in`, `cancel_link_gone`), the sheet closes and the date
// is read again: the read decides what the person sees (G or H when the other person's cancel won, the outcome of an
// end, the refreshed Date screen). Network failures, 5xx, 400 and timeouts are E.
//
// THE SHEET AND THE MESSAGE SURVIVE PROCESS DEATH in an epoch-scoped `@SceneStorage` draft (`CancelDraft`, one string,
// as `DateEndDraft`), and are re-validated against the date read: another date, an I'm here, the link gone or the switch
// off closes it. A restore is not an open: no second `cancel_guard_shown`.

import Foundation

/// Everything the sheet renders, and the one-shot asks the host acts on.
struct CancelUi: Equatable, Sendable {
    var open = false
    /// The message as typed, at most 300 units; never trimmed here (the counter counts it raw).
    var note = ""
    /// The cancel is in flight: both buttons are inert.
    var cancelling = false
    /// E: the last cancel got no server OK.
    var failed = false
    /// The time tile was tapped: the host opens Date 05's picker over the sheet (then `consumePicker`).
    var openPicker = false
    /// `Message {name}` was tapped: the host opens the chat (then `consumeOpenChat`).
    var openChat = false
    /// The server confirmed the cancel: the host takes the canceller to F (then `consumeLanded`).
    var landed: EndedOutcome? = nil
    var date: ActiveDate? = nil
    var now = Date(timeIntervalSince1970: 0)

    /// The chat is open (from meet - 1:30, by the screen's clock): C's `Message {name}` and its line.
    var chatOpen: Bool { date.map { cancelChatOpen($0, now: now) } ?? false }
    /// `Message {name}` shows only while the chat is open. The reference's `chatOpen || changeClosed` is a canvas shortcut.
    var showMessage: Bool { chatOpen }
    /// `Change meet time` and its line: a time change is still possible, re-evaluated with the screen's clock (D when not).
    var timeTile: Bool { date.map { cancelTimeTileShown($0, now: now) } ?? false }
    /// The blush box: the tile, `Message {name}`, or both; with neither the whole box is gone.
    var solutionShown: Bool { cancelSolutionShown(timeTile: timeTile, chatOpen: chatOpen) }
    /// `Cancel my date` is enabled from 20 characters, trimmed.
    var canCancel: Bool { canCancelWith(note) }
}

/// What must outlive the process: the open sheet and the message in it. One JSON string, because `@SceneStorage` takes
/// primitives (as `DateEndDraft` does). It is the person's own text on their own phone; nothing here goes to analytics.
struct CancelDraft: Codable, Equatable, Sendable {
    var note: String
    var dateId: String

    var encoded: String {
        DraftEncoding.string(self)
    }

    /// Anything that does not decode is no draft: a value from another build is a shape this one never saw.
    static func decode(_ raw: String) -> CancelDraft? {
        guard !raw.isEmpty, let data = raw.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(CancelDraft.self, from: data)
    }
}

@MainActor
@Observable
final class CancelModel {
    private(set) var ui = CancelUi()

    @ObservationIgnored private let store: any CancelStoring
    @ObservationIgnored private let analytics: (any AnalyticsTracking)?
    /// The date must be read again: a 409 says the screen is out of date. Set by the host, which owns the date model.
    @ObservationIgnored var reread: () -> Void
    /// Hands the host the draft as a string, or "" when the sheet is closed.
    @ObservationIgnored private var persistDraft: (String) -> Void = { _ in }

    /// The date this model has been bound to, and the one a restored sheet belongs to.
    @ObservationIgnored private var boundId: String?
    @ObservationIgnored private var savedDateId: String?
    @ObservationIgnored private var attached = false
    /// The draft last written, so an unchanged one is never written again (the clock binds every second).
    @ObservationIgnored private var lastPersisted: String?

    init(store: any CancelStoring, analytics: (any AnalyticsTracking)? = nil, reread: @escaping () -> Void = {}) {
        self.store = store
        self.analytics = analytics
        self.reread = reread
    }

    /// Binds to scene storage and reads what it holds on the first call only, so the host can call it before every
    /// bind. A restore reports nothing.
    func attach(stored: String, persist: @escaping (String) -> Void) {
        persistDraft = persist
        guard !attached else { return }
        attached = true
        guard let draft = CancelDraft.decode(stored) else { return }
        // A date read that came first knows its id: a draft of another date is stale.
        if let bound = boundId, bound != draft.dateId { return }
        ui.open = true
        ui.note = cappedNote(draft.note)
        savedDateId = draft.dateId
        revalidate()
    }

    private func persist() {
        let encoded = ui.open
            ? CancelDraft(note: ui.note, dateId: boundId ?? savedDateId ?? "").encoded
            : ""
        guard encoded != lastPersisted else { return }
        lastPersisted = encoded
        persistDraft(encoded)
    }

    private func change(_ block: (inout CancelUi) -> Void) {
        block(&ui)
        persist()
    }

    /// The sheet's own state back to nothing: the message is discarded with it.
    private static func closing(_ u: inout CancelUi) {
        u.open = false
        u.note = ""
        u.cancelling = false
        u.failed = false
        u.openPicker = false
    }

    /// Every date read and every clock tick goes through here: another date resets everything.
    func bind(_ date: ActiveDate, now: Date) {
        let other: Bool
        if let previous = boundId {
            other = previous != date.id
        } else {
            other = ui.open && savedDateId != date.id
        }
        if other { ui = CancelUi() }
        boundId = date.id
        change {
            $0.date = date
            $0.now = now
        }
        revalidate()
    }

    /// The link is gone (or the route is off): a sheet over a date that no longer allows it closes, silently. Not while a
    /// cancel is in flight (as Android): its own answer decides, and a failure must land on an open sheet to show E.
    private func revalidate() {
        guard ui.open, !ui.cancelling, let date = ui.date, !linkShows(date) else { return }
        change { Self.closing(&$0) }
    }

    /// The red link shows: Date 01's own rule (`cancelLinkShown`) and not gone for good (a suggested time, "I can't make it
    /// today"). The sheet opens and stays open only while it does.
    private func linkShows(_ date: ActiveDate) -> Bool { cancelLinkShown(date) && date.cancelLinkGone == nil }

    /// The other person ended this date (Date 08, SHOWUP-199): the sheet closes and its saved state goes with it, so it
    /// cannot restore after a process death. Not a dismissal: `cancel_abandoned_at_guard` is for the person's own exit.
    func discardForPartnerEnd() {
        guard ui.open else { return }
        change { Self.closing(&$0) }
    }

    /// The red link: A to D (the sheet reads the chat and the tile from the date and the clock).
    func open() {
        guard let date = ui.date, !ui.open, linkShows(date) else { return }
        let chatOpen = ui.chatOpen
        let allowed = ui.timeTile
        let minutes = minutesBeforeStart(meetAt: date.meetAt, now: ui.now)
        change {
            Self.closing(&$0)
            $0.open = true
        }
        analytics?.report(CancelAnalytics.guardShown(dateId: date.id, chatOpen: chatOpen, changeAllowed: allowed,
                                                     minutesBeforeStart: minutes))
    }

    private func exit(_ how: CancelExit) {
        guard let date = ui.date, ui.open, !ui.cancelling else { return }
        change { Self.closing(&$0) }
        analytics?.report(CancelAnalytics.abandoned(dateId: date.id, exit: how))
    }

    /// `Keep my date`. Nothing is stored and the message is discarded.
    func keep() { exit(.keep) }

    /// The scrim or a swipe-down.
    func dismiss() { exit(.dismissed) }

    /// `Message {name}`: the sheet closes and the host opens the chat. Nothing is cancelled. Inert while the chat is not open.
    func messageName() {
        guard ui.open, !ui.cancelling, ui.showMessage else { return }
        exit(.message)
        change { $0.openChat = true }
    }

    /// `Change meet time`: Date 05's picker over the sheet. Not an exit. Inert once a time change is no longer possible.
    func picker() {
        guard ui.open, !ui.cancelling, ui.timeTile else { return }
        change { $0.openPicker = true }
    }

    /// A time was sent from the picker opened here: the sheet closes with it (`change_sent`) and the Date screen shows the
    /// suggestion; the link is gone for good. Nothing is cancelled.
    func changeSent() { exit(.changeSent) }

    /// Typing and pasting: cut at 300 units, never inside a character. Read-only while a cancel is in flight (as
    /// Android), so E's retry sends the message the first attempt sent.
    func setNote(_ raw: String) {
        guard ui.open, !ui.cancelling else { return }
        let capped = cappedNote(raw)
        guard capped != ui.note else { return }
        change { $0.note = capped }
    }

    /// `Cancel my date`, and E's retry. Inert while one is in flight and below 20 trimmed characters.
    func cancel() {
        guard let date = ui.date, ui.open, !ui.cancelling, ui.canCancel else { return }
        // The box clears when the retry starts; a second failure shows it again.
        change {
            $0.cancelling = true
            $0.failed = false
        }
        let store = self.store
        let id = date.id
        let text = ui.note
        Task { [weak self] in
            let result = await store.cancel(dateId: id, message: text)
            self?.cancelled(result)
        }
    }

    private func cancelled(_ result: CancelResult) {
        switch result {
        case .cancelled(let outcome):
            change {
                Self.closing(&$0)
                $0.landed = outcome
            }
        case .refused:
            // Any 409 (and a 404, the switch off): the screen is out of date. The read decides what comes next, and
            // nothing fires: the person did not choose this close.
            change { Self.closing(&$0) }
            reread()
        case .failed:
            change {
                $0.cancelling = false
                $0.failed = true
            }
        }
    }

    func consumePicker() { change { $0.openPicker = false } }

    func consumeOpenChat() { change { $0.openChat = false } }

    func consumeLanded() { change { $0.landed = nil } }
}
