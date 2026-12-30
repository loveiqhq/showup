"""
verify-date.py -- the Date screen (SHOWUP-193) against its ticket, on both apps.

Reads the ticket's `## Copy -- final strings` section AT RUN TIME (design_handoff_showup/date/tickets/
01-date-screen.md) and checks every quoted string in the Kotlin and the Swift, so an edit to the ticket
fails both platforms until they follow. A string with placeholders (`{name}`, `{time}` ...) is checked
as its literal runs, because each app fills them its own way (`%s` in Kotlin, interpolation in Swift).
Apostrophes compare as one character.

Then the rules a reading can check:
  - Order Ride is not drawn: no `Order Ride` and no `ride` action on either app
  - the tabs a date locks are Search, Likes and Instant on both; Settings stays open
  - `screen_id: date_screen` and its section 11 name on both; `date_screen_viewed` and
    `date_quick_action_tapped` built on both, with the section 38 actions
  - the strings each app holds for the screen are the same set

And it proves it can fail: the copy check is run once more against an Android source with one ticket
string removed, and that run must report it.
"""
import glob
import io
import os
import re
import sys

from dec30 import latest

HERE = os.path.dirname(os.path.abspath(__file__))
MOBILE = os.path.dirname(HERE)
ROOT = os.path.dirname(os.path.dirname(MOBILE))
TICKET = os.path.join(ROOT, "design_handoff_showup", "date", "tickets", "01-date-screen.md")
UPDATE_TICKET = os.path.join(ROOT, "design_handoff_showup", "date", "tickets", "01-date-screen-update.md")
SRC = os.path.join(ROOT, "src")
KT = os.path.join(MOBILE, "android-preview-project", "app", "src", "main", "java", "com", "showup")
SW = os.path.join(MOBILE, "ios-app", "ShowUpWelcome")

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8")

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


def norm(text):
    """One apostrophe, and Swift's / Kotlin's escapes resolved, so a quote matches however it is spelled."""
    for esc, ch in (("\\u{2019}", "’"), ("\\u{2014}", "—"), ("\\u2019", "’"), ("\\u2014", "—")):
        text = text.replace(esc, ch)
    return text.replace("’", "'")


def joined_literals(source):
    """The source with literals split over lines joined: `"a " +\\n "b"` reads as `"a b"`."""
    return re.sub(r'"\s*\+\s*"', "", re.sub(r'"\s*\+\s*\n\s*"', "", source))


# The chat's vocabulary is the Date screen's too: the unread card's badge and the locked card's tiles
# take their labels from it (SHOWUP-194 builds it once, for Dates 01, 02, 03 and 05).
kt_files = sorted(glob.glob(os.path.join(KT, "date", "*.kt")) + [os.path.join(KT, "chat", "ChatReasons.kt")])
sw_files = sorted(
    glob.glob(os.path.join(SW, "Date*.swift"))
    + [p for p in (os.path.join(SW, n) for n in ("CoordinateModule.swift", "CopyAddress.swift")) if os.path.exists(p)]
    + [os.path.join(SW, "ChatReasons.swift")]
)
check("the Android date package was found", len(kt_files) >= 8)
check("the iOS date files were found", len(sw_files) >= 8)
kt = norm(joined_literals("\n".join(read(p) for p in kt_files)))
sw = norm(joined_literals("\n".join(read(p) for p in sw_files)))


def without_comments(src):
    """The code alone: `/* ... */` blocks and `//` line comments taken out, so a quoted word in a
    comment is never counted as a string the screen draws."""
    src = re.sub(r"/\*.*?\*/", "", src, flags=re.S)
    return "\n".join(re.sub(r"^\s*//.*$", "", l) for l in src.splitlines())


