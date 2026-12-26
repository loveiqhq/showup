package com.showup.designsystem

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/**
 * The one primary button. `Button` from components/shared.jsx at `size="lg"`: height 56,
 * padding 0/28, radius 9999, Manrope 700 16, gap 8.
 *
 * Press is `scale(0.98)` over 180ms on `cubic-bezier(.22,1,.36,1)` -- CLAUDE.md states it as a
 * non-negotiable, and there are no hover states because the product is mobile-first.
 *
 * WHY THIS FILE EXISTS
 *
 * There were three of these. This one (as `PillButton`) lived in WelcomeShell.kt and carried the
 * whole design; `SunsetButton` in WelcomeScreen.kt was a copy of its sunset variant written six
 * days earlier, before this one existed, and it had drifted; `NextButton` in TutorialShell.kt is
 * not a duplicate at all and stays where it is -- it is a label beside a circular arrow badge, a
 * different silhouette with its own spec.
 *
 * A primitive in a screen file is how the second copy happens: the author of the tutorial's CTA
 * had no reason to look inside the sign-up flow's shell.
 */
@Composable
fun PrimaryButton(
    label: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    variant: PrimaryButtonVariant = PrimaryButtonVariant.Sunset,
    enabled: Boolean = true,
    /**
     * 56 everywhere except the conflict modal, whose resolve CTA the reference draws at 54 and
     * whose secondary it draws at 50. All three clear every provider's published minimum (Apple's
     * is 44pt), so the smaller two are a layout choice rather than a compliance question.
     */
    height: Dp = ComponentSizes.controlHeight,
    /**
     * 16 in the sign-up flow, 17 in the tutorial -- two design worlds, one call site each way.
     *
     * A parameter rather than a variant because the tone is unchanged: the tutorial's CTA is the
     * same sunset button, set one step larger. [PrimaryButtonVariant.Plain] overrides this, being
     * 15/600 by definition rather than by choice.
     *
     * Worth collapsing to a single value if the design side agrees; then this goes away.
     */
    labelSize: TextUnit = 16.sp,
    /**
     * Give the label a fixed width so a COLUMN of these buttons lines its marks up.
     *
     * THE GROUP STAYS CENTRED. `Button` in `components/shared.jsx` is `justifyContent: 'center'`,
     * and that is kept: what changes is that the icon-plus-label group is the same WIDTH on every
     * button that shares a width, so centring puts all of their icons at the same x.
     *
     * Without it, three buttons reading `Continue with Apple`, `Continue with Google` and
     * `Continue with Facebook` centre three differently-sized groups, and their marks sit a few
     * points apart -- close enough to read as sloppy rather than as a choice. The spec sheets show
     * the same, so this is a deliberate deviation rather than a port bug; see E10.
     *
     * Null everywhere else, which is every button in the app that is not one of a set.
     */
    labelWidth: Dp? = null,
    /**
     * How many lines the label may take before it is cut.
     *
     * TWO EVERYWHERE, and three in one place. The default is the bound the comment below argues
     * for: a label too wide for a narrow phone wraps instead of being ellipsised, and an unbounded
     * count would let a translation grow the control without end.
     *
     * The media sheet's `Choose a prompt to continue` is the one label that needs a third, and
     * only at the largest accessibility font on the narrowest phone: 27 characters at 32sp
     * effective do not fit two lines of a 240dp button. Raising the default would change the
     * measured layout of every other screen in the app to fix one of them.
     */
    labelMaxLines: Int = 2,
    /**
     * The side padding: the kit's `lg` 28 everywhere it was written for. [ButtonPair] passes a
     * compact one so two half-width buttons can hold their labels; the label is centred either way,
     * so a roomy pair still reads with the padding the design draws.
     */
    horizontalPadding: Dp = 28.dp,
    /**
     * True everywhere but Match Mate's `Next card` (SHOWUP-201): the kit's `Button` is a flex child that
     * hugs its content, left-aligned, and only a full-width call site stretches it.
     */
    fillWidth: Boolean = true,
    /**
     * Draws the sunset fill as CSS draws `linear-gradient(135deg, ...)`: the gradient line at 135 degrees through the
     * centre, its ends on the box's corners -- the token as the design files draw it. False runs it corner to corner,
     * which is the same only on a square: a 136 x 48 pill differs by up to 12 per channel at the ends (the SHOWUP-201
     * pixel audit; see [cssLinearGradientBrush]), a full-width CTA by up to 21. On for every button since 24 Dec 2026, so
     * one sunset is drawn one way app-wide (Esma, SHOWUP-217).
     */
    cssGradient: Boolean = true,
    leading: (@Composable () -> Unit)? = null,
    /** Mirrors [leading]. Used once: the tutorial CTA's trailing arrow. */
    trailing: (@Composable () -> Unit)? = null,
    /**
     * The glow under [PrimaryButtonVariant.Sunset], [PrimaryButtonVariant.Violet] and
     * [PrimaryButtonVariant.Orange]: the kit's `--liq-shadow-violet` -- `--liq-shadow-cta` under Orange --
     * unless a reference names another. The chat tutorial's `Open the chat` names `--liq-shadow-cta`
     * (SHOWUP-194). Ignored by the other variants, which draw none.
     */
    shadows: List<CssShadow>? = null,
    /**
     * A hairline over the edge, for any variant. CSS counts a border inside the box (`box-sizing: border-box`), so it
     * is added to the side padding here and the height stays [height]: the label gets the room the reference's does.
     * First used by the Date screen's `Change meet time` pill, `Soft` with a 1.5 violet hairline (SHOWUP-212).
     */
    border: BorderStroke? = null,
) {
    val glow = shadows ?: if (variant == PrimaryButtonVariant.Orange) ShadowCta else ShadowViolet
    val interaction = remember { MutableInteractionSource() }
    val pressed by interaction.collectIsPressedAsState()
    val motion = rememberMotion()
    val scale by animateFloatAsState(
        targetValue = if (pressed && enabled && motion.enabled) 0.98f else 1f,
        animationSpec = tween(
            durationMillis = if (motion.enabled) Motion.FAST else 0, easing = ShowUpEasing),
        label = "press",
    )
    // Percent, not Radius.pill: at height 56 the two are the same 28, but the conflict modal draws
    // this at 54 and 50, where only the percent stays a true pill.
    val shape = RoundedCornerShape(50)
    Row(
        modifier
            .then(if (fillWidth) Modifier.fillMaxWidth() else Modifier)
            // A MINIMUM, not a fixed height, since 10 September.
            //
            // On every device where the label fits on one line this is exactly [height] and
            // nothing changes -- which is 16 of the 17 in the fit matrix. On the 320dp Fold cover
            // screen "Continue with phone number" does not fit: 272dp of button, less 56 of
            // padding and 28 of mark and gap, leaves 188 for a label that wants about 234. It was
            // ellipsised, so the primary sign-in control on that phone read "Continue with phone
            // numb...". Letting the pill grow to two lines keeps the type size, the padding and
            // the copy the design specifies, and the screens that use it now scroll when the
            // frame runs out, so the extra height has somewhere to go.
            .heightIn(min = height)
            .graphicsLayer { scaleX = scale; scaleY = scale; alpha = if (enabled) 1f else 0.45f }
            .then(
                when (variant) {
                    // --liq-shadow-violet on the sunset CTA, DRAWN, both layers, since 14 Oct 2026.
                    //
                    // It was `Modifier.shadow(12.dp)`: Android's elevation system, whose light sits
                    // at the top-centre of the window, so the glow's direction depended on where the
                    // button sat on screen -- and a test render drew none at all, so no screenshot
                    // ever showed the deviation. verify-spec.py already forbade exactly this in
                    // TutorialShell.kt. Found comparing the Check-In footer against its sheets.
                    PrimaryButtonVariant.Sunset -> Modifier
                        .pillShadows(if (cssGradient) cssLinearGradientBrush(135f, SunsetStops.map { it.second }, SunsetStops.map { it.first }) else Brush.linearGradient(colorStops = SunsetStops.toTypedArray()), glow)
                        .clip(shape)
                    // Flat violet, not a gradient. The same glow as [Sunset], drawn the same way.
                    PrimaryButtonVariant.Violet -> Modifier
                        .pillShadows(SolidColor(Purple), glow)
                        .clip(shape)
                    // The kit's `Button variant="primary"`: flat orange under the orange glow.
                    PrimaryButtonVariant.Orange -> Modifier
                        .pillShadows(SolidColor(Orange), glow)
                        .clip(shape)
                    PrimaryButtonVariant.Ghost -> Modifier
                        .clip(shape)
                        .border(1.dp, Border, shape)
                    PrimaryButtonVariant.Plain -> Modifier.clip(shape)
                    // The kit's `Button variant="soft"`: raised fill, violet label, no shadow.
                    PrimaryButtonVariant.Soft -> Modifier.clip(shape).background(Raised)
                    // Black is one of the three appearances Apple's guidelines allow.
                    PrimaryButtonVariant.Apple -> Modifier.clip(shape).background(Color.Black)
                    // White background is required, not preferred -- the G may not sit on anything
                    // else. #747775 is the border colour from Google's own button.
                    PrimaryButtonVariant.Google -> Modifier
                        .clip(shape)
                        .background(Color.White)
                        .border(1.dp, Color(0xFF747775), shape)
                    // Facebook Blue. Recolouring to our palette is explicitly prohibited.
                    PrimaryButtonVariant.Facebook -> Modifier.clip(shape)
                        .background(Color(0xFF1877F2))
                }
            )
            .then(if (border != null) Modifier.border(border, shape) else Modifier)
            .clickable(
                interactionSource = interaction, indication = null,
                enabled = enabled, role = Role.Button, onClick = onClick,
            )
            .padding(horizontal = horizontalPadding + (border?.width ?: 0.dp)),
        horizontalArrangement = Arrangement.spacedBy(Spacing.md, Alignment.CenterHorizontally),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        leading?.invoke()
        Text(
            label,
            // A fixed width makes the group the same size on every button in the set, so centring
            // lands their icons on one line. The text sits at the start of that width rather than
            // centred inside it, or the labels would be ragged instead of the marks.
            modifier = if (labelWidth != null) Modifier.width(labelWidth) else Modifier,
            textAlign = if (labelWidth != null) TextAlign.Start else TextAlign.Center,
            color = when (variant) {
                PrimaryButtonVariant.Sunset, PrimaryButtonVariant.Violet, PrimaryButtonVariant.Orange,
                PrimaryButtonVariant.Apple, PrimaryButtonVariant.Facebook -> Color.White
                PrimaryButtonVariant.Google -> Color(0xFF1F1F1F)  // Google's specified label colour
                PrimaryButtonVariant.Ghost -> Fg
                PrimaryButtonVariant.Soft -> Purple
                PrimaryButtonVariant.Plain -> Muted
            },
            fontFamily = Manrope,
            // The plain secondary is 600/15 -- one step down from the 700 every real button
            // carries, which is what stops the modal reading as two equal choices.
            fontWeight = if (variant == PrimaryButtonVariant.Plain) FontWeight.SemiBold else FontWeight.Bold,
            fontSize = if (variant == PrimaryButtonVariant.Plain) 15.sp else labelSize,
            // Two, so a label too wide for a narrow phone wraps instead of being cut. Still
            // bounded: an unbounded label would let a translation grow the control without limit.
            maxLines = labelMaxLines,
        )
        trailing?.invoke()
    }
}

