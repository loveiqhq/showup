// ChatModel.swift
// ShowUp · the coordinate chat's asynchronous work (SHOWUP-194)
//
// One per date, held by the app for the session, so the thread, a typed draft, the selected chip and the
// guide survive leaving the chat and coming back. The screens take `ChatUi` and return pixels. Android's
// `ChatViewModel.kt`, rule for rule:
//
//   · THE DOCK IS THE PERSON'S. A poll replaces the thread and the date and nothing else: the draft, the
//     selected chip and the guide change only by what the person does. Text typed while a message was
//     sending is kept when it lands.
//   · A SEND THAT FAILS STAYS IN THE THREAD (Date 02 J, 9 Nov 2026), unsent, at its foot, and the field is
//     free for the next message. Tapping its line resends it with the same reason and the same id, which the
//     server answers with the first copy if it already has it -- the match receives it once. A poll that
//     finds it sent anyway takes it out of the outbox. `message_sent` fires once, when it is sent.
//   · ONE EXCEPTION: A CHIP THAT CAN DO NOTHING ANY MORE (SHOWUP-220). When the clock, a read or this person's own I'm
//     here hides the selected chip, the selection goes with it, and its guide; the field keeps its text
//     (`dropHiddenChip`).
//   · NEW MESSAGES ARRIVE BY POLLING, while the chat is on screen: the date and the thread every
//     `chatPollSeconds`, and at once on showing, after a send and on retry. A read that brings the match's
//     messages marks the thread read; so does opening the chat.
//   · AN END FROM ANYWHERE SHOWS THE OUTCOME. An Agree (this person's, or found by a poll after the other's), a cancel from the
//     declined call-off card, the other person's cancel or end: the sheet closes, the draft goes, the poll stops and `outcome`
//     carries it for the host to route. A date gone some other way sets `left`.
//   · CALL IT OFF TOGETHER (SHOWUP-215) is ONE card in the thread, and its answers are server requests: the buttons are inert
//     while one is on its way, a failure shows the send error on the card and the same tap retries, and a 409 means the server
//     holds a different state -- the date is read again and the card shows what it says now.
//   · NO TEXT IN ANY EVENT. Payloads carry lengths, the chip and whether its draft was edited.
//
// The poll is a `Task` that holds the model weakly and lets go of it before each sleep: cancelled by
// `onScreen(false)`, and ended by the model going away -- a `@MainActor` deinit cannot reach it.

import Foundation

/// What a failed card action tries again.
enum CallOffAction: Equatable, Sendable { case request, agree, keep }

/// Everything the chat's screens render, in one value.
struct ChatUi: Equatable, Sendable {
    /// The date, as the last read found it: the header's latest agreed time and place.
    var date: ActiveDate?
    var now: Date
    /// Oldest first: the server's thread, plus anything sent that a read has not returned yet, then the
    /// messages whose send failed (`ChatMessage.failed`), at the foot.
    var messages: [ChatMessage] = []
    /// The thread's first read has not landed.
    var loading = true
    /// Why the first read failed, while there is no thread to show; nil once one is.
    var failed: CallFailure?
    var selected: ChatReason?
    var draft = ""
    var guide: Guide = .none
    var sending = false
    /// The failed messages being resent, by `ChatMessage.clientId`: their line waits.
    var resending: Set<String> = []
    /// Date 11: a request or an answer is on its way; the card's buttons are inert.
    var callOffSending = false
    /// Date 11: the last request or answer got no server OK; the card shows the send error, and a tap tries it again.
    var callOffFailed = false
    /// Date 11: the requester chose to stay after the other person kept the date (F to I). This phone's own flag.
    var keptByYou = false
    /// Date 11 G / H: the confirm sheet over the chat is open, the cancel is on its way, the last cancel did not land.
    var cancelSheet = false
    var cancelling = false
    var cancelFailed = false
    /// The date ended: the host routes the outcome (J, K, L, or Date 07's F, G, H, or Date 08's).
    var outcome: EndedOutcome?
    /// The date is gone some other way: the host goes back to the Date screen.
    var left = false
    /// Date 05: every suggestion of the date, oldest first, from the last read of GET suggestions. Never messages:
    /// they send no `message_sent`, arrive with no `message_received` and are not unread.
    var suggestions: [ChangeSuggestion] = []
    /// `I agree` in the thread is on its way, by suggestion id: every button is inert.
    var agreeing: Set<String> = []
    /// L: the last `I agree` got no server OK, by suggestion id; the card shows the red line.
    var agreeFailed: Set<String> = []
    /// The same two for `Keep the original` (SHOWUP-221).
    var keeping: Set<String> = []
    var keepFailed: Set<String> = []

