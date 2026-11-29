"""
verify-match-mate.py -- Date 10, Match Mate ice breakers (SHOWUP-201) against its ticket, the seed and spec R4 / R6,
on both apps and the server.

Reads the ticket's `## Copy -- final strings` section AT RUN TIME (design_handoff_showup/date/tickets/10-match-mate.md)
and checks that the eyebrow, title and button strings are literals of both apps' MatchMateCard, exactly. The question
line (`text_en`) is the list's, not the card's, so it is not a literal.

Then:
- the seed: the server migration's 40 rows equal ice-breakers.json (id, text_en, null text_de, active), and
  ice-breakers.md lists the same 40 texts;
- the event: both DateAnalytics name ice_breaker_next_tapped with exactly date_id, ice_breaker_id, seconds_shown and the
  stamp; no `text` / `question` key; match_mate_tab_opened / match_mate_item_used appear in no code (comments may);
- one MatchMateCard per platform; Next card uses controlHeightMedium;
- NO swap animation (Esma, 29 Nov: "Exactly the reference") and NO clip on the panel (the Next card glow paints past it);
- the card's numbers, one by one, each read from the construct it is attached to (spec R4).

Every group is run once more against a deliberately broken input and must report it.
"""
import io
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
MOBILE = os.path.dirname(HERE)
ROOT = os.path.dirname(os.path.dirname(MOBILE))
HANDOFF = os.path.join(ROOT, "design_handoff_showup", "date")
TICKET = os.path.join(HANDOFF, "tickets", "10-match-mate.md")
SEED_JSON = os.path.join(HANDOFF, "ice-breakers.json")
SEED_MD = os.path.join(HANDOFF, "ice-breakers.md")
MIGRATION = os.path.join(ROOT, "src", "database", "migrations", "1717000040000-IceBreakers.ts")
KT_ROOT = os.path.join(MOBILE, "android-preview-project", "app", "src", "main", "java", "com", "showup")
SW = os.path.join(MOBILE, "ios-app", "ShowUpWelcome")

EVENT = "ice_breaker_next_tapped"
PAYLOAD_KEYS = {"date_id", "ice_breaker_id", "seconds_shown"}
RETIRED = ("match_mate_tab_opened", "match_mate_item_used")

try:
    sys.stdout.reconfigure(encoding="utf-8")
except AttributeError:
    pass

failures = []
count = 0


def check(name, ok):
    global count
    count += 1
    print("  %s %s" % ("✓" if ok else "x", name))
    if not ok:
        failures.append(name)


def read(path):
    with io.open(path, encoding="utf-8") as f:
        return f.read()


def strip_comments(src):
    return re.sub(r"//[^\n]*|/\*.*?\*/", "", src, flags=re.S)


def app_files(root, suffix):
    out = []
    for d, _, names in os.walk(root):
        if os.sep + "build" in d or os.sep + ".build" in d:
            continue
        out += [os.path.join(d, n) for n in names if n.endswith(suffix)]
    return sorted(out)


# ---------------------------------------------------------------- source reading helpers

def call_at(code, name, anchor):
    """The smallest balanced `name( ... )` that contains `anchor`; '' when there is none. Strings are skipped."""
    best = ""
    for m in re.finditer(r"\b%s\(" % re.escape(name), code):
        depth, i, in_str = 0, m.end() - 1, False
        while i < len(code):
            c = code[i]
            if in_str:
                if c == "\\":
                    i += 1
                elif c == '"':
                    in_str = False
            elif c == '"':
                in_str = True
            elif c == "(":
                depth += 1
            elif c == ")":
                depth -= 1
                if depth == 0:
                    break
            i += 1
        text = code[m.start():i + 1]
        if depth == 0 and anchor in text and (not best or len(text) < len(best)):
            best = text
    return best


def between(code, start, end):
    """From `start` to the first `end` after it, both included; '' when either is missing."""
    a = code.find(start)
    if a < 0:
        return ""
    b = code.find(end, a + len(start))
    return code[a:b + len(end)] if b >= 0 else ""


# ---------------------------------------------------------------- the card's numbers (spec R4)

