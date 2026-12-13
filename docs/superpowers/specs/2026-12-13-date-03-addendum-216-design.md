# Date 03 addendum 1 (SHOWUP-216) — design and rulings

Jira SHOWUP-216 (Philipp, 13 Dec 2026, linked to SHOWUP-211): the Date 03 description with an "Addendum 1 — 13 Dec 2026"
section, and one comment with the full addendum (= the attachment's `03-addendum-1-comment.md`). Spec sheet
`03-addendum-1-spec-sheet.png` (frames A–D, callouts ①–⑧; violet = another story's screen). Reference: the re-extracted
`screen-imhere-reference.jsx` (ADDENDUM 1 header). Rules: `showup-proof-rules.md` §4 (approximate location line added).
Order of authority as Date 03: reference wins on numbers · ticket (description + addendum comment) wins on behaviour and
copy · PNG wins on nothing · proof rules win on whether a date counts.

Branch `feat/date-03-addendum-216`, stacked on `feat/date-01-update-212` (both touch the Date screen's hoisted card and the
I'm here model); own draft PR, base `feat/date-01-update-212` until 212 merges.

## Rulings

**A1 Handoff + tracking.** Sync: ticket (the addendum section), `03-addendum-1-comment.md`, the reference, proof rules, the
addendum sheet. Tracking: take the export's definitions (registry 1.4.45 → **1.4.49**, taxonomy 1.4.39 → **1.4.42**; the
in-between versions carry Date 06/07/11 vocabulary — definitions only, harmless) and KEEP the repo's build-status fields.
Stamps 1.4.49 on server + both apps + pinned tests/checkers. §53 `arrival_check_failed.reason` gains `approximate`.

**A2 Precise location off (frame A).** Checked BEFORE any fix read or server call, on every I'm here tap (all entries:
bar, N card, chat chip, report). Android: approximate = `ACCESS_FINE_LOCATION` not granted while `ACCESS_COARSE_LOCATION`
is. iOS: `CLLocationManager().accuracyAuthorization == .reducedAccuracy`. Read through a small platform interface
(`PreciseLocation`) that is ALWAYS the real OS reader — never faked by the dev demo — so the recording can toggle it.
Shows `ImHereErrorSheet kind = approx`: map-pin icon, title `Precise location is off`, body `I'm here needs your precise
location to check you're at {place}. Turn it on for Show Up, or show your code instead.`, primary `Open settings`
(PROOF_BTN.primary — the sunset pill, in Try again's place), secondary `Show your code instead` (or `Scan {name}'s code`
when {name} is already here — the existing E/G rule), `Not now`. Open settings → Android `ACTION_APPLICATION_DETAILS_SETTINGS`
for the package; iOS `UIApplication.openSettingsURLString`. The sheet closes on Open settings; back in the app the person
taps I'm here again (no auto-retry). Fires `arrival_check_failed {reason: approximate}`.

**A3 Low accuracy with Precise on.** A fix whose reported accuracy is worse than **100 m** → the existing E sheet ("We
couldn't find your location"), never G; `arrival_check_failed.reason = no_fix`; no server call. Server: the same rule —
`accuracyM > 100` → 409 `inaccurate` (new `ImHereRefusal`), nothing stored; the apps map `inaccurate` to E / `no_fix`. The
100 m constant lives once per codebase (server `ACCURACY_LIMIT_METRES = 100`; each app the same name).

**A4 The {name}-is-here card after meet + 30 (frame B, `hereClosed`).** When the window is closed (`now ≥ imHere.closesAt`,
re-evaluated on the screen's clock tick so it flips in place) and the viewer has no I'm here: no `I'm here` button; the
line `The I'm here window has closed. If {name} is with you, scan {name}'s code.` (12.5 / 1.45 muted, margin 0 2,
`text-wrap: pretty`), then `Scan {name}'s code` filled (the I'm here button's place and style: orange fill, CTA shadow,
min-height 48, camera 18 / 2.2, 15 / 700), then `Open chat` (white, 1.5 orange border, min-height 46, message-circle
17 / 2.2, 14.5 / 700), column gap 8, 14 below the panel. Scan opens the scanner; a valid scan counts as the scanner's own I'm
here (server already allows scans until the date ends). Until meet + 30: unchanged. At meet + 2 h no card state: Date 09
replaces the screen on the next read/foreground (verify the existing route; no new UI).

**A5 Permission texts (iOS Info.plist).** `NSCameraUsageDescription` = `Show Up uses the camera for your profile photos and
video, and to scan your date's code at the meeting point.`; `NSLocationWhenInUseUsageDescription` = `Show Up uses your
location to suggest a meeting point and to confirm you're there when you tap I'm here.` — typographic apostrophes as all
product copy; `audit/verify-profile.py` (which quotes the old SHOWUP-165 location string) follows the new one, reading
SHOWUP-216 as the newer authority. Microphone text unchanged; its current wording is reported to Esma for Philipp.

**A6 Location step fourth row (frame C — Profile 12 / Search 04, copy change only).** Icon `shield-check`, title `Tap I'm
here at the meeting point`, line `Keep Precise on — you'll need it to tap I'm here at your date.`, same row style as the
three existing rows, after them. Must still fit 375 × 667 without scrolling: the radar (illustration) shrinks, never the
type (CLAUDE.md layout rule). Fit sweep at 17 sizes, both apps.

**A7 Out of scope.** The reference's `DateStatusBar endFrom` (End date disabled `From {meet}`) is Date 06's (SHOWUP-213).

**A8 Evidence.** Frames A–C at 375 × 667 and 390 × 844 (both apps; iOS from CI) + one emulator recording: Precise off → tap
I'm here → frame A → Open settings → turn Precise on → back → I'm here succeeds. Pixel audit of sheet A, card B and the new
location row against the reference (the 212 harness), gate exit 0, mutation-proven.
