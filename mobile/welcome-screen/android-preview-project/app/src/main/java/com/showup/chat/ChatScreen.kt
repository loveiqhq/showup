/*
 * ChatScreen.kt
 * ShowUp · the coordinate chat (SHOWUP-194): B, the start grid, and C to E, the thread with its dock;
 * F, the End the date sheet, over it. One screen, one screen id, from `screen-chat-reference.jsx`.
 *
 * ONE COLUMN, ONE FLEXIBLE ELEMENT. Header, then the thread (the only scroll), then the dock (the
 * field, then the chips), then the OS keyboard. The keyboard is the system's and its height is never
 * known here: the column is padded by the larger of the keyboard and the navigation bar, and the
 * thread absorbs the difference. No absolute positions.
 *
 * The screen takes [ChatUi] and returns pixels; every decision is the model's or [ChatRules]'.
 */
package com.showup.chat

import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.WindowInsetsSides
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.ime
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.only
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.union
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.layout.LayoutCoordinates
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Constraints
import com.showup.date.ActiveDate
import com.showup.change.ChangeKind
import com.showup.change.changeClock
import com.showup.date.calloff.CallOffCancelSheetHost
import com.showup.date.calloff.CallOffCard
import com.showup.date.calloff.CardMode
import com.showup.change.ChangeRetryLine
import com.showup.change.ChangeSuggestionCard
import com.showup.change.changeKindAvailable
import com.showup.change.visibleReasons
import com.showup.designsystem.ComponentSizes
import com.showup.designsystem.Border
import com.showup.designsystem.BorderSoft
import com.showup.designsystem.Cream
import com.showup.designsystem.DangerFg
import com.showup.designsystem.Elevated
import com.showup.designsystem.Fg
import com.showup.designsystem.FgSubtle
import com.showup.designsystem.Manrope
import com.showup.designsystem.Motion
import com.showup.designsystem.Muted
import com.showup.designsystem.OverflowTapTarget
import com.showup.designsystem.ShadowViolet
import com.showup.designsystem.blurBehindModalShell
import com.showup.designsystem.modalShellBlur
import com.showup.designsystem.cssLineBox
import com.showup.designsystem.pillShadows
import com.showup.designsystem.prettyWrap
import com.showup.designsystem.rememberMotion
import com.showup.designsystem.LoadFailed
import com.showup.search.SearchCopy
import com.showup.welcome.BrandIcon
import com.showup.welcome.Icon
import com.showup.welcome.WashHeadline
import java.time.ZoneId

/** The least the thread keeps under the dock: a short message and its time (pad 14, bubble 40, time 18). */
private val ThreadLeast = 72.dp

/** The field's text: 14.5 / 500 / 1.4, ink. */
private val FieldText = TextStyle(fontFamily = Manrope, fontWeight = FontWeight.Medium, fontSize = 14.5.sp, lineHeight = (14.5 * 1.4).sp, color = Fg)

