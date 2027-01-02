/*
 * ImHereViewModel.kt
 * ShowUp · `useImHere`: the ONE state of I'm here and every sheet over it (SHOWUP-211, Date 03)
 *
 * One per account and date, read by the Date screen's footer, the other person's card (N), the chat's chip and
 * Report's "Tap I'm here first". The sheets take [ImHereUi] and return pixels; this file decides which one is up.
 * The reference's `useImHere` is the model: `state` none · you · both, `met`, `popup`, `tap()`, `scan()`,
 * `partnerArrived()`; the reference fakes the server with a timer, this calls it.
 *
 * ─────────────────────────────────────────────────────────────────────────────
 * THE RULES THIS FILE ENFORCES
 * ─────────────────────────────────────────────────────────────────────────────
 *
 * THE SERVER DECIDES. The app enables the bar on its own clock against `opensAt` / `closesAt` (ruling T1-1) and
 * sends the fix; the window, 50 m and "already here" are checked there. A tap the server's clock refuses
 * (`outside_window`) shows NO error sheet: the sheet closes and the date is read again, which shows the bar the
 * server's way. `not_active` does the same (the date ended under the sheet; the read routes it).
 *
 * A TAP'S TIME IS WHEN IT WAS TAPPED. The clock is read at the tap, before the location (up to
 * [LOCATION_FIX_TIMEOUT_MS]), and that instant is the client time sent, so a tap at 19:29:55 with a slow fix is sent
 * as 19:29:55 (window edges, 8 Dec 2026). The phone's window check is made on that instant, once; F's resend sends the
 * same instant and is not checked again on the phone: the server's 60 s rule decides whether it still counts.
 *
 * NOTHING IS STORED IN E, F, G OR P, AND A FAILURE KEEPS THE STATE. No fix inside [LOCATION_FIX_TIMEOUT_MS] is E and
 * the store is never called; more than 50 m is G; no answer is F; a wrong code is P. None of them changes `state`
 * or `met`. Try again repeats the check: E and G as a new tap (a new id, a new time), F as a RESEND of the same
 * request (the tap's `clientId` and time kept, the same scanned code, the same confirm), so a request whose answer
 * was lost is answered with the stored state.
 *
 * A FACT STANDS. `state` only moves none → you → both and `met` only false → true: a read that started before a
 * write landed (the 5 s refresh racing a tap) never takes the footer back. Another date resets everything.
 *
 * BOTH SEE Q, ONCE. Whenever the state is `both` -- after a scan, after "Yes, {name} is here", after both GPS taps,
 * or when a refresh shows the other person's scan or confirm -- Q is shown, once per person per date on this device
 * ([BothHereLedger], `su.imhere.q.<dateId>`). Q waits for a read or a request in flight and replaces any other sheet.
 *
 * THE FIVE EVENTS, NEVER THE FORBIDDEN FIELDS. `arrival_confirm_submitted` on every tap and Try again of a tap,
 * `arrival_check_failed` on E / F / G / P, `arrival_code_shown` on H / I / L, `partner_confirm_shown` on J
 * ([ImHereAnalytics]). The fix goes to the store and nowhere else; the code is drawn and sent, never reported.
 * `arrival_confirmed` is the server's. Nothing here logs.
 */
package com.showup.imhere

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.showup.analytics.AnalyticsTracker
import com.showup.date.ActiveDate
import com.showup.profile.report
import kotlinx.coroutines.Job
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import kotlinx.coroutines.withTimeoutOrNull
import java.time.Instant

/** The sheet (or the full-screen scanner) over the Date screen, by the ticket's frame letter. */
enum class ImHerePopup {
    /** D: checking the location. */
    Locating,

    /** E: no location fix. */
    NoFix,

    /** The approximate-location sheet (addendum 1): Precise location is off, so the 50 m check cannot pass. */
    Approx,

    /** F: the location was read (or the code scanned, or J tapped), the server not reached. */
    NotSaved,

    /** G: more than 50 m away. */
    TooFar,

    /** H: your code, first to tap (confirmed). */
    QrFirst,

    /** I: Show your code instead (not confirmed yet). */
    QrFallback,

    /** Show my code, from the bar after meet + 30 with no I'm here of your own (addendum 2). */
    QrClosed,

    /** L: Let {name} scan your code (from K's button). */
    QrArrived,

