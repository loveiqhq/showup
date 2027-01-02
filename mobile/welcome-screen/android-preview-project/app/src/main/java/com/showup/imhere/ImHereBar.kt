/*
 * ImHereBar.kt
 * ShowUp · A, B and C, the I'm here bar (SHOWUP-211, Date 03), from `ImHereBar` in `screen-imhere-reference.jsx`
 *
 * The Date screen's footer slot until the person's own I'm here (R15: swapped on the state, never by Y). It replaces
 * the Check-in bar (SHOWUP-195, retired): no guard, no End date link -- End date needs your own I'm here, so it lives
 * on the date status bar.
 *
 * NO BACKDROP BLUR. The reference's `rgba(29,17,41,.86)` + `blur(20px)` is composited here: the ink at 86 % over
 * [Cream], opaque, so what scrolls behind the bar never shows through it (the 193 rule for the TabBar's glass, kept
 * from the Check-in bar).
 *
 * THE EXTREME SIZES. The text column never goes below its longest word: where pin + text + button cannot share one
 * row, the button goes under the text, full width, 12 below (the bar's own column gap) -- the Check-in bar's R12
 * answer, kept. C's two buttons are under the text at every size, side by side where both labels fit (addendum 2).
 */
package com.showup.imhere

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.compositeOver
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.disabled
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.showup.date.pressable
import com.showup.designsystem.Cream
import com.showup.designsystem.CssShadow
import com.showup.designsystem.Fg
import com.showup.designsystem.LilacCard
import com.showup.designsystem.Lora
import com.showup.designsystem.Manrope
import com.showup.designsystem.ShadowCta
import com.showup.designsystem.SunsetStops
import com.showup.designsystem.blinkLineBox
import com.showup.designsystem.pillShadows
import com.showup.designsystem.prettyWrap
import com.showup.designsystem.roundedShadows
import com.showup.search.cssLinearGradient
import com.showup.welcome.BrandIcon
import com.showup.welcome.Icon

const val IM_HERE_BAR_TAG = "imhere:bar"
const val IM_HERE_BAR_TILE_TAG = "imhere:bar-tile"

/** A's `I'm here`, and B's disabled `From {meet − 10}` in the same place. */
const val IM_HERE_BAR_BUTTON_TAG = "imhere:bar-button"

/** C's `Show my code` and `Scan {name}'s code`. */
const val IM_HERE_BAR_SHOW_TAG = "imhere:bar-show"
const val IM_HERE_BAR_SCAN_TAG = "imhere:bar-scan"

/** `rgba(29,17,41,.86)` over the cream, as one opaque colour. */
private val BarFill = Fg.copy(alpha = 0.86f).compositeOver(Cream)

/** `0 -6px 24px rgba(29,17,41,.22)`, cast up. */
private val BarLift = listOf(CssShadow(Fg.copy(alpha = 0.22f), offsetY = (-6).dp, blur = 24.dp))

private val BarTitle = TextStyle(
    fontFamily = Lora, fontWeight = FontWeight.Bold, fontSize = 18.sp, lineHeight = (18 * 1.15).sp, color = Color.White,
)
private val BarLine = TextStyle(fontFamily = Manrope, fontSize = 12.5.sp, lineHeight = (12.5 * 1.4).sp, color = Color.White)

/**
 * Padding 16 16 14, column gap 12, top corners 22. The row is centred, gap 14: the pin tile 46 (radius 14, white 12 %,
 * `map-pin` 22 / 2.2), the text (Lora 700 18 / 1.15 over Manrope 12.5 / 1.4, 3 below, pretty) and, unless the window
 * has closed, the button (min-h 46, pad 0 18, pill, Manrope 800 15, nowrap): A sunset under `--liq-shadow-cta`,
 * `I’m here`; B white 16 % with `#E8DCF5` ink, no glow, disabled, `From {meet − 10}`. C has no button in the row:
 * `Show my code` (`users`) and `Scan {name}’s code` (`camera`) share the row under it, gap 8 (min-h 46, pill, white 12 %
 * under a 1 px white 28 % border, the icon 17 / 2.2 and Manrope 700 14.5, gap 8).
 *
 * [opens] and [closes] are the window's two times as the bar prints them ([imHereClock]).
 */
