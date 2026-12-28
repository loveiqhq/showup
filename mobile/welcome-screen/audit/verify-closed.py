"""
verify-closed.py -- a date the server closed, against its two tickets, on both apps and the server: Date 09, "Closed at
meet + 2 h" (SHOWUP-218) and Date 12, "Account blocked or deleted during the date" (SHOWUP-219). It replaces
verify-timed-out.py, whose ticket (SHOWUP-200) is retired.

Reads each ticket's `## Copy -- final strings` section AT RUN TIME (design_handoff_showup/date/tickets/) and checks every
backticked string of it, exactly, in the apps' copy: PartnerEndedCopy, the shared rows of CancelCopy, and DeleteAccount for the
refusal alert. `{name}` / `{meet}` match the app's own placeholder; the `*italic*` / `**bold**` marks are stripped.

Then: the copy says no verdict word, no reason the account is gone and no pronoun about the other person; one PartnerEndedScreen
per platform; the server's EndCase values are both apps' EndCase values; `date_timed_out` and `date_partner_account_gone` are in
both ProfileScreens, stamped with enums.json's registry_version; no client fires date_ended, date_cancelled or
date_ended_in_chat from this code; the server's EndDateDto and the dev partner-ends DTO cannot accept a system reason and share
one DateEndReason list; DATE_TIMEOUT_ENABLED is on unless `false`; both apps' reviews switch is off until flow 10.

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
TICKETS = [os.path.join(ROOT, "design_handoff_showup", "date", "tickets", n) for n in ("09-closed-at-meet-plus-2h.md", "12-account-gone.md")]
KT_ROOT = os.path.join(MOBILE, "android-preview-project", "app", "src", "main", "java", "com", "showup")
SW = os.path.join(MOBILE, "ios-app", "ShowUpWelcome")
KT_DIR = os.path.join(KT_ROOT, "date", "partnerend")
SRV = os.path.join(ROOT, "src", "modules", "dates")

PRONOUN = re.compile(r"\b(she|he|her|his|him|hers|they|them|their)\b", re.I)
# A verdict on the other person, or why an account is gone: neither is ever said.
D_BANNED = ("no-show", "uncomfortable", "waiting", "blocked", "deleted", "banned", "%")
REGISTRY = json.load(io.open(os.path.join(ROOT, "design_handoff_showup", "tracking", "enums.json"),
                             encoding="utf-8"))["registry_version"]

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


# What sits right before a literal that is an identifier, not words a person reads: a test tag, an accessibility id,
# a screen id, `id =`, `TAG =`. Only THAT literal is dropped; a copy literal on the same line stays (SHOWUP-200 review).
NON_COPY_BEFORE = re.compile(
    r"(?:testTag|accessibilityIdentifier|screen_?id|\bid|\bTAG)\w*\s*(?::\s*[\w.<>?]+\s*)?[(=:]\s*$", re.I)
LITERAL = re.compile(r'"((?:[^"\\]|\\.)*)"')


def copy_literals(source):
    out = []
    for line in strip_comments(source).split("\n"):
        before = 0
        for m in LITERAL.finditer(line):
            if not NON_COPY_BEFORE.search(line[before:m.start()]):
                out.append(m.group(1))
            before = m.end()
    return out


def literal_stream(source):
    return "".join(copy_literals(source))


def app_files(root, suffix):
    out = []
    for d, _, names in os.walk(root):
        if os.sep + "build" in d or os.sep + ".build" in d:
            continue
        out += [os.path.join(d, n) for n in names if n.endswith(suffix)]
    return sorted(out)


# a placeholder as either app writes it: %s, $name, ${name}, \(name)
PH = r"(?:%s|%d|\$\{[^}]*\}|\$\w+|\\\([^)]*\))"
MARKS = re.compile(r"\*\*|\*")
HOLE = re.compile(r"\{[^}]*\}")


def pattern(s):
    return PH.join(re.escape(part) for part in HOLE.split(s))


def missing_from(strings, source, label):
    return ["ticket copy on %s: %r" % (label, s) for s in strings
            if not re.search(pattern(MARKS.sub("", s)), source)]


def group_of(src, start, end):
    """The literals between two `// X .` section comments of a copy file, cut before comments are stripped."""
    a = src.index(start)
    b = src.index(end, a) if end else len(src)
    return src[a:b]


def d_rules(d_src):
    """Both readings of the region: literals apart (newline) and fused (as drawn)."""
    lits = copy_literals(d_src)
    hits = []
    for text in ("\n".join(lits), "".join(lits)):
        hits += [m.group(0).lower() for m in PRONOUN.finditer(text)]
        hits += [w for w in D_BANNED if w in text.lower()]
    return hits


def decls(src, kind):
    code = strip_comments(src)
    pat = r"\bfun PartnerEndedScreen\(" if kind == "kt" else r"\bstruct PartnerEndedScreen\b"
    return len(re.findall(pat, code))


IDS = (("date_timed_out", "Date - Timed out"), ("date_partner_account_gone", "Date - Partner account gone"))


def has_row(src, kind):
    """Each id and name, as the Kotlin enum writes them or the Swift case and its name table."""
    if kind == "kt":
        return all(re.search(r'"%s"\s*,\s*"%s"' % row, src) for row in IDS)
    return all('"%s"' % sid in src and '"%s"' % name in src for sid, name in IDS)


def stamp_ok(src, kind):
    pat = (r'FIELD_REGISTRY_VERSION\s*=\s*"%s"' if kind == "kt" else r'fieldRegistryVersion\s*=\s*"%s"') % re.escape(REGISTRY)
    return bool(re.search(pat, src))


EVENT = re.compile(r"\b(?:date_?ended(?:_in_chat)?|date_?cancelled)\b|\bDATE_(?:ENDED|CANCELLED)\b", re.I)


def fires_server_event(src):
    return bool(EVENT.search(strip_comments(src)))


def timed_out_branches(src):
    """Every line that names timed out, with the braces it opens read to their close: the branch, not the file."""
    code = strip_comments(src).split("\n")
    out = []
    for i, line in enumerate(code):
        if TIMED.search(line):
            depth, j, block = 0, i, []
            while j < len(code):
                block.append(code[j])
                depth += code[j].count("{") - code[j].count("}")
                if depth <= 0 or j - i > 40:
                    break
                j += 1
            out.append("\n".join(block))
    return out


def d_logic_fires(whole_files, routing_files):
    """Whether D's own code (whole files) or the timed-out branches of the routing files fire a server event."""
    return any(fires_server_event(t) for t in whole_files.values()) \
        or any(fires_server_event(b) for t in routing_files.values() for b in timed_out_branches(t))


