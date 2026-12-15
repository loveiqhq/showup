/*
 * ImHereRepositoryTest.kt
 * ShowUp · what the four I'm here routes answer and how the app reads them, and the 5 s ticker (SHOWUP-211)
 *
 * Every assertion is made against bytes that crossed a socket, served in-process: the generated client parses them
 * exactly as it will in the app.
 */
package com.showup.imhere

import com.showup.api.CallFailure
import com.showup.api.InMemoryTokenStore
import com.showup.api.ShowUpApi
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.advanceTimeBy
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import okhttp3.mockwebserver.MockResponse
import okhttp3.mockwebserver.MockWebServer
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import java.time.Instant

class ImHereRepositoryTest {
    private lateinit var server: MockWebServer
    private lateinit var store: ApiImHereStore
    private val id = "0b7d4a1e-2c3f-4e5a-8b6c-7d8e9f0a1b2c"
    private val fix = LocationFix(52.5186, 13.3761, 12.5)
    private val tapAt = Instant.parse("2026-12-08T17:55:30Z")

    @Before
    fun start() {
        server = MockWebServer()
        server.start()
        store = ApiImHereStore(ShowUpApi(baseUrl = server.url("/").toString(), tokens = InMemoryTokenStore(access = "t")))
    }

    @After
    fun stop() {
        runCatching { server.shutdown() }
    }

    private fun json(body: String, code: Int = 200) =
        server.enqueue(MockResponse().setResponseCode(code).setHeader("Content-Type", "application/json").setBody(body))

    private fun block(state: String = "you", met: Boolean = false, partnerHereAt: String? = null, ice: String? = null) =
        """{"state":"$state","met":$met,"window":"open","opensAt":"2026-12-08T17:50:00.000Z",
           "closesAt":"2026-12-08T18:30:00.000Z","partnerHere":${partnerHereAt != null},
           "partnerHereAt":${partnerHereAt?.let { "\"$it\"" } ?: "null"},"iceBreakerId":${ice?.let { "\"$it\"" } ?: "null"}}"""

    private fun refusal(code: String) = json("""{"statusCode":409,"code":"$code","error":"$code","message":"x"}""", 409)

    @Test
    fun `a tap posts the fix, the entry, the phone's clock and the tap id, and answers the block`() = runTest {
        json(block())
        val answer = store.tap("d1", fix, ImHereEntry.CoordinateCard, tapAt, id)
        assertEquals(
            ImHereResult.Stored(
                ImHere(
                    ImHereState.You, false, ImHereWindow.Open, Instant.parse("2026-12-08T17:50:00Z"),
                    Instant.parse("2026-12-08T18:30:00Z"), false, null, null,
                ),
            ),
            answer,
        )
        val request = server.takeRequest()
        assertEquals("POST", request.method)
        assertEquals("/dates/d1/im-here", request.path)
        val body = request.body.readUtf8()
        assertTrue(body, body.contains("\"entry\":\"coordinate_card\""))
        assertTrue(body, body.contains("\"clientId\":\"$id\""))
        assertTrue(body, body.contains("\"clientTime\":\"2026-12-08T17:55:30Z\""))
        assertTrue(body, body.contains("\"latitude\":52.5186"))
        assertTrue(body, body.contains("\"longitude\":13.3761"))
        assertTrue(body, body.contains("\"accuracyM\":12.5"))
    }

    @Test
    fun `a fix with no accuracy sends none`() = runTest {
        json(block())
        store.tap("d1", LocationFix(1.0, 2.0, null), ImHereEntry.DateScreen, tapAt, id)
        assertFalse(server.takeRequest().body.readUtf8().contains("accuracyM"))
    }

    @Test
    fun `each refusal code is read from the 409 body`() = runTest {
        for (r in ImHereRefusal.entries.filter { it != ImHereRefusal.Unknown }) {
            refusal(r.wire)
            assertEquals(ImHereResult.Refused(r), store.tap("d1", fix, ImHereEntry.DateScreen, tapAt, id))
        }
        refusal("something_new")
        assertEquals(ImHereResult.Refused(ImHereRefusal.Unknown), store.tap("d1", fix, ImHereEntry.DateScreen, tapAt, id))
    }

