// DateRepositoryTests.swift
// ShowUp · `GET /me/date` read into the app's types, through the generated client (SHOWUP-193)
//
// Android's `DateRepositoryTest.kt`: a date maps field for field, `{ date: null }` is no date, a failure
// is the server's, and a missing place or unread message is nil -- never a placeholder.

import XCTest
import OpenAPIRuntime
import HTTPTypes
import ShowUpAPI
@testable import ShowUpWelcome

final class DateRepositoryTests: XCTestCase {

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

    private func repo(status: Int, body: String) -> DateRepository {
        DateRepository(api: ShowUpAPI(tokens: InMemoryTokenStore(accessToken: "t"),
                                      transport: StubTransport(status: status, responseBody: body)))
    }

    private let full = """
    {"date":{"id":"d1","meetAt":"2026-11-03T18:00:00Z","meetDay":"today","unlockAt":"2026-11-03T16:30:00Z",\
    "coordinateOpen":false,"place":{"name":"Cafe Krone","address":"Oranienstrasse 42, Kreuzberg"},\
    "match":{"userId":"u2","name":"Leonie","age":28,"district":"Neukölln","distanceKm":1,\
    "photoUrl":"/uploads/leonie.jpg","attendedCount":4,"showUp":{"confirmed":4,"counted":5}},"motivations":{"you":"long_term","them":"long_term"},\
    "sharedVibes":["coffee_chat","playful"],"sharedInterests":["reading"],\
    "unread":{"count":2,"reason":"running_late","body":"Ten minutes late!","sentAt":"2026-11-03T17:10:00Z"},\
    "imHere":{"state":"none","met":false,"window":"open","opensAt":"2026-11-03T17:50:00Z","closesAt":"2026-11-03T18:30:00Z",\
    "partnerHere":true,"partnerHereAt":"2026-11-03T17:50:00Z","iceBreakerId":null},\
    "chatTutorialSeen":true,"endsEnabled":false,"changeAllowed":false,"cancelLinkGone":false,"cancelLinkGoneCause":null},"ended":null}
    """

    func testADateMapsFieldForField() async {
        guard case .success(.active(let date)) = await repo(status: 200, body: full).active(zone: "Europe/Berlin") else {
            return XCTFail("expected an active date")
        }
        XCTAssertEqual(date.id, "d1")
        XCTAssertEqual(date.meetAt, Date(timeIntervalSince1970: 1_793_728_800))
        XCTAssertEqual(date.unlockAt, Date(timeIntervalSince1970: 1_793_728_800 - 90 * 60))
        XCTAssertEqual(date.meetDay, "today")
        XCTAssertEqual(date.place, DatePlace(name: "Cafe Krone", address: "Oranienstrasse 42, Kreuzberg"))
        XCTAssertEqual(date.match.name, "Leonie")
        XCTAssertEqual(date.match.age, 28)
        XCTAssertEqual(date.match.distanceKm, 1)
        XCTAssertEqual(date.match.showUp, ShowUpRecord(confirmed: 4, counted: 5))
        XCTAssertTrue(date.match.photoUrl?.absoluteString.hasSuffix("/uploads/leonie.jpg") == true,
                      "the photo path becomes a loadable URL")
        XCTAssertEqual(date.motivationYou, "long_term")
        XCTAssertEqual(date.sharedVibes, ["coffee_chat", "playful"])
        XCTAssertEqual(date.sharedInterests, ["reading"])
        XCTAssertEqual(date.unread?.count, 2)
        XCTAssertEqual(date.unread?.reason, .runningLate)
        XCTAssertEqual(date.unread?.body, "Ten minutes late!")
        XCTAssertFalse(date.youHere)
        XCTAssertEqual(date.imHere.state, ImHereState.none)
        XCTAssertTrue(date.imHere.partnerHere)
        XCTAssertTrue(date.chatTutorialSeen)
        XCTAssertEqual(date.imHere.partnerHereAt, Date(timeIntervalSince1970: 1_793_728_800 - 10 * 60))
    }

    /// The server's real dates carry milliseconds (`toISOString()`); every other case here stubs them without.
    func testDatesTheServerWritesWithMillisecondsDecode() async {
        let withMillis = full
            .replacingOccurrences(of: "2026-11-03T18:00:00Z", with: "2026-11-03T18:00:00.000Z")
            .replacingOccurrences(of: "2026-11-03T16:30:00Z", with: "2026-11-03T16:30:00.000Z")
            .replacingOccurrences(of: "2026-11-03T17:10:00Z", with: "2026-11-03T17:10:00.000Z")
            .replacingOccurrences(of: "2026-11-03T17:50:00Z", with: "2026-11-03T17:50:00.000Z")
        guard case .success(.active(let date)) = await repo(status: 200, body: withMillis).active(zone: "Europe/Berlin") else {
            return XCTFail("a date with millisecond timestamps must decode")
        }
        XCTAssertEqual(date.meetAt, Date(timeIntervalSince1970: 1_793_728_800))
        XCTAssertEqual(date.unlockAt, Date(timeIntervalSince1970: 1_793_728_800 - 90 * 60))
        XCTAssertEqual(date.imHere.partnerHereAt, Date(timeIntervalSince1970: 1_793_728_800 - 10 * 60))
    }

