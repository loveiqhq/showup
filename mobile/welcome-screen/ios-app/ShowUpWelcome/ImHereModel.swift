// ImHereModel.swift
// ShowUp · `useImHere`: the ONE state of I'm here and every sheet over it (SHOWUP-211, Date 03). Android's
// `ImHereViewModel.kt`, rule for rule.
//
// One per account and date, read by the Date screen's footer, the other person's card (N), the chat's chip and
// Report's "Tap I'm here first". The sheets take `ImHereUi` and return pixels; this file decides which one is up. The
// reference's `useImHere` is the model: `state` none · you · both, `met`, `popup`, `tap()`, `scan()`,
// `partnerArrived()`; the reference fakes the server with a timer, this calls it.
//
// ─────────────────────────────────────────────────────────────────────────────
// THE RULES THIS FILE ENFORCES
// ─────────────────────────────────────────────────────────────────────────────
//
// THE SERVER DECIDES. The app enables the bar on its own clock against `opensAt` / `closesAt` (ruling T1-1) and sends
// the fix; the window, 50 m and "already here" are checked there. A tap the server's clock refuses (`outside_window`)
// shows NO error sheet: the sheet closes and the date is read again, which shows the bar the server's way.
// `not_active` does the same (the date ended under the sheet; the read routes it).
//
// A TAP'S TIME IS WHEN IT WAS TAPPED. The clock is read at the tap, before the location (up to `locationFixTimeoutMs`),
// and that instant is the client time sent, so a tap at 19:29:55 with a slow fix is sent as 19:29:55 (window edges,
// 8 Dec 2026). The phone's window check is made on that instant, once; F's resend sends the same instant and is not
// checked again on the phone: the server's 60 s rule decides whether it still counts.
//
// NOTHING IS STORED IN E, F, G OR P, AND A FAILURE KEEPS THE STATE. No fix inside `locationFixTimeoutMs` is E and the
// store is never called; more than 50 m is G; no answer is F; a wrong code is P. None of them changes `state` or
// `met`. Try again repeats the check: E and G as a new tap (a new id, a new time), F as a RESEND of the same request
// (the tap's `clientId` and time kept, the same scanned code, the same confirm), so a request whose answer was lost is
// answered with the stored state.
//
// A FACT STANDS. `state` only moves none → you → both and `met` only false → true: a read that started before a write
// landed (the 5 s refresh racing a tap) never takes the footer back. Another date resets everything.
//
// BOTH SEE Q, ONCE. Whenever the state is `both` -- after a scan, after "Yes, {name} is here", after both GPS taps, or
// when a refresh shows the other person's scan or confirm -- Q is shown, once per person per date on this device
// (`BothHereLedger`, `su.imhere.q.<dateId>`). Q waits for a read or a request in flight and replaces any other sheet.
//
// THE FOUR EVENTS, NEVER THE FORBIDDEN FIELDS. `arrival_confirm_submitted` on every tap and Try again of a tap,
// `arrival_check_failed` on E / F / G / P, `arrival_code_shown` on H / I / L, `partner_confirm_shown` on J
// (`ImHereAnalytics`). The fix goes to the store and nowhere else; the code is drawn and sent, never reported.
// `arrival_confirmed` is the server's. Nothing here logs.
//
// ITS TASKS HOLD THE MODEL WEAKLY. A request in flight holds the store and the date id, and `self` only weakly: a model
// the host has let go of is not kept alive by a read or a call, and what such a call stored the next read shows. A
// `@MainActor` deinit cannot reach a task (see `ChatModel`), so nothing is cancelled on deinit; `close()`, `dateGone()`
// and another date cancel what is in flight.

import Foundation
import Observation

