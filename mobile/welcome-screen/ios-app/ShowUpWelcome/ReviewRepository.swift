// ReviewRepository.swift
// ShowUp · Send review (SHOWUP-203). Android's `ReviewRepository.kt`.
//
// Through the GENERATED client. The server stores one review per person per date and answers a second send with the same
// success, so a retry or a double tap is SENT here, not an error ("the client treats it as sent"). A 409 whose code says the
// review was already sent is the same; the server does not send one today, the code is the guard for a server that does.
// Every other refusal (`not_on_date`, `date_not_ended`, `review_not_required`, `review_variant_unsupported`, a 404) and every
// transport failure, offline included, is a failure: nothing was stored and the person may try again.

import Foundation
import ShowUpAPI

/// The 409 codes that mean "this person's review is already stored".
let alreadySentReviewCodes: Set<String> = ["review_already_sent", "already_reviewed"]

/// What Send review came back with.
enum ReviewSendResult: Equatable, Sendable {
    case sent
    case failed(CallFailure)
}

/// Send review, behind a protocol so the model is tested with no network.
protocol ReviewStoring: Sendable {
    func submit(dateId: String, body: ReviewBody) async -> ReviewSendResult
}

struct ApiReviewRepository: ReviewStoring {
    let api: ShowUpAPI

    func submit(dateId: String, body: ReviewBody) async -> ReviewSendResult {
        guard let dto = Self.dto(body) else { return .failed(.server) }
        do {
            switch try await api.client.submitReview(path: .init(id: dateId), body: .json(dto)) {
            case .ok:
                return .sent
            case let .undocumented(statusCode, payload):
                // The contract documents 200, 400, 401 and 500, so the 409 arrives as `.undocumented`.
                if statusCode == 409 {
                    var text = ""
                    if let body = payload.body { text = (try? await String(collecting: body, upTo: 8 * 1024)) ?? "" }
                    if alreadySentReviewCodes.contains(refusalCode(statusCode, text: text)) { return .sent }
                }
                return .failed(.server)
            default:
                return .failed(.server)
            }
        } catch {
            return .failed(ShowUpAPI.isNoResponse(error) ? .network : .server)
        }
    }

    /// The generated body, by wire value, not case name: a regenerated enum case must not change what is sent. A value the
    /// generated enums do not hold is no body at all (nil), never a guess.
    static func dto(_ body: ReviewBody) -> Components.Schemas.SubmitReviewDto? {
        guard let partner = Components.Schemas.ReviewAttendance(rawValue: body.partnerAttendance),
              let own = Components.Schemas.ReviewAttendance(rawValue: body.selfAttendance)
        else { return nil }
        var vibe: Components.Schemas.SubmitReviewDto.vibePayload?
        if let wire = body.vibe {
            guard let value = Components.Schemas.ReviewVibe(rawValue: wire) else { return nil }
            vibe = .init(value1: value)
        }
        var charms: [Components.Schemas.CharmId]?
        if let ids = body.charmIds {
            var out: [Components.Schemas.CharmId] = []
            for id in ids {
                guard let charm = Components.Schemas.CharmId(rawValue: id) else { return nil }
                out.append(charm)
            }
            charms = out
        }
        return Components.Schemas.SubmitReviewDto(
            charmIds: charms,
            metAtPlace: body.metAtPlace,
            metAtTime: body.metAtTime,
            metPlaceText: body.metPlaceText,
            metTime: body.metTime,
            partnerAttendance: .init(value1: partner),
            selfAttendance: .init(value1: own),
            vibe: vibe)
    }
}
