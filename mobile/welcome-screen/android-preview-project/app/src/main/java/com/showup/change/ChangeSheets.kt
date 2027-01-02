/*
 * ChangeSheets.kt
 * ShowUp · the time picker, Date 05 A and K (SHOWUP-196, 221), from `screen-change-update-reference.jsx`
 *
 * One shell, [ChangeFullSheet]: a full screen with one scrolling list and a footer pinned to the bottom of
 * the column -- the binding note (or K's error) over the two buttons. The footer is always above the fold;
 * the list's bottom padding lets the last row scroll clear of it.
 *
 * The screens take values and lambdas: [ChangePickerUi] in, taps out. They never receive a navigator, so
 * every frame renders in every state at every size with no device.
 */
package com.showup.change

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.Column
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
import androidx.compose.foundation.layout.only
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.union
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.ScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.text
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import com.showup.date.pressable
import com.showup.designsystem.AmberFill
import com.showup.designsystem.AmberIcon
import com.showup.designsystem.AmberInk
import com.showup.designsystem.Border
import com.showup.designsystem.BorderSoft
import com.showup.designsystem.Cream
import com.showup.designsystem.CssShadow
import com.showup.designsystem.Elevated
import com.showup.designsystem.Fg
import com.showup.designsystem.Lora
import com.showup.designsystem.Manrope
import com.showup.designsystem.Muted
import com.showup.designsystem.Purple
import com.showup.designsystem.SheetErrorBox
import com.showup.designsystem.SheetPrimaryButton
import com.showup.designsystem.SheetSecondaryButton
import com.showup.designsystem.cssLineBox
import com.showup.designsystem.prettyWrap
import com.showup.designsystem.roundedShadows
import com.showup.welcome.BrandIcon
import com.showup.welcome.Icon
import java.time.Instant
import java.time.ZoneId

const val CHANGE_PRIMARY_TAG = "change-primary"
const val CHANGE_CANCEL_TAG = "change-cancel"
const val CHANGE_FOOTER_TAG = "change-footer"

fun slotTag(slot: Instant) = "change-slot-${slot.epochSecond}"

/**
 * The values the picker reads from the date, already the date's own: the match's first name, the BINDING
 * time (a pending suggestion moves nothing), the server's later slots and the phone's zone.
 */
data class ChangeSheetContext(
    val name: String,
    val bindingTime: Instant,
    val slots: List<Instant>,
    val zone: ZoneId,
) {
    val time: String get() = changeClock(bindingTime, zone)
    val deadline: String get() = changeClock(changeDeadline(bindingTime), zone)
}

// ── the shell ───────────────────────────────────────────────────────────────────────────────────

/** The list's bottom padding in the reference; the footer's measured height replaces it where that is more. */
private val ListBottomReserve = 280.dp

/** `0 -10px 28px rgba(29,17,41,.08)`, cast up. */
private val FooterLift = listOf(CssShadow(Fg.copy(alpha = 0.08f), offsetY = (-10).dp, blur = 28.dp))

/**
 * The full-screen shell: the list scrolls (pad 0 20 280), the footer sits at the bottom of the column (pad
 * 14 20 30, gap 10, the soft rule above, [FooterLift]). The footer's fill is the reference's 94% cream, drawn
 * as the opaque cream it composites to over the cream page and WITHOUT backdrop blur: the 193 rule for pinned
 * bars -- a translucent bar over white rows would show their text through it. It is aligned to the bottom of
 * the box, never placed by a Y.
 *
 * The top is the status-bar inset plus the reference's fixed 62 spacer, above the scrolling list: the kit's
 * phone frame draws its 54 status bar first and lays the sheet out BELOW it, so the 62 is space under the
 * status bar, not a mock of it (the spec sheet's frame A shows the gap). The ticket anchors it to the inset.
 */
/** The reference's `ChangeFullSheet` top spacer (`height: 62`), under the status bar. Local: the picker's own
 * geometry, not a spacing step. */
private val SHEET_TOP_SPACER = 62.dp

