/*
 * DateRulesTest.kt
 * ShowUp · the Date screen's rules, with no UI (SHOWUP-193)
 */
package com.showup.date

import com.showup.change.ChangeKind
import com.showup.change.ChangeStatus
import com.showup.change.ChangeSuggestion
import com.showup.chat.ChatReason
import com.showup.designsystem.ShowUpRecord
import com.showup.imhere.hereAt
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.Instant
import java.time.ZoneId

class DateRulesTest {
    private val berlin = ZoneId.of("Europe/Berlin")
    private val meet = Instant.parse("2026-11-03T18:00:00Z") // 19:00 in Berlin
    private val unlock = Instant.parse("2026-11-03T16:30:00Z") // 17:30 in Berlin
    private val unread = DateUnread(1, ChatReason.RunningLate, "Ten minutes late!", Instant.parse("2026-11-03T17:10:00Z"))
    private val place = DatePlace("Cafe Krone", "Oranienstrasse 42, Kreuzberg")

    private fun date(
        place: DatePlace? = this.place,
        meetDay: String = "today",
        name: String = "Leonie",
        changeAllowed: Boolean = false,
        endsEnabled: Boolean = true,
        youHere: Boolean = false,
        met: Boolean = false,
        gone: CancelLinkGone? = null,
        callOff: CallOff? = null,
        coordinateOpen: Boolean = false,
    ) = ActiveDate(
        id = "d1", meetAt = meet, meetDay = meetDay, unlockAt = unlock, coordinateOpen = coordinateOpen,
        place = place,
        match = DateMatch("u2", name, 28, "Neukölln", 1, null, ShowUpRecord(4, 5)),
        motivationYou = "long_term", motivationThem = "long_term",
        sharedVibes = emptyList(), sharedInterests = emptyList(), unread = null, chatTutorialSeen = false,
        endsEnabled = endsEnabled, imHere = hereAt(meet, you = youHere, met = met),
        changeAllowed = changeAllowed, cancelLinkGone = gone, callOff = callOff,
    )

    // ── the state ───────────────────────────────────────────────────────────

    @Test
    fun `a hyphenated name or district may break after its hyphen, as CSS and iOS break it`() {
        assertEquals("Maximiliana-\u200BKonstantina", breakAfterHyphens("Maximiliana-Konstantina"))
        assertEquals("Friedrichshain-\u200BKreuzberg", breakAfterHyphens("Friedrichshain-Kreuzberg"))
        assertEquals("Leonie", breakAfterHyphens("Leonie"))
        // Already breakable: never a second mark.
        assertEquals("Anna-\u200BLena", breakAfterHyphens("Anna-\u200BLena"))
    }

    @Test
    fun `the state flips exactly at meet minus 1h30`() {
        assertEquals(DateState.Locked, dateState(unlock.minusSeconds(1), unlock, null))
        assertEquals(DateState.Available, dateState(unlock, unlock, null))
        assertEquals(DateState.Unread, dateState(unlock, unlock, unread))
    }

    @Test
    fun `an unread message never hoists the card while it is still locked`() {
        assertEquals(DateState.Locked, dateState(unlock.minusSeconds(60), unlock, unread))
    }

    @Test
    fun `minutes before start count from the agreed time, negative after, toward zero`() {
        assertEquals(90, minutesBeforeStart(meet, unlock))
        assertEquals(0, minutesBeforeStart(meet, meet))
        assertEquals(-15, minutesBeforeStart(meet, meet.plusSeconds(15 * 60)))
        assertEquals(89, minutesBeforeStart(meet, meet.minusSeconds(89 * 60 + 30)))
        assertEquals(0, minutesBeforeStart(meet, meet.plusSeconds(30)))
    }

    // ── the copy that depends on values ─────────────────────────────────────

    @Test
    fun `the locked line names the unlock time, and tomorrow when the date is tomorrow`() {
        // "If the date is tomorrow" -- the date's own day, the same `{day}` the headline shows, never
        // the calendar day of the unlock (which disagreed with the headline before 7am and near midnight).
        assertEquals("Messaging available from 17:30", lockedLine("today", unlock, berlin))
        assertEquals("Messaging available tomorrow from 17:30", lockedLine("tomorrow", unlock, berlin))
    }

