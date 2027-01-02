/*
 * ImHereSheets.kt
 * ShowUp · D, E, F, G, H, I, J, L and Q -- every I'm here sheet (SHOWUP-211, Date 03), and the Report entry's
 * "Tap I'm here first", from `screen-imhere-reference.jsx`
 *
 * ONE MODAL SHELL. [ImHereSheetHost] keeps a single `ModalShell` up while the popup is a sheet and swaps what is in
 * it, as the reference's `useImHere` does (React keeps the same `ModalShell` mounted when only its children change):
 * D becoming H does not drop one sheet and raise another. The swap itself is instant -- R16 allows the shell's own
 * slide and nothing invented. The scanner (O, P) is not a sheet: it is full screen ([ImHereScanner]).
 *
 * BUSY. While a scan or `Yes, {name} is here` is on its way ([ImHereUi.busy]) J's two buttons are inert and Yes sits at
 * .6, the waiting look every date sheet has (`SheetPrimaryButton`).
 *
 * THE CODE IS THE SERVER'S. H, I and L draw the token `GET /dates/:id/im-here/code` answered, as a real QR, where the
 * reference draws its placeholder pattern: inside the white card (pad 16, radius 22), at 196, modules in the ink. While
 * it loads, or after a load failed, the card keeps its size with a neutral square in it and no words -- the ticket
 * has no frame and no copy for either, and the 5 s refresh asks again while the sheet is up.
 *
 * Every number is the reference's; every string is [ImHereCopy]'s.
 */
package com.showup.imhere

import androidx.compose.animation.core.InfiniteRepeatableSpec
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.keyframes
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.FilterQuality
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import androidx.compose.ui.zIndex
import com.showup.date.pressable
import com.showup.designsystem.BorderSoft
import com.showup.designsystem.ComponentSizes
import com.showup.designsystem.Danger
import com.showup.designsystem.Elevated
import com.showup.designsystem.Fg
import com.showup.designsystem.FgSubtle
import com.showup.designsystem.LilacWash
import com.showup.designsystem.Lora
import com.showup.designsystem.Manrope
import com.showup.designsystem.ModalShell
import com.showup.designsystem.Motion
import com.showup.designsystem.Muted
import com.showup.designsystem.Purple
import com.showup.designsystem.Raised
import com.showup.designsystem.ShadowSm
import com.showup.designsystem.SheetPrimaryButton
import com.showup.designsystem.SheetSecondaryButton
import com.showup.designsystem.ShowUpEasing
import com.showup.designsystem.Spacing
import com.showup.designsystem.Success
import com.showup.designsystem.SuccessFg
import com.showup.designsystem.blinkLineBox
import com.showup.designsystem.blurBehindModalShell
import com.showup.designsystem.modalShellBlur
import com.showup.designsystem.prettyWrap
import com.showup.designsystem.rememberMotion
import com.showup.designsystem.roundedShadows
import com.showup.welcome.BrandIcon
import com.showup.welcome.Icon

const val IM_HERE_SHEET_TAG = "imhere:sheet"
const val IM_HERE_HERO_TAG = "imhere:hero"
const val IM_HERE_PULSE_TAG = "imhere:pulse"
const val IM_HERE_PRIMARY_TAG = "imhere:primary"
const val IM_HERE_SECONDARY_TAG = "imhere:secondary"
const val IM_HERE_QUIET_TAG = "imhere:quiet"
const val IM_HERE_CODE_TAG = "imhere:code"
const val IM_HERE_CODE_PENDING_TAG = "imhere:code-pending"
const val IM_HERE_CONFIRMED_TAG = "imhere:confirmed"
const val IM_HERE_ICE_BREAKER_TAG = "imhere:ice-breaker"

/** The hero's circle and the code's white card: measured by the pixel audit (audit/pixel-211) against the reference. */
const val IM_HERE_CIRCLE_TAG = "imhere:circle"
const val IM_HERE_CODE_CARD_TAG = "imhere:code-card"

/**
 * The code's spoken name: the reference's `aria-label="Your I'm here code"` on `ImHereCode`, with the typographic
 * apostrophe every I'm here string carries. Not on screen, so not in [ImHereCopy] (whose list is the ticket's).
 */
private const val CODE_LABEL = "Your I’m here code"

