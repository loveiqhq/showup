# Show Up — project memory

Drop this at the repo root so Claude Code picks it up automatically. It is a condensed standing brief; the full detail is in `design_handoff_showup/README.md`.

## What this app is

A dating app where **a match is a binding date**. No open-ended texting. On a match, the app schedules a 30-minute date at a mutually available time and a halfway-point public location. Every profile shows a public **show-up record** — how many of the last 5 dates the person was confirmed at ("4/5"). It is information, never a ban: it feeds search ranking and the Premium filter. *(Updated 8 Dec 2026 — was a percentage that could stop you getting dates.)*

Product surface is **iOS-first**, drawn at 390×844. Backend is **NestJS + TypeORM + PostGIS**, API only — no frontend exists yet.

## Non-negotiables

- **No emoji.** Anywhere.
- **No pure white, no pure black, no neutral grey.** Canvas `#FFFBF7`, ink `#1D1129`, borders are warm-ink alpha `rgba(29,17,41,0.12)`.
- **Buttons and chips are always pills** (9999). No rounded rectangles for interactive controls. **One exception: third-party sign-in buttons** — see *Provider sign-in buttons* below. Those follow Apple's / Google's / Facebook's own specs, not ours.
- **Lora italics get the orange underline wash.** One italicised word per headline, always with the wash. Manrope italics are never used.
- **Icons are inline stroke-only SVG**, Lucide geometry, 24×24, `stroke-width: 1.7`, currentColor. No icon font, no PNGs, no unicode glyphs as icons.
- **You / your.** Never "users" or "members".
- **Proper nouns capitalise as shown:** Show Up · Show-up Rate · Instant Mode · Match Mate · Check-In.
- **Shadows are violet- or orange-tinted, never grey.** No inner shadows. No accent left-border cards.
- **No hover states** — mobile-first. Press scales to `0.98`, snaps back.

## Proof rework — binding, decided 27 Nov – 8 Dec 2026

**`design_handoff_showup/showup-proof-rules.md` is the rulebook for dates. On whether a date counts, is confirmed, or how it ends, it wins over everything else — this file, the handoff README, older tickets and older spec sheets.** The 07a epic (`date/tickets/00-epic.md`, reissued 8 Dec 2026) lists what changed screen by screen. Short form:

- **I'm here replaces Check-in.** A person taps I'm here at the meeting point, within 50 m, from meet − 10 to meet + 30. The server checks the distance and the window. When location can't prove it, one person scans the other's code, or confirms them with "{name} is here". There is no undo.
- **The place never changes** after the match ("Your meeting point"). Only the meet time can change, inside the other person's availability, until meet − 0:45. Not agreed → the original time stays binding.
- **The chat opens at meet − 1:30, and only then.** A check-in no longer opens it early.
- **Cancel my date** (was "Cancel this date"): until your own I'm here, a message is required, it counts as 1 date not confirmed for the canceller, and the two never see each other again. **Call it off together** (from the chat, after "I can't make it today") counts for neither.
- **The show-up record replaces the percentage.** Profiles show the last 5 counted dates as dots plus "4/5" and an info icon (`ShowUpCount`); "New" before the first counted date. **No percentage anywhere on a profile, no bans, no suspensions.** The number feeds search ranking (Reliability: New 0.9 · all confirmed 1.0 · one not confirmed 0.9 · two 0.75 · three or more 0.5) and the Premium filter (Any · 3+ of 5 · 4+ of 5, counted as missed dates; New always shown).
- **No pronouns in copy.** `{name}` is repeated, and names are always the live value.

Older lines in this file about the Show-up Rate formula, the 10-minute grace rule or check-in are superseded by the above and marked where they appear.

## Provider sign-in buttons — binding, decided 26 Aug 2026

**Compliance wins over our visual system. Every time, without asking.** Where an Apple, Google or Facebook sign-in button appears, it is built to *that provider's* current published button specification — their asset, their mark, their permitted fills, their title text, their minimum size, their corner radius, their font — and **not** to Show Up's pill / gradient / token rules.

