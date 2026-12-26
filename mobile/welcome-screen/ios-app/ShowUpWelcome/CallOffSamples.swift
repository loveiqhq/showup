// CallOffSamples.swift
// ShowUp · Date 11's frames A to L drawn still, with nothing wired (SHOWUP-215): one source for the previews, the debug States
// page's picture fallback, the fit sweeps and the evidence harness, so they never show different frames. The States rows open
// LIVE on `DevDateDemo`; these are what the gallery draws if one is opened there. Android's `CallOffSamples.kt`.
//
// A to D and F to I are the chat (the card, and G / H its confirm sheet), E the Date screen's hoisted card, J to L the outcome
// screens. The name is the kit's: Leonie.

import SwiftUI

enum CallOffSamples {
    static let letters = CallOffFrames.letters

    private static let meet = DateSamples.meet
    /// 17:42, the sheet's clock for every frame: the chat is open and the meet time 1 h 18 away.
    private static let now = DateSamples.bNow
    private static let name = DateSamples.date.match.name

    private static func date(_ callOff: CallOff?, canCallOff: Bool = false) -> ActiveDate {
        var d = DateSamples.date
        d.endsEnabled = true
        d.coordinateOpen = true
        d.chatTutorialSeen = true
        d.callOff = callOff
        d.canCallOff = canCallOff
        return d
    }

    private static func asked(byYou: Bool, kept: Bool = false) -> CallOff {
        CallOff(sentAt: meet.addingTimeInterval(-81 * 60), deadline: meet, requestedByYou: byYou, status: kept ? .kept : .open,
                answeredAt: kept ? meet.addingTimeInterval(-70 * 60) : nil)
    }

    private static let mine = ChatMessage(id: "sample-cant", reason: .cantMakeIt, body: ChatSamples.callOffCantMakeIt, fromYou: true,
                                          sentAt: meet.addingTimeInterval(-82 * 60), read: false)
    private static let theirs = ChatMessage(id: "sample-cant-leonie", reason: .cantMakeIt, body: ChatSamples.matchCantMakeIt,
                                            fromYou: false, sentAt: meet.addingTimeInterval(-82 * 60), read: nil)

    private static func chat(_ callOff: CallOff?, canCallOff: Bool = false, message: ChatMessage,
                             keptByYou: Bool = false, sheet: Bool = false, failed: Bool = false) -> ChatUi {
        var ui = ChatUi(date: date(callOff, canCallOff: canCallOff), now: now, loading: false)
        ui.messages = [message]
        ui.keptByYou = keptByYou
        ui.cancelSheet = sheet
        ui.cancelFailed = failed
        return ui
    }

    /// The chat's state for a chat letter (A to D, F to I); nil for E and J to L.
    static func chatUi(_ letter: String) -> ChatUi? {
        switch letter {
        case "A": return chat(nil, canCallOff: true, message: mine)
        case "B": return chat(asked(byYou: true), message: mine)
        case "C": return chat(nil, message: theirs)
        case "D": return chat(asked(byYou: false), message: theirs)
        case "F": return chat(asked(byYou: true, kept: true), message: mine)
        case "G": return chat(asked(byYou: true, kept: true), message: mine, sheet: true)
        case "H": return chat(asked(byYou: true, kept: true), message: mine, sheet: true, failed: true)
        case "I": return chat(asked(byYou: false, kept: true), message: theirs)
        default: return nil
        }
    }

    static let calledOff = EndedOutcome(dateId: DateSamples.date.id, name: name, endedByYou: false, reason: .calledOff, meetAt: meet)
    static let calledOffHere = EndedOutcome(dateId: DateSamples.date.id, name: name, endedByYou: false, reason: .calledOff,
                                            meetAt: meet, youWereHere: true)
    static let expired = EndedOutcome(dateId: DateSamples.date.id, name: name, endedByYou: true, reason: .cancelled,
                                      meetAt: meet, cancelEntry: .calloffExpired)

    /// Frame `letter`, a letter of `letters`. `scrollToEnd` is the evidence harness's: an outcome's column comes to rest at its end.
    @ViewBuilder
    static func frame(_ letter: String, scrollToEnd: Bool = false) -> some View {
        if let ui = chatUi(letter) {
            ChatScreen(ui: ui, zone: DateSamples.zone, onBack: {})
        } else {
            switch letter {
            case "E": DateUpdateSamples.frame("J")
            case "J":
                CalledOffTogetherScreen(outcome: calledOff).environment(\.proofOutcomeScrollsToEnd, scrollToEnd)
            case "K":
                CalledOffTogetherScreen(outcome: calledOffHere).environment(\.proofOutcomeScrollsToEnd, scrollToEnd)
            case "L":
                CallOffExpiredScreen(outcome: expired, meet: "19:00").environment(\.proofOutcomeScrollsToEnd, scrollToEnd)
            // Loud, never a quiet fallback: a row with no frame must be seen.
            default: Text("Unknown state \(letter) (Call it off together)").font(F.manrope(15, .bold))
            }
        }
    }
}
