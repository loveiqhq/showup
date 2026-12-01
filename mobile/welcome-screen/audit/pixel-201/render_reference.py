"""Renders Philipp's MatchMateCard (design_handoff_showup/date/screen-match-mate-reference.jsx) in Chrome.

Usage:
  python -I render_reference.py <design_handoff_dir> <work_dir> <out_dir> [questions.json]

Writes <out_dir>/reference-<case>.png (card element, deviceScaleFactor 2) and reference.json, with
getBoundingClientRect() of the card, eyebrow, title, panel, question, button, arrow icon and label,
in px relative to the card's top-left, plus the first baseline of each text element.

questions.json: {"short": "...", "long": "..."}. Defaults to the shortest and ib_024 of ice-breakers.json.
The card is 343 wide: 375 - 2 x 16, the Date screen's column (screen-date-reference.jsx, '0 16px').
"""
import http.server, json, shutil, sys, threading, functools
from pathlib import Path
from playwright.sync_api import sync_playwright

design, work, out = (Path(a) for a in sys.argv[1:4])
work.mkdir(parents=True, exist_ok=True); out.mkdir(parents=True, exist_ok=True)
for rel in ["tokens/colors_and_type.css", "components/shared.jsx", "date/screen-match-mate-reference.jsx"]:
    shutil.copy(design / rel, work / Path(rel).name)

if len(sys.argv) > 4:
    questions = json.loads(Path(sys.argv[4]).read_text(encoding="utf8"))
else:
    items = json.loads((design / "date/ice-breakers.json").read_text(encoding="utf8"))["ice_breakers"]
    questions = {
        "short": min(items, key=lambda i: len(i["text_en"]))["text_en"],
        "long": next(i for i in items if i["id"] == "ib_024")["text_en"],
    }

(work / "index.html").write_text("""<!doctype html><html><head><meta charset="utf-8">
<link rel="stylesheet" href="colors_and_type.css">
<style>
/* The kit's own page environment (designs/*.html): sans on body, border-box and a reset on buttons. Without it
   the eyebrow falls back to the browser's serif and the button gets a 2px default border. */
html,body{margin:0}body{background:#faf9f5;padding:24px;font-family:var(--liq-font-sans);color:var(--liq-fg);
  -webkit-font-smoothing:antialiased;text-rendering:optimizeLegibility}
.su-app{font-family:var(--liq-font-sans);-webkit-font-smoothing:antialiased;text-rendering:optimizeLegibility}
.su-app *{box-sizing:border-box}
.su-app button{font-family:inherit;border:none;background:none;padding:0;cursor:pointer;color:inherit}
</style>
<script src="https://unpkg.com/react@18.3.1/umd/react.development.js"></script>
<script src="https://unpkg.com/react-dom@18.3.1/umd/react-dom.development.js"></script>
<script src="https://unpkg.com/@babel/standalone@7.26.4/babel.min.js"></script>
</head><body><div id="root" class="su-app"></div>
<script type="text/babel" src="shared.jsx" data-presets="react"></script>
<script type="text/babel" src="screen-match-mate-reference.jsx" data-presets="react"></script>
<script>window.__render = (q) => { const el = document.getElementById('root');
  ReactDOM.createRoot(el).render(React.createElement(window.MatchMateCard, {question: q, onNext(){}, style: {width: 343, boxSizing: 'border-box'}})); };</script>
</body></html>""", encoding="utf8")

handler = functools.partial(http.server.SimpleHTTPRequestHandler, directory=str(work))
handler.log_message = lambda *a, **k: None
srv = http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler)
threading.Thread(target=srv.serve_forever, daemon=True).start()
url = f"http://127.0.0.1:{srv.server_address[1]}/index.html"

MEASURE = """() => {
  const card = document.querySelector('#root > div');
  const c = card.getBoundingClientRect();
  const rel = (el) => { const r = el.getBoundingClientRect(); return {x: r.x - c.x, y: r.y - c.y, w: r.width, h: r.height}; };
  const eyebrow = card.children[0], title = card.children[1], panel = card.children[2];
  const q = panel.querySelector('p'), btn = panel.querySelector('button');
  const arrow = btn.querySelector('svg'), label = btn.querySelector('span');
  // First baseline: a zero-height inline-block at the start of the element sits on the first line's baseline.
  const base = (el) => { const pr = document.createElement('span');
    pr.style.cssText = 'display:inline-block;width:0;height:0;vertical-align:baseline';
    el.insertBefore(pr, el.firstChild); const y = pr.getBoundingClientRect().y - c.y; pr.remove(); return y; };
  // Text glyph extent of the label: the Range over its text node.
  const rng = document.createRange(); rng.selectNodeContents(label); const lr = rng.getBoundingClientRect();
  const parts = {card: rel(card), eyebrow: rel(eyebrow), title: rel(title), panel: rel(panel), question: rel(q),
    button: rel(btn), arrow: rel(arrow), label: rel(label)};
  parts.label_glyphs = {x: lr.x - c.x, y: lr.y - c.y, w: lr.width, h: lr.height};
  // Block elements span the column in CSS; Compose's Text wraps its content. Glyph extent is the like-for-like width.
  const glyphs = (el) => { const g = document.createRange(); g.selectNodeContents(el); const b = g.getBoundingClientRect();
    return {x: b.x - c.x, y: b.y - c.y, w: b.width, h: b.height}; };
  parts.eyebrow_glyphs = glyphs(eyebrow); parts.title_glyphs = glyphs(title);
  return {parts, baselines: {eyebrow: base(eyebrow), title: base(title), question: base(q), label: base(label)},
    fonts: {lora: document.fonts.check('500 italic 22px Lora'), manrope: document.fonts.check('800 11px Manrope')}};
}"""

result = {}
with sync_playwright() as p:
    browser = p.chromium.launch(channel="chrome")
    for case, q in questions.items():
        page = browser.new_page(viewport={"width": 480, "height": 700}, device_scale_factor=2)
        page.goto(url)
        page.wait_for_function("window.MatchMateCard !== undefined", timeout=60000)
        page.evaluate("(q) => window.__render(q)", q)
        page.wait_for_selector("#root > div button")
        page.evaluate("document.fonts.load('500 italic 22px Lora')")
        page.evaluate("document.fonts.load('700 18px Lora')")
        page.evaluate("document.fonts.load('800 11px Manrope')")
        page.evaluate("document.fonts.load('700 15px Manrope')")
        page.evaluate("document.fonts.ready")
        page.wait_for_function("document.fonts.check('500 italic 22px Lora')", timeout=30000)
        page.wait_for_timeout(300)
        data = page.evaluate(MEASURE)
        assert data["fonts"]["lora"] and data["fonts"]["manrope"], data["fonts"]
        data["question_text"] = q
        result[case] = data
        page.locator("#root > div").screenshot(path=str(out / f"reference-{case}.png"))
        page.close()
    browser.close()
srv.shutdown()
(out / "reference.json").write_text(json.dumps(result, indent=2), encoding="utf8")
print(json.dumps({k: {n: [round(v, 2) for v in b.values()] for n, b in r["parts"].items()} for k, r in result.items()}, indent=1))
