/*
 * CallOffPixelProbe.kt
 * ShowUp · Android half of the Date 11 pixel audit (SHOWUP-215; audit/pixel-215)
 *
 * The harness of PartnerEndPixelProbe (audit/pixel-217) pointed at Date 11's outcome frames J, K and L: the shared outcome screen drawn in the
 * 390 x 762 area under the status bar. Writes android-<case>.json / .png for audit/pixel-215/compare.py.
 *
 * Runs only under -Pevidence, alone (it draws real Views): see app/build.gradle.kts.
 * Output dir: env CALL_OFF_PROBE_OUT, default build/pixel-215.
 */
package com.showup.date

import android.graphics.Bitmap
import android.graphics.Canvas
import android.os.Looper
import android.provider.Settings
import android.view.View
import androidx.activity.ComponentActivity
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.requiredSize
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.boundsInRoot
import androidx.compose.ui.node.RootForTest
import androidx.compose.ui.platform.ComposeView
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.SemanticsNode
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.unit.dp
import com.showup.designsystem.Cream
import com.showup.date.calloff.CallOffCancelSheet
import com.showup.date.calloff.CallOffCard
import androidx.compose.ui.graphics.Color
import com.showup.welcome.BrandIcon
import com.showup.change.ChangeCopy
import com.showup.change.ChangePickerScreen
import com.showup.change.ChangePickerUi
import com.showup.change.ChangeSamples
import com.showup.change.ChangeSuggestion
import com.showup.change.ChangeSuggestionCard
import com.showup.chat.CancelGuide
import com.showup.chat.SystemLine
import com.showup.date.calloff.CallOffSamples
import com.showup.date.calloff.CardMode
import com.showup.date.proof.PROOF_ROW_TAG
import com.showup.date.proof.PROOF_TILE_TAG
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.io.File
import java.util.concurrent.TimeUnit

@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], qualifiers = "w600dp-h1200dp-xhdpi")
class CallOffPixelProbe {
    private val out = File(System.getenv("CALL_OFF_PROBE_OUT") ?: "build/pixel-215").apply { mkdirs() }

    /** A case: its stage (dp), the tag of the surface boxes are measured from (null: the sheet's pane), and what draws. */
    private class Case(val w: Int, val h: Int, val origin: String?, val content: @Composable () -> Unit)

    private fun frame(letter: String) = Case(390, 762, "origin") {
        Box(Modifier.requiredSize(390.dp, 762.dp).testTag("origin")) { CallOffSamples.frame(letter) }
    }

    /** A component at the chat thread's 358 dp (390 less its 16 gutters), measured from its own box. */
    private fun card(mode: CardMode) = Case(358, 240, "origin") {
        Box(Modifier.testTag("origin")) { CallOffCard(mode, "Leonie", "19:00") }
    }

    /** The sheet's content (390 wide), measured from its own box; the reference's sits in ModalShell. */
    private fun sheet(failed: Boolean) = Case(390, 640, "origin") {
        Box(Modifier.testTag("origin")) { CallOffCancelSheet("Leonie", cancelling = false, failed = failed, onKeep = {}, onConfirm = {}) }
    }

    private val cases: Map<String, Case> = linkedMapOf(
        "J" to frame("J"), "K" to frame("K"), "L" to frame("L"),
        "card-offer" to card(CardMode.Offer), "card-waiting" to card(CardMode.Waiting), "card-received" to card(CardMode.Request),
        "card-declined" to card(CardMode.Declined), "card-kept" to card(CardMode.Kept),
        "sheet-G" to sheet(false), "sheet-H" to sheet(true),
    )

    /** A piece of the chat at the thread's 362 dp (390 less its 14 gutters): SHOWUP-220 and 221. */
    private fun piece(content: @Composable () -> Unit) = Case(362, 400, "origin") {
        Box(Modifier.width(362.dp).background(Color.White).testTag("origin")) { content() }
    }

    private fun suggestion(of: ChangeSuggestion, failed: Boolean = false) = piece {
        ChangeSuggestionCard(
            of, "Leonie", ChangeSamples.CTX.bindingTime, ChangeSamples.ZONE, agreeing = false, keeping = false,
            failed = if (failed) ChangeCopy.AGREE_FAILED to {} else null, onAgree = {}, onKeep = {}, onCounter = {},
        )
    }

