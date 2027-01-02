package com.showup.dev

import com.showup.change.ChangeSamples
import com.showup.chat.ChatUpdateSamples
import com.showup.date.cancel.CancelSamples
import com.showup.date.end.DateEndSamples
import com.showup.profile.LocationArrival
import com.showup.welcome.FlowScreen

/*
 * The developer menu's rules, as plain functions: which section a screen sits in, what it is
 * called, whether it needs an account, and where a jump to it really lands. No UI here, so every
 * rule is tested on the JVM (DevJumpTest).
 *
 * Debug builds only: nothing outside `DevMenu` calls these, and `DevMenu` is reached only behind
 * `BuildConfig.DEBUG`, so R8 drops all of it from a release build.
 */

/** The menu's groups, in flow order -- the same groups the flow itself has. */
enum class DevSection(val title: String) {
    SignUp("Sign-up"),
    Tutorial("Tutorial"),
    Basics("The basics"),
    RealYou("The real you"),
    Reachable("Reachability and location"),
    Details("Share some details"),
    CheckIn("48hrs Check-In"),
    Date("The date"),
    Home("Home"),
}

/**
 * Where a screen sits in the menu.
 *
 * EXHAUSTIVE ON PURPOSE. A screen added to [FlowScreen] does not compile until it has a section
 * here, which is what makes "new screens show up in the list automatically" true: the list is
 * [FlowScreen.entries], and this is the one decision a new screen forces.
 */
fun FlowScreen.devSection(): DevSection = when (this) {
    FlowScreen.SignUp -> DevSection.SignUp
    FlowScreen.TutorialWelcome,
    FlowScreen.MeetInRealLife,
    FlowScreen.MatchOnAvailability,
    FlowScreen.MatchMeansMeet,
    FlowScreen.ThirtyMinutes,
    FlowScreen.ShowUpEveryTime,
    -> DevSection.Tutorial
    FlowScreen.ProfileName,
    FlowScreen.ProfileEmail,
    FlowScreen.ProfileVerifyEmail,
    FlowScreen.ProfileDob,
    FlowScreen.ProfileEmbrace,
    -> DevSection.Basics
    FlowScreen.ProfilePhotos,
    FlowScreen.ProfilePrompts,
    FlowScreen.ProfileMedia,
    -> DevSection.RealYou
    FlowScreen.ProfileNotifications,
    FlowScreen.ProfileReachability,
    FlowScreen.ProfileLocation,
    -> DevSection.Reachable
    FlowScreen.ProfileEmbraceDetails,
    FlowScreen.ProfileHeight,
    FlowScreen.ProfileGender,
    FlowScreen.ProfileOrientation,
    FlowScreen.ProfileDatingLanguage,
    FlowScreen.ProfileEducation,
    FlowScreen.ProfileReligion,
    FlowScreen.ProfilePolitics,
    FlowScreen.ProfileInterests,
    FlowScreen.ProfileLifeNow,
    FlowScreen.ProfileLifeAhead,
    -> DevSection.Details
    FlowScreen.CheckInGate,
    FlowScreen.CheckInIntro,
    FlowScreen.CheckInToday,
    FlowScreen.CheckInTomorrow,
    FlowScreen.CheckInMotivation,
    FlowScreen.CheckInVibe,
    FlowScreen.CheckInFilters,
    FlowScreen.CheckInUplift,
    FlowScreen.CheckInSearch,
    FlowScreen.SearchFilters,
    FlowScreen.LikesReceived,
    FlowScreen.CheckInSettings,
    -> DevSection.CheckIn
    FlowScreen.Date -> DevSection.Date
    FlowScreen.Home -> DevSection.Home
}

