/*
 * ImHereRules.kt
 * ShowUp · I'm here's plain rules and its one state, in the app's own types (SHOWUP-211, Date 03)
 *
 * Pure: every value here is a number from the ticket, the reference (`screen-imhere-reference.jsx`) or the
 * proof rules §4–§5, and every function is tested with no screen. The checks that decide whether an I'm here
 * counts (50 m, the window, the 60 s clock rule) live on the SERVER; the app only enables the bar on its own
 * clock and sends what it read. iOS's `ImHereRules.swift` is the twin.
 */
package com.showup.imhere

import com.showup.date.ActiveDate
import java.time.Instant
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.util.Locale

// ── the numbers ──────────────────────────────────────────────────────────────────────────────

/** The window opens this many minutes before the latest agreed meet time (proof rules §4) ... */
const val OPENS_MINUTES_BEFORE = 10L

/**
 * The date ends this many minutes after the latest agreed meet time (Date 09's +2 h close; the server refuses every
 * I'm here call from then on, and the code expires). Until the close ships, nothing in the app may offer what the
 * server now refuses.
 */
const val DATE_ENDS_MINUTES_AFTER = 120L

/** From the date's end on (the server's rule is `now < meet + 2 h`, so the instant itself is over). */
fun dateOver(meetAt: Instant, now: Instant): Boolean = !now.isBefore(meetAt.plusSeconds(DATE_ENDS_MINUTES_AFTER * 60))

/** ... and closes this many minutes after it. Scan and "{name} is here" stay possible after it, until the date ends. */
const val CLOSES_MINUTES_AFTER = 30L

/**
 * The worst reported accuracy an I'm here fix may have, in metres (Date 03 addendum 1, A3). A fix worse than this is
 * "We couldn't find your location" (E), never "too far": it cannot say where the person is. Exactly 100 is allowed, and
 * a fix that reports no accuracy is allowed. The server applies the same rule (409 `inaccurate`).
 */
const val ACCURACY_LIMIT_METRES = 100

/** [accuracyM] is worse than [ACCURACY_LIMIT_METRES]: strictly more, null never. */
fun tooInaccurate(accuracyM: Double?): Boolean =
    accuracyM != null && (!accuracyM.isFinite() || accuracyM < 0 || accuracyM > ACCURACY_LIMIT_METRES)

/** How far from the meeting point an I'm here may be. Measured on the server only; the app never shows a distance. */
const val REACH_METRES = 50

/**
 * A phone clock further than this from the server's is ignored and the server's time decides (8 Dec 2026). The app
 * sends its clock with every tap; it does not apply this rule itself.
 */
const val CLIENT_CLOCK_TOLERANCE_MS = 60_000L

/** While the Date screen or one of its I'm here overlays is open, the date is read again this often (D1). */
const val IM_HERE_REFRESH_MS = 5_000L

/** How long one location read may take before the person sees E (R14). */
const val LOCATION_FIX_TIMEOUT_MS = 10_000L

/** The oldest a location fix may be (R14): a cached answer is not where the person is now. */
const val MAX_FIX_AGE_MS = 30_000L

/** The longest code the server reads (`ImHereScanDto.code`, maxLength): anything longer is not ours, and is P at once. */
const val MAX_CODE_LENGTH = 4096

/** The Q-once slot's key prefix (R10): `su.imhere.q.<dateId>`, one per person per date on a device. */
const val BOTH_HERE_SLOT_PREFIX = "su.imhere.q."

/** The slot that remembers Q was shown for [dateId] on this device. */
fun bothHereSlot(dateId: String): String = BOTH_HERE_SLOT_PREFIX + dateId

// ── the registry's value sets (enums.json 1.4.44) ────────────────────────────────────────────

/**
 * §41 `arrival_entry`: where the tap started. `wrapup` is RETIRED (End date now needs your own I'm here, so it never
 * starts one) and has no constant here, so nothing can send it.
 */
enum class ImHereEntry(val wire: String) {
    /** The I'm here bar. */
    DateScreen("date_screen"),

    /** I'm here on the other person's "{name} is here" card (frame N). */
    CoordinateCard("coordinate_card"),

    /** The chat's I arrived chip (Date 02 wires it). */
    ChatChip("chat_chip"),

    /** Report a problem → "Tap I'm here first" (Date 06 wires it). */
    Report("report"),
}

/** §53 `arrival_fail_reason`: why an attempt stored nothing. Never a distance. */
enum class ImHereFailReason(val wire: String) {
    NoFix("no_fix"),
    TooFar("too_far"),
    NotSaved("not_saved"),
    ScanFailed("scan_failed"),
    /** Precise location is off (Date 03 addendum 1, registry 1.4.49); sent by the approximate-location sheet. */
    Approximate("approximate"),
}

/** §54 `arrival_code_reason`: why the viewer's code is shown. */
enum class ImHereCodeReason(val wire: String) {
    /** H: after your own I'm here, confirmed, waiting for the scan. */
    First("first"),

    /** I: Show your code instead, after E or G (not confirmed yet). */
    Fallback("fallback"),

    /** L: from the date status bar's "{name} is here". */
    PartnerHere("partner_here"),
}

// ── the one state ────────────────────────────────────────────────────────────────────────────

/** The viewer's I'm here: none until stored (a tap, a scan, or being confirmed), you alone, both once the other is too. */
enum class ImHereState(val wire: String) {
    None("none"),
    You("you"),
    Both("both");

