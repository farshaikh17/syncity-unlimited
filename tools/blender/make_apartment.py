"""Builds apartment blocks in Blender and saves them as .glb files for the game.

Run:  python tools/blender/make_apartment.py <out folder>      (needs `pip install bpy`)
  or  blender --background --python tools/blender/make_apartment.py -- <out folder>

One entry in STYLES is one building. Everything is original geometry made here
(CC0 1.0); the surface textures are added in the game from assets/textures/.

Each vertex carries what game/shaders/blender_apartment.gdshader reads:
  colour rgb = base colour (sRGB), colour a = material kind,
  UV = position inside a window pane, UV2 = (baked corner shade, random seed).

Coordinates below are the game's: +Y up, the street side is +Z.
"""

import math
import random
import sys

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

PLASTER, BRICK, STONE, ROOF, GLASS, PLANT, TRIM = 0.0, 0.18, 0.35, 0.50, 0.65, 0.80, 0.92

STYLES = {
    "buff": dict(wall="#b49a70", base="#97928a", trim="#d4cfc2", frame="#e4e1d8", metal="#35373a",
                 upper="#c9c4b8", floors=10, bays=5, balconies=(1, 3), seed=1),
    "red": dict(wall="#8d4d3a", base="#a39c8e", trim="#cfc8b8", frame="#d9d6cc", metal="#2c2f31",
                upper="#54575a", floors=7, bays=5, balconies=(0, 4), seed=2),
    "white": dict(wall="#c9c4b7", base="#6e6b66", trim="#d8d5cc", frame="#3b3e41", metal="#43474a",
                  upper="#8a8d8f", floors=8, bays=5, balconies=(1, 2, 3), seed=3, render=True),
    "brown": dict(wall="#75503c", base="#b0a793", trim="#c6bda8", frame="#e0ddd2", metal="#313335",
                  upper="#b6ad9b", floors=5, bays=4, balconies=(2,), seed=4),
}
WIDTH, DEPTH, GROUND_H, FLOOR_H = 19.2, 17.0, 4.2, 3.1


def rgb(value):
    return tuple(int(value[i:i + 2], 16) / 255.0 for i in (1, 3, 5))


def shade(colour, factor):
    return tuple(min(1.0, c * factor) for c in colour)


LITE = False  # the version for the middle distance: thin parts and shrubs left out or coarse


