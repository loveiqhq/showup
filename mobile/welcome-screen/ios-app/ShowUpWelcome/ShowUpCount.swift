//
//  ShowUpCount.swift
//  ShowUp · the Show-up display: a count of dates attended, never a percentage (SHOWUP-184)
//
//  The Swift twin of `designsystem/ShowUpCount.kt`. NEW SHARED COMPONENT, "next to Chip" as the ticket
//  puts it: `N dates attended` counts dates both people confirmed; 0 reads `New in the App` whether the
//  person is new or has had no confirmed date yet. A missed date is never counted, shown or recorded.
//
//  The reference's `ShowUpCount`: an inline pill, gap 6, Manrope 700 at line-height 1, the number at
//  800. `New` is 10% violet on violet with `sparkles`; a count is the kit's `good` tone (10% green on
//  #0A7A47) with `shield-check`. The icon is the type size + 1, and grows with the type.
//
//  `variant="dark"` (the Premium grid card, SHOWUP-185): over a photo, a count on `showUpTone(100)`'s
//  dark pill, `New in the App` on white at .92, both over a backdrop blur of 8 -- `glass`, what that
//  blur sees, drawn by the caller, who knows the photo.
//

import SwiftUI

enum ShowUpCountSize: Sendable {
    /// `4px 9px` at 11 -- the meet card's.
    case xs, sm, md

    var fontSize: CGFloat { switch self { case .xs: return 11; case .sm: return 12; case .md: return 12.5 } }
    var horizontal: CGFloat { switch self { case .xs: return 9; case .sm, .md: return 12 } }
    var vertical: CGFloat { switch self { case .xs: return 4; case .sm, .md: return 7 } }
}

/// The zero state's words: "whether the user is new or has had no confirmed date yet".
let showUpNew = "New in the App"

/// `N dates attended` · `1 date attended` · `New in the App`. Never a percentage.
func showUpCountLabel(_ count: Int) -> String {
    if count <= 0 { return showUpNew }
    return count == 1 ? "1 date attended" : "\(count) dates attended"
}

struct ShowUpCount<Glass: View>: View {
    let count: Int
    var size: ShowUpCountSize = .md
    /// `variant="dark"`, over a photo.
    var dark = false
    /// The width the pill has to fit, when the caller knows it -- a narrow card or column. One line
    /// wherever it fits; otherwise it wraps between words, and where one word alone is wider than the
    /// room beside the icon (the largest type on a narrow phone) the type shrinks just enough, never
    /// breaking inside a word and never running past the card (the 185/186 audit, 26 Oct 2026). Nil
    /// keeps the pill's own width, as the meet card's row measures it.
    var fitWidth: CGFloat? = nil
    /// Behind the fill, clipped to the pill: the photo under it, blurred.
    @ViewBuilder var glass: () -> Glass

    /// The type size the user chose, as a factor of the default -- the icon follows the type.
    @ScaledMetric(relativeTo: .body) private var typeScale: CGFloat = 1

