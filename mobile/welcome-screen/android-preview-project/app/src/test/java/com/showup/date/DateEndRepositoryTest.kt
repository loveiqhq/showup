/*
 * DateEndRepositoryTest.kt
 * ShowUp · the end, Stay for now and cancel calls, and the ended payload they and `GET /me/date` share (SHOWUP-197, 214)
 *
 * Bytes cross a socket, served in-process, so the generated client parses them as it will in the app.
 */
package com.showup.date

import com.showup.api.CallFailure
import com.showup.api.InMemoryTokenStore
import com.showup.api.Outcome
import com.showup.api.ShowUpApi
import kotlinx.coroutines.test.runTest
import okhttp3.mockwebserver.MockResponse
import okhttp3.mockwebserver.MockWebServer
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test

class DateEndRepositoryTest {
    private lateinit var server: MockWebServer
    private lateinit var ends: ApiDateEndStore
    private lateinit var cancels: ApiCancelStore
    private lateinit var dates: DateRepository

    @Before
    fun start() {
        server = MockWebServer()
        server.start()
        val api = ShowUpApi(baseUrl = server.url("/").toString(), tokens = InMemoryTokenStore(access = "t"))
        ends = ApiDateEndStore(api)
        cancels = ApiCancelStore(api)
        dates = DateRepository(api)
    }

    @After
    fun stop() {
        runCatching { server.shutdown() }
    }

    private fun json(body: String, code: Int = 200) =
        server.enqueue(MockResponse().setResponseCode(code).setHeader("Content-Type", "application/json").setBody(body))

    private fun outcome(reason: String, screen: String? = null): String {
        val extra = screen?.let { ",\"partnerScreen\":\"$it\"" }.orEmpty()
        return "{\"dateId\":\"d1\",\"name\":\"Leonie\",\"endedByYou\":true,\"reason\":\"$reason\"$extra}"
    }

    private fun refusal(code: String) =
        "{\"statusCode\":409,\"code\":\"$code\",\"error\":\"$code\",\"message\":\"no\"}"

    @Test
    fun `an end sends its reason and entry by wire value and reads the outcome`() = runTest {
        json(outcome("partner_no_show", "ended_not_confirmed"))
        val result = ends.end("d1", EndReason.PartnerNoShow, EndEntry.Report)
        val ended = (result as EndDateResult.Ended).outcome
        assertEquals(OutcomeReason.PartnerNoShow, ended.reason)
        assertEquals(PartnerScreen.EndedNotConfirmed, ended.partnerScreen)
        assertEquals("Leonie", ended.name)
        val request = server.takeRequest()
        assertEquals("/dates/d1/end", request.path)
        val body = request.body.readUtf8()
        assertTrue(body, body.contains("\"reason\":\"partner_no_show\""))
        assertTrue(body, body.contains("\"entry\":\"report\""))
    }

    @Test
    fun `every end reason and entry has the servers wire value`() {
        assertEquals(listOf("met", "partner_no_show", "uncomfortable"), EndReason.entries.map { it.wire })
        assertEquals(listOf("end_date_bar", "report"), EndEntry.entries.map { it.wire })
    }

    @Test
    fun `an end refused with 409 carries the servers code`() = runTest {
        for (code in listOf("date_not_active", "not_checked_in", "before_meet", "before_no_show_time", "met_for_a_fact")) {
            json(refusal(code), 409)
            assertEquals(EndDateResult.Refused(code), ends.end("d1", EndReason.Met, EndEntry.EndDateBar))
        }
    }

    @Test
    fun `an end with the switch off is a refusal, not a failure`() = runTest {
        json("{\"statusCode\":404,\"message\":\"Not Found\"}", 404)
        assertEquals(EndDateResult.Refused(REFUSED_NOT_FOUND), ends.end("d1", EndReason.Met, EndEntry.EndDateBar))
    }

    @Test
    fun `an end that fails is the servers, and a dead network is the networks`() = runTest {
        json("{}", 500)
        assertEquals(EndDateResult.Failed(CallFailure.Server), ends.end("d1", EndReason.Met, EndEntry.EndDateBar))
        server.shutdown()
        assertEquals(EndDateResult.Failed(CallFailure.Network), ends.end("d1", EndReason.Met, EndEntry.EndDateBar))
    }

    @Test
    fun `Stay for now posts the discomfort flag and reports whether it landed`() = runTest {
        server.enqueue(MockResponse().setResponseCode(204))
        assertEquals(true, ends.flagDiscomfort("d1").getOrNull())
        assertEquals("/dates/d1/discomfort", server.takeRequest().path)
        json("{}", 500)
        assertEquals(false, ends.flagDiscomfort("d1").getOrNull())
    }

