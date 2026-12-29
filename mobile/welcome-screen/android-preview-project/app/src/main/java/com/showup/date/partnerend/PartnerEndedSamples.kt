/*
 * PartnerEndedSamples.kt
 * ShowUp · Date 08's frames, and Date 09's and Date 12's cases, drawn still with nothing wired, for the previews and the
 * States page (SHOWUP-217 to 219). The name is the kit's: Leonie.
 */
package com.showup.date.partnerend

import androidx.compose.foundation.ScrollState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.runtime.Composable
import com.showup.date.EndCase
import com.showup.date.PartnerScreen
import com.showup.date.end.REVIEWS_SHIPPED

object PartnerEndedSamples {
    /** The kit's `meetTime`, as a 24 h clock draws it. */
    private const val SAMPLE_TIME = "19:00"

    @Composable
    fun frame(screen: PartnerScreen, scroll: ScrollState? = null, reviews: Boolean = REVIEWS_SHIPPED) =
        PartnerEndedScreen(screen, "Leonie", null, SAMPLE_TIME, scroll ?: rememberScrollState(), reviews) {}

    @Composable
    fun closed(case: EndCase, scroll: ScrollState? = null, reviews: Boolean = REVIEWS_SHIPPED) =
        PartnerEndedScreen(case.screen, "Leonie", null, SAMPLE_TIME, scroll ?: rememberScrollState(), reviews, case) {}
}