    @Test
    fun `the server's open chat opens the card even when the phone's clock is behind`() {
        // Spec section 3: the device clock flips the card, the foreground re-read corrects it.
        assertEquals(DateState.Available, dateState(unlock.minusSeconds(600), unlock, null, coordinateOpen = true))
        assertEquals(DateState.Unread, dateState(unlock.minusSeconds(600), unlock, unread, coordinateOpen = true))
        assertEquals(DateState.Locked, dateState(unlock.minusSeconds(600), unlock, null, coordinateOpen = false))
    }

    @Test
    fun `the chat the server has opened shows Available whatever the clock says, and stays Locked while it has not`() {
        // The server's `coordinateOpen` (meet - 1:30, 8 Dec 2026) is the whole answer before unlock: the device clock has no say.
        val threeHoursBefore = meet.minusSeconds(3 * 3600)
        assertEquals(DateState.Available, dateState(threeHoursBefore, unlock, null, coordinateOpen = true))
        assertEquals(DateState.Locked, dateState(threeHoursBefore, unlock, null, coordinateOpen = false))
    }

    @Test
    fun `the share text is the ticket's sentence, and drops the place when there is none`() {
        assertEquals(
            "I'm meeting Leonie today at 19:00 at Cafe Krone, Oranienstrasse 42, Kreuzberg.",
            shareText(date(), berlin),
        )
        assertEquals(
            "I'm meeting Leonie tomorrow at 19:00 at Cafe Krone.",
            shareText(date(place = DatePlace("Cafe Krone", null), meetDay = "tomorrow"), berlin),
        )
        assertEquals("I'm meeting Leonie today at 19:00.", shareText(date(place = null), berlin))
    }

    @Test
    fun `the calendar event is Date with name, one hour, at the place and address`() {
        assertEquals(
            CalendarEvent("Date with Leonie", meet, meet.plusSeconds(3600), "Cafe Krone, Oranienstrasse 42, Kreuzberg"),
            calendarEvent(date()),
        )
        assertNull(calendarEvent(date(place = null)).location)
    }

    @Test
    fun `copy writes place comma address, or the name alone`() {
        assertEquals("Cafe Krone, Oranienstrasse 42, Kreuzberg", placeText(place))
        assertEquals("Cafe Krone", placeText(DatePlace("Cafe Krone", null)))
    }

    @Test
    fun `the unread time is now under a minute, then the clock time`() {
        val sent = Instant.parse("2026-11-03T17:10:00Z")
        assertEquals("now", unreadTime(sent, sent.plusSeconds(59), berlin))
        assertEquals("18:10", unreadTime(sent, sent.plusSeconds(60), berlin))
    }

    @Test
    fun `the about line is area and distance, rounded as Search rounds, and absent with neither`() {
        assertEquals("Neukölln · ~1 km away", aboutLine("Neukölln", 1))
        assertEquals("Neukölln · < 1 km away", aboutLine("Neukölln", 0))
        assertEquals("~3 km away", aboutLine(null, 3))
        assertEquals("Neukölln", aboutLine("Neukölln", null))
        assertNull(aboutLine(null, null))
    }

    @Test
    fun `the intent line shows only when both motivations are the same`() {
        assertTrue(intentShared("long_term", "long_term"))
        assertFalse(intentShared("long_term", "casual"))
        assertFalse(intentShared(null, null))
        assertFalse(intentShared("long_term", null))
    }

    @Test
    fun `how the date works opens with the agreed place and time`() {
        assertEquals("Meet at Cafe Krone at 19:00", worksMeetLine(date(), berlin))
        assertEquals("Meet at 19:00", worksMeetLine(date(place = null), berlin))
    }

    @Test
    fun `the meeting headline puts the day in its own run`() {
        assertEquals("You and Leonie are meeting " to "today", meetingHeadline("Leonie", "today"))
    }

    @Test
    fun `the unread tag says New message for one and n new for more`() {
        assertEquals("New message", unreadTag(1))
        assertEquals("3 new", unreadTag(3))
    }

    // ── the chips' icons, as the sheet draws them ───────────────────────────

