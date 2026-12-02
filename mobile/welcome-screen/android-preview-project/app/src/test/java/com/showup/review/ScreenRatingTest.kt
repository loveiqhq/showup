/*
 * ScreenRatingTest.kt
 * ShowUp · Review 01's screen: what is drawn, what opens and closes, what is locked, and that there is no way out (SHOWUP-203)
 */
package com.showup.review

import androidx.activity.OnBackPressedDispatcher
import androidx.activity.OnBackPressedDispatcherOwner
import androidx.activity.compose.LocalOnBackPressedDispatcherOwner
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.collectAsState
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.ComposeUiTest
import androidx.compose.ui.test.SemanticsNodeInteraction
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.assertIsNotSelected
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.getBoundsInRoot
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.runComposeUiTest
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.unit.dp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleOwner
import androidx.lifecycle.LifecycleRegistry
import com.showup.api.CallFailure
import com.showup.api.Outcome
import com.showup.api.generated.model.SubmitReviewDto
import com.showup.designsystem.TAB_BAR_TAG
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.UnconfinedTestDispatcher
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.setMain
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

private class StubRepository(var outcome: Outcome<Unit> = Outcome.Ok(Unit)) : ReviewRepository {
    val sent = mutableListOf<SubmitReviewDto>()
    override suspend fun submit(dateId: String, body: SubmitReviewDto): Outcome<Unit> {
        sent += body
        return outcome
    }
}

@OptIn(ExperimentalTestApi::class, ExperimentalCoroutinesApi::class)
@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], qualifiers = "w390dp-h844dp-xhdpi")
class ScreenRatingTest {
    private val subject = ReviewSubject("d1", "1", "Leonie", "Cafe Krone", "19:00", "met")

    @Before fun main() = Dispatchers.setMain(UnconfinedTestDispatcher())

    @After fun reset() = Dispatchers.resetMain()

    private fun model(repo: ReviewRepository = StubRepository()) = ReviewViewModel(repo).also { it.load(subject) }

    @Composable
    private fun Screen(vm: ReviewViewModel, onSettings: () -> Unit = {}) {
        val ui by vm.ui.collectAsState()
        ScreenRating(
            ui = ui, name = subject.name, place = subject.place, time = subject.time,
            onSelfAttendance = vm::selfAttendance, onPartnerAttendance = vm::partnerAttendance,
            onMetPlace = vm::metPlace, onPlaceText = vm::placeText, onMetTime = vm::metTime, onTimeText = vm::timeText,
            onVibe = vm::vibe, onCharm = vm::toggleCharm, onSend = vm::send, onSettings = onSettings,
        )
    }

    private fun ComposeUiTest.node(tag: String) = onNodeWithTag(tag)

    private fun ComposeUiTest.pick(segmentTag: String, option: String) {
        onNode(hasText(option) and hasAnyAncestor(hasTestTag(segmentTag))).performScrollTo().performClick()
    }

    private fun ComposeUiTest.answerAll() {
        pick(REVIEW_SEGMENT_SELF_TAG, "On time")
        pick(REVIEW_SEGMENT_PARTNER_TAG, "On time")
        pick(REVIEW_SEGMENT_PLACE_TAG, "Yes")
        pick(REVIEW_SEGMENT_TIME_TAG, "Yes")
        onNode(hasText("I'd love to see Leonie again") and hasAnyAncestor(hasTestTag(REVIEW_VIBE_TAG))).performScrollTo().performClick()
    }

    @Test fun `nothing is preselected, Send is disabled with its hint and Why we ask is collapsed`() = runComposeUiTest {
        setContent { Screen(model()) }
        for (tag in listOf(REVIEW_SEGMENT_SELF_TAG, REVIEW_SEGMENT_PARTNER_TAG, REVIEW_SEGMENT_PLACE_TAG, REVIEW_SEGMENT_TIME_TAG)) {
            onAllNodes(hasAnyAncestor(hasTestTag(tag)) and SemanticsMatcher.keyIsDefined(SemanticsProperties.Selected))
                .fetchSemanticsNodes().forEach { assertEquals(false, it.config.getOrNull(SemanticsProperties.Selected)) }
        }
        node(REVIEW_SEND_TAG).performScrollTo().assertIsNotEnabled()
        node(REVIEW_HINT_TAG).assertExists()
        onAllNodes(hasText("We use your feedback", substring = true)).assertCountEquals(0)
        node(REVIEW_VIBE_TAG).assertExists() // shown until an answer hides it
        node(REVIEW_CHARMS_TAG).assertDoesNotExist()
    }

