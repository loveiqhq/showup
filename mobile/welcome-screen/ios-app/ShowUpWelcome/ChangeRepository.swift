// ChangeRepository.swift
// ShowUp · what Date 05 asks the backend, and the app's own types for the answers (SHOWUP-196)
//
// Every call goes through the GENERATED client. Nothing here describes a URL or a request body. The model is the
// app's own so a screen never imports a generated type: a regenerated enum case must not change what a screen
// reads or what the phone sends. Android's `ChangeRepository.kt`, field for field.
//
// NO PLACE NAME, ADDRESS, COORDINATE OR DISTANCE LEAVES THIS FILE FOR ANALYTICS. They are values for the screen;
// the events carry ids of dates and kinds only (ticket, Data and legal).

import Foundation
import ShowUpAPI

/// What was suggested. Only a time can be suggested now: `place` is read, never sent -- a place suggestion still open when
/// places were retired (SHOWUP-221) keeps its card in the thread.
enum ChangeKind: String, Hashable, Sendable {
    case time
    case place
}

/// §42 `change_entry`: where the picker was opened from. `cancel_sheet` is Date 07's guard sheet.
enum ChangeEntry: String, Hashable, Sendable {
    case coordinateTile = "coordinate_tile"
    case chatChip = "chat_chip"
    case counterCard = "counter_card"
    case counterThread = "counter_thread"
    case cancelSheet = "cancel_sheet"
}

/// Where `I agree` was tapped: the request card on the Date screen, or the card in the thread.
enum AgreeSurface: String, Hashable, Sendable {
    case coordinateCard = "coordinate_card"
    case thread
}

/// `kept`: the receiver kept the original. `retired`: a place suggestion still open when places were retired.
enum ChangeStatus: String, Hashable, Sendable {
    case pending, agreed, kept, replaced, expired, retired
}

/// The three kinds of public place a retired suggestion can name.
enum PlaceType: String, Hashable, Sendable {
    case cafe, bar, restaurant
}

/// A suggested place, as the server stored it.
struct ChangePlace: Equatable, Sendable {
    var placeId: String
    var name: String
    var type: PlaceType
    var address: String
}

/// One suggestion, in every state it can be read in. `time` is set for a time, `place` for a place. The `expired*`
/// fields are the binding values AT the moment it expired, for the system line. A pending item from the date
/// payload carries no status history: `status` is pending and the rest nil.
struct ChangeSuggestion: Equatable, Sendable {
    var id: String
    var kind: ChangeKind
    var byYou: Bool
    var time: Date?
    var place: ChangePlace?
    var wasTime: Date
    var wasPlaceName: String?
    var deadline: Date
    var createdAt: Date
    var status: ChangeStatus = .pending
    var answeredAt: Date? = nil
    var expiredAt: Date? = nil
    var expiredBindingTime: Date? = nil
    /// Set on a suggestion made before messaging opened and still open then: its card is the thread's first.
    var messagingOpenedAt: Date? = nil
}

/// The `change` block of the date payload. `slots` are the server's later start times (the client never computes
/// them); `timeWas` is the ORIGINAL meet time after an agreed change, for `Changed · was {original}`. Whether one can be
/// suggested now is `ActiveDate.changeAllowed`.
struct DateChange: Equatable, Sendable {
    var slots: [Date]
    var timeWas: Date?
    var pending: [ChangeSuggestion]
}

/// What `Suggest` sends. `clientId` is the same on every retry of one send (R14). `answersId` is the suggestion `Suggest
/// another` answers: the server refuses the counter when that one is no longer open.
struct SuggestRequest: Equatable, Sendable {
    var time: Date
    var entry: ChangeEntry
    var clientId: String
    var tz: String
    var answersId: String? = nil
}