    /// The selection dropped once its chip is hidden; the field keeps its text.
    mutating func dropHiddenChip() {
        guard let selected, !visibleReasons(date, now: now).contains(selected) else { return }
        self.selected = nil
        guide = .none
    }

    var locked: Bool { fieldLocked(selected: selected, guide: guide) }
    /// Android's `canSend` (the free function of that name would be hidden by a property spelled the same).
    var sendEnabled: Bool { !sending && canSend(text: draft, locked: locked) }
    /// The call-off card's mode, or nil for no card (`callOffMode`, which a property of that name would hide).
    var cardMode: CardMode? {
        date.flatMap { callOffMode($0, now: now, keptByYou: keptByYou, guideShown: selected == .cantMakeIt || guide != .none) }
    }
    /// B, the start grid: no message yet and nothing picked or typed. A chip tap moves to the thread.
    var start: Bool { messages.isEmpty && suggestions.isEmpty && selected == nil && draft.isEmpty && guide == .none }
    /// Android's `countdown`.
    var countdownText: String? { date.flatMap { countdown(now: now, meetAt: $0.meetAt) } }
}

@MainActor
@Observable
final class ChatModel {
    private(set) var ui: ChatUi

    private let store: any ChatStoring
    private let dates: any DateStoring
    private let analytics: (any AnalyticsTracking)?
    private let clock: () -> Date
    private let zone: () -> TimeZone
    private let pollEvery: TimeInterval
    /// The match's messages already reported, by id, in this launch and earlier ones: once per message.
    private let received: any ReceivedLedger
    /// Date 05's calls; nil where the host has none (the suggestions then stay empty).
    private let changes: (any ChangeStoring)?
    /// Date 11's calls and the cancel they share with Date 07; nil where the host has none (the card's buttons then do nothing).
    private let callOffs: (any CallOffStoring)?
    private let cancels: (any CancelStoring)?
    private let ledger: any CallOffLedger
    /// What a failed card action tries again.
    @ObservationIgnored private var lastCallOff: CallOffAction?

    @ObservationIgnored private var poll: Task<Void, Never>?
    @ObservationIgnored private var ticker: Task<Void, Never>?
    /// The last read of the thread.
    @ObservationIgnored private var lastRead: [ChatMessage] = []
    /// Sent this session and not yet in a read: a poll that left before the send must not drop them.
    @ObservationIgnored private var unconfirmed: [ChatMessage] = []
    /// Failed sends, oldest first, until one is resent or a read finds it sent after all.
    @ObservationIgnored private var outbox: [Unsent] = []
    @ObservationIgnored private var visit: Visit?
    @ObservationIgnored private var guideShownAt: Date?

    private struct Visit {
        let start: Date
        let entry: ChatEntry
        var sent = 0
        /// `chat_opened` has fired: once per visit, once the chat has loaded.
        var opened = false
    }

    /// A message whose send failed, with what `message_sent` will need once it is sent.
    private struct Unsent {
        let clientId: String
        let reason: ChatReason?
        let body: String
        let prefillEdited: Bool?
        let at: Date

        /// Under its chip only while that chip is still there: once it has closed, a resend goes as an ordinary message.
        func shown(_ open: [ChatReason]) -> ChatMessage {
            ChatMessage(id: "unsent:\(clientId)", reason: reason.flatMap { open.contains($0) ? $0 : nil }, body: body, fromYou: true, sentAt: at, read: nil,
                        clientId: clientId, failed: true)
        }
    }

