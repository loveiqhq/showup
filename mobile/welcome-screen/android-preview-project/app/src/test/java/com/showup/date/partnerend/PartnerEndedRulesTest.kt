/*
 * PartnerEndedRulesTest.kt
 * ShowUp · Date 08: each frame draws its own content on ProofOutcome, where Proceed leads, the screen ids, and Date 09's
 * payload (SHOWUP-217)
 */
package com.showup.date.partnerend

import androidx.compose.ui.unit.dp
import com.showup.date.PartnerScreen
import com.showup.date.cancel.RunStyle
import com.showup.date.proof.ProofRows
import com.showup.date.proof.ProofTone
import com.showup.designsystem.Orange
import com.showup.designsystem.Purple
import com.showup.designsystem.SuccessFg
import com.showup.profile.ProfileScreen
import com.showup.welcome.BrandIcon
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class PartnerEndedRulesTest {
    private fun f(s: PartnerScreen, reviews: Boolean) = partnerFrame(s, "Leonie", reviews)
    private val outcomeFrames = PartnerScreen.entries - PartnerScreen.DateTimedOut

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
            listOf("ended_not_confirmed", "ended_didnt_find", "ended_met", "confirmed_you", "ended_uncomfortable", "date_timed_out"),
            PartnerScreen.entries.map { it.wire },
        )
        PartnerScreen.entries.forEach { assertEquals(it, PartnerScreen.fromWire(it.wire)) }
        // The retired 17 Nov values decode to nothing.
        listOf("date_closed_positive", "you_no_showed", "date_ended_discomfort").forEach { assertNull(PartnerScreen.fromWire(it)) }
    }

    @Test
    fun `Date 09's payload is unchanged`() {
        val d = TimedOutPayload
        assertEquals(HeroTone.Lilac, d.tone)
        assertEquals(30.dp, d.heroPadV); assertEquals(24.dp, d.heroPadH)
        assertEquals(18.dp, d.avatarGap); assertEquals(18.dp, d.rowsTop)
        assertEquals(BrandIcon.Clock, d.badgeIcon); assertEquals(15.dp, d.badgeIconSize); assertEquals(2.6f, d.badgeStroke)
        assertEquals(PartnerBadgeTone.Violet, d.badgeTone)
        assertEquals(listOf(BrandIcon.Heart, BrandIcon.Search), d.rowIcons)
        assertEquals(2, d.rows.size); assertEquals(RowAccent.Violet, d.accent)
        assertEquals(d.rowIcons.size, d.rows.size)
        assertEquals(28.dp, PartnerEndedLayout.HeroRadius)
        assertEquals(76.dp, PartnerEndedLayout.AvatarSize)
        assertEquals(30.dp, PartnerEndedLayout.BadgeSize)
        assertEquals(36.dp, PartnerEndedLayout.TileSize)
        assertEquals(12.dp, PartnerEndedLayout.TileRadius)
        assertEquals(10.dp, PartnerEndedLayout.RowGap)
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

    @Test
    fun `the badge disc takes its colour from the tone, one token each`() {
        assertEquals(Orange, partnerBadgeColor(PartnerBadgeTone.Orange))
        assertEquals(SuccessFg, partnerBadgeColor(PartnerBadgeTone.Success))
        assertEquals(Purple, partnerBadgeColor(PartnerBadgeTone.Violet))
    }
}