@Composable
fun ImHereBar(
    name: String,
    window: ImHereWindow,
    opens: String,
    closes: String,
    onTap: () -> Unit,
    onShowCode: () -> Unit,
    onScan: () -> Unit,
    modifier: Modifier = Modifier,
    /** False from the date's end on (meet + 2 h): the server refuses a scan then, so neither button is offered. */
    scanShown: Boolean = true,
) {
    val closed = window == ImHereWindow.Closed
    val before = window == ImHereWindow.Before
    val shape = RoundedCornerShape(topStart = 22.dp, topEnd = 22.dp)
    Column(
        modifier
            .fillMaxWidth()
            .testTag(IM_HERE_BAR_TAG)
            // The shadow's fill is the bar's own, so the rounded bottom corners it draws are covered.
            .roundedShadows(SolidColor(BarFill), 22.dp, BarLift)
            .background(BarFill, shape)
            .padding(start = 16.dp, top = 16.dp, end = 16.dp, bottom = 14.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        val pin: @Composable () -> Unit = {
            Box(
                Modifier
                    .testTag(IM_HERE_BAR_TILE_TAG)
                    .size(46.dp)
                    .background(Color.White.copy(alpha = 0.12f), RoundedCornerShape(14.dp))
                    .clearAndSetSemantics {},
                contentAlignment = Alignment.Center,
            ) { Icon(BrandIcon.MapPin, 22.dp, tint = Color.White, strokeWidth = 2.2f) }
        }
        val text: @Composable () -> Unit = {
            Column {
                val title = AnnotatedString(ImHereCopy.named(ImHereCopy.BAR_TITLE, name))
                Text(title, Modifier.blinkLineBox(BarTitle), style = BarTitle)
                val line = AnnotatedString(
                    if (closed) ImHereCopy.named(ImHereCopy.BAR_CLOSED_BOTH_WAYS, name) else ImHereCopy.barLine(opens, closes),
                )
                Text(line, Modifier.padding(top = 3.dp).prettyWrap(line, BarLine).blinkLineBox(BarLine), style = BarLine)
            }
        }
        if (closed) {
            Row(horizontalArrangement = Arrangement.spacedBy(14.dp), verticalAlignment = Alignment.CenterVertically) {
                pin()
                Box(Modifier.weight(1f)) { text() }
            }
            if (scanShown) {
                // Two equal halves: both pills carry the same 1 px border on each side.
                FlexPair(
                    gap = 8.dp,
                    firstBase = 2.dp,
                    secondBase = 2.dp,
                    first = { ClosedButton(BrandIcon.Users, ImHereCopy.SHOW_MY_CODE, IM_HERE_BAR_SHOW_TAG, onShowCode) },
                    second = { ClosedButton(BrandIcon.Camera, ImHereCopy.named(ImHereCopy.SCAN_CODE, name), IM_HERE_BAR_SCAN_TAG, onScan) },
                )
            }
        } else {
            BarRow(pin, text) {
                if (before) BeforeButton(ImHereCopy.barBefore(opens)) else TapButton(onTap)
            }
        }
    }
}

/** A's `I'm here`: the sunset pill with its glow. */
@Composable
private fun TapButton(onTap: () -> Unit) {
    Box(
        Modifier
            .testTag(IM_HERE_BAR_BUTTON_TAG)
            .heightIn(min = 46.dp)
            .pressable(Role.Button, onClick = onTap)
            // The glow behind, then the reference's 135deg sunset clipped to the pill.
            .pillShadows(Brush.linearGradient(colorStops = SunsetStops.toTypedArray()), ShadowCta)
            .clip(RoundedCornerShape(50))
            .cssLinearGradient(135f, SunsetStops.map { it.second }, SunsetStops.map { it.first })
            .padding(horizontal = 18.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(
            ImHereCopy.IM_HERE, color = Color.White, fontFamily = Manrope,
            fontWeight = FontWeight.ExtraBold, fontSize = 15.sp, maxLines = 1, softWrap = false,
        )
    }
}

/** B's `From {meet − 10}`: the same pill, white 16 % with lilac ink, no glow, and disabled (`aria-disabled`). */
@Composable
private fun BeforeButton(label: String) {
    Box(
        Modifier
            .testTag(IM_HERE_BAR_BUTTON_TAG)
            .heightIn(min = 46.dp)
            .semantics(mergeDescendants = true) { role = Role.Button; disabled() }
            .background(Color.White.copy(alpha = 0.16f), RoundedCornerShape(50))
            .padding(horizontal = 18.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(label, color = LilacCard, fontFamily = Manrope, fontWeight = FontWeight.ExtraBold, fontSize = 15.sp, maxLines = 1, softWrap = false)
    }
}

/** One of C's two buttons. */
@Composable
private fun ClosedButton(icon: BrandIcon, label: String, tag: String, onClick: () -> Unit) {
    val pill = RoundedCornerShape(50)
    Row(
        Modifier
            .fillMaxWidth()
            .heightIn(min = 46.dp)
            .testTag(tag)
            .pressable(Role.Button, onClick = onClick)
            .background(Color.White.copy(alpha = 0.12f), pill)
            // CSS draws the 1 px border inside the 46; only 2 more at the sides, so the pair shares one row at 375.
            .border(1.dp, Color.White.copy(alpha = 0.28f), pill)
            .padding(horizontal = 3.dp),
        horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(icon, 17.dp, tint = Color.White, strokeWidth = 2.2f)
        Text(label, color = Color.White, fontFamily = Manrope, fontWeight = FontWeight.Bold, fontSize = 14.5.sp, textAlign = TextAlign.Center)
    }
}

/**
 * The pin, the text and the button in one row (gap 14, centred) where the text keeps at least its longest word;
 * otherwise the pin and the text share the first row and the button runs full width under them, 12 below.
 */
@Composable
private fun BarRow(pin: @Composable () -> Unit, text: @Composable () -> Unit, button: @Composable () -> Unit) {
    Layout(contents = listOf(pin, text, button), modifier = Modifier.fillMaxWidth()) { (pins, texts, buttons), constraints ->
        val loose = constraints.copy(minWidth = 0, minHeight = 0)
        val gap = 14.dp.roundToPx()
        val under = 12.dp.roundToPx()
        val width = constraints.maxWidth
        val pinP = pins.first().measure(loose)
        // Intrinsics, not a measure: a Measurable may be measured once, and the button's final width depends on the choice.
        val buttonW = buttons.first().maxIntrinsicWidth(Constraints.Infinity)
        val longestWord = texts.first().minIntrinsicWidth(Constraints.Infinity)
        val inline = pinP.width + gap + longestWord + gap + buttonW <= width
        if (inline) {
            val buttonP = buttons.first().measure(loose)
            val textP = texts.first().measure(
                Constraints(maxWidth = (width - pinP.width - buttonP.width - 2 * gap).coerceAtLeast(0), maxHeight = Constraints.Infinity),
            )
            val h = maxOf(pinP.height, textP.height, buttonP.height)
            layout(width, h) {
                pinP.placeRelative(0, (h - pinP.height) / 2)
                textP.placeRelative(pinP.width + gap, (h - textP.height) / 2)
                buttonP.placeRelative(width - buttonP.width, (h - buttonP.height) / 2)
            }
        } else {
            val textP = texts.first().measure(
                Constraints(maxWidth = (width - pinP.width - gap).coerceAtLeast(0), maxHeight = Constraints.Infinity),
            )
            val full = buttons.first().measure(Constraints(minWidth = width, maxWidth = width))
            val h = maxOf(pinP.height, textP.height)
            layout(width, h + under + full.height) {
                pinP.placeRelative(0, (h - pinP.height) / 2)
                textP.placeRelative(pinP.width + gap, (h - textP.height) / 2)
                full.placeRelative(0, h + under)
            }
        }
    }
}
