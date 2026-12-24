"""Rebuild the tree GLBs and shared sprig atlas with Blender 4.3+.

blender --background --python tools/blender/make_trees.py
"""

import math
from pathlib import Path
from random import Random

import bpy
from mathutils import Vector
import numpy as np


ROOT = Path(__file__).resolve().parents[2]
MODELS = ROOT / "assets/models/blender/trees"
ATLAS = ROOT / "assets/textures/tree_sprigs"
CELL = 128
# Name, height, crown radius, first limb, branch rise, stem radius, leaf tone, atlas cell.
SPECIES = [
    ("oak", 5.7, 2.65, 0.36, 0.26, 0.22, (0.30, 0.40, 0.21), 0),
    ("maple", 5.0, 1.79, 0.42, 0.28, 0.14, (0.34, 0.44, 0.24), 0),
    ("birch", 5.8, 1.77, 0.34, 0.34, 0.11, (0.37, 0.46, 0.23), 1),
    ("pine", 7.0, 2.20, 0.23, 0.01, 0.14, (0.23, 0.33, 0.17), 2),
    ("cypress", 8.1, 1.10, 0.12, 0.14, 0.13, (0.24, 0.34, 0.18), 3),
    ("willow", 5.4, 2.82, 0.32, 0.18, 0.24, (0.38, 0.46, 0.25), 1),
]


