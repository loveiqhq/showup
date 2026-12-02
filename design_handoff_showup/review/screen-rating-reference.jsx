// ─────────────────────────────────────────────────────────────
// Review 01 · Rate the date — reference implementation
// Extracted from ui_kits/show-up/screens-date.jsx on 18 Nov 2026. The kit is
// the source of truth: change it there, then re-extract this file.
//
// What matters:
//  • ONE component for every review. Flow 10 is split into tickets by
//    slice, all on this file:
//      Review 01  the review + the send — On time path, place, time,
//                 vibe, charms, Send review, sendError
//                 (sheet: initialOnTime="On time" · sendError)
//      Review 02  the Late / No branches — initialOnTime="Late" | "No",
//                 initialYouTime="Late" | "No"
//      Review 03  the claimed variants — claimedNoShow · claimedDiscomfort
//      Review 04  ScreenRatingYouNoShow · Review 05 ScreenRatingUncomfortable
//    Never fork a slice into its own screen. In the app the answers start
//    EMPTY (initial* are for the sheet only); the variant comes from the
//    server (enums.json §47).
//  • "Leonie", "Cafe Krone" and "19:00" are sample values: build them as
//    {name}, {place}, {time} — the latest AGREED values from the date.
//    Never a pronoun (decided 18 Nov 2026).
//  • complete() is the Send review rule: every question on the current
//    branch answered, follow-ups included; charms and "Tell us your side"
//    are optional.
//  • Branch rules: Q1 = No drops place / time / profile / vibe / charms and
//    the waiting branch. Q2 = No (Q1 ≠ No) swaps them for the waiting
//    branch. Late or No asks the heads-up question for that person —
//    for the partner on Late, or on No when Q1 is also No (showSheHeadsUp,
//    23 Nov 2026).
//    claimedDiscomfort hides the vibe card (and so the charms).
//  • tall = the sheet's full-length frame. In the app: one scroll container
//    (Phone scroll), Send review is the last item, not a sticky footer.
//  • WhatHappensNext + whatHappensCase (23 Nov 2026): one card above Send
//    review, content from the variant + answers. Review 01 builds it with
//    see_again · no_rematch · pending; 02 adds partner_no_show · self_no_show;
//    03 the claimed cases; 04 cancelled.
//  • Dependencies (consumed, not built here): Phone, AppHeader, Card,
//    Button, Icon, TabBar (Search 03) — design_handoff_showup/components/shared.jsx
//  • useStateDate is React.useState under the kit's per-file alias.
// ─────────────────────────────────────────────────────────────
const useStateDate = React.useState;

