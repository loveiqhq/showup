//  ShowUpWelcomeApp.swift
//  ShowUp · Tutorial — app entry point
//
//  This target exists only to render the tutorial screens on a simulator or device. It is not the
//  ShowUp app; when the real iOS app exists these views move there and this goes away.
//
//  The navigation is a placeholder: real routing arrives with the rest of the app. It exists so the
//  flow can be walked end to end in the simulator.

import ShowUpAPI
import SwiftUI

@main
struct ShowUpWelcomeApp: App {

    /// Crash reporting starts in the initialiser, which is the earliest point this target owns.
    ///
    /// Starting it inside a view's `onAppear` instead would miss every crash that happens before
    /// the first frame — the ones that are hardest to reproduce and most likely to hit every user
    /// at once. Returns false and does nothing at all unless a DSN is configured for this build.
    init() {
        Crashes.start(
            enabled: CrashReporting.enabled,
            dsn: CrashReporting.dsn,
            environment: Self.isDebugBuild ? "development" : "production",
            release: "org.loveiq.showup@\(Self.version)"
        )
    }

    var body: some Scene {
        WindowGroup { SessionScope() }
    }

    // `static let`, not a computed `static var`. Both would compile, and audit/
    // check-swift-concurrency.py rejects any `static var` on sight -- a deliberately blunt rule,
    // because telling a computed property from stored mutable state by pattern matching is
    // unreliable and stored mutable global state is what Swift 6 actually rejects. `let` is the
    // better code here regardless: each of these is evaluated once rather than on every read.
    #if DEBUG
    private static let isDebugBuild = true
    #else
    private static let isDebugBuild = false
    #endif

    private static let version: String =
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
}

/// Slide-and-fade, matching the Android host.
///
/// Deliberately not `.move(edge:)`: that slides a full screen width, which reads as a page being
/// thrown rather than advanced. 64pt is roughly the sixth-of-a-width Android uses, so the two
/// platforms feel like the same product.
private struct SlideFade: ViewModifier {
    let x: CGFloat
    let opacity: Double
    func body(content: Content) -> some View {
        content.offset(x: x).opacity(opacity)
    }
}

/// The scene's root: everything the signed-in session holds lives under it, and goes with it.
///
/// WHEN THE SERVER ENDS THE SESSION the auth layer has already cleared the tokens; what is left is
/// everything the scene still holds for the person who was signed in — a dozen models, the flow
/// position, half-typed answers. Resetting each by hand is a list that goes stale the day a screen
/// is added, so the whole flow starts again instead, as Android's restart does: the epoch moves on,
/// `.id` rebuilds `TutorialFlow` with fresh `@State` models, and every scene key is a new, empty
/// slot (see `SceneKey`). The user lands on Startup, and the notice says why.
private struct SessionScope: View {
    /// The ONE literal scene key: the others are derived from it.
    @SceneStorage("session.epoch") private var epoch = 0
    /// Not scene-restored: a notice that came back after the app was killed would describe a
    /// moment that is long over.
    @State private var sessionNotice = false

    var body: some View {
        // The epoch this flow was built for. A flow torn down BY the rebuild that raised the notice
        // dismisses it on its way out (Startup's `onDisappear`), and that must not take down the
        // notice its replacement is about to show -- so a dismissal from an older flow is ignored.
        let builtFor = epoch
        TutorialFlow(epoch: epoch, sessionNotice: sessionNotice, onSessionNoticeDismissed: {
            if epoch == builtFor { sessionNotice = false }
        })
            .id(epoch)
            // `initial: true`, so news that landed before this view first drew — during the very
            // first request of a launch — is acted on, not missed.
            .onChange(of: SessionEndedSignal.shared.pending, initial: true) { _, pending in
                guard pending, SessionEndedSignal.shared.consume() else { return }
                // The kept ice-breaker deck is per person: it does not outlive the session (SHOWUP-201, R3).
                UserDefaultsDeckLedger().clear()
                epoch += 1
                sessionNotice = true
            }
    }
}

private struct TutorialFlow: View {
    /// Which signed-in session this flow belongs to — every scene key below is scoped to it.
    let epoch: Int
    /// The "please log in again" notice, owned by `SessionScope` so it survives the rebuild that
    /// put the user here. Startup shows it; see `SessionEndedNotice`.
    let sessionNotice: Bool
    let onSessionNoticeDismissed: () -> Void

    init(epoch: Int, sessionNotice: Bool, onSessionNoticeDismissed: @escaping () -> Void) {
        self.epoch = epoch
        self.sessionNotice = sessionNotice
        self.onSessionNoticeDismissed = onSessionNoticeDismissed
        _screenRaw = SceneStorage(wrappedValue: FlowScreen.signUp.rawValue,
                                  SceneKey.scoped("flow.screen", epoch: epoch))
        _outcomeRaw = SceneStorage(wrappedValue: SignUpOutcome.newAccount.storageKey,
                                   SceneKey.scoped("flow.outcome", epoch: epoch))
        _firstName = SceneStorage(wrappedValue: "",
                                  SceneKey.scoped("basics.firstName", epoch: epoch))
        _email = SceneStorage(wrappedValue: "", SceneKey.scoped("basics.email", epoch: epoch))
        _marketingConsent = SceneStorage(wrappedValue: false,
                                         SceneKey.scoped("basics.marketingConsent", epoch: epoch))
        _promptsStored = SceneStorage(wrappedValue: "",
                                      SceneKey.scoped("profile.prompts", epoch: epoch))
        _detailsStored = SceneStorage(wrappedValue: "",
                                      SceneKey.scoped("profile.details", epoch: epoch))
        _picksStored = SceneStorage(wrappedValue: "", SceneKey.scoped("profile.picks", epoch: epoch))
        _confettiPlayed = SceneStorage(wrappedValue: false,
                                       SceneKey.scoped("embrace2.confettiPlayed", epoch: epoch))
        _locationStartRaw = SceneStorage(wrappedValue: LocationState.ask.rawValue,
                                         SceneKey.scoped("location.start", epoch: epoch))
        _cameFromRaw = SceneStorage(wrappedValue: "",
                                    SceneKey.scoped("flow.cameFrom", epoch: epoch))
        _dobStored = SceneStorage(wrappedValue: "", SceneKey.scoped("basics.dob", epoch: epoch))
        _hideAgeStored = SceneStorage(wrappedValue: false,
                                      SceneKey.scoped("basics.hideAge", epoch: epoch))
        _searchLikeStored = SceneStorage(wrappedValue: "", SceneKey.scoped("search.like", epoch: epoch))
        _changeStored = SceneStorage(wrappedValue: "", SceneKey.scoped("change.picker", epoch: epoch))
        _dateEndStored = SceneStorage(wrappedValue: "", SceneKey.scoped("date.end", epoch: epoch))
        _cancelStored = SceneStorage(wrappedValue: "", SceneKey.scoped("date.cancel", epoch: epoch))
    }

    // SceneStorage, not State: a process death mid-tutorial should not silently drop the user back
    // to card 1. Android has survived this since it was written, because rememberSaveable is the
    // default idiom there; iOS had no restoration at all.
    //
    // Scene-scoped and NOT @AppStorage on purpose. This is where the user is right now, not a
    // preference -- @AppStorage would still be holding a half-finished tutorial position weeks
    // later, and would restore it into a scene that had been properly closed.
    @SceneStorage private var screenRaw: String
    private var screen: FlowScreen { FlowScreen(rawValue: screenRaw) ?? .signUp }

    // Transition direction only. Deliberately NOT restored: there is no animation on a relaunch,
    // so the value it would restore describes a movement that is not happening.
    @State private var forward = true

    // Kept only so the placeholder home screen can name the rule that sent the user there, which
    // is what makes SHOWUP-146 demonstrable. Not product state, but it has to survive with the
    // screen or Home restores describing the wrong route.
    @SceneStorage private var outcomeRaw: String
    private var outcome: SignUpOutcome { SignUpOutcome(storageKey: outcomeRaw) ?? .newAccount }

    // Demo state for "The basics". Scene-scoped like the rest of the flow, but in-memory only:
    // the real flow persists per completed step and resumes onto the last incomplete one, which
    // depends on a profile-progress store that does not exist yet. Walkable, not shipped.
    @SceneStorage private var firstName: String
    @SceneStorage private var email: String
    @SceneStorage private var marketingConsent: Bool

    // ── "The basics" now talks to the backend ──────────────────────────────
    //
    // The code screen sends, waits, counts down against a SERVER timestamp and retries, which is
    // the moment the iOS CLAUDE.md names for @Observable. The @SceneStorage values that used to
    // live here could not own a request in flight.
    //
    // Built once for the scene, from `APIAccess` — one client and one Keychain store for the
    // whole app. This used to construct its own `ShowUpAPI(tokens: KeychainTokenStore())`, which
    // was a second client deciding for itself which environment to talk to.
    @State private var basics = BasicsModel(
        repo: BasicsRepository(api: APIAccess.client),
        analytics: AppAnalytics.shared
    )

    // ── Signing in ─────────────────────────────────────────────────────────
    //
    // The other half of the same session. It shares `APIAccess.tokens` with `basics` deliberately
    // and not incidentally: this model WRITES the tokens that model then sends. Two stores would
    // both read the same Keychain items and so would probably work, and would fail confusingly
    // the first time one of them cached anything.
    @State private var phoneAuth = PhoneAuthModel(
        repo: PhoneAuthRepository(api: APIAccess.client, tokens: APIAccess.tokens)
    )

    // The date and the visibility choice stay scene-scoped as well as living on the model, so a
    // rotation mid-typing does not lose them. The model is the source of truth while the screen
    // is alive; these are what survive it.
    // ── "The real you" ─────────────────────────────────────────────────────
    //
    // Its own model for the same reason as the two above, and a sharper one: this screen holds
    // several uploads at once, each of which has to be cancellable on its own.
    @State private var photos = PhotosModel(
        repo: PhotosRepository(api: APIAccess.client),
        access: SystemPhotoAccess(),
        analytics: AppAnalytics.shared
    )

    /// Which OS surface is up, if any. Never both, and never one without the source sheet having
    /// asked first — a slot tap opens the sheet, and the sheet opens one of these.
    @State private var pickerSource: PhotoSource?

    /// The prompts screen has a model now, and the comment that used to sit here said when it
    /// would: "it becomes an `@Observable` the day persistence lands." `/me/prompts` exists.
    ///
    /// The scene storage is still here and still does the same job: the SAVED prompts come from
    /// the server, and this holds the half-written DRAFT, which is not a prompt and has nothing to
    /// send. The model writes through to it on every change.
    @SceneStorage private var promptsStored: String

    @State private var prompts = PromptsModel(repo: PromptsRepository(api: APIAccess.client),
                                              analytics: AppAnalytics.shared)

    /// The media step (SHOWUP-161).
    ///
    /// THE CAMERA IS NOT A SECOND `@State` HERE. It belongs to the capture factory, which the model
    /// holds, and the view reads it back through `media.cameraSession`. Holding it separately meant
    /// two `CameraSession` instances — SwiftUI's `@State` initialisers cannot reference each other,
    /// so the model built its own — and a viewfinder previewing one session while the recorder
    /// wrote from another is a live preview over a black recording.
    /// Reads the OS status. Separate from the model because the host needs it BEFORE the model
    /// exists — the skip is decided on the way out of media.
    private let notificationAccess = UNNotificationAccess()

    @State private var notifications = NotificationsModel(analytics: AppAnalytics.shared)

    @State private var reachability = ReachabilityModel(
        // No endpoint for the push consent yet -- see ReachabilityRepository.
        consent: NoConsentBackend(),
        analytics: AppAnalytics.shared
    )

    /// Held rather than built in `onAppear`: a new host every redraw would be a new object for
    /// the model's weak reference to point at, and the one built during a suspended
    /// `requestNotificationPermission` would be the one that goes away.
    private let reachabilityHost = AppReachabilityHost()

    @State private var media = MediaModel(
        repo: MediaRepository(api: APIAccess.client),
        access: AVMediaAccess(),
        capture: AVMediaCaptureFactory(),
        player: sharedMediaPlayer,
        analytics: AppAnalytics.shared
    )

    /// Read once per launch to decide where a half-finished profile picks up (flow rule 4a).
    private let progressRepo = ProfileProgressRepository(api: APIAccess.client)
    @State private var resumeChecked = false

    // ── the saved flow position, Location and "Share some details" (SHOWUP-165 to 173) ──────
    //
    // ONE model for Embrace 2 and the seven steps: they share one answer sheet, and each step's
    // back has to show the previous step's saved value. Its draft lives in scene storage, so a
    // scene restore mid-step keeps what was picked.
    @State private var details = DetailsModel(
        store: ProfileDetailsRepository(api: APIAccess.client),
        positions: FlowPositionReporter(api: APIAccess.client),
        analytics: AppAnalytics.shared
    )
    @SceneStorage private var detailsStored: String

    // Interests, Life and Future (SHOWUP-174 to 176): one model for the three, for the detail
    // group's reason — one answer sheet, and each step's back shows the previous step's saved picks.
    @State private var picks = PickModel(
        store: ProfileDetailsRepository(api: APIAccess.client),
        positions: FlowPositionReporter(api: APIAccess.client),
        analytics: AppAnalytics.shared
    )
    @SceneStorage private var picksStored: String

    // ── the 48hrs Check-In (SHOWUP-178 to SHOWUP-183) ───────────────────────
    //
    // One owner for the whole flow, built before its steps (epic, "Built once"): the step order,
    // back and close, the gate's reopen rule and every event of family H. NOT in scene storage, on
    // purpose -- "only the close, or leaving the app long enough for the screen to be destroyed,
    // clears the picks": a restored scene whose model is new restarts the Check-In at Today
    // (`checkInArrived`). Replaced by `beginNewAccount` like every account-scoped model.
    @State private var checkIn = CheckInModel(store: CheckInRepository(api: APIAccess.client),
                                              analytics: AppAnalytics.shared, places: CLPlaceReader())

    // ── date search (SHOWUP-184) ─────────────────────────────────────────────
    //
    // One owner for the queue, the like flow, the coach and their events -- `SearchModel`, Android's
    // SearchViewModel. It plays through the app's one player: the media step and Search are never on
    // screen together. Replaced by `beginNewAccount` like every account-scoped model.
    @State private var search = SearchModel(store: SearchRepository(api: APIAccess.client),
                                            analytics: AppAnalytics.shared, players: sharedMediaPlayer)
    /// An open like sheet and its message, so a process the system ended reopens them (`attachSearch`).
    @SceneStorage private var searchLikeStored: String
    /// The open picker's selection and send id (`ChangePickerDraft`), epoch-scoped like every key here. The
    /// pushed destination is not restored after the process dies; opening the same picker again finds this.
    @SceneStorage private var changeStored: String
    /// The open Date 06 sheet and its step (`DateEndDraft`), epoch-scoped like every key here.
    @SceneStorage private var dateEndStored: String
    /// The open Date 07 guard sheet and the request sent from it (`CancelDraft`), epoch-scoped like every key here.
    @SceneStorage private var cancelStored: String

    // ── the date (SHOWUP-193) ─────────────────────────────────────────────────
    //
    // The Date screen's owner and the match's read-only profile's (Android's DateViewModel and
    // DateProfileViewModel). Replaced by `beginNewAccount` like every account-scoped model.
    private let apiDateStore = DateRepository(api: APIAccess.client)
    /// The real server's, except while a States frame is open live (`DevDateDemo`, debug only).
    private var dateStore: any DateStoring {
        #if DEBUG
        if let devDate { return devDate }
        #endif
        return apiDateStore
    }
    // Date 11's calls (SHOWUP-215): the call-off request, its answer and Match again, and the requester's own F-to-I flag.
    private let apiCallOffStore = CallOffRepository(api: APIAccess.client)
    private var callOffStore: any CallOffStoring {
        #if DEBUG
        if let devDate { return devDate }
        #endif
        return apiCallOffStore
    }
    /// One Match again model per date: a rebuilt J / K shows the latest tap, and the CTA waits for the taps in flight.
    @State private var matchAgainModels = MatchAgainModels()
    /// Set from `Find your next date` on J, K and L until it has finished, so a second tap does nothing.
    @State private var leavingCallOff = false
    @State private var dateModel = DateModel(store: DateRepository(api: APIAccess.client), analytics: AppAnalytics.shared,
                                      changes: ChangeRepository(api: APIAccess.client),
                                      callOffs: CallOffRepository(api: APIAccess.client))
    @State private var dateProfileModel = DateProfileModel(store: DateRepository(api: APIAccess.client),
                                                           analytics: AppAnalytics.shared, players: sharedMediaPlayer)
    /// The read-only profile as it last was, drawn while it slides away.
    @State private var heldDateProfile: SearchUiState?
    // -- Match Mate's ice breakers (SHOWUP-201) --
    //
    // One model per account and date, replaced when the held date changes (Android keys a ViewModel on both). The deck
    // is kept on the phone in one slot; the clock counts foreground time only, so `scenePhase` is its input.
    @State private var matchMateModel: MatchMateModel?
    @State private var matchMateDateId: String?

