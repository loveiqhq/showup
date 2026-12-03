/*
 * ReviewFitTest.kt
 * ShowUp · Review 01, "Rate the date", on every phone at every type size (SHOWUP-203)
 *
 * Modelled on DateFitTest. The matrix is DEVICES + EDGE_DEVICES (every phone, a Display Zoom iPhone, a split-screen half,
 * both Fold cover screens, both unfolded foldables, a tablet), the seven Android font steps, and Android 11, 12, 12L, 13
 * and 15 at the default and the largest type.
 *
 * Nine frames, the ones that change the screen's length included: A (empty), the tallest (Place = No and Time = No open,
 * vibe row 1, charms picked), the tallest typed, answered through to Send, vibe row 3 (no charms), you No, the match No,
 * B (the send failed, EndErrorBox) and A with Why we ask open.
 *
 * NO RULE MAY PASS BY ABSENCE. Every part a frame must show is looked up by its tag and a missing one fails with its name;
 * every part a frame must NOT show is checked absent, so a frame that quietly draws the wrong set fails as loudly.
 */
package com.showup.fit

import androidx.compose.foundation.ScrollState
import com.showup.designsystem.TAB_BAR_TAG
import com.showup.designsystem.Tab
import com.showup.designsystem.tabTag
import com.showup.review.REVIEW_CHARMS_TAG
import com.showup.review.REVIEW_ERROR_TAG
import com.showup.review.REVIEW_HERO_TAG
import com.showup.review.REVIEW_HINT_TAG
import com.showup.review.REVIEW_NEXT_TAG
import com.showup.review.REVIEW_PLACE_INPUT_TAG
import com.showup.review.REVIEW_SEGMENT_PARTNER_TAG
import com.showup.review.REVIEW_SEGMENT_PLACE_TAG
import com.showup.review.REVIEW_SEGMENT_SELF_TAG
import com.showup.review.REVIEW_SEGMENT_TIME_TAG
import com.showup.review.REVIEW_SEND_TAG
import com.showup.review.REVIEW_TABBAR_TAG
import com.showup.review.REVIEW_TIME_INPUT_TAG
import com.showup.review.REVIEW_VIBE_TAG
import com.showup.review.REVIEW_WHY_TAG
import com.showup.review.ReviewCopy
import com.showup.review.ReviewSamples
import com.showup.review.ReviewUi
import com.showup.review.reviewCharmTag
import com.showup.review.reviewVibeTileTag
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import kotlin.math.roundToInt

/** What a frame must show, spelled out so that the rules compare against facts and not against the screen's own logic. */
private class ReviewFrame(
    val label: String,
    val ui: ReviewUi,
    /** Place, time, vibe and charms are asked at all (neither person answered No). */
    val rest: Boolean,
    val charms: Boolean,
    val hint: Boolean,
    val error: Boolean,
    val placeInput: Boolean = false,
    val timeInput: Boolean = false,
    val whyOpen: Boolean = false,
)

@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
// w1000: the unfolded Fold 7 row is 984 wide; the frame is sized per device either way.
@Config(sdk = [34], qualifiers = "w1000dp-h1200dp-xhdpi")
class ReviewFitTest {
    private val scales = listOf(0.85f, 1f, 1.15f, 1.3f, 1.5f, 1.8f, 2f)
    private val phones = DEVICES + EDGE_DEVICES

