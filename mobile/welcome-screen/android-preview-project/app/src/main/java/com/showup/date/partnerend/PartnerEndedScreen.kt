/*
 * PartnerEndedScreen.kt
 * ShowUp · Date 08, what the person who did NOT end the date sees: frames A to E on [ProofOutcome] (SHOWUP-217), and
 * Date 09's timed-out screen on its own layout (SHOWUP-200)
 *
 * One entry point for the route: [partnerFrame] picks A to E's content and [ProofOutcome], Date 07's shared screen, draws
 * it (hero, rows, flexible space, one CTA; no back, no tab bar). Date 09 keeps the layout it was built with. The
 * reference is `screen-partner-end-reference.jsx`.
 */
package com.showup.date.partnerend

import androidx.compose.foundation.ScrollState
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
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
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import com.showup.date.IconTile
import com.showup.date.MatchPhoto
import com.showup.date.PartnerScreen
import com.showup.date.cancel.runsToText
import com.showup.date.end.REVIEWS_SHIPPED
import com.showup.date.proof.ProofOutcome
import com.showup.designsystem.BlushWash
import com.showup.designsystem.BorderSoft
import com.showup.designsystem.Cream
import com.showup.designsystem.CssShadow
import com.showup.designsystem.Elevated
import com.showup.designsystem.Fg
import com.showup.designsystem.LilacWash
import com.showup.designsystem.Manrope
import com.showup.designsystem.Muted
import com.showup.designsystem.Orange
import com.showup.designsystem.Purple
import com.showup.designsystem.PrimaryButton
import com.showup.designsystem.ShadowInk
import com.showup.designsystem.ShadowMd
import com.showup.designsystem.cssLineBox
import com.showup.designsystem.pillShadows
import com.showup.designsystem.prettyWrap
import com.showup.welcome.BrandIcon
import com.showup.welcome.Icon
import com.showup.welcome.OrbPlacement
import com.showup.welcome.WashHeadline
import com.showup.welcome.WelcomeBackdrop

/** Date 09's tags; frames A to E carry [com.showup.date.proof.PROOF_CTA_TAG] and its siblings. */
const val PARTNER_ENDED_CTA_TAG = "partnerEnded:cta"
const val PARTNER_ENDED_ROW_TAG = "partnerEnded:row"
const val PARTNER_ENDED_HERO_TAG = "partnerEnded:hero"

/** The rows' column, so the fit test can ask that the CTA lies below the last of them. */
const val PARTNER_ENDED_ROWS_TAG = "partnerEnded:rows"

private val SubText = TextStyle(fontFamily = Manrope, fontSize = 14.sp, lineHeight = (14 * 1.55).sp, color = Muted, textAlign = TextAlign.Center)
private val RowText = TextStyle(fontFamily = Manrope, fontSize = 13.5.sp, lineHeight = (13.5 * 1.45).sp, color = Fg)

/**
 * Frames A to E on [ProofOutcome], or Date 09's own layout for [PartnerScreen.DateTimedOut]. [reviews] is Date 06's
 * [REVIEWS_SHIPPED] switch: false (the shipped variant) reads `Find your next date` on every CTA.
 */
@Composable
fun PartnerEndedScreen(
    screen: PartnerScreen,
    name: String,
    photoUrl: String?,
    /** Date 09's `{time}`, already in the device's clock; null drops it from the sub (an older server sent none). */
    meetTime: String? = null,
    /** Hoisted only so the evidence harness can drive the column to its end; the screen owns it otherwise. */
    scroll: ScrollState = rememberScrollState(),
    reviews: Boolean = REVIEWS_SHIPPED,
    onProceed: () -> Unit,
) {
    if (isOutcomeFrame(screen)) {
        val f = partnerFrame(screen, name, reviews)
        ProofOutcome(
            name, photoUrl, f.tone, f.title, f.rows, f.cta, onProceed,
            badge = f.badge, body = f.body, scroll = scroll, ctaIcon = f.ctaIcon, heroPadH = f.heroPadH,
        )
    } else {
        TimedOutScreen(name, photoUrl, meetTime, scroll, onProceed)
    }
}

/**
 * Date 09. The hero atmosphere (0.26 / 0.22, as Date 02's), column pad 8 20 0 under the system bars. One scroll whose
 * content is at least the viewport tall: hero, rows, a flexible space of at least 14, then the CTA (6 below). Measured with
 * `BoxWithConstraints` because `weight` does nothing under an unbounded scroll.
 */
