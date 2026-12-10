// ImHereQr.swift
// ShowUp · the I'm here code as a QR: drawn for H, I and L, read back from an image (SHOWUP-211, R8, R13). Android's
// `ImHereQr.kt`.
//
// The code is the server's compact signed token (71 characters of base64url: version, date, issuer, expiry and a
// truncated HMAC). The app never builds, parses or checks one: it draws exactly what `GET /dates/:id/im-here/code`
// answered, and sends exactly what the camera read. Whether it is the right code is the server's word (`bad_code`).
//
// DRAWN BY CORE IMAGE, AS MODULES. `CIQRCodeGenerator` (level M) makes the symbol; it is read back into a `QrMatrix` of
// modules, quiet zone dropped, so the sheet draws whole pixels a module in its own colours, as Android draws zxing's.
//
// READ BACK FROM AN IMAGE BY APPLE'S DETECTORS. The scanner (the camera, frames O / P) is an
// `AVCaptureMetadataOutput`, which hands over the decoded text itself; no camera runs in a unit test. So `decode` is the
// half a test CAN run: it reads a `CGImage` -- the code drawn here, a photo of one -- with `CIDetector` first and Vision's
// barcode request when that reads nothing. Both are Apple's; which of the two a given simulator or device serves has
// moved between iOS releases, and an image with no code costs both a few milliseconds. The round trip token → modules →
// pixels → image → token is then tested on the simulator, as Android's is on the JVM.
//
// Never logged: neither the token nor anything decoded is written to a log, an event or an error.

import CoreGraphics
import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation
import Vision

/// The QR's modules, quiet zone NOT included: `size` × `size`, true is a dark module, `[x, y]` from the top left. The
/// white card the sheet draws around it (16 pt of padding at 196 pt, about three modules) is the quiet zone, as in the
/// reference's `ImHereCode`.
struct QrMatrix: Equatable, Sendable {
    let size: Int
    private let modules: [Bool]

    init(size: Int, modules: [Bool]) {
        precondition(size > 0 && modules.count == size * size, "a square of modules")
        self.size = size
        self.modules = modules
    }

    subscript(x: Int, y: Int) -> Bool { modules[y * size + x] }
}

/// Why a code could not be made or drawn.
enum ImHereQrError: Error, Equatable {
    /// An empty token: the server never sends one.
    case emptyCode
    /// Core Image made no symbol (a token too long for any QR) or no image of it.
    case notDrawn
    /// Fewer pixels than modules: a module would be less than a pixel.
    case tooSmall
}

enum ImHereQr {
    /// Error level M: the token at M is a version-5 QR (37 × 37), which draws cleanly at 196 pt (about 5 pt a module)
    /// and survives a scratched or glare-washed screen.
    static let errorCorrection = "M"

    /// The modules of `token`.
    static func encode(_ token: String) throws -> QrMatrix {
        guard !token.isEmpty else { throw ImHereQrError.emptyCode }
        let filter = CIFilter.qrCodeGenerator()
        // The token is ASCII; the generator writes it in byte mode.
        filter.message = Data(token.utf8)
        filter.correctionLevel = errorCorrection
        guard let symbol = filter.outputImage else { throw ImHereQrError.notDrawn }
        // One pixel a module: the generator's own scale. Rendered on the CPU, so no GPU is needed in a test.
        let context = CIContext(options: [.useSoftwareRenderer: true])
        guard let rendered = context.createCGImage(symbol, from: symbol.extent.integral),
              let gray = luminance(rendered) else { throw ImHereQrError.notDrawn }
        return try symbolModules(gray, width: rendered.width, height: rendered.height)
    }

    /// The code as ARGB pixels (`0xAARRGGBB`), `sizePx` square: `quietModules` light modules around the code, then each
    /// module a block of whole pixels (nearest neighbour, never blurred), any remainder split as extra light border.
    /// `dark` and `light` are the caller's colour tokens.
    static func pixels(_ matrix: QrMatrix, sizePx: Int, quietModules: Int, dark: UInt32, light: UInt32) throws -> [UInt32] {
        let count = matrix.size + 2 * quietModules
        guard sizePx >= count else { throw ImHereQrError.tooSmall }
        let cell = sizePx / count
        let offset = (sizePx - cell * count) / 2 + quietModules * cell
        var out = [UInt32](repeating: light, count: sizePx * sizePx)
        for y in 0..<matrix.size {
            for x in 0..<matrix.size where matrix[x, y] {
                let top = offset + y * cell
                let left = offset + x * cell
                for py in top..<(top + cell) {
                    for px in left..<(left + cell) { out[py * sizePx + px] = dark }
                }
            }
        }
        return out
    }

