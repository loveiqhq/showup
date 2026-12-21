/*
 * ImHereRulesTest.kt
 * ShowUp · I'm here's numbers, the window, the clock label, the footer and the registry sets (SHOWUP-211)
 *
 * The registry sets are read from `design_handoff_showup/tracking/enums.json` (1.4.50), so a value added or retired
 * there fails here rather than in a dashboard.
 */
package com.showup.imhere

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File
import java.time.Instant
import java.time.ZoneId

class ImHereRulesTest {
    private val meet = Instant.parse("2026-12-08T18:00:00Z") // 19:00 in Berlin
    private val berlin = ZoneId.of("Europe/Berlin")

    @Test
    fun `the numbers are the ticket's`() {
        assertEquals(10L, OPENS_MINUTES_BEFORE)
        assertEquals(30L, CLOSES_MINUTES_AFTER)
        assertEquals(50, REACH_METRES)
        assertEquals(60_000L, CLIENT_CLOCK_TOLERANCE_MS)
        assertEquals(5_000L, IM_HERE_REFRESH_MS)
        assertEquals(10_000L, LOCATION_FIX_TIMEOUT_MS)
        assertEquals(30_000L, MAX_FIX_AGE_MS)
        assertEquals(4096, MAX_CODE_LENGTH)
    }

    @Test
    fun `the window is meet minus 10 to meet plus 30, both edges inclusive`() {
        val opens = opensAt(meet)
        val closes = closesAt(meet)
        assertEquals(Instant.parse("2026-12-08T17:50:00Z"), opens)
        assertEquals(Instant.parse("2026-12-08T18:30:00Z"), closes)
        // 18:49:59 / 18:50:00 / 19:30:00 / 19:30:01 on a 19:00 date (Berlin), the review's table.
        assertEquals(ImHereWindow.Before, windowAt(opens, closes, Instant.parse("2026-12-08T17:49:59Z")))
        assertEquals(ImHereWindow.Open, windowAt(opens, closes, Instant.parse("2026-12-08T17:50:00Z")))
        assertEquals(ImHereWindow.Open, windowAt(opens, closes, Instant.parse("2026-12-08T18:30:00Z")))
        assertEquals(ImHereWindow.Closed, windowAt(opens, closes, Instant.parse("2026-12-08T18:30:01Z")))
    }

    @Test
    fun `the accuracy limit is 100 m, strictly worse is too inaccurate, 100 and none are not`() {
        assertEquals(100, ACCURACY_LIMIT_METRES)
        assertFalse(tooInaccurate(99.9))
        assertFalse(tooInaccurate(100.0))
        assertTrue(tooInaccurate(100.1))
        assertFalse(tooInaccurate(null))
        assertFalse(tooInaccurate(0.0))
        assertTrue(tooInaccurate(-1.0))
        assertTrue(tooInaccurate(Double.NaN))
        assertTrue(tooInaccurate(Double.POSITIVE_INFINITY))
    }

    @Test
    fun `approximate is coarse without fine, and no permission at all is not approximate`() {
        assertTrue(approximateOf(fine = false, coarse = true))
        assertFalse(approximateOf(fine = true, coarse = true))
        assertFalse(approximateOf(fine = true, coarse = false))
        assertFalse(approximateOf(fine = false, coarse = false))
    }

    @Test
    fun `hereClosed flips one second after meet plus 30, from the date's own closing time`() {
        val d = com.showup.date.ActiveDate(
            id = "d1", meetAt = meet, meetDay = "today", unlockAt = meet.minusSeconds(90 * 60), coordinateOpen = true,
            place = com.showup.date.DatePlace("Cafe Krone", null),
            match = com.showup.date.DateMatch("u2", "Leonie", 28, null, 1, null, com.showup.designsystem.ShowUpRecord(4, 5)),
            motivationYou = null, motivationThem = null, sharedVibes = emptyList(), sharedInterests = emptyList(),
            unread = null, chatTutorialSeen = true, imHere = hereAt(meet),
        )
        assertFalse(hereClosed(d, meet.minusSeconds(60)))
        assertFalse(hereClosed(d, closesAt(meet).minusSeconds(1)))
        // Both edges are open, as on the server and in the bar: at exactly meet + 30 I'm here is still offered.
        assertFalse(hereClosed(d, closesAt(meet)))
        assertTrue(hereClosed(d, closesAt(meet).plusSeconds(1)))
        assertTrue(hereClosed(d, meet.plusSeconds(100 * 60)))
    }

    @Test
    fun `the date is over from meet plus 2 hours on, the server's own edge`() {
        // The server's rule is `now < meet + 2 h` (imHereActive): 20:59:59 Berlin is live, 21:00:00 is over.
        assertEquals(false, dateOver(meet, Instant.parse("2026-12-08T19:59:59Z")))
        assertEquals(true, dateOver(meet, Instant.parse("2026-12-08T20:00:00Z")))
        assertEquals(true, dateOver(meet, Instant.parse("2026-12-08T20:00:01Z")))
        assertEquals(false, dateOver(meet, opensAt(meet)))
    }

