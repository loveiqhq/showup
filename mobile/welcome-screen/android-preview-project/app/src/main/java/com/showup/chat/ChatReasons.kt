/*
 * ChatReasons.kt
 * ShowUp · the chat's reasons, built once (SHOWUP-194, Date 02)
 *
 * The reference's `CHAT_REASONS` and `REASON_TONES` (screen-chat-reference.jsx), keyed by the
 * registry's §40 `chat_reason` wire values. The Date screen's unread card, the chat's chips and
 * bubbles, and Dates 03 and 05 all read this one table: 193 kept a copy keyed by the server's old
 * names, and a copy is how a renamed reason silently draws the wrong badge.
 */
package com.showup.chat

import androidx.compose.ui.graphics.Color
import com.showup.designsystem.DangerFg
import com.showup.designsystem.Purple
import com.showup.designsystem.ReasonDarkRed
import com.showup.welcome.BrandIcon
import com.showup.designsystem.Danger as DangerInk
import com.showup.designsystem.Orange as OrangeInk

/**
 * The reference's `REASON_TONES`: the ink, the panel fill and the chip border of each tone. Two
 * colours are imported under another name because the entries `Orange` and `Danger` shadow them here.
 */
enum class ReasonTone(val fg: Color, val bg: Color, val chipBorder: Color) {
    Violet(Purple, Purple.copy(alpha = 0.10f), Purple.copy(alpha = 0.20f)),
    Orange(OrangeInk, OrangeInk.copy(alpha = 0.11f), OrangeInk.copy(alpha = 0.22f)),
    Danger(DangerFg, DangerInk.copy(alpha = 0.10f), DangerInk.copy(alpha = 0.22f)),
    DarkRed(ReasonDarkRed, ReasonDarkRed.copy(alpha = 0.09f), ReasonDarkRed.copy(alpha = 0.28f)),
}

/**
 * One chip, in the grid's order: its §40 wire value, the ticket's label and the draft its tap puts in
 * the composer. Two have no draft: the change opens Date 05's picker, and "I can't make it today" is
 * written by the person after the guide, never pre-filled. Which of them a screen draws right now is
 * `visibleReasons` (`ChangeRules`).
 */
enum class ChatReason(
    val wire: String,
    val label: String,
    val draft: String?,
    val icon: BrandIcon,
    val tone: ReasonTone,
) {
    OnMyWay("on_my_way", "I'm on my way", "On my way now — see you in a few!", BrandIcon.Navigation, ReasonTone.Orange),
    Arrived("arrived", "I arrived", "I'm here at the meeting point — see you soon!", BrandIcon.Check, ReasonTone.Orange),
    CantFind("cant_find", "I can't spot you", "I'm here but can't spot you — where are you sitting?", BrandIcon.Binoculars, ReasonTone.Orange),
    WhenArrive("when_arrive", "When will you arrive?", "When do you think you'll get here?", BrandIcon.Walking, ReasonTone.Orange),
    ChangeTime("change_time", "Change meet time", null, BrandIcon.Clock, ReasonTone.Violet),
    RunningLate("running_late", "I'm running late", "Running about 10 min late — sorry! Almost there.", BrandIcon.Hourglass, ReasonTone.Orange),
    CantMakeIt("cant_make_it", "I can't make it today", null, BrandIcon.Frown, ReasonTone.DarkRed),
    ;

    companion object {
        /**
         * The chip a wire value names, or null for none: a message sent with no chip, and a name this
         * build does not know. Null, not the reference's first-entry fallback -- a badge saying "I'm
         * on my way" over a message that never said so is worse than no badge.
         */
        fun fromWire(wire: String?): ChatReason? = entries.firstOrNull { it.wire == wire }
    }
}
