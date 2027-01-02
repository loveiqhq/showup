// DateModel.swift
// ShowUp · the Date screen's asynchronous work (SHOWUP-193)
//
// The screen loads, re-reads on every foreground and changes state with the clock, which is the
// trigger CLAUDE.md names for an `@Observable` owner. The screen itself stays a function from
// `DateUi` to pixels. Android's `DateViewModel.kt`, rule for rule:
//
//   · A VISIT IS REPORTED ONCE, WHEN THE DATE IS KNOWN. `screen_viewed` and `date_screen_viewed` need
//     the date's id and state, so `arrived` marks a visit and the first read that lands reports it.
//   · THE UNLOCK IS THE CLOCK'S, AND IT IS SILENT. `tick` moves `now`; the state is derived from it, so
//     A becomes B at meet − 1:30 in place, with no reload and no event.
//   · EVERY FOREGROUND RE-READS, so an agreed change lands in place, and no date on the re-read means
//     it ended elsewhere: `left` tells the host to leave. A FAILED re-read keeps what is on screen.

import Foundation

/// Everything the Date screen renders, in one value.
struct DateUi: Equatable, Sendable {
    var date: ActiveDate?
    var now: Date
    var loading = true
    /// Why the last read failed, while nothing is on screen; nil once a date is shown.
    var failed: CallFailure?
    /// The Copy pill reads `Copied`.
    var copied = false
    /// The date is gone (ended or cancelled elsewhere): the host leaves the screen.
    var left = false
    /// The date ended in the chat and the viewer has not seen it (SHOWUP-194): the host shows G or H.
    /// `date` stays as it was, for the match's face on that screen.
    var ended: EndedOutcome?
    /// `I agree` on the request card is on its way (Date 05 L): both buttons are inert and `I agree` sits at .6.
    var agreeing = false
    /// The last `I agree` on the card got no server OK: the red line shows, and nothing else has changed.
    var agreeFailed = false
    /// Date 11 E: `Keep the date` or `Agree` on Leonie's call-off request is on its way (both inert), or got no server OK (the
    /// chat's send error shows, and a tap on it sends the same answer again).
    var callOffSending = false
    var callOffFailed = false
    /// Date 03 N: the other person's I'm here this phone cleared (`Open chat` on the card), for `date`; nil is none.
    var arrivalSeenAt: Date? = nil

    var state: DateState? {
        date.map { dateState(now: now, unlockAt: $0.unlockAt, unread: $0.unread, coordinateOpen: $0.coordinateOpen) }
    }

    /// Date 03 N: when the other person's I'm here was stored, while its card shows (`arrivalCard`); nil: no card.
    var arrival: Date? { date.flatMap { arrivalCard($0, seenAt: arrivalSeenAt) } }
}

@MainActor
@Observable
final class DateModel {
    private(set) var state: DateUi

    private let store: any DateStoring
    private let analytics: (any AnalyticsTracking)?
    private let clock: () -> Date
    private let zone: () -> TimeZone
    /// Date 05's calls; nil where nothing agrees (the card's `I agree` then does nothing).
    private let changes: (any ChangeStoring)?
    /// How long `Copied` shows: `Motion.copied`. Short in tests.
    private let copiedFor: TimeInterval

    /// A visit waiting for its first read, and where it came from.
    private var pendingVisit: Visit?
    private let callOffs: (any CallOffStoring)?
    /// What a failed Date 11 answer tries again.
    @ObservationIgnored private var lastCallOff: CallOffChoice?
    /// The screen this one opened over itself -- the match's profile, the chat -- for the next arrival.
    private var opened: ProfileScreen?
    private var copiedTask: Task<Void, Never>?
    /// N's I'm here this phone cleared, by date: a read that brings no newer one never shows the card again.
    @ObservationIgnored private var cleared: (id: String, at: Date)?
    @ObservationIgnored private var poll: Task<Void, Never>?
    // A poll started before a suggestion may finish after the foreground refresh.
    // Order successful reads so the old response cannot restore Cancel my date.
    @ObservationIgnored private var issuedRead = 0
    @ObservationIgnored private var appliedRead = 0
    /// How often the screen re-reads while it is up: `datePollSeconds`. Short in tests.
    private let pollEvery: TimeInterval

    private struct Visit { let referrer: ProfileScreen? }

    init(
        store: any DateStoring,
        analytics: (any AnalyticsTracking)? = nil,
        clock: @escaping () -> Date = { Date() },
        zone: @escaping () -> TimeZone = { TimeZone.current },
        copiedFor: TimeInterval = Motion.copied,
        pollEvery: TimeInterval = datePollSeconds,
        changes: (any ChangeStoring)? = nil,
        callOffs: (any CallOffStoring)? = nil
    ) {
        self.changes = changes
        self.callOffs = callOffs
        self.store = store
        self.analytics = analytics
        self.clock = clock
        self.zone = zone
        self.copiedFor = copiedFor
        self.pollEvery = pollEvery
        self.state = DateUi(now: clock())
    }

