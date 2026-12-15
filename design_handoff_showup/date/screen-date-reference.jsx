// ═════════════════════════════════════════════════════════════
// Date 01 — the Date screen · REFERENCE IMPLEMENTATION · update for the proof rework (8 Dec 2026)
// Re-extracted from ui_kits/show-up/ (screens-date-chat.jsx, screens-date.jsx, screens-date-change.jsx),
// state of 8 Dec 2026. The kit is the source of truth; re-extract, never edit here.
// Rules: design_handoff_showup/showup-proof-rules.md · story: date/tickets/01-date-screen-update.md
//
// WHAT MATTERS FOR DATE 01 (UPDATE)
//   ScreenMatchCoord      — the screen. Props for the sheet frames:
//                           A  coordOpen={false} checkInFlow                    (locked, one Change meet time pill)
//                           B  coordOpen={true}  checkInFlow hereWindow="open"   (available, I'm here bar)
//                           D  coordOpen={false} tall checkInFlow                (full scroll)
//                           G  coordOpen={true}  hereState="you" hereWindow="open" (after your I'm here: no cancel link)
//                           H  checkInFlow earlyChange change={{ kind:'time', value:'19:30', was:'19:00', status:'pending', by:'you' }} (chat not open yet · link gone)
//                           I  coordOpen={true}  checkInFlow cancelGone="calloff"   (link gone after I can't make it today)
//                           J  coordOpen={true}  checkInFlow coordUnread={{ calloff: true, time, deadline }} (call-off card slot)
//   The footer: here.state !== 'none' ? DateStatusBar : ImHereBar — both from screen-imhere-reference.jsx (Date 03)
//   CoordinateModule      — locked (ONE Change meet time pill, no location) · available · unread. Its arrival
//                           branch is Date 03, its request branch Date 05, its calloff branch Date 11.
//   DateWorksCard         — "How the date works": I'm here row, Halfway between you, End date row (8 Dec)
//   The red link          — Cancel my date: until your own I'm here, gone for good once YOU suggested a time
//                           (change.by === 'you') or sent I can't make it today (cancelGone) → quiet line
//   ShowUpCount           — the 4/5 pill + ⓘ (Search 01 builds it; ⑩ and ⑫ consume it)
//
// NOT IN THIS FILE — load their reference files first:
//   screen-imhere-reference.jsx (Date 03): useImHere, ImHereBar, DateStatusBar, every I'm here sheet
//   screen-match-mate-reference.jsx (Date 10): MatchMateCard
//   The sheets ScreenMatchCoord opens (Report, End date, Cancel my date) live in their own stories' files.
// Shell: Phone, Card, Icon, Chip, Button, Avatar, PortraitPlaceholder, ShowUpCount, TabBar → components/shared.jsx
// Order of authority: this file wins on numbers · the ticket wins on behaviour, scope and copy · the PNG wins on nothing.
// ═════════════════════════════════════════════════════════════

const { useState: useChatState, useRef: useChatRef, useEffect: useChatEffect } = React;
const { useState: useStateDate } = React;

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

const REASON_TONES = {
  violet: { fg: 'var(--liq-primary-500)', bg: 'rgba(129,42,236,0.10)', chipBorder: 'rgba(129,42,236,0.20)' },
  orange: { fg: 'var(--liq-orange-500)',  bg: 'rgba(254,104,57,0.11)', chipBorder: 'rgba(254,104,57,0.22)' },
  danger: { fg: 'var(--liq-danger-fg)',   bg: 'rgba(251,50,59,0.10)',  chipBorder: 'rgba(251,50,59,0.22)' },
  darkred:{ fg: '#8E1116',                bg: 'rgba(142,17,22,0.09)',  chipBorder: 'rgba(142,17,22,0.28)' },
};

// ─────────────────────────────────────────────────────────────
// Reason badge — the little labelled pill that rides at the top of every
// coordination bubble, so a message always reads as a structured signal
// ("Running late") rather than open-ended chatter.
// ─────────────────────────────────────────────────────────────
function ReasonBadge({ reasonKey, onLight = false }) {
  const r = reasonFor(reasonKey);
  const t = REASON_TONES[r.tone];
  return (
    <span style={{
      display: 'inline-flex', alignItems: 'center', gap: 5,
      padding: '3px 9px 3px 7px', borderRadius: 9999,
      background: onLight ? t.bg : 'rgba(255,255,255,0.22)',
      color: onLight ? t.fg : '#fff',
      fontFamily: 'var(--liq-font-sans)', fontSize: 10.5, fontWeight: 800,
      letterSpacing: 0.05, textTransform: 'uppercase', whiteSpace: 'nowrap',
    }}>
      <Icon name={r.icon} size={11} stroke={2.5}/>
      {r.label}
    </span>
  );
}

