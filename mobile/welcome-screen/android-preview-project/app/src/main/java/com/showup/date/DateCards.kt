/*
 * DateCards.kt
 * ShowUp · the Date screen's cards (SHOWUP-193 ②-⑭), from `screen-date-reference.jsx`
 *
 * Every number is the reference's. Raw dp below are the kit's own where no token holds the value
 * (14, 13, 11, 46…), as the Search cards do; the tokens are used wherever one exists.
 *
 * Built once and named after the reference, because later 07a tickets extend them in place:
 * [CoordinateModule] gains Date 03's "{name} is here" variant (N), the time + place card gains the change
 * tags and binding note in Date 05. Extended, never forked.
 */
package com.showup.date

import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.IntrinsicSize
import com.showup.chat.ChatReason
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.InfiniteRepeatableSpec
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.keyframes
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import com.showup.designsystem.ButtonPair
import com.showup.imhere.FlexPair
import com.showup.designsystem.shrinkToFit
import com.showup.designsystem.PAIR_BUTTON_PADDING
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.BiasAlignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shadow
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.text
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.showup.imhere.ImHereCopy
import com.showup.imhere.dateOver
import com.showup.imhere.hereClosed
import com.showup.change.BindingNote
import com.showup.change.ChangeCopy
import com.showup.change.ChangeKind
import com.showup.change.ChangeRetryLine
import com.showup.change.ChangeSuggestion
import com.showup.change.DeadlineBox
import com.showup.chat.ReasonBadge
import com.showup.chat.ReasonTone
import com.showup.designsystem.AmberInk
import com.showup.designsystem.AmberNote
import com.showup.designsystem.BlushStops
import com.showup.designsystem.BorderSoft
import com.showup.designsystem.Card
import com.showup.designsystem.Chip
import com.showup.designsystem.ChipSize
import com.showup.designsystem.ChipTone
import com.showup.designsystem.Danger
import com.showup.designsystem.Elevated
import com.showup.designsystem.Fg
import com.showup.designsystem.FgSubtle
import com.showup.designsystem.Lavender100
import com.showup.designsystem.LilacCard
import com.showup.designsystem.Lora
import com.showup.designsystem.Manrope
import com.showup.designsystem.Motion
import com.showup.designsystem.Muted
import com.showup.designsystem.Orange
import com.showup.designsystem.OverflowTapTarget
import com.showup.designsystem.Purple
import com.showup.designsystem.Raised
import com.showup.designsystem.ShadowCta
import com.showup.designsystem.ShadowViolet
import com.showup.designsystem.PrimaryButton
import com.showup.designsystem.PrimaryButtonVariant
import com.showup.designsystem.ShowUpCount
import com.showup.change.changeClock
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.wrapContentSize
import com.showup.designsystem.ShowUpCountSize
import com.showup.designsystem.ShowUpEasing
import com.showup.designsystem.ComponentSizes
import com.showup.designsystem.Spacing
import com.showup.designsystem.Success
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.semantics.disabled
import androidx.compose.ui.semantics.role
import com.showup.designsystem.SuccessFg
import com.showup.designsystem.cssBlurToShadowRadius
import com.showup.designsystem.BaselineWrap
import com.showup.designsystem.blinkLineBox
import com.showup.designsystem.cssLineBox
import com.showup.designsystem.fitWords
import com.showup.designsystem.fitWordsOf
import com.showup.designsystem.pillShadows
import com.showup.designsystem.prettyWrap
import com.showup.designsystem.rememberMotion
import com.showup.search.PhotoBackdrop
import com.showup.search.motivationOf
import com.showup.search.vibeLabel
import com.showup.welcome.BrandIcon
import com.showup.welcome.Icon
import java.time.Instant
import java.time.ZoneId

private val SerifBold = TextStyle(fontFamily = Lora, fontWeight = FontWeight.Bold, color = Fg)

/** Press feedback: 0.98 on the brand curve, as every pressable here; nothing under reduced motion. */
@Composable
internal fun Modifier.press(interaction: MutableInteractionSource): Modifier {
    val pressed by interaction.collectIsPressedAsState()
    val motion = rememberMotion()
    val scale by androidx.compose.animation.core.animateFloatAsState(
        targetValue = if (pressed && motion.enabled) 0.98f else 1f,
        animationSpec = tween(if (motion.enabled) Motion.FAST else 0, easing = ShowUpEasing),
        label = "press",
    )
    return graphicsLayer { scaleX = scale; scaleY = scale }
}

/** A tappable surface with the press scale; its size is the drawing's, each of them at least the 44 floor. */
@Composable
internal fun Modifier.pressable(role: Role, label: String? = null, onClick: () -> Unit): Modifier {
    val interaction = remember { MutableInteractionSource() }
    return this
        .press(interaction)
        .clickable(interactionSource = interaction, indication = null, role = role, onClickLabel = label, onClick = onClick)
}

/**
 * [pressable] for a control whose action may not exist yet (SHOWUP-214 / 215): with a null [onClick] the drawing and the
 * touch area stay exactly as drawn (no dimming, no press scale) but the node has no click and says it is disabled, so a
 * screen reader does not announce a live button that does nothing.
 */
@Composable
internal fun Modifier.pressableOrInert(role: Role, onClick: (() -> Unit)?): Modifier =
    if (onClick != null) pressable(role, onClick = onClick)
    else semantics(mergeDescendants = true) { this.role = role; disabled() }

/**
 * A button DRAWN at the reference's size that ANSWERS at the 44 floor: the touch area is laid over the
 * drawing ([OverflowTapTarget]) instead of growing the row it sits in. `minTapTarget` on these pushed the
 * time card 18 taller than the sheet (the Copy pill). 44 on Android as on iOS, the app's one floor: it
 * was 48 here from the 4 Nov 2026 device audit until 9 Nov 2026, when 44 was settled for the whole app
 * (Philipp's "44 tap area ... not 48 on Android") -- invisible, the drawing does not move.
 *
 * The touch area is a sibling of the drawing, so it carries the name: the drawing's own text is
 * cleared and TalkBack reads one button, once. [content] gets the press scale for its drawing.
 */
@Composable
internal fun DrawnSmall(
    label: String,
    onClick: (() -> Unit)?,
    modifier: Modifier = Modifier,
    touch: Modifier = Modifier,
    content: @Composable (press: Modifier) -> Unit,
) {
    val interaction = remember { MutableInteractionSource() }
    // A null [onClick] is drawn as it is, answers nothing and says so: no click, no press scale, a disabled node.
    OverflowTapTarget(
        touch = (if (onClick != null) touch.clickable(interactionSource = interaction, indication = null, role = Role.Button, onClick = onClick) else touch)
            .semantics {
                text = AnnotatedString(label)
                if (onClick == null) { role = Role.Button; disabled() }
            },
        modifier = modifier,
    ) {
        Box(Modifier.clearAndSetSemantics {}) { content(if (onClick != null) Modifier.press(interaction) else Modifier) }
    }
}

/** A square icon tile: the reference's `width/height N, borderRadius r, background, centred icon`. */
@Composable
internal fun IconTile(size: Dp, radius: Dp, fill: Brush, icon: BrandIcon, iconSize: Dp, tint: Color, stroke: Float) {
    Box(
        Modifier.size(size).background(fill, RoundedCornerShape(radius)),
        contentAlignment = Alignment.Center,
    ) { Icon(icon, iconSize, tint = tint, strokeWidth = stroke) }
}

// ── ② hero ──────────────────────────────────────────────────────────────────

/**
 * The match's first photo, h 196, radius 24, `object-position: center 24%`, with `It's a date.` --
 * Lora 700 italic 30, −0.02em, white, centred, 14 from the top, `text-shadow: 0 2 12 rgba(0,0,0,.18)`.
 * The placeholder until the photo loads is the kit's first (`#FCC8A7 → #B86B5C`, 155deg).
 */
@Composable
internal fun DateHero(photoUrl: String?, modifier: Modifier = Modifier) {
    val density = LocalDensity.current
    Box(
        modifier
            .fillMaxWidth()
            .height(196.dp)
            .clip(RoundedCornerShape(24.dp)),
    ) {
        // 24% down: the Compose bias for a CSS object-position percentage p is 2p − 1.
        PhotoBackdrop(photoUrl.orEmpty(), 0, Modifier.fillMaxSize(), alignment = BiasAlignment(0f, -0.52f))
        Text(
            DateCopy.HERO,
            modifier = Modifier.fillMaxWidth().padding(top = 14.dp).semantics { heading() },
            textAlign = TextAlign.Center,
            style = SerifBold.copy(
                color = Elevated,
                fontStyle = FontStyle.Italic,
                fontSize = 30.sp,
                letterSpacing = (-0.02 * 30).sp,
                shadow = Shadow(
                    color = Color.Black.copy(alpha = 0.18f),
                    offset = androidx.compose.ui.geometry.Offset(0f, with(density) { 2.dp.toPx() }),
                    blurRadius = cssBlurToShadowRadius(with(density) { 12.dp.toPx() }),
                ),
            ),
        )
    }
}

// ── ③ time + place ──────────────────────────────────────────────────────────

@Composable
private fun MeetLabel(text: String) = Text(
    text,
    color = Purple,
    fontFamily = Manrope,
    fontWeight = FontWeight.Bold,
    fontSize = 14.sp,
    letterSpacing = 0.02.sp,
)

@Composable
private fun MeetValue(text: String) = Text(text, style = SerifBold.copy(fontSize = 20.sp))