def kt_constructs(code):
    return {
        "card": call_at(code, "Card", "MATCH_MATE_CARD_TAG"),
        "eyebrow": call_at(code, "Eyebrow", '"Match Mate"'),
        "title": call_at(code, "Text", '"Ice breakers"'),
        "panel": call_at(code, "Column", "MATCH_MATE_PANEL_TAG"),
        "style": between(code, "private val QuestionStyle", "color = Fg,\n)"),
        "question": call_at(code, "Text", "MATCH_MATE_QUESTION_TAG"),
        "button": call_at(code, "PrimaryButton", "MATCH_MATE_BUTTON_TAG"),
        "arrow": call_at(code, "Icon", "BrandIcon.ArrowRight"),
    }


# (label, construct, pattern). Kotlin writes the CSS 16 + 1 px border as an inset of 17.
KT_RULES = [
    ("card padding 16 + 1 border = 17", "card", r"contentPadding\s*=\s*PaddingValues\(\s*17\.dp\s*\)"),
    ("eyebrow orange", "eyebrow", r"color\s*=\s*Orange\b"),
    ("eyebrow weight 800", "eyebrow", r"weight\s*=\s*FontWeight\.ExtraBold"),
    ("title 2 below the eyebrow", "title", r"padding\(\s*top\s*=\s*2\.dp\s*\)"),
    ("title 18", "title", r"fontSize\s*=\s*18\.sp"),
    ("title Lora 700", "title", r"fontFamily\s*=\s*Lora\s*,\s*fontWeight\s*=\s*FontWeight\.Bold"),
    ("panel 12 below the title", "panel", r"\.padding\(\s*top\s*=\s*12\.dp\s*\)"),
    ("panel padding 18", "panel", r"\.padding\(\s*18\.dp\s*\)"),
    ("panel radius 16", "panel", r"RoundedCornerShape\(\s*16\.dp\s*\)"),
    ("panel BlushWash", "panel", r"\.background\(\s*BlushWash\b"),
    ("question 22", "style", r"fontSize\s*=\s*22\.sp"),
    ("question line-height 1.3", "style", r"lineHeight\s*=\s*\(\s*22\s*\*\s*1\.3\s*\)\.sp"),
    ("question Lora italic 500", "style", r"fontFamily\s*=\s*Lora\s*,\s*fontStyle\s*=\s*FontStyle\.Italic\s*,\s*fontWeight\s*=\s*FontWeight\.Medium"),
    ("question minimum 86", "question", r"heightIn\(\s*min\s*=\s*86\.dp\s*\)"),
    ("button 16 below the question", "button", r"padding\(\s*top\s*=\s*16\.dp\s*\)"),
    ("button controlHeightMedium", "button", r"height\s*=\s*ComponentSizes\.controlHeightMedium\b"),
    ("button label 15", "button", r"labelSize\s*=\s*15\.sp"),
    ("button side padding 22", "button", r"horizontalPadding\s*=\s*22\.dp"),
    ("button sunset", "button", r"PrimaryButtonVariant\.Sunset"),
    ("button fillWidth false", "button", r"fillWidth\s*=\s*false"),
    ("button cssGradient true", "button", r"cssGradient\s*=\s*true"),
    ("arrow 14", "arrow", r"BrandIcon\.ArrowRight\s*,\s*14\.dp"),
    ("arrow stroke 2.4", "arrow", r"strokeWidth\s*=\s*2\.4f"),
]
# the shared eyebrow helper that carries 11 and the 0.08 px tracking (the card passes only colour and weight)
KT_EYEBROW_HELPER = [
    ("eyebrow 11", r"internal fun Eyebrow\([^)]*size:\s*Float\s*=\s*11f"),
    ("eyebrow tracking 0.08", r"letterSpacing\s*=\s*0\.08\.sp"),
]


def sw_constructs(code):
    return {
        "card": call_at(code, "Card", "EdgeInsets"),
        "eyebrow": call_at(code, "eyebrow", "MatchMateCopy.eyebrow"),
        "title": between(code, "Text(MatchMateCopy.title)", "VStack("),
        "panel": between(code, "VStack(alignment: .leading, spacing: 0)", ".padding(.top, 12)"),
        "question": between(code, "PrettyText(", ".fitAnchor(FitAnchorID.matchMateQuestion)"),
        "button": between(code, "PrimaryButton(", ".padding(.top, 16)"),
        "arrow": call_at(code, "BrandIconView", ".arrowRight"),
    }