/** The name a person would use for a screen. Exhaustive for the same reason as [devSection]. */
fun FlowScreen.devLabel(): String = when (this) {
    FlowScreen.SignUp -> "Startup (create account / log in)"
    FlowScreen.TutorialWelcome -> "1 · Welcome"
    FlowScreen.MeetInRealLife -> "2 · Meet in real life"
    FlowScreen.MatchOnAvailability -> "3 · Match on availability"
    FlowScreen.MatchMeansMeet -> "4 · A match means a meet"
    FlowScreen.ThirtyMinutes -> "5 · Thirty minutes"
    FlowScreen.ShowUpEveryTime -> "6 · Show up every time"
    FlowScreen.ProfileName -> "First name"
    FlowScreen.ProfileEmail -> "Email"
    FlowScreen.ProfileVerifyEmail -> "Verify email (code)"
    FlowScreen.ProfileDob -> "Date of birth"
    FlowScreen.ProfileEmbrace -> "Bridge into The real you"
    FlowScreen.ProfilePhotos -> "Photos"
    FlowScreen.ProfilePrompts -> "Prompts"
    FlowScreen.ProfileMedia -> "Video and voice"
    FlowScreen.ProfileNotifications -> "Notifications ask"
    FlowScreen.ProfileReachability -> "Stay reachable"
    FlowScreen.ProfileLocation -> "Location"
    FlowScreen.ProfileEmbraceDetails -> "Embrace 2 (bridge into details)"
    FlowScreen.ProfileHeight -> "Height"
    FlowScreen.ProfileGender -> "Gender"
    FlowScreen.ProfileOrientation -> "Orientation"
    FlowScreen.ProfileDatingLanguage -> "Dating language"
    FlowScreen.ProfileEducation -> "Education"
    FlowScreen.ProfileReligion -> "Religion"
    FlowScreen.ProfilePolitics -> "Politics"
    FlowScreen.ProfileInterests -> "Interests"
    FlowScreen.ProfileLifeNow -> "Life (current)"
    FlowScreen.ProfileLifeAhead -> "Future (last step)"
    FlowScreen.CheckInGate -> "Date search not available (gate)"
    FlowScreen.CheckInIntro -> "Intro"
    FlowScreen.CheckInToday -> "1 · Today"
    FlowScreen.CheckInTomorrow -> "2 · Tomorrow"
    FlowScreen.CheckInMotivation -> "3 · Motivation"
    FlowScreen.CheckInVibe -> "4 · Vibe"
    FlowScreen.CheckInFilters -> "5 · Filters"
    FlowScreen.CheckInUplift -> "6 · Uplift + Find my date"
    FlowScreen.CheckInSearch -> "Search 01 · Profile"
    FlowScreen.SearchFilters -> "Search · Filters"
    FlowScreen.LikesReceived -> "Likes tab (Premium)"
    FlowScreen.CheckInSettings -> "Settings (placeholder)"
    FlowScreen.Date -> "Date 01 · Date screen"
    FlowScreen.Home -> "Home (placeholder)"
}

/**
 * Whether the screen reads or writes the account. Signed out, every save on it fails, and a jump
 * there would only reproduce the bug the session-ended notice exists to explain.
 */
val FlowScreen.needsAccount: Boolean
    get() = when (devSection()) {
        DevSection.Basics, DevSection.RealYou, DevSection.Reachable, DevSection.Details, DevSection.CheckIn,
        DevSection.Date,
        -> true
        DevSection.SignUp, DevSection.Tutorial, DevSection.Home -> false
    }

/** Where a jump really lands. */
sealed interface DevJump {
    /** Exactly where it was asked. */
    data class Lands(val screen: FlowScreen) : DevJump

    /**
     * The app skips this screen on this phone, so the jump lands where the walk would -- "behave
     * like real", decided 8 October 2026 -- and the menu says why.
     */
    data class Skipped(val lands: FlowScreen, val why: String) : DevJump

    /** Signed out, and the screen needs an account. */
    data object NeedsLogIn : DevJump

    /**
     * A Check-In screen, signed out: it opens on the in-memory test server (DevCheckInStore) instead
     * of refusing, so the whole flow can be looked at and walked with no backend and no account.
     */
    data class TestServer(val screen: FlowScreen) : DevJump
}

/**
 * Where a jump to [target] lands, from the same facts the walk decides on.
 *
 * @param notificationsAsk `shouldShowAsk(status)` -- false on Android 12 and older, and once the
 *   status is decided, which is when media's Continue goes straight past the ask.
 * @param oldAndroid whether the phone is on Android 12 or older, only to say which of the two it was.
 * @param location `locationArrival(status)` -- the same matrix as the walk.
 */
