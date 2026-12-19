# -*- coding: utf-8 -*-
"""A structural sanity check for the Swift sources.

This is NOT a compiler and cannot replace one. SwiftUI and UIKit ship only with Xcode, on macOS, so
nothing on a Windows machine can resolve `import SwiftUI` — no type checking, no API validation, no
overload resolution. The first real compile happens when someone opens the project on a Mac.

What it does catch is the class of error most likely in hand-authored code that has never been near
a compiler: an unbalanced brace, a paren that never closes, an unterminated string. Those are the
errors that produce a wall of confusing messages, because the parser loses its place and every
following line looks wrong too.

    python audit/check-swift-structure.py
"""
import io
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "ios-app", "ShowUpWelcome")
TESTS = os.path.join(ROOT, "ios-app", "ShowUpWelcomeTests")

problems = []
checked = 0


def scan(path):
    """Walk the file character by character, tracking whether we are inside a string or comment.

    Naive bracket counting is useless here: a brace inside a string literal or a comment is not a
    brace. Swift also has string interpolation — \\( ... ) — whose parens must balance too, and
    nested block comments, which C-style languages do not have.
    """
    src = io.open(path, encoding="utf-8").read()
    stack = []           # (char, line) of every open bracket
    line = 1
    i = 0
    n = len(src)
    in_line_comment = False
    block_depth = 0
    in_string = False
    in_multiline_string = False
    string_start = 0
    PAIRS = {")": "(", "]": "[", "}": "{"}

    while i < n:
        c = src[i]
        nxt = src[i + 1] if i + 1 < n else ""

        if c == "\n":
            line += 1
            if in_line_comment:
                in_line_comment = False
            if in_string and not in_multiline_string:
                problems.append((path, string_start, "string literal not closed before end of line"))
                in_string = False
            i += 1
            continue

        if in_line_comment:
            i += 1
            continue

        if block_depth > 0:
            if c == "/" and nxt == "*":
                block_depth += 1
                i += 2
                continue
            if c == "*" and nxt == "/":
                block_depth -= 1
                i += 2
                continue
            i += 1
            continue

        if in_string:
            if c == "\\":
                # string interpolation: the parens inside must balance
                if nxt == "(":
                    depth = 1
                    i += 2
                    while i < n and depth:
                        if src[i] == "(":
                            depth += 1
                        elif src[i] == ")":
                            depth -= 1
                        elif src[i] == "\n":
                            line += 1
                        i += 1
                    continue
                i += 2          # any other escape
                continue
            if in_multiline_string:
                if src[i:i + 3] == '"""':
                    in_string = in_multiline_string = False
                    i += 3
                    continue
            elif c == '"':
                in_string = False
                i += 1
                continue
            i += 1
            continue

        # not in a string or comment
        if c == "/" and nxt == "/":
            in_line_comment = True
            i += 2
            continue
        if c == "/" and nxt == "*":
            block_depth = 1
            i += 2
            continue
        if src[i:i + 3] == '"""':
            in_string = in_multiline_string = True
            string_start = line
            i += 3
            continue
        if c == '"':
            in_string = True
            string_start = line
            i += 1
            continue
        if c in "([{":
            stack.append((c, line))
        elif c in ")]}":
            if not stack:
                problems.append((path, line, "closing '%s' with nothing open" % c))
            elif stack[-1][0] != PAIRS[c]:
                op, ol = stack.pop()
                problems.append((path, line,
                                 "closing '%s' does not match '%s' opened on line %d" % (c, op, ol)))
            else:
                stack.pop()
        i += 1

    if in_string:
        problems.append((path, string_start, "string literal never closed"))
    if block_depth:
        problems.append((path, line, "block comment never closed"))
    for op, ol in stack:
        problems.append((path, ol, "'%s' opened here and never closed" % op))
    return src


