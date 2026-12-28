/*
 * PartnerEndedRoutingTest.kt
 * ShowUp · Date 08's routing: which ended date goes to it, the route and its once-per-date guard, the screen view and
 * its referrer, no way out but Proceed to review, and every sheet closed behind it (SHOWUP-199, R1, R2, R6, R7)
 */
package com.showup.date.partnerend

import com.showup.designsystem.ShowUpRecord

import androidx.activity.OnBackPressedDispatcher
import androidx.activity.OnBackPressedDispatcherOwner
import androidx.activity.compose.LocalOnBackPressedDispatcherOwner
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.junit4.StateRestorationTester
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.runComposeUiTest
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleOwner
import androidx.lifecycle.LifecycleRegistry
import androidx.lifecycle.SavedStateHandle
import androidx.navigation.NavHostController
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.rememberNavController
import com.showup.AppRoute
import com.showup.analytics.RecordingAnalytics
import com.showup.chat.ChatHostEvents
import com.showup.chat.partnerEndedReferrer
import com.showup.chat.partnerEndedRoute
import com.showup.date.ActiveDate
import com.showup.date.DateMatch
import com.showup.date.DatePlace
import com.showup.date.EndedOutcome
import com.showup.date.OutcomeReason
import com.showup.date.EndCase
import com.showup.date.PartnerScreen
import com.showup.date.cancel.CancelViewModel
import com.showup.date.proof.PROOF_CTA_TAG
import com.showup.date.cancel.EndedRoute
import com.showup.date.cancel.FakeCancelStore
import com.showup.date.cancel.endedRoute
import com.showup.date.end.DateEndViewModel
import com.showup.date.end.EndRoute
import com.showup.date.end.FakeEndStore
import com.showup.date.end.LandedOnce
import com.showup.date.EndDateResult
import com.showup.date.end.EndOption
import com.showup.date.CancelResult
import com.showup.api.Outcome
import com.showup.imhere.FakeImHereStore
import com.showup.imhere.ImHereEntry
import com.showup.imhere.ImHerePopup
import com.showup.imhere.ImHereRefusal
import com.showup.imhere.ImHereResult
import com.showup.imhere.ImHereViewModel
import com.showup.imhere.InMemoryBothHereLedger
import com.showup.imhere.LocationFix
import com.showup.imhere.hereAt
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import com.showup.profile.ProfileScreen
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.test.setMain
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.time.Instant

@OptIn(ExperimentalTestApi::class, ExperimentalCoroutinesApi::class)
@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], qualifiers = "w390dp-h844dp-xhdpi")
class PartnerEndedRoutingTest {
    private val dispatcher = StandardTestDispatcher()

    @Before
    fun setUp() = Dispatchers.setMain(dispatcher)

    @After
    fun tearDown() = Dispatchers.resetMain()

    private fun ended(reason: OutcomeReason, byYou: Boolean, screen: PartnerScreen? = null, id: String = "d1") =
        EndedOutcome(id, "Leonie", endedByYou = byYou, reason = reason, partnerScreen = screen)

    // -- endedRoute --------------------------------------------------------------------------

    @Test
    fun `Date 06 end on you is PartnerEnded for each of the three reasons`() {
        listOf(
            OutcomeReason.PartnerNoShow to PartnerScreen.EndedNotConfirmed,
            OutcomeReason.Uncomfortable to PartnerScreen.EndedUncomfortable,
            OutcomeReason.Met to PartnerScreen.EndedMet,
        ).forEach { (reason, screen) ->
            assertEquals(reason.name, EndedRoute.PartnerEnded, endedRoute(ended(reason, byYou = false, screen = screen)))
        }
    }

    @Test
    fun `your own Date 06 end lands`() {
        listOf(OutcomeReason.PartnerNoShow, OutcomeReason.Uncomfortable, OutcomeReason.Met).forEach {
            assertEquals(EndedRoute.Land, endedRoute(ended(it, byYou = true)))
            // Even if a server sent the match's screen to the person who ended it.
            assertEquals(EndedRoute.Land, endedRoute(ended(it, byYou = true, screen = PartnerScreen.EndedMet)))
        }
    }

