/*
 * Renders the Date 01 update's changed surfaces from Philipp's reference (design_handoff_showup/date/
 * screen-date-reference.jsx) in Chrome and measures them, for compare.py (SHOWUP-212, Date 01 update).
 *
 * Usage:
 *   PLAYWRIGHT_DIR=<node_modules holding playwright> node render_reference.js <design_handoff_dir> <work_dir> <out_dir>
 *
 * Harness copied from audit/pixel-211 (Playwright driving the locally installed Chrome, channel "chrome", at
 * deviceScaleFactor 2). Changes from 211: the page loads the Date screen's reference with the I'm here and Match Mate
 * references it consumes; a case may `extract` one element of the whole ScreenMatchCoord (the time + place card, the red
 * link, the quiet line are literals in the screen, not components); a block text's box is its CONTENT box (what Android's
 * line-box layer reports); the reference's straight apostrophes are left alone (compare.py normalises both sides).
 *
 * Writes, per case: <out_dir>/reference-<case>.png (the whole stage, 2 px per CSS px) and one reference.json holding
 * for every case the stage size, the origin (the surface every box is measured from), the named part boxes, and every
 * text: its string (CSS text-transform applied), its glyph extent (the union of its text nodes' line boxes), its
 * element box, whether that element is a block of its own text, and its first baseline.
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
                   'date/screen-match-mate-reference.jsx', 'date/screen-date-reference.jsx']) {
  fs.copyFileSync(path.join(design, rel), path.join(work, path.basename(rel)));
}

/** The source of one top-level declaration (`function X(`), cut by matching its brackets. */
function extract(src, start) {
  const at = src.indexOf(start);
  if (at < 0) throw new Error(`not found: ${start}`);
  let i = src.indexOf(')', src.indexOf('(', at));
  while (src[i] !== '{') i++;
  let depth = 0, quote = null;
  for (; i < src.length; i++) {
    const c = src[i];
    if (quote) { if (c === '\\') i++; else if (c === quote) quote = null; continue; }
    if (c === '"' || c === "'" || c === '`') { quote = c; continue; }
    if (c === '{') depth++;
    else if (c === '}') { depth--; if (depth === 0) break; }
  }
  return src.slice(at, i + 1);
}

