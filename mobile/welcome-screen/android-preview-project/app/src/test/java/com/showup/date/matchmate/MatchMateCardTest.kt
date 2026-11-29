/*
 * MatchMateCardTest.kt
 * ShowUp · the ice-breaker card, measured (SHOWUP-201, R4)
 */
package com.showup.date.matchmate

import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.assertHeightIsEqualTo
import androidx.compose.ui.test.assertTextEquals
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.runComposeUiTest
import androidx.compose.ui.unit.dp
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
class MatchMateCardTest {
    private val short = MatchMateSamples.SHORT.text
    private val longest = MatchMateSamples.LONGEST.text

    @Test
    fun `the eyebrow, the title and the question read as the ticket says, with no quotes added`() = runComposeUiTest {
        setContent { MatchMateCard(short, onNext = {}) }
        onNodeWithTag(MATCH_MATE_EYEBROW_TAG).assertTextEquals("MATCH MATE")
        onNodeWithTag(MATCH_MATE_TITLE_TAG).assertTextEquals("Ice breakers")
        onNodeWithTag(MATCH_MATE_QUESTION_TAG).assertTextEquals(short)
        onNodeWithText("\"$short\"").assertDoesNotExist()
    }

    @Test
    fun `Next card is the only click action, 48 high, and wraps its content`() = runComposeUiTest {
        var taps = 0
        setContent { MatchMateCard(short, onNext = { taps++ }) }
        onAllNodes(hasClickAction()).assertCountEquals(1)
        onNodeWithTag(MATCH_MATE_BUTTON_TAG).assertHeightIsEqualTo(48.dp)
        onNodeWithText("Next card").assertExists()
        val button = onNodeWithTag(MATCH_MATE_BUTTON_TAG).fetchSemanticsNode().size.width
        val panel = onNodeWithTag(MATCH_MATE_PANEL_TAG).fetchSemanticsNode().size.width
        assertTrue("hugs its content, not full width ($button of $panel)", button < panel / 2)
        onNodeWithTag(MATCH_MATE_BUTTON_TAG).performClick()
        assertEquals(1, taps)
    }

    @Test
    fun `a one-line question keeps the 86 minimum`() = runComposeUiTest {
        setContent { MatchMateCard(short, onNext = {}) }
        onNodeWithTag(MATCH_MATE_QUESTION_TAG).assertHeightIsEqualTo(86.dp)
    }

    @Test
    @Config(qualifiers = "w320dp-h686dp-xhdpi")
    fun `the longest question at 320 is not clipped and the panel grows`() = runComposeUiTest {
        setContent { MatchMateCard(longest, onNext = {}) }
        val q = onNodeWithTag(MATCH_MATE_QUESTION_TAG).fetchSemanticsNode().boundsInRoot
        val panel = onNodeWithTag(MATCH_MATE_PANEL_TAG).fetchSemanticsNode().boundsInRoot
        val density = 2f // xhdpi
        assertTrue("question inside the panel", q.top >= panel.top && q.bottom <= panel.bottom && q.left >= panel.left && q.right <= panel.right)
        assertTrue("question is taller than the 86 minimum (${q.height / density})", q.height > 86 * density)
        // 18 + question + 16 + 48 + 18: the panel is the content, not a fixed height.
        assertEquals((18 + 16 + 48 + 18) * density + q.height, panel.height, 1f)
    }

    @Test
    fun `the card is tagged part by part for the pixel probe`() = runComposeUiTest {
        setContent { MatchMateCard(short, onNext = {}) }
        listOf(MATCH_MATE_CARD_TAG, MATCH_MATE_EYEBROW_TAG, MATCH_MATE_TITLE_TAG, MATCH_MATE_PANEL_TAG, MATCH_MATE_QUESTION_TAG, MATCH_MATE_BUTTON_TAG)
            .forEach { onNodeWithTag(it).assertExists() }
    }
}