fun devJump(
    target: FlowScreen,
    signedIn: Boolean,
    notificationsAsk: Boolean,
    oldAndroid: Boolean,
    location: LocationArrival,
): DevJump {
    if (target.devSection() == DevSection.CheckIn) return DevJump.TestServer(target)
    if (target.needsAccount && !signedIn) return DevJump.NeedsLogIn
    return when (target) {
        FlowScreen.ProfileNotifications ->
            if (notificationsAsk) {
                DevJump.Lands(target)
            } else {
                DevJump.Skipped(
                    FlowScreen.ProfileReachability,
                    if (oldAndroid) "Skipped: Android 12 and older never asks" else "Skipped: already answered on this phone",
                )
            }
        FlowScreen.ProfileLocation -> when (location) {
            LocationArrival.Skip -> DevJump.Skipped(FlowScreen.ProfileEmbraceDetails, "Skipped: location already allowed")
            is LocationArrival.Show -> DevJump.Lands(target)
        }
        else -> DevJump.Lands(target)
    }
}

/**
 * One frame a ticket names, opened directly in that exact state -- the menu's States page. No walk,
 * no account, no backend: what the fixture shows is what the spec sheet shows.
 *
 * [id] is what `CheckInGalleryActivity` (debug source set) draws; [ticket] groups the list.
 */
data class DevState(val id: String, val ticket: String, val label: String)