// ─────────────────────────────────────────────────────────────
// Labelled segmented control — same pattern as the "Has Leonie
// arrived?" check-in card: white card, uppercase eyebrow with a
// leading icon, and a soft-tray segmented control whose active
// segment fills with the sunset gradient + violet shadow + check.
// ─────────────────────────────────────────────────────────────
function RatingSegment({ icon, label, options, value, onChange, locked = false, lockedHint, dangerValue }) {
  return (
    <Card style={{ padding: 14 }}>
      <div style={{ display: 'flex', alignItems: 'center', gap: 8, marginBottom: 10 }}>
        <span style={{ fontSize: 11.5, fontWeight: 800, letterSpacing: 0.12, textTransform: 'uppercase', color: 'var(--liq-fg-subtle)' }}>{label}</span>
        {locked && (
          <span style={{ marginLeft: 'auto', display: 'flex', alignItems: 'center', gap: 4, color: 'var(--liq-fg-subtle)' }}>
            <Icon name="lock" size={12} stroke={2.2}/>
            <span style={{ fontSize: 10.5, fontWeight: 800, letterSpacing: 0.08, textTransform: 'uppercase' }}>Locked</span>
          </span>
        )}
      </div>
      <div style={{ display: 'flex', gap: 6, padding: 5, background: 'var(--liq-bg-raised)', borderRadius: 16, opacity: locked ? 0.96 : 1 }}>
        {options.map(o => {
          const on = value === o;
          // A selected "negative" answer (e.g. No on a show-up question) turns
          // red instead of the brand sunset — a clear signal it's a bad outcome.
          const danger = on && dangerValue != null && o === dangerValue;
          // When locked, only the fixed answer is legible; the rest read as disabled.
          const lockedOff = locked && !on;
          return (
            <button key={o} disabled={locked} onClick={() => !locked && onChange(o)} style={{
              flex: 1, height: 44, borderRadius: 12, cursor: locked ? 'default' : 'pointer',
              display: 'flex', alignItems: 'center', justifyContent: 'center', gap: 6,
              fontFamily: 'var(--liq-font-sans)', fontSize: 14, fontWeight: 700,
              background: on ? (danger ? 'var(--liq-danger)' : 'var(--su-grad-sunset)') : 'transparent',
              color: on ? '#fff' : (lockedOff ? 'var(--liq-fg-subtle)' : 'var(--liq-fg)'),
              opacity: lockedOff ? 0.5 : 1, border: 'none',
              boxShadow: on ? (danger ? '0 8px 20px rgba(251,50,59,0.28)' : 'var(--liq-shadow-violet)') : 'none',
              transition: 'background 160ms, color 160ms, box-shadow 160ms',
            }}>
              {on && <Icon name={locked ? 'lock' : 'check'} size={14} stroke={2.6}/>}
              {o}
            </button>
          );
        })}
      </div>
      {locked && lockedHint && (
        <div style={{ display: 'flex', gap: 6, alignItems: 'flex-start', marginTop: 10, fontSize: 12, color: 'var(--liq-fg-subtle)', lineHeight: 1.4 }}>
          <Icon name="alert-circle" size={13} stroke={2.2} style={{ flex: 'none', marginTop: 1 }}/>
          <span style={{ textWrap: 'pretty' }}>{lockedHint}</span>
        </div>
      )}
    </Card>
  );
}

