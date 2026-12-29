/*
 * AppRoute.kt
 * ShowUp · the destinations of the app's NavHost (Navigation Compose)
 *
 * ADOPTED WITH THE DATE SEARCH EPIC (SHOWUP-187), at the trigger `android-preview-project/CLAUDE.md`
 * names: "the profile/discovery flows" -- and a screen reachable from two places, since the search
 * profile opens from both the Premium grid and the Likes tab.
 *
 * SHELL FIRST, as the same section prescribes. The whole existing flow -- sign-up, the tutorial,
 * profile creation, the Check-In and the tab placeholders -- is ONE destination, [AppRoute.Flow],
 * keeping its own `FlowScreen` routing, exactly as the rule keeps `SignUpFlow` one destination with
 * its own `Step`. Every view model stays where it was, above the NavHost and activity-scoped, so
 * nothing in that flow changes behaviour. The destinations the Search stories add are pushed over it
 * and popped back to it, which is the case the library exists for: a real back stack, system back
 * and saved state, without a hand-rolled router.
 *
 * Type-safe routes: each destination is a `@Serializable` object or class, never a string path.
 */
package com.showup

import kotlinx.serialization.Serializable

@Serializable
sealed interface AppRoute {
    /** Sign-up, tutorial, profile creation, the Check-In and the tabs: `FlowScreen` decides. */
    @Serializable
    data object Flow : AppRoute

    /**
     * The profile, opened from the Premium grid (SHOWUP-185) or the Likes tab (SHOWUP-186). Which
     * profile, and from which list, is the search view model's (`SearchUiState.opened`): the route
     * carries nothing, so a profile the view model no longer holds -- after a process death -- is
     * popped rather than drawn empty.
     */
    @Serializable
    data object SearchProfile : AppRoute

    /**
     * The location gate pushed over a profile opened from the Likes tab (SHOWUP-188 D): `Confirm
     * date` found location unavailable. Whether it is up is the gate view model's
     * (`LocationGateUiState.overProfile`), as the profile's is the search view model's.
     */
    @Serializable
    data object LocationGate : AppRoute

    /**
     * The match's profile, read-only, opened from the Date screen (SHOWUP-193 ⑫). Whether it is up
     * is the date profile view model's (`DateProfileViewModel.state`), so a process death that
     * restores it with nothing open pops it, as [SearchProfile] is popped.
     */
    @Serializable
    data object DateProfile : AppRoute

    /**
     * The chat tutorial (SHOWUP-194 A), pushed over the Date screen before the first open of each
     * date's chat. `Open the chat` replaces it with [Chat]; back pops it.
     */
    @Serializable
    data object ChatTutorial : AppRoute

    /**
     * The coordinate chat (SHOWUP-194 B to F), pushed over the Date screen. [entry] is the §39
     * `chat_entry` wire value it was opened from. The thread, the draft and the chip are the chat
     * view model's, held for the session; the route carries only how it was reached.
     */
    @Serializable
    data class Chat(val entry: String) : AppRoute

    /**
     * J or K (SHOWUP-215), after the two called the date off together. Everything it draws rides in the route, so a process
     * death on it restores the same screen: [youWereHere] picks K over J, [matchAgain] is the viewer's own stored answer
     * (`yes`, `no` or null) as the screen was left.
     */
    @Serializable
    data class CalledOff(
        val dateId: String,
        val name: String,
        val photoUrl: String?,
        val youWereHere: Boolean = false,
        val matchAgain: String? = null,
    ) : AppRoute

    /** L (SHOWUP-215): the requester's call-off got no answer by the meet time. [meetAt] is an ISO instant; null drops nothing it can't. */
    @Serializable
    data class CallOffExpired(
        val dateId: String,
        val name: String,
        val photoUrl: String?,
        val meetAt: String? = null,
    ) : AppRoute

    /**
     * F, G or H (SHOWUP-214): what each person sees once a date is cancelled. One route, because it is one component with
     * three payloads: [byYou] is the canceller's F; otherwise G, or H when [youWereHere]. Everything it draws rides in the
     * route, so a process death on it restores the same screen. [message] is the canceller's own words, for G and H.
     */
    @Serializable
    data class DateCancelled(
        val dateId: String,
        val name: String,
        val byYou: Boolean,
        val photoUrl: String?,
        val message: String? = null,
        val youWereHere: Boolean = false,
    ) : AppRoute

    /**
     * Date 08 (SHOWUP-217): what the person who did NOT end the date sees. Everything it draws rides in the route, so a
     * process death on it restores the same screen; [screen] is the server's `partnerScreen` wire value. It has no
     * way out but its one button (the host consumes back).
     */
    @Serializable
    data class PartnerEnded(
        val dateId: String,
        val name: String,
        val screen: String,
        val photoUrl: String?,
        /** Date 09's `{time}` as an ISO instant (SHOWUP-200); the server sends it on every outcome, but only Date 09 draws it; null from an older server. */
        val meetAt: String? = null,
        /** Date 08: the two met for a fact when the date ended; flow 10 picks C's review by it. */
        val metConfirmed: Boolean = false,
        /** Date 09 / 12: the server's `endCase` wire value (SHOWUP-218, 219); null on Date 08. */
        val endCase: String? = null,
    ) : AppRoute

    /**
     * The time or place picker (SHOWUP-196, Date 05 A, B, K, M, N), pushed over whatever opened it: the Date
     * screen's locked card, or the chat. [kind] is `time` or `place` and [entry] the §42 `change_entry` wire
     * value; both ride in the route, and the selection, the typed query and the send's id are the model's saved state,
     * so a process death restores the same picker as it was (the host waits for the date to load before it draws,
     * rather than popping). Back is Cancel. [query] is debug only: the States page's frame N opens on its search (the
     * model reads it as a restored query); every product entry leaves it null.
     */
    @Serializable
    data class ChangePicker(val kind: String, val entry: String, val query: String? = null) : AppRoute
}