/** What the sheets and the scanner answer with: the view model's verbs, as the host wires them. */
data class ImHereActions(
    /** D's Cancel; Not now on E, F, G; Done on H, I, L; Let's go on Q; the scanner's ✕; their scrims. */
    val onClose: () -> Unit = {},
    /** Try again on E, F, G and P. */
    val onRetry: () -> Unit = {},
    /** E's and G's second button: `Show your code instead`, or `Scan {name}'s code` once {name} is here. */
    val onAlternative: () -> Unit = {},
    /** H's and L's link `Confirm {name} is here instead`. */
    val onPartnerGuard: () -> Unit = {},
    /** J's `Not yet` and its scrim. */
    val onNotYet: () -> Unit = {},
    /** J's `Yes, {name} is here`. */
    val onConfirmPartner: () -> Unit = {},
    /** The approximate-location sheet's primary, `Open settings`: closes the sheet and opens the app's settings page. */
    val onOpenSettings: () -> Unit = {},
)

/** The host's wiring: every sheet button to its verb on [vm]. */
fun ImHereViewModel.actions(openSettings: () -> Unit = {}): ImHereActions = ImHereActions(
    onClose = ::close,
    onRetry = ::retry,
    onAlternative = ::alternative,
    onPartnerGuard = { openPartnerGuard() },
    onNotYet = ::notYet,
    onConfirmPartner = { confirmPartner() },
    // The sheet closes and the person goes to Settings; back in the app they tap I'm here again (no auto-retry).
    onOpenSettings = { close(); openSettings() },
)

/** The popups drawn as a sheet; the other two are the full-screen scanner. */
val IM_HERE_SHEETS: Set<ImHerePopup> = setOf(
    ImHerePopup.Locating, ImHerePopup.NoFix, ImHerePopup.Approx, ImHerePopup.NotSaved, ImHerePopup.TooFar,
    ImHerePopup.QrFirst, ImHerePopup.QrFallback, ImHerePopup.QrClosed, ImHerePopup.QrArrived, ImHerePopup.PartnerGuard,
    ImHerePopup.BothHere,
)

/** O and P. */
val IM_HERE_SCANNER: Set<ImHerePopup> = setOf(ImHerePopup.Scanner, ImHerePopup.ScanFailed)

private val HeroTitle = TextStyle(
    fontFamily = Lora, fontWeight = FontWeight.Bold, fontSize = 26.sp, lineHeight = (26 * 1.15).sp,
    letterSpacing = (-0.01).em, color = Fg, textAlign = TextAlign.Center,
)
private val HeroBody = TextStyle(fontFamily = Manrope, fontSize = 15.sp, lineHeight = (15 * 1.5).sp, color = Muted, textAlign = TextAlign.Center)
private val QrBody = HeroBody.copy(fontSize = 14.5.sp, lineHeight = (14.5 * 1.5).sp)

/** `PROOF_BTN.quiet`'s label and the code's note: `normal` line height, so Blink's rounded line box ([blinkLineBox]). */
private val QuietLabel = TextStyle(fontFamily = Manrope, fontWeight = FontWeight.SemiBold, fontSize = 14.sp, color = Muted, textAlign = TextAlign.Center)
private val QrNote = TextStyle(fontFamily = Manrope, fontWeight = FontWeight.SemiBold, fontSize = 12.5.sp, color = FgSubtle, textAlign = TextAlign.Center)

/** `ProofSheetHero`'s and the QR sheet's `max-width: 310` on the title and the body. */
private val TEXT_MAX = 310.dp

/**
 * [screen] (whatever the host draws) with the I'm here sheets and the scanner over it: blurred as `ModalShell`'s
 * backdrop blurs, arriving with the sheet. The scanner covers everything, so nothing under it is blurred.
 *
 * [question] is Q's ice breaker, resolved by the host from Date 10's list (`imHere.iceBreakerId`); null draws Q
 * without the card, as Date 10 draws no card with no list. [scanner] is the camera's: the default draws the
 * reference's viewfinder with no camera (previews, tests, the States page).
 */
