// ImHereAddendumTests.swift
// ShowUp · Date 03 addendum 1 (SHOWUP-216): precise location first, the 100 m accuracy rule, frame A's sheet, the
// "{name} is here" card after meet + 30, and the addendum's own strings. Android's `ImHereAddendumTest.kt`, case for
// case. The Info.plist strings and the location step's fourth row are read by `audit/verify-profile.py`.

import SwiftUI
import XCTest
@testable import ShowUpWelcome

// MARK: - the tap: precise first, then accuracy

@MainActor
final class ImHereAddendumModelTests: ImHereModelHarness {

    // MARK: A · precise location is off

    func testApproximateLocationIsAskedFirstOnEveryEntryNoFixIsReadAndNothingIsSent() async {
        precise.approximate = true
        for entry in ImHereEntry.allCases {
            let m = ready()
            XCTAssertTrue(m.tap(entry), entry.wire)
            XCTAssertEqual(m.ui.popup, .approx, entry.wire)
            XCTAssertEqual(m.ui.state, ImHereState.none, entry.wire)
        }
        let read = await reads()
        let sent = await taps()
        XCTAssertEqual(read, 0, "no fix was read")
        XCTAssertEqual(sent, [], "no server call")
        XCTAssertEqual(precise.asked, ImHereEntry.allCases.count)
    }

    func testApproximateReportsArrivalCheckFailedWithTheApproximateReason() {
        precise.approximate = true
        let m = ready()
        m.tap(.dateScreen)
        XCTAssertEqual(lines, [submittedLine(), failedLine(.approximate)])
        XCTAssertEqual(ImHereFailReason.approximate.wire, "approximate")
    }

    func testPreciseLocationGoesThroughToTheFixAsBefore() async {
        precise.approximate = false
        let m = ready()
        m.tap(.dateScreen)
        await eventually("H") { m.ui.popup == .qrFirst }
        let sent = await taps()
        XCTAssertEqual(sent.count, 1)
        XCTAssertEqual(precise.asked, 1)
    }

    func testTryAgainIsNotAThingOnAAndNotNowClosesWithoutAnyRead() async {
        precise.approximate = true
        let m = ready()
        m.tap(.dateScreen)
        m.retry()
        XCTAssertEqual(m.ui.popup, .approx, "A has Open settings, not Try again")
        m.close()
        XCTAssertNil(m.ui.popup)
        let read = await reads()
        XCTAssertEqual(read, 0)
    }

    func testOpenSettingsClosesTheSheetOpensSettingsOnceAndNeverRetries() async {
        precise.approximate = true
        let m = ready()
        m.tap(.dateScreen)
        m.openSettings()
        XCTAssertNil(m.ui.popup)
        XCTAssertEqual(settingsOpened, 1)
        // Back in the app nothing happens by itself: the person taps I'm here again.
        let read = await reads()
        XCTAssertEqual(read, 0)
        XCTAssertEqual(precise.asked, 1)
        precise.approximate = false
        m.tap(.dateScreen)
        await eventually("H") { m.ui.popup == .qrFirst }
        XCTAssertEqual(precise.asked, 2)
    }

    func testOpenSettingsDoesNothingOnAnySheetButA() {
        let m = ready()
        m.openSettings()
        XCTAssertEqual(settingsOpened, 0)
    }

    func testAsSecondButtonIsTheCodeOrTheScannerOnceTheOtherPersonIsHere() {
        precise.approximate = true
        let m = ready()
        m.tap(.dateScreen)
        m.alternative()
        XCTAssertEqual(m.ui.popup, .qrFallback)

        let partner = ready(imHereBlock(partnerHere: true))
        partner.tap(.coordinateCard)
        XCTAssertEqual(partner.ui.popup, .approx)
        partner.alternative()
        XCTAssertEqual(partner.ui.popup, .scanner)
    }

    // MARK: accuracy (A3)

    func testTheLimitIsOneHundredMetres() {
        XCTAssertEqual(accuracyLimitMetres, 100)
    }

    func testAccuracyEdges() {
        XCTAssertTrue(accuracyAllowed(99.9))
        XCTAssertTrue(accuracyAllowed(100))
        XCTAssertFalse(accuracyAllowed(100.1))
        XCTAssertTrue(accuracyAllowed(nil), "none reported is allowed")
        XCTAssertTrue(accuracyAllowed(0))
    }

