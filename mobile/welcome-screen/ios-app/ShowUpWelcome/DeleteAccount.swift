// DeleteAccount.swift
// ShowUp · asking the server to delete this account, and the alert when a date is still on (Date 12, SHOWUP-219). Android's
// `DeleteAccount.kt`.
//
// The server refuses while a date is on: deleting would be a free way out of it. The refusal is the platform's standard alert,
// not a Show Up sheet (the ticket's words). Settings has no Delete account row yet (its own story); it calls
// `requestAccountDeletion` and shows `dateStillOnAlert`. Until then the developer menu is the only caller.

import ShowUpAPI
import SwiftUI

enum DeletionAnswer: Equatable, Sendable {
    case requested
    /// 409 `date_active`: `name` is the other person's first name, for the alert.
    case dateStillOn(name: String)
    case failed
}

/// `POST /account/delete-request`. A refusal reports nothing: only a real deletion has an event.
func requestAccountDeletion(api: ShowUpAPI) async -> DeletionAnswer {
    switch try? await api.client.requestAccountDeletion() {
    case .accepted?: return .requested
    case .conflict(let refusal)?:
        guard let body = try? refusal.body.json, body.code == "date_active" else { return .failed }
        return .dateStillOn(name: body.name)
    default: return .failed
    }
}

enum DateStillOnCopy {
    static let title = "Your date is still on"
    static func body(_ name: String) -> String { "You can delete your account once your date with \(name) has ended." }
    static let ok = "OK"
}

extension View {
    /// Up while `name` is set; OK clears it.
    func dateStillOnAlert(_ name: Binding<String?>) -> some View {
        alert(DateStillOnCopy.title, isPresented: Binding(get: { name.wrappedValue != nil }, set: { if !$0 { name.wrappedValue = nil } }),
              presenting: name.wrappedValue) { _ in
            Button(DateStillOnCopy.ok, role: .cancel) {}
        } message: { name in
            Text(DateStillOnCopy.body(name))
        }
    }
}