    private val frames = listOf(
        // The empty-slot hero default is frame A's own: no payload is passed, so the screen draws this ticket's hero.
        ReviewFrame("A empty, default hero", ReviewSamples.EMPTY, rest = true, charms = false, hint = true, error = false),
        ReviewFrame("A tallest", ReviewSamples.TALLEST, rest = true, charms = true, hint = true, error = false, placeInput = true, timeInput = true),
        ReviewFrame("A tallest typed", ReviewSamples.TALLEST_TYPED, rest = true, charms = true, hint = false, error = false, placeInput = true, timeInput = true),
        ReviewFrame("A answered to Send", ReviewSamples.ANSWERED, rest = true, charms = true, hint = false, error = false),
        ReviewFrame("vibe 3, no charms", ReviewSamples.VIBE_THREE, rest = true, charms = false, hint = false, error = false),
        ReviewFrame("you No", ReviewSamples.SELF_NO, rest = false, charms = false, hint = false, error = false),
        ReviewFrame("match No", ReviewSamples.PARTNER_NO, rest = false, charms = false, hint = false, error = false),
        ReviewFrame("B send failed", ReviewSamples.FAILED, rest = true, charms = true, hint = false, error = true),
        ReviewFrame("A why open", ReviewSamples.EMPTY, rest = true, charms = false, hint = true, error = false, whyOpen = true),
    )

    /** One entry per (frame x device x scale) rendered, so the count is the run's and not an estimate. */
    private val exercised = mutableListOf<String>()

    /** Rule evaluations that ran to their end, and `need()` lookups made: counted inside the rules, not in `render`, so the count check is not circular. */
    private var ruleRuns = 0
    private var needCalls = 0

