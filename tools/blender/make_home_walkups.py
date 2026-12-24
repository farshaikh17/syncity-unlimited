"""Builds the V3-811 walk-up flats in Blender and saves them as .glb files.

Run:  blender --background --python tools/blender/make_home_walkups.py -- <out folder>
  or  python tools/blender/make_home_walkups.py <out folder>      (needs `pip install bpy`)

Three walk-ups (four floors, no lift), each exported as a close mesh and a lighter
`_mid` mesh:
  home_walkup_euro - European stone-rendered block with mansard roof and dormers
  home_walkup_us   - American red-brick walk-up with stoop, fire escape and roof tank
  home_walkup_in   - Indian painted flats with balconies, chajjas and roof tanks

Coordinates are the game's: +Y up, the street side is +Z. Mesh attributes follow
make_apartment.py: colour rgb = base colour, alpha = material kind, UV = pane
coordinates, UV2 = (baked corner shade, random glass seed).
"""

import math
import os
import random
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_apartment as apt  # noqa: E402
from make_home_common import (  # noqa: E402
    BRICK, GLASS, PLASTER, PLANT, ROOF, STONE, TRIM, UP, Side, bar, chajja,
    cone_roof,
    drainpipe, export_style, gable_roof, glazed, glazed_door, grid_floor,
    louver_panel, mansard_roof, oriented_box, panel_door, parapet_ring,
    pavement_strip,
    planter_bed, potted_plant, railing, rgb, roof_slab, shade, shutter_pairs, sides_of,
    sign_board, sign_text, tri, wall, wall_openings, window_grill, window_unit)

STYLES = {
    "euro": dict(
        kind="walkup_euro", width=14.4, depth=11.2, seed=511,
        ground_h=3.9, floor_h=3.05, floors=4, mansard_rise=2.6, mansard_inset=1.0,
        wall="#c6b594", upper="#cab99a", base="#928b7f", trim="#dcd4c2",
        roof="#4d5258", seam="#3c4045", frame="#e3ddd0", shutter="#56605c",
        door="#2f4a44", metal="#2f3436", paving="#9d988d", slab="#b7b1a4",
        board="#3b4342", letter="#efe6cf", pot="#9a5a40"),
    "us": dict(
        kind="walkup_us", width=15.0, depth=11.4, seed=522,
        ground_h=4.0, floor_h=3.1, floors=4,
        wall="#8d4d3a", base="#a39c8e", trim="#cfc8b8", frame="#d9d6cc",
        roof="#4d5054", metal="#2c2f31", door="#5b3a2e", brick="#8d4d3a",
        upper="#7a4030", paving="#9b968c", slab="#b0a695", tank="#6e7478",
        stand="#5a5f62", board="#2c2f31", letter="#f0e8d4"),
    "in": dict(
        kind="walkup_in", width=16.0, depth=12.0, seed=533,
        ground_h=3.5, floor_h=3.0, floors=4, parapet=0.9,
        wall="#e8dcc4", base="#a89d8d", trim="#e6dfcf", band="#d9c7ae",
        frame="#eae4d8", door="#6e442c", metal="#3b4143", grill="#424a4c",
        roof="#85827b", tank="#2a3032", steel="#8b9396", pastel1="#d8b4a0", pastel2="#bcd4c6",
        pastel3="#c8c4d8", cloth1="#c96a5a", cloth2="#d8d2c2",
        board="#3b4342", letter="#efe6cf",
        paving="#9a958b", slab="#b4aea2"),
}


def band_all(m, sides, y0, y1, out, colour, kind=STONE, overhang=0.0):
    for side in sides:
        half = side.width / 2.0 + overhang
        bar(m, side, -half, half, y0, y1, 0.0, out, colour, kind)


def fire_escape(m, side, rng, y0, y1, s_pos, colour, metal_kind=TRIM):
    """An exterior metal fire-escape ladder and landings fixed to `side` (close mesh only)."""
    if apt.LITE:
        return
    # vertical ladder rails standing just off the wall face
    for ds in (-0.18, 0.18):
        bar(m, side, s_pos + ds - 0.025, s_pos + ds + 0.025, y0, y1, 0.65, 0.70, colour, metal_kind)
    for k in range(int((y1 - y0) / 0.34)):
        yy = y0 + (k + 0.5) * 0.34
        bar(m, side, s_pos - 0.18, s_pos + 0.18, yy, yy + 0.03, 0.65, 0.70, colour, metal_kind)
    # landings at each upper floor tying into the wall
    for f in range(1, 4):
        fy = y0 + f * 3.1
        bar(m, side, s_pos - 0.78, s_pos + 0.78, fy - 0.05, fy + 0.03, 0.0, 0.92, colour, metal_kind)
        bar(m, side, s_pos - 0.78, s_pos + 0.78, fy + 0.88, fy + 0.94, 0.87, 0.92, colour, metal_kind)
        for ds in (-0.76, -0.38, 0.0, 0.38, 0.76):
            bar(m, side, s_pos + ds - 0.02, s_pos + ds + 0.02, fy + 0.03, fy + 0.90, 0.87, 0.91, colour, metal_kind)
        for ds in (-0.76, 0.76):
            bar(m, side, s_pos + ds - 0.02, s_pos + ds + 0.02, fy + 0.88, fy + 0.94, 0.0, 0.90, colour, metal_kind)


