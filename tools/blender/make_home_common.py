"""Shared helpers for the Blender houses and walk-ups (V3-811).

The mesh data follows make_apartment.py and make_commercial.py: colour rgb = base
colour (sRGB), alpha = material kind, UV = pane coordinates, UV2 = (baked corner
shade, random glass seed). Coordinates are the game's: +Y up, the street is +Z.
Everything here is original geometry (CC0 1.0).
"""

import math
import os
import random
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_apartment as apt  # noqa: E402  (shared mesh, wall, glass and AO helpers)

PLASTER, BRICK, STONE, ROOF, GLASS, PLANT, TRIM = (
    apt.PLASTER, apt.BRICK, apt.STONE, apt.ROOF, apt.GLASS, apt.PLANT, apt.TRIM)
rgb, shade = apt.rgb, apt.shade
UP = Vector((0.0, 1.0, 0.0))

CLOSE_LIMIT = 28000
MID_LIMIT = 2500
FILE_LIMIT_MB = 4.5


class Side:
    """One wall of a rectangular footprint. s runs along it, y up, d outwards."""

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


def tri(m, a, b, c, out, colour, kind, seed=0.5, uvs=None):
    a, b, c, out = map(Vector, (a, b, c, out))
    if (b - a).cross(c - a).dot(out) < 0:
        b, c = c, b
        if uvs is not None:
            uvs = [uvs[0], uvs[2], uvs[1]]
    m.tris.append(([a, b, c], colour, kind, uvs or [(0, 0), (1, 0), (0, 1)], seed))


def wall(m, side, s0, s1, y0, y1, colour, kind, d=0.0, cut=0.0):
    apt.wall(m, side, s0, s1, y0, y1, d, colour, kind, cut=cut)


def bay_wall(m, side, bx0, bx1, fy0, fy1, oy0, oy1, ox0, ox1, colour, kind, cut=0.0):
    """Fill a bay with wall except for one rectangular opening."""
    wall(m, side, bx0, bx1, fy0, oy0, colour, kind, cut=cut)
    wall(m, side, bx0, bx1, oy1, fy1, colour, kind, cut=cut)
    wall(m, side, bx0, ox0, oy0, oy1, colour, kind, cut=cut)
    wall(m, side, ox1, bx1, oy0, oy1, colour, kind, cut=cut)


def wall_openings(m, side, x0, x1, y0, y1, openings, colour, kind):
    """Fill the whole face except for non-overlapping rectangular openings."""
    last = x0
    for a, b, oy0, oy1 in sorted(openings, key=lambda o: o[0]):
        wall(m, side, last, a, y0, y1, colour, kind)
        if oy0 > y0:
            wall(m, side, a, b, y0, oy0, colour, kind)
        if oy1 < y1:
            wall(m, side, a, b, oy1, y1, colour, kind)
        last = b
    wall(m, side, last, x1, y0, y1, colour, kind)


def bar(m, side, s0, s1, y0, y1, d0, d1, colour, kind=TRIM):
    apt.bar(m, side, s0, s1, y0, y1, d0, d1, colour, kind)


def simple_reveal(m, side, s0, s1, y0, y1, depth, colour, kind):
    """Four plain quads closing a recessed opening."""
    d = -depth
    m.quad(side.p(s0, y0), side.p(s0, y1), side.p(s0, y1, d), side.p(s0, y0, d),
           side.along, colour, kind)
    m.quad(side.p(s1, y0), side.p(s1, y1), side.p(s1, y1, d), side.p(s1, y0, d),
           -side.along, colour, kind)
    m.quad(side.p(s0, y0), side.p(s1, y0), side.p(s1, y0, d), side.p(s0, y0, d),
           UP, colour, kind)
    m.quad(side.p(s0, y1), side.p(s1, y1), side.p(s1, y1, d), side.p(s0, y1, d),
           -UP, colour, kind)


def oriented_box(m, centre, size, rot, colour, kind, cut=0.0, seed=0.5):
    """A closed box rotated about its own centre by a 3x3 matrix."""
    c = Vector(centre)
    hx, hy, hz = (s / 2.0 for s in size)

    def pt(x, y, z):
        return c + rot @ Vector((x, y, z))

    for axis in range(3):
        for sign in (-1, 1):
            other = [i for i in range(3) if i != axis]
            corners = []
            for s0, s1 in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                v = [0.0, 0.0, 0.0]
                v[axis], v[other[0]], v[other[1]] = sign * (hx, hy, hz)[axis], s0, s1
                corners.append(pt(v[0], v[1], v[2]))
            n = [0.0, 0.0, 0.0]
            n[axis] = float(sign)
            m.quad(*corners, rot @ Vector(n), colour, kind, seed=seed, cut=cut)


def periodic_seed(rng, plain=False):
    """A glass seed; `plain` keeps the shader's blinds/curtains mostly out."""
    if not plain:
        return rng.random()
    for _ in range(24):
        s = rng.random()
        if (s * 5.31) % 1.0 < 0.45 and (s * 3.77) % 1.0 < 0.72:
            return s
    return 0.05


def glazed(m, side, rng, s0, s1, y0, y1, depth, frame_col, reveal_col,
           reveal_kind=STONE, leaves=2, transom=True, seed=None, plain=False,
           frame_w=0.065, frame_depth=0.075, frame_kind=TRIM, reveal=True,
           transom_at=0.27, glass_col=None):
    """Recessed dark glass pane with a real frame and mullions (close only)."""
    if seed is None:
        seed = periodic_seed(rng, plain)
    if glass_col is None:
        glass_col = rgb("#59636b")
    d = -depth
    m.quad(side.p(s0, y0, d), side.p(s1, y0, d), side.p(s1, y1, d),
           side.p(s0, y1, d), side.out, glass_col, GLASS, seed=seed)
    if apt.LITE:
        return
    if reveal:
        simple_reveal(m, side, s0, s1, y0, y1, depth, reveal_col, reveal_kind)
    fw, fd = frame_w, frame_depth
    for a, b, c, e in ((s0, s1, y0, y0 + fw), (s0, s1, y1 - fw, y1),
                       (s0, s0 + fw, y0 + fw, y1 - fw),
                       (s1 - fw, s1, y0 + fw, y1 - fw)):
        bar(m, side, a, b, c, e, d, d + fd, frame_col, frame_kind)
    for i in range(1, leaves):
        x = s0 + (s1 - s0) * i / leaves
        bar(m, side, x - 0.027, x + 0.027, y0 + fw, y1 - fw,
            d, d + fd, frame_col, frame_kind)
    if transom:
        yt = y1 - (y1 - y0) * transom_at
        bar(m, side, s0 + fw, s1 - fw, yt - 0.025, yt + 0.025,
            d, d + fd, frame_col, frame_kind)


