/*
 * DevDateDemoTest.kt
 * ShowUp · the in-memory date server behind Date 05's live States frames (debug only)
 *
 * What the States page promises: each frame opens in the state its picture shows, at today's times, and every tap
 * then does what the real server would. The rules mirrored here are the server's; the frame seeds are ChangeSamples'.
 */
package com.showup.dev

import com.showup.api.Outcome
import com.showup.imhere.ImHereEntry
import com.showup.imhere.ImHereRefusal
import com.showup.imhere.ImHereResult
import com.showup.imhere.ImHereState
import com.showup.imhere.ImHereWindow
import com.showup.change.AnswerResult
import com.showup.change.AgreeSurface
import com.showup.change.ChangeEntry
import com.showup.change.ChangeSamples
import com.showup.change.changeOpen
import com.showup.chat.ChatUpdateSamples
import com.showup.change.ChangeStatus
import com.showup.change.SuggestRequest
import com.showup.change.SuggestResult
import com.showup.chat.ChatReason
import com.showup.date.ActiveDate
import com.showup.date.CancelResult
import com.showup.date.EndDateResult
import com.showup.date.EndEntry
import com.showup.date.EndReason
import com.showup.date.OutcomeReason
import com.showup.date.EndCase
import com.showup.date.PartnerScreen
import com.showup.date.DateRead
import com.showup.date.DateSamples
import com.showup.date.cancel.CancelSamples
import com.showup.date.end.DateEndSamples
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.Duration
import java.time.Instant

class DevDateDemoTest {
    private val NOTE = "I'm so sorry, something came up tonight."

    private var now: Instant = Instant.parse("2026-11-21T09:00:00Z")
    private fun demo(frame: String) = DevDateDemo(frame, clock = { now })

    private suspend fun DevDateDemo.read(): ActiveDate = ((active("Europe/Berlin") as Outcome.Ok).value as DateRead.Active).date

    private fun time(at: Instant, clientId: String = "c1") =
        SuggestRequest(at, ChangeEntry.ChatChip, clientId, "Europe/Berlin")

    // ── where each frame opens ──────────────────────────────────────────────────────────────

    @Test
    fun `every frame has a landing, the picker over the chat, the thread frames in it, the rest on the Date screen`() {
        for (f in listOf("221A", "K")) assertEquals(f, DemoLanding.TimePicker, demoLanding(f))
        for (f in listOf("C", "221B", "221C", "221D", "221E", "221G") + ChatUpdateSamples.FRAMES) assertEquals(f, DemoLanding.Chat, demoLanding(f))
        for (f in listOf("D", "E", "G", "I", "L", "221F")) assertEquals(f, DemoLanding.DateScreen, demoLanding(f))
    }

    @Test
    fun `the States page opens every Date 05 frame live, 211's and 212's too, and every other ticket's frame (and 211's D) as a picture`() {
        val live = DEV_STATES.mapNotNull { state -> devLiveFrame(state)?.let { state.id to it } }
        // 196's frames are named by their letter, 213's and 214's keep the ticket number (the letters would collide).
        assertEquals(
            ChangeSamples.LETTERS.map { "196$it" to it } + ChatUpdateSamples.FRAMES.map { it to it } + ChangeSamples.UPDATE_FRAMES.map { it to it } +
                DateEndSamples.LETTERS.map { "213$it" to "213$it" } +
                CancelSamples.LETTERS.map { "214$it" to "214$it" } +
                listOf("217A", "217B", "217C", "217D", "217E", "217C-chat", "218A", "218B", "218C", "218D", "218E", "218C-chat", "219A", "219B", "219C", "201", "201-long", "201-three", "201-none").map { it to it } +
                ('A'..'Q').map { "211$it" }.filter { it != "211D" }.map { it to it } +
                listOf("212A", "212B", "212G", "212J", "212H", "212I", "212D-end").map { it to it } +
                ('A'..'L').map { "215$it" }.plus(listOf("215-agree", "215-expire")).map { it to it } +
                listOf("216A", "216A-partner", "216B", "216D").map { it to it },
            live,
        )
        assertNull(devLiveFrame(DevState("195A", "SHOWUP-195", "A")))
        assertNull(devLiveFrame(DevState("198G", "SHOWUP-198", "G")))
        assertNull(devLiveFrame(DevState("214Z", "SHOWUP-214", "Z")))
        assertNull(devLiveFrame(DevState("196Z", "SHOWUP-196", "Z")))
    }

    // ── each frame's state, at today's times ────────────────────────────────────────────────

    @Test
    fun `the sheet's clock is now, so the meet time is 1h18 away with the chat open and 3h05 away while it is locked`() = runTest {
        val open = demo("221A").read()
        assertEquals(Duration.ofMinutes(78), Duration.between(now, open.meetAt))
        assertTrue(open.coordinateOpen)
        assertTrue(open.changeAllowed)
        assertEquals(10, open.change!!.slots.size)
        assertEquals(open.meetAt.plusSeconds(15 * 60), open.change!!.slots.first())

        val locked = demo("I").read()
        assertEquals(Duration.ofMinutes(185), Duration.between(now, locked.meetAt))
        assertFalse(locked.coordinateOpen)
        assertTrue(locked.changeAllowed)
    }

    @Test
    fun `D holds one time of mine, E L 221B 221F hold Leonie's time as the request`() = runTest {
        val d = demo("D").read()
        assertTrue(d.change!!.pending.single().byYou)
        assertNull(d.changeRequest)

        for (f in listOf("E", "L", "221B", "221F")) {
            val e = demo(f).read()
            assertNotNull(f, e.changeRequest)
            assertFalse(f, e.changeRequest!!.byYou)
            assertEquals(f, e.meetAt.plusSeconds(30 * 60), e.changeRequest!!.time)
        }
    }

    @Test
    fun `G has the later time binding, changed from the original, and 221E shows the expired card after the cutoff`() = runTest {
        val g = demo("G").read()
        assertEquals(g.change!!.timeWas!!.plusSeconds(30 * 60), g.meetAt)
        // The chat opened at the original time's unlock, before the later time was agreed.
        assertTrue(g.coordinateOpen)

        val h = demo("221E")
        val read = h.read()
        assertFalse(changeOpen(read, now))
        val cards = (h.suggestions(read.id) as Outcome.Ok).value
        assertEquals(listOf(ChangeStatus.Expired), cards.map { it.status })
        assertEquals(read.meetAt, cards.single().expiredBindingTime)
    }

    @Test
    fun `E and L show Leonie's running-late message unread under her request, 221F's locked chat has none`() = runTest {
        for (f in listOf("E", "L")) {
            val unread = demo(f).read().unread
            assertEquals(f, 1, unread?.count)
            assertEquals(f, DateSamples.UNREAD_BODY, unread?.body)
        }
        assertNull(demo("221F").read().unread)
        assertNull(demo("D").read().unread)
    }

