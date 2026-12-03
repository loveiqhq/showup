//  DevReviewDemo.swift
//  ShowUp · Review 01's States frames, live on a phone with no backend (debug only). Android's `DevReviewDemo.kt`.
//
//  The review is one screen with a model, so a frame is the real route opened over the flow with this stand-in for the
//  server: the real host, the real model, the real Send review button. Nothing here reaches the network, the account or the
//  phone's stored state: the demo repository answers from memory, the screen's two mount events still go to the shared tracker, as every other iOS demo frame's do (the tracker-wiring checker requires it), and the demo date
//  server the launch already builds answers the end-seen call.
//
//  DEBUG BUILDS ONLY. The whole file is inside `#if DEBUG`.

#if DEBUG
import Foundation

/// `203` is Frame A, empty; `203-answered` is answered through to Send (vibe row 1, three charms), its Send succeeds after a
/// moment; `203-send-failed` is Frame B, answered with Send already tapped and refused; `203-long` is the tallest.
let reviewFrames: Set<String> = ["203", "203-answered", "203-send-failed", "203-long"]

/// The frames whose send is refused (a network failure), so Send review shows the error box every time it is tapped.
private let failingReviewFrames: Set<String> = ["203-send-failed"]

/// What a frame holds before the person touches anything: nil is the empty review.
func demoReviewAnswers(_ frame: String) -> ReviewAnswers? {
    switch frame {
    case "203-answered", "203-send-failed": return ReviewSamples.answered.answers
    case "203-long": return ReviewSamples.tallest.answers
    default: return nil
    }
}

/// Frame B opens with Send review already tapped.
func demoTapsSend(_ frame: String) -> Bool { failingReviewFrames.contains(frame) }

/// The ticket the frame opens: Leonie, Cafe Krone and 19:00 today (the sample's own values), ended by a `met` date.
func demoReviewTicket(_ frame: String, now: Date = Date(), calendar: Calendar = .current) -> ReviewTicket {
    let meet = calendar.date(bySettingHour: 19, minute: 0, second: 0, of: now) ?? now
    return ReviewTicket(dateId: "dev-review-\(frame)", name: ReviewSamples.name, place: ReviewSamples.place,
                        meetAt: meet.formatted(.iso8601), endReason: "met", referrer: nil)
}

actor DevReviewDemo: ReviewStoring {
    let frame: String
    /// Nanoseconds a send takes: long enough to see the spinner, short enough to walk.
    private let latency: UInt64

    init(frame: String, latencyMs: UInt64 = 900) {
        self.frame = frame
        self.latency = latencyMs * 1_000_000
    }

    func submit(dateId: String, body: ReviewBody) async -> ReviewSendResult {
        if latency > 0 { try? await Task.sleep(nanoseconds: latency) }
        return failingReviewFrames.contains(frame) ? .failed(.network) : .sent
    }
}

/// Fills the model the way the person's taps would, through its own public calls (no second code path). Only into an empty
/// review: a second visit leaves the person's own answers standing.
@MainActor
func prefillDemoReview(frame: String, model: ReviewModel) {
    guard let answers = demoReviewAnswers(frame), model.ui.answers == ReviewAnswers() else { return }
    if let value = answers.selfAttendance { model.selfAttendance(value) }
    if let value = answers.partnerAttendance { model.partnerAttendance(value) }
    if let value = answers.metPlace { model.metPlace(value) }
    if let value = answers.metTime { model.metTime(value) }
    if let value = answers.vibe { model.vibe(value) }
    for id in ReviewSamples.charmsPicked { model.toggleCharm(id) }
    if demoTapsSend(frame) { model.send() }
}
#endif
