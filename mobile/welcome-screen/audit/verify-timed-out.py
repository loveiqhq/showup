"""
verify-timed-out.py -- Date 09, "Your date has ended" (SHOWUP-200) against its ticket, on both apps and the server.

Reads the ticket's `## Copy -- final strings` section AT RUN TIME (design_handoff_showup/date/tickets/09-timed-out.md)
and checks every backticked string of it, exactly, in the D section of the Kotlin and the Swift copy file, the
literals read in file order and joined across adjacent literals. `{name}` / `{time}` match the app's own placeholder
(`%s`, `$name`, `\\(name)`); the `*italic*` / `**bold**` marks are stripped, because the apps draw each run in its own style.

Then: D's copy holds no `no-show`, `uncomfortable`, gendered pronoun or digit (the 2 of the ticket's "2 hours" aside);
one PartnerEndedScreen per platform; `date_timed_out` / `Date - Timed out` in both ProfileScreens, stamped with enums.json's
registry_version (read, not typed: 1.4.40 when Date 09 shipped);
no client fires date_ended, date_cancelled or date_ended_in_chat from the D code (MeetClock, the D copy, the whole of
PartnerEndedScreen / Rules / Route and ActiveDate, and every timed-out branch of the routing); the server's EndDateDto
and the dev partner-ends DTO cannot accept timed_out / auto_switch and share one DateEndReason list; DATE_TIMEOUT_ENABLED
is on only for `true`.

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
TICKET = os.path.join(ROOT, "design_handoff_showup", "date", "tickets", "09-timed-out.md")
KT_ROOT = os.path.join(MOBILE, "android-preview-project", "app", "src", "main", "java", "com", "showup")
SW = os.path.join(MOBILE, "ios-app", "ShowUpWelcome")
KT_DIR = os.path.join(KT_ROOT, "date", "partnerend")
SRV = os.path.join(ROOT, "src", "modules", "dates")

PRONOUN = re.compile(r"\b(she|he|her|his|him|hers)\b", re.I)
D_BANNED = ("no-show", "uncomfortable")
# Read from enums.json, as verify-profile.py does: a literal here pinned 1.4.40 while I'm here (SHOWUP-211) moved the
# registry to 1.4.44, and the check could only have been made to agree by typing the new number in again.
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
    """Both readings of a D region: literals apart (newline) and fused (as drawn). The sub's own '2 hours' is the ticket's."""
    lits = copy_literals(d_src)
    hits = []
    for text in ("\n".join(lits), "".join(lits)):
        hits += [m.group(0).lower() for m in PRONOUN.finditer(text)]
        hits += [w for w in D_BANNED if w in text.lower()]
        hits += re.findall(r"\d", text.replace("2 hours", ""))
    return hits


def decls(src, kind):
    code = strip_comments(src)
    pat = r"\bfun PartnerEndedScreen\(" if kind == "kt" else r"\bstruct PartnerEndedScreen\b"
    return len(re.findall(pat, code))


def has_row(src, kind):
    """`date_timed_out` and `Date - Timed out`, as the Kotlin enum writes them or the Swift case and its name table."""
    if kind == "kt":
        return bool(re.search(r'"date_timed_out"\s*,\s*"Date - Timed out"', src))
    return '"date_timed_out"' in src and '"Date - Timed out"' in src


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


TIMED = re.compile(r"timed_?out|auto_?switch", re.I)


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


def switch_only_true(src):
    code = strip_comments(src)
    m = re.search(r"export function dateTimeoutEnabled\([^)]*\)[^{]*\{(.*?)\n\}", code, flags=re.S)
    if not m:
        return False
    body = " ".join(m.group(1).split())
    return bool(re.fullmatch(r"return flag\?\.trim\(\)\.toLowerCase\(\) === 'true';", body))


def spec_pins_off(src):
    """An array of off cases that holds the unset value (a bare `undefined`, not the string), 'false' and '1'."""
    unset = re.search(r"\[[^\]]*(?<![\w'\"])undefined(?![\w'\"])[^\]]*\]", src)
    return bool(unset) and all(re.search(r"\[[^\]]*%s[^\]]*\]" % re.escape(v), src) for v in ("'false'", "'1'")) \
        and "toBe(false)" in src


# the sources
kt_copy_src = read(os.path.join(KT_DIR, "PartnerEndedCopy.kt"))
sw_copy_src = read(os.path.join(SW, "PartnerEndedCopy.swift"))
kt_d = group_of(kt_copy_src, "// D ·", None)
sw_d = group_of(sw_copy_src, "// D ·", "// CTA")
kt_d_copy = literal_stream(kt_d)
sw_d_copy = literal_stream(sw_d)
check("both D sections were read (%d / %d literal characters)" % (len(kt_d_copy), len(sw_d_copy)),
      len(kt_d_copy) > 150 and len(sw_d_copy) > 150)
# the CTA is shared by all four flows, so it is read from the whole file
kt_all_copy = literal_stream(kt_copy_src)
sw_all_copy = literal_stream(sw_copy_src)

# the ticket's copy, run by run
ticket = read(TICKET)
section = ticket.split("## Copy", 1)[1].split("\n## ", 1)[0]


def ticket_strings(sec):
    """(every backticked string that is not a placeholder, the string of each `- Label: `string`` line)."""
    quoted = re.findall(r"`([^`]+)`", sec)
    every = [q for q in dict.fromkeys(quoted) if not HOLE.fullmatch(q)]
    lines = list(dict.fromkeys(re.findall(r"^- [^:\n]+: `([^`]+)`", sec, flags=re.M)))
    return every, lines


strings, labelled = ticket_strings(section)
check("the ticket's copy section was read (%d strings, one per labelled line)" % len(strings),
      len(strings) > 0 and strings == labelled)
for want in ("Your date has *ended.*", "Proceed to review",
             "We closed your date with {name} automatically, 2 hours after the meet time ({time})."):
    check("the ticket spells %r" % want, want in strings)

d_strings = [s for s in strings if s != "Proceed to review"]
kt_missing = missing_from(d_strings, kt_d_copy, "Android") + missing_from(["Proceed to review"], kt_all_copy, "Android")
sw_missing = missing_from(d_strings, sw_d_copy, "iOS") + missing_from(["Proceed to review"], sw_all_copy, "iOS")
check("every ticket string is in Android's copy file, exactly (%d strings)" % len(strings), not kt_missing)
check("every ticket string is in iOS's copy file, exactly (%d strings)" % len(strings), not sw_missing)
failures.extend(kt_missing + sw_missing)
check("Android's no-time sub is the ticket's sub without the parenthesis",
      "We closed your date with %s automatically, 2 hours after the meet time." in kt_d_copy)
check("iOS's no-time sub is the ticket's sub without the parenthesis",
      bool(re.search(r"We closed your date with " + PH + r" automatically, 2 hours after the meet time\.", sw_d_copy)))

# word rules, on the ticket's strings and on the apps' D sections
quoted_text = "\n".join(strings)
check("D on the ticket holds no no-show, uncomfortable, gendered pronoun or digit (bar '2 hours')",
      not d_rules("".join('"%s"\n' % s for s in strings)))
check("D on Android holds no no-show, uncomfortable, gendered pronoun or digit (literals apart and fused)",
      not d_rules(kt_d))
check("D on iOS holds no no-show, uncomfortable, gendered pronoun or digit (literals apart and fused)",
      not d_rules(sw_d))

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
check("Android: date_timed_out / 'Date - Timed out' is in ProfileScreen", has_row(kt_prof, "kt"))
check("iOS: date_timed_out / 'Date - Timed out' is in ProfileScreen", has_row(sw_prof, "sw"))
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
KT_ROUTING_FILES = [os.path.join(KT_ROOT, "date", "cancel", "CancelRules.kt"), os.path.join(KT_ROOT, "chat", "ChatRouting.kt")]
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
to_spec = read(os.path.join(SRV, "util", "date-timeout.spec.ts"))
check("dateTimeoutEnabled is true only for 'true', any case", switch_only_true(to_src))
check("its spec asserts unset (undefined), 'false' and '1' are off", spec_pins_off(to_spec))

# it can fail: one negative self-test per group
victim = "tell us how it went in the review."
check("the mutation check has a string to remove", victim in kt_d_copy and victim in sw_d_copy)
check("the copy check reports a string removed from the Android copy (mutation)",
      any("how it went" in m for m in missing_from(d_strings, kt_d_copy.replace(victim, ""), "Android")))
check("the copy check reports a string removed from the iOS copy (mutation)",
      any("how it went" in m for m in missing_from(d_strings, sw_d_copy.replace(victim, ""), "iOS")))
check("the copy check reports an apostrophe changed to typographic (mutation)",
      any("you're free" in m for m in missing_from(d_strings, kt_d_copy.replace("you're", "you’re"), "Android")))
check("the copy check reports a missing name placeholder (mutation)",
      any("closed your date with" in m for m in
          missing_from(d_strings, kt_d_copy.replace("closed your date with $name", "closed your date with"), "Android")))
check("the copy check reports a missing time placeholder (mutation)",
      any("meet time (" in m for m in missing_from(d_strings, kt_d_copy.replace("($time)", "()"), "Android")))
check("the copy check accepts both apps' placeholders and strips the marks (mutation)",
      not missing_from(["We closed {name} at {time}."], "We closed %s at %s.", "x")
      and not missing_from(["We closed {name} at {time}."], "We closed \\(name) at \\(time).", "x")
      and not missing_from(["Hi *{name}* **now**"], "Hi $name now", "x"))
check("the word rules report a pronoun, no-show, uncomfortable and a digit (mutation)",
      "she" in d_rules(kt_d + '\nconst val X = "so she said"\n')
      and "no-show" in d_rules(sw_d + '\nstatic let x = "a no-show"\n')
      and "uncomfortable" in d_rules(sw_d + '\nstatic let x = "Uncomfortable"\n')
      and "3" in d_rules(kt_d + '\nconst val X = "in 3 days"\n'))
check("the word rules ignore 'the' and a digit in a test tag (mutation)",
      not d_rules('const val X = "the other one"') and not d_rules(kt_d + '\nModifier.testTag("a1b2")\n'))
check("a copy literal on a line that holds `id:` or `id =` is still read; only the identifier literal is dropped (mutation)",
      copy_literals('Text("Your id: she said", id = "x1")') == ["Your id: she said"]
      and copy_literals('val id = "she"') == [] and copy_literals('screenId: String = "date_timed_out"') == []
      and copy_literals('Row(id = 3, label = "Some copy")') == ["Some copy"]
      and "she" in d_rules('Text("Paid: so she said", id = "x1")')
      and "she" in d_rules('Text("We have your id = she", modifier = Modifier.testTag("t"))'))
extra = ticket_strings(section + "- Footer: `A sixth line.`\n")[0]
check("the ticket check derives its string count from the ticket and reports an extra line the apps lack (mutation)",
      ticket_strings(section)[0] == ticket_strings(section)[1]
      and len(extra) == len(strings) + 1
      and any("sixth line" in m for m in missing_from(extra, kt_d_copy, "Android"))
      and ticket_strings(section + "Note: `stray`\n")[0] != ticket_strings(section + "Note: `stray`\n")[1])
check("the pronoun rule reports a pronoun that sits across two literals (mutation)",
      "he" in d_rules('listOf(p("t"), p("he"))') and "his" in d_rules('listOf(p("hi"), p("s"))'))
check("the single-screen check reports a second PartnerEndedScreen (mutation)",
      decls(kt_all + "\nfun PartnerEndedScreen(x: Int) {}\n", "kt") == 2
      and decls(sw_all + "\nstruct PartnerEndedScreen: View {}\n", "sw") == 2)
check("the id check reports a missing row (mutation)",
      not has_row(kt_prof.replace("date_timed_out", "x"), "kt")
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
check("the switch check reports a switch that is on by default (mutation)",
      not switch_only_true(to_src.replace("=== 'true'", "!== 'false'"))
      and not switch_only_true(to_src.replace("flag?.trim()", "(flag ?? 'true').trim()")))
check("the spec check reports a spec that dropped an off case (mutation)",
      not spec_pins_off(to_spec.replace("'1',", "")) and not spec_pins_off(to_spec.replace("'false',", "")))
check("the spec check reports a spec that dropped the unset case, or wrote it as a string (mutation)",
      not spec_pins_off(to_spec.replace("undefined,", ""))
      and not spec_pins_off(to_spec.replace("undefined,", "'undefined',"))
      and not spec_pins_off(to_spec.replace("toBe(false)", "toBe(true)")))
check("the event check finds an event injected into the real D logic and routing source (mutation)",
      d_logic_fires({**kt_logic, KT_LOGIC_FILES[0]: kt_logic[KT_LOGIC_FILES[0]] + '\nprivate const val X = "date_ended"\n'}, kt_routing)
      and d_logic_fires({**kt_logic, KT_LOGIC_FILES[3]: kt_logic[KT_LOGIC_FILES[3]] + '\nval e = "date_cancelled"\n'}, kt_routing)
      and d_logic_fires({**sw_logic, SW_LOGIC_FILES[2]: sw_logic[SW_LOGIC_FILES[2]] + '\nlet e = "date_ended_in_chat"\n'}, sw_routing)
      and d_logic_fires({**sw_logic, SW_LOGIC_FILES[1]: sw_logic[SW_LOGIC_FILES[1]] + '\nfunc f() { tracker.report(.dateEnded) }\n'}, sw_routing)
      and d_logic_fires(kt_logic, {p: t.replace("PartnerScreen.DateTimedOut.takeIf", 'report("date_ended"); PartnerScreen.DateTimedOut.takeIf')
                                   for p, t in kt_routing.items()})
      and d_logic_fires(sw_logic, {p: t.replace("return .partnerEnded(.dateTimedOut)",
                                                'AppAnalytics.shared.report(.dateEnded); return .partnerEnded(.dateTimedOut)')
                                   for p, t in sw_routing.items()}))
check("the event check ignores a route NAME outside the timed-out branches (mutation)",
      not d_logic_fires({}, {"x": "fun f() = AppRoute.DateEnded\nfun g() { if (r == OutcomeReason.TimedOut) go() }\n"}))

print("timed-out conformance: %d checks" % count)
if failures:
    for name in failures:
        print("  x " + name)
    sys.exit(1)
print("all passed")
