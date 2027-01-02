/*
 * ImHereSamples.kt
 * ShowUp · I'm here's values as the spec sheet draws them (SHOWUP-211, Date 03): Leonie at Cafe Krone, 19:00, so the
 * window is 18:50 to 19:30. For the previews, the other tickets' samples (their Date screens' footers), and the frames
 * A to Q ([frame]) that the debug States page, the fit sweep and the evidence harness all draw -- one copy, as
 * [com.showup.date.end.DateEndSamples] is for 197. The unit tests keep their own values, so a sample edited for a
 * picture never changes what a test asserts.
 */
package com.showup.imhere

import androidx.compose.foundation.ScrollState
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.Modifier
import com.showup.date.ActiveDate
import com.showup.date.DateSamples
import com.showup.date.DateScreen
import com.showup.date.DateUi
import com.showup.date.matchmate.MatchMateSamples
import com.showup.designsystem.LocalSheetScroll
import com.showup.designsystem.blurBehindModalShell
import com.showup.profile.LocationScreenContext
import com.showup.profile.LocationState
import com.showup.profile.ProfileLocationScreen
import java.time.Instant

object ImHereSamples {
    private val DATE: ActiveDate = DateSamples.DATE
    private val NAME: String get() = DATE.match.name

    val PLACE: String get() = DATE.place?.name.orEmpty()

    /** `18:50` and `19:30`, the bar's two times, on the sheet's clock. */
    val OPENS: String = imHereClock(opensAt(DATE.meetAt), DateSamples.ZONE)
    val CLOSES: String = imHereClock(closesAt(DATE.meetAt), DateSamples.ZONE)

    /** 18:56, inside the window: the sheet's status-bar clock on every frame from A. */
    val OPEN_NOW: Instant = DATE.meetAt.minusSeconds(4 * 60)

    /** 19:31, the window closed (C). */
    val CLOSED_NOW: Instant = closesAt(DATE.meetAt).plusSeconds(60)

    /** When Leonie's I'm here was stored: 18:52 (N's `is here · 18:52`). */
    val PARTNER_AT: Instant = DATE.meetAt.minusSeconds(8 * 60)

    /** A signed code's shape (71 base64url characters): what the server answers, drawn as the real QR it would be. */
    const val TOKEN = "AQ5kZW1vLWRhdGUtMDAwMDAxdXNlci0wMDAwMDF4eHh4eHh4eHgAAAGVk1Oq8Kq4yN2Ze0Q"

    /** Q's ice breaker, from Date 10's list. */
    val QUESTION: String = MatchMateSamples.SHORT.text

    /** [date] with the viewer's state [state]; [partnerAt] stores Leonie's I'm here too. */
    fun here(
        date: ActiveDate = DATE,
        state: ImHereState = ImHereState.None,
        met: Boolean = false,
        partnerAt: Instant? = if (state == ImHereState.Both) PARTNER_AT else null,
    ): ActiveDate = date.copy(
        imHere = date.imHere.copy(state = state, met = met, partnerHere = partnerAt != null, partnerHereAt = partnerAt),
    )

    /** The bar as it stands at [now] against the sample date's window (B before 18:50, A inside, C after 19:30). */
    @Composable
    fun bar(now: Instant = DateSamples.B_NOW) =
        ImHereBar(NAME, windowAt(opensAt(DATE.meetAt), closesAt(DATE.meetAt), now), OPENS, CLOSES, onTap = {}, onShowCode = {}, onScan = {})

    /** K ([both] false) or M, End date on. */
    @Composable
    fun statusBar(both: Boolean = false) =
        DateStatusBar(NAME, onEnd = {}, onPartnerHere = if (both) null else ({}))

    /** The view model's value with [popup] up: the window open, the code drawn. */
    fun ui(
        popup: ImHerePopup?,
        state: ImHereState = ImHereState.None,
        partnerHere: Boolean = false,
        code: QrCode = QrCode.Ready(TOKEN),
        busy: Boolean = false,
    ) = ImHereUi(
        state = state,
        window = ImHereWindow.Open,
        opensAt = opensAt(DATE.meetAt),
        closesAt = closesAt(DATE.meetAt),
        partnerHere = partnerHere,
        partnerHereAt = if (partnerHere) PARTNER_AT else null,
        popup = popup,
        code = code,
        busy = busy,
    )