    @Test
    fun `a test date made from the dev menu starts over, the chat locked again when it is far away`() = runTest {
        val demo = demo("E")
        assertTrue(demo.read().coordinateOpen)
        demo.createTestDate(200)
        val fresh = demo.read()
        assertFalse(fresh.coordinateOpen)
        assertNull(fresh.changeRequest)
        assertNull(fresh.unread)
    }

    @Test
    fun `the thread frames carry Leonie's earlier message, the locked ones none`() = runTest {
        val c = demo("C")
        assertEquals(listOf("Looking forward to tonight!"), (c.thread("x") as Outcome.Ok).value.map { it.body })
        assertEquals(1, (c.suggestions("x") as Outcome.Ok).value.size)
        assertTrue((demo("I").thread("x") as Outcome.Ok).value.isEmpty())
    }

    // ── suggesting ──────────────────────────────────────────────────────────────────────────

    @Test
    fun `a suggested slot waits for Leonie, a resend is stored once, and a second time replaces the first`() = runTest {
        val demo = demo("221A")
        val slots = demo.read().change!!.slots
        val first = (demo.suggest("x", time(slots[1])) as SuggestResult.Sent).suggestion
        assertEquals(first, (demo.suggest("x", time(slots[1])) as SuggestResult.Sent).suggestion)
        assertEquals(listOf(first.id), demo.read().change!!.pending.map { it.id })

        val second = (demo.suggest("x", time(slots[3], clientId = "c9")) as SuggestResult.Sent).suggestion
        val all = (demo.suggestions("x") as Outcome.Ok).value
        assertEquals(listOf(ChangeStatus.Replaced, ChangeStatus.Pending), all.map { it.status })
        assertEquals(listOf(second.id), demo.read().change!!.pending.map { it.id })
    }

    @Test
    fun `a slot not offered and a suggestion past the cutoff are refused as stale`() = runTest {
        val demo = demo("221A")
        val meet = demo.read().meetAt
        assertEquals(SuggestResult.Stale, demo.suggest("x", time(meet.plusSeconds(7 * 60))))
        now = meet.minusSeconds(45 * 60)
        assertEquals(SuggestResult.Stale, demo.suggest("x", time(meet.plusSeconds(15 * 60), clientId = "c3")))
    }

    @Test
    fun `K fails its first Suggest and sends on the retry`() = runTest {
        val demo = demo("K")
        val at = demo.read().change!!.slots[1]
        assertTrue(demo.suggest("x", time(at)) is SuggestResult.Failed)
        assertTrue(demo.suggest("x", time(at)) is SuggestResult.Sent)
    }

    // ── agreeing ────────────────────────────────────────────────────────────────────────────

    @Test
    fun `I agree makes Leonie's time binding, changed from the original, and the request card goes`() = runTest {
        val demo = demo("E")
        val before = demo.read()
        val request = before.changeRequest!!
        assertTrue(demo.agree("x", request.id, AgreeSurface.CoordinateCard) is AnswerResult.Done)
        val after = demo.read()
        assertEquals(request.time, after.meetAt)
        assertEquals(before.meetAt, after.change!!.timeWas)
        assertNull(after.changeRequest)
    }

    @Test
    fun `a chat once open stays open when an agreed later time moves the unlock past now`() = runTest {
        val demo = demo("E")
        val request = demo.read().changeRequest!!
        demo.agree("x", request.id, AgreeSurface.CoordinateCard)
        val after = demo.read()
        assertTrue(now.isBefore(after.unlockAt))
        assertTrue(after.coordinateOpen)
    }

    @Test
    fun `L fails its first I agree and agrees on the retry`() = runTest {
        val demo = demo("L")
        val id = demo.read().changeRequest!!.id
        assertTrue(demo.agree("x", id, AgreeSurface.CoordinateCard) is AnswerResult.Failed)
        assertTrue(demo.agree("x", id, AgreeSurface.CoordinateCard) is AnswerResult.Done)
    }

    @Test
    fun `my own suggestion cannot be agreed by me, Leonie agrees to it from the dev menu`() = runTest {
        val demo = demo("C")
        val mine = demo.read().change!!.pending.single()
        assertEquals(AnswerResult.Stale, demo.agree("x", mine.id, AgreeSurface.Thread))
        assertTrue(demo.matchAgrees().getOrThrow())
        assertEquals(mine.time, demo.read().meetAt)
    }

    @Test
    fun `Keep the original closes Leonie's suggestion and leaves the time, and Leonie can keep mine`() = runTest {
        val demo = demo("221B")
        val before = demo.read()
        val id = before.changeRequest!!.id
        assertTrue(demo.keep("x", id) is AnswerResult.Done)
        assertEquals("once settled there is nothing to keep", AnswerResult.Stale, demo.keep("x", id))
        assertEquals(before.meetAt, demo.read().meetAt)
        assertNull(demo.read().changeRequest)

        val mine = demo("C")
        assertTrue(mine.matchKeeps().getOrThrow())
        assertFalse("nothing of mine is open any more", mine.matchKeeps().getOrThrow())
        assertEquals(ChangeStatus.Kept, (mine.suggestions("x") as Outcome.Ok).value.single().status)
    }

    @Test
    fun `a counter to a suggestion already settled is refused as stale`() = runTest {
        val demo = demo("221B")
        val read = demo.read()
        val id = read.changeRequest!!.id
        demo.keep("x", id)
        assertEquals(SuggestResult.Stale, demo.suggest("x", time(read.change!!.slots[2]).copy(answersId = id)))
    }

    @Test
    fun `221 G is Leonie's early card alone and answerable`() = runTest {
        val g = demo("221G")
        assertTrue(g.read().coordinateOpen)
        val early = (g.suggestions("x") as Outcome.Ok).value.single()
        assertNotNull(early.messagingOpenedAt)
        assertEquals(ChangeStatus.Pending, early.status)
        assertTrue((g.thread("x") as Outcome.Ok).value.isEmpty())
    }

    @Test
    fun `an open suggestion expires at its deadline`() = runTest {
        val demo = demo("C")
        now = demo.read().change!!.pending.single().deadline
        val read = demo.read()
        assertTrue(read.change!!.pending.isEmpty())
        assertEquals(ChangeStatus.Expired, (demo.suggestions("x") as Outcome.Ok).value.single().status)
    }

    // ── I'm here (SHOWUP-211), chatting ─────────────────────────────────────────────────────

