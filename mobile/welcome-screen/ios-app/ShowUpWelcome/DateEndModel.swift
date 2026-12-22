// DateEndModel.swift
// ShowUp · Date 06's sheets: which is up, its step, the end in flight (SHOWUP-213, the 9 Dec 2026 rebuild + the 14 Dec
// rule). Android's `DateEndViewModel.kt`, rule for rule.
//
// The sheets stay functions from `DateEndUi` to pixels; this owns what must outlive a redraw: the end is a server
// request, and the discomfort flag is one.
//
// ─────────────────────────────────────────────────────────────────────────────
// THE RULES THIS FILE ENFORCES
// ─────────────────────────────────────────────────────────────────────────────
//
// THE DATE IS NOT ENDED UNTIL THE SERVER CONFIRMS. An end that fails (H) leaves the sheet on the same step with
// `failed` set; the CTA keeps its label and retries. `landed` is set only on the server's answer, and the host leaves
// the Date screen on it (`landAfterEnd`).
//
// MET FOR A FACT (R2) is the date payload's `imHere.met`, read live on every `bind`. End date opens straight on C in its
// D form (no question, Cancel closes); B never shows and `wrapup_outcome_selected` never fires when met. Report shows
// only `I don't feel comfortable`.
//
// RE-EVALUATED ON EVERY BIND (R3, `validate`): a step the date no longer supports moves to where it is allowed. Met
// turns true: B, the guide and G become D; Report's guide and G become its menu. No own I'm here: the steps that need
// one go back to the menu (the Wrap sheet closes: its bar is gone). The no-show confirm before meet + 10 goes back to
// the guide. The meet time moved later while End date is open: the sheet closes, the bar reads `From {meet}` again.
//
// K IS DATE 03's (R4). Either Report option without your own I'm here shows `ImHereFirstSheet`'s content (`.first`) in
// the one sheet. `problem_category_selected` fires on the tap, before K. K's `I'm here` closes the whole sheet and asks
// the host to start Date 03's I'm here with entry `report` (`openImHere`); nothing resumes afterwards, the person picks
// again. `Not now` is the menu. Nothing fires from K.
//
// TRACKING FIRES ON THE TAP. Cancel, the scrim, Back, `Message {name}`, a tap on a disabled button and `Not now` fire
// nothing. `date_ended` and `problem_stay_flagged` are the server's and are never reported from here.
//
// A 409 IS NOT H (`refused`, R5): `date_not_active`, `met_for_a_fact`, `before_meet` and a switch-off 404 close the
// sheet and re-read; `not_checked_in` is Report's menu / the Wrap sheet closed, with a re-read; `before_no_show_time` is
// the guide, with a re-read. An unknown code is H, and the CTA retries.
//
// THE SHEET AND ITS STEP SURVIVE PROCESS DEATH in an epoch-scoped `@SceneStorage` draft (R14), handed to the host as one
// string (`DateEndDraft`), and are re-validated against the date read.

import Foundation

/// Everything the sheets render, and the one-shot asks the host acts on.
struct DateEndUi: Equatable, Sendable {
    /// The sheet that is open; nil is closed.
    var route: EndRoute? = nil
    var step: EndStep = .menu
    /// Ask the host to start I'm here with this entry (then `consumeImHere`). Set by K's `I'm here`.
    var openImHere: ImHereEntry? = nil
    /// An end is in flight: both buttons are inert.
    var ending = false
    /// H: the last end got no server OK.
    var failed = false
    /// `Message {name}` was tapped: the host opens the chat (then `consumeOpenChat`).
    var openChat = false
    /// The server confirmed an end: the host lands (then `consumeLanded`).
    var landed: EndedOutcome? = nil
    var date: ActiveDate? = nil
    var now = Date(timeIntervalSince1970: 0)
    /// Your own I'm here is stored (the events' `checked_in`).
    var checkedIn = false

