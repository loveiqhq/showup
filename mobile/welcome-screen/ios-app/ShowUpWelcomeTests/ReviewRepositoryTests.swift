// ReviewRepositoryTests.swift
// ShowUp · Send review through the generated client, and the review variant on the date read (SHOWUP-203). Android's
// `ReviewRepositoryTest.kt`, case for case.
//
// A stub transport stands in for the server: it records the operation and the body it was sent and answers what the test
// says. The wire body is read back from the request the generated client really built.

import XCTest
import OpenAPIRuntime
import HTTPTypes
import ShowUpAPI
@testable import ShowUpWelcome

final class ReviewRepositoryTests: XCTestCase {

    private actor Sent {
        private(set) var operation: String?
        private(set) var path: String?
        private(set) var method: String?
        private(set) var body = ""
        func record(operation: String, path: String?, method: String, body: String) {
            self.operation = operation
            self.path = path
            self.method = method
            self.body = body
        }
    }

    /// Records what it is sent and answers the queued (status, body) pairs in order.
    private struct RecordingTransport: ClientTransport {
        let sent: Sent
        let answers: Answers

        func send(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL,
                  operationID: String) async throws -> (HTTPResponse, HTTPBody?) {
            var text = ""
            if let body { text = try await String(collecting: body, upTo: 64 * 1024) }
            await sent.record(operation: operationID, path: request.path, method: request.method.rawValue, body: text)
            let (status, answer) = await answers.next()
            return (HTTPResponse(status: .init(code: status), headerFields: [.contentType: "application/json"]), HTTPBody(answer))
        }
    }

    private actor Answers {
        private var queue: [(Int, String)] = []
        func add(_ status: Int, _ body: String) { queue.append((status, body)) }
        func next() -> (Int, String) { queue.isEmpty ? (200, "{\"reviewSent\":true}") : queue.removeFirst() }
    }

    private struct DeadTransport: ClientTransport {
        func send(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL,
                  operationID: String) async throws -> (HTTPResponse, HTTPBody?) {
            throw URLError(.notConnectedToInternet)
        }
    }

    private let sent = Sent()
    private let answers = Answers()

    private func api() -> ShowUpAPI {
        ShowUpAPI(tokens: InMemoryTokenStore(accessToken: "t"), transport: RecordingTransport(sent: sent, answers: answers))
    }

    private var reviews: ApiReviewRepository { ApiReviewRepository(api: api()) }

    private var body: ReviewBody {
        let answers = ReviewAnswers(selfAttendance: .onTime, partnerAttendance: .onTime)
            .withMetPlace(.yes).withMetTime(.yes).withVibe(0)
        return toSubmitBody(answers) ?? ReviewBody(partnerAttendance: "", selfAttendance: "")
    }

    private func refusal(_ code: String) -> String {
        "{\"statusCode\":409,\"code\":\"\(code)\",\"error\":\"\(code)\",\"message\":\"no\"}"
    }

    func testASendPostsTheCamelCaseBodyToTheDatesReviewRoute() async throws {
        await answers.add(200, "{\"reviewSent\":true}")
        let result = await reviews.submit(dateId: "d1", body: body)
        XCTAssertEqual(result, .sent)
        let operation = await sent.operation
        let method = await sent.method
        let path = await sent.path
        XCTAssertEqual(operation, "submitReview")
        XCTAssertEqual(method, "POST")
        XCTAssertEqual(path, "/dates/d1/review")
        let text = await sent.body
        XCTAssertTrue(text.contains("\"selfAttendance\":\"on_time\""), text)
        XCTAssertTrue(text.contains("\"metAtPlace\":true"), text)
        XCTAssertTrue(text.contains("\"vibe\":\"see_again\""), text)
        XCTAssertFalse(text.contains("null") || text.contains("metPlaceText"), "an unasked key is omitted, never null: \(text)")
    }

