# Date 10 — Match Mate, ice breakers on the Date screen: design

SHOWUP-201 (Date 10, Jira In Progress, Esma), requested 28 Nov 2026. Parent epic 07a. **Blocked by** Date 01 only:
the slot exists on both apps. Android has `DateScreen(matchMate = {})` at the slot. iOS has a `// ⑮ Match Mate` marker
in `DateScreen.swift`. Built after Date 09 (SHOWUP-200), because both move the tracking registry: 201 needs taxonomy
1.4.33, which carries 200's 1.4.32.

## 1. Sources and authority

- **Behaviour, scope and copy:** the Jira description (read 28 Nov; **no comments**), synced to
  `design_handoff_showup/date/tickets/10-match-mate.md` from `Show Up Design System (6).zip`.
- **Numbers:** `design_handoff_showup/date/screen-match-mate-reference.jsx` (`MatchMateCard`, `useIceBreakerDeck`).
- **Content:** `date/ice-breakers.json` (seed: 40 questions, `ib_001`–`ib_040`, all active, `text_de` null) and
  `date/ice-breakers.md` (the readable list).
- **Tracking:** taxonomy 1.4.33 / registry 1.4.40 (registry unchanged).
  - `events.json` gains `ice_breaker_next_tapped` and retires `match_mate_tab_opened` / `match_mate_item_used`.
  - Definitions come from the zip; the repo's build-status fields are carried over.
- **Order of authority:** reference wins on numbers, ticket on behaviour / scope / copy, PNG on nothing.
- **Also in the zip, outside 201:** Date 06's copy is now sentence case.
  - The bar line becomes `Tap End date when your date is finished.` (no dash).
  - C's CTA becomes `End date and review`.
  - Esma decided on 29 Nov ("use philipp's version"). PR #200 shipped it, along with the 06 ticket and reference.
    It is on staging via #201. This branch therefore syncs nothing of 06's.
- **Re-checked 29 Nov, at the start of the build:** the Jira description is unchanged, and Jira 201 has **no
  comments**.

## 2. Scope

**Built:**
- the `ice_breakers` table and its seed (R1);
- the read endpoint (R2);
- `MatchMateCard` on both apps (R4);
- the per-person deck (R3);
- the card mounted in Date 01's slot, and hidden when there is no list (R5);
- `ice_breaker_next_tapped` with foreground-only `seconds_shown` (R6);
- dev frames (R8) and evidence (R9).

**Not built:** an admin tool, German texts, Topics, Quick games, Instant's live screen, syncing between phones. Search
02's "Match Mate has topics, ice breakers, and quick games." also stays as it is; the ticket's Open item 3 assigns it
to the tutorial pass.

## 3. Rulings

- **R1 — Table and seed.**
  - Table `ice_breakers`: `id varchar PK` (`ib_001` …), `text_en text NOT NULL`, `text_de text NULL`,
    `active boolean NOT NULL DEFAULT true`, `created_at`.
  - Seeded by a migration that inserts the 40 rows from `ice-breakers.json`. The rows are written into the migration
    so it is reproducible and never reads a file at run time. `ON CONFLICT (id) DO NOTHING`.
  - Later edits are new migrations: retire with `active = false`; never delete a row, never reuse an id.
  - A test asserts that the migration's rows equal the JSON (ids, texts, active).
- **R2 — Read endpoint: `GET /ice-breakers`** (authenticated, same guard as `/me/date`).
  - It returns `{ items: [{ id, text }] }`: active rows only, ordered by id.
  - `text` is `text_de` when the user's `locale` is `de` and `text_de` is set; otherwise `text_en`.
  - It is a separate endpoint, not part of the date payload. The ticket allows either. A separate endpoint keeps
    `/me/date` (polled every 15 s) small, and the client caches the list per date.
  - OpenAPI is regenerated (both copies).
