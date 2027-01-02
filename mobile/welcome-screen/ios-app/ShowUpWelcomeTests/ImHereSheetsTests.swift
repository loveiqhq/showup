// ImHereSheetsTests.swift
// ShowUp · I'm here's sheets, D to Q (SHOWUP-211): the ticket's copy exactly, each sheet's buttons in order with the
// verb each runs, and each laid out in a 390 x 844 window -- the real code at 196 in its 230 x 235 card, the pending
// square the same size, the eyebrow and the link only where the ticket has them, every touch area 44. Android's
// `ImHereScreensTest.kt`, its sheet cases.

import SwiftUI
import XCTest
@testable import ShowUpWelcome

@MainActor
final class ImHereSheetsTests: XCTestCase {
    /// The other person's name. Not `name`: that is `XCTestCase.name`, which a stored property cannot override.
    private let leonie = "Leonie"

    private func sheet(_ ui: ImHereUi, question: String? = "What was the best part of your week so far?") -> ImHereShot {
        imHereShot(ImHereSheetHost(ui: ui, name: leonie, place: "Cafe Krone", question: question,
                                   actions: ImHereActions()), settle: 0.5)
    }

    private func ui(_ popup: ImHerePopup, code: QrCode = .ready(imHereTestToken), partnerHere: Bool = false,
                    busy: Bool = false) -> ImHereUi {
        var ui = ImHereUi()
        ui.popup = popup
        ui.code = code
        ui.partnerHere = partnerHere
        ui.busy = busy
        return ui
    }

    // MARK: D

    func testDChecksNamingThePlaceAndCancelCloses() {
        XCTAssertEqual(ImHereCopy.locatingTitle, "Checking your location…")
        XCTAssertEqual(ImHereCopy.placed(ImHereCopy.locatingBody, "Cafe Krone"),
                       "Stay at your meeting point, Cafe Krone. This takes a few seconds.")
        XCTAssertEqual(imHereLocatingButtons(), [imHereSpec(.secondary, "Cancel", .close)])
        let shot = sheet(ui(.locating))
        XCTAssertTrue(shot.has(FitAnchorID.imHereCircle))
        XCTAssertTrue(shot.has(FitAnchorID.imHereSecondary))
        XCTAssertFalse(shot.has(FitAnchorID.imHerePrimary))
        assertImHereTouchFloor(shot, "D")
    }

    // MARK: E · F · G

    func testENoFixTryAgainShowYourCodeInsteadAndNotNowInThatOrder() {
        XCTAssertEqual(ImHereCopy.noFixTitle, "We couldn’t find your location")
        XCTAssertEqual(ImHereCopy.noFixBody, "Check your signal, then try again.")
        XCTAssertEqual(imHereErrorButtons(.noFix, name: leonie, partnerHere: false), [
            imHereSpec(.primary, "Try again", .retry),
            imHereSpec(.secondary, "Show your code instead", .alternative, icon: .users),
            imHereSpec(.quiet, "Not now", .close),
        ])
        let shot = sheet(ui(.noFix))
        XCTAssertTrue(shot.has(FitAnchorID.imHerePrimary))
        XCTAssertTrue(shot.has(FitAnchorID.imHereSecondary))
        XCTAssertTrue(shot.has(FitAnchorID.imHereQuiet))
        assertImHereTouchFloor(shot, "E")
    }

    func testGTooFarNamesThePlaceNoDistanceAndOnceLeonieIsHereItsSecondButtonScansHerCode() {
        XCTAssertEqual(ImHereCopy.tooFarTitle, "You’re too far away from the meeting point")
        let body = ImHereCopy.placed(ImHereCopy.tooFarBody, "Cafe Krone")
        XCTAssertEqual(body, "Move closer to Cafe Krone and try again.")
        XCTAssertFalse(regexFinds("[0-9]|\\bm\\b|\\bkm\\b|metre", in: ImHereCopy.tooFarTitle + " " + body),
                       "no distance on G")
        XCTAssertEqual(imHereErrorButtons(.far, name: leonie, partnerHere: false)[1],
                       imHereSpec(.secondary, "Show your code instead", .alternative, icon: .users))
        XCTAssertEqual(imHereErrorButtons(.far, name: leonie, partnerHere: true), [
            imHereSpec(.primary, "Try again", .retry),
            imHereSpec(.secondary, "Scan Leonie’s code", .alternative, icon: .camera),
            imHereSpec(.quiet, "Not now", .close),
        ])
        assertImHereTouchFloor(sheet(ui(.tooFar, partnerHere: true)), "G")
    }

