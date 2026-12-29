// ═════════════════════════════════════════════════════════════
// Date 02 — Coordinate chat · REFERENCE IMPLEMENTATION · update for the proof rework (18 Dec 2026)
// Extracted from ui_kits/show-up/screens-date-chat.jsx, state of 18 Dec 2026. Re-extract, never edit here.
// Rules: design_handoff_showup/showup-proof-rules.md §3, §7 · story: date/tickets/02-chat-update.md
// Only the parts that changed since the 17 Nov build — the rest of the chat (tutorial, BigActionChip, thread,
// errors) stays as built from the 17 Nov reference.
//
// FRAMES ON THE SPEC SHEET
//   A  Start — no Change location                <ScreenChatEntry/>
//   B  I arrived inside the window → I'm here     <ScreenChatEntry time="18:56" initialCheckInPopup="qr"/>
//   C  I can't make it today — guide              <ScreenChatOpen initialKey="cancel"/>
//   D  …after meet − 0:45                         <ScreenChatOpen initialKey="cancel" changeClosed/>
//   E  Call it off card in the thread (Date 11)   <ScreenChatOpen initialKey={null} seed={[your cancel message]}/>
//   F  From the meet time — chips hidden          <ScreenChatOpen initialKey={null} pastMeet/>
//   G  Early suggestion = first card (Date 05)    <ScreenChatChange role="receiver" stage="early"/>
//
// WHAT CHANGED
//   chatReasonsVisible — hides cant_make_it from the meet time on / after your own I'm here, and change_time
//                        when no time change is possible. change_place is gone.
//   useArrivedGate     — windowOpen: I arrived runs I'm here only inside meet − 10 … meet + 30.
//   CancelGuide        — changeOpen: drops the "move it to later today" advice when no time change is possible.
//   ScreenChatOpen     — End the date card/sheet removed (legacyEndCard is canvas-only, retired); CallOffCard
//                        (Date 11) in its slot; CallOffCancelSheet; chat closes on called off.
//
// NOT IN THIS FILE — load first: screen-imhere-reference.jsx (03) · screen-call-off-reference.jsx (11)
//   · screen-cancel-my-date-reference.jsx (07) · the 17 Nov chat reference for BigActionChip, SystemLine, REASON_TONES, the thread.
// ═════════════════════════════════════════════════════════════

const useState02 = React.useState, useRef02 = React.useRef, useEffect02 = React.useEffect;

// ─────────────────────────────────────────────────────────────
// The six coordination reasons ("text stones"). Each carries an icon, a
// tone family, and a pre-filled draft the sender can edit before sending.
// ─────────────────────────────────────────────────────────────
// 1 Dec 2026 (proof rework): 'place' retired (no location change, rule 3) — kept in
// CHAT_REASONS_ALL only so old thread seeds still resolve. "I arrived" runs I'm here (C2).
const CHAT_REASONS_ALL = [
  { key: 'onway',  label: "I'm on my way",    short: 'On my way',   icon: 'navigation', tone: 'orange', prefill: 'On my way now — see you in a few!' },
  { key: 'arrived',label: 'I arrived', short: 'Arrived', icon: 'check', tone: 'orange', prefill: "I'm here at the meeting point — see you soon!" },
  { key: 'find',   label: "I can't spot you", short: "Can't find", icon: 'binoculars', tone: 'orange', prefill: "I'm here but can't spot you — where are you sitting?" },
  { key: 'when',   label: 'When will you arrive?', short: 'When?', icon: 'walking',    tone: 'orange', prefill: "When do you think you'll get here?" },
  { key: 'time',   label: 'Change meet time', short: 'Meet time',  icon: 'clock',      tone: 'violet', prefill: 'Could we push the start a little? Would 19:30 work for you?' },
  { key: 'place',  label: 'Change location',  short: 'Location',    icon: 'map-pin',    tone: 'violet', prefill: 'Would you mind if we switched spots? ' },
  { key: 'late',   label: "I'm running late", short: 'Late',        icon: 'hourglass',  tone: 'orange', prefill: 'Running about 10 min late — sorry! Almost there.' },
  { key: 'cancel', label: "I can't make it today", short: "Can't make it", icon: 'frown',    tone: 'darkred', prefill: '' }, // no prefill — the user writes their own apology after CancelGuide → Got it
];

