/*
 * PartnerEndedFitTest.kt
 * ShowUp · Date 08's frames A to E, in the variant that ships and the one flow 10 turns on, and Date 09, on every phone at
 * every type size (SHOWUP-217)
 *
 * Under the shared checks (nothing clipped, 44 dp touch areas) and this ticket's own. Frames A to E are on ProofOutcome, whose
 * CTA is PINNED under the scrolling hero and rows: on every phone at every type size the CTA is wholly inside the safe area
 * and tappable, without scrolling. Date 09 keeps its own layout (CTA below its rows, reachable by scrolling). On 375 x 667 at
 * 1x type, A, B, C, D and Date 09 need no scroll at all; only E may scroll (`no scroll` test below). What E measures is written to
 * build/partner-ended-scroll.txt.
 * One test per payload because this machine reaps a run that renders thousands of frames in one.
 */
package com.showup.fit

import com.showup.date.PartnerScreen
import com.showup.date.partnerend.PARTNER_ENDED_CTA_TAG
import com.showup.date.partnerend.PARTNER_ENDED_ROWS_TAG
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

    private fun ctaTag(screen: PartnerScreen) = if (screen == PartnerScreen.DateTimedOut) PARTNER_ENDED_CTA_TAG else PROOF_CTA_TAG
    private fun rowsTag(screen: PartnerScreen) = if (screen == PartnerScreen.DateTimedOut) PARTNER_ENDED_ROWS_TAG else PROOF_ROWS_TAG

    private fun rules(screen: PartnerScreen): (FitFrame) -> List<Violation> = { f ->
        val found = mutableListOf<Violation>()
        val cta = f.tagged(ctaTag(screen))
        val rows = f.tagged(rowsTag(screen))
        if (cta == null || rows == null) found += Violation(f.device, f.screen, "the CTA or rows", "NOT DRAWN", "")
        else if (screen != PartnerScreen.DateTimedOut) {
            // Pinned: the CTA is wholly inside the safe area, whatever the rows do.
            if (cta.top < -0.75f || cta.bottom > f.height + 0.75f) {
                found += Violation(f.device, f.screen, "the CTA", "NOT FULLY VISIBLE", "CTA %.1f..%.1f of %.1f usable".format(cta.top, cta.bottom, f.height))
            }
            if (cta.bottom + 6f > f.height + 0.75f) {
                found += Violation(f.device, f.screen, "the CTA", "NOT 6 ABOVE THE FOOT", "CTA ends %.1f of %.1f".format(cta.bottom, f.height))
            }
        } else if (cta.top < rows.bottom - 0.75f) {
            found += Violation(f.device, f.screen, "the CTA", "OVER THE ROWS", "rows end %.1f, CTA starts %.1f".format(rows.bottom, cta.top))
        }
        f.tapTargets().forEach { (n, r, _) ->
            if (r.width < 43.25f || r.height < 43.25f) found += Violation(f.device, f.screen, n, "TAP AREA UNDER 44DP", "%.1f x %.1fdp".format(r.width, r.height))
        }
        found
    }

    private fun sweep(screen: PartnerScreen, reviews: Boolean): List<String> {
        val out = mutableListOf<String>()
        for (scale in scales) for (d in DEVICES) {
            out += measureFit(d, "PartnerEnded/${screen.wire}/$reviews @$scale", scale, 0, extra = rules(screen)) {
                PartnerEndedScreen(screen, "Leonie", null, MEET, reviews = reviews) {}
            }.filterNot { it.advisory }.map { "$it" }
        }
        return out
    }

    private fun check(screen: PartnerScreen, reviews: Boolean = false) {
        val found = sweep(screen, reviews)
        java.io.File("build/partner-ended-fit-${screen.wire}-$reviews.txt").writeText(found.joinToString("\n"))
        assertTrue("Date 08 ${screen.wire} (reviews $reviews) layout problems (${found.size}):\n" + found.take(40).joinToString("\n") { "  $it" }, found.isEmpty())
        val reach = mutableListOf<String>()
        for (scale in listOf(1f, 2f)) reach += unreachableByScroll(375, 667, scale, listOf(ctaTag(screen))) {
            PartnerEndedScreen(screen, "Leonie", null, MEET, reviews = reviews) {}
        }
        assertTrue("CTA out of reach: $reach", reach.isEmpty())
    }

    /** A to D and Date 09 need no scroll at 375 x 667 at 1x type (rows end 14 above the CTA); only E may scroll. */
    @Test
    fun `only E scrolls on 375 x 667`() {
        val phone = DEVICES.first { it.width == 375 && it.height == 667 }
        val scrolling = mutableListOf<String>()
        for (s in PartnerScreen.entries) for (reviews in listOf(false, true)) {
            measureFit(phone, "PartnerEnded/${s.wire}/$reviews scroll", 1f, 0, extra = { f ->
                val cta = f.tagged(ctaTag(s))
                val rows = f.tagged(rowsTag(s))
                if (cta == null || rows == null) scrolling += "${s.wire}/$reviews: not drawn"
                else if (s != PartnerScreen.EndedUncomfortable && (if (s == PartnerScreen.DateTimedOut) cta.bottom > f.height + 0.75f else rows.bottom > cta.top - 14f + 0.75f)) {
                    scrolling += "${s.wire}/$reviews: rows end %.1f, CTA starts %.1f".format(rows.bottom, cta.top)
                }
                emptyList()
            }) { PartnerEndedScreen(s, "Leonie", null, MEET, reviews = reviews) {} }
        }
        assertTrue("these need a scroll on 375 x 667: $scrolling", scrolling.isEmpty())
    }

    @Test fun `A is clean on every phone at every type size`() = check(PartnerScreen.EndedNotConfirmed)
    @Test fun `B is clean on every phone at every type size`() = check(PartnerScreen.EndedDidntFind)
    @Test fun `C is clean on every phone at every type size`() = check(PartnerScreen.EndedMet)
    @Test fun `D is clean on every phone at every type size`() = check(PartnerScreen.ConfirmedYou)
    @Test fun `E is clean on every phone at every type size`() = check(PartnerScreen.EndedUncomfortable)
    @Test fun `C with flow 10 is clean on every phone at every type size`() = check(PartnerScreen.EndedMet, reviews = true)
    @Test fun `D with flow 10 is clean on every phone at every type size`() = check(PartnerScreen.ConfirmedYou, reviews = true)
    @Test fun `E with flow 10 is clean on every phone at every type size`() = check(PartnerScreen.EndedUncomfortable, reviews = true)
    @Test fun `Date 09 is clean on every phone at every type size`() = check(PartnerScreen.DateTimedOut)

    /** Measured, not asserted (ruling R-b): the CTA's bottom against the 375 x 667 safe area at 1x type. */
    @Test
    fun `report whether the CTA needs a scroll on 375 x 667`() {
        val phone = DEVICES.first { it.width == 375 && it.height == 667 }
        val lines = PartnerScreen.entries.map { s ->
            var needs = ""
            measureFit(phone, "PartnerEnded/${s.wire} reach", 1f, 0, extra = { f ->
                val cta = f.tagged(ctaTag(s))
                val rows = f.tagged(rowsTag(s))
                needs = if (cta == null || rows == null) "not drawn" else "CTA bottom %.1f of %.1f usable, rows end %.1f, scroll needed: %s".format(cta.bottom, f.height, rows.bottom, rows.bottom > cta.top - 14f + 0.75f)
                emptyList()
            }) { PartnerEndedScreen(s, "Leonie", null, MEET) {} }
            "${s.wire}: $needs"
        }
        java.io.File("build/partner-ended-scroll.txt").writeText(lines.joinToString("\n"))
    }
}
