"""
verify-end.py -- Date 06, end the date and report a problem (SHOWUP-213, the 9 Dec 2026 rebuild) against its ticket, on both apps.

Reads the ticket's `## Copy -- final strings` section AT RUN TIME (design_handoff_showup/date/tickets/06-end-report.md)
and checks every backticked string of it, exactly (no apostrophe, dash or quote is normalised: the ticket spells some
straight and some typographic, and the apps keep each as written), in the Kotlin and the Swift copy files. A template
(`{name}`, `{time}`) is matched with the app's own placeholder in its place (`%s` / `$name` on Android, `\\(name)` on
iOS); the bold / italic marks (`**...**`, `*...*`) are stripped, and a marked string is checked as its runs, because the
apps draw each run in its own style. Nothing is exempt silently: EXEMPT lists every string left out, with its reason.

Then the rules the ticket names that a reading can check:
  - one copy each of NoShowGuide, NoShowConfirm, UncomfortableStep, EndErrorBox and WrapConfirm, per platform
  - the flow-10 switch exists and is off (R1), and the retired entry `checkin_bar_link` is in no app code
  - none of the five retired events is emitted anywhere in either app
  - date_ended and problem_stay_flagged (the server's) are never fired by either app

And it proves each group can fail: the copy, the single-copy, the retired-event and the server-event checks are each
run once more against a deliberately broken input and must report it.
"""
import io
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
MOBILE = os.path.dirname(HERE)
ROOT = os.path.dirname(os.path.dirname(MOBILE))
TICKET = os.path.join(ROOT, "design_handoff_showup", "date", "tickets", "06-end-report.md")
KT_ROOT = os.path.join(MOBILE, "android-preview-project", "app", "src", "main", "java", "com", "showup")
SW = os.path.join(MOBILE, "ios-app", "ShowUpWelcome")

RETIRED = ("wrapup_prompted", "wrapup_confirmed", "grace_period_started", "grace_period_expired",
           "no_penalty_exit_granted")
SERVER_ONLY = ("date_ended", "problem_stay_flagged")
SHARED = ("NoShowGuide", "NoShowConfirm", "UncomfortableStep", "EndErrorBox", "WrapConfirm")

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


def literal_stream(source):
    """Every string literal of the source, comments removed, in file order and joined with nothing between: the apps
    draw a sentence in pieces (a bold run is its own constant), and the pieces read in order are the ticket's string."""
    return "".join(re.findall(r'"((?:[^"\\]|\\.)*)"', strip_comments(source)))


def app_files(root, suffix):
    out = []
    for d, _, names in os.walk(root):
        if os.sep + "build" in d or os.sep + ".build" in d:
            continue
        out += [os.path.join(d, n) for n in names if n.endswith(suffix)]
    return sorted(out)


# One placeholder as either app writes it: Kotlin `%s` / `%d` / `$name` / `${...}`, Swift `\(name)`, or the ticket's own
# `{name}`, which I'm here's copy keeps as written on both apps (A is drawn from `ImHereCopy` since SHOWUP-211).
PH = r"(?:%s|%d|\$\{[^}]*\}|\$\w+|\\\([^)]*\)|\{[a-z]+\})"
MARKS = re.compile(r"\*\*|\*")
HOLE = re.compile(r"\{[^}]*\}")


def pattern(s):
    """The regex a ticket string must match in an app's source: its literal text, a placeholder where `{x}` stands."""
    return PH.join(re.escape(part) for part in HOLE.split(s))


def missing_from(strings, source, label):
    # The ticket's marks (`**bold**`, `*italic*`) are the apps' styles, not text: stripped before the comparison.
    return ["ticket copy on %s: %r" % (label, s) for s in strings
            if not re.search(pattern(MARKS.sub("", s)), source)]


