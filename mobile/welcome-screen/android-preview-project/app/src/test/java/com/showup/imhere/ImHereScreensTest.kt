/*
 * ImHereScreensTest.kt
 * ShowUp · Date 03's screens, one test per frame (SHOWUP-211): the ticket's copy exactly, the buttons in the
 * reference's order and what each one calls, the states each frame has (B disabled, C's scan, K's two buttons, M's
 * one, Q with and without its card, the code loading), and every target at 44 dp
 */
package com.showup.imhere

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.SemanticsNodeInteraction
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.runComposeUiTest
import androidx.compose.ui.unit.dp
import com.showup.date.end.END_BAR_BUTTON_TAG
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
class ImHereScreensTest {
    private val token = FakeImHereStore.TOKEN

    private fun ui(popup: ImHerePopup?, partnerHere: Boolean = false, code: QrCode = QrCode.Ready(token), busy: Boolean = false) =
        ImHereUi(state = ImHereState.None, window = ImHereWindow.Open, partnerHere = partnerHere, popup = popup, code = code, busy = busy)

    /** Records which verb each button called, in order. */
    private class Calls {
        val made = mutableListOf<String>()
        val actions = ImHereActions(
            onClose = { made += "close" },
            onRetry = { made += "retry" },
            onAlternative = { made += "alternative" },
            onPartnerGuard = { made += "guard" },
            onNotYet = { made += "notYet" },
            onConfirmPartner = { made += "confirm" },
            onOpenSettings = { made += "settings" },
        )
    }

    private fun androidx.compose.ui.test.ComposeUiTest.assertText(vararg texts: String) =
        texts.forEach { onNodeWithText(it).assertExists() }

    private fun SemanticsNodeInteraction.top() = fetchSemanticsNode().boundsInRoot.top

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

    private fun androidx.compose.ui.test.ComposeUiTest.sheet(ui: ImHereUi, calls: Calls = Calls(), question: String? = "What was the best part of your week so far?") =
        setContent { ImHereSheetHost(ui, "Leonie", "Cafe Krone", question, calls.actions) }

    // ── A · B · C, the bar ──────────────────────────────────────────────────────────────────────

    @Test
    fun `A - the bar's copy with the window's times, and I'm here taps`() = runComposeUiTest {
        var taps = 0
        setContent { ImHereBar("Leonie", ImHereWindow.Open, "18:50", "19:30", onTap = { taps++ }, onShowCode = {}, onScan = {}) }
        assertText("Your date with Leonie", "Tap at your meeting point — from 18:50 to 19:30.", "I’m here")
        onNodeWithTag(IM_HERE_BAR_BUTTON_TAG).performClick()
        assertEquals(1, taps)
        onAllNodesWithTag(IM_HERE_BAR_SCAN_TAG).assertCountEquals(0)
        assertTargets()
    }

    @Test
    fun `B - before the window the button reads From 18 50 and is disabled`() = runComposeUiTest {
        var taps = 0
        setContent { ImHereBar("Leonie", ImHereWindow.Before, "18:50", "19:30", onTap = { taps++ }, onShowCode = {}, onScan = {}) }
        onNodeWithText("From 18:50").assertExists()
        onNodeWithTag(IM_HERE_BAR_BUTTON_TAG).assertIsNotEnabled()
        onNodeWithTag(IM_HERE_BAR_BUTTON_TAG).performClick()
        assertEquals(0, taps)
        onAllNodesWithText("I’m here").assertCountEquals(0)
    }

    @Test
    fun `C - after the window, the closed line and the two buttons side by side under it, equal and full width`() = runComposeUiTest {
        var scans = 0
        var shows = 0
        setContent { ImHereBar("Leonie", ImHereWindow.Closed, "18:50", "19:30", onTap = {}, onShowCode = { shows++ }, onScan = { scans++ }) }
        assertText(
            "Your date with Leonie", "The I’m here window has closed. With Leonie? One of you shows a code, the other scans it.",
            "Show my code", "Scan Leonie’s code",
        )
        onAllNodesWithTag(IM_HERE_BAR_BUTTON_TAG).assertCountEquals(0)
        val bar = onNodeWithTag(IM_HERE_BAR_TAG).fetchSemanticsNode().boundsInRoot
        val scan = onNodeWithTag(IM_HERE_BAR_SCAN_TAG).fetchSemanticsNode().boundsInRoot
        val sixteen = with(density) { 16.dp.toPx() }
        val show = onNodeWithTag(IM_HERE_BAR_SHOW_TAG).fetchSemanticsNode().boundsInRoot
        assertEquals("one row", show.top, scan.top, 0.5f)
        assertEquals("full width inside the 16 padding", bar.width - 2 * sixteen, scan.right - show.left, 1f)
        assertEquals("gap 8", sixteen / 2, scan.left - show.right, 1f)
        assertEquals("equal halves", show.width, scan.width, 1f)
        assertTrue("under the text", scan.top > onNodeWithTag(IM_HERE_BAR_TILE_TAG).fetchSemanticsNode().boundsInRoot.bottom)
        onNodeWithTag(IM_HERE_BAR_SCAN_TAG).performClick()
        onNodeWithTag(IM_HERE_BAR_SHOW_TAG).performClick()
        assertEquals(1 to 1, scans to shows)
        assertTargets()
    }