    /** [screen] with [ui]'s sheet or scanner over it; [actions] the frame's (a dev frame's leave its close). */
    @Composable
    fun over(ui: ImHereUi, question: String? = QUESTION, actions: ImHereActions = ImHereActions(), screen: @Composable () -> Unit) =
        ImHereOver(ui, NAME, PLACE, question, actions, screen = screen)

    // ── the ticket's frames A to Q (Task 5) ─────────────────────────────────────────────────────────

    /** The ticket's frame letters, in order: its table A to Q. */
    val LETTERS: List<String> = ('A'..'Q').map { it.toString() }

    /**
     * What the dev frames add beside A to Q: `Tap I’m here first` inside the window and before it (built here, shown
     * only in the dev frames until Date 06 wires it to Report, R15), and the date location gate -- not this ticket's
     * (Search 04 / Profile 12, `context="date"`), but what stands before every frame here when location is off, so
     * it keeps the States row and the fit sweep 195 G gave it.
     */
    val EXTRAS: List<String> = listOf("first", "first-closed", "gate")

    /**
     * States the app draws between the table's frames, for the fit sweep (no States row: they are not the ticket's):
     * G once Leonie is here (`Scan {name}'s code` for its second button), H while the code loads, J while Yes is on its
     * way, K with the end routes off (no End date), N once this person is here too (`Open chat`), Q with no list.
     */
    val VARIANTS: List<String> = listOf("G-partner", "H-loading", "J-busy", "K-no-end", "N-you-here", "Q-no-list")

    /**
     * The date every frame draws: the kit's `coordOpen` (the chat open, its tutorial seen) with the end routes on, as
     * the kit draws End date on K and M and the Report card, at the viewer's [state]; [partnerAt] Leonie's I'm here.
     */
    private fun frameDate(
        state: ImHereState = ImHereState.None,
        met: Boolean = false,
        partnerAt: Instant? = null,
        ends: Boolean = true,
    ): ActiveDate = here(DATE.copy(coordinateOpen = true, chatTutorialSeen = true, endsEnabled = ends), state, met, partnerAt)

    /**
     * The Date screen at [now] as the host draws it: A, B or C in the footer slot until the viewer's own I'm here, then
     * K (`{name} is here` while Leonie is not confirmed) or M -- only End date, so nothing with the end routes off.
     * [cleared] is a card N this phone already cleared: the kit's frames with no `coordUnread` draw none.
     */
    @Composable
    private fun screen(date: ActiveDate, now: Instant, scroll: ScrollState?, cleared: Boolean = false) {
        val waiting = partnerButtonShown(date)
        DateScreen(
            DateUi(date, now, loading = false, arrivalSeenAt = if (cleared) date.imHere.partnerHereAt else null),
            DateSamples.ZONE,
            showReport = date.endsEnabled,
            imHereBar = { bar(now) },
            statusBar = {
                if (waiting || date.endsEnabled) {
                    DateStatusBar(NAME, onEnd = if (date.endsEnabled) ({}) else null, onPartnerHere = if (waiting) ({}) else null)
                }
            },
            scroll = scroll ?: rememberScrollState(),
        )
    }

    /** `Tap I’m here first` over the Date screen, blurred as a `ModalShell` blurs what is under it. */
    @Composable
    private fun first(window: ImHereWindow, now: Instant, leave: () -> Unit) =
        Box(Modifier.fillMaxSize()) {
            Box(Modifier.fillMaxSize().blurBehindModalShell(1f)) { screen(frameDate(), now, null) }
            ImHereFirstSheet(window = window, opens = OPENS, onImHere = {}, onNotNow = leave)
        }

