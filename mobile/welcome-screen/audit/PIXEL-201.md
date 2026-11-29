# PIXEL-201: Match Mate's card against the rendered reference

Android's `MatchMateCard` (Robolectric, `@GraphicsMode(NATIVE)`, xhdpi, 343 dp wide) against Philipp's
`screen-match-mate-reference.jsx` rendered in Chrome (deviceScaleFactor 2, card 343 wide = 375 - 2 x 16, the Date
screen's gutter). Two questions: the shortest seed text, and `ib_024` (the longest). Both fill the 3-line minimum
(86), so both cards are 272 dp tall; the line breaks are identical on both sides.

**Verdict: every box within 1 dp (largest 0.89), every first baseline within 0.5, every colour within 2 per channel.**

## Boxes (dp, from the card's top-left)
| part | reference x,y,w,h | Android x,y,w,h | delta |
|---|---|---|---|
| card | 0,0,343,272 | 0,0,343,272 | 0 |
| eyebrow | 17,17,71.83,15 | 17,17,71.50,15 | w -0.33 |
| title | 17,34,105.39,23 | 17,34,104.50,23 | w -0.89 |
| panel | 17,69,309,186 | 17,69,309,186 | 0 |
| question | 35,87,273,86 | 35,87,273,86 | 0 |
| button | 35,189,135.55,48 | 35,189,136,48 | w +0.45 |
| arrow | 134.55,206,14,14 | 135,206,14,14 | x +0.45 |
| label | 57,202.5,69.55,21 | 57,203,70,20.5 | y +0.5, h -0.5 |

First baselines: eyebrow 29.0 vs 28.5, title 52 / 52, question 109 / 109, label 218.5 / 219.

Explanations:
- Eyebrow and title: in CSS they are blocks as wide as the column; Compose's `Text` is as wide as its content. The
  glyph extent (a DOM Range) is compared. Both use `normal` line-height in CSS (Manrope 1.366 = 15, Lora 1.28 = 23);
  Compose matches. The widths differ by under 1 dp: Chromium against Skia text shaping.
- Button, arrow, label: 0.45 and 0.5 dp are fractional-pixel layout (the reference's label is 69.55 wide, Compose
  rounds to 70) and rasteriser differences. Not defects.
- Glyph shapes inside correctly placed boxes differ by rasteriser (Chromium against Skia). Not defects.

## Colours (max channel delta, interior samples)
| sample | reference | Android | delta |
|---|---|---|---|
| panel top-left | 252,230,220 | 252,230,220 | 0 |
| panel top-right | 252,230,220 | 252,230,220 | 0 |
| panel bottom-left | 244,216,233 | 245,216,232 | 1 |
| panel bottom-right | 245,217,233 | 245,217,233 | 0 |
| panel centre | 248,221,228 | 249,223,229 | 2 |
| button left end | 232,97,85 | 233,97,85 | 1 |
| button right end | 151,55,203 | 151,55,203 | 0 |
| button top-left | 240,99,74 | 241,100,75 | 1 |
| button bottom-right | 143,50,215 | 143,50,215 | 0 |
| card fill | 255,255,255 | 255,255,255 | 0 |
| eyebrow orange (glyph core) | 254,104,57 | 254,104,57 | 0 (token #FE6839) |

## The gradient finding (the one defect)
Before: `PrimaryButton`'s sunset fill is `Brush.linearGradient` (corner to corner). CSS `linear-gradient(135deg)` puts
the gradient line at 135 degrees with its ends on the corners; the two agree only on a square. On Next card's
136 x 48 pill the ends were off by 10 (left) and 12 (right) per channel.
After: left 1, right 0.
Fix: `designsystem/CssGradient.kt` holds the one definition of the CSS gradient line (`cssGradientEnds`) and a
`cssLinearGradientBrush`; Search's `Modifier.cssLinearGradient` delegates to it (output unchanged). `PrimaryButton`
gained an opt-in `cssGradient` (default false); only Next card turns it on, so no other sunset button moved. Whether
the other sunset buttons should follow is an app-wide question for Esma.

## Harness environment note
The kit's own pages (`designs/*.html`) put `font-family: Manrope` on the body and reset buttons
(`border:none; background:none; padding:0`). Rendering the JSX in a bare page gives a serif eyebrow and a 2 px grey
button border, which showed as false deltas of 3 dp (eyebrow height) and 3.55 dp (button width). `render_reference.py`
wraps the card in that environment (`.su-app`).

## How to re-run
```
PY=<python with playwright + pillow>      # run with -I
$PY -I audit/pixel-201/render_reference.py <repo>/design_handoff_showup <tmp work dir> audit/pixel-201/out
cd android-preview-project
export JAVA_HOME=$HOME/.jdks/jbr-21.0.11 MATCH_MATE_PROBE_OUT=<abs path>/audit/pixel-201/out
./gradlew --stop
./gradlew :app:testDebugUnitTest -Pevidence --tests com.showup.fit.MatchMatePixelProbe \
    -Dorg.gradle.jvmargs=-Xmx1536m -Pkotlin.compiler.execution.strategy=in-process     # alone
$PY -I audit/pixel-201/compare.py audit/pixel-201/out     # tables, sidebyside-*.png, diff-*.png
```
`out/` is gitignored. The probe runs only under `-Pevidence`.
