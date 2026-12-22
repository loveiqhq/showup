// ═════════════════════════════════════════════════════════════
// ADDENDUM 1 (13 Dec 2026): ImHereErrorSheet kind 'approx' (Precise location off) · CoordinateModule hereClosed
// (the {name}-is-here card after meet + 30) · DateStatusBar endFrom (Date 06). Re-extracted from the kit.
// Date 03 — I'm here · REFERENCE IMPLEMENTATION
// Replaces screen-checkin-reference.jsx (Arrival check-in, retired 8 Dec 2026).
// Extracted from ui_kits/show-up/screens-date-proof.jsx and screens-date-chat.jsx
// (state of 8 Dec 2026). The kit is the source of truth; this file is regenerated
// from it, never edited by hand. Rules: design_handoff_showup/showup-proof-rules.md §4–§5.
//
// What this ticket builds (spec sheet frames A–Q):
//   ImHereBar            — footer slot until your own I'm here · when: 'before' | 'open' | 'closed'
//   ImHereLocatingSheet  — tap → checking location (no guard)
//   ImHereErrorSheet     — kind: 'nofix' | 'far' | 'save' · nothing is stored · Try again · Show your code instead
//   ImHereCode           — PLACEHOLDER pattern only. The real code is a signed token from the server (per date + person)
//   ImHereQrSheet        — confirmed (first to tap) · confirmed=false ("Show your code instead") · arrived (from the bar's "{name} is here")
//   PartnerHereGuard     — "{name} is here" — confirms the other person, no undo
//   ImHereScanner        — scan the other's code · error = scan failed / wrong code
//   BothHereSheet        — both confirmed + one ice breaker each (content: Date 10)
//   ImHereFirstSheet     — "Tap I'm here first" — shown by Report a problem before your own I'm here (wired by Date 06)
//   useImHere            — the ONE state: state 'none' | 'you' | 'both', met, popup, partnerArrived(), tap(), scan()
//   DateStatusBar        — footer after your own I'm here: "Is {name} with you?" · {name} is here · End date (End date → Date 06)
//   CoordinateModule     — ONLY the `unread.arrival` branch is this ticket ("{name} is here" card for the other
//                          person: I'm here · Scan {name}'s code). Locked / available / requests / call-off are Date 01 / 05 / 11.
//
// Wiring in ScreenMatchCoord (Date 01 owns the screen):
//   const here = useImHere({ name, initialMet: metConfirmed, initialState: hereState || (checkInFlow ? 'none' : 'you'),
//                            initialPopup: initialHerePopup, partnerHere: partnerHere || !!(coordUnread && coordUnread.arrival) });
//   footer: here.state !== 'none'
//     ? <DateStatusBar onWrap={openEndDate} onShowCode={here.state === 'you' && !here.met ? here.partnerArrived : null}/>
//     : <ImHereBar when={win} onTap={here.tap} onScan={here.scan}/>
//   <CoordinateModule … youHere={here.state !== 'none'} onImHere={here.tap} onScan={here.scan}/>
//   {here.sheets}
//
// Kit frame props: see the spec sheet's frame list (all ScreenMatchCoord with hereWindow / hereState / initialHerePopup).
// Sample times: window 18:50–19:30 for a 19:00 date (IMHERE_WINDOW). Real values come from the date payload.
//
// Consumed, not built here:
//   ScreenMatchCoord, the footer slot → Date 01 · CHAT_REASONS / reasonFor / REASON_TONES → Date 02
//   DateWrapSheet, ReportProblemSheet → Date 06 · MatchMateCard / ice-breakers → Date 10
//   Phone · Card · Icon · Avatar · Button → design_handoff_showup/components/shared.jsx · ModalShell → Search (already built)
//   ReasonBadge · ChangeRetryLine (inside CoordinateModule) → Date 02 / Date 05
//
// Read values from here, not from the PNG.
// ═════════════════════════════════════════════════════════════

const { useState: useProofState, useEffect: useProofEffect } = React;

const IMHERE_WINDOW = { from: '18:50', until: '19:30', meet: '19:00', radius: 50 };

const PROOF_BTN = {
  primary: { width: '100%', minHeight: 56, borderRadius: 18, border: 'none', cursor: 'pointer', background: 'var(--su-grad-sunset)', color: '#fff', fontFamily: 'var(--liq-font-sans)', fontWeight: 700, fontSize: 16.5, boxShadow: 'var(--liq-shadow-cta)', display: 'inline-flex', alignItems: 'center', justifyContent: 'center', gap: 9 },
  secondary: { width: '100%', minHeight: 50, borderRadius: 16, cursor: 'pointer', background: '#fff', border: '1px solid var(--liq-border-soft)', fontFamily: 'var(--liq-font-sans)', fontWeight: 700, fontSize: 14.5, color: 'var(--liq-fg)', display: 'inline-flex', alignItems: 'center', justifyContent: 'center', gap: 8 },
  quiet: { minHeight: 44, padding: '0 16px', background: 'transparent', border: 'none', cursor: 'pointer', fontFamily: 'var(--liq-font-sans)', fontWeight: 600, fontSize: 14, color: 'var(--liq-fg-muted)' },
};

function ProofSheetHero({ icon, tint = 'rgba(129,42,236,0.12)', color = 'var(--liq-primary-500)', title, body, pulse = false }) {
  return (
    <div style={{ display: 'flex', flexDirection: 'column', alignItems: 'center', textAlign: 'center' }}>
      <div style={{ position: 'relative', width: 80, height: 80, borderRadius: 9999, margin: '8px 0 0', background: tint, color, display: 'flex', alignItems: 'center', justifyContent: 'center' }}>
        {pulse && <span className="su-pulse-ring" style={{ position: 'absolute', inset: 0, borderRadius: 9999, background: color, opacity: 0.35 }}></span>}
        <Icon name={icon} size={34} stroke={2.2} style={{ position: 'relative' }}/>
      </div>
      <h3 style={{ fontFamily: 'var(--liq-font-serif)', fontWeight: 700, fontSize: 26, letterSpacing: '-0.01em', margin: '16px 0 8px', color: 'var(--liq-fg)', lineHeight: 1.15, maxWidth: 310, textWrap: 'pretty' }}>{title}</h3>
      {body && <p style={{ fontSize: 15, color: 'var(--liq-fg-muted)', margin: '0 0 22px', lineHeight: 1.5, maxWidth: 310, textWrap: 'pretty' }}>{body}</p>}
    </div>
  );
}

