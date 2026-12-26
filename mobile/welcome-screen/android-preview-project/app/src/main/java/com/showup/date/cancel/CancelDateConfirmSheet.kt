/*
 * CancelDateConfirmSheet.kt
 * ShowUp · A to E, the Cancel my date sheet (SHOWUP-214), from `CancelDateConfirmSheet` in `screen-cancel-my-date-reference.jsx`
 *
 * ONE MODAL SHELL. Chat not open (A), message written (B), chat open (C), from meet - 0:45 (D) and a failed cancel (E) are
 * one sheet whose parts are replaced in place -- never a second sheet. The shell scrolls inside, so the buttons are
 * reached by scrolling on every phone, and it is the app's own [ModalShell]: the same rise, the same scrim, the same
 * blur behind it as every other sheet.
 *
 * The screen takes values and lambdas ([CancelUi], [CancelActions]); it never receives a navigator, so every frame
 * renders in every state at every size with no device.
 *
 * Numbers are the reference's, with CSS's border-in-the-box counted into the padding where Compose only draws a
 * border (a row's 13 + its 1 px), the line boxes as `cssLineBox`, and the portrait's missing-photo treatment the
 * Date screen hero's own (`PhotoBackdrop`'s placeholder gradient).
 */
package com.showup.date.cancel

import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.BiasAlignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.platform.testTag
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.runtime.remember
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.disabled
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import com.showup.date.DrawnSmall
import com.showup.date.end.EndErrorBox
import com.showup.date.pressable
import com.showup.designsystem.AmberBorder
import com.showup.designsystem.AmberFill
import com.showup.designsystem.AmberIcon
import com.showup.designsystem.AmberInk
import com.showup.designsystem.BlushWash
import com.showup.designsystem.Border
import com.showup.designsystem.BorderSoft
import com.showup.designsystem.ComponentSizes
import com.showup.designsystem.DangerFg
import com.showup.designsystem.Elevated
import com.showup.designsystem.Fg
import com.showup.designsystem.FgSubtle
import com.showup.designsystem.LilacWash
import com.showup.designsystem.Lora
import com.showup.designsystem.Manrope
import com.showup.designsystem.ModalShell
import com.showup.designsystem.Motion
import com.showup.designsystem.Muted
import com.showup.designsystem.Orange
import com.showup.designsystem.Purple
import com.showup.designsystem.SheetPrimaryButton
import com.showup.designsystem.ShadowViolet
import com.showup.designsystem.ShowUpEasing
import com.showup.designsystem.cssLineBox
import com.showup.designsystem.prettyWrap
import com.showup.designsystem.rememberMotion
import com.showup.search.PhotoBackdrop
import com.showup.welcome.BrandIcon
import com.showup.welcome.Icon
import com.showup.welcome.WashHeadline
import java.time.ZoneId

const val CANCEL_SHEET_TAG = "cancel:sheet"
const val CANCEL_PORTRAIT_TAG = "cancel:portrait"
const val CANCEL_PILL_TAG = "cancel:pill"
const val CANCEL_HEADLINE_TAG = "cancel:headline"
const val CANCEL_REASON_TAG = "cancel:reason"
const val CANCEL_SOLUTION_TAG = "cancel:solution"
const val CANCEL_SOLUTION_BODY_TAG = "cancel:solution-body"
const val CANCEL_TILE_TAG = "cancel:tile"
const val CANCEL_TALK_TAG = "cancel:talk"
const val CANCEL_MESSAGE_TAG = "cancel:message"
const val CANCEL_COUNT_TAG = "cancel:count"
const val CANCEL_NOTE_TAG = "cancel:note"
const val CANCEL_NOTE_FIELD_TAG = "cancel:note-field"
const val CANCEL_COUNTER_TAG = "cancel:counter"
const val CANCEL_KEEP_TAG = "cancel:keep"
const val CANCEL_CONFIRM_TAG = "cancel:confirm"
const val CANCEL_WARNING_TAG = "cancel:warning"

/**
 * The reference's own red (`#dc2626`) for the link and the warning line. It is not `--liq-danger` (`#FB323B`): the sheet
 * draws a deeper one on purpose, and no token holds it. 4.7:1 on the canvas, so it keeps the reference's value (R12).
 */
internal val CancelRed = Color(0xFFDC2626)

