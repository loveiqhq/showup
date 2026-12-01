//  IceBreakerDeck.swift
//  ShowUp · the order a person sees the ice-breaker questions in (SHOWUP-201, R3)
//
//  Pure: the random source is passed in, so a test pins the order and the app gives every phone its own.
//  The reference (`screen-match-mate-reference.jsx`, `useIceBreakerDeck`) is the rule: shuffled per
//  person, kept per date, reshuffled after the last with the question just shown never first.
//  Android's `IceBreakerDeck.kt`, function for function -- namespaced here, because a bare `shuffle`,
//  `next` or `current` at file scope would shadow the standard library's.

import Foundation

/// One date's order: the question ids, and which of them is on screen. Codable for the one slot the phone keeps
/// (`DeckLedger`): `{dateId, order, pos}`.
struct Deck: Equatable, Sendable, Codable {
    let dateId: String
    let order: [String]
    let pos: Int
}

/// A question and its stable id. The text is shown exactly as stored.
struct IceBreaker: Equatable, Sendable {
    let id: String
    let text: String
}

/// A die: a whole number in `0..<n`. Injected, so the order is the app's own and a test's is pinned.
typealias DeckRandom = (_ n: Int) -> Int

enum IceBreakerDeck {
    /// The phone's own dice. A function, not a stored closure: a static closure is non-Sendable shared state.
    static func system(_ n: Int) -> Int { Int.random(in: 0..<max(n, 1)) }

    /// `ids` in a random order (Fisher-Yates); `avoidFirst` is moved off the front, so a new round never opens on
    /// the card just shown.
    static func shuffle(_ ids: [String], avoidFirst: String?, random: DeckRandom) -> [String] {
        var a = ids
        var i = a.count - 1
        while i >= 1 {
            // Clamped: a die that strays out of 0...i would trap the swap, and a card is not worth a crash.
            let j = min(max(random(i + 1), 0), i)
            a.swapAt(i, j)
            i -= 1
        }
        if a.count > 1, a[0] == avoidFirst { a.swapAt(0, 1) }
        return a
    }

    /// The deck to use: `saved` when it is this date's and holds exactly `ids` (the server's list can change between
    /// visits: a retired or added question), otherwise a fresh shuffle from the top.
    static func deckFor(saved: Deck?, ids: [String], dateId: String, random: DeckRandom) -> Deck {
        if let saved, saved.dateId == dateId,
           saved.order.count == ids.count, Set(saved.order) == Set(ids),
           saved.order.indices.contains(saved.pos) {
            return saved
        }
        return Deck(dateId: dateId, order: shuffle(ids, avoidFirst: nil, random: random), pos: 0)
    }

    /// One card on; after the last, a new round that does not open on the question just shown.
    static func next(_ deck: Deck, ids: [String], random: DeckRandom) -> Deck {
        if deck.pos + 1 < deck.order.count {
            return Deck(dateId: deck.dateId, order: deck.order, pos: deck.pos + 1)
        }
        let shown = deck.order.indices.contains(deck.pos) ? deck.order[deck.pos] : nil
        return Deck(dateId: deck.dateId, order: shuffle(ids, avoidFirst: shown, random: random), pos: 0)
    }

    /// The question on screen, or nil when its id is not in `list`.
    static func current(_ deck: Deck, in list: [IceBreaker]) -> IceBreaker? {
        guard deck.order.indices.contains(deck.pos) else { return nil }
        let id = deck.order[deck.pos]
        return list.first { $0.id == id }
    }
}