    // ── the coordinate chat (SHOWUP-194) ──────────────────────────────────────
    //
    // One chat model per date, held for the session -- the thread, a typed draft and a selected chip survive
    // leaving the chat and coming back -- and the chat's destinations over the Date screen. Android's
    // ChatViewModel and its three routes.
    private let apiChatStore = ChatRepository(api: APIAccess.client)
    private var chatStore: any ChatStoring {
        #if DEBUG
        if let devDate { return devDate }
        #endif
        return apiChatStore
    }
    @State private var chatModel: ChatModel?
    // The time picker (SHOWUP-196, Date 05), over the Date screen or the chat: one model per showing,
    // made when a chip, a tile or Suggest another opens it. Android's route-scoped `ChangePickerViewModel`.
    private let apiChangeStore = ChangeRepository(api: APIAccess.client)
    private var changeStore: any ChangeStoring {
        #if DEBUG
        if let devDate { return devDate }
        #endif
        return apiChangeStore
    }
    @State private var changeModel: ChangePickerModel?
    @State private var chatDateId: String?
    /// The tutorial, the chat or G / H, pushed over the Date screen; empty when none is up.
    @State private var chatPath: [AppRoute] = []
    @State private var chatEvents = ChatHostEvents(analytics: AppAnalytics.shared)
    // ── I'm here (SHOWUP-211, Date 03) ─────────────────────────────────────────
    //
    // `useImHere`, the ONE state, per account and date (Android keys a ViewModel on both): the Date screen's footer and
    // the other person's card (N), the chat's I arrived chip and Date 06's problem routes all read and drive it. Every
    // date read goes through `bind` (the chat's own reads too, while it is up), the screen's clock through `tick`.
    @State private var imHereModel: ImHereModel?
    @State private var imHereDateId: String?
    /// The Date screen is on screen (between its appear and disappear): with a sheet or the scanner up, the 5 s re-read.
    @State private var dateScreenLive = false
    // ── end the date and report a problem (SHOWUP-197) ────────────────────────
    //
    // One model per account, beside I'm here's: it owns the open sheet, its step, the step a gated route is heading
    // for and the end in flight. A 409 reads the date again; Stay for now's flag holds the store, not the model.
    private let apiDateEndStore = DateEndRepository(api: APIAccess.client)
    private var dateEndStore: any DateEndStoring {
        #if DEBUG
        if let devDate { return devDate }
        #endif
        return apiDateEndStore
    }
    @State private var dateEnd = DateEndModel(store: DateEndRepository(api: APIAccess.client),
                                              analytics: AppAnalytics.shared)
    // ── cancel this date (SHOWUP-198) ─────────────────────────────────────────
    //
    // One model per account beside the end sheets': the guard sheet, the request sent from it and the cancel in flight.
    // A 409 reads the date again; the pickers open over the sheet and report back through it.
    private let apiCancelStore = CancelRepository(api: APIAccess.client)
    private var cancelStore: any CancelStoring {
        #if DEBUG
        if let devDate { return devDate }
        #endif
        return apiCancelStore
    }
    @State private var dateCancel = CancelModel(store: CancelRepository(api: APIAccess.client),
                                                analytics: AppAnalytics.shared)
    /// `landAfterEnd` runs once per ended date.
    @State private var landedOnce = LandedOnce()
    /// Where G or H was reached from, for its `screen_viewed` referrer.
    @State private var outcomeFrom: ProfileScreen = .dateScreen
    // ── what the other side sees (SHOWUP-217, Date 08) ────────────────────────
    //
    /// Where Date 08 was reached from, for its `screen_viewed` referrer: none on a launch, when nothing led there.
    @State private var partnerEndedFrom: ProfileScreen?
    /// The outcome screen (Dates 08, 09, 12) whose button led to the screen on display: Search's `referrer_screen_id`
    /// then, which is what measures that button. A route, not a `FlowScreen`, so `cameFrom` cannot say it. Any later
    /// navigation clears it.
    @State private var outcomeReferrer: ProfileScreen?
    /// Date 08 shows once per ended date: the chat's poll and the Date screen's read can both see one end.
    @State private var partnerEndedOnce = LandedOnce()
    /// The other person's name while the delete refusal is up (SHOWUP-219). Settings' Delete account sets it once it is built.
    @State private var dateStillOnWith: String?
    /// `Proceed to review` starts the review (flow 10's slot) once per date.
    @State private var reviewStarted = LandedOnce()
    /// The share sheet's sentence while it is up, and the calendar sheet's event.
    @State private var sharingText: String?
    @State private var calendarSheetEvent: CalendarEvent?
    @Environment(\.openURL) private var openURL
    /// A date is active: the Date screen is home, and Search, Likes and Instant are locked.
    private var dated: Bool { dateModel.state.date != nil && !dateModel.state.left }
    /// The date is read again every 15 s while the Date screen is up, and also under what it opens over itself -- the
    /// match's profile, the chat's tutorial, the time picker -- and in Settings. Not under the chat, which has its own
    /// poll, nor under an outcome (`pollsDateUnder`), nor in the background.
    private var dateIsWatched: Bool {
        guard isForeground(scenePhase) else { return false }
        return screen == .date ? pollsDateUnder(chatPath.last) : screen == .checkInSettings && chatPath.isEmpty && dated
    }
    /// Whether Embrace 2's confetti has started for this showing — so a scene restore onto the
    /// bridge does not replay it. Cleared by the push, never by the way out.
    @SceneStorage private var confettiPlayed: Bool

    @State private var location = LocationModel(positions: FlowPositionReporter(api: APIAccess.client),
                                                analytics: AppAnalytics.shared)
    /// Held rather than built in `onAppear`, for the reason `reachabilityHost` gives.
    private let locationHost = AppLocationHost()
    /// THE SEARCH LOCATION GATE (SHOWUP-188): its own rules, on Profile 12's reader, request and
    /// Settings link. Read at launch and on every return from the background, whatever is on screen,
    /// so the Search tab knows before it draws.
    @State private var locationGate = LocationGateModel(analytics: AppAnalytics.shared)
    /// The gate pushed over a Likes profile (D), as it last was -- drawn while it slides away lifted.
    @State private var heldGate: LocationState = .denied
    /// Which state 12 opens in — decided by the arrival matrix BEFORE the push.
    @SceneStorage private var locationStartRaw: String

    /// Where the user came from, for `referrer_screen_id`: "set by the navigation, never hard-coded
    /// per screen". Scene-scoped like the screen itself, so a restore keeps it.
    @SceneStorage private var cameFromRaw: String
    private var cameFrom: FlowScreen? { FlowScreen(rawValue: cameFromRaw) }

    @SceneStorage private var dobStored: String
    @SceneStorage private var hideAgeStored: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Becoming active again is the only moment a permission granted in Settings can be noticed.
    @Environment(\.scenePhase) private var scenePhase

    /// THE SHARED PERMISSION RECONCILER (epic SHOWUP-151). On launch and on every return from the
    /// background, for the life of the app -- not only while a permission screen is up: a
    /// permission turned off in Settings next week must still reach the server and the analytics.
    /// Built on the same readers the screens use; see PermissionReconciler.swift.
    /// The grid or the Likes list has settled under a profile that closed: the pop has finished, so a
    /// card waiting to fly out may go -- "t = 0 when the back transition has settled".
    @State private var listSettled = true
    /// The profile last opened from a list, kept after it closes so the popped screen slides away
    /// showing that profile -- not the empty queue under the grid (`openedProfile`).
    @State private var heldOpened: Opened?

    /// THE APP'S BACK STACK (AppRoute.swift) FOLLOWS THE SEARCH MODEL: the profile opened from the grid
    /// or the Likes list is pushed while the model holds it open, and popped when it closes -- one
    /// source of truth, so a profile can never be on screen that the model does not hold. The system's
    /// own back is hidden on it; its back pill and the edge swipe ask the model.
    private var navPath: Binding<[AppRoute]> {
        Binding(get: {
                    // The chat's destinations (SHOWUP-194), over the Date screen.
                    if !chatPath.isEmpty { return chatPath }
                    // The match's read-only profile (SHOWUP-193), over the Date screen.
                    if dateProfileModel.state != nil { return [.dateProfile] }
                    guard search.state.opened != nil else { return [] }
                    // D (SHOWUP-188): the location gate pushed over that profile, and only over it.
                    return locationGate.ui.overProfile ? [.searchProfile, .locationGate] : [.searchProfile]
                },
                set: { path in
                    // A swipe back off a chat destination: the chat closes, G or H moves on to Search.
                    if !chatPath.isEmpty {
                        if path.count < chatPath.count {
                            // Date 08 has no way out but Proceed to review (R6): the pop is refused, the path stays.
                            guard canGoBack(from: chatPath.last) else { return }
                            // Back off the picker is Cancel (fires `change_picker_dismissed`); the model refuses
                            // it while a send is in flight, and the path then stays as it is.
                            if case .changePicker? = chatPath.last { changeModel?.cancel(); return }
                            leaveChatRoute()
                        }
                        return
                    }
                    if path.isEmpty, dateProfileModel.state != nil {
                        dateProfileModel.close()
                    } else if path.isEmpty {
                        search.backFromProfile()
                    } else if path == [.searchProfile], locationGate.ui.overProfile {
                        locationGate.backToProfile()
                    }
                })
    }

    /// THE LIKES BADGE: open received likes, the one number the Likes tab and the Search likes chip
    /// both show (SHOWUP-187 rule 10) -- on the gate's and Settings' bars too, refreshed on every
    /// foreground of a tab screen, not only by a Search visit.
    private var likesOpen: Int { search.state.likesBadge }

    /// The Search tab: Search with a committed Check-In, the gate without one (story 01).
    private var searchTab: FlowScreen {
        checkIn.state.server?.active == true ? .checkInSearch : .checkInGate
    }

    @State private var permissions = PermissionReconciler(
        snapshot: ReaderPermissionSnapshot(notifications: UNNotificationAccess(),
                                           location: CLLocationAccess(),
                                           media: AVMediaAccess()),
        ledger: UserDefaultsPermissionLedger(),
        push: PushRegistrationSync(),
        server: APIPermissionStatusSync(),
        analytics: AppAnalytics.shared)
    /// The scene has been in the background since it was last active: the next return is a trip
    /// outside the app. A return from `.inactive` alone is a system alert -- our own permission
    /// sheet among them -- and is absorbed, never reported.
    @State private var leftForBackground = false
    /// The same fact for Search, kept apart: the handler above resets its flag, and the order in
    /// which two `onChange` closures on one value run is not something to rely on.
    @State private var searchLeftForBackground = false

    /// Onto the Date screen from wherever the user is, a Search profile over it closed first.
    private func toDate() {
        search.closeProfileForElsewhere()
        go(to: .date)
    }

    /// A date made from the OTHER side -- their Confirm on this user's like -- while the app was away:
    /// found on the foreground of a Check-In or Search screen, never Settings, which the user chose.
    private func checkForDate() {
        let store = dateStore
        Task {
            guard let found = activeDate(await store.active(zone: TimeZone.current.identifier)) else { return }
            guard screen.isCheckIn, screen != .checkInSettings else { return }
            dateModel.seed(found)
            toDate()
        }
    }

    /// Every navigation goes through here so the transition direction is always set before the
    /// state change that triggers it.
    private func go(to next: FlowScreen) {
        cameFromRaw = screen.rawValue
        outcomeReferrer = nil
        forward = next > screen
        if reduceMotion {
            screenRaw = next.rawValue
        } else {
            withAnimation(.easeInOut(duration: Motion.screen)) { screenRaw = next.rawValue }
        }
    }

    private var transition: AnyTransition {
        if reduceMotion { return .identity }
        let dx: CGFloat = forward ? 64 : -64
        return .asymmetric(
            insertion: .modifier(active: SlideFade(x: dx, opacity: 0),
                                 identity: SlideFade(x: 0, opacity: 1)),
            removal: .modifier(active: SlideFade(x: -dx, opacity: 0),
                               identity: SlideFade(x: 0, opacity: 1))
        )
    }

    /// SHOWUP-158, as its own property.
    ///
    /// Every closure is one call on the model, which owns the state and the requests. It was eight
    /// inline closures rewriting a scene-storage string until `/me/prompts` existed.
    private var promptsScreen: some View {
        ProfilePromptsView(
            state: prompts.state,
            onBack: { go(to: .profilePhotos) },
            onOpenTopics: { prompts.openTopics() },
            // THE SAME FUNCTION TWICE, and that is the point: a suggestion card and a row of
            // the browse sheet are the same act now. Registry 1.4.5 retired the property that
            // told them apart.
            onWriteTopic: { prompts.chooseTopic($0) },
            onPickTopic: { prompts.chooseTopic($0) },
            onEditPrompt: { prompts.editPrompt($0) },
            onDraftChange: { prompts.draftChanged($0) },
            onHideExample: { prompts.hideExample() },
            onSave: { prompts.save() },
            onDismissSheet: { prompts.dismissSheet($0) },
            // The model decides and records; the host only routes. Continue is never disabled, so
            // the refused press is a real press with a real event behind it rather than a button
            // that did nothing.
            // Into the media step, which is where "The real you" actually ends.
            onContinue: { if prompts.continuePressed() { go(to: .profileMedia) } },
            // The SAME call on the refused press, which is what makes the two mutually exclusive:
            // the screen picks a branch, the model re-checks and records whichever one it was.
            onRefused: { _ = prompts.continuePressed() })
            // Reads what the account already holds, and reports the arrival. Both are idempotent —
            // the model keeps the answer and holds the step's start time — and arriving from
            // photos and arriving from a resume both land here.
            .onAppear {
                let stored = $promptsStored
                prompts.attach(stored: stored.wrappedValue) { stored.wrappedValue = $0 }
                prompts.arrived(referrer: .photos)
                prompts.load()
            }
    }

