/*
 * DateScreenTest.kt
 * ShowUp · the Date screen's structure (SHOWUP-193): the order, the hoist, what must never appear
 *
 * Measured from the laid-out nodes: "C moves the same card above the time + place card" is a
 * position and a count, not a reading of the code.
 */
package com.showup.date

import com.showup.designsystem.ShowUpRecord

import com.showup.imhere.hereAt
import androidx.compose.foundation.ScrollState
import androidx.compose.ui.test.assertHasClickAction
import androidx.compose.ui.test.assertHasNoClickAction
import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.text.TextLayoutResult
import com.showup.chat.ChatReason
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.SemanticsNodeInteraction
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.onAllNodesWithContentDescription
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.runComposeUiTest
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Density
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.unit.dp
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
class DateScreenTest {
    private val berlin = ZoneId.of("Europe/Berlin")
    private val meet = Instant.parse("2026-11-03T18:00:00Z")
    private val unlock = Instant.parse("2026-11-03T16:30:00Z")
    private val locked = Instant.parse("2026-11-03T15:00:00Z")

    private fun date(unread: DateUnread? = null, checkedIn: Boolean = false) = ActiveDate(
        id = "d1", meetAt = meet, meetDay = "today", unlockAt = unlock, coordinateOpen = false,
        place = DatePlace("Cafe Krone", "Oranienstrasse 42, Kreuzberg"),
        match = DateMatch("u2", "Leonie", 28, "Neukölln", 1, null, ShowUpRecord(4, 5)),
        motivationYou = "long_term", motivationThem = "long_term",
        sharedVibes = listOf("coffee_chat", "deep_talk"), sharedInterests = listOf("reading", "hiking"),
        unread = unread, chatTutorialSeen = false, imHere = hereAt(meet, you = checkedIn),
        // The red link shows only while the end routes are on (the old `showCancel` defaulted on).
        endsEnabled = true,
    )

    private fun ui(now: Instant = locked, unread: DateUnread? = null, checkedIn: Boolean = false, copied: Boolean = false) =
        DateUi(date = date(unread, checkedIn), now = now, loading = false, copied = copied)

    private fun SemanticsNodeInteraction.top() = fetchSemanticsNode().positionInRoot.y

    @Test
    fun `A is in the ticket's order, hero to Cancel my date`() = runComposeUiTest {
        // The Match Mate slot renders nothing in the app; a 1dp marker here shows WHERE the slot is.
        setContent {
            DateScreen(ui(), zone = berlin, matchMate = {
                androidx.compose.foundation.layout.Box(
                    androidx.compose.ui.Modifier.testTag(DATE_MATCH_MATE_TAG).size(1.dp),
                )
            })
        }
        val tops = listOf(
            DATE_HERO_TAG, DATE_TIME_CARD_TAG, DATE_COORDINATE_TAG, DATE_REPORT_TAG, DATE_INTENT_TAG,
            DATE_ACTIONS_TAG, DATE_ABOUT_TAG, DATE_COMMON_TAG, DATE_WORKS_TAG, DATE_MATCH_MATE_TAG, DATE_CANCEL_TAG,
        ).map { onNodeWithTag(it, useUnmergedTree = true).top() }
        assertEquals("the order is fixed", tops.sorted(), tops)
        onNodeWithText("Messaging available from 17:30").assertExists()
    }