// ─────────────────────────────────────────────────────────────
// CopyAddress — tap to copy the meeting address to the clipboard.
// Self-contained state so it can drop into any read-only place card.
// ─────────────────────────────────────────────────────────────
function CopyAddress({ address }) {
  const [copied, setCopied] = useChatState(false);
  const timerRef = useChatRef(null);
  const copy = () => {
    try { navigator.clipboard && navigator.clipboard.writeText(address); } catch (e) {}
    setCopied(true);
    clearTimeout(timerRef.current);
    timerRef.current = setTimeout(() => setCopied(false), 1600);
  };
  return (
    <button onClick={copy} style={{
      display: 'inline-flex', alignItems: 'center', gap: 5,
      padding: '4px 10px 4px 8px', borderRadius: 9999, flex: 'none',
      background: copied ? 'rgba(0,171,85,0.14)' : '#fff',
      border: `1px solid ${copied ? 'rgba(0,171,85,0.32)' : 'var(--liq-border-soft)'}`,
      color: copied ? 'var(--liq-success-fg)' : 'var(--liq-primary-500)',
      fontFamily: 'var(--liq-font-sans)', fontSize: 11.5, fontWeight: 700,
      cursor: 'pointer', transition: 'background 160ms, border-color 160ms, color 160ms',
    }}>
      <Icon name={copied ? 'check' : 'copy'} size={13} stroke={2.4}/>
      {copied ? 'Copied' : 'Copy'}
    </button>
  );
}

const CHANGE_ORIGINAL = { time: '19:00', place: { name: 'Cafe Krone', type: 'Café', address: 'Oranienstrasse 42, Kreuzberg' } };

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