    @Test
    fun `a Date 06 end with no partnerScreen lands, as an older server sends it`() {
        assertEquals(EndedRoute.Land, endedRoute(ended(OutcomeReason.Met, byYou = false)))
    }

    @Test
    fun `a retired chat end lands either way`() {
        assertEquals(EndedRoute.Land, endedRoute(ended(OutcomeReason.Chat, byYou = true)))
        assertEquals(EndedRoute.Land, endedRoute(ended(OutcomeReason.Chat, byYou = false)))
    }

    @Test
    fun `cancel on you is PartnerCancelled, your own cancel is F`() {
        assertEquals(EndedRoute.PartnerCancelled, endedRoute(ended(OutcomeReason.Cancelled, byYou = false)))
        assertEquals(EndedRoute.CancelledByYou, endedRoute(ended(OutcomeReason.Cancelled, byYou = true)))
    }

    // -- ids and the route -------------------------------------------------------------------

    @Test
    fun `partnerEndedScreenId maps the five screens to their ids and names, and B and D have their own`() {
        assertEquals(ProfileScreen.DatePartnerEndedNoShow, partnerEndedScreenId(PartnerScreen.EndedNotConfirmed))
        assertEquals(ProfileScreen.DatePartnerEndedDidntFind, partnerEndedScreenId(PartnerScreen.EndedDidntFind))
        assertEquals(ProfileScreen.DatePartnerEndedMet, partnerEndedScreenId(PartnerScreen.EndedMet))
        assertEquals(ProfileScreen.DatePartnerConfirmedYou, partnerEndedScreenId(PartnerScreen.ConfirmedYou))
        assertEquals(ProfileScreen.DatePartnerEndedUncomfortable, partnerEndedScreenId(PartnerScreen.EndedUncomfortable))
        assertEquals("date_partner_ended_no_show", ProfileScreen.DatePartnerEndedNoShow.screenId)
        assertEquals("Date - Partner ended no-show", ProfileScreen.DatePartnerEndedNoShow.screenName)
        assertEquals("date_partner_ended_didnt_find", ProfileScreen.DatePartnerEndedDidntFind.screenId)
        assertEquals("Date - Partner ended, didn't find each other", ProfileScreen.DatePartnerEndedDidntFind.screenName)
        assertEquals("date_partner_ended_uncomfortable", ProfileScreen.DatePartnerEndedUncomfortable.screenId)
        assertEquals("Date - Partner ended uncomfortable", ProfileScreen.DatePartnerEndedUncomfortable.screenName)
        assertEquals("date_partner_ended_met", ProfileScreen.DatePartnerEndedMet.screenId)
        assertEquals("Date - Partner ended met", ProfileScreen.DatePartnerEndedMet.screenName)
        assertEquals("date_partner_confirmed_you", ProfileScreen.DatePartnerConfirmedYou.screenId)
        assertEquals("Date - Partner confirmed you", ProfileScreen.DatePartnerConfirmedYou.screenName)
    }

    @Test
    fun `the route carries everything it draws, the outcome's own photo first, and whether the two met for a fact`() {
        val outcome = ended(OutcomeReason.Met, byYou = false, screen = PartnerScreen.EndedMet)
            .copy(photoUrl = "https://x/own.jpg", metConfirmed = true)
        assertEquals(
            AppRoute.PartnerEnded("d1", "Leonie", "ended_met", "https://x/own.jpg", metConfirmed = true),
            partnerEndedRoute(outcome, "https://x/held.jpg"),
        )
        assertEquals("https://x/held.jpg", partnerEndedRoute(outcome.copy(photoUrl = null), "https://x/held.jpg").photoUrl)
        assertFalse(partnerEndedRoute(outcome.copy(metConfirmed = false), null).metConfirmed)
    }

    @Test
    fun `two reads of one end route once`() {
        val once = LandedOnce()
        assertTrue(once.first("d1"))
        assertFalse(once.first("d1"))
        assertTrue(once.first("d2"))
    }

