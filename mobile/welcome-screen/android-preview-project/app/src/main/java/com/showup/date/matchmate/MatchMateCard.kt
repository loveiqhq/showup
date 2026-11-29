/*
 * MatchMateCard.kt
 * ShowUp · Date 10, Match Mate's ice-breaker card: one question and Next card (SHOWUP-201, R4)
 *
 * `design_handoff_showup/date/screen-match-mate-reference.jsx` wins on every number. Mounted in the Date
 * screen's Match Mate slot, after How the date works and before Cancel. The caller draws NOTHING when there
 * is no question, so the card never appears empty.
 *
 * NO MOTION BUT THE BUTTON'S PRESS. Esma, 29 Nov: "Exactly the reference". The question swaps instantly and
 * the panel's height steps with it; nothing animates here, so nothing here is allowed to.
 */
package com.showup.date.matchmate

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.showup.date.Eyebrow
import com.showup.designsystem.BlushWash
import com.showup.designsystem.Card
import com.showup.designsystem.ComponentSizes
import com.showup.designsystem.Fg
import com.showup.designsystem.Lora
import com.showup.designsystem.Orange
import com.showup.designsystem.PrimaryButton
import com.showup.designsystem.PrimaryButtonVariant
import com.showup.designsystem.cssLineBox
import com.showup.designsystem.prettyWrap
import com.showup.welcome.BrandIcon
import com.showup.welcome.Icon

/** The parts the pixel probe measures one by one (Task 4). */
const val MATCH_MATE_CARD_TAG = "match-mate:card"
const val MATCH_MATE_EYEBROW_TAG = "match-mate:eyebrow"
const val MATCH_MATE_TITLE_TAG = "match-mate:title"
const val MATCH_MATE_PANEL_TAG = "match-mate:panel"
const val MATCH_MATE_QUESTION_TAG = "match-mate:question"
const val MATCH_MATE_BUTTON_TAG = "match-mate:button"
const val MATCH_MATE_ARROW_TAG = "match-mate:arrow"

private val QuestionStyle = TextStyle(
    fontFamily = Lora, fontStyle = FontStyle.Italic, fontWeight = FontWeight.Medium,
    fontSize = 22.sp, lineHeight = (22 * 1.3).sp, color = Fg,
)

/** [question] exactly as stored: no quotes, no line limit. */
@Composable
fun MatchMateCard(question: String, onNext: () -> Unit, modifier: Modifier = Modifier) {
    // The caller's tag goes on a wrapper with the card's own bounds, so the card keeps its own tag too.
    Box(modifier) {
        // 16 inside the 1 px border, as DateWorksCard.
        Card(Modifier.testTag(MATCH_MATE_CARD_TAG), contentPadding = PaddingValues(17.dp)) {
            Eyebrow("Match Mate", modifier = Modifier.testTag(MATCH_MATE_EYEBROW_TAG), color = Orange, weight = FontWeight.ExtraBold)
            Text(
                "Ice breakers",
                modifier = Modifier.padding(top = 2.dp).testTag(MATCH_MATE_TITLE_TAG).semantics { heading() },
                style = TextStyle(fontFamily = Lora, fontWeight = FontWeight.Bold, fontSize = 18.sp, color = Fg),
            )
            Column(
                Modifier
                    .padding(top = 12.dp)
                    .fillMaxWidth()
                    .testTag(MATCH_MATE_PANEL_TAG)
                    // No clip: the reference's panel has no overflow hidden, and Next card's glow (0 8 20) reaches
                    // past the 18 of padding onto the white card. The shape is on the background alone.
                    .background(BlushWash, RoundedCornerShape(16.dp))
                    .padding(18.dp),
            ) {
                Text(
                    question,
                    modifier = Modifier
                        .fillMaxWidth()
                        .heightIn(min = 86.dp)
                        .testTag(MATCH_MATE_QUESTION_TAG)
                        .prettyWrap(AnnotatedString(question), QuestionStyle)
                        .cssLineBox(QuestionStyle.lineHeight),
                    style = QuestionStyle,
                )
                PrimaryButton(
                    "Next card", onNext,
                    Modifier.padding(top = 16.dp).testTag(MATCH_MATE_BUTTON_TAG),
                    variant = PrimaryButtonVariant.Sunset,
                    height = ComponentSizes.controlHeightMedium,
                    labelSize = 15.sp,
                    horizontalPadding = 22.dp,
                    fillWidth = false,
                    cssGradient = true,
                    // A Box around the icon only so the probe can measure it: the Canvas has no semantics of its own.
                    trailing = { Box(Modifier.testTag(MATCH_MATE_ARROW_TAG)) { Icon(BrandIcon.ArrowRight, 14.dp, tint = Color.White, strokeWidth = 2.4f) } },
                )
            }
        }
    }
}
