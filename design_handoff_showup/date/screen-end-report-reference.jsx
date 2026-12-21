// ═════════════════════════════════════════════════════════════
// Date 06 — End date and report a problem · REFERENCE IMPLEMENTATION · rebuild for the proof rework (9 Dec 2026)
// Extracted from ui_kits/show-up/ (screens-date-chat.jsx, screens-date.jsx), state of 9 Dec 2026.
// The kit is the source of truth; re-extract, never edit here.
// Rules: design_handoff_showup/showup-proof-rules.md §6 · story: date/tickets/06-end-report-v2.md
//
// FRAMES ON THE SPEC SHEET (ScreenMatchCoord props — the screen is in screen-date-reference.jsx)
//   A  End date disabled before the meet time   coordOpen hereState="you" hereWindow="open"         (18:56)
//   B  Did you meet {name}?                      coordOpen clock="19:04" initialWrapOpen
//   C  Yes → Thanks for showing up               coordOpen clock="19:04" initialWrapOpen wrapStep="met"
//   D  Met for a fact → straight to C            coordOpen clock="19:04" hereState="both" metConfirmed initialWrapOpen
//   E  No, before meet + 10                      coordOpen clock="19:04" initialWrapOpen wrapStep="waiting"
//   F  No, from meet + 10                        coordOpen pastMeet initialWrapOpen wrapStep="waiting"   (19:14)
//   G  Thanks for waiting                        coordOpen pastMeet initialWrapOpen wrapStep="noshow"
//   H  End failed                                coordOpen pastMeet initialWrapOpen wrapStep="noshow" endError
//   I  Report a problem                          coordOpen initialReportOpen
//   J  Report, met for a fact                    coordOpen hereState="both" metConfirmed hereWindow="open" initialReportOpen
//   K  Tap I'm here first (Date 03's sheet)      coordOpen checkInFlow initialReportOpen reportStep="waiting"
//   L  I don't feel comfortable                  coordOpen initialReportOpen reportStep="uncomfortable"
//
// WHAT MATTERS FOR DATE 06
//   DateStatusBar      — Date 03 draws it; Date 06 wires End date. endFrom = the meet time while now < meet:
//                        the button is disabled and reads "From {meet}" (9 Dec 2026). This copy SUPERSEDES the one in
//                        screen-imhere-reference.jsx — load this file after it.
//   DateWrapSheet      — Did you meet? (Yes / No) · metConfirmed → opens straight on Thanks for showing up.
//   ReportProblemSheet — two options; metConfirmed → only I don't feel comfortable. No own I'm here →
//                        ImHereFirstSheet (Date 03). The 'unsafe' and 'other' branches are PARKED — do not build.
//   NoShowGuide · NoShowConfirm · UncomfortableStep · EndErrorBox · WrapConfirm — ONE copy each, used by both sheets.
//   In the kit, Yes / Head out now jump to a review artboard (dcR.setFocus) — that is canvas navigation only.
//   In the app the end is a server request; the review routes are flow 10's (see the ticket).
//
// NOT IN THIS FILE — load first:
//   screen-imhere-reference.jsx (Date 03): useImHere, ImHereFirstSheet, ImHereBar
//   screen-date-reference.jsx (Date 01): ScreenMatchCoord, CoordinateModule
//   ModalShell → Search (screens-search.jsx, already built)
// Shell: Phone, Icon, Button, TabBar → components/shared.jsx
// Order of authority: this file wins on numbers · the ticket wins on behaviour, scope and copy · the PNG wins on nothing.
// ═════════════════════════════════════════════════════════════

// Hooks under their own name so this file loads next to the other reference files.
const useState06 = React.useState;

// ── DateStatusBar · from screens-date-chat.jsx ──
// ─────────────────────────────────────────────────────────────
// Date-status footer — the user-driven "the date is done" control.
//
// Because the meet time can be renegotiated inside the chat ("Change meet
// time"), the app can no longer trust ANY timestamp to know when the two
// actually meet. So the trigger is the USER, not the clock: this slim bar is
// docked above the tab bar the whole time the date is live — framed as a
// STATUS the user sets, not a time-gated action, so it's never "wrong" and
// can't misfire early. It's the physical counterpart to the locked tab bar
// ("browsing resumes once your date is finished").
// ─────────────────────────────────────────────────────────────
// 'Date complete · Browsing's unlocked · Rate' variant DELETED 10 Nov 2026 (Date 06):
// Search stays blocked until the review (epic rule 5), so the bar never unlocks anything.
// 4 Dec 2026: after your own I'm here, while {name} isn't confirmed, the bar names the moment
// ("{name} is here") instead of the old "My code" link — it opens your code for her to scan,
// with "Confirm {name} is here instead" below (a dead phone). No pronouns, 8 Dec 2026. Two buttons
// don't fit one row at 390, so this state stacks: text on top, buttons below.
// endFrom (9 Dec 2026, Date 06): before the meet time End date is disabled and reads "From {meet}".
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

