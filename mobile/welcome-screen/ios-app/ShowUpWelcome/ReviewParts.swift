// ReviewParts.swift
// ShowUp · what the Review 01 parts share: the fit anchors, the entrance animation, the four-column grid layout and the
// follow-up inputs (SHOWUP-203). Android's `ReviewParts.kt`.
//
// `design_handoff_showup/review/screen-rating-reference.jsx` wins on every number. A value that a token holds comes from the
// token; every other number is the reference's, and the comment beside it names it.

import SwiftUI

/// The parts the fit tests measure one by one, one place so a screen and a test cannot spell one differently.
extension FitAnchorID {
    static let reviewColumn = "review:column"
    static let reviewViewport = "review:viewport"
    static let reviewHero = "review:hero"
    static let reviewWhy = "review:why"
    static let reviewSegmentSelf = "review:segment-self"
    static let reviewSegmentPartner = "review:segment-partner"
    static let reviewSegmentPlace = "review:segment-place"
    static let reviewSegmentTime = "review:segment-time"
    static let reviewPlaceInput = "review:place-input"
    static let reviewTimeInput = "review:time-input"
    static let reviewVibe = "review:vibe"
    static let reviewCharms = "review:charms"
    static let reviewNext = "review:next"
    static let reviewError = "review:error"
    static let reviewSend = "review:send"
    static let reviewHint = "review:hint"
    static func reviewCharm(_ id: String) -> String { "review:charm:\(id)" }
    static func reviewVibeTile(_ row: Int) -> String { "review:vibe-tile:\(row)" }
}

/// The reference's inks and radii that no token names. `GreenFlag` is `oklch(0.62 0.13 155)` converted once through OKLab,
/// linear sRGB and the sRGB gamma: (52.08, 156.60, 98.48) of 255, inside the gamut, so #349D62. It lives in
/// `DesignSystem.swift` as `Color.liqCharmGreenFlag`.
enum ReviewMetrics {
    /// `padding: 0 16px 16px` and `gap: 14` of the one column.
    static let gutter: CGFloat = 16
    static let columnGap: CGFloat = 14
    /// The bottom spacer above the TabBar.
    static let tabBarSpacer: CGFloat = 80
    /// A follow-up opens 10 under its question.
    static let followUpGap: CGFloat = 10
}

// MARK: - the entrance

private struct ReviewEntranceInstantKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// EVIDENCE AND FIT ONLY, false in the app: every `su-mismatch-in` entrance is already at its end when the picture is
    /// taken, so a still never catches one mid-fade. Reduced motion is the same switch, from the system.
    var reviewEntranceInstant: Bool {
        get { self[ReviewEntranceInstantKey.self] }
        set { self[ReviewEntranceInstantKey.self] = newValue }
    }
}

/// `su-mismatch-in`: opacity 0 -> 1 and a rise from -6 to 0, once, on the block entering the column, on the brand curve
/// (`cubic-bezier(.22,1,.36,1)`). The offset is drawn, not laid out, as CSS `transform` is: nothing below the block moves
/// while it plays. Reduced motion is instant. A hidden block is REMOVED from the column, so a block that goes and comes back
/// mounts anew and plays again; the `@State` flag survives every redraw of the one that stays, so nothing replays (the app
/// is portrait only, so there is no rotation to replay on).
private struct MismatchIn: ViewModifier {
    let duration: TimeInterval
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.reviewEntranceInstant) private var instant
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown || instant || reduceMotion ? 1 : 0)
            .offset(y: shown || instant || reduceMotion ? 0 : -6)
            .onAppear {
                guard !shown else { return }
                if instant || reduceMotion {
                    shown = true
                } else {
                    withAnimation(Motion.brand(duration)) { shown = true }
                }
            }
    }
}

extension View {
    /// The block enters the column with `su-mismatch-in` over `duration`.
    func mismatchIn(_ duration: TimeInterval = Motion.mismatchIn) -> some View {
        modifier(MismatchIn(duration: duration))
    }
}

// MARK: - the four-column grid

/// A real grid: `repeat(4, 1fr)` is four equal columns whatever the tiles hold, and a row's cells stretch to the tallest in
/// it, as CSS grid items do. A `Layout`, not `LazyVGrid`: a lazy grid builds only the rows near the viewport, and the fit
/// tests (and a screen reader) need all sixteen tiles. Each cell is offered the column's width and the row's height.
struct FourColumnGrid: Layout {
    var columns = 4
    var spacing: CGFloat = 8