def dormer(m, side, rng, cx, y0, y1, depth, width, rise, roof_col, ridge_col,
           wall_col, frame, trim, kind=PLASTER):
    """A closed gabled dormer projecting out of a mansard roof slope on `side`."""
    hw = width / 2.0
    d_back = -depth
    win_y0, win_y1 = y0 + 0.30, y1 - 0.25
    wall_openings(m, side, cx - hw, cx + hw, y0, y1,
                  [(cx - 0.45, cx + 0.45, win_y0, win_y1)], wall_col, kind)
    if apt.LITE:
        glazed(m, side, rng, cx - 0.45, cx + 0.45, win_y0, win_y1, 0.12,
               frame, trim, leaves=2, transom=False)
    else:
        window_unit(m, side, rng, cx - 0.45, cx + 0.45, win_y0, win_y1,
                    0.14, frame, trim, trim, STONE, leaves=2, transom=False)
    # Closed side cheeks and back wall into the mansard roof
    bar(m, side, cx - hw, cx - hw + 0.14, y0, y1, d_back, 0.0, wall_col, kind)
    bar(m, side, cx + hw - 0.14, cx + hw, y0, y1, d_back, 0.0, wall_col, kind)
    bar(m, side, cx - hw, cx + hw, y0, y0 + 0.14, d_back, 0.0, wall_col, kind)
    # World centre for the dormer gable roof (flush with front face at d=0.0)
    world_c = side.p(cx, 0.0, d_back / 2.0)
    gable_roof(m, width, depth, y1, rise, roof_col, ridge_col, wall_col,
               kind, x=world_c.x, z=world_c.z, ridge_along="z",
               overhang_eave=0.14, overhang_end=0.16, thickness=0.11,
               barge_col=trim, tiles=False)


