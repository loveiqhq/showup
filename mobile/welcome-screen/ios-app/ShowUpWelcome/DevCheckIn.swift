//  DevCheckIn.swift
//  ShowUp · the 48hrs Check-In on an in-memory server, and every ticket frame on demand (debug only)
//
//  The Swift twin of `dev/DevCheckInStore.kt`, `DEV_STATES` in `dev/DevJump.kt`, and the debug-only
//  `CheckInGalleryActivity.kt`.
//
//  · `DevCheckInStore` stands in for `/me/check-in` so a signed-out developer-menu jump into the
//    Check-In walks the REAL host routing and the REAL model with only the server swapped -- every
//    screen, transition and failure state, on a phone with no backend and no account.
//  · `devStates` are the frames SHOWUP-178 to 183 name, plus How it works open, each opened over the
//    app in its exact state by the menu's States page. A picture, not a flow.
//
//  DEBUG BUILDS ONLY. The whole file is inside `#if DEBUG`, so a release build compiles none of it;
//  nothing here is product behaviour. The commit's rules are the server's (`check-in-flow.service.ts`),
//  mirrored loosely: idempotent per window, the contact-info check repeated.

#if DEBUG
import SwiftUI

/// How the fake commit answers -- the four ends the Uplift screen draws.
enum DevCommitMode: Sendable { case saves, network, server, contactInfo }

actor DevCheckInStore: CheckInStoring {
    /// Nanoseconds every call takes: long enough to see the saving state, short enough to walk.
    private let latency: UInt64
    private let commitMode: DevCommitMode
    private var state: CheckInState
    private var committedWindow: String?

    /// `active`: already committed -- a jump straight to Search, which the gate would otherwise take back.
    /// `dealbreakers`: Check-In 05b's switches shown, as the server's `filters_dealbreakers` will --
    /// `-dev_dealbreakers` in the launch arguments, as Android's `dev_dealbreakers` extra.
    init(latencyMs: Int = 900, commitMode: DevCommitMode = .saves, introPassed: Bool = false, active: Bool = false,
         dealbreakers: Bool = false) {
        latency = UInt64(max(latencyMs, 0)) * 1_000_000
        self.commitMode = commitMode
        state = CheckInState(
            windowId: UUID().uuidString.lowercased(),
            introPassed: introPassed,
            active: active,
            firstCheckIn: true,
            lastMotivation: nil,
            lastVibes: [],
            // The profile pre-fill a straight man would get: women, any age, 10 km.
            filters: CheckInFilters(genders: ["woman"]),
            filtersDealbreakers: dealbreakers)
    }

    func load() async -> Result<CheckInState, CallFailure> {
        try? await Task.sleep(nanoseconds: latency / 3)
        return .success(state)
    }

    func markIntroPassed() async -> Bool {
        state.introPassed = true
        return true
    }

    func saveAnswers(motivation: String?, vibes: Set<String>?) async -> Bool {
        if let motivation { state.lastMotivation = motivation }
        if let vibes { state.lastVibes = vibes }
        return true
    }

    func saveFilters(_ filters: CheckInFilters, withDealbreakers: Bool) async -> Result<Void, CallFailure> {
        // As the server does: a switch left out keeps what is stored.
        var next = filters
        if !withDealbreakers {
            next.ageDealbreaker = state.filters.ageDealbreaker
            next.distanceDealbreaker = state.filters.distanceDealbreaker
        }
        state.filters = next
        return .success(())
    }

    func commit(_ request: CommitRequest) async -> CommitResult {
        try? await Task.sleep(nanoseconds: latency)
        switch commitMode {
        case .network: return .network
        case .server: return .server
        case .contactInfo: return .contactInfo
        case .saves:
            // The server repeats the client's check.
            if upliftHasContact(request.uplift ?? "") { return .contactInfo }
            // Idempotent per window: a retry answers with the same saved state.
            if committedWindow != request.windowId { committedWindow = request.windowId }
            state.active = true
            state.firstCheckIn = false
            return .saved(state)
        }
    }
}

// MARK: - the States page

/// One frame a ticket names, opened directly in that exact state. `id` is what the gallery draws;
/// `ticket` groups the list.
struct DevState: Identifiable, Equatable, Sendable {
    let id: String
    let ticket: String
    let label: String
}

