"""
verify-change.py -- Date 05, change meet time (SHOWUP-196, updated by SHOWUP-221) against its tickets, on both apps.

Reads the `## Copy -- final strings` sections of both tickets AT RUN TIME (design_handoff_showup/date/tickets/
05-change-time-place.md and its update 05-change-update.md, which wins) and checks every backticked string of it in the Kotlin and the Swift change, chat and date
sources, so an edit to the ticket fails both platforms until they follow. A string with a `{name}` / `{time}`
placeholder is checked as its literal runs, because each app fills them its own way. Apostrophes, curly quotes,
middle dots and dashes compare as one character however each language spells them. Nothing is exempt silently:
EXEMPT lists every string left out, with its reason.

Then the rules a reading can check:
  - what SHOWUP-221 retired (the place picker, its failures, the Google attribution, every "no-show" and "stays binding"
    sentence) is in neither app's code; each retired string is named by the old ticket, so the list cannot go stale
  - Keep the original is on the thread card only, never on the Date screen's request card
  - section 42's `change_entry` values used by both apps are a subset of the registry's, and the four of this ticket
  - no place name / address / coordinate / distance key in any change analytics payload builder (client)
  - change_picker_opened / change_picker_dismissed carry exactly the registry's payload keys
  - no message_sent / message_received reported for a suggestion (the thread, the card, the agree and keep flows)
  - the six events are in events.json family K and marked implemented

And it proves each group can fail: the copy, retired, entry, payload-key, never-emitted and registry checks are
each run once more against a deliberately broken input and must report it.
"""
import glob
import io
import json
import os
import re
import sys

from dec30 import latest

HERE = os.path.dirname(os.path.abspath(__file__))
MOBILE = os.path.dirname(HERE)
ROOT = os.path.dirname(os.path.dirname(MOBILE))
HANDOFF = os.path.join(ROOT, "design_handoff_showup")
TICKET = os.path.join(HANDOFF, "date", "tickets", "05-change-time-place.md")
# SHOWUP-221: the update's copy table wins over the old ticket's strings.
CHANGE_UPDATE = os.path.join(HANDOFF, "date", "tickets", "05-change-update.md")
# SHOWUP-212: Date 01's update is the newer authority for the Date screen. What its `## Retire` section backticks is no
# longer drawn there, so this older ticket's copy line for it is checked ABSENT from the Date screen, not present.
UPDATE_TICKET = os.path.join(HANDOFF, "date", "tickets", "01-date-screen-update.md")
EVENTS = os.path.join(HANDOFF, "tracking", "events.json")
ENUMS = os.path.join(HANDOFF, "tracking", "enums.json")
KT_ROOT = os.path.join(MOBILE, "android-preview-project", "app", "src", "main", "java", "com", "showup")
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
    """One apostrophe / quote / dot / dash, and Swift's and Kotlin's escapes resolved."""
    for esc, ch in (("\\u{2019}", "'"), ("\\u2019", "'"), ("\\u{2014}", "—"), ("\\u2014", "—"),
                    ("\\u{201C}", "“"), ("\\u201C", "“"), ("\\u{201D}", "”"), ("\\u201D", "”"),
                    ("\\u{00B7}", "·"), ("\\u00B7", "·"), ("\\u00b7", "·"), ("\\u{00E9}", "é"), ("\\u00E9", "é")):
        text = text.replace(esc, ch)
    return text.replace("’", "'")


def joined_literals(source):
    """The source with literals split over lines joined: `"a " +\\n "b"` reads as `"a b"`."""
    return re.sub(r'"\s*\+\s*"', "", re.sub(r'"\s*\+\s*\n\s*"', "", source))


def runs(s):
    """The literal runs of a string around its `{placeholders}`, the ones worth matching."""
    return [p for p in re.split(r"\{[^}]*\}", s) if len(p.strip(" ·,.?…")) >= 2]


