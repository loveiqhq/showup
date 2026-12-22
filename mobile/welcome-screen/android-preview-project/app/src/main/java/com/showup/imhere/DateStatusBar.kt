/*
 * DateStatusBar.kt
 * ShowUp · K and M, the date status bar (SHOWUP-211, Date 03), from `DateStatusBar` in `screen-imhere-reference.jsx`
 *
 * The Date screen's footer slot once the person's own I'm here is stored (R15: the swap is on the state, never by
 * Y). Date 06 built its one state as `EndDateBar` (SHOWUP-197, from the same kit component); this is that bar
 * EXTENDED, never forked: M is exactly it, and K stacks the question over `{name} is here` and `End date`, because
 * two buttons do not fit one row at 390 (the reference's 4 Dec 2026 note). `EndDateBar` now draws M through here.
 *
 * NO BACKDROP BLUR. `rgba(255,251,247,.96)` + `blur(20px)` is composited: the tint at 96 % over [Cream], opaque, so
 * what scrolls behind never shows through (the 193 rule for glass bars, as `EndDateBar` had it).
 *
 * END DATE IS LOCKED BEFORE THE MEET TIME (SHOWUP-213 A, R11): [endFrom] draws it disabled as `From {meet}`, in M and K alike.
 *
 * END DATE WAITS FOR THE SWITCH. Date 06's end routes are behind the server's `DATE_ENDS_ENABLED`; with them off
 * [onEnd] is null and no End date is drawn. K keeps `{name} is here` (this ticket's), full width; M, whose one
 * line and one button are both about End date, is the host's to leave out.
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
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.compositeOver
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import kotlin.math.roundToInt
import androidx.compose.ui.unit.sp
import com.showup.date.DrawnSmall
import com.showup.date.end.END_BAR_BUTTON_TAG
import com.showup.date.end.END_BAR_TAG
import com.showup.date.end.END_BAR_TILE_TAG
import com.showup.designsystem.BorderSoft
import com.showup.designsystem.Cream
import com.showup.designsystem.Elevated
import com.showup.designsystem.Fg
import com.showup.designsystem.FgSubtle
import com.showup.designsystem.Raised
import com.showup.date.end.DateEndCopy
import com.showup.designsystem.Manrope
import com.showup.designsystem.Muted
import com.showup.designsystem.Purple
import com.showup.designsystem.ShadowViolet
import com.showup.designsystem.blinkLineBox
import com.showup.designsystem.pillShadows
import com.showup.designsystem.prettyWrap
import com.showup.welcome.BrandIcon
import com.showup.welcome.Icon

/** K's `{name} is here`. The bar, its tile and End date keep Date 06's tags: one bar, one set of names. */
const val STATUS_BAR_PARTNER_TAG = "end:bar-partner"

/** `rgba(255,251,247,.96)` over the cream, as one opaque colour. */
private val BarFill = Cream.copy(alpha = 0.96f).compositeOver(Cream)

private val BarTitle = TextStyle(fontFamily = Manrope, fontWeight = FontWeight.Bold, fontSize = 13.5.sp, color = Fg)
private val BarLine = TextStyle(fontFamily = Manrope, fontSize = 11.5.sp, lineHeight = (11.5 * 1.35).sp, color = Muted)
private val ButtonLabel = TextStyle(fontFamily = Manrope, fontWeight = FontWeight.Bold, fontSize = 14.sp)

/**
 * Padding 10 14 under a 1 px `border-top` (the soft border). M: one row, centred, gap 12 -- the calendar tile (38,
 * radius 12, violet 10 %, `calendar` 19 / 2.1), the text (13.5 / 700 over 11.5 / 1.35 muted, pretty) and `End date`
 * (h 40, pad 0 16, pill, white, 1.5 violet border, 14 / 700, nowrap); `End date` goes under the text, full width, only
 * where the text would otherwise break a word ([InfoBesideEnd]). K ([onPartnerHere] given): a column, gap 10,
 * the tile and text on top, then the two buttons in a row, gap 8, each `flex: 1` -- `{name} is here` (h 40, pad 0
 * 14, violet, `--liq-shadow-violet`, `users` 16 / 2.3, gap 7, white 14 / 700) and `End date`. Every button is drawn
 * at 40 and answers at 44; a pair that no longer fits one row at the largest type stacks, in the same order.
 */
