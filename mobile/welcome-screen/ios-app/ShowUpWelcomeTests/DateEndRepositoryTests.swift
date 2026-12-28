// DateEndRepositoryTests.swift
// ShowUp · the end, Stay for now and cancel calls, and the ended payload they and `GET /me/date` share (SHOWUP-197, 198)
//
// Android's `DateEndRepositoryTest.kt`: 200 / 409 codes / 404 / failures map to results, every reason maps, and a
// reason from an older server reads as `.chat`.

import XCTest
import OpenAPIRuntime
import HTTPTypes
import ShowUpAPI
@testable import ShowUpWelcome

final class DateEndRepositoryTests: XCTestCase {

    /// Returns a canned response.
    private struct StubTransport: ClientTransport {
        let status: Int
        let responseBody: String

        func send(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL,
                  operationID: String) async throws -> (HTTPResponse, HTTPBody?) {
            (HTTPResponse(status: .init(code: status), headerFields: [.contentType: "application/json"]),
             HTTPBody(responseBody))
        }
    }

    /// Records the body it was sent, and answers a canned response.
    private actor Sent {
        private(set) var body = ""
        func set(_ value: String) { body = value }
    }

    private struct RecordingTransport: ClientTransport {
        let sent: Sent
        let status: Int
        let responseBody: String

        func send(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL,
                  operationID: String) async throws -> (HTTPResponse, HTTPBody?) {
            if let body { await sent.set(try await String(collecting: body, upTo: 64 * 1024)) }
            return (HTTPResponse(status: .init(code: status), headerFields: [.contentType: "application/json"]),
                    HTTPBody(responseBody))
        }
    }

    /// Remembers the operation ids it was sent, and answers 204.
    private actor Operations {
        private(set) var ids: [String] = []
        func add(_ id: String) { ids.append(id) }
    }

    private struct OperationTransport: ClientTransport {
        let operations: Operations

        func send(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL,
                  operationID: String) async throws -> (HTTPResponse, HTTPBody?) {
            await operations.add(operationID)
            return (HTTPResponse(status: .init(code: 204)), nil)
        }
    }

    /// No response at all: the phone is offline.
    private struct DeadTransport: ClientTransport {
        func send(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL,
                  operationID: String) async throws -> (HTTPResponse, HTTPBody?) {
            throw URLError(.notConnectedToInternet)
        }
    }

    private func api(status: Int, body: String) -> ShowUpAPI {
        ShowUpAPI(tokens: InMemoryTokenStore(accessToken: "t"), transport: StubTransport(status: status, responseBody: body))
    }

    private func dead() -> ShowUpAPI {
        ShowUpAPI(tokens: InMemoryTokenStore(accessToken: "t"), transport: DeadTransport())
    }

    private func ends(_ status: Int, _ body: String) -> DateEndRepository { DateEndRepository(api: api(status: status, body: body)) }
    private func cancels(_ status: Int, _ body: String) -> CancelRepository { CancelRepository(api: api(status: status, body: body)) }

    private func outcome(_ reason: String, screen: String? = nil) -> String {
        let extra = screen.map { ",\"partnerScreen\":\"\($0)\"" } ?? ""
        return "{\"dateId\":\"d1\",\"name\":\"Leonie\",\"endedByYou\":true,\"reason\":\"\(reason)\"\(extra)}"
    }

    private func refusal(_ code: String) -> String {
        "{\"statusCode\":409,\"code\":\"\(code)\",\"error\":\"\(code)\",\"message\":\"no\"}"
    }

    func testAnEndReadsTheOutcomeWithItsReasonAndTheMatchsScreen() async {
        let result = await ends(200, outcome("partner_no_show", screen: "ended_not_confirmed"))
            .end(dateId: "d1", reason: .partnerNoShow, entry: .report)
        guard case .ended(let ended) = result else { return XCTFail("expected an outcome, got \(result)") }
        XCTAssertEqual(ended.reason, .partnerNoShow)
        XCTAssertEqual(ended.partnerScreen, .endedNotConfirmed)
        XCTAssertFalse(ended.metConfirmed, "an older server sends no flag")
        XCTAssertEqual(ended.name, "Leonie")
        XCTAssertTrue(ended.endedByYou)
    }

    func testEveryEndReasonAndEntryHasTheServersWireValue() {
        XCTAssertEqual(EndReason.allCases.map(\.rawValue), ["met", "partner_no_show", "uncomfortable"])
        XCTAssertEqual(EndEntry.allCases.map(\.rawValue), ["end_date_bar", "report"])
    }