/// The sheet (or the full-screen scanner) over the Date screen, by the ticket's frame letter.
enum ImHerePopup: Hashable, Sendable {
    /// D: checking the location.
    case locating
    /// E: no location fix.
    case noFix
    /// F: the location was read (or the code scanned, or J tapped), the server not reached.
    case notSaved
    /// G: more than 50 m away.
    case tooFar
    /// A (addendum 1): the phone shares only an approximate location, so the 50 m check cannot work.
    case approx
    /// H: your code, first to tap (confirmed).
    case qrFirst
    /// I: Show your code instead (not confirmed yet).
    case qrFallback
    /// Show my code, from the bar after meet + 30 with no I'm here of your own (addendum 2).
    case qrClosed
    /// L: Let {name} scan your code (from K's button).
    case qrArrived
    /// J: Confirm {name} is here?
    case partnerGuard
    /// O: the scanner, full screen.
    case scanner
    /// P: the scanner's error frame.
    case scanFailed
    /// Q: You're both here.
    case bothHere
}

/// The viewer's own code for H, I and L: not asked yet, on its way, the token, or failed (the refresh retries it).
enum QrCode: Equatable, Sendable, CustomStringConvertible, CustomDebugStringConvertible {
    case none
    case loading
    /// The signed token. Never reported, never logged: neither description prints it.
    case ready(String)
    case failed

    var description: String {
        switch self {
        case .none: return "none"
        case .loading: return "loading"
        case .ready: return "ready(<code>)"
        case .failed: return "failed"
        }
    }

    var debugDescription: String { description }
}

/// Everything the footer, the card and the sheets render, in one value.
struct ImHereUi: Equatable, Sendable {
    var state: ImHereState = ImHereState.none
    var met = false
    /// The PHONE's clock against the window: the bar's before · open · closed.
    var window: ImHereWindow = .before
    var opensAt: Date? = nil
    var closesAt: Date? = nil
    /// The other person's I'm here is stored: E and G offer `Scan {name}’s code` instead of `Show your code instead`.
    var partnerHere = false
    /// The time on N.
    var partnerHereAt: Date? = nil
    /// Q's question id, resolved against Date 10's cached list by the screen.
    var iceBreakerId: String? = nil
    var popup: ImHerePopup? = nil
    var code: QrCode = QrCode.none
    /// A scan or "Yes, {name} is here" is on its way: the sheet's buttons are inert and the scanner sends nothing.
    var busy = false

    var footer: ImHereFooter { footerFor(state) }

    /// The bar's I'm here is enabled: not here yet, and the phone's clock is inside the window.
    var canTap: Bool { state == ImHereState.none && window == .open }

    /// The scanner takes a code now (O up, nothing on its way).
    var scanning: Bool { popup == .scanner && !busy }
}

@MainActor
@Observable
final class ImHereModel {
    private(set) var ui = ImHereUi()

    /// A request with no location read: sent with the sheet's buttons inert. Neither description prints the scanned
    /// code (Android's `Scan.toString()`): it is the other person's.
    private enum Request: Equatable, Sendable, CustomStringConvertible, CustomDebugStringConvertible {
        case scan(String)
        case confirm

        var description: String {
            switch self {
            case .scan: return "scan(<code>)"
            case .confirm: return "confirm"
            }
        }

        var debugDescription: String { description }
    }

    /// What the last request was, so F's Try again resends exactly it. Described without the code it may hold.
    private enum Attempt: Equatable, Sendable, CustomStringConvertible, CustomDebugStringConvertible {
        /// A tap: where from, its id, and the instant it was tapped (the client time it is sent with, every time).
        case tap(entry: ImHereEntry, clientId: String, at: Date)
        case request(Request)

        var description: String {
            switch self {
            case .tap(let entry, _, _): return "tap(\(entry.wire))"
            case .request(let request): return "request(\(request.description))"
            }
        }

        var debugDescription: String { description }
    }

