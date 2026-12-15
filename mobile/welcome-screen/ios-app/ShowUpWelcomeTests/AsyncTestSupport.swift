// AsyncTestSupport.swift
// ShowUp · waiting for async work in a test without guessing how long it takes
//
// Moved from `ArrivalGateModelTests.swift` (SHOWUP-211): the Match Mate, partner-end and I'm here suites wait with
// them too, and they must outlive the retired arrival gate's tests.

import XCTest
@testable import ShowUpWelcome

/// Polls every 10 ms until `condition` holds; fails the test with `what` after `timeout`. A loaded runner makes the
/// wait longer, never the test wrong: nothing here is a guess at how long async work takes.
@MainActor
func eventually(_ what: String, timeout: TimeInterval = 5, file: StaticString = #filePath, line: UInt = #line,
                _ condition: () async -> Bool) async {
    let deadline = Date().addingTimeInterval(timeout)
    while Date() < deadline {
        if await condition() { return }
        try? await Task.sleep(nanoseconds: 10_000_000)
    }
    if await condition() { return }
    XCTFail("timed out after \(timeout) s waiting for: \(what)", file: file, line: line)
}

/// Lets already-runnable work (a cancelled task unwinding) run before a test asserts that something did NOT happen.
@MainActor
func letCancelledWorkUnwind() async {
    for _ in 0..<50 { await Task.yield() }
}

/// A read held in flight until the test opens it. Not cancellable on purpose: the test always opens it.
actor ReadGate {
    private var isOpen = false
    private var waiters: [CheckedContinuation<Void, Never>] = []

    func wait() async {
        if isOpen { return }
        await withCheckedContinuation { waiters.append($0) }
    }

    func open() {
        isOpen = true
        let held = waiters
        waiters = []
        for waiter in held { waiter.resume() }
    }
}