/// What `Suggest` came back with. `stale` is 409: the server refuses a suggestion that can no longer be made (past
/// the cutoff, after a check-in, a slot no longer offered, the countered suggestion already answered), and asking again
/// cannot change that -- so it is not K: the picker closes and the date is read again. Everything else that is not a
/// success (`failed`: no response, 503, any other status) is K, and a retry may succeed. Android's `SuggestResult`.
enum SuggestResult: Equatable, Sendable {
    case sent(ChangeSuggestion)
    case stale
    case failed(CallFailure)
}

/// What `I agree` or `Keep the original` came back with. `stale` is 409: it is no longer pending (replaced, expired,
/// answered), the caller's own, past its deadline, or a check-in came -- asking again cannot change that, so the surface
/// reads the date and the thread again and shows the real state, with no error. `failed` (no response, 5xx) is the red
/// retry line. Android's `AnswerResult`.
enum AnswerResult: Equatable, Sendable {
    case done(ChangeSuggestion)
    case stale
    case failed(CallFailure)
}

/// Date 05's calls, behind a protocol so the models are tested with no network.
protocol ChangeStoring: Sendable {
    /// A suggestion; a repeat of the same clientId is answered with the stored one.
    func suggest(dateId: String, request: SuggestRequest) async -> SuggestResult
    /// `I agree`: the suggestion becomes binding for both. A repeat by the receiver is answered 200 again.
    func agree(dateId: String, suggestionId: String, surface: AgreeSurface) async -> AnswerResult
    /// `Keep the original`, in the thread only: the suggestion closes and the binding time stays.
    func keep(dateId: String, suggestionId: String) async -> AnswerResult
    /// Every suggestion of the date, oldest first, all statuses: the thread's cards and system lines.
    func suggestions(dateId: String) async -> Result<[ChangeSuggestion], CallFailure>
}

struct ChangeRepository: ChangeStoring {
    let api: ShowUpAPI

    func suggest(dateId: String, request: SuggestRequest) async -> SuggestResult {
        guard let uuid = UUID(uuidString: request.clientId) else { return .failed(.server) }
        do {
            // By wire value, not case name: a regenerated enum case must not change what is sent.
            let dto = Components.Schemas.SuggestChangeDto(
                answersId: request.answersId,
                clientId: Self.wire(request.clientId, uuid),
                entry: .init(value1: try Self.make(request.entry.rawValue)),
                kind: .time,
                time: request.time,
                tz: request.tz)
            // The contract documents only 201, so a 409 arrives as `.undocumented`.
            switch try await api.client.suggestDateChange(path: .init(id: dateId), body: .json(dto)) {
            case .created(let created):
                guard let suggestion = ChangeSuggestion(try created.body.json) else { return .failed(.server) }
                return .sent(suggestion)
            case let .undocumented(statusCode, _) where statusCode == 409:
                return .stale
            default:
                return .failed(.server)
            }
        } catch {
            return .failed(Self.failure(error))
        }
    }

    func agree(dateId: String, suggestionId: String, surface: AgreeSurface) async -> AnswerResult {
        do {
            let dto = Components.Schemas.AgreeChangeDto(surface: try Self.make(surface.rawValue))
            // The contract documents only 200, so a 409 arrives as `.undocumented` (as `suggest`'s does).
            switch try await api.client.agreeDateChange(path: .init(id: dateId, sid: suggestionId), body: .json(dto)) {
            case .ok(let ok): return Self.done(try ok.body.json)
            case let .undocumented(statusCode, _): return Self.refused(statusCode)
            default: return .failed(.server)
            }
        } catch {
            return .failed(Self.failure(error))
        }
    }

    func keep(dateId: String, suggestionId: String) async -> AnswerResult {
        do {
            switch try await api.client.keepDateOriginal(path: .init(id: dateId, sid: suggestionId)) {
            case .ok(let ok): return Self.done(try ok.body.json)
            case let .undocumented(statusCode, _): return Self.refused(statusCode)
            default: return .failed(.server)
            }
        } catch {
            return .failed(Self.failure(error))
        }
    }