/// Every frame of SHOWUP-178 to 184's and 194's evidence, in ticket order -- plus the states between them.
/// Android's `DEV_STATES`, row for row.
let devStates: [DevState] = [
    DevState(id: "178A", ticket: "SHOWUP-178 Intro + gate", label: "A · Intro"),
    DevState(id: "178B", ticket: "SHOWUP-178 Intro + gate", label: "B · Date search not available"),
    DevState(id: "179A", ticket: "SHOWUP-179 Availability", label: "A · Today, hours picked"),
    DevState(id: "179B", ticket: "SHOWUP-179 Availability", label: "B · Today empty, No hours today?"),
    DevState(id: "179C", ticket: "SHOWUP-179 Availability", label: "C · Tomorrow empty, toast"),
    DevState(id: "179D", ticket: "SHOWUP-179 Availability", label: "D · Tomorrow, hours picked"),
    DevState(id: "179HIW", ticket: "SHOWUP-179 Availability", label: "How it works open"),
    DevState(id: "180A", ticket: "SHOWUP-180 Motivation", label: "A · Nothing selected"),
    DevState(id: "180B", ticket: "SHOWUP-180 Motivation", label: "B · Empty, toast"),
    DevState(id: "180C", ticket: "SHOWUP-180 Motivation", label: "C · One picked"),
    DevState(id: "181A", ticket: "SHOWUP-181 Vibe", label: "A · Nothing selected"),
    DevState(id: "181B", ticket: "SHOWUP-181 Vibe", label: "B · Empty, toast"),
    DevState(id: "181C", ticket: "SHOWUP-181 Vibe", label: "C · Three picked"),
    DevState(id: "181D", ticket: "SHOWUP-181 Vibe", label: "D · Five picked, max toast"),
    DevState(id: "181D-end", ticket: "SHOWUP-181 Vibe", label: "D · Scrolled to the end"),
    DevState(id: "182A", ticket: "SHOWUP-182 Filters", label: "A · Pre-filled"),
    DevState(id: "182B", ticket: "SHOWUP-182 Filters", label: "B · No gender, toast"),
    DevState(id: "182C", ticket: "SHOWUP-182 Filters", label: "C · Narrowed"),
    DevState(id: "183A", ticket: "SHOWUP-183 Uplift", label: "A · On entry, empty"),
    DevState(id: "183B", ticket: "SHOWUP-183 Uplift", label: "B · Typing"),
    DevState(id: "183C", ticket: "SHOWUP-183 Uplift", label: "C · Contact info, blocked"),
    DevState(id: "183D", ticket: "SHOWUP-183 Uplift", label: "D · Saving"),
    DevState(id: "183E", ticket: "SHOWUP-183 Uplift", label: "E · Save failed"),
    DevState(id: "184A", ticket: "SHOWUP-184 Search profile", label: "A · At rest, full profile"),
    DevState(id: "184B", ticket: "SHOWUP-184 Search profile", label: "B · Be sure"),
    DevState(id: "184C", ticket: "SHOWUP-184 Search profile", label: "C · Optional message"),
    DevState(id: "184D", ticket: "SHOWUP-184 Search profile", label: "D · Minimum content"),
    DevState(id: "184F", ticket: "SHOWUP-184 Search profile", label: "F · Actions coach"),
    DevState(id: "184-voice", ticket: "SHOWUP-184 Search profile", label: "Voice note playing"),
    DevState(id: "184-viewer", ticket: "SHOWUP-184 Search profile", label: "Photo viewer, photo 3"),
    DevState(id: "184-loading", ticket: "SHOWUP-184 Search profile", label: "Loading"),
    DevState(id: "184-failed", ticket: "SHOWUP-184 Search profile", label: "Could not load (offline)"),
    DevState(id: "184-empty", ticket: "SHOWUP-184 Search profile", label: "No results (proposed copy)"),
    DevState(id: "194A", ticket: "SHOWUP-194 Coordinate chat", label: "A · Tutorial, before the first open"),
    DevState(id: "194B", ticket: "SHOWUP-194 Coordinate chat", label: "B · Start, no message yet"),
    DevState(id: "194C", ticket: "SHOWUP-194 Coordinate chat", label: "C · Thread, a chip picked"),
    DevState(id: "194D", ticket: "SHOWUP-194 Coordinate chat", label: "D · I can't make it today, guide waiting"),
    DevState(id: "194I", ticket: "SHOWUP-194 Coordinate chat", label: "I · Chat couldn't load"),
    DevState(id: "194J", ticket: "SHOWUP-194 Coordinate chat", label: "J · Message didn't send"),
    // 196's frames that 221 did not redraw; its pickers, cards and request card are 221's now, its place frames are gone.
    DevState(id: "196C", ticket: "SHOWUP-196 Change meet time", label: "C · Sent, waiting"),
    DevState(id: "196D", ticket: "SHOWUP-196 Change meet time", label: "D · Date screen, yours waiting"),
    DevState(id: "196E", ticket: "SHOWUP-196 Change meet time", label: "E · Change request, chat open"),
    DevState(id: "196G", ticket: "SHOWUP-196 Change meet time", label: "G · Agreed"),
    DevState(id: "196I", ticket: "SHOWUP-196 Change meet time", label: "I · Before the chat opens"),
    DevState(id: "196K", ticket: "SHOWUP-196 Change meet time", label: "K · Suggest failed"),
    DevState(id: "196L", ticket: "SHOWUP-196 Change meet time", label: "L · I agree failed"),
    DevState(id: "220A", ticket: "SHOWUP-220 Coordinate chat update", label: "A · Start, no Change location"),
    DevState(id: "220B", ticket: "SHOWUP-220 Coordinate chat update", label: "B · I arrived inside the window (tap it)"),
    DevState(id: "220C", ticket: "SHOWUP-220 Coordinate chat update", label: "C · I can't make it today, a later time possible"),
    DevState(id: "220D", ticket: "SHOWUP-220 Coordinate chat update", label: "D · …after meet − 0:45"),
    DevState(id: "220E", ticket: "SHOWUP-220 Coordinate chat update", label: "E · Call it off card in the thread"),
    DevState(id: "220F", ticket: "SHOWUP-220 Coordinate chat update", label: "F · From the meet time"),
    DevState(id: "221A", ticket: "SHOWUP-221 Change meet time update", label: "A · Time picker"),
    DevState(id: "221B", ticket: "SHOWUP-221 Change meet time update", label: "B · Received in the chat"),
    DevState(id: "221C", ticket: "SHOWUP-221 Change meet time update", label: "C · You kept the original"),
    DevState(id: "221D", ticket: "SHOWUP-221 Change meet time update", label: "D · What the requester sees"),
    DevState(id: "221E", ticket: "SHOWUP-221 Change meet time update", label: "E · Expired at meet − 0:45"),
    DevState(id: "221F", ticket: "SHOWUP-221 Change meet time update", label: "F · Their request, chat locked"),
    DevState(id: "221G", ticket: "SHOWUP-221 Change meet time update", label: "G · First card when the chat opens"),
    DevState(id: "213A", ticket: "SHOWUP-213 End date and report", label: "A · End date, locked until the meet time"),
    DevState(id: "213B", ticket: "SHOWUP-213 End date and report", label: "B · Did you meet?"),
    DevState(id: "213C", ticket: "SHOWUP-213 End date and report", label: "C · Thanks for showing up"),
    DevState(id: "213D", ticket: "SHOWUP-213 End date and report", label: "D · Met for a fact — straight to Thanks"),
    DevState(id: "213E", ticket: "SHOWUP-213 End date and report", label: "E · Not here yet? — before meet + 10"),
    DevState(id: "213F", ticket: "SHOWUP-213 End date and report", label: "F · Not here yet? — from meet + 10"),
    DevState(id: "213G", ticket: "SHOWUP-213 End date and report", label: "G · Thanks for waiting"),
    DevState(id: "213H", ticket: "SHOWUP-213 End date and report", label: "H · End didn't go through"),
    DevState(id: "213I", ticket: "SHOWUP-213 End date and report", label: "I · Report a problem"),
    DevState(id: "213J", ticket: "SHOWUP-213 End date and report", label: "J · Report — met for a fact"),
    DevState(id: "213K", ticket: "SHOWUP-213 End date and report", label: "K · Tap I'm here first"),
    DevState(id: "213L", ticket: "SHOWUP-213 End date and report", label: "L · I don't feel comfortable"),
    DevState(id: "214A", ticket: "SHOWUP-214 Cancel my date", label: "A · Sheet — chat not open yet"),
    DevState(id: "214B", ticket: "SHOWUP-214 Cancel my date", label: "B · Message written"),
    DevState(id: "214C", ticket: "SHOWUP-214 Cancel my date", label: "C · Sheet — chat open"),
    DevState(id: "214D", ticket: "SHOWUP-214 Cancel my date", label: "D · From meet − 0:45"),
    DevState(id: "214E", ticket: "SHOWUP-214 Cancel my date", label: "E · Cancel didn't go through"),
    DevState(id: "214F", ticket: "SHOWUP-214 Cancel my date", label: "F · You cancelled"),
    DevState(id: "214G", ticket: "SHOWUP-214 Cancel my date", label: "G · What the other person sees"),
    DevState(id: "214H", ticket: "SHOWUP-214 Cancel my date", label: "H · …if the other person had tapped I'm here"),
    DevState(id: "217A", ticket: "SHOWUP-217 What the other side sees", label: "A · Ended, you never tapped I'm here"),
    DevState(id: "217B", ticket: "SHOWUP-217 What the other side sees", label: "B · Ended, you didn't find each other"),
    DevState(id: "217C", ticket: "SHOWUP-217 What the other side sees", label: "C · Ended, you both have met"),
    DevState(id: "217D", ticket: "SHOWUP-217 What the other side sees", label: "D · Confirmed you were there"),
    DevState(id: "217E", ticket: "SHOWUP-217 What the other side sees", label: "E · Didn't feel comfortable"),
    DevState(id: "217C-chat", ticket: "SHOWUP-217 What the other side sees", label: "C · B in the chat when A ends"),
    DevState(id: "218A", ticket: "SHOWUP-218 Closed at meet + 2 h", label: "A · Met for a fact"),
    DevState(id: "218B", ticket: "SHOWUP-218 Closed at meet + 2 h", label: "B · Both tapped I'm here"),
    DevState(id: "218C", ticket: "SHOWUP-218 Closed at meet + 2 h", label: "C · Only you tapped"),
    DevState(id: "218D", ticket: "SHOWUP-218 Closed at meet + 2 h", label: "D · Only {name} tapped"),
    DevState(id: "218E", ticket: "SHOWUP-218 Closed at meet + 2 h", label: "E · Nobody tapped"),
    DevState(id: "218C-chat", ticket: "SHOWUP-218 Closed at meet + 2 h", label: "C · In the chat when it closes"),
    DevState(id: "219A", ticket: "SHOWUP-219 Account gone", label: "A · Before the meet time"),
    DevState(id: "219B", ticket: "SHOWUP-219 Account gone", label: "B · You had tapped I'm here"),
    DevState(id: "219C", ticket: "SHOWUP-219 Account gone", label: "C · You had not"),
    // A picture: Settings has no Delete account row yet. The real refusal is the developer menu's Delete my account.
    DevState(id: "219-alert", ticket: "SHOWUP-219 Account gone", label: "Alert · Your date is still on"),
    DevState(id: "201", ticket: "SHOWUP-201 Match Mate", label: "201 · Ice breakers on the Date screen"),
    DevState(id: "201-long", ticket: "SHOWUP-201 Match Mate", label: "201-long · The longest question (ib_024)"),
    DevState(id: "201-three", ticket: "SHOWUP-201 Match Mate", label: "201-three · A list of 3, through the reshuffle"),
    DevState(id: "201-none", ticket: "SHOWUP-201 Match Mate", label: "201-none · No list: no card"),
    // SHOWUP-211's frames A to Q, the Report entry in and before the window (dev only, R15), and the date location gate
    // (what stands before every frame when location is off). Pictures: D's check and E-G's failures cannot be held
    // still live. Android's `DEV_STATES` rows under the same ticket.
    DevState(id: "211A", ticket: "SHOWUP-211 I'm here", label: "A · I'm here bar"),
    DevState(id: "211B", ticket: "SHOWUP-211 I'm here", label: "B · Before the window"),
    DevState(id: "211C", ticket: "SHOWUP-211 I'm here", label: "C · Window closed"),
    DevState(id: "211D", ticket: "SHOWUP-211 I'm here", label: "D · Checking location"),
    DevState(id: "211E", ticket: "SHOWUP-211 I'm here", label: "E · No location fix"),
    DevState(id: "211F", ticket: "SHOWUP-211 I'm here", label: "F · Not saved"),
    DevState(id: "211G", ticket: "SHOWUP-211 I'm here", label: "G · Too far"),
    DevState(id: "211H", ticket: "SHOWUP-211 I'm here", label: "H · Your code — first to tap"),
    DevState(id: "211I", ticket: "SHOWUP-211 I'm here", label: "I · Show your code instead"),
    DevState(id: "211J", ticket: "SHOWUP-211 I'm here", label: "J · {name} is here — guard"),
    DevState(id: "211K", ticket: "SHOWUP-211 I'm here", label: "K · After your I'm here"),
    DevState(id: "211L", ticket: "SHOWUP-211 I'm here", label: "L · Let {name} scan your code"),
    DevState(id: "211M", ticket: "SHOWUP-211 I'm here", label: "M · {name} confirmed"),
    DevState(id: "211N", ticket: "SHOWUP-211 I'm here", label: "N · What the other person sees"),
    DevState(id: "211O", ticket: "SHOWUP-211 I'm here", label: "O · Scan {name}'s code"),
    DevState(id: "211P", ticket: "SHOWUP-211 I'm here", label: "P · Scan failed"),
    DevState(id: "211Q", ticket: "SHOWUP-211 I'm here", label: "Q · You're both here"),
    DevState(id: "211-first", ticket: "SHOWUP-211 I'm here", label: "Report · Tap I'm here first (dev only)"),
    DevState(id: "211-first-closed", ticket: "SHOWUP-211 I'm here", label: "Report · Tap I'm here first, before the window (dev only)"),
    // Date 01 update (R16): live on the demo date, every button walks on. Android's rows under the same ticket.
    DevState(id: "212A", ticket: "SHOWUP-212 Date screen update", label: "A · Locked, one Change meet time pill"),
    DevState(id: "212B", ticket: "SHOWUP-212 Date screen update", label: "B · Available, I'm here bar"),
    DevState(id: "212G", ticket: "SHOWUP-212 Date screen update", label: "G · After your I'm here"),
    DevState(id: "212J", ticket: "SHOWUP-212 Date screen update", label: "J · Call-off request received"),
    DevState(id: "212H", ticket: "SHOWUP-212 Date screen update", label: "H · You suggested another time"),
    DevState(id: "212I", ticket: "SHOWUP-212 Date screen update", label: "I · You can't make it today"),
    DevState(id: "212D-end", ticket: "SHOWUP-212 Date screen update", label: "D · Scrolled to the end"),
    DevState(id: "211-gate", ticket: "SHOWUP-211 I'm here", label: "Location off · the date location gate"),
    // Date 03 addendum 1 (SHOWUP-216). A and B open live on the demo date (A with the sheet seeded, the precise reader being
    // the phone's own); C is the real location step, asking. Android's rows under the same ticket.
    DevState(id: "216A", ticket: "SHOWUP-216 I'm here addendum", label: "A · Precise location is off"),
    DevState(id: "216A-partner", ticket: "SHOWUP-216 I'm here addendum", label: "A · Precise location is off, {name} is here"),
    DevState(id: "216B", ticket: "SHOWUP-216 I'm here addendum", label: "B · {name} is here, after meet + 30"),
    DevState(id: "216C", ticket: "SHOWUP-216 I'm here addendum", label: "C · The location step, four rows"),
    DevState(id: "216D", ticket: "SHOWUP-216 I'm here addendum", label: "D · After meet + 30, nobody tapped (addendum 2)"),
    // SHOWUP-215 Call it off together: A to L open live on the demo date (the real chat, Date screen and outcome screens), and two
    // walks run a recording. Android's rows under the same ticket.
    DevState(id: "215A", ticket: "SHOWUP-215 Call it off together", label: "A · Offer, only for the sender"),
    DevState(id: "215B", ticket: "SHOWUP-215 Call it off together", label: "B · Waiting for the answer"),
    DevState(id: "215C", ticket: "SHOWUP-215 Call it off together", label: "C · The other chat, message only"),
    DevState(id: "215D", ticket: "SHOWUP-215 Call it off together", label: "D · Request in the chat"),
    DevState(id: "215E", ticket: "SHOWUP-215 Call it off together", label: "E · Request on the Date screen"),
    DevState(id: "215F", ticket: "SHOWUP-215 Call it off together", label: "F · Declined, keep the date"),
    DevState(id: "215G", ticket: "SHOWUP-215 Call it off together", label: "G · Cancel my date, confirm"),
    DevState(id: "215H", ticket: "SHOWUP-215 Call it off together", label: "H · Cancel failed"),
    DevState(id: "215I", ticket: "SHOWUP-215 Call it off together", label: "I · You kept the date"),
    DevState(id: "215J", ticket: "SHOWUP-215 Call it off together", label: "J · Called off together"),
    DevState(id: "215K", ticket: "SHOWUP-215 Call it off together", label: "K · Called off, your I'm here stays"),
    DevState(id: "215L", ticket: "SHOWUP-215 Call it off together", label: "L · No answer by the meet time"),
    DevState(id: "215-agree", ticket: "SHOWUP-215 Call it off together", label: "Walk: you ask, {name} agrees five seconds in"),
    DevState(id: "215-expire", ticket: "SHOWUP-215 Call it off together", label: "Walk: you ask, no answer, L five seconds in"),
]