SW_RULES = [
    ("card padding 16 + 1 border = 17", "card", r"EdgeInsets\(\s*top:\s*17,\s*leading:\s*17,\s*bottom:\s*17,\s*trailing:\s*17\s*\)"),
    ("eyebrow orange", "eyebrow", r"color:\s*\.liqOrange\b"),
    ("eyebrow weight 800", "eyebrow", r"weight:\s*\.heavy\b"),
    ("title 2 below the eyebrow", "title", r"\.padding\(\.top,\s*2\)"),
    ("title Lora 700 18", "title", r"F\.lora\(\s*18\s*,\s*bold:\s*true\s*\)"),
    ("panel 12 below the title", "panel", r"\.padding\(\.top,\s*12\)"),
    ("panel padding 18", "panel", r"\.padding\(18\)"),
    ("panel radius 16", "panel", r"RoundedRectangle\(\s*cornerRadius:\s*16\s*\)"),
    ("panel BlushWash", "panel", r"Color\.suGradBlush"),
    ("question Lora italic 500 22", "question", r"chatFont\(\s*PS\.loraMediumItalic\s*,\s*22\s*,\s*\.medium\s*\)"),
    ("question line-height 1.3", "question", r"lineHeight:\s*22\s*\*\s*1\.3\b"),
    ("question minimum 86", "question", r"minHeight:\s*86\b"),
    ("button 16 below the question", "button", r"\.padding\(\.top,\s*16\)"),
    ("button controlHeightMedium", "button", r"height:\s*ComponentSizes\.controlHeightMedium\b"),
    ("button label 15", "button", r"labelSize:\s*15\b"),
    ("button side padding 22", "button", r"horizontalPadding:\s*22\b"),
    ("button sunset", "button", r"variant:\s*\.sunset\b"),
    ("button fillWidth false", "button", r"fillWidth:\s*false"),
    ("button cssGradient true", "button", r"cssGradient:\s*true"),
    ("arrow 14", "arrow", r"size:\s*14\b"),
    ("arrow stroke 2.4", "arrow", r"stroke:\s*2\.4\b"),
]
SW_EYEBROW_HELPER = [
    ("eyebrow 11", r"func eyebrow\([^)]*size:\s*CGFloat\s*=\s*11\b"),
    ("eyebrow tracking 0.08", r"\.tracking\(\s*0\.08\s*\)"),
]


def number_failures(code, constructs_of, rules, helper_src, helper_rules):
    """The labels of every rule that does not hold, each read from its own construct (not a file-wide grep)."""
    parts = constructs_of(strip_comments(code))
    bad = ["%s: construct not found" % k for k, v in parts.items() if not v]
    for label, construct, pat in rules:
        if not re.search(pat, parts[construct]):
            bad.append(label)
    helper = strip_comments(helper_src)
    for label, pat in helper_rules:
        if not re.search(pat, helper):
            bad.append(label)
    return bad


# ---------------------------------------------------------------- no animation, no clip

KT_ANIMATION = re.compile(r"\banimate\w*As\w+\b|\banimate\w*\s*\(|\bAnimatedContent\b|\bCrossfade\b|\bAnimatedVisibility\b"
                          r"|\bupdateTransition\b|\banimateContentSize\b")
SW_ANIMATION = re.compile(r"\bwithAnimation\b|\.animation\(|\.transition\(|\.contentTransition\(")
KT_CLIP = re.compile(r"\.clip\(|\.clipToBounds\(")
SW_CLIP = re.compile(r"\.clipShape\(|\.clipped\(|\.cornerRadius\(|\.mask\(")


def hits(pattern, code):
    return [m.group(0) for m in pattern.finditer(strip_comments(code))]


# ---------------------------------------------------------------- the event and retired names

def kt_payload_keys(src):
    m = re.search(r"fun iceBreakerNextTapped\(.*?\)\s*=\s*ICE_BREAKER_NEXT_TAPPED to buildMap<String, Any>\s*\{(.*?)\n    \}",
                  strip_comments(src), flags=re.S)
    if not m:
        return None
    body = m.group(1)
    keys = set(re.findall(r'put\(\s*"(\w+)"', body))
    return keys, "putAll(Stamp.of(0))" in body


