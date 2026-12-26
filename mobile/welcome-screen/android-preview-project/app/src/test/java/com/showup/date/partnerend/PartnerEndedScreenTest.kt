/*
 * PartnerEndedScreenTest.kt
 * ShowUp · Date 08's frames A to E (and Date 09's): the ticket's strings exactly, both variants, one control, and the words
 * each frame must not use (SHOWUP-217)
 */
package com.showup.date.partnerend

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.semantics.SemanticsNode
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.runComposeUiTest
import com.showup.date.PartnerScreen
import com.showup.date.proof.PROOF_CTA_TAG
import com.showup.date.proof.PROOF_ROW_TAG
import com.showup.fit.DEVICES
import com.showup.fit.measureFit
import com.showup.welcome.washSegments
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

@OptIn(ExperimentalTestApi::class)
@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], qualifiers = "w390dp-h844dp-xhdpi")
class PartnerEndedScreenTest {
    private class Expect(
        val screen: PartnerScreen,
        val texts: List<String>,
        val rows: List<String>,
        val meetTime: String? = null,
        val reviews: Boolean = false,
    )

    private val ROW_NOT_CONFIRMED = "Counts as 1 of your last 5 dates, not confirmed."
    private val ROW_SEARCH = "Search is open again."
    private val ROW_CONFIRMED = "Your I'm here stays — this date counts as confirmed for you."
    private val ROW_REVIEW = "Head into the review and tell us how it went — it takes a minute."
    private val ROW_AFTER = "Once the review is done, you're free to search for your next date."

    // Shipped: flow 10 is not built, so every CTA reads Find your next date and C and D's review rows are the one.
    private val a = Expect(
        PartnerScreen.EndedNotConfirmed,
        listOf("Leonie ended the date", "You didn't tap I'm here, so this date counts as not confirmed.", "Find your next date"),
        listOf(ROW_NOT_CONFIRMED, ROW_SEARCH),
    )
    private val b = Expect(
        PartnerScreen.EndedDidntFind,
        listOf("Leonie ended the date — you didn't find each other", "You were both at the meeting point.", "Find your next date"),
        listOf(ROW_CONFIRMED, ROW_SEARCH),
    )
    private val c = Expect(
        PartnerScreen.EndedMet,
        listOf("Leonie ended the date, stating you both have met", "Your date counts as confirmed — thank you for showing up.", "Find your next date"),
        listOf(ROW_SEARCH),
    )
    private val d = Expect(
        PartnerScreen.ConfirmedYou,
        listOf(
            "Leonie confirmed you were there",
            "Leonie ended the date. Your date counts as confirmed — thank you for showing up.",
            "Find your next date",
        ),
        listOf(ROW_SEARCH),
    )
    private val eRows = listOf(
        ROW_CONFIRMED,
        "Respect is non-negotiable at Show Up. Behaviour that leaves someone feeling uncomfortable is not accepted here.",
        "So far we only have one side of the story. In the next step, tell us what happened from your point of view.",
        "We review every report and act on it where it's needed.",
    )
    private val e = Expect(
        PartnerScreen.EndedUncomfortable,
        listOf("Leonie didn't feel comfortable and ended the date.", "The date is now closed. You and Leonie won't match again.", "Find your next date"),
        eRows,
    )

    // With flow 10: C, D and E read Proceed to review, and C and D have their two review rows.
    private val cReviews = Expect(c.screen, listOf(c.texts[0], c.texts[1], "Proceed to review"), listOf(ROW_REVIEW, ROW_AFTER), reviews = true)
    private val dReviews = Expect(d.screen, listOf(d.texts[0], d.texts[1], "Proceed to review"), listOf(ROW_REVIEW, ROW_AFTER), reviews = true)
    private val eReviews = Expect(e.screen, listOf(e.texts[0], e.texts[1], "Proceed to review"), eRows, reviews = true)
    private val aReviews = Expect(a.screen, a.texts, a.rows, reviews = true)
    private val bReviews = Expect(b.screen, b.texts, b.rows, reviews = true)

    private val dRows = listOf(
        "If you met, we hope you had a great time. Either way, tell us how it went in the review.",
        "Once the review is done, you're free to search for your next date.",
    )
    private val d24 = Expect(
        PartnerScreen.DateTimedOut,
        listOf("Your date has ended.", "We closed your date with Leonie automatically, 2 hours after the meet time (19:00)."),
        dRows, meetTime = "19:00",
    )
    private val d12 = Expect(
        PartnerScreen.DateTimedOut,
        listOf("Your date has ended.", "We closed your date with Leonie automatically, 2 hours after the meet time (7:00 PM)."),
        dRows, meetTime = "7:00 PM",
    )
    private val dNoTime = Expect(
        PartnerScreen.DateTimedOut,
        listOf("Your date has ended.", "We closed your date with Leonie automatically, 2 hours after the meet time."),
        dRows,
    )

