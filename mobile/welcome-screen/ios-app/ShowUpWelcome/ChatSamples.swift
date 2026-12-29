// ChatSamples.swift
// ShowUp · the spec sheet's frames as values (SHOWUP-194), for previews, the fit sweep and the evidence
//
// The date is the Date screen's sample (Leonie, Cafe Krone, 19:00 Berlin) with the chat open and a later time
// possible; the clock is the sheet's 17:42. C to F are `ScreenChatOpen` as the sheet renders it: C with the running-late chip and
// its draft, D with "I can't make it today" and the guide waiting, E and F with the one message the sheet
// seeds. Android's `ChatSamples.kt`.

import Foundation

enum ChatSamples {
    static let date: ActiveDate = {
        var date = DateSamples.date
        date.coordinateOpen = true
        date.chatTutorialSeen = true
        date.changeAllowed = true
        return date
    }()
    static let now = DateSamples.bNow

    /// The sheet's seed: my "I can't make it today" message at 17:38, read.
    static let cancelSent = ChatMessage(
        id: "c1",
        reason: .cantMakeIt,
        body: "So sorry Leonie, something came up at work and I can't make it. Could we do Saturday instead?",
        fromYou: true,
        sentAt: DateSamples.meet.addingTimeInterval(-82 * 60),
        read: true)

    /// J's seed: my running-late message, sent at 17:41 and failed.
    static let unsent = ChatMessage(
        id: "unsent:6f1c2a52-6a4e-4d8f-9b39-2f4f3b8d1e10",
        reason: .runningLate,
        body: ChatReason.runningLate.draft ?? "",
        fromYou: true,
        sentAt: DateSamples.meet.addingTimeInterval(-79 * 60),
        read: nil,
        clientId: "6f1c2a52-6a4e-4d8f-9b39-2f4f3b8d1e10",
        failed: true)

    /// B: no message yet.
    static let b = ChatUi(date: date, now: now, loading: false)

    /// C: `I'm running late` picked from B, its draft in the field.
    static let c: ChatUi = {
        var ui = b
        ui.selected = .runningLate
        ui.draft = ChatReason.runningLate.draft ?? ""
        return ui
    }()

    /// D: `I can't make it today` picked; the field empty and locked behind the guide.
    static let d: ChatUi = {
        var ui = b
        ui.selected = .cantMakeIt
        ui.guide = .locked
        return ui
    }()

    /// I: the chat's first load failed.
    static let i: ChatUi = {
        var ui = b
        ui.failed = .network
        return ui
    }()

    /// J: a send failed; the message stays in the thread and the field is free.
    static let j: ChatUi = {
        var ui = b
        ui.messages = [unsent]
        return ui
    }()

    /// The sample "I can't make it today" message this person sent (Date 11's frames): 58 units, so Date 07's cancel accepts it.
    static let callOffCantMakeIt = "I'm so sorry, something came up and I can't make it today."

    /// What the developer menu's "Leonie can't make it" sends, with the cancel chip.
    static let matchCantMakeIt = "So sorry, something came up at work and I can't make it today. Could we do Saturday instead?"
}
