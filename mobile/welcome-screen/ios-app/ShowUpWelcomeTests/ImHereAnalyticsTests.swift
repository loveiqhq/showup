// ImHereAnalyticsTests.swift
// ShowUp · the four client events against events.json 1.4.38 (SHOWUP-211). Android's `ImHereAnalyticsTest.kt`, case for
// case.
//
// The payload keys are read from `design_handoff_showup/tracking/events.json`, so a property the taxonomy adds or drops
// fails here. The two retired events and `wrapup` are checked absent; the forbidden fields are checked absent from
// every payload. A Swift dictionary keeps no order, so the keys are compared as a set (Android also checks the order).

import XCTest
@testable import ShowUpWelcome

final class ImHereAnalyticsTests: XCTestCase {

    private func taxonomy() throws -> [String: Any] { try handoffJSON("tracking/events.json") }

    private func event(_ name: String, in taxonomy: [String: Any]) -> [String: Any]? {
        let families = taxonomy["families"] as? [[String: Any]] ?? []
        return families.flatMap { $0["events"] as? [[String: Any]] ?? [] }.first { $0["name"] as? String == name }
    }

    private func specKeys(_ name: String, in taxonomy: [String: Any]) throws -> [String] {
        let payload = try XCTUnwrap(event(name, in: taxonomy)?["payload"] as? [[String: Any]], name)
        return payload.compactMap { $0["name"] as? String }
    }

    private let stampKeys = Set(Stamp.of(0).keys)

    /// One of every event, as the model sends them.
    private let samples: [ChatAnalytics.Event] = [
        ImHereAnalytics.confirmSubmitted(dateId: "d1", entry: .coordinateCard, minutesVsStart: -4),
        ImHereAnalytics.checkFailed(dateId: "d1", reason: .tooFar, minutesVsStart: -3),
        ImHereAnalytics.codeShown(dateId: "d1", reason: .fallback, minutesVsStart: 2),
        ImHereAnalytics.partnerConfirmShown(dateId: "d1", minutesVsStart: 12),
    ]

    func testTheTaxonomyIs1_4_38AndEachEventIsTheClients() throws {
        let taxonomy = try taxonomy()
        XCTAssertEqual(taxonomy["taxonomy_version"] as? String, "1.4.38")
        for name in ImHereAnalytics.events {
            XCTAssertEqual(event(name, in: taxonomy)?["source"] as? String, "client", name)
        }
        // The fifth, the server's: never sent from here.
        XCTAssertEqual(event("arrival_confirmed", in: taxonomy)?["source"] as? String, "server")
        XCTAssertFalse(ImHereAnalytics.events.contains("arrival_confirmed"))
    }

    func testEveryPayloadIsExactlyTheTaxonomysKeysPlusTheStamp() throws {
        let taxonomy = try taxonomy()
        XCTAssertEqual(samples.map { $0.0 }, ImHereAnalytics.events)
        for (name, payload) in samples {
            let spec = try specKeys(name, in: taxonomy)
            XCTAssertEqual(Set(payload.keys), Set(spec).union(stampKeys), name)
            XCTAssertEqual(payload.count, spec.count + stampKeys.count, "\(name): no key twice, none extra")
        }
    }

    func testTheValuesAreTheRegistrysWireValues() {
        let submitted = samples[0].1
        XCTAssertEqual(submitted["date_id"] as? String, "d1")
        XCTAssertEqual(submitted["entry"] as? String, "coordinate_card")
        XCTAssertEqual(submitted["minutes_vs_start"] as? Int, -4)
        XCTAssertEqual(submitted["sensitivity_class"] as? Int, 0)
        XCTAssertEqual(samples[1].1["reason"] as? String, "too_far")
        XCTAssertEqual(samples[2].1["reason"] as? String, "fallback")
        XCTAssertEqual(samples[3].1["minutes_vs_start"] as? Int, 12)
    }

    func testTheRetiredEventsAreNotInTheTaxonomyAndNotHere() throws {
        let taxonomy = try taxonomy()
        for retired in ["arrival_confirm_shown", "arrival_undone"] {
            XCTAssertNil(event(retired, in: taxonomy), retired)
            XCTAssertFalse(ImHereAnalytics.events.contains(retired))
        }
        XCTAssertFalse(ImHereEntry.allCases.contains { $0.wire == "wrapup" })
    }

    func testNoPayloadCarriesAPlaceADistanceTheCodeOrTheOtherPerson() {
        let forbidden = "(?i)lat|lng|lon|coord|accura|distan|metre|meter|location|code|token|partner|user|other"
        for (name, payload) in samples {
            for key in payload.keys {
                XCTAssertFalse(regexFinds(forbidden, in: key), "\(name) carries \(key)")
            }
            XCTAssertFalse(payload.values.contains { $0 is Double || $0 is Float }, "\(name) carries a fraction")
        }
    }
}