    func testNoDateIsNone() async {
        guard case .success(.none) = await repo(status: 200, body: #"{"date":null,"ended":null}"#).active(zone: "Europe/Berlin") else {
            return XCTFail("expected no date")
        }
    }

    func testADateEndedInTheChatAndNotYetSeenIsEndedWithTheOtherPersonsFirstName() async {
        let body = #"{"date":null,"ended":{"dateId":"d9","name":"Leonie","endedByYou":false,"reason":"chat"}}"#
        let read = await repo(status: 200, body: body).active(zone: "Europe/Berlin")
        guard case .success(.ended(let outcome)) = read else { return XCTFail("expected an ended outcome, got \(read)") }
        XCTAssertEqual(outcome, EndedOutcome(dateId: "d9", name: "Leonie", endedByYou: false))
    }

    func testAnEndedOutcomeBringsTheMatchsPhotoAsALoadableURLForHAtTheNextLaunch() async {
        let body = #"{"date":null,"ended":{"dateId":"d9","name":"Leonie","endedByYou":false,"reason":"chat","photoUrl":"/uploads/p9.jpg"}}"#
        guard case .success(.ended(let outcome)) = await repo(status: 200, body: body).active(zone: "Europe/Berlin") else {
            return XCTFail("expected an ended outcome")
        }
        XCTAssertTrue(outcome.photoUrl?.absoluteString.hasSuffix("/uploads/p9.jpg") == true,
                      "a relative path becomes a loadable URL: \(String(describing: outcome.photoUrl))")
    }

