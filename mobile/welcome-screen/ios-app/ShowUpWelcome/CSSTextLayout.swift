//
//  CSSTextLayout.swift
//  ShowUp · text laid out the way the references' CSS lays it out: `text-wrap: pretty`, and the CSS
//  line box
//
//  The Swift twin of `designsystem/PrettyWrap.kt` and `designsystem/CssLineBox.kt`; their headers
//  hold the measurements. In short:
//
//  `text-wrap: pretty`. THE RULE IS CHROME'S, MEASURED (headless Chrome, 375 layouts, 14 Oct 2026):
//  it re-wraps only when the greedy last line is ONE WORD -- an em run joined by no-break spaces is
//  one word -- narrower than a third of the width, and then it pulls exactly one word down to it. A
//  two-word last line is never touched however short; a long single word keeps its line. The sheets
//  show it: Check-In 02's subline ends `… See How it works for` / `more info.`, its headline reads
//  `When can you` / `date today?`, where a greedy wrap leaves `info.` and `today?` alone.
//
//  THE CSS LINE BOX. CSS gives every line a box exactly `line-height` tall and centres the font's
//  content area in it, so the first baseline sits `L / 2 + (ascent - descent) / 2` below the top.
//  TextKit with `lineHeightMultiple` takes the difference from above the first line instead, so a
//  two-line Lora 34 / 1.1 headline sat about 3pt high against the sheet. Under the line box the text
//  is moved so its FIRST BASELINE is where CSS puts it, read off the laid-out text's own baselines,
//  and the block reports n lines of L.
//
//  Measured with the same TextKit stack `WashLabel` already uses to find its italic run, so the
//  breaks computed here are the breaks the label makes.
//

import SwiftUI
import UIKit

enum CSSTextLayout {

    /// One layout of a paragraph at a width.
    struct Lines: Equatable {
        /// How many lines it takes.
        let count: Int
        /// Where the last line starts, as a character offset.
        let lastStart: Int
        /// The last line's text, trimmed.
        let lastText: String
        /// The last line's inked width.
        let lastWidth: CGFloat
        /// The first line's baseline, from the top.
        let firstBaseline: CGFloat
    }

    /// `text` as its words wrap. A UILabel writes its `lineBreakMode` into its attributed text, and a
    /// truncating paragraph lays TextKit out on ONE line -- so the Date screen's clamped preview
    /// measured a single line and never re-wrapped its orphan (iOS evidence C, 4 Nov 2026). The
    /// breaks are the paragraph's; the clamp is the label's.
    static func wrapping(_ text: NSAttributedString) -> NSAttributedString {
        let out = NSMutableAttributedString(attributedString: text)
        text.enumerateAttribute(.paragraphStyle, in: NSRange(location: 0, length: text.length)) { value, range, _ in
            guard let style = value as? NSParagraphStyle, style.lineBreakMode != .byWordWrapping,
                  let copy = style.mutableCopy() as? NSMutableParagraphStyle else { return }
            copy.lineBreakMode = .byWordWrapping
            out.addAttribute(.paragraphStyle, value: copy, range: range)
        }
        return out
    }

