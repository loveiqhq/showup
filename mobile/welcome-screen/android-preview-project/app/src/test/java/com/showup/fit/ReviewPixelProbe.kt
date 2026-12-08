/*
 * ReviewPixelProbe.kt
 * ShowUp · Android half of the Review 01 pixel audit (SHOWUP-203, Task 7)
 *
 * Renders ScreenRating at 320, 375, 390 and 430 dp wide, xhdpi, FULL LENGTH, for the six frames audit/pixel-203 renders from
 * the kit (A, B, empty, placeNo, whyOpen, selfNo), and writes per render android-<frame>-<width>.png plus
 * android-<frame>-<width>.json: EVERY semantics node of both trees (unmerged: tags and Text nodes with their first
 * baseline and glyph extent; merged: the clickable cells) in dp from the screen's top-left. audit/pixel-203/compare.py does
 * the matching by test tag and by text, so a naming change never needs a Gradle run.
 *
 * Two passes per render: the first with a window far taller than the content finds where the content ends (the 80 dp
 * spacer plus the column's 16 below it); the second renders in a window of exactly content + tab bar, so the bar sits at the
 * end of the scroll, as the kit's sticky bar does in its tall frame.
 *
 * Runs only under -Pevidence, alone: see app/build.gradle.kts. Output dir: env REVIEW_PROBE_OUT, default build/pixel-203.
 */
package com.showup.fit

import android.graphics.Bitmap
import android.graphics.Canvas
import android.os.Looper
import android.provider.Settings
import android.view.View
import androidx.activity.ComponentActivity
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.requiredSize
import androidx.compose.ui.Modifier
import androidx.compose.ui.node.RootForTest
import androidx.compose.ui.platform.ComposeView
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.SemanticsNode
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.unit.dp
import com.showup.review.REVIEW_SPACER_TAG
import com.showup.review.ReviewSamples
import com.showup.review.ReviewUi
import org.json.JSONArray
import org.json.JSONObject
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
class ReviewPixelProbe {
    private val out = File(System.getenv("REVIEW_PROBE_OUT") ?: "build/pixel-203").apply { mkdirs() }

    private class Render(val widthPx: Int, val heightPx: Int, val density: Float, val json: JSONObject, val bitmap: Bitmap?)

    private fun settle() {
        androidx.compose.runtime.snapshots.Snapshot.sendApplyNotifications()
        shadowOf(Looper.getMainLooper()).idleFor(200, TimeUnit.MILLISECONDS)
    }

    private fun layoutOf(n: SemanticsNode): TextLayoutResult? {
        val sink = mutableListOf<TextLayoutResult>()
        n.config.getOrNull(SemanticsActions.GetTextLayoutResult)?.action?.invoke(sink)
        return sink.firstOrNull()
    }

    private fun dump(n: SemanticsNode, d: Float, merged: Boolean, into: JSONArray) {
        val o = JSONObject()
        val b = n.boundsInRoot
        o.put("tag", n.config.getOrNull(SemanticsProperties.TestTag) ?: JSONObject.NULL)
        o.put("text", n.config.getOrNull(SemanticsProperties.Text)?.joinToString(" ") { it.text } ?: JSONObject.NULL)
        o.put("role", n.config.getOrNull(SemanticsProperties.Role)?.toString() ?: JSONObject.NULL)
        o.put("x", b.left / d); o.put("y", b.top / d); o.put("w", b.width / d); o.put("h", b.height / d)
        layoutOf(n)?.let { l ->
            o.put("baseline", b.top / d + l.getLineBaseline(0) / d)
            var lo = Float.MAX_VALUE; var hi = -Float.MAX_VALUE
            for (i in 0 until l.lineCount) { lo = minOf(lo, l.getLineLeft(i)); hi = maxOf(hi, l.getLineRight(i)) }
            o.put("gx0", (b.left + lo) / d); o.put("gx1", (b.left + hi) / d)
            o.put("lines", l.lineCount)
        }
        o.put("merged", merged)
        into.put(o)
        n.children.forEach { dump(it, d, merged, into) }
    }

    private fun find(n: SemanticsNode, tag: String): SemanticsNode? {
        if (n.config.getOrNull(SemanticsProperties.TestTag) == tag) return n
        for (c in n.children) find(c, tag)?.let { return it }
        return null
    }