    func testFNotSavedTryAgainAndNotNowOnly() {
        XCTAssertEqual(ImHereCopy.notSavedTitle, "Couldn’t save your I’m here")
        XCTAssertEqual(ImHereCopy.notSavedBody, "Check your connection and try again.")
        XCTAssertEqual(imHereErrorButtons(.save, name: leonie, partnerHere: true), [
            imHereSpec(.primary, "Try again", .retry),
            imHereSpec(.quiet, "Not now", .close),
        ])
        XCTAssertFalse(sheet(ui(.notSaved)).has(FitAnchorID.imHereSecondary), "F has no secondary")
    }

    // MARK: H · I · L

    func testHConfirmedYoureHereTheRealCodeDoneAndTheLinkToJ() throws {
        XCTAssertEqual(ImHereCopy.confirmed.uppercased(), "CONFIRMED")
        XCTAssertEqual(ImHereCopy.qrFirstTitle, "You’re here")
        XCTAssertEqual(ImHereCopy.qrNote, "Only works for this date, tonight.")
        XCTAssertEqual(imHereQrButtons(.confirmed, name: leonie), [
            imHereSpec(.primary, "Done", .close),
            imHereSpec(.quiet, "Confirm Leonie is here instead", .partnerGuard),
        ])
        let shot = sheet(ui(.qrFirst))
        XCTAssertTrue(shot.has(FitAnchorID.imHereConfirmed))
        let code = try XCTUnwrap(shot.frames[FitAnchorID.imHereCode], "the real code is drawn")
        XCTAssertEqual(code.width, 196, accuracy: 0.5)
        XCTAssertEqual(code.height, 196, accuracy: 0.5)
        let card = try XCTUnwrap(shot.frames[FitAnchorID.imHereCodeCard])
        XCTAssertEqual(card.width, 230, accuracy: 0.5, "16 + 1 border each side")
        XCTAssertEqual(card.height, 235, accuracy: 0.5, "and the inline code's 5 of descent under it")
        XCTAssertFalse(shot.has(FitAnchorID.imHereCodePending))
        assertImHereTouchFloor(shot, "H")
    }

    func testINotConfirmedNoEyebrowNoLink() {
        XCTAssertEqual(ImHereCopy.named(ImHereCopy.qrFallbackTitle, leonie), "Show Leonie your code")
        XCTAssertEqual(imHereQrButtons(.fallback, name: leonie), [imHereSpec(.primary, "Done", .close)])
        let shot = sheet(ui(.qrFallback))
        XCTAssertFalse(shot.has(FitAnchorID.imHereConfirmed))
        XCTAssertFalse(shot.has(FitAnchorID.imHereQuiet))
    }

    func testShowMyCodeAfterTheWindowIsIsTitleItsOwnBodyNoEyebrowNoLink() {
        XCTAssertEqual(ImHereCopy.named(ImHereCopy.qrClosedBody, leonie),
                       "The I’m here window has closed, but a scan still works. When Leonie scans this, you’re both confirmed.")
        XCTAssertEqual(imHereSheetLabel(.qrClosed, name: leonie), "Show Leonie your code")
        XCTAssertEqual(imHereQrButtons(.closed, name: leonie), [imHereSpec(.primary, "Done", .close)])
        let shot = sheet(ui(.qrClosed))
        XCTAssertTrue(shot.has(FitAnchorID.imHereCode))
        XCTAssertFalse(shot.has(FitAnchorID.imHereConfirmed))
        XCTAssertFalse(shot.has(FitAnchorID.imHereQuiet))
    }

    func testLFromTheBarNoEyebrowTheLinkToJ() {
        XCTAssertEqual(imHereHeadline(ImHereCopy.qrArrivedTitle, name: leonie).map { $0.0 }, ["Let Leonie ", "scan your code"])
        XCTAssertEqual(imHereHeadline(ImHereCopy.qrArrivedTitle, name: leonie).map { $0.1 }, [false, true])
        XCTAssertEqual(imHereQrButtons(.arrived, name: leonie).map(\.verb), [.close, .partnerGuard])
        let shot = sheet(ui(.qrArrived))
        XCTAssertFalse(shot.has(FitAnchorID.imHereConfirmed))
        XCTAssertTrue(shot.has(FitAnchorID.imHereQuiet))
    }

