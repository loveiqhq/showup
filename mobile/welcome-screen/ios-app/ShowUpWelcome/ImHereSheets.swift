// ImHereSheets.swift
// ShowUp · D, E, F, G, H, I, J, L and Q -- every I'm here sheet (SHOWUP-211, Date 03), and the Report entry's "Tap I'm
// here first", from `screen-imhere-reference.jsx`. Android's `ImHereSheets.kt`.
//
// ONE MODAL SHELL. `ImHereSheetHost` keeps a single `ModalShell` up while the popup is a sheet and swaps what is in it,
// as the reference's `useImHere` does (React keeps the same `ModalShell` mounted when only its children change): D
// becoming H does not drop one sheet and raise another. The swap itself is instant -- R16 allows the shell's own slide
// and nothing invented. The scanner (O, P) is not a sheet: it is full screen (`ImHereScanner`).
//
// THE BUTTONS ARE DATA. Which buttons a sheet draws, in which order, with which words and which of the model's verbs
// each runs, is decided by plain functions (`imHereErrorButtons` and the rest), tested with no view; the sheets draw
// them. Android's screen tests click each button; these read the same answers from the functions.
//
// BUSY. While a scan or `Yes, {name} is here` is on its way (`ImHereUi.busy`) J's two buttons are inert and Yes sits at
// .6, the waiting look every date sheet has (`SheetPrimaryButton`).
//
// THE CODE IS THE SERVER'S. H, I and L draw the token `GET /dates/:id/im-here/code` answered, as a real QR, where the
// reference draws its placeholder pattern: inside the white card (pad 16, radius 22), at 196, modules in the ink. While
// it loads, or after a load failed, the card keeps its size with a neutral square in it and no words -- the ticket has
// no frame and no copy for either, and the 5 s refresh asks again while the sheet is up.
//
// Every number is the reference's; every string is `ImHereCopy`'s.

import CoreGraphics
import SwiftUI
import UIKit

// MARK: - what the sheets answer with

/// The model's verbs, as the host wires them. Android's `ImHereActions`.
struct ImHereActions {
    /// D's Cancel; Not now on E, F, G; Done on H, I, L; Let's go on Q; the scanner's ✕; their scrims.
    var onClose: () -> Void = {}
    /// Try again on E, F, G and P.
    var onRetry: () -> Void = {}
    /// E's and G's second button: `Show your code instead`, or `Scan {name}'s code` once {name} is here.
    var onAlternative: () -> Void = {}
    /// A's `Open settings`.
    var onOpenSettings: () -> Void = {}
    /// H's and L's link `Confirm {name} is here instead`.
    var onPartnerGuard: () -> Void = {}
    /// J's `Not yet` and its scrim.
    var onNotYet: () -> Void = {}
    /// J's `Yes, {name} is here`.
    var onConfirmPartner: () -> Void = {}

    /// The closure `verb` names.
    func run(_ verb: ImHereVerb) {
        switch verb {
        case .close: onClose()
        case .retry: onRetry()
        case .alternative: onAlternative()
        case .openSettings: onOpenSettings()
        case .partnerGuard: onPartnerGuard()
        case .notYet: onNotYet()
        case .confirmPartner: onConfirmPartner()
        }
    }
}

/// The host's wiring: every sheet button to its verb on `model` (nil before the date's model exists: nothing runs).
/// Android's `ImHereViewModel.actions()`.
@MainActor
func imHereActions(_ model: ImHereModel?) -> ImHereActions {
    ImHereActions(
        onClose: { model?.close() },
        onRetry: { model?.retry() },
        onAlternative: { model?.alternative() },
        onOpenSettings: { model?.openSettings() },
        onPartnerGuard: { model?.openPartnerGuard() },
        onNotYet: { model?.notYet() },
        onConfirmPartner: { model?.confirmPartner() })
}

/// What a sheet's button runs.
enum ImHereVerb: Equatable, Sendable {
    case close, retry, alternative, openSettings, partnerGuard, notYet, confirmPartner
}

/// How a sheet's button is drawn: `PROOF_BTN.primary`, `.secondary` or `.quiet`.
enum ImHereButtonKind: Equatable, Sendable {
    case primary, secondary, quiet
}

/// One button of a sheet: how it is drawn, its words, what it runs, its mark, and whether a secondary's ink is muted
/// (J's `Not yet`).
struct ImHereButtonSpec: Equatable {
    let kind: ImHereButtonKind
    let label: String
    let verb: ImHereVerb
    var icon: BrandIcon? = nil
    var muted = false
}

