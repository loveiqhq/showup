/*
 * ImHereQrTest.kt
 * ShowUp · the I'm here code: token → modules → pixels → luminance → token, and garbage read as nothing (SHOWUP-211)
 *
 * Pure JVM: the frames are built here the way the camera hands them over (a Y plane, rows padded to a stride), so
 * the decoder the scanner runs is the decoder tested. `ImHereQrBitmapTest` covers the Android bitmap step.
 */
package com.showup.imhere

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.nio.ByteBuffer
import java.util.Base64
import kotlin.random.Random

/** A token shaped like the server's: 53 bytes, base64url without padding, 71 characters. */
fun sampleToken(seed: Int = 7): String =
    Base64.getUrlEncoder().withoutPadding().encodeToString(Random(seed).nextBytes(53))

const val INK = 0xFF1D1129.toInt()
const val WHITE = 0xFFFFFFFF.toInt()

/** ARGB pixels as the camera's Y plane: one luminance byte a pixel, each row padded to [stride]. */
fun luminance(argb: IntArray, width: Int, height: Int, stride: Int = width): QrFrame {
    val bytes = ByteArray(stride * height)
    for (y in 0 until height) {
        for (x in 0 until width) {
            val p = argb[y * width + x]
            val r = (p shr 16) and 0xFF
            val g = (p shr 8) and 0xFF
            val b = p and 0xFF
            bytes[y * stride + x] = ((r * 299 + g * 587 + b * 114) / 1000).toByte()
        }
    }
    return QrFrame(bytes, width, height, stride)
}

/** [code] (square, [size] px) placed at ([left], [top]) in a [w] × [h] frame of [background]. */
fun placed(code: IntArray, size: Int, w: Int, h: Int, left: Int, top: Int, background: Int): IntArray {
    val out = IntArray(w * h) { background }
    for (y in 0 until size) System.arraycopy(code, y * size, out, (top + y) * w + left, size)
    return out
}

class ImHereQrTest {
    private val token = sampleToken()

    @Test
    fun `the token is the server's shape, and it is a version-5 code at level M`() {
        assertEquals(71, token.length)
        assertTrue(token.matches(Regex("[A-Za-z0-9_-]{71}")))
        val matrix = ImHereQr.encode(token)
        // Version 5 is 17 + 4 × 5 = 37 modules a side, with no quiet zone in the matrix.
        assertEquals(37, matrix.size)
        // The three finder patterns' dark corners.
        assertTrue(matrix[0, 0])
        assertTrue(matrix[36, 0])
        assertTrue(matrix[0, 36])
    }

    @Test
    fun `generated, drawn and read back as luminance, the code is the token exactly`() {
        for (seed in 1..20) {
            val t = sampleToken(seed)
            val size = 37 + 2 * 3
            val px = ImHereQr.pixels(ImHereQr.encode(t), size * 6, quietModules = 3, dark = INK, light = WHITE)
            assertEquals(t, ImHereQr.decode(luminance(px, size * 6, size * 6)))
        }
    }

    @Test
    fun `read the way a camera sees it -- small, off-centre, on a grey table, rows padded to a stride`() {
        val code = ImHereQr.pixels(ImHereQr.encode(token), 220, quietModules = 3, dark = INK, light = WHITE)
        val frame = placed(code, 220, 640, 480, left = 301, top = 117, background = 0xFF8A8580.toInt())
        assertEquals(token, ImHereQr.decode(luminance(frame, 640, 480, stride = 704)))
    }

    @Test
    fun `the drawing is whole pixels a module, the quiet zone light, the rest split as border`() {
        val matrix = ImHereQr.encode(token)
        val sizePx = 300 // 43 modules → 6 px each, 258 px, 21 px of border each side
        val px = ImHereQr.pixels(matrix, sizePx, quietModules = 3, dark = INK, light = WHITE)
        assertEquals(sizePx * sizePx, px.size)
        val offset = 21 + 3 * 6
        assertEquals(WHITE, px[0])
        assertEquals(WHITE, px[(offset - 1) * sizePx + (offset - 1)])
        assertEquals(INK, px[offset * sizePx + offset])
        assertEquals(INK, px[(offset + 5) * sizePx + (offset + 5)])
        assertTrue("only the two colours", px.all { it == INK || it == WHITE })
    }

    @Test(expected = IllegalArgumentException::class)
    fun `an empty token is refused`() {
        ImHereQr.encode("")
    }

    @Test(expected = IllegalArgumentException::class)
    fun `a drawing smaller than one pixel a module is refused`() {
        ImHereQr.pixels(ImHereQr.encode(token), 40, quietModules = 3, dark = INK, light = WHITE)
    }

    // ── garbage reads as nothing ─────────────────────────────────────────────────────────────

    @Test
    fun `a frame with no code in it is nothing`() {
        val blank = IntArray(320 * 240) { WHITE }
        assertNull(ImHereQr.decode(luminance(blank, 320, 240)))
        val grey = IntArray(320 * 240) { 0xFF8A8580.toInt() }
        assertNull(ImHereQr.decode(luminance(grey, 320, 240)))
    }

    @Test
    fun `noise is nothing`() {
        for (seed in 1..10) {
            val random = Random(seed)
            val noise = IntArray(320 * 240) { if (random.nextBoolean()) INK else WHITE }
            assertNull(ImHereQr.decode(luminance(noise, 320, 240)))
        }
    }

    @Test
    fun `a code cut in half is nothing`() {
        val size = 43 * 6
        val code = ImHereQr.pixels(ImHereQr.encode(token), size, quietModules = 3, dark = INK, light = WHITE)
        val half = code.copyOf().also { it.fill(WHITE, (size / 2) * size, size * size) }
        assertNull(ImHereQr.decode(luminance(half, size, size)))
    }

    @Test
    fun `a code with its data smudged past what level M repairs is nothing, never another text`() {
        val size = 43 * 6
        val code = ImHereQr.pixels(ImHereQr.encode(token), size, quietModules = 3, dark = INK, light = WHITE)
        // Ink over the middle half (a quarter of the code): the finders and timing survive, more of the data is lost
        // than level M's 15 % can repair.
        val smudged = code.copyOf()
        for (y in size / 4 until 3 * size / 4) smudged.fill(INK, y * size + size / 4, y * size + 3 * size / 4)
        assertNull(ImHereQr.decode(luminance(smudged, size, size)))
    }

    // ── the camera's plane ───────────────────────────────────────────────────────────────────

    @Test
    fun `a Y plane is copied out whole, even when the last row stops at the width`() {
        val width = 4
        val height = 3
        val stride = 6
        // The last row is width bytes, not stride: CameraX's planes end there.
        val raw = ByteArray(stride * (height - 1) + width) { it.toByte() }
        val frame = yPlaneFrame(ByteBuffer.wrap(raw).also { it.position(5) }, stride, width, height)
        assertEquals(stride * height, frame.luminance.size)
        assertEquals(raw.toList(), frame.luminance.take(raw.size))
        assertEquals(stride, frame.rowStride)
    }

    @Test(expected = IllegalArgumentException::class)
    fun `a frame whose rows are shorter than its width is refused`() {
        QrFrame(ByteArray(100), width = 10, height = 10, rowStride = 9)
    }
}
