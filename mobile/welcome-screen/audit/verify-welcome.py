# -*- coding: utf-8 -*-
"""Spec conformance check for the welcome & sign-up flow (SHOWUP-140 / 142 / 143).

Reads values back out of the Kotlin and Swift sources and checks them against the handoff:

    python audit/verify-welcome.py

Order of authority, from welcome/README.md:
  1. welcome/screen-*-reference.jsx  - wins on numbers
  2. the tickets                     - win on behaviour, scope, copy
  3. the spec-sheet PNGs             - win on nothing

SHOWUP-143 has no reference file, so it is checked against its ticket's acceptance criteria.
"""
import io
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import tokens

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KT = os.path.join(ROOT, "android-preview-project/app/src/main/java/com/showup")
SW = os.path.join(ROOT, "ios-app/ShowUpWelcome")

fails = []
checks = 0
CURLY = chr(0x2019)


def read(*parts):
    """The file, with design-token references expanded to the literals they hold.

    The assertions below look for the NUMBERS a spec sheet specifies. Since the tokens landed those
    numbers are written as `Spacing.screenGutter` and friends, so they are resolved here rather than
    in each check -- which keeps every assertion checking a value instead of a name. See
    audit/tokens.py for why that distinction matters.
    """
    path = os.path.join(*parts)
    return tokens.expand(io.open(path, encoding="utf-8").read(), swift=path.endswith(".swift"))


def check(name, ok):
    global checks
    checks += 1
    if not ok:
        fails.append(name)


def code_only(src):
    """Source with comments stripped.

    Needed for the "must NOT appear" checks. Both platforms carry a comment saying why there is no
    Terms line on this screen, and that comment necessarily contains the word "Terms" -- searching
    raw text flags the explanation as the defect it documents. Same trap as verify-spec.py.
    """
    NL = chr(10)
    keep = []
    for line in src.split(NL):
        t = line.lstrip()
        if t.startswith("//") or t.startswith("*") or t.startswith("/*"):
            continue
        keep.append(line)
    return NL.join(keep)


shell_kt = read(KT, "welcome/WelcomeShell.kt")
# The primary button moved out of the shell into the design system on 7 September 2026.
# These read the primitive; the assertions are unchanged.
btn_kt = read(KT, "designsystem/PrimaryButton.kt")
btn_sw = read(SW, "PrimaryButton.swift")
# ShowUpEasing moved here with the button: designsystem cannot depend on a screen.
motion_kt = read(KT, "designsystem/Motion.kt")
shell_sw = read(SW, "WelcomeShell.swift")
start_kt = read(KT, "welcome/StartupScreen.kt")
start_sw = read(SW, "StartupView.swift")
back_kt = read(KT, "welcome/WelcomeBackScreen.kt")
back_sw = read(SW, "WelcomeBackView.swift")
ver_kt = read(KT, "welcome/PhoneVerificationScreen.kt")
slots_kt = read(KT, "designsystem/CodeSlotRow.kt")
ver_sw = read(SW, "PhoneVerificationView.swift")
# The number field moved out of the screen into the design system on 8 September 2026.
input_kt = read(KT, "designsystem/InputField.kt")
input_sw = read(SW, "InputField.swift")
# iOS keeps its phone field's keyboard and content-type configuration in the representable, not the
# screen, so the autofill parity check below has to read it there.
phone_sw = read(SW, "PhoneNumberField.swift")
# The eyebrow pill moved out of the three screens into the design system on 8 September 2026.
badge_kt = read(KT, "designsystem/StatusBadge.kt")
badge_sw = read(SW, "StatusBadge.swift")
tap_kt = read(KT, "designsystem/TapTarget.kt")
tap_sw = read(SW, "TapTarget.swift")
tok_kt = read(KT, "designsystem/DesignSystem.kt")
tok_sw = read(SW, "DesignSystem.swift")

# The method list moved out of the two screens and into a component shared with Connect
# (SHOWUP-145: "the same component and the same ordered data source as welcome 04"). The 142 checks
# below therefore look at the screen AND the shared list, because that is now where the buttons,
# the canonical order and the labels live.
list_kt = read(KT, "welcome/AuthMethodList.kt")
list_sw = read(SW, "AuthMethodList.swift")
back_kt_all = back_kt + list_kt
back_sw_all = back_sw + list_sw

# ── tokens added for this flow ──────────────────────────────────────────────
for name, kt, sw in [
    ("elevated #FFFFFF", "0xFFFFFFFF", "0xFFFFFF"),
    ("danger #FB323B", "0xFFFB323B", "0xFB323B"),
    ("danger-fg #B71F26", "0xFFB71F26", "0xB71F26"),
    ("mismatch digit #7A1F26", "0xFF7A1F26", "0x7A1F26"),
]:
    check("token " + name + " (kotlin)", kt in tok_kt)
    check("token " + name + " (swift)", sw in tok_sw)
check("fg-muted .62 (kotlin)", "0x9E1D1129" in tok_kt)
check("fg-muted .62 (swift)", "opacity(0.62)" in tok_sw)
check("border .12 (kotlin)", "val Border" in tok_kt)
check("border .12 (swift)", "liqBorder" in tok_sw)

