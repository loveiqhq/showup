// CallOffExpiredScreen.swift
// ShowUp · L, what the REQUESTER sees when nobody answered by the meet time (SHOWUP-215, Date 11), from `ScreenCallOffExpired` in
// `screen-call-off-reference.jsx`. Android's `CallOffExpiredScreen.kt`.
//
// Date 07's shared `ProofOutcomeScreen`, blush with a clock: the date counts as the requester's cancel (the server's expiry runs
// Date 07's cancel with entry `calloff_expired`). The other person lands on Date 07's "had to cancel" with the "I can't make it
// today" message instead. No review: `Find your next date` opens Search.

import SwiftUI

struct CallOffExpiredScreen: View {
    let outcome: EndedOutcome
    /// `{meet}` in the device's clock.
    let meet: String
    var photoURL: URL? = nil
    var onFindNext: () -> Void = {}

    var body: some View {
        let name = outcome.name
        ProofOutcomeScreen(
            name: name, photoURL: photoURL, tone: .blush,
            title: [(CallOffCopy.expiredTitleLead, false), (name, true)],
            bodyText: CallOffCopy.expiredBody(name, meet: meet),
            rows: [ProofRow(icon: .calendar, runs: CallOffCopy.rowNotConfirmed), ProofRow(icon: .userX, runs: CallOffCopy.rowNeverAgain(name)),
                   ProofRow(icon: .search, runs: CallOffCopy.rowSearchOpen)],
            cta: CallOffCopy.cta, onCta: onFindNext, badgeIcon: .clock)
    }
}