    @Test
    fun `I'm here is refused outside the window, stored inside it, and closes new suggestions`() = runTest {
        val demo = demo("220A")
        val fix = demo.fix()!!
        assertEquals(ImHereResult.Refused(ImHereRefusal.OutsideWindow), demo.tap("x", fix, ImHereEntry.DateScreen, now, "k1"))
        assertFalse(demo.read().youHere)

        now = demo.read().meetAt.minusSeconds(5 * 60)
        val stored = demo.tap("x", fix, ImHereEntry.DateScreen, now, "k2") as ImHereResult.Stored
        assertEquals(ImHereState.You, stored.imHere.state)
        val read = demo.read()
        assertTrue(read.youHere)
        assertFalse(read.changeAllowed)
        assertTrue(demo.code("x") is com.showup.imhere.CodeResult.Issued)
    }

    @Test
    fun `Leonie's code confirms both and met, another code stores nothing, and a confirm needs your own I'm here first`() = runTest {
        val demo = demo("220A")
        assertEquals(ImHereResult.Refused(ImHereRefusal.NotYetHere), demo.confirmPartner("x"))
        assertEquals(ImHereResult.Refused(ImHereRefusal.BadCode), demo.scan("x", DevDateDemo.DEMO_CODE))
        assertEquals(ImHereState.None, demo.read().imHere.state)

        val both = demo.scan("x", DevDateDemo.DEMO_PARTNER_CODE) as ImHereResult.Stored
        assertEquals(ImHereState.Both, both.imHere.state)
        assertTrue(both.imHere.met)
        assertTrue(demo.read().imHere.partnerHere)
        assertNotNull(demo.read().imHere.iceBreakerId)
    }

    @Test
    fun `Leonie's I'm here from the dev menu is her card, and your own confirm of her is met`() = runTest {
        val demo = demo("220A")
        assertTrue(demo.partnerChecksIn().getOrThrow())
        val read = demo.read()
        assertTrue(read.imHere.partnerHere)
        assertEquals(now, read.imHere.partnerHereAt)
        assertEquals(ImHereState.None, read.imHere.state)

        now = read.meetAt.minusSeconds(5 * 60)
        demo.tap("x", demo.fix()!!, ImHereEntry.CoordinateCard, now, "k1")
        assertEquals(ImHereState.Both, demo.read().imHere.state)
        assertFalse("both by GPS is not met", demo.read().imHere.met)
        val confirmed = demo.confirmPartner("x") as ImHereResult.Stored
        assertTrue(confirmed.imHere.met)
    }

    @Test
    fun `a sent message joins the thread once, and Leonie's unread message shows until the chat is read`() = runTest {
        val demo = demo("C")
        demo.send("x", ChatReason.OnMyWay, "On my way now", "m1")
        demo.send("x", ChatReason.OnMyWay, "On my way now", "m1")
        assertEquals(2, (demo.thread("x") as Outcome.Ok).value.size)

        now = now.plusSeconds(60)
        demo.messageFromMatch(ChatReason.RunningLate, "Running late")
        assertEquals(1, demo.read().unread!!.count)
        now = now.plusSeconds(60)
        demo.markRead("x")
        assertNull(demo.read().unread)
    }

    @Test
    fun `Leonie suggesting from the dev menu raises her request card`() = runTest {
        val demo = demo("D")
        assertTrue(demo.matchSuggests().getOrThrow())
        assertNotNull(demo.read().changeRequest)
    }

    // -- end and cancel (Date 06, 07): the server's refusals, then the outcome the next read reports --

    /** This person's own I'm here, stored five minutes before the meet time (inside the window). */
    private suspend fun DevDateDemo.commitCheckIn() {
        now = read().meetAt.minusSeconds(5 * 60)
        tap("x", fix()!!, ImHereEntry.DateScreen, now, "k1")
    }

    @Test
    fun `an active date reads with the ends switch on`() = runTest {
        val date = demo("220A").read()
        assertTrue(date.endsEnabled)
    }

    @Test
    fun `an end is refused without your own I'm here first, then by the reason's own rule`() = runTest {
        val demo = demo("220A")
        for (reason in EndReason.entries) assertEquals(EndDateResult.Refused("not_checked_in"), demo.end("x", reason, EndEntry.Report))
        demo.commitCheckIn()
        assertEquals(EndDateResult.Refused("before_meet"), demo.end("x", EndReason.Met, EndEntry.EndDateBar))
        assertTrue(demo.read().endsEnabled)
    }

    @Test
    fun `met needs your own I'm here and the meet time, and the next read reports the outcome until it is seen`() = runTest {
        val demo = demo("220A")
        demo.commitCheckIn()
        now = demo.read().meetAt
        val result = demo.end("x", EndReason.Met, EndEntry.EndDateBar) as EndDateResult.Ended
        assertEquals(OutcomeReason.Met, result.outcome.reason)
        val read = (demo.active("UTC") as Outcome.Ok).value as DateRead.Ended
        assertEquals(OutcomeReason.Met, read.outcome.reason)
        assertEquals(EndDateResult.Refused("date_not_active"), demo.end("x", EndReason.Met, EndEntry.EndDateBar))
        demo.markEndSeen("x")
        assertEquals(DateRead.None, (demo.active("UTC") as Outcome.Ok).value)
    }

    @Test
    fun `uncomfortable ends once checked in at any time, a no-show only from meet + 10 and never when met for a fact`() = runTest {
        val demo = demo("220A")
        demo.commitCheckIn()
        val meetAt = demo.read().meetAt
        now = meetAt
        assertEquals(EndDateResult.Refused("before_no_show_time"), demo.end("x", EndReason.PartnerNoShow, EndEntry.EndDateBar))
        now = meetAt.plusSeconds(10 * 60)
        val ended = demo.end("x", EndReason.PartnerNoShow, EndEntry.EndDateBar) as EndDateResult.Ended
        assertEquals(OutcomeReason.PartnerNoShow, ended.outcome.reason)

        val other = demo("220A")
        other.commitCheckIn()
        val uncomfortable = other.end("x", EndReason.Uncomfortable, EndEntry.Report) as EndDateResult.Ended
        assertEquals(OutcomeReason.Uncomfortable, uncomfortable.outcome.reason)

        val met = demo("213D")
        now = met.read().meetAt.plusSeconds(10 * 60)
        assertEquals(EndDateResult.Refused("met_for_a_fact"), met.end("x", EndReason.PartnerNoShow, EndEntry.EndDateBar))
    }

    @Test
    fun `Stay for now succeeds and leaves the date active`() = runTest {
        val demo = demo("220A")
        assertTrue(demo.flagDiscomfort("x").getOrThrow())
        assertNotNull(demo.read())
    }

