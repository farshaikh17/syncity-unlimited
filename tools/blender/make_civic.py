"""Builds public buildings (clinics) in Blender and saves them as .glb files.

Run:  blender --background --python tools/blender/make_civic.py -- <out folder>
  or  python tools/blender/make_civic.py <out folder>      (needs `pip install bpy`)

Each entry in STYLES is one building, exported as a close mesh and a lighter
`_mid` mesh. Geometry is original (CC0 1.0); the surface maps come from
assets/textures/ and are applied by tools/blender/blender_building.gdshader.

Coordinates are the game's: +Y up, the street side is +Z. The mesh data follows
make_apartment.py: colour rgb = base colour (sRGB), alpha = material kind,
UV = pane coordinates, UV2 = (baked corner shade, random glass seed).

The three styles of a building differ in shape, not only in colour:
  clinic_eu  - pitched gable roof, plaster walls, centred stepped entrance
  clinic_us  - flat roof with a deep entrance canopy, brick base, cross sign
  clinic_in  - flat roof with a central dome/chhatri, columned veranda
"""

import math
import os
import random
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_apartment as apt  # noqa: E402  (shared mesh, wall, glass and AO helpers)
import make_commercial as com  # noqa: E402  (side, wall, glazing, door, roof helpers)

PLASTER, BRICK, STONE, ROOF, GLASS, PLANT, TRIM = (
    apt.PLASTER, apt.BRICK, apt.STONE, apt.ROOF, apt.GLASS, apt.PLANT, apt.TRIM)
rgb, shade = apt.rgb, apt.shade

STYLES = {
    "clinic_eu": dict(
        kind="clinic_eu", width=20.0, depth=14.0, seed=201, floors=1,
        ground_h=4.6, wall="#d8cbb8", base="#a89a86", trim="#e8e2d6",
        frame="#5c4a3a", metal="#34383a", roof="#7a6a54", tile="#5e5448",
        paving="#b8a896", door="#4a3b2e", glass="#4a5761", plant="#5e704a"),
    "clinic_us": dict(
        kind="clinic_us", width=22.0, depth=15.0, seed=202, floors=1,
        ground_h=4.8, wall="#e8dcc8", base="#8f5b46", trim="#d7d0c0",
        frame="#4a4742", metal="#34383a", roof="#444038", cross="#a42424",
        paving="#9c8c7a", door="#3d2e26", glass="#4e5d68", plant="#4f6838"),
    "clinic_in": dict(
        kind="clinic_in", width=20.0, depth=15.0, seed=203, floors=1,
        ground_h=4.4, wall="#e6c98c", base="#9c7a44", trim="#f0e6d2",
        frame="#5c4a3a", metal="#34383a", roof="#6b5c44", dome="#a87a3c",
        paving="#c7ad82", door="#4a3b2e", glass="#5a6a5a", plant="#6b7a44"),
    "city_hall_eu": dict(
        kind="city_hall_eu", width=30.0, depth=22.0, seed=301, floors=3,
        ground_h=5.2, floor_h=4.0, wall="#d8cbb8", base="#a89a86", trim="#e8e2d6",
        frame="#5c4a3a", metal="#34383a", roof="#7a6a54", tower="#8a7a64",
        paving="#b8a896", door="#4a3b2e", glass="#4a5761", plant="#5e704a"),
    "city_hall_us": dict(
        kind="city_hall_us", width=34.0, depth=24.0, seed=302, floors=3,
        ground_h=5.4, floor_h=4.2, wall="#e8dcc8", base="#8f5b46", trim="#d7d0c0",
        frame="#4a4742", metal="#34383a", roof="#444038", tower="#6a6058", cross="#a42424",
        paving="#9c8c7a", door="#3d2e26", glass="#4e5d68", plant="#4f6838"),
    "city_hall_in": dict(
        kind="city_hall_in", width=30.0, depth=22.0, seed=303, floors=3,
        ground_h=5.0, floor_h=4.0, wall="#e6c98c", base="#9c7a44", trim="#f0e6d2",
        frame="#5c4a3a", metal="#34383a", roof="#6b5c44", dome="#a87a3c",
        paving="#c7ad82", door="#4a3b2e", glass="#5a6a5a", plant="#6b7a44"),
    "school_eu": dict(
        kind="school_eu", width=36.0, depth=26.0, seed=401, floors=3,
        ground_h=5.0, floor_h=4.2, wall="#d8cbb8", base="#a89a86", trim="#e8e2d6",
        frame="#5c4a3a", metal="#34383a", roof="#7a6a54", tower="#8a7a64",
        paving="#b8a896", door="#4a3b2e", glass="#4a5761", plant="#5e704a"),
    "school_us": dict(
        kind="school_us", width=40.0, depth=28.0, seed=402, floors=3,
        ground_h=5.4, floor_h=4.4, wall="#e8dcc8", base="#8f5b46", trim="#d7d0c0",
        frame="#4a4742", metal="#34383a", roof="#444038", tower="#6a6058", cross="#a42424",
        paving="#9c8c7a", door="#3d2e26", glass="#4e5d68", plant="#4f6838"),
    "school_in": dict(
        kind="school_in", width=36.0, depth=26.0, seed=403, floors=3,
        ground_h=5.0, floor_h=4.2, wall="#e6c98c", base="#9c7a44", trim="#f0e6d2",
        frame="#5c4a3a", metal="#34383a", roof="#6b5c44", dome="#a87a3c",
        paving="#c7ad82", door="#4a3b2e", glass="#5a6a5a", plant="#6b7a44"),
}


