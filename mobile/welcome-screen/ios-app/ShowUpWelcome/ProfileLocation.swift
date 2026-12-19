//
//  ProfileLocation.swift
//  ShowUp · Profile 12 — Location permission ask (SHOWUP-165)
//
//  The Swift twin of `ProfileLocationScreen.kt`; its header has the full argument. Three states,
//  one component: A (ask), B (denied), C (the phone's Location Services off). 09's two named
//  exceptions — the ambient backdrop and the full-width sunset CTA — and nothing new.
//
//  THE CTA SITS AT THE SAME Y IN ALL THREE STATES: the footer is pinned at the bottom of the
//  scaffold in every state, and the content above it is top-anchored with one flexible spacer.
//
//  Date 03 addendum 1, A6. To fit four rows at 375 x 667, the radar gives way before the
//  gaps do. Where even the last level cannot fit (e.g. split screen or enlarged type),
//  only the content scrolls. The action stays pinned with its usual safe-area margin.
//

import SwiftUI

/// Every string on the screen, verbatim from the ticket — the iOS column of its platform table.
enum LocationCopy {
    static let aLead = "Find people ", aEm = "nearby", aTail = "."
    static let bLead = "We can't find dates ", bEm = "without", bTail = " location."
    static let cLead = "Your phone has location ", cEm = "switched off", cTail = "."

    static let row1 = "Set a search radius around your location"
    static let row2 = "We pick a fair halfway venue for you both"
    static let row2Sub = "No planning, no home advantage — a busy public spot that's neutral ground for both of you."
    static let row3 = "Walking directions on the day"
    /// Date 03 addendum 1 (A6, frame C): keeps Precise on, so I'm here can prove the person is at the meeting point.
    /// Apostrophes are U+2019 as all product copy.
    static let row4 = "Tap I\u{2019}m here at the meeting point"
    static let row4Sub = "Keep Precise on \u{2014} you\u{2019}ll need it to tap I\u{2019}m here at your date."

    // A curly apostrophe (U+2019), per SHOWUP-188's acceptance criteria: the gate shows this note in
    // state A and asks for curly apostrophes throughout. Shared, so Profile 12 shows it curly too
    // (Esma, 1 Nov 2026); ticket 12's copy block types it straight.
    static let privacy = "Your exact location is never shown on your profile. Other people only see the city "
        + "you\u{2019}re in and an approximate distance from themselves e.g. 1.5km."

    static let allow = "Allow location access"
    static let openSettings = "Open Settings"
    static let notNow = "Not now — ask me when I search"

    static let bBody = "Location access is off for Show Up. Without it we can't show you anyone nearby — "
        + "every date happens in the real world. "
    static let bPathLead = "Turn it on in "
    static let bPath = "Settings › Show Up › Location"
    static let pathTail = ", or finish your profile first and we'll ask again when you start searching."

    static let cBody = "Location Services is off for every app on this phone, not just Show Up. "
    static let cPath = "Settings › Privacy & Security › Location Services"

    /// The Search location gate's strings (SHOWUP-188, `LOCATION_COPY.app`): identical on iOS and
    /// Android, and none of them names a Settings path -- the button routes instead. Apostrophes are
    /// U+2019, as the ticket's acceptance criteria and the reference render them. The privacy note
    /// and the two CTAs are Profile 12's, shared -- the note is curly on both screens, see `privacy`.
    enum App {
        static let aLead = "Allow location to see people ", aEm = "nearby", aTail = "."
        static let aBody = "We use your location to show you people within your distance, pick a fair "
            + "halfway venue and guide you there on the day."
        static let bLead = "Location is off for ", bEm = "Show Up", bTail = "."
        static let bBody = "You turned off location access for Show Up, so we can\u{2019}t show you anyone "
            + "nearby or plan a date. Open Settings and allow location \u{2014} you\u{2019}ll pick up right "
            + "where you left off."
        static let cLead = "Location is off on your ", cEm = "phone", cTail = "."
        static let cBody = "Location is switched off for every app on this phone, not just Show Up. Open "
            + "Settings and turn it on \u{2014} you\u{2019}ll pick up right where you left off."
        /// D's back pill.
        static let back = "Back"
    }

    /// The gate over the Date screen (SHOWUP-195 G, the kit's `LOCATION_COPY.date`, 5 Nov 2026). Headline and body
    /// are functions of the match's name; the CTAs are Profile 12's. Apostrophes are U+2019.
    enum Date {
        static let cardLead = "You and "
        static let cardMid = " are meeting "
        static func startsIn(_ hours: Int, _ minutes: Int) -> String { "Starts in \(hours)h \(minutes)m" }
        static func started(_ minutes: Int) -> String { "Started \(minutes) min ago" }
        static func mayBeWaiting(_ name: String) -> String { "\(name) may be waiting" }

