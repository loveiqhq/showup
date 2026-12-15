// DateFooter.swift
// ShowUp · the Date screen's sticky footer slot, over the TabBar (SHOWUP-193 ⑯ ⑰). Android's `DateFooter.kt`.
//
// ONE slot, swapped on the viewer's own I'm here (SHOWUP-211 R15: `imHere.state != none`, never by Y): Date 03's
// `ImHereBar` until it is stored, its `DateStatusBar` after (K while the other person is not confirmed, M once both
// are). Date 01 built the slot and the swap; the bars are the host's.

import SwiftUI

/// ⑯ The slot: `imHereBar` until `youHere`, `statusBar` after, in one container. Empty, it is a line of no height --
/// still there for the screen's measurements to find.
struct FooterSlot: View {
    let youHere: Bool
    let imHereBar: () -> AnyView
    let statusBar: () -> AnyView

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: 0)
            if youHere { statusBar() } else { imHereBar() }
        }
        .frame(maxWidth: .infinity)
        .fitAnchor("date:footer-bar")
    }
}