def count_decls(src, kind):
    """Declarations of each shared step in `src`: Kotlin `fun Name(`, Swift `struct Name`."""
    found = {}
    for name in SHARED:
        pat = r"\bfun %s\(" % name if kind == "kt" else r"\bstruct %s\b" % name
        found[name] = len(re.findall(pat, strip_comments(src)))
    return found


def emitted(src, names):
    """Event names present in code (comments removed), as snake_case, camelCase or UPPER_SNAKE."""
    code = strip_comments(src)
    hits = []
    for n in names:
        words = n.split("_")
        loose = r"_?".join(re.escape(w) for w in words)
        if re.search(loose, code, re.I):
            hits.append(n)
    return hits


def fired(src, names):
    """The server's events as a literal event name, or as a builder function DEFINED under that name, in code (a route
    case such as `.dateEnded(...)` is not an event)."""
    code = strip_comments(src)
    hits = []
    for n in names:
        camel = n.split("_")[0] + "".join(w.capitalize() for w in n.split("_")[1:])
        if re.search(r'"%s"' % n, code) or re.search(r"\b(?:fun|func) %s\b" % camel, code):
            hits.append(n)
    return hits


# ── the sources ─────────────────────────────────────────────────────────────────────────────────
kt_all_files = app_files(KT_ROOT, ".kt")
sw_all_files = app_files(SW, ".swift")
check("the Android sources were found (%d)" % len(kt_all_files), len(kt_all_files) >= 100)
check("the iOS sources were found (%d)" % len(sw_all_files), len(sw_all_files) >= 100)
kt_all = "\n".join(read(p) for p in kt_all_files)
sw_all = "\n".join(read(p) for p in sw_all_files)

# A's `End date` button and the bar's two lines are I'm here's since SHOWUP-211: `DateStatusBar` draws them from
# `ImHereCopy`, so that file is where those ticket strings live. `From {meet}` is Date 06's (`DateEndCopy`).
COPY_KT = [os.path.join(KT_ROOT, "date", "end", "DateEndCopy.kt"), os.path.join(KT_ROOT, "imhere", "ImHereCopy.kt")]
COPY_SW = [os.path.join(SW, "DateEndCopy.swift"), os.path.join(SW, "ImHereCopy.swift")]
kt_copy = literal_stream("\n".join(read(p) for p in COPY_KT))
sw_copy = literal_stream("\n".join(read(p) for p in COPY_SW))

# ── the ticket's copy, run by run ───────────────────────────────────────────────────────────────
ticket = read(TICKET)
section = ticket.split("## Copy", 1)[1].split("\n## ", 1)[0]
quoted = re.findall(r"`([^`]+)`", section)
# A placeholder on its own is a definition (`{name}` is the match's first name), not copy.
strings = [q for q in dict.fromkeys(quoted) if not HOLE.fullmatch(q)]

# Nothing is exempt silently: a string the ticket backticks that is not a string of the app, with why.
EXEMPT = {
    # K is Date 03's `ImHereFirstSheet`: its strings live in `ImHereCopy` (typographic apostrophes, as Date 03's own ticket
    # spells them) and `verify-im-here.py` checks them against that ticket. This ticket quotes them with straight ones.
    "Tap I'm here first.": "K is Date 03's sheet; copy in ImHereCopy, checked by verify-im-here.py",
    "So we know you made it to the meeting point.": "K is Date 03's sheet; copy in ImHereCopy, checked by verify-im-here.py",
    "I'm here opens at {meet \u2212 10}.": "K is Date 03's sheet; copy in ImHereCopy, checked by verify-im-here.py",
    "I'm here": "K's button; ImHereCopy.IM_HERE, checked by verify-im-here.py",
    "Not now": "K's button; ImHereCopy.NOT_NOW, checked by verify-im-here.py",
    # The ticket's "Until flow 10 ships" paragraph abbreviates this string with an ellipsis; the full string is the one in L's
    # own section, which is checked above it.
    "Review your date next \u2026": "an abbreviation of L's full line, which is checked in full",
}
EXEMPT_REASONS = set(EXEMPT.values())
strings = [s for s in strings if s not in EXEMPT]

