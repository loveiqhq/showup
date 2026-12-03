/*
 * ScreenRatingHitAreaAndMutationTest.kt
 * ShowUp · Review 01 fix round 1: the follow-up inputs answer over their whole visible box, and the tests that make a
 * mutation of the tab lock, the hidden blocks, the slots, the hero payload or an entrance fail (SHOWUP-203)
 */
package com.showup.review

import androidx.compose.foundation.layout.Box
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.ComposeUiTest
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.assertIsFocused
import androidx.compose.ui.test.assertIsNotFocused
import androidx.compose.ui.test.assertIsNotSelected
import androidx.compose.ui.test.click
import androidx.compose.ui.test.getBoundsInRoot
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.StateRestorationTester
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.runComposeUiTest
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.height
import androidx.compose.ui.unit.width
import androidx.compose.ui.test.junit4.createComposeRule
import org.junit.Rule
import com.showup.api.Outcome
import com.showup.api.generated.model.SubmitReviewDto
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.UnconfinedTestDispatcher
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.setMain
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

private class OkRepository : ReviewRepository {
    override suspend fun submit(dateId: String, body: SubmitReviewDto): Outcome<Unit> = Outcome.Ok(Unit)
}

private const val TAB_HINT = "Search reopens after your review and your Show-up Rate."

@OptIn(ExperimentalTestApi::class, ExperimentalCoroutinesApi::class)
@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], qualifiers = "w390dp-h844dp-xhdpi")
class ScreenRatingHitAreaAndMutationTest {
    private val subject = ReviewSubject("d1", "1", "Leonie", "Cafe Krone", "19:00", "met")

    @Before fun main() {
        Dispatchers.setMain(UnconfinedTestDispatcher())
        // Motion ON, stated: the entrance tests mean nothing if the animator scale is 0 (then every entrance is instant).
        val resolver = androidx.test.core.app.ApplicationProvider.getApplicationContext<android.content.Context>().contentResolver
        android.provider.Settings.Global.putFloat(resolver, android.provider.Settings.Global.ANIMATOR_DURATION_SCALE, 1f)
    }

    @After fun reset() = Dispatchers.resetMain()

    private fun model() = ReviewViewModel(OkRepository()).also { it.load(subject) }

    @Composable
    private fun Screen(
        vm: ReviewViewModel,
        onSettings: () -> Unit = {},
        hero: (@Composable () -> Unit)? = null,
        youFollowUp: (@Composable () -> Unit)? = null,
        partnerFollowUp: (@Composable () -> Unit)? = null,
    ) {
        val ui by vm.ui.collectAsState()
        ScreenRating(
            ui = ui, name = subject.name, place = subject.place, time = subject.time,
            onSelfAttendance = vm::selfAttendance, onPartnerAttendance = vm::partnerAttendance,
            onMetPlace = vm::metPlace, onPlaceText = vm::placeText, onMetTime = vm::metTime, onTimeText = vm::timeText,
            onVibe = vm::vibe, onCharm = vm::toggleCharm, onSend = vm::send, onSettings = onSettings,
            hero = hero, youFollowUp = youFollowUp, partnerFollowUp = partnerFollowUp,
        )
    }

    private fun ComposeUiTest.node(tag: String) = onNodeWithTag(tag)

    private fun ComposeUiTest.pick(segmentTag: String, option: String) {
        onNode(hasText(option) and hasAnyAncestor(hasTestTag(segmentTag))).performScrollTo().performClick()
    }

    // ── the follow-up inputs answer over their whole visible box (I-1) ──────────────────────────────────

    @Test fun `place input is the whole visible box, at least 44 high, and a tap in its padded band focuses it`() = runComposeUiTest {
        setContent { Screen(model()) }
        pick(REVIEW_SEGMENT_SELF_TAG, "On time")
        pick(REVIEW_SEGMENT_PARTNER_TAG, "On time")
        pick(REVIEW_SEGMENT_PLACE_TAG, "No")
        val box = node(REVIEW_PLACE_INPUT_TAG).performScrollTo().getBoundsInRoot()
        // 14 + 14 padding, 2 + 2 border and one 21 line: the reference's box, and the node IS that box.
        assertEquals(53f, box.height.value, 1.5f)
        assertTrue(box.height >= 44.dp && box.width >= 44.dp)
        node(REVIEW_PLACE_INPUT_TAG).assertIsNotFocused()
        // 6 px below the top edge: inside the 16 dp band of padding and border, far from the text line.
        node(REVIEW_PLACE_INPUT_TAG).performTouchInput { click(Offset(width / 2f, 6f)) }
        node(REVIEW_PLACE_INPUT_TAG).assertIsFocused()
    }

