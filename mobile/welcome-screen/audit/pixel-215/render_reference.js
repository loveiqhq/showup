/*
 * Renders Date 11's outcome frames J, K and L (SHOWUP-215) -- the chat frames A to I are compared by eye against the spec sheet. Derived from pixel-217: Date 08's five frames from Philipp's reference in Chrome and measures them, for compare.py (SHOWUP-217): A
 * `ScreenNotConfirmedEnded`, B `ScreenEndedDidntFind`, C `ScreenConfirmedByPartner via="yes"`, D `via="guard"`, E
 * `ScreenDateEndedDiscomfort`, each 390 x 844, in the variant the reference draws (flow 10 shipped: `Proceed to review`, the
 * review rows), and C, D and E again in the variant that ships until flow 10 (`Find your next date`, the one row
 * `Search is open again.`), composed the way the ticket's last line says from the reference's own `ProofOutcome`.
 *
 * Usage:
 *   PLAYWRIGHT_DIR=<node_modules holding playwright> node render_reference.js <design_handoff_dir> <work_dir> <out_dir>
 *
 * Harness of audit/pixel-216, pointed at full screens. Boxes are measured from the screen's scroll area (the element under
 * the 54 status bar and above the 28 home indicator: 390 x 762), which is what Android's probe draws in. The reference's
 * `ReviewCTA` (E's button) is not defined in any file of the handoff: `harness.jsx` defines it as the same sunset `lg` full-width
 * `Button` every other frame's CTA is, with the label the variant asks for. Writes, per case, <out_dir>/reference-<case>.png
 * (2 px per CSS px) and one reference.json.
 */
const http = require('http');
const fs = require('fs');
const path = require('path');
const { chromium } = require(path.join(process.env.PLAYWRIGHT_DIR || '', 'playwright'));

const [design, work, out] = process.argv.slice(2).map((p) => path.resolve(p));
fs.mkdirSync(work, { recursive: true });
fs.mkdirSync(out, { recursive: true });

/** The source of one top-level declaration (`function X(`, `const X = `), cut by matching its brackets (pixel-216's). */
function extract(src, start) {
  const at = src.indexOf(start);
  if (at < 0) throw new Error(`not found: ${start}`);
  let i = start.startsWith('function') ? src.indexOf(')', src.indexOf('(', at)) : at + start.length - 1;
  while (src[i] !== '{' && src[i] !== '[') i++;
  const open = src[i], close = open === '{' ? '}' : ']';
  let depth = 0, quote = null;
  for (; i < src.length; i++) {
    const c = src[i];
    if (quote) { if (c === '\\') i++; else if (c === quote) quote = null; continue; }
    if (c === '"' || c === "'" || c === '`') { quote = c; continue; }
    if (c === open || c === '{' || c === '[') depth++;
    else if (c === close || c === '}' || c === ']') { depth--; if (depth === 0) break; }
  }
  return src.slice(at, i + 1) + (start.startsWith('const') ? ';' : '');
}

const FILES = ['tokens/colors_and_type.css', 'components/shared.jsx', 'date/screen-imhere-reference.jsx',
               'date/screen-cancel-my-date-reference.jsx', 'date/screen-call-off-reference.jsx', 'date/screen-change-update-reference.jsx'];
for (const rel of FILES) fs.copyFileSync(path.join(design, rel), path.join(work, path.basename(rel)));

// ReviewCTA is E's button and is not defined anywhere in the handoff. SHIPPED is set per case before the render.
// The call-off reference leans on four pieces that live in other references: lifted verbatim, so their own top-level names cannot collide.
const searchRef = fs.readFileSync(path.join(design, 'search/screen-search-profile-reference.jsx'), 'utf8');
const chatRef = fs.readFileSync(path.join(design, 'date/screen-chat-reference.jsx'), 'utf8');
// CancelGuide is cut at its closing column-0 brace: an apostrophe in its text (`there's`) opens a string for `extract`.
const chatUpdateRef = fs.readFileSync(path.join(design, 'date/screen-chat-update-reference.jsx'), 'utf8');
const endRef = fs.readFileSync(path.join(design, 'date/screen-end-report-reference.jsx'), 'utf8');
fs.writeFileSync(path.join(work, 'deps.jsx'), [
  extract(searchRef, 'function ModalShell('), extract(chatRef, 'const REASON_TONES = {'), extract(chatRef, 'function SystemLine('),
  extract(endRef, 'function EndErrorBox('), extract(chatRef, 'function revealInThread('), chatUpdateRef.match(/function CancelGuide\([\s\S]*?\n\}/)[0],
  'Object.assign(window, { ModalShell, REASON_TONES, SystemLine, EndErrorBox, CancelGuide });',
].join('\n\n'), 'utf8');
fs.writeFileSync(path.join(work, 'harness.jsx'), `Object.assign(window, {});`, 'utf8');

