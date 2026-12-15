// ImHereScanner.swift
// ShowUp · O and P, the scanner (SHOWUP-211, Date 03), from `ImHereScanner` in `screen-imhere-reference.jsx`.
// Android's `ImHereScanner.kt`.
//
// FULL SCREEN over the Date screen (or the chat), never a sheet. The reference's dark ground, its ✕ and title, the 250
// viewfinder with its four corners and the orange line, and under it the hint (O) or the red box and `Try again` (P).
// The camera is the platform's (`AVCaptureSession` with an `AVCaptureMetadataOutput`, R13); the frame and the copy are
// ours ("What is not ours").
//
// THE CAMERA IS IN THE VIEWFINDER. The reference has no camera: its ground is a stand-in for one, and the viewfinder's
// own fill is `rgba(255,255,255,.04)`. The live picture is drawn where that fill is, clipped to the frame's 24 radius;
// the ground, the copy and the buttons stay exactly as drawn, so the white copy is read on the dark plum it was designed
// on, not on whatever the camera sees. The metadata output reads the WHOLE camera frame, so a code anywhere in view is
// read -- the viewfinder is where to aim, not a crop. (Android, Task 4 ruling T4-2.)
//
// THE PERMISSION IS ASKED WHEN THE SCANNER OPENS (R13). Denied: the error frame, P's wording, with `Try again` and the ✕
// to leave. iOS asks once: a refused camera cannot be asked again from the app, so Try again reads the permission again
// (granted in Settings meanwhile, the camera opens) and asks only while the system still would. A code is read only
// while the model takes one (`ImHereUi.scanning`), through a new `QrScanSession` each time the scanner opens.
//
// MOTION (R16): the scan line sweeps the viewfinder (`Motion.scanSweep`); with reduced motion it stays where the
// reference draws it, across the middle. P draws no line.
//
// THE VIEWFINDER IS THE FLEXIBLE ELEMENT. The reference's 250 frame, P's box and `Try again` do not fit a 320 x 686 or
// 375 x 667 phone at the largest type: the type is never shrunk, so the artwork is -- the frame gives way from 250 down
// to 160 (`scannerFrameSide`). Only past that does the middle scroll, so `Try again` is always reachable. At the default
// type every phone draws the reference's 250. (Android's fix round 1, I1.)
//
// THE STATUS BAR'S ICONS ARE LIGHT while the scanner is up: the window's scheme is dark under it (the screen it covers
// is hidden), and goes back when it closes. (Android's fix round 1, M3.)

import AVFoundation
import SwiftUI
import UIKit

/// The viewfinder's side as the reference draws it, and the least it gives way to before the middle scrolls instead:
/// still a frame to aim a phone at, with room for its 34 corners and the sweep. 160 is not the reference's (it draws one
/// size); it is the fit's answer, Android's `FRAME_MIN`.
let scannerFrameMax: CGFloat = 250
let scannerFrameMin: CGFloat = 160
/// The middle's gap between the viewfinder and what is under it.
let scannerGap: CGFloat = 22
private let scannerFrameRadius: CGFloat = 24
private let scannerCorner: CGFloat = 34
private let scannerCornerRadius: CGFloat = 22
private let scannerCornerStroke: CGFloat = 4
private let scannerLineInset: CGFloat = 22

/// The ✕'s spoken name, the reference's `aria-label="Close"`: not on screen, so not in `ImHereCopy`.
private let scannerCloseLabel = "Close"

/// The frame's side: what `room` leaves after the block `below` and the `gap`, between `least` and `most`.
func scannerFrameSide(room: CGFloat, below: CGFloat, gap: CGFloat = scannerGap, least: CGFloat = scannerFrameMin,
                      most: CGFloat = scannerFrameMax) -> CGFloat {
    min(max(room - gap - below, least), most)
}