    init(
        store: any ChatStoring,
        dates: any DateStoring,
        analytics: (any AnalyticsTracking)? = nil,
        clock: @escaping () -> Date = { Date() },
        zone: @escaping () -> TimeZone = { TimeZone.current },
        pollEvery: TimeInterval = chatPollSeconds,
        received: (any ReceivedLedger)? = nil,
        changes: (any ChangeStoring)? = nil,
        callOffs: (any CallOffStoring)? = nil,
        cancels: (any CancelStoring)? = nil,
        ledger: (any CallOffLedger)? = nil
    ) {
        self.changes = changes
        self.callOffs = callOffs
        self.cancels = cancels
        self.ledger = ledger ?? InMemoryCallOffLedger()
        self.store = store
        self.dates = dates
        self.analytics = analytics
        self.clock = clock
        self.zone = zone
        self.pollEvery = pollEvery
        // Made here rather than as the default: the in-memory ledger is the main actor's, as this is.
        self.received = received ?? InMemoryReceivedLedger()
        self.ui = ChatUi(now: clock())
    }

    /// The chat is shown: a visit begins. `date` is what the opening screen read; the first poll replaces
    /// it with the latest. A different date than the one held starts afresh.
    func open(_ date: ActiveDate, entry: ChatEntry) {
        if let held = ui.date?.id, held != date.id { reset() }
        let now = clock()
        ui.date = date
        ui.now = now
        ui.left = false
        ui.keptByYou = ledger.kept(date.id)
        ui.dropHiddenChip()
        visit = Visit(start: now, entry: entry)
        // A thread already on screen from an earlier visit is loaded; otherwise the first read reports it.
        if !ui.loading && ui.failed == nil { reportOpened() }
        let store = self.store
        let id = date.id
        Task { await store.markRead(dateId: id) }
        onScreen(true)
    }

