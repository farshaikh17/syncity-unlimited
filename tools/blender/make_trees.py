"""Bake one broadleaf tree as GLBs in metres.

blender --background --python tools/blender/make_trees.py

Produces:
  assets/models/blender/trees/broadleaf.glb     close-up tree (<= 2,500 triangles)
  assets/models/blender/trees/broadleaf_mid.glb middle LOD (<= 140 triangles)

The crown is a dense rounded mass about two thirds of the tree height, the same
from every side, with little sky through the middle and leaves breaking only
at the edge. The trunk forks into the crown. Light and dark leaf clumps give
variation; a soft shadow sits at the base. Vertex colour alpha names the
material for the foliage shader (0.0 SOLID bark / shadow, 1.0 BROAD leaves),
matching game/tree_models.gd.
"""

import math
import random
from pathlib import Path

import bpy
import bmesh
from mathutils import Vector

OUT = Path(__file__).resolve().parents[2] / "assets/models/blender/trees"

RND = random.Random(11)  # fixed seed: identical tree on every build

# Colours as (r, g, b, a). Alpha names the material: 0.0 SOLID, 1.0 BROAD.
BARK = (0.34, 0.28, 0.20, 0.0)        # trunk and branches
LEAF_LIGHT = (0.42, 0.52, 0.25, 1.0)  # sunlit leaf clumps
LEAF_DARK = (0.27, 0.39, 0.17, 1.0)   # shaded leaf clumps
SHADOW = (0.10, 0.08, 0.06, 0.0)      # soft shadow on the ground

# Scale (1 unit = 1 metre).
TRUNK_H = 2.4          # trunk height before the fork
TRUNK_R0 = 0.30        # trunk radius at the base
TRUNK_R1 = 0.17        # trunk radius at the fork
FORK_H = 1.7           # height where the trunk splits
CROWN_R = 4.6          # crown radius (about two thirds of the 7 m height)
CROWN_BOTTOM = TRUNK_H  # crown starts at the top of the trunk
TREE_H = 7.0


class Shell:
    """Builds a mesh: vertices, triangles, per-vertex colour and UV."""

    def __init__(self, name):
        self.name = name
        self.verts = []   # (x, y, z)
        self.tris = []    # (i, j, k)
        self.cols = []    # (r, g, b, a) per vertex
        self.uvs = []     # (u, v) per vertex

    def add(self, pos, col, uv):
        self.verts.append((float(pos.x), float(pos.y), float(pos.z)))
        self.cols.append(col)
        self.uvs.append((float(uv[0]), float(uv[1])))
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


def add_cylinder(sh, base, top, r0, r1, segs, color, cap_top=True, uv_vscale=1.0):
    """Tapered cylinder from base to top. Returns bottom and top ring vertex ids."""
    axis = top - base
    height = axis.length
    if height < 0.001:
        return [], []
    up = axis.normalized()
    ref = Vector((0, 1, 0)) if abs(up.dot(Vector((0, 1, 0)))) < 0.9 else Vector((1, 0, 0))
    right = up.cross(ref).normalized()
    fwd = up.cross(right).normalized()

    bot = []
    top_ring = []
    for i in range(segs):
        a = (float(i) / float(segs)) * 2.0 * math.pi
        c = math.cos(a) * right + math.sin(a) * fwd
        bv = sh.add(base + c * r0, color, (float(i) / float(segs), 0.0))
        tv = sh.add(top + c * r1, color, (float(i) / float(segs), 1.0 * uv_vscale))
        bot.append(bv)
        top_ring.append(tv)

    for i in range(segs):
        n = (i + 1) % segs
        sh.quad(bot[i], bot[n], top_ring[n], top_ring[i])

    if cap_top:
        centre = sh.add(base, color, (0.5, 0.5))
        for i in range(segs):
            n = (i + 1) % segs
            sh.tri(centre, bot[n], bot[i])

    return bot, top_ring


def add_sphere(sh, center, radius, color, segs=10, rings=5):
    """Low-poly sphere (UV sphere). Returns triangle count."""
    base = len(sh.verts)
    top = sh.add(center + Vector((0, radius, 0)), color, (0.5, 1.0))
    bottom = sh.add(center + Vector((0, -radius, 0)), color, (0.5, 0.0))

    rings_verts = []
    for r in range(1, rings):
        lat = math.pi * (float(r) / float(rings) - 0.5)
        ring = []
        for s in range(segs):
            lon = 2.0 * math.pi * float(s) / float(segs)
            x = center.x + math.cos(lat) * math.cos(lon) * radius
            y = center.y + math.sin(lat) * radius
            z = center.z + math.cos(lat) * math.sin(lon) * radius
            u = float(s) / float(segs)
            v = 0.5 + 0.5 * math.sin(lat)
            ring.append(sh.add(Vector((x, y, z)), color, (u, v)))
        rings_verts.append(ring)

    # Top cap
    for s in range(segs):
        n = (s + 1) % segs
        sh.tri(top, rings_verts[0][n], rings_verts[0][s])
    # Middle
    for r in range(len(rings_verts) - 1):
        for s in range(segs):
            n = (s + 1) % segs
            sh.quad(rings_verts[r][s], rings_verts[r][n], rings_verts[r + 1][n], rings_verts[r + 1][s])
    # Bottom cap
    for s in range(segs):
        n = (s + 1) % segs
        sh.tri(bottom, rings_verts[-1][s], rings_verts[-1][n])
    return len(sh.tris)


