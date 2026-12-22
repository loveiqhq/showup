/*
 * Renders the Date 03 addendum 1's three surfaces from Philipp's references in Chrome and measures them, for compare.py
 * (SHOWUP-216): the I'm here error sheet in kind 'approx' (both secondaries), the {name}-is-here card after meet + 30
 * (the hereClosed branch of CoordinateModule), and the location step's benefit rows 3 and 4.
 *
 * Usage:
 *   PLAYWRIGHT_DIR=<node_modules holding playwright> node render_reference.js <design_handoff_dir> <work_dir> <out_dir>
 *
 * Harness of audit/pixel-212 (native 2x scale, content boxes, line counts) with 211's page for the I'm here reference and
 * its sheet part finders. Changes from 212: the location reference is loaded too; a text may be an element that holds
 * a nested block (the location row's title holds its sub-line), so an element takes only its own text nodes, the text
 * nodes inside an inline child included, and a block with block children is measured over its own lines.
 *
 * Writes, per case: <out_dir>/reference-<case>.png (the whole stage, 2 px per CSS px) and one reference.json.
 */
const http = require('http');
const fs = require('fs');
const path = require('path');
const { chromium } = require(path.join(process.env.PLAYWRIGHT_DIR || '', 'playwright'));

const [design, work, out] = process.argv.slice(2).map((p) => path.resolve(p));
fs.mkdirSync(work, { recursive: true });
fs.mkdirSync(out, { recursive: true });

