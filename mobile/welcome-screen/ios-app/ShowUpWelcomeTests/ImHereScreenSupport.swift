// ImHereScreenSupport.swift
// ShowUp · laying an I'm here screen out in a window and reading back what it published (SHOWUP-211): the fit anchors'
// frames and the touch areas, in window coordinates, and (SHOWUP-212) the buttons' states and actions. The shape every
// screen test here uses (`CancelDateConfirmSheetTests` `anchors`), shared by the bar, sheet, scanner and Date screen suites.

import SwiftUI
import XCTest
@testable import ShowUpWelcome

/// What a laid-out view published.
struct ImHereShot {
    let frames: [String: CGRect]
    let taps: [FitTap]
    let buttons: [String: FitButton]

    func has(_ id: String) -> Bool { frames[id] != nil }
}

private final class ImHereShotSink {
    var frames: [String: CGRect] = [:]
    var taps: [FitTap] = []
    var buttons: [String: FitButton] = [:]

    func record(_ value: [String: CGRect]) -> Bool {
        frames = value
        return true
    }

    func record(taps value: [FitTap]) -> Bool {
        taps = value
        return true
    }

    func record(buttons value: [String: FitButton]) -> Bool {
        buttons = value
        return true
    }
}

/// `view` laid out in a `width` x `height` window, given `settle` seconds (a sheet's rise is 0.36 s).
@MainActor
func imHereShot(_ view: some View, width: CGFloat = 390, height: CGFloat = 844, settle: TimeInterval = 0.1) -> ImHereShot {
    autoreleasepool {
        let sink = ImHereShotSink()
        let root = view
            .overlayPreferenceValue(FitFrameKey.self) { frames in
                let _ = sink.record(frames)
                Color.clear
            }
            .overlayPreferenceValue(FitTapKey.self) { taps in
                let _ = sink.record(taps: taps)
                Color.clear
            }
            .overlayPreferenceValue(FitButtonKey.self) { buttons in
                let _ = sink.record(buttons: buttons)
                Color.clear
            }
        let controller = UIHostingController(rootView: root)
        controller.overrideUserInterfaceStyle = .light
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: width, height: height))
        window.rootViewController = controller
        window.isHidden = false
        window.layoutIfNeeded()
        controller.view.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(settle))
        controller.view.layoutIfNeeded()
        window.isHidden = true
        window.rootViewController = nil
        return ImHereShot(frames: sink.frames, taps: sink.taps, buttons: sink.buttons)
    }
}

/// Every touch area at least 44 both ways (CLAUDE.md's floor, one on both platforms).
func assertImHereTouchFloor(_ shot: ImHereShot, _ what: String, file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertFalse(shot.taps.isEmpty, "\(what): no touch area published", file: file, line: line)
    for tap in shot.taps {
        XCTAssertGreaterThanOrEqual(tap.frame.width, 43.5, "\(what): a touch area \(tap.frame) under 44 wide",
                                    file: file, line: line)
        XCTAssertGreaterThanOrEqual(tap.frame.height, 43.5, "\(what): a touch area \(tap.frame) under 44 tall",
                                    file: file, line: line)
    }
}

/// The spec of a sheet's button, for comparing whole lists.
func imHereSpec(_ kind: ImHereButtonKind, _ label: String, _ verb: ImHereVerb, icon: BrandIcon? = nil,
                muted: Bool = false) -> ImHereButtonSpec {
    ImHereButtonSpec(kind: kind, label: label, verb: verb, icon: icon, muted: muted)
}