// ModalShell is Search's (the I'm here reference consumes it); lifted verbatim so Search's other top-level names cannot
// collide with the kit's in the one page.
const search = fs.readFileSync(path.join(design, 'search/screen-search-profile-reference.jsx'), 'utf8');
// changeDeadline is Date 05's (the Date screen's BindingNote calls it; the reference file does not list it as a dependency).
const change = fs.readFileSync(path.join(design, 'date/screen-change-reference.jsx'), 'utf8');
fs.writeFileSync(path.join(work, 'deps.jsx'), [extract(search, 'function ModalShell('), extract(change, 'function changeDeadline('),
  'Object.assign(window, { ModalShell, changeDeadline });'].join('\n\n'), 'utf8');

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
#host{position:absolute;left:-9999px;top:0;width:390px}
</style>
<script src="https://unpkg.com/react@18.3.1/umd/react.development.js" integrity="sha384-hD6/rw4ppMLGNu3tX5cjIb+uRZ7UkRJ6BPkLpg4hAu/6onKUg4lLsHAs9EBPT82L" crossorigin="anonymous"></script>
<script src="https://unpkg.com/react-dom@18.3.1/umd/react-dom.development.js" integrity="sha384-u6aeetuaXnQ38mYT8rp6sbXaQe3NL9t+IBXmnYxwkUI2Hw4bsp2Wvmx4yRQF1uAm" crossorigin="anonymous"></script>
<script src="https://unpkg.com/@babel/standalone@7.26.4/babel.min.js" integrity="sha384-x/ilTFv/u/eu6YSmkFDZl5V5Mm/pkxxcVv2cVJOrr1J0rvILhMvRBCy6yA75wYBj" crossorigin="anonymous"></script>
</head><body><div id="stage" class="su-app"></div><div id="host" class="su-app"></div>
<script type="text/babel" src="shared.jsx" data-presets="react"></script>
<script type="text/babel" src="deps.jsx" data-presets="react"></script>
<script type="text/babel" src="screen-imhere-reference.jsx" data-presets="react"></script>
<script type="text/babel" src="screen-match-mate-reference.jsx" data-presets="react"></script>
<script type="text/babel" src="screen-date-reference.jsx" data-presets="react"></script>
</body></html>`, 'utf8');

// ── the cases ────────────────────────────────────────────────────────────────────────────────────────────────────
// SAFETY: the strings below are this script's own source, handed into the page and `eval`ed there because Playwright
// passes data, not functions, into a page. Nothing from outside the repository is ever evaluated. The page itself is a
// throwaway local render (a loopback server, closed after the run) loading pinned React / Babel versions from unpkg,
// exactly as pixel-201's and pixel-211's harnesses do.
// Each CDN script carries a sha384 SRI hash of its exact pinned file plus crossorigin, so a swapped file is refused, not run.
//
// render: the element, built in the page. A case with `extract` renders the WHOLE Date screen (ScreenMatchCoord, on the
// offscreen #host, 390 wide) and moves the one element it finds into the stage, a flex column 343 wide: the Date
// screen's column, whose children stretch as they do there. flex: false is for the pills, which shrink to their content.
// origin: the surface boxes are measured from. parts: named elements, found from the origin.
const SCREEN = (props) => `React.createElement(ScreenMatchCoord, ${props})`;
const byText = (tag, text) => `(h) => [...h.querySelectorAll('${tag}')].find((e) => e.textContent.trim().startsWith(${JSON.stringify(text)}))`;
// An element's content box (padding and border taken off) as a measurable part: the line a container's padding sets, which
// a centred or tightly filled run does not show. CONTENT is source text for the page, like every other part function.
const CONTENT = `(e) => { const cs = getComputedStyle(e), r = e.getBoundingClientRect(), px = (v) => parseFloat(v) || 0;
  const l = px(cs.borderLeftWidth) + px(cs.paddingLeft), t = px(cs.borderTopWidth) + px(cs.paddingTop);
  const w = r.width - l - px(cs.borderRightWidth) - px(cs.paddingRight), h = r.height - t - px(cs.borderBottomWidth) - px(cs.paddingBottom);
  return { getBoundingClientRect: () => ({ x: r.x + l, y: r.y + t, width: w, height: h }) }; }`;
// The quiet line: its 320 box (max-width, padding 10 28 0) and its text box inside the padding.
const QUIET_PARTS = `(o) => { const content = ${CONTENT}; return { line: o.firstElementChild, content: content(o.firstElementChild) }; }`;
const CASES = {
  // A: the locked card, with the change line and the one Change meet time pill.
  'coord-locked': { w: 343, h: 240, render: `React.createElement(CoordinateModule, {open: false})`,
    origin: `(s) => s.firstElementChild`, parts: `(o) => ({ card: o, pill: o.querySelector('button') })` },
  // The time + place card with Your meeting point: (the purple card, a literal in the screen, found by its fill).
  'timeplace': { w: 343, h: 260, render: SCREEN(`{checkInFlow: true}`),
    extract: `(h) => [...h.querySelectorAll('div')].find((e) => getComputedStyle(e).backgroundColor === 'rgb(232, 220, 245)' && e.textContent.includes('Meeting time:'))`,
    origin: `(s) => s.firstElementChild`, parts: `(o) => ({ card: o })` },
  // D: How the date works.
  'works': { w: 343, h: 340, render: `React.createElement(DateWorksCard, {})`, origin: `(s) => s.firstElementChild`, parts: `(o) => ({ card: o })` },
  // The show-up record pill: sm, xs and New.
  'showup-sm': { w: 343, h: 60, flex: false, render: `React.createElement(ShowUpCount, {count: 4, of: 5, size: 'sm'})`, origin: `(s) => s.firstElementChild`, parts: `(o) => ({ pill: o })` },
  'showup-xs': { w: 343, h: 60, flex: false, render: `React.createElement(ShowUpCount, {count: 4, of: 5, size: 'xs'})`, origin: `(s) => s.firstElementChild`, parts: `(o) => ({ pill: o })` },
  'showup-new': { w: 343, h: 60, flex: false, render: `React.createElement(ShowUpCount, {count: 0, of: 0, size: 'sm'})`, origin: `(s) => s.firstElementChild`, parts: `(o) => ({ pill: o })` },
  // The red link, in the screen's end-of-scroll slot (A's state).
  'cancel-link': { w: 343, h: 60, render: SCREEN(`{checkInFlow: true}`), extract: byText('button', 'Cancel my date'),
    origin: `(s) => s.firstElementChild`, parts: `(o) => ({ link: o })` },
  // H (a time of your own waiting, chat locked) and I (after I can't make it today): the quiet line. The surface is the
  // stage (the line is a 320 box centred in the column); only its text is compared.
  'quiet-H': { w: 343, h: 100, render: SCREEN(`{checkInFlow: true, earlyChange: true, change: {kind: 'time', value: '19:30', was: '19:00', status: 'pending', by: 'you'}}`),
    extract: byText('p', 'You suggested'), origin: `(s) => s`, parts: QUIET_PARTS },
  'quiet-I': { w: 343, h: 100, render: SCREEN(`{coordOpen: true, checkInFlow: true, cancelGone: 'calloff'}`),
    extract: byText('p', 'You told'), origin: `(s) => s`, parts: QUIET_PARTS },
  // J: the call-off card, in the sheet's own props.
  'calloff-J': { w: 343, h: 420, render: `React.createElement(CoordinateModule, {open: true, unread: {calloff: true, time: '17:39', deadline: '19:00'}})`,
    origin: `(s) => s.firstElementChild`,
    parts: `(o) => { const b = o.querySelectorAll('button'); const panel = o.children[1].children[1];
      return { card: o, rail: o.firstElementChild, panel, 'panel-content': panel.firstElementChild, keep: b[0], agree: b[1] }; }` },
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
    const tops = new Set();
    for (const t of nodes) {
      const r = document.createRange(); r.selectNodeContents(t);
      for (const c of r.getClientRects()) { if (!c.width) continue; tops.add(Math.round(c.top)); x0 = Math.min(x0, c.left); y0 = Math.min(y0, c.top); x1 = Math.max(x1, c.right); y1 = Math.max(y1, c.bottom); }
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
    const er = el.getBoundingClientRect(), px = (v) => parseFloat(v) || 0;
    const content = block ? {x: er.x + px(cs.borderLeftWidth) + px(cs.paddingLeft), y: er.y + px(cs.borderTopWidth) + px(cs.paddingTop),
      width: er.width - px(cs.borderLeftWidth) - px(cs.paddingLeft) - px(cs.borderRightWidth) - px(cs.paddingRight),
      height: er.height - px(cs.borderTopWidth) - px(cs.paddingTop) - px(cs.borderBottomWidth) - px(cs.paddingBottom)} : er;
    texts.push({text, glyph: {x: x0 - o.x, y: y0 - o.y, w: x1 - x0, h: y1 - y0}, box: rel(content), block, lines: tops.size, anchored, baseline: baseline(first)});
  }
  return {stage: {w: s.width, h: s.height}, origin: {x: o.x - s.x, y: o.y - s.y, w: o.width, h: o.height}, ground, parts, texts};
}`;