// ── DateWrapSheet · from screens-date-chat.jsx ──
// "How did it go?" — opened from the End Date bar AND the Check-in bar's End
// date link. "We met" needs no check-in (both confirming in the review counts);
// "My date isn't showing up" runs the one check-in gate first (10 Nov 2026).
// 1 Dec 2026 (proof rework D): reachable only after your own I'm here (K3: being
// confirmed counts). "Did you meet {name}?" Yes → review · No → guide → Thanks for waiting.
// 4 Dec 2026: metConfirmed (code scan, or one confirmed the other with '{name} is here') — they
// met for a fact, so no 'Did you meet?' question: straight to End date and review, no back step.
function DateWrapSheet({ name = 'Leonie', onMet, onNoShow, onClose, onMessage, initialStep = 'menu', pastMeet = true, meetTime = '19:00', chatOpen = true, endError = false, metConfirmed = false }) {
  const [step, setStep] = useState06(metConfirmed ? 'met' : initialStep);

  if (step === 'met') {
    return (
      <ModalShell onCancel={onClose}>
        <WrapConfirm
          icon="sparkles" iconTint="rgba(0,171,85,0.14)" iconColor="var(--liq-success-fg)"
          title="Thanks for showing up"
          body={<>You are wonderful for showing up to {name}.<br/>We hope you had a great time together.</>}
          steps={WRAP_SHOWED_UP_STEPS}
          cta="End date and review" onCta={onMet} onBack={metConfirmed ? onClose : () => setStep('menu')} error={endError}/>
      </ModalShell>
    );
  }

  if (step === 'waiting') {
    return <NoShowGuide name={name} onBack={() => setStep('menu')} onMessage={onMessage || onClose} onEnd={() => setStep('noshow')} pastMeet={pastMeet} meetTime={meetTime} chatOpen={chatOpen}/>;
  }

  if (step === 'noshow') {
    return <NoShowConfirm name={name} onCta={onNoShow} onBack={() => setStep('waiting')} error={endError}/>;
  }

  return (
    <ModalShell onCancel={onClose}>
      <div style={{ padding: '14px 20px 22px' }}>
        <h3 className="su-underlined" style={{
          fontFamily: 'var(--liq-font-serif)', fontWeight: 700, fontSize: 26,
          letterSpacing: '-0.01em', margin: '4px 0 18px', color: 'var(--liq-fg)', lineHeight: 1.1,
        }}>Did you meet {name}?</h3>

        <div style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
          {/* Happy path — the date went well; hands into a confirmation step. */}
          <button onClick={() => setStep('met')} style={{
            display: 'flex', alignItems: 'center', gap: 14, width: '100%', textAlign: 'left',
            padding: 14, borderRadius: 18, cursor: 'pointer',
            background: '#fff', border: '1.5px solid var(--liq-primary-500)',
          }}>
            <div style={{
              width: 46, height: 46, borderRadius: 13, flex: 'none',
              display: 'flex', alignItems: 'center', justifyContent: 'center',
              background: 'rgba(0,171,85,0.12)', color: 'var(--liq-success-fg)',
            }}>
              <Icon name="sparkles" size={22} stroke={2.4}/>
            </div>
            <div style={{ flex: 1, minWidth: 0 }}>
              <div style={{ fontWeight: 700, fontSize: 15.5, lineHeight: 1.25, color: 'var(--liq-fg)' }}>Yes, we met</div>
              <div style={{ fontSize: 12.5, color: 'var(--liq-fg-muted)', marginTop: 3, lineHeight: 1.4 }}>End the date, then a short review.</div>
            </div>
            <Icon name="chevron-right" size={18} stroke={2.2} style={{ color: 'var(--liq-fg-subtle)', flex: 'none' }}/>
          </button>

          {/* My date isn't showing up — opens the guidance beat first (give
              it 10 min, message them), then the no-penalty exit. */}
          <button onClick={() => setStep('waiting')} style={{
            display: 'flex', alignItems: 'center', gap: 14, width: '100%', textAlign: 'left',
            padding: 14, borderRadius: 18, cursor: 'pointer',
            background: '#fff', border: '1px solid var(--liq-border-soft)',
          }}>
            <div style={{
              width: 46, height: 46, borderRadius: 13, flex: 'none',
              display: 'flex', alignItems: 'center', justifyContent: 'center',
              background: 'rgba(254,104,57,0.12)', color: 'var(--liq-orange-500)',
            }}>
              <Icon name="hourglass" size={22} stroke={2.1}/>
            </div>
            <div style={{ flex: 1, minWidth: 0 }}>
              <div style={{ fontWeight: 700, fontSize: 15.5, lineHeight: 1.25, color: 'var(--liq-fg)' }}>No, we didn't meet</div>
              <div style={{ fontSize: 12.5, color: 'var(--liq-fg-muted)', marginTop: 3, lineHeight: 1.4 }}>{name} isn't here, or you couldn't find each other.</div>
            </div>
            <Icon name="chevron-right" size={18} stroke={2.2} style={{ color: 'var(--liq-fg-subtle)', flex: 'none' }}/>
          </button>
        </div>

        <button onClick={onClose} style={{
          marginTop: 14, width: '100%', height: 52, borderRadius: 16,
          background: '#fff', border: '1px solid var(--liq-border-soft)',
          fontFamily: 'var(--liq-font-sans)', fontWeight: 700, fontSize: 15, color: 'var(--liq-fg-muted)', cursor: 'pointer',
        }}>Cancel</button>
      </div>
    </ModalShell>
  );
}

