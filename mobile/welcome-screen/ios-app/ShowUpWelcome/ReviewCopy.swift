// ReviewCopy.swift
// ShowUp · every string of Review 01's `## Copy — final strings` (SHOWUP-203). Android's `ReviewCopy.kt`.
//
// Verbatim from the ticket. `{name}` is the match's first name, `{place}` the latest agreed place name and `{time}` the
// latest agreed meet time in the device's 12 h / 24 h setting (the host formats it with `meetClockOf`). NEVER A PRONOUN:
// `she`, `he`, `her` and `his` are banned as whole words (`they` and `them` are allowed, 23 Nov 2026), so a name is
// repeated or the sentence rewritten. A checker pins the strings against the ticket; the unit test pins the rule.
//
// The em dash and the middle dot are written as escapes (`dash`, `dot`); ReviewCopyAndCaseTests pins their code points,
// so a file-encoding slip fails a test instead of changing a string.

import Foundation

/// One of the 16 charms, in the §51 order the grid shows them. `tinted` is Green flag's green.
struct ReviewCharm: Equatable, Sendable {
    let id: String
    let label: String
    let icon: BrandIcon
    var tinted: Bool = false
}

/// One row of the vibe card.
struct VibeRow: Equatable, Sendable {
    let title: String
    let sub: String
    let icon: BrandIcon
}

enum ReviewCopy {
    private static let dash = "\u{2014}"
    private static let dot = "\u{00B7}"

    static let header = "Review your date"

    // Hero: `You're amazing for *showing up*.` then the body with a bold run.
    static let heroBefore = "You're amazing for "
    static let heroItalic = "showing up"
    static let heroAfter = "."
    static let heroBody = "Every real-life meeting is a step toward finding what you're looking for. "
    static let heroBodyBold = "Thank you for being real."

    // Why we ask (collapsed by default): three paragraphs, the second opens with a bold run.
    static let whyLabel = "Why we ask"
    static let whyP1 =
        "We use your feedback to make sure only reliable and honest people remain in our app. "
        + "Your feedback can impact the Show-up Rate of your date \(dash) please provide honest answers. "
        + "Your responses stay private."
    static let whyP2Bold = "How your Show-up Rate changes."
    static func whyP2Rest(_ name: String) -> String {
        " When you both confirm you attended, your Show-up Rate goes up. "
            + "If your answers don't match, we check your Check-In at the meeting place and whether you reached out to \(name) in Chat before the date. "
            + "We never read your messages. "
            + "It can go down if you didn't attend, didn't reach out and didn't explain what happened. "
            + "Reaching out gives \(name) the chance to use the time differently \(dash) it's simply a matter of respect."
    }
    static let whyP3 =
        "We also use your answers to fine-tune our meeting time and location suggestions \(dash) so every future date starts somewhere that just works. "
        + "It's all part of keeping the experience effortless and making dating as simple as possible."

    // The questions.
    static func selfQuestion(_ name: String) -> String { "Did you show up to \(name)?" }
    static func partnerQuestion(_ name: String) -> String { "Did \(name) show up?" }
    static func placeQuestion(_ place: String) -> String { "Did you meet at \(place)?" }
    static let placeFollowUp = "Where did you meet?"
    static let placePlaceholder = "Enter location name"
    static func timeQuestion(_ time: String) -> String { "Did you meet at \(time)?" }
    static let timeFollowUp = "When did you meet?"
    /// The time wheel's own buttons (not in the ticket: the OS picker's chrome, as the Android dialog's OK and Cancel).
    static let timeDone = "Done"
    static let timeCancel = "Cancel"
    static func vibeQuestion(_ name: String) -> String { "How was your time with \(name)?" }

    static let onTime = "On time"
    static let late = "Late"
    static let no = "No"
    static let yes = "Yes"

    /// The attendance segment's options, in order.
    static let attendanceOptions = [onTime, late, no]
    static let yesNoOptions = [yes, no]

    static func attendanceLabel(_ a: Attendance) -> String {
        switch a {
        case .onTime: return onTime
        case .late: return late
        case .no: return no
        }
    }

