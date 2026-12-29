/*
 * DateRepositoryTest.kt
 * ShowUp · what `GET /me/date` answers and how the Date screen reads it (SHOWUP-193)
 *
 * Every assertion is made against bytes that crossed a socket, served in-process: the generated
 * client parses them exactly as it will in the app. No backend, no network, no emulator.
 */
package com.showup.date

import com.showup.chat.ChatReason
import com.showup.api.CallFailure
import com.showup.api.InMemoryTokenStore
import com.showup.api.Outcome
import com.showup.api.ShowUpApi
import com.showup.imhere.ImHere
import com.showup.imhere.ImHereState
import com.showup.imhere.ImHereWindow
import kotlinx.coroutines.test.runTest
import okhttp3.mockwebserver.MockResponse
import okhttp3.mockwebserver.MockWebServer
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import java.time.Instant

class DateRepositoryTest {
    private lateinit var server: MockWebServer
    private lateinit var repo: DateRepository

    @Before
    fun start() {
        server = MockWebServer()
        server.start()
        repo = DateRepository(
            ShowUpApi(baseUrl = server.url("/").toString(), tokens = InMemoryTokenStore(access = "t")),
        )
    }

    @After
    fun stop() {
        runCatching { server.shutdown() }
    }

    private fun json(body: String, code: Int = 200) =
        server.enqueue(MockResponse().setResponseCode(code).setHeader("Content-Type", "application/json").setBody(body))

    private val full = """
        {"date":{"id":"d1","meetAt":"2026-11-03T18:00:00.000Z","meetDay":"today",
         "unlockAt":"2026-11-03T16:30:00.000Z","coordinateOpen":false,
         "place":{"name":"Cafe Krone","address":"Oranienstrasse 42, Kreuzberg"},
         "match":{"userId":"u2","name":"Leonie","age":28,"district":"Neukölln","distanceKm":1,
                  "photoUrl":"/uploads/p1.jpg","attendedCount":4,"showUp":{"confirmed":4,"counted":5}},
         "motivations":{"you":"long_term","them":"long_term"},
         "sharedVibes":["coffee_chat","playful"],"sharedInterests":["reading"],
         "unread":{"count":2,"reason":"running_late","body":"Ten minutes late!","sentAt":"2026-11-03T17:10:00.000Z"},
         "imHere":{"state":"none","met":false,"window":"open","opensAt":"2026-11-03T17:50:00.000Z","closesAt":"2026-11-03T18:30:00.000Z","partnerHere":true,"partnerHereAt":"2026-11-03T17:50:00.000Z","iceBreakerId":null},"chatTutorialSeen":true,"endsEnabled":false,"changeAllowed":false,"cancelLinkGone":false,"cancelLinkGoneCause":null},"ended":null}
    """.trimIndent()

    @Test
    fun `an active date maps every field, and a relative photo path becomes a loadable URL`() = runTest {
        json(full)
        val read = repo.active("Europe/Berlin")
        assertTrue("expected Ok, got $read", read is Outcome.Ok<*>)
        val date = ((read as Outcome.Ok<DateRead>).value as DateRead.Active).date
        assertEquals("d1", date.id)
        assertEquals(Instant.parse("2026-11-03T17:50:00Z"), date.imHere.partnerHereAt)
        assertEquals(Instant.parse("2026-11-03T18:00:00Z"), date.meetAt)
        assertEquals("today", date.meetDay)
        assertEquals(Instant.parse("2026-11-03T16:30:00Z"), date.unlockAt)
        assertEquals(false, date.coordinateOpen)
        assertEquals(DatePlace("Cafe Krone", "Oranienstrasse 42, Kreuzberg"), date.place)
        assertEquals("Leonie", date.match.name)
        assertEquals(28, date.match.age)
        assertEquals("Neukölln", date.match.district)
        assertEquals(1, date.match.distanceKm)
        assertEquals(server.url("/uploads/p1.jpg").toString(), date.match.photoUrl)
        assertEquals(com.showup.designsystem.ShowUpRecord(4, 5), date.match.showUp)
        assertEquals(false, date.changeAllowed)
        assertNull(date.cancelLinkGone)
        assertNull(date.callOff)
        assertEquals("long_term", date.motivationYou)
        assertEquals("long_term", date.motivationThem)
        assertEquals(listOf("coffee_chat", "playful"), date.sharedVibes)
        assertEquals(listOf("reading"), date.sharedInterests)
        assertEquals(DateUnread(2, ChatReason.RunningLate, "Ten minutes late!", Instant.parse("2026-11-03T17:10:00Z")), date.unread)
        assertEquals(false, date.youHere)
        assertEquals(ImHereState.None, date.imHere.state)
        assertEquals(true, date.imHere.partnerHere)
        assertEquals(true, date.chatTutorialSeen)
        assertEquals("/me/date?tz=Europe%2FBerlin", server.takeRequest().path)
    }