class Mesh:
    def __init__(self):
        self.tris = []  # (points, colour, kind, uvs, seed)

    def quad(self, a, b, c, d, out, colour, kind, seed=0.5, cut=0.0, uvs=None):
        """A four-sided face a-b-c-d that looks towards `out`. `cut` adds rows of
        vertices that far inside each edge, so that corner shade has somewhere to live."""
        a, b, c, d, out = map(Vector, (a, b, c, d, out))
        if uvs is None:
            uvs = [(0, 0), (1, 0), (1, 1), (0, 1)]
        if (b - a).cross(c - a).dot(out) < 0:
            b, d = d, b
            uvs = [uvs[0], uvs[3], uvs[2], uvs[1]]

        def steps(length):
            if LITE or cut <= 0 or length <= cut * 2.5:
                return [0.0, 1.0]
            inner = cut / length
            return [0.0, inner, 1.0 - inner, 1.0]

        width, height = (b - a).length, (d - a).length
        us = steps(width) if width >= height else [0.0, 1.0]
        vs = steps(height) if height > width else [0.0, 1.0]

        def at(u, v):
            return a.lerp(b, u).lerp(d.lerp(c, u), v)

        def uv(u, v):
            low = Vector(uvs[0]).lerp(Vector(uvs[1]), u)
            high = Vector(uvs[3]).lerp(Vector(uvs[2]), u)
            return tuple(low.lerp(high, v))

        for i in range(len(us) - 1):
            for j in range(len(vs) - 1):
                corner = [(us[i], vs[j]), (us[i + 1], vs[j]), (us[i + 1], vs[j + 1]), (us[i], vs[j + 1])]
                for t in ((0, 1, 2), (0, 2, 3)):
                    points = [at(*corner[k]) for k in t]
                    if (points[1] - points[0]).cross(points[2] - points[0]).length_squared > 1e-12:
                        self.tris.append((points, colour, kind, [uv(*corner[k]) for k in t], seed))

    def box(self, centre, size, colour, kind=TRIM, cut=0.0, seed=0.5, turn=None):
        cx, cy, cz = centre
        x, y, z = (s / 2 for s in size)

        def p(sx, sy, sz):
            point = Vector((cx + sx * x, cy + sy * y, cz + sz * z))
            return turn @ point if turn else point

        for axis in range(3):
            for sign in (-1, 1):
                other = [i for i in range(3) if i != axis]
                corners = []
                for s0, s1 in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                    v = [0, 0, 0]
                    v[axis], v[other[0]], v[other[1]] = sign, s0, s1
                    corners.append(p(*v))
                n = [0, 0, 0]
                n[axis] = sign
                out = turn.to_3x3() @ Vector(n) if turn else Vector(n)
                self.quad(*corners, out, colour, kind, seed, cut)

    def cylinder(self, centre, radius, height, colour, kind=TRIM, sides=10):
        cx, cy, cz = centre
        for i in range(sides):
            a0, a1 = math.tau * i / sides, math.tau * (i + 1) / sides
            p0 = (cx + math.cos(a0) * radius, cz + math.sin(a0) * radius)
            p1 = (cx + math.cos(a1) * radius, cz + math.sin(a1) * radius)
            out = (math.cos((a0 + a1) / 2), 0, math.sin((a0 + a1) / 2))
            low, high = cy - height / 2, cy + height / 2
            self.quad((p0[0], low, p0[1]), (p1[0], low, p1[1]), (p1[0], high, p1[1]), (p0[0], high, p0[1]),
                      out, colour, kind)
            self.quad((cx, high, cz), (p0[0], high, p0[1]), (p1[0], high, p1[1]), (cx, high, cz),
                      (0, 1, 0), colour, kind)

    def leaves(self, rng, centre, radius, count, colour, size=0.09):
        """A shrub or planter made of single leaves, so it has a ragged edge."""
        stride = 32 if LITE else 8
        size *= 3.0 if LITE else 1.75
        for index in range(count):
            while True:
                d = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1)))
                if 0.15 < d.length <= 1.0:
                    break
            p = Vector(centre) + Vector((d.x * radius[0], d.y * radius[1], d.z * radius[2]))
            u = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))).normalized()
            v = u.orthogonal().normalized()
            tone = shade(colour, rng.uniform(0.75, 1.25) * (1.0 + 0.25 * d.y))
            if index % stride:
                continue
            n = u.cross(v)
            for side in (n, -n):  # both faces
                self.quad(p - u * size, p - v * size * 0.55, p + u * size, p + v * size * 0.55,
                          side, tone, PLANT)


class Side:
    """One wall of the building: s runs along it, y up, d outwards from the face."""

    def __init__(self, index):
        self.width = WIDTH if index % 2 == 0 else DEPTH
        self.face = (DEPTH if index % 2 == 0 else WIDTH) / 2
        angle = index * math.pi / 2
        self.along = Vector((math.cos(angle), 0, -math.sin(angle)))
        self.out = Vector((math.sin(angle), 0, math.cos(angle)))

    def p(self, s, y, d=0.0):
        return self.along * s + self.out * (self.face + d) + Vector((0, y, 0))


def wall(m, side, s0, s1, y0, y1, d, colour, kind, cut=0.35):
    if s1 - s0 < 0.001 or y1 - y0 < 0.001:
        return
    m.quad(side.p(s0, y0, d), side.p(s1, y0, d), side.p(s1, y1, d), side.p(s0, y1, d),
           side.out, colour, kind, cut=cut)


def bar(m, side, s0, s1, y0, y1, d0, d1, colour, kind=TRIM):
    """A box fixed to a wall, from depth d0 to d1."""
    if LITE and min(s1 - s0, y1 - y0, d1 - d0) < 0.09:
        return
    centre = side.p((s0 + s1) / 2, (y0 + y1) / 2, (d0 + d1) / 2)
    along, out = s1 - s0, d1 - d0
    size = (abs(side.along.x) * along + abs(side.out.x) * out, y1 - y0,
            abs(side.along.z) * along + abs(side.out.z) * out)
    m.box(tuple(centre), size, colour, kind)


