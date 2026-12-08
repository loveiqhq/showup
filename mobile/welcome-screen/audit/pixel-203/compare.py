"""Compares the rendered reference with Android's Robolectric render of Review 01 (ScreenRating).

Usage:  python -I compare.py <out_dir>
Reads   <out_dir>/reference-<frame>-<width>.json, .png   (render_reference.py)
        <out_dir>/android-<frame>-<width>.json, .png     (ReviewPixelProbe, under -Pevidence)
Writes  <out_dir>/sidebyside-<frame>-<width>.png, diff-<frame>-<width>.png, compare.txt; prints the defects and the verdict.

Boxes are in dp (CSS px = dp here: Chrome at deviceScaleFactor 2, Robolectric xhdpi = 2.0), from the content column's
top-left (the header's top). A box delta over 1.0 dp is a DEFECT; a first baseline over 0.5 dp is a DEFECT; a colour over 2
per channel is a DEFECT. A part or baseline missing from either side is a DEFECT (never skipped, never a KeyError).
Exit code: 0 when every check holds, 1 on any breach (this is the gate). Needs Pillow (the audit venv).

HOW PARTS ARE MATCHED (the probe dumps every semantics node; matching lives here):
  boxes      by test tag (TAGS below), the 16 charm tiles by tag in the reference's order, the option cells by the merged
             tree's RadioButton nodes in reading order
  text       by exact text (whitespace and case normalised), the n-th occurrence on both sides in reading order
  text parts compare y and h of the text's box, the glyph extent's left and right edges (DOM Range against the text layout's
             line extents: a block is as wide as its column in CSS while Compose's Text is as wide as its content, so the
             glyphs are the like-for-like width, the 201 convention) and the first baseline.
DECIDED lists the differences that are deliberate: each is named, carries its reason, is counted apart and printed.
NOT_COMPARED lists reference parts with no Android node to read (decoration), each with its reason; printed in the table.
"""
import json, re, sys
from pathlib import Path
from PIL import Image, ImageChops

out = Path(sys.argv[1])
BOX_TOL, BASE_TOL, COLOUR_TOL = 1.0, 0.5, 2
FRAMES = ["A", "B", "empty", "placeNo", "whyOpen", "selfNo"]
WIDTHS = [320, 375, 390, 430]

TAGS = {
    "hero": "review:hero", "badge": "review:hero-badge", "why": "review:why",
    "seg.self": "review:segment-self", "seg.partner": "review:segment-partner",
    "seg.place": "review:segment-place", "seg.time": "review:segment-time",
    "place.input": "review:place-input", "time.input": "review:time-input",
    "vibe": "review:vibe", "charms": "review:charms", "next": "review:next", "error": "review:error",
    "send": "review:send", "spacer": "review:spacer", "tabbar": "review:tabbar",
    **{f"vibe.tile{i}": f"review:vibe-tile:{i}" for i in range(3)},
}
CHARM_IDS = ["spark", "butterflies", "greenflag", "laugh", "listener", "vibes", "safe", "curious", "easytalk", "seen",
             "connection", "kind", "energy", "easygoing", "romantic", "confident"]
for i, cid in enumerate(CHARM_IDS):
    TAGS[f"charm{i:02d}"] = f"review:charm:{cid}"

# Reference parts that have no Android node to measure (decoration, or a box derived from others that are compared).
NOT_COMPARED = {
    "why.chevron": "decorative icon: no semantics node",
    "why.body": "a plain Column: its paragraphs are compared one by one",
    "charms.grid": "no node of its own: the 16 tiles are compared, and the title and sub above them",
    "column": "the column is the sum of its blocks: every block and the spacer are compared",
    "vibe.tile0.icon": "decorative icon plate", "vibe.tile1.icon": "decorative icon plate", "vibe.tile2.icon": "decorative icon plate",
    "vibe.tile0.radio": "decorative radio", "vibe.tile1.radio": "decorative radio", "vibe.tile2.radio": "decorative radio",
}
for i in range(16):
    NOT_COMPARED[f"charm{i:02d}.icon"] = "decorative icon"
for s in ["self", "partner", "place", "time"]:
    NOT_COMPARED[f"seg.{s}.tray"] = "the tray is the cells plus their 5 dp padding: the cells and the card are compared"
for i in range(4):
    NOT_COMPARED[f"tab{i}"] = "the bar is compared as a whole and each label by text"

# Deliberate, decided differences. key: (check kind, part regex, frame regex, width regex) -> reason. Never widen silently.
DECIDED = {}

ALIAS_TEXT_ONLY_BASELINE = re.compile(r"^(place\.input|time\.input|seg\.\w+\.opt\d\.label)$")


