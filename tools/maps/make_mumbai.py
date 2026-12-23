#!/usr/bin/env python3
"""Builds assets/maps/mumbai.bin, the land of the Mumbai map, from the Copernicus DEM GLO-30 (free, also for sale, with the notice in
assets/CREDITS.md). Needs numpy and Pillow. Usage: make_mumbai.py <folder with the tiles>
The folder holds <t>_dem.tif and <t>_wbm.tif for t = N18_00_E072, N19_00_E072, N18_00_E073, N19_00_E073, from
https://copernicus-dem-30m.s3.amazonaws.com/Copernicus_DSM_COG_10_<t>_00_DEM/ (the WBM file is in AUXFILES/)."""
import os, sys, zlib, struct
import numpy as np
from PIL import Image

LAT_S, LAT_N, LON_W, LON_E = 18.885, 19.300, 72.765, 72.995   # the whole of Salsette and the old island city
W, H = 512, 960          # tiles of the playable map
STEP = 4                 # outside the map one height every STEP tiles
PAD_X, PAD_Y = W, H      # the land around the map goes this far out
HEIGHT_SCALE = 6.0       # as the map is about 1:6 across, heights are 1:6 too
SUB = 4                  # samples across one tile


def load(folder, kind):
    """One picture of the four tiles, rows from north to south, 3600 pixels to a degree."""
    rows = []
    for lat in (19, 18):
        cells = []
        for lon in (72, 73):
            im = Image.open(os.path.join(folder, f"N{lat}_00_E0{lon}_{kind}.tif"))
            if im.size != (3600, 3600):
                im = im.resize((3600, 3600), Image.NEAREST if kind == "wbm" else Image.BILINEAR)
            cells.append(np.array(im))
        rows.append(np.concatenate(cells, axis=1))
    return np.concatenate(rows, axis=0)


def main(folder):
    dem, wbm = load(folder, "dem").astype(np.float32), load(folder, "wbm")
    dlon, dlat = (LON_E - LON_W) / W, (LAT_N - LAT_S) / H
    nx, ny = W + 2 * PAD_X, H + 2 * PAD_Y
    lon = LON_W + (np.arange(nx * SUB) + 0.5) / SUB * dlon - PAD_X * dlon
    lat = LAT_N - (np.arange(ny * SUB) + 0.5) / SUB * dlat + PAD_Y * dlat
    col = np.clip(((lon - 72.0) * 3600).astype(int), 0, 7199)
    row = np.clip(((20.0 - lat) * 3600).astype(int), 0, 7199)
    water, ground, rivers = (np.empty((ny, nx), np.float32) for _ in range(3))
    for ty in range(ny):
        r = row[ty * SUB:(ty + 1) * SUB]
        w = wbm[np.ix_(r, col)].reshape(SUB, nx, SUB)
        water[ty] = (w > 0).mean(axis=(0, 2))
        rivers[ty] = (w == 3).mean(axis=(0, 2))
        d = dem[np.ix_(r, col)].reshape(SUB, nx, SUB)
        # The model shows roofs and tree tops too: the lower half of each tile is closer to the ground.
        ground[ty] = np.percentile(d, 35, axis=(0, 2))
    # A creek narrower than a tile must not break up: rivers count as water from a quarter of a tile.
    wet = (water >= 0.5) | (rivers >= 0.22)
    metres = np.clip(ground / HEIGHT_SCALE, 1.9, 110.0)   # lower land would be drawn as beach

    def pad(a, mode="edge"):
        return np.pad(a, 1, mode=mode)

    # Corner heights from the four tiles around each corner, so that exactly the water tiles come out below sea level.
    pw, ph = pad(wet), pad(metres)
    around = [(slice(0, -1), slice(0, -1)), (slice(0, -1), slice(1, None)), (slice(1, None), slice(0, -1)), (slice(1, None), slice(1, None))]
    n = sum(pw[a].astype(np.int8) for a in around)
    land_sum = sum(np.where(pw[a], 0.0, ph[a]) for a in around)
    land_h = land_sum / np.maximum(1, 4 - n)
    # Deeper further from the shore.
    far = wet.copy()
    depth = np.zeros(wet.shape, np.float32)
    for _ in range(14):
        p = pad(far)
        far = far & p[:-2, 1:-1] & p[2:, 1:-1] & p[1:-1, :-2] & p[1:-1, 2:]
        depth += far
    deep = pad(depth)
    deep_c = sum(deep[a] for a in around) / 4.0
    corners = np.select([n == 0, n == 1, n == 2, n == 3], [land_h, 0.4, -0.6, -1.6], -(2.6 + deep_c * 0.4)).astype(np.float32)

    # Inside the map: every corner. Around it: every STEP-th corner of the whole area.
    inner = corners[PAD_Y:PAD_Y + H + 1, PAD_X:PAD_X + W + 1]
    outer = corners[::STEP, ::STEP]
    pack = lambda a: np.round(a * 100).astype("<i2")

    def deltas(a):  # neighbours are much alike, so their differences pack far smaller
        v = pack(a)
        d = v.copy()
        d[:, 1:] -= v[:, :-1]
        return d.tobytes()

    body = deltas(inner) + deltas(outer)
    head = struct.pack("<4sIIIIIII", b"SCMP", W, H, STEP, PAD_X, PAD_Y, outer.shape[1], outer.shape[0])
    out = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "maps", "mumbai.bin")
    with open(out, "wb") as f:
        f.write(head + struct.pack("<I", len(body)) + zlib.compress(body, 9))
    tiles_wet = (inner[:-1, :-1] + inner[1:, :-1] + inner[:-1, 1:] + inner[1:, 1:]) / 4 < 0
    print("bytes", os.path.getsize(out), "water share", tiles_wet.mean().round(2), "highest", inner.max())


main(sys.argv[1])
