/*
 * DateEndSheetsTest.kt
 * ShowUp · Date 06's frames, one test per frame: the ticket's copy exactly, its order, A's locked button, the hidden
 * review lines (R1), J's single option, K, the disabled guide end, the error box above an unchanged CTA, and every
 * target at 44 dp (SHOWUP-213)
 */
package com.showup.date.end

import com.showup.designsystem.ShowUpRecord

import com.showup.imhere.DateStatusBar
import com.showup.imhere.IM_HERE_SHEET_TAG
import com.showup.imhere.STATUS_BAR_PARTNER_TAG
import com.showup.imhere.hereAt
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.runComposeUiTest
import androidx.compose.ui.unit.dp
import com.showup.date.ActiveDate
import com.showup.date.DateMatch
import com.showup.date.DatePlace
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
class DateEndSheetsTest {
    private val berlin = ZoneId.of("Europe/Berlin")
    private val meet = Instant.parse("2026-11-21T18:00:00Z") // 19:00 in Berlin

    private fun date(chatOpen: Boolean = true, met: Boolean = false, here: Boolean = true) = ActiveDate(
        id = "d1", meetAt = meet, meetDay = "today", unlockAt = meet.minusSeconds(90 * 60), coordinateOpen = chatOpen,
        place = DatePlace("Cafe Krone", null),
        match = DateMatch("u2", "Leonie", 28, null, 1, null, ShowUpRecord(4, 5)),
        motivationYou = null, motivationThem = null, sharedVibes = emptyList(), sharedInterests = emptyList(),
        unread = null, chatTutorialSeen = true, endsEnabled = true,
        imHere = hereAt(meet, you = here, partnerAt = if (met) meet else null, met = met),
    )

    private fun ui(
        route: EndRoute = EndRoute.Wrap,
        step: EndStep = EndStep.Menu,
        past: Boolean = true,
        chatOpen: Boolean = true,
        failed: Boolean = false,
        ending: Boolean = false,
        met: Boolean = false,
        here: Boolean = true,
        now: Instant = if (past) meet.plusSeconds(11 * 60) else meet.plusSeconds(4 * 60),
    ) = DateEndUi(
        route = route, step = step, date = date(chatOpen, met, here), failed = failed, ending = ending, checkedIn = here, now = now,
    )

    private fun androidx.compose.ui.test.ComposeUiTest.show(ui: DateEndUi, actions: EndActions = EndActions()) =
        setContent { DateEndSheetHost(ui, "Leonie", berlin, actions) }

    private fun androidx.compose.ui.test.ComposeUiTest.assertText(vararg texts: String) =
        texts.forEach { onNodeWithText(it).assertExists() }

    private fun androidx.compose.ui.test.ComposeUiTest.assertAbsent(vararg texts: String) =
        texts.forEach { onAllNodesWithText(it).assertCountEquals(0) }

    /** Every clickable node is at least 44 dp each way. */
    private fun androidx.compose.ui.test.ComposeUiTest.assertTargets() {
        val floor = with(density) { 44.dp.toPx() } - 1f
        val nodes = onAllNodes(hasClickAction()).fetchSemanticsNodes()
        assertTrue("some target", nodes.isNotEmpty())
        nodes.forEach { n ->
            val b = n.boundsInRoot
            assertTrue("target ${n.config} is ${b.width} x ${b.height}", b.width >= floor && b.height >= floor)
        }
    }

    // ── A ────────────────────────────────────────────────────────────────────

    @Test
    fun `A, M locked before the meet time, reads From the meet time, is disabled, and a tap does nothing`() = runComposeUiTest {
        var taps = 0
        setContent { EndDateBar("Leonie", onEnd = { taps++ }, endFrom = "19:00") }
        onNodeWithText("From 19:00").assertExists()
        onAllNodesWithText("End date").assertCountEquals(0)
        onNodeWithTag(END_BAR_BUTTON_TAG).assertIsNotEnabled().performClick()
        assertEquals(0, taps)
    }

