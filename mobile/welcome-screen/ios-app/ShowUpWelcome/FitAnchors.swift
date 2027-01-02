//
//  FitAnchors.swift
//  ShowUp · a view's frame, published for the fit tests -- the twin of Android's `testTag`
//
//  The Compose fit harness reads tagged nodes' boxes to hold geometry the ticket promises -- the
//  action bar on the TabBar, the coach above the buttons and under nothing. SwiftUI has no tags, and
//  the iOS harness's pixel probes cannot tell a centred pill from the chips under it, so a view that
//  a fit test measures publishes its frame here, in window coordinates, and the test reads them from
//  the window it hosts. Nothing in the app reads the preference; an unread one costs a dictionary entry.
//
//  Frames, not anchors: a `CGRect` is `Sendable`, so the key's default can be a stored `let` -- the
//  shape `UpliftFieldFrameKey` already has -- with no static state for strict concurrency to question.
//

import SwiftUI

struct FitFrameKey: PreferenceKey {
    static let defaultValue: [String: CGRect] = [:]

    static func reduce(value: inout [String: CGRect], nextValue: () -> [String: CGRect]) {
        value.merge(nextValue()) { _, new in new }
    }
}

extension View {
    /// Publishes this view's frame, in window coordinates, under `id`, for the fit tests.
    func fitAnchor(_ id: String) -> some View {
        background(GeometryReader { g in
            Color.clear.preference(key: FitFrameKey.self, value: [id: g.frame(in: .global)])
        })
    }

    /// `fitAnchor(id)` when there is an id, the view as it is when there is not.
    @ViewBuilder func fitAnchor(ifGiven id: String?) -> some View {
        if let id { fitAnchor(id) } else { self }
    }
}

/// One touch area, in window coordinates, and whether it sits in a bar pinned over a scroll. A
/// control in the scroll lying under that bar at rest is passing beneath it, not sharing its place,
/// and only the structure can tell the two apart -- a card wholly below the bar's top edge looks,
/// by position alone, like part of the bar. `modal`: in a sheet over the screen, under whose backdrop
/// nothing answers -- the sheet's panel covers the controls below it, so position cannot tell either.
struct FitTap: Equatable, Sendable {
    let frame: CGRect
    let pinned: Bool
    var modal = false
}

/// Every touch area a fit test measures. The tap floor and "no two on each other" are about the area
/// a finger hits, which for `overflowTapTarget` is not the drawn frame (the 4 Nov 2026 device audit).
/// Like `FitFrameKey`, nothing in the app reads it.
struct FitTapKey: PreferenceKey {
    static let defaultValue: [FitTap] = []

    static func reduce(value: inout [FitTap], nextValue: () -> [FitTap]) {
        value.append(contentsOf: nextValue())
    }
}

private struct FitTapPinnedKey: EnvironmentKey {
    static let defaultValue = false
}

private struct FitTapModalKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// True inside a bar pinned over a scroll, for `fitTapArea`.
    var fitTapPinned: Bool {
        get { self[FitTapPinnedKey.self] }
        set { self[FitTapPinnedKey.self] = newValue }
    }

    /// True inside a sheet over the screen, for `fitTapArea`.
    var fitTapModal: Bool {
        get { self[FitTapModalKey.self] }
        set { self[FitTapModalKey.self] = newValue }
    }
}

private struct FitTapArea: ViewModifier {
    @Environment(\.fitTapPinned) private var pinned
    @Environment(\.fitTapModal) private var modal

    func body(content: Content) -> some View {
        content.background(GeometryReader { g in
            Color.clear.preference(key: FitTapKey.self,
                                   value: [FitTap(frame: g.frame(in: .global), pinned: pinned, modal: modal)])
        })
    }
}

extension View {
    /// Publishes this view's frame as a touch area, for the fit tests' tap checks.
    func fitTapArea() -> some View {
        modifier(FitTapArea())
    }

    /// Marks this subtree as a bar pinned over a scroll, for the fit tests' tap checks.
    func fitPinnedBar() -> some View {
        environment(\.fitTapPinned, true)
    }

    /// Marks this subtree as a sheet over the screen, for the fit tests' tap checks.
    func fitModal() -> some View {
        environment(\.fitTapModal, true)
    }
}

#if DEBUG
/// A hosted unit test has no VoiceOver tree to activate (FitDevices.swift). Capture the same
/// title and action passed to Button, along with SwiftUI's resolved enabled state.
@MainActor
struct FitButton {
    let isEnabled: Bool
    let action: () -> Void
}

struct FitButtonKey: PreferenceKey {
    static let defaultValue: [String: FitButton] = [:]

    static func reduce(value: inout [String: FitButton], nextValue: () -> [String: FitButton]) {
        value.merge(nextValue()) { _, new in new }
    }
}

/// Apply inside `.disabled` so its environment change reaches the probe.
struct FitButtonProbe: ViewModifier {
    let title: String
    let action: () -> Void
    @Environment(\.isEnabled) private var enabled

    func body(content: Content) -> some View {
        content.preference(key: FitButtonKey.self, value: [title: FitButton(isEnabled: enabled, action: action)])
    }
}
#endif