    @Test
    fun `a cancel ends the date as cancelled, and is refused once checked in or once over`() = runTest {
        val demo = demo("220A")
        val cancelled = demo.cancel("x", NOTE) as CancelResult.Cancelled
        assertEquals(OutcomeReason.Cancelled, cancelled.outcome.reason)
        assertEquals(CancelResult.Refused("date_not_active"), demo.cancel("x", NOTE))
        val read = (demo.active("UTC") as Outcome.Ok).value as DateRead.Ended
        assertEquals(OutcomeReason.Cancelled, read.outcome.reason)

        val checked = demo("220A")
        checked.commitCheckIn()
        assertEquals(CancelResult.Refused("checked_in"), checked.cancel("x", NOTE))
    }

    @Test
    fun `a cancel is refused once the link is gone for good, and a message outside 20 to 300 is not accepted`() = runTest {
        val gone = demo("212H")
        assertEquals(CancelResult.Refused("cancel_link_gone"), gone.cancel("x", NOTE))
        val short = demo("220A")
        assertTrue(short.cancel("x", "too short") is CancelResult.Failed)
        assertTrue(short.cancel("x", "a".repeat(301)) is CancelResult.Failed)
        assertTrue(short.cancel("x", NOTE) is CancelResult.Cancelled)
    }

    @Test
    fun `the dev menus End the date makes any later end or cancel date_not_active`() = runTest {
        val demo = demo("220A")
        demo.endTestDate()
        assertEquals(EndDateResult.Refused("date_not_active"), demo.end("x", EndReason.Met, EndEntry.EndDateBar))
        assertEquals(CancelResult.Refused("date_not_active"), demo.cancel("x", NOTE))
    }

    // ── SHOWUP-213 and 214: each frame's seed, landing and once-failing call ────────────────

    @Test
    fun `every 213 and 214 frame can be launched, and only they`() {
        for (id in DateEndSamples.LETTERS.map { "213$it" } + CancelSamples.LETTERS.map { "214$it" }) assertTrue(id, id in DEV_LIVE_FRAMES)
        assertFalse("198A" in DEV_LIVE_FRAMES)
        assertFalse("213M" in DEV_LIVE_FRAMES)
    }

    @Test
    fun `the sheet frames open their sheet at their step, the rest land on the Date screen`() {
        assertEquals(listOf(DemoStep.OpenWrap), demoSteps("213B"))
        // D is met for a fact: End date opens straight on C, so the frame's step is the open alone.
        assertEquals(listOf(DemoStep.OpenWrap), demoSteps("213D"))
        assertEquals(listOf(DemoStep.OpenWrap, DemoStep.PickMet), demoSteps("213C"))
        for (f in listOf("213E", "213F")) assertEquals(f, listOf(DemoStep.OpenWrap, DemoStep.PickNoShow), demoSteps(f))
        for (f in listOf("213G", "213H")) assertEquals(f, listOf(DemoStep.OpenWrap, DemoStep.PickNoShow, DemoStep.ConfirmWait), demoSteps(f))
        for (f in listOf("213I", "213J")) assertEquals(f, listOf(DemoStep.OpenReport), demoSteps(f))
        // K: Report before your own I'm here, either option leads to Date 03's Tap I'm here first.
        assertEquals(listOf(DemoStep.OpenReport, DemoStep.PickNoShow), demoSteps("213K"))
        assertEquals(listOf(DemoStep.OpenReport, DemoStep.PickUncomfortable), demoSteps("213L"))
        for (f in listOf("214A", "214C", "214D")) assertEquals(f, listOf(DemoStep.OpenCancel), demoSteps(f))
        assertEquals(listOf(DemoStep.OpenCancel, DemoStep.TypeNote), demoSteps("214B"))
        for (f in listOf("214E", "214F")) assertEquals(f, listOf(DemoStep.OpenCancel, DemoStep.TypeNote, DemoStep.ConfirmCancel), demoSteps(f))
        for (f in listOf("213A", "214G", "214H")) assertEquals(f, emptyList<DemoStep>(), demoSteps(f))
        for (f in DEV_LIVE_FRAMES.filter { it.startsWith("214") }) assertEquals(f, DemoLanding.DateScreen, demoLanding(f))
        // 217's frames do no sheet step: Leonie's end is the step, and the chat frame waits in the chat for it.
        for (f in PARTNER_END_FRAMES) assertEquals(f, emptyList<DemoStep>(), demoSteps(f))
        for (f in listOf("217A", "217B", "217C", "217D", "217E")) assertEquals(f, DemoLanding.DateScreen, demoLanding(f))
        assertEquals(DemoLanding.Chat, demoLanding("217C-chat"))
    }

    @Test
    fun `217 frames have Leonie end the date with their reason, the chat frame three seconds in`() {
        assertEquals(EndReason.PartnerNoShow, demoPartnerEnd("217A")!!.reason)
        assertEquals(EndReason.PartnerNoShow, demoPartnerEnd("217B")!!.reason)
        assertEquals(EndReason.Met, demoPartnerEnd("217C")!!.reason)
        assertEquals(EndReason.Met, demoPartnerEnd("217D")!!.reason)
        assertEquals(EndReason.Uncomfortable, demoPartnerEnd("217E")!!.reason)
        assertEquals(0L, demoPartnerEnd("217A")!!.afterMs)
        assertEquals(EndReason.Met, demoPartnerEnd("217C-chat")!!.reason)
        assertEquals(3_000L, demoPartnerEnd("217C-chat")!!.afterMs)
        assertNull(demoPartnerEnd("213A"))
    }

    @Test
    fun `218 and 219 frames are live, each reaching its case by the facts, and C's chat frame three seconds in`() = runTest {
        val cases = mapOf(
            "218A" to EndCase.Met, "218B" to EndCase.Both, "218C" to EndCase.You, "218D" to EndCase.Other, "218E" to EndCase.None,
            "218C-chat" to EndCase.You, "219A" to EndCase.GoneBeforeMeet, "219B" to EndCase.GoneHere, "219C" to EndCase.GoneNotHere,
        )
        for ((frame, case) in cases) {
            val end = demoPartnerEnd(frame)!!
            assertEquals(frame, if (frame == "218C-chat") 3_000L else 0L, end.afterMs)
            assertEquals(frame, frame.startsWith("219"), end.accountGone)
            assertEquals(frame, !end.accountGone, end.timesOut)
            assertEquals(frame, if (frame == "218C-chat") DemoLanding.Chat else DemoLanding.DateScreen, demoLanding(frame))
            assertEquals(emptyList<DemoStep>(), demoSteps(frame))
            assertEquals(frame, devLiveFrame(DevState(frame, "t", "l")))
            val d = demo(frame)
            val meetAt = d.read().meetAt
            assertTrue((if (end.accountGone) d.accountGone() else d.timesOut()).getOrThrow())
            val o = ((d.active("Europe/Berlin") as Outcome.Ok).value as DateRead.Ended).outcome
            assertEquals(frame, case, o.endCase)
            assertEquals(frame, case.screen, o.partnerScreen)
            assertEquals(frame, if (end.accountGone) OutcomeReason.AccountGone else OutcomeReason.TimedOut, o.reason)
            assertFalse(o.endedByYou)
            assertEquals(meetAt, o.meetAt)
            // A second close does nothing, and a late action is refused with the shared code, so the sheets re-read.
            assertFalse(d.timesOut().getOrThrow()); assertFalse(d.accountGone().getOrThrow())
            assertEquals(EndDateResult.Refused("date_not_active"), d.end(o.dateId, EndReason.Met, EndEntry.EndDateBar))
        }
        assertFalse(demoPartnerEnd("217A")!!.timesOut)
        // The alert is a picture: Settings has no Delete account row yet.
        assertNull(devLiveFrame(DevState("219-alert", "t", "l")))
    }