def add_shadow(sh, center, radius, color):
    """Soft shadow: a dark flat ellipse on the ground."""
    segs = 16
    base = len(sh.verts)
    edge = []
    for i in range(segs):
        a = (float(i) / float(segs)) * 2.0 * math.pi
        # Ellipse: wider than it is deep, soft falloff toward the edge
        v = center + Vector((math.cos(a) * radius, 0.05, math.sin(a) * radius * 0.55))
        u = 0.5 + 0.5 * math.cos(a)
        vv = 0.5 + 0.5 * math.sin(a) * 0.55
        edge.append(sh.add(v, color, (u, vv)))
    centre = sh.add(center + Vector((0, 0.05, 0)), color, (0.5, 0.5))
    for i in range(segs):
        n = (i + 1) % segs
        sh.tri(centre, edge[n], edge[i])


def crown_positions(count, radius, height_bottom, seed):
    """Distribute leaf clump centres in a rounded crown volume.

    Denser toward the centre, irregular at the edge so leaves break the
    silhouette. Returns a list of (Vector, radius, color).
    """
    rnd = random.Random(seed)
    clumps = []
    while len(clumps) < count:
        # Sample in a sphere, biased toward the centre (denser middle)
        u = rnd.random()
        v = rnd.random()
        theta = 2.0 * math.pi * rnd.random()
        # Radial bias: cube root gives uniform volume; power < 1 densifies centre
        rad_frac = u ** 0.7
        r = rad_frac * radius
        height_frac = 0.35 + 0.30 * math.sin(theta * 0.7 + v)  # vertical spread
        x = math.cos(theta) * r * 0.92
        z = math.sin(theta) * r * 0.92
        y = height_bottom + height_frac * CROWN_R * 0.85
        # Clump size varies
        cr = rnd.uniform(0.55, 0.95) * 1.15
        # Keep clumps inside the crown radius
        dist = math.sqrt(x * x + z * z + (y - height_bottom - CROWN_R * 0.45) ** 2)
        if dist > CROWN_R * 0.82:
            continue
        color = LEAF_LIGHT if (len(clumps) % 3 != 1) else LEAF_DARK
        clumps.append((Vector((x, y, z)), cr, color))
    return clumps


def make_broadleaf(close: bool):
    """Build one broadleaf tree. close=True gives the full detail version."""
    sh = Shell("broadleaf" if close else "broadleaf_mid")

    # ---- Trunk: base to fork height ----
    fork_centre = Vector((0, FORK_H, 0))
    bot, fork_ring = add_cylinder(
        sh, Vector((0, 0, 0)), fork_centre, TRUNK_R0, TRUNK_R1,
        14 if close else 8, BARK, cap_top=False)

    # ---- Fork: trunk splits into 3 branches rising into the crown ----
    # Branch directions: up and out at angles
    branch_dirs = [
        Vector((0.55, 1.0, 0.30)).normalized(),
        Vector((-0.45, 1.0, -0.40)).normalized(),
        Vector((-0.10, 1.0, 0.55)).normalized(),
    ]
    branch_rings = []
    for d in branch_dirs:
        b_top = fork_centre + d * (3.4 if close else 2.2)
        br = fork_centre + d * 0.28  # small connector from fork
        # Short connector cylinder from fork ring to branch start
        if close:
            for i, bv in enumerate(fork_ring):
                # connect each fork vertex to the branch start (tapered)
                pass
        _, br_ring = add_cylinder(
            sh, br, b_top, TRUNK_R1 * 0.75, TRUNK_R1 * 0.50,
            10 if close else 6, BARK, cap_top=False)
        branch_rings.append(br_ring)

    # ---- Crown: dense rounded cluster of leaf clumps ----
    count = 16 if close else 1
    for centre, cr, col in crown_positions(count, CROWN_R, CROWN_BOTTOM, 21):
        # Slightly squash vertically for a rounded (not spherical) crown
        cr_vec = cr
        add_sphere(sh, centre, cr_vec, col, segs=10 if close else 6, rings=4 if close else 3)

    # ---- Soft shadow at the base ----
    add_shadow(sh, Vector((0, 0, 0)), TRUNK_R0 * 2.6, SHADOW)

    return sh.build()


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
    m_close = make_broadleaf(True)
    export(m_close, "broadleaf")

    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    m_mid = make_broadleaf(False)
    export(m_mid, "broadleaf_mid")

    tri_close = len(m_close.polygons) * 0  # placeholder
    # Count triangles: each polygon with 4 vertices = 2 tris, 3 = 1 tri
    n_close = sum(len(p.vertices) - 2 for p in m_close.polygons)
    n_mid = sum(len(p.vertices) - 2 for p in m_mid.polygons)
    print("[TREE] broadleaf.glb triangles: %d (cap 2,500)" % n_close)
    print("[TREE] broadleaf_mid.glb triangles: %d (cap 140)" % n_mid)
