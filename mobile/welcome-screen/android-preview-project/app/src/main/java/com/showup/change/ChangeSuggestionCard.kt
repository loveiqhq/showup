/*
 * ChangeSuggestionCard.kt
 * ShowUp · the suggestion in the thread (SHOWUP-196, Date 05 C, F, H, L), `ChangeSuggestionCard` of
 * `screen-change-update-reference.jsx`, with its numbers (SHOWUP-221: Keep the original, kept, retired)
 *
 * A structured message, not a text one: mine right, theirs left, 84 % of the thread, radius 20, a 1.5 violet
 * border at 22 %, the small shadow. The header names who and what, the value is Lora 24 with the old one struck
 * beside it, and the footer is the status: waiting (with the compact binding note), the deadline box with
 * `Suggest another`, `I agree` and `Keep the original`, agreed, kept, replaced, expired or retired. The last four sit at .55.
 *
 * The card holds no state: [agreeing] (the request is on its way: every button inert, `I agree` at .6) and
 * [failed] (L: the red line, which retries) come from the chat's model, which changes nothing else until
 * the server confirms; [keeping] is the same for `Keep the original`. [bindingTime] is the date's CURRENT meet time --
 * a pending suggestion does not move it.
 */
package com.showup.change

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.disabled
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.showup.chat.messageTime
import com.showup.date.DrawnSmall
import com.showup.date.pressable
import com.showup.designsystem.AmberInk
import com.showup.designsystem.AmberNote
import com.showup.designsystem.BaselineWrap
import com.showup.designsystem.Border
import com.showup.designsystem.BorderSoft
import com.showup.designsystem.Elevated
import com.showup.imhere.FlexPair
import com.showup.designsystem.Fg
import com.showup.designsystem.FgSubtle
import com.showup.designsystem.Lora
import com.showup.designsystem.Manrope
import com.showup.designsystem.Muted
import com.showup.designsystem.Purple
import com.showup.designsystem.ShadowCta
import com.showup.designsystem.ShadowSm
import com.showup.designsystem.SuccessFg
import com.showup.designsystem.SunsetStops
import com.showup.designsystem.cssLineBox
import com.showup.designsystem.roundedShadows
import com.showup.search.cssLinearGradient
import com.showup.welcome.BrandIcon
import com.showup.welcome.Icon
import java.time.Instant
import java.time.ZoneId

fun changeCardTag(id: String) = "change-card-$id"
const val CHANGE_CARD_AGREE_TAG = "change-card-agree"
const val CHANGE_CARD_COUNTER_TAG = "change-card-counter"
const val CHANGE_CARD_KEEP_TAG = "change-card-keep"
const val CHANGE_CARD_RETRY_TAG = "change-card-retry"
const val CHANGE_CARD_VALUE_TAG = "change-card-value"
const val CHANGE_CARD_WAS_TAG = "change-card-was"


private val HeaderText = TextStyle(fontFamily = Manrope, fontWeight = FontWeight.ExtraBold, fontSize = 11.sp, letterSpacing = 0.06.sp, color = Purple)
private val ValueText = TextStyle(fontFamily = Lora, fontWeight = FontWeight.Bold, fontSize = 24.sp, lineHeight = (24 * 1.1).sp, color = Fg)
private val WasText = TextStyle(fontFamily = Manrope, fontSize = 13.sp, color = FgSubtle, textDecoration = TextDecoration.LineThrough)
private val TypeLine = TextStyle(fontFamily = Manrope, fontSize = 12.5.sp, color = Muted)
/** Kept, replaced and retired: one quiet line, 12.5 / 600. */
private val SettledText = TextStyle(fontFamily = Manrope, fontWeight = FontWeight.SemiBold, fontSize = 12.5.sp, color = Muted)
private val StampText = TextStyle(fontFamily = Manrope, fontWeight = FontWeight.SemiBold, fontSize = 11.sp, color = FgSubtle)

/** A label's room to its pill's end: the browser button's own 6 and the 1 px border. At 10 the pair stacked on a 375 phone. */
private val LABEL_PAD = 7.dp

