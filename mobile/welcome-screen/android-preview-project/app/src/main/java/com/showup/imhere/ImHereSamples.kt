/*
 * ImHereSamples.kt
 * ShowUp · I'm here's values as the spec sheet draws them (SHOWUP-211, Date 03): Leonie at Cafe Krone, 19:00, so the
 * window is 18:50 to 19:30. For the previews, the other tickets' samples (their Date screens' footers) and the debug
 * frames (Task 5); the tests keep their own, so a sample edited for a picture never changes what a test asserts.
 */
package com.showup.imhere

import androidx.compose.runtime.Composable
import com.showup.date.ActiveDate
import com.showup.date.DateSamples
import com.showup.date.matchmate.MatchMateSamples
import java.time.Instant

object ImHereSamples {
    private val DATE: ActiveDate = DateSamples.DATE
    private val NAME: String get() = DATE.match.name

    val PLACE: String get() = DATE.place?.name.orEmpty()

    /** `18:50` and `19:30`, the bar's two times, on the sheet's clock. */
    val OPENS: String = imHereClock(opensAt(DATE.meetAt), DateSamples.ZONE)
    val CLOSES: String = imHereClock(closesAt(DATE.meetAt), DateSamples.ZONE)

    /** 18:56, inside the window: the sheet's status-bar clock on every frame from A. */
    val OPEN_NOW: Instant = DATE.meetAt.minusSeconds(4 * 60)

    /** 19:31, the window closed (C). */
    val CLOSED_NOW: Instant = closesAt(DATE.meetAt).plusSeconds(60)

    /** When Leonie's I'm here was stored: 18:52 (N's `is here · 18:52`). */
    val PARTNER_AT: Instant = DATE.meetAt.minusSeconds(8 * 60)

    /** A signed code's shape (71 base64url characters): what the server answers, drawn as the real QR it would be. */
    const val TOKEN = "AQ5kZW1vLWRhdGUtMDAwMDAxdXNlci0wMDAwMDF4eHh4eHh4eHgAAAGVk1Oq8Kq4yN2Ze0Q"

    /** Q's ice breaker, from Date 10's list. */
    val QUESTION: String = MatchMateSamples.SHORT.text

    /** [date] with the viewer's state [state]; [partnerAt] stores Leonie's I'm here too. */
    fun here(
        date: ActiveDate = DATE,
        state: ImHereState = ImHereState.None,
        met: Boolean = false,
        partnerAt: Instant? = if (state == ImHereState.Both) PARTNER_AT else null,
    ): ActiveDate = date.copy(
        imHere = date.imHere.copy(state = state, met = met, partnerHere = partnerAt != null, partnerHereAt = partnerAt),
    )

    /** The bar as it stands at [now] against the sample date's window (B before 18:50, A inside, C after 19:30). */
    @Composable
    fun bar(now: Instant = DateSamples.B_NOW) =
        ImHereBar(NAME, windowAt(opensAt(DATE.meetAt), closesAt(DATE.meetAt), now), OPENS, CLOSES, onTap = {}, onScan = {})

    /** K ([both] false) or M, End date on. */
    @Composable
    fun statusBar(both: Boolean = false) =
        DateStatusBar(NAME, onEnd = {}, onPartnerHere = if (both) null else ({}))

    /** The view model's value with [popup] up: the window open, the code drawn. */
    fun ui(
        popup: ImHerePopup?,
        state: ImHereState = ImHereState.None,
        partnerHere: Boolean = false,
        code: QrCode = QrCode.Ready(TOKEN),
        busy: Boolean = false,
    ) = ImHereUi(
        state = state,
        window = ImHereWindow.Open,
        opensAt = opensAt(DATE.meetAt),
        closesAt = closesAt(DATE.meetAt),
        partnerHere = partnerHere,
        partnerHereAt = if (partnerHere) PARTNER_AT else null,
        popup = popup,
        code = code,
        busy = busy,
    )

    /** [screen] with [ui]'s sheet or scanner over it, nothing wired. */
    @Composable
    fun over(ui: ImHereUi, question: String? = QUESTION, screen: @Composable () -> Unit) =
        ImHereOver(ui, NAME, PLACE, question, ImHereActions(), screen = screen)
}
