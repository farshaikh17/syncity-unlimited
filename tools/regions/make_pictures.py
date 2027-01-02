"""Draws the small pictures of the region chooser from the real height data (assets/maps/*.bin).
python3 tools/regions/make_pictures.py   (needs numpy and Pillow)"""
import struct, zlib, sys
import numpy as np
from PIL import Image

IDS = {"mumbai": "mumbai", "mountain_valley": "mountain_valley", "island_chain": "island_chain",
       "desert_river": "desert_river", "northern_lakes": "northern_lakes", "tropical_delta": "tropical_delta",
       "high_plateau": "high_plateau"}
LAND = {"mumbai": (118, 150, 84), "mountain_valley": (96, 132, 86), "island_chain": (104, 150, 88), "desert_river": (214, 184, 120),
        "northern_lakes": (82, 118, 92), "tropical_delta": (96, 158, 72), "high_plateau": (150, 150, 96)}


def load(path):
    d = open(path, "rb").read()
    w, h = struct.unpack("<II", d[4:12])
    body = zlib.decompress(d[36:])
    a = np.frombuffer(body[: (w + 1) * (h + 1) * 2], dtype="<i2").reshape(h + 1, w + 1).astype(np.int64)
    return np.cumsum(a, axis=1) * 0.01


def main():
    for rid, data in IDS.items():
        z = load("assets/maps/%s.bin" % data)
        hgt, wid = z.shape
        side = max(hgt, wid)
        py, px = (side - hgt) // 2, (side - wid) // 2
        canvas = np.pad(z, ((py, side - hgt - py), (px, side - wid - px)), mode="reflect")
        img = Image.fromarray(canvas.astype(np.float32), mode="F").resize((256, 256), Image.BILINEAR)
        z2 = np.asarray(img)
        gy, gx = np.gradient(z2)
        shade = np.clip(0.75 + (-gx * 0.6 - gy * 0.8) * 0.25 / max(1.0, np.percentile(np.abs(z2), 90) / 12.0), 0.45, 1.2)
        rgb = np.zeros((256, 256, 3))
        base = np.array(LAND[rid], dtype=float)
        hi = np.clip(z2 / max(1.0, np.percentile(z2, 98)), 0, 1)[..., None]
        land = base * (1 - 0.35 * hi) + np.array([230, 230, 225]) * 0.35 * hi * (rid in ("mountain_valley", "high_plateau"))
        rgb[:] = land * shade[..., None]
        sea = z2 < 0
        rgb[sea] = (46, 98, 142)
        Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8)).save("assets/regions/%s.png" % rid, optimize=True)
    im = Image.open("docs/design/region-map/approved-map-1-sea-west.jpg").convert("RGB")
    s = min(im.size) // 2
    im = im.crop((im.width - s - 20, 20, im.width - 20, s + 20)).resize((256, 256), Image.LANCZOS)
    im.save("assets/regions/random.png", optimize=True)


main()
