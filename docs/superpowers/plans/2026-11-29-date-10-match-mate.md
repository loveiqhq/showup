# Date 10 — Match Mate: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** One Match Mate card in Date 01's slot. It shows one ice-breaker question from a backend list, with a `Next card` button. Each person gets their own random order, kept on the device per date and reshuffled after the last question. With no list, no card is shown.

**Architecture:**
- **Server:** a seeded `ice_breakers` table and `GET /ice-breakers`, with the language fallback.
- **Each app:**
  - a small `IceBreakerStore` (the API, or the dev demo);
  - pure deck functions with a per-device store (one slot);
  - a foreground `ShownClock`;
  - a per-date `MatchMate` model;
  - `MatchMateCard`, mounted in the Date screen's slot.

**Tech Stack:** NestJS + TypeORM + Postgres (server); Kotlin / Compose + Robolectric (Android); SwiftUI + XCTest (iOS, CI only); Python checkers.

**Spec:** `docs/superpowers/specs/2026-11-29-date-10-match-mate-design.md` (R1–R9).

## Global Constraints

- **Workspace:** commit only on branch `feat/date-10-match-mate` and push every commit. Never commit `.semgrep/` or `.superpowers/`. Commit messages end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- **Copy:** the Jira ticket's, verbatim (`design_handoff_showup/date/tickets/10-match-mate.md`): `Match Mate`, `Ice breakers`, `Next card`. Questions are shown exactly as stored. Product terms: **Show Up · Match Mate**.
- **Numbers:** from `design_handoff_showup/date/screen-match-mate-reference.jsx` and spec R4, never from the PNG. React's numeric `letterSpacing` is px. Lora / Manrope use the CSS line box (memory: css-fidelity-rules).
- **Tokens, not literals:** `Orange` (orange 500), `BlushWash` / `Color.suGradBlush`, `ComponentSizes.controlHeightMedium` (48), `BrandIcon.ArrowRight`, the `Card` primitive. Touch floor 44. No emoji. Comments say why.
- **Privacy:** never log or track the question text, the match's id, coordinates, phone, code, token, email or name.
- **Both apps stay in parity:** Android first, iOS mirrors it.
- **Memory on this machine:**
  - Gradle:
    - run `./gradlew --stop` first, and close the emulator;
    - run ONE Gradle at a time, wrapped in `timeout 900`, with `-Dorg.gradle.jvmargs=-Xmx1536m -Pkotlin.compiler.execution.strategy=in-process`;
    - use `JAVA_HOME=$HOME/.jdks/jbr-21.0.11`;
    - keep `--tests` filters narrow.
  - Server: run `npm run lint:ci && npm test && npm run test:cov` before committing. e2e runs in CI (no local Postgres).

## Review Focus

1. Deck correctness: every active question exactly once per round; a reshuffle never puts the just-shown question first; lists of 1 and 2 are safe. (Task 2 / 5 deck tests.)
2. Persistence: reopening the screen and killing the app show the same question; a changed list starts a fresh shuffle; the order is cleared when the date ends or another date appears. (Task 2 / 5.)
3. No list means no card, and the Cancel link sits exactly where it sits with an empty slot. (Task 2 / 5 screen tests; Task 3 evidence.)
4. `seconds_shown` excludes background time; there is one event per tap carrying the id that was on screen. (Task 2 / 5 clock and model tests.)
5. `ib_024` at 375 × 667 grows the card with nothing clipped. (Task 3 / 5 fit and evidence; Task 4 pixel audit.)

---

### Task 1: Server — the `ice_breakers` table, the seed, `GET /ice-breakers`, handoff and registry sync

