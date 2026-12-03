//
//  AppRoute.swift
//  ShowUp · the destinations of the app's NavigationStack
//
//  The Swift twin of `AppRoute.kt`. ADOPTED WITH THE DATE SEARCH EPIC (SHOWUP-187), at the trigger
//  `ios-app/CLAUDE.md` names: "the profile/discovery flows" -- and a screen reachable from two places,
//  since the search profile opens from both the Premium grid and the Likes tab.
//
//  SHELL FIRST, as the same section prescribes. The whole existing flow -- sign-up, the tutorial,
//  profile creation, the Check-In and the tab placeholders -- is the stack's ROOT, keeping its own
//  `FlowScreen` switch and its `@SceneStorage` restoration, exactly as the rule keeps `SignUpFlowView`
//  one destination with its own `Step`. Nothing in it changes behaviour. The destinations the Search
//  stories add are pushed over it and popped back to it: a real back stack, the system swipe-back
//  and the back button's semantics, without a hand-rolled router.
//
//  Each Search story adds the destination it needs, with its `navigationDestination`.
//

import Foundation

enum AppRoute: Hashable, Sendable {
    /// The profile, opened from the Premium grid (SHOWUP-185) or the Likes tab (SHOWUP-186). Which
    /// profile, and from which list, is the search model's (`SearchUiState.opened`): the route carries
    /// nothing, so a profile the model no longer holds -- after the process ended -- is popped rather
    /// than drawn empty.
    case searchProfile
    /// The location gate pushed over a profile opened from the Likes tab (SHOWUP-188 D): `Confirm date`
    /// found location unavailable. Whether it is up is the gate model's (`LocationGateUiState.overProfile`).
    case locationGate
    /// The match's profile, read-only, opened from the Date screen (SHOWUP-193 ⑫). Whether it is up is
    /// `DateProfileModel`'s, as the Search profile's is `SearchModel`'s.
    case dateProfile
    /// The chat tutorial (SHOWUP-194 A), pushed over the Date screen before the first open of each date's
    /// chat. `Open the chat` replaces it with `chat`; back pops it.
    case chatTutorial
    /// The coordinate chat (SHOWUP-194 B to F), pushed over the Date screen, with the §39 entry it was
    /// opened from. The thread, the draft and the chip are the chat model's, held for the session.
    case chat(ChatEntry)
    /// G or H (SHOWUP-194), after a date ended in the chat: the outcome rides in the route, with the
    /// match's photo for the avatar.
    case dateEnded(EndedOutcome, photoURL: URL?)
    /// Date 08 (SHOWUP-199): what the person who did NOT end the date sees. Everything it draws rides in the route; it
    /// has no way out but its one button (the path refuses a pop off it, `canGoBack`).
    /// `meetAt` is Date 09's `{time}` as an ISO instant (SHOWUP-200); the server sends it on every outcome, but only Date 09 draws it; nil from an older server.
    case partnerEnded(dateId: String, name: String, screen: PartnerScreen, photoURL: URL?, meetAt: String? = nil,
                      review: ReviewTicket? = nil)
    /// Review 01 (SHOWUP-203): "Rate the date", pushed over whatever opened it and replacing it. Everything it draws rides in
    /// the ticket; it has no way out but Send review (the path refuses a pop off it, `canGoBack`).
    case review(ReviewTicket)
    /// The time or place picker (SHOWUP-196, Date 05 A, B, K, M, N), pushed over whatever opened it: the Date
    /// screen's locked card, or the chat. `kind` and the §42 `entry` ride in the route; back is Cancel.
    case changePicker(kind: ChangeKind, entry: ChangeEntry)
}