    @Test
    fun `the Date 01 update's fields map, the pill's gate and why the link is gone and the call-off request`() = runTest {
        json(
            full.replace(""""changeAllowed":false,"cancelLinkGone":false,"cancelLinkGoneCause":null""",
                """"changeAllowed":true,"cancelLinkGone":true,"cancelLinkGoneCause":"suggested_time","callOff":{"requestedByYou":false,"status":"open","sentAt":"2026-11-03T16:39:00.000Z","deadline":"2026-11-03T18:00:00.000Z","answeredAt":null}"""),
        )
        val date = (((repo.active("UTC")) as Outcome.Ok<DateRead>).value as DateRead.Active).date
        assertEquals(true, date.changeAllowed)
        assertEquals(CancelLinkGone.SuggestedTime, date.cancelLinkGone)
        assertEquals(CallOff(Instant.parse("2026-11-03T16:39:00Z"), Instant.parse("2026-11-03T18:00:00Z")), date.callOff)
        json(full.replace(""""cancelLinkGone":false,"cancelLinkGoneCause":null""", """"cancelLinkGone":true,"cancelLinkGoneCause":"cant_make_it" """))
        val other = (((repo.active("UTC")) as Outcome.Ok<DateRead>).value as DateRead.Active).date
        assertEquals(CancelLinkGone.CantMakeIt, other.cancelLinkGone)
    }

    @Test
    fun `the link is gone whenever the server says so, even for a cause this build does not know`() = runTest {
        assertEquals(CancelLinkGone.SuggestedTime, linkGone(true, "something_new"))
        assertEquals(CancelLinkGone.SuggestedTime, linkGone(true, null))
        assertEquals(CancelLinkGone.CantMakeIt, linkGone(true, "cant_make_it"))
        assertNull(linkGone(false, "cant_make_it"))
        assertNull(linkGone(false, null))
        json(full.replace(""""cancelLinkGone":false,"cancelLinkGoneCause":null""", """"cancelLinkGone":true,"cancelLinkGoneCause":null"""))
        val date = (((repo.active("UTC")) as Outcome.Ok<DateRead>).value as DateRead.Active).date
        assertEquals(CancelLinkGone.SuggestedTime, date.cancelLinkGone)
    }

    @Test
    fun `what the match hid or never gave arrives as null`() = runTest {
        json(
            """{"date":{"id":"d1","meetAt":"2026-11-03T18:00:00.000Z","meetDay":"tomorrow",
               "unlockAt":"2026-11-03T16:30:00.000Z","coordinateOpen":true,"place":null,
               "match":{"userId":"u2","name":"Leonie","attendedCount":0,"showUp":{"confirmed":0,"counted":0}},
               "motivations":{"you":null,"them":"casual"},"sharedVibes":[],"sharedInterests":[],
               "unread":null,"imHere":{"state":"none","met":false,"window":"before","opensAt":"2026-11-03T17:50:00.000Z","closesAt":"2026-11-03T18:30:00.000Z","partnerHere":false,"partnerHereAt":null,"iceBreakerId":null},"chatTutorialSeen":false,"endsEnabled":false,"changeAllowed":false,"cancelLinkGone":false,"cancelLinkGoneCause":null},"ended":null}""",
        )
        val date = (((repo.active("UTC")) as Outcome.Ok<DateRead>).value as DateRead.Active).date
        assertNull(date.place)
        assertNull(date.match.age)
        assertNull(date.match.district)
        assertNull(date.match.distanceKm)
        assertNull(date.match.photoUrl)
        assertNull(date.motivationYou)
        assertNull(date.unread)
        assertNull(date.imHere.partnerHereAt)
        assertEquals("tomorrow", date.meetDay)
    }

    @Test
    fun `no active date is None, not a failure`() = runTest {
        json("""{"date":null,"ended":null}""")
        assertEquals(Outcome.Ok(DateRead.None), repo.active("UTC"))
    }

    @Test
    fun `a date ended in the chat and not yet seen is Ended, with the other person's first name`() = runTest {
        json("""{"date":null,"ended":{"dateId":"d9","name":"Leonie","endedByYou":false,"reason":"chat"}}""")
        assertEquals(Outcome.Ok(DateRead.Ended(EndedOutcome("d9", "Leonie", endedByYou = false))), repo.active("UTC"))
    }

    @Test
    fun `an ended outcome brings the match's photo as a loadable URL, for H at the next launch`() = runTest {
        json("""{"date":null,"ended":{"dateId":"d9","name":"Leonie","endedByYou":false,"reason":"chat","photoUrl":"/uploads/p9.jpg"}}""")
        val read = repo.active("UTC")
        assertTrue("expected Ok, got $read", read is Outcome.Ok<*>)
        val outcome = ((read as Outcome.Ok<DateRead>).value as DateRead.Ended).outcome
        assertEquals(server.url("/uploads/p9.jpg").toString(), outcome.photoUrl)
    }

    @Test
    fun `an unread message sent with no chip has no reason, and keeps its text`() = runTest {
        json(full.replace("\"reason\":\"running_late\"", "\"reason\":null"))
        val date = ((repo.active("UTC") as Outcome.Ok<DateRead>).value as DateRead.Active).date
        assertEquals(DateUnread(2, null, "Ten minutes late!", Instant.parse("2026-11-03T17:10:00Z")), date.unread)
    }