# ── the copy, quoted from the tickets ──────────────────────────────────────────────────────────
ticket = latest(read(TICKET))
update = read(UPDATE_TICKET)
section = ticket.split("## Copy", 1)[1].split("\n## ", 1)[0]
update_section = update.split("## Copy", 1)[1].split("\n## ", 1)[0]
update_retire = update.split("## Retire", 1)[1].split("\n## ", 1)[0]
quoted = re.findall(r"`([^`]+)`", section)
update_quoted = re.findall(r"`([^`]+)`", update_section)
# Not copy: the component the intent card names, and the hidden action (checked absent below). The locked
# card's change line is copy like the rest: built on both apps (5 Nov 2026), shown once Date 05 ships.
NOT_COPY = {"ShowUpCount", "Order Ride"}
# iOS 16 and earlier only (9 Nov answer 7): the app's deployment target is iOS 17.0, where the system
# add-event sheet asks for nothing, so neither app ever shows the permission string.
NOT_COPY |= {"NSCalendarsUsageDescription", "Show Up only adds your date to your calendar. It never reads your events."}

# What the update supersedes in the 17 Nov ticket: required ABSENT from the Date screen, not present. Each must still be
# in the old ticket (else this list is stale), and the update must name it or its replacement (Retire / "was").
RETIRED_OLD = [
    "Meeting place:",
    "Request to change the location or meet time.",
    "Change location",
    "Cancel this date",
    "A public place — a café, bar or restaurant.",
    "Check in when you arrive",
    "Tap Check-in at the spot — we let {name} know you're there.",
    "Tap End date when you’re done — then a short review.",
]
# `(was `Meeting place:`)` names a superseded string beside its replacement; it is not copy to draw.
update_quoted = [q for q in update_quoted if q not in RETIRED_OLD]
# The absent check looks for these literal runs in the Date screen's own code.
RETIRED_RUNS = ["Meeting place:", "Change location", "Request to change the location or meet time.", "Cancel this date",
                "A public place — a café, bar or restaurant.", "Check in when you arrive", "Tap Check-in at the spot",
                "then a short review", "dates attended"]
UPDATE_NAMES = ["Meeting place:", "Request to change the location or meet time.", "Cancel this date",
                "Check in when you arrive", "dates attended"]
for r in RETIRED_OLD:
    check("the old ticket still quotes the retired string %r" % r, r in quoted)
for r in UPDATE_NAMES:
    check("the Date 01 update names the retired %r" % r, norm(r) in norm(update))
check("the update's Retire section was read", "Change location" in update_retire and "Check-in bar" in update_retire)


def runs(s):
    """The literal runs of a ticket string around its `{placeholders}`, the ones worth matching."""
    parts = re.split(r"\{[^}]*\}", norm(s))
    parts = [re.sub(r"^…\s*", "", p) for p in parts]
    return [p for p in parts if len(p.strip(" ·,.")) >= 2]


strings = [q for q in dict.fromkeys([x for x in quoted if x not in RETIRED_OLD] + update_quoted)
           if q not in NOT_COPY and runs(q)]
check("the tickets' copy sections were read (%d strings)" % len(strings), len(strings) >= 30)
check("the update's copy section was read (%d strings)" % len(update_quoted), len(update_quoted) >= 15)
for want in ("Your meeting point:", "Change meet time", "Cancel my date", "Halfway between you.",
             "Tap I'm here at the meeting point"):
    check("the update's copy spells %r" % want, any(want in q for q in update_quoted))


def missing_from(source, label):
    out = []
    for s in strings:
        for r in runs(s):
            if r not in source:
                out.append("ticket copy on %s: %r (run %r)" % (label, s, r))
    return out


for name in missing_from(kt, "Android") + missing_from(sw, "iOS"):
    check(name, False)
count += len(strings) * 2

# ── it can fail: one ticket string taken out of the Android source must be reported ────────────
victim = "Sort last-minute details before you meet"
check("the mutation check has a string to remove", victim in kt)
mutated = kt.replace(victim, "")
check("the copy check reports a string removed from the source (mutation)",
      any(victim in m for m in missing_from(mutated, "Android")))
victim2 = "Your meeting point:"
check("the copy check reports an update string removed from the source (mutation)",
      any(victim2 in m for m in missing_from(kt.replace(victim2, ""), "Android")))