def window_unit(m, side, rng, s0, s1, y0, y1, depth, frame_col, trim_col,
                reveal_col=None, reveal_kind=STONE, leaves=2, transom=True,
                seed=None, plain=False, frame_w=0.065, frame_depth=0.075,
                sill=True, lintel=True, trim_kind=STONE, sill_out=0.15,
                lintel_h=0.15, reveal=True):
    glazed(m, side, rng, s0, s1, y0, y1, depth, frame_col,
           trim_col if reveal_col is None else reveal_col, reveal_kind,
           leaves, transom, seed, plain, frame_w, frame_depth, TRIM, reveal)
    if apt.LITE:
        return
    if sill:
        bar(m, side, s0 - 0.10, s1 + 0.10, y0 - 0.13, y0, -0.04, sill_out,
            trim_col, trim_kind)
    if lintel:
        bar(m, side, s0 - 0.09, s1 + 0.09, y1, y1 + lintel_h, -0.02,
            0.09, trim_col, trim_kind)


def window_grill(m, side, s0, s1, y0, y1, colour, out=0.055, step=0.145,
                 horizontals=2, bar_w=0.024):
    """Iron security grille fixed just in front of a window (close only)."""
    if apt.LITE:
        return
    for k in range(horizontals):
        y = y0 + (y1 - y0) * (k + 1.0) / (horizontals + 1.0)
        bar(m, side, s0, s1, y - bar_w * 0.6, y + bar_w * 0.6, -0.01, out, colour, TRIM)
    n = max(2, int(round((s1 - s0) / step)))
    for i in range(n + 1):
        x = s0 + (s1 - s0) * i / n
        bar(m, side, x - bar_w * 0.5, x + bar_w * 0.5, y0, y1, -0.01, out, colour, TRIM)


def louver_panel(m, side, s0, s1, y0, y1, colour, d0=0.0, d1=0.06, slats=5):
    """Closed louvered shutter panel (close only)."""
    if apt.LITE:
        return
    bar(m, side, s0, s1, y0, y1, d0, d1, shade(colour, 0.9), TRIM)
    for k in range(1, slats + 1):
        y = y0 + (y1 - y0) * k / (slats + 1.0)
        bar(m, side, s0 + 0.035, s1 - 0.035, y - 0.022, y + 0.022,
            d1, d1 + 0.022, shade(colour, 1.22), TRIM)


def shutter_pairs(m, side, s0, s1, y0, y1, colour, width=0.42):
    """Open louvered shutters folded beside a window (close only)."""
    if apt.LITE:
        return
    louver_panel(m, side, s0 - width - 0.06, s0 - 0.06, y0, y1, colour, 0.015, 0.075)
    louver_panel(m, side, s1 + 0.06, s1 + width + 0.06, y0, y1, colour, 0.015, 0.075)


def chajja(m, side, s0, s1, y, colour, extend=0.16, out=0.56, thick=0.085,
           drip=True):
    """Indian sun-shade slab over a window or door (close mesh only)."""
    if apt.LITE:
        return
    bar(m, side, s0 - extend, s1 + extend, y, y + thick, 0.0, out, colour, STONE)
    if drip:
        bar(m, side, s0 - extend, s1 + extend, y - 0.025, y, out - 0.05,
            out + 0.018, shade(colour, 0.85), STONE)


def railing(m, side, s0, s1, y, height, colour, bar_w=0.026, step=0.14,
            rail=0.055, posts=0.05):
    """An iron railing standing on a balcony edge: rails, posts and upright bars."""
    if apt.LITE:
        bar(m, side, s0, s1, y + height - rail, y + height, 0.0, 0.055, colour, TRIM)
        return
    for yy in (y + height - rail, y + 0.07):
        bar(m, side, s0, s1, yy, yy + rail, 0.0, 0.055, colour, TRIM)
    for x in (s0, s1 - rail):
        bar(m, side, x, x + rail, y, y + height, 0.0, 0.055, colour, TRIM)
    n = max(1, int(round((s1 - s0) / step)))
    for i in range(1, n):
        x = s0 + (s1 - s0) * i / n
        bar(m, side, x - bar_w / 2.0, x + bar_w / 2.0, y + 0.07,
            y + height - rail, 0.012, 0.045, colour, TRIM)