/** ③ The time + place card: `#E8DCF5`, padding 13 / 14, the latest AGREED time and place. */
@Composable
internal fun TimePlaceCard(
    date: ActiveDate,
    zone: ZoneId,
    copied: Boolean,
    onCopy: () -> Unit,
    modifier: Modifier = Modifier,
    /** The clock tick: `Changed · was` is hidden after the meet time. */
    now: Instant = Instant.MIN,
) {
    Card(
        modifier,
        fill = SolidColor(LilacCard),
        // 13 / 14 inside the card's 1 px border.
        contentPadding = PaddingValues(horizontal = 15.dp, vertical = 14.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.padding(bottom = 13.dp)) {
            IconTile(26.dp, 9.dp, SolidColor(Purple), BrandIcon.HeartFilled, 14.dp, Elevated, 2f)
            Spacer(Modifier.width(9.dp))
            val (lead, day) = meetingHeadline(date.match.name, date.meetDay)
            Text(
                buildAnnotatedString {
                    append(lead)
                    withStyle(SpanStyle(color = Purple, fontStyle = FontStyle.Italic)) { append(day) }
                },
                modifier = Modifier.fitWordsOf(lead + day, SerifBold.copy(fontSize = 20.sp)).cssLineBox((20 * 1.15).sp),
                style = SerifBold.copy(fontSize = 20.sp, lineHeight = (20 * 1.15).sp),
            )
        }
        val timeTag = changeTagFor(date, ChangeKind.Time, now, zone)
        Row(verticalAlignment = Alignment.Top) {
            IconTile(40.dp, 13.dp, SolidColor(Elevated), BrandIcon.Clock, 19.dp, Purple, 2.2f)
            Spacer(Modifier.width(12.dp))
            Column(Modifier.weight(1f)) {
                BaselineWrap({ MeetLabel(DateCopy.MEETING_TIME) }, { MeetValue(com.showup.search.meetTime(date.meetAt, zone)) })
                if (timeTag is ChangeTagText.Changed) ChangeTag(timeTag, date.match.name, DATE_TIME_TAG)
            }
        }
        if (timeTag is ChangeTagText.Waiting) ChangeTag(timeTag, date.match.name, DATE_TIME_TAG)
        date.place?.let { place ->
            Box(Modifier.padding(vertical = 10.dp).fillMaxWidth().height(1.dp).background(Fg.copy(alpha = 0.10f)))
            val placeTag = changeTagFor(date, ChangeKind.Place, now, zone)
            Row(verticalAlignment = Alignment.Top) {
                IconTile(40.dp, 13.dp, SolidColor(Elevated), BrandIcon.MapPin, 19.dp, Purple, 2.2f)
                Spacer(Modifier.width(12.dp))
                Column(Modifier.weight(1f)) {
                    BaselineWrap({ MeetLabel(DateCopy.MEETING_POINT) }, { MeetValue(place.name) })
                    val address = place.address
                    if (address != null) {
                        AddressRow(address, copied, onCopy, Modifier.padding(top = 3.dp))
                    } else {
                        Box(Modifier.padding(top = 3.dp)) { CopyAddress(copied, onCopy) }
                    }
                    if (placeTag is ChangeTagText.Changed) ChangeTag(placeTag, date.match.name, DATE_PLACE_TAG)
                }
            }
            if (placeTag is ChangeTagText.Waiting) ChangeTag(placeTag, date.match.name, DATE_PLACE_TAG)
        }
        // ONE compact note while the viewer has any own suggestion waiting, with the CURRENT binding values.
        bindingNoteFor(date, zone)?.let {
            BindingNote(
                date.match.name, it.time, it.place, it.deadline,
                Modifier.padding(top = 12.dp).testTag(DATE_BINDING_NOTE_TAG), compact = true,
            )
        }
    }
}

const val DATE_TIME_TAG = "date:time-change-tag"
const val DATE_PLACE_TAG = "date:place-change-tag"
const val DATE_BINDING_NOTE_TAG = "date:binding-note"

/**
 * The line under the time or place value while a change is live (`ChangeTag`). Waiting: the amber box (pad 9 11,
 * radius 12, `clock` 15 / 2.4, gap 9), `Waiting for {name} to agree` 13.5 / 700 over `You suggested {value}`
 * 12.5 / 500 with the value bold. Changed: `refresh` 12 / 2.4, gap 6, 4 above, 12.5 muted, `Changed` bold in ink and
 * `was {original}` struck. Changed sits under the value, in the text column. Waiting is the card's full width under
 * the row, 12 below it, so it lines up with the icon and the binding note (Esma, 23 Dec 2026; the reference
 * indents it to the text column).
 *
 * The amber is the kit's pending tone (the deadline box's), which no colour token holds: Date 05's alone, as there.
 */