/// O (`error` false) and P (`error` true). `preview` is the camera's picture for the viewfinder; nil draws the
/// reference's empty frame (no permission yet, previews, tests).
///
/// Top: the safe area, then a row (pad 0 14, gap 10, centred): the ✕ (44, round, white 14 %, `x` 20 / 2.4) and `Scan
/// {name}'s code` (Lora 700 21 / 1.2, white). Middle (flex 1, centred, gap 22, pad 0 28): the viewfinder 250 (radius 24,
/// white 4 %; four 34 corners, 4 white, outer radius 22; the line inset 22, 2 tall, `--liq-orange-500` with a 12 glow),
/// then the hint (15 / 1.5 white, centred, pretty) -- or P's box (pad 12 14, radius 14, red 18 % under a 1 pt red 45 %
/// border, `alert-circle` 17 / 2.2 white 1 down, gap 9, 14 / 600 / 1.4 white, pretty) over `Try again`, gap 12.
/// Bottom: 40, or the home indicator's inset if it is taller.
struct ImHereScanner: View {
    let name: String
    let error: Bool
    let onCancel: () -> Void
    let onRetry: () -> Void
    var preview: AnyView? = nil

    var body: some View {
        GeometryReader { outer in
            VStack(spacing: 0) {
                top
                GeometryReader { middle in
                    ScrollView {
                        ScannerMiddleLayout(room: middle.size.height) {
                            ScannerViewfinder(line: !error, preview: preview)
                            below
                        }
                        .padding(.horizontal, 28)
                        .fitAnchor(FitAnchorID.imHereScanContent)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                }
                .fitAnchor(FitAnchorID.imHereScanMiddle)
                // The reference's 40 under the content: the home indicator's room. A taller inset wins.
                Color.clear.frame(height: max(0, 40 - outer.safeAreaInsets.bottom))
            }
        }
        .background(ScannerGround().ignoresSafeArea())
        // Nothing under the scanner answers a touch: it is full screen (and the fit tests compare only its controls).
        .contentShape(Rectangle())
        .fitModal()
        .fitAnchor(FitAnchorID.imHereScanner)
        .preferredColorScheme(.dark)
    }

    private var top: some View {
        HStack(alignment: .center, spacing: 10) {
            Button(action: onCancel) {
                BrandIconView(icon: .close, size: 20, stroke: 2.4, tint: .white)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Color.white.opacity(0.14)))
                    .contentShape(Rectangle())
                    .fitTapArea()
            }
            .buttonStyle(PressScale())
            .accessibilityLabel(Text(scannerCloseLabel))
            .fitAnchor(FitAnchorID.imHereScannerClose)
            title
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
        }
        .padding(.horizontal, 14)
    }

    private var title: PrettyText {
        var text = PrettyText(ImHereCopy.named(ImHereCopy.scanCode, name), font: chatFont(PS.loraBold, 21, .bold),
                              lineHeight: 21 * 1.2, color: .white)
        text.pretty = false
        return text
    }

    @ViewBuilder private var below: some View {
        if error {
            VStack(spacing: 12) {
                ScannerError(text: ImHereCopy.named(ImHereCopy.scanError, name))
                SheetPrimaryButton(label: ImHereCopy.tryAgain, anchor: FitAnchorID.imHereScanRetry, action: onRetry)
            }
            .frame(maxWidth: .infinity)
        } else {
            PrettyText(ImHereCopy.named(ImHereCopy.scannerHint, name), font: chatFont(PS.manropeRegular, 15, .regular),
                       lineHeight: 15 * 1.5, color: .white, centered: true)
                .frame(maxWidth: .infinity)
                .fitAnchor(FitAnchorID.imHereScanHint)
        }
    }
}

/// The viewfinder over what sits under it, centred in `room` with 22 between them. The block under it (O's hint, or P's
/// box and `Try again`) is measured first and never squeezed; the frame takes what is left, from 250 down to 160.
/// Taller than `room` even then, the column grows past it and the scroll around it takes over. Two subviews.
private struct ScannerMiddleLayout: Layout {
    let room: CGFloat

    private func measure(_ width: CGFloat, _ subviews: Subviews) -> (side: CGFloat, below: CGFloat, total: CGFloat) {
        let below = subviews[1].sizeThatFits(ProposedViewSize(width: width, height: nil)).height
        let side = min(scannerFrameSide(room: room, below: below), width)
        return (side, below, side + scannerGap + below)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard subviews.count == 2 else { return .zero }
        let width = proposal.width ?? 320
        return CGSize(width: width, height: max(room, measure(width, subviews).total))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 2 else { return }
        let m = measure(bounds.width, subviews)
        let top = bounds.minY + max(0, (bounds.height - m.total) / 2)
        subviews[0].place(at: CGPoint(x: bounds.midX - m.side / 2, y: top), anchor: .topLeading,
                          proposal: ProposedViewSize(width: m.side, height: m.side))
        subviews[1].place(at: CGPoint(x: bounds.minX, y: top + m.side + scannerGap), anchor: .topLeading,
                          proposal: ProposedViewSize(width: bounds.width, height: m.below))
    }
}

