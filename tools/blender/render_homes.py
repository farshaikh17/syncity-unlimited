"""Render home GLB files to PNG images using Blender.

Temporary rendering script for V3-811 PR pictures. Not committed.

Run: blender --background --python tools/blender/render_homes.py -- <out folder>
"""

import bpy
import math
import os
import sys
from mathutils import Vector

BUILDINGS = [
    "home_house_euro", "home_house_us", "home_house_in",
    "home_walkup_euro", "home_walkup_us", "home_walkup_in",
]

# Camera positions: (location, look_at, fov_degrees)
VIEWS = {
    "close": (Vector((-10, 6, 22)), Vector((0, 5, 0)), 40.0),
    "play": (Vector((-8, 1.7, 14)), Vector((0, 1.7, 0)), 40.0),
    "far": (Vector((-40, 12, 60)), Vector((0, 6, 0)), 28.0),
}

SIDES = {
    "front": (Vector((0, 8, 18)), Vector((0, 6, 0)), 40.0),
    "back": (Vector((0, 8, -18)), Vector((0, 6, 0)), 40.0),
    "left": (Vector((-18, 8, 0)), Vector((0, 6, 0)), 40.0),
    "right": (Vector((18, 8, 0)), Vector((0, 6, 0)), 40.0),
}


def setup_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    # Camera
    cam = bpy.data.cameras.new("Camera")
    cam_obj = bpy.data.objects.new("Camera", cam)
    bpy.context.collection.objects.link(cam_obj)
    bpy.context.scene.camera = cam_obj
    # Sun light
    light = bpy.data.lights.new("Sun", type="SUN")
    light.energy = 5.0
    light.color = (1.0, 0.95, 0.88)
    light_obj = bpy.data.objects.new("Sun", light)
    light_obj.rotation_euler = (math.radians(42), math.radians(32), 0)
    bpy.context.collection.objects.link(light_obj)
    # Ground plane
    ground = bpy.data.meshes.new("Ground")
    ground.from_pydata(
        [(-300, 0, -300), (300, 0, -300), (300, 0, 300), (-300, 0, 300)],
        [],
        [(0, 1, 2, 3)],
    )
    ground_obj = bpy.data.objects.new("Ground", ground)
    bpy.context.collection.objects.link(ground_obj)
    # World background
    if bpy.context.scene.world is None:
        bpy.context.scene.world = bpy.data.worlds.new("World")
    world = bpy.context.scene.world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (0.55, 0.68, 0.8, 1.0)
    bg.inputs[1].default_value = 1.0


def clear_buildings():
    for obj in list(bpy.context.scene.objects):
        if obj.type not in ("CAMERA", "LIGHT") and obj.name != "Ground":
            bpy.data.objects.remove(obj, do_unlink=True)


def import_glb(path):
    bpy.ops.import_scene.gltf(filepath=path)
    for obj in bpy.context.selected_objects:
        obj.location = (0, 0, 0)


def render_view(cam_loc, look_at, fov_deg, out_path):
    cam_obj = bpy.context.scene.camera
    direction = look_at - cam_loc
    cam_obj.location = cam_loc
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    cam_obj.data.angle = math.radians(fov_deg)
    bpy.context.scene.render.filepath = out_path
    bpy.ops.render.render(write_still=True)


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    out_dir = args[0] if args else "."
    out_dir = os.path.abspath(out_dir)
    os.makedirs(out_dir, exist_ok=True)

    setup_scene()
    bpy.context.scene.render.engine = "BLENDER_EEVEE_NEXT"
    bpy.context.scene.render.resolution_x = 1920
    bpy.context.scene.render.resolution_y = 1080
    bpy.context.scene.render.image_settings.file_format = "PNG"
    bpy.context.scene.render.film_transparent = False

    for glb_name in BUILDINGS:
        path = os.path.join(out_dir, glb_name + ".glb")
        if not os.path.exists(path):
            path = os.path.join(out_dir, glb_name + "_mid.glb")
            if not os.path.exists(path):
                print(f"SKIP (not found): {glb_name}")
                continue
        print(f"Rendering {glb_name}")
        clear_buildings()
        import_glb(path)

        for view_name, (cam_loc, look_at, fov) in VIEWS.items():
            fname = f"{glb_name}_{view_name}.png"
            render_view(cam_loc, look_at, fov, os.path.join(out_dir, fname))

        for side_name, (cam_loc, look_at, fov) in SIDES.items():
            fname = f"{glb_name}_side_{side_name}.png"
            render_view(cam_loc, look_at, fov, os.path.join(out_dir, fname))


if __name__ == "__main__":
    main()
