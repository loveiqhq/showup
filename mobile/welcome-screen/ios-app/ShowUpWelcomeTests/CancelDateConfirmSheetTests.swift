// CancelDateConfirmSheetTests.swift
// ShowUp · Date 07's frames: the ticket's copy exactly and in order for A to E, the solution box following the date it
// is given, the error box between the message and the choices, the link at the end of the Date screen's scroll and gone
// after this user's check-in, and F, G and H on the shared outcome screen (SHOWUP-214). Android's
// `CancelDateConfirmSheetTest.kt`.
//
// The strings are asserted as `CancelCopy` builds them (they are the contract, quoted from the ticket), the order and
// presence of each part from the fit anchors the sheet publishes, and every frame is laid out in a hosting controller
// to prove it builds and takes a size. The touch areas are the fit sweep's (`CancelFitTests`, every one 44 both ways).

import XCTest
import SwiftUI
@testable import ShowUpWelcome

@MainActor
final class CancelDateConfirmSheetTests: XCTestCase {
    private let berlin = TimeZone(identifier: "Europe/Berlin")!
    private let meet = Date(timeIntervalSince1970: 1_795_024_800) // 19:00 in Berlin
    private var early: Date { meet.addingTimeInterval(-3 * 3600) }

    private let note = "I'm so sorry, something came up and I cannot make it tonight."

    private func date(chatOpen: Bool = false, timeChange: Bool = true, checkedIn: Bool = false) -> ActiveDate {
        var d = DateSamples.date
        d.meetAt = meet
        d.unlockAt = meet.addingTimeInterval(-90 * 60)
        d.coordinateOpen = chatOpen
        d = ImHereSamples.here(d, checkedIn ? .you : ImHereState.none)
        d.endsEnabled = true
        d.changeAllowed = timeChange
        return d
    }

    private func ui(chatOpen: Bool = false, now: Date? = nil, note: String = "", failed: Bool = false,
                    cancelling: Bool = false, timeChange: Bool = true) -> CancelUi {
        CancelUi(open: true, note: note, cancelling: cancelling, failed: failed,
                 date: date(chatOpen: chatOpen, timeChange: timeChange), now: now ?? early)
    }

    // MARK: laying frames out

    private final class Sink {
        var frames: [String: CGRect] = [:]
        func record(_ value: [String: CGRect]) -> Bool {
            frames = value
            return true
        }
    }