@Composable
private fun ChangeTag(tag: ChangeTagText, name: String, testTag: String) {
    when (tag) {
        is ChangeTagText.Waiting -> {
            val text = buildAnnotatedString {
                append(ChangeCopy.YOU_SUGGESTED)
                append(" ")
                withStyle(SpanStyle(fontWeight = FontWeight.Bold, color = AmberInk)) { append(tag.value) }
            }
            AmberNote(text, Modifier.padding(top = 12.dp).testTag(testTag), title = ChangeCopy.WAITING_TO_AGREE.format(name))
        }
        is ChangeTagText.Changed -> Row(
            Modifier.padding(top = 4.dp).fillMaxWidth().testTag(testTag),
            horizontalArrangement = Arrangement.spacedBy(6.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Box(Modifier.clearAndSetSemantics {}) { Icon(BrandIcon.Refresh, 12.dp, tint = Muted, strokeWidth = 2.4f) }
            Text(
                buildAnnotatedString {
                    withStyle(SpanStyle(fontWeight = FontWeight.Bold, color = Fg)) { append(ChangeCopy.CHANGED) }
                    append(ChangeCopy.CHANGED_WAS)
                    withStyle(SpanStyle(textDecoration = TextDecoration.LineThrough)) { append(tag.was) }
                },
                style = TextStyle(fontFamily = Manrope, fontSize = 12.5.sp, color = Muted),
            )
        }
    }
}

/**
 * ④ The Copy pill: padding 4 10 4 8, white, 1 px border-soft, violet 11.5 / 700, copy icon 13.
 * `Copied` + check in the success tint while [copied]; the colours cross over [Motion.TINT]. No toast.
 */
@Composable
internal fun CopyAddress(copied: Boolean, onCopy: () -> Unit) {
    val spec = tween<Color>(Motion.TINT, easing = ShowUpEasing)
    val fill by animateColorAsState(if (copied) Success.copy(alpha = 0.14f) else Elevated, spec, label = "copy-fill")
    val stroke by animateColorAsState(if (copied) Success.copy(alpha = 0.32f) else BorderSoft, spec, label = "copy-stroke")
    val ink by animateColorAsState(if (copied) SuccessFg else Purple, spec, label = "copy-ink")
    DrawnSmall(if (copied) DateCopy.COPIED else DateCopy.COPY, onCopy) { press ->
        Row(
            press
                .background(fill, RoundedCornerShape(50))
                .border(1.dp, stroke, RoundedCornerShape(50))
                // 4 10 4 8 inside the 1 px border, which CSS counts in the pill's size.
                .padding(start = 9.dp, end = 11.dp, top = 5.dp, bottom = 5.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Icon(if (copied) BrandIcon.Check else BrandIcon.Copy, 13.dp, tint = ink, strokeWidth = 2.4f)
            Spacer(Modifier.width(5.dp))
            Text(
                if (copied) DateCopy.COPIED else DateCopy.COPY,
                color = ink,
                fontFamily = Manrope,
                fontWeight = FontWeight.Bold,
                fontSize = 11.5.sp,
            )
        }
    }
}

// ── ⑥ ⑦ ⑧ Coordinate ────────────────────────────────────────────────────────

/**
 * A 48-tall pill CTA with a message icon -- `Open chat` and `Read & reply`. 48 is a floor, not a height: at the
 * largest text a label that wraps grows the pill instead of being clipped (the change pill does the same).
 */
@Composable
private fun CoordinateCta(label: String, fill: Color, shadows: List<com.showup.designsystem.CssShadow>, onClick: () -> Unit) {
    Row(
        Modifier
            .fillMaxWidth()
            .heightIn(min = 48.dp)
            .pressable(Role.Button, onClick = onClick)
            .pillShadows(SolidColor(fill), shadows)
            // A label that wraps (a long name, the largest type) keeps clear of the rounded ends; one line never reaches them.
            .padding(horizontal = Spacing.xxl, vertical = Spacing.xs),
        horizontalArrangement = Arrangement.Center,
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(BrandIcon.MessageCircle, 18.dp, tint = Elevated, strokeWidth = 2.2f)
        Spacer(Modifier.width(8.dp))
        Text(label, color = Elevated, fontFamily = Manrope, fontWeight = FontWeight.Bold, fontSize = 15.sp, textAlign = TextAlign.Center)
    }
}

@Composable
private fun CoordinateTitle(name: String) = Text(
    DateCopy.COORD_TITLE.format(name),
    modifier = Modifier.fitWordsOf(DateCopy.COORD_TITLE.format(name), SerifBold.copy(fontSize = 20.sp)).cssLineBox((20 * 1.1).sp),
    style = SerifBold.copy(fontSize = 20.sp, lineHeight = (20 * 1.1).sp),
)

@Composable
private fun CoordinateSub(text: String) {
    // `textWrap: 'pretty'`: the sheet's A reads `… before` / `you meet`, not `meet` alone.
    val style = TextStyle(color = Muted, fontFamily = Manrope, fontSize = 14.sp, lineHeight = (14 * 1.35).sp)
    Text(text, Modifier.fitWordsOf(text, style).prettyWrap(AnnotatedString(text), style).cssLineBox(style.lineHeight), style = style)
}

/**
 * ⑥ locked · ⑦ available · ⑧ unread: ONE card in three states, never a second one. The state is the
 * screen's ([DateRules.dateState]); this draws it.
 */
@Composable
internal fun CoordinateModule(
    state: DateState,
    date: ActiveDate,
    now: Instant,
    zone: ZoneId,
    onOpenChat: () -> Unit,
    modifier: Modifier = Modifier,
    /** The locked card's one `Change meet time` pill and the line over it ([changePillShown]); the host decides, this draws. */
    changePill: Boolean = false,
    /** The pill was tapped: Date 05's time picker opens (the host's route). */
    onChangeMeetTime: () -> Unit = {},
    /** The call-off card's answers (Date 11, SHOWUP-215): the host passes null while an answer is sending, and both buttons are then disabled. */
    onKeepDate: (() -> Unit)? = null,
    onAgreeCallOff: (() -> Unit)? = null,
    /** The last answer got no server OK: the chat's send error under the buttons, and the tap that sends the answer again. */
    callOffFailed: Boolean = false,
    onRetryCallOff: () -> Unit = {},
    /** Date 05 L: `I agree` is on its way / got no server OK. The card holds neither: the Date screen's model does. */
    agreeing: Boolean = false,
    agreeFailed: Boolean = false,
    onAgree: () -> Unit = {},
    /** `Suggest another` while the chat is locked: the picker of the request's kind (the host's route). */
    onSuggestAnother: (ChangeKind) -> Unit = {},
    /**
     * Date 03 N: when the other person's I'm here was stored, while this phone has not cleared the card (`DateUi.arrival`);
     * null draws no N.
     */
    arrival: Instant? = null,
    /** This person's own I'm here is stored: N's two buttons give way to `Open chat` (the reference's `youHere`). */
    youHere: Boolean = false,
    /** N's `I'm here`: the one tap, entry `coordinate_card`. */
    onImHere: () -> Unit = {},
    /** N's `Scan {name}'s code`: the scanner. */
    onScan: () -> Unit = {},
) {
    val unread = date.unread
    // Date 03 N: the other person's I'm here outranks an unread message and a change request (R11), locked or not.
    arrival?.let { at ->
        ImHereCoordinate(
            date.match, at, now, zone, youHere, hereClosed(date, now), scanShown = !dateOver(date.meetAt, now),
            onImHere, onScan, onOpenChat, modifier,
        )
        return
    }
    // Date 11 J: the other person's call-off request outranks a change request and a message, locked or not (R12).
    // The branch is chosen by the rule functions, not a second copy of the order here, so DateRulesTest guards the screen.
    date.callOffRequest?.takeIf { callOffShown(date, arrival) }?.let { callOff ->
        CallOffCoordinate(date.match, callOff, now, zone, onKeepDate, onAgreeCallOff, callOffFailed, onRetryCallOff, modifier)
        return
    }
    // Date 05 E / J: the match's change request outranks an unread message (R8), locked or not.
    date.changeRequest?.takeIf { requestShown(date, arrival) }?.let { request ->
        RequestCoordinate(
            date, request, state == DateState.Locked, now, zone, agreeing, agreeFailed, onOpenChat, onAgree,
            { onSuggestAnother(request.kind) }, modifier,
        )
        return
    }
    if (state == DateState.Unread && unread != null) {
        UnreadCoordinate(date.match, unread, now, zone, onOpenChat, modifier)
        return
    }
    // 18 inside the 1.5 border.
    Card(modifier, border = BorderStroke(1.5.dp, Lavender100), contentPadding = PaddingValues(19.5.dp)) {
        if (state == DateState.Locked) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                IconTile(48.dp, 14.dp, SolidColor(Purple.copy(alpha = 0.10f)), BrandIcon.MessageCircle, 22.dp, Purple, 2.1f)
                Spacer(Modifier.width(14.dp))
                Column(Modifier.weight(1f)) {
                    CoordinateTitle(date.match.name)
                    Spacer(Modifier.height(4.dp))
                    CoordinateSub(DateCopy.COORD_LOCKED_SUB)
                }
            }
            // No progress bar (2 Nov 2026): the time alone says it. Not tappable.
            Text(
                lockedLine(date.meetDay, date.unlockAt, zone),
                modifier = Modifier.padding(top = 14.dp),
                color = Purple,
                fontFamily = Manrope,
                fontWeight = FontWeight.Bold,
                fontSize = 14.sp,
            )
            if (changePill) ChangePill(onChangeMeetTime)
        } else {
            Row(verticalAlignment = Alignment.Top) {
                IconTile(48.dp, 14.dp, SolidColor(Purple), BrandIcon.MessageCircle, 22.dp, Elevated, 2.1f)
                Spacer(Modifier.width(14.dp))
                Column(Modifier.weight(1f)) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Box(Modifier.size(9.dp).background(Success, CircleShape))
                        Spacer(Modifier.width(9.dp))
                        CoordinateTitle(date.match.name)
                    }
                    Spacer(Modifier.height(5.dp))
                    CoordinateSub(DateCopy.COORD_OPEN_SUB.format(date.match.name))
                }
            }
            Spacer(Modifier.height(16.dp))
            CoordinateCta(DateCopy.OPEN_CHAT, Purple, ShadowViolet, onOpenChat)
        }
    }
}

/** The one 48-tall CTA under a hoisted card's panel, 14 below it, in the card's tone. */
@Composable
private fun ColumnScope.ToneCta(tone: ReasonTone, label: String, onCta: () -> Unit) {
    Spacer(Modifier.height(14.dp))
    val shadows = when (tone) {
        ReasonTone.Orange -> ShadowCta
        ReasonTone.Danger -> emptyList()
        else -> ShadowViolet
    }
    CoordinateCta(label, tone.fg, shadows, onCta)
}

/**
 * The hoisted card's ONE frame (⑧ and Date 03's H): a 1.5 border and a 4 top rail in the tone, the avatar
 * with its count badge, the name and the tag, the `{line} · {time}` line, the tinted snippet panel and
 * the CTA in the same tone. The unread and the arrival variants differ only in the words and the panel's
 * content, so they share this and never fork a second card.
 */
