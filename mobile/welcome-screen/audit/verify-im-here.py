"""
verify-im-here.py -- Date 03, I'm here (SHOWUP-211) against its ticket and the registry, on both apps and the server.

Reads the ticket's `## Copy — final strings` AT RUN TIME (design_handoff_showup/date/tickets/03-im-here.md) and holds
both apps' ImHereCopy to it in both directions, as ImHereCopyTest / ImHereCopyTests do: every backticked string (its
apostrophes made typographic, which the ticket asks for; the bare `{name}` of N's name line left out) is a constant of
the copy table, and every constant of the table is a ticket string. Then:

  - the copy: typographic apostrophes, no pronoun standing in for `{name}`, no "check-in" wording; and no "check-in"
    wording in any string literal of either app outside the 48 h Check-In's own files, except the ALLOWED ones (out of
    this ticket's scope, each with its reason; an entry that no longer matches fails, so the list can only shrink)
  - parity: both copy tables hold the same constants with the same values in the same order, and the same italic runs
  - the retired events (`arrival_confirm_shown`, `arrival_undone`) and the retired entry `wrapup` are emitted nowhere in
    the server's src (migrations aside: schema history), Android or iOS; a test names one only where it asserts its
    absence
  - the arrival check-in's build is gone from both apps and the server (files, types, routes, the openapi contract), and
    `date_arrival_check_ins` is read by its retention job alone
  - events.json (the ticket's taxonomy) holds family M's five events; every client builder on both apps and the server's
    `arrivalConfirmedEvent` carries exactly the registry's fields (the apps add the class stamp), no client builds the
    server's event, and §41 / §52 / §53 / §54 are the registry's values on every platform that sends them
  - no event payload, push payload or the `imHere` response block carries a coordinate, an accuracy, a distance, the
    code or the other person's id (the backend's prohibited-fields list, and: the only id an event carries is date_id)
  - the registry stamp: the ticket's registry and taxonomy versions are those of enums.json, events.json, the server's
    copy and constant, and both apps' stamp
  - the location gate in `context="date"` (Search 04's screen, which blocks the Date screen while location is off, so
    I'm here can never be tapped without it; the ticket consumes it, not rebuilds it): every string of the kit excerpt
    (docs/superpowers/specs/kit/2026-11-10-date-gate-kit-excerpt.jsx), run by run, in both apps' location screens.
    Carried over from verify-arrival.py, which retired with the arrival check-in.

  - the precise-location reader is never faked (SHOWUP-216, addendum 1): MainActivity builds the I'm here model with
    `AndroidPreciseLocation` (never the dev demo or a lambda), no other main source implements `PreciseLocation`, the
    iOS model's default `precise:` is `CLPreciseLocation()`, and ShowUpWelcomeApp passes no `precise:` -- so a recording
    can switch Precise off in the system settings and see the sheet, and no dev path can answer for the OS. Android's
    `src/debug` is scanned for implementers too, no `ImHereModel(` call anywhere in the iOS app passes `precise:`, and the
    dev seam `devShowApproxSheet` has exactly one caller, inside MainActivity's `dateDemo`-gated frame check.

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
HANDOFF = os.path.join(ROOT, "design_handoff_showup")
TICKET = os.path.join(HANDOFF, "date", "tickets", "03-im-here.md")
EVENTS = os.path.join(HANDOFF, "tracking", "events.json")
ENUMS = os.path.join(HANDOFF, "tracking", "enums.json")
KIT = os.path.join(ROOT, "docs", "superpowers", "specs", "kit", "2026-11-10-date-gate-kit-excerpt.jsx")
APP = os.path.join(MOBILE, "android-preview-project", "app", "src")
KT_ROOT = os.path.join(APP, "main", "java", "com", "showup")
KT = os.path.join(KT_ROOT, "imhere")
SW = os.path.join(MOBILE, "ios-app", "ShowUpWelcome")
SW_TESTS = os.path.join(MOBILE, "ios-app", "ShowUpWelcomeTests")
PBXPROJ = os.path.join(MOBILE, "ios-app", "ShowUpWelcome.xcodeproj", "project.pbxproj")
OPENAPI = [os.path.join(ROOT, "openapi.json"),
           os.path.join(MOBILE, "ios-app", "ShowUpAPI", "Sources", "ShowUpAPI", "openapi.json")]
SRC = os.path.join(ROOT, "src")
SRV_TESTS = os.path.join(ROOT, "test")
SERVER_EVENTS = os.path.join(SRC, "modules", "analytics", "events", "date-events.ts")
SERVER_COPY = os.path.join(SRC, "modules", "analytics", "registry", "enums.json")
SERVER_STAMP = os.path.join(SRC, "modules", "analytics", "registry", "sensitivity.ts")
SERVER_RULES = os.path.join(SRC, "modules", "dates", "util", "im-here.ts")
SERVER_DTO = os.path.join(SRC, "modules", "dates", "dto", "im-here.dto.ts")
SERVER_PUSHERS = [os.path.join(SRC, "modules", "dates", "im-here-announcer.ts"),
                  os.path.join(SRC, "modules", "dates", "im-here-reminders.service.ts")]
PROHIBITED_TS = os.path.join(SRC, "common", "privacy", "prohibited-fields.ts")

CLIENT_EVENTS = ("arrival_confirm_submitted", "arrival_check_failed", "arrival_code_shown", "partner_confirm_shown")
SERVER_EVENT = "arrival_confirmed"
RETIRED_EVENTS = ("arrival_confirm_shown", "arrival_undone")
RETIRED_ENTRY = "wrapup"
STAMP_KEYS = ["sensitivity_class", "field_registry_version"]

try:
    sys.stdout.reconfigure(encoding="utf-8")
except AttributeError:
    pass

failures = []
count = 0


def check(name, ok):
    global count
    count += 1
    if not ok:
        failures.append(name)


def read(path):
    with io.open(path, encoding="utf-8") as f:
        return f.read()


def files_under(root, suffixes):
    out = []
    for d, dirs, names in os.walk(root):
        dirs[:] = [x for x in dirs if x not in ("build", ".build", ".gradle", "node_modules")]
        out += [os.path.join(d, n) for n in names if n.endswith(suffixes)]
    return sorted(out)


# ── reading source: one left-to-right pass, so a `//` in a string is no comment and a quote in a comment no string ──
TOKENS = {
    "kt": re.compile(r'(?P<str>"""[\s\S]*?"""|"(?:[^"\\\n]|\\.)*")|(?P<chr>\'(?:[^\'\\\n]|\\.)\')'
                     r'|(?P<name>`[^`\n]*`)|(?P<com>//[^\n]*|/\*[\s\S]*?\*/)'),
    "sw": re.compile(r'(?P<str>"""[\s\S]*?"""|"(?:[^"\\\n]|\\.)*")|(?P<com>//[^\n]*|/\*[\s\S]*?\*/)'),
    "ts": re.compile(r'(?P<str>"(?:[^"\\\n]|\\.)*"|\'(?:[^\'\\\n]|\\.)*\'|`(?:[^`\\]|\\.)*`)'
                     r'|(?P<com>//[^\n]*|/\*[\s\S]*?\*/)'),
}


def lang_of(path):
    return "kt" if path.endswith(".kt") else "sw" if path.endswith(".swift") else "ts"


def lex(src, lang):
    """(code, no_comments, literals): `code` has every comment, string and Kotlin backtick name blanked (identifiers
    only), `no_comments` keeps strings and blanks comments, `literals` is [(content, line)]. Blanking keeps every
    newline, so a line number means the same line in all three."""
    code, keep, lits, at = [], [], [], 0
    for m in TOKENS[lang].finditer(src):
        code.append(src[at:m.start()])
        keep.append(src[at:m.start()])
        text = m.group(0)
        blank = re.sub(r"[^\n]", " ", text)
        if m.lastgroup == "com":
            code.append(blank)
            keep.append(blank)
        else:
            code.append(blank)
            keep.append(text)
            if m.lastgroup == "str":
                q = 3 if text.startswith('"""') else 1
                lits.append((text[q:-q], src.count("\n", 0, m.start()) + 1))
        at = m.end()
    code.append(src[at:])
    keep.append(src[at:])
    return "".join(code), "".join(keep), lits


