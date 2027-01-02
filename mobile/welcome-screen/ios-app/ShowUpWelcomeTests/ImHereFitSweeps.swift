// ImHereFitSweeps.swift
// ShowUp · Date 03's fit sweep (SHOWUP-211 and SHOWUP-216): the 35 frames of `ImHereFitHarness.swift` on all 35 phones at all
// twelve Dynamic Type sizes, held to its rules. Android's `ImHereFitTest`.
//
// TWELVE CLASSES, ONE TEST PER TWO SIZES. The runner cuts a test off at about ten minutes and reports the class failed
// with every assertion passing (CI, 2026), so no test here lays out more than one group of frames at two sizes: four
// groups (the Date screen's frames, the sheets over A, the sheets after it, the scanner with the gate) times three bands
// (Small: xSmall to the default; Mid: xLarge to AX1; Large: AX2 to AX5). The largest test is the sheets after A, nine
// frames x 2 sizes x 35 phones.
//
// `ImHereFitEvidencePhoneTests` is the ticket's own line, the three evidence phones at the default type once the sheets
// have risen, and the frame tables' own checks.

import SwiftUI
import XCTest
@testable import ShowUpWelcome

// MARK: - the Date screen's frames: A, B, C; K, M; N

@MainActor
final class ImHereFitScreensSmallTests: ImHereFitCase {
    func testTheScreensAreCleanAtXSmallAndSmall() { sweep(ImHereFit.frames(ImHereFit.screens), ImHereFit.small[0]) }
    func testTheScreensAreCleanAtMediumAndTheDefault() { sweep(ImHereFit.frames(ImHereFit.screens), ImHereFit.small[1]) }
}

@MainActor
final class ImHereFitScreensMidTests: ImHereFitCase {
    func testTheScreensAreCleanAtXLargeAndXXLarge() { sweep(ImHereFit.frames(ImHereFit.screens), ImHereFit.mid[0]) }
    func testTheScreensAreCleanAtXXXLargeAndAX1() { sweep(ImHereFit.frames(ImHereFit.screens), ImHereFit.mid[1]) }
}

@MainActor
final class ImHereFitScreensLargeTests: ImHereFitCase {
    func testTheScreensAreCleanAtAX2AndAX3() { sweep(ImHereFit.frames(ImHereFit.screens), ImHereFit.large[0]) }
    func testTheScreensAreCleanAtAX4AndAX5() { sweep(ImHereFit.frames(ImHereFit.screens), ImHereFit.large[1]) }
}

// MARK: - the sheets over A: D, E, F, G, I

@MainActor
final class ImHereFitSheetsOverASmallTests: ImHereFitCase {
    func testTheSheetsOverAAreCleanAtXSmallAndSmall() { sweep(ImHereFit.frames(ImHereFit.sheetsOverA), ImHereFit.small[0]) }
    func testTheSheetsOverAAreCleanAtMediumAndTheDefault() {
        sweep(ImHereFit.frames(ImHereFit.sheetsOverA), ImHereFit.small[1])
    }
}

@MainActor
final class ImHereFitSheetsOverAMidTests: ImHereFitCase {
    func testTheSheetsOverAAreCleanAtXLargeAndXXLarge() { sweep(ImHereFit.frames(ImHereFit.sheetsOverA), ImHereFit.mid[0]) }
    func testTheSheetsOverAAreCleanAtXXXLargeAndAX1() { sweep(ImHereFit.frames(ImHereFit.sheetsOverA), ImHereFit.mid[1]) }
}

@MainActor
final class ImHereFitSheetsOverALargeTests: ImHereFitCase {
    func testTheSheetsOverAAreCleanAtAX2AndAX3() { sweep(ImHereFit.frames(ImHereFit.sheetsOverA), ImHereFit.large[0]) }
    func testTheSheetsOverAAreCleanAtAX4AndAX5() { sweep(ImHereFit.frames(ImHereFit.sheetsOverA), ImHereFit.large[1]) }
}

// MARK: - the sheets after it: H, J, L, Q and the Report entry

@MainActor
final class ImHereFitSheetsAfterSmallTests: ImHereFitCase {
    func testTheSheetsAfterAreCleanAtXSmallAndSmall() { sweep(ImHereFit.frames(ImHereFit.sheetsAfter), ImHereFit.small[0]) }
    func testTheSheetsAfterAreCleanAtMediumAndTheDefault() {
        sweep(ImHereFit.frames(ImHereFit.sheetsAfter), ImHereFit.small[1])
    }
}

@MainActor
final class ImHereFitSheetsAfterMidTests: ImHereFitCase {
    func testTheSheetsAfterAreCleanAtXLargeAndXXLarge() { sweep(ImHereFit.frames(ImHereFit.sheetsAfter), ImHereFit.mid[0]) }
    func testTheSheetsAfterAreCleanAtXXXLargeAndAX1() { sweep(ImHereFit.frames(ImHereFit.sheetsAfter), ImHereFit.mid[1]) }
}

@MainActor
final class ImHereFitSheetsAfterLargeTests: ImHereFitCase {
    func testTheSheetsAfterAreCleanAtAX2AndAX3() { sweep(ImHereFit.frames(ImHereFit.sheetsAfter), ImHereFit.large[0]) }
    func testTheSheetsAfterAreCleanAtAX4AndAX5() { sweep(ImHereFit.frames(ImHereFit.sheetsAfter), ImHereFit.large[1]) }
}

// MARK: - the scanner (O, P) and the date location gate's six states

@MainActor
final class ImHereFitScannerAndGateSmallTests: ImHereFitCase {
    private var frames: [ImHereFitFrame] { ImHereFit.frames(ImHereFit.scanner) + ImHereFit.gates }
    func testTheScannerAndTheGateAreCleanAtXSmallAndSmall() { sweep(frames, ImHereFit.small[0]) }
    func testTheScannerAndTheGateAreCleanAtMediumAndTheDefault() { sweep(frames, ImHereFit.small[1]) }
}

