/*
 * PartnerEndedFitTest.kt
 * ShowUp · Date 08's frames A to E, Date 09's five cases and Date 12's three, on every phone at every type size (SHOWUP-217 to 219)
 *
 * Under the shared checks (nothing clipped, 44 dp touch areas) and these tickets' own. Every frame is on ProofOutcome, whose
 * CTA is PINNED under the scrolling hero and rows: on every phone at every type size the CTA is wholly inside the safe area
 * and tappable, without scrolling. On 375 x 667 at 1x type only Date 08's E may scroll (`only E scrolls`); what each frame
 * measures is written to build/partner-ended-scroll.txt.
 * One test per frame because this machine reaps a run that renders thousands of frames in one.
 */
package com.showup.fit

import androidx.compose.runtime.Composable
import com.showup.date.EndCase
import com.showup.date.PartnerScreen
import com.showup.date.partnerend.PartnerEndedScreen
import com.showup.date.proof.PROOF_CTA_TAG
import com.showup.date.proof.PROOF_ROWS_TAG
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], qualifiers = "w1000dp-h1200dp-xhdpi")
class PartnerEndedFitTest {
    private val MEET = "7:00 PM"
    private val scales = listOf(0.85f, 1f, 1.15f, 1.3f, 1.5f, 1.8f, 2f)

    /** A frame: Date 08's by its screen, Date 09's and 12's by the case. */
    private data class Shown(val screen: PartnerScreen, val case: EndCase? = null, val reviews: Boolean = false) {
        val label get() = "${case?.wire ?: screen.wire}/$reviews"
    }
    private fun closed(case: EndCase, reviews: Boolean = false) = Shown(case.screen, case, reviews)
    private val everyFrame = listOf(false, true).flatMap { r ->
        (PartnerScreen.entries - setOf(PartnerScreen.DateTimedOut, PartnerScreen.DatePartnerAccountGone)).map { Shown(it, null, r) } + EndCase.entries.map { closed(it, r) }
    }

    @Composable
    private fun Draw(s: Shown) = PartnerEndedScreen(s.screen, "Leonie", null, MEET, reviews = s.reviews, endCase = s.case) {}

    private fun rules(): (FitFrame) -> List<Violation> = { f ->
        val found = mutableListOf<Violation>()
        val cta = f.tagged(PROOF_CTA_TAG)
        if (cta == null || f.tagged(PROOF_ROWS_TAG) == null) found += Violation(f.device, f.screen, "the CTA or rows", "NOT DRAWN", "")
        else {
            // Pinned: the CTA is wholly inside the safe area, whatever the rows do.
            if (cta.top < -0.75f || cta.bottom > f.height + 0.75f) {
                found += Violation(f.device, f.screen, "the CTA", "NOT FULLY VISIBLE", "CTA %.1f..%.1f of %.1f usable".format(cta.top, cta.bottom, f.height))
            }
            if (cta.bottom + 6f > f.height + 0.75f) {
                found += Violation(f.device, f.screen, "the CTA", "NOT 6 ABOVE THE FOOT", "CTA ends %.1f of %.1f".format(cta.bottom, f.height))
            }
        }
        f.tapTargets().forEach { (n, r, _) ->
            if (r.width < 43.25f || r.height < 43.25f) found += Violation(f.device, f.screen, n, "TAP AREA UNDER 44DP", "%.1f x %.1fdp".format(r.width, r.height))
        }
        found
    }

    private fun check(shown: Shown) {
        val found = mutableListOf<String>()
        for (scale in scales) for (d in DEVICES) {
            found += measureFit(d, "PartnerEnded/${shown.label} @$scale", scale, 0, extra = rules()) { Draw(shown) }.filterNot { it.advisory }.map { "$it" }
        }
        java.io.File("build/partner-ended-fit-${shown.label.replace('/', '-')}.txt").writeText(found.joinToString("\n"))
        assertTrue("${shown.label} layout problems (${found.size}):\n" + found.take(40).joinToString("\n") { "  $it" }, found.isEmpty())
        val reach = listOf(1f, 2f).flatMap { scale -> unreachableByScroll(375, 667, scale, listOf(PROOF_CTA_TAG)) { Draw(shown) } }
        assertTrue("CTA out of reach: $reach", reach.isEmpty())
    }

