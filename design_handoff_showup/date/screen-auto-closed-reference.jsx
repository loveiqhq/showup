// ═════════════════════════════════════════════════════════════
// Date 09 — Closed at meet + 2 h · REFERENCE IMPLEMENTATION · rebuild for the proof rework (15 Dec 2026)
// Extracted from ui_kits/show-up/screens-date-proof.jsx, state of 15 Dec 2026.
// The kit is the source of truth; re-extract, never edit here.
// Rules: design_handoff_showup/showup-proof-rules.md §6 (Nobody ends it) · story: date/tickets/09-closed-at-meet-plus-2h.md
//
// FRAMES ON THE SPEC SHEET — one screen, five cases (kase), shown to each person by their own facts
//   A  met for a fact (scan or "{name} is here")   <ScreenDateAutoClosed kase="met"/>    → met review
//   B  both tapped I'm here, no scan               <ScreenDateAutoClosed kase="both"/>   → Did you meet? review
//   C  only you tapped                             <ScreenDateAutoClosed kase="you"/>    → Did you meet? review (Yes confirms {name})
//   D  only {name} tapped                          <ScreenDateAutoClosed kase="other"/>  → no review, Search open
//   E  nobody tapped                               <ScreenDateAutoClosed kase="none"/>   → no review, Search open
// C and D are the two sides of the same date. A, B and E are the same for both people.
//
// NOT IN THIS FILE — load first:
//   screen-imhere-reference.jsx (Date 03): IMHERE_WINDOW, PROOF_BTN
//   screen-cancel-my-date-reference.jsx (Date 07): ProofOutcome, proofRow, PROOF_B
// Order of authority: this file wins on numbers · the ticket wins on behaviour, scope and copy · the PNG wins on nothing.
// ═════════════════════════════════════════════════════════════

// H1–H3 · Date 09, closed automatically at meet + 2 h. kase: 'met' · 'both' · 'you' · 'other' · 'none'
// 'met' (4 Dec 2026): met confirmed (code scan or '{name} is here') → the met review, no 'Did you meet?'.
function ScreenDateAutoClosed({ name = 'Leonie', meetTime = IMHERE_WINDOW.meet, kase = 'both' }) {
  const body = <>We closed your date with {name} automatically, 2 hours after the meet time ({meetTime}).</>;
  if (kase === 'met') return <ProofOutcome name={name} badge="clock" time="9:00" title={<>Your date has <em>ended.</em></>} body={body}
    rows={[{ i: 'heart', good: true, t: <>You and {name} met. <strong style={PROOF_B}>Tell us how your time together was.</strong></> }, proofRow.afterReview]} cta="Proceed to review" ctaIcon={null} to="rating/rating-met"/>;
  if (kase === 'both') return <ProofOutcome name={name} badge="clock" time="9:00" title={<>Your date has <em>ended.</em></>} body={body}
    rows={[{ i: 'heart', t: <>You both tapped I'm here. <strong style={PROOF_B}>Tell us in the review whether you met.</strong></> }, proofRow.afterReview]} cta="Proceed to review" ctaIcon={null} to="rating/rating-ask-met"/>;
  // 'you' (7 Dec 2026, user; neutral title 15 Dec — you may have met): only you tapped → you're confirmed, and the review asks "Did you meet {name}?".
  // Your Yes confirms {name} too (a positive statement only helps, §1). No → she stays not confirmed.
  if (kase === 'you') return <ProofOutcome name={name} badge="clock" time="9:00" title={<>Your date has <em>ended.</em></>} body={body}
    rows={[proofRow.confirmed, { i: 'heart', t: <>Did you meet {name}? <strong style={PROOF_B}>Tell us in the review</strong> — if you did, {name}'s date counts as confirmed too.</> }, proofRow.afterReview]} cta="Proceed to review" ctaIcon={null} to="rating/rating-ask-met"/>;
  // 'other' (7 Dec 2026): only {name} tapped. Not confirmed — unless she says in her review that you met.
  if (kase === 'other') return <ProofOutcome name={name} tone="blush" badge="clock" time="9:00" title={<>Your date has <em>ended.</em></>} body={body}
    rows={[{ i: 'calendar', t: <>You didn't tap I'm here, so <strong style={PROOF_B}>this date counts as not confirmed</strong> — unless {name} confirms in the review that you met.</> }, proofRow.searchOpen]}/>;
  // 'none': nobody tapped → not confirmed for both, no review (case 2 deliberately not added, 7 Dec 2026).
  return <ProofOutcome name={name} tone="blush" badge="clock" time="9:00" title={<>Your date has <em>ended.</em></>} body={body}
    rows={[{ i: 'calendar', t: <>You didn't tap I'm here, so <strong style={PROOF_B}>this date counts as not confirmed.</strong></> }, proofRow.searchOpen]}/>;
}

Object.assign(window, { ScreenDateAutoClosed });
