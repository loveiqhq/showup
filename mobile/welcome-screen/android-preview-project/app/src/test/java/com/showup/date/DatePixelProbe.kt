/*
 * DatePixelProbe.kt
 * ShowUp · Android half of the Date 01 update's pixel audit (SHOWUP-212, Task 4b; audit/pixel-212)
 *
 * Follows ImHerePixelProbe (audit/pixel-211): renders each case on the Date screen's cream at xhdpi into a Bitmap (the View
 * capture EvidenceScreenshots uses: captureToImage times out under Robolectric), and writes per case the PNG and a JSON of
 * every tagged node's box and every paragraph (its text, box, glyph extent and first baseline), in dp from the case's
 * surface, for audit/pixel-212/compare.py. The stages match render_reference.js's cases one for one.
 *
 * The cases are the update's CHANGED surfaces, each alone in the Date screen's 343 column: the locked card with its line
 * and the Change meet time pill, the time + place card (Your meeting point:), How the date works, the show-up record pill
 * (sm, xs, New), the Cancel my date link, the quiet lines H and I, and the call-off card J.
 *
 * Runs only under -Pevidence, alone (it draws real Views): see app/build.gradle.kts.
 * Output dir: env DATE_PROBE_OUT, default build/pixel-212.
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
import com.showup.designsystem.ShowUpCount
import com.showup.designsystem.ShowUpCountSize
import com.showup.designsystem.ShowUpRecord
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
class DatePixelProbe {
    private val out = File(System.getenv("DATE_PROBE_OUT") ?: "build/pixel-212").apply { mkdirs() }

    /** A case: its stage (dp), the tag of the surface boxes are measured from, and what draws (stage-wide, top-left). */
    private class Case(val w: Int, val h: Int, val origin: String, val content: @Composable () -> Unit)

    private val zone = DateSamples.ZONE
    private val locked = DateSamples.DATE.copy(endsEnabled = true, changeAllowed = true)
    private val opened = DateSamples.DATE.copy(endsEnabled = true, coordinateOpen = true, chatTutorialSeen = true)

    private fun pill(record: ShowUpRecord, size: ShowUpCountSize) =
        Case(343, 60, "pixel:pill") { Box(Modifier.testTag("pixel:pill")) { ShowUpCount(record, size) } }

    private val cases: Map<String, Case> = linkedMapOf(
        "coord-locked" to Case(343, 240, "pixel:card") {
            CoordinateModule(
                DateState.Locked, locked, DateSamples.A_NOW, zone, onOpenChat = {},
                modifier = Modifier.testTag("pixel:card"), changePill = true,
            )
        },
        "timeplace" to Case(343, 260, "pixel:card") {
            TimePlaceCard(DateSamples.DATE, zone, copied = false, onCopy = {}, modifier = Modifier.testTag("pixel:card"))
        },
        "works" to Case(343, 340, "pixel:card") { DateWorksCard(DateSamples.DATE, zone, Modifier.testTag("pixel:card")) },
        "showup-sm" to pill(ShowUpRecord(4, 5), ShowUpCountSize.Sm),
        "showup-xs" to pill(ShowUpRecord(4, 5), ShowUpCountSize.Xs),
        "showup-new" to pill(ShowUpRecord(0, 0), ShowUpCountSize.Sm),
        "cancel-link" to Case(343, 60, DATE_CANCEL_TAG) { CancelSlotView(CancelSlot.Link, onCancel = {}) },
        "quiet-H" to Case(343, 100, DATE_QUIET_LINE_TAG) {
            CancelSlotView(CancelSlot.QuietLine(DateCopy.QUIET_SUGGESTED_LOCKED.format("17:30")), onCancel = {})
        },
        "quiet-I" to Case(343, 100, DATE_QUIET_LINE_TAG) {
            CancelSlotView(CancelSlot.QuietLine(DateCopy.QUIET_CANT_MAKE_IT.format("Leonie")), onCancel = {})
        },
        // J: the sheet's own sample (frame J): the call-off asked at 17:39, to be answered by the meet time.
        "calloff-J" to Case(343, 420, "pixel:card") {
            val meet = opened.meetAt
            CoordinateModule(
                DateState.Available, opened.copy(callOff = CallOff(meet.minusSeconds(81 * 60), meet)),
                DateSamples.B_NOW, zone, onOpenChat = {}, modifier = Modifier.testTag("pixel:card"),
            )
        },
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
            val originNode = tags[case.origin]
            checkNotNull(originNode) { "$id: no surface (${case.origin})" }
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