/// E (no fix), G (too far), F (not saved) and A (precise location is off, addendum 1).
enum ImHereErrorKind: Equatable, Sendable {
    case noFix, far, save, approx
}

/// H (first to tap, confirmed), I (Show your code instead, not confirmed), the bar's `Show my code` after + 30 and L (from K's `{name} is here`).
enum ImHereQrKind: Equatable, Sendable {
    case confirmed, fallback, closed, arrived
}

/// D: `Cancel`.
func imHereLocatingButtons() -> [ImHereButtonSpec] {
    [ImHereButtonSpec(kind: .secondary, label: ImHereCopy.cancel, verb: .close)]
}

/// E, G, F and A: `Try again` -- on A, `Open settings` in its place (the same primary pill); on E, G and A the secondary -- `Show your code instead` with `users`, or `Scan {name}’s code`
/// with `camera` once {name} is here; and `Not now`. F has no secondary. No distance anywhere.
func imHereErrorButtons(_ kind: ImHereErrorKind, name: String, partnerHere: Bool) -> [ImHereButtonSpec] {
    var buttons = [kind == .approx
        ? ImHereButtonSpec(kind: .primary, label: ImHereCopy.openSettings, verb: .openSettings)
        : ImHereButtonSpec(kind: .primary, label: ImHereCopy.tryAgain, verb: .retry)]
    if kind != .save {
        buttons.append(partnerHere
            ? ImHereButtonSpec(kind: .secondary, label: ImHereCopy.named(ImHereCopy.scanCode, name), verb: .alternative,
                               icon: .camera)
            : ImHereButtonSpec(kind: .secondary, label: ImHereCopy.showCodeInstead, verb: .alternative, icon: .users))
    }
    buttons.append(ImHereButtonSpec(kind: .quiet, label: ImHereCopy.notNow, verb: .close))
    return buttons
}

/// H, I and L: `Done`, and on H and L the link `Confirm {name} is here instead`.
func imHereQrButtons(_ kind: ImHereQrKind, name: String) -> [ImHereButtonSpec] {
    var buttons = [ImHereButtonSpec(kind: .primary, label: ImHereCopy.done, verb: .close)]
    // Confirming {name} needs your own I'm here, which I and the closed window do not have.
    if kind == .confirmed || kind == .arrived {
        buttons.append(ImHereButtonSpec(kind: .quiet, label: ImHereCopy.named(ImHereCopy.confirmInstead, name),
                                        verb: .partnerGuard))
    }
    return buttons
}

/// J: `Not yet` (the secondary, muted) FIRST and `Yes, {name} is here` second. The one deliberate step; no undo.
func imHereGuardButtons(name: String) -> [ImHereButtonSpec] {
    [ImHereButtonSpec(kind: .secondary, label: ImHereCopy.notYet, verb: .notYet, muted: true),
     ImHereButtonSpec(kind: .primary, label: ImHereCopy.named(ImHereCopy.guardYes, name), verb: .confirmPartner)]
}

/// Q: `Let’s go`.
func imHereBothButtons() -> [ImHereButtonSpec] {
    [ImHereButtonSpec(kind: .primary, label: ImHereCopy.letsGo, verb: .close)]
}

/// The popups drawn as a sheet; the other two are the full-screen scanner.
let imHereSheetPopups: Set<ImHerePopup> = [
    .locating, .noFix, .notSaved, .tooFar, .approx, .qrFirst, .qrFallback, .qrClosed, .qrArrived, .partnerGuard,
    .bothHere,
]

/// O and P.
let imHereScannerPopups: Set<ImHerePopup> = [.scanner, .scanFailed]

/// The scanner covers the screen: nothing under it is blurred, touched or read out by VoiceOver.
func imHereCovers(_ popup: ImHerePopup?) -> Bool { popup.map { imHereScannerPopups.contains($0) } ?? false }

/// A sheet is up over the screen: the screen under it is blurred as `ModalShell`'s backdrop.
func imHereBlurs(_ popup: ImHerePopup?) -> Bool { popup.map { imHereSheetPopups.contains($0) } ?? false }

/// Whether a sheet's button takes a tap: J's two are inert while the confirm is on its way (`busy`); the quiet links are
/// on sheets that are never busy.
func imHereButtonTakesTap(_ spec: ImHereButtonSpec, busy: Bool) -> Bool { spec.kind == .quiet || !busy }