fs.writeFileSync(path.join(work, 'index.html'), `<!doctype html><html><head><meta charset="utf-8">
<link rel="stylesheet" href="colors_and_type.css">
<style>
html,body{margin:0;background:#FFFBF7}
.su-app{font-family:var(--liq-font-sans);color:var(--liq-fg);-webkit-font-smoothing:antialiased;text-rendering:optimizeLegibility}
.su-app *{box-sizing:border-box}
.su-app button{font-family:inherit;border:none;background:none;padding:0;cursor:pointer;color:inherit}
#stage{position:relative;overflow:hidden;background:var(--liq-bg)}
</style>
<script src="https://unpkg.com/react@18.3.1/umd/react.development.js" integrity="sha384-hD6/rw4ppMLGNu3tX5cjIb+uRZ7UkRJ6BPkLpg4hAu/6onKUg4lLsHAs9EBPT82L" crossorigin="anonymous"></script>
<script src="https://unpkg.com/react-dom@18.3.1/umd/react-dom.development.js" integrity="sha384-u6aeetuaXnQ38mYT8rp6sbXaQe3NL9t+IBXmnYxwkUI2Hw4bsp2Wvmx4yRQF1uAm" crossorigin="anonymous"></script>
<script src="https://unpkg.com/@babel/standalone@7.26.4/babel.min.js" integrity="sha384-x/ilTFv/u/eu6YSmkFDZl5V5Mm/pkxxcVv2cVJOrr1J0rvILhMvRBCy6yA75wYBj" crossorigin="anonymous"></script>
</head><body><div id="stage" class="su-app"></div>
<script type="text/babel" src="shared.jsx" data-presets="react"></script>
<script type="text/babel" src="deps.jsx" data-presets="react"></script>
<script type="text/babel" src="screen-imhere-reference.jsx" data-presets="react"></script>
<script type="text/babel" src="screen-cancel-my-date-reference.jsx" data-presets="react"></script>
<script type="text/babel" src="screen-call-off-reference.jsx" data-presets="react"></script>
<script type="text/babel" src="screen-change-update-reference.jsx" data-presets="react"></script>
<script type="text/babel" src="harness.jsx" data-presets="react"></script>
</body></html>`, 'utf8');

// SAFETY: as pixel-216's. The strings below are this script's own source, handed into a throwaway local page and `eval`ed there;
// nothing from outside the repository is evaluated. The CDN scripts carry SRI hashes of their exact pinned files.
//
// origin: the screen's scroll area (the .su-noscroll column). parts: named elements found from it.
const PARTS = `(o) => {
  const hero = o.children[0], rows = o.children[1], out = { hero, badge: hero.firstElementChild.lastElementChild, rows };
  [...rows.children].forEach((r, i) => { out['row' + i] = r; out['tile' + i] = r.firstElementChild; });
  if (o.children.length === 5) out.extra = o.children[2];
  out.cta = o.lastElementChild.querySelector('button');
  return out;
}`;
const CASES = {};
const add = (name, render, shipped) => { CASES[name] = { render, shipped: !!shipped, w: 390, h: 844,
  origin: `(s) => s.querySelector('.su-noscroll')`, parts: PARTS }; };
add('J', `React.createElement(ScreenCalledOffTogether, {name: 'Leonie'})`);
add('K', `React.createElement(ScreenCalledOffTogether, {name: 'Leonie', youHere: true, matchAgain: 'yes'})`);
add('L', `React.createElement(ScreenCallOffExpired, {name: 'Leonie'})`);