@Composable
fun ChatScreen(
    ui: ChatUi,
    zone: ZoneId,
    onBack: () -> Unit,
    onPick: (ChatReason, ChipSurface) -> Unit,
    onEdit: (String) -> Unit,
    onAckGuide: () -> Unit,
    onSend: () -> Unit,
    onRetry: () -> Unit,
    onResend: (String) -> Unit = {},
    onAgree: (String) -> Unit = {},
    onCounter: (ChangeKind) -> Unit = {},
    /** Date 11's card and sheet (SHOWUP-215). */
    callOff: CallOffActions = CallOffActions(),
) {
    val date = ui.date
    // `ModalShell`'s backdrop blur, arriving with the sheet.
    val blur = modalShellBlur(ui.cancelSheet)
    Box(Modifier.fillMaxSize().background(Cream)) {
        if (date == null) return@Box
        Column(
            Modifier
                .fillMaxSize()
                .blurBehindModalShell(blur)
                // The larger of the keyboard and the navigation bar: with the keys up the dock sits on
                // them, with them down it clears the gesture bar. Never a height in code.
                .windowInsetsPadding(WindowInsets.ime.union(WindowInsets.navigationBars).only(WindowInsetsSides.Bottom)),
        ) {
            ChatHeader(date, ui.now, zone, onBack)
            when {
                // I: the thread's place, the header kept, no dock and so no keyboard. It stays while
                // Try again reloads, the button waiting.
                ui.failed != null -> Box(Modifier.weight(1f).fillMaxWidth().background(Elevated)) {
                    LoadFailed(ChatCopy.LOAD_FAILED, SearchCopy.TRY_AGAIN, onRetry, busy = ui.loading)
                }
                ui.loading -> Box(Modifier.weight(1f).fillMaxWidth().background(Elevated))
                ui.start -> StartGrid(Modifier.weight(1f), visibleReasons(date.change, ui.now), onPick)
                else -> BoxWithConstraints(Modifier.weight(1f).fillMaxWidth()) {
                    // The thread keeps [ThreadLeast] and the dock may take the rest -- unless the field
                    // alone needs more, when the thread gives way (see [Dock]). On a split screen or at
                    // the largest type the dock wanted more than the window, and the chips were squeezed
                    // to nothing (the SHOWUP-194 fit sweep). On a phone, even with the keys up and a draft
                    // of two lines, the dock is under it and nothing changes.
                    val dockMost = (maxHeight - ThreadLeast).coerceAtLeast(0.dp)
                    Column(Modifier.fillMaxSize()) {
                        Thread(ui, date, zone, Modifier.weight(1f), onAckGuide, onResend, onAgree, onCounter, callOff)
                        Dock(ui, date, dockMost, onPick, onEdit, onSend)
                    }
                }
            }
        }
        CallOffCancelSheetHost(
            open = ui.cancelSheet,
            name = date.match.name,
            cancelling = ui.cancelling,
            failed = ui.cancelFailed,
            onKeep = callOff.onKeepFromSheet,
            onConfirm = callOff.onConfirmCancel,
        )
    }
}

/** Date 11's taps, bound by the host to the model; a preview or a test passes none. */
data class CallOffActions(
    val onOffer: () -> Unit = {},
    /** `Keep the date` on the received card (D). */
    val onKeepRequest: () -> Unit = {},
    val onAgree: () -> Unit = {},
    /** `Keep the date` on the declined card (F): the requester moves on to I. */
    val onKeepAfterDecline: () -> Unit = {},
    val onCancelMyDate: () -> Unit = {},
    val onRetry: () -> Unit = {},
    val onKeepFromSheet: () -> Unit = {},
    val onConfirmCancel: () -> Unit = {},
)

// ── B · start ───────────────────────────────────────────────────────────────

/**
 * B: one scroll, white, pad 20 16 20 -- the guide (the headline Lora 700 25 with `reason` washed, then
 * two lines 14 / 1.5 muted, at most 290, 20 below), the five tiles in two columns, and the privacy line
 * 18 below. No field and no dock: a tile opens the thread with that chip.
 */
