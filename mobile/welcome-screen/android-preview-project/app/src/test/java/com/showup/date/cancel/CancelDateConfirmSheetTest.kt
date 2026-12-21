/*
 * CancelDateConfirmSheetTest.kt
 * ShowUp · Date 07's frames: the ticket's copy exactly and in order for A to E, the solution box drawing only what is
 * on offer, the message field and its counter, the disabled Cancel my date, the error box above the choices, the
 * link at the end of the Date screen's scroll, and F, G and H on the shared outcome component (SHOWUP-214)
 */
package com.showup.date.cancel

import com.showup.designsystem.ShowUpRecord

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.size
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.layout.positionInRoot
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.SemanticsNodeInteraction
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTextInput
import androidx.compose.ui.test.runComposeUiTest
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.toSize
import com.showup.change.DateChange
import com.showup.date.ActiveDate
import com.showup.date.DATE_CANCEL_TAG
import com.showup.date.DATE_MATCH_MATE_TAG
import com.showup.date.DateMatch
import com.showup.date.DatePlace
import com.showup.date.DateScreen
import com.showup.date.DateUi
import com.showup.date.end.END_ERROR_TAG
import com.showup.date.proof.PROOF_CTA_TAG
import com.showup.date.proof.PROOF_ROW_TAG
import com.showup.imhere.hereAt
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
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
class CancelDateConfirmSheetTest {
    private val berlin = ZoneId.of("Europe/Berlin")
    private val meet = Instant.parse("2026-11-21T18:00:00Z") // 19:00 in Berlin
    private val early = meet.minusSeconds(3 * 3600)
    private val note = "I'm so sorry, something came up tonight."

    private fun date(chatOpen: Boolean = false, slots: Int = 1, checkedIn: Boolean = false) = ActiveDate(
        id = "d1", meetAt = meet, meetDay = "today", unlockAt = meet.minusSeconds(90 * 60), coordinateOpen = chatOpen,
        place = DatePlace("Cafe Krone", null),
        match = DateMatch("u2", "Leonie", 28, null, 1, null, ShowUpRecord(4, 5)),
        motivationYou = null, motivationThem = null, sharedVibes = emptyList(), sharedInterests = emptyList(),
        unread = null, chatTutorialSeen = true, endsEnabled = true, imHere = hereAt(meet, you = checkedIn),
        change = DateChange(meet.minusSeconds(45 * 60), true, List(slots) { meet.plusSeconds(900L * (it + 1)) }, null, null, emptyList()),
    )

    private fun ui(
        chatOpen: Boolean = false,
        now: Instant = early,
        note: String = "",
        failed: Boolean = false,
        cancelling: Boolean = false,
        slots: Int = 1,
    ) = CancelUi(open = true, note = note, failed = failed, cancelling = cancelling, date = date(chatOpen, slots), now = now)

    private fun androidx.compose.ui.test.ComposeUiTest.show(ui: CancelUi, actions: CancelActions = CancelActions()) =
        setContent { CancelDateSheetHost(ui, berlin, actions) }

    private fun androidx.compose.ui.test.ComposeUiTest.assertText(vararg texts: String) = texts.forEach { onNodeWithText(it, substring = true).assertExists() }

    /** The node's laid-out box, not clipped to what the scrolling sheet shows: the sheet is taller than the phone. */
    private fun SemanticsNodeInteraction.bounds(): Rect = fetchSemanticsNode().let { Rect(it.positionInRoot, it.size.toSize()) }

    private fun SemanticsNodeInteraction.tap() {
        performScrollTo()
        performClick()
    }

    /** Every drawn text joined, for a headline the balancer may have set on more than one line. */
    private fun androidx.compose.ui.test.ComposeUiTest.allText(): String =
        onAllNodes(SemanticsMatcher.keyIsDefined(SemanticsProperties.Text)).fetchSemanticsNodes()
            .flatMap { it.config[SemanticsProperties.Text] }.joinToString(" ") { it.text }.replace('\u00A0', ' ').replace(Regex("\\s+"), " ")

    /** The field's state for a screen reader: the counter (`n of 300 characters`). Not a content description, which would replace the typed text. */
    private fun androidx.compose.ui.test.ComposeUiTest.fieldDescription(): String =
        onNodeWithTag(CANCEL_NOTE_FIELD_TAG).fetchSemanticsNode().config[SemanticsProperties.StateDescription]

    private fun androidx.compose.ui.test.ComposeUiTest.gone(tag: String) = onAllNodesWithTag(tag).assertCountEquals(0)

