/*
 * ReviewRepositoryTest.kt
 * ShowUp · the send over a socket, and the ended payload's review variant read leniently (SHOWUP-203, R5)
 *
 * Bytes cross a socket, served in-process, so the generated client parses and writes them as it will in the app.
 */
package com.showup.review

import com.showup.api.CallFailure
import com.showup.api.InMemoryTokenStore
import com.showup.api.Outcome
import com.showup.api.ShowUpApi
import com.showup.date.DateRead
import com.showup.date.DateRepository
import kotlinx.coroutines.test.runTest
import okhttp3.mockwebserver.MockResponse
import okhttp3.mockwebserver.MockWebServer
import okhttp3.mockwebserver.SocketPolicy
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test

class ReviewRepositoryTest {
    private lateinit var server: MockWebServer
    private lateinit var reviews: ApiReviewRepository
    private lateinit var dates: DateRepository

    private val body = toSubmitBody(
        ReviewAnswers(Attendance.OnTime, Attendance.OnTime).withMetPlace(YesNo.Yes).withMetTime(YesNo.Yes).withVibe(0),
    )!!

    @Before
    fun start() {
        server = MockWebServer()
        server.start()
        val api = ShowUpApi(baseUrl = server.url("/").toString(), tokens = InMemoryTokenStore(access = "t"))
        reviews = ApiReviewRepository(api)
        dates = DateRepository(api)
    }

    @After
    fun stop() {
        runCatching { server.shutdown() }
    }

    private fun json(text: String, code: Int = 200) =
        server.enqueue(MockResponse().setResponseCode(code).setHeader("Content-Type", "application/json").setBody(text))

    private fun refusal(code: String) = "{\"statusCode\":409,\"code\":\"$code\",\"error\":\"$code\",\"message\":\"no\"}"

    @Test
    fun `a send posts the camelCase body to the dates review route`() = runTest {
        json("{\"reviewSent\":true}")
        assertEquals(Outcome.Ok(Unit), reviews.submit("d1", body))
        val request = server.takeRequest()
        assertEquals("POST", request.method)
        assertEquals("/dates/d1/review", request.path)
        val sent = request.body.readUtf8()
        assertTrue(sent, sent.contains("\"selfAttendance\":\"on_time\""))
        assertTrue(sent, sent.contains("\"metAtPlace\":true"))
        assertTrue(sent, sent.contains("\"vibe\":\"see_again\""))
        assertFalse("an unasked key is omitted, never null: $sent", sent.contains("null") || sent.contains("metPlaceText"))
    }

    @Test
    fun `a second send is the same success`() = runTest {
        json("{\"reviewSent\":true}")
        json("{\"reviewSent\":true}")
        assertEquals(Outcome.Ok(Unit), reviews.submit("d1", body))
        assertEquals(Outcome.Ok(Unit), reviews.submit("d1", body))
    }

    @Test
    fun `a 409 that says it was already sent is sent`() = runTest {
        json(refusal("review_already_sent"), 409)
        assertEquals(Outcome.Ok(Unit), reviews.submit("d1", body))
    }

    @Test
    fun `every other refusal and a server error is a failure`() = runTest {
        for (code in listOf("not_on_date", "date_not_ended", "review_not_required", "review_variant_unsupported")) {
            json(refusal(code), 409)
            assertEquals(code, Outcome.Failed(CallFailure.Server), reviews.submit("d1", body))
        }
        json("{}", 404)
        assertEquals(Outcome.Failed(CallFailure.Server), reviews.submit("d1", body))
        json("{}", 500)
        assertEquals(Outcome.Failed(CallFailure.Server), reviews.submit("d1", body))
        json("{}", 400)
        assertEquals(Outcome.Failed(CallFailure.Server), reviews.submit("d1", body))
    }

    @Test
    fun `offline is a network failure`() = runTest {
        server.enqueue(MockResponse().setSocketPolicy(SocketPolicy.DISCONNECT_AT_START))
        assertEquals(Outcome.Failed(CallFailure.Network), reviews.submit("d1", body))
    }

    // ── the variant on the date read ──────────────────────────────────────────────────────────

    private fun ended(extra: String) = json(
        "{\"date\":null,\"ended\":{\"dateId\":\"d1\",\"name\":\"Leonie\",\"endedByYou\":true,\"reason\":\"met\"$extra}}",
    )

    private suspend fun readEnded() =
        ((dates.active("UTC") as Outcome.Ok).value as DateRead.Ended).outcome

    @Test
    fun `a normal variant and reviewSent are read`() = runTest {
        ended(",\"reviewVariant\":\"normal\",\"reviewSent\":false")
        val o = readEnded()
        assertEquals(ReviewVariant.Normal, o.reviewVariant)
        assertFalse(o.reviewSent)
        assertTrue(o.reviewDue)
    }

    @Test
    fun `a sent review is not due`() = runTest {
        ended(",\"reviewVariant\":\"normal\",\"reviewSent\":true")
        assertFalse(readEnded().reviewDue)
    }

    @Test
    fun `no variant is no review`() = runTest {
        ended("")
        val o = readEnded()
        assertNull(o.reviewVariant)
        assertFalse(o.reviewDue)
    }

    @Test
    fun `a variant another ticket builds is not due here`() = runTest {
        ended(",\"reviewVariant\":\"claimed_no_show\",\"reviewSent\":false")
        val o = readEnded()
        assertEquals(ReviewVariant.Unknown, o.reviewVariant)
        assertFalse(o.reviewDue)
    }

    @Test
    fun `a variant this app has never heard of does not fail the read`() = runTest {
        // The generated enum is strict: without the lenient boundary (LenientReviewVariantSerializer) this whole read fails.
        ended(",\"reviewVariant\":\"a_future_variant\",\"reviewSent\":false")
        val o = readEnded()
        assertEquals("Leonie", o.name)
        assertEquals(ReviewVariant.Unknown, o.reviewVariant)
        assertFalse(o.reviewDue)
    }
}
