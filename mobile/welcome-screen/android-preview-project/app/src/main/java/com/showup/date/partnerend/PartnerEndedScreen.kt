/*
 * PartnerEndedScreen.kt
 * ShowUp · what a person sees of a date they did not end: Date 08's frames A to E (SHOWUP-217), and a date the server closed,
 * Date 09's five cases (SHOWUP-218) and Date 12's three (SHOWUP-219)
 *
 * One entry point for the route: [partnerFrame] or [closedFrame] picks the content and [ProofOutcome], Date 07's shared
 * screen, draws it (hero, rows, flexible space, one CTA; no back, no tab bar). The references are
 * `screen-partner-end-reference.jsx`, `screen-auto-closed-reference.jsx` and `screen-account-gone-reference.jsx`.
 */
package com.showup.date.partnerend

import androidx.compose.foundation.ScrollState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.runtime.Composable
import com.showup.date.EndCase
import com.showup.date.PartnerScreen
import com.showup.date.end.REVIEWS_SHIPPED
import com.showup.date.proof.ProofOutcome

/**
 * The frame for [endCase] when the server closed the date, else Date 08's for [screen]. [reviews] is Date 06's
 * [REVIEWS_SHIPPED] switch: false (the shipped variant) reads `Find your next date` on every CTA.
 */
@Composable
fun PartnerEndedScreen(
    screen: PartnerScreen,
    name: String,
    photoUrl: String?,
    /** Date 09's `{meet}`, already in the device's clock; null drops it from the body (an older server sent none). */
    meetTime: String? = null,
    /** Hoisted only so the evidence harness can drive the column to its end; the screen owns it otherwise. */
    scroll: ScrollState = rememberScrollState(),
    reviews: Boolean = REVIEWS_SHIPPED,
    /** Required for [PartnerScreen.DateTimedOut] and [PartnerScreen.DatePartnerAccountGone]; the host lands on Search without it. */
    endCase: EndCase? = null,
    onProceed: () -> Unit,
) {
    val f = if (endCase != null) closedFrame(endCase, name, meetTime, reviews) else partnerFrame(screen, name, reviews)
    ProofOutcome(
        name, photoUrl, f.tone, f.title, f.rows, f.cta, onProceed,
        badge = f.badge, body = f.body, scroll = scroll, ctaIcon = f.ctaIcon, heroPadH = f.heroPadH,
    )
}