const CHAT_REASONS = CHAT_REASONS_ALL.filter(r => r.key !== 'place');

function reasonFor(key) { return CHAT_REASONS_ALL.find(r => r.key === key) || CHAT_REASONS_ALL[0]; }

// 18 Dec 2026 (user, Date 02): chips that can no longer do anything are hidden, never shown dead.
// "I can't make it today" — hidden from the meet time on and after your own I'm here (Call it off together
// only works until the meet time; sending it would remove your Cancel my date link and leave no way out).
// "Change meet time" — hidden when a time change is no longer possible (meet − 0:45, either I'm here, no later slot).
function chatReasonsVisible({ pastMeet = false, youHere = false, changeClosed = false } = {}) {
  return CHAT_REASONS.filter(r =>
    !(r.key === 'cancel' && (pastMeet || youHere)) &&
    !(r.key === 'time' && (pastMeet || youHere || changeClosed)));
}

// ─────────────────────────────────────────────────────────────
// "I arrived at the spot" gate (2 Nov 2026). Until the user has checked in,
// the Arrived chip runs the check-in flow (guard → done) instead of opening
// the chat. Once checked in, it opens the chat with the prefill as before.
// Returns { gate(key, proceed), sheets } — render sheets inside the Phone.
// ─────────────────────────────────────────────────────────────
// 1 Dec 2026: runs I'm here (locating → your code), no guard, no undo.
// windowOpen (18 Dec 2026): 'I arrived' runs I'm here only inside the I'm here window (meet − 10 to meet + 30).
// Outside it, it is an ordinary chip — it posts its message, nothing else (I'm here can't run then).
function useArrivedGate(name, initialCheckedIn = false, initialPopup = null, windowOpen = true) {
  const legacy = ({ confirm: 'locating', done: 'qr' })[initialPopup] || initialPopup || null;
  const here = useImHere({ name, initialState: initialCheckedIn ? 'you' : 'none', initialPopup: legacy });
  const checkedIn = here.state !== 'none';
  function gate(key, proceed) {
    if (key === 'arrived' && !checkedIn && windowOpen) { here.tap(); return; }
    proceed(key);
  }
  return { gate, sheets: here.sheets, checkedIn, undone: false };
}

// CancelGuide — shown in the thread while "I can't make it today" is the
// selected chip, before anything is sent. Local only, never sent to the match.
// ─────────────────────────────────────────────────────────────
// changeOpen (18 Dec 2026): the "move it to later today" advice only while a time change is still possible.
function CancelGuide({ name = 'Leonie', acked = false, onAck, changeOpen = true }) {
  const t = REASON_TONES.darkred;
  const boxRef = React.useRef(null);
  React.useEffect(() => revealInThread(boxRef.current), [acked]);
  if (acked) return (
    <div ref={boxRef} style={{ marginTop: 'auto', alignSelf: 'center', display: 'flex', alignItems: 'center', gap: 6, fontSize: 12, fontWeight: 600, color: 'var(--liq-fg-subtle)' }}>
      <Icon name="check" size={12} stroke={2.6}/>Explain why, say sorry — in your own words.
    </div>
  );
  const b = { color: 'var(--liq-fg)', fontWeight: 700 };
  const p = { margin: 0, fontSize: 12.5, lineHeight: 1.38, color: 'var(--liq-fg-muted)', textWrap: 'pretty' };
  return (
    <div ref={boxRef} style={{ marginTop: 'auto', background: t.bg, border: `1.5px solid ${t.chipBorder}`, borderRadius: 16, padding: '10px 12px', display: 'flex', flexDirection: 'column', gap: 5 }}>
      <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
        <span style={{ width: 26, height: 26, borderRadius: 8, background: '#fff', color: t.fg, display: 'inline-flex', alignItems: 'center', justifyContent: 'center', flex: 'none' }}><Icon name="frown" size={14} stroke={2.3}/></span>
        <span style={{ fontSize: 14.5, fontWeight: 700, color: t.fg }}>Life happens — handle it with respect</span>
      </div>
      <p style={p}>Show Up is for reliable, committed people who want to meet in real life, quickly. But sometimes life gets in the way. If there's really no way you can make it, <strong style={b}>explain why and say sorry</strong>. {name} has freed up time for you and is looking forward to meeting you.</p>
      {changeOpen
        ? <p style={p}>Better still: <strong style={b}>move it to later today</strong> instead of cancelling. If that doesn't work, call it off together so you can both search again. The chat closes once you both agree.</p>
        : <p style={p}>Then <strong style={b}>call it off together</strong> so you can both search again. The chat closes once you both agree.</p>}
      <button onClick={onAck} style={{ marginTop: 3, alignSelf: 'stretch', minHeight: 40, borderRadius: 9999, border: 'none', background: t.fg, color: '#fff', fontFamily: 'var(--liq-font-sans)', fontSize: 14.5, fontWeight: 700, cursor: 'pointer' }}>Got it</button>
    </div>
  );
}