// Components, at the chat thread's 358 (390 less its 16 gutters). The origin is the card itself; buttons in DOM order.
for (const mode of ['offer', 'waiting', 'received', 'declined', 'kept']) {
  CASES['card-' + mode] = { shipped: false, w: 358, h: 240,
    render: `React.createElement('div', {style: {width: 358, display: 'flow-root'}}, React.createElement(CallOffCard, {mode: '${mode}', name: 'Leonie'}))`,
    // The kept line's own 2 px margin is inside the origin (flow-root stops it collapsing out), as Android's 2 dp padding is.
    origin: `(s) => s.firstElementChild${mode === 'kept' ? '' : '.firstElementChild'}`,
    parts: `(o) => { const b = o.querySelectorAll('button'); return '${mode}' === 'kept' ? {} : { card: o, primary: b[0], secondary: b[1] }; }` };
}
// The sheet's content (padding 14 22 24, gap 14) inside the reference's ModalShell, on a 390 x 844 stage, calm and failed (H).
const SHEET = (err) => ({ shipped: false, w: 390, h: 844,
  render: `React.createElement(CallOffCancelSheet, {name: 'Leonie', error: ${err}})`,
  origin: `(s) => [...s.querySelectorAll('div')].find((e) => getComputedStyle(e).paddingLeft === '22px' && getComputedStyle(e).rowGap === '14px')`,
  parts: `(o) => { const b = [...o.querySelectorAll('button')]; const alert = o.querySelector('[role=alert]');
    return { keep: b[0], confirm: b[1], error: alert }; }` });
CASES['sheet-G'] = SHEET(false);
CASES['sheet-H'] = SHEET(true);

// SHOWUP-220 and 221, at the chat thread's 362 (390 less its 14 gutters): the suggestion card in every state the update adds or
// rewords, the two guides, the thread's new lines, and the picker (A, K) on the whole 390 x 844.
const MSG = (mine, time, status, extra = '') => `{time: '${time}', bindTime: '19:00', bindPlace: 'Cafe Krone', suggestion: {kind: 'time', value: '19:30', was: '19:00', status: '${status}'}${extra}}`;
const PIECE = (el, parts) => ({ shipped: false, w: 362, h: 320, render: `React.createElement('div', {style: {width: 362, display: 'flow-root', background: '#fff'}}, ${el})`,
  origin: `(s) => s.firstElementChild`, parts: parts || `(o) => ({})` });
const CHANGE_CARD = (mine, msg, buttons) => PIECE(`React.createElement(ChangeSuggestionCard, {msg: ${msg}, mine: ${mine}, name: 'Leonie'})`,
  `(o) => { const b = o.querySelectorAll('button'); return ${buttons ? "{ card: o.firstElementChild.firstElementChild, counter: b[0], agree: b[1] }" : "{ card: o.firstElementChild.firstElementChild }"}; }`);
CASES['change-received'] = CHANGE_CARD(false, MSG(false, '17:38', 'pending'), true);
CASES['change-agree-failed'] = CHANGE_CARD(false, MSG(false, '17:38', 'pending', ', agreeError: true'), true);
CASES['change-sent'] = CHANGE_CARD(true, MSG(true, '17:41', 'pending'));
CASES['change-you-kept'] = CHANGE_CARD(false, MSG(false, '17:38', 'kept'));
CASES['change-they-kept'] = CHANGE_CARD(true, MSG(true, '17:41', 'kept'));
CASES['change-expired'] = CHANGE_CARD(true, MSG(true, '17:41', 'expired'));
CASES['change-retired'] = CHANGE_CARD(false, `{time: '16:58', bindTime: '19:00', bindPlace: 'Cafe Krone', suggestion: {kind: 'place', value: CHANGE_PLACES[0], was: CHANGE_ORIGINAL.place, status: 'retired'}}`);
for (const open of [true, false]) {
  CASES['guide-' + (open ? 'open' : 'closed')] = PIECE(`React.createElement(CancelGuide, {name: 'Leonie', changeOpen: ${open}})`,
    `(o) => ({ guide: o.firstElementChild, gotit: o.querySelector('button') })`);
}
for (const [name, text] of [['kept', 'You kept 19:00.'], ['they-kept', 'Leonie kept 19:00.'], ['expired', 'No answer by 18:15 \u2014 19:00 stays.'],
  ['opened', "Messaging opened at 17:30 \u2014 answer Leonie's suggestion here or on the main screen."],
  ['retired', 'Place changes are no longer possible, so Cafe Krone stays.']]) {
  CASES['line-' + name] = PIECE(`React.createElement(SystemLine, {icon: 'clock'}, ${JSON.stringify(text)})`);
}
const PICKER = (err) => ({ shipped: false, w: 390, h: 844, render: `React.createElement(TimeChangeSheet, {name: 'Leonie', initial: '19:30', sendError: ${err}})`,
  origin: `(s) => s.firstElementChild`,
  parts: `(o) => { const f = o.lastElementChild, b = f.querySelectorAll('button'); return { footer: f, primary: b[0], cancel: b[1] }; }` });
CASES['picker-A'] = PICKER(false);
CASES['picker-K'] = PICKER(true);