    @Test
    fun `the Match Mate card sits between How the date works and Cancel, and no question leaves no gap at all`() = runComposeUiTest {
        var question by mutableStateOf<String?>(null)
        setContent {
            DateScreen(ui(), zone = berlin, matchMate = {
                // The app's own shape: nothing is emitted without a question, not even an empty box.
                question?.let { com.showup.date.matchmate.MatchMateCard(it, {}, androidx.compose.ui.Modifier.testTag(DATE_MATCH_MATE_TAG)) }
            })
        }
        val emptyCancel = onNodeWithTag(DATE_CANCEL_TAG, useUnmergedTree = true).top()
        onAllNodesWithText("MATCH MATE").assertCountEquals(0)
        question = com.showup.date.matchmate.MatchMateSamples.SHORT.text
        waitForIdle()
        val works = onNodeWithTag(DATE_WORKS_TAG, useUnmergedTree = true).top()
        val card = onNodeWithTag(DATE_MATCH_MATE_TAG, useUnmergedTree = true).top()
        val cancel = onNodeWithTag(DATE_CANCEL_TAG, useUnmergedTree = true).top()
        assertTrue("works $works < card $card < cancel $cancel", works < card && card < cancel)
        assertTrue("the card pushes Cancel down", cancel > emptyCancel)
        question = null
        waitForIdle()
        assertEquals("an emptied slot closes up exactly", emptyCancel, onNodeWithTag(DATE_CANCEL_TAG, useUnmergedTree = true).top(), 0.5f)
    }

    @Test
    fun `C moves the one Coordinate card above the time and place card`() = runComposeUiTest {
        setContent {
            DateScreen(
                ui(now = unlock.plusSeconds(60), unread = DateUnread(1, ChatReason.RunningLate, "Running late!", unlock)),
                zone = berlin,
            )
        }
        val coordinate = onNodeWithTag(DATE_COORDINATE_TAG, useUnmergedTree = true).top()
        val time = onNodeWithTag(DATE_TIME_CARD_TAG, useUnmergedTree = true).top()
        assertTrue("C hoists Coordinate above the time card", coordinate < time)
        onAllNodesWithText("Leonie", substring = false).assertCountEquals(1)
        onNodeWithText("Read & reply").assertExists()
        onNodeWithText("NEW MESSAGE").assertExists()
        onNodeWithText("I'M RUNNING LATE").assertExists()
        onAllNodesWithText("Open chat").assertCountEquals(0)
    }

    private fun withChange(slots: Int = 1, allowed: Boolean = true, cutoff: Instant = meet.minusSeconds(1800)) = ui().let {
        it.copy(
            date = it.date!!.copy(
                change = com.showup.change.DateChange(cutoff, allowed, List(slots) { n -> meet.plusSeconds(900L * (n + 1)) }, null, null, emptyList()),
            ),
        )
    }

    private fun allowed(now: Instant = locked, change: Boolean = true) =
        ui(now).let { it.copy(date = it.date!!.copy(changeAllowed = change)) }

    @Test
    fun `A shows the change line and exactly one Change meet time pill, and never Change location`() = runComposeUiTest {
        setContent { DateScreen(allowed(), zone = berlin) }
        onNodeWithText("Request to change the meet time.").assertExists()
        onAllNodesWithText("Change meet time").assertCountEquals(1)
        onAllNodesWithText("Change location").assertCountEquals(0)
        onAllNodesWithText("Request to change the location or meet time.").assertCountEquals(0)
    }

    @Test
    fun `tapping the pill asks for the time picker once`() = runComposeUiTest {
        var taps = 0
        setContent { DateScreen(allowed(), zone = berlin, onChangeMeetTime = { taps++ }) }
        onNodeWithText("Change meet time").performClick()
        assertEquals(1, taps)
    }

    @Test
    fun `the server not allowing a change hides the line and the pill together`() = runComposeUiTest {
        setContent { DateScreen(allowed(change = false), zone = berlin) }
        onAllNodesWithText("Request to change the meet time.").assertCountEquals(0)
        onAllNodesWithText("Change meet time").assertCountEquals(0)
    }

    @Test
    fun `the pill hides in place as the clock passes meet minus 45`() = runComposeUiTest {
        var ui by mutableStateOf(allowed())
        setContent { DateScreen(ui, zone = berlin) }
        onNodeWithText("Change meet time").assertExists()
        ui = ui.copy(now = meet.minusSeconds(45 * 60))
        waitForIdle()
        onAllNodesWithText("Change meet time").assertCountEquals(0)
        onAllNodesWithText("Request to change the meet time.").assertCountEquals(0)
    }