@Composable
fun ChangeFullSheet(
    footer: @Composable () -> Unit,
    // Hoisted only so the fit sweep can scroll the list to its end and measure the last row against the footer.
    scroll: ScrollState = rememberScrollState(),
    content: @Composable () -> Unit,
) {
    var footerPx by remember { mutableIntStateOf(0) }
    val footerDp = with(LocalDensity.current) { footerPx.toDp() }
    Box(Modifier.fillMaxSize().background(Cream)) {
        Column(Modifier.fillMaxSize().statusBarsPadding().padding(top = SHEET_TOP_SPACER)) {
            Column(
                Modifier
                    .weight(1f)
                    .fillMaxWidth()
                    .verticalScroll(scroll)
                    // The footer is over the list: its last row must be able to scroll clear of the footer, at
                    // 280 as drawn and at the footer's own height plus the row gap when that is taller (the
                    // largest type, a gesture bar).
                    .padding(start = 20.dp, end = 20.dp, bottom = maxOf(ListBottomReserve, footerDp + 16.dp)),
            ) { content() }
        }
        Footer(Modifier.align(Alignment.BottomCenter).onSizeChanged { footerPx = it.height }, footer)
    }
}

@Composable
private fun BoxScope.Footer(modifier: Modifier, content: @Composable () -> Unit) {
    val bottomInset = with(LocalDensity.current) {
        WindowInsets.ime.union(WindowInsets.navigationBars).only(WindowInsetsSides.Bottom).getBottom(this).toDp()
    }
    Column(
        modifier
            .fillMaxWidth()
            .testTag(CHANGE_FOOTER_TAG)
            .roundedShadows(SolidColor(Cream), 0.dp, FooterLift)
            .background(Cream)
            .drawBehind { drawRect(BorderSoft, size = Size(size.width, 1.dp.toPx())) }
            // Pad 14 20 30 plus the 1 px rule CSS counts in the box. The 30 is the mock home indicator: where the
            // real bottom inset (the gesture bar, or the keyboard) is larger it replaces the 30 rather than adding
            // to it, so a button-navigation phone keeps the drawn 30.
            .padding(start = 20.dp, end = 20.dp, top = 15.dp, bottom = maxOf(30.dp, bottomInset)),
        verticalArrangement = Arrangement.spacedBy(10.dp),
        content = { content() },
    )
}

// ── the head ────────────────────────────────────────────────────────────────────────────────────

private val HeadTitle = TextStyle(
    fontFamily = Lora, fontWeight = FontWeight.Bold, fontSize = 24.sp, lineHeight = (24 * 1.15).sp,
    letterSpacing = (-0.01).em, color = Fg, textAlign = TextAlign.Center,
)
private val SubText = TextStyle(fontFamily = Manrope, fontSize = 13.5.sp, lineHeight = (13.5 * 1.45).sp, color = Muted)

/** The violet-tinted info box: three short lines, the value of the first in the ink, the third 6 below. */
@Composable
private fun ChangeSheetHead(title: String, current: AnnotatedString, line2: String, line3: String) {
    val shape = RoundedCornerShape(14.dp)
    Column(Modifier.fillMaxWidth().padding(bottom = 16.dp), horizontalAlignment = Alignment.CenterHorizontally) {
        // Margin 4 0 6.
        Text(
            title,
            modifier = Modifier.padding(top = 4.dp, bottom = 6.dp).semantics { heading() }.cssLineBox(HeadTitle.lineHeight),
            style = HeadTitle,
        )
        Column(
            Modifier
                .fillMaxWidth()
                .background(Purple.copy(alpha = 0.07f), shape)
                .border(1.dp, Purple.copy(alpha = 0.14f), shape)
                // Pad 12 14 plus the 1 px border, which CSS counts in the box.
                .padding(horizontal = 15.dp, vertical = 13.dp),
        ) {
            SubLine(current)
            SubLine(AnnotatedString(line2))
            Spacer(Modifier.height(6.dp))
            SubLine(AnnotatedString(line3))
        }
    }
}

