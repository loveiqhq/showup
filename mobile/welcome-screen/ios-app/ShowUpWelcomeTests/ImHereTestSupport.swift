// ImHereTestSupport.swift
// ShowUp · what the I'm here suites share (SHOWUP-211): the handoff files they read and the regular expressions they
// read them with; the fake store, reader and dates (Android's `FakeImHereStore`, `imHereBlock` and `hereAt`); and the
// events as comparable lines. Android's tests read the same files by a path relative to the Gradle module.

import Foundation
import XCTest
@testable import ShowUpWelcome

// MARK: - the handoff

/// A file of `design_handoff_showup/`, found from this source file's own path: the simulator reads the Mac's disk, as
/// `MatchMateCardTests` reads the app's sources. ShowUpWelcomeTests → ios-app → welcome-screen → mobile → the repo.
func handoff(_ relative: String) -> URL {
    var url = URL(fileURLWithPath: #filePath)
    for _ in 0..<5 { url.deleteLastPathComponent() }
    return url.appendingPathComponent("design_handoff_showup").appendingPathComponent(relative)
}

/// A handoff JSON file as an object.
func handoffJSON(_ relative: String) throws -> [String: Any] {
    let data = try Data(contentsOf: handoff(relative))
    return try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any], relative)
}

/// Every match of `pattern` in `text`: its first group when it has one, else the whole match.
func regexMatches(_ pattern: String, in text: String) -> [String] {
    // A pattern that does not compile must fail the test, not pass every "finds nothing" check.
    guard let regex = try? NSRegularExpression(pattern: pattern) else {
        XCTFail("not a regular expression: \(pattern)")
        return []
    }
    let ns = text as NSString
    return regex.matches(in: text, range: NSRange(location: 0, length: ns.length)).map { match in
        let group = match.numberOfRanges > 1 ? match.range(at: 1) : match.range
        // An optional group that took no part has no range: the whole match stands for it.
        return ns.substring(with: group.location == NSNotFound ? match.range : group)
    }
}

/// Whether `pattern` matches anywhere in `text`.
func regexFinds(_ pattern: String, in text: String) -> Bool { !regexMatches(pattern, in: text).isEmpty }

// MARK: - the dates

/// 2026-12-08T18:00:00Z: a 19:00 Berlin date, its window 18:50–19:30.
let imHereMeet = Date(timeIntervalSince1970: 1_796_752_800)

/// A token in the server's alphabet, as the fake store issues it: 69 characters, Android's `TOKEN` literal (the
/// server's own are 71, `sampleToken`; no test here reads the length of this one).
let imHereTestToken = "AQ8xYz-0123456789_abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXY"

/// The fix every I'm here test reads, at file scope so the fake reader's closures can reach it.
let imHereTestFix = LocationFix(latitude: 52.5186, longitude: 13.3761, accuracyM: 8)

/// The viewer's block as the server would answer it. `partnerHere` defaults to "both are here".
func imHereBlock(_ state: ImHereState = ImHereState.none, met: Bool = false, partnerHere: Bool? = nil,
                 meetAt: Date = imHereMeet, iceBreakerId: String? = nil) -> ImHere {
    let partner = partnerHere ?? (state == .both)
    return ImHere(state: state, met: met, window: .open, opensAt: opensAt(meetAt), closesAt: closesAt(meetAt),
                  partnerHere: partner, partnerHereAt: partner ? meetAt.addingTimeInterval(-120) : nil,
                  iceBreakerId: iceBreakerId)
}

/// The block of a date meeting at `meetAt`: the window from it, the viewer's own I'm here stored when `you`, the other
/// person's at `partnerAt`. Both stored is `both`; `met` is a scan or a confirm. Android's `hereAt`.
func hereAt(_ meetAt: Date, you: Bool = false, partnerAt: Date? = nil, met: Bool = false) -> ImHere {
    var here = ImHere.initial(meetAt)
    if you { here.state = partnerAt == nil ? .you : .both }
    here.met = met
    here.partnerHere = partnerAt != nil
    here.partnerHereAt = partnerAt
    return here
}

/// A date with Leonie at Cafe Krone carrying `imHere`.
func imHereDate(id: String = "d1", imHere: ImHere = imHereBlock(), meetAt: Date = imHereMeet,
                change: DateChange? = nil, endsEnabled: Bool = false, changeAllowed: Bool = false) -> ActiveDate {
    ActiveDate(id: id, meetAt: meetAt, meetDay: "today", unlockAt: meetAt.addingTimeInterval(-90 * 60), coordinateOpen: true,
               place: DatePlace(name: "Cafe Krone", address: nil),
               match: DateMatch(userId: "u2", name: "Leonie", age: 28, district: nil, distanceKm: 1, photoUrl: nil,
                                showUp: ShowUpRecord(confirmed: 4, counted: 5)),
               motivationYou: nil, motivationThem: nil, sharedVibes: [], sharedInterests: [], unread: nil,
               chatTutorialSeen: true, change: change,
               endsEnabled: endsEnabled, imHereBlock: imHere, changeAllowed: changeAllowed)
}

// MARK: - the fakes

