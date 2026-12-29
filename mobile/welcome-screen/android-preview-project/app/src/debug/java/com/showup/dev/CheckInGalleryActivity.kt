/*
 * CheckInGalleryActivity.kt
 * ShowUp · every Check-In frame the tickets name, one per launch, on a real device (debug only)
 *
 * The evidence renders (`EvidenceScreenshots`) are Robolectric: right layout, but software drawing
 * -- no RenderEffect blur, no elevation, hinted text advances. This draws the same fixtures on a
 * real phone, with the platform's own insets, so a frame can be captured exactly as a user sees it:
 *
 *   adb shell am start -n com.showup/com.showup.dev.CheckInGalleryActivity --es state 179B
 *   adb exec-out screencap -p > 179B.png
 *
 * One state per launch, chosen by `state` -- a picture, not a flow; the flow itself is walked in
 * MainActivity with `dev_checkin` (DevCheckInStore.kt). In the debug source set and the debug
 * manifest only, so a release build has neither the class nor the activity.
 */
package com.showup.dev

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import com.showup.change.ChangeSamples
import com.showup.date.cancel.CancelSamples
import com.showup.date.end.DateEndSamples
import com.showup.search.messageDraft
import com.showup.search.SearchUiState
import com.showup.search.SearchSamples
import com.showup.search.SearchProfileScreen
import com.showup.search.SearchPlayback
import com.showup.search.LikeSheet
import com.showup.profile.MediaKind
import com.showup.api.CallFailure
import com.showup.date.DATE_LOCKED_TABS
import com.showup.date.DateCopy
import com.showup.date.DateSamples
import com.showup.date.DateScreen
import com.showup.date.DateUi
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.ScrollState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.material3.Text
import com.showup.checkin.CheckInAvailabilityScreen
import com.showup.checkin.CheckInCopy
import com.showup.checkin.CheckInFilters
import com.showup.checkin.CheckInFiltersScreen
import com.showup.checkin.CheckInGateScreen
import com.showup.checkin.CheckInIntroScreen
import com.showup.checkin.CheckInMotivationScreen
import com.showup.checkin.CheckInStep
import com.showup.checkin.CheckInUpliftScreen
import com.showup.checkin.CheckInVibeScreen
import com.showup.checkin.SlotTier
import com.showup.checkin.checkInDays
import com.showup.checkin.gridOf
import com.showup.chat.ChatSamples
import com.showup.profile.LocationState
import com.showup.chat.ChatScreen
import com.showup.chat.ChatTutorialScreen
import com.showup.chat.ChatUi

class CheckInGalleryActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        enableEdgeToEdge()
        super.onCreate(savedInstanceState)
        val state = intent.getStringExtra("state") ?: "178A"
        // Back, the ✕ and a dialog's dismiss all close the frame: each screen registers its own back
        // handler, and left as no-ops here they swallowed back, so the frame could not be left.
        // The DEV tab rides over every frame: a frame is its own Activity, and the tab there closes it, back to the menu
        // it was opened from (Esma, 12 Dec 2026: the menu reachable wherever she is).
        setContent {
            androidx.compose.foundation.layout.Box(androidx.compose.ui.Modifier.fillMaxSize()) {
                CheckInGalleryFrame(state, leave = ::finish)
                DevTab(onOpen = ::finish)
            }
        }
    }
}

/** The kit's clock, 4:20pm, so Today starts at 5pm as on every sheet. */
private val KIT_DAYS = checkInDays(java.time.LocalDateTime.of(2026, 10, 13, 16, 20))
private val FIVE = setOf("coffee_chat", "sunset", "deep_talk", "playful", "no_rush")
private const val TYPING = "I have 2 tickets for the Berghain garden tonight and nobody to go with"
private const val CONTACT = "Text me on 0176 2345 6789 and we'll grab a drink tonight"
private const val WRITTEN = "I'll take you on a rafting tour on Wannsee — picnic included"

