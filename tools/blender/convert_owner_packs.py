#!/usr/bin/env python3
"""
Blender headless script: convert owner's custom 3D packs from C:/Users/admin/Downloads/3D
into clean Godot-ready .glb files under assets/models/owner_packs/<pack_name>/.
"""

import bpy
import os
import sys
import bmesh
from mathutils import Vector

# ---------------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------------
SRC_ROOT = r"C:/Users/admin/Downloads/3D"
DST_ROOT = os.path.join(os.getcwd(), "assets", "models", "owner_packs")

CLOSE_TRIS_MAX = 5000      # close/L0 models
LANDMARK_TRIS_MAX = 8000   # landmark buildings
MID_LOD_TRIS_MAX = 1200    # cheap mid LOD
MAX_TEXTURE_DIM = 1024     # px

PACKS = {
    "buildings": {
        "src": "Buildings",
        "models": [
            ("Building-Small.obj", "small_commercial", False),
            ("Building-Big-01.obj", "large_commercial", False),
            ("Building-Medium-02.obj", "medium_commercial", False),
            ("Skyscraper-01.obj", "skyscraper", True),
        ],
    },
    "gledista_triacanthos": {
        "src": "Gledista_Triacanthos_OBJ",
        "models": [
            ("Gledista_Triacanthos.obj", "honey_locust", False),
        ],
    },
    "cultural_center": {
        "src": "CULTURAL+CENTER",
        "models": [
            ("CULTURAL CENTER/3D A.H.O.3ds", "cultural_center", True),
        ],
    },
    "fuel_tank_4_x": {
        "src": "_Fuel_Tank_4-X_+_pipe/_Fuel_Tank_4-X_+_pipe",
        "models": [
            ("_Fuel_Tank_4-X_+_pipe.obj", "fuel_tank", False),
        ],
    },
    "dried_vegetation": {
        "src": "Dried+obj+mtl",
        "models": [
            ("dried vegetation.obj", "dried_plant", False),
        ],
    },
    "sci_fi_blocks": {
        "src": "sci-fi_blocks_",
        "models": [
            ("sci-fi_blocks.obj", "scifi_blocks", False),
        ],
    },
}

TEXTURE_PACKS = {
    "gledista_triacanthos": "Gledista_Triacanthos_OBJ/maps",
    "fuel_tank_4_x": "_Fuel_Tank_4-X_+_pipe/_Fuel_Tank_4-X_+_pipe",
    "dried_vegetation": "Dried+obj+mtl/Textures",
}


def clear_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for mesh in bpy.data.meshes:
        bpy.data.meshes.remove(mesh)
    for mat in bpy.data.materials:
        bpy.data.materials.remove(mat)
    for img in bpy.data.images:
        bpy.data.images.remove(img)


def count_tris(obj):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    n = len(bm.faces)
    bm.free()
    return n


def import_file(filepath):
    ext = os.path.splitext(filepath)[1].lower()
    before = set(bpy.data.objects.keys())
    if ext == ".obj":
        bpy.ops.wm.obj_import(filepath=filepath)
    elif ext == ".3ds":
        print(f"    NOTE: .3ds import not available in Blender 4.2, skipping {filepath}")
        return []
    elif ext == ".dae":
        bpy.ops.wm.collada_import(filepath=filepath)
    elif ext == ".fbx":
        bpy.ops.import_scene.fbx(filepath=filepath)
    after = set(bpy.data.objects.keys())
    return [bpy.data.objects[n] for n in after - before]


def get_all_meshes(objects):
    meshes = []
    for obj in objects:
        if obj.type == "MESH":
            meshes.append(obj)
        for child in obj.children:
            meshes.extend(get_all_meshes([child]))
    return meshes


def join_meshes(meshes):
    if len(meshes) == 1:
        return meshes[0]
    bpy.ops.object.select_all(action="DESELECT")
    for m in meshes:
        m.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.join()
    return bpy.context.active_object


def maxf(a, b):
    return a if a > b else b


def minf(a, b):
    return a if a < b else b


def decimate_to_target(obj, target_tris, max_iterations=50):
    """Iteratively decimate to get at or under target_tris."""
    cur = count_tris(obj)
    if cur <= target_tris:
        return cur

    for i in range(max_iterations):
        if cur <= target_tris:
            break
        # Be more aggressive: aim for 70% of the remaining gap each iteration
        ratio = (target_tris / cur) * 0.7
        ratio = minf(maxf(ratio, 0.005), 0.95)
        mod = obj.modifiers.new(name=f"Decimate_{i}", type="DECIMATE")
        mod.decimate_type = "COLLAPSE"
        mod.ratio = ratio
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=mod.name)
        cur = count_tris(obj)
    return cur


def center_pivot_bottom(obj):
    depsgraph = bpy.context.evaluated_depsgraph_get()
    eval_obj = obj.evaluated_get(depsgraph)
    mesh = eval_obj.to_mesh()
    verts = [Vector(v.co) for v in mesh.vertices]
    eval_obj.to_mesh_clear()
    if not verts:
        return
    min_y = min(v.y for v in verts)
    center_x = (max(v.x for v in verts) + min(v.x for v in verts)) / 2
    center_z = (max(v.z for v in verts) + min(v.z for v in verts)) / 2
    offset = Vector((-center_x, -min_y, -center_z))
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    for v in bm.verts:
        v.co += offset
    bm.to_mesh(obj.data)
    bm.free()
    obj.location += -offset