# ── the underline wash, from tokens/colors_and_type.css ─────────────────────
# radial ellipse at 50% 100%, orange .55 -> transparent at 70%, height .32em, bottom -.08em
check("wash 0.55 alpha (kotlin)", "alpha = 0.55f" in shell_kt)
check("wash 0.55 alpha (swift)", "withAlphaComponent(0.55)" in shell_sw)
check("wash height 0.32em (kotlin)", "0.32f" in shell_kt)
check("wash height 0.32em (swift)", "0.32" in shell_sw)
check("wash offset 0.08em (kotlin)", "0.08f" in shell_kt)
check("wash offset 0.08em (swift)", "0.08" in shell_sw)
# Two DELIBERATE deviations from the CSS here, both made on 2026-09-01 after measuring the
# design's own render of that CSS against ours. Recorded rather than hidden, because a deviation
# nobody wrote down is indistinguishable from a mistake.
#
# 1. The wash is CLIPPED to its band. The CSS gets this free -- ::after is an element and its
#    background cannot escape its box -- and we were not doing it. The gradient is an ellipse
#    centred on the bottom edge, so half of it hung below the band and bled into the next line.
#    This is not a deviation at all; it is the CSS behaviour we had been missing.
#
# 2. The gradient runs to transparent at 1.0, where the CSS says 0.7. This one IS a deviation.
#    Measured from the design's own screenshot, its wash covers about 78% of the emphasised
#    phrase; ours covered about 56%, because alpha falls off continuously and the eye loses it
#    well before the stop. Raising the stop puts the perceived width where the reference has it.
#    If it ever looks too wide, this single number is what to change back.
check("wash is clipped to its band (kotlin)", "clipRect(" in shell_kt)
check("wash is clipped to its band (swift)", "ctx.clip(to:" in shell_sw)
check("wash reaches the ends of the phrase (kotlin)", "1.0f to Color.Transparent" in shell_kt)
check("wash reaches the ends of the phrase (swift)", "locations: [0.0, 1.0]" in shell_sw)
# sized from the laid-out run, never a fixed width
check("wash tracks the run (kotlin)", "getPathForRange" in shell_kt)
check("wash tracks the run (swift)", "enumerateEnclosingRects" in shell_kt or
      "enumerateEnclosingRects" in shell_sw)

# ── button — components/shared.jsx size lg ──────────────────────────────────
check("button height 56 (kotlin)", "height: Dp = 56.dp" in btn_kt)
check("button height 56 (swift)", "var height: CGFloat = 56" in btn_sw)
# 28 by default; a pair of buttons side by side passes its own 10 (ButtonPair, SHOWUP-184). A button with a hairline
# border adds the border's width to the padding so the hairline never eats into the 28 (SHOWUP-212's Change meet time
# pill); a button with no border is padded exactly `horizontalPadding`.
check("button pad 28 (kotlin)", "horizontalPadding: Dp = 28.dp" in btn_kt
      and "padding(horizontal = horizontalPadding + (border?.width ?: 0.dp))" in btn_kt)
check("button pad 28 (swift)", "var horizontalPadding: CGFloat = 28" in btn_sw
      and ".padding(.horizontal, horizontalPadding + (border?.width ?? 0))" in btn_sw)
check("button label 16 bold (kotlin)",
      "labelSize: TextUnit = 16.sp" in btn_kt
      and "else labelSize" in btn_kt
      and "else FontWeight.Bold" in btn_kt)
check("button label 16 bold (swift)",
      "var labelSize: CGFloat = 16" in btn_sw and "F.manrope(labelSize, .bold)" in btn_sw)
check("button gap 8 (kotlin)", "spacedBy(8.dp" in btn_kt)
check("button gap 8 (swift)", "HStack(spacing: 8)" in btn_sw)
# CLAUDE.md: press scales to 0.98, 180ms, cubic-bezier(.22,1,.36,1)
check("press 0.98 (kotlin)", "0.98f" in btn_kt)
check("press 0.98 (swift)", "0.98" in btn_sw)
check("press 180ms (kotlin)", "180" in shell_kt)
check("press 180ms (swift)", "0.18" in shell_sw)
check("brand easing (kotlin)", "CubicBezierEasing(0.22f, 1f, 0.36f, 1f)" in motion_kt)
check("brand easing (swift)", "timingCurve(0.22, 1, 0.36, 1" in btn_sw)
# sunset midpoint at 38%
#
# BOTH PLATFORMS NOW HOLD IT IN THEIR TOKEN FILE. Kotlin always did (`SunsetStops`); Swift had it
# inline in `PrimaryButton` until 17 September 2026, when the media step's voice-review play pip
# became its second user and it moved to `DesignSystem.swift` beside the lilac ramp. That is the
# rule about one definition per value -- the Android `SunsetButton` once carried a TWO-stop copy of
# this ramp for three weeks while the button beside it had three, which is exactly what an inline
# second copy produces.
check("sunset 38% (kotlin)", "0.38f to Color(0xFFD05976)" in tok_kt)
check("sunset 38% (swift)", "location: 0.38" in tok_sw)
check("sunset ramp has one definition (swift)", "location: 0.38" not in btn_sw)

# ── wordmark ────────────────────────────────────────────────────────────────
check("wordmark gradient not flat (kotlin)", "WordmarkStops" in shell_kt)
check("wordmark gradient not flat (swift)", "0xD05976" in shell_sw)
# 0.04em, measured against the spec sheet -- see the reasoning at both Wordmark sites. Matched on
# the full expression rather than the bare number: "0.18f" also appears in the backdrop's orb
# placement, so the old check passed whatever the wordmark did.
# The launch screens' default; the two tab screens pass the kit's 0.18em, as their October sheets
# render it (Check-In 01's gate and Search 01 share that top bar).
check("wordmark gap 0.04em by default (kotlin)", "gapEm: Float = 0.04f" in shell_kt and "size.toPx() * gapEm" in shell_kt)
check("tab screens' wordmark gap 0.18em (kotlin)", "const val WORDMARK_TAB_GAP = 0.18f" in shell_kt)
check("wordmark gap 0.04em by default (swift)", "var gapEm: CGFloat = 0.04" in shell_sw and "spacing: size * gapEm" in shell_sw)
check("tab screens' wordmark gap 0.18em (swift)", "let wordmarkTabGap: CGFloat = 0.18" in shell_sw)
check("wordmark 26 (kotlin)", "26.sp" in shell_kt)
check("wordmark 26 (swift)", "size: CGFloat = 26" in shell_sw)

