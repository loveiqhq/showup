/*
 * ImHereFitFrames.kt
 * ShowUp · Date 03's frames and the rules they are held to, shared by ImHereFitTest (Android 14, every type size) and
 * ImHereSdkFitTest (Android 11, 12, 12L, 13 and 15) (SHOWUP-211, Task 5)
 *
 * THE FRAMES ARE THE DEV FRAMES. Every render is `ImHereSamples.frame(id)` -- the ticket's kit props, the picture the
 * States page opens and the evidence photographs -- so what is measured here is exactly what Esma and Philipp look at.
 * Beside A to Q: the dev-only extras (`Tap I'm here first` in and before the window, R15), the states the app draws
 * between the table's frames (`ImHereSamples.VARIANTS`), and the date location gate in the six states 195's sweep held
 * it to (it is not this ticket's, but its fit went with 195's suite and comes back here).
 *
 * THE RULES, on top of the shared ones (nothing clipped, truncated, collapsed or off the screen):
 *
 *  1. every touch area 44 dp both ways, none partly on another (with a sheet or the scanner up, only its own controls
 *     are compared: nothing under it answers);
 *  2. no word broken between two letters;
 *  3. the footer bar (A, B, C; K, M) inside the screen, its buttons inside it, on the TabBar -- ALWAYS on the three
 *     evidence phones at every type size (the ticket: "the footer grows and the scroll above absorbs it"), elsewhere
 *     unless bar + TabBar pass 70 % of the screen, where it ends the column instead (DateScreen's FOOTER_MAX_SHARE);
 *  4. the Date screen scrolled to its end rests its last item above the footer; the cards in the 16 gutters, none on
 *     the next (N's card included);
 *  5. the frame's primary action is drawn -- and, the ticket's evidence line, at 375 x 667, 390 x 844 and 430 x 932 at
 *     the default type, it and every line of the surface's copy (the sheet, the scanner, the bar, N's card) lie wholly
 *     inside what is visible: under a sheet's 88 % cap, above the bottom, above the footer for N;
 *  6. SCROLL ONLY WHERE THE TICKET ALLOWS: the Date screen's one column; a sheet's own scroll only at the 88 % cap
 *     (height from content until then); the scanner's middle only once the viewfinder has given way to its 160; no
 *     other region scrolls. The bar never scrolls on its own: at the largest type it grows, or ends the column.
 *  7. the scanner's viewfinder never under 160, and the reference's 250 at the default type on every [DEVICES] phone;
 *  8. the gate's CTA whole on the screen and above the TabBar, its date card in the gutters.
 */
package com.showup.fit

