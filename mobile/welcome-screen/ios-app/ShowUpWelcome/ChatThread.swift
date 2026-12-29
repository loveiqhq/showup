// ChatThread.swift
// ShowUp · what the thread shows: messages, suggestion cards and system lines in one time order (SHOWUP-196)
//
// Android's `ChatThread.kt`. The server keeps messages and suggestions apart (a suggestion is NOT a message: no
// `message_sent`, no unread), so the phone merges them for the eye only, oldest first. A card sits at `createdAt`;
// the system line an answer leaves sits at `answeredAt` (agreed, kept, retired) or `expiredAt` (expired) -- the card
// keeps its own place. A card from before messaging opened, still open then, is the thread's FIRST item, its line under
// it (SHOWUP-221). A replaced card stays where it was and posts no line. Messages that failed to send stay at the foot, as
// before: they were never in the server's order.

import Foundation

enum ThreadItem: Equatable, Identifiable {
    case message(ChatMessage)
    case card(ChangeSuggestion)
    /// `agreed`: the success tone and `check`; otherwise the muted tone and `clock`.
    case system(id: String, text: String, agreed: Bool, at: Date)

    var id: String {
        switch self {
        case .message(let message): return "message:\(message.id)"
        case .card(let suggestion): return "card:\(suggestion.id)"
        case .system(let id, _, _, _): return "system:\(id)"
        }
    }

    var at: Date {
        switch self {
        case .message(let message): return message.sentAt
        case .card(let suggestion): return suggestion.createdAt
        case .system(_, _, _, let at): return at
        }
    }

    /// Rank on a tie: what was said, then the card, then what the answer left.
    fileprivate var rank: Int {
        switch self {
        case .message: return 0
        case .card: return 1
        case .system: return 2
        }
    }
}

/// The line a suggestion's answer leaves, in the client's words from the server's facts; nil when it left none
/// (pending, replaced) or the facts are missing. All times are `HH:mm` in `zone`.
func systemLine(for s: ChangeSuggestion, name: String, zone: TimeZone) -> ThreadItem? {
    func line(_ text: String, _ at: Date, agreed: Bool = false) -> ThreadItem { .system(id: s.id, text: text, agreed: agreed, at: at) }
    switch s.status {
    case .agreed:
        guard let at = s.answeredAt, let time = s.time else { return nil }
        return line(ChangeCopy.systemTime(changeClock(time, zone: zone)), at, agreed: true)
    case .expired:
        guard let at = s.expiredAt, let time = s.expiredBindingTime else { return nil }
        return line(ChangeCopy.systemExpired(deadline: changeClock(s.deadline, zone: zone), time: changeClock(time, zone: zone)), at)
    case .kept:
        // An open suggestion's `wasTime` is the binding time, so it is the time that was kept.
        guard let at = s.answeredAt else { return nil }
        let time = changeClock(s.wasTime, zone: zone)
        return line(s.byYou ? ChangeCopy.systemKeptThey(name: name, time: time) : ChangeCopy.systemKeptYou(time), at)
    case .retired:
        guard let at = s.answeredAt, let place = s.wasPlaceName else { return nil }
        return line(ChangeCopy.systemRetired(place), at)
    case .pending, .replaced:
        return nil
    }
}

/// Under the match's early card: messaging opened, and it can be answered here (SHOWUP-221 G). Theirs only: it says "answer".
private func openedLine(for s: ChangeSuggestion, name: String, zone: TimeZone) -> ThreadItem? {
    guard let at = s.messagingOpenedAt, !s.byYou else { return nil }
    return .system(id: "\(s.id):opened", text: ChangeCopy.systemOpened(changeClock(at, zone: zone), name: name), agreed: false, at: at)
}

/// The early card and its line, then messages and suggestions by time, oldest first (stable), then the messages that
/// failed to send.
func buildThread(messages: [ChatMessage], suggestions: [ChangeSuggestion], name: String, zone: TimeZone) -> [ThreadItem] {
    let first = suggestions.filter { $0.messagingOpenedAt != nil }
        .flatMap { [ThreadItem.card($0), openedLine(for: $0, name: name, zone: zone)].compactMap { $0 } }
    var all: [ThreadItem] = messages.filter { !$0.failed }.map { ThreadItem.message($0) }
    all += suggestions.filter { $0.messagingOpenedAt == nil }.map { ThreadItem.card($0) }
    all += suggestions.compactMap { systemLine(for: $0, name: name, zone: zone) }
    // `sorted` is not stable in Swift: the offset keeps equal times in the order they were given.
    let merged = all.enumerated()
        .sorted { a, b in
            if a.element.at != b.element.at { return a.element.at < b.element.at }
            if a.element.rank != b.element.rank { return a.element.rank < b.element.rank }
            return a.offset < b.offset
        }
        .map { $0.element }
    return first + merged + messages.filter { $0.failed }.map { ThreadItem.message($0) }
}
