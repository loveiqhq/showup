// ═════════════════════════════════════════════════════════════
// Date 08 — What the other side sees · REFERENCE IMPLEMENTATION · rebuild for the proof rework (14 Dec 2026)
// Extracted from ui_kits/show-up/screens-date-proof.jsx and screens-extras.jsx, state of 14 Dec 2026.
// The kit is the source of truth; re-extract, never edit here.
// Rules: design_handoff_showup/showup-proof-rules.md §6, §8 · story: date/tickets/08-what-the-other-side-sees.md
//
// FRAMES ON THE SPEC SHEET
//   A  {name} ended with No — you never tapped I'm here      <ScreenNotConfirmedEnded/>
//   B  {name} ended with No — you'd tapped I'm here too       <ScreenEndedDidntFind/>
//   C  {name} ended with Yes, we met / after met for a fact   <ScreenConfirmedByPartner via="yes" met={metForAFact}/>
//   D  {name} confirmed you ("{name} is here")                <ScreenConfirmedByPartner via="guard"/>
//   E  {name} didn't feel comfortable                         <ScreenDateEndedDiscomfort/>
//
// WHICH SCREEN (server decides from the stored end — see the ticket's table):
//   end_reason partner_no_show → partner had own I'm here ? B : A
//   end_reason met             → partner confirmed only by the ender's "{name} is here" ? D : C (met prop = met_confirmed)
//   end_reason uncomfortable   → E (both confirmed, 14 Dec 2026)
//
// NOT IN THIS FILE — load first:
//   screen-imhere-reference.jsx (Date 03) · screen-cancel-my-date-reference.jsx (Date 07): ProofOutcome, proofRow, PROOF_B
//   Phone, StatusBar, HomeIndicator, Atmosphere, Avatar, Icon, Button → components/shared.jsx
//   ScreenDateEndedDiscomfort uses its own layout (pre-dates ProofOutcome) — build it on ProofOutcome with the same content.
// Order of authority: this file wins on numbers · the ticket wins on behaviour, scope and copy · the PNG wins on nothing.
// ═════════════════════════════════════════════════════════════

// G1 · they ended with "No", you never tapped. No review.
function ScreenNotConfirmedEnded({ name = 'Leonie' }) {
  return <ProofOutcome name={name} tone="blush" badge="clock" title={<>{name} <em>ended</em> the date</>} body={<>You didn't tap I'm here, so this date counts as not confirmed.</>}
    rows={[proofRow.notConfirmed, proofRow.searchOpen]}/>;
}

