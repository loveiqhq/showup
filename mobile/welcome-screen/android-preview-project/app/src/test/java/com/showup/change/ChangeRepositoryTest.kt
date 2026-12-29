/*
 * ChangeRepositoryTest.kt
 * ShowUp · what Date 05's routes answer and how the app reads them (SHOWUP-196)
 *
 * Every assertion is made against bytes that crossed a socket, served in-process: the generated client
 * parses them exactly as it will in the app, so a regenerated contract that renames a field fails here.
 */
package com.showup.change

import com.showup.api.CallFailure
import com.showup.api.InMemoryTokenStore
import com.showup.api.Outcome
import com.showup.api.ShowUpApi
import com.showup.date.DateRead
import com.showup.date.DateRepository
import kotlinx.coroutines.test.runTest
import okhttp3.mockwebserver.MockResponse
import okhttp3.mockwebserver.MockWebServer
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import java.time.Instant

/** The JSON body that crossed the socket. (`org.json` is stubbed on the JVM, so it reads nothing here.) */
private fun String.body(): JsonObject = Json.parseToJsonElement(this).jsonObject
private fun JsonObject.str(key: String) = getValue(key).jsonPrimitive.content

class ChangeRepositoryTest {
    private lateinit var server: MockWebServer
    private lateinit var api: ShowUpApi
    private lateinit var store: ApiChangeStore

    @Before
    fun start() {
        server = MockWebServer()
        server.start()
        api = ShowUpApi(baseUrl = server.url("/").toString(), tokens = InMemoryTokenStore(access = "t"))
        store = ApiChangeStore(api)
    }

    @After
    fun stop() {
        runCatching { server.shutdown() }
    }

    private fun json(body: String, code: Int = 200) =
        server.enqueue(MockResponse().setResponseCode(code).setHeader("Content-Type", "application/json").setBody(body))

    private val sid = "11111111-1111-4111-8111-111111111111"
    private val suggestion = """{"id":"$sid","kind":"time","byYou":true,"time":"2026-11-17T18:30:00.000Z",
        "wasTime":"2026-11-17T18:00:00.000Z","wasPlace":{"name":"Cafe Krone"},"deadline":"2026-11-17T17:15:00.000Z",
        "createdAt":"2026-11-17T15:00:00.000Z","status":"pending"}"""

    @Test
    fun `suggest sends the time, the entry, the same clientId and the zone, and no answersId`() = runTest {
        json(suggestion, code = 201)
        val id = "22222222-2222-4222-8222-222222222222"
        val sent = store.suggest("d1", SuggestRequest(Instant.parse("2026-11-17T18:30:00Z"), ChangeEntry.ChatChip, id, "Europe/Berlin"))
        val result = (sent as SuggestResult.Sent).suggestion
        assertEquals(sid, result.id)
        assertEquals(ChangeKind.Time, result.kind)
        assertEquals(Instant.parse("2026-11-17T18:30:00Z"), result.time)
        assertEquals("Cafe Krone", result.wasPlaceName)
        assertEquals(ChangeStatus.Pending, result.status)

        val request = server.takeRequest()
        assertEquals("/dates/d1/suggestions", request.path)
        val body = request.body.readUtf8().body()
        assertEquals("time", body.str("kind"))
        assertEquals("chat_chip", body.str("entry"))
        assertEquals(id, body.str("clientId"))
        assertEquals("Europe/Berlin", body.str("tz"))
        assertTrue(body.str("time").startsWith("2026-11-17T18:30"))
        assertTrue("placeId" !in body && "fromSearch" !in body)
        assertNull(body["answersId"]?.jsonPrimitive?.contentOrNull)
    }

    @Test
    fun `a counter names the suggestion it answers`() = runTest {
        json(suggestion, code = 201)
        store.suggest("d1", timeRequest.copy(entry = ChangeEntry.CounterThread, answersId = sid))
        val body = server.takeRequest().body.readUtf8().body()
        assertEquals("counter_thread", body.str("entry"))
        assertEquals(sid, body.str("answersId"))
    }

    private val timeRequest = SuggestRequest(Instant.parse("2026-11-17T18:30:00Z"), ChangeEntry.ChatChip, "22222222-2222-4222-8222-222222222222", "UTC")

