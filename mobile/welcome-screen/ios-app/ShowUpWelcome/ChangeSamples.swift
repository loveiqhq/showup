// ChangeSamples.swift
// ShowUp · Date 05's frames drawn still, with nothing wired: SHOWUP-221's A to H (`updateFrames`) and those of SHOWUP-196
// it left as built (`letters`). One copy for the previews, the debug States page, the fit sweep and the evidence.
// Android's `ChangeSamples.kt`.
//
// The values are the kit's (`screen-change-update-reference.jsx`): Leonie, 19:00 at Cafe Krone, Oranienstrasse 42,
// Kreuzberg; the slots 19:15 to 21:30. Times are the Date screen's sample day (3 Nov 2026, 19:00 Berlin), the answer-by
// is 18:15 (binding time - 0:45) and the clock is the sheet's 17:42 (chat open) or 15:55 (chat locked).

import SwiftUI

enum ChangeSamples {
    static let zone = DateSamples.zone
    private static let meet = DateSamples.meet
    private static let deadline = meet.addingTimeInterval(-45 * 60)

    /// A Berlin wall-clock time of the sample day as a Date: the sample's 19:00 is `meet`.
    private static func berlin(_ hour: Int, _ minute: Int) -> Date {
        meet.addingTimeInterval(TimeInterval(((hour - 19) * 60 + minute) * 60))
    }

    /// The kit's slot list, 19:15 to 21:30 in 15-minute steps.
    static let slots: [Date] = (1...10).map { meet.addingTimeInterval(TimeInterval($0 * 15 * 60)) }

    static let ctx = ChangeSheetContext(name: "Leonie", bindingTime: meet, slots: slots, zone: zone)

    /// My 19:30 suggestion, sent 17:41.
    static let mineTime = ChangeSuggestion(
        id: "s-mine-time", kind: .time, byYou: true, time: berlin(19, 30), place: nil,
        wasTime: meet, wasPlaceName: nil, deadline: deadline, createdAt: berlin(17, 41))

    /// Leonie's 19:30 suggestion, sent 17:38.
    static let theirsTime: ChangeSuggestion = {
        var s = mineTime
        s.id = "s-theirs-time"
        s.byYou = false
        s.createdAt = berlin(17, 38)
        return s
    }()

    /// 221 E: mine, not agreed by 18:15 -- the server's snapshot of the binding time then.
    static let expiredTime = settled(mineTime, "s-expired") {
        $0.status = .expired
        $0.expiredAt = deadline
        $0.expiredBindingTime = meet
    }

    /// 221 C: Leonie's, and you kept 19:00.
    static let youKept = settled(theirsTime, "s-you-kept") {
        $0.status = .kept
        $0.answeredAt = berlin(17, 40)
    }

    /// 221 D: mine, and Leonie kept 19:00.
    static let theyKept = settled(mineTime, "s-they-kept") {
        $0.status = .kept
        $0.answeredAt = berlin(17, 42)
    }

    /// 221 G: Leonie's, made at 16:02 and still open when messaging opened at 17:30.
    static let earlyTime = settled(theirsTime, "s-early") {
        $0.createdAt = berlin(16, 2)
        $0.messagingOpenedAt = berlin(17, 30)
    }

    /// 221 H: Leonie's Bar Lenz suggestion from 16:58, still open when places were retired.
    static let retiredPlace = ChangeSuggestion(
        id: "s-retired", kind: .place, byYou: false, time: nil,
        place: ChangePlace(placeId: "p-lenz", name: "Bar Lenz", type: .bar, address: "Lausitzer Platz 9, Kreuzberg"),
        wasTime: meet, wasPlaceName: "Cafe Krone", deadline: deadline, createdAt: berlin(16, 58), status: .retired,
        answeredAt: berlin(17, 30))

    private static func settled(_ from: ChangeSuggestion, _ id: String, _ edit: (inout ChangeSuggestion) -> Void) -> ChangeSuggestion {
        var s = from
        s.id = id
        edit(&s)
        return s
    }

    /// The date with a later time still possible and nothing open.
    static let date: ActiveDate = {
        var d = DateSamples.date
        d.change = DateChange(slots: slots, timeWas: nil, pending: [])
        d.changeAllowed = true
        return d
    }()

    private static func withPending(_ open: [ChangeSuggestion]) -> ActiveDate {
        var d = date
        d.change?.pending = open
        return d
    }

