/*
 * VibeCard.kt
 * ShowUp · "How was your time with {name}?": three tiles, one answer (SHOWUP-203)
 *
 * The vibe card of `screen-rating-reference.jsx`. Only the tile border follows the choice, over 180 ms; the radio at the end
 * has no transition in the reference and none here.
 */
package com.showup.review

import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.showup.designsystem.BlushWash
import com.showup.designsystem.Border
import com.showup.designsystem.Card
import com.showup.designsystem.CssEase
import com.showup.designsystem.Fg
import com.showup.designsystem.FgSubtle
import com.showup.designsystem.LilacWash
import com.showup.designsystem.Motion
import com.showup.designsystem.Orange
import com.showup.designsystem.Purple
import com.showup.designsystem.Raised
import com.showup.designsystem.rememberMotion
import androidx.compose.ui.platform.testTag
import com.showup.welcome.BrandIcon
import com.showup.welcome.Icon

private val TileShape = RoundedCornerShape(16.dp)
private val PlateShape = RoundedCornerShape(12.dp)

/** The tile's `padding: 14px 16px` plus its 1.5 border, which CSS counts inside the box. */
private val TilePadding = PaddingValues(horizontal = 16.dp + 1.5.dp, vertical = 14.dp + 1.5.dp)

private fun iconOf(name: String): BrandIcon = when (name) {
    "sparkles" -> BrandIcon.Sparkles
    "sun" -> BrandIcon.Sun
    "compass" -> BrandIcon.Compass
    else -> error("no icon for $name")
}

/** The row's background, per the reference: blush, lilac, then `--liq-bg-raised`. */
private fun fillOf(row: Int): Brush = when (row) {
    0 -> BlushWash
    1 -> LilacWash
    else -> SolidColor(Raised)
}

@Composable
fun VibeCard(name: String, vibe: Int?, onVibe: (Int) -> Unit, modifier: Modifier = Modifier) {
    Card(modifier, contentPadding = PaddingValues(14.dp + 1.dp)) {
        Text(
            ReviewCopy.vibeQuestion(name),
            modifier = Modifier.padding(bottom = 12.dp).semantics { heading() }, // marginBottom: 12
            style = manrope(15f, FontWeight.SemiBold, Fg),
        )
        Column(Modifier.selectableGroup(), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            ReviewCopy.vibeRows(name).forEachIndexed { i, row ->
                VibeTile(row, i, selected = vibe == i, onClick = { onVibe(i) })
            }
        }
    }
}

@Composable
private fun VibeTile(row: VibeRow, index: Int, selected: Boolean, onClick: () -> Unit) {
    val motion = rememberMotion()
    // `transition: border-color 180ms`, no curve named: CSS `ease`.
    val edge by animateColorAsState(
        if (selected) Purple else Color.Transparent,
        tween(if (motion.enabled) Motion.FAST else 0, easing = CssEase),
        label = "vibeEdge",
    )
    Row(
        Modifier
            .fillMaxWidth()
            .heightIn(min = 44.dp)
            .background(fillOf(index), TileShape)
            .border(1.5.dp, edge, TileShape)
            .testTag(reviewVibeTileTag(index))
            .selectable(selected = selected, role = Role.RadioButton, onClick = onClick)
            .padding(TilePadding),
        horizontalArrangement = Arrangement.spacedBy(14.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(Modifier.size(36.dp).background(Color.White, PlateShape), contentAlignment = Alignment.Center) {
            Icon(iconOf(row.icon), 18.dp, tint = Orange, strokeWidth = 2.2f)
        }
        Column(Modifier.weight(1f)) {
            Text(row.title, style = manrope(15f, FontWeight.Bold, Fg))
            Text(row.sub, style = manrope(12f, FontWeight.Normal, FgSubtle))
        }
        // The radio is decorative: the tile's selected state carries the answer.
        Box(
            Modifier
                .size(22.dp)
                .background(if (selected) Purple else Color.Transparent, CircleShape)
                .border(1.5.dp, if (selected) Purple else Border, CircleShape),
            contentAlignment = Alignment.Center,
        ) {
            if (selected) Icon(BrandIcon.Check, 14.dp, tint = Color.White, strokeWidth = 3f)
        }
    }
}
