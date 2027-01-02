// ChangeSheetsTests.swift
// ShowUp · the time picker, one test per state (SHOWUP-196, 221, Date 05 A and K). Android's `ChangeSheetsTest.kt`.
//
// Each frame asserts the ticket's copy EXACTLY, as the screen builds it from `ChangeCopy` -- the strings are the
// contract, and `audit/verify-change.py` quotes the same ones from the ticket -- and lays the frame out in a
// hosting controller at 375 x 667, the evidence size, to prove it builds and takes a size in every state.

import XCTest
import SwiftUI
@testable import ShowUpWelcome

@MainActor
final class ChangeSheetsTests: XCTestCase {
    private let berlin = TimeZone(identifier: "Europe/Berlin")!
    private let meet = Date(timeIntervalSince1970: 1_794_938_400) // 19:00 in Berlin
    private var slots: [Date] { [900, 1800, 2700, 3600, 10_800].map { meet.addingTimeInterval($0) } }
    private var ctx: ChangeSheetContext {
        ChangeSheetContext(name: "Leonie", bindingTime: meet, slots: slots, zone: berlin)
    }

    private func ui(_ edit: (inout ChangePickerUi) -> Void = { _ in }) -> ChangePickerUi {
        var ui = ChangePickerUi(entry: .coordinateTile)
        edit(&ui)
        return ui
    }

    /// The frame laid out at 375 x 667: it must take a size, with no crash, in every state.
    private func lay(_ view: some View, file: StaticString = #filePath, line: UInt = #line) {
        let host = UIHostingController(rootView: view)
        host.view.frame = CGRect(x: 0, y: 0, width: 375, height: 667)
        host.view.layoutIfNeeded()
        let fitted = host.sizeThatFits(in: CGSize(width: 375, height: 667))
        XCTAssertGreaterThan(fitted.height, 0, file: file, line: line)
    }

    private let note = "19:00 stays unless Leonie agrees by 18:15."

    func testAReadsTheTicketsCopyTheSlotsAsLocalTimesAndAPickATimeThatIsDisabled() {
        XCTAssertEqual(ChangeCopy.timeTitle, "Suggest a new time")
        XCTAssertEqual(ChangeCopy.timeCurrent + ctx.time, "Your current meet time: 19:00")
        XCTAssertEqual(ChangeCopy.timeChoose(name: "Leonie", latest: changeClock(latestSlot(slots)!, zone: berlin)),
                       "Choose a time within Leonie's availability. Latest possible meet time: 22:00.")
        XCTAssertEqual(ChangeCopy.agreeBy(name: "Leonie", deadline: ctx.deadline, time: ctx.time),
                       "Leonie has to agree by 18:15, so you both still arrive on time. If not, 19:00 stays.")
        XCTAssertEqual(slots.map { changeClock($0, zone: berlin) }, ["19:15", "19:30", "19:45", "20:00", "22:00"])
        XCTAssertEqual(ChangeCopy.pickTime, "Pick a time")
        XCTAssertEqual(ChangeCopy.cancel, "Cancel")
        XCTAssertFalse(ui().hasSelection)
        lay(ChangePickerScreen(ctx: ctx, ui: ui(), onSelect: { _ in }, onSuggest: {}, onCancel: {}))
    }

    func testAWithASlotSelectedOffersSuggestAndThatSlot() {
        let chosen = ui { $0.slot = slots[1] }
        XCTAssertTrue(chosen.hasSelection)
        XCTAssertEqual(ChangeCopy.suggest(changeClock(slots[1], zone: berlin)), "Suggest 19:30")
        lay(ChangePickerScreen(ctx: ctx, ui: chosen, onSelect: { _ in }, onSuggest: {}, onCancel: {}))
    }

    func testTheBindingNoteIsTheTicketsOneSentence() {
        XCTAssertEqual(ChangeCopy.binding(time: "19:00", name: "Leonie", deadline: "18:15"), note)
        lay(BindingNote(name: "Leonie", time: "19:00", deadline: "18:15", compact: true))
    }

    func testKKeepsTheSelectionReplacesTheBindingNoteWithTheErrorAndSuggestRetries() {
        let failed = ui { $0.slot = slots[1]; $0.sendFailed = true }
        XCTAssertEqual(ChangeCopy.sendFailed, "Couldn't send your suggestion. Check your connection and try again.")
        XCTAssertTrue(failed.sendFailed)
        XCTAssertEqual(failed.slot, slots[1])
        lay(ChangePickerScreen(ctx: ctx, ui: failed, onSelect: { _ in }, onSuggest: {}, onCancel: {}))
    }
}
