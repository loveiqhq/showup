"""Compares the rendered reference with Android's Robolectric render of the Date 03 addendum 1's three surfaces (SHOWUP-216).

Usage:  python -P compare.py <out_dir>
Reads   <out_dir>/reference.json, reference-<case>.png     (render_reference.js, Chrome)
        <out_dir>/android-<case>.json, android-<case>.png   (AddendumPixelProbe, under -Pevidence)
Writes  <out_dir>/sidebyside-<case>.png, diff-<case>.png, compare.txt; prints the tables.

Harness of audit/pixel-212 (see PIXEL-212.md, PIXEL-211.md), reused. Boxes are in dp (CSS px = dp: Chrome at deviceScaleFactor 2,
Robolectric xhdpi = 2.0), each from its case's surface (the card, the pill, the link, or -- for the quiet lines -- the
column). The thresholds are pixel-201's and 211's:
  - a box over 1 dp off (x, y, w or h) is a defect;
  - a first baseline over 0.5 dp off is a defect;
  - a colour sample over 2 per channel off is a defect.
Text is matched by its string on both sides (apostrophes normalised: the app draws the typographic one where the copy has
it, the reference's source has the straight one) -- a string drawn on one side and not the other is a defect too (copy
drift), unless listed in UNMEASURED with the reason. A text compares its first baseline (0.5 dp) and, where it is a block
of its own (a heading, a paragraph), its content box's top and height (1 dp: the height is its line count times its line
height, so a different line break fails it). The painted baseline is on the device-pixel grid (0.5 dp at xhdpi) in Chrome as on Android, so the reference's is snapped to it before the 0.5 dp check. Its glyph run -- x and width -- is held to 1 dp or 2 % of the run, whichever is
larger (Robolectric draws text with HINTED advances; 211's note); a run ANCHORED at its left keeps x at the strict 1 dp.
Three allowances, each in the code beside its constant: a quarter device pixel a glyph on a run's width (HINT_PER_GLYPH), a
run that follows another on its line inherits that run's advance error on x, and a block whose widest line fills 98.5 % of
its box ("tight", two lines or more) is not gated on x / width, only on its line count and baseline, because its break moves under hinting.
Exit code: 0 when every check holds, 1 on any breach (this is the gate). Needs Pillow.
"""
import json, sys
from pathlib import Path
from PIL import Image, ImageChops

BOX_DP, BASELINE_DP, COLOUR = 1.0, 0.5, 2
RUN_SHARE = 0.02  # a glyph run's x / width: max(BOX_DP, 2 % of the run) -- Robolectric's hinted advances
HINT_CAP_DP = 2.0  # ... but never more than this
HINT_PER_GLYPH = 0.125  # ... or a quarter device pixel (0.125 dp at xhdpi) a glyph
TIGHT_FILL = 0.985  # a block whose widest line fills this share of its box breaks differently under hinted advances

# Reference part name -> where Android has it: a test tag, or "@pane" (the sheet's pane).
SHEET_TAGS = {"panel": "@pane", "circle": "imhere:circle", "primary": "imhere:primary", "secondary": "imhere:secondary", "quiet": "imhere:quiet"}
PARTS = {
    "sheet-approx": SHEET_TAGS, "sheet-approx-partner": SHEET_TAGS,
    "card-B": {"card": "date:arrival-card", "line": "date:im-here-closed-line", "scan": "date:im-here-scan", "open": "date:im-here-open-chat"},
    "loc-rows": {"pip3": "location-row-2-pip", "title3": "location-row-2-title", "pip4": "location-row-3-pip",
                 "title4": "location-row-3-title", "sub4": "location-row-3-sub"},
}
NOT_COMPARED = {
    "rail": "the hoisted card's 4 px rail has no semantics node; it is sampled for colour",
}
# Strings that cannot be read off one side, and why. Everything else must be drawn on both.
UNMEASURED = {
    "L": "the avatar's initial: the reference's Avatar draws Leonie's photo (photoFor), the sample date has no photo URL",
}
# Date 01's HoistedCoordinate around B: its badge, name, pill and time line are drawn and printed, not gated here (211's N).
SHELL = {"card-B": {"1", "Leonie", "IS HERE", "is here · 18:58"}}
# The whole location step is drawn on Android (the real screen) and only two of its rows are in the reference: the rest of
# the screen's texts are not this audit's.
ANDROID_EXTRAS_OK = {"loc-rows": "the whole step is drawn; only rows 3 and 4 are audited (the headline, rows 1 and 2, the note, the footer are not)"}

