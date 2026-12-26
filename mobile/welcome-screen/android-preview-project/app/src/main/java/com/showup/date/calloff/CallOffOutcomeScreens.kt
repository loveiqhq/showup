/*
 * CallOffOutcomeScreens.kt
 * ShowUp · J / K, "You called it off together", and L, "No answer from {name}" (SHOWUP-215), both on the shared ProofOutcome
 */
package com.showup.date.calloff

import androidx.compose.foundation.ScrollState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.AnnotatedString
import com.showup.date.MatchAnswer
import com.showup.date.proof.ProofOutcome
import com.showup.date.proof.ProofTone
import com.showup.welcome.BrandIcon

/** J, or K when [youWereHere]: lilac, the check badge, the Match again card under the rows. Search is open: no review. */
@Composable
fun CalledOffTogetherScreen(
    name: String,
    photoUrl: String?,
    youWereHere: Boolean,
    matchAgain: MatchAnswer?,
    onMatchAgain: (MatchAnswer) -> Unit,
    onFindNext: () -> Unit,
    modifier: Modifier = Modifier,
    scroll: ScrollState = rememberScrollState(),
) {
    ProofOutcome(
        name = name,
        photoUrl = photoUrl,
        tone = ProofTone.Lilac,
        title = listOf(CallOffCopy.CALLED_OFF_LEAD to false, CallOffCopy.CALLED_OFF_ITALIC to true),
        rows = CallOffRules.rows(youWereHere),
        cta = CallOffCopy.FIND_NEXT,
        onCta = onFindNext,
        modifier = modifier,
        badge = BrandIcon.Check,
        body = AnnotatedString(CallOffCopy.CALLED_OFF_BODY.format(name)),
        scroll = scroll,
        extra = { MatchAgainQuestion(name, matchAgain, onMatchAgain) },
    )
}

/** L: blush, the clock badge, the requester's cancel counted. [meet] is the agreed meet time on the phone's clock. */
@Composable
fun CallOffExpiredScreen(
    name: String,
    photoUrl: String?,
    meet: String,
    onFindNext: () -> Unit,
    modifier: Modifier = Modifier,
    scroll: ScrollState = rememberScrollState(),
) {
    ProofOutcome(
        name = name,
        photoUrl = photoUrl,
        tone = ProofTone.Blush,
        title = listOf(CallOffCopy.EXPIRED_LEAD to false, name to true),
        rows = CallOffRules.expiredRows(name),
        cta = CallOffCopy.FIND_NEXT,
        onCta = onFindNext,
        modifier = modifier,
        badge = BrandIcon.Clock,
        body = AnnotatedString(CallOffCopy.EXPIRED_BODY.format(name, meet)),
        scroll = scroll,
    )
}