    // ── A: the sheet, chat not open yet ──────────────────────────────────────────────────────

    @Test
    fun `A reads the ticket's copy in the ticket's order`() = runComposeUiTest {
        show(ui())
        assertText(
            "Tonight · 19:00 · Cafe Krone", "Leonie is counting on you.",
            "Leonie cleared the evening and is looking forward to meeting you. Cancelling lands on Leonie's side of the screen.",
            "Almost every date leaves you glad you went. The hard part is only the front door.",
            "Leonie chose you out of everyone. That's rare — showing up honours it.",
            "You'll go to sleep proud you stayed real and kept your word.",
            "Sometimes life happens — find a solution with Leonie!",
            "Would a later time work? Request it — if Leonie agrees, your date goes ahead.",
            "Change meet time",
            "Counts as one of your last 5 dates, not confirmed.",
            "Tell Leonie why",
            "Required, at least 20 characters. Leonie sees this message with your cancellation.",
            "Keep my date", "Cancel my date",
            "This can't be undone — your date is off and you and Leonie won't see each other in Search again.",
        )
        // The counter is the field's own description for a screen reader, and drawn beside it.
        assertTrue(fieldDescription(), fieldDescription().contains("0 of 300 characters"))
        onAllNodesWithTag(CANCEL_REASON_TAG).assertCountEquals(3)
        gone(CANCEL_MESSAGE_TAG)
        val order = listOf(
            CANCEL_PORTRAIT_TAG, CANCEL_HEADLINE_TAG, CANCEL_SOLUTION_TAG, CANCEL_COUNT_TAG, CANCEL_NOTE_TAG, CANCEL_KEEP_TAG, CANCEL_CONFIRM_TAG, CANCEL_WARNING_TAG,
        ).map { onNodeWithTag(it).bounds().top }
        assertEquals(order.sorted(), order)
    }

    @Test
    fun `retired copy is nowhere on the sheet`() = runComposeUiTest {
        show(ui(chatOpen = true))
        for (retired in listOf("Show-up Rate", "penalty", "Cancel this date", "Don't cancel my date", "Cancel anyway", "instead", "Change location", "requested. Waiting")) {
            onAllNodesWithText(retired, substring = true).assertCountEquals(0)
        }
    }

    @Test
    fun `the portrait is 244 tall`() = runComposeUiTest {
        show(ui())
        assertEquals(with(density) { 244.dp.toPx() }, onNodeWithTag(CANCEL_PORTRAIT_TAG).bounds().height, 1f)
    }

    @Test
    fun `the tile, Keep and the field send their taps`() = runComposeUiTest {
        var tile = 0
        var keep = 0
        val typed = mutableListOf<String>()
        show(ui(), CancelActions(onKeep = { keep++ }, onTile = { tile++ }, onNote = { typed += it }))
        onNodeWithTag(CANCEL_TILE_TAG).tap()
        onNodeWithTag(CANCEL_KEEP_TAG).tap()
        onNodeWithTag(CANCEL_NOTE_FIELD_TAG).performScrollTo().performTextInput("hello")
        assertEquals(1, tile)
        assertEquals(1, keep)
        assertEquals(listOf("hello"), typed)
    }

    @Test
    fun `the tile is drawn only while a time change is possible`() = runComposeUiTest {
        show(ui(slots = 0, chatOpen = false))
        gone(CANCEL_TILE_TAG)
    }

    // ── B: a message written ─────────────────────────────────────────────────────────────────

    @Test
    fun `Cancel my date is disabled below 20 trimmed characters and enabled from 20`() = runComposeUiTest {
        var cancel = 0
        show(ui(note = "a".repeat(19) + "   "), CancelActions(onCancel = { cancel++ }))
        onNodeWithTag(CANCEL_CONFIRM_TAG).performScrollTo().assertIsNotEnabled()
        onNodeWithTag(CANCEL_CONFIRM_TAG).performClick()
        assertEquals(0, cancel)
    }

    @Test
    fun `Cancel my date sends its tap with a long enough message`() = runComposeUiTest {
        var cancel = 0
        show(ui(note = note), CancelActions(onCancel = { cancel++ }))
        onNodeWithTag(CANCEL_CONFIRM_TAG).performScrollTo().assertIsEnabled()
        onNodeWithTag(CANCEL_CONFIRM_TAG).performClick()
        assertEquals(1, cancel)
    }

