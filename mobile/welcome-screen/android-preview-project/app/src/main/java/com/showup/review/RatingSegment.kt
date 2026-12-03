/*
 * RatingSegment.kt
 * ShowUp · the labelled segmented control every review answer uses (SHOWUP-203)
 *
 * `RatingSegment` in `screen-rating-reference.jsx`: a white card, an uppercase eyebrow and a soft tray whose chosen
 * segment fills with the sunset gradient, the violet glow and a check. A selected `dangerValue` turns red instead.
 * ONE control for Reviews 01 to 05: `locked` and `lockedHint` are Review 04's and are built now, unused here.
 *
 * THE REFERENCE TAKES AN `icon` AND NEVER DRAWS IT (its markup has only the label span). The parameter is kept so the
 * call sites read as the reference's do, and nothing is drawn for it: adding a mark the sheet lacks would be the
 * "invented icon" the fidelity rules warn about.
 */
package com.showup.review

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.background
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import com.showup.designsystem.fitWordsOf
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.showup.designsystem.Card
import com.showup.designsystem.CssEase
import com.showup.designsystem.CssShadow
import com.showup.designsystem.Danger
import com.showup.designsystem.Fg
import com.showup.designsystem.FgSubtle
import com.showup.designsystem.Motion
import com.showup.designsystem.Raised
import com.showup.designsystem.ShadowViolet
import com.showup.designsystem.SunsetStops
import com.showup.designsystem.cssLinearGradientBrush
import com.showup.designsystem.rememberMotion
import com.showup.designsystem.roundedShadows
import com.showup.welcome.BrandIcon
import com.showup.welcome.Icon

/** The tray's radius, a segment's and the card's inset: `borderRadius: 16`, `12`, `padding: 14` (+1 for the card's border). */
private val TrayShape = RoundedCornerShape(16.dp)
private val SegmentShape = RoundedCornerShape(12.dp)
private val CardInset = PaddingValues(14.dp + 1.dp)

/** `0 8px 20px rgba(251,50,59,0.28)`: the red glow under a selected danger answer. */
private val DangerGlow = CssShadow(Danger.copy(alpha = 0.28f), offsetY = 8.dp, blur = 20.dp)

private val EyebrowStyle = manrope(11.5f, FontWeight.ExtraBold, FgSubtle, letterSpacing = 0.12f)
private val LockedLabelStyle = manrope(10.5f, FontWeight.ExtraBold, FgSubtle, letterSpacing = 0.08f)
private val HintStyle = manrope(12f, FontWeight.Normal, FgSubtle, lineHeight = 1.4f)