    @ObservationIgnored private let store: any ImHereStoring
    @ObservationIgnored private let reader: any LocationFixReading
    @ObservationIgnored private let ledger: any BothHereLedger
    /// Whether the phone gives precise location; asked FIRST on every tap (A2). Always the real reader in the app.
    @ObservationIgnored private let precise: any PreciseLocation
    /// `Open settings` on the approximate-location sheet. Injected so a test sees it run; the app's is `openAppSettings`.
    @ObservationIgnored private let settings: @MainActor () -> Void
    @ObservationIgnored private let analytics: (any AnalyticsTracking)?
    @ObservationIgnored private let clock: () -> Date
    /// A new tap id (a UUID string).
    @ObservationIgnored private let newId: () -> String
    @ObservationIgnored private let fixTimeoutMs: Int
    @ObservationIgnored private let refreshMs: Int
    /// The 5 s refresh's wait. Injected so a test steps it.
    @ObservationIgnored private let sleep: @Sendable (Int) async -> Void
    /// The host's date re-read (`GET /me/date`): its answer comes back through `bind`. Set by the host, which owns the
    /// date model, as `DateEndModel.reread` is.
    @ObservationIgnored var reread: () -> Void

    @ObservationIgnored private var dateId: String?
    @ObservationIgnored private var meetAt: Date?
    @ObservationIgnored private var last: Attempt?
    /// The one request in flight: a tap's read-and-store, a scan or a confirm.
    @ObservationIgnored private var work: Task<Void, Never>?
    @ObservationIgnored private var codeTask: Task<Void, Never>?
    @ObservationIgnored private var ticker: RefreshTicker?

    init(store: any ImHereStoring,
         reader: any LocationFixReading,
         ledger: any BothHereLedger,
         precise: any PreciseLocation = CLPreciseLocation(),
         settings: @escaping @MainActor () -> Void = { openAppSettings() },
         analytics: (any AnalyticsTracking)? = nil,
         clock: @escaping () -> Date = { Date() },
         newId: @escaping () -> String = { UUID().uuidString.lowercased() },
         fixTimeoutMs: Int = locationFixTimeoutMs,
         refreshMs: Int = imHereRefreshMs,
         sleep: @escaping @Sendable (Int) async -> Void = { ms in
             try? await Task.sleep(nanoseconds: UInt64(ms) * 1_000_000)
         },
         reread: @escaping () -> Void = {}) {
        self.store = store
        self.reader = reader
        self.ledger = ledger
        self.precise = precise
        self.settings = settings
        self.analytics = analytics
        self.clock = clock
        self.newId = newId
        self.fixTimeoutMs = fixTimeoutMs
        self.refreshMs = refreshMs
        self.sleep = sleep
        self.reread = reread
    }

    // MARK: - the date

    /// Every date read goes through here: the block is merged forward (`laterState`); another date resets everything.
    func bind(_ date: ActiveDate) {
        if dateId != date.id {
            reset()
            dateId = date.id
        }
        meetAt = date.meetAt
        merge(date.imHere)
        settle()
        // A code that failed to load: the refresh retries it while its sheet is up.
        if ui.code == .failed, let popup = ui.popup, Self.codeSheets.contains(popup) { loadCode() }
    }

    /// The clock moved: the bar follows it in place (B → A at meet − 10, A → C after meet + 30). Nothing is reported.
    func tick() {
        let window = windowNow()
        // Only a change is written: every write to `ui` redraws what reads it, and this runs every second.
        if ui.window != window { ui.window = window }
    }

    /// The Date screen (or one of these overlays over it) is on screen, or not: the 5 s re-read runs only while it is.
    func onScreen(_ visible: Bool) {
        if visible {
            if ticker == nil {
                ticker = RefreshTicker(periodMs: refreshMs, sleep: sleep, tick: { [weak self] in
                    guard let self else { return false }
                    self.reread()
                    // A code that failed to load is asked for again on every beat: a re-read that finds the date
                    // unchanged never reaches `bind`, so the retry cannot hang on it.
                    self.retryCode()
                    return true
                })
            }
            ticker?.start()
        } else {
            ticker?.stop()
        }
    }