    @Test
    fun `C - from the date's end on there is no button, only the closed line`() = runComposeUiTest {
        setContent { ImHereBar("Leonie", ImHereWindow.Closed, "18:50", "19:30", onTap = {}, onShowCode = {}, onScan = {}, scanShown = false) }
        assertText("Your date with Leonie", "The I’m here window has closed. With Leonie? One of you shows a code, the other scans it.")
        onAllNodesWithTag(IM_HERE_BAR_SHOW_TAG).assertCountEquals(0)
        onAllNodesWithTag(IM_HERE_BAR_SCAN_TAG).assertCountEquals(0)
        onAllNodesWithTag(IM_HERE_BAR_BUTTON_TAG).assertCountEquals(0)
    }

    // ── K · M, the status bar ───────────────────────────────────────────────────────────────────

    @Test
    fun `K - the question over Leonie is here and End date, stacked under the text, each answering`() = runComposeUiTest {
        var partner = 0
        var end = 0
        setContent { DateStatusBar("Leonie", onEnd = { end++ }, onPartnerHere = { partner++ }) }
        assertText("Your date with Leonie", "Is Leonie with you? Tap Leonie is here.", "Leonie is here", "End date")
        val tile = onNodeWithTag(com.showup.date.end.END_BAR_TILE_TAG).fetchSemanticsNode().boundsInRoot
        val leonie = onNodeWithTag(STATUS_BAR_PARTNER_TAG).fetchSemanticsNode().boundsInRoot
        val endDate = onNodeWithTag(END_BAR_BUTTON_TAG).fetchSemanticsNode().boundsInRoot
        assertTrue("the buttons are under the text", leonie.top > tile.bottom)
        assertTrue("{name} is here first, End date second, in one row at 390", leonie.left < endDate.left)
        assertEquals("one row", leonie.top, endDate.top, 1f)
        onNodeWithTag(STATUS_BAR_PARTNER_TAG).performClick()
        onNodeWithTag(END_BAR_BUTTON_TAG).performClick()
        assertEquals(1, partner)
        assertEquals(1, end)
        assertTargets()
    }

    @Test
    fun `M - End date only, with its line`() = runComposeUiTest {
        var end = 0
        setContent { DateStatusBar("Leonie", onEnd = { end++ }) }
        assertText("Your date with Leonie", "Tap End date when your date is finished.", "End date")
        onAllNodesWithTag(STATUS_BAR_PARTNER_TAG).assertCountEquals(0)
        onAllNodesWithText("Leonie is here").assertCountEquals(0)
        onNodeWithTag(END_BAR_BUTTON_TAG).performClick()
        assertEquals(1, end)
        assertTargets()
    }

    @Test
    fun `K with the end routes off keeps Leonie is here and draws no End date`() = runComposeUiTest {
        setContent { DateStatusBar("Leonie", onEnd = null, onPartnerHere = {}) }
        onNodeWithText("Leonie is here").assertExists()
        onAllNodesWithText("End date").assertCountEquals(0)
    }

    // ── D · E · F · G ───────────────────────────────────────────────────────────────────────────

    @Test
    fun `D - checking, the place named, and Cancel closes`() = runComposeUiTest {
        val calls = Calls()
        sheet(ui(ImHerePopup.Locating), calls)
        assertText("Checking your location…", "Stay at your meeting point, Cafe Krone. This takes a few seconds.", "Cancel")
        onNodeWithText("Cancel").performClick()
        assertEquals(listOf("close"), calls.made)
        assertTargets()
    }

