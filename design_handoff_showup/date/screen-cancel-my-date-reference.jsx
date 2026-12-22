// ═════════════════════════════════════════════════════════════
// Date 07 — Cancel my date · REFERENCE IMPLEMENTATION · rebuild for the proof rework (10 Dec 2026)
// Extracted from ui_kits/show-up/screens-date-proof.jsx, state of 10 Dec 2026.
// The kit is the source of truth; re-extract, never edit here.
// Rules: design_handoff_showup/showup-proof-rules.md §7 · story: date/tickets/07-cancel-my-date.md
//
// FRAMES ON THE SPEC SHEET
//   A  Sheet — chat not open yet           <ScreenCancelConfirm/>
//   B  Message written                     <ScreenCancelConfirm initialNote="I'm so sorry — …"/>
//   C  Sheet — chat open                   <ScreenCancelConfirm chatOpen/>
//   D  From meet − 0:45                    <ScreenCancelConfirm changeClosed/>
//   E  Cancel didn't go through            <ScreenCancelConfirm chatOpen error/>
//   F  You cancelled                       <ScreenCancelledAlone/>
//   G  What {name} sees                    <ScreenPartnerCancelledAlone/>
//   H  …when {name} had tapped I'm here    <ScreenPartnerCancelledAlone confirmed/>
//
// WHAT MATTERS FOR DATE 07
//   CancelDateConfirmSheet — the sheet. The message needs 20–300 characters (trimmed); Cancel my date stays
//                            disabled below 20. Change meet time: a sent time closes the sheet (onTimeSent) and the
//                            Date screen shows the suggestion — the link is gone for good. The in-sheet `sent` state
//                            is a canvas fallback only; in the app the sheet never shows it.
//   ScreenCancelConfirm    — canvas host (blurred screen behind the sheet). Not a screen to build.
//   ProofOutcome           — the ONE outcome screen (badge, title, body, rows, optional top / extra, CTA). Built here,
//                            reused by Date 06, 08, 09, 11 and 12.
//   proofRow               — the shared outcome rows (notConfirmed · neverAgain · searchOpen · confirmed · doesntCount …).
//
// NOT IN THIS FILE — load first:
//   screen-imhere-reference.jsx (Date 03): useProofState, PROOF_BTN
//   screen-end-report-reference.jsx (Date 06): EndErrorBox (with its text prop)
//   TimeChangeSheet → Date 05's change reference (already built; Date 05 update follows)
//   ModalShell → Search · Phone, StatusBar, HomeIndicator, Atmosphere, Avatar, PortraitPlaceholder, Icon, Button → components/shared.jsx
// Order of authority: this file wins on numbers · the ticket wins on behaviour, scope and copy · the PNG wins on nothing.
// ═════════════════════════════════════════════════════════════

