/*
 * ImHereQr.kt
 * ShowUp · the I'm here code as a QR: drawn for H, I and L, read by the scanner (SHOWUP-211, R8, R13)
 *
 * The code is the server's compact signed token (71 characters of base64url: version, date, issuer, expiry and a
 * truncated HMAC). The app never builds, parses or checks one: it draws exactly what `GET /dates/:id/im-here/code`
 * answered, and sends exactly what the camera read. Whether it is the right code is the server's word (`bad_code`).
 *
 * zxing-core does both halves (pure Java), so the round trip -- token → modules → pixels → luminance → token -- is
 * tested on the JVM with no camera and no device. iOS uses `CIQRCodeGenerator` and `AVCaptureMetadataOutput`.
 *
 * Never logged: neither the token nor anything decoded is written to a log, an event or an error.
 */
package com.showup.imhere

import android.graphics.Bitmap
import com.google.zxing.BarcodeFormat
import com.google.zxing.BinaryBitmap
import com.google.zxing.DecodeHintType
import com.google.zxing.EncodeHintType
import com.google.zxing.LuminanceSource
import com.google.zxing.PlanarYUVLuminanceSource
import com.google.zxing.ReaderException
import com.google.zxing.common.BitMatrix
import com.google.zxing.common.HybridBinarizer
import com.google.zxing.qrcode.QRCodeReader
import com.google.zxing.qrcode.QRCodeWriter
import com.google.zxing.qrcode.decoder.ErrorCorrectionLevel
import java.nio.ByteBuffer

/**
 * The QR's modules, quiet zone NOT included: `size` × `size`, true is a dark module. The white card the sheet draws
 * around it (16 dp of padding at 196 dp, about three modules) is the quiet zone, as in the reference's `ImHereCode`.
 */
class QrMatrix internal constructor(private val bits: BitMatrix) {
    val size: Int get() = bits.width

    operator fun get(x: Int, y: Int): Boolean = bits[x, y]
}

/** One camera frame's luminance: the Y plane of a YUV_420_888 image, [rowStride] bytes per row. */
class QrFrame(val luminance: ByteArray, val width: Int, val height: Int, val rowStride: Int = width) {
    init {
        require(width > 0 && height > 0) { "a frame has pixels" }
        require(rowStride >= width) { "a row holds its pixels" }
        require(luminance.size >= rowStride * (height - 1) + width) { "the plane holds every row" }
    }
}

object ImHereQr {
    /**
     * Error level M: the token at M is a version-5 QR (37 × 37), which draws cleanly at 196 dp (about 5 dp a module)
     * and survives a scratched or glare-washed screen. Byte mode, no character-set marker: the token is ASCII, and an
     * ECI marker would only cost modules.
     */
    val ERROR_CORRECTION: ErrorCorrectionLevel = ErrorCorrectionLevel.M

    /** The modules of [token]. Throws on an empty token or one too long for any QR: the server never sends either. */
    fun encode(token: String): QrMatrix {
        require(token.isNotEmpty()) { "an empty code" }
        val hints = mapOf(
            EncodeHintType.ERROR_CORRECTION to ERROR_CORRECTION,
            EncodeHintType.MARGIN to 0,
        )
        // Width and height 0: the smallest matrix, one cell a module, so the screen scales it to whole modules.
        return QrMatrix(QRCodeWriter().encode(token, BarcodeFormat.QR_CODE, 0, 0, hints))
    }

    /**
     * The code as ARGB pixels, [sizePx] square: [quietModules] light modules around the code, then each module a
     * block of whole pixels (nearest neighbour, never blurred), any remainder split as extra light border. [dark] and
     * [light] are the caller's colour tokens.
     */
    fun pixels(matrix: QrMatrix, sizePx: Int, quietModules: Int, dark: Int, light: Int): IntArray {
        val modules = matrix.size + 2 * quietModules
        require(sizePx >= modules) { "at least one pixel a module" }
        val cell = sizePx / modules
        val offset = (sizePx - cell * modules) / 2 + quietModules * cell
        val out = IntArray(sizePx * sizePx) { light }
        for (y in 0 until matrix.size) {
            for (x in 0 until matrix.size) {
                if (!matrix[x, y]) continue
                val top = offset + y * cell
                val left = offset + x * cell
                for (py in top until top + cell) {
                    out.fill(dark, py * sizePx + left, py * sizePx + left + cell)
                }
            }
        }
        return out
    }

    /** [pixels] as a bitmap for the sheet's code box. */
    fun bitmap(matrix: QrMatrix, sizePx: Int, quietModules: Int, dark: Int, light: Int): Bitmap =
        Bitmap.createBitmap(pixels(matrix, sizePx, quietModules, dark, light), sizePx, sizePx, Bitmap.Config.ARGB_8888)

    /**
     * The text of the QR in [frame], or null: no code in view, one too blurred, cut off or damaged to read. A frame
     * with nothing in it is normal (the person is still aiming), so null is not an error.
     */
    fun decode(frame: QrFrame): String? {
        val source = PlanarYUVLuminanceSource(
            frame.luminance, frame.rowStride, frame.height, 0, 0, frame.width, frame.height, false,
        )
        return read(source)
    }

    private fun read(source: LuminanceSource): String? = try {
        QRCodeReader().decode(BinaryBitmap(HybridBinarizer(source)), DECODE_HINTS).text
    } catch (e: ReaderException) {
        null
    } catch (e: IllegalArgumentException) {
        // zxing's own guard on a malformed frame size: a frame it cannot read.
        null
    }

    private val DECODE_HINTS = mapOf(
        DecodeHintType.POSSIBLE_FORMATS to listOf(BarcodeFormat.QR_CODE),
        // A phone screen in a dim cafe, at an angle: worth the extra milliseconds per frame.
        DecodeHintType.TRY_HARDER to true,
    )
}

/**
 * The Y plane of a camera image as a [QrFrame]: [buffer] holds [height] rows of [rowStride] bytes (the last row may
 * stop at [width]). Copied, because CameraX reuses the buffer once the image is closed.
 */
fun yPlaneFrame(buffer: ByteBuffer, rowStride: Int, width: Int, height: Int): QrFrame {
    val plane = buffer.duplicate()
    plane.rewind()
    val bytes = ByteArray(rowStride * height)
    plane.get(bytes, 0, minOf(plane.remaining(), bytes.size))
    return QrFrame(bytes, width, height, rowStride)
}