# ---------------------------------------------------------------------------
# European walk-up: stone-rendered block, mansard roof, dormers
# ---------------------------------------------------------------------------
def build_walkup_euro(m, st, rng):
    w, d = st["width"], st["depth"]
    g, fh, floors = st["ground_h"], st["floor_h"], st["floors"]
    top = g + (floors - 1) * fh
    sides = sides_of(w, d)
    front, right, back, left = sides
    wall_col, upper, base, trim = st["wall"], st["upper"], st["base"], st["trim"]
    roof_col, seam = st["roof"], st["seam"]
    frame, metal = st["frame"], st["metal"]
    door_col, shutter = st["door"], st["shutter"]
    hw, hd = w / 2.0, d / 2.0

    # --- front wall: ground floor entrance + windows --------------------
    door_s0, door_s1 = -1.10, 0.10
    door_y0, door_y1 = 0.30, 2.90
    gw = [(-6.30, -4.90), (1.90, 3.30)]
    win_y0, win_y1 = 1.05, 2.85
    f_open = [(door_s0, door_s1, door_y0, door_y1),
              (gw[0][0], gw[0][1], win_y0, win_y1),
              (gw[1][0], gw[1][1], win_y0, win_y1)]
    wall_openings(m, front, -hw, hw, 0.0, g, f_open, wall_col, PLASTER)
    # plinth
    bar(m, front, -hw - 0.04, door_s0 - 0.02, 0.0, 0.55, 0.0, 0.08,
        shade(base, 0.94), STONE)
    bar(m, front, door_s1 + 0.02, hw + 0.04, 0.0, 0.55, 0.0, 0.08,
        shade(base, 0.94), STONE)
    panel_door(m, front, rng, door_s0, door_s1, door_y0, door_y1, 0.26, trim, door_col,
               trim, STONE, panels=3, transom=True, transom_y=2.42)
    if not apt.LITE:
        for s0, s1 in ((door_s0 - 0.18, door_s0 - 0.02), (door_s1 + 0.02, door_s1 + 0.18)):
            bar(m, front, s0, s1, door_y0, door_y1 + 0.18, 0.0, 0.09, trim, STONE)
        bar(m, front, door_s0 - 0.26, door_s1 + 0.26, door_y1 + 0.12, door_y1 + 0.28,
            0.0, 0.16, trim, STONE)
    for a, b in gw:
        window_unit(m, front, rng, a, b, win_y0, win_y1, 0.20, frame, trim, trim,
                    STONE, leaves=2, transom=True)
        if not apt.LITE:
            shutter_pairs(m, front, a, b, win_y0 + 0.03, win_y1 - 0.03, shutter)
    # name board above the door
    sign_board(m, front, door_s0 - 1.55, door_s1 + 1.55, 3.08, 3.58,
               st["board"], trim, "VONDEL HOUSE", st["letter"], height=0.28)
    # steps up to the entrance
    m.box(((door_s0 + door_s1) / 2.0, 0.275, hd + 0.30),
          (1.45, 0.55, 0.60), shade(base, 0.98), STONE)
    m.box(((door_s0 + door_s1) / 2.0, 0.125, hd + 0.72),
          (1.75, 0.25, 0.52), shade(base, 1.02), STONE)

    # --- upper floors ----------------------------------------------------
    for fl in range(1, floors):
        yb = g + (fl - 1) * fh
        yt = yb + fh
        u_open = [(-6.30, -4.90, yb + 0.95, yt - 0.55),
                  (1.90, 3.30, yb + 0.95, yt - 0.55)]
        wall_openings(m, front, -hw, hw, yb, yt, u_open, upper, PLASTER)
        for a, b, oy0, oy1 in u_open:
            window_unit(m, front, rng, a, b, oy0, oy1, 0.19, frame, trim, trim,
                        STONE, leaves=2, transom=True)
            if not apt.LITE:
                shutter_pairs(m, front, a, b, oy0 + 0.03, oy1 - 0.03, shutter)

    # --- side walls ------------------------------------------------------
    for side in (right, left):
        sw = side.width / 2.0
        s_open = [(-2.30, -0.90, 1.05, 2.85), (0.90, 2.30, 1.05, 2.85)]
        wall_openings(m, side, -sw, sw, 0.0, g,
                      [(a, b, oy0, oy1) for a, b, oy0, oy1 in s_open],
                      wall_col, PLASTER)
        for a, b, oy0, oy1 in s_open:
            window_unit(m, side, rng, a, b, oy0, oy1, 0.18, frame, trim, trim,
                        STONE, leaves=2, transom=True)
        for fl in range(1, floors):
            yb = g + (fl - 1) * fh
            yt = yb + fh
            s_open = [(-2.30, -0.90, yb + 0.95, yt - 0.55),
                      (0.90, 2.30, yb + 0.95, yt - 0.55)]
            wall_openings(m, side, -sw, sw, yb, yt,
                          [(a, b, oy0, oy1) for a, b, oy0, oy1 in s_open],
                          upper, PLASTER)
            for a, b, oy0, oy1 in s_open:
                window_unit(m, side, rng, a, b, oy0, oy1, 0.18, frame, trim, trim,
                            STONE, leaves=2, transom=True)

    # --- back wall -------------------------------------------------------
    bw = back.width / 2.0
    b_open = [(-3.10, -1.70, 1.05, 2.85), (1.70, 3.10, 1.05, 2.85)]
    wall_openings(m, back, -bw, bw, 0.0, g,
                  [(a, b, oy0, oy1) for a, b, oy0, oy1 in b_open],
                  wall_col, PLASTER)
    for a, b, oy0, oy1 in b_open:
        window_unit(m, back, rng, a, b, oy0, oy1, 0.18, frame, trim, trim,
                    STONE, leaves=2, transom=True)
    for fl in range(1, floors):
        yb = g + (fl - 1) * fh
        yt = yb + fh
        b_open = [(-3.10, -1.70, yb + 0.95, yt - 0.55),
                  (1.70, 3.10, yb + 0.95, yt - 0.55)]
        wall_openings(m, back, -bw, bw, yb, yt,
                      [(a, b, oy0, oy1) for a, b, oy0, oy1 in b_open],
                      upper, PLASTER)
        for a, b, oy0, oy1 in b_open:
            window_unit(m, back, rng, a, b, oy0, oy1, 0.18, frame, trim, trim,
                        STONE, leaves=2, transom=True)

    # --- bands and cornice -----------------------------------------------
    band_all(m, sides, g - 0.12, g + 0.10, 0.06, shade(trim, 0.96), STONE, 0.02)
    band_all(m, sides, top - 0.14, top + 0.02, 0.07, shade(trim, 0.96), STONE)
    for y0, y1, out in ((top - 0.40, top - 0.26, 0.10), (top - 0.26, top - 0.12, 0.22),
                        (top - 0.12, top - 0.02, 0.36)):
        band_all(m, sides, y0, y1, out, trim, STONE, 0.0)

    # --- mansard roof ----------------------------------------------------
    mansard_roof(m, w, d, top, st["mansard_inset"], st["mansard_rise"], roof_col,
                 ROOF, eave_over=0.30, seams=True, seam_col=seam)
    # dormers on the front slope
    for cx in (-3.6, 0.0, 3.6):
        dormer(m, front, rng, cx, top + 0.25, top + 1.90, 1.40, 2.2, 0.65,
               roof_col, seam, wall_col, frame, trim, PLASTER)
    # dormers on the back slope
    for cx in (-3.4, 3.4):
        dormer(m, back, rng, cx, top + 0.25, top + 1.90, 1.40, 2.2, 0.65,
               roof_col, seam, wall_col, frame, trim, PLASTER)
    # downpipes
    drainpipe(m, front, -hw + 0.30, 0.60, top - 0.40, shade(metal, 1.55),
              out=0.11, straps=5)
    drainpipe(m, back, bw - 0.40, 0.60, top - 0.40, shade(metal, 1.55),
              out=0.11, straps=5)

    # --- front pavement and planters ------------------------------------
    fz = hd
    pavement_strip(m, w, fz, st, rng, depth=2.2)
    planter_bed(m, rng, -4.6, fz + 0.9, 2.6, 0.95, 0.36, shade(base, 0.96),
                leaf_col="#4c6337", flowers=("#b7526a", "#d9c35a"))
    planter_bed(m, rng, 4.6, fz + 0.9, 2.6, 0.95, 0.36, shade(base, 0.96),
                leaf_col="#4c6337", flowers=("#c96a5a", "#dcd6e2"))