def grid_floor(m, side, rng, y0, y1, bays, margin, win_w, sill_off, head_off,
               depth, wall_col, wall_kind, frame_col, trim_col,
               reveal_col=None, reveal_kind=STONE, leaves=2, transom=True,
               sill=True, lintel=True, trim_kind=STONE, skip=None, plain=False,
               shutter_col=None, grille_col=None, lintel_h=0.15):
    """A whole floor band: wall with evenly spaced recessed windows."""
    sill_y, head_y = y0 + sill_off, y1 - head_off
    w = side.width
    step = (w - 2.0 * margin) / bays
    if apt.LITE:
        wall(m, side, -w / 2.0, w / 2.0, y0, y1, wall_col, wall_kind)
        for i in range(bays):
            if skip and i in skip:
                continue
            c = -w / 2.0 + margin + (i + 0.5) * step
            s0, s1 = c - win_w / 2.0, c + win_w / 2.0
            glazed(m, side, rng, s0, s1, sill_y, head_y, depth, frame_col,
                   trim_col, reveal_kind, leaves, transom, plain=plain)
        return
    wall(m, side, -w / 2.0, w / 2.0, y0, sill_y, wall_col, wall_kind)
    wall(m, side, -w / 2.0, w / 2.0, head_y, y1, wall_col, wall_kind)
    last = -w / 2.0
    for i in range(bays):
        if skip and i in skip:
            continue
        c = -w / 2.0 + margin + (i + 0.5) * step
        s0, s1 = c - win_w / 2.0, c + win_w / 2.0
        wall(m, side, last, s0, sill_y, head_y, wall_col, wall_kind)
        last = s1
        window_unit(m, side, rng, s0, s1, sill_y, head_y, depth, frame_col,
                    trim_col, reveal_col, reveal_kind, leaves, transom,
                    plain=plain, sill=sill, lintel=lintel, trim_kind=trim_kind,
                    lintel_h=lintel_h)
        if shutter_col is not None:
            shutter_pairs(m, side, s0, s1, sill_y + 0.02, head_y - 0.02, shutter_col)
        if grille_col is not None:
            window_grill(m, side, s0, s1, sill_y, head_y, grille_col)
    wall(m, side, last, w / 2.0, sill_y, head_y, wall_col, wall_kind)


def panel_door(m, side, rng, s0, s1, y0, y1, depth, frame_col, door_col, trim_col,
               reveal_kind=STONE, panels=2, transom=False, transom_y=None,
               handle_col="#b79a5e", frame_w=0.085, leaf_col=None):
    """A solid recessed panelled door with frame, raised stiles and a handle."""
    if isinstance(handle_col, str):
        handle_col = rgb(handle_col)
    d = -depth
    leaf = door_col if leaf_col is None else leaf_col
    if apt.LITE:
        bar(m, side, s0, s1, y0, y1, d, d + 0.06, leaf, TRIM)
        return
    simple_reveal(m, side, s0, s1, y0, y1, depth, trim_col, reveal_kind)
    for a, b, c, e in ((s0, s1, y0, y0 + frame_w), (s0, s1, y1 - frame_w, y1),
                       (s0, s0 + frame_w, y0 + frame_w, y1 - frame_w),
                       (s1 - frame_w, s1, y0 + frame_w, y1 - frame_w)):
        bar(m, side, a, b, c, e, d, d + 0.085, frame_col, TRIM)
    top = y1 - frame_w
    if transom:
        ty = transom_y if transom_y is not None else y1 - 0.48
        bar(m, side, s0 + frame_w, s1 - frame_w, ty - 0.035, ty + 0.035,
            d, d + 0.08, frame_col, TRIM)
        glass_seed = periodic_seed(rng, True)
        glazed(m, side, rng, s0 + 0.10, s1 - 0.10, ty + 0.06, y1 - frame_w - 0.01,
               depth, frame_col, trim_col, leaves=2, transom=False,
               seed=glass_seed, plain=True, frame_w=0.045, frame_depth=0.055,
               reveal=False)
        top = ty - 0.035
    l0, l1 = s0 + frame_w, s1 - frame_w
    bar(m, side, l0, l1, y0 + frame_w, top, d, d + 0.055, leaf, TRIM)
    # raised stiles, rails and panels
    bar(m, side, l0, l0 + 0.11, y0 + frame_w, top, d + 0.055, d + 0.075, shade(leaf, 1.12), TRIM)
    bar(m, side, l1 - 0.11, l1, y0 + frame_w, top, d + 0.055, d + 0.075, shade(leaf, 1.12), TRIM)
    bar(m, side, l0, l1, y0 + frame_w, y0 + frame_w + 0.14, d + 0.055, d + 0.075,
        shade(leaf, 1.12), TRIM)
    bar(m, side, l0, l1, top - 0.12, top, d + 0.055, d + 0.075, shade(leaf, 1.12), TRIM)
    span = top - y0 - frame_w - 0.14 - 0.12
    for p in range(1, panels):
        yy = y0 + frame_w + 0.14 + span * p / panels
        bar(m, side, l0, l1, yy - 0.045, yy + 0.045, d + 0.055, d + 0.078,
            shade(leaf, 1.12), TRIM)
    for p in range(panels):
        pa = y0 + frame_w + 0.14 + span * p / panels + 0.045
        pb = y0 + frame_w + 0.14 + span * (p + 1) / panels - 0.045
        bar(m, side, l0 + 0.16, l1 - 0.16, pa + 0.04, pb - 0.04,
            d + 0.056, d + 0.068, shade(leaf, 0.86), TRIM)
    hx = l1 - 0.16
    bar(m, side, hx, hx + 0.05, y0 + 0.98, y0 + 1.16, d + 0.075, d + 0.15, handle_col, TRIM)
    bar(m, side, hx - 0.04, hx + 0.13, y0 + 1.12, y0 + 1.16, d + 0.10, d + 0.13, handle_col, TRIM)


