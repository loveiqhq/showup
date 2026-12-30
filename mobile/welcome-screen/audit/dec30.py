"""Philipp's copy of 30 Dec 2026: the ticket files keep their first wording, this puts the newer one over it.

Reads the table in design_handoff_showup/date/tickets/2026-12-30-copy-and-additions.md; `latest(text)` swaps each `was`
for its `now`. A checker that reads a ticket's copy passes the text through it, so a `was` left in an app fails there.
"""
import io
import os
import re

NOTE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "design_handoff_showup", "date", "tickets",
                    "2026-12-30-copy-and-additions.md")
with io.open(NOTE, encoding="utf-8") as f:
    PAIRS = re.findall(r"^\| SHOWUP-\d+ \| `([^`]+)` \| `([^`]+)` \|$", f.read(), re.M)
assert len(PAIRS) == 5, "the 30 Dec table changed shape: %d rows" % len(PAIRS)


def latest(text):
    for was, now in PAIRS:
        for curl in (lambda s: s, lambda s: s.replace("'", "\u2019")):
            text = text.replace(curl(was), curl(now))
    return text
