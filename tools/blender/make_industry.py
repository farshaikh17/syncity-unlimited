"""Builds industry buildings in Blender and saves them as .glb files.

Run:  blender --background --python tools/blender/make_industry.py -- <out folder>
  or  python tools/blender/make_industry.py <out folder>      (needs `pip install bpy`)

Each entry in STYLES is one industrial building, exported as a close mesh and a lighter
`_mid` mesh. Geometry is original (CC0 1.0); the surface textures are added in the game
from assets/textures/.

European: gabled brick hall with a tall chimney, loading docks and a clock gable.
American: brick warehouse with loading docks, a water tower and a stack.
Indian: sawtooth-roof mill, brick chimney and water tank behind a compound wall.

Coordinates are the game's: +Y up, the street side is +Z. The mesh data follows
make_commercial.py: colour rgb = base colour (sRGB), alpha = material kind,
UV = pane coordinates, UV2 = (baked corner shade, random glass seed).
"""

import math
import os
import random
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_apartment as apt   # noqa: E402  (shared mesh, wall, glass and AO helpers)
import make_commercial as com  # noqa: E402  (Side, wall, grid_floor, glazed, signs, ...)

PLASTER, BRICK, STONE, ROOF, GLASS, PLANT, TRIM = (
    apt.PLASTER, apt.BRICK, apt.STONE, apt.ROOF, apt.GLASS, apt.PLANT, apt.TRIM)
rgb, shade = apt.rgb, apt.shade
UP = Vector((0.0, 1.0, 0.0))


def tri(m, a, b, c, out, colour, kind, seed=0.5, uvs=None):
    a, b, c, out = map(Vector, (a, b, c, out))
    if (b - a).cross(c - a).dot(out) < 0:
        b, c = c, b
        if uvs is not None:
            uvs = [uvs[0], uvs[2], uvs[1]]
    m.tris.append(([a, b, c], colour, kind, uvs or [(0, 0), (1, 0), (0, 1)], seed))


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