/// The tickets, in the order their frames are listed.
let devStateTickets: [String] = devStates.reduce(into: [String]()) { seen, state in
    if !seen.contains(state.ticket) { seen.append(state.ticket) }
}

/// The frame a States id draws -- a value, so `DevMenuRulesTests` can prove every menu row has one
/// without a view. Nil for an id with no frame, which the gallery shows LOUDLY, never as the intro.
enum DevFrame: Equatable, CaseIterable {
    case intro, gate
    case todayPicked, todayConfirm, tomorrowToast, tomorrowPicked, howItWorksOpen
    case motivationEmpty, motivationToast, motivationPicked
    case vibeEmpty, vibeToast, vibeThree, vibeFive, vibeFiveEnd
    case filtersPrefilled, filtersNoGender, filtersNarrowed
    case upliftEmpty, upliftTyping, upliftBlocked, upliftSaving, upliftFailed
    case searchRest, searchBeSure, searchMessage, searchMinimum, searchCoach
    case searchVoice, searchViewer, searchLoading, searchFailed, searchEmpty
    case chatTutorial, chatStart, chatThread, chatGuide
    case chatLoadFailed, chatSendFailed
    case changeC, changeD, changeE, changeG, changeI, changeK, changeL
    case chatUpdateA, chatUpdateB, chatUpdateC, chatUpdateD, chatUpdateE, chatUpdateF
    case changeUpdateA, changeUpdateB, changeUpdateC, changeUpdateD, changeUpdateE, changeUpdateF, changeUpdateG
    case endA, endB, endC, endD, endE, endF, endG, endH, endI, endJ, endK, endL
    case cancelA, cancelB, cancelC, cancelD, cancelE, cancelF, cancelG, cancelH
    case partnerEndedA, partnerEndedB, partnerEndedC, partnerEndedD, partnerEndedE, partnerEndedCChat
    case closedMet, closedBoth, closedYou, closedOther, closedNobody, closedYouChat
    case goneBeforeMeet, goneHere, goneNotHere, dateStillOnAlert
    case callOffA, callOffB, callOffC, callOffD, callOffE, callOffF, callOffG, callOffH, callOffI, callOffJ, callOffK, callOffL
    case callOffAgree, callOffExpire
    case matchMate, matchMateLong, matchMateThree, matchMateNone
    case imHereA, imHereB, imHereC, imHereD, imHereE, imHereF, imHereG, imHereH, imHereI, imHereJ, imHereK, imHereL
    case imHereM, imHereN, imHereO, imHereP, imHereQ, imHereFirst, imHereFirstClosed, imHereGate
    case dateUpdateA, dateUpdateB, dateUpdateG, dateUpdateJ, dateUpdateH, dateUpdateI, dateUpdateEnd
    case addendumA, addendumAPartner, addendumB, addendumC, addendumD

