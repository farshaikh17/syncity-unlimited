"""Builds shops and offices in Blender and saves them as .glb files for the game.

Run:  blender --background --python tools/blender/make_commercial.py -- <out folder>
  or  python tools/blender/make_commercial.py <out folder>      (needs `pip install bpy`)

Each entry in STYLES is one building, exported as a close mesh and a lighter
`_mid` mesh. Geometry is original (CC0 1.0); the surface maps come from
assets/textures/ and are applied by tools/blender/blender_building.gdshader.

Coordinates are the game's: +Y up, the street side is +Z. The mesh data follows
make_apartment.py: colour rgb = base colour (sRGB), alpha = material kind,
UV = pane coordinates, UV2 = (baked corner shade, random glass seed).
"""

import math
import os
import random
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_apartment as apt  # noqa: E402  (shared mesh, wall, glass and AO helpers)

PLASTER, BRICK, STONE, ROOF, GLASS, PLANT, TRIM = (
    apt.PLASTER, apt.BRICK, apt.STONE, apt.ROOF, apt.GLASS, apt.PLANT, apt.TRIM)
rgb, shade = apt.rgb, apt.shade

STYLES = {
    "shop_brick": dict(
        kind="shop_row", width=14.8, depth=12.0, seed=101, floors=2,
        ground_h=4.4, floor_h=3.35, wall="#8f513e", base="#9a9488", trim="#d7d0c0",
        frame="#e0d8c8", metal="#34383a", upper="#8f513e", roof="#6d6b64",
        sign1="#2f5d52", sign2="#8a3b32", sign3="#3c4f6a",
        awning1="#2d4a6b", awning2="#8a3b32", paving="#9b978d",
        bulkhead="#3f4d45", door="#3d4b44"),
    "shop_arcade": dict(
        kind="shop_arcade", width=15.6, depth=13.2, seed=102, floors=3,
        ground_h=4.4, floor_h=3.15, wall="#cec2a9", base="#b1a791", trim="#e2dac8",
        frame="#4a4d4b", metal="#34383a", upper="#cec2a9", roof="#706e67",
        sign1="#6c3a32", sign2="#2f5d52", sign3="#8a6a2f",
        awning1="#8a3b32", awning2="#47664d", paving="#a09c94",
        bulkhead="#5a4b3d", door="#4b3f34", shutter="#4a5f54"),
    "office_stone": dict(
        kind="office_stone", width=17.6, depth=14.4, seed=111, floors=6,
        ground_h=4.6, floor_h=3.55, wall="#8c6a55", base="#a8a092", trim="#d7d0c0",
        frame="#4a4742", metal="#3d4042", upper="#8c6a55", roof="#6c6a64",
        stone="#a8a092", bronze="#5c4a37", paving="#9c9890", glass="#4a5761"),
    "office_glass": dict(
        kind="office_glass", width=19.2, depth=17.0, seed=121, floors=13,
        ground_h=5.2, floor_h=3.6, podium_h=8.8, tower_w=15.6, tower_d=13.4,
        wall="#b3ada0", base="#a7a195", trim="#d6d1c5", frame="#7a7f83",
        metal="#383d41", upper="#b3ada0", roof="#6c6b66", spandrel="#3c4347",
        stone="#b3ada0", paving="#a19d96", glass="#4e5d68"),
    "office_deco": dict(
        kind="office_deco", width=16.8, depth=15.2, seed=132, floors=13,
        ground_h=5.0, floor_h=3.5, wall="#b1a38b", base="#9c8f79", trim="#d8cfbc",
        frame="#4a453c", metal="#3d3b37", upper="#b1a38b", roof="#6a6862",
        stone="#b1a38b", bronze="#66503a", spandrel="#755342", paving="#9b978f",
        glass="#485560"),
}


class Side:
    """One wall of a rectangular tier. s runs along it, y up, d outwards."""

    def __init__(self, index, width, depth, x=0.0, z=0.0):
        self.index = index
        self.width = width if index % 2 == 0 else depth
        self.face = (depth if index % 2 == 0 else width) / 2.0
        self.x, self.z = x, z
        angle = index * math.pi / 2.0
        self.along = Vector((math.cos(angle), 0.0, -math.sin(angle)))
        self.out = Vector((math.sin(angle), 0.0, math.cos(angle)))

    def p(self, s, y, d=0.0):
        return self.along * s + self.out * (self.face + d) + Vector((self.x, y, self.z))


def sides_of(width, depth, x=0.0, z=0.0):
    return [Side(i, width, depth, x, z) for i in range(4)]


def tri(m, a, b, c, out, colour, kind):
    a, b, c, out = map(Vector, (a, b, c, out))
    if (b - a).cross(c - a).dot(out) < 0:
        b, c = c, b
    m.tris.append(([a, b, c], colour, kind, [(0, 0), (1, 0), (0, 1)], 0.5))


def wall(m, side, s0, s1, y0, y1, colour, kind, d=0.0, cut=0.0):
    apt.wall(m, side, s0, s1, y0, y1, d, colour, kind, cut=cut)


def bay_wall(m, side, bx0, bx1, fy0, fy1, oy0, oy1, ox0, ox1, colour, kind):
    """Fill a bay with wall except for one opening rectangle."""
    wall(m, side, bx0, bx1, fy0, oy0, colour, kind)
    wall(m, side, bx0, bx1, oy1, fy1, colour, kind)
    wall(m, side, bx0, ox0, oy0, oy1, colour, kind)
    wall(m, side, ox1, bx1, oy0, oy1, colour, kind)


def simple_reveal(m, side, s0, s1, y0, y1, depth, colour, kind):
    """Lightweight window reveal: four plain quads instead of subdivided ones."""
    d = -depth
    m.quad(side.p(s0, y0), side.p(s0, y1), side.p(s0, y1, d), side.p(s0, y0, d),
           side.along, colour, kind)
    m.quad(side.p(s1, y0), side.p(s1, y1), side.p(s1, y1, d), side.p(s1, y0, d),
           -side.along, colour, kind)
    m.quad(side.p(s0, y0), side.p(s1, y0), side.p(s1, y0, d), side.p(s0, y0, d),
           (0, 1, 0), colour, kind)
    m.quad(side.p(s0, y1), side.p(s1, y1), side.p(s1, y1, d), side.p(s0, y1, d),
           (0, -1, 0), colour, kind)


def periodic_seed(rng, plain=False):
    """A glass seed; `plain` avoids the shader's blinds and curtains (shop windows)."""
    if not plain:
        return rng.random()
    for _ in range(24):
        s = rng.random()
        if (s * 5.31) % 1.0 < 0.45 and (s * 3.77) % 1.0 < 0.72:
            return s
    return 0.05


def glazed(m, side, rng, s0, s1, y0, y1, depth, frame_col, trim_col,
           reveal_col=None, reveal_kind=STONE, leaves=2, transom=True,
           seed=None, plain=False, frame_w=0.07, frame_depth=0.08,
           frame_kind=TRIM, reveal=True):
    """Recessed glass pane with a real frame and mullions."""
    if seed is None:
        seed = periodic_seed(rng, plain)
    d = -depth
    m.quad(side.p(s0, y0, d), side.p(s1, y0, d), side.p(s1, y1, d), side.p(s0, y1, d),
           side.out, rgb("#59636b"), GLASS, seed=seed)
    if apt.LITE:
        return
    if reveal:
        simple_reveal(m, side, s0, s1, y0, y1, depth,
                      trim_col if reveal_col is None else reveal_col, reveal_kind)
    fw, fd = frame_w, frame_depth
    for a, b, c, e in ((s0, s1, y0, y0 + fw), (s0, s1, y1 - fw, y1),
                       (s0, s0 + fw, y0 + fw, y1 - fw), (s1 - fw, s1, y0 + fw, y1 - fw)):
        apt.bar(m, side, a, b, c, e, d, d + fd, frame_col, frame_kind)
    for i in range(1, leaves):
        x = s0 + (s1 - s0) * i / leaves
        apt.bar(m, side, x - 0.028, x + 0.028, y0 + fw, y1 - fw,
                d, d + fd, frame_col, frame_kind)
    if transom:
        yt = y1 - (y1 - y0) * 0.27
        apt.bar(m, side, s0 + fw, s1 - fw, yt - 0.026, yt + 0.026,
                d, d + fd, frame_col, frame_kind)


def window_unit(m, side, rng, s0, s1, y0, y1, depth, frame_col, trim_col,
                reveal_col=None, reveal_kind=STONE, leaves=2, transom=True,
                seed=None, plain=False, frame_w=0.062, frame_depth=0.075,
                frame_kind=TRIM, sill=True, lintel=True, trim_kind=STONE,
                glass_seed_plain=False):
    glazed(m, side, rng, s0, s1, y0, y1, depth, frame_col, trim_col,
           reveal_col, reveal_kind, leaves, transom, seed, plain or glass_seed_plain,
           frame_w, frame_depth, frame_kind)
    if apt.LITE:
        return
    if sill:
        apt.bar(m, side, s0 - 0.12, s1 + 0.12, y0 - 0.14, y0, -0.04, 0.16,
                trim_col, trim_kind)
    if lintel:
        apt.bar(m, side, s0 - 0.10, s1 + 0.10, y1, y1 + 0.17, -0.02, 0.10,
                trim_col, trim_kind)


def grid_floor(m, side, rng, y0, y1, bays, margin, win_w, sill_off, head_off,
               depth, wall_col, wall_kind, frame_col, trim_col,
               reveal_col=None, reveal_kind=STONE, leaves=2, transom=True,
               sill=True, lintel=True, trim_kind=STONE, skip=None,
               shutter_col=None, plain=False):
    """A floor of the facade: wall all around, with evenly spaced recessed windows."""
    sill_y, head_y = y0 + sill_off, y1 - head_off
    w = side.width
    if apt.LITE:
        # One plain wall quad with flush glass panels: cheap and still readable.
        wall(m, side, -w / 2, w / 2, y0, y1, wall_col, wall_kind)
        step = (w - 2.0 * margin) / bays
        for i in range(bays):
            if skip and i in skip:
                continue
            c = -w / 2 + margin + (i + 0.5) * step
            s0, s1 = c - win_w / 2, c + win_w / 2
            seed = periodic_seed(rng, plain)
            m.quad(side.p(s0, sill_y, 0.03), side.p(s1, sill_y, 0.03),
                   side.p(s1, head_y, 0.03), side.p(s0, head_y, 0.03),
                   side.out, rgb("#59636b"), GLASS, seed=seed)
        return
    wall(m, side, -w / 2, w / 2, y0, sill_y, wall_col, wall_kind)
    wall(m, side, -w / 2, w / 2, head_y, y1, wall_col, wall_kind)
    step = (w - 2.0 * margin) / bays
    last = -w / 2
    for i in range(bays):
        if skip and i in skip:
            continue
        c = -w / 2 + margin + (i + 0.5) * step
        s0, s1 = c - win_w / 2, c + win_w / 2
        wall(m, side, last, s0, sill_y, head_y, wall_col, wall_kind)
        last = s1
        window_unit(m, side, rng, s0, s1, sill_y, head_y, depth, frame_col,
                    trim_col, reveal_col, reveal_kind, leaves, transom,
                    plain=plain, sill=sill, lintel=lintel, trim_kind=trim_kind)
        if shutter_col is not None and win_w >= 0.9:
            for x0, x1 in ((s0 - 0.36, s0 - 0.08), (s1 + 0.08, s1 + 0.36)):
                apt.bar(m, side, x0, x1, sill_y + 0.04, head_y - 0.04,
                        0.0, 0.075, shutter_col, TRIM)
                for k in range(1, 4):
                    yy = sill_y + (head_y - sill_y) * k / 4.0
                    apt.bar(m, side, x0 + 0.03, x1 - 0.03, yy - 0.018, yy + 0.018,
                            0.075, 0.095, shade(shutter_col, 0.72), TRIM)
    wall(m, side, last, w / 2, sill_y, head_y, wall_col, wall_kind)