    /// `text` laid out at `width` by TextKit, with no padding in the line fragments -- as UILabel
    /// lays it out.
    static func lines(_ text: NSAttributedString, width: CGFloat) -> Lines {
        let storage = NSTextStorage(attributedString: wrapping(text))
        let manager = NSLayoutManager()
        let container = NSTextContainer(size: CGSize(width: max(width, 1), height: .greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        storage.addLayoutManager(manager)
        manager.addTextContainer(container)
        manager.ensureLayout(for: container)

        var count = 0
        var firstBaseline: CGFloat = 0
        var lastGlyphs = NSRange(location: 0, length: 0)
        var lastUsed = CGRect.zero
        manager.enumerateLineFragments(forGlyphRange: NSRange(location: 0, length: manager.numberOfGlyphs)) {
            rect, used, _, glyphs, _ in
            if count == 0 {
                firstBaseline = rect.minY + manager.location(forGlyphAt: glyphs.location).y
            }
            count += 1
            lastGlyphs = glyphs
            lastUsed = used
        }
        let chars = manager.characterRange(forGlyphRange: lastGlyphs, actualGlyphRange: nil)
        let whole = text.string as NSString
        let lastText = chars.location == NSNotFound ? "" : whole.substring(with: chars)
        return Lines(count: count,
                     lastStart: chars.location == NSNotFound ? 0 : chars.location,
                     lastText: lastText.trimmingCharacters(in: .whitespacesAndNewlines),
                     lastWidth: lastUsed.width,
                     firstBaseline: firstBaseline)
    }

    /// The width at which `text` wraps as CSS `text-wrap: pretty` would inside `full`: `full`
    /// itself unless the greedy wrap ends on an orphan -- and never a width under `widestUnbreakable`,
    /// where a word would break inside to move. Android's `prettyWidthPx`.
    static func prettyWidth(_ text: NSAttributedString, within full: CGFloat) -> CGFloat {
        guard full > 1 else { return full }
        let greedy = lines(text, width: full)
        guard greedy.count > 1 else { return full }
        // An orphan is one word -- no breaking space in it -- under a third of the width.
        if greedy.lastText.contains(" ") || greedy.lastWidth >= full / 3 { return full }
        // Narrowed, a width either still breaks as greedy did or has moved a word down (or gained a
        // line). That test is MONOTONE in the width, so the widest width that moves something is a
        // binary search away. In half points: the label lays out in points, not pixels.
        func moved(_ halves: Int) -> Bool {
            let r = lines(text, width: CGFloat(halves) / 2)
            return r.count > greedy.count || r.lastStart < greedy.lastStart
        }
        var lo = 2
        var hi = Int(full * 2)
        while lo < hi {
            let mid = (lo + hi + 1) / 2
            if moved(mid) { lo = mid } else { hi = mid - 1 }
        }
        // Half a point inside the edge where the word comes back, so a label whose own arithmetic
        // differs from TextKit's in the last decimal still breaks where this did -- and never under
        // the widest unbreakable piece. Where the line above the orphan holds one piece wider than
        // the rest, the only width that pulls anything down is under it: TextKit splits the piece
        // and its fragment is what moves (`Incomprehensibiliti` / `es word`; the review of
        // SHOWUP-199, 27 Nov 2026). Then there is no pretty width, and the paragraph keeps `full`.
        let minContent = widestUnbreakable(text)
        for halves in [lo - 1, lo] where halves >= 2 && CGFloat(halves) / 2 >= minContent {
            let pulled = lines(text, width: CGFloat(halves) / 2)
            // Only a word pulled down at the SAME line count is Chrome's re-wrap.
            if pulled.count == greedy.count && pulled.lastStart < greedy.lastStart {
                return CGFloat(halves) / 2
            }
        }
        return full
    }

    /// Where CSS puts the first baseline of a line box `lineHeight` tall, for `font`.
    static func cssFirstBaseline(lineHeight: CGFloat, font: UIFont) -> CGFloat {
        lineHeight / 2 + (font.ascender + font.descender) / 2
    }

    /// The width of `text`'s widest unbreakable piece at its own fonts and tracking: CSS's min-content
    /// width, the floor under both balance searches (this file's and `WashHost`'s). A piece ends only at
    /// a breaking space -- a no-break space joins, so an em run whose spaces are no-break is one piece,
    /// as the line breaker sees it. Not `widestWordWidth`, which splits at every `isWhitespace`, no-break
    /// spaces included, and measures in one font. Android's `minContentPx`.
    ///
    /// UNROUNDED: each search rounds it up to its own grid, half points or whole ones. Rounded here
    /// first, a floor a point over the piece would move a headline that split nothing -- Android's
    /// rounded floor moved three by a pixel (the 22 Nov 2026 fit sweep).
    static func widestUnbreakable(_ text: NSAttributedString) -> CGFloat {
        let whole = text.string as NSString
        var widest: CGFloat = 0
        var start = 0
        for i in 0...whole.length {
            if i < whole.length && !breakingSpaces.contains(whole.character(at: i)) { continue }
            if i > start { widest = max(widest, width(of: text, NSRange(location: start, length: i - start))) }
            start = i + 1
        }
        return widest
    }

    /// The width of the unbreakable piece of `text` that holds `range` -- the em run with whatever touches it, `met.`
    /// with its full stop -- at its own fonts: how wide the run is to the line breaker. `WashHost` lets the run's
    /// own spaces break where this is wider than the box.
    static func pieceWidth(_ text: NSAttributedString, around range: NSRange) -> CGFloat {
        let whole = text.string as NSString
        var start = range.location
        var end = NSMaxRange(range)
        while start > 0 && !breakingSpaces.contains(whole.character(at: start - 1)) { start -= 1 }
        while end < whole.length && !breakingSpaces.contains(whole.character(at: end)) { end += 1 }
        return width(of: text, NSRange(location: start, length: end - start))
    }

    /// The characters a line may break at. A no-break space is not one.
    private static let breakingSpaces: Set<unichar> = [0x20, 0x0A, 0x0D, 0x09, 0x200B]

    /// `range` of `text` set on one line, unrounded.
    private static func width(of text: NSAttributedString, _ range: NSRange) -> CGFloat {
        let piece = NSMutableAttributedString(attributedString: text.attributedSubstring(from: range))
        // One line's width: alignment and line height do not change it, and a truncating mode a label
        // wrote into the paragraph would only get in the way.
        piece.removeAttribute(.paragraphStyle, range: NSRange(location: 0, length: piece.length))
        return piece.boundingRect(with: CGSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude),
                                  options: [.usesLineFragmentOrigin], context: nil).width
    }

    /// The width at which `text` wraps as CSS `text-wrap: balance` would inside `full`: the narrowest
    /// width that keeps the greedy line count, so the lines come out even -- and never narrower than
    /// `widestUnbreakable`. `full` for one line, and where that piece is already wider than `full`.
    /// Android's `balancedWidthPx`; in half points, as `prettyWidth` searches.
    ///
    /// THE FLOOR IS CSS'S MIN-CONTENT WIDTH. Chrome never balances a block below its widest unbreakable
    /// piece: it would overflow rather than break inside a word. TextKit breaks inside it instead, by
    /// character, often at the same line count, so a search from the bottom settled below the piece
    /// and split it -- Android's Date 08 B drew `didn't feel comforta` / `ble in the situation.`
    /// (SHOWUP-199, 22 Nov 2026), and this search is the same one. Above the floor nothing moves.
    static func balancedWidth(_ text: NSAttributedString, within full: CGFloat) -> CGFloat {
        guard full > 1 else { return full }
        let target = lines(text, width: full).count
        guard target > 1 else { return full }
        let floorHalves = Int((widestUnbreakable(text) * 2).rounded(.up))
        if floorHalves >= Int(full * 2) { return full }
        var lo = max(2, floorHalves)
        var hi = Int(full * 2)
        while lo < hi {
            let mid = (lo + hi) / 2
            if lines(text, width: CGFloat(mid) / 2).count <= target { hi = mid } else { lo = mid + 1 }
        }
        return CGFloat(lo) / 2
    }

    /// The width the paragraph breaks at inside `full`: balanced, pretty, or all of it.
    static func wrapWidth(_ text: NSAttributedString, within full: CGFloat, pretty: Bool, balance: Bool) -> CGFloat {
        if balance { return balancedWidth(text, within: full) }
        return pretty ? prettyWidth(text, within: full) : full
    }
}

// MARK: - the CSS line box, for a SwiftUI Text

/// A `Text` laid out as CSS lays out a block: n lines of `lineHeight`, its first baseline where CSS
/// puts it. Android's `Modifier.cssLineBox`.
///
/// WHY: SwiftUI gives a text its font's own line height at the top of the first line and the bottom
/// of the last, whatever line height is asked for -- and cannot set a line TIGHTER than the font at
/// all. At `34 / 1` the Search name kept Lora's natural box, some 6 deeper than CSS's, and sat that
/// much higher over its pill (the 184 evidence review, 24 Oct 2026). This reads the laid-out text's
/// own baselines -- nothing about the font is assumed -- and reports the CSS box; the glyphs may draw
/// outside it, as they do in CSS.
///
/// A line height below the font's own is honoured for the BOX, not between lines: SwiftUI will not
/// draw lines closer than the font, so a second line of such text runs past the box's bottom. Every
/// use in Search is a single line there (a name, a title, a count).
struct CSSLineBox: Layout {
    let lineHeight: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let text = subviews.first else { return .zero }
        let box = measure(text, proposal)
        return CGSize(width: box.size.width, height: box.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let text = subviews.first else { return }
        let box = measure(text, ProposedViewSize(width: bounds.width, height: nil))
        text.place(at: CGPoint(x: bounds.minX, y: bounds.minY - box.shift),
                   proposal: ProposedViewSize(width: bounds.width, height: box.size.height))
    }