// ── WrapConfirm · from screens-date-chat.jsx ──
// Shared confirmation beat for a wrap-up outcome: hero icon + title + body,
// a "What happens next" card, one primary CTA and a back link. Every outcome
// funnels through the same anatomy so the three endings feel like one system.
// `attestNote`: plain note pointing at the real exit (Cancel date) for dates
// that never happened. The tick-box gate was removed 4 Nov 2026.
function WrapConfirm({ icon, iconTint, iconColor, title, body, steps, cta, onCta, onBack, attest, attestNote, secondary = 'Cancel', error = false }) {
  const gated = false; // attest checkbox removed 4 Nov 2026 — claiming the date happened is enough
  return (
    <div style={{ padding: '14px 20px 24px' }}>
      <div style={{ textAlign: 'center' }}>
        <div style={{
          width: 72, height: 72, borderRadius: 9999, margin: '4px auto 0',
          background: iconTint, color: iconColor,
          display: 'flex', alignItems: 'center', justifyContent: 'center',
        }}>
          <Icon name={icon} size={30} stroke={2.2}/>
        </div>
        <h3 className="su-underlined" style={{
          fontFamily: 'var(--liq-font-serif)', fontWeight: 700, fontSize: 26,
          letterSpacing: '-0.01em', margin: '14px 0 8px', color: 'var(--liq-fg)', lineHeight: 1.1,
        }}>{title}</h3>
        <p style={{ fontSize: 14, color: 'var(--liq-fg-muted)', margin: '0 auto 18px', lineHeight: 1.5, maxWidth: 300, textWrap: 'pretty' }}>{body}</p>
      </div>

      <div style={{ padding: '14px 15px', borderRadius: 16, background: 'var(--liq-bg-raised)', border: '1px solid var(--liq-border-soft)', marginBottom: 18 }}>
        <div style={{ fontSize: 11.5, fontWeight: 800, letterSpacing: 0.08, textTransform: 'uppercase', color: 'var(--liq-fg-subtle)', marginBottom: 10 }}>What happens next</div>
        {steps.map((x, i) => (
          <div key={i} style={{ display: 'flex', gap: 11, alignItems: 'flex-start', marginTop: i ? 11 : 0 }}>
            <Icon name={x.icon} size={17} stroke={2.1} style={{ color: 'var(--liq-primary-500)', flex: 'none', marginTop: 1 }}/>
            <div style={{ fontSize: 13.5, color: 'var(--liq-fg)', lineHeight: 1.4 }}>{x.t}</div>
          </div>
        ))}
      </div>

      {attestNote && (
        <div style={{ display: 'flex', gap: 9, alignItems: 'flex-start', borderRadius: 16, background: 'rgba(254,104,57,0.07)', border: '1px solid rgba(254,104,57,0.28)', padding: 13, marginBottom: 14 }}>
          <Icon name="shield-alert" size={15} stroke={2.2} style={{ color: 'var(--liq-orange-500)', flex: 'none', marginTop: 1 }}/>
          <div style={{ fontSize: 12, color: 'var(--liq-fg-muted)', lineHeight: 1.45, textWrap: 'pretty' }}>{attestNote}</div>
        </div>
      )}

      {error && <EndErrorBox/>}
      <button onClick={gated ? undefined : onCta} disabled={gated} style={{
        width: '100%', height: 56, borderRadius: 18, border: 'none',
        cursor: gated ? 'not-allowed' : 'pointer', opacity: gated ? 0.42 : 1,
        background: 'var(--su-grad-sunset)', color: '#fff', fontFamily: 'var(--liq-font-sans)',
        fontWeight: 700, fontSize: 16.5, boxShadow: gated ? 'none' : 'var(--liq-shadow-cta)',
      }}>{cta}</button>
      <button onClick={onBack} style={{
        marginTop: 10, width: '100%', height: 50, borderRadius: 16,
        background: '#fff', border: '1px solid var(--liq-border-soft)',
        fontFamily: 'var(--liq-font-sans)', fontWeight: 700, fontSize: 14.5, color: 'var(--liq-fg-muted)', cursor: 'pointer',
      }}>{secondary}</button>
    </div>
  );
}

// ── WrapBack · from screens-date-chat.jsx ──
// ─────────────────────────────────────────────────────────────
// "How did it go?" wrap-up sheet — opened from the date-status footer. The
// single honest surface for EVERY way a date ends, because each one feeds the
// Commitment / Show-up score differently:
//   • great time      → they met → rate the date (the happy path)
//   • waited, no-show  → they never met → no-penalty exit, we follow up
// A quiet "not yet" backs out of taps made too early.
// ─────────────────────────────────────────────────────────────
// Small back-link used at the top of each wrap-up confirmation view.
function WrapBack({ onBack }) {
  return (
    <button onClick={onBack} style={{
      display: 'inline-flex', alignItems: 'center', gap: 5, padding: '4px 2px', marginBottom: 8,
      background: 'none', border: 'none', cursor: 'pointer',
      fontFamily: 'var(--liq-font-sans)', fontSize: 13.5, fontWeight: 700, color: 'var(--liq-fg-subtle)',
    }}>
      <Icon name="chevron-left" size={16} stroke={2.4}/> Back
    </button>
  );
}

