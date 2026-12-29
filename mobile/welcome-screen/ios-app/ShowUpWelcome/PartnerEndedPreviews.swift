// PartnerEndedPreviews.swift
// ShowUp · Date 08's frames A to E, Date 09's five cases and Date 12's three at the narrowest phone (320 x 686) and the widest (430 x 932), from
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

#Preview("Date 09 · A met · 320", traits: .fixedLayout(width: 320, height: 686)) {
    PartnerEndedSamples.closed(.met, reviews: false)
}

#Preview("Date 09 · A met · 430", traits: .fixedLayout(width: 430, height: 932)) {
    PartnerEndedSamples.closed(.met, reviews: false)
}

#Preview("Date 09 · A met · with reviews · 320", traits: .fixedLayout(width: 320, height: 686)) {
    PartnerEndedSamples.closed(.met, reviews: true)
}

#Preview("Date 09 · B both tapped · 320", traits: .fixedLayout(width: 320, height: 686)) {
    PartnerEndedSamples.closed(.both, reviews: false)
}

#Preview("Date 09 · B both tapped · 430", traits: .fixedLayout(width: 430, height: 932)) {
    PartnerEndedSamples.closed(.both, reviews: false)
}

#Preview("Date 09 · B both tapped · with reviews · 320", traits: .fixedLayout(width: 320, height: 686)) {
    PartnerEndedSamples.closed(.both, reviews: true)
}

#Preview("Date 09 · C only you · 320", traits: .fixedLayout(width: 320, height: 686)) {
    PartnerEndedSamples.closed(.you, reviews: false)
}

#Preview("Date 09 · C only you · 430", traits: .fixedLayout(width: 430, height: 932)) {
    PartnerEndedSamples.closed(.you, reviews: false)
}

#Preview("Date 09 · C only you · with reviews · 320", traits: .fixedLayout(width: 320, height: 686)) {
    PartnerEndedSamples.closed(.you, reviews: true)
}

#Preview("Date 09 · D only the other person · 320", traits: .fixedLayout(width: 320, height: 686)) {
    PartnerEndedSamples.closed(.other, reviews: false)
}

#Preview("Date 09 · D only the other person · 430", traits: .fixedLayout(width: 430, height: 932)) {
    PartnerEndedSamples.closed(.other, reviews: false)
}

#Preview("Date 09 · E nobody · 320", traits: .fixedLayout(width: 320, height: 686)) {
    PartnerEndedSamples.closed(.nobody, reviews: false)
}

#Preview("Date 09 · E nobody · 430", traits: .fixedLayout(width: 430, height: 932)) {
    PartnerEndedSamples.closed(.nobody, reviews: false)
}

#Preview("Date 12 · A before the meet time · 320", traits: .fixedLayout(width: 320, height: 686)) {
    PartnerEndedSamples.closed(.goneBeforeMeet, reviews: false)
}

#Preview("Date 12 · A before the meet time · 430", traits: .fixedLayout(width: 430, height: 932)) {
    PartnerEndedSamples.closed(.goneBeforeMeet, reviews: false)
}

#Preview("Date 12 · B you had tapped · 320", traits: .fixedLayout(width: 320, height: 686)) {
    PartnerEndedSamples.closed(.goneHere, reviews: false)
}

#Preview("Date 12 · B you had tapped · 430", traits: .fixedLayout(width: 430, height: 932)) {
    PartnerEndedSamples.closed(.goneHere, reviews: false)
}

#Preview("Date 12 · C you had not · 320", traits: .fixedLayout(width: 320, height: 686)) {
    PartnerEndedSamples.closed(.goneNotHere, reviews: false)
}

#Preview("Date 12 · C you had not · 430", traits: .fixedLayout(width: 430, height: 932)) {
    PartnerEndedSamples.closed(.goneNotHere, reviews: false)
}