import androidx.compose.foundation.ScrollState
import androidx.compose.runtime.Composable
import com.showup.date.DATE_ABOUT_TAG
import com.showup.date.DATE_ACTIONS_TAG
import com.showup.date.DATE_ARRIVAL_TAG
import com.showup.date.DATE_CANCEL_TAG
import com.showup.date.DATE_COMMON_TAG
import com.showup.date.DATE_COORDINATE_TAG
import com.showup.date.DATE_FOOTER_BAR_TAG
import com.showup.date.DATE_HERO_TAG
import com.showup.date.DATE_IM_HERE_CLOSED_LINE_TAG
import com.showup.date.DATE_IM_HERE_OPEN_CHAT_TAG
import com.showup.date.DATE_IM_HERE_SCAN_TAG
import com.showup.date.DATE_IM_HERE_TAP_TAG
import com.showup.date.DATE_INTENT_TAG
import com.showup.date.DATE_REPORT_TAG
import com.showup.date.DATE_TIME_CARD_TAG
import com.showup.date.DATE_WORKS_TAG
import com.showup.date.DateSamples
import com.showup.date.end.END_BAR_BUTTON_TAG
import com.showup.date.end.END_BAR_TAG
import com.showup.designsystem.TAB_BAR_TAG
import com.showup.imhere.IM_HERE_BAR_BUTTON_TAG
import com.showup.imhere.IM_HERE_BAR_SCAN_TAG
import com.showup.imhere.IM_HERE_BAR_SHOW_TAG
import com.showup.imhere.IM_HERE_BAR_TAG
import com.showup.imhere.IM_HERE_CODE_PENDING_TAG
import com.showup.imhere.IM_HERE_CODE_TAG
import com.showup.imhere.IM_HERE_CONFIRMED_TAG
import com.showup.imhere.IM_HERE_ICE_BREAKER_TAG
import com.showup.imhere.IM_HERE_PRIMARY_TAG
import com.showup.imhere.IM_HERE_QUIET_TAG
import com.showup.imhere.IM_HERE_SCANNER_CLOSE_TAG
import com.showup.imhere.IM_HERE_SCANNER_TAG
import com.showup.imhere.IM_HERE_SCAN_ERROR_TAG
import com.showup.imhere.IM_HERE_SCAN_RETRY_TAG
import com.showup.imhere.IM_HERE_SECONDARY_TAG
import com.showup.imhere.IM_HERE_SHEET_TAG
import com.showup.imhere.IM_HERE_VIEWFINDER_TAG
import com.showup.imhere.ImHereSamples
import com.showup.imhere.STATUS_BAR_PARTNER_TAG
import com.showup.profile.DATE_GATE_CARD_TAG
import com.showup.profile.DATE_GATE_CTA_TAG
import com.showup.profile.LocationScreenContext
import com.showup.profile.LocationState
import com.showup.profile.ProfileLocationScreen
import org.junit.Assert.assertTrue
import java.time.Instant

/** One render: a name, its content, and the Date screen's scroll the end-of-scroll rule drives (null: none). */
internal class ImHereFitFrame(val label: String, val scroll: ScrollState?, val content: @Composable () -> Unit)

internal object ImHereFit {
    /** Every Android font size step, 85 % to Android 14's 200 %. */
    val SCALES = listOf(0.85f, 1f, 1.15f, 1.3f, 1.5f, 1.8f, 2f)
    val PHONES = DEVICES + EDGE_DEVICES
    private const val TAP_DP = 44f
    private const val SLACK = 0.75f

    /** The sheet's `max-height: 88%`, past which it scrolls ([com.showup.designsystem.ModalShell]). */
    private const val SHEET_CAP = 0.88f

    /** DateScreen's FOOTER_MAX_SHARE: past it the bar ends the column rather than staying on the TabBar. */
    private const val FOOTER_SHARE = 0.7f

    /** The viewfinder's floor and the reference's size (ImHereScanner's FRAME_MIN and FRAME). */
    private const val FRAME_MIN = 160f
    private const val FRAME = 250f

    private fun frame(id: String): () -> ImHereFitFrame = {
        val scroll = ScrollState(0)
        ImHereFitFrame(id, scroll) {
            when (id) {
                "approx" -> ImHereSamples.addendum("A", scroll = scroll)
                "approx-partner" -> ImHereSamples.addendum("A-partner", scroll = scroll)
                "N-closed" -> ImHereSamples.addendum("B", scroll = scroll)
                "code-closed" -> ImHereSamples.addendum("E", scroll = scroll)
                else -> ImHereSamples.frame(id, scroll = scroll)
            }
        }
    }

    /** The Date screen itself: the bar (A, B, C), the status bar (K, M) and N's card. */
    val SCREENS = listOf("A", "B", "C", "K", "K-no-end", "M", "N", "N-you-here", "N-closed").map(::frame)

    /** The check, its failures and the code instead, over A. */
    val SHEETS_OVER_A = listOf("D", "E", "F", "G", "G-partner", "I", "approx", "approx-partner", "code-closed").map(::frame)

    /** The code, the guard, both here, and the Report entry. */
    val SHEETS_AFTER = listOf("H", "H-loading", "J", "J-busy", "L", "Q", "Q-no-list", "first", "first-closed").map(::frame)

    /** O and P, full screen. */
    val SCANNER = listOf("O", "P").map(::frame)

    private val meet: Instant = DateSamples.DATE.meetAt