@Composable
private fun HoistedCoordinate(
    match: DateMatch,
    count: Int,
    tone: ReasonTone,
    tag: String,
    line: String,
    modifier: Modifier,
    /** What sits under the panel: the single CTA of the unread and arrival cards, the request's answers. */
    footer: @Composable ColumnScope.() -> Unit,
    /** The panel's test tag (the pixel audit measures its box); the panel is the same without one. */
    panelTag: String? = null,
    snippet: @Composable ColumnScope.() -> Unit,
) {
    // The rail and the body sit inside the 1.5 border, as CSS's `overflow: hidden` card has them.
    // The clip is the CARD's inner shape, on the rail and the body together, as `overflow: hidden` clips them:
    // clipped on the 4-tall rail alone, Compose shrinks the 18.5 radius to fit that height and the rail runs
    // out square past the card's rounded corners (found against the spec sheet's H, 13 Nov 2026).
    Card(modifier, border = BorderStroke(1.5.dp, tone.chipBorder), contentPadding = PaddingValues(1.5.dp)) {
        Column(Modifier.clip(RoundedCornerShape(18.5.dp))) {
            Box(Modifier.fillMaxWidth().height(4.dp).background(tone.fg))
            Column(Modifier.padding(16.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    MatchAvatar(match, count, tone.fg)
                    Spacer(Modifier.width(12.dp))
                    Column(Modifier.weight(1f)) {
                        InlineOrStack(gap = 8.dp) {
                            val nameStyle = SerifBold.copy(fontSize = 19.sp, lineHeight = (19 * 1.1).sp)
                            Text(match.name, Modifier.blinkLineBox(nameStyle), style = nameStyle)
                            Row(
                                Modifier
                                    .background(tone.bg, RoundedCornerShape(50))
                                    .padding(horizontal = 8.dp, vertical = 2.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Box(Modifier.size(5.dp).background(tone.fg, CircleShape))
                                Spacer(Modifier.width(4.dp))
                                Text(
                                    tag.uppercase(),
                                    color = tone.fg,
                                    fontFamily = Manrope,
                                    fontWeight = FontWeight.ExtraBold,
                                    fontSize = 10.sp,
                                    letterSpacing = 0.05.sp,
                                    maxLines = 1,
                                    softWrap = false,
                                    // Shrinks rather than widens the card where even the stacked form leaves it too little
                                    // room (iOS: `minimumScaleFactor(0.5)`); `CHANGE REQUEST` at 200 % on a 320 phone.
                                    modifier = Modifier.shrinkToFit(0.5f, 0f),
                                )
                            }
                        }
                        Text(
                            line,
                            modifier = Modifier.padding(top = 2.dp),
                            color = Muted,
                            fontFamily = Manrope,
                            fontSize = 12.5.sp,
                        )
                    }
                }
                Column(
                    Modifier
                        .padding(top = 13.dp)
                        .fillMaxWidth()
                        .then(if (panelTag != null) Modifier.testTag(panelTag) else Modifier)
                        .background(tone.bg, RoundedCornerShape(14.dp))
                        .padding(horizontal = 13.dp, vertical = 11.dp),
                    verticalArrangement = Arrangement.spacedBy(7.dp),
                    content = snippet,
                )
                footer()
            }
        }
    }
}

/**
 * ⑧ A message from the match is waiting: the card takes the reason's tone and says who, why and a
 * two-line preview, with the reply in the same tone.
 */
@Composable
private fun UnreadCoordinate(
    match: DateMatch,
    unread: DateUnread,
    now: Instant,
    zone: ZoneId,
    onOpenChat: () -> Unit,
    modifier: Modifier,
) {
    val reason = unread.reason
    // A message sent with no chip draws no badge; its card keeps the orange the reference's
    // `reasonFor` falls back to, so it still reads as waiting for a reply.
    val tone = reason?.tone ?: ReasonTone.Orange
    HoistedCoordinate(
        match, unread.count, tone, unreadTag(unread.count),
        DateCopy.NEEDS_RESPONSE.format(unreadTime(unread.sentAt, now, zone)),
        modifier,
        footer = { ToneCta(tone, DateCopy.READ_AND_REPLY, onOpenChat) },
    ) {
        reason?.let { ReasonBadge(it, onLight = true) }
        unread.body?.let {
            // `textWrap: 'pretty'` before the 2-line clamp: the sheet's `... sorry!` / `Almost there.”`.
            val quoted = "“$it”"
            val style = TextStyle(
                color = Fg,
                fontFamily = Manrope,
                fontWeight = FontWeight.Medium,
                fontSize = 14.sp,
                lineHeight = (14 * 1.4).sp,
            )
            Text(
                quoted,
                Modifier.prettyWrap(AnnotatedString(quoted), style).cssLineBox(style.lineHeight),
                style = style,
                maxLines = 2,
                overflow = TextOverflow.Ellipsis,
            )
        }
    }
}

const val DATE_REQUEST_FIRST_TAG = "date:request-first"
const val DATE_REQUEST_AGREE_TAG = "date:request-agree"
const val DATE_REQUEST_RETRY_TAG = "date:request-retry"
const val DATE_REQUEST_OPENS_TAG = "date:request-opens"

/**
 * Date 05 E and J: the match suggested a new time or place. The hoisted card's frame in orange whatever the reason
 * (one look for every "needs a reaction" card; the badge inside keeps its own tone), count 1 with the pulse, the 4
 * rail. Panel: the reason badge, `{name} suggested`, the value (Lora 700 22 / 1.15) with the old one struck on its
 * baseline, a place's `{Type} · {address}`. Under it the amber deadline box, then two 48 pills, gap 8: the first
 * `Open chat` (the chat is open, E) or `Suggest another` (locked, J), the second `I agree` -- the binding action
 * sits second, so a quick tap on the first never agrees. L's red line retries; J adds `Messaging opens at {opensAt}`.
 */
@Composable
private fun RequestCoordinate(
    date: ActiveDate,
    request: ChangeSuggestion,
    locked: Boolean,
    now: Instant,
    zone: ZoneId,
    agreeing: Boolean,
    agreeFailed: Boolean,
    onOpenChat: () -> Unit,
    onAgree: () -> Unit,
    onSuggestAnother: () -> Unit,
    modifier: Modifier,
) {
    val tone = ReasonTone.Orange
    val text = requestCardText(date, request, now, zone)
    HoistedCoordinate(
        date.match, 1, tone, ChangeCopy.REQUEST_TAG, text.needs, modifier,
        footer = {
            Spacer(Modifier.height(10.dp))
            DeadlineBox(text.deadline, text.bindingTime, text.bindingPlace)
            Spacer(Modifier.height(14.dp))
            RequestButtons(tone, locked, agreeing, if (locked) onSuggestAnother else onOpenChat, onAgree)
            if (agreeFailed) {
                // Date 02's tappable red line, 4 under the buttons; a tap retries.
                ChangeRetryLine(ChangeCopy.AGREE_FAILED, onAgree, DATE_REQUEST_RETRY_TAG, Modifier.padding(top = 4.dp))
            }
            if (locked) {
                Text(
                    text.opensLine,
                    modifier = Modifier.padding(top = 10.dp).fillMaxWidth().testTag(DATE_REQUEST_OPENS_TAG),
                    textAlign = TextAlign.Center,
                    color = Muted,
                    fontFamily = Manrope,
                    fontSize = 12.5.sp,
                )
            }
        },
    ) {
        ReasonBadge(text.reason, onLight = true)
        Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(ChangeCopy.CARD_THEY.format(date.match.name), color = Muted, fontFamily = Manrope, fontSize = 13.sp)
            val value = TextStyle(fontFamily = Lora, fontWeight = FontWeight.Bold, fontSize = 22.sp, lineHeight = (22 * 1.15).sp, color = Fg)
            BaselineWrap(
                first = { Text(text.value, Modifier.cssLineBox(value.lineHeight), style = value) },
                second = {
                    Text(text.was, color = FgSubtle, fontFamily = Manrope, fontSize = 13.sp, textDecoration = TextDecoration.LineThrough)
                },
                gap = 10.dp,
            )
            text.placeLine?.let { Text(it, color = Muted, fontFamily = Manrope, fontSize = 12.5.sp) }
        }
    }
}

/**
 * The request card's two answers (h 48, pills, gap 8). While [agreeing] both are inert -- merged, so the card keeps
 * one node per button for TalkBack -- and `I agree` sits at .6, as the 194 End date and 195 waits do.
 */
@Composable
private fun RequestButtons(tone: ReasonTone, locked: Boolean, agreeing: Boolean, onFirst: () -> Unit, onAgree: () -> Unit) {
    val pill = RoundedCornerShape(50)
    val inert = Modifier.semantics(mergeDescendants = true) { role = Role.Button; disabled() }
    // Side by side while both labels fit a half, stacked full width (the first on top, the binding I agree below)
    // when one does not: a pill is 48 as drawn and grows with its text, never truncated (the 196 fit sweep).
    ButtonPair(
        gap = 8.dp,
        first = {
            Row(
                Modifier
                    .heightIn(min = 48.dp)
                    .testTag(DATE_REQUEST_FIRST_TAG)
                    .then(if (agreeing) inert else Modifier.pressable(Role.Button, onClick = onFirst))
                    .background(Elevated, pill)
                    .border(1.5.dp, tone.chipBorder, pill)
                    .padding(horizontal = PAIR_BUTTON_PADDING, vertical = 8.dp),
                horizontalArrangement = Arrangement.spacedBy(7.dp, Alignment.CenterHorizontally),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Icon(if (locked) BrandIcon.Refresh else BrandIcon.MessageCircle, 17.dp, tint = tone.fg, strokeWidth = 2.2f)
                Text(
                    if (locked) ChangeCopy.SUGGEST_ANOTHER else DateCopy.OPEN_CHAT,
                    color = tone.fg, fontFamily = Manrope, fontWeight = FontWeight.Bold, fontSize = 15.sp,
                )
            }
        },
        second = {
            Row(
                Modifier
                    .heightIn(min = 48.dp)
                    .alpha(if (agreeing) 0.6f else 1f)
                    .testTag(DATE_REQUEST_AGREE_TAG)
                    .then(if (agreeing) inert else Modifier.pressable(Role.Button, onClick = onAgree))
                    .pillShadows(SolidColor(tone.fg), ShadowCta)
                    .padding(horizontal = PAIR_BUTTON_PADDING, vertical = 8.dp),
                horizontalArrangement = Arrangement.spacedBy(7.dp, Alignment.CenterHorizontally),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Icon(BrandIcon.Check, 17.dp, tint = Elevated, strokeWidth = 2.6f)
                Text(ChangeCopy.I_AGREE, color = Elevated, fontFamily = Manrope, fontWeight = FontWeight.Bold, fontSize = 15.sp)
            }
        },
    )
}

const val DATE_IM_HERE_TAP_TAG = "date:im-here-tap"
const val DATE_IM_HERE_SCAN_TAG = "date:im-here-scan"
const val DATE_IM_HERE_OPEN_CHAT_TAG = "date:im-here-open-chat"
const val DATE_IM_HERE_CLOSED_LINE_TAG = "date:im-here-closed-line"

/**
 * Date 03 N (SHOWUP-211): the other person is here. The unread card's frame in orange with a count of 1 and the pulse
 * ring, `IS HERE`, `is here · {time}` (the unread card's formatter, from `imHere.partnerHereAt`), and one line in the
 * panel: `map-pin` 17 / 2.2 in the tone, gap 9, `{name} is here at your meeting point.` (Manrope 600 14 / 1.4). Under
 * it, 14 below, while this person is not here yet: `I’m here` (min-h 48, pill, the tone's fill, `--liq-shadow-cta`,
 * `map-pin` 18 / 2.2, Manrope 700 15) over `Scan {name}’s code` (min-h 46, white, a 1.5 border in the tone's chip
 * border, `camera` 17 / 2.2, 14.5), gap 8 -- the main action first (Q5). Once this person is here too ([youHere]): the
 * card's `Open chat` instead, which clears it.
 */