/** Every tap the sheet can send. The host binds them to the model; a test records them. */
data class CancelActions(
    val onKeep: () -> Unit = {},
    val onDismiss: () -> Unit = {},
    val onMessage: () -> Unit = {},
    val onTile: () -> Unit = {},
    val onNote: (String) -> Unit = {},
    val onCancel: () -> Unit = {},
)

private val TitleStyle = TextStyle(
    fontFamily = Lora, fontWeight = FontWeight.Bold, fontSize = 27.sp, lineHeight = (27 * 1.14).sp,
    letterSpacing = (-0.01).em, color = Fg, textAlign = TextAlign.Center,
)
private val BodyStyle = TextStyle(fontFamily = Manrope, fontSize = 15.sp, lineHeight = (15 * 1.55).sp, color = Muted, textAlign = TextAlign.Center)
private val ReasonStyle = TextStyle(fontFamily = Manrope, fontSize = 13.5.sp, lineHeight = (13.5 * 1.5).sp, color = Muted)
private val SolutionTitle = TextStyle(fontFamily = Manrope, fontWeight = FontWeight.ExtraBold, fontSize = 13.5.sp, color = Fg)
private val SolutionBody = TextStyle(fontFamily = Manrope, fontSize = 13.sp, lineHeight = (13 * 1.5).sp, color = Muted)
private val CountStyle = TextStyle(
    fontFamily = Manrope, fontWeight = FontWeight.SemiBold, fontSize = 13.sp, lineHeight = (13 * 1.5).sp, color = AmberInk,
)
private val WarningStyle = TextStyle(
    fontFamily = Manrope, fontWeight = FontWeight.Bold, fontSize = 12.sp, lineHeight = (12 * 1.4).sp,
    color = CancelRed, textAlign = TextAlign.Center,
)
private val NoteTextStyle = TextStyle(fontFamily = Manrope, fontSize = 14.5.sp, lineHeight = (14.5 * 1.45).sp, color = Fg)

/** The runs as the reference draws them: `<strong>` is 700 in the ink. Its `<em>` is drawn plain (no Manrope italics). */
internal fun runsToText(runs: List<Run>): AnnotatedString = buildAnnotatedString {
    for (r in runs) {
        when (r.style) {
            RunStyle.Plain -> append(r.text)
            RunStyle.Bold -> withStyle(SpanStyle(fontWeight = FontWeight.Bold, color = Fg)) { append(r.text) }
        }
    }
}

@Composable
private fun CancelText(text: AnnotatedString, style: TextStyle, modifier: Modifier = Modifier, pretty: Boolean = true) {
    Text(
        text,
        modifier = modifier.let { if (pretty) it.prettyWrap(text, style, centered = style.textAlign == TextAlign.Center) else it }.cssLineBox(style.lineHeight),
        style = style,
    )
}

// ── the shell ───────────────────────────────────────────────────────────────────────────────────

/**
 * A to E while the model's sheet is open, nothing otherwise. The scrim, back and swipe all close it (the model's
 * `dismiss`); nothing is stored. [ModalShell] holds the sheet at the end of its scroll while the keyboard is up, so the
 * field, its counter and both buttons show together on a short phone.
 */
@Composable
fun CancelDateSheetHost(ui: CancelUi, zone: ZoneId, actions: CancelActions) {
    val date = ui.date
    if (!ui.open || date == null) return
    ModalShell(
        label = CancelCopy.SHEET_LABEL,
        onDismiss = { actions.onDismiss() },
        endOnKeyboard = true,
        contentPadding = PaddingValues(0.dp),
    ) {
        CancelDateConfirmSheet(ui, date.match.name, guardPill(date, zone), date.match.photoUrl, actions)
    }
}

/**
 * The sheet's content, padding `10 0 26`, in the reference's order: the portrait, the title and body, the three reasons,
 * the solution box, the amber count, the message and the choices.
 */
@Composable
fun CancelDateConfirmSheet(ui: CancelUi, name: String, pill: String, photoUrl: String?, actions: CancelActions) {
    Column(Modifier.fillMaxWidth().testTag(CANCEL_SHEET_TAG).padding(top = 10.dp, bottom = 26.dp)) {
        Portrait(name, pill, photoUrl)
        TitleAndBody(name)
        Reasons(name)
        if (ui.solutionBox) Solution(ui, name, actions)
        CountBox()
        NoteBlock(ui, name, actions)
        Choices(ui, name, actions)
    }
}

// ── the portrait ────────────────────────────────────────────────────────────────────────────────

