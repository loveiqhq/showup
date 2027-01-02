> ⚠ **Reissued 8 Dec 2026 — proof rework.** 07a was rebuilt on facts instead of claims. Read in this order: **`../showup-proof-rules.md`** (the rules — they win over every ticket on whether a date counts) → **`tickets/00-epic.md`** (the reissued epic: what changed, every ending, the stories) → the story you're building. **Retired:** `tickets/03-arrival-checkin.md` → replaced by **`tickets/03-im-here.md`** (reference `screen-imhere-reference.jsx`, sheet `spec-sheets/03-im-here.png`). Everything below this note describes the 17 Nov build and is being replaced story by story; where it disagrees with the rules or a reissued story, it is out of date.

# Date — 07a Match & date confirmation

```
date/
  screen-date-reference.jsx   ← Date 01: the Date screen (ScreenMatchCoord). Read values from here.
  screen-chat-reference.jsx   ← Date 02: tutorial, chat, cancel guide, End the date, outcome screens
  screen-checkin-reference.jsx ← Date 03: Check-in bar, guard, done + Undo, gate, arrival card
  screen-change-reference.jsx ← Date 05: time + place pickers, suggestion card, request card, expiry
  screen-chat-update-reference.jsx ← Date 02 update (SHOWUP-220): chip rule, cancel guide in two versions, I arrived window; read over screen-chat-reference.jsx
  screen-change-update-reference.jsx ← Date 05 update (SHOWUP-221): time only, Keep the original, meet − 0:45; replaces screen-change-reference.jsx
  screen-end-report-reference.jsx ← Date 06 (rebuild, 9 Dec 2026): End date on the status bar, Did you meet {name}?, Report a problem, shared no-show + uncomfortable steps
  screen-cancel-my-date-reference.jsx ← Date 07 (rebuild, 10 Dec 2026): Cancel my date sheet, the required message, ProofOutcome (F · G · H)
  screen-partner-end-reference.jsx ← Date 08: the three screens B gets when A ends the date
  screen-match-mate-reference.jsx ← Date 10: MatchMateCard + the per-person deck
  screen-auto-closed-reference.jsx ← Date 09 (rebuild, SHOWUP-218): closed at meet + 2 h, five cases on ProofOutcome
  screen-account-gone-reference.jsx ← Date 12 (SHOWUP-219): the other account is gone, three cases on ProofOutcome + the refusal alert
  tickets/00-epic.md          ← flow shape, built-once inventory, flow-level rules
  tickets/01-date-screen.md   ← scope, copy strings, AC, tracking
  tickets/02-coordinate-chat.md
  tickets/02-chat-update.md   ← SHOWUP-220, wins over 02
  tickets/03-arrival-checkin.md
  tickets/05-change-time-place.md
  tickets/05-change-update.md ← SHOWUP-221, wins over 05
  tickets/06-end-report.md
  tickets/07-cancel-my-date.md
  tickets/08-partner-end.md
  tickets/09-closed-at-meet-plus-2h.md
  tickets/10-match-mate.md
  tickets/12-account-gone.md
  tickets/2026-12-30-copy-and-additions.md ← Philipp's comments on 212, 216, 220, 221, wins over all of the above
  tickets/2027-01-02-copy-and-addendum-2.md ← Philipp's 2 Jan changes on 211, 216, 220, 221, wins over the 30 Dec file
  spec-sheets/01-date-screen.png
  spec-sheets/02-coordinate-chat.png
  spec-sheets/03-arrival-checkin.png
  spec-sheets/05-change-time-place.png
  spec-sheets/06-end-report.png
  spec-sheets/07-cancel-my-date.png
  spec-sheets/08-partner-end.png
  spec-sheets/10-match-mate.png
  07a-decisions.md            ← check-in, time/place changes, auto-switch, retention (2 Nov 2026)
  ice-breakers.md             ← Date 10: the ice-breaker list, readable — edit wording here
  ice-breakers.json           ← Date 10: the same list as the backend seed
```