    @Test fun `opening Why we ask shows the three paragraphs and closing removes them`() = runComposeUiTest {
        setContent { Screen(model()) }
        node(REVIEW_WHY_TAG).performScrollTo()
        onNode(hasText("WHY WE ASK")).performClick()
        onNode(hasText("We use your feedback", substring = true)).assertExists()
        onNode(hasText("How your Show-up Rate changes.", substring = true)).assertExists()
        onNode(hasText("We also use your answers", substring = true)).assertExists()
        onNode(hasText("WHY WE ASK")).performClick()
        onAllNodes(hasText("We use your feedback", substring = true)).assertCountEquals(0)
    }

    @Test fun `the place and time follow-ups open on No and are removed from the tree on Yes`() = runComposeUiTest {
        setContent { Screen(model()) }
        pick(REVIEW_SEGMENT_SELF_TAG, "On time")
        pick(REVIEW_SEGMENT_PARTNER_TAG, "On time")
        node(REVIEW_PLACE_INPUT_TAG).assertDoesNotExist()
        node(REVIEW_TIME_INPUT_TAG).assertDoesNotExist()
        pick(REVIEW_SEGMENT_PLACE_TAG, "No")
        node(REVIEW_PLACE_INPUT_TAG).assertExists()
        pick(REVIEW_SEGMENT_TIME_TAG, "No")
        node(REVIEW_TIME_INPUT_TAG).assertExists()
        pick(REVIEW_SEGMENT_PLACE_TAG, "Yes")
        pick(REVIEW_SEGMENT_TIME_TAG, "Yes")
        node(REVIEW_PLACE_INPUT_TAG).assertDoesNotExist()
        node(REVIEW_TIME_INPUT_TAG).assertDoesNotExist()
    }

    @Test fun `charms show only after vibe row 1 or 2 and row 3 clears them`() = runComposeUiTest {
        val vm = model()
        setContent { Screen(vm) }
        pick(REVIEW_SEGMENT_SELF_TAG, "On time")
        pick(REVIEW_SEGMENT_PARTNER_TAG, "On time")
        node(REVIEW_CHARMS_TAG).assertDoesNotExist()
        onNode(hasText("A nice meeting, but no spark")).performScrollTo().performClick()
        node(REVIEW_CHARMS_TAG).assertExists()
        onNode(hasText("Spark") and hasAnyAncestor(hasTestTag(REVIEW_CHARMS_TAG))).performScrollTo().performClick()
        assertEquals(setOf("spark"), vm.ui.value.answers.charms)
        onNode(hasText("Not quite my vibe")).performScrollTo().performClick()
        node(REVIEW_CHARMS_TAG).assertDoesNotExist()
        assertTrue(vm.ui.value.answers.charms.isEmpty())
    }

    @Test fun `Send is enabled exactly when the review is complete and the hint goes with it`() = runComposeUiTest {
        setContent { Screen(model()) }
        node(REVIEW_SEND_TAG).performScrollTo().assertIsNotEnabled()
        pick(REVIEW_SEGMENT_SELF_TAG, "On time")
        pick(REVIEW_SEGMENT_PARTNER_TAG, "On time")
        pick(REVIEW_SEGMENT_PLACE_TAG, "Yes")
        pick(REVIEW_SEGMENT_TIME_TAG, "Yes")
        node(REVIEW_SEND_TAG).performScrollTo().assertIsNotEnabled() // no vibe yet
        onNode(hasText("Not quite my vibe")).performScrollTo().performClick()
        node(REVIEW_SEND_TAG).performScrollTo().assertIsEnabled()
        node(REVIEW_HINT_TAG).assertDoesNotExist()
        pick(REVIEW_SEGMENT_PLACE_TAG, "No") // the follow-up is unanswered again
        node(REVIEW_SEND_TAG).performScrollTo().assertIsNotEnabled()
        node(REVIEW_HINT_TAG).assertExists()
    }

    @Test fun `a chosen segment announces itself and a chosen No is a selected radio button`() = runComposeUiTest {
        setContent { Screen(model()) }
        pick(REVIEW_SEGMENT_SELF_TAG, "No")
        onNode(hasText("No") and hasAnyAncestor(hasTestTag(REVIEW_SEGMENT_SELF_TAG))).assertIsSelected()
        onNode(hasText("Late") and hasAnyAncestor(hasTestTag(REVIEW_SEGMENT_SELF_TAG))).assertIsNotSelected()
    }

