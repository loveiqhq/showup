// LocationFixReader.swift
// ShowUp · one fresh position for I'm here (SHOWUP-211, R14; written for the retired arrival check-in, SHOWUP-195).
// Android's `LocationFixReader.kt`.
//
// ONE FIX, FRESH OR NOTHING. The server measures the fix against the meeting point at 50 m, so there is no cached
// fallback here (unlike Find my date's `CLPlaceReader`): an old position would say the person was somewhere they were
// not, and a fix older than `maxFixAge` (30 s) is refused. The 10 s bound (`locationFixTimeoutMs`) is the model's, not
// this class's. Permission is a precondition (the location gate blocks the Date screen); a denied or unavailable fix at
// tap time is nil, which is frame E.
//
// Nothing here logs a coordinate.

import CoreLocation
import Foundation
import UIKit

/// A position. `accuracyM` is nil when the platform reported none.
struct LocationFix: Equatable, Sendable {
    let latitude: Double
    let longitude: Double
    let accuracyM: Double?
}

protocol LocationFixReading: Sendable {
    /// One fresh fix, or nil: no permission, services off, or no answer. Returns promptly when cancelled.
    func fix() async -> LocationFix?
}

/// The real reader: `requestLocation()` at the best accuracy, nothing cached.
///
/// ONE MANAGER, CREATED ON THE MAIN ACTOR ON FIRST USE, for the reason `CLLocationAsker` gives: CoreLocation
/// delivers delegate callbacks on the thread that created the manager. The continuation is resumed exactly once.
@MainActor
final class CLLocationFixReader: NSObject, LocationFixReading, CLLocationManagerDelegate {
    private var manager: CLLocationManager?
    private var waiting: CheckedContinuation<LocationFix?, Never>?

    /// `nonisolated` for the reason `CLLocationAsker` gives: built in a stored-property initialiser.
    nonisolated override init() {
        super.init()
    }

    func fix() async -> LocationFix? {
        let manager = self.manager ?? CLLocationManager()
        self.manager = manager
        manager.delegate = self
        switch manager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways: break
        default: return nil
        }
        manager.desiredAccuracy = kCLLocationAccuracyBest
        return await withTaskCancellationHandler {
            await withCheckedContinuation { (continuation: CheckedContinuation<LocationFix?, Never>) in
                // Cancelled before it began: nothing was asked, nothing is left waiting.
                if Task.isCancelled {
                    continuation.resume(returning: nil)
                    return
                }
                // NEVER STRAND A WAIT: a fix asked for while one is pending answers the first with nil.
                waiting?.resume(returning: nil)
                waiting = continuation
                manager.requestLocation()
            }
        } onCancel: {
            // Cancelled or timed out: the request must not linger.
            Task { @MainActor in
                self.manager?.stopUpdatingLocation()
                self.deliver(nil)
            }
        }
    }

    private func deliver(_ fix: LocationFix?) {
        guard let continuation = waiting else { return }
        waiting = nil
        continuation.resume(returning: fix)
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let now = Date()
        // A cached position `requestLocation` may hand back is no fix at all.
        // Preserve an invalid reading for the accuracy gate. Converting it to nil would
        // make it indistinguishable from a provider that reported no accuracy at all.
        let fix = locations.last.flatMap { isFresh($0.timestamp, now: now) ? $0 : nil }.map {
            LocationFix(latitude: $0.coordinate.latitude, longitude: $0.coordinate.longitude,
                        accuracyM: $0.horizontalAccuracy)
        }
        // The manager was created on the main actor (see above), so its callbacks arrive there.
        MainActor.assumeIsolated { self.deliver(fix) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {
        MainActor.assumeIsolated { self.deliver(nil) }
    }
}

// MARK: - precise or approximate (Date 03 addendum 1, A2)

/// Whether the phone gives this app its PRECISE location. With only an approximate one the 50 m check can never pass, so
/// I'm here asks this before anything else and shows `Precise location is off` instead of reading a fix. Android's
/// `PreciseLocation`.
///
/// `@MainActor` because `CLLocationManager` is read on the main actor, as `CLLocationFixReader` creates its own there.
protocol PreciseLocation: Sendable {
    /// True when the person granted Show Up location and chose Approximate for it (`approximateOf`).
    @MainActor func isApproximate() -> Bool
}

/// Approximate only while location is actually granted: with no grant there is nothing to make precise, and that is the
/// fix reader's nil (frame E), never frame A. Android's `approximateOf = coarse && !fine`.
func approximateOf(status: CLAuthorizationStatus, accuracy: CLAccuracyAuthorization) -> Bool {
    switch status {
    case .authorizedWhenInUse, .authorizedAlways: return accuracy == .reducedAccuracy
    default: return false
    }
}

/// The real reader. It is the ONLY one the app builds: the dev demo does not fake it, so a recording can switch Precise
/// off in Settings and see frame A.
struct CLPreciseLocation: PreciseLocation {
    @MainActor func isApproximate() -> Bool {
        let manager = CLLocationManager()
        return approximateOf(status: manager.authorizationStatus, accuracy: manager.accuracyAuthorization)
    }
}

// `Open settings` on frame A uses the app's one shared `openAppSettings()` (PhotoPicker.swift): the app's own page in
// Settings, where Precise is a switch under Location. A second module-level copy made every call site ambiguous and
// broke the build (SHOWUP-216, CI on 0028e13).
