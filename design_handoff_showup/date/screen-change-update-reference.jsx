// ═════════════════════════════════════════════════════════════
// Date 05 — Change meet time · REFERENCE IMPLEMENTATION · update for the proof rework (28 Dec 2026)
// Extracted from ui_kits/show-up/screens-date-change.jsx, state of 28 Dec 2026. Re-extract, never edit here.
// Rules: design_handoff_showup/showup-proof-rules.md §2 · story: date/tickets/05-change-update.md
// PlaceChangeSheet is removed from this file (place changes are retired); CHANGE_PLACES is a one-row
// fixture for frame H only. CHANGE_SLOTS and CHANGE_AVAIL_UNTIL are fixtures — the slot list comes from the server.
//
// FRAMES ON THE SPEC SHEET
//   A  Time picker — latest 21:30           <ScreenChatChange initialSheet="time" initialPick="19:30"/>
//   B  Received in the chat                  <ScreenChatChange role="receiver"/>
//   C  You kept the original                 <ScreenChatChange role="receiver" stage="kept"/>
//   D  Requester sees: kept                  <ScreenChatChange stage="kept"/>
//   E  Expired at meet − 0:45                <ScreenChatChange stage="expired"/>
//   F  Their request, chat locked            <ScreenMatchCoord checkInFlow earlyChange coordUnread={{ request }} change={{ by: 'them' }}/>  (Date 01 / 02 reference)
//   G  First card when the chat opens        <ScreenChatChange role="receiver" stage="early"/>
//   H  Open place suggestion at launch       <ScreenChatChange stage="place-retired"/>
//
// WHAT CHANGED
//   changeDeadline  — binding time − 45 min (was − 30).
//   changeLatest    — NEW: latest suggestable time = end of the match's availability − 30 min (slot + 30 must fit).
//   BindingNote     — "{time} stays unless {name} agrees by {deadline}." — no no-show sentence.
//   ChangeSuggestionCard — Keep the original (thread only) · status 'kept' · status 'retired' (frame H).
//   ScreenChatChange — keep(): the kept system line; stages 'kept' (both roles), 'early', 'place-retired'.
//
// NOT IN THIS FILE — load first: screen-date-reference.jsx (01) · screen-chat-update-reference.jsx (02)
//   · screen-cancel-my-date-reference.jsx (07). Shell: components/shared.jsx.
// ═════════════════════════════════════════════════════════════

// screens-date-change.jsx — 07a · change meet time / location from the chat.
//
// Decided 2 Nov 2026. "Change meet time" and "Change location" chips open a
// structured picker instead of free text, so the main date screen always shows
// the latest time and place.
//   • Time: later the same day only, within the match's availability.
//   • Place: public places only (cafés, bars, restaurants — Google Maps
//     places). No private addresses.
// Sending posts a suggestion card. The main screen keeps the BINDING value big
// and shows the suggestion small: "You suggested 19:30 · Waiting for Leonie
// to agree" (3 Nov 2026 — it used to show the suggestion big).
//     Until the match agrees, the ORIGINAL time + place stay binding.
//   • The match can agree or send another suggestion.
//   • Answer deadline (1 Dec 2026, proof rework B4): agreed by binding time − 45 min,
//     or the suggestion expires and the original stays.
//   • Location change RETIRED 1 Dec 2026 (rule 3): PlaceChangeSheet stays in code for
//     the Retired section only.

const CHANGE_ORIGINAL = { time: '19:00', place: { name: 'Cafe Krone', type: 'Café', address: 'Oranienstrasse 42, Kreuzberg' } };
const CHANGE_AVAIL_UNTIL = '22:00';
const CHANGE_SLOTS = ['19:15', '19:30', '19:45', '20:00', '20:15', '20:30', '20:45', '21:00', '21:15', '21:30'];
// Fixture for frame H only (a place suggestion left open at launch). Places are otherwise retired.
const CHANGE_PLACES = [
  { id: 'lenz', name: 'Bar Lenz', type: 'Bar', address: 'Lausitzer Platz 9, Kreuzberg', dist: '350 m' },
];

