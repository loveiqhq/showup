/*
 * AddendumPixelProbe.kt
 * ShowUp · Android half of the Date 03 addendum 1's pixel audit (SHOWUP-216, Task 5; audit/pixel-216)
 *
 * The DatePixelProbe harness (audit/pixel-212), pointed at the addendum's three surfaces: the I'm here error sheet in kind
 * Approx (Show your code instead; Scan Leonie's code), the {name}-is-here card after meet + 30 (closed line, Scan, Open
 * chat), and the REAL location step at 390 x 844 (its benefit rows 3 and 4, read off the rows' own test tags). Each case
 * is drawn at xhdpi into a Bitmap; the probe writes the PNG and a JSON of every tagged node's box and every paragraph
 * (text, box, glyph extent, first baseline) in dp from the case's surface, for audit/pixel-216/compare.py.
 *
 * Runs only under -Pevidence, alone (it draws real Views): see app/build.gradle.kts.
 * Output dir: env ADDENDUM_PROBE_OUT, default build/pixel-216.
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
import com.showup.imhere.ImHereActions
import com.showup.imhere.ImHerePopup
import com.showup.imhere.ImHereSamples
import com.showup.imhere.ImHereSheetHost
import com.showup.profile.LocationState
import com.showup.profile.ProfileLocationScreen
import com.showup.profile.locationRowTag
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
class AddendumPixelProbe {
    private val out = File(System.getenv("ADDENDUM_PROBE_OUT") ?: "build/pixel-216").apply { mkdirs() }

    /** A case: its stage (dp), the tag of the surface boxes are measured from (null: the sheet's pane), and what draws. */
    private class Case(val w: Int, val h: Int, val origin: String?, val content: @Composable () -> Unit)

    /** The reference's sample values: its `Cafe Krone` and Leonie. */
    private val name = "Leonie"
    private val place = "Cafe Krone"

    private fun sheet(partnerHere: Boolean) = Case(375, 812, null) {
        ImHereSheetHost(ImHereSamples.ui(ImHerePopup.Approx, partnerHere = partnerHere), name, place, null, ImHereActions())
    }

    private val cases: Map<String, Case> = linkedMapOf(
        "sheet-approx" to sheet(partnerHere = false),
        "sheet-approx-partner" to sheet(partnerHere = true),
        // B alone in the Date screen's 343 column, as the reference draws CoordinateModule: Leonie's I'm here stored at
        // 18:58, the viewer's not, at 19:34 (four minutes past the window).
        "card-B" to Case(343, 330, DATE_ARRIVAL_TAG) {
            val date = ImHereSamples.here(DateSamples.DATE.copy(coordinateOpen = true, chatTutorialSeen = true), partnerAt = ImHereSamples.PARTNER_AT_B)
            CoordinateModule(
                DateState.Available, date, ImHereSamples.AFTER_CLOSE_NOW, DateSamples.ZONE, onOpenChat = {},
                modifier = Modifier.testTag(DATE_ARRIVAL_TAG), arrival = ImHereSamples.PARTNER_AT_B, youHere = false,
            )
        },
        // C: the real step at 390 x 844; the audit reads rows 3 and 4 off their tags, from row 3's title.
        "loc-rows" to Case(390, 844, locationRowTag(2, "title")) { ProfileLocationScreen(state = LocationState.Ask) },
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
            walk(root) { n ->
                if (!n.layoutInfo.isPlaced) return@walk
                n.config.getOrNull(SemanticsProperties.TestTag)?.let { tags.putIfAbsent(it, n) }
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
        cases.forEach { (id, case) -> shoot(id, case) }
    }
}
