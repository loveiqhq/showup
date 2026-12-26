/*
 * DetailsFitTest.kt
 * ShowUp · Location, Embrace 2 and the seven detail steps, measured on every phone
 * (SHOWUP-165 to SHOWUP-173)
 *
 * The general sweep (ScreenFitTest) proves nothing is clipped or squeezed. This proves the
 * specific promises the nine tickets make about geometry, each of which has failed on some screen
 * in this project before:
 *
 *   · the CTA is ALWAYS fully on screen -- every device, every state, three type sizes
 *   · on the location ask the CTA sits at the SAME Y in A, B and C
 *   · on the detail steps the header, the bar, the headline, the band and the footer do not move
 *     between a screen's states -- the toast is an overlay and the tick is inside the field
 *   · which lists fit and which scroll at the tickets' own frames, row for row, and that rows are
 *     the same height on every device
 *   · the sacrifice order on the location ask, applied only where it is needed
 *
 * THE TICKETS' FRAMES ARE THE DEVICES' CONTENT COLUMNS. The detail tickets reason about 375 x 667
 * with the SE's real 20 status bar and no home indicator -- Profile 15: "the column needs ~590 of
 * the ~647 below the SE's 20 status bar" -- so the SE is checked at 647, and 390 x 844 and 430 x 932
 * at their devices' safe heights, 763 and 839. Those are DEVICES' own `safeHeight`s, not numbers
 * picked to pass.
 */
package com.showup.fit

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.requiredSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.SemanticsNode
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.runComposeUiTest
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import com.showup.profile.BRIDGE_CTA_TAG
import com.showup.profile.DETAILS_BAND_TAG
import com.showup.profile.DETAILS_CTA_TAG
import com.showup.profile.DETAILS_HEADLINE_TAG
import com.showup.profile.DETAILS_REGION_TAG
import com.showup.profile.DetailDraft
import com.showup.profile.DetailStep
import com.showup.profile.DetailToast
import com.showup.profile.DetailsUiState
import com.showup.profile.LOCATION_BOTTOM_TAG
import com.showup.profile.LOCATION_SCROLL_TAG
import com.showup.profile.LOCATION_CONTENT_TAG
import com.showup.profile.LOCATION_FOOTER_TAG
import com.showup.profile.LOCATION_RADAR_TAG
import com.showup.profile.locationRowTag
import com.showup.profile.LocationState
import com.showup.profile.ProfileChoiceScreen
import com.showup.profile.ProfileDatingLanguageScreen
import com.showup.profile.ProfileEmbraceDetailsScreen
import com.showup.profile.ProfileHeightScreen
import com.showup.profile.ProfileLocationScreen
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import kotlin.math.abs
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], qualifiers = "w600dp-h1200dp-xhdpi")
class DetailsFitTest {

    private data class Rect(val top: Float, val bottom: Float) {
        val height: Float get() = bottom - top
    }

    private data class Shot(
        val frame: Float,
        val tags: Map<String, Rect>,
        /** Every answer row -- the nodes that carry a collection position. */
        val rows: List<Rect>,
        /** The lowest edge anything is laid out to. */
        val lowest: Float,
        /** The lowest edge laid out INSIDE the answer region -- below its bottom means it scrolls. */
        val regionContentBottom: Float = 0f,
        /** How far the location column can actually travel, in dp. */
        val locationScroll: Float? = null,
    ) {
        fun tag(t: String): Rect = tags[t] ?: error("no node tagged $t")

        /** Rows lying wholly inside the answer region's viewport, with half a point of slack. */
        fun visibleRows(): Int {
            val region = tag(DETAILS_REGION_TAG)
            return rows.count { it.top >= region.top - 0.5f && it.bottom <= region.bottom + 0.5f }
        }
    }