    @Test
    fun `in common, the shared intent carries the heart and the interests carry none`() {
        val chips = commonChips(date().copy(sharedInterests = listOf("reading", "hiking")))
        assertEquals(
            listOf("Long-term partner" to com.showup.welcome.BrandIcon.Heart, "Reading" to null, "Hiking" to null),
            chips,
        )
    }

    @Test
    fun `in common has no intent chip when the motivations differ`() {
        val chips = commonChips(date().copy(motivationThem = "casual", sharedInterests = listOf("reading")))
        assertEquals(listOf("Reading" to null), chips)
    }

    @Test
    fun `only the three vibes the reference draws carry an icon`() {
        assertEquals(com.showup.welcome.BrandIcon.Coffee, vibeIcon("coffee_chat"))
        assertEquals(com.showup.welcome.BrandIcon.Navigation, vibeIcon("nature_walk"))
        assertEquals(com.showup.welcome.BrandIcon.Flame, vibeIcon("playful"))
        assertNull(vibeIcon("deep_talk"))
        assertNull(vibeIcon("sunset"))
    }

    // ── Date 01 update (SHOWUP-212): the pill, the link or its quiet line, the call-off slot ──────

    private val request = ChangeSuggestion(
        id = "s1", kind = ChangeKind.Time, byYou = false,
        time = meet.plusSeconds(1800), place = null, wasTime = meet, wasPlaceName = null,
        deadline = meet.minusSeconds(45 * 60), createdAt = unlock, status = ChangeStatus.Pending,
    )
    private val callOff = CallOff(sentAt = Instant.parse("2026-11-03T16:39:00Z"), deadline = Instant.parse("2026-11-03T18:00:00Z"))

    @Test
    fun `the pill shows in A while the server allows it, up to but not at meet minus 45`() {
        val d = date(changeAllowed = true)
        assertEquals(45L, CHANGE_PILL_CLOSES_MIN)
        assertTrue(changePillShown(d, DateState.Locked, meet.minusSeconds(45 * 60 + 1)))
        assertFalse(changePillShown(d, DateState.Locked, meet.minusSeconds(45 * 60)))
        assertFalse(changePillShown(d, DateState.Locked, meet))
    }

    @Test
    fun `the pill is A's alone, and the server's word`() {
        val now = meet.minusSeconds(3 * 3600)
        assertFalse(changePillShown(date(changeAllowed = true), DateState.Available, now))
        assertFalse(changePillShown(date(changeAllowed = true), DateState.Unread, now))
        assertFalse(changePillShown(date(changeAllowed = false), DateState.Locked, now))
    }

    @Test
    fun `a hoisted request or call-off takes the slot, and the pill with it`() {
        val now = meet.minusSeconds(3 * 3600)
        assertFalse(changePillShown(date(changeAllowed = true).copy(changeRequest = request), DateState.Locked, now))
        assertFalse(changePillShown(date(changeAllowed = true, callOff = callOff), DateState.Locked, now))
    }

    @Test
    fun `the link shows while the ends are on, nobody is yet here for you, and it is not gone`() {
        assertEquals(CancelSlot.Link, cancelSlot(date(), DateState.Locked, berlin))
        assertEquals(CancelSlot.Link, cancelSlot(date(), DateState.Available, berlin))
    }

    @Test
    fun `no link and no line once your own I'm here is stored, by a tap, a scan or being confirmed`() {
        for (d in listOf(date(youHere = true), date(youHere = true, met = true), date(youHere = true, gone = CancelLinkGone.CantMakeIt))) {
            assertEquals(CancelSlot.None, cancelSlot(d, DateState.Available, berlin))
        }
    }

    @Test
    fun `no link and no line while the ends are off`() {
        assertEquals(CancelSlot.None, cancelSlot(date(endsEnabled = false), DateState.Locked, berlin))
        assertEquals(CancelSlot.None, cancelSlot(date(endsEnabled = false, gone = CancelLinkGone.SuggestedTime), DateState.Locked, berlin))
    }

    @Test
    fun `I, you told the match you cannot make it`() {
        assertEquals(
            CancelSlot.QuietLine("You told Leonie you can't make it today. To end the date, call it off together in the chat."),
            cancelSlot(date(gone = CancelLinkGone.CantMakeIt), DateState.Available, berlin),
        )
    }

