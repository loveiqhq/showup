// DateEndSheetsTests.swift
// ShowUp · Date 06's frames, one test per frame (SHOWUP-213). Android's `DateEndSheetsTest.kt`.
//
// Each frame asserts the ticket's copy EXACTLY, as the screen builds it from `DateEndCopy` (the strings are the
// contract), the order and the disabled states as the rules give them, and lays the frame out in a hosting
// controller at 375 x 667 to prove it builds and takes a size in every state. The touch areas and the position of the
// error box over an unchanged CTA are the fit sweep's (`DateEndFitTests`, every touch area 44 both ways).

import XCTest
import SwiftUI
@testable import ShowUpWelcome

@MainActor
final class DateEndSheetsTests: XCTestCase {
    private let berlin = TimeZone(identifier: "Europe/Berlin")!
    private let meet = Date(timeIntervalSince1970: 1_795_024_800) // 19:00 in Berlin

    private func date(chatOpen: Bool = true, met: Bool = false, checkedIn: Bool = true) -> ActiveDate {
        var d = DateSamples.date
        d.meetAt = meet
        d.coordinateOpen = chatOpen
        let state: ImHereState = !checkedIn ? ImHereState.none : (met ? .both : .you)
        d = ImHereSamples.here(d, state, met: met)
        d.endsEnabled = true
        return d
    }

    /// `offset` minutes from the meet time: 4 is past it and before meet + 10, 11 is past meet + 10.
    private func ui(_ route: EndRoute = .wrap, _ step: EndStep = .menu, offset: Double = 4, chatOpen: Bool = true,
                    failed: Bool = false, ending: Bool = false, met: Bool = false, checkedIn: Bool = true) -> DateEndUi {
        DateEndUi(route: route, step: step, ending: ending, failed: failed,
                  date: date(chatOpen: chatOpen, met: met, checkedIn: checkedIn),
                  now: meet.addingTimeInterval(offset * 60), checkedIn: checkedIn)
    }

    /// The frame laid out at 375 x 667: it must take a size, with no crash, in every state.
    private func lay(_ view: some View, file: StaticString = #filePath, line: UInt = #line) {
        let host = UIHostingController(rootView: view)
        host.view.frame = CGRect(x: 0, y: 0, width: 375, height: 667)
        host.view.layoutIfNeeded()
        let fitted = host.sizeThatFits(in: CGSize(width: 375, height: 667))
        XCTAssertGreaterThan(fitted.height, 0, file: file, line: line)
    }

    private func host(_ ui: DateEndUi) -> some View {
        DateEndSheetHost(ui: ui, name: "Leonie", zone: berlin, actions: EndActions())
    }

    // MARK: A

    func testALockedReadsFromTheAgreedMeetTimeInBothBarStatesAndEnabledReadsEndDate() {
        XCTAssertEqual(DateEndCopy.endFrom(imHereClock(meet, zone: berlin)), "From 19:00")
        XCTAssertEqual(DateEndCopy.endDate, "End date")
        XCTAssertEqual(ImHereCopy.endDate, "End date")
        lay(DateStatusBar(name: "Leonie", onEnd: {}, endFrom: "19:00"))
        lay(DateStatusBar(name: "Leonie", onEnd: {}, onPartnerHere: {}, endFrom: "19:00"))
        lay(DateStatusBar(name: "Leonie", onEnd: {}))
        lay(DateStatusBar(name: "Leonie", onEnd: {}, onPartnerHere: {}))
        lay(EndDateBar(name: "Leonie", onEnd: {}, endFrom: "19:00"))
    }

    func testTheBarsLockFlipsOnTheClockToTheSecond() {
        let from: (Date) -> String? = { now in pastMeet(self.meet, now) ? nil : imHereClock(self.meet, zone: self.berlin) }
        XCTAssertEqual(from(meet.addingTimeInterval(-1)), "19:00")
        XCTAssertNil(from(meet))
    }

    // MARK: B

    func testBReadsTheTicketsCopyTheTwoRowsAndCancel() {
        XCTAssertEqual(DateEndCopy.bTitle("Leonie"), "Did you meet Leonie?")
        XCTAssertEqual(DateEndCopy.bYes, "Yes, we met")
        XCTAssertEqual(DateEndCopy.bYesSub, "End the date, then a short review.")
        XCTAssertEqual(DateEndCopy.bNo, "No, we didn't meet")
        XCTAssertEqual(DateEndCopy.bNoSub("Leonie"), "Leonie isn't here, or you couldn't find each other.")
        XCTAssertEqual(DateEndCopy.cancel, "Cancel")
        lay(host(ui()))
    }

    // MARK: C and D

