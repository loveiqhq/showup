**[Date 03] I'm here — Addendum 1 (13 Dec 2026): answers to your three questions**

Attached: `03-addendum-1-spec-sheet.png` (frames A–D, callouts ①–⑧) and a fresh handoff zip (`screen-imhere-reference.jsx` re-extracted, registry 1.4.49, `showup-proof-rules.md`). Everything not named here stays exactly as in the Date 03 description.

---

**1 · Approximate location → a new "Precise location is off" sheet (frame A)**

You're right: with Precise off, the 50 m check can never pass, and "Move closer" is wrong. We don't try to make approximate location work — it can't prove anyone is at the meeting point.

- **Check first:** before the distance check, read whether the phone has precise location (iOS `accuracyAuthorization == .reducedAccuracy`; Android: only coarse location granted). If it doesn't → frame A. No server call for the distance.
- **Frame A — `ImHereErrorSheet kind="approx"`:**
  - title `Precise location is off`
  - body `I'm here needs your precise location to check you're at {place}. Turn it on for Show Up, or show your code instead.`
  - primary `Open settings` → the app's page in Settings (iOS) / the app's settings page (Android). Back in the app, the person taps I'm here again.
  - secondary `Show your code instead` (or `Scan {name}'s code` when {name} is already here) · `Not now`
- **Low accuracy with Precise on:** if the reported accuracy is worse than **100 m** (`horizontalAccuracy` / `accuracy`), show the existing **"We couldn't find your location"** sheet — never "too far". Send the accuracy to the server with the position; the server applies the same 100 m rule.
- **No one-time "precise just this once" prompt** for now (decided 13 Dec) — the sheet is enough.
- **Prevention (Profile 12 / Search 04 location step, frame C):** a fourth benefit row — icon `shield-check`, title `Tap I'm here at the meeting point`, line `Keep Precise on — you'll need it to tap I'm here at your date.` Check it still fits at 375 × 667 without scrolling (the radar shrinks, per the layout rule).

**2 · Permission texts (approved)**

- **Camera** (`NSCameraUsageDescription`): `Show Up uses the camera for your profile photos and video, and to scan your date's code at the meeting point.`
- **Location** (`NSLocationWhenInUseUsageDescription`): `Show Up uses your location to suggest a meeting point and to confirm you're there when you tap I'm here.` (Frame D shows it in the mock.)
- If the 10-second video records sound, please send me the current **microphone** text so I can check it too.
- Android has no purpose strings; the in-app location step (frame C) does that job.

**3 · The "{name} is here" card after the window (frame B)**

- **Until meet + 30:** unchanged — `I'm here` (main) · `Scan {name}'s code`.
- **From meet + 30** (the I'm here window is closed): `I'm here` is **gone** — never a button that does nothing. The card shows the line `The I'm here window has closed. If {name} is with you, scan {name}'s code.`, then `Scan {name}'s code` in the I'm here button's place and style (filled), then `Open chat` (secondary). A scan still works until the date ends and counts as the scanner's own I'm here.
- **At meet + 2 h** there is **no card state**: the date closes automatically and the Date screen is replaced by Date 09's outcome screen. If the app is open at that moment, switch on the next update / foreground. The server refuses any I'm here or scan on a closed date.
- Re-evaluate the card when the clock passes meet + 30 while the screen is open.

---

**Acceptance criteria (added)**
- [ ] With Precise off, tapping I'm here shows frame A — never "too far"; `Open settings` opens the app's settings page
- [ ] With Precise on and accuracy worse than 100 m, the "We couldn't find your location" sheet shows; the server refuses the same case
- [ ] The location step shows the fourth row and still fits 375 × 667 without scrolling
- [ ] Camera and location purpose texts match the strings above exactly
- [ ] From meet + 30 the {name}-is-here card has no I'm here button; `Scan {name}'s code` opens the scanner and a valid scan confirms both
- [ ] At meet + 2 h the Date screen is replaced by Date 09's outcome without a reload by the user
- [ ] **Evidence:** frames A–C at 375 × 667 and 390 × 844; one recording of Precise off → frame A → Open settings → Precise on → I'm here succeeds

**Tracking** — registry **1.4.48 → 1.4.49**: `arrival_check_failed.reason` (§53) gains **`approximate`** (frame A). Accuracy worse than 100 m sends `no_fix`. No new events.
