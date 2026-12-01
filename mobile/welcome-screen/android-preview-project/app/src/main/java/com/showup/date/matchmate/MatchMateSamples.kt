/*
 * MatchMateSamples.kt
 * ShowUp · the ice-breaker seed as an in-code sample, for previews, the States frames and tests (SHOWUP-201)
 *
 * The 40 English questions of `design_handoff_showup/date/ice-breakers.json`, as the server would
 * return them. Never shipped as content: the app shows what `GET /ice-breakers` returns.
 */
package com.showup.date.matchmate

import androidx.compose.foundation.ScrollState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import com.showup.change.ChangeSamples
import com.showup.date.DATE_MATCH_MATE_TAG
import com.showup.date.DateSamples
import com.showup.date.DateScreen
import com.showup.date.DateUi

object MatchMateSamples {
    val ALL: List<IceBreaker> = listOf(
        IceBreaker("ib_001", "What was the best part of your week so far?"),
        IceBreaker("ib_002", "What's the last thing that made you laugh out loud?"),
        IceBreaker("ib_003", "What's something small that instantly makes your day better?"),
        IceBreaker("ib_004", "If tomorrow were completely free, how would you spend it?"),
        IceBreaker("ib_005", "What's your favourite way to spend a Sunday?"),
        IceBreaker("ib_006", "What's a recent small win you're quietly proud of?"),
        IceBreaker("ib_007", "What would your friends say you're the best at?"),
        IceBreaker("ib_008", "What's something you're weirdly good at?"),
        IceBreaker("ib_009", "What's the most useless talent you have?"),
        IceBreaker("ib_010", "What song do you know every single word of?"),
        IceBreaker("ib_011", "What's your go-to comfort food?"),
        IceBreaker("ib_012", "What's the best concert, show or match you've ever been to?"),
        IceBreaker("ib_013", "Dogs, cats, or neither — and what's the story?"),
        IceBreaker("ib_014", "What were you obsessed with when you were ten?"),
        IceBreaker("ib_015", "What job did you want when you were little?"),
        IceBreaker("ib_016", "What's a food you hated as a kid but love now?"),
        IceBreaker("ib_017", "What's the most spontaneous thing you've ever done?"),
        IceBreaker("ib_018", "When were you last really lucky? What happened?"),
        IceBreaker("ib_019", "What's a skill you'd love to have without having to practise?"),
        IceBreaker("ib_020", "Which fictional world would you move to, if you could?"),
        IceBreaker("ib_021", "What's the best trip you've ever taken?"),
        IceBreaker("ib_022", "If flights were free, where would you go next?"),
        IceBreaker("ib_023", "Where in this city would you take a friend who's visiting?"),
        IceBreaker("ib_024", "If you could only order one thing here for the rest of the year, what would it be?"),
        IceBreaker("ib_025", "What's the best thing you've ever bought for under €20?"),
        IceBreaker("ib_026", "What's a hobby you'd love to try but haven't yet?"),
        IceBreaker("ib_027", "What's the nicest compliment you've ever received?"),
        IceBreaker("ib_028", "What's a small kindness someone did for you that you still remember?"),
        IceBreaker("ib_029", "What does a really good day look like for you?"),
        IceBreaker("ib_030", "When do you feel most like yourself?"),
        IceBreaker("ib_031", "What are you looking forward to this year?"),
        IceBreaker("ib_032", "What's something you're learning at the moment?"),
        IceBreaker("ib_033", "What's a risk you're glad you took?"),
        IceBreaker("ib_034", "What's the best advice anyone has given you?"),
        IceBreaker("ib_035", "Who always manages to make you laugh?"),
        IceBreaker("ib_036", "What are you proud of that you rarely talk about?"),
        IceBreaker("ib_037", "What's a tradition you love?"),
        IceBreaker("ib_038", "What's a place that feels like home to you?"),
        IceBreaker("ib_039", "What would make this year a good one for you?"),
        IceBreaker("ib_040", "What's something you'd happily talk about for hours?"),
    )

    /** The longest question of the seed: the one that makes the panel grow at 320 wide. */
    val LONGEST: IceBreaker = ALL.first { it.id == "ib_024" }

    /** A one-line question, which keeps the panel at its 86 minimum. */
    val SHORT: IceBreaker = ALL.minBy { it.text.length }

    /**
     * The Date screen with the card in its slot, scrolled to the end so the card and Cancel this date are both in
     * view: the picture a States row and the evidence show. [scroll] is the harness's, or this frame's own.
     */
    @Composable
    fun dateFrame(question: String?, scroll: ScrollState? = null) {
        val state = scroll ?: remember { ScrollState(0) }
        // Follows maxValue: the pinned footer is measured after the first layout and lengthens the scroll.
        LaunchedEffect(state.maxValue) { state.scrollTo(state.maxValue) }
        DateScreen(
            DateUi(ChangeSamples.DATE.copy(coordinateOpen = true, chatTutorialSeen = true, endsEnabled = true), DateSamples.B_NOW, loading = false),
            ChangeSamples.ZONE,
            scroll = state,
            matchMate = { question?.let { MatchMateCard(it, onNext = {}, modifier = Modifier.testTag(DATE_MATCH_MATE_TAG)) } },
        )
    }
}