/**
 * Seven, and every one is required.
 *
 * [Apple], [Google] and [Facebook] are not style choices -- each provider dictates the appearance
 * of its own sign-in button and enforces it. Google forbids recolouring or resizing the G and
 * requires a white background, making compliance a condition of app verification; Meta requires
 * its mark in white or #1877F2 and prohibits recolouring to a host brand's palette. The uniform
 * ghost treatment the design specified breaks both.
 *
 * The pill silhouette, the 56 height and the Manrope label stay -- those are ours.
 *
 * [Plain] is not a provider treatment and never carries one: it is the conflict modal's secondary,
 * which has no border precisely so the pair does not read as two equal choices.
 *
 * [Violet] is the recovery action on a permission card (SHOWUP-156). FLAT violet rather than the
 * sunset gradient, and that difference is the point: sunset is reserved for commitment beats, and
 * "Allow photo access" is the user getting back to where they already were. Added as a variant
 * rather than a second button, which is the rule this file exists to enforce.
 *
 * [Orange] is the kit's own `Button variant="primary"`: flat `--liq-orange-500` with `--liq-shadow-cta`.
 * First drawn as a recovery too -- `Try again` when the Date screen or the chat could not load
 * (SHOWUP-193 / 194, 9 Nov 2026).
 *
 * [Soft] is the kit's `Button variant="soft"`: [Raised] under a [Purple] label, no glow. The Date screen's `Change meet
 * time` pill, with a hairline border (SHOWUP-212).
 */
enum class PrimaryButtonVariant { Sunset, Violet, Orange, Ghost, Plain, Apple, Google, Facebook, Soft }
