// DateEndRepository.swift
// ShowUp · End date, Stay for now and Cancel (SHOWUP-197, SHOWUP-198)
//
// Every call goes through the GENERATED client. The 409 refusals carry their reason in the body's `code`; it is
// read here and handed on as a string, so a screen decides what each one says. Android's `DateEndRepository.kt`.

import Foundation
import ShowUpAPI

/// How the viewer ends the date (registry section 43). The raw value is the wire value.
enum EndReason: String, CaseIterable, Sendable { case met, partnerNoShow = "partner_no_show", uncomfortable }

/// Where the end started (registry section 45). The raw value is the wire value. `checkin_bar_link` is retired
/// (SHOWUP-213, R9): the Check-in bar it hung from is gone, so a client can no longer send it.
enum EndEntry: String, CaseIterable, Sendable {
    case endDateBar = "end_date_bar", report
}

/// Where the cancel started (registry section 55). The raw value is the wire value. A client sends `cancel_link` or
/// `calloff_card` (the declined call-off card, Date 11); `calloff_expired` is the server's alone and only ever read.
enum CancelEntry: String, CaseIterable, Hashable, Sendable {
    case cancelLink = "cancel_link", calloffCard = "calloff_card", calloffExpired = "calloff_expired"

    static func fromWire(_ wire: String?) -> CancelEntry? { wire.flatMap(CancelEntry.init(rawValue:)) }
}

/// The code of a refusal that is a 404: the server has the end and cancel routes switched off.
let refusedNotFound = "not_found"

/// The code of a 409 whose body named none.
let refusedUnknown = "unknown"

/// What `End date` came back with. Named apart from the chat's `EndResult`, which is Date 02's.
enum EndDateResult: Equatable, Sendable {
    case ended(EndedOutcome)
    /// 409 `date_not_active`, `not_checked_in`, `before_meet`, `before_no_show_time` or `met_for_a_fact`; or
    /// `refusedNotFound` when the switch is off.
    case refused(code: String)
    case failed(CallFailure)
}

/// What `Cancel my date` came back with.
enum CancelResult: Equatable, Sendable {
    case cancelled(EndedOutcome)
    /// 409 `date_not_active`, `checked_in` or `cancel_link_gone`; or `refusedNotFound` when the switch is off.
    case refused(code: String)
    case failed(CallFailure)
}

/// End date and Stay for now, behind a protocol so the models are tested with no network.
protocol DateEndStoring: Sendable {
    func end(dateId: String, reason: EndReason, entry: EndEntry) async -> EndDateResult
    /// "Stay for now": an internal flag the date keeps. True when it landed; the caller does not block on it.
    func flagDiscomfort(dateId: String) async -> Bool
}

/// Cancel from the red link, behind a protocol for the same reason. `message` is the person's own text, sent as typed:
/// the server trims it and holds it to 20 to 300 UTF-16 units. It is never logged and never an analytics property.
protocol CancelStoring: Sendable {
    func cancel(dateId: String, message: String) async -> CancelResult
    /// The same cancel with where it started: `cancel_link` from the red link, `calloff_card` from the declined call-off card
    /// (Date 11). The default forwards to the red link's call, so a store that only knows that one still compiles.
    func cancel(dateId: String, message: String, entry: CancelEntry) async -> CancelResult
}

extension CancelStoring {
    func cancel(dateId: String, message: String, entry: CancelEntry) async -> CancelResult {
        await cancel(dateId: dateId, message: message)
    }
}