/// `radial-gradient(120% 80% at 50% 40%, #3b3346 0%, #1a1420 70%)`: an ellipse 1.2 x the width and 0.8 x the height in
/// radius, centred at half the width and 40 % of the height.
private struct ScannerGround: View {
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .topLeading) {
                Color.liqScannerGround
                EllipticalGradient(stops: [
                    Gradient.Stop(color: .liqScannerGlow, location: 0),
                    Gradient.Stop(color: .liqScannerGround, location: 0.7),
                    Gradient.Stop(color: .liqScannerGround, location: 1),
                ], center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5)
                    .frame(width: g.size.width * 2.4, height: g.size.height * 1.6)
                    .position(x: g.size.width * 0.5, y: g.size.height * 0.4)
            }
            .frame(width: g.size.width, height: g.size.height)
            .clipped()
        }
        .accessibilityHidden(true)
    }
}

/// The frame, at the side its parent gives it: the camera (or the reference's 4 % fill) clipped to 24, the corners, O's
/// line.
private struct ScannerViewfinder: View {
    let line: Bool
    let preview: AnyView?

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .topLeading) {
                ZStack {
                    RoundedRectangle(cornerRadius: scannerFrameRadius).fill(Color.white.opacity(0.04))
                    if let preview { preview }
                }
                .clipShape(RoundedRectangle(cornerRadius: scannerFrameRadius))
                ScannerCorners()
                if line { ScanLine(side: min(g.size.width, g.size.height)) }
            }
            .frame(width: g.size.width, height: g.size.height)
        }
        .fitAnchor(FitAnchorID.imHereViewfinder)
        .accessibilityHidden(true)
    }
}

/// The corners: each a 34 box with two 4 white borders meeting in a 22 outer radius. Drawn as one stroke per corner
/// along the border's middle (2 in from the edge, radius 20), square-ended at the arm's 34, as CSS ends a border.
private struct ScannerCorners: View {
    var body: some View {
        Canvas { context, size in
            let w = scannerCornerStroke
            let half = w / 2
            let arm = scannerCorner
            let r = scannerCornerRadius - half
            var path = Path()
            path.move(to: CGPoint(x: half, y: arm))
            path.addLine(to: CGPoint(x: half, y: half + r))
            path.addArc(tangent1End: CGPoint(x: half, y: half), tangent2End: CGPoint(x: half + r, y: half), radius: r)
            path.addLine(to: CGPoint(x: arm, y: half))
            for turn in [0.0, 90.0, 180.0, 270.0] {
                var turned = context
                turned.translateBy(x: size.width / 2, y: size.height / 2)
                turned.rotate(by: .degrees(turn))
                turned.translateBy(x: -size.width / 2, y: -size.height / 2)
                turned.stroke(path, with: .color(.white), style: StrokeStyle(lineWidth: w, lineCap: .butt))
            }
        }
    }
}

/// O's line: 2 tall, inset 22 each side, orange with a 12 glow; sweeping the frame on CSS `ease`, back and forth, or
/// still across its middle (`top: 50%`) under reduced motion.
private struct ScanLine: View {
    let side: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The sweep's phase: local and disposable, the one thing a view may hold.
    @State private var down = false

    var body: some View {
        let lowest = side - scannerLineInset - 2
        Rectangle()
            .fill(Color.liqOrange)
            .frame(height: 2)
            .shadow(color: Color.liqOrange, radius: 6)
            .padding(.horizontal, scannerLineInset)
            .offset(y: reduceMotion ? side / 2 : (down ? lowest : scannerLineInset))
            .fitAnchor(FitAnchorID.imHereScanLine)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(Motion.cssEase(Motion.scanSweep).repeatForever(autoreverses: true)) { down = true }
            }
    }
}