@Composable
private fun ImHereCoordinate(
    match: DateMatch,
    at: Instant,
    now: Instant,
    zone: ZoneId,
    youHere: Boolean,
    /** After meet + 30 ([hereClosed]): no I'm here, the scan in its place (addendum 1, A4). */
    closed: Boolean,
    /** False from the date's end on (meet + 2 h, [dateOver]): the server refuses every scan then, as the bar's `scanShown`. */
    scanShown: Boolean,
    onImHere: () -> Unit,
    onScan: () -> Unit,
    onOpenChat: () -> Unit,
    modifier: Modifier,
) {
    val tone = ReasonTone.Orange
    HoistedCoordinate(
        match, 1, tone, ImHereCopy.CARD_PILL,
        ImHereCopy.cardTime(unreadTime(at, now, zone)),
        modifier,
        footer = {
            if (youHere) {
                ToneCta(tone, ImHereCopy.OPEN_CHAT, onOpenChat)
            } else if (closed) {
                Spacer(Modifier.height(14.dp))
                ImHereClosedButtons(match.name, tone, scanShown, onScan, onOpenChat)
            } else {
                Spacer(Modifier.height(14.dp))
                ImHereCardButtons(match.name, tone, onImHere, onScan)
            }
        },
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(9.dp)) {
            Box(Modifier.clearAndSetSemantics {}) { Icon(BrandIcon.MapPin, 17.dp, tint = tone.fg, strokeWidth = 2.2f) }
            val style = TextStyle(
                color = Fg,
                fontFamily = Manrope,
                fontWeight = FontWeight.SemiBold,
                fontSize = 14.sp,
                lineHeight = (14 * 1.4).sp,
            )
            val text = AnnotatedString(ImHereCopy.named(ImHereCopy.CARD_BODY, match.name))
            // Blink's line box: the pixel audit holds N's own copy to Chrome's (audit/pixel-211).
            Text(text, Modifier.weight(1f).prettyWrap(text, style).blinkLineBox(style), style = style)
        }
    }
}

/**
 * N from meet + 30 (addendum 1, frame B): the window is closed, so `I'm here` is gone -- never a button that does
 * nothing. The line `The I'm here window has closed. If {name} is with you, scan {name}'s code.` (12.5 / 1.45 muted,
 * margin 0 2, pretty wrap), then `Scan {name}'s code` in the I'm here button's place and style (filled, full width,
 * min 48, `camera` 18 / 2.2, 15 / 700, gap 8), then `Open chat` (white, 1.5 border in the tone's chip border, min 46,
 * `message-circle` 17 / 2.2, 14.5 / 700); column gap 8. A scan still counts as the scanner's own I'm here. From meet + 2 h
 * (not [scanShown]) the scan goes too, as it does from the bar: the line and `Open chat` stay.
 */
@Composable
private fun ImHereClosedButtons(name: String, tone: ReasonTone, scanShown: Boolean, onScan: () -> Unit, onOpenChat: () -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(Spacing.md)) {
        val line = TextStyle(color = Muted, fontFamily = Manrope, fontSize = 12.5.sp, lineHeight = (12.5 * 1.45).sp)
        val text = AnnotatedString(ImHereCopy.named(ImHereCopy.BAR_CLOSED, name))
        Text(
            text,
            Modifier.padding(horizontal = 2.dp).testTag(DATE_IM_HERE_CLOSED_LINE_TAG).prettyWrap(text, line).blinkLineBox(line),
            style = line,
        )
        if (scanShown) ImHereFilledButton(BrandIcon.Camera, ImHereCopy.named(ImHereCopy.SCAN_CODE, name), tone, DATE_IM_HERE_SCAN_TAG, onScan)
        ImHereOutlineButton(BrandIcon.MessageCircle, ImHereCopy.OPEN_CHAT, tone, DATE_IM_HERE_OPEN_CHAT_TAG, onOpenChat)
    }
}

/** The card's main action: the tone's fill, the CTA shadow, min 48, the icon 18 / 2.2 and a 15 / 700 label, gap 8. */
@Composable
private fun ImHereFilledButton(icon: BrandIcon, label: String, tone: ReasonTone, tag: String, onClick: () -> Unit) {
    Row(
        Modifier
            .fillMaxWidth()
            .heightIn(min = ComponentSizes.controlHeightMedium)
            .testTag(tag)
            .pressable(Role.Button, onClick = onClick)
            .pillShadows(SolidColor(tone.fg), ShadowCta)
            // A label that wraps (a long name, the largest type) keeps clear of the rounded ends; one line never reaches them.
            .padding(horizontal = Spacing.xxl, vertical = Spacing.xs),
        horizontalArrangement = Arrangement.spacedBy(Spacing.md, Alignment.CenterHorizontally),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(icon, 18.dp, tint = Elevated, strokeWidth = 2.2f)
        // Centred: at the largest type a wrapped label sits in the middle of the pill, as the outline one does.
        val style = TextStyle(color = Elevated, fontFamily = Manrope, fontWeight = FontWeight.Bold, fontSize = 15.sp, textAlign = TextAlign.Center)
        Text(label, Modifier.blinkLineBox(style), style = style)
    }
}

/** The card's secondary action: white, a 1.5 border in the tone's chip border, min 46, the icon 17 / 2.2, 14.5 / 700. */
@Composable
private fun ImHereOutlineButton(icon: BrandIcon, label: String, tone: ReasonTone, tag: String, onClick: () -> Unit) {
    val pill = RoundedCornerShape(50)
    Row(
        Modifier
            .fillMaxWidth()
            .heightIn(min = 46.dp)
            .testTag(tag)
            .pressable(Role.Button, onClick = onClick)
            .background(Elevated, pill)
            .border(1.5.dp, tone.chipBorder, pill)
            // A label that wraps (a long name, the largest type) keeps clear of the rounded ends; one line never reaches them.
            .padding(horizontal = Spacing.xxl, vertical = Spacing.xs),
        horizontalArrangement = Arrangement.spacedBy(Spacing.md, Alignment.CenterHorizontally),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(icon, 17.dp, tint = tone.fg, strokeWidth = 2.2f)
        val style = TextStyle(color = tone.fg, fontFamily = Manrope, fontWeight = FontWeight.Bold, fontSize = 14.5.sp, textAlign = TextAlign.Center)
        Text(label, Modifier.blinkLineBox(style), style = style)
    }
}

/**
 * N's two buttons, the main action on top, their labels in Blink's line box (the pixel audit's). Each grows with its
 * label at the largest type, never cut. The reference gives them only a min-height, centring and the gap; the 16 / 4
 * inset (23 Dec 2026) changes nothing at one line and keeps a wrapped label clear of the pill's rounded ends.
 */
@Composable
private fun ImHereCardButtons(name: String, tone: ReasonTone, onImHere: () -> Unit, onScan: () -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(Spacing.md)) {
        ImHereFilledButton(BrandIcon.MapPin, ImHereCopy.IM_HERE, tone, DATE_IM_HERE_TAP_TAG, onImHere)
        ImHereOutlineButton(BrandIcon.Camera, ImHereCopy.named(ImHereCopy.SCAN_CODE, name), tone, DATE_IM_HERE_SCAN_TAG, onScan)
    }
}

const val DATE_CHANGE_PILL_TAG = "date:change-pill"

/**
 * The locked card's change line and its one pill (3 Dec 2026, replacing the two tiles): `Request to change the meet time.`
 * (13.5 / 1.4 muted, 4 below the locked line), then, 14 below it, the kit's `Button variant="soft" size="md" fullWidth`
 * with a 1.5 hairline of violet at .35 and the `clock` 18 / 2 leading: 48 tall, 15 / 700 violet on raised, gap 8, pill
 * radius, press 0.98 -- all `PrimaryButton`'s. The card is still not tappable; only the pill is, and it opens the Date 05
 * time picker. A label too wide at the largest type wraps and the pill grows: never cut.
 */
@Composable
private fun ChangePill(onTap: () -> Unit) {
    val line = TextStyle(fontFamily = Manrope, fontSize = 13.5.sp, lineHeight = (13.5 * 1.4).sp, color = Muted)
    val text = AnnotatedString(DateCopy.COORD_CHANGE_LINE)
    Text(text, Modifier.padding(top = 4.dp).prettyWrap(text, line).cssLineBox(line.lineHeight), style = line)
    PrimaryButton(
        ChatReason.ChangeTime.label, onTap,
        Modifier.padding(top = 14.dp).testTag(DATE_CHANGE_PILL_TAG),
        variant = PrimaryButtonVariant.Soft, height = 48.dp, labelSize = 15.sp, horizontalPadding = 22.dp,
        // The widest label at 200 % type on a 320 phone is three words; three lines, never an ellipsis.
        labelMaxLines = 3,
        border = BorderStroke(1.5.dp, Purple.copy(alpha = 0.35f)),
        leading = { Icon(BrandIcon.Clock, 18.dp, tint = Purple, strokeWidth = 2f) },
    )
}

const val DATE_CALLOFF_KEEP_TAG = "date:calloff-keep"
const val DATE_CALLOFF_AGREE_TAG = "date:calloff-agree"
const val DATE_CALLOFF_RETRY_TAG = "date:calloff-retry"
const val DATE_CALLOFF_PANEL_TAG = "date:calloff-panel"
const val DATE_CALLOFF_PANEL_CONTENT_TAG = "date:calloff-panel-content"

/**
 * Date 11 J (SHOWUP-212 R12, the reference's `calloff` branch): the other person asked to call the date off together. The
 * hoisted card's frame in orange with a count of 1 and the pulse ring, the tag `Call it off?`, `needs your answer · {time}`;
 * the panel's `calendar` 17 / 2.2 in the tone over the sentence (14 / 600 / 1.4); the amber row, `clock` 15 / 2.4, with the
 * deadline bold; 14 below it two 48 pills, gap 8: `Keep the date` (white, a 1.5 border in the tone) and `Agree` (the tone's
 * fill, `check` 17 / 2.6, `--liq-shadow-cta`). The host's answers; null while one is sending, and they are drawn as they are, disabled for a screen reader.
 */