    func testAFullBodyReachesTheWireWithItsFreeTextAndCharmsInOrder() async throws {
        let full = ReviewAnswers(selfAttendance: .onTime, partnerAttendance: .onTime)
            .withMetPlace(.no).withPlaceText("  Cafe Mitte Hinterhof ").withMetTime(.no).withTimeText("19:35")
            .withVibe(0).withCharmToggled("kind").withCharmToggled("spark")
        let fullBody = try XCTUnwrap(toSubmitBody(full))
        let result = await reviews.submit(dateId: "d1", body: fullBody)
        XCTAssertEqual(result, .sent)
        let text = await sent.body
        let object = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(text.utf8)) as? NSDictionary)
        let expected: NSDictionary = [
            "partnerAttendance": "on_time", "selfAttendance": "on_time", "metAtPlace": false, "metAtTime": false,
            "metPlaceText": "Cafe Mitte Hinterhof", "metTime": "19:35", "vibe": "see_again", "charmIds": ["spark", "kind"],
        ]
        XCTAssertEqual(object, expected)
    }

    func testASecondSendIsTheSameSuccess() async {
        await answers.add(200, "{\"reviewSent\":true}")
        await answers.add(200, "{\"reviewSent\":true}")
        let first = await reviews.submit(dateId: "d1", body: body)
        let second = await reviews.submit(dateId: "d1", body: body)
        XCTAssertEqual(first, .sent)
        XCTAssertEqual(second, .sent)
    }

    func testA409ThatSaysItWasAlreadySentIsSent() async {
        await answers.add(409, refusal("review_already_sent"))
        let result = await reviews.submit(dateId: "d1", body: body)
        XCTAssertEqual(result, .sent)
        XCTAssertEqual(alreadySentReviewCodes, ["review_already_sent", "already_reviewed"])
    }

    func testEveryOtherRefusalAndAServerErrorIsAFailure() async {
        for code in ["not_on_date", "date_not_ended", "review_not_required", "review_variant_unsupported"] {
            await answers.add(409, refusal(code))
            let result = await reviews.submit(dateId: "d1", body: body)
            XCTAssertEqual(result, .failed(.server), code)
        }
        for status in [404, 500, 400] {
            await answers.add(status, "{}")
            let result = await reviews.submit(dateId: "d1", body: body)
            XCTAssertEqual(result, .failed(.server), "\(status)")
        }
    }

    func testOfflineIsANetworkFailure() async {
        let dead = ShowUpAPI(tokens: InMemoryTokenStore(accessToken: "t"), transport: DeadTransport())
        let result = await ApiReviewRepository(api: dead).submit(dateId: "d1", body: body)
        XCTAssertEqual(result, .failed(.network))
    }

    func testABodyTheGeneratedEnumsDoNotHoldIsNoRequestAtAll() async {
        let bad = ReviewBody(partnerAttendance: "sometimes", selfAttendance: "on_time")
        XCTAssertNil(ApiReviewRepository.dto(bad))
        let result = await reviews.submit(dateId: "d1", body: bad)
        XCTAssertEqual(result, .failed(.server))
        let operation = await sent.operation
        XCTAssertNil(operation, "nothing was sent")
    }

    // MARK: the variant on the date read

    private func ended(_ extra: String) async -> EndedOutcome? {
        await answers.add(200, "{\"date\":null,\"ended\":{\"dateId\":\"d1\",\"name\":\"Leonie\",\"endedByYou\":true,\"reason\":\"met\"\(extra)}}")
        let read = await DateRepository(api: api()).active(zone: "UTC")
        guard case .success(.ended(let outcome)) = read else { return nil }
        return outcome
    }

    func testANormalVariantAndReviewSentAreRead() async throws {
        let found = await ended(",\"reviewVariant\":\"normal\",\"reviewSent\":false")
        let o = try XCTUnwrap(found)
        XCTAssertEqual(o.reviewVariant, .normal)
        XCTAssertFalse(o.reviewSent)
        XCTAssertTrue(o.reviewDue)
    }

    func testASentReviewIsNotDue() async throws {
        let found = await ended(",\"reviewVariant\":\"normal\",\"reviewSent\":true")
        let o = try XCTUnwrap(found)
        XCTAssertFalse(o.reviewDue)
    }

    func testNoVariantIsNoReview() async throws {
        let found = await ended("")
        let o = try XCTUnwrap(found)
        XCTAssertNil(o.reviewVariant)
        XCTAssertFalse(o.reviewDue)
    }

    func testAVariantAnotherTicketBuildsIsNotDueHere() async throws {
        let found = await ended(",\"reviewVariant\":\"claimed_no_show\",\"reviewSent\":false")
        let o = try XCTUnwrap(found)
        XCTAssertEqual(o.reviewVariant, .unknown)
        XCTAssertFalse(o.reviewDue)
    }

    func testAVariantThisAppHasNeverHeardOfDoesNotFailTheRead() async throws {
        // The generated enum is strict: without `ReviewVariantLeniency` this whole read fails.
        let found = await ended(",\"reviewVariant\":\"a_future_variant\",\"reviewSent\":false")
        let o = try XCTUnwrap(found)
        XCTAssertEqual(o.name, "Leonie")
        XCTAssertNil(o.reviewVariant, "the unknown value is dropped before the generated decode: no review, never a crash")
        XCTAssertFalse(o.reviewDue)
    }

    func testTheLenientBoundaryTouchesNothingElse() {
        let known = "{\"date\":null,\"ended\":{\"dateId\":\"d1\",\"reviewVariant\":\"normal\"}}"
        XCTAssertEqual(ReviewVariantLeniency.dropUnknownVariant(known), known)
        let none = "{\"date\":null,\"ended\":null}"
        XCTAssertEqual(ReviewVariantLeniency.dropUnknownVariant(none), none)
        XCTAssertEqual(ReviewVariantLeniency.dropUnknownVariant("not json"), "not json")
        let unknown = "{\"date\":null,\"ended\":{\"dateId\":\"d1\",\"reviewVariant\":\"next_year\",\"reviewSent\":false}}"
        let cleaned = ReviewVariantLeniency.dropUnknownVariant(unknown)
        XCTAssertFalse(cleaned.contains("next_year"))
        XCTAssertTrue(cleaned.contains("\"dateId\""))
        XCTAssertTrue(cleaned.contains("\"reviewSent\""))
        XCTAssertEqual(ReviewVariantLeniency.known,
                       ["normal", "claimed_no_show", "claimed_discomfort", "you_no_show", "uncomfortable", "unsafe"])
    }

    func testTheVariantMapIsLenient() {
        XCTAssertNil(ReviewVariant.fromWire(nil))
        XCTAssertEqual(ReviewVariant.fromWire("normal"), .normal)
        XCTAssertEqual(ReviewVariant.fromWire("a_variant_from_next_year"), .unknown)
        XCTAssertEqual(ReviewVariant.fromWire("claimed_discomfort"), .unknown)
    }
}
