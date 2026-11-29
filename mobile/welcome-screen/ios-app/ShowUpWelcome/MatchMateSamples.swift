//  MatchMateSamples.swift
//  ShowUp · the ice-breaker seed as an in-code sample, for previews, the States frames and tests (SHOWUP-201)
//
//  The 40 English questions of `design_handoff_showup/date/ice-breakers.json`, as the server would return them.
//  Never shipped as content: the app shows what `GET /ice-breakers` returns. Android's `MatchMateSamples.kt`.

import SwiftUI

enum MatchMateSamples {
    static let all: [IceBreaker] = [
        IceBreaker(id: "ib_001", text: "What was the best part of your week so far?"),
        IceBreaker(id: "ib_002", text: "What's the last thing that made you laugh out loud?"),
        IceBreaker(id: "ib_003", text: "What's something small that instantly makes your day better?"),
        IceBreaker(id: "ib_004", text: "If tomorrow were completely free, how would you spend it?"),
        IceBreaker(id: "ib_005", text: "What's your favourite way to spend a Sunday?"),
        IceBreaker(id: "ib_006", text: "What's a recent small win you're quietly proud of?"),
        IceBreaker(id: "ib_007", text: "What would your friends say you're the best at?"),
        IceBreaker(id: "ib_008", text: "What's something you're weirdly good at?"),
        IceBreaker(id: "ib_009", text: "What's the most useless talent you have?"),
        IceBreaker(id: "ib_010", text: "What song do you know every single word of?"),
        IceBreaker(id: "ib_011", text: "What's your go-to comfort food?"),
        IceBreaker(id: "ib_012", text: "What's the best concert, show or match you've ever been to?"),
        IceBreaker(id: "ib_013", text: "Dogs, cats, or neither — and what's the story?"),
        IceBreaker(id: "ib_014", text: "What were you obsessed with when you were ten?"),
        IceBreaker(id: "ib_015", text: "What job did you want when you were little?"),
        IceBreaker(id: "ib_016", text: "What's a food you hated as a kid but love now?"),
        IceBreaker(id: "ib_017", text: "What's the most spontaneous thing you've ever done?"),
        IceBreaker(id: "ib_018", text: "When were you last really lucky? What happened?"),
        IceBreaker(id: "ib_019", text: "What's a skill you'd love to have without having to practise?"),
        IceBreaker(id: "ib_020", text: "Which fictional world would you move to, if you could?"),
        IceBreaker(id: "ib_021", text: "What's the best trip you've ever taken?"),
        IceBreaker(id: "ib_022", text: "If flights were free, where would you go next?"),
        IceBreaker(id: "ib_023", text: "Where in this city would you take a friend who's visiting?"),
        IceBreaker(id: "ib_024", text: "If you could only order one thing here for the rest of the year, what would it be?"),
        IceBreaker(id: "ib_025", text: "What's the best thing you've ever bought for under €20?"),
        IceBreaker(id: "ib_026", text: "What's a hobby you'd love to try but haven't yet?"),
        IceBreaker(id: "ib_027", text: "What's the nicest compliment you've ever received?"),
        IceBreaker(id: "ib_028", text: "What's a small kindness someone did for you that you still remember?"),
        IceBreaker(id: "ib_029", text: "What does a really good day look like for you?"),
        IceBreaker(id: "ib_030", text: "When do you feel most like yourself?"),
        IceBreaker(id: "ib_031", text: "What are you looking forward to this year?"),
        IceBreaker(id: "ib_032", text: "What's something you're learning at the moment?"),
        IceBreaker(id: "ib_033", text: "What's a risk you're glad you took?"),
        IceBreaker(id: "ib_034", text: "What's the best advice anyone has given you?"),
        IceBreaker(id: "ib_035", text: "Who always manages to make you laugh?"),
        IceBreaker(id: "ib_036", text: "What are you proud of that you rarely talk about?"),
        IceBreaker(id: "ib_037", text: "What's a tradition you love?"),
        IceBreaker(id: "ib_038", text: "What's a place that feels like home to you?"),
        IceBreaker(id: "ib_039", text: "What would make this year a good one for you?"),
        IceBreaker(id: "ib_040", text: "What's something you'd happily talk about for hours?"),
    ]

    /// The longest question of the seed: the one that makes the panel grow at 320 wide.
    static let longest: IceBreaker = all.first { $0.id == "ib_024" } ?? all[0]

    /// A one-line question, which keeps the panel at its 86 minimum.
    static let short: IceBreaker = all.min { $0.text.count < $1.text.count } ?? all[0]

    /// The date the frame draws: B's clock with the chat open, the end routes on (so Cancel is there).
    static let date: ActiveDate = {
        var d = DateSamples.date
        d.coordinateOpen = true
        d.chatTutorialSeen = true
        d.endsEnabled = true
        return d
    }()

    /// The Date screen with the card in its slot, scrolled to the end so the card and Cancel this date are both in
    /// view: the picture a States row and the evidence show.
    @MainActor
    static func dateFrame(question: String?) -> some View {
        DateScreen(ui: DateUi(date: date, now: DateSamples.bNow, loading: false), zone: DateSamples.zone,
                   matchMate: { matchMateSlot(question: question, onNext: {}) })
            .environment(\.dateScrollsToEnd, true)
    }
}