- **Never restyle, re-tint, recolour, crop or redraw a provider mark or button.** Use the asset or the SDK-supplied button the provider ships. If a spec sheet shows a provider button in the sunset gradient, **the sheet is wrong and the guideline wins** — build compliant and tell design.
- **All three providers render at equal prominence.** No provider is promoted, enlarged, gradient-filled or given a shadow the others do not have. Apple in particular requires its button be no less prominent than any other third-party sign-in option — so "promote the last-used / tapped provider" must never be expressed by restyling a provider button.
- **"Last used" and "in flight" are signalled without touching provider styling** — the hint row above the stack, the ordering, the disabled state, or a spinner in the provider's own permitted style. Never a fill swap.
- **The sunset gradient is reserved for Show Up's own CTAs** — phone sign-in, Continue, Next, the skip. Never for a provider button.
- **Verify against the guidelines published at build time**, not against our spec sheets and not against this file: Apple *Sign in with Apple* HIG + brand guidelines, Google *Sign in with Google* branding guidelines, Facebook Login brand guidelines. They change; our PNGs do not.
- **Where our layout and a guideline conflict, the guideline ships and the conflict is raised** on that screen's ticket. Do not split the difference.

Affected screens: **welcome 02** (re-login, four methods) and **welcome 04** (connect an account, three providers plus the conflict modal's resolve CTA). Their spec sheets are **indicative on provider-button styling only** — every other number on them still holds.

## Hidden age — binding, decided 7 Sep 2026

Profile creation step 3 (date of birth) carries a **`Don't display on my profile`** checkbox, unchecked by default. **Checked hides the age from the profile. The age is still used by the matching algorithm** — it is a display choice, never an eligibility or matching one, and no code path may treat a hidden age as a missing one.

The **age itself is locked** after that step (self-declared 18+, re-derived server-side on submit); the **visibility choice is not** — it stays changeable in profile settings. Copy on the screen is final: do not reword it, and do not add the band to any other "The basics" screen.

## Skip for now — binding, decided 5 Oct 2026

**Every screen that shows `Skip for now` can be skipped by the user.** Skip advances the flow, saves nothing for that step, and does not delete a value saved earlier. A screen without the SkipLink is mandatory. No confirmation, no disabled Skip. Tracking: `profile_step_skipped` (+ `detail_skipped` on attribute steps).

## Check-In gates date search — binding, decided 12 Oct 2026

**Finishing profile creation does not make a user ready to date; a completed 48hrs Check-In does.** Every Check-In screen carries a close ✕. Closing lands on the Search tab in its *date search not available* state (`checkin_search_unavailable`): Settings works, and **Search, Instant and that screen's CTA all reopen the Check-In** — at the intro until the user has passed it once, at Today after that. **Nothing is kept as a draft** (13 Oct 2026, superseding 12 Oct): availability and the Uplift text start empty on every entry; Motivation, Vibe and Filters pre-select the last answer given. Never disable the Search or Instant tab for this — they open the Check-In. Detail: `checkin/README.md`, ticket `checkin/tickets/01-intro.md`.

## Tokens

`design_handoff_showup/tokens/colors_and_type.css` is authoritative. Key values:

- Canvas `#FFFBF7` · elevated `#FFFFFF` · raised `#F7F2FA` · ink `#1D1129` · muted `rgba(29,17,41,0.62)`
- Primary violet `#812AEC` · lavender `#A78BFA` · **CTA orange `#FE6839`** · success `#00AB55` · danger `#FB323B`
- Sunset gradient `linear-gradient(135deg, #FE6839, #D05976 38%, #812AEC)`
- Type: **Lora** (headlines, wordmark, all large numerals) + **Manrope** (everything else)
- 8px spacing base · default card radius 20 · easing `cubic-bezier(.22,1,.36,1)` · 180ms state, 280ms progress, 600ms score ring

Every screen carries the ambient wash — orange glow top-right, violet bottom-left — as one component with two intensities (`hero` 0.26/0.22, `form` 0.13/0.11). Never hand-rolled per screen.

## Vocabulary is generated, not retyped

`design_handoff_showup/tracking/enums.json` holds the agreed option sets, including §1 `field_id` (9 profile fields) and §10 `filter_id`. **Generate the Postgres and TypeScript enums from it** — or commit it into the repo as the shared source both the docs and the code read. Hand-copying guarantees drift on the first edit.

## Tracking

270 events / 20 families / 71 properties, in `tracking/events.json` + `properties.json`, reconciled against `main @ c195089`. **`tracking/requirements.json` holds the rules they must be emitted under — read it before writing an emitter.**

- Each event's `code_anchor` names the service that must emit it — **that is the build list**.
- Roughly a third are `source: server`. Those cannot be added by the client later. Where a client and a server event both exist (`date_confirm_submitted` / `date_confirmed`), **the server row is the one to count.**
- `modules/analytics/analytics.module.ts` is still a 175-byte placeholder. PostHog is configured at boot; nothing is emitted yet. A finished spec is not live tracking.

### Emitter rules — binding

- **Stamp sensitivity at emit time.** Every attribute event carries `sensitivity_class` (0–3, resolved from the `field_id` registry) **and** `field_registry_version`. Never join the class downstream — a join returns today's classification, not the one the row was collected under.
- **Fail closed:** an unrecognised `field_id` is treated as **Class 2** until a registry row exists, and counted in an *unclassified attributes* metric.
- **Class 2 (special-category — gender, orientation, religion, politics, health, substance use) is bucketed on device.** The raw value never leaves the client, so there is nothing to strip later. **Class 3 (biometric/safety) sends result flags only, never the artefact.**
- **Free text is never sent.** Only `char_count`, `has_free_text`, or a bucket — prompts, bios, chat, reports, reviews, no exceptions.
- **Tier 2 is guaranteed delivery**, retried, never sampled — it feeds funnels, score and billing. Tier 1 may be batched and sampled.
- **Naming:** `object_action`, past tense, lower snake case — an event names something that happened, never an intention. `_viewed` is user-initiated arrival; `_shown` is system-initiated presentation. Don't collapse them.
- **Multi-select** fires once per change with a running total, never one event per final set.
- The `field_id` registry is **one versioned file in this repo**, compiled into both client and pipeline. Not a spreadsheet — two copies drift within a release. `tracking/README.md` has the mechanics.
- `registry_version` (the vocabulary in `enums.json`) and `taxonomy_version` (the spec document) are **different numbers and move independently**. The stamp uses `registry_version`.

## Screen layout — binding

- **No absolute Y positioning on any full-screen flow.** Screens are one top-anchored flex column, a bottom-anchored action row, and a single `flex: 1` spacer between them that absorbs the height difference. Offsets that look right at 390×844 break on 375×667.
- **Illustrations are the flexible element.** When content does not fit, the artwork shrinks — never the type, never the action row's safe-area margin, and never into a scroll.
- **Every screen is checked at 375 × 667, 390 × 844 and 430 × 932.** All content visible, nothing clipped, no scroll, primary action always reachable. 375 × 667 is where screens fail.
- **Progress bars and top chrome anchor to `env(safe-area-inset-top)`,** never to a fixed status-bar height.
- **One headline size per screen group — binding, decided 5 Oct 2026.** Screens that do the same job share one headline size, line height and tracking: the bridges (05, 13) are one group; the screens where the user enters information are one group. Different groups may differ on purpose; screens inside a group never do. The size belongs to the group's shared shell, not to a per-screen prop. A new screen joins an existing group and takes its size; a size outside the group's needs a written decision first. **Known drift, not yet fixed:** headline sizes vary across profile creation today (34 / 32 / 31 / 30) — a unification ticket will set one size per group. Until it lands, do not copy a size from a neighbouring screen; take it from that screen's own ticket.
- **Shared chrome is built once as a shell with variants.** A second copy of a progress bar or nav row is a bug, not a screen.
- **Failure states reserve their space and preserve their input.** Every input screen carries a status region under the field with a fixed `min-height` sized to its tallest card, `aria-live="polite"`, empty in the calm state. It is reserved, not conditional — that is what stops the action row moving when validation fails. Never clear what the user typed.
- **No CTA on a free-text input screen is ever disabled.** Pressing it while empty or invalid produces the inline error plus a one-shot `su-shake` 480ms; a dead button cannot explain itself, and it means the specific error strings are never seen for an empty field. Recovery is the same everywhere: the error clears when the value becomes valid — not on blur, not on re-submit — and does not re-fire until the CTA is pressed again. Whitespace-only counts as empty. Settled on the date-of-birth screen and binding across the profile flow. The one exception is a **fixed-length code entry**, where the CTA waits for a complete code because a partial one has nothing to validate.
- **Empty-field copy has one shape:** “Enter your &lt;thing&gt; to continue.” Do not vary the sentence per screen. Generic messages like “Please enter a valid email” are banned — name the missing piece so the fix is one keystroke.
- **The inline error card is one component.** Pad 10 / 14, radius 12, bg `rgba(251,50,59,0.07)`, 1px `rgba(251,50,59,0.18)`, 18px round `--liq-danger` glyph, message Manrope 500 / 13.5 / 1.4 in `--liq-danger-fg`, glued to its field — never a toast, never re-styled per screen.

The onboarding tutorial (5 cards) is specced in `design_handoff_showup/tutorial/` — reference source, tickets and spec sheets. Card 01 builds the shell; 02–05 consume it.

The pre-account screens are in `design_handoff_showup/welcome/`, and profile creation in `design_handoff_showup/profile/`. Each flow folder carries its own README with the rules that flow does not share with the others — read it before touching a screen in it.

## Rules the backend already enforces — don't relitigate

Photos min 4 / max 6 · verification states `none · pending · verified · rejected` · biometric consent mandatory, raw capture discarded, one-way template kept · one active check-in at a time · no continuous location tracking · a match needs mutual interest **and** both live, likes persist · both sides confirm before a date completes, with a permanent status history (*8 Dec 2026: "confirmed" now means an I'm here fact — see Proof rework*) · blocks hide people in both directions.

## Known gaps — read before touching entities

Full detail and ownership in the handoff README. Short form:

1. **Six of nine profile steps have no column** (height, gender, orientation, How I live (6 fields), interests max 10, prompts, living situation, age, per-field visibility). Interests and prompts are multi-row and capped — they want tables.
2. **"Don't display on my profile" has no persisted state.** Completion-time state must be authoritative over the event stream.
3. **Discovery has no filters**, and `lookingFor` is search state sitting on the profile — it belongs in a discovery-preferences table over the same enums.
4. ~~The 10-minute grace rule does not exist.~~ **Superseded 8 Dec 2026** by the proof rules (I'm here window, Cancel my date, Call it off together, the no-show guide from meet + 10) — build the date lifecycle from `showup-proof-rules.md` and the 07a stories.
5. ~~Show-up Rate is computed nowhere — do not guess it.~~ **Decided 8 Dec 2026:** the record is the last 5 counted dates, confirmed or not (`showup-proof-rules.md` §2), with Reliability and the filter as in *Proof rework* above. Build it from those rules.
6. **OTP is six digits** — decided 6 Aug 2026, design is the truth. Still four in `otp.service.ts`; not yet developed. Applies to **both** the phone SMS OTP and the email OTP.
7. **Email is required and must be verified** — decided 6 Aug 2026. Requested during *profile creation* (not sign-in — that is phone), verified by a **6-digit code**. Needs an email column, a mail sender, and a **second OTP path distinct from the SMS one**, plus a verification state. Five Family D events already specced; they go `Live` once it exists.
8. `isProfileComplete` ignores all nine detail steps.

**Decide 1, 2 and 3 as one piece of work.** They are the same decision seen three times: where profile attributes and search preferences live, over which vocabulary. Together they are one migration. Separately they are three, and the third contradicts the first.

**Re-run the design-vs-backend diff at every commit that touches the profile, date or match entities.** Shape decisions are cheap before the migration and expensive after.


## Likes tab — always in the bar (decided 20 Oct 2026, Search 03 · revised 21 Oct 2026)

The TabBar is **Search · Likes · Instant · Settings** for **every** user, Freemium included. The Likes badge counts **open** received likes only and shows for Freemium too — it is the Premium upsell. Tap: **Premium → Likes received** (Search 03); **Freemium → the likes upsell screen** (its own story, not built yet). The **likes chip** stays in the Search top bar for **every** user, same count, same destination (Premium → Likes tab, Freemium → upsell); it shows on the **Search and Instant tabs only** — never on the Likes tab (or a profile opened from it). ⚠ *Superseded 21 Oct 2026: was "Premium has no likes chip".* One `TabBar` with `likes`, never a second bar. ⚠ *Superseded 21 Oct 2026: was "Premium only; Freemium gets three tabs until the upsell ships".* Tracking: `tab_switched` · `tab` (enums §37).