Kit source: `ui_kits/show-up/screens-date-chat.jsx`, `screens-date-change.jsx`, `screens-date.jsx` · section **07a · Match & date confirmation – including Chat**.

| # | Ticket | Screens | Status |
|---|---|---|---|
| 01 | Date screen | A locked (+ change tiles, reissued 5 Nov) · B available · C unread · D full scroll · E load failed · F read-only profile (9 Nov) | ticketed — not built |
| 02 | Coordinate chat | A tutorial · B start · C thread · D cancel guide · E End the date card · F sheet · G you ended · H match sees · I load failed · J send failed · K end failed (9 Nov) | ticketed — not built (5 Nov 2026) |
| 03 | Arrival check-in (+ 04) | A before · B guard · C no location fix · D checked in + Undo · E after Close · F chat chip · G location gate (consumed) · H match sees | ticketed — not built (6 Nov 2026) |
| 04 | ~~Match notified~~ | folded into 03 | — |
| 05 | Change meet time and place | A time picker · B place picker · C sent · D yours waiting · E request, chat open · F answering · G agreed · H expired · I locked tiles · J request, chat locked · K suggest failed · L agree failed · M places failed · N no place found | ticketed — not built (10 Nov 2026) |
| 06 | End date and report a problem | A End Date bar · B How did it go? · C we met · D check in first (consumed) · E/F not here yet, before / after meet time · G thanks for waiting · H report · I not comfortable · J end failed | ticketed — not built (10 Nov 2026) |
| 07 | Cancel this date | A link · B guard, chat locked · C chat open · D after a change request · E cancel failed · F after check-in, no link · G canceller → flow 10 (consumed) · H match sees | ticketed — not built (16 Nov 2026) |
| 08 | What the other side sees | you didn't show up (claim) · ended (uncomfortable) · ended (We met) · + flow 10 claim headline `rating-claimed-noshow` | written 17 Nov 2026 · `tickets/08-partner-end.md` |
| 09 | Closed at meet + 2 h | A met · B both tapped · C only you · D only the other · E nobody | rebuilt, SHOWUP-218 · `tickets/09-closed-at-meet-plus-2h.md` |
| 10 | Match Mate | **MVP = Ice breakers only** (17 Nov 2026) — backend list, one at a time on the Date screen. Topics (AI) and Quick games → backlog · safety tips and "if it's awkward" dropped (not backlog) | written 17 Nov 2026 · `tickets/10-match-mate.md` |
| 12 | Account gone during the date | A before the meet time · B you had tapped · C you had not · delete refused while a date is on | SHOWUP-219 · `tickets/12-account-gone.md` |
| 00 | Epic | — | written 2 Nov 2026 · `tickets/00-epic.md` |

Order: 01 → 02 → 03 and 05 in parallel → 06, 07, 08 → 09.

## Flow rules (every 07a ticket inherits these)

1. **No second date while one is active.** Search, Likes and Instant are disabled from the match until the date ends; Settings stays open.
2. **The latest agreed time and place drive everything** — the screen, the unlock (meet − 1:30, or earlier on the first committed check-in), the check-in comparison (150 m radius each), the +2 h switch. A pending suggestion moves nothing.
3. **UI says "Check-in"; tickets and tracking say "arrival check-in"** — kept apart from the 48hrs Check-In.
4. **No Show-up percentage.** `ShowUpCount` everywhere on 07a screens.
6. **Only what matches is shown** — intent only when both motivations are equal, shared vibes only.
5. **Show-up Rate resolution** (one-sided reports, "I was there" claims, chat evidence) is designed with flow 10, not here. 07a only stores the data.

## Decided 2 Nov 2026 — Date 01