    /** Everything needs no scroll at 375 x 667 at 1x type (rows end 14 above the CTA); only Date 08's E may. */
    @Test
    fun `only E scrolls on 375 x 667`() {
        val phone = DEVICES.first { it.width == 375 && it.height == 667 }
        val scrolling = mutableListOf<String>()
        val report = mutableListOf<String>()
        for (s in everyFrame) measureFit(phone, "PartnerEnded/${s.label} scroll", 1f, 0, extra = { f ->
            val cta = f.tagged(PROOF_CTA_TAG)
            val rows = f.tagged(PROOF_ROWS_TAG)
            if (cta == null || rows == null) scrolling += "${s.label}: not drawn"
            else {
                val line = "${s.label}: rows end %.1f, CTA %.1f..%.1f of %.1f".format(rows.bottom, cta.top, cta.bottom, f.height)
                report += line
                if (s.screen != PartnerScreen.EndedUncomfortable && rows.bottom > cta.top - 14f + 0.75f) scrolling += line
            }
            emptyList()
        }) { Draw(s) }
        java.io.File("build/partner-ended-scroll.txt").writeText(report.joinToString("\n"))
        assertTrue("these need a scroll on 375 x 667: $scrolling", scrolling.isEmpty())
    }

    @Test fun `A is clean on every phone at every type size`() = check(Shown(PartnerScreen.EndedNotConfirmed))
    @Test fun `B is clean on every phone at every type size`() = check(Shown(PartnerScreen.EndedDidntFind))
    @Test fun `C is clean on every phone at every type size`() = check(Shown(PartnerScreen.EndedMet))
    @Test fun `D is clean on every phone at every type size`() = check(Shown(PartnerScreen.ConfirmedYou))
    @Test fun `E is clean on every phone at every type size`() = check(Shown(PartnerScreen.EndedUncomfortable))
    @Test fun `C with flow 10 is clean on every phone at every type size`() = check(Shown(PartnerScreen.EndedMet, reviews = true))
    @Test fun `D with flow 10 is clean on every phone at every type size`() = check(Shown(PartnerScreen.ConfirmedYou, reviews = true))
    @Test fun `E with flow 10 is clean on every phone at every type size`() = check(Shown(PartnerScreen.EndedUncomfortable, reviews = true))
    @Test fun `Date 09 A is clean on every phone at every type size`() = check(closed(EndCase.Met))
    @Test fun `Date 09 B is clean on every phone at every type size`() = check(closed(EndCase.Both))
    @Test fun `Date 09 C is clean on every phone at every type size`() = check(closed(EndCase.You))
    @Test fun `Date 09 D is clean on every phone at every type size`() = check(closed(EndCase.Other))
    @Test fun `Date 09 E is clean on every phone at every type size`() = check(closed(EndCase.None))
    @Test fun `Date 12 A is clean on every phone at every type size`() = check(closed(EndCase.GoneBeforeMeet))
    @Test fun `Date 12 B is clean on every phone at every type size`() = check(closed(EndCase.GoneHere))
    @Test fun `Date 12 C is clean on every phone at every type size`() = check(closed(EndCase.GoneNotHere))
    @Test fun `Date 09 A with flow 10 is clean on every phone at every type size`() = check(closed(EndCase.Met, reviews = true))
    @Test fun `Date 09 B with flow 10 is clean on every phone at every type size`() = check(closed(EndCase.Both, reviews = true))
    @Test fun `Date 09 C with flow 10 is clean on every phone at every type size`() = check(closed(EndCase.You, reviews = true))
}