def norm(s):
    return re.sub(r"\s+", " ", (s or "").replace(" ", " ")).strip().lower()


lines = []
def p(s=""):
    lines.append(s)


fails = 0
decided_n = 0
checks = 0
defects = []


def decided_for(kind, part, frame, width):
    for (k, pr, fr, wr), why in DECIDED.items():
        if k == kind and re.fullmatch(pr, part) and re.fullmatch(fr, frame) and re.fullmatch(wr, str(width)):
            return why
    return None


def judge(kind, part, frame, width, bad, row):
    """Counts one check. A breach covered by DECIDED is printed with its reason and counted apart."""
    global fails, decided_n, checks
    checks += 1
    if not bad:
        p(row + "  ok"); return
    why = decided_for(kind, part, frame, width)
    if why:
        decided_n += 1
        p(row + f"  DECIDED ({why})")
        return
    fails += 1
    p(row + "  DEFECT"); defects.append(f"{frame}-{width} {part}: {row.strip()}")


def missing(part, frame, width, side, what):
    global fails, checks
    checks += 1; fails += 1
    p(f"  {part:<26}MISSING from {side} ({what})  DEFECT"); defects.append(f"{frame}-{width} {part}: missing from {side} ({what})")


def load(path):
    try:
        return json.loads(path.read_text(encoding="utf8"))
    except Exception as e:   # a missing render is a counted defect, never a crash
        return None