def reveal(m, side, s0, s1, y0, y1, depth, colour, kind):
    d = -depth
    m.quad(side.p(s0, y0), side.p(s0, y1), side.p(s0, y1, d), side.p(s0, y0, d), side.along, colour, kind)
    m.quad(side.p(s1, y0), side.p(s1, y1), side.p(s1, y1, d), side.p(s1, y0, d), -side.along, colour, kind)
    m.quad(side.p(s0, y0), side.p(s1, y0), side.p(s1, y0, d), side.p(s0, y0, d), (0, 1, 0), colour, kind)
    m.quad(side.p(s0, y1), side.p(s1, y1), side.p(s1, y1, d), side.p(s0, y1, d), (0, -1, 0), colour, kind)


def glazing(m, side, rng, s0, s1, y0, y1, depth, frame, leaves=2, transom=True):
    """Glass set `depth` behind the wall, with a real frame standing in front of it."""
    d = -depth
    seed = rng.random()
    m.quad(side.p(s0, y0, d), side.p(s1, y0, d), side.p(s1, y1, d), side.p(s0, y1, d),
           side.out, rgb("#59636b"), GLASS, seed=seed)
    f = 0.065
    # The reveal and sill have depth. Flat frame strips stand off the pane
    # without emitting hidden faces behind each slender window member.
    def strip(a, b, c, e):
        wall(m, side, a, b, c, e, d + 0.055, frame, TRIM, cut=0.0)

    for a, b, c, e in ((s0, s1, y0, y0 + f), (s0, s1, y1 - f, y1), (s0, s0 + f, y0 + f, y1 - f),
                       (s1 - f, s1, y0 + f, y1 - f)):
        strip(a, b, c, e)
    for i in range(1, leaves):
        x = s0 + (s1 - s0) * i / leaves
        strip(x - 0.035, x + 0.035, y0 + f, y1 - f)
    if transom and not LITE:
        y = y1 - (y1 - y0) * 0.28
        strip(s0 + f, s1 - f, y - 0.028, y + 0.028)


def balcony(m, side, rng, centre, floor_y, st, solid):
    s0, s1 = centre - 1.45, centre + 1.45
    bar(m, side, s0, s1, floor_y - 0.10, floor_y + 0.08, 0.0, 1.25, st["trim"], STONE)
    metal = st["metal"]
    if solid:
        bar(m, side, s0 + 0.05, s1 - 0.05, floor_y + 0.08, floor_y + 1.05, 1.15, 1.22, st["upper"], PLASTER)
    else:
        for i in range(int((s1 - s0 - 0.1) / 0.24) + 1):
            x = s0 + 0.05 + i * 0.24
            bar(m, side, x, x + 0.022, floor_y + 0.08, floor_y + 1.05, 1.19, 1.212, metal)
    bar(m, side, s0, s1, floor_y + 1.05, floor_y + 1.12, 1.15, 1.24, metal)
    for x in (s0, s1 - 0.04):
        bar(m, side, x, x + 0.04, floor_y + 1.05, floor_y + 1.11, 0.0, 1.2, metal)
        for k in range(1, 5):
            bar(m, side, x, x + 0.022, floor_y + 0.08, floor_y + 1.05, k * 0.24, k * 0.24 + 0.022, metal)
    # What people keep on a balcony: never the same twice.
    roll = rng.random()
    x = centre + rng.choice((-1, 1)) * rng.uniform(0.7, 1.05)
    if roll < 0.4:
        bar(m, side, x - 0.25, x + 0.25, floor_y + 0.08, floor_y + 0.42, 0.55, 0.95, rgb("#8a5b43"), STONE)
        m.leaves(rng, tuple(side.p(x, floor_y + 0.68, 0.75)), (0.3, 0.3, 0.3), 45, rgb("#4f6838"), 0.07)
    elif roll < 0.65:
        cloth = rng.choice(("#9d3f36", "#d8d4c6", "#3e5e83", "#b88a3a"))
        bar(m, side, x - 0.3, x + 0.3, floor_y + 0.55, floor_y + 1.14, 1.242, 1.262, rgb(cloth))
    elif roll < 0.85:
        bar(m, side, x - 0.35, x + 0.35, floor_y + 0.08, floor_y + 0.62, 0.15, 0.48, rgb("#c6c7c4"))