@Composable
private fun CallOffCoordinate(
    match: DateMatch,
    callOff: CallOff,
    now: Instant,
    zone: ZoneId,
    onKeep: (() -> Unit)?,
    onAgree: (() -> Unit)?,
    failed: Boolean,
    onRetry: () -> Unit,
    modifier: Modifier,
) {
    val tone = ReasonTone.Orange
    HoistedCoordinate(
        match, 1, tone, DateCopy.CALLOFF_TAG,
        ChangeCopy.NEEDS_ANSWER.format(unreadTime(callOff.sentAt, now, zone)),
        modifier,
        footer = {
            Spacer(Modifier.height(10.dp))
            CallOffDeadline(match.name, changeClock(callOff.deadline, zone))
            Spacer(Modifier.height(14.dp))
            CallOffButtons(tone, onKeep, onAgree)
            if (failed) {
                Spacer(Modifier.height(8.dp))
                com.showup.change.ChangeRetryLine(com.showup.chat.ChatCopy.SEND_FAILED, onRetry, DATE_CALLOFF_RETRY_TAG)
            }
        },
        panelTag = DATE_CALLOFF_PANEL_TAG,
    ) {
        Row(Modifier.testTag(DATE_CALLOFF_PANEL_CONTENT_TAG), horizontalArrangement = Arrangement.spacedBy(9.dp), verticalAlignment = Alignment.Top) {
            Box(Modifier.padding(top = 1.dp).clearAndSetSemantics {}) { Icon(BrandIcon.Calendar, 17.dp, tint = tone.fg, strokeWidth = 2.2f) }
            val style = TextStyle(
                color = Fg, fontFamily = Manrope, fontWeight = FontWeight.SemiBold, fontSize = 14.sp, lineHeight = (14 * 1.4).sp,
            )
            val body = AnnotatedString(DateCopy.CALLOFF_BODY.format(match.name))
            Text(body, Modifier.weight(1f).prettyWrap(body, style).blinkLineBox(style), style = style)
        }
    }
}

/** The amber row under the call-off panel: `No answer by {deadline} counts as {name}'s cancel.` */
@Composable
private fun CallOffDeadline(name: String, deadline: String) {
    val text = buildAnnotatedString {
        append(DateCopy.CALLOFF_DEADLINE_LEAD)
        withStyle(SpanStyle(fontWeight = FontWeight.Bold, color = AmberInk)) { append(deadline) }
        append(DateCopy.CALLOFF_DEADLINE_TAIL.format(name))
    }
    AmberNote(text)
}

/** `Keep the date` and `Agree` (min-h 48, pills, gap 8): side by side where both fit their share, stacked where not ([FlexPair]). */
@Composable
private fun CallOffButtons(tone: ReasonTone, onKeep: (() -> Unit)?, onAgree: (() -> Unit)?) {
    val pill = RoundedCornerShape(50)
    // The reference's two `flex: 1` siblings (`flex-basis: 0%`, border-box): Keep starts from its 1.5 border either side
    // (3), Agree from nothing, and they share the rest equally: 151.5 and 148.5 in the 300 of a 343 column, not halves.
    FlexPair(
        gap = 8.dp,
        firstBase = 3.dp,
        secondBase = 0.dp,
        first = {
            Row(
                Modifier
                    .heightIn(min = 48.dp)
                    .testTag(DATE_CALLOFF_KEEP_TAG)
                    .pressableOrInert(Role.Button, onKeep)
                    .background(Elevated, pill)
                    .border(1.5.dp, tone.chipBorder, pill)
                    .padding(horizontal = PAIR_BUTTON_PADDING, vertical = 8.dp),
                horizontalArrangement = Arrangement.Center,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(DateCopy.KEEP_THE_DATE, color = tone.fg, fontFamily = Manrope, fontWeight = FontWeight.Bold, fontSize = 15.sp, textAlign = TextAlign.Center)
            }
        },
        second = {
            Row(
                Modifier
                    .heightIn(min = 48.dp)
                    .testTag(DATE_CALLOFF_AGREE_TAG)
                    .pressableOrInert(Role.Button, onAgree)
                    .pillShadows(SolidColor(tone.fg), ShadowCta)
                    .padding(horizontal = PAIR_BUTTON_PADDING, vertical = 8.dp),
                horizontalArrangement = Arrangement.spacedBy(7.dp, Alignment.CenterHorizontally),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Icon(BrandIcon.Check, 17.dp, tint = Elevated, strokeWidth = 2.6f)
                Text(DateCopy.AGREE_CALLOFF, color = Elevated, fontFamily = Manrope, fontWeight = FontWeight.Bold, fontSize = 15.sp)
            }
        },
    )
}

/**
 * The kit's `Avatar` at 46 with the unread count badge (18, the tone's fill, a 2.5 white ring) and
 * the pulsing ring behind it (`su-pulse-ring`: 1 → 2.6 scale, .55 → 0 by 70%, 1.8 s, the brand curve).
 * Under reduced motion the ring stays still and hidden.
 */
@Composable
private fun MatchAvatar(match: DateMatch, count: Int, tone: Color) {
    val motion = rememberMotion()
    Box(Modifier.size(46.dp)) {
        MatchPhoto(match.name, match.photoUrl, 46.dp, Modifier.aboveWash("avatar", CircleShape))
        if (motion.enabled) {
            val transition = rememberInfiniteTransition(label = "pulse")
            val spec = InfiniteRepeatableSpec<Float>(
                keyframes {
                    durationMillis = Motion.PULSE_RING
                    1f at 0 using ShowUpEasing
                    2.6f at (Motion.PULSE_RING * 0.7).toInt()
                },
                RepeatMode.Restart,
            )
            val alphaSpec = InfiniteRepeatableSpec<Float>(
                keyframes {
                    durationMillis = Motion.PULSE_RING
                    0.55f at 0 using ShowUpEasing
                    0f at (Motion.PULSE_RING * 0.7).toInt()
                },
                RepeatMode.Restart,
            )
            val scale by transition.animateFloat(1f, 2.6f, spec, label = "pulse-scale")
            val alpha by transition.animateFloat(0.55f, 0f, alphaSpec, label = "pulse-alpha")
            Box(
                Modifier
                    .align(Alignment.TopEnd)
                    .offset(x = 3.dp, y = (-3).dp)
                    .size(18.dp)
                    .graphicsLayer { scaleX = scale; scaleY = scale; this.alpha = alpha }
                    .background(tone, CircleShape),
            )
        }
        val digit = with(LocalDensity.current) { 10.5.dp.toSp() }
        // The reference's badge is `width: 18, height: 18, border: 2.5px solid #fff` in a border-box page: 18 across,
        // the ring inside it, the tone's disc 13, the digit's line `lineHeight: 1`. (It was drawn 23 across with the ring
        // outside, which put the disc 2.5 dp low and left of the pulse ring behind it: PIXEL-212.)
        val mark = TextStyle(
            color = Elevated, fontFamily = Manrope, fontWeight = FontWeight.ExtraBold, fontSize = digit, lineHeight = digit,
        )
        Box(
            Modifier
                .align(Alignment.TopEnd)
                .offset(x = 3.dp, y = (-3).dp)
                .size(18.dp)
                .aboveWash("avatar-badge", CircleShape)
                .background(Elevated, CircleShape)
                .padding(2.5.dp)
                .background(tone, CircleShape),
            contentAlignment = Alignment.Center,
        ) {
            // A fixed-size mark, as the TabBar's badge: the count is spoken in the card's text.
            // Unbounded: the digit's own line is taller than the 13 disc (as the TabBar's badge), centred in it, never cut.
            Text(count.toString(), Modifier.wrapContentSize(unbounded = true).blinkLineBox(mark), style = mark, maxLines = 1)
        }
    }
}

/**
 * Two children side by side, [gap] apart and centred on each other, where both fit; the second under
 * the first, [gap] / 2 below, where they do not -- the yield at 200 % type on a narrow phone, so the
 * second is never cut.
 */
@Composable
internal fun InlineOrStack(gap: Dp, content: @Composable () -> Unit) {
    Layout(content) { measurables, constraints ->
        val loose = constraints.copy(minWidth = 0, minHeight = 0)
        val (first, second) = measurables.map { it.measure(loose) }
        val g = gap.roundToPx()
        if (first.width + g + second.width <= constraints.maxWidth) {
            val h = maxOf(first.height, second.height)
            layout(first.width + g + second.width, h) {
                first.place(0, (h - first.height) / 2)
                second.place(first.width + g, (h - second.height) / 2)
            }
        } else {
            layout(maxOf(first.width, second.width), first.height + g / 2 + second.height) {
                first.place(0, 0)
                second.place(0, first.height + g / 2)
            }
        }
    }
}

// ── ⑨ Report a problem ──────────────────────────────────────────────────────