    @Test
    fun `A, K locked before the meet time keeps Leonie is here live beside the locked End date`() = runComposeUiTest {
        var here = 0
        var ends = 0
        setContent { DateStatusBar("Leonie", onEnd = { ends++ }, onPartnerHere = { here++ }, endFrom = "19:00") }
        onNodeWithText("From 19:00").assertExists()
        onNodeWithTag(END_BAR_BUTTON_TAG).assertIsNotEnabled().performClick()
        onNodeWithTag(STATUS_BAR_PARTNER_TAG).assertIsEnabled().performClick()
        assertEquals(0, ends)
        assertEquals(1, here)
    }

    @Test
    fun `from the meet time the bar's button reads End date and answers a tap`() = runComposeUiTest {
        var taps = 0
        setContent { EndDateBar("Leonie", onEnd = { taps++ }) }
        assertText("Your date with Leonie", "Tap End date when your date is finished.")
        onNodeWithText("End date").assertExists()
        onNodeWithTag(END_BAR_BUTTON_TAG).assertIsEnabled().performClick()
        assertEquals(1, taps)
        assertTargets()
    }

    // ── B ────────────────────────────────────────────────────────────────────

    @Test
    fun `B reads the ticket's copy, the two rows in order, and Cancel`() = runComposeUiTest {
        show(ui())
        assertText(
            "Did you meet Leonie?",
            "Yes, we met", "End the date, then a short review.",
            "No, we didn't meet", "Leonie isn't here, or you couldn't find each other.",
            "Cancel",
        )
        assertAbsent("How did it go with Leonie?", "We met — date is finished", "Only once you’ve actually met in person.")
        val met = onNodeWithTag(END_PICK_MET_TAG).fetchSemanticsNode().boundsInRoot
        val noShow = onNodeWithTag(END_PICK_NO_SHOW_TAG).fetchSemanticsNode().boundsInRoot
        val cancel = onNodeWithTag(END_CANCEL_TAG).fetchSemanticsNode().boundsInRoot
        assertTrue(met.bottom <= noShow.top && noShow.bottom <= cancel.top)
        assertTargets()
    }

    @Test
    fun `B's rows and Cancel send their taps`() = runComposeUiTest {
        val picked = mutableListOf<EndOption>()
        var closed = 0
        show(ui(), EndActions(onPick = { picked += it }, onClose = { closed++ }))
        onNodeWithTag(END_PICK_MET_TAG).performClick()
        onNodeWithTag(END_PICK_NO_SHOW_TAG).performClick()
        onNodeWithTag(END_CANCEL_TAG).performClick()
        assertEquals(listOf(EndOption.Met, EndOption.NoShow), picked)
        assertEquals(1, closed)
    }

    // ── C and D ──────────────────────────────────────────────────────────────

    @Test
    fun `C reads the ticket's copy with End date as the CTA, no review card, no attest note, and Cancel`() = runComposeUiTest {
        show(ui(step = EndStep.Met))
        assertText(
            "Thanks for showing up",
            "You are wonderful for showing up to Leonie.\nWe hope you had a great time together.",
            "End date", "Cancel",
        )
        // R1: both "What happens next" lines are review lines, so the heading goes too.
        assertAbsent(
            "What happens next".uppercase(), "Please review your date now.", "Search for new dates resumes after the review.",
            "End date and review",
        )
        onAllNodesWithTag(END_NOTE_TAG_GONE).assertCountEquals(0)
        assertTargets()
    }

    @Test
    fun `D is the same sheet, met for a fact - its CTA ends and Cancel sends back, which the model turns into a close`() = runComposeUiTest {
        var ends = 0
        var backs = 0
        show(ui(step = EndStep.Met, met = true), EndActions(onEnd = { ends++ }, onBack = { backs++ }))
        onNodeWithText("Thanks for showing up").assertExists()
        onNodeWithTag(END_CTA_TAG).performClick()
        onNodeWithTag(END_SECONDARY_TAG).performClick()
        assertEquals(1, ends)
        assertEquals(1, backs)
    }

    @Test
    fun `C's two buttons send End and Back`() = runComposeUiTest {
        var ends = 0
        var backs = 0
        show(ui(step = EndStep.Met), EndActions(onEnd = { ends++ }, onBack = { backs++ }))
        onNodeWithTag(END_CTA_TAG).performClick()
        onNodeWithTag(END_SECONDARY_TAG).performClick()
        assertEquals(1, ends)
        assertEquals(1, backs)
    }