    private fun gate(
        label: String, state: LocationState, now: Instant, day: String = "today", place: String? = "Cafe Krone",
        name: String = "Leonie",
    ): () -> ImHereFitFrame = {
        ImHereFitFrame(label, null) {
            ProfileLocationScreen(
                state = state,
                context = LocationScreenContext.Date(
                    name = name, meetDay = day, meetAt = meet, place = place, photoUrl = null,
                    now = now, zone = DateSamples.ZONE, onTab = {},
                ),
            )
        }
    }

    /** The date location gate, 195 G's six: not determined, denied, services off; today, after the meet, tomorrow; no place. */
    val GATES = listOf(
        gate("gate not determined, today", LocationState.Ask, meet.minusSeconds(78 * 60)),
        gate("gate denied, today", LocationState.Denied, meet.minusSeconds(78 * 60)),
        gate("gate services off, today", LocationState.ServicesOff, meet.minusSeconds(78 * 60)),
        gate("gate denied, after the meet", LocationState.Denied, meet.plusSeconds(10 * 60)),
        gate("gate denied, tomorrow", LocationState.Denied, meet.minusSeconds(20 * 3600), day = "tomorrow"),
        gate("gate denied, no place", LocationState.Denied, meet.minusSeconds(78 * 60), place = null),
        // SHOWUP-216 (21 Dec): the bodies grew ("tap I'm here ... so {name} knows you're there") and {name} is live, so
        // the longest body (services off) and the longest name are the 375 x 667 worst case.
        gate("gate services off, long name", LocationState.ServicesOff, meet.minusSeconds(78 * 60), name = "Maximiliana-Rose"),
        gate("gate denied, long name", LocationState.Denied, meet.minusSeconds(78 * 60), name = "Maximiliana-Rose"),
    )

    val ALL = SCREENS + SHEETS_OVER_A + SHEETS_AFTER + SCANNER + GATES

    /** What each frame is for: the controls that must be drawn, and visible on the evidence phones at the default type. */
    fun primary(label: String): List<String> = when (label) {
        "A", "B" -> listOf(IM_HERE_BAR_BUTTON_TAG)
        "C" -> listOf(IM_HERE_BAR_SHOW_TAG, IM_HERE_BAR_SCAN_TAG)
        "K" -> listOf(STATUS_BAR_PARTNER_TAG, END_BAR_BUTTON_TAG)
        "K-no-end" -> listOf(STATUS_BAR_PARTNER_TAG)
        "M" -> listOf(END_BAR_BUTTON_TAG)
        "N" -> listOf(DATE_ARRIVAL_TAG, DATE_IM_HERE_TAP_TAG, DATE_IM_HERE_SCAN_TAG, IM_HERE_BAR_BUTTON_TAG)
        "N-you-here" -> listOf(DATE_ARRIVAL_TAG, END_BAR_BUTTON_TAG)
        "N-closed" -> listOf(DATE_ARRIVAL_TAG, DATE_IM_HERE_CLOSED_LINE_TAG, DATE_IM_HERE_SCAN_TAG,
            DATE_IM_HERE_OPEN_CHAT_TAG, IM_HERE_BAR_SHOW_TAG, IM_HERE_BAR_SCAN_TAG)
        "D" -> listOf(IM_HERE_SECONDARY_TAG)
        "E", "G", "G-partner", "approx", "approx-partner" -> listOf(IM_HERE_PRIMARY_TAG, IM_HERE_SECONDARY_TAG, IM_HERE_QUIET_TAG)
        "F" -> listOf(IM_HERE_PRIMARY_TAG, IM_HERE_QUIET_TAG)
        "H", "L" -> listOf(IM_HERE_CODE_TAG, IM_HERE_PRIMARY_TAG, IM_HERE_QUIET_TAG)
        "H-loading" -> listOf(IM_HERE_CODE_PENDING_TAG, IM_HERE_PRIMARY_TAG, IM_HERE_QUIET_TAG)
        "I", "code-closed" -> listOf(IM_HERE_CODE_TAG, IM_HERE_PRIMARY_TAG)
        "J", "J-busy" -> listOf(IM_HERE_SECONDARY_TAG, IM_HERE_PRIMARY_TAG)
        "Q" -> listOf(IM_HERE_ICE_BREAKER_TAG, IM_HERE_PRIMARY_TAG)
        "Q-no-list" -> listOf(IM_HERE_PRIMARY_TAG)
        "first" -> listOf(IM_HERE_PRIMARY_TAG, IM_HERE_SECONDARY_TAG)
        "first-closed" -> listOf(IM_HERE_SECONDARY_TAG)
        "O" -> listOf(IM_HERE_SCANNER_CLOSE_TAG, IM_HERE_VIEWFINDER_TAG)
        "P" -> listOf(IM_HERE_SCANNER_CLOSE_TAG, IM_HERE_VIEWFINDER_TAG, IM_HERE_SCAN_ERROR_TAG, IM_HERE_SCAN_RETRY_TAG)
        else -> if (label.startsWith("gate")) listOf(DATE_GATE_CTA_TAG) else error("no primary action named for $label")
    }

