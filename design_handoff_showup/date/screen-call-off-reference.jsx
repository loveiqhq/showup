// ═════════════════════════════════════════════════════════════
// Date 11 — Call it off together · REFERENCE IMPLEMENTATION · new story (10 Dec 2026)
// Extracted from ui_kits/show-up/screens-date-proof.jsx (+ a wiring excerpt from screens-date-chat.jsx), state of 10 Dec 2026.
// The kit is the source of truth; re-extract, never edit here.
// Rules: design_handoff_showup/showup-proof-rules.md §7 · story: date/tickets/11-call-it-off-together.md
//
// FRAMES ON THE SPEC SHEET (artboards in app.jsx, section "Can't make it")
//   A  Offer — you sent I can't make it today      chat-calloff-offer             ScreenChatOpen seed=[your cancel message]
//   B  Request sent                                 chat-calloff-waiting           … initialCallOff="waiting"
//   C  {name}'s side — message only                 chat-calloff-receiver-before   seed=[their cancel message]
//   D  {name}'s side — the request in the chat      chat-calloff-received          … initialCallOff="received"
//   E  {name}'s side — Date screen                  calloff-received-main          ScreenMatchCoord coordUnread={{ calloff: true, time, deadline }}
//   F  {name} kept the date                         chat-calloff-declined          … initialCallOff="declined"
//   G  Cancel my date — confirm                     chat-calloff-cancel-confirm    … initialCallOff="declined" initialCancelSheet
//   H  Cancel didn't go through                     chat-calloff-cancel-failed     … initialCancelSheet cancelError
//   I  You kept the date                            chat-calloff-kept              … initialCallOff="kept"
//   J  Called off together                          calloff-done                   ScreenCalledOffTogether
//   K  …you'd tapped I'm here                       calloff-done-here              ScreenCalledOffTogether youHere
//   L  No answer by the meet time                   calloff-expired                ScreenCallOffExpired
//
// WHAT MATTERS FOR DATE 11
//   CallOffCard        — one card, modes offer · waiting · received · declined · kept. Lives in the chat thread.
//   CallOffCancelSheet — the short confirm before Cancel my date from the declined card (no new message).
//   ScreenCalledOffTogether + MatchAgainQuestion — the outcome for BOTH people (ProofOutcome from Date 07).
//   ScreenCallOffExpired — the requester's outcome when nobody answered by the meet time.
//   The Date screen's hoisted card (E) is CoordinateModule's calloff branch — in screen-date-reference.jsx (Date 01).
//   The cancel paths call Date 07's endpoint (date_cancelled.entry calloff_card / calloff_expired) and reuse
//   Date 07's ScreenCancelledAlone / ScreenPartnerCancelledAlone.
//
// NOT IN THIS FILE — load first:
//   screen-imhere-reference.jsx (Date 03): IMHERE_WINDOW, useProofState, PROOF_BTN
//   screen-cancel-my-date-reference.jsx (Date 07): ProofOutcome, proofRow, ScreenCancelledAlone, ScreenPartnerCancelledAlone
//   screen-end-report-reference.jsx (Date 06): EndErrorBox
//   The chat (ScreenChatOpen, SystemLine, REASON_TONES) → Date 02's chat reference (built; its update follows later)
//   ModalShell → Search · Icon, Button, Avatar → components/shared.jsx
// Order of authority: this file wins on numbers · the ticket wins on behaviour, scope and copy · the PNG wins on nothing.
// ═════════════════════════════════════════════════════════════

/* WIRING IN THE CHAT (ScreenChatOpen, Date 02's screen — excerpt, verbatim from the kit):
  // 10 Dec 2026 (user, Date 11): only the person who SENT "I can't make it today" is offered Call it off
  // together; the other person sees the message and waits for the request. One request per date:
  // after a decline + Keep the date the card stays 'kept'.
  const myCancelMsg = messages.some(m => m.reason === 'cancel' && m.mine);
  const callOffMode = callOff || (myCancelMsg && !pastMeet ? 'offer' : null);
  const [cancelSheet, setCancelSheet] = useChatState(initialCancelSheet);
  const [cancelledAlone, setCancelledAlone] = useChatState(false);
  …
          {!legacyEndCard && callOffMode && selectedKey !== 'cancel' && (
            <CallOffCard mode={callOffMode} name={name}
              onRequest={() => setCallOff('waiting')} onAgree={() => setCalledOff(true)} onKeep={() => setCallOff('kept')}
              onCancelAlone={() => setCancelSheet(true)}/>
          )}
  …
        {cancelSheet && <CallOffCancelSheet name={name} error={cancelError} onKeep={() => { setCancelSheet(false); setCallOff('kept'); }} onConfirm={() => { setCancelSheet(false); setCancelledAlone(true); }}/>}
*/