    private func fix(_ accuracy: Double?) -> @Sendable () async -> LocationFix? {
        { LocationFix(latitude: 52.5186, longitude: 13.3761, accuracyM: accuracy) }
    }

    func testAFixAtOrUnderTheLimitIsSentAndOneWorseIsEWithNoServerCall() async {
        for accuracy in [99.9, 100, nil] as [Double?] {
            await reader.setAnswer(fix(accuracy))
            let before = await taps().count
            let m = ready()
            m.tap(.dateScreen)
            await eventually("H for \(String(describing: accuracy))") { m.ui.popup == .qrFirst }
            let after = await taps().count
            XCTAssertEqual(after, before + 1, "\(String(describing: accuracy)) is sent")
        }

        await reader.setAnswer(fix(100.1))
        let sentBefore = await taps().count
        let m = ready()
        m.tap(.dateScreen)
        await eventually("E") { m.ui.popup == .noFix }
        let sentAfter = await taps().count
        XCTAssertEqual(sentAfter, sentBefore, "100.1 m never reaches the server")
        XCTAssertEqual(m.ui.state, ImHereState.none)
        XCTAssertEqual(Array(lines.suffix(2)), [submittedLine(), failedLine(.noFix)])
    }

    func testTheServersInaccurateIsTheSameEWithTheNoFixReason() async {
        await store.queueTaps([.refused(.inaccurate)])
        let m = ready()
        m.tap(.dateScreen)
        await eventually("E") { m.ui.popup == .noFix }
        XCTAssertEqual(m.ui.state, ImHereState.none)
        XCTAssertEqual(lines, [submittedLine(), failedLine(.noFix)])
    }

    func testInaccurateIsAWireCodeOfTheRefusalAndNothingElseIsNew() {
        XCTAssertEqual(ImHereRefusal.fromWire("inaccurate"), .inaccurate)
        XCTAssertEqual(ImHereRefusal.inaccurate.wire, "inaccurate")
        XCTAssertEqual(ImHereRefusal.fromWire("surprise"), .unknown)
    }
}

// MARK: - the sheet, the card's rule, the copy

@MainActor
final class ImHereAddendumRulesTests: XCTestCase {
    private let leonie = "Leonie"

    func testHereClosedFlipsAtMeetPlusThirtyOnTheScreensClock() {
        let date = imHereDate()
        let closes = date.imHere.closesAt
        XCTAssertEqual(closes, imHereMeet.addingTimeInterval(30 * 60))
        XCTAssertFalse(hereClosed(date: date, now: imHereMeet.addingTimeInterval(-3_600)))
        XCTAssertFalse(hereClosed(date: date, now: imHereMeet))
        XCTAssertFalse(hereClosed(date: date, now: closes.addingTimeInterval(-1)))
        XCTAssertFalse(hereClosed(date: date, now: closes))
        XCTAssertTrue(hereClosed(date: date, now: closes.addingTimeInterval(1)))
        XCTAssertTrue(hereClosed(date: date, now: closes.addingTimeInterval(3_600)))
    }

    func testHereClosedFollowsTheServersLatestClosesAtNotTheMeetTime() {
        var block = imHereBlock()
        block.closesAt = imHereMeet.addingTimeInterval(45 * 60)
        let date = imHereDate(imHere: block)
        XCTAssertFalse(hereClosed(date: date, now: imHereMeet.addingTimeInterval(31 * 60)))
        XCTAssertFalse(hereClosed(date: date, now: imHereMeet.addingTimeInterval(45 * 60)))
        XCTAssertTrue(hereClosed(date: date, now: imHereMeet.addingTimeInterval(45 * 60 + 1)))
    }