    @OptIn(ExperimentalTestApi::class)
    private fun shoot(width: Int, height: Int, fontScale: Float = 1f, content: @Composable () -> Unit): Shot {
        var shot: Shot? = null
        runComposeUiTest {
            var density = 1f
            setContent {
                density = LocalDensity.current.density
                val cfg = android.content.res.Configuration(LocalConfiguration.current).apply {
                    screenWidthDp = width
                    screenHeightDp = height
                    this.fontScale = fontScale
                }
                CompositionLocalProvider(
                    LocalConfiguration provides cfg,
                    LocalDensity provides Density(LocalDensity.current.density, fontScale),
                ) {
                    Box(Modifier.testTag(FIT_ROOT).requiredSize(width.dp, height.dp)) { content() }
                }
            }
            waitForIdle()
            val root = onNodeWithTag(FIT_ROOT, useUnmergedTree = true).fetchSemanticsNode()
            val origin = root.positionInRoot.y
            val tags = mutableMapOf<String, Rect>()
            val rows = mutableListOf<Rect>()
            var lowest = 0f
            var inner = 0f
            var locationScroll: Float? = null
            // INSIDE A SCROLL, BELOW THE FOLD IS NOT AN OVERFLOW. A row scrolled out of the answer
            // region still reports where it would be; counting it as "laid out past the frame"
            // flagged every list that scrolls by design. The region's own box is still counted.
            fun walk(n: SemanticsNode, scrolled: Boolean) {
                val top = (n.positionInRoot.y - origin) / density
                val r = Rect(top, top + n.size.height / density)
                if (n.size.height > 0 && !scrolled) lowest = maxOf(lowest, r.bottom)
                if (n.size.height > 0 && scrolled) inner = maxOf(inner, r.bottom)
                val tag = n.config.getOrNull(SemanticsProperties.TestTag)
                // PLACED NODES ONLY. Location picks its fit level by composing a candidate per
                // level and placing just the one that fits; the others stay composed, unplaced, at
                // the origin. Recording those let a discarded candidate's tag overwrite the drawn
                // one, and the first test to tag something inside the rows read nonsense.
                tag?.let { if (n.layoutInfo.isPlaced) tags[it] = r }
                if (tag == LOCATION_SCROLL_TAG && n.layoutInfo.isPlaced) {
                    val range = n.config.getOrNull(SemanticsProperties.VerticalScrollAxisRange)
                    locationScroll = range?.let { it.maxValue() / density }
                }
                if (n.config.getOrNull(SemanticsProperties.CollectionItemInfo) != null) rows += r
                val inside = scrolled || tag == DETAILS_REGION_TAG || tag == LOCATION_SCROLL_TAG
                n.children.forEach { walk(it, inside) }
            }
            walk(root, false)
            shot = Shot(height.toFloat(), tags, rows.sortedBy { it.top }, lowest, inner, locationScroll)
        }
        return shot!!
    }

    private val SCALES = listOf(1f, 1.3f, 2f)

    // ── the screens, in every state the tickets name ────────────────────────────

    private fun detailStates(step: DetailStep): List<Pair<String, DetailsUiState>> = when (step) {
        DetailStep.Height -> listOf(
            "A" to DetailsUiState(),
            "B" to DetailsUiState(draft = DetailDraft(heightText = "175")),
            "C" to DetailsUiState(toast = DetailToast.Refusal, toastTick = 1),
        )
        DetailStep.DatingLanguage -> listOf(
            "A" to DetailsUiState(),
            "B" to DetailsUiState(draft = DetailDraft(languages = setOf("german", "english", "spanish"))),
        )
        else -> buildList {
            add("A" to DetailsUiState())
            add("B" to DetailsUiState(draft = DetailDraft().withSelection(step, step.options[2].value)))
            if (step.mandatory) add("C" to DetailsUiState(toast = DetailToast.Refusal, toastTick = 1))
        }
    }

    @Composable
    private fun DetailScreen(step: DetailStep, state: DetailsUiState) = when (step) {
        DetailStep.Height -> ProfileHeightScreen(state, autoFocus = false)
        DetailStep.DatingLanguage -> ProfileDatingLanguageScreen(state)
        else -> ProfileChoiceScreen(step, state)
    }