    /// The sheet is on screen: open.
    var visible: Bool { route != nil }
    // The three clock properties below are spelled out rather than calling the free functions of the same name
    // (`pastMeet`, `noShowOpen`, `firstCanTap`): inside this type a member hides them.
    /// R11: the screen's clock has reached the agreed meet time.
    var pastMeet: Bool { date.map { now >= $0.meetAt } ?? false }
    /// R12: the screen's clock has reached meet + 10.
    var noShowOpen: Bool { date.map { now >= noShowAt($0.meetAt) } ?? false }
    var chatOpen: Bool { date?.coordinateOpen == true }
    /// R2: the two met for a fact (a scan, or one confirmed the other), read live from the date payload.
    var met: Bool { date?.imHere.met == true }
    /// K's `I'm here` answers: inside I'm here's window on the screen's clock.
    var firstWindow: ImHereWindow {
        date.map { windowAt($0.imHere.opensAt, $0.imHere.closesAt, now) } ?? .before
    }
    var firstCanTap: Bool { firstWindow == .open }
}

/// What must outlive the process: the open sheet, its step and the date it belongs to. One JSON string, because
/// `@SceneStorage` takes primitives (as `ChangePickerDraft` does). Nothing here goes to analytics. A draft from the
/// build before SHOWUP-213 also carries `entry` and `gated`: decoding ignores them.
struct DateEndDraft: Codable, Equatable, Sendable {
    var route: EndRoute
    var step: EndStep
    var dateId: String

    var encoded: String {
        DraftEncoding.string(self)
    }

    /// Anything that does not decode is no draft: a value from another build is a shape this one never saw.
    static func decode(_ raw: String) -> DateEndDraft? {
        guard !raw.isEmpty, let data = raw.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(DateEndDraft.self, from: data)
    }
}

@MainActor
@Observable
final class DateEndModel {
    private(set) var ui = DateEndUi()

    @ObservationIgnored private let store: any DateEndStoring
    @ObservationIgnored private let analytics: (any AnalyticsTracking)?
    /// The date must be read again: a 409 says the screen is out of date. Set by the host, which owns the date model.
    @ObservationIgnored var reread: () -> Void
    /// Hands the host the draft as a string, or "" when the sheet is closed.
    @ObservationIgnored private var persistDraft: (String) -> Void = { _ in }

    /// The date this model has been bound to, and the one a restored sheet belongs to.
    @ObservationIgnored private var boundId: String?
    @ObservationIgnored private var savedDateId: String?
    @ObservationIgnored private var attached = false

    init(store: any DateEndStoring, analytics: (any AnalyticsTracking)? = nil, reread: @escaping () -> Void = {}) {
        self.store = store
        self.analytics = analytics
        self.reread = reread
    }

    /// Binds to scene storage and reads what it holds on the first call only -- the shape of `SearchModel.attach`, so
    /// the host can call it before every bind. A restore reports nothing.
    func attach(stored: String, persist: @escaping (String) -> Void) {
        persistDraft = persist
        guard !attached else { return }
        attached = true
        guard let draft = DateEndDraft.decode(stored) else { return }
        // A date read that came first knows its id: a draft of another date is stale.
        if let bound = boundId, bound != draft.dateId { return }
        ui.route = draft.route
        ui.step = draft.step
        savedDateId = draft.dateId
        validate()
    }

    /// The draft last written, so an unchanged one is never written again.
    @ObservationIgnored private var lastPersisted: String?

    /// What must outlive the process: the open sheet and its step. A closed sheet leaves nothing.
    private func persist() {
        let encoded = ui.route.map {
            DateEndDraft(route: $0, step: ui.step, dateId: boundId ?? savedDateId ?? "").encoded
        } ?? ""
        // The clock binds every second while a sheet is open; scene storage is written only when the draft changed.
        guard encoded != lastPersisted else { return }
        lastPersisted = encoded
        persistDraft(encoded)
    }

    private func change(_ block: (inout DateEndUi) -> Void) {
        block(&ui)
        persist()
    }

    /// The sheet shut, nothing in flight and nothing failed.
    private static func closed(_ u: inout DateEndUi) {
        u.route = nil
        u.step = .menu
        u.ending = false
        u.failed = false
    }

    /// Every date read, and every clock tick, goes through here: another date resets everything.
    func bind(_ date: ActiveDate, now: Date) {
        let other: Bool
        if let previous = boundId {
            other = previous != date.id
        } else {
            other = ui.route != nil && savedDateId != date.id
        }
        if other { ui = DateEndUi() }
        boundId = date.id
        change {
            $0.date = date
            $0.now = now
            $0.checkedIn = date.youHere
        }
        validate()
    }