// ── CallOffCard ──
// ─────────────────────────────────────────────────────────────
// F3–F5 · Call it off together — card in the chat thread (replaces End the date card).
// Offered after an "I can't make it today" message, until the meet time.
// mode: 'offer' · 'waiting' (requester) · 'received' · 'declined' (requester) · 'kept'
// ─────────────────────────────────────────────────────────────
function CallOffCard({ mode = 'offer', name = 'Leonie', deadline = IMHERE_WINDOW.meet, onRequest, onAgree, onKeep, onCancelAlone }) {
  const t = REASON_TONES.darkred;
  const ref = React.useRef(null);
  React.useEffect(() => { window.revealInThread && window.revealInThread(ref.current); }, [mode]);
  if (mode === 'kept') return <div ref={ref}><SystemLine icon="check" tone="success">You kept the date — {IMHERE_WINDOW.meet} stays.</SystemLine></div>;
  const head = { offer: 'Not meeting today?', waiting: 'You asked to call it off together', received: `${name} asks to call it off together`, declined: `${name} wants to keep the date` }[mode];
  const body = {
    // 4 Dec 2026 (user): say only that the chat closes once you both agree — never suggest
    // exchanging numbers or another day (rules §7).
    offer: <>Call it off together — if {name} agrees, it won't count for either of you, and <strong style={{ fontWeight: 700, color: 'var(--liq-fg)' }}>this chat closes</strong>. No answer by {deadline} counts as your cancel.</>,
    waiting: <>Waiting for {name}. Once {name} agrees, <strong style={{ fontWeight: 700, color: 'var(--liq-fg)' }}>this chat closes</strong>. No answer by {deadline} counts as your cancel.</>,
    received: <>If you agree, it won't count for either of you, and <strong style={{ fontWeight: 700, color: 'var(--liq-fg)' }}>this chat closes</strong>. No answer by {deadline} counts as {name}'s cancel.</>,
    declined: <>The date stays at {IMHERE_WINDOW.meet}. If you still can't make it, you can cancel your date.</>,
  }[mode];
  const btn = (label, fn, filled) => (
    <button onClick={fn} style={{ flex: 1, minHeight: 44, padding: '0 12px', borderRadius: 9999, cursor: 'pointer', fontFamily: 'var(--liq-font-sans)', fontSize: 14, fontWeight: 700, background: filled ? t.fg : '#fff', color: filled ? '#fff' : t.fg, border: filled ? 'none' : `1.5px solid ${t.chipBorder}` }}>{label}</button>
  );
  return (
    <div ref={ref} style={{ alignSelf: 'stretch', background: mode === 'received' ? t.bg : 'rgba(29,17,41,0.04)', border: mode === 'received' ? `1.5px solid ${t.chipBorder}` : 'none', borderRadius: 16, padding: '12px 13px', display: 'flex', flexDirection: 'column', gap: 10 }}>
      <div style={{ display: 'flex', gap: 10, alignItems: 'flex-start' }}>
        <span style={{ width: 28, height: 28, borderRadius: 9, background: '#fff', color: t.fg, display: 'inline-flex', alignItems: 'center', justifyContent: 'center', flex: 'none' }}><Icon name={mode === 'waiting' ? 'clock' : 'calendar'} size={15} stroke={2.3}/></span>
        <div style={{ flex: 1, minWidth: 0 }}>
          <div style={{ fontSize: 14, fontWeight: 700, color: 'var(--liq-fg)', lineHeight: 1.3, textWrap: 'pretty' }}>{head}</div>
          <p style={{ margin: '3px 0 0', fontSize: 12.5, lineHeight: 1.4, color: 'var(--liq-fg-muted)', textWrap: 'pretty' }}>{body}</p>
        </div>
      </div>
      {mode === 'offer' && <div style={{ display: 'flex' }}>{btn('Call it off together', onRequest, true)}</div>}
      {mode === 'received' && <div style={{ display: 'flex', gap: 8 }}>{btn('Keep the date', onKeep, false)}{btn('Agree', onAgree, true)}</div>}
      {mode === 'declined' && <div style={{ display: 'flex', gap: 8 }}>{btn('Keep the date', onKeep, true)}{btn('Cancel my date', onCancelAlone, false)}</div>}
    </div>
  );
}

