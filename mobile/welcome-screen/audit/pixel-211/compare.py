"""Compares the rendered reference with Android's Robolectric render of Date 03's surfaces (SHOWUP-211, I'm here).

Usage:  python -P compare.py <out_dir>
Reads   <out_dir>/reference.json, reference-<case>.png     (render_reference.js, Chrome)
        <out_dir>/android-<case>.json, android-<case>.png   (ImHerePixelProbe, under -Pevidence)
Writes  <out_dir>/sidebyside-<case>.png, diff-<case>.png, compare.txt; prints the tables.

Boxes are in dp (CSS px = dp: Chrome at deviceScaleFactor 2, Robolectric xhdpi = 2.0), each from its case's surface (the
bar, the sheet's panel, the scanner under the status bar, N's card). The thresholds are pixel-201's:
  - a box over 1 dp off (x, y, w or h) is a defect;
  - a first baseline over 0.5 dp off is a defect;
  - a colour sample over 2 per channel off is a defect.
Text is matched by its string on both sides -- a string drawn on one side and not the other is a defect too (copy
drift), unless listed in UNMEASURED with the reason it cannot be read off that side. A text compares its first baseline
(0.5 dp) and, where it is a block of its own (a heading, a paragraph), its line box's top and height (1 dp: the height
is its line count times its line height, so a different line break fails it). Its glyph run -- x and width -- is held
to 1 dp or 2 % of the run, whichever is larger: Robolectric draws text with HINTED advances (the debug gallery's header
says so), and the same strings in Chrome with the app's own font files measure exactly as with Google's (fontdiag, in
PIXEL-211.md), so a long run's width says how Robolectric rounds glyph advances, not where the layout put the text.
The 2 % is for the width, and for the x of a run whose left edge moves with its width (centred, right-aligned, or in a
box centred on its content). A run ANCHORED at its left -- the reference measures that per text, by widening it in Chrome
and seeing whether its left moves -- keeps x at the strict 1 dp: hinted advances cannot move its start.
SHELL texts are another ticket's component around this one's (Date 01's card shell around N): drawn on both sides and
printed, not gated.
Exit code: 0 when every check holds, 1 on any breach (this is the gate). Needs Pillow.
"""
import json, sys
from pathlib import Path
from PIL import Image, ImageChops

BOX_DP, BASELINE_DP, COLOUR = 1.0, 0.5, 2
RUN_SHARE = 0.02  # a glyph run's x / width: max(BOX_DP, 2 % of the run) -- Robolectric's hinted advances, see above

SHEET_TAGS = {
    "panel": "@pane", "circle": "imhere:circle", "primary": "imhere:primary", "secondary": "imhere:secondary",
    "quiet": "imhere:quiet", "codecard": "imhere:code-card", "code": "imhere:code", "pill": "imhere:confirmed",
    "icebreaker": "imhere:ice-breaker",
}
SCANNER_TAGS = {
    "close": "imhere:scanner-close", "viewfinder": "imhere:viewfinder", "line": "imhere:scan-line",
    "error": "imhere:scan-error", "retry": "imhere:scan-retry",
}
# Reference part name -> where Android has it: a test tag, "@pane" (the sheet's pane), or "@scan:<rule>" (read off the
# PNG, for a control drawn inside a subtree whose nodes carry no tag: K's and M's buttons in DrawnSmall's cleared
# subtree -- their labels are still compared as text, the unmerged tree keeps cleared nodes). A part the reference has and this map does
# not name is listed under NOT_COMPARED with the reason.
PARTS = {
    "bar-open": {"bar": "imhere:bar", "tile": "imhere:bar-tile", "button": "imhere:bar-button"},
    "bar-before": {"bar": "imhere:bar", "tile": "imhere:bar-tile", "button": "imhere:bar-button"},
    "bar-closed": {"bar": "imhere:bar", "tile": "imhere:bar-tile", "button": "imhere:bar-scan"},
    "status-k": {"bar": "end:bar", "tile": "end:bar-tile", "partner": "@scan:partner", "end": "@scan:end"},
    "status-m": {"bar": "end:bar", "tile": "end:bar-tile", "end": "@scan:end"},
    "scanner-O": SCANNER_TAGS, "scanner-P": SCANNER_TAGS,
    "card-N": {"card": "date:arrival-card", "imhere": "date:im-here-tap", "scan": "date:im-here-scan"},
}
NOT_COMPARED = {
    "grabber": "the sheet's grabber is Search's ModalShell (built and audited with Search); it carries no semantics",
    "rail": "N's 4 px rail is Date 01's card shell; sampled for colour, not boxed",
    "preview": "N's preview panel is Date 01's card shell; its text is compared",
}
# Strings that cannot be read off one side, and why. Everything else must be drawn on both.
UNMEASURED = {
    "L": "N's avatar initial: the reference's Avatar draws Leonie's photo (photoFor), the sample date has no photo URL",
}
# Date 01's HoistedCoordinate around N: its badge, name, pill and time line are measured and printed, not gated here.
SHELL = {"card-N": {"1", "Leonie", "IS HERE", "is here · 18:52"}}

