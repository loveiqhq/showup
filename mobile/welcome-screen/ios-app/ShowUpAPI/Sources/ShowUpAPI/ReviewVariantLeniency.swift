import Foundation
import HTTPTypes
import OpenAPIRuntime

/// Reads the review variant of an ended date LENIENTLY (Review 01, SHOWUP-203, R5): a value this build does not know is
/// dropped from the read, so it means "no review" instead of failing the whole read.
///
/// WHY HERE. The generator writes every enum strict: an unknown `reviewVariant` would make `GET /me/date` throw while it
/// decodes, and the person would see no date at all, forever, until the app is updated -- the M-4 trap Date 08 and 09 carry
/// for `reason` and `partnerScreen`. Android reads this one field through a serializer scoped to it; the generated Swift has
/// no such seam, so the one request that carries the field is cleaned on its way in. Nothing else is touched: the body is
/// returned byte for byte unless it holds a `reviewVariant` outside the registry's section 47.
///
/// A response that is not a 200 of `getActiveDate`, has no ended outcome, or carries a known variant is passed on as it is.
public struct ReviewVariantLeniency: ClientMiddleware {

    /// Registry section 47 `review_variant`: every value the contract names today.
    public static let known: Set<String> = [
        "normal", "claimed_no_show", "claimed_discomfort", "you_no_show", "uncomfortable", "unsafe",
    ]

    public init() {}

    public func intercept(
        _ request: HTTPRequest,
        body: HTTPBody?,
        baseURL: URL,
        operationID: String,
        next: (HTTPRequest, HTTPBody?, URL) async throws -> (HTTPResponse, HTTPBody?)
    ) async throws -> (HTTPResponse, HTTPBody?) {
        let (response, responseBody) = try await next(request, body, baseURL)
        guard operationID == "getActiveDate", response.status.code == 200, let responseBody else {
            return (response, responseBody)
        }
        let text = try await String(collecting: responseBody, upTo: 1 << 20)
        return (response, HTTPBody(Self.dropUnknownVariant(text)))
    }

    /// `text` as it is, unless its ended outcome holds a `reviewVariant` outside `known`: then the same JSON without that key.
    public static func dropUnknownVariant(_ text: String) -> String {
        guard let data = text.data(using: .utf8),
              var root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              var ended = root["ended"] as? [String: Any],
              let variant = ended["reviewVariant"] as? String,
              !known.contains(variant)
        else { return text }
        ended.removeValue(forKey: "reviewVariant")
        root["ended"] = ended
        guard let cleaned = try? JSONSerialization.data(withJSONObject: root),
              let result = String(data: cleaned, encoding: .utf8)
        else { return text }
        return result
    }
}