// ── measuring, in the page ───────────────────────────────────────────────────────────────────────────────────────
const MEASURE = `({originSrc, partsSrc, groundSrc, scopeSrc}) => {
  const stage = document.getElementById('stage');
  const origin = eval(originSrc)(stage);
  const o = origin.getBoundingClientRect(), s = stage.getBoundingClientRect();
  const rel = (r) => ({x: r.x - o.x, y: r.y - o.y, w: r.width, h: r.height});
  const parts = {};
  for (const [k, e] of Object.entries(eval(partsSrc)(origin))) if (e) parts[k] = rel(e.getBoundingClientRect());
  const ground = groundSrc ? rel(eval(groundSrc)(stage).getBoundingClientRect()) : null;
  // First baseline: a zero-height inline-block at the first text, inside a wrapper span so that in a flex container
  // (a button) it shares the text's anonymous item's line rather than becoming a flex item of its own.
  const baseline = (t) => {
    const wrap = document.createElement('span'), probe = document.createElement('span');
    probe.style.cssText = 'display:inline-block;width:0;height:0;vertical-align:baseline';
    t.parentNode.insertBefore(wrap, t); wrap.appendChild(probe); wrap.appendChild(t);
    const y = probe.getBoundingClientRect().y - o.y;
    wrap.parentNode.insertBefore(t, wrap); wrap.remove();
    return y;
  };
  const texts = [], taken = new Set();
  const scope = scopeSrc ? eval(scopeSrc)(stage) : origin;
  // An element takes its OWN text: its direct text nodes and those inside its inline children, not the text of a block
  // it holds (the location row's title holds its sub-line). A text node is read once, by the nearest such element.
  const consumed = new Set();
  const ownNodes = (el) => {
    const out = [], walk = (n) => {
      for (const c of n.childNodes) {
        if (c.nodeType === 3) { if (c.textContent.length && !consumed.has(c)) out.push(c); }
        else if (c.nodeType === 1 && c.tagName !== 'svg' && !c.closest('svg') && getComputedStyle(c).display === 'inline') walk(c);
      }
    };
    walk(el); return out;
  };
  for (const el of [scope, ...scope.querySelectorAll('*')]) {
    if (el.closest('svg')) continue;
    const nodes = ownNodes(el);
    if (!nodes.some((n) => n.textContent.trim())) continue;
    nodes.forEach((n) => consumed.add(n));
    let text = nodes.map((x) => x.textContent).join('').replace(/\\s+/g, ' ').trim();
    const cs = getComputedStyle(el);
    if (cs.textTransform === 'uppercase') text = text.toUpperCase();
    let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
    const tops = new Set();
    for (const t of nodes) {
      const r = document.createRange(); r.selectNodeContents(t);
      for (const c of r.getClientRects()) { if (!c.width) continue; tops.add(Math.round(c.top)); x0 = Math.min(x0, c.left); y0 = Math.min(y0, c.top); x1 = Math.max(x1, c.right); y1 = Math.max(y1, c.bottom); }
    }
    const first = nodes.find((x) => x.textContent.trim());
    const block = cs.display === 'block' && el.tagName !== 'BUTTON' && [...el.children].every((c) => ['inline', 'block'].includes(getComputedStyle(c).display));
    const nested = [...el.children].some((c) => getComputedStyle(c).display === 'block');
    // Anchored: the run's left edge does not depend on its width. Widened by 1 px a glyph, a left-aligned run keeps its
    // left; a centred one, a right-aligned one, or one in a box centred on its content moves.
    const left = () => Math.min(...nodes.flatMap((t) => { const r = document.createRange(); r.selectNodeContents(t); return [...r.getClientRects()].filter((c) => c.width).map((c) => c.left); }));
    const before = left(), spacing = el.style.letterSpacing;
    el.style.letterSpacing = (parseFloat(cs.letterSpacing) || 0) + 1 + 'px';
    const anchored = Math.abs(left() - before) < 0.01;
    el.style.letterSpacing = spacing;
    const er = el.getBoundingClientRect(), px = (v) => parseFloat(v) || 0;
    const content = block ? {x: er.x + px(cs.borderLeftWidth) + px(cs.paddingLeft), y: er.y + px(cs.borderTopWidth) + px(cs.paddingTop),
      width: er.width - px(cs.borderLeftWidth) - px(cs.paddingLeft) - px(cs.borderRightWidth) - px(cs.paddingRight),
      height: nested ? tops.size * parseFloat(cs.lineHeight) : er.height - px(cs.borderTopWidth) - px(cs.paddingTop) - px(cs.borderBottomWidth) - px(cs.paddingBottom)} : er;
    texts.push({text, glyph: {x: x0 - o.x, y: y0 - o.y, w: x1 - x0, h: y1 - y0}, box: rel(content), block, lines: tops.size, anchored, baseline: baseline(first)});
  }
  return {stage: {w: s.width, h: s.height}, origin: {x: o.x - s.x, y: o.y - s.y, w: o.width, h: o.height}, ground, parts, texts};
}`;

