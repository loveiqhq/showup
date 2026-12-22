/*
 * CancelCopy.kt
 * ShowUp · Date 07's strings, exactly the ticket's (SHOWUP-214, rebuilding 198's)
 *
 * `%s` is the match's first name, always the live value: no pronoun stands in for it. The runs the reference draws as
 * `<strong>` / `<em>` are split into [Run]s here so a screen styles them without re-typing a word; [plain] is the
 * string with the marks removed, which `audit/verify-cancel.py` compares with the ticket.
 *
 * RETIRED with the penalty guard (R2): the cost box and its `{drop}`, `Change location`, the in-sheet "requested"
 * line, `Don't cancel my date`, `Cancel anyway`, `Message {name} instead` and the old partner-cancelled screen.
 */
package com.showup.date.cancel

/** How a run of copy is drawn. */
enum class RunStyle { Plain, Bold }

/** One styled stretch of a string. */
data class Run(val text: String, val style: RunStyle = RunStyle.Plain)

private fun p(text: String) = Run(text)
private fun b(text: String) = Run(text, RunStyle.Bold)

/** The string a list of runs reads as. */
fun plain(runs: List<Run>): String = runs.joinToString("") { it.text }

object CancelCopy {
    /** The sheet's pane title for a screen reader: the button it ends on. */
    const val SHEET_LABEL = "Cancel my date"

    // ① the portrait
    const val COUNTING = "%s is counting on you."

    // ② title and body
    const val TITLE_LEAD = "Cancel "
    const val TITLE_ITALIC = "your date?"
    /** ① The pill's `{day}` for an evening date today, as the ticket's example `Tonight · 19:00 · Cafe Krone` has it. */
    const val TONIGHT = "Tonight"
    fun body(name: String): List<Run> = listOf(
        // The reference sets "you" in <em>; plain here, as CLAUDE.md never uses Manrope italics (Esma, 21 Dec 2026).
        p("$name cleared the evening and is looking forward to meeting you. Cancelling lands on $name's side of the screen."),
    )

    // ③ the three reasons, in order
    val REASONS: List<List<Run>> = listOf(
        listOf(p("Almost every date leaves you "), b("glad you went"), p(". The hard part is only the front door.")),
        listOf(p("%s chose you out of everyone. That's rare — showing up honours it.")),
        listOf(p("You'll go to sleep "), b("proud you stayed real"), p(" and kept your word.")),
    )

    /** The reasons with the name put in. */
    fun reasons(name: String): List<List<Run>> = REASONS.map { runs -> runs.map { it.copy(text = it.text.format(name)) } }

    // ④ ⑤ the solution box
    const val SOLUTION_TITLE = "Sometimes life happens — find a solution with %s!"
    const val SOLUTION_BODY = "Would a later time work? Request it — if %s agrees, your date goes ahead."
    const val CHANGE_TIME = "Change meet time"
    const val TALK_FIRST = "Talk to %s first — if you both agree, it won't count for either of you."
    const val MESSAGE = "Message %s"

    // ⑥ what it counts
    const val COUNTS = "Counts as one of your last 5 dates, not confirmed."

    // ⑦ the message
    const val NOTE_LABEL = "Tell %s why"
    const val NOTE_HELPER = "Required, at least 20 characters. %s sees this message with your cancellation."
    const val NOTE_PLACEHOLDER = "Explain why and say sorry to %s…"

    /** The counter: the raw length over the cap. */
    fun counter(n: Int) = "$n/300" // the ticket's cap, written out so the verifier reads the string whole (NOTE_MAX is the same number)

    // ⑧ ⑨ the buttons and the warning
    const val KEEP = "Keep my date"
    const val CONFIRM = "Cancel my date"
    const val WARNING = "This can't be undone — your date is off and you and %s won't see each other in Search again."

    // ⑩ E
    const val CANCEL_FAILED = "Couldn't cancel the date. Check your connection and try again."

    // ⑪ F · what the canceller sees
    const val F_TITLE_LEAD = "Date "
    const val F_TITLE_ITALIC = "cancelled"
    const val F_BODY = "We've let %s know and shown %s your message."

    // ⑫ G and H · what the person cancelled on sees
    const val GH_TITLE_LEAD = "%s "
    const val GH_TITLE_ITALIC = "had to cancel"
    const val G_BODY = "You made room in your day and were ready to show up."
    const val H_BODY = "You were already at the meeting point."
    const val QUOTE_LABEL = "%s's message"
    const val QUOTE = "“%s”"

    // the shared rows (`proofRow`)
    val ROW_NOT_CONFIRMED: List<Run> = listOf(p("Counts as "), b("1 of your last 5 dates, not confirmed."))
    const val ROW_NEVER_AGAIN = "You and %s won't see each other in Search again."
    val ROW_SEARCH_OPEN: List<Run> = listOf(b("Search is open again."))
    val ROW_CONFIRMED: List<Run> = listOf(p("Your I'm here stays — "), b("this date counts as confirmed for you."))
    val ROW_DOESNT_COUNT: List<Run> = listOf(b("This date doesn't count for you."))

    /** The CTA of F, G and H. */
    const val FIND_NEXT = "Find your next date"

    // the numbers the rules name (the ticket's, the server's)
    const val NOTE_MIN = 20
    const val NOTE_MAX = 300

    /** The counter turns to the danger ink from here. */
    const val NOTE_WARN_FROM = 280
}