    @Test
    fun `201 frames are live on the Date screen, each with its own list, and only the long one starts on ib_024`() = runTest {
        val frames = listOf("201", "201-long", "201-three", "201-none")
        assertEquals(frames.toSet(), MATCH_MATE_FRAMES)
        frames.forEach {
            assertTrue(it in DEV_LIVE_FRAMES)
            assertEquals(DemoLanding.DateScreen, demoLanding(it))
            assertEquals(emptyList<DemoStep>(), demoSteps(it))
            assertNull(demoPartnerEnd(it))
            assertEquals(it, devLiveFrame(DevState(it, "SHOWUP-201 Match Mate", it)))
        }
        assertEquals(40, (demo("201").list() as Outcome.Ok).value.size)
        assertEquals(40, (demo("201-long").list() as Outcome.Ok).value.size)
        assertEquals(listOf("ib_001", "ib_002", "ib_003"), (demo("201-three").list() as Outcome.Ok).value.map { it.id })
        assertTrue(demo("201-none").list() is Outcome.Failed)
        // A frame that is not Match Mate's keeps the full list and no kept deck.
        assertEquals(40, (demo("221A").list() as Outcome.Ok).value.size)
        assertNull(demoDeck("201", DevDateDemo.DEMO_DATE_ID))
        assertNull(demoDeck("221A", DevDateDemo.DEMO_DATE_ID))
        val long = demoDeck("201-long", DevDateDemo.DEMO_DATE_ID)!!
        assertEquals(DevDateDemo.DEMO_DATE_ID, long.dateId)
        assertEquals("ib_024", long.order[long.pos])
        assertEquals(com.showup.date.matchmate.MatchMateSamples.ALL.map { it.id }.toSet(), long.order.toSet())
    }

    @Test
    fun `the 201 frame on the demo, three cards deep, reshuffles with the card just shown not first`() {
        var deck = com.showup.date.matchmate.Deck("d", listOf("ib_001", "ib_002", "ib_003"), 0)
        val ids = deck.order
        repeat(2) { deck = com.showup.date.matchmate.next(deck, ids, kotlin.random.Random(7)) }
        assertEquals("ib_003", deck.order[deck.pos])
        deck = com.showup.date.matchmate.next(deck, ids, kotlin.random.Random(7))
        assertEquals(0, deck.pos)
        assertTrue(deck.order[0] != "ib_003")
    }

    @Test
    fun `each 217 frame reaches its screen by the server's table, from this phone's I'm here and how it came`() = runTest {
        val expected = mapOf(
            "217A" to (PartnerScreen.EndedNotConfirmed to false),
            "217B" to (PartnerScreen.EndedDidntFind to false),
            "217C" to (PartnerScreen.EndedMet to false),
            "217C-chat" to (PartnerScreen.EndedMet to true),
            "217D" to (PartnerScreen.ConfirmedYou to true),
            "217E" to (PartnerScreen.EndedUncomfortable to false),
        )
        for ((frame, want) in expected) {
            val d = demo(frame)
            d.partnerEnds(demoPartnerEnd(frame)!!.reason!!)
            val o = ((d.active("Europe/Berlin") as Outcome.Ok).value as DateRead.Ended).outcome
            assertEquals(frame, want.first, o.partnerScreen)
            assertEquals(frame, want.second, o.metConfirmed)
        }
    }

    @Test
    fun `a Yes from Leonie after this phone tapped on its own is C, and her no-show end on a fresh date is A`() = runTest {
        val tapped = demo("217B")
        tapped.partnerEnds(EndReason.Met)
        assertEquals(PartnerScreen.EndedMet, ((tapped.active("Europe/Berlin") as Outcome.Ok).value as DateRead.Ended).outcome.partnerScreen)
        val fresh = demo("217A")
        fresh.partnerEnds(EndReason.PartnerNoShow)
        assertEquals(PartnerScreen.EndedNotConfirmed, ((fresh.active("Europe/Berlin") as Outcome.Ok).value as DateRead.Ended).outcome.partnerScreen)
    }

    @Test
    fun `213 frames are checked in except K, A and K are four minutes before the meet time, F G and H fourteen past it, the rest four past`() = runTest {
        for (f in DateEndSamples.LETTERS.map { "213$it" }) assertEquals(f, f != "213K", demo(f).read().youHere)
        for (f in listOf("213A", "213K")) assertEquals(f, Duration.ofMinutes(4), Duration.between(now, demo(f).read().meetAt))
        for (f in listOf("213B", "213C", "213D", "213E", "213I", "213J", "213L")) {
            assertEquals(f, Duration.ofMinutes(-4), Duration.between(now, demo(f).read().meetAt))
        }
        for (f in listOf("213F", "213G", "213H")) {
            val d = demo(f).read()
            assertEquals(f, Duration.ofMinutes(-14), Duration.between(now, d.meetAt))
            assertTrue(f, d.coordinateOpen)
        }
    }

    @Test
    fun `a frame that opens with both already here starts with Q seen, so its own sheet is not covered`() = runTest {
        // An ended frame (214G / H) has no I'm here block to read.
        val bothAtOpen = DEV_LIVE_FRAMES.filter {
            val read = (demo(it).active("Europe/Berlin") as Outcome.Ok).value
            read is DateRead.Active && read.date.imHere.state == ImHereState.Both
        }.toSet()
        assertEquals(BOTH_HERE_SEEN_FRAMES, bothAtOpen)
    }

    @Test
    fun `D and J are met for a fact, nobody else is`() = runTest {
        for (f in DateEndSamples.LETTERS.map { "213$it" }) assertEquals(f, f == "213D" || f == "213J", demo(f).read().imHere.met)
    }