    /// The text's own size, the CSS box's height, and how far up the text moves to sit in it.
    private func measure(_ text: LayoutSubview, _ proposal: ProposedViewSize) -> (size: CGSize, height: CGFloat, shift: CGFloat) {
        let width = ProposedViewSize(width: proposal.width, height: nil)
        let size = text.sizeThatFits(width)
        let d = text.dimensions(in: width)
        let first = d[VerticalAlignment.firstTextBaseline]
        let last = d[VerticalAlignment.lastTextBaseline]
        let ascent = first
        let descent = size.height - last
        // The pitch SwiftUI used between lines: the line height asked for, or the font's own if that
        // is taller -- it will not set lines closer.
        let pitch = max(lineHeight, ascent + descent)
        let lines = max(1, Int(((last - first) / pitch).rounded()) + 1)
        let cssFirst = lineHeight / 2 + (ascent - descent) / 2
        // The first line's box, then each further line where SwiftUI actually set it: `pitch` apart,
        // not `lineHeight` -- n lines of the CSS height left every line past the first running over
        // what lay under the box wherever the font's own line is the taller (the 4 Nov 2026 device
        // audit). One line, or lines set at the CSS pitch, measure exactly as CSS does.
        let height = lines > 1 ? (last - first) + lineHeight : lineHeight
        return (size, height, ascent - cssFirst)
    }
}

extension View {
    /// This text laid out in CSS line boxes of `lineHeight` -- see `CSSLineBox`.
    func cssLineBox(_ lineHeight: CGFloat) -> some View {
        CSSLineBox(lineHeight: lineHeight) { self }
    }