// ── EndErrorBox · from screens-date-chat.jsx ──
// ─────────────────────────────────────────────────────────────
// Date 06 shared pieces (10 Nov 2026). ONE copy each, used by DateWrapSheet
// AND ReportProblemSheet — "My date isn't showing up" is one flow, two entries.
// ─────────────────────────────────────────────────────────────
// End failed: the date is not ended until the server confirms. Same box as
// Date 02's End the date sheet and Date 03's locError. The CTA retries.
function EndErrorBox({ text = "Couldn't end the date. Check your connection and try again." }) {
  return (
    <div role="alert" style={{ display: 'flex', alignItems: 'flex-start', gap: 9, margin: '0 0 14px', padding: '11px 13px', borderRadius: 14, background: 'rgba(251,50,59,0.08)', border: '1px solid rgba(251,50,59,0.20)', textAlign: 'left' }}>
      <Icon name="alert-circle" size={17} stroke={2.2} style={{ color: 'var(--liq-danger-fg)', flex: 'none', marginTop: 1 }}/>
      <span style={{ fontSize: 13.5, fontWeight: 600, lineHeight: 1.4, color: 'var(--liq-fg)', textWrap: 'pretty' }}>{text}</span>
    </div>
  );
}

// ── NoShowGuide · from screens-date-chat.jsx ──
// "Not here yet?" — the wait guidance. Reached only once checked in (one gate).
// The end button unlocks 10 min after the BINDING meet time (6 Dec 2026, user;
// pastMeet = now is past meet + 10); before that it is
// disabled and says when. Message {name} is hidden while the chat is locked.
function NoShowGuide({ name = 'Leonie', onBack, onMessage, onEnd, pastMeet = true, meetTime = '19:00', chatOpen = true }) {
  // 6 Dec 2026: "didn't show up" can end only from meet + 10, so the button text is true.
  const endFrom = (() => { const [h, m] = String(meetTime).split(':').map(Number); const t = h * 60 + m + 10; return `${String(Math.floor(t / 60) % 24).padStart(2, '0')}:${String(t % 60).padStart(2, '0')}`; })();
  // D5 (29 Nov 2026): one short guide line.
  const guide = [
    { n: 1, t: <>Give it <strong style={{ color: 'var(--liq-fg)' }}>10 minutes</strong> and <b>message {name}</b> — a quick “on my way?” clears up most late arrivals.</> },
  ];
  return (
    <ModalShell onCancel={onBack}>
      <div style={{ padding: '14px 20px 24px' }}>
        <WrapBack onBack={onBack}/>
        <div style={{ textAlign: 'center' }}>
          <div style={{ width: 72, height: 72, borderRadius: 9999, margin: '4px auto 0', background: 'rgba(254,104,57,0.12)', color: 'var(--liq-orange-500)', display: 'flex', alignItems: 'center', justifyContent: 'center' }}>
            <Icon name="hourglass" size={30} stroke={2.2}/>
          </div>
          <h3 className="su-underlined" style={{ fontFamily: 'var(--liq-font-serif)', fontWeight: 700, fontSize: 26, letterSpacing: '-0.01em', margin: '14px 0 8px', color: 'var(--liq-fg)', lineHeight: 1.1 }}>Not here yet?</h3>
        </div>
        <div style={{ display: 'flex', flexDirection: 'column', gap: 10, marginBottom: 18 }}>
          {guide.map((g) => (
            <div key={g.n} style={{ display: 'flex', gap: 12, alignItems: 'center', padding: '13px 14px', borderRadius: 14, background: 'var(--liq-bg-raised)', border: '1px solid var(--liq-border-soft)' }}>
              <div style={{ width: 30, height: 30, borderRadius: 9999, flex: 'none', display: 'flex', alignItems: 'center', justifyContent: 'center', background: '#fff', border: '1px solid var(--liq-border-soft)', fontFamily: 'var(--liq-font-serif)', fontWeight: 700, fontSize: 15, color: 'var(--liq-orange-500)' }}>{g.n}</div>
              <div style={{ fontSize: 13.5, color: 'var(--liq-fg)', lineHeight: 1.45 }}>{g.t}</div>
            </div>
          ))}
        </div>
        {chatOpen && (
          <button onClick={onMessage} style={{ width: '100%', height: 56, borderRadius: 18, border: 'none', cursor: 'pointer', background: 'var(--su-grad-sunset)', color: '#fff', fontFamily: 'var(--liq-font-sans)', fontWeight: 700, fontSize: 16.5, boxShadow: 'var(--liq-shadow-cta)', display: 'inline-flex', alignItems: 'center', justifyContent: 'center', gap: 9 }}>
            <Icon name="message-circle" size={20} stroke={2.2}/> Message {name}
          </button>
        )}
        <button onClick={pastMeet ? onEnd : undefined} disabled={!pastMeet} aria-disabled={!pastMeet} style={{
          marginTop: chatOpen ? 10 : 0, width: '100%', height: 50, borderRadius: 16,
          background: pastMeet ? '#fff' : 'var(--liq-bg-raised)', border: '1px solid var(--liq-border-soft)',
          fontFamily: 'var(--liq-font-sans)', fontWeight: 700, fontSize: 14.5,
          color: pastMeet ? 'var(--liq-fg-muted)' : 'var(--liq-fg-subtle)', cursor: pastMeet ? 'pointer' : 'default',
          display: 'inline-flex', alignItems: 'center', justifyContent: 'center', gap: 7,
        }}>
          {pastMeet ? <>It’s been 10+ minutes — end date</> : <><Icon name="clock" size={16} stroke={2.2}/> You can end the date from {endFrom}</>}
        </button>
      </div>
    </ModalShell>
  );
}