    func testAnEndRefusedWith409CarriesTheServersCode() async {
        for code in ["date_not_active", "not_checked_in", "before_meet", "before_no_show_time", "met_for_a_fact"] {
            let result = await ends(409, refusal(code)).end(dateId: "d1", reason: .met, entry: .endDateBar)
            XCTAssertEqual(result, .refused(code: code))
        }
    }

    func testAnEndWithTheSwitchOffIsARefusalNotAFailure() async {
        let result = await ends(404, "{\"statusCode\":404,\"message\":\"Not Found\"}")
            .end(dateId: "d1", reason: .met, entry: .endDateBar)
        XCTAssertEqual(result, .refused(code: refusedNotFound))
    }

    func testAnEndThatFailsIsTheServersAndADeadNetworkIsTheNetworks() async {
        let server = await ends(500, "{}").end(dateId: "d1", reason: .met, entry: .endDateBar)
        XCTAssertEqual(server, .failed(.server))
        let network = await DateEndRepository(api: dead()).end(dateId: "d1", reason: .met, entry: .endDateBar)
        XCTAssertEqual(network, .failed(.network))
    }

    func testStayForNowReportsWhetherTheFlagLanded() async {
        let landed = await ends(204, "").flagDiscomfort(dateId: "d1")
        XCTAssertTrue(landed)
        let failed = await ends(500, "{}").flagDiscomfort(dateId: "d1")
        XCTAssertFalse(failed)
    }

    private let note = "I'm so sorry, something came up and I cannot make it tonight."

    func testACancelReadsTheOutcome() async {
        let result = await cancels(200, outcome("cancelled")).cancel(dateId: "d1", message: note)
        guard case .cancelled(let cancelled) = result else { return XCTFail("expected an outcome, got \(result)") }
        XCTAssertEqual(cancelled.reason, .cancelled)
        XCTAssertNil(cancelled.cancelMessage)
        XCTAssertFalse(cancelled.youWereHere)
    }

    func testACancelSendsTheMessageAndTheCancelLinkEntry() async {
        let sent = Sent()
        let transport = RecordingTransport(sent: sent, status: 200, responseBody: outcome("cancelled"))
        let repo = CancelRepository(api: ShowUpAPI(tokens: InMemoryTokenStore(accessToken: "t"), transport: transport))
        _ = await repo.cancel(dateId: "d1", message: note)
        let body = await sent.body
        let json = (try? JSONSerialization.jsonObject(with: Data(body.utf8))) as? [String: Any]
        XCTAssertEqual(json?["message"] as? String, note)
        XCTAssertEqual(json?["entry"] as? String, "cancel_link")
    }

    func testTheOutcomeCarriesTheCancelMessageAndWhetherYouWereHere() async {
        let body = "{\"dateId\":\"d1\",\"name\":\"Leonie\",\"endedByYou\":false,\"reason\":\"cancelled\","
            + "\"cancelMessage\":\"Sorry\",\"youWereHere\":true}"
        guard case .success(.ended(let out)) = await DateRepository(api: api(status: 200, body: "{\"date\":null,\"ended\":" + body + "}"))
            .active(zone: "UTC") else { return XCTFail("expected an ended read") }
        XCTAssertEqual(out.cancelMessage, "Sorry")
        XCTAssertTrue(out.youWereHere)
    }

    func testACancelRefusedWith409CarriesTheCode404IsTheSwitchTheRestFail() async {
        for code in ["date_not_active", "checked_in", "cancel_link_gone"] {
            let result = await cancels(409, refusal(code)).cancel(dateId: "d1", message: note)
            XCTAssertEqual(result, .refused(code: code))
        }
        let off = await cancels(404, "{}").cancel(dateId: "d1", message: note)
        XCTAssertEqual(off, .refused(code: refusedNotFound))
        let server = await cancels(500, "{}").cancel(dateId: "d1", message: note)
        XCTAssertEqual(server, .failed(.server))
        let network = await CancelRepository(api: dead()).cancel(dateId: "d1", message: note)
        XCTAssertEqual(network, .failed(.network))
    }

