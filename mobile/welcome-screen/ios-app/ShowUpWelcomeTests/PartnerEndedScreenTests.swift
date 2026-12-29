// PartnerEndedScreenTests.swift
// ShowUp · Date 08's frames A to E, Date 09's five cases and Date 12's three: the tickets' strings exactly and in order, one
// control, and the words each frame must not use (SHOWUP-217 to 219). Android's `PartnerEndedScreenTest.kt`, case for case.
//
// A SwiftUI unit test cannot read text back out of a hosted view (FitDevices.swift says why), so the strings are
// asserted as the screen builds them -- `partnerFrame` and `closedFrame` -- and
// the order, the count and the one control from the fit anchors and touch areas the screen publishes, laid out in a window.

import XCTest
import SwiftUI
@testable import ShowUpWelcome

@MainActor
final class PartnerEndedScreenTests: XCTestCase {

    private struct Expect {
        let screen: PartnerScreen
        let headline: String
        let washed: String
        let body: String
        let rows: [String]
    }

    private let a = Expect(
        screen: .endedNotConfirmed,
        headline: "Leonie ended the date",
        washed: "ended",
        body: "You didn't tap I'm here, so this date counts as not confirmed.",
        rows: [plain(ProofRows.notConfirmed.runs), plain(ProofRows.searchOpen.runs)])

    private let b = Expect(
        screen: .endedDidntFind,
        headline: "Leonie ended the date — you didn't find each other",
        washed: "didn't find each other",
        body: "You were both at the meeting point.",
        rows: [plain(ProofRows.confirmed.runs), plain(ProofRows.searchOpen.runs)])

    private let c = Expect(
        screen: .endedMet,
        headline: "Leonie ended the date, stating you both have met",
        washed: "you both have met",
        body: "Your date counts as confirmed — thank you for showing up.",
        rows: [plain(ProofRows.searchOpen.runs)])

    private let d = Expect(
        screen: .confirmedYou,
        headline: "Leonie confirmed you were there",
        washed: "you were there",
        body: "Leonie ended the date. Your date counts as confirmed — thank you for showing up.",
        rows: [plain(ProofRows.searchOpen.runs)])

    private let e = Expect(
        screen: .endedUncomfortable,
        headline: "Leonie didn't feel comfortable and ended the date.",
        washed: "didn't feel comfortable",
        body: "The date is now closed. You and Leonie won't match again.",
        rows: [
            plain(ProofRows.confirmed.runs),
            "Respect is non-negotiable at Show Up. Behaviour that leaves someone feeling uncomfortable is not accepted here.",
            "So far we only have one side of the story. In the next step, tell us what happened from your point of view.",
            "We review every report and act on it where it's needed.",
        ])

    // MARK: laying the screen out

    private final class Sink {
        var frames: [String: CGRect] = [:]
        var taps: [FitTap] = []
        func record(_ value: [String: CGRect]) -> Bool {
            frames = value
            return true
        }
        func record(taps value: [FitTap]) -> Bool {
            taps = value
            return true
        }
    }

    private struct Shot {
        let frames: [String: CGRect]
        let taps: [FitTap]
    }

    private func shot(_ screen: PartnerScreen, meetTime: String? = nil, reviews: Bool = false, endCase: EndCase? = nil,
                      onProceed: @escaping () -> Void = {}) -> Shot {
        let sink = Sink()
        let root = PartnerEndedScreen(screen: screen, name: "Leonie", photoURL: nil, meetTime: meetTime, reviews: reviews,
                                      endCase: endCase, onProceed: onProceed)
            .overlayPreferenceValue(FitFrameKey.self) { frames in
                let _ = sink.record(frames)
                Color.clear
            }
            .overlayPreferenceValue(FitTapKey.self) { taps in
                let _ = sink.record(taps: taps)
                Color.clear
            }
        let controller = UIHostingController(rootView: root)
        controller.overrideUserInterfaceStyle = .light
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = controller
        window.isHidden = false
        window.layoutIfNeeded()
        controller.view.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        controller.view.layoutIfNeeded()
        window.isHidden = true
        window.rootViewController = nil
        return Shot(frames: sink.frames, taps: sink.taps)
    }