/// The sheet's spoken title: its headline, named.
func imHereSheetLabel(_ popup: ImHerePopup, name: String) -> String {
    let template: String
    switch popup {
    case .locating: template = ImHereCopy.locatingTitle
    case .noFix: template = ImHereCopy.noFixTitle
    case .notSaved: template = ImHereCopy.notSavedTitle
    case .tooFar: template = ImHereCopy.tooFarTitle
    case .approx: template = ImHereCopy.approxTitle
    case .qrFirst: template = ImHereCopy.qrFirstTitle
    case .qrFallback, .qrClosed: template = ImHereCopy.qrFallbackTitle
    case .qrArrived: template = ImHereCopy.qrArrivedTitle
    case .partnerGuard: template = ImHereCopy.guardTitle
    case .bothHere: template = ImHereCopy.bothTitle
    case .scanner, .scanFailed: template = ImHereCopy.scanCode
    }
    return ImHereCopy.named(template, name)
}

/// A headline as the reference writes it: `template` named, its `<em>` run (`ImHereCopy.emphasis`) italic. A plain
/// `<em>` in an `h3` -- not `.su-underlined` -- so italic in the headline's own 700 and no wash, as the sheet draws it.
/// Runs of (text, italic).
func imHereHeadline(_ template: String, name: String) -> [(String, Bool)] {
    guard let em = ImHereCopy.emphasis[template], template.hasSuffix(em) else {
        return [(ImHereCopy.named(template, name), false)]
    }
    let lead = String(template.dropLast(em.count))
    return [(ImHereCopy.named(lead, name), false), (em, true)]
}

/// The code's side in the sheet, as the reference sizes `ImHereCode` there.
let imHereCodeSize: CGFloat = 196

/// Under the code, inside the card: the reference's `<svg>` is inline, so it stands on the baseline of a line in the
/// sheet's inherited 16 px Manrope and that line's descent hangs below it -- round(0.300 x 16) = 5 px. The rendered
/// reference has the card 230 x 235, not square, and everything under it 5 lower (Android's Task 5 pixel audit).
let imHereCodeLineDescent: CGFloat = 5

/// The code's spoken name: the reference's `aria-label="Your I'm here code"` on `ImHereCode`, with the typographic
/// apostrophe every I'm here string carries. Not on screen, so not in `ImHereCopy` (whose list is the ticket's).
let imHereCodeLabel = "Your I’m here code"

/// The code's side in pixels at `scale` pixels a point.
func imHereCodePixels(side: CGFloat = imHereCodeSize, scale: CGFloat) -> Int { Int((side * max(scale, 1)).rounded()) }

/// `token` as an image `side` points square at `scale` pixels a point: modules in the ink on the card's white, whole
/// pixels each (never blurred), no quiet zone of its own -- the card's 16 is it. Nil when Core Image draws nothing.
func imHereCodeImage(_ token: String, side: CGFloat = imHereCodeSize, scale: CGFloat) -> CGImage? {
    let px = imHereCodePixels(side: side, scale: scale)
    guard let matrix = try? ImHereQr.encode(token) else { return nil }
    return try? ImHereQr.image(matrix, sizePx: px, quietModules: 0, dark: ArgbToken.fg, light: ArgbToken.elevated)
}

/// The last code drawn, by token and pixel size (the 6b review's M2): H, I and L ask for the same picture on every redraw
/// -- the host redraws each second -- and Core Image is not asked again for it. Android's `remember(token, px)`. One
/// entry: one code is on screen at a time, and a new token or size draws again.
@MainActor
final class ImHereCodeImages {
    static let shared = ImHereCodeImages()

    private var token: String?
    private var px = 0
    private var drawn: CGImage?
    /// How many times Core Image was asked: the tests' count.
    private(set) var draws = 0

    func image(_ token: String, scale: CGFloat) -> CGImage? {
        let px = imHereCodePixels(scale: scale)
        if token == self.token, px == self.px, let drawn { return drawn }
        draws += 1
        let image = imHereCodeImage(token, scale: scale)
        self.token = token
        self.px = px
        drawn = image
        return image
    }
}

// MARK: - the sheets over a screen