    @Test
    fun `a cancel posts the message with its entry and reads the outcome`() = runTest {
        json(outcome("cancelled"))
        val cancelled = (cancels.cancel("d1", "I'm so sorry, something came up.") as CancelResult.Cancelled).outcome
        assertEquals(OutcomeReason.Cancelled, cancelled.reason)
        val request = server.takeRequest()
        assertEquals("/dates/d1/cancel", request.path)
        val body = request.body.readUtf8()
        assertTrue(body, body.contains("\"message\":\"I'm so sorry, something came up.\""))
        assertTrue(body, body.contains("\"entry\":\"cancel_link\""))
    }

    @Test
    fun `the cancel message goes out as typed, untrimmed`() = runTest {
        json(outcome("cancelled"))
        cancels.cancel("d1", "  twenty characters or more here  ")
        assertTrue(server.takeRequest().body.readUtf8().contains("\"message\":\"  twenty characters or more here  \""))
    }

    @Test
    fun `an ended cancel carries the message and whether you were here`() = runTest {
        json("{\"date\":null,\"ended\":{\"dateId\":\"d1\",\"name\":\"Leonie\",\"endedByYou\":false,\"reason\":\"cancelled\",\"cancelMessage\":\"Sorry\",\"youWereHere\":true}}")
        val o = ((dates.active("Europe/Berlin") as Outcome.Ok<DateRead>).value as DateRead.Ended).outcome
        assertEquals("Sorry", o.cancelMessage)
        assertTrue(o.youWereHere)
    }

    @Test
    fun `an ended cancel without a message or the flag reads as none and false`() = runTest {
        val o = readEnded("cancelled", null)
        assertNull(o.cancelMessage)
        assertFalse(o.youWereHere)
    }

    @Test
    fun `a cancel refused with 409 carries the code, 404 is the switch, the rest fail`() = runTest {
        val msg = "I'm so sorry, something came up."
        for (code in listOf("date_not_active", "checked_in", "cancel_link_gone")) {
            json(refusal(code), 409)
            assertEquals(CancelResult.Refused(code), cancels.cancel("d1", msg))
        }
        json("{}", 404)
        assertEquals(CancelResult.Refused(REFUSED_NOT_FOUND), cancels.cancel("d1", msg))
        json("{}", 500)
        assertEquals(CancelResult.Failed(CallFailure.Server), cancels.cancel("d1", msg))
        server.shutdown()
        assertEquals(CancelResult.Failed(CallFailure.Network), cancels.cancel("d1", msg))
    }

    private suspend fun readEnded(reason: String, screen: String?): EndedOutcome {
        val extra = screen?.let { ",\"partnerScreen\":\"$it\"" }.orEmpty()
        json("{\"date\":null,\"ended\":{\"dateId\":\"d1\",\"name\":\"Leonie\",\"endedByYou\":false,\"reason\":\"$reason\"$extra}}")
        return ((dates.active("Europe/Berlin") as Outcome.Ok<DateRead>).value as DateRead.Ended).outcome
    }

    @Test
    fun `the ended object maps every reason and the matchs screen`() = runTest {
        val screens = mapOf(
            "met" to "ended_met",
            "partner_no_show" to "ended_not_confirmed",
            "uncomfortable" to "ended_uncomfortable",
        )
        val expected = mapOf(
            "chat" to OutcomeReason.Chat,
            "cancelled" to OutcomeReason.Cancelled,
            "met" to OutcomeReason.Met,
            "partner_no_show" to OutcomeReason.PartnerNoShow,
            "uncomfortable" to OutcomeReason.Uncomfortable,
        )
        for ((wire, reason) in expected) {
            val screen = screens[wire]
            val ended = readEnded(wire, screen)
            assertEquals(wire, reason, ended.reason)
            assertEquals(wire, screen?.let { PartnerScreen.fromWire(it) }, ended.partnerScreen)
        }
    }

    @Test
    fun `all seven partner screens decode through the DTO and the met flag reaches the route`() = runTest {
        val wires = listOf(
            "ended_not_confirmed" to PartnerScreen.EndedNotConfirmed, "ended_didnt_find" to PartnerScreen.EndedDidntFind,
            "ended_met" to PartnerScreen.EndedMet, "confirmed_you" to PartnerScreen.ConfirmedYou,
            "ended_uncomfortable" to PartnerScreen.EndedUncomfortable, "date_timed_out" to PartnerScreen.DateTimedOut,
            "date_partner_account_gone" to PartnerScreen.DatePartnerAccountGone,
        )
        assertEquals(PartnerScreen.entries.size, wires.size)
        for ((wire, screen) in wires) {
            json("{\"date\":null,\"ended\":{\"dateId\":\"d1\",\"name\":\"Leonie\",\"endedByYou\":false,\"reason\":\"met\",\"partnerScreen\":\"$wire\"}}")
            val ended = ((dates.active("Europe/Berlin") as Outcome.Ok<DateRead>).value as DateRead.Ended).outcome
            assertEquals(wire, screen, ended.partnerScreen)
            assertEquals("no flag from an older server is false", false, ended.metConfirmed)
        }
        json("{\"date\":null,\"ended\":{\"dateId\":\"d1\",\"name\":\"Leonie\",\"endedByYou\":false,\"reason\":\"met\",\"partnerScreen\":\"ended_met\",\"metConfirmed\":true}}")
        val ended = ((dates.active("Europe/Berlin") as Outcome.Ok<DateRead>).value as DateRead.Ended).outcome
        assertTrue(ended.metConfirmed)
        assertTrue("the route carries it", com.showup.chat.partnerEndedRoute(ended, null).metConfirmed)
    }