def glazed_door(m, side, rng, s0, s1, y0, y1, depth, frame_col, door_col,
                trim_col, transom_y=None, leaves=1, plain=True, kick=0.34,
                reveal_kind=STONE, handle_col="#b79a5e", frame_w=0.08):
    """A recessed framed entrance door with glass, kick panel, transom and handle."""
    seed = periodic_seed(rng, plain)
    if isinstance(handle_col, str):
        handle_col = rgb(handle_col)
    d = -depth
    if apt.LITE:
        for _ in range(leaves):
            periodic_seed(rng, True)
        m.quad(side.p(s0, y0, d), side.p(s1, y0, d), side.p(s1, y1, d),
               side.p(s0, y1, d), side.out, rgb("#59636b"), GLASS, seed=seed)
        m.quad(side.p(s0, y0, d + 0.02), side.p(s1, y0, d + 0.02),
               side.p(s1, y0 + kick, d + 0.02), side.p(s0, y0 + kick, d + 0.02),
               side.out, door_col, TRIM)
        return
    simple_reveal(m, side, s0, s1, y0, y1, depth, trim_col, reveal_kind)
    if transom_y is None:
        transom_y = y1 - 0.52
    # outer frame
    for a, b, c, e in ((s0, s1, y0, y0 + 0.10), (s0, s1, y1 - 0.08, y1),
                       (s0, s0 + frame_w, y0 + 0.10, y1 - 0.08),
                       (s1 - frame_w, s1, y0 + 0.10, y1 - 0.08)):
        apt.bar(m, side, a, b, c, e, d, d + 0.09, frame_col, TRIM)
    if transom_y < y1 - 0.14:
        apt.bar(m, side, s0 + frame_w, s1 - frame_w, transom_y - 0.04,
                transom_y + 0.04, d, d + 0.085, frame_col, TRIM)
        glazed(m, side, rng, s0 + 0.08, s1 - 0.08, transom_y + 0.06, y1 - 0.09,
               depth, frame_col, trim_col, leaves=max(1, leaves), transom=False,
               seed=seed, plain=True, frame_w=0.05, frame_depth=0.06, reveal=False)
    # door leaves
    span = (s1 - s0 - 0.16) / leaves
    for i in range(leaves):
        l0 = s0 + 0.08 + i * span
        l1 = l0 + span
        # leaf stiles/rails, glazing and kick panel
        for a, b, c, e in ((l0, l1, y0 + 0.10, y0 + 0.17),
                           (l0, l1, y0 + kick - 0.04, y0 + kick + 0.06),
                           (l0, l0 + 0.075, y0 + 0.10, transom_y - 0.04),
                           (l1 - 0.075, l1, y0 + 0.10, transom_y - 0.04)):
            apt.bar(m, side, a, b, c, e, d, d + 0.075, frame_col, TRIM)
        apt.bar(m, side, l0 + 0.02, l1 - 0.02, y0 + 0.05, y0 + kick,
                d - 0.02, d + 0.035, door_col, TRIM)
        glazed(m, side, rng, l0 + 0.08, l1 - 0.08, y0 + kick + 0.07,
               transom_y - 0.05, depth, frame_col, trim_col, leaves=1,
               transom=False, seed=periodic_seed(rng, True), plain=True,
               frame_w=0.05, frame_depth=0.06, reveal=False)
        hx = l1 - 0.13 if leaves == 1 else (l1 - 0.09 if i == 0 else l0 + 0.09)
        apt.bar(m, side, hx, hx + 0.045, y0 + 0.92, y0 + 1.32,
                d + 0.07, d + 0.15, handle_col, TRIM)
        apt.bar(m, side, hx - 0.03, hx + 0.075, y0 + 1.20, y0 + 1.27,
                d + 0.05, d + 0.13, handle_col, TRIM)


def awning(m, side, s0, s1, y, out=1.18, drop=0.50, colour="#8a3b32",
           valance=0.22, stripes=7):
    """A fabric shop awning with alternating stripes, underside and valance."""
    c2 = shade(colour, 1.28)
    if apt.LITE:
        m.quad(side.p(s0, y, 0.03), side.p(s1, y, 0.03),
               side.p(s1, y - drop, out), side.p(s0, y - drop, out),
               side.out * 0.4 + Vector((0, 1, 0)), colour, TRIM)
        m.quad(side.p(s0, y - 0.035, 0.03), side.p(s1, y - 0.035, 0.03),
               side.p(s1, y - drop - 0.035, out), side.p(s0, y - drop - 0.035, out),
               side.out * 0.4 + Vector((0, -1, 0)), shade(colour, 0.72), TRIM)
        apt.bar(m, side, s0, s1, y - drop - valance, y - drop,
                out - 0.025, out + 0.025, colour, TRIM)
        return
    for i in range(stripes):
        a = s0 + (s1 - s0) * i / stripes
        b = s0 + (s1 - s0) * (i + 1) / stripes
        col = colour if i % 2 == 0 else c2
        top = [side.p(a, y, 0.03), side.p(b, y, 0.03),
               side.p(b, y - drop, out), side.p(a, y - drop, out)]
        under = [side.p(a, y - 0.035, 0.03), side.p(b, y - 0.035, 0.03),
                 side.p(b, y - drop - 0.035, out), side.p(a, y - drop - 0.035, out)]
        m.quad(top[0], top[1], top[2], top[3],
               side.out * 0.4 + Vector((0, 1, 0)), col, TRIM)
        m.quad(under[0], under[1], under[2], under[3],
               side.out * 0.4 + Vector((0, -1, 0)), shade(col, 0.72), TRIM)
        apt.bar(m, side, a, b, y - drop - valance, y - drop,
                out - 0.025, out + 0.025, col, TRIM)
    for a in (s0, s1):
        apt.bar(m, side, a - 0.025, a + 0.025, y - drop, y,
                0.03, 0.07, shade(colour, 0.65), TRIM)


def shop_window(m, side, rng, s0, s1, y0, y1, depth, frame_col, trim_col,
                leaves=2, transom=True, plain=True):
    glazed(m, side, rng, s0, s1, y0, y1, depth, frame_col, trim_col,
           trim_col, STONE, leaves=leaves, transom=transom, seed=None,
           plain=plain, frame_w=0.075, frame_depth=0.085, reveal=True)


# Proportional stroke letters: width, then polylines in a 0..1 high box.
SIGN_LETTERS = {
    "A": (0.82, [[(0.02, 0.0), (0.41, 1.0), (0.80, 0.0)], [(0.16, 0.36), (0.66, 0.36)]]),
    "B": (0.72, [[(0.05, 0.0), (0.05, 1.0)],
                 [(0.05, 1.0), (0.42, 1.0), (0.62, 0.88), (0.64, 0.68), (0.44, 0.52), (0.05, 0.52)],
                 [(0.05, 0.52), (0.50, 0.52), (0.69, 0.36), (0.69, 0.16), (0.48, 0.0), (0.05, 0.0)]]),
    "C": (0.76, [[(0.70, 0.82), (0.58, 0.97), (0.32, 1.0), (0.12, 0.84), (0.04, 0.55),
                  (0.12, 0.16), (0.32, 0.0), (0.58, 0.03), (0.70, 0.18)]]),
    "D": (0.78, [[(0.05, 0.0), (0.05, 1.0)],
                 [(0.05, 1.0), (0.40, 1.0), (0.64, 0.84), (0.73, 0.52), (0.64, 0.18), (0.40, 0.0), (0.05, 0.0)]]),
    "E": (0.66, [[(0.05, 0.0), (0.05, 1.0)], [(0.05, 1.0), (0.63, 1.0)],
                 [(0.05, 0.52), (0.53, 0.52)], [(0.05, 0.0), (0.63, 0.0)]]),
    "F": (0.62, [[(0.05, 0.0), (0.05, 1.0)], [(0.05, 1.0), (0.60, 1.0)], [(0.05, 0.52), (0.50, 0.52)]]),
    "H": (0.78, [[(0.05, 0.0), (0.05, 1.0)], [(0.73, 0.0), (0.73, 1.0)], [(0.05, 0.50), (0.73, 0.50)]]),
    "I": (0.22, [[(0.11, 0.0), (0.11, 1.0)]]),
    "K": (0.74, [[(0.05, 0.0), (0.05, 1.0)], [(0.68, 1.0), (0.10, 0.48)], [(0.28, 0.62), (0.72, 0.0)]]),
    "L": (0.60, [[(0.05, 0.0), (0.05, 1.0)], [(0.05, 0.0), (0.57, 0.0)]]),
    "M": (0.96, [[(0.05, 0.0), (0.05, 1.0)], [(0.05, 1.0), (0.48, 0.36)],
                 [(0.48, 0.36), (0.91, 1.0)], [(0.91, 1.0), (0.91, 0.0)]]),
    "O": (0.84, [[(0.30, 1.0), (0.54, 1.0), (0.74, 0.86), (0.82, 0.52), (0.74, 0.16),
                  (0.54, 0.0), (0.30, 0.0), (0.10, 0.16), (0.02, 0.52), (0.10, 0.86), (0.30, 1.0)]]),
    "R": (0.76, [[(0.05, 0.0), (0.05, 1.0)],
                 [(0.05, 1.0), (0.42, 1.0), (0.64, 0.86), (0.66, 0.66), (0.44, 0.50), (0.05, 0.50)],
                 [(0.36, 0.50), (0.72, 0.0)]]),
    "S": (0.72, [[(0.68, 0.86), (0.54, 0.98), (0.28, 1.0), (0.08, 0.88), (0.05, 0.68),
                  (0.18, 0.54), (0.54, 0.45), (0.68, 0.32), (0.66, 0.14), (0.50, 0.02),
                  (0.24, 0.0), (0.04, 0.13)]]),
    "T": (0.76, [[(0.01, 1.0), (0.75, 1.0)], [(0.38, 1.0), (0.38, 0.0)]]),
}


