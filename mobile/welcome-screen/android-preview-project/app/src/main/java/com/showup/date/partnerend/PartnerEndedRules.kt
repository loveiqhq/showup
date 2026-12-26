/*
 * PartnerEndedRules.kt
 * ShowUp · Date 08: which frame each [PartnerScreen] draws, where Proceed leads, and Date 09's payload (SHOWUP-217)
 *
 * Frames A to E are [ProofOutcome]'s (Date 07's shared screen): this file holds only what differs between them. The
 * tests pin each so a payload cannot drift into another's frame. Until flow 10 ships ([REVIEWS_SHIPPED], Date 06's
 * switch), every CTA reads `Find your next date`, C and D's two review rows become the one `Search is open again.`,
 * and Search opens; E keeps its four rows. Both variants are drawn, so the shipped one is proven too.
 */
package com.showup.date.partnerend

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.showup.date.PartnerScreen
import com.showup.date.cancel.Run
import com.showup.date.cancel.runsToText
import com.showup.date.end.REVIEWS_SHIPPED
import com.showup.date.proof.ProofRow
import com.showup.date.proof.ProofRows
import com.showup.date.proof.ProofTone
import com.showup.designsystem.Orange
import com.showup.designsystem.Purple
import com.showup.designsystem.SuccessFg
import com.showup.profile.ProfileScreen
import com.showup.welcome.BrandIcon

/** What one of frames A to E draws on [com.showup.date.proof.ProofOutcome]. */
data class PartnerFrame(
    val tone: ProofTone,
    val badge: BrandIcon,
    val title: List<Pair<String, Boolean>>,
    val body: AnnotatedString,
    val rows: List<ProofRow>,
    val cta: String,
    /** The search glyph on `Find your next date`; the review CTA is text only (the reference's `ctaIcon={null}`). */
    val ctaIcon: BrandIcon?,
    /** The hero's side padding: E's own 22 in the reference, 24 on the others. */
    val heroPadH: Dp,
)

/** Frames A to E (the server's choice); Date 09's is drawn by its own screen. */
fun isOutcomeFrame(screen: PartnerScreen): Boolean = screen != PartnerScreen.DateTimedOut

private fun plain(text: String) = runsToText(listOf(Run(text)))

/** E's four rows, always (the ticket keeps them whether or not flow 10 ships). */
private fun uncomfortableRows(): List<ProofRow> = listOf(
    ProofRows.confirmed,
    ProofRow(BrandIcon.Hand, PartnerEndedCopy.E_ROW_RESPECT),
    ProofRow(BrandIcon.MessageCircle, PartnerEndedCopy.E_ROW_ONE_SIDE),
    ProofRow(BrandIcon.ShieldCheck, PartnerEndedCopy.E_ROW_REVIEW_EVERY),
)

/** C and D's rows: the two review rows, or `Search is open again.` until flow 10 ships. */
private fun reviewRows(reviews: Boolean): List<ProofRow> =
    if (reviews) listOf(ProofRow(BrandIcon.Heart, PartnerEndedCopy.ROW_REVIEW), ProofRow(BrandIcon.Search, PartnerEndedCopy.ROW_AFTER_REVIEW))
    else listOf(ProofRows.searchOpen)

/** The frame for [screen] (A to E) with the other person's first [name]. */
fun partnerFrame(screen: PartnerScreen, name: String, reviews: Boolean = REVIEWS_SHIPPED): PartnerFrame {
    val review = reviews && screen !in listOf(PartnerScreen.EndedNotConfirmed, PartnerScreen.EndedDidntFind)
    val cta = if (review) PartnerEndedCopy.CTA else PartnerEndedCopy.CTA_SEARCH
    val ctaIcon = if (review) null else BrandIcon.Search
    return when (screen) {
        PartnerScreen.EndedNotConfirmed -> PartnerFrame(
            ProofTone.Blush, BrandIcon.Clock, PartnerEndedCopy.aTitle(name), plain(PartnerEndedCopy.A_BODY),
            listOf(ProofRows.notConfirmed, ProofRows.searchOpen), cta, ctaIcon, 24.dp,
        )
        PartnerScreen.EndedDidntFind -> PartnerFrame(
            ProofTone.Lilac, BrandIcon.Users, PartnerEndedCopy.bTitle(name), plain(PartnerEndedCopy.B_BODY),
            listOf(ProofRows.confirmed, ProofRows.searchOpen), cta, ctaIcon, 24.dp,
        )
        PartnerScreen.EndedMet -> PartnerFrame(
            ProofTone.Lilac, BrandIcon.Check, PartnerEndedCopy.cTitle(name), plain(PartnerEndedCopy.C_BODY),
            reviewRows(reviews), cta, ctaIcon, 24.dp,
        )
        PartnerScreen.ConfirmedYou -> PartnerFrame(
            ProofTone.Lilac, BrandIcon.Check, PartnerEndedCopy.dTitle(name), plain(PartnerEndedCopy.dBody(name)),
            reviewRows(reviews), cta, ctaIcon, 24.dp,
        )
        PartnerScreen.EndedUncomfortable -> PartnerFrame(
            ProofTone.Blush, BrandIcon.Hand, PartnerEndedCopy.eTitle(name), plain(PartnerEndedCopy.eBody(name)),
            uncomfortableRows(), cta, ctaIcon, 22.dp,
        )
        PartnerScreen.DateTimedOut -> error("Date 09's screen is drawn by its own layout")
    }
}

