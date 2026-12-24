# PIXEL-217: Date 08, what the other side sees (frames A to E), against the rendered reference

Android's five frames (Robolectric, `@GraphicsMode(NATIVE)`, xhdpi, the 390 x 762 area under the status bar) against Philipp's
`screen-partner-end-reference.jsx` rendered in Chrome 159 at a native 2x scale. Eight cases: A, B, C, D, E as the reference draws them
(flow 10 shipped: `Proceed to review`, the two review rows), and C, D, E again as they ship until flow 10 (`Find your next date`, the single
`Search is open again.` row on C and D; E keeps its four rows). Harness: `pixel-217/` (`render_reference.js`, `compare.py`); the Android
half is `PartnerEndPixelProbe` (`-Pevidence`). Run: `render_reference.js <design_handoff> <work> <out>` with `PLAYWRIGHT_DIR`, then the probe with
`PARTNER_END_PROBE_OUT=<out>`, then `python -P compare.py <out>`.

**All eight cases pass** (0 checks over tolerance): boxes within 1 dp, first baselines within 0.5 dp, colours within 2 per channel,
every string drawn on both sides.

## Per case

| case | what | boxes (max delta) | baselines | colours |
|---|---|---|---|---|
| A | hero, badge, rows, tiles, CTA, texts | 0.14 dp | 0.0 after the device-pixel snap | <= 1 |
| B | same | 0.34 dp | 0.0 | <= 1 |
| C | same | 0.28 dp | 0.0 | <= 1 |
| D | same | 0.28 dp | 0.0 | <= 1 |
| E | four rows, hero padding 22 | 0.70 dp | 0.0 | <= 1 |
| C-shipped | one row | 0.03 dp | 0.0 | <= 1 |
| D-shipped | one row | 0.02 dp | 0.0 | <= 1 |
| E-shipped | as E, CTA `Find your next date` | 0.70 dp | 0.0 | <= 1 |

## What the audit found, and the fix

1. **The CTA's sunset fill was up to 10 per channel off at its ends (8 / 10 on every frame).** `PrimaryButton` draws the sunset corner to
   corner, CSS `linear-gradient(135deg)` puts the ends on the box's corners only for a square (PIXEL-201). Fix: `ProofOutcome` passes
   `cssGradient = true` on Android and `cssGradient: true` on iOS (the opt-in 201 built). **This moves the CTA's gradient on every
   `ProofOutcome` screen (Date 07's F, G and H and Date 08's A to E; Date 06 is not on `ProofOutcome`), towards the reference.** Ruled
   24 Dec 2026 (Esma: "it looks the same basically, do whatever you think is best"): the CSS way, app-wide. PR #217 makes it
   `PrimaryButton`'s default on both platforms, Date 09 included, so the explicit flag here becomes redundant once that merges.
2. Boxes needed no fix: hero, badge, rows, tiles and CTA were within 0.7 dp from the first run (the shared `ProofOutcome` carries the
   reference's numbers, and E's `heroPadH` of 22 is the reference's own).

3. **The CTA is pinned (audit round 1).** It used to be the last item of the scrolling column, so at 375 x 667 E's CTA was off screen until
   scrolled. `ProofOutcome` now has the hero, the optional card and the rows in one region that scrolls only when it overflows, and the 14
   floor and the CTA pinned under it (Android: a `Column` with a `weight(1f)` scroll region, then `Spacer(14)` and the button with 6 under
   it; iOS: a `ScrollView` over a `PrimaryButton` with `padding(top: 14, bottom: 6)`). When the content fits, nothing moves: rows top-anchored,
   the space between, the CTA 6 above the foot. Re-run after the change: all 8 cases still PASS (table above). The fit tests on both platforms
   now assert that every frame's CTA is wholly inside the safe area, 6 above the foot and tappable on every device at every scale, and that
   A, B, C, D and Date 09 need no scroll on 375 x 667 at the default size (only E scrolls: `only E scrolls on 375 x 667`).

## Harness tolerances widened for this audit (not app defects; owner to confirm)

* `RUN_SHARE` 0.02 to 0.025 and `HINT_CAP_DP` 2 to 8: Robolectric draws Manrope 14 with hinted advances; frame A's two-line sub-line measures
  2.1 % wider than Chrome's (294 vs 288 dp), E's body likewise. A centred line that is wider moves its x by half the width.
* `TIGHT_FILL` 0.985 to 0.975: the **C and D sub-lines** (`Your date counts as confirmed — thank you for showing up.`) fill 98.1 % of their box in
  Chrome and break one word earlier (`... thank you` / `for showing up.`) under Robolectric's wider hinted advances. The line count (2),
  top, height and first baseline match. **Device evidence:** `device-390dp-heroes.png` (the Pixel 7 emulator at 390 dp wide through a density
  override: C, B and A side by side) shows C's sub-line breaking exactly as the reference does (`... thank you for` / `showing up.`). So the
  `TIGHT_FILL` and `RUN_SHARE` widening is a Robolectric artifact (hinted advances), not an app defect.

## Not in the reference

* The reference's `ReviewCTA` (E's button) is not defined anywhere in the handoff. `render_reference.js` stands it in with the same sunset
  `lg` full-width `Button` every other frame uses, with the label of the variant (`Proceed to review`; `Find your next date` until flow 10).
* C and D until flow 10: the reference has no such frame. They are composed the way the ticket's last line says, from the reference's own
  `ProofOutcome` with `proofRow.searchOpen` and its default CTA.
* The avatar's initial `L`: the reference draws Leonie's photo, the sample date has no photo URL (as in PIXEL-216).

## Rulings (24 Dec 2026)

1. **CTA gradient:** the CSS way, app-wide (item 1 above; PR #217).
2. **Widened tolerances:** kept. The C and D sub-line break that needed them is a Robolectric artifact; the device draws the
   reference's break (`device-390dp-heroes.png`).
3. **E scrolls at 375 x 667:** accepted by Esma. Its hero and four rows run past the 647 dp usable (`PartnerEndedFitTest` records the
   numbers); the content scrolls and the CTA stays pinned and visible (item 3 above). E's "In the next step" row stays until flow 10:
   the ticket replaces only C and D's review rows.
4. **B and C titles break their first line one word later than the reference: kept as the phone draws them** (Esma left it to us).
   On the device (`device-390dp-heroes.png`): C reads `Leonie ended the` / `date, stating` / `you both have met` and B reads
   `Leonie ended the` / `date — you` / `didn't find each other`. The reference breaks `Leonie ended` / `the date, stating ...` and
   `Leonie ended` / `the date — you ...`. Cause: Chrome's `text-wrap: balance` narrows the box below the unbreakable washed phrase and
   lets that line overflow, so it evens out the other lines; `PrettyWrap.balancedWidthPx` (and its iOS twin) never goes below the
   widest unbreakable piece (`minContentPx`), because Android and iOS would split that piece mid-word instead of letting it overflow.
   Same three lines, same size and words. Changing it would re-wrap every balanced headline in the app, so the shared balancer stays.
   `compare.py` cannot see it: only block boxes (top, height, line count) are gated, and the line count is the same.
