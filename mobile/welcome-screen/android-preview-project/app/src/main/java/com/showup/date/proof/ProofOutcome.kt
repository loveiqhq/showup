/*
 * ProofOutcome.kt
 * ShowUp · the ONE outcome screen of the proof rework: hero, optional top slot, rows, flexible space, one CTA (SHOWUP-214)
 *
 * Built here for Date 07's F, G and H from `ProofOutcome` and `proofRow` in `screen-cancel-my-date-reference.jsx`, and
 * reused by Dates 06, 08, 09, 11 and 12 once their own update stories move onto it. Date 08's frames A to E are on it
 * (SHOWUP-217); Date 09's `PartnerEndedScreen` keeps its own layout until its story. [ProofRows] holds only the rows
 * the shared frames use; Date 08's review rows live in its own copy object.
 *
 * LAYOUT. One column under the system bars: hero, the top slot and the rows in a region that takes the free height,
 * then a 14 floor and the CTA (6 below), pinned. No absolute Y. A tall phone sees the rows top-anchored and the CTA at the
 * foot; on a short one, or at the largest type, only the region above scrolls, so the CTA is never off screen.
 */
package com.showup.date.proof

import androidx.compose.foundation.ScrollState
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.systemBars
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import com.showup.date.IconTile
import com.showup.date.MatchPhoto
import com.showup.date.cancel.CancelCopy
import com.showup.date.cancel.Run
import com.showup.date.cancel.runsToText
import com.showup.designsystem.BlushWash
import com.showup.designsystem.BorderSoft
import com.showup.designsystem.Cream
import com.showup.designsystem.Elevated
import com.showup.designsystem.Fg
import com.showup.designsystem.LilacWash
import com.showup.designsystem.Manrope
import com.showup.designsystem.Muted
import com.showup.designsystem.Orange
import com.showup.designsystem.PrimaryButton
import com.showup.designsystem.Purple
import com.showup.designsystem.ShadowMd
import com.showup.designsystem.Success
import com.showup.designsystem.SuccessFg
import com.showup.designsystem.cssLineBox
import com.showup.designsystem.pillShadows
import com.showup.designsystem.prettyWrap
import com.showup.welcome.BrandIcon
import com.showup.welcome.Icon
import com.showup.welcome.OrbPlacement
import com.showup.welcome.WashHeadline
import com.showup.welcome.WelcomeBackdrop

const val PROOF_HERO_TAG = "proof:hero"
const val PROOF_BADGE_TAG = "proof:badge"
const val PROOF_TOP_TAG = "proof:top"
const val PROOF_ROWS_TAG = "proof:rows"
const val PROOF_ROW_TAG = "proof:row"
const val PROOF_TILE_TAG = "proof:tile"
const val PROOF_EXTRA_TAG = "proof:extra"
const val PROOF_CTA_TAG = "proof:cta"

/** `lilac`: not on you / a thank-you. `blush`: counts as not confirmed. */
enum class ProofTone { Lilac, Blush }

/** One outcome row: the tile's icon, the runs, and whether it is a good fact (the green tile). */
data class ProofRow(val icon: BrandIcon, val runs: List<Run>, val good: Boolean = false)

/** The shared rows (`proofRow`), only those the built frames use. The copy is [CancelCopy]'s, the ticket's. */
object ProofRows {
    val notConfirmed = ProofRow(BrandIcon.Calendar, CancelCopy.ROW_NOT_CONFIRMED)
    fun neverAgain(name: String) = ProofRow(BrandIcon.UserX, listOf(Run(CancelCopy.ROW_NEVER_AGAIN.format(name))))
    val searchOpen = ProofRow(BrandIcon.Search, CancelCopy.ROW_SEARCH_OPEN)
    val confirmed = ProofRow(BrandIcon.ShieldCheck, CancelCopy.ROW_CONFIRMED, good = true)
    val doesntCount = ProofRow(BrandIcon.ShieldCheck, CancelCopy.ROW_DOESNT_COUNT, good = true)
}

private val BodyStyle = TextStyle(fontFamily = Manrope, fontSize = 14.sp, lineHeight = (14 * 1.55).sp, color = Muted, textAlign = TextAlign.Center)
private val RowStyle = TextStyle(fontFamily = Manrope, fontSize = 13.5.sp, lineHeight = (13.5 * 1.45).sp, color = Fg)

/**
 * The screen. [title] is the headline's runs, the `true` one italic with the orange wash (one word, or one phrase, per
 * headline). [top] sits 16 under the hero (G and H's quote card). [scroll] is hoisted only so the evidence harness can
 * drive the column to its end; the screen owns it otherwise.
 */
