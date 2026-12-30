/*
 * ShowUpCount.kt
 * ShowUp · the Show-up display: a count of dates attended, never a percentage (SHOWUP-184)
 *
 * NEW SHARED COMPONENT, "next to Chip" as the ticket puts it: every Show-up display moves onto this
 * one, and the percentage `ShowUpPill` stays only on screens not yet re-ticketed (epic rule 4).
 * `N dates attended` counts dates both people confirmed; 0 reads `New in the App` whether the person
 * is new or has had no confirmed date yet. A missed date is never counted, shown or recorded.
 *
 * The reference's `ShowUpCount`, unchanged: an inline pill, gap 6, Manrope 700 at line-height 1,
 * the number at 800. `New` is 10% violet on violet with `sparkles`; a count is the kit's `good` tone
 * (`showUpTone(100)`: 10% green on #0A7A47) with `shield-check`. The icon is the type size + 1.
 */
package com.showup.designsystem

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.ui.draw.alpha
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import kotlin.math.ceil
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.showup.welcome.BrandIcon
import com.showup.welcome.Icon

enum class ShowUpCountSize(val fontSize: TextUnit, val horizontal: Dp, val vertical: Dp) {
    /** `4px 9px` at 11 -- the meet card's. */
    Xs(11.sp, 9.dp, 4.dp),
    Sm(12.sp, 12.dp, 7.dp),
    Md(12.5.sp, 12.dp, 7.dp),
}

/** The zero state's words: "whether the user is new or has had no confirmed date yet". */
const val SHOW_UP_NEW = "New in the App"

/** `N dates attended` · `1 date attended` · `New in the App`. Never a percentage. */
fun showUpCountLabel(count: Int): String = when {
    count <= 0 -> SHOW_UP_NEW
    count == 1 -> "1 date attended"
    else -> "$count dates attended"
}

/** `rgba(129,42,236,.10)`, the `New in the App` fill. */
private val NewFill = Purple.copy(alpha = 0.10f)

/** `showUpTone(100).softBg`, `rgba(0,171,85,.10)` -- a count's fill. Its ink is [SuccessFg]. */
private val CountFill = Success.copy(alpha = 0.10f)

/** The dark variant's `New in the App`: `rgba(255,255,255,.92)`. */
private val DarkNewFill = Elevated.copy(alpha = 0.92f)

/**
 * @param dark `variant="dark"`, over a photo (the Premium grid card): a count on `showUpTone(100)`'s
 *   dark pill, `New in the App` on white at .92, both over a backdrop blur of 8.
 * @param glass what that blur sees -- the photo under the pill, drawn again and blurred by the
 *   caller, who knows the photo. Behind the fill, clipped to the pill.
 */
@Composable
fun ShowUpCount(
    count: Int,
    modifier: Modifier = Modifier,
    size: ShowUpCountSize = ShowUpCountSize.Md,
    dark: Boolean = false,
    glass: (@Composable (Modifier) -> Unit)? = null,
) {
    val isNew = count <= 0
    val ink = when {
        isNew -> Purple
        dark -> ShowUpDarkInk
        else -> SuccessFg
    }
    val fill = when {
        dark && isNew -> DarkNewFill
        dark -> ShowUpDarkFill
        isNew -> NewFill
        else -> CountFill
    }
    val label = showUpCountLabel(count)
    // The icon follows the type, as the reference's `fs + 1` does, so it scales with the font.
    val iconSize = with(LocalDensity.current) { (size.fontSize.value + 1).sp.toDp() }
    val pill = RoundedCornerShape(percent = 50)
    Box(modifier.clip(pill)) {
        glass?.invoke(Modifier.matchParentSize())
        ShowUpCountRow(count, isNew, ink, label, iconSize, size, Modifier.background(fill, pill))
    }
}