    @Test
    fun `E - no fix, Try again, Show your code instead and Not now, in that order`() = runComposeUiTest {
        val calls = Calls()
        sheet(ui(ImHerePopup.NoFix), calls)
        assertText("We couldn’t find your location", "Check your signal, then try again.")
        val again = onNodeWithText("Try again").top()
        val instead = onNodeWithText("Show your code instead").top()
        val notNow = onNodeWithText("Not now").top()
        assertTrue(again < instead && instead < notNow)
        onNodeWithText("Try again").performClick()
        onNodeWithText("Show your code instead").performClick()
        onNodeWithText("Not now").performClick()
        assertEquals(listOf("retry", "alternative", "close"), calls.made)
        assertTargets()
    }

    @Test
    fun `G - too far, the place named, no distance, once Leonie is here the second button scans her code`() = runComposeUiTest {
        var state by mutableStateOf(ui(ImHerePopup.TooFar))
        setContent { ImHereSheetHost(state, "Leonie", "Cafe Krone", null, ImHereActions()) }
        assertText("You’re too far away from the meeting point", "Move closer to Cafe Krone and try again.", "Show your code instead")
        // No distance, ever (6 Dec 2026): no number of metres anywhere on the sheet.
        for (d in listOf("50", "metre", " m ", " m.")) onAllNodesWithText(d, substring = true).assertCountEquals(0)
        state = ui(ImHerePopup.TooFar, partnerHere = true)
        waitForIdle()
        onNodeWithText("Scan Leonie’s code").assertExists()
        onAllNodesWithText("Show your code instead").assertCountEquals(0)
    }

    @Test
    fun `Approx - Precise location is off, Open settings in Try again's place, then the code and Not now`() = runComposeUiTest {
        val calls = Calls()
        var state by mutableStateOf(ui(ImHerePopup.Approx))
        setContent { ImHereSheetHost(state, "Leonie", "Cafe Krone", null, calls.actions) }
        assertText(
            "Precise location is off",
            "I’m here needs your precise location to check you’re at Cafe Krone. Turn it on for Show Up, or show your code instead.",
            "Open settings", "Show your code instead", "Not now",
        )
        onAllNodesWithText("Try again").assertCountEquals(0)
        // No "move closer", no distance, never "too far".
        for (d in listOf("closer", "too far", "metre")) onAllNodesWithText(d, substring = true).assertCountEquals(0)
        val primary = onNodeWithTag(IM_HERE_PRIMARY_TAG).top()
        val instead = onNodeWithText("Show your code instead").top()
        val notNow = onNodeWithText("Not now").top()
        assertTrue(primary < instead && instead < notNow)
        onNodeWithText("Open settings").performClick()
        onNodeWithText("Show your code instead").performClick()
        onNodeWithText("Not now").performClick()
        assertEquals(listOf("settings", "alternative", "close"), calls.made)
        assertTargets()
        // {name} already here: the same E / G rule, the second button scans.
        state = ui(ImHerePopup.Approx, partnerHere = true)
        waitForIdle()
        onNodeWithText("Scan Leonie’s code").assertExists()
        onAllNodesWithText("Show your code instead").assertCountEquals(0)
        assertEquals("Precise location is off", sheetLabel(ImHerePopup.Approx, "Leonie"))
    }

    @Test
    fun `Approx - the app settings intent is the package's details page`() {
        val intent = appSettingsIntent("com.showup")
        assertEquals(android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS, intent.action)
        assertEquals("package:com.showup", intent.data.toString())
    }

    @Test
    fun `F - not saved, Try again and Not now only`() = runComposeUiTest {
        sheet(ui(ImHerePopup.NotSaved))
        assertText("Couldn’t save your I’m here", "Check your connection and try again.", "Try again", "Not now")
        onAllNodesWithTag(IM_HERE_SECONDARY_TAG).assertCountEquals(0)
        assertTargets()
    }

    // ── H · I · L, the code ─────────────────────────────────────────────────────────────────────

    @Test
    fun `H - Confirmed, You're here, the real code, Done, and the link to J`() = runComposeUiTest {
        val calls = Calls()
        sheet(ui(ImHerePopup.QrFirst), calls)
        assertText(
            "CONFIRMED", "You’re here", "We’ve let Leonie know. When Leonie arrives, let Leonie scan this.",
            "Only works for this date, tonight.", "Done", "Confirm Leonie is here instead",
        )
        onNodeWithTag(IM_HERE_CODE_TAG).assertExists()
        onNodeWithContentDescription("Your I’m here code").assertExists()
        onNodeWithText("Done").performClick()
        onNodeWithText("Confirm Leonie is here instead").performClick()
        assertEquals(listOf("close", "guard"), calls.made)
        assertTargets()
    }