# ── the back control on 143 ─────────────────────────────────────────────────
#
# The handoff's AppHeader with leading="back" draws chevron-left at 24, stroke 2
# (components/shared.jsx:350, used by welcome/screen-phone-reference.jsx on both screens).
#
# Both platforms shipped arrow-left at 22 instead: a different icon from the SAME set, so it
# compiled, rendered and looked deliberate -- just heavier than the design, and wrong. Nothing
# would ever have caught that except someone holding the two pictures side by side, which is
# exactly why it is pinned here now.
check("back is a chevron, not an arrow (kotlin)", "BrandIcon.ChevronLeft" in ver_kt)
check("back is a chevron, not an arrow (swift)", "icon: .chevronLeft" in ver_sw)
check("the arrow is not used for back (kotlin)", "BrandIcon.ArrowLeft" not in ver_kt)
check("the arrow is not used for back (swift)", ".arrowLeft" not in ver_sw)
check("back chevron is 24 (kotlin)", "BrandIcon.ChevronLeft, 24.dp" in ver_kt)
check("back chevron is 24 (swift)", "icon: .chevronLeft, size: 24" in ver_sw)
# GRID UNITS ON BOTH PLATFORMS, not Dp. Swift always passed a bare number; Kotlin typed the
# parameter as `Dp` and converted it with `toPx()` OUTSIDE the canvas transform that scales the
# 24-grid, so every stroke was multiplied by the scale twice and came out `density` times too
# heavy -- 2.6x on a 2.625x phone. `IconStrokeTest` measures the ink; this keeps the call sites
# speaking the same units the design authors its SVGs in.
check("back chevron stroke 2 (kotlin)", "strokeWidth = 2f" in ver_kt)
check("back chevron stroke 2 (swift)", "stroke: 2" in ver_sw)
# The chevron's hit area comes from the shared floor now, not a hardcoded 44 in this screen.
# 44 and not the tutorial's 48: that disagreement is recorded in TapTarget.kt and in
# docs/design-system.md rather than resolved by quietly resizing a control.
check("back chevron uses the shared tap floor (kotlin)", "minTapTarget()" in code_only(ver_kt))
check("back chevron uses the shared tap floor (swift)", "minTapTarget()" in code_only(ver_sw))
check("back chevron has no hardcoded floor (kotlin)", "size(44.dp)" not in code_only(ver_kt))
check("back chevron has no hardcoded floor (swift)",
      "width: 44, height: 44" not in code_only(ver_sw))
# The chevron is a Canvas, so there is no text in this control for a screen reader to fall back
# on: unlabelled, TalkBack announced "button" and nothing else while VoiceOver said "Back". A
# parity gap that no layout test could see, because it renders identically either way.
check("back control is labelled (kotlin)", 'contentDescription = "Back"' in code_only(ver_kt))
check("back control is labelled (swift)", 'accessibilityLabel("Back")' in code_only(ver_sw))

# The SHAPE, not just the name. Naming the right enum case proves nothing if that case draws the
# wrong path -- and the two icons live three lines apart, which is exactly where a mis-paste lands.
# These are the handoff's own coordinates: polyline points="15 18 9 12 15 6" on the 24 grid.
check("the chevron draws the handoff's path (kotlin)",
      "path(listOf(15f to 18f, 9f to 12f, 15f to 6f))" in shell_kt)
check("the chevron draws the handoff's path (swift)",
      "x: 15, y: 18" in shell_sw and "x: 9, y: 12" in shell_sw and "x: 15, y: 6" in shell_sw)
# The arrow keeps its shaft, so the two stay genuinely different icons rather than converging.
check("the arrow still has its shaft (kotlin)",
      "Offset(19f, 12f), Offset(5f, 12f)" in shell_kt)

# ── the eyebrow tone on 143 ─────────────────────────────────────────────────
#
# The handoff's Eyebrow has three tones and the tone is chosen PER SCREEN:
# screen-phone-reference.jsx uses <Eyebrow color="orange"> on both phone screens (lines 182, 440),
# while the tutorial cards use lavender. Both platforms took lavender here, which is the component
# default -- so the pill and its text came out purple on a screen the design paints orange.
# The tone is a StatusBadge variant now, so "this screen's eyebrow is orange" is TWO facts and
# both are asserted: the orange tone is the token, and this screen asks for the orange tone.
#
# code_only on the primitive because it documents the very values it draws, and code_only on the
# screens because each names the other platform's spelling in a comment.
check("eyebrow orange tone is the token (kotlin)", "EyebrowOrangeBg" in code_only(badge_kt))
check("eyebrow orange tone is the token (swift)", "liqEyebrowOrangeBg" in code_only(badge_sw))
check("eyebrow orange label is Orange (kotlin)", "labelColor = Orange" in code_only(badge_kt))
check("eyebrow orange label is Orange (swift)", "return .liqOrange" in code_only(badge_sw))
check("143 eyebrow takes the orange tone (kotlin)",
      'StatusBadge("Phone verification"' in code_only(ver_kt)
      and "BadgeTone.Lavender" not in code_only(ver_kt))
check("143 eyebrow takes the orange tone (swift)",
      'StatusBadge(label: "Phone verification")' in code_only(ver_sw)
      and "tone: .lavender" not in code_only(ver_sw))
check("the lavender tone is not used here (kotlin)", "EyebrowBg" not in ver_kt)
check("the lavender tone is not used here (swift)", "liqEyebrowBg)" not in ver_sw)
# rgba(254,104,57,.12) and rgba(167,139,250,.16) -- two tokens, so neither screen can drift.
check("orange tone is 12 percent (kotlin)", "EyebrowOrangeBg = Color(0x1FFE6839)" in tok_kt)
check("orange tone is 12 percent (swift)",
      "Color(hex: 0xFE6839).opacity(0.12)" in tok_sw)
check("lavender tone survives for the tutorial (kotlin)", "EyebrowBg = Color(0x29A78BFA)" in tok_kt)