@Composable
fun ImHereOver(
    ui: ImHereUi,
    name: String,
    place: String,
    question: String?,
    actions: ImHereActions,
    scanner: @Composable () -> Unit = {
        ImHereScanner(name, error = ui.popup == ImHerePopup.ScanFailed, onCancel = actions.onClose, onRetry = actions.onRetry)
    },
    screen: @Composable () -> Unit,
) {
    val blur = modalShellBlur(ui.popup in IM_HERE_SHEETS)
    Box(Modifier.fillMaxSize()) {
        val covered = ui.popup in IM_HERE_SCANNER
        // Under the full-screen scanner nothing is read out either: TalkBack meets the scanner alone.
        Box(Modifier.fillMaxSize().blurBehindModalShell(blur).then(if (covered) Modifier.clearAndSetSemantics {} else Modifier)) { screen() }
        ImHereSheetHost(ui, name, place, question, actions)
        if (ui.popup in IM_HERE_SCANNER) scanner()
    }
}

/** The one shell while the popup is a sheet, holding the sheet the popup names. */
@Composable
fun ImHereSheetHost(ui: ImHereUi, name: String, place: String, question: String?, actions: ImHereActions) {
    val popup = ui.popup?.takeIf { it in IM_HERE_SHEETS } ?: return
    ModalShell(
        label = sheetLabel(popup, name),
        // J's scrim is its Not yet; every other sheet's closes it.
        onDismiss = { if (popup == ImHerePopup.PartnerGuard) actions.onNotYet() else actions.onClose() },
        contentPadding = PaddingValues(0.dp),
    ) {
        Column(Modifier.fillMaxWidth().testTag(IM_HERE_SHEET_TAG)) {
            when (popup) {
                ImHerePopup.Locating -> ImHereLocatingSheet(place, actions.onClose)
                ImHerePopup.NoFix -> ImHereErrorSheet(ErrorKind.NoFix, name, place, ui.partnerHere, actions)
                ImHerePopup.Approx -> ImHereErrorSheet(ErrorKind.Approx, name, place, ui.partnerHere, actions)
                ImHerePopup.NotSaved -> ImHereErrorSheet(ErrorKind.Save, name, place, ui.partnerHere, actions)
                ImHerePopup.TooFar -> ImHereErrorSheet(ErrorKind.Far, name, place, ui.partnerHere, actions)
                ImHerePopup.QrFirst -> ImHereQrSheet(QrKind.Confirmed, name, ui.code, actions)
                ImHerePopup.QrFallback -> ImHereQrSheet(QrKind.Fallback, name, ui.code, actions)
                ImHerePopup.QrClosed -> ImHereQrSheet(QrKind.Closed, name, ui.code, actions)
                ImHerePopup.QrArrived -> ImHereQrSheet(QrKind.Arrived, name, ui.code, actions)
                ImHerePopup.PartnerGuard -> PartnerHereGuard(name, ui.busy, actions)
                ImHerePopup.BothHere -> BothHereSheet(name, question, actions.onClose)
                ImHerePopup.Scanner, ImHerePopup.ScanFailed -> Unit
            }
        }
    }
}

/** The sheet's spoken title: its headline, named. */
fun sheetLabel(popup: ImHerePopup, name: String): String = ImHereCopy.named(
    when (popup) {
        ImHerePopup.Locating -> ImHereCopy.LOCATING_TITLE
        ImHerePopup.NoFix -> ImHereCopy.NO_FIX_TITLE
        ImHerePopup.Approx -> ImHereCopy.APPROX_TITLE
        ImHerePopup.NotSaved -> ImHereCopy.NOT_SAVED_TITLE
        ImHerePopup.TooFar -> ImHereCopy.TOO_FAR_TITLE
        ImHerePopup.QrFirst -> ImHereCopy.QR_FIRST_TITLE
        ImHerePopup.QrFallback, ImHerePopup.QrClosed -> ImHereCopy.QR_FALLBACK_TITLE
        ImHerePopup.QrArrived -> ImHereCopy.QR_ARRIVED_TITLE
        ImHerePopup.PartnerGuard -> ImHereCopy.GUARD_TITLE
        ImHerePopup.BothHere -> ImHereCopy.BOTH_TITLE
        ImHerePopup.Scanner, ImHerePopup.ScanFailed -> ImHereCopy.SCAN_CODE
    },
    name,
)

// ── the parts every sheet shares ────────────────────────────────────────────────────────────────

/**
 * A headline as the reference writes it: [template] named, its `<em>` run ([ImHereCopy.EMPHASIS]) italic. A plain
 * `<em>` in an `h3` -- not `.su-underlined` -- so italic in the headline's own 700 and no wash, as the sheet draws it.
 */