for frame in FRAMES:
    for width in WIDTHS:
        tag = f"{frame}-{width}"
        r = load(out / f"reference-{tag}.json"); a = load(out / f"android-{tag}.json")
        p(f"=== {tag}")
        if r is None or a is None:
            fails += 1; checks += 1
            p(f"  render missing: reference {'ok' if r else 'MISSING'}, android {'ok' if a else 'MISSING'}  DEFECT")
            defects.append(f"{tag}: render missing (reference {'ok' if r else 'missing'}, android {'ok' if a else 'missing'})")
            continue
        U = [n for n in a["nodes"] if not n["merged"]]
        M = [n for n in a["nodes"] if n["merged"]]
        byTag = {}
        for n in U:
            if n["tag"] and n["tag"] not in byTag:
                byTag[n["tag"]] = n
        rp, rt, rb = r["parts"], r["texts"], r["baselines"]

        # ---- the part table
        p(f"  {'part':<26}{'reference x,y,w,h':<34}{'android x,y,w,h':<34}{'delta':<30}")
        done = set()

        def box_compare(name, anode, mode="all"):
            rbx = rp[name]
            rv = [rbx["x"], rbx["y"], rbx["w"], rbx["h"]]
            av = [anode["x"], anode["y"], anode["w"], anode["h"]]
            d = [x - y for x, y in zip(av, rv)]
            idx = range(4) if mode == "all" else (1, 3)
            bad = any(abs(d[i]) > BOX_TOL for i in idx)
            row = (f"  {name:<26}{','.join(f'{v:7.2f}' for v in rv):<34}{','.join(f'{v:7.2f}' for v in av):<34}"
                   f"{','.join(f'{v:6.2f}' for v in d):<30}")
            judge("box", name, frame, width, bad, row)

        # tag boxes
        for name, t in TAGS.items():
            if name not in rp:
                continue
            done.add(name)
            if t not in byTag:
                missing(name, frame, width, "android", f"no node carries {t}"); continue
            box_compare(name, byTag[t])
        # Android has a tag the reference does not draw in this frame: a part that must be absent
        for name, t in TAGS.items():
            if name.startswith("charm") and name != "charms" and name not in rp and t in byTag:
                missing(name, frame, width, "reference", f"android draws {t}")

        # option cells: RadioButton nodes of the merged tree with an option's text, in reading order
        cells_a = sorted([n for n in M if n["role"] and "RadioButton" in n["role"] and norm(n["text"]) in ("on time", "late", "no", "yes")],
                         key=lambda n: (round(n["y"]), n["x"]))
        cells_r = sorted([k for k in rp if re.fullmatch(r"seg\.\w+\.opt\d", k)], key=lambda k: (round(rp[k]["y"]), rp[k]["x"]))
        if len(cells_a) != len(cells_r):
            missing("option cells", frame, width, "android" if len(cells_a) < len(cells_r) else "reference",
                    f"{len(cells_a)} android vs {len(cells_r)} reference")
        for k, an in zip(cells_r, cells_a):
            done.add(k)
            if norm(rt[k + ".label"]["text"]) != norm(an["text"]):
                missing(k, frame, width, "android", f"cell text {an['text']!r} is not {rt[k + '.label']['text']!r}"); continue
            box_compare(k, an)

        # text parts, matched by text, n-th occurrence in reading order
        names = [k for k, v in rb.items() if v is not None]
        # reference baselines that were not found at all are a defect too
        for k, v in rb.items():
            if v is None:
                missing(k, frame, width, "reference", "no baseline measured")
        groups = {}
        for k in names:
            groups.setdefault(norm(rt[k]["text"]), []).append(k)
        p(f"  {'text part':<26}{'reference y,h  glyph x0,x1':<34}{'android y,h  glyph x0,x1':<34}{'delta y,h,x0,x1':<30}")
        for text, ks in groups.items():
            ks = sorted(ks, key=lambda k: (round(rp[k]["y"]), rp[k]["x"]))
            cands = sorted([n for n in U if n.get("baseline") is not None and norm(n["text"]) == text],
                           key=lambda n: (round(n["y"]), n["x"]))
            if text == "": continue
            for i, k in enumerate(ks):
                done.add(k)
                if i >= len(cands):
                    missing(k, frame, width, "android", f"no text node {rt[k]['text']!r} (#{i + 1})"); continue
                n = cands[i]
                bl_only = bool(ALIAS_TEXT_ONLY_BASELINE.match(k))
                rbx = rp[k]; g = rt[k].get("glyph")
                dy = n["y"] - rbx["y"]; dh = n["h"] - rbx["h"]
                dx0 = dx1 = None
                if g and not bl_only:
                    dx0 = n["gx0"] - g["x"]; dx1 = n["gx1"] - (g["x"] + g["w"])
                dbl = n["baseline"] - rb[k]
                if not bl_only:
                    bad = abs(dy) > BOX_TOL or abs(dh) > BOX_TOL or (dx0 is not None and (abs(dx0) > BOX_TOL or abs(dx1) > BOX_TOL))
                    rcol = "%7.2f,%6.2f" % (rbx["y"], rbx["h"]) + ((" %7.2f,%7.2f" % (g["x"], g["x"] + g["w"])) if g else "")
                    acol = "%7.2f,%6.2f %7.2f,%7.2f" % (n["y"], n["h"], n["gx0"], n["gx1"])
                    dcol = "%6.2f,%6.2f" % (dy, dh) + (",%6.2f,%6.2f" % (dx0, dx1) if dx0 is not None else "")
                    rowt = "  %-26s%-34s%-34s%-30s" % (k, rcol, acol, dcol)
                    judge("textbox", k, frame, width, bad, rowt)
                rowb = (f"  {k + ' (baseline)':<26}{rb[k]:<34.2f}{n['baseline']:<34.2f}{dbl:<30.2f}")
                judge("baseline", k, frame, width, abs(dbl) > BASE_TOL, rowb)

        # reference parts nothing compared
        skipped = [k for k in rp if k not in done]
        for k in skipped:
            if k in NOT_COMPARED:
                continue
            if k in TAGS:
                continue
            missing(k, frame, width, "android", "reference part with no comparison rule")
        p(f"  not compared (decoration, by name): {', '.join(sorted(k for k in skipped if k in NOT_COMPARED))}")

        # ---- images
        ri = Image.open(out / f"reference-{tag}.png").convert("RGB")
        ai = Image.open(out / f"android-{tag}.png").convert("RGB")
        p(f"  image sizes ref {ri.size} android {ai.size}")
        w_, h_ = max(ri.width, ai.width), max(ri.height, ai.height)
        sbs = Image.new("RGB", (w_ * 2 + 30, h_), (250, 249, 245))
        sbs.paste(ri, (0, 0)); sbs.paste(ai, (w_ + 30, 0)); sbs.save(out / f"sidebyside-{tag}.png")
        a2 = Image.new("RGB", (w_, h_), (255, 255, 255)); a2.paste(ai, (0, 0))
        r2 = Image.new("RGB", (w_, h_), (255, 255, 255)); r2.paste(ri, (0, 0))
        ImageChops.difference(r2, a2).point(lambda v: min(255, v * 4)).save(out / f"diff-{tag}.png")

        def at(img, x, y):
            return img.getpixel((min(img.width - 1, max(0, int(round(x * 2)))), min(img.height - 1, max(0, int(round(y * 2))))))

        def sample(label, x, y, img_b=None):
            c1, c2 = at(ri, x, y), at(ai, x, y)
            d = max(abs(i - j) for i, j in zip(c1, c2))
            judge("colour", label, frame, width, d > COLOUR_TOL, f"  {label:<26}{str(c1):<34}{str(c2):<34}{d:<30}")

        def most(img, box, key):
            x0, y0 = int(box[0] * 2), int(box[1] * 2)
            px = [img.getpixel((x, y)) for x in range(max(0, x0), min(img.width, int((box[0] + box[2]) * 2)))
                  for y in range(max(0, y0), min(img.height, int((box[1] + box[3]) * 2)))]
            return min(px, key=key)

        def sample_core(label, box, key):
            c1, c2 = most(ri, box, key), most(ai, box, key)
            d = max(abs(i - j) for i, j in zip(c1, c2))
            judge("colour", label, frame, width, d > COLOUR_TOL, f"  {label:<26}{str(c1):<34}{str(c2):<34}{d:<30}")

        p(f"  {'colour sample':<26}{'reference RGB':<34}{'android RGB':<34}{'max channel delta':<30}")
        hr = rp["hero"]
        for nm, (x, y) in {"hero wash TL": (hr["x"] + 14, hr["y"] + 14), "hero wash TR": (hr["x"] + hr["w"] - 14, hr["y"] + 14),
                           "hero wash BL": (hr["x"] + 14, hr["y"] + hr["h"] - 14), "hero wash BR": (hr["x"] + hr["w"] - 14, hr["y"] + hr["h"] - 14),
                           "hero wash centre-left": (hr["x"] + 14, hr["y"] + hr["h"] / 2)}.items():
            sample(nm, x, y)
        # the headline's wash: the most orange pixel in a window around the italic's bottom centre
        em = r.get("em")
        if em:
            cx = em["x"] + em["w"] / 2
            sample_core("headline underline", (cx - 30, em["y"] + em["h"] - 6, 60, 10), key=lambda c: -(c[0] - c[2]))
        eb = rp["seg.self.eyebrow"]
        sample_core("eyebrow ink (segment)", (eb["x"], eb["y"], rt["seg.self.eyebrow"]["glyph"]["w"], eb["h"]), key=lambda c: c[0] + c[1] + c[2])
        for nm in ["seg.self.opt0", "seg.partner.opt0", "seg.place.opt0", "seg.time.opt0", "seg.self.opt2"]:
            if nm in rp:
                b = rp[nm]
                sample(f"{nm} left", b["x"] + 7, b["y"] + b["h"] / 2); sample(f"{nm} right", b["x"] + b["w"] - 7, b["y"] + b["h"] / 2)
        for i in range(3):
            n = f"vibe.tile{i}"
            if n in rp:
                b = rp[n]
                sample(f"{n} top-left", b["x"] + 8, b["y"] + 8); sample(f"{n} bottom-left", b["x"] + 8, b["y"] + b["h"] - 8)
                sample(f"{n} right", b["x"] + b["w"] - 8, b["y"] + 8)
        for n in ["charm00", "charm03"]:
            if n in rp:
                b = rp[n]
                sample(f"{n} top", b["x"] + 8, b["y"] + 8); sample(f"{n} bottom", b["x"] + 8, b["y"] + b["h"] - 8)
                sample(f"{n} border", b["x"] + 0.75, b["y"] + b["h"] / 2)
        nx = rp["next"]
        sample("next fill TL", nx["x"] + 8, nx["y"] + 8); sample("next fill BR", nx["x"] + nx["w"] - 8, nx["y"] + nx["h"] - 8)
        sd = rp["send"]
        sample("send left", sd["x"] + 14, sd["y"] + sd["h"] / 2); sample("send right", sd["x"] + sd["w"] - 14, sd["y"] + sd["h"] / 2)
        sample("send top-left", sd["x"] + 22, sd["y"] + 8); sample("send bottom-right", sd["x"] + sd["w"] - 22, sd["y"] + sd["h"] - 8)
        if "error" in rp:
            e = rp["error"]; sample("error fill", e["x"] + 4, e["y"] + e["h"] / 2)
        for n in ["place.input", "time.input"]:
            if n in rp:
                b = rp[n]; sample(f"{n} border", b["x"] + 1.0, b["y"] + b["h"] / 2); sample(f"{n} fill", b["x"] + 8, b["y"] + b["h"] / 2)
        tb = rp["tabbar"]; sample("tabbar fill", tb["x"] + 4, tb["y"] + 4)
        p()

verdict = (f"{'FAIL' if fails else 'PASS'}: {fails} check(s) over tolerance of {checks} "
           f"(box > {BOX_TOL} dp, baseline > {BASE_TOL} dp, colour > {COLOUR_TOL} per channel); {decided_n} DECIDED difference(s) listed above")
(out / "compare.txt").write_text("\n".join(lines + ["", verdict]), encoding="utf8")
for d in defects[:200]:
    print("DEFECT " + d)
if len(defects) > 200:
    print(f"... and {len(defects) - 200} more in compare.txt")
print(verdict)
sys.exit(1 if fails else 0)