    /// The anchors a view publishes, laid out at `width` x `height` tall enough that nothing scrolls out of the layout.
    private func anchors(_ view: some View, width: CGFloat = 390, height: CGFloat = 3000) -> [String: CGRect] {
        let sink = Sink()
        let root = view.overlayPreferenceValue(FitFrameKey.self) { frames in
            let _ = sink.record(frames)
            Color.clear
        }
        let controller = UIHostingController(rootView: root)
        controller.overrideUserInterfaceStyle = .light
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: width, height: height))
        window.rootViewController = controller
        window.isHidden = false
        window.layoutIfNeeded()
        controller.view.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        controller.view.layoutIfNeeded()
        window.isHidden = true
        window.rootViewController = nil
        return sink.frames
    }

    private func sheet(_ state: CancelUi, actions: CancelActions = CancelActions()) -> some View {
        CancelDateConfirmSheet(ui: state, name: "Leonie", pill: guardPill(state.date ?? date(), zone: berlin),
                               photoUrl: nil, actions: actions)
            .frame(width: 390)
    }

    private func layoutHost(_ view: some View) {
        let host = UIHostingController(rootView: view)
        host.view.frame = CGRect(x: 0, y: 0, width: 375, height: 667)
        host.view.layoutIfNeeded()
        XCTAssertGreaterThan(host.sizeThatFits(in: CGSize(width: 375, height: 667)).height, 0)
    }

    // MARK: the sheet

    func testTheTicketsCopyExactly() {
        XCTAssertEqual(guardPill(date(), zone: berlin), "Tonight · 19:00 · Cafe Krone")
        XCTAssertEqual(CancelCopy.counting("Leonie"), "Leonie is counting on you.")
        XCTAssertEqual(CancelCopy.titleLead + CancelCopy.titleItalic, "Cancel your date?")
        XCTAssertEqual(plain(CancelCopy.body("Leonie")),
                       "Leonie cleared the evening and is looking forward to meeting you. Cancelling lands on Leonie's side of the screen.")
        XCTAssertEqual(CancelCopy.reasons("Leonie").map(plain), [
            "Almost every date leaves you glad you went. The hard part is only the front door.",
            "Leonie chose you out of everyone. That's rare — showing up honours it.",
            "You'll go to sleep proud you stayed real and kept your word.",
        ])
        XCTAssertEqual(CancelCopy.solutionTitle("Leonie"), "Sometimes life happens — find a solution with Leonie!")
        XCTAssertEqual(CancelCopy.solutionBody("Leonie"),
                       "Would a later time work? Request it — if Leonie agrees, your date goes ahead.")
        XCTAssertEqual(CancelCopy.changeTime, "Change meet time")
        XCTAssertEqual(CancelCopy.talkFirst("Leonie"), "Talk to Leonie first — if you both agree, it won't count for either of you.")
        XCTAssertEqual(CancelCopy.message("Leonie"), "Message Leonie")
        XCTAssertEqual(CancelCopy.counts, "Counts as one of your last 5 dates, not confirmed.")
        XCTAssertEqual(CancelCopy.noteLabel("Leonie"), "Tell Leonie why")
        XCTAssertEqual(CancelCopy.noteHelper("Leonie"), "Required, at least 20 characters. Leonie sees this message with your cancellation.")
        XCTAssertEqual(CancelCopy.notePlaceholder("Leonie"), "Explain why and say sorry to Leonie…")
        XCTAssertEqual(CancelCopy.counter(12), "12/300")
        XCTAssertEqual(CancelCopy.keep, "Keep my date")
        XCTAssertEqual(CancelCopy.confirm, "Cancel my date")
        XCTAssertEqual(CancelCopy.warning("Leonie"),
                       "This can't be undone — your date is off and you and Leonie won't see each other in Search again.")
        XCTAssertEqual(CancelCopy.cancelFailed, "Couldn't cancel the date. Check your connection and try again.")
    }

    func testThePartsAreInTheReferencesOrder() {
        let f = anchors(sheet(ui(chatOpen: true, note: note)))
        let order = [FitAnchorID.cancelPortrait, FitAnchorID.cancelHeadline, "\(FitAnchorID.cancelReason)-0",
                     FitAnchorID.cancelSolution, FitAnchorID.cancelCounts, FitAnchorID.cancelNote,
                     FitAnchorID.cancelNoteCount, FitAnchorID.cancelKeep, FitAnchorID.cancelConfirm,
                     FitAnchorID.cancelWarning].map { f[$0]?.minY ?? -1 }
        XCTAssertFalse(order.contains(-1))
        XCTAssertEqual(order, order.sorted())
        XCTAssertEqual(f[FitAnchorID.cancelPortrait]?.height ?? 0, 244, accuracy: 0.5)
        XCTAssertNil(f["\(FitAnchorID.cancelReason)-3"])
    }

    func testTheTileAndItsLineShowWhileATimeChangeIsPossible() {
        let f = anchors(sheet(ui()))
        XCTAssertNotNil(f[FitAnchorID.cancelTileTime])
        XCTAssertNotNil(f[FitAnchorID.cancelSolutionBody])
        XCTAssertNil(f[FitAnchorID.cancelMessage])
    }

    func testMessageShowsOnlyWhileTheChatIsOpenAndTheBoxIsGoneWithNeither() {
        let open = anchors(sheet(ui(chatOpen: true, now: chatNow, timeChange: false)))
        XCTAssertNotNil(open[FitAnchorID.cancelMessage])
        XCTAssertNil(open[FitAnchorID.cancelTileTime])
        XCTAssertNil(open[FitAnchorID.cancelSolutionBody])
        let neither = anchors(sheet(ui(timeChange: false)))
        XCTAssertNil(neither[FitAnchorID.cancelSolution])
        XCTAssertNotNil(neither[FitAnchorID.cancelKeep])
    }

    func testBothTilesShowTogetherWhenBothApply() {
        let f = anchors(sheet(ui(chatOpen: true, now: chatNow)))
        XCTAssertNotNil(f[FitAnchorID.cancelTileTime])
        XCTAssertNotNil(f[FitAnchorID.cancelMessage])
        XCTAssertLessThan(f[FitAnchorID.cancelTileTime]!.maxY, f[FitAnchorID.cancelMessage]!.minY)
    }

    func testEDrawsItsBoxBetweenTheMessageAndTheChoices() {
        let f = anchors(sheet(ui(note: note, failed: true)))
        let box = f[FitAnchorID.endError]!
        XCTAssertGreaterThanOrEqual(box.minY, f[FitAnchorID.cancelNoteCount]!.maxY)
        XCTAssertLessThanOrEqual(box.maxY, f[FitAnchorID.cancelKeep]!.minY)
        XCTAssertNil(anchors(sheet(ui(note: note)))[FitAnchorID.endError])
    }

    func testTheKeepButtonIs54TallAndEveryFrameBuilds() {
        XCTAssertGreaterThanOrEqual(anchors(sheet(ui()))[FitAnchorID.cancelKeep]?.height ?? 0, 54)
        for state in [ui(), ui(note: note), ui(chatOpen: true, now: chatNow), ui(note: note, failed: true),
                      ui(note: note, cancelling: true)] {
            layoutHost(sheet(state))
        }
    }

    func testTheMessageHelpersAreCombinedWithTheCountersState() {
        XCTAssertEqual(cancelNoteAccessibilityLabel(name: "Leonie", count: 12), "Tell Leonie why, 12 of 300 characters")
    }

    private var chatNow: Date { meet.addingTimeInterval(-80 * 60) }

    // MARK: A: the link

    private func dateUi(checkedIn: Bool) -> DateUi {
        DateUi(date: date(checkedIn: checkedIn), now: early, loading: false)
    }

    func testAIsTheLastItemOfTheScrollBelowTheAboutCards() {
        let f = anchors(DateScreen(ui: dateUi(checkedIn: false), zone: berlin), height: 844)
        let link = f["date:cancel"]
        XCTAssertNotNil(link)
        XCTAssertGreaterThanOrEqual(link?.minY ?? 0, f["date:works"]?.maxY ?? .infinity)
    }

    func testAIsGoneAfterThisUsersCheckIn() {
        let f = anchors(DateScreen(ui: dateUi(checkedIn: true), zone: berlin), height: 844)
        XCTAssertNil(f["date:cancel"])
    }

    // MARK: F, G and H

    private func outcome(byYou: Bool, here: Bool = false, message: String? = nil) -> EndedOutcome {
        EndedOutcome(dateId: "d1", name: "Leonie", endedByYou: byYou, reason: .cancelled, cancelMessage: message, youWereHere: here)
    }

    func testFReadsTheTicketsCopyWithThreeRowsAndTheSearchCta() {
        XCTAssertEqual(CancelCopy.fTitleLead + CancelCopy.fTitleItalic, "Date cancelled")
        XCTAssertEqual(CancelCopy.fBody("Leonie"), "We've let Leonie know and shown Leonie your message.")
        XCTAssertEqual(plain(CancelCopy.rowNotConfirmed), "Counts as 1 of your last 5 dates, not confirmed.")
        XCTAssertEqual(plain(CancelCopy.rowNeverAgain("Leonie")), "You and Leonie won't see each other in Search again.")
        XCTAssertEqual(plain(CancelCopy.rowSearchOpen), "Search is open again.")
        XCTAssertEqual(CancelCopy.cta, "Find your next date")
        let f = anchors(CancelledByYouScreen(outcome: outcome(byYou: true)), height: 844)
        XCTAssertNotNil(f[FitAnchorID.proofRow(2)])
        XCTAssertNil(f[FitAnchorID.proofRow(3)])
        XCTAssertNil(f[FitAnchorID.proofQuote])
        XCTAssertNotNil(f[FitAnchorID.proofCta])
    }

    func testGAndHReadTheTicketsCopyAndTheQuoteOnlyWhenThereIsAMessage() {
        XCTAssertEqual(CancelCopy.gTitleLead("Leonie") + CancelCopy.gTitleItalic, "Leonie had to cancel")
        XCTAssertEqual(CancelCopy.gBody, "You made room in your day and were ready to show up.")
        XCTAssertEqual(CancelCopy.hBody, "You were already at the meeting point.")
        XCTAssertEqual(CancelCopy.quoteLabel("Leonie"), "Leonie's message")
        XCTAssertEqual(CancelCopy.quote("Sorry"), "“Sorry”")
        XCTAssertEqual(plain(CancelCopy.rowDoesntCount), "This date doesn't count for you.")
        XCTAssertEqual(plain(CancelCopy.rowConfirmed), "Your I'm here stays — this date counts as confirmed for you.")
        let with = anchors(PartnerCancelledScreen(outcome: outcome(byYou: false, message: note)), height: 844)
        XCTAssertNotNil(with[FitAnchorID.proofQuote])
        XCTAssertLessThan(with[FitAnchorID.proofHero]!.maxY, with[FitAnchorID.proofQuote]!.minY)
        XCTAssertLessThan(with[FitAnchorID.proofQuote]!.maxY, with[FitAnchorID.proofRow(0)]!.minY)
        let without = anchors(PartnerCancelledScreen(outcome: outcome(byYou: false)), height: 844)
        XCTAssertNil(without[FitAnchorID.proofQuote])
        XCTAssertNotNil(anchors(PartnerCancelledScreen(outcome: outcome(byYou: false, here: true, message: note)),
                                height: 844)[FitAnchorID.proofRow(2)])
    }

    func testTheChatsOwnGAndHAreUnchangedOneRowAndFindYourNextDate() {
        let chat = EndedOutcome(dateId: "d1", name: "Leonie", endedByYou: false, reason: .chat)
        XCTAssertFalse(cancelledOnYou(chat))
        let f = anchors(DateEndedScreen(outcome: chat, photoURL: nil), height: 844)
        XCTAssertNotNil(f["outcome:row:0"])
        XCTAssertNil(f["outcome:row:1"])
        XCTAssertEqual(ChatCopy.findNext, "Find your next date")
    }

    // MARK: the host

    func testNothingDrawsWhileTheSheetIsClosed() {
        XCTAssertFalse(CancelUi().open)
        // Not `layoutHost`, which asserts a height: a closed sheet must take none.
        let host = UIHostingController(rootView: CancelDateSheetHost(ui: CancelUi(), zone: berlin))
        host.view.frame = CGRect(x: 0, y: 0, width: 375, height: 667)
        host.view.layoutIfNeeded()
        XCTAssertEqual(host.sizeThatFits(in: CGSize(width: 375, height: 667)).height, 0)
    }
}