        static let aLead = "Urgent! Allow location to get access to your "
        static let bLead = "Urgent! Turn on location to get access to your "
        static let em = "date information"
        static let tail = "."

        static func aBody(_ name: String) -> String {
            "Your date screen needs your location. It gets you to the meeting place and lets you check in when you "
                + "arrive, so \(name) knows you\u{2019}re there."
        }

        static func bBody(_ name: String) -> String {
            "Location is off for Show Up, so your date screen is locked. Turn it on to see your date, get directions "
                + "and check in when you arrive, so \(name) knows you\u{2019}re there."
        }

        static func cBody(_ name: String) -> String {
            "Location is off for every app on this phone, so your date screen is locked. Turn it on to see your "
                + "date, get directions and check in when you arrive, so \(name) knows you\u{2019}re there."
        }
    }
}

/// Which context the ONE location screen is drawn in (SHOWUP-188 ①, `context: "profile" | "app"`).
/// `.profile` is Profile 12 inside sign-up, unchanged; `.app` is the Search location gate. Android's
/// `LocationScreenContext`.
enum LocationScreenContext {
    case profile
    case app(LocationAppContext)
    /// SHOWUP-195 G: the gate over the Date screen while a date is active.
    case date(LocationDateContext)
}

/// The gate over the Date screen: no header (the Date screen has none), the date card where the radar was, the
/// TabBar in date mode (Search, Likes and Instant locked; Settings open) and no way past but giving location access.
struct LocationDateContext {
    let name: String
    /// `today` or `tomorrow`, the server's.
    let meetDay: String
    let meetAt: Date
    let place: String?
    let photoUrl: URL?
    let now: Date
    let zone: TimeZone
    let onTab: (AppTab) -> Void
}

/// The gate's chrome: the Search top bar (no filter button) and the TabBar, and in D -- pushed over a
/// profile opened from the Likes tab -- the Premium bar with no chip and a back pill.
struct LocationAppContext {
    /// `.search` for A-C, `.likes` for D.
    let tab: AppTab
    /// The open received likes -- the chip's count and the TabBar badge.
    let likes: Int
    let onTab: (AppTab) -> Void
    let onLikes: () -> Void
    /// D only: back to the profile. Nil on the tab, which is a root with no back.
    var onBack: (() -> Void)? = nil
    var backLabel: String = LocationCopy.App.back
}

/// The order of sacrifice, as levels, first that fits wins. Declaration order IS the ladder (`CaseIterable`), and the
/// ask draws exactly `allCases`: the radar shrinks to nothing before the row gap is touched.
enum LocationFit: CaseIterable {
    case full, compactRadar, smallRadar, tinyRadar, noRadar, tightGap, tightestGap

    var radar: CGFloat {
        switch self {
        case .full: return 160
        case .compactRadar: return 120
        case .smallRadar: return 88
        case .tinyRadar: return 56
        case .noRadar, .tightGap, .tightestGap: return 0
        }
    }

    /// 14 at every level until the radar is gone, then 10, then 6 (the floor: what the three-row screen used on the
    /// Fold cover, so 320 x 686 and 360 x 640 never scroll at default type).
    var rowGap: CGFloat {
        switch self {
        case .tightGap: return 10
        case .tightestGap: return 6
        default: return 14
        }
    }

    /// 22 until the last level, which takes 14 with the 6 row gap.
    var noteGap: CGFloat { self == .tightestGap ? 14 : 22 }
}

/// What the fit tests read: the scroll fallback is drawn only when no level fits, which at the default type on the
/// evidence phones it must never be.
enum LocationFitAnchor {
    static let scroll = "location:scroll"
    static let content = "location:content"
    static let radar = "location:radar"
    static let rows = "location:rows"
    static let note = "location:note"
    static let allow = "location:allow"
    static func pip(_ title: String) -> String { "location:pip:\(title)" }
    static func paragraph(_ title: String) -> String { "location:paragraph:\(title)" }
    /// A row's sub-line as laid out: as wide as its widest line, at its pretty width.
    static func sub(_ title: String) -> String { "location:sub:\(title)" }
}

private struct LocationBenefit: Identifiable {
    let icon: BrandIcon
    let title: String
    var sub: String? = nil
    var id: String { title }
}

private let locationBenefits = [
    LocationBenefit(icon: .compass, title: LocationCopy.row1),
    LocationBenefit(icon: .mapPin, title: LocationCopy.row2, sub: LocationCopy.row2Sub),
    LocationBenefit(icon: .navigation, title: LocationCopy.row3),
    LocationBenefit(icon: .shieldCheck, title: LocationCopy.row4, sub: LocationCopy.row4Sub),
]

