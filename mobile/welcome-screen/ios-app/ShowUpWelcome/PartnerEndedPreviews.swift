// PartnerEndedPreviews.swift
// ShowUp · Date 08's frames A to E at the narrowest phone (320 x 686) and the widest (430 x 932), from
// `PartnerEndedSamples`, in the variant that ships (flow 10 not built: `Find your next date`) and, for C, D and E, the one
// flow 10 turns on (`Proceed to review`) (SHOWUP-217). Android's `PartnerEndedPreviews.kt`. The fit sweep measures every
// size between.

import SwiftUI

#Preview("Date 08 · A not confirmed · 320", traits: .fixedLayout(width: 320, height: 686)) {
    PartnerEndedSamples.frame(.endedNotConfirmed, reviews: false)
}

#Preview("Date 08 · A not confirmed · 430", traits: .fixedLayout(width: 430, height: 932)) {
    PartnerEndedSamples.frame(.endedNotConfirmed, reviews: false)
}

#Preview("Date 08 · B didn't find each other · 430", traits: .fixedLayout(width: 430, height: 932)) {
    PartnerEndedSamples.frame(.endedDidntFind, reviews: false)
}

#Preview("Date 08 · C met · shipped · 320", traits: .fixedLayout(width: 320, height: 686)) {
    PartnerEndedSamples.frame(.endedMet, reviews: false)
}

#Preview("Date 08 · C met · with reviews · 430", traits: .fixedLayout(width: 430, height: 932)) {
    PartnerEndedSamples.frame(.endedMet, reviews: true)
}

#Preview("Date 08 · D confirmed you · shipped · 430", traits: .fixedLayout(width: 430, height: 932)) {
    PartnerEndedSamples.frame(.confirmedYou, reviews: false)
}

#Preview("Date 08 · D confirmed you · with reviews · 320", traits: .fixedLayout(width: 320, height: 686)) {
    PartnerEndedSamples.frame(.confirmedYou, reviews: true)
}

#Preview("Date 08 · E uncomfortable · shipped · 320", traits: .fixedLayout(width: 320, height: 686)) {
    PartnerEndedSamples.frame(.endedUncomfortable, reviews: false)
}

#Preview("Date 08 · E uncomfortable · with reviews · 430", traits: .fixedLayout(width: 430, height: 932)) {
    PartnerEndedSamples.frame(.endedUncomfortable, reviews: true)
}

#Preview("Date 09 · timed out · 320", traits: .fixedLayout(width: 320, height: 686)) {
    PartnerEndedSamples.frame(.dateTimedOut)
}

#Preview("Date 09 · timed out · 430", traits: .fixedLayout(width: 430, height: 932)) {
    PartnerEndedSamples.frame(.dateTimedOut)
}
