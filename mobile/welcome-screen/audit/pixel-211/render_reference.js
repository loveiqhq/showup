/*
 * Renders Philipp's I'm here reference (design_handoff_showup/date/screen-imhere-reference.jsx) in Chrome and
 * measures it, for compare.py (SHOWUP-211, Date 03).
 *
 * Usage:
 *   PLAYWRIGHT_DIR=<node_modules holding playwright> node render_reference.js <design_handoff_dir> <work_dir> <out_dir>
 *
 * The same tool pixel-201 used -- Playwright driving the locally installed Chrome (channel "chrome") at
 * deviceScaleFactor 2 -- from Node rather than Python: Python's playwright package is not installed on this machine,
 * the Node one is (an npx cache), and the browser, the page and the measurements are the same.
 *
 * Writes, per case: <out_dir>/reference-<case>.png (the whole stage, 2 px per CSS px) and one reference.json holding
 * for every case the stage size, the origin (the surface every box is measured from), the named part boxes, and every
 * text: its string (CSS text-transform applied), its glyph extent (the union of its text nodes' line boxes), its
 * element box, whether that element is a block of its own text, and its first baseline.
 *
 * The cases are the frames' surfaces, each alone on the Date screen's cream: the bar (A, B, C), the status bar (K, M),
 * every sheet docked in a 375 x 812 phone (D to J, L, Q and the Report entry), the scanner (O, P) and N's card (343
 * wide, the Date screen's column). 375 is the Date screen's width in the kit's frames that the spec sheet draws.
 */
const http = require('http');
const fs = require('fs');
const path = require('path');
const { chromium } = require(path.join(process.env.PLAYWRIGHT_DIR || '', 'playwright'));

const [design, work, out] = process.argv.slice(2).map((p) => path.resolve(p));
fs.mkdirSync(work, { recursive: true });
fs.mkdirSync(out, { recursive: true });

// ── the page: the kit's tokens, its shared components, and only the pieces the reference consumes from elsewhere ──
for (const rel of ['tokens/colors_and_type.css', 'components/shared.jsx', 'date/screen-imhere-reference.jsx']) {
  fs.copyFileSync(path.join(design, rel), path.join(work, path.basename(rel)));
}

