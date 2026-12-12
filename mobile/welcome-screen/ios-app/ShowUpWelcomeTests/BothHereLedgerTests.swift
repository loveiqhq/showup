// BothHereLedgerTests.swift
// ShowUp · Q's once-per-date slot on the device: `su.imhere.q.<dateId>` (SHOWUP-211, R10). Android's
// `SharedPrefsBothHereLedgerTest.kt`, on a `UserDefaults` suite of its own so the phone's real slots are never touched.

import XCTest
@testable import ShowUpWelcome

@MainActor
final class BothHereLedgerTests: XCTestCase {
    private let suite = "showup.tests.both-here-ledger"

    private func defaults() throws -> UserDefaults { try XCTUnwrap(UserDefaults(suiteName: suite)) }

    override func setUp() async throws {
        try await super.setUp()
        UserDefaults.standard.removePersistentDomain(forName: suite)
    }

    override func tearDown() async throws {
        UserDefaults.standard.removePersistentDomain(forName: suite)
        try await super.tearDown()
    }

    func testADatesSlotIsSetOnceQIsShownAndSurvivesANewLedger() throws {
        let ledger = UserDefaultsBothHereLedger(defaults: try defaults())
        XCTAssertFalse(ledger.seen("d1"))
        ledger.markSeen("d1")
        XCTAssertTrue(ledger.seen("d1"))
        XCTAssertTrue(UserDefaultsBothHereLedger(defaults: try defaults()).seen("d1"))
        XCTAssertFalse(ledger.seen("d2"), "one slot per date")
        let slots = try defaults().dictionaryRepresentation().keys.filter { $0.hasPrefix(bothHereSlotPrefix) }
        XCTAssertEqual(slots.sorted(), ["su.imhere.q.d1"])
    }

    func testASlotOfTheWrongTypeReadsAsNotSeen() throws {
        try defaults().set("yes", forKey: "su.imhere.q.d1")
        XCTAssertFalse(UserDefaultsBothHereLedger(defaults: try defaults()).seen("d1"))
    }

    func testTheMemoryLedgerKeepsOneSlotPerDate() {
        let ledger = InMemoryBothHereLedger()
        XCTAssertFalse(ledger.seen("d1"))
        ledger.markSeen("d1")
        XCTAssertTrue(ledger.seen("d1"))
        XCTAssertFalse(ledger.seen("d2"))
    }
}