def make_atlas():
    """Assemble broad sprigs from the existing CC0 scans and draw the needle sprigs."""
    y, x = np.indices((CELL, CELL), dtype=np.float32) / (CELL - 1) * 2.0 - 1.0
    atlas = np.zeros((CELL, CELL * 4, 4), dtype=np.float32)
    for cell in range(4):
        rng = Random(815 + cell)
        tile = atlas[:, cell * CELL:(cell + 1) * CELL]
        tile[:, :, :3] = 0.55

        def paint(mask, tone):
            weight = mask[:, :, None]
            tile[:, :, :3] = tile[:, :, :3] * (1.0 - weight) + tone * weight
            tile[:, :, 3] = np.maximum(tile[:, :, 3], mask)

        def stroke(start, end, width, tone):
            dx, dy = end[0] - start[0], end[1] - start[1]
            t = np.clip(((x - start[0]) * dx + (y - start[1]) * dy) / (dx * dx + dy * dy), 0, 1)
            distance = np.hypot(x - start[0] - t * dx, y - start[1] - t * dy)
            paint(np.clip((width - distance) * CELL * 0.5 + 0.5, 0, 1), tone)

        stroke((-0.86, -0.11), (0.92, 0.08), 0.018, 0.37)
        if cell < 2:
            path = ROOT / f"assets/textures/leaf_cutout_0{cell + 1}/color_alpha.png"
            source = bpy.data.images.load(str(path), check_existing=True)
            width, height = source.size
            rgba = np.empty(width * height * 4, dtype=np.float32)
            source.pixels.foreach_get(rgba)
            rgba = rgba.reshape(height, width, 4)
            for i in range(18):
                column, row = i % 2, i // 2 % 2
                leaf = rgba[row * height // 2:(row + 1) * height // 2,
                            column * width // 2:(column + 1) * width // 2]
                cx = -0.72 + i * 0.084 + rng.uniform(-0.065, 0.065)
                side = (-1) ** i
                cy = side * rng.uniform(0.17, 0.52)
                angle = side * rng.uniform(0.40, 1.28)
                ux = (x - cx) * math.cos(angle) + (y - cy) * math.sin(angle)
                uy = (y - cy) * math.cos(angle) - (x - cx) * math.sin(angle)
                u = ux / rng.uniform(0.22, 0.35) * (0.83 if cell == 0 else 1.33)
                v = uy / rng.uniform(0.32, 0.48)
                sample = leaf[((v + 1) * (leaf.shape[0] - 1) * 0.5).clip(0, leaf.shape[0] - 1).astype(int),
                              ((u + 1) * (leaf.shape[1] - 1) * 0.5).clip(0, leaf.shape[1] - 1).astype(int)]
                paint(sample[:, :, 3] * (np.abs(u) < 1.0) * (np.abs(v) < 1.0),
                      (0.65 + sample[:, :, :3].mean(axis=2, keepdims=True) * 0.35) * rng.uniform(0.75, 1.05))
        else:
            for i in range(15):
                pos = -0.73 + i * 0.101
                for side in (-1, 1):
                    length = rng.uniform(0.19, 0.67) * (1.1 - i / 25)
                    tip = (pos + rng.uniform(0.12, 0.30), length * side)
                    stroke((pos, pos * 0.10), tip, 0.015, rng.uniform(0.55, 0.82))
                    for j in range(5):
                        t = (j + 1) / 5.5
                        origin = (pos + (tip[0] - pos) * t, tip[1] * t)
                        stroke(origin, (origin[0] + rng.uniform(0.065, 0.19), origin[1] + side * 0.14),
                               0.012 if cell == 2 else 0.024, rng.uniform(0.58, 0.93))

    image = bpy.data.images.new("Tree sprigs", width=CELL * 4, height=CELL, alpha=True)
    image.pixels.foreach_set(atlas.ravel())
    ATLAS.mkdir(parents=True, exist_ok=True)
    image.filepath_raw = str(ATLAS / "sprigs.png")
    image.file_format = "PNG"
    image.save()


def build_tree(species, mid):
    name, height, radius, start, rise, trunk_width, foliage, cell = species
    rng = Random(815 + SPECIES.index(species))
    vertices, faces, colors, uvs = [], [], [], []
    bark = (0.53, 0.50, 0.45) if name == "birch" else (0.39, 0.32, 0.25)
    leaf_kind = 0.5 if cell >= 2 else 1.0
    sides = 3 if mid else 5
    up = Vector((0, 0, 1))

    def face(indices, color, uv=None):
        faces.append(indices)
        colors.append(color)
        uvs.append(uv or [(0, 0)] * len(indices))

    def wood(points, widths):
        offset = len(vertices)
        for i, (point, width) in enumerate(zip(points, widths)):
            axis = (points[min(i + 1, len(points) - 1)] - points[max(i - 1, 0)]).normalized()
            right = axis.cross(Vector((0, 1, 0))).normalized()
            tangent = axis.cross(right)
            for j in range(sides):
                angle = j * math.tau / sides
                ring = point + width * (right * math.cos(angle) + tangent * math.sin(angle))
                if point.z == 0:
                    ring.z = 0
                vertices.append(ring)
        for i in range(len(points) - 1):
            for j in range(sides):
                a = offset + i * sides + j
                b = offset + i * sides + (j + 1) % sides
                tone = rng.uniform(0.78, 1.05)
                if name == "birch" and rng.random() < 0.20:
                    tone *= 0.70
                face((a, b, b + sides, a + sides), (*[c * tone for c in bark], 0.0))

    def sprig(origin, direction, width):
        offset = len(vertices)
        tangent = direction.cross(up).normalized()
        side = (tangent.lerp(direction.normalized().cross(tangent), rng.uniform(-1.05, 1.05))).normalized()
        side *= width
        vertices.extend((origin - side * 0.74, origin + direction - side,
                         origin + direction + side, origin + side * 0.74))
        u0 = (cell + 0.015) / 4
        u1 = (cell + 0.985) / 4
        shade = rng.uniform(0.87, 1.14)
        color = (*[c * shade for c in foliage], leaf_kind)
        face(tuple(range(offset, offset + 4)), color, [(u0, 0.015), (u1, 0.015), (u1, 0.985), (u0, 0.985)])

    trunk = [Vector((0, 0, 0)), Vector((0.02, -0.03, height * 0.09)),
             Vector((0.0, 0.04, height * 0.44)), Vector((0.13, 0.06, height * 0.67)),
             Vector((-0.04, -0.03, height * 0.86)), Vector((0.05, -0.10, height * 0.97))]
    if mid:
        wood([trunk[i] for i in (0, 1, 3, 5)], [trunk_width * k for k in (1.43, 0.93, 0.42, 0.03)])
    else:
        wood(trunk, [trunk_width * k for k in (1.43, 0.93, 0.64, 0.42, 0.23, 0.03)])

    limbs = 9 if name in ("oak", "maple", "willow") else 12
    if mid:
        limbs = 6
    for i in range(limbs):
        t = i / (limbs - 1)
        angle = i * 2.39996 + rng.uniform(-0.36, 0.36)
        radial = Vector((math.cos(angle), math.sin(angle), 0))
        lateral = radial.cross(up)
        z = height * (start + t * (0.89 - start))
        origin = Vector((0.045, 0.023, z))
        span = radius * (1.0 - t * 0.77) * rng.uniform(0.85, 1.12)
        if name in ("oak", "maple", "birch") and i < 2:
            span *= 0.76
        tip = origin + radial * span + up * height * rise * (1.0 - t)
        elbow = origin.lerp(tip, 0.58) + lateral * span * rng.uniform(-0.22, 0.22)
        width = trunk_width * (0.43 - 0.31 * t)
        if mid:
            if i < 3:
                wood([origin, tip], [width, width * 0.12])
        else:
            wood([origin, elbow, tip], [width, width * 0.68, width * 0.10])
        shoots = 2 if mid else 6
        for j in range(shoots):
            side = (-1) ** j
            root = elbow.lerp(tip, j / shoots)
            root += up * (0.0 if mid else height * rng.uniform(-0.052, 0.038))
            length = radius * (0.47 - t * 0.17) * rng.uniform(0.78, 1.24)
            lift = -0.43 if name == "willow" else (0.15 if cell >= 2 else 0.45)
            shoot = (radial * 0.56 + lateral * side * 0.83 + up * lift) * length
            if not mid and j % 2 == 0:
                wood([root, root + shoot], [width * 0.26, width * 0.05])
            spread = 1.35 if mid else 1.0
            sprig(root, shoot * 1.26 * spread, length * (0.48 if cell >= 2 else 0.61) * spread)
            cross = radial * (0.66 * length) - lateral * side * length * 0.55 + up * lift * length
            if not mid:
                sprig(root + shoot * 0.48, cross + up * length * rng.uniform(-0.32, 0.54), length * 0.44)
    for i in range(2 if mid else 6):
        angle = i * math.pi * 0.5
        sprig(trunk[-2], Vector((math.cos(angle) * radius * 0.24, math.sin(angle) * radius * 0.24, height * 0.14)), radius * 0.16)

    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    tint = mesh.color_attributes.new(name="Tint", type="FLOAT_COLOR", domain="CORNER")
    texture_uv = mesh.uv_layers.new(name="UVMap")
    for poly, color, uv in zip(mesh.polygons, colors, uvs):
        poly.use_smooth = color[3] == 0
        for loop, coordinate in zip(poly.loop_indices, uv):
            tint.data[loop].color = color
            texture_uv.data[loop].uv = coordinate
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    suffix = "_mid" if mid else ""
    bpy.ops.export_scene.gltf(filepath=str(MODELS / f"{name}{suffix}.glb"), use_selection=True,
                              export_vertex_color="ACTIVE", export_active_vertex_color_when_no_material=True,
                              export_all_vertex_colors=True, export_materials="NONE")


if __name__ == "__main__":
    MODELS.mkdir(parents=True, exist_ok=True)
    make_atlas()
    for tree in SPECIES:
        for mid in (False, True):
            build_tree(tree, mid)