    /// This SwiftUI `Text` -- `text` in the UIKit face `fontName` at `size` points -- wrapped as CSS `text-wrap: pretty`
    /// wraps it -- see `PrettyWrapLayout`.
    func prettyWrap(_ text: String, fontName: String, size: CGFloat) -> some View {
        PrettyWrapLayout(text: text, fontName: fontName, size: size) { self }
    }
}

/// `text-wrap: pretty` for a SwiftUI `Text` that keeps its own line box: the text is offered the width
/// `CSSTextLayout.prettyWidth` finds for the same words in the same face, and the block keeps the whole width, as CSS
/// does. Only the breaks move -- one word down, at the same line count -- so the height, the pitch and a `cssLineBox`'s
/// first baseline are the text's own. Android's `Modifier.prettyWrap`.
///
/// NOT `PrettyText`: that is a UILabel with TextKit's line box (`lineHeightMultiple`), whose first baseline and line pitch
/// differ from a `cssLineBox` text's by a fraction of a point -- enough to move a row a fit ladder measures.
///
/// The face is a name and a size, not a `UIFont`, so this layout holds only values.
struct PrettyWrapLayout: Layout {
    let text: String
    let fontName: String
    let size: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let child = subviews.first else { return .zero }
        // An ideal-size question has no width to wrap inside: the text answers it as it would alone.
        guard let full = proposal.width, full > 0, full < .infinity else { return child.sizeThatFits(proposal) }
        let fit = child.sizeThatFits(ProposedViewSize(width: usedWidth(within: full), height: proposal.height))
        return CGSize(width: full, height: fit.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let child = subviews.first else { return }
        child.place(at: bounds.origin, anchor: .topLeading,
                    proposal: ProposedViewSize(width: usedWidth(within: bounds.width), height: bounds.height))
    }