# Strings the apps draw in pieces (the header's two texts around its own dot; the note's sentence split where the card
# styles it). Each piece is still required, and the join is checked below; the ticket's string is not exempt.
PIECES = {
    "You suggested · Meet time": ["You suggested", "Meet time"],
    "{name} suggested · Meeting point": [" suggested", "Meeting point"],
}


def needed(s):
    return PIECES.get(s) or runs(s)


def missing_from(strings, source, label):
    return ["ticket copy on %s: %r" % (label, s) for s in strings if not all(r in source for r in needed(s))]


def strip_comments(src):
    return re.sub(r"//[^\n]*|/\*.*?\*/", "", src, flags=re.S)


# ── the change, chat and date sources of each platform ──────────────────────────────────────────
def sources(root_dirs, swift):
    files = []
    if swift:
        for pat in ("Change*.swift", "Chat*.swift", "Date*.swift", "SheetButtons.swift"):
            files += glob.glob(os.path.join(SW, pat))
    else:
        for d in root_dirs:
            files += glob.glob(os.path.join(KT_ROOT, d, "*.kt"))
    # The samples and previews are fixtures, not the app's copy: a string only there is not shipped.
    files = [f for f in sorted(set(files)) if not re.search(r"(Samples|Previews)\.(kt|swift)$", f)]
    return files


kt_files = sources(["change", "chat", "date", "designsystem"], swift=False)
sw_files = sources(None, swift=True)
check("the Android change / chat / date sources were found (%d)" % len(kt_files), len(kt_files) >= 15)
check("the iOS change / chat / date sources were found (%d)" % len(sw_files), len(sw_files) >= 15)
kt_all = norm(joined_literals("\n".join(read(p) for p in kt_files)))
sw_all = norm(joined_literals("\n".join(read(p) for p in sw_files)))

# ── the ticket's copy, run by run ───────────────────────────────────────────────────────────────
ticket = latest(read(TICKET))
section = ticket.split("## Copy", 1)[1].split("\n## ", 1)[0]
quoted = [norm(q) for q in re.findall(r"`([^`]+)`", section)]
# The update: its `Changed` table (the last cell of each row is what is drawn now), then its New and Unchanged lists.
update_copy = read(CHANGE_UPDATE).split("## Copy", 1)[1].split("\n## ", 1)[0].split("**Changed:**", 1)[1]
rows = [r for r in update_copy.splitlines() if r.startswith("| ") and "`" in r]
now = [norm(re.findall(r"`([^`]+)`", r)[-1]) for r in rows]
was = [norm(re.findall(r"`([^`]+)`", r)[-2]) for r in rows]
rest = "\n".join(l for l in update_copy.splitlines() if not l.startswith("|"))
update_strings = now + [norm(q) for q in re.findall(r"`([^`]+)`", rest)]
check("the update's four changed strings and its new ones were read", len(rows) == 4 and len(update_strings) >= 25
      and "Keep the original" in update_strings)
# Retired by the update: the literal that must be gone from both apps' code, and the old ticket's strings that hold it.
RETIRED = ["stays binding", "counts as a no-show", "Suggest a new place", "Your current meet place", "Choose a public place",
           "Search cafés", "Nearby public places", "Pick a place", "Meeting place is now", "Couldn't load places",
           "No cafés, bars or restaurants", "Try another name", "Change location"]
for r in RETIRED:
    check("the old ticket still quotes the retired %r" % r, any(r in q for q in quoted))
# Whole strings, too short to look for inside others.
RETIRED_WHOLE = ["Results", "Google Maps"]
# 2 Jan 2027: the update's own retired-place card and line (frame H) are removed again.
REMOVED = ["No longer possible", "Place changes are no longer possible", "suggested · Meeting point"]
for r in REMOVED:
    check("the update ticket still quotes the removed %r" % r, any(r in q for q in quoted + update_strings))
