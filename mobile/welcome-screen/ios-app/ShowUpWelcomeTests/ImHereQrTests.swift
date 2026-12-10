// ImHereQrTests.swift
// ShowUp · the I'm here code: token → modules → pixels → image → token, and garbage read as nothing (SHOWUP-211).
// Android's `ImHereQrTest.kt` and `ImHereQrBitmapTest.kt`, case for case where iOS has the step.
//
// The images are built here the way a camera frame looks (off-centre, on a grey table, rows padded past their width), so
// the decoder the app carries is the decoder tested. Android's Y-plane cases have no twin: the iOS scanner is handed
// text, not planes (`QrScanSession`).

import CoreGraphics
import XCTest
@testable import ShowUpWelcome

/// A token shaped like the server's: 53 bytes, base64url without padding, 71 characters (`SeededRandom` is
/// `IceBreakerDeckTests`' SplitMix64).
func sampleToken(_ seed: Int = 7) -> String {
    let die = SeededRandom(seed)
    let bytes = (0..<53).map { _ in UInt8(die.below(256)) }
    return Data(bytes).base64EncodedString()
        .replacingOccurrences(of: "+", with: "-")
        .replacingOccurrences(of: "/", with: "_")
        .replacingOccurrences(of: "=", with: "")
}

/// The sheet's two colours as ARGB: the ink and the card's white.
let qrInk: UInt32 = 0xFF1D_1129
let qrWhite: UInt32 = 0xFFFF_FFFF

/// `code` (square, `size` px) placed at (`left`, `top`) in a `width` × `height` picture of `background`.
func placedCode(_ code: [UInt32], size: Int, width: Int, height: Int, left: Int, top: Int, background: UInt32) -> [UInt32] {
    var out = [UInt32](repeating: background, count: width * height)
    for y in 0..<size {
        for x in 0..<size { out[(top + y) * width + left + x] = code[y * size + x] }
    }
    return out
}

/// ARGB pixels as an image whose rows are `rowPixels` long in memory (a camera pads its rows past the width).
func paddedImage(_ argb: [UInt32], width: Int, height: Int, rowPixels: Int) -> CGImage? {
    var row = [UInt32](repeating: 0, count: rowPixels * height)
    for y in 0..<height {
        for x in 0..<width { row[y * rowPixels + x] = argb[y * width + x] }
    }
    let data = row.withUnsafeBytes { Data($0) }
    guard let provider = CGDataProvider(data: data as CFData) else { return nil }
    return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: rowPixels * 4,
                   space: CGColorSpaceCreateDeviceRGB(),
                   bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue
                                            | CGBitmapInfo.byteOrder32Little.rawValue),
                   provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
}

final class ImHereQrTests: XCTestCase {
    private let token = sampleToken()

    /// `argb` as an image, `width` × `height`.
    private func image(_ argb: [UInt32], _ width: Int, _ height: Int) throws -> CGImage {
        try XCTUnwrap(ImHereQr.cgImage(argb: argb, width: width, height: height))
    }

    /// The 15 format bits around the top-left finder, read as zxing's `BitMatrixParser` reads them.
    private func formatBits(_ m: QrMatrix) -> Int {
        var bits = 0
        func copy(_ x: Int, _ y: Int) { bits = (bits << 1) | (m[x, y] ? 1 : 0) }
        for x in 0..<6 { copy(x, 8) }
        copy(7, 8)
        copy(8, 8)
        copy(8, 7)
        for y in stride(from: 5, through: 0, by: -1) { copy(8, y) }
        return bits
    }

    /// The 5 data bits whose masked BCH(15,5) code is `bits`, or nil when none is: ISO/IEC 18004's format information.
    private func formatData(_ bits: Int) -> Int? {
        (0..<32).first { data in
            var remainder = data << 10
            for i in stride(from: 14, through: 10, by: -1) where remainder & (1 << i) != 0 { remainder ^= 0x537 << (i - 10) }
            return ((data << 10) | remainder) ^ 0x5412 == bits
        }
    }

    func testTheTokenIsTheServersShapeAndItIsAVersion5CodeAtLevelM() throws {
        XCTAssertEqual(token.count, 71)
        XCTAssertTrue(regexFinds("^[A-Za-z0-9_-]{71}$", in: token))
        let matrix = try ImHereQr.encode(token)
        // Version 5 is 17 + 4 × 5 = 37 modules a side, with no quiet zone in the matrix.
        XCTAssertEqual(matrix.size, 37)
        // The three finder patterns' dark corners: top left, top right, bottom left -- the right way up.
        XCTAssertTrue(matrix[0, 0])
        XCTAssertTrue(matrix[36, 0])
        XCTAssertTrue(matrix[0, 36])
        // The format information says level M (its two level bits are 00), read where an upright code keeps it.
        let data = try XCTUnwrap(formatData(formatBits(matrix)), "the format bits are a valid code: the matrix is upright")
        XCTAssertEqual((data >> 3) & 0b11, 0, "level M")
    }

    func testGeneratedDrawnAndReadBackTheCodeIsTheTokenExactly() throws {
        for seed in 1...20 {
            let t = sampleToken(seed)
            let size = (37 + 2 * 3) * 6
            let px = try ImHereQr.pixels(try ImHereQr.encode(t), sizePx: size, quietModules: 3, dark: qrInk, light: qrWhite)
            XCTAssertEqual(ImHereQr.decode(try image(px, size, size)), t, "seed \(seed)")
        }
    }