    // ── 1 · the CTA and the band are always on screen ──────────────────────────

    @Test
    fun `every detail step keeps the band and Continue fully on screen, on every phone and type size`() {
        val failures = mutableListOf<String>()
        for (step in DetailStep.entries) for ((label, state) in detailStates(step)) {
            for (d in DEVICES) for (scale in SCALES) {
                val s = shoot(d.width, d.safeHeight, scale) { DetailScreen(step, state) }
                val cta = s.tag(DETAILS_CTA_TAG)
                val band = s.tag(DETAILS_BAND_TAG)
                if (cta.bottom > s.frame + 0.5f) failures += "$step/$label $d @$scale  CTA ends ${cta.bottom} > ${s.frame}"
                if (band.bottom > cta.top) failures += "$step/$label $d @$scale  band overlaps the CTA"
                if (s.lowest > s.frame + 0.5f) failures += "$step/$label $d @$scale  overflows to ${s.lowest}"
            }
        }
        println(if (failures.isEmpty()) "OK   details: band and CTA on screen everywhere" else failures.joinToString("\n"))
        assertTrue(failures.joinToString("\n"), failures.isEmpty())
    }

    // ── 2 · nothing moves between a step's states ───────────────────────────────

    @Test
    fun `nothing above or below the answer region moves between a step's states`() {
        val failures = mutableListOf<String>()
        for (step in DetailStep.entries) for (d in DEVICES) {
            val shots = detailStates(step).map { (label, state) ->
                label to shoot(d.width, d.safeHeight) { DetailScreen(step, state) }
            }
            val (firstLabel, first) = shots.first()
            for ((label, s) in shots.drop(1)) {
                for (t in listOf(DETAILS_HEADLINE_TAG, DETAILS_BAND_TAG, DETAILS_CTA_TAG, DETAILS_REGION_TAG)) {
                    val a = first.tag(t).top
                    val b = s.tag(t).top
                    if (kotlin.math.abs(a - b) > 0.5f) failures += "$step $d  $t moved $firstLabel=$a -> $label=$b"
                }
            }
        }
        println(if (failures.isEmpty()) "OK   details: no Y moves between states" else failures.joinToString("\n"))
        assertTrue(failures.joinToString("\n"), failures.isEmpty())
    }

    // ── 3 · which lists fit and which scroll, at the tickets' frames ────────────

    private val SE = 375 to 647
    private val MID = 390 to 763
    private val MAX = 430 to 839

    private fun rowsAt(frame: Pair<Int, Int>, step: DetailStep): Pair<Int, Int> {
        val s = shoot(frame.first, frame.second) { DetailScreen(step, DetailsUiState()) }
        return s.visibleRows() to s.rows.size
    }

    @Test
    fun `gender's four rows fit everywhere, even the iPhone SE`() {
        listOf(SE, MID, MAX).forEach { f ->
            val (visible, total) = rowsAt(f, DetailStep.Gender)
            println("DIAG gender @${f.first}x${f.second}: $visible/$total rows visible")
            assertEquals("gender @$f", 4, total)
            assertEquals("gender @$f", 4, visible)
        }
    }

    @Test
    fun `orientation scrolls at 375 x 667 and shows all six at 390 and 430`() {
        val (se, _) = rowsAt(SE, DetailStep.Orientation)
        println("DIAG orientation @SE: $se/6 visible")
        assertTrue("orientation must scroll at the SE: $se/6", se < 6)
        listOf(MID, MAX).forEach { f -> assertEquals("orientation @$f", 6, rowsAt(f, DetailStep.Orientation).first) }
    }

    @Test
    fun `dating language scrolls at 375 x 667 and shows all eight at 390 and 430`() {
        val (se, _) = rowsAt(SE, DetailStep.DatingLanguage)
        println("DIAG dating language @SE: $se/8 visible")
        assertTrue("dating language must scroll at the SE: $se/8", se < 8)
        listOf(MID, MAX).forEach { f -> assertEquals("dating language @$f", 8, rowsAt(f, DetailStep.DatingLanguage).first) }
    }