def unescape(s):
    for esc, ch in (("\\u{2019}", "’"), ("\\u2019", "’"), ("\\u{2014}", "—"), ("\\u2014", "—"), ('\\"', '"'),
                    ("\\\\", "\\")):
        s = s.replace(esc, ch)
    return s


def normalise(key):
    """The backend's key normalisation (prohibited-fields.ts): lower case, letters and digits only."""
    return re.sub(r"[^a-z0-9]", "", key.lower())


def camel(upper_snake):
    head, *rest = upper_snake.lower().split("_")
    return head + "".join(w.capitalize() for w in rest)


def body_of(src, head_pattern):
    """The `{ ... }` block that follows the first match of `head_pattern`, braces counted; None if absent."""
    m = re.search(head_pattern, src)
    if not m:
        return None
    start = src.find("{", m.end())
    if start < 0:
        return None
    depth = 0
    for i in range(start, len(src)):
        depth += {"{": 1, "}": -1}.get(src[i], 0)
        if depth == 0:
            return src[start + 1:i]
    return None


# ════════════════════════════════════════════════════════════════════════════════════════════════════════════════════
# 1. The copy, both directions, on both apps
# ════════════════════════════════════════════════════════════════════════════════════════════════════════════════════
ticket = read(TICKET)
copy_start = ticket.find("## Copy — final strings")
copy_end = ticket.find("\n## ", copy_start + 1)
check("the ticket has its `Copy — final strings` section", copy_start >= 0 and copy_end > copy_start)
section = ticket[copy_start:copy_end]
TICKET_STRINGS = {q.replace("'", "’") for q in re.findall(r"`([^`]+)`", section)} - {"{name}"}
check("the ticket's copy section was read (%d strings)" % len(TICKET_STRINGS), len(TICKET_STRINGS) >= 45)
for want in ("I’m here", "Yes, {name} is here", "Scan {name}’s code", "Tap I’m here first."):
    check("the ticket holds %r" % want, want in TICKET_STRINGS)


def kt_table(src):
    """ImHereCopy.kt as [(camelName, value)] in file order, the ALL list's names, and the EMPHASIS pairs."""
    _, keep, _ = lex(src, "kt")
    consts = [(camel(n), unescape(v)) for n, v in re.findall(r'const val (\w+) = "((?:[^"\\]|\\.)*)"', keep)]
    m = re.search(r"val ALL: List<String> = listOf\(([^)]*)\)", keep)
    names = [camel(x.strip()) for x in m.group(1).split(",") if x.strip()] if m else []
    em = re.search(r"val EMPHASIS: Map<String, String> = mapOf\(([^)]*)\)", keep)
    emphasis = [(camel(k), unescape(v)) for k, v in re.findall(r'(\w+) to "((?:[^"\\]|\\.)*)"', em.group(1))] if em else []
    return consts, names, emphasis


def sw_table(src):
    _, keep, _ = lex(src, "sw")
    consts = [(n, unescape(v)) for n, v in re.findall(r'static let (\w+) = "((?:[^"\\]|\\.)*)"', keep)]
    m = re.search(r"static let all: \[String\] = \[([^\]]*)\]", keep)
    names = [x.strip() for x in m.group(1).split(",") if x.strip()] if m else []
    em = re.search(r"static let emphasis: \[String: String\] = \[([^\]]*)\]", keep)
    emphasis = [(k, unescape(v)) for k, v in re.findall(r'(\w+): "((?:[^"\\]|\\.)*)"', em.group(1))] if em else []
    return consts, names, emphasis


def shown(consts, names):
    """The strings a screen can show: the ALL list resolved through the constants, in its order."""
    table = dict(consts)
    return [table.get(n, "<unresolved %s>" % n) for n in names]


def copy_gaps(strings, label):
    """Both directions against the ticket, plus the copy rules every shown string keeps."""
    out = ["%s: ticket string with no constant: %r" % (label, s) for s in sorted(TICKET_STRINGS - set(strings))]
    out += ["%s: constant the ticket does not have: %r" % (label, s) for s in strings if s not in TICKET_STRINGS]
    if len(strings) != len(set(strings)):
        out.append("%s: a string is listed twice" % label)
    return out


PRONOUN = re.compile(r"(?i)\b(he|she|him|her|his|hers|they|them|their|theirs|they’re|they're)\b")
CHECK_IN_ANY = re.compile(r"(?i)\bcheck(?:ed|s|ing)?[- ]?in\b")


def rule_gaps(strings, label):
    out = ["%s: straight apostrophe in %r" % (label, s) for s in strings if "'" in s]
    out += ["%s: pronoun in %r" % (label, s) for s in strings if PRONOUN.search(s)]
    out += ["%s: check-in wording in %r" % (label, s) for s in strings if CHECK_IN_ANY.search(s)]
    return out


kt_src = read(os.path.join(KT, "ImHereCopy.kt"))
sw_src = read(os.path.join(SW, "ImHereCopy.swift"))
kt_consts, kt_names, kt_em = kt_table(kt_src)
sw_consts, sw_names, sw_em = sw_table(sw_src)
check("Android: ImHereCopy's table was read (%d constants, %d shown)" % (len(kt_consts), len(kt_names)),
      len(kt_consts) >= 50 and len(kt_names) >= 45)
check("iOS: ImHereCopy's table was read (%d constants, %d shown)" % (len(sw_consts), len(sw_names)),
      len(sw_consts) >= 50 and len(sw_names) >= 45)
kt_shown = shown(kt_consts, kt_names)
sw_shown = shown(sw_consts, sw_names)
for label, strings in (("Android", kt_shown), ("iOS", sw_shown)):
    gaps = copy_gaps(strings, label)
    check("%s: the copy is the ticket's, both directions (%d strings)" % (label, len(strings)), not gaps)
    failures.extend(gaps)
    gaps = rule_gaps(strings, label)
    check("%s: typographic apostrophes, no pronoun, no check-in wording" % label, not gaps)
    failures.extend(gaps)

# ── 2. parity: the same table, the same order ───────────────────────────────────────────────────────────────────────


def parity_gaps(a, b, what):
    if a == b:
        return []
    for i, (x, y) in enumerate(zip(a, b)):
        if x != y:
            return ["%s differ at %d: Android %r, iOS %r" % (what, i, x, y)]
    return ["%s: Android has %d, iOS %d" % (what, len(a), len(b))]


par = parity_gaps(kt_consts, sw_consts, "the copy constants") + parity_gaps(kt_names, sw_names, "the shown lists") \
    + parity_gaps(sorted(kt_em), sorted(sw_em), "the italic runs")
check("Android and iOS hold the same copy table, names and values, in the same order", not par)
failures.extend(par)
check("each italic run ends its headline (both apps)",
      len(kt_em) == 4 and all(dict(kt_consts)[t].endswith(r) for t, r in kt_em))

