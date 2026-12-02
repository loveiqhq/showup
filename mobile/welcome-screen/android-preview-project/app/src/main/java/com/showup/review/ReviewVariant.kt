/*
 * ReviewVariant.kt
 * ShowUp · which review the viewer owes, read leniently (SHOWUP-203, R5)
 *
 * The SERVER picks the variant (registry section 47) and the client never infers it. Review 01 builds `normal`; every other
 * value, known or not, is [Unknown] here and shows nothing review-like until its own ticket builds it. An absent variant
 * is null: the date carries no review for the viewer.
 */
package com.showup.review

enum class ReviewVariant {
    Normal,

    /** A section 47 value another ticket builds, or one this app has never heard of: treated as no review. */
    Unknown,
    ;

    companion object {
        fun fromWire(wire: String?): ReviewVariant? = when (wire) {
            null -> null
            "normal" -> Normal
            else -> Unknown
        }
    }
}

/** The review screen is owed: a `normal` variant that is not sent yet. Everything else leaves the date flow as it is. */
val com.showup.date.EndedOutcome.reviewDue: Boolean
    get() = reviewVariant == ReviewVariant.Normal && !reviewSent