/// `content` (whatever the host draws) with the I'm here sheets and the scanner over it: blurred as `ModalShell`'s
/// backdrop blurs, arriving with the sheet. The scanner covers everything, so nothing under it is blurred, and nothing
/// under it is read out either: VoiceOver meets the scanner alone.
///
/// `question` is Q's ice breaker, resolved by the host from Date 10's list (`imHere.iceBreakerId`); nil draws Q
/// without the card, as Date 10 draws no card with no list. `scanner` is the camera's (`ImHereCameraScanner`), or the
/// reference's viewfinder with no camera (previews, tests, the States page). Both closures are always passed by label.
/// `scanner` is main-actor: it builds a view, which is main-actor, and a sample written outside any actor (the frames)
/// would otherwise build it from a nonisolated closure -- an error under Swift 6.
struct ImHereOver<Scanner: View, Content: View>: View {
    let ui: ImHereUi
    let name: String
    let place: String
    let question: String?
    let actions: ImHereActions
    @ViewBuilder let scanner: @MainActor () -> Scanner
    @ViewBuilder let content: () -> Content

    var body: some View {
        let sheet = imHereBlurs(ui.popup)
        let covered = imHereCovers(ui.popup)
        ZStack {
            content()
                .modalShellBackdrop(sheet)
                .accessibilityHidden(covered)
            ImHereSheetHost(ui: ui, name: name, place: place, question: question, actions: actions)
            if covered { scanner() }
        }
    }
}

/// The one shell while the popup is a sheet, holding the sheet the popup names.
struct ImHereSheetHost: View {
    let ui: ImHereUi
    let name: String
    let place: String
    let question: String?
    let actions: ImHereActions

    var body: some View {
        if let popup = ui.popup, imHereSheetPopups.contains(popup) {
            ModalShell(
                label: imHereSheetLabel(popup, name: name),
                // J's scrim is its Not yet; every other sheet's closes it.
                onDismiss: { _ in
                    if popup == .partnerGuard { actions.onNotYet() } else { actions.onClose() }
                },
                // Pad 14 24 22; D's own bottom is 26.
                contentPadding: EdgeInsets(top: 14, leading: 24, bottom: popup == .locating ? 26 : 22, trailing: 24)
            ) {
                sheet(popup)
                    .frame(maxWidth: .infinity)
                    .fitAnchor(FitAnchorID.imHereSheet)
                    // A sheet that replaces another inside the same shell is no new screen for VoiceOver: say it.
                    .onChange(of: popup) { _, now in
                        UIAccessibility.post(notification: .screenChanged, argument: imHereSheetLabel(now, name: name))
                    }
            }
            .fitModal()
        }
    }

    @ViewBuilder private func sheet(_ popup: ImHerePopup) -> some View {
        switch popup {
        case .locating:
            ImHereLocatingSheet(place: place, onCancel: actions.onClose)
        case .noFix:
            ImHereErrorSheet(kind: .noFix, name: name, place: place, partnerHere: ui.partnerHere, actions: actions)
        case .notSaved:
            ImHereErrorSheet(kind: .save, name: name, place: place, partnerHere: ui.partnerHere, actions: actions)
        case .tooFar:
            ImHereErrorSheet(kind: .far, name: name, place: place, partnerHere: ui.partnerHere, actions: actions)
        case .approx:
            ImHereErrorSheet(kind: .approx, name: name, place: place, partnerHere: ui.partnerHere, actions: actions)
        case .qrFirst:
            ImHereQrSheet(kind: .confirmed, name: name, code: ui.code, actions: actions)
        case .qrFallback:
            ImHereQrSheet(kind: .fallback, name: name, code: ui.code, actions: actions)
        case .qrClosed:
            ImHereQrSheet(kind: .closed, name: name, code: ui.code, actions: actions)
        case .qrArrived:
            ImHereQrSheet(kind: .arrived, name: name, code: ui.code, actions: actions)
        case .partnerGuard:
            PartnerHereGuard(name: name, busy: ui.busy, actions: actions)
        case .bothHere:
            BothHereSheet(name: name, question: question, onClose: actions.onClose)
        case .scanner, .scanFailed:
            EmptyView()
        }
    }
}

// MARK: - the parts every sheet shares

/// `su-pulse-ring`'s two values over one beat.
private struct HeroPulseValues {
    var scale: CGFloat = 1
    var opacity: Double = 0.55
}

/// D's `su-pulse-ring` on the pin: a disc of `color` at the circle's size, 1 → 2.6 and .55 → 0 by 70 %, every 1.8 s on
/// the brand curve -- the Date screen's unread ring's keyframes (`MatchAvatar`).
private struct HeroPulse: View {
    let color: Color