# ── 3. no check-in wording in any string either app draws ───────────────────────────────────────────────────────────
# The ticket: "UI says I'm here, never check-in (that's the 48 h Check-In)". The 48 h Check-In's own files are left out,
# and its product term `Check-In` (that exact case) is fine anywhere. Every other hit must be listed here, with why.
# These are outside SHOWUP-211's scope and were NOT edited by it: they are open for Esma / Philipp (the SHOWUP-211 SDD
# ledger, .superpowers/sdd/2026-12-08-date-03-im-here/progress.md, Task 4 and Task 6b notes; local to Esma's machine).
# Each entry must still match: once the wording is fixed, delete its line here.
# (Date 01's two How the date works rows, `Check in when you arrive` and `Tap Check-in at the spot`, were deleted from
# here when SHOWUP-212 retired them: they are no longer ALLOWED, so either coming back in any file is a hit, and a
# mutation below proves it.)
ALLOWED = {
    "did you both check in": (("PartnerEndedCopy.kt", "PartnerEndedCopy.swift"), "Date 08's partner-ended copy"),
    "Preview check-in": (("DevMenu.kt", "DevMenu.swift"),
                         "the developer menu's preview of the 48 h Check-In (CheckInIntro), not arrival"),
    "check in and state your available times": (("MatchOnAvailabilityScreen.kt", "MatchOnAvailabilityView.swift"),
                                                "tutorial card 03 describes the 48 h Check-In, not arrival"),
}
CHECK_IN_UI = re.compile(r"(?i)\bcheck(?:ed|s)?[- ]in\b")


def forty_eight_hour(path):
    """The 48 h Check-In's own files: Android's `checkin` package, iOS's `CheckIn*.swift`."""
    return os.sep + "checkin" + os.sep in path or os.path.basename(path).startswith("CheckIn")


APP_FILES = [p for p in files_under(os.path.join(APP, "main"), (".kt",)) + files_under(os.path.join(APP, "debug"), (".kt",))
             + files_under(SW, (".swift",))]
APP_SOURCES = {p: read(p) for p in APP_FILES}


def check_in_hits(sources):
    """[(file, literal)] that say check-in outside the product term, and the (ALLOWED key, file) pairs that matched."""
    hits, used = [], set()
    for path, src in sources.items():
        if forty_eight_hour(path):
            continue
        for lit, _ in lex(src, lang_of(path))[2]:
            words = [m.group(0) for m in CHECK_IN_UI.finditer(lit) if m.group(0) != "Check-In"]
            if not words:
                continue
            key = next((k for k, (files, _) in ALLOWED.items()
                        if k in lit and os.path.basename(path) in files), None)
            if key:
                used.add((key, os.path.basename(path)))
            else:
                hits.append((os.path.basename(path), lit))
    return hits, used


ALLOWED_PAIRS = {(k, f) for k, (files, _) in ALLOWED.items() for f in files}
hits, used = check_in_hits(APP_SOURCES)
check("both apps' sources were read (%d files)" % len(APP_FILES), len(APP_FILES) >= 400)
check("no string either app draws says check-in, outside the 48 h Check-In and ALLOWED (%d hits)" % len(hits), not hits)
failures.extend("check-in wording in %s: %r" % h for h in hits)
stale = sorted(ALLOWED_PAIRS - used)
check("every ALLOWED check-in string is still in each file it names (else delete it there)", not stale)
failures.extend("ALLOWED but no longer in %s, delete it: %r" % (f, k) for k, f in stale)

# ════════════════════════════════════════════════════════════════════════════════════════════════════════════════════
# 4. The retired events and `wrapup`: emitted nowhere; a test names one only to assert it absent
# ════════════════════════════════════════════════════════════════════════════════════════════════════════════════════
SERVER_MAIN = [p for p in files_under(SRC, (".ts",))
               if os.sep + "migrations" + os.sep not in p and not p.endswith(".spec.ts")]
SERVER_TEST = [p for p in files_under(SRC, (".spec.ts",))] + files_under(SRV_TESTS, (".ts",))
KT_TEST = files_under(os.path.join(APP, "test"), (".kt",))
SW_TEST = files_under(SW_TESTS, (".swift",))
TEST_SOURCES = {p: read(p) for p in KT_TEST + SW_TEST + SERVER_TEST}
SERVER_SOURCES = {p: read(p) for p in SERVER_MAIN}
RETIRED_NAMES = RETIRED_EVENTS + (RETIRED_ENTRY,)
# The identifier spellings: arrival_undone, arrivalUndone, ARRIVAL_UNDONE, ArrivalUndone; `wrapup` / `Wrapup`. Word
# boundaries keep Date 06's `wrapup_opened` / `wrapupOpened` (its own event) out.
IDENT = re.compile(r"(?i)\b(arrival_?confirm_?shown|arrival_?undone|wrapup)\b")
# What asserting absence looks like on the three test stacks; an e2e request that sends a retired value and expects a
# 4xx asserts that the server refuses it.
ABSENT = re.compile(r"assertFalse|assertNull|assertEquals\([^\n]*\bnull\b|\.none\s*\{|XCTAssertFalse|XCTAssertNil"
                    r"|\.not\.|toBeUndefined|\.expect\(4\d\d\)")


def retired_hits(path, src, is_test):
    """Where `src` names a retired event or entry: an exact string literal or an identifier, comments aside. In a test
    file a literal counts only when no absence assertion stands on its line or the two after it."""
    code, keep, lits = lex(src, lang_of(path))
    lines = keep.split("\n")
    out = []
    for lit, line in lits:
        if lit in RETIRED_NAMES:
            if is_test and ABSENT.search("\n".join(lines[line - 1:line + 2])):
                continue
            out.append("%s:%d names %r" % (os.path.basename(path), line, lit))
    for m in IDENT.finditer(code):
        out.append("%s:%d uses %s" % (os.path.basename(path), code.count("\n", 0, m.start()) + 1, m.group(0)))
    return out


ret = []
for path, src in list(APP_SOURCES.items()) + list(SERVER_SOURCES.items()):
    ret += retired_hits(path, src, False)
for path, src in TEST_SOURCES.items():
    ret += retired_hits(path, src, True)
check("no code sends arrival_confirm_shown, arrival_undone or the wrapup entry (%d app, %d server, %d test files)"
      % (len(APP_SOURCES), len(SERVER_SOURCES), len(TEST_SOURCES)), not ret)
failures.extend(ret)
check("the server sources were read", len(SERVER_SOURCES) >= 200 and len(TEST_SOURCES) >= 300)

# ════════════════════════════════════════════════════════════════════════════════════════════════════════════════════
# 5. The arrival check-in's build is gone
# ════════════════════════════════════════════════════════════════════════════════════════════════════════════════════
GONE_FILES = [os.path.join(KT_ROOT, "arrival"), os.path.join(APP, "test", "java", "com", "showup", "arrival"),
              os.path.join(SW, "CheckInBar.swift"),
              os.path.join(SRC, "modules", "dates", "arrival-check-ins.service.ts"),
              os.path.join(SRC, "modules", "dates", "arrival-check-ins.service.spec.ts"),
              os.path.join(SRC, "modules", "dates", "dto", "arrival.dto.ts"),
              os.path.join(SRC, "modules", "dates", "entities", "date-arrival-check-in.entity.ts"),
              os.path.join(SRC, "modules", "dates", "util", "arrival.ts"),
              os.path.join(SRC, "modules", "dates", "util", "arrival.spec.ts")]
left = [p for p in GONE_FILES if os.path.exists(p)]
left += [os.path.join(d, n) for d in (SW, SW_TESTS) for n in os.listdir(d) if n.startswith("Arrival")]
check("the arrival check-in's files are gone from both apps and the server", not left)
failures.extend("still there: " + os.path.relpath(p, ROOT) for p in left)
check("project.pbxproj lists no Arrival or CheckInBar file", not re.search(r"\b(Arrival\w*|CheckInBar)\.swift", read(PBXPROJ)))