@Composable
fun ChangeSuggestionCard(
    suggestion: ChangeSuggestion,
    name: String,
    bindingTime: Instant,
    zone: ZoneId,
    agreeing: Boolean,
    keeping: Boolean,
    /** The red line under the buttons, or null: which answer did not land, and what a tap sends again. */
    failed: Pair<String, () -> Unit>?,
    onAgree: () -> Unit,
    onKeep: () -> Unit,
    /** Null once a new suggestion can no longer be made (cutoff, an I'm here): `I agree` and `Keep the original` are left. */
    onCounter: (() -> Unit)?,
    modifier: Modifier = Modifier,
) {
    val mine = suggestion.byYou
    val isTime = suggestion.kind == ChangeKind.Time
    val faded = suggestion.status != ChangeStatus.Pending && suggestion.status != ChangeStatus.Agreed
    val value = if (isTime) suggestion.time?.let { changeClock(it, zone) }.orEmpty() else suggestion.place?.name.orEmpty()
    val was = if (isTime) changeClock(suggestion.wasTime, zone) else suggestion.wasPlaceName.orEmpty()
    val deadline = changeClock(suggestion.deadline, zone)
    val shape = RoundedCornerShape(20.dp)
    Row(modifier.fillMaxWidth(), horizontalArrangement = if (mine) Arrangement.End else Arrangement.Start) {
        Column(
            Modifier
                .fillMaxWidth(0.84f)
                .alpha(if (faded) 0.55f else 1f)
                .testTag(changeCardTag(suggestion.id))
                .semantics(mergeDescendants = true) {}
                .roundedShadows(SolidColor(Elevated), 20.dp, ShadowSm)
                .clip(shape)
                .background(Elevated)
                .border(1.5.dp, Purple.copy(alpha = 0.22f), shape)
                // CSS counts the border in the box: everything inside starts 1.5 in.
                .padding(1.5.dp),
        ) {
            Column(Modifier.padding(start = 14.dp, end = 14.dp, top = 12.dp, bottom = 13.dp)) {
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                    Icon(if (isTime) BrandIcon.Clock else BrandIcon.MapPin, 13.dp, tint = Purple, strokeWidth = 2.4f)
                    val who = if (mine) ChangeCopy.CARD_YOU else ChangeCopy.CARD_THEY.format(name)
                    val what = if (isTime) ChangeCopy.CARD_TIME else ChangeCopy.CARD_PLACE
                    Text("$who · $what".uppercase(), style = HeaderText)
                }
                // The reference's `align-items: baseline; flex-wrap: wrap; gap: 10`: the struck old value on the
                // value's baseline, dropping to its own line under a long name instead of squeezing.
                BaselineWrap(
                    first = { // The tag is applied after cssLineBox: its node then sits where the text is drawn, which the baseline test reads.
                    Text(value, modifier = Modifier.cssLineBox(ValueText.lineHeight).testTag(CHANGE_CARD_VALUE_TAG), style = ValueText) },
                    second = { Text(was, modifier = Modifier.testTag(CHANGE_CARD_WAS_TAG), style = WasText) },
                    modifier = Modifier.padding(top = 6.dp),
                    gap = 10.dp,
                )
                suggestion.place?.takeIf { !isTime }?.let {
                    Text("${placeTypeLabel(it.type)} · ${it.address}", modifier = Modifier.padding(top = 3.dp), style = TypeLine)
                }
            }
            Column(Modifier.padding(start = 14.dp, end = 14.dp, bottom = 13.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                when (suggestion.status) {
                    ChangeStatus.Agreed -> StatusLine(
                        BrandIcon.Check, 15, 2.8f,
                        suggestion.answeredAt?.let { ChangeCopy.AGREED_AT.format(changeClock(it, zone)) } ?: ChangeCopy.AGREED,
                        SuccessFg, 13.sp, FontWeight.Bold,
                    )
                    ChangeStatus.Replaced -> Text(ChangeCopy.REPLACED, style = SettledText)
                    ChangeStatus.Retired -> Text(ChangeCopy.RETIRED, style = SettledText)
                    ChangeStatus.Kept -> Text(if (mine) ChangeCopy.KEPT_THEY.format(name) else ChangeCopy.KEPT_YOU, style = SettledText)
                    ChangeStatus.Expired -> StatusLine(BrandIcon.Clock, 13, 2.4f, ChangeCopy.EXPIRED.format(deadline), Muted, 12.5.sp, FontWeight.Bold)
                    ChangeStatus.Pending -> if (mine) {
                        StatusLine(BrandIcon.Clock, 13, 2.4f, ChangeCopy.WAITING_FOR.format(name), Muted, 12.5.sp, FontWeight.Bold)
                        BindingNote(name, changeClock(bindingTime, zone), deadline, compact = true)
                    } else {
                        DeadlineBox(deadline, changeClock(bindingTime, zone))
                        val busy = agreeing || keeping
                        CardButtons(agreeing, busy, onAgree, onCounter)
                        KeepButton(keeping, busy, onKeep, Modifier.align(Alignment.CenterHorizontally))
                        failed?.let { (line, retry) -> ChangeRetryLine(line, retry, CHANGE_CARD_RETRY_TAG) }
                    }
                }
            }
            Box(Modifier.fillMaxWidth().height(1.dp).background(BorderSoft))
            Text(
                messageTime(suggestion.createdAt, zone),
                modifier = Modifier.fillMaxWidth().padding(horizontal = 14.dp, vertical = 7.dp),
                style = StampText.copy(textAlign = if (mine) TextAlign.End else TextAlign.Start),
            )
        }
    }
}

@Composable
private fun StatusLine(icon: BrandIcon, size: Int, stroke: Float, text: String, ink: Color, fontSize: TextUnit, weight: FontWeight) {
    Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
        Icon(icon, size.dp, tint = ink, strokeWidth = stroke)
        Text(text, style = TextStyle(fontFamily = Manrope, fontWeight = weight, fontSize = fontSize, color = ink))
    }
}

