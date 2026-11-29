// PartnerEndedSamples.swift
// ShowUp · Date 08's four payloads drawn still, with nothing wired -- one copy for the previews
// (`PartnerEndedPreviews`), the debug States page's fallback picture and the evidence harness (SHOWUP-199). Android's
// `PartnerEndedSamples.kt`. The name is the kit's: Leonie.

import SwiftUI

enum PartnerEndedSamples {
    private static let name = DateSamples.date.match.name
    /// The kit's `meetTime`, as a 24 h clock draws it.
    private static let sampleTime = "19:00"

    /// `scrollToEnd` is the evidence harness's: the column comes to rest at its end, where the CTA is the last item.
    static func frame(_ screen: PartnerScreen, scrollToEnd: Bool = false) -> some View {
        PartnerEndedScreen(screen: screen, name: name, photoURL: nil, meetTime: sampleTime)
            .environment(\.partnerEndedScrollsToEnd, scrollToEnd)
    }
}