// ─────────────────────────────────────────────────────────────
// A · ScreenChatEntry — first open of the message window.
// Tapping a reason opens the chat (B) with that chip's prefill.
// ─────────────────────────────────────────────────────────────
function ScreenChatEntry({ name = 'Leonie', time = '17:42', onPick, checkedIn = false, initialCheckInPopup = null, pastMeet = false, changeClosed = false, windowOpen = true }) {
  const { gate, sheets, undone } = useArrivedGate(name, checkedIn, initialCheckInPopup, windowOpen);
  const [openKey, setOpenKey] = useState02(null);
  if (undone) return <ScreenMatchCoord coordOpen={true} checkInFlow/>;
  if (openKey === 'time' || openKey === 'place') return <ScreenChatChange name={name} time={time} initialSheet={openKey}/>;
  if (openKey) return <ScreenChatOpen name={name} time={time} initialKey={openKey} checkedIn/>;
  const choose = (key) => gate(key, k => (onPick ? onPick(k) : setOpenKey(k)));
  return (
    <Phone time={time}>
      <div style={{ position: 'relative', display: 'flex', flexDirection: 'column', height: '100%' }}>
        <ChatHeader name={name}/>

        <div className="su-noscroll" style={{
          flex: 1, overflow: 'auto', padding: '20px 16px 20px',
          display: 'flex', flexDirection: 'column',
          background: '#fff',
        }}>
          {/* Guide */}
          <div style={{ display: 'flex', flexDirection: 'column', alignItems: 'center', textAlign: 'center', marginBottom: 20 }}>
            <h2 className="su-underlined" style={{
              fontFamily: 'var(--liq-font-serif)', fontWeight: 700, fontSize: 25, letterSpacing: '-0.02em',
              margin: '0 0 8px', color: 'var(--liq-fg)', lineHeight: 1.14, whiteSpace: 'nowrap',
            }}>Start with a <em>reason</em></h2>
            <p style={{ fontSize: 14, color: 'var(--liq-fg-muted)', margin: 0, lineHeight: 1.5, maxWidth: 290, textWrap: 'pretty' }}>
              Tap one that fits best to start the chat.
            </p>
          </div>

          {/* Big chip grid — everything visible, no hunting */}
          <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 10 }}>
            {chatReasonsVisible({ pastMeet, youHere: checkedIn, changeClosed }).map(r => (
              <BigActionChip key={r.key} reason={r} onClick={() => choose(r.key)}/>
            ))}
          </div>

          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'center', gap: 6, marginTop: 18 }}>
            <Icon name="lock" size={12} stroke={2.3} style={{ color: 'var(--liq-fg-subtle)' }}/>
            <span style={{ fontSize: 11.5, fontWeight: 600, color: 'var(--liq-fg-subtle)' }}>We log which reason you pick — never what you type.</span>
          </div>
        </div>
        {sheets}
      </div>
    </Phone>
  );
}