@Composable
private fun StartGrid(modifier: Modifier, reasons: List<ChatReason>, onPick: (ChatReason, ChipSurface) -> Unit) {
    val body = TextStyle(fontFamily = Manrope, fontSize = 14.sp, lineHeight = (14 * 1.5).sp, color = Muted, textAlign = TextAlign.Center)
    Column(
        modifier
            .fillMaxWidth()
            .background(Elevated)
            .verticalScroll(rememberScrollState())
            .padding(horizontal = 16.dp, vertical = 20.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        WashHeadline(
            parts = listOf(ChatCopy.START_HEADLINE_LEAD to false, ChatCopy.START_HEADLINE_ITALIC to true),
            fontSize = 25.sp,
            lineHeight = (25 * 1.14).sp,
            letterSpacing = (-0.02).em,
            balance = true,
            textAlign = TextAlign.Center,
        )
        Spacer(Modifier.height(8.dp))
        val text = AnnotatedString(ChatCopy.START_BODY_1 + "\n" + ChatCopy.START_BODY_2)
        Text(
            text,
            modifier = Modifier.widthIn(max = 290.dp).prettyWrap(text, body, centered = true).cssLineBox(body.lineHeight),
            style = body,
        )
        Spacer(Modifier.height(20.dp))
        ChipGrid(reasons, selected = null, compact = false, surface = ChipSurface.Entry, onPick = onPick)
        LockLine(ChatCopy.START_PRIVACY, Modifier.padding(top = 18.dp))
    }
}

// ── C to E · the thread ──────────────────────────────────────────────────────

/**
 * The thread, pad 14 14 8 (6 14 6 while the guide waits, so it has the room on a short phone), gap 12:
 * the messages oldest first, the avatar beside the last of each of the match's runs. While "I can't make
 * it today" is selected the guide (or its collapsed line) sits at the foot of the thread -- the
 * reference's `margin-top: auto`. Otherwise, once such a message is in, the End date card follows the
 * messages as the thread's last item, as the reference and the spec sheet's E place it.
 */
@Composable
private fun Thread(
    ui: ChatUi,
    date: ActiveDate,
    zone: ZoneId,
    modifier: Modifier,
    onAckGuide: () -> Unit,
    onResend: (String) -> Unit,
    onAgree: (String) -> Unit,
    onCounter: (ChangeKind) -> Unit,
    callOff: CallOffActions,
) {
    val scroll = rememberScrollState()
    // Messages, suggestion cards and system lines in one time order (a suggestion is not a message).
    val items = remember(ui.messages, ui.suggestions, zone) { buildThread(ui.messages, ui.suggestions, zone) }
    val guide = ui.selected == ChatReason.CantMakeIt
    val waiting = guide && ui.guide == Guide.Locked
    // Date 11: the card sits right after the "I can't make it today" message, and is scrolled into view whenever it changes.
    val mode = ui.callOffMode
    // After the REQUESTER's last one: yours for the offer and the wait, the other person's for the request they sent.
    val requesterIsYou = com.showup.date.calloff.CallOffRules.requesterIsYou(mode, date)
    val cardAfter = if (mode == null) -1 else items.indexOfLast {
        it is ThreadItem.Message && !it.message.failed && it.message.reason == ChatReason.CantMakeIt && it.message.fromYou == requesterIsYou
    }
    val footKey: Any? = when {
        guide -> ui.guide
        mode != null -> Triple(mode, ui.callOffFailed, ui.callOffSending)
        else -> null
    }
    val cardBox = remember { mutableStateOf<LayoutCoordinates?>(null) }
    val card: @Composable () -> Unit = {
        if (mode != null) {
            CallOffCard(
                mode = mode,
                name = date.match.name,
                meet = changeClock(date.meetAt, zone),
                modifier = Modifier.onGloballyPositioned { cardBox.value = it }.padding(vertical = 4.dp),
                sending = ui.callOffSending,
                failed = ui.callOffFailed,
                onRetry = callOff.onRetry,
                onOffer = callOff.onOffer,
                onKeepDate = if (mode == CardMode.Declined) callOff.onKeepAfterDecline else callOff.onKeepRequest,
                onAgree = callOff.onAgree,
                onCancelMyDate = callOff.onCancelMyDate,
            )
        }
    }
    ThreadScroll(
        state = scroll,
        contentPadding = if (waiting) PaddingValues(horizontal = 14.dp, vertical = 6.dp) else PaddingValues(start = 14.dp, end = 14.dp, top = 14.dp, bottom = 8.dp),
        messageCount = items.size,
        footKey = footKey,
        revealBox = if (mode != null && !guide) cardBox else null,
        modifier = modifier.fillMaxWidth().background(Elevated).testTag(CHAT_THREAD_TAG),
        foot = if (guide) {
            { CancelGuide(date.match.name, acked = ui.guide == Guide.Acked, onAck = onAckGuide) }
        } else {
            null
        },
    ) {
        items.forEachIndexed { i, item ->
            when (item) {
                is ThreadItem.Message -> {
                    val message = item.message
                    if (message.failed) {
                        UnsentMessage(message, date, zone, resending = message.clientId in ui.resending, onResend)
                    } else {
                        // The avatar ends a run of the match's messages; a card or a line after it ends the run too.
                        val next = (items.getOrNull(i + 1) as? ThreadItem.Message)?.message
                        val lastOfRun = !message.fromYou && (next == null || next.fromYou)
                        ChatBubble(message, date.match.name, date.match.photoUrl, showAvatar = lastOfRun, zone = zone)
                    }
                }
                is ThreadItem.Card -> ChangeSuggestionCard(
                    suggestion = item.suggestion,
                    name = date.match.name,
                    bindingTime = date.meetAt,
                    bindingPlace = date.place?.name.orEmpty(),
                    zone = zone,
                    agreeing = item.suggestion.id in ui.agreeing,
                    agreeFailed = item.suggestion.id in ui.agreeFailed,
                    onAgree = { onAgree(item.suggestion.id) },
                    // Suggest another only while a new suggestion can still be made (the tiles' and chips' one rule);
                    // the card stays answerable with I agree until its own deadline.
                    onCounter = if (changeKindAvailable(date.change, item.suggestion.kind, ui.now)) {
                        { onCounter(item.suggestion.kind) }
                    } else {
                        null
                    },
                )
                is ThreadItem.System -> SystemLine(item.text, if (item.agreed) BrandIcon.Check else BrandIcon.Clock, success = item.agreed)
            }
            if (i == cardAfter) card()
        }
        if (mode != null && cardAfter < 0) card()
    }
}

/**
 * J (9 Nov 2026): a message whose send failed -- the bubble at opacity .6 with no receipt, and 4 under
 * it, right-aligned, the line that resends it ([ChangeRetryLine], shared with Date 05's L). While the resend is on its
 * way the line does nothing.
 */
@Composable
private fun UnsentMessage(message: ChatMessage, date: ActiveDate, zone: ZoneId, resending: Boolean, onResend: (String) -> Unit) {
    Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.End, verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Box(Modifier.fillMaxWidth().graphicsLayer { alpha = 0.6f }) {
            ChatBubble(message, date.match.name, date.match.photoUrl, showAvatar = false, zone = zone)
        }
        ChangeRetryLine(
            ChatCopy.SEND_FAILED,
            onRetry = { if (!resending) message.clientId?.let(onResend) },
            tag = CHAT_RESEND_TAG,
            end = true,
        )
    }
}