    static func of(_ id: String) -> DevFrame? {
        switch id {
        case "178A": return .intro
        case "178B": return .gate
        case "179A": return .todayPicked
        case "179B": return .todayConfirm
        case "179C": return .tomorrowToast
        case "179D": return .tomorrowPicked
        case "179HIW": return .howItWorksOpen
        case "180A": return .motivationEmpty
        case "180B": return .motivationToast
        case "180C": return .motivationPicked
        case "181A": return .vibeEmpty
        case "181B": return .vibeToast
        case "181C": return .vibeThree
        case "181D": return .vibeFive
        case "181D-end": return .vibeFiveEnd
        case "182A": return .filtersPrefilled
        case "182B": return .filtersNoGender
        case "182C": return .filtersNarrowed
        case "183A": return .upliftEmpty
        case "183B": return .upliftTyping
        case "183C": return .upliftBlocked
        case "183D": return .upliftSaving
        case "183E": return .upliftFailed
        case "184A": return .searchRest
        case "184B": return .searchBeSure
        case "184C": return .searchMessage
        case "184D": return .searchMinimum
        case "184F": return .searchCoach
        case "184-voice": return .searchVoice
        case "184-viewer": return .searchViewer
        case "184-loading": return .searchLoading
        case "184-failed": return .searchFailed
        case "184-empty": return .searchEmpty
        case "194A": return .chatTutorial
        case "194B": return .chatStart
        case "194C": return .chatThread
        case "194D": return .chatGuide
        case "194I": return .chatLoadFailed
        case "194J": return .chatSendFailed
        case "196C": return .changeC
        case "196D": return .changeD
        case "196E": return .changeE
        case "196G": return .changeG
        case "196I": return .changeI
        case "196K": return .changeK
        case "196L": return .changeL
        case "220A": return .chatUpdateA
        case "220B": return .chatUpdateB
        case "220C": return .chatUpdateC
        case "220D": return .chatUpdateD
        case "220E": return .chatUpdateE
        case "220F": return .chatUpdateF
        case "221A": return .changeUpdateA
        case "221B": return .changeUpdateB
        case "221C": return .changeUpdateC
        case "221D": return .changeUpdateD
        case "221E": return .changeUpdateE
        case "221F": return .changeUpdateF
        case "221G": return .changeUpdateG
        case "213A": return .endA
        case "213B": return .endB
        case "213C": return .endC
        case "213D": return .endD
        case "213E": return .endE
        case "213F": return .endF
        case "213G": return .endG
        case "213H": return .endH
        case "213I": return .endI
        case "213J": return .endJ
        case "213K": return .endK
        case "213L": return .endL
        case "214A": return .cancelA
        case "214B": return .cancelB
        case "214C": return .cancelC
        case "214D": return .cancelD
        case "214E": return .cancelE
        case "214F": return .cancelF
        case "214G": return .cancelG
        case "214H": return .cancelH
        case "217A": return .partnerEndedA
        case "217B": return .partnerEndedB
        case "217C": return .partnerEndedC
        case "217D": return .partnerEndedD
        case "217E": return .partnerEndedE
        case "217C-chat": return .partnerEndedCChat
        case "218A": return .closedMet
        case "218B": return .closedBoth
        case "218C": return .closedYou
        case "218D": return .closedOther
        case "218E": return .closedNobody
        case "218C-chat": return .closedYouChat
        case "219A": return .goneBeforeMeet
        case "219B": return .goneHere
        case "219C": return .goneNotHere
        case "219-alert": return .dateStillOnAlert
        case "201": return .matchMate
        case "201-long": return .matchMateLong
        case "201-three": return .matchMateThree
        case "201-none": return .matchMateNone
        case "211A": return .imHereA
        case "211B": return .imHereB
        case "211C": return .imHereC
        case "211D": return .imHereD
        case "211E": return .imHereE
        case "211F": return .imHereF
        case "211G": return .imHereG
        case "211H": return .imHereH
        case "211I": return .imHereI
        case "211J": return .imHereJ
        case "211K": return .imHereK
        case "211L": return .imHereL
        case "211M": return .imHereM
        case "211N": return .imHereN
        case "211O": return .imHereO
        case "211P": return .imHereP
        case "211Q": return .imHereQ
        case "211-first": return .imHereFirst
        case "211-first-closed": return .imHereFirstClosed
        case "211-gate": return .imHereGate
        case "212A": return .dateUpdateA
        case "212B": return .dateUpdateB
        case "212G": return .dateUpdateG
        case "212J": return .dateUpdateJ
        case "212H": return .dateUpdateH
        case "212I": return .dateUpdateI
        case "212D-end": return .dateUpdateEnd
        case "216A": return .addendumA
        case "216A-partner": return .addendumAPartner
        case "216B": return .addendumB
        case "216C": return .addendumC
        case "216D": return .addendumD
        case "215A": return .callOffA
        case "215B": return .callOffB
        case "215C": return .callOffC
        case "215D": return .callOffD
        case "215E": return .callOffE
        case "215F": return .callOffF
        case "215G": return .callOffG
        case "215H": return .callOffH
        case "215I": return .callOffI
        case "215J": return .callOffJ
        case "215K": return .callOffK
        case "215L": return .callOffL
        case "215-agree": return .callOffAgree
        case "215-expire": return .callOffExpire
        default: return nil
        }
    }
}