**Files:**
- **Handoff sync:** the source is the 28 Nov zip (`Show Up Design System (6).zip`), already extracted at `C:/Users/krnji/AppData/Local/Temp/claude/1a871033e80c680c/33f1e072-9d7d-4446-a930-54c75a306b73/scratchpad/201/zip6/design_handoff_showup/` (written `$ZIP` below). Copy into the repo's `design_handoff_showup/`:
  - `date/tickets/10-match-mate.md`, `date/screen-match-mate-reference.jsx`, `date/ice-breakers.json`, `date/ice-breakers.md`, and `date/spec-sheets/10-match-mate.png` if the zip has it;
  - `date/README.md` and `date/tickets/00-epic.md` (the zip's versions; check the diff touches only Date 10 / Match Mate lines and nothing else regresses).
  - Already identical, so no copy: `date/07a-decisions.md`, `date/tickets/06-end-report.md` and `date/screen-wrap-report-reference.jsx` (Date 06 shipped in PR #200).
  - Tracking `events.json` / `enums.json`: definitions come from the zip, and the repo's build-status fields (`implemented`, `backend_status`, `code_delta`) carry over. Use `python -I C:/Users/krnji/AppData/Local/Temp/claude/1a871033e80c680c/9fef1fdc-1829-4c2a-b559-a714371fbfa1/scratchpad/201/merge_tracking.py REPO_JSON HANDOFF_JSON OUT_JSON`. `enums.json` registry stays 1.4.40; `events.json` taxonomy becomes 1.4.33. Afterwards, diff each file against the repo's: the only definition changes allowed are Date 10's (`ice_breaker_next_tapped` added, `match_mate_tab_opened` / `match_mate_item_used` retired) and the version bump.
  - Run `python -I mobile/welcome-screen/audit/check-tracker-wiring.py` (and any tracking checker that reads these files) after the sync.
- **Create:**
  - `src/database/migrations/1717000040000-IceBreakers.ts`: `CREATE TABLE "ice_breakers" ("id" varchar(16) PRIMARY KEY, "text_en" text NOT NULL, "text_de" text NULL, "active" boolean NOT NULL DEFAULT true, "created_at" timestamptz NOT NULL DEFAULT now())`, then INSERT of the 40 seed rows (written into the migration, `ON CONFLICT ("id") DO NOTHING`). `down` drops the table.
  - `src/modules/ice-breakers/` (`ice-breaker.entity.ts`, `ice-breakers.service.ts`, `ice-breakers.controller.ts`, `ice-breakers.module.ts`, `dto/ice-breakers.dto.ts`, `util/ice-breaker-text.ts` — pure: `textFor(row, locale)` gives `text_de` when the locale is `de` and `text_de` is non-empty, else `text_en`).
- **Modify:**
  - `src/app.module.ts`: import the module.
  - `test/api-contract.e2e-spec.ts`: PROTECTED gains `{ method: 'get', path: '/ice-breakers' }`.
  - Both `openapi.json` copies, via `npm run openapi:emit`.
- **Test:**
  - `util/ice-breaker-text.spec.ts`
  - the service spec
  - `src/database/migrations/ice-breakers-seed.spec.ts`: the migration's rows equal `design_handoff_showup/date/ice-breakers.json` (ids, texts, active, text_de) and stay in id order.
  - new `test/ice-breakers.e2e-spec.ts`: 401 without a token; 40 items for an `en` user, ordered by id, `{id, text}` only; a row set `active=false` is gone on the next read; a `de` user with a `text_de` set gets it, and with null gets `text_en`.

**Interfaces:**
- `GET /ice-breakers` with `@ApiTags('dates')`, so Android calls `api.dates.listIceBreakers()` and iOS `api.client.listIceBreakers()`.
- `@ApiOperation({ operationId: 'listIceBreakers' })`, `@ApiOkResponse({ type: IceBreakersResponseDto })`.
- `IceBreakersResponseDto { items: IceBreakerDto[] }` and `IceBreakerDto { id: string; text: string }`.

- [ ] **Step 1:** the handoff and tracking sync; commit `chore(handoff): Date 10 ticket, reference, ice-breaker list and taxonomy 1.4.33 (SHOWUP-201)`.
- [ ] **Step 2:** failing tests (above); run them and see them fail.
- [ ] **Step 3:** implement. Run `npm run openapi:emit`.
- [ ] **Step 4:** `npm run lint:ci && npm test && npm run test:cov` (util gate: 100 % functions).
- [ ] **Step 5:** commit `feat(ice-breakers): the seeded ice-breaker list and GET /ice-breakers with the language fallback (SHOWUP-201)`; push.

### Task 2: Android — the deck, the clock, the model and `MatchMateCard` in the slot

**Files** (under `mobile/welcome-screen/android-preview-project/app/src/main/java/com/showup/`):
- **Create:**
  - `date/matchmate/IceBreakerDeck.kt`:
    - pure `data class Deck(dateId, order: List<String>, pos: Int)`;
    - `shuffle(ids, avoidFirst, random)`;
    - `deckFor(saved, ids, dateId, random)`;
    - `next(deck, ids, random)`;
    - `current(deck, list)`.
  - `date/matchmate/IceBreakerStore.kt`:
    - `interface IceBreakerStore { suspend fun list(): Outcome<List<IceBreaker>> }`;
    - `ApiIceBreakerStore(api)` calls `api.dates.listIceBreakers()`, in the shape of `DateRepository.active()`.
  - `date/matchmate/DeckLedger.kt`:
    - `interface DeckLedger { load(): Deck?; save(deck); clear() }`;
    - `SharedPrefsDeckLedger(context)`: prefs `showup_match_mate`, key `su.icebreakers`, JSON `{dateId, order, pos}`;
    - an `InMemoryDeckLedger`;
    - the shape of `chat/ReceivedLedger.kt`.
  - `date/matchmate/ShownClock.kt`: pure, with an injected `() -> Instant`. It has `start()`, `pause()`, `resume()`, `elapsedWholeSeconds()` and `restart()`.
  - `date/matchmate/MatchMateViewModel.kt`:
    - keyed per date in MainActivity (`"match-mate-$account-$id"`);
    - takes `store`, `ledger`, `analytics`, `clock`, `random`;
    - `state: StateFlow<MatchMateUi>` with a `question: String?`, where null means no card;
    - methods `load(dateId)`, `next()`, `onForeground(Boolean)`, `dateGone()`.
  - `date/matchmate/MatchMateCard.kt`: `@Composable fun MatchMateCard(question: String, onNext: () -> Unit, modifier)`.
  - `date/matchmate/MatchMateSamples.kt`: the seed's 40 questions as an in-code sample, plus `LONGEST = ib_024`.
  - `date/matchmate/MatchMatePreviews.kt`: previews at 320 and 430, short and longest.
- **Modify:**
  - `date/DateAnalytics.kt`: `ICE_BREAKER_NEXT_TAPPED = "ice_breaker_next_tapped"` and `fun iceBreakerNextTapped(dateId, iceBreakerId, secondsShown)`, with `putAll(Stamp.of(0))`.
  - `designsystem/PrimaryButton.kt`: a `fillWidth: Boolean = true` parameter; `false` sizes the button to its content. Every existing caller is unchanged.
  - The `Eyebrow` in `date/DateCards.kt`: promote it to `internal` with `color` and `weight` parameters (defaults unchanged), or reuse it if it already fits.
  - `MainActivity.kt`:
    - build `MatchMateViewModel` with `AppAnalytics`, the store `dateDemo ?: ApiIceBreakerStore(api)` and `SharedPrefsDeckLedger(applicationContext)`;
    - pass `matchMate = { ui.question?.let { MatchMateCard(it, vm::next, Modifier.testTag(DATE_MATCH_MATE_TAG)) } }` at the `DateScreen` call;
    - drive `onForeground` from the existing ON_START / ON_STOP observer;
    - call `dateGone()` when `dateState.left` or `dateState.ended` fires, or the held date id changes;
    - on every read, sweep a stored deck whose `dateId` is not the active date.
- **Test** (under `app/src/test/java/com/showup/`):
  - `date/matchmate/IceBreakerDeckTest.kt`, `ShownClockTest.kt`, `MatchMateViewModelTest.kt`, `MatchMateCardTest.kt`
  - `DateScreenTest.kt` (the slot: the card sits between DateWorks and Cancel; no list means nothing between them, so the Cancel link's position equals the empty-slot render)
  - the PrimaryButton test, for `fillWidth = false`

**Interfaces:**
- Produces `MatchMateCard`, `MatchMateViewModel`, `IceBreakerStore`, `DeckLedger`, `ShownClock`, `Deck` functions, `DateAnalytics.iceBreakerNextTapped`, and `PrimaryButton(fillWidth)`.
- Consumes the generated `listIceBreakers` from Task 1.

- [ ] **Step 1: failing tests.**
  - **Deck (seeded random):**
    - `shuffle` is a permutation; `avoidFirst` is never first when size > 1; a list of size 1 is unchanged.
    - `deckFor` keeps a saved deck only for the same date with exactly the same id set; it reshuffles for another date, an added id or a removed id.
    - `next` advances by one, then reshuffles after the last with the just-shown id not first.
    - Over 3 rounds of a 40-list, each round is a permutation.
    - Two different `random` seeds give different orders. This is the AC "two phones differ"; the orders come from per-device randomness.
  - **Clock:** foreground-only accumulation across pause and resume; `restart` zeroes it; whole seconds round down.
  - **Model:**
    - `load` with a failing store gives `question = null` and no retry until the next `load`; an empty list gives null.
    - `next` reports exactly one `ice_breaker_next_tapped` per tap, with `date_id`, the id that was on screen, and the clock's seconds (5 s foreground + 60 s background + 3 s foreground gives 8). This includes the reshuffling tap.
    - After `next`, the ledger holds the new position.
    - A new model on the same ledger and date shows the same question (the kill-and-reopen case).
    - `dateGone` clears the ledger.
    - It never reports `screen_viewed`, `match_mate_tab_opened` or `match_mate_item_used`.
  - **Card:**
    - the eyebrow reads `MATCH MATE` (uppercase, from `Match Mate`), the title `Ice breakers`, and the question exactly as given, with no quotes added;
    - `Next card` is the only click action and is 48 high (`assertHeightIsEqualTo(48.dp)`);
    - the button wraps its content and is not full width;
    - `ib_024` at 320 wide is not clipped (text bounds inside the panel) and the panel grows;
    - a one-line question keeps the 86 minimum.
- [ ] **Step 2:** run them and see them fail (`--tests "com.showup.date.matchmate.*" --tests "com.showup.date.DateScreenTest"`).
- [ ] **Step 3:** implement per spec R3–R6 and the reference values:
  - Card padding 16.
  - Eyebrow 11 / 800 / `Orange` / uppercase / 0.08 letter-spacing.
  - Title Lora 700 18 at +2.
  - Panel at +12, padding 18, radius 16, `BlushWash`.
  - Question Lora italic 500 22, line-height 1.3 on the CSS line box, `heightIn(min = 86.dp)`, pretty wrap with the existing prettyWrap helper if one fits.
  - Button at +16: `PrimaryButton("Next card", Sunset, height = ComponentSizes.controlHeightMedium, labelSize = 15.sp, horizontalPadding = 22.dp, fillWidth = false, trailing = { Icon(BrandIcon.ArrowRight, 14.dp, tint = White, strokeWidth = 2.4f) })`.
  - The kit's `Button size="md"` is `{ h: 48, px: 22, fs: 15 }`, weight 700, gap 8, radius pill, `whiteSpace: nowrap`, and sunset carries `--liq-shadow-violet`. So the side padding is **22**, not `PrimaryButton`'s default 28. The label is 15, and the gap between label and arrow is 8 (`Spacing.md`; check it is 8). Its width is 22 + label + 8 + 14 + 22.
  - No added animation (R4, Esma 29 Nov: exactly the reference). The only motion is `PrimaryButton`'s existing 0.98 press.
- [ ] **Step 4:** run the tests above plus `com.showup.date.*` and `com.showup.designsystem.*` (one Gradle). Run `python -I audit/check-tracker-wiring.py`.
- [ ] **Step 5:** commit `feat(date): Match Mate's ice-breaker card in the Date screen's slot, one question and Next card, on Android (SHOWUP-201)`; push.

### Task 3: Android — dev frames, fit, evidence

**Files:**
- **Modify:**
  - `dev/DevJump.kt`: States rows `201` · `SHOWUP-201 Match Mate` · `Ice breakers on the Date screen`; `201-long` · `The longest question (ib_024)`; `201-three` · `A list of 3, through the reshuffle`; `201-none` · `No list: no card`.
  - `dev/DevDateDemo.kt`: it implements `IceBreakerStore`. Frames 201 / 201-long / 201-three / 201-none serve the seed (and deck positioned at `ib_024`), 3 questions, and a failure, respectively. Add them to `DEV_LIVE_FRAMES`; scroll to the card.
  - `dev/DevMenu.kt` labels if the menu lists frames.
  - `src/debug/.../CheckInGalleryActivity.kt`: the picture fallbacks.
- **Test:**
  - `fit/DateFitTest.kt`: a Match Mate frame with the longest question, the tag in `CARD_TAGS`, and all 17 sizes plus the largest type. Nothing is clipped and the touch target is ≥ 44.
  - `fit/EvidenceScreenshots.kt`: `SHOWUP-201` with the Date screen scrolled to the card at 375 × 667, 390 × 844 and 430 × 932, plus `375x667_ib_024`.
  - `dev/DevDateDemoTest.kt` and `DevStatesTest.kt`.

- [ ] **Step 1:** failing dev and fit tests.
- [ ] **Step 2:** run them and see them fail.
- [ ] **Step 3:** implement.
- [ ] **Step 4:** run `com.showup.dev.*` and `com.showup.fit.DateFitTest` (one Gradle), then `-Pevidence` on its own. LOOK at each SHOWUP-201 PNG and describe it in the report.
- [ ] **Step 5:** commit `feat(dev): Match Mate frames 201 / 201-long / 201-three / 201-none, fit and evidence (SHOWUP-201)`; push.

### Task 4: Pixel audit — Android's card against the reference, rendered

**Why:** Esma asked for pixel-perfect. The reference file is the authority on numbers, so the audit renders the reference itself in Chromium and compares it with Android's real render, measurement by measurement. The PNG spec sheet is not used for numbers.

**Files:**
- **Create:**
  - `mobile/welcome-screen/audit/pixel-201/render_reference.py`: a Playwright (Python, Chromium) script. It loads a small page that pulls in the zip's `tokens/colors_and_type.css`, `components/shared.jsx` and `date/screen-match-mate-reference.jsx` (React and Babel standalone from a CDN with exact versions, as the zip's own HTML does). Use `$ZIP/date/spec-sheets/10-match-mate.html` as the model for the loading.
    - It renders `MatchMateCard` for two questions, at a card width of 343 (375 − 2 × 16, the Date screen's gutter; take the gutter from `screen-date-reference.jsx` and check it) and `deviceScaleFactor` 2 (Robolectric's `xhdpi`):
      - a one-line question (the shortest seed text);
      - `ib_024` (the longest).
    - It screenshots the card element, and writes `getBoundingClientRect()` of these as JSON: card, eyebrow, title, panel, question, button, the arrow icon, and the label text.
  - `mobile/welcome-screen/audit/pixel-201/compare.py`: it compares two sets of boxes:
    - the reference boxes, against
    - Android's, from a Robolectric test that renders `MatchMateCard` at 343 dp wide and records `boundsInRoot` of the same parts by test tag, on xhdpi.

    It prints a table, part by part: x / y / w / h in both, and the delta in dp.

    It also writes a side-by-side PNG and a difference PNG to `audit/pixel-201/out/`, which is gitignored.
  - An Android test: `fit/MatchMatePixelProbe.kt`. It is tagged so it runs only under `-Pevidence`, like the screenshot harness. It writes the bounds JSON and a 343-wide PNG of the card for the same two questions.
  - `mobile/welcome-screen/audit/PIXEL-201.md`: the table, each delta's explanation, and the verdict.
- **Rules:**
  - **Deltas:**
    - A box delta over **1 dp** on any part is a defect. Fix it in `MatchMateCard.kt` (Task 2's file) in this task, then re-run.
    - Text-glyph differences inside a correctly placed box are font-rasteriser differences (Chromium against Skia on Robolectric). They are not defects, but say so for each.
  - **Line height:** the CSS line box is the yardstick. Lora 22 at line-height 1.3 is 28.6 per line, so the 86 minimum is 3 lines (85.8, rounded up).
  - **Colours:** sample the panel's blush gradient at its four corners and the centre. Sample the eyebrow's orange and the button's sunset gradient at both ends. Compare them with the CSS tokens; a channel delta over 2 is a defect.
  - Use the real fonts on both sides: the app's bundled Lora / Manrope, and the kit's Google Fonts. If Robolectric cannot load them, the box comparison still stands. Say that the glyph comparison was skipped and why.
- [ ] **Step 1:** write the reference renderer and run it. Look at its PNG and check it against `$ZIP/date/spec-sheets/10-match-mate.png`'s card by eye. They must be the same card.
- [ ] **Step 2:** write the Android probe and the comparer, and run them (`-Pevidence`, one Gradle, alone).
- [ ] **Step 3:** fix every defect in `MatchMateCard.kt` and re-run until every box is within 1 dp and every colour within 2 per channel. Re-run Task 2's `MatchMateCardTest` after any fix.
- [ ] **Step 4:** write `PIXEL-201.md`. LOOK at the side-by-side PNG and describe what you see.
- [ ] **Step 5:** commit `test(audit): pixel audit of Match Mate's card against the rendered reference (SHOWUP-201)`, together with any `MatchMateCard` fix, with the fix named in the message. Push.

### Task 5: iOS — the twin of Tasks 2 and 3 (and every fix Task 4 made)

**Files** (`mobile/welcome-screen/ios-app/ShowUpWelcome/`, tests in `ShowUpWelcomeTests/`):
- **Create:** `IceBreakerDeck.swift`, `IceBreakerStore.swift` (the protocol plus `ApiIceBreakerStore` using `api.client.listIceBreakers()`), `DeckLedger.swift` (`UserDefaultsDeckLedger`, key `su.icebreakers`, plus in-memory), `ShownClock.swift`, `MatchMateModel.swift` (`@MainActor @Observable`), `MatchMateCard.swift`, `MatchMateSamples.swift`, `MatchMatePreviews.swift`.
- **Modify:**
  - `DateScreen.swift`: add `var matchMate: () -> AnyView = { AnyView(EmptyView()) }` as the LAST defaulted property, so the memberwise order holds. Insert `matchMate()` at the `// ⑮` marker with `.fitAnchor("date:match-mate")`.
  - `DateAnalytics.swift`: `iceBreakerNextTapped`.
  - `PrimaryButton.swift`: `fillWidth: Bool = true`, where false gives `.fixedSize(horizontal: true, vertical: false)` instead of `maxWidth: .infinity`. Its side padding must be settable to 22, as on Android (kit `md`).
  - The DateCards eyebrow.
  - `ShowUpWelcomeApp.swift`:
    - build the model with `AppAnalytics.shared`;
    - pass `matchMate:` in `dateScreenContent`;
    - send `scenePhase` to `onForeground`;
    - call `dateGone()` on left, ended, or a changed date id;
    - sweep on read.
  - `DevCheckIn.swift`, `DevDateDemo.swift` (the `IceBreakerStoring` conformance and frames), `DevMenu.swift`.
- **Test:**
  - every Task 2 / 3 test mirrored: deck, clock, model, card, the slot in `DateScreenTests`, `DateFitTests`, `DevDateDemoTests`;
  - `EvidenceShots.swift` (the 201 shots).
- Regenerate the project with `python gen_pbxproj.py`.

- [ ] **Step 1: failing tests**, one for each Android test name.
- [ ] **Step 2:** iOS cannot run here (no Mac); say so.
- [ ] **Step 3:** implement:
  - Strict concurrency (`@MainActor`); no `@unchecked Sendable` / `nonisolated(unsafe)` / `@preconcurrency`; iOS 17 APIs only.
  - Be meticulous: no duplicate bindings, exhaustive switches, and memberwise-init order.
- [ ] **Step 4:** run `python -I` on audit `check-swift-concurrency.py`, `check-swift-structure.py`, `check-swift-arg-order.py`, `check-ios-availability.py`, `check-pbxproj.py` and `check-tracker-wiring.py`; all must pass. iOS compiles in CI.
- [ ] **Step 5:** commit `feat(date): Match Mate on iOS -- the card, the per-person deck, the foreground clock, dev frames and evidence (SHOWUP-201)`; push.

### Task 6: The checker

**Files:** create `mobile/welcome-screen/audit/verify-match-mate.py`, in the shape of `verify-timed-out.py`.

- [ ] **Step 1:** write the checker. It verifies:
  - The ticket's `## Copy — final strings` backticked strings (`Match Mate`, `Ice breakers`, `Next card`) appear in both apps' `MatchMateCard`.
  - The seed: the server migration's 40 rows equal `design_handoff_showup/date/ice-breakers.json`, and `ice-breakers.md` lists the same 40 texts.
  - Both apps' `DateAnalytics` name `ice_breaker_next_tapped` with exactly `date_id`, `ice_breaker_id`, `seconds_shown` and the stamp.
  - `match_mate_tab_opened` / `match_mate_item_used` appear nowhere in code (comments allowed).
  - The question text is never in a payload: no `text` or `question` key in the builder.
  - `Next card` uses `controlHeightMedium` on both apps.
  - `MatchMateCard` exists once per platform.
  - **No swap animation (Esma, 29 Nov: "Exactly the reference").** Neither app's `MatchMateCard` file uses any of these:
    - Compose: `animate*`, `AnimatedContent`, `Crossfade`, `AnimatedVisibility`, `updateTransition`;
    - SwiftUI: `withAnimation`, `.animation(`, `.transition(`, `.contentTransition(`.
    The button's own press lives in `PrimaryButton` and is allowed.
  - The card's numbers on both apps match spec R4: 16, 11 / 800, 0.08, 18, 2, 12, 18, 16, 22, 1.3, 86, 16, 14 / 2.4.
  - One mutation per group.
- [ ] **Step 2:** run it; all pass. Then run every `audit/verify-*.py` and `audit/check-*.py` (`python -I`, from `mobile/welcome-screen`); 0 failing.
- [ ] **Step 3:** commit `test(audit): verify-match-mate.py quotes Date 10's ticket and pins the seed, the event and the retired names (SHOWUP-201)`; push.
