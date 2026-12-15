# Date 01 update (SHOWUP-212) — design and rulings

Jira SHOWUP-212, "[Date 01] Date screen — update for the proof rework" (Philipp, 8 Dec 2026; no comments as of
12 Dec 2026). Its description is the attachment's `01-date-screen-update-ticket.md`, copied verbatim to
`design_handoff_showup/date/tickets/01-date-screen-update.md`. Numbers: `design_handoff_showup/date/screen-date-reference.jsx`
(the 8 Dec re-extract replaces the 2 Nov file). Rules: `design_handoff_showup/showup-proof-rules.md` §2, §3, §4, §6, §7.
Spec sheet: `design_handoff_showup/date/spec-sheets/01-date-screen-update.png` (frames A, B, G, J, H, I, D; callouts
①–⑩; violet = another story's UI).

**Order of authority** (the ticket's): reference wins on numbers · ticket wins on behaviour, scope and copy · PNG wins on
nothing · `showup-proof-rules.md` wins on whether a date counts or is confirmed. Where the ticket's acceptance criteria
and its "not ours / slot" notes disagree, the acceptance criteria are built (Esma, 3 Nov 2026).

Branch `feat/date-01-update-212`, stacked on `fix/211-audit-round1` (PR #206: both touch `DevDateDemo`, `DevMenu` and
`ImHereBar`). The PR targets `development` once #206 is merged, `fix/211-audit-round1` until then.

## What changes (the ticket's five, plus its retirements)

1. **Footer** — already Date 03's (`FooterSlot` swaps `ImHereBar` / `DateStatusBar` on `imHere.state`, built in
   SHOWUP-211). Verified, not rebuilt: no Check-in bar, no End date link under the I'm here bar, no `checkedIn` swap.
2. **Locked Coordinate card** — one full-width `Change meet time` pill under `Request to change the meet time.`;
   the Change location tile is gone.
3. **The red link** — `Cancel my date`, with the new visibility, and its quiet lines.
4. **Show-up pill** — `●●●●○ 4/5 ⓘ` / `New ⓘ` on the intent card and in About, replacing `N dates attended`.
5. **How the date works** — rows 1, 2 and 4 rewritten.
6. Time + place label `Your meeting point:`; the call-off slot (J).

## Rulings

**R1 Handoff sync.** Copy into the repo: the ticket (as above), the reference (replacing the old file; git keeps the
history), the spec sheet PNG. Tracking: take the export's definitions of `enums.json` (registry 1.4.44 → **1.4.45**) and
`events.json` (taxonomy 1.4.38 → **1.4.39**) but **keep the repo's build-status fields** (`implemented`,
`backend_status`, `code_delta`) — the export resets them (the 197/198 sync trap). Stamp `FIELD_REGISTRY_VERSION`
**1.4.45** on the server (`src/modules/analytics/registry/sensitivity.ts` + its `enums.json` copy) and both apps
(`ProfileAnalytics.kt` / `.swift`), with every test that pins the number. `event_count` stays 305.

**R2 The pill (①).** Kit `Button` `variant="soft" size="md" fullWidth` + `border: 1.5px solid rgba(129,42,236,0.35)`,
`marginTop: 14`, leading `clock` 18 / stroke 2, label `Change meet time` (15 / 700, violet `#812AEC` on raised
`#F7F2FA`, height 48, gap 8, pill radius, press scale 0.98 over 180 ms on the brand curve). The app's `PrimaryButton`
gains a `Soft` variant and an optional border (CLAUDE.md: add a variant, never a second button), on both platforms.
Over it, the line `Request to change the meet time.` (13.5 / 1.4 muted, `text-wrap: pretty`, 4 below the
`Messaging available …` line). The old two-tile grid (`ChangeTiles`) is deleted.

**R3 When the pill shows (②).** Only in state A (locked, nothing hoisted), and only while the server's new
`changeAllowed` is true **and** the device clock is before `meetAt − 0:45` (so it hides in place). `changeAllowed` =
now < meet − 0:45 **and** neither person has a stored I'm here **and** `change.slots` is not empty. Hidden → the line
above it is hidden too. In B and C neither shows (the chat's chip does the job). A server before Date 05 (no `change`
block) sends `changeAllowed: false`. Tap → Date 05's existing time picker, entry `coordinate_tile`, and
`action_chip_used {reason: change_time, surface: coordinate_card}` — the existing tile path with the place branch
removed. Nothing on the Date screen can send `change_place`.

**R4 `Your meeting point:`** replaces `Meeting place:` on the time + place card. The Copy action's clipboard label
(`DateHandoffs`) follows: `Your meeting point` (proof rules §11 term). Date 05's own place strings (`ChangeCopy`) are
Date 05's update, not this story's.