/// The store, answering what each test queued (and by default: a tap stores `you`, a scan or a confirm `both` and met,
/// the code is issued), and recording what reached it.
actor FakeImHereStore: ImHereStoring {
    struct Tap: Equatable, Sendable {
        let dateId: String
        let fix: LocationFix
        let entry: ImHereEntry
        let clientTime: Date
        let clientId: String
    }

    private(set) var taps: [Tap] = []
    private(set) var scans: [String] = []
    private(set) var confirms = 0
    private(set) var codes = 0
    private var tapAnswers: [ImHereResult] = []
    private var scanAnswers: [ImHereResult] = []
    private var confirmAnswers: [ImHereResult] = []
    private var codeAnswers: [ImHereCodeResult] = []
    /// When set, a scan or a confirm waits for it: the request is "on its way".
    private var hold: ReadGate?

    func queueTaps(_ answers: [ImHereResult]) { tapAnswers += answers }
    func queueScans(_ answers: [ImHereResult]) { scanAnswers += answers }
    func queueConfirms(_ answers: [ImHereResult]) { confirmAnswers += answers }
    func queueCodes(_ answers: [ImHereCodeResult]) { codeAnswers += answers }
    func holdRequests(on gate: ReadGate) { hold = gate }

    func tap(dateId: String, fix: LocationFix, entry: ImHereEntry, clientTime: Date, clientId: String) async -> ImHereResult {
        taps.append(Tap(dateId: dateId, fix: fix, entry: entry, clientTime: clientTime, clientId: clientId))
        return tapAnswers.isEmpty ? .stored(imHereBlock(.you)) : tapAnswers.removeFirst()
    }

    func code(dateId: String) async -> ImHereCodeResult {
        codes += 1
        return codeAnswers.isEmpty
            ? .issued(code: imHereTestToken, expiresAt: imHereMeet.addingTimeInterval(7_200))
            : codeAnswers.removeFirst()
    }

    func scan(dateId: String, code: String) async -> ImHereResult {
        scans.append(code)
        if let hold { await hold.wait() }
        return scanAnswers.isEmpty ? .stored(imHereBlock(.both, met: true)) : scanAnswers.removeFirst()
    }

    func confirmPartner(dateId: String) async -> ImHereResult {
        confirms += 1
        if let hold { await hold.wait() }
        return confirmAnswers.isEmpty ? .stored(imHereBlock(.both, met: true)) : confirmAnswers.removeFirst()
    }
}

/// The location, answering what the test set (the fix by default) and counting the reads.
actor FakeImHereFixReader: LocationFixReading {
    private(set) var reads = 0
    private var answer: @Sendable () async -> LocationFix? = { imHereTestFix }

    func setAnswer(_ value: @escaping @Sendable () async -> LocationFix?) { answer = value }

    func fix() async -> LocationFix? {
        reads += 1
        return await answer()
    }
}

/// Whether the phone gives precise location, and how often it was asked. Main-actor so the model reads it where
/// `CLPreciseLocation` reads `CLLocationManager`.
@MainActor
final class FakePreciseLocation: PreciseLocation {
    var approximate = false
    private(set) var asked = 0

    func isApproximate() -> Bool {
        asked += 1
        return approximate
    }
}

// MARK: - the QR decoder on this runtime

/// The decoder reads a known-good code exactly -- or, on a simulator whose runtime reads none, the case is SKIPPED,
/// visibly in the result, rather than failed. CIDetector and Vision have both been reported to read nothing on some
/// simulator runtimes (Apple's forums: CIDetector QR on a simulator; Vision's "Could not create inference context"),
/// and the app never decodes an image -- its scanner is handed the text by `AVCaptureMetadataOutput` -- so a simulator
/// with no decoder says nothing about the app. On a device, or a simulator whose decoder works, every case runs and
/// this must read the token. Each decoding case calls it first; the drawing's own checks (the finder corners, the
/// format bits, the pixels) never depend on it.
func requireQrDecoder(token: String = sampleToken(11), size: Int = 43 * 6, file: StaticString = #filePath,
                      line: UInt = #line) throws {
    let pixels = try ImHereQr.pixels(try ImHereQr.encode(token), sizePx: size, quietModules: 3, dark: qrInk, light: qrWhite)
    let image = try XCTUnwrap(ImHereQr.cgImage(argb: pixels, width: size, height: size), file: file, line: line)
    let read = ImHereQr.decode(image)
    #if targetEnvironment(simulator)
    if read == nil {
        throw XCTSkip("CIDetector and Vision read no QR on this simulator runtime", file: file, line: line)
    }
    #endif
    XCTAssertEqual(read, token, "the decoder reads a good code", file: file, line: line)
}

// MARK: - the events

/// An event as one comparable line: its name, then its properties sorted by key.
func eventLine(_ name: String, _ properties: [String: any Sendable]) -> String {
    ([name] + properties.keys.sorted().map { key in "\(key)=\(properties[key].map { "\($0)" } ?? "nil")" })
        .joined(separator: " ")
}

/// `own` with the stamp every I'm here event carries (class 0).
func imHereStamped(_ own: [String: any Sendable]) -> [String: any Sendable] { own.merging(Stamp.of(0)) { first, _ in first } }