# Colour samples: (name, anchor, fx, fy, dx, dy, mode). The anchor is a part name or "text:<string>"; the point is
# anchor.x + fx * w + dx, anchor.y + fy * h + dy, in dp from the surface. mode "px" reads that pixel; "max" the
# brightest pixel of the anchor's box (a light glyph's core on a dark fill).
SHEET_COLOURS = [
    ("panel fill", "panel", 0, 0, 12, 30, "px"),
    ("circle tint", "circle", 0, 0.5, 5, 0, "px"),
    ("primary left", "primary", 0, 0.5, 10, 0, "px"), ("primary right", "primary", 1, 0.5, -10, 0, "px"),
    ("primary top-left", "primary", 0, 0, 24, 6, "px"), ("primary bottom-right", "primary", 1, 1, -24, -6, "px"),
    ("secondary fill", "secondary", 0, 0.5, 8, 0, "px"),
    ("code card fill", "codecard", 0, 0, 8, 30, "px"),
    ("pill fill", "pill", 0, 0.5, 5, 0, "px"),
    ("ice breaker top", "icebreaker", 0.5, 0, 0, 5, "px"), ("ice breaker bottom", "icebreaker", 0.5, 1, 0, -5, "px"),
]
SCANNER_COLOURS = [
    # Fractions of each side's own ground box (the gradient is defined in them), at points no content covers on
    # either side: the reference's box includes the mocked 54 status bar, the app's does not.
    ("ground left", "@ground", 0.05, 0.5, 0, 0, "px"), ("ground right", "@ground", 0.95, 0.5, 0, 0, "px"),
    ("ground upper left", "@ground", 0.05, 0.3, 0, 0, "px"), ("ground upper right", "@ground", 0.95, 0.15, 0, 0, "px"),
    ("ground bottom", "@ground", 0.5, 0.97, 0, 0, "px"),
    ("close fill", "close", 0.5, 0.12, 0, 0, "px"),
    ("viewfinder fill", "viewfinder", 0.5, 0.25, 0, 0, "px"),
    ("line core", "line", 0.5, 0.5, 0, 0, "px"),
    ("error box fill", "error", 0, 0.5, 5, 0, "px"),
    ("retry left", "retry", 0, 0.5, 10, 0, "px"), ("retry right", "retry", 1, 0.5, -10, 0, "px"),
]
COLOURS = {
    "bar-open": [("bar fill", "bar", 0, 0.5, 6, 0, "px"), ("tile fill", "tile", 0, 0.5, 5, 0, "px"),
                 ("button left", "button", 0, 0.5, 10, 0, "px"), ("button right", "button", 1, 0.5, -10, 0, "px"),
                 ("label core", "text:I’m here", 0, 0, 0, 0, "max")],
    "bar-before": [("bar fill", "bar", 0, 0.5, 6, 0, "px"), ("tile fill", "tile", 0, 0.5, 5, 0, "px"),
                   ("button fill", "button", 0, 0.5, 8, 0, "px"), ("label core", "text:From 18:50", 0, 0, 0, 0, "max")],
    "bar-closed": [("bar fill", "bar", 0, 0.5, 6, 0, "px"), ("tile fill", "tile", 0, 0.5, 5, 0, "px"),
                   ("scan fill", "button", 0, 0.5, 9, 0, "px")],
    "status-k": [("bar fill", "bar", 0.5, 0, 0, 5, "px"), ("tile fill", "tile", 0, 0.5, 4, 0, "px"),
                 ("partner fill", "partner", 0, 0.5, 12, 0, "px"), ("end fill", "end", 0, 0.5, 10, 0, "px")],
    "status-m": [("bar fill", "bar", 0.5, 0, 0, 5, "px"), ("tile fill", "tile", 0, 0.5, 4, 0, "px"),
                 ("end fill", "end", 0, 0.5, 10, 0, "px")],
    "scanner-O": SCANNER_COLOURS, "scanner-P": SCANNER_COLOURS,
    "card-N": [("card fill", "card", 0.5, 0, 0, 12, "px"), ("rail", "card", 0.5, 0, 0, 3, "px"),
               ("I'm here fill", "imhere", 0, 0.5, 12, 0, "px"), ("scan fill", "scan", 0, 0.5, 10, 0, "px"),
               ("preview tint", "text:Leonie is here at your meeting point.", 1, 0.5, 8, 0, "px")],
}
VIOLET = (0x81, 0x2A, 0xEC)


