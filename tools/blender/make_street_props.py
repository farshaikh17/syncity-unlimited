"""Build original CC0 street furniture. Run with Blender's background Python."""
import math
from pathlib import Path

import bpy
from mathutils import Vector

OUT = Path(__file__).resolve().parents[2] / "assets" / "models" / "street_props"


def material(name, hex_color, roughness, metallic=0.0, alpha=1.0):
    def linear(channel):
        return channel / 12.92 if channel <= 0.04045 else ((channel + 0.055) / 1.055) ** 2.4

    rgba = tuple(linear(int(hex_color[i:i + 2], 16) / 255) for i in (0, 2, 4)) + (alpha,)
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = rgba
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    for key, value in {
        "Base Color": rgba, "Roughness": roughness, "Metallic": metallic, "Alpha": alpha,
    }.items():
        shader.inputs[key].default_value = value
    if alpha < 1.0:
        mat.surface_render_method = "BLENDED"
    return mat


def finish(obj, name, mat, bevel=0.0):
    obj.name = name
    obj.data.materials.append(mat)
    if bevel:
        modifier = obj.modifiers.new("Fabricated edges", "BEVEL")
        modifier.width = bevel
        modifier.segments = 1
        bpy.ops.object.modifier_apply(modifier=modifier.name)
    return obj


def box(name, center, size, mat, bevel=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=center)
    obj = bpy.context.object
    obj.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish(obj, name, mat, bevel)


def tube(name, start, end, radius, mat, tip=None, sides=12):
    start, end = Vector(start), Vector(end)
    axis = end - start
    bpy.ops.mesh.primitive_cone_add(
        vertices=sides, radius1=radius, radius2=radius if tip is None else tip,
        depth=axis.length, location=(start + end) / 2,
    )
    obj = bpy.context.object
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = axis.to_track_quat("Z", "Y")
    for face in obj.data.polygons:
        face.use_smooth = len(face.vertices) == 4
    return finish(obj, name, mat)


def prism(name, outline, y_front, y_back, mat):
    """Extrude a counterclockwise outline in X/Z, facing the street at -Y."""
    front = [(x, y_front, z) for x, z in outline]
    back = [(x, y_back, z) for x, z in outline]
    n = len(outline)
    walls = [((i + 1) % n, i, i + n, (i + 1) % n + n) for i in range(n)]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(front + back, [], [tuple(range(n)), tuple(reversed(range(n, 2 * n))), *walls])
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    return obj


def bench(m):
    for x in (-0.68, 0.68):
        box("Anchor shoe", (x, 0.00, 0.018), (0.12, 0.49, 0.036), m["iron"], .009)
        tube("Raked rear support", (x, .15, .035), (x, .25, .87), .028, m["iron"], sides=8)
        tube("Front support", (x, -.17, .035), (x, -.15, .44), .026, m["iron"], sides=8)
        box("Seat bracket", (x, .01, .42), (.07, .47, .06), m["iron"])
        tube("Arm underside", (x, .22, .62), (x, -.15, .62), .022, m["iron"], sides=8)
        tube("Arm rise", (x, -.15, .43), (x, -.15, .62), .022, m["iron"], sides=8)
    for i in range(4):
        box("Seat slat", (0, -.19 + i * .115, .465), (1.82, .096, .038), m["wood"][i % 3], .012)
    for i in range(3):
        slat = box("Back slat", (0, .19 + i * .022, .605 + i * .113),
                   (1.82, .035, .094), m["wood"][(i + 1) % 3], .009)
        slat.rotation_euler.x = math.radians(-11)


def lamp(m):
    box("Foot plate", (0, 0, .035), (.33, .33, .07), m["iron"], .012)
    tube("Base collar", (0, 0, .055), (0, 0, .33), .11, m["iron"], .084)
    tube("Tapered pole", (0, 0, .29), (0, 0, 4.87), .076, m["steel"], .036)
    box("Service hatch", (0, -.078, .66), (.078, .012, .26), m["iron"], .006)
    for a, b in [((0, 0, 4.84), (0, -.20, 5.08)), ((0, -.19, 5.07), (0, -.42, 5.17)),
                 ((0, -.41, 5.17), (0, -.85, 5.17))]:
        tube("Sweep arm", a, b, .038, m["steel"], sides=10)
    box("Luminaire housing", (0, -1.00, 5.17), (.29, .60, .105), m["iron"], .043)
    box("Recessed diffuser", (0, -1.05, 5.111), (.19, .36, .022), m["milk"], .007)