    /// SHOWUP-161, as its own property, for the same reason the prompts screen is one.
    private var mediaScreen: some View {
        // ARRIVAL IS KEYED TO THE STEP, NOT TO THE SURFACE. The `.task` used to sit on the media
        // view inside the `else`, so it re-ran every time a take ended -- the view disappeared
        // while the viewfinder was up and reappeared on the way back. That fired a second
        // `screen_viewed`, a second PAIR of `profile_step_viewed`, and reset the step's start time.
        // On the Group it belongs to the position in the flow, which is what `arrived` means.
        Group { mediaSurface }
            .task { await media.arrived() }
            // RE-READ BOTH STATUSES ON EVERY FOREGROUND. "Returning from Settings with access
            // granted lands on the working card, never on the blocked row."
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { media.refreshAccess() }
                // AND STOP PLAYING WHEN THE APP GOES AWAY.
                //
                // iOS suspends the audio on its own here, because this app declares no
                // background-audio capability -- but the MODEL would not know: its ticker would
                // keep polling a playhead that has stopped moving and the card would show a frozen
                // `0:03 / 0:14` until the clock ran out. Stopping is the honest state, and it
                // matches what the Android side has to do for real, where nothing suspends it.
                if phase != .active { media.stopPlayback() }
            }
    }

    /// Where media's Continue and Skip both land.
    ///
    /// THE STATUS IS READ BEFORE THE SCREEN IS PUSHED, NEVER AFTER IT MOUNTS. The skip case is
    /// decided here, so the user never sees the ask mount and navigate away — no toast, no
    /// confirmation, no flash.
    ///
    /// 09 IS STILL SKIPPED ON A DETERMINED STATUS, AND 10 NEVER IS.
    ///
    /// SHOWUP-163 leaves the guard alone — "unchanged on 09: the Android <= 12 / already-determined
    /// skip guard" — so a user whose permission is already settled goes straight past the explainer
    /// to Stay reachable, which is the screen that can actually act on it.
    private func afterMedia() async -> FlowScreen {
        let status = await notificationAccess.read()
        guard shouldShowAsk(status) else {
            // NO REGISTRATION HERE ANY MORE. Stay reachable is the next screen either way and it
            // registers on Save — see NotificationsModel, where `skipped` used to be.
            return .profileReachability
        }
        return .profileNotifications
    }

    @ViewBuilder private var notificationsScreen: some View {
        ProfileNotificationsView(
            onEnable: {
                // The CTA only navigates now. False on a second press, and nothing is reported
                // for either — see NotificationsModel.continuePressed.
                if notifications.continuePressed() {
                    details.record(.notifications)
                    go(to: .profileReachability)
                }
            },
            busy: notifications.sheetUp
        )
        // `screen_viewed` only. SHOWUP-163 moved `permission_prompted` and the two OS-dialog
        // events to Stay reachable, which is where the dialog is raised now.
        .onAppear { notifications.arrived() }
        // NO FOREGROUND RE-READ AND NO SELF-ADVANCE ANY MORE. Both existed because this screen's
        // only button raised a dialog the OS shows once per install, so a status that became
        // determined while it was mounted left a dead CTA. It raises nothing now.
    }

    /// Stay reachable (SHOWUP-163).
    ///
    /// THE HOST DOES THE TWO THINGS ONLY AN APP CAN: raise the dialog and leave for Settings.
    /// Everything else is in the model, which is what lets every rule on this screen be tested
    /// with no device.
    @ViewBuilder private var reachabilityScreen: some View {
        ProfileReachabilityView(
            state: reachability.state,
            onPushChange: { on in Task { await reachability.pushChanged(on) } },
            onInterestToggle: { reachability.interestToggled($0) },
            onKeepActive: { Task { await reachability.keepActive() } },
            onOpenSettings: { reachability.openSettings() },
            // THE SAME DESTINATION AS `onSave`, because on state D this IS the save finishing —
            // see ReachabilityModel.confirmDeactivation. On state C the closure is never reached.
            onConfirmDeactivate: {
                Task {
                    var advanced = false
                    await reachability.confirmDeactivation { advanced = true }
                    if advanced { await leaveReachability() }
                }
            },
            onPrivacy: {
                reachability.privacyTapped()
                // REPORTS AND GOES NOWHERE, which is what the welcome flow's three legal links
                // already do: `SignUpFlow.onOpenLegal` defaults to a no-op and this host supplies
                // none, because the documents are not hosted yet. Where they live is one ticket
                // for all seven links, not a decision to take on this screen.
            },
            onSave: {
                // Into Location (12), through its arrival matrix (SHOWUP-165).
                Task {
                    var advanced = false
                    await reachability.savePressed { advanced = true }
                    if advanced { await leaveReachability() }
                }
            }
        )
        .onAppear {
            reachability.attach(reachabilityHost)
            Task { await reachability.arrived() }
        }
        // The status is re-read on every foreground, so returning from Settings with notifications
        // allowed shows the toggle on. NOTHING AUTO-ADVANCES: the user taps Save preferences
        // again, and no dialog is raised.
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task { await reachability.foregrounded() }
        }
    }

    @ViewBuilder private var mediaSurface: some View {
        if let take = media.state.take {
            MediaCaptureView(
                take: take,
                camera: media.cameraSession,
                onCancel: { Task { await media.cancelTake() } },
                onStop: { Task { await media.stopPressed() } },
                onPlay: { media.playPressed() },
                onRetake: { Task { await media.retakeFromReview() } },
                onAccept: { media.acceptTake() },
                playback: media.state.playback,
                player: sharedMediaPlayer.surface
            )
            // The camera only runs while a take is on screen. Leaving it running behind the media
            // screen would hold the hardware, warm the phone and light the OS recording indicator
            // for a user who is reading a list of prompts.
            .onAppear { if take.kind == .video { media.cameraSession?.startIfNeeded() } }
            .onDisappear { media.cameraSession?.stop() }
        } else {
            ProfileMediaView(
                state: media.state,
                onBack: { go(to: .profilePrompts) },
                onOpenPrompts: { media.openPrompts($0, entryPoint: $1) },
                onPickPrompt: { media.pickPrompt($0) },
                onCommitPrompt: {
                    // The model records the selection and answers with what still has to be
                    // requested. Asking happens HERE, on the commit CTA -- not on entry, and not on
                    // `See the prompts`.
                    Task {
                        guard let sheet = media.state.sheet,
                              let promptId = sheet.selectedId else { return }
                        let missing = await media.commitPrompt()
                        if !missing.isEmpty {
                            await media.requestAndBegin(sheet.kind, promptId: promptId,
                                                        capabilities: missing)
                        }
                    }
                },
                onDismissSheet: { media.dismissPrompts($0) },
                // WIRED TO THE CARD'S OWN FUNCTION. This was `playPressed`, which guards on
                // `state.take` and so returned immediately on this screen -- the play control the
                // design draws on every filled card did nothing at all.
                onPlay: { media.cardPlayPressed($0) },
                onRetake: { media.retakeFromCard($0) },
                onDelete: { media.delete($0) },
                onRetryUpload: { media.retryUpload($0) },
                onPermissionAction: { capability, status in
                    if status == .canAsk {
                        // Android only — iOS shows each alert once. Kept so the two platforms share
                        // one state machine; see MediaAccess.swift.
                        Task { _ = await AVMediaAccess().request(capability); media.refreshAccess() }
                    } else {
                        // Permanently denied. Neither platform deep-links to a single permission
                        // row, so this opens our app's own page and the copy names the row to look
                        // for.
                        openAppSettings()
                    }
                },
                platformLabel: { media.platformLabel($0) },
                // Sound does not follow the user off the screen.
                onSkip: {
                    media.stopPlayback(); media.skipPressed()
                    // Past media, whichever way: the saved flow position.
                    details.record(.media_video)
                    Task { go(to: await afterMedia()) }
                },
                onContinue: {
                    media.stopPlayback(); media.continuePressed()
                    details.record(.media_video)
                    Task { go(to: await afterMedia()) }
                }
            )
        }
    }

    // MARK: Location, Embrace 2 and "Share some details" (SHOWUP-165 to SHOWUP-173)

    /// Out of Stay reachable: record the position, then into location through its matrix.
    private func leaveReachability() async {
        details.record(.reachability)
        await enterLocation()
    }

    /// Into location: Location Services off -> C, not determined -> A, granted -> skipped silently
    /// to Embrace 2, denied or restricted -> B.
    private func enterLocation() async {
        switch await location.decideArrival() {
        case .skip:
            pushEmbraceDetails()
        case .show(let state):
            locationStartRaw = state.rawValue
            go(to: .profileLocation)
        }
    }

    /// Past location, by any of its exits: grant, `Not now`, or a grant noticed on return.
    private func leaveLocation() {
        location.left()
        pushEmbraceDetails()
    }

    /// A PUSH of Embrace 2 — the only thing that may play its confetti. Clearing the flag here,
    /// and not on the way out, means a pop's exit transition can never start a rain.
    private func pushEmbraceDetails() {
        confettiPlayed = false
        go(to: .profileEmbraceDetails)
    }

    /// A sign-up or log-in just completed, possibly as a different account: nothing the profile
    /// screens hold may carry over.
    ///
    /// Until 13 October 2026 the models below were built once per scene and read the account
    /// once, so "Start over" or the developer menu's Startup followed by a NEW account showed the
    /// previous account's answers, photos and prompts on its first visit to each screen — and
    /// Continue saved them into the new account. Each account-scoped model is replaced with a fresh
    /// one, and the drafts and copies kept in scene storage are cleared. The Android twin keys its
    /// view models on an account generation for the same reason. The sign-in model stays: it is
    /// the session that just began.
    private func beginNewAccount() {
        #if DEBUG
        devPreview = false
        devDate = nil
        #endif
        // THE OLD MODELS LET GO OF SCENE STORAGE FIRST. A read still in flight on one of them ends
        // in a write through its `persist`, which would put the previous account's draft back into
        // the storage cleared below -- and the new model's first `attach` would restore it. `attach`
        // always rebinds `persist`, so binding it to nothing is enough.
        prompts.attach(stored: "") { _ in }
        details.attach(stored: "") { _ in }
        picks.attach(stored: "") { _ in }
        basics = BasicsModel(repo: BasicsRepository(api: APIAccess.client), analytics: AppAnalytics.shared)
        photos = PhotosModel(repo: PhotosRepository(api: APIAccess.client), access: SystemPhotoAccess(),
                             analytics: AppAnalytics.shared)
        prompts = PromptsModel(repo: PromptsRepository(api: APIAccess.client), analytics: AppAnalytics.shared)
        notifications = NotificationsModel(analytics: AppAnalytics.shared)
        reachability = ReachabilityModel(consent: NoConsentBackend(), analytics: AppAnalytics.shared)
        media = MediaModel(repo: MediaRepository(api: APIAccess.client), access: AVMediaAccess(),
                           capture: AVMediaCaptureFactory(), player: sharedMediaPlayer,
                           analytics: AppAnalytics.shared)
        details = DetailsModel(store: ProfileDetailsRepository(api: APIAccess.client),
                               positions: FlowPositionReporter(api: APIAccess.client),
                               analytics: AppAnalytics.shared)
        picks = PickModel(store: ProfileDetailsRepository(api: APIAccess.client),
                          positions: FlowPositionReporter(api: APIAccess.client),
                          analytics: AppAnalytics.shared)
        location = LocationModel(positions: FlowPositionReporter(api: APIAccess.client),
                                 analytics: AppAnalytics.shared)
        locationGate = LocationGateModel(analytics: AppAnalytics.shared)
        locationGate.attach(locationHost)
        Task { await locationGate.refresh() }
        checkIn = CheckInModel(store: CheckInRepository(api: APIAccess.client), analytics: AppAnalytics.shared,
                               places: CLPlaceReader())
        search = SearchModel(store: SearchRepository(api: APIAccess.client), analytics: AppAnalytics.shared,
                             players: sharedMediaPlayer)
        dateModel = DateModel(store: DateRepository(api: APIAccess.client), analytics: AppAnalytics.shared,
                                      changes: ChangeRepository(api: APIAccess.client))
        dateProfileModel = DateProfileModel(store: DateRepository(api: APIAccess.client),
                                            analytics: AppAnalytics.shared, players: sharedMediaPlayer)
        // I'm here is per account and date: the next date read makes the new account's.
        dropImHere()
        // The kept ice-breaker deck is per person: it does not outlive the account (SHOWUP-201, R3).
        matchMateModel?.dateGone()
        matchMateModel = nil
        matchMateDateId = nil
        UserDefaultsDeckLedger().clear()
        // The old model lets go of scene storage first, as the others do, then the new one starts clean.
        dateEnd.attach(stored: "") { _ in }
        dateEnd = DateEndModel(store: dateEndStore, analytics: AppAnalytics.shared)
        dateEndStored = ""
        dateCancel.attach(stored: "") { _ in }
        dateCancel = CancelModel(store: cancelStore, analytics: AppAnalytics.shared)
        cancelStored = ""
        landedOnce = LandedOnce()
        partnerEndedOnce = LandedOnce()
        reviewStarted = LandedOnce()
        partnerEndedFrom = nil
        chatModel = nil
        chatDateId = nil
        chatPath = []
        firstName = ""
        email = ""
        marketingConsent = false
        promptsStored = ""
        detailsStored = ""
        picksStored = ""
        confettiPlayed = false
        dobStored = ""
        hideAgeStored = false
        searchLikeStored = ""
    }

    /// Binds the Search model to scene storage -- idempotent, so every arrival can call it.
    private func attachSearch() {
        let stored = $searchLikeStored
        search.attach(stored: stored.wrappedValue) { stored.wrappedValue = $0 }
    }

    /// Binds the details model to scene storage — idempotent, so every step can call it.
    private func attachDetails() {
        let stored = $detailsStored
        details.attach(stored: stored.wrappedValue) { stored.wrappedValue = $0 }
    }

    /// The same for Interests, Life and Future.
    private func attachPicks() {
        let stored = $picksStored
        picks.attach(stored: stored.wrappedValue) { stored.wrappedValue = $0 }
    }

    /// The §11 screen a flow position is, for `referrer_screen_id`. Nil where none is registered.
    private func profileScreen(of flow: FlowScreen?) -> ProfileScreen? {
        switch flow {
        case .profileName: return .name
        case .profileEmail: return .email
        case .profileVerifyEmail: return .emailVerification
        case .profileDob: return .dob
        case .profileEmbrace: return .embraceBuild
        case .profilePhotos: return .photos
        case .profilePrompts: return .prompts
        case .profileMedia: return .media
        case .profileNotifications: return .notifications
        case .profileReachability: return .reachability
        case .profileLocation: return .location
        case .profileEmbraceDetails: return .embraceDetails
        case .profileHeight: return .height
        case .profileGender: return .gender
        case .profileOrientation: return .orientation
        case .profileDatingLanguage: return .datingLanguage
        case .profileEducation: return .education
        case .profileReligion: return .religion
        case .profilePolitics: return .politics
        case .profileInterests: return .interests
        case .profileLifeNow: return .lifeNow
        case .profileLifeAhead: return .lifeAhead
        case .checkInGate: return .checkinSearchUnavailable
        case .checkInIntro: return .checkinIntro
        case .checkInToday: return .checkinToday
        case .checkInTomorrow: return .checkinTomorrow
        case .checkInMotivation: return .checkinMotivation
        case .checkInVibe: return .checkinVibe
        case .checkInFilters: return .checkinFilters
        case .checkInUplift: return .checkinUplift
        // The Search tab's layout: the grid is `search_grid`, the queue `search_profile`.
        case .checkInSearch: return search.state.layout == .grid ? .searchGrid : .searchProfile
        case .searchFilters: return .checkinFilters
        case .likesReceived: return .likesReceived
        case .date: return .dateScreen
        default: return nil
        }
    }

    @ViewBuilder private var locationScreen: some View {
        ProfileLocationView(
            state: location.ui.state,
            requesting: location.ui.requesting,
            onAllow: { Task { await location.allowPressed { leaveLocation() } } },
            onOpenSettings: { location.openSettingsPressed() },
            onNotNow: { location.notNowPressed { leaveLocation() } }
        )
        .onAppear {
            location.attach(locationHost)
            // The stored start is only the first frame; `arrived` reads the status again — a scene
            // restored after the system ended the app comes back already active, so the phase
            // change below would never fire for a grant made in Settings meanwhile.
            let start = LocationState(rawValue: locationStartRaw) ?? .ask
            let referrer = profileScreen(of: cameFrom)
            Task { await location.arrived(initial: start, referrer: referrer) { leaveLocation() } }
        }
        // RE-READ ON EVERY FOREGROUND: Location Services turned on in C shows A; a grant in Settings
        // from B or C advances silently. Nothing while our own dialog is up.
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task { await location.foregrounded { leaveLocation() } }
        }
    }

    @ViewBuilder private var embraceDetailsScreen: some View {
        // A back-pop from height is not a push: no `embrace_bridge_viewed`, no confetti replay.
        let pop = cameFrom == .profileHeight
        ProfileEmbraceDetailsView(
            firstName: firstName,
            onContinue: { details.embraceContinue { go(to: .profileHeight) } },
            playConfetti: !pop,
            confettiPlayed: $confettiPlayed
        )
        .onAppear {
            // Attached here too: the bridge's "announced" flag is restored from the same storage.
            attachDetails()
            details.embraceArrived(referrer: profileScreen(of: cameFrom), pop: pop)
        }
    }

    @ViewBuilder private var heightScreen: some View {
        ProfileHeightView(
            state: details.state,
            onHeightChange: { details.heightChanged($0) },
            onToggleVisibility: { details.visibilityToggled(.height) },
            onContinue: { Task { await details.continuePressed(.height) { go(to: .profileGender) } } },
            onSkip: { details.skipPressed(.height) { go(to: .profileGender) } },
            onBack: { details.backPressed(.height) { go(to: .profileEmbraceDetails) } }
        )
        .onAppear {
            attachDetails()
            details.arrived(.height, referrer: profileScreen(of: cameFrom))
        }
    }

    @ViewBuilder private var datingLanguageScreen: some View {
        ProfileDatingLanguageView(
            state: details.state,
            onTap: { details.languageTapped($0) },
            onToggleVisibility: { details.visibilityToggled(.datingLanguage) },
            onContinue: {
                Task { await details.continuePressed(.datingLanguage) { go(to: .profileEducation) } }
            },
            onSkip: { details.skipPressed(.datingLanguage) { go(to: .profileEducation) } },
            onBack: { details.backPressed(.datingLanguage) { go(to: .profileOrientation) } }
        )
        .onAppear {
            attachDetails()
            details.arrived(.datingLanguage, referrer: profileScreen(of: cameFrom))
        }
    }

    /// One single-select step: five share it, because they share every rule.
    private func choiceScreen(_ step: DetailStep, next: FlowScreen, previous: FlowScreen) -> some View {
        ProfileChoiceView(
            step: step,
            state: details.state,
            onTap: { details.optionTapped(step, $0) },
            onToggleVisibility: { details.visibilityToggled(step) },
            onContinue: { Task { await details.continuePressed(step) { go(to: next) } } },
            onSkip: { details.skipPressed(step) { go(to: next) } },
            onBack: { details.backPressed(step) { go(to: previous) } }
        )
        .onAppear {
            attachDetails()
            details.arrived(step, referrer: profileScreen(of: cameFrom))
        }
    }

    @ViewBuilder private var interestsScreen: some View {
        ProfileInterestsView(
            state: picks.state,
            onLifestyle: { picks.lifestyleTapped($0, $1) },
            onInterest: { picks.interestTapped($0) },
            onShowMore: { picks.showMoreTapped($0) },
            onContinue: { Task { await picks.continuePressed(.interests) { go(to: .profileLifeNow) } } },
            onSkip: { picks.skipPressed(.interests) { go(to: .profileLifeNow) } },
            onBack: { picks.backPressed(.interests) { go(to: .profilePolitics) } }
        )
        .onAppear {
            attachPicks()
            picks.arrived(.interests, referrer: profileScreen(of: cameFrom))
        }
    }

    /// Life or Future: the same column with its own step (Profile 23 consumes Profile 22's).
    /// `exit` is where Continue and Skip both go -- for Future, the end of profile creation.
    private func lifeScreen(_ step: PickStep, previous: FlowScreen, exit: @escaping () -> Void) -> some View {
        LifeView(
            step: step,
            state: picks.state,
            onTap: { picks.pillTapped(step, $0, $1) },
            onContinue: { Task { await picks.continuePressed(step) { exit() } } },
            onSkip: { picks.skipPressed(step) { exit() } },
            onBack: { picks.backPressed(step) { go(to: previous) } }
        )
        .onAppear {
            attachPicks()
            picks.arrived(step, referrer: profileScreen(of: cameFrom))
        }
    }


    // MARK: - the 48hrs Check-In (SHOWUP-178 to SHOWUP-183)

    /// A Check-In step is on screen. IF ITS OWNER DID NOT SURVIVE -- a scene restored onto a step
    /// with a new model -- the Check-In restarts at Today, empty, and Motivation, Vibe and Filters
    /// pre-fill from the server again (story 02: only the close "or leaving the app long enough for
    /// the screen to be destroyed" clears the picks). The intro holds nothing and is simply shown.
    private func checkInArrived(_ step: CheckInStep) {
        if step != .intro && !checkIn.flowAlive {
            checkIn.beginFlow()
            if step != .today {
                // Not a navigation the user made: no referrer, as on a launch.
                cameFromRaw = ""
                screenRaw = FlowScreen.checkInToday.rawValue
                return
            }
        }
        checkIn.arrived(step, screen: step.screen, referrer: profileScreen(of: cameFrom))
    }

    /// Every step's close: the flow is discarded and the gate shown.
    private func closeCheckIn(_ step: CheckInStep) {
        checkIn.closePressed(step) { go(to: .checkInGate) }
    }

    /// `filters_active` for Search's `search_viewed`, with `meet_gender` judged against the viewer's
    /// Check-In 05 gender pre-fill -- `checkinGenderDefault` on their current profile (27 Oct 2026).
    /// When the profile cannot be read, `meet_gender` is left out rather than guessed. The demo's
    /// viewer is a straight man, as its saved filters (women) are. Static, so the model can run it
    /// beside its own read without holding the view.
    private static func searchFiltersActive(_ filters: CheckInFilters?, demo: Bool) async -> [String] {
        guard let filters else { return [] }
        if demo { return filtersActive(filters, defaultGenders: checkinGenderDefault("man", "straight")) }
        let profile = await ProfileDetailsRepository(api: APIAccess.client).load()
        return filtersActive(filters, defaultGenders: profile.map { checkinGenderDefault($0.gender, $0.orientation) })
    }

    /// A TabBar tap while `active` shows: `tab_switched` for any other tab -- the nav act alone.
    private func tabTapped(active: AppTab, tapped: AppTab) {
        if let event = NavAnalytics.tabSwitched(active: active, tapped: tapped) {
            AppAnalytics.shared.report(event)
        }
    }

    /// The gate's CTA, Search tab or Instant tab: the intro until it has been passed, Today after.
    private func reopenCheckIn(_ target: CheckInAnalytics.GateTarget) {
        checkIn.gateTapped(target) { go(to: $0.flowScreen) }
    }

    /// Date 01 (SHOWUP-193): the screen both people live on from the match until the date ends.
    private var dateScreen: some View {
        // A container, so the screen's reads, clock and sheets keep running under the location gate (G), which
        // replaces only what is drawn. A ZStack rather than a bare `if`: modifiers on a conditional would fire
        // again each time the branch swapped.
        //
        // The modifiers are applied in the order they were always written, split into groups only so the type checker can
        // take one group at a time: one chain of all of them was more than it could check in reasonable time.
        let visited = dateScreenVisits(ZStack { dateOrGate })
        let ended = dateScreenEndFollows(visited)
        let cancelRouted = dateScreenCancelRoutes(ended)
        let gateRouted = dateScreenImHereRoutes(cancelRouted)
        let endRouted = dateScreenEndRoutes(gateRouted)
        return dateScreenClockAndSheets(endRouted)
    }

    /// The Date screen's visits: the arrival, Date 10's questions, and the 15 s re-read while it is up.
    private func dateScreenVisits(_ base: some View) -> some View {
        base
        // One visit per arrival: launch, a match, or back from Settings or the profile.
        .onAppear { dateModel.arrived(referrer: profileScreen(of: cameFrom)) }
        // THE QUESTIONS: asked for whenever the Date screen comes up, so a failed list retries on the next visit.
        .onAppear { loadMatchMate() }
        .onChange(of: dateModel.state.date?.id) { _, _ in loadMatchMate() }
        // I'm here's 5 s re-read runs while this screen is up. The date's own 15 s read is the host's (`dateIsWatched`):
        // it also runs under what this screen opens.
        .onAppear { dateScreenLive = true }
        .onDisappear { dateScreenLive = false }
    }

    /// The Date screen's end as it is read, and the end and guard sheets following every read and the clock.
    private func dateScreenEndFollows(_ base: some View) -> some View {
        base
        .onChange(of: dateModel.state.ended, initial: true) { _, ended in
            // `initial: true`: this view is new each time the flow returns to the Date screen (`.id(screen.rawValue)`), and a
            // Settings read may have stored the end meanwhile -- nobody was listening, so it is routed on appear. A second
            // call for the same end is harmless: `partnerEndedOnce` / `landedOnce` guard Date 08 and the landing, and G / H
            // only re-set the path they already hold.
            // `from` is read from the stack (`endFoundFrom`): the chat when it is over this screen -- this read also runs
            // on a return to the foreground under it, racing the chat's own -- nil when this screen was on top. Nil, G
            // and H read it as the Date screen, and whether Date 08's read was the launch's is decided from the held
            // date (`partnerEndedReferrer`), not from `cameFrom`, which a launch never sets.
            if let ended { routeEnded(ended, from: endFoundFrom(chatPath)) }
        }
        // THE END SHEETS follow every read and the 1 s tick: pastMeet and the chat's lock are re-evaluated there.
        .onChange(of: shownDate.date, initial: true) { _, _ in bindDateEnd() }
        .onChange(of: shownDate.now) { _, _ in bindDateEnd() }
        // THE GUARD SHEET follows the same reads and clock; a check-in closes it.
        .onChange(of: shownDate.date, initial: true) { _, _ in bindDateCancel() }
        .onChange(of: shownDate.now) { _, _ in bindDateCancel() }
    }

    /// Date 07's sheet asking for the picker, the chat, or the canceller's landing.
    private func dateScreenCancelRoutes(_ base: some View) -> some View {
        base
        // The tile: Date 05's time picker over the sheet, entry `cancel_sheet`. Only the picker's own open fires.
        .onChange(of: dateCancel.ui.openPicker) { _, asked in
            guard asked else { return }
            dateCancel.consumePicker()
            openChangePicker(.changePicker(entry: .cancelSheet, answers: nil))
        }
        // Message {name}: the sheet is closed, nothing is cancelled, the chat opens.
        .onChange(of: dateCancel.ui.openChat) { _, asked in
            if asked {
                dateCancel.consumeOpenChat()
                openChat()
            }
        }
        // The server confirmed: the canceller goes to F, with Search, Likes and Instant open (`Find your next date`).
        .onChange(of: dateCancel.ui.landed) { _, outcome in
            if let outcome {
                dateCancel.consumeLanded()
                routeEnded(outcome, from: .dateScreen)
            }
        }
    }

    /// K's `I'm here` (SHOWUP-213 R4): the Report sheet has closed itself; start Date 03's I'm here with entry `report`.
    /// Nothing resumes afterwards -- the person picks again, as the reference's `onClose(); onImHere()`. Run when the ask
    /// is set and when the date's model is made, so an ask made before the model exists waits instead of being lost.
    private func dateScreenImHereRoutes(_ base: some View) -> some View {
        base
        .onChange(of: dateEnd.ui.openImHere) { _, _ in startImHereFromReport() }
        .onChange(of: imHereDateId) { _, _ in startImHereFromReport() }
    }

    /// Date 06's sheet asking for the chat, or the ender's landing.
    private func dateScreenEndRoutes(_ base: some View) -> some View {
        base
        .onChange(of: dateEnd.ui.openChat) { _, asked in
            if asked {
                dateEnd.consumeOpenChat()
                openChat()
            }
        }
        .onChange(of: dateEnd.ui.landed) { _, outcome in
            if let outcome {
                dateEnd.consumeLanded()
                landAfterEnd(outcome)
            }
        }
    }

    /// The Date screen's clock, the date going away, and the share and calendar sheets.
    private func dateScreenClockAndSheets(_ base: some View) -> some View {
        base
        // THE CLOCK, while the screen is up: A becomes B at meet − 1:30 in place, and C's `now` becomes
        // the time it was sent.
        .task {
            while !Task.isCancelled {
                dateModel.tick()
                // I'm here's bar follows the same clock: B becomes A at meet − 10, A becomes C after meet + 30.
                imHereModel?.tick()
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
        // THE DATE WENT AWAY (ended or cancelled elsewhere, and already seen): the normal resume, the Check-In read again
        // first. An end not yet seen is `ended` above, which routes it (Date 08 for the match of a Date 06 end).
        .onChange(of: dateModel.state.left) { _, left in
            guard left else { return }
            dateProfileModel.close()
            checkIn.refresh()
            go(to: searchTab)
        }
        .sheet(isPresented: Binding(get: { sharingText != nil }, set: { if !$0 { sharingText = nil } })) {
            ShareSheet(text: sharingText ?? "")
        }
        .sheet(isPresented: Binding(get: { calendarSheetEvent != nil }, set: { if !$0 { calendarSheetEvent = nil } })) {
            if let event = calendarSheetEvent {
                CalendarSheet(event: event, onDone: { calendarSheetEvent = nil })
            }
        }
    }

    /// Your own I'm here is the one state's word or the server's, merged forward (`imHereView`): the footer swaps the
    /// moment it is stored, and a read that has not caught up cannot bring the bar back. An I'm here never opens the chat
    /// (R4): it opens at meet − 1:30 and only then.
    private var shownDate: DateUi {
        var shown = dateModel.state
        if let ui = imHereModel?.ui { shown.date = shown.date.map { imHereView($0, ui) } }
        return shown
    }

    // ── I'm here (SHOWUP-211) ─────────────────────────────────────────────────────────────

    /// The one state for the held date. Built here so a debug frame's demo server (and its in-memory Q slot) stands in:
    /// a frame never writes the phone's real `su.imhere.q.<dateId>` slot.
    private func makeImHere() -> ImHereModel {
        #if DEBUG
        if let devDate {
            let ledger = InMemoryBothHereLedger()
            if bothHereSeenFrames.contains(devDate.frame) { ledger.markSeen(DevDateDemo.demoDateId) }
            return ImHereModel(store: devDate, reader: devDate, ledger: ledger,
                               analytics: AppAnalytics.shared, reread: { dateModel.foreground() })
        }
        #endif
        return ImHereModel(store: ImHereRepository(api: APIAccess.client), reader: CLLocationFixReader(),
                           ledger: UserDefaultsBothHereLedger(), analytics: AppAnalytics.shared,
                           reread: { dateModel.foreground() })
    }

    /// The model for the held date: another date than the model's own tells the old model it is gone (every sheet
    /// closes, nothing more is sent) and makes the new one.
    @discardableResult
    private func syncImHere() -> ImHereModel? {
        let held = dateModel.state.date?.id
        if held != imHereDateId {
            imHereModel?.onScreen(false)
            imHereModel?.dateGone()
            imHereDateId = held
            imHereModel = held == nil ? nil : makeImHere()
            applyImHereLive()
        }
        return imHereModel
    }

    /// The account changed, or a debug frame swapped the server: the model goes, and the next read makes the right one.
    private func dropImHere() {
        imHereModel?.onScreen(false)
        imHereModel?.dateGone()
        imHereModel = nil
        imHereDateId = nil
    }

    /// Every date read goes through `bind`, unless the date has ended or gone (an ended date stays held until its
    /// outcome is seen: nothing more is bound to it).
    private func bindImHere(_ read: ActiveDate?) {
        guard let model = syncImHere(), let read, !dateModel.state.left, dateModel.state.ended == nil else { return }
        model.bind(read)
    }

    /// THE 5 s RE-READ (D1): while the app is in front, and the Date screen is on screen or one of I'm here's sheets or
    /// the scanner is up (over the Date screen or the chat).
    private var imHereLive: Bool {
        isForeground(scenePhase) && (dateScreenLive || imHereModel?.ui.popup != nil)
    }

    private func applyImHereLive() {
        imHereModel?.onScreen(imHereLive)
    }

    private func startImHereFromReport() {
        guard let entry = dateEnd.ui.openImHere, let model = imHereModel else { return }
        dateEnd.consumeImHere()
        _ = model.tap(entry)
    }

    /// Q's question: the viewer's id in Date 10's cached list; nil (no list, or no id yet) draws Q without the card.
    private var imHereQuestion: String? {
        matchMateModel?.iceBreakerText(imHereModel?.ui.iceBreakerId)
    }

    /// The scanner with the camera, wired to the one state: it reads while the model takes a code, and hands it over.
    private func imHereScanner(name: String) -> some View {
        let model = imHereModel
        return ImHereCameraScanner(name: name, failed: model?.ui.popup == .scanFailed,
                                   scanning: { model?.ui.scanning == true },
                                   onCode: { code in _ = model?.scan(code) },
                                   onCancel: { model?.close() }, onRetry: { model?.retry() })
    }

    /// G (SHOWUP-195, R1): the location gate in place of the Date screen while location is unavailable. It lifts
    /// on its own on the foreground re-read, and reports its state and the Settings press as `date_location_gate`
    /// (16 Nov).
    @ViewBuilder private var dateOrGate: some View {
        let shown = shownDate
        if let blocked = locationGate.ui.blocked, let date = shown.date {
            ProfileLocationView(
                state: blocked,
                requesting: locationGate.ui.requesting,
                onAllow: { Task { await locationGate.allowPressed() } },
                onOpenSettings: { locationGate.openSettingsPressed() },
                context: .date(LocationDateContext(
                    name: date.match.name, meetDay: date.meetDay, meetAt: date.meetAt, place: date.place?.name,
                    photoUrl: date.match.photoUrl, now: shown.now, zone: .current,
                    onTab: { tab in if tab == .settings { go(to: .checkInSettings) } })))
            .onAppear { locationGate.dateMounted() }
            .onDisappear { locationGate.dateLeft() }
        } else {
            ImHereOver(
                // Only while this screen is on top: with the chat (or a picker) over it, the top screen draws the sheets
                // and the scanner, so VoiceOver hears a sheet's title once and the camera has one session.
                ui: chatPath.isEmpty ? (imHereModel?.ui ?? ImHereUi()) : ImHereUi(),
                name: shown.date?.match.name ?? "",
                place: shown.date?.place?.name ?? "",
                question: imHereQuestion,
                actions: imHereActions(imHereModel),
                scanner: { imHereScanner(name: shown.date?.match.name ?? "") },
                content: {
                    DateEndOver(visible: dateEnd.ui.visible || dateCancel.ui.open, name: shown.date?.match.name ?? "",
                                zone: .current, ui: dateEnd.ui, actions: endActions,
                                cancelUi: dateCancel.ui, cancelActions: cancelActions) { dateScreenContent(shown) }
                })
        }
    }

    private func dateScreenContent(_ shown: DateUi) -> some View {
        DateScreen(
            ui: shown,
            zone: .current,
            onOpenChat: { openChat(fromCard: true) },
            onReport: { dateEnd.openReport() },
            showReport: shown.date?.endsEnabled == true,
            onDirections: {
                guard let place = dateModel.state.date?.place, let url = directionsURL(place) else { return }
                dateModel.quickAction(.directions)
                openURL(url)
            },
            onShare: {
                guard let date = dateModel.state.date else { return }
                dateModel.quickAction(.share)
                sharingText = shareText(date, zone: .current)
            },
            onCalendar: {
                guard let date = dateModel.state.date else { return }
                dateModel.quickAction(.calendar)
                calendarSheetEvent = calendarEvent(date)
            },
            onCopy: {
                guard let place = dateModel.state.date?.place else { return }
                dateModel.quickAction(.copyAddress)
                copyAddress(placeText(place))
                dateModel.copied()
            },
            onSeeProfile: {
                dateModel.leftFor(.searchProfile)
                dateProfileModel.open(record: dateModel.state.date?.match.showUp)
            },
            // The red link opens Date 07's Cancel my date sheet (SHOWUP-214). Whether the link or its quiet line shows is
            // `cancelSlot`'s; the model opens only while the link shows.
            onCancel: { dateCancel.open() },
            // A · B · C until this person's own I'm here (R15: swapped on the state, never by Y).
            imHereBar: { imHereFooterBar(shown) },
            // K, then M. End date waits for the switch (R1): K keeps `{name} is here` without it; M, which is only End
            // date, is not drawn.
            statusBar: { imHereStatusBar(shown) },
            // Locked tabs never call this: only Settings does, and it fires nothing -- `tab_switched`
            // needs a tab it switched from, and no tab is active here.
            onTab: { tab in if tab == .settings { go(to: .checkInSettings) } },
            onRetry: { dateModel.retry() },
            // `action_chip_used` first, then the picker (whose own open fires `change_picker_opened`).
            onChangeMeetTime: {
                dateModel.changeTile(.changeTime)
                if let route = changePickerRoute(.changeTime, surface: .coordinateCard) { openChangePicker(route) }
            },
            // Date 11's request card (E): `Keep the date` and `Agree`, entry `date_screen`.
            onKeepDate: { dateModel.answerCallOff(.keep) }, onAgreeCallOff: { dateModel.answerCallOff(.agree) },
            onRetryCallOff: { dateModel.retryCallOff() },
            onAgree: { dateModel.agreeRequest() },
            // Only `change_picker_opened`: no chip was tapped (the ticket's tracking rule).
            onSuggestAnother: { answered in openChangePicker(counterCardRoute(answered)) },
            // N's two buttons: the one tap from the card, and the scanner.
            onImHere: { _ = imHereModel?.tap(.coordinateCard) },
            onScan: { _ = imHereModel?.openScanner() },
            // Nothing is emitted without a question, so the column closes up (`matchMateSlot`).
            matchMate: { matchMateSlot(question: matchMateModel?.question, onNext: { matchMateModel?.next() }) })
        // Match Mate's dev frames open scrolled to the card (Android's MATCH_MATE_FRAMES scroll); never in the app.
        .environment(\.dateScrollsToEnd, scrollsToMatchMate)
    }

    /// The I'm here bar, A · B · C: the window on the one state's clock once it has read the date.
    private func imHereFooterBar(_ shown: DateUi) -> AnyView {
        guard let d = shown.date else { return AnyView(EmptyView()) }
        return AnyView(ImHereBar(name: d.match.name, window: barWindow(imHereModel?.ui ?? ImHereUi(), d, now: shown.now),
                                 opens: imHereClock(d.imHere.opensAt, zone: .current),
                                 closes: imHereClock(d.imHere.closesAt, zone: .current),
                                 onTap: { _ = imHereModel?.tap(.dateScreen) },
                                 onShowCode: { _ = imHereModel?.showMyCode() },
                                 onScan: { _ = imHereModel?.openScanner() },
                                 scanShown: !dateOver(d.meetAt, now: shown.now)))
    }

    /// The date status bar: K while your own I'm here waits for {name}, M once both are confirmed; End date only while
    /// the end routes are on, and M -- End date alone -- not drawn without them.
    private func imHereStatusBar(_ shown: DateUi) -> AnyView {
        guard let d = shown.date else { return AnyView(EmptyView()) }
        let waiting = partnerButtonShown(d, now: shown.now)
        guard waiting || d.endsEnabled else { return AnyView(EmptyView()) }
        var onEnd: (() -> Void)? = nil
        if d.endsEnabled { onEnd = { dateEnd.openWrap() } }
        var onPartnerHere: (() -> Void)? = nil
        if waiting { onPartnerHere = { _ = imHereModel?.partnerArrived() } }
        // A (R11): before the agreed meet time End date is locked, `From {meet}`; the screen's 1 s clock lifts it at the
        // meet time, to the second.
        let endFrom = pastMeet(d.meetAt, shown.now) ? nil : imHereClock(d.meetAt, zone: .current)
        return AnyView(DateStatusBar(name: d.match.name, onEnd: onEnd, onPartnerHere: onPartnerHere, endFrom: endFrom))
    }

    /// Match Mate's list and deck for the held date. Built here so a debug frame's demo server and its in-memory deck
    /// can stand in (a frame never writes the phone's real slot).
    private func makeMatchMate() -> MatchMateModel {
        #if DEBUG
        if let devDate {
            return MatchMateModel(store: devDate,
                                  ledger: InMemoryDeckLedger(demoDeck(frame: devDate.frame, dateId: DevDateDemo.demoDateId)),
                                  analytics: AppAnalytics.shared, clock: ShownClock())
        }
        #endif
        return MatchMateModel(store: ApiIceBreakerStore(api: APIAccess.client), ledger: UserDefaultsDeckLedger(),
                              analytics: AppAnalytics.shared, clock: ShownClock())
    }

    /// The model for the held date: another date than the model's own tells the old model it is over (it clears the
    /// shared slot only while the slot still holds ITS deck, so the order against the new model's load cannot matter).
    @discardableResult
    private func syncMatchMate() -> MatchMateModel? {
        let held = dateModel.state.date?.id
        if held != matchMateDateId {
            matchMateModel?.dateGone()
            matchMateDateId = held
            matchMateModel = held == nil ? nil : makeMatchMate()
            matchMateModel?.onForeground(isForeground(scenePhase))
        }
        return matchMateModel
    }

    /// Asks for the list, unless the date is over: an ended date stays held until its outcome is seen, and gets no deck
    /// (the model refuses it too).
    private func loadMatchMate() {
        guard let model = syncMatchMate(), let id = dateModel.state.date?.id,
              !dateModel.state.left, dateModel.state.ended == nil else { return }
        model.load(dateId: id)
    }

    private var scrollsToMatchMate: Bool {
        #if DEBUG
        // 212D-end opens scrolled to the end, following the footer as it lengthens the scroll (`DateScreen.rest`).
        if let devDate { return matchMateFrames.contains(devDate.frame) || devDate.frame == "212D-end" }
        #endif
        return false
    }

    /// Every tap the guard sheet can send, bound to the model.
    private var cancelActions: CancelActions {
        CancelActions(onKeep: { dateCancel.keep() }, onDismiss: { dateCancel.dismiss() },
                      onMessage: { dateCancel.messageName() }, onChangeTime: { dateCancel.picker() },
                      onNote: { dateCancel.setNote($0) }, onCancel: { dateCancel.cancel() })
    }

    /// Binds the cancel model to scene storage (once) and to the date as read.
    private func bindDateCancel() {
        let stored = $cancelStored
        dateCancel.reread = { dateModel.foreground() }
        dateCancel.attach(stored: stored.wrappedValue) { stored.wrappedValue = $0 }
        let shown = shownDate
        if let date = shown.date { dateCancel.bind(date, now: shown.now) }
    }

    /// Every tap the end sheets can send, bound to the model.
    private var endActions: EndActions {
        EndActions(onPick: { dateEnd.pick($0) }, onBack: { dateEnd.back() }, onClose: { dateEnd.close() },
                   onConfirmWait: { dateEnd.confirmWait() }, onMessage: { dateEnd.message() },
                   onEnd: { dateEnd.end() }, onStay: { dateEnd.stay() },
                   onImHere: { dateEnd.imHereFirst() })
    }

    /// Binds the end model to scene storage (once) and to the date as read, shown with this session's commit.
    private func bindDateEnd() {
        let stored = $dateEndStored
        dateEnd.reread = { dateModel.foreground() }
        dateEnd.attach(stored: stored.wrappedValue) { stored.wrappedValue = $0 }
        let shown = shownDate
        if let date = shown.date { dateEnd.bind(date, now: shown.now) }
    }

    /// An end that reached the person -- the Date screen's read, the chat's poll or its 409 re-read: ONE routing
    /// (`endedRoute`). `from` is the chat when the chat found the end or was on top when the Date screen's read did
    /// (`endFoundFrom`), nil when the Date screen was on top; G and H then read nil as from the Date screen. Date 08's
    /// referrer is `partnerEndedReferrer`: none only when no date was held, the launch.
    private func routeEnded(_ ended: EndedOutcome, from: ProfileScreen?) {
        switch endedRoute(ended) {
        case .cancelledByYou, .partnerCancelled, .calledOff, .callOffExpired: showOutcome(ended, from: from ?? .dateScreen)
        case .partnerEnded:
            // Once per ended date: the chat's poll and the Date screen's read can both see one end.
            guard let screen = partnerEndedToShow(ended, once: &partnerEndedOnce) else { return }
            showPartnerEnded(ended, screen: screen,
                             from: partnerEndedReferrer(heldDate: dateModel.state.date, from: from))
        case .land: landAfterEnd(ended)
        }
    }

    /// An end the server confirmed, or one found on a read (this phone's own, or one found after a restart): the date is
    /// over for this person, so it is marked seen and the normal Search resume runs. FLOW 10 (Review your date) PLUGS IN
    /// HERE for the person who ended it: until it exists, their Date 06 end lands where a date that went away does (R1).
    /// The match's side is Date 08, `startReview` below. Once per ended date: a re-read that sees the end before
    /// navigation must not route twice.
    private func landAfterEnd(_ outcome: EndedOutcome) {
        guard landedOnce.first(outcome.dateId) else { return }
        let store = chatStore
        let id = outcome.dateId
        Task { await store.markEndSeen(dateId: id) }
        findNextDate()
    }

    /// Date 08 -- and Dates 09 and 12 (SHOWUP-218, 219) -- over whatever is up (R6). The Date 06 sheet and Date 07's guard live in models, not in the routes the
    /// replaced path removes: left open they would be drawn again under the next Date screen, and their scene-stored
    /// drafts would restore after a process death -- so each is discarded and its storage cleared. So are I'm here's sheets
    /// and scanner (it has no scene storage): the stack replaced, the model would stay on its sheet over a date that has
    /// ended. Nothing is sent. Date 05's picker is a route, but its draft outlives it in scene
    /// storage, so it goes too. The chat model holds an unsent draft for the session; it is dropped with the date. The
    /// path becomes Date 08 alone, so back can reopen none of them.
    private func showPartnerEnded(_ outcome: EndedOutcome, screen: PartnerScreen, from: ProfileScreen?) {
        partnerEndedFrom = from
        dateEnd.discardForPartnerEnd()
        dateEndStored = ""
        dateCancel.discardForPartnerEnd()
        cancelStored = ""
        imHereModel?.dateGone()
        changeModel?.discardForPartnerEnd()
        changeStored = ""
        chatModel?.close()
        chatModel = nil
        chatDateId = nil
        dateProfileModel.close()
        // The system sheets would stay over the pushed screen.
        sharingText = nil
        calendarSheetEvent = nil
        let route = partnerEndedRoute(outcome, screen: screen, photoURL: dateModel.state.date?.match.photoUrl,
                                      heldDate: dateModel.state.date)
        chatPath = pathAfterPartnerEnd(chatPath, showing: route)
    }

    /// `Proceed to review` on Date 08: the FLOW 10 SLOT (R1). Flow 10 is not built, so this does what `landAfterEnd`
    /// does -- the end is marked seen and Search opens -- once per date. Until it is tapped the end stays unseen, so
    /// every read and every launch returns to Date 08. When flow 10 exists this opens the review `partnerReviewRoute`
    /// names and the mark-seen moves to the review's send. Nothing else changes.
    private func startReview(_ outcome: EndedOutcome) {
        guard reviewStarted.first(outcome.dateId) else { return }
        let store = chatStore
        let id = outcome.dateId
        Task { await store.markEndSeen(dateId: id) }
        findNextDate()
        outcomeReferrer = outcome.partnerScreen.map(partnerEndedScreenID)
    }

    /// `Open chat` (B) or `Read & reply` (C): the tutorial until it has been seen, then the chat. The chat model
    /// is this date's for the session, made on the first open.
    ///
    /// `fromCard`: a card's button was the way in. The entry is decided from the screen AS THE CARD SHOWED IT, before N
    /// clears, so N's `Open chat` stays `Open chat` whatever else waits (`chatEntryFor`); N, if it was up, is cleared
    /// for the session at the time the card showed (`DateModel.arrivalSeen`).
    private func openChat(fromCard: Bool = false) {
        guard let date = dateModel.state.date else { return }
        let arrival = shownDate.arrival
        if fromCard, let arrival { dateModel.arrivalSeen(shown: arrival) }
        if chatModel == nil || chatDateId != date.id {
            // `message_received` once per message across launches: what was reported is kept on the phone.
            chatModel = ChatModel(store: chatStore, dates: dateStore, analytics: AppAnalytics.shared,
                                  received: UserDefaultsReceivedLedger(), changes: changeStore,
                                  callOffs: callOffStore, cancels: cancelStore, ledger: UserDefaultsCallOffLedger())
            chatDateId = date.id
        }
        chatPath = [chatRoute(date, entry: chatEntryFor(date, arrival: arrival))]
    }

    /// G or H over whatever is up: back from it never reopens the chat.
    private func showOutcome(_ outcome: EndedOutcome, from: ProfileScreen) {
        // A later read of the same unseen end (Match again's answer changed it) never rebuilds the route or fires a second view.
        guard !outcomeShowing(chatPath, dateId: outcome.dateId) else { return }
        outcomeFrom = from
        chatPath = [outcomeRoute(outcome, photoURL: dateModel.state.date?.match.photoUrl)]
    }

    /// `Find your next date`: the date is over, so Search, Likes and Instant open, and Search shows.
    private func findNextDate() {
        // The date is over: a picker draft kept for it would never match another date's id, and is dropped.
        changeStored = ""
        dateModel.outcomeShown()
        dateProfileModel.close()
        checkIn.refresh()
        chatPath = []
        go(to: searchTab)
    }

    /// Back off the top chat destination: the chat ends its visit; G or H moves on to Search.
    private func leaveChatRoute() {
        switch chatPath.last {
        case .chat?:
            chatModel?.close()
            chatPath = []
        case .dateEnded(let outcome, _)?:
            // J, K and L finalise Match again however they are left; the others only land.
            if calledOffScreenID(outcome) != nil { leaveCallOffOutcome(outcome) } else { findNextDate() }
        case .partnerEnded?:
            // Never left by a back (R6): only Proceed to review moves on.
            return
        default:
            chatPath = []
        }
    }

    /// The picker for `route`, pushed over whatever is up (the Date screen, or the chat above it). Suggest another
    /// (Date 05 cards) calls this with `counter_card` / `counter_thread`, which fires only `change_picker_opened`.
    func openChangePicker(_ route: AppRoute) {
        guard case .changePicker(let entry, let answers) = route, let dateId = dateModel.state.date?.id else { return }
        let stored = $changeStored
        let restored = ChangePickerDraft.decode(changeStored).flatMap { $0.dateId == dateId ? $0 : nil }
        changeModel = ChangePickerModel(entry: entry, store: changeStore, analytics: AppAnalytics.shared, answersId: answers,
                                        restoring: restored, persist: { stored.wrappedValue = $0 })
        chatPath.append(route)
    }

    /// The time picker: the model's `done` closes it with the date read again, `closed` closes it as Cancel.
    @ViewBuilder private var changePickerView: some View {
        if let model = changeModel, let date = dateModel.state.date {
            ChangePickerScreen(
                ctx: ChangeSheetContext(name: date.match.name, bindingTime: date.meetAt,
                                        slots: date.change?.slots ?? [],
                                        zone: .current),
                ui: model.ui,
                onSelect: { model.selectSlot($0) },
                onSuggest: { model.suggest() },
                onCancel: { model.cancel() })
                .toolbar(.hidden, for: .navigationBar)
                .navigationBarBackButtonHidden(true)
                // Once per showing; the model keeps the first date it was given.
                .onFirstAppear { model.open(date) }
                // The server confirmed: back to where it was opened, with the date read again (the chat reads
                // itself on its poll). Nothing was shown as changed before this.
                .onChange(of: model.ui.done) { _, done in
                    if done {
                        // A time sent from the cancel sheet closes the sheet too (`change_sent`): the Date screen shows the
                        // suggestion and the link is gone for good. Nothing is cancelled.
                        if model.ui.entry == .cancelSheet { dateCancel.changeSent() }
                        dateModel.foreground()
                        popChangePicker()
                    }
                }
                .onChange(of: model.ui.closed) { _, closed in if closed { popChangePicker() } }
                // 409: the cutoff passed or someone checked in. No error: close, and read the date again.
                .onChange(of: model.ui.stale) { _, stale in
                    if stale {
                        dateModel.foreground()
                        popChangePicker()
                    }
                }
        }
    }

    private func popChangePicker() {
        if case .changePicker? = chatPath.last { chatPath.removeLast() }
    }

    /// A: the chat tutorial over the Date screen.
    @ViewBuilder private var chatTutorialView: some View {
        if let date = dateModel.state.date {
            ChatTutorialScreen(
                name: date.match.name,
                onOpen: {
                    chatEvents.tutorialAcknowledged(date)
                    let store = chatStore
                    let id = date.id
                    Task { await store.markTutorialSeen(dateId: id) }
                    dateModel.chatTutorialSeen()
                    chatPath = [.chat(.tutorial)]
                },
                onBack: { chatPath = [] })
                .toolbar(.hidden, for: .navigationBar)
                .navigationBarBackButtonHidden(true)
                .onFirstAppear {
                    chatEvents.tutorialShown(date)
                    dateModel.leftFor(.dateChatTutorial)
                }
        }
    }

    /// The chat's date with this phone's own I'm here merged forward.
    private func holdImHere(_ model: ChatModel) {
        if let date = model.ui.date, let here = imHereModel?.ui { model.hold(imHereView(date, here)) }
    }

    /// Back, or an undo, off the chat: the visit ends and the Date screen is what is left.
    private func leaveChat(_ model: ChatModel) {
        model.close()
        chatPath = []
    }

    /// B to F: the chat over the Date screen, reached from `entry`.
    @ViewBuilder private func chatView(_ entry: ChatEntry) -> some View {
        if let model = chatModel, let date = dateModel.state.date {
            ImHereOver(
                ui: imHereModel?.ui ?? ImHereUi(),
                name: date.match.name,
                place: date.place?.name ?? "",
                question: imHereQuestion,
                actions: imHereActions(imHereModel),
                scanner: { imHereScanner(name: date.match.name) },
                content: {
            ChatScreen(
                ui: model.ui,
                zone: .current,
                onBack: { leaveChat(model) },
                // `I arrived` runs I'm here's one tap (entry `chat_chip`, R4) while the tap can run: the chip's event
                // first, then the check's.
                onPick: { reason, surface in
                    if let route = changePickerRoute(reason, surface: surface) {
                        // A change chip opens its picker (Date 05): the chip's event, then the route. Nothing is
                        // selected or drafted, and the keyboard goes away first, as for the guard.
                        model.pick(reason, surface: surface)
                        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder),
                                                        to: nil, from: nil, for: nil)
                        if let read = model.ui.date { dateModel.hold(read) }
                        openChangePicker(route)
                        return
                    }
                    // The window on this tap's clock: under the chat nothing else moves it between reads.
                    imHereModel?.tick()
                    // The check's sheet opens over the composer: the keyboard goes away first.
                    routeChatChip(reason, ui: imHereModel?.ui,
                                  pick: { gated in model.pick(reason, surface: surface, gated: gated) },
                                  hideKeyboard: {
                                      UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder),
                                                                      to: nil, from: nil, for: nil)
                                  },
                                  tap: { _ = imHereModel?.tap(.chatChip) })
                },
                onEdit: { model.edit($0) },
                onAckGuide: { model.ackGuide() },
                onSend: { model.send() },
                onCallOffRequest: { model.requestCallOff() },
                onCallOffAgree: { model.agreeCallOff() },
                onCallOffKeepRequest: { model.keepFromRequest() },
                onCallOffKeepDeclined: { model.keepDeclined() },
                onCallOffCancelAlone: { model.openCancelSheet() },
                onCallOffRetry: { model.retryCallOff() },
                onCancelSheetKeep: { model.keepFromSheet() },
                onCancelSheetConfirm: { model.confirmCancel() },
                onRetry: { model.retry() },
                onResend: { model.resend($0) },
                onAgree: { model.agree($0) },
                onKeep: { model.keep($0) },
                // Suggest another on a card in the thread: change_picker_opened only, entry counter_thread.
                onCounter: { answered in
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder),
                                                    to: nil, from: nil, for: nil)
                    if let read = model.ui.date { dateModel.hold(read) }
                    openChangePicker(counterThreadRoute(answered))
                })
                })
                .toolbar(.hidden, for: .navigationBar)
                .navigationBarBackButtonHidden(true)
                // Once per showing: a second `onAppear` reported the visit twice and restarted it.
                .onFirstAppear {
                    model.open(date, entry: entry)
                    chatEvents.chatShown(referrer: entry == .tutorial ? .dateChatTutorial : .dateScreen)
                    dateModel.leftFor(.dateChat)
                }
                // The thread and the date are read only while the app is in front.
                .onChange(of: scenePhase) { _, phase in model.onScreen(phase == .active) }
                // The chat's reads are the freshest while it is up (the Date model does not poll then).
                .onChange(of: model.ui.date, initial: true) { _, read in
                    if let read { imHereModel?.bind(read) }
                    holdImHere(model)
                }
                // What this phone just stored (an I'm here from the chip) reaches the chat at once, before its next read:
                // the chips it closes hide in place (SHOWUP-220).
                .onChange(of: imHereModel?.ui) { _, _ in holdImHere(model) }
                // Ended from anywhere -- this phone, the match, a second tap -- or gone some other way.
                .onChange(of: model.ui.outcome) { _, outcome in
                    if let outcome {
                        model.close()
                        routeEnded(outcome, from: .dateChat)
                    }
                }
                .onChange(of: model.ui.left) { _, left in
                    if left {
                        model.close()
                        chatPath = []
                        dateModel.foreground()
                    }
                }
        }
    }

    /// Which outcome screen a cancelled or called-off date shows: Date 11's J / K (both people) or L (the requester's expired
    /// request), Date 07's F for the canceller, its G / H for the person cancelled on (all `ProofOutcome`). `Find your next
    /// date` opens Search; on J / K and L it marks the outcome seen first (which locks Match again), so it is the only way on.
    @ViewBuilder
    private func outcomeScreenView(_ outcome: EndedOutcome, photoURL: URL?) -> some View {
        if outcome.reason == .calledOff {
            CalledOffTogetherHost(outcome: outcome, photoURL: photoURL, onFindNext: { leaveCallOffOutcome(outcome) },
                                  model: matchAgainModels.model(for: outcome, store: callOffStore))
        } else if isCallOffExpired(outcome), let meetAt = outcome.meetAt {
            CallOffExpiredScreen(outcome: outcome,
                                 meet: meetTime(meetAt, zone: .current),
                                 photoURL: photoURL, onFindNext: { leaveCallOffOutcome(outcome) })
        } else if outcome.reason == .cancelled {
            if outcome.endedByYou {
                CancelledByYouScreen(outcome: outcome, photoURL: photoURL, onFindNext: { findNextDate() })
            } else {
                PartnerCancelledScreen(outcome: outcome, photoURL: photoURL, onFindNext: { findNextDate() })
            }
        } else {
            // An outcome with no screen of its own (an end in the chat, retired): it only lands.
            Color.clear.onFirstAppear { landAfterEnd(outcome) }
        }
    }

    /// `Find your next date` on J, K and L: the end is marked seen (which closes Match again for good), then Search opens.
    private func leaveCallOffOutcome(_ outcome: EndedOutcome) {
        guard !leavingCallOff else { return }
        leavingCallOff = true
        let store = chatStore
        let id = outcome.dateId
        let model = matchAgainModels.model(for: outcome, store: callOffStore)
        Task {
            // The last tap reaches the server before the end is marked seen, which is what locks the answer.
            await model.settle()
            await store.markEndSeen(dateId: id)
            leavingCallOff = false
            findNextDate()
        }
    }

    /// F, G, H, J, K or L. F, G and H are seen once they have shown (a crash before this frame shows it again next launch); J, K and
    /// L are seen only when `Find your next date` is tapped, because that tap is what locks Match again.
    private func dateEndedView(_ outcome: EndedOutcome, photoURL: URL?) -> some View {
        outcomeScreenView(outcome, photoURL: photoURL)
            .toolbar(.hidden, for: .navigationBar)
            .navigationBarBackButtonHidden(true)
            .onFirstAppear {
                chatEvents.outcomeShown(referrer: outcomeFrom, outcome: outcome)
                guard calledOffScreenID(outcome) == nil else { return }
                let store = chatStore
                let id = outcome.dateId
                Task { await store.markEndSeen(dateId: id) }
            }
    }

    /// DATE 08 (SHOWUP-217): what the match of a Date 06 end sees; and a date the server closed, Date 09 (SHOWUP-218) and
    /// Date 12 (SHOWUP-219), by `endCase`. No tab bar, no back, no swipe: `Proceed to review` is
    /// the only way on, and until it is tapped the end stays unseen, so every launch returns here. One view per showing,
    /// with the referrer the routing recorded.
    private func partnerEndedView(dateId: String, name: String, screen: PartnerScreen, photoURL: URL?,
                                  meetAt: String?, metConfirmed: Bool, endCase: EndCase?) -> some View {
        PartnerEndedRoute(
            screen: screen,
            name: name,
            photoURL: photoURL,
            // Date 09's `{time}` in the device's zone and 12 / 24 h setting; nil (none, or one that does not parse) drops it.
            meetTime: meetClockOf(meetAt, timeZone: .current, is24h: deviceUses24h()),
            endCase: endCase,
            onShown: { chatEvents.partnerEndedShown(screen, referrer: partnerEndedFrom) },
            // The CTA leads where `partnerReviewRoute` says: Search until flow 10 ships (R1). FLOW 10 PLUGS IN HERE with
            // `partnerReviewRoute(screen, metConfirmed:, endCase:)`; both ride the route for it.
            onProceed: {
                startReview(EndedOutcome(dateId: dateId, name: name, endedByYou: false, partnerScreen: screen,
                                         metConfirmed: metConfirmed))
            })
    }

    /// The match's profile, read-only (SHOWUP-193 ⑫): Search's profile view with nothing to decide,
    /// pushed over the Date screen and popped back to it as a list's profile is.
    private var readOnlyProfile: some View {
        SearchProfileView(
            state: dateProfileModel.state ?? heldDateProfile ?? SearchUiState(loading: false),
            zone: .current,
            player: sharedMediaPlayer.surface,
            onOpenPhoto: { dateProfileModel.openPhoto($0) },
            onViewerPage: { dateProfileModel.viewerPage($0) },
            onCloseViewer: { dateProfileModel.closeViewer() },
            onTogglePlay: { dateProfileModel.togglePlay($0) },
            onScrolledOut: { dateProfileModel.scrolledOut($0) },
            onTab: { tab in
                guard tab == .settings else { return }
                dateProfileModel.close()
                go(to: .checkInSettings)
            },
            onRetry: { dateProfileModel.retry() },
            onBack: { dateProfileModel.close() },
            readOnly: true,
            backLabel: DateCopy.profileBack,
            disabledTabs: dateLockedTabs,
            disabledHint: DateCopy.tabHint)
            .toolbar(.hidden, for: .navigationBar)
    }

    /// Search 01, the Freemium queue: one profile at a time.
    private var freemiumSearch: some View {
        SearchProfileView(
            state: search.state,
            zone: .current,
            player: sharedMediaPlayer.surface,
            onLike: { search.like() },
            onPass: { search.pass($0) },
            onCoachDone: { search.dismissCoach($0, dontShowAgain: $1) },
            onCancelConfirm: { search.cancelConfirm() },
            onContinue: { search.continueToMessage() },
            onDraft: { search.editDraft($0) },
            onDismissMessage: { search.dismissMessage() },
            onSkipMessage: { search.skipMessage() },
            onSendMessage: { search.sendMessage() },
            onOpenPhoto: { search.openPhoto($0) },
            onViewerPage: { search.viewerPage($0) },
            onCloseViewer: { search.closeViewer() },
            onTogglePlay: { search.togglePlay($0) },
            onScrolledOut: { search.scrolledOut($0) },
            onSectionSeen: { search.sectionSeen($0) },
            onFilters: { go(to: .searchFilters) },
            // Freemium: the likes upsell, its own story -- never Likes received.
            onLikesChip: {},
            onTab: { tab in
                tabTapped(active: .search, tapped: tab)
                // The upsell (Freemium) and Instant are their own stories: the tap is the nav act
                // alone, as on the gate.
                if tab == .settings { go(to: .checkInSettings) }
            },
            onRetry: { search.retry(zone: TimeZone.current.identifier) })
    }

    /// THE PROFILE, OPENED FROM THE GRID OR THE LIKES LIST (SHOWUP-185, 186): Search 01's screen,
    /// extended, pushed over the flow. The list keeps its scroll position underneath.
    private var openedProfile: some View {
        // AS IT LEAVES, THE PROFILE IT WAS, its sheets, viewer and coach closed. Drawn live, the popped
        // screen slid away showing the empty queue under the grid -- "No results", the wrong tab, no
        // back pill.
        var shown = search.state
        if shown.opened == nil, let held = heldOpened {
            shown.opened = held
            shown.sheet = nil
            shown.viewerAt = nil
            shown.coach = false
            shown.confirming = false
        }
        let fromLikes = shown.opened?.from == .likes
        let here: AppTab = fromLikes ? .likes : .search
        return SearchProfileView(
            state: shown,
            zone: .current,
            player: sharedMediaPlayer.surface,
            // D (SHOWUP-188): `Confirm date` on a profile opened from the Likes tab checks location
            // BEFORE Be sure opens. Unavailable -> the gate goes over the profile, Be sure stays shut
            // and nothing is sent. Browsing never checks.
            onLike: {
                guard fromLikes, shown.likedYou else { search.like(); return }
                Task { if !(await locationGate.confirmNeedsLocation()) { search.like() } }
            },
            onPass: { search.pass($0) },
            onCoachDone: { search.dismissCoach($0, dontShowAgain: $1) },
            onCancelConfirm: { search.cancelConfirm() },
            onContinue: { search.continueToMessage() },
            onDraft: { search.editDraft($0) },
            onDismissMessage: { search.dismissMessage() },
            onSkipMessage: { search.skipMessage() },
            onSendMessage: { search.sendMessage() },
            onOpenPhoto: { search.openPhoto($0) },
            onViewerPage: { search.viewerPage($0) },
            onCloseViewer: { search.closeViewer() },
            onTogglePlay: { search.togglePlay($0) },
            onScrolledOut: { search.scrolledOut($0) },
            onSectionSeen: { search.sectionSeen($0) },
            onFilters: {
                search.closeProfileForElsewhere()
                go(to: .searchFilters)
            },
            onLikesChip: {
                search.closeProfileForElsewhere()
                go(to: .likesReceived)
            },
            onTab: { tab in
                guard tab != here else { return }
                tabTapped(active: here, tapped: tab)
                switch tab {
                case .search:
                    search.closeProfileForElsewhere()
                    go(to: searchTab)
                case .likes:
                    search.closeProfileForElsewhere()
                    go(to: .likesReceived)
                case .settings:
                    search.closeProfileForElsewhere()
                    go(to: .checkInSettings)
                // As on the list under it: the nav act alone with a Check-In; without one it opens one.
                case .instant:
                    if checkIn.state.server?.active != true {
                        search.closeProfileForElsewhere()
                        reopenCheckIn(.instantTab)
                    }
                }
            },
            onBack: { search.backFromProfile() },
            onConfirmDate: { search.confirmDate() },
            onRefusedDone: { search.refusedDone() })
            .toolbar(.hidden, for: .navigationBar)
            // The model's back, not the system's: the back pill and the edge swipe ask it, and it keeps
            // the profile while a sheet, the viewer or the coach is over it.
            .navigationBarBackButtonHidden(true)
    }

    /// D (SHOWUP-188): the location gate pushed over a profile opened from the Likes tab, with the
    /// Likes tab active. The back pill and the edge swipe return to the profile, and so does the gate
    /// lifting; the date is confirmed only when the user taps `Confirm date` again.
    private var gateOverProfile: some View {
        LocationGateView(
            state: locationGate.ui.blocked ?? heldGate,
            tab: .likes,
            likes: likesOpen,
            // As on the profile under it: Likes is where the user already is.
            onTab: { tab in
                guard tab != .likes else { return }
                tabTapped(active: .likes, tapped: tab)
                switch tab {
                case .search:
                    search.closeProfileForElsewhere()
                    go(to: searchTab)
                case .settings:
                    search.closeProfileForElsewhere()
                    go(to: .checkInSettings)
                case .instant:
                    if checkIn.state.server?.active != true {
                        search.closeProfileForElsewhere()
                        reopenCheckIn(.instantTab)
                    }
                case .likes: break
                }
            },
            // No chip in D: the bar is the profile's.
            onLikes: {},
            onAllow: { Task { await locationGate.allowPressed() } },
            onOpenSettings: { locationGate.openSettingsPressed() },
            requesting: locationGate.ui.requesting,
            onBack: { locationGate.backToProfile() })
        .modifier(EdgeSwipeBack(onBack: { locationGate.backToProfile() }))
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { locationGate.mounted(referrer: .searchProfile) }
        .onDisappear { locationGate.left() }
    }

    /// The Check-In's screens. Each takes the model's state and returns its taps as model calls;
    /// the model decides, the host only routes.
    @ViewBuilder private func checkInScreen(_ screen: FlowScreen) -> some View {
        let s = checkIn.state
        switch screen {
        case .checkInGate:
            CheckInGateView(
                onCheckIn: { target in
                    if target == .instantTab { tabTapped(active: .search, tapped: .instant) }
                    reopenCheckIn(target)
                },
                onSettings: {
                    tabTapped(active: .search, tapped: .settings)
                    go(to: .checkInSettings)
                },
                // Premium: Likes received (SHOWUP-186); Freemium: the likes upsell, its own story,
                // not built -- so the tap is the nav act alone, and never opens Likes received for
                // Freemium.
                onLikes: {
                    tabTapped(active: .search, tapped: .likes)
                    if search.state.premium { go(to: .likesReceived) }
                },
                likes: likesOpen)
                .onAppear {
                    checkIn.arrived(nil, screen: .checkinSearchUnavailable, referrer: outcomeReferrer ?? profileScreen(of: cameFrom))
                }
        case .checkInIntro:
            // No back on the intro (story 01): no swipe, and the close is the only way out.
            CheckInIntroView(onStart: { checkIn.introStarted { go(to: .checkInToday) } },
                             onClose: { closeCheckIn(.intro) })
                .onAppear { checkInArrived(.intro) }
        case .checkInToday, .checkInTomorrow:
            let step: CheckInStep = screen == .checkInToday ? .today : .tomorrow
            Group {
                if let grid = step == .today ? s.todayGrid : s.tomorrowGrid {
                    CheckInAvailabilityView(
                        grid: grid,
                        picked: grid.picked(s.picks),
                        howItWorksOpen: s.howItWorksOpen,
                        toast: s.toast,
                        toastTick: s.toastTick,
                        dialogOpen: s.noHoursDialog,
                        onSlot: { hour in
                            if let at = grid.hours.firstIndex(of: hour) {
                                checkIn.slotTapped(step, start: grid.starts[at])
                            }
                        },
                        onClearAll: { checkIn.clearAll(step) },
                        onToggleHowItWorks: { checkIn.toggleHowItWorks() },
                        onContinue: {
                            checkIn.availabilityContinue(step) {
                                go(to: step == .today ? .checkInTomorrow : .checkInMotivation)
                            }
                        },
                        onConfirmNoToday: { checkIn.noHoursConfirmed { go(to: .checkInTomorrow) } },
                        onCancelNoToday: { checkIn.noHoursCancelled(dismissed: false) },
                        onDismissNoToday: { checkIn.noHoursCancelled(dismissed: true) },
                        // Today's back is the intro, even after a gate reopen skipped it (story 02,
                        // Open: "Default: back -> intro").
                        onBack: {
                            checkIn.backPressed(step) { go(to: step == .today ? .checkInIntro : .checkInToday) }
                        },
                        onClose: { closeCheckIn(step) })
                } else {
                    Color.liqCream.ignoresSafeArea()
                }
            }
            .onAppear { checkInArrived(step) }
        case .checkInMotivation:
            CheckInMotivationView(
                selected: s.motivation, toast: s.toast, toastTick: s.toastTick,
                onPick: { checkIn.motivationTapped($0) },
                onContinue: { checkIn.motivationContinue { go(to: .checkInVibe) } },
                onBack: { checkIn.backPressed(.motivation) { go(to: .checkInTomorrow) } },
                onClose: { closeCheckIn(.motivation) })
                .onAppear { checkInArrived(.motivation) }
        case .checkInVibe:
            CheckInVibeView(
                picked: s.vibes, toast: s.toast, toastTick: s.toastTick,
                onTap: { checkIn.vibeTapped($0) },
                onContinue: { checkIn.vibeContinue { go(to: .checkInFilters) } },
                onBack: { checkIn.backPressed(.vibe) { go(to: .checkInMotivation) } },
                onClose: { closeCheckIn(.vibe) })
                .onAppear { checkInArrived(.vibe) }
        case .checkInFilters:
            CheckInFiltersView(
                // Nil only for the instant before the arrival seeds the stand-in.
                filters: s.filters ?? CheckInFilters(genders: []),
                toast: s.toast, toastTick: s.toastTick,
                onGender: { checkIn.genderTapped($0) },
                onAge: { checkIn.ageMoved(thumb: $0, value: $1) },
                onDistance: { checkIn.distanceMoved($0) },
                // Check-In 05b: the switches show only while the server's flag is on.
                dealbreakers: checkIn.state.server?.filtersDealbreakers == true,
                onAgeDealbreaker: { checkIn.ageDealbreakerToggled($0) },
                onDistanceDealbreaker: { checkIn.distanceDealbreakerToggled($0) },
                onContinue: { checkIn.filtersContinue { go(to: .checkInUplift) } },
                onBack: { checkIn.backPressed(.filters) { go(to: .checkInVibe) } },
                onClose: { closeCheckIn(.filters) })
                .onAppear { checkInArrived(.filters) }
        case .checkInUplift:
            CheckInUpliftView(
                text: s.uplift, blocked: s.upliftBlocked, saving: s.saving, saveFailed: s.saveFailed,
                toast: s.toast, toastTick: s.toastTick,
                onText: { checkIn.upliftChanged($0) },
                // Saved -> straight to Search, date search unlocked. No toast.
                onFindMyDate: { Task { await checkIn.findMyDate { go(to: .checkInSearch) } } },
                onBack: { checkIn.backPressed(.uplift) { go(to: .checkInFilters) } },
                onClose: { closeCheckIn(.uplift) })
                .onAppear { checkInArrived(.uplift) }
        case .checkInSearch:
            // THE LOCATION GATE (SHOWUP-188), in the state table's order: no Check-In -> the Check-In
            // gate, decided before this tab is reached; otherwise, location unavailable -> this gate
            // INSTEAD of people. Until the first status read lands, neither: a frame of either could be
            // the wrong one.
            if !locationGate.ui.known {
                Color.liqCream.ignoresSafeArea()
            } else if let gate = locationGate.ui.blocked {
                LocationGateView(
                    state: gate,
                    tab: .search,
                    likes: likesOpen,
                    // Likes and Settings stay usable. Premium: the Likes tab; Freemium: the likes
                    // upsell, its own story -- the tap does nothing until it ships.
                    onTab: { tab in
                        tabTapped(active: .search, tapped: tab)
                        switch tab {
                        case .settings: go(to: .checkInSettings)
                        case .likes: if search.state.premium { go(to: .likesReceived) }
                        case .search, .instant: break
                        }
                    },
                    onLikes: { if search.state.premium { go(to: .likesReceived) } },
                    onAllow: { Task { await locationGate.allowPressed() } },
                    onOpenSettings: { locationGate.openSettingsPressed() },
                    requesting: locationGate.ui.requesting)
                .onAppear { locationGate.mounted(referrer: outcomeReferrer ?? profileScreen(of: cameFrom)) }
                .onDisappear { locationGate.left() }
            } else {
            // One view whatever the layout, so the arrival below fires once a visit: the plan is read
            // at the start of the visit, and the grid can replace the loading queue inside it.
            ZStack {
                if search.state.layout == .grid {
                    SearchGridView(
                        state: search.state,
                        zone: .current,
                        settled: search.state.opened == nil && listSettled,
                        onOpen: { search.openCard(.grid, userId: $0) },
                        onLeft: { search.cardLeft(.grid, userId: $0) },
                        onUndo: { search.undo() },
                        onUndoFocus: { search.undoFocus($0) },
                        onFilters: { go(to: .searchFilters) },
                        // Premium: the likes chip opens the Likes tab (Search 02, restored 21 Oct).
                        onLikesChip: { go(to: .likesReceived) },
                        onTab: { tab in
                            tabTapped(active: .search, tapped: tab)
                            switch tab {
                            case .settings: go(to: .checkInSettings)
                            case .likes: go(to: .likesReceived)
                            // Instant is its own story: the tap is the nav act alone.
                            case .search, .instant: break
                            }
                        },
                        onRetry: { search.retry(zone: TimeZone.current.identifier) })
                } else {
                    freemiumSearch
                }
            }
            .onAppear {
                attachSearch()
                // Still here from before -- under a profile that just closed, which fired the grid's
                // screen_viewed and started its re-check: not an arrival (SearchModel.isOnScreen).
                guard !search.isOnScreen(.grid) else { return }
                let filters = checkIn.state.server?.filters
                #if DEBUG
                let demo = devPreview
                #else
                let demo = false
                #endif
                // Worked out beside the queue read, never before it: the gender part is a second
                // request (SearchModel.filtersActiveLater).
                // Reached from the gate, which just lifted in place: its referrer.
                let referrer: ProfileScreen? = locationGate.takeLift() ? .searchLocationGate : outcomeReferrer ?? profileScreen(of: cameFrom)
                search.arrived(zone: TimeZone.current.identifier,
                               filtersActive: { [demo] in await Self.searchFiltersActive(filters, demo: demo) },
                               referrer: referrer)
            }
            // Leaving -- to Filters or another tab, or replaced by the gate: the profile has left the
            // screen. Not when a profile is pushed over the grid: that profile has just arrived.
            .onDisappear {
                guard search.state.opened == nil else { return }
                search.leftScreen(.grid)
                search.leave()
            }
            }
        case .likesReceived:
            LikesReceivedView(
                state: search.state,
                zone: .current,
                settled: search.state.opened == nil && listSettled,
                onOpen: { search.openCard(.likes, userId: $0) },
                onLeft: { search.cardLeft(.likes, userId: $0) },
                onUndo: { search.undo() },
                onUndoFocus: { search.undoFocus($0) },
                onBackToSearch: { go(to: searchTab) },
                onTab: { tab in
                    tabTapped(active: .likes, tapped: tab)
                    switch tab {
                    case .search: go(to: searchTab)
                    case .settings: go(to: .checkInSettings)
                    // Gated without a Check-In -- it opens one, as on the gate -- and its own story with one.
                    case .instant: if checkIn.state.server?.active != true { reopenCheckIn(.instantTab) }
                    case .likes: break
                    }
                },
                onRetry: { search.likesRetry(zone: TimeZone.current.identifier) },
                scrollAnchor: search.likesScrollAnchor,
                onScrolled: { search.likesScrolled($0) })
                .onAppear {
                    attachSearch()
                    guard !search.isOnScreen(.likes) else { return }
                    search.likesArrived(zone: TimeZone.current.identifier, referrer: profileScreen(of: cameFrom))
                }
                // Another tab: a decline waiting out its Undo is sent now.
                .onDisappear {
                    guard search.state.opened == nil else { return }
                    search.leftScreen(.likes)
                    search.leave()
                }
                // A tab root: no back button, and the swipe from the edge returns to Search, as from
                // Settings.
                .modifier(EdgeSwipeBack(onBack: { go(to: searchTab) }))
        case .searchFilters:
            CheckInFiltersView(
                filters: s.filters ?? CheckInFilters(genders: []),
                toast: s.toast, toastTick: s.toastTick,
                onGender: { checkIn.genderTapped($0) },
                onAge: { checkIn.ageMoved(thumb: $0, value: $1) },
                onDistance: { checkIn.distanceMoved($0) },
                // Check-In 05b: the switches show only while the server's flag is on.
                dealbreakers: checkIn.state.server?.filtersDealbreakers == true,
                onAgeDealbreaker: { checkIn.ageDealbreakerToggled($0) },
                onDistanceDealbreaker: { checkIn.distanceDealbreakerToggled($0) },
                onContinue: {
                    let previousFilters = checkIn.state.server?.filters
                    checkIn.searchFiltersContinue {
                        if checkIn.state.server?.filters != previousFilters { search.filtersSaved() }
                        go(to: .checkInSearch)
                    }
                },
                onBack: { checkIn.searchFiltersLeft { go(to: .checkInSearch) } },
                // Never the Check-In's close here: a committed Check-In is not discarded from Search.
                onClose: { checkIn.searchFiltersLeft { go(to: .checkInSearch) } })
                .onAppear { checkIn.searchFiltersOpened(referrer: profileScreen(of: cameFrom) ?? .searchProfile) }
        case .checkInSettings:
            SettingsPlaceholderView(onTab: { tab in
                // Locked tabs never call this; nothing else leaves Settings mid-date (SHOWUP-193).
                guard !dated else { return }
                tabTapped(active: .settings, tapped: tab)
                switch tab {
                // Search with no Check-In IS the gate (story 01); with one, Search.
                case .search: go(to: searchTab)
                // Premium: Likes received. Freemium: the upsell, not built.
                case .likes: if search.state.premium { go(to: .likesReceived) }
                // Instant is gated without a Check-In -- it opens one, as on the gate -- and its own
                // story with one.
                case .instant: if checkIn.state.server?.active != true { reopenCheckIn(.instantTab) }
                case .settings: break
                }
            }, likes: dated ? 0 : likesOpen,
               disabled: dated ? dateLockedTabs : [], disabledHint: dated ? DateCopy.tabHint : nil)
            // Back returns to Search -- the gate without a Check-In, Search with one -- or, during a
            // date, to the Date screen, Settings being the one tab it leaves open.
            .modifier(EdgeSwipeBack(onBack: { go(to: dated ? .date : searchTab) }))
            .onAppear {
                checkIn.atTabs()
                // Whether a date is active decides the lock; a restore onto Settings skipped the launch
                // read, so it is read here too -- without leaving Settings.
                dateModel.foreground()
            }
        default:
            EmptyView()
        }
    }

    /// False in any release build.
    ///
    /// A computed constant rather than an `#if` wrapped around the ViewBuilder branch: a
    /// conditional-compilation block inside a view body changes what the body RETURNS between
    /// configurations, which is how a debug-only view ends up altering release layout. This way
    /// both builds compile the same view and one of them never shows it. The same shape as
    /// `SignUpFlow.showDevStrip`, for the same reason.
    private var showDevStrip: Bool {
        #if DEBUG
        return true
        #else
        return false
        #endif
    }

    /// The email verification code, on screen, in a debug build only.
    ///
    /// THE PHONE FLOW HAS HAD THIS AND THE EMAIL FLOW NEVER DID, which made the verification
    /// screen unwalkable against a real backend: a code was required and nothing on screen could
    /// tell you what it was, so the only way through was reading the server log. The challenge
    /// carries the code whenever `AUTH_EXPOSE_OTP` is on, which it is by default outside
    /// production.
    ///
    /// THREE conditions, each closing a different leak: the nil check keeps it absent when a
    /// server chooses not to expose it, the screen check keeps it off every other screen, and
    /// `showDevStrip` is false in any release build.
    #if DEBUG
    // ── the developer menu (debug builds only) ──────────────────────────────
    //
    // Jump to any screen, and watch every event as it fires (DevMenu.swift). All of it is inside
    // `#if DEBUG`, so a release build compiles none of it.
    @State private var devMenuOpen = false
    /// For this launch only: hidden so a screenshot for design review is clean.
    @State private var devTabHidden = false
    @State private var devFacts: DevMenuFacts?
    @State private var devPreview = false
    /// The ticket frame open over the app, from the States page.
    @State private var devState: DevState?
    /// A Date 05 frame opened live: the in-memory date server every date-side model runs on until the next launch.
    @State private var devDate: DevDateDemo?

    /// The States page's frame, full screen over the app, with its own close.
    private var devStateHost: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .fullScreenCover(item: $devState) { state in
                DevStateCover(state: state, onClose: { devState = nil })
            }
    }

    /// The Check-In on the in-memory test server -- signed out, `DevJump.testServer`. The model is
    /// replaced, not the screens: the real routing and the real model, only the server swapped.
    /// Past the intro, so the gate reopens at Today as a returning user's would; the intro row itself
    /// still opens the intro.
    private func startDevCheckIn(at target: FlowScreen) {
        devPreview = true
        checkIn = CheckInModel(store: DevCheckInStore(introPassed: target != .checkInIntro,
                                                      active: target == .checkInSearch || target == .searchFilters
                                                          || target == .likesReceived,
                                                      dealbreakers: ProcessInfo.processInfo.arguments
                                                          .contains("-dev_dealbreakers")),
                               analytics: AppAnalytics.shared)
        let premium = !ProcessInfo.processInfo.arguments.contains("-dev_freemium")
        // `-dev_stage_close sample-leonie` arrives through the launch arguments' defaults domain, as
        // Android's `dev_stage_close` extra: who the first availability re-check closes.
        let stageClose = UserDefaults.standard.string(forKey: "dev_stage_close") ?? "sample-sofia"
        search = SearchModel(store: DevSearchStore(premium: premium, stageClose: stageClose),
                             analytics: AppAnalytics.shared, players: sharedMediaPlayer)
        Task { await jumpFromDevMenu(to: target) }
    }

    /// A Date 05 frame opened live from the States page: every date-side model rebuilt on the in-memory date server
    /// (`DevDateDemo`), then the frame's own screen. Android opens it as a second Activity over the menu; here the app's
    /// own Date screen runs on the demo until the next launch, as the Check-In preview does.
    private func startDevDate(_ frame: String) {
        let demo = DevDateDemo(frame: frame)
        devDate = demo
        devPreview = true
        // A picker draft kept for a real date would never match the demo's id; a stale one is dropped.
        changeStored = ""
        chatModel = nil
        chatDateId = nil
        chatPath = []
        changeModel = nil
        // The previous date's card goes; the demo's own is made when its date is read (`syncMatchMate`).
        matchMateModel?.dateGone()
        matchMateModel = nil
        matchMateDateId = nil
        dateModel = DateModel(store: demo, analytics: AppAnalytics.shared, changes: demo, callOffs: demo)
        dateProfileModel = DateProfileModel(store: demo, analytics: AppAnalytics.shared, players: sharedMediaPlayer)
        // I'm here's model is made on the demo's first read (`syncImHere`), on the demo's server.
        dropImHere()
        dateEnd.attach(stored: "") { _ in }
        dateEnd = DateEndModel(store: demo, analytics: AppAnalytics.shared)
        dateEndStored = ""
        dateCancel.attach(stored: "") { _ in }
        dateCancel = CancelModel(store: demo, analytics: AppAnalytics.shared)
        cancelStored = ""
        landedOnce = LandedOnce()
        // Every frame runs on the demo's one date id: a guard left from the last frame would swallow this one's end.
        partnerEndedOnce = LandedOnce()
        reviewStarted = LandedOnce()
        partnerEndedFrom = nil
        toDate()
        dateModel.foreground()
        Task { await landDevDate(frame) }
    }

    /// Where the frame is drawn, once the demo's date is read: the Date screen, the chat, or a picker over the chat
    /// (entry `chat_chip`, as the dock's chips open it). Android's landing effect.
    private func landDevDate(_ frame: String) async {
        for _ in 0..<50 where dateModel.state.date == nil {
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
        guard dateModel.state.date != nil else { return }
        // SHOWUP-217: Leonie ends the demo date and the app's own routing shows Date 08, the same call as the developer
        // menu's. The chat frame goes into the chat first and lets her end it a moment later, so the chat's poll finds
        // the end, as it would for a real match; the Date screen frames read again at once instead of waiting 15 s.
        if let end = demoPartnerEnd(frame) {
            let store = dateStore
            if demoLanding(frame) == .chat { openChat() }
            if end.afterMs > 0 { try? await Task.sleep(nanoseconds: UInt64(end.afterMs) * 1_000_000) }
            if end.accountGone { _ = await store.accountGone() }
            else if let reason = end.reason { _ = await store.partnerEnds(reason: reason) }
            else { _ = await store.timesOut() }
            if demoLanding(frame) != .chat { dateModel.foreground() }
            return
        }
        // SHOWUP-197 and 214: the sheet the frame draws, opened by the calls its own taps make. Each model is bound to
        // the date by the host's own effect, so wait for that first.
        let steps = demoSteps(frame)
        if !steps.isEmpty {
            for _ in 0..<50 where dateEnd.ui.date == nil || dateCancel.ui.date == nil {
                try? await Task.sleep(nanoseconds: 100_000_000)
            }
            for step in steps {
                switch step {
                case .openWrap: dateEnd.openWrap()
                case .openReport: dateEnd.openReport()
                case .pickMet: dateEnd.pick(.met)
                case .pickNoShow: dateEnd.pick(.noShow)
                case .pickUncomfortable: dateEnd.pick(.uncomfortable)
                case .confirmWait: dateEnd.confirmWait()
                case .openCancel: dateCancel.open()
                case .typeNote: dateCancel.setNote(demoTypedNote)
                case .confirmCancel: dateCancel.cancel()
                // SHOWUP-215's G and H are on the chat's own sheet: run once the chat is up (below).
                case .openCallOffCancel, .confirmCallOffCancel, .pickCantMakeIt: break
                }
            }
        }
        // SHOWUP-216 A: the "Precise location is off" sheet over the Date screen, put up once the model has read the date
        // (so Leonie's I'm here, when she is here, is merged and the second button reads Scan).
        if frame.hasPrefix("216A") {
            for _ in 0..<50 where imHereModel?.ui.opensAt == nil {
                try? await Task.sleep(nanoseconds: 100_000_000)
            }
            imHereModel?.devShow(.approx)
        }
        switch demoLanding(frame) {
        case .dateScreen: return
        case .chat:
            openChat()
            // SHOWUP-215 G and H: the declined card's Cancel my date, then the sheet's, by the calls the same taps make.
            let steps = demoSteps(frame)
            if steps.contains(.openCallOffCancel) {
                for _ in 0..<50 where chatModel?.ui.cardMode != .declined {
                    try? await Task.sleep(nanoseconds: 100_000_000)
                }
                chatModel?.openCancelSheet()
                if steps.contains(.confirmCallOffCancel) { chatModel?.confirmCancel() }
            }
            // SHOWUP-220 C and D: the tap on the chip, so the guide is up.
            if steps.contains(.pickCantMakeIt) {
                for _ in 0..<50 where chatModel?.ui.loading != false {
                    try? await Task.sleep(nanoseconds: 100_000_000)
                }
                chatModel?.pick(.cantMakeIt, surface: .entry)
            }
        case .timePicker:
            openChat()
            openChangePicker(.changePicker(entry: .chatChip, answers: nil))
        }
    }

    @ViewBuilder private var devOverlay: some View {
        if devMenuOpen {
            DevMenu(
                facts: devFacts ?? DevMenuFacts(current: screen, signedIn: nil, notificationsAsk: true,
                                                location: .show(.ask)),
                events: EventLog.shared.entries,
                onJump: { target in
                    devMenuOpen = false
                    Task { await jumpFromDevMenu(to: target) }
                },
                onTestServer: { target in
                    devMenuOpen = false
                    startDevCheckIn(at: target)
                },
                // The menu stays open under the cover: closing a frame returns to the States list, so
                // frame after frame can be looked at without reopening it. Android does the same.
                // Date 05's frames open live instead (`startDevDate`): a picture of a flow reads as a broken app.
                onOpenState: { state in
                    if let frame = devLiveFrame(state) {
                        devMenuOpen = false
                        startDevDate(frame)
                    } else {
                        devState = state
                    }
                },
                onClearEvents: { EventLog.shared.clear() },
                onHideTab: {
                    devTabHidden = true
                    devMenuOpen = false
                },
                onClose: { devMenuOpen = false },
                onPremium: { search.setPremium($0) },
                onDateAction: { action in
                    devMenuOpen = false
                    let store = dateStore
                    Task {
                        switch action {
                        case .createIn180: _ = await store.createTestDate(minutes: 180)
                        case .createIn60: _ = await store.createTestDate(minutes: 60)
                        case .message: _ = await store.messageFromMatch(reason: .runningLate, body: DateSamples.unread.body ?? "")
                        case .matchCantMakeIt: _ = await store.messageFromMatch(reason: .cantMakeIt, body: ChatSamples.matchCantMakeIt)
                        case .matchCallsOff: _ = await store.partnerCallsOff()
                        case .matchAgreesCallOff: _ = await store.partnerAnswersCallOff(.agree)
                        case .matchKeepsCallOff: _ = await store.partnerAnswersCallOff(.keep)
                        case .expireCallOff: _ = await store.expireCallOff()
                        case .partnerChecksIn: _ = await store.partnerChecksIn()
                        case .matchSuggestsTime: _ = await store.matchSuggests()
                        case .matchKeeps: _ = await store.matchKeeps()
                        case .matchAgrees: _ = await store.matchAgrees()
                        case .expireSuggestions: _ = await store.expireSuggestions()
                        case .partnerCancels: _ = await store.partnerCancels()
                        case .partnerEndsMet: _ = await store.partnerEnds(reason: .met)
                        case .partnerEndsNoShow: _ = await store.partnerEnds(reason: .partnerNoShow)
                        case .partnerEndsUncomfortable: _ = await store.partnerEnds(reason: .uncomfortable)
                        case .timesOut: _ = await store.timesOut()
                        case .accountGone: _ = await store.accountGone()
                        case .deleteAccount:
                            // Only while the server says a date is on (an ended one stays held here until it is seen), so the
                            // menu can never delete a test account for real. The demo date has
                            // no server behind it, so its answer is the refusal itself.
                            guard let on = dateModel.state.date else { break }
                            if devDate != nil { dateStillOnWith = on.match.name }
                            else if activeDate(await dateStore.active(zone: TimeZone.current.identifier)) != nil,
                                    case .dateStillOn(let name) = await requestAccountDeletion(api: APIAccess.client) { dateStillOnWith = name }
                        case .end: _ = await store.endTestDate()
                        }
                        // The Date screen's own read shows the result: a new date or message lands in place,
                        // an ended one leaves, and a called-off one shows J.
                        if action == .createIn180 || action == .createIn60 { dateModel.outcomeShown() }
                        dateModel.foreground()
                        if action != .end { toDate() }
                    }
                }
            )
            // Read each time the menu opens: a sign-in or a session end since last time changes
            // which screens can be reached, and a permission answered changes which are skipped.
            .task { await readDevFacts() }
        } else if !devTabHidden {
            DevTab(demo: devPreview) { devMenuOpen = true }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
        }
    }

    private func readDevFacts() async {
        let signedIn = await APIAccess.tokens.refreshToken() != nil
        let notificationStatus = await notificationAccess.read()
        let locationStatus = await CLLocationAccess().read()
        devFacts = DevMenuFacts(current: screen, signedIn: signedIn,
                                notificationsAsk: shouldShowAsk(notificationStatus),
                                location: locationArrival(locationStatus), premium: search.state.premium, demo: devPreview)
    }

    /// A jump, through the SAME ways in the walk and the resume use — "behave like real":
    /// notifications through `afterMedia`'s skip guard, location through its arrival matrix,
    /// Embrace 2 through its push (which is what may play the confetti).
    private func jumpFromDevMenu(to target: FlowScreen) async {
        // Leave whatever is on screen the way the walk would, so the next showing of any screen is
        // a new view: a jump back onto the same step must arrive again.
        location.left()
        details.leftElsewhere()
        picks.leftElsewhere()
        notifications.left()
        reachability.left()
        checkIn.leftElsewhere()
        // A jump INTO a Check-In step begins a flow there, as the walk would have: pre-filled from
        // the server, availability and the uplift empty.
        if target.isCheckInStep { checkIn.beginFlow(previewStep: devPreview ? target.checkInStep : nil) }
        switch target {
        case .profileNotifications: go(to: await afterMedia())
        case .profileLocation: await enterLocation()
        case .profileEmbraceDetails: pushEmbraceDetails()
        default: go(to: target)
        }
        // "Everything already entered, still present" — the resume's rule, for a jump into the
        // basics: the name and email come from the account, as on a relaunch.
        if target.devSection == .basics, let progress = await progressRepo.fetch() {
            if firstName.isEmpty { firstName = progress.displayName ?? "" }
            // Both copies, as the resume sets them: the field reads `email`, the send `basics.email`.
            if email.isEmpty {
                email = progress.email ?? ""
                basics.email = email
            }
        }
    }
    #endif

    @ViewBuilder private var emailDevStrip: some View {
        if showDevStrip, let devCode = basics.devCode, screen == .profileVerifyEmail {
            HStack(spacing: Spacing.sm) {
                Text("TEST BUILD")
                    .font(F.manrope(9, .bold))
                    .tracking(0.7)
                    .foregroundColor(Color(hex: 0xFFAE8F))
                Text("the code is \(devCode)")
                    .font(F.manrope(11, .medium))
                    .foregroundColor(.white)
            }
            .padding(.horizontal, Spacing.xl)
            .padding(.vertical, 5)
            .background(Capsule().fill(Color(hex: 0x1D1129).opacity(0.90)))
            .padding(.top, Spacing.xs)
        }
    }

    /// THE NAVIGATIONSTACK (AppRoute.swift): the existing flow is its root, the navigation bar
    /// hidden so nothing about the flow changes. Search's drill-downs are pushed onto `navPath`.
    var body: some View {
        NavigationStack(path: navPath) {
            flow.toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: AppRoute.self) { route in
                    switch route {
                    case .searchProfile: openedProfile
                    case .locationGate: gateOverProfile
                    case .dateProfile: readOnlyProfile
                    case .chatTutorial: chatTutorialView
                    case .chat(let entry): chatView(entry)
                    case .dateEnded(let outcome, let photoURL): dateEndedView(outcome, photoURL: photoURL)
                    case .partnerEnded(let dateId, let name, let screen, let photoURL, let meetAt, let metConfirmed, let endCase):
                        partnerEndedView(dateId: dateId, name: name, screen: screen, photoURL: photoURL, meetAt: meetAt,
                                         metConfirmed: metConfirmed, endCase: endCase)
                    case .changePicker: changePickerView
                    }
                }
        }
        .dateStillOnAlert($dateStillOnWith)
        .onChange(of: search.state.opened) { _, now in
            if let now { heldOpened = now } else { locationGate.backToProfile() }
        }
        .onChange(of: locationGate.ui.blocked) { _, now in
            if let now { heldGate = now }
        }
        .onChange(of: dateProfileModel.state) { _, now in
            if let now { heldDateProfile = now }
        }
        // A DATE MADE FROM SEARCH (SHOWUP-193): a like the server answered `matched`, or a won Confirm.
        // Only a rise: a new account's model starts again at 0, which is not a date.
        // An older end still held (its `seen` never reached the server) must not cover the new date: it is dropped here and
        // the server tells it again once no date is on.
        .onChange(of: search.datesMade) { old, new in
            guard new > old else { return }
            dateModel.outcomeShown()
            toDate()
        }
        // The profile closed onto its list: the pop runs, and the list settles once it has.
        .onChange(of: search.state.opened == nil) { _, closed in
            guard closed else { return }
            listSettled = false
            Task {
                try? await Task.sleep(nanoseconds: UInt64((Motion.screen + 0.08) * 1_000_000_000))
                listSettled = true
            }
        }
    }

    private var flow: some View {
        ZStack(alignment: .top) {
            Group {
                // Exhaustive on purpose. ShowUpEveryTime used to be the `default:` branch, which
                // meant any unexpected value rendered card 6; every screen is named now and the
                // compiler fails if one is added and not handled here.
                switch screen {
                // Welcome & sign-up (SHOWUP-140/142/143/144) runs before the tutorial,
                // which is the real order: you sign up, then you are shown how it works.
                // SignUpFlowView owns every step and every piece of state inside it.
                // SHOWUP-146, the whole ticket in one line: the tutorial for a new account,
                // straight into the app for a returning member.
                case .signUp: SignUpFlowView(onFinished: { o in
                    beginNewAccount()
                    Task { await permissions.accountChanged() }
                    outcomeRaw = o.storageKey
                    go(to: showsTutorial(o) ? .tutorialWelcome : .home)
                }, auth: phoneAuth, epoch: epoch, sessionEnded: sessionNotice,
                   onSessionNoticeDismissed: onSessionNoticeDismissed,
                   analytics: AppAnalytics.shared)
                case .tutorialWelcome:
                    WelcomeView(onContinue: { go(to: .meetInRealLife) }, analytics: AppAnalytics.shared)
                case .meetInRealLife:
                    MeetInRealLifeView(onNext: { go(to: .matchOnAvailability) }, analytics: AppAnalytics.shared)
                case .matchOnAvailability:
                    MatchOnAvailabilityView(onNext: { go(to: .matchMeansMeet) },
                                            onBack: { go(to: .meetInRealLife) },
                                            analytics: AppAnalytics.shared)
                case .matchMeansMeet:
                    MatchMeansMeetView(onNext: { go(to: .thirtyMinutes) },
                                       onBack: { go(to: .matchOnAvailability) },
                                       analytics: AppAnalytics.shared)
                case .thirtyMinutes:
                    ThirtyMinutesView(onNext: { go(to: .showUpEveryTime) },
                                      onBack: { go(to: .matchMeansMeet) },
                                      analytics: AppAnalytics.shared)
                case .showUpEveryTime: ShowUpEveryTimeView(
                    // SHOWUP-146 sent the tutorial's far end straight to the app. Profile creation
                    // now sits between the two, which is the real order.
                    onFinish: { go(to: .profileName) },
                    onBack: { go(to: .thirtyMinutes) },
                    analytics: AppAnalytics.shared)
                // SHOWUP-150. No back: profile creation is mandatory once entered.
                case .profileName:
                    ProfileNameView(value: $firstName,
                                    onContinue: { name in
                                        basics.nameAccepted(name)
                                        go(to: .profileEmail)
                                    },
                                    onEmptySubmit: { basics.nameRefused() })
                        .onAppear { basics.arrived(.name, referrer: profileScreen(of: cameFrom)) }
                case .profileEmail:
                    // Continue SENDS the code and only advances once the server has accepted it.
                    // Navigating first would put the user on a screen waiting for a code that was
                    // never dispatched.
                    // Argument order follows the declaration, which Swift requires and
                    // audit/check-swift-arg-order.py enforces ahead of the compiler.
                    ProfileEmailView(value: $email,
                                     // The row reports in BOTH directions; the stored value is the
                                     // same scene key it always was.
                                     consent: Binding(get: { marketingConsent },
                                                      set: {
                                                          marketingConsent = $0
                                                          basics.marketingConsentChanged($0)
                                                      }),
                                     onContinue: { address in
                                         basics.email = address
                                         basics.sendCode { go(to: .profileVerifyEmail) }
                                     },
                                     onBack: { go(to: .profileName) },
                                     onSubmitRefused: { basics.emailRefused(empty: $0) },
                                     serverError: basics.emailInUse
                                        ? EmailCopy.alreadyInUseProposed
                                        : (basics.transportFailed ? EmailCopy.sendFailedProposed : nil))
                        .onAppear { basics.arrived(.email, referrer: profileScreen(of: cameFrom)) }

                case .profileVerifyEmail:
                    // Every number on this screen is the server's: the cooldown counts down to
                    // `resendAvailableAt`, expiry compares against `expiresAt`, and the attempt
                    // cap is raised to the cap by a 401 that says so.
                    ProfileVerifyEmailView(
                        email: basics.email.isEmpty ? email : basics.email,
                        digits: Binding(get: { basics.codeDigits },
                                        set: { basics.codeDigits = $0 }),
                        state: basics.failure,
                        cooldownSeconds: basics.cooldownSeconds,
                        busy: basics.busy,
                        onVerify: { basics.verify { go(to: .profileDob) } },
                        onResend: { basics.resendCode() },
                        // Both exits are the same journey: back to the email step, address kept.
                        onChangeEmail: { go(to: .profileEmail) },
                        onBack: { go(to: .profileEmail) })
                    .onAppear { basics.arrived(.emailVerify, referrer: profileScreen(of: cameFrom)) }

                case .profileDob:
                    // Continue writes the date AND the visibility choice in one PATCH and only
                    // advances when the server has stored them. Back does not re-send or
                    // re-verify anything — the code screen is already satisfied.
                    ProfileDobView(
                        // THROUGH THE MODEL'S METHODS, so typing and ticking report; the restore
                        // below assigns the properties directly and reports nothing.
                        value: Binding(get: { basics.dob },
                                       set: { basics.dobTyped($0); dobStored = $0 }),
                        hideAge: Binding(get: { basics.hideAge },
                                         set: { basics.hideAgeToggled($0); hideAgeStored = $0 }),
                        attempted: basics.dobAttempted,
                        busy: basics.busy,
                        serverRejectedAge: basics.serverRejectedAge,
                        onContinue: { age, iso in
                            basics.saveDateOfBirth(iso: iso, age: age) { go(to: .profileEmbrace) }
                        },
                        onRefused: { basics.dobRefused() },
                        onEdit: { basics.dob = ""; basics.dobAttempted = false; dobStored = "" },
                        onBack: { go(to: .profileVerifyEmail) })
                    // Restore what a rotation would otherwise have dropped.
                    .onAppear {
                        if basics.dob.isEmpty { basics.dob = dobStored }
                        basics.hideAge = hideAgeStored
                        // After the restore, so a date already entered is the baseline rather than
                        // a transition.
                        basics.arrived(.dob, referrer: profileScreen(of: cameFrom))
                    }
                case .profileEmbrace:
                    // SHOWUP-155. The bridge out of "The basics". No header, no progress bar, no
                    // back — the absences are the design. Its one exit is forward.
                    ProfileEmbraceView(
                        firstName: firstName,
                        onContinue: { go(to: .profilePhotos) })
                    .onAppear { basics.embraceArrived(referrer: profileScreen(of: cameFrom)) }

                case .profilePhotos:
                    // SHOWUP-156. Every state here is real: uploads run, report their own progress
                    // and can fail, and the count only moves when one is confirmed. The picker,
                    // the camera UI and the permission alert are the OS's, and none of them is
                    // drawn here.
                    ProfilePhotosView(
                        state: photos.grid,
                        library: photos.library,
                        camera: photos.camera,
                        sheetOpen: photos.sheetOpen,
                        onBack: { go(to: .profileEmbrace) },
                        onSlotTap: { photos.tapSlot($0) },
                        onRemove: { photos.remove($0) },
                        onRetry: { photos.retry($0) },
                        onRevealOptional: { photos.revealOptional() },
                        onReorder: { from, to in photos.reorder(from: from, to: to) },
                        onChooseLibrary: { pickerSource = .library; photos.dismissSheet() },
                        onChooseCamera: { pickerSource = .camera; photos.dismissSheet() },
                        onCameraSettings: { openAppSettings() },
                        onDismissSheet: { photos.dismissSheet() },
                        onOpenSettings: { openAppSettings() },
                        onContinue: { go(to: .profilePrompts) },
                        onRefused: { photos.continueRefused() })
                        // RE-READ THE PERMISSION STATUS ON EVERY FOREGROUND. The most common bug
                        // on this screen is a user who granted access in Settings returning to the
                        // blocked card, and becoming active again is the only moment to notice.
                        .onAppear {
                            photos.arrived(referrer: profileScreen(of: cameFrom))
                            photos.refreshAccess()
                            // Reads what the account already holds. Without it the grid started
                            // empty on every launch, and an account at the server's six-photo
                            // limit answered the next upload with a 400 the slot could only
                            // render as `Upload failed`.
                            photos.load()
                        }
                        .onChange(of: scenePhase) { _, phase in
                            if phase == .active { photos.refreshAccess() }
                        }
                        .sheet(isPresented: Binding(
                            get: { pickerSource != nil },
                            set: { if !$0 { pickerSource = nil } }
                        )) {
                            if pickerSource == .camera {
                                SystemCameraPicker { picked in
                                    if let picked { photos.picked(picked, source: .camera) }
                                    pickerSource = nil
                                }
                                .ignoresSafeArea()
                            } else {
                                SystemPhotoPicker { picked in
                                    if let picked { photos.picked(picked, source: .library) }
                                    pickerSource = nil
                                }
                                .ignoresSafeArea()
                            }
                        }

                case .profilePrompts:
                    // SHOWUP-158. Two sheets, one screen, and every transition between them is a
                    // change to the one stored value.
                    promptsScreen

                case .profileNotifications:
                    notificationsScreen

                case .profileReachability:
                    // SHOWUP-163. The deactivation confirm is NOT its own FlowScreen -- §11 says
                    // it "has no entry point of its own and is not a separate screen", so it is a
                    // state of this position rather than a place the router can send anyone.
                    reachabilityScreen

                case .profileMedia:
                    // SHOWUP-161. One position in the flow, two surfaces: the media screen, and the
                    // full-bleed viewfinder that replaces it while a take is running. The
                    // viewfinder is NOT its own FlowScreen — it has no entry point of its own and
                    // no way back except Cancel, so it is a state of this step rather than a place
                    // the router can send anyone.
                    mediaScreen

                case .profileLocation:
                    // SHOWUP-165. A, B and C are states of this position, never separate screens.
                    locationScreen

                case .profileEmbraceDetails:
                    // SHOWUP-166. The second bridge: no header, no progress bar, no back.
                    embraceDetailsScreen

                // "Share some details", steps 1 to 7 (SHOWUP-167 to SHOWUP-173).
                case .profileHeight: heightScreen
                case .profileGender: choiceScreen(.gender, next: .profileOrientation, previous: .profileHeight)
                case .profileOrientation:
                    choiceScreen(.orientation, next: .profileDatingLanguage, previous: .profileGender)
                case .profileDatingLanguage: datingLanguageScreen
                case .profileEducation:
                    choiceScreen(.education, next: .profileReligion, previous: .profileDatingLanguage)
                case .profileReligion:
                    choiceScreen(.religion, next: .profilePolitics, previous: .profileEducation)
                case .profilePolitics:
                    choiceScreen(.politics, next: .profileInterests, previous: .profileReligion)

                // "Share some details", steps 8 to 10 (SHOWUP-174 to SHOWUP-176).
                case .profileInterests: interestsScreen
                case .profileLifeNow:
                    lifeScreen(.lifeNow, previous: .profileInterests, exit: { go(to: .profileLifeAhead) })
                case .profileLifeAhead:
                    // THE END OF PROFILE CREATION, by either exit: the 48hrs Check-In intro (Check-In
                    // 01), with a new flow begun behind it.
                    lifeScreen(.lifeAhead, previous: .profileLifeNow, exit: {
                        checkIn.beginFlow()
                        go(to: .checkInIntro)
                    })

                // The 48hrs Check-In (SHOWUP-178 to SHOWUP-183).
                case .checkInGate, .checkInIntro, .checkInToday, .checkInTomorrow, .checkInMotivation,
                     .checkInVibe, .checkInFilters, .checkInUplift, .checkInSearch, .searchFilters, .likesReceived,
                     .checkInSettings:
                    checkInScreen(screen)

                case .date:
                    dateScreen

                case .home:
                    HomePlaceholderView(outcome: outcome, onStartOver: { go(to: .signUp) })
                }
            }
            // .id is what makes SwiftUI treat each card as a distinct view and therefore run the
            // insertion/removal pair. Without it the switch mutates one view in place and nothing
            // transitions.
            .id(screen.rawValue)
            .transition(transition)

            emailDevStrip

            #if DEBUG
            devOverlay
            devStateHost
            #endif
        }
        // Moving past sign-up ends the notice: it describes why the user is HERE.
        .onChange(of: screenRaw) { _, _ in
            if screen != .signUp { onSessionNoticeDismissed() }
        }
        // The reconciler's launch read, then one per return from the background.
        .task { await permissions.onStart(inFlow: screen.isProfileCreation) }
        // The gate's first read, before the Search tab can draw (SHOWUP-188).
        .task {
            locationGate.attach(locationHost)
            await locationGate.refresh()
        }
        // EVERY DATE READ GOES THROUGH I'M HERE'S ONE STATE (the chat binds its own reads while it is up); another date
        // held makes another model.
        .onChange(of: dateModel.state.date, initial: true) { _, read in bindImHere(read) }
        // The date ended or went away: every sheet closes and nothing more is sent.
        .onChange(of: dateModel.state.left || dateModel.state.ended != nil, initial: true) { _, over in
            if over { imHereModel?.dateGone() }
        }
        // THE 5 s RE-READ follows the app in front, the Date screen and I'm here's own sheets.
        .onChange(of: imHereLive, initial: true) { _, _ in applyImHereLive() }
        // MATCH MATE: the clock follows the app in front; the date ended or went away takes its deck with it; another
        // date held makes another model.
        .onChange(of: scenePhase, initial: true) { _, phase in matchMateModel?.onForeground(isForeground(phase)) }
        .onChange(of: dateModel.state.date?.id, initial: true) { _, _ in syncMatchMate() }
        .onChange(of: dateModel.state.left || dateModel.state.ended != nil, initial: true) { _, over in
            if over { matchMateModel?.dateGone() }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .background:
                leftForBackground = true
            case .active:
                let outside = leftForBackground
                leftForBackground = false
                // Over whichever screen it sits (the Date screen or the chat): Precise turned on in Settings retires A.
                imHereModel?.foregrounded()
                let inFlow = screen.isProfileCreation
                Task {
                    if outside {
                        // Location turned on in Settings lifts the gate; a new reason swaps it.
                        await locationGate.refresh()
                        await permissions.onStart(inFlow: inFlow)
                    } else {
                        // Our own permission sheet's answer: permission_result's act, never this event.
                        await permissions.absorbOwnAnswer()
                    }
                }
            default:
                break
            }
        }
        // THE CHECK-IN IS RE-READ ON EVERY FOREGROUND, and its clock re-evaluated: "read on every
        // foreground", and "a slot that has started disappears from the grid and from the
        // selection, silently". Only while a Check-In screen is shown -- elsewhere nothing reads it,
        // and a signed-out launch must not send an authenticated request.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active && screen.isCheckIn {
                checkIn.evaluateClock()
                checkIn.refresh()
                // The plan as well as the count: it decides where the Likes tab goes.
                search.foregrounded()
                checkForDate()
            }
        }
        // THE DATE SCREEN RE-READS ON EVERY FOREGROUND (SHOWUP-193): an agreed change of time or place
        // lands in place, and a date that ended elsewhere leaves.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active && (screen == .date || screen == .checkInSettings) { dateModel.foreground() }
        }
        // A DATE'S END REACHES WHATEVER IS UP (SHOWUP-218, 219): the date is read every 15 s, see `dateIsWatched`.
        // Keyed on the model too: a model made while the screen is up (another account, a demo date) starts its own read.
        .onChange(of: dateIsWatched ? ObjectIdentifier(dateModel) : nil, initial: true) { _, watched in
            dateModel.onScreen(watched != nil)
        }
        // The Date screen routes its own ends, also under what it opened over itself. In Settings it is not there, so this
        // does, for the ends that replace whatever is up (Dates 08, 09, 12): the others wait for the Date screen.
        .onChange(of: dateModel.state.ended) { _, ended in
            guard screen == .checkInSettings, let ended, case .partnerEnded = endedRoute(ended) else { return }
            routeEnded(ended, from: nil)
        }
        // SEARCH, LEFT FOR ANOTHER APP AND COME BACK TO. Backgrounding is the profile leaving the
        // screen: its card view reported with the dwell it had, its voice note or video stopped. The
        // return starts a new dwell -- only a return from the background, as Android's ON_START is:
        // Control Center, a Face ID sheet or a call banner pass through `.inactive` without the
        // profile ever leaving, and restarting the dwell there would zero `dwell_ms`.
        .onChange(of: scenePhase) { _, phase in
            // The Likes tab too: going to the background sends a decline waiting out its Undo.
            guard screen == .checkInSearch || screen == .likesReceived else { return }
            // A Search tab the gate blocks has no visit to leave or resume (SHOWUP-188).
            let blocked = screen == .checkInSearch && locationGate.ui.blocked != nil
            switch phase {
            case .background:
                searchLeftForBackground = true
                if !blocked { search.leave() }
            case .active:
                if searchLeftForBackground {
                    // THE GATE FIRST: a Search tab that comes back blocked must not resume a profile
                    // the gate is about to replace.
                    Task {
                        await locationGate.refresh()
                        if screen != .checkInSearch || locationGate.ui.blocked == nil { search.resume() }
                    }
                }
                searchLeftForBackground = false
            default: break
            }
        }
        // THE SEARCH TAB FOLLOWS THE SERVER (`checkInTabTarget`).
        .onChange(of: checkInTabTarget(screen: screen, active: checkIn.state.server?.active)) { _, target in
            if let target { go(to: target) }
        }
        // ── resuming a half-finished profile (flow rule 4a) ─────────────────
        //
        // "On launch, an account with an incomplete profile routes straight to its last incomplete
        // step, with everything already entered still present."
        //
        // RESUMING IS SILENT. No prompt, no toast, no "welcome back" — the user lands on the step,
        // and a resumed step behaves like a freshly reached one, which is why nothing here sets an
        // error or an attempted flag.
        //
        // Once per launch, and only while the screen is still the flow's entry point: a user who
        // has already walked somewhere must not be yanked back by a late answer.
        .task {
            guard !resumeChecked else { return }
            resumeChecked = true
            guard let progress = await progressRepo.fetch() else { return }
            guard screen == .signUp else { return }
            // A FINISHED PROFILE OPENS ON THE SEARCH TAB (Check-In 01): the gate until a Check-In is
            // active, unlocked Search after. Read before deciding -- and an unreachable server is
            // the gate, because date search must never open on a guess.
            var finished: FlowScreen?
            if resumePoint(progress) == .done {
                // AN ACTIVE DATE COMES FIRST (SHOWUP-193): it locks Search anyway, so it is read before
                // the Check-In, and the Check-In only when there is none. The read seeds the Date
                // screen, which then draws at once instead of reading again into a blank frame.
                let read = await dateStore.active(zone: TimeZone.current.identifier)
                var checkInActive: Bool?
                if let found = activeDate(read) {
                    dateModel.seed(found)
                } else {
                    checkInActive = await checkIn.read()?.active
                }
                finished = launchTarget(date: read, checkInActive: checkInActive)
                // The read took time: a user who has walked somewhere meanwhile stays there.
                guard screen == .signUp else { return }
            }
            // Everything already entered, still present.
            firstName = progress.displayName ?? ""
            // BOTH copies: the email field reads the scene-stored `email`, the code send reads
            // `basics.email`. Until 11 October 2026 only the second was set, so a resume onto the
            // email step showed an empty field on iOS while Android filled it.
            email = progress.email ?? ""
            basics.email = progress.email ?? ""
            switch resumePoint(progress) {
            case .name: go(to: .profileName)
            case .email: go(to: .profileEmail)
            case .verifyEmail: go(to: .profileVerifyEmail)
            case .dob: go(to: .profileDob)
            // NEVER the bridge. SHOWUP-155: "relaunching lands on photos and not on this bridge" —
            // it is a beat on the forward walk, not a place to return to.
            case .photos: go(to: .profilePhotos)
            case .prompts: go(to: .profilePrompts)
            // PAST PROMPTS, FROM THE STORED POSITION (SHOWUP-165). Each routes exactly as the
            // forward walk does: notifications through `afterMedia`, location through its matrix.
            case .media: go(to: .profileMedia)
            case .notifications: go(to: await afterMedia())
            case .reachability: go(to: .profileReachability)
            case .location: await enterLocation()
            case .height: go(to: .profileHeight)
            case .gender: go(to: .profileGender)
            case .orientation: go(to: .profileOrientation)
            case .datingLanguage: go(to: .profileDatingLanguage)
            case .education: go(to: .profileEducation)
            case .religion: go(to: .profileReligion)
            case .politics: go(to: .profilePolitics)
            // Steps 8 to 10 pre-fill from the same read, started now, before the arrival asks.
            case .interests: go(to: .profileInterests); picks.preload()
            case .lifeNow: go(to: .profileLifeNow); picks.preload()
            case .lifeAhead: go(to: .profileLifeAhead); picks.preload()
            case .done: go(to: finished ?? .checkInGate)
            }
            // A resume onto a detail step pre-fills the saved value: start the read now.
            details.preload()
        }
    }
}

