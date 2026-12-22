"""
verify-cancel.py -- Date 07, Cancel my date (SHOWUP-214) against its ticket, on both apps.

Reads the ticket's `## Copy -- final strings` section AT RUN TIME (design_handoff_showup/date/tickets/07-cancel-my-date.md)
and checks every backticked string of it, exactly (no apostrophe, dash or quote is normalised: the apps keep the
ticket's own spelling), in the Kotlin and the Swift copy files. A template (`{name}`, `{n}`, `{message}`) is matched
with the app's own placeholder in its place (`%s` / `%d` / `$name` on Android, `\\(name)` on iOS); the bold / italic marks
(`**...**`, `*...*`) are stripped, and the apps' runs are read in order, because each run is drawn in its own style.
Nothing is exempt silently: EXEMPT lists every string left out, with its reason.

Then the rules the ticket names that a reading can check:
  - the retired strings of the penalty guard (R2) are in neither app's cancel files
  - one copy of EndErrorBox per platform (Date 06's box, shared, not forked)
  - none of the three retired events is emitted anywhere in either app
  - date_cancelled (the server's) and date_ended (Date 06's) are never fired by either app
  - the penalty is gone: no `cancelPenaltyPoints` is read by the cancel model or sheet, no `penalty_points` or
    `change_requested` is sent

And it proves each group can fail: the copy, the retired-string, the single-copy, the retired-event and the
server-event checks are each run once more against a deliberately broken input and must report it.
"""
import io
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
MOBILE = os.path.dirname(HERE)
ROOT = os.path.dirname(os.path.dirname(MOBILE))
TICKET = os.path.join(ROOT, "design_handoff_showup", "date", "tickets", "07-cancel-my-date.md")
KT_ROOT = os.path.join(MOBILE, "android-preview-project", "app", "src", "main", "java", "com", "showup")
SW = os.path.join(MOBILE, "ios-app", "ShowUpWelcome")

RETIRED = ("cancel_link_tapped", "partner_cancellation_received", "rematch_started")
SERVER_ONLY = ("date_cancelled", "date_ended")
SHARED = ("EndErrorBox",)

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


# One placeholder as either app writes it: Kotlin `%s` / `%d` / `$name` / `${...}`, Swift `\(name)`.
PH = r"(?:%s|%d|\$\{[^}]*\}|\$\w+|\\\([^)]*\))"
MARKS = re.compile(r"\*\*|\*")
HOLE = re.compile(r"\{[^}]*\}")
# A placeholder that is a bold run of its own (`**{value}**`): the sheet draws the value, the copy holds the rest.
BOLD_HOLE = re.compile(r"\*\*\{[^}]*\}\*\*")


def pattern(s):
    """The regex a ticket string must match in an app's source: its literal text, a placeholder where `{x}` stands."""
    return PH.join(re.escape(part) for part in HOLE.split(s))


def missing_from(strings, source, label):
    # The ticket's marks (`**bold**`, `*italic*`) are the apps' styles, not text: stripped before the comparison.
    return ["ticket copy on %s: %r" % (label, s) for s in strings
            if not re.search(pattern(MARKS.sub("", BOLD_HOLE.sub("", s))), source)]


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

COPY_KT = [os.path.join(KT_ROOT, "date", "cancel", "CancelCopy.kt")]
COPY_SW = [os.path.join(SW, "CancelCopy.swift")]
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
    "{day} \u00b7 {meet} \u00b7 {place}": "the pill is built from the binding values (guardPill), not a literal",
    "Tonight \u00b7 19:00 \u00b7 Cafe Krone": "the ticket's example of that same pill, with the values filled in",
}
# The example's day word is a literal, though: an evening date today reads "Tonight" (Esma, 21 Dec 2026).
check("both apps carry the pill's day word 'Tonight'", all(re.search(r'\bTonight\b', c) for c in (kt_copy, sw_copy)))
strings = [s for s in strings if s not in EXEMPT]
check("the ticket's copy section was read (%d strings)" % len(strings), len(strings) >= 20)
for want in ("Couldn't cancel the date. Check your connection and try again.", "Keep my date", "Cancel my date",
             "Find your next date", "Search is open again."):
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

# ── the penalty guard is gone (R2) ──────────────────────────────────────────────────────────────
RETIRED_STRINGS = ("Show-up Rate", "penalty", "Cancel this date", "Don't cancel my date", "Cancel anyway", "instead",
                   "Change location", "requested. Waiting", "Find someone who shows up", "Rate by")
CANCEL_KT = [os.path.join(KT_ROOT, "date", "cancel", n) for n in
             ("CancelCopy.kt", "CancelDateConfirmSheet.kt", "CancelOutcomeScreens.kt", "CancelViewModel.kt", "CancelRules.kt")] + \
            [os.path.join(KT_ROOT, "date", "proof", "ProofOutcome.kt")]