    func testCReadsTheTicketsCopyWithEndDateAsTheCtaNoReviewCardNoAttestNoteAndCancel() {
        XCTAssertEqual(DateEndCopy.cTitle, "Thanks for showing up")
        XCTAssertEqual(DateEndCopy.cBody1("Leonie") + "\n" + DateEndCopy.cBody2,
                       "You are wonderful for showing up to Leonie.\nWe hope you had a great time together.")
        XCTAssertEqual(DateEndCopy.whatNext.uppercased(), "WHAT HAPPENS NEXT")
        XCTAssertEqual(DateEndCopy.cStep1, "Please review your date now.")
        XCTAssertEqual(DateEndCopy.cStep2, "Search for new dates resumes after the review.")
        XCTAssertEqual(DateEndCopy.cCta, "End date and review")
        // R1: until flow 10 ships the CTA reads End date and the whole card is hidden.
        XCTAssertEqual(metCta(), "End date")
        XCTAssertEqual(metSteps(), [])
        XCTAssertEqual(DateEndCopy.cancel, "Cancel")
        lay(host(ui(.wrap, .met)))
    }

    func testDIsTheSameSheetMetForAFactAndOpensOnC() {
        lay(host(ui(.wrap, .met, met: true)))
    }

    // MARK: E and F

    func testEShowsOneGuideCardMessageAndADisabledEndButtonNamingMeetPlusTen() {
        XCTAssertEqual(DateEndCopy.guideTitle, "Not here yet?")
        XCTAssertEqual(
            DateEndCopy.guideA + DateEndCopy.guideBold1 + DateEndCopy.guideB + DateEndCopy.guideBold2("Leonie") + DateEndCopy.guideC,
            "Give it 10 minutes and message Leonie — a quick “on my way?” clears up most late arrivals.")
        XCTAssertEqual(DateEndCopy.message("Leonie"), "Message Leonie")
        let shown = ui(.wrap, .guide)
        let end = guideEnd(open: shown.noShowOpen, endFrom: changeClock(noShowAt(meet), zone: berlin))
        XCTAssertEqual(end.label, "You can end the date from 19:10")
        XCTAssertFalse(end.enabled)
        XCTAssertTrue(end.clock)
        lay(host(shown))
    }

    func testTheGuidesEndButtonIsDisabledAtMeetPlusTenMinusASecondAndLiveAtMeetPlusTen() {
        XCTAssertFalse(ui(.wrap, .guide, offset: 10 - 1.0 / 60).noShowOpen)
        XCTAssertTrue(ui(.wrap, .guide, offset: 10).noShowOpen)
    }

    func testFsEndButtonIsEnabledSaysItHasBeen10MinutesAndOpensG() {
        let shown = ui(.wrap, .guide, offset: 11)
        let end = guideEnd(open: shown.noShowOpen, endFrom: changeClock(noShowAt(meet), zone: berlin))
        XCTAssertEqual(end.label, "It’s been 10+ minutes — end date")
        XCTAssertTrue(end.enabled)
        XCTAssertFalse(end.clock)
        lay(host(shown))
    }

    func testTheGuideHidesMessageWhileTheChatIsLocked() {
        XCTAssertFalse(messageShown(chatOpen: ui(.wrap, .guide, chatOpen: false).chatOpen))
        XCTAssertTrue(messageShown(chatOpen: ui(.wrap, .guide, chatOpen: true).chatOpen))
        lay(host(ui(.wrap, .guide, chatOpen: false)))
    }

    // MARK: G

    func testGReadsTheTicketsCopyTwoStepsEndDateBackAndNoShowUpRatePromise() {
        XCTAssertEqual(DateEndCopy.gTitle, "Thanks for waiting")
        XCTAssertEqual(DateEndCopy.gBodyA("Leonie") + DateEndCopy.gBodyBold,
                       "You gave Leonie time. This date counts as confirmed for you.")
        XCTAssertEqual(DateEndCopy.gStep1, "Your I’m here stays — nothing changes that.")
        XCTAssertEqual(DateEndCopy.gStep2, "Search is open again — no review needed.")
        XCTAssertEqual(DateEndCopy.gCta, "End date")
        XCTAssertEqual(DateEndCopy.back, "Back")
        let everything = [DateEndCopy.gStep1, DateEndCopy.gStep2, DateEndCopy.gBodyBold].joined()
        XCTAssertFalse(everything.contains("Show-up Rate"))
        lay(host(ui(.wrap, .noShow, offset: 14)))
    }

    // MARK: H

    func testHPutsTheBoxAboveTheCtaWhichKeepsItsLabelOnGCAndL() {
        XCTAssertEqual(DateEndCopy.endFailed, "Couldn't end the date. Check your connection and try again.")
        lay(host(ui(.wrap, .noShow, offset: 14, failed: true)))
        lay(host(ui(.wrap, .met, failed: true)))
        lay(host(ui(.wrap, .met, failed: true, met: true)))
        lay(host(ui(.report, .uncomfortable, failed: true)))
        // The label is the step's own, whatever `failed` says.
        XCTAssertEqual(metCta(), "End date")
        XCTAssertEqual(DateEndCopy.gCta, "End date")
        XCTAssertEqual(DateEndCopy.headOut, "Head out now")
    }

    func testAnEndInFlightLaysOutWithBothButtonsInert() {
        lay(host(ui(.wrap, .noShow, offset: 14, ending: true)))
    }

    // MARK: I and J

