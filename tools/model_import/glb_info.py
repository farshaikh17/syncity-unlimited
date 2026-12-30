"""Reads what a game model needs to know from a .glb file without Godot: size in metres and triangle count."""
import json
import os
import struct


class GlbError(Exception):
    pass


def read_glb(path):
    """Returns {"size": (x, y, z) metres, "triangles": int}. Raises GlbError with a plain-English reason."""
    try:
        with open(path, "rb") as f:
            head = f.read(12)
            if len(head) < 12 or head[:4] != b"glTF":
                raise GlbError("it is not a real .glb file (wrong header; maybe an empty or cut-off download)")
            _, version, total = struct.unpack("<4sII", head)
            if version != 2 or total != os.fstat(f.fileno()).st_size:
                raise GlbError("GLB version or declared length is invalid (possibly truncated)")
            chunk = f.read(8)
            if len(chunk) < 8:
                raise GlbError("the file is cut off")
            length, kind = struct.unpack("<II", chunk)
            if kind != 0x4E4F534A:
                raise GlbError("it has no scene description")
            raw = f.read(length)
            if len(raw) < length:
                raise GlbError("the file is cut off")
    except OSError as err:
        raise GlbError("the file cannot be read (%s)" % err)
    try:
        doc = json.loads(raw)
    except ValueError:
        raise GlbError("its scene description is damaged")
    if not isinstance(doc, dict):
        raise GlbError("its scene description is not an object")
    meshes = doc.get("meshes", [])
    accessors = doc.get("accessors", [])
    if not meshes:
        raise GlbError("it holds no mesh (an empty model)")
    nodes = doc.get("nodes", [])
    tris = 0
    lo = [1e30] * 3
    hi = [-1e30] * 3

    def mesh_box(mesh_index, scale):
        nonlocal tris
        for prim in meshes[mesh_index].get("primitives", []):
            pos = prim.get("attributes", {}).get("POSITION")
            if pos is None or pos >= len(accessors):
                continue
            acc = accessors[pos]
            mn, mx = acc.get("min"), acc.get("max")
            if mn and mx:
                for i in range(3):
                    lo[i] = min(lo[i], mn[i] * scale[i])
                    hi[i] = max(hi[i], mx[i] * scale[i])
            idx = prim.get("indices")
            count = accessors[idx]["count"] if idx is not None and idx < len(accessors) else acc.get("count", 0)
            tris += count // 3

    # Only plain scales are applied (the usual case for a model exported in metres); positions of nodes do not change a size much.
    scene_nodes = set()
    for sc in doc.get("scenes", []):
        scene_nodes.update(sc.get("nodes", []))

    def walk(n, scale):
        node = nodes[n]
        s = node.get("scale", [1, 1, 1])
        sc2 = [scale[i] * abs(s[i]) for i in range(3)]
        if "mesh" in node:
            mesh_box(node["mesh"], sc2)
        for c in node.get("children", []):
            walk(c, sc2)

    if scene_nodes:
        for n in scene_nodes:
            walk(n, [1, 1, 1])
    else:
        for i in range(len(meshes)):
            mesh_box(i, [1, 1, 1])
    if lo[0] > hi[0]:
        raise GlbError("its size cannot be read")
    size = (hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2])
    return {"size": size, "triangles": tris}
