// ═════════════════════════════════════════════════════════════
// Date 12 — Account blocked or deleted during the date · REFERENCE IMPLEMENTATION · new story (16 Dec 2026)
// Extracted from ui_kits/show-up/screens-date-proof.jsx, state of 16 Dec 2026. Re-extract, never edit here.
// Rules: design_handoff_showup/showup-proof-rules.md §8 · story: date/tickets/12-account-gone.md
//
// FRAMES ON THE SPEC SHEET
//   A  before the meet time                <ScreenDateEndedAccountGone beforeMeet/>      → doesn't count
//   B  from the meet time, you'd tapped    <ScreenDateEndedAccountGone/>                 → confirmed
//   C  from the meet time, you hadn't      <ScreenDateEndedAccountGone youHere={false}/> → doesn't count
//
// NOT IN THIS FILE — load first: screen-cancel-my-date-reference.jsx (Date 07): ProofOutcome, proofRow
// Order of authority: this file wins on numbers · the ticket wins on behaviour, scope and copy · the PNG wins on nothing.
// ═════════════════════════════════════════════════════════════

// 7 Dec 2026 (user, rare case): {name}'s account was blocked or deleted while the date was on (from the match
// until it ended). The date ends for you; it counts on your own facts (✓ if you'd tapped I'm here, else it doesn't
// count). No review. Warmer body copy (16 Dec 2026, user). beforeMeet (16 Dec 2026): before the meet time the date never happened — "Your date is off."
function ScreenDateEndedAccountGone({ name = 'Leonie', youHere = true, beforeMeet = false }) {
  if (beforeMeet) return <ProofOutcome name={name} badge="clock" title={<>Your date is <em>off.</em></>} body={<>We're sorry to tell you that {name}'s account is no longer active, so we had to cancel your date.</>}
    rows={[proofRow.doesntCount, proofRow.searchOpen]}/>;
  return <ProofOutcome name={name} badge="clock" title={<>Your date has <em>ended.</em></>} body={<>We're sorry to tell you that {name}'s account is no longer active, so we had to close your date.</>}
    rows={[youHere ? proofRow.confirmed : proofRow.doesntCount, proofRow.searchOpen]}/>;
}

Object.assign(window, { ScreenDateEndedAccountGone });