def sign_stroke(m, side, x0, y0, x1, y1, thick, d0, d1, colour):
    """One raised, bevelled-free stroke: front face plus four thin sides."""
    dx, dy = x1 - x0, y1 - y0
    length = math.hypot(dx, dy)
    if length < 1e-5:
        return
    ux, uy = dx / length, dy / length
    ext = thick * 0.38
    x0, y0 = x0 - ux * ext, y0 - uy * ext
    x1, y1 = x1 + ux * ext, y1 + uy * ext
    nx, ny = -uy * thick / 2.0, ux * thick / 2.0
    corners = [(x0 + nx, y0 + ny), (x1 + nx, y1 + ny),
               (x1 - nx, y1 - ny), (x0 - nx, y0 - ny)]
    front = [side.p(px, py, d1) for px, py in corners]
    back = [side.p(px, py, d0) for px, py in corners]
    m.quad(front[0], front[1], front[2], front[3], side.out, colour, TRIM)
    cx = sum(px for px, _ in corners) / 4.0
    cy = sum(py for _, py in corners) / 4.0
    for i in range(4):
        j = (i + 1) % 4
        mx = (corners[i][0] + corners[j][0]) / 2.0 - cx
        my = (corners[i][1] + corners[j][1]) / 2.0 - cy
        outward = side.along * mx + Vector((0, 1, 0)) * my
        m.quad(back[i], back[j], front[j], front[i], outward, colour, TRIM)


def sign_text(m, side, centre, y, text, colour, height=0.34, gap=0.10,
              d0=0.13, d1=0.162):
    """Raised proportional stroke letters on a shop fascia (close mesh only)."""
    if apt.LITE:
        return
    thick = height * 0.085
    widths = [SIGN_LETTERS[ch][0] * height for ch in text]
    total = sum(widths) + (len(text) - 1) * gap
    x = centre - total / 2.0
    yb = y - height / 2.0
    for ch, w in zip(text, widths):
        for points in SIGN_LETTERS[ch][1]:
            for (ax, ay), (bx, by) in zip(points, points[1:]):
                sign_stroke(m, side, x + ax * w, yb + ay * height,
                            x + bx * w, yb + by * height, thick, d0, d1, colour)
        x += w + gap


def sign_board(m, side, s0, s1, sign_col, trim_col, name="", y0=3.27, y1=3.97,
               board_d=(0.02, 0.13), trim_d=(0.0, 0.17), text_d=(0.13, 0.162)):
    """Framed fascia board with raised letters."""
    apt.bar(m, side, s0, s1, y0, y1, board_d[0], board_d[1], sign_col, TRIM)
    for a, b, c, e in ((s0 - 0.03, s1 + 0.03, y1 + 0.02, y1 + 0.08),
                       (s0 - 0.03, s1 + 0.03, y0 - 0.08, y0 - 0.02),
                       (s0 - 0.03, s0 + 0.03, y0 - 0.02, y1 + 0.02),
                       (s1 - 0.03, s1 + 0.03, y0 - 0.02, y1 + 0.02)):
        apt.bar(m, side, a, b, c, e, trim_d[0], trim_d[1], trim_col, STONE)
    if name:
        sign_text(m, side, (s0 + s1) / 2.0, (y0 + y1) / 2.0, name, rgb("#f2ead6"),
                  d0=text_d[0], d1=text_d[1])


def shop_unit(m, side, rng, s0, s1, ground_h, st, door_mode, sign_col,
              awning_col=None, sign_name="", board=True):
    """One ground-floor shopfront: bulkhead, display glass, glazed door, sign."""
    top = 3.12
    d = 0.30
    frame, metal, trim = st["frame"], st["metal"], st["trim"]
    bulk_col = st["bulkhead"]
    if apt.LITE:
        # One dark backing seals the opening; glass and boards sit in front.
        m.quad(side.p(s0, 0.0, -d - 0.02), side.p(s1, 0.0, -d - 0.02),
               side.p(s1, top, -d - 0.02), side.p(s0, top, -d - 0.02),
               side.out, frame, TRIM)
    # dark frame around the whole opening, standing in the wall face
    for a, b, c, e in ((s0, s0 + 0.085, 0.0, top), (s1 - 0.085, s1, 0.0, top),
                       (s0 + 0.085, s1 - 0.085, top - 0.09, top),
                       (s0, s1, 0.0, 0.055)):
        apt.bar(m, side, a, b, c, e, -d, 0.035, frame, TRIM)
    x0, x1 = s0 + 0.085, s1 - 0.085
    door_w, gap = 1.02, 0.16
    spans = []
    if door_mode == "right":
        spans = [("window", x0, x1 - door_w - gap), ("door", x1 - door_w, x1)]
    elif door_mode == "left":
        spans = [("door", x0, x0 + door_w), ("window", x0 + door_w + gap, x1)]
    else:
        mid = (x0 + x1) / 2.0
        a0, a1 = mid - door_w / 2, mid + door_w / 2
        spans = [("window", x0, a0 - gap), ("door", a0, a1),
                 ("window", a1 + gap, x1)]
    # solid mullion piers fill the gaps beside the doors (no see-through slits)
    for (_, _, prev_b), (_, next_a, _) in zip(spans, spans[1:]):
        if next_a - prev_b > 0.02:
            apt.bar(m, side, prev_b, next_a, 0.0, top, -d, 0.035,
                    shade(frame, 0.86), TRIM)
    for kind, a, b in spans:
        if kind == "window":
            wy0 = 0.66
            # bulkhead under the window, with a sill cap
            apt.bar(m, side, a, b, 0.0, wy0, -d - 0.02, 0.08, bulk_col, STONE)
            apt.bar(m, side, a - 0.02, b + 0.02, wy0, wy0 + 0.08, -d - 0.04,
                    0.14, trim, STONE)
            for k in range(1, 3):
                xx = a + (b - a) * k / 3.0
                apt.bar(m, side, xx - 0.025, xx + 0.025, 0.10, wy0 - 0.06,
                        0.08, 0.10, shade(bulk_col, 0.72), TRIM)
            shop_window(m, side, rng, a, b, wy0 + 0.08, top - 0.01, d,
                        frame, trim, leaves=2, transom=True, plain=True)
        else:
            glazed_door(m, side, rng, a, b, 0.035, top - 0.01, d, frame,
                        st["door"], trim, transom_y=2.46, leaves=1,
                        plain=True, kick=0.42)
            apt.bar(m, side, a - 0.02, a + 0.02, 0.0, top, -0.01, 0.09,
                    shade(frame, 0.9), TRIM)
            apt.bar(m, side, b - 0.02, b + 0.02, 0.0, top, -0.01, 0.09,
                    shade(frame, 0.9), TRIM)
    if board:
        sign_board(m, side, s0 + 0.10, s1 - 0.10, sign_col, trim, sign_name)
    if awning_col is not None:
        awning(m, side, s0 + 0.12, s1 - 0.12, 3.13, out=1.16, drop=0.48,
               colour=awning_col, valance=0.23, stripes=7)


def perimeter_band(m, sides, y0, y1, d0, d1, colour, kind=STONE, overhang=0.0):
    if apt.LITE and y1 - y0 < 0.20:
        return
    for side in sides:
        apt.bar(m, side, -side.width / 2 - overhang, side.width / 2 + overhang,
                y0, y1, d0, d1, colour, kind)


def dentils(m, side, y, out=0.12, colour="#d7d0c0", kind=STONE,
            spacing=0.46, size=0.16, height=0.17):
    if apt.LITE:
        return
    w = side.width
    n = max(1, int((w - 0.5) / spacing))
    start = -((n - 1) * spacing) / 2.0
    for i in range(n):
        x = start + i * spacing
        apt.bar(m, side, x - size / 2, x + size / 2, y, y + height,
                0.0, out, colour, kind)


def corner_piers(m, width, depth, y0, y1, size, out, colour, kind=STONE,
                 x=0.0, z=0.0):
    for sx in (-1, 1):
        for sz in (-1, 1):
            px = x + sx * (width / 2 - size / 2 + out)
            pz = z + sz * (depth / 2 - size / 2 + out)
            m.box((px, (y0 + y1) / 2.0, pz), (size, y1 - y0, size),
                  colour, kind, cut=0.0)


def parapet(m, width, depth, y, height, colour, trim, kind=PLASTER,
            x=0.0, z=0.0, thickness=0.28, coping=True):
    if apt.LITE:
        for side in sides_of(width, depth, x, z):
            m.quad(side.p(-side.width / 2, y, 0.0), side.p(side.width / 2, y, 0.0),
                   side.p(side.width / 2, y + height, 0.0),
                   side.p(-side.width / 2, y + height, 0.0), side.out, colour, kind)
        return
    for side in sides_of(width, depth, x, z):
        apt.bar(m, side, -side.width / 2, side.width / 2, y, y + height,
                -thickness, 0.0, colour, kind)
        if coping:
            apt.bar(m, side, -side.width / 2 - 0.03, side.width / 2 + 0.03,
                    y + height, y + height + 0.13, -thickness - 0.05, 0.12,
                    trim, STONE)


def roof_slab(m, width, depth, y, colour, x=0.0, z=0.0, kind=ROOF, cut=0.0):
    m.quad((x - width / 2, y, z - depth / 2), (x + width / 2, y, z - depth / 2),
           (x + width / 2, y, z + depth / 2), (x - width / 2, y, z + depth / 2),
           (0, 1, 0), colour, kind, cut=cut)


def planter(m, rng, x, z, w, d, h, stone_col, leaf_col="#4f6838"):
    """A stone planter; its leaves use their own fixed seed so `_mid` keeps the shape."""
    if apt.LITE:
        return
    if isinstance(leaf_col, str):
        leaf_col = rgb(leaf_col)
    m.box((x, h / 2.0, z), (w, h, d), stone_col, STONE)
    m.box((x, h + 0.04, z), (w + 0.10, 0.09, d + 0.10), shade(stone_col, 0.72), STONE)
    m.box((x, h + 0.075, z), (w - 0.14, 0.05, d - 0.14), rgb("#4b3f32"), PLANT)
    clumps = max(1, int(w / 1.3))
    base = int(round(abs(x) * 100)) * 131 + int(round(abs(z) * 100)) * 17 \
        + int(round(w * 100)) * 7 + int(round(h * 100)) * 3
    for i in range(clumps):
        clump_rng = random.Random(base + i * 977)
        cx = x - w / 2.0 + (i + 0.5) * w / clumps + clump_rng.uniform(-0.10, 0.10)
        rad = clump_rng.uniform(0.34, 0.46)
        m.leaves(clump_rng, (cx, h + rad * 0.8, z + clump_rng.uniform(-0.08, 0.08)),
                 (rad, rad, rad * min(1.0, d / 1.0)), 70, leaf_col, 0.082)


def bollard(m, x, z, colour="#3c4042"):
    if apt.LITE:
        return
    if isinstance(colour, str):
        colour = rgb(colour)
    m.cylinder((x, 0.43, z), 0.075, 0.86, colour, TRIM, sides=8)
    m.cylinder((x, 0.88, z), 0.10, 0.08, shade(colour, 1.35), TRIM, sides=8)


