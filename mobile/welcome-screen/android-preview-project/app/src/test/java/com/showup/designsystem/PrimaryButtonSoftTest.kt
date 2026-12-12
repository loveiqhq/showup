/*
 * PrimaryButtonSoftTest.kt
 * ShowUp · PrimaryButton's Soft variant and its optional border (SHOWUP-212, R2)
 *
 * The kit's `Button variant="soft"`: raised fill, violet label, no shadow; the Date screen's Change meet time pill
 * adds a 1.5 violet hairline, which CSS counts inside the 48.
 */
package com.showup.designsystem

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.width
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.runComposeUiTest
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

@OptIn(ExperimentalTestApi::class)
@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], qualifiers = "w390dp-h844dp-xhdpi")
class PrimaryButtonSoftTest {
    private val hairline = BorderStroke(1.5.dp, Purple.copy(alpha = 0.35f))

    @Test
    fun `Soft at md is 48 tall with the border inside it, and answers a tap`() = runComposeUiTest {
        var taps = 0
        setContent {
            PrimaryButton(
                "Change meet time", { taps++ }, Modifier.testTag("soft"),
                variant = PrimaryButtonVariant.Soft, height = 48.dp, labelSize = 15.sp, horizontalPadding = 22.dp, border = hairline,
            )
        }
        val node = onNodeWithTag("soft").fetchSemanticsNode()
        assertEquals("CSS counts the 1.5 border inside the 48", 48 * 2, node.size.height)
        assertEquals("full width", 390 * 2, node.size.width)
        assertTrue("a 48 touch clears the 44 floor", node.size.height >= 44 * 2)
        onNodeWithTag("soft").performClick()
        assertEquals(1, taps)
    }

    /**
     * A SOURCE-LEVEL pin: the Robolectric window cannot capture pixels here (`captureToImage` times out; the pixel audit
     * does that against Chrome). Soft is the kit's raised fill under a violet label, and draws no glow.
     */
    @Test
    fun `Soft is the raised fill under a violet label with no shadow`() {
        val file = listOf(
            java.io.File("src/main/java/com/showup/designsystem/PrimaryButton.kt"),
            java.io.File("app/src/main/java/com/showup/designsystem/PrimaryButton.kt"),
        ).first { it.exists() }
        val code = file.readLines().filterNot { it.trim().startsWith("//") || it.trim().startsWith("*") || it.trim().startsWith("/*") }.joinToString(" ")
        assertTrue(code.contains("PrimaryButtonVariant.Soft -> Modifier.clip(shape).background(Raised)"))
        assertTrue(code.contains("PrimaryButtonVariant.Soft -> Purple"))
        assertTrue("the hairline is drawn over the edge", code.contains("Modifier.border(border, shape)"))
    }

    @Test
    fun `the border is counted inside the padding, so a hugging button grows by the border on each side`() = runComposeUiTest {
        setContent {
            Column {
                // A fixed label width makes the hugging button's width = label + 2 x (padding + border), which the border affects.
                PrimaryButton(
                    "Change meet time", {}, Modifier.testTag("plain"),
                    variant = PrimaryButtonVariant.Soft, height = 48.dp, labelSize = 15.sp, horizontalPadding = 22.dp,
                    fillWidth = false, labelWidth = 100.dp,
                )
                PrimaryButton(
                    "Change meet time", {}, Modifier.testTag("bordered"),
                    variant = PrimaryButtonVariant.Soft, height = 48.dp, labelSize = 15.sp, horizontalPadding = 22.dp,
                    fillWidth = false, labelWidth = 100.dp, border = hairline,
                )
            }
        }
        val plain = onNodeWithTag("plain").fetchSemanticsNode().size
        val bordered = onNodeWithTag("bordered").fetchSemanticsNode().size
        // xhdpi is 2x: 1.5dp on each side is 6px in all. A border drawn outside the padding would leave the widths equal.
        assertEquals(2 * 2 * 1.5f, (bordered.width - plain.width).toFloat(), 0.5f)
        assertEquals("the height stays the 48 with the border", plain.height, bordered.height)
    }
}