extension EndedOutcome {
    /// The ended payload, read into the app's own types. The photo path becomes a loadable URL here.
    init(_ dto: Components.Schemas.EndedOutcomeDto, api: ShowUpAPI) {
        self.init(dateId: dto.dateId, name: dto.name, endedByYou: dto.endedByYou,
                  photoUrl: dto.photoUrl.flatMap { api.absoluteURL($0) },
                  reason: OutcomeReason.fromWire(dto.reason.value1.rawValue),
                  partnerScreen: PartnerScreen.fromWire(dto.partnerScreen?.value1.rawValue),
                  metConfirmed: dto.metConfirmed ?? false,
                  // A time the server sent that does not parse is the same as none: the screen drops it rather than show a guess.
                  meetAt: dto.meetAt.flatMap(parseMeetAt),
                  // Date 07 G / H, both optional on the wire: an older server sends neither.
                  cancelMessage: dto.cancelMessage,
                  youWereHere: dto.youWereHere ?? false,
                  // Date 11, both optional on the wire. By wire value, not case name; a value this build cannot name is none.
                  matchAgain: MatchAgainAnswer.fromWire(dto.matchAgain?.value1.rawValue),
                  cancelEntry: CancelEntry.fromWire(dto.cancelEntry?.value1.rawValue),
                  endCase: EndCase.fromWire(dto.endCase?.value1.rawValue))
    }
}

/// The refusal code of a 404 or 409: the body's `code`, or its `error`, which carries the same. The body text is
/// read at the call site, so no OpenAPIRuntime type is named here.
func refusalCode(_ statusCode: Int, text: String) -> String {
    if statusCode == 404 { return refusedNotFound }
    guard let object = try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any],
          let code = (object["code"] as? String) ?? (object["error"] as? String), !code.isEmpty
    else { return refusedUnknown }
    return code
}

struct DateEndRepository: DateEndStoring {
    let api: ShowUpAPI

    func end(dateId: String, reason: EndReason, entry: EndEntry) async -> EndDateResult {
        // By wire value, not case name: a regenerated enum case must not change what is sent.
        guard let wireReason = Components.Schemas.DateEndReason(rawValue: reason.rawValue),
              let wireEntry = Components.Schemas.EndEntry(rawValue: entry.rawValue)
        else { return .failed(.server) }
        let dto = Components.Schemas.EndDateDto(entry: .init(value1: wireEntry), reason: .init(value1: wireReason))
        do {
            switch try await api.client.endDate(path: .init(id: dateId), body: .json(dto)) {
            case .ok(let ok):
                return .ended(EndedOutcome(try ok.body.json, api: api))
            case let .undocumented(statusCode, payload) where statusCode == 409 || statusCode == 404:
                var text = ""
                if let body = payload.body { text = (try? await String(collecting: body, upTo: 8 * 1024)) ?? "" }
                return .refused(code: refusalCode(statusCode, text: text))
            default:
                return .failed(.server)
            }
        } catch {
            return .failed(ShowUpAPI.isNoResponse(error) ? .network : .server)
        }
    }

    func flagDiscomfort(dateId: String) async -> Bool {
        guard case .noContent? = try? await api.client.flagDateDiscomfort(path: .init(id: dateId)) else { return false }
        return true
    }
}

struct CancelRepository: CancelStoring {
    let api: ShowUpAPI

    func cancel(dateId: String, message: String) async -> CancelResult {
        await cancel(dateId: dateId, message: message, entry: .cancelLink)
    }

    func cancel(dateId: String, message: String, entry: CancelEntry) async -> CancelResult {
        // By wire value, not case name: a regenerated enum case must not change what is sent. `calloff_expired` is the
        // server's alone: a client never sends it.
        guard entry != .calloffExpired, let wireEntry = Components.Schemas.CancelEntry(rawValue: entry.rawValue) else {
            return .failed(.server)
        }
        let dto = Components.Schemas.CancelDateDto(entry: .init(value1: wireEntry), message: message)
        do {
            switch try await api.client.cancelDate(path: .init(id: dateId), body: .json(dto)) {
            case .ok(let ok):
                return .cancelled(EndedOutcome(try ok.body.json, api: api))
            case let .undocumented(statusCode, payload) where statusCode == 409 || statusCode == 404:
                var text = ""
                if let body = payload.body { text = (try? await String(collecting: body, upTo: 8 * 1024)) ?? "" }
                return .refused(code: refusalCode(statusCode, text: text))
            default:
                return .failed(.server)
            }
        } catch {
            return .failed(ShowUpAPI.isNoResponse(error) ? .network : .server)
        }
    }
}