def pavement(m, width, front_z, st, rng, depth=2.8):
    col = st["paving"]
    # dark joint bed then individually toned paving slabs
    m.box((0.0, 0.015, front_z + depth / 2.0), (width + 1.0, 0.05, depth),
          shade(col, 0.68), STONE)
    if apt.LITE:
        return
    cols = 5
    rows = 2
    for r in range(rows):
        for c in range(cols):
            x0 = -width / 2.0 + c * width / cols
            x1 = -width / 2.0 + (c + 1) * width / cols
            z0 = front_z + r * depth / rows
            z1 = front_z + (r + 1) * depth / rows
            tone = shade(col, rng.uniform(0.92, 1.08))
            m.box(((x0 + x1) / 2.0, 0.045, (z0 + z1) / 2.0),
                  (x1 - x0 - 0.035, 0.055, z1 - z0 - 0.035), tone, STONE)
    # kerb along the street edge
    m.box((0.0, 0.075, front_z + depth + 0.09),
          (width + 1.25, 0.15, 0.20), shade(st["base"], 0.92), STONE)


def roof_clutter(m, width, depth, top, st, rng, variant="shop"):
    rng = random.Random(int(st["seed"]) + 900)
    upper = st.get("upper", st["wall"])
    trim = st["trim"]
    metal = st["metal"]
    if apt.LITE:
        bx, bz = -width * 0.22, -depth * 0.16
        bsx, bsy, bsz = width * 0.26, 2.65, depth * 0.24
        m.box((bx, top + bsy / 2.0, bz), (bsx, bsy, bsz), upper, PLASTER)
        m.box((bx, top + bsy + 0.09, bz), (bsx + 0.18, 0.18, bsz + 0.18), trim, STONE)
        cx, cz = width * 0.05, depth * 0.08
        m.box((cx, top + 0.42 + 0.6, cz), (2.2, 1.2, 1.7), rgb("#a9aca8"), STONE)
        m.box((width * 0.07, top + 0.28, -depth * 0.02),
              (width * 0.20, 0.34, 0.42), rgb("#8d9193"), TRIM)
        if variant in ("shop", "deco"):
            tx, tz = width * 0.27, depth * 0.20
            m.cylinder((tx, top + 1.90, tz), 0.86, 1.80, rgb("#858a8b"), STONE, sides=8)
        if variant in ("glass", "deco"):
            ax, az = width * 0.40, -depth * 0.36
            h = 5.6 if variant == "glass" else 4.2
            m.cylinder((ax, top + h / 2.0, az), 0.055, h, rgb("#8c9092"), TRIM, sides=4)
        return
    # stair / lift head with a door
    bx, bz = -width * 0.22, -depth * 0.16
    bsx, bsy, bsz = width * 0.26, 2.65, depth * 0.24
    m.box((bx, top + bsy / 2.0, bz), (bsx, bsy, bsz), upper, PLASTER)
    m.box((bx, top + bsy + 0.09, bz), (bsx + 0.18, 0.18, bsz + 0.18), trim, STONE)
    m.box((bx, top + 1.05, bz + bsz / 2.0 + 0.035), (0.88, 2.02, 0.07),
          metal, TRIM)
    # air handlers with fans and ducts
    units = ((-0.02, 0.16, 2.0, 1.15, 1.55), (0.16, -0.12, 1.65, 1.0, 1.4))
    if variant in ("glass", "stone", "deco"):
        units = ((-0.03, 0.17, 2.6, 1.15, 1.7), (0.16, -0.10, 2.2, 1.05, 1.55),
                 (0.15, 0.18, 1.8, 0.9, 1.3))
    for ux, uz, sx, sy, sz in units:
        cx, cz = ux * width, uz * depth
        m.box((cx, top + 0.42 + sy / 2.0, cz), (sx, sy, sz), rgb("#a9aca8"), STONE)
        m.cylinder((cx, top + 0.42 + sy + 0.035, cz), min(sx, sz) * 0.31,
                   0.09, rgb("#54585a"), TRIM, sides=12)
        for dx in (-sx / 2.0 + 0.08, sx / 2.0 - 0.08):
            m.box((cx + dx, top + 0.32, cz), (0.12, 0.16, sz + 0.08),
                  rgb("#4b4e4f"), TRIM)
    # connecting ducts
    m.box((width * 0.07, top + 0.28, -depth * 0.02),
          (width * 0.20, 0.34, 0.42), rgb("#8d9193"), TRIM)
    # vents
    vent_count = 3 if apt.LITE else 9
    for _ in range(vent_count):
        x = rng.uniform(-width * 0.38, width * 0.38)
        z = rng.uniform(-depth * 0.32, depth * 0.38)
        h = rng.uniform(0.35, 0.85)
        m.cylinder((x, top + h / 2.0, z), 0.075, h, rgb("#77797a"), TRIM, sides=8)
        m.cylinder((x, top + h + 0.035, z), 0.15, 0.07, rgb("#54575a"), TRIM, sides=8)
    if variant in ("shop", "deco"):
        tx, tz = width * 0.27, depth * 0.20
        for dx in (-0.58, 0.58):
            for dz in (-0.58, 0.58):
                m.box((tx + dx, top + 0.58, tz + dz), (0.13, 1.16, 0.13),
                      metal, TRIM)
        m.cylinder((tx, top + 1.78, tz), 0.86, 1.62, rgb("#858a8b"), STONE, sides=16)
        m.cylinder((tx, top + 2.62, tz), 0.94, 0.10, rgb("#666a6c"), STONE, sides=16)
    if variant in ("glass", "deco"):
        ax, az = width * 0.40, -depth * 0.36
        h = 5.6 if variant == "glass" else 4.2
        m.cylinder((ax, top + h / 2.0, az), 0.055, h, rgb("#8c9092"), TRIM, sides=6)
        for dy in (0.4, 0.9, 1.45):
            m.box((ax, top + h - dy, az), (0.75, 0.04, 0.04), rgb("#8c9092"), TRIM)


def build_shop_row(m, st, rng):
    w, d = st["width"], st["depth"]
    g, fh, floors = st["ground_h"], st["floor_h"], st["floors"]
    top = g + (floors - 1) * fh
    sides = sides_of(w, d)
    front, back, right, left = sides[0], sides[2], sides[1], sides[3]
    wall_col, trim, frame, metal = st["wall"], st["trim"], st["frame"], st["metal"]
    base_col = st["base"]
    # ground front piers and sign storey
    margin, pier_w = 0.55, 0.55
    step = (w - 2.0 * margin) / 3.0
    centers = [-w / 2.0 + margin + (i + 0.5) * step for i in range(3)]
    half = (step - pier_w) / 2.0
    openings = [(c - half, c + half) for c in centers]
    last = -w / 2.0
    for a, b in openings:
        wall(m, front, last, a, 0.0, 3.12, wall_col, BRICK)
        apt.bar(m, front, last, a, 0.0, 0.50, 0.0, 0.075,
                shade(base_col, 0.82), STONE)
        last = b
    wall(m, front, last, w / 2.0, 0.0, 3.12, wall_col, BRICK)
    apt.bar(m, front, last, w / 2.0, 0.0, 0.50, 0.0, 0.075,
            shade(base_col, 0.82), STONE)
    wall(m, front, -w / 2.0, w / 2.0, 3.12, g, wall_col, BRICK)
    modes = ("right", "center", "left")
    signs = (st["sign1"], st["sign2"], st["sign3"])
    names = ("CAFE", "MARKET", "BOOKS")
    awnings = (st["awning1"], None, st["awning2"])
    for i, (a, b) in enumerate(openings):
        shop_unit(m, front, rng, a + 0.04, b - 0.04, g, st, modes[i],
                  signs[i], awning_col=awnings[i], sign_name=names[i])
        if i in (0, 2):
            wx = a - 0.27 if i == 0 else b + 0.19
            m.box((wx, 3.55, d / 2.0 + 0.37), (0.07, 0.60, 0.56), signs[i], TRIM)
            m.box((wx, 3.86, d / 2.0 + 0.16), (0.04, 0.05, 0.32), metal, TRIM)
    # upper front floor
    grid_floor(m, front, rng, g, top, 4, 0.60, 1.22, 0.92, 0.56, 0.24,
               wall_col, BRICK, frame, trim, trim, STONE, leaves=2, transom=True)
    # ground and upper sides/back
    for side in (right, left):
        grid_floor(m, side, rng, 0.0, g, 2, 1.25, 1.40, 1.05, 0.72, 0.26,
                   wall_col, BRICK, frame, trim, trim, STONE, leaves=2)
        apt.bar(m, side, -side.width / 2.0, side.width / 2.0, 0.0, 0.50,
                0.0, 0.075, shade(base_col, 0.82), STONE)
    grid_floor(m, back, rng, 0.0, g, 3, 0.85, 1.02, 1.08, 0.76, 0.26,
               wall_col, BRICK, frame, trim, trim, STONE, leaves=2, skip={1})
    apt.bar(m, back, -back.width / 2.0, back.width / 2.0, 0.0, 0.50,
            0.0, 0.075, shade(base_col, 0.82), STONE)
    # rear service door and meters
    bc = 0.0
    apt.bar(m, back, bc - 0.56, bc + 0.56, 0.0, 2.42, 0.0, 0.07, metal, TRIM)
    apt.bar(m, back, bc - 0.44, bc + 0.44, 0.10, 2.30, 0.07, 0.10,
            shade(metal, 1.35), TRIM)
    apt.bar(m, back, bc - 0.72, bc + 0.72, 2.42, 2.54, 0.0, 0.45, trim, STONE)
    for mx in (-1.55, 1.55):
        apt.bar(m, back, mx - 0.27, mx + 0.27, 1.25, 1.78, 0.0, 0.12,
                rgb("#8f9394"), TRIM)
        apt.bar(m, back, mx - 0.20, mx + 0.20, 1.33, 1.70, 0.12, 0.135,
                rgb("#4c5052"), TRIM)
    for side in (right, left, back):
        for fl in range(1, floors):
            bays = 3 if side.width < 14.0 else 4
            grid_floor(m, side, rng, g, top, bays, 0.78, 1.15, 0.92, 0.58,
                       0.24, wall_col, BRICK, frame, trim, trim, STONE,
                       leaves=2, transom=True)
    # string course, downpipes and cornice
    perimeter_band(m, sides, g - 0.10, g + 0.11, 0.0, 0.13, trim, STONE, 0.03)
    for side in sides:
        x = side.width / 2.0 - 0.32
        apt.bar(m, side, x, x + 0.11, 0.25, top, 0.0, 0.11,
                shade(metal, 1.45), TRIM)
        if not apt.LITE:
            for k in range(4):
                yy = 0.8 + k * 2.0
                apt.bar(m, side, x - 0.03, x + 0.14, yy, yy + 0.06, 0.0, 0.13,
                        metal, TRIM)
        dentils(m, side, top - 0.68, out=0.16, colour=trim, spacing=0.48)
    for y0, y1, out in ((top - 0.56, top - 0.44, 0.12),
                        (top - 0.42, top - 0.30, 0.24),
                        (top - 0.28, top - 0.16, 0.36)):
        perimeter_band(m, sides, y0, y1, 0.0, out, trim, STONE)
    parapet(m, w, d, top, 0.68, wall_col, trim, BRICK)
    roof_slab(m, w, d, top, st["roof"])
    roof_clutter(m, w, d, top, st, rng, variant="shop")
    # forecourt
    pavement(m, w, d / 2.0, st, rng, depth=2.65)
    for x in (-w / 2.0 + 0.32, w / 2.0 - 0.32):
        bollard(m, x, d / 2.0 + 2.30)
    planter(m, rng, -w / 2.0 + 0.95, d / 2.0 + 0.62, 1.35, 0.72, 0.56,
            shade(base_col, 0.90))
    planter(m, rng, w / 2.0 - 0.95, d / 2.0 + 0.62, 1.35, 0.72, 0.56,
            shade(base_col, 0.90))


