"""
verify-call-off.py -- Date 11, Call it off together (SHOWUP-215) against its ticket, on both apps.

Reads the ticket's `## Copy -- final strings` section AT RUN TIME (design_handoff_showup/date/tickets/11-call-it-off-together.md)
and checks every backticked string of it, exactly, in the Kotlin and the Swift copy files (CallOffCopy plus the shared Date copy
files that hold frame E and the shared rows). A template (`{name}`, `{meet}`, `{time}`) is matched with the app's own
placeholder in its place; bold / italic marks are stripped.
Then the rules the acceptance criteria name that a reading can check:
  - no pronoun in any Date 11 string (the ticket's rule: no they / her / his ...)
  - End the date is gone from the chat on both platforms (no EndDateCard / EndDateSheet / DateEndedScreen, no endInChat call)
  - the two section 11 screen ids and names in both apps' ProfileScreen
  - neither app's Date 11 code fires date_ended_in_chat or cancel_guard_shown; the only client event it names is
    calloff_cancel_confirm_shown
And it proves each group can fail: each is run once more against a deliberately broken input and must report it.
"""
import io
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
MOBILE = os.path.dirname(HERE)
ROOT = os.path.dirname(os.path.dirname(MOBILE))
TICKET = os.path.join(ROOT, "design_handoff_showup", "date", "tickets", "11-call-it-off-together.md")
KT_ROOT = os.path.join(MOBILE, "android-preview-project", "app", "src", "main", "java", "com", "showup")
SW = os.path.join(MOBILE, "ios-app", "ShowUpWelcome")
KT_DIR = os.path.join(KT_ROOT, "date", "calloff")

PRONOUN = re.compile(r"\b(she|he|her|his|him|hers|they|them|their|theirs)\b", re.I)
IDS = (("date_called_off", "Date - Called off together"),
       ("date_calloff_expired", "Date - Call-off not answered"))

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


NON_COPY = re.compile(r"testTag|accessibilityIdentifier|screen_?id|\bid\s*[:=]|\bTAG\b|import ", re.I)


def copy_literals(source):
    out = []
    for line in strip_comments(source).split("\n"):
        if not NON_COPY.search(line):
            out += re.findall(r'"((?:[^"\\]|\\.)*)"', line)
    return out


def literal_stream(source):
    joined = "".join(copy_literals(source)).replace("\\$", "$")
    return re.sub(r"\\u\{([0-9A-Fa-f]+)\}", lambda m: chr(int(m.group(1), 16)), joined)


def words_stream(source):
    return "\n".join(copy_literals(source))


# `%s`, `%1$s` (Kotlin's positional form, `\\$` in source), `${x}`, `$x`, Swift's `\(x)`
PH = r"(?:%\d?\$?s|%d|\$\{[^}]*\}|\$\w+|\\\([^)]*\))"
MARKS = re.compile(r"\*\*|\*")
HOLE = re.compile(r"\{[^}]*\}")


def pattern(s):
    return PH.join(re.escape(part) for part in HOLE.split(s))


def missing_from(strings, source, label):
    return ["ticket copy on %s: %r" % (label, s) for s in strings
            if not re.search(pattern(MARKS.sub("", s)), source)]


def banned(text):
    return [m.group(0) for m in PRONOUN.finditer(text)]


def app_files(root, suffix):
    out = []
    for d, _, names in os.walk(root):
        if os.sep + "build" in d or os.sep + ".build" in d:
            continue
        out += [os.path.join(d, n) for n in names if n.endswith(suffix)]
    return sorted(out)


def ids_missing(src, kind):
    out = []
    for sid, name in IDS:
        if kind == "kt":
            if not re.search(r'"%s"\s*,\s*"%s"' % (re.escape(sid), re.escape(name)), src):
                out.append(sid)
        else:
            if '"%s"' % sid not in src:
                out.append(sid)
            if '"%s"' % name not in src:
                out.append(name)
    return out


