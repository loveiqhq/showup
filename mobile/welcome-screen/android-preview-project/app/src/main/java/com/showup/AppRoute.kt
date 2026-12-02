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
     * G or H (SHOWUP-194), after a date ended in the chat. The outcome rides in the route itself, so
     * a process death on it restores the same screen; [photoUrl] is the match's, for the avatar.
     */
    @Serializable
    data class DateEnded(
        val dateId: String,
        val name: String,
        val endedByYou: Boolean,
        val photoUrl: String?,
        /** Date 07's H: the other person cancelled (the default variant of the same screen). */
        val cancelled: Boolean = false,
    ) : AppRoute

    /**
     * Date 08 (SHOWUP-199): what the person who did NOT end the date sees. Everything it draws rides in the route, so a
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
        /**
         * Review 01 (SHOWUP-203): true when the server's variant is `normal` and not sent, so `Proceed to review` opens the
         * review; false keeps Date 08 / 09's old behaviour. The review's own values ride beside it as plain fields (the
         * type-safe routes take no nested route): see [reviewRoute].
         */
        val review: Boolean = false,
        val reviewPlace: String? = null,
        val reviewEndReason: String? = null,
        val reviewReferrer: String? = null,
    ) : AppRoute {
        /** The review this screen opens, or null when it opens none. */
        fun reviewRoute(): Review? = if (!review || reviewEndReason == null) null else Review(
            dateId = dateId, name = name, place = reviewPlace, meetAt = meetAt, endReason = reviewEndReason, referrer = reviewReferrer,
        )
    }

    /**
     * Review 01 (SHOWUP-203): "Rate the date", pushed over whatever opened it and popped back to the flow. Everything it
     * draws rides in the route, so a process death on it restores the screen (the answers reopen empty). It has no way
     * out but Send review; the host consumes back. [place] is the held date's agreed place, null when no date was held;
     * [meetAt] an ISO instant; [endReason] is registry section 43; [referrer] a `screen_id`, null on a cold start.
     */
    @Serializable
    data class Review(
        val dateId: String,
        val name: String,
        val place: String? = null,
        val meetAt: String? = null,
        val endReason: String,
        val referrer: String? = null,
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
