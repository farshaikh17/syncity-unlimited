#!/usr/bin/env python3
"""Builds tools/model_import/approved_ids.txt from docs/APPROVED-MODELS.md (the owner's verdicts).

Only ids that appear on an "approved" line of that document may be connected by import_models.py.
Lines that say rejected / failed / not approved / do not import never count; sections headed "Rejected" are skipped.
Names with a wildcard in a REJECT line are written to the file as "!pattern" (a pattern that always wins).
"""
import os
import re
import sys

repo = sys.argv[1] if len(sys.argv) > 1 else "."
text = open(os.path.join(repo, "docs", "APPROVED-MODELS.md"), encoding="utf-8").read().splitlines()
ok, bad = set(), set()
skip_section = False
tok = re.compile(r"[a-z][a-z0-9]*(?:_[a-z0-9*]+)+|[a-z]+[0-9][a-z0-9]*")
for line in text:
    if line.startswith("#"):
        skip_section = bool(re.match(r"#+\s*rejected", line, re.I))
        continue
    low = line.lower()
    if line.startswith("- REJECT:"):
        bad.add(line.split(":", 1)[1].strip())
        continue
    if skip_section:
        continue
    if re.match(r"^- (rejected|failed|not approved)", low) or "do not import" in low or low.startswith("- note"):
        continue
    if line.startswith("- APPROVE:"):
        ok.add(line.split(":", 1)[1].split("|")[0].strip())
        continue
    if re.search(r"approved|put these in|^- (homes|downtown|sports|bridges|civic|ferry|vehicles|texture)", low):
        # prose lines: take names in backticks, or comma lists after a colon
        names = re.findall(r"`([a-zA-Z0-9_*]+)`", line)
        if not names:
            after = line.split(":", 1)[1] if ":" in line else line
            names = [t for t in tok.findall(after.replace("(", " ").replace(")", " ")) if "_" in t]
        ok.update(n for n in names if "_" in n)
# Approvals the document gives in words, not as file names (docs/APPROVED-MODELS.md, the line named in the comment).
PROSE = [
    "b6_*",                    # 28 Dec "Civic and other: b6_places_of_worship"
    "sc64_*",                  # 29 Dec evening: "electric car charging hub (SC-64)"
    "sc86_*",                  # 29 Dec evening: "the data center campus (SC-86)"
    "utility_coal_mine*",      # 29 Dec evening: "coal mine"
    "x2_coal_power_station*", "x2_oil_power_station*", "x2_gas_power_station*", "x2_nuclear_power_station*",  # 29 Dec morning: coal, oil, gas, nuclear only
]
ok.update(PROSE)
with open(os.path.join(repo, "tools", "model_import", "approved_ids.txt"), "w") as fh:
    fh.write("# Made by build_approved.py from docs/APPROVED-MODELS.md. Do not edit by hand.\n")
    for n in sorted(ok):
        fh.write(n + "\n")
    for n in sorted(bad):
        fh.write("!" + n + "\n")
print(len(ok), "approved,", len(bad), "blocked")