def gable_roof(m, width, depth, top, roof_h, overhang, colour, kind):
    """A closed pitched roof: two sloped planes meeting at a ridge, with gable
    end triangles that sit on the front and back walls. Nothing is left open."""
    w2 = width / 2.0 + overhang
    d2 = depth / 2.0 + overhang
    ridge_y = top + roof_h
    eave_y = top
    # Front sloped plane (looks out +Z).
    m.quad((-w2, ridge_y, 0.0), (w2, ridge_y, 0.0),
           (w2, eave_y, d2), (-w2, eave_y, d2),
           Vector((0.0, -roof_h, d2)).normalized(), colour, kind)
    # Back sloped plane (looks out -Z).
    m.quad((-w2, ridge_y, 0.0), (-w2, eave_y, -d2),
           (w2, eave_y, -d2), (w2, ridge_y, 0.0),
           Vector((0.0, -roof_h, -d2)).normalized(), colour, kind)
    # Gable end triangles closing the roof above the front and back walls.
    m.quad((-w2, eave_y, d2), (w2, eave_y, d2), (0.0, ridge_y, 0.0),
           (0.0, ridge_y, 0.0), Vector((0.0, 0.0, 1.0)), colour, kind)
    m.quad((w2, eave_y, d2), (-w2, eave_y, d2), (0.0, ridge_y, 0.0),
           (0.0, ridge_y, 0.0), Vector((0.0, 0.0, 1.0)), colour, kind)
    m.quad((-w2, eave_y, -d2), (0.0, ridge_y, 0.0), (w2, eave_y, -d2),
           (w2, eave_y, -d2), Vector((0.0, 0.0, -1.0)), colour, kind)
    m.quad((w2, eave_y, -d2), (0.0, ridge_y, 0.0), (-w2, eave_y, -d2),
           (-w2, eave_y, -d2), Vector((0.0, 0.0, -1.0)), colour, kind)
    # Verge trim along the sloped eave edges.
    for sx in (-1.0, 1.0):
        m.quad((sx * w2, ridge_y, 0.0), (sx * w2, eave_y, sx * d2),
               (sx * (w2 - 0.09), eave_y, sx * (d2 - 0.09)),
               (sx * (w2 - 0.09), ridge_y, 0.0),
               Vector((sx, -roof_h * 0.3, 0.0)).normalized(),
               shade(colour, 0.85), kind)


def dome(m, cx, cy, cz, radius, rise, colour, kind):
    """A closed dome: stacked frustum rings from the base to a small top ring,
    closed by a short drum cylinder on top, with a lantern above. No point cap,
    so no degenerate faces."""
    rings = 7
    n = 20
    y0 = cy
    prev_pts = [(cx + math.cos(math.tau * k / n) * radius, y0,
                 cz + math.sin(math.tau * k / n) * radius) for k in range(n + 1)]
    # Frustum rings rising inwards; stop before the radius reaches zero.
    for i in range(1, rings):
        a = math.pi * 0.5 * i / rings
        r = math.cos(a) * radius
        y = y0 + math.sin(a) * radius
        pts = [(cx + math.cos(math.tau * k / n) * r, y,
                cz + math.sin(math.tau * k / n) * r) for k in range(n + 1)]
        for k in range(n):
            m.quad(prev_pts[k], prev_pts[k + 1], pts[k + 1], pts[k],
                   Vector((0.0, 1.0, 0.0)), colour, kind)
        prev_pts = pts
    # Close the top opening with a short drum cylinder (closed top disc).
    top_r = math.cos(math.pi * 0.5 * (rings - 1) / rings) * radius
    top_y = y0 + math.sin(math.pi * 0.5 * (rings - 1) / rings) * radius
    drum_h = max(0.6, rise * 0.18)
    m.cylinder((cx, top_y + drum_h / 2.0, cz), top_r, drum_h, colour, kind, sides=n)
    # Lantern on top of the drum.
    m.cylinder((cx, top_y + drum_h + 0.6, cz), top_r * 0.45, 1.2, shade(colour, 0.85), kind, sides=12)
    m.cylinder((cx, top_y + drum_h + 1.2, cz), top_r * 0.28, 0.5, shade(colour, 0.9), TRIM, sides=10)


def build_clinic_eu(m, st, rng):
    w, d = st["width"], st["depth"]
    g = st["ground_h"]
    sides = com.sides_of(w, d)
    front, back, right, left = sides[0], sides[2], sides[1], sides[3]
    wall_col, base_col, trim = st["wall"], st["base"], st["trim"]
    frame, metal, roof = st["frame"], st["metal"], st["roof"]
    door_col, glass_col = st["door"], st["glass"]

    # Walls on all four sides (no blank wall).
    com.wall(m, front, -w / 2, w / 2, 0.0, g, wall_col, PLASTER)
    com.wall(m, back, -w / 2, w / 2, 0.0, g, wall_col, PLASTER)
    com.wall(m, right, -d / 2, d / 2, 0.0, g, wall_col, PLASTER)
    com.wall(m, left, -d / 2, d / 2, 0.0, g, wall_col, PLASTER)
    com.perimeter_band(m, sides, 0.0, 0.55, 0.0, 0.14, shade(base_col, 0.9), STONE)

    # Front entrance: double doors in the centre, steps, windows either side.
    ent_w = 1.7
    cx = 0.0
    com.grid_floor(m, front, rng, 0.0, g, 5, 0.5, 1.5, 1.0, 0.7, 0.28,
                   wall_col, PLASTER, frame, trim, trim, STONE, leaves=2,
                   skip={2})
    com.glazed_door(m, front, rng, cx - ent_w / 2, cx + ent_w / 2, 0.05, g - 0.05,
                    0.30, frame, door_col, trim, transom_y=2.5, leaves=2,
                    plain=True, kick=0.30, handle_col=rgb("#b79a5e"))
    # Steps up to the entrance.
    for i in range(3):
        m.box((0.0, 0.14 + i * 0.14, d / 2 + 0.25 + i * 0.85),
              (ent_w + 1.0, 0.14, 0.9), shade(base_col, 0.88), STONE)
    m.box((0.0, 0.56, d / 2 + 2.8), (ent_w + 1.2, 0.10, 1.1), trim, STONE)
    # Windows on side and back walls.
    com.grid_floor(m, right, rng, 0.0, g, 3, 1.2, 1.4, 1.0, 0.75, 0.26,
                   wall_col, PLASTER, frame, trim, trim, STONE, leaves=2)
    com.grid_floor(m, left, rng, 0.0, g, 3, 1.2, 1.4, 1.0, 0.75, 0.26,
                   wall_col, PLASTER, frame, trim, trim, STONE, leaves=2)
    com.grid_floor(m, back, rng, 0.0, g, 3, 1.0, 1.3, 1.0, 0.72, 0.26,
                   wall_col, PLASTER, frame, trim, trim, STONE, leaves=2,
                   skip={1})
    com.perimeter_band(m, sides, g - 0.10, g + 0.10, 0.0, 0.12, trim, STONE, 0.03)
    com.parapet(m, w, d, g, 0.55, wall_col, trim, PLASTER)
    # Pitched gable roof, closed at both ends.
    gable_roof(m, w, d, g, 2.6, 0.7, roof, ROOF)
    com.roof_clutter(m, w, d, g + 2.6, st, rng, variant="clinic")
    # Forecourt.
    com.pavement(m, w, d / 2, st, rng, depth=2.8)
    com.planter(m, rng, -w / 2 + 1.2, d / 2 + 0.7, 1.4, 0.75, 0.58,
                shade(base_col, 0.9))
    com.planter(m, rng, w / 2 - 1.2, d / 2 + 0.7, 1.4, 0.75, 0.58,
                shade(base_col, 0.9))
    for x in (-w / 2 + 0.4, w / 2 - 0.4):
        com.bollard(m, x, d / 2 + 2.5)


