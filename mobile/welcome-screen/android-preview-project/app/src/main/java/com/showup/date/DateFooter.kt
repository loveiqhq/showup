/*
 * DateFooter.kt
 * ShowUp · the Date screen's sticky footer slot, over the TabBar (SHOWUP-193 ⑯ ⑰)
 *
 * ONE CONTAINER, swapped on the viewer's own I'm here (SHOWUP-211 R15: `imHere.state != none`, never by Y): Date 03's
 * `ImHereBar` until it is stored, its `DateStatusBar` after (K while the other person is not confirmed, M once both
 * are). Date 01 built the slot and the swap; the bars are the host's. The TabBar is the shared one, disabled.
 */
package com.showup.date

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag

const val DATE_FOOTER_BAR_TAG = "date:footer-bar"

/** ⑯ The slot: [imHereBar] until [youHere], [statusBar] after, in one container. */
@Composable
internal fun FooterSlot(
    youHere: Boolean,
    imHereBar: @Composable () -> Unit,
    statusBar: @Composable () -> Unit,
    modifier: Modifier = Modifier,
) {
    Box(modifier.fillMaxWidth().testTag(DATE_FOOTER_BAR_TAG)) {
        if (youHere) statusBar() else imHereBar()
    }
}