/// The ids, one place, so the screens and the tests cannot spell one differently.
enum FitAnchorID {
    static let searchTopBar = "search-top-bar"
    static let searchStack = "search-stack"
    static let searchActionBar = "search-action-bar"
    static let searchLike = "search-like"
    static let searchCoach = "search-coach"
    static let searchMeetLine = "search-meet-line"
    static let searchMeetCount = "search-meet-count"
    static let tabBar = "tab-bar"

    // The Premium grid and the Likes tab (SHOWUP-185, 186).
    static let searchGrid = "search-grid"
    static let likesList = "likes-list"
    static let likesEmpty = "likes-empty"
    static let likesEmptyAction = "likes-empty-action"
    static let undoToast = "undo-toast"
    static let sorryButton = "sorry-button"
    static let backPill = "back-pill"
    static let viewProfile = "view-profile"
    static func gridCard(_ userId: String) -> String { "grid-card-\(userId)" }
    static func gridMeta(_ userId: String) -> String { "grid-meta-\(userId)" }
    static func likesCard(_ userId: String) -> String { "likes-card-\(userId)" }

    // The Search location gate (SHOWUP-188).
    static let gateCta = "location-gate-cta"
    static let gateHeadline = "location-gate-headline"

    // The media step's filled video card (SHOWUP-161 / SHOWUP-191 item 4).
    static let mediaRecordedLabel = "media-recorded-label"
    static let mediaRetake = "media-retake"
    static let mediaDelete = "media-delete"
    /// That whole row, inside its padding: the width the one-line form has to fit.
    static let mediaRecordedRow = "media-recorded-row"

    /// `ModalShell`'s cream surface as drawn (not its run into the home indicator's inset): every sheet on it is as
    /// tall as its content, at most the 88 % cap (SHOWUP-195, `ModalShellFitTests`).
    static let modalShell = "modal-shell"
    /// The frame `SheetScaffold` docks that surface in (the screen inside its safe area, risen with the sheet): its
    /// foot is the sheet's foot, and 88 % of its height the cap.
    static let modalShellDock = "modal-shell:dock"

    // The date location gate (SHOWUP-195 G, kept by SHOWUP-211): its card and its late pill.
    static let dateGateCard = "date-gate:card"
    static let dateGatePill = "date-gate:pill"
    /// The gate headline's widest word as drawn, published by `FitWords`.
    static let dateGateHeadlineWord = "date-gate:headline-word"

    // I'm here (SHOWUP-211): the bar, the status bar's K button, the sheets' parts and the scanner's, for the screens'
    // tests and the fit sweep. Android's `IM_HERE_*` test tags.
    static let imHereBar = "imhere:bar"
    static let imHereBarText = "imhere:bar-text"
    /// A's `I'm here`, and B's disabled `From {meet − 10}` in the same place.
    static let imHereBarButton = "imhere:bar-button"
    /// C's `Show my code` and `Scan {name}'s code`.
    static let imHereBarShow = "imhere:bar-show"
    static let imHereBarScan = "imhere:bar-scan"
    /// K's `{name} is here`. The bar, its tile and End date keep Date 06's anchors: one bar, one set of names.
    static let statusBarPartner = "end:bar-partner"
    /// K's and M's two lines: the width their longest word has to fit.
    static let statusBarText = "end:bar-text"
    static let imHereSheet = "imhere:sheet"
    static let imHereCircle = "imhere:circle"
    static let imHereTitle = "imhere:title"
    static let imHereBody = "imhere:body"
    static let imHerePrimary = "imhere:primary"
    static let imHereSecondary = "imhere:secondary"
    static let imHereQuiet = "imhere:quiet"
    static let imHereConfirmed = "imhere:confirmed"
    static let imHereCodeCard = "imhere:code-card"
    static let imHereCode = "imhere:code"
    static let imHereCodePending = "imhere:code-pending"
    static let imHereIceBreaker = "imhere:ice-breaker"
    static let imHereScanner = "imhere:scanner"
    static let imHereScannerClose = "imhere:scanner-close"
    static let imHereViewfinder = "imhere:viewfinder"
    static let imHereScanLine = "imhere:scan-line"
    static let imHereScanHint = "imhere:scan-hint"
    static let imHereScanError = "imhere:scan-error"
    static let imHereScanRetry = "imhere:scan-retry"
    /// The scanner's middle (the room) and what is laid out in it: taller than the room, the middle scrolls.
    static let imHereScanMiddle = "imhere:scan-middle"
    static let imHereScanContent = "imhere:scan-content"
    /// N's two buttons on the Date screen's hoisted card.
    static let imHereCardTap = "date:im-here-tap"
    static let imHereCardScan = "date:im-here-scan"
    /// Frame B's (after meet + 30): its `Open chat` and the window line over the scan.
    static let imHereCardOpen = "date:im-here-open"
    static let imHereCardClosedLine = "date:im-here-closed-line"

    // Match Mate's card on the Date screen (SHOWUP-201): the parts the fit tests hold inside the panel.
    static let matchMate = "date:match-mate"
    static let matchMateEyebrow = "match-mate:eyebrow"
    static let matchMatePanel = "match-mate:panel"
    static let matchMateQuestion = "match-mate:question"
    static let matchMateButton = "match-mate:button"

    // Search 01's interim no-results screen (27 Oct 2026).
    static let searchEmptyCta = "search-empty-cta"
    static let searchEmptyHeadline = "search-empty-headline"
}