    @Test
    fun `a date the server closed decodes its reason and case through the DTO, and none is null`() = runTest {
        for (case in EndCase.entries) {
            val reason = if (case.screen == PartnerScreen.DateTimedOut) OutcomeReason.TimedOut else OutcomeReason.AccountGone
            json("{\"date\":null,\"ended\":{\"dateId\":\"d1\",\"name\":\"Leonie\",\"endedByYou\":false,\"reason\":\"${reason.wire}\",\"partnerScreen\":\"${case.screen.wire}\",\"endCase\":\"${case.wire}\",\"reviewPending\":false}}")
            val ended = ((dates.active("Europe/Berlin") as Outcome.Ok<DateRead>).value as DateRead.Ended).outcome
            assertEquals(reason, ended.reason)
            assertEquals(case, ended.endCase)
        }
        json("{\"date\":null,\"ended\":{\"dateId\":\"d1\",\"name\":\"Leonie\",\"endedByYou\":false,\"reason\":\"timed_out\"}}")
        assertEquals(null, ((dates.active("Europe/Berlin") as Outcome.Ok<DateRead>).value as DateRead.Ended).outcome.endCase)
    }

    @Test
    fun `an ended reason from an older server, or none, reads as Chat`() {
        assertEquals(OutcomeReason.Chat, OutcomeReason.fromWire(null))
        assertEquals(OutcomeReason.Chat, OutcomeReason.fromWire("something_new"))
    }

    @Test
    fun `an active date carries the ends switch from the server`() = runTest {
        json(
            "{\"date\":{\"id\":\"d1\",\"meetAt\":\"2026-11-03T18:00:00.000Z\",\"meetDay\":\"today\"," +
                "\"unlockAt\":\"2026-11-03T16:30:00.000Z\",\"coordinateOpen\":false,\"place\":null," +
                "\"match\":{\"userId\":\"u2\",\"name\":\"Leonie\",\"age\":null,\"district\":null,\"distanceKm\":null,\"photoUrl\":null,\"attendedCount\":0,\"showUp\":{\"confirmed\":0,\"counted\":0}}," +
                "\"motivations\":{\"you\":null,\"them\":null},\"sharedVibes\":[],\"sharedInterests\":[],\"unread\":null," +
                "\"imHere\":{\"state\":\"none\",\"met\":false,\"window\":\"before\",\"opensAt\":\"2026-11-03T17:50:00.000Z\",\"closesAt\":\"2026-11-03T18:30:00.000Z\",\"partnerHere\":false,\"partnerHereAt\":null,\"iceBreakerId\":null},\"chatTutorialSeen\":true,\"endsEnabled\":true,\"changeAllowed\":false,\"cancelLinkGone\":false,\"cancelLinkGoneCause\":null},\"ended\":null}",
        )
        val date = ((dates.active("Europe/Berlin") as Outcome.Ok<DateRead>).value as DateRead.Active).date
        assertEquals(true, date.endsEnabled)
    }

    @Test
    fun `an outcome with cancelEntry calloff_expired decodes, and called_off reads as the reason (SHOWUP-215)`() = runTest {
        json("{\"dateId\":\"d1\",\"name\":\"Leonie\",\"endedByYou\":true,\"reason\":\"cancelled\",\"cancelEntry\":\"calloff_expired\"}")
        val expired = (cancels.cancel("d1", "I can't make it tonight, so sorry about that.") as CancelResult.Cancelled).outcome
        assertEquals(CancelOrigin.CallOffExpired, expired.cancelEntry)
        json("{\"date\":null,\"ended\":{\"dateId\":\"d1\",\"name\":\"Leonie\",\"endedByYou\":false,\"reason\":\"called_off\",\"youWereHere\":true,\"matchAgain\":\"yes\"}}")
        val read = (dates.active("Europe/Berlin") as Outcome.Ok).value as DateRead.Ended
        assertEquals(OutcomeReason.CalledOff, read.outcome.reason)
        assertTrue(read.outcome.youWereHere)
        assertEquals(MatchAnswer.Yes, read.outcome.matchAgain)
    }
}
