// WhatHappensNext.swift
// ShowUp · the "What happens next" card's logic: which case, and its lines (SHOWUP-203). Android's `WhatHappensNext.kt`.
//
// Ported from `whatHappensCase` in `screen-rating-reference.jsx`. Review 01 builds three cases; Reviews 02 to 04 add theirs
// to THIS `switch`, never a second card. No animation, no tap, no tracking: it is a function from the answers to lines.

import Foundation

enum WhatHappensCase: Equatable, Sendable { case seeAgain, noRematch, pending }

/// The reference's order, with its Review 02 cases folded into `.pending`: `youTime = No` is `self_no_show` and
/// `sheTime = No` is `partner_no_show` there, and their copy is Review 02's, so here they decide nothing yet (the card
/// shows the closing line only). REVIEW 02: give them their own cases in this function.
func whatHappensCase(_ a: ReviewAnswers) -> WhatHappensCase {
    if a.selfAttendance == .no { return .pending } // REVIEW 02: self_no_show
    if a.partnerAttendance == .no { return .pending } // REVIEW 02: partner_no_show
    if a.selfAttendance == nil || a.partnerAttendance == nil { return .pending }
    if a.vibe == 0 { return .seeAgain }
    if a.vibe == 1 || a.vibe == 2 { return .noRematch }
    return .pending
}

/// The lines above the closing line, per case. The closing line (`ReviewCopy.whatNextClosing`, bold) is always the last
/// line of the card and is not in this list. It never says whether the match chose see again: the rematch line is
/// conditional on both.
func whatHappensLines(_ kase: WhatHappensCase, name: String) -> [String] {
    switch kase {
    case .seeAgain: return [ReviewCopy.whatNextSeeAgain1, ReviewCopy.whatNextSeeAgain2(name)]
    case .noRematch: return [ReviewCopy.whatNextNoRematch(name)]
    case .pending: return []
    }
}