    func testReadTheWayACameraSeesItSmallOffCentreOnAGreyTableRowsPaddedToAStride() throws {
        let code = try ImHereQr.pixels(try ImHereQr.encode(token), sizePx: 220, quietModules: 3, dark: qrInk, light: qrWhite)
        let frame = placedCode(code, size: 220, width: 640, height: 480, left: 301, top: 117, background: 0xFF8A_8580)
        let picture = try XCTUnwrap(paddedImage(frame, width: 640, height: 480, rowPixels: 704))
        XCTAssertEqual(ImHereQr.decode(picture), token)
    }

    func testTheDrawingIsWholePixelsAModuleTheQuietZoneLightTheRestSplitAsBorder() throws {
        let matrix = try ImHereQr.encode(token)
        let sizePx = 300 // 43 modules → 6 px each, 258 px, 21 px of border each side
        let px = try ImHereQr.pixels(matrix, sizePx: sizePx, quietModules: 3, dark: qrInk, light: qrWhite)
        XCTAssertEqual(px.count, sizePx * sizePx)
        let offset = 21 + 3 * 6
        XCTAssertEqual(px[0], qrWhite)
        XCTAssertEqual(px[(offset - 1) * sizePx + (offset - 1)], qrWhite)
        XCTAssertEqual(px[offset * sizePx + offset], qrInk)
        XCTAssertEqual(px[(offset + 5) * sizePx + (offset + 5)], qrInk)
        XCTAssertTrue(px.allSatisfy { $0 == qrInk || $0 == qrWhite }, "only the two colours")
    }

    func testTheImageIsThePixelsTheRightWayUp() throws {
        // Android's `ImHereQrBitmapTest`: the drawn image carries the pixels where they were put.
        let matrix = try ImHereQr.encode(token)
        let sizePx = 43 * 5
        let px = try ImHereQr.pixels(matrix, sizePx: sizePx, quietModules: 3, dark: qrInk, light: qrWhite)
        let drawn = try ImHereQr.image(matrix, sizePx: sizePx, quietModules: 3, dark: qrInk, light: qrWhite)
        XCTAssertEqual(drawn.width, sizePx)
        XCTAssertEqual(drawn.height, sizePx)
        let gray = try XCTUnwrap(ImHereQr.luminance(drawn))
        XCTAssertEqual(gray.count, px.count)
        let mismatches = zip(gray, px).filter { ($0.0 < 128) != ($0.1 == qrInk) }.count
        XCTAssertEqual(mismatches, 0, "every pixel dark exactly where a module is")
        XCTAssertEqual(ImHereQr.decode(drawn), token)
    }

    func testAnEmptyTokenIsRefused() {
        XCTAssertThrowsError(try ImHereQr.encode("")) { XCTAssertEqual($0 as? ImHereQrError, .emptyCode) }
    }

    func testADrawingSmallerThanOnePixelAModuleIsRefused() throws {
        let matrix = try ImHereQr.encode(token)
        XCTAssertThrowsError(try ImHereQr.pixels(matrix, sizePx: 40, quietModules: 3, dark: qrInk, light: qrWhite)) {
            XCTAssertEqual($0 as? ImHereQrError, .tooSmall)
        }
    }

    // MARK: - garbage reads as nothing
    //
    // Each case first reads a good code in the same run: a decoder that read nothing at all would pass every "is
    // nothing" check here, and prove none of them.

    /// The intact code at `size` px reads as the token.
    private func assertTheDecoderReads(size: Int = 43 * 6, file: StaticString = #filePath, line: UInt = #line) throws {
        let good = try ImHereQr.pixels(try ImHereQr.encode(token), sizePx: size, quietModules: 3, dark: qrInk, light: qrWhite)
        XCTAssertEqual(ImHereQr.decode(try image(good, size, size)), token, "the decoder reads a good code", file: file,
                       line: line)
    }

    func testAFrameWithNoCodeInItIsNothing() throws {
        try assertTheDecoderReads()
        XCTAssertNil(ImHereQr.decode(try image([UInt32](repeating: qrWhite, count: 320 * 240), 320, 240)))
        XCTAssertNil(ImHereQr.decode(try image([UInt32](repeating: 0xFF8A_8580, count: 320 * 240), 320, 240)))
    }

    func testNoiseIsNothing() throws {
        try assertTheDecoderReads()
        for seed in 1...10 {
            let die = SeededRandom(seed)
            let noise = (0..<(320 * 240)).map { _ in die.below(2) == 0 ? qrInk : qrWhite }
            XCTAssertNil(ImHereQr.decode(try image(noise, 320, 240)), "seed \(seed)")
        }
    }

    func testACodeCutInHalfIsNothing() throws {
        let size = 43 * 6
        try assertTheDecoderReads(size: size)
        var code = try ImHereQr.pixels(try ImHereQr.encode(token), sizePx: size, quietModules: 3, dark: qrInk, light: qrWhite)
        for i in ((size / 2) * size)..<(size * size) { code[i] = qrWhite }
        XCTAssertNil(ImHereQr.decode(try image(code, size, size)))
    }

    func testACodeWithItsDataSmudgedPastWhatLevelMRepairsIsNothingNeverAnotherText() throws {
        let size = 43 * 6
        try assertTheDecoderReads(size: size)
        var code = try ImHereQr.pixels(try ImHereQr.encode(token), sizePx: size, quietModules: 3, dark: qrInk, light: qrWhite)
        // Ink over the middle half (a quarter of the code): the finders and timing survive, more of the data is lost than
        // level M's 15 % can repair.
        for y in (size / 4)..<(3 * size / 4) {
            for x in (size / 4)..<(3 * size / 4) { code[y * size + x] = qrInk }
        }
        XCTAssertNil(ImHereQr.decode(try image(code, size, size)))
    }
}