    companion object {
        /** An unknown value is [None]: the bar shows, and the server decides what a tap does. */
        fun fromWire(wire: String?): ImHereState = entries.firstOrNull { it.wire == wire } ?: None
    }
}

/** Where a clock is against the window: before meet − 10, inside it (both edges count), after meet + 30. */
enum class ImHereWindow(val wire: String) {
    Before("before"),
    Open("open"),
    Closed("closed");

    companion object {
        fun fromWire(wire: String?): ImHereWindow? = entries.firstOrNull { it.wire == wire }
    }
}

/**
 * The date payload's `imHere` block, in the app's own types. Never a method, a place, a distance or the other
 * person's id: the server sends none, and nothing here could hold one.
 */
data class ImHere(
    val state: ImHereState,
    /** They met for a fact: a code scan, or one confirmed the other. Both GPS taps alone leave it false. */
    val met: Boolean,
    /** The SERVER's clock against the window at the read. The bar uses the phone's own clock ([windowAt]). */
    val window: ImHereWindow,
    val opensAt: Instant,
    val closesAt: Instant,
    /** The other person's I'm here is stored. */
    val partnerHere: Boolean,
    /** When it was stored: the time on the "{name} is here" card (N). Null while [partnerHere] is false. */
    val partnerHereAt: Instant?,
    /** Once both are here: the viewer's Match Mate question id for Q. Null before, or with too few questions. */
    val iceBreakerId: String?,
) {
    companion object {
        /** Nobody here yet, for a date read with no block (samples, previews): the window from [meetAt]. */
        fun initial(meetAt: Instant): ImHere = ImHere(
            state = ImHereState.None,
            met = false,
            window = ImHereWindow.Before,
            opensAt = opensAt(meetAt),
            closesAt = closesAt(meetAt),
            partnerHere = false,
            partnerHereAt = null,
            iceBreakerId = null,
        )
    }
}

/**
 * The I'm here window has closed for the viewer's card (A4): after meet + 30 the "{name} is here" card drops its I'm
 * here button, because the server refuses a tap and a button that does nothing is not offered. The scan stays.
 * Derived from [windowAt], so the card and the bar never disagree: both edges are open, meet + 30 itself included,
 * and the card flips one second later. Evaluated on the screen's clock so it flips in place.
 */
fun hereClosed(date: ActiveDate, now: Instant): Boolean =
    windowAt(date.imHere.opensAt, date.imHere.closesAt, now) == ImHereWindow.Closed

/** meet − 10. */
fun opensAt(meetAt: Instant): Instant = meetAt.minusSeconds(OPENS_MINUTES_BEFORE * 60)

/** meet + 30. */
fun closesAt(meetAt: Instant): Instant = meetAt.plusSeconds(CLOSES_MINUTES_AFTER * 60)

/**
 * Where [now] is against the window, both edges inclusive as on the server: 18:50:00 and 19:30:00 are open for a
 * 19:00 date. The phone enables the bar by this; a tap the server's clock refuses comes back `outside_window` and
 * the date is read again (ruling T1-1).
 */
fun windowAt(opensAt: Instant, closesAt: Instant, now: Instant): ImHereWindow = when {
    now.isBefore(opensAt) -> ImHereWindow.Before
    now.isAfter(closesAt) -> ImHereWindow.Closed
    else -> ImHereWindow.Open
}

/**
 * The two facts only ever move forward (a fact stands, proof rules §4): a read that started before a write landed
 * must not take the footer back. The farther of [held] and [read].
 */
fun laterState(held: ImHereState, read: ImHereState): ImHereState = if (read.ordinal > held.ordinal) read else held

// ── what the footer shows (R15) ──────────────────────────────────────────────────────────────

/** The Date screen's footer slot: swapped on the state, never positioned by Y. */
enum class ImHereFooter {
    /** `ImHereBar` (A · B · C): until your own I'm here. */
    Bar,

    /** `DateStatusBar` K: you are here, {name} not confirmed — `{name} is here` over `End date`, stacked. */
    StatusWaiting,

    /** `DateStatusBar` M: both confirmed — `End date` only. */
    StatusBoth,
}

fun footerFor(state: ImHereState): ImHereFooter = when (state) {
    ImHereState.None -> ImHereFooter.Bar
    ImHereState.You -> ImHereFooter.StatusWaiting
    ImHereState.Both -> ImHereFooter.StatusBoth
}

// ── times and the analytics minute ───────────────────────────────────────────────────────────

private val CLOCK = DateTimeFormatter.ofPattern("HH:mm", Locale.ROOT)

/**
 * `18:50`: a window time on the phone's clock, 24-hour and zero-padded, in the POSIX (root) locale so no device
 * language turns it into `18.50` or adds `Uhr`. The ticket draws every `{meet − 10}` / `{meet + 30}` this way.
 */
fun imHereClock(at: Instant, zone: ZoneId): String = CLOCK.format(at.atZone(zone))

/**
 * Whole minutes from the latest agreed meet time to [now]: negative before, truncated toward zero -- the server's
 * `minutes_vs_start`, so both sides' events agree.
 */
fun minutesVsStart(meetAt: Instant, now: Instant): Int = ((now.epochSecond - meetAt.epochSecond) / 60).toInt()

/**
 * Whether a fix is recent enough to send (R14). The platform may answer from a recent cache, so the fix's own clock
 * is checked: inclusive at 30 s; a stamp ahead of now counts as fresh.
 */
fun isFresh(fixElapsedNanos: Long, nowElapsedNanos: Long): Boolean =
    nowElapsedNanos - fixElapsedNanos <= MAX_FIX_AGE_MS * 1_000_000L