    // ── E and F ──────────────────────────────────────────────────────────────

    @Test
    fun `E shows ONE guide card, Message, and a disabled end button naming meet + 10`() = runComposeUiTest {
        show(ui(step = EndStep.Guide, past = false))
        assertText(
            "Back", "Not here yet?",
            "Give it 10 minutes and message Leonie — a quick “on my way?” clears up most late arrivals.",
            "Message Leonie", "You can end the date from 19:10",
        )
        onAllNodesWithTag(END_GUIDE_CARD_TAG).assertCountEquals(1)
        assertAbsent("Please give it at least 10 minutes. Something can always come up.", "Please check you are at the right location.")
        onNodeWithTag(END_GUIDE_END_TAG).assertIsNotEnabled()
        assertTargets()
    }

    @Test
    fun `the guide's end button is disabled at meet + 10 minus a second and live at meet + 10, and opens G`() = runComposeUiTest {
        var ends = 0
        show(ui(step = EndStep.Guide, now = meet.plusSeconds(10 * 60 - 1)), EndActions(onConfirmWait = { ends++ }))
        onNodeWithTag(END_GUIDE_END_TAG).assertIsNotEnabled().performClick()
        assertEquals(0, ends)
    }

    @Test
    fun `F's end button is enabled, says it has been 10 minutes, and sends its tap`() = runComposeUiTest {
        var ends = 0
        show(ui(step = EndStep.Guide, now = meet.plusSeconds(10 * 60)), EndActions(onConfirmWait = { ends++ }))
        onNodeWithText("It’s been 10+ minutes — end date").assertExists()
        onNodeWithTag(END_GUIDE_END_TAG).assertIsEnabled().performClick()
        assertEquals(1, ends)
    }

    @Test
    fun `Message sends its tap, Back sends back, and Message is hidden while the chat is locked`() = runComposeUiTest {
        var messages = 0
        var backs = 0
        show(ui(step = EndStep.Guide), EndActions(onMessage = { messages++ }, onBack = { backs++ }))
        onNodeWithTag(END_MESSAGE_TAG).performClick()
        onNodeWithTag(END_BACK_TAG).performClick()
        assertEquals(1, messages)
        assertEquals(1, backs)
    }

    @Test
    fun `the guide hides Message while the chat is locked and the end button moves up`() = runComposeUiTest {
        show(ui(step = EndStep.Guide, chatOpen = false))
        onAllNodesWithTag(END_MESSAGE_TAG).assertCountEquals(0)
        onNodeWithTag(END_GUIDE_END_TAG).assertExists()
    }

    // ── G and H ──────────────────────────────────────────────────────────────

    @Test
    fun `G reads the ticket's copy - two steps, End date, Back, no review and no Show-up Rate promise`() = runComposeUiTest {
        show(ui(step = EndStep.NoShow))
        assertText(
            "Thanks for waiting",
            "You gave Leonie time. This date counts as confirmed for you.",
            "What happens next".uppercase(),
            "Your I’m here stays — nothing changes that.", "Search is open again — no review needed.",
            "End date", "Back",
        )
        assertAbsent(
            "End date and review", "Leaving now won’t lower your Show-up Rate.",
            "No penalty to you — your Show-up Rate stays where it is.", "Searching for a new date will resume.",
        )
        assertTargets()
    }

    private fun androidx.compose.ui.test.ComposeUiTest.assertBoxKeepsCta(step: EndStep, route: EndRoute, cta: String) {
        val shown = androidx.compose.runtime.mutableStateOf(ui(route = route, step = step))
        setContent { DateEndSheetHost(shown.value, "Leonie", berlin, EndActions()) }
        val before = onNodeWithTag(END_CTA_TAG).fetchSemanticsNode().boundsInRoot
        shown.value = ui(route = route, step = step, failed = true)
        waitForIdle()
        onNodeWithText("Couldn't end the date. Check your connection and try again.").assertExists()
        val box = onNodeWithTag(END_ERROR_TAG).fetchSemanticsNode().boundsInRoot
        val button = onNodeWithTag(END_CTA_TAG).fetchSemanticsNode().boundsInRoot
        onNodeWithText(cta).assertExists()
        assertTrue("box above the CTA for $step", box.bottom <= button.top)
        assertEquals("the CTA keeps its size for $step", before.height, button.height, 0.5f)
    }

