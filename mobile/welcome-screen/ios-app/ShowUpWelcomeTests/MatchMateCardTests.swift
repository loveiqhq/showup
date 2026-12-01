// MatchMateCardTests.swift
// ShowUp · the ice-breaker card, measured (SHOWUP-201, R4). Android's `MatchMateCardTest.kt`, case for case, and
// `PrimaryButtonFillWidthTest.kt`'s hugging pin for the button the card carries.
//
// The frames come from the fit anchors the card publishes, in window coordinates. NOT RUN LOCALLY (no Mac).

import XCTest
import SwiftUI
@testable import ShowUpWelcome

@MainActor
final class MatchMateCardTests: XCTestCase {
    private final class Sink {
        var frames: [String: CGRect] = [:]
        func record(_ value: [String: CGRect]) -> Bool {
            frames = value
            return true
        }
    }

    /// `view` laid out in a window of `width` x `height`, every anchor's frame read back.
    private func frames(of view: some View, width: CGFloat, height: CGFloat = 900,
                        type: DynamicTypeSize = .large) -> [String: CGRect] {
        let sink = Sink()
        let root = view
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .environment(\.dynamicTypeSize, type)
            .overlayPreferenceValue(FitFrameKey.self) { frames in
                let _ = sink.record(frames)
                Color.clear
            }
        let controller = UIHostingController(rootView: root)
        controller.overrideUserInterfaceStyle = .light
        let window = FixedInsetWindow(frame: CGRect(x: 0, y: 0, width: width, height: height))
        window.fixedInsets = .zero
        window.rootViewController = controller
        window.isHidden = false
        window.layoutIfNeeded()
        controller.view.setNeedsLayout()
        controller.view.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        controller.view.layoutIfNeeded()
        window.isHidden = true
        window.rootViewController = nil
        return sink.frames
    }

    private let short = MatchMateSamples.short.text
    private let longest = MatchMateSamples.longest.text