    /// R3: a step the date no longer supports goes to where it is allowed. Runs on every bind, so the clock tick is
    /// covered.
    private func validate() {
        guard let route = ui.route, let date = ui.date else { return }
        // The Wrap sheet is closed under its own feet by: the switch, a meet time moved later (the bar reads From {meet}
        // again), or no I'm here of your own (End date is not drawn without one).
        if !date.endsEnabled || (route == .wrap && (!ui.pastMeet || !ui.checkedIn)) {
            change { Self.closed(&$0) }
            return
        }
        let step = ui.step
        let target: EndStep?
        if !stepBelongs(route, step) {
            target = .menu
        } else if route == .wrap && ui.met && step != .met {
            target = .met
        } else if route == .report && ui.met && (step == .guide || step == .noShow) {
            target = .menu
        } else if step == .first && ui.checkedIn {
            target = .menu
        } else if (step == .guide || step == .noShow || step == .uncomfortable) && !ui.checkedIn {
            target = .menu
        } else if step == .noShow && !ui.noShowOpen {
            target = .guide
        } else {
            target = nil
        }
        if let target {
            change {
                $0.step = target
                $0.failed = false
            }
        }
    }

    /// The date status bar's End date, from the meet time. Before it the button is disabled and fires nothing.
    func openWrap() {
        guard let date = ui.date, ui.route == nil, date.endsEnabled, ui.pastMeet, ui.checkedIn else { return }
        let u = ui
        change {
            $0.route = .wrap
            $0.step = u.met ? .met : .menu
            $0.failed = false
        }
        analytics?.report(DateEndAnalytics.wrapupOpened(dateId: date.id, checkedIn: u.checkedIn, metConfirmed: u.met,
                                                        minutesVsStart: minutesVsStart(date.meetAt, u.now)))
    }

    /// The Report card: I, or J when met for a fact.
    func openReport() {
        guard let date = ui.date, ui.route == nil, date.endsEnabled else { return }
        let u = ui
        change {
            $0.route = .report
            $0.step = .menu
            $0.failed = false
        }
        analytics?.report(DateEndAnalytics.problemReportOpened(dateId: date.id, checkedIn: u.checkedIn,
                                                               metConfirmed: u.met,
                                                               minutesVsStart: minutesVsStart(date.meetAt, u.now)))
    }

    /// A menu row. The event goes out on the tap, before K; then the step. B's Yes and No fire `wrapup_outcome_selected`
    /// (never when met for a fact: B is not drawn then); Report's rows fire `problem_category_selected`, and without your
    /// own I'm here lead to K instead of their step.
    func pick(_ option: EndOption) {
        guard let date = ui.date, let route = ui.route else { return }
        guard ui.step == .menu, !ui.ending else { return }
        switch route {
        case .wrap:
            if ui.met || option == .uncomfortable { return }
            analytics?.report(DateEndAnalytics.wrapupOutcomeSelected(dateId: date.id, option: option,
                                                                     checkedIn: ui.checkedIn))
            change {
                $0.step = endStepFor(option)
                $0.failed = false
            }
        case .report:
            if !reportOptions(met: ui.met, checkedIn: ui.checkedIn, window: ui.firstWindow).contains(option) { return }
            analytics?.report(DateEndAnalytics.problemCategorySelected(dateId: date.id, option: option,
                                                                       checkedIn: ui.checkedIn))
            let own = ui.checkedIn
            change {
                $0.step = own ? endStepFor(option) : .first
                $0.failed = false
            }
        }
    }

    /// The guide's end button: G, from meet + 10. Before it the button is disabled and this is a no-op.
    func confirmWait() {
        guard ui.visible, ui.step == .guide, !ui.ending, ui.noShowOpen else { return }
        change {
            $0.step = .noShow
            $0.failed = false
        }
    }

    /// `Message {name}`: the sheet closes and the host opens the chat. Hidden while the chat is locked.
    func message() {
        guard ui.visible, ui.step == .guide, !ui.ending, messageShown(chatOpen: ui.chatOpen) else { return }
        change {
            Self.closed(&$0)
            $0.openChat = true
        }
    }