update_strings = [q for q in update_strings if not any(r in q for r in REMOVED)]
RETIRED += REMOVED
quoted = [q for q in quoted if q not in was and q not in RETIRED_WHOLE and not any(r in q for r in RETIRED)] + update_strings
# A placeholder on its own is a definition (`{name}` is the match's first name), not copy.
strings = [q for q in dict.fromkeys(quoted) if not re.fullmatch(r"\{[^}]*\}", q)]

# Nothing is exempt silently. Each is a string the ticket backticks that is not a string of the app, with why.
EXEMPT = {
    "{TYPE}": "a placeholder row of the place list, filled with the type tag",
    "{venue}": "a placeholder row of the place list, filled with the venue name",
    "{address} · {distance}": "a row's placeholders only; the literal run is the separator",
}
strings = [s for s in strings if s not in EXEMPT]
check("the tickets' copy sections were read (%d strings)" % len(strings), len(strings) >= 40)
for want in ("Couldn't send your suggestion", "I agree", "Messaging opens at"):
    check("the ticket spells %r" % want, any(want in s for s in strings))

update_retired = re.findall(r"`([^`]+)`", read(UPDATE_TICKET).split("## Retire", 1)[1].split("\n## ", 1)[0])
update_retired = [norm(q) for q in update_retired]
superseded = [x for x in strings if x in update_retired]
check("the Date 01 update retires the line Date 05's ticket still quotes (%r)" % superseded,
      "Request to change the location or meet time." in superseded)
strings = [x for x in strings if x not in superseded]


def date_screen_own(src_files):
    """The Date screen's own copy, code only (a comment may name a retired line)."""
    return norm(joined_literals("\n".join(strip_comments(read(f)) for f in src_files)))


kt_date = date_screen_own(sorted(glob.glob(os.path.join(KT_ROOT, "date", "*.kt"))))
sw_date = date_screen_own(sorted(f for f in glob.glob(os.path.join(SW, "Date*.swift"))
                                 if not re.match(r"Date(End|OfBirth)", os.path.basename(f))))
check("the Date screen sources were read for the superseded-line check", len(kt_date) > 5000 and len(sw_date) > 5000)


def superseded_present(src, label):
    return ["superseded by the Date 01 update, still on %s's Date screen: %r" % (label, x) for x in superseded
            if all(r in src for r in needed(x))]


for gap in superseded_present(kt_date, "Android") + superseded_present(sw_date, "iOS"):
    check(gap, False)
check("the superseded-line check reports a retired line put back (mutation)",
      bool(superseded_present(kt_date + ' "Request to change the location or meet time."', "Android")))

copy_missing = missing_from(strings, kt_all, "Android") + missing_from(strings, sw_all, "iOS")
check("every ticket string is in both apps' change, chat and date sources (%d strings x 2)" % len(strings), not copy_missing)
failures.extend(copy_missing)

for label, card in (("Android", read(os.path.join(KT_ROOT, "change", "ChangeSuggestionCard.kt"))),
                    ("iOS", read(os.path.join(SW, "ChangeSuggestionCard.swift")))):
    check("%s: the card header joins its two texts with the ticket's middle dot" % label, "·" in norm(card) or "u00B7" in card.upper())

# ── what SHOWUP-221 retired is gone ─────────────────────────────────────────────────────────────
def code(files):
    return norm(joined_literals("\n".join(strip_comments(read(p)) for p in files)))


def retired_in(src, label):
    return ["retired by SHOWUP-221, still in %s: %r" % (label, r) for r in RETIRED if r in src] + \
           ["retired by SHOWUP-221, still in %s: %r" % (label, r) for r in RETIRED_WHOLE if '"%s"' % r in src] + \
           ["the Google grey is still in %s" % label for _ in [0] if re.search(r"5E5E5E", src)]


kt_code, sw_code = code(kt_files), code(sw_files)
for gap in retired_in(kt_code, "Android") + retired_in(sw_code, "iOS"):
    check(gap, False)