**R5 How the date works (⑥).** Rows exactly as the ticket's *Copy*:
`Meet at {place} at {time}` / `Halfway between you.` · `Tap I'm here at the meeting point` /
`From {meet − 10} to {meet + 30}.` · `30 minutes, no pressure` / `Stay if you're vibing, leave with a smile.` ·
`End the date in the app when you’re done` / `Tap End date when your date is over.` Row 2's times are the payload's
`imHere.opensAt` / `imHere.closesAt` (Date 03's window, already meet − 10 / meet + 30 of the latest agreed time) in
`HH:mm` 24 h — one source with the I'm here bar. Card values unchanged (title Lora 700 / 18, rows gap 14, tile 32 r10
blush, icon 16 / 2.2 orange, title 15 / 700, sub 13 / 1.4 muted, 2 below). The reference's typographic ’ in row 4.

**R6 The link (⑦).** `Cancel my date`, danger 13 / 600, padding 10 0, centred, at the end of the scroll (24 above,
80 below — unchanged). Shown iff `endsEnabled` **and** the viewer's own I'm here is not stored (being confirmed by
{name} counts) **and** `cancelLinkGone` is false. **Tap: Date 07's Cancel my date sheet, which is not built (SHOWUP-214
is To Do).** The old penalty-guard sheet (`CancelDateConfirmSheet` of SHOWUP-198) is no longer opened from this link
(the AC: "opens Date 07's sheet — not the old penalty guard"). Until SHOWUP-214 ships, the link is drawn and its tap
does nothing (Esma's 3 Nov rule: controls whose destinations belong to later tickets are drawn per the AC and do
nothing until those tickets hook them up). The 198 code stays for Date 07 to rewrite; its dev frames stay.
**Reported to Esma: until Date 07 ships, nobody can cancel a date from the app.**

**R7 Link gone for good (⑧).** The server's date payload gains `cancelLinkGone: boolean` and
`cancelLinkGoneCause: 'cant_make_it' | 'suggested_time' | null`:
- `suggested_time` — a `date_change_suggestions` row on this date with `sender_id` = viewer and `kind = 'time'`, any
  status (pending, agreed, replaced, expired). Covers the Date screen, the chat and the cancel sheet (all write that
  table). A place suggestion does not count (the ticket says "another time"). A suggestion **from {name}** never counts.
- `cant_make_it` — a `date_chat_messages` row on this date with `sender_id` = viewer and `reason = 'cant_make_it'`.
- Both → `cant_make_it` (the reference checks `cancelGone` first). A plain message (any other reason, or none) never
  counts.
Read from the server on every open, so it survives a reinstall and a second device. The server's cancel endpoint is not
changed here (the call-off card's own Cancel my date path is Date 07/11's).

**R8 Quiet line.** In the link's place when the link is gone (and `endsEnabled`, own I'm here not stored): `p` 12.5 /
1.5, `--liq-fg-muted` (Esma, 13 Dec 2026: the ticket draws `--liq-fg-subtle`, 3.03:1 on cream, under WCAG AA 4.5:1 at 12.5 px; muted is 5.03:1), centred, `max-width: 320` (centred box), padding 10 28 0, `text-wrap: pretty`.
- `cant_make_it` (I): `You told {name} you can't make it today. To end the date, call it off together in the chat.`
- `suggested_time` (H), chat open (state B or C): `You suggested another time. If you can't make it after all, call it off together in the chat.`
- `suggested_time`, chat not open (state A): `You suggested another time. If you can't make it after all, call it off together in the chat once it opens at {meet − 1:30}.` — `{meet − 1:30}` is `unlockAt` in `HH:mm`.
After the viewer's own I'm here neither the link nor a line shows (G).

**R9 Show-up pill (④).** The reference's `ShowUpCount({count, of, size})` from `components/shared.jsx`, soft variant:
- `New` when the person has no counted date: bg `rgba(129,42,236,0.10)`, fg `#812AEC`, `sparkles` icon (fs + 1,
  stroke 2.2), `New`.
- Otherwise bg `rgba(0,171,85,0.10)`, fg `#0A7A47` (`showUpTone(100)`, always the good tone): one dot per counted date
  (`total = min(5, counted)`), filled `min(confirmed, total)`, dot 7 (xs: 6), gap 3, `currentColor` at opacity 1 /
  0.25; then `<800>{filled}</800>/{total}`.
- Then `info` (fs + 2, stroke 2.1, opacity 0.7, margin-left 1). Text Manrope 700, line-height 1, nowrap, gap 6.
- Sizes: `sm` (intent card) fs 12, pad 7 11 7 12 · `xs` (About) fs 11, pad 4 8 4 9.
- Accessibility: `{filled} of {total} dates confirmed` / `New`. The ⓘ opens `ShowUpInfoSheet` — **Search 01's, not
  built and not ticketed**. Until it exists the pill is not a button (no button role, no tap); it is drawn exactly as the
  reference.
