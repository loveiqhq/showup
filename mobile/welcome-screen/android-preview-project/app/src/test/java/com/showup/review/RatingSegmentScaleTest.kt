/*
 * RatingSegmentScaleTest.kt
 * ShowUp · the size a segment option's label is drawn at (SHOWUP-203)
 *
 * The numbers are Manrope Bold 14: `On time` is 53.06 dp wide, the option is (width - 32 - 28 - 10 - 12) / 3 wide.
 */
package com.showup.review

import org.junit.Assert.assertEquals
import org.junit.Test

class RatingSegmentScaleTest {
    private fun option(screenWidth: Float) = (screenWidth - 32f - 28f - 10f - 12f) / 3f

    @Test
    fun `at 320 wide and the default type On time shrinks to about 0_967 so it fits one line with the check`() {
        assertEquals(79.33f, option(320f), 0.01f)
        assertEquals(0.967f, segmentLabelScale(option(320f), 53.06f), 0.002f)
    }

    @Test
    fun `at 360 wide the label is untouched, at 1_15 type too, and at 1_3 type it shrinks`() {
        assertEquals(1f, segmentLabelScale(option(360f), 53.06f), 0f)
        assertEquals(1f, segmentLabelScale(option(360f), 53.06f * 1.15f), 0f)
        assertEquals(true, segmentLabelScale(option(360f), 53.06f * 1.3f) < 1f)
    }

    @Test
    fun `the scale never goes below the 0_8 floor, whatever the width or the type`() {
        assertEquals(0.8f, segmentLabelScale(option(320f), 53.06f * 2f), 0f)
        assertEquals(0.8f, segmentLabelScale(10f, 53.06f), 0f)
        assertEquals(0.8f, segmentLabelScale(0f, 53.06f), 0f)
    }

    @Test
    fun `an empty label and a label that exactly fits are untouched`() {
        assertEquals(1f, segmentLabelScale(option(320f), 0f), 0f)
        assertEquals(1f, segmentLabelScale(option(320f), option(320f) - SEGMENT_FIXED_DP), 0f)
    }
}