    private fun texts(node: SemanticsNode, out: MutableList<String> = mutableListOf()): List<String> {
        // WashHeadline binds the washed run with no-break spaces so it never wraps inside; the ticket's are plain.
        node.config.getOrNull(SemanticsProperties.Text)?.let { l -> out += l.joinToString("") { it.text }.replace(' ', ' ') }
        node.children.forEach { texts(it, out) }
        return out
    }

    private fun render(e: Expect, check: (List<String>) -> Unit) = runComposeUiTest {
        setContent { PartnerEndedScreen(e.screen, "Leonie", null, e.meetTime, reviews = e.reviews) {} }
        waitForIdle()
        check(texts(onRoot(useUnmergedTree = true).fetchSemanticsNode()))
    }

    private fun readsTheTicket(e: Expect) = render(e) { all ->
        e.texts.forEach { assertTrue("missing: $it in $all", it in all) }
        assertEquals(e.rows, all.filter { it in e.rows })
    }

    @Test fun `A reads the ticket exactly`() = readsTheTicket(a)
    @Test fun `B reads the ticket exactly`() = readsTheTicket(b)
    @Test fun `C reads the ticket exactly`() = readsTheTicket(c)
    @Test fun `D reads the ticket exactly`() = readsTheTicket(d)
    @Test fun `E reads the ticket exactly`() = readsTheTicket(e)
    @Test fun `A and B read the same with flow 10`() { readsTheTicket(aReviews); readsTheTicket(bReviews) }
    @Test fun `C reads the ticket exactly with flow 10`() = readsTheTicket(cReviews)
    @Test fun `D reads the ticket exactly with flow 10`() = readsTheTicket(dReviews)
    @Test fun `E reads the ticket exactly with flow 10`() = readsTheTicket(eReviews)

    @Test
    fun `until flow 10 ships no Proceed to review is visible on any frame`() {
        for (x in listOf(a, b, c, d, e)) render(x) { all -> assertFalse("${x.screen}", "Proceed to review" in all) }
    }

    @Test
    fun `no frame names a claim, a later check or a pronoun for the other person`() {
        for (x in listOf(a, b, c, d, e, cReviews, dReviews, eReviews)) render(x) { all ->
            val joined = all.joinToString("\n")
            assertFalse("${x.screen}: pronoun", Regex("\\b(she|he|her|his|him|hers|they|them|their)\\b", RegexOption.IGNORE_CASE).containsMatchIn(joined))
            for (word in listOf("claim", "according to", "checked later", "check later", "we'll check", "automated check")) {
                assertFalse("${x.screen}: $word", joined.contains(word, ignoreCase = true))
            }
        }
    }
    @Test fun `D reads the ticket exactly with a 24 h time`() = readsTheTicket(d24)
    @Test fun `D reads the ticket exactly with a 12 h time`() = readsTheTicket(d12)
    @Test fun `D with no time drops the parenthesis and never shows a placeholder`() = readsTheTicket(dNoTime)

    @Test
    fun `D shows no verdict, no pronoun about the match and no digit but the time`() = render(d12) { all ->
        val joined = all.joinToString("\n")
        assertFalse(Regex("\\b(she|he|her|his|him|hers|they|them|their)\\b", RegexOption.IGNORE_CASE).containsMatchIn(joined))
        assertFalse(joined.contains("no-show", ignoreCase = true))
        assertFalse(joined.contains("uncomfortable", ignoreCase = true))
        // The clock and the "2 hours" are the only digits.
        assertFalse(Regex("\\d").containsMatchIn(joined.replace("7:00 PM", "").replace("2 hours", "")))
    }

    @Test
    fun `the CTA is the only click action on each frame, in both variants`() = runComposeUiTest {
        var frame by mutableStateOf(PartnerScreen.EndedNotConfirmed)
        var reviews by mutableStateOf(false)
        setContent { PartnerEndedScreen(frame, "Leonie", null, reviews = reviews) {} }
        for (flow10 in listOf(false, true)) for (s in PartnerScreen.entries) {
            frame = s
            reviews = flow10
            waitForIdle()
            onAllNodes(hasClickAction(), useUnmergedTree = true).assertCountEquals(1)
            onNodeWithTag(if (s == PartnerScreen.DateTimedOut) PARTNER_ENDED_CTA_TAG else PROOF_CTA_TAG, useUnmergedTree = true).assertExists()
        }
    }

    @Test
    fun `E never says unsafe`() = render(e) { all -> assertFalse(all.joinToString("\n").contains("unsafe", ignoreCase = true)) }

    @Test
    fun `the headline is a heading on each payload`() = runComposeUiTest {
        var frame by mutableStateOf(PartnerScreen.EndedNotConfirmed)
        setContent { PartnerEndedScreen(frame, "Leonie", null) {} }
        for (s in PartnerScreen.entries) {
            frame = s
            waitForIdle()
            val headings = onAllNodes(SemanticsMatcher.keyIsDefined(SemanticsProperties.Heading), useUnmergedTree = true)
                .fetchSemanticsNodes()
            assertEquals("$s: one heading", 1, headings.size)
            assertTrue(texts(headings.single()).any { it.startsWith("Leonie") || it.startsWith("Your date has ended") })
        }
    }

