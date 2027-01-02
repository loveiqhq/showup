/*
 * ImHereFitTest.kt
 * ShowUp · Date 03, I'm here, on every phone at every type size (SHOWUP-211, Task 5)
 *
 * Every frame of the ticket's table, the dev-only Report entry, the states between the frames and the date location
 * gate (ImHereFitFrames.kt says which and why) on every phone of [DEVICES] and [EDGE_DEVICES] at all seven Android font
 * steps, under the shared checks and the rules ImHereFitFrames.kt lists. Android 11 to 15 are ImHereSdkFitTest's.
 *
 * Split into several tests, as the 193 to 198 sweeps' memory lesson says: this machine reaps a run that renders
 * thousands of frames in one.
 */
package com.showup.fit

import com.showup.imhere.IM_HERE_PRIMARY_TAG
import com.showup.imhere.IM_HERE_QUIET_TAG
import com.showup.imhere.IM_HERE_SCAN_RETRY_TAG
import com.showup.imhere.IM_HERE_SECONDARY_TAG
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
// w1000: the unfolded Fold 7 row is 984 wide; the frame is sized per device either way.
@Config(sdk = [34], qualifiers = "w1000dp-h1200dp-xhdpi")
class ImHereFitTest {

    @Test
    fun `the sweep includes both precision sheets and the closed card exactly once`() {
        val labels = ImHereFit.ALL.map { it().label }
        org.junit.Assert.assertEquals(37, labels.size)
        org.junit.Assert.assertEquals(labels.size, labels.distinct().size)
        assertTrue(labels.containsAll(listOf("approx", "approx-partner", "N-closed", "code-closed")))
        labels.forEach { assertTrue("missing actions for $it", ImHereFit.primary(it).isNotEmpty()) }
    }

    @Test
    fun `A B C, K M and N, the Date screen with its footer, are clean on every phone at every type size`() {
        ImHereFit.report(ImHereFit.sweep(ImHereFit.SCREENS, ImHereFit.SCALES), "imhere-fit-screens.txt")
    }

    @Test
    fun `D to G and I over A are clean on every phone at every type size`() {
        ImHereFit.report(ImHereFit.sweep(ImHereFit.SHEETS_OVER_A, ImHereFit.SCALES), "imhere-fit-sheets-a.txt")
    }

    @Test
    fun `H J L Q and the Report entry are clean on every phone at every type size`() {
        ImHereFit.report(ImHereFit.sweep(ImHereFit.SHEETS_AFTER, ImHereFit.SCALES), "imhere-fit-sheets-after.txt")
    }

    @Test
    fun `O and P, the scanner, are clean on every phone at every type size`() {
        ImHereFit.report(ImHereFit.sweep(ImHereFit.SCANNER, ImHereFit.SCALES), "imhere-fit-scanner.txt")
    }

    @Test
    fun `the date location gate is clean on every phone at every type size`() {
        ImHereFit.report(ImHereFit.sweep(ImHereFit.GATES, ImHereFit.SCALES), "imhere-fit-gate.txt")
    }

    /**
     * Where a sheet is taller than its 88 % cap it scrolls inside its shell, and every one of its buttons must come on
     * screen by that scroll -- driven with `performScrollTo`, not read off the layout -- on the two shortest evidence-class
     * phones, at the default and the largest type. P's Try again likewise, by the scanner's middle.
     */
    @Test
    fun `every sheet's buttons and P's Try again are reachable by scrolling on the short phones`() {
        val found = mutableListOf<String>()
        val short = DEVICES.filter { (it.width == 375 && it.height == 667) || (it.width == 320 && it.height == 686) }
        assertTrue("both short phones are in the list", short.size == 2)
        val buttons = listOf(IM_HERE_PRIMARY_TAG, IM_HERE_SECONDARY_TAG, IM_HERE_QUIET_TAG, IM_HERE_SCAN_RETRY_TAG)
        for (make in ImHereFit.SHEETS_OVER_A + ImHereFit.SHEETS_AFTER + ImHereFit.SCANNER) {
            val label = make().label
            val tags = ImHereFit.primary(label).filter { it in buttons }
            for (d in short) for (scale in listOf(1f, 2f)) {
                found += unreachableByScroll(d.width, d.safeHeight, scale, tags) { make().content() }.map { "$label: $it" }
            }
        }
        assertTrue("I'm here controls out of reach (${found.size}):\n" + found.joinToString("\n") { "  $it" }, found.isEmpty())
    }
}
