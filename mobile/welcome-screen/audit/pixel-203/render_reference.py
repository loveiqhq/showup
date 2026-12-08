"""Renders Philipp's ScreenRating (design_handoff_showup/review/screen-rating-reference.jsx) in Chrome.

Usage:
  python -I render_reference.py <design_handoff_dir> <work_dir> <out_dir>

Writes <out_dir>/reference-<frame>-<width>.png (the Phone's content column: header, blocks, spacer and the sticky
TabBar, deviceScaleFactor 2) and reference-<frame>-<width>.json for every frame and width, with
getBoundingClientRect() of every part in px relative to the content column's top-left, the glyph extent and the first
baseline of every text part, and the part's text. Android's probe measures the same parts and the same origin.

Frames (the kit's own props; in the app nothing is pre-selected, so the empty frame is rendered too):
  A        initialOnTime="On time"; the three charms Spark, Butterflies, Green flag clicked (Android's ANSWERED)
  B        A + sendError
  empty    no props: nothing answered, Send disabled, the hint shown
  placeNo  initialOnTime="On time"; Place = No and Time = No clicked (the follow-ups open), the three charms clicked
  whyOpen  no props + initialWhyOpen
  selfNo   initialYouTime="No" + initialOnTime="On time"; Review 02's follow-up slot under Q1 is REMOVED from the DOM
           (it is Review 02's, Android draws none): the red No and its glow, the self_no_show lines
The viewport is taller than every frame (3200): the kit TabBar is position:sticky, and in a short viewport it sticks to the
viewport bottom instead of sitting after the spacer.
Widths 320, 375, 390 (the reference frame), 430. Phone's width is overridden by CSS (the kit's Phone takes 390 by default).

Environment notes (the 201 lesson): the kit's pages put Manrope on the body and reset buttons; without that the browser
shows false deltas. Fonts must be Lora / Manrope or the render fails. The kit's EndErrorBox lives in the date reference
and ignores its `text` prop; the shim below is that exact function with the text printed (the review passes the text).
"""
import functools, http.server, json, re, shutil, sys, threading
from pathlib import Path
from playwright.sync_api import sync_playwright

design, work, out = (Path(a) for a in sys.argv[1:4])
work.mkdir(parents=True, exist_ok=True); out.mkdir(parents=True, exist_ok=True)
for rel in ["tokens/colors_and_type.css", "components/shared.jsx", "review/screen-rating-reference.jsx"]:
    shutil.copy(design / rel, work / Path(rel).name)

date_src = (design / "date/screen-wrap-report-reference.jsx").read_text(encoding="utf8")
m = re.search(r"function EndErrorBox\(\) \{.*?\n\}\n", date_src, re.S)
assert m, "EndErrorBox not found in the date reference"
shim = m.group(0).replace("function EndErrorBox()", "function EndErrorBox({ text })")
old = "Couldn't end the date. Check your connection and try again."
assert shim.count(old) == 1
shim = shim.replace(old, "{text}") + "\nObject.assign(window, { EndErrorBox });\n"
(work / "enderrorbox-shim.jsx").write_text(shim, encoding="utf8")