    /** The things a frame must NOT draw: H's eyebrow only on H, G's camera only once Leonie is here, no card without a list. */
    private fun absent(label: String): List<String> = when (label) {
        "L" -> listOf(IM_HERE_CONFIRMED_TAG)
        "I", "code-closed" -> listOf(IM_HERE_CONFIRMED_TAG, IM_HERE_QUIET_TAG)
        "F" -> listOf(IM_HERE_SECONDARY_TAG)
        "Q-no-list" -> listOf(IM_HERE_ICE_BREAKER_TAG)
        "K-no-end" -> listOf(END_BAR_BUTTON_TAG)
        "M" -> listOf(STATUS_BAR_PARTNER_TAG, DATE_ARRIVAL_TAG)
        "N-closed" -> listOf(DATE_IM_HERE_TAP_TAG)
        "first-closed" -> listOf(IM_HERE_PRIMARY_TAG)
        "O" -> listOf(IM_HERE_SCAN_RETRY_TAG)
        else -> emptyList()
    }

    private val CARD_TAGS = listOf(
        DATE_HERO_TAG, DATE_ARRIVAL_TAG, DATE_TIME_CARD_TAG, DATE_COORDINATE_TAG, DATE_REPORT_TAG, DATE_INTENT_TAG,
        DATE_ACTIONS_TAG, DATE_ABOUT_TAG, DATE_COMMON_TAG, DATE_WORKS_TAG,
    )

    private fun contains(a: FitRect, b: FitRect) =
        a.left <= b.left + SLACK && a.right >= b.right - SLACK && a.top <= b.top + SLACK && a.bottom >= b.bottom - SLACK

    private fun holdsTopOf(region: FitRect, r: FitRect?) =
        r != null && r.top >= region.top - SLACK && r.top <= region.bottom + SLACK && r.left >= region.left - SLACK && r.right <= region.right + SLACK