    @Test
    fun `the field keeps the typed text for a screen reader - no content description over it`() = runComposeUiTest {
        show(ui(note = note))
        val config = onNodeWithTag(CANCEL_NOTE_FIELD_TAG).fetchSemanticsNode().config
        assertTrue(config.contains(SemanticsProperties.EditableText))
        assertEquals(note, config[SemanticsProperties.EditableText].text)
        assertTrue(!config.contains(SemanticsProperties.ContentDescription))
    }

    @Test
    fun `the counter reads the raw length over 300`() = runComposeUiTest {
        show(ui(note = "  $note"))
        assertTrue(fieldDescription(), fieldDescription().contains("${note.length + 2} of 300 characters"))
    }

    // ── C: chat open ─────────────────────────────────────────────────────────────────────────

    @Test
    fun `C adds Message and its line after the tile, and it opens the chat`() = runComposeUiTest {
        var message = 0
        show(ui(chatOpen = true), CancelActions(onMessage = { message++ }))
        assertText("Talk to Leonie first — if you both agree, it won't count for either of you.", "Message Leonie")
        onNodeWithTag(CANCEL_MESSAGE_TAG).tap()
        assertEquals(1, message)
        assertTrue(onNodeWithTag(CANCEL_TILE_TAG).bounds().bottom <= onNodeWithTag(CANCEL_TALK_TAG).bounds().top)
        assertTrue(onNodeWithTag(CANCEL_MESSAGE_TAG).bounds().bottom <= onNodeWithTag(CANCEL_COUNT_TAG).bounds().top)
    }

    // ── D: from meet minus 0:45 ──────────────────────────────────────────────────────────────

    @Test
    fun `D drops the body line and the tile and keeps Message`() = runComposeUiTest {
        show(ui(chatOpen = true, now = meet.minusSeconds(25 * 60)))
        assertText("Sometimes life happens — find a solution with Leonie!", "Message Leonie")
        gone(CANCEL_SOLUTION_BODY_TAG)
        gone(CANCEL_TILE_TAG)
        assertText("Keep my date", "Cancel my date")
    }

    @Test
    fun `no tile and no chat draws no solution box at all`() = runComposeUiTest {
        // Past the tile's cutoff, the real chat is always open (meet - 1:30 is earlier), so this state is drawn with a
        // date whose chat opens at the meet time itself: the box's own rule, not a state a real date reaches.
        val base = ui(chatOpen = false, now = meet.minusSeconds(25 * 60))
        show(base.copy(date = base.date!!.copy(unlockAt = meet)))
        gone(CANCEL_SOLUTION_TAG)
        gone(CANCEL_TILE_TAG)
        gone(CANCEL_MESSAGE_TAG)
        assertText("Counts as one of your last 5 dates, not confirmed.", "Tell Leonie why")
    }

    // ── E ────────────────────────────────────────────────────────────────────────────────────

    @Test
    fun `E puts the box between the message and the choices, with the buttons unchanged`() = runComposeUiTest {
        show(ui(failed = true, note = note))
        assertText("Couldn't cancel the date. Check your connection and try again.")
        val field = onNodeWithTag(CANCEL_NOTE_TAG).bounds()
        val box = onNodeWithTag(END_ERROR_TAG).bounds()
        val keep = onNodeWithTag(CANCEL_KEEP_TAG).bounds()
        assertTrue(field.bottom <= box.top && box.bottom <= keep.top)
        assertText("Keep my date", "Cancel my date")
    }

    @Test
    fun `a calm sheet has no error box`() = runComposeUiTest {
        show(ui())
        gone(END_ERROR_TAG)
    }

    @Test
    fun `both buttons are inert while the cancel is in flight`() = runComposeUiTest {
        var keep = 0
        var cancel = 0
        show(ui(cancelling = true, note = note), CancelActions(onKeep = { keep++ }, onCancel = { cancel++ }))
        onNodeWithTag(CANCEL_KEEP_TAG).tap()
        onNodeWithTag(CANCEL_CONFIRM_TAG).tap()
        assertEquals(0, keep)
        assertEquals(0, cancel)
    }

    // ── 44 ───────────────────────────────────────────────────────────────────────────────────

    @Test
    fun `every target is at least 44 dp each way`() = runComposeUiTest {
        show(ui(chatOpen = true, failed = true, note = note))
        val floor = with(density) { 44.dp.toPx() } - 1f
        val nodes = onAllNodes(hasClickAction()).fetchSemanticsNodes()
        assertTrue(nodes.size >= 4)
        nodes.forEach { n ->
            assertTrue("target is ${n.size.width} x ${n.size.height}", n.size.width >= floor && n.size.height >= floor)
        }
    }

