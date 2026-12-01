// MatchMatePreviews.swift
// ShowUp · the ice-breaker card at the narrowest phone (320) and a wide one (430), a short question and the longest
// of the seed (SHOWUP-201). The longest at 320 is the case that grows the panel. Android's `MatchMatePreviews.kt`.

import SwiftUI

private struct MatchMatePreviewFrame: View {
    let question: String

    var body: some View {
        MatchMateCard(question: question)
            .padding(16)
            .background(Color.liqCream)
    }
}

#Preview("Match Mate · short · 320", traits: .fixedLayout(width: 320, height: 360)) {
    MatchMatePreviewFrame(question: MatchMateSamples.short.text)
}

#Preview("Match Mate · short · 430", traits: .fixedLayout(width: 430, height: 360)) {
    MatchMatePreviewFrame(question: MatchMateSamples.short.text)
}

#Preview("Match Mate · longest · 320", traits: .fixedLayout(width: 320, height: 440)) {
    MatchMatePreviewFrame(question: MatchMateSamples.longest.text)
}

#Preview("Match Mate · longest · 430", traits: .fixedLayout(width: 430, height: 400)) {
    MatchMatePreviewFrame(question: MatchMateSamples.longest.text)
}