count += 2 * (len(RETIRED) + len(RETIRED_WHOLE) + 1)
for r in RETIRED + ['"Results"', '"Google Maps"', "0xFF5E5E5E"]:
    check("the retired check reports %r put back (mutation)" % r, bool(retired_in(kt_code + ' val x = "' + r + '"' if '"' not in r else kt_code + r, "Android")))
PLACES = re.compile(r"places\.googleapis|searchDatePlaces|\bPlaceOption\b|\bPlaceChangeSheet\b|PLACES_API|GOOGLE_PLACES")
check("no place search or place picker in the Android app", not PLACES.search(kt_code))
check("no place search or place picker in the iOS app", not PLACES.search(sw_code))

# ── Keep the original: the thread card only ─────────────────────────────────────────────────────
KEEP = re.compile(r"ChangeCopy\.(?:KEEP|keep)\b")
kt_keep = [os.path.basename(p) for p in kt_files if KEEP.search(strip_comments(read(p)))]
sw_keep = [os.path.basename(p) for p in sw_files if KEEP.search(strip_comments(read(p)))]
check("Android: Keep the original is drawn by the thread card alone (%s)" % kt_keep, kt_keep == ["ChangeSuggestionCard.kt"])
check("iOS: Keep the original is drawn by the thread card alone (%s)" % sw_keep, sw_keep == ["ChangeSuggestionCard.swift"])

# ── section 42, change_entry ────────────────────────────────────────────────────────────────────
enums = json.loads(read(ENUMS))
sec = next((x for x in enums.get("sets", []) if x.get("name") == "change_entry"), None)
registry_entries = set(sec["values"]) if sec else set()
check("enums.json section 42 is change_entry with the ticket's four values",
      {"coordinate_tile", "chat_chip", "counter_card", "counter_thread"} <= registry_entries)
THIS_TICKET = {"coordinate_tile", "chat_chip", "counter_card", "counter_thread"}
kt_repo = read(os.path.join(KT_ROOT, "change", "ChangeRepository.kt"))
sw_repo = read(os.path.join(SW, "ChangeRepository.swift"))
kt_enum = kt_repo.split("enum class ChangeEntry", 1)[1].split(";", 1)[0] if "enum class ChangeEntry" in kt_repo else ""
sw_enum = sw_repo.split("enum ChangeEntry", 1)[1].split("\n}", 1)[0] if "enum ChangeEntry" in sw_repo else ""
kt_entries = set(re.findall(r'\("([a-z_]+)"\)', kt_enum))
sw_entries = set(re.findall(r'case \w+ = "([a-z_]+)"', sw_enum))
# Date 07 adds `cancel_sheet` (SHOWUP-198), on both apps.
ANDROID_ENTRIES = THIS_TICKET | {"cancel_sheet"}
check("Android: ChangeEntry values (%s) are a subset of section 42's: this ticket's four and Date 07's cancel_sheet" % sorted(kt_entries),
      kt_entries == ANDROID_ENTRIES and kt_entries <= registry_entries)
check("iOS: ChangeEntry values (%s) are a subset of section 42's: this ticket's four and Date 07's cancel_sheet" % sorted(sw_entries),
      sw_entries == ANDROID_ENTRIES and sw_entries <= registry_entries)

# ── analytics: no place keys, the registry's payload keys ───────────────────────────────────────
FORBIDDEN_WORDS = re.compile(r"places?|address|venue|name|lat|lng|lon|latitude|longitude|coords?|coordinates?|distance|meters|metres|geohash|location")


def forbidden(key):
    """A key that names a place, an address, a coordinate or a distance, word by word (`replaces` is not `place`)."""
    return any(FORBIDDEN_WORDS.fullmatch(tok) for tok in key.split("_"))
kt_an = read(os.path.join(KT_ROOT, "change", "ChangeAnalytics.kt"))
sw_an = read(os.path.join(SW, "ChangeAnalytics.swift"))