/// Demo driver for SHOWUP-144, so the ten states can be walked without a backend.
///
/// **Scaffolding, not product.** The real screen is `ConnectAccountView`, which is pure: it takes a
/// state and renders it. This host fakes the round trip that a provider SDK and our link-identity
/// endpoint would drive, and it deliberately cycles through a different ending on each attempt —
/// success, cancel, network error, declined, conflict — so a reviewer can reach every branch by
/// tapping the same button five times instead of needing five broken accounts.
struct ConnectFlowHost: View {
    let onDone: (ConnectExit) -> Void
    /// Opens a legal document.
    ///
    /// This screen carries "By continuing you agree to our Terms and Privacy Policy", and both are
    /// real links -- SHOWUP-144 lists a click event for each. Without this they fell back to the
    /// view's empty defaults: tappable, doing nothing, reporting nothing.
    var onOpenLegal: (String) -> Void = { _ in }
    /// SHOWUP-144's twelve events are reported from here rather than from the view, because this
    /// owns the state transitions -- and several of the events ARE transitions rather than taps:
    /// link succeeded, link failed, linking timeout, conflict raised.
    ///
    /// This host is scaffolding for provider SDKs that do not exist yet. When they arrive the
    /// transitions move with them and these calls move too; the names and properties do not.
    var analytics: any AnalyticsTracking = NoOpAnalytics()