    /** The date location gate over the Date screen, denied, on the sheet's clock: what location off shows instead. */
    @Composable
    private fun gate() = ProfileLocationScreen(
        state = LocationState.Denied,
        context = LocationScreenContext.Date(
            name = NAME, meetDay = DATE.meetDay, meetAt = DATE.meetAt, place = PLACE, photoUrl = null,
            now = OPEN_NOW, zone = DateSamples.ZONE, onTab = {},
        ),
    )

    // ── the Date 03 addendum's frames (SHOWUP-216): the sheet's A, A with Leonie here, B and C ──────────

    /** The addendum's frame ids: A (Precise location is off), its partner variant, B (after meet + 30) and C (the
     * location step); then addendum 2's: D the bar after meet + 30 with nobody here, E its `Show my code`. */
    val ADDENDUM: List<String> = listOf("A", "A-partner", "B", "C", "D", "E")

    /** 19:34, four minutes past the window: frame B's clock. */
    val AFTER_CLOSE_NOW: Instant = closesAt(DATE.meetAt).plusSeconds(4 * 60)

    /** 18:58, when Leonie's I'm here was stored in frame B. */
    val PARTNER_AT_B: Instant = DATE.meetAt.minusSeconds(2 * 60)

    /**
     * Addendum frame [id], drawn as the sheet draws it: A the sheet over the Date screen in state B of the bar (window
     * open, 18:56) with `Show your code instead`; A-partner the same with Leonie already here (`Scan {name}'s code`); B
     * the {name}-is-here card at 19:34 (closed line, Scan, Open chat; the viewer not here); C the location step with its
     * fourth row (the REAL screen, whose buttons do nothing here but Not now, which is [leave]). [scroll] drives B's end.
     */
    @Composable
    fun addendum(id: String, scroll: ScrollState? = null, sheetScroll: ScrollState? = null, leave: () -> Unit = {}) {
        val acts = ImHereActions(onClose = leave, onNotYet = leave)
        CompositionLocalProvider(LocalSheetScroll provides sheetScroll) {
            when (id) {
                "A" -> over(ui(ImHerePopup.Approx), actions = acts) { screen(frameDate(), OPEN_NOW, scroll) }
                "A-partner" -> over(ui(ImHerePopup.Approx, partnerHere = true), actions = acts) {
                    screen(frameDate(partnerAt = PARTNER_AT), OPEN_NOW, scroll)
                }
                "B" -> screen(frameDate(partnerAt = PARTNER_AT_B), AFTER_CLOSE_NOW, scroll)
                "C" -> ProfileLocationScreen(state = LocationState.Ask, onNotNow = leave)
                "D" -> screen(frameDate(), AFTER_CLOSE_NOW, scroll)
                "E" -> over(ui(ImHerePopup.QrClosed), actions = acts) { screen(frameDate(), AFTER_CLOSE_NOW, scroll) }
                else -> Text("Unknown state $id (I'm here addendum)")
            }
        }
    }

