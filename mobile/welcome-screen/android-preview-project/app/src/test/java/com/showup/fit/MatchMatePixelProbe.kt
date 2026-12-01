/*
 * MatchMatePixelProbe.kt
 * ShowUp · Android half of the Match Mate pixel audit (SHOWUP-201, Task 4)
 *
 * Renders MatchMateCard 343 dp wide at xhdpi into a Bitmap (the same View capture EvidenceScreenshots
 * uses, since captureToImage times out under Robolectric) and writes, per question, the card PNG and
 * the bounds of every tagged part in dp plus first baselines, for audit/pixel-201/compare.py.
 * Runs only under -Pevidence, alone: see app/build.gradle.kts.
 *
 * Output dir: env MATCH_MATE_PROBE_OUT, default build/pixel-201.
 */
package com.showup.fit

import android.graphics.Bitmap
import android.graphics.Canvas
import android.os.Looper
import android.provider.Settings
import android.view.View
import androidx.activity.ComponentActivity
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.width
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.ComposeView
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.node.RootForTest
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.SemanticsNode
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.unit.dp
import com.showup.date.matchmate.MATCH_MATE_ARROW_TAG
import com.showup.date.matchmate.MATCH_MATE_BUTTON_TAG
import com.showup.date.matchmate.MATCH_MATE_CARD_TAG
import com.showup.date.matchmate.MATCH_MATE_EYEBROW_TAG
import com.showup.date.matchmate.MATCH_MATE_PANEL_TAG
import com.showup.date.matchmate.MATCH_MATE_QUESTION_TAG
import com.showup.date.matchmate.MATCH_MATE_TITLE_TAG
import com.showup.date.matchmate.MatchMateCard
import com.showup.date.matchmate.MatchMateSamples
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
class MatchMatePixelProbe {
    private val out = File(System.getenv("MATCH_MATE_PROBE_OUT") ?: "build/pixel-201").apply { mkdirs() }

    private fun settle() {
        androidx.compose.runtime.snapshots.Snapshot.sendApplyNotifications()
        shadowOf(Looper.getMainLooper()).idleFor(200, TimeUnit.MILLISECONDS)
    }

    private fun walk(n: SemanticsNode, f: (SemanticsNode) -> Unit) {
        f(n)
        n.children.forEach { walk(it, f) }
    }

    private fun box(n: SemanticsNode, d: Float) = n.boundsInRoot.let {
        "{\"x\":${it.left / d},\"y\":${it.top / d},\"w\":${it.width / d},\"h\":${it.height / d}}"
    }

    private fun layoutOf(n: SemanticsNode): TextLayoutResult? {
        val sink = mutableListOf<TextLayoutResult>()
        n.config.getOrNull(SemanticsActions.GetTextLayoutResult)?.action?.invoke(sink)
        return sink.firstOrNull()
    }

    private fun shoot(case: String, question: String) {
        val resolver = RuntimeEnvironment.getApplication().contentResolver
        val before = Settings.Global.getFloat(resolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f)
        Settings.Global.putFloat(resolver, Settings.Global.ANIMATOR_DURATION_SCALE, 0f)
        try {
            val controller = Robolectric.buildActivity(ComponentActivity::class.java).setup()
            val view = ComposeView(controller.get())
            controller.get().setContentView(view)
            var density = 1f
            var widthPx = 0
            view.setContent {
                density = LocalDensity.current.density
                widthPx = with(LocalDensity.current) { 343.dp.roundToPx() }
                Box(Modifier.width(343.dp)) { MatchMateCard(question, {}) }
            }
            settle()
            view.measure(
                View.MeasureSpec.makeMeasureSpec(widthPx, View.MeasureSpec.EXACTLY),
                View.MeasureSpec.makeMeasureSpec(2000, View.MeasureSpec.AT_MOST),
            )
            view.layout(0, 0, widthPx, view.measuredHeight)
            repeat(3) { settle(); view.layout(0, 0, widthPx, view.measuredHeight) }

            val root = (view.getChildAt(0) as RootForTest).semanticsOwner.unmergedRootSemanticsNode
            val tags = mapOf(
                "card" to MATCH_MATE_CARD_TAG, "eyebrow" to MATCH_MATE_EYEBROW_TAG, "title" to MATCH_MATE_TITLE_TAG,
                "panel" to MATCH_MATE_PANEL_TAG, "question" to MATCH_MATE_QUESTION_TAG,
                "button" to MATCH_MATE_BUTTON_TAG, "arrow" to MATCH_MATE_ARROW_TAG,
            )
            val found = linkedMapOf<String, SemanticsNode>()
            var label: SemanticsNode? = null
            walk(root) { n ->
                val t = n.config.getOrNull(SemanticsProperties.TestTag)
                tags.entries.firstOrNull { it.value == t }?.let { found.putIfAbsent(it.key, n) }
                if (n.config.getOrNull(SemanticsProperties.Text)?.firstOrNull()?.text == "Next card") label = label ?: n
            }
            check(found.size == tags.size) { "missing parts: ${tags.keys - found.keys}" }
            val labelNode = label!!
            val cardTop = found.getValue("card").boundsInRoot.top / density
            val cardLeft = found.getValue("card").boundsInRoot.left / density
            val parts = found.entries.joinToString(",") { "\"${it.key}\":${box(it.value, density)}" } +
                ",\"label\":${box(labelNode, density)}"
            fun baseline(n: SemanticsNode) = layoutOf(n)?.let { n.boundsInRoot.top / density + it.getLineBaseline(0) / density }
            val bl = listOf(
                "eyebrow" to found.getValue("eyebrow"), "title" to found.getValue("title"),
                "question" to found.getValue("question"), "label" to labelNode,
            ).joinToString(",") { "\"${it.first}\":${baseline(it.second)}" }
            File(out, "android-$case.json").writeText(
                "{\"origin\":{\"x\":$cardLeft,\"y\":$cardTop},\"density\":$density,\"parts\":{$parts},\"baselines\":{$bl}}",
            )
            val bmp = Bitmap.createBitmap(widthPx, view.measuredHeight, Bitmap.Config.ARGB_8888)
            view.draw(Canvas(bmp))
            File(out, "android-$case.png").outputStream().use { bmp.compress(Bitmap.CompressFormat.PNG, 100, it) }
            bmp.recycle()
            controller.pause().stop().destroy()
        } finally {
            Settings.Global.putFloat(resolver, Settings.Global.ANIMATOR_DURATION_SCALE, before)
        }
    }

    @Test
    fun probe() {
        shoot("short", MatchMateSamples.SHORT.text)
        shoot("long", MatchMateSamples.LONGEST.text)
    }
}