private fun headline(template: String, name: String): AnnotatedString {
    val em = ImHereCopy.EMPHASIS[template] ?: return AnnotatedString(ImHereCopy.named(template, name))
    return buildAnnotatedString {
        append(ImHereCopy.named(template.removeSuffix(em), name))
        withStyle(SpanStyle(fontStyle = FontStyle.Italic)) { append(em) }
    }
}

@Composable
private fun Title(text: AnnotatedString, style: TextStyle = HeroTitle, maxWidth: Dp? = TEXT_MAX) {
    Text(
        text,
        Modifier
            .semantics { heading() }
            .then(if (maxWidth != null) Modifier.widthIn(max = maxWidth) else Modifier)
            .prettyWrap(text, style, centered = true)
            .blinkLineBox(style),
        style = style,
    )
}

@Composable
private fun Body(text: String, style: TextStyle = HeroBody) {
    val t = AnnotatedString(text)
    Text(t, Modifier.widthIn(max = TEXT_MAX).prettyWrap(t, style, centered = true).blinkLineBox(style), style = style)
}

/**
 * `ProofSheetHero`: the circle 80 (8 above, [tint], the icon 34 / 2.2 in [color]), the title (Lora 700 26 / 1.15,
 * −0.01em, 16 above and 8 below, at most 310, pretty) and the body (15 / 1.5 muted, at most 310, pretty, 22 below).
 *
 * [pulse] is D's `su-pulse-ring` on the pin: a disc of [color] at the circle's size, 1 → 2.6 and .55 → 0 by 70 %,
 * every 1.8 s on the brand curve. It is positioned in the kit, so it paints over the title as it spreads: the circle
 * is lifted above its siblings here for the same order. Reduced motion: no ring at all.
 */
@Composable
private fun ProofSheetHero(
    icon: BrandIcon,
    title: AnnotatedString,
    body: String?,
    tint: Color = Purple.copy(alpha = 0.12f),
    color: Color = Purple,
    pulse: Boolean = false,
) {
    val motion = rememberMotion()
    Column(Modifier.fillMaxWidth().testTag(IM_HERE_HERO_TAG), horizontalAlignment = Alignment.CenterHorizontally) {
        Box(
            Modifier.padding(top = 8.dp).size(80.dp).zIndex(1f).testTag(IM_HERE_CIRCLE_TAG).clearAndSetSemantics {},
            contentAlignment = Alignment.Center,
        ) {
            Box(Modifier.fillMaxSize().background(tint, CircleShape))
            if (pulse && motion.enabled) PulseRing(color)
            Icon(icon, 34.dp, tint = color, strokeWidth = 2.2f)
        }
        Spacer(Modifier.height(16.dp))
        Title(title)
        Spacer(Modifier.height(8.dp))
        if (body != null) {
            Body(body)
            Spacer(Modifier.height(22.dp))
        }
    }
}

/** `su-pulse-ring`, the Date screen's unread ring's keyframes (`MatchAvatar`), on the hero's circle. */
@Composable
private fun PulseRing(color: Color) {
    val transition = rememberInfiniteTransition(label = "imhere-pulse")
    val scaleSpec = InfiniteRepeatableSpec<Float>(
        keyframes {
            durationMillis = Motion.PULSE_RING
            1f at 0 using ShowUpEasing
            2.6f at (Motion.PULSE_RING * 0.7).toInt()
        },
        RepeatMode.Restart,
    )
    val alphaSpec = InfiniteRepeatableSpec<Float>(
        keyframes {
            durationMillis = Motion.PULSE_RING
            0.55f at 0 using ShowUpEasing
            0f at (Motion.PULSE_RING * 0.7).toInt()
        },
        RepeatMode.Restart,
    )
    val scale by transition.animateFloat(1f, 2.6f, scaleSpec, label = "imhere-pulse-scale")
    val alpha by transition.animateFloat(0.55f, 0f, alphaSpec, label = "imhere-pulse-alpha")
    Box(
        Modifier
            .fillMaxSize()
            .testTag(IM_HERE_PULSE_TAG)
            .graphicsLayer { scaleX = scale; scaleY = scale; this.alpha = alpha }
            .background(color, CircleShape),
    )
}