    private fun render(ui: ReviewUi, whyOpen: Boolean, widthDp: Int, heightDp: Int, draw: Boolean): Render {
        val controller = Robolectric.buildActivity(ComponentActivity::class.java).setup()
        val view = ComposeView(controller.get())
        controller.get().setContentView(view)
        var density = 1f
        var widthPx = 0
        var heightPx = 0
        view.setContent {
            density = LocalDensity.current.density
            widthPx = with(LocalDensity.current) { widthDp.dp.roundToPx() }
            heightPx = with(LocalDensity.current) { heightDp.dp.roundToPx() }
            Box(Modifier.requiredSize(widthDp.dp, heightDp.dp)) { ReviewSamples.screen(ui, whyOpen = whyOpen) }
        }
        settle()
        view.measure(
            View.MeasureSpec.makeMeasureSpec(widthPx, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(heightPx, View.MeasureSpec.EXACTLY),
        )
        view.layout(0, 0, widthPx, heightPx)
        repeat(3) { settle(); view.layout(0, 0, widthPx, heightPx) }

        val owner = (view.getChildAt(0) as RootForTest).semanticsOwner
        val json = JSONObject()
        val nodes = JSONArray()
        dump(owner.unmergedRootSemanticsNode, density, false, nodes)
        dump(owner.rootSemanticsNode, density, true, nodes)
        json.put("nodes", nodes).put("density", density).put("width", widthPx / density).put("height", heightPx / density)
        var bmp: Bitmap? = null
        if (draw) {
            bmp = Bitmap.createBitmap(widthPx, heightPx, Bitmap.Config.ARGB_8888)
            view.draw(Canvas(bmp))
        }
        controller.pause().stop().destroy()
        return Render(widthPx, heightPx, density, json, bmp)
    }

    private fun spacerBottomDp(r: Render): Double {
        val nodes = r.json.getJSONArray("nodes")
        for (i in 0 until nodes.length()) {
            val o = nodes.getJSONObject(i)
            if (o.optString("tag") == REVIEW_SPACER_TAG && !o.getBoolean("merged")) return o.getDouble("y") + o.getDouble("h")
        }
        error("no node carries $REVIEW_SPACER_TAG")
    }

    private fun tabBarHeightDp(r: Render): Double {
        val nodes = r.json.getJSONArray("nodes")
        for (i in 0 until nodes.length()) {
            val o = nodes.getJSONObject(i)
            if (o.optString("tag") == "review:tabbar" && !o.getBoolean("merged")) return o.getDouble("h")
        }
        error("no node carries review:tabbar")
    }

    private fun shoot(frame: String, ui: ReviewUi, whyOpen: Boolean, widthDp: Int) {
        val resolver = RuntimeEnvironment.getApplication().contentResolver
        val before = Settings.Global.getFloat(resolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f)
        Settings.Global.putFloat(resolver, Settings.Global.ANIMATOR_DURATION_SCALE, 0f)
        try {
            val first = render(ui, whyOpen, widthDp, 5000, draw = false)
            // The column's own bottom padding (16) sits under the spacer; the bar follows.
            val contentDp = Math.ceil(spacerBottomDp(first) + 16.0).toInt()
            val heightDp = contentDp + Math.ceil(tabBarHeightDp(first)).toInt()
            File(out, "android-$frame-$widthDp-first.json").writeText(first.json.toString())
            val second = render(ui, whyOpen, widthDp, heightDp, draw = true)
            second.json.put("frame", frame).put("viewport_width", widthDp)
            File(out, "android-$frame-$widthDp.json").writeText(second.json.toString())
            File(out, "android-$frame-$widthDp.png").outputStream().use { second.bitmap!!.compress(Bitmap.CompressFormat.PNG, 100, it) }
            second.bitmap!!.recycle()
        } finally {
            Settings.Global.putFloat(resolver, Settings.Global.ANIMATOR_DURATION_SCALE, before)
        }
    }

    @Test
    fun probe() {
        val s = ReviewSamples
        val frames = listOf(
            Triple("A", s.ANSWERED, false),
            Triple("B", s.FAILED, false),
            Triple("empty", s.EMPTY, false),
            Triple("placeNo", s.TALLEST, false),
            Triple("whyOpen", s.EMPTY, true),
            Triple("selfNo", s.SELF_NO, false),
        )
        // REVIEW_PROBE_ONLY="A:390,B:320" renders just those (a quick look); unset renders all 24.
        val only = System.getenv("REVIEW_PROBE_ONLY")?.split(',')?.filter { it.isNotBlank() }?.toSet()
        for ((name, ui, why) in frames) for (w in listOf(320, 375, 390, 430)) if (only == null || "$name:$w" in only) shoot(name, ui, why, w)
    }
}