/** The frame for one [DEV_STATES] id. Internal so DevStatesTest can prove every menu entry draws its own. */
@Composable
internal fun CheckInGalleryFrame(state: String, leave: () -> Unit = {}) {
    val today = gridOf(CheckInStep.Today, KIT_DAYS)
    val tomorrow = gridOf(CheckInStep.Tomorrow, KIT_DAYS)
    when (state) {
        "178A" -> CheckInIntroScreen(onClose = leave)
        "178B" -> CheckInGateScreen()
        "179A" -> CheckInAvailabilityScreen(today, mapOf(18 to SlotTier.Preferred, 19 to SlotTier.Preferred, 20 to SlotTier.Available), false, onBack = leave, onClose = leave, onCancelNoToday = leave, onDismissNoToday = leave)
        "179B" -> CheckInAvailabilityScreen(today, emptyMap(), false, dialogOpen = true, onBack = leave, onClose = leave, onCancelNoToday = leave, onDismissNoToday = leave)
        "179C" -> CheckInAvailabilityScreen(tomorrow, emptyMap(), false, toast = CheckInCopy.TOMORROW_TOAST, toastTick = 1, onBack = leave, onClose = leave, onCancelNoToday = leave, onDismissNoToday = leave)
        "179D" -> CheckInAvailabilityScreen(tomorrow, mapOf(12 to SlotTier.Preferred, 13 to SlotTier.Preferred, 19 to SlotTier.Available), false, onBack = leave, onClose = leave, onCancelNoToday = leave, onDismissNoToday = leave)
        "179HIW" -> CheckInAvailabilityScreen(today, mapOf(18 to SlotTier.Preferred), true, onBack = leave, onClose = leave, onCancelNoToday = leave, onDismissNoToday = leave)
        "180A" -> CheckInMotivationScreen(selected = null, onBack = leave, onClose = leave)
        "180B" -> CheckInMotivationScreen(selected = null, toast = CheckInCopy.MOTIVATION_TOAST, toastTick = 1, onBack = leave, onClose = leave)
        "180C" -> CheckInMotivationScreen(selected = "long_term", onBack = leave, onClose = leave)
        "181A" -> CheckInVibeScreen(picked = emptySet(), onBack = leave, onClose = leave)
        "181B" -> CheckInVibeScreen(picked = emptySet(), toast = CheckInCopy.VIBE_TOAST_EMPTY, toastTick = 1, onBack = leave, onClose = leave)
        "181C" -> CheckInVibeScreen(picked = setOf("coffee_chat", "playful", "no_rush"), onBack = leave, onClose = leave)
        "181D" -> CheckInVibeScreen(picked = FIVE, toast = CheckInCopy.VIBE_TOAST_MAX, toastTick = 1, onBack = leave, onClose = leave)
        "181D-end" -> {
            val scroll = remember { ScrollState(0) }
            LaunchedEffect(Unit) { scroll.scrollTo(scroll.maxValue) }
            CheckInVibeScreen(picked = FIVE, toast = CheckInCopy.VIBE_TOAST_MAX, toastTick = 1, groupsScroll = scroll, onBack = leave, onClose = leave)
        }
        "182A" -> CheckInFiltersScreen(CheckInFilters(genders = setOf("woman")), onBack = leave, onClose = leave)
        "182B" -> CheckInFiltersScreen(CheckInFilters(genders = emptySet()), toast = CheckInCopy.FILTERS_TOAST, toastTick = 1, onBack = leave, onClose = leave)
        "182C" -> CheckInFiltersScreen(CheckInFilters(setOf("woman", "non_binary"), minAge = 25, maxAge = 35, distanceKm = 15), onBack = leave, onClose = leave)
        "183A" -> CheckInUpliftScreen(text = "", onBack = leave, onClose = leave)
        "183B" -> CheckInUpliftScreen(text = TYPING, onBack = leave, onClose = leave)
        "183C" -> CheckInUpliftScreen(text = CONTACT, blocked = true, toast = CheckInCopy.CONTACT_ERROR, toastTick = 1, onBack = leave, onClose = leave)
        "183D" -> CheckInUpliftScreen(text = WRITTEN, saving = true, onBack = leave, onClose = leave)
        "183E" -> CheckInUpliftScreen(text = WRITTEN, saveFailed = true, onBack = leave, onClose = leave)
        // Loud, never a quiet fallback: a menu entry with no frame must be seen, not shown as the intro.
        "184A" -> SearchProfileScreen(SearchSamples.rest(), SearchSamples.ZONE)
        "184B" -> SearchProfileScreen(SearchSamples.rest().copy(sheet = LikeSheet.Confirm), SearchSamples.ZONE, onCancelConfirm = leave)
        "184C" -> SearchProfileScreen(
            SearchSamples.rest().copy(sheet = LikeSheet.Message, draft = messageDraft("Leonie", "today")),
            SearchSamples.ZONE, onDismissMessage = leave,
        )
        "184D" -> SearchProfileScreen(SearchSamples.rest(SearchSamples.MINIMUM), SearchSamples.ZONE)
        "184F" -> SearchProfileScreen(SearchSamples.rest().copy(coach = true), SearchSamples.ZONE, onCoachDone = { _, _ -> leave() })
        "184-voice" -> SearchProfileScreen(
            SearchSamples.rest().copy(playback = SearchPlayback(MediaKind.Voice, 6_000, 14_000)), SearchSamples.ZONE,
        )
        "184-viewer" -> SearchProfileScreen(SearchSamples.rest().copy(viewerAt = 2), SearchSamples.ZONE, onCloseViewer = leave)
        "184-loading" -> SearchProfileScreen(SearchUiState(loading = true), SearchSamples.ZONE)
        "184-failed" -> SearchProfileScreen(SearchUiState(loading = false, failure = CallFailure.Network), SearchSamples.ZONE)
        "184-empty" -> SearchProfileScreen(SearchUiState(loading = false), SearchSamples.ZONE)
        "193A" -> DateScreen(DateUi(DateSamples.DATE, DateSamples.A_NOW, loading = false), DateSamples.ZONE)
        "193B" -> DateScreen(DateUi(DateSamples.DATE, DateSamples.B_NOW, loading = false), DateSamples.ZONE)
        "193C" -> DateScreen(DateUi(DateSamples.DATE.copy(unread = DateSamples.UNREAD), DateSamples.B_NOW, loading = false), DateSamples.ZONE)
        "193D-end" -> {
            val scroll = remember { ScrollState(0) }
            LaunchedEffect(scroll.maxValue) { scroll.scrollTo(scroll.maxValue) }
            DateScreen(DateUi(DateSamples.DATE, DateSamples.A_NOW, loading = false), DateSamples.ZONE, scroll = scroll)
        }
        "193-profile" -> SearchProfileScreen(
            SearchUiState(loading = false, queue = listOf(SearchSamples.FULL)), SearchSamples.ZONE,
            onBack = leave, readOnly = true, backLabel = DateCopy.PROFILE_BACK,
            disabledTabs = DATE_LOCKED_TABS, disabledHint = DateCopy.TAB_HINT,
        )
        "193-failed" -> DateScreen(DateUi(now = DateSamples.A_NOW, loading = false, failed = CallFailure.Network), DateSamples.ZONE)
        "194A" -> ChatTutorialScreen(ChatSamples.DATE.match.name, onOpen = {}, onBack = leave)
        "194B" -> ChatFrame(ChatSamples.B, leave)
        "194C" -> ChatFrame(ChatSamples.C, leave)
        "194D" -> ChatFrame(ChatSamples.D, leave)
        "194I" -> ChatFrame(ChatSamples.I, leave)
        "194J" -> ChatFrame(ChatSamples.J, leave)
        "215-agree", "215-expire" -> com.showup.date.calloff.CallOffSamples.frame("A")
        in DEV_STATES.filter { it.id.startsWith("215") && it.id.length == 4 }.map { it.id } -> com.showup.date.calloff.CallOffSamples.frame(state.removePrefix("215"))
        "196A" -> ChangeSamples.frame("A")
        "196B" -> ChangeSamples.frame("B")
        "196C" -> ChangeSamples.frame("C")
        "196D" -> ChangeSamples.frame("D")
        "196E" -> ChangeSamples.frame("E")
        "196F" -> ChangeSamples.frame("F")
        "196G" -> ChangeSamples.frame("G")
        "196H" -> ChangeSamples.frame("H")
        "196I" -> ChangeSamples.frame("I")
        "196J" -> ChangeSamples.frame("J")
        "196K" -> ChangeSamples.frame("K")
        "196L" -> ChangeSamples.frame("L")
        "196M" -> ChangeSamples.frame("M")
        "196N" -> ChangeSamples.frame("N")
        "213A" -> DateEndSamples.frame("A")
        "213B" -> DateEndSamples.frame("B")
        "213C" -> DateEndSamples.frame("C")
        "213D" -> DateEndSamples.frame("D")
        "213E" -> DateEndSamples.frame("E")
        "213F" -> DateEndSamples.frame("F")
        "213G" -> DateEndSamples.frame("G")
        "213H" -> DateEndSamples.frame("H")
        "213I" -> DateEndSamples.frame("I")
        "213J" -> DateEndSamples.frame("J")
        "213K" -> DateEndSamples.frame("K")
        "213L" -> DateEndSamples.frame("L")
        "214A" -> CancelSamples.frame("A")
        "214B" -> CancelSamples.frame("B")
        "214C" -> CancelSamples.frame("C")
        "214D" -> CancelSamples.frame("D")
        "214E" -> CancelSamples.frame("E")
        "214F" -> CancelSamples.frame("F")
        "214G" -> CancelSamples.frame("G")
        "214H" -> CancelSamples.frame("H")
        // 217's rows open live on the demo date; the picture is the fallback the gallery draws if one is opened here.
        "217A" -> com.showup.date.partnerend.PartnerEndedSamples.frame(com.showup.date.PartnerScreen.EndedNotConfirmed)
        "217B" -> com.showup.date.partnerend.PartnerEndedSamples.frame(com.showup.date.PartnerScreen.EndedDidntFind)
        "217C", "217C-chat" -> com.showup.date.partnerend.PartnerEndedSamples.frame(com.showup.date.PartnerScreen.EndedMet)
        "217D" -> com.showup.date.partnerend.PartnerEndedSamples.frame(com.showup.date.PartnerScreen.ConfirmedYou)
        "217E" -> com.showup.date.partnerend.PartnerEndedSamples.frame(com.showup.date.PartnerScreen.EndedUncomfortable)
        "218A" -> com.showup.date.partnerend.PartnerEndedSamples.closed(com.showup.date.EndCase.Met)
        "218B" -> com.showup.date.partnerend.PartnerEndedSamples.closed(com.showup.date.EndCase.Both)
        "218C", "218C-chat" -> com.showup.date.partnerend.PartnerEndedSamples.closed(com.showup.date.EndCase.You)
        "218D" -> com.showup.date.partnerend.PartnerEndedSamples.closed(com.showup.date.EndCase.Other)
        "218E" -> com.showup.date.partnerend.PartnerEndedSamples.closed(com.showup.date.EndCase.None)
        "219A" -> com.showup.date.partnerend.PartnerEndedSamples.closed(com.showup.date.EndCase.GoneBeforeMeet)
        "219B" -> com.showup.date.partnerend.PartnerEndedSamples.closed(com.showup.date.EndCase.GoneHere)
        "219C" -> com.showup.date.partnerend.PartnerEndedSamples.closed(com.showup.date.EndCase.GoneNotHere)
        "219-alert" -> {
            com.showup.checkin.SettingsPlaceholderScreen(
                disabled = com.showup.date.DATE_LOCKED_TABS, disabledHint = com.showup.date.DateCopy.TAB_HINT,
            )
            com.showup.account.DateStillOnAlert("Leonie", leave)
        }
        // 201's rows open live; the picture is the fallback: the card on the Date screen, the longest question for 201-long.
        "201", "201-three" -> com.showup.date.matchmate.MatchMateSamples.dateFrame(com.showup.date.matchmate.MatchMateSamples.ALL.first().text)
        "201-long" -> com.showup.date.matchmate.MatchMateSamples.dateFrame(com.showup.date.matchmate.MatchMateSamples.LONGEST.text)
        "201-none" -> com.showup.date.matchmate.MatchMateSamples.dateFrame(null)
        // 212's rows open live on the demo date; the picture is the fallback (D's end is scrolled by the live host).
        in DEV_STATES.filter { it.id.startsWith("212") }.map { it.id } ->
            com.showup.date.DateUpdateSamples.frame(state.removePrefix("212"))
        // 216's rows A to B open live on the demo date; C is the real location step, drawn still (Not now leaves).
        in DEV_STATES.filter { it.id.startsWith("216") }.map { it.id } ->
            com.showup.imhere.ImHereSamples.addendum(state.removePrefix("216"), leave = leave)
        // 211's frames: the ticket's kit props, still; back, a scrim and the scanner's ✕ leave.
        in DEV_STATES.filter { it.id.startsWith("211") }.map { it.id } ->
            com.showup.imhere.ImHereSamples.frame(state.removePrefix("211").removePrefix("-"), leave = leave)
        else -> Text("Unknown state $state")
    }
}

/** One of the chat's frames, still: nothing it draws reacts, and back leaves it. */
@Composable
private fun ChatFrame(ui: ChatUi, leave: () -> Unit) =
    ChatScreen(ui, DateSamples.ZONE, leave, { _, _ -> }, {}, {}, {}, {}, {}, {}, {})