def facade(m, index, st, rng):
    side = Side(index)
    front, floors = index == 0, st["floors"]
    bays = st["bays"] if side.width > 18 else 4
    pier = 0.45
    step = (side.width - pier * 2) / bays
    wall_kind = PLASTER if st.get("render") else BRICK
    top = GROUND_H + (floors - 1) * FLOOR_H
    stair_bay = bays // 2
    # Plinth and corner piers.
    bar(m, side, -side.width / 2 - 0.06, side.width / 2 + 0.06, 0.0, 0.45, 0.0, 0.06, shade(st["base"], 0.62), STONE)
    for s0 in (-side.width / 2, side.width / 2 - pier):
        wall(m, side, s0, s0 + pier, 0.45, GROUND_H, 0.0, st["base"], STONE)
        wall(m, side, s0, s0 + pier, GROUND_H, top, 0.0, st["wall"], wall_kind)
    for floor in range(floors):
        y0 = 0.45 if floor == 0 else GROUND_H + (floor - 1) * FLOOR_H
        y1 = GROUND_H if floor == 0 else y0 + FLOOR_H
        last = floor == floors - 1  # the top floor changes material
        colour = st["base"] if floor == 0 else (st["upper"] if last else st["wall"])
        kind = STONE if floor == 0 else (PLASTER if last else wall_kind)
        if LITE:
            wall(m, side, -side.width / 2 + pier, side.width / 2 - pier, y0, y1, 0, colour, kind)
        for bay in range(bays):
            left = -side.width / 2 + pier + bay * step
            right, mid = left + step, left + step / 2
            entry = front and floor == 0 and bay == stair_bay
            stair = front and floor > 0 and bay == stair_bay
            has_balcony = floor > 0 and not last and bay in st["balconies"] and (front or index == 2)
            if floor == 0:
                half, sill, head, depth = step / 2 - 0.45, 0.95, 3.45, 0.30
                if entry:
                    half, sill, head, depth = 1.35, 0.46, 3.30, 0.75
            elif has_balcony:
                half, sill, head, depth = 1.0, y0 + 0.08, y1 - 0.55, 0.24
            elif stair:
                half, sill, head, depth = 0.55, y0 + 0.45, y1 - 0.25, 0.18
            else:
                half = 0.95 if (bay % 2 == 0 and front) else 0.72
                sill, head, depth = y0 + 0.90, y1 - 0.62, 0.22
            s0, s1 = mid - half, mid + half
            if LITE:
                m.quad(side.p(s0, sill, 0.015), side.p(s1, sill, 0.015), side.p(s1, head, 0.015),
                       side.p(s0, head, 0.015), side.out, rgb("#59636b"), GLASS, seed=rng.random())
                if has_balcony:
                    bar(m, side, mid - 1.45, mid + 1.45, y0 - 0.10, y0 + 0.08, 0, 1.25, st["trim"], STONE)
                    wall(m, side, mid - 1.45, mid + 1.45, y0 + 0.08, y0 + 1.02, 1.24, st["metal"], TRIM)
                continue
            wall(m, side, left, right, y0, sill, 0.0, colour, kind)
            wall(m, side, left, right, head, y1, 0.0, colour, kind)
            wall(m, side, left, s0, sill, head, 0.0, colour, kind)
            wall(m, side, s1, right, sill, head, 0.0, colour, kind)
            reveal(m, side, s0, s1, sill, head, depth, st["trim"] if floor == 0 else colour, kind)
            if entry:
                for left_jamb, right_jamb in ((s0, s0 + 0.1), (s1 - 0.1, s1)):
                    bar(m, side, left_jamb, right_jamb, sill, head, -depth, -depth + 0.10, st["metal"])
                glazing(m, side, rng, s0 + 0.1, s1 - 0.1, sill, head, depth, st["metal"], leaves=3, transom=True)
                for x in (mid - 0.22, mid + 0.14):  # door handles
                    bar(m, side, x, x + 0.06, sill + 0.95, sill + 1.55, -depth + 0.07, -depth + 0.13, rgb("#c9b27a"))
            else:
                glazing(m, side, rng, s0, s1, sill, head, depth, st["frame"],
                        leaves=3 if half > 0.9 else 2, transom=not stair)
            if floor == 0 and not entry:
                bar(m, side, s0 - 0.1, s1 + 0.1, sill - 0.12, sill, 0.0, 0.12, st["trim"], STONE)
            elif not has_balcony and floor > 0:
                bar(m, side, s0 - 0.09, s1 + 0.09, sill - 0.10, sill, -0.02, 0.11, st["trim"], STONE)
                bar(m, side, s0 - 0.12, s1 + 0.12, head, head + 0.20, 0.0, 0.04, st["trim"], STONE)
                if not front and not stair and rng.random() < 0.12:  # air conditioner
                    bar(m, side, s0, s0 + 0.8, sill - 0.75, sill - 0.2, 0.0, 0.32, rgb("#bfc1bd"))
                    bar(m, side, s0 + 0.1, s0 + 0.7, sill - 0.68, sill - 0.27, 0.32, 0.33, rgb("#4a4d4e"))
            if has_balcony:
                balcony(m, side, rng, mid, y0, st, solid=st.get("render", False))
    # Stone courses that step out of the face, and a cornice under the top floor.
    w = side.width / 2
    bar(m, side, -w - 0.14, w + 0.14, GROUND_H - 0.18, GROUND_H + 0.14, 0.0, 0.14, st["trim"], STONE)
    for k, (h, out) in enumerate(((0.10, 0.12), (0.12, 0.22), (0.10, 0.34))):
        y = top - FLOOR_H - 0.20 + sum((0.10, 0.12, 0.10)[:k])
        bar(m, side, -w - out, w + out, y, y + h, 0.0, out, st["trim"], STONE)
    for i in range(0 if LITE else int(side.width / 0.80)):  # dentils
        x = -w + 0.1 + i * 0.80
        bar(m, side, x, x + 0.17, top - FLOOR_H - 0.33, top - FLOOR_H - 0.20, 0.0, 0.10, st["trim"], STONE)
    # A downpipe near one corner.
    x = w - 0.28
    bar(m, side, x, x + 0.11, 0.3, top, 0.0, 0.11, shade(st["metal"], 1.5))
    for floor in range(floors):
        bar(m, side, x - 0.03, x + 0.14, 1.5 + floor * FLOOR_H, 1.56 + floor * FLOOR_H, 0.0, 0.13, st["metal"])
    if front:
        # Stairwell fins, the entrance canopy, house number, lamps and intercom.
        left = -w + pier + stair_bay * step
        for s0 in (left + 0.05, left + step - 0.27):
            bar(m, side, s0, s0 + 0.22, GROUND_H, top + 0.5, 0.0, 0.26, st["trim"], STONE)
        mid = left + step / 2
        bar(m, side, mid - 1.8, mid + 1.8, 3.52, 3.68, 0.0, 1.5, st["metal"])
        bar(m, side, mid - 1.72, mid + 1.72, 3.50, 3.52, 0.08, 1.42, rgb("#a8834f"))
        for dx in (-1.7, 1.64):
            bar(m, side, mid + dx, mid + dx + 0.05, 3.68, 4.02, 1.30, 1.35, st["metal"])
        for k, out in enumerate((1.3, 0.95)):
            bar(m, side, mid - 1.7, mid + 1.7, k * 0.15, (k + 1) * 0.15, 0.0, out, st["trim"], STONE)
        for dx in (-1.62, 1.48):
            bar(m, side, mid + dx, mid + dx + 0.14, 2.0, 2.4, 0.0, 0.12, rgb("#f1d9a0"))
        bar(m, side, mid + 1.68, mid + 1.90, 1.35, 1.75, 0.0, 0.05, rgb("#8d9194"))