# ── the retired strings are gone from the Date screen's own files ──────────────────────────────
# The Date screen is `date/*.kt` and the `Date*.swift` screen / cards / copy files. Not the 198 cancel sheet
# (`date/cancel`, CancelCopy: Date 07 rewrites it), the 06 End files, Search's ShowUpCount, or the chat and change
# sheets (Dates 02 and 05 own their `Change location`). Comments are not drawn, so they are left out.
SW_NOT_SCREEN = re.compile(r"^Date(End|OfBirth)")
kt_screen_files = sorted(glob.glob(os.path.join(KT, "date", "*.kt")))
sw_screen_files = sorted(f for f in glob.glob(os.path.join(SW, "Date*.swift"))
                         if not SW_NOT_SCREEN.match(os.path.basename(f)))


def code_of(files):
    return norm(joined_literals("\n".join(without_comments(read(p)) for p in files)))


def retired_in(source, label):
    return ["retired on %s's Date screen: %r" % (label, r) for r in RETIRED_RUNS if norm(r) in source]


kt_screen = code_of(kt_screen_files)
sw_screen = code_of(sw_screen_files)
check("the Date screen's own files were found", len(kt_screen_files) >= 10 and len(sw_screen_files) >= 8)
for gap in retired_in(kt_screen, "Android") + retired_in(sw_screen, "iOS"):
    check(gap, False)
count += len(RETIRED_RUNS) * 2
for r in RETIRED_RUNS:
    check("the retired-string check reports %r put back (mutation)" % r,
          any(r in m for m in retired_in(kt_screen + ' "' + r + '"', "Android")))

# ── Order Ride is not drawn ────────────────────────────────────────────────────────────────────
check("no Order Ride on Android", '"Order Ride"' not in kt)
check("no Order Ride on iOS", '"Order Ride"' not in sw)
check("no ride quick action on Android", '"ride"' not in kt)
check("no ride quick action on iOS", '"ride"' not in sw)

# ── the lock: Search, Likes, Instant; Settings open ────────────────────────────────────────────
check("Android locks Search, Likes and Instant",
      "DATE_LOCKED_TABS = setOf(Tab.Search, Tab.Likes, Tab.Instant)" in kt)
check("iOS locks Search, Likes and Instant", re.search(r"dateLockedTabs[^=]*=\s*\[\.search, \.likes, \.instant\]", sw) is not None)

# ── tracking ───────────────────────────────────────────────────────────────────────────────────
kt_analytics = read(os.path.join(KT, "profile", "ProfileAnalytics.kt"))
sw_analytics = read(os.path.join(SW, "ProfileAnalytics.swift"))
check("section 11 date_screen on Android", 'DateScreen("date_screen", "Date - Date screen")' in kt_analytics)
check("section 11 date_screen on iOS",
      'case dateScreen = "date_screen"' in sw_analytics and '"Date - Date screen"' in sw_analytics)
for event in ("date_screen_viewed", "date_quick_action_tapped"):
    check("%s built on Android" % event, '"%s"' % event in kt)
    check("%s built on iOS" % event, '"%s"' % event in sw)
for action in ("directions", "share", "calendar", "copy_address"):
    check("quick action %s on Android" % action, '"%s"' % action in kt)
    check("quick action %s on iOS" % action, '"%s"' % action in sw)

# ── the same strings on both ───────────────────────────────────────────────────────────────────
kt_copy = norm(read(os.path.join(KT, "date", "DateCopy.kt")))
sw_copy_path = os.path.join(SW, "DateCopy.swift")
sw_copy = norm(read(sw_copy_path)) if os.path.exists(sw_copy_path) else ""


def literal_words(src):
    """Every string literal, its placeholders (`%s`, `%d`, `\\(x)`) removed: the words alone."""
    lits = re.findall(r'"((?:[^"\\]|\\.)*)"', without_comments(src))
    return sorted({re.sub(r"\s+", " ", re.sub(r"%(?:\d+\\?\$)?[sd@]|\\\([^)]*\)", "", l)).strip() for l in lits if len(l) > 1})


kt_words = literal_words(kt_copy)
sw_words = literal_words(sw_copy)
# Android-only words: the system clipboard's label for the copied address (Android 13 names it in its confirmation); iOS has none.
ANDROID_ONLY = {"Your meeting point"}
only_kt = [w for w in kt_words if w not in sw_words and w not in ANDROID_ONLY]
only_sw = [w for w in sw_words if w not in kt_words]
check("DateCopy holds the same strings on both (only Android: %s; only iOS: %s)" % (only_kt[:4], only_sw[:4]),
      not only_kt and not only_sw)