def sw_payload_keys(src):
    m = re.search(r"static func iceBreakerNextTapped\(.*?\{\s*\(iceBreakerNextTappedName,\s*\[(.*?)\]\.merging\(Stamp\.of\(0\)\)",
                  strip_comments(src), flags=re.S)
    if not m:
        return None
    return set(re.findall(r'"(\w+)"\s*:', m.group(1))), True


def event_problems(kt_src, sw_src):
    bad = []
    if not re.search(r'const val ICE_BREAKER_NEXT_TAPPED\s*=\s*"%s"' % EVENT, strip_comments(kt_src)):
        bad.append("Android names %s" % EVENT)
    if not re.search(r'static let iceBreakerNextTappedName\s*=\s*"%s"' % EVENT, strip_comments(sw_src)):
        bad.append("iOS names %s" % EVENT)
    for label, got in (("Android", kt_payload_keys(kt_src)), ("iOS", sw_payload_keys(sw_src))):
        if got is None:
            bad.append("%s: the payload builder was not found" % label)
            continue
        keys, stamped = got
        if keys != PAYLOAD_KEYS:
            bad.append("%s: payload keys are %s, want %s" % (label, sorted(keys), sorted(PAYLOAD_KEYS)))
        if not stamped:
            bad.append("%s: payload carries no stamp" % label)
        if keys & {"text", "question"}:
            bad.append("%s: the question text is in the payload" % label)
    return bad


def retired_hits(sources):
    """Every retired event name in code, comments aside."""
    return [(name, n) for n, src in sources.items() for r in RETIRED if r in strip_comments(src) for name in [r]]


# ---------------------------------------------------------------- the seed

def migration_rows(src):
    rows = []
    for m in re.finditer(r"\[\s*'(ib_\d+)'\s*,\s*('(?:[^'\\]|\\.)*'|\"(?:[^\"\\]|\\.)*\")\s*,?\s*\]", src):
        text = m.group(2)[1:-1]
        rows.append((m.group(1), re.sub(r"\\(.)", r"\1", text)))
    return rows


def json_rows(src):
    data = json.loads(src)["ice_breakers"]
    return [(r["id"], r["text_en"]) for r in data], all(r["text_de"] is None and r["active"] is True for r in data)


def md_rows(src):
    return [(m.group(1), m.group(2).strip()) for m in re.finditer(r"^\|\s*(ib_\d+)\s*\|\s*(.+?)\s*\|\s*$", src, flags=re.M)]


# ---------------------------------------------------------------- ticket copy

def ticket_copy(ticket):
    sec = ticket.split("## Copy", 1)[1].split("\n## ", 1)[0]
    pairs = re.findall(r"^- ([^:\n]+): `([^`]+)`", sec, flags=re.M)
    # the Question line is `text_en`, a column of the list, not a string of the card
    return [(label, s) for label, s in pairs if label != "Question"]


def literals(code):
    return set(re.findall(r'"((?:[^"\\]|\\.)*)"', strip_comments(code)))


def copy_missing(strings, code):
    lits = literals(code)
    return [s for s in strings if s not in lits]


def one_decl(code, kind):
    pat = r"\bfun MatchMateCard\(" if kind == "kt" else r"\bstruct MatchMateCard\b"
    return len(re.findall(pat, strip_comments(code)))


# ================================================================ read everything
kt_card_path = os.path.join(KT_ROOT, "date", "matchmate", "MatchMateCard.kt")
sw_card_path = os.path.join(SW, "MatchMateCard.swift")
kt_card = read(kt_card_path)
sw_card = read(sw_card_path)
kt_an = read(os.path.join(KT_ROOT, "date", "DateAnalytics.kt"))
sw_an = read(os.path.join(SW, "DateAnalytics.swift"))
kt_eyebrow_src = read(os.path.join(KT_ROOT, "date", "DateCards.kt"))
sw_eyebrow_src = read(os.path.join(SW, "DateCards.swift"))
kt_files = app_files(KT_ROOT, ".kt")
sw_files = app_files(SW, ".swift")
sources = {p: read(p) for p in kt_files + sw_files}
check("the sources were found (%d / %d)" % (len(kt_files), len(sw_files)), len(kt_files) >= 100 and len(sw_files) >= 100)