    private fun line(text: String) = piece { SystemLine(text, BrandIcon.Clock, success = false) }

    private fun picker(ui: ChangePickerUi) = Case(390, 844, "origin") {
        Box(Modifier.requiredSize(390.dp, 844.dp).testTag("origin")) { ChangePickerScreen(ChangeSamples.CTX, ui, {}, {}, {}) }
    }

    private val updates: Map<String, Case> = linkedMapOf(
        "change-received" to suggestion(ChangeSamples.THEIRS_TIME), "change-agree-failed" to suggestion(ChangeSamples.THEIRS_TIME, failed = true),
        "change-sent" to suggestion(ChangeSamples.MINE_TIME), "change-you-kept" to suggestion(ChangeSamples.YOU_KEPT),
        "change-they-kept" to suggestion(ChangeSamples.THEY_KEPT), "change-expired" to suggestion(ChangeSamples.EXPIRED_TIME),
        "change-retired" to suggestion(ChangeSamples.RETIRED_PLACE),
        "guide-open" to piece { CancelGuide("Leonie", acked = false, changeOpen = true, onAck = {}) },
        "guide-closed" to piece { CancelGuide("Leonie", acked = false, changeOpen = false, onAck = {}) },
        "line-kept" to line("You kept 19:00."), "line-they-kept" to line("Leonie kept 19:00."),
        "line-expired" to line("No answer by 18:15 \u2014 19:00 stays."),
        "line-opened" to line("Messaging opened at 17:30 \u2014 answer Leonie's suggestion here or on the main screen."),
        "line-retired" to line("Place changes are no longer possible, so Cafe Krone stays."),
        "picker-A" to picker(ChangeSamples.A), "picker-K" to picker(ChangeSamples.K),
    )

    private fun settle() {
        androidx.compose.runtime.snapshots.Snapshot.sendApplyNotifications()
        shadowOf(Looper.getMainLooper()).idleFor(200, TimeUnit.MILLISECONDS)
    }

    private fun walk(n: SemanticsNode, f: (SemanticsNode) -> Unit) {
        f(n)
        n.children.forEach { walk(it, f) }
    }

    private fun layoutOf(n: SemanticsNode): TextLayoutResult? {
        val sink = mutableListOf<TextLayoutResult>()
        n.config.getOrNull(SemanticsActions.GetTextLayoutResult)?.action?.invoke(sink)
        return sink.firstOrNull()
    }

    private fun q(s: String) = "\"" + s.replace("\\", "\\\\").replace("\"", "\\\"") + "\""
    private fun box(x: Float, y: Float, w: Float, h: Float) = "{\"x\":$x,\"y\":$y,\"w\":$w,\"h\":$h}"

