// EndDateBar.swift
// ShowUp · A, the End Date bar (SHOWUP-197), from `DateStatusBar` in `screen-wrap-report-reference.jsx`. Android's
// `EndDateBar.kt`.
//
// The footer slot of the Date screen once the person's own I'm here is stored. ONE state here: the kit's "Date complete
// · Browsing's unlocked · Rate" variant is deleted, because Search stays blocked until the review.
//
// SHOWUP-211 (Date 03) extended the kit's `DateStatusBar` with its K state -- `{name} is here` over End date -- so the
// drawing now lives once, in `DateStatusBar`; this is its M state under the name Date 06 gave it, so Date 06's samples,
// fit frames and tests keep reading it as they always have.

import SwiftUI

/// M: `Your date with {name}` · `Tap End date when your date is finished.` · `End date`.
struct EndDateBar: View {
    let name: String
    let onEnd: () -> Void

    var body: some View {
        DateStatusBar(name: name, onEnd: onEnd)
    }
}

#Preview("End Date bar") {
    VStack {
        Spacer()
        EndDateBar(name: "Leonie", onEnd: {})
    }
    .background(Color.liqCream)
}