    static func vibeRows(_ name: String) -> [VibeRow] {
        [
            VibeRow(title: "I'd love to see \(name) again", sub: "Positive impact: You can match again in the future.", icon: .sparkles),
            VibeRow(title: "A nice meeting, but no spark", sub: "Positive impact \(dot) no rematch with this person", icon: .sun),
            VibeRow(title: "Not quite my vibe", sub: "No impact \(dot) no rematch", icon: .compass),
        ]
    }

    // Charms.
    static func charmTitle(_ name: String) -> String { "Send \(name) a charm?" }
    static func charmSub(_ name: String) -> String { "\(name) can add them to their profile. Pick as many as fit." }

    /// Registry section 51 `charm_id`, ids and icons as in the reference, labels as in `enums.json`.
    static let charms: [ReviewCharm] = [
        ReviewCharm(id: "spark", label: "Spark", icon: .zap),
        ReviewCharm(id: "butterflies", label: "Butterflies", icon: .butterfly),
        ReviewCharm(id: "greenflag", label: "Green flag", icon: .flag, tinted: true),
        ReviewCharm(id: "laugh", label: "Made me laugh", icon: .smile),
        ReviewCharm(id: "listener", label: "Great listener", icon: .ear),
        ReviewCharm(id: "vibes", label: "Good vibes", icon: .sun),
        ReviewCharm(id: "safe", label: "Felt safe", icon: .shieldCheck),
        ReviewCharm(id: "curious", label: "Curious mind", icon: .lightbulb),
        ReviewCharm(id: "easytalk", label: "Easy to talk to", icon: .messageCircle),
        ReviewCharm(id: "seen", label: "Made me feel seen", icon: .eye),
        ReviewCharm(id: "connection", label: "Felt a connection", icon: .sparkles),
        ReviewCharm(id: "kind", label: "Genuinely kind", icon: .gift),
        ReviewCharm(id: "energy", label: "Great energy", icon: .flame),
        ReviewCharm(id: "easygoing", label: "Easygoing", icon: .coffee),
        ReviewCharm(id: "romantic", label: "Felt romantic", icon: .heart),
        ReviewCharm(id: "confident", label: "Confident", icon: .star),
    ]
    static let charmIds: [String] = charms.map(\.id)

    // What happens next.
    static let whatNextLabel = "What happens next"
    static let whatNextClosing = "Send your review. Then check your Show-up Rate, and Search reopens."
    static let whatNextSeeAgain1 = "We're happy to hear you had a great time. Tell your friends about Show Up."
    static func whatNextSeeAgain2(_ name: String) -> String { "You and \(name) can match again if \(name) would also love to see you again." }
    static func whatNextNoRematch(_ name: String) -> String { "You and \(name) will not match again." }

    // The button, its hint and the failure.
    static let send = "Send review"
    static let sendHint = "Answer every question above to send your review."
    static let sendFailed = "Couldn't send your review. Check your connection and try again."
    static let tabBarHint = "Search reopens after your review and your Show-up Rate."

    /// Every string this enum holds for `name`, `place` and `time`, for the no-pronoun rule.
    static func allStrings(name: String, place: String, time: String) -> [String] {
        var out: [String] = [
            header, heroBefore, heroItalic, heroAfter, heroBody, heroBodyBold, whyLabel, whyP1, whyP2Bold,
            whyP2Rest(name), whyP3, selfQuestion(name), partnerQuestion(name), placeQuestion(place), placeFollowUp,
            placePlaceholder, timeQuestion(time), timeFollowUp, vibeQuestion(name), charmTitle(name), charmSub(name),
            whatNextLabel, whatNextClosing, whatNextSeeAgain1, whatNextSeeAgain2(name), whatNextNoRematch(name),
            send, sendHint, sendFailed, tabBarHint,
        ]
        out += attendanceOptions
        out += yesNoOptions
        for row in vibeRows(name) {
            out.append(row.title)
            out.append(row.sub)
        }
        out += charms.map(\.label)
        return out
    }
}
