/*
 * PrimaryButtonFillWidthTest.kt
 * ShowUp · PrimaryButton(fillWidth = false) hugs its content; the default is unchanged (SHOWUP-201)
 */
package com.showup.designsystem

import androidx.compose.foundation.layout.Column
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.onNodeWithTag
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
class PrimaryButtonFillWidthTest {
    @Test
    fun `fillWidth false sizes to the content, the default still fills the width`() = runComposeUiTest {
        setContent {
            Column {
                PrimaryButton("Next card", {}, Modifier.testTag("hug"), horizontalPadding = 22.dp, labelSize = 15.sp, fillWidth = false)
                PrimaryButton("Next card", {}, Modifier.testTag("fill"))
            }
        }
        val hug = onNodeWithTag("hug").fetchSemanticsNode().size.width
        val fill = onNodeWithTag("fill").fetchSemanticsNode().size.width
        assertEquals("the default fills the 390", 390 * 2, fill)
        assertTrue("hugging is narrower ($hug)", hug < fill / 2)
        // Padding both sides plus the label: nothing left over.
        assertTrue("at least the two 22 paddings", hug > 2 * 22 * 2)
    }
}