struct ProfileLocationView: View {
    var state: LocationState = .ask
    var requesting: Bool = false
    var onAllow: () -> Void = {}
    var onOpenSettings: () -> Void = {}
    var onNotNow: () -> Void = {}
    var context: LocationScreenContext = .profile

    var body: some View {
        switch context {
        case .profile: profileBody
        case .app(let app):
            LocationGateLayout(state: state, requesting: requesting, onAllow: onAllow,
                               onOpenSettings: onOpenSettings, app: app)
        case .date(let date):
            DateGateLayout(state: state, requesting: requesting, onAllow: onAllow,
                           onOpenSettings: onOpenSettings, date: date)
        }
    }

    private var profileBody: some View {
        WelcomeScaffold(
            topPadding: 0,
            gutter: 28,
            footer: {
                VStack(spacing: Spacing.lg) {
                    if state == .ask {
                        PrimaryButton(LocationCopy.allow, variant: .sunset,
                                      action: { if !requesting { onAllow() } })
                            .fitAnchor(LocationFitAnchor.allow)
                    } else {
                        PrimaryButton(LocationCopy.openSettings, variant: .sunset, action: onOpenSettings)
                        // The longest label on any button: a third line at the largest type on the
                        // narrowest phone beats a clipped sentence.
                        PrimaryButton(LocationCopy.notNow, variant: .ghost, labelLineLimit: 3,
                                      action: onNotNow)
                    }
                }
                .padding(.bottom, Spacing.sm)
            }
        ) {
            ViewThatFits(in: .vertical) {
                column(.full)
                column(.compactRadar)
                column(.smallRadar)
                column(.tinyRadar)
                column(.noRadar)
                column(.tightGap)
                column(.tightestGap)
                ScrollView(.vertical, showsIndicators: false) { column(.tightestGap) }
                    .fitAnchor(LocationFitAnchor.scroll)
            }
        }
        // No chevron, no swipe-back — as on 09 and 10.
        .navigationBarBackButtonHidden(true)
    }

    /// The content at one sacrifice level, ending in the one flexible spacer (min 12).
    private func column(_ fit: LocationFit) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if state == .ask, fit.radar > 0 {
                // The radar block: `padding: 16px 28px 0`, then the hero's own 8 top margin.
                LocationRadar(height: fit.radar)
                    .padding(.top, Spacing.xxl + Spacing.md)
                    .fitAnchor(LocationFitAnchor.radar)
            }
            WashHeadline(parts: headlineParts, fontSize: 32, lineHeightMultiple: 1.1, trackingEm: -0.015,
                         balance: true, cssLineBox: state == .ask)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, state == .ask ? Spacing.xl : 56)

            if state == .ask {
                // THE GAP IS BETWEEN PARAGRAPHS, NOT BETWEEN PIPS (Philipp, 8 October 2026). The
                // pip no longer sets a row's height (see LocationBenefitRow), so the reference's gap
                // is widened by the overhang a one-line row used to add. The fourth row's sub-line
                // already clears its pip, so the tightest layout needs no extra clearance below it.
                LocationBenefitRows(fit: fit) {
                    ForEach(locationBenefits) { LocationBenefitRow(benefit: $0) }
                }
                .fitAnchor(LocationFitAnchor.rows)
                .padding(.top, Spacing.xs + 22)
                .padding(.bottom, fit == .tightestGap ? 0 : LocationBenefitRow.pipOverhang)
                PrivacyNote().padding(.top, fit.noteGap)
                    .fitAnchor(LocationFitAnchor.note)
            } else {
                recoveryBody
                    .font(F.manrope(15, .medium))
                    .lineSpacing(15 * 0.55)
                    .foregroundColor(.liqNeutral)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, Spacing.xxl)
            }
            Spacer(minLength: 0)
        }
        // Count the minimum gap as part of the scrollable content, even without any flexible space.
        .padding(.bottom, Spacing.xl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .fitAnchor(LocationFitAnchor.content)
    }

    private var headlineParts: [(String, Bool)] {
        switch state {
        case .ask: return [(LocationCopy.aLead, false), (LocationCopy.aEm, true), (LocationCopy.aTail, false)]
        case .denied: return [(LocationCopy.bLead, false), (LocationCopy.bEm, true), (LocationCopy.bTail, false)]
        case .servicesOff:
            return [(LocationCopy.cLead, false), (LocationCopy.cEm, true), (LocationCopy.cTail, false)]
        }
    }

    /// B's and C's body, the Settings path in bold — read inline, not as a link.
    private var recoveryBody: Text {
        let bold = F.manrope(15, .bold)
        if state == .servicesOff {
            return Text(LocationCopy.cBody + LocationCopy.bPathLead)
                + Text(LocationCopy.cPath).font(bold)
                + Text(LocationCopy.pathTail)
        }
        return Text(LocationCopy.bBody + LocationCopy.bPathLead)
            + Text(LocationCopy.bPath).font(bold)
            + Text(LocationCopy.pathTail)
    }
}

