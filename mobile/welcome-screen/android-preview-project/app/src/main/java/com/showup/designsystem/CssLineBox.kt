/*
 * CssLineBox.kt
 * ShowUp · a text node laid out as CSS lays out a block of text: n lines of `line-height` each
 *
 * ─────────────────────────────────────────────────────────────────────────────
 * WHAT COMPOSE DOES DIFFERENTLY, MEASURED
 * ─────────────────────────────────────────────────────────────────────────────
 *
 * CSS gives every line a box exactly `line-height` tall and centres the font's content area in it:
 * the half-leading (line-height minus ascent-plus-descent, halved) goes above and below, NEGATIVE
 * when the line height is smaller than the font. Glyphs then overflow the box, and nothing cares.
 *
 * Compose (ui-text 1.7, `LineHeightStyleSpan` with the default `Trim.Both`) applies the line height
 * BETWEEN lines only: the first line keeps the font's full ascent and the last its full descent.
 * With `Trim.None` it shrinks them -- and then `TextLayout` adds the difference back as padding so
 * no glyph pokes out. Either way the block is (ascent + descent) - line-height taller than CSS's.
 *
 * For Lora 34 / 1.1 that is 43.5 - 37.4 = 6.1pt on every headline, half of it above the first
 * baseline: `HeadlineProbeTest` measured a two-line intro headline at 81.0 where CSS lays it out
 * at 74.8, and the Check-In intro's list sat 6pt below the spec sheet's. A line height LARGER than
 * the font (body text) goes the other way: the half-leading above the first line and below the
 * last is trimmed away, a point or so shorter than CSS.
 *
 * ─────────────────────────────────────────────────────────────────────────────
 * WHAT THIS DOES
 * ─────────────────────────────────────────────────────────────────────────────
 *
 * Lets the text lay itself out exactly as it does today, then reports the CSS box to its parent:
 * n x line-height tall, with the text moved so its FIRST BASELINE sits where CSS puts it --
 * `line-height / 2 + (ascent - descent) / 2` below the top. Both read off the laid-out text's own
 * baselines, so nothing about any font is assumed. Glyphs may draw outside the reported box, as
 * they do in CSS; the baselines a parent aligns to are moved with the text.
 *
 * Only for text whose line height is set: without one there is no CSS line box to match -- except in
 * the exact mode below, where `normal` is Blink's too.
 *
 * ─────────────────────────────────────────────────────────────────────────────
 * THE EXACT MODE ([verticals] given): BLINK'S ROUNDING, MEASURED (SHOWUP-211 pixel audit, 10 Dec 2026)
 * ─────────────────────────────────────────────────────────────────────────────
 *
 * The default above puts the first baseline at `line-height / 2 + (ascent - descent) / 2`, fractional, from the
 * baselines Compose laid out. Chrome does not: measured on the I'm here reference (Chrome 158, the same Lora and
 * Manrope files the app bundles -- identical advances, identical vertical metrics), Blink rounds the font's ascent and
 * descent to whole CSS px and FLOORS the half-leading, so the first baseline is
 *
 *     floor((line-height - (round(ascent) + round(descent))) / 2) + round(ascent)
 *
 * below the line box's top: Lora 18 / 1.15 at 16 (not 16.9), Lora 26 / 1.15 at 24, Manrope 15 / 1.5 at 16 (not 17),
 * 12.5 / 1.4 at 13, 11.5 / 1.35 at 12, Lora 20 / 1.3 at 20 -- every case on the sheet. And where the line height is
 * TIGHTER than the font (the 1.15 headlines), Compose trims the last line's descent, which the default's "the last
 * line keeps its full descent" does not expect: those headlines sat 2 dp low. With `normal` line height Blink's line
 * box is `round(ascent) + round(descent)` tall, where Compose's is the unrounded sum: half a dp per line, which
 * stacks (Q's ice-breaker card came out 1.5 dp taller).
 *
 * So the exact mode reads the FONT's own ascent and descent ([rememberFontVerticals]) rather than Compose's trimmed
 * lines, and places the text by Blink's rule; the box is `lines x line-height` as before. For the two bundled families
 * those are the font files' own table values ([EM_VERTICALS]), as Blink reads them: a line Compose lays out reports
 * them rounded up to whole device pixels where the platform hints its metrics (Robolectric does: Manrope 13.5's ascent
 * came back 14.5 dp, which rounds to 15, where Blink rounds its 14.39 to 14). It is opt-in, and only the surfaces audited against Chrome pass it (Date 03, I'm here): switched on for
 * every screen it would move every line of text in the app by up to 2 dp, towards the references -- an app-wide
 * question for Esma, as PIXEL-201's gradient was.
 */