    private fun rules(fr: ReviewFrame, scroll: ScrollState, scale: Float, settings: IntArray): (FitFrame) -> List<Violation> = { f ->
        val found = mutableListOf<Violation>()
        fun fail(element: String, problem: String, detail: String) {
            found += Violation(f.device, f.screen, element, problem, detail)
        }
        val w = f.device.width.toFloat()
        fun need(tag: String, name: String): FitRect? = f.tagged(tag).also { needCalls++ } ?: run { fail(name, "MISSING", "no node carries $tag"); null }
        fun absent(tag: String, name: String) {
            if (f.tagged(tag) != null) fail(name, "DRAWN WHEN NOT SHOWN", "$tag must be removed from the column in frame '${fr.label}'")
        }
        fun gutters(name: String, r: FitRect) {
            if (r.left < 16f - SLACK || r.right > w - 16f + SLACK) fail(name, "OUTSIDE THE 16 GUTTERS", "%.1f..%.1f of %.0f".format(r.left, r.right, w))
        }
        fun contains(a: FitRect, b: FitRect) = a.left <= b.left + SLACK && a.right >= b.right - SLACK && a.top <= b.top + SLACK && a.bottom >= b.bottom - SLACK
        fun touch(name: String, r: FitRect) {
            if (r.width < TAP - SLACK || r.height < TAP - SLACK) fail(name, "TAP AREA UNDER 44DP", "%.1f x %.1fdp".format(r.width, r.height))
        }

        // 1. The parts that are always there, and the parts that must not be.
        val hero = need(REVIEW_HERO_TAG, "the hero")
        if (hero != null && hero.height < 150f) fail("the hero", "COLLAPSED", "%.1fdp tall, the default hero is the badge, the headline and the sub".format(hero.height))
        val why = need(REVIEW_WHY_TAG, "Why we ask")
        val self = need(REVIEW_SEGMENT_SELF_TAG, "the self segment")
        val partner = need(REVIEW_SEGMENT_PARTNER_TAG, "the partner segment")
        val place = if (fr.rest) need(REVIEW_SEGMENT_PLACE_TAG, "the place segment") else null.also { absent(REVIEW_SEGMENT_PLACE_TAG, "the place segment") }
        val time = if (fr.rest) need(REVIEW_SEGMENT_TIME_TAG, "the time segment") else null.also { absent(REVIEW_SEGMENT_TIME_TAG, "the time segment") }
        val vibe = if (fr.rest) need(REVIEW_VIBE_TAG, "the vibe card") else null.also { absent(REVIEW_VIBE_TAG, "the vibe card") }
        val charms = if (fr.charms) need(REVIEW_CHARMS_TAG, "the charm grid") else null.also { absent(REVIEW_CHARMS_TAG, "the charm grid") }
        val next = need(REVIEW_NEXT_TAG, "What happens next")
        val send = need(REVIEW_SEND_TAG, "Send review")
        val placeIn = if (fr.placeInput) need(REVIEW_PLACE_INPUT_TAG, "the place input") else null.also { absent(REVIEW_PLACE_INPUT_TAG, "the place input") }
        val timeIn = if (fr.timeInput) need(REVIEW_TIME_INPUT_TAG, "the time input") else null.also { absent(REVIEW_TIME_INPUT_TAG, "the time input") }
        val hint = if (fr.hint) need(REVIEW_HINT_TAG, "the hint") else null.also { absent(REVIEW_HINT_TAG, "the hint") }
        val error = if (fr.error) need(REVIEW_ERROR_TAG, "the error box") else null.also { absent(REVIEW_ERROR_TAG, "the error box") }
        if (!fr.rest) for (i in 0..2) absent(reviewVibeTileTag(i), "vibe tile $i")
        if (!fr.charms) ReviewCopy.charmIds.forEach { absent(reviewCharmTag(it), "charm $it") }
        val bar = need(TAB_BAR_TAG, "the TabBar")
        need(REVIEW_TABBAR_TAG, "the TabBar's slot")
        if (fr.whyOpen && f.textBoxes().none { it.first.contains("We use your feedback") }) fail("Why we ask", "BODY MISSING", "opened, its paragraphs are not drawn")
        if (!fr.whyOpen && f.textBoxes().any { it.first.contains("We use your feedback") }) fail("Why we ask", "BODY DRAWN WHILE COLLAPSED", "collapsed by default")

        // 2. The blocks form one column: every one inside the 16 gutters, none on the next.
        val blocks = listOf(
            "hero" to hero, "Why we ask" to why, "self" to self, "partner" to partner, "place" to place, "time" to time,
            "vibe" to vibe, "charms" to charms, "next" to next, "send" to send,
        ).mapNotNull { (n, r) -> r?.let { n to it } }
        blocks.forEach { (n, r) -> gutters(n, r) }
        blocks.sortedBy { it.second.top }.zipWithNext().forEach { (a, b) ->
            if (b.second.top < a.second.bottom - SLACK) fail("${a.first} / ${b.first}", "BLOCKS OVERLAP", "%.1fdp".format(a.second.bottom - b.second.top))
        }

        // 3. Every touch area 44 both ways, none partly on another, and no control that leaves.
        val taps = f.tapTargets()
        taps.forEach { (name, r) -> touch(name, r) }
        for (i in taps.indices) for (j in i + 1 until taps.size) {
            val (a, ra, sa) = taps[i]
            val (b, rb, sb) = taps[j]
            if (sa != sb || contains(ra, rb) || contains(rb, ra)) continue
            val ow = minOf(ra.right, rb.right) - maxOf(ra.left, rb.left)
            val oh = minOf(ra.bottom, rb.bottom) - maxOf(ra.top, rb.top)
            if (ow > SLACK && oh > SLACK) fail("$a / $b", "TAP AREAS OVERLAP", "%.1f x %.1fdp".format(ow, oh))
        }
        taps.filter { BACK.containsMatchIn(it.name) }.forEach { fail(it.name, "AN EXIT ON A SCREEN WITH NONE", "the review has no back, close or skip") }
        if (send != null) touch("Send review", send)
        // The segments: each holds exactly its options, every one a 44 touch area.
        listOf(Triple("self", self, 3), Triple("partner", partner, 3), Triple("place", place, 2), Triple("time", time, 2)).forEach { (n, seg, options) ->
            if (seg != null) {
                // The TabBar is not part of a segment: a segment scrolled under it shares its rows, never its controls.
                val inside = taps.filter { !it.name.startsWith("<tab-") && contains(seg, it.rect) }
                if (inside.size != options) fail("the $n segment", "WRONG OPTION COUNT", "${inside.size} touch areas, expected $options: " + inside.joinToString { "${it.name} %.0f..%.0f".format(it.rect.top, it.rect.bottom) } + " in %.0f..%.0f".format(seg.top, seg.bottom))
                inside.forEach { touch("the $n segment: ${it.name}", it.rect) }
            }
        }
        if (vibe != null) {
            val tiles = (0..2).mapNotNull { need(reviewVibeTileTag(it), "vibe tile $it") }
            tiles.forEachIndexed { i, r ->
                touch("vibe tile $i", r); gutters("vibe tile $i", r)
                if (!contains(vibe, r)) fail("vibe tile $i", "OUTSIDE THE VIBE CARD", "%.1f..%.1f x %.1f..%.1f".format(r.left, r.right, r.top, r.bottom))
            }
        }
        // The two inputs: 2 px chrome and 14 / 14 padding around a 21 line is 53 at the default type; never shorter after.
        listOf("place" to placeIn, "time" to timeIn).forEach { (n, r) ->
            if (r != null) {
                touch("the $n input", r); gutters("the $n input", r)
                if (scale == 1f && kotlin.math.abs(r.height - 53f) > SLACK) fail("the $n input", "NOT 53 HIGH", "%.1fdp at the default type".format(r.height))
                if (scale > 1f && r.height < 53f - SLACK) fail("the $n input", "SHORTER THAN AT THE DEFAULT", "%.1fdp".format(r.height))
            }
        }

        // 4. The charm grid: 16 tiles, exactly 4 columns, 4 rows, every label inside its own tile and no word broken.
        if (charms != null) {
            val tiles = ReviewCopy.charms.mapNotNull { c -> need(reviewCharmTag(c.id), "charm ${c.label}")?.let { c to it } }
            if (tiles.size != 16) fail("the charm grid", "NOT 16 TILES", "${tiles.size} drawn")
            tiles.forEach { (c, r) ->
                touch("charm ${c.label}", r); gutters("charm ${c.label}", r)
                if (!contains(charms, r)) fail("charm ${c.label}", "OUTSIDE THE GRID", "%.1f..%.1f".format(r.left, r.right))
            }
            val cols = tiles.map { (it.second.left * 2).roundToInt() }.distinct()
            val rows = tiles.map { (it.second.top * 2).roundToInt() }.distinct()
            if (cols.size != 4) fail("the charm grid", "NOT 4 COLUMNS", "${cols.size} distinct lefts")
            if (rows.size != 4) fail("the charm grid", "NOT 4 ROWS", "${rows.size} distinct tops")
            // Whole pixels at 2.625 or 2.0 density leave half a dp between tiles of one grid; a whole dp is a real difference.
            if (tiles.maxOf { it.second.width } - tiles.minOf { it.second.width } > 1f) fail("the charm grid", "TILES OF UNEQUAL WIDTH", tiles.joinToString { "%.1f".format(it.second.width) })
            val texts = f.textBoxes()
            tiles.forEach { (c, r) ->
                val label = texts.firstOrNull {
                    it.first == c.label && (it.second.left + it.second.right) / 2 in r.left..r.right && (it.second.top + it.second.bottom) / 2 in r.top..r.bottom
                }
                if (label == null) fail("charm ${c.label}", "LABEL MISSING", "no text '${c.label}' in its tile")
                else if (!contains(r, label.second)) {
                    fail("charm ${c.label}", "LABEL OUTSIDE ITS TILE", "%.1f..%.1f in %.1f..%.1f".format(label.second.left, label.second.right, r.left, r.right))
                }
            }
        }

        // 5. No word broken between two letters, on any text of the screen (CSS keeps a word whole).
        f.lineBreaks().forEach { (text, ends) ->
            ends.filter { it in 1 until text.length && text[it - 1].isLetterOrDigit() && text[it].isLetterOrDigit() }.forEach { end ->
                val from = text.lastIndexOf(' ', end - 1) + 1
                val to = text.indexOf(' ', end).let { if (it < 0) text.length else it }
                fail("\"${text.take(40)}\"", "WORD BROKEN", "`${text.substring(from, end)}` / `${text.substring(end, to)}`")
            }
        }

        // 6. The error box sits DIRECTLY above Send review: its bottom is the button's top, the same column, nothing between.
        if (error != null && send != null) {
            if (kotlin.math.abs(error.bottom - send.top) > 1.5f) fail("the error box", "NOT DIRECTLY ABOVE SEND", "%.1fdp between its bottom and Send's top".format(send.top - error.bottom))
            if (kotlin.math.abs(error.left - send.left) > SLACK || kotlin.math.abs(error.right - send.right) > SLACK) fail("the error box", "NOT IN SEND'S COLUMN", "%.1f..%.1f vs %.1f..%.1f".format(error.left, error.right, send.left, send.right))
            // Everything tagged that is neither of the two must lie outside the strip from the box's top to Send's bottom.
            blocks.filter { it.first != "send" }.forEach { (n, r) ->
                if (r.bottom > error.top + SLACK && r.top < send.bottom - SLACK) fail(n, "BETWEEN THE ERROR AND SEND", "%.1f..%.1f".format(r.top, r.bottom))
            }
        }

        // 7. The TabBar: four tabs, each a 44 touch area inside the screen.
        val tabs = Tab.entries.map { it to need(tabTag(it), "the ${it.label} tab") }
        tabs.forEach { (t, r) ->
            if (r != null) {
                touch("the ${t.label} tab", r)
                if (r.left < -SLACK || r.right > w + SLACK) fail("the ${t.label} tab", "OFF THE SCREEN", "%.1f..%.1f".format(r.left, r.right))
            }
        }
        if (bar != null && (bar.left < -SLACK || bar.right > w + SLACK)) fail("the TabBar", "OFF THE SCREEN", "%.1f..%.1f".format(bar.left, bar.right))

        // 8. Scrolled to the very end, Send review (and the hint under it) rest above the TabBar with the 80 and the 16 under
        // them; Send is wholly on screen. This is "reached by scrolling", driven, not assumed.
        f.settle { scroll.dispatchRawDelta(1e7f) }
        val barNow = f.tagged(TAB_BAR_TAG)
        val sendNow = f.tagged(REVIEW_SEND_TAG)
        val hintNow = f.tagged(REVIEW_HINT_TAG)
        if (barNow == null || sendNow == null) {
            fail("Send review", "NOT MEASURED AT THE END OF THE SCROLL", "bar=$barNow send=$sendNow")
        } else {
            if (sendNow.left < 16f - SLACK || sendNow.right > w - 16f + SLACK || sendNow.top < -SLACK || sendNow.bottom > barNow.top + SLACK) {
                fail("Send review", "NOT WHOLLY ON SCREEN AT THE END", "%.1f..%.1f x %.1f..%.1f, TabBar top %.1f".format(sendNow.left, sendNow.right, sendNow.top, sendNow.bottom, barNow.top))
            }
            val last = hintNow ?: sendNow
            if (last.bottom + 80f > barNow.top + SLACK) fail(if (hintNow != null) "the hint" else "Send review", "TOO CLOSE TO THE TABBAR", "%.1fdp above it, the screen keeps 80 clear".format(barNow.top - last.bottom))
            if (sendNow.height < 44f - SLACK) fail("Send review", "UNDER 44DP", "%.1f".format(sendNow.height))
        }

        // 9. The tabs: Search, Likes and Instant answer with the hint and go nowhere; Settings goes.
        val hintText = "Search reopens after your review"
        for (t in listOf(Tab.Search, Tab.Likes, Tab.Instant)) {
            if (!f.click(tabTag(t))) { fail("the ${t.label} tab", "NOT A CONTROL", "a tap found nothing to answer it"); continue }
            val shown = f.textBoxes().firstOrNull { it.first.contains(hintText) }
            if (shown == null) fail("the ${t.label} tab", "NOT LOCKED", "a tap did not show the hint")
            else if (shown.second.left < -SLACK || shown.second.right > w + SLACK || shown.second.top < -SLACK) {
                fail("the locked-tab hint", "OFF THE SCREEN", "%.1f..%.1f x %.1f..%.1f".format(shown.second.left, shown.second.right, shown.second.top, shown.second.bottom))
            }
        }
        if (settings[0] != 0) fail("the locked tabs", "NAVIGATED", "a locked tab opened ${settings[0]} screen(s)")
        if (!f.click(tabTag(Tab.Settings)) || settings[0] != 1) fail("the Settings tab", "NOT ENABLED", "a tap opened ${settings[0]} screens, expected 1")
        ruleRuns++
        found
    }