    /// The date ended or another one is held: every sheet closes and nothing is sent.
    func dateGone() {
        reset()
        dateId = nil
        meetAt = nil
    }

    // MARK: - the tap (A, N, the chat chip, Report)

    /// I'm here from `entry`: D, then H, Q, E, F or G. False when there is nothing to tap: no date, already here, the
    /// phone's clock outside the window, or a check already running.
    @discardableResult
    func tap(_ entry: ImHereEntry) -> Bool {
        if dateId == nil || ui.state != ImHereState.none { return false }
        if ui.busy || ui.popup == .locating { return false }
        return checkNewTap(entry)
    }

    /// Try again on E, F, G or P.
    func retry() {
        if ui.busy { return }
        switch ui.popup {
        case .noFix?, .tooFar?:
            // Nothing reached the server (E), or it refused the place (G): a new check, a new tap at a new time.
            var entry = ImHereEntry.dateScreen
            if case .tap(let previous, _, _)? = last { entry = previous }
            checkNewTap(entry)
        case .notSaved?:
            // The server was not reached: the same request again, the tap's own time with it.
            switch last {
            case .tap(let entry, let clientId, let tapAt)?:
                check(entry: entry, clientId: clientId, at: tapAt, resend: true)
            case .request(let request)?: send(request)
            case nil: close()
            }
        case .scanFailed?:
            ui.popup = .scanner
        default:
            break
        }
    }

    /// E's, G's and A's second button: `Show your code instead` (I, not confirmed) -- or `Scan {name}’s code` (O) once the
    /// other person is here, because then the scan is the way to both.
    func alternative() {
        guard ui.popup == .noFix || ui.popup == .tooFar || ui.popup == .approx else { return }
        if ui.partnerHere {
            ui.popup = .scanner
        } else {
            showCode(.qrFallback, .fallback)
        }
    }

    /// A's primary, `Open settings`: the sheet closes and the app's page in Settings opens. Nothing is retried: back in the
    /// app the person taps I'm here again (A2).
    func openSettings() {
        guard ui.popup == .approx else { return }
        close()
        settings()
    }

    /// The app is in front again. A left with the Home gesture (not `Open settings`, which closes it first) is stale once
    /// Precise is back on: it closes, as A2's return does -- nothing retried, reported or stored; the person taps I'm
    /// here again. Every other sheet is left as it is.
    func foregrounded() {
        guard ui.popup == .approx, !precise.isApproximate() else { return }
        close()
    }

    // MARK: - the code (H, I, L) and "{name} is here" (J)

    /// C's `Show my code`: after the window, with no I'm here of your own, your code for {name} to scan (addendum 2). One
    /// scan confirms both, so nothing is stored here. Reported as `fallback`: §54 has no value of its own for it.
    @discardableResult
    func showMyCode() -> Bool {
        guard dateId != nil, ui.state == ImHereState.none, windowNow() == .closed else { return false }
        if ui.busy || ui.popup == .locating { return false }
        showCode(.qrClosed, .fallback)
        return true
    }

    /// K's `{name} is here`: L, your code for {name} to scan.
    @discardableResult
    func partnerArrived() -> Bool {
        if ui.state != .you || ui.busy || ui.popup == .locating { return false }
        showCode(.qrArrived, .partnerHere)
        return true
    }

    /// H's and L's link `Confirm {name} is here instead`: J. Your own I'm here is stored (the server needs it).
    @discardableResult
    func openPartnerGuard() -> Bool {
        if ui.state != .you { return false }
        if ui.popup != .qrFirst && ui.popup != .qrArrived { return false }
        guard let id = dateId else { return false }
        ui.popup = .partnerGuard
        analytics?.report(ImHereAnalytics.partnerConfirmShown(dateId: id, minutesVsStart: minutes()))
        return true
    }