# ---- 1. the ticket's copy
ticket = read(TICKET)
copy = ticket_copy(ticket)
strings = [s for _, s in copy]
check("the ticket's copy section was read", [l for l, _ in copy] == ["Eyebrow", "Title", "Button"])
check("the ticket spells Match Mate, Ice breakers and Next card", strings == ["Match Mate", "Ice breakers", "Next card"])
check("every ticket string is a literal of Android's MatchMateCard, exactly", not copy_missing(strings, kt_card))
check("every ticket string is a literal of iOS's MatchMateCard, exactly", not copy_missing(strings, sw_card))

# ---- 2. one card per platform
check("Android: exactly one MatchMateCard (found %d)" % one_decl("\n".join(sources[p] for p in kt_files), "kt"),
      one_decl("\n".join(sources[p] for p in kt_files), "kt") == 1)
check("iOS: exactly one MatchMateCard (found %d)" % one_decl("\n".join(sources[p] for p in sw_files), "sw"),
      one_decl("\n".join(sources[p] for p in sw_files), "sw") == 1)

# ---- 3. the seed
mig_rows = migration_rows(read(MIGRATION))
js_rows, js_plain = json_rows(read(SEED_JSON))
md = md_rows(read(SEED_MD))
check("the migration holds 40 rows (found %d)" % len(mig_rows), len(mig_rows) == 40)
check("the migration's rows equal ice-breakers.json, id and text, in order", mig_rows == js_rows)
check("every seed row has text_de null and active true", js_plain)
check("ice-breakers.md lists the same 40 ids and texts as the json", md == js_rows)
check("the seed's ids are ib_001 .. ib_040, none repeated", [i for i, _ in js_rows] == ["ib_%03d" % n for n in range(1, 41)])

# ---- 4. the event
check("both DateAnalytics name %s with exactly date_id, ice_breaker_id, seconds_shown and the stamp" % EVENT,
      not event_problems(kt_an, sw_an))
check("no code names match_mate_tab_opened or match_mate_item_used (comments may)", not retired_hits(sources))

# ---- 5. no animation, no clip
check("Android's MatchMateCard uses no animation (animate*, AnimatedContent, Crossfade, AnimatedVisibility, updateTransition)",
      not hits(KT_ANIMATION, kt_card))
check("iOS's MatchMateCard uses no animation (withAnimation, .animation(, .transition(, .contentTransition()",
      not hits(SW_ANIMATION, sw_card))
check("Android's MatchMateCard clips nothing, so the glow paints past the panel", not hits(KT_CLIP, kt_card))
check("iOS's MatchMateCard clips nothing, so the glow paints past the panel", not hits(SW_CLIP, sw_card))

# ---- 6. the card's numbers
kt_bad = number_failures(kt_card, kt_constructs, KT_RULES, kt_eyebrow_src, KT_EYEBROW_HELPER)
sw_bad = number_failures(sw_card, sw_constructs, SW_RULES, sw_eyebrow_src, SW_EYEBROW_HELPER)
check("Android: all %d card numbers hold (%s)" % (len(KT_RULES) + len(KT_EYEBROW_HELPER), "; ".join(kt_bad) or "none off"), not kt_bad)
check("iOS: all %d card numbers hold (%s)" % (len(SW_RULES) + len(SW_EYEBROW_HELPER), "; ".join(sw_bad) or "none off"), not sw_bad)
check("Android: Next card uses ComponentSizes.controlHeightMedium",
      "controlHeightMedium" in kt_constructs(strip_comments(kt_card))["button"])
check("iOS: Next card uses ComponentSizes.controlHeightMedium",
      "controlHeightMedium" in sw_constructs(strip_comments(sw_card))["button"])

# ================================================================ it can fail: one mutation per group
check("the copy check reports a string changed in either card (mutation)",
      copy_missing(strings, kt_card.replace('"Next card"', '"Next Card"')) == ["Next card"]
      and copy_missing(strings, sw_card.replace('"Ice breakers"', '"Ice-breakers"')) == ["Ice breakers"]
      and copy_missing(strings, kt_card.replace('"Match Mate"', '// "Match Mate"')) == ["Match Mate"])