// ── CallOffCancelSheet ──
// 10 Dec 2026 (user, Date 11): Cancel my date on the declined call-off card asks once before it cancels.
// No new message: {name} sees your "I can't make it today" message on "{name} had to cancel".
function CallOffCancelSheet({ name = 'Leonie', onKeep, onConfirm, error = false }) {
  const strong = { color: 'var(--liq-fg)', fontWeight: 700 };
  return (
    <ModalShell onCancel={onKeep}>
      <div style={{ padding: '14px 22px 24px', display: 'flex', flexDirection: 'column', gap: 14 }}>
        <h3 style={{ fontFamily: 'var(--liq-font-serif)', fontWeight: 700, fontSize: 26, letterSpacing: '-0.01em', margin: '4px 0 0', color: 'var(--liq-fg)', lineHeight: 1.15 }}>Cancel <em>your date?</em></h3>
        <p style={{ margin: 0, fontSize: 14.5, lineHeight: 1.55, color: 'var(--liq-fg-muted)', textWrap: 'pretty' }}>{name} wants to keep the date. If you cancel now, {name} sees your “I can't make it today” message.</p>
        <div style={{ display: 'flex', alignItems: 'flex-start', gap: 11, padding: '14px 16px', borderRadius: 14, background: 'rgba(245,158,11,0.09)', border: '1px solid rgba(217,119,6,0.28)' }}>
          <Icon name="calendar" size={17} stroke={2.3} style={{ color: '#b45309', flexShrink: 0, marginTop: 1 }}/>
          <span style={{ fontSize: 13, color: '#78350f', lineHeight: 1.5, fontWeight: 600, textWrap: 'pretty' }}>Counts as one of your last 5 dates, not confirmed.</span>
        </div>
        {error && <EndErrorBox text="Couldn't cancel the date. Check your connection and try again."/>}
        <button onClick={onKeep} style={{ ...PROOF_BTN.primary, minHeight: 54, boxShadow: 'var(--liq-shadow-violet)' }}>Keep my date</button>
        <button onClick={onConfirm} style={{ width: '100%', minHeight: 44, cursor: 'pointer', background: 'transparent', border: 'none', color: '#dc2626', fontFamily: 'var(--liq-font-sans)', fontWeight: 600, fontSize: 14.5, textDecoration: 'underline', textUnderlineOffset: 3 }}>Cancel my date</button>
        <p style={{ margin: 0, padding: '0 8px', textAlign: 'center', fontSize: 12, fontWeight: 700, color: '#dc2626', lineHeight: 1.4, textWrap: 'pretty' }}>This can't be undone — your date is off and you and {name} won't see each other in Search again.</p>
      </div>
    </ModalShell>
  );
}

// ── MatchAgainQuestion ──
// F4 · one screen for both people.
// 4 Dec 2026: + Match again — private Yes · No; only a mutual Yes lets them meet in Search again.
function MatchAgainQuestion({ name = 'Leonie', initial = null }) {
  const [ans, setAns] = React.useState(initial);
  const opt = (val, label) => {
    const on = ans === val;
    return (
      <button onClick={() => setAns(val)} aria-pressed={on} style={{ flex: 1, minHeight: 46, borderRadius: 9999, cursor: 'pointer', fontFamily: 'var(--liq-font-sans)', fontSize: 15, fontWeight: 700,
        background: on ? 'var(--liq-primary-500)' : '#fff', color: on ? '#fff' : 'var(--liq-fg)', border: on ? '1.5px solid var(--liq-primary-500)' : '1.5px solid var(--liq-border)',
        display: 'inline-flex', alignItems: 'center', justifyContent: 'center', gap: 6 }}>
        {on && <Icon name="check" size={16} stroke={2.6}/>}{label}
      </button>
    );
  };
  return (
    <div style={{ marginTop: 10, padding: 16, borderRadius: 16, background: '#fff', border: '1px solid var(--liq-border-soft)' }}>
      <div style={{ fontFamily: 'var(--liq-font-serif)', fontWeight: 700, fontSize: 18, lineHeight: 1.3, color: 'var(--liq-fg)', textWrap: 'pretty' }}>Are you open to matching with {name} again in the future?</div>
      <div style={{ marginTop: 12, display: 'flex', gap: 8 }}>{opt('yes', 'Yes')}{opt('no', 'No')}</div>
      <p style={{ margin: '10px 0 0', fontSize: 12.5, lineHeight: 1.45, color: 'var(--liq-fg-muted)', textWrap: 'pretty' }}>{name} won't see your answer. You'll only match again if you both say yes.</p>
    </div>
  );
}

// ── ScreenCalledOffTogether ──
// youHere (8 Dec 2026): you'd already tapped I'm here (from meet − 10) before you both agreed →
// your ✓ stands (A fact stands, rule 7); the date still doesn't count for the other.
function ScreenCalledOffTogether({ name = 'Leonie', matchAgain = null, youHere = false }) {
  return <ProofOutcome name={name} badge="check" title={<>You called it off <em>together</em></>} body={<>Your chat with {name} is closed.</>}
    rows={[youHere ? proofRow.confirmed : { i: 'shield-check', good: true, t: <><strong style={PROOF_B}>This date doesn't count for either of you.</strong></> }, proofRow.searchOpen]}
    extra={<MatchAgainQuestion name={name} initial={matchAgain}/>}/>;
}

// ── ScreenCallOffExpired ──
// F6 · request expired at the meet time — requester.
function ScreenCallOffExpired({ name = 'Leonie' }) {
  return <ProofOutcome name={name} tone="blush" badge="clock" title={<>No answer from <em>{name}</em></>} body={<>{name} didn't answer by {IMHERE_WINDOW.meet}, so the date counts as your cancel.</>}
    rows={[proofRow.notConfirmed, proofRow.neverAgain(name), proofRow.searchOpen]}/>;
}

Object.assign(window, { CallOffCard, CallOffCancelSheet, MatchAgainQuestion, ScreenCalledOffTogether, ScreenCallOffExpired });