def roof(m, st, rng):
    top = GROUND_H + (st["floors"] - 1) * FLOOR_H
    w, d = WIDTH / 2, DEPTH / 2
    m.quad((-w, top, -d), (w, top, -d), (w, top, d), (-w, top, d), (0, 1, 0), rgb("#76746e"), ROOF, cut=0.6)
    for index in range(4):
        side = Side(index)
        half = side.width / 2
        bar(m, side, -half, half, top, top + 0.75, -0.30, 0.0, st["upper"], PLASTER)
        bar(m, side, -half - 0.12, half + 0.12, top + 0.75, top + 0.90, -0.40, 0.12, st["trim"], STONE)
    # Stair and lift house with its own door and coping.
    m.box((-3.4, top + 1.45, -2.6), (4.2, 2.9, 3.8), st["upper"], PLASTER, cut=0.3)
    m.box((-3.4, top + 2.98, -2.6), (4.5, 0.16, 4.1), st["trim"], STONE)
    m.box((-2.6, top + 1.05, -0.68), (1.0, 2.1, 0.06), st["metal"])
    # Ducts, air handlers with fans, vent pipes, a water tank and a hatch.
    for x, z in ((1.4, -4.4), (4.3, -4.4), (1.4, -1.6), (4.3, -1.6)):
        m.box((x, top + 0.62, z), (1.9, 0.95, 1.5), rgb("#a9aca8"), cut=0.2)
        m.cylinder((x, top + 1.14, z), 0.52, 0.09, rgb("#54585a"), sides=14)
        for dx in (-0.8, 0.8):
            m.box((x + dx, top + 0.07, z), (0.12, 0.14, 1.6), rgb("#4a4c4c"))
    m.box((6.6, top + 0.35, -3.0), (0.45, 0.45, 4.2), rgb("#8f9395"))
    m.box((5.6, top + 0.35, -0.9), (2.4, 0.45, 0.45), rgb("#8f9395"))
    for _ in range(9):
        x, z = rng.uniform(-8, 8), rng.uniform(1.0, 7.0)
        h = rng.uniform(0.35, 0.9)
        m.cylinder((x, top + h / 2, z), 0.09, h, rgb("#77797a"), sides=8)
        m.cylinder((x, top + h + 0.04, z), 0.17, 0.08, rgb("#54575a"), sides=8)
    for dx in (-0.8, 0.8):
        for dz in (-0.8, 0.8):
            m.box((-6.4 + dx, top + 0.5, 4.0 + dz), (0.14, 1.0, 0.14), st["metal"])
    m.cylinder((-6.4, top + 2.1, 4.0), 1.25, 2.2, rgb("#8b8f90"), sides=18)
    m.cylinder((-6.4, top + 3.3, 4.0), 1.35, 0.2, rgb("#666a6c"), sides=18)
    m.box((2.5, top + 0.2, 3.6), (1.4, 0.4, 1.4), st["trim"], STONE)