(work / "index.html").write_text("""<!doctype html><html><head><meta charset="utf-8">
<link rel="stylesheet" href="colors_and_type.css">
<style>
/* The kit's own page environment: sans on body, border-box, a reset on buttons, the keyframes and the hidden scrollbar. */
html,body{margin:0}body{background:#faf9f5;padding:0;font-family:var(--liq-font-sans);color:var(--liq-fg);
  -webkit-font-smoothing:antialiased;text-rendering:optimizeLegibility}
.su-app{font-family:var(--liq-font-sans);-webkit-font-smoothing:antialiased;text-rendering:optimizeLegibility}
.su-app *{box-sizing:border-box}
.su-app button{font-family:inherit;border:none;background:none;padding:0;cursor:pointer;color:inherit}
.su-noscroll{scrollbar-width:none}.su-noscroll::-webkit-scrollbar{display:none}
@keyframes su-mismatch-in { from { opacity: 0; transform: translateY(-6px); } to { opacity: 1; transform: translateY(0); } }
</style>
<script src="https://unpkg.com/react@18.3.1/umd/react.development.js"></script>
<script src="https://unpkg.com/react-dom@18.3.1/umd/react-dom.development.js"></script>
<script src="https://unpkg.com/@babel/standalone@7.26.4/babel.min.js"></script>
</head><body><div id="root"></div>
<script type="text/babel" src="shared.jsx" data-presets="react"></script>
<script type="text/babel" src="enderrorbox-shim.jsx" data-presets="react"></script>
<script type="text/babel" src="screen-rating-reference.jsx" data-presets="react"></script>
<script>window.__render = (props) => { ReactDOM.createRoot(document.getElementById('root'))
  .render(React.createElement(window.ScreenRating, Object.assign({tall: true}, props))); };</script>
</body></html>""", encoding="utf8")

handler = functools.partial(http.server.SimpleHTTPRequestHandler, directory=str(work))
handler.log_message = lambda *a, **k: None
srv = http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler)
threading.Thread(target=srv.serve_forever, daemon=True).start()
url = f"http://127.0.0.1:{srv.server_address[1]}/index.html"

CHARMS = ["Spark", "Butterflies", "Green flag"]
FRAMES = {
    "A": ({"initialOnTime": "On time"}, {"charms": CHARMS}),
    "B": ({"initialOnTime": "On time", "sendError": True}, {"charms": CHARMS}),
    "empty": ({}, {}),
    "placeNo": ({"initialOnTime": "On time"}, {"seg": [("Did you meet at Cafe Krone?", "No"), ("Did you meet at 19:00?", "No")], "charms": CHARMS}),
    "whyOpen": ({"initialWhyOpen": True}, {}),
    "selfNo": ({"initialYouTime": "No", "initialOnTime": "On time"}, {"dropSlot": True}),
}
WIDTHS = [320, 375, 390, 430]