    @Test
    fun `a 409 is stale, not a failure the person can retry`() = runTest {
        json("""{"message":"past the cutoff"}""", code = 409)
        assertEquals(SuggestResult.Stale, store.suggest("d1", timeRequest))
    }

    @Test
    fun `a 503, a 500 and a dropped connection are failures, which K shows`() = runTest {
        json("""{"message":"down"}""", code = 503)
        assertEquals(SuggestResult.Failed(CallFailure.Server), store.suggest("d1", timeRequest))
        json("""{"message":"boom"}""", code = 500)
        assertEquals(SuggestResult.Failed(CallFailure.Server), store.suggest("d1", timeRequest))
        server.shutdown()
        assertEquals(SuggestResult.Failed(CallFailure.Network), store.suggest("d1", timeRequest))
    }

    @Test
    fun `agree posts the surface and maps the agreed suggestion`() = runTest {
        json(suggestion.replace("\"pending\"", "\"agreed\"").replace("\"createdAt\"", "\"answeredAt\":\"2026-11-17T15:10:00.000Z\",\"createdAt\""))
        val result = (store.agree("d1", sid, AgreeSurface.Thread) as AnswerResult.Done).suggestion
        assertEquals(ChangeStatus.Agreed, result.status)
        assertEquals(Instant.parse("2026-11-17T15:10:00Z"), result.answeredAt)
        val request = server.takeRequest()
        assertEquals("/dates/d1/suggestions/$sid/agree", request.path)
        assertEquals("thread", request.body.readUtf8().body().str("surface"))
    }

    @Test
    fun `agree maps 409 to stale and 503, 500 and a dropped connection to failures`() = runTest {
        json("""{"message":"not pending"}""", code = 409)
        assertEquals(AnswerResult.Stale, store.agree("d1", sid, AgreeSurface.Thread))
        json("""{"message":"down"}""", code = 503)
        assertEquals(AnswerResult.Failed(CallFailure.Server), store.agree("d1", sid, AgreeSurface.Thread))
        server.shutdown()
        assertEquals(AnswerResult.Failed(CallFailure.Network), store.agree("d1", sid, AgreeSurface.Thread))
    }

    @Test
    fun `keep posts to its own route and maps the kept suggestion`() = runTest {
        json(suggestion.replace("\"pending\"", "\"kept\"").replace("\"createdAt\"", "\"answeredAt\":\"2026-11-17T15:10:00.000Z\",\"createdAt\""))
        val result = (store.keep("d1", sid) as AnswerResult.Done).suggestion
        assertEquals(ChangeStatus.Kept, result.status)
        assertEquals(Instant.parse("2026-11-17T15:10:00Z"), result.answeredAt)
        val request = server.takeRequest()
        assertEquals("POST /dates/d1/suggestions/$sid/keep", "${request.method} ${request.path}")
    }

    @Test
    fun `keep maps 409 to stale and 503 and a dropped connection to failures`() = runTest {
        json("""{"message":"not pending"}""", code = 409)
        assertEquals(AnswerResult.Stale, store.keep("d1", sid))
        json("""{"message":"down"}""", code = 503)
        assertEquals(AnswerResult.Failed(CallFailure.Server), store.keep("d1", sid))
        server.shutdown()
        assertEquals(AnswerResult.Failed(CallFailure.Network), store.keep("d1", sid))
    }

