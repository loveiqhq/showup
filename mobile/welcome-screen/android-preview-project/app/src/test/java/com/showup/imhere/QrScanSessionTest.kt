/*
 * QrScanSessionTest.kt
 * ShowUp · camera frames to one scan(token): only while scanning, decoded at most every 150 ms, the same code not
 * sent twice inside 2 s (SHOWUP-211)
 */
package com.showup.imhere

import android.graphics.Rect
import android.media.Image
import androidx.camera.core.ImageInfo
import androidx.camera.core.ImageProxy
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.nio.ByteBuffer

class QrScanSessionTest {
    private var now = 1_000L
    private var accepting = true
    private val delivered = mutableListOf<String>()
    private val answers = ArrayDeque<String?>()
    private var decodes = 0
    private val frame = QrFrame(ByteArray(4), 2, 2)

    private fun session() = QrScanSession(
        now = { now },
        accepting = { accepting },
        deliver = { delivered += it },
        decode = { decodes++; answers.removeFirstOrNull() },
    )

    @Test
    fun `nothing is decoded while the scanner takes no code`() {
        val s = session()
        accepting = false
        answers += "code"
        assertFalse(s.onFrame(frame))
        assertEquals(0, decodes)
        assertEquals(emptyList<String>(), delivered)
    }

    @Test
    fun `a code is delivered once, trimmed, and a frame with none delivers nothing`() {
        val s = session()
        answers += null
        assertFalse(s.onFrame(frame))
        now += SCAN_DECODE_INTERVAL_MS
        answers += "  code\n"
        assertTrue(s.onFrame(frame))
        assertEquals(listOf("code"), delivered)
        now += SCAN_DECODE_INTERVAL_MS
        answers += "   "
        assertFalse(s.onFrame(frame))
        assertEquals(listOf("code"), delivered)
    }

    @Test
    fun `frames inside 150 ms of the last decode are skipped`() {
        val s = session()
        answers += listOf(null, "code")
        s.onFrame(frame)
        now += SCAN_DECODE_INTERVAL_MS - 1
        assertFalse(s.onFrame(frame))
        assertEquals(1, decodes)
        now += 1
        assertTrue(s.onFrame(frame))
        assertEquals(2, decodes)
    }

    @Test
    fun `the same code is not sent again inside 2 s, another code is`() {
        val s = session()
        answers += "code"
        assertTrue(s.onFrame(frame))
        now += 1_000
        answers += "code"
        assertFalse(s.onFrame(frame))
        now += 200
        answers += "other"
        assertTrue(s.onFrame(frame))
        now += 200
        answers += "code"
        assertTrue("other came between", s.onFrame(frame))
        now += SCAN_REPEAT_MS
        answers += "code"
        assertTrue(s.onFrame(frame))
        assertEquals(listOf("code", "other", "code", "code"), delivered)
    }

    @Test
    fun `reset lets the same code through at once`() {
        val s = session()
        answers += "code"
        s.onFrame(frame)
        s.reset()
        answers += "code"
        assertTrue(s.onFrame(frame))
        assertEquals(listOf("code", "code"), delivered)
    }

    @Test
    fun `the session delivers to the view model, which takes one code and goes busy`() {
        val calls = mutableListOf<String>()
        var scanning = true
        val s = QrScanSession(
            now = { now },
            accepting = { scanning },
            deliver = { calls += it; scanning = false },
            decode = ImHereQr::decode,
        )
        val token = sampleToken(3)
        val size = 43 * 5
        val code = ImHereQr.pixels(ImHereQr.encode(token), size, quietModules = 3, dark = INK, light = WHITE)
        assertTrue(s.onFrame(luminance(code, size, size)))
        now += SCAN_DECODE_INTERVAL_MS
        assertFalse(s.onFrame(luminance(code, size, size)))
        assertEquals(listOf(token), calls)
    }

    // ── the camera's half ────────────────────────────────────────────────────────────────────

    private class FakeImage(private val w: Int, private val h: Int, private val stride: Int, private val bytes: ByteBuffer) : ImageProxy {
        var closed = false
        override fun close() { closed = true }
        override fun getCropRect(): Rect = throw UnsupportedOperationException()
        override fun setCropRect(rect: Rect?) = Unit
        override fun getFormat(): Int = 35 // YUV_420_888
        override fun getHeight(): Int = h
        override fun getWidth(): Int = w
        override fun getPlanes(): Array<ImageProxy.PlaneProxy> = arrayOf(
            object : ImageProxy.PlaneProxy {
                override fun getRowStride(): Int = stride
                override fun getPixelStride(): Int = 1
                override fun getBuffer(): ByteBuffer = bytes
            },
        )
        override fun getImageInfo(): ImageInfo = throw UnsupportedOperationException()
        override fun getImage(): Image? = null
    }

    @Test
    fun `the analyzer reads the Y plane at its stride and always closes the image`() {
        val token = sampleToken(5)
        val size = 43 * 5
        val stride = size + 32
        val code = ImHereQr.pixels(ImHereQr.encode(token), size, quietModules = 3, dark = INK, light = WHITE)
        val plane = luminance(code, size, size, stride).luminance
        val image = FakeImage(size, size, stride, ByteBuffer.wrap(plane))
        val got = mutableListOf<String>()
        QrAnalyzer(QrScanSession(now = { now }, accepting = { true }, deliver = { got += it })).analyze(image)
        assertEquals(listOf(token), got)
        assertTrue(image.closed)

        val broken = FakeImage(size, size, stride, ByteBuffer.wrap(plane))
        val failing = QrScanSession(now = { now }, accepting = { true }, deliver = {}, decode = { error("decoder down") })
        runCatching { QrAnalyzer(failing).analyze(broken) }
        assertTrue("closed even when reading throws", broken.closed)
    }
}