    fun rules(frame: ImHereFitFrame, scale: Float): (FitFrame) -> List<Violation> = { f ->
        val found = mutableListOf<Violation>()
        fun fail(element: String, problem: String, detail: String) {
            found += Violation(f.device, f.screen, element, problem, detail)
        }
        val label = frame.label
        val evidence = f.device.inAcceptanceCriteria && scale == 1f
        val sheet = f.tagged(IM_HERE_SHEET_TAG)
        val scanner = f.tagged(IM_HERE_SCANNER_TAG)
        val tab = f.tagged(TAB_BAR_TAG)

        // 1. Every touch area 44 dp both ways, and none partly on another.
        val taps = f.tapTargets()
        taps.forEach { (n, r, _) ->
            if (r.width < TAP_DP - SLACK || r.height < TAP_DP - SLACK) fail(n, "TAP AREA UNDER 44DP", "%.1f x %.1fdp".format(r.width, r.height))
        }
        val compared = if (sheet != null || scanner != null) taps.filter { it.name.contains("imhere:") } else taps
        for (i in compared.indices) for (j in i + 1 until compared.size) {
            val (a, ra, sa) = compared[i]
            val (b, rb, sb) = compared[j]
            if (sa != sb || contains(ra, rb) || contains(rb, ra)) continue
            val w = minOf(ra.right, rb.right) - maxOf(ra.left, rb.left)
            val h = minOf(ra.bottom, rb.bottom) - maxOf(ra.top, rb.top)
            if (w > SLACK && h > SLACK) fail("$a / $b", "TAP AREAS OVERLAP", "%.1f x %.1fdp".format(w, h))
        }

        // 2. No word broken between two letters.
        f.lineBreaks().forEach { (text, ends) ->
            ends.filter { it in 1 until text.length && text[it - 1].isLetterOrDigit() && text[it].isLetterOrDigit() }
                .forEach { end ->
                    val from = text.lastIndexOf(' ', end - 1) + 1
                    val to = text.indexOf(' ', end).let { if (it < 0) text.length else it }
                    fail("\"${text.take(40)}\"", "WORD BROKEN", "`${text.substring(from, end)}` / `${text.substring(end, to)}`")
                }
        }

        // 3. The footer bar: inside the screen, its buttons inside it, on the TabBar -- always on the evidence phones,
        // elsewhere unless the two pass 70 % (DateScreen's FOOTER_MAX_SHARE).
        val footer = f.tagged(DATE_FOOTER_BAR_TAG)
        val bar = f.tagged(IM_HERE_BAR_TAG) ?: f.tagged(END_BAR_TAG)
        val barPinned = tab != null && footer != null && kotlin.math.abs(footer.bottom - tab.top) < SLACK
        if (sheet == null && scanner == null && bar != null) {
            if (bar.left < -SLACK || bar.right > f.device.width + SLACK) fail("the bar", "OUTSIDE THE SCREEN", "%.1f..%.1f".format(bar.left, bar.right))
            listOf(IM_HERE_BAR_BUTTON_TAG, IM_HERE_BAR_SHOW_TAG, IM_HERE_BAR_SCAN_TAG, STATUS_BAR_PARTNER_TAG, END_BAR_BUTTON_TAG).forEach { t ->
                f.tagged(t)?.let { b -> if (!contains(bar, b)) fail(t, "OUTSIDE THE BAR", "button $b, bar $bar") }
            }
            if (tab != null) {
                // Within SLACK of the 70 % the rounded rects cannot say which side the app was on, so either answer passes.
                val over = bar.height + tab.height - f.height * FOOTER_SHARE
                if ((f.device.inAcceptanceCriteria || over <= -SLACK) && !barPinned) fail("the bar", "NOT ON THE TABBAR", "bar bottom %.1f, TabBar top %.1f, %.1f + %.1f of %.1f".format(bar.bottom, tab.top, bar.height, tab.height, f.height))
                if (!f.device.inAcceptanceCriteria && over > SLACK && barPinned) fail("the bar", "PINNED THOUGH IT TAKES OVER 70 %", "%.1f + %.1f of %.1f".format(bar.height, tab.height, f.height))
            }
        }
        val footerTop = when {
            barPinned -> footer!!.top
            tab != null -> tab.top
            else -> f.height
        }

        // 5. The primary action drawn (and what must not be, absent); on the evidence phones at the default type, wholly
        // visible, and every line of the surface's copy with it.
        primary(label).forEach { t -> if (f.tagged(t) == null) fail(t, "NOT DRAWN", label) }
        absent(label).forEach { t -> if (f.tagged(t) != null) fail(t, "DRAWN WHERE THE TICKET HAS NONE", label) }
        if (evidence) {
            // Frame B is captured with the partner card at the top. Return to the hero
            // before checking the scroll region and the end of the column below.
            val cardScroll = frame.scroll?.takeIf { label == "N-closed" }
            if (cardScroll != null) f.scrollToTag(cardScroll, DATE_ARRIVAL_TAG)
            val visibleTop = if (sheet != null) maxOf(f.height * (1f - SHEET_CAP), sheet.top - 12f) else 0f
            // N's card is in the column, so what is visible of it ends where the footer starts; the footer's own button
            // ends at the screen's bottom. The card's box is not held whole: its bottom padding may pass under the footer.
            val inFooter = setOf(IM_HERE_BAR_BUTTON_TAG, IM_HERE_BAR_SHOW_TAG, IM_HERE_BAR_SCAN_TAG, STATUS_BAR_PARTNER_TAG, END_BAR_BUTTON_TAG)
            fun whole(name: String, r: FitRect, inColumn: Boolean) {
                val visibleBottom = if (inColumn) footerTop else f.height
                if (r.top < visibleTop - SLACK || r.bottom > visibleBottom + SLACK || r.left < -SLACK || r.right > f.device.width + SLACK) {
                    fail(name, "NOT FULLY VISIBLE ON AN EVIDENCE PHONE", "%.1f..%.1f x %.1f..%.1f, visible %.1f..%.1f".format(r.left, r.right, r.top, r.bottom, visibleTop, visibleBottom))
                }
            }
            primary(label).filter { it != DATE_ARRIVAL_TAG }.forEach { t -> f.tagged(t)?.let { whole(t, it, label.startsWith("N") && t !in inFooter) } }
            val surface = when {
                sheet != null -> IM_HERE_SHEET_TAG
                scanner != null -> IM_HERE_SCANNER_TAG
                label.startsWith("N") -> DATE_ARRIVAL_TAG
                label.startsWith("gate") -> null
                else -> DATE_FOOTER_BAR_TAG
            }
            if (surface != null) {
                val texts = f.textsIn(surface)
                if (texts.isEmpty()) fail(surface, "NO COPY FOUND", label)
                texts.forEach { (t, r) -> whole("\"${t.take(40)}\"", r, inColumn = surface == DATE_ARRIVAL_TAG) }
            }
            // The footer's own copy (N's frame: the bar under the card) on screen too.
            if (label.startsWith("N")) f.textsIn(DATE_FOOTER_BAR_TAG).forEach { (t, r) ->
                if (r.bottom > f.height + SLACK) fail("\"${t.take(40)}\"", "NOT FULLY VISIBLE ON AN EVIDENCE PHONE", "bottom %.1f of %.1f".format(r.bottom, f.height))
            }
            if (cardScroll != null) f.settle { cardScroll.dispatchRawDelta(-cardScroll.value.toFloat()) }
        }

        // 6. Scroll only where the ticket allows.
        val hero = f.tagged(DATE_HERO_TAG)
        val viewfinder = f.tagged(IM_HERE_VIEWFINDER_TAG)
        f.scrollRegions().filter { it.second > SLACK }.forEach { (region, over) ->
            when {
                label.startsWith("gate") -> Unit // the gate's own layout, Search 04's / Profile 12's
                // The Date screen's one column FIRST: it spans the frame, so it also holds a sheet's or the viewfinder's
                // top -- and it is in the unmerged tree even under the scanner (cleared semantics stay there).
                holdsTopOf(region, hero) -> Unit
                holdsTopOf(region, sheet) -> {
                    if (kotlin.math.abs(region.height - f.height * SHEET_CAP) > 1f) {
                        fail("the sheet", "SCROLLS BELOW ITS 88 % CAP", "%.0fdp over in a %.1fdp sheet of %.1f".format(over, region.height, f.height))
                    }
                }
                holdsTopOf(region, viewfinder) -> {
                    if (viewfinder != null && viewfinder.width > FRAME_MIN + SLACK) {
                        fail("the scanner", "SCROLLS BEFORE THE VIEWFINDER GAVE WAY", "%.0fdp over with a %.1f frame".format(over, viewfinder.width))
                    }
                }
                else -> fail("a region at %.1f..%.1f".format(region.top, region.bottom), "SCROLLS WHERE THE TICKET HAS NO SCROLL", "%.0fdp over".format(over))
            }
        }

        // 7. The scanner's viewfinder.
        if (viewfinder != null) {
            if (viewfinder.width < FRAME_MIN - SLACK) fail("the viewfinder", "UNDER 160", "%.1f".format(viewfinder.width))
            if (scale == 1f && f.device in DEVICES && kotlin.math.abs(viewfinder.width - FRAME) > SLACK) {
                fail("the viewfinder", "NOT THE REFERENCE'S 250", "%.1f".format(viewfinder.width))
            }
        }

        // 4. The Date screen: scrolled to its end, the last item above the footer; the cards in the gutters, apart.
        if (sheet == null && scanner == null && hero != null) {
            val cards = CARD_TAGS.mapNotNull { t -> f.tagged(t)?.let { t to it } }.sortedBy { it.second.top }
            cards.forEach { (t, r) ->
                if (r.left < 16f - SLACK || r.right > f.device.width - 16f + SLACK) fail(t, "OUTSIDE THE 16 GUTTERS", "%.1f..%.1f".format(r.left, r.right))
            }
            cards.zipWithNext().forEach { (a, b) ->
                if (b.second.top < a.second.bottom - SLACK) fail("${a.first} / ${b.first}", "CARDS OVERLAP", "%.1fdp".format(a.second.bottom - b.second.top))
            }
            val scroll = frame.scroll
            if (scroll != null) {
                f.settle { scroll.dispatchRawDelta(1e7f) }
                val last = f.tagged(DATE_CANCEL_TAG)?.let { "Cancel my date" to it } ?: f.tagged(DATE_WORKS_TAG)?.let { "How the date works" to it }
                if (last == null) fail("the column's last item", "NOT DRAWN", label)
                else if (last.second.bottom > footerTop + SLACK) fail(last.first, "HIDDEN BEHIND THE FOOTER", "%.1fdp under it at the end of the scroll".format(last.second.bottom - footerTop))
                val tabNow = f.tagged(TAB_BAR_TAG)
                val barNow = f.tagged(DATE_FOOTER_BAR_TAG)
                if (!barPinned && barNow != null && tabNow != null && barNow.bottom > tabNow.top + SLACK) {
                    fail("the bar, in the scroll", "HIDDEN BEHIND THE TABBAR", "%.1fdp".format(barNow.bottom - tabNow.top))
                }
            }
        }

        // 8. The gate.
        if (label.startsWith("gate")) {
            f.tagged(DATE_GATE_CTA_TAG)?.let { cta ->
                if (cta.bottom > f.height + SLACK) fail("the gate's CTA", "OFF THE BOTTOM", "%.1fdp".format(cta.bottom - f.height))
                if (tab != null && cta.bottom > tab.top + SLACK) fail("the gate's CTA", "BEHIND THE TABBAR", "%.1fdp".format(cta.bottom - tab.top))
            }
            f.tagged(DATE_GATE_CARD_TAG)?.let { card ->
                if (card.left < 16f - SLACK || card.right > f.device.width - 16f + SLACK) fail("the date card", "OUTSIDE THE GUTTERS", "%.1f..%.1f".format(card.left, card.right))
            }
        }
        found
    }

    fun run(device: Device, make: () -> ImHereFitFrame, scale: Float): List<String> {
        val frame = make()
        return measureFit(device, "ImHere/${frame.label} @$scale", scale, 0, extra = rules(frame, scale), content = frame.content)
            .filterNot { it.advisory }
            .map { "$it" }
    }

    fun sweep(frames: List<() -> ImHereFitFrame>, scales: List<Float>, phones: List<Device> = PHONES): List<String> {
        val fresh = mutableListOf<String>()
        for (make in frames) for (scale in scales) phones.forEach { d -> fresh += run(d, make, scale) }
        return fresh
    }

    fun report(findings: List<String>, file: String) {
        java.io.File("build/$file").writeText(findings.joinToString("\n"))
        assertTrue("I'm here layout problems (${findings.size}):\n" + findings.take(60).joinToString("\n") { "  $it" }, findings.isEmpty())
    }
}
