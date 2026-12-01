//  DeckLedger.swift
//  ShowUp · the deck kept on the phone, one slot (SHOWUP-201, R3)
//
//  One slot, `su.icebreakers`, because a person has one active date. Kept so leaving the app or the process dying
//  does not shuffle the question away; cleared when the date ends. The shape of `ReceivedLedger`. Android's
//  `DeckLedger.kt`.

import Foundation

@MainActor
protocol DeckLedger {
    func load() -> Deck?
    func save(_ deck: Deck)
    func clear()
}

/// The phone's slot: `{dateId, order, pos}` as JSON under `su.icebreakers`.
struct UserDefaultsDeckLedger: DeckLedger {
    static let key = "su.icebreakers"

    func load() -> Deck? {
        guard let data = UserDefaults.standard.data(forKey: Self.key) else { return nil }
        // A damaged slot is no slot: the deck is shuffled again rather than the screen failing.
        return try? JSONDecoder().decode(Deck.self, from: data)
    }

    func save(_ deck: Deck) {
        guard let data = try? JSONEncoder().encode(deck) else { return }
        UserDefaults.standard.set(data, forKey: Self.key)
    }

    func clear() {
        UserDefaults.standard.removeObject(forKey: Self.key)
    }
}

/// A ledger in memory. Previews, tests and the dev frames (a frame never writes the phone's real slot).
@MainActor
final class InMemoryDeckLedger: DeckLedger {
    private var kept: Deck?

    init(_ kept: Deck? = nil) { self.kept = kept }

    func load() -> Deck? { kept }
    func save(_ deck: Deck) { kept = deck }
    func clear() { kept = nil }
}
