// PrimaryButtonSoftTests.swift
// ShowUp · PrimaryButton's soft variant and its optional border (SHOWUP-212, R2)
//
// Android's `PrimaryButtonSoftTest.kt`. The kit's `Button variant="soft"`: raised fill, violet label, no shadow; the Date
// screen's Change meet time pill adds a 1.5 violet hairline, which CSS counts inside the 48.

import SwiftUI
import XCTest
@testable import ShowUpWelcome

@MainActor
final class PrimaryButtonSoftTests: XCTestCase {
    private let hairline = PillBorder(color: Color.liqPurple.opacity(0.35), width: 1.5)

    private func button(border: PillBorder?, fill: Bool) -> PrimaryButton<EmptyView, EmptyView> {
        PrimaryButton(label: "Change meet time", variant: .soft, height: 48, labelSize: 15, labelWidth: 100,
                      horizontalPadding: 22, action: {}, leading: { EmptyView() }, trailing: { EmptyView() },
                      fillWidth: fill, border: border)
    }

    private func size(_ view: some View) -> CGSize {
        UIHostingController(rootView: view).sizeThatFits(in: CGSize(width: 390, height: 844))
    }

    func testSoftAtMdIsFortyEightHighWithTheBorderInsideIt() {
        XCTAssertEqual(size(button(border: hairline, fill: true)).height, 48, accuracy: 0.5)
        XCTAssertEqual(size(button(border: hairline, fill: true)).width, 390, accuracy: 0.5, "full width")
    }

    func testTheBorderIsCountedInsideThePaddingSoAHuggingButtonGrowsByTheBorderOnEachSide() {
        let plain = size(button(border: nil, fill: false))
        let bordered = size(button(border: hairline, fill: false))
        XCTAssertEqual(bordered.width - plain.width, 3, accuracy: 0.5, "1.5 on each side")
        XCTAssertEqual(bordered.height, plain.height, accuracy: 0.5, "the height stays the 48 with the border")
    }
}
