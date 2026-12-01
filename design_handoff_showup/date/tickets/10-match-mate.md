# [Date 10] Match Mate — ice breakers on the Date screen

**Parent:** [Epic] 07a Match & date confirmation (`date/tickets/00-epic.md`) · **Type:** Story · **Priority:** Medium
**Attachments:** `date-10-match-mate-attachment.zip` (the handoff folder, `design_handoff_showup/`) · `date-10-match-mate-spec-sheet.png`
**Blocks:** nothing.
**Blocked by:** Date 01 Date screen (the Match Mate slot). Can land any time after 01; until then the slot renders nothing.

## Description

Some people don't know what to talk about on a first date. Match Mate gives them a question to ask. It is **one card** in Date 01's Match Mate slot: one ice-breaker question and a **Next card** button. The questions are meant to help two people get to know each other quickly, raise a smile, or give someone a chance to share something nice.

The questions come from a list stored on the backend: 40 to start (`date/ice-breakers.json`, readable copy in `date/ice-breakers.md`). They can be changed without an app release.

## Decided before build (17 Nov 2026)

- **MVP = Ice breakers only.** Topics (AI from both profiles) and Quick games → backlog. Safety tips and "If it's awkward" are dropped. The kit's old three-tab card is gone: **no tabs**.
- **Always visible** from the match until the date ends — the Date 01 slot rule. Also before the chat opens, so people can read questions ahead of the date.
- **One button: `Next card`.** No Skip, no Back, no intro line.
- **Random order, per person.** Both people use the same list, each in their own order. Nothing is synced between the two phones.
- **After the last question, reshuffle and carry on.** There is no end state. The question just shown is never first in the new round.
- **No list → no card.** If the list fails to load or is empty, the card is not drawn (epic rule 8: hidden until real). No placeholder, no error, no retry button. It tries again the next time the Date screen loads.
- **Language:** English for MVP. German comes later as `text_de`; until a question has one, show `text_en`.
- **Instant Mode** mounts the same component on its live screen. Whether Instant is in the MVP is not final; nothing else is built here for it.
- **`Next card` is Button `md` (48 high).** The old card used `sm` (36), which is below the 44 tap minimum.

## Layout — read this before building

⚠ **One card in Date 01's slot**, part of the Date screen's one scroll: after *How the date works*, before *Cancel this date*. This ticket fills the slot; it never moves it.

⚠ **Height from content.** Eyebrow → title → question panel (question → button). The question keeps a **3-line minimum (86)** so `Next card` stays put for most questions. A longer question grows the panel; **nothing is clipped or truncated**. No absolute Y anywhere.

📎 All specs are on the attached **date-10-match-mate-spec-sheet.png**: type, colour, sizing, spacing and layout rules, keyed ①–⑤. Black callouts are built here; **violet callouts are Date 01's**. The design system has colour and type tokens only, with no spacing scale, so the raw px values are intentional.

> **Reference implementation:** `design_handoff_showup/date/screen-match-mate-reference.jsx` (`MatchMateCard`, `useIceBreakerDeck`) — the code that renders the attached spec sheet. Read values from it rather than measuring the PNG. Props: `question` = the current question's text, `onNext` = advance the deck.
> Shell components: `design_handoff_showup/components/shared.jsx` · Tokens: `design_handoff_showup/tokens/colors_and_type.css`
> **Order of authority:** reference file wins on numbers · ticket wins on behaviour, scope and copy · PNG wins on nothing.

## What is not ours

- **The Date screen and the slot's position:** Date 01.
- **The footer bars and TabBar:** Date 01 / 03 / 06.
- **Instant's live screen:** Instant's own ticket, if Instant ships.
- **Status bar and home indicator** are mocks. Anchor to the safe-area insets.

## Copy — final strings

- Eyebrow: `Match Mate`
- Title: `Ice breakers`
- Button: `Next card`
- Question: `text_en` from the list, **exactly as stored** — no quotation marks added, no truncation.

Product terms capitalise exactly: **Show Up · Match Mate**.

## Behaviour

**The list (server)**

- Table `ice_breakers`: `id` (string, `ib_001` …), `text_en`, `text_de` (nullable), `active` (bool). Seeded from `date/ice-breakers.json`.
- A read endpoint returns the **active** questions as `id` + `text` in the user's app language, falling back to `text_en`.
- Retiring a question = `active: false`. Never delete a row, never reuse an id (tracking refers to the ids).
- Editing is by seed or migration for MVP. An admin tool is out of scope.

**The card (client)**