/** ⑨ Always present while the date is active. Danger 6 % fill, 1 px danger 20 %, shield tile 40. */
@Composable
internal fun ReportRow(onReport: () -> Unit, modifier: Modifier = Modifier) {
    Row(
        modifier
            .fillMaxWidth()
            .pressable(Role.Button, onClick = onReport)
            .background(Danger.copy(alpha = 0.06f), RoundedCornerShape(16.dp))
            .border(1.dp, Danger.copy(alpha = 0.20f), RoundedCornerShape(16.dp))
            // 13 / 15 inside the 1 px border.
            .padding(horizontal = 16.dp, vertical = 14.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        IconTile(40.dp, 12.dp, SolidColor(Elevated), BrandIcon.Shield, 19.dp, Danger, 2.1f)
        Spacer(Modifier.width(13.dp))
        Text(
            buildAnnotatedString {
                withStyle(SpanStyle(color = Fg, fontWeight = FontWeight.Bold)) { append(DateCopy.REPORT_TITLE) }
                append(" ")
                append(DateCopy.REPORT_BODY)
            },
            modifier = Modifier
                .weight(1f)
                .fitWordsOf("${DateCopy.REPORT_TITLE} ${DateCopy.REPORT_BODY}", TextStyle(fontFamily = Manrope, fontWeight = FontWeight.Bold, fontSize = 13.5.sp))
                .cssLineBox((13.5 * 1.4).sp),
            color = Muted,
            fontFamily = Manrope,
            fontSize = 13.5.sp,
            lineHeight = (13.5 * 1.4).sp,
        )
        Spacer(Modifier.width(13.dp))
        Icon(BrandIcon.ChevronRight, 18.dp, tint = FgSubtle, strokeWidth = 2.2f)
    }
}

// ── ⑩ intent + Show-up count ────────────────────────────────────────────────

/**
 * The small caps label over a card. [color] and [weight] default to the Date cards' own (subtle, 700);
 * Match Mate's is orange 500 at 800 (SHOWUP-201), the one other tone this label has. Letter-spacing is the
 * reference's numeric 0.08, which is px.
 */
@Composable
internal fun Eyebrow(
    text: String,
    size: Float = 11f,
    modifier: Modifier = Modifier,
    color: Color = FgSubtle,
    weight: FontWeight = FontWeight.Bold,
) = Text(
    text.uppercase(),
    modifier = modifier.fitWordsOf(
        text.uppercase(),
        TextStyle(fontFamily = Manrope, fontWeight = weight, fontSize = size.sp, letterSpacing = 0.08.sp),
    ),
    color = color,
    fontFamily = Manrope,
    fontWeight = weight,
    fontSize = size.sp,
    letterSpacing = 0.08.sp,
)

/** The heart (shared) or the shield, and the eyebrow over the shared motivation. */
@Composable
private fun IntentLine(shared: Boolean, date: ActiveDate) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        if (shared) {
            Icon(BrandIcon.HeartFilled, 20.dp, tint = Orange)
        } else {
            Icon(BrandIcon.ShieldCheck, 20.dp, tint = Purple)
        }
        Spacer(Modifier.width(12.dp))
        Column {
            Eyebrow(if (shared) DateCopy.MUTUAL_INTENT else DateCopy.THEIR_SHOW_UP.format(date.match.name))
            if (shared) {
                val title = motivationOf(date.motivationThem)?.title ?: date.motivationThem.orEmpty()
                Text(
                    title,
                    modifier = Modifier.fitWordsOf(title, TextStyle(fontFamily = Manrope, fontWeight = FontWeight.SemiBold, fontSize = 15.sp)),
                    color = Fg,
                    fontFamily = Manrope,
                    fontWeight = FontWeight.SemiBold,
                    fontSize = 15.sp,
                )
            }
        }
    }
}

/**
 * [line] with [count] at the end of it, [gap] apart and centred, where the line fits on one line beside
 * the count; [count] under the line, start-aligned, where it does not -- iOS's `ViewThatFits`. Always
 * beside, a 320 phone narrowed the intent's column one letter short of `Long-term` (the 4 Nov 2026
 * device audit).
 */
@Composable
private fun BesideOrUnder(gap: Dp, line: @Composable () -> Unit, count: @Composable () -> Unit) {
    Layout(contents = listOf(line, count)) { (lines, counts), constraints ->
        val l = lines.first()
        val c = counts.first()
        val space = gap.roundToPx()
        val oneLine = l.maxIntrinsicWidth(Constraints.Infinity)
        val pill = c.measure(Constraints(maxWidth = constraints.maxWidth))
        if (oneLine + space + pill.width <= constraints.maxWidth) {
            val drawn = l.measure(Constraints(maxWidth = constraints.maxWidth - space - pill.width))
            val height = maxOf(drawn.height, pill.height)
            layout(constraints.maxWidth, height) {
                drawn.place(0, (height - drawn.height) / 2)
                pill.place(constraints.maxWidth - pill.width, (height - pill.height) / 2)
            }
        } else {
            val drawn = l.measure(Constraints(maxWidth = constraints.maxWidth))
            val under = space * 2 / 3
            layout(constraints.maxWidth, drawn.height + under + pill.height) {
                drawn.place(0, 0)
                pill.place(0, drawn.height + under)
            }
        }
    }
}

/**
 * The address and Copy: the address wrapping beside Copy while its widest word fits there; where it
 * does not (the largest type on a narrow phone) Copy under it, rather than the address breaking inside
 * a word -- `Oranienstrass` / `e` (the 4 Nov 2026 device audit). iOS's `ViewThatFits` the same.
 */
@Composable
private fun AddressRow(address: String, copied: Boolean, onCopy: () -> Unit, modifier: Modifier = Modifier) {
    val style = TextStyle(fontFamily = Manrope, fontSize = 12.5.sp)
    val measurer = rememberTextMeasurer()
    val density = LocalDensity.current
    val widest = remember(address, density) {
        address.split(' ', '\u200B').filter { it.isNotEmpty() }.maxOfOrNull { measurer.measure(it, style, softWrap = false).size.width } ?: 0
    }
    Layout(
        contents = listOf(
            {
                Text(
                    address,
                    modifier = Modifier.fitWords(widest).cssLineBox((12.5 * 1.35).sp),
                    color = Muted,
                    fontFamily = Manrope,
                    fontSize = 12.5.sp,
                    lineHeight = (12.5 * 1.35).sp,
                )
            },
            { CopyAddress(copied, onCopy) },
        ),
        modifier = modifier,
    ) { (texts, copies), constraints ->
        val gap = 8.dp.roundToPx()
        val pill = copies.first().measure(Constraints())
        val room = constraints.maxWidth - pill.width - gap
        if (widest <= room) {
            val text = texts.first().measure(Constraints(maxWidth = room))
            val height = maxOf(text.height, pill.height)
            layout(text.width + gap + pill.width, height) {
                text.place(0, (height - text.height) / 2)
                pill.place(text.width + gap, (height - pill.height) / 2)
            }
        } else {
            val text = texts.first().measure(Constraints(maxWidth = constraints.maxWidth))
            val under = 6.dp.roundToPx()
            layout(maxOf(text.width, pill.width), text.height + under + pill.height) {
                text.place(0, 0)
                pill.place(0, text.height + under)
            }
        }
    }
}

/** A shared value as a selected chip with the shared check -- Search's shared mark. */
@Composable
private fun SharedValueChip(label: String, icon: BrandIcon?, tone: ChipTone, size: ChipSize, iconSize: Dp, stroke: Float) = Chip(
    label = label,
    selected = true,
    tone = tone,
    size = size,
    leading = icon?.let { { ink -> Icon(it, iconSize, tint = ink, strokeWidth = stroke) } },
)

/**
 * ⑩ Only what matches: the intent line when both motivations are equal, otherwise the row keeps the
 * count under `{name}'s Show-up`; `You both want` with the shared vibes only, absent when none.
 */
@OptIn(ExperimentalLayoutApi::class)
@Composable
internal fun IntentCard(date: ActiveDate, modifier: Modifier = Modifier) {
    val shared = intentShared(date.motivationYou, date.motivationThem)
    // 11 / 13 inside the 1 px border.
    Card(modifier, contentPadding = PaddingValues(horizontal = 14.dp, vertical = 12.dp)) {
        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
            BesideOrUnder(
                gap = 12.dp,
                line = { IntentLine(shared, date) },
                count = { ShowUpCount(date.match.showUp, ShowUpCountSize.Sm) },
            )
            if (date.sharedVibes.isNotEmpty()) {
                Box(Modifier.fillMaxWidth().height(1.dp).background(BorderSoft))
                Column {
                    Eyebrow(DateCopy.YOU_BOTH_WANT)
                    Spacer(Modifier.height(5.dp))
                    FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        date.sharedVibes.forEach { id ->
                            SharedValueChip(vibeLabel(id) ?: id, vibeIcon(id), ChipTone.Orange, ChipSize.Sm, 11.dp, 2.4f)
                        }
                    }
                }
            }
        }
    }
}

// ── ⑪ quick actions ─────────────────────────────────────────────────────────

/**
 * ⑪ Three tiles, gap 8 (Order Ride hidden until a ride-app API exists). Directions needs a place,
 * so with none there are two.
 */
@Composable
internal fun QuickActions(
    hasPlace: Boolean,
    onDirections: () -> Unit,
    onShare: () -> Unit,
    onCalendar: () -> Unit,
    modifier: Modifier = Modifier,
) {
    Row(modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        if (hasPlace) QuickTile(BrandIcon.Navigation, DateCopy.DIRECTIONS, onDirections)
        QuickTile(BrandIcon.Share, DateCopy.SHARE_DATE, onShare)
        QuickTile(BrandIcon.Calendar, DateCopy.CALENDAR, onCalendar)
    }
}