    @Test
    fun `H fails its first end and then ends the date, E fails its first cancel and then cancels`() = runTest {
        val h = demo("213H")
        val id = h.read().id
        assertTrue(h.end(id, EndReason.PartnerNoShow, EndEntry.EndDateBar) is EndDateResult.Failed)
        val second = h.end(id, EndReason.PartnerNoShow, EndEntry.EndDateBar)
        assertEquals(OutcomeReason.PartnerNoShow, (second as EndDateResult.Ended).outcome.reason)

        val e = demo("214E")
        assertTrue(e.cancel(e.read().id, NOTE) is CancelResult.Failed)
        assertEquals(OutcomeReason.Cancelled, (e.cancel(e.read().id, NOTE) as CancelResult.Cancelled).outcome.reason)
    }

    @Test
    fun `the end follows the server's rules - not_checked_in, before_no_show_time and met_for_a_fact refuse`() = runTest {
        val e = demo("213E")
        val id = e.read().id
        assertEquals(EndDateResult.Refused("before_no_show_time"), e.end(id, EndReason.PartnerNoShow, EndEntry.EndDateBar))
        assertTrue(e.end(id, EndReason.Uncomfortable, EndEntry.Report) is EndDateResult.Ended)

        val k = demo("213K")
        assertEquals(EndDateResult.Refused("not_checked_in"), k.end(k.read().id, EndReason.Uncomfortable, EndEntry.Report))
        assertEquals(EndDateResult.Refused("not_checked_in"), k.end(k.read().id, EndReason.Met, EndEntry.EndDateBar))

        val d = demo("213D")
        assertEquals(EndDateResult.Refused("met_for_a_fact"), d.end(d.read().id, EndReason.PartnerNoShow, EndEntry.EndDateBar))
        assertTrue(d.end(d.read().id, EndReason.Met, EndEntry.EndDateBar) is EndDateResult.Ended)
    }

    @Test
    fun `214 frames open with the chat locked far out, open near, and the change window closed at D`() = runTest {
        val a = demo("214A").read()
        assertFalse(a.coordinateOpen)
        assertTrue(Duration.between(now, a.meetAt) >= Duration.ofMinutes(91))
        assertFalse(a.youHere)
        assertTrue(a.changeAllowed)

        val c = demo("214C").read()
        assertTrue(c.coordinateOpen)
        assertTrue(Duration.between(now, c.meetAt) <= Duration.ofMinutes(90))

        val d = demo("214D").read()
        assertTrue(d.coordinateOpen)
        assertEquals(Duration.ofMinutes(25), Duration.between(now, d.meetAt))
        assertFalse(demo("214F").read().youHere)
    }

    @Test
    fun `214G and 214H open on the match having cancelled, with her message, and H had tapped I'm here`() = runTest {
        for ((frame, here) in listOf("214G" to false, "214H" to true)) {
            val read = demo(frame).active("Europe/Berlin") as Outcome.Ok
            val outcome = (read.value as DateRead.Ended).outcome
            assertEquals(OutcomeReason.Cancelled, outcome.reason)
            assertFalse(outcome.endedByYou)
            assertEquals(CancelSamples.SAMPLE_NOTE, outcome.cancelMessage)
            assertEquals(frame, here, outcome.youWereHere)
        }
    }

    @Test
    fun `Leonie cancelling ends the date on her side, Leonie ending it reports her reason, and a second end finds it over`() = runTest {
        val c = demo("214C")
        assertTrue(c.partnerCancels().getOrThrow())
        val out = ((c.active("Europe/Berlin") as Outcome.Ok).value as DateRead.Ended).outcome
        assertEquals(OutcomeReason.Cancelled, out.reason)
        assertFalse(out.endedByYou)
        assertEquals(CancelSamples.SAMPLE_NOTE, out.cancelMessage)
        assertFalse(out.youWereHere)
        assertFalse(c.partnerCancels().getOrThrow())

        for ((reason, expected) in listOf(
            EndReason.Met to OutcomeReason.Met,
            EndReason.PartnerNoShow to OutcomeReason.PartnerNoShow,
            EndReason.Uncomfortable to OutcomeReason.Uncomfortable,
        )) {
            val d = demo("213A")
            assertTrue(d.partnerEnds(reason).getOrThrow())
            val o = ((d.active("Europe/Berlin") as Outcome.Ok).value as DateRead.Ended).outcome
            assertEquals(expected, o.reason)
            assertFalse(o.endedByYou)
            assertFalse(d.partnerEnds(reason).getOrThrow())
        }
    }

    @Test
    fun `a test date made after Leonie ended the first one starts over`() = runTest {
        val d = demo("214A")
        d.partnerEnds(EndReason.PartnerNoShow)
        d.createTestDate(60)
        // A fresh test date forgets the old one: nothing of the ended date remains.
        assertTrue(((d.active("Europe/Berlin") as Outcome.Ok).value) is DateRead.Active)
    }

    // ── SHOWUP-211's frames, live: every button walks on ───────────────────────────────────

    @Test
    fun `211's frames open where their letter starts`() = runTest {
        assertTrue(IM_HERE_FRAMES.all { it in DEV_LIVE_FRAMES } && "211D" !in IM_HERE_FRAMES)
        assertEquals(ImHereWindow.Open, demo("211A").read().imHere.window)
        assertEquals(ImHereWindow.Before, demo("211B").read().imHere.window)
        assertEquals(ImHereWindow.Closed, demo("211C").read().imHere.window)
        assertEquals(ImHereState.You, demo("211K").read().imHere.state)
        assertTrue(demo("211M").read().imHere.partnerHere)
        // J is opened from the code sheet, which only the first person here sees: nobody is here yet.
        assertFalse(demo("211J").read().imHere.partnerHere)
        // I follows a failed location read: the first read of 211I finds none.
        assertNull(demo("211I").fix())
    }

    @Test
    fun `211's E, F and G fail their first answer once, so the retry is walked`() = runTest {
        val e = demo("211E")
        assertNull(e.fix())
        assertNotNull(e.fix())
        val f = demo("211F")
        val fix = f.fix()!!
        assertTrue(f.tap("x", fix, ImHereEntry.DateScreen, now, "k1") is ImHereResult.Failed)
        assertTrue(f.tap("x", fix, ImHereEntry.DateScreen, now, "k2") is ImHereResult.Stored)
        val g = demo("211G")
        assertEquals(ImHereResult.Refused(ImHereRefusal.TooFar), g.tap("x", g.fix()!!, ImHereEntry.DateScreen, now, "k1"))
        assertTrue(g.tap("x", g.fix()!!, ImHereEntry.DateScreen, now, "k2") is ImHereResult.Stored)
    }