def array_body(src, name):
    m = re.search(r"export const %s\s*=\s*\[(.*?)\]" % name, src, flags=re.S)
    return m.group(1) if m else None


TIMED = re.compile(r"timed_?out|auto_?switch|account_?gone", re.I)


def dto_accepts_system_values(dto_src, end_src):
    """True when the DTO's @IsIn lists could take a system value."""
    reasons = array_body(end_src, "CLIENT_END_REASONS")
    entries = array_body(end_src, "CLIENT_END_ENTRIES")
    if reasons is None or entries is None:
        return True
    in_lists = [x.strip() for x in re.findall(r"@IsIn\(([^)]*)\)", strip_comments(dto_src))]
    if sorted(in_lists) != ["CLIENT_END_ENTRIES", "CLIENT_END_REASONS"]:
        return True
    return bool(TIMED.search(reasons) or TIMED.search(entries) or TIMED.search(strip_comments(dto_src)))


def dev_dto_client_only(dev_src):
    """The dev partner-ends DTO validates and documents against CLIENT_END_REASONS, never the whole EndReason."""
    code = strip_comments(dev_src)
    m = re.search(r"class DevDatePartnerEndsDto\s*\{(.*?)\n\}", code, flags=re.S)
    if not m:
        return False
    body = m.group(1)
    return "@IsIn(CLIENT_END_REASONS)" in body and "enum: CLIENT_END_REASONS" in body \
        and "IsEnum" not in body and not TIMED.search(body)


def one_end_reason_list(sources):
    """Every `enumName: 'DateEndReason'` in the server is declared with CLIENT_END_REASONS: one list, so the OpenAPI
    schema does not depend on which DTO the generator scans last."""
    found = 0
    for src in sources:
        for m in re.finditer(r"enum:\s*([\w.]+)\s*,\s*enumName:\s*'DateEndReason'", strip_comments(src)):
            found += 1
            if m.group(1) != "CLIENT_END_REASONS":
                return False
    return found >= 2


def switch_off_only_false(src):
    code = strip_comments(src)
    m = re.search(r"export function dateTimeoutEnabled\([^)]*\)[^{]*\{(.*?)\n\}", code, flags=re.S)
    if not m:
        return False
    body = " ".join(m.group(1).split())
    return bool(re.fullmatch(r"return flag\?\.trim\(\)\.toLowerCase\(\) !== 'false';", body))