    @Test
    fun `a date with no block has nobody here, its window from the meet time`() {
        val initial = ImHere.initial(meet)
        assertEquals(ImHereState.None, initial.state)
        assertFalse(initial.met)
        assertFalse(initial.partnerHere)
        assertEquals(opensAt(meet), initial.opensAt)
        assertEquals(closesAt(meet), initial.closesAt)
    }

    @Test
    fun `the window label is 24-hour, zero-padded, in the phone's zone and no locale's`() {
        assertEquals("18:50", imHereClock(opensAt(meet), berlin))
        assertEquals("19:30", imHereClock(closesAt(meet), berlin))
        assertEquals("09:05", imHereClock(Instant.parse("2026-12-08T08:05:00Z"), berlin))
        assertEquals("00:00", imHereClock(Instant.parse("2026-12-08T23:00:00Z"), berlin))
        assertEquals("From 18:50", ImHereCopy.barBefore(imHereClock(opensAt(meet), berlin)))
        assertEquals(
            "Tap at your meeting point — from 18:50 to 19:30.",
            ImHereCopy.barLine(imHereClock(opensAt(meet), berlin), imHereClock(closesAt(meet), berlin)),
        )
    }

    @Test
    fun `state only moves forward`() {
        assertEquals(ImHereState.You, laterState(ImHereState.None, ImHereState.You))
        assertEquals(ImHereState.You, laterState(ImHereState.You, ImHereState.None))
        assertEquals(ImHereState.Both, laterState(ImHereState.You, ImHereState.Both))
        assertEquals(ImHereState.Both, laterState(ImHereState.Both, ImHereState.You))
        assertEquals(ImHereState.Both, laterState(ImHereState.Both, ImHereState.None))
    }

    @Test
    fun `the footer swaps on the state, never by position`() {
        assertEquals(ImHereFooter.Bar, footerFor(ImHereState.None))
        assertEquals(ImHereFooter.StatusWaiting, footerFor(ImHereState.You))
        assertEquals(ImHereFooter.StatusBoth, footerFor(ImHereState.Both))
    }

    @Test
    fun `minutes vs start are whole minutes, truncated toward zero, negative before`() {
        assertEquals(-10, minutesVsStart(meet, meet.minusSeconds(600)))
        assertEquals(0, minutesVsStart(meet, meet.minusSeconds(59)))
        assertEquals(0, minutesVsStart(meet, meet.plusSeconds(59)))
        assertEquals(1, minutesVsStart(meet, meet.plusSeconds(60)))
        assertEquals(30, minutesVsStart(meet, meet.plusSeconds(30 * 60 + 30)))
    }

    @Test
    fun `a fix older than 30 s is refused, 30 s itself and a stamp ahead are fresh`() {
        val now = 1_000_000_000_000L
        assertTrue(isFresh(now, now))
        assertTrue(isFresh(now - 30_000_000_000L, now))
        assertFalse(isFresh(now - 30_000_000_001L, now))
        assertTrue(isFresh(now + 5_000_000_000L, now))
    }

    @Test
    fun `the Q slot is one per date`() {
        assertEquals("su.imhere.q.d1", bothHereSlot("d1"))
    }

    @Test
    fun `an unknown wire state is none, an unknown window is no window`() {
        assertEquals(ImHereState.Both, ImHereState.fromWire("both"))
        assertEquals(ImHereState.None, ImHereState.fromWire("something_new"))
        assertEquals(ImHereWindow.Closed, ImHereWindow.fromWire("closed"))
        assertEquals(null, ImHereWindow.fromWire("later"))
    }

    // ── the registry ─────────────────────────────────────────────────────────────────────────

    private val enums by lazy {
        Json.parseToJsonElement(File("../../../../design_handoff_showup/tracking/enums.json").readText()).jsonObject
    }

    /** The values of the registry set named [name], in order. */
    private fun values(name: String): List<String> {
        val set = enums["sets"]!!.jsonArray.map { it.jsonObject }.first { it["name"]?.jsonPrimitive?.content == name }
        return set["values"]!!.jsonArray.map { it.jsonPrimitive.content }
    }

    @Test
    fun `the registry is 1_4_44 and the four sets are its own, wrapup nowhere`() {
        assertEquals("1.4.50", enums["registry_version"]!!.jsonPrimitive.content)
        assertEquals(values("arrival_entry"), ImHereEntry.entries.map { it.wire })
        assertEquals(values("arrival_method"), listOf("gps", "scan", "partner"))
        assertEquals(values("arrival_fail_reason"), ImHereFailReason.entries.map { it.wire })
        assertEquals(values("arrival_code_reason"), ImHereCodeReason.entries.map { it.wire })
        assertFalse(ImHereEntry.entries.any { it.wire == "wrapup" })
    }
}