    @Test
    fun `the pill is as tall as the reference draws it, and its touch clears the floor`() = runComposeUiTest {
        setContent { DateScreen(allowed(), zone = berlin) }
        val node = onNodeWithTag(DATE_CHANGE_PILL_TAG, useUnmergedTree = true).fetchSemanticsNode()
        assertEquals(48 * 2, node.size.height)
        assertTrue(node.size.height >= 44 * 2 && node.size.width >= 44 * 2)
    }

    @Test
    fun `B has no pill, the chat's chip does the job`() = runComposeUiTest {
        setContent { DateScreen(allowed(now = unlock), zone = berlin) }
        onAllNodesWithText("Request to change the meet time.").assertCountEquals(0)
        onAllNodesWithText("Change meet time").assertCountEquals(0)
        val layouts = mutableListOf<TextLayoutResult>()
        onNodeWithText("Running late / Can't find your date at the spot? Tell Leonie here!", useUnmergedTree = true)
            .performSemanticsAction(SemanticsActions.GetTextLayoutResult) { it(layouts) }
        val hint = layouts.single()
        assertTrue("the full hint wraps at 390", hint.lineCount >= 2)
        assertTrue("the second line must be drawn", !hint.hasVisualOverflow && !hint.isLineEllipsized(hint.lineCount - 1))
    }

    private val callOffDate get() = ui(unlock.plusSeconds(600)).let {
        it.copy(date = it.date!!.copy(callOff = CallOff(Instant.parse("2026-11-03T16:39:00Z"), meet)))
    }

    @Test
    fun `J holds the call-off card above the time and place card, with its two answers and the deadline`() = runComposeUiTest {
        setContent { DateScreen(callOffDate, zone = berlin) }
        onNodeWithText("Call it off?".uppercase()).assertExists()
        onNodeWithText("Leonie can't make it today and asks to call the date off together. If you agree, it won't count for either of you, and your chat with Leonie closes.").assertExists()
        onNodeWithText("No answer by 19:00 counts as Leonie's cancel.").assertExists()
        onNodeWithText("Keep the date").assertExists()
        onNodeWithText("Agree").assertExists()
        val callOff = onNodeWithTag(DATE_COORDINATE_TAG, useUnmergedTree = true).top()
        assertTrue("J sits above the time card", callOff < onNodeWithTag(DATE_TIME_CARD_TAG, useUnmergedTree = true).top())
    }

    @Test
    fun `Keep the date and Agree call the host's callbacks, once each`() = runComposeUiTest {
        var keep = 0
        var agree = 0
        setContent { DateScreen(callOffDate, zone = berlin, onKeepDate = { keep++ }, onAgreeCallOff = { agree++ }) }
        onNodeWithTag(DATE_CALLOFF_KEEP_TAG).performClick()
        onNodeWithTag(DATE_CALLOFF_AGREE_TAG).performClick()
        assertEquals(1, keep)
        assertEquals(1, agree)
    }

    @Test
    fun `with no host callbacks Keep the date and Agree keep their look but are disabled and do nothing`() = runComposeUiTest {
        setContent { DateScreen(callOffDate, zone = berlin, onKeepDate = null, onAgreeCallOff = null) }
        onNodeWithTag(DATE_CALLOFF_KEEP_TAG).assertIsNotEnabled().assertHasNoClickAction()
        onNodeWithTag(DATE_CALLOFF_AGREE_TAG).assertIsNotEnabled().assertHasNoClickAction()
        onNodeWithText("Keep the date").assertExists()
        onNodeWithText("Agree").assertExists()
    }

    @Test
    fun `with callbacks Keep the date and Agree are enabled buttons`() = runComposeUiTest {
        setContent { DateScreen(callOffDate, zone = berlin, onKeepDate = {}, onAgreeCallOff = {}) }
        onNodeWithTag(DATE_CALLOFF_KEEP_TAG).assertIsEnabled().assertHasClickAction()
        onNodeWithTag(DATE_CALLOFF_AGREE_TAG).assertIsEnabled().assertHasClickAction()
    }

