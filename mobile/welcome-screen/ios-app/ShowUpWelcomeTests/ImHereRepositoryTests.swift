// ImHereRepositoryTests.swift
// ShowUp · what the four I'm here routes answer and how the app reads them, and the 5 s ticker (SHOWUP-211). Android's
// `ImHereRepositoryTest.kt`, case for case.
//
// Every assertion is made against bytes the generated client sent or parsed: the transport here answers in-process,
// and the client encodes and decodes exactly as it will in the app.

import XCTest
import OpenAPIRuntime
import HTTPTypes
import ShowUpAPI
@testable import ShowUpWelcome

final class ImHereRepositoryTests: XCTestCase {

    /// What the transport saw, and what it answers next, one request at a time.
    private actor Exchange {
        struct Request { let method: HTTPRequest.Method; let path: String?; let body: String }
        /// A status and a body; a nil status is no answer at all (the network).
        struct Answer { let status: Int?; let body: String }

        private(set) var requests: [Request] = []
        private var answers: [Answer] = []

        func queue(_ status: Int?, _ body: String = "") { answers.append(Answer(status: status, body: body)) }

        func next(_ request: Request) -> Answer {
            requests.append(request)
            return answers.isEmpty ? Answer(status: 500, body: "") : answers.removeFirst()
        }
    }

    private struct Transport: ClientTransport {
        let exchange: Exchange

        func send(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL,
                  operationID: String) async throws -> (HTTPResponse, HTTPBody?) {
            var text = ""
            if let body { text = try await String(collecting: body, upTo: 1 << 20) }
            let answer = await exchange.next(Exchange.Request(method: request.method, path: request.path, body: text))
            guard let status = answer.status else { throw URLError(.notConnectedToInternet) }
            return (HTTPResponse(status: .init(code: status), headerFields: [.contentType: "application/json"]),
                    HTTPBody(answer.body))
        }
    }

    private let exchange = Exchange()
    private let id = "0b7d4a1e-2c3f-4e5a-8b6c-7d8e9f0a1b2c"
    private let fix = LocationFix(latitude: 52.5186, longitude: 13.3761, accuracyM: 12.5)
    /// 2026-12-08T17:55:30Z.
    private let tapAt = Date(timeIntervalSince1970: 1_796_752_530)
    /// 2026-12-08T17:50:00Z and 18:30:00Z: the window of a 19:00 Berlin date.
    private let opens = Date(timeIntervalSince1970: 1_796_752_200)
    private let closes = Date(timeIntervalSince1970: 1_796_754_600)

    private var store: ImHereRepository {
        ImHereRepository(api: ShowUpAPI(tokens: InMemoryTokenStore(accessToken: "t"), transport: Transport(exchange: exchange)))
    }

    private func block(state: String = "you", met: Bool = false, partnerHereAt: String? = nil, ice: String? = nil) -> String {
        let at = partnerHereAt.map { "\"\($0)\"" } ?? "null"
        let ib = ice.map { "\"\($0)\"" } ?? "null"
        return """
        {"state":"\(state)","met":\(met),"window":"open","opensAt":"2026-12-08T17:50:00.000Z",\
        "closesAt":"2026-12-08T18:30:00.000Z","partnerHere":\(partnerHereAt != nil),"partnerHereAt":\(at),\
        "iceBreakerId":\(ib)}
        """
    }

    private func refusal(_ code: String) async {
        await exchange.queue(409, #"{"statusCode":409,"code":"\#(code)","error":"\#(code)","message":"x"}"#)
    }

    /// The body as values. The runtime pretty-prints, so a substring of the text would depend on spacing.
    private static func json(_ body: String) -> [String: Any] {
        guard let data = body.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [:] }
        return object
    }

    private func lastRequest() async -> Exchange.Request? { await exchange.requests.last }

    func testATapPostsTheFixTheEntryThePhonesClockAndTheTapIdAndAnswersTheBlock() async {
        await exchange.queue(200, block())
        let answer = await store.tap(dateId: "d1", fix: fix, entry: .coordinateCard, clientTime: tapAt, clientId: id)
        XCTAssertEqual(answer, .stored(ImHere(state: .you, met: false, window: .open, opensAt: opens, closesAt: closes,
                                              partnerHere: false, partnerHereAt: nil, iceBreakerId: nil)))
        guard let request = await lastRequest() else { return XCTFail("nothing was sent") }
        XCTAssertEqual(request.method, .post)
        XCTAssertEqual(request.path, "/dates/d1/im-here")
        let json = Self.json(request.body)
        XCTAssertEqual(json["entry"] as? String, "coordinate_card", request.body)
        XCTAssertEqual(json["clientId"] as? String, id, request.body)
        // The phone's clock, with milliseconds as the server writes its own (ServerDateTranscoder).
        XCTAssertEqual(json["clientTime"] as? String, "2026-12-08T17:55:30.000Z", request.body)
        XCTAssertEqual(json["latitude"] as? Double, 52.5186, request.body)
        XCTAssertEqual(json["longitude"] as? Double, 13.3761, request.body)
        XCTAssertEqual(json["accuracyM"] as? Double, 12.5, request.body)
    }

