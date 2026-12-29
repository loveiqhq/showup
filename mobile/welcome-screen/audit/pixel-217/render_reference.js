/*
 * Renders Date 08's five frames from Philipp's reference in Chrome and measures them, for compare.py (SHOWUP-217): A
 * `ScreenNotConfirmedEnded`, B `ScreenEndedDidntFind`, C `ScreenConfirmedByPartner via="yes"`, D `via="guard"`, E
 * `ScreenDateEndedDiscomfort`, each 390 x 844, in the variant the reference draws (flow 10 shipped: `Proceed to review`, the
 * review rows), and C, D and E again in the variant that ships until flow 10 (`Find your next date`, the one row
 * `Search is open again.`), composed the way the ticket's last line says from the reference's own `ProofOutcome`.
 * Then Date 09's five cases (SHOWUP-218, `ScreenDateAutoClosed`), A, B and C also as they ship, and Date 12's three
 * (SHOWUP-219, `ScreenDateEndedAccountGone`): see PIXEL-218-219.md.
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

const FILES = ['tokens/colors_and_type.css', 'components/shared.jsx', 'date/screen-imhere-reference.jsx',
               'date/screen-cancel-my-date-reference.jsx', 'date/screen-partner-end-reference.jsx',
               'date/screen-auto-closed-reference.jsx', 'date/screen-account-gone-reference.jsx'];
for (const rel of FILES) fs.copyFileSync(path.join(design, rel), path.join(work, path.basename(rel)));

// ReviewCTA is E's button and is not defined anywhere in the handoff. SHIPPED is set per case before the render.
fs.writeFileSync(path.join(work, 'harness.jsx'), `
function ReviewCTA() {
  const shipped = !!window.SHIPPED;
  return <Button variant="sunset" size="lg" fullWidth leading={shipped ? <Icon name="search" size={18} stroke={2.4}/> : null}>{shipped ? 'Find your next date' : 'Proceed to review'}</Button>;
}
// C and D until flow 10 ships (the ticket's last line): the reference's ProofOutcome with one row and its default CTA.
function ScreenConfirmedShipped({ name = 'Leonie', via = 'yes' }) {
  return via === 'yes'
    ? <ProofOutcome name={name} badge="check" title={<>{name} ended the date, stating <em>you both have met</em></>} body={<>Your date counts as confirmed \u2014 thank you for showing up.</>} rows={[proofRow.searchOpen]}/>
    : <ProofOutcome name={name} badge="check" title={<>{name} confirmed <em>you were there</em></>} body={<>{name} ended the date. Your date counts as confirmed \u2014 thank you for showing up.</>} rows={[proofRow.searchOpen]}/>;
}
// Date 09 A to C until flow 10 ships (its ticket's last copy line), the same way.
function ScreenClosedShipped({ name = 'Leonie', here = false }) {
  return <ProofOutcome name={name} badge="clock" title={<>Your date has <em>ended.</em></>} body={<>We closed your date with {name} automatically, 2 hours after the meet time (19:00).</>}
    rows={here ? [proofRow.confirmed, proofRow.searchOpen] : [proofRow.searchOpen]}/>;
}
Object.assign(window, { ReviewCTA, ScreenConfirmedShipped, ScreenClosedShipped });
`, 'utf8');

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
<script type="text/babel" src="screen-imhere-reference.jsx" data-presets="react"></script>
<script type="text/babel" src="screen-cancel-my-date-reference.jsx" data-presets="react"></script>
<script type="text/babel" src="screen-partner-end-reference.jsx" data-presets="react"></script>
<script type="text/babel" src="screen-auto-closed-reference.jsx" data-presets="react"></script>
<script type="text/babel" src="screen-account-gone-reference.jsx" data-presets="react"></script>
<script type="text/babel" src="harness.jsx" data-presets="react"></script>
</body></html>`, 'utf8');

// SAFETY: as pixel-216's. The strings below are this script's own source, handed into a throwaway local page and `eval`ed there;
// nothing from outside the repository is evaluated. The CDN scripts carry SRI hashes of their exact pinned files.
//
// origin: the screen's scroll area (the .su-noscroll column). parts: named elements found from it.
const PARTS = `(o) => {
  const hero = o.children[0], rows = o.children[1], out = { hero, badge: hero.firstElementChild.lastElementChild, rows };
  [...rows.children].forEach((r, i) => { out['row' + i] = r; out['tile' + i] = r.firstElementChild; });
  out.cta = o.lastElementChild.querySelector('button');
  return out;
}`;
const CASES = {};
const add = (name, render, shipped) => { CASES[name] = { render, shipped: !!shipped, w: 390, h: 844,
  origin: `(s) => s.querySelector('.su-noscroll')`, parts: PARTS }; };
add('A', `React.createElement(ScreenNotConfirmedEnded, {name: 'Leonie'})`);
add('B', `React.createElement(ScreenEndedDidntFind, {name: 'Leonie'})`);
add('C', `React.createElement(ScreenConfirmedByPartner, {name: 'Leonie', via: 'yes', met: true})`);
add('D', `React.createElement(ScreenConfirmedByPartner, {name: 'Leonie', via: 'guard'})`);
add('E', `React.createElement(ScreenDateEndedDiscomfort, {name: 'Leonie'})`);
add('C-shipped', `React.createElement(ScreenConfirmedShipped, {name: 'Leonie', via: 'yes'})`, true);
add('D-shipped', `React.createElement(ScreenConfirmedShipped, {name: 'Leonie', via: 'guard'})`, true);
add('E-shipped', `React.createElement(ScreenDateEndedDiscomfort, {name: 'Leonie'})`, true);
for (const [name, kase] of [['A', 'met'], ['B', 'both'], ['C', 'you'], ['D', 'other'], ['E', 'none']]) {
  add('218' + name, `React.createElement(ScreenDateAutoClosed, {name: 'Leonie', meetTime: '19:00', kase: '${kase}'})`);
}
add('218A-shipped', `React.createElement(ScreenClosedShipped, {name: 'Leonie'})`, true);
add('218C-shipped', `React.createElement(ScreenClosedShipped, {name: 'Leonie', here: true})`, true);
add('219A', `React.createElement(ScreenDateEndedAccountGone, {name: 'Leonie', beforeMeet: true})`);
add('219B', `React.createElement(ScreenDateEndedAccountGone, {name: 'Leonie'})`);
add('219C', `React.createElement(ScreenDateEndedAccountGone, {name: 'Leonie', youHere: false})`);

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
  const assets = new Set(['index.html', 'colors_and_type.css', 'shared.jsx', 'harness.jsx', 'screen-imhere-reference.jsx',
                          'screen-cancel-my-date-reference.jsx', 'screen-partner-end-reference.jsx',
                          'screen-auto-closed-reference.jsx', 'screen-account-gone-reference.jsx']);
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
    await page.waitForFunction('window.ProofOutcome !== undefined && window.ScreenDateEndedDiscomfort !== undefined && window.ReviewCTA !== undefined && window.ScreenDateAutoClosed !== undefined && window.ScreenDateEndedAccountGone !== undefined', null, { timeout: 60000 });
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