    private fun shoot(id: String, case: Case) {
        val resolver = RuntimeEnvironment.getApplication().contentResolver
        val before = Settings.Global.getFloat(resolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f)
        // Animations off, as the evidence harness has them: the pulse ring and the sweep are compared by reading (R16).
        Settings.Global.putFloat(resolver, Settings.Global.ANIMATOR_DURATION_SCALE, 0f)
        try {
            val controller = Robolectric.buildActivity(ComponentActivity::class.java).setup()
            val view = ComposeView(controller.get())
            controller.get().setContentView(view)
            var density = 1f
            var widthPx = 0
            var heightPx = 0
            view.setContent {
                density = LocalDensity.current.density
                widthPx = with(LocalDensity.current) { case.w.dp.roundToPx() }
                heightPx = with(LocalDensity.current) { case.h.dp.roundToPx() }
                Box(
                    Modifier.requiredSize(case.w.dp, case.h.dp).background(Cream),
                    contentAlignment = Alignment.TopStart,
                ) { Box(Modifier.width(case.w.dp)) { case.content() } }
            }
            settle()
            view.measure(
                View.MeasureSpec.makeMeasureSpec(widthPx, View.MeasureSpec.EXACTLY),
                View.MeasureSpec.makeMeasureSpec(heightPx, View.MeasureSpec.EXACTLY),
            )
            view.layout(0, 0, widthPx, heightPx)
            repeat(3) { settle(); view.layout(0, 0, widthPx, heightPx) }

            val root = (view.getChildAt(0) as RootForTest).semanticsOwner.unmergedRootSemanticsNode
            val tags = linkedMapOf<String, SemanticsNode>()
            var pane: SemanticsNode? = null
            val texts = mutableListOf<SemanticsNode>()
            val counts = mutableMapOf<String, Int>()
            walk(root) { n ->
                if (!n.layoutInfo.isPlaced) return@walk
                n.config.getOrNull(SemanticsProperties.TestTag)?.let {
                    val key = if (it.startsWith("change-card-s-")) "change-card" else if (it == PROOF_ROW_TAG || it == PROOF_TILE_TAG) it + counts.merge(it, 1, Int::plus)!!.minus(1) else it
                    tags.putIfAbsent(key, n)
                }
                if (pane == null && n.config.getOrNull(SemanticsProperties.PaneTitle) != null) pane = n
                if (layoutOf(n) != null) texts += n
            }
            val originNode = if (case.origin == null) pane else tags[case.origin]
            checkNotNull(originNode) { "$id: no surface (${case.origin ?: "pane"})" }
            val o = originNode.boundsInRoot
            val ox = o.left / density
            val oy = o.top / density
            fun rel(n: SemanticsNode) = n.boundsInRoot.let { box(it.left / density - ox, it.top / density - oy, it.width / density, it.height / density) }
            val tagJson = tags.entries.joinToString(",") { "${q(it.key)}:${rel(it.value)}" }
            val textJson = texts.joinToString(",") { n ->
                val l = layoutOf(n)!!
                val infos = n.layoutInfo.getModifierInfo()
                val textAt = infos.indexOfFirst { it.modifier::class.simpleName.orEmpty().startsWith("Text") }
                // The text's own box: where its layout is drawn. A heading's semantics node is the OUTER box (its
                // semantics modifier comes first), which a line-box modifier inside it has shifted the text within.
                val b = infos.getOrNull(textAt)?.coordinates?.takeIf { it.isAttached }?.boundsInRoot() ?: n.boundsInRoot
                var left = (0 until l.lineCount).minOf { l.getLineLeft(it) }
                var right = (0 until l.lineCount).maxOf { l.getLineRight(it) }
                // A centred paragraph laid out wider than its wrap-content node is drawn centred in the node: its line
                // offsets are the wider paragraph's (`Not now` read 119.5 dp right of where its glyphs are drawn).
                if (right > b.width + 1f) {
                    val w = right - left
                    left = (b.width - w) / 2f
                    right = left + w
                }
                // The CSS box: a text inside a line-box modifier (cssLineBox / blinkLineBox) reports that layer's box to
                // its parent; the semantics node is the Compose text inside it, shifted. The layer just outside the
                // text's own element is it.
                val css = infos.take(maxOf(textAt, 0)).lastOrNull { it.modifier::class.simpleName == "LayoutElement" }?.coordinates
                val cb = css?.takeIf { it.isAttached }?.boundsInRoot() ?: b
                val glyph = box((b.left + left) / density - ox, cb.top / density - oy, (right - left) / density, cb.height / density)
                "{\"text\":${q(l.layoutInput.text.text)},\"box\":${box(cb.left / density - ox, cb.top / density - oy, cb.width / density, cb.height / density)}," +
                    "\"node\":${rel(n)},\"glyph\":$glyph,\"lines\":${l.lineCount},\"baseline\":${(b.top + l.getLineBaseline(0)) / density - oy}}"
            }
            File(out, "android-$id.json").writeText(
                "{\"stage\":{\"w\":${case.w},\"h\":${case.h}},\"origin\":${box(ox, oy, o.width / density, o.height / density)}," +
                    "\"density\":$density,\"pane\":${pane?.let(::rel) ?: "null"},\"tags\":{$tagJson},\"texts\":[$textJson]}",
            )
            val bmp = Bitmap.createBitmap(widthPx, heightPx, Bitmap.Config.ARGB_8888)
            view.draw(Canvas(bmp))
            File(out, "android-$id.png").outputStream().use { bmp.compress(Bitmap.CompressFormat.PNG, 100, it) }
            bmp.recycle()
            controller.pause().stop().destroy()
        } finally {
            Settings.Global.putFloat(resolver, Settings.Global.ANIMATOR_DURATION_SCALE, before)
        }
    }

    @Test
    fun probe() {
        (cases + updates).forEach { (id, case) -> shoot(id, case) }
    }
}