/** The source of one top-level declaration (`function X(`, `const X = `), cut by matching its brackets. */
function extract(src, start) {
  const at = src.indexOf(start);
  if (at < 0) throw new Error(`not found: ${start}`);
  // A function's body starts at the first `{` after its parameter list's `)`; a const's at its first `{` or `[`.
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

// ModalShell is Search's (already built); CHAT_REASONS, reasonFor and REASON_TONES are Date 02's (the chat reference, screen-chat-reference.jsx since the handoff sync). Lifted verbatim, so
// the two other references' own top-level names cannot collide with shared.jsx's in the one page.
const search = fs.readFileSync(path.join(design, 'search/screen-search-profile-reference.jsx'), 'utf8');
const dateRef = fs.readFileSync(path.join(design, 'date/screen-chat-reference.jsx'), 'utf8');
fs.writeFileSync(path.join(work, 'deps.jsx'), [
  extract(search, 'function ModalShell('),
  extract(dateRef, 'const CHAT_REASONS = ['),
  extract(dateRef, 'function reasonFor('),
  extract(dateRef, 'const REASON_TONES = {'),
  'Object.assign(window, { ModalShell, CHAT_REASONS, reasonFor, REASON_TONES });',
].join('\n\n'), 'utf8');

fs.writeFileSync(path.join(work, 'index.html'), `<!doctype html><html><head><meta charset="utf-8">
<link rel="stylesheet" href="colors_and_type.css">
<style>
/* The kit's own page environment (designs/*.html), as pixel-201 found it must be: sans on the body, border-box, the
   button reset. The stage is the Date screen's cream, which every bar and card is drawn over. */
html,body{margin:0;background:#FFFBF7}
.su-app{font-family:var(--liq-font-sans);color:var(--liq-fg);-webkit-font-smoothing:antialiased;text-rendering:optimizeLegibility}
.su-app *{box-sizing:border-box}
.su-app button{font-family:inherit;border:none;background:none;padding:0;cursor:pointer;color:inherit}
/* Motion is compared by reading (R16), not by pixels: the pulse rings are keyframe animations the kit's standalone
   page defines and this page does not, so left in they would be a static 35 % disc over the circle. Android draws the
   frame with animations off, where there is no ring either. */
.su-pulse-ring{display:none!important}
#stage{position:relative;overflow:hidden;background:var(--liq-bg)}
</style>
<script src="https://unpkg.com/react@18.3.1/umd/react.development.js" integrity="sha384-hD6/rw4ppMLGNu3tX5cjIb+uRZ7UkRJ6BPkLpg4hAu/6onKUg4lLsHAs9EBPT82L" crossorigin="anonymous"></script>
<script src="https://unpkg.com/react-dom@18.3.1/umd/react-dom.development.js" integrity="sha384-u6aeetuaXnQ38mYT8rp6sbXaQe3NL9t+IBXmnYxwkUI2Hw4bsp2Wvmx4yRQF1uAm" crossorigin="anonymous"></script>
<script src="https://unpkg.com/@babel/standalone@7.26.4/babel.min.js" integrity="sha384-x/ilTFv/u/eu6YSmkFDZl5V5Mm/pkxxcVv2cVJOrr1J0rvILhMvRBCy6yA75wYBj" crossorigin="anonymous"></script>
</head><body><div id="stage" class="su-app"></div>
<script type="text/babel" src="shared.jsx" data-presets="react"></script>
<script type="text/babel" src="deps.jsx" data-presets="react"></script>
<script type="text/babel" src="screen-imhere-reference.jsx" data-presets="react"></script>
</body></html>`, 'utf8');

// ── the cases ────────────────────────────────────────────────────────────────────────────────────────────────────
// SAFETY: the strings below are this script's own source, handed into the page and `eval`ed there because Playwright
// passes data, not functions, into a page. Nothing from outside the repository is ever evaluated. The page itself is a
// throwaway local render (a loopback server, closed after the run) loading pinned React / Babel versions from unpkg,
// exactly as pixel-201's harness does.
// Each CDN script carries a sha384 SRI hash of its exact pinned file plus crossorigin, so a swapped file is refused, not run.
// render: the element, built in the page. stage: its size; the bar and the status bar sit at its foot, as in the
// footer slot. origin: the surface boxes are measured from. parts: named elements, found from the origin.
const FOOT = (el) => `React.createElement('div', {style: {position: 'absolute', left: 0, right: 0, bottom: 0}}, ${el})`;
const SHEET = (el) => el; // ModalShell is position:absolute, inset 0, inside the stage
const sheetParts = `(o) => {
  const q = (f) => [...o.querySelectorAll('*')].find(f);
  const btn = (f) => [...o.querySelectorAll('button')].find(f);
  const cs = (e) => getComputedStyle(e);
  return {
    circle: q((e) => cs(e).width === '80px' && cs(e).height === '80px'),
    primary: btn((e) => cs(e).backgroundImage.includes('gradient')),
    secondary: btn((e) => cs(e).minHeight === '50px'),
    quiet: btn((e) => cs(e).minHeight === '44px' && cs(e).backgroundImage === 'none'),
    codecard: q((e) => cs(e).borderTopLeftRadius === '22px' && e.querySelector('svg[role=img]')),
    code: o.querySelector('svg[role=img]'),
    pill: q((e) => cs(e).textTransform === 'uppercase' && cs(e).borderTopLeftRadius === '9999px'),
    icebreaker: q((e) => e.tagName === 'DIV' && cs(e).borderTopLeftRadius === '18px' && cs(e).backgroundImage.includes('gradient')),
  };
}`;
const CASES = {
  'bar-open': { w: 375, h: 240, render: FOOT(`React.createElement(ImHereBar, {when: 'open'})`), origin: `(s) => s.firstElementChild.firstElementChild`,
    parts: `(o) => ({ bar: o, tile: o.firstElementChild.firstElementChild, button: o.querySelector('button') })` },
  'bar-before': { w: 375, h: 240, render: FOOT(`React.createElement(ImHereBar, {when: 'before'})`), origin: `(s) => s.firstElementChild.firstElementChild`,
    parts: `(o) => ({ bar: o, tile: o.firstElementChild.firstElementChild, button: o.querySelector('button') })` },
  'bar-closed': { w: 375, h: 260, render: FOOT(`React.createElement(ImHereBar, {when: 'closed'})`), origin: `(s) => s.firstElementChild.firstElementChild`,
    parts: `(o) => ({ bar: o, tile: o.firstElementChild.firstElementChild, button: o.querySelector('button') })` },
  'status-k': { w: 375, h: 200, render: FOOT(`React.createElement(DateStatusBar, {onWrap() {}, onShowCode() {}})`), origin: `(s) => s.firstElementChild.firstElementChild`,
    parts: `(o) => { const b = o.querySelectorAll('button'); return { bar: o, tile: o.firstElementChild.firstElementChild, partner: b[0], end: b[1] }; }` },
  'status-m': { w: 375, h: 160, render: FOOT(`React.createElement(DateStatusBar, {onWrap() {}})`), origin: `(s) => s.firstElementChild.firstElementChild`,
    parts: `(o) => ({ bar: o, tile: o.firstElementChild.firstElementChild, end: o.querySelector('button') })` },
  'sheet-D': { w: 375, h: 812, render: SHEET(`React.createElement(ImHereLocatingSheet, {})`) },
  'sheet-E': { w: 375, h: 812, render: SHEET(`React.createElement(ImHereErrorSheet, {kind: 'nofix'})`) },
  'sheet-F': { w: 375, h: 812, render: SHEET(`React.createElement(ImHereErrorSheet, {kind: 'save'})`) },
  'sheet-G': { w: 375, h: 812, render: SHEET(`React.createElement(ImHereErrorSheet, {kind: 'far'})`) },
  'sheet-G-partner': { w: 375, h: 812, render: SHEET(`React.createElement(ImHereErrorSheet, {kind: 'far', partnerHere: true})`) },
  'sheet-H': { w: 375, h: 812, render: SHEET(`React.createElement(ImHereQrSheet, {confirmed: true})`) },
  'sheet-I': { w: 375, h: 812, render: SHEET(`React.createElement(ImHereQrSheet, {confirmed: false})`) },
  'sheet-L': { w: 375, h: 812, render: SHEET(`React.createElement(ImHereQrSheet, {confirmed: true, arrived: true})`) },
  'sheet-J': { w: 375, h: 812, render: SHEET(`React.createElement(PartnerHereGuard, {})`) },
  'sheet-Q': { w: 375, h: 812, render: SHEET(`React.createElement(BothHereSheet, {})`) },
  'sheet-first': { w: 375, h: 812, render: SHEET(`React.createElement(ImHereFirstSheet, {canTap: true})`) },
  'sheet-first-closed': { w: 375, h: 812, render: SHEET(`React.createElement(ImHereFirstSheet, {canTap: false})`) },
  // The scanner's own 54 is the mocked status bar ("Anchor to the safe-area insets"): the origin is under it, where the
  // app's scanner starts once the status-bar inset is taken.
  'scanner-O': { w: 375, h: 812, render: `React.createElement(ImHereScanner, {})`, origin: `(s) => s.firstElementChild.children[1]`,
    ground: `(s) => s.firstElementChild`, scope: `(s) => s.firstElementChild`,
    parts: `(o) => { const v = o.parentElement.querySelector('button[aria-label=Viewfinder]'); const spans = v.querySelectorAll('span');
      return { close: o.parentElement.querySelector('button[aria-label=Close]'), viewfinder: v, line: spans.length > 4 ? spans[4] : null }; }` },
  'scanner-P': { w: 375, h: 812, render: `React.createElement(ImHereScanner, {error: true})`, origin: `(s) => s.firstElementChild.children[1]`,
    ground: `(s) => s.firstElementChild`, scope: `(s) => s.firstElementChild`,
    parts: `(o) => { const p = o.parentElement; return { close: p.querySelector('button[aria-label=Close]'), viewfinder: p.querySelector('button[aria-label=Viewfinder]'),
      error: p.querySelector('[role=alert]'), retry: [...p.querySelectorAll('button')].find((e) => getComputedStyle(e).backgroundImage.includes('gradient')) }; }` },
  'card-N': { w: 343, h: 320, render: `React.createElement(CoordinateModule, {open: true, unread: {arrival: true, time: '18:52'}, youHere: false})`,
    origin: `(s) => s.firstElementChild`,
    parts: `(o) => { const b = o.querySelectorAll('button'); return { card: o, rail: o.firstElementChild, preview: o.children[1].children[1], imhere: b[0], scan: b[1] }; }` },
};
for (const [name, c] of Object.entries(CASES)) {
  if (name.startsWith('sheet-')) {
    c.origin = `(s) => [...s.querySelectorAll('div')].find((e) => getComputedStyle(e).maxHeight === '88%')`;
    c.parts = `(o) => Object.assign({ panel: o, grabber: o.firstElementChild.firstElementChild }, (${sheetParts})(o))`;
  }
}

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
  for (const el of [scope, ...scope.querySelectorAll('*')]) {
    if (el.closest('svg')) continue;
    if (![...el.childNodes].some((n) => n.nodeType === 3 && n.textContent.trim())) continue;
    let a = el.parentElement, inside = false;
    while (a) { if (taken.has(a)) { inside = true; break; } a = a.parentElement; }
    if (inside) continue;
    taken.add(el);
    const tw = document.createTreeWalker(el, NodeFilter.SHOW_TEXT), nodes = [];
    let n; while ((n = tw.nextNode())) if (!n.parentElement.closest('svg') && n.textContent.length) nodes.push(n);
    let text = nodes.map((x) => x.textContent).join('').replace(/\\s+/g, ' ').trim();
    const cs = getComputedStyle(el);
    if (cs.textTransform === 'uppercase') text = text.toUpperCase();
    let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
    for (const t of nodes) {
      const r = document.createRange(); r.selectNodeContents(t);
      for (const c of r.getClientRects()) { if (!c.width) continue; x0 = Math.min(x0, c.left); y0 = Math.min(y0, c.top); x1 = Math.max(x1, c.right); y1 = Math.max(y1, c.bottom); }
    }
    const first = nodes.find((x) => x.textContent.trim());
    const block = cs.display === 'block' && el.tagName !== 'BUTTON' && [...el.children].every((c) => getComputedStyle(c).display === 'inline');
    // Anchored: the run's left edge does not depend on its width. Widened by 1 px a glyph, a left-aligned run keeps its
    // left; a centred one, a right-aligned one, or one in a box centred on its content moves.
    const left = () => Math.min(...nodes.flatMap((t) => { const r = document.createRange(); r.selectNodeContents(t); return [...r.getClientRects()].filter((c) => c.width).map((c) => c.left); }));
    const before = left(), spacing = el.style.letterSpacing;
    el.style.letterSpacing = (parseFloat(cs.letterSpacing) || 0) + 1 + 'px';
    const anchored = Math.abs(left() - before) < 0.01;
    el.style.letterSpacing = spacing;
    texts.push({text, glyph: {x: x0 - o.x, y: y0 - o.y, w: x1 - x0, h: y1 - y0}, box: rel(el.getBoundingClientRect()), block, anchored, baseline: baseline(first)});
  }
  return {stage: {w: s.width, h: s.height}, origin: {x: o.x - s.x, y: o.y - s.y, w: o.width, h: o.height}, ground, parts, texts};
}`;

/** The ticket's copy rule, on the reference's straight apostrophes: every one typographic (’), as the app draws them. */
const TYPOGRAPHIC = `() => { const w = document.createTreeWalker(document.getElementById('stage'), NodeFilter.SHOW_TEXT); let n;
  while ((n = w.nextNode())) if (n.textContent.includes("'")) n.textContent = n.textContent.replace(/'/g, '\\u2019'); }`;

(async () => {
  const server = http.createServer((req, res) => {
    const file = path.join(work, decodeURIComponent(req.url.split('?')[0]).replace(/^\/+/, '') || 'index.html');
    if (!file.startsWith(work) || !fs.existsSync(file)) { res.writeHead(404); res.end(); return; }
    const type = { '.html': 'text/html', '.css': 'text/css', '.jsx': 'text/babel' }[path.extname(file)] || 'application/octet-stream';
    res.writeHead(200, { 'Content-Type': type + '; charset=utf-8' }); fs.createReadStream(file).pipe(res);
  }).listen(0, '127.0.0.1');
  await new Promise((r) => server.once('listening', r));
  const url = `http://127.0.0.1:${server.address().port}/index.html`;
  const browser = await chromium.launch({ channel: 'chrome' });
  const result = { chrome: browser.version() };
  for (const [name, c] of Object.entries(CASES)) {
    const page = await browser.newPage({ viewport: { width: c.w, height: c.h }, deviceScaleFactor: 2 });
    const errors = [];
    page.on('pageerror', (e) => errors.push(e.message));
    await page.goto(url);
    await page.waitForFunction('window.ImHereBar !== undefined && window.ModalShell !== undefined', null, { timeout: 60000 });
    await page.evaluate(({w, h, render}) => {
      const stage = document.getElementById('stage');
      stage.style.width = w + 'px'; stage.style.height = h + 'px';
      ReactDOM.createRoot(stage).render(eval(render));
    }, { w: c.w, h: c.h, render: c.render });
    await page.waitForFunction('document.getElementById("stage").firstElementChild !== null');
    for (const f of ['700 26px Lora', 'italic 700 26px Lora', '400 15px Manrope', '600 14px Manrope', '700 15px Manrope', '800 15px Manrope']) {
      await page.evaluate((spec) => document.fonts.load(spec), f);
    }
    await page.evaluate(() => document.fonts.ready);
    const fonts = await page.evaluate(() => ['700 26px Lora', 'italic 700 26px Lora', '400 15px Manrope', '800 15px Manrope'].every((f) => document.fonts.check(f)));
    if (!fonts) throw new Error(`${name}: fonts did not load`);
    await page.evaluate(`(${TYPOGRAPHIC})()`);
    await page.waitForTimeout(300);
    const data = await page.evaluate(`(${MEASURE})(${JSON.stringify({ originSrc: c.origin, partsSrc: c.parts, groundSrc: c.ground || null, scopeSrc: c.scope || null })})`);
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
