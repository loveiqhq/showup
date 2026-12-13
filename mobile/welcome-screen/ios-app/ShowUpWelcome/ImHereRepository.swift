// ImHereRepository.swift
// ShowUp · what I'm here asks the backend, and the 5 s re-read (SHOWUP-211, R6, D1). Android's `ImHereRepository.kt`.
//
// Every call goes through the GENERATED client: `tapImHere`, `getImHereCode`, `scanImHereCode`,
// `confirmPartnerImHere`. Nothing here describes a URL or a request body. The four answer the caller's own `imHere`
// block (never a method, a distance or an id); a refusal is a 409 whose body `code` says why. The contract documents
// 200 / 400 / 401 / 500 only, so a 409, 403 or 404 arrives as the client's `undocumented` case, and its body text is
// read at the call site (no OpenAPIRuntime type is named here, as in `DateEndRepository`).
//
// THE FIX GOES TO THE SERVER AND NOWHERE ELSE. The location is put in the request body here and is never logged,
// reported or kept; the server measures it and stores nothing when it is too far.

import Foundation
import ShowUpAPI

/// Why the server stored nothing (each a 409 `code`, R6). `unknown` is a code this app does not know yet.
enum ImHereRefusal: String, CaseIterable, Sendable {
    /// The server's clock (or the trusted tap time) is outside meet − 10 … meet + 30, or a scan before meet − 10.
    case outsideWindow = "outside_window"
    /// More than 50 m from the meeting point. The answer never says how far.
    case tooFar = "too_far"
    /// The fix reported an accuracy worse than 100 m (A3): the same sheet as no fix, nothing stored.
    case inaccurate = "inaccurate"
    /// The date is over, cancelled, or not the viewer's.
    case notActive = "not_active"
    /// Not the other person's valid code for this date (malformed, forged, expired, your own, another date's).
    case badCode = "bad_code"
    /// "{name} is here" before your own I'm here.
    case notYetHere = "not_yet_here"
    case unknown = "unknown"

    var wire: String { rawValue }

    static func fromWire(_ code: String?) -> ImHereRefusal { code.flatMap(ImHereRefusal.init(rawValue:)) ?? .unknown }
}

/// What a tap, a scan or a confirm came back with.
enum ImHereResult: Equatable, Sendable {
    /// The caller's block after the call: stored now, or already stored before it (a resend answers the same).
    case stored(ImHere)
    case refused(ImHereRefusal)
    /// No answer (`network`) or one that is not a success: nothing is known to be stored.
    case failed(CallFailure)
}

/// What asking for the viewer's own code came back with. Android's `CodeResult`; named apart here because the module
/// already has a `CodeResult` (the OTP's, in `ProfileAnalytics.swift`). Neither description prints the code, as
/// `QrCode`'s do not.
enum ImHereCodeResult: Equatable, Sendable, CustomStringConvertible, CustomDebugStringConvertible {
    /// The signed token to draw as a QR (71 characters), valid for the other person until `expiresAt`.
    case issued(code: String, expiresAt: Date)
    case refused(ImHereRefusal)
    case failed(CallFailure)

    var description: String {
        switch self {
        case .issued(_, let expiresAt): return "issued(<code>, expiresAt: \(expiresAt))"
        case .refused(let refusal): return "refused(\(refusal.wire))"
        case .failed(let failure): return "failed(\(failure))"
        }
    }

    var debugDescription: String { description }
}

/// I'm here's calls, behind a protocol so the model is tested with no network. Android's `ImHereStore`.
protocol ImHereStoring: Sendable {
    /// The I'm here tap: the fix, where it started, the phone's clock and the tap's id. A resend under the same
    /// `clientId` (Try again after F) is answered with the stored state, as is any tap once the viewer is stored.
    func tap(dateId: String, fix: LocationFix, entry: ImHereEntry, clientTime: Date, clientId: String) async -> ImHereResult
    /// The viewer's own signed code, for H, I and L.
    func code(dateId: String) async -> ImHereCodeResult
    /// The other person's code exactly as read.
    func scan(dateId: String, code: String) async -> ImHereResult
    /// "Yes, {name} is here": the viewer confirms the other person. No undo.
    func confirmPartner(dateId: String) async -> ImHereResult
}