    /// The chat is on screen, or not (backgrounded, covered). The poll runs only while it is.
    func onScreen(_ visible: Bool) {
        guard visible else {
            poll?.cancel()
            poll = nil
            ticker?.cancel()
            ticker = nil
            return
        }
        guard let id = ui.date?.id, poll == nil, ui.outcome == nil, !ui.left else { return }
        let every = pollEvery
        // The clock moves on its own, whether or not the reads land: offline near the meet time the countdown kept
        // `in 0h 3m` after it (the SHOWUP-194 review), and a slow read kept a chip that could do nothing.
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    guard let model = self else { return }
                    // Only a change is written: a write redraws the whole chat, and this runs every second.
                    if model.shownAt(model.clock()) != model.shownAt(model.ui.now) { model.tick() }
                }
                try? await Task.sleep(nanoseconds: UInt64(min(1, every) * 1_000_000_000))
            }
        }
        poll = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    guard let model = self else { return }
                    await model.refresh(id)
                }
                try? await Task.sleep(nanoseconds: UInt64(every * 1_000_000_000))
            }
        }
    }

    private struct Shown: Equatable {
        let minute: Int?
        let chips: [ChatReason]
    }

    /// What the clock moves on screen: the countdown's minute, and the chips.
    private func shownAt(_ now: Date) -> Shown {
        Shown(minute: ui.date.map { Int(($0.meetAt.timeIntervalSince(now) / 60).rounded(.down)) },
              chips: visibleReasons(ui.date, now: now))
    }

    private func tick() {
        ui.now = clock()
        ui.dropHiddenChip()
    }

    /// `Try again` on a failed first read. The failure stays on screen until the read answers.
    func retry() {
        guard let id = ui.date?.id, !ui.loading else { return }
        ui.loading = true
        Task { [weak self] in await self?.refresh(id) }
    }

    /// The person leaves the chat (back, or a hand-off that replaces it). The visit ends; the dock stays.
    func close() {
        onScreen(false)
        guard let visit else { return }
        self.visit = nil
        guard let id = ui.date?.id else { return }
        analytics?.report(ChatAnalytics.chatClosed(dateId: id, messagesSent: visit.sent, durationS: seconds(from: visit.start, to: clock())))
    }

    /// A chip tap, on the start grid or the dock: selects it and REPLACES the field with its draft. "I can't
    /// make it today" has none: it empties the field and locks it behind the guide.
    /// `gated`: only the event fires -- `I arrived` before your own I'm here runs the I'm here tap instead (SHOWUP-211).
    func pick(_ reason: ChatReason, surface: ChipSurface, gated: Bool = false) {
        guard let date = ui.date else { return }
        let now = clock()
        analytics?.report(ChatAnalytics.actionChipUsed(date, reason: reason, surface: surface, now: now))
        // Gated (Date 03): I'm here answers the tap; nothing is selected, drafted or sent.
        // Change meet time is the same: a tap opens the picker (the host's route), it is not a draft -- a
        // suggestion is not a message, and the field and the selected chip stay as they were.
        if gated || reason == .changeTime { return }
        ui.selected = reason
        if reason == .cantMakeIt {
            guideShownAt = now
            ui.draft = ""
            ui.guide = .locked
        } else {
            ui.draft = reason.draft ?? ""
            ui.guide = .none
        }
    }

    /// The field changed. A locked field takes nothing; the server's limit is the field's.
    func edit(_ text: String) {
        guard !ui.locked else { return }
        ui.draft = cappedMessage(text)
    }

    /// `Got it`: the guide collapses to one line and the field opens. The screen focuses it.
    func ackGuide() {
        guard let date = ui.date, ui.guide == .locked else { return }
        let now = clock()
        ui.guide = .acked
        analytics?.report(ChatAnalytics.cancelGuideAcknowledged(date, readTimeS: seconds(from: guideShownAt ?? now, to: now), now: now))
    }

    /// Send: the trimmed text with the selected chip's reason, or none.
    func send() {
        // A chip the clock has just closed goes before it is sent (SHOWUP-220): `can't make it` after the meet time would
        // take the red link while Call it off together is already closed.
        tick()
        guard let date = ui.date, ui.sendEnabled else { return }
        let draft = ui.draft
        let body = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        let reason = ui.selected
        let isFirst = sentNone()
        // Lower case, as Postgres hands a uuid back: a read matches it against the outbox.
        let clientId = UUID().uuidString.lowercased()
        let edited = prefillEdited(reason: reason, sent: body)
        ui.sending = true
        let store = self.store
        Task { [weak self] in
            let result = await store.send(dateId: date.id, reason: reason, body: body, clientId: clientId)
            guard let self else { return }
            var landed = false
            switch result {
            case .success(let sent):
                self.unconfirmed.append(sent)
                landed = true
            case .failure:
                // Refused because the date ended meanwhile: the date read shows the outcome at once, not
                // `Couldn't send` until the next poll. Still on, it was the send that failed: it stays in the
                // thread, and the field is free for the next message -- as after a send that landed. Unless a
                // poll meanwhile brought it: the answer was lost, the message was not, and it shows once.
                guard await self.readDate(date.id) else { return }
                landed = self.lastRead.contains { $0.clientId == clientId }
                if !landed {
                    self.outbox.append(Unsent(clientId: clientId, reason: reason, body: body, prefillEdited: edited, at: self.clock()))
                }
            }
            // Text typed while it was sending is the person's: only what was sent is cleared.
            // A chip hidden while it was sending dropped the selection, not the text that went.
            let untouched = self.ui.draft == draft && (self.ui.selected == reason || self.ui.selected == nil)
            self.ui.messages = self.shown()
            self.ui.sending = false
            if untouched {
                self.ui.selected = nil
                self.ui.draft = ""
                self.ui.guide = .none
            }
            if landed { self.reportSent(date, clientId: clientId, reason: reason, body: body, edited: edited, isFirst: isFirst) }
            if case .success = result { await self.refresh(date.id) }
        }
    }

    /// A tap on a failed message's line: sends it again with the same id, and the same reason unless its chip has closed
    /// since (as `send`). Once at a time -- a second tap while it is on its way sends nothing.
    func resend(_ clientId: String) {
        guard let date = ui.date,
              let unsent = outbox.first(where: { $0.clientId == clientId }),
              !ui.resending.contains(clientId) else { return }
        let reason = unsent.reason.flatMap { visibleReasons(date, now: clock()).contains($0) ? $0 : nil }
        let isFirst = sentNone()
        ui.resending.insert(clientId)
        let store = self.store
        Task { [weak self] in
            let result = await store.send(dateId: date.id, reason: reason, body: unsent.body, clientId: clientId)
            guard let self else { return }
            if case .failure = result {
                let still = await self.readDate(date.id)
                guard still else { return }
            }
            // Sent -- or failed, but a poll meanwhile brought it (see `send`).
            var sent: ChatMessage?
            if case .success(let message) = result { sent = message }
            let landed = sent != nil || self.lastRead.contains { $0.clientId == clientId }
            if landed, let index = self.outbox.firstIndex(where: { $0.clientId == clientId }) {
                self.outbox.remove(at: index)
                if let sent { self.unconfirmed.append(sent) }
                self.reportSent(date, clientId: clientId, reason: reason, body: unsent.body, edited: unsent.prefillEdited, isFirst: isFirst)
            }
            self.ui.messages = self.shown()
            self.ui.resending.remove(clientId)
            if case .success = result { await self.refresh(date.id) }
        }
    }

    // MARK: - Call it off together (Date 11)

    /// `Call it off together` on the offer (A): stores the request; B follows.
    func requestCallOff() {
        guard ui.cardMode == .offer else { return }
        runCallOff(.request)
    }

    /// `Agree` on the request (D): the date is called off for both; the outcome (J or K) replaces the chat.
    func agreeCallOff() {
        guard ui.cardMode == .request else { return }
        runCallOff(.agree)
    }

    /// `Keep the date` on the request (D): the date stays; the card says so (I) and the requester's turns to F.
    func keepFromRequest() {
        guard ui.cardMode == .request else { return }
        runCallOff(.keep)
    }

    /// The card's failure line, or a tap on it: the same action again.
    func retryCallOff() {
        guard let last = lastCallOff, ui.callOffFailed else { return }
        // The action no longer fits the card (the date moved on under it): the stale line goes instead of a refused repeat.
        let fits = (last == .request && ui.cardMode == .offer) || (last != .request && ui.cardMode == .request)
        guard fits, ui.date != nil, callOffs != nil else {
            ui.callOffFailed = false
            return
        }
        runCallOff(last)
    }

    /// `Keep the date` on the declined card (F): the requester stays. The date goes ahead normally, and the offer never comes back.
    func keepDeclined() {
        guard let id = ui.date?.id, ui.cardMode == .declined, !ui.callOffSending else { return }
        ledger.markKept(id)
        ui.keptByYou = true
    }

    /// `Cancel my date` on the declined card (F): G opens, and `calloff_cancel_confirm_shown` fires.
    func openCancelSheet() {
        guard let date = ui.date, ui.cardMode == .declined, !ui.cancelSheet, ui.outcome == nil else { return }
        ui.cancelSheet = true
        ui.cancelFailed = false
        analytics?.report(CallOffAnalytics.cancelConfirmShown(dateId: date.id,
                                                              minutesBeforeStart: minutesBeforeStart(meetAt: date.meetAt, now: clock())))
    }

    /// `Keep my date` or the scrim on G: the sheet closes and the requester stays (I). Not while the cancel is on its way.
    func keepFromSheet() {
        guard let id = ui.date?.id, ui.cancelSheet, !ui.cancelling else { return }
        ui.cancelSheet = false
        ui.cancelFailed = false
        ledger.markKept(id)
        ui.keptByYou = true
    }

    /// `Cancel my date` on G: Date 07's cancel with entry `calloff_card` and the "I can't make it today" message as the message.
    /// A failure shows H, and the same button tries again; a 409 closes the sheet and reads the date, so the winning outcome shows.
    func confirmCancel() {
        guard let date = ui.date, ui.cancelSheet, !ui.cancelling, let cancels else { return }
        ui.cancelling = true
        ui.cancelFailed = false
        let message = calloffCancelMessage(ui.messages)
        Task { [weak self] in
            let result = await cancels.cancel(dateId: date.id, message: message, entry: .calloffCard)
            guard let self else { return }
            switch result {
            case .cancelled(let outcome):
                self.ended(outcome)
            case .refused:
                // The server holds a different state (the other person answered first): the sheet closes, never a retry that
                // would be refused again, and the read shows what won.
                self.ui.cancelSheet = false
                self.ui.cancelling = false
                self.ui.cancelFailed = false
                _ = await self.readDate(date.id)
            case .failed:
                self.ui.cancelling = false
                self.ui.cancelFailed = true
            }
        }
    }

    private func runCallOff(_ action: CallOffAction) {
        guard let date = ui.date, let callOffs, !ui.callOffSending else { return }
        lastCallOff = action
        ui.callOffSending = true
        ui.callOffFailed = false
        let id = date.id
        Task { [weak self] in
            switch action {
            case .request:
                let result = await callOffs.request(dateId: id)
                guard let self else { return }
                switch result {
                case .requested(let callOff):
                    self.ui.date?.callOff = callOff
                    self.ui.date?.canCallOff = false
                case .refused:
                    _ = await self.readDate(id)
                case .failed:
                    self.ui.callOffFailed = true
                }
            case .agree, .keep:
                let result = await callOffs.answer(dateId: id, choice: action == .agree ? .agree : .keep, entry: .chat)
                guard let self else { return }
                switch result {
                case .kept(let callOff):
                    self.ui.date?.callOff = callOff
                case .agreed(let outcome):
                    self.ended(outcome)
                case .refused:
                    _ = await self.readDate(id)
                case .failed:
                    self.ui.callOffFailed = true
                }
            }
            self?.ui.callOffSending = false
        }
    }

    /// `I agree` on a theirs-pending card (L): the server decides, and NOTHING on screen changes until it has. While
    /// it is on its way a second tap does nothing. 200: the date, the thread and the suggestions are read again (the
    /// system line comes from the server). 409 (no longer pending): the same re-read, no error, no event -- the card
    /// shows its real state. No response or 5xx: the red line, and a tap on it or on `I agree` sends it again (a
    /// repeat by the receiver is answered 200). Android's `agree`.
    func agree(_ suggestionId: String) {
        guard let date = ui.date, let changes,
              let card = ui.suggestions.first(where: { $0.id == suggestionId }),
              !card.byYou, card.status == .pending, !answering(suggestionId) else { return }
        ui.agreeing.insert(suggestionId)
        clearAnswerFailure(suggestionId)
        Task { [weak self] in
            let result = await changes.agree(dateId: date.id, suggestionId: suggestionId, surface: .thread)
            guard let self else { return }
            switch result {
            case .done, .stale:
                await self.refresh(date.id)
            case .failed:
                self.ui.agreeFailed.insert(suggestionId)
            }
            self.ui.agreeing.remove(suggestionId)
        }
    }

    /// `Keep the original` on a theirs-pending card (SHOWUP-221): as `agree`, and the original time stays.
    func keep(_ suggestionId: String) {
        guard let date = ui.date, let changes,
              let card = ui.suggestions.first(where: { $0.id == suggestionId }),
              !card.byYou, card.status == .pending, !answering(suggestionId) else { return }
        ui.keeping.insert(suggestionId)
        clearAnswerFailure(suggestionId)
        Task { [weak self] in
            let result = await changes.keep(dateId: date.id, suggestionId: suggestionId)
            guard let self else { return }
            switch result {
            case .done, .stale:
                await self.refresh(date.id)
            case .failed:
                self.ui.keepFailed.insert(suggestionId)
            }
            self.ui.keeping.remove(suggestionId)
        }
    }

    /// One answer at a time per card, whichever button it was.
    private func answering(_ id: String) -> Bool { ui.agreeing.contains(id) || ui.keeping.contains(id) }

    private func clearAnswerFailure(_ id: String) {
        ui.agreeFailed.remove(id)
        ui.keepFailed.remove(id)
    }

    /// The date with what this phone already knows of the I'm heres (`imHereView`), ahead of the next read.
    func hold(_ date: ActiveDate) {
        // Only a change is written: the host calls this from the value it reads, and an equal write would call it again.
        guard ui.date?.id == date.id, ui.date != date else { return }
        ui.date = date
        ui.dropHiddenChip()
    }

    // MARK: - reads

    /// The date, then the thread. The dock is never touched.
    private func refresh(_ id: String) async {
        guard await readDate(id) else { return }
        switch await store.thread(dateId: id) {
        case .success(let read):
            lastRead = read
            unconfirmed.removeAll { sent in read.contains { $0.id == sent.id } }
            // A failed send the server has after all: its answer was lost, the message was not.
            let landed = outbox.filter { unsent in read.contains { $0.clientId == unsent.clientId } }
            outbox.removeAll { unsent in landed.contains { $0.clientId == unsent.clientId } }
            let messages = shown()
            // Not yet reported on this phone, in an earlier launch either: once per message.
            let reported = received.reported(id)
            let arrived = messages.filter { !$0.fromYou && !reported.contains($0.id) }
            ui.messages = messages
            ui.loading = false
            ui.failed = nil
            ui.now = clock()
            ui.dropHiddenChip()
            reportOpened()
            if let date = ui.date {
                for unsent in landed {
                    reportSent(date, clientId: unsent.clientId, reason: unsent.reason, body: unsent.body, edited: unsent.prefillEdited, isFirst: nil)
                }
            }
            for message in arrived {
                analytics?.report(ChatAnalytics.messageReceived(dateId: id, reason: message.reason, charCount: charCount(message.body)))
            }
            received.record(id, arrived.map(\.id))
            if !arrived.isEmpty { await store.markRead(dateId: id) }
        case .failure(let why):
            // A failed re-read keeps the thread on screen: a dropped connection is not an empty chat.
            if ui.loading {
                ui.loading = false
                ui.failed = why
            }
        }
        await readSuggestions(id)
    }

    /// One more request per poll. A failed read keeps the cards on screen, as a failed thread read does.
    private func readSuggestions(_ id: String) async {
        guard let changes, case .success(let read) = await changes.suggestions(dateId: id) else { return }
        ui.suggestions = read
        let pending = Set(read.filter { $0.status == .pending }.map(\.id))
        ui.agreeFailed.formIntersection(pending)
        ui.keepFailed.formIntersection(pending)
    }

    /// Reads the date: the latest agreed time and place, or its end. False once the chat is over -- ended
    /// (the outcome shows) or gone some other way (`left`). A failed read changes nothing.
    private func readDate(_ id: String) async -> Bool {
        let tz = zone().identifier
        if case .success(let found) = await dates.active(zone: tz) {
            switch found {
            case .active(let date):
                if date.id == id {
                    let before = ui.cardMode
                    ui.date = date
                    ui.now = clock()
                    ui.dropHiddenChip()
                    // A red line belongs to the card it was shown under: a new mode starts clean.
                    if ui.cardMode != before { ui.callOffFailed = false }
                } else {
                    leave()
                }
            case .ended(let outcome):
                if outcome.dateId == id { ended(outcome) } else { leave() }
            case .none:
                leave()
            }
        }
        return ui.outcome == nil && !ui.left
    }

    private func ended(_ outcome: EndedOutcome) {
        onScreen(false)
        ui.outcome = outcome
        ui.cancelSheet = false
        ui.cancelling = false
        ui.callOffSending = false
        ui.draft = ""
        ui.selected = nil
        ui.guide = .none
        ui.sending = false
    }

    private func leave() {
        onScreen(false)
        ui.left = true
        ui.cancelSheet = false
        ui.cancelling = false
        ui.sending = false
    }

    /// What the thread shows: the last read, what was sent since, then the failed sends.
    private func shown() -> [ChatMessage] {
        let read = lastRead
        let open = visibleReasons(ui.date, now: clock())
        return read + unconfirmed.filter { sent in !read.contains { $0.id == sent.id } } + outbox.map { $0.shown(open) }
    }

    /// No message of this person's has been sent yet: `is_first` for the next.
    private func sentNone() -> Bool { !ui.messages.contains { $0.fromYou && !$0.failed } }

    /// `message_sent`, once per message, when it was actually sent. `isFirst` nil: worked out now, for a failed
    /// send a read found landed -- the first of this person's if it is the only one. The reason is the one the server
    /// stored: a late `can't make it` it kept as an ordinary message is reported as one.
    private func reportSent(_ date: ActiveDate, clientId: String, reason: ChatReason?, body: String, edited: Bool?, isFirst: Bool?) {
        visit?.sent += 1
        let stored = (unconfirmed + lastRead).first { $0.clientId == clientId }
        let first = isFirst ?? (lastRead.filter(\.fromYou).count <= 1)
        analytics?.report(ChatAnalytics.messageSent(
            ui.date ?? date, reason: stored.map(\.reason) ?? reason, charCount: charCount(body), prefillEdited: edited, isFirst: first, now: clock()))
    }

    /// `chat_opened`, once per visit, once the chat has loaded -- never for a failed first load.
    private func reportOpened() {
        guard var visit, let date = ui.date, !visit.opened else { return }
        visit.opened = true
        self.visit = visit
        // The tutorial comes before the first open of each date's chat, so arriving from it is the first.
        analytics?.report(ChatAnalytics.chatOpened(date, entry: visit.entry, isFirst: visit.entry == .tutorial, now: clock()))
    }

    private func reset() {
        onScreen(false)
        lastRead = []
        unconfirmed.removeAll()
        outbox.removeAll()
        visit = nil
        guideShownAt = nil
        ui = ChatUi(now: clock())
    }

    private func seconds(from: Date, to: Date) -> Int { max(0, Int(to.timeIntervalSince(from))) }
}
