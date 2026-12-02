/*
 * ReviewAnswers.kt
 * ShowUp · Review 01's answers and the rules over them (SHOWUP-203)
 *
 * Pure: no UI, no clock, no network. Ported from `screen-rating-reference.jsx` for the branches Review 01 builds:
 * `complete`, the shown-block flags (`selfNo`, `showRest`, `showCharms`) and the follow-up removal the ticket asks
 * for ("changing an answer removes the follow-ups it no longer asks for and clears their answers").
 *
 * LATE AND NO ARE STORED AS GIVEN. What opens under them (how late, the heads-up question, the waiting branch) is
 * Review 02's; the slots are the `REVIEW 02` markers below and nothing is built in them. Until then a Late or a No
 * is a complete answer by itself, exactly as the server (`review-rules.ts`) accepts it.
 */
package com.showup.review

import com.showup.api.generated.model.CharmId
import com.showup.api.generated.model.ReviewAttendance
import com.showup.api.generated.model.ReviewVibe
import com.showup.api.generated.model.SubmitReviewDto

/** Registry section 48 `attendance`. */
enum class Attendance(val wire: String) { OnTime("on_time"), Late("late"), No("no") }

/** A Yes / No question; an unanswered one is null in [ReviewAnswers]. */
enum class YesNo { Yes, No }

/** The most a "where did you meet" answer may hold: the server's `MAX_PLACE_TEXT`. */
const val MAX_PLACE_TEXT = 200

/** The time picker's value. The server refuses anything else, so the client never calls another shape an answer. */
private val HH_MM = Regex("^([01]\\d|2[0-3]):[0-5]\\d$")

/** Registry section 50 `review_vibe`, by the row's index on the card: 0 see again, 1 no spark, 2 not my vibe. */
private val VIBE_WIRE = listOf("see_again", "no_spark", "not_my_vibe")

/** Row 1 and row 2 of the vibe card open the charms; row 3 closes and clears them. */
private fun charmsOpenFor(vibe: Int?) = vibe == 0 || vibe == 1

/**
 * What the person has answered so far. Immutable: every change goes through a `with...` function, which also applies
 * the reset rules, so a state that holds a hidden answer cannot be built from the screen.
 */
data class ReviewAnswers(
    val selfAttendance: Attendance? = null,
    val partnerAttendance: Attendance? = null,
    val metPlace: YesNo? = null,
    val placeText: String = "",
    val metTime: YesNo? = null,
    /** HH:mm from the OS time picker; empty is unanswered. */
    val timeText: String = "",
    /** 0, 1 or 2 (the card's rows); null is nothing chosen yet. */
    val vibe: Int? = null,
    /** §51 charm ids. */
    val charms: Set<String> = emptySet(),
) {
    /** The reference's `selfNo`: you were not there, so nothing about the meeting is asked. */
    val selfNo: Boolean get() = selfAttendance == Attendance.No

    /**
     * Place, time, vibe and charms are asked only when NEITHER person answered No: `selfNo` hides them and a No for
     * the partner is Review 02's waiting branch, which hides them too (`showNoShow`). Late still asks them. This is
     * the server's `shownQuestions`; the two must not disagree.
     */
    val showRest: Boolean get() = selfAttendance != Attendance.No && partnerAttendance != Attendance.No

    val showPlaceFollowUp: Boolean get() = showRest && metPlace == YesNo.No
    val showTimeFollowUp: Boolean get() = showRest && metTime == YesNo.No

    /** `showVibe` (the claimed-discomfort variant that hides it is Review 03's). */
    val showVibe: Boolean get() = showRest

    /** `showCharms`: after row 1 or 2 only. */
    val showCharms: Boolean get() = showVibe && charmsOpenFor(vibe)

    // REVIEW 02: the follow-ups under Late and No (how late, the heads-up question) open here, in place.
}

/**
 * The Send review rule: every SHOWN question answered, follow-ups included. Charms never block it.
 * Reference lines (`complete`): both attendance answered; `selfNo` is complete; a place `No` needs non-blank text; a
 * time `No` needs a time; the vibe is answered. A partner `No` is the waiting branch (Review 02), where this ticket
 * asks nothing more, so it is complete on the two attendance answers, as the server accepts it.
 */
