/*
 * ImHereSdkFitTest.kt
 * ShowUp · Date 03, I'm here, on every Android from 11 to 15 (SHOWUP-211, Task 5)
 *
 * ImHereFitTest's frames and rules on Android 11, 12, 12L, 13 and 15 (14 is ImHereFitTest's own, 16 is past this
 * Robolectric) at the default and the largest type, on every phone: text and drawing differ between Android versions,
 * layouts must not. Its own class, not a test in ImHereFitTest, so the five sandboxes do not share a JVM with that
 * class's seven-scale sweep (`forkEvery(4)` counts classes).
 */
package com.showup.fit

import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [30, 31, 32, 33, 35], qualifiers = "w1000dp-h1200dp-xhdpi")
class ImHereSdkFitTest {
    @Test
    fun `every I'm here frame is clean on every Android from 11 to 15`() {
        ImHereFit.report(ImHereFit.sweep(ImHereFit.ALL, listOf(1f, 2f)), "imhere-fit-sdk-${android.os.Build.VERSION.SDK_INT}.txt")
    }
}