def forecourt(m, st, rng):
    """Path, planting beds with shrubs, bins and a cycle rack in front of the door."""
    z = DEPTH / 2
    for row in range(3):
        for x in (-0.78, 0.78):
            m.box((x, 0.03, z + 1.75 + row * 0.62), (1.5, 0.07, 0.58), shade(st["base"], rng.uniform(0.9, 1.08)), STONE)
    if LITE:
        return
    for sign in (-1, 1):
        x = sign * 5.55
        m.box((x, 0.05, z + 1.85), (7.3, 0.10, 2.0), rgb("#5a4a38"), PLANT)
        for edge in (-1.05, 1.05):
            m.box((x, 0.14, z + 1.85 + edge), (7.55, 0.28, 0.14), st["base"], STONE)
        for end in (-3.72, 3.72):
            m.box((x + end, 0.14, z + 1.85), (0.14, 0.28, 2.0), st["base"], STONE)
        for i in range(15):
            sx = x - 3.35 + i * 0.48 + rng.uniform(-0.1, 0.1)
            r = rng.uniform(0.30, 0.48)
            m.leaves(rng, (sx, r * 0.9, z + 1.25 + rng.uniform(-0.1, 0.15)), (r, r, r), 90,
                     rgb(rng.choice(("#47602f", "#526b34", "#3d5530"))), 0.085)
        for i in range(70):
            sx = x + rng.uniform(-3.5, 3.5)
            sz = z + rng.uniform(1.75, 2.75)
            flower = rng.random() < 0.1
            tone = rng.choice(("#b7526a", "#d9c35a", "#c9c3d6")) if flower else "#6c8245"
            m.leaves(rng, (sx, 0.22, sz), (0.16, 0.14, 0.16), 14, rgb(tone), 0.055)
    for i, tone in enumerate(("#2f4a3c", "#3b4450", "#5a4630")):
        x = 7.2 + i * 0.75
        m.box((x, 0.58, z + 0.55), (0.62, 1.0, 0.62), rgb(tone), cut=0.1)
        m.box((x, 1.12, z + 0.55), (0.68, 0.09, 0.68), shade(rgb(tone), 0.6))
    for i in range(5):
        x = -8.4 + i * 0.6
        for dz in (-0.3, 0.3):
            m.box((x, 0.42, z + 0.55 + dz), (0.05, 0.85, 0.05), st["metal"])
        m.box((x, 0.85, z + 0.55), (0.05, 0.05, 0.65), st["metal"])


