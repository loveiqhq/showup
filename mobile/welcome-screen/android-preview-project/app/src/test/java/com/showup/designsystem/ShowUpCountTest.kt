/*
 * ShowUpCountTest.kt
 * ShowUp · the show-up record's pill: the dots and the number, as the reference's `ShowUpCount` (SHOWUP-212, R9)
 *
 * `showUpPill` is the plain rule; the composable is checked for what a screen reader says and for what it
 * must not be yet: a button (the info sheet it would open is Search 01's, not built).
 */
package com.showup.designsystem

import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.runComposeUiTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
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
class ShowUpCountTest {
    @Test
    fun `no counted date is New, whatever the confirmed count says`() {
        assertEquals(ShowUpPill(isNew = true, total = 0, filled = 0), showUpPill(ShowUpRecord(0, 0)))
    }

    @Test
    fun `fewer than five counted dates draw only as many dots as dates`() {
        assertEquals(ShowUpPill(isNew = false, total = 2, filled = 2), showUpPill(ShowUpRecord(2, 2)))
        assertEquals(ShowUpPill(isNew = false, total = 1, filled = 0), showUpPill(ShowUpRecord(0, 1)))
    }

    @Test
    fun `four of five`() {
        assertEquals(ShowUpPill(isNew = false, total = 5, filled = 4), showUpPill(ShowUpRecord(4, 5)))
    }

    @Test
    fun `a total past five clamps to the last five, and the filled never pass the total`() {
        assertEquals(ShowUpPill(isNew = false, total = 5, filled = 5), showUpPill(ShowUpRecord(7, 9)))
        assertEquals(ShowUpPill(isNew = false, total = 3, filled = 3), showUpPill(ShowUpRecord(4, 3)))
    }

    @Test
    fun `a screen reader hears the sentence, once, and the pill is not a button yet`() = runComposeUiTest {
        setContent {
            ShowUpCount(ShowUpRecord(4, 5), ShowUpCountSize.Sm, Modifier.testTag("count"))
            ShowUpCount(ShowUpRecord(0, 0), ShowUpCountSize.Xs, Modifier.testTag("new"))
        }
        val count = onNodeWithTag("count", useUnmergedTree = true).fetchSemanticsNode().config
        assertEquals(listOf("4 of 5 dates confirmed"), count.getOrNull(SemanticsProperties.ContentDescription))
        assertNull("not a button: its info sheet is Search 01's", count.getOrNull(SemanticsProperties.Role))
        assertFalse(count.contains(SemanticsActions.OnClick))
        val new = onNodeWithTag("new", useUnmergedTree = true).fetchSemanticsNode().config
        assertEquals(listOf("New"), new.getOrNull(SemanticsProperties.ContentDescription))
    }

    @Test
    fun `the pill is as tall as the reference draws it, no taller`() = runComposeUiTest {
        setContent {
            ShowUpCount(ShowUpRecord(4, 5), ShowUpCountSize.Sm, Modifier.testTag("sm"))
            ShowUpCount(ShowUpRecord(4, 5), ShowUpCountSize.Xs, Modifier.testTag("xs"))
        }
        // `7 + 14 + 7` at 12 (the info glyph is fs + 2), `4 + 13 + 4` at 11; xhdpi is 2x.
        assertEquals(28 * 2, onNodeWithTag("sm").fetchSemanticsNode().size.height)
        assertEquals(21 * 2, onNodeWithTag("xs").fetchSemanticsNode().size.height)
        assertTrue(onNodeWithTag("sm").fetchSemanticsNode().size.width > 0)
    }
}