    @Test
    fun `404 and 403 are not active, 400 and 500 not saved, no answer a network failure`() = runTest {
        json("""{"statusCode":404}""", 404)
        assertEquals(ImHereResult.Refused(ImHereRefusal.NotActive), store.tap("d1", fix, ImHereEntry.DateScreen, tapAt, id))
        json("""{"statusCode":403}""", 403)
        assertEquals(ImHereResult.Refused(ImHereRefusal.NotActive), store.confirmPartner("d1"))
        json("""{"statusCode":400}""", 400)
        assertEquals(ImHereResult.Failed(CallFailure.Server), store.tap("d1", fix, ImHereEntry.DateScreen, tapAt, id))
        json("""{"statusCode":500}""", 500)
        assertEquals(ImHereResult.Failed(CallFailure.Server), store.tap("d1", fix, ImHereEntry.DateScreen, tapAt, id))
        server.shutdown()
        assertEquals(ImHereResult.Failed(CallFailure.Network), store.tap("d1", fix, ImHereEntry.DateScreen, tapAt, id))
    }

    @Test
    fun `the code is read whole and its expiry parsed`() = runTest {
        val token = "A".repeat(71)
        json("""{"code":"$token","expiresAt":"2026-12-08T20:00:00.000Z"}""")
        assertEquals(CodeResult.Issued(token, Instant.parse("2026-12-08T20:00:00Z")), store.code("d1"))
        val request = server.takeRequest()
        assertEquals("GET", request.method)
        assertEquals("/dates/d1/im-here/code", request.path)
        refusal("outside_window")
        assertEquals(CodeResult.Refused(ImHereRefusal.OutsideWindow), store.code("d1"))
        json("""{"statusCode":500}""", 500)
        assertEquals(CodeResult.Failed(CallFailure.Server), store.code("d1"))
        server.shutdown()
        assertEquals(CodeResult.Failed(CallFailure.Network), store.code("d1"))
    }

    @Test
    fun `a scan posts the code exactly as read and answers both and met`() = runTest {
        json(block(state = "both", met = true, partnerHereAt = "2026-12-08T17:58:00.000Z", ice = "ib_007"))
        val answer = store.scan("d1", "the-code_as-read")
        val imHere = (answer as ImHereResult.Stored).imHere
        assertEquals(ImHereState.Both, imHere.state)
        assertTrue(imHere.met)
        assertEquals(Instant.parse("2026-12-08T17:58:00Z"), imHere.partnerHereAt)
        assertEquals("ib_007", imHere.iceBreakerId)
        val request = server.takeRequest()
        assertEquals("/dates/d1/im-here/scan", request.path)
        assertEquals("""{"code":"the-code_as-read"}""", request.body.readUtf8())
    }

    @Test
    fun `a scan the server cannot read (400) is a bad code, and bad_code is too`() = runTest {
        json("""{"statusCode":400}""", 400)
        assertEquals(ImHereResult.Refused(ImHereRefusal.BadCode), store.scan("d1", "x"))
        refusal("bad_code")
        assertEquals(ImHereResult.Refused(ImHereRefusal.BadCode), store.scan("d1", "x"))
    }

    @Test
    fun `the partner confirm posts with no body and answers the block`() = runTest {
        json(block(state = "both", met = true, partnerHereAt = "2026-12-08T18:01:00.000Z"))
        assertTrue(store.confirmPartner("d1") is ImHereResult.Stored)
        val request = server.takeRequest()
        assertEquals("POST", request.method)
        assertEquals("/dates/d1/im-here/partner", request.path)
        refusal("not_yet_here")
        assertEquals(ImHereResult.Refused(ImHereRefusal.NotYetHere), store.confirmPartner("d1"))
    }

    // ── the 5 s ticker ───────────────────────────────────────────────────────────────────────

    @OptIn(ExperimentalCoroutinesApi::class)
    @Test
    fun `the ticker runs every 5 s while started, once however often started, and not after stop`() = runTest {
        var ticks = 0
        val ticker = RefreshTicker { ticks++ }
        assertFalse(ticker.running)
        ticker.start(backgroundScope)
        ticker.start(backgroundScope)
        assertTrue(ticker.running)
        runCurrent()
        assertEquals("nothing at once: the screen has just read", 0, ticks)
        advanceTimeBy(4_999); runCurrent()
        assertEquals(0, ticks)
        advanceTimeBy(1); runCurrent()
        assertEquals(1, ticks)
        advanceTimeBy(10_000); runCurrent()
        assertEquals(3, ticks)
        ticker.stop()
        assertFalse(ticker.running)
        advanceTimeBy(60_000); runCurrent()
        assertEquals(3, ticks)
    }
}