def parts_for(case):
    return SHEET_TAGS if case.startswith("sheet-") else PARTS[case]


def colours_for(case):
    return SHEET_COLOURS if case.startswith("sheet-") else COLOURS[case]


def scan_box(img, origin, bar, rule, other=None):
    """A control drawn with no semantics, read off its pixels: the bounding box (dp, from the surface) of the solid-violet
    pixels -- K's `{name} is here` fill in the bar's left half; End date's border and label right of it (or in M's right
    half). Within 12 per channel of #812AEC, so a glow or an anti-aliased edge never counts. Same rule on both sides."""
    ox, oy = origin["x"], origin["y"]
    x0, x1 = bar["x"], bar["x"] + bar["w"]
    y0, y1 = bar["y"], bar["y"] + bar["h"]
    if rule == "partner":
        x1 = bar["x"] + bar["w"] / 2
        y0 = bar["y"] + 52
    elif other is not None:
        x0 = other["x"] + other["w"] + 2
        y0 = bar["y"] + 52
    else:
        x0 = bar["x"] + bar["w"] / 2
    xs, ys = [], []
    for py in range(int((oy + y0) * 2), int((oy + y1) * 2)):
        for px in range(int((ox + x0) * 2), int((ox + x1) * 2)):
            c = img.getpixel((px, py))
            if max(abs(c[i] - VIOLET[i]) for i in range(3)) <= 12:
                xs.append(px); ys.append(py)
    if not xs:
        return None
    return {"x": min(xs) / 2 - ox, "y": min(ys) / 2 - oy, "w": (max(xs) + 1 - min(xs)) / 2, "h": (max(ys) + 1 - min(ys)) / 2}