    func testACodeOnItsWayOrFailedHoldsItsPlaceWithNoWordsTheSameSizeAsTheCode() throws {
        let ready = try XCTUnwrap(sheet(ui(.qrFallback)).frames[FitAnchorID.imHereCodeCard])
        for code in [QrCode.loading, QrCode.failed] {
            let shot = sheet(ui(.qrFallback, code: code))
            XCTAssertFalse(shot.has(FitAnchorID.imHereCode), "\(code)")
            let pending = try XCTUnwrap(shot.frames[FitAnchorID.imHereCodePending], "\(code)")
            XCTAssertEqual(pending.width, 196, accuracy: 0.5)
            XCTAssertEqual(pending.height, 196, accuracy: 0.5)
            let card = try XCTUnwrap(shot.frames[FitAnchorID.imHereCodeCard])
            XCTAssertEqual(card.size.width, ready.size.width, accuracy: 0.5)
            XCTAssertEqual(card.size.height, ready.size.height, accuracy: 0.5)
        }
    }

    func testTheCodeIsDrawnOncePerTokenAndSizeNotOnEveryRedraw() {
        // The host redraws every second while H, I or L is up (the 6b review's M2).
        let images = ImHereCodeImages()
        let first = images.image(imHereTestToken, scale: 3)
        XCTAssertNotNil(first)
        XCTAssertTrue(images.image(imHereTestToken, scale: 3) === first, "the same picture, not drawn again")
        XCTAssertEqual(images.draws, 1)
        _ = images.image(imHereTestToken, scale: 2)
        XCTAssertEqual(images.draws, 2, "another size draws again")
        _ = images.image(sampleToken(5), scale: 2)
        XCTAssertEqual(images.draws, 3, "another token draws again")
    }

    // MARK: J

    func testJNotYetFirstYesSecondBothInertWhileTheConfirmIsOnItsWay() {
        XCTAssertEqual(ImHereCopy.named(ImHereCopy.guardTitle, leonie), "Confirm Leonie is here?")
        XCTAssertEqual(ImHereCopy.named(ImHereCopy.guardBody, leonie), "This confirms Leonie came. It can’t be undone.")
        XCTAssertEqual(imHereGuardButtons(name: leonie), [
            imHereSpec(.secondary, "Not yet", .notYet, muted: true),
            imHereSpec(.primary, "Yes, Leonie is here", .confirmPartner),
        ])
        assertImHereTouchFloor(sheet(ui(.partnerGuard)), "J")
        // On its way: neither takes a tap (Yes waits at .6, Not yet inert); before, both do.
        XCTAssertEqual(imHereGuardButtons(name: leonie).map { imHereButtonTakesTap($0, busy: true) }, [false, false])
        XCTAssertEqual(imHereGuardButtons(name: leonie).map { imHereButtonTakesTap($0, busy: false) }, [true, true])
        let busy = sheet(ui(.partnerGuard, busy: true))
        XCTAssertTrue(busy.has(FitAnchorID.imHerePrimary), "Yes stays, waiting")
        XCTAssertTrue(busy.has(FitAnchorID.imHereSecondary))
    }

    // MARK: Q

    func testQBothHereTheIceBreakerCardAndLetsGo() {
        XCTAssertEqual(imHereHeadline(ImHereCopy.bothTitle, name: leonie).map { $0.0 }, ["You’re ", "both here"])
        XCTAssertEqual(ImHereCopy.named(ImHereCopy.bothBody, leonie), "Enjoy your date with Leonie.")
        XCTAssertEqual(ImHereCopy.iceBreaker.uppercased(), "YOUR ICE BREAKER")
        XCTAssertEqual(ImHereCopy.named(ImHereCopy.iceBreakerOther, leonie), "Leonie gets a different one.")
        XCTAssertEqual(imHereBothButtons(), [imHereSpec(.primary, "Let’s go", .close)])
        let shot = sheet(ui(.bothHere))
        XCTAssertTrue(shot.has(FitAnchorID.imHereIceBreaker))
        assertImHereTouchFloor(shot, "Q")
    }

    func testQWithNoListDrawsNoCard() {
        let shot = sheet(ui(.bothHere), question: nil)
        XCTAssertFalse(shot.has(FitAnchorID.imHereIceBreaker))
        XCTAssertTrue(shot.has(FitAnchorID.imHerePrimary))
    }