    func testASheetsButtonsOpenSettingsFirstInPlaceOfTryAgainThenTheAlternativeThenNotNow() {
        XCTAssertEqual(imHereErrorButtons(.approx, name: leonie, partnerHere: false), [
            imHereSpec(.primary, "Open settings", .openSettings),
            imHereSpec(.secondary, "Show your code instead", .alternative, icon: .users),
            imHereSpec(.quiet, "Not now", .close),
        ])
        XCTAssertEqual(imHereErrorButtons(.approx, name: leonie, partnerHere: true), [
            imHereSpec(.primary, "Open settings", .openSettings),
            imHereSpec(.secondary, "Scan Leonie’s code", .alternative, icon: .camera),
            imHereSpec(.quiet, "Not now", .close),
        ])
        // The other sheets are as they were.
        XCTAssertEqual(imHereErrorButtons(.noFix, name: leonie, partnerHere: false).first,
                       imHereSpec(.primary, "Try again", .retry))
    }

    func testTheVerbRunsTheOpenSettingsClosure() {
        var opened = 0
        ImHereActions(onOpenSettings: { opened += 1 }).run(.openSettings)
        XCTAssertEqual(opened, 1)
    }

    func testASheetIsASheetNamedByItsTitle() {
        XCTAssertTrue(imHereSheetPopups.contains(.approx))
        XCTAssertTrue(imHereBlurs(.approx))
        XCTAssertFalse(imHereCovers(.approx))
        XCTAssertEqual(imHereSheetLabel(.approx, name: leonie), "Precise location is off")
    }

    func testTheSheetDrawsItsTitleTheBodyNamingThePlaceAndThreeButtons() {
        let shot = imHereShot(ImHereSheetHost(ui: approxUi(partnerHere: false), name: leonie, place: "Cafe Krone",
                                              question: nil, actions: ImHereActions()), settle: 0.5)
        XCTAssertTrue(shot.has(FitAnchorID.imHerePrimary))
        XCTAssertTrue(shot.has(FitAnchorID.imHereSecondary))
        XCTAssertTrue(shot.has(FitAnchorID.imHereQuiet))
        assertImHereTouchFloor(shot, "A")
    }

    private func approxUi(partnerHere: Bool) -> ImHereUi {
        var ui = ImHereUi()
        ui.popup = .approx
        ui.partnerHere = partnerHere
        return ui
    }

    // MARK: the strings, against Philipp's comment

    /// The addendum's backticked strings of the Approximate section, apostrophes typographic.
    private func addendumStrings() throws -> Set<String> {
        let text = try String(contentsOf: handoff("date/tickets/03-addendum-1-comment.md"), encoding: .utf8)
        let start = try XCTUnwrap(text.range(of: "**1 · Approximate location"))
        let rest = text[start.upperBound...]
        let end = try XCTUnwrap(rest.range(of: "**2 · Permission texts"))
        let section = String(rest[..<end.lowerBound])
        return Set(regexMatches("`([^`]+)`", in: section).map { $0.replacingOccurrences(of: "'", with: "’") })
    }

    func testTheAddendumsStringsAreTheCommentsCharacterForCharacter() throws {
        let strings = try addendumStrings()
        for own in ImHereCopy.addendum { XCTAssertTrue(strings.contains(own), "not in the comment: \(own)") }
        XCTAssertEqual(ImHereCopy.approxTitle, "Precise location is off")
        XCTAssertEqual(ImHereCopy.placed(ImHereCopy.approxBody, "Cafe Krone"),
                       "I’m here needs your precise location to check you’re at Cafe Krone. Turn it on for Show Up, or show your code instead.")
        XCTAssertEqual(ImHereCopy.openSettings, "Open settings")
        XCTAssertTrue(strings.contains("Open settings"))
        XCTAssertTrue(strings.contains(ImHereCopy.showCodeInstead))
        XCTAssertEqual(ImHereCopy.named(ImHereCopy.scanCode, leonie), "Scan Leonie’s code")
    }

    func testTheCardsClosedLineIsTheBarsAndTheAddendumsOwnWords() throws {
        XCTAssertEqual(ImHereCopy.named(ImHereCopy.barClosed, leonie),
                       "The I’m here window has closed. If Leonie is with you, scan Leonie’s code.")
        let text = try String(contentsOf: handoff("date/tickets/03-addendum-1-comment.md"), encoding: .utf8)
        XCTAssertTrue(text.contains("`The I'm here window has closed. If {name} is with you, scan {name}'s code.`"))
    }