    /// J's `Yes, {name} is here`: confirms the other person; both met for a fact; Q. No undo.
    @discardableResult
    func confirmPartner() -> Bool {
        if ui.popup != .partnerGuard || ui.busy || dateId == nil { return false }
        send(.confirm)
        return true
    }

    /// J's `Not yet` and its scrim: J closes and nothing is stored (the ticket; no event -- J shown alone is the count).
    func notYet() {
        guard ui.popup == .partnerGuard else { return }
        close()
    }

    /// A code sheet is up and its code failed to load: ask again.
    func retryCode() {
        if let popup = ui.popup, Self.codeSheets.contains(popup), ui.code == .failed { loadCode() }
    }

    // MARK: - the scan (O, P)

    /// O: from C's `Scan {name}’s code`, N's, or E / G once the other person is here. Not once both are here.
    @discardableResult
    func openScanner() -> Bool {
        if dateId == nil || ui.state == .both { return false }
        if ui.busy || ui.popup == .locating { return false }
        ui.popup = .scanner
        return true
    }

    /// A code the scanner read (`QrScanSession` delivers it). Taken only while O is up and nothing is on its way. Empty
    /// or longer than the server reads is P at once; otherwise the server decides: Q, P, F, or a quiet re-read.
    @discardableResult
    func scan(_ token: String) -> Bool {
        if !ui.scanning || dateId == nil { return false }
        let code = token.trimmingCharacters(in: .whitespacesAndNewlines)
        // The server's maxLength counts UTF-16 units, as JavaScript's `length` does.
        if code.isEmpty || code.utf16.count > maxCodeLength {
            failed(.scanFailed)
            return true
        }
        send(.scan(code))
        return true
    }

    #if DEBUG
    /// The States page's 216A rows: the sheet is put up directly, because the real precise reader is the phone's own
    /// setting and is never faked. Debug builds only; nothing is sent and nothing is reported.
    func devShow(_ popup: ImHerePopup) { ui.popup = popup }
    #endif

    // MARK: - closing

    /// Cancel on D, Not now on E / F / G, Done on H / I / L, Let's go on Q, the scanner's Cancel, and every scrim: the
    /// sheet closes. A request in flight is dropped; whatever it stored, the next read shows.
    func close() {
        work?.cancel()
        work = nil
        ui.popup = nil
        ui.busy = false
    }

    // MARK: - inside

    /// A new tap from `entry`: a new id, and the clock read now, at the tap, before any location is asked for.
    @discardableResult
    private func checkNewTap(_ entry: ImHereEntry) -> Bool {
        let clientId = newId()
        return check(entry: entry, clientId: clientId, at: clock())
    }

    /// D, then the location, then the store, with the tap's own time. False when your own I'm here is already here, or
    /// a NEW tap's time is outside the window on the phone's clock (the bar says so). A `resend` (F's Try again) is not
    /// tested against the window again: it was tested when it was tapped, and the server's 60 s rule decides now.
    @discardableResult
    private func check(entry: ImHereEntry, clientId: String, at tapAt: Date, resend: Bool = false) -> Bool {
        guard let id = dateId else { return false }
        let window = windowNow()
        let inWindow = resend || windowFor(tapAt) == .open
        if !inWindow || ui.state != ImHereState.none {
            // Try again on E or G after the window closed: the sheet goes and the bar shows C.
            ui.window = window
            if let popup = ui.popup, Self.errorSheets.contains(popup) { ui.popup = nil }
            return false
        }
        analytics?.report(ImHereAnalytics.confirmSubmitted(dateId: id, entry: entry, minutesVsStart: minutes()))
        last = .tap(entry: entry, clientId: clientId, at: tapAt)
        work?.cancel()
        // PRECISE FIRST (A2): approximate location can never prove 50 m, so no fix is read and nothing is sent.
        if precise.isApproximate() {
            ui.window = window
            failed(.approx)
            return true
        }
        ui.popup = .locating
        ui.window = window
        let reader = self.reader
        let store = self.store
        let timeout = fixTimeoutMs
        work = Task { [weak self] in
            let fix = await Self.fixWithin(reader, ms: timeout)
            guard !Task.isCancelled, self != nil else { return }
            // A fix reporting worse than `accuracyLimitMetres` is no fix (A3): E, and the server is not asked.
            guard let fix, accuracyAllowed(fix.accuracyM) else {
                self?.failed(.noFix)
                return
            }
            let answer = await store.tap(dateId: id, fix: fix, entry: entry, clientTime: tapAt, clientId: clientId)
            guard !Task.isCancelled, let self else { return }
            self.tapped(answer)
        }
        return true
    }