// ── NoShowConfirm · from screens-date-chat.jsx ──
// "Thanks for waiting" — the no-show end. No verdict about the match (flow 10
// decides); only the ender's own rate is promised. Back returns to the guide.
function NoShowConfirm({ name = 'Leonie', onCta, onBack, error = false }) {
  return (
    <ModalShell onCancel={onBack}>
      <WrapConfirm
        icon="hourglass" iconTint="rgba(254,104,57,0.12)" iconColor="var(--liq-orange-500)"
        title="Thanks for waiting"
        body={<>You gave {name} time. <strong style={{ color: 'var(--liq-fg)' }}>This date counts as confirmed for you.</strong></>}
        steps={[
          { icon: 'shield-check', t: 'Your I’m here stays — nothing changes that.' },
          { icon: 'search', t: 'Search is open again — no review needed.' },
        ]}
        cta="End date" onCta={onCta} onBack={onBack} secondary="Back" error={error}/>
    </ModalShell>
  );
}

// ── UncomfortableStep · from screens-date-chat.jsx ──
// "I don't feel comfortable" — reached only once checked in (one gate).
// Head out now ENDS the date: A → flow 10, B → Date 08 "Your date ended it".
// Stay for now stores an internal flag (evidence for flow 10) and closes.
function UncomfortableStep({ name = 'Leonie', onBack, onHeadOut, onStay, error = false }) {
  return (
    <ModalShell onCancel={onBack}>
      <div style={{ padding: '14px 20px 24px' }}>
        <WrapBack onBack={onBack}/>
        <div style={{ textAlign: 'center' }}>
          <div style={{ width: 72, height: 72, borderRadius: 9999, margin: '4px auto 0', background: 'rgba(129,42,236,0.10)', color: 'var(--liq-primary-500)', display: 'flex', alignItems: 'center', justifyContent: 'center' }}>
            <Icon name="heart" size={32} stroke={2.1}/>
          </div>
          <h3 className="su-underlined" style={{ fontFamily: 'var(--liq-font-serif)', fontWeight: 700, fontSize: 26, letterSpacing: '-0.01em', margin: '14px 0 8px', color: 'var(--liq-fg)', lineHeight: 1.1 }}>We're sorry to hear that.</h3>
          <p style={{ fontSize: 14, color: 'var(--liq-fg-muted)', margin: '0 auto 18px', lineHeight: 1.5, maxWidth: 300, textWrap: 'pretty' }}>
            You don't have to explain a thing — <b>you're free to head out now.</b>
          </p>
        </div>
        <div style={{ padding: '14px 15px', borderRadius: 16, background: 'var(--liq-bg-raised)', border: '1px solid var(--liq-border-soft)', marginBottom: 18 }}>
          <div style={{ fontSize: 11.5, fontWeight: 800, letterSpacing: 0.08, textTransform: 'uppercase', color: 'var(--liq-fg-subtle)', marginBottom: 10 }}>What happens next</div>
          {[
            { icon: 'home', t: 'Head out whenever you\'re ready — no need to say goodbye.' },
            { icon: 'star', t: 'Review your date next. What you tell us stays confidential.' },
          ].map((x, i) => (
            <div key={i} style={{ display: 'flex', gap: 11, alignItems: 'flex-start', marginTop: i ? 11 : 0 }}>
              <Icon name={x.icon} size={17} stroke={2.1} style={{ color: 'var(--liq-primary-500)', flex: 'none', marginTop: 1 }}/>
              <div style={{ fontSize: 13.5, color: 'var(--liq-fg)', lineHeight: 1.4 }}>{x.t}</div>
            </div>
          ))}
        </div>
        {error && <EndErrorBox/>}
        <button onClick={onHeadOut} style={{ width: '100%', height: 56, borderRadius: 18, border: 'none', cursor: 'pointer', background: 'var(--su-grad-sunset)', color: '#fff', fontFamily: 'var(--liq-font-sans)', fontWeight: 700, fontSize: 16.5, boxShadow: 'var(--liq-shadow-cta)', display: 'flex', alignItems: 'center', justifyContent: 'center', gap: 9 }}>Head out now</button>
        <button onClick={onStay} style={{ marginTop: 10, width: '100%', height: 50, borderRadius: 16, background: '#fff', border: '1px solid var(--liq-border-soft)', fontFamily: 'var(--liq-font-sans)', fontWeight: 700, fontSize: 14.5, color: 'var(--liq-fg)', cursor: 'pointer' }}>Stay for now</button>
      </div>
    </ModalShell>
  );
}