@Composable
fun DateStatusBar(
    name: String,
    onEnd: (() -> Unit)?,
    modifier: Modifier = Modifier,
    /** K: `{name} is here`, which opens L. Null is M. */
    onPartnerHere: (() -> Unit)? = null,
    /**
     * Date 06 (SHOWUP-213, R11): the agreed meet time, formatted, while the screen's clock is before it. End date is then
     * locked -- disabled, `From {meet}` with a clock icon, in both bar states -- and [onEnd] is not called. Null: from the
     * meet time on. The host re-evaluates it on every clock tick, so the button enables at the meet time to the second.
     */
    endFrom: String? = null,
) {
    val bar = modifier
        .fillMaxWidth()
        .testTag(END_BAR_TAG)
        .background(BarFill)
        .drawBehind { drawLine(BorderSoft, Offset(0f, 0f), Offset(size.width, 0f), strokeWidth = 1.dp.toPx()) }
        // 10 14, and the 1 px rule above the content: CSS counts a border in the box.
        .padding(start = 14.dp, top = 11.dp, end = 14.dp, bottom = 10.dp)
    val line = if (onPartnerHere != null) ImHereCopy.named(ImHereCopy.STATUS_WAITING_LINE, name) else ImHereCopy.STATUS_BOTH_LINE
    if (onPartnerHere == null) {
        if (onEnd != null) {
            InfoBesideEnd(bar, info = { Info(name, line, Modifier.fillMaxWidth()) }, end = { EndButton(onEnd, endFrom) })
        } else {
            Row(bar, verticalAlignment = Alignment.CenterVertically) { Info(name, line, Modifier.weight(1f)) }
        }
    } else {
        Column(bar, verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Info(name, line, Modifier.fillMaxWidth())
            if (onEnd != null) {
                FlexPair(
                    gap = 8.dp,
                    firstBase = PARTNER_PAD * 2,
                    secondBase = (if (endFrom != null) LOCKED_PAD else END_PAD) * 2,
                    first = { PartnerButton(name, onPartnerHere) },
                    second = { EndButton(onEnd, endFrom) },
                )
            } else {
                PartnerButton(name, onPartnerHere)
            }
        }
    }
}

/**
 * M's one row: the tile and the line beside `End date` (gap 12, centred, the button at its own width on the right)
 * while the line keeps its longest word whole. Past that -- 200 % type on a 320 phone, where `finished.` broke in two
 * (the Task 5 fit sweep) -- `End date` goes under the text, full width, 10 below: K's own gap, and the I'm here bar's
 * answer to the same squeeze (its button under the text). The type is never shrunk and no word is ever broken.
 */
@Composable
private fun InfoBesideEnd(modifier: Modifier, info: @Composable () -> Unit, end: @Composable () -> Unit) {
    Layout(contents = listOf(info, end), modifier = modifier) { (infos, ends), constraints ->
        val width = constraints.maxWidth
        val gap = 12.dp.roundToPx()
        val info0 = infos.first()
        val end0 = ends.first()
        // Intrinsics, not a measure: a Measurable may be measured once, and which layout it gets depends on these.
        val endW = end0.maxIntrinsicWidth(Constraints.Infinity)
        if (info0.minIntrinsicWidth(Constraints.Infinity) + gap + endW <= width) {
            val endP = end0.measure(Constraints.fixedWidth(endW))
            val infoP = info0.measure(Constraints(maxWidth = (width - gap - endW).coerceAtLeast(0)))
            val h = maxOf(infoP.height, endP.height)
            layout(width, h) {
                infoP.placeRelative(0, (h - infoP.height) / 2)
                endP.placeRelative(width - endW, (h - endP.height) / 2)
            }
        } else {
            val under = 10.dp.roundToPx()
            val infoP = info0.measure(Constraints(maxWidth = width))
            val endP = end0.measure(Constraints.fixedWidth(width))
            layout(width, infoP.height + under + endP.height) {
                infoP.placeRelative(0, 0)
                endP.placeRelative(0, infoP.height + under)
            }
        }
    }
}

/**
 * K's two buttons as CSS lays out two `flex: 1` siblings (`flex-basis: 0%`, border-box): each starts from its own padding
 * and border -- [firstBase] for `{name} is here`, [secondBase] for End date -- and they share the rest of the row
 * equally, so End date is the wider by the difference. Chrome draws them 166.5 and 172.5 wide at 375; equal halves put
 * End date's edge 2.5 dp off (the Task 5 pixel audit). A pair whose label does not fit its share stacks, full width, in
 * the same order, [gap] apart, as [com.showup.designsystem.ButtonPair] does.
 */
@Composable
internal fun FlexPair(gap: Dp, firstBase: Dp, secondBase: Dp, first: @Composable () -> Unit, second: @Composable () -> Unit) {
    Layout(contents = listOf(first, second)) { (a, b), constraints ->
        val w = constraints.maxWidth
        val space = gap.roundToPx()
        val share = (w - space - firstBase.toPx() - secondBase.toPx()) / 2f
        val wa = (firstBase.toPx() + share).roundToInt().coerceAtLeast(0)
        val wb = (w - space - wa).coerceAtLeast(0)
        val first0 = a.first()
        val second0 = b.first()
        // A label "fits" when its button's single-line width does: the button's own intrinsic.
        if (first0.maxIntrinsicWidth(Constraints.Infinity) <= wa && second0.maxIntrinsicWidth(Constraints.Infinity) <= wb) {
            val pa = first0.measure(Constraints.fixedWidth(wa))
            val pb = second0.measure(Constraints.fixedWidth(wb))
            val h = maxOf(pa.height, pb.height)
            layout(w, h) {
                pa.placeRelative(0, (h - pa.height) / 2)
                pb.placeRelative(w - wb, (h - pb.height) / 2)
            }
        } else {
            val pa = first0.measure(Constraints.fixedWidth(w))
            val pb = second0.measure(Constraints.fixedWidth(w))
            layout(w, pa.height + space + pb.height) {
                pa.placeRelative(0, 0)
                pb.placeRelative(0, pa.height + space)
            }
        }
    }
}

