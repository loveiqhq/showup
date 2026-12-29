// ChangeRepositoryTests.swift
// ShowUp · what Date 05's routes answer and how the app reads them (SHOWUP-196). Android's
// `ChangeRepositoryTest.kt`: every assertion is made against bytes the generated client parsed.

import XCTest
import OpenAPIRuntime
import HTTPTypes
import ShowUpAPI
import os
@testable import ShowUpWelcome

final class ChangeRepositoryTests: XCTestCase {

    /// What was asked: "POST /path", and the last body.
    private final class Asked: Sendable {
        let line = OSAllocatedUnfairLock(initialState: "")
        let body = OSAllocatedUnfairLock(initialState: "")
    }

    /// Returns a canned response, whatever was asked.
    private struct StubTransport: ClientTransport {
        let status: Int
        let responseBody: String
        let asked: Asked

        func send(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL,
                  operationID: String) async throws -> (HTTPResponse, HTTPBody?) {
            asked.line.withLock { $0 = "\(request.method.rawValue) \(request.path ?? "")" }
            if let body {
                let sent = try await String(collecting: body, upTo: 65_536)
                asked.body.withLock { $0 = sent }
            }
            return (HTTPResponse(status: .init(code: status), headerFields: [.contentType: "application/json"]),
             responseBody.isEmpty ? nil : HTTPBody(responseBody))
        }
    }

    private func repo(status: Int, body: String, asked: Asked = Asked()) -> ChangeRepository {
        ChangeRepository(api: ShowUpAPI(tokens: InMemoryTokenStore(accessToken: "t"),
                                        transport: StubTransport(status: status, responseBody: body, asked: asked)))
    }

    private let request = SuggestRequest(time: Date(timeIntervalSince1970: 1_794_940_200), entry: .chatChip,
                                         clientId: "22222222-2222-4222-8222-222222222222", tz: "UTC")

    private let suggestion = #"{"id":"11111111-1111-4111-8111-111111111111","kind":"time","byYou":true,"time":"2026-11-17T18:30:00.000Z","wasTime":"2026-11-17T18:00:00.000Z","wasPlace":{"name":"Cafe Krone"},"deadline":"2026-11-17T17:30:00.000Z","createdAt":"2026-11-17T15:00:00.000Z","status":"pending"}"#

    func testASuggestionIsSentAndReadBack() async {
        let result = await repo(status: 201, body: suggestion).suggest(dateId: "d1", request: request)
        guard case .sent(let sent) = result else { return XCTFail("expected sent, got \(result)") }
        XCTAssertEqual(sent.kind, .time)
        XCTAssertEqual(sent.status, .pending)
        XCTAssertEqual(sent.wasPlaceName, "Cafe Krone")
    }