- Fetch the list when the Date screen loads (or with the date payload, whichever is simpler). Cache it for the date.
- On first show for a date, shuffle the ids. Keep the order and the position **on the device, per date**, so reopening the Date screen shows the same question rather than a new one.
- `Next card` → the next question in the order, swapped in place.
- After the last question → reshuffle; the question just shown is not first.
- If the cached order no longer matches the list (a question was retired or added), start a fresh shuffle.
- Clear the stored order when the date ends.
- No list (failed / empty) → render nothing; the Date screen's spacing closes up as if the slot were empty.

## Data stored

- **Server:** the `ice_breakers` table only. Nothing per user.
- **Device:** the order and position for the current date. Cleared when the date ends.

## Build inventory

- **Client:** `MatchMateCard`; the per-person deck (shuffle, position, reshuffle, stored per date); mounting it in Date 01's slot; hiding it when there's no list; `ice_breaker_next_tapped`.
- **Server:** the `ice_breakers` table, the seed from `ice-breakers.json`, the read endpoint with the language fallback.
- **Not built here:** an admin tool for the list · German texts · Topics · Quick games · Instant's live screen.

## Acceptance criteria

- [ ] The card sits in Date 01's slot, between *How the date works* and *Cancel this date*, from the match until the date ends
- [ ] It shows eyebrow, title, one question and `Next card` — no tabs, no Skip, no Back
- [ ] Every question with `active: true` in the seed can appear, and no other text does
- [ ] `Next card` shows the next question; all active questions appear once before any repeats
- [ ] After the last question the list reshuffles, and the question just shown is not first
- [ ] Two phones on the same date show questions in different orders
- [ ] Leaving and reopening the Date screen (and killing the app) shows the same question as before
- [ ] A question longer than 3 lines grows the card; nothing is clipped or truncated at 375 wide
- [ ] With the list request failing, no card is drawn and nothing else on the Date screen moves out of order
- [ ] A retired question (`active: false`) never appears after the next list load
- [ ] `Next card` is 48 high (Button `md`)
- [ ] Copy matches the strings above exactly
- [ ] **Evidence of done:** screenshots of the Date screen scrolled to the card at **375 × 667, 390 × 844 and 430 × 932**, plus one at 375 × 667 showing the longest question (`ib_024`) with nothing clipped. Plus one recording: tap `Next card` through to the reshuffle on a test list of 3 questions.

## Tracking

Event names come from `design_handoff_showup/tracking/events.json`. Use them exactly — do not invent names, and do not restate a payload the registry already defines. **Taxonomy 1.4.33 / registry 1.4.40** (no value set changed).

| What | Event | Payload |
|---|---|---|
| `Next card` tapped | `ice_breaker_next_tapped` — **NEW** | `date_id`, `ice_breaker_id` (the question being **left**), `seconds_shown` (whole seconds it was shown with the app in the foreground) |

**Rules for this card**

- Fire on **every** tap of `Next card`, including the tap that triggers a reshuffle.
- `seconds_shown` counts from when the question appeared (or from when the app came back to the foreground) until the tap. Time in the background does not count.
- **Reading it:** a long `seconds_shown` means the question was used; a short one means it was skipped. That answers "which questions are used most" without another event.
- The last question shown before the user leaves fires nothing. Accepted gap for MVP.
- **Retired — do not fire, do not reuse the names:** `match_mate_tab_opened` (no tabs) · `match_mate_item_used` (replaced by `ice_breaker_next_tapped`).
- **Must NOT fire from this ticket:** `screen_viewed` (the card is not a screen) · any impression event for the card.
- **Never in a payload:** the question text, the match's ID.

**Tracking acceptance criteria**

- [ ] Each `Next card` tap fires `ice_breaker_next_tapped` once, with the id of the question that was on screen
- [ ] `seconds_shown` excludes time in the background
- [ ] `match_mate_tab_opened` and `match_mate_item_used` fire nowhere

**Currently in the build: none of it.** The row above is `Not built`.

## Out of scope

Topics (AI) and Quick games (backlog). Safety tips and "If it's awkward" (dropped). German texts. An admin tool for the list. Instant's live screen. Syncing the question between the two phones.

## Dependencies

- **Date 01:** `ScreenMatchCoord` and the Match Mate slot
- **Shared:** `Card`, `Button`, `Icon`
- **Content:** `date/ice-breakers.json` (seed) · `date/ice-breakers.md` (readable list)
- **Tracking:** taxonomy 1.4.33 / registry 1.4.40

## Open before the sprint

1. **Who edits the list after launch, and how?** For MVP it's a seed or migration. An admin tool is a later ticket if the list changes often.
2. **German texts** — to be added as `text_de` before the German launch. The app already falls back to English.
3. **Copy elsewhere still promises the cut features.** Search 02's Be sure sheet says "Match Mate has topics, ice breakers, and quick games." That's fixed in the separate tutorial pass, not here.
