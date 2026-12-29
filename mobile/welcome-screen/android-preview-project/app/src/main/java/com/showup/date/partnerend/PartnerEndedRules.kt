/*
 * PartnerEndedRules.kt
 * ShowUp · Dates 08, 09 and 12: which frame each [PartnerScreen] or [EndCase] draws, and where Proceed leads (SHOWUP-217, 218, 219)
 *
 * Every frame is [ProofOutcome]'s (Date 07's shared screen): this file holds only what differs between them. The
 * tests pin each so a payload cannot drift into another's frame. Until flow 10 ships ([REVIEWS_SHIPPED], Date 06's
 * switch), every CTA reads `Find your next date`, the rows about a review become the one `Search is open again.`,
 * and Search opens; E keeps its four rows. Both variants are drawn, so the shipped one is proven too.
 */
package com.showup.date.partnerend

import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.showup.date.EndCase
import com.showup.date.PartnerScreen
import com.showup.date.cancel.Run
import com.showup.date.cancel.runsToText
import com.showup.date.end.REVIEWS_SHIPPED
import com.showup.date.proof.ProofRow
import com.showup.date.proof.ProofRows
import com.showup.date.proof.ProofTone
import com.showup.profile.ProfileScreen
import com.showup.welcome.BrandIcon

/** What one frame draws on [com.showup.date.proof.ProofOutcome]. */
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

/** Date 08's frame for [screen] (A to E) with the other person's first [name]. */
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
        PartnerScreen.DateTimedOut, PartnerScreen.DatePartnerAccountGone -> error("a date the server closed is drawn by its case: closedFrame")
    }
}

/**
 * The frame for a date the server closed. Date 09 (SHOWUP-218): one title and body, the rows and the CTA by [case]; [meetTime] is
 * its `{meet}`. Date 12 (SHOWUP-219): no review ever. D, E and Date 12 are the same whether or not flow 10 ships.
 */
fun closedFrame(case: EndCase, name: String, meetTime: String?, reviews: Boolean = REVIEWS_SHIPPED): PartnerFrame {
    fun frame(body: String, rows: List<ProofRow>, tone: ProofTone = ProofTone.Lilac, review: Boolean = false, title: List<Pair<String, Boolean>> = PartnerEndedCopy.CLOSED_TITLE) =
        PartnerFrame(
            tone, BrandIcon.Clock, title, plain(body), rows,
            if (review) PartnerEndedCopy.CTA else PartnerEndedCopy.CTA_SEARCH, if (review) null else BrandIcon.Search, 24.dp,
        )
    val timedOut = PartnerEndedCopy.timedOutBody(name, meetTime)
    val afterReview = ProofRow(BrandIcon.Search, PartnerEndedCopy.ROW_AFTER_REVIEW)
    fun review(row: ProofRow): List<ProofRow> = if (reviews) listOf(row, afterReview) else listOf(ProofRows.searchOpen)
    return when (case) {
        EndCase.Met -> frame(timedOut, review(ProofRow(BrandIcon.Heart, PartnerEndedCopy.rowMet(name), good = true)), review = reviews)
        EndCase.Both -> frame(timedOut, review(ProofRow(BrandIcon.Heart, PartnerEndedCopy.ROW_BOTH)), review = reviews)
        EndCase.You -> frame(
            timedOut, listOf(ProofRows.confirmed) + review(ProofRow(BrandIcon.Heart, PartnerEndedCopy.rowDidYouMeet(name))), review = reviews,
        )
        EndCase.Other -> frame(timedOut, listOf(ProofRow(BrandIcon.Calendar, PartnerEndedCopy.rowOther(name)), ProofRows.searchOpen), ProofTone.Blush)
        EndCase.None -> frame(timedOut, listOf(ProofRow(BrandIcon.Calendar, PartnerEndedCopy.ROW_NONE), ProofRows.searchOpen), ProofTone.Blush)
        EndCase.GoneBeforeMeet -> frame(
            PartnerEndedCopy.goneOffBody(name), listOf(ProofRows.doesntCount, ProofRows.searchOpen), title = PartnerEndedCopy.GONE_OFF_TITLE,
        )
        EndCase.GoneHere -> frame(PartnerEndedCopy.goneBody(name), listOf(ProofRows.confirmed, ProofRows.searchOpen))
        EndCase.GoneNotHere -> frame(PartnerEndedCopy.goneBody(name), listOf(ProofRows.doesntCount, ProofRows.searchOpen))
    }
}

/** Where `Proceed to review` / `Find your next date` leads. */
enum class PartnerReview {
    /** Search: Date 08 A and B, Date 09 D and E and Date 12 always, and every frame until flow 10 ships. */
    Search,

    /** Flow 10's met review: Date 08 D, and C when the two met for a fact; Date 09 A. */
    MetReview,

    /** Flow 10's "Did you meet {name}?" review: Date 08 C when they did not; Date 09 B and C. */
    DidYouMeet,

    /** Flow 10's "Tell us your side": E, required, never shown to the other person. */
    TellUsYourSide,
}

/**
 * The review [screen] opens. [metConfirmed] is the server's flag on Date 08's C, [endCase] Date 09's or 12's case. Pure; the host sends every value but
 * [PartnerReview.Search] to flow 10 once it exists. Until [reviews], everything goes to Search.
 */
fun partnerReviewRoute(
    screen: PartnerScreen,
    metConfirmed: Boolean,
    reviews: Boolean = REVIEWS_SHIPPED,
    endCase: EndCase? = null,
): PartnerReview = when {
    !reviews -> PartnerReview.Search
    endCase == EndCase.Met -> PartnerReview.MetReview
    endCase == EndCase.Both || endCase == EndCase.You -> PartnerReview.DidYouMeet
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
    PartnerScreen.DatePartnerAccountGone -> ProfileScreen.DatePartnerAccountGone
}
