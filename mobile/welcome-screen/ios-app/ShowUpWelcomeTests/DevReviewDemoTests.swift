//  DevReviewDemoTests.swift
//  ShowUp · Review 01's live States frames (debug only). Android's `DevReviewDemoTest.kt`, case for case.
//
//  What the States page promises: four frames, each opening the real review in its state, with a demo repository behind
//  Send review that answers from memory.

#if DEBUG
import XCTest
@testable import ShowUpWelcome

@MainActor
final class DevReviewDemoTests: XCTestCase {
    private let subject = ReviewSubject(dateId: "dev-review-203", accountId: "0", name: "Leonie", place: "Cafe Krone", time: "19:00",
                                        endReason: "met")
    private let body = ReviewBody(partnerAttendance: "on_time", selfAttendance: "on_time")

    func testTheFourFramesAreLiveListedAndLaunchableAndNoOtherIdIsAReviewFrame() {
        XCTAssertEqual(reviewFrames, ["203", "203-answered", "203-send-failed", "203-long"])
        for id in reviewFrames {
            XCTAssertTrue(devLiveFrames.contains(id), id)
            XCTAssertEqual(devLiveFrame(DevState(id: id, ticket: "SHOWUP-203 Review 01", label: id)), id)
        }
        XCTAssertNil(devLiveFrame(DevState(id: "203-nope", ticket: "SHOWUP-203", label: "x")))
        XCTAssertEqual(Set(devStates.filter { $0.id.hasPrefix("203") }.map(\.id)), reviewFrames)
        // Each row has a frame of its own for the picture fallback.
        for id in reviewFrames { XCTAssertNotNil(DevFrame.of(id), id) }
    }

    func testEachFrameOpensWithItsOwnAnswersAndOnlyTheFailedOneTapsSend() {
        XCTAssertNil(demoReviewAnswers("203"))
        XCTAssertTrue(reviewComplete(demoReviewAnswers("203-answered") ?? ReviewAnswers()))
        XCTAssertEqual(demoReviewAnswers("203-send-failed"), ReviewSamples.answered.answers)
        XCTAssertFalse(reviewComplete(demoReviewAnswers("203-long") ?? ReviewAnswers()),
                       "the tallest has two follow-ups open and unanswered")
        XCTAssertEqual(reviewFrames.filter(demoTapsSend), ["203-send-failed"])
    }

    func testTheRouteCarriesTheSamplesNamePlaceAndAMeetTimeOfToday() throws {
        let ticket = demoReviewTicket("203")
        XCTAssertEqual(ticket.name, "Leonie")
        XCTAssertEqual(ticket.place, "Cafe Krone")
        XCTAssertEqual(ticket.endReason, "met")
        XCTAssertNil(ticket.referrer)
        let meetAt = try XCTUnwrap(ticket.meetAt)
        XCTAssertTrue(meetAt.hasSuffix("Z"))
        let parsed = try XCTUnwrap(parseMeetAt(meetAt))
        XCTAssertEqual(Calendar.current.component(.hour, from: parsed), 19)
        XCTAssertTrue(Calendar.current.isDateInToday(parsed))
        XCTAssertEqual(reviewSubjectOf(ticket, account: 0, zone: .current, is24h: true).time, "19:00")
    }

    func testASendSucceedsOnEveryFrameButTheFailingOneWhichFailsWithANetworkFailure() async {
        for frame in reviewFrames {
            let demo = DevReviewDemo(frame: frame, latencyMs: 0)
            let out = await demo.submit(dateId: "d", body: body)
            if frame == "203-send-failed" { XCTAssertEqual(out, .failed(.network)) } else { XCTAssertEqual(out, .sent, frame) }
        }
    }

    func testPrefillAnswersThroughTheModelFrameBLandsOnTheFailureAndAReviewAlreadyBegunIsLeftAlone() async {
        let failedStore = DevReviewDemo(frame: "203-send-failed", latencyMs: 0)
        let failed = ReviewModel(store: failedStore)
        failed.load(subject)
        prefillDemoReview(frame: "203-send-failed", model: failed)
        await eventually("frame B's send failed") { failed.ui.sendState == .failed }
        XCTAssertEqual(failed.ui.answers, ReviewSamples.answered.answers)
        XCTAssertTrue(failed.ui.errorShown)

        let long = ReviewModel(store: DevReviewDemo(frame: "203-long", latencyMs: 0))
        long.load(subject)
        prefillDemoReview(frame: "203-long", model: long)
        var tallest = ReviewSamples.tallest.answers
        tallest.placeText = ""
        tallest.timeText = ""
        XCTAssertEqual(long.ui.answers, tallest)

        let empty = ReviewModel(store: DevReviewDemo(frame: "203", latencyMs: 0))
        empty.load(subject)
        prefillDemoReview(frame: "203", model: empty)
        XCTAssertEqual(empty.ui.answers, ReviewAnswers())

        let begun = ReviewModel(store: DevReviewDemo(frame: "203-answered", latencyMs: 0))
        begun.load(subject)
        begun.selfAttendance(.late)
        prefillDemoReview(frame: "203-answered", model: begun)
        XCTAssertEqual(begun.ui.answers.selfAttendance, .late)
        XCTAssertNil(begun.ui.answers.partnerAttendance)
    }
}
#endif