@Composable
private fun androidx.compose.foundation.layout.RowScope.QuickTile(icon: BrandIcon, label: String, onClick: () -> Unit) {
    Column(
        Modifier
            .weight(1f)
            .pressable(Role.Button, onClick = onClick)
            .background(Elevated, RoundedCornerShape(16.dp))
            .border(1.dp, BorderSoft, RoundedCornerShape(16.dp))
            // 14 / 0 inside the 1 px border.
            .padding(horizontal = 1.dp, vertical = 15.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        Icon(icon, 18.dp, tint = Purple, strokeWidth = 2f)
        // Wraps between words (`Share / Date`) at a large type on a narrow phone, and a single word
        // wider than the tile (`Directions` at 200 %) shrinks just enough -- never cut, as `ShowUpCount`.
        val style = TextStyle(fontFamily = Manrope, fontWeight = FontWeight.SemiBold, fontSize = 12.sp, color = Fg)
        val measurer = rememberTextMeasurer()
        val density = LocalDensity.current
        val longestWord = remember(label, density) {
            label.split(' ').maxOf { measurer.measure(it, style, softWrap = false).size.width }
        }
        Text(
            label,
            modifier = Modifier.fitWords(longestWord),
            style = style,
            textAlign = TextAlign.Center,
        )
    }
}

// ── ⑫ About ─────────────────────────────────────────────────────────────────

/** ⑫ The mini profile: photo 92 r16, `{name}, {age}`, area · distance, `ShowUpCount` xs, and the link. */
@Composable
internal fun AboutCard(match: DateMatch, onSeeProfile: () -> Unit, modifier: Modifier = Modifier) {
    // Padding 0, its contents inside the 1 px border.
    Card(modifier, contentPadding = PaddingValues(1.dp)) {
        Row(Modifier.padding(14.dp), verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.size(92.dp).clip(RoundedCornerShape(16.dp))) {
                PhotoBackdrop(match.photoUrl.orEmpty(), 0, Modifier.fillMaxSize())
            }
            Spacer(Modifier.width(14.dp))
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                val title = match.age?.let { DateCopy.NAME_AGE.format(match.name, it) } ?: match.name
                Text(
                    title,
                    modifier = Modifier.fitWordsOf(title, SerifBold.copy(fontSize = 20.sp)),
                    style = SerifBold.copy(fontSize = 20.sp),
                )
                aboutLine(match.district, match.distanceKm)?.let {
                    Text(
                        it,
                        modifier = Modifier.fitWordsOf(it, TextStyle(fontFamily = Manrope, fontWeight = FontWeight.Medium, fontSize = 12.sp)),
                        color = FgSubtle,
                        fontFamily = Manrope,
                        fontWeight = FontWeight.Medium,
                        fontSize = 12.sp,
                    )
                }
                ShowUpCount(match.showUp, ShowUpCountSize.Xs)
            }
        }
        // Drawn 43 tall, as the reference's 12 / 12 around a 13 line under its 1 px `border-top`, which
        // CSS counts in the height and the drawn rule here does not -- hence 13 above.
        DrawnSmall(DateCopy.SEE_PROFILE.format(match.name), onSeeProfile, touch = Modifier.fillMaxWidth()) { press ->
            Row(
                Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(bottomStart = 19.dp, bottomEnd = 19.dp))
                    .then(press)
                    .background(Raised)
                    .drawTopRule()
                    .padding(start = 16.dp, end = 16.dp, top = 13.dp, bottom = 12.dp),
                horizontalArrangement = Arrangement.Center,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(
                    DateCopy.SEE_PROFILE.format(match.name),
                    modifier = Modifier.fitWordsOf(
                        DateCopy.SEE_PROFILE.format(match.name),
                        TextStyle(fontFamily = Manrope, fontWeight = FontWeight.SemiBold, fontSize = 13.sp),
                    ),
                    color = Purple,
                    fontFamily = Manrope,
                    fontWeight = FontWeight.SemiBold,
                    fontSize = 13.sp,
                )
                Spacer(Modifier.width(6.dp))
                Icon(BrandIcon.ChevronRight, 14.dp, tint = Purple, strokeWidth = 2.4f)
            }
        }
    }
}

private fun Modifier.drawTopRule(): Modifier = drawBehind {
    drawRect(BorderSoft, size = Size(size.width, 1.dp.toPx()))
}

// ── ⑬ in common ─────────────────────────────────────────────────────────────

/**
 * ⑬ Only what both filled in: the motivation when it is shared, then the shared interests. No
 * overlap, no card (Search's rule).
 */
@OptIn(ExperimentalLayoutApi::class)
@Composable
internal fun CommonCard(date: ActiveDate, modifier: Modifier = Modifier) {
    val chips = commonChips(date)
    if (chips.isEmpty()) return
    // 16 inside the 1 px border.
    Card(modifier, contentPadding = PaddingValues(17.dp)) {
        Eyebrow(DateCopy.IN_COMMON, size = 13f)
        Spacer(Modifier.height(10.dp))
        FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            chips.forEach { (label, icon) -> SharedValueChip(label, icon, ChipTone.Lavender, ChipSize.Md, 13.dp, 2.2f) }
        }
    }
}

// ── ⑭ How the date works ────────────────────────────────────────────────────

/** ⑭ Four rows, gap 14. Rows 1, 2 and 4 rewritten 8 Dec 2026 for the proof rework: a fixed meeting point, I'm here, an end without a review. */
@Composable
internal fun DateWorksCard(date: ActiveDate, zone: ZoneId, modifier: Modifier = Modifier) {
    val rows = listOf(
        Triple(BrandIcon.MapPin, worksMeetLine(date, zone), DateCopy.WORKS_MEET_SUB),
        Triple(BrandIcon.Navigation, DateCopy.WORKS_IM_HERE, worksWindowLine(date, zone)),
        Triple(BrandIcon.Clock, DateCopy.WORKS_THIRTY, DateCopy.WORKS_THIRTY_SUB),
        Triple(BrandIcon.Check, DateCopy.WORKS_END, DateCopy.WORKS_END_SUB),
    )
    // 16 inside the 1 px border.
    Card(modifier, contentPadding = PaddingValues(17.dp)) {
        Text(DateCopy.WORKS_TITLE, style = SerifBold.copy(fontSize = 18.sp), modifier = Modifier.semantics { heading() })
        Spacer(Modifier.height(14.dp))
        Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
            rows.forEach { (icon, title, sub) ->
                Row(verticalAlignment = Alignment.Top) {
                    IconTile(
                        32.dp, 10.dp,
                        Brush.verticalGradient(colorStops = BlushStops.toTypedArray()),
                        icon, 16.dp, Orange, 2.2f,
                    )
                    Spacer(Modifier.width(14.dp))
                    Column(Modifier.weight(1f)) {
                        Text(
                            title,
                            modifier = Modifier.fitWordsOf(title, TextStyle(fontFamily = Manrope, fontWeight = FontWeight.Bold, fontSize = 15.sp)),
                            color = Fg,
                            fontFamily = Manrope,
                            fontWeight = FontWeight.Bold,
                            fontSize = 15.sp,
                        )
                        Text(
                            sub,
                            modifier = Modifier
                                .padding(top = 2.dp)
                                .fitWordsOf(sub, TextStyle(fontFamily = Manrope, fontSize = 13.sp))
                                .cssLineBox((13 * 1.4).sp),
                            color = Muted,
                            fontFamily = Manrope,
                            fontSize = 13.sp,
                            lineHeight = (13 * 1.4).sp,
                        )
                    }
                }
            }
        }
    }
}

// ── ⑱ Cancel my date ────────────────────────────────────────────────────────

const val DATE_QUIET_LINE_TAG = "date:cancel-quiet-line"
/** The quiet line's 320 box with its padding, and its text box inside the padding (the pixel audit measures both). */
const val DATE_QUIET_BOX_TAG = "date:quiet-box"
const val DATE_QUIET_CONTENT_TAG = "date:quiet-content"

/** What sits at the end of the scroll where the red link was: the link, its quiet line once it is gone for good, or nothing ([cancelSlot]). */
@Composable
internal fun CancelSlotView(slot: CancelSlot, onCancel: (() -> Unit)?) {
    when (slot) {
        CancelSlot.Link -> CancelLink(onCancel, Modifier.testTag(DATE_CANCEL_TAG))
        is CancelSlot.QuietLine -> QuietLine(slot.text, Modifier.testTag(DATE_QUIET_LINE_TAG))
        CancelSlot.None -> Unit
    }
}

/** ⑦ The link: danger 13 / 600, centred, padding 10 0. Date 07's sheet (SHOWUP-214) gives its tap a meaning. */
@Composable
internal fun CancelLink(onCancel: (() -> Unit)?, modifier: Modifier = Modifier) {
    Box(modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
        DrawnSmall(DateCopy.CANCEL_DATE, onCancel) { press ->
            Text(
                DateCopy.CANCEL_DATE,
                modifier = press.padding(vertical = 10.dp),
                color = Danger,
                fontFamily = Manrope,
                fontWeight = FontWeight.SemiBold,
                fontSize = 13.sp,
            )
        }
    }
}

/**
 * ⑧ The quiet line in the link's place: 12.5 / 1.5 subtle, as the ticket says (Esma, 22 Dec 2026), centred, `max-width: 320` as a centred box, padding 10 28 0
 * (CSS `border-box`: the 320 counts the padding), `text-wrap: pretty`. Not tappable, no role.
 */
@Composable
private fun QuietLine(text: String, modifier: Modifier = Modifier) {
    val style = TextStyle(fontFamily = Manrope, fontSize = 12.5.sp, lineHeight = (12.5 * 1.5).sp, color = FgSubtle, textAlign = TextAlign.Center)
    val annotated = AnnotatedString(text)
    Box(modifier.fillMaxWidth(), contentAlignment = Alignment.TopCenter) {
        // Two boxes, two tags (one layout node holds one test tag): the 320 box with its padding, and the text's own box
        // inside the padding. The pixel audit gates both, so a padding or max-width slip cannot hide in a centred run.
        Box(Modifier.widthIn(max = 320.dp).testTag(DATE_QUIET_BOX_TAG)) {
            Box(Modifier.padding(start = 28.dp, end = 28.dp, top = 10.dp).testTag(DATE_QUIET_CONTENT_TAG)) {
                Text(annotated, Modifier.prettyWrap(annotated, style).cssLineBox(style.lineHeight), style = style)
            }
        }
    }
}