It is a new composable/view beside the existing one (`ShowUpCount(record: ShowUpRecord, size:)` over a
`ShowUpRecord(confirmed, counted)` value), in the design system file. **Search's screens keep the as-built
`N dates attended`** (Search 01's story owns them); the read-only profile opened from About is Search's and is not
changed here. **Reported to Esma.**

**R10 The show-up record (server).** The payload's `match.showUp: { confirmed: int, counted: int }` (`counted` ≤ 5) is
the other person's last 5 counted dates (proof rules §2, §8), newest meet time first. Pure rule per person P per finished
date (status not `confirmed`):
- **A fact stands:** P has a `date_im_here` row (any method) → counts, confirmed.
- Otherwise by status: `cancelled` → counts, not confirmed, iff `cancelled_by_id = P` (the canceller); the other does
  not count. `ended_in_chat` (called off in the chat) → does not count. `ended`, `timed_out` → counts, not confirmed.
  Legacy `completed`, `no_show_reported`, `disputed` → counts; confirmed iff P's `a/b_confirmed_happened`.
- Account blocked / deleted (§8 "does not count") has no stored marker yet (the deletion gap); not handled here —
  **reported**.
Exported for Search 01 / Matching to reuse (Reliability, the Premium filter). `attendedCount` stays on the DTO for its
existing readers; the Date screen stops reading it.

**R11 `changeAllowed`** — R3's three conditions, computed in `toActiveDate` from the change block and the I'm here
block. Required boolean on the payload.

**R12 Call-off slot (⑨, J).** The payload gains an optional `callOff: { sentAt, deadline } | null` — **Date 11 fills
it; until SHOWUP-215 the server never sends it** (documented on the DTO). When present it is hoisted into the
Coordinate slot above the time + place card. Slot precedence (the reference's): the other person's I'm here (N) >
call-off > the match's change request > an unread message. The card is the reference's `calloff` branch of
`CoordinateModule`, orange tone, every value from the reference: 4 rail, avatar 46 with count badge 18 and the pulse
ring, name Lora 700 / 19, tag `Call it off?`, sub `needs your answer · {sentAt}`, panel (calendar 17 / 2.2) with
`{name} can't make it today and asks to call the date off together. If you agree, it won't count for either of you, and your chat with {name} closes.`,
amber row `No answer by {deadline} counts as {name}'s cancel.`, buttons `Keep the date` (white, orange 1.5 border,
min-height 48, 15 / 700) and `Agree` (orange fill, check 17 / 2.6, CTA shadow) side by side, gap 8, 14 below. The
buttons do nothing until Date 11 (R6's rule). Drawn only while the chat is open (the server only sends it then).

**R13 Retired.** Delete: the second tile and `ChangeTiles`; `COORD_CHANGE_LINE` old text; `MEETING_PLACE`;
`CANCEL_DATE` old text; `WORKS_MEET_SUB`, `WORKS_CHECK_IN*`, `WORKS_END*` old texts; the Date screen's reads of
`attendedCount`; the link's route into the 198 penalty guard. Verify gone (built away in 211): the Check-in bar, its
End date link, the `checkedIn` footer swap, any `arrival_check_in` cause (server and apps).

**R14 Tracking.** No new events. `date_screen_viewed.checked_in` = the viewer's own I'm here (already
`date.youHere`; test pins it true after being confirmed by {name}). `coordinate_unlocked.cause` is only ever `time`
(server; a checker asserts `arrival_check_in` appears in no emitter). The pill sends `action_chip_used {reason:
change_time, surface: coordinate_card}`; no `change_place` from this screen.

**R15 Motion.** The reference adds no animation: the A → B swap, the footer swap and the link → line swap are in place
with no layout jump, no fade, no toast. Kept: the pill's press (scale 0.98, 180 ms, brand curve), the Copy pill's
160 ms colour transition, the call-off avatar's pulse ring (1 → 2.6 scale, .55 → 0 by 70 %, 1.8 s; still and hidden
under reduced motion). No new motion is invented.

**R16 Dev frames.** `212A, 212B, 212G, 212J, 212H, 212I, 212D-end` on both apps, **live** on `DevDateDemo` (every
button walks on; no picture-only frames — Esma reported that trap three times). Kit clocks: A 15:55 · B 18:56 window
open · G 18:56 own I'm here · J 17:42 call-off at 17:39, deadline 19:00 · H 15:55 own pending time 19:30 · I 17:42
cant-make-it sent · D 15:55 scrolled to the end. The demo server carries `changeAllowed`, `cancelLinkGone(+cause)`,
`match.showUp {4, 5}` and `callOff`. A dev action makes Leonie agree to the viewer's pending time (for the recording).

**R17 Evidence and audits.** Android `-Pevidence` shots of A, B, G, J, H, I at 390 × 844 and D full-page at 375 × 667,
390 × 844, 430 × 932 (nine) into `Downloads/SHOWUP-212-evidence/android`; iOS the same from the CI `ios-evidence`
artifact. `audit/PIXEL-212.md` + `audit/pixel-212/` (the 211 harness): the reference rendered in Chrome against
Robolectric probes of the changed surfaces (locked card with the pill, time + place card, How the date works, the
pill sm / xs / New, the link, both quiet lines, the call-off card) — every box within 1 dp, every first baseline within
0.5 dp, every colour within 2 per channel, `compare.py` exit 0. Fit at 17 sizes × font scales; 44 touch floor on the
pill (48 drawn), the link (drawn small, 44 laid over) and the call-off buttons. One screen recording on the emulator:
suggest a time from A → quiet line → Leonie agrees (dev action) → link stays gone.
