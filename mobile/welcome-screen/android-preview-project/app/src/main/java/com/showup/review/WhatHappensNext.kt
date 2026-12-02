/*
 * WhatHappensNext.kt
 * ShowUp · the "What happens next" card's logic: which case, and its lines (SHOWUP-203)
 *
 * Ported from `whatHappensCase` in `screen-rating-reference.jsx`. Review 01 builds three cases; Reviews 02 to 04 add theirs
 * to THIS `when`, never a second card. No animation, no tap, no tracking: it is a function from the answers to lines.
 */
package com.showup.review

enum class WhatHappensCase { SeeAgain, NoRematch, Pending }

/**
 * The reference's order, with its Review 02 cases folded into [WhatHappensCase.Pending]: `youTime = No` is `self_no_show`
 * and `sheTime = No` is `partner_no_show` there, and their copy is Review 02's, so here they decide nothing yet (the card
 * shows the closing line only). REVIEW 02: give them their own cases in this `when`.
 */
fun whatHappensCase(a: ReviewAnswers): WhatHappensCase = when {
    a.selfAttendance == Attendance.No -> WhatHappensCase.Pending // REVIEW 02: self_no_show
    a.partnerAttendance == Attendance.No -> WhatHappensCase.Pending // REVIEW 02: partner_no_show
    a.selfAttendance == null || a.partnerAttendance == null -> WhatHappensCase.Pending
    a.vibe == 0 -> WhatHappensCase.SeeAgain
    a.vibe == 1 || a.vibe == 2 -> WhatHappensCase.NoRematch
    else -> WhatHappensCase.Pending
}

/**
 * The lines above the closing line, per case. The closing line ([ReviewCopy.WHAT_NEXT_CLOSING], bold) is always the last
 * line of the card and is not in this list, so a screen draws these, then the closing line. It never says whether the match
 * chose see again: the rematch line is conditional on both.
 */
fun lines(case: WhatHappensCase, name: String): List<String> = when (case) {
    WhatHappensCase.SeeAgain -> listOf(ReviewCopy.WHAT_NEXT_SEE_AGAIN_1, ReviewCopy.whatNextSeeAgain2(name))
    WhatHappensCase.NoRematch -> listOf(ReviewCopy.whatNextNoRematch(name))
    WhatHappensCase.Pending -> emptyList()
}
