# PIXEL-216: the Date 03 addendum 1, against the rendered reference

Android's three addendum surfaces (Robolectric, `@GraphicsMode(NATIVE)`, xhdpi) against Philipp's references rendered in
Chrome 159 at a native 2x scale. The cases cover the I'm here error sheet in kind `approx` (A) with its two secondaries, the closed
`{name} is here` card (B, `hereClosed`) and the location step's benefit rows (C, rows 3 and 4). Harness: `pixel-216/`
(`render_reference.js`, `compare.py`), the Android half is `AddendumPixelProbe` (`-Pevidence`).

**All four cases pass.** The checker requires both sheet variants, the closed card and the location rows.
It checks boxes within 1 dp, first baselines within 0.5 dp and colour within 2 per channel, with the
specific differences documented below. The largest ordinary box delta was 0.62 dp on row 4's sub-line.

## Per surface

| case | what | result |
|---|---|---|
| sheet-approx (A) | panel, hero circle, Open settings, Show your code instead, Not now | boxes <= 0.52, base 0.00, colours <= 1 |
| sheet-approx-partner (A) | same with `Scan Leonie's code` (camera) | same |
| card-B (B) | closed line, Scan (filled, min 48), Open chat (outline, 1.5 border, min 46), card | boxes <= 0.25, base <= 0.5, colours 0 |
| loc-rows (C) | pip 40 r12 lilac, icon 20 / 1.8, title Lora 700 17 / 1.25, sub Manrope 13.5 / 1.35, 3 above, text start | see below |

The reference's location list has THREE rows; row 4 is appended exactly as the ticket states (`shield-check`, `Tap I'm here
at the meeting point`, `Keep Precise on — you'll need it to tap I'm here at your date.`), in the reference's own
`LocationBenefitRow` and column (28 gutters on 390 = 334 wide, gap 14). Rows 3 and 4 are audited from row 3's title.

## Design ruling and colour token

1. **Pip vertical position (row 4): approved on y, -10.47 dp (Esma, 23 Dec 2026).** From her screenshot of rows 2 and 4, whose
   titles started under their pips: each title now starts level with its pip (pip and title top at 44.50). A text block shorter
   than the pip (row 3, title only) stays centred on it, and the row is still the taller of the two. This replaces her 20 Dec
   choice of the sheet's layout, where the pip was centred on the whole text block (`alignItems: center`). Before that, until
   20 Dec, the approval was -18.97 dp under Philipp's 8 Oct 2026 rule (pip centred on the title, taking no height).
   `compare.py` `APPROVED_BOX` approves the y only; x, w and h are still gated at 1 dp.
2. **Sub-line ink.** The reference sets `rgba(0,0,0,0.62)`, pure black at 62 %, which CLAUDE.md forbids (no pure black, no
   neutral grey); the app uses warm ink `Muted` (`0x9E1D1129`), as row 2 has since 8 Oct. The gate expects the token composite on cream,
   (115, 106, 119), within 4 (not 2): Skia's text contrast darkens a full-coverage stem by up to 3-4 (measured 112, 102, 119).
   Any other ink fails by far more. **Standing project rule, not a fresh owner ruling: Esma to confirm.**

## Needs a ruling (a reference inconsistency, not an app defect)

**Sheet A's body baseline.** Manrope 15 / 1.5 has a descent of exactly 4.5. In the E, F and G sheets Chrome rounds it to 5
(first baseline 16.0 below the paragraph's top, which the app and PIXEL-211 follow); in this 3-line `text-wrap: pretty` body it
leaves 4.5, putting the baseline at 17.0 (content area 20.5, not 21). One browser, one style, two baselines. The app follows
the 16.0 rule, so this paragraph measures 1.0 dp high against the reference; `compare.py` `BASELINE_TIE` holds that paragraph
to 1.0 and nothing else. Pixel proof: the best vertical alignment of the two renders of the body is 2 device px (1 dp).
If Esma / Philipp want 17.0 for it, the app needs a per-paragraph exception, which is not recommended.

## What the audit found, and the fix

1. **The location rows' first baselines were 0.5 to 1.0 dp low (title 62.0 / 61.0, sub 84.0 / 83.0).** `WashHeadline` and the
   sub `Text` use Compose's own line box; Chrome rounds Lora's ascent and descent and floors the half-leading (PIXEL-211 fix 3).
   Fix: `WashHeadline(exactLineBox = true)` (the 211 `blinkLineBox` rule through the headline's own `cssLineBox` path, off by
   default) on the row title, and `blinkLineBox` on the sub (`WelcomeShell.kt`, `ProfileLocationScreen.kt`). After: 61.0 / 61.0 and
   83.5 / 83.0. Row 3 (pre-existing) moved from +0.5 to -0.5.
2. The fit test now compiles with escaped line breaks. The evidence capture and fit checks scroll to the arrival
   card and check both controls against the top of the viewport and the pinned bar. Scrolling all the way to
   the end previously hid the card above the captured area.

## Mutation proof

Each mutation applied to the app, the probe rerun, `compare.py` run; the files were restored from copies and `cmp`-confirmed
identical, and the final run above is on the restored code.

| surface | mutation | compare.py |
|---|---|---|
| A | approx hero icon in violet instead of `--liq-danger` | exit 1: circle icon core 177 per channel, on both frames |
| B | Scan button min-height 48 -> 44 | exit 1: card -3.84, Scan -4.00, Open chat y -3.84, both label baselines (210 / 208, 265 / 261) |
| C | row 4 sub 13.5 -> 16 sp | exit 1: sub width 274.50 vs 252.54, baseline 84.50 vs 83.00 |

(A first try at 14.5 sp passed: the sub is a tight two-line block, whose width is not gated; 16 is the weakest mutation that fails.)

## Not compared

Row 1 and 2, the headline, the privacy note and the footer (the real screen is drawn; only rows 3 and 4 are read);
the fit ladder (audited at 390 x 844, where the whole row is drawn); shadows, glyph shapes; the hoisted card shell around B
(badge, name, pill, time: printed, not gated, as in 211's N). **iOS was not measured** (no Mac); the iOS twin is held by CI.
`WashHeadline`'s exact line box has no SwiftUI counterpart (PIXEL-211 / 212 left that open too), so row baselines are not ported.

## How to re-run

```
PW=<node_modules holding playwright>
PLAYWRIGHT_DIR=$PW node audit/pixel-216/render_reference.js <repo>/design_handoff_showup <tmp work dir> audit/pixel-216/out
cd android-preview-project
export JAVA_HOME=$HOME/.jdks/jbr-21.0.11 ADDENDUM_PROBE_OUT=<abs path>/audit/pixel-216/out
./gradlew :app:testDebugUnitTest -Pevidence --tests com.showup.date.AddendumPixelProbe \
    -Dorg.gradle.jvmargs=-Xmx1536m -Pkotlin.compiler.execution.strategy=in-process     # alone
python -P audit/pixel-216/compare.py audit/pixel-216/out     # exit 0 = pass
```