def build_shop_arcade(m, st, rng):
    w, d = st["width"], st["depth"]
    g, fh, floors = st["ground_h"], st["floor_h"], st["floors"]
    top = g + (floors - 1) * fh
    recess = 1.85
    sides = sides_of(w, d)
    gsides = sides_of(w, d - recess, 0.0, -recess / 2.0)
    front, back, right, left = sides[0], sides[2], sides[1], sides[3]
    gfront, gback, gright, gleft = gsides[0], gsides[2], gsides[1], gsides[3]
    wall_col, trim, frame, metal = st["wall"], st["trim"], st["frame"], st["metal"]
    base_col = st["base"]
    # recessed ground floor wall with three shop units
    margin, pier_w = 0.55, 0.55
    step = (w - 2.0 * margin) / 3.0
    centers = [-w / 2.0 + margin + (i + 0.5) * step for i in range(3)]
    half = (step - pier_w) / 2.0
    openings = [(c - half, c + half) for c in centers]
    last = -w / 2.0
    for a, b in openings:
        wall(m, gfront, last, a, 0.0, 3.10, base_col, STONE)
        last = b
    wall(m, gfront, last, w / 2.0, 0.0, 3.10, base_col, STONE)
    wall(m, gfront, -w / 2.0, w / 2.0, 3.10, g, wall_col, PLASTER)
    modes = ("right", "center", "left")
    signs = (st["sign1"], st["sign2"], st["sign3"])
    names = ("BOOKS", "DELI", "SHOES")
    for i, (a, b) in enumerate(openings):
        shop_unit(m, gfront, rng, a + 0.04, b - 0.04, g, st, modes[i], signs[i],
                  board=False)
    # shop signs sit on the outer fascia, in front of the columns
    for i, c in enumerate(centers):
        half_w = half - 0.10
        sign_board(m, front, c - half_w, c + half_w, signs[i], trim, names[i],
                   board_d=(0.03, 0.19), trim_d=(0.0, 0.23), text_d=(0.19, 0.222))
    # stone columns along the front edge, on the piers between the shops
    col_x = (-w / 2.0 + 0.31, (openings[0][1] + openings[1][0]) / 2.0,
             (openings[1][1] + openings[2][0]) / 2.0, w / 2.0 - 0.31)
    col_col = shade(base_col, 0.88)
    for x in col_x:
        z = d / 2.0 - 0.31
        m.box((x, 2.0, z), (0.62, 4.0, 0.62), col_col, STONE)
        m.box((x, 0.22, z), (0.80, 0.44, 0.80), shade(base_col, 0.74), STONE)
        m.box((x, 4.17, z), (0.82, 0.30, 0.82), trim, STONE)
        m.box((x, 3.96, z), (0.72, 0.14, 0.72), shade(base_col, 0.78), STONE)
    # soffit and beams under the upper floor
    y_soffit = g - 0.04
    z_rec = d / 2.0 - recess
    m.quad((-w / 2.0, y_soffit, z_rec), (w / 2.0, y_soffit, z_rec),
           (w / 2.0, y_soffit, d / 2.0), (-w / 2.0, y_soffit, d / 2.0),
           (0, -1, 0), shade(trim, 0.86), PLASTER)
    for zz in (z_rec + 0.38, z_rec + recess * 0.5, d / 2.0 - 0.38):
        m.box((0.0, g - 0.16, zz), (w, 0.24, 0.22), shade(base_col, 0.82), STONE)
    # arcade floor strip
    m.box((0.0, 0.04, d / 2.0 - recess / 2.0), (w, 0.08, recess),
          shade(st["paving"], 0.86), STONE)
    # upper floors front and all sides
    grid_floor(m, front, rng, g, g + fh, 4, 0.62, 1.10, 0.88, 0.56, 0.25,
               wall_col, PLASTER, frame, trim, trim, STONE, leaves=2,
               transom=True, shutter_col=st["shutter"])
    for fl in range(2, floors):
        grid_floor(m, front, rng, g + (fl - 1) * fh, g + fl * fh, 4, 0.62,
                   1.10, 0.88, 0.56, 0.25, wall_col, PLASTER, frame, trim,
                   trim, STONE, leaves=2, transom=True, shutter_col=st["shutter"])
    for side in (right, left):
        grid_floor(m, side, rng, 0.0, g, 2, 1.25, 1.35, 1.05, 0.72, 0.28,
                   base_col, STONE, frame, trim, trim, STONE, leaves=2)
        for fl in range(1, floors):
            grid_floor(m, side, rng, g + (fl - 1) * fh, g + fl * fh, 3, 0.80,
                       1.10, 0.88, 0.56, 0.25, wall_col, PLASTER, frame,
                       trim, trim, STONE, leaves=2, transom=True,
                       shutter_col=st["shutter"])
    grid_floor(m, back, rng, 0.0, g, 3, 0.85, 1.15, 1.05, 0.72, 0.28,
               base_col, STONE, frame, trim, trim, STONE, leaves=2, skip={1})
    # back service door
    apt.bar(m, back, -0.56, 0.56, 0.0, 2.35, 0.0, 0.08, metal, TRIM)
    apt.bar(m, back, -0.72, 0.72, 2.35, 2.48, 0.0, 0.42, trim, STONE)
    for fl in range(1, floors):
        grid_floor(m, back, rng, g + (fl - 1) * fh, g + fl * fh, 3, 0.85,
                   1.05, 0.88, 0.56, 0.25, wall_col, PLASTER, frame, trim,
                   trim, STONE, leaves=2, transom=True, shutter_col=st["shutter"])
    # string courses and cornice
    perimeter_band(m, sides, g - 0.04, g + 0.20, 0.0, 0.16, trim, STONE, 0.05)
    perimeter_band(m, sides, top - fh - 0.07, top - fh + 0.07, 0.0, 0.10,
                   trim, STONE, 0.02)
    for side in sides:
        dentils(m, side, top - 0.66, out=0.20, colour=trim, spacing=0.50)
    for y0, y1, out in ((top - 0.54, top - 0.42, 0.14),
                        (top - 0.40, top - 0.28, 0.28),
                        (top - 0.26, top - 0.14, 0.42)):
        perimeter_band(m, sides, y0, y1, 0.0, out, trim, STONE)
    parapet(m, w, d, top, 0.78, wall_col, trim, PLASTER)
    roof_slab(m, w, d, top, st["roof"])
    roof_clutter(m, w, d, top, st, rng, variant="shop")
    # forecourt, two planters and bollards
    pavement(m, w, d / 2.0, st, rng, depth=2.9)
    for x in (-w / 2.0 + 0.32, -2.5, 2.5, w / 2.0 - 0.32):
        bollard(m, x, d / 2.0 + 2.52)
    planter(m, rng, -w / 2.0 + 1.10, d / 2.0 + 0.58, 1.45, 0.75, 0.58,
            shade(base_col, 0.86))
    planter(m, rng, w / 2.0 - 1.10, d / 2.0 + 0.58, 1.45, 0.75, 0.58,
            shade(base_col, 0.86))


