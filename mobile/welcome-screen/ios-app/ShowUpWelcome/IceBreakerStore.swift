//  IceBreakerStore.swift
//  ShowUp · where the ice-breaker questions come from (SHOWUP-201)
//
//  Through the GENERATED client, in the shape of `DateRepository.active`. The server already returns the viewer's
//  language, English where there is no translation. Android's `IceBreakerStore.kt`.

import Foundation
import ShowUpAPI

/// The list, behind a protocol so the model is tested with no network.
protocol IceBreakerStoring: Sendable {
    func list() async -> Result<[IceBreaker], CallFailure>
}

struct ApiIceBreakerStore: IceBreakerStoring {
    let api: ShowUpAPI

    func list() async -> Result<[IceBreaker], CallFailure> {
        do {
            if case .ok(let ok) = try await api.client.listIceBreakers() {
                let items = try ok.body.json.items
                return .success(items.map { IceBreaker(id: $0.id, text: $0.text) })
            }
            return .failure(.server)
        } catch {
            // No response is the network's; a response that could not be read is the server's.
            return .failure(ShowUpAPI.isNoResponse(error) ? .network : .server)
        }
    }
}