    /// `Back`, C's `Cancel` (D's closes: nothing is behind it), G's `Back`, `Not now` and the scrim on E / F, G, K and L:
    /// one step up. On a menu it is `close`.
    func back() {
        guard ui.route != nil, !ui.ending else { return }
        switch ui.step {
        case .menu:
            close()
        case .met:
            if ui.met {
                close()
            } else {
                change {
                    $0.step = .menu
                    $0.failed = false
                }
            }
        case .noShow:
            change {
                $0.step = .guide
                $0.failed = false
            }
        case .guide, .uncomfortable, .first:
            change {
                $0.step = .menu
                $0.failed = false
            }
        }
    }

    /// `Cancel`, the scrim or a swipe-down on a menu or C / D. Nothing is stored. Inert while an end is in flight.
    func close() {
        guard ui.route != nil, !ui.ending else { return }
        change { Self.closed(&$0) }
    }

    /// The other person ended this date (Date 08, SHOWUP-199): the sheet closes whatever it is doing, including while an
    /// end of ours is in flight (that call finishes on its own: a 409 re-reads into the same screen), and nothing of it
    /// stays saved, so it cannot come back after a process death. Not a dismissal: nothing is reported.
    func discardForPartnerEnd() {
        guard ui.route != nil else { return }
        change { Self.closed(&$0) }
    }

    /// The CTA of C / D, G or L: end the date. Inert while one is already in flight.
    func end() {
        guard let date = ui.date, let route = ui.route else { return }
        guard !ui.ending, let reason = endReasonFor(ui.step) else { return }
        let entry: EndEntry = route == .report ? .report : .endDateBar
        // `failed` stays set while a retry is in flight: the box above the CTA does not leave and come back, and the
        // layout does not jump. It goes with the success (the sheet closes) and a second failure keeps it.
        change { $0.ending = true }
        let store = self.store
        let id = date.id
        Task { [weak self] in
            let result = await store.end(dateId: id, reason: reason, entry: entry)
            self?.ended(result)
        }
    }

    private func ended(_ result: EndDateResult) {
        switch result {
        case .ended(let outcome):
            change {
                Self.closed(&$0)
                $0.landed = outcome
            }
        case .refused(let code):
            refused(code)
        case .failed:
            change {
                $0.ending = false
                $0.failed = true
            }
        }
    }

    /// R5: each server refusal and what the client does with it. Every one but an unknown code re-reads the date.
    private func refused(_ code: String) {
        switch code {
        case "before_no_show_time":
            change {
                $0.ending = false
                $0.failed = false
                $0.step = .guide
            }
            reread()
        case "not_checked_in":
            // Report goes back to its menu, Wrap (whose bar needs your own I'm here) closes.
            if ui.route == .report {
                change {
                    $0.ending = false
                    $0.failed = false
                    $0.step = .menu
                    $0.checkedIn = false
                }
            } else {
                change {
                    Self.closed(&$0)
                    $0.checkedIn = false
                }
            }
            reread()
        case "date_not_active", "before_meet", "met_for_a_fact", refusedNotFound:
            change { Self.closed(&$0) }
            reread()
        default:
            // Unknown: the person cannot tell it from a failure, and a retry is the honest answer.
            change {
                $0.ending = false
                $0.failed = true
            }
        }
    }

    /// `Stay for now` on L: an internal flag, one more each tap; the sheet closes and the date continues.
    func stay() {
        guard let date = ui.date, ui.visible, ui.step == .uncomfortable, !ui.ending else { return }
        change { Self.closed(&$0) }
        // Not awaited, and holding the store and the id rather than `self`, so it outlives this model: the person is
        // not kept waiting on evidence, and a failed flag shows nothing (the ticket).
        let store = self.store
        let id = date.id
        Task { _ = await store.flagDiscomfort(dateId: id) }
    }

    /// K's `I'm here`, inside the window: the whole sheet closes and the host starts Date 03's I'm here with entry
    /// `report`. Nothing resumes afterwards (the reference: `onClose(); onImHere()`). Outside the window K has no button.
    func imHereFirst() {
        guard ui.step == .first, !ui.ending, ui.firstCanTap else { return }
        change {
            Self.closed(&$0)
            $0.openImHere = .report
        }
    }

    /// The host has started I'm here.
    func consumeImHere() { change { $0.openImHere = nil } }

    func consumeOpenChat() { change { $0.openChat = false } }

    func consumeLanded() { change { $0.landed = nil } }
}