    /**
     * Frame [id] -- a letter of [LETTERS], an [EXTRAS] or a [VARIANTS] name -- drawn as the ticket's kit props draw it
     * (`ScreenMatchCoord`): A to C, N the bar (`checkInFlow`, not here yet) at 18:56, 17:42 or 19:31; K and the sheets
     * from it (H, J, L) after this person's own I'm here (`hereState="you"`); M and Q both here; D to G, I, O and P over
     * A; O and P with Leonie here (`partnerHere`). [scroll] is the Date screen's and [sheetScroll] the sheet's, which the
     * fit sweep and the evidence drive to their ends; [leave] is what back, a scrim, the ✕ and a close do in the dev
     * frames (left as no-ops they would swallow back, as the gallery's header says).
     */
    @Composable
    fun frame(id: String, scroll: ScrollState? = null, sheetScroll: ScrollState? = null, leave: () -> Unit = {}) {
        val acts = ImHereActions(onClose = leave, onNotYet = leave)
        val none = frameDate()
        val you = frameDate(ImHereState.You)
        val both = frameDate(ImHereState.Both, met = true, partnerAt = PARTNER_AT)
        val partner = frameDate(partnerAt = PARTNER_AT)
        CompositionLocalProvider(LocalSheetScroll provides sheetScroll) {
            when (id) {
                // A · B · C, the bar in the footer slot.
                "A" -> screen(none, OPEN_NOW, scroll)
                "B" -> screen(none, DateSamples.B_NOW, scroll)
                "C" -> screen(none, CLOSED_NOW, scroll)
                // D to G and I, over A: the tap's check and its three ways of storing nothing, and the code instead.
                "D" -> over(ui(ImHerePopup.Locating), actions = acts) { screen(none, OPEN_NOW, scroll) }
                "E" -> over(ui(ImHerePopup.NoFix), actions = acts) { screen(none, OPEN_NOW, scroll) }
                "F" -> over(ui(ImHerePopup.NotSaved), actions = acts) { screen(none, OPEN_NOW, scroll) }
                "G" -> over(ui(ImHerePopup.TooFar), actions = acts) { screen(none, OPEN_NOW, scroll) }
                "G-partner" -> over(ui(ImHerePopup.TooFar, partnerHere = true), actions = acts) { screen(partner, OPEN_NOW, scroll) }
                "I" -> over(ui(ImHerePopup.QrFallback), actions = acts) { screen(none, OPEN_NOW, scroll) }
                // H, J, L over K: your own I'm here stored, Leonie not confirmed.
                "H" -> over(ui(ImHerePopup.QrFirst, ImHereState.You), actions = acts) { screen(you, OPEN_NOW, scroll) }
                "H-loading" -> over(ui(ImHerePopup.QrFirst, ImHereState.You, code = QrCode.Loading), actions = acts) { screen(you, OPEN_NOW, scroll) }
                "J" -> over(ui(ImHerePopup.PartnerGuard, ImHereState.You), actions = acts) { screen(you, OPEN_NOW, scroll) }
                "J-busy" -> over(ui(ImHerePopup.PartnerGuard, ImHereState.You, busy = true), actions = acts) { screen(you, OPEN_NOW, scroll) }
                "L" -> over(ui(ImHerePopup.QrArrived, ImHereState.You), actions = acts) { screen(you, OPEN_NOW, scroll) }
                // K and M, the date status bar.
                "K" -> screen(you, OPEN_NOW, scroll)
                "K-no-end" -> screen(frameDate(ImHereState.You, ends = false), OPEN_NOW, scroll)
                "M" -> screen(both, OPEN_NOW, scroll, cleared = true)
                // N: Leonie's I'm here, hoisted under the hero, while this person is not here yet -- and once they are.
                "N" -> screen(partner, OPEN_NOW, scroll)
                "N-you-here" -> screen(frameDate(ImHereState.Both, partnerAt = PARTNER_AT), OPEN_NOW, scroll)
                // O and P, the scanner, full screen.
                "O" -> over(ui(ImHerePopup.Scanner, partnerHere = true), actions = acts) { screen(partner, OPEN_NOW, scroll, cleared = true) }
                "P" -> over(ui(ImHerePopup.ScanFailed, partnerHere = true), actions = acts) { screen(partner, OPEN_NOW, scroll, cleared = true) }
                // Q over M.
                "Q" -> over(ui(ImHerePopup.BothHere, ImHereState.Both, partnerHere = true), actions = acts) { screen(both, OPEN_NOW, scroll, cleared = true) }
                "Q-no-list" -> over(ui(ImHerePopup.BothHere, ImHereState.Both, partnerHere = true), question = null, actions = acts) {
                    screen(both, OPEN_NOW, scroll, cleared = true)
                }
                // The dev frames' extras.
                "first" -> first(window = ImHereWindow.Open, now = OPEN_NOW, leave = leave)
                "first-closed" -> first(window = ImHereWindow.Before, now = DateSamples.B_NOW, leave = leave)
                "gate" -> gate()
                // Loud, never a quiet fallback: a row with no frame must be seen (and DevStatesTest reads these words).
                else -> Text("Unknown state $id (I'm here)")
            }
        }
    }
}