    @Test fun `time input is the whole visible box, at least 140 by 44, and a tap in its padded band opens the picker`() = runComposeUiTest {
        val asked = mutableListOf<String>()
        val picker: TimePicker = { current, onPicked -> asked += current; onPicked("07:05") }
        val vm = model()
        setContent { CompositionLocalProvider(LocalTimePicker provides picker) { Screen(vm) } }
        pick(REVIEW_SEGMENT_SELF_TAG, "On time")
        pick(REVIEW_SEGMENT_PARTNER_TAG, "On time")
        pick(REVIEW_SEGMENT_TIME_TAG, "No")
        val box = node(REVIEW_TIME_INPUT_TAG).performScrollTo().getBoundsInRoot()
        assertEquals(53f, box.height.value, 1.5f)
        assertTrue(box.width >= 140.dp && box.height >= 44.dp)
        // 6 px below the top edge: the padding band, 16 dp from the text.
        node(REVIEW_TIME_INPUT_TAG).performTouchInput { click(Offset(width / 2f, 6f)) }
        assertEquals(listOf(""), asked)
        assertEquals("07:05", vm.ui.value.answers.timeText) // the picked value is the answer, zero padded
    }

    // ── mutations the first round left alive (I-2) ─────────────────────────────────────────────────────

    private fun tapLockedTab(tab: String) = runComposeUiTest {
        var settings = 0
        setContent { Screen(model(), onSettings = { settings++ }) }
        onAllNodes(hasText(TAB_HINT)).assertCountEquals(0)
        node(tab).performClick()
        onNode(hasText(TAB_HINT)).assertExists()
        assertEquals("a locked tab must not reach onTab", 0, settings)
        // No tab is the active one on this screen.
        for (t in listOf("tab-search", "tab-likes", "tab-instant", "tab-settings")) node(t).assertIsNotSelected()
    }

    @Test fun `tapping Search shows the hint and navigates nowhere`() = tapLockedTab("tab-search")

    @Test fun `tapping Likes shows the hint and navigates nowhere`() = tapLockedTab("tab-likes")

    @Test fun `tapping Instant shows the hint and navigates nowhere`() = tapLockedTab("tab-instant")

    @Test fun `tapping Settings fires onTab and shows no hint`() = runComposeUiTest {
        var settings = 0
        setContent { Screen(model(), onSettings = { settings++ }) }
        node("tab-settings").performClick()
        assertEquals(1, settings)
        onAllNodes(hasText(TAB_HINT)).assertCountEquals(0)
    }

    private fun ComposeUiTest.assertRestHidden() {
        for (tag in listOf(REVIEW_SEGMENT_PLACE_TAG, REVIEW_SEGMENT_TIME_TAG, REVIEW_VIBE_TAG, REVIEW_CHARMS_TAG, REVIEW_PLACE_INPUT_TAG, REVIEW_TIME_INPUT_TAG)) {
            node(tag).assertDoesNotExist()
        }
    }

    @Test fun `a No for yourself removes place, time, vibe and charms from the screen`() = runComposeUiTest {
        val vm = model()
        setContent { Screen(vm) }
        pick(REVIEW_SEGMENT_SELF_TAG, "On time")
        pick(REVIEW_SEGMENT_PARTNER_TAG, "On time")
        onNode(hasText("A nice meeting, but no spark")).performScrollTo().performClick()
        node(REVIEW_CHARMS_TAG).assertExists()
        pick(REVIEW_SEGMENT_SELF_TAG, "No")
        assertRestHidden()
        assertEquals(null, vm.ui.value.answers.vibe)
    }

