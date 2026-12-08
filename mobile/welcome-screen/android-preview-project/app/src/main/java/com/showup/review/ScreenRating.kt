/*
 * ScreenRating.kt
 * ShowUp · Review 01, "Rate the date": the one screen every review is (SHOWUP-203)
 *
 * `ScreenRating` in `screen-rating-reference.jsx`. It takes VALUES and callbacks, never a navigator: the host
 * ([ReviewRoute]) owns the model and the routing. One scroll container holds the header, the blocks and the 80 above the
 * tab bar; Send review is the last block, not a sticky footer. A hidden block is REMOVED from the column, so the 14 gap
 * never doubles around a hole.
 *
 * ONE COMPONENT FOR EVERY REVIEW: [hero] takes another payload (Reviews 02 and 03), and [youFollowUp] / [partnerFollowUp]
 * are the slots under the two attendance questions that Review 02's Late and No answers fill. A null slot is removed and
 * leaves the reference's gap of 0; a slot that is given opens at 10 and enters with `su-mismatch-in`.
 *
 * NO EXIT. No back, no close, no skip: Android back is consumed here and the screen takes no gesture to dismiss.
 */
package com.showup.review

import androidx.activity.compose.BackHandler
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.ScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import com.showup.date.end.EndErrorBox
import com.showup.designsystem.Card
import com.showup.designsystem.Cream
import com.showup.designsystem.Fg
import com.showup.designsystem.FgSubtle
import com.showup.designsystem.LilacWash
import com.showup.designsystem.Motion
import com.showup.designsystem.Muted
import com.showup.designsystem.Purple
import com.showup.designsystem.PrimaryButton
import com.showup.designsystem.PrimaryButtonVariant
import com.showup.designsystem.Raised
import com.showup.designsystem.ShadowViolet
import com.showup.designsystem.ShowUpEasing
import com.showup.designsystem.SunsetStops
import com.showup.designsystem.Tab
import com.showup.designsystem.TabBar
import com.showup.designsystem.cssLineBox
import com.showup.designsystem.cssLinearGradientBrush
import com.showup.designsystem.pillShadows
import com.showup.designsystem.prettyWrap
import com.showup.designsystem.rememberMotion
import com.showup.checkin.CheckInSpinner
import com.showup.profile.AppHeader
import com.showup.profile.HeaderLeading
import com.showup.welcome.BrandIcon
import com.showup.welcome.Icon
import com.showup.welcome.WashHeadline
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement.spacedBy
import androidx.compose.ui.graphics.graphicsLayer

/** Search, Likes and Instant stay locked until the review is in; Settings opens (the reference's `disabled`). */
val REVIEW_LOCKED_TABS = setOf(Tab.Search, Tab.Likes, Tab.Instant)

private val ColumnPadding = PaddingValues(start = 16.dp, end = 16.dp, bottom = 16.dp) // padding: 0 16px 16px
private val BodyStyle = manrope(14f, FontWeight.Normal, Muted, lineHeight = 1.5f)
private val BoldInk = SpanStyle(color = Fg, fontWeight = FontWeight.Bold)
private val WhyStyle = manrope(13f, FontWeight.Normal, Fg, lineHeight = 1.5f)
private val WhyLabelStyle = manrope(12f, FontWeight.Bold, Purple, letterSpacing = 0.08f)
private val HintStyle = manrope(12f, FontWeight.Normal, FgSubtle, lineHeight = 1.4f)