# Strings decided after the ticket would go here (ticket string -> what the apps say, the old wording that must be gone, who
# decided). None since the 19 Dec 2026 rebuild: the retired check-in sentence left the ticket with the rest of the old copy.
DECIDED = {}
for old, (new, gone, why) in DECIDED.items():
    check("the ticket still spells %r (else drop the decision)" % old, old in strings)
    check("both apps say %r (%s)" % (new, why),
          not missing_from([new], kt_copy, "Android") and not missing_from([new], sw_copy, "iOS"))
    check("neither app still says %r" % gone, gone not in kt_copy and gone not in sw_copy)
strings = [s for s in strings if s not in DECIDED]
for gone in ("Tap End Date", "Tap End date - when", "End Date →", "End date →", "in the chat menu"):
    check("neither app still says %r (sentence case, Philipp 17 Nov / Esma 29 Nov 2026)" % gone,
          gone not in kt_copy and gone not in sw_copy)
# The 9 Dec 2026 rebuild retired this copy (ticket "Retire"): none of it may survive in either app's copy files.
for gone in ("How did it go with", "We met — date is finished", "Only once you’ve actually met in person.",
             "They're not here yet", "Please check you are at the right location.", "Please give it at least ",
             "lowers your Show-up Rate", "won’t lower your Show-up Rate", "stays where it is", "Searching for a new date will resume.",
             "No penalty to you", "This is only for dates that happened", "Check in first"):
    check("neither app still says %r (retired by the 9 Dec 2026 rebuild)" % gone,
          gone not in kt_copy and gone not in sw_copy)
check("the ticket's copy section was read (%d strings)" % len(strings), len(strings) >= 35)
for want in ("Couldn't end the date. Check your connection and try again.", "Head out now", "Stay for now", "From {meet}",
             "Did you meet {name}?", "Thanks for waiting", "End date"):
    check("the ticket spells %r" % want, want in strings)

kt_missing = missing_from(strings, kt_copy, "Android")
sw_missing = missing_from(strings, sw_copy, "iOS")
check("every ticket string is in Android's copy files, exactly (%d strings)" % len(strings), not kt_missing)
check("every ticket string is in iOS's copy files, exactly (%d strings)" % len(strings), not sw_missing)
failures.extend(kt_missing + sw_missing)

# ── one copy each of the shared steps ───────────────────────────────────────────────────────────
kt_decls = count_decls(kt_all, "kt")
sw_decls = count_decls(sw_all, "sw")
for name in SHARED:
    check("Android: exactly one %s (found %d)" % (name, kt_decls[name]), kt_decls[name] == 1)
    check("iOS: exactly one %s (found %d)" % (name, sw_decls[name]), sw_decls[name] == 1)

# ── retired and server-only events ──────────────────────────────────────────────────────────────
check("Android: no retired event is emitted (%s)" % ", ".join(RETIRED), not emitted(kt_all, RETIRED))
check("iOS: no retired event is emitted (%s)" % ", ".join(RETIRED), not emitted(sw_all, RETIRED))
check("Android: date_ended and problem_stay_flagged are never fired", not fired(kt_all, SERVER_ONLY))
check("iOS: date_ended and problem_stay_flagged are never fired", not fired(sw_all, SERVER_ONLY))

# ── R1 (the flow-10 switch) and R9 (checkin_bar_link) ───────────────────────────────────────────
check("Android: REVIEWS_SHIPPED exists and is false",
      re.search(r"const val REVIEWS_SHIPPED = false", strip_comments(kt_all)) is not None)
check("iOS: reviewsShipped exists and is false",
      re.search(r"static let reviewsShipped\s*(?::\s*Bool\s*)?=\s*false", strip_comments(sw_all)) is not None)
check("Android: checkin_bar_link and CheckinBarLink are in no code", not re.search(r"checkin_bar_link|CheckinBarLink", strip_comments(kt_all)))
check("iOS: checkin_bar_link and checkinBarLink are in no code", not re.search(r"checkin_bar_link|checkinBarLink|CheckinBarLink", strip_comments(sw_all)))