/// The four routes over the generated client. Android's `ApiImHereStore`.
struct ImHereRepository: ImHereStoring {
    let api: ShowUpAPI

    func tap(dateId: String, fix: LocationFix, entry: ImHereEntry, clientTime: Date, clientId: String) async -> ImHereResult {
        // By wire value, not case name: a regenerated enum case must not change what is sent.
        guard let wire = Components.Schemas.ImHereEntry(rawValue: entry.wire), let uuid = UUID(uuidString: clientId) else {
            return .failed(.server)
        }
        let dto = Components.Schemas.CreateImHereDto(
            accuracyM: fix.accuracyM,
            clientId: Self.wire(clientId, uuid),
            clientTime: clientTime,
            entry: .init(value1: wire),
            latitude: fix.latitude,
            longitude: fix.longitude)
        // A 400 on a tap is a body the server would not take: not saved, as no answer is.
        let badRequest = ImHereResult.failed(.server)
        do {
            switch try await api.client.tapImHere(path: .init(id: dateId), body: .json(dto)) {
            case .ok(let ok):
                return .stored(ImHere(try ok.body.json))
            case .badRequest:
                return badRequest
            case let .undocumented(statusCode, payload):
                var text = ""
                if statusCode == 409, let body = payload.body { text = (try? await String(collecting: body, upTo: 8 * 1024)) ?? "" }
                return Self.refused(statusCode, text: text)
            default:
                return .failed(.server)
            }
        } catch {
            return Self.thrown(error, badRequest: badRequest)
        }
    }

    func code(dateId: String) async -> ImHereCodeResult {
        do {
            switch try await api.client.getImHereCode(path: .init(id: dateId)) {
            case .ok(let ok):
                let body = try ok.body.json
                return .issued(code: body.code, expiresAt: body.expiresAt)
            case let .undocumented(statusCode, payload):
                var text = ""
                if statusCode == 409, let body = payload.body { text = (try? await String(collecting: body, upTo: 8 * 1024)) ?? "" }
                if let refusal = Self.refusal(statusCode, text: text) { return .refused(refusal) }
                return .failed(.server)
            default:
                return .failed(.server)
            }
        } catch {
            if let status = ShowUpAPI.responseStatus(error), let refusal = Self.refusal(status, text: "") {
                return .refused(refusal)
            }
            return .failed(Self.failure(error))
        }
    }

    func scan(dateId: String, code: String) async -> ImHereResult {
        // A 400 on a scan can only be the code itself (its one field, e.g. longer than the server reads): a bad code.
        let badRequest = ImHereResult.refused(.badCode)
        do {
            switch try await api.client.scanImHereCode(path: .init(id: dateId),
                                                       body: .json(Components.Schemas.ImHereScanDto(code: code))) {
            case .ok(let ok):
                return .stored(ImHere(try ok.body.json))
            case .badRequest:
                return badRequest
            case let .undocumented(statusCode, payload):
                var text = ""
                if statusCode == 409, let body = payload.body { text = (try? await String(collecting: body, upTo: 8 * 1024)) ?? "" }
                return Self.refused(statusCode, text: text)
            default:
                return .failed(.server)
            }
        } catch {
            return Self.thrown(error, badRequest: badRequest)
        }
    }

    func confirmPartner(dateId: String) async -> ImHereResult {
        let badRequest = ImHereResult.failed(.server)
        do {
            switch try await api.client.confirmPartnerImHere(path: .init(id: dateId)) {
            case .ok(let ok):
                return .stored(ImHere(try ok.body.json))
            case .badRequest:
                return badRequest
            case let .undocumented(statusCode, payload):
                var text = ""
                if statusCode == 409, let body = payload.body { text = (try? await String(collecting: body, upTo: 8 * 1024)) ?? "" }
                return Self.refused(statusCode, text: text)
            default:
                return .failed(.server)
            }
        } catch {
            return Self.thrown(error, badRequest: badRequest)
        }
    }