    private func usedWidth(within full: CGFloat) -> CGFloat {
        let font = UIFont(name: fontName, size: size) ?? .systemFont(ofSize: size)
        return CSSTextLayout.prettyWidth(NSAttributedString(string: text, attributes: [.font: font]), within: full)
    }
}

/// A paragraph of body copy with CSS `text-wrap: pretty` -- the No hours today? body, the gate's
/// body, Check-In 02's subline, the uplift inspirations and the footer's toast. Android's
/// `Modifier.prettyWrap` on a `Text`.
///
/// WHY A UIKit WRAPPER (`ios-app/CLAUDE.md`: no new `UIViewRepresentable` without a reason): the
/// re-wrap needs the paragraph's line breaks at a given width -- where the last line starts and how
/// wide it is -- and SwiftUI's `Text` exposes neither. The label is laid out by the same TextKit that
/// measured it, so the breaks are the breaks it draws. Like the CSS it copies, it keeps the whole
/// width it is offered and moves only the breaks: start-aligned at the start, centred in the middle.
struct PrettyText: UIViewRepresentable {
    /// (text, emphasised) -- an emphasised run takes `emphasisFont` and `emphasisColor`.
    let runs: [(String, Bool)]
    let font: UIFont
    let lineHeight: CGFloat
    let color: Color
    var emphasisFont: UIFont? = nil
    var emphasisColor: Color? = nil
    var centered: Bool = false
    var pretty: Bool = true
    /// `text-wrap: balance` instead -- the Search prompt topic (SHOWUP-184). Wins over `pretty`.
    var balance: Bool = false
    /// As wide as its widest line when `pretty` did not narrow it -- a one-line toast shrinks to its
    /// text, as the reference's centred flex column and Android's `prettyWrap` do. Off, the
    /// paragraph keeps every point it is offered.
    var hugs: Bool = false
    /// Keep the same line renderer even when the last line needs no orphan correction.
    var textKitAtFullWidth: Bool = false
    /// 0 for no limit; more clamps with an ellipsis, AFTER the breaks are chosen on the whole text --
    /// `text-wrap: pretty` under `-webkit-line-clamp`, as the Date screen's message preview has it.
    var maxLines: Int = 0
    /// CSS `letter-spacing` in points (`-0.01em` of 26 is -0.26); 0 leaves the font's own kerning alone, which a
    /// zero `kern` attribute would switch off.
    var tracking: CGFloat = 0
    /// Indexes of emphasised runs drawn bold in the body colour, not `emphasisColor`: the reference's `<b>` beside a
    /// `<strong style="color: ink">` in one paragraph (Date 06's I body).
    var quietEmphasis: Set<Int> = []
    /// A run's own face and ink, by index, over `emphasisFont`: Date 07's red 800 `no-show` beside a `<strong>` in one
    /// paragraph, and its `<em>` (the skew of the upright, `TypeMetrics.oblique`) in the paragraph's own ink.
    var runFaces: [Int: (font: UIFont, color: Color)] = [:]

    /// This text clamped to `n` lines.
    func lines(_ n: Int) -> PrettyText {
        var clamped = self
        clamped.maxLines = n
        return clamped
    }

    /// The type size the user chose, as a factor of the default: 1 at the default size. The fonts
    /// here are UIFonts built at a fixed size, which Dynamic Type never touches on its own -- so at
    /// the largest sizes these paragraphs stayed put while the `F.manrope` text around them grew.
    /// Relative to body, as `F.manrope` text scales.
    @ScaledMetric(relativeTo: .body) private var typeScale: CGFloat = 1

    init(_ text: String, font: UIFont, lineHeight: CGFloat, color: Color, centered: Bool = false,
         hugs: Bool = false, balance: Bool = false, textKitAtFullWidth: Bool = false) {
        self.runs = [(text, false)]
        self.font = font
        self.lineHeight = lineHeight
        self.color = color
        self.centered = centered
        self.hugs = hugs
        self.balance = balance
        self.textKitAtFullWidth = textKitAtFullWidth
    }

    init(runs: [(String, Bool)], font: UIFont, lineHeight: CGFloat, color: Color,
         emphasisFont: UIFont?, emphasisColor: Color?, centered: Bool = false, pretty: Bool = true) {
        self.runs = runs
        self.font = font
        self.lineHeight = lineHeight
        self.color = color
        self.emphasisFont = emphasisFont
        self.emphasisColor = emphasisColor
        self.centered = centered
        self.pretty = pretty
    }

    func makeUIView(context: Context) -> PrettyLabel {
        let v = PrettyLabel()
        v.numberOfLines = 0
        v.setContentCompressionResistancePriority(.required, for: .vertical)
        v.setContentHuggingPriority(.required, for: .vertical)
        return v
    }

