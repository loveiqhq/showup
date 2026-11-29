"""Compares the rendered reference with Android's Robolectric render of MatchMateCard.

Usage:  python -I compare.py <out_dir>
Reads   <out_dir>/reference.json, reference-<case>.png   (render_reference.py)
        <out_dir>/android-<case>.json, android-<case>.png (MatchMatePixelProbe, under -Pevidence)
Writes  <out_dir>/sidebyside-<case>.png, diff-<case>.png, compare.txt; prints the tables.

Boxes are in dp (CSS px = dp here: Chrome at deviceScaleFactor 2, Robolectric xhdpi = 2.0). A box delta over
1 dp is a defect. Colours are sampled at interior points of the two PNGs; over 2 per channel is a defect.
First baselines over 0.5 dp are a defect. Exit code: 0 when every check holds, 1 on any breach (this is the gate).
Needs Pillow (in the audit venv).
"""
import json, sys
from pathlib import Path
from PIL import Image, ImageChops

out = Path(sys.argv[1])
ref = json.loads((out / "reference.json").read_text(encoding="utf8"))
lines = []
def p(s=""):
    print(s); lines.append(s)

fails = 0
for case in ref:
    r = ref[case]
    a = json.loads((out / f"android-{case}.json").read_text(encoding="utf8"))
    ox, oy = a["origin"]["x"], a["origin"]["y"]
    p(f"=== {case}: {r['question_text']}")
    p(f"{'part':<14}{'ref x,y,w,h':<30}{'android x,y,w,h':<30}{'delta x,y,w,h':<26}verdict")
    for name in ["card", "eyebrow", "title", "panel", "question", "button", "arrow", "label"]:
        if name not in r["parts"] or name not in a["parts"]:
            fails += 1
            p(f"{name:<14}missing from {'reference' if name not in r['parts'] else 'android'} JSON  DEFECT")
            continue
        rb = [r["parts"][name][k] for k in "xywh"]
        if name in ("eyebrow", "title"):   # block width in CSS, content width in Compose: compare the glyph extent
            g = r["parts"][name + "_glyphs"]; rb = [rb[0], rb[1], g["w"], rb[3]]
        ab = a["parts"][name]; ab = [ab["x"] - ox, ab["y"] - oy, ab["w"], ab["h"]]
        d = [x - y for x, y in zip(ab, rb)]
        bad = any(abs(v) > 1.0 for v in d); fails += bad
        p(f"{name:<14}{','.join(f'{v:7.2f}' for v in rb):<30}{','.join(f'{v:7.2f}' for v in ab):<30}"
          f"{','.join(f'{v:6.2f}' for v in d):<26}{'DEFECT' if bad else 'ok'}")
    p("first baselines (y from card top):")
    for k, rv in r["baselines"].items():
        av = a["baselines"].get(k)
        if av is None:
            fails += 1
            p(f"  {k:<10} ref {rv:7.2f}  android missing  DEFECT"); continue
        d = (av - oy) - rv
        bad = abs(d) > 0.5; fails += bad
        p(f"  {k:<10} ref {rv:7.2f}  android {av - oy:7.2f}  delta {d:6.2f}  {'DEFECT' if bad else 'ok'}")

    ri = Image.open(out / f"reference-{case}.png").convert("RGB")
    ai = Image.open(out / f"android-{case}.png").convert("RGB")
    p(f"image sizes ref {ri.size} android {ai.size}")
    w, h = max(ri.width, ai.width), max(ri.height, ai.height)
    sbs = Image.new("RGB", (w * 2 + 30, h), (250, 249, 245))
    sbs.paste(ri, (0, 0)); sbs.paste(ai, (w + 30, 0)); sbs.save(out / f"sidebyside-{case}.png")
    a2 = Image.new("RGB", (w, h), (255, 255, 255)); a2.paste(ai, (0, 0))
    r2 = Image.new("RGB", (w, h), (255, 255, 255)); r2.paste(ri, (0, 0))
    ImageChops.difference(r2, a2).point(lambda v: min(255, v * 4)).save(out / f"diff-{case}.png")

    # Colour samples, in dp from the card's top-left, scaled by 2 to pixels. Interiors only.
    pn = r["parts"]["panel"]; bt = r["parts"]["button"]; eb = r["parts"]["eyebrow"]
    pa = a["parts"]["panel"]; ba = a["parts"]["button"]
    def at(img, x, y, off=(0, 0)):
        return img.getpixel((int(round((x + off[0]) * 2)), int(round((y + off[1]) * 2))))
    pts = {
        "panel TL": (pn["x"] + 8, pn["y"] + 8), "panel TR": (pn["x"] + pn["w"] - 8, pn["y"] + 8),
        "panel BL": (pn["x"] + 8, pn["y"] + pn["h"] - 8), "panel BR": (pn["x"] + pn["w"] - 8, pn["y"] + pn["h"] - 8),
        "panel centre": (pn["x"] + pn["w"] / 2, pn["y"] + pn["h"] / 2 + 20),
        "button left": (bt["x"] + 8, bt["y"] + bt["h"] / 2), "button right": (bt["x"] + bt["w"] - 8, bt["y"] + bt["h"] / 2),
        "button top-left": (bt["x"] + 14, bt["y"] + 6), "button bottom-right": (bt["x"] + bt["w"] - 14, bt["y"] + bt["h"] - 6),
        "card fill": (8, 8 + 60),
    }
    p("colours (ref RGB | android RGB | max channel delta):")
    for n, (x, y) in pts.items():
        c1, c2 = at(ri, x, y), at(ai, x, y)
        d = max(abs(i - j) for i, j in zip(c1, c2)); bad = d > 2; fails += bad
        p(f"  {n:<20}{str(c1):<18}{str(c2):<18}{d:>3}  {'DEFECT' if bad else 'ok'}")
    # Eyebrow orange: the darkest-saturation pixel inside the eyebrow box (glyph core).
    def core(img, box, scale=2):
        x0, y0 = int(box["x"] * scale), int(box["y"] * scale)
        px = [img.getpixel((x, y)) for x in range(x0, int((box["x"] + box["w"]) * scale))
              for y in range(y0, int((box["y"] + box["h"]) * scale))]
        return min(px, key=lambda c: c[1] + c[2])
    eba = {"x": a["parts"]["eyebrow"]["x"] - ox, "y": a["parts"]["eyebrow"]["y"] - oy,
           "w": a["parts"]["eyebrow"]["w"], "h": a["parts"]["eyebrow"]["h"]}
    c1, c2 = core(ri, eb), core(ai, eba)
    d = max(abs(i - j) for i, j in zip(c1, c2))
    bad = d > 2; fails += bad
    p(f"  eyebrow glyph core (most orange px) {str(c1):<18}{str(c2):<18}{d:>3}  {'DEFECT' if bad else 'ok'}  token #FE6839 = (254, 104, 57)")
    p()
verdict = f"{'FAIL' if fails else 'PASS'}: {fails} check(s) over tolerance (box > 1 dp, baseline > 0.5 dp, colour > 2 per channel)"
print(verdict)
(out / "compare.txt").write_text(chr(10).join(lines + [verdict]), encoding="utf8")
sys.exit(1 if fails else 0)
