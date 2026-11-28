"""
verify-timed-out.py -- Date 09, "Your date has ended" (SHOWUP-200) against its ticket, on both apps and the server.

Reads the ticket's `## Copy -- final strings` section AT RUN TIME (design_handoff_showup/date/tickets/09-timed-out.md)
and checks every backticked string of it, exactly, in the D section of the Kotlin and the Swift copy file, the
literals read in file order and joined across adjacent literals. `{name}` / `{time}` match the app's own placeholder
(`%s`, `$name`, `\\(name)`); the `*italic*` / `**bold**` marks are stripped, because the apps draw each run in its own style.

Then: D's copy holds no `no-show`, `uncomfortable`, gendered pronoun or digit (the 2 of the ticket's "2 hours" aside);
one PartnerEndedScreen per platform; `date_timed_out` / `Date - Timed out` in both ProfileScreens with registry 1.4.40;
no client fires date_ended, date_cancelled or date_ended_in_chat from the D code; the server's EndDateDto cannot
accept timed_out / auto_switch; DATE_TIMEOUT_ENABLED is on only for `true`.

Every group is run once more against a deliberately broken input and must report it.
"""
import io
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
REGISTRY = "1.4.40"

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


# A line that holds an identifier, not words a person reads: a test tag, an accessibility id, a screen id.
NON_COPY = re.compile(r"testTag|accessibilityIdentifier|screen_?id|\bid\s*[:=]|\bTAG\b", re.I)


def copy_literals(source):
    out = []
    for line in strip_comments(source).split("\n"):
        if not NON_COPY.search(line):
            out += re.findall(r'"((?:[^"\\]|\\.)*)"', line)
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


def switch_only_true(src):
    code = strip_comments(src)
    m = re.search(r"export function dateTimeoutEnabled\([^)]*\)[^{]*\{(.*?)\n\}", code, flags=re.S)
    if not m:
        return False
    body = " ".join(m.group(1).split())
    return bool(re.fullmatch(r"return flag\?\.trim\(\)\.toLowerCase\(\) === 'true';", body))


def spec_pins_off(src):
    return all(re.search(r"\[[^\]]*%s[^\]]*\]" % re.escape(v), src) for v in ("undefined", "'false'", "'1'")) \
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
quoted = re.findall(r"`([^`]+)`", section)
strings = [q for q in dict.fromkeys(quoted) if not HOLE.fullmatch(q)]
check("the ticket's copy section was read (%d strings)" % len(strings), len(strings) == 5)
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

# the D code: its copy section and the clock it reads the meet time with
kt_d9 = read(os.path.join(KT_DIR, "MeetClock.kt")) + "\n" + kt_d
sw_d9 = read(os.path.join(SW, "MeetClock.swift")) + "\n" + sw_d
check("Android: the D code was found (%d characters)" % len(kt_d9), len(kt_d9) > 500)
check("iOS: the D code was found (%d characters)" % len(sw_d9), len(sw_d9) > 500)
check("Android: the D code never fires date_ended, date_cancelled or date_ended_in_chat", not fires_server_event(kt_d9))
check("iOS: the D code never fires date_ended, date_cancelled or date_ended_in_chat", not fires_server_event(sw_d9))

# the server
dto_src = read(os.path.join(SRV, "dto", "end-date.dto.ts"))
end_src = read(os.path.join(SRV, "util", "date-end.ts"))
check("the server's EndDateDto cannot accept timed_out / auto_switch", not dto_accepts_system_values(dto_src, end_src))
to_src = read(os.path.join(SRV, "util", "date-timeout.ts"))
to_spec = read(os.path.join(SRV, "util", "date-timeout.spec.ts"))
check("dateTimeoutEnabled is true only for 'true', any case", switch_only_true(to_src))
check("its spec asserts unset, 'false' and '1' are off", spec_pins_off(to_spec))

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
check("the pronoun rule reports a pronoun that sits across two literals (mutation)",
      "he" in d_rules('listOf(p("t"), p("he"))') and "his" in d_rules('listOf(p("hi"), p("s"))'))
check("the single-screen check reports a second PartnerEndedScreen (mutation)",
      decls(kt_all + "\nfun PartnerEndedScreen(x: Int) {}\n", "kt") == 2
      and decls(sw_all + "\nstruct PartnerEndedScreen: View {}\n", "sw") == 2)
check("the id check reports a missing row (mutation)",
      not has_row(kt_prof.replace("date_timed_out", "x"), "kt")
      and not has_row(sw_prof.replace("Date - Timed out", "x"), "sw"))
check("the stamp check reports a different registry version (mutation)",
      not stamp_ok(kt_prof.replace('"1.4.40"', '"1.4.39"'), "kt")
      and not stamp_ok(sw_prof.replace('"1.4.40"', '"1.4.39"'), "sw"))
for spelling in ('val e = "date_ended"', 'val e = "date_cancelled"', 'val e = "date_ended_in_chat"', "val e = DATE_ENDED",
                 "func dateEnded() {}", "x.report(.dateCancelled)"):
    check("the event check reports %r in D code (mutation)" % spelling, fires_server_event(spelling))
check("the event check ignores a comment and a route (mutation)",
      not fires_server_event('// "date_ended" is the server\'s\nval r = AppRoute.DateTimedOut\n'))
check("the DTO check reports timed_out in a client list or a changed validator (mutation)",
      dto_accepts_system_values(dto_src, end_src.replace("EndReason.Uncomfortable,", "EndReason.Uncomfortable, 'timed_out',"))
      and dto_accepts_system_values(dto_src, end_src.replace("EndEntry.Report,", "EndEntry.Report, 'auto_switch',"))
      and dto_accepts_system_values(dto_src.replace("CLIENT_END_REASONS", "ALL_REASONS"), end_src))
check("the switch check reports a switch that is on by default (mutation)",
      not switch_only_true(to_src.replace("=== 'true'", "!== 'false'"))
      and not switch_only_true(to_src.replace("flag?.trim()", "(flag ?? 'true').trim()")))
check("the spec check reports a spec that dropped an off case (mutation)",
      not spec_pins_off(to_spec.replace("'1',", "")) and not spec_pins_off(to_spec.replace("'false',", "")))

print("timed-out conformance: %d checks" % count)
if failures:
    for name in failures:
        print("  x " + name)
    sys.exit(1)
print("all passed")