    func testTheEndedObjectMapsEveryReasonAndTheMatchsScreen() async {
        let screens = ["met": "ended_met", "partner_no_show": "ended_didnt_find",
                       "uncomfortable": "ended_uncomfortable"]
        let expected: [(String, OutcomeReason)] = [("chat", .chat), ("cancelled", .cancelled), ("met", .met),
                                                   ("partner_no_show", .partnerNoShow), ("uncomfortable", .uncomfortable)]
        for (wire, reason) in expected {
            let extra = screens[wire].map { ",\"partnerScreen\":\"\($0)\"" } ?? ""
            let body = "{\"date\":null,\"ended\":{\"dateId\":\"d1\",\"name\":\"Leonie\",\"endedByYou\":false,\"reason\":\"\(wire)\"\(extra)}}"
            let read = await DateRepository(api: api(status: 200, body: body)).active(zone: "Europe/Berlin")
            guard case .success(.ended(let ended)) = read else { return XCTFail("expected an ended outcome for \(wire)") }
            XCTAssertEqual(ended.reason, reason, wire)
            XCTAssertEqual(ended.partnerScreen, PartnerScreen.fromWire(screens[wire]), wire)
        }
    }

    func testTheSevenPartnerScreensAndTheMetFlagReadOffTheWire() async {
        let wires: [(String, PartnerScreen)] = [
            ("ended_not_confirmed", .endedNotConfirmed), ("ended_didnt_find", .endedDidntFind), ("ended_met", .endedMet),
            ("confirmed_you", .confirmedYou), ("ended_uncomfortable", .endedUncomfortable), ("date_timed_out", .dateTimedOut),
            ("date_partner_account_gone", .datePartnerAccountGone),
        ]
        XCTAssertEqual(PartnerScreen.allCases.count, wires.count)
        for (wire, screen) in wires {
            XCTAssertEqual(PartnerScreen.fromWire(wire), screen, wire)
            // ... and through the generated DTO, as the server sends it.
            let wireBody = "{\"date\":null,\"ended\":{\"dateId\":\"d1\",\"name\":\"Leonie\",\"endedByYou\":false,"
                + "\"reason\":\"met\",\"partnerScreen\":\"\(wire)\"}}"
            let wireRead = await DateRepository(api: api(status: 200, body: wireBody)).active(zone: "Europe/Berlin")
            guard case .success(.ended(let decoded)) = wireRead else { return XCTFail("expected an ended outcome for \(wire)") }
            XCTAssertEqual(decoded.partnerScreen, screen, wire)
            XCTAssertFalse(decoded.metConfirmed, "no flag from an older server is false")
        }
        let body = "{\"date\":null,\"ended\":{\"dateId\":\"d1\",\"name\":\"Leonie\",\"endedByYou\":false,"
            + "\"reason\":\"met\",\"partnerScreen\":\"ended_met\",\"metConfirmed\":true}}"
        let read = await DateRepository(api: api(status: 200, body: body)).active(zone: "Europe/Berlin")
        guard case .success(.ended(let ended)) = read else { return XCTFail("expected an ended outcome, got \(read)") }
        XCTAssertTrue(ended.metConfirmed)
        XCTAssertEqual(partnerEndedRoute(ended, screen: .endedMet, photoURL: nil),
                       .partnerEnded(dateId: "d1", name: "Leonie", screen: .endedMet, photoURL: nil, metConfirmed: true), "the route carries it")
    }

    func testATimedOutDateOnTheWireReadsAsDate09ForBothPeopleWithItsMeetTime() async {
        // The shape the server sends (SHOWUP-218): `meetAt` is `toISOString()`, with fractional seconds.
        let body = "{\"date\":null,\"ended\":{\"dateId\":\"d1\",\"name\":\"Leonie\",\"endedByYou\":false,"
            + "\"reason\":\"timed_out\",\"partnerScreen\":\"date_timed_out\",\"meetAt\":\"2026-11-03T18:00:00.000Z\"}}"
        let read = await DateRepository(api: api(status: 200, body: body)).active(zone: "Europe/Berlin")
        guard case .success(.ended(let ended)) = read else { return XCTFail("expected an ended outcome, got \(read)") }
        XCTAssertEqual(ended.reason, .timedOut)
        XCTAssertEqual(ended.partnerScreen, .dateTimedOut)
        XCTAssertFalse(ended.endedByYou)
        XCTAssertEqual(ended.meetAt, Date(timeIntervalSince1970: 1_793_728_800))
    }