    // -- tracking ----------------------------------------------------------------------------

    // The referrer is decided by what was on screen, not by whether a goTo happened: a launch sets the screen
    // directly (cameFrom stays null all session), and a restored cameFrom says nothing about a relaunch.
    @Test
    fun `an end found while a date is held was found on the Date screen`() {
        assertEquals(ProfileScreen.DateScreen, partnerEndedReferrer(heldDate = date(checkedIn = true), from = null))
    }

    @Test
    fun `an end found by the launch's first read, with no date held, has no referrer`() {
        assertNull(partnerEndedReferrer(heldDate = null, from = null))
    }

    @Test
    fun `an end found from the chat is the chat's, held date or not`() {
        assertEquals(ProfileScreen.DateChat, partnerEndedReferrer(heldDate = date(checkedIn = true), from = ProfileScreen.DateChat))
        assertEquals(ProfileScreen.DateChat, partnerEndedReferrer(heldDate = null, from = ProfileScreen.DateChat))
    }

    @Test
    fun `a cold start shows the payload's id with no referrer`() {
        val analytics = RecordingAnalytics()
        ChatHostEvents(analytics).partnerEndedShown(PartnerScreen.EndedNotConfirmed, referrer = null)
        val e = analytics.of("screen_viewed").single().properties
        assertEquals("date_partner_ended_no_show", e["screen_id"])
        assertEquals("Date - Partner ended no-show", e["screen_name"])
        assertEquals("", e["referrer_screen_id"])
    }

    @Test
    fun `B and D each fire their own id, never A's or C's, and Proceed fires nothing`() {
        val analytics = RecordingAnalytics()
        val events = ChatHostEvents(analytics)
        events.partnerEndedShown(PartnerScreen.EndedDidntFind, referrer = null)
        events.partnerEndedShown(PartnerScreen.ConfirmedYou, referrer = null)
        val ids = analytics.of("screen_viewed").map { it.properties["screen_id"] }
        assertEquals(listOf("date_partner_ended_didnt_find", "date_partner_confirmed_you"), ids)
    }

    @Test
    fun `reached from the chat carries the chat's referrer`() {
        val analytics = RecordingAnalytics()
        ChatHostEvents(analytics).partnerEndedShown(PartnerScreen.EndedUncomfortable, ProfileScreen.DateChat)
        val e = analytics.of("screen_viewed").single().properties
        assertEquals("date_partner_ended_uncomfortable", e["screen_id"])
        assertEquals("date_chat", e["referrer_screen_id"])
    }

    @Test
    fun `screen_viewed fires each time the screen is shown, and Proceed fires nothing and starts the review`() = runComposeUiTest {
        val analytics = RecordingAnalytics()
        val events = ChatHostEvents(analytics)
        var proceeded = 0
        var showing by mutableStateOf(true)
        setContent {
            WithBack(OnBackPressedDispatcher()) {
                if (showing) {
                    PartnerEndedRoute(
                        PartnerScreen.EndedMet, "Leonie", null,
                        onShown = { events.partnerEndedShown(PartnerScreen.EndedMet, ProfileScreen.DateScreen) },
                        onProceed = { proceeded++ },
                    )
                }
            }
        }
        waitForIdle()
        assertEquals(1, analytics.of("screen_viewed").size)
        onNodeWithTag(PROOF_CTA_TAG).performClick()
        waitForIdle()
        assertEquals(1, proceeded)
        assertEquals("Proceed fires no event", listOf("screen_viewed"), analytics.names())
        // Shown again (a new showing): another view.
        showing = false
        waitForIdle()
        showing = true
        waitForIdle()
        assertEquals(2, analytics.of("screen_viewed").size)
    }

    @get:Rule val rule = createComposeRule()

