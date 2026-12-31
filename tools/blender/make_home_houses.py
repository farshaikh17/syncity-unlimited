"""Builds the V3-811 houses in Blender and saves them as .glb files.

Run:  blender --background --python tools/blender/make_home_houses.py -- <out folder>
  or  python tools/blender/make_home_houses.py <out folder>      (needs `pip install bpy`)

Three homes, each exported as a close mesh and a lighter `_mid` mesh:
  home_house_euro  - European three-storey townhouse, clay tile gable roof
  home_house_us    - American timber bungalow with porch and front dormer
  home_house_in    - Indian two-storey house with porch balcony and roof terrace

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
    BRICK, GLASS, PLASTER, PLANT, ROOF, STONE, TRIM, UP, Side, bar, cone_roof, drainpipe,
    export_style, gable_roof, glazed, glazed_door, grid_floor, panel_door,
    parapet_ring, pavement_strip, planter_bed, potted_plant, rgb, roof_slab,
    shade, sides_of, sign_board, tri, wall, wall_openings, window_grill,
    window_unit, oriented_box, louver_panel, mansard_roof)

STYLES = {
    "euro": dict(
        kind="house_euro", width=6.4, depth=10.0, seed=311,
        ground_h=3.45, floor_h=3.0, floors=3, gable_rise=3.15,
        wall="#c3ad88", upper="#c9b794", base="#938d80", trim="#dad3c1",
        roof="#8f4c36", ridge="#7b4030", frame="#e3ddd0", shutter="#4c6058",
        door="#2f4a43", metal="#34383a", paving="#9b968b", slab="#b3ada0"),
    "us": dict(
        kind="house_us", width=11.2, depth=9.0, seed=322,
        ground_h=3.25, roof_rise=2.55, porch_z=6.65, porch_h=0.42,
        wall="#a9a792", upper="#99977f", base="#989182", trim="#dedbd0",
        roof="#4d5054", ridge="#3c3f42", frame="#dedbd0", door="#7a3e32",
        shutter="#3f4d49", brick="#8a5645", metal="#35393b", paving="#9b978c",
        floor="#8f7f6a", slab="#b3ada0"),
    "in": dict(
        kind="house_in", width=9.0, depth=10.0, seed=333,
        ground_h=3.25, floor_h=3.05, floors=2, parapet=0.85,
        wall="#c8b596", base="#928c80", trim="#ddd5c4", band="#d3c7b1",
        roof="#85827b", slab="#b4aea2", frame="#e4dfd2", door="#5e3b28",
        metal="#34393b", grill="#3b4143", tank="#2e3335", steel="#9ba1a2",
        paving="#9a958b", cloth1="#a5493b", cloth2="#d8d2c2"),
}


def band_all(m, sides, y0, y1, out, colour, kind=STONE, overhang=0.0):
    for side in sides:
        half = side.width / 2.0 + overhang
        bar(m, side, -half, half, y0, y1, 0.0, out, colour, kind)


def dentils(m, side, y, height, out, colour, spacing=0.42, size=0.16, kind=STONE):
    if apt.LITE:
        return
    half = side.width / 2.0 - 0.12
    n = max(1, int((half * 2.0) / spacing))
    start = -half + 0.08
    for i in range(n):
        x = start + i * spacing
        if x + size > half:
            break
        bar(m, side, x, x + size, y, y + height, 0.0, out, colour, kind)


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


def clapboard_face(m, side, x0, x1, y0, y1, openings, base_col, trim_col,
                   course=0.23, thick=0.028):
    """Wood siding: base wall plus overlapping horizontal boards clipped to openings."""
    wall_openings(m, side, x0, x1, y0, y1, openings, base_col, PLASTER)
    if apt.LITE:
        return
    n = max(1, int(round((y1 - y0) / course)))
    for i in range(n):
        ya = y0 + (y1 - y0) * i / n
        yb = y0 + (y1 - y0) * (i + 1) / n
        mid = (ya + yb) / 2.0
        spans = [(x0, x1)]
        for a, b, oy0, oy1 in openings:
            if oy0 - 0.02 <= mid <= oy1 + 0.02:
                cut = []
                for p, q in spans:
                    if b <= p or a >= q:
                        cut.append((p, q))
                    else:
                        if a > p + 0.01:
                            cut.append((p, a))
                        if b < q - 0.01:
                            cut.append((b, q))
                spans = cut
        tone = shade(base_col, 0.985 + 0.03 * ((i * 7) % 3) / 2.0)
        for p, q in spans:
            if q - p < 0.04:
                continue
            bar(m, side, p, q, ya + 0.018, yb - 0.012, 0.0, thick, tone, PLASTER)
            bar(m, side, p, q, yb - 0.035, yb - 0.012, thick, thick + 0.012,
                shade(base_col, 0.78), PLASTER)


# ---------------------------------------------------------------------------
# European townhouse
# ---------------------------------------------------------------------------

def build_house_euro(m, st, rng):
    w, d = st["width"], st["depth"]
    g, fh, floors = st["ground_h"], st["floor_h"], st["floors"]
    top = g + (floors - 1) * fh
    sides = sides_of(w, d)
    front, right, back, left = sides
    wall_col, upper, base, trim = st["wall"], st["upper"], st["base"], st["trim"]
    frame, metal = st["frame"], st["metal"]
    hw = w / 2.0
    hd = d / 2.0
    door_s0, door_s1 = 0.76, 1.96
    door_y0, door_y1 = 0.32, 3.12
    win_s0, win_s1 = -2.38, -1.12
    win_y0, win_y1 = 1.02, 3.02

    # --- front wall ------------------------------------------------------
    wall_openings(m, front, -hw, hw, 0.0, g,
                  [(win_s0, win_s1, win_y0, win_y1),
                   (door_s0, door_s1, door_y0, door_y1)], wall_col, PLASTER)
    # stone plinth, cut around the door
    bar(m, front, -hw - 0.04, hw + 0.04, 0.0, door_y0, 0.0, 0.07, shade(base, 0.94), STONE)
    bar(m, front, -hw - 0.04, door_s0 - 0.02, door_y0, 0.64, 0.0, 0.07,
        shade(base, 0.94), STONE)
    bar(m, front, door_s1 + 0.02, hw + 0.04, door_y0, 0.64, 0.0, 0.07,
        shade(base, 0.94), STONE)
    bar(m, front, -hw - 0.04, hw + 0.04, 0.60, 0.69, 0.0, 0.11, shade(trim, 0.95), STONE)
    # rusticated quoins at both front corners
    if not apt.LITE:
        for sx in (-1, 1):
            for k in range(4):
                yy = 0.78 + k * 0.52
                s0 = -hw if sx < 0 else hw - 0.24
                bar(m, front, s0, s0 + 0.24, yy, yy + 0.38, 0.0, 0.045,
                    shade(trim, 0.93), STONE)
    window_unit(m, front, rng, win_s0, win_s1, win_y0, win_y1, 0.20, frame, trim,
                trim, STONE, leaves=2, transom=True)
    window_grill(m, front, win_s0, win_s1, win_y0 + 0.04, win_y1 - 0.04,
                 shade(st["shutter"], 0.65), out=0.065, step=0.135, horizontals=3)
    # stone lap around the ground window
    if not apt.LITE:
        for a, b in ((win_s0, win_s0 + 0.26), (win_s1 - 0.26, win_s1)):
            bar(m, front, a, b, win_y0 - 0.05, win_y0, 0.0, 0.14, trim, STONE)
    panel_door(m, front, rng, door_s0, door_s1, door_y0, door_y1, 0.26, trim, st["door"],
               trim, STONE, panels=2, transom=True, transom_y=2.62)
    # stone door surround: pilasters, entablature, small cornice
    for s0, s1 in ((door_s0 - 0.24, door_s0 - 0.03), (door_s1 + 0.03, door_s1 + 0.24)):
        bar(m, front, s0, s1, door_y0, 3.18, 0.0, 0.14, trim, STONE)
        if not apt.LITE:
            bar(m, front, s0 - 0.02, s1 + 0.02, 2.52, 2.60, 0.0, 0.17,
                shade(trim, 0.9), STONE)
    bar(m, front, door_s0 - 0.30, door_s1 + 0.30, 3.18, 3.38, 0.0, 0.18, trim, STONE)
    if not apt.LITE:
        bar(m, front, door_s0 - 0.36, door_s1 + 0.36, 3.38, 3.46, 0.0, 0.27,
            shade(trim, 0.92), STONE)
        # keystone above the door
        bar(m, front, (door_s0 + door_s1) / 2.0 - 0.10,
            (door_s0 + door_s1) / 2.0 + 0.10, 3.20, 3.36, 0.18, 0.23, trim, STONE)
    # entrance steps and landing
    landing_w = 1.72
    landing_x = (door_s0 + door_s1) / 2.0
    m.box((landing_x, 0.16, hd + 0.24), (landing_w, 0.32, 0.48), shade(base, 1.03), STONE)
    m.box((landing_x, 0.075, hd + 0.68), (landing_w + 0.22, 0.15, 0.44),
          shade(base, 1.06), STONE)
    # wall lantern to the right of the door
    if not apt.LITE:
        lx = 2.32
        bar(m, front, lx, lx + 0.06, 2.42, 2.48, 0.0, 0.28, metal, TRIM)
        bar(m, front, lx - 0.06, lx + 0.12, 2.08, 2.40, 0.16, 0.30, shade(metal, 1.35), TRIM)
        bar(m, front, lx - 0.035, lx + 0.095, 2.12, 2.36, 0.30, 0.315, rgb("#f0dfae"), GLASS)

    # upper front floors
    for fl in range(1, floors):
        yb = g + (fl - 1) * fh
        yt = yb + fh
        win_w = 1.04
        y0, y1 = yb + 0.88, yb + 2.48
        centres = (-1.68, 1.68)
        openings = [(c - win_w / 2.0, c + win_w / 2.0, y0, y1) for c in centres]
        wall_openings(m, front, -hw, hw, yb, yt, openings, upper, PLASTER)
        for i, (a, b, oy0, oy1) in enumerate(openings):
            window_unit(m, front, rng, a, b, oy0, oy1, 0.19, frame, trim, trim,
                        STONE, leaves=2, transom=True, lintel_h=0.17)
            bar(m, front, a - 0.13, b + 0.13, oy1 + 0.17, oy1 + 0.23, 0.0, 0.14,
                shade(trim, 0.92), STONE)
            if not (fl == floors - 1 and i == 1):
                # open louvered shutters; the top right window instead gets a planter
                bar(m, front, a - 0.50, a - 0.06, oy0 + 0.03, oy1 - 0.03, 0.015, 0.06,
                    shade(st["shutter"], 0.9), TRIM)
                bar(m, front, b + 0.06, b + 0.50, oy0 + 0.03, oy1 - 0.03, 0.015, 0.06,
                    shade(st["shutter"], 0.9), TRIM)
                if not apt.LITE:
                    for k in range(1, 5):
                        yy = oy0 + 0.03 + (oy1 - oy0 - 0.06) * k / 5.0
                        for p0, p1 in ((a - 0.47, a - 0.09), (b + 0.09, b + 0.47)):
                            bar(m, front, p0, p1, yy - 0.02, yy + 0.02, 0.06, 0.076,
                                shade(st["shutter"], 1.25), TRIM)
                else:
                    pass
                if not apt.LITE:
                    for p0, p1 in ((a - 0.50, a - 0.46), (a - 0.10, a - 0.06),
                                   (b + 0.06, b + 0.10), (b + 0.46, b + 0.50)):
                        bar(m, front, p0, p1, oy0 + 0.03, oy1 - 0.03, 0.06, 0.078,
                            shade(st["shutter"], 0.78), TRIM)
            if fl == 1:
                # wrought-iron juliet balconette
                rail_s0, rail_s1 = a - 0.17, b + 0.17
                if apt.LITE:
                    bar(m, front, rail_s0, rail_s1, oy0 + 0.80, oy0 + 0.86, 0.0, 0.10,
                        metal, TRIM)
                else:
                    for yy in (oy0 + 0.06, oy0 + 0.82, oy0 + 1.02):
                        bar(m, front, rail_s0, rail_s1, yy, yy + 0.05, 0.10, 0.145,
                            metal, TRIM)
                    for x in (rail_s0 + 0.02, rail_s1 - 0.06):
                        bar(m, front, x, x + 0.04, oy0 + 0.06, oy0 + 1.02, 0.10, 0.14,
                            metal, TRIM)
                    nb = int((rail_s1 - rail_s0 - 0.12) / 0.125)
                    for k in range(nb):
                        x = rail_s0 + 0.06 + k * 0.125
                        bar(m, front, x, x + 0.022, oy0 + 0.10, oy0 + 1.02, 0.105, 0.13,
                            metal, TRIM)
                    for x in (rail_s0 + 0.02, rail_s1 - 0.06):
                        bar(m, front, x, x + 0.04, oy0 + 0.02, oy0 + 0.06, 0.04, 0.55,
                            metal, TRIM)
            elif fl == floors - 1 and i == 1 and not apt.LITE:
                # window box with flowers
                bar(m, front, a - 0.08, b + 0.08, oy0 - 0.32, oy0 - 0.04, 0.0, 0.32,
                    shade(st["door"], 1.15), TRIM)
                for k in range(5):
                    fx = a + (b - a) * (k + 0.5) / 5.0
                    m.leaves(rng, (fx, oy0 - 0.06, hd + 0.22), (0.18, 0.16, 0.18), 16,
                             rgb(rng.choice(("#55703c", "#4c6536"))), 0.065)
                    if k % 2 == 0:
                        m.leaves(rng, (fx, oy0 + 0.04, hd + 0.25), (0.10, 0.09, 0.10), 5,
                                 rgb(rng.choice(("#b7526a", "#d9c35a", "#c9c3d6"))), 0.055)

    # --- back wall -------------------------------------------------------
    bw = back.width / 2.0
    b_door = (-1.95, -0.92)
    b_win = (1.10, 2.20)
    wall_openings(m, back, -bw, bw, 0.0, g,
                  [(b_door[0], b_door[1], 0.06, 2.32),
                   (b_win[0], b_win[1], 1.05, 2.55)], wall_col, PLASTER)
    bar(m, back, -bw - 0.04, bw + 0.04, 0.0, 0.06, 0.0, 0.07, shade(base, 0.94), STONE)
    bar(m, back, -bw - 0.04, b_door[0] - 0.02, 0.06, 0.64, 0.0, 0.07,
        shade(base, 0.94), STONE)
    bar(m, back, b_door[1] + 0.02, bw + 0.04, 0.06, 0.64, 0.0, 0.07,
        shade(base, 0.94), STONE)
    panel_door(m, back, rng, b_door[0], b_door[1], 0.06, 2.32, 0.18, frame, st["door"],
               trim, STONE, panels=3, transom=False)
    m.box(((b_door[0] + b_door[1]) / 2.0, 0.045, -hd - 0.35),
          (1.35, 0.09, 0.62), shade(base, 1.02), STONE)
    window_unit(m, back, rng, b_win[0], b_win[1], 1.05, 2.55, 0.18, frame, trim, trim,
                STONE, leaves=2, transom=True)
    for fl in range(1, floors):
        yb = g + (fl - 1) * fh
        yt = yb + fh
        openings = [(c - 0.46, c + 0.46, yb + 0.98, yb + 2.38) for c in (-1.55, 1.55)]
        wall_openings(m, back, -bw, bw, yb, yt, openings, upper, PLASTER)
        for a, b, oy0, oy1 in openings:
            window_unit(m, back, rng, a, b, oy0, oy1, 0.18, frame, trim, trim, STONE,
                        leaves=2, transom=True)
    # small tile-hung or plain vent detail near the back door
    if not apt.LITE:
        bar(m, back, 0.2, 0.85, 1.55, 1.95, 0.0, 0.10, shade(metal, 1.25), TRIM)
        bar(m, back, 0.28, 0.77, 1.63, 1.87, 0.10, 0.125, shade(metal, 0.75), TRIM)

    # --- side walls (party walls, finished) ------------------------------
    for side, shut in ((right, True), (left, False)):
        sw = side.width / 2.0
        openings = [(-0.60, 0.32, 1.16, 2.48)]
        wall_openings(m, side, -sw, sw, 0.0, g, openings, wall_col, PLASTER)
        a, b, oy0, oy1 = openings[0]
        window_unit(m, side, rng, a, b, oy0, oy1, 0.17, frame, trim, trim, STONE,
                    leaves=2, transom=True)
        bar(m, side, -sw - 0.04, sw + 0.04, 0.0, 0.64, 0.0, 0.07,
            shade(base, 0.94), STONE)
        bar(m, side, -sw - 0.04, sw + 0.04, 0.60, 0.69, 0.0, 0.11,
            shade(trim, 0.95), STONE)
        for fl in range(1, floors):
            yb = g + (fl - 1) * fh
            yt = yb + fh
            s_centre = 1.65
            openings = [(s_centre - 0.44, s_centre + 0.44, yb + 0.98, yb + 2.42)]
            wall_openings(m, side, -sw, sw, yb, yt, openings, upper, PLASTER)
            a, b, oy0, oy1 = openings[0]
            window_unit(m, side, rng, a, b, oy0, oy1, 0.17, frame, trim, trim, STONE,
                        leaves=2, transom=True)
            if shut and not apt.LITE:
                louver_panel(m, side, a - 0.48, a - 0.07, oy0 + 0.02, oy1 - 0.02,
                             st["shutter"], 0.02, 0.07, slats=4)
                louver_panel(m, side, b + 0.07, b + 0.48, oy0 + 0.02, oy1 - 0.02,
                             st["shutter"], 0.02, 0.07, slats=4)

    # --- bands, cornice and downpipes ------------------------------------
    band_all(m, sides, g - 0.13, g + 0.10, 0.11, shade(trim, 0.96), STONE, 0.02)
    band_all(m, sides, 2.0 * g - 0.10, 2.0 * g + 0.08, 0.075, shade(trim, 0.96), STONE, 0.015)
    # main cornice under the eaves in three stepped courses
    for y0, y1, out in ((top - 0.36, top - 0.24, 0.12), (top - 0.24, top - 0.12, 0.24),
                        (top - 0.12, top - 0.02, 0.38)):
        band_all(m, sides, y0, y1, out, trim, STONE, 0.0)
    for side in (front, back):
        dentils(m, side, top - 0.52, 0.16, 0.14, trim, spacing=0.40)
    # downpipes at diagonally opposite corners
    drainpipe(m, front, -hw + 0.22, 0.70, top - 0.30, shade(metal, 1.55), out=0.11, straps=5)
    drainpipe(m, back, bw - 0.34, 0.70, top - 0.30, shade(metal, 1.55), out=0.11, straps=5)

    # --- roof ------------------------------------------------------------
    rise = st["gable_rise"]
    gable_roof(m, w, d, top, rise, st["roof"], st["ridge"], upper, PLASTER,
               ridge_along="z", overhang_eave=0.30, overhang_end=0.34,
               barge_col=trim, tiles=True)
    # attic windows on the front and back gables (shallow framed lights on the solid gable)
    for side, zsign in ((front, 1), (back, -1)):
        ac = 0.0
        a0, a1 = ac - 0.42, ac + 0.42
        ay0, ay1 = top + 0.55, top + 1.48
        bar(m, side, a0 - 0.14, a1 + 0.14, ay0 - 0.14, ay1 + 0.14, 0.0, 0.10, trim, STONE)
        gseed = 0.4 * (1 if zsign > 0 else 0.5) + 0.2
        m.quad(side.p(a0, ay0, 0.10), side.p(a1, ay0, 0.10), side.p(a1, ay1, 0.10),
               side.p(a0, ay1, 0.10), side.out, rgb("#59636b"), GLASS, seed=gseed)
        if not apt.LITE:
            for a, b, c, e in ((a0, a1, ay0, ay0 + 0.055), (a0, a1, ay1 - 0.055, ay1),
                               (a0, a0 + 0.055, ay0 + 0.055, ay1 - 0.055),
                               (a1 - 0.055, a1, ay0 + 0.055, ay1 - 0.055),
                               (ac - 0.025, ac + 0.025, ay0 + 0.055, ay1 - 0.055),
                               (a0 + 0.055, a1 - 0.055, ay0 + 0.45, ay0 + 0.50)):
                bar(m, side, a, b, c, e, 0.10, 0.16, frame, TRIM)
        bar(m, side, a0 - 0.20, a1 + 0.20, ay0 - 0.20, ay0 - 0.14, 0.0, 0.18, trim, STONE)
    # eaves gutters along both sloping sides
    eave_y = top - 0.30 * rise / hw
    for sx in (-1, 1):
        if apt.LITE:
            m.box((sx * (hw + 0.30), eave_y - 0.04, 0.0), (0.13, 0.11, d + 0.72),
                  shade(metal, 1.45), TRIM)
        else:
            m.box((sx * (hw + 0.30), eave_y - 0.04, 0.0), (0.15, 0.12, d + 0.72),
                  shade(metal, 1.45), TRIM)
            for k in range(5):
                zz = -hd + k * d / 4.0
                m.box((sx * (hw + 0.30), eave_y - 0.11, zz), (0.19, 0.05, 0.07),
                      metal, TRIM)
    # brick chimney with two terracotta pots
    cx, cz = 1.15, -2.15
    m.box((cx, top + 1.75, cz), (0.66, 3.5, 0.66), st["brick"] if "brick" in st else rgb("#8b5846"), BRICK)
    m.box((cx, top + 3.55, cz), (0.82, 0.16, 0.82), trim, STONE)
    if not apt.LITE:
        m.box((cx, top + 3.40, cz), (0.74, 0.12, 0.74), shade(trim, 0.88), STONE)
    for dx in (-0.16, 0.16):
        m.cylinder((cx + dx, top + 3.92, cz), 0.105, 0.44, rgb("#9a5a40"), STONE, sides=8)

    # --- front garden strip ---------------------------------------------
    fz = hd
    pavement_strip(m, w, fz, st, rng, depth=1.9)
    planter_bed(m, rng, -2.25, fz + 0.60, 1.55, 0.78, 0.34, shade(base, 0.95),
                leaf_col="#4c6337", flowers=("#b7526a", "#d9c35a", "#dcd6e2"))
    planter_bed(m, rng, 2.25, fz + 0.60, 1.55, 0.78, 0.34, shade(base, 0.95),
                leaf_col="#4c6337", flowers=("#c96a5a", "#e0d8c8"))
    potted_plant(m, rng, -0.28, fz + 0.38, 0.36, 0.17, "#566f3e", "#9a6e52", count=34)


# ---------------------------------------------------------------------------
# American timber bungalow
# ---------------------------------------------------------------------------

def build_house_us(m, st, rng):
    w, d = st["width"], st["depth"]
    g = st["ground_h"]
    rise = st["roof_rise"]
    sides = sides_of(w, d)
    front, right, back, left = sides
    wall_col, upper, base, trim = st["wall"], st["upper"], st["base"], st["trim"]
    frame, metal, brick = st["frame"], st["metal"], st["brick"]
    hw, hd = w / 2.0, d / 2.0
    porch_z = st["porch_z"]
    porch_h = st["porch_h"]
    porch_d = porch_z - hd
    ridge_y = g + rise

    # --- foundation skirt ------------------------------------------------
    for side in sides:
        bar(m, side, -side.width / 2.0 - 0.03, side.width / 2.0 + 0.03, 0.0, 0.45,
            0.0, 0.06, shade(base, 0.92), STONE)
    # --- front wall behind the porch ------------------------------------
    door_s0, door_s1 = -0.52, 0.52
    door_y0, door_y1 = porch_h + 0.04, 2.60
    left_w = (-3.84, -1.92)      # wide picture window, w = 1.92
    right_w = (1.86, 3.26)       # smaller double-hung, w = 1.40
    win_y0, win_y1 = 1.02, 2.46
    openings = [(left_w[0], left_w[1], win_y0, win_y1),
                (door_s0, door_s1, door_y0, door_y1),
                (right_w[0], right_w[1], win_y0, win_y1)]
    clapboard_face(m, front, -hw, hw, 0.0, g, openings, wall_col, trim)
    for a, b in (left_w, right_w):
        window_unit(m, front, rng, a, b, win_y0, win_y1, 0.18, frame, trim, trim,
                    STONE, leaves=2, transom=True)
        if not apt.LITE:
            bar(m, front, a - 0.12, b + 0.12, win_y0 - 0.11, win_y0, 0.0, 0.18,
                trim, TRIM)
            bar(m, front, a - 0.10, b + 0.10, win_y1, win_y1 + 0.14, 0.0, 0.12,
                trim, TRIM)
    glazed_door(m, front, rng, door_s0, door_s1, door_y0, door_y1, 0.18, trim, trim,
                leaves=1, transom_y=2.20, kick=0.78, plain=True, door_col=st["door"])
    if not apt.LITE:
        for a, b in ((door_s0 - 0.15, door_s0 - 0.01), (door_s1 + 0.01, door_s1 + 0.15)):
            bar(m, front, a, b, door_y0, door_y1 + 0.15, 0.0, 0.10, trim, TRIM)
        bar(m, front, door_s0 - 0.22, door_s1 + 0.22, door_y1 + 0.10, door_y1 + 0.24,
            0.0, 0.22, trim, TRIM)
    m.box((0.0, porch_h + 0.015, hd + 0.16), (1.35, 0.035, 0.32),
          shade(st["floor"], 0.9), STONE)

    # --- porch floor, piers and steps -----------------------------------
    porch_w = w + 0.44
    m.box((0.0, porch_h - 0.07, hd + porch_d / 2.0),
          (porch_w, 0.14, porch_d), st["floor"], STONE)
    # brick piers under the porch edge
    for px in (-hw + 0.25, -1.56, 1.56, hw - 0.25):
        m.box((px, (porch_h - 0.12) / 2.0, porch_z - 0.18),
              (0.42, porch_h - 0.12, 0.36), brick, BRICK)
    # entry steps descending to the garden path
    step_w = 2.0
    for i, (h, z0, z1) in enumerate(((0.32, porch_z, porch_z + 0.30),
                                     (0.21, porch_z + 0.30, porch_z + 0.60),
                                     (0.10, porch_z + 0.60, porch_z + 0.90))):
        m.box((0.0, h / 2.0, (z0 + z1) / 2.0), (step_w + i * 0.12, h, z1 - z0),
              shade(st["slab"], 0.98 - 0.04 * i), STONE)

    # --- porch roof, beam, columns and railings -------------------------
    porch_y_wall, porch_y_edge = 3.16, 2.58
    dz = porch_z + 0.22 - hd
    dy = porch_y_edge - porch_y_wall
    slope = math.atan2(-dy, dz)
    run = math.hypot(dz, dy) + 0.10
    rot = Matrix.Rotation(slope, 3, "X")
    normal = rot @ Vector((0.0, 1.0, 0.0))
    mid = Vector((0.0, (porch_y_wall + porch_y_edge) / 2.0 - 0.06,
                  hd + dz / 2.0)) - normal * 0.07
    oriented_box(m, mid, (porch_w + 0.30, 0.14, run), rot, st["roof"], ROOF)
    m.box((0.0, porch_y_edge - 0.09, porch_z + 0.22), (porch_w + 0.30, 0.12, 0.13),
          shade(metal, 1.35), TRIM)
    beam_y = porch_y_edge - 0.08
    m.box((0.0, beam_y, porch_z - 0.16), (porch_w + 0.10, 0.18, 0.16), trim, TRIM)
    col_x = (-hw + 0.25, -1.56, 1.56, hw - 0.25)
    for px in col_x:
        m.box((px, 0.86, porch_z - 0.16), (0.42, 0.88, 0.42), brick, BRICK)
        m.box((px, 0.86 + 0.03, porch_z - 0.16), (0.47, 0.07, 0.47), shade(st["slab"], 0.92), STONE)
        if apt.LITE:
            m.box((px, 1.74, porch_z - 0.16), (0.17, 1.72, 0.17), trim, TRIM)
        else:
            # tapered craftsman column: square base, sloped shaft, capital
            m.box((px, 0.86 + 0.45, porch_z - 0.16), (0.21, 0.90, 0.21), trim, TRIM)
            lo, hi = 0.105, 0.085
            ya, yb = 0.86 + 0.90, beam_y - 0.08
            corners_lo = [(px - lo, ya, porch_z - 0.16 - lo), (px + lo, ya, porch_z - 0.16 - lo),
                          (px + lo, ya, porch_z - 0.16 + lo), (px - lo, ya, porch_z - 0.16 + lo)]
            corners_hi = [(px - hi, yb, porch_z - 0.16 - hi), (px + hi, yb, porch_z - 0.16 - hi),
                          (px + hi, yb, porch_z - 0.16 + hi), (px - hi, yb, porch_z - 0.16 + hi)]
            for k in range(4):
                j = (k + 1) % 4
                out = Vector((corners_lo[k][0] - px, 0, corners_lo[k][2] - (porch_z - 0.16)))
                m.quad(corners_lo[k], corners_lo[j], corners_hi[j], corners_hi[k], out, trim, TRIM)
            m.quad(*corners_hi, UP, trim, TRIM)
            m.box((px, beam_y - 0.10, porch_z - 0.16), (0.26, 0.08, 0.26), trim, TRIM)
    if not apt.LITE:
        # spandrel brackets at the columns
        for px in col_x:
            for sx in (-1, 1):
                if abs(px + sx * 0.45) > hw + 0.2:
                    continue
                oriented_box(m, (px + sx * 0.22, beam_y - 0.24, porch_z - 0.16),
                             (0.36, 0.07, 0.07), Matrix.Rotation(sx * 0.78, 3, "Z"),
                             trim, TRIM)
    cz = porch_z - 0.16
    # front railing left and right of the entry steps, plus side returns
    rail_spans = [(-hw + 0.45, -1.56 - 0.20), (1.56 + 0.20, hw - 0.45)]
    for a, b in rail_spans:
        if apt.LITE:
            m.box(((a + b) / 2.0, 1.28, cz), (b - a, 0.07, 0.09), trim, TRIM)
        else:
            for yy in (1.22, 0.62):
                m.box(((a + b) / 2.0, yy, cz), (b - a, 0.075, 0.10), trim, TRIM)
            nb = int((b - a) / 0.155)
            for k in range(nb + 1):
                x = a + (b - a) * k / nb
                m.box((x, 0.93, cz), (0.042, 0.62, 0.042), trim, TRIM)
    for sx in (-1, 1):
        x = sx * (hw - 0.25)
        z0, z1 = hd + 0.12, cz
        if apt.LITE:
            m.box((x, 1.28, (z0 + z1) / 2.0), (0.09, 0.07, z1 - z0), trim, TRIM)
        else:
            for yy in (1.22, 0.62):
                m.box((x, yy, (z0 + z1) / 2.0), (0.10, 0.075, z1 - z0), trim, TRIM)
            nb = max(2, int((z1 - z0) / 0.155))
            for k in range(nb + 1):
                z = z0 + (z1 - z0) * k / nb
                m.box((x, 0.93, z), (0.042, 0.62, 0.042), trim, TRIM)

    # --- side and back walls --------------------------------------------
    for side in (right, left):
        sw = side.width / 2.0
        openings = [(-2.25 - 0.55, -2.25 + 0.55, win_y0, win_y1),
                    (2.25 - 0.55, 2.25 + 0.55, win_y0, win_y1)]
        clapboard_face(m, side, -sw, sw, 0.0, g, openings, wall_col, trim)
        for a, b, oy0, oy1 in openings:
            window_unit(m, side, rng, a, b, oy0, oy1, 0.18, frame, trim, trim,
                        STONE, leaves=2, transom=True)
        # side gable louver
        if not apt.LITE:
            bar(m, side, -0.40, 0.40, 3.80, 4.55, 0.0, 0.09, trim, TRIM)
            for k in range(5):
                yy = 3.86 + k * 0.13
                bar(m, side, -0.32, 0.32, yy, yy + 0.06, 0.09, 0.115,
                    shade(st["shutter"], 1.05), TRIM)
    b_door = (1.70, 2.66)
    b_wins = [(-3.75, -2.35), (-1.65, -0.55)]
    b_openings = [(a, b, win_y0, win_y1) for a, b in b_wins]
    b_openings.append((b_door[0], b_door[1], porch_h + 0.04, 2.52))
    bw = back.width / 2.0
    clapboard_face(m, back, -bw, bw, 0.0, g, b_openings, wall_col, trim)
    for a, b in b_wins:
        window_unit(m, back, rng, a, b, win_y0, win_y1, 0.18, frame, trim, trim,
                    STONE, leaves=2, transom=True)
    panel_door(m, back, rng, b_door[0], b_door[1], porch_h + 0.04, 2.52, 0.16, frame,
               st["door"], trim, STONE, panels=3, frame_w=0.075)
    m.box(((b_door[0] + b_door[1]) / 2.0, 0.19, -hd - 0.26),
          (1.30, 0.38, 0.50), shade(st["slab"], 0.96), STONE)
    m.box(((b_door[0] + b_door[1]) / 2.0, 0.095, -hd - 0.72),
          (1.50, 0.19, 0.46), shade(st["slab"], 1.0), STONE)

    # --- main roof, dormer and chimney ----------------------------------
    gable_roof(m, w, d, g, rise, st["roof"], st["ridge"], upper, PLASTER,
               ridge_along="x", overhang_eave=0.38, overhang_end=0.34,
               barge_col=trim, tiles=True)
    # front dormer: a closed box buried in the front roof slope
    dom_w, dom_z = 4.2, 3.95
    dom_eave, dom_rise = 4.72, 1.0
    dhw = dom_w / 2.0
    dom_d0, dom_d1 = 2.25, dom_z
    dom_x0, dom_x1 = -dhw, dhw
    d_open = [(-0.48 - 0.40, -0.48 + 0.40, 3.64, 4.56),
              (0.48 - 0.40, 0.48 + 0.40, 3.64, 4.56)]
    # dormer front face is a front-facing plane at z = dom_z
    dom_front = Side(0, dom_w, 0.0, 0.0, dom_z)
    wall_openings(m, dom_front, dom_x0, dom_x1, 3.38, dom_eave, d_open, wall_col, PLASTER)
    if not apt.LITE:
        # clapboard battens on the dormer face, clipped around its windows
        for i in range(5):
            ya = 3.38 + (dom_eave - 3.38) * i / 5.0
            yb = 3.38 + (dom_eave - 3.38) * (i + 1) / 5.0
            if yb <= 3.64 or ya >= 4.56:
                spans = [(dom_x0, dom_x1)]
            else:
                spans = [(dom_x0, d_open[0][0]), (d_open[0][1], d_open[1][0]),
                         (d_open[1][1], dom_x1)]
            for p, q in spans:
                bar(m, dom_front, p, q, ya + 0.018, yb - 0.012, 0.0, 0.028,
                    shade(wall_col, 0.99), PLASTER)
    # closed dormer side walls facing outwards
    m.quad((dhw, 3.38, dom_d0), (dhw, 3.38, dom_z), (dhw, dom_eave, dom_z),
           (dhw, dom_eave, dom_d0), (1, 0, 0), wall_col, PLASTER)
    m.quad((-dhw, 3.38, dom_d0), (-dhw, 3.38, dom_z), (-dhw, dom_eave, dom_z),
           (-dhw, dom_eave, dom_d0), (-1, 0, 0), wall_col, PLASTER)
    for a, b, oy0, oy1 in d_open:
        window_unit(m, dom_front, rng, a, b, oy0, oy1, 0.16, frame, trim, trim,
                    STONE, leaves=2, transom=True)
    # seal dormer back face inside the roof
    m.quad((-dhw, 3.38, dom_d0), (dhw, 3.38, dom_d0), (dhw, dom_eave, dom_d0),
           (-dhw, dom_eave, dom_d0), (0, 0, -1), wall_col, PLASTER)
    gable_roof(m, dom_w, dom_d1 - dom_d0, dom_eave, dom_rise, st["roof"], st["ridge"],
               wall_col, PLASTER, z=-(dom_d1 - dom_d0) / 2.0 + dom_z,
               ridge_along="z", overhang_eave=0.26, overhang_end=0.24,
               barge_col=trim, tiles=False)
    # chimney through the roof
    ch_x, ch_z = -3.05, -1.05
    m.box((ch_x, 5.55, ch_z), (0.78, 2.7, 0.78), brick, BRICK)
    m.box((ch_x, 6.95, ch_z), (0.92, 0.14, 0.92), shade(st["slab"], 0.95), STONE)
    m.box((ch_x, 7.10, ch_z), (0.72, 0.18, 0.72), shade(brick, 0.88), BRICK)
    m.box((ch_x, 7.24, ch_z), (0.44, 0.12, 0.44), rgb("#3f4142"), TRIM)
    # gutters and downpipes
    eave_y = g - 0.38 * rise / hd
    for zsign in (-1, 1):
        m.box((0.0, eave_y - 0.04, zsign * (hd + 0.38)), (w + 0.78, 0.12, 0.14),
              shade(metal, 1.45), TRIM)
    drainpipe(m, front, hw - 0.30, 0.45, eave_y - 0.05, trim, out=0.11, straps=4)
    drainpipe(m, back, bw - 0.35, 0.40, eave_y - 0.05, trim, out=0.11, straps=4)

    # --- front garden and sidewalk --------------------------------------
    path_y = 0.035
    m.box((0.0, path_y / 2.0, porch_z + 0.90 + 0.68), (2.2, path_y + 0.04, 1.36),
          shade(st["slab"], 1.0), STONE)
    if not apt.LITE:
        for k in range(3):
            z = porch_z + 0.94 + k * 0.42
            m.box((0.0, 0.062, z), (2.12, 0.018, 0.03), shade(st["slab"], 0.76), STONE)
    garden_z = porch_z + 0.90 + 1.36
    for sx in (-1, 1):
        planter_bed(m, rng, sx * 3.55, garden_z - 0.62, 3.55, 1.10, 0.26,
                    shade(base, 0.95), leaf_col="#4b6236", flowers=("#c96a5a", "#d9c35a", "#dcd6e2"))
    pavement_strip(m, w + 0.4, garden_z, st, rng, depth=1.45)
    potted_plant(m, rng, -1.35, porch_z + 0.05, 0.36, 0.17, "#536b3c", "#a4573f", count=30, y0=porch_h - 0.02)


# ---------------------------------------------------------------------------
# Indian flat-roofed house
# ---------------------------------------------------------------------------

def build_house_in(m, st, rng):
    w, d = st["width"], st["depth"]
    g, fh, floors = st["ground_h"], st["floor_h"], st["floors"]
    top = g + (floors - 1) * fh
    sides = sides_of(w, d)
    front, right, back, left = sides
    wall_col, base, trim, band = st["wall"], st["base"], st["trim"], st["band"]
    frame, metal, grill = st["frame"], st["metal"], st["grill"]
    slab = st["slab"]
    hw, hd = w / 2.0, d / 2.0
    plinth = 0.42
    porch_x0, porch_x1 = -hw + 0.05, -0.05
    porch_z0, porch_z1 = hd, hd + 1.70
    porch_cx = (porch_x0 + porch_x1) / 2.0
    porch_w = porch_x1 - porch_x0
    slab_y0, slab_y1 = 3.10, 3.28

    # --- front wall ------------------------------------------------------
    door_s0, door_s1 = -2.78, -1.72
    door_y0, door_y1 = plinth + 0.02, 2.64
    w1 = (1.18, 2.92)
    w2 = (3.22, 4.00)
    w_y0, w_y1 = 1.10, 2.48
    f_open = [(door_s0, door_s1, door_y0, door_y1),
              (w1[0], w1[1], w_y0, w_y1), (w2[0], w2[1], w_y0, w_y1)]
    wall_openings(m, front, -hw, hw, 0.0, g, f_open, wall_col, PLASTER)
    panel_door(m, front, rng, door_s0, door_s1, door_y0, door_y1, 0.24, frame, st["door"],
               trim, STONE, panels=3, transom=True, transom_y=2.22)
    if not apt.LITE:
        for s0, s1 in ((door_s0 - 0.18, door_s0 - 0.02), (door_s1 + 0.02, door_s1 + 0.18)):
            bar(m, front, s0, s1, door_y0, door_y1 + 0.18, 0.0, 0.09, trim, STONE)
        bar(m, front, door_s0 - 0.24, door_s1 + 0.24, door_y1 + 0.14, door_y1 + 0.30,
            0.0, 0.16, trim, STONE)
    for a, b in (w1, w2):
        window_unit(m, front, rng, a, b, w_y0, w_y1, 0.20, frame, trim, trim, STONE,
                    leaves=2, transom=True)
        window_grill(m, front, a, b, w_y0 + 0.02, w_y1 - 0.02, grill, out=0.065,
                     step=0.135, horizontals=2)
        chajja(m, front, a, b, w_y1 + 0.10, slab, extend=0.18, out=0.60)
    # first-floor front
    yb = g
    yt = top
    bd0, bd1 = -2.73, -1.77
    by0, by1 = 3.32, 5.42
    fw1 = (-3.98, -3.20)
    fw2 = (0.68, 2.26)
    fw3 = (2.90, 3.86)
    fw_y0, fw_y1 = 4.16, 5.44
    u_open = [(fw1[0], fw1[1], fw_y0, fw_y1),
              (bd0, bd1, by0, by1),
              (fw2[0], fw2[1], fw_y0, fw_y1), (fw3[0], fw3[1], fw_y0, fw_y1)]
    wall_openings(m, front, -hw, hw, yb, yt, u_open, wall_col, PLASTER)
    glazed_door(m, front, rng, bd0, bd1, by0, by1, 0.22, frame, trim, leaves=1,
                transom_y=4.98, kick=0.48, plain=True, door_col=st["door"])
    for a, b in (fw1, fw2, fw3):
        window_unit(m, front, rng, a, b, fw_y0, fw_y1, 0.20, frame, trim, trim, STONE,
                    leaves=2, transom=True)
        window_grill(m, front, a, b, fw_y0 + 0.02, fw_y1 - 0.02, grill, out=0.065,
                     step=0.135, horizontals=2)
        chajja(m, front, a, b, fw_y1 + 0.09, slab, extend=0.18, out=0.58)
    chajja(m, front, bd0, bd1, by1 + 0.10, slab, extend=0.22, out=0.66)
    # accent band at the first-floor line and under the parapet
    band_all(m, sides, g - 0.10, g + 0.10, 0.055, band, STONE)
    band_all(m, sides, top - 0.13, top + 0.02, 0.07, band, STONE)

    # --- porch, columns, balcony railing --------------------------------
    # porch plinth block and floor
    m.box((porch_cx, plinth / 2.0, (porch_z0 + porch_z1) / 2.0),
          (porch_w, plinth, porch_z1 - porch_z0), shade(base, 1.0), STONE)
    m.box((porch_cx, plinth + 0.015, (porch_z0 + porch_z1) / 2.0),
          (porch_w - 0.06, 0.035, porch_z1 - porch_z0 - 0.06),
          shade(st["paving"], 0.95), STONE)
    # porch slab = first-floor balcony floor
    m.box((porch_cx + 0.05, (slab_y0 + slab_y1) / 2.0, (porch_z0 - 0.04 + porch_z1 + 0.22) / 2.0),
          (porch_w + 0.20, slab_y1 - slab_y0, porch_z1 - porch_z0 + 0.26), slab, STONE)
    if not apt.LITE:
        bar_f = front
        bar(m, bar_f, porch_x0 - 0.12, porch_x1 + 0.16, slab_y0 - 0.04, slab_y0 + 0.02,
            porch_z1 - hd - 0.01, porch_z1 - hd + 0.26, shade(slab, 0.85), STONE)
    # square porch columns
    for px in (porch_x0 + 0.22, porch_x1 - 0.22):
        pz = porch_z1 - 0.20
        m.box((px, plinth + 0.10, pz), (0.42, 0.20, 0.42), shade(trim, 0.93), STONE)
        m.box((px, (plinth + 0.2 + slab_y0) / 2.0, pz), (0.30, slab_y0 - plinth - 0.2, 0.30),
              trim, PLASTER)
        if not apt.LITE:
            m.box((px, slab_y0 - 0.12, pz), (0.40, 0.14, 0.40), shade(trim, 0.93), STONE)
    # porch steps
    for i, (h, z0, z1) in enumerate(((0.28, porch_z1, porch_z1 + 0.30),
                                     (0.14, porch_z1 + 0.30, porch_z1 + 0.62))):
        m.box((porch_cx, h / 2.0, (z0 + z1) / 2.0), (2.25 - i * 0.12, h, z1 - z0),
              shade(base, 1.02 + 0.04 * i), STONE)
    # balcony railing on top of the porch slab
    balcony_y = slab_y1
    rf = front
    # use a shifted front plane at the balcony edge for side railings
    off_z = (porch_z1 + 0.13) - hd
    rail_front = _RailPlane(front, off_z)
    rail_s0, rail_s1 = porch_x0 - 0.03, porch_x1 + 0.09
    railing(m, rail_front, rail_s0, rail_s1, balcony_y, 0.96, metal)
    if not apt.LITE:
        # side returns along both edges of the balcony
        for px in (rail_s0, rail_s1 - 0.055):
            rail_z0, rail_z1 = hd, porch_z1 + 0.10
            for yy in (balcony_y + 0.91, balcony_y + 0.07):
                m.box((px + 0.027, yy + 0.027, (rail_z0 + rail_z1) / 2.0),
                      (0.055, 0.055, rail_z1 - rail_z0), metal, TRIM)
            for k in range(1, 8):
                z = rail_z0 + (rail_z1 - rail_z0) * k / 8.0
                m.box((px + 0.027, balcony_y + 0.49, z), (0.04, 0.80, 0.024), metal, TRIM)
        # things on the balcony: two pots and washing over the rail
        potted_plant(m, rng, porch_x0 + 0.42, porch_z1 - 0.42, 0.34, 0.16, "#53703c",
                     "#9a6448", count=28, y0=balcony_y)
        potted_plant(m, rng, porch_x1 - 0.45, porch_z1 - 0.48, 0.30, 0.15, "#4f6b3a",
                     "#8d5b43", count=24, y0=balcony_y)
        for k, (cxx, col) in enumerate(((-1.15, st["cloth1"]), (-0.55, st["cloth2"]),
                                        (0.25, st["cloth1"]))):
            m.box((cxx, balcony_y + 0.56, porch_z1 + 0.235), (0.46, 0.86, 0.035), col, TRIM)
            m.box((cxx, balcony_y + 1.00, porch_z1 + 0.22), (0.50, 0.045, 0.05),
                  shade(metal, 1.2), TRIM)

    # --- back wall -------------------------------------------------------
    bw = back.width / 2.0
    bd = (0.72, 1.68)
    b_open_g = [(bd[0], bd[1], door_y0, 2.44),
                (-2.60, -1.28, 1.10, 2.44), (-3.65, -3.05, 1.78, 2.50)]
    wall_openings(m, back, -bw, bw, 0.0, g, b_open_g, wall_col, PLASTER)
    panel_door(m, back, rng, bd[0], bd[1], door_y0, 2.44, 0.18, frame, st["door"], trim,
               STONE, panels=3, frame_w=0.075)
    m.box(((bd[0] + bd[1]) / 2.0, 0.20, -hd - 0.24), (1.26, 0.40, 0.46),
          shade(base, 1.03), STONE)
    for a, b, oy0, oy1 in b_open_g[1:]:
        window_unit(m, back, rng, a, b, oy0, oy1, 0.19, frame, trim, trim, STONE,
                    leaves=2, transom=True)
        if b - a > 0.9:
            window_grill(m, back, a, b, oy0 + 0.02, oy1 - 0.02, grill, out=0.06,
                         step=0.14, horizontals=2)
        chajja(m, back, a, b, oy1 + 0.10, slab, extend=0.15, out=0.52)
    # first floor back
    b_open_u = [(-3.30, -2.10, fw_y0, fw_y1), (-0.55, 0.75, fw_y0, fw_y1),
                (2.15, 3.15, fw_y0, fw_y1)]
    wall_openings(m, back, -bw, bw, yb, yt, b_open_u, wall_col, PLASTER)
    for a, b, oy0, oy1 in b_open_u:
        window_unit(m, back, rng, a, b, oy0, oy1, 0.19, frame, trim, trim, STONE,
                    leaves=2, transom=True)
        window_grill(m, back, a, b, oy0 + 0.02, oy1 - 0.02, grill, out=0.06,
                     step=0.14, horizontals=2)
        chajja(m, back, a, b, oy1 + 0.09, slab, extend=0.15, out=0.52)
    # meter box, pipes and drainpipe on the back
    drainpipe(m, back, bw - 0.38, 0.42, top, shade(metal, 1.5), out=0.11, straps=4)
    if not apt.LITE:
        bar(m, back, -0.15, 0.38, 1.45, 1.95, 0.0, 0.09, rgb("#8d9293"), TRIM)
        bar(m, back, -0.08, 0.31, 1.53, 1.87, 0.09, 0.115, rgb("#b9c0be"), TRIM)
        bar(m, back, -2.2, -2.06, 0.42, top, 0.0, 0.09, shade(metal, 1.35), TRIM)

    # --- side walls ------------------------------------------------------
    for side in (right, left):
        sw = side.width / 2.0
        g_open = [(1.35, 2.50, 1.10, 2.44), (-3.20, -2.55, 1.78, 2.50)]
        wall_openings(m, side, -sw, sw, 0.0, g, g_open, wall_col, PLASTER)
        a, b, oy0, oy1 = g_open[0]
        window_unit(m, side, rng, a, b, oy0, oy1, 0.19, frame, trim, trim, STONE,
                    leaves=2, transom=True)
        window_grill(m, side, a, b, oy0 + 0.02, oy1 - 0.02, grill, out=0.06,
                     step=0.14, horizontals=2)
        chajja(m, side, a, b, oy1 + 0.10, slab, extend=0.15, out=0.52)
        a, b, oy0, oy1 = g_open[1]
        glazed(m, side, rng, a, b, oy0, oy1, 0.18, frame, trim, TRIM, leaves=2,
               transom=True)
        chajja(m, side, a, b, oy1 + 0.10, slab, extend=0.15, out=0.45)
        u_open = [(1.85, 3.05, fw_y0, fw_y1), (-0.85, 0.25, fw_y0, fw_y1),
                  (-3.30, -2.60, 4.55, 5.40)]
        wall_openings(m, side, -sw, sw, yb, yt, u_open, wall_col, PLASTER)
        for a, b, oy0, oy1 in u_open[:2]:
            window_unit(m, side, rng, a, b, oy0, oy1, 0.19, frame, trim, trim, STONE,
                        leaves=2, transom=True)
            window_grill(m, side, a, b, oy0 + 0.02, oy1 - 0.02, grill, out=0.06,
                         step=0.14, horizontals=2)
            chajja(m, side, a, b, oy1 + 0.09, slab, extend=0.15, out=0.52)
        a, b, oy0, oy1 = u_open[2]
        glazed(m, side, rng, a, b, oy0, oy1, 0.18, frame, trim, TRIM, leaves=2,
               transom=True)
        chajja(m, side, a, b, oy1 + 0.09, slab, extend=0.15, out=0.45)

    # --- terrace: parapet, stair head, water tanks, pipes ----------------
    roof_slab(m, w, d, top, st["roof"])
    parapet_ring(m, w, d, top, st["parapet"], wall_col, trim, PLASTER, thickness=0.26)
    # stair head (mumty)
    sh_x, sh_z = -2.55, -2.55
    sh_w, sh_d, sh_h = 2.55, 2.35, 2.35
    m.box((sh_x, top + sh_h / 2.0, sh_z), (sh_w, sh_h, sh_d), wall_col, PLASTER)
    m.box((sh_x, top + sh_h + 0.085, sh_z), (sh_w + 0.36, 0.17, sh_d + 0.36),
          shade(slab, 1.02), STONE)
    if not apt.LITE:
        # door and a small ventilator on the stair head, facing the street
        sz = sh_z + sh_d / 2.0
        m.box((sh_x + 0.35, top + 1.02, sz + 0.035), (0.86, 2.02, 0.07),
              st["door"], TRIM)
        m.box((sh_x - 0.52, top + 1.70, sz + 0.035), (0.52, 0.42, 0.06),
              rgb("#4a5255"), TRIM)
        bar(m, back, sh_x - 0.4, sh_x + 0.4, top + 0.03, top + 0.12, 0.40, 0.46,
            shade(slab, 0.9), STONE)
    # black plastic roof tank on legs (Sintex style)
    tx, tz = 2.55, -1.65
    leg_h = 0.60
    tank_r, tank_h = 0.56, 1.38
    for dx in (-0.42, 0.42):
        for dz in (-0.42, 0.42):
            m.box((tx + dx, top + leg_h / 2.0, tz + dz), (0.10, leg_h, 0.10),
                  shade(st["steel"], 0.82), TRIM)
    m.box((tx, top + leg_h + 0.04, tz), (1.12, 0.08, 1.12), shade(st["steel"], 0.9), TRIM)
    m.cylinder((tx, top + leg_h + 0.08 + tank_h / 2.0, tz), tank_r, tank_h,
               st["tank"], ROOF, sides=8 if apt.LITE else 16)
    if not apt.LITE:
        for k in (0.3, 0.7):
            m.cylinder((tx, top + leg_h + 0.08 + tank_h * k, tz), tank_r + 0.025, 0.07,
                       shade(st["tank"], 1.5), ROOF, sides=16)
    m.cylinder((tx, top + leg_h + 0.10 + tank_h, tz), 0.19, 0.10, shade(st["tank"], 1.6),
               ROOF, sides=10)
    # steel tank on a small stand
    sx2, sz2 = 2.85, 1.75
    for dx in (-0.38, 0.38):
        for dz in (-0.34, 0.34):
            m.box((sx2 + dx, top + 0.26, sz2 + dz), (0.09, 0.52, 0.09),
                  shade(st["steel"], 0.78), TRIM)
    m.box((sx2, top + 0.52 + 0.38, sz2), (0.95, 0.76, 0.82), st["steel"], ROOF)
    if not apt.LITE:
        for yy in (0.77, 1.05):
            m.box((sx2, top + yy, sz2), (0.98, 0.05, 0.85), shade(st["steel"], 0.78), TRIM)
    # water pipes across the terrace
    m.box((1.05, top + 0.10, -1.55), (2.1, 0.10, 0.12), shade(st["steel"], 0.86), TRIM)
    m.box((1.05, top + 0.10, 0.85), (0.12, 0.10, 4.7), shade(st["steel"], 0.86), TRIM)
    if not apt.LITE:
        m.box((-0.35, top + 0.52, 2.9), (0.05, 0.95, 0.05), shade(metal, 1.3), TRIM)
        for k in range(4):
            m.box((-0.35, top + 0.40 + k * 0.16, 2.9 + (k % 2) * 0.25 - 0.12), (0.70, 0.025, 0.025),
                  shade(metal, 1.3), TRIM)
    # drainpipe on the front right corner
    drainpipe(m, front, hw - 0.42, 0.50, top, shade(metal, 1.5), out=0.11, straps=4)

    # --- front yard, planters -------------------------------------------
    fz = hd
    pavement_strip(m, w + 0.3, fz, st, rng, depth=2.55)
    planter_bed(m, rng, 2.25, fz + 1.95, 3.55, 0.90, 0.38, shade(base, 1.0),
                leaf_col="#4e6938", flowers=("#c9605a", "#d8c35a", "#e0d8cc"))
    potted_plant(m, rng, 0.95, fz + 2.15, 0.38, 0.20, "#52703b", "#9a6448", count=34)
    potted_plant(m, rng, -4.05, fz + 0.40, 0.36, 0.18, "#52703b", "#8f5a41", count=30, y0=plinth)


class _RailPlane:
    """A wall frame pushed outwards from a base side (for a balcony edge)."""

    def __init__(self, base, offset):
        self.base = base
        self.offset = offset
        self.width = base.width
        self.face = base.face
        self.along, self.out = base.along, base.out
        self.x, self.z = 0.0, 0.0

    def p(self, s, y, d=0.0):
        return self.base.p(s, y, self.offset + d)


BUILDERS = {
    "house_euro": build_house_euro,
    "house_us": build_house_us,
    "house_in": build_house_in,
}


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    out = args[0] if args else "."
    for name, style in STYLES.items():
        export_style("home_house", name, style, BUILDERS[style["kind"]], out)


if __name__ == "__main__":
    main()