def glazed_door(m, side, rng, s0, s1, y0, y1, depth, frame_col, trim_col,
                leaves=1, transom_y=None, kick=0.36, plain=True,
                reveal_kind=STONE, handle_col="#b79a5e", frame_w=0.08,
                door_col=None):
    """A recessed glazed entrance or balcony door with transom, panels and handle."""
    if isinstance(handle_col, str):
        handle_col = rgb(handle_col)
    if door_col is None:
        door_col = frame_col
    d = -depth
    seed = periodic_seed(rng, plain)
    if apt.LITE:
        m.quad(side.p(s0, y0, d), side.p(s1, y0, d), side.p(s1, y1, d),
               side.p(s0, y1, d), side.out, rgb("#59636b"), GLASS, seed=seed)
        return
    simple_reveal(m, side, s0, s1, y0, y1, depth, trim_col, reveal_kind)
    for a, b, c, e in ((s0, s1, y0, y0 + 0.09), (s0, s1, y1 - 0.08, y1),
                       (s0, s0 + frame_w, y0 + 0.09, y1 - 0.08),
                       (s1 - frame_w, s1, y0 + 0.09, y1 - 0.08)):
        bar(m, side, a, b, c, e, d, d + 0.085, frame_col, TRIM)
    ty = transom_y if transom_y is not None else y1 - 0.50
    if ty < y1 - 0.13:
        bar(m, side, s0 + frame_w, s1 - frame_w, ty - 0.04, ty + 0.04, d, d + 0.08,
            frame_col, TRIM)
        glazed(m, side, rng, s0 + 0.09, s1 - 0.09, ty + 0.06, y1 - 0.09, depth,
               frame_col, trim_col, leaves=max(1, leaves), transom=False, seed=seed,
               plain=True, frame_w=0.045, frame_depth=0.055, reveal=False)
    span = (s1 - s0 - 2.0 * frame_w) / leaves
    for i in range(leaves):
        l0 = s0 + frame_w + i * span
        l1 = l0 + span
        bar(m, side, l0, l1, y0 + 0.09, y0 + kick + 0.10, d, d + 0.055, door_col, TRIM)
        bar(m, side, l0, l1, y0 + kick + 0.04, y0 + kick + 0.12, d + 0.055, d + 0.08,
            shade(door_col, 0.82), TRIM)
        for a, b in ((l0, l0 + 0.07), (l1 - 0.07, l1)):
            bar(m, side, a, b, y0 + kick + 0.12, ty - 0.04, d, d + 0.075, frame_col, TRIM)
        glazed(m, side, rng, l0 + 0.07, l1 - 0.07, y0 + kick + 0.12, ty - 0.04,
               depth, frame_col, trim_col, leaves=1, transom=False,
               seed=periodic_seed(rng, True), plain=True, frame_w=0.05,
               frame_depth=0.06, reveal=False)
        hx = l1 - 0.14 if leaves == 1 else (l1 - 0.10 if i == 0 else l0 + 0.06)
        bar(m, side, hx, hx + 0.045, y0 + 0.92, y0 + 1.30, d + 0.075, d + 0.15,
            handle_col, TRIM)


# Simple original stroke alphabet: letter -> (width, list of polylines in 0..1 box).
LETTERS = {
    " ": (0.36, []),
    "A": (0.80, [[(0.02, 0.0), (0.40, 1.0), (0.78, 0.0)], [(0.17, 0.35), (0.63, 0.35)]]),
    "C": (0.72, [[(0.68, 0.84), (0.56, 0.98), (0.30, 1.0), (0.10, 0.84), (0.02, 0.55),
                  (0.10, 0.16), (0.30, 0.0), (0.56, 0.02), (0.68, 0.16)]]),
    "D": (0.78, [[(0.05, 0.0), (0.05, 1.0)],
                 [(0.05, 1.0), (0.40, 1.0), (0.64, 0.84), (0.73, 0.52), (0.64, 0.18),
                  (0.40, 0.0), (0.05, 0.0)]]),
    "E": (0.64, [[(0.05, 0.0), (0.05, 1.0)], [(0.05, 1.0), (0.62, 1.0)],
                 [(0.05, 0.52), (0.52, 0.52)], [(0.05, 0.0), (0.62, 0.0)]]),
    "H": (0.78, [[(0.05, 0.0), (0.05, 1.0)], [(0.73, 0.0), (0.73, 1.0)],
                 [(0.05, 0.50), (0.73, 0.50)]]),
    "I": (0.22, [[(0.11, 0.0), (0.11, 1.0)]]),
    "L": (0.58, [[(0.05, 0.0), (0.05, 1.0)], [(0.05, 0.0), (0.56, 0.0)]]),
    "N": (0.80, [[(0.05, 0.0), (0.05, 1.0)], [(0.05, 1.0), (0.75, 0.0)],
                 [(0.75, 0.0), (0.75, 1.0)]]),
    "O": (0.84, [[(0.30, 1.0), (0.54, 1.0), (0.74, 0.86), (0.82, 0.52), (0.74, 0.16),
                  (0.54, 0.0), (0.30, 0.0), (0.10, 0.16), (0.02, 0.52), (0.10, 0.86),
                  (0.30, 1.0)]]),
    "R": (0.76, [[(0.05, 0.0), (0.05, 1.0)],
                 [(0.05, 1.0), (0.42, 1.0), (0.64, 0.86), (0.66, 0.66), (0.44, 0.50),
                  (0.05, 0.50)], [(0.36, 0.50), (0.72, 0.0)]]),
    "S": (0.72, [[(0.68, 0.86), (0.54, 0.98), (0.28, 1.0), (0.08, 0.88), (0.05, 0.68),
                  (0.18, 0.54), (0.54, 0.45), (0.68, 0.32), (0.66, 0.14), (0.50, 0.02),
                  (0.24, 0.0), (0.04, 0.13)]]),
    "T": (0.76, [[(0.01, 1.0), (0.75, 1.0)], [(0.38, 1.0), (0.38, 0.0)]]),
    "U": (0.80, [[(0.05, 1.0), (0.05, 0.24), (0.16, 0.06), (0.32, 0.0), (0.48, 0.0),
                  (0.64, 0.06), (0.75, 0.24), (0.75, 1.0)]]),
    "V": (0.82, [[(0.02, 1.0), (0.41, 0.0), (0.80, 1.0)]]),
    "W": (1.00, [[(0.02, 1.0), (0.22, 0.0), (0.50, 0.72), (0.78, 0.0), (0.98, 1.0)]]),
}


def sign_stroke(m, side, x0, y0, x1, y1, thick, d0, d1, colour):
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
        outward = side.along * mx + UP * my
        m.quad(back[i], back[j], front[j], front[i], outward, colour, TRIM)


