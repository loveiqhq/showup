// CalledOffTogetherScreen.swift
// ShowUp · J and K, what BOTH people see after Agree (SHOWUP-215, Date 11), from `ScreenCalledOffTogether` in
// `screen-call-off-reference.jsx`. Android's `CalledOffTogetherScreen.kt`.
//
// Date 07's shared `ProofOutcomeScreen`, lilac, with the Match again card in its `extra` slot between the rows and the CTA. J says
// the date does not count for either of you; K is the person who had tapped I'm here before the Agree: the stored I'm here stays
// and the date counts as confirmed for that person (a fact stands, rule 7). There is no review: `Find your next date` opens Search.

import SwiftUI

struct CalledOffTogetherScreen: View {
    let outcome: EndedOutcome
    var photoURL: URL? = nil
    /// The viewer's own Match again answer as it stands (the outcome's stored one, then each tap).
    var answer: MatchAgainAnswer? = nil
    var onAnswer: (MatchAgainAnswer) -> Void = { _ in }
    var onFindNext: () -> Void = {}

    var body: some View {
        let name = outcome.name
        let here = calledOffHere(outcome)
        ProofOutcomeScreen(
            name: name, photoURL: photoURL, tone: .lilac,
            title: [(CallOffCopy.doneTitleLead, false), (CallOffCopy.doneTitleItalic, true)],
            bodyText: CallOffCopy.doneBody(name),
            rows: [ProofRow(icon: .shieldCheck, runs: here ? CallOffCopy.rowYourHereStays : CallOffCopy.rowDoesntCountEither, good: true),
                   ProofRow(icon: .search, runs: CallOffCopy.rowSearchOpen)],
            extra: AnyView(MatchAgainQuestion(name: name, answer: answer, onAnswer: onAnswer)),
            cta: CallOffCopy.cta, onCta: onFindNext, badgeIcon: .check)
    }
}

/// J / K with its Match again toggle: the model is the app's, one per date, started once from the outcome's stored answer. The CTA is the host's (it
/// marks the outcome seen first, which locks the answer on the server).
struct CalledOffTogetherHost: View {
    let outcome: EndedOutcome
    var photoURL: URL? = nil
    let onFindNext: () -> Void
    let model: MatchAgainModel

    var body: some View {
        CalledOffTogetherScreen(outcome: outcome, photoURL: photoURL, answer: model.answer,
                                onAnswer: { model.tap($0) }, onFindNext: onFindNext)
    }
}