def corner_shade(tris, rays=14, reach=1.6):
    """Ambient occlusion per vertex: how much of the sky each corner can see."""
    verts, faces = [], []
    for points, *_ in tris:
        faces.append(tuple(range(len(verts), len(verts) + 3)))
        verts.extend(points)
    ground = len(verts)
    verts.extend(Vector(v) for v in ((-60, 0, -60), (60, 0, -60), (60, 0, 60), (-60, 0, 60)))
    faces.append((ground, ground + 1, ground + 2, ground + 3))
    tree = BVHTree.FromPolygons(verts, faces)
    directions = []
    for i in range(rays):
        r = math.sqrt((i + 0.5) / rays)
        a = i * 2.39996
        directions.append((r * math.cos(a), r * math.sin(a), math.sqrt(max(0.0, 1 - r * r))))
    cache, result = {}, []
    for points, _, kind, _, _ in tris:
        normal = (points[1] - points[0]).cross(points[2] - points[0]).normalized()
        middle = (points[0] + points[1] + points[2]) / 3
        u = normal.orthogonal().normalized()
        v = normal.cross(u)
        values = []
        for point in points:
            key = (tuple(round(c, 3) for c in point), tuple(round(c, 2) for c in normal))
            if key not in cache:
                start = point.lerp(middle, 0.04) + normal * 0.012
                blocked = 0.0
                for x, y, z in directions:
                    hit = tree.ray_cast(start, u * x + v * y + normal * z, reach)
                    if hit[0] is not None:
                        blocked += 1.0 - 0.5 * hit[3] / reach
                cache[key] = 1.0 - 0.62 * blocked / rays
            values.append(1.0 if kind == GLASS else cache[key])
        result.append(values)
    return result


def build(name, st):
    st = {k: (rgb(v) if isinstance(v, str) and v.startswith("#") else v) for k, v in st.items()}
    rng = random.Random(st["seed"])
    m = Mesh()
    for index in range(4):
        facade(m, index, st, rng)
    roof(m, st, rng)
    forecourt(m, st, rng)
    occlusion = corner_shade(m.tris)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    mesh = bpy.data.meshes.new(name)
    verts = []
    for points, *_ in m.tris:
        verts.extend((p.x, -p.z, p.y) for p in points)  # game axes to Blender axes
    mesh.from_pydata(verts, [], [(i, i + 1, i + 2) for i in range(0, len(verts), 3)])
    colour = mesh.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    uv = mesh.uv_layers.new(name="pane")
    uv2 = mesh.uv_layers.new(name="shade")
    loop = 0
    for (points, c, kind, uvs, seed), ao in zip(m.tris, occlusion):
        for i in range(3):
            colour.data[loop].color = (*c, kind)
            uv.data[loop].uv = (uvs[i][0], 1.0 - uvs[i][1])  # glTF flips V back
            uv2.data[loop].uv = (ao[i], 1.0 - seed)
            loop += 1
    mesh.color_attributes.active_color = colour
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj, len(m.tris)


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    out = args[0] if args else "."
    global LITE
    for name, style, lite in [(n, s, lite) for n, s in STYLES.items() for lite in (False, True)]:
        LITE = lite
        _, triangles = build(name, style)
        suffix = "_mid" if lite else ""
        bpy.ops.export_scene.gltf(filepath=f"{out}/apartment_{name}{suffix}.glb", export_format="GLB",
                                  export_yup=True, export_materials="NONE", export_vertex_color="ACTIVE",
                                  export_active_vertex_color_when_no_material=True)
        print(f"{name}{suffix}: {triangles} triangles")


if __name__ == "__main__":
    main()