# Types and functions of the old build, on both apps (main and tests) and the server (src and test).
RETIRED_APP = ("ArrivalGateViewModel", "ArrivalGateModel", "ArrivalRepository", "ApiArrivalStore", "ArrivalStore",
               "ArrivalStoring", "RetiredArrivalStore", "CheckInBar", "CheckInConfirmSheet", "CheckInDoneSheet",
               "ArrivalCopy", "ArrivalAnalytics", "ArrivalRules", "ArrivalEntry", "ArrivalRouting", "ArrivalHost",
               "ArrivalOver", "ArrivalSheetHost", "ArrivalSheets", "ArrivalSamples", "ArrivalCoordinate", "DateArrival",
               "ArrivalSettled", "UndoLanding", "useArrivedGate", "routeUndo", "gateUndone", "consumeUndone",
               "committedView", "arrivalChipGated")
RETIRED_SERVER = ("ArrivalCheckInsService", "DateArrivalCheckIn", "DateArrivalDto", "CreateArrivalCheckInDto",
                  "ArrivalCheckInDto", "ArrivalEntry", "arrivalUndoneEvent", "arrivalOf", "anyCommittedCheckIn",
                  "undoArrivalCheckIn", "createArrivalCheckIn", "commitArrivalCheckIn")


def type_hits(sources, names):
    pat = re.compile(r"\b(%s)\b" % "|".join(names))
    out = []
    for path, src in sources.items():
        code = lex(src, lang_of(path))[0]
        out += ["%s uses %s" % (os.path.basename(path), m.group(0)) for m in pat.finditer(code)]
    return out


app_all = dict(APP_SOURCES)
app_all.update({p: s for p, s in TEST_SOURCES.items() if not p.endswith(".ts")})
srv_all = dict(SERVER_SOURCES)
srv_all.update({p: s for p, s in TEST_SOURCES.items() if p.endswith(".ts")})
th = type_hits(app_all, RETIRED_APP)
check("no type or function of the arrival check-in is left on either app (%d names)" % len(RETIRED_APP), not th)
failures.extend(th)
th = type_hits(srv_all, RETIRED_SERVER)
check("no type or function of the arrival check-in is left on the server (%d names)" % len(RETIRED_SERVER), not th)
failures.extend(th)


def table_readers(sources):
    """Server files (not migrations, not specs) whose code reads `date_arrival_check_ins`."""
    return sorted(os.path.basename(p) for p, s in sources.items() if "date_arrival_check_ins" in lex(s, "ts")[1])


check("date_arrival_check_ins is read by its retention job alone (%s)" % table_readers(SERVER_SOURCES),
      table_readers(SERVER_SOURCES) == ["arrival-retention.processor.ts"])

OLD_CONTRACT = re.compile(r'"(ArrivalCheckInDto|CreateArrivalCheckInDto|DateArrivalDto|ArrivalEntry)"|/arrival"'
                          r'|/arrival/commit|"wrapup"|anyCommittedCheckIn|undoArrivalCheckIn')
for path in OPENAPI:
    hit = OLD_CONTRACT.search(read(path))
    check("%s holds no arrival check-in route, schema or wrapup (%s)" % (os.path.relpath(path, ROOT),
                                                                       hit.group(0) if hit else "none"), hit is None)

# ════════════════════════════════════════════════════════════════════════════════════════════════════════════════════
# 6. The registry: the five events, their fields on every builder, the value sets
# ════════════════════════════════════════════════════════════════════════════════════════════════════════════════════
tracking = ticket[ticket.find("## Tracking"):]
tax = re.search(r"taxonomy (\d+\.\d+\.\d+)", tracking)
reg_v = re.search(r"registry (\d+\.\d+\.\d+)", tracking)
TAXONOMY = tax.group(1) if tax else None
REGISTRY = reg_v.group(1) if reg_v else None
check("the ticket names its taxonomy and registry (%s / %s)" % (TAXONOMY, REGISTRY), bool(TAXONOMY and REGISTRY))
events = json.loads(read(EVENTS))
enums = json.loads(read(ENUMS))


def vkey(v):
    return tuple(int(x) for x in (v or "0").split("."))


# The ticket names the versions it was built against; a later ticket (Date 01 update, 1.4.39 / 1.4.45) moves them on, so
# the ticket's numbers are a floor, and what must hold is that every copy agrees with the handoff files.
check("events.json is at least the ticket's taxonomy %s (it is %s)" % (TAXONOMY, events.get("taxonomy_version")),
      vkey(events.get("taxonomy_version")) >= vkey(TAXONOMY))
check("enums.json is at least the ticket's registry %s (it is %s)" % (REGISTRY, enums.get("registry_version")),
      vkey(enums.get("registry_version")) >= vkey(REGISTRY))
all_events = {e["name"]: (f["id"], e) for f in events["families"] for e in f["events"]}
for ev in RETIRED_EVENTS:
    check("events.json no longer holds the retired %s" % ev, ev not in all_events)
REG = {}
for ev in CLIENT_EVENTS + (SERVER_EVENT,):
    fam, e = all_events.get(ev, (None, {}))
    REG[ev] = [p["name"] for p in e.get("payload", [])]
    want_source = "server" if ev == SERVER_EVENT else "client"
    check("%s is family M's, %s, class 0, marked built" % (ev, want_source),
          fam == "M" and e.get("source") == want_source and e.get("sensitivity_class") == 0
          and e.get("implemented") is True)
check("arrival_confirmed's fields are the ticket's seven", REG[SERVER_EVENT] == [
    "date_id", "method", "entry", "minutes_vs_start", "is_first", "both_confirmed", "met"])


def kt_builders(src):
    """ImHereAnalytics.kt: {event name: [keys in payload order]} -- the shared payload's keys around `own()`."""
    _, keep, _ = lex(src, "kt")
    consts = dict(re.findall(r'const val (\w+) = "([a-z_]+)"', keep))
    shared = body_of(keep, r"private inline fun payload\(")
    seq = re.findall(r'put\("([a-z_]+)"|(own\(\))|(putAll\(Stamp\.of\(0\)\))', shared or "")
    out = {}
    for const, own in re.findall(r"fun \w+\([^)]*\) =\s*(\w+) to payload\(dateId, minutesVsStart\) \{([^}]*)\}", keep):
        keys = []
        for key, own_mark, stamp in seq:
            keys += re.findall(r'put\("([a-z_]+)"', own) if own_mark else STAMP_KEYS if stamp else [key]
        out[consts.get(const, const)] = keys
    return out


def sw_builders(src):
    """ImHereAnalytics.swift: {event name: [keys]} -- a dictionary has no order, so the order is not checked."""
    _, keep, _ = lex(src, "sw")
    consts = dict(re.findall(r'static let (\w+) = "([a-z_]+)"', keep))
    shared = body_of(keep, r"private static func payload\(")
    base = re.findall(r'"([a-z_]+)":', shared or "")
    stamp = STAMP_KEYS if shared and "Stamp.of(0)" in shared else []
    out = {}
    for const, own in re.findall(r"static func \w+\([^)]*\) -> ChatAnalytics\.Event \{\s*\((\w+), "
                                 r"payload\(dateId, minutesVsStart, \[([^\]]*)\]\)\)", keep):
        out[consts.get(const, const)] = base + re.findall(r'"([a-z_]+)":', own) + stamp
    return out


def ts_builder(src, fn):
    # Past the parameter list: its `p: { ... }` type is a brace block of its own.
    body = body_of(src, r"export function %s\([\s\S]*?\):\s*AnalyticsEventSpec\s*" % fn)
    props = body_of(body or "", r"properties:")
    name = re.search(r"eventName: (\w+)", body or "")
    const = re.search(r"export const %s = '([a-z_]+)'" % (name.group(1) if name else "NONE"), src)
    return (const.group(1) if const else None), re.findall(r"^\s*([a-z_]+)[:,]", props or "", re.M)