def sign_text(m, side, centre, y, text, colour, height=0.30, gap=0.085,
              d0=0.105, d1=0.135):
    """Raised stroke letters; close mesh only."""
    if apt.LITE:
        return
    thick = height * 0.095
    widths = [LETTERS[ch][0] * height for ch in text]
    total = sum(widths) + (len(text) - 1) * gap
    x = centre - total / 2.0
    yb = y - height / 2.0
    for ch, w in zip(text, widths):
        for points in LETTERS[ch][1]:
            for (ax, ay), (bx, by) in zip(points, points[1:]):
                sign_stroke(m, side, x + ax * w, yb + ay * height,
                            x + bx * w, yb + by * height, thick, d0, d1, colour)
        x += w + gap


def sign_board(m, side, s0, s1, y0, y1, board_col, trim_col, text, text_col,
               board_d=(0.0, 0.10), text_d=(0.105, 0.135), height=None):
    """Framed name plaque with raised lettering (board is a box, never see-through)."""
    bar(m, side, s0, s1, y0, y1, board_d[0], board_d[1], board_col, TRIM)
    if apt.LITE:
        return
    for a, b, c, e in ((s0 - 0.03, s1 + 0.03, y1, y1 + 0.055),
                       (s0 - 0.03, s1 + 0.03, y0 - 0.055, y0),
                       (s0 - 0.03, s0, y0, y1), (s1, s1 + 0.03, y0, y1)):
        bar(m, side, a, b, c, e, board_d[0], board_d[1] + 0.025, trim_col, STONE)
    if text:
        h = height if height is not None else (y1 - y0) * 0.55
        sign_text(m, side, (s0 + s1) / 2.0, (y0 + y1) / 2.0, text, text_col,
                  height=h, d0=text_d[0], d1=text_d[1])


def parapet_ring(m, width, depth, top, height, colour, trim, kind=PLASTER,
                 x=0.0, z=0.0, thickness=0.28, coping=True, overhang=0.0):
    sides = sides_of(width, depth, x, z)
    for side in sides:
        half = side.width / 2.0 + overhang
        bar(m, side, -half, half, top, top + height, -thickness, 0.0, colour, kind)
        if coping and not apt.LITE:
            bar(m, side, -half - 0.03, half + 0.03, top + height,
                top + height + 0.12, -thickness - 0.05, 0.10, trim, STONE)


def roof_slab(m, width, depth, y, colour, x=0.0, z=0.0, kind=ROOF, cut=0.0):
    m.quad((x - width / 2.0, y, z - depth / 2.0), (x + width / 2.0, y, z - depth / 2.0),
           (x + width / 2.0, y, z + depth / 2.0), (x - width / 2.0, y, z + depth / 2.0),
           UP, colour, kind, cut=cut)