// ── ProofOutcome ──
// ─────────────────────────────────────────────────────────────
// Outcome screens — same anatomy as Date 08 (hero → rows → one CTA).
// tone 'lilac' = not on you / thank-you · 'blush' = counts as not confirmed.
// ─────────────────────────────────────────────────────────────
function ProofOutcome({ name = 'Leonie', tone = 'lilac', badge = 'x', title, body, rows = [], extra = null, top = null, cta = 'Find your next date', ctaIcon = 'search', to = null, time = '4:20' }) {
  const dc = window.DCCtx ? React.useContext(window.DCCtx) : null;
  const accent = tone === 'blush' ? 'var(--liq-orange-500)' : 'var(--liq-primary-500)';
  const tint = tone === 'blush' ? 'rgba(254,104,57,0.12)' : 'rgba(129,42,236,0.12)';
  return (
    <div className="su-app" style={{ width: 390, height: 844, position: 'relative', overflow: 'hidden', background: 'var(--liq-bg)', display: 'flex', flexDirection: 'column' }}>
      <Atmosphere variant="hero"/>
      <div style={{ position: 'relative', zIndex: 2 }}><StatusBar time={time}/></div>
      <div className="su-noscroll" style={{ flex: 1, position: 'relative', zIndex: 1, overflowY: 'auto', padding: '8px 20px 0', display: 'flex', flexDirection: 'column' }}>
        <div style={{ padding: '28px 24px', borderRadius: 28, background: tone === 'blush' ? 'var(--su-grad-blush)' : 'var(--su-grad-lilac)', textAlign: 'center' }}>
          <div style={{ position: 'relative', width: 76, height: 76, margin: '0 auto 16px' }}>
            <Avatar name={name} size={76} photoIndex={0}/>
            <div style={{ position: 'absolute', right: -3, bottom: -3, width: 30, height: 30, borderRadius: 9999, background: accent, color: '#fff', border: '3px solid #fff', display: 'flex', alignItems: 'center', justifyContent: 'center', boxShadow: 'var(--liq-shadow-md)' }}><Icon name={badge} size={15} stroke={2.6}/></div>
          </div>
          <h2 className="su-underlined" style={{ fontFamily: 'var(--liq-font-serif)', fontWeight: 700, fontSize: 27, color: 'var(--liq-fg)', margin: '0 0 12px', lineHeight: 1.15, letterSpacing: '-0.01em', textWrap: 'balance' }}>{title}</h2>
          {body && <p style={{ fontSize: 14, color: 'var(--liq-fg-muted)', margin: 0, lineHeight: 1.55, textWrap: 'pretty' }}>{body}</p>}
        </div>
        {top && <div style={{ marginTop: 16 }}>{top}</div>}
        <div style={{ marginTop: 16, display: 'flex', flexDirection: 'column', gap: 10 }}>
          {rows.map((row, i) => (
            <div key={i} style={{ display: 'flex', gap: 12, padding: 14, borderRadius: 14, background: '#fff', border: '1px solid var(--liq-border-soft)' }}>
              <div style={{ width: 36, height: 36, borderRadius: 12, flex: 'none', background: row.good ? 'rgba(0,171,85,0.12)' : tint, color: row.good ? '#0A7A47' : accent, display: 'flex', alignItems: 'center', justifyContent: 'center' }}><Icon name={row.i} size={18} stroke={2}/></div>
              <div style={{ fontSize: 13.5, color: 'var(--liq-fg)', lineHeight: 1.45, alignSelf: 'center' }}>{row.t}</div>
            </div>
          ))}
        </div>
        {extra}
        <div style={{ flex: 1, minHeight: 14 }}></div>
        <div style={{ paddingBottom: 6 }}>
          <Button variant="sunset" size="lg" fullWidth leading={ctaIcon ? <Icon name={ctaIcon} size={18} stroke={2.4}/> : null} onClick={() => to && dc && dc.setFocus(to)}>{cta}</Button>
        </div>
      </div>
      <HomeIndicator/>
    </div>
  );
}

// ── PROOF_B ──
const PROOF_B = { color: 'var(--liq-fg)', fontWeight: 700 };