    func testTheEyebrowTheTitleAndTheButtonReadAsTheTicketSaysWithNoQuotesAdded() throws {
        // The copy is the ticket's, verbatim; the eyebrow draws it uppercase (`eyebrow` uppercases, as the reference's
        // `textTransform`).
        XCTAssertEqual(MatchMateCopy.eyebrow, "Match Mate")
        XCTAssertEqual(MatchMateCopy.title, "Ice breakers")
        XCTAssertEqual(MatchMateCopy.next, "Next card")
        // The question goes to the label exactly as stored: found in the view tree, with no quote marks around it.
        let controller = UIHostingController(rootView: MatchMateCard(question: short).frame(width: 390))
        let window = FixedInsetWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 600))
        window.rootViewController = controller
        window.isHidden = false
        window.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        let labels = labelTexts(in: controller.view)
        window.isHidden = true
        window.rootViewController = nil
        XCTAssertTrue(labels.contains(short), "the question, exactly as stored: \(labels)")
        XCTAssertFalse(labels.contains { $0.contains("\"") || $0.contains("\u{201C}") })
    }

    private func labelTexts(in view: UIView) -> [String] {
        var out: [String] = []
        if let label = view as? UILabel, let text = label.attributedText?.string ?? label.text { out.append(text) }
        for sub in view.subviews { out += labelTexts(in: sub) }
        return out
    }

    func testNextCardIs48HighAndWrapsItsContent() throws {
        let f = frames(of: MatchMateCard(question: short), width: 390)
        let button = try XCTUnwrap(f[FitAnchorID.matchMateButton])
        let panel = try XCTUnwrap(f[FitAnchorID.matchMatePanel])
        XCTAssertEqual(button.height, 48, accuracy: 0.5)
        XCTAssertLessThan(button.width, panel.width / 2, "hugs its content, not full width (\(button.width) of \(panel.width))")
        XCTAssertGreaterThan(button.width, 2 * 22, "at least the two 22 paddings")
        // Left-aligned in the panel's padding.
        XCTAssertEqual(button.minX, panel.minX + 18, accuracy: 0.5)
    }

    func testAOneLineQuestionKeepsThe86Minimum() throws {
        let f = frames(of: MatchMateCard(question: short), width: 390)
        XCTAssertEqual(try XCTUnwrap(f[FitAnchorID.matchMateQuestion]).height, 86, accuracy: 0.5)
    }

    func testTheLongestQuestionAt320IsNotClippedAndThePanelGrows() throws {
        let f = frames(of: MatchMateCard(question: longest), width: 320, height: 686)
        let q = try XCTUnwrap(f[FitAnchorID.matchMateQuestion])
        let panel = try XCTUnwrap(f[FitAnchorID.matchMatePanel])
        let button = try XCTUnwrap(f[FitAnchorID.matchMateButton])
        XCTAssertTrue(q.minY >= panel.minY - 0.5 && q.maxY <= panel.maxY + 0.5
                      && q.minX >= panel.minX - 0.5 && q.maxX <= panel.maxX + 0.5, "question inside the panel")
        XCTAssertGreaterThan(q.height, 86, "the question is taller than the 86 minimum (\(q.height))")
        // 18 + question + 16 + 48 + 18: the panel is the content, not a fixed height.
        XCTAssertEqual(panel.height, 18 + 16 + 48 + 18 + q.height, accuracy: 1)
        XCTAssertLessThanOrEqual(button.maxY, panel.maxY + 0.5)
    }

    /// A SOURCE-LEVEL pin, like Android's: a clip leaves nothing in the layout to measure. The reference's panel has no
    /// overflow hidden, so Next card's glow (0 8 20, reaching about 28 below the button) must paint past the panel's 18 of
    /// padding; any clip on the card would cut it. And Esma's "Exactly the reference" (29 Nov): nothing in the card or
    /// the model's `next()` animates the swap.
    func testThePanelDoesNotClipTheGlowAndNothingAnimatesTheSwap() throws {
        let card = try code("MatchMateCard.swift")
        for banned in [".clipShape", ".clipped", ".mask", ".cornerRadius", ".compositingGroup", ".drawingGroup"] {
            XCTAssertFalse(card.contains(banned), "no \(banned) in the card")
        }
        XCTAssertTrue(card.contains("RoundedRectangle(cornerRadius: 16)"), "the panel's shape is its background")
        for file in ["MatchMateCard.swift", "MatchMateModel.swift"] {
            let source = try code(file)
            for banned in ["withAnimation", ".animation(", ".transition(", ".contentTransition(", "Animation."] {
                XCTAssertFalse(source.contains(banned), "no \(banned) in \(file)")
            }
        }
    }

    func testTheCardPublishesItsPartsForTheFitTests() throws {
        let f = frames(of: MatchMateCard(question: short), width: 390)
        for id in [FitAnchorID.matchMate, FitAnchorID.matchMateEyebrow, FitAnchorID.matchMatePanel,
                   FitAnchorID.matchMateQuestion, FitAnchorID.matchMateButton] {
            XCTAssertNotNil(f[id], id)
        }
    }

    func testPrimaryButtonHugsWithFillWidthFalseAndTheDefaultStillFillsTheWidth() throws {
        // The 22 side padding and the 15 label are Match Mate's; the default is every other screen's 28 / 16 full width.
        let hug = frames(of: PrimaryButton(label: "Next card", labelSize: 15, horizontalPadding: 22,
                                           action: {}, leading: { EmptyView() },
                                           trailing: { Color.clear.frame(width: 14, height: 14) },
                                           fillWidth: false)
            .fitAnchor("hug"), width: 390)
        let fill = frames(of: PrimaryButton("Next card", action: {}).fitAnchor("fill"), width: 390)
        XCTAssertEqual(try XCTUnwrap(fill["fill"]).width, 390 - 32, accuracy: 0.5, "the default fills the column")
        let hugged = try XCTUnwrap(hug["hug"]).width
        XCTAssertLessThan(hugged, (390 - 32) / 2)
        XCTAssertGreaterThan(hugged, 2 * 22)
    }

    /// The source text of a file in the app target, comments dropped.
    private func code(_ name: String) throws -> String {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("ShowUpWelcome").appendingPathComponent(name)
        let text = try String(contentsOf: url, encoding: .utf8)
        return text.split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }
}