- **R3 — The deck: pure functions, persisted per date on the device.**
  - The state is `Deck(dateId, order: [id], pos)`. Its functions:
    - `shuffle(ids, avoidFirst, random)`: Fisher–Yates; if the first equals `avoidFirst`, swap it with the second.
    - `deckFor(saved, ids, dateId, random)` keeps `saved` only if it is for this date AND its order is exactly a
      permutation of `ids` (same set, same size). Otherwise it is a fresh shuffle at position 0.
    - `next(deck, ids, random)`: `pos + 1`, or at the end a reshuffle that avoids the question just shown, at
      position 0.
  - Persisted in one slot per device:
    - Android SharedPreferences, key `su.icebreakers`;
    - iOS `UserDefaults`, key `su.icebreakers`;
    - JSON `{dateId, order, pos}`, so a date's leftovers can never pile up.
  - Cleared when the date ends (every `routeEnded` path, and Date 07's cancel landing) and on sign-out.
  - A different date id resets it.
  - `random` is injected, so tests are deterministic.
- **R4 — `MatchMateCard`** (the reference's values):
  - **Card:** the shared `Card` primitive, padding 16.
  - **Eyebrow:** `Match Mate`, 11 / weight 800 / orange 500 / uppercase / letter-spacing 0.08 px. React numeric
    letter-spacing is px.
  - **Title:** `Ice breakers`, Lora 700 18, 2 below the eyebrow.
  - **Panel:** 12 below the title, padding 18, radius 16, `BlushWash` (`--su-grad-blush`).
  - **Question:** Lora italic 500 22, line-height 1.3, **min height 86**, pretty wrap. It is shown exactly as stored:
    no quotation marks, no truncation, and it grows past 3 lines.
  - **Button:** 16 below the question, `Next card`, `PrimaryButton` size md (48 high) sunset, with a trailing
    `ArrowRight` 14 / 2.4 (the reference's `stroke={2.4}`). It is left-aligned with intrinsic width; the reference is a flex row without full width.
  - **The swap is in place, with no animation. Esma decided this on 29 Nov ("Exactly the reference").** She was offered
    a 180 ms cross-fade and a slide + fade, and chose the reference as written:
    - the question text changes instantly;
    - the panel height steps (it does not ease) when a question passes 3 lines;
    - the only motion is the button's own press, which is the kit's `Button`: `transform: scale(0.98)` over 180 ms on
      the brand curve, the `PrimaryButton` press both apps already have.
    - Adding any transition to the question, the panel or the card is a spec violation.
- **R5 — Mounting and hiding.**
  - The host fetches the list when the Date screen binds a date. It is cached in memory for that date, with one fetch
    per date per app session; a later Date screen load retries after a failure.
  - No list (failed, empty, or no active rows) → the slot renders nothing, and the column's spacing closes up. That is
    tested: the Cancel link sits exactly where it sits with an empty slot.
  - The card shows from the match until the date ends, chat open or not, which is the Date 01 slot rule.
- **R6 — `ice_breaker_next_tapped`** on every tap, including the one that reshuffles. Its payload:
  - `date_id`;
  - `ice_breaker_id`: the question being left;
  - `seconds_shown`: whole seconds, floor.

  `seconds_shown` comes from a pure `ShownClock`, which starts when a question appears, pauses when the app goes to the
  background, resumes in the foreground, and resets on each new question. Android uses the process lifecycle
  (`ProcessLifecycleOwner`); iOS uses `scenePhase`.

  Never fired: `screen_viewed` for the card, any impression event, `match_mate_tab_opened`, `match_mate_item_used`.
  Never in a payload: the question text, the match's id.
- **R7 — Retired events.** If any code still names `match_mate_tab_opened` / `match_mate_item_used`, it is removed.
  Today only comments name `match_mate_*`. The parity checker pins their absence.
- **R8 — Dev frames.**
  - `201` (the Date screen scrolled to the card, the 40 seed questions);
  - `201-long` (the deck positioned on `ib_024`, the longest, at 375 × 667);
  - `201-three` (a 3-question test list, for the reshuffle recording);
  - `201-none` (the list fails, so no card).

  The demo store serves the seed list in memory; the real store calls `GET /ice-breakers` on a local server.
- **R9 — Evidence.**
  - Date screen scrolled to the card at 375 × 667, 390 × 844 and 430 × 932, plus 375 × 667 with `ib_024`, on both
    apps.
  - The recording (tap through to the reshuffle on 3 questions) is made on the emulator from frame `201-three`.

## 4. Copy (Jira, verbatim)

Eyebrow `Match Mate` · title `Ice breakers` · button `Next card` · the question is `text_en` (or `text_de`) exactly as
stored. Product terms: **Show Up · Match Mate**.

## 5. Review focus

1. Every active question appears exactly once per round; a reshuffle never puts the just-shown question first; a list of
   1 never crashes.
2. Reopening the Date screen and killing the app show the same question; a changed list starts a fresh shuffle; the
   order is cleared when the date ends.
3. No list → no card, and nothing else moves.
4. `seconds_shown` excludes background time; one event per tap with the id that was on screen.
5. `ib_024` at 375 × 667 grows the card; nothing is clipped.