/** `PROOF_BTN.primary`: the shared sunset sheet button (h 56, radius 18, 16.5 / 700). */
@Composable
private fun Primary(label: String, onClick: () -> Unit, waiting: Boolean = false) =
    SheetPrimaryButton(label, onClick, Modifier.testTag(IM_HERE_PRIMARY_TAG), waiting = waiting)

/** `PROOF_BTN.secondary`: white, h 50, radius 16, the soft border, 14.5 / 700, in [ink]; a mark 8 before the label. */
@Composable
private fun Secondary(label: String, onClick: () -> Unit, ink: Color = Fg, inert: Boolean = false, leading: BrandIcon? = null) =
    SheetSecondaryButton(
        label, onClick, Modifier.testTag(IM_HERE_SECONDARY_TAG), inert = inert, textColor = ink,
        leading = leading?.let { icon -> { Icon(icon, 17.dp, tint = ink, strokeWidth = 2.2f) } },
        leadingGap = 8.dp,
    )

/** `PROOF_BTN.quiet`: no fill, no border, min-h 44, pad 0 16, Manrope 600 14 muted. */
@Composable
private fun Quiet(label: String, onClick: () -> Unit, modifier: Modifier = Modifier) {
    Box(
        modifier
            .testTag(IM_HERE_QUIET_TAG)
            .heightIn(min = ComponentSizes.minTapTarget)
            .pressable(Role.Button, onClick = onClick)
            .padding(horizontal = Spacing.xxl),
        contentAlignment = Alignment.Center,
    ) {
        Text(label, Modifier.blinkLineBox(QuietLabel), style = QuietLabel)
    }
}

/** The block every sheet sits in: pad 14 24 [bottom]. */
@Composable
private fun SheetBody(bottom: Dp = 22.dp, content: @Composable ColumnScope.() -> Unit) =
    Column(
        Modifier.fillMaxWidth().padding(start = 24.dp, top = 14.dp, end = 24.dp, bottom = bottom),
        horizontalAlignment = Alignment.CenterHorizontally,
        content = content,
    )

// ── D · checking ────────────────────────────────────────────────────────────────────────────────

/** D: the pin with its pulse, `Checking your location…`, `Stay at your meeting point, {place}. …`, and `Cancel`. */
@Composable
fun ImHereLocatingSheet(place: String, onCancel: () -> Unit) = SheetBody(bottom = 26.dp) {
    ProofSheetHero(
        BrandIcon.MapPin,
        AnnotatedString(ImHereCopy.LOCATING_TITLE),
        ImHereCopy.placed(ImHereCopy.LOCATING_BODY, place),
        pulse = true,
    )
    Secondary(ImHereCopy.CANCEL, onCancel)
}

// ── E · F · G · nothing is stored ───────────────────────────────────────────────────────────────

enum class ErrorKind { NoFix, Far, Save, Approx }

/**
 * E, G, F and the approximate-location sheet (`Approx`, addendum 1): the danger hero (`rgba(251,50,59,.10)`, the icon in `--liq-danger`), then a
 * column, gap 10: `Try again`; on E and G the secondary -- `Show your code instead` with `users`, or `Scan {name}'s
 * code` with `camera` once {name} is here ([partnerHere]); and `Not now`, centred. No distance anywhere.
 */
@Composable
fun ImHereErrorSheet(kind: ErrorKind, name: String, place: String, partnerHere: Boolean, actions: ImHereActions) = SheetBody {
    val (icon, title, body) = when (kind) {
        ErrorKind.NoFix -> Triple(BrandIcon.MapPin, ImHereCopy.NO_FIX_TITLE, ImHereCopy.NO_FIX_BODY)
        ErrorKind.Far -> Triple(BrandIcon.Navigation, ImHereCopy.TOO_FAR_TITLE, ImHereCopy.placed(ImHereCopy.TOO_FAR_BODY, place))
        ErrorKind.Save -> Triple(BrandIcon.AlertCircle, ImHereCopy.NOT_SAVED_TITLE, ImHereCopy.NOT_SAVED_BODY)
        ErrorKind.Approx -> Triple(BrandIcon.MapPin, ImHereCopy.APPROX_TITLE, ImHereCopy.placed(ImHereCopy.APPROX_BODY, place))
    }
    ProofSheetHero(icon, AnnotatedString(title), body, tint = Danger.copy(alpha = 0.10f), color = Danger)
    Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(Spacing.lg)) {
        // Precise off: Open settings takes Try again's place (the same primary pill); retrying would only fail again.
        if (kind == ErrorKind.Approx) Primary(ImHereCopy.OPEN_SETTINGS, actions.onOpenSettings) else Primary(ImHereCopy.TRY_AGAIN, actions.onRetry)
        if (kind != ErrorKind.Save) {
            if (partnerHere) {
                Secondary(ImHereCopy.named(ImHereCopy.SCAN_CODE, name), actions.onAlternative, leading = BrandIcon.Camera)
            } else {
                Secondary(ImHereCopy.SHOW_CODE_INSTEAD, actions.onAlternative, leading = BrandIcon.Users)
            }
        }
        Quiet(ImHereCopy.NOT_NOW, actions.onClose, Modifier.align(Alignment.CenterHorizontally))
    }
}

