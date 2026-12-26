// MatchAgainModel.swift
// ShowUp · J and K's Match again toggle (SHOWUP-215, Date 11). Android's `CalledOffViewModel`'s answer half.
//
// Yes and No are a toggle until the person leaves the screen: EVERY tap is sent (the server upserts it), the screen shows the
// tap at once, and the answer locks when the outcome is marked seen -- the CTA -- after which a tap is refused
// (`match_again_closed`) and the screen shows the stored answer again. A failed tap puts back what was stored before it, unless a
// later tap has already replaced it. Nothing is ever read of the other person's answer.

import Foundation

@MainActor
@Observable
final class MatchAgainModel {
    /// What the card shows: the viewer's own answer, from the outcome and then each tap.
    private(set) var answer: MatchAgainAnswer?
    /// The last answer the server holds, for a refused or failed tap to go back to.
    @ObservationIgnored private var stored: MatchAgainAnswer?
    @ObservationIgnored private var latest = 0
    /// The last tap's request. Every tap awaits the one before it, so the server sees the taps in the order they were made.
    @ObservationIgnored private var tail: Task<Void, Never>?
    @ObservationIgnored private let dateId: String
    @ObservationIgnored private let store: any CallOffStoring

    init(dateId: String, initial: MatchAgainAnswer?, store: any CallOffStoring) {
        self.dateId = dateId
        self.answer = initial
        self.stored = initial
        self.store = store
    }

    /// A tap on Yes or No.
    func tap(_ choice: MatchAgainAnswer) {
        latest += 1
        let mine = latest
        answer = choice
        let id = dateId
        let store = self.store
        let previous = tail
        tail = Task { [weak self] in
            await previous?.value
            let result = await store.matchAgain(dateId: id, answer: choice)
            guard let self else { return }
            if case .stored = result {
                self.stored = choice
            } else if mine == self.latest {
                self.answer = self.stored
            }
        }
    }

    /// Waits for every tap in flight: `Find your next date` marks the end seen (which locks the answer) only after this returns.
    func settle() async {
        await tail?.value
    }
}

/// The app's one Match again model per date, so a rebuilt screen shows the latest tap and the CTA can wait for it.
@MainActor
final class MatchAgainModels {
    private var models: [String: MatchAgainModel] = [:]

    func model(for outcome: EndedOutcome, store: any CallOffStoring) -> MatchAgainModel {
        if let held = models[outcome.dateId] { return held }
        let made = MatchAgainModel(dateId: outcome.dateId, initial: outcome.matchAgain, store: store)
        models[outcome.dateId] = made
        return made
    }
}