check("the ticket check reads an extra labelled line from the ticket (mutation)",
      len(ticket_copy(ticket + "")) == 3
      and len(ticket_copy(ticket.replace("- Button: `Next card`", "- Button: `Next card`\n- Footer: `More`"))) == 4)

check("the single-card check reports a second MatchMateCard (mutation)",
      one_decl(kt_card + "\nfun MatchMateCard(q: String) {}\n", "kt") == 2
      and one_decl(sw_card + "\nstruct MatchMateCard: View {}\n", "sw") == 2
      and one_decl("", "kt") == 0 and one_decl("// struct MatchMateCard", "sw") == 0)

mig = read(MIGRATION)
check("the seed check reports a changed migration text, a dropped row and a changed id (mutation)",
      migration_rows(mig.replace("best part of your week", "best part of the week")) != js_rows
      and migration_rows(mig.replace("['ib_040',", "['ib_040x',", 1)) != js_rows
      and migration_rows(mig.replace("  ['ib_001', 'What was the best part of your week so far?'],\n", "")) != js_rows)
check("the seed check reports a changed json text and a changed md text (mutation)",
      json_rows(read(SEED_JSON).replace("best part of your week", "best part of the week"))[0] != mig_rows
      and md_rows(read(SEED_MD).replace("| ib_002 |", "| ib_002x |")) != js_rows
      and md_rows(read(SEED_MD).replace("favourite way", "favorite way")) != js_rows)
check("the seed check reports an inactive row and a German text (mutation)",
      not json_rows(read(SEED_JSON).replace('"active": true', '"active": false', 1))[1]
      and not json_rows(read(SEED_JSON).replace('"text_de": null', '"text_de": "x"', 1))[1])

check("the event check reports an extra key, the question text, a missing key and a missing stamp on both apps (mutation)",
      any("payload keys" in b for b in event_problems(kt_an.replace('put("seconds_shown", secondsShown)', 'put("seconds_shown", secondsShown)\n        put("text", t)'), sw_an))
      and any("question text" in b for b in event_problems(kt_an, sw_an.replace('"date_id": dateId,', '"date_id": dateId,\n            "question": q,')))
      and any("payload keys" in b for b in event_problems(kt_an.replace('put("ice_breaker_id", iceBreakerId)', ""), sw_an))
      and any("payload keys" in b for b in event_problems(kt_an, sw_an.replace('"seconds_shown": secondsShown,', "")))
      and any("no stamp" in b for b in event_problems(kt_an.replace("putAll(Stamp.of(0))", ""), sw_an))
      and any("names" in b for b in event_problems(kt_an.replace('"ice_breaker_next_tapped"', '"x"'), sw_an))
      and any("names" in b for b in event_problems(kt_an, sw_an.replace('iceBreakerNextTappedName = "ice_breaker_next_tapped"', 'iceBreakerNextTappedName = "x"')))
      and any("not found" in b for b in event_problems("", sw_an)))
check("the retired-name check reports code that names a retired event and ignores a comment (mutation)",
      retired_hits({**sources, "x": 'val e = "match_mate_tab_opened"'})
      and retired_hits({**sources, "x": 'track("match_mate_item_used")'})
      and not retired_hits({"x": '// match_mate_tab_opened is retired\n/* match_mate_item_used */'}))

check("the animation check reports every forbidden construct, and ignores a comment (mutation)",
      all(hits(KT_ANIMATION, kt_card + "\n" + s) for s in (
          "val a by animateFloatAsState(1f)", "val c = animateColorAsState(x)", "AnimatedContent(q) {}", "Crossfade(q) {}",
          "AnimatedVisibility(v) {}", "val t = updateTransition(x)", "Modifier.animateContentSize()"))
      and all(hits(SW_ANIMATION, sw_card + "\n" + s) for s in (
          "withAnimation { q = n }", "x.animation(.easeIn, value: q)", "x.transition(.opacity)", "x.contentTransition(.opacity)"))
      and not hits(KT_ANIMATION, "// animateFloatAsState is not used\n/* Crossfade */")
      and not hits(SW_ANIMATION, "// withAnimation is not used"))