# ── it can fail: one negative self-test per group ───────────────────────────────────────────────
victim = "Search is open again — no review needed."
check("the mutation check has a string to remove", victim in kt_copy and victim in sw_copy)
check("the copy check reports a string removed from the Android copy (mutation)",
      any("no review needed" in m for m in missing_from(strings, kt_copy.replace(victim, ""), "Android")))
check("the copy check reports a string removed from the iOS copy (mutation)",
      any("no review needed" in m for m in missing_from(strings, sw_copy.replace(victim, ""), "iOS")))
check("the copy check reports an apostrophe changed from typographic to straight (mutation)",
      any("I’m here stays" in m for m in missing_from(strings, kt_copy.replace("Your I’m here stays", "Your I'm here stays"), "Android")))
check("the copy check reports a placeholder that is missing (mutation)",
      any("Message" in m for m in missing_from(strings, kt_copy.replace("Message %s", "Message"), "Android")))
check("the single-copy check reports a second EndErrorBox (mutation)",
      count_decls(kt_all + "\nfun EndErrorBox(x: Int) {}\n", "kt")["EndErrorBox"] == 2
      and count_decls(sw_all + "\nstruct EndErrorBox: View {}\n", "sw")["EndErrorBox"] == 2)
check("the single-copy check reports a second WrapConfirm (mutation)",
      count_decls(kt_all + "\nfun WrapConfirm(x: Int) {}\n", "kt")["WrapConfirm"] == 2
      and count_decls(sw_all + "\nstruct WrapConfirm: View {}\n", "sw")["WrapConfirm"] == 2)
check("the exemption list names a reason for every string it leaves out", all(EXEMPT_REASONS) and len(EXEMPT_REASONS) >= 2)
check("the retired-event check reports a wrapup_prompted in code (mutation)",
      emitted(kt_all + '\nval e = "wrapup_prompted"\n', RETIRED) == ["wrapup_prompted"]
      and emitted(sw_all + "\nlet e = WrapupPrompted()\n", RETIRED) == ["wrapup_prompted"])
check("the server-event check reports a date_ended fired (mutation)",
      fired(kt_all + '\nval e = "date_ended"\n', SERVER_ONLY) == ["date_ended"]
      and fired(sw_all + "\nfunc problemStayFlagged(id: String) {}\n", SERVER_ONLY) == ["problem_stay_flagged"])
check("the server-event check ignores a comment naming the event (mutation)",
      not fired('// `date_ended` is the server\'s\n', SERVER_ONLY))

# ── Report a problem hides `My date isn't showing up` after meet + 30 (Philipp, 21 Dec 2026) ─────────────────────────
# The rule: no I'm here of your own AND the I'm here window closed -> only `I don't feel comfortable`, on both apps.
KT_REPORT_RULE = "(!checkedIn && window == ImHereWindow.Closed)"
SW_REPORT_RULE = "(!checkedIn && window == .closed)"
kt_rules = strip_comments(read(os.path.join(KT_ROOT, "date", "end", "DateEndRules.kt")))
sw_rules = strip_comments(read(os.path.join(SW, "DateEndRules.swift")))
check("Android: Report hides the no-show row once the window is closed with no I'm here of yours", KT_REPORT_RULE in kt_rules)
check("iOS: Report hides the no-show row once the window is closed with no I'm here of yours", SW_REPORT_RULE in sw_rules)
check("the report-rule check fails when the gate is removed (mutation)",
      KT_REPORT_RULE not in kt_rules.replace(KT_REPORT_RULE, "false") and SW_REPORT_RULE not in sw_rules.replace(SW_REPORT_RULE, "false"))

print("end conformance: %d checks" % count)
if failures:
    for name in failures:
        print("  x " + name)
    sys.exit(1)
print("all passed")