    @Test
    fun `I - not confirmed - no eyebrow, no link`() = runComposeUiTest {
        sheet(ui(ImHerePopup.QrFallback))
        assertText("Show Leonie your code", "Your location couldn’t confirm you. When Leonie scans this, you’re both confirmed.", "Done")
        onAllNodesWithTag(IM_HERE_CONFIRMED_TAG).assertCountEquals(0)
        onAllNodesWithText("Confirm Leonie is here instead").assertCountEquals(0)
    }

    @Test
    fun `Show my code after the window - I's title, its own body, no eyebrow, no link`() = runComposeUiTest {
        sheet(ui(ImHerePopup.QrClosed))
        assertText(
            "Show Leonie your code", "The I’m here window has closed, but a scan still works. When Leonie scans this, you’re both confirmed.",
            "Only works for this date, tonight.", "Done",
        )
        onAllNodesWithTag(IM_HERE_CONFIRMED_TAG).assertCountEquals(0)
        onAllNodesWithText("Confirm Leonie is here instead").assertCountEquals(0)
    }

    @Test
    fun `L - from the bar - no eyebrow, the link to J`() = runComposeUiTest {
        sheet(ui(ImHerePopup.QrArrived))
        assertText("Let Leonie scan your code", "When Leonie scans this, you’re both confirmed.", "Confirm Leonie is here instead")
        onAllNodesWithTag(IM_HERE_CONFIRMED_TAG).assertCountEquals(0)
    }

    @Test
    fun `a code on its way or failed holds its place with no words in it, the same size as the code`() = runComposeUiTest {
        var state by mutableStateOf(ui(ImHerePopup.QrFirst))
        setContent { ImHereSheetHost(state, "Leonie", "Cafe Krone", null, ImHereActions()) }
        val drawn = onNodeWithTag(IM_HERE_CODE_TAG).fetchSemanticsNode().boundsInRoot
        for (code in listOf(QrCode.Loading, QrCode.Failed)) {
            state = ui(ImHerePopup.QrFirst, code = code)
            waitForIdle()
            onAllNodesWithTag(IM_HERE_CODE_TAG).assertCountEquals(0)
            val pending = onNodeWithTag(IM_HERE_CODE_PENDING_TAG).fetchSemanticsNode().boundsInRoot
            assertEquals(drawn.width, pending.width, 0.5f)
            assertEquals(drawn.height, pending.height, 0.5f)
        }
        val size = with(density) { 196.dp.toPx() }
        assertEquals(size, drawn.width, 1f)
    }

    // ── J ───────────────────────────────────────────────────────────────────────────────────────

    @Test
    fun `J - Not yet first, Yes second, both inert while the confirm is on its way`() = runComposeUiTest {
        val calls = Calls()
        var state by mutableStateOf(ui(ImHerePopup.PartnerGuard))
        setContent { ImHereSheetHost(state, "Leonie", "Cafe Krone", null, calls.actions) }
        assertText("Confirm Leonie is here?", "This confirms Leonie came. It can’t be undone.")
        assertTrue(onNodeWithText("Not yet").top() < onNodeWithText("Yes, Leonie is here").top())
        onNodeWithText("Not yet").performClick()
        onNodeWithText("Yes, Leonie is here").performClick()
        assertEquals(listOf("notYet", "confirm"), calls.made)
        state = ui(ImHerePopup.PartnerGuard, busy = true)
        waitForIdle()
        onNodeWithTag(IM_HERE_PRIMARY_TAG).assertIsNotEnabled()
        onNodeWithTag(IM_HERE_SECONDARY_TAG).assertIsNotEnabled()
    }

    // ── Q ───────────────────────────────────────────────────────────────────────────────────────

    @Test
    fun `Q - both here, the ice breaker card, Let's go`() = runComposeUiTest {
        val calls = Calls()
        sheet(ui(ImHerePopup.BothHere), calls)
        assertText(
            "You’re both here", "Enjoy your date with Leonie.", "YOUR ICE BREAKER",
            "What was the best part of your week so far?", "Leonie gets a different one.", "Let’s go",
        )
        onNodeWithText("Let’s go").performClick()
        assertEquals(listOf("close"), calls.made)
        assertTargets()
    }

    @Test
    fun `Q with no list draws no card`() = runComposeUiTest {
        sheet(ui(ImHerePopup.BothHere), question = null)
        assertText("You’re both here", "Enjoy your date with Leonie.", "Let’s go")
        onAllNodesWithTag(IM_HERE_ICE_BREAKER_TAG).assertCountEquals(0)
        onAllNodesWithText("YOUR ICE BREAKER").assertCountEquals(0)
        onAllNodesWithText("Leonie gets a different one.").assertCountEquals(0)
    }