// ─────────────────────────────────────────────────────────────
// A1–A5 · I'm here bar — replaces the Check-in bar. Enabled meet − 10 → meet + 30.
// No End date link (End only after your own I'm here, rule 6).
// when: 'before' · 'open' · 'closed' (after + 30, not tapped — scan still works, rule 5)
// ─────────────────────────────────────────────────────────────
function ImHereBar({ name = 'Leonie', when = 'open', onTap, onScan }) {
  const W = IMHERE_WINDOW;
  const closed = when === 'closed', before = when === 'before';
  return (
    <div style={{ padding: '16px 16px 14px', display: 'flex', flexDirection: 'column', gap: 12, background: 'rgba(29,17,41,0.86)', backdropFilter: 'blur(20px)', WebkitBackdropFilter: 'blur(20px)', borderRadius: '22px 22px 0 0', boxShadow: '0 -6px 24px rgba(29,17,41,0.22)' }}>
      <div style={{ display: 'flex', alignItems: 'center', gap: 14 }}>
        <div style={{ width: 46, height: 46, borderRadius: 14, flex: 'none', background: 'rgba(255,255,255,0.12)', color: '#fff', display: 'flex', alignItems: 'center', justifyContent: 'center' }}>
          <Icon name="map-pin" size={22} stroke={2.2}/>
        </div>
        <div style={{ flex: 1, minWidth: 0 }}>
          <div style={{ fontFamily: 'var(--liq-font-serif)', fontWeight: 700, fontSize: 18, color: '#fff', lineHeight: 1.15 }}>Your date with {name}</div>
          <div style={{ fontSize: 12.5, color: '#fff', lineHeight: 1.4, marginTop: 3, textWrap: 'pretty' }}>
            {closed ? <>The I'm here window has closed. If {name} is with you, scan {name}'s code.</> : <>Tap at your meeting point — from {W.from} to {W.until}.</>}
          </div>
        </div>
        {!closed && (
          <button onClick={before ? undefined : onTap} disabled={before} aria-disabled={before} style={{
            minHeight: 46, padding: '0 18px', borderRadius: 9999, flex: 'none', cursor: before ? 'default' : 'pointer',
            background: before ? 'rgba(255,255,255,0.16)' : 'var(--su-grad-sunset)', color: before ? '#E8DCF5' : '#fff', border: 'none',
            fontFamily: 'var(--liq-font-sans)', fontWeight: 800, fontSize: 15, boxShadow: before ? 'none' : 'var(--liq-shadow-cta)',
          }}>{before ? `From ${W.from}` : "I'm here"}</button>
        )}
      </div>
      {closed && (
        <button onClick={onScan} style={{ minHeight: 46, borderRadius: 9999, cursor: 'pointer', background: 'rgba(255,255,255,0.12)', border: '1px solid rgba(255,255,255,0.28)', color: '#fff', fontFamily: 'var(--liq-font-sans)', fontWeight: 700, fontSize: 14.5, display: 'inline-flex', alignItems: 'center', justifyContent: 'center', gap: 8 }}>
          <Icon name="camera" size={17} stroke={2.2}/> Scan {name}'s code
        </button>
      )}
    </div>
  );
}

// A6 retired: no guard. Tap → locating → result.
function ImHereLocatingSheet({ place = 'Cafe Krone', onCancel }) {
  return (
    <ModalShell onCancel={onCancel}>
      <div style={{ padding: '14px 24px 26px' }}>
        <ProofSheetHero icon="map-pin" pulse title="Checking your location…" body={<>Stay at your meeting point, {place}. This takes a few seconds.</>}/>
        <button onClick={onCancel} style={PROOF_BTN.secondary}>Cancel</button>
      </div>
    </ModalShell>
  );
}

// A7 no fix · A8 too far (> 50 m) · A9 not saved. Nothing is stored.
function ImHereErrorSheet({ kind = 'nofix', name = 'Leonie', place = 'Cafe Krone', partnerHere = false, onRetry, onAlt, onClose }) {
  const copy = {
    nofix: { icon: 'map-pin', title: "We couldn't find your location", body: 'Check your signal, then try again.' },
    // 6 Dec 2026 (user): no exact distance — just too far.
    far:   { icon: 'navigation', title: "You're too far away from the meeting point", body: <>Move closer to {place} and try again.</> },
    save:  { icon: 'alert-circle', title: "Couldn't save your I'm here", body: 'Check your connection and try again.' },
    // 13 Dec 2026 (user): the phone shares only an approximate location — the 50 m check can't work,
    // so never say "move closer". Open settings replaces Try again.
    approx: { icon: 'map-pin', title: 'Precise location is off', body: <>I'm here needs your precise location to check you're at {place}. Turn it on for Show Up, or show your code instead.</> },
  }[kind];
  return (
    <ModalShell onCancel={onClose}>
      <div style={{ padding: '14px 24px 22px' }}>
        <ProofSheetHero icon={copy.icon} tint="rgba(251,50,59,0.10)" color="var(--liq-danger)" title={copy.title} body={copy.body}/>
        <div style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
          <button onClick={onRetry} style={PROOF_BTN.primary}>{kind === 'approx' ? 'Open settings' : 'Try again'}</button>
          {kind !== 'save' && (
            <button onClick={onAlt} style={PROOF_BTN.secondary}>
              <Icon name={partnerHere ? 'camera' : 'users'} size={17} stroke={2.2}/>{partnerHere ? `Scan ${name}'s code` : 'Show your code instead'}
            </button>
          )}
          <button onClick={onClose} style={{ ...PROOF_BTN.quiet, alignSelf: 'center' }}>Not now</button>
        </div>
      </div>
    </ModalShell>
  );
}