    func testA409IsStaleNotAFailureThePersonCanRetry() async {
        let result = await repo(status: 409, body: #"{"message":"past the cutoff"}"#).suggest(dateId: "d1", request: request)
        XCTAssertEqual(result, .stale)
    }

    func testA503AndA500AreFailuresWhichKShows() async {
        let a = await repo(status: 503, body: #"{"message":"places down"}"#).suggest(dateId: "d1", request: request)
        XCTAssertEqual(a, .failed(.server))
        let b = await repo(status: 500, body: #"{"message":"boom"}"#).suggest(dateId: "d1", request: request)
        XCTAssertEqual(b, .failed(.server))
    }

    func testAgreePostsTheSurfaceAndMapsTheAgreedSuggestion() async {
        let agreed = suggestion.replacingOccurrences(of: "\"pending\"", with: "\"agreed\"")
            .replacingOccurrences(of: "\"createdAt\"", with: "\"answeredAt\":\"2026-11-17T15:10:00.000Z\",\"createdAt\"")
        let result = await repo(status: 200, body: agreed).agree(dateId: "d1", suggestionId: "s1", surface: .thread)
        guard case .done(let done) = result else { return XCTFail("expected done, got \(result)") }
        XCTAssertEqual(done.status, .agreed)
        XCTAssertEqual(done.answeredAt, Date(timeIntervalSince1970: 1_794_928_200))
    }

    func testAgreeMaps409ToStaleAnd503And500ToFailures() async {
        let stale = await repo(status: 409, body: #"{"message":"not pending"}"#).agree(dateId: "d1", suggestionId: "s1", surface: .thread)
        XCTAssertEqual(stale, .stale)
        let a = await repo(status: 503, body: #"{"message":"down"}"#).agree(dateId: "d1", suggestionId: "s1", surface: .thread)
        XCTAssertEqual(a, .failed(.server))
        let b = await repo(status: 500, body: #"{"message":"boom"}"#).agree(dateId: "d1", suggestionId: "s1", surface: .thread)
        XCTAssertEqual(b, .failed(.server))
    }

    private let sid = "11111111-1111-4111-8111-111111111111"

    func testACounterNamesTheSuggestionItAnswersAndAFirstSuggestionNamesNone() async throws {
        let asked = Asked()
        let store = repo(status: 201, body: suggestion, asked: asked)
        _ = await store.suggest(dateId: "d1", request: request)
        func sent() throws -> [String: Any] {
            try XCTUnwrap(JSONSerialization.jsonObject(with: Data(asked.body.withLock { $0 }.utf8)) as? [String: Any])
        }
        var body = try sent()
        XCTAssertNil(body["answersId"])
        XCTAssertNil(body["placeId"])
        XCTAssertEqual(body["kind"] as? String, "time")
        var counter = request
        counter.answersId = sid
        _ = await store.suggest(dateId: "d1", request: counter)
        body = try sent()
        XCTAssertEqual((body["answersId"] as? String)?.lowercased(), sid)
    }

    func testKeepPostsToItsOwnRouteAndMapsTheKeptSuggestion() async {
        let kept = suggestion.replacingOccurrences(of: "\"pending\"", with: "\"kept\"")
            .replacingOccurrences(of: "\"createdAt\"", with: "\"answeredAt\":\"2026-11-17T15:10:00.000Z\",\"createdAt\"")
        let asked = Asked()
        let result = await repo(status: 200, body: kept, asked: asked).keep(dateId: "d1", suggestionId: sid)
        guard case .done(let done) = result else { return XCTFail("expected done, got \(result)") }
        XCTAssertEqual(done.status, .kept)
        XCTAssertEqual(done.answeredAt, Date(timeIntervalSince1970: 1_794_928_200))
        XCTAssertEqual(asked.line.withLock { $0 }, "POST /dates/d1/suggestions/\(sid)/keep")
    }

    func testKeepMaps409ToStaleAndA500ToAFailure() async {
        let stale = await repo(status: 409, body: #"{"message":"not pending"}"#).keep(dateId: "d1", suggestionId: sid)
        XCTAssertEqual(stale, .stale)
        let failed = await repo(status: 500, body: #"{"message":"boom"}"#).keep(dateId: "d1", suggestionId: sid)
        XCTAssertEqual(failed, .failed(.server))
    }

    func testTheListMapsARetiredPlaceAndAnEarlyCardThatExpired() async {
        let body = """
        [{"id":"33333333-3333-4333-8333-333333333333","kind":"place","byYou":false,\
        "place":{"placeId":"p1","name":"Bar Lenz","type":"bar","address":"A 1"},\
        "wasTime":"2026-11-17T18:00:00.000Z","wasPlace":{"name":"Cafe Krone"},"deadline":"2026-11-17T17:15:00.000Z",\
        "createdAt":"2026-11-17T15:00:00.000Z","status":"retired","answeredAt":"2026-11-17T16:00:00.000Z"},\
        {"id":"44444444-4444-4444-8444-444444444444","kind":"time","byYou":false,"time":"2026-11-17T18:30:00.000Z",\
        "wasTime":"2026-11-17T18:00:00.000Z","wasPlace":{"name":"Cafe Krone"},"deadline":"2026-11-17T17:15:00.000Z",\
        "createdAt":"2026-11-17T15:00:00.000Z","status":"expired","messagingOpenedAt":"2026-11-17T16:30:00.000Z",\
        "expiredAt":"2026-11-17T17:15:30.000Z","expiredBindingTime":"2026-11-17T18:00:00.000Z"}]
        """
        guard case .success(let list) = await repo(status: 200, body: body).suggestions(dateId: "d1") else {
            return XCTFail("expected the list")
        }
        XCTAssertEqual(list.map(\.status), [.retired, .expired])
        XCTAssertEqual(list.first?.place?.name, "Bar Lenz")
        XCTAssertEqual(list.first?.wasPlaceName, "Cafe Krone")
        XCTAssertNil(list.first?.messagingOpenedAt)
        XCTAssertEqual(list.last?.messagingOpenedAt, Date(timeIntervalSince1970: 1_794_933_000))
        XCTAssertEqual(list.last?.expiredBindingTime, Date(timeIntervalSince1970: 1_794_938_400))
    }
}