/// One benefit row, centre-aligned as the reference sets it. One group for VoiceOver.
/// One benefit row: the title and its sub-line read as one element; the pip is decorative.
///
/// THE PIP IS CENTRED ON THE TITLE, NOT ON THE ROW (Philipp, 8 October 2026). The reference sets
/// `alignItems: center` on the whole row, which on row 2 — the only one with a sub-line — put the
/// map pin halfway down the grey text, a line below the bold title it belongs to. Now the pip sits
/// level with the title on every row, and the sub-line runs beneath the title, aligned to its text.
///
/// And the pip TAKES NO HEIGHT: the title sets the row. A 40-tall pip beside a 21-tall one-line
/// title used to add invisible space above and below that row, so the paragraphs sat unevenly
/// apart. With the text setting the height, the stack's spacing is the gap the eye sees.
private struct LocationBenefitRow: View {
    let benefit: LocationBenefit
    @ScaledMetric(relativeTo: .body) private var typeScale: CGFloat = 1

    static let pip: CGFloat = 40
    static let pipGap: CGFloat = 14
    /// How far a pip reaches past a ONE-line title, above and below: the pip is 40, a title line is
    /// 17 x 1.25. A two-line title is taller than the pip, and then nothing overhangs.
    static let pipOverhang: CGFloat = (pip - 17 * 1.25) / 2

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: Self.pipGap) {
                // A zero-height slot the stack centres on the title; the pip hangs from it at its
                // full size, overflowing the slot rather than setting the row's height.
                Color.clear
                    .frame(width: Self.pip, height: 0)
                    .overlay {
                        ZStack {
                            RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Gradients.lilac())
                            BrandIconView(icon: benefit.icon, size: IconSizes.sm, stroke: 1.8, tint: .liqPurple)
                        }
                        .frame(width: Self.pip, height: Self.pip)
                        .fitAnchor(LocationFitAnchor.pip(benefit.title))
                    }
                    .accessibilityHidden(true)

                // Lora 700 / 17 / 1.25, -0.005em, `text-wrap: balance`.
                WashHeadline(parts: [(benefit.title, false)], fontSize: 17, lineHeightMultiple: 1.25,
                             trackingEm: -0.005, balance: true, cssLineBox: true)
            }
            .alignmentGuide(.locationTitleBottom) { $0.height }
            if let sub = benefit.sub {
                Text(sub)
                    .font(F.manrope(13.5, .regular))
                    // SwiftUI adds spacing to Manrope's own pitch. Adding the entire 35%
                    // again made the two sub-lines taller than the 1.35 line boxes.
                    .lineSpacing(TypeMetrics.lineSpacing(PS.manropeRegular, size: 13.5 * typeScale, multiple: 1.35))
                    // `rgba(0,0,0,0.62)` in the reference, carried as the warm ink at the same
                    // weight — "no pure black" is a brand rule.
                    .foregroundColor(.liqMuted)
                    .cssLineBox(13.5 * 1.35 * typeScale)
                    .fitAnchor(LocationFitAnchor.sub(benefit.title))
                    // `textWrap: 'pretty'`, as the reference sets it: row 2 no longer ends on `you.` at 390. Outside the
                    // line box, so only the breaks move; the face and size are `F.manrope(13.5)`'s at this type size.
                    .prettyWrap(sub, fontName: PS.manropeRegular, size: 13.5 * typeScale)
                    .fixedSize(horizontal: false, vertical: true)
                    // Under the title's text, not under the pip.
                    .padding(.leading, Self.pip + Self.pipGap)
                    .padding(.top, 3)
            }
        }
        .fitAnchor(LocationFitAnchor.paragraph(benefit.title))
        .accessibilityElement(children: .combine)
    }
}

// The title begins at the top of the row. The sub-line must not affect the measured title height.
private extension VerticalAlignment {
    enum TitleBottom: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat { 0 }
    }
    static let locationTitleBottom = VerticalAlignment(TitleBottom.self)
}

/// Keep a single gap between paragraphs. On the smallest screens every title can wrap, leaving
/// enough room for its icon without spending the one-line allowance three times.
private struct LocationBenefitRows: Layout {
    let fit: LocationFit