    @Test
    fun `a rotation is not a second view, a restore after process death is`() {
        val analytics = RecordingAnalytics()
        val events = ChatHostEvents(analytics)
        val tester = StateRestorationTester(rule)
        tester.setContent {
            WithBack(OnBackPressedDispatcher()) {
                PartnerEndedRoute(
                    PartnerScreen.EndedMet, "Leonie", null,
                    onShown = { events.partnerEndedShown(PartnerScreen.EndedMet, ProfileScreen.DateScreen) },
                    onProceed = {},
                )
            }
        }
        rule.waitForIdle()
        assertEquals(1, analytics.of("screen_viewed").size)
        // Configuration change: same process, state saved and restored.
        tester.emulateSavedInstanceStateRestore()
        rule.waitForIdle()
        assertEquals("a rotation adds no view", 1, analytics.of("screen_viewed").size)
        // Process death: the restore happens in a new process.
        val before = partnerEndedProcessId
        try {
            partnerEndedProcessId = "a-new-process"
            tester.emulateSavedInstanceStateRestore()
            rule.waitForIdle()
            assertEquals("B reopening the app is a view", 2, analytics.of("screen_viewed").size)
            // ...and a rotation after that one is again not.
            tester.emulateSavedInstanceStateRestore()
            rule.waitForIdle()
            assertEquals(2, analytics.of("screen_viewed").size)
        } finally {
            partnerEndedProcessId = before
        }
    }

    // -- no exit -----------------------------------------------------------------------------

    @Test
    fun `system back on the screen does nothing, the route is still on top`() = runComposeUiTest {
        val dispatcher = OnBackPressedDispatcher(fallbackOnBackPressed = { error("back reached the system: the screen can be left") })
        setContent {
            WithBack(dispatcher) {
                PartnerEndedRoute(PartnerScreen.EndedNotConfirmed, "Leonie", null, onShown = {}, onProceed = {})
            }
        }
        waitForIdle()
        runOnUiThread { dispatcher.onBackPressed() }
        waitForIdle()
        onNodeWithTag(PROOF_CTA_TAG).assertIsDisplayed()
        assertTrue("the handler stays enabled", dispatcher.hasEnabledCallbacks())
    }

    @Composable
    private fun WithBack(dispatcher: OnBackPressedDispatcher, content: @Composable () -> Unit) {
        val owner = remember {
            object : OnBackPressedDispatcherOwner, LifecycleOwner {
                private val registry = LifecycleRegistry(this).also { it.currentState = Lifecycle.State.RESUMED }
                override val lifecycle: Lifecycle get() = registry
                override val onBackPressedDispatcher = dispatcher
            }
        }
        CompositionLocalProvider(LocalOnBackPressedDispatcherOwner provides owner, content = content)
    }

    // -- every sheet closes ------------------------------------------------------------------

    private val meet = Instant.parse("2026-11-21T18:00:00Z")

    private fun date(checkedIn: Boolean) = ActiveDate(
        id = "d1", meetAt = meet, meetDay = "today", unlockAt = meet.minusSeconds(90 * 60), coordinateOpen = true,
        place = DatePlace("Cafe Krone", null), match = DateMatch("u2", "Leonie", 28, null, 1, null, ShowUpRecord(4, 5)),
        motivationYou = null, motivationThem = null, sharedVibes = emptyList(), sharedInterests = emptyList(),
        unread = null, chatTutorialSeen = true, endsEnabled = true, imHere = hereAt(meet, you = checkedIn),
    )

    private fun SavedStateHandle.copy() = SavedStateHandle(keys().associateWith { get<Any>(it) })

    @Test
    fun `PartnerEnded closes the Date 06 sheet and its saved state`() = runTest(dispatcher) {
        val saved = SavedStateHandle()
        val vm = DateEndViewModel(FakeEndStore(), RecordingAnalytics(), saved, reread = {})
        vm.bind(date(checkedIn = true), meet.plusSeconds(60))
        runCurrent()
        vm.openWrap()
        assertEquals(EndRoute.Wrap, vm.ui.value.route)
        vm.discardForPartnerEnd()
        assertNull(vm.ui.value.route)
        assertFalse(vm.ui.value.visible)
        // After a process death the model is rebuilt from what was saved: nothing comes back.
        val rebuilt = DateEndViewModel(FakeEndStore(), RecordingAnalytics(), saved.copy(), reread = {})
        assertNull(rebuilt.ui.value.route)
    }