// ── the dock ─────────────────────────────────────────────────────────────────

/**
 * The field (pad 11 14 9, gap 9) and the compact chips (pad 2 14 10, gap 6, no heading) on cream 96%
 * glass under a soft rule. A failed send stays in the thread (J), not here.
 * The field always shows whole; the chips have what is left of [most] under it, and
 * scroll there -- only on a split screen or at the largest type on a small phone; everywhere else the
 * dock is its content's height and nothing scrolls. Where the field alone is taller than [most] -- its
 * placeholder in three lines at 200 % with the keys up on a 360 x 640 phone -- the thread gives way, not
 * the field, which was cut by up to 54 px (the SHOWUP-194 keyboard sweep).
 */
@Composable
private fun Dock(
    ui: ChatUi,
    date: ActiveDate,
    most: Dp,
    onPick: (ChatReason, ChipSurface) -> Unit,
    onEdit: (String) -> Unit,
    onSend: () -> Unit,
) {
    val mostPx = with(LocalDensity.current) { most.roundToPx() }
    Layout(
        modifier = Modifier.fillMaxWidth().pinnedGlass().testTag(CHAT_DOCK_TAG),
        content = {
            Composer(ui, date.match.name, onEdit, onSend)
            DockChips(ui, onPick)
        },
    ) { (field, chips), constraints ->
        val loose = constraints.copy(minHeight = 0)
        val f = field.measure(loose.copy(maxHeight = Constraints.Infinity))
        val c = chips.measure(loose.copy(maxHeight = (mostPx - f.height).coerceAtLeast(0)))
        layout(constraints.maxWidth, f.height + c.height) {
            f.place(0, 0)
            c.place(0, f.height)
        }
    }
}

/** The chips, scrolling where the dock leaves them less than they need: a split screen, the largest type. */
@Composable
private fun DockChips(ui: ChatUi, onPick: (ChatReason, ChipSurface) -> Unit) {
    // The two change chips come and go with the payload and the clock (Date 05 R7), in place.
    val reasons = visibleReasons(ui.date?.change, ui.now)
    Column(Modifier.verticalScroll(rememberScrollState())) {
        ChipGrid(
            reasons,
            selected = ui.selected,
            compact = true,
            surface = ChipSurface.Dock,
            onPick = onPick,
            // Pad 2 14 10, plus the 1 the field's row gives up (its 9 is 8 here): the top row's chips answer
            // 3 above themselves, and the chips' scroll clips at its top -- 2 would have cut that to 2.
            modifier = Modifier.padding(start = 14.dp, end = 14.dp, top = 3.dp, bottom = 10.dp),
        )
    }
}

/**
 * The field and Send. The field: radius 20, pad 9 14, a 1.5 border in the ink while a chip is selected
 * (otherwise the border token), filled soft and disabled while the guide waits; it grows to 90 and then
 * scrolls. Send: 46 round, the sunset with the violet glow when there is text to send, the border token
 * when not -- both crossing over [Motion.TINT]. After `Got it` the field takes the focus.
 */