    @Test
    fun `tapping the CTA calls onProceed once`() = runComposeUiTest {
        var taps = 0
        setContent { PartnerEndedScreen(PartnerScreen.EndedMet, "Leonie", null) { taps++ } }
        onNodeWithTag(PROOF_CTA_TAG, useUnmergedTree = true).performClick()
        waitForIdle()
        assertEquals(1, taps)
    }

    /** E's headline as laid out on the [w] x [h] phone at [scale] type: its text and where each line but the last ends. */
    private fun eBreaks(w: Int, h: Int, scale: Float): Pair<String, List<Int>> {
        val phone = DEVICES.first { it.width == w && it.height == h }
        var breaks: Pair<String, List<Int>>? = null
        measureFit(phone, "PartnerEnded/E headline @$scale", scale, 0, extra = { f ->
            breaks = f.lineBreaks().firstOrNull { it.first.replace('\u00A0', ' ') == e.texts[0] }
            emptyList()
        }) { PartnerEndedScreen(e.screen, "Leonie", null) {} }
        return checkNotNull(breaks) { "E's headline not laid out at $w @$scale" }
    }

    /**
     * The balanced headline breaks only at a space on the three phones the ticket names. It drew `didn't feel comforta`
     * / `ble in the situation.` on all three: the balance search went below the washed run's width, where the line
     * breaker splits the run rather than overflow (22 Nov 2026).
     */
    @Test
    fun `E's headline never splits a word at 375 390 and 430`() {
        for ((w, h) in listOf(375 to 667, 390 to 844, 430 to 932)) {
            val (text, ends) = eBreaks(w, h, 1f)
            val lines = (listOf(0) + ends).zip(ends + text.length) { from, to -> text.substring(from, to) }
            assertTrue("E's headline at $w splits a word: $lines", ends.all { text[it - 1] == ' ' })
        }
    }

    private val run = "didn't feel comfortable"

    /**
     * Where the washed run is wider than the column itself -- 320 at the default type, 390 at 200 % -- no width keeps it
     * whole, and the line breaker split a word inside it (ruling R-e, 22 Nov 2026: no word may ever break inside). It
     * wraps between its own words instead.
     */
    @Test
    fun `E's headline never splits a word where its run is wider than the column`() {
        for ((size, scale) in listOf((320 to 686) to 1f, (390 to 844) to 2f, (320 to 686) to 2f)) {
            val (text, ends) = eBreaks(size.first, size.second, scale)
            val lines = (listOf(0) + ends).zip(ends + text.length) { from, to -> text.substring(from, to) }
            assertTrue("E's headline at ${size.first} @$scale splits a word: $lines", ends.all { text[it - 1] == ' ' })
        }
    }

    /** Where the run fits, it keeps its no-break spaces and its one line: nothing moves on those headlines. */
    @Test
    fun `E's run stays joined on one line where it fits`() {
        for ((w, h) in listOf(375 to 667, 390 to 844, 430 to 932)) {
            val (text, ends) = eBreaks(w, h, 1f)
            val from = text.replace('\u00A0', ' ').indexOf(run)
            val to = from + run.length
            assertTrue("E's run lost its no-break spaces at $w", '\u00A0' in text.substring(from, to))
            assertTrue("E's run wraps at $w: $ends", ends.none { it in from + 1 until to })
        }
    }

    /** The wash covers every line of a run that wraps: one band a line, each holding that line's words of the run. */
    @Test
    fun `the wash covers every fragment of a run that wraps`() {
        for ((size, scale) in listOf((320 to 686) to 1f, (390 to 844) to 2f)) {
            val (text, ends) = eBreaks(size.first, size.second, scale)
            val from = text.indexOf("didn't")
            val to = text.indexOf("comfortable") + "comfortable".length
            val bands = washSegments(text, ends + text.length, from, to).map { (a, z) -> text.substring(a, z) }
            assertTrue("the run did not wrap at ${size.first} @$scale: $bands", bands.size >= 2)
            assertEquals(run, bands.joinToString(" "))
            assertTrue("a band holds a space at its edge: $bands", bands.none { it.startsWith(' ') || it.endsWith(' ') })
        }
    }

    /** A run on one line is one band, the whole run: the wash every other headline draws is the one it always drew. */
    @Test
    fun `a run on one line is one band, the whole run`() {
        val (text, ends) = eBreaks(390, 844, 1f)
        val from = text.indexOf("didn't")
        val to = from + run.length
        assertEquals(listOf(from to to), washSegments(text, ends + text.length, from, to))
    }

    @Test
    fun `row count follows the payload`() = runComposeUiTest {
        setContent { PartnerEndedScreen(PartnerScreen.EndedUncomfortable, "Leonie", null) {} }
        onAllNodesWithTag(PROOF_ROW_TAG, useUnmergedTree = true).assertCountEquals(4)
    }
}