    /// The two answers' one mapping: the stored suggestion, 409 (no longer open), or a failure a retry may fix.
    private static func done(_ dto: Components.Schemas.ChangeSuggestionDto) -> AnswerResult {
        ChangeSuggestion(dto).map { .done($0) } ?? .failed(.server)
    }

    private static func refused(_ statusCode: Int) -> AnswerResult { statusCode == 409 ? .stale : .failed(.server) }

    func suggestions(dateId: String) async -> Result<[ChangeSuggestion], CallFailure> {
        do {
            if case .ok(let ok) = try await api.client.listDateChangeSuggestions(path: .init(id: dateId)) {
                return .success(try ok.body.json.compactMap { ChangeSuggestion($0) })
            }
            return .failure(.server)
        } catch {
            return .failure(Self.failure(error))
        }
    }

    /// No response is `network`; a response that could not be read is the server's.
    private static func failure(_ error: any Error) -> CallFailure {
        ShowUpAPI.isNoResponse(error) ? .network : .server
    }

    /// `clientId` as the generated request types it: the contract says `format: uuid`, which the generator in use
    /// reads as a string and a later one may read as `UUID` -- whichever type the initialiser wants, one of these
    /// two type-checks (`ChatRepository.wire`).
    private static func wire(_ text: String, _ uuid: UUID) -> String { text }
    private static func wire(_ text: String, _ uuid: UUID) -> UUID { uuid }

    /// A generated enum built from its wire text, whatever the generator named it; the call site's parameter type
    /// decides which. Nothing is guessed: an unknown value throws, and the call is a server failure.
    private static func make<T: RawRepresentable>(_ raw: String) throws -> T where T.RawValue == String {
        guard let value = T(rawValue: raw) else { throw ChangeWireError.unknown }
        return value
    }
}

private enum ChangeWireError: Error { case unknown }

// ── the generated types, read once ──────────────────────────────────────────────────────────────

/// A uuid as the generated response types it, in lower case either way.
private func idText(_ id: String) -> String { id.lowercased() }
private func idText(_ id: UUID) -> String { id.uuidString.lowercased() }

extension ChangePlace {
    init?(_ dto: Components.Schemas.ChangePlaceDto) {
        guard let type = PlaceType(rawValue: dto._type.rawValue) else { return nil }
        self.init(placeId: dto.placeId, name: dto.name, type: type, address: dto.address)
    }
}

extension ChangeSuggestion {
    init?(_ dto: Components.Schemas.ChangeSuggestionDto) {
        guard let kind = ChangeKind(rawValue: dto.kind.value1.rawValue),
              let status = ChangeStatus(rawValue: dto.status.value1.rawValue) else { return nil }
        self.init(
            id: idText(dto.id), kind: kind, byYou: dto.byYou, time: dto.time,
            place: dto.place.flatMap { ChangePlace($0.value1) },
            wasTime: dto.wasTime, wasPlaceName: dto.wasPlace?.value1.name,
            deadline: dto.deadline, createdAt: dto.createdAt, status: status,
            answeredAt: dto.answeredAt, expiredAt: dto.expiredAt,
            expiredBindingTime: dto.expiredBindingTime,
            messagingOpenedAt: dto.messagingOpenedAt)
    }

    /// A pending item of the date payload: the same shape without the status history.
    init?(_ dto: Components.Schemas.ChangePendingDto) {
        guard let kind = ChangeKind(rawValue: dto.kind.value1.rawValue) else { return nil }
        self.init(
            id: idText(dto.id), kind: kind, byYou: dto.byYou, time: dto.time,
            place: dto.place.flatMap { ChangePlace($0.value1) },
            wasTime: dto.wasTime, wasPlaceName: dto.wasPlace?.value1.name,
            deadline: dto.deadline, createdAt: dto.createdAt)
    }
}

extension DateChange {
    init(_ dto: Components.Schemas.ChangeStateDto) {
        self.init(
            slots: dto.slots, timeWas: dto.timeWas,
            pending: dto.pending.compactMap { ChangeSuggestion($0) })
    }
}