RETIRED = re.compile(r"\bEndDateCard\b|\bEndDateSheet\b|\bDateEndedScreen\b|\bendInChat\b|\bendDateInChat\b|\bEndedInChatView\b|\bendDateSheetOpened\b")
FORBIDDEN_EVENT = re.compile(r'"(?:date_ended_in_chat|cancel_guard_shown|date_ended)"|\b(?:DATE_ENDED_IN_CHAT|CANCEL_GUARD_SHOWN)\b'
                             r"|\b(?:report|track|fire|emit|log)\w*\([^)]*(?:dateEndedInChat|cancelGuardShown|date_?ended)\b")


def retired_in(src):
    return sorted(set(RETIRED.findall(strip_comments(src))))


def forbidden_event_in(src):
    return bool(FORBIDDEN_EVENT.search(strip_comments(src)))


COPY_KT = [os.path.join(KT_DIR, "CallOffCopy.kt"), os.path.join(KT_ROOT, "date", "DateCopy.kt"),
           os.path.join(KT_ROOT, "change", "ChangeCopy.kt"), os.path.join(KT_ROOT, "date", "cancel", "CancelCopy.kt")]
COPY_SW = [os.path.join(SW, n) for n in ("CallOffCopy.swift", "DateCopy.swift", "ChangeCopy.swift", "CancelCopy.swift")]
kt_copy = "".join(literal_stream(read(p)) for p in COPY_KT)
sw_copy = "".join(literal_stream(read(p)) for p in COPY_SW)
check("both copy sets were read (%d / %d literal characters)" % (len(kt_copy), len(sw_copy)), len(kt_copy) > 1500 and len(sw_copy) > 1500)

ticket = read(TICKET)
section = ticket.split("## Copy", 1)[1].split("\n## ", 1)[0]
quoted = re.findall(r"`([^`]+)`", section)
strings = [q for q in dict.fromkeys(quoted) if not HOLE.fullmatch(q)]
# The ticket spells the tag in capitals; the apps draw `Call it off?` in the tag's own upper-case style (DateCopy.CALLOFF_TAG).
DECIDED = {"CALL IT OFF?": "Call it off?"}
strings = [DECIDED.get(s, s) for s in strings]
check("the ticket's copy section was read (%d strings)" % len(strings), len(strings) >= 30)
for want in ("Call it off together", "Keep the date", "Agree", "Cancel my date", "Find your next date", "Search is open again."):
    check("the ticket spells %r" % want, want in strings)

kt_missing = missing_from(strings, kt_copy, "Android")
sw_missing = missing_from(strings, sw_copy, "iOS")
check("every ticket string is in Android's copy, exactly (%d strings)" % len(strings), not kt_missing)
check("every ticket string is in iOS's copy, exactly (%d strings)" % len(strings), not sw_missing)
failures.extend(kt_missing + sw_missing)

# A short string ("Yes", "No", "Agree") is a substring of half the copy once the literals are joined, so it must be a WHOLE literal.
kt_raw = "\n".join(strip_comments(read(p)) for p in COPY_KT)
sw_raw = "\n".join(strip_comments(read(p)) for p in COPY_SW)


def short_missing(strings, raw, label):
    return ["ticket copy on %s: %r is not a literal of its own" % (label, s) for s in strings
            if len(s) <= 14 and not HOLE.search(s) and not re.search('"' + re.escape(MARKS.sub("", s)) + '"', raw)]


check("Android: every short ticket string is a whole literal", not short_missing(strings, kt_raw, "Android"))
check("iOS: every short ticket string is a whole literal", not short_missing(strings, sw_raw, "iOS"))
failures.extend(short_missing(strings, kt_raw, "Android") + short_missing(strings, sw_raw, "iOS"))
check("the whole-literal check reports Yes only found inside a longer literal (mutation)",
      any("'Yes'" in m for m in short_missing(strings, kt_raw.replace('"Yes"', '"Yes, please"'), "Android")))

kt_own = read(COPY_KT[0])
sw_own = read(COPY_SW[0])
check("the ticket's copy holds no pronoun", not banned(MARKS.sub("", section)))
for label, src in (("Android", kt_own), ("iOS", sw_own)):
    check("%s CallOffCopy holds no pronoun (literals apart and fused)" % label,
          not banned(words_stream(src)) and not banned(literal_stream(src)))

