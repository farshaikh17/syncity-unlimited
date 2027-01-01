#!/usr/bin/env python3
"""Loading the project makes Godot write texture copies beside older models too. Those are not part of this import:
this removes the untracked .png/.jpg (and .import) files under assets/models/owner that belong to no new or changed model.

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
new = subprocess.run(["git", "-C", repo, "ls-files", "-z", "--others", "--exclude-standard", "--", "assets/models/owner"],
                     capture_output=True, text=True, check=True).stdout.split("\0")
dropped = 0
for rel in new:
    match = TEXTURE.match(os.path.basename(rel))
    # <id>_anim belongs to <id>.
    if match and match.group(1) not in wanted and re.sub(r"_anim$", "", match.group(1)) not in wanted:
        os.remove(os.path.join(repo, rel))
        dropped += 1
print("Left out %d texture copies of older models" % dropped)