/**
 * The amber box: `Answer by {deadline}` and what stays binding until then. Shared with the request card on
 * the Date screen, which draws the same box (the ticket: "deadline box as on the card above").
 */
@Composable
fun DeadlineBox(deadline: String, time: String, modifier: Modifier = Modifier) {
    val text = buildAnnotatedString {
        append(ChangeCopy.UNTIL_YOU_AGREE)
        withStyle(SpanStyle(fontWeight = FontWeight.Bold, color = AmberInk)) { append(ChangeCopy.UNTIL_BINDING.format(time)) }
    }
    AmberNote(text, modifier, title = ChangeCopy.ANSWER_BY.format(deadline))
}

/** Merging, so the card (itself a merged element) keeps the inert button as a node of its own. */
private val Inert = Modifier.semantics(mergeDescendants = true) { role = Role.Button; disabled() }

/** The third answer (SHOWUP-221): quiet text, 13.5 / 700 muted, pad 0 14, drawn 40 high and answering at 44; .6 while [keeping]. */
@Composable
private fun KeepButton(keeping: Boolean, busy: Boolean, onKeep: () -> Unit, modifier: Modifier) {
    DrawnSmall(ChangeCopy.KEEP, if (busy) null else onKeep, modifier.alpha(if (keeping) 0.6f else 1f), touch = Modifier.testTag(CHANGE_CARD_KEEP_TAG).then(if (busy) Inert else Modifier)) { press ->
        Box(press.heightIn(min = 40.dp).padding(horizontal = 14.dp), contentAlignment = Alignment.Center) {
            Text(ChangeCopy.KEEP, style = TextStyle(fontFamily = Manrope, fontWeight = FontWeight.Bold, fontSize = 13.5.sp, color = Muted, textAlign = TextAlign.Center))
        }
    }
}

/**
 * `Suggest another` first, `I agree` second: h 44 pills, gap 8. While [busy] both are inert; [agreeing] puts `I agree` at .6.
 * With no [onCounter] (no new suggestion after the cutoff or an I'm here, while this one stays answerable until
 * its deadline) `I agree` stands alone, full width.
 */
@Composable
private fun CardButtons(agreeing: Boolean, busy: Boolean, onAgree: () -> Unit, onCounter: (() -> Unit)?) {
    val pill = RoundedCornerShape(percent = 50)
    if (onCounter == null) {
        AgreePill(agreeing, busy, onAgree, Modifier.fillMaxWidth())
        return
    }
    // Side by side while both labels fit a half, stacked full width (Suggest another on top, the binding I agree
    // below) when one does not; a pill is at least 44 and grows with its text, so nothing is cut at any type size.
    // The reference's two `flex: 1` siblings: the outlined one is wider by its own 1 px border on each side.
    FlexPair(
        gap = 8.dp,
        firstBase = 2.dp,
        secondBase = 0.dp,
        first = {
            Box(
                Modifier
                    .heightIn(min = 44.dp)
                    .testTag(CHANGE_CARD_COUNTER_TAG)
                    .then(if (busy) Inert else Modifier.pressable(Role.Button, onClick = onCounter))
                    .background(Elevated, pill)
                    .border(1.dp, Border, pill)
                    .padding(horizontal = LABEL_PAD, vertical = 8.dp),
                contentAlignment = Alignment.Center,
            ) {
                Text(ChangeCopy.SUGGEST_ANOTHER, style = TextStyle(fontFamily = Manrope, fontWeight = FontWeight.Bold, fontSize = 13.5.sp, color = Fg))
            }
        },
        second = { AgreePill(agreeing, busy, onAgree) },
    )
}

/** The binding `I agree`: sunset pill, the CTA shadow, at least 44 and growing with its text; inert while [busy], .6 while [agreeing]. */
@Composable
private fun AgreePill(agreeing: Boolean, busy: Boolean, onAgree: () -> Unit, modifier: Modifier = Modifier) {
    val pill = RoundedCornerShape(percent = 50)
    Box(
        modifier
            .heightIn(min = 44.dp)
            .alpha(if (agreeing) 0.6f else 1f)
            .testTag(CHANGE_CARD_AGREE_TAG)
            .then(if (busy) Inert else Modifier.pressable(Role.Button, onClick = onAgree))
            .roundedShadows(Brush.linearGradient(colorStops = SunsetStops.toTypedArray()), 22.dp, ShadowCta)
            .clip(pill)
            .cssLinearGradient(135f, SunsetStops.map { it.second }, SunsetStops.map { it.first })
            .padding(horizontal = LABEL_PAD, vertical = 8.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(ChangeCopy.I_AGREE, style = TextStyle(fontFamily = Manrope, fontWeight = FontWeight.Bold, fontSize = 14.sp, color = Elevated))
    }
}