# ── SHOWUP-212: what the proof rework removed stays removed ───────────────────────────────────
# `coordinate_unlocked.cause` is only ever `time` (R14): `arrival_check_in` is emitted by no server file and no app file.
# Migrations hold the old table's name (`date_arrival_check_ins`, no boundary match) and specs / tests may name the
# retired value to assert it absent, so neither is an emitter.
ARRIVAL_CAUSE = re.compile(r"(?<![A-Za-z0-9_])arrival_check_in(?![A-Za-z0-9_])")


def tree(root, exts):
    out = []
    for d, _, names in os.walk(root):
        out += [os.path.join(d, n) for n in names if n.endswith(exts)]
    return sorted(out)


def emitters(files):
    """The files whose code (comments out) holds the retired cause."""
    return [os.path.basename(p) for p in files if ARRIVAL_CAUSE.search(without_comments(read(p)))]


server_main = [p for p in tree(SRC, (".ts",)) if os.sep + "migrations" + os.sep not in p and not p.endswith(".spec.ts")]
kt_main = [p for p in tree(KT, (".kt",))]
sw_main = [p for p in tree(SW, (".swift",))]
check("the server and both apps' sources were found for the emitter scan",
      len(server_main) > 200 and len(kt_main) > 200 and len(sw_main) > 200)
check("no server file emits coordinate_unlocked cause arrival_check_in (%s)" % emitters(server_main), not emitters(server_main))
check("no Android file emits cause arrival_check_in (%s)" % emitters(kt_main), not emitters(kt_main))
check("no iOS file emits cause arrival_check_in (%s)" % emitters(sw_main), not emitters(sw_main))
probe = os.path.join(KT, "date", "DateCopy.kt")
check("the emitter scan reports the retired cause in code (mutation)",
      ARRIVAL_CAUSE.search(without_comments(read(probe) + '\nval cause = "arrival_check_in"\n')) is not None)
check("the emitter scan ignores a comment that names it (mutation)",
      ARRIVAL_CAUSE.search(without_comments(read(probe) + '\n// cause arrival_check_in is retired\n')) is None)

# No Check-in bar, and no `checkedIn` footer swap: the footer is Date 03's, switched on the viewer's own I'm here.
kt_screen_raw = {p: without_comments(read(p)) for p in kt_screen_files}
sw_screen_raw = {p: without_comments(read(p)) for p in sw_screen_files}
FOOTER_SWAP = re.compile(r"\bcheckedIn\b")
check("no CheckInBar in either app", not any("CheckInBar" in without_comments(read(p)) for p in kt_main + sw_main))
check("no checkedIn footer swap in the Android Date screen (%s)" % [os.path.basename(p) for p, c in kt_screen_raw.items() if FOOTER_SWAP.search(c)],
      not any(FOOTER_SWAP.search(c) for c in kt_screen_raw.values()))
check("no checkedIn footer swap in the iOS Date screen (%s)" % [os.path.basename(p) for p, c in sw_screen_raw.items() if FOOTER_SWAP.search(c)],
      not any(FOOTER_SWAP.search(c) for c in sw_screen_raw.values()))
check("the footer check reports a checkedIn swap put back (mutation)",
      FOOTER_SWAP.search("if (checkedIn) EndDateLink() else CheckInBar()") is not None)

# The place never changes (rule 3): the locked card cannot render or route Change location. Date 05's request card
# (requestCardText in DateRules) still shows a place suggestion the server sends, so its function body is taken out
# before the scan; everything else in the card / screen / footer / rules files must not name it.
PLACE_REASON = re.compile(r"ChatReason\.ChangePlace|\.changePlace\b|\bonChange(?:Place|Location)\b|ChangeTiles?\b")


def without_request_card(src):
    return re.sub(r"(?:fun|func) requestCardText\(.*?\n\}(?:\n|$)", "", src, flags=re.S)


for label, files in (("Android", kt_screen_raw), ("iOS", sw_screen_raw)):
    hits = [os.path.basename(p) for p, c in files.items() if PLACE_REASON.search(without_request_card(c))]
    check("no Change location reason, tile or callback in the %s Date screen (%s)" % (label, hits), not hits)
