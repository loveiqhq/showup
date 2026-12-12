/*
 * QrScanSession.kt
 * ShowUp · from camera frames to one `scan(token)` (SHOWUP-211, O / P)
 *
 * Pure: the decoder, the clock and the view model are passed in, so every rule here is tested with synthetic
 * frames and virtual time. The camera side is [QrAnalyzer], a CameraX `ImageAnalysis.Analyzer` that only turns an
 * image into a [QrFrame] and closes it.
 *
 * ONE CODE AT A TIME. Frames are read only while the scanner takes a code (`ImHereUi.scanning`: O up, nothing on
 * its way). A code is delivered once; the same text again inside [SCAN_REPEAT_MS] is dropped, so a code held in
 * view is not sent ten times a second, and a wrong code still in view after Try again is read again a moment later
 * (P again: it is still the wrong code). Decoding runs at most every [SCAN_DECODE_INTERVAL_MS], so a phone that
 * gets thirty frames a second does not spend all of them in zxing.
 *
 * Nothing decoded is logged.
 */
package com.showup.imhere

import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageProxy

/** The shortest gap between two decodes. Aiming takes a second; 150 ms is several tries in it. */
const val SCAN_DECODE_INTERVAL_MS = 150L

/** The same code is not delivered twice inside this. Longer than a scan's round trip on a slow connection's first try. */
const val SCAN_REPEAT_MS = 2_000L

class QrScanSession(
    /** A monotonic clock in ms (`SystemClock.elapsedRealtime` in the app). */
    private val now: () -> Long,
    /** Whether the scanner takes a code now: the view model's `ui.value.scanning`. */
    private val accepting: () -> Boolean,
    /**
     * The code, to `ImHereViewModel.scan`. Called on the analyzer's thread: the host posts it to the main thread.
     */
    private val deliver: (String) -> Unit,
    private val decode: (QrFrame) -> String? = ImHereQr::decode,
    private val decodeIntervalMs: Long = SCAN_DECODE_INTERVAL_MS,
    private val repeatMs: Long = SCAN_REPEAT_MS,
) {
    private var lastDecodeAt: Long? = null
    private var lastToken: String? = null
    private var lastSentAt: Long = 0L

    /** One camera frame. True when it delivered a code. */
    @Synchronized
    fun onFrame(frame: QrFrame): Boolean {
        if (!accepting()) return false
        val at = now()
        lastDecodeAt?.let { if (at - it < decodeIntervalMs) return false }
        lastDecodeAt = at
        val token = decode(frame)?.trim()?.takeIf { it.isNotEmpty() } ?: return false
        if (token == lastToken && at - lastSentAt < repeatMs) return false
        lastToken = token
        lastSentAt = at
        deliver(token)
        return true
    }

    /** The scanner opened afresh: no gap to wait, and any code may be read at once. */
    @Synchronized
    fun reset() {
        lastDecodeAt = null
        lastToken = null
        lastSentAt = 0L
    }
}

/** The camera's half: each image's Y plane to [session], and the image closed whatever happens (or the camera stalls). */
class QrAnalyzer(private val session: QrScanSession) : ImageAnalysis.Analyzer {
    override fun analyze(image: ImageProxy) {
        try {
            session.onFrame(image.toQrFrame())
        } finally {
            image.close()
        }
    }
}

/** The image's luminance (plane 0 of YUV_420_888, one byte a pixel), copied out before the image is closed. */
fun ImageProxy.toQrFrame(): QrFrame {
    val y = planes[0]
    return yPlaneFrame(y.buffer, y.rowStride, width, height)
}