@Composable
private fun ShowUpCountRow(
    count: Int,
    isNew: Boolean,
    ink: Color,
    label: String,
    iconSize: Dp,
    size: ShowUpCountSize,
    modifier: Modifier,
) {
    Row(
        modifier
            .padding(horizontal = size.horizontal, vertical = size.vertical)
            // One node for a screen reader: the sentence, not an icon and two runs of text.
            .clearAndSetSemantics { contentDescription = label },
        horizontalArrangement = Arrangement.spacedBy(6.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(if (isNew) BrandIcon.Sparkles else BrandIcon.ShieldCheck, iconSize, tint = ink, strokeWidth = 2.2f)
        // The widest word at full size, in the count's heaviest weight: what [fitWords] keeps whole.
        val measurer = rememberTextMeasurer()
        val longestWord = remember(label, size, LocalDensity.current) {
            val style = TextStyle(fontFamily = Manrope, fontWeight = FontWeight.ExtraBold, fontSize = size.fontSize)
            label.split(' ').maxOf { measurer.measure(it, style, maxLines = 1, softWrap = false).size.width }
        }
        Text(
            if (isNew) {
                buildAnnotatedString { append(label) }
            } else {
                buildAnnotatedString {
                    withStyle(SpanStyle(fontWeight = FontWeight.ExtraBold)) { append(count.toString()) }
                    append(label.removePrefix(count.toString()))
                }
            },
            color = ink, fontFamily = Manrope, fontWeight = FontWeight.Bold,
            fontSize = size.fontSize, lineHeight = size.fontSize,
            // `line-height: 1` as CSS lays it out: the pill is the icon and its padding, not
            // Manrope's natural line -- Compose's own box made every count taller than the kit's.
            //
            // ONE LINE WHEREVER IT FITS, and a second where it does not, as CSS would wrap it: a
            // narrow card (the grid on the 320 Fold cover, the Likes column at a large type) cut
            // `9 dates attended` at its end, which no height check can see (the 185/186 audit,
            // 26 Oct 2026).
            // And never broken inside a word: where `attended` alone is wider than the room beside
            // the icon (200 % type on a 320 or 360 phone), the type shrinks just enough.
            modifier = Modifier.fitWords(longestWord).cssLineBox(size.fontSize),
        )
    }
}

// ── the show-up RECORD: the last five counted dates as dots (SHOWUP-212, R9) ──────────────────────

/** The other person's last counted dates: how many were confirmed and how many counted (at most five, the server's cap). */
data class ShowUpRecord(val confirmed: Int, val counted: Int)

/**
 * What the pill draws. [isNew]: no counted date yet. Otherwise [total] dots (the reference's `min(5, of)`), the first
 * [filled] of them solid, never more than the total.
 */
data class ShowUpPill(val isNew: Boolean, val total: Int, val filled: Int)

/** The reference's `ShowUpCount({count, of})` as a rule: `New` before the first counted date, else `min(5, counted)` dots. */
fun showUpPill(r: ShowUpRecord): ShowUpPill {
    // New is "no counted date", and nothing else: a `confirmed` with no `counted` behind it is not a fact to draw.
    if (r.counted <= 0) return ShowUpPill(isNew = true, total = 0, filled = 0)
    val total = minOf(5, r.counted)
    return ShowUpPill(isNew = false, total = total, filled = minOf(maxOf(r.confirmed, 0), total))
}

/** What a screen reader says: `{filled} of {total} dates confirmed`, `New` before the first counted date. */
fun showUpPillDescription(p: ShowUpPill): String =
    if (p.isNew) ShowUpCountCopy.NEW else ShowUpCountCopy.CONFIRMED_OF.format(p.filled, p.total)

/** The record pill's words, in one place so localisation finds them: the visible `New` and the spoken sentence. */
object ShowUpCountCopy {
    const val NEW = "New"
    const val CONFIRMED_OF = "%d of %d dates confirmed"
}

/** The least the record pill's type shrinks to: 60 %, as [fitWords] and the count above. */
const val SHOW_UP_RECORD_MIN_SCALE = 0.6f

/**
 * How far the record pill's type (and its glyphs) shrinks so the pill fits [room] px: 1 when it already fits or the room is
 * unbounded, else just enough, never under [floor]. [fixed] is what does not scale -- the padding, the dots, the gaps -- and
 * [scalable] the text and glyphs at full size, so the scaled pill is `fixed + scale * scalable` wide. The same rule as the
 * count's `fitWords` (one line, never cut, shrink just enough), with the dots and padding held at the reference's sizes.
 */
fun showUpRecordScale(room: Int?, fixed: Int, scalable: Int, floor: Float = SHOW_UP_RECORD_MIN_SCALE): Float {
    if (room == null || scalable <= 0 || fixed + scalable <= room) return 1f
    return ((room - fixed).toFloat() / scalable).coerceIn(floor, 1f)
}

/**
 * The reference's `ShowUpCount` of 8 Dec 2026: `●●●●○ 4/5 ⓘ`, or `New ⓘ`. A NEW composable beside the count one, which
 * Search keeps as built (Esma: the record is on the Date screen and its profile only until Search 01 ships). iOS's twin is
 * `ShowUpRecordCount(record:size:)` (its `ShowUpCount` is generic over a photo glass, so the record is its own view).
 *
 * Soft variant only. The pill is drawn exactly as the reference and is NOT a button: the ⓘ opens `ShowUpInfoSheet`, which
 * is Search 01's and not built, so there is no role and no tap until it exists.
 * Padding `7 11 7 12` at sm (the 12), `4 8 4 9` at xs (the 11); the dot is 7 (xs 6) with a gap of 3, filled at full
 * ink, the rest at .25; the number at 800; the info glyph is fs + 2 at stroke 2.1, .7 opacity and 1 to its left.
 * Line-height 1 and no wrap, as the kit: it grows with the type, and where that leaves it wider than the room it is
 * offered (200 % type in About's column on a 320 phone) the type and glyphs shrink just enough, never under 60 %
 * ([showUpRecordScale]); the dots and padding stay at the reference's sizes.
 */
@Composable
fun ShowUpCount(record: ShowUpRecord, size: ShowUpCountSize, modifier: Modifier = Modifier) {
    val pill = showUpPill(record)
    val ink = if (pill.isNew) Purple else SuccessFg
    val fill = if (pill.isNew) NewFill else CountFill
    val xs = size == ShowUpCountSize.Xs
    val density = LocalDensity.current
    val dot = if (xs) 6.dp else 7.dp
    val shape = RoundedCornerShape(percent = 50)
    val measurer = rememberTextMeasurer()
    // One node for a screen reader, on the outer box the caller's tag sits on: the sentence, not dots, an icon and two runs of text.
    BoxWithConstraints(modifier.clearAndSetSemantics { contentDescription = showUpPillDescription(pill) }) {
        val start = if (xs) 9.dp else 12.dp
        val end = if (xs) 8.dp else 11.dp
        // What scales: the number's text and the glyphs, measured at full size. What does not: padding, dots, the two 6 gaps, the 1.
        val full = size.fontSize
        val scale = remember(pill, size, density, constraints.maxWidth) {
            val measureStyle = TextStyle(fontFamily = Manrope, fontWeight = FontWeight.ExtraBold, fontSize = full)
            val label = if (pill.isNew) ShowUpCountCopy.NEW else "${pill.filled}/${pill.total}"
            // Rounded UP, so the squeezed pill can never come out a pixel wider than the room it was fitted to.
            val textPx = measurer.measure(label, measureStyle, maxLines = 1, softWrap = false).size.width
            val glyphPx = with(density) { (full.value + 2).sp.toPx() + if (pill.isNew) (full.value + 1).sp.toPx() else 0f }
            val dotsPx = with(density) { if (pill.isNew) 0f else (pill.total * dot.toPx() + (pill.total - 1).coerceAtLeast(0) * 3.dp.toPx()) }
            val fixedPx = with(density) { (start + end).toPx() + 12.dp.toPx() + 1.dp.toPx() } + dotsPx
            val room = if (constraints.hasBoundedWidth) constraints.maxWidth else null
            showUpRecordScale(room, ceil(fixedPx).toInt(), ceil(textPx + glyphPx).toInt())
        }
        val fs = size.fontSize * scale
        val iconSize = with(density) { (fs.value + 1).sp.toDp() }
        val infoSize = with(density) { (fs.value + 2).sp.toDp() }
        Row(
            Modifier
                .clip(shape)
                .background(fill, shape)
                .padding(start = start, end = end, top = size.vertical, bottom = size.vertical),
            horizontalArrangement = Arrangement.spacedBy(6.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            val text = TextStyle(color = ink, fontFamily = Manrope, fontWeight = FontWeight.Bold, fontSize = fs, lineHeight = fs)
            if (pill.isNew) {
                Icon(BrandIcon.Sparkles, iconSize, tint = ink, strokeWidth = 2.2f)
                Text(ShowUpCountCopy.NEW, Modifier.cssLineBox(fs), style = text, maxLines = 1, softWrap = false)
            } else {
                Row(horizontalArrangement = Arrangement.spacedBy(3.dp)) {
                    repeat(pill.total) { i ->
                        Box(Modifier.size(dot).background(ink.copy(alpha = if (i < pill.filled) 1f else 0.25f), CircleShape))
                    }
                }
                Text(
                    buildAnnotatedString {
                        withStyle(SpanStyle(fontWeight = FontWeight.ExtraBold)) { append(pill.filled.toString()) }
                        append("/${pill.total}")
                    },
                    Modifier.cssLineBox(fs), style = text, maxLines = 1, softWrap = false,
                )
            }
            Box(Modifier.padding(start = 1.dp).alpha(0.7f)) { Icon(BrandIcon.Info, infoSize, tint = ink, strokeWidth = 2.1f) }
        }
    }
}
