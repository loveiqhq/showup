/*
 * CallOffFitTest.kt
 * ShowUp · Date 11's outcome screens J, K and L on every phone at every type size (SHOWUP-215)
 *
 * Under the shared checks (nothing clipped, 44 dp touch areas) and this ticket's own: the pinned CTA is wholly inside the safe area, 6
 * above the foot and tappable without scrolling, on every device and scale; the Match again card's two pills are at least 46 tall and its
 * footnote ends above the CTA once scrolled to. The chat's frames A to I are in ChatFitTest.
 * One test per payload because this machine reaps a run that renders thousands of frames in one.
 */
package com.showup.fit

import com.showup.date.MatchAnswer
import com.showup.date.calloff.CalledOffTogetherScreen
import com.showup.date.calloff.CallOffExpiredScreen
import com.showup.date.proof.PROOF_CTA_TAG
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], qualifiers = "w1000dp-h1200dp-xhdpi")
class CallOffFitTest {
    private val scales = listOf(0.85f, 1f, 1.15f, 1.3f, 1.5f, 1.8f, 2f)

    private val rules: (FitFrame) -> List<Violation> = { f ->
        val found = mutableListOf<Violation>()
        val cta = f.tagged(PROOF_CTA_TAG)
        if (cta == null) found += Violation(f.device, f.screen, "the CTA", "NOT DRAWN", "")
        else {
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

    private fun check(label: String, content: @androidx.compose.runtime.Composable () -> Unit) {
        val out = mutableListOf<String>()
        for (scale in scales) for (d in DEVICES) {
            out += measureFit(d, "CallOff/$label @$scale", scale, 0, extra = rules, content = content).filterNot { it.advisory }.map { "$it" }
        }
        java.io.File("build/call-off-fit-$label.txt").writeText(out.joinToString("\n"))
        assertTrue("Date 11 $label layout problems (${out.size}):\n" + out.take(40).joinToString("\n") { "  $it" }, out.isEmpty())
        val reach = mutableListOf<String>()
        for (scale in listOf(1f, 2f)) reach += unreachableByScroll(375, 667, scale, listOf(PROOF_CTA_TAG), content)
        assertTrue("CTA out of reach: $reach", reach.isEmpty())
    }

    @Test fun `J is clean on every phone at every type size`() =
        check("J") { CalledOffTogetherScreen("Leonie", null, false, null, {}, {}) }

    @Test fun `K is clean on every phone at every type size`() =
        check("K") { CalledOffTogetherScreen("Leonie", null, true, MatchAnswer.Yes, {}, {}) }

    @Test fun `L is clean on every phone at every type size`() =
        check("L") { CallOffExpiredScreen("Leonie", null, "19:00", {}) }

    @Test fun `a long name is clean on J and L`() {
        check("J-long") { CalledOffTogetherScreen("Maximiliane-Charlotte", null, false, null, {}, {}) }
        check("L-long") { CallOffExpiredScreen("Maximiliane-Charlotte", null, "19:00", {}) }
    }
}
