/*
 * PartnerEndedCopy.kt
 * ShowUp · Date 08's strings, exactly the ticket's `## Copy` (SHOWUP-217, the 14 Dec 2026 rebuild), and Date 09's
 *
 * `{name}` is the other person's first name, the live value. The apostrophes are the ticket's own, straight, and are
 * not normalised. A headline is a list of parts, the `true` one italic with the orange wash. The runs the reference
 * draws as `<strong>` are split into [Run]s so a screen styles them without re-typing a word;
 * `audit/verify-partner-end.py` compares the plain strings with the ticket. Rows the three shared frames take from
 * Date 07 (`notConfirmed`, `searchOpen`, `confirmed`) are [com.showup.date.proof.ProofRows]'.
 */
package com.showup.date.partnerend

import com.showup.date.cancel.Run
import com.showup.date.cancel.RunStyle

private fun p(text: String) = Run(text)
private fun b(text: String) = Run(text, RunStyle.Bold)

object PartnerEndedCopy {
    /** C, D and E's CTA once flow 10 ships. */
    const val CTA = "Proceed to review"

    /** Every CTA until flow 10 ships, and A and B's always. */
    const val CTA_SEARCH = "Find your next date"

    // Frame A: {name} ended the date, you never tapped I'm here
    fun aTitle(name: String): List<Pair<String, Boolean>> = listOf("$name " to false, "ended" to true, " the date" to false)
    const val A_BODY = "You didn't tap I'm here, so this date counts as not confirmed."

    // Frame B: you didn't find each other
    fun bTitle(name: String): List<Pair<String, Boolean>> =
        listOf("$name ended the date — you " to false, "didn't find each other" to true)
    const val B_BODY = "You were both at the meeting point."

    // Frame C: {name} ended the date, stating you both have met
    fun cTitle(name: String): List<Pair<String, Boolean>> = listOf("$name ended the date, stating " to false, "you both have met" to true)
    const val C_BODY = "Your date counts as confirmed — thank you for showing up."

    // Frame D: {name} confirmed you were there
    fun dTitle(name: String): List<Pair<String, Boolean>> = listOf("$name confirmed " to false, "you were there" to true)
    fun dBody(name: String): String = "$name ended the date. Your date counts as confirmed — thank you for showing up."

    /** C and D's two review rows, replaced by `Search is open again.` until flow 10 ships. */
    val ROW_REVIEW: List<Run> = listOf(b("Head into the review"), p(" and tell us how it went — it takes a minute."))
    val ROW_AFTER_REVIEW: List<Run> = listOf(p("Once the review is done, you're free to "), b("search for your next date."))

    // Frame E: {name} didn't feel comfortable
    fun eTitle(name: String): List<Pair<String, Boolean>> =
        listOf("$name " to false, "didn't feel comfortable" to true, " and ended the date." to false)
    fun eBody(name: String): String = "The date is now closed. You and $name won't match again."
    val E_ROW_RESPECT: List<Run> = listOf(
        b("Respect is non-negotiable"), p(" at Show Up. Behaviour that leaves someone feeling "), b("uncomfortable"),
        p(" is not accepted here."),
    )
    val E_ROW_ONE_SIDE: List<Run> = listOf(
        p("So far we only have "), b("one side of the story."), p(" In the next step, tell us "),
        b("what happened from your point of view."),
    )
    val E_ROW_REVIEW_EVERY: List<Run> = listOf(p("We "), b("review every report"), p(" and "), b("act on it where it's needed."))

    // D · Your date has ended (Date 09, SHOWUP-200; its own layout, untouched by the 14 Dec rebuild)
    const val D9_HEADLINE_LEAD = "Your date has "
    const val D9_HEADLINE_ITALIC = "ended."

    /** `time` is the meet time already formatted for the device's clock (see [meetClock]). */
    fun d9Sub(name: String, time: String): String = "We closed your date with $name automatically, 2 hours after the meet time ($time)."

    /** An older server sends no meet time: the ticket's parenthesis goes with it (`%s` is the name). */
    const val D9_SUB_NO_TIME = "We closed your date with %s automatically, 2 hours after the meet time."

    val D9_ROWS: List<List<Run>> = listOf(
        listOf(p("If you met, we hope you had a great time. "), b("Either way, tell us how it went in the review.")),
        listOf(p("Once the review is done, you're free to "), b("search for your next date.")),
    )
}