def gable_roof(m, width, depth, eaves_y, rise, roof_col, ridge_col, wall_col,
               wall_kind, x=0.0, z=0.0, ridge_along="z", overhang_eave=0.32,
               overhang_end=0.30, thickness=0.17, barge_col=None, tiles=None,
               gable_colour=None):
    """A closed gable roof of two thick sloped panels, gable ends and ridge cap.

    Both slope panels share the same ridge vertices so the mesh is watertight.
    """
    half = width / 2.0 if ridge_along == "z" else depth / 2.0
    angle = math.atan2(rise, half)
    ca, sa = math.cos(angle), math.sin(angle)
    run = half + overhang_eave
    length = run / ca

    if ridge_along == "z":
        span = depth + 2.0 * overhang_end
        ridge_y = eaves_y + rise
        # Shared corner points (top surface)
        r_back = Vector((x, ridge_y, z - span / 2.0))
        r_front = Vector((x, ridge_y, z + span / 2.0))
        re_back = Vector((x + run, eaves_y, z - span / 2.0))
        re_front = Vector((x + run, eaves_y, z + span / 2.0))
        le_back = Vector((x - run, eaves_y, z - span / 2.0))
        le_front = Vector((x - run, eaves_y, z + span / 2.0))
        n_r = Vector((sa, ca, 0.0))
        n_l = Vector((-sa, ca, 0.0))
        # Bottom vertices (thickness offset along each panel's normal)
        r_back_b = r_back - n_r * thickness
        r_front_b = r_front - n_r * thickness
        re_back_b = re_back - n_r * thickness
        re_front_b = re_front - n_r * thickness
        le_back_b = le_back - n_l * thickness
        le_front_b = le_front - n_l * thickness
        # Right slope panel: top, bottom, outer edge, end caps
        m.quad(r_back, r_front, re_front, re_back, n_r, roof_col, ROOF)              # top
        m.quad(r_back_b, r_front_b, re_front_b, re_back_b, -n_r, roof_col, ROOF)     # bottom
        m.quad(r_front, r_front_b, re_front_b, re_front, (1.0, 0.0, 0.0), roof_col, ROOF)  # right outer edge
        m.quad(r_back, r_back_b, r_front_b, r_front, (0.0, 0.0, 1.0), roof_col, ROOF)   # back end cap
        m.quad(r_front_b, r_front, re_front, re_back_b, (0.0, 0.0, -1.0), roof_col, ROOF)  # front end cap
        # Left slope panel: shares r_back, r_front with right panel
        m.quad(le_back, le_front, r_front, r_back, n_l, roof_col, ROOF)              # top
        m.quad(le_back_b, le_front_b, r_front_b, r_back_b, -n_l, roof_col, ROOF)       # bottom
        m.quad(le_front, le_front_b, r_front_b, r_front, (-1.0, 0.0, 0.0), roof_col, ROOF)  # left outer edge
        m.quad(le_back, le_back_b, r_back_b, r_back, (0.0, 0.0, 1.0), roof_col, ROOF)       # back end cap
        m.quad(le_front_b, le_front, r_front, r_front_b, (0.0, 0.0, -1.0), roof_col, ROOF)  # front end cap
        # Ridge bottom connector: closes the V-gap between the two bottom edges
        m.quad(r_back_b, r_front_b, le_front_b, le_back_b, (0.0, -1.0, 0.0), roof_col, ROOF)
        # Gable end triangles at both wall ends (one triangle per end).
        # Use span/2 (not depth/2) so the triangle reaches the roof eaves.
        for end in (-1, 1):
            ez = z + end * span / 2.0
            tri(m, Vector((x - run, eaves_y, ez)), Vector((x + run, eaves_y, ez)),
                  Vector((x, ridge_y, ez)),
                  (0.0, 0.0, float(end)), wall_col, wall_kind)
        # Ridge cap
        m.box((x, ridge_y + 0.035, z), (0.42, 0.11, span + 0.04),
              ridge_col, ROOF)
        # Tiles
        if not apt.LITE and tiles:
            for sign in (1, -1):
                rot = Matrix.Rotation(-sign * angle, 3, "Z")
                normal = rot @ Vector((0.0, 1.0, 0.0))
                for k in range(1, 5):
                    frac = k / 5.0
                    px = x + sign * run * frac
                    py = ridge_y - run * math.tan(angle) * frac
                    c = Vector((px, py, z)) + normal * 0.012
                    oriented_box(m, c, (0.055, 0.035, span - 0.04), rot,
                                 shade(roof_col, 0.86), ROOF)
        # Barge boards
        if not apt.LITE and barge_col is not None:
            for end in (-1, 1):
                ez = z + end * depth / 2.0
                for sign in (1, -1):
                    rot = Matrix.Rotation(-sign * angle, 3, "Z")
                    mx = sign * run / 2.0
                    my = ridge_y - run * math.tan(angle) / 2.0
                    oriented_box(m, (x + mx, my, ez + end * 0.04),
                                 (length + 0.05, 0.10, 0.06), rot, barge_col, TRIM)
    else:
        span = width + 2.0 * overhang_end
        ridge_y = eaves_y + rise
        r_back = Vector((x - span / 2.0, ridge_y, z))
        r_front = Vector((x + span / 2.0, ridge_y, z))
        re_back = Vector((x - span / 2.0, eaves_y, z + run))
        re_front = Vector((x + span / 2.0, eaves_y, z + run))
        le_back = Vector((x - span / 2.0, eaves_y, z - run))
        le_front = Vector((x + span / 2.0, eaves_y, z - run))
        n_r = Vector((0.0, sa, ca))
        n_l = Vector((0.0, -sa, ca))
        r_back_b = r_back - n_r * thickness
        r_front_b = r_front - n_r * thickness
        re_back_b = re_back - n_r * thickness
        re_front_b = re_front - n_r * thickness
        le_back_b = le_back - n_l * thickness
        le_front_b = le_front - n_l * thickness
        # Front slope panel
        m.quad(r_back, r_front, re_front, re_back, n_r, roof_col, ROOF)
        m.quad(r_back_b, r_front_b, re_front_b, re_back_b, -n_r, roof_col, ROOF)
        m.quad(r_front, r_front_b, re_front_b, re_front, (0.0, 1.0, 0.0), roof_col, ROOF)
        m.quad(r_back, r_back_b, r_front_b, r_front, (1.0, 0.0, 0.0), roof_col, ROOF)
        m.quad(r_front_b, r_front, re_front, re_back_b, (-1.0, 0.0, 0.0), roof_col, ROOF)
        # Back slope panel (shares r_back, r_front)
        m.quad(le_back, le_front, r_front, r_back, n_l, roof_col, ROOF)
        m.quad(le_back_b, le_front_b, r_front_b, r_back_b, -n_l, roof_col, ROOF)
        m.quad(le_front, le_front_b, r_front_b, r_front, (0.0, -1.0, 0.0), roof_col, ROOF)
        m.quad(le_back, le_back_b, r_back_b, r_back, (1.0, 0.0, 0.0), roof_col, ROOF)
        m.quad(le_front_b, le_front, r_front, r_front_b, (-1.0, 0.0, 0.0), roof_col, ROOF)
        # Ridge bottom connector
        m.quad(r_back_b, r_front_b, le_front_b, le_back_b, (0.0, -1.0, 0.0), roof_col, ROOF)
        # Gable end triangles at both wall ends (one triangle per end).
        # Use span/2 (not width/2) so the triangle reaches the roof eaves.
        for end in (-1, 1):
            ex = x + end * span / 2.0
            tri(m, Vector((ex, eaves_y, z - run)), Vector((ex, eaves_y, z + run)),
                  Vector((ex, ridge_y, z)),
                  (float(end), 0.0, 0.0), wall_col, wall_kind)
        # Ridge cap
        m.box((x, ridge_y + 0.035, z), (span + 0.04, 0.11, 0.42),
              ridge_col, ROOF)
        # Tiles
        if not apt.LITE and tiles:
            for sign in (1, -1):
                rot = Matrix.Rotation(angle, 3, "X") if sign == 1 else Matrix.Rotation(-angle, 3, "X")
                normal = rot @ Vector((0.0, 1.0, 0.0))
                for k in range(1, 5):
                    frac = k / 5.0
                    pz = z + sign * run * frac
                    py = ridge_y - run * math.tan(angle) * frac
                    c = Vector((x, py, pz)) + normal * 0.012
                    oriented_box(m, c, (span - 0.04, 0.035, 0.055), rot,
                                 shade(roof_col, 0.86), ROOF)
        # Barge boards
        if not apt.LITE and barge_col is not None:
            for end in (-1, 1):
                ex = x + end * width / 2.0
                for sign in (1, -1):
                    rot = Matrix.Rotation(angle, 3, "X") if sign == 1 else Matrix.Rotation(-angle, 3, "X")
                    mz = sign * run / 2.0
                    my = ridge_y - run * math.tan(angle) / 2.0
                    oriented_box(m, (ex + end * 0.04, my, z + mz),
                                 (0.06, 0.10, length + 0.05), rot, barge_col, TRIM)