/** `{name} is here`'s side padding (`0 14px`, no border) and End date's (`0 16px` inside the 1.5 border). */
private val PARTNER_PAD = 14.dp
private val END_PAD = 17.5.dp

/** The locked End date's side padding: `0 16px` inside a 1 px border, not the 1.5 px one. */
private val LOCKED_PAD = 17.dp

/** The tile and the two lines, gap 12, centred. */
@Composable
private fun Info(name: String, line: String, modifier: Modifier) {
    Row(modifier, horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
        Box(
            Modifier
                .testTag(END_BAR_TILE_TAG)
                .size(38.dp)
                .background(Purple.copy(alpha = 0.10f), RoundedCornerShape(12.dp))
                .clearAndSetSemantics {},
            contentAlignment = Alignment.Center,
        ) { Icon(BrandIcon.Calendar, 19.dp, tint = Purple, strokeWidth = 2.1f) }
        Column(Modifier.weight(1f)) {
            Text(ImHereCopy.named(ImHereCopy.BAR_TITLE, name), Modifier.blinkLineBox(BarTitle), style = BarTitle)
            val text = AnnotatedString(line)
            Text(text, Modifier.prettyWrap(text, BarLine).blinkLineBox(BarLine), style = BarLine)
        }
    }
}

/**
 * `End date`: white, the 1.5 violet border, violet 14 / 700. It fills the width its parent gives it: K's `flex: 1`
 * half, M's own width (its intrinsic, [InfoBesideEnd]), or the full row once M stacks. [endFrom] set is the locked state
 * (SHOWUP-213 A): the raised fill, the subtle ink, a 1 px soft border, `clock` 15 / 2.2 and `From {meet}`, gap 7; drawn as
 * a disabled button, so it has no click, no press scale and no event.
 */
@Composable
private fun EndButton(onEnd: () -> Unit, endFrom: String? = null) {
    val locked = endFrom != null
    val label = if (locked) DateEndCopy.END_FROM.format(endFrom) else ImHereCopy.END_DATE
    DrawnSmall(
        label = label,
        onClick = if (locked) null else onEnd,
        touch = Modifier.testTag(END_BAR_BUTTON_TAG),
        modifier = Modifier.fillMaxWidth(),
    ) { press ->
        Row(
            press
                .fillMaxWidth()
                .heightIn(min = 40.dp)
                .background(if (locked) Raised else Elevated, RoundedCornerShape(50))
                .border(if (locked) 1.dp else 1.5.dp, if (locked) BorderSoft else Purple, RoundedCornerShape(50))
                // Pad 0 16 plus the border CSS counts in the width.
                .padding(horizontal = if (locked) LOCKED_PAD else END_PAD),
            horizontalArrangement = Arrangement.spacedBy(7.dp, Alignment.CenterHorizontally),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            if (locked) Icon(BrandIcon.Clock, 15.dp, tint = FgSubtle, strokeWidth = 2.2f)
            Text(label, style = ButtonLabel.copy(color = if (locked) FgSubtle else Purple), maxLines = 1, softWrap = false)
        }
    }
}

/** K's `{name} is here`: violet, its glow, `users` before the name. */
@Composable
private fun PartnerButton(name: String, onPartnerHere: () -> Unit) {
    val label = ImHereCopy.named(ImHereCopy.PARTNER_IS_HERE, name)
    DrawnSmall(
        label = label,
        onClick = onPartnerHere,
        touch = Modifier.testTag(STATUS_BAR_PARTNER_TAG),
        modifier = Modifier.fillMaxWidth(),
    ) { press ->
        Row(
            press
                .fillMaxWidth()
                .heightIn(min = 40.dp)
                .pillShadows(SolidColor(Purple), ShadowViolet)
                .padding(horizontal = PARTNER_PAD),
            horizontalArrangement = Arrangement.spacedBy(7.dp, Alignment.CenterHorizontally),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Icon(BrandIcon.Users, 16.dp, tint = Color.White, strokeWidth = 2.3f)
            Text(label, style = ButtonLabel.copy(color = Color.White), maxLines = 1, softWrap = false)
        }
    }
}