// ── ReportBack · from screens-date.jsx ──
// Report-a-problem bottom sheet — opens from the safety card on the
// live-date screen. Three triaged routes: an immediate-safety path
// (loud, danger-tinted, promises a call), an identity-mismatch path,
// and a catch-all. Reuses ModalShell so scrim + grabber match the
// rest of the product's sheets.
// Small back-link used at the top of each report outcome view.
function ReportBack({ onBack }) {
  return (
    <button onClick={onBack} style={{
      display: 'inline-flex', alignItems: 'center', gap: 5, padding: '4px 2px', marginBottom: 8,
      background: 'none', border: 'none', cursor: 'pointer',
      fontFamily: 'var(--liq-font-sans)', fontSize: 13.5, fontWeight: 700, color: 'var(--liq-fg-subtle)',
    }}>
      <Icon name="chevron-left" size={16} stroke={2.4}/> Back
    </button>
  );
}

// ── ReportProblemSheet · from screens-date.jsx ──
// metConfirmed (4 Dec 2026): code scan or "{name} is here" — they met for a fact, so "My date
// isn't showing up" is gone; only "I don't feel comfortable" stays relevant.
function ReportProblemSheet({ onClose, name = 'Leonie', initialStep = 'menu', initialEnded = false, aiCall = false, checkedIn = true, metConfirmed = false, onImHere, pastMeet = true, meetTime = '19:00', chatOpen = true, endError = false, onMessage }) {
  const [step, setStep] = useState06(initialStep);
  const dcR = window.DCCtx ? React.useContext(window.DCCtx) : null;
  const goReview = (id) => { onClose && onClose(); dcR && dcR.setFocus('rating/' + id); };
  // Not checked in yet → "My date isn't showing up" runs the check-in flow
  // first (2 Nov 2026). Confirmed → the guidance continues. Not yet → menu.
  const [ciDone, setCiDone] = useState06(checkedIn);
  const [ciStep, setCiStep] = useState06('confirm');
  // Whether "Something else" was submitted WITH ending the date, so the
  // shared confirmation beat can adapt its copy.
  const [ended, setEnded] = useState06(initialEnded);
  const OPTIONS = [
    ...(metConfirmed ? [] : [{ id: 'waiting', icon: 'hourglass',
      title: "My date isn't showing up",
      sub: `${name} isn't here yet — here's what to do and how the wait works.` }]),
    { id: 'uncomfortable', caution: true, icon: 'hand',
      title: "I don't feel comfortable",
      sub: "If you don't feel comfortable in the situation - head out now. That's ok!" },
    // PARKED (2 Nov 2026) — AI calls are out of MVP. The "I'm in danger" route
    // and its 'unsafe' step stay in code for the backlog; pass aiCall to show.
    ...(aiCall ? [{ id: 'unsafe', danger: true, icon: 'shield-alert',
      title: "I'm in danger",
      sub: <><strong style={{ fontWeight: 700, color: 'var(--liq-danger-fg)' }}>For genuine safety emergencies only.</strong> Tap to get a call from us — take it and leave the situation.</> }] : []),
  ];

  // ── Menu — the triage list (unchanged). Each route now advances a step. ──
  if (step === 'menu') {
    return (
      <ModalShell onCancel={onClose}>
        <div style={{ padding: '14px 20px 22px' }}>
          <h3 className="su-underlined" style={{
            fontFamily: 'var(--liq-font-serif)', fontWeight: 700, fontSize: 26,
            letterSpacing: '-0.01em', margin: '4px 0 4px', color: 'var(--liq-fg)', lineHeight: 1.1,
          }}>Report a problem</h3>
          <p style={{ fontSize: 14, color: 'var(--liq-fg-muted)', margin: '0 0 18px', lineHeight: 1.45 }}>
            Everything here is confidential. We've got you.
          </p>

          <div style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
            {OPTIONS.map(o => (
              <button key={o.id} onClick={() => setStep(o.id)} style={{
                display: 'flex', alignItems: 'center', gap: 14, width: '100%', textAlign: 'left',
                padding: 14, borderRadius: 18, cursor: 'pointer',
                background: o.danger ? 'rgba(251,50,59,0.055)' : o.caution ? 'rgba(245,158,11,0.07)' : '#fff',
                border: o.danger ? '1px solid rgba(251,50,59,0.28)' : o.caution ? '1px solid rgba(217,119,6,0.32)' : '1px solid var(--liq-border-soft)',
              }}>
                <div style={{
                  width: 46, height: 46, borderRadius: 13, flex: 'none',
                  display: 'flex', alignItems: 'center', justifyContent: 'center',
                  background: o.danger ? 'rgba(251,50,59,0.12)' : o.caution ? 'rgba(245,158,11,0.16)' : o.warm ? 'rgba(254,104,57,0.12)' : 'var(--liq-bg-raised)',
                  color: o.danger ? 'var(--liq-danger)' : o.caution ? '#b45309' : o.warm ? 'var(--liq-orange-500)' : 'var(--liq-primary-500)',
                }}>
                  <Icon name={o.icon} size={22} stroke={2.1}/>
                </div>
                <div style={{ flex: 1, minWidth: 0 }}>
                  <div style={{ fontWeight: 700, fontSize: 15.5, lineHeight: 1.25, color: o.danger ? 'var(--liq-danger-fg)' : o.caution ? '#92400e' : 'var(--liq-fg)' }}>{o.title}</div>
                  <div style={{ fontSize: 12.5, color: 'var(--liq-fg-muted)', marginTop: 3, lineHeight: 1.4 }}>{o.sub}</div>
                </div>
                <Icon name="chevron-right" size={18} stroke={2.2} style={{ color: 'var(--liq-fg-subtle)', flex: 'none' }}/>
              </button>
            ))}
          </div>

          <button onClick={onClose} style={{
            marginTop: 14, width: '100%', height: 52, borderRadius: 16,
            background: '#fff', border: '1px solid var(--liq-border-soft)',
            fontFamily: 'var(--liq-font-sans)', fontWeight: 700, fontSize: 15, color: 'var(--liq-fg)', cursor: 'pointer',
          }}>Cancel</button>
        </div>
      </ModalShell>
    );
  }

  // ── Route 1 · "I feel unsafe right now" — the immediate-safety path.
  //    Loud and danger-tinted; we promise a call is already dialling and
  //    give a single clear instruction: take it and leave. ──
  if (step === 'unsafe') {
    return (
      <ModalShell onCancel={onClose}>
        <div style={{ padding: '14px 20px 24px' }}>
          <ReportBack onBack={() => setStep('menu')}/>
          <div style={{ textAlign: 'center' }}>
            <div style={{
              width: 78, height: 78, borderRadius: 9999, margin: '4px auto 0', position: 'relative',
              background: 'rgba(251,50,59,0.12)', color: 'var(--liq-danger)',
              display: 'flex', alignItems: 'center', justifyContent: 'center',
            }}>
              <span className="su-pulse-ring" style={{ position: 'absolute', inset: 0, borderRadius: 9999, background: 'var(--liq-danger)', opacity: 0.5 }}/>
              <Icon name="phone" size={34} stroke={2.1} style={{ position: 'relative' }}/>
            </div>
            <div style={{ display: 'inline-flex', alignItems: 'center', gap: 6, padding: '4px 11px', borderRadius: 9999, background: 'rgba(251,50,59,0.12)', margin: '16px 0 0' }}>
              <span style={{ width: 6, height: 6, borderRadius: 9999, background: 'var(--liq-danger)' }}/>
              <span style={{ fontFamily: 'var(--liq-font-sans)', fontSize: 11, fontWeight: 800, letterSpacing: 0.07, textTransform: 'uppercase', color: 'var(--liq-danger-fg)' }}>Priority safety · call</span>
            </div>
            <h3 style={{
              fontFamily: 'var(--liq-font-serif)', fontWeight: 700, fontSize: 27,
              letterSpacing: '-0.01em', margin: '12px 0 8px', color: 'var(--liq-fg)', lineHeight: 1.1,
            }}>We'll call you</h3>
            <p style={{ fontSize: 15, fontWeight: 700, color: 'var(--liq-fg)', margin: '0 auto 18px', lineHeight: 1.5, maxWidth: 300, textWrap: 'pretty', display: 'flex', flexDirection: 'column', gap: 6 }}>
              <span>Tap the button to get an immediate AI call.</span>
              <span>Step away from the date.</span>
              <span>Call the police and/or ask other people for help, if needed.</span>
            </p>
          </div>

          <button onClick={onClose} style={{
            width: '100%', height: 112, borderRadius: 18, border: 'none', cursor: 'pointer',
            background: 'var(--liq-danger)', color: '#fff', fontFamily: 'var(--liq-font-sans)',
            fontWeight: 700, fontSize: 19, display: 'flex', alignItems: 'center', justifyContent: 'center', gap: 10,
          }}>
            <Icon name="phone" size={23} stroke={2.3}/> Call me now!
          </button>
          <button onClick={() => setStep('menu')} style={{
            marginTop: 10, width: '100%', height: 50, borderRadius: 16,
            background: '#fff', border: '1px solid var(--liq-border-soft)',
            fontFamily: 'var(--liq-font-sans)', fontWeight: 700, fontSize: 14.5, color: 'var(--liq-fg-muted)', cursor: 'pointer',
          }}>I'm safe — this was a mistake</button>
        </div>
      </ModalShell>
    );
  }

  // ── Date 06 (10 Nov 2026): "I don't feel comfortable" and "My date isn't
  //    showing up" both run the ONE check-in gate first (useArrivedGate's
  //    sheets with the note). Not yet → back to the menu. Undo → Date screen.
  //    The guide, the no-show end and the uncomfortable step are the SHARED
  //    components from screens-date-chat.jsx — DateWrapSheet uses the same ones.
  // 1 Dec 2026 (proof rework E2): both items need your own I'm here — no guard, no undo.
  if ((step === 'waiting' || step === 'uncomfortable') && !ciDone) {
    return <ImHereFirstSheet name={name} canTap={!!onImHere} onImHere={() => { onClose && onClose(); onImHere && onImHere(); }} onNotNow={() => setStep('menu')}/>;
  }

  if (step === 'uncomfortable') {
    return <UncomfortableStep name={name} onBack={() => setStep('menu')} onHeadOut={() => goReview('rating-uncomfortable-full')} onStay={onClose} error={endError}/>;
  }

  if (step === 'waiting') {
    return <NoShowGuide name={name} onBack={() => setStep('menu')} onMessage={onMessage || onClose} onEnd={() => setStep('noshow')} pastMeet={pastMeet} meetTime={meetTime} chatOpen={chatOpen}/>;
  }

  if (step === 'noshow') {
    return <NoShowConfirm name={name} onCta={onClose} onBack={() => setStep('waiting')} error={endError}/>;
  }

  // PARKED (10 Nov 2026, Date 06) — "Something else" (free text, safety-team
  // review within 24 h) is not in the menu and not in MVP. Kept for the
  // backlog, like "I'm in danger".
  // ── Route 4 · "Something else" — free-text catch-all → submitted. ──
  if (step === 'other') {
    return (
      <ModalShell onCancel={onClose}>
        <div style={{ padding: '14px 20px 24px' }}>
          <ReportBack onBack={() => setStep('menu')}/>
          <h3 className="su-underlined" style={{
            fontFamily: 'var(--liq-font-serif)', fontWeight: 700, fontSize: 26,
            letterSpacing: '-0.01em', margin: '4px 0 6px', color: 'var(--liq-fg)', lineHeight: 1.1,
          }}>Tell us what happened</h3>
          <p style={{ fontSize: 14, color: 'var(--liq-fg-muted)', margin: '0 0 16px', lineHeight: 1.45, textWrap: 'pretty' }}>
            Share as much or as little as you like. Everything here is confidential.
          </p>

          <div style={{
            minHeight: 120, padding: '13px 14px', borderRadius: 16,
            background: 'var(--liq-bg-raised)', border: '1px solid var(--liq-border-soft)',
            fontSize: 14, color: 'var(--liq-fg-faint)', lineHeight: 1.5, marginBottom: 16,
          }}>Describe what made you uncomfortable…</div>

          <button onClick={() => { setEnded(false); setStep('sent'); }} style={{
            width: '100%', height: 56, borderRadius: 18, border: 'none', cursor: 'pointer',
            background: 'var(--su-grad-sunset)', color: '#fff', fontFamily: 'var(--liq-font-sans)',
            fontWeight: 700, fontSize: 16.5, boxShadow: 'var(--liq-shadow-cta)',
            display: 'flex', alignItems: 'center', justifyContent: 'center', gap: 9,
          }}>Submit &amp; stay on the date</button>
          <button onClick={() => { setEnded(true); setStep('sent'); }} style={{
            marginTop: 10, width: '100%', height: 50, borderRadius: 16,
            background: '#fff', border: '1px solid var(--liq-border-soft)',
            fontFamily: 'var(--liq-font-sans)', fontWeight: 700, fontSize: 14.5, color: 'var(--liq-danger)', cursor: 'pointer',
            display: 'flex', alignItems: 'center', justifyContent: 'center', gap: 8,
          }}>Submit &amp; end the date</button>
        </div>
      </ModalShell>
    );
  }

  // ── Submitted confirmation (shared closing beat for the catch-all).
  //    Adapts when the report was submitted together with ending the date. ──
  return (
    <ModalShell onCancel={onClose}>
      <div style={{ padding: '20px 20px 26px', textAlign: 'center' }}>
        <div style={{
          width: 72, height: 72, borderRadius: 9999, margin: '4px auto 0',
          background: 'rgba(0,171,85,0.14)', color: 'var(--liq-success-fg)',
          display: 'flex', alignItems: 'center', justifyContent: 'center',
        }}>
          <Icon name="check" size={34} stroke={2.6}/>
        </div>
        <h3 className="su-underlined" style={{
          fontFamily: 'var(--liq-font-serif)', fontWeight: 700, fontSize: 26,
          letterSpacing: '-0.01em', margin: '14px 0 8px', color: 'var(--liq-fg)', lineHeight: 1.1,
        }}>{ended ? 'Report sent · date ended' : 'Report submitted'}</h3>
        <p style={{ fontSize: 14, color: 'var(--liq-fg-muted)', margin: '0 auto 20px', lineHeight: 1.5, maxWidth: 300, textWrap: 'pretty' }}>
          {ended
            ? <>Thank you. We've closed this date for you — no need to see it through. Our safety team reviews everything within 24 hours. Ending a date this way <strong style={{ color: 'var(--liq-fg)' }}>won't affect your Show-up Rate.</strong></>
            : <>Thank you. Our safety team will review this within 24 hours and reach out if we need anything. This won't affect your Show-up Rate.</>}
        </p>
        <button onClick={onClose} style={{
          width: '100%', height: 56, borderRadius: 18, border: 'none', cursor: 'pointer',
          background: 'var(--su-grad-sunset)', color: '#fff', fontFamily: 'var(--liq-font-sans)',
          fontWeight: 700, fontSize: 16.5, boxShadow: 'var(--liq-shadow-cta)',
        }}>Done</button>
      </div>
    </ModalShell>
  );
}

Object.assign(window, { DateStatusBar, DateWrapSheet, WrapConfirm, WrapBack, EndErrorBox, NoShowGuide, NoShowConfirm, UncomfortableStep, ReportBack, ReportProblemSheet });