def mansard_roof(m, width, depth, eave_y, top_inset, rise, roof_col, kind=ROOF,
                 x=0.0, z=0.0, eave_over=0.26, seams=None, seam_col=None):
    """Four steep sloped faces, a flat soffit underneath and a flat top.

    All four sloped faces share corner vertices so the mesh is watertight
    (no gaps at the roof corners).
    """
    ox, oz = width / 2.0 + eave_over, depth / 2.0 + eave_over
    ix, iz = width / 2.0 - top_inset, depth / 2.0 - top_inset
    y1 = eave_y + rise
    # Shared corner points: 4 outer (eave level), 4 inner (top level)
    o = [  # outer corners at eave_y
        Vector((x - ox, eave_y, z + oz)),   # front-left
        Vector((x + ox, eave_y, z + oz)),   # front-right
        Vector((x + ox, eave_y, z - oz)),   # back-right
        Vector((x - ox, eave_y, z - oz)),   # back-left
    ]
    i = [  # inner corners at y1
        Vector((x - ix, y1, z + iz)),       # front-left
        Vector((x + ix, y1, z + iz)),       # front-right
        Vector((x + ix, y1, z - iz)),       # back-right
        Vector((x - ix, y1, z - iz)),       # back-left
    ]
    # Four sloped faces: each face uses 2 triangles sharing edges with neighbors
    # Face 0: front (z=+oz side), Face 1: right (x=+ox side),
    # Face 2: back (z=-oz side), Face 3: left (x=-ox side)
    for face in range(4):
        next_f = (face + 1) % 4
        # Outer bottom edge: o[face] -> o[next_f]
        # Inner top edge: i[next_f] -> i[face] (note reversed for correct winding)
        # Two triangles forming the sloped quad
        m.tris.append(([o[face], o[next_f], i[next_f]], roof_col, kind,
                       [(0, 0), (1, 0), (1, 1)], 0.5))
        m.tris.append(([o[face], i[next_f], i[face]], roof_col, kind,
                       [(0, 0), (1, 1), (0, 1)], 0.5))
    # Closed soffit under the overhang (faces down)
    m.quad(o[0], o[1], o[2], o[3], -UP,
           shade(roof_col, 0.7), kind)
    # Flat top roof (faces up)
    roof_slab(m, ix * 2.0, iz * 2.0, y1, roof_col, x, z, kind)


def cone_roof(m, cx, y_base, cz, radius, height, colour, kind=ROOF, sides=12):
    """Closed pointed roof cap sitting on a round tank."""
    apex = Vector((cx, y_base + height, cz))
    for i in range(sides):
        a0, a1 = math.tau * i / sides, math.tau * (i + 1) / sides
        p0 = Vector((cx + math.cos(a0) * radius, y_base, cz + math.sin(a0) * radius))
        p1 = Vector((cx + math.cos(a1) * radius, y_base, cz + math.sin(a1) * radius))
        mid = (a0 + a1) / 2.0
        out = Vector((math.cos(mid), 0.8, math.sin(mid)))
        tri(m, apex, p0, p1, out, colour, kind)


def hip_roof(m, width, depth, eave_y, rise, roof_col, ridge_col, x=0.0, z=0.0,
             eave_over=0.38, ridge_half=0.0):
    """A closed hipped roof: four slopes, flat soffit and a ridge cap."""
    ox, oz = width / 2.0 + eave_over, depth / 2.0 + eave_over
    y1 = eave_y + rise
    r = Vector((x, y1, z))
    c = [Vector((x - ox, eave_y, z + oz)), Vector((x + ox, eave_y, z + oz)),
         Vector((x + ox, eave_y, z - oz)), Vector((x - ox, eave_y, z - oz))]
    dirs = [Vector((0, 0, 1)), Vector((1, 0, 0)), Vector((0, 0, -1)), Vector((-1, 0, 0))]
    if ridge_half <= 0.01:
        for i in range(4):
            tri(m, c[i], c[(i + 1) % 4], r, dirs[i] + UP * 0.5, roof_col, ROOF)
    else:
        r0 = Vector((x - ridge_half, y1, z))
        r1 = Vector((x + ridge_half, y1, z))
        # front and back trapezoids
        m.quad(c[0], c[1], r1, r0, dirs[0] + UP * 0.5, roof_col, ROOF)
        m.quad(c[2], c[3], r0, r1, dirs[2] + UP * 0.5, roof_col, ROOF)
        tri(m, c[1], c[2], r1, dirs[1] + UP * 0.5, roof_col, ROOF)
        tri(m, c[3], c[0], r0, dirs[3] + UP * 0.5, roof_col, ROOF)
        m.box((x, y1 + 0.03, z), (ridge_half * 2.0 + 0.1, 0.10, 0.28), ridge_col, ROOF)
    # soffit closes the roof from below
    m.quad((x - ox, eave_y, z - oz), (x + ox, eave_y, z - oz),
           (x + ox, eave_y, z + oz), (x - ox, eave_y, z + oz), -UP,
           shade(roof_col, 0.72), ROOF)


def drainpipe(m, side, s_pos, y0, y1, colour, out=0.11, width=0.105, straps=4):
    bar(m, side, s_pos, s_pos + width, y0, y1, 0.0, out, colour, TRIM)
    if not apt.LITE:
        for k in range(straps):
            yy = y0 + (y1 - y0) * (k + 0.5) / straps
            bar(m, side, s_pos - 0.025, s_pos + width + 0.025, yy, yy + 0.055,
                0.0, out + 0.02, shade(colour, 0.72), TRIM)