    private func paragraphGap(_ rows: [ViewDimensions]) -> CGFloat {
        if fit == .tightestGap, rows.allSatisfy({ $0[.locationTitleBottom] >= LocationBenefitRow.pip }) {
            return fit.rowGap
        }
        return fit.rowGap + LocationBenefitRow.pipOverhang
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = ProposedViewSize(width: proposal.width, height: nil)
        let rows = subviews.map { $0.dimensions(in: width) }
        let gaps = CGFloat(max(0, rows.count - 1)) * paragraphGap(rows)
        return CGSize(width: proposal.width ?? rows.map(\.width).max() ?? 0,
                      height: rows.reduce(gaps) { $0 + $1.height })
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let width = ProposedViewSize(width: bounds.width, height: nil)
        let rows = subviews.map { $0.dimensions(in: width) }
        let gap = paragraphGap(rows)
        var y = bounds.minY
        for (view, row) in zip(subviews, rows) {
            view.place(at: CGPoint(x: bounds.minX, y: y), anchor: .topLeading, proposal: width)
            y += row.height + gap
        }
    }
}

/// The privacy note: a lavender-washed card with a 16 lock. Text 12.5 / 1.45 as CSS sets it:
/// `TypeMetrics.lineSpacing` for the pitch (`.lineSpacing` adds to Manrope's own 1.366 em, so the
/// `12.5 * 0.45` this had spaced the lines ~23 apart, not 18.1) and a CSS line box for the ends.
private struct PrivacyNote: View {
    @ScaledMetric(relativeTo: .body) private var typeScale: CGFloat = 1

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.lg) {
            BrandIconView(icon: .lock, size: 16, stroke: 1.8, tint: .liqPurple)
                .padding(.top, 1)
                .accessibilityHidden(true)
            Text(LocationCopy.privacy)
                .font(F.manrope(12.5, .medium))
                .lineSpacing(TypeMetrics.lineSpacing(PS.manropeMedium, size: 12.5 * typeScale, multiple: 1.45))
                .foregroundColor(.liqNeutral)
                .cssLineBox(12.5 * 1.45 * typeScale)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, Spacing.xl)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .circular).fill(Color.liqPrivacyNoteWash))
    }
}

/// The radar: three rings, four nearby dots and the sunset pin, on the reference's 240 x 160 canvas,
/// scaled as a picture when the first sacrifice shrinks it to 120. Static. Decorative.
///
/// THE ONE RADAR (SHOWUP-188 ③): `live` is Profile 12's drawing, unchanged. `live: false` is the
/// location gate's B, C and D -- slate rings at .22 / .14 / .08, no dots, no halo, a grey pin and one
/// slash. A second radar component is a bug.
private struct LocationRadar: View {
    let height: CGFloat
    var live: Bool = true

    var body: some View {
        Canvas { ctx, size in
            let u = size.height / 160
            let origin = CGPoint(x: size.width / 2 - 120 * u, y: 0)
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: origin.x + x * u, y: origin.y + y * u) }
            func circle(_ c: CGPoint, _ r: CGFloat) -> Path {
                Path(ellipseIn: CGRect(x: c.x - r * u, y: c.y - r * u, width: 2 * r * u, height: 2 * r * u))
            }
            let ring = 1.25 * u
            let dash = StrokeStyle(lineWidth: ring, dash: [2 * u, 4 * u])
            let ink = live ? Color.liqPurple : Color.liqRadarSlate
            let alphas: [Double] = live ? [0.45, 0.30, 0.18] : [0.22, 0.14, 0.08]
            ctx.stroke(circle(p(120, 80), 24), with: .color(ink.opacity(alphas[0])), lineWidth: ring)
            ctx.stroke(circle(p(120, 80), 56), with: .color(ink.opacity(alphas[1])), style: dash)
            ctx.stroke(circle(p(120, 80), 96), with: .color(ink.opacity(alphas[2])), style: dash)

            if live {
                for c in [p(148, 62), p(74, 108), p(198, 118)] {
                    ctx.fill(circle(c, 4.5), with: .color(.liqCream))
                    ctx.stroke(circle(c, 4.5), with: .color(.liqPurple), lineWidth: 1.5 * u)
                }
                ctx.fill(circle(p(44, 50), 3.5), with: .color(.liqCream))
                ctx.stroke(circle(p(44, 50), 3.5), with: .color(Color.liqLavender.opacity(0.7)), lineWidth: 1.25 * u)

                ctx.fill(circle(p(120, 80), 18), with: .color(Color.liqOrange.opacity(0.18)))
            }