    func testAnUnreadMessageSentWithNoChipHasNoReasonAndKeepsItsText() async {
        let noChip = full.replacingOccurrences(of: #""reason":"running_late""#, with: #""reason":null"#)
        guard case .success(.active(let date)) = await repo(status: 200, body: noChip).active(zone: "Europe/Berlin") else {
            return XCTFail("expected an active date")
        }
        XCTAssertNil(date.unread?.reason)
        XCTAssertEqual(date.unread?.body, "Ten minutes late!")
    }

    func testAServerErrorIsTheServers() async {
        let body = #"{"statusCode":500,"message":"Internal server error","error":"Internal Server Error"}"#
        guard case .failure(.server) = await repo(status: 500, body: body).active(zone: "Europe/Berlin") else {
            return XCTFail("expected a server failure")
        }
    }

    // MARK: - the imHere block (SHOWUP-211)

    func testTheImHereBlockMapsWholeAndTheOldReadersFieldsFollowIt() async {
        let both = full
            .replacingOccurrences(of: #""state":"none","met":false"#, with: #""state":"both","met":true"#)
            .replacingOccurrences(of: #""iceBreakerId":null"#, with: #""iceBreakerId":"ib_007""#)
        guard case .success(.active(let date)) = await repo(status: 200, body: both).active(zone: "UTC") else {
            return XCTFail("expected an active date")
        }
        let meet = Date(timeIntervalSince1970: 1_793_728_800)
        XCTAssertEqual(date.imHere, ImHere(state: .both, met: true, window: .open,
                                           opensAt: meet.addingTimeInterval(-10 * 60),
                                           closesAt: meet.addingTimeInterval(30 * 60),
                                           partnerHere: true, partnerHereAt: meet.addingTimeInterval(-10 * 60),
                                           iceBreakerId: "ib_007"))
        // Your own I'm here is stored; N's time is theirs.
        XCTAssertTrue(date.youHere)
        XCTAssertEqual(arrivalCard(date, seenAt: nil), meet.addingTimeInterval(-10 * 60))
    }

    func testYourOwnImHereAloneIsCheckedInWithNoArrivalCard() async {
        let you = full
            .replacingOccurrences(of: #""state":"none""#, with: #""state":"you""#)
            .replacingOccurrences(of: #""partnerHere":true,"partnerHereAt":"2026-11-03T17:50:00Z""#,
                                  with: #""partnerHere":false,"partnerHereAt":null"#)
        guard case .success(.active(let date)) = await repo(status: 200, body: you).active(zone: "UTC") else {
            return XCTFail("expected an active date")
        }
        XCTAssertEqual(date.imHere.state, .you)
        XCTAssertTrue(date.youHere)
        XCTAssertNil(arrivalCard(date, seenAt: nil), "no N")
    }

    func testTheDevPartnerImHerePostsToTheServersImHereRoute() async {
        let seen = Paths()
        let repo = DateRepository(api: ShowUpAPI(tokens: InMemoryTokenStore(accessToken: "t"),
                                                 transport: PathRecorder(paths: seen)))
        let ok = await repo.partnerChecksIn()
        XCTAssertTrue(ok)
        let requests = await seen.all
        XCTAssertEqual(requests.map(\.method), [.post])
        XCTAssertEqual(requests.map(\.path), ["/dev/date/im-here"])
    }

    /// The requests a transport saw.
    private actor Paths {
        struct Request { let method: HTTPRequest.Method; let path: String? }
        private(set) var all: [Request] = []
        func add(_ request: Request) { all.append(request) }
    }

    /// Answers every request 204 and records its method and path.
    private struct PathRecorder: ClientTransport {
        let paths: Paths

        func send(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL,
                  operationID: String) async throws -> (HTTPResponse, HTTPBody?) {
            await paths.add(Paths.Request(method: request.method, path: request.path))
            return (HTTPResponse(status: .init(code: 204)), nil)
        }
    }

    func testAMissingPlaceAndNoUnreadAreNilNeverAPlaceholder() async {
        let sparse = full
            .replacingOccurrences(of: #""place":{"name":"Cafe Krone","address":"Oranienstrasse 42, Kreuzberg"}"#, with: #""place":null"#)
            .replacingOccurrences(of: #""unread":{"count":2,"reason":"running_late","body":"Ten minutes late!","sentAt":"2026-11-03T17:10:00Z"}"#,
                                  with: #""unread":null"#)
        guard case .success(.active(let date)) = await repo(status: 200, body: sparse).active(zone: "Europe/Berlin") else {
            return XCTFail("expected an active date")
        }
        XCTAssertNil(date.place)
        XCTAssertNil(date.unread)
    }

    // MARK: - Date 01 update (SHOWUP-212): the new fields

    func testTheNewFieldsMapChangeAllowedTheLinkGoneCauseAndTheCallOff() async {
        let body = full
            .replacingOccurrences(of: #""changeAllowed":false"#, with: #""changeAllowed":true"#)
            .replacingOccurrences(of: #""cancelLinkGone":false,"cancelLinkGoneCause":null"#,
                                  with: #""cancelLinkGone":true,"cancelLinkGoneCause":"suggested_time","callOff":{"requestedByYou":false,"status":"open","sentAt":"2026-11-03T16:39:00Z","deadline":"2026-11-03T18:00:00Z"}"#)
        guard case .success(.active(let date)) = await repo(status: 200, body: body).active(zone: "Europe/Berlin") else {
            return XCTFail("expected an active date")
        }
        XCTAssertTrue(date.changeAllowed)
        XCTAssertEqual(date.cancelLinkGone, .suggestedTime)
        XCTAssertEqual(date.callOff, CallOff(sentAt: Date(timeIntervalSince1970: 1_793_728_800 - 81 * 60),
                                             deadline: Date(timeIntervalSince1970: 1_793_728_800)))
    }

    func testCantMakeItIsReadByItsWireValueAndTheDefaultsAreTheCalmOnes() async {
        // The server derives cancelLinkGone from the presence of a cause.
        let cant = full.replacingOccurrences(of: #""cancelLinkGone":false,"cancelLinkGoneCause":null"#,
                                             with: #""cancelLinkGone":true,"cancelLinkGoneCause":"cant_make_it""#)
        guard case .success(.active(let gone)) = await repo(status: 200, body: cant).active(zone: "Europe/Berlin") else {
            return XCTFail("expected an active date")
        }
        XCTAssertEqual(gone.cancelLinkGone, .cantMakeIt)
        guard case .success(.active(let calm)) = await repo(status: 200, body: full).active(zone: "Europe/Berlin") else {
            return XCTFail("expected an active date")
        }
        XCTAssertFalse(calm.changeAllowed)
        XCTAssertNil(calm.cancelLinkGone)
        XCTAssertNil(calm.callOff)
    }

    func testAGoneLinkWithAnUnnamedCauseStaysGoneAndAFalseOneNeverIs() {
        XCTAssertEqual(CancelLinkGone.resolve(gone: true, cause: "something_new"), .suggestedTime)
        XCTAssertEqual(CancelLinkGone.resolve(gone: true, cause: nil), .suggestedTime)
        XCTAssertEqual(CancelLinkGone.resolve(gone: true, cause: "cant_make_it"), .cantMakeIt)
        XCTAssertNil(CancelLinkGone.resolve(gone: false, cause: "cant_make_it"))
        XCTAssertNil(CancelLinkGone.resolve(gone: false, cause: nil))
    }
}