# ── backdrop shared between 140 and 142 ─────────────────────────────────────
check("one backdrop component (kotlin)", "WelcomeBackdrop" in shell_kt)
check("one backdrop component (swift)", "struct WelcomeBackdrop" in shell_sw)
check("startup uses the shared scaffold (kotlin)", "WelcomeScaffold" in start_kt)
check("startup uses the shared scaffold (swift)", "WelcomeScaffold" in start_sw)
check("welcome back uses the shared scaffold (kotlin)", "WelcomeScaffold" in back_kt)
check("welcome back uses the shared scaffold (swift)", "WelcomeScaffold" in back_sw)
# neither screen may hand-roll its own orbs
check("startup has no private backdrop (kotlin)", "radial-gradient" not in code_only(start_kt))
check("welcome back has no private backdrop (kotlin)", "radial-gradient" not in code_only(back_kt))
# phone verification: no peach wash, calmer
check("verification drops the peach wash (kotlin)", "peachWash = false" in ver_kt)
check("verification drops the peach wash (swift)", "peachWash: false" in ver_sw)

# ── SHOWUP-140 · Startup ────────────────────────────────────────────────────
check("140 headline line 1 at 32 (kotlin)", "fontSize = 32.sp" in start_kt)
check("140 headline line 1 at 32 (swift)", "size: 32" in start_sw)
check("140 headline line 2 at 44 (kotlin)", "fontSize = 44.sp" in start_kt)
check("140 headline line 2 at 44 (swift)", "fontSize: 44" in start_sw)
check("140 sub copy 19 semibold (kotlin)", "fontSize = 19.sp" in start_kt)
check("140 sub copy 19 semibold (swift)", "manrope(19, .semibold)" in start_sw)
check("140 sub copy max 320 (kotlin)", "widthIn(max = 320.dp)" in start_kt)
check("140 sub copy max 320 (swift)", "maxWidth: 320" in start_sw)
check("140 gap 132 (kotlin)", "132.dp" in start_kt)
check("140 gap 132 (swift)", "132" in start_sw)
check("140 two flex spacers (kotlin)", start_kt.count("Modifier.weight(1f)") >= 2)
check("140 two flex spacers (swift)", start_sw.count("Spacer(minLength: 0)") >= 2)
check("140 login hit area 44 (kotlin)", "heightIn(min = 44.dp)" in start_kt)
check("140 login hit area 44 (swift)", "minHeight: 44" in start_sw)
check("140 social proof is toggleable (kotlin)", "showSocialProof" in start_kt)
check("140 social proof is toggleable (swift)", "showSocialProof" in start_sw)

# ── SHOWUP-142 · Welcome back ───────────────────────────────────────────────
check("142 gap 120 (kotlin)", "120.dp" in back_kt)
check("142 gap 120 (swift)", "120" in back_sw)
check("142 sub 17 medium (kotlin)", "fontSize = 17.sp" in back_kt)
check("142 sub 17 medium (swift)", "manrope(17, .medium)" in back_sw)
check("142 sub max 280 (kotlin)", "widthIn(max = 280.dp)" in back_kt)
check("142 sub max 280 (swift)", "maxWidth: 280" in back_sw)
check("142 canonical order (kotlin)",
      "AuthMethod.Phone, AuthMethod.Apple, AuthMethod.Google, AuthMethod.Facebook" in back_kt_all)
check("142 canonical order (swift)", "[.phone, .apple, .google, .facebook]" in back_sw_all)
check("142 unknown falls back to phone (kotlin)", "?: AuthMethod.Phone" in back_kt)
check("142 unknown falls back to phone (swift)",
      "known ? lastUsed : (methods.first ?? .phone)" in back_sw)
check("142 unknown hides the hint (kotlin)", "if (known)" in back_kt)
check("142 unknown hides the hint (swift)", "if known" in back_sw)
check("142 hint 12 semibold (kotlin)", "fontSize = 12.sp" in back_kt)
check("142 hint 12 semibold (swift)", "manrope(12, .semibold)" in back_sw)
check("142 no Terms line", "Terms" not in code_only(back_kt) and "Terms" not in code_only(back_sw))

# ── SHOWUP-143 · Phone verification ─────────────────────────────────────────
check("143 headline 38 (kotlin)", "fontSize = 38.sp" in ver_kt)
check("143 headline 38 (swift)", "fontSize: 38" in ver_sw)
check("143 sub 15 medium (kotlin)", "fontSize = 15.sp" in ver_kt)
check("143 sub 15 medium (swift)", "manrope(15, .medium)" in ver_sw)
check("143 field height 56 (kotlin)", "height: Dp = 56.dp" in code_only(input_kt))
check("143 field height 56 (swift)", "height: CGFloat = 56" in code_only(input_sw))
# The value is nothing without the guarantee that the FIELD fills it -- the 23dp defect had a
# 56dp box too. TapTargetTest/TapTargetTests measure it; these assert the mechanism is present.
check("143 field fills its box (kotlin)", "fillMaxHeight()" in code_only(input_kt))
check("143 field fills its box (swift)",
      "frame(maxHeight: .infinity)" in code_only(input_sw))
# The slot geometry moved into designsystem/CodeSlotRow.kt when the row became shared with the
# email code screen (SHOWUP-153). The checks follow the component rather than being deleted --
# what they guard is unchanged, and the phone screen still passes its own sizes in.
# read() expands token references, so Radius.control arrives here as 14.dp -- which is the point
# of the expansion: this asserts the VALUE, so redefining the token to 20 fails the check.
check("143 field radius 14 (kotlin)", "RoundedCornerShape(14.dp)" in slots_kt)
check("143 field radius 14 (swift)", "cornerRadius: 14" in ver_sw)
check("143 field border 1.5 (kotlin)", "1.5.dp, outline, shape" in code_only(input_kt))
check("143 field border 1.5 (swift)", "lineWidth: 1.5" in code_only(input_sw))
check("143 slot border 1.5 (kotlin)", "1.5.dp" in slots_kt)
check("143 slot border 1.5 (swift)", "lineWidth: 1.5" in code_only(ver_sw))
# BOTH fields declare what they hold, on BOTH platforms. iOS had done this since the screens were
# written and Android had done it on neither, which is a difference no screenshot shows and no
# layout test measures -- so it survived every check there was until 8 September 2026.
#
# code_only throughout: each platform's source names the OTHER platform's spelling in a comment, so
# raw text would let the note about the hint stand in for the hint.
check("143 phone field autofill (kotlin)",
      "contentType = FieldContent.PhoneNumber" in code_only(ver_kt))