def stamp_keys(kt_prof_, sw_prof_):
    """The keys `Stamp.of` adds on each app (Kotlin `mapOf(...)`, Swift a dictionary literal)."""
    kt = re.search(r"fun of\(sensitivityClass: Int\)[^=]*= mapOf\(([\s\S]*?)\)", kt_prof_)
    sw = body_of(sw_prof_, r"static func of\(_ sensitivityClass: Int\)")
    return (re.findall(r'"([a-z_]+)" to', kt.group(1)) if kt else []), re.findall(r'"([a-z_]+)":', sw or "")


def builder_gaps(kt_b, sw_b, srv):
    out = []
    for ev in CLIENT_EVENTS:
        want = REG[ev] + STAMP_KEYS
        if kt_b.get(ev) != want:
            out.append("Android %s carries %s, the registry %s" % (ev, kt_b.get(ev), want))
        if sorted(sw_b.get(ev) or []) != sorted(want) or len(sw_b.get(ev) or []) != len(want):
            out.append("iOS %s carries %s, the registry %s" % (ev, sw_b.get(ev), want))
    if set(kt_b) != set(CLIENT_EVENTS) or set(sw_b) != set(CLIENT_EVENTS):
        out.append("the client builders are %s / %s, not the four client events" % (sorted(kt_b), sorted(sw_b)))
    name, keys = srv
    if name != SERVER_EVENT or keys != REG[SERVER_EVENT]:
        out.append("the server's arrivalConfirmedEvent is %s with %s, the registry %s" % (name, keys, REG[SERVER_EVENT]))
    return out


kt_an = read(os.path.join(KT, "ImHereAnalytics.kt"))
sw_an = read(os.path.join(SW, "ImHereAnalytics.swift"))
server_events = read(SERVER_EVENTS)
kt_prof = read(os.path.join(KT_ROOT, "profile", "ProfileAnalytics.kt"))
sw_prof = read(os.path.join(SW, "ProfileAnalytics.swift"))
kt_b, sw_b = kt_builders(kt_an), sw_builders(sw_an)
srv_b = ts_builder(server_events, "arrivalConfirmedEvent")
bg = builder_gaps(kt_b, sw_b, srv_b)
check("every builder carries exactly the registry's fields: 4 client events x 2 apps, arrival_confirmed on the server",
      not bg)
failures.extend(bg)
kt_stamp, sw_stamp = stamp_keys(kt_prof, sw_prof)
check("the class stamp both apps add is sensitivity_class and field_registry_version (%s / %s)" % (kt_stamp, sw_stamp),
      kt_stamp == STAMP_KEYS and sorted(sw_stamp) == sorted(STAMP_KEYS))

# No client builds the server's event, and nothing in I'm here fires screen_viewed (sheets and the scanner are overlays).
imhere_kt = {p: APP_SOURCES[p] for p in APP_SOURCES if os.sep + "imhere" + os.sep in p}
# iOS has no packages: its twins carry the Android files' names (`ImHere*`, `DateStatusBar`, `BothHereLedger`, ...).
kt_stems = {os.path.basename(p)[:-3] for p in imhere_kt}
imhere_sw = {p: APP_SOURCES[p] for p in APP_SOURCES if p.endswith(".swift")
             and (os.path.basename(p)[:-6] in kt_stems or os.path.basename(p).startswith("ImHere"))}
check("the I'm here sources were found (%d Android, %d iOS)" % (len(imhere_kt), len(imhere_sw)),
      len(imhere_kt) >= 14 and len(imhere_sw) >= 14)


def literal_hits(sources, names):
    return ["%s: %r" % (os.path.basename(p), lit) for p, s in sources.items()
            for lit, _ in lex(s, lang_of(p))[2] if lit in names]


lh = literal_hits(dict(imhere_kt, **imhere_sw), ("arrival_confirmed", "screen_viewed"))
check("no I'm here client source names arrival_confirmed (the server's) or screen_viewed", not lh)
failures.extend(lh)

# The value sets: §41 on all three, §53 / §54 on both apps, §52 on the server, the server's registry copy, the contract.
SETS = {s["name"]: s["values"] for s in enums["sets"] if "values" in s}


def kt_enum(src, name):
    return re.findall(r'\w+\("([a-z_]+)"\)', body_of(lex(src, "kt")[1], r"enum class %s\b" % name) or "")


def sw_enum(src, name):
    return re.findall(r'case \w+ = "([a-z_]+)"', body_of(lex(src, "sw")[1], r"enum %s\b" % name) or "")


def ts_enum(src, name):
    return re.findall(r"\w+ = '([a-z_]+)'", body_of(lex(src, "ts")[1], r"export enum %s\b" % name) or "")


kt_rules = read(os.path.join(KT, "ImHereRules.kt"))
sw_rules = read(os.path.join(SW, "ImHereRules.swift"))
srv_rules = read(SERVER_RULES)
server_copy = json.loads(read(SERVER_COPY))


def set_gaps(kt_r, sw_r, ts_r):
    out = []
    for sec, kt_name, sw_name, ts_name in (("arrival_entry", "ImHereEntry", "ImHereEntry", "ImHereEntry"),
                                           ("arrival_fail_reason", "ImHereFailReason", "ImHereFailReason", None),
                                           ("arrival_code_reason", "ImHereCodeReason", "ImHereCodeReason", None),
                                           ("arrival_method", None, None, "ImHereMethod")):
        want = SETS.get(sec)
        for label, got in (("Android " + str(kt_name), kt_name and kt_enum(kt_r, kt_name)),
                           ("iOS " + str(sw_name), sw_name and sw_enum(sw_r, sw_name)),
                           ("server " + str(ts_name), ts_name and ts_enum(ts_r, ts_name)),
                           ("the server's registry copy", server_copy.get(sec))):
            if got is not None and got is not False and got != want:
                out.append("%s is %s, enums.json %s %s" % (label, got, sec, want))
    return out


sg = set_gaps(kt_rules, sw_rules, srv_rules)
check("§41 / §52 / §53 / §54 are enums.json's values, in its order, on every platform", not sg and len(SETS) >= 40)
failures.extend(sg)
for path in OPENAPI:
    api = json.loads(read(path))
    got = api.get("components", {}).get("schemas", {}).get("ImHereEntry", {}).get("enum")
    check("%s's ImHereEntry is §41 (%s)" % (os.path.relpath(path, ROOT), got), got == SETS.get("arrival_entry"))

# ════════════════════════════════════════════════════════════════════════════════════════════════════════════════════
# 7. Nothing that leaves the server or a phone carries a place, a distance, the code or the other person's id
# ════════════════════════════════════════════════════════════════════════════════════════════════════════════════════
PROHIBITED = set(re.findall(r"'([a-z0-9]+)'", lex(read(PROHIBITED_TS), "ts")[1].split("new Set<string>([", 1)[1]
                            .split("])", 1)[0]))
check("the backend's prohibited-fields list was read (%d names)" % len(PROHIBITED), len(PROHIBITED) >= 60)
# Beyond the list's exact names, any spelling of these, and any id but the date's (the other person's id among them:
# `partnerHere` / `partnerHereAt` in the block are a yes and a time, not an id).
LEAKY = re.compile(r"lat|lng|^lon|longitude|coord|accuracy|distance|meter|metre|location|geohash|token|code|secret")
ID_KEY = re.compile(r"(?i)(?:^|_)id$|[a-z]Id$")