/** The match, made real: the photo 244 tall, radius 24, `center 22%`, the ink gradient, the pill and the line. */
@Composable
private fun Portrait(name: String, pill: String, photoUrl: String?) {
    val shape = RoundedCornerShape(24.dp)
    // 244 is a floor: at the largest type the caption sets the height instead of being cut at the top. The photo and the
    // ramp take the box's size (`matchParentSize`), so only the caption measures it.
    Box(Modifier.padding(start = 20.dp, top = 6.dp, end = 20.dp).fillMaxWidth().heightIn(min = 244.dp).clip(shape).testTag(CANCEL_PORTRAIT_TAG)) {
        // 22% down: the Compose bias for a CSS object-position percentage p is 2p - 1.
        PhotoBackdrop(photoUrl.orEmpty(), 0, Modifier.matchParentSize(), alignment = BiasAlignment(0f, -0.56f))
        // rgba(29,17,41,0) at 38% to rgba(29,17,41,.78): the ink at both ends, so the ramp never passes through grey.
        val ink = Color(0xFF1D1129)
        Box(
            Modifier.matchParentSize().background(
                Brush.verticalGradient(0.38f to ink.copy(alpha = 0f), 1f to ink.copy(alpha = 0.78f)),
            ),
        )
        Column(Modifier.align(Alignment.BottomStart).padding(start = 18.dp, end = 18.dp, bottom = 16.dp)) {
            // The reference's `backdrop-filter: blur(6px)` is dropped on purpose: Compose has no cheap backdrop blur
            // below API 31 (minSdk is 30), and over the gradient the 16 % white tint reads the same without it.
            val pillShape = RoundedCornerShape(50)
            Row(
                Modifier
                    .testTag(CANCEL_PILL_TAG)
                    .background(Color.White.copy(alpha = 0.16f), pillShape)
                    .border(1.dp, Color.White.copy(alpha = 0.28f), pillShape)
                    // Pad 5 11, plus the 1 px border, which CSS counts in the box.
                    .padding(horizontal = 12.dp, vertical = 6.dp),
                horizontalArrangement = Arrangement.spacedBy(6.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Icon(BrandIcon.Calendar, 13.dp, tint = Color.White, strokeWidth = 2.4f)
                Text(pill, color = Color.White, fontFamily = Manrope, fontWeight = FontWeight.Bold, fontSize = 11.5.sp)
            }
            Spacer(Modifier.height(8.dp))
            val counting = TextStyle(
                fontFamily = Lora, fontWeight = FontWeight.Bold, fontSize = 24.sp, lineHeight = (24 * 1.1).sp,
                letterSpacing = (-0.01).em, color = Color.White,
            )
            Text(CancelCopy.COUNTING.format(name), Modifier.cssLineBox(counting.lineHeight), style = counting)
        }
    }
}

// ── the title and the body ──────────────────────────────────────────────────────────────────────

@Composable
private fun TitleAndBody(name: String) {
    Column(Modifier.fillMaxWidth().padding(start = 24.dp, top = 20.dp, end = 24.dp), horizontalAlignment = Alignment.CenterHorizontally) {
        WashHeadline(
            parts = listOf(CancelCopy.TITLE_LEAD to false, CancelCopy.TITLE_ITALIC to true),
            fontSize = 27.sp,
            lineHeight = TitleStyle.lineHeight,
            letterSpacing = TitleStyle.letterSpacing,
            textAlign = TextAlign.Center,
            cssLineBox = true,
            modifier = Modifier.fillMaxWidth().testTag(CANCEL_HEADLINE_TAG).semantics { heading() },
        )
        Spacer(Modifier.height(10.dp))
        CancelText(runsToText(CancelCopy.body(name)), BodyStyle, Modifier.widthIn(max = 330.dp))
    }
}

// ── the reasons ─────────────────────────────────────────────────────────────────────────────────

@Composable
private fun Reasons(name: String) {
    Column(Modifier.fillMaxWidth().padding(start = 24.dp, top = 20.dp, end = 24.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
        val icons = listOf(BrandIcon.Smile, BrandIcon.Heart, BrandIcon.Star)
        CancelCopy.reasons(name).forEachIndexed { index, runs ->
            val shape = RoundedCornerShape(16.dp)
            Row(
                Modifier
                    .fillMaxWidth()
                    .testTag(CANCEL_REASON_TAG)
                    .background(LilacWash, shape)
                    .border(1.dp, BorderSoft, shape)
                    // Pad 13 15, plus the 1 px border, which CSS counts in the box.
                    .padding(horizontal = 16.dp, vertical = 14.dp),
                horizontalArrangement = Arrangement.spacedBy(13.dp),
                verticalAlignment = Alignment.Top,
            ) {
                Box(
                    Modifier.padding(top = 1.dp).size(34.dp).background(Purple.copy(alpha = 0.10f), RoundedCornerShape(11.dp)),
                    contentAlignment = Alignment.Center,
                ) { Icon(icons[index], 18.dp, tint = Purple, strokeWidth = 2.2f) }
                CancelText(runsToText(runs), ReasonStyle.copy(textAlign = TextAlign.Start), Modifier.weight(1f))
            }
        }
    }
}

// ── the solution box ────────────────────────────────────────────────────────────────────────────

/**
 * `Sometimes life happens`, with what is left of the ways out: `Change meet time` while a new time can still be agreed,
 * `Message {name}` while the chat is open. Drawn only when at least one of them is, so the heading never stands over
 * nothing. One column, gap 10.
 */
@Composable
private fun Solution(ui: CancelUi, name: String, actions: CancelActions) {
    val shape = RoundedCornerShape(18.dp)
    Column(Modifier.fillMaxWidth().padding(start = 24.dp, top = 18.dp, end = 24.dp)) {
        Column(
            Modifier
                .fillMaxWidth()
                .testTag(CANCEL_SOLUTION_TAG)
                .background(BlushWash, shape)
                .border(1.dp, Orange.copy(alpha = 0.18f), shape)
                // Pad 16 16 15, plus the 1 px border, which CSS counts in the box.
                .padding(start = 17.dp, top = 17.dp, end = 17.dp, bottom = 16.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            Row(horizontalArrangement = Arrangement.spacedBy(9.dp), verticalAlignment = Alignment.CenterVertically) {
                Icon(BrandIcon.MessageCircle, 17.dp, tint = Orange, strokeWidth = 2.3f)
                CancelText(AnnotatedString(CancelCopy.SOLUTION_TITLE.format(name)), SolutionTitle.copy(lineHeight = (13.5 * 1.366).sp), Modifier.weight(1f), pretty = true)
            }
            if (ui.changeTile) {
                CancelText(AnnotatedString(CancelCopy.SOLUTION_BODY.format(name)), SolutionBody, Modifier.testTag(CANCEL_SOLUTION_BODY_TAG))
                Tile(inert = ui.cancelling, onClick = actions.onTile)
            }
            if (ui.messageShown) {
                CancelText(AnnotatedString(CancelCopy.TALK_FIRST.format(name)), SolutionBody, Modifier.testTag(CANCEL_TALK_TAG))
                MessageButton(name, actions.onMessage, inert = ui.cancelling)
            }
        }
    }
}

/** `Change meet time`: white, radius 16, the soft border, pad 14 8, the clock 18 / 2 in violet over 13 / 600. */
@Composable
private fun Tile(inert: Boolean, onClick: () -> Unit) {
    val shape = RoundedCornerShape(16.dp)
    Column(
        Modifier
            .fillMaxWidth()
            .testTag(CANCEL_TILE_TAG)
            .alpha(if (inert) 0.6f else 1f)
            .then(if (inert) Modifier.semantics(mergeDescendants = true) { role = Role.Button; disabled() } else Modifier.pressable(Role.Button, onClick = onClick))
            .background(Elevated, shape)
            .border(1.dp, BorderSoft, shape)
            // Pad 14 8, plus the 1 px border, which CSS counts in the box.
            .padding(vertical = 15.dp, horizontal = 9.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        Icon(BrandIcon.Clock, 18.dp, tint = Purple, strokeWidth = 2f)
        Text(CancelCopy.CHANGE_TIME, color = Fg, fontFamily = Manrope, fontWeight = FontWeight.SemiBold, fontSize = 13.sp, textAlign = TextAlign.Center)
    }
}

/**
 * `Message {name}`: white, h 48, radius 14, the orange hairline, `message-circle` 17 / 2.4 over 15 / 700, all in
 * `--liq-orange-500` as the reference draws it: the CTA orange, as everywhere else (Esma, 22 Dec 2026: no darker orange).
 */
@Composable
private fun MessageButton(name: String, onClick: () -> Unit, inert: Boolean) {
    val shape = RoundedCornerShape(14.dp)
    Box(
        Modifier
            .fillMaxWidth()
            .heightIn(min = 48.dp)
            .testTag(CANCEL_MESSAGE_TAG)
            .alpha(if (inert) 0.6f else 1f)
            .then(if (inert) Modifier.semantics(mergeDescendants = true) { role = Role.Button; disabled() } else Modifier.pressable(Role.Button, onClick = onClick))
            .background(Elevated, shape)
            .border(1.dp, Orange.copy(alpha = 0.35f), shape)
            .padding(horizontal = 12.dp),
        contentAlignment = Alignment.Center,
    ) {
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
            Icon(BrandIcon.MessageCircle, 17.dp, tint = Orange, strokeWidth = 2.4f)
            Text(
                CancelCopy.MESSAGE.format(name), color = Orange, fontFamily = Manrope, fontWeight = FontWeight.Bold, fontSize = 15.sp,
                textAlign = TextAlign.Center, modifier = Modifier.weight(1f, fill = false),
            )
        }
    }
}

// ── what it counts ──────────────────────────────────────────────────────────────────────────────

/** The amber box: the calendar 17 / 2.3 in the amber ink, then `Counts as one of your last 5 dates, not confirmed.` */
@Composable
private fun CountBox() {
    val shape = RoundedCornerShape(14.dp)
    Column(Modifier.fillMaxWidth().padding(start = 24.dp, top = 16.dp, end = 24.dp)) {
        Row(
            Modifier
                .fillMaxWidth()
                .testTag(CANCEL_COUNT_TAG)
                .background(AmberFill, shape)
                .border(1.dp, AmberBorder.copy(alpha = 0.28f), shape)
                // Pad 14 16, plus the 1 px border, which CSS counts in the box.
                .padding(horizontal = 17.dp, vertical = 15.dp),
            horizontalArrangement = Arrangement.spacedBy(11.dp),
            verticalAlignment = Alignment.Top,
        ) {
            Box(Modifier.padding(top = 1.dp).clearAndSetSemantics {}) { Icon(BrandIcon.Calendar, 17.dp, tint = AmberIcon, strokeWidth = 2.3f) }
            CancelText(AnnotatedString(CancelCopy.COUNTS), CountStyle, Modifier.weight(1f))
        }
    }
}

// ── the message ─────────────────────────────────────────────────────────────────────────────────

/**
 * `Tell {name} why`, its helper, the three-row field and the counter. The counter is the RAW length over 300 and goes
 * to the danger ink from 280 (arriving over [Motion.FAST], as every state change does). The field says its counter
 * state to a screen reader, and the counter itself is not read a second time.
 */
@Composable
private fun NoteBlock(ui: CancelUi, name: String, actions: CancelActions) {
    val motion = rememberMotion()
    Column(Modifier.fillMaxWidth().testTag(CANCEL_NOTE_TAG).padding(start = 24.dp, top = 18.dp, end = 24.dp)) {
        Text(
            CancelCopy.NOTE_LABEL.format(name), color = Fg, fontFamily = Manrope, fontWeight = FontWeight.Bold, fontSize = 14.sp,
            modifier = Modifier.semantics { heading() },
        )
        Spacer(Modifier.height(4.dp))
        val helper = AnnotatedString(CancelCopy.NOTE_HELPER.format(name))
        val helperStyle = TextStyle(fontFamily = Manrope, fontSize = 12.5.sp, lineHeight = (12.5 * 1.45).sp, color = Muted)
        Text(helper, Modifier.cssLineBox(helperStyle.lineHeight), style = helperStyle)
        Spacer(Modifier.height(8.dp))
        val shape = RoundedCornerShape(16.dp)
        val counter = CancelCopy.counter(ui.note.length)
        val focus = remember { FocusRequester() }
        Box(
            Modifier
                .fillMaxWidth()
                .background(Elevated, shape)
                .border(1.5.dp, Border, shape)
                // A tap anywhere in the box focuses the field, not only on the text line inside it. `pointerInput`, not
                // `clickable`: a clickable merges its children into one node, which would swallow the field's own semantics.
                .pointerInput(Unit) { detectTapGestures { focus.requestFocus() } }
                // Pad 12 14 inside the 1.5 border, which CSS counts in the box.
                .padding(horizontal = 15.5.dp, vertical = 13.5.dp),
        ) {
            if (ui.note.isEmpty()) {
                Text(
                    CancelCopy.NOTE_PLACEHOLDER.format(name), style = NoteTextStyle.copy(color = Muted),
                    modifier = Modifier.clearAndSetSemantics {},
                )
            }
            BasicTextField(
                value = ui.note,
                onValueChange = actions.onNote,
                readOnly = ui.cancelling,
                modifier = Modifier
                    .fillMaxWidth()
                    .focusRequester(focus)
                    .testTag(CANCEL_NOTE_FIELD_TAG)
                    // `stateDescription`, not `contentDescription`: a content description replaces the typed text for TalkBack.
                    // It carries the field's name too (the label above is a separate heading), as iOS's label does.
                    .semantics { stateDescription = "${CancelCopy.NOTE_LABEL.format(name)}, ${ui.note.length} of ${CancelCopy.NOTE_MAX} characters" },
                textStyle = NoteTextStyle,
                cursorBrush = SolidColor(Purple),
                minLines = 3,
                maxLines = 3,
                keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.Sentences),
            )
        }
        Spacer(Modifier.height(6.dp))
        val ink by animateColorAsState(
            // `--liq-fg-subtle` as the reference draws it (3.0:1; the swap to Muted is held back, see files-214.md).
            targetValue = if (counterWarns(ui.note)) DangerFg else FgSubtle,
            animationSpec = tween(if (motion.enabled) Motion.FAST else 0, easing = ShowUpEasing),
            label = "cancel-counter",
        )
        Text(
            counter,
            style = TextStyle(
                color = ink, fontFamily = Manrope, fontWeight = FontWeight.SemiBold, fontSize = 12.sp,
                fontFeatureSettings = "tnum", textAlign = TextAlign.End,
            ),
            modifier = Modifier.fillMaxWidth().testTag(CANCEL_COUNTER_TAG).clearAndSetSemantics {},
        )
    }
}

// ── the choices ─────────────────────────────────────────────────────────────────────────────────

/**
 * Padding `20 24 0`, gap 10: E's box (when the cancel failed) above the buttons, then `Keep my date` (sunset, h 54, the
 * violet glow), the red link and its warning. The buttons keep their order, size and label whatever the state.
 */
@Composable
private fun Choices(ui: CancelUi, name: String, actions: CancelActions) {
    Column(Modifier.fillMaxWidth().padding(start = 24.dp, top = 20.dp, end = 24.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
        // The box carries its own 14 below (`margin 0 0 14`) beside the column's 10, as the reference does.
        if (ui.failed) EndErrorBox(text = CancelCopy.CANCEL_FAILED)
        SheetPrimaryButton(
            CancelCopy.KEEP, actions.onKeep, Modifier.testTag(CANCEL_KEEP_TAG),
            waiting = ui.cancelling, minHeight = 54.dp, glow = ShadowViolet,
        )
        ConfirmLink(enabled = ui.canCancel && !ui.cancelling, dim = if (ui.cancelling) 0.6f else if (ui.canCancel) 1f else 0.45f, onClick = actions.onCancel)
        Box(Modifier.fillMaxWidth().padding(horizontal = 8.dp), contentAlignment = Alignment.Center) {
            CancelText(AnnotatedString(CancelCopy.WARNING.format(name)), WarningStyle, Modifier.testTag(CANCEL_WARNING_TAG))
        }
    }
}

/**
 * `Cancel my date`: the red text link, 14.5 / 600, underlined, 44 tall. Disabled below 20 trimmed characters (opacity
 * .45, no tap) and while a cancel runs; the node then says it is disabled, which a screen reader announces.
 */
@Composable
private fun ConfirmLink(enabled: Boolean, dim: Float, onClick: () -> Unit) {
    DrawnSmall(
        label = CancelCopy.CONFIRM,
        onClick = if (enabled) onClick else null,
        modifier = Modifier.fillMaxWidth().alpha(dim),
        touch = Modifier.testTag(CANCEL_CONFIRM_TAG),
    ) { press ->
        Box(press.fillMaxWidth().heightIn(min = ComponentSizes.minTapTarget), contentAlignment = Alignment.Center) {
            Text(
                CancelCopy.CONFIRM, color = CancelRed, fontFamily = Manrope, fontWeight = FontWeight.SemiBold, fontSize = 14.5.sp,
                textDecoration = TextDecoration.Underline, textAlign = TextAlign.Center,
            )
        }
    }
}
