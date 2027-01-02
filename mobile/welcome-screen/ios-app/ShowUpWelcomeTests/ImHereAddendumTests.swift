// ImHereAddendumTests.swift
// ShowUp · Date 03 addendum 1 (SHOWUP-216): precise location first, the 100 m accuracy rule, frame A's sheet, the
// "{name} is here" card after meet + 30, and the addendum's own strings. Android's `ImHereAddendumTest.kt`, case for
// case. The Info.plist strings and the location step's fourth row are read by `audit/verify-profile.py`.

import CoreLocation
import SwiftUI
import UIKit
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

    // MARK: A left with the Home gesture, Precise turned on, back in the app

    func testAStaleAClosesOnReturnOncePreciseIsOnWithNoRetryNoEventAndNothingSent() async {
        precise.approximate = true
        let m = ready()
        m.tap(.dateScreen)
        let before = lines
        precise.approximate = false
        m.foregrounded()
        XCTAssertNil(m.ui.popup)
        XCTAssertEqual(m.ui.state, ImHereState.none, "nothing stored")
        XCTAssertEqual(lines, before, "no event")
        XCTAssertEqual(settingsOpened, 0)
        let read = await reads()
        let sent = await taps()
        XCTAssertEqual(read, 0, "no retry")
        XCTAssertEqual(sent, [])
    }

    func testAStaysOnReturnWhileLocationIsStillApproximate() {
        precise.approximate = true
        let m = ready()
        m.tap(.dateScreen)
        m.foregrounded()
        XCTAssertEqual(m.ui.popup, .approx)
    }

    func testReturnLeavesEveryOtherSheetAsItIsAndDoesNotAskForPrecise() {
        precise.approximate = true
        let m = ready()
        m.tap(.dateScreen)
        m.alternative()
        XCTAssertEqual(m.ui.popup, .qrFallback)
        precise.approximate = false
        let asked = precise.asked
        m.foregrounded()
        XCTAssertEqual(m.ui.popup, .qrFallback)
        XCTAssertTrue(m.openScanner())
        m.foregrounded()
        XCTAssertEqual(m.ui.popup, .scanner)
        let idle = ready()
        idle.foregrounded()
        XCTAssertNil(idle.ui.popup)
        XCTAssertEqual(precise.asked, asked, "asked only while A is up")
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
        XCTAssertFalse(accuracyAllowed(-1))
        XCTAssertFalse(accuracyAllowed(.nan))
        XCTAssertFalse(accuracyAllowed(.infinity))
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

    // MARK: precise is off only while location is granted (Android's `approximateOf = coarse && !fine`)

    func testApproximateOnlyWhenLocationIsGrantedAndReduced() {
        for status in [CLAuthorizationStatus.authorizedWhenInUse, .authorizedAlways] {
            XCTAssertTrue(approximateOf(status: status, accuracy: .reducedAccuracy))
            XCTAssertFalse(approximateOf(status: status, accuracy: .fullAccuracy))
        }
        for status in [CLAuthorizationStatus.notDetermined, .denied, .restricted] {
            XCTAssertFalse(approximateOf(status: status, accuracy: .reducedAccuracy), "no grant is frame E, not A")
            XCTAssertFalse(approximateOf(status: status, accuracy: .fullAccuracy))
        }
    }

    // MARK: N after meet + 30: its scan goes at meet + 2 h, as the bar's does (18 Dec 2026)

    /// N with Leonie here and this person not, at `now`, the date's window long closed.
    private func closedCard(now: Date, onScan: @escaping () -> Void = {},
                            onOpenChat: @escaping () -> Void = {}) -> ImHereShot {
        let date = imHereDate(imHere: imHereBlock(partnerHere: true))
        return imHereShot(CoordinateModule(state: .available, date: date, now: now, zone: DateSamples.zone,
                                           onOpenChat: onOpenChat, arrival: date.imHere.partnerHereAt, youHere: false,
                                           onScan: onScan)
                            .padding(.horizontal, 16))
    }

    private var scanLabel: String { ImHereCopy.named(ImHereCopy.scanCode, leonie) }

    func testTheClosedCardHasNoScanFromMeetPlusTwoHoursAndKeepsItsLineAndOpenChat() {
        for now in [imHereMeet.addingTimeInterval(2 * 3_600), imHereMeet.addingTimeInterval(3 * 3_600)] {
            let shot = closedCard(now: now)
            XCTAssertFalse(shot.has(FitAnchorID.imHereCardScan), "no scan at \(now)")
            XCTAssertNil(shot.buttons[scanLabel])
            XCTAssertTrue(shot.has(FitAnchorID.imHereCardClosedLine), "the window line stays")
            XCTAssertTrue(shot.has(FitAnchorID.imHereCardOpen), "Open chat stays")
            XCTAssertFalse(shot.has(FitAnchorID.imHereCardTap))
        }
    }

    func testTheClosedCardStillHasItsScanOneSecondBeforeMeetPlusTwoHours() {
        let shot = closedCard(now: imHereMeet.addingTimeInterval(2 * 3_600 - 1))
        XCTAssertTrue(shot.has(FitAnchorID.imHereCardScan))
        XCTAssertNotNil(shot.buttons[scanLabel])
        XCTAssertTrue(shot.has(FitAnchorID.imHereCardClosedLine))
        XCTAssertTrue(shot.has(FitAnchorID.imHereCardOpen))
    }

    func testTheClosedCardsScanAndOpenChatCallTheirOwnActionOnceEach() throws {
        var scans = 0
        var opens = 0
        let shot = closedCard(now: imHereMeet.addingTimeInterval(34 * 60), onScan: { scans += 1 },
                              onOpenChat: { opens += 1 })
        let scan = try XCTUnwrap(shot.buttons[scanLabel])
        let open = try XCTUnwrap(shot.buttons[ImHereCopy.openChat])
        XCTAssertTrue(scan.isEnabled)
        XCTAssertTrue(open.isEnabled)
        scan.action()
        XCTAssertEqual(scans, 1)
        XCTAssertEqual(opens, 0)
        open.action()
        XCTAssertEqual(scans, 1)
        XCTAssertEqual(opens, 1)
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

    func testTheCardsClosedLineIsTheAddendumsOwnWords() throws {
        XCTAssertEqual(ImHereCopy.named(ImHereCopy.barClosed, leonie),
                       "The I’m here window has closed. If Leonie is with you, scan Leonie’s code.")
        let text = try String(contentsOf: handoff("date/tickets/03-addendum-1-comment.md"), encoding: .utf8)
        XCTAssertTrue(text.contains("`The I'm here window has closed. If {name} is with you, scan {name}'s code.`"))
    }

    func testAddendum2sStringsArePhilippsText() throws {
        let note = try String(contentsOf: handoff("date/tickets/2027-01-02-copy-and-addendum-2.md"), encoding: .utf8)
        XCTAssertEqual(ImHereCopy.addendum2.count, 3)
        for s in ImHereCopy.addendum2 + [ImHereCopy.qrFallbackTitle, ImHereCopy.qrNote] {
            XCTAssertTrue(note.contains("`" + s.replacingOccurrences(of: "’", with: "'") + "`"), "not in the note: \(s)")
        }
    }

    func testTheAddendumsStringsFollowTheCopyRules() {
        for s in ImHereCopy.addendum + ImHereCopy.addendum2 {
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
        XCTAssertEqual(LocationCopy.row2, "We set a fair meeting point for you both")
        XCTAssertEqual(LocationCopy.row2Sub, "Halfway between you — no planning, no home advantage.")
        XCTAssertEqual(LocationCopy.row3, "Walking directions on the day")
        XCTAssertEqual(LocationCopy.row4, "Tap I’m here at the meeting point")
        XCTAssertEqual(LocationCopy.row4Sub, "Keep Precise on — you’ll need it to tap I’m here at your date.")
    }

    /// Use each phone's insets. Otherwise the host simulator reserves its own status bar
    /// on the SE and the compact Android sizes, changing which layout fits.
    func testFourRowsAndThePrivacyNoteFitAboveAllowWithoutScrollingOnEveryStandardPhone() throws {
        for device in fitDevices {
            let frames = try checkAsk(device, type: .large)
            XCTAssertNil(frames[LocationFitAnchor.scroll], "\(device.described): the ask scrolls, frames \(frames)")
            let titles = [LocationCopy.row1, LocationCopy.row2, LocationCopy.row3, LocationCopy.row4]
            let pips = try titles.map { try XCTUnwrap(frames[LocationFitAnchor.pip($0)], device.described) }
            let paragraphs = try titles.map { try XCTUnwrap(frames[LocationFitAnchor.paragraph($0)], device.described) }
            let gap = paragraphs[1].minY - paragraphs[0].maxY
            // Esma, 23 Dec 2026 (replacing her 20 Dec frame-C centring): the pip sits at the top of its row, whose height
            // is the taller of the pip and the text block, so a taller text starts on the pip's top line; a one-line text
            // is centred in the pip's height by its frame. The pip never overflows the row.
            for i in 0..<titles.count {
                XCTAssertEqual(pips[i].minY, paragraphs[i].minY, accuracy: 0.5, "\(device.described): row \(i + 1) pip is at its row's top")
                XCTAssertGreaterThanOrEqual(paragraphs[i].height, pips[i].height - 0.5, device.described)
            }
            // Rows 2 and 4 carry a sub-line, so their text is taller than the pip and starts level with it.
            for i in [1, 3] {
                let sub = try XCTUnwrap(frames[LocationFitAnchor.sub(titles[i])], device.described)
                XCTAssertGreaterThan(sub.maxY, pips[i].maxY, "\(device.described): row \(i + 1)'s text runs past its pip")
            }
            for i in 1..<titles.count {
                XCTAssertGreaterThanOrEqual(pips[i].minY - pips[i - 1].maxY, 4, device.described)
                XCTAssertEqual(paragraphs[i].minY - paragraphs[i - 1].maxY, gap, accuracy: 1, device.described)
            }
        }
    }

    /// `textWrap: 'pretty'` on a sub-line, as the reference's LocationBenefitRow sets it: where the greedy wrap of row 2
    /// would end on an orphan, the line is offered its pretty width -- narrower than the greedy one -- and keeps its line
    /// count. The 21 Dec 2026 copy ("Halfway between you — no planning, no home advantage.") may need no correction at
    /// 390, so the narrowing is only required when `prettyWidth` finds one. The fit test above holds the rows' heights.
    func testRowTwosSubLineWrapsPrettyAt390() throws {
        let device = try XCTUnwrap(fitDevices.first { $0.width == 390 })
        let frames = layout(AnyView(ProfileLocationView(state: .ask)), on: device, type: .large, exactInsets: true).frames
        let rows = try XCTUnwrap(frames[LocationFitAnchor.rows])
        let sub = try XCTUnwrap(frames[LocationFitAnchor.sub(LocationCopy.row2)])
        // The width the sub-line is offered: from under the title's text to the rows' trailing edge.
        let full = rows.maxX - sub.minX
        let font = TypeMetrics.uiFont(PS.manropeRegular, 13.5, fallback: .systemFont(ofSize: 13.5))
        let text = NSAttributedString(string: LocationCopy.row2Sub, attributes: [.font: font])
        let pretty = CSSTextLayout.prettyWidth(text, within: full)
        XCTAssertLessThanOrEqual(pretty, full)
        XCTAssertEqual(CSSTextLayout.lines(text, width: pretty).count, CSSTextLayout.lines(text, width: full).count)
        // A third of a point: the text's own width rounds to a pixel. Greedy, it is the line that held `of`, wider.
        if pretty < full {
            XCTAssertLessThanOrEqual(sub.width, pretty + 0.34, "laid out at its pretty width, not the greedy one")
        }
    }

    func testOnlyTheContentCanScrollWhenZoomOrSplitScreenLeavesTooLittleRoom() throws {
        for device in edgeFitDevices {
            let frames = try checkAsk(device, type: .large)
            if let viewport = frames[LocationFitAnchor.scroll] {
                // The fallback must actually need to scroll after the radar is gone.
                let note = try XCTUnwrap(frames[LocationFitAnchor.note])
                XCTAssertGreaterThan(note.maxY + Spacing.xl, viewport.maxY - 0.5, device.described)
                XCTAssertNil(frames[LocationFitAnchor.radar], device.described)
            }
        }
    }

    private func checkAsk(_ device: FitDevice, type: DynamicTypeSize) throws -> [String: CGRect] {
        let frames = layout(AnyView(ProfileLocationView(state: .ask)), on: device, type: type,
                            exactInsets: true).frames
        let rows = try XCTUnwrap(frames[LocationFitAnchor.rows], device.described)
        let note = try XCTUnwrap(frames[LocationFitAnchor.note], device.described)
        let allow = try XCTUnwrap(frames[LocationFitAnchor.allow], device.described)
        let content = try XCTUnwrap(frames[LocationFitAnchor.content], device.described)
        for item in [rows, note, allow] {
            XCTAssertGreaterThanOrEqual(item.minX, -0.5, device.described)
            XCTAssertLessThanOrEqual(item.maxX, device.width + 0.5, device.described)
        }
        XCTAssertGreaterThanOrEqual(allow.minY, device.top - 0.5, device.described)
        XCTAssertLessThanOrEqual(allow.maxY, device.height - device.bottom + 0.5, device.described)
        XCTAssertGreaterThanOrEqual(allow.height, 44, device.described)
        XCTAssertLessThanOrEqual(rows.maxY, note.minY + 0.5, device.described)
        XCTAssertGreaterThanOrEqual(content.maxY - note.maxY, Spacing.xl - 0.5, device.described)
        if let viewport = frames[LocationFitAnchor.scroll] {
            XCTAssertGreaterThan(viewport.height, 0, device.described)
            XCTAssertLessThanOrEqual(viewport.maxY, allow.minY + 0.5, device.described)
        } else {
            XCTAssertLessThanOrEqual(note.maxY + Spacing.xl, allow.minY + 0.5, device.described)
        }
        return frames
    }

    func testTheRadarOnlyShrinksNeverTheTypeAtTheLargestSizeTheScrollIsStillThere() throws {
        let frames = try checkAsk(fitDevices[0], type: .accessibility5)
        XCTAssertNotNil(frames[LocationFitAnchor.scroll], "at AX5 on the smallest phone the scroll is the last resort")
        XCTAssertNil(frames[LocationFitAnchor.radar])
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