def leaks(keys, ids_ok=("date_id", "dateId")):
    out = []
    for k in keys:
        n = normalise(k)
        if n in PROHIBITED or LEAKY.search(n) or (ID_KEY.search(k) and k not in ids_ok):
            out.append(k)
    return out


def push_keys(src):
    """The keys of every object literal passed to `sendPush(...)`: the template values and the data."""
    out = []
    for m in re.finditer(r"sendPush\(", src):
        call = src[m.end():src.find(");", m.end())]
        for obj in re.findall(r"\{([^{}]*)\}", call):
            for item in (x.strip() for x in obj.split(",") if x.strip()):
                out.append(item.split(":", 1)[0].strip())
    return out


def dto_fields(src):
    return re.findall(r"^  (\w+)[?!]?: ", body_of(src, r"export class ImHereDto\b") or "", re.M)


payload_keys = sorted({k for keys in list(kt_b.values()) + list(sw_b.values()) + [srv_b[1]] for k in keys})
lk = leaks(payload_keys)
check("no event payload carries a coordinate, accuracy, distance, the code or another id (%s)" % payload_keys, not lk)
failures.extend("event payload key %r" % k for k in lk)
pk = [k for p in SERVER_PUSHERS for k in push_keys(read(p))]
check("the I'm here pushes were read (%s)" % pk, len(pk) >= 6)
lk = leaks(pk)
check("no I'm here push carries a coordinate, a distance, the code or the other person's id", not lk)
failures.extend("push key %r" % k for k in lk)
fields = dto_fields(read(SERVER_DTO))
lk = leaks(fields, ids_ok=("iceBreakerId",))
check("the imHere response block has no coordinate, distance, code or person id (%s)" % fields,
      len(fields) >= 7 and not lk)
failures.extend("imHere block field %r" % k for k in lk)
for path in OPENAPI:
    props = sorted(json.loads(read(path))["components"]["schemas"].get("ImHereDto", {}).get("properties", {}))
    check("%s's ImHereDto is the DTO's fields" % os.path.relpath(path, ROOT), props == sorted(fields))

# ════════════════════════════════════════════════════════════════════════════════════════════════════════════════════
# 8. One registry version everywhere
# ════════════════════════════════════════════════════════════════════════════════════════════════════════════════════


def stamps(kt_p, sw_p):
    kt = re.search(r'FIELD_REGISTRY_VERSION = "([\d.]+)"', kt_p)
    sw = re.search(r'fieldRegistryVersion = "([\d.]+)"', sw_p)
    srv = re.search(r"FIELD_REGISTRY_VERSION = '([\d.]+)'", read(SERVER_STAMP))
    return {"Android stamp": kt and kt.group(1), "iOS stamp": sw and sw.group(1),
            "server constant": srv and srv.group(1), "server registry copy": server_copy.get("registry_version")}


st = stamps(kt_prof, sw_prof)
check("the registry is %s everywhere (%s)" % (enums.get("registry_version"), st), set(st.values()) == {enums.get("registry_version")})
check("the server's registry copy is taxonomy %s" % events.get("taxonomy_version"),
      server_copy.get("taxonomy_version") == events.get("taxonomy_version"))

# ════════════════════════════════════════════════════════════════════════════════════════════════════════════════════
# 9. The location gate in context "date": the kit excerpt's strings, run by run, in both location screens
# ════════════════════════════════════════════════════════════════════════════════════════════════════════════════════
ENTITIES = (("&rsquo;", "'"), ("&mdash;", "—"), ("&amp;", "&"), ("&nbsp;", " "))
kit = read(KIT)
date_block = kit.split("  date: {", 1)[1].split("\n};", 1)[0] if "  date: {" in kit else ""


def jsx_text(s):
    """A kit JSX string as plain text: entities resolved, the `<em>` / `<>` wrappers dropped, `{n}` as `{name}`."""
    for ent, ch in ENTITIES:
        s = s.replace(ent, ch)
    return re.sub(r"</?em>", "{em}", re.sub(r"<>|</>", "", s)).replace("{n}", "{name}")


def norm(text):
    """One apostrophe, and Swift's / Kotlin's escapes resolved, so a quote matches however it is spelled."""
    for esc, ch in (("\\u{2019}", "'"), ("\\u{2014}", "—"), ("\\u2019", "'"), ("\\u2014", "—")):
        text = text.replace(esc, ch)
    return text.replace("’", "'")


def joined_literals(source):
    """The source with literals split over lines joined: `"a " +\\n "b"` reads as `"a b"`."""
    return re.sub(r'"\s*\+\s*"', "", re.sub(r'"\s*\+\s*\n\s*"', "", source))


kit_strings = [jsx_text(m) for m in re.findall(r"(?:headline|body): <>(.*?)</>", date_block)]
kit_strings += re.findall(r"cta: '([^']+)'", date_block)
kit_strings += [m.replace("${startsIn}", "{startsIn}").replace("${lateMin}", "{lateMin}")
                for m in re.findall(r"`((?:Starts in|Started) [^`$]*\$\{[^`]*)`", kit)]
kit_strings += re.findall(r"\{name\} may be waiting", kit)
# The gate BODIES are Philipp's of 21 Dec 2026 (03-addendum-1-comment-2 §1), which replaced the kit excerpt's "lets you check
# in when you arrive": read from that comment at run time, so a reworded body fails here on both platforms. The kit's
# headlines, buttons and pills stay the authority for everything the comment does not restate.
C2 = read(os.path.join(ROOT, "design_handoff_showup", "date", "tickets", "03-addendum-1-comment-2.md"))
c2_bodies = [m.replace("{name}", "{name}") for m in re.findall(r"\|\s*`Urgent![^|]*\|\s*`([^`]+)`\s*\|", C2)]
check("the comment's three gate bodies were read", len(set(c2_bodies)) == 3)
kit_strings = [x for x in kit_strings if "check in when you arrive" not in x] + c2_bodies
kit_strings = list(dict.fromkeys(kit_strings))
check("the kit's date block was read (%d strings)" % len(kit_strings), len(kit_strings) >= 10)
check("the kit's `date information` italic was read", any(s.startswith("Urgent! ") for s in kit_strings))
em = re.search(r"<em>(date information)</em>", date_block)
if em:
    kit_strings.append(em.group(1))

# The pills' platform form: the kit says `Starts in {startsIn}`, each app builds the `{h}h {m}m` itself.
KT_PILLS = ("Starts in %dh %dm", "Started %d min ago")
SW_PILLS = (r'"Starts in \\\(\w+\)h \\\(\w+\)m"', r'"Started \\\(\w+\) min ago"')


def gate_missing(strings, kt_src_, sw_src_):
    """Every literal run of every kit string, on both platforms (no length floor: ` min ago` counts)."""
    out = []
    for s in strings:
        for r in (x for x in re.split(r"\{[^}]*\}", s) if x):
            for label, src in (("Android", kt_src_), ("iOS", sw_src_)):
                if r not in src:
                    out.append("%s date gate lacks %r (of %r)" % (label, r, s[:40]))
    out += ["Android date gate lacks the pill %r" % p for p in KT_PILLS if p not in kt_src_]
    out += ["iOS date gate lacks the pill %s" % p for p in SW_PILLS if not re.search(p, sw_src_)]
    return out


kt_gate = norm(joined_literals(read(os.path.join(KT_ROOT, "profile", "ProfileLocationScreen.kt"))))
sw_gate = norm(joined_literals(read(os.path.join(SW, "ProfileLocation.swift"))))
gate_gaps = gate_missing(kit_strings, kt_gate, sw_gate)
check("every kit date-gate string, run by run, is in both apps' location screens", not gate_gaps)
failures.extend(gate_gaps)