/// P's red box, announced as it appears (`role="alert"`).
private struct ScannerError: View {
    let text: String

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14)
        HStack(alignment: .top, spacing: 9) {
            BrandIconView(icon: .alertCircle, size: 17, stroke: 2.2, tint: .white)
                .padding(.top, 1)
                .accessibilityHidden(true)
            PrettyText(text, font: chatFont(PS.manropeSemi, 14, .semibold), lineHeight: 14 * 1.4, color: .white)
        }
        // 12 14, plus the 1 pt border CSS counts in the box.
        .padding(.horizontal, 15)
        .padding(.vertical, 13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(shape.fill(Color.liqDanger.opacity(0.18)))
        .overlay(shape.strokeBorder(Color.liqDanger.opacity(0.45), lineWidth: 1))
        .accessibilityElement(children: .combine)
        .fitAnchor(FitAnchorID.imHereScanError)
        .onAppear { UIAccessibility.post(notification: .announcement, argument: text) }
    }
}

// MARK: - the camera

/// The scanner with the camera: the permission asked as it opens, the back camera's picture in the viewfinder and its
/// reads to a `QrScanSession` made for this opening. `failed` is P (a code the server refused); `scanning` is the
/// model's `ui.scanning`; `onCode` is `scan(token)`.
///
/// It holds the camera and the permission as it last read them: both are this opening's alone, end when it closes, and
/// nothing above it reads them -- the platform's half, as `MediaCaptureView` holds its own (CLAUDE.md's "genuinely
/// local").
struct ImHereCameraScanner: View {
    let name: String
    let failed: Bool
    let scanning: () -> Bool
    let onCode: (String) -> Void
    let onCancel: () -> Void
    let onRetry: () -> Void

    @State private var camera: QrCamera?
    @State private var granted = false
    @State private var denied = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ImHereScanner(name: name, error: failed || denied, onCancel: onCancel,
                      // Denied, Try again reads the permission again, asks while the system still would, then opens Settings.
                      onRetry: { if granted { onRetry() } else { askAgain() } },
                      preview: granted ? camera.map({ AnyView(CameraPreview(session: $0.session)) }) : nil)
            .onAppear { opened() }
            .onDisappear { camera?.close() }
            // Granted in Settings while away: the camera opens on the way back.
            .onChange(of: scenePhase) { _, phase in
                if phase == .active && !granted && AVCaptureDevice.authorizationStatus(for: .video) == .authorized {
                    grant()
                }
            }
    }

    private func opened() {
        if camera == nil { camera = QrCamera() }
        camera?.begin()
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: grant()
        case .notDetermined: request()
        default:
            granted = false
            denied = true
        }
    }

    private func askAgain() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: grant()
        case .notDetermined: request()
        default:
            // Refused (or restricted): the system never asks twice on iOS, so a Try again that only sets this flag again
            // is a dead button. The one way out is this app's Settings page; the scenePhase handler above grants the
            // camera on the way back.
            denied = true
            openAppSettings()
        }
    }

    /// The system's question. Its answer may land after the scanner closed: the camera then stays shut (`QrCamera`).
    private func request() {
        Task { @MainActor in
            let ok = await AVCaptureDevice.requestAccess(for: .video)
            if ok {
                grant()
            } else {
                granted = false
                denied = true
            }
        }
    }

    /// Safe twice (the permission alert's return to `.active` can land beside `request`'s answer): the camera starts once
    /// per opening (`QrCameraLifecycle`).
    private func grant() {
        granted = true
        denied = false
        camera?.start(QrScanSession(accepting: scanning, deliver: onCode))
    }
}

/// What the scanner's camera is asked to do, decided with no camera (the review of 6b, I1): one start per opening and only
/// while the scanner is up -- a second grant, or one answered after the scanner left, starts nothing -- and a stop on
/// every close, sent even when no start has finished, because `QrCameraRunner` runs them in the order they were sent.
/// Android binds its controller to the scanner and unbinds it on dispose; this is that rule, testable.
struct QrCameraLifecycle: Equatable, Sendable {
    enum Run: Equatable, Sendable { case start, stop }

    private(set) var isOpen = false
    private(set) var started = false

    /// The scanner is on screen.
    mutating func begin() { isOpen = true }

    /// The permission is held: `.start` once while the scanner is up, nil otherwise.
    mutating func grant() -> Run? {
        guard isOpen, !started else { return nil }
        started = true
        return .start
    }

    /// The scanner left: always `.stop`.
    mutating func close() -> Run {
        isOpen = false
        started = false
        return .stop
    }
}