// G4 · they ended with "No", you had tapped I'm here too (Q4). ✓ kept, no review.
function ScreenEndedDidntFind({ name = 'Leonie' }) {
  return <ProofOutcome name={name} badge="users" title={<>{name} ended the date — you <em>didn't find each other</em></>} body={<>You were both at the meeting point.</>}
    rows={[proofRow.confirmed, proofRow.searchOpen]}/>;
}

// G3 variant · they ended with "Yes" and confirmed you (rule 5) → review.
// via 'guard' (4 Dec 2026): {name} tapped "{name} is here" for you → met for a fact → the met review.
// via 'yes' (7 Dec 2026, user): {name} ended with "Yes, we met", you never tapped I'm here →
// her Yes confirms you (a positive statement only helps), but only she said it, so the review
// asks "Did you meet {name}?" first — same as when you both tapped I'm here. Your ✓ stays either way.
// met (14 Dec 2026): via 'yes' after met for a fact (scan or '{name} is here') — same screen, but the met review.
function ScreenConfirmedByPartner({ name = 'Leonie', via = 'guard', met = false }) {
  // via 'review' (7 Dec 2026): you never tapped, the date closed automatically, and {name} said in her review
  // that you met → you're confirmed after all, then the same "Did you meet {name}?" review.
  if (via === 'review') return <ProofOutcome name={name} badge="check" title={<>{name} confirmed <em>you met</em></>} body={<>{name} said in the review that you met. Your date now counts as confirmed — thank you for showing up.</>}
    rows={[proofRow.review, proofRow.afterReview]} cta="Proceed to review" ctaIcon={null} to="rating/rating-ask-met"/>;
  if (via === 'yes') return <ProofOutcome name={name} badge="check" title={<>{name} ended the date, stating <em>you both have met</em></>} body={<>Your date counts as confirmed — thank you for showing up.</>}
    rows={[proofRow.review, proofRow.afterReview]} cta="Proceed to review" ctaIcon={null} to={met ? 'rating/rating-met' : 'rating/rating-ask-met'}/>;
  return <ProofOutcome name={name} badge="check" title={<>{name} confirmed <em>you were there</em></>} body={<>{name} ended the date. Your date counts as confirmed — thank you for showing up.</>}
    rows={[proofRow.review, proofRow.afterReview]} cta="Proceed to review" ctaIcon={null} to="rating/rating-met"/>; // 4 Dec 2026: confirmed = met → met review
}

// ─────────────────────────────────────────────────────────────
// Your date ended it because they didn't feel comfortable / safe.
//
// Scenario: mid-date, the OTHER person tapped "End the date" and picked
// "I don't feel comfortable" or "I don't feel safe". The date is closed
// immediately. This is what the reported user sees the next time they
// open the app.
//
// Tone: serious and unambiguous about the standard — respect is not
// optional here — but explicitly not a verdict. We hold one side of the
// story, we say so, we ask for theirs, and we commit to reviewing both.
// The single forward CTA hands off into the report-detail flow.
//
// 17 Nov 2026 (Date 08): MVP has one exit reason — "I don't feel
// comfortable". "Unsafe" is out of MVP. Headline is gender-neutral.
// Proceed to review → rating-claimed-discomfort (18 Nov 2026).
// ─────────────────────────────────────────────────────────────
// metConfirmed (4 Dec 2026): they met for a fact → the review is only 'your side'.
// 14 Dec 2026 (user): "I don't feel comfortable" means they met — the date counts as confirmed for BOTH,
// met for a fact or not. metConfirmed no longer changes this screen (kept as a prop for old callers).
function ScreenDateEndedDiscomfort({ name = 'Leonie', metConfirmed = false }) {
  const rows = [
    {
      i: 'shield-check', accent: '#0A7A47', tint: 'rgba(0,171,85,0.12)',
      t: <>Your I'm here stays — <strong style={{ color: 'var(--liq-fg)' }}>this date counts as confirmed for you.</strong></>,
    },
    {
      i: 'hand', accent: 'var(--liq-orange-500)', tint: 'rgba(254,104,57,0.12)',
      t: <><strong style={{ color: 'var(--liq-fg)' }}>Respect is non-negotiable</strong> at Show Up. Behaviour that leaves someone feeling <strong style={{ color: 'var(--liq-fg)' }}>uncomfortable</strong> is not accepted here.</>,
    },
    {
      i: 'message-circle', accent: 'var(--liq-orange-500)', tint: 'rgba(254,104,57,0.12)',
      t: <>So far we only have <strong style={{ color: 'var(--liq-fg)' }}>one side of the story.</strong> In the next step, tell us <strong style={{ color: 'var(--liq-fg)' }}>what happened from your point of view.</strong></>,
    },
    {
      i: 'shield-check', accent: 'var(--liq-orange-500)', tint: 'rgba(254,104,57,0.12)',
      t: <>We <strong style={{ color: 'var(--liq-fg)' }}>review every report</strong> and <strong style={{ color: 'var(--liq-fg)' }}>act on it where it's needed.</strong></>,
    },
  ];

  return (
    <div className="su-app" style={{
      width: 390, height: 844, position: 'relative', overflow: 'hidden',
      background: 'var(--liq-bg)', display: 'flex', flexDirection: 'column',
    }}>
      <Atmosphere variant="hero"/>

      <div style={{ position: 'relative', zIndex: 2 }}>
        <StatusBar time="4:20"/>
      </div>

      <div className="su-noscroll" style={{
        flex: 1, position: 'relative', zIndex: 1, overflow: 'hidden',
        padding: '8px 20px 0', display: 'flex', flexDirection: 'column',
      }}>
        {/* Hero — same blush "this one has a cost" anatomy as the other
            closed-date screens, badged with a raised hand rather than a
            clock: the date wasn't missed, it was stopped. */}
        <div style={{
          padding: '28px 22px', borderRadius: 28,
          background: 'var(--su-grad-blush)', textAlign: 'center',
        }}>
          <div style={{ position: 'relative', width: 76, height: 76, margin: '0 auto 16px' }}>
            <Avatar name={name} size={76} photoIndex={2}/>
            <div style={{
              position: 'absolute', right: -3, bottom: -3,
              width: 30, height: 30, borderRadius: 9999,
              background: 'var(--liq-orange-500)', color: '#fff',
              border: '3px solid #fff',
              display: 'flex', alignItems: 'center', justifyContent: 'center',
              boxShadow: 'var(--liq-shadow-md)',
            }}><Icon name="hand" size={15} stroke={2.6}/></div>
          </div>

          <h2 className="su-underlined" style={{
            fontFamily: 'var(--liq-font-serif)', fontWeight: 700, fontSize: 27,
            color: 'var(--liq-fg)', margin: '0 0 12px', lineHeight: 1.15,
            letterSpacing: '-0.01em', textWrap: 'balance',
          }}>{name} <em>didn't feel comfortable</em> and ended the date.</h2>

          <p style={{ fontSize: 14, color: 'var(--liq-fg-muted)', margin: 0, lineHeight: 1.55, textWrap: 'pretty' }}>
            The date is now closed. You and {name} won't match again.
          </p>
        </div>

        <div style={{ marginTop: 16, display: 'flex', flexDirection: 'column', gap: 10 }}>
          {rows.map((row, i) => (
            <div key={i} style={{
              display: 'flex', gap: 12, padding: 14, borderRadius: 14,
              background: '#fff', border: '1px solid var(--liq-border-soft)',
            }}>
              <div style={{
                width: 36, height: 36, borderRadius: 12, flex: 'none',
                background: row.tint, color: row.accent,
                display: 'flex', alignItems: 'center', justifyContent: 'center',
              }}><Icon name={row.i} size={18} stroke={2}/></div>
              <div style={{ fontSize: 13.5, color: 'var(--liq-fg)', lineHeight: 1.45, alignSelf: 'center' }}>{row.t}</div>
            </div>
          ))}
        </div>

        <div style={{ flex: 1, minHeight: 14 }}/>

        <div style={{ display: 'flex', flexDirection: 'column', gap: 10, paddingBottom: 6 }}>
          <ReviewCTA to={metConfirmed ? "rating-met-discomfort" : "rating-claimed-discomfort"}/>
        </div>
      </div>

      <HomeIndicator/>
    </div>
  );
}

Object.assign(window, { ScreenNotConfirmedEnded, ScreenEndedDidntFind, ScreenConfirmedByPartner, ScreenDateEndedDiscomfort });