(async () => {
  const assets = new Set(['index.html', 'deps.jsx', 'colors_and_type.css', 'shared.jsx', 'harness.jsx', 'screen-imhere-reference.jsx',
                          'screen-cancel-my-date-reference.jsx', 'screen-call-off-reference.jsx', 'screen-change-update-reference.jsx']);
  const server = http.createServer((req, res) => {
    const name = req.url.split('?')[0].slice(1) || 'index.html';
    if (name === 'favicon.ico') { res.writeHead(204); res.end(); return; }
    if (!assets.has(name)) { res.writeHead(404); res.end(); return; }
    const file = path.join(work, name);
    const type = { '.html': 'text/html', '.css': 'text/css', '.jsx': 'text/babel' }[path.extname(file)] || 'application/octet-stream';
    res.writeHead(200, { 'Content-Type': type + '; charset=utf-8' }); fs.createReadStream(file).pipe(res);
  }).listen(0, '127.0.0.1');
  await new Promise((r) => server.once('listening', r));
  const url = `http://127.0.0.1:${server.address().port}/index.html`;
  // A NATIVE 2x display (pixel-211's note): a declared 1.5 px border stays 1.5 and not 1.
  const browser = await chromium.launch({ channel: 'chrome', args: ['--force-device-scale-factor=2', '--window-size=900,1400'] });
  const result = { chrome: browser.version() };
  for (const [name, c] of Object.entries(CASES)) {
    const page = await (await browser.newContext({ viewport: null })).newPage();
    const errors = [];
    page.on('pageerror', (e) => errors.push(e.message)); page.on('console', (m) => { if (m.type() === 'error') console.log('console:', m.text().slice(0, 400)); });
    await page.goto(url);
    await page.waitForFunction('window.ProofOutcome !== undefined && window.ScreenCalledOffTogether !== undefined && window.CallOffCard !== undefined && window.ChangeSuggestionCard !== undefined && window.CancelGuide !== undefined', null, { timeout: 60000 });
    await page.evaluate(({w, h, render, shipped}) => {
      window.SHIPPED = shipped;
      const stage = document.getElementById('stage');
      stage.style.width = w + 'px'; stage.style.height = h + 'px';
      ReactDOM.createRoot(stage).render(eval(render));
    }, { w: c.w, h: c.h, render: c.render, shipped: c.shipped });
    await page.waitForFunction('document.getElementById("stage").firstElementChild !== null');
    for (const f of ['700 27px Lora', 'italic 700 27px Lora', '400 14px Manrope', '600 14px Manrope', '700 13.5px Manrope', '400 13.5px Manrope', '800 16px Manrope', '700 16px Manrope']) {
      await page.evaluate((spec) => document.fonts.load(spec), f);
    }
    await page.evaluate(() => document.fonts.ready);
    const fonts = await page.evaluate(() => ['700 27px Lora', 'italic 700 27px Lora', '400 14px Manrope', '700 13.5px Manrope'].every((f) => document.fonts.check(f)));
    if (!fonts) throw new Error(`${name}: fonts did not load`);
    await page.waitForTimeout(300);
    const data = await page.evaluate(`(${MEASURE})(${JSON.stringify({ originSrc: c.origin, partsSrc: c.parts, groundSrc: null, scopeSrc: null })})`);
    if (errors.length) throw new Error(`${name}: ${errors.join('; ')}`);
    result[name] = data;
    await page.screenshot({ path: path.join(out, `reference-${name}.png`), clip: { x: 0, y: 0, width: c.w, height: c.h } });
    await page.close();
    console.log(name, JSON.stringify(Object.fromEntries(Object.entries(data.parts).map(([k, b]) => [k, [b.x, b.y, b.w, b.h].map((v) => +v.toFixed(2))]))));
  }
  await browser.close();
  server.close();
  fs.writeFileSync(path.join(out, 'reference.json'), JSON.stringify(result, null, 1), 'utf8');
})().catch((e) => { console.error(e); process.exit(1); });