def potted_plant(m, rng, x, z, pot_h=0.42, pot_r=0.20, leaf_col="#4f6838",
                 pot_col="#8a5b43", count=42, leaf_size=0.075, y0=0.0):
    if isinstance(leaf_col, str):
        leaf_col = rgb(leaf_col)
    if isinstance(pot_col, str):
        pot_col = rgb(pot_col)
    if apt.LITE:
        m.box((x, y0 + pot_h / 2.0, z), (pot_r * 2.0, pot_h, pot_r * 2.0), pot_col, STONE)
        m.leaves(rng, (x, y0 + pot_h + pot_r, z), (pot_r * 1.4, pot_r * 1.5, pot_r * 1.4),
                 max(8, count // 5), leaf_col, leaf_size * 1.8)
        return
    m.cylinder((x, y0 + pot_h / 2.0, z), pot_r, pot_h, pot_col, STONE, sides=10)
    m.cylinder((x, y0 + pot_h + 0.02, z), pot_r * 1.12, 0.07, shade(pot_col, 0.8), STONE, sides=10)
    m.cylinder((x, y0 + pot_h + 0.06, z), pot_r * 0.9, 0.04, rgb("#4b3f32"), PLANT, sides=10)
    m.leaves(rng, (x, y0 + pot_h + pot_r * 1.3, z),
             (pot_r * 1.55, pot_r * 1.75, pot_r * 1.55), count, leaf_col, leaf_size)


def planter_bed(m, rng, x, z, w, d, h, stone_col, leaf_col="#4f6838", flowers=None,
                clumps=None, y0=0.0):
    if isinstance(leaf_col, str):
        leaf_col = rgb(leaf_col)
    m.box((x, y0 + h / 2.0, z), (w, h, d), stone_col, STONE)
    m.box((x, y0 + h + 0.03, z), (w + 0.10, 0.08, d + 0.10), shade(stone_col, 0.75), STONE)
    m.box((x, y0 + h + 0.07, z), (max(0.1, w - 0.14), 0.04, max(0.1, d - 0.14)),
          rgb("#4b3f32"), PLANT)
    if apt.LITE:
        m.leaves(rng, (x, y0 + h + 0.30, z), (w * 0.38, 0.28, d * 0.32),
                 max(5, int(w * 4)), leaf_col, 0.16)
        return
    n = clumps if clumps is not None else max(1, int(w / 1.1))
    for i in range(n):
        cx = x - w / 2.0 + (i + 0.5) * w / n + rng.uniform(-0.08, 0.08)
        rad = rng.uniform(0.26, min(0.42, d * 0.42))
        tone = shade(leaf_col, rng.uniform(0.82, 1.14))
        m.leaves(rng, (cx, y0 + h + rad * 0.75, z + rng.uniform(-0.08, 0.08)),
                 (rad * 1.1, rad, rad * 0.9), 38, tone, 0.075)
    if flowers:
        for _ in range(int(w * 14)):
            fx = x + rng.uniform(-w * 0.42, w * 0.42)
            fz = z + rng.uniform(-d * 0.32, d * 0.32)
            m.leaves(rng, (fx, y0 + h + 0.20 + rng.uniform(0, 0.12), fz),
                     (0.11, 0.10, 0.11), 4, rgb(rng.choice(flowers)), 0.05)


def pavement_strip(m, width, front_z, st, rng, depth=2.2, x=0.0):
    """Slab paving and a kerb in front of a building, kept low for the mid mesh."""
    col = st["paving"]
    m.box((x, 0.015, front_z + depth / 2.0), (width + 0.9, 0.05, depth),
          shade(col, 0.68), STONE)
    if apt.LITE:
        return
    cols = max(3, int(round(width / 1.4)))
    rows = 2
    for r in range(rows):
        for c in range(cols):
            x0 = x - width / 2.0 + c * width / cols
            x1 = x - width / 2.0 + (c + 1) * width / cols
            z0 = front_z + r * depth / rows
            z1 = front_z + (r + 1) * depth / rows
            m.box(((x0 + x1) / 2.0, 0.045, (z0 + z1) / 2.0),
                  (x1 - x0 - 0.03, 0.055, z1 - z0 - 0.03),
                  shade(col, rng.uniform(0.93, 1.07)), STONE)
    m.box((x, 0.075, front_z + depth + 0.09), (width + 1.15, 0.15, 0.20),
          shade(st["base"], 0.92), STONE)


def step_stack(m, centre_x, front_z, width, rise, count, depth_each, colour, kind=STONE):
    """A solid flight of entrance steps rising away from the street."""
    for i in range(count):
        h = rise * (i + 1)
        zc = front_z + depth_each * (i + 0.5)
        m.box((centre_x, h / 2.0, zc), (width, h, depth_each), colour, kind)
    return rise * count


def build_mesh(name, style, builder):
    st = {k: (rgb(v) if isinstance(v, str) and v.startswith("#") else v)
          for k, v in style.items()}
    rng = random.Random(st["seed"])
    m = apt.Mesh()
    builder(m, st, rng)
    occlusion = apt.corner_shade(m.tris, rays=8, reach=1.5)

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
    return obj, len(m.tris), m


def export_style(prefix, name, style, builder, out):
    os.makedirs(out, exist_ok=True)
    for lite in (False, True):
        apt.LITE = lite
        _, triangles, _ = build_mesh(name, style, builder)
        limit = MID_LIMIT if lite else CLOSE_LIMIT
        if triangles > limit:
            raise RuntimeError(f"{prefix}_{name}{'_mid' if lite else ''}: "
                               f"{triangles} triangles exceeds {limit}")
        suffix = "_mid" if lite else ""
        path = os.path.join(out, f"{prefix}_{name}{suffix}.glb")
        bpy.ops.export_scene.gltf(
            filepath=path, export_format="GLB", export_yup=True,
            export_materials="NONE", export_vertex_color="ACTIVE",
            export_active_vertex_color_when_no_material=True)
        size = os.path.getsize(path) / (1024.0 * 1024.0)
        if size > FILE_LIMIT_MB:
            raise RuntimeError(f"{path}: {size:.2f} MB exceeds {FILE_LIMIT_MB} MB")
        print(f"{prefix}_{name}{suffix}: {triangles} triangles, {size:.2f} MB")
    apt.LITE = False