    @Test
    fun `211's N and Q have Leonie arrive four seconds in`() = runTest {
        for (frame in listOf("211N", "211Q")) {
            val demo = demo(frame)
            assertFalse(frame, demo.read().imHere.partnerHere)
            now = now.plusSeconds(5)
            assertTrue(frame, demo.read().imHere.partnerHere)
        }
        assertEquals(ImHereState.Both, demo("211Q").also { now = now.plusSeconds(5) }.read().imHere.state)
    }

    // ── SHOWUP-212's frames, live: the kit props, and the server's rules for the pill and the link ──

    @Test
    fun `212's frames open on their kit props`() = runTest {
        assertTrue(DATE_UPDATE_FRAMES.all { it in DEV_LIVE_FRAMES })
        // A and D: locked, the pill, the link there. D is A at the end of the scroll (the host scrolls).
        for (f in listOf("212A", "212D-end")) {
            val a = demo(f).read()
            assertFalse(a.coordinateOpen)
            assertTrue(a.changeAllowed)
            assertNull(a.cancelLinkGone)
            assertNull(a.callOff)
            assertEquals(4, a.match.showUp.confirmed)
            assertEquals(5, a.match.showUp.counted)
        }
        // B: window open at 18:56, the chat open, no pill (inside meet - 0:45), the link there.
        val b = demo("212B").read()
        assertEquals(ImHereWindow.Open, b.imHere.window)
        assertTrue(b.coordinateOpen)
        assertFalse(b.changeAllowed)
        assertNull(b.cancelLinkGone)
        // G: your own I'm here, the link and the pill gone.
        val g = demo("212G").read()
        assertEquals(ImHereState.You, g.imHere.state)
        assertFalse(g.changeAllowed)
        // J: the chat open at 17:42, Leonie's call-off sent 17:39 with the meet time as its deadline.
        val j = demo("212J").read()
        assertTrue(j.coordinateOpen)
        assertEquals(Duration.ofMinutes(3), Duration.between(j.callOff!!.sentAt, Instant.parse("2026-11-21T09:00:00Z")))
        assertEquals(j.meetAt, j.callOff!!.deadline)
        // H: your own pending 19:30 at 15:55, chat locked, the link gone for suggesting; the pill stays.
        val h = demo("212H").read()
        assertFalse(h.coordinateOpen)
        assertEquals(com.showup.date.CancelLinkGone.SuggestedTime, h.cancelLinkGone)
        assertTrue(h.changeAllowed)
        assertEquals(1, h.change!!.pending.count { it.byYou })
        // I: the chat open at 17:42, your can't-make-it sent.
        val i = demo("212I").read()
        assertTrue(i.coordinateOpen)
        assertEquals(com.showup.date.CancelLinkGone.CantMakeIt, i.cancelLinkGone)
    }

    @Test
    fun `suggesting a time from A takes the link away for good, and Leonie agreeing leaves it gone`() = runTest {
        val d = demo("212A")
        assertNull(d.read().cancelLinkGone)
        val slot = d.read().change!!.slots[1]
        assertTrue(d.suggest("demo-date", time(slot)) is SuggestResult.Sent)
        assertEquals(com.showup.date.CancelLinkGone.SuggestedTime, d.read().cancelLinkGone)
        assertTrue(d.matchAgrees().getOrThrow())
        val after = d.read()
        assertEquals(slot, after.meetAt)
        assertEquals(com.showup.date.CancelLinkGone.SuggestedTime, after.cancelLinkGone)
    }

    @Test
    fun `Leonie's suggestion and a plain message never take the link away`() = runTest {
        val d = demo("212B")
        // B is inside meet - 0:45 for the pill, but the link logic is the server's own: check on a frame with the chat open.
        d.send("demo-date", null, "See you soon", "m1")
        assertNull(d.read().cancelLinkGone)
        val a = demo("212A")
        assertTrue(a.matchSuggests().getOrThrow())
        assertNull(a.read().cancelLinkGone)
    }

    @Test
    fun `a can't-make-it send flips the cause to cant_make_it, and it wins over a suggested time`() = runTest {
        val j = demo("212H") // already suggested_time
        j.send("demo-date", ChatReason.CantMakeIt, ChatReason.CantMakeIt.label, "c1")
        assertEquals(com.showup.date.CancelLinkGone.CantMakeIt, j.read().cancelLinkGone)
        val slot = j.read().change!!.slots[2]
        j.suggest("demo-date", time(slot, "c9"))
        assertEquals(com.showup.date.CancelLinkGone.CantMakeIt, j.read().cancelLinkGone)
        val b = demo("212B")
        b.send("demo-date", ChatReason.CantMakeIt, ChatReason.CantMakeIt.label, "c2")
        assertEquals(com.showup.date.CancelLinkGone.CantMakeIt, b.read().cancelLinkGone)
    }

    @Test
    fun `the pill's gate follows the server's three conditions`() = runTest {
        val d = demo("212A")
        assertTrue(d.read().changeAllowed)
        now = now.plus(Duration.ofMinutes(150)) // 18:25 on the kit's clock: inside meet - 0:45
        assertFalse(d.read().changeAllowed)
        val g = demo("212G")
        assertFalse(g.read().changeAllowed)
    }

    // ── SHOWUP-216's frames (Date 03 addendum 1) ──

    @Test
    fun `216's A frames open inside the window at 18-56 and B after meet plus 30 with Leonie here since 18-58`() = runTest {
        assertTrue(ADDENDUM_FRAMES.all { it in DEV_LIVE_FRAMES })
        val a = demo("216A").read()
        assertEquals(ImHereWindow.Open, a.imHere.window)
        assertEquals(ImHereState.None, a.imHere.state)
        assertFalse(a.imHere.partnerHere)
        val p = demo("216A-partner").read()
        assertEquals(ImHereWindow.Open, p.imHere.window)
        assertTrue(p.imHere.partnerHere)
        assertEquals(Duration.ofMinutes(8), Duration.between(p.imHere.partnerHereAt!!, p.meetAt))
        val b = demo("216B").read()
        assertEquals(ImHereWindow.Closed, b.imHere.window)
        assertEquals(ImHereState.None, b.imHere.state)
        assertTrue(b.imHere.partnerHere)
        assertEquals(Duration.ofMinutes(34), Duration.between(b.meetAt, now))
        assertEquals(Duration.ofMinutes(2), Duration.between(b.imHere.partnerHereAt!!, b.meetAt))
    }

    @Test
    fun `216D is after meet plus 30 with nobody here, and either way round works, Show my code and the scan`() = runTest {
        val d = demo("216D")
        val read = d.read().imHere
        assertEquals(ImHereWindow.Closed to ImHereState.None, read.window to read.state)
        assertFalse(read.partnerHere)
        assertTrue(d.code("demo-date") is com.showup.imhere.CodeResult.Issued)
        assertTrue(d.scan("demo-date", DevDateDemo.DEMO_PARTNER_CODE) is ImHereResult.Stored)
        assertEquals(ImHereState.Both to true, d.read().imHere.let { it.state to it.met })
    }