// ─────────────────────────────────────────────────────────────
// B · ScreenChatOpen — chat open, keyboard up, chips above the keyboard.
//
// Dock order (top → bottom): message field · action chips · keyboard.
// The chips sit closest to the thumb; the field rides a little higher.
// ─────────────────────────────────────────────────────────────
// 1 Dec 2026 (F3): after an "I can't make it today" message the thread shows the Call it off
// together card (until the meet time; pastMeet hides it). initialCallOff: 'offer' · 'waiting' ·
// 'received' · 'declined'. legacyEndCard renders the retired End the date card (Retired section).
function ScreenChatOpen({ name = 'Leonie', time = '17:42', seed = [], initialKey = 'late', checkedIn = false, initialEndSheet = false, loadFailed = false, initialEndError = false, initialCallOff = null, pastMeet = false, legacyEndCard = false, initialCancelSheet = false, cancelError = false, changeClosed = false, windowOpen = true }) {
  // 9 Nov 2026 — three error states: loadFailed (thread replaced, header stays),
  // a seed message with failed: true (stays in the thread, tap the line to resend),
  // initialEndError (End date sheet stays open with the error; End date retries).
  const { gate, sheets } = useArrivedGate(name, checkedIn, null, windowOpen);
  const [loadErr, setLoadErr] = useState02(loadFailed);
  const [endErr, setEndErr] = useState02(initialEndError);
  const [changeKey, setChangeKey] = useState02(null);
  const [messages, setMessages] = useState02(seed);
  const [selectedKey, setSelectedKey] = useState02(initialKey);
  const [text, setText] = useState02(initialKey ? reasonFor(initialKey).prefill : '');
  const [cancelAck, setCancelAck] = useState02(false);
  const [endSheet, setEndSheet] = useState02(initialEndSheet);
  const [ended, setEnded] = useState02(false);
  const [callOff, setCallOff] = useState02(initialCallOff);
  const [calledOff, setCalledOff] = useState02(false);
  const dcChat = window.DCCtx ? React.useContext(window.DCCtx) : null;
  const hasCancelMsg = messages.some(m => m.reason === 'cancel');
  // 10 Dec 2026 (user, Date 11): only the person who SENT "I can't make it today" is offered Call it off
  // together; the other person sees the message and waits for the request. One request per date:
  // after a decline + Keep the date the card stays 'kept'.
  const myCancelMsg = messages.some(m => m.reason === 'cancel' && m.mine);
  const callOffMode = callOff || (myCancelMsg && !pastMeet ? 'offer' : null);
  const [cancelSheet, setCancelSheet] = useState02(initialCancelSheet);
  const [cancelledAlone, setCancelledAlone] = useState02(false);
  const taRef = useRef02(null);
  useEffect02(() => {
    const el = taRef.current; if (!el) return;
    el.style.height = 'auto'; el.style.height = Math.min(el.scrollHeight, 90) + 'px';
  }, [text]);

  const sel = selectedKey ? reasonFor(selectedKey) : null;
  // "I can't make it today": field and send stay locked until the guide is acknowledged.
  const fieldLocked = selectedKey === 'cancel' && !cancelAck;
  const canSend = !fieldLocked && !!text.trim();
  function pick(key) {
    if (key === 'time' || key === 'place') { setChangeKey(key); return; }
    gate(key, k => { setSelectedKey(k); setText(reasonFor(k).prefill); setCancelAck(false); });
  }
  function ackCancel() { setCancelAck(true); setTimeout(() => taRef.current && taRef.current.focus(), 0); }
  function send() {
    if (!canSend) return;
    setMessages(m => [...m, { id: Date.now(), reason: selectedKey, text: text.trim(), mine: true, time, read: false }]);
    setSelectedKey(null); setText('');
  }

  if (ended) return <ScreenPartnerCancelled name={name} viaChat endedByYou/>;
  if (calledOff) return <ScreenCalledOffTogether name={name}/>;
  if (cancelledAlone) return <ScreenCancelledAlone name={name}/>;
  if (changeKey) return <ScreenChatChange name={name} time={time} initialSheet={changeKey} seed={messages}/>;
  return (
    <Phone time={time}>
      <div style={{ display: 'flex', flexDirection: 'column', height: '100%' }}>
        <ChatHeader name={name}/>

        {loadErr ? (
          <div style={{ flex: 1, display: 'flex', flexDirection: 'column', alignItems: 'center', justifyContent: 'center', gap: 14, padding: '0 32px', textAlign: 'center', background: '#fff' }}>
            <div style={{ width: 56, height: 56, borderRadius: 18, background: 'rgba(129,42,236,0.10)', color: 'var(--liq-primary-500)', display: 'flex', alignItems: 'center', justifyContent: 'center' }}>
              <Icon name="refresh" size={24} stroke={2.1}/>
            </div>
            <p style={{ margin: 0, maxWidth: 290, fontSize: 15, lineHeight: 1.45, fontWeight: 500, color: 'var(--liq-fg-muted)', textWrap: 'pretty' }}>Couldn't load your chat. Check your connection and try again.</p>
            <div style={{ marginTop: 4 }}><Button variant="primary" size="md" onClick={() => setLoadErr(false)}>Try again</Button></div>
          </div>
        ) : (<>
        {/* Thread */}
        <ThreadScroll style={{
          overflow: 'auto', padding: selectedKey === 'cancel' && !cancelAck ? '6px 14px 6px' : '14px 14px 8px',
          display: 'flex', flexDirection: 'column', gap: 12,
          background: '#fff',
        }}>
          {messages.map((m, i) => m.failed ? (
            <div key={m.id} style={{ display: 'flex', flexDirection: 'column', alignItems: 'flex-end', gap: 4 }}>
              <div style={{ width: '100%', opacity: 0.6 }}><ChatBubble msg={m} mine name={name}/></div>
              <button role="alert" onClick={() => setMessages(ms => ms.map(x => x.id === m.id ? { ...x, failed: false } : x))} style={{ minHeight: 44, display: 'inline-flex', alignItems: 'center', gap: 6, padding: '0 2px', maxWidth: 280, textAlign: 'right', fontFamily: 'var(--liq-font-sans)', fontSize: 12, fontWeight: 600, lineHeight: 1.35, color: 'var(--liq-danger-fg)', cursor: 'pointer' }}>
                <Icon name="alert-circle" size={14} stroke={2.4} style={{ flex: 'none' }}/>
                <span style={{ textWrap: 'pretty' }}>Couldn't send. Check your connection and try again.</span>
              </button>
            </div>
          ) : (
            <ChatBubble key={m.id} msg={m} mine={m.mine} name={name}
              showAvatar={!m.mine && (i === messages.length - 1 || messages[i + 1]?.mine)}/>
          ))}
          {selectedKey === 'cancel' && <CancelGuide name={name} acked={cancelAck} onAck={ackCancel} changeOpen={!changeClosed}/>}
          {legacyEndCard && hasCancelMsg && selectedKey !== 'cancel' && <EndDateCard name={name} onEnd={() => setEndSheet(true)}/>}
          {!legacyEndCard && callOffMode && selectedKey !== 'cancel' && (
            <CallOffCard mode={callOffMode} name={name}
              onRequest={() => setCallOff('waiting')} onAgree={() => setCalledOff(true)} onKeep={() => setCallOff('kept')}
              onCancelAlone={() => setCancelSheet(true)}/>
          )}
        </ThreadScroll>

        {/* ── DOCK: field (top) · chips (middle) · keyboard (bottom) ── */}
        <div style={{
          flex: 'none',
          background: 'rgba(255,251,247,0.96)', backdropFilter: 'blur(20px)', WebkitBackdropFilter: 'blur(20px)',
          borderTop: '1px solid var(--liq-border-soft)',
        }}>
          {/* Message field — sits a little higher, out of the thumb's main path */}
          <div style={{ display: 'flex', alignItems: 'flex-end', gap: 9, padding: '11px 14px 9px' }}>
            <div style={{
              flex: 1, display: 'flex', alignItems: 'center',
              borderRadius: 20, background: '#fff',
              border: `1.5px solid ${sel && !fieldLocked ? 'var(--liq-fg)' : 'var(--liq-border)'}`,
              background: fieldLocked ? 'var(--liq-border-soft)' : '#fff',
              padding: '9px 14px', transition: 'border-color 160ms, background 160ms',
            }}>
              <textarea ref={taRef} rows={1} value={text} disabled={fieldLocked}
                onChange={e => setText(e.target.value)}
                placeholder={fieldLocked ? 'Read the note above, then tap Got it' : selectedKey === 'cancel' ? `Explain why and say sorry to ${name}…` : 'Type a message, or tap a chip below'}
                style={{
                  flex: 1, border: 'none', outline: 'none', background: 'transparent', resize: 'none',
                  fontFamily: 'var(--liq-font-sans)', fontSize: 14.5, fontWeight: 500,
                  lineHeight: 1.4, color: 'var(--liq-fg)', maxHeight: 90, cursor: 'text',
                }}/>
            </div>
            <button onClick={send} disabled={!canSend} style={{
              width: 46, height: 46, borderRadius: 9999, flex: 'none',
              background: canSend ? 'var(--su-grad-sunset)' : 'var(--liq-border)',
              color: '#fff', boxShadow: canSend ? 'var(--liq-shadow-violet)' : 'none',
              display: 'inline-flex', alignItems: 'center', justifyContent: 'center',
              transition: 'background 160ms',
            }}>
              <Icon name="send" size={19} stroke={2.1} style={{ marginLeft: -1, marginTop: 1 }}/>
            </button>
          </div>

          {/* Action chips — big, all visible (wrap), directly above keyboard */}
          <div style={{ padding: '2px 14px 10px' }}>
            <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 6 }}>
              {chatReasonsVisible({ pastMeet, youHere: checkedIn, changeClosed }).map(r => (
                <BigActionChip key={r.key} reason={r} compact
                  active={r.key === selectedKey} onClick={() => pick(r.key)}/>
              ))}
            </div>
          </div>
        </div>

        <FauxKeyboard/>
        </>)}
        {endSheet && <EndDateSheet name={name} error={endErr} onKeep={() => { setEndSheet(false); setEndErr(false); }} onEnd={() => { setEndSheet(false); setEndErr(false); setEnded(true); }}/>}
        {sheets}
        {cancelSheet && <CallOffCancelSheet name={name} error={cancelError} onKeep={() => { setCancelSheet(false); setCallOff('kept'); }} onConfirm={() => { setCancelSheet(false); setCancelledAlone(true); }}/>}
      </div>
    </Phone>
  );
}