@Composable
private fun SubLine(text: AnnotatedString) {
    Text(text, modifier = Modifier.fillMaxWidth().prettyWrap(text, SubText).cssLineBox(SubText.lineHeight), style = SubText)
}

private fun currentValue(label: String, value: String) = buildAnnotatedString {
    append(label)
    withStyle(SpanStyle(fontWeight = FontWeight.Bold, color = Fg)) { append(value) }
}

// ── the binding note and the error ──────────────────────────────────────────────────────────────

/**
 * The binding rule (A, B, C, D): the amber box 12 14 (compact 9 11), radius 14, `alert-circle` 17 (15), its
 * one sentence bold. Strings in, so the card, the purple card and the picker each pass the values they hold.
 *
 * The amber is the kit's warning tone for this one note (`rgba(245,158,11,.09)`, `#78350f`), which no colour
 * token holds -- it is Date 05's alone, so it stays here.
 */
@Composable
fun BindingNote(
    name: String,
    time: String,
    deadline: String,
    modifier: Modifier = Modifier,
    compact: Boolean = false,
) {
    val shape = RoundedCornerShape(14.dp)
    val size = if (compact) 12.sp else 13.sp
    val style = TextStyle(fontFamily = Manrope, fontSize = size, lineHeight = size * 1.45f, fontWeight = FontWeight.Bold, color = AmberInk)
    val text = AnnotatedString(ChangeCopy.BINDING.format(time, name, deadline))
    Row(
        modifier
            .fillMaxWidth()
            .background(AmberFill, shape)
            // No frame, like every other amber box (Esma, 23 Dec 2026; the reference draws a 1 px one). The padding
            // keeps the reference's 12 14 (compact 9 11) plus that 1 px, so the text does not move.
            .padding(horizontal = if (compact) 12.dp else 15.dp, vertical = if (compact) 10.dp else 13.dp),
        horizontalArrangement = Arrangement.spacedBy(10.dp),
        verticalAlignment = Alignment.Top,
    ) {
        Box(Modifier.padding(top = 1.dp)) { Icon(BrandIcon.AlertCircle, if (compact) 15.dp else 17.dp, tint = AmberIcon, strokeWidth = 2.2f) }
        Text(text, modifier = Modifier.weight(1f).prettyWrap(text, style).cssLineBox(style.lineHeight), style = style)
    }
}

/** K's box, the Date 02 / 194 `SheetErrorBox` look with the ticket's string: it replaces the binding note. */
@Composable
fun ChangeError(message: String, modifier: Modifier = Modifier) {
    SheetErrorBox(message, modifier)
}

// ── A · the time picker ─────────────────────────────────────────────────────────────────────────

/**
 * A, and K when [ChangePickerUi.sendFailed]: the head, then a 4-column grid of the server's slots (gap 6,
 * h 44, radius 12). The primary reads `Pick a time` (disabled) until one is selected, then `Suggest {slot}`.
 */
@Composable
fun ChangePickerScreen(
    ctx: ChangeSheetContext,
    ui: ChangePickerUi,
    onSelect: (Instant) -> Unit,
    onSuggest: () -> Unit,
    onCancel: () -> Unit,
    scroll: ScrollState = rememberScrollState(),
) {
    val latest = latestSlot(ctx.slots)?.let { changeClock(it, ctx.zone) }.orEmpty()
    ChangeFullSheet(
        footer = {
            ChangeFooter(
                ctx, ui,
                primary = ui.slot?.let { ChangeCopy.SUGGEST.format(changeClock(it, ctx.zone)) } ?: ChangeCopy.PICK_TIME,
                onSuggest = onSuggest, onCancel = onCancel,
            )
        },
        scroll = scroll,
    ) {
        ChangeSheetHead(
            title = ChangeCopy.TIME_TITLE,
            current = currentValue(ChangeCopy.TIME_CURRENT, ctx.time),
            line2 = ChangeCopy.TIME_CHOOSE.format(ctx.name, latest),
            line3 = ChangeCopy.AGREE_BY.format(ctx.name, ctx.deadline, ctx.time),
        )
        SlotGrid(ctx, ui.slot, enabled = !ui.sending, onSelect)
    }
}