    private func readsTheTicket(_ x: Expect, file: StaticString = #filePath, line: UInt = #line) {
        let f = partnerFrame(x.screen, name: "Leonie", reviews: false)
        XCTAssertEqual(f.title.map(\.0).joined(), x.headline, file: file, line: line)
        XCTAssertEqual(f.title.filter(\.1).map(\.0), [x.washed], file: file, line: line)
        XCTAssertEqual(f.body, x.body, file: file, line: line)
        XCTAssertEqual(f.rows.map { plain($0.runs) }, x.rows, file: file, line: line)
        XCTAssertEqual(f.cta, "Find your next date", file: file, line: line)

        // Drawn in that order: the hero over the rows, row after row, the CTA last.
        let frames = shot(x.screen).frames
        guard let hero = frames[FitAnchorID.proofHero], let rows = frames[FitAnchorID.proofRows],
              let cta = frames[FitAnchorID.proofCta] else {
            return XCTFail("the hero, the rows or the CTA is not drawn", file: file, line: line)
        }
        // Within 0.01: the rows' anchor includes their 16 top padding, so its top IS the hero's bottom, and the two sums can
        // differ in the last bit (296.7166666666667 against 296.71666666666664 on CI's iPhone).
        XCTAssertLessThanOrEqual(hero.maxY, rows.minY + 0.01, file: file, line: line)
        XCTAssertLessThanOrEqual(rows.maxY, cta.minY + 0.01, file: file, line: line)
        for index in x.rows.indices {
            XCTAssertNotNil(frames[FitAnchorID.proofRow(index)], "row \(index) is not drawn", file: file, line: line)
        }
        XCTAssertNil(frames[FitAnchorID.proofRow(x.rows.count)], file: file, line: line)
    }

    func testAReadsTheTicketExactly() { readsTheTicket(a) }
    func testBReadsTheTicketExactly() { readsTheTicket(b) }
    func testCReadsTheTicketExactly() { readsTheTicket(c) }
    func testDReadsTheTicketExactly() { readsTheTicket(d) }
    func testEReadsTheTicketExactly() { readsTheTicket(e) }

    func testCAndDWithFlow10AskForTheReview() {
        for screen in [PartnerScreen.endedMet, .confirmedYou] {
            let f = partnerFrame(screen, name: "Leonie", reviews: true)
            XCTAssertEqual(f.cta, "Proceed to review")
            XCTAssertEqual(f.rows.count, 2)
            XCTAssertEqual(shot(screen, reviews: true).frames.keys.contains(FitAnchorID.proofRow(1)), true)
        }
    }

    // MARK: Dates 09 and 12

    private struct Closed {
        let endCase: EndCase
        let title: String
        let body: String
        let rows: [String]
        let reviews: Bool
        let cta: String
    }

    private let confirmed = "Your I'm here stays — this date counts as confirmed for you."
    private let searchOpen = "Search is open again."
    private let after = "Once the review is done, you're free to search for your next date."
    private let doesntCount = "This date doesn't count for you."

    /// The tickets' `## Copy`, in the variant that ships and with flow 10.
    private var closed: [Closed] {
        let ended = "Your date has ended."
        let body = "We closed your date with Leonie automatically, 2 hours after the meet time (19:00)."
        let gone = "We're sorry to tell you that Leonie's account is no longer active, so we had to close your date."
        let off = "We're sorry to tell you that Leonie's account is no longer active, so we had to cancel your date."
        let find = "Find your next date", review = "Proceed to review"
        var all = [
            Closed(endCase: .met, title: ended, body: body, rows: [searchOpen], reviews: false, cta: find),
            Closed(endCase: .both, title: ended, body: body, rows: [searchOpen], reviews: false, cta: find),
            Closed(endCase: .you, title: ended, body: body, rows: [confirmed, searchOpen], reviews: false, cta: find),
            Closed(endCase: .met, title: ended, body: body,
                   rows: ["You and Leonie met. Tell us how your time together was.", after], reviews: true, cta: review),
            Closed(endCase: .both, title: ended, body: body,
                   rows: ["You both tapped I'm here. Tell us in the review whether you met.", after], reviews: true, cta: review),
            Closed(endCase: .you, title: ended, body: body,
                   rows: [confirmed, "Did you meet Leonie? Tell us in the review — if you did, Leonie's date counts as confirmed too.", after],
                   reviews: true, cta: review),
        ]
        for reviews in [false, true] {
            all += [
                Closed(endCase: .other, title: ended, body: body,
                       rows: ["You didn't tap I'm here, so this date counts as not confirmed — unless Leonie confirms in the review that you met.",
                              searchOpen], reviews: reviews, cta: find),
                Closed(endCase: .nobody, title: ended, body: body,
                       rows: ["You didn't tap I'm here, so this date counts as not confirmed.", searchOpen], reviews: reviews, cta: find),
                Closed(endCase: .goneBeforeMeet, title: "Your date is off.", body: off, rows: [doesntCount, searchOpen], reviews: reviews, cta: find),
                Closed(endCase: .goneHere, title: ended, body: gone, rows: [confirmed, searchOpen], reviews: reviews, cta: find),
                Closed(endCase: .goneNotHere, title: ended, body: gone, rows: [doesntCount, searchOpen], reviews: reviews, cta: find),
            ]
        }
        return all
    }