    // ── the link ─────────────────────────────────────────────────────────────────────────────

    private fun dateUi(checkedIn: Boolean) = DateUi(date = date(checkedIn = checkedIn), now = early, loading = false)

    @Test
    fun `the link is the last item of the scroll, below Match Mate`() = runComposeUiTest {
        setContent {
            DateScreen(dateUi(false), zone = berlin, matchMate = {
                Box(Modifier.testTag(DATE_MATCH_MATE_TAG).size(1.dp))
            })
        }
        val mate = onNodeWithTag(DATE_MATCH_MATE_TAG, useUnmergedTree = true).bounds().bottom
        val link = onNodeWithTag(DATE_CANCEL_TAG, useUnmergedTree = true).bounds().top
        assertEquals(with(density) { (8 + 24 + 8).dp.toPx() }, link - mate, 2f)
    }

    @Test
    fun `the link is gone after this person's I'm here`() = runComposeUiTest {
        setContent { DateScreen(dateUi(true), zone = berlin) }
        onAllNodesWithTag(DATE_CANCEL_TAG, useUnmergedTree = true).assertCountEquals(0)
    }

    // ── F, G and H ───────────────────────────────────────────────────────────────────────────

    @Test
    fun `F reads the ticket's copy with three rows and the Search CTA`() = runComposeUiTest {
        var found = 0
        setContent { CancelledByYouScreen("Leonie", null, onFindNext = { found++ }) }
        assertText(
            "Date cancelled", "We've let Leonie know and shown Leonie your message.",
            "Counts as 1 of your last 5 dates, not confirmed.",
            "You and Leonie won't see each other in Search again.",
            "Search is open again.",
            "Find your next date",
        )
        onAllNodesWithTag(PROOF_ROW_TAG).assertCountEquals(3)
        onAllNodesWithTag(CANCEL_QUOTE_TAG).assertCountEquals(0)
        onNodeWithTag(PROOF_CTA_TAG).performClick()
        assertEquals(1, found)
    }

    @Test
    fun `G shows the quote card, the doesn't count row and the same CTA`() = runComposeUiTest {
        setContent { PartnerCancelledScreen("Leonie", null, note, youWereHere = false, onFindNext = {}) }
        assertTrue(allText(), allText().contains("Leonie had to cancel"))
        for (want in listOf(
            "You made room in your day and were ready to show up.", "“$note”", "This date doesn't count for you.",
            "You and Leonie won't see each other in Search again.", "Search is open again.", "Find your next date",
        )) assertTrue("$want in ${allText()}", allText().contains(want))
        // Drawn in capitals, read as written.
        assertEquals("Leonie's message", onNodeWithTag(CANCEL_QUOTE_LABEL_TAG).fetchSemanticsNode().config[SemanticsProperties.ContentDescription].single())
        onAllNodesWithTag(PROOF_ROW_TAG).assertCountEquals(3)
        onNodeWithTag(CANCEL_QUOTE_TAG).assertExists()
        onAllNodesWithText("Your I'm here stays", substring = true).assertCountEquals(0)
    }

    @Test
    fun `H swaps the body and the first row for the I'm here that stays`() = runComposeUiTest {
        setContent { PartnerCancelledScreen("Leonie", null, note, youWereHere = true, onFindNext = {}) }
        for (want in listOf("You were already at the meeting point.", "Your I'm here stays — this date counts as confirmed for you.")) {
            assertTrue("$want in ${allText()}", allText().contains(want))
        }
        onAllNodesWithText("This date doesn't count for you.", substring = true).assertCountEquals(0)
        onAllNodesWithText("ready to show up", substring = true).assertCountEquals(0)
    }

    @Test
    fun `no stored message means no quote card at all`() = runComposeUiTest {
        setContent { PartnerCancelledScreen("Leonie", null, null, youWereHere = false, onFindNext = {}) }
        onAllNodesWithTag(CANCEL_QUOTE_TAG).assertCountEquals(0)
    }

    @Test
    fun `a blank message draws no quote card either`() = runComposeUiTest {
        setContent { PartnerCancelledScreen("Leonie", null, "   ", youWereHere = true, onFindNext = {}) }
        onAllNodesWithTag(CANCEL_QUOTE_TAG).assertCountEquals(0)
    }
}
