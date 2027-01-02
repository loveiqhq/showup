/*
 * ImHereCopyTest.kt
 * ShowUp · I'm here's strings against the ticket's own text (SHOWUP-211)
 *
 * Reads `design_handoff_showup/date/tickets/03-im-here.md` (the Jira description, synced verbatim), takes every
 * backticked string of *Copy — final strings*, makes its apostrophes typographic (the ticket's own instruction), and
 * checks both directions: every ticket string is in [ImHereCopy.ALL] and nothing in it is not in the ticket.
 */
package com.showup.imhere

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

class ImHereCopyTest {
    private val ticket by lazy {
        File("../../../../design_handoff_showup/date/tickets/03-im-here.md").readText()
    }

    /** The section's backticked strings, apostrophes typographic, the bare `{name}` (the card's name line) left out. */
    private val ticketStrings: Set<String> by lazy {
        val start = ticket.indexOf("## Copy — final strings")
        val end = ticket.indexOf("\n## ", start + 1)
        assertTrue("the ticket has its copy section", start >= 0 && end > start)
        Regex("`([^`]+)`").findAll(ticket.substring(start, end))
            .map { it.groupValues[1].replace('\'', '’') }
            .filter { it != "{name}" }
            .toSet()
    }

    @Test
    fun `every string of the ticket is in the copy, character for character`() {
        val missing = ticketStrings - ImHereCopy.ALL.toSet()
        assertEquals("ticket strings with no constant", emptySet<String>(), missing)
    }

    @Test
    fun `every string of the copy is the ticket's`() {
        val extra = ImHereCopy.ALL.toSet() - ticketStrings
        assertEquals("constants the ticket does not have", emptySet<String>(), extra)
        assertEquals("no template twice", ImHereCopy.ALL.size, ImHereCopy.ALL.toSet().size)
    }

    /** Philipp's addendum, the newer authority for the three strings the ticket's copy section does not have. */
    @Test
    fun `addendum 1's strings are Philipp's text, apostrophes typographic`() {
        val comment = File("../../../../design_handoff_showup/date/tickets/03-addendum-1-comment.md").readText()
        assertEquals(
            listOf(
                "Precise location is off",
                "I’m here needs your precise location to check you’re at {place}. Turn it on for Show Up, or show your code instead.",
                "Open settings",
            ),
            ImHereCopy.ADDENDUM,
        )
        for (s in ImHereCopy.ADDENDUM) {
            assertTrue("in the addendum: $s", comment.contains(s.replace('’', '\'')))
            assertFalse("straight apostrophe in: $s", s.contains('\''))
        }
        assertEquals(
            "I’m here needs your precise location to check you’re at Cafe Krone. Turn it on for Show Up, or show your code instead.",
            ImHereCopy.placed(ImHereCopy.APPROX_BODY, "Cafe Krone"),
        )
        // The card's closed line, scan and chat are the ones the bar and the card already carry.
        assertTrue(comment.contains(ImHereCopy.BAR_CLOSED.replace('’', '\'')))
        val pronoun = Regex("(?i)\\b(he|she|him|her|his|hers|they|them|their|theirs)\\b")
        for (s in ImHereCopy.ADDENDUM) assertFalse("pronoun in: $s", pronoun.containsMatchIn(s))
    }

    /** Philipp's addendum 2 (2 Jan 2027): the closed bar's line, its new button and the code sheet's body. */
    @Test
    fun `addendum 2's strings are Philipp's text, apostrophes typographic`() {
        val note = File("../../../../design_handoff_showup/date/tickets/2027-01-02-copy-and-addendum-2.md").readText()
        assertEquals(3, ImHereCopy.ADDENDUM_2.size)
        val pronoun = Regex("(?i)\\b(he|she|him|her|his|hers|they|them|their|theirs)\\b")
        for (s in ImHereCopy.ADDENDUM_2 + ImHereCopy.QR_FALLBACK_TITLE + ImHereCopy.QR_NOTE) {
            assertTrue("in the note: $s", note.contains("`" + s.replace('’', '\'') + "`"))
            assertFalse("straight apostrophe in: $s", s.contains('\''))
            assertFalse("pronoun in: $s", pronoun.containsMatchIn(s))
        }
    }

    @Test
    fun `apostrophes are typographic, and nothing says check-in`() {
        for (s in ImHereCopy.ALL) {
            assertFalse("straight apostrophe in: $s", s.contains('\''))
            // check-in, check in, checked in, checkin -- but not "Checking your location…".
            assertFalse("check-in wording in: $s", Regex("(?i)\\bcheck(ed)?[- ]?in\\b").containsMatchIn(s))
        }
    }

    @Test
    fun `no pronoun stands in for the name`() {
        val pronoun = Regex("(?i)\\b(he|she|him|her|his|hers|they|them|their|theirs|they’re)\\b")
        for (s in ImHereCopy.ALL) assertFalse("pronoun in: $s", pronoun.containsMatchIn(s))
    }

    @Test
    fun `the name is repeated wherever the ticket repeats it`() {
        assertEquals(
            "The I’m here window has closed. If Leonie is with you, scan Leonie’s code.",
            ImHereCopy.named(ImHereCopy.BAR_CLOSED, "Leonie"),
        )
        assertEquals(
            "We’ve let Leonie know. When Leonie arrives, let Leonie scan this.",
            ImHereCopy.named(ImHereCopy.QR_FIRST_BODY, "Leonie"),
        )
        assertEquals("Is Leonie with you? Tap Leonie is here.", ImHereCopy.named(ImHereCopy.STATUS_WAITING_LINE, "Leonie"))
        assertEquals(
            "That code didn’t work. Make sure it’s Leonie’s code for tonight, then try again.",
            ImHereCopy.named(ImHereCopy.SCAN_ERROR, "Leonie"),
        )
    }

    @Test
    fun `every placeholder has a filler, and filling leaves none behind`() {
        val placeholders = ImHereCopy.ALL.flatMap { s -> Regex("\\{[^}]+}").findAll(s).map { it.value }.toList() }.toSet()
        assertEquals(
            setOf(ImHereCopy.NAME, ImHereCopy.PLACE, ImHereCopy.OPENS, ImHereCopy.CLOSES, ImHereCopy.TIME),
            placeholders,
        )
        assertEquals("Tap at your meeting point — from 18:50 to 19:30.", ImHereCopy.barLine("18:50", "19:30"))
        assertEquals("From 18:50", ImHereCopy.barBefore("18:50"))
        assertEquals("Stay at your meeting point, Cafe Krone. This takes a few seconds.", ImHereCopy.placed(ImHereCopy.LOCATING_BODY, "Cafe Krone"))
        assertEquals("Move closer to Cafe Krone and try again.", ImHereCopy.placed(ImHereCopy.TOO_FAR_BODY, "Cafe Krone"))
        assertEquals("I’m here opens at 18:50.", ImHereCopy.firstBodyClosed("18:50"))
        assertEquals("is here · 18:52", ImHereCopy.cardTime("18:52"))
    }

    @Test
    fun `each italic run is the end of its headline`() {
        assertEquals(4, ImHereCopy.EMPHASIS.size)
        for ((title, run) in ImHereCopy.EMPHASIS) {
            assertTrue("$run ends $title", title.endsWith(run))
            assertTrue(title in ImHereCopy.ALL)
        }
    }
}