def case_values(src, kind):
    """The EndCase wire values, in order, of the server enum, the Kotlin enum or the Swift enum."""
    code = strip_comments(src)
    m = re.search(r"enum (?:class )?EndCase\b[^{]*\{(.*?)\n\}", code, flags=re.S)
    if not m:
        return []
    body = m.group(1)
    if kind == "ts":
        return re.findall(r"\w+\s*=\s*'(\w+)'", body)
    if kind == "kt":
        return re.findall(r'^\s*\w+\("(\w+)"', body, flags=re.M)
    out = []
    for name, value in re.findall(r'^\s*case (\w+)(?: = "(\w+)")?$', body, flags=re.M):
        out.append(value or name)
    return out


# the sources
MARK = "// Date 09 (SHOWUP-218)"
kt_copy_src = read(os.path.join(KT_DIR, "PartnerEndedCopy.kt"))
sw_copy_src = read(os.path.join(SW, "PartnerEndedCopy.swift"))
kt_d = group_of(kt_copy_src, MARK, None)
sw_d = group_of(sw_copy_src, MARK, None)
check("both sections were read (%d / %d characters)" % (len(kt_d), len(sw_d)), len(kt_d) > 1000 and len(sw_d) > 1000)
kt_all_copy = literal_stream(kt_copy_src) + literal_stream(read(os.path.join(KT_ROOT, "date", "cancel", "CancelCopy.kt"))) \
    + literal_stream(read(os.path.join(KT_ROOT, "account", "DeleteAccount.kt")))
sw_all_copy = literal_stream(sw_copy_src) + literal_stream(read(os.path.join(SW, "CancelCopy.swift"))) \
    + literal_stream(read(os.path.join(SW, "DeleteAccount.swift")))

# the tickets' copy
sections = [read(t).split("## Copy", 1)[1].split("\n## ", 1)[0] for t in TICKETS]


def ticket_strings(sec):
    return [q for q in dict.fromkeys(re.findall(r"`([^`]+)`", sec)) if not HOLE.fullmatch(q)]


strings = list(dict.fromkeys(q for sec in sections for q in ticket_strings(sec)))
check("both copy sections were read (%d strings)" % len(strings), [len(ticket_strings(x)) for x in sections] == [12, 11])
for want in ("Your date has ended.", "Your date is off.", "Your date is still on", "OK",
             "We closed your date with {name} automatically, 2 hours after the meet time ({meet})."):
    check("the tickets spell %r" % want, want in strings)
kt_missing = missing_from(strings, kt_all_copy, "Android")
sw_missing = missing_from(strings, sw_all_copy, "iOS")
check("every ticket string is in Android's copy, exactly (%d strings)" % len(strings), not kt_missing)
check("every ticket string is in iOS's copy, exactly (%d strings)" % len(strings), not sw_missing)
failures.extend(kt_missing + sw_missing)
NO_TIME = r"We closed your date with " + PH + r" automatically, 2 hours after the meet time\."
check("both apps drop the parenthesis when an older server sends no meet time",
      bool(re.search(NO_TIME, kt_all_copy) and re.search(NO_TIME, sw_all_copy)))

for label, region in (("the tickets", "".join('"%s"\n' % x for x in strings)), ("Android", kt_d), ("iOS", sw_d)):
    check("the copy on %s holds no pronoun, no verdict and no reason the account is gone" % label, not d_rules(region))

# one screen, the id and stamp, no server event
kt_files = app_files(KT_ROOT, ".kt")
sw_files = app_files(SW, ".swift")
kt_all = "\n".join(read(p) for p in kt_files)
sw_all = "\n".join(read(p) for p in sw_files)
check("the sources were found (%d / %d)" % (len(kt_files), len(sw_files)), len(kt_files) >= 100 and len(sw_files) >= 100)
check("Android: exactly one PartnerEndedScreen (found %d)" % decls(kt_all, "kt"), decls(kt_all, "kt") == 1)
check("iOS: exactly one PartnerEndedScreen (found %d)" % decls(sw_all, "sw"), decls(sw_all, "sw") == 1)