# ── one module, one namespace ───────────────────────────────────────────────
# Every file in a target shares ONE top-level namespace, so a clash is invisible file by file and
# only the compiler sees it. That is how SHOWUP-216 broke the first Mac build: LocationFixReader.swift
# declared `openAppSettings()` beside PhotoPicker.swift's identical one, and two read-only reviews of
# the diff called it clean because the twin was in a file the diff never touched (CI on 0028e13).
#
# Functions are keyed by their whole signature -- labels, parameter types and return type, defaults
# dropped -- because Swift overloads on all three (`downscaledUploadJPEG(from: Data)` and
# `(from: UIImage)` are legal). Types and constants are keyed by name. `private` and `fileprivate`
# are file-scoped and cannot clash. Declarations under different `#if` branches are taken as
# exclusive; an unconditional one collides with everything.
DECL = re.compile(
    r"^(?:@[A-Za-z_][\w.]*(?:\([^)\n]*\))?\s+)*"
    r"(?:(?:public|internal|package|open|nonisolated|final|indirect)\s+)*"
    r"(func|struct|enum|class|actor|protocol|typealias|let|var)\s+"
    r"([A-Za-z_][A-Za-z0-9_]*|`[^`]+`)"
)


def _balanced(src, i, open_c, close_c):
    """The text from src[i] (an `open_c`) to its matching `close_c`, inclusive."""
    depth = 0
    for j in range(i, len(src)):
        if src[j] == open_c:
            depth += 1
        elif src[j] == close_c:
            depth -= 1
            if depth == 0:
                return src[i:j + 1]
    return src[i:]


def _top_level_commas(text):
    parts, depth, cur = [], 0, ""
    for ch in text:
        if ch in "([<{":
            depth += 1
        elif ch in ")]>}":
            depth -= 1
        if ch == "," and depth == 0:
            parts.append(cur)
            cur = ""
        else:
            cur += ch
    return parts + [cur]


def _func_key(name, src, end):
    """name(label type, ...) -> return, whitespace-normalised and defaults removed."""
    k = end
    if k < len(src) and src[k] == "<":
        k += len(_balanced(src, k, "<", ">"))
    p = src.find("(", k)
    if p < 0:
        return name
    params = _balanced(src, p, "(", ")")
    cleaned = []
    for part in _top_level_commas(params[1:-1]):
        part = part.split("=", 1)[0]
        cleaned.append(" ".join(part.split()))
    rest = src[p + len(params):]
    stop = min([x for x in (rest.find("{"), rest.find(chr(10) + chr(10)), rest.find(" where ")) if x >= 0] or [len(rest)])
    ret = " ".join(rest[:stop].split())
    return "%s(%s) %s" % (name, ", ".join(cleaned), ret)


def duplicate_declarations(files):
    """files: {display name: source}. Returns [(name, line, message)] for every second declaration."""
    seen = {}      # key -> [(name, line, conditions)]
    found = []
    for fname, src in sorted(files.items()):
        conds = []
        offset = 0
        for lineno, ln in enumerate(src.split(chr(10)), 1):
            t = ln.strip()
            if t.startswith("#if "):
                conds.append(t[4:].strip())
            elif t.startswith("#elseif "):
                if conds:
                    conds[-1] = "elseif " + t[8:].strip() + " after " + conds[-1]
            elif t == "#else" or t.startswith("#else "):
                if conds:
                    conds[-1] = "!(" + conds[-1] + ")"
            elif t.startswith("#endif"):
                if conds:
                    conds.pop()
            m = DECL.match(ln)
            if m:
                kind, name = m.group(1), m.group(2)
                key = _func_key(name, src, offset + m.end()) if kind == "func" else "type-or-value " + name
                here = tuple(conds)
                for other_f, other_l, other_c in seen.get(key, []):
                    if not here or not other_c or here == other_c:
                        found.append((fname, lineno, "`%s %s` is already declared at %s:%d -- one module, "
                                                     "one namespace" % (kind, name, other_f, other_l)))
                        break
                seen.setdefault(key, []).append((fname, lineno, here))
            offset += len(ln) + 1
    return found