MEASURE = r"""() => {
  const ns = document.querySelector('.su-noscroll');
  const o = ns.getBoundingClientRect();
  const rel = (r) => ({x: r.x - o.x, y: r.y - o.y, w: r.width, h: r.height});
  const R = (el) => rel(el.getBoundingClientRect());
  const G = (el) => { const g = document.createRange(); g.selectNodeContents(el); return rel(g.getBoundingClientRect()); };
  const norm = (s) => s.replace(/\s+/g, ' ').trim();
  // First baseline: a zero-height inline-block at the start of the first text sits on its line's baseline. The text is
  // wrapped in a span first, so inside a flex container the probe shares the text's own (anonymous) item.
  const B = (el) => {
    const tw = document.createTreeWalker(el, NodeFilter.SHOW_TEXT, {acceptNode: n => n.textContent.trim() ? 1 : 3});
    const t = tw.nextNode(); if (!t) return null;
    const sp = document.createElement('span'); t.parentNode.insertBefore(sp, t); sp.appendChild(t);
    const pr = document.createElement('span'); pr.style.cssText = 'display:inline-block;width:0;height:0;vertical-align:baseline';
    sp.insertBefore(pr, sp.firstChild);
    const y = pr.getBoundingClientRect().y - o.y;
    t.parentNode === sp && (sp.parentNode.insertBefore(t, sp), sp.remove());
    return y;
  };
  const parts = {}, texts = {}, baselines = {};
  const box = (n, el) => { parts[n] = R(el); return el; };
  const txt = (n, el, text) => { parts[n] = R(el); texts[n] = {text: norm(text !== undefined ? text : el.innerText), glyph: G(el)};
    baselines[n] = B(el); return el; };
  const col = ns.children[1];
  const kids = [...col.children];

  // Hero
  const hero = box('hero', kids[0]);
  box('badge', hero.children[0]);
  txt('headline', hero.querySelector('h2'));
  txt('sub', hero.querySelector('p'));

  // Why we ask
  const why = box('why', kids[1]);
  const wb = why.querySelector('button');
  txt('why.label', wb.children[0]);
  box('why.chevron', wb.children[1]);
  const body = [...why.children].find(c => c.tagName === 'DIV');
  if (body) { box('why.body', body); [...body.children].forEach((p, i) => txt('why.p' + i, p)); }

  // Segment cards by their eyebrow text
  const segs = [];
  col.querySelectorAll('span').forEach(sp => {
    const card = sp.parentElement && sp.parentElement.parentElement;
    if (!card || !card.children[1] || card.children[0].children[0] !== sp) return;
    const tray = card.children[1];
    if (!tray.children.length || ![...tray.children].every(b => b.tagName === 'BUTTON')) return;
    segs.push({label: sp, card, tray});
  });
  const segName = ['self', 'partner', 'place', 'time'];
  segs.forEach((s, i) => {
    const n = 'seg.' + segName[i];
    box(n, s.card); txt(n + '.eyebrow', s.label); box(n + '.tray', s.tray);
    [...s.tray.children].forEach((b, k) => { box(n + '.opt' + k, b); txt(n + '.opt' + k + '.label', b); });
  });
  segs.forEach((s, i) => { texts['seg.' + segName[i]] = {text: norm(s.label.innerText), glyph: null}; });

  // Follow-ups
  const pl = document.getElementById('su-place'), tm = document.getElementById('su-time');
  const inputBaseline = (inp) => { const pr = document.createElement('span');
    pr.style.cssText = 'display:inline-block;width:0;height:0;vertical-align:baseline'; inp.parentNode.insertBefore(pr, inp);
    const y = pr.getBoundingClientRect().y - o.y; pr.remove(); return y; };
  if (pl) { txt('place.label', pl.previousElementSibling); box('place.input', pl); baselines['place.input'] = inputBaseline(pl);
            texts['place.input'] = {text: pl.placeholder, glyph: null}; }
  if (tm) { txt('time.label', tm.previousElementSibling); box('time.input', tm); baselines['time.input'] = inputBaseline(tm);
            texts['time.input'] = {text: '--:--', glyph: null}; }

  // Vibe card
  const vibeTitle = [...col.querySelectorAll('div')].find(d => d.children.length === 0 && d.textContent.startsWith('How was your time with'));
  if (vibeTitle) {
    const card = vibeTitle.parentElement; box('vibe', card); txt('vibe.title', vibeTitle);
    [...card.children[1].children].forEach((t, i) => { const n = 'vibe.tile' + i;
      box(n, t); box(n + '.icon', t.children[0]); box(n + '.radio', t.children[2]);
      txt(n + '.title', t.children[1].children[0]); txt(n + '.sub', t.children[1].children[1]); });
  }

  // Charms
  const charmTitle = [...col.querySelectorAll('div')].find(d => d.children.length === 0 && d.textContent.startsWith('Send ') && d.textContent.endsWith(' a charm?'));
  if (charmTitle) {
    const wrap = charmTitle.parentElement; box('charms', wrap);
    txt('charms.title', charmTitle); txt('charms.sub', wrap.children[1]); box('charms.grid', wrap.children[2]);
    [...wrap.children[2].children].forEach((t, i) => { const n = 'charm' + String(i).padStart(2, '0');
      box(n, t); box(n + '.icon', t.children[0]); txt(n + '.label', t.children[1]); });
  }

  // What happens next
  const nextLabel = [...col.querySelectorAll('div')].find(d => d.children.length === 0 && d.textContent === 'What happens next');
  const nextCard = nextLabel.parentElement.parentElement; box('next', nextCard);
  txt('next.label', nextLabel);
  const lines = [...nextCard.children[1].children];
  lines.forEach((l, i) => txt('next.line' + i, l));

  // Error, Send, hint, spacer
  const alert = col.querySelector('[role=alert]');
  if (alert) { box('error', alert); }
  const send = [...col.querySelectorAll('button')].find(b => b.innerText.trim() === 'Send review');
  box('send', send); txt('send.label', send.querySelector('span'));
  const hint = [...col.children].find(c => c.textContent.startsWith('Answer every question'));
  if (hint) txt('hint', hint);
  box('spacer', kids[kids.length - 1]);
  box('column', col);

  // TabBar
  const tab = ns.children[2]; box('tabbar', tab);
  const bar = tab.children[1];
  [...bar.children].forEach((b, i) => { box('tab' + i, b); txt('tab' + i + '.label', b.querySelector('span:last-child')); });

  const probe = (sel) => { const e = document.querySelector(sel); return e ? getComputedStyle(e).fontFamily : null; };
  return {parts, texts, baselines, em: R(hero.querySelector('h2 em')), height: o.height, width: o.width,
    fonts: {h2: probe('h2'), body: getComputedStyle(col.querySelector('p')).fontFamily,
      lora: document.fonts.check('700 26px Lora'), manrope: document.fonts.check('700 14px Manrope')}};
}"""