check("143 phone field autofill (swift)",
      "textContentType = .telephoneNumber" in code_only(phone_sw))
check("143 code field autofill (kotlin)", "FieldContent.SmsCode" in code_only(ver_kt))
check("143 code field autofill (swift)", "textContentType(.oneTimeCode)" in code_only(ver_sw))
# A/B reserves THREE lines of card, pinned, not a minimum. Updated 10 September 2026 when the
# product side ruled that every error in the app is the red card, never bare red text -- this row
# was the last place the bare style survived.
#
# The number moved 40 -> 80 because the card is not just a colour: 1 of border and 10 of padding
# top and bottom, and 14 of padding plus an 18 glyph and a 10 gap taking WIDTH out of the text
# column. The narrower column is what forced three lines, since every message names a country and
# an example number. Two was tried and ScreenFitTest clipped three of them on the 320-wide Fold
# cover screen; three passes at all seventeen sizes with the CTA neither moved nor off-screen.
#
# Both platforms now hold the same 80 and the same three-line ceiling, and neither can grow --
# a region that fits its content is a region that moves the CTA, which SHOWUP-143 forbids.
check("143 helper A/B reserves three lines of card (kotlin)",
      "height(80.dp)" in ver_kt and "maxLines = 3" in ver_kt)
check("143 helper A/B reserves three lines of card (swift)",
      "minHeight: 80, maxHeight: 80" in ver_sw and "lineLimit: 3" in ver_sw)
# The error is the shared card, not a locally styled Text. This is the check that would fail if
# anyone reverted this row to bare red text.
check("143 A/B error is the shared card (kotlin)", "InlineErrorCard(" in ver_kt)
check("143 A/B error is the shared card (swift)", "InlineErrorCard(" in ver_sw)
# see finding 1 -- 42 cannot hold the specified copy, so the reserve is the measured height
check("143 helper C/D reserved (kotlin)", "heightIn(min = 42.dp)" in ver_kt)
check("143 helper C/D reserved (swift)", "minHeight: 42" in ver_sw)
# The two platforms need DIFFERENT guards here, because they fail differently. A Compose Box lays
# out at its min height whether or not its content is emitted, so Android's reserve holds on its
# own. SwiftUI's does not: an unsatisfied `if` in a ViewBuilder produces nil, and the frame and
# padding wrapped around nil both collapse -- the CTA jumped the full 56pt. So the Swift card has
# to be present in every state and hidden with opacity, and that is what is checked.
# a card behind a bare `if` reserves nothing in SwiftUI, and the CTA moves
check("143 C/D card is hidden, not absent (swift)", ".opacity(mismatch || lockedOut ? 1 : 0)" in ver_sw)
check("143 slots 49x62 (kotlin)", "49.dp" in ver_kt and "62.dp" in ver_kt)
check("143 slots 49x62 (swift)", "49" in ver_sw and "62" in ver_sw)
check("143 slots shrink to 44x56 (kotlin)", "44.dp" in ver_kt and "56.dp" in ver_kt)
check("143 slots shrink to 44x56 (swift)", "44 : 49" in ver_sw and "56 : 62" in ver_sw)
check("143 digit Lora 700 30 (kotlin)", "fontSize = 30.sp" in slots_kt)
check("143 digit Lora 700 30 (swift)", "size: 30" in ver_sw)
# 28 on this screen, 26 on the profile one -- each sheet's own number, carried by the halo flag.
check("143 caret 2x28 (kotlin)", "if (halo) 26.dp else 28.dp" in slots_kt)
check("143 caret 2x28 (swift)", "width: 2, height: 28" in ver_sw)
check("143 mismatch wash 4% (kotlin)", "alpha = 0.04f" in slots_kt)
check("143 mismatch wash 4% (swift)", "opacity(0.04)" in ver_sw)
check("143 shake 480ms once (kotlin)", "480" in ver_kt)
check("143 shake 480ms once (swift)", "0.48" in ver_sw)
check("143 CTA disabled until 6 digits (kotlin)", "digits.length == 6" in ver_kt)
check("143 CTA disabled until 6 digits (swift)", "digits.count == 6" in ver_sw)
# Both failures release the cooldown, and lockout MUST: it is the only exit, so a countdown with
# no working action would be a dead end. Added 10 September 2026 with the attempt cap.
check("143 mismatch releases the cooldown (kotlin)",
      "mismatch || lockedOut || cooldownSeconds <= 0" in ver_kt)
check("143 mismatch releases the cooldown (swift)",
      "mismatch || lockedOut || cooldownSeconds <= 0" in ver_sw)
# Locked out is its own message, in the shared card -- not a louder mismatch.
check("143 lockout has its own copy (kotlin)", "Too many tries. Send a new code." in ver_kt)
check("143 lockout has its own copy (swift)", "Too many tries. Send a new code." in ver_sw)
# The CTA cannot stay live against a code the server will refuse.
check("143 lockout disables the CTA (kotlin)", "digits.length == 6 && !lockedOut" in ver_kt)
check("143 lockout disables the CTA (swift)", "digits.count == 6 && !lockedOut" in ver_sw)
check("143 slot row has an aria label (kotlin)", "Enter your 6-digit verification code" in ver_kt)
check("143 slot row has an aria label (swift)", "Enter your 6-digit verification code" in ver_sw)
# the keypad is a mock and must not be shipped
check("143 no keypad built (kotlin)", "NumericKeypad" not in code_only(ver_kt))
check("143 no keypad built (swift)", "NumericKeypad" not in code_only(ver_sw))
# No emoji flag. The mark used to be a hard-coded GermanFlag; it is now the generic Flag/FlagView
# driven by the country table, so the check follows the component AND asserts what actually
# matters -- that every flag is drawn from rects or a code chip, never a Unicode regional pair.
flag_kt = read(KT, "welcome/CountryPicker.kt")
flag_sw = read(SW, "CountryPicker.swift")
check("143 flag is drawn (kotlin)", "fun Flag(" in flag_kt and "Flag(country)" in ver_kt)
check("143 flag is drawn (swift)", "struct FlagView" in flag_sw and "FlagView(country: country)" in ver_sw)
for label, src in [("kotlin", flag_kt), ("swift", flag_sw)]:
    # regional indicator symbols U+1F1E6..U+1F1FF are how an emoji flag is spelled
    check("143 no emoji flag (" + label + ")",
          not any(0x1F1E6 <= ord(c) <= 0x1F1FF for c in src))

