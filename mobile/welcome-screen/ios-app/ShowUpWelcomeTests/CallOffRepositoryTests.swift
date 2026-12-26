// CallOffRepositoryTests.swift
// ShowUp · Call it off together and Match again through the generated client (SHOWUP-215): every new field of the contract read
// into the app's types, the three calls' answers, the 409 as the one fact it is, and the cancel's new entry.
//
// An ended read's `cancelEntry` is the contract's `CancelOutcomeEntry` (three values, `calloff_expired` is frame L); the cancel
// request keeps the two-valued `CancelEntry`. Both are read by wire value.

import XCTest
import OpenAPIRuntime
import HTTPTypes
import ShowUpAPI
@testable import ShowUpWelcome

final class CallOffRepositoryTests: XCTestCase {

    /// Returns a canned response and remembers what was asked.
    private final class Sent: @unchecked Sendable {
        private let lock = NSLock()
        private var ops: [String] = []
        private var bodies: [String] = []
        func add(_ op: String, _ body: String) {
            lock.lock(); defer { lock.unlock() }
            ops.append(op)
            bodies.append(body)
        }
        var operations: [String] { lock.lock(); defer { lock.unlock() }; return ops }
        var requestBodies: [String] { lock.lock(); defer { lock.unlock() }; return bodies }
    }

    private struct StubTransport: ClientTransport {
        let status: Int
        let responseBody: String
        let sent: Sent

        func send(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL,
                  operationID: String) async throws -> (HTTPResponse, HTTPBody?) {
            var text = ""
            if let body { text = String(decoding: try await Data(collecting: body, upTo: 1 << 16), as: UTF8.self) }
            sent.add(operationID, text)
            return (HTTPResponse(status: .init(code: status), headerFields: [.contentType: "application/json"]),
                    responseBody.isEmpty ? nil : HTTPBody(responseBody))
        }
    }

    private struct DeadTransport: ClientTransport {
        func send(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL,
                  operationID: String) async throws -> (HTTPResponse, HTTPBody?) {
            throw URLError(.notConnectedToInternet)
        }
    }

    private let sent = Sent()

    private func api(_ status: Int, _ body: String) -> ShowUpAPI {
        ShowUpAPI(tokens: InMemoryTokenStore(accessToken: "t"), transport: StubTransport(status: status, responseBody: body, sent: sent))
    }

    private func calls(_ status: Int, _ body: String = "") -> CallOffRepository { CallOffRepository(api: api(status, body)) }

    /// One string field of the i-th request body, parsed: the generated client pretty-prints its JSON (`"answer" : "keep"`).
    private func sentField(_ i: Int, _ key: String) -> String? {
        let bodies = sent.requestBodies
        guard i < bodies.count,
              let object = try? JSONSerialization.jsonObject(with: Data(bodies[i].utf8)) as? [String: Any] else { return nil }
        return object[key] as? String
    }

    private let openJson = #"{"requestedByYou":true,"status":"open","sentAt":"2026-11-03T16:39:00Z","deadline":"2026-11-03T18:00:00Z"}"#
    private let keptJson = #"{"requestedByYou":true,"status":"kept","sentAt":"2026-11-03T16:39:00Z","deadline":"2026-11-03T18:00:00Z","answeredAt":"2026-11-03T16:50:00Z"}"#
    private let sentAt = Date(timeIntervalSince1970: 1_793_728_800 - 81 * 60)
    private let deadline = Date(timeIntervalSince1970: 1_793_728_800)

    // MARK: the request

    func testARequestReadsTheCallOffTheServerStored() async {
        let result = await calls(200, openJson).request(dateId: "d1")
        XCTAssertEqual(result, .requested(CallOff(sentAt: sentAt, deadline: deadline, requestedByYou: true)))
        XCTAssertEqual(sent.operations, ["requestDateCallOff"])
    }

    func testAKeptCallOffReadsItsStatusAndWhenItWasAnswered() async {
        let result = await calls(200, keptJson).request(dateId: "d1")
        XCTAssertEqual(result, .requested(CallOff(sentAt: sentAt, deadline: deadline, requestedByYou: true, status: .kept,
                                                  answeredAt: Date(timeIntervalSince1970: 1_793_728_800 - 70 * 60))))
    }