    private func cellWidth(_ total: CGFloat) -> CGFloat {
        max(0, (total - spacing * CGFloat(columns - 1)) / CGFloat(columns))
    }

    private func rowHeights(_ subviews: Subviews, cell: CGFloat) -> [CGFloat] {
        var heights: [CGFloat] = []
        var index = 0
        while index < subviews.count {
            let row = subviews[index..<min(index + columns, subviews.count)]
            heights.append(row.map { $0.sizeThatFits(ProposedViewSize(width: cell, height: nil)).height }.max() ?? 0)
            index += columns
        }
        return heights
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 320
        let heights = rowHeights(subviews, cell: cellWidth(width))
        let gaps = CGFloat(max(0, heights.count - 1)) * spacing
        return CGSize(width: width, height: heights.reduce(0, +) + gaps)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let cell = cellWidth(bounds.width)
        let heights = rowHeights(subviews, cell: cell)
        var y = bounds.minY
        for (row, height) in heights.enumerated() {
            for column in 0..<columns {
                let index = row * columns + column
                guard index < subviews.count else { break }
                let x = bounds.minX + CGFloat(column) * (cell + spacing)
                subviews[index].place(at: CGPoint(x: x, y: y), anchor: .topLeading,
                                      proposal: ProposedViewSize(width: cell, height: height))
            }
            y += height + spacing
        }
    }
}

// MARK: - the time, as the server takes it

/// The time picker's value as the server takes it: zero-padded 24 h, whatever the device's clock shows. The POSIX locale
/// keeps another region's digits (and its 12 h habit) out of a wire value.
func formatPickedTime(hour: Int, minute: Int) -> String {
    String(format: "%02d:%02d", locale: Locale(identifier: "en_US_POSIX"), hour, minute)
}

/// The picker's starting point for `value` (`HH:mm`, or empty for now), on today's date.
func pickerDate(for value: String, now: Date = Date(), calendar: Calendar = .current) -> Date {
    let parts = value.split(separator: ":")
    guard parts.count == 2, let hour = Int(parts[0]), let minute = Int(parts[1]),
          let date = calendar.date(bySettingHour: min(max(hour, 0), 23), minute: min(max(minute, 0), 59), second: 0, of: now)
    else { return now }
    return date
}

/// The picked date as `HH:mm`.
func pickedTime(_ date: Date, calendar: Calendar = .current) -> String {
    let parts = calendar.dateComponents([.hour, .minute], from: date)
    return formatPickedTime(hour: parts.hour ?? 0, minute: parts.minute ?? 0)
}

// MARK: - the follow-up inputs

/// `suFollowLabel`: 12 / 700, uppercase, 0.08 px, `--liq-fg-subtle`, 8 above its field.
private struct FollowLabel: View {
    let text: String

    var body: some View {
        Text(text.uppercased())
            .font(F.manrope(12, .bold))
            .tracking(0.08)
            .foregroundColor(.liqSubtle)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.bottom, 8)
    }
}

/// The follow-up field's chrome, `suFollowInput`: padding 14 16, radius 18, a 2 px `--liq-primary-500` border, white,
/// Manrope 15 / 1.4. CSS counts the border inside the box, so the padding here is the reference's plus the 2.
private struct FollowInputChrome<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 18)
        content()
            .padding(EdgeInsets(top: 16, leading: 18, bottom: 16, trailing: 18))
            .background(shape.fill(Color.liqElevated))
            .overlay(shape.strokeBorder(Color.liqPurple, lineWidth: 2))
            .contentShape(shape)
    }
}

/// The label over a follow-up and its field, together so a screen reader reads them as one question.
struct FollowUpBlock<Content: View>: View {
    let label: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            FollowLabel(text: label)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }
}

/// `Where did you meet?`'s field: a free-text input, `Enter location name` until typed. THE WHOLE BOX TAKES THE TAP: the
/// chrome's padding and border focus the field, not only the text line.
struct PlaceInput: View {
    let value: String
    let onChange: (String) -> Void
    @FocusState private var focused: Bool