const changeSheetBtn = {
  primary: { width: '100%', height: 56, borderRadius: 18, border: 'none', cursor: 'pointer', background: 'var(--su-grad-sunset)', color: '#fff', fontFamily: 'var(--liq-font-sans)', fontWeight: 700, fontSize: 16.5, boxShadow: 'var(--liq-shadow-cta)' },
  secondary: { width: '100%', height: 50, borderRadius: 16, cursor: 'pointer', background: '#fff', border: '1px solid var(--liq-border-soft)', fontFamily: 'var(--liq-font-sans)', fontWeight: 700, fontSize: 14.5, color: 'var(--liq-fg-muted)' },
};

// Binding rule — shown in the picker, on the sent card and on the main screen
// while a suggestion is waiting.
// Answer deadline = binding meet time − 45 min (1 Dec 2026; was − 30). Counts
// from the BINDING time, never the suggested one.
function changeDeadline(t) {
  const [h, m] = t.split(':').map(Number);
  const x = h * 60 + m - 45;
  return `${String(Math.floor(x / 60)).padStart(2, '0')}:${String(x % 60).padStart(2, '0')}`;
}

// Latest suggestable meet time = end of the match's availability − 30 min (28 Dec 2026):
// the 30-minute date has to fit inside it. Was − 45 by mistake (reused changeDeadline).
function changeLatest(t) {
  const [h, m] = t.split(':').map(Number);
  const x = h * 60 + m - 30;
  return `${String(Math.floor(x / 60)).padStart(2, '0')}:${String(x % 60).padStart(2, '0')}`;
}

// youDecide: the match suggested it, so the binding holds until YOU agree.
function BindingNote({ name = 'Leonie', time = CHANGE_ORIGINAL.time, place = CHANGE_ORIGINAL.place.name, compact = false, youDecide = false }) {
  return (
    <div style={{
      display: 'flex', gap: 10, alignItems: 'flex-start',
      padding: compact ? '9px 11px' : '12px 14px', borderRadius: 14,
      background: 'rgba(245,158,11,0.09)', border: '1px solid rgba(217,119,6,0.28)',
    }}>
      <Icon name="alert-circle" size={compact ? 15 : 17} stroke={2.2} style={{ color: '#b45309', flex: 'none', marginTop: 1 }}/>
      <div style={{ fontSize: compact ? 12 : 13, lineHeight: 1.45, color: '#78350f', textWrap: 'pretty' }}>
        <strong style={{ fontWeight: 700 }}>{time} stays unless {youDecide ? 'you agree' : `${name} agrees`} by {changeDeadline(time)}.</strong>
      </div>
    </div>
  );
}

// Failure states (10 Nov 2026) — Date 02's patterns. ChangeError: the danger box
// (as Couldn't end the date) · ChangeRetryLine: the tappable red line (as Couldn't send).
function ChangeError({ children }) {
  return (
    <div role="alert" style={{ display: 'flex', alignItems: 'flex-start', gap: 9, padding: '11px 13px', borderRadius: 14, background: 'rgba(251,50,59,0.08)', border: '1px solid rgba(251,50,59,0.20)' }}>
      <Icon name="alert-circle" size={17} stroke={2.2} style={{ color: 'var(--liq-danger-fg)', flex: 'none', marginTop: 1 }}/>
      <span style={{ fontSize: 13.5, fontWeight: 600, lineHeight: 1.4, color: 'var(--liq-fg)', textWrap: 'pretty' }}>{children}</span>
    </div>
  );
}
function ChangeRetryLine({ onRetry, children, align = 'flex-start' }) {
  return (
    <button role="alert" onClick={onRetry} style={{ alignSelf: align, minHeight: 44, display: 'inline-flex', alignItems: 'center', gap: 6, padding: '0 2px', background: 'transparent', border: 'none', textAlign: 'left', fontFamily: 'var(--liq-font-sans)', fontSize: 12, fontWeight: 600, lineHeight: 1.35, color: 'var(--liq-danger-fg)', cursor: 'pointer' }}>
      <Icon name="alert-circle" size={14} stroke={2.4} style={{ flex: 'none' }}/>
      <span style={{ textWrap: 'pretty' }}>{children}</span>
    </button>
  );
}