    func testARefusedRequestIsTheOneFactThatTheServerHoldsADifferentState() async {
        for status in [409, 404] {
            guard case .refused = await calls(status, #"{"statusCode":409,"code":"call_off_exists","message":"no"}"#).request(dateId: "d1") else {
                return XCTFail("\(status) must be a refusal, not a failure")
            }
        }
    }

    func testANoResponseIsTheNetworkAndAServerErrorTheServers() async {
        let dead = CallOffRepository(api: ShowUpAPI(tokens: InMemoryTokenStore(accessToken: "t"), transport: DeadTransport()))
        let offline = await dead.request(dateId: "d1")
        XCTAssertEqual(offline, .failed(.network))
        let broken = await calls(500, #"{"statusCode":500}"#).request(dateId: "d1")
        XCTAssertEqual(broken, .failed(.server))
    }

    // MARK: the answer

    func testKeepReadsTheKeptCallOffAndSendsTheAnswerAndTheEntryByWireValue() async {
        let result = await calls(200, #"{"callOff":\#(keptJson)}"#).answer(dateId: "d1", choice: .keep, entry: .dateScreen)
        guard case .kept(let callOff) = result else { return XCTFail("expected kept, got \(result)") }
        XCTAssertEqual(callOff.status, .kept)
        XCTAssertEqual(sent.operations, ["answerDateCallOff"])
        XCTAssertEqual(sentField(0, "answer"), "keep")
        XCTAssertEqual(sentField(0, "entry"), "date_screen")
    }

    func testAgreeReadsTheViewersCalledOffOutcomeWithItsMatchAgainAnswer() async {
        let ended = #"{"dateId":"d1","name":"Leonie","endedByYou":false,"reason":"called_off","youWereHere":true,"matchAgain":"yes"}"#
        let result = await calls(200, #"{"ended":\#(ended)}"#).answer(dateId: "d1", choice: .agree, entry: .chat)
        guard case .agreed(let outcome) = result else { return XCTFail("expected agreed, got \(result)") }
        XCTAssertEqual(outcome.reason, .calledOff)
        XCTAssertTrue(outcome.youWereHere)
        XCTAssertEqual(outcome.matchAgain, .yes)
        XCTAssertEqual(sentField(0, "entry"), "chat")
    }

    func testAnAnswerThatCarriesNeitherHalfIsAServerFailure() async {
        let result = await calls(200, "{}").answer(dateId: "d1", choice: .agree, entry: .chat)
        XCTAssertEqual(result, .failed(.server))
    }

    func testARefusedAnswerIsARefusalWhateverTheCode() async {
        guard case .refused = await calls(409, #"{"statusCode":409,"code":"call_off_answered","message":"no"}"#)
            .answer(dateId: "d1", choice: .keep, entry: .chat) else { return XCTFail("expected a refusal") }
    }

    // MARK: Match again

    func testMatchAgainSendsEveryTapAndAnswers204() async {
        let repo = calls(204)
        let first = await repo.matchAgain(dateId: "d1", answer: .yes)
        let second = await repo.matchAgain(dateId: "d1", answer: .no)
        XCTAssertEqual([first, second], [.stored, .stored])
        XCTAssertEqual(sent.operations, ["answerMatchAgain", "answerMatchAgain"])
        XCTAssertEqual(sentField(0, "answer"), "yes")
        XCTAssertEqual(sentField(1, "answer"), "no")
    }

    func testALockedMatchAgainIsARefusalAndAServerErrorAFailure() async {
        guard case .refused = await calls(409, #"{"statusCode":409,"code":"match_again_closed","message":"no"}"#)
            .matchAgain(dateId: "d1", answer: .yes) else { return XCTFail("expected a refusal") }
        let broken = await calls(500, #"{"statusCode":500}"#).matchAgain(dateId: "d1", answer: .yes)
        XCTAssertEqual(broken, .failed(.server))
    }

    // MARK: the ended read and the cancel entry

    private let full = """
    {"date":null,"ended":{"dateId":"d1","name":"Leonie","endedByYou":false,"reason":"called_off","youWereHere":false,\
    "matchAgain":"no","meetAt":"2026-11-03T18:00:00Z"}}
    """

    func testTheEndedReadCarriesCalledOffAndTheViewersOwnMatchAgainAnswer() async {
        let dates = DateRepository(api: api(200, full))
        guard case .success(.ended(let outcome)) = await dates.active(zone: "Europe/Berlin") else { return XCTFail("expected an end") }
        XCTAssertEqual(outcome.reason, .calledOff)
        XCTAssertEqual(outcome.matchAgain, .no)
        XCTAssertNil(outcome.cancelEntry)
        XCTAssertEqual(outcome.meetAt, deadline)
        XCTAssertFalse(outcome.youWereHere)
    }

    func testTheExpiredRequestsEndedReadCarriesItsEntryForFrameL() async {
        let body = #"{"date":null,"ended":{"dateId":"d1","name":"Leonie","endedByYou":true,"reason":"cancelled","cancelEntry":"calloff_expired","meetAt":"2026-11-03T18:00:00Z"}}"#
        guard case .success(.ended(let outcome)) = await DateRepository(api: api(200, body)).active(zone: "Europe/Berlin") else {
            return XCTFail("expected an end")
        }
        XCTAssertEqual(outcome.cancelEntry, .calloffExpired)
        XCTAssertTrue(isCallOffExpired(outcome))
    }

    func testACancelFromTheCallOffCardSendsItsEntryAndAReadReturnsIt() async {
        let body = #"{"dateId":"d1","name":"Leonie","endedByYou":true,"reason":"cancelled","cancelEntry":"calloff_card"}"#
        let cancel = CancelRepository(api: api(200, body))
        let result = await cancel.cancel(dateId: "d1", message: "I'm so sorry, something came up and I can't make it today.",
                                         entry: .calloffCard)
        guard case .cancelled(let outcome) = result else { return XCTFail("expected a cancel, got \(result)") }
        XCTAssertEqual(outcome.cancelEntry, .calloffCard)
        XCTAssertEqual(sentField(0, "entry"), "calloff_card")
    }

    func testTheRedLinksCancelStillSendsItsOwnEntry() async {
        let body = #"{"dateId":"d1","name":"Leonie","endedByYou":true,"reason":"cancelled","cancelEntry":"cancel_link"}"#
        let result = await CancelRepository(api: api(200, body)).cancel(dateId: "d1", message: String(repeating: "a", count: 30))
        guard case .cancelled = result else { return XCTFail("expected a cancel, got \(result)") }
        XCTAssertEqual(sentField(0, "entry"), "cancel_link")
    }

    func testTheClientNeverSendsTheServersOwnExpiryEntry() async {
        let result = await CancelRepository(api: api(200, "{}")).cancel(dateId: "d1", message: String(repeating: "a", count: 30),
                                                                        entry: .calloffExpired)
        XCTAssertEqual(result, .failed(.server))
        XCTAssertTrue(sent.operations.isEmpty, "nothing is sent")
    }

    // MARK: the date's new fields

    func testTheDateReadsCanCallOffAndAnOpenRequestFromTheOtherPerson() async {
        let date = """
        {"date":{"id":"d1","meetAt":"2026-11-03T18:00:00Z","meetDay":"today","unlockAt":"2026-11-03T16:30:00Z","coordinateOpen":true,\
        "place":{"name":"Cafe Krone"},"match":{"userId":"u2","name":"Leonie","age":28,"district":"Neukölln","distanceKm":1,\
        "attendedCount":4,"showUp":{"confirmed":4,"counted":5}},"motivations":{"you":"long_term","them":"long_term"},\
        "sharedVibes":[],"sharedInterests":[],"unread":null,\
        "imHere":{"state":"none","met":false,"window":"open","opensAt":"2026-11-03T17:50:00Z","closesAt":"2026-11-03T18:30:00Z",\
        "partnerHere":false,"partnerHereAt":null,"iceBreakerId":null},\
        "chatTutorialSeen":true,"endsEnabled":true,"changeAllowed":false,"cancelLinkGone":true,"cancelLinkGoneCause":"cant_make_it",\
        "canCallOff":true,"callOff":{"requestedByYou":false,"status":"open","sentAt":"2026-11-03T16:39:00Z","deadline":"2026-11-03T18:00:00Z"}},"ended":null}
        """
        guard case .success(.active(let active)) = await DateRepository(api: api(200, date)).active(zone: "Europe/Berlin") else {
            return XCTFail("expected an active date")
        }
        XCTAssertTrue(active.canCallOff)
        XCTAssertEqual(active.callOff, CallOff(sentAt: sentAt, deadline: deadline))
        XCTAssertEqual(active.callOffForYou, active.callOff)
    }
}