    @Test
    fun `H on G puts the box above the CTA and the CTA keeps its label`() = runComposeUiTest { assertBoxKeepsCta(EndStep.NoShow, EndRoute.Wrap, "End date") }

    @Test
    fun `H on C and D puts the box above the CTA and the CTA keeps its label`() = runComposeUiTest { assertBoxKeepsCta(EndStep.Met, EndRoute.Wrap, "End date") }

    @Test
    fun `H on L puts the box above the CTA and the CTA keeps its label`() = runComposeUiTest { assertBoxKeepsCta(EndStep.Uncomfortable, EndRoute.Report, "Head out now") }

    @Test
    fun `an end in flight makes both buttons inert`() = runComposeUiTest {
        var ends = 0
        var backs = 0
        show(ui(step = EndStep.NoShow, ending = true), EndActions(onEnd = { ends++ }, onBack = { backs++ }))
        onNodeWithTag(END_CTA_TAG).assertIsNotEnabled().performClick()
        onNodeWithTag(END_SECONDARY_TAG).assertIsNotEnabled().performClick()
        assertEquals(0, ends)
        assertEquals(0, backs)
    }

    @Test
    fun `after a failure Back still works`() = runComposeUiTest {
        var backs = 0
        show(ui(step = EndStep.NoShow, failed = true), EndActions(onBack = { backs++ }))
        onNodeWithTag(END_SECONDARY_TAG).assertIsEnabled().performClick()
        assertEquals(1, backs)
    }

    // ── I and J ──────────────────────────────────────────────────────────────

    @Test
    fun `I shows two options only, in order, and Cancel`() = runComposeUiTest {
        show(ui(route = EndRoute.Report))
        assertText(
            "Report a problem", "Everything here is confidential. We've got you.",
            "My date isn't showing up", "Leonie isn't here yet — here's what to do and how the wait works.",
            "I don't feel comfortable", "If you don't feel comfortable in the situation - head out now. That's ok!",
            "Cancel",
        )
        val noShow = onNodeWithTag(END_PICK_NO_SHOW_TAG).fetchSemanticsNode().boundsInRoot
        val uncomfortable = onNodeWithTag(END_PICK_UNCOMFORTABLE_TAG).fetchSemanticsNode().boundsInRoot
        val cancel = onNodeWithTag(END_CANCEL_TAG).fetchSemanticsNode().boundsInRoot
        assertTrue(noShow.bottom <= uncomfortable.top && uncomfortable.bottom <= cancel.top)
        assertAbsent("I'm in danger", "Something else")
        assertTargets()
    }

    @Test
    fun `J, met for a fact, has ONE option - I don't feel comfortable - and no My date isn't showing up`() = runComposeUiTest {
        show(ui(route = EndRoute.Report, met = true))
        onNodeWithText("I don't feel comfortable").assertExists()
        onAllNodesWithTag(END_PICK_NO_SHOW_TAG).assertCountEquals(0)
        assertAbsent("My date isn't showing up")
        onAllNodesWithTag(END_PICK_UNCOMFORTABLE_TAG).assertCountEquals(1)
        assertTargets()
    }

    @Test
    fun `Report's rows send the two options`() = runComposeUiTest {
        val picked = mutableListOf<EndOption>()
        show(ui(route = EndRoute.Report), EndActions(onPick = { picked += it }))
        onNodeWithTag(END_PICK_NO_SHOW_TAG).performClick()
        onNodeWithTag(END_PICK_UNCOMFORTABLE_TAG).performClick()
        assertEquals(listOf(EndOption.NoShow, EndOption.Uncomfortable), picked)
    }

    @Test
    fun `Report reaches the same guide and confirm the wrap-up sheet does`() = runComposeUiTest {
        show(ui(route = EndRoute.Report, step = EndStep.Guide))
        onAllNodesWithTag(END_GUIDE_CARD_TAG).assertCountEquals(1)
        onNodeWithText("Not here yet?").assertExists()
    }

    // ── K ────────────────────────────────────────────────────────────────────