def main(out):
    ref_all = json.loads((out / "reference.json").read_text(encoding="utf8"))
    lines, fails = [], 0

    def p(s=""):
        print(s); lines.append(s)

    p(f"reference: Chrome {ref_all.get('chrome')}; Android: Robolectric NATIVE, xhdpi")
    for case, r in ref_all.items():
        if case == "chrome":
            continue
        a = json.loads((out / f"android-{case}.json").read_text(encoding="utf8"))
        ri = Image.open(out / f"reference-{case}.png").convert("RGB")
        ai = Image.open(out / f"android-{case}.png").convert("RGB")
        p(f"=== {case}")
        # Boxes: every part the reference names.
        abox = {}
        for name, src in parts_for(case).items():
            if src == "@pane":
                abox[name] = a["pane"]
            elif src.startswith("@scan:"):
                continue
            elif src in a["tags"]:
                abox[name] = a["tags"][src]
        rbar, abar = r["parts"].get("bar"), abox.get("bar")
        for rule in ("partner", "end"):
            if parts_for(case).get(rule) == "@scan:" + rule:
                abox[rule] = scan_box(ai, a["origin"], abar, rule, abox.get("partner"))
                r_scan = scan_box(ri, r["origin"], rbar, rule, r.get("_scan_partner"))
                if rule == "partner":
                    r["_scan_partner"] = r_scan
                # Like for like: the reference's button read by the same pixel rule as Android's.
                r["parts"][rule] = r_scan
        p(f"{'part':<12}{'ref x,y,w,h':<34}{'android x,y,w,h':<34}{'delta':<28}verdict")
        for name, rb in r["parts"].items():
            if name.startswith("_"):
                continue
            if name in NOT_COMPARED:
                p(f"{name:<12}not compared: {NOT_COMPARED[name]}")
                continue
            ab = abox.get(name)
            if rb is None or ab is None:
                fails += 1
                p(f"{name:<12}missing on {'android' if ab is None else 'reference'}  DEFECT")
                continue
            rv = [rb[k] for k in "xywh"]; av = [ab[k] for k in "xywh"]
            d = [x - y for x, y in zip(av, rv)]
            bad = any(abs(v) > BOX_DP for v in d); fails += bad
            p(f"{name:<12}{','.join(f'{v:7.2f}' for v in rv):<34}{','.join(f'{v:7.2f}' for v in av):<34}"
              f"{','.join(f'{v:6.2f}' for v in d):<28}{'DEFECT' if bad else 'ok'}")
        # Texts, matched by string.
        p("texts (glyph x, w; first baseline; block: top, height):")
        atexts = list(a["texts"])
        def norm(s): return " ".join(s.split())
        seen_ref = set()
        for t in r["texts"]:
            s = norm(t["text"])
            seen_ref.add(s)
            cands = [x for x in atexts if norm(x["text"]) == s]
            if not cands:
                if s in UNMEASURED:
                    p(f"  {s[:44]!r:<48} not on Android: {UNMEASURED[s]}")
                else:
                    fails += 1
                    p(f"  {s[:44]!r:<48} DRAWN BY THE REFERENCE ONLY  DEFECT")
                continue
            at = min(cands, key=lambda x: abs(x["baseline"] - t["baseline"]))
            atexts.remove(at)
            run = max(BOX_DP, RUN_SHARE * t["glyph"]["w"])
            x_tol = BOX_DP if t.get("anchored") else run
            checks = [("x", t["glyph"]["x"], at["glyph"]["x"], x_tol), ("w", t["glyph"]["w"], at["glyph"]["w"], run),
                      ("base", t["baseline"], at["baseline"], BASELINE_DP)]
            if t["block"]:
                checks += [("top", t["box"]["y"], at["box"]["y"], BOX_DP), ("h", t["box"]["h"], at["box"]["h"], BOX_DP)]
            bad = [c for c in checks if abs(c[2] - c[1]) > c[3]]
            detail = ("anchored  " if t.get("anchored") else "") + "  ".join(f"{n} {rv:.2f}/{av:.2f}" for n, rv, av, _ in checks)
            if s in SHELL.get(case, ()):
                p(f"  {s[:44]!r:<48} {detail}  shell, not gated{' (' + ','.join(c[0] for c in bad) + ' over)' if bad else ''}")
                continue
            fails += len(bad)
            p(f"  {s[:44]!r:<48} {detail}  {'DEFECT ' + ','.join(c[0] for c in bad) if bad else 'ok'}")
        for at in atexts:
            s = norm(at["text"])
            if s in UNMEASURED:
                p(f"  {s[:44]!r:<48} not in the reference: {UNMEASURED[s]}")
                continue
            fails += 1
            p(f"  {s[:44]!r:<48} DRAWN BY ANDROID ONLY  DEFECT")
        # Colours.
        p("colours (ref RGB | android RGB | max channel delta):")
        rtext = {norm(t["text"]): t["glyph"] for t in r["texts"]}
        atext = {norm(t["text"]): t["glyph"] for t in a["texts"]}
        for name, anchor, fx, fy, dx, dy, mode in colours_for(case):
            def box_of(side_parts, side_text, ground):
                if anchor == "@ground":
                    return ground
                if anchor.startswith("text:"):
                    return side_text.get(anchor[5:])
                return side_parts.get(anchor)
            rb = box_of(r["parts"], rtext, r.get("ground"))
            ab = box_of(abox, atext, {"x": 0, "y": 0, "w": a["origin"]["w"], "h": a["origin"]["h"]})
            if rb is None or ab is None:
                if anchor not in r["parts"] and not anchor.startswith(("text:", "@")):
                    continue  # this sheet has no such part (a pill only on H, a card only on Q)
                fails += 1
                p(f"  {name:<22} anchor {anchor} missing  DEFECT"); continue
            def sample(img, origin, b):
                if mode == "max":
                    x0, y0 = int((origin["x"] + b["x"]) * 2), int((origin["y"] + b["y"]) * 2)
                    pts = [img.getpixel((x, y)) for x in range(x0, int((origin["x"] + b["x"] + b["w"]) * 2))
                           for y in range(y0, int((origin["y"] + b["y"] + b["h"]) * 2))]
                    return max(pts, key=sum)
                x = origin["x"] + b["x"] + fx * b["w"] + dx
                y = origin["y"] + b["y"] + fy * b["h"] + dy
                return img.getpixel((int(round(x * 2)), int(round(y * 2))))
            c1, c2 = sample(ri, r["origin"], rb), sample(ai, a["origin"], ab)
            d = max(abs(i - j) for i, j in zip(c1, c2)); bad = d > COLOUR; fails += bad
            p(f"  {name:<22}{str(c1):<18}{str(c2):<18}{d:>3}  {'DEFECT' if bad else 'ok'}")
        # Pictures: each side cropped at its surface, side by side and differenced.
        def crop(img, origin, stage):
            x, y = int(origin["x"] * 2), int(origin["y"] * 2)
            return img.crop((x, y, x + int(origin["w"] * 2), int(stage["h"] * 2)))
        rc, ac = crop(ri, r["origin"], r["stage"]), crop(ai, a["origin"], a["stage"])
        w, h = max(rc.width, ac.width), max(rc.height, ac.height)
        sbs = Image.new("RGB", (w * 2 + 30, h), (250, 249, 245)); sbs.paste(rc, (0, 0)); sbs.paste(ac, (w + 30, 0))
        sbs.save(out / f"sidebyside-{case}.png")
        r2 = Image.new("RGB", (w, h), (255, 255, 255)); r2.paste(rc, (0, 0))
        a2 = Image.new("RGB", (w, h), (255, 255, 255)); a2.paste(ac, (0, 0))
        ImageChops.difference(r2, a2).point(lambda v: min(255, v * 4)).save(out / f"diff-{case}.png")
        p()
    verdict = (f"{'FAIL' if fails else 'PASS'}: {fails} check(s) over tolerance "
               f"(box > {BOX_DP} dp, baseline > {BASELINE_DP} dp, colour > {COLOUR} per channel, or a string on one side only)")
    print(verdict)
    (out / "compare.txt").write_text("\n".join(lines + [verdict]), encoding="utf8")
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main(Path(sys.argv[1])))