def bus_stop(m):
    for x in (-1.44, 1.44):
        for y in (-.51, .48):
            box("Post foot", (x, y, .025), (.18, .18, .05), m["steel"], .008)
            box("Shelter upright", (x, y, 1.24), (.069, .069, 2.48), m["iron"], .008)
        box("Side glazing", (x, .02, 1.27), (.018, .91, 1.97), m["glass"])
        box("Side glazing rail", (x, .01, .68), (.058, .96, .045), m["steel"])
    for x in (-.72, .72):
        box("Rear glazing", (x, .48, 1.27), (1.37, .018, 1.97), m["glass"])
        box("Glazing visibility band", (x, .469, 1.40), (1.34, .002, .040), m["milk"])
    box("Center glazing post", (0, .48, 1.24), (.052, .055, 2.48), m["iron"])
    box("Roof fascia", (0, -.01, 2.46), (3.12, 1.28, .10), m["iron"], .021)
    box("Roof cap", (0, -.01, 2.52), (3.16, 1.30, .038), m["steel"], .012)
    box("Rear lower rail", (0, .48, .28), (2.88, .059, .059), m["iron"])
    for x in (-.95, 0, .95):
        box("Seat support", (x, .28, .23), (.065, .23, .46), m["iron"], .008)
    for i in range(3):
        box("Shelter seat slat", (0, .18 + i * .102, .47), (2.37, .082, .040), m["wood"][1], .009)
    box("Timetable case", (-1.17, .449, 1.65), (.36, .042, .49), m["iron"], .012)
    box("Timetable panel", (-1.17, .424, 1.65), (.31, .008, .44), m["milk"])
    for z in (1.77, 1.71, 1.65, 1.59, 1.53):
        box("Timetable rule", (-1.17, .419, z), (.24, .003, .012), m["iron"])


def bin_prop(m):
    tube("Mounting foot", (0, 0, 0), (0, 0, .055), .24, m["iron"])
    tube("Tapered body", (0, 0, .05), (0, 0, .71), .21, m["green"], .255, 16)
    tube("Rim", (0, 0, .70), (0, 0, .76), .267, m["iron"], sides=16)
    for i in range(12):
        angle = math.tau * i / 12
        x, y = math.cos(angle), math.sin(angle)
        tube("Vertical reinforcement", (.211 * x, .211 * y, .10), (.25 * x, .25 * y, .69),
             .009, m["green"], sides=6)
    for x in (-.19, .19):
        box("Hood side", (x, 0, .82), (.086, .32, .16), m["green"], .018)
    box("Hood", (0, .015, .923), (.48, .43, .062), m["green"], .023)
    box("Recessed slot back", (0, .11, .815), (.31, .033, .15), m["iron"])
    box("Slot sill", (0, -.105, .767), (.33, .21, .022), m["steel"], .007)


def light(m):
    box("Signal footing", (0, 0, .033), (.32, .32, .066), m["steel"], .012)
    tube("Signal pole", (0, 0, .065), (0, 0, 3.58), .084, m["steel"], .060)
    box("Rear mounting rail", (0, -.11, 3.02), (.14, .20, .63), m["iron"], .013)
    box("Signal cabinet", (0, -.245, 3.04), (.31, .19, .91), m["iron"], .028)
    for z, lens in zip((3.33, 3.04, 2.75), m["signals"]):
        tube("Lens seal", (0, -.335, z), (0, -.366, z), .106, m["iron"], sides=16)
        tube("Signal lens", (0, -.363, z), (0, -.378, z), .086, lens, sides=16)
        # A curved half-cylinder shades the top of the lens but leaves it visible below.
        arc = [(math.cos(math.pi * i / 8), math.sin(math.pi * i / 8)) for i in range(9)]
        outline = [(x * .119, z + dz * .119) for x, dz in arc]
        outline += [(x * .098, z + dz * .098) for x, dz in reversed(arc)]
        prism("Lens visor", outline, -.51, -.34, m["iron"])