    var body: some View {
        Circle()
            .fill(color)
            .keyframeAnimator(initialValue: HeroPulseValues(), repeating: true) { ring, v in
                ring.scaleEffect(v.scale).opacity(v.opacity)
            } keyframes: { _ in
                let rise = Motion.pulseRing * 0.7
                let curve = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.22, y: 1),
                                             endControlPoint: UnitPoint(x: 0.36, y: 1))
                KeyframeTrack(\.scale) {
                    LinearKeyframe(2.6, duration: rise, timingCurve: curve)
                    LinearKeyframe(2.6, duration: Motion.pulseRing - rise)
                }
                KeyframeTrack(\.opacity) {
                    LinearKeyframe(0, duration: rise, timingCurve: curve)
                    LinearKeyframe(0, duration: Motion.pulseRing - rise)
                }
            }
            .accessibilityHidden(true)
    }
}

/// The headline: Lora 700 26 / 1.15, −0.01em, centred, pretty, at most `maxWidth` (nil: the sheet's width), its italic
/// run in Lora 700 italic.
private struct ImHereTitle: View {
    let runs: [(String, Bool)]
    var maxWidth: CGFloat? = 310

    var body: some View {
        headline()
            .frame(maxWidth: maxWidth)
            .fitAnchor(FitAnchorID.imHereTitle)
            .accessibilityAddTraits(.isHeader)
    }

    private func headline() -> PrettyText {
        var text = PrettyText(runs: runs, font: chatFont(PS.loraBold, 26, .bold), lineHeight: 26 * 1.15, color: .liqFg,
                              emphasisFont: chatFont(PS.loraBoldItalic, 26, .bold), emphasisColor: nil, centered: true)
        text.tracking = -0.01 * 26
        return text
    }
}

/// `ProofSheetHero`: the circle 80 (8 above, `tint`, the icon 34 / 2.2 in `color`), the title (16 above and 8 below)
/// and the body (15 / 1.5 muted, at most 310, pretty, 22 below).
///
/// `pulse` is D's ring. It is positioned in the kit, so it paints over the title as it spreads: the circle is lifted
/// above its siblings here for the same order. Reduced motion: no ring at all.
private struct ProofSheetHero: View {
    let icon: BrandIcon
    let title: [(String, Bool)]
    let text: String?
    var tint: Color = Color.liqPurple.opacity(0.12)
    var color: Color = .liqPurple
    var pulse = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Circle().fill(tint)
                if pulse && !reduceMotion { HeroPulse(color: color) }
                BrandIconView(icon: icon, size: 34, stroke: 2.2, tint: color)
            }
            .frame(width: 80, height: 80)
            .fitAnchor(FitAnchorID.imHereCircle)
            .padding(.top, 8)
            .zIndex(1)
            .accessibilityHidden(true)
            ImHereTitle(runs: title)
                .padding(.top, 16)
            if let text {
                PrettyText(text, font: chatFont(PS.manropeRegular, 15, .regular), lineHeight: 15 * 1.5, color: .liqMuted,
                           centered: true)
                    .frame(maxWidth: 310)
                    .fitAnchor(FitAnchorID.imHereBody)
                    .padding(.top, 8)
                    .padding(.bottom, 22)
            } else {
                Color.clear.frame(height: 8)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// `PROOF_BTN.quiet`: no fill, no border, min-h 44, pad 0 16, Manrope 600 14 muted.
private struct QuietButton: View {
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(F.manrope(14, .semibold))
                .foregroundColor(.liqMuted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
                .fitTapArea()
        }
        .buttonStyle(PressScale())
        .fitAnchor(FitAnchorID.imHereQuiet)
    }
}

/// One button drawn from its spec: the shared sunset primary (h 56, radius 18, 16.5 / 700), the white secondary (h 50,
/// radius 16, the soft border, 14.5 / 700, the ink -- muted on J's Not yet -- and a 17 / 2.2 mark 8 before the label),
/// or the quiet text button, centred. `busy` holds a confirm on its way: the secondary inert, the primary waiting.
private struct ImHereButton: View {
    let spec: ImHereButtonSpec
    let actions: ImHereActions
    var busy = false

    var body: some View {
        let inert = !imHereButtonTakesTap(spec, busy: busy)
        switch spec.kind {
        case .primary:
            SheetPrimaryButton(label: spec.label, waiting: inert, anchor: FitAnchorID.imHerePrimary,
                               action: { actions.run(spec.verb) })
        case .secondary:
            SheetSecondaryButton(label: spec.label, inert: inert, anchor: FitAnchorID.imHereSecondary,
                                 textColor: spec.muted ? .liqMuted : .liqFg, leadingIcon: spec.icon, leadingIconSize: 17,
                                 leadingGap: 8, action: { actions.run(spec.verb) })
        case .quiet:
            QuietButton(label: spec.label, action: { actions.run(spec.verb) })
                .frame(maxWidth: .infinity)
        }
    }
}