check("the clip check reports .clip( on Android and .clipShape(, .clipped( on the iOS panel, and ignores a comment (mutation)",
      hits(KT_CLIP, kt_card.replace(".background(BlushWash,", ".clip(RoundedCornerShape(16.dp)).background(BlushWash,"))
      and hits(SW_CLIP, sw_card.replace(".padding(18)", ".padding(18).clipShape(RoundedRectangle(cornerRadius: 16))"))
      and hits(SW_CLIP, sw_card.replace(".padding(18)", ".padding(18).clipped()"))
      and not hits(KT_CLIP, "// no .clip( here"))

# every number rule is shown to fail: take its own match out of the card and the rule's label must be reported
def cut_one(code, constructs_of, rule):
    """The code with the rule's first match removed from inside its own construct (the rest of the file untouched)."""
    stripped = strip_comments(code)
    part = constructs_of(stripped)[rule[1]]
    m = re.search(rule[2], part)
    return stripped.replace(part, part[:m.start()] + part[m.end():], 1) if part and m else None


def rules_all_detected(code, constructs_of, rules, helper_src, helper_rules):
    for rule in rules:
        mutated = cut_one(code, constructs_of, rule)
        if mutated is None or rule[0] not in number_failures(mutated, constructs_of, rules, helper_src, helper_rules):
            return False, rule[0]
    return True, ""


ok, which = rules_all_detected(kt_card, kt_constructs, KT_RULES, kt_eyebrow_src, KT_EYEBROW_HELPER)
check("Android: each of the %d card number rules reports itself when its value is taken out (mutation)%s"
      % (len(KT_RULES), "" if ok else " -- missed: " + which), ok)
ok, which = rules_all_detected(sw_card, sw_constructs, SW_RULES, sw_eyebrow_src, SW_EYEBROW_HELPER)
check("iOS: each of the %d card number rules reports itself when its value is taken out (mutation)%s"
      % (len(SW_RULES), "" if ok else " -- missed: " + which), ok)
check("the number check reports a changed value and a value that moved to another construct (mutation)",
      "question minimum 86" in number_failures(kt_card.replace("min = 86.dp", "min = 88.dp"), kt_constructs, KT_RULES, kt_eyebrow_src, KT_EYEBROW_HELPER)
      and "card padding 16 + 1 border = 17" in number_failures(kt_card.replace("PaddingValues(17.dp)", "PaddingValues(16.dp)"), kt_constructs, KT_RULES, kt_eyebrow_src, KT_EYEBROW_HELPER)
      and "arrow stroke 2.4" in number_failures(kt_card.replace("strokeWidth = 2.4f", "strokeWidth = 2f"), kt_constructs, KT_RULES, kt_eyebrow_src, KT_EYEBROW_HELPER)
      and "question line-height 1.3" in number_failures(sw_card.replace("22 * 1.3", "22 * 1.4"), sw_constructs, SW_RULES, sw_eyebrow_src, SW_EYEBROW_HELPER)
      and "panel padding 18" in number_failures(sw_card.replace(".padding(18)", ".padding(16)"), sw_constructs, SW_RULES, sw_eyebrow_src, SW_EYEBROW_HELPER)
      # a 16 that exists elsewhere in the file does not satisfy the panel radius
      and "panel radius 16" in number_failures(kt_card.replace("RoundedCornerShape(16.dp)", "RoundedCornerShape(12.dp)") + "\nval x = RoundedCornerShape(16.dp)\n",
                                               kt_constructs, KT_RULES, kt_eyebrow_src, KT_EYEBROW_HELPER)
      and "eyebrow 11" in number_failures(kt_card, kt_constructs, KT_RULES, kt_eyebrow_src.replace("size: Float = 11f", "size: Float = 12f"), KT_EYEBROW_HELPER)
      and "eyebrow tracking 0.08" in number_failures(sw_card, sw_constructs, SW_RULES, sw_eyebrow_src.replace(".tracking(0.08)", ".tracking(0.8)"), SW_EYEBROW_HELPER))

print("match-mate conformance: %d checks" % count)
if failures:
    for name in failures:
        print("  x " + name)
    sys.exit(1)
print("all passed")