kt_prof = read(os.path.join(KT_ROOT, "profile", "ProfileAnalytics.kt"))
sw_prof = read(os.path.join(SW, "ProfileAnalytics.swift"))
check("Android: both screen ids and names are in ProfileScreen", has_row(kt_prof, "kt"))
check("iOS: both screen ids and names are in ProfileScreen", has_row(sw_prof, "sw"))
check("Android: the registry stamp is %s" % REGISTRY, stamp_ok(kt_prof, "kt"))
check("iOS: the registry stamp is %s" % REGISTRY, stamp_ok(sw_prof, "sw"))

# the D code: its copy section, the clock it reads the meet time with, the screen, rules, route and ActiveDate in
# full (the DateTimedOut branches are in them), and every timed-out branch of the routing files, where a route NAME
# such as AppRoute.DateEnded is legitimate and only the timed-out branch is D's.
kt_d9 = read(os.path.join(KT_DIR, "MeetClock.kt")) + "\n" + kt_d
sw_d9 = read(os.path.join(SW, "MeetClock.swift")) + "\n" + sw_d
check("Android: the D code was found (%d characters)" % len(kt_d9), len(kt_d9) > 500)
check("iOS: the D code was found (%d characters)" % len(sw_d9), len(sw_d9) > 500)
check("Android: the D code never fires date_ended, date_cancelled or date_ended_in_chat", not fires_server_event(kt_d9))
check("iOS: the D code never fires date_ended, date_cancelled or date_ended_in_chat", not fires_server_event(sw_d9))

KT_LOGIC_FILES = [os.path.join(KT_DIR, n) for n in ("PartnerEndedScreen.kt", "PartnerEndedRules.kt", "PartnerEndedRoute.kt")] \
    + [os.path.join(KT_ROOT, "date", "ActiveDate.kt")]
SW_LOGIC_FILES = [os.path.join(SW, n) for n in ("PartnerEndedScreen.swift", "PartnerEndedRules.swift",
                                                "PartnerEndedRoute.swift", "ActiveDate.swift")]
KT_ROUTING_FILES = [os.path.join(KT_ROOT, "date", "cancel", "CancelRules.kt")]
SW_ROUTING_FILES = [os.path.join(SW, "CancelRules.swift")]
kt_logic = {p: read(p) for p in KT_LOGIC_FILES}
sw_logic = {p: read(p) for p in SW_LOGIC_FILES}
kt_routing = {p: read(p) for p in KT_ROUTING_FILES}
sw_routing = {p: read(p) for p in SW_ROUTING_FILES}
check("the real D logic files were found (%d / %d characters)"
      % (sum(map(len, kt_logic.values())), sum(map(len, sw_logic.values()))),
      all(len(t) > 300 for t in list(kt_logic.values()) + list(sw_logic.values())))
check("every routing file has a timed-out branch to scan (%d / %d)"
      % (sum(len(timed_out_branches(t)) for t in kt_routing.values()),
         sum(len(timed_out_branches(t)) for t in sw_routing.values())),
      all(timed_out_branches(t) for t in list(kt_routing.values()) + list(sw_routing.values())))
check("Android: the DateTimedOut screen, rules, route, ActiveDate and routing branches fire no date_ended, "
      "date_cancelled or date_ended_in_chat", not d_logic_fires(kt_logic, kt_routing))
check("iOS: the dateTimedOut screen, rules, route, ActiveDate and routing branches fire no date_ended, "
      "date_cancelled or date_ended_in_chat", not d_logic_fires(sw_logic, sw_routing))

# the server
dto_src = read(os.path.join(SRV, "dto", "end-date.dto.ts"))
end_src = read(os.path.join(SRV, "util", "date-end.ts"))
check("the server's EndDateDto cannot accept timed_out / auto_switch", not dto_accepts_system_values(dto_src, end_src))
dev_src = read(os.path.join(ROOT, "src", "modules", "date-screen", "date-dev.controller.ts"))
check("the dev partner-ends DTO takes only the three Date 06 reasons (CLIENT_END_REASONS)", dev_dto_client_only(dev_src))
check("every DateEndReason in the server is declared with CLIENT_END_REASONS (one list, no scan-order contract)",
      one_end_reason_list([dto_src, dev_src]))
to_src = read(os.path.join(SRV, "util", "date-timeout.ts"))
check("dateTimeoutEnabled is off only for 'false', any case", switch_off_only_false(to_src))
ts_case_src = read(os.path.join(SRV, "util", "date-close.ts"))
kt_case_src = kt_logic[KT_LOGIC_FILES[3]]
sw_case_src = sw_logic[SW_LOGIC_FILES[3]]
cases = case_values(ts_case_src, "ts")
check("the server, Android and iOS name the same eight end cases (%s)" % ", ".join(cases),
      len(cases) == 8 and cases == case_values(kt_case_src, "kt") == case_values(sw_case_src, "sw"))