# ── every named control is actually tappable ───────────────────────────────
# SHOWUP-140: "Terms & Conditions, Privacy Policy, and Legal Notice are real tappable links"
# and "each legal link has its own hit area". They were styled but inert on the first pass.
# "Create free account", and it has now been changed away and back once, so the reason is here.
#
# SHOWUP-140 states the label outright -- "The CTA is `Create free account`" -- and again under
# Tracking as "Click event: Create free account". The handoff's own ticket file and reference render
# agree. And 140 settles precedence explicitly for exactly this situation:
#
#     The reference file wins on numbers.
#     The ticket wins on behaviour, scope, and COPY.
#     The PNG wins on nothing.
#
# It was briefly "Register and date now", taken from the ticket's user-story prose -- "so that I can
# register and date now" -- and from the PNG, which wins on nothing. Narrative text in a user story
# is not a button label. This is the third time copy has been lifted from the wrong section of a
# ticket in this flow; the other two were the phone error messages and the eyebrow tone.
check("140 CTA tappable (kotlin)", "PrimaryButton(\"Create free account\"" in start_kt)
check("140 CTA tappable (swift)", "PrimaryButton(\"Create free account\"" in start_sw)
check("140 Log in tappable (kotlin)", "onClick = onLogin" in start_kt)
check("140 Log in tappable (swift)", "Button(action: onLogin)" in start_sw)
for target in ("onTerms", "onPrivacy", "onLegalNotice"):
    check("140 " + target + " wired (kotlin)", target in start_kt)
    check("140 " + target + " wired (swift)", target in start_sw)
check("140 legal links are real links (kotlin)", start_kt.count("LinkAnnotation.Clickable") == 3)
check("140 legal links are real links (swift)", start_sw.count("a.link = URL") >= 1
      and "OpenURLAction" in start_sw)
# and they must wrap as one paragraph, not sit in a Row that cannot break
check("140 legal line is one paragraph (kotlin)", "buildAnnotatedString" in start_kt)
check("140 legal line is one paragraph (swift)", "AttributedString" in start_sw)

# SHOWUP-142: Get help / Use a different account / Legal Notice / Privacy Policy
for target in ("onGetHelp", "onUseDifferentAccount", "onLegal", "onPrivacy"):
    check("142 " + target + " wired (kotlin)", target in back_kt)
    check("142 " + target + " wired (swift)", target in back_sw)
check("142 links are real links (kotlin)", back_kt.count("LinkAnnotation.Clickable") == 4)
check("142 links are real links (swift)", "OpenURLAction" in back_sw)
check("142 four method buttons tappable (kotlin)", "onSelect = onContinue" in back_kt
      and "onSelect(method)" in list_kt)
check("142 four method buttons tappable (swift)", "onSelect: onContinue" in back_sw
      and "onSelect(method)" in list_sw)

# SHOWUP-143
for target in ("onSubmit", "onOpenCountryList", "onBack"):
    check("143 " + target + " wired (kotlin)", target in ver_kt)
    check("143 " + target + " wired (swift)", target in ver_sw)
for target in ("onVerify", "onResend", "onEditNumber"):
    check("143 " + target + " wired (kotlin)", target in ver_kt)
    check("143 " + target + " wired (swift)", target in ver_sw)

# ── contrast · a RECORDED deviation, not an accident ───────────────────────
# --liq-fg-subtle is ink 46% = 3.04:1, under the 4.5:1 WCAG 1.4.3 wants for normal text. It was
# briefly swapped for --liq-fg-muted (ink 62%, 5.03:1) across the small print, then reverted on
# request on 28 Aug 2026: the subtle token is what the design system and both reference files
# specify, and matching the design won.
#
# These checks assert the DESIGN value, so the flow cannot drift back by accident -- and they are
# written this way round so the deviation stays visible in the file rather than disappearing when
# the rule that flagged it was deleted. See audit/AUDIT-connect-144-145.md finding 7.
check("140 legal line uses the design token (kotlin)", "color = Subtle" in start_kt)
check("140 legal line uses the design token (swift)", ".liqSubtle" in start_sw)
check("142 help + legal lines use the design token (kotlin)", back_kt.count("color = Subtle") >= 2)
check("142 help + legal lines use the design token (swift)", back_sw.count(".liqSubtle") >= 2)
# 142's legal LINKS are fg-muted per screen-login-reference.jsx -- only the surrounding text is
# subtle, so this is not a blanket substitution.
check("142 legal links stay fg-muted (kotlin)", "color = Muted" in back_kt)
check("142 legal links stay fg-muted (swift)", ".liqMuted" in back_sw)
# 143 has no reference file, so there is no design value to revert to. The CALM helper line stays
# on the readable token -- it is advice, not a failure, and it keeps Muted now that the failure
# has moved into the card. `color = Muted` unconditionally, where it used to be a ternary.
check("143 helper text stays readable (kotlin)", "color = Muted" in ver_kt)
check("143 helper text stays readable (swift)", ".liqMuted" in ver_sw)