    func testEveryCaseOfAClosedDateReadsOffTheWire() async {
        for endCase in EndCase.allCases {
            let reason = endCase.screen == .dateTimedOut ? "timed_out" : "account_gone"
            let body = "{\"date\":null,\"ended\":{\"dateId\":\"d1\",\"name\":\"Leonie\",\"endedByYou\":false,\"reason\":\"\(reason)\","
                + "\"partnerScreen\":\"\(endCase.screen.rawValue)\",\"endCase\":\"\(endCase.rawValue)\",\"reviewPending\":true}}"
            let read = await DateRepository(api: api(status: 200, body: body)).active(zone: "Europe/Berlin")
            guard case .success(.ended(let ended)) = read else { return XCTFail("expected an ended outcome for \(endCase.rawValue)") }
            XCTAssertEqual(ended.endCase, endCase)
            XCTAssertEqual(ended.reason.rawValue, reason)
            XCTAssertEqual(endedRoute(ended), .partnerEnded(endCase.screen))
        }
    }

    // MARK: deleting the account while a date is on (Date 12, SHOWUP-219)

    func testARefusedDeletionCarriesTheOtherPersonsNameAndEveryOtherAnswerNeverTheAlert() async {
        func answer(_ status: Int, _ body: String) async -> DeletionAnswer { await requestAccountDeletion(api: api(status: status, body: body)) }
        let on = await answer(409, "{\"statusCode\":409,\"code\":\"date_active\",\"error\":\"date_active\",\"message\":\"x\",\"name\":\"Leonie\"}")
        XCTAssertEqual(on, .dateStillOn(name: "Leonie"))
        let accepted = await answer(202, "")
        XCTAssertEqual(accepted, .requested)
        let other = await answer(409, "{\"code\":\"other\",\"name\":\"Leonie\"}")
        XCTAssertEqual(other, .failed)
        let garbage = await answer(409, "not json")
        XCTAssertEqual(garbage, .failed)
        let broken = await answer(500, "")
        XCTAssertEqual(broken, .failed)
        let offline = await requestAccountDeletion(api: dead())
        XCTAssertEqual(offline, .failed)
    }

    func testTheRefusalAlertReadsTheTicket() {
        XCTAssertEqual(DateStillOnCopy.title, "Your date is still on")
        XCTAssertEqual(DateStillOnCopy.body("Leonie"), "You can delete your account once your date with Leonie has ended.")
        XCTAssertEqual(DateStillOnCopy.ok, "OK")
    }

    func testTheRealDevStoresTimesOutCallsTheTimeOutDevDateOperation() async {
        let operations = Operations()
        let repository = DateRepository(api: ShowUpAPI(tokens: InMemoryTokenStore(accessToken: "t"),
                                                       transport: OperationTransport(operations: operations)))
        let switched = await repository.timesOut()
        XCTAssertTrue(switched)
        let ids = await operations.ids
        XCTAssertEqual(ids, ["timeOutDevDate"])
        let gone = await repository.accountGone()
        XCTAssertTrue(gone)
        let both = await operations.ids
        XCTAssertEqual(both, ["timeOutDevDate", "accountGoneDevDate"])
    }

    func testAReasonFromAnOlderServerOrNoneReadsAsChat() {
        XCTAssertEqual(OutcomeReason.fromWire(nil), .chat)
        XCTAssertEqual(OutcomeReason.fromWire("something_new"), .chat)
    }

    func testAnActiveDateCarriesTheEndsSwitchAndTheCancelPenaltyFromTheServer() async {
        let body = """
        {"date":{"id":"d1","meetAt":"2026-11-03T18:00:00Z","meetDay":"today","unlockAt":"2026-11-03T16:30:00Z",\
        "coordinateOpen":false,"place":null,\
        "match":{"userId":"u2","name":"Leonie","age":null,"district":null,"distanceKm":null,"photoUrl":null,"attendedCount":0,"showUp":{"confirmed":0,"counted":0}},\
        "motivations":{"you":null,"them":null},"sharedVibes":[],"sharedInterests":[],"unread":null,\
        "imHere":{"state":"none","met":false,"window":"before","opensAt":"2026-11-03T17:50:00Z",\
        "closesAt":"2026-11-03T18:30:00Z","partnerHere":false,"partnerHereAt":null,"iceBreakerId":null},\
        "chatTutorialSeen":true,"endsEnabled":true,"changeAllowed":false,"cancelLinkGone":false,"cancelLinkGoneCause":null},"ended":null}
        """
        guard case .success(.active(let date)) = await DateRepository(api: api(status: 200, body: body)).active(zone: "UTC") else {
            return XCTFail("expected an active date")
        }
        XCTAssertTrue(date.endsEnabled)
    }
}