    @Test
    fun `216B's Scan on the demo takes Leonie's code and confirms both, and a tap is refused after the window`() = runTest {
        val d = demo("216B")
        assertEquals(
            ImHereResult.Refused(ImHereRefusal.OutsideWindow),
            d.tap("demo-date", d.fix()!!, ImHereEntry.DateScreen, now, "t1"),
        )
        assertTrue(d.scan("demo-date", DevDateDemo.DEMO_PARTNER_CODE) is ImHereResult.Stored)
        assertEquals(ImHereState.Both, d.read().imHere.state)
    }

    @Test
    fun `every 212 frame has Match Mate's deck, starting on the question the sheet shows`() {
        for (f in DATE_UPDATE_FRAMES) {
            val deck = demoDeck(f, DevDateDemo.DEMO_DATE_ID)
            assertNotNull("$f has a deck", deck)
            assertEquals("ib_017", deck!!.order[deck.pos])
            assertEquals(com.showup.date.matchmate.MatchMateSamples.ALL.size, deck.order.size)
        }
    }

    // ── SHOWUP-215, Call it off together ─────────────────────────────────────────────────────

    @Test
    fun `215 frames open in the state the ticket letters them`() = runTest {
        assertTrue(demo("215A").read().canCallOff)
        assertNull(demo("215A").read().callOff)
        val b = demo("215B").read()
        assertTrue(b.callOff!!.requestedByYou && b.callOff!!.status == com.showup.date.CallOffStatus.Open)
        assertFalse(b.canCallOff)
        assertFalse(demo("215C").read().canCallOff)
        assertNull(demo("215C").read().callOff)
        val d = demo("215D").read()
        assertTrue(d.callOffRequest != null)
        assertEquals(com.showup.date.CallOffStatus.Kept, demo("215F").read().callOff!!.status)
        val ended = ((demo("215J").active("Europe/Berlin") as Outcome.Ok).value as DateRead.Ended).outcome
        assertEquals(OutcomeReason.CalledOff, ended.reason)
        assertFalse(ended.youWereHere)
        val k = ((demo("215K").active("Europe/Berlin") as Outcome.Ok).value as DateRead.Ended).outcome
        assertTrue(k.youWereHere)
        val l = ((demo("215L").active("Europe/Berlin") as Outcome.Ok).value as DateRead.Ended).outcome
        assertEquals(com.showup.date.CancelOrigin.CallOffExpired, l.cancelEntry)
    }

    @Test
    fun `a request is refused twice, from the other person, and from the meet time on, as the server refuses it`() = runTest {
        val a = demo("215A")
        assertTrue(a.request("demo-date") is com.showup.date.calloff.CallOffResult.Request)
        assertEquals(com.showup.date.calloff.CallOffResult.Refused("call_off_exists"), a.request("demo-date"))
        assertEquals(com.showup.date.calloff.CallOffResult.Refused("call_off_not_sender"), demo("215C").request("demo-date"))
        val late = demo("215A")
        now = now.plus(Duration.ofHours(3))
        assertEquals(com.showup.date.calloff.CallOffResult.Refused("call_off_closed"), late.request("demo-date"))
    }

    @Test
    fun `Agree ends the date as called off, and the answer is refused for the requester and a second time`() = runTest {
        val d = demo("215D")
        val agree = com.showup.date.calloff.CallOffAnswerKind.Agree
        val entry = com.showup.date.calloff.AnswerEntry.DateScreen
        assertEquals(com.showup.date.calloff.CallOffResult.Refused("call_off_requester"), demo("215B").answer("demo-date", agree, entry))
        val first = d.answer("demo-date", agree, entry)
        assertEquals(OutcomeReason.CalledOff, (first as com.showup.date.calloff.CallOffResult.Ended).outcome.reason)
        assertEquals(com.showup.date.calloff.CallOffResult.Refused("date_not_active"), d.answer("demo-date", agree, entry))
    }

    @Test
    fun `Keep the date turns the request to kept, and the date goes on`() = runTest {
        val d = demo("215D")
        val r = d.answer("demo-date", com.showup.date.calloff.CallOffAnswerKind.Keep, com.showup.date.calloff.AnswerEntry.Chat)
        assertEquals(com.showup.date.CallOffStatus.Kept, (r as com.showup.date.calloff.CallOffResult.Request).callOff.status)
        assertTrue(d.read().callOff!!.status == com.showup.date.CallOffStatus.Kept)
        assertNull(d.read().callOffRequest)
    }

    @Test
    fun `Cancel my date from the card cancels with the requester's message, H first on 215H`() = runTest {
        val h = demo("215H")
        assertTrue(h.cancelFromCallOff("demo-date", DevDateDemo.CALL_OFF_CANT_MAKE_IT) is CancelResult.Failed)
        assertTrue(h.cancelFromCallOff("demo-date", DevDateDemo.CALL_OFF_CANT_MAKE_IT) is CancelResult.Cancelled)
        // The server ignores the body for entry calloff_card (SHOWUP-215): any message passes.
        assertTrue(demo("215F").cancelFromCallOff("demo-date", "short") is CancelResult.Cancelled)
    }

    @Test
    fun `Match again is stored and comes back on the outcome`() = runTest {
        val d = demo("215D")
        d.matchAgain("demo-date", com.showup.date.MatchAnswer.No)
        d.matchAgain("demo-date", com.showup.date.MatchAnswer.Yes)
        d.answer("demo-date", com.showup.date.calloff.CallOffAnswerKind.Agree, com.showup.date.calloff.AnswerEntry.Chat)
        val ended = ((d.active("Europe/Berlin") as Outcome.Ok).value as DateRead.Ended).outcome
        assertEquals(com.showup.date.MatchAnswer.Yes, ended.matchAnswerOrNull())
    }

    @Test
    fun `the agree walk ends the date five seconds in, the expire walk lands on L`() = runTest {
        val agree = demo("215-agree")
        assertTrue(agree.active("Europe/Berlin").let { (it as Outcome.Ok).value is DateRead.Active })
        now = now.plusSeconds(6)
        assertEquals(OutcomeReason.CalledOff, (((agree.active("Europe/Berlin") as Outcome.Ok).value as DateRead.Ended).outcome).reason)
        val expire = demo("215-expire")
        now = now.plusSeconds(6)
        val o = ((expire.active("Europe/Berlin") as Outcome.Ok).value as DateRead.Ended).outcome
        assertEquals(com.showup.date.CancelOrigin.CallOffExpired, o.cancelEntry)
    }

    private fun com.showup.date.EndedOutcome.matchAnswerOrNull() = matchAgain
}
