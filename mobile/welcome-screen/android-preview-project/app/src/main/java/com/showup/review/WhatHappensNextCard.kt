/*
 * WhatHappensNextCard.kt
 * ShowUp · what the answers mean for the person, directly above Send review (SHOWUP-203)
 *
 * `WhatHappensNext` in `screen-rating-reference.jsx`. Static: no tap, no tracking, NO ANIMATION when its lines change (the
 * ticket says so), so nothing here animates. The lines come from [lines] and the closing line is always last and bold.
 */
package com.showup.review

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.showup.designsystem.Card
import com.showup.designsystem.Fg
import com.showup.designsystem.Purple
import com.showup.designsystem.Raised
import com.showup.designsystem.cssLineBox
import com.showup.designsystem.prettyWrap
import com.showup.welcome.BrandIcon
import com.showup.welcome.Icon

private val LabelStyle = manrope(12f, FontWeight.Bold, Purple, letterSpacing = 0.08f)
private val LineStyle = manrope(14f, FontWeight.Normal, Fg, lineHeight = 1.5f)
private val ClosingStyle = manrope(14f, FontWeight.Bold, Fg, lineHeight = 1.5f)

@Composable
fun WhatHappensNextCard(case: WhatHappensCase, name: String, modifier: Modifier = Modifier) {
    Card(modifier, fill = SolidColor(Raised), contentPadding = PaddingValues(14.dp + 1.dp)) {
        Row(
            Modifier.padding(bottom = 8.dp), // marginBottom: 8
            horizontalArrangement = Arrangement.spacedBy(8.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Icon(BrandIcon.ShieldCheck, 16.dp, tint = Purple, strokeWidth = 2.2f)
            Text(ReviewCopy.WHAT_NEXT_LABEL.uppercase(), style = LabelStyle)
        }
        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
            lines(case, name).forEach { Line(it, LineStyle) }
            Line(ReviewCopy.WHAT_NEXT_CLOSING, ClosingStyle)
        }
    }
}

@Composable
private fun Line(text: String, style: TextStyle) {
    val t = AnnotatedString(text)
    Text(t, modifier = Modifier.prettyWrap(t, style).cssLineBox(style.lineHeight), style = style)
}