    /// A tap's answer.
    private func tapped(_ answer: ImHereResult) {
        switch answer {
        case .stored(let imHere):
            merge(imHere)
            switch ui.state {
            case .you: showCode(.qrFirst, .first)
            case .both: bothOrClose()
            case .none: failed(.notSaved)
            }
        case .refused(let refusal):
            switch refusal {
            case .tooFar: failed(.tooFar)
            // The server's own accuracy rule (A3): the same sheet as no fix.
            case .inaccurate: failed(.noFix)
            case .outsideWindow, .notActive: quietly()
            default: failed(.notSaved)
            }
        case .failed:
            failed(.notSaved)
        }
    }

    /// A scan or a confirm, on its way with the sheet's buttons inert.
    private func send(_ request: Request) {
        guard let id = dateId else { return }
        last = .request(request)
        work?.cancel()
        ui.busy = true
        let store = self.store
        work = Task { [weak self] in
            let answer: ImHereResult
            switch request {
            case .scan(let token): answer = await store.scan(dateId: id, code: token)
            case .confirm: answer = await store.confirmPartner(dateId: id)
            }
            guard !Task.isCancelled, let self else { return }
            self.ui.busy = false
            self.answered(answer, to: request)
        }
    }

    /// A scan's or a confirm's answer.
    private func answered(_ answer: ImHereResult, to request: Request) {
        switch answer {
        case .stored(let imHere):
            merge(imHere)
            bothOrClose()
        case .refused(let refusal):
            switch refusal {
            case .outsideWindow, .notActive, .notYetHere:
                quietly()
            default:
                if case .scan = request { failed(.scanFailed) } else { quietly() }
            }
        case .failed:
            failed(.notSaved)
        }
    }

    /// E, F, G or P, and its `arrival_check_failed`. A read that landed while the check ran may already say you are here (the
    /// other person confirmed you, or the tap was stored and its answer lost): that shows instead, never an error over it.
    private func failed(_ sheet: ImHerePopup) {
        guard let id = dateId else { return }
        var tapped = false
        if case .tap? = last { tapped = true }
        if ui.state == .both || (ui.state == .you && tapped) {
            var settled = ui
            settled.popup = sheet
            settled.busy = false
            ui = settled
            return settle()
        }
        let reason: ImHereFailReason
        switch sheet {
        case .noFix: reason = .noFix
        case .tooFar: reason = .tooFar
        case .approx: reason = .approximate
        case .scanFailed: reason = .scanFailed
        default: reason = .notSaved
        }
        ui.popup = sheet
        ui.busy = false
        analytics?.report(ImHereAnalytics.checkFailed(dateId: id, reason: reason, minutesVsStart: minutes()))
    }

    /// The server's clock or the date's end refused it: no error sheet, the date is read again (ruling T1-1).
    private func quietly() {
        ui.popup = nil
        ui.busy = false
        reread()
    }

    /// H, I or L, its `arrival_code_shown`, and the code.
    private func showCode(_ sheet: ImHerePopup, _ reason: ImHereCodeReason) {
        guard let id = dateId else { return }
        ui.popup = sheet
        analytics?.report(ImHereAnalytics.codeShown(dateId: id, reason: reason, minutesVsStart: minutes()))
        loadCode()
    }