    @Test
    fun `education shows all four at 390 and 430`() {
        listOf(MID, MAX).forEach { f -> assertEquals("education @$f", 4, rowsAt(f, DetailStep.Education).first) }
        println("DIAG education @SE: ${rowsAt(SE, DetailStep.Education).first}/4 fully visible")
    }

    @Test
    fun `religion's nine rows scroll on every frame`() {
        listOf(SE, MID, MAX).forEach { f ->
            val (visible, total) = rowsAt(f, DetailStep.Religion)
            println("DIAG religion @${f.first}x${f.second}: $visible/$total visible")
            assertEquals(9, total)
            assertTrue("religion must scroll @$f: $visible/9", visible < 9)
        }
    }

    @Test
    fun `politics scrolls at 375 and 390 and fits at 430`() {
        listOf(SE, MID).forEach { f ->
            val (visible, _) = rowsAt(f, DetailStep.Politics)
            println("DIAG politics @${f.first}x${f.second}: $visible/8 visible")
            assertTrue("politics must scroll @$f: $visible/8", visible < 8)
        }
        assertEquals("politics fits at 430", 8, rowsAt(MAX, DetailStep.Politics).first)
    }

    @Test
    fun `rows are the same height on every device -- never shortened to fit`() {
        val failures = mutableListOf<String>()
        listOf(DetailStep.Orientation, DetailStep.Religion, DetailStep.DatingLanguage).forEach { step ->
            val heights = DEVICES.map { d ->
                shoot(d.width, d.safeHeight) { DetailScreen(step, DetailsUiState()) }.rows.map { it.height }.distinct()
            }.flatten().map { kotlin.math.round(it * 10) / 10 }.distinct()
            println("DIAG $step row heights: $heights")
            if (heights.size != 1) failures += "$step rows vary: $heights"
        }
        assertTrue(failures.joinToString("\n"), failures.isEmpty())
    }

    // ── 4 · height with the keypad up ──────────────────────────────────────────

    @Test
    fun `height keeps the band and Continue above the keypad`() {
        // The iOS number pad on the SE leaves 431 of the 667 (the ticket's own estimate); a numeric
        // Gboard leaves less on a small Android. Both are checked, and the region is reported.
        val cases = listOf(
            "SE + iOS number pad" to (375 to 431),
            "390 + iOS number pad" to (390 to 844 - 47 - 250),
            "small Android + numeric Gboard" to (360 to 640 - 48 - 260),
            "Fold cover + numeric Gboard" to (320 to 686 - 48 - 260),
        )
        val failures = mutableListOf<String>()
        cases.forEach { (name, f) ->
            val s = shoot(f.first, f.second) { ProfileHeightScreen(DetailsUiState(), autoFocus = false) }
            val cta = s.tag(DETAILS_CTA_TAG)
            val region = s.tag(DETAILS_REGION_TAG)
            // "The answer region must not scroll internally" (SHOWUP-167, 375 x 667). ASSERTED for
            // the ticket's own phone since 19 October 2026: it overflowed by 4 until the note's gap
            // went from 10 to 6 (the note is one line, so shortening the copy could not help). The
            // small Androids are reported only: their region is at its 80 floor and the top part
            // scrolls as one, by design.
            val overflow = s.regionContentBottom - region.bottom
            println(
                "DIAG height $name: frame ${f.second}, answer region ${region.height}, " +
                    "content overflows the region by ${maxOf(overflow, 0f)}, CTA bottom ${cta.bottom}",
            )
            if (name.startsWith("SE") && overflow > 0.5f) {
                failures += "$name: the note overflows the answer region by $overflow"
            }
            if (cta.bottom > s.frame + 0.5f) failures += "$name: CTA below the keypad (${cta.bottom} > ${s.frame})"
            // The field must have somewhere to be: its 10 inset and its 64 box. Where the top part
            // cannot give it that at rest, it scrolls, and the focused field is brought into view.
            if (region.height < 74f) failures += "$name: answer region ${region.height} cannot hold the field"
        }
        assertTrue(failures.joinToString("\n"), failures.isEmpty())
    }