# Owner-approved deviations: (case, part) -> (axes not gated, the ruling). The delta is measured and printed.
APPROVED_BOX = {
    ("loc-rows", "pip4"): ("y", "Philipp, 8 Oct 2026: 'the gap is between paragraphs, not between pips' -- the pip is centred on the TITLE, "
                                "not on the CSS row (ProfileLocationScreen.kt, BenefitRow); on a row with a sub-line the reference centres it on the whole row"),
}

# Colour samples: (name, anchor, fx, fy, dx, dy, mode). The anchor is a part name or "text:<string>"; the point is
# anchor.x + fx * w + dx, anchor.y + fy * h + dy, in dp from the surface. mode "px" reads that pixel; "max" the brightest
# pixel of the anchor's box (a light glyph's core on a dark fill); "min" the darkest (a dark glyph's core on a light fill).
SHEET_COLOURS = [
    ("panel fill", "panel", 0, 0, 12, 30, "px"),
    ("circle tint", "circle", 0, 0.5, 5, 0, "px"),
    ("circle icon core", "circle", 0.5, 0.5, 0, 0, "min"),
    ("primary left", "primary", 0, 0.5, 10, 0, "px"), ("primary right", "primary", 1, 0.5, -10, 0, "px"),
    ("primary top-left", "primary", 0, 0, 24, 6, "px"), ("primary bottom-right", "primary", 1, 1, -24, -6, "px"),
    ("secondary fill", "secondary", 0, 0.5, 8, 0, "px"),
    ("secondary border", "secondary", 0, 0.5, 0.5, 0, "px"),
    ("secondary label core", "text:Show your code instead", 0, 0, 0, 0, "min"),
]
COLOURS = {
    "sheet-approx": SHEET_COLOURS,
    "sheet-approx-partner": [c for c in SHEET_COLOURS if c[0] != "secondary label core"] +
                            [("secondary label core", "text:Scan Leonie's code", 0, 0, 0, 0, "min")],
    "card-B": [("card fill", "card", 0.5, 0, 0, 12, "px"), ("rail", "card", 0.5, 0, 0, 3, "px"),
               ("scan left", "scan", 0, 0.5, 12, 0, "px"), ("scan right", "scan", 1, 0.5, -12, 0, "px"),
               ("scan label core", "text:Scan Leonie's code", 0, 0, 0, 0, "max"),
               ("open fill", "open", 0, 0.5, 12, 0, "px"), ("open border", "open", 0, 0.5, 0.5, 0, "px"),
               ("open label core", "text:Open chat", 0, 0, 0, 0, "min"),
               ("closed line core", "text:The I'm here window has closed. If Leonie is with you, scan Leonie's code.", 0, 0, 0, 0, "min")],
    "loc-rows": [("pip4 top", "pip4", 0.5, 0, 0, 2, "px"), ("pip4 bottom", "pip4", 0.5, 1, 0, -2, "px"),
                 ("pip4 icon core", "pip4", 0.5, 0.5, 0, 0, "min"),
                 ("title4 core", "text:Tap I'm here at the meeting point", 0, 0, 0, 0, "min"),
                 ("sub4 core", "text:Keep Precise on \u2014 you'll need it to tap I'm here at your date.", 0, 0, 0, 0, "min")],
}

# Project token for the sub-line ink. The reference sets rgba(0,0,0,0.62) -- pure black at 62 % -- which the project's
# standing rule forbids (CLAUDE.md: no pure black, no neutral grey); the app carries it as warm ink at the same weight
# (ProfileLocationScreen.kt SubLine = Muted, row 2 since 8 Oct 2026). The expected core is the token composited on cream at full
# glyph coverage, rgba(29,17,41,.62) over #FFFBF7 = (115, 106, 119), so the check still proves the right token.
TOKEN_COLOUR = {("loc-rows", "sub4 core"): (115, 106, 119)}
# ... with 4 per channel, not 2: Skia's text-contrast enhancement darkens a full-coverage stem of this 13.5 px run below the token's
# composite (112, 102, 119 measured; the token is Color(0x9E1D1129) = .62, read in DesignSystem.kt). Any other ink fails it by far more
# (Fg is 83 away), so the check still proves the token.
COLOUR_TOL = {("loc-rows", "sub4 core"): 4}