/** Every frame of SHOWUP-178 to 184's, 193's to 201's and 211's evidence , in ticket order -- plus the states between them. */
val DEV_STATES: List<DevState> = listOf(
    DevState("178A", "SHOWUP-178 Intro + gate", "A · Intro"),
    DevState("178B", "SHOWUP-178 Intro + gate", "B · Date search not available"),
    DevState("179A", "SHOWUP-179 Availability", "A · Today, hours picked"),
    DevState("179B", "SHOWUP-179 Availability", "B · Today empty, No hours today?"),
    DevState("179C", "SHOWUP-179 Availability", "C · Tomorrow empty, toast"),
    DevState("179D", "SHOWUP-179 Availability", "D · Tomorrow, hours picked"),
    DevState("179HIW", "SHOWUP-179 Availability", "How it works open"),
    DevState("180A", "SHOWUP-180 Motivation", "A · Nothing selected"),
    DevState("180B", "SHOWUP-180 Motivation", "B · Empty, toast"),
    DevState("180C", "SHOWUP-180 Motivation", "C · One picked"),
    DevState("181A", "SHOWUP-181 Vibe", "A · Nothing selected"),
    DevState("181B", "SHOWUP-181 Vibe", "B · Empty, toast"),
    DevState("181C", "SHOWUP-181 Vibe", "C · Three picked"),
    DevState("181D", "SHOWUP-181 Vibe", "D · Five picked, max toast"),
    DevState("181D-end", "SHOWUP-181 Vibe", "D · Scrolled to the end"),
    DevState("182A", "SHOWUP-182 Filters", "A · Pre-filled"),
    DevState("182B", "SHOWUP-182 Filters", "B · No gender, toast"),
    DevState("182C", "SHOWUP-182 Filters", "C · Narrowed"),
    DevState("183A", "SHOWUP-183 Uplift", "A · On entry, empty"),
    DevState("183B", "SHOWUP-183 Uplift", "B · Typing"),
    DevState("183C", "SHOWUP-183 Uplift", "C · Contact info, blocked"),
    DevState("183D", "SHOWUP-183 Uplift", "D · Saving"),
    DevState("183E", "SHOWUP-183 Uplift", "E · Save failed"),
    DevState("184A", "SHOWUP-184 Search profile", "A · At rest, full profile"),
    DevState("184B", "SHOWUP-184 Search profile", "B · Be sure"),
    DevState("184C", "SHOWUP-184 Search profile", "C · Optional message"),
    DevState("184D", "SHOWUP-184 Search profile", "D · Minimum content"),
    DevState("184F", "SHOWUP-184 Search profile", "F · Actions coach"),
    DevState("184-voice", "SHOWUP-184 Search profile", "Voice note playing"),
    DevState("184-viewer", "SHOWUP-184 Search profile", "Photo viewer, photo 3"),
    DevState("184-loading", "SHOWUP-184 Search profile", "Loading"),
    DevState("184-failed", "SHOWUP-184 Search profile", "Could not load (offline)"),
    DevState("184-empty", "SHOWUP-184 Search profile", "No results (proposed copy)"),
    DevState("193A", "SHOWUP-193 Date screen", "A · Announced, more than 1:30 before"),
    DevState("193B", "SHOWUP-193 Date screen", "B · Available, 1:30 or less before"),
    DevState("193C", "SHOWUP-193 Date screen", "C · Unread message waiting"),
    DevState("193D-end", "SHOWUP-193 Date screen", "D · Scrolled to the end"),
    DevState("193-profile", "SHOWUP-193 Date screen", "See full profile, read-only"),
    DevState("193-failed", "SHOWUP-193 Date screen", "Couldn't load your date"),
    DevState("194A", "SHOWUP-194 Coordinate chat", "A · Tutorial, before the first open"),
    DevState("194B", "SHOWUP-194 Coordinate chat", "B · Start, no message yet"),
    DevState("194C", "SHOWUP-194 Coordinate chat", "C · Thread, a chip picked"),
    DevState("194D", "SHOWUP-194 Coordinate chat", "D · I can't make it today, guide waiting"),
    DevState("194I", "SHOWUP-194 Coordinate chat", "I · Chat couldn't load"),
    DevState("194J", "SHOWUP-194 Coordinate chat", "J · Message didn't send"),
    // 196's frames that 221 did not redraw; its pickers, cards and request card are 221's now, its place frames are gone.
    DevState("196C", "SHOWUP-196 Change meet time", "C · Sent, waiting"),
    DevState("196D", "SHOWUP-196 Change meet time", "D · Date screen, yours waiting"),
    DevState("196E", "SHOWUP-196 Change meet time", "E · Change request, chat open"),
    DevState("196G", "SHOWUP-196 Change meet time", "G · Agreed"),
    DevState("196I", "SHOWUP-196 Change meet time", "I · Before the chat opens"),
    DevState("196K", "SHOWUP-196 Change meet time", "K · Suggest failed"),
    DevState("196L", "SHOWUP-196 Change meet time", "L · I agree failed"),
    DevState("220A", "SHOWUP-220 Coordinate chat update", "A · Start, no Change location"),
    DevState("220B", "SHOWUP-220 Coordinate chat update", "B · I arrived inside the window (tap it)"),
    DevState("220C", "SHOWUP-220 Coordinate chat update", "C · I can't make it today, a later time possible"),
    DevState("220D", "SHOWUP-220 Coordinate chat update", "D · …after meet − 0:45"),
    DevState("220E", "SHOWUP-220 Coordinate chat update", "E · Call it off card in the thread"),
    DevState("220F", "SHOWUP-220 Coordinate chat update", "F · From the meet time"),
    DevState("221A", "SHOWUP-221 Change meet time update", "A · Time picker"),
    DevState("221B", "SHOWUP-221 Change meet time update", "B · Received in the chat"),
    DevState("221C", "SHOWUP-221 Change meet time update", "C · You kept the original"),
    DevState("221D", "SHOWUP-221 Change meet time update", "D · What the requester sees"),
    DevState("221E", "SHOWUP-221 Change meet time update", "E · Expired at meet − 0:45"),
    DevState("221F", "SHOWUP-221 Change meet time update", "F · Their request, chat locked"),
    DevState("221G", "SHOWUP-221 Change meet time update", "G · First card when the chat opens"),
    DevState("213A", "SHOWUP-213 End date and report", "A · End date, locked until the meet time"),
    DevState("213B", "SHOWUP-213 End date and report", "B · Did you meet?"),
    DevState("213C", "SHOWUP-213 End date and report", "C · Thanks for showing up"),
    DevState("213D", "SHOWUP-213 End date and report", "D · Met for a fact — straight to Thanks"),
    DevState("213E", "SHOWUP-213 End date and report", "E · Not here yet? — before meet + 10"),
    DevState("213F", "SHOWUP-213 End date and report", "F · Not here yet? — from meet + 10"),
    DevState("213G", "SHOWUP-213 End date and report", "G · Thanks for waiting"),
    DevState("213H", "SHOWUP-213 End date and report", "H · End didn't go through"),
    DevState("213I", "SHOWUP-213 End date and report", "I · Report a problem"),
    DevState("213J", "SHOWUP-213 End date and report", "J · Report — met for a fact"),
    DevState("213K", "SHOWUP-213 End date and report", "K · Tap I'm here first"),
    DevState("213L", "SHOWUP-213 End date and report", "L · I don't feel comfortable"),
    DevState("214A", "SHOWUP-214 Cancel my date", "A · Sheet — chat not open yet"),
    DevState("214B", "SHOWUP-214 Cancel my date", "B · Message written"),
    DevState("214C", "SHOWUP-214 Cancel my date", "C · Sheet — chat open"),
    DevState("214D", "SHOWUP-214 Cancel my date", "D · From meet − 0:45"),
    DevState("214E", "SHOWUP-214 Cancel my date", "E · Cancel didn't go through"),
    DevState("214F", "SHOWUP-214 Cancel my date", "F · You cancelled"),
    DevState("214G", "SHOWUP-214 Cancel my date", "G · What the other person sees"),
    DevState("214H", "SHOWUP-214 Cancel my date", "H · …when they had tapped I'm here"),
    DevState("217A", "SHOWUP-217 What the other side sees", "A · Ended the date — not confirmed"),
    DevState("217B", "SHOWUP-217 What the other side sees", "B · You didn't find each other"),
    DevState("217C", "SHOWUP-217 What the other side sees", "C · Stating you both have met"),
    DevState("217D", "SHOWUP-217 What the other side sees", "D · Confirmed you were there"),
    DevState("217E", "SHOWUP-217 What the other side sees", "E · Didn't feel comfortable"),
    DevState("217C-chat", "SHOWUP-217 What the other side sees", "C · In the chat when the end lands"),
    DevState("218A", "SHOWUP-218 Closed at meet + 2 h", "A · Met for a fact"),
    DevState("218B", "SHOWUP-218 Closed at meet + 2 h", "B · Both tapped I'm here"),
    DevState("218C", "SHOWUP-218 Closed at meet + 2 h", "C · Only you tapped"),
    DevState("218D", "SHOWUP-218 Closed at meet + 2 h", "D · Only {name} tapped"),
    DevState("218E", "SHOWUP-218 Closed at meet + 2 h", "E · Nobody tapped"),
    DevState("218C-chat", "SHOWUP-218 Closed at meet + 2 h", "C · In the chat when it closes"),
    DevState("219A", "SHOWUP-219 Account gone", "A · Before the meet time"),
    DevState("219B", "SHOWUP-219 Account gone", "B · You had tapped I'm here"),
    DevState("219C", "SHOWUP-219 Account gone", "C · You had not"),
    // A picture: Settings has no Delete account row yet. The real refusal is the developer menu's Delete my account.
    DevState("219-alert", "SHOWUP-219 Account gone", "Alert · Your date is still on"),
    DevState("201", "SHOWUP-201 Match Mate", "201 · Ice breakers on the Date screen"),
    DevState("201-long", "SHOWUP-201 Match Mate", "201-long · The longest question (ib_024)"),
    DevState("201-three", "SHOWUP-201 Match Mate", "201-three · A list of 3, through the reshuffle"),
    DevState("201-none", "SHOWUP-201 Match Mate", "201-none · No list: no card"),
    // Date 03's frames, the kit props of the ticket's table (ImHereSamples.frame): pictures, not a flow -- D's check and
    // E to G's failures are moments a live walk on the demo date cannot hold still.
    DevState("211A", "SHOWUP-211 I'm here", "A · I'm here bar"),
    DevState("211B", "SHOWUP-211 I'm here", "B · Before the window"),
    DevState("211C", "SHOWUP-211 I'm here", "C · Window closed"),
    DevState("211D", "SHOWUP-211 I'm here", "D · Checking location"),
    DevState("211E", "SHOWUP-211 I'm here", "E · No location fix"),
    DevState("211F", "SHOWUP-211 I'm here", "F · Not saved"),
    DevState("211G", "SHOWUP-211 I'm here", "G · Too far"),
    DevState("211H", "SHOWUP-211 I'm here", "H · Your code — first to tap"),
    DevState("211I", "SHOWUP-211 I'm here", "I · Show your code instead"),
    DevState("211J", "SHOWUP-211 I'm here", "J · {name} is here — guard"),
    DevState("211K", "SHOWUP-211 I'm here", "K · After your I'm here"),
    DevState("211L", "SHOWUP-211 I'm here", "L · Let {name} scan your code"),
    DevState("211M", "SHOWUP-211 I'm here", "M · {name} confirmed"),
    DevState("211N", "SHOWUP-211 I'm here", "N · What the other person sees"),
    DevState("211O", "SHOWUP-211 I'm here", "O · Scan {name}'s code"),
    DevState("211P", "SHOWUP-211 I'm here", "P · Scan failed"),
    DevState("211Q", "SHOWUP-211 I'm here", "Q · You're both here"),
    // R15: built here, shown only in these frames until Date 06 wires it to Report.
    DevState("211-first", "SHOWUP-211 I'm here", "Report · Tap I'm here first (dev only)"),
    DevState("211-first-closed", "SHOWUP-211 I'm here", "Report · Tap I'm here first, before the window (dev only)"),
    // Date 01 update (R16): live on the demo date, every button walks on.
    DevState("212A", "SHOWUP-212 Date screen update", "A · Locked, one Change meet time pill"),
    DevState("212B", "SHOWUP-212 Date screen update", "B · Available, I'm here bar"),
    DevState("212G", "SHOWUP-212 Date screen update", "G · After your I'm here"),
    DevState("212J", "SHOWUP-212 Date screen update", "J · Call-off request received"),
    DevState("212H", "SHOWUP-212 Date screen update", "H · You suggested another time"),
    DevState("212I", "SHOWUP-212 Date screen update", "I · You can't make it today"),
    DevState("212D-end", "SHOWUP-212 Date screen update", "D · Scrolled to the end"),
    // Date 03 addendum 1 (SHOWUP-216): A to B live on the demo date (A with the approx sheet already up, because the OS's
    // Precise switch is the one thing never faked), C the real location step, still (it is sign-up's and Search's).
    DevState("215A", "SHOWUP-215 Call it off together", "A · Offer, only for the sender"),
    DevState("215B", "SHOWUP-215 Call it off together", "B · Waiting for the answer"),
    DevState("215C", "SHOWUP-215 Call it off together", "C · The other chat, message only"),
    DevState("215D", "SHOWUP-215 Call it off together", "D · Request in the chat"),
    DevState("215E", "SHOWUP-215 Call it off together", "E · Request on the Date screen"),
    DevState("215F", "SHOWUP-215 Call it off together", "F · Declined, keep the date"),
    DevState("215G", "SHOWUP-215 Call it off together", "G · Cancel my date, confirm"),
    DevState("215H", "SHOWUP-215 Call it off together", "H · Cancel failed"),
    DevState("215I", "SHOWUP-215 Call it off together", "I · You kept the date"),
    DevState("215J", "SHOWUP-215 Call it off together", "J · Called off together"),
    DevState("215K", "SHOWUP-215 Call it off together", "K · Called off, your I'm here stays"),
    DevState("215L", "SHOWUP-215 Call it off together", "L · No answer by the meet time"),
    DevState("215-agree", "SHOWUP-215 Call it off together", "Walk: you ask, {name} agrees five seconds in"),
    DevState("215-expire", "SHOWUP-215 Call it off together", "Walk: you ask, no answer, L five seconds in"),
    DevState("216A", "SHOWUP-216 I'm here addendum", "A · Precise location is off"),
    DevState("216A-partner", "SHOWUP-216 I'm here addendum", "A · Precise location is off, {name} already here"),
    DevState("216B", "SHOWUP-216 I'm here addendum", "B · After meet + 30, {name} is here"),
    DevState("216C", "SHOWUP-216 I'm here addendum", "C · The location step, fourth row"),
    DevState("216D", "SHOWUP-216 I'm here addendum", "D · After meet + 30, nobody tapped (addendum 2)"),
    // Not this ticket's (Search 04 / Profile 12): what location off shows instead of every frame above.
    DevState("211-gate", "SHOWUP-211 I'm here", "Location off · the date location gate"),
)

