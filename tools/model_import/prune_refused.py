#!/usr/bin/env python3
"""Takes out the models that Godot's check refused, so a broken file never reaches the game.

    godot --headless --path . --script res://tools/check_models.gd > check.txt
    python3 tools/model_import/prune_refused.py --repo . --check check.txt

Reads the "REFUSED  <text>" lines, finds the model id each is about, and for every model the import added (it is in
data/imported/*.json, or it has a description file) removes its files and entries and lists it in the report under "Left out".
"""
import argparse
import hashlib
import json
import os
import re
import subprocess
import sys

OWNER = os.path.join("assets", "models", "owner")


def remember(repo, model_id, path):
    """Notes the refused file, so the import does not try the same one every run."""
    if not os.path.exists(path):
        return
    with open(path, "rb") as fh:
        data = fh.read()
    sha = hashlib.sha1(b"blob %d\0" % len(data) + data).hexdigest()
    with open(os.path.join(repo, "tools", "model_import", "refused.txt"), "a", encoding="utf-8") as fh:
        fh.write("%s %s\n" % (sha, model_id))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--repo", default=".")
    ap.add_argument("--check", required=True)
    ap.add_argument("--report", default=os.path.join("docs", "MODEL-IMPORT-REPORT.md"))
    ap.add_argument("--only", default="", help="a file listing the ids the import just added; others are never removed")
    ap.add_argument("--changed", default="", help="paths the import replaced or added as moving versions; a refused one is put back")
    ap.add_argument("--cards", action="store_true", help="also take out newly added buildings that got no card picture")
    args = ap.parse_args()
    repo = os.path.abspath(args.repo)
    refused = {}
    for line in open(args.check, encoding="utf-8", errors="replace"):
        m = re.match(r"REFUSED\s+(.*)", line.strip())
        if not m:
            continue
        text = m.group(1)
        m2 = re.match(r"(?:res://)?(?:.*/)?([^/:\s]+?)(?:\.model\.json)?:\s+(.*)", text)
        if m2:
            refused[m2.group(1)] = m2.group(2)
    only = set(open(args.only).read().split()) if args.only else None
    changed = open(args.changed).read().split() if args.changed and os.path.exists(args.changed) else []
    removed = []
    restored = []
    imp = {k: os.path.join(repo, "data", "imported", k + ".json") for k in ("services", "utilities")}
    defs = {k: (json.load(open(p)) if os.path.exists(p) else {}) for k, p in imp.items()}
    if args.cards and only is not None:
        for kind in defs:
            for did, d in defs[kind].items():
                if did in only and not os.path.exists(os.path.join(repo, "assets", "cards", did + ".png")):
                    refused.setdefault(str(d.get("model", did)), "no build-menu picture could be drawn for it")
    for mid, why in sorted(refused.items()):
        # A repaired or moving version that does not load: put the old files back, remove the new ones.
        mine = [p for p in changed if re.match(re.escape(mid) + r"(_anim)?_(near|mid|far)\.glb$", os.path.basename(p))]
        for path in mine:
            if path.endswith("_near.glb"):
                remember(repo, os.path.basename(path)[: -len("_near.glb")], os.path.join(repo, path))
            if subprocess.run(["git", "-C", repo, "cat-file", "-e", "HEAD:" + path], capture_output=True).returncode == 0:
                subprocess.run(["git", "-C", repo, "checkout", "-q", "HEAD", "--", path], check=True)
            else:
                for extra in (path, path + ".import"):
                    if os.path.exists(os.path.join(repo, extra)):
                        os.remove(os.path.join(repo, extra))
        if mine:
            restored.append((mid, why))
        if only is not None and mid not in only:
            continue
        found = False
        for kind in defs:
            for did in [d for d, v in defs[kind].items() if v.get("model") == mid or d == mid]:
                del defs[kind][did]
                found = True
        for dp, _dn, files in os.walk(os.path.join(repo, OWNER)):
            if mid + "_near.glb" in files:
                remember(repo, mid, os.path.join(dp, mid + "_near.glb"))
            for f in files:
                if f.startswith(mid + "_") or f == mid + ".model.json":
                    if re.match(re.escape(mid) + r"(_(near|mid|far)\.glb(\.import)?|\.model\.json|_(near|mid|far)_.*)$", f):
                        os.remove(os.path.join(dp, f))
                        found = True
        if found:
            removed.append((mid, why))
    for kind, path in imp.items():
        with open(path, "w", encoding="utf-8") as f:
            f.write("{\n")
            items = list(defs[kind].items())
            for i, (k, v) in enumerate(items):
                f.write("  %s: %s%s\n" % (json.dumps(k), json.dumps(v), "," if i < len(items) - 1 else ""))
            f.write("}\n")
    rp = os.path.join(repo, args.report)
    if removed and os.path.exists(rp):
        with open(rp, "a", encoding="utf-8") as f:
            f.write("\n## Taken out after Godot's check (%d)\n" % len(removed))
            for mid, why in removed:
                f.write("- `%s`: Godot refused it: %s\n" % (mid, why))
    if restored and os.path.exists(rp):
        with open(rp, "a", encoding="utf-8") as f:
            f.write("\n## New version refused, old one kept (%d)\n" % len(restored))
            for mid, why in restored:
                f.write("- `%s`: %s\n" % (mid, why))
    for mid, why in removed:
        print("removed", mid, "-", why)
    return 0


if __name__ == "__main__":
    sys.exit(main())