def reviews_off(src):
    return bool(re.search(r"\b(?:REVIEWS_SHIPPED|reviewsShipped)\b[^=\n]*=\s*false\b", strip_comments(src)))


kt_rules = read(os.path.join(KT_ROOT, "date", "end", "DateEndRules.kt"))
sw_rules = read(os.path.join(SW, "DateEndRules.swift"))
check("both apps' reviews switch is off until flow 10 ships", reviews_off(kt_rules) and reviews_off(sw_rules))

# it can fail: one negative self-test per group
for victim in ("Tell us how your time together was.", "had to cancel your date", "Your date is still on"):
    check("the copy check reports %r removed from either app (mutation)" % victim,
          victim in kt_all_copy and victim in sw_all_copy
          and any(victim in m for m in missing_from(strings, kt_all_copy.replace(victim, ""), "Android"))
          and any(victim in m for m in missing_from(strings, sw_all_copy.replace(victim, ""), "iOS")))
check("the copy check reports an apostrophe changed to typographic (mutation)",
      any("sorry" in m for m in missing_from(strings, kt_all_copy.replace("We're", "We\u2019re"), "Android")))
check("the copy check reports a missing name placeholder (mutation)",
      any("closed your date with" in m for m in
          missing_from(strings, re.sub(r"closed your date with " + PH, "closed your date with", kt_all_copy), "Android")))
check("the word rules report a pronoun, a verdict and a reason, and ignore 'the' (mutation)",
      "she" in d_rules(kt_d + '\nconst val X = "so she said"\n')
      and "blocked" in d_rules(sw_d + '\nstatic let x = "was blocked"\n')
      and "no-show" in d_rules(sw_d + '\nstatic let x = "a no-show"\n')
      and "his" in d_rules('listOf(p("hi"), p("s"))')
      and not d_rules('const val X = "the other one"'))
check("the case check reports a renamed or missing value (mutation)",
      case_values(kt_case_src.replace('"gone_here"', '"gone"'), "kt") != cases
      and case_values(sw_case_src.replace("    case both\n", ""), "sw") != cases)
check("the reviews check reports the switch turned on (mutation)",
      not reviews_off(re.sub(r"=\s*false\b", "= true", kt_rules)) and not reviews_off(re.sub(r"=\s*false\b", "= true", sw_rules)))
check("the single-screen check reports a second PartnerEndedScreen (mutation)",
      decls(kt_all + "\nfun PartnerEndedScreen(x: Int) {}\n", "kt") == 2
      and decls(sw_all + "\nstruct PartnerEndedScreen: View {}\n", "sw") == 2)
check("the id check reports a missing row (mutation)",
      not has_row(kt_prof.replace("date_partner_account_gone", "x"), "kt")
      and not has_row(sw_prof.replace("Date - Timed out", "x"), "sw"))
check("the stamp check reports a different registry version (mutation)",
      not stamp_ok(kt_prof.replace('"%s"' % REGISTRY, '"1.4.39"'), "kt")
      and not stamp_ok(sw_prof.replace('"%s"' % REGISTRY, '"1.4.39"'), "sw"))
for spelling in ('val e = "date_ended"', 'val e = "date_cancelled"', 'val e = "date_ended_in_chat"', "val e = DATE_ENDED",
                 "func dateEnded() {}", "x.report(.dateCancelled)"):
    check("the event check reports %r in D code (mutation)" % spelling, fires_server_event(spelling))
check("the event check ignores a comment and a route (mutation)",
      not fires_server_event('// "date_ended" is the server\'s\nval r = AppRoute.DateTimedOut\n'))
check("the DTO check reports a DTO it could not parse (mutation)",
      dto_accepts_system_values(dto_src, end_src.replace("CLIENT_END_REASONS", "REASONS_RENAMED"))
      and dto_accepts_system_values(dto_src, end_src.replace("CLIENT_END_ENTRIES", "ENTRIES_RENAMED"))
      and dto_accepts_system_values(dto_src.replace("@IsIn(CLIENT_END_ENTRIES)", ""), end_src)
      and dto_accepts_system_values("", end_src))
