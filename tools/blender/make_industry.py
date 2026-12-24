"""Builds industry buildings in Blender and saves them as .glb files for the game.

Run:  blender --background --python tools/blender/make_industry.py -- <out folder>
  or  python tools/blender/make_industry.py <out folder>      (needs `pip install bpy`)

Each entry in STYLES is one industrial building, exported as a close mesh and a lighter
`_mid` mesh. Geometry is original (CC0 1.0); the surface textures are added in the game
from assets/textures/.

Indian: sawtooth-roof mill, brick chimney and water tank behind a compound wall.
American: brick warehouse with loading docks, a water tower and a stack.
European: gabled brick hall with a tall chimney and a clock gable.

Coordinates are the game's: +Y up, the street side is +Z. The mesh data follows
make_commercial.py: colour rgb = base colour (sRGB), alpha = material kind,
UV = pane coordinates, UV2 = (baked corner shade, random glass seed).
"""

import math
import os
import random
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_apartment as apt   # noqa: E402  (shared mesh, wall, glass and AO helpers)
import make_commercial as com  # noqa: E402  (Side, wall, grid_floor, glazed, signs, ...)

PLASTER, BRICK, STONE, ROOF, GLASS, PLANT, TRIM = (
    apt.PLASTER, apt.BRICK, apt.STONE, apt.ROOF, apt.GLASS, apt.PLANT, apt.TRIM)
rgb, shade = apt.rgb, apt.shade

STYLES = {
    "european_hall": dict(
        kind="industry_european_hall", width=24.0, depth=18.0, hall_h=9.0, seed=201,
        wall="#8d5a46", base="#a39c8e", trim="#d7d0c0", frame="#4a4742", metal="#34383a",
        roof="#8d4a37", stone="#b3a995", paving="#9c9890", glass="#4a5761",
        sign1="#2e4f7a", sign2="#7a3a35", sign3="#3f6d4f"),
}


def build_industry_european_hall(m, st, rng):
    w, d = st["width"], st["depth"]
    hh = st["hall_h"]
    pitch = 3.6
    top = hh + pitch
    sides = com.sides_of(w, d)
    front, back, right, left = sides[0], sides[2], sides[1], sides[3]
    wall_col, trim, frame, metal = st["wall"], st["trim"], st["frame"], st["metal"]
    base_col = st["base"]
    roof_col = st["roof"]
    # Main hall walls up to the eaves.
    for side in sides:
        com.wall(m, side, -side.width / 2.0, side.width / 2.0, 0.0, hh, wall_col, BRICK)
    # stone plinth
    com.perimeter_band(m, sides, -0.10, 0.45, 0.0, 0.10, base_col, STONE, 0.03)
    # Gabled roof: front and back slopes.
    hw, hd = w / 2.0, d / 2.0
    ridge = top
    for (zsign, outz) in ((-1.0, (0, 0, -1)), (1.0, (0, 0, 1))):
        # a gable slope is a triangle; repeat the apex so quad() emits one real tri
        m.quad((-hw, hh, zsign * hd), (hw, hh, zsign * hd),
               (0, ridge, zsign * hd), (0, ridge, zsign * hd),
               outz, roof_col, ROOF)
    # Gable end walls (triangular, front +Z and back -Z), closing the hall so no gaps.
    for zsign in (-1.0, 1.0):
        m.quad((-hw, hh, zsign * hd), (hw, hh, zsign * hd),
               (0, ridge, zsign * hd), (0, ridge, zsign * hd),
               (0, 0, zsign), wall_col, BRICK)
    # eaves trim + parapet-like coping along the eaves
    com.perimeter_band(m, sides, hh - 0.08, hh + 0.08, 0.0, 0.14, trim, STONE)
    # Tall chimney at the rear corner.
    cx, cz = -hw * 0.35, -hd * 0.35
    m.box((cx, hh + 12.0 / 2.0, cz), (1.1, 12.0, 1.1), shade(base_col, 0.85), BRICK)
    m.box((cx, hh + 12.15, cz), (1.35, 0.5, 1.35), trim, STONE)
    # Clock gable on the front facade: a raised gable panel with a clock face.
    gw, gh = 5.2, 3.4
    m.box((0.0, hh + gh / 2.0, d / 2.0 + 0.06), (gw, gh, 0.28), wall_col, BRICK)
    m.box((0.0, hh + gh / 2.0 + 0.07, d / 2.0 + 0.10), (gw + 0.18, gh + 0.18, 0.10),
          trim, STONE)
    # clock face (dark circle) - readable sign
    m.cylinder((0.0, hh + gh / 2.0, d / 2.0 + 0.17), 1.25, 0.06, st["sign1"], TRIM, sides=24)
    m.cylinder((0.0, hh + gh / 2.0, d / 2.0 + 0.171), 0.75, 0.04, shade(st["sign1"], 1.5),
               TRIM, sides=16)
    # Loading dock bays on the right side.
    dock_w, dock_n = 2.6, 3
    step = w / dock_n
    for i in range(dock_n):
        x0 = -hw + i * step
        x1 = x0 + dock_w
        cx = (x0 + x1) / 2.0
        com.wall(m, right, cx - dock_w / 2.0, cx + dock_w / 2.0, 0.0, 3.2, wall_col, BRICK)
        com.wall(m, right, cx - dock_w / 2.0, cx + dock_w / 2.0, 3.2, hh, wall_col, BRICK)
        m.box((d / 2.0 + 0.06, 1.6, cx), (0.07, 1.6, dock_w - 0.3), shade(base_col, 0.8), STONE)
        m.box((d / 2.0 + 0.14, 0.0, cx), (0.04, 0.10, dock_w - 0.4), metal, TRIM)
    # side windows on the hall
    com.grid_floor(m, left, rng, 0.0, hh, 3, 1.0, 1.4, 1.0, 0.6, 0.22,
                   wall_col, BRICK, frame, trim, trim, STONE, leaves=2, transom=True)
    # forecourt
    com.pavement(m, w, d / 2.0, st, rng, depth=3.0)
    for x in (-hw + 0.4, hw - 0.4):
        com.bollard(m, x, d / 2.0 + 2.4)


BUILDERS = {
    "industry_european_hall": build_industry_european_hall,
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
