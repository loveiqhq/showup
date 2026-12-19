/*
 * LocationRowsTest.kt
 * ShowUp · Profile 12's benefit rows with addendum 1's fourth row (SHOWUP-216, A6)
 *
 * The fourth row is Philipp's text, character for character (apostrophes typographic, as all product copy); rows 1 to 3 are
 * untouched (the sheet's newer row-2 wording belongs to Profile 12 / Search 04's own update, not this ticket).
 */
package com.showup.profile

import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.text.TextMeasurer
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.runComposeUiTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.io.File

@OptIn(ExperimentalTestApi::class)
@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], qualifiers = "w390dp-h844dp-xhdpi")
class LocationRowsTest {
    private val comment by lazy {
        File("../../../../design_handoff_showup/date/tickets/03-addendum-1-comment.md").readText()
    }

    @Test
    fun `the fourth row's strings are Philipp's text, typographic apostrophes`() {
        assertEquals("Tap I’m here at the meeting point", LocationCopy.ROW4)
        assertEquals("Keep Precise on — you’ll need it to tap I’m here at your date.", LocationCopy.ROW4_SUB)
        assertTrue(comment.contains(LocationCopy.ROW4.replace('’', '\'')))
        assertTrue(comment.contains(LocationCopy.ROW4_SUB.replace('’', '\'')))
        for (s in listOf(LocationCopy.ROW4, LocationCopy.ROW4_SUB)) assertFalse(s.contains('\''))
    }

    @Test
    fun `rows 1 to 3 are unchanged, the fourth follows them with the shield-check`() = runComposeUiTest {
        assertEquals("Set a search radius around your location", LocationCopy.ROW1)
        assertEquals("We pick a fair halfway venue for you both", LocationCopy.ROW2)
        assertEquals("No planning, no home advantage — a busy public spot that's neutral ground for both of you.", LocationCopy.ROW2_SUB)
        assertEquals("Walking directions on the day", LocationCopy.ROW3)
        setContent { ProfileLocationScreen(LocationState.Ask) }
        for (t in listOf(LocationCopy.ROW1, LocationCopy.ROW2, LocationCopy.ROW3, LocationCopy.ROW4, LocationCopy.ROW4_SUB)) {
            onNodeWithText(t).assertExists()
        }
        val tops = (0..3).map { onNodeWithTag(locationRowTag(it, "title"), useUnmergedTree = true).fetchSemanticsNode().boundsInRoot.top }
        assertEquals("rows are in order", tops.sorted(), tops)
        // The sub sits under the fourth title, like row 2's.
        val title = onNodeWithTag(locationRowTag(3, "title"), useUnmergedTree = true).fetchSemanticsNode().boundsInRoot
        val sub = onNodeWithTag(locationRowTag(3, "sub"), useUnmergedTree = true).fetchSemanticsNode().boundsInRoot
        assertTrue(sub.top >= title.bottom)
    }

    @Test
    fun `row 2's sub-line wraps pretty at 390 - no orphan word, the same number of lines`() = runComposeUiTest {
        var measurer: TextMeasurer? = null
        setContent {
            measurer = rememberTextMeasurer()
            ProfileLocationScreen(LocationState.Ask)
        }
        val node = onNodeWithTag(locationRowTag(1, "sub"), useUnmergedTree = true).fetchSemanticsNode()
        val pretty = mutableListOf<TextLayoutResult>().also { node.config[SemanticsActions.GetTextLayoutResult].action!!.invoke(it) }.first()
        // The control: the same text and style laid out plainly in the row's whole width is the audit's orphan.
        val plain = measurer!!.measure(pretty.layoutInput.text, pretty.layoutInput.style, constraints = Constraints(maxWidth = node.size.width))
        assertEquals("the plain wrap ends on `you.` at 390, or this test proves nothing", "you.", lastLine(plain))
        assertTrue("more than one word on the last line, was '${lastLine(pretty)}'", lastLine(pretty).contains(' '))
        assertEquals("pretty never changes the line count", plain.lineCount, pretty.lineCount)
    }

    private fun lastLine(layout: TextLayoutResult): String = layout.lineCount.minus(1).let {
        layout.layoutInput.text.text.substring(layout.getLineStart(it), layout.getLineEnd(it)).trim()
    }

    @Test
    fun `B and C have no rows, so the fourth row is A's alone`() = runComposeUiTest {
        setContent { ProfileLocationScreen(LocationState.Denied) }
        assertFalse(
            runCatching { onNodeWithText(LocationCopy.ROW4).assertExists() }.isSuccess,
        )
    }
}
