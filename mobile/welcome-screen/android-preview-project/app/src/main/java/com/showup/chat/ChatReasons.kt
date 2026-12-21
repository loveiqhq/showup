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
import com.showup.designsystem.OrangeFg

/**
 * The reference's `REASON_TONES`: the ink, the panel fill and the chip border of each tone. Two
 * colours are imported under another name because the entries `Orange` and `Danger` shadow them here.
 * [accent] is the tone's decorative orange (rail, tag dot, pulse ring: no text on it, so 3:1 is enough); it is [fg] unless a tone's
 * ink had to be darkened for text contrast, as [CallOff]'s was.
 */
enum class ReasonTone(val fg: Color, val bg: Color, val chipBorder: Color, val accent: Color = fg) {
    Violet(Purple, Purple.copy(alpha = 0.10f), Purple.copy(alpha = 0.20f)),
    Orange(OrangeInk, OrangeInk.copy(alpha = 0.11f), OrangeInk.copy(alpha = 0.22f)),
    // The call-off card (Date 11 J): the orange tone with an ink that passes AA for its tag, `Keep the date` and the white label on `Agree`.
    CallOff(OrangeFg, OrangeInk.copy(alpha = 0.11f), OrangeInk.copy(alpha = 0.22f), OrangeInk),
    Danger(DangerFg, DangerInk.copy(alpha = 0.10f), DangerInk.copy(alpha = 0.22f)),
    DarkRed(ReasonDarkRed, ReasonDarkRed.copy(alpha = 0.09f), ReasonDarkRed.copy(alpha = 0.28f)),
}

/**
 * One chip, in the grid's order: its §40 wire value, the ticket's label and the draft its tap puts in
 * the composer. Three have no draft: the two changes are Date 05's, and "I can't make it today" is
 * written by the person after the guide, never pre-filled. [shown] is false for a chip whose ticket
 * has not shipped; all eight have. The two changes are shipped but GATED at run time (Date 05 R7, `ChangeRules`
 * `visibleReasons`): the payload decides whether they show, so [SHOWN_REASONS] is what exists, not what is drawn.
 */
enum class ChatReason(
    val wire: String,
    val label: String,
    val draft: String?,
    val icon: BrandIcon,
    val tone: ReasonTone,
    val shown: Boolean,
) {
    OnMyWay("on_my_way", "I'm on my way", "On my way now — see you in a few!", BrandIcon.Navigation, ReasonTone.Orange, true),
    Arrived("arrived", "I arrived at the spot", "I'm here at the meeting spot — see you soon!", BrandIcon.Check, ReasonTone.Orange, true),
    CantFind("cant_find", "I can't spot you", "I'm here but can't spot you — where are you sitting?", BrandIcon.Binoculars, ReasonTone.Orange, true),
    WhenArrive("when_arrive", "When will you arrive?", "When do you think you'll get here?", BrandIcon.Walking, ReasonTone.Orange, true),
    ChangeTime("change_time", "Change meet time", null, BrandIcon.Clock, ReasonTone.Violet, true),
    ChangePlace("change_place", "Change location", null, BrandIcon.MapPin, ReasonTone.Violet, true),
    RunningLate("running_late", "I'm running late", "Running about 10 min late — sorry! Almost there.", BrandIcon.Hourglass, ReasonTone.Orange, true),
    CantMakeIt("cant_make_it", "I can't make it today", null, BrandIcon.Frown, ReasonTone.DarkRed, true),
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

/** The chips that exist, in the grid's order. What a screen draws is `visibleReasons`: the two changes need the payload. */
val SHOWN_REASONS: List<ChatReason> = ChatReason.entries.filter { it.shown }
