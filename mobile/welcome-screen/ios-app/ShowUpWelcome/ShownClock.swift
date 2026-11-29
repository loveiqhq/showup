//  ShownClock.swift
//  ShowUp · how long a question has been in front of the person, foreground time only (SHOWUP-201, R6)
//
//  `seconds_shown` feeds "which questions get read": a phone left in a pocket for an hour must not count as an
//  hour of reading. So the clock runs only while the app is in front. The time source is injected. Every interval
//  is clamped at zero: a wall clock can step back (the user changes the time, a network sync), and a negative
//  reading would be reported as a negative duration. Android's `ShownClock.kt`.

import Foundation

@MainActor
final class ShownClock {
    private let now: () -> Date
    private var accumulated: TimeInterval = 0
    private var runningSince: Date?

    init(now: @escaping () -> Date = Date.init) { self.now = now }

    /// A new card, in front now: zero, running.
    func start() {
        accumulated = 0
        runningSince = now()
    }

    /// The app left the front.
    func pause() {
        if let since = runningSince { accumulated += interval(since) }
        runningSince = nil
    }

    /// The app is back in front.
    func resume() {
        if runningSince == nil { runningSince = now() }
    }

    /// A new card: zero again, and running only if the app is in front.
    func restart() {
        accumulated = 0
        if runningSince != nil { runningSince = now() }
    }

    func elapsedWholeSeconds() -> Int {
        let live = runningSince.map(interval) ?? 0
        return Int(max(0, accumulated + live).rounded(.down))
    }

    private func interval(_ since: Date) -> TimeInterval { max(0, now().timeIntervalSince(since)) }
}
