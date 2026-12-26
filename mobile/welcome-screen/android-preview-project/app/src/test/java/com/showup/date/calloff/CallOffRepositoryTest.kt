/*
 * CallOffRepositoryTest.kt
 * ShowUp · the call-off, answer, Match again and card-cancel calls: what is sent, what comes back, how a refusal reads (SHOWUP-215)
 *
 * Bytes cross a socket, served in-process, so the generated client parses them as it will in the app.
 */
package com.showup.date.calloff

import com.showup.api.CallFailure
import com.showup.api.InMemoryTokenStore
import com.showup.api.ShowUpApi
import com.showup.date.ApiCancelStore
import com.showup.date.CallOffStatus
import com.showup.date.CancelResult
import com.showup.date.MatchAnswer
import com.showup.date.OutcomeReason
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

class CallOffRepositoryTest {
    private lateinit var server: MockWebServer
    private lateinit var calls: ApiCallOffStore
    private lateinit var cancels: ApiCancelStore

    @Before
    fun start() {
        server = MockWebServer()
        server.start()
        val api = ShowUpApi(baseUrl = server.url("/").toString(), tokens = InMemoryTokenStore(access = "t"))
        calls = ApiCallOffStore(api)
        cancels = ApiCancelStore(api)
    }

    @After
    fun stop() {
        runCatching { server.shutdown() }
    }

    private fun json(body: String, code: Int = 200) =
        server.enqueue(MockResponse().setResponseCode(code).setHeader("Content-Type", "application/json").setBody(body))

    private fun refusal(code: String, status: Int = 409) = json("{\"statusCode\":$status,\"code\":\"$code\",\"error\":\"$code\",\"message\":\"no\"}", status)

    private val callOff = "{\"requestedByYou\":true,\"status\":\"open\",\"sentAt\":\"2026-11-03T16:39:00.000Z\",\"deadline\":\"2026-11-03T18:00:00.000Z\",\"answeredAt\":null}"
    private val ended = "{\"dateId\":\"d1\",\"name\":\"Leonie\",\"endedByYou\":false,\"reason\":\"called_off\",\"youWereHere\":true}"

    @Test
    fun `a request posts to the call-off route and reads the open request`() = runTest {
        json(callOff)
        val result = calls.request("d1") as CallOffResult.Request
        assertTrue(result.callOff.requestedByYou)
        assertEquals(CallOffStatus.Open, result.callOff.status)
        assertEquals(Instant.parse("2026-11-03T18:00:00Z"), result.callOff.deadline)
        val request = server.takeRequest()
        assertEquals("POST", request.method)
        assertEquals("/dates/d1/call-off", request.path)
    }

    @Test
    fun `an answer sends the answer and the entry by wire value, and reads kept or the end`() = runTest {
        json("{\"callOff\":${callOff.replace("open", "kept")}}")
        val kept = calls.answer("d1", CallOffAnswerKind.Keep, AnswerEntry.Chat) as CallOffResult.Request
        assertEquals(CallOffStatus.Kept, kept.callOff.status)
        val first = server.takeRequest()
        assertEquals("/dates/d1/call-off/answer", first.path)
        val body = first.body.readUtf8()
        assertTrue(body, body.contains("\"answer\":\"keep\"") && body.contains("\"entry\":\"chat\""))
        json("{\"ended\":$ended}")
        val agreed = calls.answer("d1", CallOffAnswerKind.Agree, AnswerEntry.DateScreen) as CallOffResult.Ended
        assertEquals(OutcomeReason.CalledOff, agreed.outcome.reason)
        assertTrue(agreed.outcome.youWereHere)
        val second = server.takeRequest().body.readUtf8()
        assertTrue(second, second.contains("\"answer\":\"agree\"") && second.contains("\"entry\":\"date_screen\""))
    }

    @Test
    fun `a 409 and a 404 are refusals (a 409 carries its code, a 404 reads as not found), never failures`() = runTest {
        for (code in listOf("call_off_exists", "call_off_closed", "call_off_not_sender", "date_not_active")) {
            refusal(code)
            assertEquals(CallOffResult.Refused(code), calls.request("d1"))
        }
        refusal("call_off_not_found", 404)
        assertEquals(CallOffResult.Refused(com.showup.date.REFUSED_NOT_FOUND), calls.answer("d1", CallOffAnswerKind.Agree, AnswerEntry.Chat))
    }

    @Test
    fun `a 500 is a Server failure and a dead socket a Network one`() = runTest {
        json("{\"statusCode\":500}", 500)
        assertEquals(CallOffResult.Failed(CallFailure.Server), calls.request("d1"))
        server.shutdown()
        assertEquals(CallOffResult.Failed(CallFailure.Network), calls.request("d1"))
    }

    @Test
    fun `Match again sends yes or no by wire value and is true only when stored`() = runTest {
        server.enqueue(MockResponse().setResponseCode(204))
        assertTrue(calls.matchAgain("d1", MatchAnswer.Yes))
        val yes = server.takeRequest()
        assertEquals("/dates/d1/match-again", yes.path)
        assertEquals("{\"answer\":\"yes\"}", yes.body.readUtf8())
        server.enqueue(MockResponse().setResponseCode(204))
        assertTrue(calls.matchAgain("d1", MatchAnswer.No))
        assertEquals("{\"answer\":\"no\"}", server.takeRequest().body.readUtf8())
        refusal("match_again_closed")
        assertFalse(calls.matchAgain("d1", MatchAnswer.Yes))
        json("{\"statusCode\":500}", 500)
        assertFalse(calls.matchAgain("d1", MatchAnswer.Yes))
    }

    @Test
    fun `Cancel my date from the card sends entry calloff_card with the own message, and maps the refusals`() = runTest {
        json("{\"dateId\":\"d1\",\"name\":\"Leonie\",\"endedByYou\":true,\"reason\":\"cancelled\"}")
        val done = cancels.cancelFromCallOff("d1", "I can't make it tonight, so sorry.") as CancelResult.Cancelled
        assertEquals(OutcomeReason.Cancelled, done.outcome.reason)
        val sent = server.takeRequest()
        assertEquals("/dates/d1/cancel", sent.path)
        val body = sent.body.readUtf8()
        assertTrue(body, body.contains("\"entry\":\"calloff_card\"") && body.contains("I can't make it tonight, so sorry."))
        refusal("call_off_answered")
        assertEquals(CancelResult.Refused("call_off_answered"), cancels.cancelFromCallOff("d1", "x"))
        refusal("date_not_found", 404)
        assertEquals(CancelResult.Refused(com.showup.date.REFUSED_NOT_FOUND), cancels.cancelFromCallOff("d1", "x"))
        json("{\"statusCode\":500}", 500)
        assertEquals(CancelResult.Failed(CallFailure.Server), cancels.cancelFromCallOff("d1", "x"))
    }
}