// ── H · I · L · your code ───────────────────────────────────────────────────────────────────────

/** H (first to tap, confirmed), I (Show your code instead, not confirmed), the bar's `Show my code` after + 30 and L (from K's `{name} is here`). */
enum class QrKind { Confirmed, Fallback, Closed, Arrived }

/**
 * Pad 14 24 22, centred. H only: the `Confirmed` eyebrow (pad 5 12, pill, green 12 %, `--liq-success-fg`, 12 / 800,
 * 0.05 px, uppercase, `check` 13 / 3, gap 6, 6 above). The title (Lora 700 26 / 1.15, −0.01em, 12 above and 6 below,
 * pretty), the body (14.5 / 1.5 muted, at most 310, pretty, 16 below), the code card, `Only works for this date,
 * tonight.` (12.5 / 600 subtle, 10 above and 18 below), `Done`, and on H and L `Confirm {name} is here instead` 6
 * under it.
 */
@Composable
fun ImHereQrSheet(kind: QrKind, name: String, code: QrCode, actions: ImHereActions) = SheetBody {
    if (kind == QrKind.Confirmed) {
        Spacer(Modifier.height(6.dp))
        Row(
            Modifier
                .testTag(IM_HERE_CONFIRMED_TAG)
                .background(Success.copy(alpha = 0.12f), RoundedCornerShape(50))
                .padding(horizontal = 12.dp, vertical = 5.dp),
            horizontalArrangement = Arrangement.spacedBy(6.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Icon(BrandIcon.Check, 13.dp, tint = SuccessFg, strokeWidth = 3f)
            val eyebrow = TextStyle(
                color = SuccessFg, fontFamily = Manrope, fontWeight = FontWeight.ExtraBold, fontSize = 12.sp,
                letterSpacing = with(LocalDensity.current) { 0.05.dp.toSp() },
            )
            Text(ImHereCopy.CONFIRMED.uppercase(java.util.Locale.ROOT), Modifier.blinkLineBox(eyebrow), style = eyebrow)
        }
    }
    Spacer(Modifier.height(12.dp))
    val (title, body) = when (kind) {
        QrKind.Confirmed -> ImHereCopy.QR_FIRST_TITLE to ImHereCopy.QR_FIRST_BODY
        QrKind.Fallback -> ImHereCopy.QR_FALLBACK_TITLE to ImHereCopy.QR_FALLBACK_BODY
        QrKind.Closed -> ImHereCopy.QR_FALLBACK_TITLE to ImHereCopy.QR_CLOSED_BODY
        QrKind.Arrived -> ImHereCopy.QR_ARRIVED_TITLE to ImHereCopy.QR_ARRIVED_BODY
    }
    Title(headline(title, name), maxWidth = null)
    Spacer(Modifier.height(6.dp))
    Body(ImHereCopy.named(body, name), QrBody)
    Spacer(Modifier.height(16.dp))
    CodeCard(code)
    Spacer(Modifier.height(10.dp))
    Text(ImHereCopy.QR_NOTE, Modifier.blinkLineBox(QrNote), style = QrNote)
    Spacer(Modifier.height(18.dp))
    Primary(ImHereCopy.DONE, actions.onClose)
    // Confirming {name} needs your own I'm here, which I and the closed window do not have.
    if (kind == QrKind.Confirmed || kind == QrKind.Arrived) {
        Spacer(Modifier.height(6.dp))
        Quiet(ImHereCopy.named(ImHereCopy.CONFIRM_INSTEAD, name), actions.onPartnerGuard)
    }
}

/** The code's side, as the reference sizes `ImHereCode` in this sheet. */
private val CODE_SIZE = 196.dp

/**
 * Under the code, inside the card: the reference's `<svg>` is inline, so it stands on the baseline of a line in the
 * sheet's inherited 16 px Manrope and that line's descent hangs below it -- round(0.300 x 16) = 5 px. The rendered
 * reference (and the spec sheet drawn from it) has the card 230 x 235, not square, and everything under it 5 lower;
 * the Task 5 pixel audit found the app's card 5 short.
 */
private val CODE_LINE_DESCENT = 5.dp

/**
 * The white card (pad 16, radius 22, 1 px soft border, `--liq-shadow-sm`) around the code at 196. CSS draws the
 * border inside the box, so the padding here is 17 and the code keeps its 196. The card's 16 is the quiet zone: the
 * code is drawn with none of its own, modules in the ink and whole pixels each (never blurred).
 */
@Composable
private fun CodeCard(code: QrCode) {
    val shape = RoundedCornerShape(22.dp)
    Box(
        Modifier
            .testTag(IM_HERE_CODE_CARD_TAG)
            .roundedShadows(SolidColor(Elevated), 22.dp, ShadowSm)
            .border(1.dp, BorderSoft, shape)
            .padding(start = 17.dp, top = 17.dp, end = 17.dp, bottom = 17.dp + CODE_LINE_DESCENT),
    ) {
        val px = with(LocalDensity.current) { CODE_SIZE.roundToPx() }
        val token = (code as? QrCode.Ready)?.token
        val image = remember(token, px) {
            token?.let { t ->
                runCatching {
                    ImHereQr.bitmap(ImHereQr.encode(t), px, quietModules = 0, dark = Fg.toArgb(), light = Elevated.toArgb()).asImageBitmap()
                }.getOrNull()
            }
        }
        if (image != null) {
            Image(
                image,
                contentDescription = CODE_LABEL,
                modifier = Modifier.size(CODE_SIZE).testTag(IM_HERE_CODE_TAG),
                filterQuality = FilterQuality.None,
            )
        } else {
            // Loading, or a load that failed: the code's place, held, with nothing invented in it.
            Box(Modifier.size(CODE_SIZE).background(Raised).testTag(IM_HERE_CODE_PENDING_TAG))
        }
    }
}

// ── J · {name} is here ──────────────────────────────────────────────────────────────────────────

/**
 * J: the `users` hero, `Confirm {name} is here?`, `This confirms {name} came. It can’t be undone.`, then `Not yet`
 * (the secondary, muted) FIRST and `Yes, {name} is here` second, gap 10. The one deliberate step; no undo.
 */
@Composable
fun PartnerHereGuard(name: String, busy: Boolean, actions: ImHereActions) = SheetBody {
    ProofSheetHero(
        BrandIcon.Users,
        AnnotatedString(ImHereCopy.named(ImHereCopy.GUARD_TITLE, name)),
        ImHereCopy.named(ImHereCopy.GUARD_BODY, name),
    )
    Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Secondary(ImHereCopy.NOT_YET, actions.onNotYet, ink = Muted, inert = busy)
        Primary(ImHereCopy.named(ImHereCopy.GUARD_YES, name), actions.onConfirmPartner, waiting = busy)
    }
}