    /// 409 is its body's refusal code; 403 / 404 is `notActive` (the date is not, or no longer, the viewer's, and a
    /// re-read says what it is); anything else is no refusal.
    static func refusal(_ statusCode: Int, text: String) -> ImHereRefusal? {
        switch statusCode {
        case 409: return ImHereRefusal.fromWire(refusalCode(statusCode, text: text))
        case 403, 404: return .notActive
        default: return nil
        }
    }

    /// An undocumented answer: its refusal, or the server's failure.
    private static func refused(_ statusCode: Int, text: String) -> ImHereResult {
        if let refusal = refusal(statusCode, text: text) { return .refused(refusal) }
        return .failed(.server)
    }

    /// A call that threw. A 400 the client could not decode (a body without the error fields) is still a 400; any other
    /// answer that could not be read is the server's; no answer at all is the network's.
    private static func thrown(_ error: any Error, badRequest: ImHereResult) -> ImHereResult {
        if let status = ShowUpAPI.responseStatus(error) {
            if status == 400 { return badRequest }
            return refused(status, text: "")
        }
        return .failed(failure(error))
    }

    /// No response is `network`; a response that could not be read is the server's.
    private static func failure(_ error: any Error) -> CallFailure {
        ShowUpAPI.isNoResponse(error) ? .network : .server
    }

    /// `clientId` as the generated request types it: the contract says `format: uuid`, which this generator reads as a
    /// string and a later one may read as `UUID` (`ChatRepository.wire`).
    private static func wire(_ text: String, _ uuid: UUID) -> String { text }
    private static func wire(_ text: String, _ uuid: UUID) -> UUID { uuid }
}

extension ImHere {
    /// The payload's block in the app's own types; the Date screen's read and every I'm here answer go through it.
    init(_ dto: Components.Schemas.ImHereDto) {
        self.init(state: ImHereState.fromWire(dto.state.value1.rawValue),
                  met: dto.met,
                  window: ImHereWindow.fromWire(dto.window.value1.rawValue) ?? .before,
                  opensAt: dto.opensAt,
                  closesAt: dto.closesAt,
                  partnerHere: dto.partnerHere,
                  partnerHereAt: dto.partnerHereAt,
                  iceBreakerId: dto.iceBreakerId)
    }
}

/// The 5 s re-read (D1, "at once" = push plus a short refresh loop): while the Date screen or one of its I'm here
/// overlays is open, `tick` runs every `periodMs`, so the other person's I'm here, scan or confirm reaches this phone
/// within seconds even when the push does not. A ticker rather than a timer: its wait is injected, so a test steps it
/// one period at a time, and `stop` cancels it. `start` twice is one loop. Android's `RefreshTicker`.
///
/// `tick` answers whether its owner is still there: a `@MainActor` deinit cannot reach this task (see `ChatModel`), so
/// an owner that is gone ends the loop by answering false instead of being ticked every 5 s for nothing.
@MainActor
final class RefreshTicker {
    private let periodMs: Int
    private let sleep: @Sendable (Int) async -> Void
    private let tick: @MainActor @Sendable () -> Bool
    private var task: Task<Void, Never>?

    init(periodMs: Int = imHereRefreshMs,
         sleep: @escaping @Sendable (Int) async -> Void = { ms in
             try? await Task.sleep(nanoseconds: UInt64(ms) * 1_000_000)
         },
         tick: @escaping @MainActor @Sendable () -> Bool) {
        self.periodMs = periodMs
        self.sleep = sleep
        self.tick = tick
    }

    var running: Bool { task != nil }

    func start() {
        if running { return }
        let sleep = self.sleep
        let period = periodMs
        let tick = self.tick
        task = Task { @MainActor in
            while !Task.isCancelled {
                await sleep(period)
                // Stopped during the wait: the screen has gone, nothing is read.
                if Task.isCancelled || !tick() { return }
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }
}