@Composable
fun ScreenRating(
    ui: ReviewUi,
    name: String,
    place: String,
    time: String,
    onSelfAttendance: (Attendance) -> Unit,
    onPartnerAttendance: (Attendance) -> Unit,
    onMetPlace: (YesNo) -> Unit,
    onPlaceText: (String) -> Unit,
    onMetTime: (YesNo) -> Unit,
    onTimeText: (String) -> Unit,
    onVibe: (Int) -> Unit,
    onCharm: (String) -> Unit,
    onSend: () -> Unit,
    onSettings: () -> Unit,
    modifier: Modifier = Modifier,
    /** The hero's payload; null draws this ticket's. Reviews 02 and 03 pass theirs. */
    hero: (@Composable () -> Unit)? = null,
    /** Under "Did you show up to {name}?": Review 02's Late / No follow-ups. Null removes the slot. */
    youFollowUp: (@Composable () -> Unit)? = null,
    /** Under "Did {name} show up?": Review 02's. Null removes the slot. */
    partnerFollowUp: (@Composable () -> Unit)? = null,
    scroll: ScrollState = rememberScrollState(),
    /** The fit test and the evidence draw Why we ask open, its three paragraphs being the longest text on the screen. Product: collapsed. */
    whyInitiallyOpen: Boolean = false,
) {
    // No exit: the person owes this review, and Android back does nothing.
    BackHandler(enabled = true) {}

    val answers = ui.answers
    // Plain `remember`: a killed process reopens the screen empty and collapsed, with no half-state restored.
    var whyOpen by remember { mutableStateOf(whyInitiallyOpen) }

    // The bar is pinned BELOW the scroll, as the kit's sticky bar sits in flow at the end of its container: the content
    // never scrolls under it and nothing can be tapped through it.
    Column(
        modifier
            .fillMaxSize()
            .background(Cream)
            .windowInsetsPadding(WindowInsets.statusBars)
            .imePadding(),
    ) {
        Column(Modifier.weight(1f).fillMaxWidth().verticalScroll(scroll)) {
            // The kit's Phone scrolls its AppHeader with the content; no leading control, so no way back.
            AppHeader(title = ReviewCopy.HEADER, leading = HeaderLeading.None, titleIsHeading = true)
            Column(
                Modifier.padding(ColumnPadding),
                verticalArrangement = Arrangement.spacedBy(14.dp), // gap: 14
            ) {
                Box(Modifier.testTag(REVIEW_HERO_TAG)) { (hero ?: { ReviewHero() })() }

                WhyWeAsk(name, open = whyOpen, onToggle = { whyOpen = !whyOpen }, Modifier.testTag(REVIEW_WHY_TAG))

                // Q1: did you show up. The gap opens to 10 only while a follow-up is drawn.
                Column(verticalArrangement = Arrangement.spacedBy(if (youFollowUp != null) 10.dp else 0.dp)) {
                    RatingSegment(
                        BrandIcon.Navigation, ReviewCopy.selfQuestion(name), ReviewCopy.attendanceOptions,
                        answers.selfAttendance?.let(ReviewCopy::attendanceLabel),
                        { onSelfAttendance(attendanceOf(it)) },
                        Modifier.testTag(REVIEW_SEGMENT_SELF_TAG),
                        dangerValue = ReviewCopy.NO,
                    )
                    if (youFollowUp != null) Entrance(Motion.MISMATCH_IN) { Column(verticalArrangement = spacedBy(10.dp)) { youFollowUp() } }
                }

                // Q2: did the match show up.
                Column(verticalArrangement = Arrangement.spacedBy(if (partnerFollowUp != null) 10.dp else 0.dp)) {
                    RatingSegment(
                        BrandIcon.User, ReviewCopy.partnerQuestion(name), ReviewCopy.attendanceOptions,
                        answers.partnerAttendance?.let(ReviewCopy::attendanceLabel),
                        { onPartnerAttendance(attendanceOf(it)) },
                        Modifier.testTag(REVIEW_SEGMENT_PARTNER_TAG),
                        dangerValue = ReviewCopy.NO,
                    )
                    if (partnerFollowUp != null) Entrance(Motion.MISMATCH_IN) { Column(verticalArrangement = spacedBy(10.dp)) { partnerFollowUp() } }
                }

                if (answers.showRest) {
                    // Q3: the place. A No opens where you met instead.
                    Column(verticalArrangement = Arrangement.spacedBy(if (answers.showPlaceFollowUp) 10.dp else 0.dp)) {
                        RatingSegment(
                            BrandIcon.MapPin, ReviewCopy.placeQuestion(place), ReviewCopy.yesNoOptions,
                            answers.metPlace?.name, { onMetPlace(yesNoOf(it)) },
                            Modifier.testTag(REVIEW_SEGMENT_PLACE_TAG),
                        )
                        if (answers.showPlaceFollowUp) {
                            Entrance(Motion.MISMATCH_IN) {
                                FollowUpBlock(ReviewCopy.PLACE_FOLLOW_UP) {
                                    PlaceInput(answers.placeText, onPlaceText, Modifier.testTag(REVIEW_PLACE_INPUT_TAG))
                                }
                            }
                        }
                    }

                    // Q4: the time. A No opens the system's time picker.
                    Column(verticalArrangement = Arrangement.spacedBy(if (answers.showTimeFollowUp) 10.dp else 0.dp)) {
                        RatingSegment(
                            BrandIcon.Clock, ReviewCopy.timeQuestion(time), ReviewCopy.yesNoOptions,
                            answers.metTime?.name, { onMetTime(yesNoOf(it)) },
                            Modifier.testTag(REVIEW_SEGMENT_TIME_TAG),
                        )
                        if (answers.showTimeFollowUp) {
                            Entrance(Motion.MISMATCH_IN) {
                                FollowUpBlock(ReviewCopy.TIME_FOLLOW_UP) {
                                    TimeInput(answers.timeText, onTimeText, Modifier.testTag(REVIEW_TIME_INPUT_TAG))
                                }
                            }
                        }
                    }

                    if (answers.showVibe) VibeCard(name, answers.vibe, onVibe, Modifier.testTag(REVIEW_VIBE_TAG))

                    if (answers.showCharms) {
                        Entrance(Motion.MISMATCH_IN, Modifier.testTag(REVIEW_CHARMS_TAG)) {
                            CharmGrid(name, answers.charms, onCharm)
                        }
                    }
                }

                WhatHappensNextCard(ui.case, name, Modifier.testTag(REVIEW_NEXT_TAG))

                // The error box sits DIRECTLY above the button, inside the same block as the reference's wrapper div.
                Column {
                    if (ui.errorShown) Box(Modifier.testTag(REVIEW_ERROR_TAG)) { EndErrorBox(ReviewCopy.SEND_FAILED) }
                    val sending = ui.sendState == SendState.Sending
                    PrimaryButton(
                        label = ReviewCopy.SEND,
                        onClick = onSend,
                        modifier = Modifier
                            .testTag(REVIEW_SEND_TAG)
                            .semantics { if (sending) stateDescription = "Sending" },
                        variant = PrimaryButtonVariant.Sunset,
                        // Disabled until the review is complete; a send in flight keeps the look and ignores taps (the model).
                        enabled = ui.complete && !ui.sent,
                        leading = if (sending) ({ CheckInSpinner() }) else null,
                    )
                }

                if (!ui.complete) {
                    val hint = AnnotatedString(ReviewCopy.SEND_HINT)
                    Text(
                        hint,
                        modifier = Modifier
                            .fillMaxWidth()
                            .testTag(REVIEW_HINT_TAG)
                            .prettyWrap(hint, HintStyle.copy(textAlign = TextAlign.Center), centered = true)
                            .cssLineBox(HintStyle.lineHeight),
                        style = HintStyle.copy(textAlign = TextAlign.Center),
                    )
                }

                // So the tab bar never covers the last action.
                // Full width like the kit's div: a zero-width node reports empty bounds, which the pixel audit cannot measure.
                Spacer(Modifier.fillMaxWidth().height(80.dp).testTag(REVIEW_SPACER_TAG))
            }
        }
        Box(Modifier.testTag(REVIEW_TABBAR_TAG)) {
            TabBar(
                active = null,
                onTab = { if (it == Tab.Settings) onSettings() },
                modifier = Modifier.background(Cream),
                disabled = REVIEW_LOCKED_TABS,
                disabledHint = ReviewCopy.TAB_BAR_HINT,
            )
        }
    }
}

