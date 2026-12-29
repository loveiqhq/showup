/*
 * ChangeRulesTest.kt
 * ShowUp · Date 05's pure rules (SHOWUP-196, 220, 221): the deadline, when Change meet time shows, the chat's chips
 */
package com.showup.change

import com.showup.AppRoute
import com.showup.chat.ChatReason
import com.showup.chat.ChatSamples
import com.showup.chat.ChipSurface
import com.showup.imhere.hereAt
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.Instant
import java.time.ZoneId

class ChangeRulesTest {
    private val date = ChatSamples.DATE.copy(changeAllowed = true)
    private val meet = date.meetAt
    private val cutoff = meet.minusSeconds(45 * 60)

    @Test
    fun `the place types read Cafe, Bar and Restaurant`() {
        assertEquals(listOf("Café", "Bar", "Restaurant"), PlaceType.entries.map(::placeTypeLabel))
    }

    @Test
    fun `the deadline is the binding time less 45 minutes`() {
        assertEquals(Instant.parse("2026-11-17T17:15:00Z"), changeDeadline(Instant.parse("2026-11-17T18:00:00Z")))
    }

    @Test
    fun `the latest slot is the last the server sent, and none when it sent none`() {
        val slots = listOf(meet, meet.plusSeconds(1800), meet.plusSeconds(900))
        assertEquals(meet.plusSeconds(1800), latestSlot(slots))
        assertNull(latestSlot(emptyList()))
    }

    @Test
    fun `a change is open while the server allows it and only until meet minus 45, to the second`() {
        assertTrue(changeOpen(date, cutoff.minusSeconds(1)))
        assertFalse(changeOpen(date, cutoff))
        assertFalse(changeOpen(date.copy(changeAllowed = false), cutoff.minusSeconds(3600)))
        assertFalse(changeOpen(null, cutoff.minusSeconds(3600)))
    }

    @Test
    fun `the phone never opens a change the server closed, however many slots the payload lists`() {
        val closed = date.copy(changeAllowed = false, change = DateChange(listOf(meet.plusSeconds(900)), null, emptyList()))
        assertFalse(changeOpen(closed, cutoff.minusSeconds(3600)))
    }

    private val all = ChatReason.entries.toList()

    @Test
    fun `all seven chips while a change is possible, in the grid's order`() {
        assertEquals(7, all.size)
        assertEquals(all, visibleReasons(date, cutoff.minusSeconds(1)))
    }

    @Test
    fun `Change meet time goes at meet minus 45, leaving no gap in the order`() {
        assertEquals(all - ChatReason.ChangeTime, visibleReasons(date, cutoff))
    }

    @Test
    fun `I can't make it today goes at the meet time, to the second`() {
        assertTrue(ChatReason.CantMakeIt in visibleReasons(date, meet.minusSeconds(1)))
        assertEquals(all - ChatReason.ChangeTime - ChatReason.CantMakeIt, visibleReasons(date, meet))
    }

    @Test
    fun `I can't make it today goes with the viewer's own I'm here and stays with the other person's`() {
        val now = meet.minusSeconds(300)
        assertFalse(ChatReason.CantMakeIt in visibleReasons(date.copy(imHere = hereAt(meet, you = true)), now))
        assertTrue(ChatReason.CantMakeIt in visibleReasons(date.copy(imHere = hereAt(meet, partnerAt = now)), now))
    }

    @Test
    fun `a chip or the pill opens the time picker with the entry that names where it was tapped`() {
        assertEquals(AppRoute.ChangePicker("chat_chip"), changePickerRoute(ChatReason.ChangeTime, ChipSurface.Entry))
        assertEquals(AppRoute.ChangePicker("chat_chip"), changePickerRoute(ChatReason.ChangeTime, ChipSurface.Dock))
        assertEquals(AppRoute.ChangePicker("coordinate_tile"), changePickerRoute(ChatReason.ChangeTime, ChipSurface.CoordinateCard))
        assertNull(changePickerRoute(ChatReason.RunningLate, ChipSurface.Dock))
    }

    @Test
    fun `Suggest another carries the suggestion it answers, from the thread and from the request card`() {
        assertEquals(AppRoute.ChangePicker("counter_thread", "s1"), counterThreadRoute("s1"))
        assertEquals(AppRoute.ChangePicker("counter_card", "s1"), counterCardRoute("s1"))
    }

    @Test
    fun `the times are local clock times`() {
        assertEquals("19:00", changeClock(Instant.parse("2026-11-17T18:00:00Z"), ZoneId.of("Europe/Berlin")))
    }
}