# ── copy, character for character ───────────────────────────────────────────
COPY = [
    (start_kt, start_sw, [
        "Stop texting for days.",
        "Start ", "meeting", " today.",
        "Your availability. Your intent. Your date — today or tomorrow.",
        "234.000 Dates", " already organized",
        "Create free account", "Already have an account? ", "Log in",
        "Terms & Conditions", "Privacy Policy", "Legal Notice",
    ]),
    (back_kt_all, back_sw_all, [
        "Welcome back ",
        "Sign back in to check your availability and see who" + CURLY + "s free today.",
        "Continue with phone number", "Continue with Apple",
        "Continue with Google", "Continue with Facebook",
        "Last login was via phone", "Last login was via Apple",
        "Last login was via Google", "Last login was via Facebook",
        "Trouble signing in? ", "Get help", "Use a different account",
        "Legal Notice", "Privacy Policy",
    ]),
    (ver_kt, ver_sw, [
        "What" + CURLY + "s your ", "number",
        "We" + CURLY + "ll send a 6-digit code to verify it is you.",
        "Standard message rates may apply.",
        # The single hard-coded German example is gone: the messages now name the country the
        # user actually picked, which the ticket lists as an open concern about that string.
        # verify-connect.py has no equivalent because 144 has no free-text input.
        "Send me the code",
        "Enter your ", "code",
        "We just sent a 6-digit code to ",
        "That code didn" + CURLY + "t match. Try again.",
        "Verify code", "Didn" + CURLY + "t receive a code?",
        "Send a new code", "Edit phone number",
    ]),
]
for kt_src, sw_src, strings in COPY:
    for s in strings:
        check("copy kotlin: " + s[:34], s in kt_src)
        check("copy swift : " + s[:34], s in sw_src)

# The validation messages. "Leave out the first 0" is deliberately gone: libphonenumber strips the
# national trunk prefix per each country's own dialling rules, so typing 0176... is simply correct
# now rather than something to correct the user about.
codes_kt = read(KT, "welcome/CountryCodes.kt")
codes_sw = read(SW, "CountryCodes.swift")
for msg in ["Enter your phone number to continue.",
            "Numbers only, please.",
            "That looks too short for ",
            "That looks too long for "]:
    check("143 message kotlin: " + msg[:30], msg in codes_kt)
check("143 no longer scolds the trunk zero (kotlin)", "already covers it." not in codes_kt)
check("143 landline gets its own message (kotlin)", "That looks like a landline" in codes_kt)
check("143 country list is derived, not hand-written (kotlin)",
      "phoneUtil.supportedRegions" in codes_kt)

# ── a device that remembers nobody must not greet anyone ───────────────────
# Reported: tapping "Log in" on Startup showed "Welcome back Leo" and "Last login was via phone" on
# a device that had never been signed in on. Both were fabricated -- the screen handled the case
# correctly, but its DEFAULTS were the preview's demo values, and the flow passed nothing, so the
# demo values leaked into the product. The defaults are now the safe case.
flow_kt = read(KT, "welcome/SignUpFlow.kt")
flow_sw = read(SW, "SignUpFlow.swift")
check("142 default name is empty, not a person (kotlin)", 'name: String = ""' in back_kt)
check("142 default name is empty, not a person (swift)", 'var name: String = ""' in back_sw)
check("142 default method is unknown (kotlin)", "lastUsed: AuthMethod = AuthMethod.Unknown" in back_kt)
check("142 default method is unknown (swift)", "var lastUsed: AuthMethod = .unknown" in back_sw)
check("142 no demo name survives as a default (kotlin)", 'name: String = "Leo"' not in back_kt)
check("142 no demo name survives as a default (swift)", 'var name: String = "Leo"' not in back_sw)

# The cap is the server's, mirrored -- not a second rule invented on the client. If these ever
# disagree with OTP_MAX_ATTEMPTS the client blocks at a different count than the backend does.
policy_kt = read(KT, "api/OtpPolicy.kt")
policy_sw = read(SW, "OtpPolicy.swift")
check("143 attempt cap matches the server (kotlin)", "MAX_VERIFY_ATTEMPTS = 5" in policy_kt)
check("143 attempt cap matches the server (swift)", "maxVerifyAttempts = 5" in policy_sw)

# And it is mirrored ONCE. It was written down twice -- in the sign-up flow's DevAuth and again in
# the profile flow -- which compiles perfectly and means raising the server's cap silently changes
# the behaviour of one screen and not the other. These two checks are the only thing standing
# between here and that state coming back; no compiler can see it.
for name, body in (("kotlin", flow_kt), ("swift", flow_sw)):
    check(f"143 the flow does not keep a second copy of the cap ({name})",
          "MAX_VERIFY_ATTEMPTS = 5" not in body and "maxVerifyAttempts = 5" not in body)
check("143 the resend window is mirrored once (kotlin)",
      "RESEND_COOLDOWN_SECONDS = 60L" in policy_kt and "COOLDOWN_HINT" not in flow_kt)
check("143 the resend window is mirrored once (swift)",
      "resendCooldownSeconds = 60" in policy_sw and "resendCooldown = 60" not in flow_sw)

# `afterMismatch` shipped as a constant false: it read a flag the flow set to false on resend and
# never set to true anywhere. Nothing caught it -- both platforms compiled, 208 unit tests passed,
# and the event fired with a plausible-looking payload. It is derived from the model's attempt
# count now, which the server increments and `start` resets, so there is no flag to forget.
check("143 afterMismatch is derived, not a flag the flow maintains (kotlin)",
      "afterMismatch = verifyAttempts > 0" in flow_kt and "lastVerifyFailed" not in flow_kt)
check("143 afterMismatch is derived, not a flag the flow maintains (swift)",
      "afterMismatch: verifyAttempts > 0" in flow_sw and "lastVerifyFailed" not in flow_sw)

# And the flow keeps no clock of its own. The model recomputes the countdown from the server's
# resendAvailableAt, so a decrement here would fight it and win on a device that had been asleep.
check("143 the flow does not decrement its own countdown (kotlin)", "cooldown--" not in flow_kt)
check("143 the flow does not decrement its own countdown (swift)", "cooldown -= 1" not in flow_sw)

# ── the two fit matrices are one matrix ─────────────────────────────────────
#
# Devices.kt and FitDevices.swift each list the phones the app has to fit on -- twenty-three since
# the 22 Oct 2026 device audit added the 3-button-navigation Androids, the Galaxy S24, the Z Flip,
# the iPhone Air and the real 12/13 mini -- because neither toolchain can read the other's source. A copy nobody compares is a copy that drifts, and
# a drifted row means one platform is measured on a phone the other never sees -- which is the
# quiet version of "iOS was never measured at all".
import re as _re

