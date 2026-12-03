/*
 * ReviewRoutingTest.kt
 * ShowUp · when an end opens Review 01, what the route carries and the once-per-date guards (SHOWUP-203)
 */
package com.showup.review

import com.showup.AppRoute
import com.showup.chat.partnerEndedRoute
import com.showup.date.ActiveDate
import com.showup.date.DateMatch
import com.showup.date.DatePlace
import com.showup.date.EndedOutcome
import com.showup.date.OutcomeReason
import com.showup.date.PartnerScreen
import com.showup.profile.ProfileScreen
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.Instant
import java.time.ZoneId

class ReviewRoutingTest {
    private fun heldDate(id: String, place: String): ActiveDate {
        val meet = Instant.parse("2026-12-02T18:00:00Z")
        return ActiveDate(
            id = id, meetAt = meet, meetDay = "today", unlockAt = meet.minusSeconds(90 * 60), coordinateOpen = false,
            place = DatePlace(place, null), match = DateMatch("u2", "Leonie", 28, null, 1, null, 4),
            motivationYou = null, motivationThem = null, sharedVibes = emptyList(), sharedInterests = emptyList(),
            unread = null, checkedIn = false, chatTutorialSeen = true, arrival = null, endsEnabled = true,
        )
    }

    private fun outcome(
        variant: ReviewVariant? = ReviewVariant.Normal,
        sent: Boolean = false,
        endedByYou: Boolean = true,
        screen: PartnerScreen? = null,
        reason: OutcomeReason = OutcomeReason.Met,
    ) = EndedOutcome(
        "d1", "Leonie", endedByYou, reason = reason, partnerScreen = screen,
        meetAt = Instant.parse("2026-12-02T18:00:00Z"), reviewVariant = variant, reviewSent = sent,
    )

    @Test fun `a normal review that is owed opens the review with the date's own values`() {
        val route = reviewRouteFor(outcome(), null, ProfileScreen.DateScreen)!!
        assertEquals("d1", route.dateId)
        assertEquals("Leonie", route.name)
        assertEquals("met", route.endReason)
        assertEquals("2026-12-02T18:00:00Z", route.meetAt)
        assertEquals("date_screen", route.referrer)
        assertNull(route.place) // an ended outcome carries no place and none was held
    }

    @Test fun `a non-normal, unknown, absent or already sent variant keeps the old behaviour`() {
        assertNull(reviewRouteFor(outcome(variant = ReviewVariant.Unknown), null, null))
        assertNull(reviewRouteFor(outcome(variant = null), null, null))
        assertNull(reviewRouteFor(outcome(sent = true), null, null))
        assertNull(ReviewVariant.fromWire(null))
        assertEquals(ReviewVariant.Unknown, ReviewVariant.fromWire("a_variant_from_next_year"))
    }

    @Test fun `the held date supplies the place only when it is this date`() {
        val date = heldDate("d1", "Cafe Krone")
        assertEquals("Cafe Krone", reviewRouteFor(outcome(), date, null)!!.place)
        assertNull(reviewRouteFor(outcome(), heldDate("other", "Elsewhere"), null)!!.place)
    }

    @Test fun `Date 08 and 09 carry the review and name their own screen as the referrer`() {
        val route = partnerEndedRoute(outcome(endedByYou = false, screen = PartnerScreen.DateClosedPositive), null)
        assertEquals("date_partner_ended_met", route.reviewRoute()!!.referrer)
        val timedOut = partnerEndedRoute(outcome(endedByYou = false, reason = OutcomeReason.TimedOut), null)
        assertEquals("date_timed_out", timedOut.reviewRoute()!!.referrer)
        // Another variant: no review in the route, so Proceed to review does what it always did.
        val claimed = partnerEndedRoute(outcome(variant = ReviewVariant.Unknown, endedByYou = false, screen = PartnerScreen.YouNoShowed), null)
        assertNull(claimed.reviewRoute())
        assertFalse(claimed.review)
        assertNull(partnerEndedRoute(outcome(variant = null, endedByYou = false, screen = PartnerScreen.YouNoShowed), null).reviewRoute())
    }

