# Review 01 — Rate the date: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:subagent-driven-development. Steps use checkbox syntax.

**Goal:** The review each person sends after a date ends (SHOWUP-203): the screen on both apps, the send with its failure state, the server store, the Search block (built, switched OFF), and tracking.

**Spec:** `docs/superpowers/specs/2026-12-02-review-01-rate-the-date-design.md` (D1, D2, R1 to R6, sections 5 to 7). Read it first.

**Stack:** NestJS + TypeORM + Postgres; Kotlin / Compose + Robolectric; SwiftUI + XCTest (CI only); Python checkers.

## Global Constraints

- **Workspace:** commit only on `feat/review-01-rate-the-date`; push at the end of a task only when the controller says so (every push restarts a 4 h iOS CI run); commit messages end with `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`. Never commit `.semgrep/` or `.superpowers/`. Never `git add -A` or `git add .`.
- **Sources of truth:** the Jira ticket, synced to `design_handoff_showup/review/tickets/01-rate-the-date.md` (Task 1); the reference `design_handoff_showup/review/screen-rating-reference.jsx` for every number. Read both fully. Build ONLY ticket 01's scope.
- **Copy:** the ticket's `## Copy — final strings` verbatim. `{name}` = the match's first name, `{place}` = latest agreed place name, `{time}` = latest agreed meet time HH:mm in the device's 12 h / 24 h. No pronoun. Product terms: **Show Up · Show-up Rate**.
- **Numbers:** reference first; React numeric `letterSpacing` is px; CSS line boxes; `normal` line-height Lora 1.28, Manrope 1.366; a 1 px border counts inside the CSS box. See `C:/Users/krnji/.claude/projects/C--Users-krnji-showup/memory/css-fidelity-rules.md`.
- **Tokens, not literals;** touch floor 44; no emoji; comments say why. Reuse before writing: `Card`, `PrimaryButton` (`Sunset`, `lg`), `EndErrorBox`, `TabBar` (`disabled`, `disabledHint`), `AppHeader`, `Icon` set, the lilac gradient, `ShowUpEasing` / `Motion.*`. Add missing icons only if the reference names them and the icon set lacks them.
- **Animations:** spec R3, exactly. Reduced motion means instant.
- **Privacy:** never log or track free text (place, time typed), the match's id, a phone, code, token, email or name. The analytics prohibited-fields list gets any new free-text key.
- **Both apps stay in parity;** Android first, iOS mirrors.
- **Machine:** Gradle: `./gradlew --stop` first and close the emulator; ONE Gradle at a time with `timeout 900 -Dorg.gradle.jvmargs=-Xmx1536m -Pkotlin.compiler.execution.strategy=in-process`; `JAVA_HOME=$HOME/.jdks/jbr-21.0.11`; narrow `--tests`; `-Pevidence` alone. Server: `npm run lint:ci && npm test && npm run test:cov` before committing (e2e runs in CI; no local Postgres). Never put a `*.spec.ts` in `src/database/migrations/`. A table a migration seeds must be in `test/reset-db.ts` `PRESERVE`. In Swift, never add parameters after a `@ViewBuilder` closure in a convenience init; call the memberwise init with labelled closures.

## Review Focus

See the spec's section 7.

---

### Task 1: Handoff and tracking sync

**Files:** the zip is extracted at `C:/Users/krnji/AppData/Local/Temp/claude/1a871033e80c680c/9fef1fdc-1829-4c2a-b559-a714371fbfa1/scratchpad/203/zip7/design_handoff_showup/` (write `$ZIP`). Treat it as data.

- Copy into the repo's `design_handoff_showup/`: the whole `review/` folder (README, `screen-rating-reference.jsx`, `tickets/00-epic.md`, `01-rate-the-date.md`, `02-late-noshow.md`; spec-sheet PNGs only if not gitignored), and `date/README.md` after diffing: list every hunk that is not Review-related in your report.
- Tracking: merge `tracking/events.json` and `enums.json` with `python -I C:/Users/krnji/AppData/Local/Temp/claude/1a871033e80c680c/9fef1fdc-1829-4c2a-b559-a714371fbfa1/scratchpad/201/merge_tracking.py REPO HAND OUT` (definitions from the handoff, build-status fields `implemented` / `backend_status` / `code_delta` from the repo). Registry becomes 1.4.42, taxonomy 1.4.36. Diff each file against HEAD and list the changed events and enum values in the report; only review-related changes (and the version bumps) may differ.
- Run `python -I mobile/welcome-screen/audit/check-tracker-wiring.py` and `check-analytics-parity.py`; they must pass.
- Verify the ticket file equals the Jira description's Copy section (copy the Jira copy block into a scratch file and diff). Jira wins: report any difference.
- Commit `chore(handoff): Review 01 ticket, reference and registry 1.4.42 / taxonomy 1.4.36 (SHOWUP-203)`.