(async () => {
  const server = http.createServer((req, res) => {
    const file = path.join(work, decodeURIComponent(req.url.split('?')[0]).replace(/^\/+/, '') || 'index.html');
    if (!file.startsWith(work) || !fs.existsSync(file)) { res.writeHead(404); res.end(); return; }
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
    await page.waitForFunction('window.ScreenMatchCoord !== undefined && window.ModalShell !== undefined && window.ShowUpCount !== undefined', null, { timeout: 60000 });
    await page.evaluate(({w, h, render, extractSrc, flex}) => {
      const stage = document.getElementById('stage');
      stage.style.width = w + 'px'; stage.style.height = h + 'px';
      if (flex) { stage.style.display = 'flex'; stage.style.flexDirection = 'column'; }
      ReactDOM.createRoot(document.getElementById(extractSrc ? 'host' : 'stage')).render(eval(render));
    }, { w: c.w, h: c.h, render: c.render, extractSrc: c.extract || null, flex: c.flex !== false && !!c.extract });
    await page.waitForFunction(`document.getElementById("${c.extract ? 'host' : 'stage'}").firstElementChild !== null`);
    for (const f of ['700 26px Lora', 'italic 700 26px Lora', '400 15px Manrope', '600 14px Manrope', '700 15px Manrope', '800 15px Manrope', '500 12.5px Manrope', '600 13px Manrope']) {
      await page.evaluate((spec) => document.fonts.load(spec), f);
    }
    await page.evaluate(() => document.fonts.ready);
    const fonts = await page.evaluate(() => ['700 26px Lora', 'italic 700 26px Lora', '400 15px Manrope', '800 15px Manrope'].every((f) => document.fonts.check(f)));
    if (!fonts) throw new Error(`${name}: fonts did not load`);
    await page.waitForTimeout(300);
    if (c.extract) {
      await page.evaluate(`(() => { const el = (${c.extract})(document.getElementById('host')); if (!el) throw new Error('nothing to extract');
        document.getElementById('stage').appendChild(el); })()`);
    }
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
