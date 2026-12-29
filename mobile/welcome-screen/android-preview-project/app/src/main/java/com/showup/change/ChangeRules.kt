/*
 * ChangeRules.kt
 * ShowUp · Date 05's rules, as plain functions (SHOWUP-196)
 *
 * When Change meet time shows, the chat's chips, the deadline, the labels. No view, so each
 * is tested without one (`ChangeRulesTest`); Swift has the same functions under the same names.
 */
package com.showup.change

import com.showup.AppRoute
import com.showup.chat.ChatReason
import com.showup.chat.ChipSurface
import com.showup.date.ActiveDate
import com.showup.search.meetTime
import java.time.Instant
import java.time.ZoneId

/**
 * How long before the BINDING meet time a suggestion can no longer be answered. Meet - 0:45 since the proof rules (3) and
 * Date 01's update; it was 0:30 under Date 05, and the Date screen's pill already closed at 0:45.
 */
private const val DEADLINE_MINUTES = 45L

/** The answer deadline: the binding meet time less 0:45, counted from the binding time, never the suggested one. */
fun changeDeadline(binding: Instant): Instant = binding.minusSeconds(DEADLINE_MINUTES * 60)

/** The last slot the server sent, `{latest}`; null when it sent none. */
fun latestSlot(slots: List<Instant>): Instant? = slots.maxOrNull()

/** `HH:mm` on the phone's clock: every `{time}`, `{deadline}`, `{latest}` and slot (R19), as `meetTime` reads it. */
fun changeClock(at: Instant, zone: ZoneId): String = meetTime(at, zone)

/**
 * Whether a new meet time can still be suggested: the one check behind Date 01's pill, the chat's chip and its cancel
 * guide, Date 07's sheet and the card's `Suggest another`. The answer is the SERVER's ([ActiveDate.changeAllowed]: before
 * the cutoff, nobody here yet, a later slot exists); the phone only lets it lapse as the clock passes meet - 0:45, so
 * every one of them hides in place between two reads.
 */
fun changeOpen(date: ActiveDate?, now: Instant): Boolean =
    date != null && date.changeAllowed && now < changeDeadline(date.meetAt)

/**
 * The chips the start grid and the dock show (SHOWUP-220): one that can do nothing any more is hidden, never dead.
 * `Change meet time` while [changeOpen]; `I can't make it today` until the meet time and the viewer's own I'm here (after
 * either, sending it would take Cancel my date away and leave no way out); every other chip always.
 */
fun visibleReasons(date: ActiveDate?, now: Instant): List<ChatReason> = ChatReason.entries.filter {
    when (it) {
        ChatReason.ChangeTime -> changeOpen(date, now)
        ChatReason.CantMakeIt -> date != null && now < date.meetAt && !date.youHere
        else -> true
    }
}

/**
 * The picker a chip or the Date screen's pill opens, with its §42 entry -- `coordinate_tile` for the pill, `chat_chip` for
 * the grid and the dock. Null for a chip that opens no picker.
 */
fun changePickerRoute(reason: ChatReason, surface: ChipSurface): AppRoute.ChangePicker? {
    if (reason != ChatReason.ChangeTime) return null
    val entry = if (surface == ChipSurface.CoordinateCard) ChangeEntry.CoordinateTile else ChangeEntry.ChatChip
    return AppRoute.ChangePicker(entry.wire)
}

/** `Suggest another` on the card [answersId] in the thread: the picker, entry `counter_thread` (§42). */
fun counterThreadRoute(answersId: String) = AppRoute.ChangePicker(ChangeEntry.CounterThread.wire, answersId)

/** `Suggest another` on the request card while the chat is locked: the picker, entry `counter_card` (§42). */
fun counterCardRoute(answersId: String) = AppRoute.ChangePicker(ChangeEntry.CounterCard.wire, answersId)

/** `Café`, `Bar`, `Restaurant`: a retired place card reads `{Type} · {address}`. */
fun placeTypeLabel(type: PlaceType): String = when (type) {
    PlaceType.Cafe -> "Café"
    PlaceType.Bar -> "Bar"
    PlaceType.Restaurant -> "Restaurant"
}