summary = {}
with sync_playwright() as p:
    browser = p.chromium.launch(channel="chrome")
    try:
        for fname, (props, acts) in FRAMES.items():
            for w in WIDTHS:
                page = browser.new_page(viewport={"width": w, "height": 3200}, device_scale_factor=2)
                page.goto(url)
                page.wait_for_function("window.ScreenRating !== undefined && window.EndErrorBox !== undefined", timeout=90000)
                page.add_style_tag(content=f"#root > .su-app {{ width: {w}px !important; }}")
                page.evaluate("(pr) => window.__render(pr)", props)
                page.wait_for_selector(".su-noscroll")
                for f in ["500 italic 22px Lora", "700 26px Lora", "800 11px Manrope", "700 15px Manrope", "400 14px Manrope", "600 15px Manrope"]:
                    page.evaluate("(f) => document.fonts.load(f)", f)
                page.evaluate("document.fonts.ready")
                page.wait_for_function("document.fonts.check('700 26px Lora') && document.fonts.check('700 14px Manrope')", timeout=30000)
                for label, opt in acts.get("seg", []):
                    card = page.locator("span", has_text=re.compile("^" + re.escape(label) + "$")).locator("xpath=../..")
                    card.locator("button", has_text=re.compile("^" + opt + "$")).click()
                for c in acts.get("charms", []):
                    page.locator("button", has_text=re.compile("^" + re.escape(c) + "$")).click()
                if acts.get("dropSlot"):
                    page.evaluate("""() => { const e = [...document.querySelectorAll('div')].find(d => d.style.animationName === 'su-mismatch-in'
                        && d.textContent.includes('reach out to Leonie via Chat')); e.remove(); }""")
                page.mouse.move(0, 0)
                page.wait_for_timeout(700)   # su-mismatch-in 220 ms, segment transitions 160 ms
                data = page.evaluate(MEASURE)
                fo = data["fonts"]
                assert "Lora" in fo["h2"] and "Manrope" in fo["body"] and fo["lora"] and fo["manrope"], f"font fallback: {fo}"
                data["frame"] = fname; data["viewport_width"] = w
                (out / f"reference-{fname}-{w}.json").write_text(json.dumps(data, indent=1), encoding="utf8")
                page.locator(".su-noscroll").screenshot(path=str(out / f"reference-{fname}-{w}.png"))
                summary[f"{fname}-{w}"] = (round(data["width"], 2), round(data["height"], 2), len(data["parts"]))
                page.close()
    finally:
        browser.close()
        srv.shutdown()
print(json.dumps(summary))
