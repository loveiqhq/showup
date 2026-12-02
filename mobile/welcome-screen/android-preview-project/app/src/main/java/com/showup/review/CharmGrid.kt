/*
 * CharmGrid.kt
 * ShowUp · "Send {name} a charm?": sixteen tiles in four equal columns (SHOWUP-203)
 *
 * A REAL GRID, never a FlowRow: `repeat(4, 1fr)` is four equal columns whatever the tiles hold, and a row's tiles stretch
 * to the tallest in it, as CSS grid items do. Shown only after vibe row 1 or 2; the model removes it on row 3.
 *
 * GREEN FLAG'S GREEN is `oklch(0.62 0.13 155)`. Converted once through OKLab, linear sRGB and the sRGB gamma:
 * (52.08, 156.60, 98.48) of 255, inside the gamut, so #349D62.
 */
package com.showup.review

import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.showup.designsystem.BlushStops
import com.showup.designsystem.Border
import com.showup.designsystem.CssEase
import com.showup.designsystem.Fg
import com.showup.designsystem.FgSubtle
import com.showup.designsystem.Motion
import com.showup.designsystem.Orange
import com.showup.designsystem.balanceWrap
import com.showup.designsystem.cssLineBox
import com.showup.designsystem.rememberMotion
import com.showup.welcome.BrandIcon
import com.showup.welcome.Icon

/** `oklch(0.62 0.13 155)` as sRGB, see the header. */
internal val GreenFlag = Color(0xFF349D62)

private val TileShape = RoundedCornerShape(16.dp)

/** `padding: 12px 4px` plus the 1.5 border CSS counts inside the box. */
private val TilePadding = PaddingValues(horizontal = 4.dp + 1.5.dp, vertical = 12.dp + 1.5.dp)

private val LabelStyle = manrope(11f, FontWeight.Bold, Fg, lineHeight = 1.15f)

private fun iconOf(name: String): BrandIcon = when (name) {
    "zap" -> BrandIcon.Zap
    "butterfly" -> BrandIcon.Butterfly
    "flag" -> BrandIcon.Flag
    "smile" -> BrandIcon.Smile
    "ear" -> BrandIcon.Ear
    "sun" -> BrandIcon.Sun
    "shield-check" -> BrandIcon.ShieldCheck
    "lightbulb" -> BrandIcon.Lightbulb
    "message-circle" -> BrandIcon.MessageCircle
    "eye" -> BrandIcon.Eye
    "sparkles" -> BrandIcon.Sparkles
    "gift" -> BrandIcon.Gift
    "flame" -> BrandIcon.Flame
    "coffee" -> BrandIcon.Coffee
    "heart" -> BrandIcon.Heart
    "star" -> BrandIcon.Star
    else -> error("no icon for $name")
}

/** The grid, with its title and sub. The caller wraps it in the `su-mismatch-in` entrance. */
@Composable
fun CharmGrid(name: String, selected: Set<String>, onToggle: (String) -> Unit, modifier: Modifier = Modifier) {
    Column(modifier.fillMaxWidth()) {
        Text(
            ReviewCopy.charmTitle(name),
            modifier = Modifier.padding(bottom = 4.dp).semantics { heading() }, // marginBottom: 4
            style = manrope(15f, FontWeight.SemiBold, Fg),
        )
        Text(
            ReviewCopy.charmSub(name),
            modifier = Modifier.padding(bottom = 10.dp), // marginBottom: 10
            style = manrope(12f, FontWeight.Normal, FgSubtle),
        )
        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) { // grid gap: 8
            ReviewCopy.charms.chunked(4).forEach { rowCharms ->
                Row(Modifier.fillMaxWidth().height(IntrinsicSize.Min), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    rowCharms.forEach { c ->
                        CharmTile(c, c.id in selected, { onToggle(c.id) }, Modifier.weight(1f).fillMaxHeight())
                    }
                }
            }
        }
    }
}

@Composable
private fun CharmTile(charm: Charm, selected: Boolean, onClick: () -> Unit, modifier: Modifier) {
    val motion = rememberMotion()
    // `transition: border-color 160ms, background 160ms`, no curve named: CSS `ease`.
    val blush by animateFloatAsState(
        if (selected) 1f else 0f,
        tween(if (motion.enabled) Motion.TINT else 0, easing = CssEase),
        label = "charmBlush",
    )
    val edge by animateColorAsState(
        if (selected) Orange else Border,
        tween(if (motion.enabled) Motion.TINT else 0, easing = CssEase),
        label = "charmEdge",
    )
    val iconColor = if (selected) Orange else if (charm.tinted) GreenFlag else Fg
    val style = LabelStyle.copy(color = if (selected) Orange else Fg, textAlign = TextAlign.Center)
    val text = AnnotatedString(charm.label)
    Column(
        modifier
            .heightIn(min = 88.dp) // minHeight: 88
            .clip(TileShape)
            .drawBehind {
                drawRect(Color.White)
                if (blush > 0f) {
                    // `--su-grad-blush`, 180deg, faded in over the white as the background transition does.
                    drawRect(Brush.verticalGradient(colorStops = BlushStops.map { it.first to it.second.copy(alpha = blush) }.toTypedArray()))
                }
            }
            .border(1.5.dp, edge, TileShape)
            .toggleable(value = selected, role = Role.Checkbox, onValueChange = { onClick() })
            .padding(TilePadding),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterVertically),
    ) {
        Icon(iconOf(charm.icon), 22.dp, tint = iconColor, strokeWidth = 2f)
        Text(
            charm.label,
            modifier = Modifier.balanceWrap(text, style, centered = true).cssLineBox(style.lineHeight),
            style = style,
        )
    }
}