    /// `pixels` as an image for the sheet's code box.
    static func image(_ matrix: QrMatrix, sizePx: Int, quietModules: Int, dark: UInt32, light: UInt32) throws -> CGImage {
        let argb = try pixels(matrix, sizePx: sizePx, quietModules: quietModules, dark: dark, light: light)
        guard let image = cgImage(argb: argb, width: sizePx, height: sizePx) else { throw ImHereQrError.notDrawn }
        return image
    }

    /// The text of the QR in `image`, or nil: no code in view, one too blurred, cut off or damaged to read. An image with
    /// nothing in it is normal (the person is still aiming), so nil is not an error.
    static func decode(_ image: CGImage) -> String? {
        detectorRead(image) ?? visionRead(image)
    }

    // MARK: - inside

    /// ARGB pixels (`0xAARRGGBB`, one `UInt32` each, rows of `width`) as an image. 32-bit little-endian with alpha first
    /// is exactly that layout in memory; every colour here is opaque, so premultiplying changes nothing.
    static func cgImage(argb: [UInt32], width: Int, height: Int) -> CGImage? {
        guard width > 0, height > 0, argb.count == width * height else { return nil }
        var data = argb
        return data.withUnsafeMutableBytes { buffer -> CGImage? in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
            else { return nil }
            // A copy of the pixels: the image outlives the buffer.
            return context.makeImage()
        }
    }

    /// The image's luminance, one byte a pixel, row 0 the TOP row (a bitmap context's memory runs top down).
    static func luminance(_ image: CGImage) -> [UInt8]? {
        let width = image.width
        let height = image.height
        guard width > 0, height > 0 else { return nil }
        var bytes = [UInt8](repeating: 255, count: width * height)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)
            else { return false }
            context.interpolationQuality = .none
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        return drawn ? bytes : nil
    }

    /// The generator's one-pixel-a-module image as modules: the dark pixels' bounds are the symbol (the three finder
    /// patterns reach its top, left, right and bottom edges), so whatever light margin the generator adds is dropped.
    private static func symbolModules(_ gray: [UInt8], width: Int, height: Int) throws -> QrMatrix {
        var minX = width, minY = height, maxX = -1, maxY = -1
        for y in 0..<height {
            for x in 0..<width where gray[y * width + x] < 128 {
                minX = min(minX, x)
                maxX = max(maxX, x)
                minY = min(minY, y)
                maxY = max(maxY, y)
            }
        }
        let size = maxX - minX + 1
        guard maxX >= 0, size == maxY - minY + 1 else { throw ImHereQrError.notDrawn }
        var modules = [Bool](repeating: false, count: size * size)
        for y in 0..<size {
            for x in 0..<size { modules[y * size + x] = gray[(minY + y) * width + minX + x] < 128 }
        }
        return QrMatrix(size: size, modules: modules)
    }

    /// Core Image's QR detector.
    private static func detectorRead(_ image: CGImage) -> String? {
        let detector = CIDetector(ofType: CIDetectorTypeQRCode, context: nil,
                                  options: [CIDetectorAccuracy: CIDetectorAccuracyHigh])
        for feature in detector?.features(in: CIImage(cgImage: image)) ?? [] {
            if let text = (feature as? CIQRCodeFeature)?.messageString, !text.isEmpty { return text }
        }
        return nil
    }

    /// Vision's barcode request, QR only.
    private static func visionRead(_ image: CGImage) -> String? {
        let request = VNDetectBarcodesRequest()
        request.symbologies = [.qr]
        do {
            try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
        } catch {
            return nil
        }
        return request.results?.compactMap(\.payloadStringValue).first { !$0.isEmpty }
    }
}
