/*
 * CallOffCancelSheet.kt
 * ShowUp · G and H, the one-step confirm before Cancel my date from the declined call-off card (SHOWUP-215)
 *
 * ONE ModalShell over the chat. The scrim, back and Keep my date all close it and mean "keep" (the host moves the card to I).
 * While the cancel runs both buttons are inert; H is the sheet's error box above the buttons.
 */
package com.showup.date.calloff

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import com.showup.date.end.EndErrorBox
import com.showup.date.pressableOrInert
import com.showup.designsystem.AmberBorder
import com.showup.designsystem.AmberFill
import com.showup.designsystem.AmberIcon
import com.showup.designsystem.AmberInk
import com.showup.designsystem.ComponentSizes
import com.showup.designsystem.Fg
import com.showup.date.cancel.CancelRed
import com.showup.designsystem.Manrope
import com.showup.designsystem.ModalShell
import com.showup.designsystem.Muted
import com.showup.designsystem.SheetPrimaryButton
import com.showup.designsystem.ShadowViolet
import com.showup.designsystem.cssLineBox
import com.showup.designsystem.prettyWrap
import com.showup.welcome.BrandIcon
import com.showup.welcome.Icon
import com.showup.welcome.WashHeadline

const val CALLOFF_SHEET_TAG = "calloff:sheet"
const val CALLOFF_SHEET_KEEP_TAG = "calloff:sheet-keep"
const val CALLOFF_SHEET_CONFIRM_TAG = "calloff:sheet-confirm"
const val CALLOFF_SHEET_ERROR_TAG = "calloff:sheet-error"

/** The reference's `#dc2626` link and warning red: not `--liq-danger`, as Date 07's sheet draws it. */
private val BodyStyle = TextStyle(fontFamily = Manrope, fontSize = 14.5.sp, lineHeight = (14.5 * 1.55).sp, color = Muted)
private val CountStyle = TextStyle(fontFamily = Manrope, fontWeight = FontWeight.SemiBold, fontSize = 13.sp, lineHeight = (13 * 1.5).sp, color = AmberInk)
private val WarnStyle = TextStyle(fontFamily = Manrope, fontWeight = FontWeight.Bold, fontSize = 12.sp, lineHeight = (12 * 1.4).sp, color = CancelRed, textAlign = TextAlign.Center)

/** Open while [open]; nothing otherwise. [cancelling] makes both buttons inert; [failed] draws H. */
@Composable
fun CallOffCancelSheetHost(
    open: Boolean,
    name: String,
    cancelling: Boolean,
    failed: Boolean,
    onKeep: () -> Unit,
    onConfirm: () -> Unit,
) {
    if (!open) return
    ModalShell(
        label = CallOffCopy.G_LABEL,
        // The scrim, back and a swipe all mean Keep my date.
        onDismiss = { if (!cancelling) onKeep() },
        contentPadding = PaddingValues(0.dp),
    ) { CallOffCancelSheet(name, cancelling, failed, onKeep, onConfirm) }
}

/** The content, padding `14 22 24`, gap 14. */
@Composable
fun CallOffCancelSheet(name: String, cancelling: Boolean, failed: Boolean, onKeep: () -> Unit, onConfirm: () -> Unit) {
    Column(
        Modifier.fillMaxWidth().testTag(CALLOFF_SHEET_TAG).padding(start = 22.dp, top = 14.dp, end = 22.dp, bottom = 24.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        WashHeadline(
            parts = listOf(CallOffCopy.G_TITLE_LEAD to false, CallOffCopy.G_TITLE_ITALIC to true),
            fontSize = 26.sp,
            lineHeight = (26 * 1.15).sp,
            letterSpacing = (-0.01).em,
            cssLineBox = true,
            modifier = Modifier.fillMaxWidth().padding(top = 4.dp).semantics { heading() },
        )
        val body = AnnotatedString(CallOffCopy.G_BODY.format(name))
        Text(body, Modifier.prettyWrap(body, BodyStyle).cssLineBox(BodyStyle.lineHeight), style = BodyStyle)
        val shape = RoundedCornerShape(14.dp)
        Row(
            Modifier
                .fillMaxWidth()
                .background(AmberFill, shape)
                .border(1.dp, AmberBorder.copy(alpha = 0.28f), shape)
                // Pad 14 16, plus the 1 px border, which CSS counts in the box.
                .padding(horizontal = 17.dp, vertical = 15.dp),
            horizontalArrangement = Arrangement.spacedBy(11.dp),
            verticalAlignment = Alignment.Top,
        ) {
            Box(Modifier.padding(top = 1.dp).clearAndSetSemantics {}) { Icon(BrandIcon.Calendar, 17.dp, tint = AmberIcon, strokeWidth = 2.3f) }
            val counts = AnnotatedString(CallOffCopy.G_COUNTS)
            Text(counts, Modifier.weight(1f).prettyWrap(counts, CountStyle).cssLineBox(CountStyle.lineHeight), style = CountStyle)
        }
        // H: the box carries its own 14 below, as the reference's does.
        if (failed) Box(Modifier.testTag(CALLOFF_SHEET_ERROR_TAG)) { EndErrorBox(text = CallOffCopy.H_FAILED) }
        SheetPrimaryButton(
            CallOffCopy.G_KEEP, { if (!cancelling) onKeep() }, Modifier.testTag(CALLOFF_SHEET_KEEP_TAG),
            minHeight = 54.dp, glow = ShadowViolet,
        )
        Box(
            Modifier
                .fillMaxWidth()
                .heightIn(min = ComponentSizes.minTapTarget)
                .testTag(CALLOFF_SHEET_CONFIRM_TAG)
                .alpha(if (cancelling) 0.6f else 1f)
                .pressableOrInert(Role.Button, if (cancelling) null else onConfirm),
            contentAlignment = Alignment.Center,
        ) {
            Text(
                CallOffCopy.G_CONFIRM, color = CancelRed, fontFamily = Manrope, fontWeight = FontWeight.SemiBold, fontSize = 14.5.sp,
                textDecoration = TextDecoration.Underline, textAlign = TextAlign.Center,
            )
        }
        Box(Modifier.fillMaxWidth().padding(horizontal = 8.dp), contentAlignment = Alignment.Center) {
            val warn = AnnotatedString(CallOffCopy.G_WARNING.format(name))
            Text(warn, Modifier.prettyWrap(warn, WarnStyle, centered = true).cssLineBox(WarnStyle.lineHeight), style = WarnStyle)
        }
    }
}