/** The developer menu's Date actions (SHOWUP-193), each a dev-server route. */
sealed interface DevDateAction {
    /** A test date with Leonie [minutes] from now: 180 shows A, 60 shows B. */
    data class CreateIn(val minutes: Int) : DevDateAction

    /** Leonie's running-late message: C, once the chat is open. */
    data object Message : DevDateAction

    /** Leonie's "I can't make it today" message: her message only, no request (SHOWUP-215 C). */
    data object MatchCantMakeIt : DevDateAction

    /** Leonie taps I'm here at the meeting point (SHOWUP-211 N): her "Leonie is here" card shows under the hero. */
    data object PartnerChecksIn : DevDateAction

    /** Leonie suggests a later time (SHOWUP-196 E / J): her request card shows. */
    data object MatchSuggestsTime : DevDateAction

    /** Leonie keeps the original on this phone's suggestion (SHOWUP-221 D). */
    data object MatchKeeps : DevDateAction

    /** Leonie agrees to this phone's suggestion (SHOWUP-196 G): the purple card shows the new value. */
    data object MatchAgrees : DevDateAction

    /** Every open suggestion is past its deadline and expires now (SHOWUP-196 H). */
    data object ExpireSuggestions : DevDateAction

    /** Leonie cancels this date from the red link, with a message (SHOWUP-214 G, or H once this phone tapped I'm here): this phone lands on the cancelled outcome. */
    data object PartnerCancels : DevDateAction