    @Test
    fun `H, you suggested another time, before and after the chat opens`() {
        assertEquals(
            CancelSlot.QuietLine("You suggested another time. If you can't make it after all, call it off together in the chat once it opens at 17:30."),
            cancelSlot(date(gone = CancelLinkGone.SuggestedTime), DateState.Locked, berlin),
        )
        val open = "You suggested another time. If you can't make it after all, call it off together in the chat."
        assertEquals(CancelSlot.QuietLine(open), cancelSlot(date(gone = CancelLinkGone.SuggestedTime), DateState.Available, berlin))
        assertEquals(CancelSlot.QuietLine(open), cancelSlot(date(gone = CancelLinkGone.SuggestedTime), DateState.Unread, berlin))
    }

    @Test
    fun `the server's open chat gives the chat-open line even while the phone's clock is before the unlock`() {
        val d = date(gone = CancelLinkGone.SuggestedTime, coordinateOpen = true)
        val state = dateState(unlock.minusSeconds(60), unlock, null, d.coordinateOpen)
        assertEquals(DateState.Available, state)
        assertEquals(
            CancelSlot.QuietLine("You suggested another time. If you can't make it after all, call it off together in the chat."),
            cancelSlot(d, state, berlin),
        )
    }

    @Test
    fun `How the date works row 2 reads the I'm here window the bar reads`() {
        assertEquals("From 18:50 to 19:30.", worksWindowLine(date(), berlin))
    }

    @Test
    fun `the call-off ranks after the other person's I'm here and before the request`() {
        assertTrue(hoisted(DateState.Available, null, null, callOff))
        assertTrue(hoisted(DateState.Locked, Instant.EPOCH, null, callOff))
        assertTrue(hoisted(DateState.Locked, null, request, callOff))
        assertFalse(hoisted(DateState.Available, null, null, null))
        assertTrue(callOffShown(date(callOff = callOff).copy(changeRequest = request), null))
        assertFalse(callOffShown(date(callOff = callOff), Instant.EPOCH))
        assertFalse(callOffShown(date(), null))
        assertFalse(requestShown(date(callOff = callOff).copy(changeRequest = request), null))
        assertTrue(requestShown(date().copy(changeRequest = request), null))
    }

    @Test
    fun `every Date 01 string is the ticket's`() {
        assertEquals("Your meeting point:", DateCopy.MEETING_POINT)
        assertEquals("Request to change the meet time.", DateCopy.COORD_CHANGE_LINE)
        assertEquals("Cancel my date", DateCopy.CANCEL_DATE)
        assertEquals("Halfway between you.", DateCopy.WORKS_MEET_SUB)
        assertEquals("Tap I'm here at the meeting point", DateCopy.WORKS_IM_HERE)
        assertEquals("From %s to %s.", DateCopy.WORKS_IM_HERE_SUB)
        assertEquals("30 minutes, no pressure", DateCopy.WORKS_THIRTY)
        assertEquals("Stay if you're vibing, leave with a smile.", DateCopy.WORKS_THIRTY_SUB)
        assertEquals("End the date in the app when you\u2019re done", DateCopy.WORKS_END)
        assertEquals("Tap End date when your date is over.", DateCopy.WORKS_END_SUB)
        assertEquals("Call it off?", DateCopy.CALLOFF_TAG)
        assertEquals("Keep the date", DateCopy.KEEP_THE_DATE)
        assertEquals("Agree", DateCopy.AGREE_CALLOFF)
        assertEquals(
            "Leonie can't make it today and asks to call the date off together. If you agree, it won't count for either of you, and your chat with Leonie closes.",
            DateCopy.CALLOFF_BODY.format("Leonie"),
        )
        assertEquals(
            "No answer by 19:00 counts as Leonie's cancel.",
            DateCopy.CALLOFF_DEADLINE_LEAD + "19:00" + DateCopy.CALLOFF_DEADLINE_TAIL.format("Leonie"),
        )
        assertEquals("Change meet time", ChatReason.ChangeTime.label)
    }
}
