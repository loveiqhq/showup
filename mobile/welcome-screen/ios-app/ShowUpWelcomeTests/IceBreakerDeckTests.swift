// IceBreakerDeckTests.swift
// ShowUp · the per-person ice-breaker order (SHOWUP-201, R3). Android's `IceBreakerDeckTest.kt`, case for case.
//
// NOT RUN LOCALLY (no Mac): compiled and run on CI's macos-15.

import XCTest
@testable import ShowUpWelcome

/// A seedable die, so a test pins an order: SplitMix64. A class, because the die the deck takes is a closure that
/// carries its state.
final class SeededRandom {
    private var state: UInt64

    init(_ seed: Int) { state = UInt64(truncatingIfNeeded: seed) &+ 0x9E37_79B9_7F4A_7C15 }

    func below(_ n: Int) -> Int {
        state = state &+ 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        z ^= z >> 31
        return Int(z % UInt64(max(n, 1)))
    }
}

func seeded(_ seed: Int) -> DeckRandom {
    let die = SeededRandom(seed)
    return { die.below($0) }
}

final class IceBreakerDeckTests: XCTestCase {
    private let ids = MatchMateSamples.all.map(\.id)

    func testShuffleIsAPermutationOfTheIds() {
        for seed in 0..<20 {
            XCTAssertEqual(IceBreakerDeck.shuffle(ids, avoidFirst: nil, random: seeded(seed)).sorted(), ids.sorted())
        }
    }

    func testAvoidFirstIsNeverFirstWhenThereIsMoreThanOneQuestion() {
        for seed in 0..<200 {
            let avoid = ids[seed % ids.count]
            XCTAssertNotEqual(IceBreakerDeck.shuffle(ids, avoidFirst: avoid, random: seeded(seed)).first, avoid)
        }
        // The smallest list that can fail: with two ids and one to avoid, the other must lead.
        for seed in 0..<50 {
            XCTAssertEqual(IceBreakerDeck.shuffle(["a", "b"], avoidFirst: "a", random: seeded(seed)).first, "b")
        }
    }

    func testAListOfOneIsUnchanged() {
        XCTAssertEqual(IceBreakerDeck.shuffle(["a"], avoidFirst: "a", random: seeded(1)), ["a"])
        XCTAssertEqual(IceBreakerDeck.shuffle(["a"], avoidFirst: nil, random: seeded(1)), ["a"])
    }

    func testAnEmptyListDoesNotCrash() {
        XCTAssertEqual(IceBreakerDeck.shuffle([], avoidFirst: nil, random: seeded(1)), [])
    }

    func testADieThatStraysOutOfRangeDoesNotCrash() {
        XCTAssertEqual(IceBreakerDeck.shuffle(ids, avoidFirst: nil, random: { _ in 9_999 }).sorted(), ids.sorted())
        XCTAssertEqual(IceBreakerDeck.shuffle(ids, avoidFirst: nil, random: { _ in -5 }).sorted(), ids.sorted())
    }

    func testASavedDeckForTheSameDateAndTheSameIdsIsKept() {
        let saved = Deck(dateId: "d1", order: ids.reversed(), pos: 7)
        XCTAssertEqual(IceBreakerDeck.deckFor(saved: saved, ids: ids, dateId: "d1", random: seeded(1)), saved)
    }

    func testASavedDeckIsReshuffledForAnotherDateAnAddedIdOrARemovedId() {
        let saved = Deck(dateId: "d1", order: ids.reversed(), pos: 7)
        let other = IceBreakerDeck.deckFor(saved: saved, ids: ids, dateId: "d2", random: seeded(1))
        XCTAssertEqual(other.dateId, "d2")
        XCTAssertEqual(other.pos, 0)
        XCTAssertEqual(other.order.sorted(), ids.sorted())
        XCTAssertNotEqual(saved.order, other.order)

        let added = IceBreakerDeck.deckFor(saved: saved, ids: ids + ["ib_new"], dateId: "d1", random: seeded(1))
        XCTAssertEqual(added.pos, 0)
        XCTAssertEqual(added.order.sorted(), (ids + ["ib_new"]).sorted())

        let removed = IceBreakerDeck.deckFor(saved: saved, ids: Array(ids.dropFirst()), dateId: "d1", random: seeded(1))
        XCTAssertEqual(removed.pos, 0)
        XCTAssertEqual(removed.order.sorted(), Array(ids.dropFirst()).sorted())
    }