@Composable
private fun Composer(ui: ChatUi, name: String, onEdit: (String) -> Unit, onSend: () -> Unit) {
    val motion = rememberMotion()
    val tint = tween<Color>(if (motion.enabled) Motion.TINT else 0)
    val border by animateColorAsState(fieldBorder(ui), tint, label = "field-border")
    val fill by animateColorAsState(if (ui.locked) BorderSoft else Elevated, tint, label = "field-fill")
    val focus = remember { FocusRequester() }
    var lastGuide by remember { mutableStateOf(ui.guide) }
    LaunchedEffect(ui.guide) {
        if (lastGuide == Guide.Locked && ui.guide == Guide.Acked) focus.requestFocus()
        lastGuide = ui.guide
    }
    val placeholder = when {
        ui.locked -> ChatCopy.PLACEHOLDER_LOCKED
        ui.selected == ChatReason.CantMakeIt -> ChatCopy.PLACEHOLDER_SORRY.format(name)
        else -> ChatCopy.PLACEHOLDER
    }
    Row(
        // Pad 11 14 9, the 9 split: 8 here and 1 above the chips, inside their scroll (see [DockChips]).
        Modifier.fillMaxWidth().padding(start = 14.dp, end = 14.dp, top = 11.dp, bottom = 8.dp),
        verticalAlignment = Alignment.Bottom,
    ) {
        val shape = RoundedCornerShape(20.dp)
        BasicTextField(
            value = ui.draft,
            onValueChange = onEdit,
            enabled = !ui.locked,
            textStyle = FieldText,
            cursorBrush = SolidColor(Fg),
            modifier = Modifier
                .weight(1f)
                .testTag(CHAT_FIELD_TAG)
                .focusRequester(focus)
                .semantics { contentDescription = placeholder },
            decorationBox = { inner ->
                Box(
                    Modifier
                        // The 44 floor; the reference's field is 45.6 tall, so it is the field's own height.
                        .heightIn(min = ComponentSizes.minTapTarget)
                        .background(fill, shape)
                        .border(1.5.dp, border, shape)
                        // Pad 9 14, plus the 1.5 border CSS counts in the box, plus the 2 every browser
                        // pads a textarea with -- the reference never resets it, and the sheet shows it.
                        .padding(horizontal = 17.5.dp, vertical = 12.5.dp),
                    contentAlignment = Alignment.CenterStart,
                ) {
                    if (ui.draft.isEmpty()) {
                        // `pretty`: on a 360 phone the locked line split the button's name, `... tap Got` /
                        // `it` (the 8 Nov 2026 device sweep).
                        Text(placeholder, modifier = Modifier.prettyWrap(AnnotatedString(placeholder), FieldText), style = FieldText.copy(color = FgSubtle))
                    }
                    // The reference's textarea `max-height: 90`: past it the field scrolls.
                    Box(Modifier.heightIn(max = 90.dp)) { inner() }
                }
            },
        )
        Spacer(Modifier.width(9.dp))
        SendButton(ui.canSend, onSend)
    }
}

@Composable
private fun SendButton(enabled: Boolean, onSend: () -> Unit) {
    val motion = rememberMotion()
    val on by animateFloatAsState(
        targetValue = if (enabled) 1f else 0f,
        animationSpec = tween(if (motion.enabled) Motion.TINT else 0),
        label = "send-on",
    )
    OverflowTapTarget(
        touch = Modifier
            .testTag(CHAT_SEND_TAG)
            .clickable(enabled = enabled, role = Role.Button, onClick = onSend)
            .semantics { contentDescription = ChatCopy.SEND },
    ) {
        Box(
            Modifier
                .size(46.dp)
                .clearAndSetSemantics {}
                .background(Border, CircleShape),
            contentAlignment = Alignment.Center,
        ) {
            // The sunset and its glow fade in over the border-token disc, as CSS fades `background`.
            Box(Modifier.size(46.dp).graphicsLayer { alpha = on }.pillShadows(SunsetBrush, ShadowViolet))
            // `margin-left: -1, margin-top: 1`: the paper plane sits optically centred in the disc.
            Box(Modifier.offset(x = (-1).dp, y = 1.dp)) { Icon(BrandIcon.Send, 19.dp, tint = Color.White, strokeWidth = 2.1f) }
        }
    }
}
