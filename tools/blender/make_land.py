"""Procedural land detail models for the ground trial (brief 41, step 2).
No external textures: every model is coloured with vertex colours, so they are CC0
original art and need no texture file. Run with Blender's bundled Python:

    blender --background --python tools/blender/make_land.py

Exports one GLB per model into assets/models/blender/land/.
"""
import math
import random
from pathlib import Path

import bpy


OUT = Path(__file__).resolve().parents[2] / "assets/models/blender/land"
OUT.mkdir(parents=True, exist_ok=True)


def clear():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)


def color_mesh(mesh, rgb):
    """Paint every loop corner rgb (r, g, b). Vertex colours travel with the GLB."""
    col = mesh.vertex_colors.new(name="Col")
    for loop in mesh.loops:
        col.data[loop.index].color = (rgb[0], rgb[1], rgb[2], 1.0)


def export_obj(obj, name):
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=str(OUT / (name + ".glb")),
        use_selection=True,
        export_materials="NONE",
    )
    obj.select_set(False)


def join(objects, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    obj = bpy.context.active_object
    obj.name = name
    obj.data.name = name
    mesh = obj.data
    mesh.uv_layers.new(name="UVMap")
    return obj


def rock(name, radius=0.8, seed=0):
    """A lumpy boulder, grey-brown."""
    random.seed(seed)
    clear()
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=radius, location=(0, 0, radius * 0.5))
    obj = bpy.context.active_object
    mesh = obj.data
    mesh.uv_layers.new(name="UVMap")
    for v in mesh.vertices:
        v.co *= 1.0 + random.uniform(-0.18, 0.18)
    mesh.update()
    color_mesh(mesh, (0.50, 0.47, 0.42))
    export_obj(obj, name)


def grass_tuft(name, seed=0):
    """A clump of grass blades, green with dry tips."""
    random.seed(seed)
    clear()
    blades = []
    count = random.randint(14, 22)
    for i in range(count):
        angle = math.tau * i / count + random.uniform(-0.2, 0.2)
        r = random.uniform(0.02, 0.06)
        h = random.uniform(0.10, 0.30)
        bx = math.cos(angle) * r
        by = math.sin(angle) * r
        bpy.ops.mesh.primitive_cone_add(vertices=3, radius1=r * 0.9, radius2=0.0, depth=h,
                                        location=(bx, by, h * 0.5))
        blades.append(bpy.context.active_object)
    obj = join(blades, name)
    color_mesh(obj.data, (0.26, 0.42, 0.13))
    export_obj(obj, name)


def reeds(name, seed=0):
    """Tall thin reeds beside water, green-brown."""
    random.seed(seed)
    clear()
    stems = []
    count = random.randint(9, 15)
    for i in range(count):
        angle = math.tau * i / count + random.uniform(-0.3, 0.3)
        r = random.uniform(0.03, 0.08)
        h = random.uniform(0.9, 1.4)
        bx = math.cos(angle) * r
        by = math.sin(angle) * r
        bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=r * 0.6, radius2=0.0, depth=h,
                                        location=(bx, by, h * 0.5))
        stems.append(bpy.context.active_object)
    obj = join(stems, name)
    color_mesh(obj.data, (0.36, 0.46, 0.22))
    export_obj(obj, name)


def fallen_log(name, length=1.7, radius=0.15, seed=0):
    """A log lying on the ground, bark brown."""
    random.seed(seed)
    clear()
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=radius, depth=length, location=(0, 0, radius))
    obj = bpy.context.active_object
    obj.rotation_euler = (math.radians(90), 0.0, 0.0)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    mesh = obj.data
    mesh.uv_layers.new(name="UVMap")
    color_mesh(mesh, (0.42, 0.30, 0.18))
    export_obj(obj, name)


def field_rows(name, size=2.2, seed=0):
    """A small field patch with alternating crop rows."""
    random.seed(seed)
    clear()
    cols = 22
    rows_n = 14
    step = size / cols
    verts = []
    for ry in range(rows_n + 1):
        for cx in range(cols + 1):
            verts.append((cx * step - size * 0.5, ry * step - size * 0.5, 0.0))
    faces = []
    for ry in range(rows_n):
        for cx in range(cols):
            i0 = ry * (cols + 1) + cx
            i1 = i0 + 1
            i2 = i0 + (cols + 1) + 1
            i3 = i0 + (cols + 1)
            faces.append((i0, i1, i2, i3))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    mesh.uv_layers.new(name="UVMap")
    col = mesh.vertex_colors.new(name="Col")
    for poly in mesh.polygons:
        cy = sum(mesh.vertices[v].co.y for v in poly.vertices) / len(poly.vertices)
        row = int((cy + size * 0.5) / step)
        c = (0.30, 0.46, 0.12) if row % 2 == 0 else (0.52, 0.44, 0.22)
        for li in poly.loop_indices:
            col.data[li].color = (c[0], c[1], c[2], 1.0)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    export_obj(obj, name)


def beach_piece(name, seed=0):
    """Driftwood log with a clump of seaweed and pebbles."""
    random.seed(seed)
    clear()
    parts = []
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.05, depth=0.7, location=(0, 0, 0.035))
    parts.append(bpy.context.active_object)
    for i in range(6):
        angle = math.tau * i / 6
        h = random.uniform(0.25, 0.55)
        bx = math.cos(angle) * 0.12
        by = math.sin(angle) * 0.12
        bpy.ops.mesh.primitive_cone_add(vertices=3, radius1=0.025, radius2=0.0, depth=h,
                                        location=(bx, by, h * 0.5))
        parts.append(bpy.context.active_object)
    for i in range(4):
        angle = math.tau * i / 4
        rr = random.uniform(0.03, 0.05)
        bx = math.cos(angle) * 0.16
        by = math.sin(angle) * 0.16
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=rr, location=(bx, by, rr))
        parts.append(bpy.context.active_object)
    obj = join(parts, name)
    color_mesh(obj.data, (0.58, 0.48, 0.34))
    export_obj(obj, name)


if __name__ == "__main__":
    rock("land_rock_small", radius=0.7, seed=11)
    rock("land_rock_large", radius=1.1, seed=12)
    grass_tuft("land_grass_tuft", seed=21)
    grass_tuft("land_grass_tuft_dry", seed=22)
    reeds("land_reeds", seed=31)
    fallen_log("land_fallen_log", seed=41)
    field_rows("land_field_rows", seed=51)
    beach_piece("land_beach_piece", seed=61)
    print("land models exported to", OUT)