    @Test fun `a failed send puts the error box directly above Send review`() = runComposeUiTest {
        val vm = model(StubRepository(Outcome.Failed(CallFailure.Network)))
        setContent { Screen(vm) }
        answerAll()
        node(REVIEW_ERROR_TAG).assertDoesNotExist()
        node(REVIEW_SEND_TAG).performScrollTo().performClick()
        node(REVIEW_ERROR_TAG).assertExists()
        onNode(hasText("Couldn't send your review. Check your connection and try again.")).assertExists()
        // boundsInRoot is clipped to the viewport and reads empty for a node scrolled out of it, so use the unclipped position.
        val error = node(REVIEW_ERROR_TAG).fetchSemanticsNode().let { it.positionInRoot.y + it.size.height }
        val send = node(REVIEW_SEND_TAG).fetchSemanticsNode().positionInRoot.y
        // The box owns its 14 gap, so its bottom is the button's top: nothing sits between them.
        assertEquals(send, error, 1.5f)
        node(REVIEW_SEND_TAG).assertIsEnabled() // a failure keeps every answer and the button live
    }

    @Test fun `Search, Likes and Instant only show the hint and Settings opens`() = runComposeUiTest {
        var settings = 0
        setContent { Screen(model(), onSettings = { settings++ }) }
        for (tab in listOf("tab-search", "tab-likes", "tab-instant")) node(tab).performClick()
        assertEquals(0, settings)
        onNode(hasText("Search reopens after your review and your Show-up Rate.")).assertExists()
        node("tab-settings").performClick()
        assertEquals(1, settings)
        node(REVIEW_TABBAR_TAG).assertExists()
        node(TAB_BAR_TAG).assertExists()
    }

    @Test fun `Android back does nothing`() = runComposeUiTest {
        var fellThrough = false
        val dispatcher = OnBackPressedDispatcher { fellThrough = true }
        val owner = object : OnBackPressedDispatcherOwner {
            private val registry = LifecycleRegistry(this as LifecycleOwner).also { it.currentState = Lifecycle.State.RESUMED }
            override val lifecycle: Lifecycle get() = registry
            override val onBackPressedDispatcher: OnBackPressedDispatcher get() = dispatcher
        }
        setContent { CompositionLocalProvider(LocalOnBackPressedDispatcherOwner provides owner) { Screen(model()) } }
        waitForIdle()
        assertTrue(dispatcher.hasEnabledCallbacks())
        runOnUiThread { dispatcher.onBackPressed() }
        assertFalse(fellThrough)
    }

    @Test fun `every control is at least 44 by 44`() = runComposeUiTest {
        val vm = model()
        setContent { Screen(vm) }
        pick(REVIEW_SEGMENT_SELF_TAG, "On time")
        pick(REVIEW_SEGMENT_PARTNER_TAG, "On time")
        onNode(hasText("A nice meeting, but no spark")).performScrollTo().performClick()
        val controls = onAllNodes(
            SemanticsMatcher("a selectable control") {
                val role = it.config.getOrNull(SemanticsProperties.Role)
                role == Role.RadioButton || role == Role.Checkbox || role == Role.Button || role == Role.Tab
            },
        ).fetchSemanticsNodes()
        assertTrue(controls.size > 20)
        controls.forEach {
            // The qualifiers give 2 px to the dp, so 44 dp is 88 px on both sides.
            assertTrue("${it.config} is ${it.size}", it.size.height >= 88 && it.size.width >= 88)
        }
    }

    @Test fun `the picked time is always zero padded 24 hour`() {
        assertEquals("07:05", formatPickedTime(7, 5))
        assertEquals("19:00", formatPickedTime(19, 0))
        assertEquals("00:09", formatPickedTime(0, 9))
        assertEquals("23:59", formatPickedTime(23, 59))
        // A Hindi or Arabic locale must not turn the digits: the server accepts only ASCII HH:mm.
        val before = java.util.Locale.getDefault()
        try {
            java.util.Locale.setDefault(java.util.Locale("ar", "EG"))
            assertEquals("07:05", formatPickedTime(7, 5))
        } finally {
            java.util.Locale.setDefault(before)
        }
    }
}
