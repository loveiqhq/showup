// ReviewVariant.swift
// ShowUp · which review the viewer owes, read leniently (SHOWUP-203, R5). Android's `ReviewVariant.kt`.
//
// The SERVER picks the variant (registry section 47) and the client never infers it. Review 01 builds `normal`; every
// other value, known or not, is `.unknown` here and shows nothing review-like until its own ticket builds it. An absent
// variant is nil: the date carries no review for the viewer.

import Foundation

enum ReviewVariant: Hashable, Sendable {
    case normal
    /// A section 47 value another ticket builds, or one this app has never heard of: treated as no review.
    case unknown

    static func fromWire(_ wire: String?) -> ReviewVariant? {
        guard let wire else { return nil }
        return wire == "normal" ? .normal : .unknown
    }
}

extension EndedOutcome {
    /// The review screen is owed: a `normal` variant that is not sent yet. Everything else leaves the date flow as it is.
    var reviewDue: Bool { reviewVariant == .normal && !reviewSent }
}
