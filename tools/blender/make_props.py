"""Bake street and garden props as GLBs in metres.

blender --background --python tools/blender/make_props.py

Produces one GLB per prop in assets/models/blender/props/.
Vertex colour alpha names the material for the game shader
(0.0 SOLID, 1.0 BROAD greenery). No textures are embedded.
"""

import math
from pathlib import Path

import bpy
import bmesh
from mathutils import Vector

OUT = Path(__file__).resolve().parents[2] / "assets/models/blender/props"

GREEDY_GREEN = (0.30, 0.44, 0.20, 1.0)   # BROAD leafy green
DARK_GREEN = (0.24, 0.36, 0.15, 1.0)     # shaded leafy green
WOOD = (0.36, 0.29, 0.21, 0.0)           # SOLID wood
METAL = (0.55, 0.55, 0.55, 0.0)          # SOLID metal


class Shell:
    def __init__(self, name):
        self.name = name
        self.verts = []
        self.tris = []
        self.cols = []
        self.uvs = []

    def add(self, pos, col, uv=(0.5, 0.5)):
        self.verts.append((float(pos.x), float(pos.y), float(pos.z)))
        self.cols.append(col)
        self.uvs.append(uv)
        return len(self.verts) - 1

    def tri(self, a, b, c):
        self.tris.append((a, b, c))

    def quad(self, a, b, c, d):
        self.tris.append((a, b, c))
        self.tris.append((a, c, d))

    def build(self):
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata(self.verts, [], self.tris)
        mesh.update()
        vcol = mesh.vertex_colors.new(name="Col")
        uv_layer = mesh.uv_layers.new(name="UVMap")
        for poly in mesh.polygons:
            for loop_idx in poly.loop_indices:
                vi = mesh.loops[loop_idx].vertex_index
                vcol.data[loop_idx].color = self.cols[vi]
                uv_layer.data[loop_idx].uv = self.uvs[vi]
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.collection.objects.link(obj)
        return mesh


def add_box(sh, centre, sx, sy, sz, color):
    """Axis-aligned box centred on centre."""
    hsx, hsy, hsz = sx / 2, sy / 2, sz / 2
    corners = [
        Vector((-hsx, -hsy, -hsz)), Vector((hsx, -hsy, -hsz)),
        Vector((hsx, hsy, -hsz)), Vector((-hsx, hsy, -hsz)),
        Vector((-hsx, -hsy, hsz)), Vector((hsx, -hsy, hsz)),
        Vector((hsx, hsy, hsz)), Vector((-hsx, hsy, hsz)),
    ]
    ids = [sh.add(centre + c, color) for c in corners]
    # bottom
    sh.quad(ids[0], ids[1], ids[2], ids[3])
    # top
    sh.quad(ids[4], ids[5], ids[6], ids[7])
    # sides
    sh.quad(ids[0], ids[4], ids[5], ids[1])
    sh.quad(ids[1], ids[5], ids[6], ids[2])
    sh.quad(ids[2], ids[6], ids[7], ids[3])
    sh.quad(ids[3], ids[7], ids[4], ids[0])


def add_sphere(sh, center, radius, color, segs=10, rings=5):
    base = len(sh.verts)
    top = sh.add(center + Vector((0, radius, 0)), color)
    bottom = sh.add(center + Vector((0, -radius, 0)), color)
    rings_verts = []
    for r in range(1, rings):
        lat = math.pi * (float(r) / float(rings) - 0.5)
        ring = []
        for s in range(segs):
            lon = 2.0 * math.pi * float(s) / float(segs)
            x = center.x + math.cos(lat) * math.cos(lon) * radius
            y = center.y + math.sin(lat) * radius
            z = center.z + math.cos(lat) * math.sin(lon) * radius
            ring.append(sh.add(Vector((x, y, z)), color))
        rings_verts.append(ring)
    for s in range(segs):
        n = (s + 1) % segs
        sh.tri(top, rings_verts[0][n], rings_verts[0][s])
    for r in range(len(rings_verts) - 1):
        for s in range(segs):
            n = (s + 1) % segs
            sh.quad(rings_verts[r][s], rings_verts[r][n], rings_verts[r + 1][n], rings_verts[r + 1][s])
    for s in range(segs):
        n = (s + 1) % segs
        sh.tri(bottom, rings_verts[-1][s], rings_verts[-1][n])


def hedge(sh, length=2.0, height=1.1, depth=0.5):
    """A clipped hedge: boxy base with irregular leafy top."""
    add_box(sh, Vector((0, height * 0.5, 0)), length, height * 0.6, depth, WOOD)
    # Leafy top: row of overlapping spheres
    count = max(3, int(length * 2.5))
    for i in range(count):
        t = float(i) / float(max(1, count - 1))
        x = (t - 0.5) * length * 0.85
        r = radius = 0.34 + 0.08 * (i % 2)
        col = GREEDY_GREEN if i % 3 != 1 else DARK_GREEN
        add_sphere(sh, Vector((x, height * 0.55 + radius * 0.6, 0)), radius, col, segs=8, rings=4)


def bush(sh, radius=0.75, height=0.55):
    """A rounded bush: overlapping clumps."""
    add_sphere(sh, Vector((0, height * 0.5, 0)), radius, GREEDY_GREEN, segs=10, rings=4)
    add_sphere(sh, Vector((radius * 0.55, height * 0.35, radius * 0.35)), radius * 0.6, DARK_GREEN, segs=8, rings=3)
    add_sphere(sh, Vector((-radius * 0.5, height * 0.3, -radius * 0.3)), radius * 0.55, GREEDY_GREEN, segs=8, rings=3)


def export(mesh, name):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    OUT.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(OUT / f"{name}.glb"), use_selection=True,
        export_materials="NONE")


if __name__ == "__main__":
    # Hedge (2 m long)
    sh = Shell("hedge")
    hedge(sh, length=2.0, height=1.1, depth=0.5)
    m1 = sh.build()
    export(m1, "hedge")

    # Bush
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    sh = Shell("bush")
    bush(sh, radius=0.75, height=0.55)
    m2 = sh.build()
    export(m2, "bush")

    print("[PROPS] hedge.glb triangles: %d, bush.glb triangles: %d" % (
        sum(len(p.vertices) - 2 for p in m1.polygons),
        sum(len(p.vertices) - 2 for p in m2.polygons)))
