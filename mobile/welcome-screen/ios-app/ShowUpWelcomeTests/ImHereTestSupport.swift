// ImHereTestSupport.swift
// ShowUp · what the I'm here suites share (SHOWUP-211): the handoff files they read, and the regular expressions
// they read them with. Android's tests read the same files by a path relative to the Gradle module.

import Foundation
import XCTest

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