    @Test fun `a No for the match removes place, time, vibe and charms from the screen`() = runComposeUiTest {
        val vm = model()
        setContent { Screen(vm) }
        pick(REVIEW_SEGMENT_SELF_TAG, "On time")
        pick(REVIEW_SEGMENT_PARTNER_TAG, "On time")
        pick(REVIEW_SEGMENT_PLACE_TAG, "No")
        onNode(hasText("A nice meeting, but no spark")).performScrollTo().performClick()
        pick(REVIEW_SEGMENT_PARTNER_TAG, "No")
        assertRestHidden()
        // And they come back, empty, when the answer changes again.
        pick(REVIEW_SEGMENT_PARTNER_TAG, "Late")
        node(REVIEW_SEGMENT_PLACE_TAG).assertExists()
        assertEquals(null, vm.ui.value.answers.metPlace)
    }

    @Test fun `a given slot renders under its question and a null slot is absent from the tree`() = runComposeUiTest {
        setContent { Screen(model(), youFollowUp = { Text("YOU-SLOT", Modifier.testTag("slot-you")) }, partnerFollowUp = null) }
        node("slot-you").assertExists()
        node("slot-partner").assertDoesNotExist()
        val self = node(REVIEW_SEGMENT_SELF_TAG).fetchSemanticsNode()
        val partner = node(REVIEW_SEGMENT_PARTNER_TAG).fetchSemanticsNode()
        val slot = node("slot-you").fetchSemanticsNode()
        assertTrue(slot.positionInRoot.y >= self.positionInRoot.y + self.size.height)
        assertTrue(slot.positionInRoot.y + slot.size.height <= partner.positionInRoot.y)
    }

    @Test fun `the partner slot renders when given and the you slot stays absent`() = runComposeUiTest {
        setContent { Screen(model(), partnerFollowUp = { Text("PARTNER-SLOT", Modifier.testTag("slot-partner")) }) }
        node("slot-partner").assertExists()
        node("slot-you").assertDoesNotExist()
    }

    @Test fun `a hero payload replaces this ticket's hero`() = runComposeUiTest {
        setContent { Screen(model(), hero = { Text("OTHER-HERO", Modifier.testTag("other-hero")) }) }
        node("other-hero").assertExists()
        onAllNodes(hasText("Thank you for being real.", substring = true)).assertCountEquals(0)
        node(REVIEW_HERO_TAG).assertExists() // the probe's tag stays on the slot
    }

    @Test fun `the default hero draws this ticket's sub`() = runComposeUiTest {
        setContent { Screen(model()) }
        onNode(hasText("Thank you for being real.", substring = true)).assertExists()
    }

    // ── entrances do not replay on a rotation (item 5) ───────────────────────────────────────────────────

    @Test fun `an entrance starts at its end when it already played or motion is off`() {
        assertEquals(0f, entranceStartsAt(played = false, motionOn = true), 0f)
        assertEquals(1f, entranceStartsAt(played = true, motionOn = true), 0f)
        assertEquals(1f, entranceStartsAt(played = false, motionOn = false), 0f)
    }

    @get:Rule val rule = createComposeRule()

    /** Frames, one at a time: with the clock manual, effects and recompositions run only as frames are produced. */
    private fun frames(n: Int) = repeat(n) {
        androidx.compose.runtime.snapshots.Snapshot.sendApplyNotifications()
        rule.mainClock.advanceTimeByFrame()
    }

    @Test fun `a rotation does not replay a block's entrance`() {
        val log = mutableListOf<Boolean>()
        val restoration = StateRestorationTester(rule)
        restoration.setContent { log += rememberEntrancePlayedAtMount() }
        rule.waitForIdle()
        assertEquals("a block entering the column plays", false, log.last())
        restoration.emulateSavedInstanceStateRestore()
        rule.waitForIdle()
        assertEquals("after a rotation the block comes back already played (log=$log)", true, log.last())
    }

    @Test fun `a block that leaves the column and returns plays its entrance again`() {
        rule.mainClock.autoAdvance = false
        var shown by mutableStateOf(true)
        rule.setContent { if (shown) Box(Modifier.testTag("blk").mismatchIn(100_000)) }
        fun finished() = rule.onNodeWithTag("blk").fetchSemanticsNode().config.getOrNull(EntranceFinished)
        frames(5)
        assertEquals(false, finished())
        shown = false
        frames(5)
        rule.onNodeWithTag("blk").assertDoesNotExist()
        shown = true
        frames(5)
        assertEquals("a block that comes back plays again, as the reference's does", false, finished())
    }
}
