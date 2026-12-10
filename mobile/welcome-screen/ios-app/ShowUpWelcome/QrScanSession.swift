// QrScanSession.swift
// ShowUp · from camera reads to one `scan(token)` (SHOWUP-211, O / P). Android's `QrScanSession.kt`.
//
// Pure: the clock, the gate and the model are passed in, and each frame brings its own read, so every rule here is
// tested with synthetic reads and a hand-moved clock. On iOS the camera is an `AVCaptureMetadataOutput`, which decodes
// on its own and hands over the text: its read is that text. A test, or a frame read from an image, passes
// `ImHereQr.decode`. Android's camera half (`QrAnalyzer`, the Y plane) has no twin: there are no planes to read here.
//
// ONE CODE AT A TIME. Frames are read only while the scanner takes a code (`ImHereUi.scanning`: O up, nothing on its
// way). A code is delivered once; the same text again inside `scanRepeatMs` is dropped, so a code held in view is not
// sent ten times a second, and a wrong code still in view after Try again is read again a moment later (P again: it is
// still the wrong code). Reading runs at most every `scanDecodeIntervalMs`.
//
// Nothing read is logged.

import Foundation

/// The shortest gap between two reads, in ms. Aiming takes a second; 150 ms is several tries in it.
let scanDecodeIntervalMs: Int64 = 150

/// The same code is not delivered twice inside this, in ms. Longer than a scan's round trip on a slow connection's first
/// try.
let scanRepeatMs: Int64 = 2_000

@MainActor
final class QrScanSession {
    private let now: () -> Int64
    private let accepting: () -> Bool
    private let deliver: (String) -> Void
    private let decodeIntervalMs: Int64
    private let repeatMs: Int64

    private var lastDecodeAt: Int64?
    private var lastToken: String?
    private var lastSentAt: Int64 = 0

    /// - Parameters:
    ///   - now: a monotonic clock in ms (the app's is the system uptime).
    ///   - accepting: whether the scanner takes a code now: the model's `ui.scanning`.
    ///   - deliver: the code, to `ImHereModel.scan`.
    init(now: @escaping () -> Int64 = QrScanSession.uptimeMs,
         accepting: @escaping () -> Bool,
         deliver: @escaping (String) -> Void,
         decodeIntervalMs: Int64 = scanDecodeIntervalMs,
         repeatMs: Int64 = scanRepeatMs) {
        self.now = now
        self.accepting = accepting
        self.deliver = deliver
        self.decodeIntervalMs = decodeIntervalMs
        self.repeatMs = repeatMs
    }

    /// One camera frame; `read` is its text (the metadata output's, or `ImHereQr.decode` of an image), asked only when
    /// the frame is taken. True when it delivered a code.
    @discardableResult
    func onFrame(_ read: () -> String?) -> Bool {
        if !accepting() { return false }
        let at = now()
        if let last = lastDecodeAt, at - last < decodeIntervalMs { return false }
        lastDecodeAt = at
        guard let token = read()?.trimmingCharacters(in: .whitespacesAndNewlines), !token.isEmpty else { return false }
        if token == lastToken && at - lastSentAt < repeatMs { return false }
        lastToken = token
        lastSentAt = at
        deliver(token)
        return true
    }

    /// The scanner opened afresh: no gap to wait, and any code may be read at once.
    func reset() {
        lastDecodeAt = nil
        lastToken = nil
        lastSentAt = 0
    }

    /// The system's uptime in ms: monotonic, unlike the wall clock a person can change.
    nonisolated static func uptimeMs() -> Int64 { Int64(ProcessInfo.processInfo.systemUptime * 1_000) }
}