/// A sheet's buttons in their order, `spacing` apart.
private struct ImHereButtons: View {
    let specs: [ImHereButtonSpec]
    let spacing: CGFloat
    let actions: ImHereActions
    var busy = false

    var body: some View {
        VStack(spacing: spacing) {
            ForEach(Array(specs.enumerated()), id: \.offset) { _, spec in
                ImHereButton(spec: spec, actions: actions, busy: busy)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - D · checking

/// D: the pin with its pulse, `Checking your location…`, `Stay at your meeting point, {place}. …`, and `Cancel`.
struct ImHereLocatingSheet: View {
    let place: String
    let onCancel: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ProofSheetHero(icon: .mapPin, title: [(ImHereCopy.locatingTitle, false)],
                           text: ImHereCopy.placed(ImHereCopy.locatingBody, place), pulse: true)
            ImHereButtons(specs: imHereLocatingButtons(), spacing: 10, actions: ImHereActions(onClose: onCancel))
        }
    }
}

// MARK: - E · F · G · nothing is stored

/// E, G and F: the danger hero (`rgba(251,50,59,.10)`, the icon in `--liq-danger`), then a column, gap 10:
/// `imHereErrorButtons`. No distance anywhere.
struct ImHereErrorSheet: View {
    let kind: ImHereErrorKind
    let name: String
    let place: String
    let partnerHere: Bool
    let actions: ImHereActions

    var body: some View {
        VStack(spacing: 0) {
            hero
            ImHereButtons(specs: imHereErrorButtons(kind, name: name, partnerHere: partnerHere), spacing: 10,
                          actions: actions)
        }
    }

    private var hero: ProofSheetHero {
        let tint = Color.liqDanger.opacity(0.10)
        switch kind {
        case .noFix:
            return ProofSheetHero(icon: .mapPin, title: [(ImHereCopy.noFixTitle, false)], text: ImHereCopy.noFixBody,
                                  tint: tint, color: .liqDanger)
        case .far:
            return ProofSheetHero(icon: .navigation, title: [(ImHereCopy.tooFarTitle, false)],
                                  text: ImHereCopy.placed(ImHereCopy.tooFarBody, place), tint: tint, color: .liqDanger)
        case .approx:
            return ProofSheetHero(icon: .mapPin, title: [(ImHereCopy.approxTitle, false)],
                                  text: ImHereCopy.placed(ImHereCopy.approxBody, place), tint: tint, color: .liqDanger)
        case .save:
            return ProofSheetHero(icon: .alertCircle, title: [(ImHereCopy.notSavedTitle, false)],
                                  text: ImHereCopy.notSavedBody, tint: tint, color: .liqDanger)
        }
    }
}

// MARK: - H · I · L · your code

/// Pad 14 24 22, centred. H only: the `Confirmed` eyebrow (pad 5 12, pill, green 12 %, `--liq-success-fg`, 12 / 800,
/// 0.05 px, uppercase, `check` 13 / 3, gap 6, 6 above). The title (Lora 700 26 / 1.15, −0.01em, 12 above and 6 below,
/// pretty), the body (14.5 / 1.5 muted, at most 310, pretty, 16 below), the code card, `Only works for this date,
/// tonight.` (12.5 / 600 subtle, 10 above and 18 below), `Done`, and on H and L `Confirm {name} is here instead` 6
/// under it.
struct ImHereQrSheet: View {
    let kind: ImHereQrKind
    let name: String
    let code: QrCode
    let actions: ImHereActions

    private var title: String {
        switch kind {
        case .confirmed: return ImHereCopy.qrFirstTitle
        case .fallback, .closed: return ImHereCopy.qrFallbackTitle
        case .arrived: return ImHereCopy.qrArrivedTitle
        }
    }

    private var text: String {
        switch kind {
        case .confirmed: return ImHereCopy.qrFirstBody
        case .fallback: return ImHereCopy.qrFallbackBody
        case .closed: return ImHereCopy.qrClosedBody
        case .arrived: return ImHereCopy.qrArrivedBody
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            if kind == .confirmed {
                HStack(spacing: 6) {
                    BrandIconView(icon: .check, size: 13, stroke: 3, tint: .liqSuccessFg)
                        .accessibilityHidden(true)
                    Text(ImHereCopy.confirmed.uppercased())
                        .font(F.manrope(12, .heavy))
                        .tracking(0.05)
                        .foregroundColor(.liqSuccessFg)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(Capsule().fill(Color.liqSuccess.opacity(0.12)))
                .fitAnchor(FitAnchorID.imHereConfirmed)
                .padding(.top, 6)
            }
            ImHereTitle(runs: imHereHeadline(title, name: name), maxWidth: nil)
                .padding(.top, 12)
            PrettyText(ImHereCopy.named(text, name), font: chatFont(PS.manropeRegular, 14.5, .regular),
                       lineHeight: 14.5 * 1.5, color: .liqMuted, centered: true)
                .frame(maxWidth: 310)
                .fitAnchor(FitAnchorID.imHereBody)
                .padding(.top, 6)
            ImHereCodeCard(code: code)
                .padding(.top, 16)
            Text(ImHereCopy.qrNote)
                .font(F.manrope(12.5, .semibold))
                .foregroundColor(.liqSubtle)
                .multilineTextAlignment(.center)
                .padding(.top, 10)
            ImHereButtons(specs: imHereQrButtons(kind, name: name), spacing: 6, actions: actions)
                .padding(.top, 18)
        }
        .frame(maxWidth: .infinity)
    }
}

/// The white card (pad 16, radius 22, 1 pt soft border, `--liq-shadow-sm`) around the code at 196. CSS draws the border
/// inside the box, so the padding here is 17 and the code keeps its 196; under it the inline code's line descent. The
/// card's 16 is the quiet zone: the code is drawn with none of its own, modules in the ink, whole pixels each.
private struct ImHereCodeCard: View {
    let code: QrCode

    @Environment(\.displayScale) private var displayScale

    var body: some View {
        drawn
            .padding(EdgeInsets(top: 17, leading: 17, bottom: 17 + imHereCodeLineDescent, trailing: 17))
            .background(ShadowedShape(shape: RoundedRectangle(cornerRadius: 22), fill: Color.liqElevated, shadows: shadowSm))
            .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(Color.liqBorderSoft, lineWidth: 1))
            .fitAnchor(FitAnchorID.imHereCodeCard)
    }

    /// The code's picture once the token is here and drawn: drawn once per token and size (`ImHereCodeImages`).
    private var image: CGImage? {
        guard case .ready(let token) = code else { return nil }
        return ImHereCodeImages.shared.image(token, scale: displayScale)
    }

    @ViewBuilder private var drawn: some View {
        if let image {
            Image(image, scale: displayScale, label: Text(imHereCodeLabel))
                .interpolation(.none)
                .resizable()
                .frame(width: imHereCodeSize, height: imHereCodeSize)
                .fitAnchor(FitAnchorID.imHereCode)
        } else {
            // Loading, or a load that failed: the code's place, held, with nothing invented in it.
            Rectangle()
                .fill(Color.liqRaised)
                .frame(width: imHereCodeSize, height: imHereCodeSize)
                .fitAnchor(FitAnchorID.imHereCodePending)
                .accessibilityHidden(true)
        }
    }
}

// MARK: - J · {name} is here

/// J: the `users` hero, `Confirm {name} is here?`, `This confirms {name} came. It can’t be undone.`, then
/// `imHereGuardButtons`, gap 10. Both inert while the confirm is on its way.
struct PartnerHereGuard: View {
    let name: String
    let busy: Bool
    let actions: ImHereActions

    var body: some View {
        VStack(spacing: 0) {
            ProofSheetHero(icon: .users, title: [(ImHereCopy.named(ImHereCopy.guardTitle, name), false)],
                           text: ImHereCopy.named(ImHereCopy.guardBody, name))
            ImHereButtons(specs: imHereGuardButtons(name: name), spacing: 10, actions: actions, busy: busy)
        }
    }
}

// MARK: - Q · both here

/// Q: the `users` hero in green (`rgba(0,171,85,.14)`, `--liq-success-fg`), `You’re both here`, `Enjoy your date with
/// {name}.`; the ice-breaker card (pad 16 16 15, radius 18, `--su-grad-lilac`, 1 pt soft border, 18 below): `sparkles`
/// 14 / 2.4 and `YOUR ICE BREAKER` (11.5 / 800, 0.08 px, violet, gap 7, 8 below), the question (Lora 700 20 / 1.3,
/// pretty) and `{name} gets a different one.` (12.5 muted, 8 above); then `Let’s go`. No `question` (no list): no card.
struct BothHereSheet: View {
    let name: String
    let question: String?
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ProofSheetHero(icon: .users, title: imHereHeadline(ImHereCopy.bothTitle, name: name),
                           text: ImHereCopy.named(ImHereCopy.bothBody, name), tint: Color.liqSuccess.opacity(0.14),
                           color: .liqSuccessFg)
            if let question {
                iceBreaker(question)
                    .padding(.bottom, 18)
            }
            ImHereButtons(specs: imHereBothButtons(), spacing: 10, actions: ImHereActions(onClose: onClose))
        }
    }

