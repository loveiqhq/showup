/*
 * CancelOutcomeScreens.kt
 * ShowUp · F, G and H: what each person sees once a date is cancelled (SHOWUP-214)
 *
 * Both are [ProofOutcome] with Date 07's copy. F is the canceller after the server confirmed: blush, no review, the
 * record takes 1 not confirmed. G and H are the person cancelled on, lilac, with the canceller's own message in a quote
 * card when one is stored; H (their I'm here stands) swaps one body line and one row. `Find your next date` opens Search
 * for both, and fires nothing: Search's own `screen_viewed` measures it.
 */
package com.showup.date.cancel

import androidx.compose.foundation.ScrollState
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import com.showup.date.proof.ProofOutcome
import com.showup.date.proof.ProofRows
import com.showup.date.proof.ProofTone
import com.showup.designsystem.BorderSoft
import com.showup.designsystem.Elevated
import com.showup.designsystem.Fg
import com.showup.designsystem.FgSubtle
import com.showup.designsystem.Manrope
import com.showup.designsystem.cssLineBox
import com.showup.designsystem.prettyWrap

const val CANCEL_QUOTE_TAG = "cancelled:quote"
const val CANCEL_QUOTE_LABEL_TAG = "cancelled:quote-label"
const val CANCEL_QUOTE_TEXT_TAG = "cancelled:quote-text"

private val QuoteLabel = TextStyle(
    fontFamily = Manrope, fontWeight = FontWeight.ExtraBold, fontSize = 11.sp, letterSpacing = 0.06.em, color = FgSubtle,
)
private val QuoteText = TextStyle(fontFamily = Manrope, fontSize = 14.5.sp, lineHeight = (14.5 * 1.5).sp, color = Fg)

/** F: `Date cancelled`, shown to the canceller once the server confirmed (and again, once, if the answer never arrived). */
@Composable
fun CancelledByYouScreen(
    name: String,
    photoUrl: String?,
    onFindNext: () -> Unit,
    modifier: Modifier = Modifier,
    scroll: ScrollState = rememberScrollState(),
) = ProofOutcome(
    name = name,
    photoUrl = photoUrl,
    tone = ProofTone.Blush,
    title = listOf(CancelCopy.F_TITLE_LEAD to false, CancelCopy.F_TITLE_ITALIC to true),
    body = AnnotatedString(CancelCopy.F_BODY.format(name, name)),
    rows = listOf(ProofRows.notConfirmed, ProofRows.neverAgain(name), ProofRows.searchOpen),
    cta = CancelCopy.FIND_NEXT,
    onCta = onFindNext,
    modifier = modifier,
    scroll = scroll,
)

/**
 * G, or H when [youWereHere]: `{name} had to cancel`. The quote card shows only with a stored [message]: a legacy cancel,
 * or a canceller whose account is gone, has none, and the card is then not drawn at all.
 */
@Composable
fun PartnerCancelledScreen(
    name: String,
    photoUrl: String?,
    message: String?,
    youWereHere: Boolean,
    onFindNext: () -> Unit,
    modifier: Modifier = Modifier,
    scroll: ScrollState = rememberScrollState(),
) = ProofOutcome(
    name = name,
    photoUrl = photoUrl,
    tone = ProofTone.Lilac,
    title = listOf(CancelCopy.GH_TITLE_LEAD.format(name) to false, CancelCopy.GH_TITLE_ITALIC to true),
    body = AnnotatedString(if (youWereHere) CancelCopy.H_BODY else CancelCopy.G_BODY),
    top = message?.takeIf { it.isNotBlank() }?.let { text -> { QuoteCard(name, text) } },
    rows = listOf(
        if (youWereHere) ProofRows.confirmed else ProofRows.doesntCount,
        ProofRows.neverAgain(name),
        ProofRows.searchOpen,
    ),
    cta = CancelCopy.FIND_NEXT,
    onCta = onFindNext,
    modifier = modifier,
    scroll = scroll,
)

/** The canceller's words: white, radius 18, the soft border, pad 14 16, gap 6; the label 11 / 800 uppercase, then the quote. */
@Composable
private fun QuoteCard(name: String, message: String) {
    val shape = RoundedCornerShape(18.dp)
    val label = CancelCopy.QUOTE_LABEL.format(name)
    val quote = AnnotatedString(CancelCopy.QUOTE.format(message))
    Column(
        Modifier
            .fillMaxWidth()
            .testTag(CANCEL_QUOTE_TAG)
            .background(Elevated, shape)
            .border(1.dp, BorderSoft, shape)
            // Pad 14 16, plus the 1 px border, which CSS counts in the box.
            .padding(horizontal = 17.dp, vertical = 15.dp),
        verticalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        // Drawn in capitals, read as written: a screen reader spells a shouted word letter by letter.
        Text(
            label.uppercase(), style = QuoteLabel,
            modifier = Modifier.testTag(CANCEL_QUOTE_LABEL_TAG).semantics { contentDescription = label },
        )
        Text(quote, modifier = Modifier.testTag(CANCEL_QUOTE_TEXT_TAG).prettyWrap(quote, QuoteText).cssLineBox(QuoteText.lineHeight), style = QuoteText)
    }
}