@Composable
fun RatingSegment(
    icon: BrandIcon,
    label: String,
    options: List<String>,
    value: String?,
    onChange: (String) -> Unit,
    modifier: Modifier = Modifier,
    locked: Boolean = false,
    lockedHint: String? = null,
    dangerValue: String? = null,
) {
    @Suppress("UNUSED_VARIABLE") val unusedByTheReference = icon
    Card(modifier, contentPadding = CardInset) {
        Row(
            Modifier.fillMaxWidth().padding(bottom = 10.dp), // marginBottom: 10
            horizontalArrangement = Arrangement.spacedBy(8.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(label.uppercase(), modifier = Modifier.weight(1f, fill = false), style = EyebrowStyle)
            if (locked) {
                // `marginLeft: auto`: pushed to the end of the row.
                Spacer(Modifier.weight(1f))
                Row(horizontalArrangement = Arrangement.spacedBy(4.dp), verticalAlignment = Alignment.CenterVertically) {
                    Icon(BrandIcon.Lock, 12.dp, tint = FgSubtle, strokeWidth = 2.2f)
                    Text(ReviewCopyLocked.LABEL.uppercase(), style = LockedLabelStyle)
                }
            }
        }
        Row(
            Modifier
                .fillMaxWidth()
                .background(Raised.copy(alpha = if (locked) 0.96f else 1f), TrayShape)
                .padding(5.dp)
                .selectableGroup(),
            horizontalArrangement = Arrangement.spacedBy(6.dp),
        ) {
            options.forEach { option ->
                val on = value == option
                Segment(
                    text = option,
                    on = on,
                    danger = on && dangerValue != null && option == dangerValue,
                    locked = locked,
                    onClick = { if (!locked) onChange(option) },
                    modifier = Modifier.weight(1f),
                )
            }
        }
        if (locked && lockedHint != null) {
            Row(
                Modifier.padding(top = 10.dp),
                horizontalArrangement = Arrangement.spacedBy(6.dp),
                verticalAlignment = Alignment.Top,
            ) {
                Box(Modifier.padding(top = 1.dp)) { Icon(BrandIcon.AlertCircle, 13.dp, tint = FgSubtle, strokeWidth = 2.2f) }
                Text(lockedHint, modifier = Modifier.weight(1f), style = HintStyle)
            }
        }
    }
}

/** The lock label the reference spells `Locked` (Review 04's; unused until then). */
internal object ReviewCopyLocked {
    const val LABEL = "Locked"
}

@Composable
private fun Segment(
    text: String,
    on: Boolean,
    danger: Boolean,
    locked: Boolean,
    onClick: () -> Unit,
    modifier: Modifier,
) {
    val motion = rememberMotion()
    // `transition: background 160ms, color 160ms, box-shadow 160ms` names no curve, so the browser runs CSS `ease`.
    val spec = tween<Float>(if (motion.enabled) Motion.TINT else 0, easing = CssEase)
    val sunset by animateFloatAsState(if (on && !danger) 1f else 0f, spec, label = "sunset")
    val red by animateFloatAsState(if (danger) 1f else 0f, spec, label = "danger")
    val ink by animateFloatAsState(if (on) 1f else 0f, spec, label = "ink")
    val lockedOff = locked && !on
    val rest = if (lockedOff) FgSubtle else Fg
    val textColor = lerp(rest, Color.White, ink)
    Box(
        modifier
            .alpha(if (lockedOff) 0.5f else 1f) // opacity: lockedOff ? 0.5 : 1
            .heightIn(min = 44.dp) // height: 44; a floor so the largest font grows the segment instead of clipping it
            .selectable(selected = on, enabled = !locked, role = Role.RadioButton, onClick = onClick),
        contentAlignment = Alignment.Center,
    ) {
        // The fills are drawn as colour alpha, not as a layer's alpha, so their glow is not clipped to the node.
        if (sunset > 0f) {
            val colors = SunsetStops.map { it.second.copy(alpha = sunset) }
            Box(
                Modifier.matchParentSize().roundedShadows(
                    cssLinearGradientBrush(135f, colors, SunsetStops.map { it.first }),
                    12.dp,
                    ShadowViolet.map { it.copy(color = it.color.copy(alpha = it.color.alpha * sunset)) },
                ),
            )
        }
        if (red > 0f) {
            Box(
                Modifier.matchParentSize().roundedShadows(
                    SolidColor(Danger.copy(alpha = red)),
                    12.dp,
                    listOf(DangerGlow.copy(color = DangerGlow.color.copy(alpha = DangerGlow.color.alpha * red))),
                ),
            )
        }
        Row(
            Modifier.padding(horizontal = 4.dp),
            horizontalArrangement = Arrangement.spacedBy(6.dp, Alignment.CenterHorizontally),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            if (on) Icon(if (locked) BrandIcon.Lock else BrandIcon.Check, 14.dp, tint = Color.White, strokeWidth = 2.6f)
            // `On time` broke inside `time` at 180 % on a 320 phone; a word wider than its option is shrunk to it instead.
            val optionStyle = manrope(14f, FontWeight.Bold, textColor)
            Text(
                text,
                modifier = Modifier.fitWordsOf(text, optionStyle),
                style = optionStyle,
            )
        }
    }
}