// Code placeholder — deterministic pattern with three finder squares. The real
// code comes from the backend (signed, per date + person).
function ImHereCode({ size = 200 }) {
  const n = 21, cell = size / n;
  const finder = (r, c) => (r < 7 && c < 7) || (r < 7 && c >= n - 7) || (r >= n - 7 && c < 7);
  const finderOn = (r, c) => { const y = r >= n - 7 ? r - (n - 7) : r, x = c >= n - 7 ? c - (n - 7) : c; return Math.max(Math.abs(y - 3), Math.abs(x - 3)) !== 2; };
  const cells = [];
  for (let r = 0; r < n; r++) for (let c = 0; c < n; c++) {
    const on = finder(r, c) ? finderOn(r, c) : ((r * 7 + c * 13 + r * c) % 5 < 2);
    if (on) cells.push(<rect key={r + '-' + c} x={c * cell} y={r * cell} width={cell + 0.3} height={cell + 0.3} fill="#1D1129"/>);
  }
  return <svg width={size} height={size} viewBox={`0 0 ${size} ${size}`} aria-label="Your I'm here code" role="img">{cells}</svg>;
}

// A11 · first to tap (confirmed) · 3b · "Show your code instead" (not confirmed yet)
// arrived (4 Dec 2026): opened from the bar's "{name} is here" — she's with you, so the sheet
// asks {name} to scan; "Confirm {name} is here instead" covers a dead phone. 8 Dec 2026: no pronouns.
function ImHereQrSheet({ name = 'Leonie', confirmed = true, arrived = false, onClose, onPartnerHere }) {
  return (
    <ModalShell onCancel={onClose}>
      <div style={{ padding: '14px 24px 22px', display: 'flex', flexDirection: 'column', alignItems: 'center', textAlign: 'center' }}>
        {confirmed && !arrived && (
          <div style={{ display: 'inline-flex', alignItems: 'center', gap: 6, padding: '5px 12px', borderRadius: 9999, background: 'rgba(0,171,85,0.12)', color: 'var(--liq-success-fg)', fontSize: 12, fontWeight: 800, letterSpacing: 0.05, textTransform: 'uppercase', marginTop: 6 }}>
            <Icon name="check" size={13} stroke={3}/> Confirmed
          </div>
        )}
        <h3 style={{ fontFamily: 'var(--liq-font-serif)', fontWeight: 700, fontSize: 26, letterSpacing: '-0.01em', margin: '12px 0 6px', color: 'var(--liq-fg)', lineHeight: 1.15, textWrap: 'pretty' }}>{arrived ? <>Let {name} <em>scan your code</em></> : confirmed ? <>You're <em>here</em></> : <>Show {name} <em>your code</em></>}</h3>
        <p style={{ fontSize: 14.5, color: 'var(--liq-fg-muted)', margin: '0 0 16px', lineHeight: 1.5, maxWidth: 310, textWrap: 'pretty' }}>
          {arrived ? <>When {name} scans this, you're both confirmed.</> : confirmed ? <>We've let {name} know. When {name} arrives, let {name} scan this.</> : <>Your location couldn't confirm you. When {name} scans this, you're both confirmed.</>}
        </p>
        <div style={{ padding: 16, borderRadius: 22, background: '#fff', border: '1px solid var(--liq-border-soft)', boxShadow: 'var(--liq-shadow-sm)' }}>
          <ImHereCode size={196}/>
        </div>
        <div style={{ fontSize: 12.5, color: 'var(--liq-fg-subtle)', margin: '10px 0 18px', fontWeight: 600 }}>Only works for this date, tonight.</div>
        <button onClick={onClose} style={PROOF_BTN.primary}>Done</button>
        {confirmed && <button onClick={onPartnerHere} style={{ ...PROOF_BTN.quiet, marginTop: 6 }}>Confirm {name} is here instead</button>}
      </div>
    </ModalShell>
  );
}

// A13 · "{name} is here" guard — the one deliberate step: it confirms the other person.
function PartnerHereGuard({ name = 'Leonie', onNotYet, onYes }) {
  return (
    <ModalShell onCancel={onNotYet}>
      <div style={{ padding: '14px 24px 22px' }}>
        <ProofSheetHero icon="users" title={<>Confirm {name} is here?</>} body={<>This confirms {name} came. It can't be undone.</>}/>
        <div style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
          <button onClick={onNotYet} style={{ ...PROOF_BTN.secondary, color: 'var(--liq-fg-muted)' }}>Not yet</button>
          <button onClick={onYes} style={PROOF_BTN.primary}>Yes, {name} is here</button>
        </div>
      </div>
    </ModalShell>
  );
}

// A12 · scanner — second person (main path when their GPS fails). error = scan failed / wrong code.
function ImHereScanner({ name = 'Leonie', error = false, onCancel, onSuccess, onRetry }) {
  const corner = (pos) => ({ position: 'absolute', width: 34, height: 34, borderColor: '#fff', borderStyle: 'solid', borderWidth: 0, ...pos });
  return (
    <div style={{ position: 'absolute', inset: 0, zIndex: 20, background: 'radial-gradient(120% 80% at 50% 40%, #3b3346 0%, #1a1420 70%)', display: 'flex', flexDirection: 'column' }}>
      <div style={{ height: 54 }}></div>
      <div style={{ display: 'flex', alignItems: 'center', gap: 10, padding: '0 14px' }}>
        <button onClick={onCancel} aria-label="Close" style={{ width: 44, height: 44, borderRadius: 9999, background: 'rgba(255,255,255,0.14)', color: '#fff', border: 'none', cursor: 'pointer', display: 'flex', alignItems: 'center', justifyContent: 'center', flex: 'none' }}><Icon name="x" size={20} stroke={2.4}/></button>
        <div style={{ fontFamily: 'var(--liq-font-serif)', fontWeight: 700, fontSize: 21, color: '#fff', lineHeight: 1.2 }}>Scan {name}'s code</div>
      </div>
      <div style={{ flex: 1, display: 'flex', flexDirection: 'column', alignItems: 'center', justifyContent: 'center', gap: 22, padding: '0 28px' }}>
        <button onClick={error ? undefined : onSuccess} aria-label="Viewfinder" style={{ position: 'relative', width: 250, height: 250, borderRadius: 24, background: 'rgba(255,255,255,0.04)', border: 'none', cursor: error ? 'default' : 'pointer' }}>
          <span style={corner({ top: 0, left: 0, borderTopWidth: 4, borderLeftWidth: 4, borderTopLeftRadius: 22 })}></span>
          <span style={corner({ top: 0, right: 0, borderTopWidth: 4, borderRightWidth: 4, borderTopRightRadius: 22 })}></span>
          <span style={corner({ bottom: 0, left: 0, borderBottomWidth: 4, borderLeftWidth: 4, borderBottomLeftRadius: 22 })}></span>
          <span style={corner({ bottom: 0, right: 0, borderBottomWidth: 4, borderRightWidth: 4, borderBottomRightRadius: 22 })}></span>
          {!error && <span style={{ position: 'absolute', left: 22, right: 22, top: '50%', height: 2, background: 'var(--liq-orange-500)', boxShadow: '0 0 12px var(--liq-orange-500)' }}></span>}
        </button>
        {error ? (
          <div style={{ display: 'flex', flexDirection: 'column', alignItems: 'stretch', gap: 12, width: '100%' }}>
            <div role="alert" style={{ display: 'flex', alignItems: 'flex-start', gap: 9, padding: '12px 14px', borderRadius: 14, background: 'rgba(251,50,59,0.18)', border: '1px solid rgba(251,50,59,0.45)' }}>
              <Icon name="alert-circle" size={17} stroke={2.2} style={{ color: '#fff', flex: 'none', marginTop: 1 }}/>
              <span style={{ fontSize: 14, fontWeight: 600, lineHeight: 1.4, color: '#fff', textWrap: 'pretty' }}>That code didn't work. Make sure it's {name}'s code for tonight, then try again.</span>
            </div>
            <button onClick={onRetry} style={PROOF_BTN.primary}>Try again</button>
          </div>
        ) : (
          <p style={{ margin: 0, fontSize: 15, lineHeight: 1.5, color: '#fff', textAlign: 'center', textWrap: 'pretty' }}>Point your camera at the code on {name}'s phone.</p>
        )}
      </div>
      <div style={{ height: 40 }}></div>
    </div>
  );
}

// A14 · both confirmed — after a scan, a "{name} is here" and after both GPS taps.
// Q7: each person gets a different Match Mate ice breaker. Sample only — content
// lives in design_handoff_showup/date/ice-breakers.md (Date 10).
function BothHereSheet({ name = 'Leonie', question = 'What was the best part of your week so far?', onClose }) {
  return (
    <ModalShell onCancel={onClose}>
      <div style={{ padding: '14px 24px 22px' }}>
        <ProofSheetHero icon="users" tint="rgba(0,171,85,0.14)" color="var(--liq-success-fg)" title={<>You're <em>both here</em></>} body={<>Enjoy your date with {name}.</>}/>
        <div style={{ padding: '16px 16px 15px', borderRadius: 18, background: 'var(--su-grad-lilac)', border: '1px solid var(--liq-border-soft)', marginBottom: 18 }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: 7, fontSize: 11.5, fontWeight: 800, letterSpacing: 0.08, textTransform: 'uppercase', color: 'var(--liq-primary-500)', marginBottom: 8 }}>
            <Icon name="sparkles" size={14} stroke={2.4}/> Your ice breaker
          </div>
          <div style={{ fontFamily: 'var(--liq-font-serif)', fontWeight: 700, fontSize: 20, lineHeight: 1.3, color: 'var(--liq-fg)', textWrap: 'pretty' }}>{question}</div>
          <div style={{ fontSize: 12.5, color: 'var(--liq-fg-muted)', marginTop: 8 }}>{name} gets a different one.</div>
        </div>
        <button onClick={onClose} style={PROOF_BTN.primary}>Let's go</button>
      </div>
    </ModalShell>
  );
}

// E2 · Report before your own I'm here.
function ImHereFirstSheet({ name = 'Leonie', onImHere, onNotNow, canTap = true }) {
  return (
    <ModalShell onCancel={onNotNow}>
      <div style={{ padding: '14px 24px 22px' }}>
        <ProofSheetHero icon="map-pin" title="Tap I'm here first." body={canTap ? 'So we know you made it to the meeting point.' : `I'm here opens at ${IMHERE_WINDOW.from}.`}/>
        <div style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
          {canTap && <button onClick={onImHere} style={PROOF_BTN.primary}>I'm here</button>}
          <button onClick={onNotNow} style={{ ...PROOF_BTN.secondary, color: 'var(--liq-fg-muted)' }}>Not now</button>
        </div>
      </div>
    </ModalShell>
  );
}

// State + sheets for "I'm here". state: 'none' · 'you' (own tap, waiting) · 'both'.
// K3: being confirmed (scan / "{name} is here") counts as your own I'm here.
// popup: locating · locerror · far · saveerror · qr · qr-pending · guard · scan · scanfail · both
// met (4 Dec 2026): true only after a code scan or "Yes, she's here" — they met for a fact.
// Both tapping I'm here by GPS sets state 'both' but NOT met.
function useImHere({ name = 'Leonie', place = 'Cafe Krone', initialState = 'none', initialPopup = null, partnerHere = false, initialMet = false } = {}) {
  const [state, setState] = useProofState(initialState);
  const [met, setMet] = useProofState(initialMet);
  const [popup, setPopup] = useProofState(initialPopup);
  const [auto, setAuto] = useProofState(false);
  useProofEffect(() => {
    if (popup !== 'locating' || !auto) return;
    const t = setTimeout(() => {
      setAuto(false);
      if (partnerHere) { setState('both'); setPopup('both'); } else { setState('you'); setPopup('qr'); }
    }, 1300);
    return () => clearTimeout(t);
  }, [popup, auto]);
  const tap = () => { setAuto(true); setPopup('locating'); };
  const scan = () => setPopup('scan');
  const showCode = () => setPopup(state === 'none' ? 'qr-pending' : 'qr');
  const partnerArrived = () => setPopup('qr-arrived'); // bar: "{name} is here"
  const close = () => { setAuto(false); setPopup(null); };
  const both = () => { setState('both'); setMet(true); setPopup('both'); }; // scan / guard only
  let sheets = null;
  if (popup === 'locating') sheets = <ImHereLocatingSheet place={place} onCancel={close}/>;
  else if (popup === 'locerror' || popup === 'far' || popup === 'saveerror' || popup === 'approx') sheets = <ImHereErrorSheet kind={popup === 'locerror' ? 'nofix' : popup === 'far' ? 'far' : popup === 'approx' ? 'approx' : 'save'} name={name} place={place} partnerHere={partnerHere} onRetry={tap} onAlt={() => setPopup(partnerHere ? 'scan' : 'qr-pending')} onClose={close}/>;
  else if (popup === 'qr' || popup === 'qr-pending' || popup === 'qr-arrived') sheets = <ImHereQrSheet name={name} confirmed={popup !== 'qr-pending'} arrived={popup === 'qr-arrived'} onClose={close} onPartnerHere={() => setPopup(popup === 'qr-arrived' ? 'guard-arrived' : 'guard')}/>;
  else if (popup === 'guard' || popup === 'guard-arrived') sheets = <PartnerHereGuard name={name} onNotYet={() => setPopup(popup === 'guard-arrived' ? 'qr-arrived' : 'qr')} onYes={both}/>;
  else if (popup === 'scan' || popup === 'scanfail') sheets = <ImHereScanner name={name} error={popup === 'scanfail'} onCancel={close} onRetry={() => setPopup('scan')} onSuccess={both}/>;
  else if (popup === 'both') sheets = <BothHereSheet name={name} onClose={close}/>;
  return { state, setState, met, popup, setPopup, tap, scan, showCode, partnerArrived, sheets };
}

// ─── DateStatusBar (from screens-date-chat.jsx) ───
// ("browsing resumes once your date is finished").
// ─────────────────────────────────────────────────────────────
// 'Date complete · Browsing's unlocked · Rate' variant DELETED 10 Nov 2026 (Date 06):
// Search stays blocked until the review (epic rule 5), so the bar never unlocks anything.
// 4 Dec 2026: after your own I'm here, while {name} isn't confirmed, the bar names the moment
// ("{name} is here") instead of the old "My code" link — it opens your code for her to scan,
// with "Confirm {name} is here instead" below (a dead phone). No pronouns, 8 Dec 2026. Two buttons
// don't fit one row at 390, so this state stacks: text on top, buttons below.
function DateStatusBar({ name = 'Leonie', onWrap, onShowCode = null, endFrom = null }) {
  const locked = !!endFrom;
  const endBtn = (
    <button onClick={locked ? undefined : onWrap} disabled={locked} aria-disabled={locked} style={{
      height: 40, padding: '0 16px', borderRadius: 9999, flex: onShowCode ? 1 : 'none', cursor: locked ? 'default' : 'pointer',
      background: locked ? 'var(--liq-bg-raised)' : '#fff', color: locked ? 'var(--liq-fg-subtle)' : 'var(--liq-primary-500)',
      border: locked ? '1px solid var(--liq-border-soft)' : '1.5px solid var(--liq-primary-500)',
      fontFamily: 'var(--liq-font-sans)', fontWeight: 700, fontSize: 14,
      display: 'inline-flex', alignItems: 'center', justifyContent: 'center', gap: 7, whiteSpace: 'nowrap',
    }}>
      {locked ? <><Icon name="clock" size={15} stroke={2.2}/>From {endFrom}</> : 'End date'}
    </button>
  );
  const info = (
    <div style={{ display: 'flex', alignItems: 'center', gap: 12, flex: 1, minWidth: 0 }}>
      <div style={{
        width: 38, height: 38, borderRadius: 12, flex: 'none',
        background: 'rgba(129,42,236,0.10)', color: 'var(--liq-primary-500)',
        display: 'flex', alignItems: 'center', justifyContent: 'center',
      }}>
        <Icon name="calendar" size={19} stroke={2.1}/>
      </div>
      <div style={{ flex: 1, minWidth: 0 }}>
        <div style={{ fontSize: 13.5, fontWeight: 700, color: 'var(--liq-fg)' }}>Your date with {name}</div>
        <div style={{ fontSize: 11.5, color: 'var(--liq-fg-muted)', lineHeight: 1.35, textWrap: 'pretty' }}>
          {onShowCode ? <>Is {name} with you? Tap {name} is here.</> : <>Tap End date when your date is finished.</>}
        </div>
      </div>
    </div>
  );
  return (
    <div style={{
      padding: '10px 14px', display: 'flex', flexDirection: onShowCode ? 'column' : 'row', alignItems: onShowCode ? 'stretch' : 'center', gap: onShowCode ? 10 : 12,
      background: 'rgba(255,251,247,0.96)', backdropFilter: 'blur(20px)', WebkitBackdropFilter: 'blur(20px)',
      borderTop: '1px solid var(--liq-border-soft)',
    }}>
      {info}
      {onShowCode ? (
        <div style={{ display: 'flex', gap: 8 }}>
          <button onClick={onShowCode} style={{
            flex: 1, height: 40, padding: '0 14px', borderRadius: 9999, cursor: 'pointer',
            background: 'var(--liq-primary-500)', color: '#fff', border: 'none', boxShadow: 'var(--liq-shadow-violet)',
            fontFamily: 'var(--liq-font-sans)', fontWeight: 700, fontSize: 14,
            display: 'inline-flex', alignItems: 'center', justifyContent: 'center', gap: 7, whiteSpace: 'nowrap',
          }}>
            <Icon name="users" size={16} stroke={2.3}/>{name} is here
          </button>
          {endBtn}
        </div>
      ) : endBtn}
    </div>
  );
}

// ─── CoordinateModule (from screens-date-chat.jsx) — only the unread.arrival branch is Date 03 ───
function CoordinateModule({ open = false, name = 'Leonie', opensAt = '17:30', countdown = '3h 05m', onOpen, onAgree, onSuggest, onChangeTime, onChangePlace, unread = null, earlyChange = true, youHere = false, onImHere, onScan, onKeepDate, onAgreeCallOff, hereClosed = false }) {
  // ── Live + a message from the match is waiting, unread ──
  // The card stops being a passive "open chat" affordance and becomes the
  // signal itself: it adopts the reason's tone, surfaces WHO + WHY + a
  // one-line preview, and the CTA switches to a reply prompt. This is the
  // in-app counterpart to the push notification — the user should be able to
  // grasp the reason for the interruption without opening the thread.
  if (unread && (open || (earlyChange && unread.request))) {
    // unread.arrival — the match checked in. Same slot and treatment as a new
    // message, so the in-app signal is one pattern; no reply needed.
    const arrival = !!unread.arrival;
    // unread.request — the match suggested a new time or place (3 Nov 2026).
    // Same slot, outranks an ordinary message because it has a deadline.
    const req = unread.request || null;
    // unread.calloff (1 Dec 2026, F3): the match asks to call it off together — until the meet time.
    const calloff = !!unread.calloff;
    const r = reasonFor(arrival ? 'arrived' : req ? req.kind : unread.reason);
    // One look for every "needs a reaction" card: always orange, whatever the
    // reason (3 Nov 2026) — users learn orange = chat, react. The reason badge
    // inside keeps its own tone.
    const t = REASON_TONES.orange;
    const count = unread.count || 1;
    return (
      <Card style={{ padding: 0, overflow: 'hidden', background: '#fff', border: `1.5px solid ${t.chipBorder}`, boxShadow: 'var(--liq-shadow-md)' }}>
        {/* Reason-tinted accent rail so the whole card reads in the message's tone */}
        <div style={{ height: 4, background: t.fg }}/>
        <div style={{ padding: 16 }}>
          {/* Who + when — avatar carries a live, pulsing unread dot */}
          <div style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
            <div style={{ position: 'relative', flex: 'none' }}>
              <Avatar name={name} size={46}/>
              <span style={{ position: 'absolute', top: -3, right: -3, width: 18, height: 18, borderRadius: 9999, background: t.fg, border: '2.5px solid #fff', display: 'flex', alignItems: 'center', justifyContent: 'center', color: '#fff', fontSize: 10.5, fontWeight: 800, fontFamily: 'var(--liq-font-sans)', lineHeight: 1, zIndex: 1 }}>{count}</span>
              <span className="su-pulse-ring" style={{ position: 'absolute', top: -3, right: -3, width: 18, height: 18, borderRadius: 9999, background: t.fg }}/>
            </div>
            <div style={{ flex: 1, minWidth: 0 }}>
              <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
                <span style={{ fontFamily: 'var(--liq-font-serif)', fontWeight: 700, fontSize: 19, color: 'var(--liq-fg)', lineHeight: 1.1 }}>{name}</span>
                <span style={{ display: 'inline-flex', alignItems: 'center', gap: 4, padding: '2px 8px', borderRadius: 9999, background: t.bg, color: t.fg, fontSize: 10, fontWeight: 800, letterSpacing: 0.05, textTransform: 'uppercase', whiteSpace: 'nowrap' }}>
                  <span style={{ width: 5, height: 5, borderRadius: 9999, background: t.fg }}/>{arrival ? 'Is here' : calloff ? 'Call it off?' : req ? 'Change request' : count === 1 ? 'New message' : `${count} new`}
                </span>
              </div>
              <div style={{ fontSize: 12.5, color: 'var(--liq-fg-muted)', marginTop: 2 }}>{arrival ? 'is here' : (req || calloff) ? 'needs your answer' : 'needs a response'} · {unread.time}</div>
            </div>
          </div>

          {/* One-line preview — reason badge tells you WHY at a glance, the
              snippet gives just enough context to decide how urgently to open. */}
          <div style={{ marginTop: 13, padding: '11px 13px', borderRadius: 14, background: t.bg, display: 'flex', flexDirection: 'column', gap: 7 }}>
            {arrival ? (
              <div style={{ display: 'flex', alignItems: 'center', gap: 9, fontFamily: 'var(--liq-font-sans)', fontSize: 14, fontWeight: 600, lineHeight: 1.4, color: 'var(--liq-fg)', textWrap: 'pretty' }}>
                <Icon name="map-pin" size={17} stroke={2.2} style={{ color: t.fg, flex: 'none' }}/>
                <span>{name} is here at your meeting point.</span>
              </div>
            ) : calloff ? (
              <div style={{ display: 'flex', alignItems: 'flex-start', gap: 9, fontFamily: 'var(--liq-font-sans)', fontSize: 14, fontWeight: 600, lineHeight: 1.4, color: 'var(--liq-fg)', textWrap: 'pretty' }}>
                <Icon name="calendar" size={17} stroke={2.2} style={{ color: t.fg, flex: 'none', marginTop: 1 }}/>
                <span>{name} can't make it today and asks to call the date off together. If you agree, it won't count for either of you, and your chat with {name} closes.</span>
              </div>
            ) : req ? (<>
            <div style={{ alignSelf: 'flex-start' }}>
              <ReasonBadge reasonKey={req.kind} onLight/>
            </div>
            <div style={{ display: 'flex', flexDirection: 'column', gap: 2 }}>
              <span style={{ fontSize: 13, color: 'var(--liq-fg-muted)' }}>{name} suggested</span>
              <div style={{ display: 'flex', alignItems: 'baseline', gap: 10, flexWrap: 'wrap' }}>
                <span style={{ fontFamily: 'var(--liq-font-serif)', fontWeight: 700, fontSize: 22, color: 'var(--liq-fg)', lineHeight: 1.15 }}>{req.kind === 'time' ? req.value : req.value.name}</span>
                <span style={{ fontSize: 13, color: 'var(--liq-fg-subtle)', textDecoration: 'line-through' }}>{req.kind === 'time' ? req.was : req.was.name}</span>
              </div>
              {req.kind === 'place' && <span style={{ fontSize: 12.5, color: 'var(--liq-fg-muted)' }}>{req.value.type} · {req.value.address}</span>}
            </div>
            </>) : (<>
            <div style={{ alignSelf: 'flex-start' }}>
              <ReasonBadge reasonKey={unread.reason} onLight/>
            </div>
            <div style={{ fontFamily: 'var(--liq-font-sans)', fontSize: 14, fontWeight: 500, lineHeight: 1.4, color: 'var(--liq-fg)', display: '-webkit-box', WebkitLineClamp: 2, WebkitBoxOrient: 'vertical', overflow: 'hidden', textWrap: 'pretty' }}>
              “{unread.text}”
            </div>
            </>)}
          </div>

          {req && (
            <div style={{ marginTop: 10, display: 'flex', alignItems: 'flex-start', gap: 9, padding: '9px 11px', borderRadius: 12, background: 'rgba(245,158,11,0.09)' }}>
              <Icon name="clock" size={15} stroke={2.4} style={{ color: '#b45309', flex: 'none', marginTop: 1 }}/>
              <div style={{ display: 'flex', flexDirection: 'column', gap: 2, minWidth: 0 }}>
                <span style={{ fontSize: 13.5, fontWeight: 700, color: '#78350f' }}>Answer by {req.deadline}</span>
                <span style={{ fontSize: 12.5, fontWeight: 500, color: '#92400e', lineHeight: 1.4, textWrap: 'pretty' }}>Until you agree, <strong style={{ fontWeight: 700, color: '#78350f' }}>{req.bindTime} stays.</strong></span>
              </div>
            </div>
          )}

          {calloff && (
            <div style={{ marginTop: 10, display: 'flex', alignItems: 'flex-start', gap: 9, padding: '9px 11px', borderRadius: 12, background: 'rgba(245,158,11,0.09)' }}>
              <Icon name="clock" size={15} stroke={2.4} style={{ color: '#b45309', flex: 'none', marginTop: 1 }}/>
              <span style={{ fontSize: 12.5, fontWeight: 500, color: '#92400e', lineHeight: 1.4, textWrap: 'pretty' }}>No answer by <strong style={{ fontWeight: 700, color: '#78350f' }}>{unread.deadline || '19:00'}</strong> counts as {name}'s cancel.</span>
            </div>
          )}
          {calloff ? (
            <div style={{ marginTop: 14, display: 'flex', gap: 8 }}>
              <button onClick={onKeepDate} style={{ flex: 1, minHeight: 48, borderRadius: 9999, cursor: 'pointer', background: '#fff', color: t.fg, border: `1.5px solid ${t.chipBorder}`, fontFamily: 'var(--liq-font-sans)', fontWeight: 700, fontSize: 15 }}>Keep the date</button>
              <button onClick={onAgreeCallOff} style={{ flex: 1, minHeight: 48, borderRadius: 9999, cursor: 'pointer', border: 'none', background: t.fg, color: '#fff', boxShadow: 'var(--liq-shadow-cta)', fontFamily: 'var(--liq-font-sans)', fontWeight: 700, fontSize: 15, display: 'inline-flex', alignItems: 'center', justifyContent: 'center', gap: 7 }}><Icon name="check" size={17} stroke={2.6}/> Agree</button>
            </div>
          ) : arrival && !youHere && hereClosed ? (
            // 13 Dec 2026 (user): after meet + 30 the I'm here window is closed — I'm here is gone (never a dead button).
            // A scan still works until the date ends (rules §5) and counts as your own I'm here. At meet + 2 h the
            // date closes and this screen is replaced by Date 09's outcome — there is no card state for that.
            <div style={{ marginTop: 14, display: 'flex', flexDirection: 'column', gap: 8 }}>
              <p style={{ margin: '0 2px', fontSize: 12.5, lineHeight: 1.45, color: 'var(--liq-fg-muted)', textWrap: 'pretty' }}>The I'm here window has closed. If {name} is with you, scan {name}'s code.</p>
              <button onClick={onScan} style={{ width: '100%', minHeight: 48, borderRadius: 9999, cursor: 'pointer', border: 'none', background: t.fg, color: '#fff', boxShadow: 'var(--liq-shadow-cta)', fontFamily: 'var(--liq-font-sans)', fontWeight: 700, fontSize: 15, display: 'inline-flex', alignItems: 'center', justifyContent: 'center', gap: 8 }}><Icon name="camera" size={18} stroke={2.2}/> Scan {name}'s code</button>
              <button onClick={onOpen} style={{ width: '100%', minHeight: 46, borderRadius: 9999, cursor: 'pointer', background: '#fff', color: t.fg, border: `1.5px solid ${t.chipBorder}`, fontFamily: 'var(--liq-font-sans)', fontWeight: 700, fontSize: 14.5, display: 'inline-flex', alignItems: 'center', justifyContent: 'center', gap: 8 }}><Icon name="message-circle" size={17} stroke={2.2}/> Open chat</button>
            </div>
          ) : arrival && !youHere ? (
            // A15 (1 Dec 2026): second person — I'm here (GPS) is the main action, scan is secondary (Q5).
            <div style={{ marginTop: 14, display: 'flex', flexDirection: 'column', gap: 8 }}>
              <button onClick={onImHere} style={{ width: '100%', minHeight: 48, borderRadius: 9999, cursor: 'pointer', border: 'none', background: t.fg, color: '#fff', boxShadow: 'var(--liq-shadow-cta)', fontFamily: 'var(--liq-font-sans)', fontWeight: 700, fontSize: 15, display: 'inline-flex', alignItems: 'center', justifyContent: 'center', gap: 8 }}><Icon name="map-pin" size={18} stroke={2.2}/> I'm here</button>
              <button onClick={onScan} style={{ width: '100%', minHeight: 46, borderRadius: 9999, cursor: 'pointer', background: '#fff', color: t.fg, border: `1.5px solid ${t.chipBorder}`, fontFamily: 'var(--liq-font-sans)', fontWeight: 700, fontSize: 14.5, display: 'inline-flex', alignItems: 'center', justifyContent: 'center', gap: 8 }}><Icon name="camera" size={17} stroke={2.2}/> Scan {name}'s code</button>
            </div>
          ) : req ? (
            // Answer on the card (3 Nov 2026): I agree here, Suggest another in the
            // chat. Guard = order — the binding action sits second, so a quick tap
            // on the first button never agrees. Agreeing posts the same system line
            // in the thread ("Meet time is now 19:30").
            <div style={{ marginTop: 14, display: 'flex', gap: 8 }}>
              <button onClick={open ? onOpen : onSuggest} style={{
                flex: 1, height: 48, borderRadius: 9999, cursor: 'pointer', background: '#fff', color: t.fg, border: `1.5px solid ${t.chipBorder}`,
                display: 'inline-flex', alignItems: 'center', justifyContent: 'center', gap: 7,
                fontFamily: 'var(--liq-font-sans)', fontWeight: 700, fontSize: 15,
              }}>
                {open ? <><Icon name="message-circle" size={17} stroke={2.2}/> Open chat</> : <><Icon name="refresh" size={17} stroke={2.2}/> Suggest another</>}
              </button>
              <button onClick={onAgree} style={{
                flex: 1, height: 48, borderRadius: 9999, cursor: 'pointer', border: 'none', background: t.fg, color: '#fff', boxShadow: 'var(--liq-shadow-cta)',
                display: 'inline-flex', alignItems: 'center', justifyContent: 'center', gap: 7,
                fontFamily: 'var(--liq-font-sans)', fontWeight: 700, fontSize: 15,
              }}>
                <Icon name="check" size={17} stroke={2.6}/> I agree
              </button>
            </div>
          ) : (
          <button onClick={onOpen} style={{
            marginTop: 14, width: '100%', height: 48, borderRadius: 9999,
            background: t.fg, color: '#fff', boxShadow: 'var(--liq-shadow-cta)',
            display: 'inline-flex', alignItems: 'center', justifyContent: 'center', gap: 8,
            fontFamily: 'var(--liq-font-sans)', fontWeight: 700, fontSize: 15,
          }}>
            <Icon name="message-circle" size={18} stroke={2.2}/> {arrival ? 'Open chat' : <>Read &amp; reply</>}
          </button>
          )}
          {req && req.agreeError && (
            // I agree failed (10 Nov 2026) — Date 02's tappable red line; tapping retries.
            <div style={{ marginTop: 4, display: 'flex' }}><ChangeRetryLine onRetry={onAgree}>Couldn't agree. Check your connection and try again.</ChangeRetryLine></div>
          )}
          {req && !open && (
            <div style={{ marginTop: 10, textAlign: 'center', fontSize: 12.5, color: 'var(--liq-fg-muted)' }}>Messaging opens at {opensAt}</div>
          )}
        </div>
      </Card>
    );
  }

  if (!open) {
    // ── Announcement / locked ──
    return (
      <Card style={{ padding: 18, background: '#fff', border: '1.5px solid var(--liq-lavender-100)' }}>
        <div style={{ display: 'flex', alignItems: 'center', gap: 14 }}>
          <div style={{
            width: 48, height: 48, borderRadius: 14, flex: 'none',
            background: 'rgba(129,42,236,0.10)', color: 'var(--liq-primary-500)',
            display: 'flex', alignItems: 'center', justifyContent: 'center',
          }}>
            <Icon name="message-circle" size={22} stroke={2.1}/>
          </div>
          <div style={{ flex: 1, minWidth: 0 }}>
            <div style={{ fontFamily: 'var(--liq-font-serif)', fontWeight: 700, fontSize: 20, lineHeight: 1.1, color: 'var(--liq-fg)' }}>Coordinate with {name}</div>
            <div style={{ fontSize: 14, color: 'var(--liq-fg-muted)', lineHeight: 1.35, marginTop: 4, textWrap: 'pretty' }}>
              Sort last-minute details before you meet
            </div>
          </div>
        </div>
        {/* Progress bar removed 2 Nov 2026 — the time alone says it. */}
        <div style={{ fontSize: 14, fontWeight: 700, color: 'var(--liq-primary-500)', marginTop: 14 }}>
          Messaging available from {opensAt}
        </div>
        {earlyChange && (
          <div style={{ fontSize: 13.5, color: 'var(--liq-fg-muted)', marginTop: 4, lineHeight: 1.4, textWrap: 'pretty' }}>
            Request to change the meet time.
          </div>
        )}
        {earlyChange && (
          // Change meet time — a real button (3 Dec 2026, user: the outlined tile
          // didn't read as tappable). Kit Button, soft variant (lavender fill,
          // violet label) + violet hairline, full-width pill, clock leading.
          // Label matches the chat chip: same action before and after unlock.
          <Button variant="soft" fullWidth onClick={onChangeTime}
            leading={<Icon name="clock" size={18} stroke={2}/>}
            style={{ marginTop: 14, border: '1.5px solid rgba(129, 42, 236, 0.35)' }}>
            Change meet time
          </Button>
        )}
      </Card>
    );
  }

  // ── Available / live ──
  return (
    <Card style={{ padding: 18, background: '#fff', border: '1.5px solid var(--liq-lavender-100)' }}>
      <div style={{ display: 'flex', alignItems: 'flex-start', gap: 14 }}>
        <div style={{
          width: 48, height: 48, borderRadius: 14, flex: 'none',
          background: 'var(--liq-primary-500)', color: '#fff',
          display: 'flex', alignItems: 'center', justifyContent: 'center',
        }}>
          <Icon name="message-circle" size={22} stroke={2.1}/>
        </div>
        <div style={{ flex: 1, minWidth: 0 }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: 9 }}>
            <span style={{ width: 9, height: 9, borderRadius: 9999, background: 'var(--liq-success)', flex: 'none' }}/>
            <div style={{ fontFamily: 'var(--liq-font-serif)', fontWeight: 700, fontSize: 20, lineHeight: 1.1, color: 'var(--liq-fg)' }}>Coordinate with {name}</div>
          </div>
          <div style={{ fontSize: 14, color: 'var(--liq-fg-muted)', lineHeight: 1.35, marginTop: 5, textWrap: 'pretty' }}>
            Running late / Can't find your date at the spot? Tell {name} here!
          </div>
        </div>
      </div>

      <button onClick={onOpen} style={{
        marginTop: 16, width: '100%', height: 48, borderRadius: 9999,
        background: 'var(--liq-primary-500)', color: '#fff', boxShadow: 'var(--liq-shadow-violet)',
        display: 'inline-flex', alignItems: 'center', justifyContent: 'center', gap: 8,
        fontFamily: 'var(--liq-font-sans)', fontWeight: 700, fontSize: 15,
      }}>
        <Icon name="message-circle" size={18} stroke={2.2}/> Open chat
      </button>
    </Card>
  );
}

Object.assign(window, { IMHERE_WINDOW, ImHereBar, ImHereLocatingSheet, ImHereErrorSheet, ImHereCode, ImHereQrSheet, PartnerHereGuard, ImHereScanner, BothHereSheet, ImHereFirstSheet, useImHere, DateStatusBar, CoordinateModule });