    /// The screen is on screen (from launch, a match, or back from a pushed screen): one visit. `referrer` is
    /// the flow screen the host came from; back from a screen this one opened (`leftFor`), that screen is the
    /// one before instead -- the host's flow screen is still the one before the Date screen.
    func arrived(referrer: ProfileScreen?) {
        // An arrival is never a leave: whether the date is gone is the read's to say. Without this a
        // second date in the same process arrived with the last one's `left` and was bounced off.
        state.left = false
        let before = opened ?? referrer
        opened = nil
        if pendingVisit != nil { return }
        pendingVisit = Visit(referrer: before)
        read()
    }

    /// The Date screen opened `screen` over itself: the match's read-only profile, the chat's tutorial or the
    /// chat. Coming back, that is `screen_viewed`'s `referrer_screen_id` (the SHOWUP-193 review).
    func leftFor(_ screen: ProfileScreen) {
        opened = screen
    }

    /// The app came back to the foreground: re-read, report nothing.
    func foreground() { read() }

    /// The chat read `date` later than this model did: its picker opens on the time that binds now (SHOWUP-221).
    func hold(_ date: ActiveDate) {
        guard state.date?.id == date.id else { return }
        appliedRead = nextRead()
        state.date = date
        // The read a visit was waiting for is now an older one: ask again, or the visit is never reported.
        if pendingVisit != nil { read() }
    }

    /// The clock moved. The state follows it; nothing is reported.
    func tick() { state.now = clock() }