    @Test fun `the route survives the saved state it rides in`() {
        val route = partnerEndedRoute(outcome(endedByYou = false, screen = PartnerScreen.DateClosedPositive), null)
        val json = Json.encodeToString(AppRoute.PartnerEnded.serializer(), route)
        assertEquals(route, Json.decodeFromString(AppRoute.PartnerEnded.serializer(), json))
    }

    @Test fun `the subject binds the name, the place and the time and falls back to neutral words`() {
        val route = AppRoute.Review("d1", "Leonie", "Cafe Krone", "2026-12-02T18:00:00Z", "met", null)
        val s = reviewSubjectOf(route, 3, ZoneId.of("UTC"), is24h = true)
        assertEquals("Cafe Krone", s.place)
        assertEquals("18:00", s.time)
        assertEquals("3", s.accountId)
        val bare = reviewSubjectOf(route.copy(place = null, meetAt = null), 3, ZoneId.of("UTC"), true)
        assertEquals(PLACE_UNKNOWN, bare.place)
        assertEquals(TIME_UNKNOWN, bare.time)
        assertNull(referrerOf(route))
        assertEquals(ProfileScreen.DateScreen, referrerOf(route.copy(referrer = "date_screen")))
    }

    @Test fun `the ended outcome's own place wins over the held date, which wins over the fallback`() {
        val withPlace = outcome().copy(placeName = "Bar Centrale")
        assertEquals("Bar Centrale", reviewRouteFor(withPlace, heldDate("d1", "Cafe Krone"), null)!!.place)
        assertEquals("Bar Centrale", reviewRouteFor(withPlace, null, null)!!.place)
        assertEquals("Cafe Krone", reviewRouteFor(outcome(), heldDate("d1", "Cafe Krone"), null)!!.place)
        assertEquals("Cafe Krone", reviewRouteFor(outcome().copy(placeName = "  "), heldDate("d1", "Cafe Krone"), null)!!.place)
        // Only when BOTH are absent does the subject read the fallback.
        val bare = reviewRouteFor(outcome(), null, null)!!
        assertNull(bare.place)
        assertEquals(PLACE_UNKNOWN, reviewSubjectOf(bare, 1, ZoneId.of("UTC"), true).place)
        assertEquals("Bar Centrale", reviewSubjectOf(reviewRouteFor(withPlace, null, null)!!, 1, ZoneId.of("UTC"), true).place)
    }

    @Test fun `the meet time comes from the outcome in the device's 12 or 24 hour clock`() {
        val route = reviewRouteFor(outcome(), null, null)!!
        assertEquals("18:00", reviewSubjectOf(route, 1, ZoneId.of("UTC"), true).time)
        assertEquals("6:00 PM", reviewSubjectOf(route, 1, ZoneId.of("UTC"), false).time.replace(' ', ' '))
        assertEquals(TIME_UNKNOWN, reviewSubjectOf(route.copy(meetAt = null), 1, ZoneId.of("UTC"), true).time)
    }

    @Test fun `the review is not blocked by a route another path popped, and a sent one never reopens`() {
        val once = ReviewOnce()
        assertFalse(once.inProgress("d1"))
        assertTrue(once.open("d1"))
        assertTrue(once.open("d1")) // popped elsewhere, read again: it opens again (the host's singleTop dedups a live one)
        assertTrue(once.inProgress("d1"))
        assertTrue(once.landed("d1"))
        assertFalse(once.landed("d1")) // the model's callback and its effect both report
        assertFalse(once.inProgress("d1"))
        assertFalse(once.open("d1")) // sent: never again
        assertTrue(once.open("d2")) // another date is its own
    }

    @Test fun `opening the review marks nothing seen and a successful send marks it once then lands`() {
        val calls = mutableListOf<String>()
        val landing = ReviewLanding(ReviewOnce(), markSeen = { calls += "seen:$it" }, flow11 = { calls += "flow11" })
        assertTrue(landing.open("d1"))
        assertTrue(landing.open("d1"))
        assertEquals(emptyList<String>(), calls) // a re-read or a relaunch before the send returns to the review
        landing.sent("d1")
        assertEquals(listOf("seen:d1", "flow11"), calls) // seen FIRST, then the slot
        landing.sent("d1")
        assertEquals(2, calls.size) // once per date
        assertFalse(landing.open("d1"))
        landing.sent("d2")
        assertEquals(listOf("seen:d1", "flow11", "seen:d2", "flow11"), calls)
    }
}