def build_clinic_us(m, st, rng):
    w, d = st["width"], st["depth"]
    g = st["ground_h"]
    sides = com.sides_of(w, d)
    front, back, right, left = sides[0], sides[2], sides[1], sides[3]
    wall_col, base_col, trim = st["wall"], st["base"], st["trim"]
    frame, metal, roof = st["frame"], st["metal"], st["roof"]
    cross_col, door_col, glass_col = st["cross"], st["door"], st["glass"]

    # Brick base band + plaster walls on all four sides.
    com.wall(m, front, -w / 2, w / 2, 0.0, 0.9, base_col, BRICK)
    com.wall(m, front, -w / 2, w / 2, 0.9, g, wall_col, PLASTER)
    com.wall(m, back, -w / 2, w / 2, 0.0, g, wall_col, PLASTER)
    com.wall(m, right, -d / 2, d / 2, 0.0, g, wall_col, PLASTER)
    com.wall(m, left, -d / 2, d / 2, 0.0, g, wall_col, PLASTER)
    com.perimeter_band(m, sides, 0.0, 0.55, 0.0, 0.14, shade(base_col, 0.9), STONE)

    # Front: large glazed entrance with a deep canopy - the real entrance.
    ent_w = 2.6
    cx = 0.0
    com.grid_floor(m, front, rng, 0.9, g, 4, 0.55, 1.6, 0.9, 0.75, 0.30,
                   wall_col, PLASTER, frame, trim, trim, STONE, leaves=2,
                   skip={1, 2})
    com.glazed_door(m, front, rng, cx - ent_w / 2, cx + ent_w / 2, 0.05, g - 0.05,
                    0.42, frame, door_col, trim, transom_y=2.7, leaves=2,
                    plain=True, kick=0.34, handle_col=rgb("#c8b071"))
    # Entrance canopy projecting over the doors.
    m.box((0.0, g + 0.25, d / 2 + 0.95), (ent_w + 2.2, 0.16, 2.4), metal, TRIM)
    m.box((0.0, g + 0.44, d / 2 + 2.10), (ent_w + 2.4, 0.10, 0.16), trim, STONE)
    # Red cross sign above the entrance.
    s = 1.1
    th = 0.14
    com.sign_stroke(m, front, cx - s / 2, g + 2.4, cx + s / 2, g + 2.4, th, 0.15, 0.18, cross_col)
    com.sign_stroke(m, front, cx, g + 2.4 - s / 2, cx, g + 2.4 + s / 2, th, 0.15, 0.18, cross_col)
    com.sign_board(m, front, cx - 2.6, cx + 2.6, metal, trim, "HEALTH", y0=g + 3.4, y1=g + 4.1)
    # Windows on side and back walls (no blank wall).
    com.grid_floor(m, right, rng, 0.9, g, 3, 1.4, 1.5, 1.0, 0.8, 0.28,
                   wall_col, PLASTER, frame, trim, trim, STONE, leaves=2)
    com.grid_floor(m, left, rng, 0.9, g, 3, 1.4, 1.5, 1.0, 0.8, 0.28,
                   wall_col, PLASTER, frame, trim, trim, STONE, leaves=2)
    com.grid_floor(m, back, rng, 0.9, g, 3, 1.2, 1.4, 1.0, 0.75, 0.28,
                   wall_col, PLASTER, frame, trim, trim, STONE, leaves=2,
                   skip={1})
    com.perimeter_band(m, sides, g - 0.10, g + 0.10, 0.0, 0.12, trim, STONE, 0.03)
    com.parapet(m, w, d, g, 0.62, wall_col, trim, PLASTER)
    # Flat closed roof slab with a slight overhang.
    com.roof_slab(m, w, d, g, roof, ROOF, cut=0.0)
    # Roof plant: AC boxes and vents.
    for ux, uz in ((-5.5, 3.2), (5.5, -3.0)):
        m.box((ux, g + 0.95, uz), (1.9, 1.2, 1.6), rgb("#a9aca8"), STONE)
        m.cylinder((ux, g + 1.58, uz), 0.34, 0.09, rgb("#54585a"), TRIM, sides=12)
    com.roof_clutter(m, w, d, g, st, rng, variant="clinic")
    # Forecourt and drop-off.
    com.pavement(m, w, d / 2, st, rng, depth=3.0)
    com.planter(m, rng, -w / 2 + 1.4, d / 2 + 0.75, 1.5, 0.8, 0.6,
                shade(base_col, 0.9))
    com.planter(m, rng, w / 2 - 1.4, d / 2 + 0.75, 1.5, 0.8, 0.6,
                shade(base_col, 0.9))
    for x in (-w / 2 + 0.45, w / 2 - 0.45):
        com.bollard(m, x, d / 2 + 2.75)