    func testDates09And12ReadTheTicketsExactlyShippedAndWithFlow10() {
        XCTAssertEqual(Set(closed.map(\.endCase)), Set(EndCase.allCases))
        for x in closed {
            let tag = "\(x.endCase.rawValue) reviews \(x.reviews)"
            let f = closedFrame(x.endCase, name: "Leonie", meetTime: "19:00", reviews: x.reviews)
            XCTAssertEqual(f.title.map(\.0).joined(), x.title, tag)
            XCTAssertEqual(f.body, x.body, tag)
            XCTAssertEqual(f.rows.map { plain($0.runs) }, x.rows, tag)
            XCTAssertEqual(f.cta, x.cta, tag)
            // Drawn: as many rows as the ticket's, between the hero and the CTA.
            let frames = shot(x.endCase.screen, meetTime: "19:00", reviews: x.reviews, endCase: x.endCase).frames
            guard let hero = frames[FitAnchorID.proofHero], let rows = frames[FitAnchorID.proofRows],
                  let cta = frames[FitAnchorID.proofCta] else {
                XCTFail("\(tag): the hero, the rows or the CTA is not drawn")
                continue
            }
            XCTAssertLessThanOrEqual(hero.maxY, rows.minY + 0.01, tag)
            XCTAssertLessThanOrEqual(rows.maxY, cta.minY + 0.01, tag)
            XCTAssertNotNil(frames[FitAnchorID.proofRow(x.rows.count - 1)], tag)
            XCTAssertNil(frames[FitAnchorID.proofRow(x.rows.count)], tag)
        }
    }

    func testDate09sBodyCarriesA12HTimeAndWithNoneDropsTheParenthesis() {
        XCTAssertEqual(closedFrame(.nobody, name: "Leonie", meetTime: "7:00 PM").body,
                       "We closed your date with Leonie automatically, 2 hours after the meet time (7:00 PM).")
        XCTAssertEqual(closedFrame(.nobody, name: "Leonie", meetTime: nil).body,
                       "We closed your date with Leonie automatically, 2 hours after the meet time.")
    }

    func testDate12NeverSaysWhyAndNeitherScreenUsesAPronounOrAVerdictOnTheMatch() {
        for x in closed {
            let joined = ([x.title, x.body] + x.rows).joined(separator: "\n")
            for word in ["blocked", "deleted", "banned", "report", "no-show", "waiting", "%"] {
                XCTAssertNil(joined.range(of: word, options: .caseInsensitive), "\(x.endCase.rawValue): \(word)")
            }
            XCTAssertNil(joined.range(of: "\\b(she|he|her|his|him|hers|they|them|their)\\b", options: [.regularExpression, .caseInsensitive]),
                         x.endCase.rawValue)
        }
    }

    // MARK: every frame

    /// Date 08's five, then every closed case.
    private var everyFrame: [(PartnerScreen, EndCase?)] {
        let date08: [(PartnerScreen, EndCase?)] = [a, b, c, d, e].map { ($0.screen, nil) }
        let closedCases: [(PartnerScreen, EndCase?)] = EndCase.allCases.map { ($0.screen, $0) }
        return date08 + closedCases
    }

    func testEachScreenHasOneControlTheCta() {
        for (screen, endCase) in everyFrame {
            let s = shot(screen, endCase: endCase)
            let areas = s.taps.filter { $0.frame.width > 0 && $0.frame.height > 0 }
            XCTAssertEqual(areas.count, 1, "\(screen.rawValue): one control, no back, no close, no tab bar")
            guard let cta = s.frames[FitAnchorID.proofCta], let area = areas.first else {
                XCTFail("\(screen.rawValue): the CTA is not drawn")
                continue
            }
            XCTAssertEqual(area.frame.minY, cta.minY, accuracy: 0.5, screen.rawValue)
            XCTAssertEqual(area.frame.height, cta.height, accuracy: 0.5, screen.rawValue)
        }
    }

    func testNoFrameUsesAPronounAboutTheMatchOrAPercentOrAThreat() {
        for screen in [a, b, c, d, e].map(\.screen) {
            let f = partnerFrame(screen, name: "Leonie", reviews: true)
            let joined = ([f.title.map(\.0).joined(), f.body] + f.rows.map { plain($0.runs) }).joined(separator: "\n")
            XCTAssertNil(joined.range(of: "\\b(she|he|her|his|him|hers)\\b", options: [.regularExpression, .caseInsensitive]), screen.rawValue)
            // A percentage, never a count: A's row "Counts as 1 of your last 5 dates" is the ticket's own copy.
            XCTAssertNil(joined.range(of: "%|percent", options: [.regularExpression, .caseInsensitive]), screen.rawValue)
            XCTAssertNil(joined.range(of: "unsafe", options: .caseInsensitive), screen.rawValue)
            XCTAssertNil(joined.range(of: "Show-up Rate", options: .caseInsensitive), screen.rawValue)
        }
    }

    func testTappingTheCtaCallsOnProceedOnce() {
        var taps = 0
        let screen = PartnerEndedScreen(screen: .endedMet, name: "Leonie", photoURL: nil, onProceed: { taps += 1 })
        // SwiftUI offers no tap a unit test can send; the screen hands its one button exactly the closure it was given.
        screen.onProceed()
        XCTAssertEqual(taps, 1)
        XCTAssertNotNil(shot(.endedMet, onProceed: { taps += 1 }).frames[FitAnchorID.proofCta])
        XCTAssertEqual(taps, 1, "laying the screen out taps nothing")
    }
}