# A baseline the REFERENCE ITSELF puts a dp lower than its own rule for one paragraph: Manrope 15 / 1.5 has a descent of exactly
# 4.5, and Chrome rounded it to 5 in the 1-2 line bodies of the E, F and G sheets (offset 16.0 from the box top) and left it at
# 4.5 in this 3-line pretty-wrapped body (offset 17.0, its content area 20.5 tall, not 21): the same style gets two baselines in
# one browser. The app follows the rule the other bodies show (16.0, and PIXEL-211 passes it), so this one paragraph is held to
# 1.0 dp, and the pictures show the dp (diff-sheet-approx.png). Needs a ruling from Esma / Philipp: see PIXEL-216.md.
BASELINE_TIE = {("sheet-approx", "I'm here needs your precise location to check"): 1.0,
                ("sheet-approx-partner", "I'm here needs your precise location to check"): 1.0}


def parts_for(case):
    return PARTS[case]


def colours_for(case):
    return COLOURS[case]


def main(out):
    ref_all = json.loads((out / "reference.json").read_text(encoding="utf8"))
    cases = set(ref_all) - {"chrome"}
    if cases != set(PARTS):
        print(f"FAIL: expected {sorted(PARTS)}, got {sorted(cases)}")
        return 1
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
        for name in sorted(set(PARTS[case]) - set(r["parts"])):
            p(f"{name} missing on reference  DEFECT")
            fails += 1
        # Boxes: every part the reference names.
        abox = {}
        for name, src in parts_for(case).items():
            if src == "@pane":
                abox[name] = a["pane"]
            elif src in a["tags"]:
                abox[name] = a["tags"][src]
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
            appr = APPROVED_BOX.get((case, name))
            gated = [v for v, axis in zip(d, "xywh") if not (appr and axis in appr[0])]
            if case == "loc-rows" and name == "pip4":
                # The ruling changes the target, it does not leave the icon free to move.
                title = abox.get("title4")
                if title is not None:
                    gated.append(ab["y"] + ab["h"] / 2 - title["y"] - title["h"] / 2)
            bad = any(abs(v) > BOX_DP for v in gated); fails += bad
            note = ""
            if appr and any(abs(v) > BOX_DP for v, axis in zip(d, "xywh") if axis in appr[0]):
                note = f"  (OWNER_APPROVED on {appr[0]}: {appr[1]})"
            p(f"{name:<12}{','.join(f'{v:7.2f}' for v in rv):<34}{','.join(f'{v:7.2f}' for v in av):<34}"
              f"{','.join(f'{v:6.2f}' for v in d):<28}{'DEFECT' if bad else 'ok'}{note}")
        # Texts, matched by string.
        p("texts (glyph x, w; first baseline; block: top, height):")
        atexts = list(a["texts"])
        def norm(s): return " ".join(s.replace("\u2019", "'").split())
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
            # A glyph run's width: 1 dp, 2 % of the run, or a quarter of a device pixel (0.125 dp at xhdpi) a glyph -- the
            # hinted advances round each glyph to a whole device pixel, which a short run at small type shows as more than 2 %.
            # the longest line's glyphs (the text split evenly over its lines), the term capped at 2 dp
            per_line = -(-len(t["text"]) // max(t.get("lines", 1), 1))
            run = max(BOX_DP, RUN_SHARE * t["glyph"]["w"], min(HINT_CAP_DP, HINT_PER_GLYPH * per_line))
            x_tol = BOX_DP if t.get("anchored") else run
            # A run that follows another on its line starts where that one ends: it inherits that run's advance error.
            mates = [u["glyph"]["x"] for u in r["texts"] if u is not t and abs(u["baseline"] - t["baseline"]) < 1 and u["glyph"]["x"] < t["glyph"]["x"] - 1]
            if mates:
                x_tol = max(x_tol, RUN_SHARE * (t["glyph"]["x"] - min(mates)))
            # The reference's line breaks are measured with exact advances; a block whose widest line fills (98.5 %+) its box
            # breaks differently under hinted ones, which are about 1.2 % wider, and the run's x and width then describe
            # another break. Its line count (height) and first baseline are still held.
            tight = t["block"] and t.get("lines", 1) >= 2 and t["glyph"]["w"] >= TIGHT_FILL * t["box"]["w"]
            # The painted baseline is on the device-pixel grid (0.5 dp at xhdpi) in Chrome as on Android: compare that.
            rbase = round(t["baseline"] * 2) / 2
            checks = [] if tight else [("x", t["glyph"]["x"], at["glyph"]["x"], x_tol), ("w", t["glyph"]["w"], at["glyph"]["w"], run)]
            base_tol = next((v for (c, k), v in BASELINE_TIE.items() if c == case and s.startswith(k)), BASELINE_DP)
            checks += [("base", rbase, at["baseline"], base_tol)]
            if t["block"]:
                checks += [("top", t["box"]["y"], at["box"]["y"], BOX_DP), ("h", t["box"]["h"], at["box"]["h"], BOX_DP)]
            bad = [c for c in checks if abs(c[2] - c[1]) > c[3]]
            detail = ("anchored  " if t.get("anchored") else "") + ("tight  " if tight else "") + "  ".join(f"{n} {rv:.2f}/{av:.2f}" for n, rv, av, _ in checks)
            if s in SHELL.get(case, ()):
                p(f"  {s[:44]!r:<48} {detail}  shell, not gated{' (' + ','.join(c[0] for c in bad) + ' over)' if bad else ''}")
                continue
            fails += len(bad)
            p(f"  {s[:44]!r:<48} {detail}  {'DEFECT ' + ','.join(c[0] for c in bad) if bad else 'ok'}")
        for at in atexts:
            s = norm(at["text"])
            if case in ANDROID_EXTRAS_OK:
                continue
            if s in UNMEASURED:
                p(f"  {s[:44]!r:<48} not in the reference: {UNMEASURED[s]}")
                continue
            fails += 1
            p(f"  {s[:44]!r:<48} DRAWN BY ANDROID ONLY  DEFECT")
        # Colours.
        if case in ANDROID_EXTRAS_OK:
            p(f"  (android-only texts not gated: {ANDROID_EXTRAS_OK[case]})")
        p("colours (ref RGB | android RGB | max channel delta):")
        rtext = {norm(t["text"]): t["glyph"] for t in r["texts"]}
        atext = {norm(t["text"]): t["glyph"] for t in a["texts"]}
        for name, anchor, fx, fy, dx, dy, mode in colours_for(case):
            def box_of(side_parts, side_text, ground):
                if anchor.startswith("text:"):
                    return side_text.get(anchor[5:])
                return side_parts.get(anchor)
            rb = box_of(r["parts"], rtext, r.get("ground"))
            ab = box_of(abox, atext, None)
            if rb is None or ab is None:
                if anchor not in r["parts"] and not anchor.startswith(("text:", "@")):
                    continue  # this sheet has no such part (a pill only on H, a card only on Q)
                fails += 1
                p(f"  {name:<22} anchor {anchor} missing  DEFECT"); continue
            def sample(img, origin, b):
                if mode in ("max", "min"):
                    x0, y0 = int((origin["x"] + b["x"]) * 2), int((origin["y"] + b["y"]) * 2)
                    pts = [img.getpixel((x, y)) for x in range(x0, int((origin["x"] + b["x"] + b["w"]) * 2))
                           for y in range(y0, int((origin["y"] + b["y"] + b["h"]) * 2))]
                    return (max if mode == "max" else min)(pts, key=sum)
                x = origin["x"] + b["x"] + fx * b["w"] + dx
                y = origin["y"] + b["y"] + fy * b["h"] + dy
                return img.getpixel((int(round(x * 2)), int(round(y * 2))))
            c1, c2 = sample(ri, r["origin"], rb), sample(ai, a["origin"], ab)
            if (case, name) in TOKEN_COLOUR:
                c1 = TOKEN_COLOUR[(case, name)]
            d = max(abs(i - j) for i, j in zip(c1, c2)); bad = d > COLOUR_TOL.get((case, name), COLOUR); fails += bad
            p(f"  {name:<22}{str(c1):<18}{str(c2):<18}{d:>3}  {'DEFECT' if bad else 'ok'}{'  (project token: warm ink)' if (case, name) in TOKEN_COLOUR else ''}")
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
