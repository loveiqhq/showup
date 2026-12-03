// ReviewSamples.swift
// ShowUp · Review 01 as plain values, for the States frames, the fit sweeps, the previews and the evidence (SHOWUP-203).
// Android's `ReviewSamples.kt`.
//
// Every frame the ticket names, built from `ReviewUi` the way the model would hold it, so a picture and a live screen can
// never differ in what they are given. Leonie, Cafe Krone and 19:00 are the kit's own values.

import SwiftUI

enum ReviewSamples {
    static let name = "Leonie"
    static let place = "Cafe Krone"
    static let time = "19:00"

    /// Three charms picked: enough to show the selected state without hiding the unselected one.
    static let charmsPicked: Set<String> = ["spark", "butterflies", "greenflag"]

    private static let bothOnTime = ReviewAnswers(selfAttendance: .onTime, partnerAttendance: .onTime)

    private static func answers(_ build: (inout ReviewAnswers) -> Void) -> ReviewAnswers {
        var a = bothOnTime
        build(&a)
        return a
    }

    /// Frame A, the normal state: nothing answered, Send review disabled with its hint.
    static let empty = ReviewUi()

    /// Answered through to Send: vibe row 1 with three charms, place and time both Yes. Complete, so no hint.
    static let answered = ReviewUi(answers: answers {
        $0.metPlace = .yes
        $0.metTime = .yes
        $0.vibe = 0
        $0.charms = charmsPicked
    })

    /// The tallest frame: Place = No and Time = No both open and unanswered, vibe row 1 and the charm grid with three picked.
    static let tallest = ReviewUi(answers: answers {
        $0.metPlace = .no
        $0.metTime = .no
        $0.vibe = 0
        $0.charms = charmsPicked
    })

    /// The tallest frame with both follow-ups typed: complete, so the hint is gone and Send is live.
    static let tallestTyped = ReviewUi(answers: answers {
        $0.metPlace = .no
        $0.metTime = .no
        $0.vibe = 0
        $0.charms = charmsPicked
        $0.placeText = "Bar Zentral, by the old cinema"
        $0.timeText = "19:30"
    })

    /// Vibe row 3: no charm grid.
    static let vibeThree = ReviewUi(answers: answers {
        $0.metPlace = .yes
        $0.metTime = .yes
        $0.vibe = 2
    })

    /// You were not there: nothing about the meeting is asked.
    static let selfNo = ReviewUi(answers: answers { $0.selfAttendance = .no })

    /// The match was not there: Review 02's waiting branch, which this ticket draws as the two attendance answers alone.
    static let partnerNo = ReviewUi(answers: answers { $0.partnerAttendance = .no })

    /// Frame B: the review is complete, Send review was tapped and the send failed.
    static let failed = ReviewUi(answers: answered.answers, sendState: .failed)

    /// The screen for `ui`, with the sample's name, place and time and nothing wired. `scrollToEnd` is the evidence harness's:
    /// the column comes to rest at its end, where Send review is. The entrances are already at their end, so a still never
    /// catches one mid-fade.
    @MainActor
    static func screen(_ ui: ReviewUi, whyOpen: Bool = false, scrollToEnd: Bool = false) -> some View {
        ScreenRating(ui: ui, name: name, place: place, time: time, whyInitiallyOpen: whyOpen)
            .environment(\.reviewEntranceInstant, true)
            .environment(\.reviewScrollsToEnd, scrollToEnd)
    }
}

#Preview("Review 01 · A empty") { ReviewSamples.screen(ReviewSamples.empty) }
#Preview("Review 01 · A answered") { ReviewSamples.screen(ReviewSamples.answered) }
#Preview("Review 01 · the tallest") { ReviewSamples.screen(ReviewSamples.tallest, whyOpen: true) }
#Preview("Review 01 · vibe 3") { ReviewSamples.screen(ReviewSamples.vibeThree) }
#Preview("Review 01 · B send failed") { ReviewSamples.screen(ReviewSamples.failed) }