    private fun render(fr: ReviewFrame, device: Device, scale: Float): List<String> {
        val scroll = ScrollState(0)
        val settings = IntArray(1)
        exercised += "${fr.label}|${device.name}|$scale"
        return measureFit(device, "Review/${fr.label} @$scale", scale, 0, extra = rules(fr, scroll, scale, settings)) {
            // The settings tap is counted through the screen's own callback, so a lock that leaked would show in the count.
            com.showup.review.ScreenRating(
                ui = fr.ui, name = ReviewSamples.NAME, place = ReviewSamples.PLACE, time = ReviewSamples.TIME,
                onSelfAttendance = {}, onPartnerAttendance = {}, onMetPlace = {}, onPlaceText = {}, onMetTime = {}, onTimeText = {},
                onVibe = {}, onCharm = {}, onSend = {}, onSettings = { settings[0]++ },
                scroll = scroll, whyInitiallyOpen = fr.whyOpen,
            )
        }.filterNot { it.advisory }.map { "$it" }
    }

    private fun report(findings: List<String>, file: String, expected: Int) {
        java.io.File("build/$file").writeText("combinations: ${exercised.size}\n" + findings.joinToString("\n"))
        // A run that rendered fewer combinations than the matrix holds proved nothing about the rest.
        assertEquals("combinations rendered (frame x device x type size)", expected, exercised.size)
        // And the RULES ran as often as that, each looking up at least the 12 parts every frame must show (hero, Why we ask,
        // two segments, What happens next, Send, the TabBar and its slot, four tabs); counted inside the rules themselves.
        assertEquals("rule evaluations that ran to the end", expected, ruleRuns)
        assertTrue("part lookups made: $needCalls", needCalls >= expected * 12)
        assertTrue("Review 01 layout problems (${findings.size}):\n" + findings.take(60).joinToString("\n") { "  $it" }, findings.isEmpty())
    }

