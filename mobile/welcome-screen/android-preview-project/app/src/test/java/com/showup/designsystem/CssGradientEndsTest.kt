package com.showup.designsystem

import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Test
import kotlin.math.sqrt

class CssGradientEndsTest {
    @Test
    fun `135 degrees on a square ends exactly on the corners`() {
        val (from, to) = cssGradientEnds(Size(100f, 100f), 135f)
        assertEquals(0f, from.x, 0.01f); assertEquals(0f, from.y, 0.01f)
        assertEquals(100f, to.x, 0.01f); assertEquals(100f, to.y, 0.01f)
    }

    @Test
    fun `135 degrees on a 136 by 48 pill is not corner to corner and follows the CSS formula`() {
        val size = Size(136f, 48f)
        val (from, to) = cssGradientEnds(size, 135f)
        // CSS: half the gradient line = (w * |sin a| + h * |cos a|) / 2, along the unit vector (sin a, -cos a).
        val d = (1 / sqrt(2.0)).toFloat()
        val half = (136f * d + 48f * d) / 2f
        assertEquals(68f - d * half, from.x, 0.01f); assertEquals(24f - d * half, from.y, 0.01f)
        assertEquals(68f + d * half, to.x, 0.01f); assertEquals(24f + d * half, to.y, 0.01f)
        assertNotEquals(Offset(0f, 0f), from)
        assertNotEquals(Offset(136f, 48f), to)
    }

    @Test
    fun `a boxHeight larger than the drawing gives the box's line, not the drawing's`() {
        val (_, to) = cssGradientEnds(Size(100f, 40f), 180f, boxHeight = 80f)
        assertEquals(50f, to.x, 0.01f); assertEquals(80f, to.y, 0.01f)
    }
}