def build_clinic_in(m, st, rng):
    w, d = st["width"], st["depth"]
    g = st["ground_h"]
    sides = com.sides_of(w, d)
    front, back, right, left = sides[0], sides[2], sides[1], sides[3]
    wall_col, base_col, trim = st["wall"], st["base"], st["trim"]
    frame, metal, roof = st["frame"], st["metal"], st["roof"]
    dome_col, door_col, glass_col = st["dome"], st["door"], st["glass"]

    # Plaster walls on all four sides with a stone base band.
    com.wall(m, front, -w / 2, w / 2, 0.0, g, wall_col, PLASTER)
    com.wall(m, back, -w / 2, w / 2, 0.0, g, wall_col, PLASTER)
    com.wall(m, right, -d / 2, d / 2, 0.0, g, wall_col, PLASTER)
    com.wall(m, left, -d / 2, d / 2, 0.0, g, wall_col, PLASTER)
    com.perimeter_band(m, sides, 0.0, 0.55, 0.0, 0.14, shade(base_col, 0.9), STONE)

    # Front: columned veranda across the centre with a real glazed door.
    ent_w = 1.9
    cx = 0.0
    # Veranda columns on either side of the door.
    for sx in (-1.0, 1.0):
        x = cx + sx * 2.9
        m.box((x, 1.6, d / 2 - 0.18), (0.62, 3.3, 0.62), shade(base_col, 0.88), STONE)
        m.box((x, 0.2, d / 2 - 0.18), (0.84, 0.42, 0.84), shade(base_col, 0.78), STONE)
        m.box((x, 3.55, d / 2 - 0.18), (0.86, 0.28, 0.86), trim, STONE)
    com.grid_floor(m, front, rng, 0.0, g, 4, 0.6, 1.5, 1.0, 0.75, 0.26,
                   wall_col, PLASTER, frame, trim, trim, STONE, leaves=2,
                   skip={1, 2})
    com.glazed_door(m, front, rng, cx - ent_w / 2, cx + ent_w / 2, 0.05, g - 0.05,
                    0.30, frame, door_col, trim, transom_y=2.5, leaves=1,
                    plain=True, kick=0.30, handle_col=rgb("#b79a5e"))
    # Jali-style lattice panels flanking the door (screen, not blank wall).
    for sx in (-1.0, 1.0):
        x = cx + sx * 1.15
        for yy in (1.0, 2.0):
            m.box((x, yy, d / 2 - 0.10), (0.10, 0.9, 0.09), trim, TRIM)
    com.sign_board(m, front, cx - 2.2, cx + 2.2, metal, trim, "CARE", y0=g + 2.9, y1=g + 3.55)
    # Windows on side and back walls (no blank wall).
    com.grid_floor(m, right, rng, 0.0, g, 3, 1.3, 1.4, 1.0, 0.78, 0.26,
                   wall_col, PLASTER, frame, trim, trim, STONE, leaves=2)
    com.grid_floor(m, left, rng, 0.0, g, 3, 1.3, 1.4, 1.0, 0.78, 0.26,
                   wall_col, PLASTER, frame, trim, trim, STONE, leaves=2)
    com.grid_floor(m, back, rng, 0.0, g, 3, 1.1, 1.35, 1.0, 0.72, 0.26,
                   wall_col, PLASTER, frame, trim, trim, STONE, leaves=2,
                   skip={1})
    com.perimeter_band(m, sides, g - 0.10, g + 0.10, 0.0, 0.12, trim, STONE, 0.03)
    com.parapet(m, w, d, g, 0.58, wall_col, trim, PLASTER)
    # Flat closed roof slab.
    com.roof_slab(m, w, d, g, roof, ROOF, cut=0.0)
    # Central dome/chhatri above the entrance - the distinctive Indian shape.
    dome(m, cx, g + 0.35, 0.0, 1.9, 2.2, dome_col, ROOF)
    com.roof_clutter(m, w, d, g, st, rng, variant="clinic")
    # Forecourt.
    com.pavement(m, w, d / 2, st, rng, depth=2.7)
    com.planter(m, rng, -w / 2 + 1.2, d / 2 + 0.7, 1.4, 0.75, 0.58,
                shade(base_col, 0.9))
    com.planter(m, rng, w / 2 - 1.2, d / 2 + 0.7, 1.4, 0.75, 0.58,
                shade(base_col, 0.9))
    for x in (-w / 2 + 0.4, w / 2 - 0.4):
        com.bollard(m, x, d / 2 + 2.4)


def build_city_hall_eu(m, st, rng):
    """European HALL: classical block with a central clock tower and cupola."""
    w, d = st["width"], st["depth"]
    g = st["ground_h"]; fh = st["floor_h"]; floors = st["floors"]
    top = g + (floors - 1) * fh
    sides = com.sides_of(w, d)
    front, back, right, left = sides[0], sides[2], sides[1], sides[3]
    wall_col, base_col, trim = st["wall"], st["base"], st["trim"]
    frame, metal, roof = st["frame"], st["metal"], st["roof"]
    tower_col, door_col = st["tower"], st["door"]

    for side in sides:
        com.wall(m, side, -side.width / 2, side.width / 2, 0.0, g, wall_col, PLASTER)
    com.perimeter_band(m, sides, 0.0, 0.55, 0.0, 0.14, shade(base_col, 0.9), STONE)

    for fl in range(1, floors):
        y0 = g + (fl - 1) * fh
        y1 = y0 + fh
        com.grid_floor(m, front, rng, y0, y1, 5, 0.5, 1.5, 1.0, 0.75, 0.26,
                       wall_col, PLASTER, frame, trim, trim, STONE, leaves=2)
        com.grid_floor(m, back, rng, y0, y1, 4, 0.6, 1.4, 1.0, 0.72, 0.26,
                       wall_col, PLASTER, frame, trim, trim, STONE, leaves=2)
        com.grid_floor(m, right, rng, y0, y1, 3, 1.0, 1.3, 1.0, 0.72, 0.26,
                       wall_col, PLASTER, frame, trim, trim, STONE, leaves=2)
        com.grid_floor(m, left, rng, y0, y1, 3, 1.0, 1.3, 1.0, 0.72, 0.26,
                       wall_col, PLASTER, frame, trim, trim, STONE, leaves=2)

    ent_w = 2.4; cx = 0.0
    com.grid_floor(m, front, rng, 0.0, g, 3, 0.5, 1.6, 1.0, 0.75, 0.26,
                   wall_col, PLASTER, frame, trim, trim, STONE, leaves=2,
                   skip={1})
    com.glazed_door(m, front, rng, cx - ent_w / 2, cx + ent_w / 2, 0.05, g - 0.05,
                    0.34, frame, door_col, trim, transom_y=2.7, leaves=2,
                    plain=True, kick=0.34, handle_col=rgb("#b79a5e"))
    for i in range(4):
        m.box((0.0, 0.14 + i * 0.15, d / 2 + 0.25 + i * 0.95),
              (ent_w + 1.2, 0.15, 1.0), shade(base_col, 0.88), STONE)
    m.box((0.0, 0.74, d / 2 + 4.1), (ent_w + 1.4, 0.10, 1.2), trim, STONE)
    com.sign_board(m, front, cx - 3.0, cx + 3.0, metal, trim, "HALL", y0=g + 3.6, y1=g + 4.3)

    com.roof_slab(m, w, d, top, roof, ROOF, cut=0.0)
    com.parapet(m, w, d, top, 0.8, wall_col, trim, PLASTER)

    tw = 5.6; th = 10.0; tz = d / 2 - tw / 2 - 0.55
    m.box((0.0, top + th / 2.0, tz), (tw, th, tw), tower_col, STONE)
    for yy in (top + th * 0.5, top + th * 0.8):
        m.box((0.0, yy, tz + tw / 2 - 0.06), (tw - 0.2, 0.9, 0.12), st["glass"], GLASS)
        m.box((0.0, yy, tz - tw / 2 + 0.06), (tw - 0.2, 0.9, 0.12), st["glass"], GLASS)
        m.box((tw / 2 - 0.06, yy, tz), (0.12, 0.9, tw - 0.2), st["glass"], GLASS)
        m.box((-tw / 2 + 0.06, yy, tz), (0.12, 0.9, tw - 0.2), st["glass"], GLASS)
    dome(m, 0.0, top + th + 0.55, tz, 1.7, 1.6, tower_col, ROOF)

    com.roof_clutter(m, w, d, top, st, rng, variant="clinic")
    com.pavement(m, w, d / 2, st, rng, depth=3.4)
    com.planter(m, rng, -w / 2 + 1.6, d / 2 + 0.8, 1.6, 0.82, 0.64,
                shade(base_col, 0.9))
    com.planter(m, rng, w / 2 - 1.6, d / 2 + 0.8, 1.6, 0.82, 0.64,
                shade(base_col, 0.9))
    for x in (-w / 2 + 0.5, w / 2 - 0.5):
        com.bollard(m, x, d / 2 + 3.1)