    @Test
    fun `PartnerEnded closes the Date 07 guard and its saved state`() = runTest(dispatcher) {
        val saved = SavedStateHandle()
        val vm = CancelViewModel(FakeCancelStore(), RecordingAnalytics(), saved, reread = {})
        vm.bind(date(checkedIn = false), meet.minusSeconds(3 * 3600))
        runCurrent()
        vm.open()
        assertTrue(vm.ui.value.open)
        vm.discardForPartnerEnd()
        assertFalse(vm.ui.value.open)
        val rebuilt = CancelViewModel(FakeCancelStore(), RecordingAnalytics(), saved.copy(), reread = {})
        assertFalse(rebuilt.ui.value.open)
    }

    @Test
    fun `PartnerEnded pops the Date 05 picker, the chat and the Date screen off the stack`() = runComposeUiTest {
        lateinit var nav: NavHostController
        setContent {
            nav = rememberNavController()
            NavHost(nav, startDestination = AppRoute.Flow) {
                composable<AppRoute.Flow> {}
                composable<AppRoute.Chat> {}
                composable<AppRoute.ChangePicker> {}
                composable<AppRoute.PartnerEnded> {}
            }
        }
        waitForIdle()
        runOnUiThread {
            nav.navigate(AppRoute.Chat("open_chat"))
            nav.navigate(AppRoute.ChangePicker("time", "chat_chip"))
        }
        waitForIdle()
        runOnUiThread { nav.showPartnerEnded(AppRoute.PartnerEnded("d1", "Leonie", "ended_not_confirmed", null)) }
        waitForIdle()
        val routes = nav.currentBackStack.value.mapNotNull { it.destination.route }.filterNot { it.endsWith("Graph") }
        assertEquals(routes.toString(), 2, routes.size)
        assertTrue(routes.first().contains("Flow"))
        assertTrue(routes.last().contains("PartnerEnded"))
    }

    // -- SHOWUP-218, 219: a date the server closed ----------------------------------------------

    @Test
    fun `a date the server closed is PartnerEnded by its case, whatever partnerScreen says, and lands when no case is known`() {
        for (reason in listOf(OutcomeReason.TimedOut, OutcomeReason.AccountGone))
            for (byYou in listOf(true, false)) for (screen in listOf(null, PartnerScreen.DateTimedOut, PartnerScreen.EndedNotConfirmed)) {
                val outcome = ended(reason, byYou = byYou, screen = screen)
                for (case in EndCase.entries) assertEquals("$reason $byYou $screen $case", EndedRoute.PartnerEnded, endedRoute(outcome.copy(endCase = case)))
                // The screen says whether the date counts: with no case it is never guessed.
                assertEquals("$reason $byYou $screen", EndedRoute.Land, endedRoute(outcome))
            }
    }

    @Test
    fun `every case rides the route on its own screen, and survives a save and restore`() {
        for (case in EndCase.entries) {
            // A partnerScreen that disagrees never wins over the case.
            val route = partnerEndedRoute(ended(OutcomeReason.TimedOut, byYou = false, screen = PartnerScreen.EndedMet).copy(endCase = case), null)
            assertEquals(case.screen.wire, route.screen)
            val saved: AppRoute = route
            assertEquals(case, EndCase.fromWire((Json.decodeFromString<AppRoute>(Json.encodeToString(saved)) as AppRoute.PartnerEnded).endCase))
        }
    }

    @Test
    fun `Date 12 reports date_partner_account_gone, each time it is shown`() {
        val analytics = RecordingAnalytics()
        repeat(2) { ChatHostEvents(analytics).partnerEndedShown(PartnerScreen.DatePartnerAccountGone, ProfileScreen.DateScreen) }
        assertEquals(List(2) { "date_partner_account_gone" }, analytics.of("screen_viewed").map { it.properties["screen_id"] })
        assertEquals(listOf("screen_viewed", "screen_viewed"), analytics.names())
    }