    @Test
    fun `the imHere block maps whole`() = runTest {
        json(
            full.replace("\"state\":\"none\",\"met\":false", "\"state\":\"both\",\"met\":true")
                .replace("\"iceBreakerId\":null", "\"iceBreakerId\":\"ib_007\""),
        )
        val date = ((repo.active("UTC") as Outcome.Ok<DateRead>).value as DateRead.Active).date
        assertEquals(
            ImHere(
                state = ImHereState.Both,
                met = true,
                window = ImHereWindow.Open,
                opensAt = Instant.parse("2026-11-03T17:50:00Z"),
                closesAt = Instant.parse("2026-11-03T18:30:00Z"),
                partnerHere = true,
                partnerHereAt = Instant.parse("2026-11-03T17:50:00Z"),
                iceBreakerId = "ib_007",
            ),
            date.imHere,
        )
        // Your own I'm here is stored: what every reader of the old check-in reads now.
        assertEquals(true, date.youHere)
    }

    @Test
    fun `your own I'm here alone, with the other person not here`() = runTest {
        json(
            full.replace("\"state\":\"none\"", "\"state\":\"you\"")
                .replace("\"partnerHere\":true,\"partnerHereAt\":\"2026-11-03T17:50:00.000Z\"", "\"partnerHere\":false,\"partnerHereAt\":null"),
        )
        val date = ((repo.active("UTC") as Outcome.Ok<DateRead>).value as DateRead.Active).date
        assertEquals(ImHereState.You, date.imHere.state)
        assertEquals(true, date.youHere)
        assertNull(date.imHere.partnerHereAt)
    }

    @Test
    fun `the dev partner I'm here posts to the server's im-here route`() = runTest {
        server.enqueue(MockResponse().setResponseCode(204))
        assertTrue(repo.partnerChecksIn().getOrThrow())
        val request = server.takeRequest()
        assertEquals("POST", request.method)
        assertEquals("/dev/date/im-here", request.path)
    }

    @Test
    fun `the dev time-out button posts to the server's time-out route`() = runTest {
        server.enqueue(MockResponse().setResponseCode(204))
        assertTrue(repo.timesOut().getOrThrow())
        val request = server.takeRequest()
        assertEquals("POST", request.method)
        assertEquals("/dev/date/time-out", request.path)
        server.enqueue(MockResponse().setResponseCode(404))
        assertEquals(false, repo.timesOut().getOrThrow())
    }

    @Test
    fun `the dev account-gone button posts to the server's route`() = runTest {
        server.enqueue(MockResponse().setResponseCode(204))
        assertTrue(repo.accountGone().getOrThrow())
        assertEquals("/dev/date/account-gone", server.takeRequest().path)
    }

    @Test
    fun `the Date 11 dev calls post to the server's partner and expiry routes, the answer by wire value`() = runTest {
        server.enqueue(MockResponse().setResponseCode(204))
        assertTrue(repo.partnerCallsOff().getOrThrow())
        assertEquals("/dev/date/partner-calls-off", server.takeRequest().path)
        server.enqueue(MockResponse().setResponseCode(204))
        assertTrue(repo.partnerAnswersCallOff(agree = true).getOrThrow())
        val agree = server.takeRequest()
        assertEquals("/dev/date/partner-answers-call-off", agree.path)
        assertEquals("""{"answer":"agree"}""", agree.body.readUtf8())
        server.enqueue(MockResponse().setResponseCode(204))
        assertTrue(repo.partnerAnswersCallOff(agree = false).getOrThrow())
        assertEquals("""{"answer":"keep"}""", server.takeRequest().body.readUtf8())
        server.enqueue(MockResponse().setResponseCode(204))
        assertTrue(repo.expireCallOff().getOrThrow())
        assertEquals("/dev/date/call-off/expire", server.takeRequest().path)
        server.enqueue(MockResponse().setResponseCode(409))
        assertEquals(false, repo.expireCallOff().getOrThrow())
    }

    @Test
    fun `a server error is a Server failure`() = runTest {
        json("""{"statusCode":500}""", code = 500)
        assertEquals(Outcome.Failed(CallFailure.Server), repo.active("UTC"))
    }

    @Test
    fun `nothing answering is a Network failure`() = runTest {
        server.shutdown()
        assertEquals(Outcome.Failed(CallFailure.Network), repo.active("UTC"))
    }

    @Test
    fun `the match's full profile is read with Search's own mapper`() = runTest {
        json(
            """{"userId":"u2","name":"Leonie","age":28,"distanceKm":0,"meetAt":"2026-11-03T18:00:00.000Z",
               "meetDay":"today","attendedCount":4,"vibes":[],"photos":[{"url":"/uploads/p1.jpg"}],
               "prompts":[],"essentials":{},"howILive":{},"interests":["reading"]}""",
        )
        val profile = (repo.partnerProfile("UTC") as Outcome.Ok<com.showup.search.SearchProfile>).value
        assertEquals("Leonie", profile.name)
        assertEquals(listOf(server.url("/uploads/p1.jpg").toString()), profile.photos)
        assertEquals("/me/date/profile?tz=UTC", server.takeRequest().path)
    }
}
