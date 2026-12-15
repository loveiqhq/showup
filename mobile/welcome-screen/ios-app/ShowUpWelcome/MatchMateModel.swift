//  MatchMateModel.swift
//  ShowUp · the Match Mate card's owner, one per date (SHOWUP-201, R3 / R5 / R6)
//
//  Loads the list, keeps the per-person deck on the phone, and reports `ice_breaker_next_tapped` once per Next
//  card. NO list (failed or empty) is no card: `question` stays nil and nothing retries until the Date screen asks
//  again with `load`. Never reports `screen_viewed`, `match_mate_tab_opened` or `match_mate_item_used`: the card is
//  not a screen and has no tabs. NO ANIMATION here (Esma, 29 Nov: "Exactly the reference"): `next()` only changes a
//  value. Android's `MatchMateViewModel.kt`, rule for rule.

import Foundation
import Observation

@MainActor
@Observable
final class MatchMateModel {
    /// What the card draws: the question, or nil for no card at all.
    private(set) var question: String?

    @ObservationIgnored private let store: any IceBreakerStoring
    @ObservationIgnored private let ledger: any DeckLedger
    @ObservationIgnored private let analytics: (any AnalyticsTracking)?
    @ObservationIgnored private let clock: ShownClock
    @ObservationIgnored private let random: DeckRandom

    /// The cached `GET /ice-breakers`. Observed (unlike the rest) because Date 03's Q reads a question from it
    /// (`iceBreakerText`) and must redraw when it lands.
    private var list: [IceBreaker] = []
    @ObservationIgnored private var deck: Deck?
    @ObservationIgnored private var dateId: String?
    /// Dates this model was told are over. A load for one is refused, so the model is right even when a caller's
    /// guard is wrong: a date that ended stays held until its outcome is seen, and nothing may re-make its deck.
    @ObservationIgnored private var gone: Set<String> = []
    @ObservationIgnored private var loading: Task<Void, Never>?
    /// A load is in flight: cleared when it lands or the model is told the date is gone.
    @ObservationIgnored private var isLoading = false
    @ObservationIgnored private var foreground = true

    init(store: any IceBreakerStoring, ledger: any DeckLedger, analytics: (any AnalyticsTracking)? = nil,
         clock: ShownClock, random: @escaping DeckRandom = IceBreakerDeck.system) {
        self.store = store
        self.ledger = ledger
        self.analytics = analytics
        self.clock = clock
        self.random = random
    }

    /// The Date screen is up for `dateId`: ask for the list unless a question already shows.
    func load(dateId: String) {
        if gone.contains(dateId) { return }
        // A deck of another date is stale whatever happens next; one slot, swept on every read.
        if let kept = ledger.load(), kept.dateId != dateId { ledger.clear() }
        if self.dateId == dateId, question != nil { return }
        if isLoading { return }
        self.dateId = dateId
        isLoading = true
        loading = Task { [weak self] in
            guard let self else { return }
            let result = await self.store.list()
            // Told the date is gone while the list was on its way: nothing is made for it.
            guard !Task.isCancelled, self.dateId == dateId else { return }
            self.isLoading = false
            switch result {
            case .failure:
                self.show(nil)
            case .success(let items):
                self.list = items
                if items.isEmpty {
                    self.show(nil)
                } else {
                    let d = IceBreakerDeck.deckFor(saved: self.ledger.load(), ids: items.map(\.id), dateId: dateId,
                                                   random: self.random)
                    self.ledger.save(d)
                    self.deck = d
                    self.clock.start()
                    if !self.foreground { self.clock.pause() }
                    self.show(IceBreakerDeck.current(d, in: items)?.text)
                }
            }
        }
    }

    /// Next card: reports the question LEFT and the foreground seconds it was shown, then advances.
    func next() {
        guard let d = deck, let id = dateId, let left = IceBreakerDeck.current(d, in: list) else { return }
        analytics?.report(DateAnalytics.iceBreakerNextTapped(dateId: id, iceBreakerId: left.id,
                                                             secondsShown: clock.elapsedWholeSeconds()))
        let advanced = IceBreakerDeck.next(d, ids: list.map(\.id), random: random)
        ledger.save(advanced)
        deck = advanced
        clock.restart()
        show(IceBreakerDeck.current(advanced, in: list)?.text)
    }

    /// Date 03's Q (SHOWUP-211): the text of question `id` in the list this model holds -- the cached `GET
    /// /ice-breakers`, one list for both stories. Nil with no list or an id it does not have: Q then shows without its
    /// card, as this card is not drawn with no list. Android's `MatchMateViewModel.iceBreakerText`.
    func iceBreakerText(_ id: String?) -> String? {
        guard let id else { return nil }
        return list.first { $0.id == id }?.text
    }

    /// The app left or came back to the front: the clock follows.
    func onForeground(_ inFront: Bool) {
        foreground = inFront
        if inFront { clock.resume() } else { clock.pause() }
    }

    /// The date ended, was cancelled, or another one is held now: the kept deck goes, and the card with it.
    ///
    /// The ledger is one slot shared by every model, so this clears it only when it still holds THIS date's deck.
    /// What keeps this from wiping the next date's deck: the host tells the old model only when the held date
    /// changes, and the new model's save comes after a network fetch. It is not order-proof: a model that knows no
    /// date (never loaded, or already told) clears whatever is there.
    func dateGone() {
        loading?.cancel()
        loading = nil
        isLoading = false
        let id = dateId
        if let id { gone.insert(id) }
        if id == nil || ledger.load()?.dateId == id { ledger.clear() }
        list = []
        deck = nil
        dateId = nil
        show(nil)
    }

    private func show(_ text: String?) {
        // No withAnimation: the question swaps instantly and the panel's height steps (R4).
        question = text
    }
}