private fun attendanceOf(label: String): Attendance = Attendance.entries.first { ReviewCopy.attendanceLabel(it) == label }
private fun yesNoOf(label: String): YesNo = YesNo.entries.first { it.name == label }

/** This ticket's hero: the sunset badge, the headline with its underlined emphasis and the sub. */
@Composable
fun ReviewHero(modifier: Modifier = Modifier) {
    Card(
        modifier,
        fill = LilacWash,
        border = androidx.compose.foundation.BorderStroke(1.dp, Purple.copy(alpha = 0.10f)), // 1px rgba(129,42,236,0.10)
        // padding 24 18 22, plus the 1px border CSS counts inside the box.
        contentPadding = PaddingValues(start = 18.dp + 1.dp, top = 24.dp + 1.dp, end = 18.dp + 1.dp, bottom = 22.dp + 1.dp),
    ) {
        Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally) {
            Box(
                Modifier
                    .padding(bottom = 14.dp) // margin: 0 auto 14px
                    .size(60.dp)
                    .testTag(REVIEW_HERO_BADGE_TAG)
                    .pillShadows(
                        cssLinearGradientBrush(135f, SunsetStops.map { it.second }, SunsetStops.map { it.first }),
                        ShadowViolet,
                    ),
                contentAlignment = Alignment.Center,
            ) {
                // The kit's Icon draws heart-filled with fill AND stroke (the default stroke, 1.7): see Icon's note.
                Icon(BrandIcon.HeartFilled, 26.dp, tint = androidx.compose.ui.graphics.Color.White, fillAndStroke = true)
            }
            WashHeadline(
                parts = listOf(
                    ReviewCopy.HERO_BEFORE to false,
                    ReviewCopy.HERO_ITALIC to true,
                    ReviewCopy.HERO_AFTER to false,
                ),
                fontSize = 26.sp,
                // The h2 sets no line-height: `normal`, which is Lora 1.28 (css-fidelity-rules).
                lineHeight = (26 * 1.28).sp,
                letterSpacing = (-0.01).em, // the string '-0.01em': em, so -0.26 px at 26
                balance = true,
                textAlign = TextAlign.Center,
                cssLineBox = true,
            )
            val sub = buildAnnotatedString {
                append(ReviewCopy.HERO_BODY)
                withStyle(BoldInk) { append(ReviewCopy.HERO_BODY_BOLD) }
            }
            Text(
                sub,
                modifier = Modifier
                    .padding(top = 10.dp) // margin: 10px auto 0
                    .widthIn(max = 280.dp)
                    .prettyWrap(sub, BodyStyle.copy(textAlign = TextAlign.Center), centered = true)
                    .cssLineBox(BodyStyle.lineHeight),
                style = BodyStyle.copy(textAlign = TextAlign.Center),
            )
        }
    }
}