def build_city_hall_us(m, st, rng):
    """American HALL: symmetrical flat-roof block, deep entrance canopy,
    strong cornice and a flagpole."""
    w, d = st["width"], st["depth"]
    g = st["ground_h"]; fh = st["floor_h"]; floors = st["floors"]
    top = g + (floors - 1) * fh
    sides = com.sides_of(w, d)
    front, back, right, left = sides[0], sides[2], sides[1], sides[3]
    wall_col, base_col, trim = st["wall"], st["base"], st["trim"]
    frame, metal, roof = st["frame"], st["metal"], st["roof"]
    tower_col, door_col, cross_col = st["tower"], st["door"], st["cross"]

    com.wall(m, front, -w / 2, w / 2, 0.0, 0.9, base_col, BRICK)
    com.wall(m, front, -w / 2, w / 2, 0.9, g, wall_col, PLASTER)
    com.wall(m, back, -w / 2, w / 2, 0.0, g, wall_col, PLASTER)
    com.wall(m, right, -d / 2, d / 2, 0.0, g, wall_col, PLASTER)
    com.wall(m, left, -d / 2, d / 2, 0.0, g, wall_col, PLASTER)
    com.perimeter_band(m, sides, 0.0, 0.55, 0.0, 0.14, shade(base_col, 0.9), STONE)

    for fl in range(1, floors):
        y0 = g + (fl - 1) * fh
        y1 = y0 + fh
        com.grid_floor(m, front, rng, y0, y1, 5, 0.5, 1.6, 1.0, 0.75, 0.28,
                       wall_col, PLASTER, frame, trim, trim, STONE, leaves=2)
        com.grid_floor(m, back, rng, y0, y1, 4, 0.6, 1.5, 1.0, 0.72, 0.28,
                       wall_col, PLASTER, frame, trim, trim, STONE, leaves=2)
        com.grid_floor(m, right, rng, y0, y1, 3, 1.0, 1.4, 1.0, 0.74, 0.28,
                       wall_col, PLASTER, frame, trim, trim, STONE, leaves=2)
        com.grid_floor(m, left, rng, y0, y1, 3, 1.0, 1.4, 1.0, 0.74, 0.28,
                       wall_col, PLASTER, frame, trim, trim, STONE, leaves=2)

    ent_w = 2.6; cx = 0.0
    com.grid_floor(m, front, rng, 0.9, g, 3, 0.55, 1.7, 1.0, 0.78, 0.30,
                   wall_col, PLASTER, frame, trim, trim, STONE, leaves=2,
                   skip={1})
    com.glazed_door(m, front, rng, cx - ent_w / 2, cx + ent_w / 2, 0.05, g - 0.05,
                    0.42, frame, door_col, trim, transom_y=2.8, leaves=2,
                    plain=True, kick=0.36, handle_col=rgb("#c8b071"))
    m.box((0.0, g + 0.25, d / 2 + 0.95), (ent_w + 2.4, 0.16, 2.6), metal, TRIM)
    m.box((0.0, g + 0.44, d / 2 + 2.10), (ent_w + 2.6, 0.10, 0.16), trim, STONE)
    s = 1.2; thk = 0.14
    com.sign_stroke(m, front, cx - s / 2, g + 2.6, cx + s / 2, g + 2.6, thk, 0.15, 0.18, cross_col)
    com.sign_stroke(m, front, cx, g + 2.6 - s / 2, cx, g + 2.6 + s / 2, thk, 0.15, 0.18, cross_col)
    com.sign_board(m, front, cx - 3.2, cx + 3.2, metal, trim, "HALL", y0=g + 3.8, y1=g + 4.5)

    com.roof_slab(m, w, d, top, roof, ROOF, cut=0.0)
    com.parapet(m, w, d, top, 0.9, wall_col, trim, PLASTER)
    # Flagpole at the front centre of the roof.
    m.cylinder((0.0, top + 0.9 + 9.0 / 2.0, d / 2 - 1.4), 0.10, 9.0, tower_col, TRIM, sides=10)
    m.box((0.0, top + 0.9 + 9.0 + 0.1, d / 2 - 1.4), (0.22, 0.22, 0.22), cross_col, TRIM)

    com.roof_clutter(m, w, d, top, st, rng, variant="clinic")
    com.pavement(m, w, d / 2, st, rng, depth=3.6)
    com.planter(m, rng, -w / 2 + 1.8, d / 2 + 0.8, 1.7, 0.84, 0.66,
                shade(base_col, 0.9))
    com.planter(m, rng, w / 2 - 1.8, d / 2 + 0.8, 1.7, 0.84, 0.66,
                shade(base_col, 0.9))
    for x in (-w / 2 + 0.5, w / 2 - 0.5):
        com.bollard(m, x, d / 2 + 3.3)