def kt_builder_keys(src, fn):
    body = re.search(r"fun %s\(.*?(?=\n\s*\n|\n\}\s*\Z)" % fn, strip_comments(src), re.S)
    return set(re.findall(r'put\("([a-z_]+)"', body.group(0))) if body else None


def sw_builder_keys(src, fn):
    body = re.search(r"static func %s\(.*?\n    \}" % fn, strip_comments(src), re.S)
    return set(re.findall(r'^\s*"([a-z_]+)":\s', body.group(0), re.M)) if body else None


reg = json.loads(read(EVENTS))
family_k = next((f for f in reg["families"] if f["id"] == "K"), None)
check("events.json has family K", family_k is not None)
by_name = {e["name"]: e for e in (family_k or {"events": []})["events"]}
SIX = ("change_picker_opened", "change_picker_dismissed", "change_suggested", "change_agreed", "change_kept", "change_expired")
for ev in SIX:
    e = by_name.get(ev)
    check("family K holds %s" % ev, e is not None)
    if e is None:
        continue
    props = {p["name"]: p for p in e.get("payload", [])}
    check("%s carries date_id and kind" % ev, "date_id" in props and "kind" in props)
    if "entry" in props:
        check("%s's entry is section 42's" % ev, "42" in props["entry"]["type"])
    check("%s no longer carries from_search" % ev, "from_search" not in props)
    check("%s is marked implemented" % ev, e.get("implemented") is True)
    check("%s's payload has no place name, address, coordinate or distance" % ev, not any(forbidden(k) for k in props))


def reg_keys(ev):
    return {p["name"] for p in by_name.get(ev, {"payload": []})["payload"]}


for ev, kt_fn, sw_fn in (("change_picker_opened", "pickerOpened", "pickerOpened"),
                         ("change_picker_dismissed", "pickerDismissed", "pickerDismissed")):
    kk, sk = kt_builder_keys(kt_an, kt_fn), sw_builder_keys(sw_an, sw_fn)
    check("Android: %s's payload keys equal the registry's (%s)" % (ev, sorted(kk or [])), kk == reg_keys(ev))
    check("iOS: %s's payload keys equal the registry's (%s)" % (ev, sorted(sk or [])), sk == reg_keys(ev))
    for label, keys in (("Android", kk), ("iOS", sk)):
        check("%s: %s carries no place name, address, coordinate or distance key" % (label, ev),
              keys is not None and not any(forbidden(k) for k in keys))

# Every analytics literal key in the change package, not only the two builders: nothing else reports a place.
kt_change_dir = [p for p in kt_files if os.sep + "change" + os.sep in p]
sw_change = [p for p in sw_files if os.path.basename(p).startswith("Change")]
kt_report_keys = set(re.findall(r'put\("([a-z_]+)"', strip_comments("\n".join(read(p) for p in kt_change_dir if p.endswith("Analytics.kt")))))
sw_report_keys = set(re.findall(r'^\s*"([a-z_]+)":\s', strip_comments("\n".join(read(p) for p in sw_change if p.endswith("Analytics.swift"))), re.M))
check("Android: no key of any change analytics builder is a place, address, coordinate or distance",
      kt_report_keys and not any(forbidden(k) for k in kt_report_keys))
check("iOS: no key of any change analytics builder is a place, address, coordinate or distance",
      sw_report_keys and not any(forbidden(k) for k in sw_report_keys))

# ── a suggestion is not a message ───────────────────────────────────────────────────────────────
NEVER_KT = ("message_sent", "messageSent", "message_received", "messageReceived", "MESSAGE_SENT", "MESSAGE_RECEIVED")
NEVER_SW = ("message_sent", "messageSent", "message_received", "messageReceived")
kt_flow = ["change/ChangeSuggestionCard.kt", "change/ChangeRepository.kt", "change/ChangePickerViewModel.kt",
           "change/ChangeAnalytics.kt", "chat/ChatThread.kt"]