def _rows(text, pattern):
    return [tuple(m.groups()) for m in _re.finditer(pattern, text)]

KT_FIT = os.path.join(ROOT, "android-preview-project/app/src/test/java/com/showup/fit")
SW_FIT = os.path.join(ROOT, "ios-app/ShowUpWelcomeTests")

# The shared list, and after it the edge screens only the Date screen and the chat measure so far (the
# 4 Nov 2026 device audit: Display Zoom, split screen, unfolded foldables; widened 8 Nov 2026 with the
# zoomed 6.1-inch iPhone, the Fold 5 and 6 cover screens, 16:9, budget 18:9 and 19:9, a phone at its
# smallest display size and a tablet) -- counted apart, compared alike.
_KT_ROW = r'Device\("([^"]+)",\s*(\d+),\s*(\d+),\s*(\d+),\s*(\d+)'
_SW_ROW = r'FitDevice\(name: "([^"]+)", width: (\d+), height: (\d+), top: (\d+), bottom: (\d+)\)'
_kt_main, _, _kt_edge = read(KT_FIT, "Devices.kt").partition("val EDGE_DEVICES")
_sw_main, _, _sw_edge = read(SW_FIT, "FitDevices.swift").partition("let edgeFitDevices")
_kt_devices = _rows(_kt_main, _KT_ROW)
_sw_devices = _rows(_sw_main, _SW_ROW)
_kt_edge_devices = _rows(_kt_edge, _KT_ROW)
_sw_edge_devices = _rows(_sw_edge, _SW_ROW)

FIT_PHONES = 23
FIT_EDGE_SCREENS = 12
check("fit matrix has all %d phones (kotlin)" % FIT_PHONES, len(_kt_devices) == FIT_PHONES)
check("fit matrix has all %d phones (swift)" % FIT_PHONES, len(_sw_devices) == FIT_PHONES)
check("the edge screens are the same %d on both platforms" % FIT_EDGE_SCREENS,
      len(_kt_edge_devices) == FIT_EDGE_SCREENS and _kt_edge_devices == _sw_edge_devices)
check("the two fit matrices are the same %d phones" % FIT_PHONES, _kt_devices == _sw_devices)

# ── the offline stand-in can never reach a release build ────────────────────
#
# DevOfflineAuth lets the whole sign-up flow be walked with no backend, which is why it exists and
# also why it is the single most dangerous file in the flow: shipped, it would hand a real user a
# session no server ever issued. Two things keep it out, and both are checked here rather than
# trusted, because neither is visible at the call site.
repo_kt = read(KT, "welcome/PhoneAuthRepository.kt")
repo_sw = read(SW, "PhoneAuthRepository.swift")
offline_kt = read(KT, "welcome/DevOfflineAuth.kt")
offline_sw = read(SW, "DevOfflineAuth.swift")

check("the offline stand-in is gated on a debug build (kotlin)",
      "if (BuildConfig.DEBUG) DevOfflineAuth else null" in repo_kt)
check("the offline stand-in is gated on a debug build (swift)",
      "#if DEBUG" in repo_sw and "DevOfflineAuth.shared" in repo_sw)

# It engages ONLY where nothing answered. A server that replies -- with any status -- must reach
# the app untouched, or a backend outage would present as a cheerful offline session.
check("the stand-in is reached only from the transport-failure path (kotlin)",
      repo_kt.count("offline?.start") == 1 and repo_kt.count("offline?.verify") == 1)
check("the stand-in is reached only from the transport-failure path (swift)",
      repo_sw.count("await offline.start") == 1 and repo_sw.count("await offline.verify") == 1)

# And it announces itself. A stand-in indistinguishable from a backend is how somebody demos a
# broken integration and believes it works -- which is how the cleartext bug survived a day.
for name, body in (("kotlin", flow_kt), ("swift", flow_sw)):
    check(f"an offline code says so on screen ({name})", "OFFLINE" in body)
check("the offline flag is carried on the result (kotlin)", "val offline: Boolean = false" in repo_kt)
check("the offline flag is carried on the result (swift)", "offline: Bool = false" in repo_sw)
check("the flow models a remembered account (kotlin)", "RememberedAccount" in flow_kt)
check("the flow models a remembered account (swift)", "RememberedAccount" in flow_sw)
check("no account means no name (kotlin)", "account?.name.orEmpty()" in flow_kt)
check("no account means no name (swift)", 'account?.name ?? ""' in flow_sw)
check("no account means no hint (kotlin)", "account?.lastUsed ?: AuthMethod.Unknown" in flow_kt)
check("no account means no hint (swift)", "account?.lastUsed ?? .unknown" in flow_sw)
# "Use a different account" must actually forget, or coming back still knows the old name.
check("use-a-different-account forgets (kotlin)", "account = null" in flow_kt)
check("use-a-different-account forgets (swift)", "account = nil" in flow_sw)
# Launch routing: SHOWUP-140 says Startup renders on first launch only.
check("launch routes on whether anyone is remembered (kotlin)",
      "if (remembered != null) Step.WelcomeBack else Step.Startup" in flow_kt)
check("launch routes on whether anyone is remembered (swift)",
      "remembered != nil ? .welcomeBack : .startup" in flow_sw)

# no emoji anywhere -- CLAUDE.md states it as a non-negotiable
for label, src in [("kotlin shell", shell_kt), ("swift shell", shell_sw),
                   ("140 kt", start_kt), ("140 sw", start_sw),
                   ("142 kt", back_kt), ("142 sw", back_sw),
                   ("143 kt", ver_kt), ("143 sw", ver_sw)]:
    has_emoji = any(ord(c) > 0x2500 and not (0x2010 <= ord(c) <= 0x2E7F) for c in src)
    check("no emoji in " + label, not has_emoji)

# ── report ──────────────────────────────────────────────────────────────────
print("welcome flow conformance: " + str(checks) + " checks")
if fails:
    print("FAILED " + str(len(fails)) + ":")
    for name in fails:
        print("  x " + name)
    sys.exit(1)
print("all passed")