    /// The screen is on screen, or not. While it is, the date is read again every `datePollSeconds`, so the
    /// match's End date reaches this phone within seconds. Reads report nothing. The poll holds the model
    /// weakly and lets go of it before each sleep, so it ends with the model too.
    func onScreen(_ visible: Bool) {
        poll?.cancel()
        poll = nil
        guard visible else { return }
        let every = pollEvery
        poll = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: UInt64(every * 1_000_000_000))
                guard !Task.isCancelled else { return }
                do {
                    guard let model = self else { return }
                    model.read()
                }
            }
        }
    }

    /// `Open the chat` stamped the tutorial seen on the server; the held date says so at once.
    func chatTutorialSeen() { state.date?.chatTutorialSeen = true }

    /// `Open chat` on the other person's "{name} is here" card (Date 03 N): it clears now and stays cleared for this
    /// session -- the server keeps the fact (`imHere.partnerHereAt` never goes away), so the clearing is this phone's.
    /// The chat-read stamp is sent once (one try is enough: opening the chat stamps the same field). `shown` is the
    /// card's time as the screen drew it -- the host's view may know of the other person's I'm here before this model's
    /// next read does (a scan just stored it) -- and defaults to this model's own.
    func arrivalSeen(shown: Date? = nil) {
        guard let date = state.date, let at = shown ?? state.arrival else { return }
        cleared = (date.id, at)
        state.arrivalSeenAt = at
        let store = self.store
        let id = date.id
        Task { await store.markArrivalSeen(dateId: id) }
    }

    /// What this phone cleared of `date`'s N, if anything: another date clears nothing.
    private func seenFor(_ date: ActiveDate) -> Date? {
        guard let cleared, cleared.id == date.id else { return nil }
        return cleared.at
    }

    /// G or H has been seen and left: no date is held, so Search, Likes and Instant open again.
    func outcomeShown() {
        appliedRead = nextRead()
        pendingVisit = nil
        state.date = nil
        state.ended = nil
        state.left = false
        state.failed = nil
    }

    /// The launch read already found `date`: draw it at once rather than a blank frame while the
    /// screen reads it again. Reports nothing -- the visit is `arrived`'s, from its own read.
    func seed(_ date: ActiveDate) {
        appliedRead = nextRead()
        pendingVisit = nil
        // Replaces a stale date (the one before, after it went away): the seed is the newer read.
        state.left = false
        state.ended = nil
        state.date = date
        state.arrivalSeenAt = seenFor(date)
        state.now = clock()
        state.loading = false
        state.failed = nil
    }

    /// `Try again` on the failed state: read again, the visit still waiting for it.
    func retry() {
        // The message stays up while it reads, and a second tap meanwhile reads nothing (9 Nov 2026).
        guard !state.loading else { return }
        state.loading = true
        read()
    }

    /// A change tile on the locked card (5 Nov 2026): `action_chip_used` with `surface: coordinate_card`, the
    /// same event as the chat's chips -- never `date_quick_action_tapped`. The Date 05 picker opens after it.
    func changeTile(_ reason: ChatReason) {
        guard let date = state.date else { return }
        analytics?.report(ChatAnalytics.actionChipUsed(date, reason: reason, surface: .coordinateCard, now: clock()))
    }

    func quickAction(_ action: QuickAction) {
        guard let date = state.date else { return }
        analytics?.report(DateAnalytics.quickActionTapped(date, action: action, now: clock()))
    }

    /// Copy was tapped: `Copied` for `Motion.copied`, restarted by another tap.
    func copied() {
        copiedTask?.cancel()
        state.copied = true
        let wait = copiedFor
        copiedTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.state.copied = false
        }
    }

    /// `I agree` on the request card (Date 05 R22): the server decides, and NOTHING on screen changes until it has.
    /// Agreed or 409 (it is no longer pending): read the date again, which clears the card or shows its real state --
    /// no error and no event here, the server fired its own. No response or 5xx: the red line, retried by a tap on it
    /// or on `I agree`. Both buttons stay inert while it is on its way, through the re-read.
    func agreeRequest() {
        guard let changes, let date = state.date, let request = date.changeRequest, !state.agreeing else { return }
        state.agreeing = true
        state.agreeFailed = false
        let dateId = date.id
        let requestId = request.id
        Task { [weak self] in
            let result = await changes.agree(dateId: dateId, suggestionId: requestId, surface: .coordinateCard)
            guard let self else { return }
            switch result {
            case .done, .stale:
                await self.readNow(self.nextRead())
            case .failed:
                self.state.agreeFailed = true
            }
            self.state.agreeing = false
        }
    }

    /// Date 11 E: `Keep the date` or `Agree` on the request card, entry `date_screen`. Agree lands on J or K through the end
    /// (`state.ended`); Keep turns the card to I. A 409 means the server holds a different state: the date is read again and the
    /// card shows what it says. No response or 5xx: the send error, retried by a tap on it. Inert while on its way.
    func answerCallOff(_ choice: CallOffChoice) {
        guard let callOffs, let date = state.date, date.callOffForYou?.awaitsYou == true, !state.callOffSending else { return }
        state.callOffSending = true
        state.callOffFailed = false
        lastCallOff = choice
        let dateId = date.id
        Task { [weak self] in
            let result = await callOffs.answer(dateId: dateId, choice: choice, entry: .dateScreen)
            guard let self else { return }
            switch result {
            case .kept(let callOff):
                self.state.date?.callOff = callOff
                // A read already on its way was answered before this: it must not bring the card back.
                self.appliedRead = self.nextRead()
            case .agreed(let outcome):
                self.state.ended = outcome
            case .refused:
                await self.readNow(self.nextRead())
            case .failed:
                self.state.callOffFailed = true
            }
            self.state.callOffSending = false
        }
    }

    /// The send error's tap: the same answer again.
    func retryCallOff() {
        guard state.callOffFailed, let last = lastCallOff else { return }
        answerCallOff(last)
    }

    private func nextRead() -> Int {
        issuedRead += 1
        return issuedRead
    }

    private func read() {
        let request = nextRead()
        Task { [weak self] in await self?.readNow(request) }
    }

    private func readNow(_ request: Int) async {
        let zone = self.zone().identifier
        let answer = await store.active(zone: zone)
        guard request > appliedRead else { return }
        if case .success = answer { appliedRead = request }
        let now = self.clock()
        self.state.now = now
        self.state.loading = false
        switch answer {
        case .success(.active(let date)):
            // The red line belongs to the request it failed on: a read that brings none, or another, drops it.
            self.state.agreeFailed = self.state.agreeFailed && date.changeRequest?.id == self.state.date?.changeRequest?.id
            self.state.date = date
            self.state.arrivalSeenAt = self.seenFor(date)
            self.state.failed = nil
            // A new date after one that went away is shown, not left.
            self.state.left = false
            self.state.ended = nil
            self.reportVisit(date, now: now)
        case .success(.ended(let outcome)):
            self.state.failed = nil
            self.state.ended = outcome
        case .success(.none):
            self.state.failed = nil
            self.state.left = true
        case .failure(let why):
            // A failure is shown only where nothing else is: a dropped poll under a date on screen left one
            // behind, and after the date the next visit opened on `Couldn't load your date`.
            self.state.failed = self.state.date == nil ? why : nil
        }
    }

    private func reportVisit(_ date: ActiveDate, now: Date) {
        guard let visit = pendingVisit else { return }
        pendingVisit = nil
        analytics?.report(ProfileAnalytics.screenViewed(.dateScreen, referrer: visit.referrer))
        analytics?.report(DateAnalytics.dateScreenViewed(
            date, state: dateState(now: now, unlockAt: date.unlockAt, unread: date.unread,
                                   coordinateOpen: date.coordinateOpen), now: now,
            arrival: arrivalCard(date, seenAt: seenFor(date))))
    }
}