/** Where `Proceed to review` / `Find your next date` leads. */
enum class PartnerReview {
    /** Search: A and B always, and every frame until flow 10 ships. */
    Search,

    /** Flow 10's met review: D, and C when the two met for a fact. */
    MetReview,

    /** Flow 10's "Did you meet {name}?" review: C when they did not. */
    DidYouMeet,

    /** Flow 10's "Tell us your side": E, required, never shown to the other person. */
    TellUsYourSide,
}

/**
 * The review [screen] opens. [metConfirmed] is the server's flag on C. Pure; the host sends every value but
 * [PartnerReview.Search] to flow 10 once it exists. Until [reviews], everything goes to Search.
 */
fun partnerReviewRoute(screen: PartnerScreen, metConfirmed: Boolean, reviews: Boolean = REVIEWS_SHIPPED): PartnerReview = when {
    !reviews -> PartnerReview.Search
    screen == PartnerScreen.EndedMet -> if (metConfirmed) PartnerReview.MetReview else PartnerReview.DidYouMeet
    screen == PartnerScreen.ConfirmedYou -> PartnerReview.MetReview
    screen == PartnerScreen.EndedUncomfortable -> PartnerReview.TellUsYourSide
    else -> PartnerReview.Search
}

/** The §11 screen each frame reports its `screen_viewed` as. B and D never use A's or C's id. */
fun partnerEndedScreenId(screen: PartnerScreen): ProfileScreen = when (screen) {
    PartnerScreen.EndedNotConfirmed -> ProfileScreen.DatePartnerEndedNoShow
    PartnerScreen.EndedDidntFind -> ProfileScreen.DatePartnerEndedDidntFind
    PartnerScreen.EndedMet -> ProfileScreen.DatePartnerEndedMet
    PartnerScreen.ConfirmedYou -> ProfileScreen.DatePartnerConfirmedYou
    PartnerScreen.EndedUncomfortable -> ProfileScreen.DatePartnerEndedUncomfortable
    PartnerScreen.DateTimedOut -> ProfileScreen.DateTimedOut
}

// ── Date 09's payload: its own layout, unchanged ────────────────────────────────────────────────────────────────

enum class HeroTone { Blush, Lilac }

/** The row accent: violet for Date 09's thank-you rows. */
enum class RowAccent { Orange, Violet }

/** The badge disc's colour. */
enum class PartnerBadgeTone { Orange, Success, Violet }

/** The badge disc's fill for [tone]: orange, the success green, or violet (the `Purple` token). */
fun partnerBadgeColor(tone: PartnerBadgeTone): Color = when (tone) {
    PartnerBadgeTone.Orange -> Orange
    PartnerBadgeTone.Success -> SuccessFg
    PartnerBadgeTone.Violet -> Purple
}

/** What Date 09's layout holds. */
object PartnerEndedLayout {
    val HeroRadius = 28.dp
    val AvatarSize = 76.dp
    val BadgeSize = 30.dp
    val TileSize = 36.dp
    val TileRadius = 12.dp
    val RowGap = 10.dp
}

data class PartnerEndedPayload(
    val tone: HeroTone,
    val heroPadH: Dp,
    val heroPadV: Dp,
    val avatarGap: Dp,
    val badgeIcon: BrandIcon,
    val badgeIconSize: Dp,
    val badgeStroke: Float,
    val badgeTone: PartnerBadgeTone,
    val rowsTop: Dp,
    val rowIcons: List<BrandIcon>,
    val rows: List<List<Run>>,
    val accent: RowAccent,
)

/** Date 09: C's rows and anatomy with the match's photo and a violet clock (spec R8). */
val TimedOutPayload = PartnerEndedPayload(
    tone = HeroTone.Lilac, heroPadH = 24.dp, heroPadV = 30.dp, avatarGap = 18.dp,
    badgeIcon = BrandIcon.Clock, badgeIconSize = 15.dp, badgeStroke = 2.6f, badgeTone = PartnerBadgeTone.Violet,
    rowsTop = 18.dp,
    rowIcons = listOf(BrandIcon.Heart, BrandIcon.Search),
    rows = PartnerEndedCopy.D9_ROWS, accent = RowAccent.Violet,
)
