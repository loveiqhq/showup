# PIXEL-215: Date 11, the outcome frames J, K, L and the card and sheet components, against the rendered reference

Android's three full-screen outcome frames (Robolectric, `@GraphicsMode(NATIVE)`, xhdpi, the 390 x 762 area under the status bar) against
Philipp's `screen-call-off-reference.jsx` (`ScreenCalledOffTogether`, `ScreenCallOffExpired`, on the reference's own `ProofOutcome`) rendered in
Chrome 159 at a native 2x scale. Harness: `pixel-215/` (`render_reference.js`, `compare.py`, from `pixel-217/`); the Android half is
`CallOffPixelProbe` (`-Pevidence`). Run: `render_reference.js <design_handoff> <work> <out>` with `PLAYWRIGHT_DIR`, then the probe with
`CALL_OFF_PROBE_OUT=<out>`, then `python -P compare.py <out>`.

**All cases pass** (0 checks over tolerance): boxes within 1 dp, first baselines within 0.5 dp, colours within 2 per channel, every
string drawn on both sides.

## Thresholds (the real ones)

Boxes 1 dp, first baselines 0.5 dp, colours 2 per channel, every string on both sides. Text runs: x / width within max(1 dp, `RUN_SHARE` 2.5 % of
the run (216: 2 %), 0.125 dp a glyph capped at `HINT_CAP_DP` 4 dp (216: 2 dp)); a block whose widest line fills 97.5 % of its box (`TIGHT_FILL`,
216: 98.5 %) is held to its height and first baseline only. These are looser than 216's because Robolectric's hinted Manrope runs about 2 %
wider. The cap was 8 dp in the first pass of this audit; it is now 4, so a 5 dp drift fails. The widest measured run drifts are 3.9 dp (J/K
`Your chat with Leonie is closed.`, 200.1 vs 204.0) and 3.0 dp (the kept line, 174.5 vs 177.5); every other run is within 2 dp. Those two
pass on the cap alone (the glyph term), the rest on the 2.5 % share.

## Per case

| case | what | boxes (max delta) | baselines | colours |
|---|---|---|---|---|
| J | hero, badge, two rows, tiles, Match again card, CTA, texts (Yes, No, footnote) | 0.45 dp (the card's height) | <= 0.5 | <= 1 |
| K | same, first row `Your I'm here stays ...` (two lines), `Yes` selected | 0.45 dp | <= 0.5 | <= 1 |
| L | blush hero, three rows (`notConfirmed`, `neverAgain`, `searchOpen`), no extra | 0.28 dp | <= 0.5 | <= 1 |
| card-offer | `CallOffCard` offer, 358 wide (the thread's width at 390): card, filled pill | 0.2 dp | n/a | <= 2 |
| card-waiting | waiting (clock tile), no buttons | 0.2 dp | n/a | <= 2 |
| card-received | received: tinted card with 1.5 border, outlined Keep the date + filled Agree | 0.2 dp | n/a | <= 2 |
| card-declined | declined: filled Keep the date + outlined Cancel my date | 0.2 dp | n/a | <= 2 |
| card-kept | the success line `You kept the date ...` | text within 0.5 dp | <= 0.5 | n/a |
| sheet-G | `CallOffCancelSheet` content (the reference's ModalShell is Search's): Keep my date pill, red link | 0.4 dp | n/a | <= 2 |
| sheet-H | same with the failure box above the buttons | 0.4 dp | n/a | <= 2 |

## Findings

One fix: the received and declined cards' two buttons were equal halves; the reference's two `flex: 1` siblings (`flex-basis: 0%`) start from
their own padding and border (24, and 27 for the outlined one) so the outlined pill is 3 dp wider. They now use `FlexPair` (Date 01's), and the
four edges match Chrome exactly (162 / 159 and 160.5 / 163.5).

None needed a fix: J, K and L are the shared `ProofOutcome` (already within tolerance on Dates 07 and 08) with the new `extra` slot after the
rows, so the hero, rows and CTA are the audited primitives. The Match again card is 0.45 dp taller than Chrome's (Lora 18 / 1.3 wraps to the
same two lines; the difference is the pill row's 46 dp minimum against Chrome's content height).

## Not compared by the harness

- Frames A to I as whole screens: the chat thread and the dimmed `ModalShell` have no Chrome counterpart in this harness (the reference's chat
  is the whole kit's `ScreenChatOpen`, not extracted). The card in its five modes and the sheet's content (G, H) ARE compared above as
  components; the whole frames were compared by eye against the spec sheet at
  390 x 844 from `-Pevidence` (36 images, `app/build/evidence/SHOWUP-215_*`): copy, order, fills (A first-filled, D Keep outline / Agree filled,
  F Keep filled / Cancel outline), amber count box, error box above the buttons on H, red underlined link, all match.
- The avatar initial `L`: the reference draws Leonie's photo, the sample has no photo URL.

## Rulings and deviations

- Frame E (the Date screen card) is the existing hoisted card (Date 01), answered with entry `date_screen`; it shows only a received open request.
- The card shows B and D only while `now < callOff.deadline`; after it the server ends the request on its own (parity with iOS).

## Fit at 375 x 667

J and K at 375 x 667 scroll the Match again footnote below the fold at the default font size. Accepted under Esma's ruling for the 217 outcome
screens (the hero, rows and Match again card stay in view; the CTA is pinned and reachable).

Measuring note: the sheet-H `error` box is 14 dp taller on Android because `EndErrorBox` carries the reference's 14 px bottom margin inside its own
box; the buttons below it land at the same y (293.6 vs 294.0), so nothing is displaced.