    /** Leonie ends the date with [reason] (SHOWUP-197, whose match sees Date 08, SHOWUP-217): the date is over for this phone. */
    data class PartnerEnds(val reason: com.showup.date.EndReason) : DevDateAction

    /** The +2 h switch closes the date (SHOWUP-218, Date 09): each person lands on their case. Any non-production server (the route is refused in production). */
    data object TimesOut : DevDateAction

    /** Leonie's account is blocked (SHOWUP-219, Date 12): this phone lands on A, B or C by its own facts. */
    data object AccountGone : DevDateAction

    /** This phone asks to delete its account during the date: the server refuses and the alert shows (SHOWUP-219). */
    data object DeleteAccount : DevDateAction

    /** Leonie asks to call the date off together (SHOWUP-215 D / E): needs the chat open and this phone's date. */
    data object PartnerCallsOff : DevDateAction

    /** Leonie answers this phone's open call-off request: [agree] ends the date (J), else she keeps it (F). */
    data class PartnerAnswersCallOff(val agree: Boolean) : DevDateAction

    /** The open call-off request is past its deadline: the expiry runs now (SHOWUP-215 L). */
    data object ExpireCallOff : DevDateAction

    /** Ends the test date: the screen leaves for the normal resume. */
    data object End : DevDateAction
}