// ─────────────────────────────────────────────────────────────
// 5. Post-date rating
// ─────────────────────────────────────────────────────────────
// Nothing is preselected: the review only counts if the user actively answers
// every question, so each control starts empty and "Send review" stays
// disabled until the whole (branch-aware) set is filled in.
// The variant artboards (she was late / she didn't show up) pass initialOnTime,
// which prefills the rest so the variant reads as a completed form.
// claimedNoShow (17 Nov 2026, Date 08): the normal review B gets after
// you-no-showed — only the hero changes to name A's claim, plus a free-text "your side".
// claimedDiscomfort (18 Nov 2026): B after date-ended-discomfort — claim hero,
// no "How was your time", no charms, free-text "your side".
// 18 Nov 2026: answering No for yourself drops place / time / profile / vibe / charms.
// Late or No on either person asks the heads-up question for that person.
// ─────────────────────────────────────────────────────────────
// What happens next (23 Nov 2026) — one card per review, directly above
// Send review. Its content follows the variant and the answers given;
// before an answer decides it, only the closing line shows. Static: no tap,
// no tracking. Cases (whatHappensCase):
//   see_again      both attended · vibe "I'd love to see {name} again"
//   no_rematch     both attended · no spark / not my vibe · claimed discomfort
//   partner_no_show  {name} = No, you ≠ No (waiting branch)
//   self_no_show   you = No (any variant but the canceller) · claimed no-show
//   cancelled      the red-link canceller (ScreenRatingYouNoShow)
//   pending        nothing decided yet — closing line only
// ─────────────────────────────────────────────────────────────
function whatHappensCase({ claimedNoShow, claimedDiscomfort, youTime, sheTime, vibe }) {
  if (claimedNoShow || youTime === 'No') return 'self_no_show';
  if (claimedDiscomfort) return 'no_rematch';
  if (sheTime === 'No') return 'partner_no_show';
  if (youTime == null || sheTime == null) return 'pending';
  if (vibe === 0) return 'see_again';
  if (vibe === 1 || vibe === 2) return 'no_rematch';
  return 'pending';
}
function WhatHappensNext({ kase = 'pending', name = 'Leonie' }) {
  const lines = {
    see_again: [<>We're happy to hear you had a great time. Tell your friends about Show Up.</>, <>You and {name} can match again if {name} would also love to see you again.</>],
    no_rematch: [<>You and {name} will not match again.</>],
    partner_no_show: [<>We're sorry to hear {name} didn't show up.</>, <>We will review your feedback. If our data matches your review, {name}'s Show-up Rate can drop.</>],
    self_no_show: [<>We will review your feedback.</>, <>Depending on the data from your date — your Check-In, and whether you reached out in Chat to let {name} know and give them the chance to use their time differently — your Show-up Rate can drop.</>, <>You and {name} will not match again.</>],
    cancelled: [<>The penalty for cancelling your date without notice to {name} is already in your Show-up Rate.</>],
    pending: [],
  }[kase] || [];
  return (
    <Card style={{ padding: 14, background: 'var(--liq-bg-raised)' }}>
      <div style={{ display: 'flex', alignItems: 'center', gap: 8, marginBottom: 8 }}>
        <Icon name="shield-check" size={16} stroke={2.2} style={{ color: 'var(--liq-primary-500)', flex: 'none' }}/>
        <div style={{ fontSize: 12, color: 'var(--liq-primary-500)', fontWeight: 700, textTransform: 'uppercase', letterSpacing: 0.08 }}>What happens next</div>
      </div>
      <div style={{ display: 'flex', flexDirection: 'column', gap: 8, fontSize: 14, color: 'var(--liq-fg)', lineHeight: 1.5, textWrap: 'pretty' }}>
        {lines.map((l, i) => <div key={i}>{l}</div>)}
        <div style={{ fontWeight: 700 }}>Send your review. Then check your Show-up Rate, and Search reopens.</div>
      </div>
    </Card>
  );
}

function ScreenRating({ tall = false, initialOnTime = null, initialYouTime = null, initialWhyOpen = false, claimedNoShow = false, claimedDiscomfort = false, sendError = false }) {
  const variant = initialOnTime != null || initialYouTime != null;
  const pre = v => (variant ? v : null);
  const [youTime, setYouTime]       = useStateDate(initialYouTime ?? pre('On time'));      // Q1 — did the user show up
  const [youLateBy, setYouLateBy]   = useStateDate(pre('+5 min'));
  const [youHeadsUp, setYouHeadsUp] = useStateDate(pre('Yes'));
  const [sheTime, setSheTime]       = useStateDate(initialOnTime ?? pre('On time'));                          // Q2 — did Leonie show up
  const [lateBy, setLateBy]         = useStateDate(pre('+5 min'));
  const [headsUp, setHeadsUp]       = useStateDate(pre('Yes'));
  const [metPlace, setMetPlace]     = useStateDate(pre('Yes'));                             // Q3 — met at Cafe Krone?
  const [placeName, setPlaceName]   = useStateDate('');                                     // Q3 follow-up — where instead
  const [metTime, setMetTime]       = useStateDate(pre('Yes'));                             // Q4 — met at 19:00?
  const [actualTime, setActualTime] = useStateDate('');                                     // Q4 follow-up — when instead
  const [vibe, setVibe] = useStateDate(variant ? 0 : null); // null = nothing chosen yet

  const [yourSide, setYourSide] = useStateDate('');
  const claimed = claimedNoShow || claimedDiscomfort;
  const showYouLate = youTime === 'Late';
  const selfNo = youTime === 'No'; // you weren't there — nothing about the meeting to ask
  const showYouHeadsUp = showYouLate || selfNo;
  const showSheLate = sheTime === 'Late';
  // 23 Nov 2026 (Review 02): both said No — no waiting branch (you weren't there),
  // but the reach-out question is still asked under Q2.
  const showSheHeadsUp = showSheLate || (sheTime === 'No' && selfNo);
  const showNoShow = sheTime === 'No' && !selfNo; // Leonie never made it — collapse the rest of the form
  const showRest = !showNoShow && !selfNo;
  const showVibe = showRest && !claimedDiscomfort;
  const showPlaceOther = metPlace === 'No';
  const showTimeOther = metTime === 'No';
  const [charms, setCharms] = useStateDate(new Set());
  const [waitedFor, setWaitedFor] = useStateDate(pre('+15'));   // no-show — how long the user waited
  const [reachedOut, setReachedOut]   = useStateDate(pre('Yes')); // no-show — did you reach out via Chat?
  const [theyExplained, setTheyExplained] = useStateDate(pre('Yes')); // no-show — did they explain?
  const [explainOk, setExplainOk]     = useStateDate(pre('Yes')); // no-show — was the explanation reasonable?
  const showReachedOut = reachedOut === 'Yes';
  const showExplained  = showReachedOut && theyExplained === 'Yes';
  const [whyOpen, setWhyOpen] = useStateDate(initialWhyOpen); // collapsed by default for returning users

  // Charms are a gift — they only make sense for the two positive verdicts.
  // "Not quite my vibe" (and no answer yet) hides the whole block.
  const showCharms = showVibe && (vibe === 0 || vibe === 1);

  // Send review unlocks only when every question on the CURRENT branch has an
  // answer — follow-ups included, charms excluded (they're optional).
  const has = v => v != null && v !== '';
  const complete = (() => {
    if (!has(youTime) || !has(sheTime)) return false;
    if (youTime === 'Late' && !has(youLateBy)) return false;
    if (showYouHeadsUp && !has(youHeadsUp)) return false;
    if (sheTime === 'Late' && !has(lateBy)) return false;
    if (showSheHeadsUp && !has(headsUp)) return false;
    if (selfNo) return true;
    if (sheTime === 'No') {
      return has(waitedFor) && has(reachedOut)
        && (!showReachedOut || has(theyExplained))
        && (!showExplained || has(explainOk));
    }
    return has(metPlace) && (metPlace !== 'No' || placeName.trim() !== '')
      && has(metTime) && (metTime !== 'No' || has(actualTime))
      && (claimedDiscomfort || vibe != null);
  })();

  // Shared style for the free-text / time follow-up inputs
  const suFollowInput = {
    width: '100%', padding: '14px 16px', borderRadius: 18,
    border: '2px solid var(--liq-primary-500)', background: '#fff',
    fontFamily: 'var(--liq-font-sans)', fontSize: 15, color: 'var(--liq-fg)',
    outline: 'none', lineHeight: 1.4, boxSizing: 'border-box',
  };
  const suFollowLabel = {
    display: 'block', fontSize: 12, fontWeight: 700, color: 'var(--liq-fg-subtle)',
    textTransform: 'uppercase', letterSpacing: 0.08, marginBottom: 8,
  };

  return (
    <Phone height={tall ? 'auto' : 844} scroll={!tall}>
      <AppHeader title="Review your date" leading={null}/>
      <div style={{ padding: '0 16px 16px', display: 'flex', flexDirection: 'column', gap: 14 }}>
        <Card style={{ textAlign: 'center', padding: '24px 18px 22px', background: 'var(--su-grad-lilac)', border: '1px solid rgba(129,42,236,0.10)' }}>
          <div style={{
            width: 60, height: 60, borderRadius: 9999, margin: '0 auto 14px',
            background: 'var(--su-grad-sunset)', color: '#fff',
            display: 'flex', alignItems: 'center', justifyContent: 'center',
            boxShadow: 'var(--liq-shadow-violet)',
          }}><Icon name={claimed ? 'message-circle' : 'heart-filled'} size={26}/></div>
          <h2 className="su-underlined" style={{
            fontFamily: 'var(--liq-font-serif)', fontWeight: 700, fontSize: 26,
            color: 'var(--liq-fg)', margin: 0, letterSpacing: '-0.01em', textWrap: 'balance',
          }}>{claimedNoShow ? <>Leonie said you <em>didn't show up</em>.</> : claimedDiscomfort ? <>Leonie ended the date, saying they <em>didn't feel comfortable</em>.</> : <>You're amazing for <em>showing up</em>.</>}</h2>
          {claimedDiscomfort ? (
            <p style={{ fontSize: 14, color: 'var(--liq-fg-muted)', margin: '10px auto 0', lineHeight: 1.5, maxWidth: 280, textWrap: 'pretty' }}>
              We expect everyone on Show Up to treat each other with respect.{' '}
              <strong style={{ color: 'var(--liq-fg)', fontWeight: 700 }}>Repeated reports of rough behaviour are not tolerated.</strong>
            </p>
          ) : claimedNoShow ? (
            <p style={{ fontSize: 14, color: 'var(--liq-fg-muted)', margin: '10px auto 0', lineHeight: 1.5, maxWidth: 280, textWrap: 'pretty' }}>
              Tell us what happened from your side.{' '}
              <strong style={{ color: 'var(--liq-fg)', fontWeight: 700 }}>We will check our data after your review to decide the impact on your Show-up Rate.</strong>
            </p>
          ) : (
          <p style={{ fontSize: 14, color: 'var(--liq-fg-muted)', margin: '10px auto 0', lineHeight: 1.5, maxWidth: 280, textWrap: 'pretty' }}>
            Every real-life meeting is a step toward finding what you're looking for.{' '}
            <strong style={{ color: 'var(--liq-fg)', fontWeight: 700 }}>Thank you for being real.</strong>
          </p>
          )}
        </Card>

        <Card style={{ padding: 0, background: 'var(--liq-bg-raised)', overflow: 'hidden' }}>
          <button onClick={() => setWhyOpen(v => !v)} style={{
            width: '100%', display: 'flex', alignItems: 'center', justifyContent: 'space-between',
            gap: 10, padding: 14, background: 'transparent', border: 'none', cursor: 'pointer', textAlign: 'left',
          }}>
            <span style={{ fontSize: 12, color: 'var(--liq-primary-500)', fontWeight: 700, textTransform: 'uppercase', letterSpacing: 0.08 }}>Why we ask</span>
            <span style={{
              color: 'var(--liq-primary-500)', display: 'flex', flexShrink: 0,
              transform: whyOpen ? 'rotate(180deg)' : 'none', transition: 'transform 200ms cubic-bezier(0.22, 1, 0.36, 1)',
            }}><Icon name="chevron-down" size={18} stroke={2.2}/></span>
          </button>
          {whyOpen && (
            <div style={{ padding: '0 14px 14px', fontSize: 13, color: 'var(--liq-fg)', lineHeight: 1.5, animation: 'su-mismatch-in 200ms cubic-bezier(0.22, 1, 0.36, 1)' }}>
              <p style={{ margin: 0 }}>We use your feedback to make sure only reliable and honest people remain in our app. Your feedback can impact the Show-up Rate of your date &mdash; please provide honest answers. Your responses stay private.</p>
              <p style={{ margin: '10px 0 0' }}><strong style={{ fontWeight: 700 }}>How your Show-up Rate changes.</strong> When you both confirm you attended, your Show-up Rate goes up. If your answers don&rsquo;t match, we check your Check-In at the meeting place and whether you reached out to Leonie in Chat before the date. We never read your messages. It can go down if you didn&rsquo;t attend, didn&rsquo;t reach out and didn&rsquo;t explain what happened. Reaching out gives Leonie the chance to use the time differently &mdash; it&rsquo;s simply a matter of respect.</p>
              <p style={{ margin: '10px 0 0' }}>We also use your answers to fine-tune our meeting time and location suggestions &mdash; so every future date starts somewhere that just works. It&rsquo;s all part of keeping the experience effortless and making dating as simple as possible.</p>
            </div>
          )}
        </Card>

        {/* Q1 — did the user show up, with On time / Late / No and, when Late,
            two follow-ups: how late, and whether they gave a heads up. */}
        <div style={{ display: 'flex', flexDirection: 'column', gap: showYouHeadsUp ? 10 : 0 }}>
          <RatingSegment icon="navigation" label="Did you show up to Leonie?" options={['On time', 'Late', 'No']} value={youTime} onChange={setYouTime} dangerValue="No"/>
          {showYouHeadsUp && (
            <div style={{ display: 'flex', flexDirection: 'column', gap: 10, animation: 'su-mismatch-in 220ms cubic-bezier(0.22, 1, 0.36, 1)' }}>
              {showYouLate && <RatingSegment icon="clock" label="How late were you?" options={['+5 min', '+10', '+15', '>15']} value={youLateBy} onChange={setYouLateBy}/>}
              <RatingSegment icon="bell"  label="Did you reach out to Leonie via Chat?" options={['Yes', 'No']} value={youHeadsUp} onChange={setYouHeadsUp}/>
            </div>
          )}
        </div>

        {/* Q2 — did Leonie show up, with On time / Late / No. A No collapses the
            rest of the form into the no-show branch; Late opens two follow-ups. */}
        <div style={{ display: 'flex', flexDirection: 'column', gap: showSheHeadsUp ? 10 : 0 }}>
          <RatingSegment icon="user" label="Did Leonie show up?" options={['On time', 'Late', 'No']} value={sheTime} onChange={setSheTime} dangerValue="No"/>
          {showSheHeadsUp && (
            <div style={{ display: 'flex', flexDirection: 'column', gap: 10, animation: 'su-mismatch-in 220ms cubic-bezier(0.22, 1, 0.36, 1)' }}>
              {showSheLate && <RatingSegment icon="clock" label="How late were they?" options={['+5 min', '+10', '+15', '>15']} value={lateBy} onChange={setLateBy}/>}
              <RatingSegment icon="bell"  label="Did Leonie reach out to you via Chat?" options={['Yes', 'No']} value={headsUp} onChange={setHeadsUp}/>
            </div>
          )}
        </div>

        {/* No-show branch: Leonie didn't make it. The profile / vibe / charm
            beats fall away — there's no date to rate. The branch ends on its
            last question; no consequence card (removed 23 Nov 2026). */}
        {showNoShow && (
          <div style={{ display: 'flex', flexDirection: 'column', gap: 14, animation: 'su-mismatch-in 240ms cubic-bezier(0.22, 1, 0.36, 1)' }}>
            <RatingSegment icon="clock" label="How long did you wait for them?" options={['+5 min', '+10', '+15', '>15']} value={waitedFor} onChange={setWaitedFor}/>

            {/* Reach-out chain: did you try to contact them, did they explain,
                and was the explanation reasonable — each answer gates the next. */}
            <div style={{ display: 'flex', flexDirection: 'column', gap: showReachedOut ? 10 : 0 }}>
              <RatingSegment icon="message-circle" label="Did Leonie reach out to you via Chat?" options={['Yes', 'No']} value={reachedOut} onChange={setReachedOut}/>
              {showReachedOut && (
                <div style={{ display: 'flex', flexDirection: 'column', gap: showExplained ? 10 : 0, animation: 'su-mismatch-in 220ms cubic-bezier(0.22, 1, 0.36, 1)' }}>
                  <RatingSegment icon="alert-circle" label="Did they explain not showing up?" options={['Yes', 'No']} value={theyExplained} onChange={setTheyExplained}/>
                  {showExplained && (
                    <div style={{ animation: 'su-mismatch-in 220ms cubic-bezier(0.22, 1, 0.36, 1)' }}>
                      <RatingSegment icon="shield-check" label="Was the explanation reasonable?" options={['Yes', 'No']} value={explainOk} onChange={setExplainOk}/>
                    </div>
                  )}
                </div>
              )}
            </div>
            {/* What happens now card removed 23 Nov 2026 (Review 02). */}

          </div>
        )}

        {showRest && (<>
        {/* Q3 — did you meet at the suggested venue? A No opens a free-text
            field to capture where you actually met instead. */}
        <div style={{ display: 'flex', flexDirection: 'column', gap: showPlaceOther ? 10 : 0 }}>
          <RatingSegment icon="map-pin" label="Did you meet at Cafe Krone?" options={['Yes', 'No']} value={metPlace} onChange={setMetPlace}/>
          {showPlaceOther && (
            <div style={{ animation: 'su-mismatch-in 220ms cubic-bezier(0.22, 1, 0.36, 1)' }}>
              <label htmlFor="su-place" style={suFollowLabel}>Where did you meet?</label>
              <input
                id="su-place" type="text"
                value={placeName} onChange={e => setPlaceName(e.target.value)}
                placeholder="Enter location name"
                style={suFollowInput}/>
            </div>
          )}
        </div>

        {/* Q4 — did you meet at the suggested time? A No opens a time picker
            to capture when you actually met instead. */}
        <div style={{ display: 'flex', flexDirection: 'column', gap: showTimeOther ? 10 : 0 }}>
          <RatingSegment icon="clock" label="Did you meet at 19:00?" options={['Yes', 'No']} value={metTime} onChange={setMetTime}/>
          {showTimeOther && (
            <div style={{ animation: 'su-mismatch-in 220ms cubic-bezier(0.22, 1, 0.36, 1)' }}>
              <label htmlFor="su-time" style={suFollowLabel}>When did you meet?</label>
              <input
                id="su-time" type="time"
                value={actualTime} onChange={e => setActualTime(e.target.value)}
                style={{ ...suFollowInput, width: 'auto', minWidth: 140 }}/>
            </div>
          )}
        </div>


        {showVibe && (
        <Card style={{ padding: 14 }}>
          <div style={{ fontFamily: 'var(--liq-font-sans)', fontWeight: 600, fontSize: 15, color: 'var(--liq-fg)', marginBottom: 12 }}>How was your time with Leonie?</div>
          <div style={{ display: 'flex', flexDirection: 'column', gap: 8 }}>
            {[
              { title: "I'd love to see Leonie again", sub: 'Positive impact: You can match again in the future.', icon: 'sparkles', g: 'var(--su-grad-blush)' },
              { title: 'A nice meeting, but no spark', sub: 'Positive impact · no rematch with this person', icon: 'sun', g: 'var(--su-grad-lilac)' },
              { title: 'Not quite my vibe', sub: 'No impact · no rematch', icon: 'compass', g: 'var(--liq-bg-raised)' },
            ].map((o, i) => (
              <button key={i} onClick={() => setVibe(i)} style={{
                padding: '14px 16px', borderRadius: 16, textAlign: 'left',
                background: o.g, display: 'flex', alignItems: 'center', gap: 14,
                border: `1.5px solid ${vibe === i ? 'var(--liq-primary-500)' : 'transparent'}`,
                transition: 'border-color 180ms',
              }}>
                <div style={{
                  width: 36, height: 36, borderRadius: 12, flex: 'none',
                  background: '#fff', color: 'var(--liq-orange-500)',
                  display: 'flex', alignItems: 'center', justifyContent: 'center',
                }}><Icon name={o.icon} size={18} stroke={2.2}/></div>
                <div style={{ flex: 1 }}>
                  <div style={{ fontWeight: 700, fontSize: 15, color: 'var(--liq-fg)' }}>{o.title}</div>
                  <div style={{ fontSize: 12, color: 'var(--liq-fg-subtle)' }}>{o.sub}</div>
                </div>
                <div style={{
                  width: 22, height: 22, borderRadius: 9999,
                  border: `1.5px solid ${vibe === i ? 'var(--liq-primary-500)' : 'var(--liq-border)'}`,
                  background: vibe === i ? 'var(--liq-primary-500)' : 'transparent',
                  display: 'flex', alignItems: 'center', justifyContent: 'center',
                }}>{vibe === i && <Icon name="check" size={14} stroke={3} style={{ color: '#fff' }}/>}</div>
              </button>
            ))}
          </div>
        </Card>
        )}

        {showCharms && (
        <div style={{ animation: 'su-mismatch-in 220ms cubic-bezier(0.22, 1, 0.36, 1)' }}>
          <div style={{ fontFamily: 'var(--liq-font-sans)', fontWeight: 600, fontSize: 15, color: 'var(--liq-fg)', marginBottom: 4 }}>Send Leonie a charm?</div>
          <div style={{ fontSize: 12, color: 'var(--liq-fg-subtle)', marginBottom: 10 }}>Leonie can add them to their profile. Pick as many as fit.</div>
          <div style={{ display: 'grid', gridTemplateColumns: 'repeat(4, 1fr)', gap: 8 }}>
            {[
              { id: 'spark',         icon: 'zap',          l: 'Spark' },
              { id: 'butterflies',   icon: 'butterfly',    l: 'Butterflies' },
              { id: 'greenflag',     icon: 'flag',         l: 'Green flag', tint: 'oklch(0.62 0.13 155)' },
              { id: 'laugh',         icon: 'smile',        l: 'Made me laugh' },
              { id: 'listener',      icon: 'ear',          l: 'Great listener' },
              { id: 'vibes',         icon: 'sun',          l: 'Good vibes' },
              { id: 'safe',          icon: 'shield-check', l: 'Felt safe' },
              { id: 'curious',       icon: 'lightbulb',    l: 'Curious mind' },
              { id: 'easytalk',      icon: 'message-circle', l: 'Easy to talk to' },
              { id: 'seen',          icon: 'eye',          l: 'Made me feel seen' },
              { id: 'connection',    icon: 'sparkles',     l: 'Felt a connection' },
              { id: 'kind',          icon: 'gift',         l: 'Genuinely kind' },
              { id: 'energy',        icon: 'flame',        l: 'Great energy' },
              { id: 'easygoing',     icon: 'coffee',       l: 'Easygoing' },
              { id: 'romantic',      icon: 'heart',        l: 'Felt romantic' },
              { id: 'confident',     icon: 'star',         l: 'Confident' },
            ].map(c => {
              const sel = charms.has(c.id);
              const iconColor = sel ? 'var(--liq-orange-500)' : (c.tint || 'var(--liq-fg)');
              return (
                <button key={c.id} onClick={() => setCharms(s => {
                  const n = new Set(s);
                  n.has(c.id) ? n.delete(c.id) : n.add(c.id);
                  return n;
                })} style={{
                  minHeight: 88, borderRadius: 16, padding: '12px 4px',
                  background: sel ? 'var(--su-grad-blush)' : '#fff',
                  border: `1.5px solid ${sel ? 'var(--liq-orange-500)' : 'var(--liq-border)'}`,
                  display: 'flex', flexDirection: 'column', alignItems: 'center', justifyContent: 'center', gap: 8,
                  color: sel ? 'var(--liq-orange-500)' : 'var(--liq-fg)',
                  transition: 'border-color 160ms, background 160ms',
                }}>
                  <Icon name={c.icon} size={22} stroke={2} style={{ color: iconColor, flex: 'none' }}/>
                  <span style={{ fontSize: 11, fontWeight: 700, lineHeight: 1.15, textAlign: 'center', textWrap: 'balance' }}>{c.l}</span>
                </button>
              );
            })}
          </div>
        </div>
        )}
        </>)}

        {claimed && (
          <div>
            <label htmlFor="su-your-side" style={{ ...suFollowLabel, marginBottom: 4 }}>Tell us your side</label>
            <div style={{ fontSize: 12, color: 'var(--liq-fg-subtle)', marginBottom: 10 }}>Optional. Leonie won't see this.</div>
            <textarea id="su-your-side" rows={4} value={yourSide} onChange={e => setYourSide(e.target.value)}
              placeholder="What happened from your side?"
              style={{ ...suFollowInput, border: '1.5px solid var(--liq-border)', resize: 'none' }}/>
          </div>
        )}

        <WhatHappensNext name="Leonie" kase={whatHappensCase({ claimedNoShow, claimedDiscomfort, youTime, sheTime, vibe })}/>

        <div>
          {sendError && complete && <EndErrorBox text="Couldn't send your review. Check your connection and try again."/>}
          <Button variant="sunset" size="lg" fullWidth disabled={!complete}>Send review</Button>
        </div>
        {!complete && (
          <div style={{ fontSize: 12, color: 'var(--liq-fg-subtle)', textAlign: 'center', lineHeight: 1.4, textWrap: 'pretty' }}>
            Answer every question above to send your review.
          </div>
        )}

        {/* Bottom spacer so the sticky TabBar doesn't cover the last action */}
        <div style={{ height: 80 }}/>
      </div>

      {/* TabBar — Search and Instant stay locked until the rating is in,
          mirroring the Match screen's active-date state. No tab is
          highlighted because rating is a transient post-date step. */}
      <TabBar
        active={null}
        disabled={['search', 'likes', 'instant']}
        disabledHint="Search reopens after your review and your Show-up Rate."
      />
    </Phone>
  );
}

Object.assign(window, { RatingSegment, ScreenRating });
