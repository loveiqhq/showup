/*
 * ModalShellBlurTest.kt
 * ShowUp · the one backdrop blur every ModalShell screen shares (SHOWUP-216 motion audit)
 *
 * Four screens each animated the blur on their own tween, three of them on Compose's default curve, and every one
 * faded it out for 360 ms after the sheet and its scrim had already gone. What is pinned: the rise is the sheet's own
 * (fast on the house curve, done by 360), the blur is gone in the frame the sheet goes, and with animations off it is
 * simply there. Robolectric draws no RenderEffect, so the fraction is read, not the pixels.
 */
package com.showup.designsystem

import android.provider.Settings
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshots.Snapshot
import androidx.compose.ui.test.junit4.createComposeRule
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
class ModalShellBlurTest {

    @get:Rule
    val compose = createComposeRule()

    /** A paused clock does not apply a write on its own: written on the UI thread and announced, as AnimatedContentReuseTest does. */
    private fun write(change: () -> Unit) = compose.runOnUiThread {
        change()
        Snapshot.sendApplyNotifications()
    }

    @Test
    fun `rises on the house curve over the sheet's 360, and is gone in the frame the sheet goes`() {
        var shown by mutableStateOf(false)
        var fraction = -1f
        compose.mainClock.autoAdvance = false
        compose.setContent { fraction = modalShellBlur(shown) }
        compose.mainClock.advanceTimeByFrame()
        assertEquals(0f, fraction)

        write { shown = true }
        compose.mainClock.advanceTimeByFrame()
        compose.mainClock.advanceTimeBy(48)
        // 32 to 64 ms in: ShowUpEasing is already about half way (0.38 to 0.58); Compose's default curve would be
        // under 0.1 and linear under 0.2.
        assertTrue("early in the rise on the house curve, was $fraction", fraction > 0.3f && fraction < 0.95f)
        compose.mainClock.advanceTimeBy(Motion.SHEET.toLong())
        assertEquals(1f, fraction)

        write { shown = false }
        compose.mainClock.advanceTimeByFrame()
        assertEquals("gone with the sheet, not faded after it", 0f, fraction)

        // The next rise starts from nothing, not from where a fade-out had got to (the 0 ms snap runs on the next frame).
        compose.mainClock.advanceTimeByFrame()
        write { shown = true }
        compose.mainClock.advanceTimeByFrame()
        assertTrue("starts again from 0, was $fraction", fraction < 0.6f)
    }

    @Test
    fun `with animations off the blur is simply there, and simply gone`() {
        val resolver = RuntimeEnvironment.getApplication().contentResolver
        val before = Settings.Global.getFloat(resolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f)
        Settings.Global.putFloat(resolver, Settings.Global.ANIMATOR_DURATION_SCALE, 0f)
        try {
            var shown by mutableStateOf(false)
            var fraction = -1f
            compose.mainClock.autoAdvance = false
            compose.setContent { fraction = modalShellBlur(shown) }
            compose.mainClock.advanceTimeByFrame()
            assertEquals(0f, fraction)
            write { shown = true }
            compose.mainClock.advanceTimeByFrame()
            assertEquals(1f, fraction)
            write { shown = false }
            compose.mainClock.advanceTimeByFrame()
            assertEquals(0f, fraction)
        } finally {
            Settings.Global.putFloat(resolver, Settings.Global.ANIMATOR_DURATION_SCALE, before)
        }
    }
}