# ════════════════════════════════════════════════════════════════════════════════════════════════════════════════════
# It can fail: each group once more, against a deliberately broken input
# ════════════════════════════════════════════════════════════════════════════════════════════════════════════════════
# 1. copy: a string taken out, one added, a straight apostrophe, a pronoun, check-in wording
victim = "Only works for this date, tonight."
check("the copy check reports a ticket string removed from Android (mutation)",
      any(victim in g for g in copy_gaps(shown(*kt_table(kt_src.replace(victim, "x"))[:2]), "Android")))
check("the copy check reports a constant the ticket does not have on iOS (mutation)",
      any("not have" in g for g in copy_gaps(sw_shown + ["Tap to check you in"], "iOS")))
check("the copy check reports a straight apostrophe (mutation)",
      any("apostrophe" in g for g in rule_gaps(["Let's go"], "Android")))
check("the copy check reports a pronoun (mutation)", any("pronoun" in g for g in rule_gaps(["Enjoy your date with her."], "x")))
check("the copy check reports check-in wording (mutation)", any("check-in" in g for g in rule_gaps(["Checked in"], "x")))
# 2. parity: two iOS constants swapped
swapped = list(sw_consts)
swapped[3], swapped[4] = swapped[4], swapped[3]
check("the parity check reports two iOS constants out of order (mutation)", bool(parity_gaps(kt_consts, swapped, "x")))
# 3. the whole-app scan: a new string, and an ALLOWED string fixed
some_kt = next(p for p in APP_SOURCES if p.endswith("DateCopy.kt"))
mut = dict(APP_SOURCES)
mut[some_kt] = APP_SOURCES[some_kt] + '\nval x = "Tap check in when you get there"\n'
check("the app-wide scan reports a new check-in string (mutation)", bool(check_in_hits(mut)[0]))
partner_kt = next(p for p in APP_SOURCES if p.endswith("PartnerEndedCopy.kt"))
mut_p = dict(APP_SOURCES)
mut_p[partner_kt] = APP_SOURCES[partner_kt].replace("did you both check in", "did you both meet")
check("the app-wide scan reports an ALLOWED entry that no longer matches (mutation)",
      ("did you both check in", "PartnerEndedCopy.kt") in ALLOWED_PAIRS - check_in_hits(mut_p)[1])
for retired in ("Check in when you arrive", "Tap Check-in at the spot"):
    mut_r = dict(APP_SOURCES)
    mut_r[some_kt] = APP_SOURCES[some_kt] + '\nval y = "%s"\n' % retired
    check("the app-wide scan reports %r coming back to the Date copy, now not ALLOWED (mutation)" % retired,
          any(retired in lit for _, lit in check_in_hits(mut_r)[0]))
mut[some_kt] = APP_SOURCES[some_kt] + "\n// a comment may say check-in\n"
check("the app-wide scan ignores a comment (mutation)", not check_in_hits(mut)[0])
# 4. retired names: sent from code, a test that names one without asserting it absent, an enum case
some_sw = os.path.join(SW, "ImHereModel.swift")
check("the retired check reports arrival_undone sent from code (mutation)",
      bool(retired_hits("x.kt", 'val e = "arrival_undone"\n', False)))
check("the retired check reports an identifier spelling (mutation)",
      bool(retired_hits(some_sw, "static let arrivalConfirmShown = 1\n", False)))
check("the retired check reports a wrapup enum case (mutation)", bool(retired_hits("x.swift", "case wrapup\n", False)))
check("the retired check reports a test that sends a retired name (mutation)",
      bool(retired_hits("x.kt", 'track("arrival_undone")\nval y = 1\nval z = 2\n', True)))
check("the retired check lets a test assert a retired name absent (mutation)",
      not retired_hits("x.kt", 'assertFalse("arrival_undone" in names)\n', True))
check("the retired check ignores wrapup_opened, Date 06's own event (mutation)",
      not retired_hits("x.kt", 'val e = "wrapup_opened"; val f = wrapupOpened\n', False))
# 5. the old build: a type back on either side, a new reader of the old table
check("the gone check reports CheckInBar back on an app (mutation)",
      bool(type_hits({"x.kt": "@Composable fun CheckInBar() {}"}, RETIRED_APP)))
check("the gone check reports ArrivalCheckInsService back on the server (mutation)",
      bool(type_hits({"x.ts": "export class ArrivalCheckInsService {}"}, RETIRED_SERVER)))
check("the gone check does not take DateArrivalCheckIns, the old table's migration, for the entity (mutation)",
      not type_hits({"x.ts": "export class DateArrivalCheckIns1717000035000 {}"}, RETIRED_SERVER))
mut_srv = dict(SERVER_SOURCES)
mut_srv["dates.service.ts"] = "const q = `SELECT * FROM date_arrival_check_ins`;"
check("the table check reports a second reader of date_arrival_check_ins (mutation)",
      table_readers(mut_srv) != ["arrival-retention.processor.ts"])
# 6. fields: a key added on each side, the shared payload changed, a value set grown
check("the field check reports a distance added to an Android builder (mutation)",
      bool(builder_gaps(kt_builders(kt_an.replace('put("reason", reason.wire)', 'put("reason", reason.wire); put("distance", 1)')),
                        sw_b, srv_b)))
check("the field check reports an accuracy added to an iOS builder (mutation)",
      bool(builder_gaps(kt_b, sw_builders(sw_an.replace('["entry": entry.wire]', '["entry": entry.wire, "accuracy": 1]')),
                        srv_b)))
check("the field check reports the server's met dropped (mutation)",
      bool(builder_gaps(kt_b, sw_b, ts_builder(server_events.replace("      met: p.met,\n", ""), "arrivalConfirmedEvent"))))
check("the field check reports minutes_vs_start moved in the Android payload (mutation)",
      bool(builder_gaps(kt_builders(kt_an.replace('put("date_id", dateId)\n            own()',
                                                  'own()\n            put("date_id", dateId)')), sw_b, srv_b)))
check("the set check reports wrapup back in Android's ImHereEntry (mutation)",
      bool(set_gaps(kt_rules.replace('Report("report"),', 'Report("report"),\n    Wrapup("wrapup"),'), sw_rules, srv_rules)))
check("the set check reports a reason missing on iOS (mutation)",
      bool(set_gaps(kt_rules, sw_rules.replace('case scanFailed = "scan_failed"', ""), srv_rules)))
check("the literal check reports arrival_confirmed built on a client (mutation)",
      bool(literal_hits({"ImHereX.swift": 'let e = "arrival_confirmed"'}, ("arrival_confirmed",))))
# 7. leaks
check("the leak check reports coordinates, a partner id, the code and a distance band (mutation)",
      leaks(["latitude", "partner_id", "code", "distance_m", "otherUserId"]) ==
      ["latitude", "partner_id", "code", "distance_m", "otherUserId"])
check("the leak check passes the registry's own keys (mutation)",
      not leaks(["date_id", "entry", "reason", "minutes_vs_start", "method", "is_first", "both_confirmed", "met"]))
check("the push check reads a partnerId added to the push data (mutation)",
      "partnerId" in leaks(push_keys("this.dispatch.sendPush(id, 'x', { name }, { type, dateId, partnerId });")))
# 8. the stamp
check("the stamp check reports one app left on an older registry (mutation)",
      set(stamps(kt_prof.replace('"%s"' % REGISTRY, '"1.4.40"'), sw_prof).values()) != {REGISTRY})
# 9. the gate (as verify-arrival.py proved it)
check("the gate-copy check reports a run removed from the Android source (mutation)",
      any("Open Settings" in m for m in gate_missing(kit_strings, kt_gate.replace("Open Settings", ""), sw_gate)))
check("the gate-copy check reports a pill removed from the iOS source (mutation)",
      any("pill" in m for m in gate_missing(kit_strings, kt_gate, sw_gate.replace("min ago", ""))))

