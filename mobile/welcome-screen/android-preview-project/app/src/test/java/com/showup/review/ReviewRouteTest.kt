/*
 * ReviewRouteTest.kt
 * ShowUp · the review's host: a rotation is not a leave, a leave is, the title is a heading, and a route popped by another
 * path opens again (SHOWUP-203, fix round 1)
 */
package com.showup.review

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.runComposeUiTest
import androidx.compose.material3.Text
import androidx.navigation.compose.rememberNavController
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import com.showup.AppRoute
import com.showup.analytics.RecordingAnalytics
import com.showup.api.Outcome
import com.showup.api.generated.model.SubmitReviewDto
import com.showup.profile.AppHeader
import com.showup.profile.HeaderLeading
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

private class SilentRepository : ReviewRepository {
    override suspend fun submit(dateId: String, body: SubmitReviewDto): Outcome<Unit> = Outcome.Ok(Unit)
}

@OptIn(ExperimentalTestApi::class, ExperimentalCoroutinesApi::class)
@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], qualifiers = "w390dp-h844dp-xhdpi")
class ReviewRouteTest {
    private val subject = ReviewSubject("d1", "1", "Leonie", "Cafe Krone", "19:00", "met")

    @Before fun main() = Dispatchers.setMain(UnconfinedTestDispatcher())

    @After fun reset() = Dispatchers.resetMain()

    /** Mounts the route, then lets the test remove it (a leave or a rotation) and mount it again on the same model. */
    private fun remount(rotating: Boolean): Int = run {
        val analytics = RecordingAnalytics()
        val vm = ReviewViewModel(SilentRepository(), analytics)
        runComposeUiTest {
            var shown by mutableStateOf(true)
            setContent {
                if (shown) {
                    ReviewRoute(vm, subject, referrer = null, onSent = {}, onSettings = {}, changingConfigurations = { rotating })
                }
            }
            waitForIdle()
            assertEquals(1, analytics.of("screen_viewed").size)
            shown = false
            waitForIdle()
            shown = true
            waitForIdle()
        }
        analytics.of("screen_viewed").size
    }

    @Test fun `a rotation does not reset the mount events and a genuine leave does`() {
        assertEquals("a rotation keeps the flag: nothing fires again", 1, remount(rotating = true))
        assertEquals("a leave resets it: coming back fires again", 2, remount(rotating = false))
    }

    @Test fun `the model's send callback is cleared when the route leaves`() = runComposeUiTest {
        val vm = ReviewViewModel(SilentRepository())
        var shown by mutableStateOf(true)
        setContent {
            if (shown) ReviewRoute(vm, subject, referrer = null, onSent = {}, onSettings = {})
        }
        waitForIdle()
        assertTrue(vm.onSent != null)
        shown = false
        waitForIdle()
        assertEquals(null, vm.onSent)
    }

    // ── AppHeader headings are opt-in ────────────────────────────────────────────────────────────────────

    @Test fun `AppHeader's title is no heading by default and a heading when asked`() = runComposeUiTest {
        setContent {
            androidx.compose.foundation.layout.Column {
                AppHeader(title = "PLAIN", leading = HeaderLeading.None)
                AppHeader(title = "HEADED", leading = HeaderLeading.None, titleIsHeading = true)
            }
        }
        val plain = onNode(hasText("PLAIN")).fetchSemanticsNode().config
        val headed = onNode(hasText("HEADED")).fetchSemanticsNode().config
        assertFalse(plain.contains(SemanticsProperties.Heading))
        assertTrue(headed.contains(SemanticsProperties.Heading))
    }

    @Test fun `the review's own title is a heading`() = runComposeUiTest {
        setContent { ReviewRoute(ReviewViewModel(SilentRepository()), subject, null, {}, {}) }
        assertTrue(onNode(hasText("Review your date")).fetchSemanticsNode().config.contains(SemanticsProperties.Heading))
    }

    // ── a route popped by another path opens again ───────────────────────────────────────────────────────

    @Test fun `the review opens again after another path popped it, and opening it twice leaves one entry`() = runComposeUiTest {
        lateinit var nav: androidx.navigation.NavHostController
        val once = ReviewOnce()
        val review = AppRoute.Review("d1", "Leonie", null, null, "met", null)
        setContent {
            nav = rememberNavController()
            NavHost(nav, startDestination = AppRoute.Flow) {
                composable<AppRoute.Flow> { Text("flow") }
                composable<AppRoute.Review> { Text("review") }
            }
        }
        fun open() {
            // The host's openReview: the guard, then a singleTop navigate popping to the flow.
            if (!once.open(review.dateId)) return
            runOnUiThread {
                nav.navigate(review) {
                    popUpTo(AppRoute.Flow) { inclusive = false }
                    launchSingleTop = true
                }
            }
            waitForIdle()
        }
        fun reviewEntries() = nav.currentBackStack.value.count { it.destination.route?.contains("Review") == true }
        open()
        open()
        assertEquals("opening twice leaves one entry", 1, reviewEntries())
        // Another path pops the route (the host's popBackStack(Flow) sites, a deep link) while the review is still owed.
        runOnUiThread { nav.popBackStack(AppRoute.Flow, inclusive = false) }
        waitForIdle()
        assertEquals(0, reviewEntries())
        assertTrue(once.inProgress("d1"))
        open() // routeEnded finds the end again and asks again
        assertEquals("it opens again, never locked out", 1, reviewEntries())
    }
}
