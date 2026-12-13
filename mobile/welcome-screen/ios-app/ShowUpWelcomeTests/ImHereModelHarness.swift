// ImHereModelHarness.swift
// ShowUp · what the three `ImHereModel` suites share (SHOWUP-211): the fakes, the clock, the ids, the re-reads and the
// expected events. Android's `ImHereViewModelTest.kt` is one class; here it is three (bar and tap · scan and partner ·
// refresh), so no class nears CI's per-class time limit.
//
// A 19:00 date (18:00 UTC), the window 18:50–19:30, the phone's clock at 18:55 unless a test moves it. No test sleeps
// for a fixed time: each waits for the state its assertion needs (`eventually`); a read or a request that must stay in
// flight is held on a gate the test opens; the 5 s refresh waits on a `StepSleeper` the test steps. Events are asserted
// whole, as lines; no test reads a coordinate or the code out of an event. Every model a test drives is held in a
// local for the whole test: its tasks hold it weakly, so a temporary model would do nothing.

import XCTest
@testable import ShowUpWelcome

@MainActor
class ImHereModelHarness: XCTestCase {
    var now = imHereMeet.addingTimeInterval(-5 * 60)
    let analytics = RecordingAnalytics()
    let store = FakeImHereStore()
    let reader = FakeImHereFixReader()
    let precise = FakePreciseLocation()
    /// How many times `Open settings` reached the injected opener.
    var settingsOpened = 0
    let ledger = InMemoryBothHereLedger()
    let sleeper = StepSleeper()
    let gate = ReadGate()
    var ids = 0
    var rereads = 0

    /// A model on the fakes. The fix bound is 2 s unless a test needs another: no test's read takes that long unless it
    /// means to.
    func makeModel(fixTimeoutMs: Int = 2_000) -> ImHereModel {
        let sleeper = self.sleeper
        return ImHereModel(
            store: store, reader: reader, ledger: ledger, precise: precise,
            settings: { [unowned self] in self.settingsOpened += 1 },
            analytics: analytics,
            clock: { [unowned self] in self.now },
            newId: { [unowned self] in
                self.ids += 1
                return "id-\(self.ids)"
            },
            fixTimeoutMs: fixTimeoutMs,
            sleep: { ms in await sleeper.sleep(ms) },
            reread: { [unowned self] in self.rereads += 1 })
    }

    /// A model bound to Leonie's date carrying `imHere`.
    func ready(_ imHere: ImHere = imHereBlock(), fixTimeoutMs: Int = 2_000) -> ImHereModel {
        let m = makeModel(fixTimeoutMs: fixTimeoutMs)
        m.bind(imHereDate(imHere: imHere))
        return m
    }

    /// The reader answers once the test opens `gate`.
    func holdTheRead() async {
        let gate = self.gate
        await reader.setAnswer {
            await gate.wait()
            return imHereTestFix
        }
    }

    // MARK: the events, as lines

    var lines: [String] { analytics.entries.map { eventLine($0.event, $0.properties) } }

    /// The lines after the first `count`.
    func linesAfter(_ count: Int) -> [String] { Array(lines.dropFirst(count)) }

    func submittedLine(_ entry: ImHereEntry = .dateScreen, minutes: Int = -5) -> String {
        eventLine(ImHereAnalytics.arrivalConfirmSubmittedName,
                  imHereStamped(["date_id": "d1", "entry": entry.wire, "minutes_vs_start": minutes]))
    }

    func failedLine(_ reason: ImHereFailReason, minutes: Int = -5) -> String {
        eventLine(ImHereAnalytics.arrivalCheckFailedName,
                  imHereStamped(["date_id": "d1", "reason": reason.wire, "minutes_vs_start": minutes]))
    }

    func codeShownLine(_ reason: ImHereCodeReason, minutes: Int = -5) -> String {
        eventLine(ImHereAnalytics.arrivalCodeShownName,
                  imHereStamped(["date_id": "d1", "reason": reason.wire, "minutes_vs_start": minutes]))
    }

    func partnerShownLine(minutes: Int = -5) -> String {
        eventLine(ImHereAnalytics.partnerConfirmShownName, imHereStamped(["date_id": "d1", "minutes_vs_start": minutes]))
    }

    // MARK: what reached the fakes

    func taps() async -> [FakeImHereStore.Tap] { await store.taps }
    func scans() async -> [String] { await store.scans }
    func confirms() async -> Int { await store.confirms }
    func codes() async -> Int { await store.codes }
    func reads() async -> Int { await reader.reads }
}