@Composable
fun ProofOutcome(
    name: String,
    photoUrl: String?,
    tone: ProofTone,
    title: List<Pair<String, Boolean>>,
    rows: List<ProofRow>,
    cta: String,
    onCta: () -> Unit,
    modifier: Modifier = Modifier,
    badge: BrandIcon = BrandIcon.Close,
    body: AnnotatedString? = null,
    top: (@Composable () -> Unit)? = null,
    scroll: ScrollState = rememberScrollState(),
    /** The reference's `ctaIcon`: the search glyph by default, null for a CTA that is text only (Date 08's review CTAs). */
    ctaIcon: BrandIcon? = BrandIcon.Search,
    /** The hero's side padding: 24, and 22 on Date 08's E (the reference's own number for it). */
    heroPadH: Dp = 24.dp,
    /** Date 11 J / K: the Match again card, in the scrolling region 10 under the rows (the reference's `extra`). Null changes nothing. */
    extra: (@Composable () -> Unit)? = null,
) {
    val accent = if (tone == ProofTone.Blush) Orange else Purple
    Box(modifier.fillMaxSize().background(Cream)) {
        WelcomeBackdrop(peachWash = false, placement = OrbPlacement.Atmosphere, orangeAlpha = 0.26f, violetAlpha = 0.22f)
        // Content padding 8 20 0. The hero, the optional card and the rows are the one region that scrolls, and only when it
        // overflows; the 14 floor and the CTA are pinned under it, so the primary action is reachable on every phone
        // (SHOWUP-217: E's four rows overflow 375 x 667). When everything fits the region fills the space and the CTA
        // sits at the bottom, as before.
        Column(
            Modifier
                .fillMaxSize()
                .windowInsetsPadding(WindowInsets.systemBars)
                .padding(start = 20.dp, end = 20.dp, top = 8.dp),
        ) {
            Column(Modifier.weight(1f).fillMaxWidth().verticalScroll(scroll)) {
                Hero(name, photoUrl, tone, accent, badge, title, body, heroPadH)
                if (top != null) {
                    Spacer(Modifier.height(16.dp))
                    Box(Modifier.testTag(PROOF_TOP_TAG)) { top() }
                }
                Spacer(Modifier.height(16.dp))
                Rows(rows, accent)
                if (extra != null) {
                    Spacer(Modifier.height(10.dp))
                    Box(Modifier.testTag(PROOF_EXTRA_TAG)) { extra() }
                }
            }
            // The flexible space's floor: 14 between the last row and the CTA.
            Spacer(Modifier.height(14.dp))
            PrimaryButton(
                cta,
                onCta,
                modifier = Modifier.padding(bottom = 6.dp).testTag(PROOF_CTA_TAG),
                cssGradient = true, // the reference's 135deg runs corner to corner of a square only (PIXEL-201, PIXEL-217)
                leading = ctaIcon?.let { glyph -> { Icon(glyph, 18.dp, tint = Color.White, strokeWidth = 2.4f) } },
            )
        }
    }
}

@Composable
private fun Hero(
    name: String,
    photoUrl: String?,
    tone: ProofTone,
    accent: Color,
    badge: BrandIcon,
    title: List<Pair<String, Boolean>>,
    body: AnnotatedString?,
    padH: Dp,
) {
    Column(
        Modifier
            .fillMaxWidth()
            .testTag(PROOF_HERO_TAG)
            .background(if (tone == ProofTone.Blush) BlushWash else LilacWash, RoundedCornerShape(28.dp))
            .padding(horizontal = padH, vertical = 28.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Box(Modifier.size(76.dp)) {
            MatchPhoto(name, photoUrl, 76.dp)
            Box(
                Modifier
                    .align(Alignment.BottomEnd)
                    .offset(x = 3.dp, y = 3.dp)
                    .size(30.dp)
                    .testTag(PROOF_BADGE_TAG)
                    .pillShadows(SolidColor(Color.White), ShadowMd)
                    // The reference's 3 px border sits inside its 30 box.
                    .padding(3.dp)
                    .background(accent, CircleShape)
                    .clearAndSetSemantics {},
                contentAlignment = Alignment.Center,
            ) { Icon(badge, 15.dp, tint = Color.White, strokeWidth = 2.6f) }
        }
        Spacer(Modifier.height(16.dp))
        WashHeadline(
            parts = title,
            fontSize = 27.sp,
            lineHeight = (27 * 1.15).sp,
            letterSpacing = (-0.01).em,
            balance = true,
            textAlign = TextAlign.Center,
            cssLineBox = true,
            modifier = Modifier.semantics { heading() },
        )
        if (body != null) {
            Spacer(Modifier.height(12.dp))
            Text(body, modifier = Modifier.prettyWrap(body, BodyStyle, centered = true).cssLineBox(BodyStyle.lineHeight), style = BodyStyle)
        }
    }
}

@Composable
private fun Rows(rows: List<ProofRow>, accent: Color) {
    val shape = RoundedCornerShape(14.dp)
    Column(Modifier.fillMaxWidth().testTag(PROOF_ROWS_TAG), verticalArrangement = Arrangement.spacedBy(10.dp)) {
        rows.forEach { row ->
            val text = runsToText(row.runs)
            Row(
                Modifier
                    .fillMaxWidth()
                    .testTag(PROOF_ROW_TAG)
                    .background(Elevated, shape)
                    .border(1.dp, BorderSoft, shape)
                    // The reference's 14 inside its 1 px border; CSS counts the border in the box.
                    .padding(15.dp),
                // No `alignItems` in the reference: the tile tops the row and only the text is centred on it.
                verticalAlignment = Alignment.Top,
            ) {
                val fill = if (row.good) Success.copy(alpha = 0.12f) else accent.copy(alpha = 0.12f)
                val ink = if (row.good) SuccessFg else accent
                Box(Modifier.testTag(PROOF_TILE_TAG)) { IconTile(36.dp, 12.dp, SolidColor(fill), row.icon, 18.dp, ink, 2f) }
                Spacer(Modifier.width(12.dp))
                Text(
                    text,
                    modifier = Modifier
                        .weight(1f)
                        .align(Alignment.CenterVertically)
                        // Plain wrapping: the reference's row text has no `text-wrap`, so it breaks where the line is full.
                        .cssLineBox(RowStyle.lineHeight),
                    style = RowStyle,
                )
            }
        }
    }
}