    /// The viewer's code, once per date: it is valid until the date's end, so a second sheet reuses it.
    private func loadCode() {
        guard let id = dateId else { return }
        if case .ready = ui.code { return }
        if codeTask != nil { return }
        ui.code = .loading
        let store = self.store
        codeTask = Task { [weak self] in
            let answer = await store.code(dateId: id)
            // Cancelled: another date, or the date gone; a newer load may already be in `codeTask`.
            guard !Task.isCancelled, let self else { return }
            self.codeTask = nil
            switch answer {
            case .issued(let code, _):
                self.ui.code = .ready(code)
            case .refused(let refusal):
                self.ui.code = .failed
                if refusal == .notActive { self.reread() }
            case .failed:
                self.ui.code = .failed
            }
        }
    }

    /// Both are here: Q if this device has not shown it for this date, else the sheet closes.
    private func bothOrClose() {
        if !showBoth() { ui.popup = nil }
    }

    private func showBoth() -> Bool {
        guard let id = dateId, !ledger.seen(id) else { return false }
        ledger.markSeen(id)
        ui.popup = .bothHere
        return true
    }

    /// The sheets follow a read: once both are here, Q replaces whatever is up (or it closes, Q already seen); a stored
    /// I'm here of your own under E, F or G AFTER A TAP (its answer was lost) is H. F after a scan or a J Yes is not:
    /// being `you` says nothing about that request, so F keeps its Try again (a resend) and no code is reported shown. A
    /// check or a request in flight decides for itself when it lands.
    private func settle() {
        if ui.busy || ui.popup == .locating { return }
        switch ui.state {
        case .both:
            if ui.popup != .bothHere { bothOrClose() }
        case .you:
            if let popup = ui.popup, Self.errorSheets.contains(popup), case .tap? = last {
                showCode(.qrFirst, .first)
            }
        case .none:
            break
        }
    }

    /// The block, merged forward: a fact stands, and the window is the phone's clock against the latest times.
    private func merge(_ read: ImHere) {
        var held = ui
        held.state = laterState(held.state, read.state)
        held.met = held.met || read.met
        held.opensAt = read.opensAt
        held.closesAt = read.closesAt
        held.window = windowAt(read.opensAt, read.closesAt, clock())
        held.partnerHere = held.partnerHere || read.partnerHere
        held.partnerHereAt = read.partnerHereAt ?? held.partnerHereAt
        held.iceBreakerId = read.iceBreakerId ?? held.iceBreakerId
        if held != ui { ui = held }
    }

    private func windowNow() -> ImHereWindow { windowFor(clock()) }

    private func windowFor(_ instant: Date) -> ImHereWindow {
        guard let opens = ui.opensAt, let closes = ui.closesAt else { return .before }
        return windowAt(opens, closes, instant)
    }

    private func minutes() -> Int { meetAt.map { minutesVsStart($0, clock()) } ?? 0 }

    private func reset() {
        work?.cancel()
        codeTask?.cancel()
        work = nil
        codeTask = nil
        last = nil
        ui = ImHereUi()
    }

    private static let errorSheets: Set<ImHerePopup> = [.noFix, .notSaved, .tooFar, .approx]
    private static let codeSheets: Set<ImHerePopup> = [.qrFirst, .qrFallback, .qrClosed, .qrArrived]

    /// The reader's fix, or nil when none came within `ms`. The first of the two to finish wins; the other is cancelled
    /// (the retired check-in's race, kept).
    private nonisolated static func fixWithin(_ reader: any LocationFixReading, ms: Int) async -> LocationFix? {
        await withTaskGroup(of: LocationFix?.self) { group in
            group.addTask { await reader.fix() }
            group.addTask {
                try? await Task.sleep(nanoseconds: UInt64(ms) * 1_000_000)
                return nil
            }
            let first = await group.next() ?? nil
            group.cancelAll()
            return first
        }
    }
}
