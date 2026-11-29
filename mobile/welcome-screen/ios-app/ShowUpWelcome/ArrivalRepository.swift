// ArrivalRepository.swift
// ShowUp · what the arrival check-in asks the backend (SHOWUP-195). Android's `ArrivalRepository.kt`.
//
// Every call goes through the GENERATED client. The dev partner check-in stays with the Date screen's dev
// routes on `DateStoring`.

import Foundation
import ShowUpAPI

/// What a check-in came back with.
enum CheckInResult: Equatable, Sendable {
    case stored
    /// 409: a committed check-in exists already (or the date is no longer on). The next date read says how.
    case alreadyCheckedIn
    case failed(CallFailure)
}

/// What a settled undo or commit says about the date. 409 `date_not_active` is the only refusal that matters to the
/// screen: the date is over (Date 08's partner end, Date 09's +2 h switch), so the gate reads it again (SHOWUP-200 M-1).
/// Every other 4xx is `done`: retrying it forever helps nobody.
enum ArrivalSettled: Equatable, Sendable {
    case done
    case dateNotActive
}

/// The arrival calls, behind a protocol so the gate is tested with no network.
protocol ArrivalStoring: Sendable {
    /// Stores the fix; the same `clientId` on a resend is stored once. A new one replaces an uncommitted check-in.
    func checkIn(dateId: String, fix: LocationFix, entry: ArrivalEntry, clientId: String) async -> CheckInResult
    /// Deletes an uncommitted check-in. Every 4xx (409: already committed, among them) is success: there is
    /// nothing left to retry; 409 `date_not_active` is `.dateNotActive`. Only no answer or a 5xx is a failure.
    func undo(dateId: String) async -> Result<ArrivalSettled, CallFailure>
    /// Tells the match. Every 4xx (404: nothing to commit) is success for the same reason.
    func commit(dateId: String) async -> Result<ArrivalSettled, CallFailure>
}

struct ArrivalRepository: ArrivalStoring {
    let api: ShowUpAPI

    func checkIn(dateId: String, fix: LocationFix, entry: ArrivalEntry, clientId: String) async -> CheckInResult {
        // By wire value, not case name: a regenerated enum case must not change what is sent.
        guard let wire = Components.Schemas.ArrivalEntry(rawValue: entry.wire), let uuid = UUID(uuidString: clientId) else {
            return .failed(.server)
        }
        let dto = Components.Schemas.CreateArrivalCheckInDto(
            accuracyM: fix.accuracyM,
            clientId: Self.wire(clientId, uuid),
            entry: Components.Schemas.CreateArrivalCheckInDto.entryPayload(value1: wire),
            latitude: fix.latitude,
            longitude: fix.longitude)
        do {
            switch try await api.client.createArrivalCheckIn(path: .init(id: dateId), body: .json(dto)) {
            case .created:
                return .stored
            case let .undocumented(statusCode, _) where statusCode == 409:
                return .alreadyCheckedIn
            default:
                return .failed(.server)
            }
        } catch {
            return .failed(Self.failure(error))
        }
    }

    func undo(dateId: String) async -> Result<ArrivalSettled, CallFailure> {
        do {
            switch try await api.client.undoArrivalCheckIn(path: .init(id: dateId)) {
            case .noContent, .badRequest, .unauthorized:
                return .success(.done)
            case let .undocumented(statusCode, payload):
                var text = ""
                if statusCode == 409, let body = payload.body { text = (try? await String(collecting: body, upTo: 8 * 1024)) ?? "" }
                return Self.settled(statusCode, text: text)
            default:
                return .failure(.server)
            }
        } catch {
            return Self.thrown(error)
        }
    }

    func commit(dateId: String) async -> Result<ArrivalSettled, CallFailure> {
        do {
            switch try await api.client.commitArrivalCheckIn(path: .init(id: dateId)) {
            case .noContent, .badRequest, .unauthorized:
                return .success(.done)
            case let .undocumented(statusCode, payload):
                var text = ""
                if statusCode == 409, let body = payload.body { text = (try? await String(collecting: body, upTo: 8 * 1024)) ?? "" }
                return Self.settled(statusCode, text: text)
            default:
                return .failure(.server)
            }
        } catch {
            return Self.thrown(error)
        }
    }

    /// A call that threw. A 4xx the client could not decode (a malformed body) is still a 4xx: settled, never
    /// retried. No response is `network`; anything else, a 5xx included, is the server's.
    private static func thrown(_ error: any Error) -> Result<ArrivalSettled, CallFailure> {
        if let status = ShowUpAPI.responseStatus(error) { return settled(status, text: "") }
        return .failure(failure(error))
    }

    /// Success or ANY 4xx is done: a refused request answers the same again (409 already committed, 404 nothing to
    /// commit, 400/401/403/429 no retry will fix), so retrying it forever helps nobody. A 5xx is retried. A 409 whose
    /// body says `date_not_active` is said so.
    static func settled(_ statusCode: Int, text: String) -> Result<ArrivalSettled, CallFailure> {
        guard (400...499).contains(statusCode) else { return .failure(.server) }
        if statusCode == 409, refusalCode(statusCode, text: text) == "date_not_active" { return .success(.dateNotActive) }
        return .success(.done)
    }

    /// No response is `network`; a response that could not be read is the server's.
    private static func failure(_ error: any Error) -> CallFailure {
        ShowUpAPI.isNoResponse(error) ? .network : .server
    }

    /// `clientId` as the generated request types it: the contract says `format: uuid`, which this generator reads
    /// as a string and a later one may read as `UUID` (`ChatRepository.wire`).
    private static func wire(_ text: String, _ uuid: UUID) -> String { text }
    private static func wire(_ text: String, _ uuid: UUID) -> UUID { uuid }
}