check("the place check reports a ChangePlace reason put back (mutation)",
      PLACE_REASON.search(without_request_card("val r = ChatReason.ChangePlace\n")) is not None)
check("the place check leaves Date 05's request card alone",
      PLACE_REASON.search(without_request_card("fun requestCardText(a: B): C {\n  x = ChatReason.ChangePlace\n}\n")) is None)
host_kt = read(os.path.join(KT, "MainActivity.kt"))
host_sw = read(os.path.join(SW, "ShowUpWelcomeApp.swift"))
kt_wire = host_kt.split("onChangeMeetTime = {", 1)[1][:400] if "onChangeMeetTime = {" in host_kt else ""
sw_wire = host_sw.split("onChangeMeetTime: {", 1)[1][:400] if "onChangeMeetTime: {" in host_sw else ""
check("Android's Date wiring of Change meet time opens the time picker only", "ChatReason.ChangeTime" in kt_wire and "ChangePlace" not in kt_wire)
check("iOS's Date wiring of Change meet time opens the time picker only", ".changeTime" in sw_wire and "changePlace" not in sw_wire.lower().replace("changepicker", ""))

# No pronoun in the update's strings, and none in either app's DateCopy: `{name}` is repeated.
PRONOUN = re.compile(r"\b(he|she|him|her|his|hers|himself|herself|they|them|their|theirs|themselves)\b", re.I)
update_literals = [norm(q) for q in update_quoted]
check("no pronoun in the update's copy (%s)" % [q for q in update_literals if PRONOUN.search(q)],
      not any(PRONOUN.search(q) for q in update_literals))
check("no pronoun in the Android DateCopy", not any(PRONOUN.search(w) for w in kt_words))
check("no pronoun in the iOS DateCopy", not any(PRONOUN.search(w) for w in sw_words))
check("the pronoun check reports one (mutation)", PRONOUN.search("Enjoy your date with her.") is not None)
for word in ("they", "them", "their", "theirs", "themselves", "she", "his"):
    check("the pronoun check reports %r (mutation)" % word, PRONOUN.search("Tell %s you are late." % word) is not None)
check("the pronoun check leaves 'there', 'then' and 'other' alone", PRONOUN.search("Then there is the other person.") is None)

# Every string literal in the Date screen's OWN files, on both apps (not only DateCopy): a pronoun written straight into a
# card or a sample is as much a pronoun in copy. Tags and wire values hold none of these words, so nothing is exempt.
# The record pill's and the change flow's words are the update's too.
extra_kt = [os.path.join(KT, "designsystem", "ShowUpCount.kt"), os.path.join(KT, "designsystem", "AmberNote.kt"),
            os.path.join(KT, "change", "ChangeCopy.kt")]
extra_sw = [p for p in (os.path.join(SW, n) for n in ("ShowUpCount.swift", "ShowUpRecordCount.swift", "ChangeCopy.swift")) if os.path.exists(p)]


def literals_of(files):
    out = []
    for p in files:
        out += re.findall(r'"((?:[^"\\]|\\.)*)"', without_comments(read(p)))
    return [norm(q) for q in out]


kt_all = literals_of(kt_screen_files + [p for p in extra_kt if os.path.exists(p)])
sw_all = literals_of(sw_screen_files + extra_sw)
check("the Date screen's own literals were found on both apps", len(kt_all) > 100 and len(sw_all) > 100)
check("no pronoun in any string literal of the Android Date screen's files (%s)" % [q for q in kt_all if PRONOUN.search(q)][:4],
      not any(PRONOUN.search(q) for q in kt_all))
check("no pronoun in any string literal of the iOS Date screen's files (%s)" % [q for q in sw_all if PRONOUN.search(q)][:4],
      not any(PRONOUN.search(q) for q in sw_all))
check("the literal scan reaches a pronoun written into a card (mutation)",
      any(PRONOUN.search(q) for q in [norm(x) for x in re.findall(r'"((?:[^"\\]|\\.)*)"', 'Text("Ask her about it")')]))

print("date screen conformance: %d checks" % count)
if failures:
    print("FAILED %d:" % len(failures))
    for f in failures:
        print("  x " + f)
    sys.exit(1)
print("all passed")