    func testAFixWithNoAccuracySendsNone() async {
        await exchange.queue(200, block())
        _ = await store.tap(dateId: "d1", fix: LocationFix(latitude: 1, longitude: 2, accuracyM: nil), entry: .dateScreen,
                            clientTime: tapAt, clientId: id)
        guard let request = await lastRequest() else { return XCTFail("nothing was sent") }
        XCTAssertNil(Self.json(request.body)["accuracyM"], request.body)
    }

    func testEachRefusalCodeIsReadFromThe409Body() async {
        for refusal in ImHereRefusal.allCases where refusal != .unknown {
            await self.refusal(refusal.wire)
            let answer = await store.tap(dateId: "d1", fix: fix, entry: .dateScreen, clientTime: tapAt, clientId: id)
            XCTAssertEqual(answer, .refused(refusal), refusal.wire)
        }
        await refusal("something_new")
        let unknown = await store.tap(dateId: "d1", fix: fix, entry: .dateScreen, clientTime: tapAt, clientId: id)
        XCTAssertEqual(unknown, .refused(.unknown))
    }

    func test404And403AreNotActive400And500NotSavedNoAnswerANetworkFailure() async {
        await exchange.queue(404, #"{"statusCode":404}"#)
        let missing = await store.tap(dateId: "d1", fix: fix, entry: .dateScreen, clientTime: tapAt, clientId: id)
        XCTAssertEqual(missing, .refused(.notActive))
        await exchange.queue(403, #"{"statusCode":403}"#)
        let forbidden = await store.confirmPartner(dateId: "d1")
        XCTAssertEqual(forbidden, .refused(.notActive))
        // A 400 the client cannot decode (no error fields) and one it can are both a 400.
        await exchange.queue(400, #"{"statusCode":400}"#)
        let bare = await store.tap(dateId: "d1", fix: fix, entry: .dateScreen, clientTime: tapAt, clientId: id)
        XCTAssertEqual(bare, .failed(.server))
        await exchange.queue(400, #"{"statusCode":400,"message":"x","error":"Bad Request"}"#)
        let full = await store.tap(dateId: "d1", fix: fix, entry: .dateScreen, clientTime: tapAt, clientId: id)
        XCTAssertEqual(full, .failed(.server))
        await exchange.queue(500, #"{"statusCode":500}"#)
        let broken = await store.tap(dateId: "d1", fix: fix, entry: .dateScreen, clientTime: tapAt, clientId: id)
        XCTAssertEqual(broken, .failed(.server))
        await exchange.queue(nil)
        let offline = await store.tap(dateId: "d1", fix: fix, entry: .dateScreen, clientTime: tapAt, clientId: id)
        XCTAssertEqual(offline, .failed(.network))
    }

    func testTheCodeIsReadWholeAndItsExpiryParsed() async {
        let token = String(repeating: "A", count: 71)
        await exchange.queue(200, #"{"code":"\#(token)","expiresAt":"2026-12-08T20:00:00.000Z"}"#)
        let issued = await store.code(dateId: "d1")
        XCTAssertEqual(issued, .issued(code: token, expiresAt: Date(timeIntervalSince1970: 1_796_760_000)))
        guard let request = await lastRequest() else { return XCTFail("nothing was sent") }
        XCTAssertEqual(request.method, .get)
        XCTAssertEqual(request.path, "/dates/d1/im-here/code")
        await refusal("outside_window")
        let early = await store.code(dateId: "d1")
        XCTAssertEqual(early, .refused(.outsideWindow))
        await exchange.queue(500, #"{"statusCode":500}"#)
        let broken = await store.code(dateId: "d1")
        XCTAssertEqual(broken, .failed(.server))
        await exchange.queue(nil)
        let offline = await store.code(dateId: "d1")
        XCTAssertEqual(offline, .failed(.network))
    }

    func testAScanPostsTheCodeExactlyAsReadAndAnswersBothAndMet() async {
        await exchange.queue(200, block(state: "both", met: true, partnerHereAt: "2026-12-08T17:58:00.000Z", ice: "ib_007"))
        let answer = await store.scan(dateId: "d1", code: "the-code_as-read")
        guard case .stored(let imHere) = answer else { return XCTFail("expected the block, got \(answer)") }
        XCTAssertEqual(imHere.state, .both)
        XCTAssertTrue(imHere.met)
        XCTAssertEqual(imHere.partnerHereAt, Date(timeIntervalSince1970: 1_796_752_680))
        XCTAssertEqual(imHere.iceBreakerId, "ib_007")
        guard let request = await lastRequest() else { return XCTFail("nothing was sent") }
        XCTAssertEqual(request.path, "/dates/d1/im-here/scan")
        XCTAssertEqual(Self.json(request.body) as NSDictionary, ["code": "the-code_as-read"] as NSDictionary)
    }

    func testAScanTheServerCannotRead400IsABadCodeAndBadCodeIsToo() async {
        await exchange.queue(400, #"{"statusCode":400}"#)
        let unreadable = await store.scan(dateId: "d1", code: "x")
        XCTAssertEqual(unreadable, .refused(.badCode))
        await refusal("bad_code")
        let bad = await store.scan(dateId: "d1", code: "x")
        XCTAssertEqual(bad, .refused(.badCode))
    }

    func testThePartnerConfirmPostsWithNoBodyAndAnswersTheBlock() async {
        await exchange.queue(200, block(state: "both", met: true, partnerHereAt: "2026-12-08T18:01:00.000Z"))
        let answer = await store.confirmPartner(dateId: "d1")
        guard case .stored = answer else { return XCTFail("expected the block, got \(answer)") }
        guard let request = await lastRequest() else { return XCTFail("nothing was sent") }
        XCTAssertEqual(request.method, .post)
        XCTAssertEqual(request.path, "/dates/d1/im-here/partner")
        XCTAssertEqual(request.body, "")
        await refusal("not_yet_here")
        let early = await store.confirmPartner(dateId: "d1")
        XCTAssertEqual(early, .refused(.notYetHere))
    }

    func testAnIssuedCodeNeverPrintsTheToken() {
        let issued = ImHereCodeResult.issued(code: imHereTestToken, expiresAt: imHereMeet)
        XCTAssertFalse(String(describing: issued).contains(imHereTestToken))
        XCTAssertFalse(String(reflecting: issued).contains(imHereTestToken))
        XCTAssertTrue(String(describing: issued).contains("<code>"))
    }
}

/// A wait the test releases one period at a time, so a 5 s loop is stepped with no clock. Not cancellable on purpose:
/// the test always steps it, and a loop stopped during the wait must see the stop when it wakes.
actor StepSleeper {
    private var waiting: [CheckedContinuation<Void, Never>] = []
    /// Every wait asked for, in ms.
    private(set) var asked: [Int] = []

    var pending: Int { waiting.count }

    func sleep(_ ms: Int) async {
        asked.append(ms)
        await withCheckedContinuation { waiting.append($0) }
    }

    /// Ends the oldest wait.
    func step() {
        guard !waiting.isEmpty else { return }
        waiting.removeFirst().resume()
    }
}

/// A count a `@Sendable` closure can add to: a captured `var` cannot be mutated from one.
@MainActor
final class TickCounter {
    var value = 0
}

@MainActor
final class RefreshTickerTests: XCTestCase {

    func testTheTickerRunsEvery5sWhileStartedOnceHoweverOftenStartedAndNotAfterStop() async {
        let sleeper = StepSleeper()
        let ticks = TickCounter()
        let ticker = RefreshTicker(sleep: { ms in await sleeper.sleep(ms) }, tick: {
            ticks.value += 1
            return true
        })
        XCTAssertFalse(ticker.running)
        ticker.start()
        ticker.start()
        XCTAssertTrue(ticker.running)
        await eventually("the first wait") { await sleeper.pending == 1 }
        await letCancelledWorkUnwind()
        let first = await sleeper.asked
        XCTAssertEqual(first, [5_000], "one loop, waiting 5 s; nothing at once: the screen has just read")
        XCTAssertEqual(ticks.value, 0)
        for expected in 1...3 {
            await sleeper.step()
            await eventually("tick \(expected)") {
                let pending = await sleeper.pending
                return ticks.value == expected && pending == 1
            }
        }
        ticker.stop()
        XCTAssertFalse(ticker.running)
        await sleeper.step()
        await letCancelledWorkUnwind()
        XCTAssertEqual(ticks.value, 3, "a loop stopped during its wait reads nothing")
        let pending = await sleeper.pending
        XCTAssertEqual(pending, 0, "and waits no more")
    }

    func testAnOwnerThatIsGoneEndsTheLoop() async {
        let sleeper = StepSleeper()
        let ticks = TickCounter()
        let ticker = RefreshTicker(sleep: { ms in await sleeper.sleep(ms) }, tick: {
            ticks.value += 1
            return false
        })
        ticker.start()
        await eventually("the first wait") { await sleeper.pending == 1 }
        await sleeper.step()
        await eventually("the tick") { ticks.value == 1 }
        await letCancelledWorkUnwind()
        let pending = await sleeper.pending
        XCTAssertEqual(pending, 0, "no wait after an owner that is gone")
    }
}