def _self_test():
    """The duplicate check must find the clash that broke the build, and pass what Swift allows."""
    clash = {"LocationFixReader.swift": "/// doc\n@MainActor\nfunc openAppSettings() {\n}\n",
             "PhotoPicker.swift": "@MainActor\nfunc openAppSettings() {\n    guard true else { return }\n}\n"}
    assert duplicate_declarations(clash), "self-test: the openAppSettings clash was not found"
    assert duplicate_declarations({"A.swift": "struct Card: View {\n}\n", "B.swift": "struct Card {\n}\n"}), \
        "self-test: a type declared twice was not found"
    assert duplicate_declarations({"A.swift": "func f(x: Int = 1) {}\n", "B.swift": "func f(x: Int) {}\n"}), \
        "self-test: a default value hid a clash"
    legal = {"A.swift": "func down(from data: Data) -> Data? {\n}\nfunc down(from image: UIImage) -> Data? {\n}\n",
             "B.swift": "func pick() -> Int { 0 }\n", "C.swift": "func pick() -> String { \"\" }\n",
             "D.swift": "#if DEBUG\nfunc demo() {}\n#endif\n", "E.swift": "#if !DEBUG\nfunc demo() {}\n#endif\n",
             "F.swift": "#if DEBUG\nfunc both() {}\n#else\nfunc both() {}\n#endif\n",
             "G.swift": "private func local() {}\n", "H.swift": "fileprivate func local() {}\n",
             "I.swift": "extension X {\n    func member() {}\n}\n", "J.swift": "extension Y {\n    func member() {}\n}\n"}
    wrong = duplicate_declarations(legal)
    assert not wrong, "self-test: legal Swift reported as a clash: %r" % (wrong,)


_self_test()


def module_sources(folder):
    out = {}
    for name in sorted(os.listdir(folder)):
        if name.endswith(".swift"):
            out[name] = io.open(os.path.join(folder, name), encoding="utf-8").read()
    return out


# ── run ─────────────────────────────────────────────────────────────────────
print("Structural check of the Swift sources")
print("  NOT a compiler — see the note at the top of this file.")
print()

for name in sorted(os.listdir(SRC)):
    if not name.endswith(".swift"):
        continue
    path = os.path.join(SRC, name)
    src = scan(path)
    checked += 1

    # every View needs a body
    for i, ln in enumerate(src.split(chr(10)), 1):
        t = ln.strip()
        # `": View" in t` was the test here, and ": View" is a PREFIX of ": ViewModifier" --
        # so every ViewModifier was reported as a View with no `var body`, which is correct for a
        # View and wrong for a modifier: ViewModifier's requirement is `func body(content:)`.
        # Caught the day FieldChrome was written. Conformances are matched as whole names now.
        if t.startswith("struct ") and "{" in t and ":" in t:
            conformances = [
                c.strip() for c in t.split(":", 1)[1].split("{")[0].split(",")
            ]
            if "View" in conformances:
                after = src.split(ln, 1)[1]
                head = after[:after.find(chr(10) + "}")] if (chr(10) + "}") in after else after
                if "var body" not in head:
                    problems.append((path, i, "a View with no `var body`"))

        # EVERY SCENE KEY IS SCOPED TO THE SESSION. A literal key outlives a session the server
        # ended, and brings the next person to sign in back to the last one's half-typed answers.
        # The epoch's own key is the one literal; see SceneKey in SessionEnded.swift.
        if t.startswith('@SceneStorage("') and not t.startswith('@SceneStorage("session.epoch")'):
            problems.append((path, i, "@SceneStorage with a literal key -- build it with "
                                      "SceneKey.scoped(_:epoch:) in the view's init"))

    print("  %-32s %4d lines" % (name, src.count(chr(10)) + 1))

# The app and its tests are two targets, so two namespaces.
for folder in (SRC, TESTS):
    if os.path.isdir(folder):
        for fname, lineno, msg in duplicate_declarations(module_sources(folder)):
            problems.append((os.path.join(folder, fname), lineno, msg))

print()
if problems:
    print("FOUND %d structural problem(s):" % len(problems))
    for path, line, msg in problems:
        print("  %s:%d  %s" % (os.path.basename(path), line, msg))
    sys.exit(1)

print("%d files: brackets, parens, braces, string literals and interpolation all balance." % checked)
print("No top-level name is declared twice in the app or the test target.")
print()
print("What this does NOT tell you:")
print("  · whether the SwiftUI APIs are used correctly")
print("  · whether the types line up")
print("  · whether it renders as intended")
print("Only Xcode on a Mac can answer those.")