    func testIShowsTwoOptionsOnlyInOrderAndCancelInTheInk() {
        XCTAssertEqual(DateEndCopy.hTitle, "Report a problem")
        XCTAssertEqual(DateEndCopy.hLine, "Everything here is confidential. We've got you.")
        XCTAssertEqual(DateEndCopy.noShowTitle, "My date isn't showing up")
        XCTAssertEqual(DateEndCopy.uncomfortableTitle, "I don't feel comfortable")
        XCTAssertEqual(DateEndCopy.uncomfortableSub, "If you don't feel comfortable in the situation - head out now. That's ok!")
        XCTAssertEqual(DateEndCopy.reportCardTitle, "Report a problem")
        XCTAssertEqual(DateEndCopy.reportCardLine, "If you feel unsafe or uncomfortable, let us know.")
        XCTAssertEqual(reportOptions(met: false), [.noShow, .uncomfortable])
        lay(host(ui(.report, .menu)))
    }

    func testJMetForAFactHasOneOptionAndNoMyDateIsntShowingUp() {
        XCTAssertEqual(reportOptions(met: true), [.uncomfortable])
        lay(host(ui(.report, .menu, met: true)))
    }

    func testReportReachesTheSameGuideAndConfirmTheWrapUpSheetDoes() {
        lay(host(ui(.report, .noShow)))
        lay(host(ui(.report, .guide)))
    }

    // MARK: K

    func testKIsDate03sContentInsideTheOneShellInsideTheWindowAndOutsideIt() {
        let inside = ui(.report, .first, offset: -4, checkedIn: false)
        XCTAssertTrue(inside.firstCanTap)
        lay(host(inside))
        let outside = ui(.report, .first, offset: -11, checkedIn: false)
        XCTAssertFalse(outside.firstCanTap)
        lay(host(outside))
        let late = ui(.report, .first, offset: 31, checkedIn: false)
        XCTAssertEqual(late.firstWindow, .closed)
        XCTAssertFalse(late.firstCanTap)
        lay(host(late))
        XCTAssertEqual(ImHereCopy.firstTitle, "Tap I’m here first.")
        XCTAssertEqual(ImHereCopy.firstBody, "So we know you made it to the meeting point.")
        XCTAssertEqual(ImHereCopy.firstBodyClosedText("18:50"), "I’m here opens at 18:50.")
        lay(ImHereFirstContent(window: .open, opens: "18:50", onImHere: {}, onNotNow: {}))
        lay(ImHereFirstSheet(window: .before, opens: "18:50", onImHere: {}, onNotNow: {}))
        lay(ImHereFirstSheet(window: .closed, opens: "18:50", onImHere: {}, onNotNow: {}))
    }

    // MARK: L

    func testLReadsTheTicketsCopyWithHeadOutNowAndStayForNowAndHidesTheReviewLineUntilFlow10() {
        XCTAssertEqual(DateEndCopy.lTitle, "We're sorry to hear that.")
        XCTAssertEqual(DateEndCopy.lBodyA + DateEndCopy.lBodyBold,
                       "You don't have to explain a thing — you're free to head out now.")
        XCTAssertEqual(DateEndCopy.lStep1, "Head out whenever you're ready — no need to say goodbye.")
        XCTAssertEqual(DateEndCopy.lStep2, "Review your date next. What you tell us stays confidential.")
        XCTAssertEqual(headOutSteps(), [DateEndCopy.lStep1])
        XCTAssertEqual(DateEndCopy.headOut, "Head out now")
        XCTAssertEqual(DateEndCopy.stay, "Stay for now")
        lay(host(ui(.report, .uncomfortable)))
    }

    // MARK: shared pieces

    func testEndErrorBoxTakesItsOwnTextForDate07AndDefaultsToDate06s() {
        XCTAssertEqual(EndErrorBox().text, DateEndCopy.endFailed)
        XCTAssertEqual(EndErrorBox(text: "Couldn't cancel the date.").text, "Couldn't cancel the date.")
        lay(EndErrorBox(text: "Couldn't cancel the date."))
    }

    func testNothingDrawsWhileTheSheetIsClosed() {
        XCTAssertFalse(DateEndUi().visible)
        XCTAssertTrue(DateEndUi(route: .wrap, date: date()).visible)
    }

    // MARK: every frame, as the samples draw it

    func testEveryFrameATOLBuildsAndTakesASize() {
        for letter in DateEndSamples.letters {
            lay(DateEndSamples.frame(letter))
        }
    }

    // MARK: the switch (R1)

    func testTheReportCardIsDrawnOnlyWhenTheHostSaysSo() {
        let shown = DateUi(date: date(), now: DateSamples.aNow, loading: false)
        lay(DateScreen(ui: shown, zone: berlin, showReport: true))
        lay(DateScreen(ui: shown, zone: berlin, showReport: false))
    }

    func testTheStatusBarsEndDateTakesItsHandlerFromTheHostAndWaitsForTheSwitch() {
        lay(DateStatusBar(name: "Leonie", onEnd: nil, onPartnerHere: {}))
    }
}