    func testASavedDeckWithAPositionOutsideItsOrderIsReshuffled() {
        let saved = Deck(dateId: "d1", order: ids, pos: 400)
        let deck = IceBreakerDeck.deckFor(saved: saved, ids: ids, dateId: "d1", random: seeded(1))
        XCTAssertEqual(deck.pos, 0)
    }

    func testNoSavedDeckGivesAFreshShuffleAtPositionZero() {
        let deck = IceBreakerDeck.deckFor(saved: nil, ids: ids, dateId: "d1", random: seeded(3))
        XCTAssertEqual(deck, Deck(dateId: "d1", order: IceBreakerDeck.shuffle(ids, avoidFirst: nil, random: seeded(3)), pos: 0))
    }

    func testNextAdvancesByOneThenReshufflesAfterTheLastWithTheOneJustShownNotFirst() {
        let random = seeded(5)
        let three = ["a", "b", "c"]
        var deck = IceBreakerDeck.deckFor(saved: nil, ids: three, dateId: "d1", random: random)
        let first = deck.order
        deck = IceBreakerDeck.next(deck, ids: three, random: random)
        XCTAssertEqual(deck, Deck(dateId: "d1", order: first, pos: 1))
        deck = IceBreakerDeck.next(deck, ids: three, random: random)
        XCTAssertEqual(deck, Deck(dateId: "d1", order: first, pos: 2))
        let last = first[2]
        deck = IceBreakerDeck.next(deck, ids: three, random: random)
        XCTAssertEqual(deck.pos, 0)
        XCTAssertEqual(deck.order.sorted(), three)
        XCTAssertNotEqual(deck.order.first, last)
    }

    func testThreeRoundsOfTheFortyAreEachAPermutation() {
        let random = seeded(11)
        var deck = IceBreakerDeck.deckFor(saved: nil, ids: ids, dateId: "d1", random: random)
        for _ in 0..<3 {
            var round: [String] = []
            for _ in 0..<ids.count {
                round.append(deck.order[deck.pos])
                deck = IceBreakerDeck.next(deck, ids: ids, random: random)
            }
            XCTAssertEqual(round.sorted(), ids.sorted())
        }
    }

    func testTwoSeedsGiveTwoOrdersSoTwoPhonesDiffer() {
        XCTAssertNotEqual(IceBreakerDeck.deckFor(saved: nil, ids: ids, dateId: "d1", random: seeded(1)).order,
                          IceBreakerDeck.deckFor(saved: nil, ids: ids, dateId: "d1", random: seeded(2)).order)
    }

    func testCurrentIsTheQuestionAtThePositionAndNilWhenItIsNotInTheList() {
        let deck = Deck(dateId: "d1", order: ["ib_003", "ib_001"], pos: 1)
        XCTAssertEqual(IceBreakerDeck.current(deck, in: MatchMateSamples.all)?.id, "ib_001")
        XCTAssertNil(IceBreakerDeck.current(Deck(dateId: "d1", order: ["gone"], pos: 0), in: MatchMateSamples.all))
        XCTAssertNil(IceBreakerDeck.current(Deck(dateId: "d1", order: [], pos: 0), in: MatchMateSamples.all))
    }

    // The ledger's JSON, which Android has no unit test for (its slot is SharedPreferences): the key, the shape, and a
    // damaged slot falling back to nil.
    @MainActor
    func testTheUserDefaultsLedgerKeepsOneSlotAndAMalformedSlotIsNil() {
        let ledger = UserDefaultsDeckLedger()
        let saved = UserDefaults.standard.data(forKey: "su.icebreakers")
        defer { saved.map { UserDefaults.standard.set($0, forKey: "su.icebreakers") } ?? UserDefaults.standard.removeObject(forKey: "su.icebreakers") }
        XCTAssertEqual(UserDefaultsDeckLedger.key, "su.icebreakers")
        ledger.clear()
        XCTAssertNil(ledger.load())
        let deck = Deck(dateId: "d1", order: ["a", "b"], pos: 1)
        ledger.save(deck)
        XCTAssertEqual(ledger.load(), deck)
        let json = try? JSONSerialization.jsonObject(with: UserDefaults.standard.data(forKey: "su.icebreakers") ?? Data()) as? [String: Any]
        XCTAssertEqual(Set(json?.keys.map { $0 } ?? []), ["dateId", "order", "pos"])
        UserDefaults.standard.set(Data("{not json".utf8), forKey: "su.icebreakers")
        XCTAssertNil(ledger.load())
        ledger.clear()
        XCTAssertNil(ledger.load())
    }
}
