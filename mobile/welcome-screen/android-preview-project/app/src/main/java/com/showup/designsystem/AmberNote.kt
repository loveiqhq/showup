/*
 * AmberNote.kt
 * ShowUp · the kit's amber pending note, built once (SHOWUP-212, R1/R2)
 *
 * The deadline row the Date screen and the change flow draw in three places: the request card's `Answer by` box,
 * the call-off panel's `No answer by` line and a live change's `Waiting for {name}` tag. Pad 9 11, radius 12,
 * gap 9, clock 15 / 2.4, title 13.5 / 700, body 12.5 / 500.
 */
package com.showup.designsystem

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.showup.welcome.BrandIcon
import com.showup.welcome.Icon

/** The kit's pending amber: `#F59E0B` at .09 for the box, and the three browns the text and clock are set in. */
val AmberBase = Color(0xFFF59E0B)   // the tile and the fill are this at their own alphas
val AmberFill = AmberBase.copy(alpha = 0.09f)
val AmberBorder = Color(0xFFD97706) // the call-off panel's hairline, at .32
val AmberInk = Color(0xFF78350F)    // the title, and the bold run inside the body
val AmberBody = Color(0xFF92400E)   // the body
val AmberIcon = Color(0xFFB45309)   // the clock

/**
 * The amber box. [body] carries its own bold runs (set them in [AmberInk]); [title], when given, sits above it.
 * The clock is decorative, so a screen reader hears the words only.
 */
@Composable
fun AmberNote(body: AnnotatedString, modifier: Modifier = Modifier, title: String? = null) {
    val bodyStyle = TextStyle(fontFamily = Manrope, fontWeight = FontWeight.Medium, fontSize = 12.5.sp, lineHeight = (12.5 * 1.4).sp, color = AmberBody)
    Row(
        // One stop for TalkBack, title and body together, as iOS combines them.
        modifier.fillMaxWidth().semantics(mergeDescendants = true) {}.background(AmberFill, RoundedCornerShape(12.dp)).padding(horizontal = 11.dp, vertical = 9.dp),
        horizontalArrangement = Arrangement.spacedBy(9.dp),
        verticalAlignment = Alignment.Top,
    ) {
        Box(Modifier.padding(top = 1.dp).clearAndSetSemantics {}) { Icon(BrandIcon.Clock, 15.dp, tint = AmberIcon, strokeWidth = 2.4f) }
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            if (title != null) {
                Text(title, style = TextStyle(fontFamily = Manrope, fontWeight = FontWeight.Bold, fontSize = 13.5.sp, color = AmberInk))
            }
            Text(body, modifier = Modifier.prettyWrap(body, bodyStyle).cssLineBox(bodyStyle.lineHeight), style = bodyStyle)
        }
    }
}