    /** J: Confirm {name} is here? */
    PartnerGuard,

    /** O: the scanner, full screen. */
    Scanner,

    /** P: the scanner's error frame. */
    ScanFailed,

    /** Q: You're both here. */
    BothHere,
}

/** The viewer's own code for H, I and L: not asked yet, on its way, the token, or failed (the refresh retries it). */
sealed interface QrCode {
    data object None : QrCode
    data object Loading : QrCode

    /** The signed token. Never reported, never logged: [toString] does not print it. */
    data class Ready(val token: String) : QrCode {
        override fun toString(): String = "Ready(<code>)"
    }

    data object Failed : QrCode
}

/** Everything the footer, the card and the sheets render, in one value. */
data class ImHereUi(
    val state: ImHereState = ImHereState.None,
    val met: Boolean = false,
    /** The PHONE's clock against the window: the bar's before · open · closed. */
    val window: ImHereWindow = ImHereWindow.Before,
    val opensAt: Instant? = null,
    val closesAt: Instant? = null,
    /** The other person's I'm here is stored: E and G offer `Scan {name}'s code` instead of `Show your code instead`. */
    val partnerHere: Boolean = false,
    /** The time on N. */
    val partnerHereAt: Instant? = null,
    /** Q's question id, resolved against Date 10's cached list by the screen. */
    val iceBreakerId: String? = null,
    val popup: ImHerePopup? = null,
    val code: QrCode = QrCode.None,
    /** A scan or "Yes, {name} is here" is on its way: the sheet's buttons are inert and the scanner sends nothing. */
    val busy: Boolean = false,
) {
    val footer: ImHereFooter get() = footerFor(state)

    /** The bar's I'm here is enabled: not here yet, and the phone's clock is inside the window. */
    val canTap: Boolean get() = state == ImHereState.None && window == ImHereWindow.Open

    /** The scanner takes a code now (O up, nothing on its way). */
    val scanning: Boolean get() = popup == ImHerePopup.Scanner && !busy
}