// ── proofRow ──
const proofRow = {
  notConfirmed: { i: 'calendar', t: <>Counts as <strong style={PROOF_B}>1 of your last 5 dates, not confirmed.</strong></> },
  neverAgain: (n) => ({ i: 'user-x', t: <>You and {n} won't see each other in Search again.</> }),
  searchOpen: { i: 'search', t: <><strong style={PROOF_B}>Search is open again.</strong></> },
  confirmed: { i: 'shield-check', good: true, t: <>Your I'm here stays — <strong style={PROOF_B}>this date counts as confirmed for you.</strong></> },
  doesntCount: { i: 'shield-check', good: true, t: <><strong style={PROOF_B}>This date doesn't count for you.</strong></> },
  review: { i: 'heart', t: <><strong style={PROOF_B}>Head into the review</strong> and tell us how it went — it takes a minute.</> },
  afterReview: { i: 'search', t: <>Once the review is done, you're free to <strong style={PROOF_B}>search for your next date.</strong></> },
};

// ── CancelDateConfirmSheet ──
// ─────────────────────────────────────────────────────────────
// F2 · Cancel my date sheet (renamed from Cancel this date / Cancel alone, 8 Dec 2026). Penalty language removed (1 Dec 2026).
// Old penalty-guard sheet: CancelDateConfirmSheetLegacy (screens-date.jsx, Retired section).
// changeClosed: from meet − 45 (B4) a new time can't be agreed — the tile goes.
// ─────────────────────────────────────────────────────────────
// 8 Dec 2026 (user): renamed "Cancel my date"; a message to {name} is required (she sees it on
// "{name} had to cancel"). Once you request another time here, cancelling is gone for good —
// the date stays as planned and the way out is the chat (Call it off together).
function CancelDateConfirmSheet({ name = 'Leonie', place = 'Café Krone', when = 'Tonight · 19:00', onKeep, onConfirm, onMessage, review = false, chatOpen = false, error = false, initialSent = null, changeClosed = false, initialNote = '', onTimeSent = null }) {
  const [picker, setPicker] = useProofState(null);
  const [sent, setSent] = useProofState(initialSent);
  const [note, setNote] = useProofState(initialNote);
  // 10 Dec 2026 (user): the message needs at least 20 characters (trimmed) and at most 300.
  const NOTE_MIN = 20, NOTE_MAX = 300;
  const canCancel = note.trim().length >= NOTE_MIN;
  const showMessage = chatOpen || changeClosed;
  const talk = onMessage || onKeep;
  const strong = { color: 'var(--liq-fg)', fontWeight: 700 };
  const reasons = [
    { icon: 'smile', text: <>Almost every date leaves you <strong style={strong}>glad you went</strong>. The hard part is only the front door.</> },
    { icon: 'heart', text: <>{name} chose <em>you</em> out of everyone. That's rare — showing up honours it.</> },
    { icon: 'star',  text: <>You'll go to sleep <strong style={strong}>proud you stayed real</strong> and kept your word.</> },
  ];
  const body = (
    <div style={{ padding: '10px 0 26px', display: 'flex', flexDirection: 'column' }}>
      <div style={{ position: 'relative', margin: '6px 20px 0', borderRadius: 24, overflow: 'hidden' }}>
        <PortraitPlaceholder name={name} height={244} radius={24} label={false} photoIndex={0} objectPosition="center 22%"/>
        <div style={{ position: 'absolute', inset: 0, borderRadius: 24, pointerEvents: 'none', background: 'linear-gradient(180deg, rgba(29,17,41,0) 38%, rgba(29,17,41,0.78) 100%)' }}></div>
        <div style={{ position: 'absolute', left: 18, right: 18, bottom: 16 }}>
          <div style={{ display: 'inline-flex', alignItems: 'center', gap: 6, marginBottom: 8, padding: '5px 11px', borderRadius: 999, background: 'rgba(255,255,255,0.16)', backdropFilter: 'blur(6px)', border: '1px solid rgba(255,255,255,0.28)' }}>
            <Icon name="calendar" size={13} stroke={2.4} style={{ color: '#fff' }}/>
            <span style={{ fontSize: 11.5, fontWeight: 700, color: '#fff' }}>{when} · {place}</span>
          </div>
          <div style={{ fontFamily: 'var(--liq-font-serif)', fontWeight: 700, fontSize: 24, color: '#fff', letterSpacing: '-0.01em', lineHeight: 1.1 }}>{name} is counting on you.</div>
        </div>
      </div>
      <div style={{ padding: '20px 24px 0', textAlign: 'center' }}>
        <h3 style={{ fontFamily: 'var(--liq-font-serif)', fontWeight: 700, fontSize: 27, letterSpacing: '-0.01em', margin: '0 0 10px', color: 'var(--liq-fg)', lineHeight: 1.14 }}>Cancel <em>your date?</em></h3>
        <p style={{ fontSize: 15, color: 'var(--liq-fg-muted)', margin: '0 auto', lineHeight: 1.55, maxWidth: 330, textWrap: 'pretty' }}>{name} cleared the evening and is looking forward to meeting <em>you</em>. Cancelling lands on {name}'s side of the screen.</p>
      </div>
      <div style={{ display: 'flex', flexDirection: 'column', gap: 10, padding: '20px 24px 0' }}>
        {reasons.map((r, i) => (
          <div key={i} style={{ display: 'flex', alignItems: 'flex-start', gap: 13, padding: '13px 15px', borderRadius: 16, background: 'var(--su-grad-lilac)', border: '1px solid var(--liq-border-soft)' }}>
            <div style={{ flex: 'none', width: 34, height: 34, borderRadius: 11, marginTop: 1, background: 'rgba(129,42,236,0.10)', display: 'flex', alignItems: 'center', justifyContent: 'center' }}><Icon name={r.icon} size={18} stroke={2.2} style={{ color: 'var(--liq-primary-500)' }}/></div>
            <p style={{ margin: 0, fontSize: 13.5, lineHeight: 1.5, color: 'var(--liq-fg-muted)', textAlign: 'left' }}>{r.text}</p>
          </div>
        ))}
      </div>
      <div style={{ padding: '18px 24px 0' }}>
        <div style={{ padding: '16px 16px 15px', borderRadius: 18, background: 'var(--su-grad-blush)', border: '1px solid rgba(254,104,57,0.18)', display: 'flex', flexDirection: 'column', gap: 10 }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: 9 }}>
            <Icon name="message-circle" size={17} stroke={2.3} style={{ color: 'var(--liq-orange-500)', flex: 'none' }}/>
            <span style={{ fontSize: 13.5, fontWeight: 800, color: 'var(--liq-fg)', textWrap: 'pretty' }}>Sometimes life happens — find a solution with {name}!</span>
          </div>
          {!changeClosed && (sent ? (
            <div style={{ display: 'flex', alignItems: 'flex-start', gap: 9, padding: '12px 13px', borderRadius: 14, background: '#fff', border: '1px solid var(--liq-border-soft)' }}>
              <Icon name="check" size={16} stroke={2.6} style={{ color: 'var(--liq-success-fg)', flex: 'none', marginTop: 1 }}/>
              <span style={{ fontSize: 13, lineHeight: 1.45, color: 'var(--liq-fg)', textWrap: 'pretty' }}><strong style={{ fontWeight: 700 }}>{sent.value}</strong> requested. Waiting for {name} to agree — until then your date stays as planned.</span>
            </div>
          ) : (<>
            <p style={{ margin: 0, fontSize: 13, lineHeight: 1.5, color: 'var(--liq-fg-muted)', textWrap: 'pretty' }}>Would a later time work? Request it — if {name} agrees, your date goes ahead.</p>
            <button onClick={() => setPicker('time')} style={{ padding: '14px 8px', borderRadius: 16, background: '#fff', cursor: 'pointer', border: '1px solid var(--liq-border-soft)', display: 'flex', flexDirection: 'column', alignItems: 'center', gap: 6, fontFamily: 'var(--liq-font-sans)', fontSize: 13, fontWeight: 600, color: 'var(--liq-fg)' }}>
              <Icon name="clock" size={18} stroke={2} style={{ color: 'var(--liq-primary-500)' }}/>Change meet time
            </button>
          </>))}
          {showMessage && (<>
            <p style={{ margin: 0, fontSize: 13, lineHeight: 1.5, color: 'var(--liq-fg-muted)', textWrap: 'pretty' }}>Talk to {name} first — if you both agree, it won't count for either of you.</p>
            <button onClick={talk} style={{ width: '100%', minHeight: 48, borderRadius: 14, cursor: 'pointer', display: 'inline-flex', alignItems: 'center', justifyContent: 'center', gap: 8, background: '#fff', border: '1px solid rgba(254,104,57,0.35)', color: 'var(--liq-orange-500)', fontFamily: 'var(--liq-font-sans)', fontWeight: 700, fontSize: 15 }}>
              <Icon name="message-circle" size={17} stroke={2.4}/> Message {name}
            </button>
          </>)}
        </div>
      </div>
      {!sent && <>
      <div style={{ padding: '16px 24px 0' }}>
        <div style={{ display: 'flex', alignItems: 'flex-start', gap: 11, padding: '14px 16px', borderRadius: 14, background: 'rgba(245,158,11,0.09)', border: '1px solid rgba(217,119,6,0.28)' }}>
          <Icon name="calendar" size={17} stroke={2.3} style={{ color: '#b45309', flexShrink: 0, marginTop: 1 }}/>
          <span style={{ fontSize: 13, color: '#78350f', lineHeight: 1.5, fontWeight: 600, textWrap: 'pretty' }}>Counts as one of your last 5 dates, not confirmed.</span>
        </div>
      </div>
      <div style={{ padding: '18px 24px 0' }}>
        <div style={{ fontSize: 14, fontWeight: 700, color: 'var(--liq-fg)', marginBottom: 4 }}>Tell {name} why</div>
        <div style={{ fontSize: 12.5, color: 'var(--liq-fg-muted)', marginBottom: 8, lineHeight: 1.45 }}>Required, at least 20 characters. {name} sees this message with your cancellation.</div>
        <textarea id="su-cancel-note" rows={3} maxLength={NOTE_MAX} value={note} onChange={e => setNote(e.target.value.slice(0, NOTE_MAX))} placeholder={`Explain why and say sorry to ${name}…`}
          style={{ width: '100%', boxSizing: 'border-box', borderRadius: 16, border: '1.5px solid var(--liq-border)', background: '#fff', padding: '12px 14px', fontFamily: 'var(--liq-font-sans)', fontSize: 14.5, lineHeight: 1.45, color: 'var(--liq-fg)', resize: 'none', outline: 'none' }}/>
        <div style={{ marginTop: 6, textAlign: 'right', fontSize: 12, fontWeight: 600, fontVariantNumeric: 'tabular-nums', color: note.length >= 280 ? 'var(--liq-danger-fg)' : 'var(--liq-fg-subtle)' }}>{note.length}/{NOTE_MAX}</div>
      </div>
      </>}
      <div style={{ display: 'flex', flexDirection: 'column', gap: 10, padding: '20px 24px 0' }}>
        {error && <EndErrorBox text="Couldn't cancel the date. Check your connection and try again."/>}
        <button onClick={onKeep} style={{ ...PROOF_BTN.primary, minHeight: 54, boxShadow: 'var(--liq-shadow-violet)' }}>Keep my date</button>
        {sent ? (
          <p style={{ margin: 0, padding: '0 8px', textAlign: 'center', fontSize: 12.5, color: 'var(--liq-fg-muted)', lineHeight: 1.5, textWrap: 'pretty' }}>You suggested another time, so cancelling is no longer possible. If it doesn't work out, call it off together with {name} in the chat.</p>
        ) : (<>
        <button onClick={canCancel ? () => onConfirm && onConfirm({ note }) : undefined} disabled={!canCancel} style={{ width: '100%', minHeight: 44, cursor: canCancel ? 'pointer' : 'default', opacity: canCancel ? 1 : 0.45, background: 'transparent', border: 'none', color: '#dc2626', fontFamily: 'var(--liq-font-sans)', fontWeight: 600, fontSize: 14.5, textDecoration: 'underline', textUnderlineOffset: 3 }}>Cancel my date</button>
        <p style={{ margin: 0, padding: '0 8px', textAlign: 'center', fontSize: 12, fontWeight: 700, color: '#dc2626', lineHeight: 1.4, textWrap: 'pretty' }}>This can't be undone — your date is off and you and {name} won't see each other in Search again.</p>
        </>)}
      </div>
    </div>
  );
  const pickerEl = picker === 'time' ? <TimeChangeSheet name={name} onClose={() => setPicker(null)} onSend={(v) => { setPicker(null); if (onTimeSent) onTimeSent(v); else setSent({ kind: 'time', value: v }); }}/> : null; // 8 Dec 2026: sent → straight back to the main screen
  if (review) {
    return (
      <div style={{ width: '100%', background: 'var(--liq-bg)', borderRadius: '28px 28px 0 0', boxShadow: '0 -8px 32px rgba(46,1,71,0.18)', overflow: 'hidden' }}>
        <div style={{ display: 'flex', justifyContent: 'center', padding: '8px 0 0' }}><div style={{ width: 36, height: 4, borderRadius: 999, background: 'var(--liq-fg-faint)' }}></div></div>
        {body}{pickerEl}
      </div>
    );
  }
  return <><ModalShell onCancel={onKeep}>{body}</ModalShell>{pickerEl}</>;
}

// ── ScreenCancelConfirm ──
function ScreenCancelConfirm({ name = 'Leonie', chatOpen = false, error = false, initialSent = null, changeClosed = false, initialNote = '' }) {
  const dc = window.DCCtx ? React.useContext(window.DCCtx) : null;
  return (
    <div className="su-app" style={{ width: 390, minHeight: 844, position: 'relative', overflow: 'hidden', background: 'var(--liq-bg)', display: 'flex', flexDirection: 'column' }}>
      <StatusBar time="4:20"/>
      <div style={{ padding: '6px 18px 10px', filter: 'blur(2px)', opacity: 0.85 }}>
        <div style={{ display: 'flex', alignItems: 'center', gap: 12, padding: '10px 0 4px' }}>
          <div style={{ width: 46, height: 46, borderRadius: 14, background: 'var(--liq-bg-raised)' }}></div>
          <div style={{ display: 'flex', flexDirection: 'column', gap: 7 }}>
            <div style={{ width: 150, height: 12, borderRadius: 999, background: 'var(--liq-bg-raised)' }}></div>
            <div style={{ width: 96, height: 10, borderRadius: 999, background: 'var(--liq-border-soft)' }}></div>
          </div>
        </div>
      </div>
      <CancelDateConfirmSheet name={name} review chatOpen={chatOpen} error={error} initialSent={initialSent} changeClosed={changeClosed} initialNote={initialNote} onKeep={() => {}} onTimeSent={() => dc && dc.setFocus('match-chat/change-early-sent')} onConfirm={() => dc && dc.setFocus('match-chat/cancel-alone-result')}/>
      <HomeIndicator/>
    </div>
  );
}

// ── ScreenCancelledAlone ──
// F7 · canceller after Cancel my date (was "Cancel alone", renamed 8 Dec 2026). No review (rule 9).
function ScreenCancelledAlone({ name = 'Leonie' }) {
  return <ProofOutcome name={name} tone="blush" badge="x" title={<>Date <em>cancelled</em></>} body={<>We've let {name} know and shown {name} your message.</>}
    rows={[proofRow.notConfirmed, proofRow.neverAgain(name), proofRow.searchOpen]}/>;
}

// ── CANCEL_SAMPLE_NOTE ──
// F8 · the other side of Cancel alone · K1 confirmed = they had already tapped I'm here.
// 8 Dec 2026 (user): the canceller must explain — "{name} had to cancel" + their message on screen.
const CANCEL_SAMPLE_NOTE = "I'm so sorry — my daughter got sick and I need to stay home tonight. I was really looking forward to meeting you.";

// ── ScreenPartnerCancelledAlone ──
function ScreenPartnerCancelledAlone({ name = 'Leonie', confirmed = false, note = CANCEL_SAMPLE_NOTE }) {
  const quote = (
    <div style={{ padding: '14px 16px', borderRadius: 18, background: '#fff', border: '1px solid var(--liq-border-soft)', display: 'flex', flexDirection: 'column', gap: 6 }}>
      <span style={{ fontSize: 11, fontWeight: 800, letterSpacing: '0.06em', textTransform: 'uppercase', color: 'var(--liq-fg-subtle)' }}>{name}'s message</span>
      <span style={{ fontSize: 14.5, lineHeight: 1.5, color: 'var(--liq-fg)', textWrap: 'pretty' }}>“{note}”</span>
    </div>
  );
  return <ProofOutcome name={name} badge="x" title={<>{name} <em>had to cancel</em></>}
    body={confirmed ? <>You were already at the meeting point.</> : <>You made room in your day and were ready to show up.</>}
    top={quote}
    rows={[confirmed ? proofRow.confirmed : proofRow.doesntCount, proofRow.neverAgain(name), proofRow.searchOpen]}/>;
}

Object.assign(window, { ProofOutcome, proofRow, CancelDateConfirmSheet, ScreenCancelConfirm, ScreenCancelledAlone, ScreenPartnerCancelledAlone });