    private func iceBreaker(_ question: String) -> some View {
        let shape = RoundedRectangle(cornerRadius: 18)
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 7) {
                BrandIconView(icon: .sparkles, size: 14, stroke: 2.4, tint: .liqPurple)
                    .accessibilityHidden(true)
                Text(ImHereCopy.iceBreaker.uppercased())
                    .font(F.manrope(11.5, .heavy))
                    .tracking(0.08)
                    .foregroundColor(.liqPurple)
            }
            PrettyText(question, font: chatFont(PS.loraBold, 20, .bold), lineHeight: 20 * 1.3, color: .liqFg)
                .padding(.top, 8)
            Text(ImHereCopy.named(ImHereCopy.iceBreakerOther, name))
                .font(F.manrope(12.5, .regular))
                .foregroundColor(.liqMuted)
                .padding(.top, 8)
        }
        // 16 16 15, plus the 1 pt border CSS counts in the box.
        .padding(EdgeInsets(top: 17, leading: 17, bottom: 16, trailing: 17))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(shape.fill(Gradients.lilac()))
        .overlay(shape.strokeBorder(Color.liqBorderSoft, lineWidth: 1))
        .fitAnchor(FitAnchorID.imHereIceBreaker)
    }
}

// MARK: - the Report entry (Date 03's sheet; Date 06 wires it, SHOWUP-213 R4)