    // ── 5 · the location ask ────────────────────────────────────────────────────

    /**
     * THE SAME Y, AND WHAT THAT CAN MEAN AT 2.0x TYPE.
     *
     * The footer is bottom-anchored, so the bottom button's BOTTOM edge is identical in A, B and C
     * on every phone at every size -- asserted. Its TOP is identical too at 1.0x and 1.3x --
     * asserted. At 2.0x, B and C's `Not now — ask me when I search` wraps to two lines on the large
     * phones while A's `Allow location access` still fits on one, so that button is taller and its
     * top sits higher; the CTA has not moved, its label has grown. Reported, not hidden.
     */
    @Test
    fun `location's bottom CTA sits at the same Y in A, B and C, on screen, everywhere`() {
        val failures = mutableListOf<String>()
        for (d in DEVICES) for (scale in SCALES) {
            val boxes = LocationState.entries.map { state ->
                val s = shoot(d.width, d.safeHeight, scale) { ProfileLocationScreen(state) }
                val cta = s.tag(LOCATION_BOTTOM_TAG)
                if (cta.bottom > s.frame + 0.5f) failures += "$state $d @$scale  CTA ends ${cta.bottom}"
                cta
            }
            val bottoms = boxes.map { it.bottom }
            val tops = boxes.map { it.top }
            if (bottoms.max() - bottoms.min() > 0.5f) failures += "$d @$scale  CTA bottom differs: $bottoms"
            if (scale < 2f && tops.max() - tops.min() > 0.5f) failures += "$d @$scale  CTA Y differs: $tops"
            if (scale == 2f && tops.max() - tops.min() > 0.5f) println("DIAG location $d @2.0 label wraps: tops $tops")
        }
        println(if (failures.isEmpty()) "OK   location: CTA same Y and on screen everywhere" else failures.joinToString("\n"))
        assertTrue(failures.joinToString("\n"), failures.isEmpty())
    }

    /**
     * Esma, 23 December 2026 (replacing her 20 December frame-C centring): the title starts level with the pip. The
     * 40 pip sits at the row's top; a text block shorter than it (a one-line row) is centred on it, a taller one (title
     * plus sub-line, or a two-line title) starts on the pip's top line. A row is the taller of the pip and the text.
     * Held on every phone at every type size, with one common gap between rows (which the order of sacrifice may
     * tighten, but never unevenly).
     */
    @Test
    fun `location's titles start level with their pips, and the rows are evenly spaced`() {
        val failures = mutableListOf<String>()
        for (d in DEVICES) for (scale in SCALES) {
            val s = shoot(d.width, d.safeHeight, scale) { ProfileLocationScreen(LocationState.Ask) }
            val pips = (0..3).map { s.tag(locationRowTag(it, "pip")) }
            val titles = (0..3).map { s.tag(locationRowTag(it, "title")) }
            val subs = (0..3).map { s.tags[locationRowTag(it, "sub")] }
            val texts = (0..3).map { i -> subs[i]?.let { sub -> Box(titles[i].top, sub.bottom) } ?: Box(titles[i].top, titles[i].bottom) }
            for (i in 0..3) {
                val pipHeight = pips[i].bottom - pips[i].top
                val textHeight = texts[i].bottom - texts[i].top
                val expectedTop = pips[i].top + maxOf(0f, (pipHeight - textHeight) / 2)
                val off = abs(texts[i].top - expectedTop)
                if (off > 0.5f) failures += "$d @$scale  row ${i + 1}: text starts $off off the pip's line (pip ${pips[i].top}, text ${texts[i].top})"
                if (pips[i].top - minOf(pips[i].top, texts[i].top) > 0.5f) failures += "$d @$scale  row ${i + 1}: pip is below the row's top"
            }
            // The row is the taller of the pip and the text: its edges are the outer ones of the two.
            val tops = (0..3).map { minOf(pips[it].top, texts[it].top) }
            val bottoms = (0..3).map { maxOf(pips[it].bottom, texts[it].bottom) }
            val gaps = (0..2).map { tops[it + 1] - bottoms[it] }
            if (gaps.max() - gaps.min() > 0.5f) failures += "$d @$scale  gaps between rows differ: $gaps"
            // Row 2 and row 4 carry a sub-line: their text block, not the pip, sets the height when it is taller.
            for (i in listOf(1, 3)) {
                if (texts[i].bottom - texts[i].top > 40f && bottoms[i] - tops[i] < texts[i].bottom - texts[i].top - 0.5f) {
                    failures += "$d @$scale  row ${i + 1} is shorter than its text"
                }
            }
        }
        println(if (failures.isEmpty()) "OK   location: titles level with their pips, rows evenly spaced" else failures.joinToString("\n"))
        assertTrue(failures.joinToString("\n"), failures.isEmpty())
    }

