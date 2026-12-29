/*
 * PartnerEndedRulesTest.kt
 * ShowUp · Date 08: each frame draws its own content on ProofOutcome, where Proceed leads, the screen ids, and
 * the frames of a date the server closed, Dates 09 and 12 (SHOWUP-217 to 219)
 */
package com.showup.date.partnerend

import androidx.compose.ui.unit.dp
import com.showup.date.EndCase
import com.showup.date.PartnerScreen
import com.showup.date.cancel.RunStyle
import com.showup.date.proof.ProofRows
import com.showup.date.proof.ProofTone
import com.showup.profile.ProfileScreen
import com.showup.welcome.BrandIcon
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class PartnerEndedRulesTest {
    private fun f(s: PartnerScreen, reviews: Boolean) = partnerFrame(s, "Leonie", reviews)
    private val outcomeFrames = PartnerScreen.entries - setOf(PartnerScreen.DateTimedOut, PartnerScreen.DatePartnerAccountGone)

    @Test
    fun `each frame has the tone, badge and hero of the reference`() {
        assertEquals(ProofTone.Blush to BrandIcon.Clock, f(PartnerScreen.EndedNotConfirmed, false).let { it.tone to it.badge })
        assertEquals(ProofTone.Lilac to BrandIcon.Users, f(PartnerScreen.EndedDidntFind, false).let { it.tone to it.badge })
        assertEquals(ProofTone.Lilac to BrandIcon.Check, f(PartnerScreen.EndedMet, false).let { it.tone to it.badge })
        assertEquals(ProofTone.Lilac to BrandIcon.Check, f(PartnerScreen.ConfirmedYou, false).let { it.tone to it.badge })
        assertEquals(ProofTone.Blush to BrandIcon.Hand, f(PartnerScreen.EndedUncomfortable, false).let { it.tone to it.badge })
        // E's hero is padded 22 in the reference, the rest 24.
        assertEquals(22.dp, f(PartnerScreen.EndedUncomfortable, false).heroPadH)
        outcomeFrames.filter { it != PartnerScreen.EndedUncomfortable }.forEach { assertEquals(24.dp, f(it, false).heroPadH) }
    }

    @Test
    fun `every headline has one washed part, a single italic run`() {
        outcomeFrames.forEach { assertEquals("$it", 1, f(it, false).title.count { p -> p.second }) }
    }

    @Test
    fun `A and B rows are the same shipped or not, with Find your next date and the search glyph`() {
        for (reviews in listOf(false, true)) {
            val a = f(PartnerScreen.EndedNotConfirmed, reviews)
            assertEquals(listOf(ProofRows.notConfirmed, ProofRows.searchOpen), a.rows)
            val b = f(PartnerScreen.EndedDidntFind, reviews)
            assertEquals(listOf(ProofRows.confirmed, ProofRows.searchOpen), b.rows)
            listOf(a, b).forEach { assertEquals("Find your next date", it.cta); assertEquals(BrandIcon.Search, it.ctaIcon) }
        }
    }

    @Test
    fun `until flow 10 ships C and D have the one row and every CTA reads Find your next date`() {
        for (s in listOf(PartnerScreen.EndedMet, PartnerScreen.ConfirmedYou)) {
            val shipped = f(s, false)
            assertEquals(listOf(ProofRows.searchOpen), shipped.rows)
            assertEquals("Find your next date", shipped.cta); assertEquals(BrandIcon.Search, shipped.ctaIcon)
        }
        val e = f(PartnerScreen.EndedUncomfortable, false)
        assertEquals(4, e.rows.size)
        assertEquals("Find your next date", e.cta)
    }

    @Test
    fun `with flow 10 C and D have the two review rows and E and C and D read Proceed to review with no icon`() {
        for (s in listOf(PartnerScreen.EndedMet, PartnerScreen.ConfirmedYou)) {
            val frame = f(s, true)
            assertEquals(listOf(BrandIcon.Heart, BrandIcon.Search), frame.rows.map { it.icon })
            assertEquals("Proceed to review", frame.cta); assertNull(frame.ctaIcon)
        }
        assertEquals("Proceed to review", f(PartnerScreen.EndedUncomfortable, true).cta)
        assertNull(f(PartnerScreen.EndedUncomfortable, true).ctaIcon)
    }

    @Test
    fun `E keeps its four rows, the first the green confirmed row, the others orange`() {
        for (reviews in listOf(false, true)) {
            val e = f(PartnerScreen.EndedUncomfortable, reviews)
            assertEquals(listOf(BrandIcon.ShieldCheck, BrandIcon.Hand, BrandIcon.MessageCircle, BrandIcon.ShieldCheck), e.rows.map { it.icon })
            assertEquals(listOf(true, false, false, false), e.rows.map { it.good })
            assertEquals(ProofRows.confirmed, e.rows.first())
            // The reference bolds these runs.
            assertTrue(e.rows[1].runs.any { it.style == RunStyle.Bold && it.text == "Respect is non-negotiable" })
        }
    }

    @Test
    fun `the review route per screen, and Search for everything until flow 10 ships`() {
        assertEquals(PartnerReview.MetReview, partnerReviewRoute(PartnerScreen.EndedMet, metConfirmed = true, reviews = true))
        assertEquals(PartnerReview.DidYouMeet, partnerReviewRoute(PartnerScreen.EndedMet, metConfirmed = false, reviews = true))
        assertEquals(PartnerReview.MetReview, partnerReviewRoute(PartnerScreen.ConfirmedYou, metConfirmed = false, reviews = true))
        assertEquals(PartnerReview.MetReview, partnerReviewRoute(PartnerScreen.ConfirmedYou, metConfirmed = true, reviews = true))
        assertEquals(PartnerReview.TellUsYourSide, partnerReviewRoute(PartnerScreen.EndedUncomfortable, metConfirmed = false, reviews = true))
        assertEquals(PartnerReview.Search, partnerReviewRoute(PartnerScreen.EndedNotConfirmed, metConfirmed = false, reviews = true))
        assertEquals(PartnerReview.Search, partnerReviewRoute(PartnerScreen.EndedDidntFind, metConfirmed = true, reviews = true))
        for (s in PartnerScreen.entries) for (met in listOf(false, true)) {
            assertEquals("$s $met", PartnerReview.Search, partnerReviewRoute(s, met, reviews = false))
        }
        // The default is the shipped switch.
        assertEquals(PartnerReview.Search, partnerReviewRoute(PartnerScreen.EndedMet, true))
    }

    @Test
    fun `each screen reports its own id, and B and D never use A's or C's`() {
        assertEquals(ProfileScreen.DatePartnerEndedNoShow, partnerEndedScreenId(PartnerScreen.EndedNotConfirmed))
        assertEquals(ProfileScreen.DatePartnerEndedDidntFind, partnerEndedScreenId(PartnerScreen.EndedDidntFind))
        assertEquals(ProfileScreen.DatePartnerEndedMet, partnerEndedScreenId(PartnerScreen.EndedMet))
        assertEquals(ProfileScreen.DatePartnerConfirmedYou, partnerEndedScreenId(PartnerScreen.ConfirmedYou))
        assertEquals(ProfileScreen.DatePartnerEndedUncomfortable, partnerEndedScreenId(PartnerScreen.EndedUncomfortable))
        assertEquals(ProfileScreen.DateTimedOut, partnerEndedScreenId(PartnerScreen.DateTimedOut))
        assertEquals("date_partner_account_gone", partnerEndedScreenId(PartnerScreen.DatePartnerAccountGone).screenId)
        assertEquals("Date - Partner account gone", partnerEndedScreenId(PartnerScreen.DatePartnerAccountGone).screenName)
        assertNotEquals(partnerEndedScreenId(PartnerScreen.EndedDidntFind), partnerEndedScreenId(PartnerScreen.EndedNotConfirmed))
        assertNotEquals(partnerEndedScreenId(PartnerScreen.ConfirmedYou), partnerEndedScreenId(PartnerScreen.EndedMet))
        assertEquals(
            listOf("date_partner_ended_no_show", "date_partner_ended_didnt_find", "date_partner_ended_met", "date_partner_confirmed_you", "date_partner_ended_uncomfortable"),
            outcomeFrames.map { partnerEndedScreenId(it).screenId },
        )
    }

    @Test
    fun `the wire values are the server's`() {
        assertEquals(
            listOf("ended_not_confirmed", "ended_didnt_find", "ended_met", "confirmed_you", "ended_uncomfortable", "date_timed_out", "date_partner_account_gone"),
            PartnerScreen.entries.map { it.wire },
        )
        PartnerScreen.entries.forEach { assertEquals(it, PartnerScreen.fromWire(it.wire)) }
        // The retired 17 Nov values decode to nothing.
        listOf("date_closed_positive", "you_no_showed", "date_ended_discomfort").forEach { assertNull(PartnerScreen.fromWire(it)) }
    }

    private fun c(case: EndCase, reviews: Boolean) = closedFrame(case, "Leonie", "19:00", reviews)
    private val REVIEWED = listOf(EndCase.Met, EndCase.Both, EndCase.You)

    @Test
    fun `a closed date has the clock badge, one washed word and hero 24, blush only when it counts against you`() {
        for (reviews in listOf(false, true)) for (case in EndCase.entries) {
            val f = c(case, reviews)
            assertEquals("$case", BrandIcon.Clock, f.badge)
            assertEquals("$case", 24.dp, f.heroPadH)
            assertEquals("$case", if (case == EndCase.Other || case == EndCase.None) ProofTone.Blush else ProofTone.Lilac, f.tone)
            assertEquals("$case", listOf(if (case == EndCase.GoneBeforeMeet) "off." else "ended."), f.title.filter { it.second }.map { it.first })
        }
    }

    @Test
    fun `with flow 10 Date 09 A to C have their rows, icons and tiles, and Proceed to review with no icon`() {
        val icons = mapOf(
            EndCase.Met to listOf(BrandIcon.Heart to true, BrandIcon.Search to false),
            EndCase.Both to listOf(BrandIcon.Heart to false, BrandIcon.Search to false),
            EndCase.You to listOf(BrandIcon.ShieldCheck to true, BrandIcon.Heart to false, BrandIcon.Search to false),
        )
        for ((case, want) in icons) {
            val f = c(case, true)
            assertEquals("$case", want, f.rows.map { it.icon to it.good })
            assertEquals("Proceed to review", f.cta); assertNull(f.ctaIcon)
        }
    }

    @Test
    fun `until flow 10 ships A and B have only Search is open again, C keeps its confirmed row, and the CTA is Find your next date`() {
        assertEquals(listOf(ProofRows.searchOpen), c(EndCase.Met, false).rows)
        assertEquals(listOf(ProofRows.searchOpen), c(EndCase.Both, false).rows)
        assertEquals(listOf(ProofRows.confirmed, ProofRows.searchOpen), c(EndCase.You, false).rows)
        for (case in EndCase.entries) { assertEquals("Find your next date", c(case, false).cta); assertEquals(BrandIcon.Search, c(case, false).ctaIcon) }
    }

    @Test
    fun `D, E and Date 12 never offer a review, and are the same whether or not flow 10 ships`() {
        val rows = mapOf(
            EndCase.GoneBeforeMeet to listOf(ProofRows.doesntCount, ProofRows.searchOpen),
            EndCase.GoneHere to listOf(ProofRows.confirmed, ProofRows.searchOpen),
            EndCase.GoneNotHere to listOf(ProofRows.doesntCount, ProofRows.searchOpen),
        )
        for (case in EndCase.entries - REVIEWED.toSet()) for (reviews in listOf(false, true)) {
            val f = c(case, reviews)
            assertEquals("Find your next date", f.cta); assertEquals(BrandIcon.Search, f.ctaIcon)
            assertEquals("$case", ProofRows.searchOpen, f.rows.last())
            rows[case]?.let { assertEquals("$case", it, f.rows) } ?: assertEquals("$case", BrandIcon.Calendar to false, f.rows.first().let { it.icon to it.good })
            assertEquals(PartnerReview.Search, partnerReviewRoute(case.screen, metConfirmed = true, reviews = reviews, endCase = case))
        }
    }

    @Test
    fun `A opens the met review, B and C Did you meet, and nothing until flow 10 ships`() {
        fun to(case: EndCase, reviews: Boolean) = partnerReviewRoute(case.screen, metConfirmed = false, reviews = reviews, endCase = case)
        assertEquals(PartnerReview.MetReview, to(EndCase.Met, true))
        assertEquals(PartnerReview.DidYouMeet, to(EndCase.Both, true))
        assertEquals(PartnerReview.DidYouMeet, to(EndCase.You, true))
        for (case in EndCase.entries) assertEquals(PartnerReview.Search, to(case, false))
    }

    @Test
    fun `the case wires are the server's, each on its own screen`() {
        assertEquals(
            listOf("met", "both", "you", "other", "none", "gone_before_meet", "gone_here", "gone_not_here"), EndCase.entries.map { it.wire },
        )
        assertEquals(List(5) { PartnerScreen.DateTimedOut } + List(3) { PartnerScreen.DatePartnerAccountGone }, EndCase.entries.map { it.screen })
        assertNull(EndCase.fromWire("something_new")); assertNull(EndCase.fromWire(null))
    }

    @Test
    fun `meetClockOf gives null for none or garbage and the formatted clock for an ISO instant`() {
        val zone = java.time.ZoneId.of("Europe/Berlin")
        assertNull(meetClockOf(null, zone, true))
        assertNull(meetClockOf("not a time", zone, true))
        assertNull(meetClockOf("", zone, false))
        assertEquals("19:00", meetClockOf("2026-11-28T18:00:00Z", zone, true))
        assertEquals("7:00 PM", meetClockOf("2026-11-28T18:00:00Z", zone, false))
    }
}