@MainActor
final class ImHereFitScannerAndGateMidTests: ImHereFitCase {
    private var frames: [ImHereFitFrame] { ImHereFit.frames(ImHereFit.scanner) + ImHereFit.gates }
    func testTheScannerAndTheGateAreCleanAtXLargeAndXXLarge() { sweep(frames, ImHereFit.mid[0]) }
    func testTheScannerAndTheGateAreCleanAtXXXLargeAndAX1() { sweep(frames, ImHereFit.mid[1]) }
}

@MainActor
final class ImHereFitScannerAndGateLargeTests: ImHereFitCase {
    private var frames: [ImHereFitFrame] { ImHereFit.frames(ImHereFit.scanner) + ImHereFit.gates }
    func testTheScannerAndTheGateAreCleanAtAX2AndAX3() { sweep(frames, ImHereFit.large[0]) }
    func testTheScannerAndTheGateAreCleanAtAX4AndAX5() { sweep(frames, ImHereFit.large[1]) }
}

// MARK: - the evidence phones, and the tables

@MainActor
final class ImHereFitEvidencePhoneTests: ImHereFitCase {

    private var evidencePhones: [FitDevice] { fitDevices.filter { ImHereFit.isEvidencePhone($0) } }

    /// Every A-Q letter, extra and variant is swept once, the dev frame `gate` as the gate's six states; the three bands
    /// are every type size once.
    func testTheSweepCoversEveryFrameAndEveryTypeSize() {
        let swept = ImHereFit.screens + ImHereFit.sheetsOverA + ImHereFit.sheetsAfter + ImHereFit.scanner
        let named = ImHereSamples.letters + ImHereSamples.extras.filter { $0 != "gate" } + ImHereSamples.variants
        XCTAssertEqual(swept.count, Set(swept).count, "a frame swept twice")
        XCTAssertEqual(Set(swept), Set(named))
        XCTAssertTrue(Set(["approx", "approx-partner", "N-closed", "code-closed"]).isSubset(of: Set(swept)))
        XCTAssertEqual(swept.count + ImHereFit.gates.count, 35)
        for id in swept { XCTAssertFalse(ImHereFit.primary(id).isEmpty, id) }
        let types = (ImHereFit.small + ImHereFit.mid + ImHereFit.large).flatMap { $0 }
        XCTAssertEqual(types.count, Set(types).count)
        XCTAssertEqual(Set(types), Set(DynamicTypeSize.allCases))
        XCTAssertEqual(evidencePhones.count, 3, "375 x 667, 390 x 844 and 430 x 932")
    }

    /// Rule 5 on the three evidence phones at the default type, once each sheet has risen: every frame's primary actions
    /// and the surface's copy wholly visible (Android's `wholly visible at 1x`). The rest of the rules again with them.
    func testOnTheEvidencePhonesTheActionsAndTheCopyAreWhollyVisible() {
        var found: [String] = []
        let ids = ImHereFit.screens + ImHereFit.sheetsOverA + ImHereFit.sheetsAfter + ImHereFit.scanner
        for frame in ImHereFit.frames(ids) {
            for device in evidencePhones {
                // Use the same scroll position as the evidence capture. The closed card's two
                // actions sit below the fold on the SE when the hero is still on screen.
                let view = frame.label == "N-closed"
                    ? AnyView(frame.view.environment(\.dateScrollsToCoordinate, true))
                    : frame.view
                let shot = layout(view, on: device, type: .large, settle: 0.6, exactInsets: true)
                found += evidenceFailures(shot, frame, on: device)
                found += failures(shot, frame, on: device, type: .large)
            }
        }
        XCTAssertTrue(found.isEmpty, "\(found.count) problems: " + summary(found))
    }

    /// A sheet is as tall as its content (`ModalShell`): at 390 x 844 the cream rests on the foot of the frame
    /// `SheetScaffold` docks it in, begins just over the content -- the grabber's 8 + 4 and the sheet's 14 -- and the
    /// content ends the sheet's 22 (D's 26) above that foot. The 14 Nov 2026 CI run had every sheet at the cap, the
    /// content floating in its middle; the arrival sheets' test caught it and left with them in 6b.
    func testTheSheetsAreAsTallAsTheirContent() throws {
        let phone = try XCTUnwrap(fitDevices.first { $0.width == 390 && $0.height == 844 })
        var found: [String] = []
        for frame in ImHereFit.frames(["D", "E", "F", "I", "J", "Q", "first"]) {
            let shot = layout(frame.view, on: phone, type: .large, settle: 0.6)
            guard let sheet = shot.frames[FitAnchorID.imHereSheet], let surface = shot.frames[FitAnchorID.modalShell],
                  let dock = shot.frames[FitAnchorID.modalShellDock] else {
                found.append("\(frame.label): the sheet is NOT DRAWN")
                continue
            }
            if abs(surface.maxY - dock.maxY) > 1 { found.append("\(frame.label): the sheet ends \(dock.maxY - surface.maxY) above the foot") }
            let over = sheet.minY - surface.minY
            if abs(over - (8 + 4 + 14)) > 1 { found.append("\(frame.label): the content starts \(over) under the sheet's top, not 12 + 14") }
            let under = surface.maxY - sheet.maxY
            let padding: CGFloat = frame.label == "D" ? 26 : 22
            if abs(under - padding) > 1.5 { found.append("\(frame.label): the content ends \(under) above the foot, not \(padding)") }
        }
        XCTAssertTrue(found.isEmpty, found.joined(separator: " · "))
    }
}