# ---------------------------------------------------------------------------
# American walk-up: red brick, stoop, fire escape, roof tank
# ---------------------------------------------------------------------------
def build_walkup_us(m, st, rng):
    w, d = st["width"], st["depth"]
    g, fh, floors = st["ground_h"], st["floor_h"], st["floors"]
    top = g + (floors - 1) * fh
    sides = sides_of(w, d)
    front, right, back, left = sides
    wall_col, base, trim, frame = st["wall"], st["base"], st["trim"], st["frame"]
    metal, door_col, brick = st["metal"], st["door"], st["brick"]
    upper = st["upper"]
    hw, hd = w / 2.0, d / 2.0

    # --- front wall: brick, stoop entrance ------------------------------
    door_s0, door_s1 = -0.85, 0.85
    door_y0, door_y1 = 0.60, 2.86
    gw = [(-6.10, -4.30), (4.30, 6.10)]
    win_y0, win_y1 = 1.05, 2.75
    f_open = [(door_s0, door_s1, door_y0, door_y1),
              (gw[0][0], gw[0][1], win_y0, win_y1),
              (gw[1][0], gw[1][1], win_y0, win_y1)]
    wall_openings(m, front, -hw, hw, 0.0, g, f_open, wall_col, BRICK)
    # stone foundation skirt
    bar(m, front, -hw - 0.04, door_s0 - 0.02, 0.0, 0.50, 0.0, 0.07,
        shade(base, 0.92), STONE)
    bar(m, front, door_s1 + 0.02, hw + 0.04, 0.0, 0.50, 0.0, 0.07,
        shade(base, 0.92), STONE)
    glazed_door(m, front, rng, door_s0, door_s1, door_y0, door_y1, 0.18, trim, trim,
                leaves=1, transom_y=2.34, kick=0.80, plain=True, door_col=door_col)
    if not apt.LITE:
        for s0, s1 in ((door_s0 - 0.16, door_s0 - 0.02), (door_s1 + 0.02, door_s1 + 0.16)):
            bar(m, front, s0, s1, door_y0, door_y1 + 0.14, 0.0, 0.09, trim, TRIM)
        bar(m, front, door_s0 - 0.22, door_s1 + 0.22, door_y1 + 0.08, door_y1 + 0.22,
            0.0, 0.18, trim, TRIM)
    for a, b in gw:
        window_unit(m, front, rng, a, b, win_y0, win_y1, 0.18, frame, trim, trim,
                    STONE, leaves=2, transom=True)
    # name board
    sign_board(m, front, door_s0 - 1.55, door_s1 + 1.55, 3.06, 3.56,
               st["board"], trim, "CEDAR COURT", st["letter"], height=0.28)
    # stoop steps rising from the street
    step_w = 2.6
    m.box((0.0, 0.30, hd + 0.34), (step_w, 0.60, 0.68), shade(st["slab"], 0.98), STONE)
    m.box((0.0, 0.15, hd + 0.80), (step_w + 0.35, 0.30, 0.62), shade(base, 1.02), STONE)
    m.box((0.0, 0.06, hd + 1.20), (step_w + 0.55, 0.12, 0.52), shade(base, 1.04), STONE)
    # side handrails on the stoop
    if not apt.LITE:
        for sx in (-1.12, 1.12):
            m.box((sx, 0.92, hd + 0.62), (0.06, 0.06, 1.18), metal, TRIM)
            for zz, h0 in ((hd + 0.16, 0.60), (hd + 0.68, 0.30), (hd + 1.16, 0.12)):
                m.box((sx, (h0 + 0.92) / 2.0, zz), (0.05, 0.92 - h0, 0.05), metal, TRIM)

    # --- upper floors ----------------------------------------------------
    for fl in range(1, floors):
        yb = g + (fl - 1) * fh
        yt = yb + fh
        u_open = [(-6.10, -4.30, yb + 0.95, yt - 0.55),
                  (4.30, 6.10, yb + 0.95, yt - 0.55)]
        wall_openings(m, front, -hw, hw, yb, yt, u_open, upper, BRICK)
        for a, b, oy0, oy1 in u_open:
            window_unit(m, front, rng, a, b, oy0, oy1, 0.18, frame, trim, trim,
                        STONE, leaves=2, transom=True)

    # --- side wall with fire escape (right side) -------------------------
    sw = right.width / 2.0
    s_open = [(-2.40, -0.90, 1.05, 2.75), (0.90, 2.40, 1.05, 2.75)]
    wall_openings(m, right, -sw, sw, 0.0, g,
                  [(a, b, oy0, oy1) for a, b, oy0, oy1 in s_open],
                  wall_col, BRICK)
    for a, b, oy0, oy1 in s_open:
        window_unit(m, right, rng, a, b, oy0, oy1, 0.18, frame, trim, trim,
                    STONE, leaves=2, transom=True)
    # fire escape centered between the windows on the right wall
    fire_escape(m, right, rng, 0.90, top - 0.4, 0.0, metal)
    for fl in range(1, floors):
        yb = g + (fl - 1) * fh
        yt = yb + fh
        s_open = [(-2.40, -0.90, yb + 0.95, yt - 0.55),
                  (0.90, 2.40, yb + 0.95, yt - 0.55)]
        wall_openings(m, right, -sw, sw, yb, yt,
                      [(a, b, oy0, oy1) for a, b, oy0, oy1 in s_open],
                      upper, BRICK)
        for a, b, oy0, oy1 in s_open:
            window_unit(m, right, rng, a, b, oy0, oy1, 0.18, frame, trim, trim,
                        STONE, leaves=2, transom=True)

    # --- left side wall --------------------------------------------------
    sw = left.width / 2.0
    s_open = [(-2.40, -0.90, 1.05, 2.75), (0.90, 2.40, 1.05, 2.75)]
    wall_openings(m, left, -sw, sw, 0.0, g,
                  [(a, b, oy0, oy1) for a, b, oy0, oy1 in s_open],
                  wall_col, BRICK)
    for a, b, oy0, oy1 in s_open:
        window_unit(m, left, rng, a, b, oy0, oy1, 0.18, frame, trim, trim,
                    STONE, leaves=2, transom=True)
    for fl in range(1, floors):
        yb = g + (fl - 1) * fh
        yt = yb + fh
        s_open = [(-2.40, -0.90, yb + 0.95, yt - 0.55),
                  (0.90, 2.40, yb + 0.95, yt - 0.55)]
        wall_openings(m, left, -sw, sw, yb, yt,
                      [(a, b, oy0, oy1) for a, b, oy0, oy1 in s_open],
                      upper, BRICK)
        for a, b, oy0, oy1 in s_open:
            window_unit(m, left, rng, a, b, oy0, oy1, 0.18, frame, trim, trim,
                        STONE, leaves=2, transom=True)

    # --- back wall -------------------------------------------------------
    bw = back.width / 2.0
    b_open = [(-3.40, -1.90, 1.05, 2.75), (1.90, 3.40, 1.05, 2.75)]
    wall_openings(m, back, -bw, bw, 0.0, g,
                  [(a, b, oy0, oy1) for a, b, oy0, oy1 in b_open],
                  wall_col, BRICK)
    for a, b, oy0, oy1 in b_open:
        window_unit(m, back, rng, a, b, oy0, oy1, 0.18, frame, trim, trim,
                    STONE, leaves=2, transom=True)
    for fl in range(1, floors):
        yb = g + (fl - 1) * fh
        yt = yb + fh
        b_open = [(-3.40, -1.90, yb + 0.95, yt - 0.55),
                  (1.90, 3.40, yb + 0.95, yt - 0.55)]
        wall_openings(m, back, -bw, bw, yb, yt,
                      [(a, b, oy0, oy1) for a, b, oy0, oy1 in b_open],
                      upper, BRICK)
        for a, b, oy0, oy1 in b_open:
            window_unit(m, back, rng, a, b, oy0, oy1, 0.18, frame, trim, trim,
                        STONE, leaves=2, transom=True)

    # --- bands and cornice -----------------------------------------------
    band_all(m, sides, g - 0.12, g + 0.10, 0.06, shade(trim, 0.96), STONE, 0.02)
    band_all(m, sides, top - 0.14, top + 0.02, 0.07, shade(trim, 0.96), STONE)
    for y0, y1, out in ((top - 0.40, top - 0.26, 0.10), (top - 0.26, top - 0.12, 0.22),
                        (top - 0.12, top - 0.02, 0.36)):
        band_all(m, sides, y0, y1, out, trim, STONE, 0.0)

    # --- flat roof with water tank ---------------------------------------
    roof_slab(m, w, d, top, st["roof"])
    parapet_ring(m, w, d, top, 0.75, wall_col, trim, PLASTER, thickness=0.24)
    # wooden tank stand + steel tank
    tx, tz = -4.4, -3.4
    stand_h = 1.10
    for dx in (-0.30, 0.30):
        for dz in (-0.30, 0.30):
            m.box((tx + dx, top + stand_h / 2.0, tz + dz),
                  (0.12, stand_h, 0.12), st["stand"], TRIM)
    m.box((tx, top + stand_h + 0.04, tz), (0.95, 0.08, 0.95), shade(st["stand"], 0.9), TRIM)
    m.cylinder((tx, top + stand_h + 0.10 + 0.85, tz), 0.62, 1.70, st["tank"], ROOF, sides=14)
    if not apt.LITE:
        for k in (0.35, 0.70):
            m.cylinder((tx, top + stand_h + 0.10 + 1.70 * k, tz), 0.645, 0.08,
                       shade(st["tank"], 1.5), ROOF, sides=14)
    # downpipes at front corners
    drainpipe(m, front, hw - 0.35, 0.55, top - 0.35, trim, out=0.11, straps=5)
    drainpipe(m, back, bw - 0.40, 0.55, top - 0.35, trim, out=0.11, straps=5)

    # --- front pavement --------------------------------------------------
    fz = hd
    pavement_strip(m, w, fz, st, rng, depth=2.0)