    @Test
    fun `Cancel my date with no host callback is disabled and does nothing, with one it fires once`() = runComposeUiTest {
        var cancels = 0
        var host: (() -> Unit)? by androidx.compose.runtime.mutableStateOf(null)
        setContent { DateScreen(ui(), zone = berlin, onCancel = host) }
        onNodeWithText("Cancel my date").assertIsNotEnabled().assertHasNoClickAction()
        host = { cancels++ }
        waitForIdle()
        onNodeWithText("Cancel my date").assertIsEnabled().assertHasClickAction().performSemanticsAction(androidx.compose.ui.semantics.SemanticsActions.OnClick)
        assertEquals(1, cancels)
    }

    @Test
    fun `the label says Your meeting point, and Meeting place is gone`() = runComposeUiTest {
        setContent { DateScreen(ui(), zone = berlin) }
        onNodeWithText("Your meeting point:").assertExists()
        onAllNodesWithText("Meeting place:").assertCountEquals(0)
        onAllNodesWithText("Meeting place", substring = true).assertCountEquals(0)
    }

    @Test
    fun `How the date works reads the five proof rows`() = runComposeUiTest {
        setContent { DateScreen(ui(), zone = berlin) }
        onNodeWithText("Halfway between you.").assertExists()
        onNodeWithText("Tap I'm here at the meeting point").assertExists()
        onNodeWithText("From 18:50 to 19:30.").assertExists()
        onNodeWithText("End the date in the app when you\u2019re done").assertExists()
        onNodeWithText("Tap End date when your date is over.").assertExists()
        onAllNodesWithText("Check in when you arrive").assertCountEquals(0)
    }

    @Test
    fun `the intent card and About draw the record pill, never dates attended`() = runComposeUiTest {
        setContent { DateScreen(ui(), zone = berlin) }
        onAllNodesWithText("dates attended", substring = true).assertCountEquals(0)
        onAllNodesWithContentDescription(com.showup.designsystem.ShowUpCountCopy.CONFIRMED_OF.format(4, 5), useUnmergedTree = true).assertCountEquals(2)
    }

    @Test
    fun `the link reads Cancel my date, and is gone once your own I'm here is stored (G)`() = runComposeUiTest {
        var ui by mutableStateOf(ui())
        setContent { DateScreen(ui, zone = berlin) }
        onNodeWithText("Cancel my date").assertExists()
        onAllNodesWithText("Cancel this date").assertCountEquals(0)
        ui = ui(checkedIn = true)
        waitForIdle()
        onAllNodesWithText("Cancel my date").assertCountEquals(0)
        onAllNodesWithTag(DATE_QUIET_LINE_TAG, useUnmergedTree = true).assertCountEquals(0)
    }

    @Test
    fun `tapping Cancel my date calls onCancel exactly once (the host wires the sheet in SHOWUP-214)`() = runComposeUiTest {
        var cancels = 0
        val scroll = ScrollState(0)
        setContent { DateScreen(ui(), zone = berlin, onCancel = { cancels++ }, scroll = scroll) }
        // To the very end, as a thumb would: `performScrollTo` only brings the link into view, which can leave it under the
        // pinned TabBar. The link's tap target is the drawn text's own node (the tag sits on the centring row around it).
        runOnIdle { scroll.dispatchRawDelta(100_000f) }
        waitForIdle()
        onNodeWithText("Cancel my date").performClick()
        assertEquals(1, cancels)
    }