    @Test
    fun `every other reason keeps its route`() {
        val table = mapOf(
            OutcomeReason.Chat to (EndedRoute.Land to EndedRoute.Land),
            OutcomeReason.CalledOff to (EndedRoute.CalledOff to EndedRoute.CalledOff),
            OutcomeReason.Cancelled to (EndedRoute.PartnerCancelled to EndedRoute.CancelledByYou),
            OutcomeReason.Met to (EndedRoute.Land to EndedRoute.Land),
            OutcomeReason.PartnerNoShow to (EndedRoute.Land to EndedRoute.Land),
            OutcomeReason.Uncomfortable to (EndedRoute.Land to EndedRoute.Land),
        )
        table.forEach { (reason, expected) ->
            // Left: ended by the other person; right: ended by you. Date 06's reasons need a partnerScreen to reach Date 08.
            assertEquals(reason.name, expected.first, endedRoute(ended(reason, byYou = false)))
            assertEquals(reason.name, expected.second, endedRoute(ended(reason, byYou = true)))
        }
    }

    @Test
    fun `Date 09 reports date_timed_out`() {
        assertEquals(ProfileScreen.DateTimedOut, partnerEndedScreenId(PartnerScreen.DateTimedOut))
        assertEquals("date_timed_out", ProfileScreen.DateTimedOut.screenId)
        assertEquals("Date - Timed out", ProfileScreen.DateTimedOut.screenName)
    }

    @Test
    fun `a timed-out outcome with no partnerScreen still gets a route, carrying the meet time`() {
        val at = Instant.parse("2026-11-28T18:00:00Z")
        val route = partnerEndedRoute(ended(OutcomeReason.TimedOut, byYou = false).copy(meetAt = at, endCase = EndCase.You), "https://x/held.jpg", null)
        assertEquals(AppRoute.PartnerEnded("d1", "Leonie", "date_timed_out", "https://x/held.jpg", "2026-11-28T18:00:00Z", endCase = "you"), route)
    }

    @Test
    fun `the meet time falls back to the held date's, and is absent when neither has one`() {
        val held = date(checkedIn = true)
        val outcome = ended(OutcomeReason.TimedOut, byYou = false).copy(endCase = EndCase.None)
        assertEquals(meet.toString(), partnerEndedRoute(outcome, "p", held).meetAt)
        assertEquals(
            "the outcome's own wins", "2026-11-28T18:00:00Z",
            partnerEndedRoute(outcome.copy(meetAt = Instant.parse("2026-11-28T18:00:00Z")), "p", held).meetAt,
        )
        assertNull(partnerEndedRoute(outcome, "p", null).meetAt)
    }

    @Test
    fun `the route survives a save and restore with its meet time`() {
        val route: AppRoute = AppRoute.PartnerEnded("d1", "Leonie", "date_timed_out", null, "2026-11-28T18:00:00Z")
        assertEquals(route, Json.decodeFromString<AppRoute>(Json.encodeToString(route)))
        // A route saved by Date 08 (no meetAt) still restores.
        val old: AppRoute = AppRoute.PartnerEnded("d1", "Leonie", "ended_not_confirmed", null)
        assertNull((Json.decodeFromString<AppRoute>(Json.encodeToString(old)) as AppRoute.PartnerEnded).meetAt)
    }

    @Test
    fun `Date 09 reports its view from the chat and from a cold start`() {
        val analytics = RecordingAnalytics()
        ChatHostEvents(analytics).partnerEndedShown(PartnerScreen.DateTimedOut, ProfileScreen.DateChat)
        ChatHostEvents(analytics).partnerEndedShown(PartnerScreen.DateTimedOut, null)
        val shown = analytics.of("screen_viewed").map { it.properties }
        assertEquals(listOf("date_timed_out", "date_timed_out"), shown.map { it["screen_id"] })
        assertEquals(listOf("date_chat", ""), shown.map { it["referrer_screen_id"] })
        assertEquals(listOf("screen_viewed", "screen_viewed"), analytics.names())
    }

