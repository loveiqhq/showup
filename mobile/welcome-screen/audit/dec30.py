"""Philipp's copy of 30 Dec 2026 and 2 Jan 2027: the ticket files keep their first wording, this puts the newer one over it.

Reads the tables in design_handoff_showup/date/tickets/ (2026-12-30-copy-and-additions.md, 2027-01-02-copy-and-addendum-2.md); `latest(text)` swaps each `was`
for its `now`. A checker that reads a ticket's copy passes the text through it, so a `was` left in an app fails there.
"""
import io
import os
import re

TICKETS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "design_handoff_showup", "date", "tickets")
PAIRS = []
for name, rows in (("2026-12-30-copy-and-additions.md", 5), ("2027-01-02-copy-and-addendum-2.md", 7)):
    with io.open(os.path.join(TICKETS, name), encoding="utf-8") as f:
        found = re.findall(r"^\| SHOWUP-\d+ \| `([^`]+)` \| `([^`]+)` \|$", f.read(), re.M)
    assert len(found) == rows, "%s changed shape: %d rows" % (name, len(found))
    PAIRS += found


def latest(text):
    for was, now in PAIRS:
        for curl in (lambda s: s, lambda s: s.replace("'", "\u2019")):
            text = text.replace(curl(was), curl(now))
    return text