fun complete(a: ReviewAnswers): Boolean {
    if (a.selfAttendance == null || a.partnerAttendance == null) return false
    if (a.selfNo) return true
    // REVIEW 02: the waiting branch's questions join here.
    if (a.partnerAttendance == Attendance.No) return true
    val place = a.metPlace != null && (a.metPlace != YesNo.No || a.placeText.trim().isNotEmpty())
    val time = a.metTime != null && (a.metTime != YesNo.No || HH_MM.matches(a.timeText))
    return place && time && a.vibe != null
}

/** At most [max] UTF-16 units, never ending between the two halves of a surrogate pair (the server counts what it receives). */
internal fun String.cutAtCodePoint(max: Int): String {
    if (length <= max) return this
    val end = if (Character.isHighSurrogate(this[max - 1])) max - 1 else max
    return substring(0, end)
}

/** Everything the shown block no longer asks goes, with its answers. */
private fun ReviewAnswers.withoutHiddenBlocks(): ReviewAnswers {
    var next = this
    if (!showRest) {
        next = next.copy(metPlace = null, placeText = "", metTime = null, timeText = "", vibe = null, charms = emptySet())
    } else {
        if (metPlace != YesNo.No) next = next.copy(placeText = "")
        if (metTime != YesNo.No) next = next.copy(timeText = "")
        if (!charmsOpenFor(vibe)) next = next.copy(charms = emptySet())
    }
    return next
}

fun ReviewAnswers.withSelfAttendance(value: Attendance): ReviewAnswers =
    copy(selfAttendance = value).withoutHiddenBlocks()

fun ReviewAnswers.withPartnerAttendance(value: Attendance): ReviewAnswers =
    copy(partnerAttendance = value).withoutHiddenBlocks()

/** Ignored while the block is hidden: an answer the screen did not ask is never stored. */
fun ReviewAnswers.withMetPlace(value: YesNo): ReviewAnswers =
    if (!showRest) this else copy(metPlace = value).withoutHiddenBlocks()

fun ReviewAnswers.withPlaceText(value: String): ReviewAnswers =
    if (!showPlaceFollowUp) this else copy(placeText = value.cutAtCodePoint(MAX_PLACE_TEXT))

fun ReviewAnswers.withMetTime(value: YesNo): ReviewAnswers =
    if (!showRest) this else copy(metTime = value).withoutHiddenBlocks()

fun ReviewAnswers.withTimeText(value: String): ReviewAnswers =
    if (!showTimeFollowUp) this else copy(timeText = value)

/** Row 3 clears the charms; a row outside 0..2 is not a row. */
fun ReviewAnswers.withVibe(row: Int): ReviewAnswers =
    if (!showVibe || row !in VIBE_WIRE.indices) this else copy(vibe = row).withoutHiddenBlocks()

/** Tap toggles. A charm is a gift after row 1 or 2 only, and only a §51 id is one. */
fun ReviewAnswers.withCharmToggled(id: String): ReviewAnswers {
    if (!showCharms || id !in ReviewCopy.charmIds) return this
    return copy(charms = if (id in charms) charms - id else charms + id)
}

/**
 * The body of `POST /dates/:id/review`: the SHOWN answers only, in the server's camelCase, an unasked key omitted (never
 * null, never false). Null when the answers are not [complete]: an incomplete body is a 400 and is never built.
 * The place is trimmed as the server trims it; the charms go in the §51 order the screen shows them.
 */
fun toSubmitBody(a: ReviewAnswers): SubmitReviewDto? {
    if (!complete(a)) return null
    val self = a.selfAttendance ?: return null
    val partner = a.partnerAttendance ?: return null

    fun attendance(x: Attendance) = ReviewAttendance.entries.first { it.value == x.wire }
    if (!a.showRest) return SubmitReviewDto(partnerAttendance = attendance(partner), selfAttendance = attendance(self))
    val vibe = a.vibe?.let { row -> ReviewVibe.entries.first { it.value == VIBE_WIRE[row] } }
    val charms = if (a.showCharms) {
        ReviewCopy.charmIds.filter { it in a.charms }.map { id -> CharmId.entries.first { it.value == id } }
    } else {
        emptyList()
    }
    return SubmitReviewDto(
        partnerAttendance = attendance(partner),
        selfAttendance = attendance(self),
        metAtPlace = a.metPlace == YesNo.Yes,
        metAtTime = a.metTime == YesNo.Yes,
        metPlaceText = if (a.showPlaceFollowUp) a.placeText.trim() else null,
        metTime = if (a.showTimeFollowUp) a.timeText else null,
        vibe = vibe,
        charmIds = charms.ifEmpty { null },
    )
}
