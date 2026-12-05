// ReviewRoute.swift
// ShowUp · the host of Review 01: binds the model to the screen and owns what the screen must not (SHOWUP-203). Android's
// `ReviewRoute.kt`.
//
// THE MOUNT EVENTS. `onShown` fires once per mount (the model holds the flag): a redraw keeps the model and refires nothing,
// a kill loses it and a reopen fires again. `resetShown` runs only when the route is genuinely left (`onDisappear`: a sheet
// over the screen, such as the time wheel, does not disappear it), so coming back fires again.
//
// THE SEND LANDS ONCE. The model's `onSent` seam is set here, and an `onChange` of `sent` is the net under it for a reply that
// arrived while the view was being rebuilt; `onSent` is the host's, which guards once per date (`ReviewLanding`).
//
// NO EXIT. The destination hides the navigation bar and the back button, which takes the edge swipe with it, and the host's
// path refuses a pop off it (`canGoBack`). It is pushed, never presented, so there is no swipe-down either;
// `interactiveDismissDisabled` keeps that true wherever it is hosted.

import SwiftUI

struct ReviewRoute: View {
    let model: ReviewModel
    let subject: ReviewSubject
    /// The Date 06 / 08 / 09 screen the person came from; nil on a cold start (`referrer_screen_id` is then absent).
    let referrer: ProfileScreen?
    let onSent: () -> Void
    let onSettings: () -> Void

    @State private var mounted = false

    var body: some View {
        ScreenRating(
            ui: model.ui, name: subject.name, place: subject.place, time: subject.time,
            actions: ReviewCallbacks(
                selfAttendance: { model.selfAttendance($0) },
                partnerAttendance: { model.partnerAttendance($0) },
                metPlace: { model.metPlace($0) },
                placeText: { model.placeText($0) },
                metTime: { model.metTime($0) },
                timeText: { model.timeText($0) },
                vibe: { model.vibe($0) },
                charm: { model.toggleCharm($0) },
                send: { model.send() },
                settings: onSettings))
            .toolbar(.hidden, for: .navigationBar)
            .navigationBarBackButtonHidden(true)
            .interactiveDismissDisabled(true)
            .onAppear {
                model.onSent = { onSent() }
                model.load(subject)
                guard !mounted else { return }
                mounted = true
                model.onShown(referrer: referrer)
            }
            .onDisappear {
                model.clearOnSent()
                model.resetShown()
                mounted = false
            }
            .onChange(of: model.ui.sent) { _, sent in
                if sent { onSent() }
            }
            // The same date with a value changed (the place name arrived): the view stays, the model takes the new subject and
            // keeps what is typed (`load` resets only for another date or account), and nothing is reported again.
            .onChange(of: subject) { _, now in model.load(now) }
    }
}
