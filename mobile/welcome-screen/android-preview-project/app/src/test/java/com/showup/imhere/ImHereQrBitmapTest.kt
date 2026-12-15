/*
 * ImHereQrBitmapTest.kt
 * ShowUp · the code drawn as an Android bitmap reads back as the token (SHOWUP-211)
 *
 * Robolectric with native graphics, so the bitmap is a real one: generate → bitmap → its pixels → luminance → decode.
 */
package com.showup.imhere

import android.graphics.Bitmap
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
@GraphicsMode(GraphicsMode.Mode.NATIVE)
class ImHereQrBitmapTest {

    @Test
    fun `the bitmap is the size asked, and its pixels read back as the token`() {
        val token = sampleToken(11)
        // 196 dp at xxhdpi (3x) is 588 px.
        val bitmap = ImHereQr.bitmap(ImHereQr.encode(token), 588, quietModules = 3, dark = INK, light = WHITE)
        assertEquals(588, bitmap.width)
        assertEquals(588, bitmap.height)
        assertEquals(Bitmap.Config.ARGB_8888, bitmap.config)
        val pixels = IntArray(588 * 588)
        bitmap.getPixels(pixels, 0, 588, 0, 0, 588, 588)
        assertEquals(token, ImHereQr.decode(luminance(pixels, 588, 588)))
    }
}