function ChangeRetryLine({ onRetry, children, align = 'flex-start' }) {
  return (
    <button role="alert" onClick={onRetry} style={{ alignSelf: align, minHeight: 44, display: 'inline-flex', alignItems: 'center', gap: 6, padding: '0 2px', background: 'transparent', border: 'none', textAlign: 'left', fontFamily: 'var(--liq-font-sans)', fontSize: 12, fontWeight: 600, lineHeight: 1.35, color: 'var(--liq-danger-fg)', cursor: 'pointer' }}>
      <Icon name="alert-circle" size={14} stroke={2.4} style={{ flex: 'none' }}/>
      <span style={{ textWrap: 'pretty' }}>{children}</span>
    </button>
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
// The Coordinate module — the single surface that replaces 06's five
// dedicated interaction buttons (suggest time / suggest place / on my way /
// running late / can't find you). It sits on the date-confirmation screen
// where "LET LEONIE KNOW" used to be. Two states:
//
//   locked (open=false)     — the ANNOUNCEMENT. It's not live yet; the card
//                             explains what it's for and counts down to the
//                             moment it unlocks (1.5 h before you meet).
//   available (open=true)   — live. A short reason teaser + a primary CTA
//                             that opens the coordination thread.
//
// Deliberately NOT called "chat" anywhere in the copy — it's framed as
// coordinating the meet-up.
// ─────────────────────────────────────────────────────────────
// earlyChange (DECIDED 3 Nov 2026 · default on 4 Nov): Change meet time / Change location are
// available from the match on, before free chat opens. Locked card gains the
// two picker buttons; a change request while locked swaps Open chat for
// Suggest another (no chat yet).
function CoordinateModule({ open = false, name = 'Leonie', opensAt = '17:30', countdown = '3h 05m', onOpen, onAgree, onSuggest, onChangeTime, onChangePlace, unread = null, earlyChange = true, youHere = false, onImHere, onScan, onKeepDate, onAgreeCallOff }) {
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

// "How the date works" — the four-step explainer.
function DateWorksCard({ meetLine = 'Meet at Cafe Krone at 19:00', name = 'Leonie', style }) {
  // Rewritten 2 Nov 2026 (Date 01): only what 07a actually does. No timer.
  const rows = [
    { i: 'map-pin',    t: meetLine,                       s: 'Halfway between you.' }, // 8 Dec 2026: fixed meeting point (rule 3)
    { i: 'navigation', t: "Tap I'm here at the meeting point", s: 'From 18:50 to 19:30.' },
    { i: 'clock',      t: '30 minutes, no pressure',      s: "Stay if you're vibing, leave with a smile." },
    { i: 'check',      t: 'End the date in the app when you’re done', s: 'Tap End date when your date is over.' }, // 8 Dec 2026: not every ending has a review
  ];
  return (
    <Card style={{ padding: 16, ...style }}>
      <h3 style={{ fontFamily: 'var(--liq-font-serif)', fontWeight: 700, fontSize: 18, color: 'var(--liq-fg)', margin: '0 0 14px' }}>How the date works</h3>
      <div style={{ display: 'flex', flexDirection: 'column', gap: 14 }}>
        {rows.map((row, i) => (
          <div key={i} style={{ display: 'flex', gap: 14, alignItems: 'flex-start' }}>
            <div style={{
              width: 32, height: 32, borderRadius: 10, flex: 'none',
              background: 'var(--su-grad-blush)', color: 'var(--liq-orange-500)',
              display: 'flex', alignItems: 'center', justifyContent: 'center',
            }}>
              <Icon name={row.i} size={16} stroke={2.2}/>
            </div>
            <div style={{ flex: 1 }}>
              <div style={{ fontSize: 15, fontWeight: 700, color: 'var(--liq-fg)' }}>{row.t}</div>
              <div style={{ fontSize: 13, color: 'var(--liq-fg-muted)', lineHeight: 1.4, marginTop: 2 }}>{row.s}</div>
            </div>
          </div>
        ))}
      </div>
    </Card>
  );
}

// ─────────────────────────────────────────────────────────────
// 06a date-confirmation screen — the 06 "It's a date" surface, rebuilt for
// the coordination concept. Same hero + time/place cards, but the per-action
// buttons ("Suggest a different meet time", "Change spot", the three
// LET-LEONIE-KNOW signals) are gone: everything routes through the single
// Coordinate module, which is announced while locked and unlocks 1.5 h out.
// ─────────────────────────────────────────────────────────────
function ScreenMatchCoord({ coordOpen = false, coordUnread = null, tall = false, initialReportOpen = false, reportStep = 'menu', reportEnded = false, matchMateTab = 'topics', pastMeet = false, endError = false, initialWrapOpen = false, wrapStep = 'menu', initialCancelStep = null, cancelError = false, checkInFlow = false, initialCheckInPopup = false, change = null, intentShared = true, rideAction = false, earlyChange = true, loadFailed = false, initialProfileOpen = false, hereWindow = null, hereState = null, partnerHere = false, initialHerePopup = null, metConfirmed = false, cancelGone = false }) {
  // 8 Dec 2026: a time sent from the Cancel my date sheet lands here at once (pending, by you).
  const [sentChange, setSentChange] = useChatState(null);
  change = sentChange || change;
  // intentShared: only what matches is shown — different motivations → no intent row (2 Nov 2026).
  // rideAction: Order Ride waits for a ride-app API; hidden until it exists (2 Nov 2026).
  // change: { kind: 'time'|'place', value, was, status: 'pending'|'agreed', by: 'you'|'them' }
  // change may also be an array — one time + one place suggestion can be open at once (rule 3).
  const changes = Array.isArray(change) ? change : change ? [change] : [];
  const timeChange = changes.find(c => c.kind === 'time') || null;
  const placeChange = changes.find(c => c.kind === 'place') || null;
  // Purple card = what's REAL (binding). A suggestion from the match lives only
  // on the orange Coordinate card; the purple card shows just your own waiting
  // suggestion + the binding note (3 Nov 2026).
  const shownTag = (c) => c && (c.status === 'agreed' || c.by !== 'them');
  const pendingChange = changes.find(c => c.status === 'pending' && c.by !== 'them') || null;
  // Big values = BINDING: a pending suggestion is shown small by ChangeTag (3 Nov 2026).
  const showTime = timeChange && timeChange.status === 'agreed' ? timeChange.value : '19:00';
  const showPlace = placeChange && placeChange.status === 'agreed' ? placeChange.value : { name: 'Cafe Krone', address: 'Oranienstrasse 42, Kreuzberg' };
  // Check-in flow (new, 2 Nov 2026): on arrival the user checks in at the
  // meeting location (location captured). Until then the footer shows the
  // Check-in bar; after the pop-up it falls back to the End Date bar.
  // 1 Dec 2026 (proof rework A): "I'm here" replaces Check-in — no guard, no undo, the
  // match is told at once. Window meet − 10 → meet + 30 (hereWindow 'before' · 'open' · 'closed').
  // checkInFlow = not tapped yet. hereState overrides: 'none' · 'you' · 'both'.
  const partnerIsHere = partnerHere || !!(coordUnread && coordUnread.arrival);
  const legacyPopup = ({ confirm: 'locating', done: 'qr' })[initialCheckInPopup] || initialCheckInPopup || null;
  const here = useImHere({ name: 'Leonie', initialMet: metConfirmed, initialState: hereState || (checkInFlow ? 'none' : 'you'), initialPopup: initialHerePopup || legacyPopup, partnerHere: partnerIsHere });
  const checkedIn = here.state !== 'none';
  const win = hereWindow || (pastMeet || !checkInFlow ? 'open' : 'before');
  const meetsIn = coordOpen ? '1h 18m' : '3h 05m';
  // pastMeet (Date 06): now is past meet + 10 (6 Dec 2026) — the no-show end unlocks.
  const nowTime = pastMeet ? '19:14' : win === 'closed' ? '19:34' : win === 'open' ? '18:56' : coordOpen ? '17:42' : '15:55';
  const [reportOpen, setReportOpen] = useChatState(initialReportOpen);
  const [wrapOpen, setWrapOpen] = useChatState(initialWrapOpen);
  // Cancel-this-date flow: null → 'confirm' (penalty guard) → 'done' (confirmed outcome).
  const [cancelStep, setCancelStep] = useChatState(initialCancelStep);
  const dcCtx = window.DCCtx ? React.useContext(window.DCCtx) : null;
  // Load failed (9 Nov 2026): the first load of the date failed — message + Try again
  // in place of the content; TabBar stays, locked. Same pattern as Search 01.
  const [profileOpen, setProfileOpen] = useChatState(initialProfileOpen);
  const [failed, setFailed] = useChatState(loadFailed);
  if (profileOpen) return <ScreenSearchProfile readOnly backLabel="Your date" onBack={() => setProfileOpen(false)}/>;
  if (failed) return (
    <Phone time={nowTime} height={844} scroll={false}>
      <div style={{ height: '100%', display: 'flex', flexDirection: 'column' }}>
        <div style={{ flex: 1, display: 'flex', flexDirection: 'column', alignItems: 'center', justifyContent: 'center', gap: 14, padding: '0 32px', textAlign: 'center' }}>
          <div style={{ width: 56, height: 56, borderRadius: 18, background: 'rgba(129,42,236,0.10)', color: 'var(--liq-primary-500)', display: 'flex', alignItems: 'center', justifyContent: 'center' }}>
            <Icon name="refresh" size={24} stroke={2.1}/>
          </div>
          <p style={{ margin: 0, maxWidth: 290, fontSize: 15, lineHeight: 1.45, fontWeight: 500, color: 'var(--liq-fg-muted)', textWrap: 'pretty' }}>Couldn't load your date. Check your connection and try again.</p>
          <div style={{ marginTop: 4 }}><Button variant="primary" size="md" onClick={() => setFailed(false)}>Try again</Button></div>
        </div>
        <TabBar sticky={false} active={null} disabled={['search', 'likes', 'instant']} disabledHint="Available again once your date is finished."/>
      </div>
    </Phone>
  );
  return (
    <Phone time={nowTime} height={tall ? 'auto' : 844} scroll={!tall}>
      <div style={{
        position: 'absolute', top: 0, left: 0, right: 0, height: 320,
        background: 'var(--su-grad-sunset)', opacity: 0.18, filter: 'blur(40px)',
      }}/>
      <div style={{ padding: '0 16px 24px', display: 'flex', flexDirection: 'column', gap: 8 }}>

        {/* Match hero */}
        <div style={{ position: 'relative', marginTop: 8 }}>
          <PortraitPlaceholder name="Leonie" height={196} radius={24} label={false} objectPosition="center 24%"
            gradient="linear-gradient(155deg, #FCC8A7 0%, #E89B7A 40%, #B86B5C 100%)">
            <div style={{
              position: 'absolute', top: 14, left: 0, right: 0,
              textAlign: 'center', color: '#fff',
            }}>
              <h1 className="su-underlined" style={{
                fontFamily: 'var(--liq-font-serif)', fontWeight: 700, fontStyle: 'italic', fontSize: 30,
                margin: 0, letterSpacing: '-0.02em', textShadow: '0 2px 12px rgba(0,0,0,0.18)',
              }}>It's a date.</h1>
            </div>
          </PortraitPlaceholder>
        </div>

        <div style={{ height: 12 }}/>

        {/* Coordinate — when a message is waiting, it's the most urgent, most
            actionable thing on the screen, so it's hoisted directly under the
            hero, ahead of the static time/place reference card. */}
        {(coordOpen || (earlyChange && coordUnread && coordUnread.request)) && coordUnread && (
          <CoordinateModule open={coordOpen} unread={coordUnread} name="Leonie" countdown={meetsIn} opensAt="17:30" earlyChange={earlyChange} youHere={checkedIn} onImHere={here.tap} onScan={here.scan}/>
        )}

        {/* Time + place — read-only now; changing them happens in Coordinate */}
        <Card style={{ padding: '13px 14px', background: '#E8DCF5' }}>
          {/* Card header — who + when, with a heart mark */}
          <div style={{ display: 'flex', alignItems: 'center', gap: 9, marginBottom: 13 }}>
            <div style={{
              width: 26, height: 26, borderRadius: 9, flex: 'none',
              background: 'var(--liq-primary-500)', color: '#fff',
              display: 'flex', alignItems: 'center', justifyContent: 'center',
            }}>
              <Icon name="heart-filled" size={14} stroke={2}/>
            </div>
            <div style={{ fontFamily: 'var(--liq-font-serif)', fontWeight: 700, fontSize: 20, color: 'var(--liq-fg)', lineHeight: 1.15 }}>
              You and Leonie are meeting <em style={{ color: 'var(--liq-primary-500)' }}>today</em>
            </div>
          </div>
          <div style={{ display: 'flex', alignItems: 'flex-start', gap: 12 }}>
            <div style={{
              width: 40, height: 40, borderRadius: 13, flex: 'none',
              background: '#fff', color: 'var(--liq-primary-500)',
              display: 'flex', alignItems: 'center', justifyContent: 'center',
            }}>
              <Icon name="clock" size={19} stroke={2.2}/>
            </div>
            <div style={{ flex: 1, display: 'flex', alignItems: 'baseline', gap: 8, flexWrap: 'wrap' }}>
              <div style={{ fontSize: 14, fontWeight: 700, color: 'var(--liq-primary-500)', letterSpacing: 0.02 }}>Meeting time:</div>
              <div style={{ fontFamily: 'var(--liq-font-serif)', fontWeight: 700, fontSize: 20, color: 'var(--liq-fg)' }}>{showTime}</div>
              {shownTag(timeChange) && <ChangeTag change={timeChange} name="Leonie"/>}
            </div>
          </div>
          <div style={{ height: 1, background: 'rgba(29,17,41,0.10)', margin: '10px 0' }}/>
          <div style={{ display: 'flex', alignItems: 'flex-start', gap: 12 }}>
            <div style={{
              width: 40, height: 40, borderRadius: 13, flex: 'none',
              background: '#fff', color: 'var(--liq-primary-500)',
              display: 'flex', alignItems: 'center', justifyContent: 'center',
            }}>
              <Icon name="map-pin" size={19} stroke={2.2}/>
            </div>
            <div style={{ flex: 1 }}>
              <div style={{ display: 'flex', alignItems: 'baseline', gap: 8, flexWrap: 'wrap' }}>
                <div style={{ fontSize: 14, fontWeight: 700, color: 'var(--liq-primary-500)', letterSpacing: 0.02 }}>Your meeting point:</div>
                <div style={{ fontFamily: 'var(--liq-font-serif)', fontWeight: 700, fontSize: 20, color: 'var(--liq-fg)' }}>{showPlace.name}</div>
              </div>
              <div style={{ display: 'flex', alignItems: 'center', gap: 8, marginTop: 3 }}>
                <div style={{ fontSize: 12.5, color: 'var(--liq-fg-muted)', lineHeight: 1.35 }}>{showPlace.address}</div>
                <CopyAddress address={`${showPlace.name}, ${showPlace.address}`}/>
              </div>
              {shownTag(placeChange) && <ChangeTag change={placeChange} name="Leonie"/>}
            </div>
          </div>
          {pendingChange && (
            <div style={{ marginTop: 12 }}><BindingNote name="Leonie" compact
              time={timeChange && timeChange.status === 'agreed' ? timeChange.value : undefined}
              place={placeChange && placeChange.status === 'agreed' ? placeChange.value.name : undefined}/></div>
          )}
        </Card>

        {/* Coordinate — the single surface replacing 06's per-action buttons.
            Rendered here in its normal slot except when an unread message has
            hoisted it above the time/place card (see above). */}
        {!((coordOpen || (earlyChange && coordUnread && coordUnread.request)) && coordUnread) && (
          <CoordinateModule open={coordOpen} unread={coordUnread} name="Leonie" countdown={meetsIn} opensAt="17:30" earlyChange={earlyChange} youHere={checkedIn} onImHere={here.tap} onScan={here.scan}/>
        )}

        {/* Report a problem — always-present safety entry point, carried over
            from the live-date screen so it's reachable the whole time the date
            is active. Calm by default; the urgent routes live inside the sheet. */}
        <button onClick={() => setReportOpen(true)} style={{
          display: 'flex', alignItems: 'center', gap: 13, width: '100%', textAlign: 'left',
          padding: '13px 15px', borderRadius: 16,
          background: 'rgba(251,50,59,0.06)', border: '1px solid rgba(251,50,59,0.20)', cursor: 'pointer',
        }}>
          <div style={{
            width: 40, height: 40, borderRadius: 12, flex: 'none', background: '#fff',
            color: 'var(--liq-danger)', display: 'flex', alignItems: 'center', justifyContent: 'center',
          }}>
            <Icon name="shield" size={19} stroke={2.1}/>
          </div>
          <div style={{ flex: 1, minWidth: 0, fontSize: 13.5, lineHeight: 1.4, color: 'var(--liq-fg-muted)' }}>
            <strong style={{ color: 'var(--liq-fg)', fontWeight: 700 }}>Report a problem</strong> If you feel unsafe or uncomfortable, let us know.
          </div>
          <Icon name="chevron-right" size={18} stroke={2.2} style={{ color: 'var(--liq-fg-subtle)', flex: 'none' }}/>
        </button>

        {/* Intent + score + shared vibes */}
        <Card style={{ padding: '11px 13px', display: 'flex', flexDirection: 'column', gap: 8, background: '#FFFFFF' }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
            <Icon name={intentShared ? 'heart-filled' : 'shield-check'} size={20} style={{ color: intentShared ? 'var(--liq-orange-500)' : 'var(--liq-primary-500)' }}/>
            <div style={{ flex: 1 }}>
              <div style={{ fontSize: 11, fontWeight: 700, color: 'var(--liq-fg-subtle)', textTransform: 'uppercase', letterSpacing: 0.08 }}>{intentShared ? 'Mutual intent' : "Leonie's Show-up"}</div>
              {intentShared && <div style={{ fontSize: 15, fontWeight: 600, color: 'var(--liq-fg)' }}>Long-term partner</div>}
            </div>
            {/* Show-up count replaces the % (Search decision 20 Oct 2026; moved here with Date 01, 2 Nov 2026) */}
            <ShowUpCount count={4} of={5} size="sm"/>
          </div>
          {tall && (
            <>
              <div style={{ height: 1, background: 'var(--liq-border-soft)' }}/>
              <div>
                <div style={{ fontSize: 11, fontWeight: 700, color: 'var(--liq-fg-subtle)', textTransform: 'uppercase', letterSpacing: 0.08, marginBottom: 5 }}>You both want</div>
                <div style={{ display: 'flex', gap: 6, flexWrap: 'wrap' }}>
                  {[
                    { l: 'Coffee & a chat',       i: 'coffee' },
                    { l: 'Park or nature walk',   i: 'navigation' },
                    { l: 'Fun & playful',         i: 'flame' },
                    { l: 'Deep conversation',     i: 'reading' },
                  ].map((v, i) => (
                    <Chip key={i} tone="orange" selected size="sm" leading={<Icon name={v.i} size={11} stroke={2.4}/>}>{v.l}</Chip>
                  ))}
                </div>
              </div>
            </>
          )}
        </Card>

        {/* Quick actions */}
        <div style={{ display: 'grid', gridTemplateColumns: `repeat(${rideAction ? 4 : 3}, 1fr)`, gap: 8 }}>
          {[
            { icon: 'navigation', label: 'Directions' },
            rideAction && { icon: 'car', label: 'Order Ride' },
            { icon: 'share',      label: 'Share Date' },
            { icon: 'calendar',   label: 'Calendar' },
          ].filter(Boolean).map((a, i) => (
            <button key={i} style={{
              padding: '14px 0', borderRadius: 16, background: '#fff',
              border: '1px solid var(--liq-border-soft)',
              display: 'flex', flexDirection: 'column', alignItems: 'center', gap: 6,
              fontSize: 12, fontWeight: 600, color: 'var(--liq-fg)',
            }}>
              <Icon name={a.icon} size={18} stroke={2} style={{ color: 'var(--liq-primary-500)' }}/>{a.label}
            </button>
          ))}
        </div>

        {tall && (
          <>
            <div style={{ height: 2 }}/>

            {/* ── About Leonie · mini profile recap ── */}
            <Card style={{ padding: 0, overflow: 'hidden' }}>
              <div style={{ display: 'flex', gap: 14, padding: 14, alignItems: 'center' }}>
                <PortraitPlaceholder name="Leonie" height={92} radius={16} label={false}
                  style={{ width: 92, flex: 'none' }}/>
                <div style={{ flex: 1, display: 'flex', flexDirection: 'column', gap: 6 }}>
                  <div style={{ display: 'flex', alignItems: 'baseline', gap: 8 }}>
                    <span style={{ fontFamily: 'var(--liq-font-serif)', fontWeight: 700, fontSize: 20, color: 'var(--liq-fg)' }}>Leonie, 28</span>
                  </div>
                  <div style={{ fontSize: 12, color: 'var(--liq-fg-subtle)', fontWeight: 500 }}>
                    Product Designer · Neukölln · 1 km away
                  </div>
                  <div><ShowUpCount count={4} of={5} size="xs"/></div>
                </div>
              </div>
              <button onClick={() => setProfileOpen(true)} style={{
                width: '100%', padding: '12px 16px', background: 'var(--liq-bg-raised)',
                borderTop: '1px solid var(--liq-border-soft)',
                display: 'flex', alignItems: 'center', justifyContent: 'center', gap: 6,
                fontSize: 13, fontWeight: 600, color: 'var(--liq-primary-500)',
              }}>
                See Leonie's full profile
                <Icon name="chevron-right" size={14} stroke={2.4}/>
              </button>
            </Card>

            {/* ── What you have in common ── */}
            <Card style={{ padding: 16 }}>
              <div style={{ fontSize: 13, fontWeight: 700, color: 'var(--liq-fg-subtle)', textTransform: 'uppercase', letterSpacing: 0.08, marginBottom: 10 }}>What you have in common</div>
              <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
                {[
                  { l: 'Long-term partner', i: 'heart' },
                  { l: 'Reading',            i: 'reading' },
                  { l: 'Brunch',             i: 'brunch' },
                  { l: 'Hiking',             i: 'hiking' },
                  { l: 'Live music',         i: 'festivals' },
                ].map((x, i) => (
                  <Chip key={i} tone="lavender" selected leading={<Icon name={x.i} size={13} stroke={2.2}/>}>{x.l}</Chip>
                ))}
              </div>
            </Card>

            {/* ── How the date works / Match Mate (Date 10: Ice breakers only) ── */}
            <DateWorksCard/>
            <MatchMateCard/>
            {/* After the date — removed from 07a for now; designed with the review (flow 10). 2 Nov 2026. */}
          </>
        )}

        <div style={{ height: 24 }}/>
        {/* Red link = Cancel my date (renamed 8 Dec 2026): from the match until your own I'm here (K2, 1 Dec 2026).
            8 Dec 2026 (user): gone for good once YOU suggested another time (agreed or not) or sent
            "I can't make it today" in the chat — from then on: Change meet time and the chat (Call it off together). */}
        {!checkedIn && (cancelGone || (change && change.by === 'you')) && (
          <p style={{ margin: '0 auto', padding: '10px 28px 0', maxWidth: 320, textAlign: 'center', fontSize: 12.5, lineHeight: 1.5, color: 'var(--liq-fg-subtle)', textWrap: 'pretty' }}>
            {cancelGone === 'calloff'
              ? <>You told Leonie you can't make it today. To end the date, call it off together in the chat.</>
              : <>You suggested another time. If you can't make it after all, {coordOpen ? 'call it off together in the chat.' : 'call it off together in the chat once it opens at 17:30.'}</>}
          </p>
        )}
        {!checkedIn && !(cancelGone || (change && change.by === 'you')) && (
          <button onClick={() => setCancelStep('confirm')} style={{ padding: '10px 0', textAlign: 'center', color: 'var(--liq-danger)', fontSize: 13, fontWeight: 600, cursor: 'pointer' }}>Cancel my date</button>
        )}
        <div style={{ height: 80 }}/>
      </div>

      {/* Pinned footer: user-driven date-status bar sits directly above the
          tab bar (Search, Likes and Instant stay locked until the review —
          epic rule 5). Wrapped in ONE sticky container so the two
          dock together without fighting each other's sticky. */}
      <div style={{ position: 'sticky', bottom: 0, left: 0, right: 0, zIndex: 5 }}>
        {checkedIn
          ? <DateStatusBar name="Leonie" onWrap={() => setWrapOpen(true)} onShowCode={here.state === 'you' && !here.met ? here.partnerArrived : null}/>
          : <ImHereBar name="Leonie" when={win} onTap={here.tap} onScan={here.scan}/>}
        {/* Active match/date: every tab but Settings is blocked (decided 2 Nov 2026). */}
        <TabBar sticky={false} active={null}
          disabled={['search', 'likes', 'instant']}
          disabledHint="Available again once your date is finished."/>
      </div>

      {here.sheets}
      {reportOpen && <ReportProblemSheet name="Leonie" checkedIn={checkedIn} metConfirmed={metConfirmed || here.met} onImHere={win === 'open' ? here.tap : null} aiCall={reportStep === 'unsafe'} initialStep={reportStep} initialEnded={reportEnded} pastMeet={pastMeet} meetTime={showTime} chatOpen={coordOpen} endError={endError} onClose={() => setReportOpen(false)}/>}
      {wrapOpen && (
        <DateWrapSheet name="Leonie" initialStep={wrapStep} metConfirmed={metConfirmed || here.met} pastMeet={pastMeet} meetTime={showTime} chatOpen={coordOpen} endError={endError}
          onMet={() => { setWrapOpen(false); dcCtx && dcCtx.setFocus('rating/rating-met'); }} /* 4 Dec 2026: Yes, we met → met review */
          onNoShow={() => setWrapOpen(false)}
          onClose={() => setWrapOpen(false)}/>
      )}
      {cancelStep === 'confirm' && (
        <CancelDateConfirmSheet name="Leonie" chatOpen={coordOpen} changeClosed={pastMeet || win !== 'before'} error={cancelError}
          onKeep={() => setCancelStep(null)} onTimeSent={(v) => { setSentChange({ kind: 'time', value: v, was: IMHERE_WINDOW.meet, status: 'pending', by: 'you' }); setCancelStep(null); }} onConfirm={() => { setCancelStep(null); dcCtx && dcCtx.setFocus('match-chat/cancel-alone-result'); }}/>
      )}
      {/* CancelDoneSheet RETIRED 16 Nov 2026 (Date 07): a confirmed cancel goes straight to
          flow 10 "YOU didn't show up" (penalty), then search. No done sheet. */}
    </Phone>
  );
}

Object.assign(window, { CHAT_REASONS_ALL, CHAT_REASONS, reasonFor, REASON_TONES, ReasonBadge, CopyAddress, BindingNote, ChangeRetryLine, ChangeTag, CoordinateModule, DateWorksCard, ScreenMatchCoord });