    private class Box(val top: Float, val bottom: Float)

    /**
     * SHOWUP-216, addendum 1 (A6): the fourth row -- `Tap I'm here at the meeting point` -- must still fit 375 x 667
     * WITHOUT scrolling at default type, so the radar shrinks (the ticket's order of sacrifice), never the type and
     * never the CTA's margin. At the default size nothing scrolls; at every size the CTA band stays in frame and the
     * content scrolls above it rather than overlap.
     */
    @Test
    fun `location's fourth row fits above the CTA on every phone, the radar giving way and nothing else`() {
        val failures = mutableListOf<String>()
        for (d in DEVICES) for (scale in SCALES) {
            val s = shoot(d.width, d.safeHeight, scale) { ProfileLocationScreen(LocationState.Ask) }
            val content = s.tag(LOCATION_CONTENT_TAG)
            val footer = s.tag(LOCATION_FOOTER_TAG)
            val row4 = s.tag(locationRowTag(3, "sub"))
            val scroll = s.tag(LOCATION_SCROLL_TAG)
            val cta = s.tag(LOCATION_BOTTOM_TAG)
            // Check the last scroll position. A visible button can still touch the privacy
            // note if a weighted spacer reports zero height to the scroll container.
            val travel = checkNotNull(s.locationScroll) { "$d @$scale  no location scroll range" }
            val endGap = footer.top - (content.bottom - travel)
            if (endGap < com.showup.designsystem.Spacing.xl.value - 0.5f) {
                failures += "$d @$scale  only $endGap dp above the button at the end of the scroll"
            }
            // Every size: the CTA band is wholly in the frame, and the scroll region ends above the band, so large
            // type scrolls the content under a reachable CTA and never overlaps it.
            if (cta.bottom > s.frame + 0.5f) failures += "$d @$scale  CTA ends ${cta.bottom} > ${s.frame}"
            if (cta.top < 0f) failures += "$d @$scale  CTA starts above the frame (${cta.top})"
            if (scroll.bottom > footer.top + 0.5f) failures += "$d @$scale  scroll region ends ${scroll.bottom}, the band starts ${footer.top}"
            if (s.lowest > s.frame + 0.5f) failures += "$d @$scale  overflows to ${s.lowest}"
            // Default type: it fits, nothing scrolls.
            if (scale == 1f) {
                if (travel > 0.5f) failures += "$d @$scale  location scrolls by $travel dp"
                if (row4.bottom > s.frame + 0.5f) failures += "$d @$scale  row 4 ends ${row4.bottom} > ${s.frame}"
                if (content.bottom > footer.top + 0.5f) failures += "$d @$scale  content ends ${content.bottom}, the CTA band starts ${footer.top}: it scrolls"
            }
        }
        println(if (failures.isEmpty()) "OK   location: four rows fit everywhere" else failures.joinToString("\n"))
        assertTrue(failures.joinToString("\n"), failures.isEmpty())
        // The smallest phone is where it is tight: the radar gave way, and by how much is reported.
        val se = shoot(SE.first, SE.second) { ProfileLocationScreen(LocationState.Ask) }
        println("DIAG location 375x667 radar ${se.tags[LOCATION_RADAR_TAG]?.height ?: 0f}")
    }