    var body: some View {
        FollowInputChrome {
            TextField("", text: Binding(get: { value }, set: { onChange($0) }),
                      prompt: Text(ReviewCopy.placePlaceholder).foregroundColor(Color.liqSubtle))
                .font(F.manrope(15, .regular))
                .foregroundColor(.liqFg)
                .tint(.liqPurple)
                .focused($focused)
                .submitLabel(.done)
                .textInputAutocapitalization(.sentences)
                .frame(minHeight: 21)
                .accessibilityLabel(Text(ReviewCopy.placeFollowUp))
        }
        .frame(minHeight: ComponentSizes.minTapTarget)
        .onTapGesture { focused = true }
        .fitTapArea()
        .fitAnchor(FitAnchorID.reviewPlaceInput)
    }
}

/// `When did you meet?`'s field: the browser's `type=time` input, here a box showing `HH:mm` that opens the system's own
/// time picker (`DatePicker`, hour and minute, in a sheet with Cancel and Done). THE WHOLE BOX OPENS IT. Only Done answers, with
/// `pickedTime`. A sheet's swipe-down closes the sheet only, never the review.
struct TimeInput: View {
    let value: String
    let onChange: (String) -> Void
    @State private var picking = false

    var body: some View {
        Button { picking = true } label: {
            FollowInputChrome {
                // The empty `type=time` field's own placeholder.
                Text(value.isEmpty ? "--:--" : value)
                    .font(F.manrope(15, .regular))
                    .foregroundColor(.liqFg)
                    .frame(minHeight: 21, alignment: .leading)
            }
            .frame(minWidth: 140, alignment: .leading)
            .frame(minHeight: ComponentSizes.minTapTarget)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("\(ReviewCopy.timeFollowUp) \(value.isEmpty ? "none chosen" : value)"))
        .fitTapArea()
        .fitAnchor(FitAnchorID.reviewTimeInput)
        .sheet(isPresented: $picking) {
            TimePickerSheet(value: value, onDone: onChange)
        }
    }
}

/// What the time wheel's two buttons do, as plain values so the rule is tested without a view: the wheel starts on `value`
/// (or now) and holds a DRAFT; only Done turns the draft into an answer. The wheel has no "unset", so committing on open or on
/// every turn would answer "When did you meet?" with a time nobody chose; Cancel and a swipe-down commit nothing. Android's
/// dialog reports only on OK.
enum TimeWheelAction { case done, cancel }

struct TimeWheelDraft: Equatable {
    var picked: Date

    init(value: String, now: Date = Date(), calendar: Calendar = .current) {
        picked = pickerDate(for: value, now: now, calendar: calendar)
    }

    /// The `HH:mm` this action commits, or nil when it commits nothing.
    func result(_ action: TimeWheelAction, calendar: Calendar = .current) -> String? {
        action == .done ? pickedTime(picked, calendar: calendar) : nil
    }

    /// What a button does to the answer: Done reports the picked time, Cancel reports nothing. The sheet calls this and nothing
    /// else, so the tests drive the same path.
    func commit(_ action: TimeWheelAction, calendar: Calendar = .current, onDone: (String) -> Void) {
        if let time = result(action, calendar: calendar) { onDone(time) }
    }
}

/// The system's time wheel with an explicit Cancel and Done. Only Done reports; swiping the sheet down is a Cancel.
private struct TimePickerSheet: View {
    let onDone: (String) -> Void
    @State private var draft: TimeWheelDraft
    @Environment(\.dismiss) private var dismiss

    init(value: String, onDone: @escaping (String) -> Void) {
        self.onDone = onDone
        _draft = State(initialValue: TimeWheelDraft(value: value))
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(ReviewCopy.timeCancel) { finish(.cancel) }
                    .font(F.manrope(16, .semibold))
                    .foregroundColor(.liqMuted)
                    .minTapTarget()
                Spacer(minLength: 0)
                Button(ReviewCopy.timeDone) { finish(.done) }
                    .font(F.manrope(16, .bold))
                    .foregroundColor(.liqPurple)
                    .minTapTarget(alignment: .trailing)
            }
            .padding(.horizontal, ReviewMetrics.gutter)
            .padding(.top, 8)
            DatePicker("", selection: $draft.picked, displayedComponents: .hourAndMinute)
                .datePickerStyle(.wheel)
                .labelsHidden()
                .padding(.horizontal, ReviewMetrics.gutter)
        }
        .presentationDetents([.height(320)])
    }

    private func finish(_ action: TimeWheelAction) {
        draft.commit(action, onDone: onDone)
        dismiss()
    }
}