class ImHereViewModel(
    private val store: ImHereStore,
    private val reader: LocationFixReader,
    /** Whether the phone shares only an approximate location. The REAL OS state, never a demo's (addendum 1, A2). */
    private val precise: PreciseLocation,
    private val ledger: BothHereLedger,
    private val analytics: AnalyticsTracker?,
    private val clock: () -> Instant,
    /** A new tap id (a UUID string). */
    private val newId: () -> String,
    /** The host's date re-read (`GET /me/date`): its answer comes back through [bind]. */
    private val reread: () -> Unit,
) : ViewModel() {

    /** What the last request was, so F's Try again resends exactly it. */
    private sealed interface Attempt {
        /** A tap: where from, its id, and the instant it was tapped (the client time it is sent with, every time). */
        data class Tap(val entry: ImHereEntry, val clientId: String, val at: Instant) : Attempt

        /** A request with no location read: sent with the sheet's buttons inert. */
        sealed interface Request : Attempt

        data class Scan(val token: String) : Request {
            override fun toString(): String = "Scan(<code>)"
        }

        data object Confirm : Request
    }

    private val _ui = MutableStateFlow(ImHereUi())
    val ui: StateFlow<ImHereUi> = _ui.asStateFlow()

    private var dateId: String? = null
    private var meetAt: Instant? = null
    private var last: Attempt? = null

    /** The one request in flight: a tap's read-and-store, a scan or a confirm. */
    private var work: Job? = null
    private var codeJob: Job? = null
    // A code that failed to load is asked for again on every beat while its sheet is up: a quiet re-read that finds the
    // date unchanged never reaches `bind`, so the retry cannot hang on it (the blank square on a weak signal).
    private val ticker = RefreshTicker { reread(); retryCode() }

    // ── the date ─────────────────────────────────────────────────────────────────────────────

    /** Every date read goes through here: the block is merged forward ([laterState]); another date resets everything. */
    fun bind(date: ActiveDate) {
        if (dateId != date.id) {
            reset()
            dateId = date.id
        }
        meetAt = date.meetAt
        merge(date.imHere)
        settle()
        // A code that failed to load: the refresh retries it while its sheet is up.
        val ui = _ui.value
        if (ui.code == QrCode.Failed && ui.popup in CODE_SHEETS) loadCode()
    }

    /**
     * DEV ONLY (States row 216A, the one caller, inside MainActivity's `dateDemo` block): the Precise location is off sheet
     * is up from the first frame (the reference's `initialHerePopup`). The real precise reader is the OS and is never
     * faked, so a phone with Precise on could not otherwise reach the sheet. It shows the same popup [check] shows. A no-op
     * while a tap or request is in flight or any popup is up, so it can never cover a real answer.
     */
    fun devShowApproxSheet() {
        _ui.update { if (it.busy || it.popup != null) it else it.copy(popup = ImHerePopup.Approx) }
    }

    /**
     * The app is back in front. A Precise location is off sheet left up by the Home gesture (Open settings closes it
     * first) is stale once Precise was switched on in the system settings, so it closes: no retry, no event, nothing
     * stored -- the person taps I'm here again (addendum 1, A2). Every other sheet stays as it was.
     */
    fun foregrounded() {
        if (_ui.value.popup == ImHerePopup.Approx && !precise.isApproximate()) {
            _ui.update { if (it.popup == ImHerePopup.Approx) it.copy(popup = null) else it }
        }
    }

    /** The clock moved: the bar follows it in place (B → A at meet − 10, A → C after meet + 30). Nothing is reported. */
    fun tick() = _ui.update { it.copy(window = windowNow(it)) }

    /** The Date screen (or one of these overlays over it) is on screen, or not: the 5 s re-read runs only while it is. */
    fun onScreen(visible: Boolean) {
        if (visible) ticker.start(viewModelScope) else ticker.stop()
    }

    /** The date ended or another one is held: every sheet closes and nothing is sent. */
    fun dateGone() {
        reset()
        dateId = null
        meetAt = null
    }

    // ── the tap (A, N, the chat chip, Report) ────────────────────────────────────────────────

    /**
     * I'm here from [entry]: D, then H, Q, E, F or G. False when there is nothing to tap: no date, already here, the
     * phone's clock outside the window, or a check already running.
     */
    fun tap(entry: ImHereEntry): Boolean {
        val ui = _ui.value
        if (dateId == null || ui.state != ImHereState.None) return false
        if (ui.busy || ui.popup == ImHerePopup.Locating) return false
        return check(newTap(entry))
    }

    /** Try again on E, F, G or P. */
    fun retry() {
        val ui = _ui.value
        if (ui.busy) return
        when (ui.popup) {
            // Nothing reached the server (E), or it refused the place (G): a new check, a new tap at a new time.
            ImHerePopup.NoFix, ImHerePopup.TooFar -> {
                val entry = (last as? Attempt.Tap)?.entry ?: ImHereEntry.DateScreen
                check(newTap(entry))
            }
            // The server was not reached: the same request again, the tap's own time with it.
            ImHerePopup.NotSaved -> when (val attempt = last) {
                is Attempt.Tap -> check(attempt, resend = true)
                is Attempt.Request -> send(attempt)
                null -> close()
            }
            ImHerePopup.ScanFailed -> _ui.update { it.copy(popup = ImHerePopup.Scanner) }
            else -> Unit
        }
    }

    /**
     * E's and G's second button: `Show your code instead` (I, not confirmed) -- or `Scan {name}'s code` (O) once the
     * other person is here, because then the scan is the way to both.
     */
    fun alternative() {
        val ui = _ui.value
        if (ui.popup != ImHerePopup.NoFix && ui.popup != ImHerePopup.TooFar && ui.popup != ImHerePopup.Approx) return
        if (ui.partnerHere) {
            _ui.update { it.copy(popup = ImHerePopup.Scanner) }
        } else {
            showCode(ImHerePopup.QrFallback, ImHereCodeReason.Fallback)
        }
    }

    // ── the code (H, I, L) and "{name} is here" (J) ──────────────────────────────────────────

    /**
     * C's `Show my code`: after the window, with no I'm here of your own, your code for {name} to scan (addendum 2). One
     * scan confirms both, so nothing is stored here. Reported as `fallback`: §54 has no value of its own for it.
     */
    fun showMyCode(): Boolean {
        val ui = _ui.value
        if (dateId == null || ui.state != ImHereState.None || windowNow(ui) != ImHereWindow.Closed) return false
        if (ui.busy || ui.popup == ImHerePopup.Locating) return false
        showCode(ImHerePopup.QrClosed, ImHereCodeReason.Fallback)
        return true
    }

    /** K's `{name} is here`: L, your code for {name} to scan. */
    fun partnerArrived(): Boolean {
        val ui = _ui.value
        if (ui.state != ImHereState.You || ui.busy || ui.popup == ImHerePopup.Locating) return false
        showCode(ImHerePopup.QrArrived, ImHereCodeReason.PartnerHere)
        return true
    }

    /** H's and L's link `Confirm {name} is here instead`: J. Your own I'm here is stored (the server needs it). */
    fun openPartnerGuard(): Boolean {
        val ui = _ui.value
        if (ui.state != ImHereState.You) return false
        if (ui.popup != ImHerePopup.QrFirst && ui.popup != ImHerePopup.QrArrived) return false
        val id = dateId ?: return false
        _ui.update { it.copy(popup = ImHerePopup.PartnerGuard) }
        analytics?.report(ImHereAnalytics.partnerConfirmShown(id, minutes()))
        return true
    }

    /** J's `Yes, {name} is here`: confirms the other person; both met for a fact; Q. No undo. */
    fun confirmPartner(): Boolean {
        val ui = _ui.value
        if (ui.popup != ImHerePopup.PartnerGuard || ui.busy || dateId == null) return false
        send(Attempt.Confirm)
        return true
    }

    /** J's `Not yet` and its scrim: J closes and nothing is stored (the ticket; no event -- J shown alone is the count). */
    fun notYet() {
        if (_ui.value.popup != ImHerePopup.PartnerGuard) return
        close()
    }

    /** A code sheet is up and its code failed to load: ask again. */
    fun retryCode() {
        val ui = _ui.value
        if (ui.popup in CODE_SHEETS && ui.code == QrCode.Failed) loadCode()
    }

    // ── the scan (O, P) ──────────────────────────────────────────────────────────────────────

    /** O: from C's `Scan {name}'s code`, N's, or E / G once the other person is here. Not once both are here. */
    fun openScanner(): Boolean {
        val ui = _ui.value
        if (dateId == null || ui.state == ImHereState.Both) return false
        if (ui.busy || ui.popup == ImHerePopup.Locating) return false
        _ui.update { it.copy(popup = ImHerePopup.Scanner) }
        return true
    }

    /**
     * A code the scanner read ([QrScanSession] delivers it). Taken only while O is up and nothing is on its way.
     * Empty or longer than the server reads is P at once; otherwise the server decides: Q, P, F, or a quiet re-read.
     */
    fun scan(token: String): Boolean {
        if (!_ui.value.scanning || dateId == null) return false
        val code = token.trim()
        if (code.isEmpty() || code.length > MAX_CODE_LENGTH) {
            failed(ImHerePopup.ScanFailed)
            return true
        }
        send(Attempt.Scan(code))
        return true
    }

    // ── closing ──────────────────────────────────────────────────────────────────────────────

    /**
     * Cancel on D, Not now on E / F / G, Done on H / I / L, Let's go on Q, the scanner's Cancel, and every scrim: the
     * sheet closes. A request in flight is dropped; whatever it stored, the next read shows.
     */
    fun close() {
        work?.cancel()
        work = null
        _ui.update { it.copy(popup = null, busy = false) }
    }

    // ── inside ───────────────────────────────────────────────────────────────────────────────

    /** A new tap from [entry]: a new id, and the clock read now, at the tap, before any location is asked for. */
    private fun newTap(entry: ImHereEntry) = Attempt.Tap(entry, newId(), clock())

    /**
     * D, then the location, then the store, with the tap's own time. False when your own I'm here is already here, or
     * a NEW tap's time is outside the window on the phone's clock (the bar says so). A [resend] (F's Try again) is not
     * tested against the window again: it was tested when it was tapped, and the server's 60 s rule decides now.
     */
    private fun check(attempt: Attempt.Tap, resend: Boolean = false): Boolean {
        val id = dateId ?: return false
        val window = windowNow(_ui.value)
        val inWindow = resend || windowFor(_ui.value, attempt.at) == ImHereWindow.Open
        if (!inWindow || _ui.value.state != ImHereState.None) {
            // Try again on E or G after the window closed: the sheet goes and the bar shows C.
            _ui.update { it.copy(window = window, popup = if (it.popup in ERROR_SHEETS) null else it.popup) }
            return false
        }
        analytics?.report(ImHereAnalytics.confirmSubmitted(id, attempt.entry, minutes()))
        last = attempt
        work?.cancel()
        // PRECISE FIRST, on every tap from every entry (addendum 1, A2): with only an approximate location the 50 m check
        // can never pass, so no fix is read and no server call is made; "Move closer" would be the wrong thing to say.
        if (precise.isApproximate()) {
            work = null
            failed(ImHerePopup.Approx)
            return true
        }
        _ui.update { it.copy(popup = ImHerePopup.Locating, window = window) }
        work = viewModelScope.launch {
            val fix = withTimeoutOrNull(LOCATION_FIX_TIMEOUT_MS) { reader.fix() }
            // A fix worse than 100 m cannot say where the person is: E, never G, and nothing is sent (A3).
            if (fix == null || tooInaccurate(fix.accuracyM)) {
                failed(ImHerePopup.NoFix)
                return@launch
            }
            when (val answer = store.tap(id, fix, attempt.entry, attempt.at, attempt.clientId)) {
                is ImHereResult.Stored -> {
                    merge(answer.imHere)
                    when (_ui.value.state) {
                        ImHereState.You -> showCode(ImHerePopup.QrFirst, ImHereCodeReason.First)
                        ImHereState.Both -> bothOrClose()
                        ImHereState.None -> failed(ImHerePopup.NotSaved)
                    }
                }
                is ImHereResult.Refused -> when (answer.refusal) {
                    ImHereRefusal.TooFar -> failed(ImHerePopup.TooFar)
                    // The server applied the same 100 m rule: the same E.
                    ImHereRefusal.Inaccurate -> failed(ImHerePopup.NoFix)
                    ImHereRefusal.OutsideWindow, ImHereRefusal.NotActive -> quietly()
                    else -> failed(ImHerePopup.NotSaved)
                }
                is ImHereResult.Failed -> failed(ImHerePopup.NotSaved)
            }
        }
        return true
    }

    /** A scan or a confirm, on its way with the sheet's buttons inert. */
    private fun send(attempt: Attempt.Request) {
        val id = dateId ?: return
        last = attempt
        work?.cancel()
        _ui.update { it.copy(busy = true) }
        work = viewModelScope.launch {
            val answer = when (attempt) {
                is Attempt.Scan -> store.scan(id, attempt.token)
                Attempt.Confirm -> store.confirmPartner(id)
            }
            _ui.update { it.copy(busy = false) }
            when (answer) {
                is ImHereResult.Stored -> {
                    merge(answer.imHere)
                    bothOrClose()
                }
                is ImHereResult.Refused -> when (answer.refusal) {
                    ImHereRefusal.OutsideWindow, ImHereRefusal.NotActive, ImHereRefusal.NotYetHere -> quietly()
                    else -> if (attempt is Attempt.Scan) failed(ImHerePopup.ScanFailed) else quietly()
                }
                is ImHereResult.Failed -> failed(ImHerePopup.NotSaved)
            }
        }
    }

    /**
     * E, F, G or P, and its `arrival_check_failed`. A read that landed while the check ran may already say you are here (the
     * other person confirmed you, or the tap was stored and its answer lost): that shows instead, never an error over it.
     */
    private fun failed(sheet: ImHerePopup) {
        val id = dateId ?: return
        val state = _ui.value.state
        if (state == ImHereState.Both || (state == ImHereState.You && last is Attempt.Tap)) {
            _ui.update { it.copy(popup = sheet, busy = false) }
            return settle()
        }
        val reason = when (sheet) {
            ImHerePopup.NoFix -> ImHereFailReason.NoFix
            ImHerePopup.Approx -> ImHereFailReason.Approximate
            ImHerePopup.TooFar -> ImHereFailReason.TooFar
            ImHerePopup.ScanFailed -> ImHereFailReason.ScanFailed
            else -> ImHereFailReason.NotSaved
        }
        _ui.update { it.copy(popup = sheet, busy = false) }
        analytics?.report(ImHereAnalytics.checkFailed(id, reason, minutes()))
    }

    /** The server's clock or the date's end refused it: no error sheet, the date is read again (ruling T1-1). */
    private fun quietly() {
        _ui.update { it.copy(popup = null, busy = false) }
        reread()
    }

    /** H, I or L, its `arrival_code_shown`, and the code. */
    private fun showCode(sheet: ImHerePopup, reason: ImHereCodeReason) {
        val id = dateId ?: return
        _ui.update { it.copy(popup = sheet) }
        analytics?.report(ImHereAnalytics.codeShown(id, reason, minutes()))
        loadCode()
    }

    /** The viewer's code, once per date: it is valid until the date's end, so a second sheet reuses it. */
    private fun loadCode() {
        val id = dateId ?: return
        if (_ui.value.code is QrCode.Ready || codeJob?.isActive == true) return
        _ui.update { it.copy(code = QrCode.Loading) }
        codeJob = viewModelScope.launch {
            when (val answer = store.code(id)) {
                is CodeResult.Issued -> _ui.update { it.copy(code = QrCode.Ready(answer.code)) }
                is CodeResult.Refused -> {
                    _ui.update { it.copy(code = QrCode.Failed) }
                    if (answer.refusal == ImHereRefusal.NotActive) reread()
                }
                is CodeResult.Failed -> _ui.update { it.copy(code = QrCode.Failed) }
            }
        }
    }

    /** Both are here: Q if this device has not shown it for this date, else the sheet closes. */
    private fun bothOrClose() {
        if (!showBoth()) _ui.update { it.copy(popup = null) }
    }

    private fun showBoth(): Boolean {
        val id = dateId ?: return false
        if (ledger.seen(id)) return false
        ledger.markSeen(id)
        _ui.update { it.copy(popup = ImHerePopup.BothHere) }
        return true
    }

    /**
     * The sheets follow a read: once both are here, Q replaces whatever is up (or it closes, Q already seen); a stored
     * I'm here of your own under E, F or G AFTER A TAP (its answer was lost) is H. F after a scan or a J Yes is not: being
     * `you` says nothing about that request, so F keeps its Try again (a resend) and no code is reported shown. A check
     * or a request in flight decides for itself when it lands.
     */
    private fun settle() {
        val ui = _ui.value
        if (ui.busy || ui.popup == ImHerePopup.Locating) return
        when (ui.state) {
            ImHereState.Both -> if (ui.popup != ImHerePopup.BothHere) bothOrClose()
            ImHereState.You -> if (ui.popup in ERROR_SHEETS && last is Attempt.Tap) {
                showCode(ImHerePopup.QrFirst, ImHereCodeReason.First)
            }
            ImHereState.None -> Unit
        }
    }

    /** The block, merged forward: a fact stands, and the window is the phone's clock against the latest times. */
    private fun merge(read: ImHere) = _ui.update { held ->
        held.copy(
            state = laterState(held.state, read.state),
            met = held.met || read.met,
            opensAt = read.opensAt,
            closesAt = read.closesAt,
            window = windowAt(read.opensAt, read.closesAt, clock()),
            partnerHere = held.partnerHere || read.partnerHere,
            partnerHereAt = read.partnerHereAt ?: held.partnerHereAt,
            iceBreakerId = read.iceBreakerId ?: held.iceBreakerId,
        )
    }

    private fun windowNow(ui: ImHereUi): ImHereWindow = windowFor(ui, clock())

    private fun windowFor(ui: ImHereUi, at: Instant): ImHereWindow {
        val opens = ui.opensAt ?: return ImHereWindow.Before
        val closes = ui.closesAt ?: return ImHereWindow.Before
        return windowAt(opens, closes, at)
    }

    private fun minutes(): Int = meetAt?.let { minutesVsStart(it, clock()) } ?: 0

    private fun reset() {
        work?.cancel()
        codeJob?.cancel()
        work = null
        codeJob = null
        last = null
        _ui.value = ImHereUi()
    }

    override fun onCleared() {
        ticker.stop()
    }

    private companion object {
        val ERROR_SHEETS = setOf(ImHerePopup.NoFix, ImHerePopup.Approx, ImHerePopup.NotSaved, ImHerePopup.TooFar)
        val CODE_SHEETS = setOf(ImHerePopup.QrFirst, ImHerePopup.QrFallback, ImHerePopup.QrClosed, ImHerePopup.QrArrived)
    }
}