kt_files = app_files(KT_ROOT, ".kt")
sw_files = app_files(SW, ".swift")
kt_all = "\n".join(read(p) for p in kt_files)
sw_all = "\n".join(read(p) for p in sw_files)
check("the sources were found (%d / %d)" % (len(kt_files), len(sw_files)), len(kt_files) >= 100 and len(sw_files) >= 100)
check("Android: End the date is gone from the chat %s" % retired_in(kt_all), not retired_in(kt_all))
check("iOS: End the date is gone from the chat %s" % retired_in(sw_all), not retired_in(sw_all))

kt_prof = read(os.path.join(KT_ROOT, "profile", "ProfileAnalytics.kt"))
sw_prof = read(os.path.join(SW, "ProfileAnalytics.swift"))
check("Android: the two section 11 ids and names are in ProfileScreen", not ids_missing(kt_prof, "kt"))
check("iOS: the two section 11 ids and names are in ProfileScreen", not ids_missing(sw_prof, "sw"))

kt_d11 = "\n".join(read(p) for p in app_files(KT_DIR, ".kt"))
sw_d11 = "\n".join(read(p) for p in app_files(SW, ".swift") if re.search(r"CallOff|CalledOff|MatchAgain", os.path.basename(p)))
check("Android: Date 11 code was found (%d characters)" % len(kt_d11), len(kt_d11) > 5000)
check("iOS: Date 11 code was found (%d characters)" % len(sw_d11), len(sw_d11) > 3000)
check("Android: Date 11 fires none of date_ended_in_chat, cancel_guard_shown, date_ended", not forbidden_event_in(kt_d11))
check("iOS: Date 11 fires none of date_ended_in_chat, cancel_guard_shown, date_ended", not forbidden_event_in(sw_d11))
check("Android: Date 11 names calloff_cancel_confirm_shown", "calloff_cancel_confirm_shown" in kt_d11)
check("iOS: Date 11 names calloff_cancel_confirm_shown", re.search(r"calloff_cancel_confirm_shown|calloffCancelConfirmShown", sw_d11) is not None)

# it can fail
victim = "Search is open again."
check("the mutation check has a string to remove", victim in kt_copy and victim in sw_copy)
check("the copy check reports a string removed from the Android copy (mutation)",
      any("Search is open" in m for m in missing_from(strings, kt_copy.replace(victim, ""), "Android")))
check("the copy check reports a string removed from the iOS copy (mutation)",
      any("Search is open" in m for m in missing_from(strings, sw_copy.replace(victim, ""), "iOS")))
check("the copy check reports an apostrophe changed to typographic (mutation)",
      any("won't" in m for m in missing_from(strings, kt_copy.replace("won't", "won\u2019t"), "Android")))
check("the copy check reports a changed curly quote in G (mutation)",
      any("makes it" in m or "can't make it today" in m for m in missing_from(strings, kt_copy.replace("\u201c", '"'), "Android")))
check("the pronoun check reports 'she' and 'they' but not 'the' (mutation)",
      "she" in banned('const val X = "so she said"') and "they" in banned('let x = "they left"') and not banned("the other one"))
check("the retired-code check reports EndDateCard and endInChat (mutation)",
      retired_in(kt_all + "\nfun EndDateCard() {}\n") == ["EndDateCard"] and "endInChat" in retired_in(sw_all + "\nfunc endInChat() {}\n")
      and not retired_in("// EndDateCard is gone\n"))
check("the id check reports a missing id (mutation)",
      ids_missing(kt_prof.replace("date_calloff_expired", "x"), "kt") == ["date_calloff_expired"]
      and ids_missing(sw_prof.replace("Date - Called off together", "x"), "sw") == ["Date - Called off together"])
check("the event check reports one fired and ignores a comment (mutation)",
      forbidden_event_in('val e = "cancel_guard_shown"') and forbidden_event_in('let e = "date_ended_in_chat"')
      and not forbidden_event_in('// "date_ended" is the server\'s\n'))

print("call-off conformance: %d checks" % count)
if failures:
    for name in failures:
        print("  x " + name)
    sys.exit(1)
print("all passed")