/// `ImHereFirstSheet`, Report a problem before your own I'm here: the pin hero, `Tap I’m here first.`, then `So we know
/// you made it to the meeting point.` with `I’m here` and `Not now` (muted secondary), gap 10 -- or, outside the window
/// (`window` .before), `I’m here opens at {meet − 10}.` with `Not now` alone; after meet + 30 (`.closed`) neither the line
/// nor the button, only the title and `Not now`. Its own shell, as the reference draws it.
///
/// `onImHere` is the host's `tap(.report)`. Date 06 draws the same body inside its one sheet (`ImHereFirstContent`) so
/// the step replaces the menu with no second sheet dropping; this wrapper is what Date 03's own frames and previews show.
struct ImHereFirstSheet: View {
    let window: ImHereWindow
    let opens: String
    let onImHere: () -> Void
    let onNotNow: () -> Void

    var body: some View {
        ModalShell(label: ImHereCopy.firstTitle, onDismiss: { _ in onNotNow() }, contentPadding: ImHereFirstContent.padding) {
            ImHereFirstContent(window: window, opens: opens, onImHere: onImHere, onNotNow: onNotNow, padded: false)
        }
        .fitModal()
    }
}

/// The sheet's body without its shell: one copy, drawn by `ImHereFirstSheet` and by Date 06's Report sheet. `padded`
/// adds the shell's own content padding for a host whose shell has none (Date 06's, whose steps pad themselves).
struct ImHereFirstContent: View {
    let window: ImHereWindow
    let opens: String
    let onImHere: () -> Void
    let onNotNow: () -> Void
    var padded = true

    /// 14 24 22, the padding `ImHereFirstSheet` gives its shell.
    static let padding = EdgeInsets(top: 14, leading: 24, bottom: 22, trailing: 24)

    /// After meet + 30 the window never opens again, so "opens at" would be false: title and `Not now` only.
    private var bodyText: String? {
        switch window {
        case .open: return ImHereCopy.firstBody
        case .before: return ImHereCopy.firstBodyClosedText(opens)
        case .closed: return nil
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            ProofSheetHero(icon: .mapPin, title: [(ImHereCopy.firstTitle, false)],
                           text: bodyText)
            VStack(spacing: 10) {
                if window == .open {
                    SheetPrimaryButton(label: ImHereCopy.imHere, anchor: FitAnchorID.imHerePrimary, action: onImHere)
                }
                SheetSecondaryButton(label: ImHereCopy.notNow, anchor: FitAnchorID.imHereSecondary,
                                     textColor: .liqMuted, action: onNotNow)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(padded ? Self.padding : EdgeInsets())
        .fitAnchor(FitAnchorID.imHereSheet)
    }
}
