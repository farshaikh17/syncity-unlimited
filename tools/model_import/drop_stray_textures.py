#!/usr/bin/env python3
"""Loading the project makes Godot write texture copies beside older models too. Those are not part of this import:
this takes them back out of the commit. The files stay on disk, because the imported models in this copy point at
them and the tests could not load those models without them. Run after "git add".

    drop_stray_textures.py <repo> <ids.txt> <changed.txt>
"""
import os
import re
import subprocess
import sys

TEXTURE = re.compile(r"^(.+?)_(?:near|mid|far)_.*\.(?:png|jpe?g)(?:\.import)?$")

repo = sys.argv[1]
wanted = set(open(sys.argv[2]).read().split())
for line in open(sys.argv[3]).read().split("\n"):
    if line.strip():
        wanted.add(re.sub(r"_(near|mid|far)\.glb$", "", os.path.basename(line.strip())))
new = subprocess.run(["git", "-C", repo, "diff", "--cached", "--no-renames", "--name-only", "-z", "--diff-filter=A", "--", "assets/models/owner"],
                     capture_output=True, text=True, check=True).stdout.split("\0")
stray = []
for rel in new:
    match = TEXTURE.match(os.path.basename(rel))
    # <id>_anim belongs to <id>.
    if match and match.group(1) not in wanted and re.sub(r"_anim$", "", match.group(1)) not in wanted:
        stray.append(rel)
for i in range(0, len(stray), 500):
    subprocess.run(["git", "-C", repo, "reset", "-q", "--"] + stray[i:i + 500], check=True)
print("Left out %d texture copies of older models" % len(stray))