// ChatDock (6 Dec 2026): the current chat composer as one piece — free text field
// on top, every action chip visible in a 2-column grid below (same as ScreenChatOpen).
// Used by the Change screens, which still had the old one-row PersistentComposer.
function ChatDock({ selectedKey = null, text = '', onPick, onText, onSend, placeholder = 'Type a message, or tap a chip below', keyboard = false }) {
  const canSend = !!(text && text.trim());
  return (<>
    <div style={{ flex: 'none', background: 'rgba(255,251,247,0.96)', backdropFilter: 'blur(20px)', WebkitBackdropFilter: 'blur(20px)', borderTop: '1px solid var(--liq-border-soft)' }}>
      <div style={{ display: 'flex', alignItems: 'flex-end', gap: 9, padding: '11px 14px 9px' }}>
        <div style={{ flex: 1, display: 'flex', alignItems: 'center', borderRadius: 20, background: '#fff', border: `1.5px solid ${selectedKey ? 'var(--liq-fg)' : 'var(--liq-border)'}`, padding: '9px 14px', transition: 'border-color 160ms' }}>
          <textarea rows={1} value={text} onChange={e => onText && onText(e.target.value)} placeholder={placeholder}
            style={{ flex: 1, border: 'none', outline: 'none', background: 'transparent', resize: 'none', fontFamily: 'var(--liq-font-sans)', fontSize: 14.5, fontWeight: 500, lineHeight: 1.4, color: 'var(--liq-fg)', maxHeight: 90, cursor: 'text' }}/>
        </div>
        <button onClick={canSend ? onSend : undefined} disabled={!canSend} style={{ width: 46, height: 46, borderRadius: 9999, flex: 'none', background: canSend ? 'var(--su-grad-sunset)' : 'var(--liq-border)', color: '#fff', boxShadow: canSend ? 'var(--liq-shadow-violet)' : 'none', display: 'inline-flex', alignItems: 'center', justifyContent: 'center', transition: 'background 160ms' }}>
          <Icon name="send" size={19} stroke={2.1} style={{ marginLeft: -1, marginTop: 1 }}/>
        </button>
      </div>
      <div style={{ padding: '2px 14px 10px' }}>
        <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 6 }}>
          {CHAT_REASONS.map(r => (
            <BigActionChip key={r.key} reason={r} compact active={r.key === selectedKey} onClick={() => onPick && onPick(r.key)}/>
          ))}
        </div>
      </div>
    </div>
    {keyboard && <FauxKeyboard/>}
  </>);
}

Object.assign(window, { CHAT_REASONS, chatReasonsVisible, useArrivedGate, CancelGuide, ScreenChatEntry, ScreenChatOpen, ChatDock });