def build_office_stone(m, st, rng):
    w, d = st["width"], st["depth"]
    g, fh, floors = st["ground_h"], st["floor_h"], st["floors"]
    top = g + (floors - 1) * fh
    base_top = g + fh
    sides = sides_of(w, d)
    front, back, right, left = sides[0], sides[2], sides[1], sides[3]
    wall_col, base_col = st["wall"], st["stone"]
    trim, frame, metal = st["trim"], st["frame"], st["metal"]
    # ground front: 4 tall stone-framed windows around a central portal
    edge = 0.55
    step = (w - 2.0 * edge) / 5.0
    for i in range(5):
        bx0 = -w / 2.0 + edge + i * step
        bx1 = bx0 + step
        c = (bx0 + bx1) / 2.0
        if i == 2:
            ox0, ox1, oy0, oy1 = c - 1.12, c + 1.12, 0.03, 3.62
            bay_wall(m, front, bx0, bx1, 0.0, g, oy0, oy1, ox0, ox1,
                     base_col, STONE)
            glazed_door(m, front, rng, ox0, ox1, oy0, oy1, 0.40, st["bronze"],
                        st["bronze"], trim, transom_y=2.88, leaves=2,
                        plain=True, kick=0.28, handle_col=rgb("#c8b071"))
            # stepped stone portal and keystone
            for a, b in ((ox0 - 0.30, ox0), (ox1, ox1 + 0.30)):
                apt.bar(m, front, a, b, 0.0, 3.90, 0.0, 0.20, trim, STONE)
                apt.bar(m, front, a - 0.07, b + 0.07, 0.0, 0.42, 0.0, 0.27,
                        shade(trim, 0.86), STONE)
            apt.bar(m, front, ox0 - 0.40, ox1 + 0.40, 3.62, 4.10, 0.0, 0.24,
                    trim, STONE)
            apt.bar(m, front, ox0 - 0.46, ox1 + 0.46, 4.08, 4.18, 0.0, 0.30,
                    shade(trim, 0.88), STONE)
            apt.bar(m, front, c - 0.20, c + 0.20, 3.52, 4.20, 0.0, 0.30,
                    shade(trim, 0.94), STONE)
            for sx in (ox0 - 0.48, ox1 + 0.48):
                apt.bar(m, front, sx - 0.09, sx + 0.09, 2.42, 2.78, 0.0, 0.16,
                        rgb("#d8ccb2"), TRIM)
                apt.bar(m, front, sx - 0.04, sx + 0.04, 2.50, 2.68, 0.16, 0.22,
                        rgb("#e3d2a4"), TRIM)
        else:
            ox0, ox1, oy0, oy1 = c - 0.78, c + 0.78, 1.10, 3.78
            bay_wall(m, front, bx0, bx1, 0.0, g, oy0, oy1, ox0, ox1,
                     base_col, STONE)
            window_unit(m, front, rng, ox0, ox1, oy0, oy1, 0.34, frame,
                        trim, trim, STONE, leaves=2, transom=True, sill=True,
                        lintel=True, frame_kind=TRIM)
            apt.bar(m, front, c - 0.15, c + 0.15, oy1, oy1 + 0.25, 0.0, 0.14,
                    shade(trim, 0.92), STONE)
    # stone ground sides and back
    for side in (right, left):
        grid_floor(m, side, rng, 0.0, g, 3, 1.05, 1.38, 1.10, 0.82, 0.34,
                   base_col, STONE, frame, trim, trim, STONE, leaves=2)
    grid_floor(m, back, rng, 0.0, g, 3, 0.95, 1.25, 1.10, 0.82, 0.34,
               base_col, STONE, frame, trim, trim, STONE, leaves=2, skip={1})
    # rear service door, meters and pipes
    apt.bar(m, back, -0.58, 0.58, 0.0, 2.55, 0.0, 0.09, metal, TRIM)
    apt.bar(m, back, -0.44, 0.44, 0.12, 2.40, 0.09, 0.12, shade(metal, 1.3), TRIM)
    apt.bar(m, back, -0.76, 0.76, 2.55, 2.70, 0.0, 0.50, trim, STONE)
    for mx in (-1.70, 1.70):
        apt.bar(m, back, mx - 0.32, mx + 0.32, 1.30, 1.92, 0.0, 0.15,
                rgb("#8f9394"), TRIM)
        apt.bar(m, back, mx - 0.24, mx + 0.24, 1.40, 1.82, 0.15, 0.17,
                rgb("#4c5052"), TRIM)
    # second floor (still stone)
    grid_floor(m, front, rng, g, base_top, 5, 0.62, 1.42, 0.98, 0.64, 0.30,
               base_col, STONE, frame, trim, trim, STONE, leaves=2)
    for side in (right, left):
        grid_floor(m, side, rng, g, base_top, 4, 0.85, 1.28, 0.98, 0.64, 0.30,
                   base_col, STONE, frame, trim, trim, STONE, leaves=2)
    grid_floor(m, back, rng, g, base_top, 4, 0.85, 1.28, 0.98, 0.64, 0.30,
               base_col, STONE, frame, trim, trim, STONE, leaves=2)
    # belt courses around the stone base
    perimeter_band(m, sides, g - 0.12, g + 0.12, 0.0, 0.14, trim, STONE, 0.04)
    for side in sides:
        dentils(m, side, base_top - 0.32, out=0.15, colour=trim, spacing=0.50)
    for y0, y1, out in ((base_top - 0.20, base_top - 0.05, 0.16),
                        (base_top - 0.03, base_top + 0.12, 0.30),
                        (base_top + 0.14, base_top + 0.25, 0.40)):
        perimeter_band(m, sides, y0, y1, 0.0, out, trim, STONE)
    # brick upper storeys
    for fl in range(2, floors):
        y0 = g + (fl - 1) * fh
        y1 = y0 + fh
        grid_floor(m, front, rng, y0, y1, 5, 0.62, 1.20, 0.96, 0.60, 0.26,
                   wall_col, BRICK, frame, trim, trim, STONE, leaves=2)
        grid_floor(m, back, rng, y0, y1, 5, 0.62, 1.20, 0.96, 0.60, 0.26,
                   wall_col, BRICK, frame, trim, trim, STONE, leaves=2)
        for side in (right, left):
            grid_floor(m, side, rng, y0, y1, 4, 0.85, 1.15, 0.96, 0.60, 0.26,
                       wall_col, BRICK, frame, trim, trim, STONE, leaves=2)
    # stone corner piers
    corner_piers(m, w, d, 0.0, base_top, 0.58, 0.07, base_col, STONE)
    corner_piers(m, w, d, base_top, top, 0.52, 0.06, base_col, STONE)
    # downpipes on sides and back
    for side in (right, left, back):
        x = side.width / 2.0 - 0.62
        apt.bar(m, side, x, x + 0.11, 0.3, top, 0.0, 0.12,
                shade(metal, 1.45), TRIM)
    # top cornice and parapet
    for side in sides:
        dentils(m, side, top - 0.72, out=0.18, colour=trim, spacing=0.46)
    for y0, y1, out in ((top - 0.60, top - 0.46, 0.12),
                        (top - 0.44, top - 0.30, 0.26),
                        (top - 0.28, top - 0.14, 0.40)):
        perimeter_band(m, sides, y0, y1, 0.0, out, trim, STONE)
    parapet(m, w, d, top, 0.86, base_col, trim, STONE)
    roof_slab(m, w, d, top, st["roof"])
    roof_clutter(m, w, d, top, st, rng, variant="stone")
    # forecourt, steps, planters and bollards
    pavement(m, w, d / 2.0, st, rng, depth=3.15)
    for i, (sw, sh, sd) in enumerate(((3.6, 0.10, 0.62), (4.1, 0.20, 0.48))):
        m.box((0.0, 0.10 + sh / 2.0, d / 2.0 + 0.62 - sd / 2.0),
              (sw, sh, sd), shade(st["paving"], 0.94), STONE)
    planter(m, rng, -w / 2.0 + 1.55, d / 2.0 + 0.66, 1.75, 0.82, 0.62,
            shade(base_col, 0.88))
    planter(m, rng, w / 2.0 - 1.55, d / 2.0 + 0.66, 1.75, 0.82, 0.62,
            shade(base_col, 0.88))
    for x in (-w / 2.0 + 0.35, -4.8, 4.8, w / 2.0 - 0.35):
        bollard(m, x, d / 2.0 + 2.78)


def build_office_glass(m, st, rng):
    w, d = st["width"], st["depth"]
    g, fh, floors = st["ground_h"], st["floor_h"], st["floors"]
    podium_h = st["podium_h"]
    tw, td = st["tower_w"], st["tower_d"]
    top = podium_h + floors * fh
    sides = sides_of(w, d)
    front, back, right, left = sides[0], sides[2], sides[1], sides[3]
    wall_col, trim, frame, metal = st["wall"], st["trim"], st["frame"], st["metal"]
    spandrel = st["spandrel"]
    # podium ground floor: five stone-framed bays, glazed double-height lobby in the middle
    edge = 0.58
    step = (w - 2.0 * edge) / 5.0
    for i in range(5):
        bx0 = -w / 2.0 + edge + i * step
        bx1 = bx0 + step
        c = (bx0 + bx1) / 2.0
        if i == 2:
            ox0, ox1, oy0, oy1 = c - 1.16, c + 1.16, 0.03, 4.48
            bay_wall(m, front, bx0, bx1, 0.0, g, oy0, oy1, ox0, ox1,
                     wall_col, STONE)
            glazed_door(m, front, rng, ox0, ox1, oy0, oy1, 0.44, frame,
                        frame, trim, transom_y=3.06, leaves=2, plain=True,
                        kick=0.26, handle_col=rgb("#c8b071"))
        elif i in (1, 3):
            ox0, ox1, oy0, oy1 = c - 1.32, c + 1.32, 0.46, 4.48
            bay_wall(m, front, bx0, bx1, 0.0, g, oy0, oy1, ox0, ox1,
                     wall_col, STONE)
            glazed(m, front, rng, ox0, ox1, oy0, oy1, 0.36, frame, trim,
                   trim, STONE, leaves=4, transom=False, plain=True,
                   frame_w=0.075, frame_depth=0.085)
        else:
            ox0, ox1, oy0, oy1 = c - 1.08, c + 1.08, 1.02, 4.20
            bay_wall(m, front, bx0, bx1, 0.0, g, oy0, oy1, ox0, ox1,
                     wall_col, STONE)
            window_unit(m, front, rng, ox0, ox1, oy0, oy1, 0.34, frame,
                        trim, trim, STONE, leaves=2, transom=True, sill=True,
                        lintel=True)
    # ground sides and back
    for side in (right, left):
        grid_floor(m, side, rng, 0.0, g, 4, 0.80, 1.90, 1.08, 0.88, 0.32,
                   wall_col, STONE, frame, trim, trim, STONE, leaves=3)
    grid_floor(m, back, rng, 0.0, g, 4, 0.80, 1.80, 1.08, 0.88, 0.32,
               wall_col, STONE, frame, trim, trim, STONE, leaves=3, skip={1})
    # rear service door and meters
    apt.bar(m, back, -0.66, 0.66, 0.0, 2.75, 0.0, 0.10, metal, TRIM)
    apt.bar(m, back, -0.50, 0.50, 0.14, 2.58, 0.10, 0.13, shade(metal, 1.4), TRIM)
    apt.bar(m, back, -0.88, 0.88, 2.75, 2.92, 0.0, 0.55, trim, STONE)
    for mx in (-2.0, 2.0):
        apt.bar(m, back, mx - 0.35, mx + 0.35, 1.35, 2.00, 0.0, 0.16,
                rgb("#8f9394"), TRIM)
        apt.bar(m, back, mx - 0.27, mx + 0.27, 1.45, 1.90, 0.16, 0.185,
                rgb("#4c5052"), TRIM)
    # podium second floor
    grid_floor(m, front, rng, g, podium_h, 5, 0.58, 2.18, 0.70, 0.70, 0.30,
               wall_col, STONE, frame, trim, trim, STONE, leaves=3)
    grid_floor(m, back, rng, g, podium_h, 4, 0.80, 1.85, 0.70, 0.70, 0.30,
               wall_col, STONE, frame, trim, trim, STONE, leaves=3)
    for side in (right, left):
        grid_floor(m, side, rng, g, podium_h, 4, 0.80, 1.85, 0.70, 0.70, 0.30,
                   wall_col, STONE, frame, trim, trim, STONE, leaves=3)
    # stone corner piers seal the podium corners from ground to cornice
    corner_piers(m, w, d, 0.0, podium_h, 0.74, 0.07, wall_col, STONE)
    # stone belt at lobby level and podium cornice
    perimeter_band(m, sides, g - 0.14, g + 0.14, 0.0, 0.14, trim, STONE, 0.04)
    for side in sides:
        dentils(m, side, podium_h - 0.32, out=0.15, colour=trim, spacing=0.52)
    for y0, y1, out in ((podium_h - 0.20, podium_h - 0.05, 0.16),
                        (podium_h - 0.03, podium_h + 0.12, 0.30),
                        (podium_h + 0.14, podium_h + 0.25, 0.40)):
        perimeter_band(m, sides, y0, y1, 0.0, out, trim, STONE)
    # front entrance canopy with soffit lights
    m.box((0.0, 4.66, d / 2.0 + 1.10), (7.8, 0.16, 2.20), metal, TRIM)
    m.box((0.0, 4.78, d / 2.0 + 1.88), (7.9, 0.10, 0.16), trim, STONE)
    for lx in (-2.6, -0.9, 0.9, 2.6):
        m.box((lx, 4.555, d / 2.0 + 1.05), (0.52, 0.035, 0.30),
              rgb("#d8cba8"), TRIM)
    # podium roof terrace, parapet, planting and service boxes
    roof_slab(m, w, d, podium_h, st["roof"])
    parapet(m, w, d, podium_h, 0.92, wall_col, trim, STONE)
    for sx in (-1, 1):
        planter(m, rng, sx * 6.35, (td / 2.0 + d / 2.0) / 2.0, 2.35, 0.56,
                0.46, shade(st["stone"], 0.90))
        for sz in (-2.9, 2.9):
            m.box((sx * (tw / 2.0 + w / 2.0) / 2.0, podium_h + 0.45, sz),
                  (1.05, 0.90, 1.55), rgb("#a9aca8"), STONE)
            m.cylinder((sx * (tw / 2.0 + w / 2.0) / 2.0, podium_h + 0.93, sz),
                       0.36, 0.09, rgb("#54585a"), TRIM, sides=12)
    # tower curtain wall
    tsides = sides_of(tw, td)
    corner_piers(m, tw, td, podium_h, top, 0.86, 0.12, wall_col, STONE)
    for side in tsides:
        bays = 5 if side.index % 2 == 0 else 4
        margin = 0.72
        step = (side.width - 2.0 * margin) / bays
        # continuous vertical fins at bay lines (skipped on the mid mesh)
        if not apt.LITE:
            for i in range(1, bays):
                x = -side.width / 2.0 + margin + i * step
                apt.bar(m, side, x - 0.085, x + 0.085, podium_h, top,
                        -0.02, 0.20, shade(frame, 0.94), TRIM)
        for fl in range(floors):
            y0 = podium_h + fl * fh
            y1 = y0 + fh
            gy0, gy1 = y0 + 0.98, y0 + 3.56
            if apt.LITE:
                # one spandrel panel per floor, then flush glass panels
                wall(m, side, -side.width / 2.0, side.width / 2.0, y0, y1,
                     spandrel, TRIM)
                for i in range(bays):
                    c = -side.width / 2.0 + margin + (i + 0.5) * step
                    a, b = c - step / 2.0 + 0.085, c + step / 2.0 - 0.085
                    plain = rng.random() < 0.82
                    seed = periodic_seed(rng, plain)
                    m.quad(side.p(a, gy0, 0.03), side.p(b, gy0, 0.03),
                           side.p(b, gy1, 0.03), side.p(a, gy1, 0.03),
                           side.out, rgb("#59636b"), GLASS, seed=seed)
                continue
            # spandrel band and slab edge, sealed from floor line to floor line
            apt.bar(m, side, -side.width / 2.0 + 0.35, side.width / 2.0 - 0.35,
                    y0, y0 + 0.96, -0.02, 0.12, spandrel, TRIM)
            apt.bar(m, side, -side.width / 2.0 + 0.35, side.width / 2.0 - 0.35,
                    y0 + 0.94, y0 + 1.02, -0.02, 0.155, shade(frame, 0.88), TRIM)
            apt.bar(m, side, -side.width / 2.0 + 0.35, side.width / 2.0 - 0.35,
                    y0 + 3.50, y0 + 3.60, -0.02, 0.11, shade(spandrel, 1.18), TRIM)
            for i in range(bays):
                c = -side.width / 2.0 + margin + (i + 0.5) * step
                a, b = c - step / 2.0 + 0.085, c + step / 2.0 - 0.085
                plain = rng.random() < 0.82
                seed = periodic_seed(rng, plain)
                # flush glass between the fins and spandrels, plus one slim mullion
                m.quad(side.p(a, gy0, -0.04), side.p(b, gy0, -0.04),
                       side.p(b, gy1, -0.04), side.p(a, gy1, -0.04),
                       side.out, rgb("#59636b"), GLASS, seed=seed)
                mid = (a + b) / 2.0
                apt.bar(m, side, mid - 0.03, mid + 0.03, gy0, gy1,
                        -0.04, 0.02, shade(frame, 0.92), TRIM)
    # tower roof, mechanical screen and mast
    roof_slab(m, tw, td, top, st["roof"])
    parapet(m, tw, td, top, 1.05, wall_col, trim, STONE)
    pw, pd, px, pz = 7.4, 4.9, -0.65, -0.4
    m.box((px, top + 1.75, pz), (pw, 3.50, pd), shade(wall_col, 0.92), STONE)
    m.box((px, top + 3.58, pz), (pw + 0.24, 0.20, pd + 0.24), trim, STONE)
    for side in sides_of(pw, pd, px, pz):
        apt.bar(m, side, -side.width / 2.0 + 0.22, side.width / 2.0 - 0.22,
                top + 0.45, top + 3.10, 0.0, 0.05, shade(metal, 0.90), TRIM)
        slats = 3 if apt.LITE else 8
        for k in range(slats):
            yy = top + 0.55 + k * (2.45 / max(1, slats - 1))
            apt.bar(m, side, -side.width / 2.0 + 0.30, side.width / 2.0 - 0.30,
                    yy, yy + 0.10, 0.05, 0.11, shade(metal, 1.55), TRIM)
    for ux, uz in ((5.1, 2.2), (5.1, -2.4)):
        m.box((ux, top + 0.78, uz), (2.0, 1.30, 1.65), rgb("#a9aca8"), STONE)
        m.cylinder((ux, top + 1.46, uz), 0.48, 0.10, rgb("#54585a"), TRIM, sides=12)
    ax, az = 5.7, -4.7
    mast_base = top + 1.05
    mast_h = 8.5
    m.cylinder((ax, mast_base + mast_h / 2.0, az), 0.095, mast_h,
               rgb("#8c9092"), TRIM, sides=6)
    for dy in (1.6, 2.8, 4.1, 5.4):
        m.box((ax, mast_base + mast_h - dy, az), (1.05, 0.06, 0.06),
              rgb("#8c9092"), TRIM)
    m.box((ax, mast_base + mast_h + 0.08, az), (0.18, 0.18, 0.18),
          rgb("#a13c32"), TRIM)
    # forecourt, steps, planters and bollards
    pavement(m, w, d / 2.0, st, rng, depth=3.3)
    for i, (sw, sh, sd) in enumerate(((4.0, 0.10, 0.66), (4.6, 0.20, 0.48))):
        m.box((0.0, 0.10 + sh / 2.0, d / 2.0 + 0.68 - sd / 2.0),
              (sw, sh, sd), shade(st["paving"], 0.94), STONE)
    planter(m, rng, -w / 2.0 + 1.70, d / 2.0 + 0.72, 1.85, 0.84, 0.60,
            shade(wall_col, 0.88))
    planter(m, rng, w / 2.0 - 1.70, d / 2.0 + 0.72, 1.85, 0.84, 0.60,
            shade(wall_col, 0.88))
    for x in (-w / 2.0 + 0.36, -5.2, 5.2, w / 2.0 - 0.36):
        bollard(m, x, d / 2.0 + 2.92)


