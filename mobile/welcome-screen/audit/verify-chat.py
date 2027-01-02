"""
verify-chat.py -- the coordinate chat (SHOWUP-194, updated by SHOWUP-220) against its tickets, on both apps.

Reads the ticket's `## Copy -- final strings` section AT RUN TIME (design_handoff_showup/date/tickets/
02-coordinate-chat.md) and checks every quoted string in the Kotlin and the Swift, so an edit to the ticket
fails both platforms until they follow. A string with placeholders (`{name}`, `{h}` ...) is checked as its
literal runs, because each app fills them its own way. A headline whose italic word the ticket quotes
beside it (`Must read` in `Must read -- how messaging works`) is held in the apps as its runs, and is checked
as those runs. Apostrophes compare as one character.

Then the rules a reading can check:
  - the seven chips in the vocabulary's order on both apps (`change_place` retired by SHOWUP-220); Change meet time and I
    can't make it today are drawn only while `visibleReasons` allows them
  - the guide's two second paragraphs, word for word from the update ticket, chosen by whether a time change is possible
  - the `arrived` chip (I arrived) runs I'm here's one tap with entry `chat_chip` on both apps (SHOWUP-211, design
    ruling R4), only while that tap can run; the arrival check-in it used to open is retired
  - no heading line above the chips: no `Tap a chip` anywhere in the chat
  - none of the events this ticket retires (`coordinate_viewed`, `date_status_sent`, `date_status_undone`)
    sent by either app

And it proves it can fail: the copy check is run once more against an Android source with one ticket string
removed, and that run must report it.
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
TICKET = os.path.join(ROOT, "design_handoff_showup", "date", "tickets", "02-coordinate-chat.md")
UPDATE = os.path.join(ROOT, "design_handoff_showup", "date", "tickets", "02-chat-update.md")
KT_ROOT = os.path.join(MOBILE, "android-preview-project", "app", "src", "main", "java", "com", "showup")
KT = os.path.join(KT_ROOT, "chat")
SW = os.path.join(MOBILE, "ios-app", "ShowUpWelcome")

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
    for esc, ch in (("\\u{2019}", "'"), ("\\u{2014}", "—"), ("\\u2019", "'"), ("\\u2014", "—")):
        text = text.replace(esc, ch)
    return text.replace("’", "'")


def joined_literals(source):
    """The source with literals split over lines joined: `"a " +\\n "b"` reads as `"a b"`."""
    return re.sub(r'"\s*\+\s*"', "", re.sub(r'"\s*\+\s*\n\s*"', "", source))


kt_files = sorted(glob.glob(os.path.join(KT, "*.kt")))
sw_names = ["ChatCopy.swift", "ChatReasons.swift", "ChatRules.swift", "ChatParts.swift", "ChatScreen.swift",
            "ChatTutorialScreen.swift", "CancelGuide.swift"]
sw_files = [os.path.join(SW, n) for n in sw_names if os.path.exists(os.path.join(SW, n))]
check("the Android chat package was found", len(kt_files) >= 10)
check("the iOS chat files were found", len(sw_files) == len(sw_names))
kt = norm(joined_literals("\n".join(read(p) for p in kt_files)))
sw = norm(joined_literals("\n".join(read(p) for p in sw_files)))

# ── the copy, quoted from the ticket ───────────────────────────────────────────────────────────
ticket = latest(read(TICKET))
section = ticket.split("## Copy", 1)[1].split("\n## ", 1)[0]
quoted = [norm(q) for q in re.findall(r"`([^`]+)`", section)]
# Not copy: the reference's component names the copy section mentions.
NOT_COPY = {"CHAT_REASONS"}
# Retired by SHOWUP-215 (Date 11): the chat's End the date card, sheet and outcome screens (frames E to H and K of this ticket)
# are gone on both platforms; the card that replaces them is checked by verify-call-off.py. Their strings are checked ABSENT below.
RETIRED = [q for q in quoted if any(k in q for k in (
    "Not meeting today?", "one of you ends the date", "End date", "End the date with", "The date won't happen",
    "found another day to meet", "Show-up Rate stays untouched", "Find your next date", "had to cancel the date",
    "Couldn't end the date",
    # SHOWUP-220: the place never changes, so the chip and the guide's "or to another place" are gone.
    "Change location", "or to another place",
    # Its label is `I arrived` in the update's copy section.
    "I arrived at the spot"))]
strings = [q for q in quoted if q not in NOT_COPY and q not in RETIRED]
check("the ticket's copy section was read (%d strings)" % len(strings), len(strings) >= 25)


def runs(s):
    """The literal runs of a ticket string around its `{placeholders}`, the ones worth matching."""
    parts = re.split(r"\{[^}]*\}", s)
    return [p for p in parts if len(p.strip(" ·,.?…")) >= 2]


def pieces(s):
    """`s` cut around every other quoted string inside it -- a headline held as its italic and plain runs.
    A bare placeholder (`{name}`) is not a run of its own and never cuts."""
    inner = sorted((q for q in strings if q != s and len(q) >= 3 and q in s and not re.fullmatch(r"\{[^}]*\}", q)),
                   key=len, reverse=True)
    for q in inner:
        at = s.index(q)
        return [x for part in (s[:at], s[at + len(q):]) if part for x in pieces(part)] + [q]
    return [s]


def missing_from(source, label):
    out = []
    for s in strings:
        whole = all(r in source for r in runs(s))
        if whole:
            continue
        split = all(r in source for p in pieces(s) for r in runs(p))
        if not split:
            out.append("ticket copy on %s: %r" % (label, s))
    return out


for name in missing_from(kt, "Android") + missing_from(sw, "iOS"):
    check(name, False)
count += len(strings) * 2

# ── it can fail: one ticket string taken out of the Android source must be reported ────────────
victim = "We log which reason you pick — never what you type."
check("the mutation check has a string to remove", victim in kt)
mutated = kt.replace(victim, "")
check("the copy check reports a string removed from the source (mutation)",
      any(victim in m for m in missing_from(mutated, "Android")))

# ── the guide's second paragraph (SHOWUP-220): both, whole, from the update ticket ──────────────
update_copy = read(UPDATE).split("## Copy", 1)[1].split("\n## ", 1)[0]
guide_open, guide_closed = [norm(q) for q in re.findall(r"`([^`]+)`", update_copy)][:2]
check("the update's two paragraphs were read", guide_open.startswith("Better still: move it to later today instead")
      and guide_closed.startswith("Then call it off together"))
for label, src in (("Android", kt), ("iOS", sw)):
    for g in (guide_open, guide_closed):
        check("the guide on %s has %r" % (label, g), g in src)
    for gone in ("Change location", "to another place"):
        check("%s's chat code no longer says %r" % (label, gone), gone not in re.sub(r"//[^\n]*|/\*.*?\*/", "", src, flags=re.S))
labels = [norm(q) for q in re.findall(r"`([^`]+)`", update_copy.split("Chip labels stay:", 1)[1])]
check("the update lists its seven chip labels (%s)" % labels, len(labels) == 7)
for label, src in (("Android", kt), ("iOS", sw)):
    for l in labels:
        check("the chip label %r is on %s" % (l, label), '"%s"' % l in src)
check("the guide check reports an edited paragraph (mutation)", guide_closed not in kt.replace("Then call it off", "So call it off"))

# ── the chips: all seven, in order; two are drawn only while they can do something (SHOWUP-220) ─
ORDER = ["on_my_way", "arrived", "cant_find", "when_arrive", "change_time", "running_late", "cant_make_it"]
kt_change_rules = read(os.path.join(os.path.dirname(KT), "change", "ChangeRules.kt"))
sw_change_rules = read(os.path.join(SW, "ChangeRules.swift"))
kt_order = re.findall(r'^\s*\w+\("([a-z_]+)",', read(os.path.join(KT, "ChatReasons.kt")), re.M)
sw_order = re.findall(r'^\s*case \w+ = "([a-z_]+)"', read(os.path.join(SW, "ChatReasons.swift")), re.M)
check("Android: the vocabulary is the registry's seven, in order (%s)" % kt_order, kt_order == ORDER)
check("iOS: the vocabulary is the registry's seven, in order (%s)" % sw_order, sw_order == ORDER)
check("Android: Change meet time follows `changeOpen` inside `visibleReasons`",
      re.search(r"fun visibleReasons[\s\S]{0,500}?changeOpen\(", kt_change_rules) is not None)
check("iOS: Change meet time follows `changeOpen` inside `visibleReasons`",
      re.search(r"func visibleReasons[\s\S]{0,500}?changeOpen\(", sw_change_rules) is not None)
for label, src, pat in (("Android", kt, r"visibleReasons\((?:ui\.)?date, ui\.now\)"), ("iOS", sw, r"visibleReasons\(ui\.date, now: ui\.now\)")):
    check("%s: the grid and the dock both read `visibleReasons` with the screen's clock" % label, len(re.findall(pat, src)) == 2)

# ── the I arrived chip is I'm here's tap (SHOWUP-211, R4) ───────────────────────────────────────
# The rule is a plain function on both apps (`chipTaps`), and the host passes the chip's entry to the one tap. A chip
# that ran its own check again, or a tap with another entry, fails here.
CHIP_KT = r"fun chipTaps\(reason: ChatReason, ui: ImHereUi\): Boolean = reason == ChatReason\.Arrived && ui\.canTap"
CHIP_SW = r"func chipTaps\(_ reason: ChatReason, _ ui: ImHereUi\) -> Bool \{ reason == \.arrived && ui\.canTap \}"
kt_chip_rule = read(os.path.join(KT_ROOT, "imhere", "ImHereRouting.kt"))
sw_chip_rule = read(os.path.join(SW, "ImHereRouting.swift"))
kt_host = read(os.path.join(KT_ROOT, "MainActivity.kt"))
sw_host = read(os.path.join(SW, "ShowUpWelcomeApp.swift"))


def chip_is_im_here(rule, host, rule_pat, tap_pat):
    return re.search(rule_pat, rule) is not None and re.search(tap_pat, host) is not None


KT_TAP = r"chipTaps\(r, gate\.ui\.value\)[\s\S]{0,400}?gate\.tap\(ImHereEntry\.ChatChip\)"
SW_TAP = r"routeChatChip\(reason,[\s\S]{0,600}?imHereModel\?\.tap\(\.chatChip\)"
check("Android: the I arrived chip runs I'm here's tap with entry chat_chip, only when it can run",
      chip_is_im_here(kt_chip_rule, kt_host, CHIP_KT, KT_TAP))
check("iOS: the I arrived chip runs I'm here's tap with entry chat_chip, only when it can run",
      chip_is_im_here(sw_chip_rule, sw_host, CHIP_SW, SW_TAP))
check("the chip check reports a chip that taps with another entry (mutation)",
      not chip_is_im_here(kt_chip_rule, kt_host.replace("gate.tap(ImHereEntry.ChatChip)", "gate.tap(ImHereEntry.DateScreen)"),
                          CHIP_KT, KT_TAP)
      and not chip_is_im_here(sw_chip_rule.replace("reason == .arrived", "reason == .onMyWay"), sw_host, CHIP_SW, SW_TAP))

# ── no heading line above the chips ─────────────────────────────────────────────────────────────
check("Android: no `Tap a chip` line", "Tap a chip" not in kt)
check("iOS: no `Tap a chip` line", "Tap a chip" not in sw)

# ── the retired events are sent by neither app ──────────────────────────────────────────────────
kt_all = "\n".join(read(p) for p in glob.glob(os.path.join(KT_ROOT, "**", "*.kt"), recursive=True))
sw_all = "\n".join(read(p) for p in glob.glob(os.path.join(SW, "*.swift")))
for event in ("coordinate_viewed", "date_status_sent", "date_status_undone", "end_date_sheet_opened", "date_ended_in_chat", "change_place"):
    check("Android never sends %s" % event, '"%s"' % event not in kt_all)
    check("iOS never sends %s" % event, '"%s"' % event not in sw_all)

# ── End the date is GONE on both platforms (SHOWUP-215) ─────────────────────────────────────────
sw_dir_files = glob.glob(os.path.join(SW, "*.swift"))
for name in ("EndDateSheet", "DateEndedScreen"):
    check("Android has no %s file" % name, not glob.glob(os.path.join(KT_ROOT, "**", name + ".kt"), recursive=True))
    check("iOS has no %s file" % name, not any(os.path.basename(f) == name + ".swift" for f in sw_dir_files))
check("Android never calls end-in-chat", "endInChat" not in kt_all and "end-in-chat" not in kt_all)
check("iOS never calls end-in-chat", not re.search(r"func endInChat|\.endInChat\(", sw_all) and "end-in-chat" not in sw_all)
check("Android's chat draws no End date button", '"End date"' not in kt)
check("iOS's chat draws no End date button", '"End date"' not in sw)

print("chat conformance: %d checks" % count)
if failures:
    for name in failures:
        print("  x " + name)
    sys.exit(1)
print("all passed")