# 10. the precise reader is the OS's, never a stand-in (SHOWUP-216, addendum 1 A2)
def kt_precise_gaps(main_src, other_sources):
    """Android: the one `ImHereViewModel(` call passes `AndroidPreciseLocation(`; nothing else in main implements the reader."""
    gaps = []
    calls = [m.start() for m in re.finditer(r"\bImHereViewModel\(", lex(main_src, "kt")[0])]
    code = lex(main_src, "kt")[0]
    if len(calls) != 1:
        gaps.append("MainActivity.kt builds %d ImHereViewModel (want exactly 1)" % len(calls))
    for at in calls:
        args = body_of_call(code, at)
        m = re.search(r"\bprecise\s*=\s*([^,\n]+)", args)
        if not m:
            gaps.append("the ImHereViewModel call passes no precise argument")
        elif not re.match(r"AndroidPreciseLocation\(", m.group(1).strip()):
            gaps.append("precise = %s (want AndroidPreciseLocation(...))" % m.group(1).strip())
    for name, src in other_sources.items():
        if re.search(r"\bclass\s+\w+\s*:\s*PreciseLocation\b|\bobject\s*:\s*PreciseLocation\b|\)\s*:\s*PreciseLocation\b|\bPreciseLocation\s*\{", lex(src, "kt")[0]):
            gaps.append("%s implements PreciseLocation" % name)
    return gaps


def body_of_call(code, at):
    """The text between the parentheses of the call whose name starts at [at] (balanced)."""
    start = code.index("(", at)
    depth = 0
    for i in range(start, len(code)):
        if code[i] == "(":
            depth += 1
        elif code[i] == ")":
            depth -= 1
            if depth == 0:
                return code[start + 1:i]
    return code[start + 1:]


def sw_precise_gaps(model_src, app_sources):
    """iOS: the model's default `precise:` is CLPreciseLocation(); no `ImHereModel(` call in ANY app file passes `precise:`.
    [app_sources] is {name: source} for every Swift file of the app target (the tests may pass fakes; the app never)."""
    gaps = []
    code = lex(model_src, "sw")[0]
    if not re.search(r"precise:\s*any PreciseLocation\s*=\s*CLPreciseLocation\(\)", code):
        gaps.append("ImHereModel's default precise: is not CLPreciseLocation()")
    built = 0
    for name, src in app_sources.items():
        app = lex(src, "sw")[0]
        for m in re.finditer(r"\bImHereModel\(", app):
            built += 1
            if re.search(r"\bprecise\s*:", body_of_call(app, m.start())):
                gaps.append("%s passes precise: to ImHereModel" % name)
    if not built:
        gaps.append("the iOS app builds no ImHereModel")
    return gaps


def seam_gaps(main_sources):
    """The dev seam: exactly one call of devShowApproxSheet in all of main, in MainActivity, with `dateDemo` in the same
    LaunchedEffect (so a real date can never raise the sheet by itself)."""
    gaps, calls = [], []
    for name, src in main_sources.items():
        code = lex(src, "kt")[0]
        for m in re.finditer(r"\bdevShowApproxSheet\s*\(", code):
            if re.search(r"\bfun\s+$", code[:m.start()]):
                continue
            calls.append((name, code, m.start()))
    if len(calls) != 1:
        return ["devShowApproxSheet has %d callers (want exactly 1)" % len(calls)]
    name, code, at = calls[0]
    if not name.endswith("MainActivity.kt"):
        gaps.append("devShowApproxSheet is called from %s, not MainActivity.kt" % name)
    effect = code.rfind("LaunchedEffect", 0, at)
    if effect < 0 or "dateDemo" not in code[effect:at]:
        gaps.append("the devShowApproxSheet call is not inside a dateDemo-gated LaunchedEffect")
    return gaps


kt_main = read(os.path.join(KT_ROOT, "MainActivity.kt"))
kt_others = {os.path.relpath(f, KT_ROOT): read(f) for f in files_under(KT_ROOT, (".kt",)) if not f.endswith("MainActivity.kt")}
kt_others.pop(os.path.join("imhere", "PreciseLocation.kt"), None)  # the real reader's own file
sw_model = read(os.path.join(SW, "ImHereModel.swift"))
sw_app = read(os.path.join(SW, "ShowUpWelcomeApp.swift"))
sw_app_files = {os.path.relpath(f, SW): read(f) for f in files_under(SW, (".swift",))}
kt_debug = {"debug/" + os.path.relpath(f, os.path.join(APP, "debug")): read(f) for f in files_under(os.path.join(APP, "debug"), (".kt",))}
kt_all_main = dict(kt_others, **{"MainActivity.kt": kt_main})
check("Android passes the real AndroidPreciseLocation to the I'm here model, and no other main file implements the reader",
      not kt_precise_gaps(kt_main, dict(kt_others, **kt_debug)))
check("the dev seam devShowApproxSheet has one caller, in MainActivity's dateDemo-gated effect", not seam_gaps(kt_all_main))
check("iOS defaults the model's precise to CLPreciseLocation and the app passes none", not sw_precise_gaps(sw_model, sw_app_files))
check("the precise check reports a dev stand-in passed on Android (mutation)",
      bool(kt_precise_gaps(kt_main.replace("precise = AndroidPreciseLocation(applicationContext)", "precise = dateDemo ?: AndroidPreciseLocation(applicationContext)"), kt_others)))
check("the precise check reports a lambda passed on Android (mutation)",
      bool(kt_precise_gaps(kt_main.replace("precise = AndroidPreciseLocation(applicationContext)", "precise = PreciseLocation { false }"), kt_others)))
check("the precise check reports a second implementer in main (mutation)",
      bool(kt_precise_gaps(kt_main, dict(kt_others, **{"dev/Fake.kt": "class FakePrecise : PreciseLocation { override fun isApproximate() = false }"}))))
check("the precise check reports the iOS default swapped (mutation)",
      bool(sw_precise_gaps(sw_model.replace("= CLPreciseLocation()", "= NeverApproximate()"), sw_app_files)))
check("the precise check reports a fake passed from ShowUpWelcomeApp (mutation)",
      bool(sw_precise_gaps(sw_model, dict(sw_app_files, **{"ShowUpWelcomeApp.swift": sw_app.replace("ledger: InMemoryBothHereLedger(),", "ledger: InMemoryBothHereLedger(), precise: DemoPrecise(),", 1)}))))
check("the precise check reports a fake passed from another iOS app file (mutation)",
      bool(sw_precise_gaps(sw_model, dict(sw_app_files, **{"DevThing.swift": "let m = ImHereModel(store: s, reader: r, ledger: l, precise: NeverApproximate())"}))))
check("the precise check reports an implementer in Android src/debug (mutation)",
      bool(kt_precise_gaps(kt_main, dict(kt_others, **dict(kt_debug, **{"debug/Fake.kt": "object : PreciseLocation { override fun isApproximate() = false }"})))))
check("the seam check reports a second caller (mutation)",
      bool(seam_gaps(dict(kt_all_main, **{"dev/X.kt": "fun f(vm: ImHereViewModel) { vm.devShowApproxSheet() }"}))))
check("the seam check reports a caller outside the dateDemo gate (mutation)",
      bool(seam_gaps({"MainActivity.kt": "LaunchedEffect(imHere) { imHere?.devShowApproxSheet() }"})))
check("the seam check reports no caller at all (mutation)", bool(seam_gaps({"MainActivity.kt": "val x = 1"})))

print("I'm here conformance: %d checks" % count)
if failures:
    for name in failures:
        print("  x " + name)
    sys.exit(1)
print("all passed")