- Footer = Check-in bar until check-in, then End Date bar. Kit artboards corrected (they showed End Date before check-in).
- `ShowUpCount` replaces the 94% pill on the intent card and in About {name}.
- Round 3: `End date` link under the Check-in bar (wrap-up sheet, not cancel) · no timer, "How the date works" rewritten · After the date removed · Order Ride hidden · no progress bar on the locked card · Match Mate → Date 10.
- Tracking: §11 `date_screen` / `Date - Date screen`, §38 `date_quick_action`, `date_quick_action_tapped` NEW, `date_screen_viewed` respecified — registry 1.4.32 / taxonomy 1.4.25.

## Decided 5 Nov 2026 — Date 02 + Date 01 reissue

- Date 01 reissued: the locked Coordinate card carries **Change meet time · Change location** tiles (built in 01, open the Date 05 pickers, hidden until 05 ships). Sheet re-exported; AC rewritten in place.
- Date 02: tutorial has 2 steps · chips always a 2-column grid, full labels · "I can't make it today" = guide, field locked until Got it, no prefill · **End the date only after a cant_make_it message**, either side · ending in the chat = no review, both search again · no move to another day in the app.
- Tracking: family L respecified, 3 NEW events, 3 retired, §11 ×3, §39 `chat_entry`, §40 `chat_reason` — registry 1.4.33 / taxonomy 1.4.26.

## Decided 16 Nov 2026 — Date 03 build questions

- Push copy: temporary strings in the ticket; all pushes are finalised together after the main flows.
- Check-in not saved (location read, no connection) → own message, Try again, no cap (kit: Check-in · 2c, frame C2).
- Location gate on the Date screen: Search 04's two events with `screen_id: date_location_gate` (registry 1.4.38 / taxonomy 1.4.31).
- Approximate location is accepted and stored with its accuracy. **Flow 10 backlog:** treat a low-accuracy check-in as unconfirmed; the review answers decide.
- **A committed check-in opens the chat for both**, even before meet − 1:30; it never locks again. So the arrival card's `Open chat` always works. Updated in Date 01, 02, 03, 06, 07 and the epic; `coordinate_unlocked` gains `cause`.

## Decided 6 Nov 2026 — Date 03

- Date 04 folded into 03. No time window on the Check-in bar. No location fix → nothing stored, Try again (kit: Check-in · 2b).
- **Undo check-in** under Close on the done sheet, only there: deletes the record, back to the Check-in bar on the Date screen. The match is notified on Close, never on Yes.
- Tracking: `arrival_confirm_shown` · `arrival_undone` NEW, `arrival_confirm_submitted` · `arrival_confirmed` respecified, §41 `arrival_entry` — registry 1.4.34 / taxonomy 1.4.27.

## Decided 9 Nov 2026 — Date 01 build questions

- Load failed: `Couldn't load your date. Check your connection and try again.` · `Try again`. Profile back pill `Your date`. Calendar: no access request on iOS 17+; iOS 16 string `Show Up only adds your date to your calendar. It never reads your events.`
- Confirmed: no Likes count while a date is active · whole km via Search's formatter · icons only where drawn · Directions to the default maps app · footer bars come from 03 / 06, not the reference.
- Description updated in place; change list in `tickets/01-date-screen-update-2-comment.md`. Tracking unchanged. Kit + sheet updated: frames E (load failed) and F (read-only profile), callouts ⑲ ⑳.

## Decided 9 Nov 2026 — Date 02 build questions

- Errors: chat load (I, replaces the thread), send (J, stays in thread, tap the line to resend), End date (K, inside the sheet, retries; not ended until the server confirms).
- Dock chips 38 high, 44 tap area (3 px slop into the 6 px gap), iOS and Android — was 36.
- Cancel guide AC at default text size; larger sizes scroll to the guide's top. Chat header capped at 165 %. Change chips hidden until Date 05.
- Description updated in place; change list in `tickets/02-coordinate-chat-update-comment.md`. Tracking unchanged (one rule: failures fire nothing new). Kit + sheet re-exported.