def normalize_scale(obj, target_height_m=20.0):
    depsgraph = bpy.context.evaluated_depsgraph_get()
    eval_obj = obj.evaluated_get(depsgraph)
    mesh = eval_obj.to_mesh()
    verts = [Vector(v.co) for v in mesh.vertices]
    eval_obj.to_mesh_clear()
    if not verts:
        return
    min_y = min(v.y for v in verts)
    max_y = max(v.y for v in verts)
    height = max_y - min_y
    if height == 0:
        return
    scale_factor = target_height_m / height
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    for v in bm.verts:
        v.co *= scale_factor
    bm.to_mesh(obj.data)
    bm.free()
    obj.scale = Vector((1.0, 1.0, 1.0))


def export_glb(obj, filepath):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    os.makedirs(os.path.dirname(filepath), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=filepath,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_materials="EXPORT",
    )


def process_texture(src_path, dst_dir, max_dim=MAX_TEXTURE_DIM):
    import shutil
    os.makedirs(dst_dir, exist_ok=True)
    dst_path = os.path.join(dst_dir, os.path.basename(src_path))
    try:
        shutil.copy2(src_path, dst_path)
        return os.path.getsize(dst_path)
    except Exception as e:
        print(f"    WARNING: texture {src_path}: {e}")
        return 0


def process_pack(pack_name, pack_info):
    src_folder = os.path.join(SRC_ROOT, pack_info["src"])
    if not os.path.isdir(src_folder):
        print(f"SKIP: {pack_name} - not found: {src_folder}")
        return 0

    print(f"\n=== Pack: {pack_name} ===")
    dst_pack_dir = os.path.join(DST_ROOT, pack_name)
    os.makedirs(dst_pack_dir, exist_ok=True)
    pack_total = 0

    for src_filename, dst_base, is_landmark in pack_info["models"]:
        src_path = os.path.join(src_folder, src_filename)
        if not os.path.exists(src_path):
            print(f"  SKIP: {src_filename} - not found")
            continue

        print(f"  Processing: {src_filename} (landmark={is_landmark})")
        tris_target = LANDMARK_TRIS_MAX if is_landmark else CLOSE_TRIS_MAX

        # --- Full model ---
        clear_scene()
        objects = import_file(src_path)
        meshes = get_all_meshes(objects)
        if not meshes:
            print(f"    No meshes found")
            continue
        main_obj = join_meshes(meshes)
        original_tris = count_tris(main_obj)
        print(f"    Original tris: {original_tris}")
        full_tris = decimate_to_target(main_obj, tris_target)
        print(f"    Full tris: {full_tris} (target <= {tris_target})")
        center_pivot_bottom(main_obj)
        normalize_scale(main_obj, 20.0)
        dst_glb = os.path.join(dst_pack_dir, f"{dst_base}.glb")
        export_glb(main_obj, dst_glb)
        full_size = os.path.getsize(dst_glb)
        pack_total += full_size
        print(f"    Exported: {dst_glb} ({full_size/1024:.1f} KB)")

        # --- Mid LOD ---
        clear_scene()
        objects2 = import_file(src_path)
        meshes2 = get_all_meshes(objects2)
        mid_obj = join_meshes(meshes2)
        mid_tris = decimate_to_target(mid_obj, MID_LOD_TRIS_MAX)
        print(f"    Mid LOD tris: {mid_tris} (target <= {MID_LOD_TRIS_MAX})")
        center_pivot_bottom(mid_obj)
        normalize_scale(mid_obj, 20.0)
        dst_mid = os.path.join(dst_pack_dir, f"{dst_base}_mid.glb")
        export_glb(mid_obj, dst_mid)
        mid_size = os.path.getsize(dst_mid)
        pack_total += mid_size
        print(f"    Exported mid: {dst_mid} ({mid_size/1024:.1f} KB)")

    # --- Textures ---
    if pack_name in TEXTURE_PACKS:
        tex_src = os.path.join(SRC_ROOT, TEXTURE_PACKS[pack_name])
        if os.path.isdir(tex_src):
            tex_dst = os.path.join(dst_pack_dir, "textures")
            print(f"  Copying textures from {TEXTURE_PACKS[pack_name]}")
            for f in sorted(os.listdir(tex_src)):
                fpath = os.path.join(tex_src, f)
                if os.path.isfile(fpath) and f.lower().endswith((".jpg", ".jpeg", ".png")):
                    sz = process_texture(fpath, tex_dst)
                    pack_total += sz
                    print(f"    Texture: {f} ({sz/1024:.1f} KB)")

    print(f"  Pack total: {pack_total/(1024*1024):.2f} MB")
    return pack_total


def main():
    print("=== Blender Owner Packs Conversion ===")
    print(f"Source root: {SRC_ROOT}")
    print(f"Destination root: {DST_ROOT}")
    total_size = 0
    for pack_name, pack_info in PACKS.items():
        total_size += process_pack(pack_name, pack_info)
    print(f"\n=== TOTAL ADDED SIZE: {total_size/(1024*1024):.2f} MB ===")
    print("Done!")


main()