# ---------------------------------------------------------------------------
# Indian walk-up: pastel flats, balconies, chajjas, terrace tanks
# ---------------------------------------------------------------------------
def build_walkup_in(m, st, rng):
    w, d = st["width"], st["depth"]
    g, fh, floors = st["ground_h"], st["floor_h"], st["floors"]
    top = g + (floors - 1) * fh
    sides = sides_of(w, d)
    front, right, back, left = sides
    wall_col, base, trim, band = st["wall"], st["base"], st["trim"], st["band"]
    frame, metal, grill = st["frame"], st["metal"], st["grill"]
    door_col = st["door"]
    tank_col, steel, slab_col = st["tank"], st["steel"], st["slab"]
    pastel = [st["pastel1"], st["pastel2"], st["pastel3"]]
    hw, hd = w / 2.0, d / 2.0
    plinth = 0.45

    # --- front wall: ground floor ---------------------------------------
    door_s0, door_s1 = -1.30, -0.30
    door_y0, door_y1 = plinth + 0.02, 2.70
    gw = [(1.50, 3.00), (3.80, 5.40)]
    win_y0, win_y1 = 1.10, 2.55
    f_open = [(door_s0, door_s1, door_y0, door_y1),
              (gw[0][0], gw[0][1], win_y0, win_y1),
              (gw[1][0], gw[1][1], win_y0, win_y1)]
    wall_openings(m, front, -hw, hw, 0.0, g, f_open, wall_col, PLASTER)
    bar(m, front, -hw - 0.04, door_s0 - 0.02, 0.0, plinth, 0.0, 0.08,
        shade(base, 0.94), STONE)
    bar(m, front, door_s1 + 0.02, hw + 0.04, 0.0, plinth, 0.0, 0.08,
        shade(base, 0.94), STONE)
    panel_door(m, front, rng, door_s0, door_s1, door_y0, door_y1, 0.24, frame, door_col,
               trim, STONE, panels=3, transom=True, transom_y=2.22)
    if not apt.LITE:
        for s0, s1 in ((door_s0 - 0.16, door_s0 - 0.02), (door_s1 + 0.02, door_s1 + 0.16)):
            bar(m, front, s0, s1, door_y0, door_y1 + 0.16, 0.0, 0.09, trim, STONE)
        bar(m, front, door_s0 - 0.24, door_s1 + 0.24, door_y1 + 0.12, door_y1 + 0.28,
            0.0, 0.16, trim, STONE)
    for a, b in gw:
        window_unit(m, front, rng, a, b, win_y0, win_y1, 0.20, frame, trim, trim,
                    STONE, leaves=2, transom=True)
        window_grill(m, front, a, b, win_y0 + 0.02, win_y1 - 0.02, grill,
                     out=0.065, step=0.135, horizontals=2)
        chajja(m, front, a, b, win_y1 + 0.10, slab_col, extend=0.18, out=0.60)
    sign_board(m, front, -5.80, -2.00, 2.38, 2.86,
               st["board"], trim, "ANAND NIWAS", st["letter"], height=0.25)
    # entrance steps
    m.box(((door_s0 + door_s1) / 2.0, plinth / 2.0, hd + 0.30),
          (1.6, plinth, 0.62), shade(base, 1.0), STONE)
    m.box(((door_s0 + door_s1) / 2.0, plinth + 0.025, hd + 0.74),
          (1.9, 0.04, 0.58), shade(slab_col, 0.96), STONE)

    # --- upper floors: pastel walls, balconies, chajjas -----------------
    for fl in range(1, floors):
        yb = g + (fl - 1) * fh
        yt = yb + fh
        col = pastel[(fl - 1) % 3]
        kind = PLASTER
        u_open = [(-6.90, -5.30, yb + 0.95, yt - 0.55),
                  (-0.55, 1.05, yb + 0.95, yt - 0.55),
                  (3.40, 5.00, yb + 0.95, yt - 0.55)]
        wall_openings(m, front, -hw, hw, yb, yt,
                      [(a, b, oy0, oy1) for a, b, oy0, oy1 in u_open],
                      col, kind)
        for a, b, oy0, oy1 in u_open:
            window_unit(m, front, rng, a, b, oy0, oy1, 0.20, frame, trim, trim,
                        STONE, leaves=2, transom=True)
            window_grill(m, front, a, b, oy0 + 0.02, oy1 - 0.02, grill,
                         out=0.065, step=0.135, horizontals=2)
            chajja(m, front, a, b, oy1 + 0.09, slab_col, extend=0.18, out=0.58)
        # balcony on the centre bay with railings along the outer slab edge
        bx0, bx1 = -0.55, 1.05
        sx0, sx1 = bx0 - 0.15, bx1 + 0.15
        bal_d = 1.55
        bal_y = yb + 0.10
        m.box(((sx0 + sx1) / 2.0, yb + 0.05, hd + bal_d / 2.0),
              (sx1 - sx0, 0.10, bal_d), shade(slab_col, 0.90), STONE)
        if not apt.LITE:
            rail_h = 0.98
            for yy in (bal_y + 0.07, bal_y + rail_h - 0.05):
                bar(m, front, sx0, sx1, yy, yy + 0.05, bal_d - 0.07, bal_d - 0.02, metal, TRIM)
                for px in (sx0, sx1 - 0.05):
                    bar(m, front, px, px + 0.05, yy, yy + 0.05, 0.0, bal_d - 0.02, metal, TRIM)
            nb = max(4, int(round((sx1 - sx0) / 0.15)))
            for k in range(nb + 1):
                xx = sx0 + (sx1 - sx0) * k / nb
                bar(m, front, xx - 0.014, xx + 0.014, bal_y + 0.07, bal_y + rail_h - 0.05,
                    bal_d - 0.055, bal_d - 0.032, metal, TRIM)
            ns = max(4, int(round(bal_d / 0.18)))
            for px in (sx0 + 0.025, sx1 - 0.025):
                for k in range(1, ns):
                    zz = bal_d * k / ns
                    bar(m, front, px - 0.014, px + 0.014, bal_y + 0.07, bal_y + rail_h - 0.05,
                        zz - 0.014, zz + 0.014, metal, TRIM)
            potted_plant(m, rng, (bx0 + bx1) / 2.0, hd + 1.05,
                         0.32, 0.15, "#53703c", "#9a6448", count=20, y0=bal_y)

    # --- side walls ------------------------------------------------------
    for side in (right, left):
        sw = side.width / 2.0
        s_open = [(-2.60, -1.10, 1.10, 2.55), (1.10, 2.60, 1.10, 2.55)]
        wall_openings(m, side, -sw, sw, 0.0, g,
                      [(a, b, oy0, oy1) for a, b, oy0, oy1 in s_open],
                      wall_col, PLASTER)
        for a, b, oy0, oy1 in s_open:
            window_unit(m, side, rng, a, b, oy0, oy1, 0.19, frame, trim, trim,
                        STONE, leaves=2, transom=True)
            window_grill(m, side, a, b, oy0 + 0.02, oy1 - 0.02, grill,
                         out=0.06, step=0.14, horizontals=2)
            chajja(m, side, a, b, oy1 + 0.10, slab_col, extend=0.15, out=0.52)
        for fl in range(1, floors):
            yb = g + (fl - 1) * fh
            yt = yb + fh
            s_open = [(-2.60, -1.10, yb + 0.95, yt - 0.55),
                      (1.10, 2.60, yb + 0.95, yt - 0.55)]
            wall_openings(m, side, -sw, sw, yb, yt,
                          [(a, b, oy0, oy1) for a, b, oy0, oy1 in s_open],
                          wall_col, PLASTER)
            for a, b, oy0, oy1 in s_open:
                window_unit(m, side, rng, a, b, oy0, oy1, 0.19, frame, trim, trim,
                            STONE, leaves=2, transom=True)
                window_grill(m, side, a, b, oy0 + 0.02, oy1 - 0.02, grill,
                             out=0.06, step=0.14, horizontals=2)
                chajja(m, side, a, b, oy1 + 0.09, slab_col, extend=0.15, out=0.52)

    # --- back wall -------------------------------------------------------
    bw = back.width / 2.0
    b_open = [(-3.20, -1.60, 1.10, 2.55), (1.60, 3.20, 1.10, 2.55)]
    wall_openings(m, back, -bw, bw, 0.0, g,
                  [(a, b, oy0, oy1) for a, b, oy0, oy1 in b_open],
                  wall_col, PLASTER)
    for a, b, oy0, oy1 in b_open:
        window_unit(m, back, rng, a, b, oy0, oy1, 0.19, frame, trim, trim,
                    STONE, leaves=2, transom=True)
        window_grill(m, back, a, b, oy0 + 0.02, oy1 - 0.02, grill,
                     out=0.06, step=0.14, horizontals=2)
        chajja(m, back, a, b, oy1 + 0.10, slab_col, extend=0.15, out=0.52)
    for fl in range(1, floors):
        yb = g + (fl - 1) * fh
        yt = yb + fh
        b_open = [(-3.20, -1.60, yb + 0.95, yt - 0.55),
                  (1.60, 3.20, yb + 0.95, yt - 0.55)]
        wall_openings(m, back, -bw, bw, yb, yt,
                      [(a, b, oy0, oy1) for a, b, oy0, oy1 in b_open],
                      wall_col, PLASTER)
        for a, b, oy0, oy1 in b_open:
            window_unit(m, back, rng, a, b, oy0, oy1, 0.19, frame, trim, trim,
                        STONE, leaves=2, transom=True)
            window_grill(m, back, a, b, oy0 + 0.02, oy1 - 0.02, grill,
                         out=0.06, step=0.14, horizontals=2)
            chajja(m, back, a, b, oy1 + 0.09, slab_col, extend=0.15, out=0.52)
    # rear drainpipe
    drainpipe(m, back, bw - 0.40, 0.50, top, shade(metal, 1.5), out=0.11, straps=4)

    # --- bands -----------------------------------------------------------
    band_all(m, sides, g - 0.10, g + 0.10, 0.055, band, STONE)
    band_all(m, sides, top - 0.13, top + 0.02, 0.07, band, STONE)

    # --- flat roof: parapet, tanks, pipes --------------------------------
    roof_slab(m, w, d, top, st["roof"])
    parapet_ring(m, w, d, top, st["parapet"], wall_col, trim, PLASTER,
                 thickness=0.24)
    # black plastic tank on legs
    tx, tz = 4.2, -2.6
    leg_h = 0.62
    tank_r, tank_h = 0.52, 1.30
    for dx in (-0.40, 0.40):
        for dz in (-0.40, 0.40):
            m.box((tx + dx, top + leg_h / 2.0, tz + dz),
                  (0.10, leg_h, 0.10), shade(steel, 0.82), TRIM)
    m.box((tx, top + leg_h + 0.04, tz), (1.04, 0.08, 1.04), shade(steel, 0.9), TRIM)
    m.cylinder((tx, top + leg_h + 0.08 + tank_h / 2.0, tz), tank_r, tank_h,
               tank_col, ROOF, sides=12 if apt.LITE else 16)
    if not apt.LITE:
        for k in (0.3, 0.7):
            m.cylinder((tx, top + leg_h + 0.08 + tank_h * k, tz),
                       tank_r + 0.025, 0.07, shade(tank_col, 1.5), ROOF, sides=16)
    # smaller steel tank on a stand
    sx2, sz2 = 4.6, 1.8
    for dx in (-0.36, 0.36):
        for dz in (-0.32, 0.32):
            m.box((sx2 + dx, top + 0.26, sz2 + dz),
                  (0.09, 0.50, 0.09), shade(steel, 0.78), TRIM)
    m.box((sx2, top + 0.76, sz2), (0.90, 0.72, 0.78), steel, ROOF)
    # terrace pipes
    m.box((1.05, top + 0.10, -1.60), (2.2, 0.10, 0.12), shade(steel, 0.86), TRIM)
    m.box((1.05, top + 0.10, 0.90), (0.12, 0.10, 4.8), shade(steel, 0.86), TRIM)

    # --- front pavement and planter --------------------------------------
    fz = hd
    pavement_strip(m, w, fz, st, rng, depth=2.6)
    planter_bed(m, rng, 5.2, fz + 1.6, 3.4, 1.0, 0.38, shade(base, 1.0),
                leaf_col="#4e6938", flowers=("#c9605a", "#d8c35a"))


BUILDERS = {
    "walkup_euro": build_walkup_euro,
    "walkup_us": build_walkup_us,
    "walkup_in": build_walkup_in,
}


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    out = args[0] if args else "."
    for name, style in STYLES.items():
        export_style("home_walkup", name, style, BUILDERS[style["kind"]], out)


if __name__ == "__main__":
    main()