            // The pin: the 24-grid map-pin at translate(108, 64) scale 1.25, sunset top to bottom.
            var g = ctx
            g.translateBy(x: origin.x + 108 * u, y: origin.y + 64 * u)
            g.scaleBy(x: 1.25 * u, y: 1.25 * u)
            var pin = Path()
            pin.move(to: CGPoint(x: 21, y: 10))
            pin.addCurve(to: CGPoint(x: 12, y: 23), control1: CGPoint(x: 21, y: 17), control2: CGPoint(x: 12, y: 23))
            pin.addCurve(to: CGPoint(x: 3, y: 10), control1: CGPoint(x: 12, y: 23), control2: CGPoint(x: 3, y: 17))
            pin.addArc(center: CGPoint(x: 12, y: 10), radius: 9,
                       startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
            pin.closeSubpath()
            // #FE6839 -> #D05976: the sunset gradient's first two stops, read from the token rather
            // than retyped.
            if live {
                g.fill(pin, with: .linearGradient(
                    Gradient(colors: [Color.liqOrange, Color.suGradSunsetStops[1].color]),
                    startPoint: CGPoint(x: 12, y: 1), endPoint: CGPoint(x: 12, y: 23)))
                g.stroke(pin, with: .color(.white), lineWidth: 1.6)
                g.fill(Path(ellipseIn: CGRect(x: 9, y: 7, width: 6, height: 6)), with: .color(.white))
            } else {
                g.fill(pin, with: .color(Color.liqRadarSlate.opacity(0.55)))
                g.stroke(pin, with: .color(Color.liqRadarSlate.opacity(0.65)), lineWidth: 1.6)
                g.fill(Path(ellipseIn: CGRect(x: 9, y: 7, width: 6, height: 6)), with: .color(.liqRadarSlateDot))
                // The slash: (-24, 18) to (21, -21) from the pin's centre, 1.6, round caps.
                var slash = Path()
                slash.move(to: p(96, 98))
                slash.addLine(to: p(141, 59))
                ctx.stroke(slash, with: .color(Color.liqRadarSlate.opacity(0.55)),
                           style: StrokeStyle(lineWidth: 1.6 * u, lineCap: .round))
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - the app context: the Search location gate (SHOWUP-188)

/// The gate's order of sacrifice, as levels: "spacer -> radar 170 -> 130 (D 140 -> 110) ->
/// privacy-note margin 18 -> 12. Never shrink the headline, never let it scroll."
private enum GateFit: CaseIterable {
    case full, compactRadar, tight
    var radar: CGFloat { self == .full ? 170 : 130 }
    var radarOverProfile: CGFloat { self == .full ? 140 : 110 }
    var noteGap: CGFloat { self == .tight ? 12 : 18 }
}

/// The location screen in its app context: SearchTopBar (no filter) -> [back pill, D] -> the content
/// column (radar, headline, body, [privacy note, A], ONE flexible spacer) -> the CTA -> TabBar.
/// Backdrop 0, content 1, chrome 2. Android's `LocationGateLayout`.
///
/// THE CTA SITS DIRECTLY ABOVE THE TABBAR IN EVERY STATE: a band pinned above it, 22 from it. Past the
/// last sacrifice level the content scrolls under that band rather than push the CTA off screen,
/// Profile 12's recorded precedent.
private struct LocationGateLayout: View {
    let state: LocationState
    let requesting: Bool
    let onAllow: () -> Void
    let onOpenSettings: () -> Void
    let app: LocationAppContext

    /// "A state swap in place (A -> B, C -> B) moves focus to the headline and announces it."
    @AccessibilityFocusState private var headlineFocused: Bool

    private var blocked: Bool { state != .ask }
    private var overProfile: Bool { app.onBack != nil }

    var body: some View {
        VStack(spacing: 0) {
            // No filter button: with location off, the only job is turning it on. D is the bar of the
            // profile it was opened from -- Premium, no chip.
            SearchTopBar(likes: app.likes, onLikes: app.onLikes, onFilters: {},
                         premium: overProfile, filter: false, chip: !overProfile)
                .fitAnchor(FitAnchorID.searchTopBar)
            if let back = app.onBack {
                BackPill(label: app.backLabel, onBack: back, rowBackground: .clear)
            }
            ViewThatFits(in: .vertical) {
                column(.full)
                column(.compactRadar)
                column(.tight)
                ScrollView(.vertical, showsIndicators: false) { column(.tight) }
            }
            .frame(maxHeight: .infinity, alignment: .top)

            PrimaryButton(label: blocked ? LocationCopy.openSettings : LocationCopy.allow, variant: .sunset,
                          // Beside its icon, `Allow location access` takes a third line on the Fold
                          // cover at the largest type; two would cut it mid-word.
                          labelLineLimit: 3,
                          // Never disabled: while our dialog is up it simply stops answering.
                          action: { if blocked { onOpenSettings() } else if !requesting { onAllow() } },
                          leading: {
                              BrandIconView(icon: blocked ? .settings : .mapPin, size: 18, stroke: 2.2, tint: .white)
                                  .accessibilityHidden(true)
                          },
                          trailing: { EmptyView() })
                // The button's own frame, not its padding: the fit test measures the 22 below it.
                .fitAnchor(FitAnchorID.gateCta)
                .padding(.horizontal, 24)
                .padding(.bottom, 22)

            TabBar(active: app.tab, onTab: app.onTab, likes: app.likes)
                .fitAnchor(FitAnchorID.tabBar)
        }
        .background(alignment: .top) {
            // Profile 12's three layers; dialled back on B, C and D (orbs .16 / .14, wash .28).
            WelcomeBackdrop(placement: .startup,
                            orangeAlpha: blocked ? 0.16 : 0.32,
                            violetAlpha: blocked ? 0.14 : 0.28,
                            washAlpha: blocked ? 0.28 : 0.55)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .background(Color.liqCream.ignoresSafeArea())
        .navigationBarBackButtonHidden(true)
        .onChange(of: state) { _, _ in headlineFocused = true }
    }

    private var headlineParts: [(String, Bool)] {
        switch state {
        case .ask: return [(LocationCopy.App.aLead, false), (LocationCopy.App.aEm, true), (LocationCopy.App.aTail, false)]
        case .denied: return [(LocationCopy.App.bLead, false), (LocationCopy.App.bEm, true), (LocationCopy.App.bTail, false)]
        case .servicesOff:
            return [(LocationCopy.App.cLead, false), (LocationCopy.App.cEm, true), (LocationCopy.App.cTail, false)]
        }
    }

    private var bodyText: String {
        switch state {
        case .ask: return LocationCopy.App.aBody
        case .denied: return LocationCopy.App.bBody
        case .servicesOff: return LocationCopy.App.cBody
        }
    }

    /// The content at one sacrifice level, ending in the one flexible spacer (min 16).
    private func column(_ fit: GateFit) -> some View {
        VStack(spacing: 0) {
            LocationRadar(height: overProfile ? fit.radarOverProfile : fit.radar, live: state == .ask)
            // Lora 700 / 30 / 1.12 / -0.015em, centred, balanced -- the Search group's size, not
            // Profile 12's 32. The screen's heading.
            WashHeadline(parts: headlineParts, fontSize: 30, lineHeightMultiple: 1.12, trackingEm: -0.015,
                         balance: true, centered: true, cssLineBox: true, heading: true)
                .accessibilityFocused($headlineFocused)
                .padding(.top, 10)
                .fitAnchor(FitAnchorID.gateHeadline)
            // Manrope 500 / 14.5 / 1.5, centred, at most 330 wide.
            PrettyText(bodyText,
                       font: TypeMetrics.uiFont(PS.manropeMedium, 14.5, fallback: .systemFont(ofSize: 14.5, weight: .medium)),
                       lineHeight: 14.5 * 1.5, color: .liqNeutral, centered: true)
                .frame(maxWidth: 330)
                .padding(.top, 12)
            // A only: the pitch's privacy note, Profile 12's own. Not on B, C, D.
            if state == .ask {
                PrivacyNote().padding(.top, fit.noteGap)
            }
            Spacer(minLength: 16)
        }
        .padding(.horizontal, 24)
        .padding(.top, 4)
        .frame(maxWidth: .infinity)
    }
}

/// The date context (SHOWUP-195 G): padding 20 24 0, the date card, the headline (Lora 700 30 / 1.12, -0.015em, 26
/// below, balanced, left), the body (Manrope 500 14.5 / 1.5, 12 below), the privacy note 18 below on A only, ONE
/// flexible spacer floored at 16, the sunset CTA 22 above the TabBar. Backdrop live on A only. Past the spacer's
/// floor the content scrolls under the pinned CTA (Profile 12's precedent) rather than push it off. Android's
/// `DateGateLayout`.
private struct DateGateLayout: View {
    let state: LocationState
    let requesting: Bool
    let onAllow: () -> Void
    let onOpenSettings: () -> Void
    let date: LocationDateContext

    private var blocked: Bool { state != .ask }

    var body: some View {
        VStack(spacing: 0) {
            ViewThatFits(in: .vertical) {
                column
                ScrollView(.vertical, showsIndicators: false) { column }
            }
            .frame(maxHeight: .infinity, alignment: .top)

            PrimaryButton(label: blocked ? LocationCopy.openSettings : LocationCopy.allow, variant: .sunset,
                          labelLineLimit: 3,
                          // Never disabled: while our dialog is up it simply stops answering.
                          action: { if blocked { onOpenSettings() } else if !requesting { onAllow() } },
                          leading: {
                              BrandIconView(icon: blocked ? .settings : .mapPin, size: 18, stroke: 2.2, tint: .white)
                                  .accessibilityHidden(true)
                          },
                          trailing: { EmptyView() })
                .fitAnchor(FitAnchorID.gateCta)
                .padding(.horizontal, 24)
                .padding(.bottom, 22)

            // Cream under the glass, as the Date screen's own TabBar: no backdrop blur here.
            TabBar(active: nil, onTab: date.onTab, likes: 0, disabled: dateLockedTabs, disabledHint: DateCopy.tabHint)
                .background(Color.liqCream.ignoresSafeArea(edges: .bottom))
                .fitAnchor(FitAnchorID.tabBar)
        }
        .background(alignment: .top) {
            WelcomeBackdrop(placement: .startup,
                            orangeAlpha: blocked ? 0.16 : 0.32,
                            violetAlpha: blocked ? 0.14 : 0.28,
                            washAlpha: blocked ? 0.28 : 0.55)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .background(Color.liqCream.ignoresSafeArea())
        .navigationBarBackButtonHidden(true)
    }

    private var headlineParts: [(String, Bool)] {
        [(state == .ask ? LocationCopy.Date.aLead : LocationCopy.Date.bLead, false),
         (LocationCopy.Date.em, true), (LocationCopy.Date.tail, false)]
    }

    /// The headline's words as the line breaker sees them: split at ordinary spaces, the emphasis run's included (the
    /// kit sets no nowrap on this `<em>`), so the tail's `.` stays with `information.` and the widest word is that.
    static func headlineWords(_ parts: [(String, Bool)]) -> [String] {
        parts.map(\.0).joined().split(separator: " ").map(String.init)
    }

    private var bodyText: String {
        switch state {
        case .ask: return LocationCopy.Date.aBody(date.name)
        case .denied: return LocationCopy.Date.bBody(date.name)
        case .servicesOff: return LocationCopy.Date.cBody(date.name)
        }
    }

    private var column: some View {
        VStack(alignment: .leading, spacing: 0) {
            DateGateCard(name: date.name, meetDay: date.meetDay, meetAt: date.meetAt, place: date.place,
                         photoUrl: date.photoUrl, now: date.now, zone: date.zone)
            // No word broken between two letters at the largest type on the narrowest phone: where the widest word
            // -- `information.`, the emphasis run's own words wrap (`emphasisBreaks`) -- is wider than the box, the
            // headline is drawn at the largest smaller size where it fits (`FitWords`, never under the default size).
            // This headline only (Android's `fitWords`).
            FitWords(text: headlineParts.map(\.0).joined(), words: Self.headlineWords(headlineParts),
                     anchor: FitAnchorID.dateGateHeadlineWord,
                     font: { s in F.lora(30 * s, bold: true) }) { s in
                WashHeadline(parts: headlineParts, fontSize: 30 * s, lineHeightMultiple: 1.12, trackingEm: -0.015,
                             balance: true, cssLineBox: true, heading: true, emphasisBreaks: true)
            }
            .fitAnchor(FitAnchorID.gateHeadline)
            .padding(.top, 26)
            PrettyText(bodyText,
                       font: TypeMetrics.uiFont(PS.manropeMedium, 14.5, fallback: .systemFont(ofSize: 14.5, weight: .medium)),
                       lineHeight: 14.5 * 1.5, color: .liqNeutral)
                .padding(.top, 12)
            if state == .ask { PrivacyNote().padding(.top, 18) }
            Spacer(minLength: 16)
        }
        .padding(.horizontal, 24)
        .padding(.top, 20)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The Search location gate (SHOWUP-188) -- `ScreenLocationGate`, a thin wrapper around the one
/// location screen in its app context. `onBack` is D's; nil on the Search tab, where it is a root.
struct LocationGateView: View {
    let state: LocationState
    let tab: AppTab
    let likes: Int
    let onTab: (AppTab) -> Void
    let onLikes: () -> Void
    var onAllow: () -> Void = {}
    var onOpenSettings: () -> Void = {}
    var requesting = false
    var onBack: (() -> Void)? = nil

    var body: some View {
        ProfileLocationView(state: state, requesting: requesting, onAllow: onAllow, onOpenSettings: onOpenSettings,
                            context: .app(LocationAppContext(tab: tab, likes: likes, onTab: onTab, onLikes: onLikes,
                                                             onBack: onBack)))
    }
}

#Preview("Gate · A") { LocationGateView(state: .ask, tab: .search, likes: 2, onTab: { _ in }, onLikes: {}) }
#Preview("Gate · B") { LocationGateView(state: .denied, tab: .search, likes: 2, onTab: { _ in }, onLikes: {}) }
#Preview("Gate · C") { LocationGateView(state: .servicesOff, tab: .search, likes: 2, onTab: { _ in }, onLikes: {}) }
#Preview("Gate · D") {
    LocationGateView(state: .denied, tab: .likes, likes: 2, onTab: { _ in }, onLikes: {}, onBack: {})
}
#Preview("Location · A") { ProfileLocationView(state: .ask) }
#Preview("Location · B") { ProfileLocationView(state: .denied) }
#Preview("Location · C") { ProfileLocationView(state: .servicesOff) }