    @Test
    fun `H and I put the quiet line where the link was, no link`() = runComposeUiTest {
        var ui by mutableStateOf(ui().let { it.copy(date = it.date!!.copy(cancelLinkGone = CancelLinkGone.SuggestedTime)) })
        setContent { DateScreen(ui, zone = berlin) }
        onNodeWithText("You suggested another time. If you can't make it after all, call it off together in the chat once it opens at 17:30.").assertExists()
        onAllNodesWithText("Cancel my date").assertCountEquals(0)
        ui = ui().let { it.copy(date = it.date!!.copy(cancelLinkGone = CancelLinkGone.CantMakeIt)) }
        waitForIdle()
        onNodeWithText("You told Leonie you can't make it today. To end the date, call it off together in the chat.").assertExists()
        onAllNodesWithText("Cancel my date").assertCountEquals(0)
    }

    @Test
    fun `B unlocks the same card with Open chat`() = runComposeUiTest {
        setContent { DateScreen(ui(now = unlock), zone = berlin) }
        onNodeWithText("Open chat").assertExists()
        onAllNodesWithText("Messaging available", substring = true).assertCountEquals(0)
        val coordinate = onNodeWithTag(DATE_COORDINATE_TAG, useUnmergedTree = true).top()
        assertTrue(coordinate > onNodeWithTag(DATE_TIME_CARD_TAG, useUnmergedTree = true).top())
    }

    @Test
    fun `never a percentage, never Order Ride, never Match Mate content, and Report in every state`() = runComposeUiTest {
        var state by mutableStateOf(ui())
        setContent { DateScreen(state, zone = berlin) }
        for (s in listOf(ui(), ui(now = unlock), ui(now = unlock, unread = DateUnread(2, ChatReason.OnMyWay, null, unlock)))) {
            state = s
            waitForIdle()
            onAllNodesWithText("%", substring = true).assertCountEquals(0)
            onAllNodesWithText("Order Ride").assertCountEquals(0)
            onAllNodesWithText("Topics").assertCountEquals(0)
            onAllNodesWithText("Ice breakers").assertCountEquals(0)
            onNodeWithText("Report a problem", substring = true).assertExists()
        }
    }

    @Test
    fun `the footer slot draws nothing of its own, before your own I'm here or after (9 Nov)`() = runComposeUiTest {
        var state by mutableStateOf(ui())
        setContent { DateScreen(state, zone = berlin) }
        val tabBarBefore = onNodeWithTag(com.showup.designsystem.TAB_BAR_TAG, useUnmergedTree = true).top()
        for (checkedIn in listOf(false, true)) {
            state = ui(checkedIn = checkedIn)
            waitForIdle()
            for (word in listOf("Check-in", "End date", "End Date")) onAllNodesWithText(word).assertCountEquals(0)
            onAllNodesWithText("Your date with", substring = true).assertCountEquals(0)
            assertEquals(tabBarBefore, onNodeWithTag(com.showup.designsystem.TAB_BAR_TAG, useUnmergedTree = true).top(), 0.5f)
        }
    }

    @Test
    fun `the slot swaps on the viewer's own I'm here - the I'm here bar before, the status bar after (R15)`() = runComposeUiTest {
        var state by mutableStateOf(ui())
        setContent {
            DateScreen(
                state, zone = berlin,
                imHereBar = { androidx.compose.material3.Text("I'm here bar") },
                statusBar = { androidx.compose.material3.Text("Status bar") },
            )
        }
        onNodeWithText("I'm here bar").assertExists()
        onAllNodesWithText("Status bar").assertCountEquals(0)
        state = ui(checkedIn = true)
        waitForIdle()
        onNodeWithText("Status bar").assertExists()
        onAllNodesWithText("I'm here bar").assertCountEquals(0)
        // Both here: still the status bar (K becomes M inside it), never the I'm here bar again.
        state = state.copy(date = state.date?.copy(imHere = hereAt(meet, you = true, partnerAt = meet)))
        waitForIdle()
        onNodeWithText("Status bar").assertExists()
    }

