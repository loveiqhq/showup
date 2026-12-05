// RatingSegment.swift
// ShowUp · the labelled segmented control every review answer uses (SHOWUP-203). Android's `RatingSegment.kt`.
//
// `RatingSegment` in `screen-rating-reference.jsx`: a white card, an uppercase eyebrow and a soft tray whose chosen segment
// fills with the sunset gradient, the violet glow and a check. A selected `dangerValue` turns red instead. ONE control for
// Reviews 01 to 05: `locked` and `lockedHint` are Review 04's and are built now, unused here.
//
// THE REFERENCE TAKES AN `icon` AND NEVER DRAWS IT (its markup has only the label span). The parameter is kept so the call
// sites read as the reference's do, and nothing is drawn for it: adding a mark the sheet lacks would be the "invented
// icon" the fidelity rules warn about.
//
// THE LABEL FIT RULE. Each option is ONE line, in the selected and the unselected state alike, so a tap never changes the
// row's height. The room for the label is the option's width less 8 (its 4 + 4 padding), 14 (the check) and 6 (the gap) --
// ALWAYS reserved, whether or not the check is shown. A label wider than that is drawn at `room / width` of its size, never
// below 0.8: a real font size, not a scale effect, so the touch area and the accessibility frame stay true.

import SwiftUI
import UIKit

/// What an option spends beside its label: 4 + 4 padding, the 14 check or lock, the 6 gap. Counted whether or not the check is shown.
let segmentFixed: CGFloat = 8 + 14 + 6

/// The smallest a label shrinks to: 0.8, which is 11.2 pt at the default type. Past it the label wraps between words.
let segmentFloor: CGFloat = 0.8

/// The scale an option's label is drawn at: 1 while the whole label fits one line in the room left by the padding, the
/// check and the gap, otherwise that room over the label's width, never below `floor`. Android's `segmentLabelScale`.
func segmentLabelScale(buttonWidth: CGFloat, labelWidth: CGFloat, floor: CGFloat = segmentFloor) -> CGFloat {
    let available = buttonWidth - segmentFixed
    if labelWidth <= available || labelWidth <= 0 { return 1 }
    return max(floor, available / labelWidth)
}

/// `text` on one line in Manrope Bold at `pointSize`, as drawn.
private func singleLineWidth(_ text: String, pointSize: CGFloat) -> CGFloat {
    let font = UIFont(name: PS.manropeBold, size: pointSize) ?? .systemFont(ofSize: pointSize, weight: .bold)
    return (text as NSString).size(withAttributes: [.font: font]).width
}

/// `0 8px 20px rgba(251,50,59,0.28)`: the red glow under a selected danger answer.
private let shadowDanger = [ShadowLayer(color: Color.liqDanger.opacity(0.28), y: 8, blur: 20)]

struct RatingSegment: View {
    let icon: BrandIcon
    let label: String
    let options: [String]
    let value: String?
    let onChange: (String) -> Void
    var locked: Bool = false
    var lockedHint: String? = nil
    var dangerValue: String? = nil
    /// The fit anchor of the whole card, for the tests.
    var anchor: String? = nil

    var body: some View {
        // The reference takes an icon and draws none: see the header.
        let _ = icon
        // `padding: 14` plus the 1 px border CSS counts inside the box.
        Card(padding: EdgeInsets(top: 15, leading: 15, bottom: 15, trailing: 15)) {
            HStack(alignment: .center, spacing: 8) {
                Text(label.uppercased())
                    .font(F.manrope(11.5, .heavy))
                    .tracking(0.12)
                    .foregroundColor(.liqSubtle)
                    .fixedSize(horizontal: false, vertical: true)
                    // `marginLeft: auto` on the lock label: this takes the room, so the gap stays the one 8.
                    .frame(maxWidth: .infinity, alignment: .leading)
                if locked {
                    HStack(spacing: 4) {
                        BrandIconView(icon: .lock, size: 12, stroke: 2.2, tint: .liqSubtle)
                        Text(ReviewSegmentCopy.locked.uppercased())
                            .font(F.manrope(10.5, .heavy))
                            .tracking(0.08)
                            .foregroundColor(.liqSubtle)
                    }
                    .fixedSize()
                }
            }
            .padding(.bottom, 10)
            // The tray: padding 5, gap 6, radius 16.
            HStack(spacing: 6) {
                ForEach(options.indices, id: \.self) { index in
                    let option = options[index]
                    let on = value == option
                    SegmentOption(text: option, on: on, danger: on && dangerValue != nil && option == dangerValue,
                                  locked: locked, onTap: { if !locked { onChange(option) } },
                                  lineAnchor: anchor.map { SegmentOption.lineAnchorID($0, option) })
                }
            }
            .padding(5)
            .background(RoundedRectangle(cornerRadius: 16).fill(Color.liqRaised.opacity(locked ? 0.96 : 1)))
            if locked, let lockedHint {
                HStack(alignment: .top, spacing: 6) {
                    BrandIconView(icon: .alertCircle, size: 13, stroke: 2.2, tint: .liqSubtle)
                        .padding(.top, 1)
                    Text(lockedHint)
                        .font(F.manrope(12, .regular))
                        .lineSpacing(TypeMetrics.lineSpacing(PS.manropeRegular, size: 12, multiple: 1.4))
                        .foregroundColor(.liqSubtle)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.top, 10)
            }
        }
        .fitAnchor(ifGiven: anchor)
    }
}

