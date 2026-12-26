/*
 * CallOffCard.kt
 * ShowUp · the call-off card in the chat thread (SHOWUP-215), from `CallOffCard` in `screen-call-off-reference.jsx`
 *
 * ONE card whose mode changes in place: A offer, B waiting, D request, F declined, I kept. It takes values and lambdas.
 * A null action is inert (a request is on its way); a failure shows the chat's own send error under the buttons.
 */
package com.showup.date.calloff

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.showup.change.ChangeRetryLine
import com.showup.imhere.FlexPair
import com.showup.chat.ChatCopy
import com.showup.chat.ReasonTone
import com.showup.chat.SystemLine
import com.showup.date.pressableOrInert
import com.showup.designsystem.Elevated
import com.showup.designsystem.Fg
import com.showup.designsystem.Manrope
import com.showup.designsystem.Muted
import com.showup.designsystem.cssLineBox
import com.showup.designsystem.prettyWrap
import com.showup.welcome.BrandIcon
import com.showup.welcome.Icon
import com.showup.date.IconTile
import androidx.compose.ui.graphics.SolidColor

const val CALLOFF_CARD_TAG = "calloff:card"
const val CALLOFF_PRIMARY_TAG = "calloff:primary"
const val CALLOFF_SECONDARY_TAG = "calloff:secondary"
const val CALLOFF_RETRY_TAG = "calloff:retry"

private val HeadStyle = TextStyle(fontFamily = Manrope, fontWeight = FontWeight.Bold, fontSize = 14.sp, lineHeight = (14 * 1.3).sp, color = Fg)
private val BodyStyle = TextStyle(fontFamily = Manrope, fontSize = 12.5.sp, lineHeight = (12.5 * 1.4).sp, color = Muted)

/** What the card says and does. [meet] is the latest agreed meet time on the phone's clock. */
@Composable
fun CallOffCard(
    mode: CardMode,
    name: String,
    meet: String,
    modifier: Modifier = Modifier,
    /** A send is on its way: the buttons stay drawn and answer nothing. */
    sending: Boolean = false,
    /** The last send failed: the chat's send error under the buttons, and [onRetry]. */
    failed: Boolean = false,
    onRetry: () -> Unit = {},
    onOffer: () -> Unit = {},
    onKeepDate: () -> Unit = {},
    onAgree: () -> Unit = {},
    onCancelMyDate: () -> Unit = {},
) {
    if (mode == CardMode.Kept) {
        Box(modifier.testTag(CALLOFF_CARD_TAG).semantics { liveRegion = LiveRegionMode.Polite }) { SystemLine(CallOffCopy.KEPT.format(meet), BrandIcon.Check, success = true) }
        return
    }
    val tone = ReasonTone.DarkRed
    val shape = RoundedCornerShape(16.dp)
    val received = mode == CardMode.Request
    val head = when (mode) {
        CardMode.Offer -> CallOffCopy.OFFER_HEAD
        CardMode.Waiting -> CallOffCopy.WAITING_HEAD
        CardMode.Request -> CallOffCopy.REQUEST_HEAD.format(name)
        else -> CallOffCopy.DECLINED_HEAD.format(name)
    }
    val body: String? = when (mode) {
        CardMode.Offer -> CallOffCopy.OFFER_BODY.format(name, meet)
        CardMode.Waiting -> CallOffCopy.WAITING_BODY.format(name, meet)
        CardMode.Request -> CallOffCopy.REQUEST_BODY.format(name, meet)
        else -> CallOffCopy.DECLINED_BODY.format(meet)
    }
    Column(
        modifier
            .testTag(CALLOFF_CARD_TAG)
            // A mode change (waiting, asked, declined, kept) is announced without a tap.
            .semantics { liveRegion = LiveRegionMode.Polite }
            .fillMaxWidth()
            .background(if (received) tone.bg else Fg.copy(alpha = 0.04f), shape)
            .then(if (received) Modifier.border(1.5.dp, tone.chipBorder, shape) else Modifier)
            // Pad 12 13, plus the 1.5 border the received card draws, which CSS counts in the box.
            .padding(horizontal = if (received) 14.5.dp else 13.dp, vertical = if (received) 13.5.dp else 12.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.Top) {
            Box(Modifier.clearAndSetSemantics {}) {
                IconTile(
                    28.dp, 9.dp, SolidColor(Elevated),
                    if (mode == CardMode.Waiting) BrandIcon.Clock else BrandIcon.Calendar, 15.dp, tone.fg, 2.3f,
                )
            }
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                Text(head, Modifier.cssLineBox(HeadStyle.lineHeight), style = HeadStyle)
                if (body != null) {
                    val text = boldClosing(body)
                    Text(text, Modifier.prettyWrap(text, BodyStyle).cssLineBox(BodyStyle.lineHeight), style = BodyStyle)
                }
            }
        }
        when (mode) {
            CardMode.Offer -> Buttons(
                primary = CallOffCopy.OFFER_BUTTON, onPrimary = if (sending) null else onOffer,
                secondary = null, onSecondary = null, filledFirst = true, tone = tone,
            )
            CardMode.Request -> Buttons(
                primary = CallOffCopy.KEEP_THE_DATE, onPrimary = if (sending) null else onKeepDate,
                secondary = CallOffCopy.AGREE, onSecondary = if (sending) null else onAgree, filledFirst = false, tone = tone,
            )
            CardMode.Declined -> Buttons(
                primary = CallOffCopy.KEEP_THE_DATE, onPrimary = if (sending) null else onKeepDate,
                secondary = CallOffCopy.CANCEL_MY_DATE, onSecondary = if (sending) null else onCancelMyDate, filledFirst = true, tone = tone,
            )
            else -> Unit
        }
        if (failed) ChangeRetryLine(ChatCopy.SEND_FAILED, onRetry = { if (!sending) onRetry() }, tag = CALLOFF_RETRY_TAG)
    }
}