    @Test
    fun `a failed first load says so with Try again in place of the content, the TabBar kept, waiting while it reloads`() = runComposeUiTest {
        var retries = 0
        var state by mutableStateOf(DateUi(now = ui().now, loading = false, failed = com.showup.api.CallFailure.Network))
        setContent { DateScreen(state, zone = berlin, onRetry = { retries++ }) }
        onNodeWithText("Couldn't load your date. Check your connection and try again.").assertExists()
        onNodeWithTag(com.showup.designsystem.TAB_BAR_TAG, useUnmergedTree = true).assertExists()
        onNodeWithText("Try again").performClick()
        assertEquals(1, retries)
        state = state.copy(loading = true)
        waitForIdle()
        onNodeWithText("Couldn't load your date. Check your connection and try again.").assertExists()
        onNodeWithText("Try again").performClick()
        assertEquals("inert while it loads", 1, retries)
    }

    @Test
    fun `Copy reads Copied while the view model says so`() = runComposeUiTest {
        var state by mutableStateOf(ui())
        setContent { DateScreen(state, zone = berlin) }
        onNodeWithText("Copy").assertExists()
        state = ui(copied = true)
        waitForIdle()
        onNodeWithText("Copied").assertExists()
    }

    @Test
    fun `nothing that is not shared is drawn, so no intent line with different motivations`() = runComposeUiTest {
        val different = date().copy(motivationThem = "casual", sharedVibes = emptyList(), sharedInterests = emptyList())
        setContent { DateScreen(DateUi(date = different, now = locked, loading = false), zone = berlin) }
        onAllNodesWithText("MUTUAL INTENT").assertCountEquals(0)
        onNodeWithText("LEONIE'S SHOW-UP").assertExists()
        onAllNodesWithText("YOU BOTH WANT").assertCountEquals(0)
        onAllNodesWithText("WHAT YOU HAVE IN COMMON").assertCountEquals(0)
    }

    // ── Date 03 · N, the other person is here (SHOWUP-211) ─────────────────────────────────────

    private fun arrivalUi(now: Instant, partnerAt: Instant, you: Boolean = false, seenAt: Instant? = null) =
        DateUi(date = date().copy(imHere = hereAt(meet, you = you, partnerAt = partnerAt)), now = now, loading = false, arrivalSeenAt = seenAt)

    @Test
    fun `N - the other person's I'm here draws the orange card above the time and place card, I'm here over Scan`() = runComposeUiTest {
        val now = meet.minusSeconds(4 * 60)
        var taps = 0
        var scans = 0
        setContent { DateScreen(arrivalUi(now, now.minusSeconds(10)), zone = berlin, onImHere = { taps++ }, onScan = { scans++ }) }
        val card = onNodeWithTag(DATE_ARRIVAL_TAG, useUnmergedTree = true).top()
        val time = onNodeWithTag(DATE_TIME_CARD_TAG, useUnmergedTree = true).top()
        assertTrue("the card is hoisted", card < time)
        onNodeWithText("IS HERE").assertExists()
        onNodeWithText("is here · now").assertExists()
        onNodeWithText("Leonie is here at your meeting point.").assertExists()
        val tap = onNodeWithTag(DATE_IM_HERE_TAP_TAG).top()
        val scan = onNodeWithTag(DATE_IM_HERE_SCAN_TAG).top()
        assertTrue("I'm here is the main action, first", tap < scan)
        onNodeWithText("Scan Leonie’s code").assertExists()
        onAllNodesWithText("Open chat").assertCountEquals(0)
        onNodeWithTag(DATE_IM_HERE_TAP_TAG).performClick()
        onNodeWithTag(DATE_IM_HERE_SCAN_TAG).performClick()
        assertEquals(1, taps)
        assertEquals(1, scans)
        for (tag in listOf(DATE_IM_HERE_TAP_TAG, DATE_IM_HERE_SCAN_TAG)) {
            val b = onNodeWithTag(tag).fetchSemanticsNode().boundsInRoot
            assertTrue("$tag is at least 44 tall", b.height >= with(density) { 44.dp.toPx() } - 1f)
        }
    }

    // ── Addendum 1 (SHOWUP-216): the card from meet + 30 ───────────────────────────────────────