    func testTheAddendumsStringsFollowTheCopyRules() {
        for s in ImHereCopy.addendum {
            XCTAssertFalse(s.contains("'"), "straight apostrophe in: \(s)")
            XCTAssertFalse(regexFinds("(?i)\\bcheck(ed)?[- ]?in\\b", in: s), "check-in wording in: \(s)")
            XCTAssertFalse(regexFinds("(?i)\\b(he|she|him|her|his|hers|they|them|their)\\b", in: s), "pronoun in: \(s)")
        }
        XCTAssertFalse(ImHereCopy.all.contains(ImHereCopy.approxTitle), "`all` is the ticket's copy section")
    }
}

// MARK: - the location step: four rows, no scroll (A6)

@MainActor
final class LocationFourthRowTests: ImHereFitCase {

    func testTheFourthRowIsTheAddendumsAndTheFirstThreeAreAsTheyWere() {
        XCTAssertEqual(LocationCopy.row1, "Set a search radius around your location")
        XCTAssertEqual(LocationCopy.row2, "We pick a fair halfway venue for you both")
        XCTAssertEqual(LocationCopy.row3, "Walking directions on the day")
        XCTAssertEqual(LocationCopy.row4, "Tap I’m here at the meeting point")
        XCTAssertEqual(LocationCopy.row4Sub, "Keep Precise on — you’ll need it to tap I’m here at your date.")
    }

    /// The ticket: 375 x 667 WITHOUT scrolling at the default type -- on every phone of the sweep, because the radar
    /// shrinks (the flexible element) before the scroll is ever drawn. At the largest type the scroll stays (as today).
    func testTheAskDoesNotScrollAtTheDefaultTypeOnAnyPhone() {
        for device in phones {
            let shot = layout(AnyView(ProfileLocationView(state: .ask)), on: device, type: .large)
            XCTAssertNil(shot.frames[LocationFitAnchor.scroll], "\(device.described): the ask scrolls")
            XCTAssertNotNil(shot.frames[LocationFitAnchor.rows], "\(device.described): the rows are drawn")
        }
    }

    func testTheRowsAndTheCtaAreInsideTheScreenOnTheEvidencePhones() {
        for device in phones where ImHereFit.isEvidencePhone(device) {
            let shot = layout(AnyView(ProfileLocationView(state: .ask)), on: device, type: .large)
            guard let rows = shot.frames[LocationFitAnchor.rows] else { return XCTFail("no rows on \(device.described)") }
            XCTAssertGreaterThanOrEqual(rows.minX, 0, device.described)
            XCTAssertLessThanOrEqual(rows.maxX, device.width + 0.5, device.described)
            XCTAssertLessThanOrEqual(rows.maxY, device.height - device.bottom + 0.5, device.described)
        }
    }

    func testTheRadarOnlyShrinksNeverTheTypeAtTheLargestSizeTheScrollIsStillThere() {
        let shot = layout(AnyView(ProfileLocationView(state: .ask)), on: fitDevices[0], type: .accessibility5)
        XCTAssertNotNil(shot.frames[LocationFitAnchor.scroll], "at AX5 on the smallest phone the scroll is the last resort")
    }

    /// Controller ruling: the radar gives way entirely before any gap shrinks; a 10 gap exists only after `noRadar`.
    func testTheLadderGivesTheRadarUpEntirelyBeforeAnyGapShrinks() {
        XCTAssertEqual(LocationFit.allCases.map(\.radar), [160, 120, 88, 56, 0, 0, 0])
        XCTAssertEqual(LocationFit.allCases.map(\.rowGap), [14, 14, 14, 14, 14, 10, 6])
        XCTAssertEqual(LocationFit.allCases.map(\.noteGap), [22, 22, 22, 22, 22, 22, 14])
        XCTAssertEqual(LocationFit.allCases.last, .tightestGap)
    }

    func testTheOtherTwoStatesAreUnchangedByTheRow() {
        for state in [LocationState.denied, .servicesOff] {
            let shot = layout(AnyView(ProfileLocationView(state: state)), on: fitDevices[7], type: .large)
            XCTAssertNil(shot.frames[LocationFitAnchor.rows], "\(state): no rows")
        }
    }
}
