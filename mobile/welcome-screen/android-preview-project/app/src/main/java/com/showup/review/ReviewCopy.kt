/*
 * ReviewCopy.kt
 * ShowUp · every string of Review 01's `## Copy — final strings` (SHOWUP-203)
 *
 * Verbatim from the ticket. `{name}` is the match's first name, `{place}` the latest agreed place name and `{time}` the
 * latest agreed meet time in the device's 12 h / 24 h setting (the host formats it with `meetClock`). NEVER A PRONOUN:
 * `she`, `he`, `her` and `his` are banned as whole words (`they` and `them` are allowed, 23 Nov 2026), so a name is
 * repeated or the sentence rewritten. A checker (Task 9) pins the strings against the ticket; the unit test pins the rule.
 *
 * The em dash and the middle dot are the literal characters in DASH and DOT below; ReviewCopyAndCaseTest pins their code
 * points (`the em dash is U+2014 and the middle dot is U+00B7 wherever the ticket uses them`), so a file-encoding slip fails a test instead of changing a string.
 */
package com.showup.review

/** One of the 16 charms, in the §51 order the grid shows them. [icon] is the reference's icon name; [tinted] is Green flag's green. */
data class Charm(val id: String, val label: String, val icon: String, val tinted: Boolean = false)

/** One row of the vibe card. [icon] is the reference's icon name. */
data class VibeRow(val title: String, val sub: String, val icon: String)

object ReviewCopy {
    private const val DASH = "—"
    private const val DOT = "·"

    const val HEADER = "Review your date"

    // Hero: `You're amazing for *showing up*.` then the body with a bold run.
    const val HERO_BEFORE = "You're amazing for "
    const val HERO_ITALIC = "showing up"
    const val HERO_AFTER = "."
    const val HERO_BODY = "Every real-life meeting is a step toward finding what you're looking for. "
    const val HERO_BODY_BOLD = "Thank you for being real."

    // Why we ask (collapsed by default): three paragraphs, the second opens with a bold run.
    const val WHY_LABEL = "Why we ask"
    const val WHY_P1 =
        "We use your feedback to make sure only reliable and honest people remain in our app. " +
            "Your feedback can impact the Show-up Rate of your date $DASH please provide honest answers. " +
            "Your responses stay private."
    const val WHY_P2_BOLD = "How your Show-up Rate changes."
    fun whyP2Rest(name: String) =
        " When you both confirm you attended, your Show-up Rate goes up. " +
            "If your answers don't match, we check your Check-In at the meeting place and whether you reached out to $name in Chat before the date. " +
            "We never read your messages. " +
            "It can go down if you didn't attend, didn't reach out and didn't explain what happened. " +
            "Reaching out gives $name the chance to use the time differently $DASH it's simply a matter of respect."
    const val WHY_P3 =
        "We also use your answers to fine-tune our meeting time and location suggestions $DASH so every future date starts somewhere that just works. " +
            "It's all part of keeping the experience effortless and making dating as simple as possible."

    // The questions.
    fun selfQuestion(name: String) = "Did you show up to $name?"
    fun partnerQuestion(name: String) = "Did $name show up?"
    fun placeQuestion(place: String) = "Did you meet at $place?"
    const val PLACE_FOLLOW_UP = "Where did you meet?"
    const val PLACE_PLACEHOLDER = "Enter location name"
    fun timeQuestion(time: String) = "Did you meet at $time?"
    const val TIME_FOLLOW_UP = "When did you meet?"
    fun vibeQuestion(name: String) = "How was your time with $name?"

    const val ON_TIME = "On time"
    const val LATE = "Late"
    const val NO = "No"
    const val YES = "Yes"

    /** The attendance segment's options, in order. */
    val attendanceOptions = listOf(ON_TIME, LATE, NO)
    val yesNoOptions = listOf(YES, NO)

    fun attendanceLabel(a: Attendance) = when (a) {
        Attendance.OnTime -> ON_TIME
        Attendance.Late -> LATE
        Attendance.No -> NO
    }

    fun vibeRows(name: String) = listOf(
        VibeRow("I'd love to see $name again", "Positive impact: You can match again in the future.", "sparkles"),
        VibeRow("A nice meeting, but no spark", "Positive impact $DOT no rematch with this person", "sun"),
        VibeRow("Not quite my vibe", "No impact $DOT no rematch", "compass"),
    )

    // Charms.
    fun charmTitle(name: String) = "Send $name a charm?"
    fun charmSub(name: String) = "$name can add them to their profile. Pick as many as fit."

    /** Registry section 51 `charm_id`, ids and icon names as in the reference, labels as in `enums.json`. */
    val charms = listOf(
        Charm("spark", "Spark", "zap"),
        Charm("butterflies", "Butterflies", "butterfly"),
        Charm("greenflag", "Green flag", "flag", tinted = true),
        Charm("laugh", "Made me laugh", "smile"),
        Charm("listener", "Great listener", "ear"),
        Charm("vibes", "Good vibes", "sun"),
        Charm("safe", "Felt safe", "shield-check"),
        Charm("curious", "Curious mind", "lightbulb"),
        Charm("easytalk", "Easy to talk to", "message-circle"),
        Charm("seen", "Made me feel seen", "eye"),
        Charm("connection", "Felt a connection", "sparkles"),
        Charm("kind", "Genuinely kind", "gift"),
        Charm("energy", "Great energy", "flame"),
        Charm("easygoing", "Easygoing", "coffee"),
        Charm("romantic", "Felt romantic", "heart"),
        Charm("confident", "Confident", "star"),
    )
    val charmIds: List<String> = charms.map { it.id }

    // What happens next.
    const val WHAT_NEXT_LABEL = "What happens next"
    const val WHAT_NEXT_CLOSING = "Send your review. Then check your Show-up Rate, and Search reopens."
    const val WHAT_NEXT_SEE_AGAIN_1 = "We're happy to hear you had a great time. Tell your friends about Show Up."
    fun whatNextSeeAgain2(name: String) = "You and $name can match again if $name would also love to see you again."
    fun whatNextNoRematch(name: String) = "You and $name will not match again."

    // The button, its hint and the failure.
    const val SEND = "Send review"
    const val SEND_HINT = "Answer every question above to send your review."
    const val SEND_FAILED = "Couldn't send your review. Check your connection and try again."
    const val TAB_BAR_HINT = "Search reopens after your review and your Show-up Rate."

    /** Every string this object holds for [name], [place] and [time], for the no-pronoun rule. */
    fun allStrings(name: String, place: String, time: String): List<String> = buildList {
        addAll(
            listOf(
                HEADER, HERO_BEFORE, HERO_ITALIC, HERO_AFTER, HERO_BODY, HERO_BODY_BOLD, WHY_LABEL, WHY_P1, WHY_P2_BOLD,
                whyP2Rest(name), WHY_P3, selfQuestion(name), partnerQuestion(name), placeQuestion(place), PLACE_FOLLOW_UP,
                PLACE_PLACEHOLDER, timeQuestion(time), TIME_FOLLOW_UP, vibeQuestion(name), charmTitle(name), charmSub(name),
                WHAT_NEXT_LABEL, WHAT_NEXT_CLOSING, WHAT_NEXT_SEE_AGAIN_1, whatNextSeeAgain2(name), whatNextNoRematch(name),
                SEND, SEND_HINT, SEND_FAILED, TAB_BAR_HINT,
            ),
        )
        addAll(attendanceOptions)
        addAll(yesNoOptions)
        vibeRows(name).forEach { add(it.title); add(it.sub) }
        charms.forEach { add(it.label) }
    }
}