    @State private var state: ConnectState = .idle
    @State private var provider: AuthMethod = .apple
    @State private var kind: ErrorKind = .network
    @State private var attempt = 0
    /// "repeat conflicts in one session" is a named event in SHOWUP-144, so the count is kept: the
    /// second conflict is a different signal from the first.
    @State private var conflicts = 0

    private func track(_ pair: (String, [String: any Sendable])) {
        analytics.track(pair.0, properties: pair.1)
    }
    private var providerName: String { String(describing: provider) }

    var body: some View {
        ConnectAccountView(
            state: state,
            provider: provider,
            kind: kind,
            onSelect: { m in
                track(SignUpAnalytics.provider(
                    SignUpAnalytics.providerTapped, String(describing: m)))
                provider = m
                Task { await run() }
            },
            // SHOWUP-146 needs to tell these three apart, so the host reports which one
            // happened rather than collapsing them into a bare "done".
            onSkip: {
                analytics.track(SignUpAnalytics.skipTapped, properties: [:])
                onDone(.skipped)
            },
            onContinue: { onDone(.connected) },
            // The 8s cap firing is a real transition, not a demo shortcut.
            onLinkingTimeout: {
                // The 8-second cap in SHOWUP-144. Reported separately from link_failed even though
                // it lands on the same state: a timeout and a refusal are different problems.
                track(SignUpAnalytics.provider(SignUpAnalytics.linkingTimeout, providerName))
                kind = .network
                state = .error
            },
            onResolveConflict: { _ in
                track(SignUpAnalytics.provider(
                    SignUpAnalytics.conflictResolveTapped, providerName))
                onDone(.resolvedConflict)
            },
            onUseDifferentAccount: {
                analytics.track(
                    SignUpAnalytics.conflictDifferentAccountTapped, properties: [:])
                state = .idle
            },
            onTerms: {
                track(SignUpAnalytics.legalLinkTapped(
                    SignUpAnalytics.Legal.terms, screenId: SignUpAnalytics.ScreenId.connectSSO))
                onOpenLegal("Terms & Conditions")
            },
            onPrivacy: {
                track(SignUpAnalytics.legalLinkTapped(
                    SignUpAnalytics.Legal.privacy, screenId: SignUpAnalytics.ScreenId.connectSSO))
                onOpenLegal("Privacy Policy")
            }
        )
    }