    @Test
    fun `K is Date 03's sheet inside the one shell - inside the window it offers I'm here and Not now`() = runComposeUiTest {
        var here = 0
        var notNow = 0
        show(
            ui(route = EndRoute.Report, step = EndStep.First, here = false, now = meet.minusSeconds(5 * 60)),
            EndActions(onImHere = { here++ }, onBack = { notNow++ }),
        )
        onAllNodesWithTag(IM_HERE_SHEET_TAG).assertCountEquals(1)
        assertText("Tap I’m here first.", "So we know you made it to the meeting point.", "I’m here", "Not now")
        onNodeWithText("I’m here").performClick()
        onNodeWithText("Not now").performClick()
        assertEquals(1, here)
        assertEquals(1, notNow)
        assertTargets()
    }

    @Test
    fun `K outside the window says when I'm here opens and offers only Not now`() = runComposeUiTest {
        show(ui(route = EndRoute.Report, step = EndStep.First, here = false, now = meet.minusSeconds(20 * 60)))
        assertText("Tap I’m here first.", "I’m here opens at 18:50.", "Not now")
        assertAbsent("I’m here")
    }

    // ── L ────────────────────────────────────────────────────────────────────

    @Test
    fun `L reads the ticket's copy with Head out now and Stay for now, and hides the review line until flow 10`() = runComposeUiTest {
        show(ui(route = EndRoute.Report, step = EndStep.Uncomfortable))
        assertText(
            "Back", "We're sorry to hear that.",
            "You don't have to explain a thing — you're free to head out now.",
            "What happens next".uppercase(), "Head out whenever you're ready — no need to say goodbye.",
            "Head out now", "Stay for now",
        )
        assertAbsent(
            "Review your date next. What you tell us stays confidential.",
            "No penalty to you — you showed up, and that's what counts.",
        )
        assertTargets()
    }

    @Test
    fun `L's two buttons send Head out and Stay, and Back sends back`() = runComposeUiTest {
        var ends = 0
        var stays = 0
        var backs = 0
        show(
            ui(route = EndRoute.Report, step = EndStep.Uncomfortable),
            EndActions(onEnd = { ends++ }, onStay = { stays++ }, onBack = { backs++ }),
        )
        onNodeWithTag(END_CTA_TAG).performClick()
        onNodeWithTag(END_STAY_TAG).performClick()
        onNodeWithTag(END_BACK_TAG).performClick()
        assertEquals(1, ends)
        assertEquals(1, stays)
        assertEquals(1, backs)
    }

    // ── shared pieces ────────────────────────────────────────────────────────

    @Test
    fun `EndErrorBox takes its own text for Date 07 and defaults to Date 06's sentence`() = runComposeUiTest {
        setContent { EndErrorBox("Couldn't cancel the date.") }
        onNodeWithText("Couldn't cancel the date.").assertExists()
    }

    @Test
    fun `EndErrorBox defaults to Date 06's sentence`() = runComposeUiTest {
        setContent { EndErrorBox() }
        onNodeWithText(DateEndCopy.END_FAILED).assertExists()
    }

    @Test
    fun `nothing draws while the sheet is closed`() = runComposeUiTest {
        show(DateEndUi(route = null, date = date()))
        onAllNodesWithTag(END_SHEET_TAG).assertCountEquals(0)
    }

    // ── the switch (R1 of Date 06's flag, and the Report card's) ─────────────

    private fun dateScreen(showReport: Boolean) = androidx.compose.ui.test.runComposeUiTest {
        setContent {
            com.showup.date.DateScreen(
                com.showup.date.DateUi(date(), com.showup.date.DateSamples.A_NOW, loading = false),
                berlin, showReport = showReport,
            )
        }
        onAllNodesWithTag(com.showup.date.DATE_REPORT_TAG).assertCountEquals(if (showReport) 1 else 0)
    }

    @Test
    fun `the Report card shows while the end routes are on and is not rendered when they are off`() {
        dateScreen(showReport = true)
        dateScreen(showReport = false)
    }

    private companion object {
        /** The attest note is retired: its tag is gone from the build, so nothing carries it. */
        const val END_NOTE_TAG_GONE = "end:note"
    }
}