package com.showup.designsystem

import androidx.compose.runtime.Composable
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.FirstBaseline
import androidx.compose.ui.layout.LastBaseline
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.isSpecified
import kotlin.math.floor
import kotlin.math.roundToInt

/** A font's own ascent and descent at one text style's size, in px: what Blink rounds its line boxes from. */
@Immutable
data class FontVerticals(val ascentPx: Float, val descentPx: Float)

/**
 * The bundled families' vertical metrics per em, from their font files (hhea and typo agree, USE_TYPO_METRICS set):
 * Lora 1006 / 274 of 1000, Manrope 2132 / 600 of 2000. Font geometry, not a design value: it changes only with the
 * files in `res/font`.
 */
private val EM_VERTICALS: Map<FontFamily, Pair<Float, Float>> = mapOf(Lora to (1.006f to 0.274f), Manrope to (1.066f to 0.300f))

/**
 * [style]'s font's ascent and descent at its size: the font file's own values for the bundled families, otherwise one
 * line laid out with no line height, so nothing is trimmed or added.
 */
@Composable
fun rememberFontVerticals(style: TextStyle): FontVerticals {
    val measurer = rememberTextMeasurer()
    val density = LocalDensity.current
    return remember(style, measurer, density) {
        val em = EM_VERTICALS[style.fontFamily]
        if (em != null) {
            val size = with(density) { style.fontSize.toPx() }
            FontVerticals(em.first * size, em.second * size)
        } else {
            val r = measurer.measure(AnnotatedString("Hg"), style.copy(lineHeight = TextUnit.Unspecified), maxLines = 1)
            FontVerticals(r.firstBaseline - r.getLineTop(0), r.getLineBottom(0) - r.firstBaseline)
        }
    }
}

/** [cssLineBox] in its exact mode for text drawn in [style]: Blink's line box, `normal` line height included. */
@Composable
fun Modifier.blinkLineBox(style: TextStyle): Modifier = cssLineBox(style.lineHeight, rememberFontVerticals(style))

fun Modifier.cssLineBox(lineHeight: TextUnit, verticals: FontVerticals? = null): Modifier = layout { measurable, constraints ->
    val placeable = measurable.measure(constraints.copy(minHeight = 0))
    val first = placeable[FirstBaseline]
    val last = placeable[LastBaseline]
    // Not text, or not laid out as text: report it untouched.
    if (first == androidx.compose.ui.layout.AlignmentLine.Unspecified ||
        last == androidx.compose.ui.layout.AlignmentLine.Unspecified
    ) {
        return@layout layout(placeable.width, placeable.height) { placeable.place(0, 0) }
    }
    if (verticals != null) {
        // The exact mode: Blink's rounding on the font's own metrics, in whole CSS px (dp).
        val ascentDp = (verticals.ascentPx / density).roundToInt()
        val descentDp = (verticals.descentPx / density).roundToInt()
        val lineDp = if (lineHeight.isSpecified) lineHeight.toPx() / density else (ascentDp + descentDp).toFloat()
        val firstPx = (floor((lineDp - (ascentDp + descentDp)) / 2f) + ascentDp) * density
        // Compose's lines are its own line height apart (the font's unrounded height when none is set).
        val spacing = if (lineHeight.isSpecified) lineHeight.toPx() else verticals.ascentPx + verticals.descentPx
        val lines = ((last - first) / spacing).roundToInt() + 1
        val shift = (first - firstPx).roundToInt()
        val height = (lines * lineDp * density).roundToInt().coerceAtLeast(constraints.minHeight)
        return@layout layout(placeable.width, height, mapOf(FirstBaseline to first - shift, LastBaseline to last - shift)) {
            placeable.place(0, -shift)
        }
    }
    val line = lineHeight.toPx()
    // Compose's first line runs from 0 to the font's own ascent; its last from the last baseline to
    // the font's own descent. Every baseline in between is one line height after the previous one.
    val ascent = first.toFloat()
    val descent = (placeable.height - last).toFloat()
    val lines = ((last - first) / line).roundToInt() + 1
    val cssFirst = line / 2f + (ascent - descent) / 2f
    val shift = (ascent - cssFirst).roundToInt()
    val height = (lines * line).roundToInt().coerceAtLeast(constraints.minHeight)
    layout(
        placeable.width,
        height,
        mapOf(FirstBaseline to first - shift, LastBaseline to last - shift),
    ) {
        placeable.place(0, -shift)
    }
}