/** The pinned footer: K's error or the binding note, then the primary and Cancel. */
@Composable
private fun ChangeFooter(ctx: ChangeSheetContext, ui: ChangePickerUi, primary: String, onSuggest: () -> Unit, onCancel: () -> Unit) {
    // The note (or K's error) scrolls inside a quarter of the screen: at the largest type on a short window it alone
    // is taller than the screen, and a footer pushed off it takes both buttons with it. The buttons stay pinned.
    val cap = (LocalConfiguration.current.screenHeightDp * 0.25f).dp
    Column(Modifier.heightIn(max = cap).verticalScroll(rememberScrollState())) {
        if (ui.sendFailed) {
            ChangeError(ChangeCopy.SEND_FAILED)
        } else {
            BindingNote(ctx.name, ctx.time, ctx.deadline)
        }
    }
    SheetPrimaryButton(
        label = primary,
        onClick = onSuggest,
        modifier = Modifier.testTag(CHANGE_PRIMARY_TAG),
        enabled = ui.hasSelection,
        waiting = ui.sending,
    )
    SheetSecondaryButton(ChangeCopy.CANCEL, onCancel, Modifier.testTag(CHANGE_CANCEL_TAG), inert = ui.sending)
}

/** The columns the slot grid starts from, as drawn; it takes fewer when the widest label does not fit a cell. */
private const val SLOT_COLUMNS = 4
private val SlotCellGap = 6.dp

/** A cell's side padding: keeps the label off the rounded ends once the cells are as narrow as their text. */
private val SlotCellPadding = 6.dp

private val SlotText = TextStyle(fontFamily = Manrope, fontWeight = FontWeight.Bold, fontSize = 15.sp, fontFeatureSettings = "tnum")

@Composable
private fun SlotGrid(ctx: ChangeSheetContext, selected: Instant?, enabled: Boolean, onSelect: (Instant) -> Unit) {
    val measurer = rememberTextMeasurer()
    val density = LocalDensity.current
    BoxWithConstraints(Modifier.fillMaxWidth().padding(bottom = 16.dp)) {
        // The largest of 4, 3, 2 columns at which the widest label (measured, at this type size) stays on one line.
        val widest = with(density) {
            ctx.slots.maxOfOrNull { measurer.measure(changeClock(it, ctx.zone), SlotText).size.width }?.toDp() ?: 0.dp
        }
        val columns = (SLOT_COLUMNS downTo 2).firstOrNull { n ->
            (maxWidth - SlotCellGap * (n - 1)) / n >= widest + SlotCellPadding * 2
        } ?: 2
        Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(SlotCellGap)) {
        ctx.slots.chunked(columns).forEach { row ->
            Row(Modifier.fillMaxWidth().height(IntrinsicSize.Min), horizontalArrangement = Arrangement.spacedBy(SlotCellGap)) {
                row.forEach { slot ->
                    val on = slot == selected
                    val shape = RoundedCornerShape(12.dp)
                    Box(
                        Modifier
                            .weight(1f)
                            .fillMaxHeight()
                            .heightIn(min = 44.dp)
                            .testTag(slotTag(slot))
                            .semantics { this.selected = on }
                            .then(if (enabled) Modifier.pressable(Role.RadioButton) { onSelect(slot) } else Modifier)
                            .background(if (on) Purple else Elevated, shape)
                            .then(if (on) Modifier else Modifier.border(1.dp, Border, shape))
                            .padding(horizontal = SlotCellPadding),
                        contentAlignment = Alignment.Center,
                    ) {
                        Text(changeClock(slot, ctx.zone), style = SlotText, color = if (on) Elevated else Fg, maxLines = 1)
                    }
                }
                // A short last row keeps its columns: the grid is equal tracks, not a stretched row.
                repeat(columns - row.size) { Spacer(Modifier.weight(1f)) }
            }
        }
        }
    }
}
