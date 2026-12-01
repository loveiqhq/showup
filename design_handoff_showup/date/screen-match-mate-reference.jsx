// Date 10 · Match Mate — reference implementation (17 Nov 2026)
// Kit source: ui_kits/show-up/screens-date.jsx → MatchMateCard · artboard coord-announce-full
// Ticket: date/tickets/10-match-mate.md · Sheet: date/spec-sheets/10-match-mate.png
// Content: date/ice-breakers.json (seed) · date/ice-breakers.md (readable list)
//
// What matters:
// - MVP = Ice breakers only. No tabs, no Topics, no Quick games.
// - One question, one button "Next card". No Skip, no Back.
// - Mounted in Date 01's Match Mate slot (after How the date works, before
//   Cancel this date). Instant's live screen mounts the same component.
// - Height from content. The question keeps a 3-line minimum (86) so most
//   questions don't move what's below; a longer one grows the card.
// - No list (failed / empty) → render nothing. Never an empty card.
// Uses shared.jsx: Card, Button, Icon.

function MatchMateCard({ question, onNext, style }) {
  if (!question) return null;
  return (
    <Card style={{ padding: 16, ...style }}>
      <div style={{ fontSize: 11, fontWeight: 800, color: 'var(--liq-orange-500)', textTransform: 'uppercase', letterSpacing: 0.08 }}>Match Mate</div>
      <div style={{ fontFamily: 'var(--liq-font-serif)', fontWeight: 700, fontSize: 18, color: 'var(--liq-fg)', marginTop: 2 }}>Ice breakers</div>
      <div style={{ marginTop: 12, padding: 18, borderRadius: 16, background: 'var(--su-grad-blush)' }}>
        <p style={{
          fontFamily: 'var(--liq-font-serif)', fontStyle: 'italic', fontWeight: 500, fontSize: 22,
          lineHeight: 1.3, color: 'var(--liq-fg)', margin: 0, minHeight: 86, textWrap: 'pretty',
        }}>{question}</p>
        <div style={{ display: 'flex', marginTop: 16 }}>
          <Button size="md" variant="sunset" onClick={onNext} trailing={<Icon name="arrow-right" size={14} stroke={2.4}/>}>Next card</Button>
        </div>
      </div>
    </Card>
  );
}

// Order: shuffled per person, kept per date on the device, reshuffled after
// the last question (the one just shown is never first in the new round).
function useIceBreakerDeck(list, dateId) {
  const key = 'su.icebreakers.' + dateId;
  const shuffle = (ids, avoidFirst) => {
    const a = ids.slice();
    for (let i = a.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; }
    if (a.length > 1 && a[0] === avoidFirst) [a[0], a[1]] = [a[1], a[0]];
    return a;
  };
  const ids = (list || []).map(q => q.id);
  const saved = (() => { try { return JSON.parse(localStorage.getItem(key)); } catch (e) { return null; } })();
  const valid = saved && saved.order && saved.order.every(id => ids.includes(id)) && saved.order.length === ids.length;
  const [deck, setDeck] = React.useState(valid ? saved : { order: shuffle(ids), pos: 0 });
  React.useEffect(() => { localStorage.setItem(key, JSON.stringify(deck)); }, [deck]);
  const current = (list || []).find(q => q.id === deck.order[deck.pos]);
  const next = () => setDeck(d => d.pos + 1 < d.order.length ? { ...d, pos: d.pos + 1 } : { order: shuffle(ids, d.order[d.pos]), pos: 0 });
  return { current, next };
}

Object.assign(window, { MatchMateCard, useIceBreakerDeck });