    private val closedNow = meet.plusSeconds(31 * 60)

    @Test
    fun `N after meet plus 30 - no I'm here, the closed line, Scan filled in its place, then Open chat`() = runComposeUiTest {
        var taps = 0
        var scans = 0
        var chat = 0
        setContent {
            DateScreen(
                arrivalUi(closedNow, closedNow.minusSeconds(40 * 60)), zone = berlin,
                onImHere = { taps++ }, onScan = { scans++ }, onOpenChat = { chat++ },
            )
        }
        onAllNodesWithTag(DATE_IM_HERE_TAP_TAG).assertCountEquals(0)
        onAllNodesWithText("I’m here").assertCountEquals(0)
        onNodeWithText("The I’m here window has closed. If Leonie is with you, scan Leonie’s code.").assertExists()
        val line = onNodeWithTag(DATE_IM_HERE_CLOSED_LINE_TAG).top()
        val scan = onNodeWithTag(DATE_IM_HERE_SCAN_TAG).top()
        val open = onNodeWithTag(DATE_IM_HERE_OPEN_CHAT_TAG).top()
        assertTrue("line, then Scan, then Open chat", line < scan && scan < open)
        onNodeWithText("Scan Leonie’s code").assertExists()
        onNodeWithText("Open chat").assertExists()
        onNodeWithTag(DATE_IM_HERE_SCAN_TAG).performClick()
        onNodeWithTag(DATE_IM_HERE_OPEN_CHAT_TAG).performClick()
        assertEquals(0, taps)
        assertEquals(1, scans)
        assertEquals(1, chat)
        // Scan is the main action's size (min 48), Open chat the secondary's (min 46).
        val scanH = onNodeWithTag(DATE_IM_HERE_SCAN_TAG).fetchSemanticsNode().boundsInRoot.height
        val chatH = onNodeWithTag(DATE_IM_HERE_OPEN_CHAT_TAG).fetchSemanticsNode().boundsInRoot.height
        assertEquals("Scan is 48 dp", with(density) { 48.dp.toPx() }, scanH, 1f)
        assertEquals("Open chat is 46 dp", with(density) { 46.dp.toPx() }, chatH, 1f)
    }

    @Test
    fun `N flips in place when the clock passes meet plus 30, and until then is unchanged`() = runComposeUiTest {
        val before = meet.plusSeconds(30 * 60).minusSeconds(1)
        var now by mutableStateOf(before)
        setContent { DateScreen(DateUi(date = date().copy(imHere = hereAt(meet, partnerAt = meet.minusSeconds(60))), now = now, loading = false), zone = berlin) }
        onNodeWithTag(DATE_IM_HERE_TAP_TAG).assertExists()
        onAllNodesWithTag(DATE_IM_HERE_CLOSED_LINE_TAG).assertCountEquals(0)
        // The edge instant is still open (inclusive, like the bar and the server); one second later it is closed.
        now = meet.plusSeconds(30 * 60)
        waitForIdle()
        onNodeWithTag(DATE_IM_HERE_TAP_TAG).assertExists()
        now = meet.plusSeconds(30 * 60 + 1)
        waitForIdle()
        onAllNodesWithTag(DATE_IM_HERE_TAP_TAG).assertCountEquals(0)
        onNodeWithTag(DATE_IM_HERE_CLOSED_LINE_TAG).assertExists()
    }

    @Test
    fun `N after meet plus 30 with this person's own I'm here is still just Open chat`() = runComposeUiTest {
        setContent { DateScreen(arrivalUi(closedNow, closedNow.minusSeconds(40 * 60), you = true), zone = berlin) }
        onAllNodesWithTag(DATE_IM_HERE_CLOSED_LINE_TAG).assertCountEquals(0)
        onAllNodesWithTag(DATE_IM_HERE_SCAN_TAG).assertCountEquals(0)
        onNodeWithText("Open chat").assertExists()
    }

