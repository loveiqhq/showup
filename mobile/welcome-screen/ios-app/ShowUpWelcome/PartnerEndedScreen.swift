// PartnerEndedScreen.swift
// ShowUp · what a person sees of a date they did not end: Date 08's frames A to E (SHOWUP-217), and a date the server closed,
// Date 09's five cases (SHOWUP-218) and Date 12's three (SHOWUP-219). Android's `PartnerEndedScreen.kt`.
//
// One entry point for the route: `partnerFrame` or `closedFrame` picks the content and `ProofOutcomeScreen`, Date 07's shared
// screen, draws it (hero, rows, flexible space, one CTA; no back, no tab bar). The references are
// `screen-partner-end-reference.jsx`, `screen-auto-closed-reference.jsx` and `screen-account-gone-reference.jsx`.

import SwiftUI

/// The frame for `endCase` when the server closed the date, else Date 08's for `screen`. `reviews` is Date 06's
/// `DateEndRules.reviewsShipped` switch: false (the shipped variant) reads `Find your next date` on every CTA.
struct PartnerEndedScreen: View {
    let screen: PartnerScreen
    let name: String
    let photoURL: URL?
    /// Date 09's `{meet}`, already in the device's clock; nil drops it from the body (an older server sent none).
    var meetTime: String? = nil
    var reviews: Bool = DateEndRules.reviewsShipped
    /// Always set for `.dateTimedOut` and `.datePartnerAccountGone`: `endedRoute` reaches them only through a case.
    var endCase: EndCase? = nil
    var onProceed: () -> Void = {}

    var body: some View {
        let f = endCase.map { closedFrame($0, name: name, meetTime: meetTime, reviews: reviews) }
            ?? partnerFrame(screen, name: name, reviews: reviews)
        ProofOutcomeScreen(name: name, photoURL: photoURL, tone: f.tone, title: f.title, bodyText: f.body, rows: f.rows,
                           cta: f.cta, onCta: onProceed, badgeIcon: f.badge, ctaIcon: f.ctaIcon, heroPadH: f.heroPadH)
    }
}
