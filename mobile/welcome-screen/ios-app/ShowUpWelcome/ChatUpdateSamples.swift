// ChatUpdateSamples.swift
// ShowUp · the Date 02 update's frames A to G as the spec sheet's kit props draw them (SHOWUP-220)
//
// One source for the previews, the fit sweep, the evidence and the gallery. E is Date 11's card, G Date 05's early card.
// Android's `ChatUpdateSamples.kt`.

import SwiftUI

enum ChatUpdateSamples {
    private static let meet = ChatSamples.date.meetAt

    /// D: 18:30, so no later time can be suggested and the guide says the other second paragraph.
    static let d: ChatUi = {
        var ui = ChatSamples.d
        ui.now = meet.addingTimeInterval(-30 * 60)
        return ui
    }()

    /// F: two minutes after the meet time: Change meet time and I can't make it today are gone.
    static let f: ChatUi = {
        var ui = ChatSamples.b
        ui.now = meet.addingTimeInterval(2 * 60)
        ui.messages = [ChangeSamples.seed]
        return ui
    }()

    /// B under its sheet: 18:56, your own I'm here just stored.
    private static let b: ChatUi = {
        var ui = ChatSamples.b
        var date = ChatSamples.date
        date.changeAllowed = false
        ui.now = ImHereSamples.openNow
        ui.date = ImHereSamples.here(date, .you)
        return ui
    }()

    private static func chat(_ ui: ChatUi) -> some View { ChatScreen(ui: ui, zone: DateSamples.zone) }

    /// Frame `id`, one of `frames` or "220G".
    @ViewBuilder
    static func frame(_ id: String) -> some View {
        switch id {
        case "220A": chat(ChatSamples.b)
        case "220B": ImHereSamples.over(ImHereSamples.ui(.qrFirst, state: .you)) { chat(b) }
        case "220C": chat(ChatSamples.d)
        case "220D": chat(d)
        case "220E": CallOffSamples.frame("A")
        case "220F": chat(f)
        case "220G": ChangeSamples.frame("221G")
        default: Text("Unknown chat frame \(id)")
        }
    }

    /// The States rows; G is SHOWUP-221's row.
    static let frames = ["220A", "220B", "220C", "220D", "220E", "220F"]
}