def build_city_hall_in(m, st, rng):
    """Indian HALL: flat-roof block with a central dome, corner chhatris
    and an arcaded veranda on the front."""
    w, d = st["width"], st["depth"]
    g = st["ground_h"]; fh = st["floor_h"]; floors = st["floors"]
    top = g + (floors - 1) * fh
    sides = com.sides_of(w, d)
    front, back, right, left = sides[0], sides[2], sides[1], sides[3]
    wall_col, base_col, trim = st["wall"], st["base"], st["trim"]
    frame, metal, roof = st["frame"], st["metal"], st["roof"]
    dome_col, door_col = st["dome"], st["door"]

    for side in sides:
        com.wall(m, side, -side.width / 2, side.width / 2, 0.0, g, wall_col, PLASTER)
    com.perimeter_band(m, sides, 0.0, 0.55, 0.0, 0.14, shade(base_col, 0.9), STONE)

    for fl in range(1, floors):
        y0 = g + (fl - 1) * fh
        y1 = y0 + fh
        com.grid_floor(m, front, rng, y0, y1, 4, 0.6, 1.5, 1.0, 0.78, 0.26,
                       wall_col, PLASTER, frame, trim, trim, STONE, leaves=2)
        com.grid_floor(m, back, rng, y0, y1, 4, 0.6, 1.4, 1.0, 0.72, 0.26,
                       wall_col, PLASTER, frame, trim, trim, STONE, leaves=2)
        com.grid_floor(m, right, rng, y0, y1, 3, 1.0, 1.3, 1.0, 0.72, 0.26,
                       wall_col, PLASTER, frame, trim, trim, STONE, leaves=2)
        com.grid_floor(m, left, rng, y0, y1, 3, 1.0, 1.3, 1.0, 0.72, 0.26,
                       wall_col, PLASTER, frame, trim, trim, STONE, leaves=2)

    ent_w = 2.0; cx = 0.0
    # Arcaded veranda columns across the front.
    for sx in (-1.0, 1.0):
        x = cx + sx * 3.4
        m.box((x, 1.7, d / 2 - 0.20), (0.66, 3.6, 0.66), shade(base_col, 0.88), STONE)
        m.box((x, 0.2, d / 2 - 0.20), (0.88, 0.44, 0.88), shade(base_col, 0.78), STONE)
        m.box((x, 3.85, d / 2 - 0.20), (0.90, 0.30, 0.90), trim, STONE)
    com.grid_floor(m, front, rng, 0.0, g, 4, 0.6, 1.6, 1.0, 0.78, 0.26,
                   wall_col, PLASTER, frame, trim, trim, STONE, leaves=2,
                   skip={1, 2})
    com.glazed_door(m, front, rng, cx - ent_w / 2, cx + ent_w / 2, 0.05, g - 0.05,
                    0.30, frame, door_col, trim, transom_y=2.5, leaves=1,
                    plain=True, kick=0.30, handle_col=rgb("#b79a5e"))
    for sx in (-1.0, 1.0):
        x = cx + sx * 1.3
        for yy in (1.1, 2.1):
            m.box((x, yy, d / 2 - 0.10), (0.10, 0.95, 0.09), trim, TRIM)
    com.sign_board(m, front, cx - 2.6, cx + 2.6, metal, trim, "HALL", y0=g + 3.1, y1=g + 3.75)

    com.roof_slab(m, w, d, top, roof, ROOF, cut=0.0)
    com.parapet(m, w, d, top, 0.7, wall_col, trim, PLASTER)
    # Central dome above the entrance, with four small corner chhatris.
    dome(m, cx, top + 0.4, 0.0, 2.2, 2.4, dome_col, ROOF)
    ch = 1.1; cr = 0.9
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            mx = sx * (w / 2 - 1.6); mz = sz * (d / 2 - 1.6) - 0.6
            dome(m, mx, top + 0.3, mz, cr, ch, dome_col, ROOF)

    com.roof_clutter(m, w, d, top, st, rng, variant="clinic")
    com.pavement(m, w, d / 2, st, rng, depth=3.2)
    com.planter(m, rng, -w / 2 + 1.5, d / 2 + 0.75, 1.5, 0.8, 0.62,
                shade(base_col, 0.9))
    com.planter(m, rng, w / 2 - 1.5, d / 2 + 0.75, 1.5, 0.8, 0.62,
                shade(base_col, 0.9))
    for x in (-w / 2 + 0.5, w / 2 - 0.5):
        com.bollard(m, x, d / 2 + 2.9)


def build_school_eu(m, st, rng):
    """European school: pitched gable roof over the block with a bell tower
    and cupola, large window grids on all four sides."""
    w, d = st["width"], st["depth"]
    g = st["ground_h"]; fh = st["floor_h"]; floors = st["floors"]
    top = g + (floors - 1) * fh
    sides = com.sides_of(w, d)
    front, back, right, left = sides[0], sides[2], sides[1], sides[3]
    wall_col, base_col, trim = st["wall"], st["base"], st["trim"]
    frame, metal, roof = st["frame"], st["metal"], st["roof"]
    tower_col, door_col, glass_col = st["tower"], st["door"], st["glass"]

    for side in sides:
        com.wall(m, side, -side.width / 2, side.width / 2, 0.0, g, wall_col, PLASTER)
    com.perimeter_band(m, sides, 0.0, 0.55, 0.0, 0.14, shade(base_col, 0.9), STONE)

    for fl in range(1, floors):
        y0 = g + (fl - 1) * fh
        y1 = y0 + fh
        com.grid_floor(m, front, rng, y0, y1, 6, 0.5, 1.5, 1.0, 0.75, 0.26,
                       wall_col, PLASTER, frame, trim, trim, STONE, leaves=2)
        com.grid_floor(m, back, rng, y0, y1, 5, 0.6, 1.4, 1.0, 0.72, 0.26,
                       wall_col, PLASTER, frame, trim, trim, STONE, leaves=2)
        com.grid_floor(m, right, rng, y0, y1, 4, 1.0, 1.3, 1.0, 0.72, 0.26,
                       wall_col, PLASTER, frame, trim, trim, STONE, leaves=2)
        com.grid_floor(m, left, rng, y0, y1, 4, 1.0, 1.3, 1.0, 0.72, 0.26,
                       wall_col, PLASTER, frame, trim, trim, STONE, leaves=2)

    ent_w = 2.6; cx = 0.0
    com.grid_floor(m, front, rng, 0.0, g, 4, 0.5, 1.7, 1.0, 0.78, 0.28,
                   wall_col, PLASTER, frame, trim, trim, STONE, leaves=2,
                   skip={1, 2})
    com.glazed_door(m, front, rng, cx - ent_w / 2, cx + ent_w / 2, 0.05, g - 0.05,
                    0.34, frame, door_col, trim, transom_y=2.7, leaves=2,
                    plain=True, kick=0.34, handle_col=rgb("#b79a5e"))
    for i in range(4):
        m.box((0.0, 0.14 + i * 0.15, d / 2 + 0.25 + i * 0.95),
              (ent_w + 1.4, 0.15, 1.0), shade(base_col, 0.88), STONE)
    m.box((0.0, 0.74, d / 2 + 4.1), (ent_w + 1.6, 0.10, 1.2), trim, STONE)
    com.sign_board(m, front, cx - 3.4, cx + 3.4, metal, trim, "SCHOOL", y0=g + 3.6, y1=g + 4.3)

    # Pitched gable roof, closed at both ends (the distinctive European shape).
    gable_roof(m, w, d, top, 3.4, 0.9, roof, ROOF)

    # Bell tower with cupola rising from the front of the roof.
    tw = 6.0; th = 11.0; tz = d / 2 - tw / 2 - 0.65
    m.box((0.0, top + th / 2.0, tz), (tw, th, tw), tower_col, STONE)
    for yy in (top + th * 0.5, top + th * 0.8):
        m.box((0.0, yy, tz + tw / 2 - 0.06), (tw - 0.2, 0.9, 0.12), glass_col, GLASS)
        m.box((0.0, yy, tz - tw / 2 + 0.06), (tw - 0.2, 0.9, 0.12), glass_col, GLASS)
        m.box((tw / 2 - 0.06, yy, tz), (0.12, 0.9, tw - 0.2), glass_col, GLASS)
        m.box((-tw / 2 + 0.06, yy, tz), (0.12, 0.9, tw - 0.2), glass_col, GLASS)
    dome(m, 0.0, top + th + 0.6, tz, 1.9, 1.8, tower_col, ROOF)

    com.pavement(m, w, d / 2, st, rng, depth=3.6)
    com.planter(m, rng, -w / 2 + 1.8, d / 2 + 0.8, 1.7, 0.84, 0.66,
                shade(base_col, 0.9))
    com.planter(m, rng, w / 2 - 1.8, d / 2 + 0.8, 1.7, 0.84, 0.66,
                shade(base_col, 0.9))
    for x in (-w / 2 + 0.5, w / 2 - 0.5):
        com.bollard(m, x, d / 2 + 3.3)