def deco_floor(m, side, rng, y0, y1, bays, edge, pier_w, st,
               spandrel_h=0.82, head_off=0.50, depth=0.24, leaves=2):
    wall_col, trim, frame = st["wall"], st["trim"], st["frame"]
    spandrel, bronze = st["spandrel"], st["bronze"]
    width = side.width
    step = (width - 2.0 * edge) / bays
    half = (step - pier_w) / 2.0
    openings = []
    for i in range(bays):
        c = -width / 2.0 + edge + (i + 0.5) * step
        openings.append((c - half, c + half))
    win_y0, win_y1 = y0 + spandrel_h, y1 - head_off
    if apt.LITE:
        wall(m, side, -width / 2.0, width / 2.0, y0, y1, wall_col, STONE)
        wall(m, side, -width / 2.0, width / 2.0, y0, win_y0, spandrel, BRICK, d=0.012)
        for a, b in openings:
            seed = periodic_seed(rng, False)
            m.quad(side.p(a + 0.02, win_y0, 0.03), side.p(b - 0.02, win_y0, 0.03),
                   side.p(b - 0.02, win_y1, 0.03), side.p(a + 0.02, win_y1, 0.03),
                   side.out, rgb("#59636b"), GLASS, seed=seed)
        return
    last = -width / 2.0
    for a, b in openings:
        wall(m, side, last, a, y0, win_y1, wall_col, STONE)
        last = b
    wall(m, side, last, width / 2.0, y0, win_y1, wall_col, STONE)
    wall(m, side, -width / 2.0, width / 2.0, win_y1, y1, wall_col, STONE)
    for a, b in openings:
        wall(m, side, a, b, y0, win_y0, spandrel, BRICK)
        window_unit(m, side, rng, a + 0.02, b - 0.02, win_y0, win_y1, depth,
                    frame, trim, trim, STONE, leaves=leaves, transom=False,
                    sill=False, lintel=False)
    # one continuous bronze sill line across the floor instead of a bar per window
    apt.bar(m, side, -width / 2.0 + edge, width / 2.0 - edge, win_y0 - 0.20,
            win_y0 - 0.10, 0.0, 0.065, bronze, TRIM)