    var body: some View {
        let isNew = count <= 0
        let ink: Color = isNew ? .liqPurple : (dark ? .liqShowUpDarkInk : .liqSuccessFg)
        let fill: Color = dark
            ? (isNew ? Color.liqElevated.opacity(0.92) : .liqShowUpDarkFill)
            : (isNew ? Color.liqPurple.opacity(0.10) : Color.liqSuccess.opacity(0.10))
        let fs = size.fontSize
        let icon = (fs + 1) * typeScale
        let shrink = wordScale(room: fitWidth.map { $0 - 2 * size.horizontal - icon - 6 })
        HStack(spacing: 6) {
            BrandIconView(icon: isNew ? .sparkles : .shieldCheck, size: icon, stroke: 2.2, tint: ink)
            ViewThatFits(in: .horizontal) {
                label(isNew: isNew, scale: shrink)
                    .foregroundColor(ink)
                    .lineLimit(1)
                    .fixedSize()
                    // `line-height: 1` as CSS lays it out: the pill is the icon and its padding, not
                    // Manrope's natural line.
                    .cssLineBox(fs * shrink * typeScale)
                // Wrapped: Manrope's own line, since SwiftUI sets no line closer than the font's. Fitted
                // to a column it was not told the width of (`.infinity`), a word wider than that column
                // shrinks where it is laid out -- it read `atten` / `ded` at AX5 on a 320 phone.
                if fitWidth == .infinity {
                    FitWords(text: isNew ? showUpNew : showUpCountLabel(count),
                             font: { s in F.manrope(fs * shrink * s, .heavy) }) { s in
                        label(isNew: isNew, scale: shrink * s)
                            .foregroundColor(ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } else {
                    label(isNew: isNew, scale: shrink)
                        .foregroundColor(ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.horizontal, size.horizontal)
        .padding(.vertical, size.vertical)
        // The pill hugs what it holds; the cap below only limits what it is offered.
        .background(ZStack { glass(); Capsule().fill(fill) }.clipShape(Capsule()))
        .frame(maxWidth: fitWidth, alignment: .leading)
        .fixedSize(horizontal: fitWidth == nil, vertical: false)
        // One element for VoiceOver: the sentence, not an icon and two runs of text.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(showUpCountLabel(count)))
    }

    /// How far the type shrinks so the widest word fits `room`: 1 when it does, never under .6.
    private func wordScale(room: CGFloat?) -> CGFloat {
        guard let room, room > 0 else { return 1 }
        let font = TypeMetrics.uiFont(PS.manropeXBold, size.fontSize * typeScale,
                                      fallback: .systemFont(ofSize: size.fontSize * typeScale, weight: .heavy))
        let widest = showUpCountLabel(count).split(separator: " ")
            .map { (String($0) as NSString).size(withAttributes: [.font: font]).width }
            .max() ?? 0
        return widest <= room ? 1 : max(0.6, room / widest)
    }

    private func label(isNew: Bool, scale: CGFloat) -> Text {
        let fs = size.fontSize * scale
        if isNew { return Text(showUpNew).font(F.manrope(fs, .bold)) }
        let rest = showUpCountLabel(count).dropFirst(String(count).count)
        return Text(String(count)).font(F.manrope(fs, .heavy)) + Text(String(rest)).font(F.manrope(fs, .bold))
    }
}

extension ShowUpCount where Glass == EmptyView {
    /// The count with nothing behind its fill: every use but the photo card's.
    init(count: Int, size: ShowUpCountSize = .md, dark: Bool = false, fitWidth: CGFloat? = nil) {
        self.init(count: count, size: size, dark: dark, fitWidth: fitWidth, glass: { EmptyView() })
    }
}

// MARK: - the show-up RECORD: the last five counted dates as dots (SHOWUP-212, R9)

/// The other person's last counted dates: how many were confirmed and how many counted (at most five, the server's cap).
/// Android's `ShowUpRecord`.
struct ShowUpRecord: Equatable, Sendable {
    var confirmed: Int
    var counted: Int
}

/// What the pill draws. `isNew`: no counted date yet. Otherwise `total` dots (the reference's `min(5, of)`), the first
/// `filled` of them solid, never more than the total.
struct ShowUpPill: Equatable, Sendable {
    var isNew: Bool
    var total: Int
    var filled: Int
}

/// The reference's `ShowUpCount({count, of})` as a rule: `New` before the first counted date, else `min(5, counted)` dots.
func showUpPill(_ r: ShowUpRecord) -> ShowUpPill {
    // New is decided by the counted dates alone, whatever `confirmed` says: a record with nothing counted has no dots.
    if r.counted <= 0 { return ShowUpPill(isNew: true, total: 0, filled: 0) }
    let total = min(5, max(r.counted, 0))
    return ShowUpPill(isNew: false, total: total, filled: min(max(r.confirmed, 0), total))
}

/// What VoiceOver says: `{filled} of {total} dates confirmed`, `New` before the first counted date.
func showUpPillDescription(_ p: ShowUpPill) -> String { p.isNew ? ShowUpCountCopy.new : String(format: ShowUpCountCopy.confirmedOf, p.filled, p.total) }

/// The record pill's words, in one place so localisation finds them: the visible `New` and the spoken sentence. They live
/// with the component, not in `DateCopy`, as Android's `ShowUpCountCopy` does (Search 01 reuses the pill).
enum ShowUpCountCopy {
    static let new = "New"
    static let confirmedOf = "%d of %d dates confirmed"
}

/// The scales the record pill tries, widest first: 1 is the reference's size, 0.6 the floor (`FitWords`' and Android's
/// `SHOW_UP_RECORD_MIN_SCALE`). The first that fits the room is kept; where none does the last is drawn.
let showUpRecordScales: [CGFloat] = [1, 0.95, 0.9, 0.85, 0.8, 0.75, 0.7, 0.65, 0.6]  // `body` builds its candidates from this

/// The reference's `ShowUpCount` of 8 Dec 2026: `●●●●○ 4/5 ⓘ`, or `New ⓘ`. Android's `ShowUpCount(record, size)`. A NEW view
/// beside `ShowUpCount` (a generic over its photo glass, which this has none of), which Search keeps as built (Esma: the
/// record is on the Date screen and its profile only until Search 01 ships).
///
/// Soft variant only. Drawn exactly as the reference and NOT a button: the info glyph opens `ShowUpInfoSheet`, which is
/// Search 01's and not built, so there is no button trait and no tap until it exists.
/// Padding `7 11 7 12` at sm, `4 8 4 9` at xs; the dot is 7 (xs 6) with a gap of 3, solid at full ink, the rest at .25;
/// the number at 800; the info glyph is fs + 2 at stroke 2.1, .7 opacity and 1 to its left. Line-height 1 and no wrap, as
/// the kit: it grows with the type. Where even that leaves it wider than the room it is offered (the largest type in
/// About's column on a 320 phone) the type and glyphs shrink just enough, never under 60 %: the rule `FitWords` and the
/// count above follow (one line, never cut), tried in 5 % steps by `ViewThatFits` against the room it is offered. The
/// dots and padding stay at the reference's sizes. Android's twin is `ShowUpCount(record, size)` (`showUpRecordScale`).
struct ShowUpRecordCount: View {
    let record: ShowUpRecord
    var size: ShowUpCountSize = .sm

    /// The type size the user chose, as a factor of the default: the glyphs follow the type, as Android's sp-sized ones.
    @ScaledMetric(relativeTo: .body) private var typeScale: CGFloat = 1

    var body: some View {
        let pill = showUpPill(record)
        ViewThatFits(in: .horizontal) {
            ForEach(showUpRecordScales, id: \.self) { scale in
                content(pill, scale: scale).fixedSize()
            }
        }
        // One element for VoiceOver: the sentence, not dots, a glyph and two runs of text.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(showUpPillDescription(pill)))
    }

    private func content(_ pill: ShowUpPill, scale: CGFloat) -> some View {
        let ink: Color = pill.isNew ? .liqPurple : .liqSuccessFg
        let fill: Color = pill.isNew ? Color.liqPurple.opacity(0.10) : Color.liqSuccess.opacity(0.10)
        let xs = size == .xs
        let fs = size.fontSize * scale
        let dot: CGFloat = xs ? 6 : 7
        return HStack(spacing: 6) {
            if pill.isNew {
                BrandIconView(icon: .sparkles, size: (fs + 1) * typeScale, stroke: 2.2, tint: ink)
                Text(ShowUpCountCopy.new).font(F.manrope(fs, .bold)).foregroundColor(ink)
                    .lineLimit(1).fixedSize()
                    // `line-height: 1` as CSS lays it out: the pill is the glyph and its padding, not Manrope's line.
                    .cssLineBox(fs * typeScale)
            } else {
                HStack(spacing: 3) {
                    ForEach(0..<pill.total, id: \.self) { i in
                        Circle().fill(ink.opacity(i < pill.filled ? 1 : 0.25)).frame(width: dot, height: dot)
                    }
                }
                (Text("\(pill.filled)").font(F.manrope(fs, .heavy)) + Text("/\(pill.total)").font(F.manrope(fs, .bold)))
                    .foregroundColor(ink)
                    .lineLimit(1).fixedSize()
                    .cssLineBox(fs * typeScale)
            }
            BrandIconView(icon: .info, size: (fs + 2) * typeScale, stroke: 2.1, tint: ink)
                .opacity(0.7)
                .padding(.leading, 1)
        }
        .padding(EdgeInsets(top: size.vertical, leading: xs ? 9 : 12, bottom: size.vertical, trailing: xs ? 8 : 11))
        .background(Capsule().fill(fill))
    }
}