    @Test
    fun `a late Date 06 end answered date_not_active re-reads and routes to Date 09 with no error box`() = runTest(dispatcher) {
        val timedOut = ended(OutcomeReason.TimedOut, byYou = false).copy(endCase = EndCase.None)
        val routed = mutableListOf<EndedRoute>()
        val endStore = FakeEndStore().also { it.answers += EndDateResult.Refused("date_not_active") }
        val end = DateEndViewModel(endStore, RecordingAnalytics(), SavedStateHandle(), reread = { routed += endedRoute(timedOut) })
        end.bind(date(checkedIn = true), meet.plusSeconds(60))
        runCurrent()
        end.openWrap()
        end.pick(EndOption.Met)
        end.end()
        runCurrent()
        assertFalse("no EndErrorBox", end.ui.value.failed)
        assertNull(end.ui.value.route)
        assertEquals(listOf(EndedRoute.PartnerEnded), routed)
    }

    @Test
    fun `a late Date 07 cancel answered date_not_active re-reads and routes to Date 09 with no error`() = runTest(dispatcher) {
        val timedOut = ended(OutcomeReason.TimedOut, byYou = false).copy(endCase = EndCase.None)
        val routed = mutableListOf<EndedRoute>()
        val store = FakeCancelStore().also { it.answers += CancelResult.Refused("date_not_active") }
        val cancel = CancelViewModel(store, RecordingAnalytics(), SavedStateHandle(), reread = { routed += endedRoute(timedOut) })
        cancel.bind(date(checkedIn = false), meet.minusSeconds(3 * 3600))
        runCurrent()
        cancel.open()
        cancel.setNote("I'm so sorry, something came up tonight.")
        cancel.cancel()
        runCurrent()
        assertFalse("no error box", cancel.ui.value.failed)
        assertFalse(cancel.ui.value.open)
        assertEquals(listOf(EndedRoute.PartnerEnded), routed)
    }

    // -- the switch closes every sheet, and sends nothing ------------------------------------

    private fun imHere(store: FakeImHereStore, reread: () -> Unit = {}) = ImHereViewModel(
        store, { LocationFix(52.5, 13.4, 8.0) }, { false }, InMemoryBothHereLedger(), RecordingAnalytics(),
        clock = { meet.minusSeconds(5 * 60) }, newId = { "id-1" }, reread = reread,
    )

    @Test
    fun `with I'm here's code sheet open the switch closes it, and nothing more reaches the store`() = runTest(dispatcher) {
        val store = FakeImHereStore()
        val vm = imHere(store)
        vm.bind(date(checkedIn = false))
        runCurrent()
        vm.tap(ImHereEntry.DateScreen)
        runCurrent()
        assertEquals(ImHerePopup.QrFirst, vm.ui.value.popup)
        val calls = store.taps.size + store.scans.size + store.confirms
        vm.dateGone()
        runCurrent()
        assertNull(vm.ui.value.popup)
        // Nothing can act on it afterwards: every verb is inert with no date.
        vm.openPartnerGuard()
        vm.confirmPartner()
        vm.openScanner()
        vm.scan("anything")
        vm.retry()
        runCurrent()
        assertEquals(calls, store.taps.size + store.scans.size + store.confirms)
        assertNull(vm.ui.value.popup)
    }

    @Test
    fun `a tap refused not_active closes the sheet and reads the date again, with no error`() = runTest(dispatcher) {
        val store = FakeImHereStore().also { it.tapAnswers += ImHereResult.Refused(ImHereRefusal.NotActive) }
        var rereads = 0
        val vm = imHere(store) { rereads++ }
        vm.bind(date(checkedIn = false))
        runCurrent()
        vm.tap(ImHereEntry.DateScreen)
        runCurrent()
        assertNull(vm.ui.value.popup)
        assertEquals(1, rereads)
    }
}
