/*
 * MatchAgainQuestion.kt
 * ShowUp · J and K's private Yes / No (SHOWUP-215), from `MatchAgainQuestion` in `screen-call-off-reference.jsx`
 *
 * A toggle until the person leaves the screen: each tap is reported, the host stores it. The selected pill is
 * the primary fill with a check.
 */
package com.showup.date.calloff

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.showup.date.MatchAnswer
import com.showup.date.pressable
import com.showup.designsystem.Border
import com.showup.designsystem.BorderSoft
import com.showup.designsystem.Elevated
import com.showup.designsystem.Fg
import com.showup.designsystem.Lora
import com.showup.designsystem.Manrope
import com.showup.designsystem.Muted
import com.showup.designsystem.Purple
import com.showup.designsystem.cssLineBox
import com.showup.designsystem.prettyWrap
import com.showup.welcome.BrandIcon
import com.showup.welcome.Icon

const val MATCH_AGAIN_TAG = "matchAgain:card"
const val MATCH_AGAIN_YES_TAG = "matchAgain:yes"
const val MATCH_AGAIN_NO_TAG = "matchAgain:no"

private val Question = TextStyle(fontFamily = Lora, fontWeight = FontWeight.Bold, fontSize = 18.sp, lineHeight = (18 * 1.3).sp, color = Fg)
private val Footnote = TextStyle(fontFamily = Manrope, fontSize = 12.5.sp, lineHeight = (12.5 * 1.45).sp, color = Muted)

@Composable
fun MatchAgainQuestion(name: String, answer: MatchAnswer?, onAnswer: (MatchAnswer) -> Unit, modifier: Modifier = Modifier) {
    val shape = RoundedCornerShape(16.dp)
    Column(
        modifier
            .testTag(MATCH_AGAIN_TAG)
            .fillMaxWidth()
            .background(Elevated, shape)
            .border(1.dp, BorderSoft, shape)
            // Pad 16, plus the 1 px border, which CSS counts in the box.
            .padding(17.dp),
    ) {
        val q = AnnotatedString(CallOffCopy.MATCH_QUESTION.format(name))
        Text(q, Modifier.prettyWrap(q, Question).cssLineBox(Question.lineHeight), style = Question)
        Spacer(Modifier.height(12.dp))
        Row(Modifier.fillMaxWidth().selectableGroup(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Option(CallOffCopy.YES, answer == MatchAnswer.Yes, { onAnswer(MatchAnswer.Yes) }, Modifier.weight(1f).testTag(MATCH_AGAIN_YES_TAG))
            Option(CallOffCopy.NO, answer == MatchAnswer.No, { onAnswer(MatchAnswer.No) }, Modifier.weight(1f).testTag(MATCH_AGAIN_NO_TAG))
        }
        Spacer(Modifier.height(10.dp))
        val foot = AnnotatedString(CallOffCopy.MATCH_FOOTNOTE.format(name))
        Text(foot, Modifier.prettyWrap(foot, Footnote).cssLineBox(Footnote.lineHeight), style = Footnote)
    }
}

@Composable
private fun Option(label: String, on: Boolean, onClick: () -> Unit, modifier: Modifier) {
    val pill = RoundedCornerShape(50)
    Row(
        modifier
            .heightIn(min = 46.dp)
            .semantics { selected = on }
            .pressable(Role.RadioButton, onClick = onClick)
            .background(if (on) Purple else Elevated, pill)
            .border(1.5.dp, if (on) Purple else Border, pill)
            .padding(horizontal = 12.dp),
        horizontalArrangement = Arrangement.Center,
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (on) {
            Icon(BrandIcon.Check, 16.dp, tint = Elevated, strokeWidth = 2.6f)
            Box(Modifier.width(6.dp))
        }
        Text(label, color = if (on) Elevated else Fg, fontFamily = Manrope, fontWeight = FontWeight.Bold, fontSize = 15.sp)
    }
}