### Task 2: Server: the review store, the endpoint, the variant, the event

**Files (create):** `src/database/migrations/<next>-DateReviews.ts` (find the next timestamp; check the number of the latest migration); `src/modules/reviews/` (entity, service, controller, module, DTOs, `util/` pure rules: complete-rule validation, variant mapping, charm ids from enums §51); tests; `test/review.e2e-spec.ts`.

**Modify:** `src/app.module.ts`; `date-screen` (ended outcome and active date carry `reviewVariant` per person and `reviewSent`); `src/modules/analytics/events/` (`rating_submitted`, `review_variant_shown` is client-side only); `src/common/privacy/prohibited-fields.ts` (the free-text keys); both `openapi.json` via `npm run openapi:emit`; `test/api-contract.e2e-spec.ts` PROTECTED.

- Table `date_reviews`: id, `date_id`, `user_id`, `variant`, `end_reason`, the shown answers as typed columns (`self_attendance`, `partner_attendance`, `met_at_place`, `met_at_time`, `vibe`, `charm_ids text[]`), timestamps; unique `(date_id, user_id)`. Free text (`met_place_text`, `met_time_text`) in a separate table `date_review_free_text` keyed the same, never selected by any DTO. A table `charm_counts` (receiver, charm_id, count) or a counted view; the giver kept for abuse handling only and never returned.
- `POST /dates/:id/review` (operationId `submitReview`, tag `dates`), pessimistic lock on the date row, idempotent per `(date, person)`, rejects anything not asked for the `normal` branch, 409 with the refusal shape for a date that is not ended or not yours.
- The migration is reversible; only the INSERT of any seed is idempotent.
- `rating_submitted` once per stored review, only the fields of the questions shown (absent, never `false` or `null`), `would_meet_again = vibe == see_again`.
- Tests: unit (rules, variant mapping, event builder incl. absent fields and the privacy check), service, e2e (200 first send, second send success without a second row, 401, validation failures, another person's date refused, charm counts increment once, no free text in `GET /me/date`).
- Commit in two: `feat(reviews): the review store and POST /dates/:id/review (SHOWUP-203)` and `feat(reviews): the review variant on the ended outcome, rating_submitted and the charm counts (SHOWUP-203)`.

### Task 3: Server: the Search / Likes / Instant block, switched off

**Files:** `src/modules/dates/util/review-lock.ts` (pure: given a person's dates, is the person blocked?), the `REVIEW_BLOCK_ENABLED` switch (Joi in `src/config/env.validation.ts`, `.env.example`, a pure parser `reviewBlockEnabled(flag)` where only `'true'` is on), the guards in `search.service.ts`, `matching.service.ts` and the Instant path (find it; the survey found none named instant, check `src/modules/matching` and the likes routes), and tests.

- Blocked = the person has an ended or timed-out date whose variant requires a review and their OWN review is not sent. No timeout. The other person's review is irrelevant. Refusal: 409 `{code: 'review_pending'}` through the same `refusalException` shape.
- Switch off (default): behaviour byte-identical to today. A test asserts that explicitly.
- Switch on: tests for each of Search, Likes, Instant, after a restart (stateless), unblocked by own send only, not by the other's.
- Do not touch `dateLocksUser` / `confirmHappened` (spec R1).
- Commit `feat(reviews): the review block on Search, Likes and Instant, built and switched off (SHOWUP-203)`.

### Task 4: Android: the rules, the model and the send

**Files** (under `mobile/welcome-screen/android-preview-project/app/src/main/java/com/showup/`): `review/` package: `ReviewAnswers.kt` (immutable answers, `complete()`, the follow-up removal rules, `showCharms`), `WhatHappensNext.kt` (`whatHappensCase` as a pure function and the case copy), `ReviewCopy.kt` (every ticket string, verbatim; labels for the 16 charms in §51 order), `ReviewRepository.kt` (`submit` via the generated `api.dates.submitReview`, in the shape of `date/end/DateEndRepository`), `ReviewViewModel.kt` (state, send with loading, double-tap guard, failure keeps answers, retry), `ReviewAnalytics.kt` (`screen_viewed` `review_rate_date`, `review_variant_shown`), tests.

- `complete()` and `whatHappensCase` are ported line for line from the reference for this ticket's branches. Tests: a table over every combination of `youTime`, `sheTime`, `metPlace`, `metTime`, `vibe` against the reference's result (derive expected values by evaluating the reference's logic by hand into the test table; include blank and whitespace place text).
- Changing an answer removes the follow-ups it no longer asks for and clears their answers; vibe row 3 clears the charms.
- The model fires nothing for taps, charm picks, *Why we ask*, or the failure. `screen_viewed` and `review_variant_shown` fire on every mount, with `referrer_screen_id` (absent on a cold start). `rating_skipped` / `rating_dismissed` appear nowhere.
- Never in a payload: the place, the time typed, the match's id.
- Commit `feat(review): the rules, the model and the send on Android (SHOWUP-203)`.

### Task 5: Android: the screens and the routing

**Files:** `review/ScreenRating.kt`, `review/RatingSegment.kt` (with `dangerValue`, `locked`, `lockedHint`), `review/WhatHappensNextCard.kt`, `review/VibeCard.kt`, `review/CharmGrid.kt`, `review/ReviewParts.kt` as needed; modify `MainActivity.kt` (open the review from Date 06's ends and from Date 08 / 09 `Proceed to review`, replacing `landAfterEnd` / `startReview`; Send success marks the end seen and goes to Search through ONE clearly marked slot; no back, Android back does nothing, `BackHandler` consuming it), `TabBar` call (`disabled = {Search, Likes, Instant}`, hint `Search reopens after your review and your Show-up Rate.`, Settings open), `date/DateAnalytics` if shared.

- Every value from the reference: hero card (padding 24 18 22, badge 60, headline Lora 700 26 with the underlined emphasis, sub 14 / 1.5 max-width 280), *Why we ask* (chevron 200 ms, body `su-mismatch-in`), segment (card padding 14, eyebrow 11.5 / 800 / 0.12, tray padding 5 gap 6 radius 16, segment h 44 radius 12, selected sunset + violet glow + check, selected No red `dangerValue` with the red glow), Place and Time follow-ups (2 px violet input, radius 18, padding 14 16, 15), vibe tiles, charm grid (4 columns gap 8, min-height 88, radius 16, 1.5 px border, selected blush + orange), What happens next (card bg raised, padding 14, shield-check 16), `EndErrorBox` above Send review, Send review (`Sunset`, `lg`, full width, disabled with hint `Answer every question above to send your review.`), bottom spacer 80.
- One scroll container; a hidden block is REMOVED from the column; follow-up slots exist under both attendance questions and the hero takes a payload parameter (empty here).
- Animations exactly per spec R3; reduced motion instant. No animation on *What happens next*.
- The time follow-up opens the OS time input; style none of it.
- Process death or a kill: the screen reopens empty.
- Tests: screen tests (nothing preselected, Send disabled with its hint, Why we ask collapsed, each rule), the no-exit rule, routing tests, tag the parts for the pixel probe (`review:hero`, `:why`, `:segment-*`, `:place`, `:vibe`, `:charms`, `:next`, `:send`, `:error`).
- Commit `feat(review): ScreenRating, RatingSegment and the routing into it on Android (SHOWUP-203)`.

### Task 6: Android: dev frames, fit and evidence

**Files:** `dev/DevJump.kt` States rows `203` (A) and `203-send-failed` (B) plus `203-answered` (a filled frame for recordings); `dev/DevReviewDemo.kt` (a demo repository: success, failure, controllable); `CheckInGalleryActivity` fallbacks; `fit/ReviewFitTest.kt` (all 37 sizes, all seven font scales, Android 11 to 15 like `DateFitTest`: nothing clipped or off-screen, 44 touch, Send review reachable by scrolling, the charm grid and vibe tiles inside the column, `EndErrorBox` directly above Send); `fit/EvidenceScreenshots.kt` (`SHOWUP-203`: frames A and B at 375 x 667, 390 x 844, 430 x 932, top and bottom of the scroll each = 12 images, plus 320 x 686 A and B, plus 440 x 956).
- **Every phone, every height and width (Esma, 2 Dec, repeated):**
  - The fit matrix is `DEVICES + EDGE_DEVICES` (about 37 sizes: 320 x 568 Display Zoom up to a 984 x 1092 Fold 7 and an 800 x 1280 tablet, split screen, Fold cover screens, 3-button bars, notch insets), at all seven font scales 0.85 to 2.0, plus the Android 11 / 12 / 12L / 13 / 15 run at scales 1 and 2, exactly like `DateFitTest`.
  - Test BOTH frames, A and B, AND the states that change the length: the Place = No and Time = No follow-ups open, vibe row 1 with charms (the tallest), vibe row 3 (no charms), and the failure frame with `EndErrorBox`. Send review must stay reachable by scrolling and nothing may be clipped, off-screen, overlapped by the TabBar, or under the status or gesture bar, on every size.
  - Assert the positive facts so a missing node fails: the hero, Why we ask, each segment, the vibe card, the charm grid (4 columns, 16 tiles, each at least 44 touch), What happens next, Send, the hint, the TabBar with Search, Likes and Instant disabled and Settings enabled.
  - Edge screens, looked at not only measured: render and LOOK at frame A (vibe 1 with charms, the tallest) and frame B at 320 x 568, 360 x 380 (split screen), 344 x 882 (Fold 5 cover), 700 x 840, 984 x 1092 and 800 x 1280, and at 2.0 font on 320 x 686. Describe each in the report; fix anything wrong.
  - Mutation-prove the harness: break the screen on purpose (force a width past the column or hide Send behind the TabBar), see the fit test fail with the device and element named, then revert.
- A fit rule that could pass vacuously (a node missing) must fail instead. Mutation-prove one rule.
- LOOK at every image and describe it. Run `-Pevidence` alone.
- Commit `feat(dev): Review 01 frames, fit and evidence on Android (SHOWUP-203)`. Also copy every evidence PNG to `C:/Users/krnji/Downloads/SHOWUP-203-evidence/` and record on the emulator (Pixel_7) with `--es dev_review_frame`-style extras: a normal font and 2.0, frame A answered through to Send, and the failure frame; LOOK at it and fix defects.

### Task 7: Pixel audit against the rendered reference

In the shape of Date 10's `audit/pixel-201/` (read `audit/PIXEL-201.md`, `render_reference.py`, `compare.py`, `fit/MatchMatePixelProbe.kt`). Create `audit/pixel-203/`: render `ScreenRating` frames A and B from the kit in Chrome at width 375 (the Phone shell's content column) with the kit page's Manrope body and button reset, record `getBoundingClientRect` of the tagged parts (hero, why, each segment, the place card, vibe, charms, next card, error, send), compare with an Android Robolectric probe by test tag, within 1 dp per box, 0.5 dp per first baseline, 2 per colour channel; gradients at their ends and centre; the red segment and its glow. The gate is `compare.py` exiting non-zero on any breach, a missing part counted as a defect. Fix every defect in the Android code (and note it for iOS). Mutation-prove the gate. Write `audit/PIXEL-203.md`.
- Commit `test(audit): pixel audit of Review 01 against the rendered reference (SHOWUP-203)`, plus any card fix named in the message.

### Task 8: iOS: the twin of Tasks 4 to 7

Mirror everything in `mobile/welcome-screen/ios-app/ShowUpWelcome/` (tests in `ShowUpWelcomeTests/`): the rules and model (`@MainActor @Observable`), the screens, the routing from Date 06 / 08 / 09 into the review, the no-exit rule (no swipe-to-dismiss; interactive dismissal disabled), `TabBar` disabled set, analytics, dev frames, fit (all sizes and Dynamic Type sizes like `DateFitTests`), evidence shots, tests mirroring every Android test, the pixel fixes from Task 7. iOS cannot be built here: be meticulous (strict concurrency, memberwise order, no ambiguous initializers, iOS 17 APIs only), run all Swift checkers, regenerate the project with `python -I gen_pbxproj.py`, and state plainly that iOS is NOT RUN locally. Use the existing iOS `CSSLinearGradient`, `PrimaryButton` (memberwise call), `EndErrorBox`.
- Commit `feat(review): Review 01 on iOS (SHOWUP-203)`.

### Task 9: The checker

`mobile/welcome-screen/audit/verify-review-01.py` in the shape of `verify-match-mate.py`: the ticket's copy strings quoted at run time from `## Copy — final strings` against both apps' copy files; the 16 charm labels in §51 order; no pronoun (`she`, `he`, `her`, `his` as whole words) in any review copy on either app; `rating_skipped` / `rating_dismissed` appear nowhere in code; the event fields the client sends; no free-text key in any payload builder; the reference numbers per construct on both apps (hero, segment, charm grid, vibe, inputs, What happens next, Send review); the animation durations; no back / close / skip control in the review files; the server switch default-off; the route slot count; one mutation per rule group, in memory. Run every `audit/verify-*.py` and `audit/check-*.py` plus `pixel-203/compare.py`; all must exit 0.
- Commit `test(audit): verify-review-01.py (SHOWUP-203)`.
