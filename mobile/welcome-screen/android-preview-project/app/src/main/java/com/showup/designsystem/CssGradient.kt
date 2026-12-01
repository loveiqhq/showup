package com.showup.designsystem

import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.LinearGradientShader
import androidx.compose.ui.graphics.Shader
import androidx.compose.ui.graphics.ShaderBrush
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.sin

/**
 * The two ends of a CSS `linear-gradient(<angle>deg, ...)` line on a box of [size]: the line runs through the centre at
 * that angle and is long enough that its ends touch the box's corners. Compose's default runs corner to corner, which
 * is the same only at 135 degrees on a square.
 *
 * [boxHeight] is the CSS box's height when the drawing runs past it (a blurred edge smearing its colours on): the line
 * is the box's, and the colours clamp beyond it.
 *
 * The one definition: `Modifier.cssLinearGradient` (Search) and [cssLinearGradientBrush] both take their ends from here.
 */
internal fun cssGradientEnds(size: Size, angleDeg: Float, boxHeight: Float = size.height): Pair<Offset, Offset> {
    val a = Math.toRadians(angleDeg.toDouble())
    val dx = sin(a).toFloat()
    val dy = -cos(a).toFloat()
    val half = (abs(size.width * dx) + abs(boxHeight * dy)) / 2f
    val c = Offset(size.width / 2f, boxHeight / 2f)
    return Offset(c.x - dx * half, c.y - dy * half) to Offset(c.x + dx * half, c.y + dy * half)
}

/** A CSS-angle linear gradient as a [Brush] that sizes itself to whatever it is drawn into (a pill's fill, a glow). */
fun cssLinearGradientBrush(angleDeg: Float, colors: List<Color>, stops: List<Float>): Brush = object : ShaderBrush() {
    override fun createShader(size: Size): Shader {
        val (from, to) = cssGradientEnds(size, angleDeg)
        return LinearGradientShader(from, to, colors, stops)
    }
}
