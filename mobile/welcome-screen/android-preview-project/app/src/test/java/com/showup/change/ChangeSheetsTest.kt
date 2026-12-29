/*
 * ChangeSheetsTest.kt
 * ShowUp · the time picker (SHOWUP-196, 221, Date 05 A and K)
 *
 * Each asserts the ticket's copy exactly, as the screen draws it: the strings are the contract, and the
 * verifier that quotes the ticket reads the same ones.
 */
package com.showup.change

import androidx.compose.runtime.getValue
import androidx.compose.runtime.setValue
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.runComposeUiTest
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.time.Instant
import java.time.ZoneId

@OptIn(ExperimentalTestApi::class)
@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], qualifiers = "w390dp-h844dp-xhdpi")
class ChangeSheetsTest {
    private val berlin = ZoneId.of("Europe/Berlin")
    private val meet = Instant.parse("2026-11-17T18:00:00Z") // 19:00 in Berlin
    private val slots = listOf("2026-11-17T18:15:00Z", "2026-11-17T18:30:00Z", "2026-11-17T18:45:00Z", "2026-11-17T19:00:00Z", "2026-11-17T21:00:00Z")
        .map(Instant::parse)

    private val ctx = ChangeSheetContext(name = "Leonie", bindingTime = meet, slots = slots, zone = berlin)

    private fun ui(block: ChangePickerUi.() -> ChangePickerUi = { this }) =
        ChangePickerUi(entry = ChangeEntry.CoordinateTile).block()

    private val note = "19:00 stays unless Leonie agrees by 18:15."

    // ── A ────────────────────────────────────────────────────────────────────

    @Test
    fun `A reads the ticket's copy, the slots as local times, and a disabled Pick a time`() = runComposeUiTest {
        setContent { ChangePickerScreen(ctx, ui(), onSelect = {}, onSuggest = {}, onCancel = {}) }
        onNodeWithText("Suggest a new time").assertExists()
        onNodeWithText("Your current meet time: 19:00").assertExists()
        onNodeWithText("Choose a time within Leonie's availability. Latest possible meet time: 22:00.").assertExists()
        onNodeWithText("Leonie has to agree by 18:15, so you both still arrive on time. If not, 19:00 stays.").assertExists()
        for (t in listOf("19:15", "19:30", "19:45", "20:00", "22:00")) onNodeWithText(t).assertExists()
        onNodeWithText(note).assertExists()
        onNodeWithTag(CHANGE_PRIMARY_TAG).assertIsNotEnabled()
        onNodeWithText("Pick a time").assertExists()
        onNodeWithText("Cancel").assertExists()
        onAllNodesWithText("no-show", substring = true).assertCountEquals(0)
        onAllNodesWithText("binding", substring = true).assertCountEquals(0)
    }

    @Test
    fun `A with a slot selected offers Suggest and that slot, and a tap on a slot reports it`() = runComposeUiTest {
        val picked = mutableListOf<Instant>()
        var suggested = 0
        setContent {
            ChangePickerScreen(ctx, ui() { copy(slot = slots[1]) }, onSelect = { picked += it }, onSuggest = { suggested++ }, onCancel = {})
        }
        onNodeWithText("Suggest 19:30").assertExists()
        onNodeWithTag(CHANGE_PRIMARY_TAG).assertIsEnabled().performClick()
        assertEquals(1, suggested)
        onNodeWithText("19:45").performClick()
        assertEquals(listOf(slots[2]), picked)
    }

    @Test
    fun `Cancel closes, and a send in flight makes both buttons inert`() = runComposeUiTest {
        var cancelled = 0
        var suggested = 0
        var busy by androidx.compose.runtime.mutableStateOf(false)
        setContent {
            ChangePickerScreen(ctx, ui() { copy(slot = slots[1], sending = busy) }, onSelect = {}, onSuggest = { suggested++ }, onCancel = { cancelled++ })
        }
        onNodeWithTag(CHANGE_CANCEL_TAG).performClick()
        assertEquals(1, cancelled)
        busy = true
        waitForIdle()
        onNodeWithTag(CHANGE_PRIMARY_TAG).performClick()
        onNodeWithTag(CHANGE_CANCEL_TAG).performClick()
        assertEquals(0, suggested)
        assertEquals(1, cancelled)
    }

    // ── K ────────────────────────────────────────────────────────────────────

    @Test
    fun `K keeps the selection, replaces the binding note with the error and Suggest retries`() = runComposeUiTest {
        var suggested = 0
        setContent {
            ChangePickerScreen(ctx, ui() { copy(slot = slots[1], sendFailed = true) }, onSelect = {}, onSuggest = { suggested++ }, onCancel = {})
        }
        onNodeWithText("Couldn't send your suggestion. Check your connection and try again.").assertExists()
        onAllNodesWithText(note).assertCountEquals(0)
        onNodeWithText("Suggest 19:30").assertExists()
        onNodeWithTag(CHANGE_PRIMARY_TAG).performClick()
        assertEquals(1, suggested)
    }
}