// ── the page: the kit's tokens, its shared components, and the references the Date screen consumes ──
for (const rel of ['tokens/colors_and_type.css', 'components/shared.jsx', 'date/screen-imhere-reference.jsx',
                   'profile/screen-location-reference.jsx']) {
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
/* The kit's own page environment (designs/*.html): sans on the body, border-box, the button reset. The stage is the Date
   screen's cream, which every card is drawn over. */
html,body{margin:0;background:#FFFBF7}
.su-app{font-family:var(--liq-font-sans);color:var(--liq-fg);-webkit-font-smoothing:antialiased;text-rendering:optimizeLegibility}
.su-app *{box-sizing:border-box}
.su-app button{font-family:inherit;border:none;background:none;padding:0;cursor:pointer;color:inherit}
/* Motion is compared by reading, not by pixels: the pulse ring is a keyframe animation the kit's standalone page defines
   and this page does not. Android draws the frame with animations off, where there is no ring either. */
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
<script type="text/babel" src="screen-location-reference.jsx" data-presets="react"></script>
</body></html>`, 'utf8');

// ── the cases ────────────────────────────────────────────────────────────────────────────────────────────────────
// SAFETY: the strings below are this script's own source, handed into the page and `eval`ed there because Playwright
// passes data, not functions, into a page. Nothing from outside the repository is ever evaluated. The page itself is a
// throwaway local render (a loopback server, closed after the run) loading pinned React / Babel versions from unpkg,
// exactly as pixel-201's and pixel-211's harnesses do.
// Each CDN script carries a sha384 SRI hash of its exact pinned file plus crossorigin, so a swapped file is refused, not run.
//
// render: the element, built in the page. stage: its size (w, h). origin: the surface boxes are measured from. parts:
// named elements, found from the origin. ModalShell is position:absolute, inset 0, inside the stage.
const sheetParts = `(o) => {
  const q = (f) => [...o.querySelectorAll('*')].find(f);
  const btn = (f) => [...o.querySelectorAll('button')].find(f);
  const cs = (e) => getComputedStyle(e);
  return {
    circle: q((e) => cs(e).width === '80px' && cs(e).height === '80px'),
    primary: btn((e) => cs(e).backgroundImage.includes('gradient')),
    secondary: btn((e) => cs(e).minHeight === '50px'),
    quiet: btn((e) => cs(e).minHeight === '44px' && cs(e).backgroundImage === 'none'),
  };
}`;
const SHEET = (props) => ({ w: 375, h: 812, render: `React.createElement(ImHereErrorSheet, ${props})`,
  origin: `(s) => [...s.querySelectorAll('div')].find((e) => getComputedStyle(e).maxHeight === '88%')`,
  parts: `(o) => Object.assign({ panel: o }, (${sheetParts})(o))` });
// A title's own lines: its box is its text node's lines x the line height (the sub-line is a block inside the same div).
const TITLE = `(e) => { const r = e.getBoundingClientRect(), t = document.createRange(); t.selectNodeContents(e.firstChild);
  const lines = new Set([...t.getClientRects()].filter((c) => c.width).map((c) => Math.round(c.top))).size;
  return { getBoundingClientRect: () => ({ x: r.x, y: r.y, width: r.width, height: lines * parseFloat(getComputedStyle(e).lineHeight) }) }; }`;
const CASES = {
  // A (kind approx): Show your code instead (Leonie not here yet) and Scan Leonie's code (partnerHere).
  'sheet-approx': Object.assign(SHEET(`{kind: 'approx'}`)),
  'sheet-approx-partner': Object.assign(SHEET(`{kind: 'approx', partnerHere: true}`)),
  // B: the {name}-is-here card after meet + 30, the viewer not here.
  'card-B': { w: 343, h: 330, render: `React.createElement(CoordinateModule, {open: true, unread: {arrival: true, time: '18:58'}, youHere: false, hereClosed: true})`,
    origin: `(s) => s.firstElementChild`,
    parts: `(o) => { const b = o.querySelectorAll('button'); return { card: o, rail: o.firstElementChild, line: o.querySelector('p'), scan: b[0], open: b[1] }; }` },
  // C: rows 3 and 4 of the location step's benefits, in its column (28 gutters on 390: 334 wide), gap 14, the fourth row
  // appended as the ticket states (the reference's list has three). The origin is row 3's text block.
  'loc-rows': { w: 334, h: 200,
    render: `React.createElement('div', {style: {display: 'flex', flexDirection: 'column', gap: 14, width: 334}},
      React.createElement(LocationBenefitRow, {icon: 'navigation', title: 'Walking directions on the day'}),
      React.createElement(LocationBenefitRow, {icon: 'shield-check', title: "Tap I'm here at the meeting point", sub: "Keep Precise on — you'll need it to tap I'm here at your date."}))`,
    origin: `(s) => s.firstElementChild.children[0].children[1]`,
    parts: `(o) => { const rows = o.parentElement.parentElement.children, t = ${TITLE};
      return { pip3: rows[0].firstElementChild, title3: t(o), pip4: rows[1].firstElementChild, title4: t(rows[1].children[1]),
               sub4: rows[1].children[1].querySelector('div') }; }`,
    scope: `(s) => s.firstElementChild` },
};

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
  const assets = new Set(['index.html', 'colors_and_type.css', 'shared.jsx', 'deps.jsx',
                          'screen-imhere-reference.jsx', 'screen-location-reference.jsx']);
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
  // A NATIVE 2x display, not Playwright's emulated deviceScaleFactor: under emulation Chrome lays a 1.5px border out as 1px
  // (pixel-211's note), so every card and pill the Date screen draws with a declared 1.5 border measured 1 dp short on each
  // side and the audit would have held Android to a border the designer did not draw. With the browser forced to a 2x scale
  // (as on the phone) a 1.5px border is 1.5. The window is big enough that no stage is clipped by it.
  const browser = await chromium.launch({ channel: 'chrome', args: ['--force-device-scale-factor=2', '--window-size=900,1400'] });
  const result = { chrome: browser.version() };
  for (const [name, c] of Object.entries(CASES)) {
    const page = await (await browser.newContext({ viewport: null })).newPage();
    const errors = [];
    page.on('pageerror', (e) => errors.push(e.message)); page.on('console', (m) => { if (m.type() === 'error') console.log('console:', m.text().slice(0, 400)); });
    await page.goto(url);
    await page.waitForFunction('window.ImHereErrorSheet !== undefined && window.ModalShell !== undefined && window.LocationBenefitRow !== undefined', null, { timeout: 60000 });
    await page.evaluate(({w, h, render}) => {
      const stage = document.getElementById('stage');
      stage.style.width = w + 'px'; stage.style.height = h + 'px';
      ReactDOM.createRoot(stage).render(eval(render));
    }, { w: c.w, h: c.h, render: c.render });
    await page.waitForFunction('document.getElementById("stage").firstElementChild !== null');
    for (const f of ['700 26px Lora', 'italic 700 26px Lora', '400 15px Manrope', '600 14px Manrope', '700 15px Manrope', '800 15px Manrope', '500 12.5px Manrope', '600 13px Manrope', '400 13.5px Manrope', '700 17px Lora']) {
      await page.evaluate((spec) => document.fonts.load(spec), f);
    }
    await page.evaluate(() => document.fonts.ready);
    const fonts = await page.evaluate(() => ['700 26px Lora', 'italic 700 26px Lora', '400 15px Manrope', '800 15px Manrope'].every((f) => document.fonts.check(f)));
    if (!fonts) throw new Error(`${name}: fonts did not load`);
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