def build_school_us(m, st, rng):
    """American school: long symmetrical flat-roof block, deep entrance
    canopy, strong cornice and a flagpole."""
    w, d = st["width"], st["depth"]
    g = st["ground_h"]; fh = st["floor_h"]; floors = st["floors"]
    top = g + (floors - 1) * fh
    sides = com.sides_of(w, d)
    front, back, right, left = sides[0], sides[2], sides[1], sides[3]
    wall_col, base_col, trim = st["wall"], st["base"], st["trim"]
    frame, metal, roof = st["frame"], st["metal"], st["roof"]
    tower_col, door_col, cross_col = st["tower"], st["door"], st["cross"]

    com.wall(m, front, -w / 2, w / 2, 0.0, 0.9, base_col, BRICK)
    com.wall(m, front, -w / 2, w / 2, 0.9, g, wall_col, PLASTER)
    com.wall(m, back, -w / 2, w / 2, 0.0, g, wall_col, PLASTER)
    com.wall(m, right, -d / 2, d / 2, 0.0, g, wall_col, PLASTER)
    com.wall(m, left, -d / 2, d / 2, 0.0, g, wall_col, PLASTER)
    com.perimeter_band(m, sides, 0.0, 0.55, 0.0, 0.14, shade(base_col, 0.9), STONE)

    for fl in range(1, floors):
        y0 = g + (fl - 1) * fh
        y1 = y0 + fh
        com.grid_floor(m, front, rng, y0, y1, 6, 0.5, 1.7, 1.0, 0.78, 0.30,
                       wall_col, PLASTER, frame, trim, trim, STONE, leaves=2)
        com.grid_floor(m, back, rng, y0, y1, 5, 0.6, 1.6, 1.0, 0.74, 0.28,
                       wall_col, PLASTER, frame, trim, trim, STONE, leaves=2)
        com.grid_floor(m, right, rng, y0, y1, 4, 1.0, 1.5, 1.0, 0.76, 0.28,
                       wall_col, PLASTER, frame, trim, trim, STONE, leaves=2)
        com.grid_floor(m, left, rng, y0, y1, 4, 1.0, 1.5, 1.0, 0.76, 0.28,
                       wall_col, PLASTER, frame, trim, trim, STONE, leaves=2)

    ent_w = 2.8; cx = 0.0
    com.grid_floor(m, front, rng, 0.9, g, 4, 0.55, 1.8, 1.0, 0.8, 0.30,
                   wall_col, PLASTER, frame, trim, trim, STONE, leaves=2,
                   skip={1, 2})
    com.glazed_door(m, front, rng, cx - ent_w / 2, cx + ent_w / 2, 0.05, g - 0.05,
                    0.42, frame, door_col, trim, transom_y=2.8, leaves=2,
                    plain=True, kick=0.36, handle_col=rgb("#c8b071"))
    m.box((0.0, g + 0.25, d / 2 + 0.95), (ent_w + 2.6, 0.16, 2.8), metal, TRIM)
    m.box((0.0, g + 0.44, d / 2 + 2.10), (ent_w + 2.8, 0.10, 0.16), trim, STONE)
    s = 1.3; thk = 0.14
    com.sign_stroke(m, front, cx - s / 2, g + 2.8, cx + s / 2, g + 2.8, thk, 0.15, 0.18, cross_col)
    com.sign_stroke(m, front, cx, g + 2.8 - s / 2, cx, g + 2.8 + s / 2, thk, 0.15, 0.18, cross_col)
    com.sign_board(m, front, cx - 3.6, cx + 3.6, metal, trim, "SCHOOL", y0=g + 4.0, y1=g + 4.7)

    com.roof_slab(m, w, d, top, roof, ROOF, cut=0.0)
    com.parapet(m, w, d, top, 1.0, wall_col, trim, PLASTER)
    m.cylinder((0.0, top + 1.0 + 9.5 / 2.0, d / 2 - 1.5), 0.10, 9.5, tower_col, TRIM, sides=10)
    m.box((0.0, top + 1.0 + 9.5 + 0.1, d / 2 - 1.5), (0.24, 0.24, 0.24), cross_col, TRIM)

    com.pavement(m, w, d / 2, st, rng, depth=3.8)
    com.planter(m, rng, -w / 2 + 2.0, d / 2 + 0.8, 1.8, 0.86, 0.68,
                shade(base_col, 0.9))
    com.planter(m, rng, w / 2 - 2.0, d / 2 + 0.8, 1.8, 0.86, 0.68,
                shade(base_col, 0.9))
    for x in (-w / 2 + 0.5, w / 2 - 0.5):
        com.bollard(m, x, d / 2 + 3.5)


