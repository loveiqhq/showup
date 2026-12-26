// CallOffRepository.swift
// ShowUp · Call it off together and Match again (SHOWUP-215, Date 11)
//
// Every call goes through the GENERATED client. The three routes document their 409 as `.conflict`, with no body, so a refusal is read as
// the one fact it is -- the server holds a different state -- and the caller reads the date again and shows what it says now
// (the ticket's "the losing request is refused and that person sees the winning outcome"). The `code` rides along as a
// string only where a body supplied it. Android's `CallOffRepository.kt`.

import Foundation
import ShowUpAPI

/// The answer to a request (registry section 56). The raw value is the wire value.
enum CallOffChoice: String, CaseIterable, Sendable { case agree, keep }

/// Where the request was answered (registry section 57). The raw value is the wire value.
enum CallOffEntry: String, CaseIterable, Sendable { case chat, dateScreen = "date_screen" }

/// What `Call it off together` came back with.
enum CallOffRequestResult: Equatable, Sendable {
    case requested(CallOff)
    /// 409 `call_off_not_sender`, `call_off_exists`, `call_off_closed` or `date_not_active`: read the date again.
    case refused(code: String)
    case failed(CallFailure)
}

/// What `Agree` or `Keep the date` came back with. Exactly one of the two answers lands on a 200.
enum CallOffAnswerResult: Equatable, Sendable {
    /// After Keep: the request, now `kept`.
    case kept(CallOff)
    /// After Agree: the viewer's `called_off` outcome.
    case agreed(EndedOutcome)
    /// 409 `call_off_not_found`, `call_off_answered`, `call_off_expired`, `call_off_requester` or `date_not_active`.
    case refused(code: String)
    case failed(CallFailure)
}

/// What a Match again tap came back with.
enum MatchAgainResult: Equatable, Sendable {
    case stored
    /// 409 `match_again_closed` or `date_not_called_off`: the answer is locked, or the date was never called off.
    case refused(code: String)
    case failed(CallFailure)
}

/// The three calls, behind a protocol so the models are tested with no network.
protocol CallOffStoring: Sendable {
    func request(dateId: String) async -> CallOffRequestResult
    func answer(dateId: String, choice: CallOffChoice, entry: CallOffEntry) async -> CallOffAnswerResult
    /// A tap on Yes or No on J / K. Every tap is sent; the answer locks when the outcome is marked seen.
    func matchAgain(dateId: String, answer: MatchAgainAnswer) async -> MatchAgainResult
}

struct CallOffRepository: CallOffStoring {
    let api: ShowUpAPI

    func request(dateId: String) async -> CallOffRequestResult {
        do {
            switch try await api.client.requestDateCallOff(path: .init(id: dateId)) {
            case .ok(let ok):
                return .requested(CallOff(try ok.body.json))
            case .conflict:
                return .refused(code: refusedUnknown)
            case let .undocumented(statusCode, payload) where statusCode == 404:
                var text = ""
                if let body = payload.body { text = (try? await String(collecting: body, upTo: 8 * 1024)) ?? "" }
                return .refused(code: refusalCode(statusCode, text: text))
            default:
                return .failed(.server)
            }
        } catch {
            return .failed(Self.failure(error))
        }
    }

    func answer(dateId: String, choice: CallOffChoice, entry: CallOffEntry) async -> CallOffAnswerResult {
        // By wire value, not case name: a regenerated enum case must not change what is sent.
        guard let wireAnswer = Components.Schemas.CallOffAnswer(rawValue: choice.rawValue),
              let wireEntry = Components.Schemas.CallOffAnswerEntry(rawValue: entry.rawValue)
        else { return .failed(.server) }
        let dto = Components.Schemas.CallOffAnswerDto(answer: .init(value1: wireAnswer), entry: .init(value1: wireEntry))
        do {
            switch try await api.client.answerDateCallOff(path: .init(id: dateId), body: .json(dto)) {
            case .ok(let ok):
                let body = try ok.body.json
                // Exactly one is set. The viewer's outcome wins if a server ever sent both.
                if let ended = body.ended { return .agreed(EndedOutcome(ended, api: api)) }
                if let callOff = body.callOff { return .kept(CallOff(callOff)) }
                return .failed(.server)
            case .conflict:
                return .refused(code: refusedUnknown)
            case let .undocumented(statusCode, payload) where statusCode == 404:
                var text = ""
                if let body = payload.body { text = (try? await String(collecting: body, upTo: 8 * 1024)) ?? "" }
                return .refused(code: refusalCode(statusCode, text: text))
            default:
                return .failed(.server)
            }
        } catch {
            return .failed(Self.failure(error))
        }
    }

    func matchAgain(dateId: String, answer: MatchAgainAnswer) async -> MatchAgainResult {
        guard let wire = Components.Schemas.MatchAgainAnswer(rawValue: answer.rawValue) else { return .failed(.server) }
        let dto = Components.Schemas.MatchAgainDto(answer: .init(value1: wire))
        do {
            switch try await api.client.answerMatchAgain(path: .init(id: dateId), body: .json(dto)) {
            case .noContent:
                return .stored
            case .conflict:
                return .refused(code: refusedUnknown)
            case let .undocumented(statusCode, payload) where statusCode == 404:
                var text = ""
                if let body = payload.body { text = (try? await String(collecting: body, upTo: 8 * 1024)) ?? "" }
                return .refused(code: refusalCode(statusCode, text: text))
            default:
                return .failed(.server)
            }
        } catch {
            return .failed(Self.failure(error))
        }
    }

    /// No response is `network`; a response that could not be read is the server's.
    private static func failure(_ error: any Error) -> CallFailure {
        ShowUpAPI.isNoResponse(error) ? .network : .server
    }
}