## Decided 10 Nov 2026 — Date 05

- Ticket written from the 2–5 Nov decisions; no new design decision. Written down: **no Decline and no Withdraw** — the answers are I agree, Suggest another, or nothing (expires).
- Date 05 **un-hides** the locked card's change tiles (Date 01) and the two change chips (Date 02).
- Kit: the `change-main-*`, `change-request-*` and `change-early-*` artboards now pass `checkInFlow` — they showed the End Date bar before check-in.
- Google Places attribution overrides the sheet for callout ④ only.
- Tracking: `change_picker_opened` · `change_picker_dismissed` · `change_suggested` · `change_agreed` · `change_expired` NEW (family K), §42 `change_entry` NEW — registry 1.4.35 / taxonomy 1.4.28. No §11 row (overlays).
- Settled the same day: tiles + change chips **hidden for both** from binding meet − 0:30, after either check-in, and (time only) with no later slot · two requests → one card, earlier deadline first · an open chat never re-locks · "nearby" = the binding place.
- Failure states drawn (kit Change · 16–19, sheet K–N): Suggest failed keeps the picker open · I agree failed = Date 02's red retry line · Places failed → Try again · empty search, no red. New kit pieces `ChangeError`, `ChangeRetryLine`.

## Decided 10 Nov 2026 — Date 06