    // ── O · P, the scanner ──────────────────────────────────────────────────────────────────────

    @Test
    fun `O - the title, the viewfinder and the hint, the cross leaves`() = runComposeUiTest {
        var closes = 0
        setContent { ImHereScanner("Leonie", error = false, onCancel = { closes++ }, onRetry = {}) }
        assertText("Scan Leonie’s code", "Point your camera at the code on Leonie’s phone.")
        onNodeWithTag(IM_HERE_VIEWFINDER_TAG, useUnmergedTree = true).assertExists()
        onAllNodesWithTag(IM_HERE_SCAN_ERROR_TAG).assertCountEquals(0)
        onNodeWithContentDescription("Close").performClick()
        assertEquals(1, closes)
        val frame = onNodeWithTag(IM_HERE_VIEWFINDER_TAG, useUnmergedTree = true).fetchSemanticsNode().boundsInRoot
        assertEquals(with(density) { 250.dp.toPx() }, frame.width, 1f)
        assertTargets()
    }

    @Test
    fun `P - the error box and Try again under the viewfinder, no hint and no line`() = runComposeUiTest {
        var retries = 0
        setContent { ImHereScanner("Leonie", error = true, onCancel = {}, onRetry = { retries++ }) }
        assertText("That code didn’t work. Make sure it’s Leonie’s code for tonight, then try again.", "Try again")
        onAllNodesWithText("Point your camera at the code on Leonie’s phone.").assertCountEquals(0)
        onAllNodesWithTag(IM_HERE_SCAN_LINE_TAG, useUnmergedTree = true).assertCountEquals(0)
        val frame = onNodeWithTag(IM_HERE_VIEWFINDER_TAG, useUnmergedTree = true).top()
        assertTrue(frame < onNodeWithTag(IM_HERE_SCAN_ERROR_TAG).top())
        onNodeWithText("Try again").performClick()
        assertEquals(1, retries)
        assertTargets()
    }

    @Test
    fun `the scanner is full screen over the screen, no sheet with it, and what is under it is hidden from TalkBack`() = runComposeUiTest {
        var under = 0
        setContent {
            ImHereOver(ui(ImHerePopup.Scanner), "Leonie", "Cafe Krone", null, ImHereActions()) {
                androidx.compose.material3.Button(onClick = { under++ }) { androidx.compose.material3.Text("Behind") }
            }
        }
        onAllNodesWithTag(IM_HERE_SHEET_TAG).assertCountEquals(0)
        onNodeWithTag(IM_HERE_SCANNER_TAG).assertExists()
        // Hidden from TalkBack as well as from touch.
        onAllNodesWithText("Behind").assertCountEquals(0)
        assertEquals(0, under)
    }

    // ── the Report entry (built here; Date 06 wires it) ─────────────────────────────────────────

    @Test
    fun `Tap I'm here first, inside the window and outside it`() = runComposeUiTest {
        var window by mutableStateOf(ImHereWindow.Open)
        var taps = 0
        var notNow = 0
        setContent { ImHereFirstSheet(window, "18:50", onImHere = { taps++ }, onNotNow = { notNow++ }) }
        assertText("Tap I’m here first.", "So we know you made it to the meeting point.", "I’m here", "Not now")
        onNodeWithText("I’m here").performClick()
        onNodeWithText("Not now").performClick()
        assertEquals(1, taps)
        assertEquals(1, notNow)
        window = ImHereWindow.Before
        waitForIdle()
        onNodeWithText("I’m here opens at 18:50.").assertExists()
        onAllNodesWithText("I’m here").assertCountEquals(0)
        // After meet + 30 the window never reopens: no line, no button, Not now still leaves.
        window = ImHereWindow.Closed
        waitForIdle()
        onAllNodesWithText("I’m here opens at 18:50.").assertCountEquals(0)
        onAllNodesWithText("So we know you made it to the meeting point.").assertCountEquals(0)
        onAllNodesWithText("I’m here").assertCountEquals(0)
        onNodeWithText("Tap I’m here first.").assertExists()
        onNodeWithText("Not now").performClick()
        assertEquals(2, notNow)
    }

    @Test
    fun `every string on these screens is the ticket's - none says check-in`() {
        for (s in ImHereCopy.ALL) assertTrue(s, !s.contains("check-in", ignoreCase = true) && !s.contains("checked in", ignoreCase = true))
    }
}