// ── Q · both here ───────────────────────────────────────────────────────────────────────────────

/**
 * Q: the `users` hero in green (`rgba(0,171,85,.14)`, `--liq-success-fg`), `You’re both here`, `Enjoy your date with
 * {name}.`; the ice-breaker card (pad 16 16 15, radius 18, `--su-grad-lilac`, 1 px soft border, 18 below): `sparkles`
 * 14 / 2.4 and `YOUR ICE BREAKER` (11.5 / 800, 0.08 px, violet, gap 7, 8 below), the question (Lora 700 20 / 1.3,
 * pretty) and `{name} gets a different one.` (12.5 muted, 8 above); then `Let’s go`. No [question] (no list): no card.
 */
@Composable
fun BothHereSheet(name: String, question: String?, onClose: () -> Unit) = SheetBody {
    ProofSheetHero(
        BrandIcon.Users,
        headline(ImHereCopy.BOTH_TITLE, name),
        ImHereCopy.named(ImHereCopy.BOTH_BODY, name),
        tint = Success.copy(alpha = 0.14f),
        color = SuccessFg,
    )
    if (question != null) {
        val shape = RoundedCornerShape(18.dp)
        Column(
            Modifier
                .fillMaxWidth()
                .testTag(IM_HERE_ICE_BREAKER_TAG)
                .background(LilacWash, shape)
                .border(1.dp, BorderSoft, shape)
                // 16 16 15, plus the 1 px border CSS counts in the box.
                .padding(start = 17.dp, top = 17.dp, end = 17.dp, bottom = 16.dp),
        ) {
            Row(horizontalArrangement = Arrangement.spacedBy(7.dp), verticalAlignment = Alignment.CenterVertically) {
                Icon(BrandIcon.Sparkles, 14.dp, tint = Purple, strokeWidth = 2.4f)
                val eyebrow = TextStyle(
                    color = Purple, fontFamily = Manrope, fontWeight = FontWeight.ExtraBold, fontSize = 11.5.sp,
                    letterSpacing = with(LocalDensity.current) { 0.08.dp.toSp() },
                )
                Text(ImHereCopy.ICE_BREAKER.uppercase(java.util.Locale.ROOT), Modifier.blinkLineBox(eyebrow), style = eyebrow)
            }
            Spacer(Modifier.height(8.dp))
            val q = AnnotatedString(question)
            val style = TextStyle(fontFamily = Lora, fontWeight = FontWeight.Bold, fontSize = 20.sp, lineHeight = (20 * 1.3).sp, color = Fg)
            Text(q, Modifier.prettyWrap(q, style).blinkLineBox(style), style = style)
            Spacer(Modifier.height(8.dp))
            val other = TextStyle(color = Muted, fontFamily = Manrope, fontSize = 12.5.sp)
            Text(ImHereCopy.named(ImHereCopy.ICE_BREAKER_OTHER, name), Modifier.blinkLineBox(other), style = other)
        }
        Spacer(Modifier.height(18.dp))
    }
    Primary(ImHereCopy.LETS_GO, onClose)
}

