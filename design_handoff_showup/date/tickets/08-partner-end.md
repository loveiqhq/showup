# [Date 08] What the other side sees — when {name} ended the date

**Parent:** [Epic] 07a Match & date confirmation — proof rework (8 Dec 2026) · **Type:** Story · **Priority:** High — after 06, 07, 11 in the epic's build order
**Replaces:** [Date 08] What the other side sees (17 Nov 2026) — **retired**. The claim screens are removed, not adapted.
**Blocked by:** Date 06 (the stored end: `end_reason`, both I'm here, `met_confirmed`, who confirmed whom) · Date 07 (`ProofOutcome`, `proofRow`)
**Blocks:** flow 10 (the review each screen opens)
**Attachments:** `08-what-the-other-side-sees-spec-sheet.png` (frames A–E · callouts ①–⑩; violet = flow 10's review)

📎 **Reference implementation:** `design_handoff_showup/date/screen-partner-end-reference.jsx` — the code that renders the attached spec sheet. Load `screen-imhere-reference.jsx` (03) and `screen-cancel-my-date-reference.jsx` (07) first.
Shell components: `design_handoff_showup/components/shared.jsx` · Tokens: `design_handoff_showup/tokens/colors_and_type.css` · Rules: **`design_handoff_showup/showup-proof-rules.md` §6, §8**
**Order of authority:** reference file wins on numbers · ticket wins on behaviour, scope and copy · PNG wins on nothing · on whether a date counts or is confirmed, `showup-proof-rules.md` wins over everything.

## Description

When **{name} ends the date** (Date 06), the other person sees one outcome screen. Which one depends on the **facts at the moment of the end** — never on a claim. Each screen says what the date counts as and where to go next: a review, or straight back to Search.

(Endings by **cancel** are Date 07, **called off together** Date 11, **+ 2 h** Date 09, **account gone** Date 12.)

**Five frames, one ticket:**

| | Frame | When | Kit |
|---|---|---|---|
| A | {name} ended the date — not confirmed | {name} ended with No / My date isn't showing up; you **never** tapped I'm here | `<ScreenNotConfirmedEnded/>` |
| B | …you didn't find each other | same end; you **had** tapped I'm here | `<ScreenEndedDidntFind/>` |
| C | …stating you both have met | {name} ended with Yes, we met — or after you'd met for a fact | `<ScreenConfirmedByPartner via="yes" met={…}/>` |
| D | {name} confirmed you were there | you were confirmed only by {name}'s "{name} is here", then the date ended | `<ScreenConfirmedByPartner via="guard"/>` |
| E | {name} didn't feel comfortable | {name}: I don't feel comfortable → Head out now | `<ScreenDateEndedDiscomfort/>` |

## Which screen — the server decides

From the stored end (Date 06):

| `end_reason` | Condition (the other person = you) | Screen | You count | Review |
|---|---|---|---|---|
| `partner_no_show` | you had **no** I'm here | **A** | ✗ not confirmed | none |
| `partner_no_show` | you **had** your own I'm here | **B** | ✓ | none |
| `met` | you were confirmed only by {name}'s "{name} is here" | **D** | ✓ | met review |
| `met` | met for a fact (scan, or you confirmed {name}) | **C** (`met`) | ✓ | met review |
| `met` | not met for a fact (both by GPS, or you never tapped — {name}'s Yes confirms you) | **C** | ✓ | *Did you meet {name}?* review |
| `uncomfortable` | any | **E** | ✓ (14 Dec 2026) | only *Tell us your side* |

`partner_no_show` can't happen after met for a fact (Date 06 refuses it).

## Decided before build (29 Nov – 14 Dec 2026)

- **No claims.** A screen never says the other person failed to show up "according to {name}" or "we'll check later". It states the facts.
- **A positive statement helps, nothing hurts** (rule 5): {name}'s Yes confirms you; nothing removes a ✓.
- **I don't feel comfortable confirms both** (14 Dec 2026): it means the two met. E always shows "this date counts as confirmed for you", and the two never match again. (Date 06 writes it — its description is updated.)
- **One "met" screen** (14 Dec): "{name} ended the date, stating you both have met" covers both-tapped, you-never-tapped and met-for-a-fact. Only the review it opens differs.
- **E's copy stays** (14 Dec), with the title reworded without a pronoun and the two facts added (counts as confirmed · won't match again).
- **Until flow 10 ships** (epic rule): every *Proceed to review* reads **Find your next date**, the two review rows are hidden, and Search opens.
- **Shown live:** if the app is open when the end arrives (often both are at the café), the screen switches straight away — no reload by the user.

## Retire — remove from the build

- The 17 Nov **claim screens** (`you-no-showed` as a claim "checked later", the claimed no-show review entry) and `ScreenNoShowClosed`.
- **`ScreenDateClosed`** — merged into C.
- Choosing the screen by **`end_reason` alone** (17 Nov rule) — it now follows the table above.
- The separate "met" variant of the discomfort screen — merged into E.

## Layout — read this before building

- **Full screens on `ProofOutcome`** (built in Date 07): hero card → rows → flex spacer → one CTA. No back, no TabBar.
- **E** still has its own layout in the kit (it predates `ProofOutcome`): build it on `ProofOutcome` with E's content — blush tone, hand badge, the four rows.
- Never absolute Y; check 375 × 667 first.

## What is not ours

- **The end itself and its validations** — Date 06. **The reviews** — flow 10. **Push copy** — notifications pass.

## Copy — final strings

`{name}` is the other person's first name.

**A (① ②):** `{name} ended the date` · `You didn't tap I'm here, so this date counts as not confirmed.` · rows `Counts as 1 of your last 5 dates, not confirmed.` · `Search is open again.` · CTA `Find your next date`
**B (③):** `{name} ended the date — you didn't find each other` · `You were both at the meeting point.` · rows `Your I'm here stays — this date counts as confirmed for you.` · `Search is open again.` · CTA `Find your next date`
**C (④ ⑤):** `{name} ended the date, stating you both have met` · `Your date counts as confirmed — thank you for showing up.` · rows `Head into the review and tell us how it went — it takes a minute.` · `Once the review is done, you're free to search for your next date.` · CTA `Proceed to review`
**D (⑥):** `{name} confirmed you were there` · `{name} ended the date. Your date counts as confirmed — thank you for showing up.` · rows as C · CTA `Proceed to review`
**E (⑦–⑩):** `{name} didn't feel comfortable and ended the date.` · `The date is now closed. You and {name} won't match again.` · rows `Your I'm here stays — this date counts as confirmed for you.` · `Respect is non-negotiable at Show Up. Behaviour that leaves someone feeling uncomfortable is not accepted here.` · `So far we only have one side of the story. In the next step, tell us what happened from your point of view.` · `We review every report and act on it where it's needed.` · CTA `Proceed to review`
**Until flow 10 ships:** C, D, E's CTA reads `Find your next date`; C and D's two review rows are replaced by `Search is open again.`

## Behaviour

- **Arriving:** when the end is stored, the other phone shows the matching screen — live if the app is open (Date screen or chat), else on the next open, or from the push. The Date screen and the chat are gone for this date.
- **A, B:** `Find your next date` → Search. Search, Likes and Instant are open.
- **C, D:** `Proceed to review` → flow 10: the **met review** for D and for C with `met`, else the **Did you meet {name}?** review. Search opens once the review is sent.
- **E:** `Proceed to review` → flow 10's **Tell us your side** (required, never shown to {name}). Search opens once it's sent. The two never match again.
- **Reopen:** until the person has gone on (A, B) or sent the review (C, D, E), every open lands on this screen again.

## Data

Nothing new is stored here — the end, both records and the pair block are written by Date 06. This story reads them.

## Build inventory

- **Client:** `ScreenNotConfirmedEnded` (A), `ScreenEndedDidntFind` (B), `ScreenConfirmedByPartner` (`via yes` + `met`, `via guard`) (C, D), E on `ProofOutcome`; the live switch from the Date screen / chat; routing to flow 10 (or Search until it ships).
- **Server:** the screen choice per the table, returned with the date state; the push trigger.
- **Remove:** everything under *Retire*.

## Acceptance criteria

- [ ] Each row of *Which screen* leads to its screen and review on the other phone — test all six rows
- [ ] A shows not confirmed and no review; B shows confirmed and no review; both go straight to Search
- [ ] C opens the met review after met for a fact, else the Did you meet? review; D opens the met review
- [ ] E shows "this date counts as confirmed for you" also when the person never tapped I'm here, and the two never see each other in Search again
- [ ] If the app is open when {name} ends the date, the screen switches without a user action
- [ ] Until flow 10 ships, no "Proceed to review" is visible and Search opens from every screen
- [ ] No screen says "they"/"her"/"his"; no screen mentions a claim or a later check
- [ ] Copy matches the strings above exactly
- [ ] **Evidence of done:** screenshots of **A–E** at **375 × 667, 390 × 844 and 430 × 932** — 15 images. Plus one recording on two phones: both at the café, scan → {name} taps End date → the other phone switches live to C → met review.

## Tracking

Registry **1.4.49 → 1.4.50** (in the attachment, `tracking/`). No new events.

| Screen | `screen_viewed` `screen_id` |
|---|---|
| A | `date_partner_ended_no_show` (§11 respecified) |
| B | `date_partner_ended_didnt_find` (§11 **NEW**) |
| C | `date_partner_ended_met` (§11 respecified — one screen; the review route shows in flow 10's events) |
| D | `date_partner_confirmed_you` (§11 **NEW**) |
| E | `date_partner_ended_uncomfortable` (§11 respecified) |

- `screen_viewed` fires once per arrival on the screen. The CTAs fire nothing — Search's or flow 10's `screen_viewed` with `referrer_screen_id` measures them.
- **Never in a payload:** free text, place, {name}'s user ID.

**Tracking acceptance criteria**
- [ ] Each screen fires its `screen_id` above; B and D never fire the A / C ids

## Out of scope

The reviews (flow 10) · End date / Report (Date 06) · cancel (07) · call-off (11) · + 2 h close (09) · account gone (12) · push copy.

## Dependencies

- **Before:** Date 06 · Date 07 (`ProofOutcome`).
- **After:** flow 10 opens the reviews named here.