def build_school_in(m, st, rng):
    """Indian school: flat-roof block around a courtyard feel, with a central
    dome, corner chhatris and an arcaded front veranda."""
    w, d = st["width"], st["depth"]
    g = st["ground_h"]; fh = st["floor_h"]; floors = st["floors"]
    top = g + (floors - 1) * fh
    sides = com.sides_of(w, d)
    front, back, right, left = sides[0], sides[2], sides[1], sides[3]
    wall_col, base_col, trim = st["wall"], st["base"], st["trim"]
    frame, metal, roof = st["frame"], st["metal"], st["roof"]
    dome_col, door_col = st["dome"], st["door"]

    for side in sides:
        com.wall(m, side, -side.width / 2, side.width / 2, 0.0, g, wall_col, PLASTER)
    com.perimeter_band(m, sides, 0.0, 0.55, 0.0, 0.14, shade(base_col, 0.9), STONE)

    for fl in range(1, floors):
        y0 = g + (fl - 1) * fh
        y1 = y0 + fh
        com.grid_floor(m, front, rng, y0, y1, 5, 0.6, 1.5, 1.0, 0.78, 0.26,
                       wall_col, PLASTER, frame, trim, trim, STONE, leaves=2)
        com.grid_floor(m, back, rng, y0, y1, 4, 0.6, 1.4, 1.0, 0.72, 0.26,
                       wall_col, PLASTER, frame, trim, trim, STONE, leaves=2)
        com.grid_floor(m, right, rng, y0, y1, 4, 1.0, 1.3, 1.0, 0.72, 0.26,
                       wall_col, PLASTER, frame, trim, trim, STONE, leaves=2)
        com.grid_floor(m, left, rng, y0, y1, 4, 1.0, 1.3, 1.0, 0.72, 0.26,
                       wall_col, PLASTER, frame, trim, trim, STONE, leaves=2)

    ent_w = 2.2; cx = 0.0
    for sx in (-1.0, 1.0):
        x = cx + sx * 3.8
        m.box((x, 1.8, d / 2 - 0.20), (0.70, 3.8, 0.70), shade(base_col, 0.88), STONE)
        m.box((x, 0.2, d / 2 - 0.20), (0.92, 0.46, 0.92), shade(base_col, 0.78), STONE)
        m.box((x, 4.05, d / 2 - 0.20), (0.94, 0.32, 0.94), trim, STONE)
    com.grid_floor(m, front, rng, 0.0, g, 5, 0.6, 1.7, 1.0, 0.8, 0.26,
                   wall_col, PLASTER, frame, trim, trim, STONE, leaves=2,
                   skip={1, 2, 3})
    com.glazed_door(m, front, rng, cx - ent_w / 2, cx + ent_w / 2, 0.05, g - 0.05,
                    0.30, frame, door_col, trim, transom_y=2.5, leaves=1,
                    plain=True, kick=0.30, handle_col=rgb("#b79a5e"))
    for sx in (-1.0, 1.0):
        x = cx + sx * 1.5
        for yy in (1.2, 2.2):
            m.box((x, yy, d / 2 - 0.10), (0.10, 1.0, 0.09), trim, TRIM)
    com.sign_board(m, front, cx - 3.0, cx + 3.0, metal, trim, "SCHOOL", y0=g + 3.3, y1=g + 3.95)

    com.roof_slab(m, w, d, top, roof, ROOF, cut=0.0)
    com.parapet(m, w, d, top, 0.7, wall_col, trim, PLASTER)
    dome(m, cx, top + 0.4, 0.0, 2.4, 2.6, dome_col, ROOF)
    ch = 1.2; cr = 1.0
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            mx = sx * (w / 2 - 1.8); mz = sz * (d / 2 - 1.8) - 0.7
            dome(m, mx, top + 0.3, mz, cr, ch, dome_col, ROOF)

    com.pavement(m, w, d / 2, st, rng, depth=3.4)
    com.planter(m, rng, -w / 2 + 1.7, d / 2 + 0.8, 1.6, 0.82, 0.64,
                shade(base_col, 0.9))
    com.planter(m, rng, w / 2 - 1.7, d / 2 + 0.8, 1.6, 0.82, 0.64,
                shade(base_col, 0.9))
    for x in (-w / 2 + 0.5, w / 2 - 0.5):
        com.bollard(m, x, d / 2 + 3.1)


BUILDERS = {
    "clinic_eu": build_clinic_eu,
    "clinic_us": build_clinic_us,
    "clinic_in": build_clinic_in,
    "city_hall_eu": build_city_hall_eu,
    "city_hall_us": build_city_hall_us,
    "city_hall_in": build_city_hall_in,
    "school_eu": build_school_eu,
    "school_us": build_school_us,
    "school_in": build_school_in,
}


def build(name, style):
    st = {k: (rgb(v) if isinstance(v, str) and v.startswith("#") else v)
          for k, v in style.items()}
    rng = random.Random(st["seed"])
    m = apt.Mesh()
    BUILDERS[st["kind"]](m, st, rng)
    occlusion = apt.corner_shade(m.tris)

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


def render_views(obj, name, out):
    """Render the building from front-left, back and above so it can be checked.
    `obj` is already linked in a clean scene (build() resets the scene first)."""
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE_NEXT"
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    cam_data = bpy.data.cameras.new("Cam")
    cam = bpy.data.objects.new("Cam", cam_data)
    bpy.context.collection.objects.link(cam)
    scene.camera = cam
    light = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    light.rotation_euler = (math.radians(45), math.radians(30), 0.0)
    bpy.context.collection.objects.link(light)
    world = bpy.data.worlds.new("World")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.72, 0.72, 0.72, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 1.0
    scene.world = world

    radius = max(obj.dimensions.x, obj.dimensions.y, obj.dimensions.z) * 1.6 + 12.0
    cx, cy, cz = obj.location
    views = [
        ("frontleft", cx - radius * 0.55, cy + radius * 0.9, cz + radius * 0.55),
        ("back", cx, cy - radius * 1.05, cz),
        ("above", cx, cy + radius * 0.3, cz + radius * 1.3),
    ]
    for tag, px, py, pz in views:
        cam.location = (px, -pz, py)  # game -> blender
        direction = Vector((cx, -cz, cy)) - Vector(cam.location)
        cam.rotation_euler = direction.to_track_quat('-Z', 'Y').to_euler()
        if tag == "above":
            cam.rotation_euler = (math.radians(80), 0.0, math.radians(0))
        scene.render.filepath = os.path.join(out, f"{name}_{tag}.png")
        bpy.ops.render.render(write_still=True)


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    out = args[0] if args else "."
    os.makedirs(out, exist_ok=True)
    for name, style in STYLES.items():
        for lite in (False, True):
            apt.LITE = lite
            _, triangles = build(name, style)
            suffix = "_mid" if lite else ""
            path = os.path.join(out, f"civic_{name}{suffix}.glb")
            bpy.ops.export_scene.gltf(
                filepath=path, export_format="GLB", export_yup=True,
                export_materials="NONE", export_vertex_color="ACTIVE",
                export_active_vertex_color_when_no_material=True)
            size = os.path.getsize(path) / (1024.0 * 1024.0)
            print(f"civic_{name}{suffix}: {triangles} triangles, {size:.2f} MB")
        # Render check pictures of the close mesh.
        bpy.ops.wm.read_factory_settings(use_empty=True)
        obj, _ = build(name, style)
        render_views(obj, f"civic_{name}", out)


if __name__ == "__main__":
    main()