    private func run() async {
        state = .tapped
        try? await Task.sleep(nanoseconds: 500_000_000)
        state = .handoff
        try? await Task.sleep(nanoseconds: 1_400_000_000)

        defer { attempt += 1 }
        switch attempt % 5 {
        case 0:
            state = .linking
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            state = .success
            track(SignUpAnalytics.provider(SignUpAnalytics.linkSucceeded, providerName))
        case 1:
            // The user closed the provider sheet before it finished. Distinct from an error: no
            // failure happened, they changed their mind.
            state = .cancelled
            track(SignUpAnalytics.provider(SignUpAnalytics.sheetDismissed, providerName))
        case 2:
            kind = .network
            state = .error
            track(SignUpAnalytics.linkFailed(provider: providerName, kind: "network"))
        case 3:
            kind = .declined
            state = .error
            track(SignUpAnalytics.linkFailed(provider: providerName, kind: "declined"))
        default:
            state = .linking
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            state = .conflict
            conflicts += 1
            track(SignUpAnalytics.provider(SignUpAnalytics.conflictRaised, providerName))
            // Reported IN ADDITION to conflict_raised, not instead of it, so the plain count of
            // conflicts stays correct.
            if conflicts > 1 {
                track(SignUpAnalytics.conflictRepeated(
                    count: conflicts, provider: providerName))
            }
        }
    }
}