    // MARK: the shell, the labels, the verbs

    func testEverySheetIsOneShellTheScannerIsNoneOfThemAndEachIsNamedByItsHeadline() {
        XCTAssertEqual(imHereSheetPopups.count, 10)
        XCTAssertTrue(imHereSheetPopups.contains(.approx))
        XCTAssertEqual(imHereSheetLabel(.approx, name: leonie), "Precise location is off")
        XCTAssertTrue(imHereSheetPopups.isDisjoint(with: imHereScannerPopups))
        XCTAssertEqual(imHereScannerPopups, [.scanner, .scanFailed])
        XCTAssertEqual(imHereSheetLabel(.qrArrived, name: leonie), "Let Leonie scan your code")
        XCTAssertEqual(imHereSheetLabel(.partnerGuard, name: leonie), "Confirm Leonie is here?")
        XCTAssertEqual(imHereSheetLabel(.scanFailed, name: leonie), "Scan Leonie’s code")
        XCTAssertFalse(sheet(ui(.scanner)).has(FitAnchorID.imHereSheet), "the scanner is not a sheet")
    }

    func testEachVerbRunsItsOwnClosure() {
        final class Calls { var all: [String] = [] }
        let calls = Calls()
        let actions = ImHereActions(onClose: { calls.all.append("close") }, onRetry: { calls.all.append("retry") },
                                    onAlternative: { calls.all.append("alternative") },
                                    onPartnerGuard: { calls.all.append("guard") },
                                    onNotYet: { calls.all.append("notYet") },
                                    onConfirmPartner: { calls.all.append("confirm") })
        for verb in [ImHereVerb.close, .retry, .alternative, .partnerGuard, .notYet, .confirmPartner] { actions.run(verb) }
        XCTAssertEqual(calls.all, ["close", "retry", "alternative", "guard", "notYet", "confirm"])
    }

    func testNoButtonOrSpokenLabelSaysCheckIn() {
        let specs = imHereLocatingButtons() + imHereErrorButtons(.noFix, name: leonie, partnerHere: true)
            + imHereErrorButtons(.far, name: leonie, partnerHere: false) + imHereQrButtons(.confirmed, name: leonie)
            + imHereGuardButtons(name: leonie) + imHereBothButtons()
        for text in specs.map(\.label) + [imHereCodeLabel] + imHereSheetPopups.map({ imHereSheetLabel($0, name: leonie) }) {
            XCTAssertFalse(regexFinds("(?i)\\bcheck(ed)?[- ]?in\\b", in: text), text)
            XCTAssertFalse(text.contains("'"), "straight apostrophe in: \(text)")
        }
    }

    // MARK: the Report entry

    func testTapImHereFirstInsideTheWindowAndOutsideIt() {
        XCTAssertEqual(ImHereCopy.firstTitle, "Tap I’m here first.")
        XCTAssertEqual(ImHereCopy.firstBody, "So we know you made it to the meeting point.")
        XCTAssertEqual(ImHereCopy.firstBodyClosedText("18:50"), "I’m here opens at 18:50.")
        let inside = imHereShot(ImHereFirstSheet(window: .open, opens: "18:50", onImHere: {}, onNotNow: {}), settle: 0.5)
        XCTAssertTrue(inside.has(FitAnchorID.imHerePrimary))
        XCTAssertTrue(inside.has(FitAnchorID.imHereSecondary))
        let outside = imHereShot(ImHereFirstSheet(window: .before, opens: "18:50", onImHere: {}, onNotNow: {}), settle: 0.5)
        XCTAssertFalse(outside.has(FitAnchorID.imHerePrimary), "no I'm here outside the window")
        XCTAssertTrue(outside.has(FitAnchorID.imHereSecondary))
        XCTAssertTrue(outside.has(FitAnchorID.imHereBody), "before the window the opens-at line shows")
        let late = imHereShot(ImHereFirstSheet(window: .closed, opens: "18:50", onImHere: {}, onNotNow: {}), settle: 0.5)
        XCTAssertFalse(late.has(FitAnchorID.imHerePrimary), "no I'm here after meet + 30")
        XCTAssertFalse(late.has(FitAnchorID.imHereBody), "no opens-at line after meet + 30: it never opens again")
        XCTAssertTrue(late.has(FitAnchorID.imHereSecondary))
    }
}