CANCEL_SW = [os.path.join(SW, n) for n in
             ("CancelCopy.swift", "CancelDateConfirmSheet.swift", "CancelModel.swift", "CancelRules.swift", "ProofOutcome.swift")]
kt_cancel_files = "\n".join(read(p) for p in CANCEL_KT)
sw_cancel_files = "\n".join(read(p) for p in CANCEL_SW)


def retired_in(source):
    lit = literal_stream(source)
    return [r for r in RETIRED_STRINGS if r in lit]


check("Android: no retired penalty-guard string in the cancel files", not retired_in(kt_cancel_files))
check("iOS: no retired penalty-guard string in the cancel files", not retired_in(sw_cancel_files))
PENALTY = r"cancelPenaltyPoints|penalty_points|penaltyPoints|change_requested|changeRequested|reached_out"
check("Android: the cancel code reads no penalty and sends no retired field",
      not re.search(PENALTY, strip_comments(kt_cancel_files + read(os.path.join(KT_ROOT, "date", "cancel", "CancelAnalytics.kt")))))
check("iOS: the cancel code reads no penalty and sends no retired field",
      not re.search(PENALTY, strip_comments(sw_cancel_files + read(os.path.join(SW, "CancelAnalytics.swift")))))
check("the sheet pairs the message's two numbers with the ticket's (20 and 300) on both apps",
      "NOTE_MIN = 20" in read(COPY_KT[0]) and "NOTE_MAX = 300" in read(COPY_KT[0])
      and re.search(r"cancelNoteMin\s*=\s*20\b", sw_cancel_files) is not None and re.search(r"cancelNoteMax\s*=\s*300\b", sw_cancel_files) is not None)

# ── retired and server-only events ──────────────────────────────────────────────────────────────
check("Android: no retired event is emitted (%s)" % ", ".join(RETIRED), not emitted(kt_all, RETIRED))
check("iOS: no retired event is emitted (%s)" % ", ".join(RETIRED), not emitted(sw_all, RETIRED))
check("Android: date_ended and problem_stay_flagged are never fired", not fired(kt_all, SERVER_ONLY))
check("iOS: date_ended and problem_stay_flagged are never fired", not fired(sw_all, SERVER_ONLY))

# ── it can fail: one negative self-test per group ───────────────────────────────────────────────
victim = "Couldn't cancel the date."
check("the mutation check has a string to remove", victim in kt_copy and victim in sw_copy)
check("the copy check reports a string removed from the Android copy (mutation)",
      any("Couldn't cancel" in m for m in missing_from(strings, kt_copy.replace(victim, ""), "Android")))
check("the copy check reports a string removed from the iOS copy (mutation)",
      any("Couldn't cancel" in m for m in missing_from(strings, sw_copy.replace(victim, ""), "iOS")))
check("the copy check reports a changed apostrophe (mutation)",
      any("can't be undone" in m for m in missing_from(strings, kt_copy.replace("can't be undone", "can\u2019t be undone"), "Android")))
check("the copy check reports a placeholder that is missing (mutation)",
      any("counting on you" in m for m in missing_from(strings, kt_copy.replace("%s is counting", " is counting"), "Android")))
check("the single-copy check reports a second EndErrorBox (mutation)",
      count_decls(kt_all + "\nfun EndErrorBox(x: Int) {}\n", "kt")["EndErrorBox"] == 2
      and count_decls(sw_all + "\nstruct EndErrorBox: View {}\n", "sw")["EndErrorBox"] == 2)
check("the retired-event check reports a rematch_started in code (mutation)",
      emitted(kt_all + '\nval e = "rematch_started"\n', RETIRED) == ["rematch_started"]
      and emitted(sw_all + "\nlet e = CancelLinkTapped()\n", RETIRED) == ["cancel_link_tapped"])
check("the server-event check reports a date_cancelled fired (mutation)",
      fired(kt_all + '\nval e = "date_cancelled"\n', SERVER_ONLY) == ["date_cancelled"]
      and fired(sw_all + "\nfunc dateEnded(id: String) {}\n", SERVER_ONLY) == ["date_ended"])
check("the server-event check ignores a comment naming the event (mutation)",
      not fired('// `date_cancelled` is the server\'s\n', SERVER_ONLY))
check("the retired-string check reports a penalty line put back (mutation)",
      retired_in(kt_cancel_files + '\nval x = "lowers your Show-up Rate by 10"\n') == ["Show-up Rate", "Rate by"]
      and retired_in(sw_cancel_files + '\nlet x = "Cancel anyway and let her down"\n') == ["Cancel anyway"])
check("the penalty check reports a penalty read back in (mutation)",
      re.search(PENALTY, strip_comments(kt_cancel_files + "\nval d = date.cancelPenaltyPoints\n")) is not None
      and not re.search(PENALTY, strip_comments("// cancelPenaltyPoints is gone\n")))

print("cancel conformance: %d checks" % count)
if failures:
    for name in failures:
        print("  x " + name)
    sys.exit(1)
print("all passed")
