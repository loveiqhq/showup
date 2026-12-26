/*
 * CallOffScreenTest.kt
 * ShowUp · the card, the sheet, Match again and the three outcome screens: the ticket's strings exactly, the buttons that answer, the
 * buttons that stay inert, and the words nothing may use (SHOWUP-215)
 */
package com.showup.date.calloff

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.runComposeUiTest
import com.showup.date.MatchAnswer
import com.showup.date.proof.PROOF_CTA_TAG
import com.showup.date.proof.PROOF_EXTRA_TAG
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
class CallOffScreenTest {
    private val meet = "19:00"
    private val log = mutableListOf<String>()

    @androidx.compose.runtime.Composable
    private fun card(mode: CardMode, sending: Boolean = false, failed: Boolean = false) = CallOffCard(
        mode, "Leonie", meet, sending = sending, failed = failed,
        onRetry = { log += "retry" }, onOffer = { log += "offer" }, onKeepDate = { log += "keep" },
        onAgree = { log += "agree" }, onCancelMyDate = { log += "cancel" },
    )

    @Test
    fun `A says the offer with {name} and the meet time, and its one button asks`() = runComposeUiTest {
        setContent { card(CardMode.Offer) }
        onNodeWithText("Not meeting today?").assertExists()
        onNodeWithText("Call it off together — if Leonie agrees, it won't count for either of you, and this chat closes. No answer by 19:00 counts as your cancel.", substring = true).assertExists()
        onNodeWithTag(CALLOFF_PRIMARY_TAG).performClick()
        assertEquals(listOf("offer"), log)
        onAllNodesWithTag(CALLOFF_SECONDARY_TAG).assertCountEquals(0)
    }

    @Test
    fun `B has no buttons and names the other person twice`() = runComposeUiTest {
        setContent { card(CardMode.Waiting) }
        onNodeWithText("You asked to call it off together").assertExists()
        onNodeWithText("Waiting for Leonie. Once Leonie agrees, this chat closes. No answer by 19:00 counts as your cancel.", substring = true).assertExists()
        onAllNodesWithTag(CALLOFF_PRIMARY_TAG).assertCountEquals(0)
    }

    @Test
    fun `D has Keep the date and Agree, and they answer`() = runComposeUiTest {
        setContent { card(CardMode.Request) }
        onNodeWithText("Leonie asks to call it off together").assertExists()
        onNodeWithText("If you agree, it won't count for either of you, and this chat closes. No answer by 19:00 counts as Leonie's cancel.", substring = true).assertExists()
        onNodeWithTag(CALLOFF_PRIMARY_TAG).performClick()
        onNodeWithTag(CALLOFF_SECONDARY_TAG).performClick()
        assertEquals(listOf("keep", "agree"), log)
        onNodeWithText("Keep the date").assertExists()
        onNodeWithText("Agree").assertExists()
    }

    @Test
    fun `F has Keep the date and Cancel my date`() = runComposeUiTest {
        setContent { card(CardMode.Declined) }
        onNodeWithText("Leonie wants to keep the date").assertExists()
        onNodeWithText("The date stays at 19:00. If you still can't make it, you can cancel your date.", substring = true).assertExists()
        onNodeWithTag(CALLOFF_PRIMARY_TAG).performClick()
        onNodeWithTag(CALLOFF_SECONDARY_TAG).performClick()
        assertEquals(listOf("keep", "cancel"), log)
    }

    @Test
    fun `I is the one success line`() = runComposeUiTest {
        setContent { card(CardMode.Kept) }
        onNodeWithText("You kept the date — 19:00 stays.").assertExists()
        onAllNodesWithTag(CALLOFF_PRIMARY_TAG).assertCountEquals(0)
    }

    @Test
    fun `the buttons answer nothing while a request is on its way`() = runComposeUiTest {
        setContent { card(CardMode.Request, sending = true) }
        onNodeWithTag(CALLOFF_PRIMARY_TAG).performClick()
        onNodeWithTag(CALLOFF_SECONDARY_TAG).performClick()
        assertTrue(log.isEmpty())
    }

    @Test
    fun `a failure shows the chat's send error under the buttons and its line retries`() = runComposeUiTest {
        setContent { card(CardMode.Offer, failed = true) }
        onNodeWithText("Couldn't send. Check your connection and try again.", useUnmergedTree = true).assertExists()
        onNodeWithTag(CALLOFF_RETRY_TAG).performClick()
        assertEquals(listOf("retry"), log)
    }

    @Test
    fun `the card draws the new mode's words when the mode changes, and the old mode's are gone`() = runComposeUiTest {
        var mode by mutableStateOf(CardMode.Offer)
        setContent { card(mode) }
        onNodeWithText("Not meeting today?").assertExists()
        mode = CardMode.Waiting
        waitForIdle()
        onNodeWithText("You asked to call it off together").assertExists()
        onAllNodesWithText("Not meeting today?").assertCountEquals(0)
    }