    /** Controller ruling: radar first (160 -> 0), then the gaps 14 -> 10 -> 6 with the note 22 -> 14; same as iOS. */
    @Test
    fun `location ladder gives the radar up entirely before any gap shrinks`() {
        val l = com.showup.profile.LocationFit.entries
        assertEquals(listOf(160f, 120f, 88f, 56f, 0f, 0f, 0f), l.map { it.radar.value })
        assertEquals(listOf(14f, 14f, 14f, 14f, 14f, 10f, 6f), l.map { it.rowGap.value })
        assertEquals(listOf(22f, 22f, 22f, 22f, 22f, 22f, 14f), l.map { it.noteGap.value })
    }

    @Test
    fun `location keeps the full 160 radar where it fits and gives it up only where it does not`() {
        val report = DEVICES.map { d ->
            val s = shoot(d.width, d.safeHeight) { ProfileLocationScreen(LocationState.Ask) }
            "${d.name} ${d.width}x${d.safeHeight}: radar ${s.tags[LOCATION_RADAR_TAG]?.height ?: 0f}"
        }
        report.forEach { println("DIAG location $it") }
        val mid = shoot(MID.first, MID.second) { ProfileLocationScreen(LocationState.Ask) }
        // With the corrected line boxes 390 x 763 fits the full artwork. Measure the real spare
        // height and take away just enough to force the next level, keeping width and type fixed.
        val full = mid.tag(LOCATION_RADAR_TAG).height
        assertEquals("the full radar fits with four rows", 160f, full, 0.5f)
        val spare = mid.tag(LOCATION_FOOTER_TAG).top - mid.tag(LOCATION_CONTENT_TAG).bottom
        val floor = com.showup.designsystem.Spacing.xl.value
        assertTrue("the minimum spacer must still fit", spare >= floor - 0.5f)
        val less = MID.second - kotlin.math.ceil(spare - floor).toInt() - 1
        val compact = shoot(MID.first, less) { ProfileLocationScreen(LocationState.Ask) }
        assertEquals("the first sacrifice is the 120 radar", 120f, compact.tag(LOCATION_RADAR_TAG).height, 0.5f)
        // Row 2's new copy (21 Dec 2026: a 2-line title, a 1-line sub) is shorter than the old pair, so the SE keeps
        // the 56 step of the radar where it used to give it up; what still holds is that it is not the full artwork.
        val seRadar = shoot(SE.first, SE.second) { ProfileLocationScreen(LocationState.Ask) }.tags[LOCATION_RADAR_TAG]?.height ?: 0f
        assertTrue("the SE gives up part of the radar, was $seRadar", seRadar < 160f)
    }

    // ── 6 · Embrace 2 ──────────────────────────────────────────────────────────

    @Test
    fun `embrace 2 shows its CTA on every phone and type size, and reports its spacer`() {
        val failures = mutableListOf<String>()
        for (d in DEVICES) for (scale in SCALES) {
            val s = shoot(d.width, d.safeHeight, scale) { ProfileEmbraceDetailsScreen(firstName = "Leo") }
            if (s.tag(BRIDGE_CTA_TAG).bottom > s.frame + 0.5f) failures += "$d @$scale  CTA off screen"
        }
        listOf(SE, MID, MAX).forEach { f ->
            val s = shoot(f.first, f.second) { ProfileEmbraceDetailsScreen(firstName = "Leo") }
            println("DIAG embrace 2 @${f.first}x${f.second}: CTA top ${s.tag(BRIDGE_CTA_TAG).top}")
        }
        assertTrue(failures.joinToString("\n"), failures.isEmpty())
    }
}