    @Test
    fun `every state of Review 01 is clean on every phone at every type size`() {
        val fresh = mutableListOf<String>()
        for (fr in frames) for (scale in scales) phones.forEach { d -> fresh += render(fr, d, scale) }
        report(fresh, "review-fit-findings.txt", frames.size * scales.size * phones.size)
    }

    /** Every Android the app installs on that Robolectric draws, at the default and the largest type. */
    @Test
    @Config(sdk = [30, 31, 32, 33, 35])
    fun `Review 01 is clean on every Android from 11 to 15`() {
        val fresh = mutableListOf<String>()
        for (fr in frames) for (scale in listOf(1f, 2f)) phones.forEach { d -> fresh += render(fr, d, scale) }
        report(fresh, "review-fit-findings-sdk.txt", frames.size * 2 * phones.size)
    }

    /**
     * Selecting an option must not change its row: every segment card is the same height whichever option is selected, on
     * every phone at every type size. The 320-wide `On time` wrapped to two lines only once selected (check plus label did not
     * fit) and the row jumped 16 dp on a tap. Five states cover every option of every segment: none picked, On time / Yes,
     * Late / No (the follow-ups open), you No, the match No.
     */
    @Test
    fun `a segment keeps its height whichever option is selected, on every phone at every type size`() {
        val both = com.showup.review.ReviewAnswers(
            com.showup.review.Attendance.OnTime, com.showup.review.Attendance.OnTime,
            com.showup.review.YesNo.Yes, "", com.showup.review.YesNo.Yes, "", 2,
        )
        val variants = listOf(
            "none" to ReviewSamples.EMPTY,
            "on time, yes" to ReviewUi(answers = both),
            "late, no" to ReviewUi(answers = both.copy(
                selfAttendance = com.showup.review.Attendance.Late, partnerAttendance = com.showup.review.Attendance.Late,
                metPlace = com.showup.review.YesNo.No, metTime = com.showup.review.YesNo.No,
            )),
            "you no" to ReviewUi(answers = both.copy(selfAttendance = com.showup.review.Attendance.No)),
            "match no" to ReviewUi(answers = both.copy(partnerAttendance = com.showup.review.Attendance.No)),
        )
        val tags = listOf(REVIEW_SEGMENT_SELF_TAG, REVIEW_SEGMENT_PARTNER_TAG, REVIEW_SEGMENT_PLACE_TAG, REVIEW_SEGMENT_TIME_TAG)
        // Where each tag must be present: the place and time questions are asked in the first three states only.
        val expectedIn = mapOf(REVIEW_SEGMENT_PLACE_TAG to 3, REVIEW_SEGMENT_TIME_TAG to 3, REVIEW_SEGMENT_SELF_TAG to 5, REVIEW_SEGMENT_PARTNER_TAG to 5)
        val fresh = mutableListOf<String>()
        val optionLabels = ReviewCopy.attendanceOptions.toSet() + ReviewCopy.yesNoOptions.toSet()
        var measured = 0
        for (scale in scales) phones.forEach { d ->
            val heights = tags.associateWith { mutableListOf<Pair<String, Float>>() }
            variants.forEach { (label, ui) ->
                measureFit(d, "Review/segment heights $label @$scale", scale, 0, extra = { f ->
                    tags.forEach { t -> f.tagged(t)?.let { heights.getValue(t) += label to it.height } }
                    // Up to 115 % type every option's whole label fits one line at the 0.8 floor on every phone, selected or not.
                    if (scale <= 1.15f) f.lineBreaks().filter { it.first in optionLabels && it.second.isNotEmpty() }
                        .forEach { fresh += "FAIL $d @$scale '${it.first}' WRAPS TO TWO LINES ($label)" }
                    emptyList()
                }) { ReviewSamples.screen(ui) }
                measured++
            }
            tags.forEach { t ->
                val seen = heights.getValue(t)
                if (seen.size != expectedIn.getValue(t)) fresh += "${d} @$scale: $t measured in ${seen.size} states, expected ${expectedIn.getValue(t)}"
                val lo = seen.minOfOrNull { it.second }
                val hi = seen.maxOfOrNull { it.second }
                if (lo != null && hi != null && hi - lo > 0.5f) {
                    fresh += "FAIL $d @$scale $t CHANGES HEIGHT WITH THE SELECTION: " + seen.joinToString { "${it.first} %.1f".format(it.second) }
                }
            }
        }
        java.io.File("build/review-fit-findings-heights.txt").writeText("renders: $measured\n" + fresh.joinToString("\n"))
        assertEquals("renders", scales.size * phones.size * variants.size, measured)
        assertTrue("a segment changed height with its selection (${fresh.size}):\n" + fresh.take(60).joinToString("\n") { "  $it" }, fresh.isEmpty())
    }

    private companion object {
        const val TAP = 44f
        const val SLACK = 0.75f
        val BACK = Regex("back|close|skip|dismiss", RegexOption.IGNORE_CASE)
    }
}