/** *Why we ask*: collapsed by default; the chevron turns over 200 ms and the body arrives with `su-mismatch-in`. */
@Composable
private fun WhyWeAsk(name: String, open: Boolean, onToggle: () -> Unit, modifier: Modifier) {
    val motion = rememberMotion()
    val turn by animateFloatAsState(
        if (open) 180f else 0f,
        tween(if (motion.enabled) Motion.REVEAL else 0, easing = ShowUpEasing), // transform 200ms on the brand curve
        label = "whyChevron",
    )
    // padding: 0, plus the 1px border CSS counts inside the box.
    Card(modifier, fill = SolidColor(Raised), contentPadding = PaddingValues(1.dp)) {
        Row(
            Modifier
                .fillMaxWidth()
                .defaultMinSize(minHeight = 44.dp)
                .clickable(role = Role.Button, onClick = onToggle)
                .semantics { stateDescription = if (open) "Expanded" else "Collapsed" }
                .padding(14.dp),
            horizontalArrangement = Arrangement.spacedBy(10.dp, Alignment.Start),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(ReviewCopy.WHY_LABEL.uppercase(), modifier = Modifier.weight(1f), style = WhyLabelStyle)
            Box(Modifier.rotate(turn)) { Icon(BrandIcon.ChevronDown, 18.dp, tint = Purple, strokeWidth = 2.2f) }
        }
        if (open) {
            Column(
                Modifier.mismatchIn(Motion.MISMATCH_IN_WHY).padding(start = 14.dp, end = 14.dp, bottom = 14.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                WhyParagraph(AnnotatedString(ReviewCopy.WHY_P1))
                WhyParagraph(
                    buildAnnotatedString {
                        withStyle(SpanStyle(fontWeight = FontWeight.Bold)) { append(ReviewCopy.WHY_P2_BOLD) }
                        append(ReviewCopy.whyP2Rest(name))
                    },
                )
                WhyParagraph(AnnotatedString(ReviewCopy.WHY_P3))
            }
        }
    }
}

@Composable
private fun WhyParagraph(text: AnnotatedString) {
    Text(text, modifier = Modifier.cssLineBox(WhyStyle.lineHeight), style = WhyStyle)
}