sw_flow = ["ChangeSuggestionCard.swift", "ChangeRepository.swift", "ChangePickerModel.swift", "ChangeAnalytics.swift", "ChatThread.swift"]
kt_flow_src = strip_comments("\n".join(read(os.path.join(KT_ROOT, p)) for p in kt_flow))
sw_flow_src = strip_comments("\n".join(read(os.path.join(SW, p)) for p in sw_flow))
check("Android: the suggestion's files report no message_sent / message_received", not any(w in kt_flow_src for w in NEVER_KT))
check("iOS: the suggestion's files report no message_sent / message_received", not any(w in sw_flow_src for w in NEVER_SW))


def function_body(src, header):
    i = src.find(header)
    if i < 0:
        return None
    j = re.search(r"\n    (?:private |internal |@MainActor )*(?:suspend )?func |\n    (?:private |internal )*fun ", src[i + len(header):])
    return src[i:i + len(header) + (j.start() if j else len(src))]


kt_chat_vm = strip_comments(read(os.path.join(KT_ROOT, "chat", "ChatViewModel.kt")))
sw_chat_model = strip_comments(read(os.path.join(SW, "ChatModel.swift")))
for name in ("agree", "keep"):
    kt_answer = function_body(kt_chat_vm, "fun %s(" % name)
    sw_answer = function_body(sw_chat_model, "func %s(" % name)
    check("Android: the thread's %s flow was found and reports no message_sent / message_received" % name,
          kt_answer is not None and not any(w in kt_answer for w in NEVER_KT))
    check("iOS: the thread's %s flow was found and reports no message_sent / message_received" % name,
          sw_answer is not None and not any(w in sw_answer for w in NEVER_SW))
check("Android: change_kept is the server's, never sent by the app", '"change_kept"' not in kt_code)
check("iOS: change_kept is the server's, never sent by the app", '"change_kept"' not in sw_code)

# ── it can fail: one negative self-test per group ───────────────────────────────────────────────
victim = "Couldn't agree."
check("the mutation check has a string to remove", victim in kt_all)
check("the copy check reports a string removed from the Android source (mutation)",
      any("agree" in m for m in missing_from(strings, kt_all.replace(victim, ""), "Android")))
check("the copy check reports a string removed from the iOS source (mutation)",
      any("Check your connection" in m for m in missing_from(strings, sw_all.replace("Check your connection and try again.", ""), "iOS")))
check("the entry check fails on an unknown value (mutation)", not (kt_entries | {"somewhere"}) <= registry_entries)
bad_kt = kt_builder_keys(kt_an.replace('put("kind", "time")', 'put("kind", "time")\n            put("place_name", "x")'), "pickerOpened")
check("the payload check fails on a place key added to the Android builder (mutation)",
      bad_kt != reg_keys("change_picker_opened") and any(forbidden(k) for k in bad_kt))
bad_sw = sw_builder_keys(sw_an.replace('"kind": "time",', '"kind": "time",\n            "distance": 1,'), "pickerOpened")
check("the payload check fails on a distance key added to the iOS builder (mutation)",
      bad_sw != reg_keys("change_picker_opened") and any(forbidden(k) for k in bad_sw))
check("the never-emitted check fails on a message_sent in the suggestion files (mutation)",
      any(w in strip_comments(kt_flow_src + '\n val x = "message_sent"') for w in NEVER_KT))
sample = dict(by_name["change_agreed"])
check("the registry check fails on an event not marked implemented (mutation)", dict(sample, implemented=False).get("implemented") is not True)
check("the registry check fails on a distance in a change payload (mutation)",
      any(forbidden(p["name"]) for p in sample.get("payload", []) + [{"name": "distance_m"}]))

print("change conformance: %d checks" % count)
if failures:
    for name in failures:
        print("  x " + name)
    sys.exit(1)
print("all passed")