/// Runs the camera's starts and stops one after another, in the order sent, off the main actor -- Apple's one serial line
/// for a capture session (AVCam), as the one consumer of one stream: a stop sent while `startRunning` is still blocking
/// runs after it, never beside it, so a quick ✕ cannot leave the camera on. After `finish`, the next `send` opens a new
/// line that waits for the last one to drain. No queue hop: the concurrency checker bans `DispatchQueue`.
@MainActor
final class QrCameraRunner {
    private let start: @Sendable () -> Void
    private let stop: @Sendable () -> Void
    private var runs: AsyncStream<QrCameraLifecycle.Run>.Continuation?
    private var worker: Task<Void, Never>?

    init(start: @escaping @Sendable () -> Void, stop: @escaping @Sendable () -> Void) {
        self.start = start
        self.stop = stop
    }

    func send(_ run: QrCameraLifecycle.Run) {
        if runs == nil {
            let (stream, continuation) = AsyncStream.makeStream(of: QrCameraLifecycle.Run.self)
            let start = self.start
            let stop = self.stop
            let previous = worker
            worker = Task.detached(priority: .userInitiated) {
                await previous?.value
                for await run in stream {
                    switch run {
                    case .start: start()
                    case .stop: stop()
                    }
                }
            }
            runs = continuation
        }
        runs?.yield(run)
    }

    /// No more runs on this line: what was sent still runs, then the line ends.
    func finish() {
        runs?.finish()
        runs = nil
    }

    /// Every run sent so far has run (the line is finished first). For the tests.
    func drained() async {
        let last = worker
        finish()
        await last?.value
    }
}

/// The back camera (or whichever exists), metadata only, QR only, started while the scanner is up and stopped with it,
/// so the camera is never open behind the Date screen. Each read goes to the session made for this opening, on the main
/// queue (`QrScanSession` is the main actor's). The delegate is set on each start and cleared on close, so the output
/// never holds this object after the scanner left.
@MainActor
final class QrCamera: NSObject, AVCaptureMetadataOutputObjectsDelegate {
    let session = AVCaptureSession()
    private let output = AVCaptureMetadataOutput()
    private var configured = false
    private var lifecycle = QrCameraLifecycle()
    private var reads: QrScanSession?
    private var runner: QrCameraRunner?

    /// The scanner is on screen.
    func begin() {
        lifecycle.begin()
    }

    /// The permission is held: configure once, start once, and send each read to `reads`.
    func start(_ reads: QrScanSession) {
        guard lifecycle.grant() != nil else { return }
        self.reads = reads
        if !configured { configure() }
        output.setMetadataObjectsDelegate(self, queue: .main)
        line().send(.start)
    }

    /// The scanner left: nothing more is read, the output lets go of this object, and the camera stops -- after any start
    /// still in flight.
    func close() {
        let run = lifecycle.close()
        reads = nil
        output.setMetadataObjectsDelegate(nil, queue: nil)
        guard configured else { return }
        line().send(run)
        runner?.finish()
    }

    /// The session's one line: `startRunning` only if it is not running, `stopRunning` always.
    private func line() -> QrCameraRunner {
        if let runner { return runner }
        let session = self.session
        let made = QrCameraRunner(start: { if !session.isRunning { session.startRunning() } },
                                  stop: { session.stopRunning() })
        runner = made
        return made
    }

    private func configure() {
        configured = true
        session.beginConfiguration()
        let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
            ?? AVCaptureDevice.default(for: .video)
        if let device, let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input) {
            session.addInput(input)
        }
        if session.canAddOutput(output) {
            session.addOutput(output)
            // Asking for a type the output does not offer raises: it offers QR only once a camera is in.
            if output.availableMetadataObjectTypes.contains(.qr) { output.metadataObjectTypes = [.qr] }
        }
        session.commitConfiguration()
    }

    /// The output's reads arrive on the main queue (set in `start`), so the main actor is where they already are.
    nonisolated func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject],
                                    from connection: AVCaptureConnection) {
        let text = metadataObjects.lazy.compactMap { ($0 as? AVMetadataMachineReadableCodeObject)?.stringValue }.first
        MainActor.assumeIsolated { self.deliver(text) }
    }

    private func deliver(_ text: String?) {
        reads?.onFrame { text }
    }
}

#Preview("I'm here · O · 320") {
    ImHereScanner(name: "Leonie", error: false, onCancel: {}, onRetry: {})
        .frame(width: 320, height: 686)
}

#Preview("I'm here · P · 430") {
    ImHereScanner(name: "Leonie", error: true, onCancel: {}, onRetry: {})
        .frame(width: 430, height: 932)
}