// ── the Report entry (Date 03's sheet; Date 06 wires it, SHOWUP-213 R4) ─────────────────────────

/**
 * `ImHereFirstSheet`, Report a problem before your own I'm here: the pin hero, `Tap I’m here first.`, then `So we know
 * you made it to the meeting point.` with `I’m here` and `Not now` (muted secondary), gap 10 -- or, outside the window
 * ([window] Before), `I’m here opens at {meet − 10}.` with `Not now` alone; after meet + 30 ([window] Closed) neither the
 * line nor the button, only the title and `Not now`. Its own shell, as the reference draws it.
 *
 * [onImHere] is the host's `tap(entry = report)`. Date 06 draws the same body inside its one sheet ([ImHereFirstContent])
 * so the step replaces the menu with no second sheet dropping; this wrapper is what Date 03's own frames and previews show.
 */
@Composable
fun ImHereFirstSheet(window: ImHereWindow, opens: String, onImHere: () -> Unit, onNotNow: () -> Unit) {
    ModalShell(
        label = ImHereCopy.FIRST_TITLE,
        onDismiss = { onNotNow() },
        contentPadding = PaddingValues(0.dp),
    ) { ImHereFirstContent(window, opens, onImHere, onNotNow) }
}

/** The sheet's body without its shell: one copy, drawn by [ImHereFirstSheet] and by Date 06's Report sheet. */
@Composable
fun ImHereFirstContent(window: ImHereWindow, opens: String, onImHere: () -> Unit, onNotNow: () -> Unit) {
    Column(Modifier.fillMaxWidth().testTag(IM_HERE_SHEET_TAG)) {
        SheetBody {
            ProofSheetHero(
                BrandIcon.MapPin,
                AnnotatedString(ImHereCopy.FIRST_TITLE),
                // After meet + 30 the window never opens again, so "opens at" would be false: title and Not now only.
                when (window) {
                    ImHereWindow.Open -> ImHereCopy.FIRST_BODY
                    ImHereWindow.Before -> ImHereCopy.firstBodyClosed(opens)
                    ImHereWindow.Closed -> null
                },
            )
            Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                if (window == ImHereWindow.Open) Primary(ImHereCopy.IM_HERE, onImHere)
                Secondary(ImHereCopy.NOT_NOW, onNotNow, ink = Muted)
            }
        }
    }
}