// Full-screen picker shell — the list scrolls underneath; the binding note and
// both buttons are pinned at the bottom, always above the fold, overlapping
// the list on a frosted footer.
function ChangeFullSheet({ onClose, footer, children }) {
  return (
    <div style={{ position: 'absolute', inset: 0, zIndex: 10, background: 'var(--liq-bg)', display: 'flex', flexDirection: 'column' }}>
      <div style={{ flex: 'none', height: 62 }}></div>
      <div className="su-noscroll" style={{ flex: 1, minHeight: 0, overflowY: 'auto', padding: '0 20px 280px' }}>
        {children}
      </div>
      <div style={{
        position: 'absolute', left: 0, right: 0, bottom: 0, padding: '14px 20px 30px',
        background: 'rgba(255,251,247,0.94)', backdropFilter: 'blur(18px)', WebkitBackdropFilter: 'blur(18px)',
        borderTop: '1px solid var(--liq-border-soft)', boxShadow: '0 -10px 28px rgba(29,17,41,0.08)',
        display: 'flex', flexDirection: 'column', gap: 10,
      }}>{footer}</div>
    </div>
  );
}

function ChangeSheetHead({ icon, title, sub }) {
  return (
    <div style={{ display: 'flex', flexDirection: 'column', alignItems: 'center', textAlign: 'center', marginBottom: 16 }}>
      <h3 style={{ fontFamily: 'var(--liq-font-serif)', fontWeight: 700, fontSize: 24, letterSpacing: '-0.01em', margin: '4px 0 6px', color: 'var(--liq-fg)', lineHeight: 1.15 }}>{title}</h3>
      <p style={{ alignSelf: 'stretch', fontSize: 13.5, color: 'var(--liq-fg-muted)', margin: 0, lineHeight: 1.45, textAlign: 'left', textWrap: 'pretty', padding: '12px 14px', borderRadius: 14, background: 'rgba(129,42,236,0.07)', border: '1px solid rgba(129,42,236,0.14)' }}>{sub}</p>
    </div>
  );
}