    @Test
    fun `N from meet plus 2 h - no Scan, as the bar, the closed line and Open chat stay, and a second before it Scan is there`() = runComposeUiTest {
        // The server refuses every scan from meet + 2 h (dateOver), so the card offers none, as the bar does not.
        var now by mutableStateOf(meet.plusSeconds(2 * 60 * 60).minusSeconds(1))
        var chat = 0
        setContent { DateScreen(arrivalUi(now, meet.plusSeconds(20 * 60)), zone = berlin, onOpenChat = { chat++ }) }
        onNodeWithTag(DATE_IM_HERE_SCAN_TAG).assertExists()
        onNodeWithTag(DATE_IM_HERE_CLOSED_LINE_TAG).assertExists()
        now = meet.plusSeconds(2 * 60 * 60)
        waitForIdle()
        onAllNodesWithTag(DATE_IM_HERE_SCAN_TAG).assertCountEquals(0)
        onAllNodesWithText("Scan Leonie’s code").assertCountEquals(0)
        onAllNodesWithTag(DATE_IM_HERE_TAP_TAG).assertCountEquals(0)
        onNodeWithTag(DATE_IM_HERE_CLOSED_LINE_TAG).assertExists()
        onNodeWithTag(DATE_IM_HERE_OPEN_CHAT_TAG).performClick()
        assertEquals(1, chat)
    }

    @Test
    fun `N's filled button centres its label when it wraps at the largest type`() = runComposeUiTest {
        // 320 wide at 200 % type: `Scan Leonie's code` cannot fit one line beside its camera.
        setContent {
            val d = LocalDensity.current
            CompositionLocalProvider(LocalDensity provides Density(d.density, fontScale = 2f)) {
                Box(Modifier.width(320.dp)) { DateScreen(arrivalUi(closedNow, closedNow.minusSeconds(40 * 60)), zone = berlin) }
            }
        }
        val node = onNodeWithText("Scan Leonie’s code", useUnmergedTree = true).fetchSemanticsNode()
        val layout = mutableListOf<TextLayoutResult>().also { node.config[SemanticsActions.GetTextLayoutResult].action!!.invoke(it) }.first()
        assertTrue("the label wraps here, or this test proves nothing (${layout.lineCount} line)", layout.lineCount >= 2)
        // Start-aligned, every line starts at 0; centred, the shorter line is inset.
        val insets = (0 until layout.lineCount).map { layout.getLineLeft(it) }
        assertTrue("a wrapped line sits in the middle of the pill, not at its start: $insets", insets.any { it > 1f })
    }

    @Test
    fun `N - its time is the clock once past the minute`() = runComposeUiTest {
        val now = meet.minusSeconds(4 * 60)
        setContent { DateScreen(arrivalUi(now, meet.minusSeconds(8 * 60)), zone = berlin) }
        onNodeWithText("is here · 18:52").assertExists()
    }

    @Test
    fun `N - once this person is here too, Open chat instead, and it opens the chat`() = runComposeUiTest {
        val now = meet.minusSeconds(4 * 60)
        var chat = 0
        setContent { DateScreen(arrivalUi(now, now.minusSeconds(10), you = true), zone = berlin, onOpenChat = { chat++ }) }
        onAllNodesWithText("Scan Leonie’s code").assertCountEquals(0)
        onNodeWithText("Open chat").performClick()
        assertEquals(1, chat)
    }

    @Test
    fun `N - a card this phone cleared is gone, and the plain Coordinate card is back`() = runComposeUiTest {
        val now = meet.minusSeconds(4 * 60)
        val at = now.minusSeconds(60)
        setContent { DateScreen(arrivalUi(now, at, you = true, seenAt = at), zone = berlin) }
        onAllNodesWithText("IS HERE").assertCountEquals(0)
        onAllNodesWithTag(DATE_ARRIVAL_TAG, useUnmergedTree = true).assertCountEquals(0)
        onNodeWithTag(DATE_COORDINATE_TAG, useUnmergedTree = true).assertExists()
    }
}