    func updateUIView(_ v: PrettyLabel, context: Context) {
        let base = font.withSize(font.pointSize * typeScale)
        let emphasis = emphasisFont.map { $0.withSize($0.pointSize * typeScale) }
        let para = NSMutableParagraphStyle()
        // A CSS line-height is a multiple of the FONT SIZE; lineHeightMultiple is a multiple of the
        // font's own line height -- the conversion WashHeadline documents.
        para.lineHeightMultiple = lineHeight * typeScale / base.lineHeight
        para.alignment = centered ? .center : .natural
        let out = NSMutableAttributedString()
        for (index, (text, emphasised)) in runs.enumerated() {
            let inked = emphasised && !quietEmphasis.contains(index)
            var attributes: [NSAttributedString.Key: Any] = [
                .font: emphasised ? (emphasis ?? base) : base,
                .foregroundColor: UIColor(inked ? (emphasisColor ?? color) : color),
                .paragraphStyle: para,
            ]
            if let face = runFaces[index] {
                attributes[.font] = face.font.withSize(face.font.pointSize * typeScale)
                attributes[.foregroundColor] = UIColor(face.color)
            }
            if tracking != 0 { attributes[.kern] = tracking * typeScale }
            out.append(NSAttributedString(string: text, attributes: attributes))
        }
        v.attributedText = out
        // Clamped: the paragraph keeps wrapping, and the LABEL truncates its last line -- a truncating
        // paragraph style would make UIKit lay the text out on one line whatever `numberOfLines` says.
        v.numberOfLines = maxLines
        if maxLines > 0 { v.lineBreakMode = .byTruncatingTail }
        v.pretty = pretty
        v.balance = balance
        v.textKitAtFullWidth = textKitAtFullWidth
        v.invalidateIntrinsicContentSize()
        v.setNeedsDisplay()
    }

    /// The whole width offered, and the height of the paragraph broken at its pretty width.
    func sizeThatFits(_ proposal: ProposedViewSize, uiView v: PrettyLabel, context: Context) -> CGSize? {
        guard let width = proposal.width, width > 0, width < .infinity,
              let text = v.attributedText else { return nil }
        let used = CSSTextLayout.wrapWidth(text, within: width, pretty: pretty, balance: balance)
        let fit = v.sizeThatFits(CGSize(width: used, height: .greatestFiniteMagnitude))
        // Narrowed, it keeps the whole width and the label places the text inside it. Hugging and
        // not narrowed, every line already fits its widest one, so the breaks do not change.
        let hugged = hugs && used >= width ? min(width, ceil(fit.width)) : width
        return CGSize(width: hugged, height: fit.height)
    }
}

/// Draws its paragraph inside its pretty width, placed as the paragraph's alignment says.
final class PrettyLabel: UILabel {
    var pretty = true
    var balance = false
    var textKitAtFullWidth = false

    override func drawText(in rect: CGRect) {
        guard pretty || balance, let label = attributedText else { return super.drawText(in: rect) }
        let text = CSSTextLayout.wrapping(label)
        let used = CSSTextLayout.wrapWidth(text, within: rect.width, pretty: pretty, balance: balance)
        guard textKitAtFullWidth || used < rect.width else { return super.drawText(in: rect) }
        let centred = textAlignment == .center
            || (text.length > 0
                && (text.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle)?.alignment == .center)
        let x = centred ? rect.minX + (rect.width - used) / 2 : rect.minX
        // DRAWN BY TEXTKIT, the engine that measured the breaks. Not `super.drawText(in:)` with a
        // narrowed rect: UILabel lays out for its own bounds and drew only the first line. Not
        // NSAttributedString drawing capped at the label's height either: it measures a hair taller
        // than UILabel sizes, and a line that does not wholly fit is silently left out. Both ways the
        // Date screen's `Sort last-minute details before` lost `you meet` (SHOWUP-193 iOS evidence, 3
        // and 4 Nov 2026). The container has no height to fall short of; clamped, it stops at
        // `numberOfLines` and the last of them takes the ellipsis.
        let storage = NSTextStorage(attributedString: text)
        let manager = NSLayoutManager()
        let container = NSTextContainer(size: CGSize(width: used, height: .greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        container.maximumNumberOfLines = numberOfLines
        container.lineBreakMode = numberOfLines > 0 ? .byTruncatingTail : .byWordWrapping
        storage.addLayoutManager(manager)
        manager.addTextContainer(container)
        let glyphs = manager.glyphRange(for: container)
        let height = manager.usedRect(for: container).height
        let origin = CGPoint(x: x, y: rect.minY + max(0, (rect.height - height) / 2))
        manager.drawBackground(forGlyphRange: glyphs, at: origin)
        manager.drawGlyphs(forGlyphRange: glyphs, at: origin)
    }
}