@Composable
private fun TimedOutScreen(name: String, photoUrl: String?, meetTime: String?, scroll: ScrollState, onProceed: () -> Unit) {
    val payload = TimedOutPayload
    Box(Modifier.fillMaxSize().background(Cream)) {
        WelcomeBackdrop(peachWash = false, placement = OrbPlacement.Atmosphere, orangeAlpha = 0.26f, violetAlpha = 0.22f)
        BoxWithConstraints(Modifier.fillMaxSize().windowInsetsPadding(WindowInsets.systemBars)) {
            Column(
                Modifier
                    .fillMaxWidth()
                    .verticalScroll(scroll)
                    .heightIn(min = maxHeight)
                    .padding(start = 20.dp, end = 20.dp, top = 8.dp),
                verticalArrangement = Arrangement.SpaceBetween,
            ) {
                Column {
                    Hero(payload, name, photoUrl, meetTime)
                    Spacer(Modifier.height(payload.rowsTop))
                    Rows(payload)
                    Spacer(Modifier.height(14.dp))
                }
                PrimaryButton(
                    PartnerEndedCopy.CTA,
                    onProceed,
                    modifier = Modifier.padding(bottom = 6.dp).testTag(PARTNER_ENDED_CTA_TAG),
                )
            }
        }
    }
}

@Composable
private fun Hero(p: PartnerEndedPayload, name: String, photoUrl: String?, meetTime: String?) {
    val shape = RoundedCornerShape(PartnerEndedLayout.HeroRadius)
    Column(
        Modifier
            .fillMaxWidth()
            .testTag(PARTNER_ENDED_HERO_TAG)
            .background(if (p.tone == HeroTone.Lilac) LilacWash else BlushWash, shape)
            .padding(horizontal = p.heroPadH, vertical = p.heroPadV),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Box(Modifier.size(PartnerEndedLayout.AvatarSize)) {
            MatchPhoto(name, photoUrl, PartnerEndedLayout.AvatarSize)
            Box(
                Modifier
                    .align(Alignment.BottomEnd)
                    .offset(x = 3.dp, y = 3.dp)
                    .size(PartnerEndedLayout.BadgeSize)
                    .pillShadows(SolidColor(Color.White), ShadowMd)
                    // The reference's 3 px border sits inside its 30 box.
                    .padding(3.dp)
                    .background(partnerBadgeColor(p.badgeTone), CircleShape),
                contentAlignment = Alignment.Center,
            ) { Icon(p.badgeIcon, p.badgeIconSize, tint = Color.White, strokeWidth = p.badgeStroke) }
        }
        Spacer(Modifier.height(p.avatarGap))
        WashHeadline(
            parts = listOf(PartnerEndedCopy.D9_HEADLINE_LEAD to false, PartnerEndedCopy.D9_HEADLINE_ITALIC to true),
            fontSize = 27.sp,
            lineHeight = (27 * 1.15).sp,
            letterSpacing = (-0.01).em,
            balance = true,
            textAlign = TextAlign.Center,
            // As iOS: the CSS line box and the CSS wash anchor, and a heading for TalkBack's heading navigation.
            cssLineBox = true,
            modifier = Modifier.semantics { heading() },
        )
        Spacer(Modifier.height(12.dp))
        val sub = AnnotatedString(
            if (meetTime != null) PartnerEndedCopy.d9Sub(name, meetTime) else PartnerEndedCopy.D9_SUB_NO_TIME.format(name),
        )
        Text(sub, modifier = Modifier.prettyWrap(sub, SubText, centered = true).cssLineBox(SubText.lineHeight), style = SubText)
    }
}

@Composable
private fun Rows(p: PartnerEndedPayload) {
    val shape = RoundedCornerShape(14.dp)
    val accent = if (p.accent == RowAccent.Orange) Orange else Purple
    Column(Modifier.fillMaxWidth().testTag(PARTNER_ENDED_ROWS_TAG), verticalArrangement = Arrangement.spacedBy(PartnerEndedLayout.RowGap)) {
        p.rows.forEachIndexed { i, runs ->
            val text = runsToText(runs)
            Row(
                Modifier
                    .fillMaxWidth()
                    .testTag(PARTNER_ENDED_ROW_TAG)
                    .background(Elevated, shape)
                    .border(1.dp, BorderSoft, shape)
                    // The reference's 14 inside its 1 px border; CSS counts the border in the box.
                    .padding(15.dp),
                // No `alignItems` in the reference: the tile tops the row and only the text is centred on it.
                verticalAlignment = Alignment.Top,
            ) {
                IconTile(PartnerEndedLayout.TileSize, PartnerEndedLayout.TileRadius, SolidColor(accent.copy(alpha = 0.12f)), p.rowIcons[i], 18.dp, accent, 2f)
                Spacer(Modifier.width(12.dp))
                Text(
                    text,
                    modifier = Modifier
                        .weight(1f)
                        .align(Alignment.CenterVertically)
                        .prettyWrap(text, RowText)
                        .cssLineBox(RowText.lineHeight),
                    style = RowText,
                )
            }
        }
    }
}