/// The kit's clock, 4:20pm, so Today starts at 5pm as on every sheet.
private let kitDays = checkInDays(CivilDateTime(date: CivilDate(year: 2026, month: 10, day: 13), hour: 16, minute: 20))
private let fiveVibes: Set<String> = ["coffee_chat", "sunset", "deep_talk", "playful", "no_rush"]
private let typingText = "I have 2 tickets for the Berghain garden tonight and nobody to go with"
private let contactText = "Text me on 0176 2345 6789 and we'll grab a drink tonight"
private let writtenText = "I'll take you on a rafting tour on Wannsee — picnic included"

/// The Search profile at rest with one change -- a sheet, the coach, a playing card.
private func searchFrame(_ change: (inout SearchUiState) -> Void) -> SearchUiState {
    var s = SearchSamples.rest()
    change(&s)
    return s
}

/// The frame for one `devStates` id.
struct CheckInGalleryFrame: View {
    let state: String
    /// The back, the close and a dialog's dismiss all leave the frame, as on Android: left as the
    /// views' no-op defaults they were dead controls in a frame meant to be looked at.
    var leave: () -> Void = {}

    var body: some View {
        let today = gridOf(.today, kitDays)
        let tomorrow = gridOf(.tomorrow, kitDays)
        switch DevFrame.of(state) {
        case .intro?: CheckInIntroView(onClose: leave)
        case .gate?: CheckInGateView()
        case .todayPicked?:
            CheckInAvailabilityView(grid: today, picked: [18: .preferred, 19: .preferred, 20: .available], howItWorksOpen: false, onCancelNoToday: leave, onDismissNoToday: leave, onBack: leave, onClose: leave)
        case .todayConfirm?: CheckInAvailabilityView(grid: today, picked: [:], howItWorksOpen: false, dialogOpen: true, onCancelNoToday: leave, onDismissNoToday: leave, onBack: leave, onClose: leave)
        case .tomorrowToast?:
            CheckInAvailabilityView(grid: tomorrow, picked: [:], howItWorksOpen: false,
                                    toast: CheckInCopy.tomorrowToast, toastTick: 1, onCancelNoToday: leave, onDismissNoToday: leave, onBack: leave, onClose: leave)
        case .tomorrowPicked?:
            CheckInAvailabilityView(grid: tomorrow, picked: [12: .preferred, 13: .preferred, 19: .available], howItWorksOpen: false, onCancelNoToday: leave, onDismissNoToday: leave, onBack: leave, onClose: leave)
        case .howItWorksOpen?: CheckInAvailabilityView(grid: today, picked: [18: .preferred], howItWorksOpen: true, onCancelNoToday: leave, onDismissNoToday: leave, onBack: leave, onClose: leave)
        case .motivationEmpty?: CheckInMotivationView(selected: nil, onBack: leave, onClose: leave)
        case .motivationToast?: CheckInMotivationView(selected: nil, toast: CheckInCopy.motivationToast, toastTick: 1, onBack: leave, onClose: leave)
        case .motivationPicked?: CheckInMotivationView(selected: "long_term", onBack: leave, onClose: leave)
        case .vibeEmpty?: CheckInVibeView(picked: [], onBack: leave, onClose: leave)
        case .vibeToast?: CheckInVibeView(picked: [], toast: CheckInCopy.vibeToastEmpty, toastTick: 1, onBack: leave, onClose: leave)
        case .vibeThree?: CheckInVibeView(picked: ["coffee_chat", "playful", "no_rush"], onBack: leave, onClose: leave)
        case .vibeFive?: CheckInVibeView(picked: fiveVibes, toast: CheckInCopy.vibeToastMax, toastTick: 1, onBack: leave, onClose: leave)
        case .vibeFiveEnd?:
            CheckInVibeView(picked: fiveVibes, toast: CheckInCopy.vibeToastMax, toastTick: 1, groupsStartAtEnd: true, onBack: leave, onClose: leave)
        case .filtersPrefilled?: CheckInFiltersView(filters: CheckInFilters(genders: ["woman"]), onBack: leave, onClose: leave)
        case .filtersNoGender?:
            CheckInFiltersView(filters: CheckInFilters(genders: []), toast: CheckInCopy.filtersToast, toastTick: 1, onBack: leave, onClose: leave)
        case .filtersNarrowed?:
            CheckInFiltersView(filters: CheckInFilters(genders: ["woman", "non_binary"], minAge: 25, maxAge: 35, distanceKm: 15), onBack: leave, onClose: leave)
        case .upliftEmpty?: CheckInUpliftView(text: "", onBack: leave, onClose: leave)
        case .upliftTyping?: CheckInUpliftView(text: typingText, onBack: leave, onClose: leave)
        case .upliftBlocked?:
            CheckInUpliftView(text: contactText, blocked: true, toast: CheckInCopy.contactError, toastTick: 1, onBack: leave, onClose: leave)
        case .upliftSaving?: CheckInUpliftView(text: writtenText, saving: true, onBack: leave, onClose: leave)
        case .upliftFailed?: CheckInUpliftView(text: writtenText, saveFailed: true, onBack: leave, onClose: leave)
        case .searchRest?: SearchProfileView(state: SearchSamples.rest(), zone: SearchSamples.zone)
        case .searchBeSure?:
            SearchProfileView(state: searchFrame { $0.sheet = .confirm }, zone: SearchSamples.zone, onCancelConfirm: leave)
        case .searchMessage?:
            SearchProfileView(state: searchFrame { $0.sheet = .message; $0.draft = messageDraft("Leonie", "today") },
                              zone: SearchSamples.zone, onDismissMessage: leave)
        case .searchMinimum?: SearchProfileView(state: SearchSamples.rest(SearchSamples.minimum), zone: SearchSamples.zone)
        case .searchCoach?:
            SearchProfileView(state: searchFrame { $0.coach = true }, zone: SearchSamples.zone, onCoachDone: { _, _ in leave() })
        case .searchVoice?:
            SearchProfileView(state: searchFrame { $0.playback = SearchPlayback(kind: .voice, positionMs: 6_000, durationMs: 14_000) },
                              zone: SearchSamples.zone)
        case .searchViewer?:
            SearchProfileView(state: searchFrame { $0.viewerAt = 2 }, zone: SearchSamples.zone, onCloseViewer: leave)
        case .searchLoading?: SearchProfileView(state: SearchUiState(), zone: SearchSamples.zone)
        case .searchFailed?:
            SearchProfileView(state: { var s = SearchUiState(); s.loading = false; s.failure = .network; return s }(),
                              zone: SearchSamples.zone)
        case .searchEmpty?:
            SearchProfileView(state: { var s = SearchUiState(); s.loading = false; return s }(), zone: SearchSamples.zone)
        case .chatTutorial?: ChatTutorialScreen(name: ChatSamples.date.match.name, onBack: leave)
        case .chatStart?: ChatScreen(ui: ChatSamples.b, zone: DateSamples.zone, onBack: leave)
        case .chatThread?: ChatScreen(ui: ChatSamples.c, zone: DateSamples.zone, onBack: leave)
        case .chatGuide?: ChatScreen(ui: ChatSamples.d, zone: DateSamples.zone, onBack: leave)
        case .chatLoadFailed?: ChatScreen(ui: ChatSamples.i, zone: DateSamples.zone, onBack: leave)
        case .chatSendFailed?: ChatScreen(ui: ChatSamples.j, zone: DateSamples.zone, onBack: leave)
        case .changeC?, .changeD?, .changeE?, .changeG?, .changeI?, .changeK?, .changeL?:
            ChangeSamples.frame(String(state.dropFirst(3)))
        case .chatUpdateA?, .chatUpdateB?, .chatUpdateC?, .chatUpdateD?, .chatUpdateE?, .chatUpdateF?:
            ChatUpdateSamples.frame(state)
        case .changeUpdateA?, .changeUpdateB?, .changeUpdateC?, .changeUpdateD?, .changeUpdateE?, .changeUpdateF?, .changeUpdateG?:
            ChangeSamples.frame(state)
        case .endA?, .endB?, .endC?, .endD?, .endE?, .endF?, .endG?, .endH?, .endI?, .endJ?, .endK?, .endL?:
            DateEndSamples.frame(String(state.dropFirst(3)))
        case .cancelA?, .cancelB?, .cancelC?, .cancelD?, .cancelE?, .cancelF?, .cancelG?, .cancelH?:
            CancelSamples.frame(String(state.dropFirst(3)))
        // 217's rows open live on the demo date; the picture is the fallback the gallery draws if one is opened here.
        case .partnerEndedA?: PartnerEndedSamples.frame(.endedNotConfirmed)
        case .partnerEndedB?: PartnerEndedSamples.frame(.endedDidntFind)
        case .partnerEndedC?, .partnerEndedCChat?: PartnerEndedSamples.frame(.endedMet)
        case .partnerEndedD?: PartnerEndedSamples.frame(.confirmedYou)
        case .partnerEndedE?: PartnerEndedSamples.frame(.endedUncomfortable)
        case .closedMet?: PartnerEndedSamples.closed(.met)
        case .closedBoth?: PartnerEndedSamples.closed(.both)
        case .closedYou?, .closedYouChat?: PartnerEndedSamples.closed(.you)
        case .closedOther?: PartnerEndedSamples.closed(.other)
        case .closedNobody?: PartnerEndedSamples.closed(.nobody)
        case .goneBeforeMeet?: PartnerEndedSamples.closed(.goneBeforeMeet)
        case .goneHere?: PartnerEndedSamples.closed(.goneHere)
        case .goneNotHere?: PartnerEndedSamples.closed(.goneNotHere)
        case .dateStillOnAlert?:
            SettingsPlaceholderView(disabled: dateLockedTabs, disabledHint: DateCopy.tabHint)
                .dateStillOnAlert(Binding(get: { "Leonie" }, set: { if $0 == nil { leave() } }))
        // 201's rows open live; the picture is the fallback: the card on the Date screen, the longest question for 201-long.
        case .matchMate?, .matchMateThree?: MatchMateSamples.dateFrame(question: MatchMateSamples.all[0].text)
        case .matchMateLong?: MatchMateSamples.dateFrame(question: MatchMateSamples.longest.text)
        case .matchMateNone?: MatchMateSamples.dateFrame(question: nil)
        // 211's rows are pictures of `ImHereSamples.frame`: the id after the ticket ("A" to "Q", "first", "gate").
        case .imHereA?, .imHereB?, .imHereC?, .imHereD?, .imHereE?, .imHereF?, .imHereG?, .imHereH?, .imHereI?,
             .imHereJ?, .imHereK?, .imHereL?, .imHereM?, .imHereN?, .imHereO?, .imHereP?, .imHereQ?, .imHereFirst?,
             .imHereFirstClosed?, .imHereGate?:
            ImHereSamples.frame(imHereFrameId(state), leave: leave)
        // 212's rows open live on the demo date; the picture is the fallback the gallery draws if one is opened here.
        case .dateUpdateA?: DateUpdateSamples.frame("A")
        case .dateUpdateB?: DateUpdateSamples.frame("B")
        case .dateUpdateG?: DateUpdateSamples.frame("G")
        case .dateUpdateJ?: DateUpdateSamples.frame("J")
        case .dateUpdateH?: DateUpdateSamples.frame("H")
        case .dateUpdateI?: DateUpdateSamples.frame("I")
        case .dateUpdateEnd?: DateUpdateSamples.frame("D-end").environment(\.dateScrollsToEnd, true)
        // 216's A and B rows open live on the demo date; the pictures are the gallery's fallback. C is the real step.
        case .addendumA?: ImHereSamples.frame("approx", leave: leave)
        case .addendumAPartner?: ImHereSamples.frame("approx-partner", leave: leave)
        case .addendumB?: ImHereSamples.frame("N-closed", leave: leave)
        case .addendumC?: ImHereSamples.locationStep(leave: leave)
        case .addendumD?: ImHereSamples.frame("C", leave: leave)
        // 215's rows open live on the demo date; the picture is the fallback the gallery draws if one is opened here.
        case .callOffA?, .callOffB?, .callOffC?, .callOffD?, .callOffE?, .callOffF?, .callOffG?, .callOffH?, .callOffI?,
             .callOffJ?, .callOffK?, .callOffL?:
            CallOffSamples.frame(String(state.dropFirst(3)))
        // The two walks are recordings of B on the live demo; as a picture they are B.
        case .callOffAgree?, .callOffExpire?: CallOffSamples.frame("B")
        case nil:
            // Loud, never a quiet fallback: a menu entry with no frame must be seen.
            Text("Unknown state \(state)")
                .font(F.manrope(15, .bold))
                .foregroundColor(.liqDanger)
        }
    }
}

/// The `ImHereSamples.frame` id of a 211 States row: `211A` is `A`, `211-first` is `first`.
func imHereFrameId(_ state: String) -> String {
    var id = String(state.dropFirst(3))
    if id.hasPrefix("-") { id.removeFirst() }
    return id
}

/// A frame over the app, with a way back: the States page's full-screen cover.
struct DevStateCover: View {
    let state: DevState
    let onClose: () -> Void

    var body: some View {
        // The close sits where the DEV tab does -- on the right edge, inside the gutter -- so it
        // covers no control of the frame.
        ZStack(alignment: .trailing) {
            CheckInGalleryFrame(state: state.id, leave: onClose)
            Button(action: onClose) {
                Text("C\nL\nO\nS\nE")
                    .font(F.manrope(9, .bold))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                    .frame(width: Spacing.screenGutter - Spacing.sm, height: ComponentSizes.controlHeight * 1.4)
                    .background(
                        UnevenRoundedRectangle(topLeadingRadius: Radius.errorBox, bottomLeadingRadius: Radius.errorBox)
                            .fill(Color.liqFg.opacity(0.82))
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Close the frame \(state.id)"))
        }
    }
}
#endif