def sign(m):
    tube("Galvanised signpost", (0, 0, 0), (0, 0, 2.68), .039, m["steel"], sides=10)
    box("Rear mounting bracket", (0, -.052, 2.37), (.27, .040, .14), m["steel"], .011)
    box("Folded aluminium blank", (0, -.078, 2.37), (.84, .045, .47), m["steel"], .023)
    box("Reflective blue face", (0, -.103, 2.37), (.790, .006, .420), m["blue"], .014)
    arrow = [(-.25, 2.325), (.04, 2.325), (.04, 2.245), (.26, 2.37),
             (.04, 2.495), (.04, 2.415), (-.25, 2.415)]
    prism("Directional arrow", arrow, -.109, -.106, m["milk"])


def batch_materials(mesh, opaque, glass):
    """Keep opaque parts in one surface while letting shelter glass blend."""
    source = list(mesh.materials)
    colors = mesh.color_attributes.new(name="Prop colors", type="BYTE_COLOR", domain="CORNER")
    mesh.color_attributes.active_color = colors
    glazed_faces = []
    for face in mesh.polygons:
        original = source[face.material_index]
        tint = original.diffuse_color
        if original == glass:
            glazed_faces.append(face.index)
            # Blender exports the active color layer for the glass as well.
            # White leaves its material color and alpha unchanged in glTF.
            tint = (1.0, 1.0, 1.0, 1.0)
        for corner in face.loop_indices:
            colors.data[corner].color = tint

    mesh.materials.clear()
    mesh.materials.append(opaque)
    if glazed_faces:
        mesh.materials.append(glass)
        for index in glazed_faces:
            mesh.polygons[index].material_index = 1


def export(name, builder, materials, opaque):
    builder(materials)
    bpy.ops.object.select_all(action="SELECT")
    bpy.context.view_layer.objects.active = next(iter(bpy.context.selected_objects))
    bpy.ops.object.join()
    obj = bpy.context.object
    obj.name = name
    obj.data.name = name
    batch_materials(obj.data, opaque, materials["glass"])
    bpy.context.scene.cursor.location = (0, 0, 0)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    obj.data.calc_loop_triangles()
    print(f"{name}: {len(obj.data.loop_triangles)} triangles")
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"{name}.glb"), export_format="GLB", use_selection=True)
    bpy.data.objects.remove(obj, do_unlink=True)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = "METRIC"
    OUT.mkdir(parents=True, exist_ok=True)
    mats = {
        "iron": material("Graphite powder coat", "3D4344", .75, .18),
        "steel": material("Weathered galvanised steel", "7E8584", .48, .55),
        "wood": [material(f"Oiled hardwood {i + 1}", color, .76)
                 for i, color in enumerate(("76533D", "846149", "775841"))],
        "milk": material("Frosted white", "E1DFCC", .44),
        "glass": material("Clear smoked safety glazing", "799396", .15, alpha=.28),
        "green": material("Municipal green powder coat", "4B5C50", .74, .15),
        "blue": material("Matte sign blue", "2C526F", .57),
        "signals": [material(name, color, .34) for name, color in
                    (("Red lens", "A33430"), ("Amber lens", "C58935"), ("Green lens", "397B57"))],
    }
    opaque = material("Street prop vertex colors", "FFFFFF", .64, .15)
    vertex_colors = opaque.node_tree.nodes.new("ShaderNodeVertexColor")
    vertex_colors.layer_name = "Prop colors"
    shader = opaque.node_tree.nodes.get("Principled BSDF")
    opaque.node_tree.links.new(vertex_colors.outputs["Color"], shader.inputs["Base Color"])
    for name, builder in (
        ("park_bench", bench), ("street_lamp", lamp), ("bus_stop", bus_stop),
        ("trash_bin", bin_prop), ("traffic_light", light), ("road_sign", sign),
    ):
        export(name, builder, mats, opaque)


if __name__ == "__main__":
    main()