/** The gallery activity, named by string: it exists in debug builds only, so main code cannot import it. */
const val DEV_GALLERY_ACTIVITY = "com.showup.dev.CheckInGalleryActivity"

/**
 * The frame id a States row opens LIVE, or null for a picture. Date 05's, 06's and 07's frames are a flow -- pick, suggest,
 * agree, check in -- and a still picture of one reads as a broken app, so they open on the in-memory date server
 * ([DevDateDemo]) with every tap working. The other tickets' frames stay pictures in the gallery.
 */
fun devLiveFrame(state: DevState): String? = when {
    // 196's frames are named by their letter alone; 213's and 214's keep the ticket number, which says which is which.
    state.id.startsWith("196") -> state.id.removePrefix("196").takeIf { it in ChangeSamples.LETTERS }
    state.id.startsWith("220") -> state.id.takeIf { it in ChatUpdateSamples.FRAMES }
    state.id.startsWith("221") -> state.id.takeIf { it in ChangeSamples.UPDATE_FRAMES }
    state.id.startsWith("213") -> state.id.takeIf { it.removePrefix("213") in DateEndSamples.LETTERS }
    state.id.startsWith("214") -> state.id.takeIf { it.removePrefix("214") in CancelSamples.LETTERS }
    // 217's to 219's frames are the real thing: the demo date is opened, then Leonie, the switch or her blocked account ends it and the app's own routing shows the screen.
    state.id.startsWith("217") || state.id.startsWith("218") || state.id.startsWith("219") -> state.id.takeIf { it in PARTNER_END_FRAMES }
    // 201's frames are live too: the card's Next card works on the demo date.
    state.id.startsWith("201") -> state.id.takeIf { it in MATCH_MATE_FRAMES }
    // 211's frames, the letters but D, are live too: every button walks to the next screen.
    state.id.startsWith("211") -> state.id.takeIf { it in IM_HERE_FRAMES }
    // 212's frames are live too: the pill, the call-off buttons and the link's quiet lines all answer on the demo date.
    state.id.startsWith("212") -> state.id.takeIf { it in DATE_UPDATE_FRAMES }
    // 216's frames are live too, but C: it is the location step, a screen of sign-up and Search, drawn still.
    state.id.startsWith("216") -> state.id.takeIf { it in ADDENDUM_FRAMES }
    // 215's frames are the real screens in their states, live on the demo date; Match again, Agree, Keep and Cancel all answer.
    state.id.startsWith("215") -> state.id.takeIf { it in CALL_OFF_FRAMES }
    else -> null
}