def gable_roof(m, width, depth, eaves_y, rise, roof_col, ridge_col, wall_col,
               wall_kind, x=0.0, z=0.0, ridge_along="z", overhang_eave=0.32,
               overhang_end=0.30, thickness=0.17, barge_col=None, tiles=None,
               gable_colour=None):
    """A closed gable roof of two thick sloped panels, gable ends and ridge cap.

    Both slope panels share the same ridge and eave vertices so the mesh is
    watertight (no gaps at the ridge or eaves).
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
        r_back_b = r_back - n_r * thickness
        r_front_b = r_front - n_r * thickness
        re_back_b = re_back - n_r * thickness
        re_front_b = re_front - n_r * thickness
        le_back_b = le_back - n_l * thickness
        le_front_b = le_front - n_l * thickness
        # Right slope panel
        m.quad(r_back, r_front, re_front, re_back, n_r, roof_col, ROOF)
        m.quad(r_back_b, r_front_b, re_front_b, re_back_b, -n_r, roof_col, ROOF)
        m.quad(r_back, r_back_b, le_back_b, le_back, (-1.0, 0.0, 0.0), roof_col, ROOF)
        m.quad(r_front, r_front_b, re_front_b, re_front, (1.0, 0.0, 0.0), roof_col, ROOF)
        m.quad(r_back_b, r_front_b, r_front, r_back, (0.0, 0.0, 1.0), roof_col, ROOF)
        m.quad(r_front_b, r_front, re_front, re_back_b, (0.0, 0.0, -1.0), roof_col, ROOF)
        # Left slope panel (shares r_back, r_front)
        m.quad(le_back, le_front, le_front_b, le_back_b, -n_l, roof_col, ROOF)
        m.quad(le_back, r_back, r_front, le_front, (-1.0, 0.0, 0.0), roof_col, ROOF)
        m.quad(le_back, le_back_b, r_back_b, r_back, (0.0, 0.0, 1.0), roof_col, ROOF)
        m.quad(le_front_b, le_front, r_front, r_front_b, (0.0, 0.0, -1.0), roof_col, ROOF)
        # Ridge bottom connector: closes the V-gap between the two bottom edges
        m.quad(r_back_b, r_front_b, le_front_b, le_back_b, (0.0, -1.0, 0.0), roof_col, ROOF)
        # Gable end triangles at both wall ends (one triangle per end)
        for end in (-1, 1):
            ez = z + end * depth / 2.0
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
        m.quad(r_back, r_back_b, le_back_b, le_back, (0.0, -1.0, 0.0), roof_col, ROOF)
        m.quad(r_front, r_front_b, re_front_b, re_front, (0.0, 1.0, 0.0), roof_col, ROOF)
        m.quad(r_back_b, r_front_b, r_front, r_back, (1.0, 0.0, 0.0), roof_col, ROOF)
        m.quad(r_front_b, r_front, re_front, re_back_b, (-1.0, 0.0, 0.0), roof_col, ROOF)
        # Back slope panel (shares r_back, r_front)
        m.quad(le_back, le_front, le_front_b, le_back_b, -n_l, roof_col, ROOF)
        m.quad(le_back, r_back, r_front, le_front, (0.0, -1.0, 0.0), roof_col, ROOF)
        m.quad(le_back, le_back_b, r_back_b, r_back, (1.0, 0.0, 0.0), roof_col, ROOF)
        m.quad(le_front_b, le_front, r_front, r_front_b, (-1.0, 0.0, 0.0), roof_col, ROOF)
        # Ridge bottom connector
        m.quad(r_back_b, r_front_b, le_front_b, le_back_b, (0.0, -1.0, 0.0), roof_col, ROOF)
        # Gable end triangles at both wall ends (one triangle per end)
        for end in (-1, 1):
            ex = x + end * width / 2.0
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


STYLES = {
    "european_hall": dict(
        kind="industry_european_hall", width=24.0, depth=18.0, hall_h=9.0, seed=201,
        wall="#8d5a46", base="#a39c8e", trim="#d7d0c0", frame="#4a4742", metal="#34383a",
        roof="#8d4a37", stone="#b3a995", paving="#9c9890", glass="#4a5761",
        sign1="#2e4f7a", sign2="#7a3a35", sign3="#3f6d4f"),
    "american_warehouse": dict(
        kind="industry_american_warehouse", width=22.0, depth=16.0, hall_h=8.0, seed=202,
        wall="#7d3f33", base="#a39c8e", trim="#cfc8b8", frame="#d9d6cc", metal="#34383a",
        roof="#4d5054", stone="#a49b8e", paving="#9b978c", glass="#4a5761",
        sign1="#7a2f2a", sign2="#2d4a6b", sign3="#2f5d3f"),
    "indian_mill": dict(
        kind="industry_indian_mill", width=20.0, depth=14.0, hall_h=8.0, seed=203,
        wall="#a5503a", base="#928c80", trim="#ddd5c4", frame="#e4dfd2", metal="#34383a",
        roof="#85827b", stone="#b7b2a6", paving="#9a958b", glass="#4a5761",
        sign1="#2f7d4f", sign2="#e0a526", sign3="#b2362f"),
}


def _hall_walls(m, sides, wall_col, kind, hh):
    """Close all four walls up to the eaves."""
    for side in sides:
        com.wall(m, side, -side.width / 2.0, side.width / 2.0, 0.0, hh, wall_col, kind)


def _plinth(m, sides, base_col):
    """Stone plinth around the base."""
    com.perimeter_band(m, sides, -0.10, 0.55, 0.0, 0.10, base_col, STONE, 0.03)


def _loading_docks(m, side, wall_col, base_col, hw, hh, dock_w=2.8, dock_n=4,
                   frame_col=None, metal_col=None):
    """Loading dock bays along one side, with dock doors and frames."""
    if frame_col is None:
        frame_col = "#4a4742"
    if metal_col is None:
        metal_col = "#34383a"
    step = side.width / dock_n
    for i in range(dock_n):
        x0 = -side.width / 2.0 + i * step
        x1 = x0 + dock_w
        cx = (x0 + x1) / 2.0
        # dock opening in wall
        com.wall(m, side, cx - dock_w / 2.0, cx + dock_w / 2.0, 0.0, 3.4, wall_col, BRICK)
        com.wall(m, side, cx - dock_w / 2.0, cx + dock_w / 2.0, 3.4, hh, wall_col, BRICK)
        # dock door frame
        m.box((side.face + 0.06, 1.6, cx), (0.07, 1.6, dock_w - 0.4),
              shade(base_col, 0.8), STONE)
        m.box((side.face + 0.14, 0.0, cx), (0.04, 0.10, dock_w - 0.5), metal_col, TRIM)
        com.wall(m, side, cx - dock_w / 2.0 + 0.1, cx + dock_w / 2.0 - 0.1,
                 3.4, 3.55, frame_col, TRIM, -0.02, 0.10)


def _chimney(m, cx, cz, hh, base_col, roof_col, trim, height=12.0):
    """Tall brick chimney rising from the roof."""
    m.box((cx, hh + height / 2.0, cz), (1.1, height, 1.1), shade(base_col, 0.82), BRICK)
    m.box((cx, hh + height + 0.15, cz), (1.35, 0.5, 1.35), trim, STONE)


def _clock_gable(m, front, hh, d, wall_col, trim, sign_col, text="HALL"):
    """Clock gable on the front facade with a readable clock face."""
    gw, gh = 5.2, 3.4
    ez = d / 2.0
    m.box((0.0, hh + gh / 2.0, ez + 0.06), (gw, gh, 0.28), wall_col, BRICK)
    m.box((0.0, hh + gh / 2.0 + 0.07, ez + 0.10), (gw + 0.18, gh + 0.18, 0.10),
          trim, STONE)
    m.cylinder((0.0, hh + gh / 2.0, ez + 0.17), 1.25, 0.06, sign_col, TRIM, sides=24)
    m.cylinder((0.0, hh + gh / 2.0, ez + 0.171), 0.75, 0.04,
               shade(sign_col, 1.5), TRIM, sides=16)


def _sawtooth_roof(m, w, d, hh, roof_col, wall_col, seed):
    """Sawtooth roof: sloped back panels with vertical glazed teeth."""
    pitch = 2.4
    n_teeth = 6
    t_step = w / n_teeth
    hw, hd = w / 2.0, d / 2.0
    for i in range(n_teeth):
        x0 = -hw + i * t_step
        x1 = x0 + t_step
        cx = (x0 + x1) / 2.0
        # sloped back panel
        m.quad((x0, hh, hd), (x1, hh, hd),
               (cx, hh + pitch, hd - 0.02), (cx, hh + pitch, hd - 0.02),
               (0, 0, 1), roof_col, ROOF)
        # vertical glazed tooth face
        m.quad((cx, hh, hd - 0.04), (cx + t_step * 0.62, hh, hd - 0.04),
               (cx + t_step * 0.62, hh + pitch, hd - 0.04),
               (cx, hh + pitch, hd - 0.04), (0, 0, 1), wall_col, BRICK)
        m.quad((cx, hh, hd - 0.04), (cx, hh + pitch, hd - 0.04),
               (cx, hh + pitch, hd), (cx, hh, hd), (-1, 0, 0), wall_col, BRICK)
        m.quad((cx + t_step * 0.62, hh, hd - 0.04),
               (cx + t_step * 0.62, hh + pitch, hd - 0.04),
               (cx + t_step * 0.62, hh + pitch, hd),
               (cx + t_step * 0.62, hh, hd), (1, 0, 0), wall_col, BRICK)
        m.quad((cx, hh + pitch, hd - 0.04),
               (cx + t_step * 0.62, hh + pitch, hd - 0.04),
               (cx + t_step * 0.62, hh + pitch, hd),
               (cx, hh + pitch, hd), (0, 1, 0), roof_col, ROOF)
    # back gable end closes the hall
    m.quad((-hw, hh, -hd), (hw, hh, -hd),
           (hw, hh + pitch, -hd), (-hw, hh + pitch, -hd),
           (0, 0, -1), wall_col, BRICK)


def _water_tank(m, cx, cz, hh, roof_col, trim, stand_h=1.1, tank_r=0.75, tank_h=1.5):
    """Water tank on a stand behind the hall."""
    leg_h = stand_h
    for dx in (-0.4, 0.4):
        for dz in (-0.4, 0.4):
            m.box((cx + dx, hh + leg_h / 2.0, cz + dz), (0.10, leg_h, 0.10),
                  shade(trim, 0.85), TRIM)
    m.cylinder((cx, hh + leg_h + tank_h / 2.0, cz), tank_r, tank_h, roof_col, ROOF, sides=12)
    m.cylinder((cx, hh + leg_h + tank_h + 0.10, cz), tank_r + 0.07, 0.10,
               trim, STONE, sides=12)


def build_industry_european_hall(m, st, rng):
    """European gabled-brick industry hall with chimney, loading docks, clock gable."""
    w, d = st["width"], st["depth"]
    hh = st["hall_h"]
    sides = com.sides_of(w, d)
    front, back, right, left = sides[0], sides[2], sides[1], sides[3]
    wall_col, trim, frame, metal = st["wall"], st["trim"], st["frame"], st["metal"]
    base_col = st["base"]
    roof_col = st["roof"]
    hw, hd = w / 2.0, d / 2.0

    # Main hall walls up to the eaves.
    _hall_walls(m, sides, wall_col, BRICK, hh)
    _plinth(m, sides, base_col)

    # Gabled roof using the connected gable_roof helper (shared ridge vertices).
    gable_roof(m, w, d, hh, 3.6, roof_col, trim, wall_col, BRICK,
               ridge_along="z", overhang_eave=0.30, overhang_end=0.34,
               barge_col=trim, tiles=True)

    # Tall chimney at the rear corner - sits on the roof.
    _chimney(m, -hw * 0.35, -hd * 0.35, hh, base_col, roof_col, trim, height=12.0)

    # Clock gable on the front facade with readable clock face.
    _clock_gable(m, front, hh, d, wall_col, trim, st["sign1"], "HALL")

    # Loading dock bays on the right side.
    _loading_docks(m, right, wall_col, base_col, hw, hh,
                   frame_col=frame, metal_col=metal)

    # side windows on the hall (left side)
    com.grid_floor(m, left, rng, 0.0, hh, 3, 1.0, 1.4, 1.0, 0.6, 0.22,
                   wall_col, BRICK, frame, trim, trim, STONE, leaves=2, transom=True)

    # forecourt
    com.pavement(m, w, d / 2.0, st, rng, depth=3.0)
    for x in (-hw + 0.4, hw - 0.4):
        com.bollard(m, x, d / 2.0 + 2.4)


def build_industry_american_warehouse(m, st, rng):
    """American brick warehouse with loading docks, water tower and stack."""
    w, d = st["width"], st["depth"]
    hh = st["hall_h"]
    sides = com.sides_of(w, d)
    front, back, right, left = sides[0], sides[2], sides[1], sides[3]
    wall_col, trim, frame, metal = st["wall"], st["trim"], st["frame"], st["metal"]
    base_col = st["base"]
    roof_col = st["roof"]
    hw, hd = w / 2.0, d / 2.0

    # Main hall walls up to the eaves (flat-top warehouse).
    _hall_walls(m, sides, wall_col, BRICK, hh)
    _plinth(m, sides, base_col)

    # Flat roof slab with parapet.
    com.roof_slab(m, w, d, hh, roof_col)
    com.parapet(m, w, d, hh, 0.9, wall_col, trim, BRICK)

    # Loading dock bays along the front.
    _loading_docks(m, front, wall_col, base_col, hw, hh,
                   frame_col=frame, metal_col=metal)

    # side windows
    com.grid_floor(m, right, rng, 0.0, hh, 3, 1.0, 1.4, 1.0, 0.6, 0.22,
                   wall_col, BRICK, frame, trim, trim, STONE, leaves=2, transom=True)

    # water tower on the rear-left corner
    _water_tank(m, -hw * 0.4, -hd * 0.4, hh, roof_col, trim)

    # single stack at rear-right
    _chimney(m, hw * 0.4, -hd * 0.4, hh, base_col, roof_col, trim, height=10.0)

    # forecourt
    com.pavement(m, w, d / 2.0, st, rng, depth=3.0)
    for x in (-hw + 0.4, hw - 0.4):
        com.bollard(m, x, d / 2.0 + 2.4)


def build_industry_indian_mill(m, st, rng):
    """Indian sawtooth-roof mill with chimney and water tank."""
    w, d = st["width"], st["depth"]
    hh = st["hall_h"]
    sides = com.sides_of(w, d)
    front, back, right, left = sides[0], sides[2], sides[1], sides[3]
    wall_col, trim, frame, metal = st["wall"], st["trim"], st["frame"], st["metal"]
    base_col = st["base"]
    roof_col = st["roof"]
    hw, hd = w / 2.0, d / 2.0

    # Main hall walls up to the eaves.
    _hall_walls(m, sides, wall_col, BRICK, hh)
    _plinth(m, sides, base_col)

    # Sawtooth roof along the front (+Z) slope.
    _sawtooth_roof(m, w, d, hh, roof_col, wall_col, st["seed"])

    # Tall brick chimney at rear-left.
    _chimney(m, -hw * 0.3, -hd * 0.3, hh, base_col, roof_col, trim, height=13.0)

    # Water tank on a stand behind the hall.
    _water_tank(m, hw * 0.35, hd * 0.25, hh, roof_col, trim)

    # Compound wall stubs at front corners.
    for sx in (-hw + 0.9, hw - 0.9):
        m.box((sx, 1.2, d / 2.0 + 0.06), (0.5, 2.4, 0.14), shade(base_col, 0.88), STONE)

    # side windows
    com.grid_floor(m, left, rng, 0.0, hh, 3, 1.0, 1.4, 1.0, 0.6, 0.22,
                   wall_col, BRICK, frame, trim, trim, STONE, leaves=2, transom=True)
    com.grid_floor(m, right, rng, 0.0, hh, 3, 1.0, 1.4, 1.0, 0.6, 0.22,
                   wall_col, BRICK, frame, trim, trim, STONE, leaves=2, transom=True)

    # forecourt
    com.pavement(m, w, d / 2.0, st, rng, depth=3.0)
    for x in (-hw + 0.4, hw - 0.4):
        com.bollard(m, x, d / 2.0 + 2.4)


BUILDERS = {
    "industry_european_hall": build_industry_european_hall,
    "industry_american_warehouse": build_industry_american_warehouse,
    "industry_indian_mill": build_industry_indian_mill,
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
            path = os.path.join(out, f"industry_{name}{suffix}.glb")
            bpy.ops.export_scene.gltf(
                filepath=path, export_format="GLB", export_yup=True,
                export_materials="NONE", export_vertex_color="ACTIVE",
                export_active_vertex_color_when_no_material=True)
            size = os.path.getsize(path) / (1024.0 * 1024.0)
            print(f"industry_{name}{suffix}: {triangles} triangles, {size:.2f} MB")


if __name__ == "__main__":
    main()
