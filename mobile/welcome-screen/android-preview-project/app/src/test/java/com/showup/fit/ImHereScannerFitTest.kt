/*
 * ImHereScannerFitTest.kt
 * ShowUp · Date 03's scanner, O and P, on every phone at the default and the largest type (SHOWUP-211, fix round 1 I1)
 *
 * P is the frame the review found broken: the reference's 250 viewfinder, P's box and `Try again` do not fit a short
 * phone at 200 % type, and the column squeezed `Try again` to nothing. The viewfinder is now the flexible element. Under
 * the shared checks (nothing clipped, 44 dp touch areas), this ticket's own:
 *
 *  - `Try again` is drawn on every phone, at every size, and is reachable (by the middle's scroll where even the
 *    smallest frame leaves too little room) on the two phones the review measured, 375 x 667 and 320 x 686;
 *  - the viewfinder is the reference's 250 at the default type on every phone, and never under 160.
 *
 * The rest of A to Q's fit is Task 5's sweep.
 */
package com.showup.fit

import com.showup.imhere.IM_HERE_SCAN_RETRY_TAG
import com.showup.imhere.IM_HERE_VIEWFINDER_TAG
import com.showup.imhere.ImHereScanner
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], qualifiers = "w1000dp-h1200dp-xhdpi")
class ImHereScannerFitTest {
    private val scales = listOf(1f, 2f)

    private fun rules(error: Boolean, scale: Float): (FitFrame) -> List<Violation> = { f ->
        val found = mutableListOf<Violation>()
        val frame = f.tagged(IM_HERE_VIEWFINDER_TAG)
        if (frame == null) {
            found += Violation(f.device, f.screen, "the viewfinder", "NOT DRAWN", "")
        } else {
            if (frame.width < 159.25f) found += Violation(f.device, f.screen, "the viewfinder", "UNDER 160", "%.1f".format(frame.width))
            if (scale == 1f && kotlin.math.abs(frame.width - 250f) > 0.75f) {
                found += Violation(f.device, f.screen, "the viewfinder", "NOT THE REFERENCE'S 250", "%.1f".format(frame.width))
            }
        }
        if (error) {
            val retry = f.tagged(IM_HERE_SCAN_RETRY_TAG)
            if (retry == null || retry.height < 43.25f) found += Violation(f.device, f.screen, "Try again", "NOT DRAWN", "${retry?.height}")
        }
        f.tapTargets().forEach { (n, r, _) ->
            if (r.width < 43.25f || r.height < 43.25f) found += Violation(f.device, f.screen, n, "TAP AREA UNDER 44DP", "%.1f x %.1fdp".format(r.width, r.height))
        }
        found
    }

    private fun check(error: Boolean) {
        val label = if (error) "P" else "O"
        val found = mutableListOf<String>()
        for (scale in scales) for (d in DEVICES) {
            found += measureFit(d, "ImHere/$label @$scale", scale, 0, extra = rules(error, scale)) {
                ImHereScanner("Leonie", error = error, onCancel = {}, onRetry = {})
            }.filterNot { it.advisory }.map { "$it" }
        }
        java.io.File("build/imhere-scanner-fit-$label.txt").writeText(found.joinToString("\n"))
        assertTrue("scanner $label layout problems (${found.size}):\n" + found.take(40).joinToString("\n") { "  $it" }, found.isEmpty())
    }

    @Test fun `O is clean on every phone at the default and the largest type`() = check(error = false)

    @Test fun `P is clean on every phone at the default and the largest type`() = check(error = true)

    @Test
    fun `P's Try again is reachable on 375 x 667 and 320 x 686 at the largest type`() {
        val reach = mutableListOf<String>()
        for (d in DEVICES.filter { (it.width == 375 && it.height == 667) || (it.width == 320 && it.height == 686) }) {
            for (scale in scales) reach += unreachableByScroll(d.width, d.safeHeight, scale, listOf(IM_HERE_SCAN_RETRY_TAG)) {
                ImHereScanner("Leonie", error = true, onCancel = {}, onRetry = {})
            }
        }
        assertTrue("Try again out of reach: $reach", reach.isEmpty())
    }
}