check("the dev DTO check reports the whole EndReason, a renamed class and a second enum list (mutation)",
      not dev_dto_client_only(dev_src.replace("@IsIn(CLIENT_END_REASONS)", "@IsEnum(EndReason)"))
      and not dev_dto_client_only(dev_src.replace("enum: CLIENT_END_REASONS", "enum: EndReason"))
      and not dev_dto_client_only(dev_src.replace("class DevDatePartnerEndsDto", "class Renamed"))
      and not one_end_reason_list([dto_src, dev_src.replace("enum: CLIENT_END_REASONS", "enum: EndReason")])
      and not one_end_reason_list([dto_src]))
check("the DTO check reports timed_out in a client list or a changed validator (mutation)",
      dto_accepts_system_values(dto_src, end_src.replace("EndReason.Uncomfortable,", "EndReason.Uncomfortable, 'timed_out',"))
      and dto_accepts_system_values(dto_src, end_src.replace("EndEntry.Report,", "EndEntry.Report, 'auto_switch',"))
      and dto_accepts_system_values(dto_src.replace("CLIENT_END_REASONS", "ALL_REASONS"), end_src))
check("the switch check reports a switch that is off by default (mutation)",
      not switch_off_only_false(to_src.replace("!== 'false'", "=== 'true'")))
check("the event check finds an event injected into the real D logic and routing source (mutation)",
      d_logic_fires({**kt_logic, KT_LOGIC_FILES[0]: kt_logic[KT_LOGIC_FILES[0]] + '\nprivate const val X = "date_ended"\n'}, kt_routing)
      and d_logic_fires({**kt_logic, KT_LOGIC_FILES[3]: kt_logic[KT_LOGIC_FILES[3]] + '\nval e = "date_cancelled"\n'}, kt_routing)
      and d_logic_fires({**sw_logic, SW_LOGIC_FILES[2]: sw_logic[SW_LOGIC_FILES[2]] + '\nlet e = "date_ended_in_chat"\n'}, sw_routing)
      and d_logic_fires({**sw_logic, SW_LOGIC_FILES[1]: sw_logic[SW_LOGIC_FILES[1]] + '\nfunc f() { tracker.report(.dateEnded) }\n'}, sw_routing)
      and d_logic_fires(kt_logic, {p: t.replace("OutcomeReason.TimedOut", 'report("date_ended"); OutcomeReason.TimedOut')
                                   for p, t in kt_routing.items()})
      and d_logic_fires(sw_logic, {p: t.replace("outcome.reason == .timedOut", 'report("date_ended"); outcome.reason == .timedOut')
                                   for p, t in sw_routing.items()}))
check("the event check ignores a route NAME outside the timed-out branches (mutation)",
      not d_logic_fires({}, {"x": "fun f() = AppRoute.DateEnded\nfun g() { if (r == OutcomeReason.TimedOut) go() }\n"}))

# The end shows live over whatever is up (218 AC 1, 219 AC 3): both hosts keep reading the date under what the Date screen
# opened and in Settings, and Search's screen_viewed names the outcome that led there. No unit test drives either host.
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
kt_host = strip_comments(read(os.path.join(HERE, "android-preview-project/app/src/main/java/com/showup/MainActivity.kt")))
sw_host = strip_comments(read(os.path.join(HERE, "ios-app/ShowUpWelcome/ShowUpWelcomeApp.swift")))
def live_everywhere(kt, sw):
    return (all("top.hasRoute<AppRoute.%s>()" % r in kt for r in ("DateProfile", "ChatTutorial", "ChangePicker"))
            and "LaunchedEffect(dateWatched, date)" in kt and "FlowScreen.CheckInSettings && dateState.date != null" in kt
            and kt.count("date.onScreen(true)") == 1
            and "onChange(of: dateIsWatched ? ObjectIdentifier(dateModel) : nil, initial: true)" in sw and "pollsDateUnder(chatPath.last)" in sw)
def outcome_is_referrer(kt, sw):
    return kt.count("nav.outcome ?: profileScreenOf(") == 3 and sw.count("outcomeReferrer ?? profileScreen(of: cameFrom)") == 3
check("the end reaches the profile, the tutorial, the picker and Settings live, both apps", live_everywhere(kt_host, sw_host))
check("Search's and the gate's referrer is the outcome screen after its button, both apps", outcome_is_referrer(kt_host, sw_host))
check("the live check reports a host that stops reading under the picker (mutation)",
      not live_everywhere(kt_host.replace("top.hasRoute<AppRoute.ChangePicker>()", "false"), sw_host))

print("closed-date conformance: %d checks" % count)
if failures:
    for name in failures:
        print("  x " + name)
    sys.exit(1)
print("all passed")