/// The lock label the reference spells `Locked` (Review 04's; unused until then).
enum ReviewSegmentCopy {
    static let locked = "Locked"
}

/// One option: 44 high (a floor, so the largest type grows it instead of clipping), radius 12, the fill and glow arriving
/// over 160 ms, the label on ONE line at the size the fit rule gives.
struct SegmentOption: View {
    let text: String
    let on: Bool
    let danger: Bool
    let locked: Bool
    let onTap: () -> Void
    /// Published only while the label is drawn on ONE line, so the fit tests can see an option that wrapped (its anchor is
    /// absent). Nil publishes nothing.
    var lineAnchor: String? = nil

    /// The id `lineAnchor` publishes for `option` of the segment anchored `segment`.
    static func lineAnchorID(_ segment: String, _ option: String) -> String { "\(segment):oneline:\(option)" }

    @ScaledMetric(relativeTo: .body) private var typeScale: CGFloat = 1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var lockedOff: Bool { locked && !on }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 12)
        Button(action: onTap) {
            sizer
                .overlay { GeometryReader { g in face(width: g.size.width).frame(width: g.size.width, height: g.size.height) } }
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .disabled(locked)
        // `transition: background 160ms, color 160ms, box-shadow 160ms` names no curve, so the browser runs CSS `ease`.
        // The fills are their own layers, so the animation touches them and the colour, never the layout.
        .background(fills(shape))
        .opacity(lockedOff ? 0.5 : 1)
        .fitTapArea()
        .accessibilityLabel(Text(text))
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }

    /// The height-giver: the SAME `FitWords` the face draws when the label does not fit one line, offered the same room (the
    /// option's width less the padding, the check and the gap), so it takes exactly the height the face takes, at the same
    /// scale, down to the third `FitWords` shrinks to at AX5. Where the label fits one line it is one line here too, so the
    /// option is the 44 floor. Hidden, but laid out; selected or not, it is the same box.
    private var sizer: some View {
        wrappedLabel(ink: .liqFg)
            .padding(EdgeInsets(top: 0, leading: 4 + 14 + 6, bottom: 0, trailing: 4))
            .frame(maxWidth: .infinity, minHeight: 44)
            .hidden()
            .accessibilityHidden(true)
    }

    /// The label wrapped between words with each word kept whole: the face's branch for a label that cannot fit one line even
    /// at the floor, and the sizer's measure of every label.
    private func wrappedLabel(ink: Color) -> some View {
        FitWords(text: text, font: { s in F.manrope(14 * segmentFloor * s, .bold) }) { s in
            Text(text)
                .font(F.manrope(14 * segmentFloor * s, .bold))
                .multilineTextAlignment(.center)
                .foregroundColor(ink)
        }
    }

    private func fills(_ shape: RoundedRectangle) -> some View {
        ZStack {
            SunsetFill(shape: shape, shadows: shadowViolet)
                .opacity(on && !danger ? 1 : 0)
            ShadowedShape(shape: shape, fill: Color.liqDanger, shadows: shadowDanger)
                .opacity(danger ? 1 : 0)
        }
        .animation(reduceMotion ? nil : Motion.cssEase(Motion.tint), value: on)
    }

    private func face(width: CGFloat) -> some View {
        let natural = singleLineWidth(text, pointSize: 14 * typeScale)
        let scale = segmentLabelScale(buttonWidth: width, labelWidth: natural)
        let room = max(0, width - segmentFixed)
        let fits = natural * scale <= room + 0.01
        let ink: Color = on ? .white : (lockedOff ? .liqSubtle : .liqFg)
        // Only the ink follows the state over 160 ms (the reference transitions background, colour and shadow): the
        // animation sits on the text alone, so the check's arrival and the label's centring are never animated.
        return HStack(spacing: 6) {
            if on {
                BrandIconView(icon: locked ? .lock : .check, size: 14, stroke: 2.6, tint: .white)
            }
            if fits {
                Text(text)
                    .font(F.manrope(14 * scale, .bold))
                    .foregroundColor(ink)
                    .animation(reduceMotion ? nil : Motion.cssEase(Motion.tint), value: on)
                    .lineLimit(1)
                    .fixedSize()
                    .fitAnchor(ifGiven: lineAnchor)
            } else {
                // Not even the floor fits one line: wrap between words, a word kept whole.
                wrappedLabel(ink: ink)
                    .animation(reduceMotion ? nil : Motion.cssEase(Motion.tint), value: on)
                    .frame(maxWidth: room)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