    /// Leonie's earlier message, which the thread frames seed (the kit's `CHANGE_SEED`).
    static let seed = ChatMessage(id: "seed", reason: .onMyWay, body: "Looking forward to tonight!", fromYou: false,
                                  sentAt: berlin(17, 20), read: nil)

    private static let chatDate: ActiveDate = {
        var d = date
        d.coordinateOpen = true
        d.chatTutorialSeen = true
        return d
    }()

    /// A thread over `date` holding `suggestions`.
    static func chatUi(_ suggestions: [ChangeSuggestion], failed: Set<String> = [], messages: [ChatMessage] = [seed]) -> ChatUi {
        var ui = ChatSamples.b
        ui.date = chatDate
        ui.messages = messages
        ui.suggestions = suggestions
        ui.agreeFailed = failed
        return ui
    }

    /// The Date screen at `now` (locked before 16:30Z, open after).
    static func dateUi(_ date: ActiveDate, now: Date = DateSamples.bNow, agreeFailed: Bool = false) -> DateUi {
        DateUi(date: date, now: now, loading: false, agreeFailed: agreeFailed)
    }

    /// A: the time picker with 19:30 picked.
    static let a = ChangePickerUi(entry: .coordinateTile, slot: slots[1])

    /// K: A with the send error.
    static let k: ChangePickerUi = {
        var ui = a
        ui.sendFailed = true
        return ui
    }()

    /// D: my time, open.
    static let dDate = withPending([mineTime])

    /// E, L and 221 F: Leonie's time request, with her unread message under it.
    static let eDate: ActiveDate = {
        var d = withPending([theirsTime])
        d.changeRequest = theirsTime
        d.unread = DateSamples.unread
        return d
    }()

    /// G: the time agreed, 19:30 now binding, `Changed · was 19:00`.
    static let gDate: ActiveDate = {
        var d = date
        d.meetAt = slots[1]
        d.change?.timeWas = meet
        return d
    }()

    /// 221 F: Leonie's request while the chat is locked, so nothing could be unread.
    static let lockedRequest: ActiveDate = {
        var d = eDate
        d.unread = nil
        return d
    }()

    /// Frame `id` -- one of `updateFrames`, `letters`, or "L-thread" -- drawn as the ticket's kit props draw it.
    @ViewBuilder
    static func frame(_ id: String) -> some View {
        switch id {
        case "221A": picker(a)
        case "221B": chat(chatUi([theirsTime]))
        case "221C": chat(chatUi([youKept]))
        case "221D": chat(chatUi([theyKept]))
        case "221E": chat(chatUi([expiredTime]))
        case "221F": dateScreen(dateUi(lockedRequest, now: DateSamples.aNow))
        case "221G": chat(chatUi([earlyTime], messages: []))
        case "221H": chat(chatUi([retiredPlace]))
        case "C": chat(chatUi([mineTime]))
        case "D": dateScreen(dateUi(dDate))
        case "E": dateScreen(dateUi(eDate))
        case "G": dateScreen(dateUi(gDate))
        case "I": dateScreen(dateUi(date, now: DateSamples.aNow))
        case "K": picker(k)
        case "L": dateScreen(dateUi(eDate, agreeFailed: true))
        case "L-thread": chat(chatUi([theirsTime], failed: [theirsTime.id]))
        default: Text("Unknown change frame \(id)")
        }
    }

    private static func picker(_ ui: ChangePickerUi) -> some View {
        ChangePickerScreen(ctx: ctx, ui: ui, onSelect: { _ in }, onSuggest: {}, onCancel: {})
    }

    private static func chat(_ ui: ChatUi) -> some View {
        ChatScreen(ui: ui, zone: zone)
    }

    /// The Date screen with Date 03's I'm here bar in its footer (before the window, at the frame's clock).
    private static func dateScreen(_ ui: DateUi) -> some View {
        DateScreen(ui: ui, zone: zone, imHereBar: { ImHereSamples.bar(now: ui.now, date: ui.date ?? DateSamples.date) })
    }

    /// SHOWUP-221's frames, in the ticket's order.
    static let updateFrames = ["221A", "221B", "221C", "221D", "221E", "221F", "221G", "221H"]

    /// SHOWUP-196's frames that 221 did not redraw.
    static let letters = ["C", "D", "E", "G", "I", "K", "L"]
}