    @Test
    fun `the suggestion list maps every status with its history fields`() = runTest {
        json(
            """[$suggestion,
                {"id":"33333333-3333-4333-8333-333333333333","kind":"place","byYou":false,
                 "place":{"placeId":"p1","name":"Bar Lenz","type":"bar","address":"A 1"},
                 "wasTime":"2026-11-17T18:00:00.000Z","wasPlace":{"name":"Cafe Krone"},
                 "deadline":"2026-11-17T17:15:00.000Z","createdAt":"2026-11-17T15:00:00.000Z","status":"retired","answeredAt":"2026-11-17T16:00:00.000Z"},
                {"id":"44444444-4444-4444-8444-444444444444","kind":"time","byYou":false,"time":"2026-11-17T18:30:00.000Z",
                 "wasTime":"2026-11-17T18:00:00.000Z","wasPlace":{"name":"Cafe Krone"},
                 "deadline":"2026-11-17T17:15:00.000Z","createdAt":"2026-11-17T15:00:00.000Z","status":"expired",
                 "messagingOpenedAt":"2026-11-17T16:30:00.000Z",
                 "expiredAt":"2026-11-17T17:15:30.000Z","expiredBindingTime":"2026-11-17T18:00:00.000Z"}]""",
        )
        val list = (store.suggestions("d1") as Outcome.Ok).value
        assertEquals(listOf(ChangeStatus.Pending, ChangeStatus.Retired, ChangeStatus.Expired), list.map { it.status })
        val retired = list[1]
        assertEquals(ChangePlace("p1", "Bar Lenz", PlaceType.Bar, "A 1"), retired.place)
        assertEquals("Cafe Krone", retired.wasPlaceName)
        assertEquals(Instant.parse("2026-11-17T16:00:00Z"), retired.answeredAt)
        assertNull(retired.messagingOpenedAt)
        val expired = list[2]
        assertEquals(Instant.parse("2026-11-17T16:30:00Z"), expired.messagingOpenedAt)
        assertEquals(false, expired.byYou)
        assertEquals(Instant.parse("2026-11-17T17:15:30Z"), expired.expiredAt)
        assertEquals(Instant.parse("2026-11-17T18:00:00Z"), expired.expiredBindingTime)
    }

    // ── the date payload ─────────────────────────────────────────────────────

    private fun dateJson(extra: String) = """{"date":{"id":"d1","meetAt":"2026-11-17T18:00:00.000Z","meetDay":"today",
        "unlockAt":"2026-11-17T16:30:00.000Z","coordinateOpen":false,"place":{"name":"Cafe Krone","address":"X"},
        "match":{"userId":"u2","name":"Leonie","attendedCount":4,"showUp":{"confirmed":4,"counted":5}},
        "motivations":{"you":null,"them":null},"sharedVibes":[],"sharedInterests":[],"unread":null,
        "imHere":{"state":"none","met":false,"window":"before","opensAt":"2026-11-17T17:50:00.000Z","closesAt":"2026-11-17T18:30:00.000Z","partnerHere":false,"partnerHereAt":null,"iceBreakerId":null},"chatTutorialSeen":false,"endsEnabled":false,"changeAllowed":false,"cancelLinkGone":false,"cancelLinkGoneCause":null$extra},"ended":null}"""

    @Test
    fun `the date payload carries the change block and the request card`() = runTest {
        json(
            dateJson(
                ""","change":{"cutoffAt":"2026-11-17T17:15:00.000Z",
                    "slots":["2026-11-17T18:15:00.000Z","2026-11-17T18:30:00.000Z"],
                    "timeWas":"2026-11-17T17:00:00.000Z",
                    "pending":[{"id":"$sid","kind":"time","byYou":false,"time":"2026-11-17T18:30:00.000Z",
                      "wasTime":"2026-11-17T18:00:00.000Z","wasPlace":{"name":"Cafe Krone"},
                      "deadline":"2026-11-17T17:15:00.000Z","createdAt":"2026-11-17T15:00:00.000Z"}]},
                  "changeRequest":{"id":"$sid","kind":"time","byYou":false,"time":"2026-11-17T18:30:00.000Z",
                      "wasTime":"2026-11-17T18:00:00.000Z","wasPlace":{"name":"Cafe Krone"},
                      "deadline":"2026-11-17T17:15:00.000Z","createdAt":"2026-11-17T15:00:00.000Z"}""",
            ),
        )
        val read = (DateRepository(api).active("Europe/Berlin") as Outcome.Ok).value as DateRead.Active
        val change = read.date.change!!
        assertEquals(listOf(Instant.parse("2026-11-17T18:15:00Z"), Instant.parse("2026-11-17T18:30:00Z")), change.slots)
        assertEquals(Instant.parse("2026-11-17T17:00:00Z"), change.timeWas)
        assertEquals(1, change.pending.size)
        assertEquals(false, change.pending.single().byYou)
        assertEquals(sid, read.date.changeRequest!!.id)
    }

    @Test
    fun `an older server with no change fields still reads, with none`() = runTest {
        json(dateJson(""))
        val read = (DateRepository(api).active("Europe/Berlin") as Outcome.Ok).value as DateRead.Active
        assertNull(read.date.change)
        assertNull(read.date.changeRequest)
    }
}
