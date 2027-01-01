#!/usr/bin/env python3
"""Textures of 512 px and up that the import added are set to BC7 (better looking on the graphics card).
Only files git does not track yet are touched, so nothing already in the game changes."""
import os
import struct
import subprocess
import sys


def size_of(path):
    """(width, height) of a PNG or JPEG, or (0, 0)."""
    with open(path, "rb") as fh:
        data = fh.read()
    if data[12:16] == b"IHDR":
        return struct.unpack(">II", data[16:24])
    i = 2
    while data[:2] == b"\xff\xd8" and i + 9 < len(data) and data[i] == 0xFF:
        marker = data[i + 1]
        if 0xC0 <= marker <= 0xCF and marker not in (0xC4, 0xC8, 0xCC):
            h, w = struct.unpack(">HH", data[i + 5:i + 9])
            return w, h
        i += 2 + struct.unpack(">H", data[i + 2:i + 4])[0]
    return 0, 0


repo = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
new = subprocess.run(["git", "-C", repo, "ls-files", "--others", "--exclude-standard", "--", "assets/models/owner"],
                     capture_output=True, text=True, check=True).stdout.split("\n")
done = 0
for rel in new:
    if not rel.endswith((".png.import", ".jpg.import")):
        continue
    if max(size_of(os.path.join(repo, rel[: -len(".import")]))) < 512:
        continue
    path = os.path.join(repo, rel)
    text = open(path, encoding="utf-8").read()
    if "compress/high_quality=false" in text:
        text = text.replace("compress/high_quality=false", "compress/high_quality=true").replace("compress/mode=0", "compress/mode=2")
        open(path, "w", encoding="utf-8").write(text)
        done += 1
print("BC7 set on %d new textures" % done)