/** The body's `this chat closes` is bold in the reference. */
private fun boldClosing(text: String): AnnotatedString = buildAnnotatedString {
    val key = "this chat closes"
    val at = text.indexOf(key)
    if (at < 0) append(text) else {
        append(text.substring(0, at))
        withStyle(SpanStyle(fontWeight = FontWeight.Bold, color = Fg)) { append(key) }
        append(text.substring(at + key.length))
    }
}

/** Buttons are `flex: 1`, at least 44, pills, 14 / 700: the filled one the tone's ink with white text, the other white with a 1.5 border. */
@Composable
private fun Buttons(
    primary: String, onPrimary: (() -> Unit)?, secondary: String?, onSecondary: (() -> Unit)?,
    filledFirst: Boolean, tone: ReasonTone,
) {
    if (secondary == null) {
        Row(Modifier.fillMaxWidth()) { PillButton(primary, onPrimary, filledFirst, tone, Modifier.weight(1f).testTag(CALLOFF_PRIMARY_TAG)) }
        return
    }
    // The reference's two `flex: 1` siblings (`flex-basis: 0%`, border-box): each starts from its own padding and border (24, and
    // 27 for the outlined one) and they share the rest, so the outlined button is the wider by 3, not halves (FlexPair, as Date 01's).
    FlexPair(
        gap = 8.dp,
        firstBase = if (filledFirst) 24.dp else 27.dp,
        secondBase = if (filledFirst) 27.dp else 24.dp,
        first = { PillButton(primary, onPrimary, filledFirst, tone, Modifier.testTag(CALLOFF_PRIMARY_TAG)) },
        second = { PillButton(secondary, onSecondary, !filledFirst, tone, Modifier.testTag(CALLOFF_SECONDARY_TAG)) },
    )
}

@Composable
private fun PillButton(label: String, onClick: (() -> Unit)?, filled: Boolean, tone: ReasonTone, modifier: Modifier) {
    val pill = RoundedCornerShape(50)
    Box(
        modifier
            .heightIn(min = 44.dp)
            .pressableOrInert(Role.Button, onClick)
            .background(if (filled) tone.fg else Elevated, pill)
            .then(if (filled) Modifier else Modifier.border(1.5.dp, tone.chipBorder, pill))
            .padding(horizontal = 12.dp, vertical = 8.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(
            label, color = if (filled) Elevated else tone.fg, fontFamily = Manrope, fontWeight = FontWeight.Bold,
            fontSize = 14.sp, textAlign = TextAlign.Center,
        )
    }
}