- **One check-in gate** for *My date isn't showing up* (both sheets) and *I don't feel comfortable*. *We met* needs none. `useArrivedGate` has four entries now: Date screen · chat chip · Report · End date.
- **The no-show end unlocks at the binding meet time** — before: disabled, `You can end the date from {time}`. The 10 minutes are guidance, not measured.
- **One wait guidance** (`NoShowGuide` + `NoShowConfirm`) for both sheets. Copy: "Please give it at least 10 minutes" · `End date and review` · `Back`. "This is on them" removed — no verdict.
- **Head out now ends the date** → this user to flow 10, the match to Date 08 `date-ended-discomfort`; What happens next gains the review line. **Stay for now** stores an internal flag.
- ~~**No-show end, match checked in** → the match sees the neutral `date-closed-positive`~~ — superseded 17 Nov 2026: every no-show end → `you-no-showed`.
- **Parked:** *Something else* (with *I'm in danger*). **Deleted:** the End Date bar's "Date complete · Rate" variant.
- Tracking: family N respecified — `wrapup_opened` · `date_ended` · `problem_stay_flagged` NEW; `wrapup_outcome_selected` · `problem_report_opened` · `problem_category_selected` respecified (`waited` → `partner_no_show`); `wrapup_prompted` · `wrapup_confirmed` · `grace_period_*` · `no_penalty_exit_granted` RETIRED; §43 `date_end_reason` · §44 `problem_category` · §45 `end_entry` NEW, §41 gains `wrapup` — registry 1.4.36 / taxonomy 1.4.29.
- Kit: `End date · 1–7`, `Report a problem · 1–5` artboards.
- *17 Nov 2026:* copy fixed to sentence case — button `End date`, `End date and review` on C and G, `Tap End date when your date is finished.`; C's note now points to `Cancel this date` at the bottom of the Date screen (was "chat menu"). Kit, reference, sheet and ticket updated.

## Decided 16 Nov 2026 — Date 07

- Red link = no-show whatever the timing: −10 (placeholder), canceller → flow 10 `rating-you-noshow` → search; **no done sheet, no 24 h block**. Match → `ScreenPartnerCancelled`, rate untouched, no review, search.
- **Permanent pair block** after a red-link cancel, both directions (`matching-plan.md` rule 7). The link shows from the match until this user's check-in.
- Guard copy final ("her" stays, typo fixed, "by 10" from the rate config). Screen 4: "are paused" removed. No pause in MVP; account deletion blocked during a date (Settings, later).
- Tracking: `cancel_guard_shown` · `cancel_abandoned_at_guard` · `date_cancelled` respecified; `cancel_link_tapped` · `partner_cancellation_received` · `rematch_started` RETIRED; §46 `cancel_guard_exit` NEW, §42 `cancel_sheet`, §11 `date_partner_cancelled` — registry 1.4.37 / taxonomy 1.4.30.

## Decided 17 Nov 2026 — Date 10 Match Mate

- **Ice breakers only.** Topics (AI) and Quick games → backlog. Safety tips and "if it's awkward" dropped, not backlogged.
- One card in Date 01's slot, **always visible from the match on**. Eyebrow `Match Mate`, title `Ice breakers`, one question, one button `Next card` — no Skip, no Back, no intro line.
- Content: `ice-breakers.md` (40 questions), stored in the backend, random order. English for MVP; `text_de` added later, falls back to English.
- Instant Mode uses the same card (Instant itself may not be in MVP — not final).
- Tracking: click events only — `Next card` tapped, carrying the id of the question being left and how long it was shown. Long time on screen = the question was used; that answers "which are used most" without another event.
- Defaults taken for the ticket: reshuffle after the last question · each person their own order · no list → no card. `Next card` is Button md (48) — the old sm (36) was below the 44 tap minimum.
- Tracking: `ice_breaker_next_tapped` NEW; `match_mate_tab_opened` · `match_mate_item_used` RETIRED — taxonomy 1.4.33, registry 1.4.40 unchanged.
- Kit: `MatchMateCard` replaces the 3-tab card everywhere (Date screen, Instant live); `coord-announce-full-ice` / `-games` artboards removed.

## Decided 17 Nov 2026 — Date 09

⚠ *Superseded by SHOWUP-218 (`tickets/09-closed-at-meet-plus-2h.md`): five cases on `ProofOutcome`, each with its own rows and review.*

- **09 has a screen:** `date-timed-out`, Your date has ended · Proceed to review. Shown to **both**, same for 0 / 1 / 2 check-ins, no verdict → normal review. Fourth payload of Date 08's `PartnerEndedScreen`.
- First to the server wins (late end → this screen, no error) · a stored check-in with its done sheet open counts, match not notified · no last message · no warning before +2 h · push + review reminders → notifications pass.
- Tracking: `date_ended` respecified — §43 `timed_out` · §45 `auto_switch` · `checked_in_count` NEW (every end); §11 `date_timed_out` — registry 1.4.40 / taxonomy 1.4.32.


## Decided 18 Nov 2026 — flow 10 (review)

- **No tab during review and Show-up Rate** — only Settings. Same as 07a (flow rule 1); the kit now also disables Likes on the date and review screens.
- `rating-you-noshow` is reached **only** from the red-link cancel (scenario 4). Hint and "No message sent" copy rewritten for a cancel.
- Scenario 3, B → `rating-claimed-discomfort`: claim headline + respect line, normal review without *How was your time* and charms, plus optional *Tell us your side*. `rating-claimed-noshow` also gets *Tell us your side*.
- Answering **No** for yourself drops place, time, profile, vibe and charms. **Late or No** on either person asks the heads-up question for that person.
- `rating-unsafe` **parked** with *I'm in danger*.
- **18 Nov 2026 · review deadline:** none — a person who never sends the review never searches again. Flow 10 now has its own folder, `design_handoff_showup/review/` (epic + Review 01).
- **18 Nov 2026:** no discomfort row in the normal review — if it wasn't bad enough to report during the date, *don't want to see again* covers it. Review screens say Search reopens **after the review and the Show-up Rate screen**. `rating-uncomfortable` copy gender-neutral. Date 08 ticket, 07a table and reference now route B (scenario 3) to `rating-claimed-discomfort`.
- **Open:** what happens with the *your side* free text (no manual review capacity). Promises made before flow 11 decides (penalty, Premium week, suspension) — being reworded.