    @Test
    fun `G is the sheet with the ticket's words, Keep my date and the scrim keep, Cancel my date asks`() = runComposeUiTest {
        var kept = 0
        var confirmed = 0
        setContent { CallOffCancelSheetHost(true, "Leonie", cancelling = false, failed = false, onKeep = { kept++ }, onConfirm = { confirmed++ }) }
        onNodeWithText("Leonie wants to keep the date. If you cancel now, Leonie sees your “I can't make it today” message.").assertExists()
        onNodeWithText("Counts as one of your last 5 dates, not confirmed.").assertExists()
        onNodeWithText("This can't be undone — your date is off and you and Leonie won't see each other in Search again.").assertExists()
        onNodeWithTag(CALLOFF_SHEET_KEEP_TAG).performClick()
        onNodeWithTag(CALLOFF_SHEET_CONFIRM_TAG).performClick()
        assertEquals(1, kept)
        assertEquals(1, confirmed)
        onAllNodesWithTag(CALLOFF_SHEET_ERROR_TAG).assertCountEquals(0)
    }

    @Test
    fun `H adds the error above the buttons, and both buttons are inert while the cancel runs`() = runComposeUiTest {
        var kept = 0
        var confirmed = 0
        setContent { CallOffCancelSheetHost(true, "Leonie", cancelling = true, failed = true, onKeep = { kept++ }, onConfirm = { confirmed++ }) }
        onNodeWithText("Couldn't cancel the date. Check your connection and try again.").assertExists()
        val error = onNodeWithTag(CALLOFF_SHEET_ERROR_TAG).fetchSemanticsNode().boundsInRoot
        val keep = onNodeWithTag(CALLOFF_SHEET_KEEP_TAG).fetchSemanticsNode().boundsInRoot
        assertTrue("the error sits above the buttons", error.bottom <= keep.top)
        onNodeWithTag(CALLOFF_SHEET_KEEP_TAG).performClick()
        onNodeWithTag(CALLOFF_SHEET_CONFIRM_TAG).performClick()
        assertEquals(0, kept)
        assertEquals(0, confirmed)
    }

    @Test
    fun `a closed sheet draws nothing`() = runComposeUiTest {
        setContent { CallOffCancelSheetHost(false, "Leonie", false, false, {}, {}) }
        onAllNodesWithTag(CALLOFF_SHEET_TAG).assertCountEquals(0)
    }

    @Test
    fun `J says the ticket's words, a toggle that reports each tap, and one way out`() = runComposeUiTest {
        val answers = mutableListOf<MatchAnswer>()
        var left = 0
        var answer by mutableStateOf<MatchAnswer?>(null)
        setContent { CalledOffTogetherScreen("Leonie", null, false, answer, { answer = it; answers += it }, { left++ }) }
        onNodeWithText("You called it off together").assertExists()
        onNodeWithText("Your chat with Leonie is closed.").assertExists()
        onNodeWithText("This date doesn't count for either of you.").assertExists()
        onNodeWithText("Search is open again.").assertExists()
        onNodeWithText("Are you open to matching with Leonie again in the future?").assertExists()
        onNodeWithText("Leonie won't see your answer. You'll only match again if you both say yes.").assertExists()
        onNodeWithTag(MATCH_AGAIN_YES_TAG).performClick()
        onNodeWithTag(MATCH_AGAIN_NO_TAG).performClick()
        onNodeWithTag(MATCH_AGAIN_YES_TAG).performClick()
        assertEquals(listOf(MatchAnswer.Yes, MatchAnswer.No, MatchAnswer.Yes), answers)
        onNodeWithTag(PROOF_EXTRA_TAG).assertExists()
        onNodeWithTag(PROOF_CTA_TAG).performClick()
        assertEquals(1, left)
        onNodeWithText("Find your next date").assertExists()
    }

    @Test
    fun `K swaps the first row and keeps the rest`() = runComposeUiTest {
        setContent { CalledOffTogetherScreen("Leonie", null, true, MatchAnswer.Yes, {}, {}) }
        onNodeWithText("Your I'm here stays — this date counts as confirmed for you.").assertExists()
        onAllNodesWithText("This date doesn't count for either of you.").assertCountEquals(0)
    }

    @Test
    fun `L names the meet time and counts as the person's cancel`() = runComposeUiTest {
        var left = 0
        setContent { CallOffExpiredScreen("Leonie", null, "19:00", { left++ }) }
        onNodeWithText("No answer from Leonie").assertExists()
        onNodeWithText("Leonie didn't answer by 19:00, so the date counts as your cancel.").assertExists()
        onNodeWithText("Counts as 1 of your last 5 dates, not confirmed.").assertExists()
        onNodeWithText("You and Leonie won't see each other in Search again.").assertExists()
        onNodeWithText("Search is open again.").assertExists()
        onNodeWithTag(PROOF_CTA_TAG).performClick()
        assertEquals(1, left)
    }

    @Test
    fun `the copy holds no pronoun`() {
        val words = Regex("\\b(she|he|her|his|him|they|them|their)\\b", RegexOption.IGNORE_CASE)
        val all = CallOffCopy::class.java.declaredFields.filter { it.type == String::class.java }.map { it.also { f -> f.isAccessible = true }.get(null) as String }
        assertTrue(all.size > 25)
        for (s in all) assertTrue("pronoun in: $s", words.find(s) == null)
    }
}