def build_office_deco(m, st, rng):
    w, d = st["width"], st["depth"]
    g, fh = st["ground_h"], st["floor_h"]
    top = g + 12 * fh  # 13 floors: ground plus 12 upper
    sides = sides_of(w, d)
    front, back, right, left = sides[0], sides[2], sides[1], sides[3]
    wall_col, base_col = st["wall"], st["base"]
    trim, frame, metal, bronze = st["trim"], st["frame"], st["metal"], st["bronze"]
    # ground floor front: stone bays around a stepped bronze-and-stone portal
    edge = 0.60
    step = (w - 2.0 * edge) / 5.0
    for i in range(5):
        bx0 = -w / 2.0 + edge + i * step
        bx1 = bx0 + step
        c = (bx0 + bx1) / 2.0
        if i == 2:
            ox0, ox1, oy0, oy1 = c - 1.14, c + 1.14, 0.03, 3.74
            bay_wall(m, front, bx0, bx1, 0.0, g, oy0, oy1, ox0, ox1,
                     base_col, STONE)
            glazed_door(m, front, rng, ox0, ox1, oy0, oy1, 0.42, bronze,
                        bronze, trim, transom_y=2.84, leaves=2, plain=True,
                        kick=0.27, handle_col=rgb("#c8b071"))
            # two-step stone surround with bronze inlay strips
            for a, b in ((ox0 - 0.32, ox0), (ox1, ox1 + 0.32)):
                apt.bar(m, front, a, b, 0.0, 3.98, 0.0, 0.21, trim, STONE)
                apt.bar(m, front, a - 0.20, b + 0.20, 0.0, 3.80, 0.0, 0.13,
                        shade(base_col, 0.92), STONE)
            apt.bar(m, front, ox0 - 0.42, ox1 + 0.42, 3.74, 4.16, 0.0, 0.24,
                    trim, STONE)
            apt.bar(m, front, ox0 - 0.70, ox1 + 0.70, 4.16, 4.46, 0.0, 0.31,
                    shade(trim, 0.93), STONE)
            for sx in (ox0 - 0.16, ox1 + 0.16):
                apt.bar(m, front, sx - 0.045, sx + 0.045, 0.25, 3.70,
                        0.21, 0.235, bronze, TRIM)
            for sx in (ox0 - 0.55, ox1 + 0.55):
                apt.bar(m, front, sx - 0.09, sx + 0.09, 2.42, 2.80, 0.0, 0.16,
                        rgb("#d8ccb2"), TRIM)
                apt.bar(m, front, sx - 0.04, sx + 0.04, 2.50, 2.70, 0.16, 0.22,
                        rgb("#e3d2a4"), TRIM)
        else:
            ox0, ox1, oy0, oy1 = c - 0.68, c + 0.68, 1.02, 4.02
            bay_wall(m, front, bx0, bx1, 0.0, g, oy0, oy1, ox0, ox1,
                     base_col, STONE)
            window_unit(m, front, rng, ox0, ox1, oy0, oy1, 0.34, frame,
                        trim, trim, STONE, leaves=2, transom=True, sill=True,
                        lintel=True)
            apt.bar(m, front, c - 0.16, c + 0.16, oy1, oy1 + 0.25, 0.0, 0.14,
                    shade(trim, 0.94), STONE)
    # ground sides and back
    for side in (right, left):
        grid_floor(m, side, rng, 0.0, g, 3, 1.05, 1.34, 1.02, 0.88, 0.34,
                   base_col, STONE, frame, trim, trim, STONE, leaves=2)
    grid_floor(m, back, rng, 0.0, g, 3, 0.95, 1.20, 1.02, 0.88, 0.34,
               base_col, STONE, frame, trim, trim, STONE, leaves=2, skip={1})
    apt.bar(m, back, -0.62, 0.62, 0.0, 2.65, 0.0, 0.09, metal, TRIM)
    apt.bar(m, back, -0.46, 0.46, 0.12, 2.48, 0.09, 0.12, shade(metal, 1.35), TRIM)
    apt.bar(m, back, -0.82, 0.82, 2.65, 2.81, 0.0, 0.50, trim, STONE)
    for mx in (-1.72, 1.72):
        apt.bar(m, back, mx - 0.31, mx + 0.31, 1.30, 1.90, 0.0, 0.14,
                rgb("#8f9394"), TRIM)
        apt.bar(m, back, mx - 0.23, mx + 0.23, 1.40, 1.80, 0.14, 0.165,
                rgb("#4c5052"), TRIM)
    # belt course at the second floor
    perimeter_band(m, sides, g - 0.12, g + 0.12, 0.0, 0.14, trim, STONE, 0.04)
    # tier 0 upper floors (4 floors)
    for fl in range(1, 5):
        y0, y1 = g + (fl - 1) * fh, g + fl * fh
        deco_floor(m, front, rng, y0, y1, 5, 0.50, 0.50, st, leaves=2)
        deco_floor(m, back, rng, y0, y1, 5, 0.50, 0.50, st, leaves=2)
        deco_floor(m, right, rng, y0, y1, 4, 0.50, 0.50, st, leaves=2)
        deco_floor(m, left, rng, y0, y1, 4, 0.50, 0.50, st, leaves=2)
    def tier_finish(width, depth, y_top, height, upper=None, planters=False):
        tier_sides = sides_of(width, depth)
        for y0, y1, out in ((y_top - 0.34, y_top - 0.20, 0.16),
                            (y_top - 0.18, y_top - 0.04, 0.30)):
            perimeter_band(m, tier_sides, y0, y1, 0.0, out, trim, STONE)
        parapet(m, width, depth, y_top, height, wall_col, trim, STONE)
        roof_slab(m, width, depth, y_top, st["roof"])
    # tier 0 finishes at 19 m and carries the first setback
    t0_top = g + 4 * fh
    tier_finish(w, d, t0_top, 0.82)
    corner_piers(m, w, d, 0.0, t0_top, 0.80, 0.08, base_col, STONE)
    # tier 1: 14.0 x 12.6 m, 4 floors
    t1_w, t1_d = w - 2.8, d - 2.6
    t1_top = t0_top + 4 * fh
    for fl in range(4):
        y0, y1 = t0_top + fl * fh, t0_top + (fl + 1) * fh
        deco_floor(m, sides_of(t1_w, t1_d)[0], rng, y0, y1, 4, 0.50, 0.48,
                   st, leaves=3)
        deco_floor(m, sides_of(t1_w, t1_d)[2], rng, y0, y1, 4, 0.50, 0.48,
                   st, leaves=3)
        deco_floor(m, sides_of(t1_w, t1_d)[1], rng, y0, y1, 4, 0.50, 0.46,
                   st, leaves=2)
        deco_floor(m, sides_of(t1_w, t1_d)[3], rng, y0, y1, 4, 0.50, 0.46,
                   st, leaves=2)
    tier_finish(t1_w, t1_d, t1_top, 0.78)
    corner_piers(m, t1_w, t1_d, t0_top, t1_top, 0.72, 0.07, base_col, STONE)
    # tier 2: 11.2 x 10.0 m, 4 floors
    t2_w, t2_d = w - 5.6, d - 5.2
    t2_top = t1_top + 4 * fh
    for fl in range(4):
        y0, y1 = t1_top + fl * fh, t1_top + (fl + 1) * fh
        deco_floor(m, sides_of(t2_w, t2_d)[0], rng, y0, y1, 4, 0.52, 0.42,
                   st, leaves=2)
        deco_floor(m, sides_of(t2_w, t2_d)[2], rng, y0, y1, 4, 0.52, 0.42,
                   st, leaves=2)
        deco_floor(m, sides_of(t2_w, t2_d)[1], rng, y0, y1, 3, 0.55, 0.44,
                   st, leaves=2)
        deco_floor(m, sides_of(t2_w, t2_d)[3], rng, y0, y1, 3, 0.55, 0.44,
                   st, leaves=2)
    tier_finish(t2_w, t2_d, t2_top, 0.78)
    corner_piers(m, t2_w, t2_d, t1_top, t2_top, 0.64, 0.06, base_col, STONE)
    # terraces: planters on the first setback, AC boxes on the second
    for sx in (-1, 1):
        planter(m, rng, sx * 5.05, (t1_d / 2.0 + d / 2.0) / 2.0, 1.75, 0.55,
                0.44, shade(trim, 0.90), "#556c3c")
        m.box((sx * (t2_w / 2.0 + t1_w / 2.0) / 2.0, t1_top + 0.44, -2.3),
              (1.05, 0.88, 1.45), rgb("#a9aca8"), STONE)
        m.cylinder((sx * (t2_w / 2.0 + t1_w / 2.0) / 2.0, t1_top + 0.92, -2.3),
                   0.36, 0.09, rgb("#54585a"), TRIM, sides=12)
    # deco crown: stepped stone lantern and slim mast
    steps = ((5.2, 2.2, 4.6, t2_top + 1.10, wall_col),
             (3.9, 1.5, 3.5, t2_top + 2.95, shade(wall_col, 0.94)),
             (2.7, 1.1, 2.4, t2_top + 4.25, wall_col),
             (1.6, 0.9, 1.6, t2_top + 5.20, shade(wall_col, 0.90)))
    for cw, ch, cd, cy, cc in steps:
        m.box((0.0, cy, 0.0), (cw, ch, cd), cc, STONE)
        m.box((0.0, cy + ch / 2.0 - 0.05, 0.0), (cw + 0.16, 0.12, cd + 0.16),
              trim, STONE)
    for side in sides_of(5.2, 4.6):  # bronze fins on the lowest crown stage
        for x in (-1.35, 0.0, 1.35):
            apt.bar(m, side, x - 0.07, x + 0.07, t2_top + 0.30, t2_top + 1.95,
                    0.0, 0.07, bronze, TRIM)
    mast_y = t2_top + 5.65
    m.cylinder((0.0, mast_y + 1.85, 0.0), 0.10, 3.70, rgb("#8c9092"), TRIM, sides=6)
    m.box((0.0, mast_y + 3.75, 0.0), (0.20, 0.20, 0.20), rgb("#a13c32"), TRIM)
    # downpipes at the base tier
    for side in (right, left, back):
        x = side.width / 2.0 - 0.60
        apt.bar(m, side, x, x + 0.10, 0.3, t0_top, 0.0, 0.12,
                shade(metal, 1.45), TRIM)
    # forecourt
    pavement(m, w, d / 2.0, st, rng, depth=3.30)
    for i, (sw, sh, sd) in enumerate(((4.1, 0.10, 0.66), (4.7, 0.20, 0.48))):
        m.box((0.0, 0.10 + sh / 2.0, d / 2.0 + 0.68 - sd / 2.0),
              (sw, sh, sd), shade(st["paving"], 0.94), STONE)
    planter(m, rng, -w / 2.0 + 1.65, d / 2.0 + 0.70, 1.80, 0.82, 0.60,
            shade(base_col, 0.92))
    planter(m, rng, w / 2.0 - 1.65, d / 2.0 + 0.70, 1.80, 0.82, 0.60,
            shade(base_col, 0.92))
    for x in (-w / 2.0 + 0.35, -5.0, 5.0, w / 2.0 - 0.35):
        bollard(m, x, d / 2.0 + 2.94)


BUILDERS = {
    "shop_row": build_shop_row,
    "shop_arcade": build_shop_arcade,
    "office_stone": build_office_stone,
    "office_glass": build_office_glass,
    "office_deco": build_office_deco,
}


def build(name, style):
    st = {k: (rgb(v) if isinstance(v, str) and v.startswith("#") else v)
          for k, v in style.items()}
    rng = random.Random(st["seed"])
    m = apt.Mesh()
    BUILDERS[st["kind"]](m, st, rng)
    occlusion = apt.corner_shade(m.tris, rays=10, reach=1.7)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    mesh = bpy.data.meshes.new(name)
    verts, faces, corners = [], [], []
    index = {}
    for (points, c, kind, uvs, seed), ao in zip(m.tris, occlusion):
        normal = (points[1] - points[0]).cross(points[2] - points[0]).normalized()
        face = []
        for i in range(3):
            p = points[i]
            position = (p.x, -p.z, p.y)
            uv = (uvs[i][0], 1.0 - uvs[i][1])
            uv2 = (ao[i], 1.0 - seed)
            key = (round(position[0], 5), round(position[1], 5), round(position[2], 5),
                   round(c[0], 4), round(c[1], 4), round(c[2], 4), round(kind, 4),
                   round(uv[0], 4), round(uv[1], 4), round(uv2[0], 4), round(uv2[1], 4),
                   round(normal.x, 3), round(normal.y, 3), round(normal.z, 3))
            vi = index.get(key)
            if vi is None:
                vi = len(verts)
                index[key] = vi
                verts.append(position)
            face.append(vi)
            corners.append((c, kind, uv, uv2))
        faces.append(tuple(face))
    mesh.from_pydata(verts, [], faces)
    colour = mesh.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    uv = mesh.uv_layers.new(name="pane")
    uv2 = mesh.uv_layers.new(name="shade")
    for loop, (c, kind, pane, shade_uv) in enumerate(corners):
        colour.data[loop].color = (*c, kind)
        uv.data[loop].uv = pane
        uv2.data[loop].uv = shade_uv
    mesh.color_attributes.active_color = colour
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj, len(m.tris)


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    out = args[0] if args else "."
    os.makedirs(out, exist_ok=True)
    for name, style in STYLES.items():
        for lite in (False, True):
            apt.LITE = lite
            _, triangles = build(name, style)
            suffix = "_mid" if lite else ""
            path = os.path.join(out, f"commercial_{name}{suffix}.glb")
            bpy.ops.export_scene.gltf(
                filepath=path, export_format="GLB", export_yup=True,
                export_materials="NONE", export_vertex_color="ACTIVE",
                export_active_vertex_color_when_no_material=True)
            size = os.path.getsize(path) / (1024.0 * 1024.0)
            print(f"commercial_{name}{suffix}: {triangles} triangles, {size:.2f} MB")


if __name__ == "__main__":
    main()