// ─────────────────────────────────────────────────────────────
// Time picker — later today only, capped at the match's availability.
// ─────────────────────────────────────────────────────────────
function TimeChangeSheet({ name = 'Leonie', current = CHANGE_ORIGINAL.time, initial = null, onSend, onClose, sendError = false }) {
  const [sel, setSel] = React.useState(initial);
  const [err, setErr] = React.useState(sendError);
  const slots = CHANGE_SLOTS.filter(t => t > current && t <= changeLatest(CHANGE_AVAIL_UNTIL));
  return (
    <ChangeFullSheet onClose={onClose} footer={<>
      {err ? <ChangeError>Couldn't send your suggestion. Check your connection and try again.</ChangeError> : <BindingNote name={name}/>}
      <button disabled={!sel} onClick={() => { if (!sel) return; if (err) { setErr(false); return; } onSend(sel); }} style={{ ...changeSheetBtn.primary, opacity: sel ? 1 : 0.45, boxShadow: sel ? changeSheetBtn.primary.boxShadow : 'none' }}>
        {sel ? `Suggest ${sel}` : 'Pick a time'}
      </button>
      <button onClick={onClose} style={changeSheetBtn.secondary}>Cancel</button>
    </>}>
      <div>
        <ChangeSheetHead icon="clock" title="Suggest a new time"
          sub={<><span style={{ display: 'block' }}>Your current meet time: <strong style={{ color: 'var(--liq-fg)' }}>{current}</strong></span><span style={{ display: 'block' }}>Choose a time within {name}'s availability. Latest possible meet time: {changeLatest(CHANGE_AVAIL_UNTIL)}.</span><span style={{ display: 'block', marginTop: 6 }}>{name} has to agree by {changeDeadline(current)}, so you both still arrive on time. If not, {current} stays.</span></>}/>
        <div style={{ display: 'grid', gridTemplateColumns: 'repeat(4, minmax(0,1fr))', gap: 6, marginBottom: 16 }}>
          {slots.map(t => {
            const on = t === sel;
            return (
              <button key={t} onClick={() => setSel(t)} style={{
                height: 44, borderRadius: 12, cursor: 'pointer',
                background: on ? 'var(--liq-primary-500)' : '#fff',
                color: on ? '#fff' : 'var(--liq-fg)',
                border: on ? 'none' : '1px solid var(--liq-border)',
                fontFamily: 'var(--liq-font-sans)', fontWeight: 700, fontSize: 15, fontVariantNumeric: 'tabular-nums',
              }}>{t}</button>
            );
          })}
        </div>
      </div>
    </ChangeFullSheet>
  );
}

// ─────────────────────────────────────────────────────────────
function ChangeSuggestionCard({ msg, mine, name = 'Leonie', onAgree, onCounter, onRetry, onKeep }) {
  const s = msg.suggestion;
  const isTime = s.kind === 'time';
  const value = isTime ? s.value : s.value.name;
  const was = isTime ? s.was : s.was.name;
  const replaced = s.status === 'replaced';
  const expired = s.status === 'expired';
  const kept = s.status === 'kept';
  // 28 Dec 2026: a place suggestion still open when the update ships — expired with a line.
  const retired = s.status === 'retired';
  const deadline = changeDeadline(msg.bindTime);
  return (
    <div style={{ display: 'flex', justifyContent: mine ? 'flex-end' : 'flex-start', opacity: replaced || expired || kept || retired ? 0.55 : 1 }}>
      <div style={{ width: '84%', borderRadius: 20, background: '#fff', border: '1.5px solid rgba(129,42,236,0.22)', boxShadow: 'var(--liq-shadow-sm)', overflow: 'hidden' }}>
        <div style={{ padding: '12px 14px 13px' }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: 6, fontSize: 11, fontWeight: 800, letterSpacing: 0.06, textTransform: 'uppercase', color: 'var(--liq-primary-500)' }}>
            <Icon name={isTime ? 'clock' : 'map-pin'} size={13} stroke={2.4}/>
            {mine ? 'You suggested' : `${name} suggested`} · {isTime ? 'Meet time' : 'Meeting place'}
          </div>
          <div style={{ display: 'flex', alignItems: 'baseline', gap: 10, marginTop: 6, flexWrap: 'wrap' }}>
            <span style={{ fontFamily: 'var(--liq-font-serif)', fontWeight: 700, fontSize: 24, color: 'var(--liq-fg)', lineHeight: 1.1 }}>{value}</span>
            <span style={{ fontSize: 13, color: 'var(--liq-fg-subtle)', textDecoration: 'line-through' }}>{was}</span>
          </div>
          {!isTime && <div style={{ fontSize: 12.5, color: 'var(--liq-fg-muted)', marginTop: 3 }}>{s.value.type} · {s.value.address}</div>}
        </div>
        <div style={{ padding: '0 14px 13px', display: 'flex', flexDirection: 'column', gap: 8 }}>
          {s.status === 'agreed' && (
            <div style={{ display: 'flex', alignItems: 'center', gap: 6, fontSize: 13, fontWeight: 700, color: 'var(--liq-success-fg)' }}>
              <Icon name="check" size={15} stroke={2.8}/> Agreed{s.agreedAt ? ` · ${s.agreedAt}` : ''}
            </div>
          )}
          {replaced && <div style={{ fontSize: 12.5, fontWeight: 600, color: 'var(--liq-fg-muted)' }}>Replaced by a new suggestion</div>}
          {retired && <div style={{ fontSize: 12.5, fontWeight: 600, color: 'var(--liq-fg-muted)' }}>No longer possible</div>}
          {kept && <div style={{ fontSize: 12.5, fontWeight: 600, color: 'var(--liq-fg-muted)' }}>{mine ? `${name} kept the original` : 'You kept the original'}</div>}
          {expired && <div style={{ display: 'flex', alignItems: 'center', gap: 6, fontSize: 12.5, fontWeight: 700, color: 'var(--liq-fg-muted)' }}><Icon name="clock" size={13} stroke={2.4}/> Expired · not agreed by {deadline}</div>}
          {s.status === 'pending' && mine && (
            <>
              <div style={{ display: 'flex', alignItems: 'center', gap: 6, fontSize: 12.5, fontWeight: 700, color: 'var(--liq-fg-muted)' }}>
                <Icon name="clock" size={13} stroke={2.4}/> Waiting for {name}
              </div>
              <BindingNote name={name} time={msg.bindTime} place={msg.bindPlace} compact/>
            </>
          )}
          {s.status === 'pending' && !mine && (
            <div style={{ display: 'flex', alignItems: 'flex-start', gap: 9, padding: '9px 11px', borderRadius: 12, background: 'rgba(245,158,11,0.09)' }}>
              <Icon name="clock" size={15} stroke={2.4} style={{ color: '#b45309', flex: 'none', marginTop: 1 }}/>
              <div style={{ display: 'flex', flexDirection: 'column', gap: 2, minWidth: 0 }}>
                <span style={{ fontSize: 13.5, fontWeight: 700, color: '#78350f' }}>Answer by {deadline}</span>
                <span style={{ fontSize: 12.5, fontWeight: 500, color: '#92400e', lineHeight: 1.4, textWrap: 'pretty' }}>Until you agree, <strong style={{ fontWeight: 700, color: '#78350f' }}>{msg.bindTime} stays.</strong></span>
              </div>
            </div>
          )}
          {s.status === 'pending' && !mine && (
            <div style={{ display: 'flex', gap: 8 }}>
              <button onClick={onCounter} style={{ flex: 1, height: 44, borderRadius: 9999, cursor: 'pointer', background: '#fff', border: '1px solid var(--liq-border)', fontFamily: 'var(--liq-font-sans)', fontWeight: 700, fontSize: 13.5, color: 'var(--liq-fg)' }}>Suggest another</button>
              <button onClick={onAgree} style={{ flex: 1, height: 44, borderRadius: 9999, cursor: 'pointer', border: 'none', background: 'var(--su-grad-sunset)', color: '#fff', fontFamily: 'var(--liq-font-sans)', fontWeight: 700, fontSize: 14, boxShadow: 'var(--liq-shadow-cta)' }}>I agree</button>
            </div>
          )}
          {s.status === 'pending' && !mine && (
            // B6 (29 Nov 2026): third answer in the chat card.
            <button onClick={onKeep} style={{ alignSelf: 'center', minHeight: 40, padding: '0 14px', background: 'transparent', border: 'none', cursor: 'pointer', fontFamily: 'var(--liq-font-sans)', fontWeight: 700, fontSize: 13.5, color: 'var(--liq-fg-muted)' }}>Keep the original</button>
          )}
          {s.status === 'pending' && !mine && msg.agreeError && (
            <ChangeRetryLine onRetry={onRetry}>Couldn't agree. Check your connection and try again.</ChangeRetryLine>
          )}
        </div>
        <div style={{ padding: '7px 14px', borderTop: '1px solid var(--liq-border-soft)', fontSize: 11, fontWeight: 600, color: 'var(--liq-fg-subtle)', textAlign: mine ? 'right' : 'left' }}>{msg.time}</div>
      </div>
    </div>
  );
}

// Main-screen line under the time / place value while a change is live.
// Pending: the BINDING value stays big above this; the suggestion is shown
// small, with who still has to agree (3 Nov 2026). Agreed: new value is big,
// the old one struck through here.
function ChangeTag({ change, name = 'Leonie' }) {
  const agreed = change.status === 'agreed';
  const was = change.kind === 'time' ? change.was : change.was.name;
  const value = change.kind === 'time' ? change.value : change.value.name;
  if (!agreed) {
    const mine = change.by !== 'them';
    // Same amber box as the "Answer by" deadline note — one look for "pending".
    return (
      <div style={{ display: 'flex', alignItems: 'flex-start', gap: 9, padding: '9px 11px', borderRadius: 12, background: 'rgba(245,158,11,0.09)', marginTop: 8, width: '100%', boxSizing: 'border-box' }}>
        <Icon name="clock" size={15} stroke={2.4} style={{ color: '#b45309', flex: 'none', marginTop: 1 }}/>
        <div style={{ display: 'flex', flexDirection: 'column', gap: 2, minWidth: 0 }}>
          <span style={{ fontSize: 13.5, fontWeight: 700, color: '#78350f' }}>{mine ? `Waiting for ${name} to agree` : 'Waiting for you to agree'}</span>
          <span style={{ fontSize: 12.5, fontWeight: 500, color: '#92400e', lineHeight: 1.4, textWrap: 'pretty' }}>
            {mine ? 'You suggested' : `${name} suggested`} <strong style={{ fontWeight: 700, color: '#78350f' }}>{value}</strong>
          </span>
        </div>
      </div>
    );
  }
  // Agreed: the purple card shows only the latest reality. One quiet hint that
  // it changed — never a chain, always the ORIGINAL value; hidden after the
  // meet time (3 Nov 2026). No "Agreed" pill: everything on purple is agreed.
  return (
    <div style={{ display: 'flex', alignItems: 'center', gap: 6, marginTop: 4, width: '100%', fontSize: 12.5, color: 'var(--liq-fg-muted)' }}>
      <Icon name="refresh" size={12} stroke={2.4} style={{ flex: 'none' }}/>
      <span><strong style={{ fontWeight: 700, color: 'var(--liq-fg)' }}>Changed</strong> · was <span style={{ textDecoration: 'line-through' }}>{was}</span></span>
    </div>
  );
}

// ─────────────────────────────────────────────────────────────
// ScreenChatChange — the chat with structured time/place suggestions.
// role 'sender' = you suggest · 'receiver' = Leonie suggested, you answer.
// stage (sender): 'start' · 'sent' — initialSheet opens a picker on load.
// ─────────────────────────────────────────────────────────────
const CHANGE_SEED = [
  { id: 1, reason: 'onway', text: 'Looking forward to tonight!', mine: false, time: '17:20' },
];
function changeMsg(kind, value, mine, time, status = 'pending') {
  return {
    id: Date.now() + Math.random(), mine, time,
    bindTime: CHANGE_ORIGINAL.time, bindPlace: CHANGE_ORIGINAL.place.name,
    suggestion: { kind, value, was: kind === 'time' ? CHANGE_ORIGINAL.time : CHANGE_ORIGINAL.place, status },
  };
}
// Failure frames (10 Nov 2026): sendError (picker footer) · agreeError (receiver card) ·
// placesState 'error' · initialQuery for the empty search.
function ScreenChatChange({ name = 'Leonie', time = '17:42', role = 'sender', stage = 'start', kind = 'time', initialSheet = null, initialPick = null, seed = null, sendError = false, agreeError = false, placesState = 'ok', initialQuery = '' }) {
  const initial = React.useMemo(() => {
    const base = seed || CHANGE_SEED;
    const v = kind === 'place' ? CHANGE_PLACES[0] : '19:30';
    // 6 Dec 2026: suggested on the main screen before messaging opened, not answered yet →
    // the open request is the first card in the chat once it opens (one place for it).
    if (role === 'receiver' && stage === 'early') return [{ ...changeMsg(kind, v, false, '16:02'), agreeError },
      { id: 'opened', system: true, expired: true, text: `Messaging opened at 17:30 — answer ${name}'s suggestion here or on the main screen.` }];
    if (role === 'receiver' && stage === 'kept') return [...base, changeMsg(kind, v, false, '17:38', 'kept'),
      { id: 'kept', system: true, expired: true, text: `You kept ${CHANGE_ORIGINAL.time}.` }];
    if (role === 'receiver') return [...base, { ...changeMsg(kind, v, false, '17:38'), agreeError }];
    if (stage === 'sent') return [...base, changeMsg(kind, v, true, '17:41')];
    // 28 Dec 2026: Keep the original — a line for both (requester: '{name} kept 19:00.').
    if (stage === 'kept') return [...base, changeMsg(kind, v, true, '17:41', 'kept'),
      { id: 'kept', system: true, expired: true, text: `${name} kept ${CHANGE_ORIGINAL.time}.` }];
    if (stage === 'place-retired') return [...base, changeMsg('place', CHANGE_PLACES[0], false, '16:58', 'retired'),
      { id: 'ret', system: true, expired: true, text: `Place changes are no longer possible, so ${CHANGE_ORIGINAL.place.name} stays.` }];
    if (stage === 'expired') return [...base, changeMsg(kind, v, true, '17:41', 'expired'),
      { id: 'exp', system: true, expired: true, text: `No answer by ${changeDeadline(CHANGE_ORIGINAL.time)} — ${CHANGE_ORIGINAL.time} stays.` }];
    return base;
  }, []);
  const [messages, setMessages] = React.useState(initial);
  const [sheet, setSheet] = React.useState(initialSheet);
  const [draftKey, setDraftKey] = React.useState(null);
  const [draftText, setDraftText] = React.useState('');

  // Header shows the BINDING values: only an agreed suggestion moves them.
  const latest = (kind) => [...messages].reverse().find(m => m.suggestion && m.suggestion.kind === kind && m.suggestion.status === 'agreed');
  const tMsg = latest('time'), pMsg = latest('place');
  const headerTime = tMsg ? tMsg.suggestion.value : CHANGE_ORIGINAL.time;
  const headerPlace = pMsg ? pMsg.suggestion.value.name : CHANGE_ORIGINAL.place.name;

  function send(kind, value) {
    setMessages(ms => [...ms.map(m => (m.suggestion && m.suggestion.kind === kind && m.suggestion.status === 'pending') ? { ...m, suggestion: { ...m.suggestion, status: 'replaced' } } : m), changeMsg(kind, value, true, time)]);
    setSheet(null);
  }
  function agree(id) {
    let label = '';
    setMessages(ms => {
      const next = ms.map(m => {
        if (m.id !== id) return m;
        const s = m.suggestion;
        label = s.kind === 'time' ? `Meet time is now ${s.value}` : `Meeting place is now ${s.value.name}`;
        return { ...m, suggestion: { ...s, status: 'agreed', agreedAt: time } };
      });
      return [...next, { id: Date.now(), system: true, text: label }];
    });
  }
  function keep(id) {
    setMessages(ms => [...ms.map(m => m.id === id ? { ...m, suggestion: { ...m.suggestion, status: 'kept' } } : m), { id: Date.now(), system: true, expired: true, text: `You kept ${CHANGE_ORIGINAL.time}.` }]);
  }
  function pick(key) {
    if (key === 'time' || key === 'place') { setSheet(key); return; }
    setDraftKey(key); setDraftText(reasonFor(key).prefill);
  }
  function sendText() {
    if (!draftText.trim()) return;
    setMessages(m => [...m, { id: Date.now(), reason: draftKey, text: draftText.trim(), mine: true, time, read: false }]);
    setDraftKey(null); setDraftText('');
  }

  return (
    <Phone time={time}>
      <div style={{ position: 'relative', display: 'flex', flexDirection: 'column', height: '100%' }}>
        <ChatHeader name={name} when={`Today · ${headerTime}`} place={headerPlace}/>
        <ThreadScroll style={{ overflow: 'auto', padding: '14px 14px 8px', display: 'flex', flexDirection: 'column', gap: 12, background: '#fff' }}>
          {messages.map((m, i) => m.system
            ? (m.expired
              ? <SystemLine key={m.id} icon="clock">{m.text}</SystemLine>
              : <SystemLine key={m.id} icon="check" tone="success">{m.text}</SystemLine>)
            : m.suggestion
              ? <ChangeSuggestionCard key={m.id} msg={m} mine={m.mine} name={name}
                  onAgree={() => agree(m.id)} onCounter={() => setSheet(m.suggestion.kind)} onRetry={() => agree(m.id)} onKeep={() => keep(m.id)}/>
              : <ChatBubble key={m.id} msg={m} mine={m.mine} name={name}
                  showAvatar={!m.mine && (i === messages.length - 1 || messages[i + 1]?.mine)}/>
          )}
        </ThreadScroll>
        {/* 6 Dec 2026: current composer — all chips visible (was the one-row PersistentComposer) */}
        <ChatDock selectedKey={draftKey} text={draftText} onPick={pick} onText={setDraftText} onSend={sendText}/>
        {sheet === 'time' && <TimeChangeSheet name={name} current={CHANGE_ORIGINAL.time} initial={initialPick} sendError={sendError} onSend={v => send('time', v)} onClose={() => setSheet(null)}/>}
      </div>
    </Phone>
  );
}

Object.assign(window, {
  ScreenChatChange, TimeChangeSheet, ChangeSuggestionCard, ChangeTag, BindingNote, ChangeError, ChangeRetryLine,
  CHANGE_ORIGINAL, CHANGE_PLACES,
});
