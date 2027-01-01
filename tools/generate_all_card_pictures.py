#!/usr/bin/env python3
"""
tools/generate_all_card_pictures.py

Generates 256x152 RGBA transparent card portraits for all 66 left-out building designs
directly from the game's 3D GLB models, matching Godot's isometric camera orientation,
PBR material colors, directional sun lighting, backface culling, and depth buffering.

Also generates a full 66-card contact sheet for Safar's visual review.
"""

import os
import io
import glob
import math
import time
import struct
import json
from PIL import Image, ImageDraw, ImageFont

CARDS = [
    # Cemeteries (Batch 4) - 6 (rendered from approved clean redo models)
    "cem_01_classic_lawn",
    "cem_02_victorian_garden",
    "cem_03_memorial_park",
    "cem_04_columbarium_wall",
    "cem_05_forest_burial",
    "cem_06_modern_chapel",

    # Civic (Batch 2) - 14
    "l4_16_civic_disaster_shelter",
    "l4_16b_civic_disaster_shelter_v2",
    "l4_17_civic_ambulance_depot",
    "l4_17b_civic_ambulance_depot_v2",
    "l4_21_civic_medical_college",
    "l4_22_civic_science_centre",
    "m1_1_civic_night_shelter",
    "m1_2_civic_mayor_house",
    "m1_3_civic_crematorium",
    "sc36_mayors_residence",
    "sc39_university_campus_hall",
    "sc45_secure_research_facility",
    "sc46_defence_airbase_radar",
    "science_lab",

    # Landmarks & Wonders (Batch 3) - 15
    "l4_23_civic_planetarium",
    "l4_48_wonder_grand_railway_terminus",
    "m1_4_civic_visitor_centre",
    "m1_6_future_sky_tether",
    "m1_7_future_mind_campus",
    "sc1_harbor_lighthouse",
    "sc40_orbital_spaceport_center",
    "sc44_correctional_facility",
    "sc49_emerald_dome_capitol",
    "sc53_planetarium_observatory",
    "sc54_grand_civic_aquarium",
    "sc55_grand_civic_aquarium",
    "sc56_science_planetarium",
    "sc5_passenger_ferry_terminal",
    "sc7_multi_story_parking_garage",

    # Transit (Batch 5) - 18
    "l5_14_bus_depot_ev_charging",
    "l5_14_bus_depot_heritage_garage",
    "l5_14_bus_depot_vaulted_hub",
    "l5_15_tram_depot_heritage_shed",
    "l5_15_tram_depot_modern_glass",
    "l5_15_tram_depot_vaulted_barn",
    "l5_28_airport_terminal_wing",
    "l5_29_runway_arch_hangar",
    "l5_30_helipad_curved_pad",
    "r15_station_step1_halt_redo",
    "r15_station_step2_commuter_redo",
    "r15_station_step3_central_redo",
    "r15_station_step4_grand_redo",
    "sc33_elevated_metro_station",
    "sc60_gondola_terminal",
    "sc70_cable_car_gondola_terminal",
    "sc8_regional_airport_terminal",
    "x25_l5_18_station_v2_curved",

    # Additional Batch 4 - 4
    "sc48_intercity_coach_terminal",
    "v15_cemetery_coastal_chapel",
    "v15_cemetery_garden_meadow",
    "v15_cemetery_memorial_columbarium",

    # Utilities (Batch 1) - 9
    "sc41_grid_battery_storage_yard",
    "sc51_hazardous_waste_depot",
    "sc52_hydroponic_glasshouse_farm",
    "sw_03_sewage_works",
    "sw_05_stormwater_station",
    "sw_06_underground_reservoir",
    "utility_substation",
    "utility_substation_v2",
    "x6_hydro_dam",
]


def resolve_model_path(card_name: str) -> str:
    """Finds the authoritative near.glb model file for a card name."""
    if card_name.startswith("cem_0"):
        num = card_name.split("_")[1]
        matches = glob.glob(f"assets/models/owner/parks/cem_{num}*_redo_near.glb")
        if matches:
            return matches[0]
    matches = glob.glob(f"assets/models/**/{card_name}*_near.glb", recursive=True)
    if not matches:
        matches = glob.glob(f"assets/models/**/{card_name}*.glb", recursive=True)
    if matches:
        return matches[0]
    raise FileNotFoundError(f"No GLB model found for card: {card_name}")


def parse_glb(path: str):
    """Parses a GLB binary container and extracts JSON header and BIN buffer."""
    with open(path, "rb") as f:
        data = f.read()
    magic, ver, length = struct.unpack_from("<4sII", data, 0)
    assert magic == b"glTF", f"Invalid magic in {path}"
    pos = 12
    json_data = None
    bin_data = None
    while pos < length:
        chunk_len, chunk_type = struct.unpack_from("<II", data, pos)
        if chunk_type == 0x4E4F534A:
            json_data = json.loads(data[pos + 8 : pos + 8 + chunk_len].decode("utf-8"))
        elif chunk_type == 0x004E4942:
            bin_data = data[pos + 8 : pos + 8 + chunk_len]
        pos += 8 + chunk_len
    return json_data, bin_data


def extract_materials(json_data, bin_data):
    """Extracts RGB diffuse base colors from materials and embedded textures."""
    mat_colors = []
    for mat in json_data.get("materials", []):
        pbr = mat.get("pbrMetallicRoughness", {})
        base_factor = pbr.get("baseColorFactor", [1.0, 1.0, 1.0, 1.0])
        col = [int(c * 255) for c in base_factor[:3]]
        tex_info = pbr.get("baseColorTexture")
        if tex_info is not None and "textures" in json_data and "images" in json_data:
            tex_idx = tex_info.get("index", 0)
            img_idx = json_data["textures"][tex_idx].get("source", 0)
            img_def = json_data["images"][img_idx]
            bv_idx = img_def.get("bufferView")
            if bv_idx is not None:
                bv = json_data["bufferViews"][bv_idx]
                offset = bv.get("byteOffset", 0)
                img_bytes = bin_data[offset : offset + bv["byteLength"]]
                try:
                    tex = Image.open(io.BytesIO(img_bytes)).convert("RGB")
                    stat = tex.resize((1, 1)).getpixel((0, 0))
                    col = [
                        int(stat[0] * base_factor[0]),
                        int(stat[1] * base_factor[1]),
                        int(stat[2] * base_factor[2]),
                    ]
                except Exception:
                    pass
        mat_colors.append(tuple(col))
    return mat_colors


def read_accessor_data(json_data, bin_data, acc_idx):
    """Reads typed buffer data from an accessor."""
    acc = json_data["accessors"][acc_idx]
    bv = json_data["bufferViews"][acc["bufferView"]]
    offset = bv.get("byteOffset", 0) + acc.get("byteOffset", 0)
    count = acc["count"]
    ctype = acc["componentType"]
    atype = acc["type"]
    comp_size = {5120: 1, 5121: 1, 5122: 2, 5123: 2, 5125: 4, 5126: 4}[ctype]
    comp_count = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[atype]
    fmt = {5120: "b", 5121: "B", 5122: "h", 5123: "H", 5125: "I", 5126: "f"}[ctype]
    stride = bv.get("byteStride", comp_size * comp_count)
    res = []
    unpack_fmt = "<" + fmt * comp_count
    for i in range(count):
        pos = offset + i * stride
        val = struct.unpack_from(unpack_fmt, bin_data, pos)
        res.append(val if comp_count > 1 else val[0])
    return res


def render_glb_card(glb_path: str, out_path: str, W: int = 512, H: int = 304):
    """
    Renders a GLB model to a 256x152 RGBA transparent PNG image.
    Uses Godot's exact isometric camera angles (-32 deg pitch, 35 deg yaw),
    directional sun lighting, backface culling, and z-buffer rasterization.
    """
    json_data, bin_data = parse_glb(glb_path)
    mat_colors = extract_materials(json_data, bin_data)

    triangles = []
    for mesh in json_data.get("meshes", []):
        for prim in mesh.get("primitives", []):
            mat_id = prim.get("material", 0)
            col = mat_colors[mat_id] if mat_id < len(mat_colors) else (200, 200, 200)
            pos_idx = prim["attributes"]["POSITION"]
            positions = read_accessor_data(json_data, bin_data, pos_idx)
            if "indices" in prim:
                indices = read_accessor_data(json_data, bin_data, prim["indices"])
                for i in range(0, len(indices), 3):
                    triangles.append(
                        (
                            positions[indices[i]],
                            positions[indices[i + 1]],
                            positions[indices[i + 2]],
                            col,
                        )
                    )
            else:
                for i in range(0, len(positions), 3):
                    triangles.append(
                        (positions[i], positions[i + 1], positions[i + 2], col)
                    )

    # Camera transformation: Godot Basis.from_euler(Vector3(deg_to_rad(-32), deg_to_rad(35), 0))
    rx = math.radians(-32.0)
    ry = math.radians(35.0)
    cx, sx = math.cos(rx), math.sin(rx)
    cy, sy = math.cos(ry), math.sin(ry)

    def world_to_cam(v):
        x, y, z = v
        cx_cam = cy * x - sy * z
        cy_cam = sy * sx * x + cx * y + cy * sx * z
        cz_cam = sy * cx * x - sx * y + cy * cx * z
        return cx_cam, cy_cam, cz_cam

    transformed = []
    min_x, max_x = 1e9, -1e9
    min_y, max_y = 1e9, -1e9
    for p0, p1, p2, col in triangles:
        tp0 = world_to_cam(p0)
        tp1 = world_to_cam(p1)
        tp2 = world_to_cam(p2)
        for tp in (tp0, tp1, tp2):
            min_x = min(min_x, tp[0])
            max_x = max(max_x, tp[0])
            min_y = min(min_y, tp[1])
            max_y = max(max_y, tp[1])
        transformed.append((tp0, tp1, tp2, col))

    span_x = max(max_x - min_x, 1e-4)
    span_y = max(max_y - min_y, 1e-4)
    margin_x = W * 0.08
    margin_y = H * 0.08
    scale = min((W - 2 * margin_x) / span_x, (H - 2 * margin_y) / span_y)
    mid_x = (min_x + max_x) * 0.5
    mid_y = (min_y + max_y) * 0.5

    # Light direction in camera space (sun from top-front-left)
    lx, ly, lz = -0.30, 0.70, 0.65
    ll = math.sqrt(lx * lx + ly * ly + lz * lz)
    lx, ly, lz = lx / ll, ly / ll, lz / ll

    zbuf = [-1e9] * (W * H)
    pix = bytearray(W * H * 4)

    for tp0, tp1, tp2, col in transformed:
        # Camera space triangle normal
        v10 = (tp1[0] - tp0[0], tp1[1] - tp0[1], tp1[2] - tp0[2])
        v20 = (tp2[0] - tp0[0], tp2[1] - tp0[1], tp2[2] - tp0[2])
        nx = v10[1] * v20[2] - v10[2] * v20[1]
        ny = v10[2] * v20[0] - v10[0] * v20[2]
        nz = v10[0] * v20[1] - v10[1] * v20[0]

        # Backface culling: nz must be > 0 (front-facing towards camera)
        if nz <= 0:
            continue

        nl = math.sqrt(nx * nx + ny * ny + nz * nz)
        if nl < 1e-6:
            continue
        nx, ny, nz = nx / nl, ny / nl, nz / nl

        # Screen coordinates (Y points down)
        s0 = (
            W * 0.5 + (tp0[0] - mid_x) * scale,
            H * 0.5 - (tp0[1] - mid_y) * scale,
            tp0[2],
        )
        s1 = (
            W * 0.5 + (tp1[0] - mid_x) * scale,
            H * 0.5 - (tp1[1] - mid_y) * scale,
            tp1[2],
        )
        s2 = (
            W * 0.5 + (tp2[0] - mid_x) * scale,
            H * 0.5 - (tp2[1] - mid_y) * scale,
            tp2[2],
        )

        dot = max(0.0, nx * lx + ny * ly + nz * lz)
        light = 0.52 + 0.48 * dot
        cr = int(min(255, col[0] * light))
        cg = int(min(255, col[1] * light))
        cb = int(min(255, col[2] * light))

        bx0 = max(0, int(math.floor(min(s0[0], s1[0], s2[0]))))
        bx1 = min(W - 1, int(math.ceil(max(s0[0], s1[0], s2[0]))))
        by0 = max(0, int(math.floor(min(s0[1], s1[1], s2[1]))))
        by1 = min(H - 1, int(math.ceil(max(s0[1], s1[1], s2[1]))))
        if bx0 > bx1 or by0 > by1:
            continue

        denom = (s1[0] - s0[0]) * (s2[1] - s0[1]) - (s1[1] - s0[1]) * (s2[0] - s0[0])
        if abs(denom) < 1e-6:
            continue
        inv_denom = 1.0 / denom

        for y in range(by0, by1 + 1):
            py = y + 0.5
            row_offset = y * W
            for x in range(bx0, bx1 + 1):
                px = x + 0.5
                e0 = (s2[0] - s1[0]) * (py - s1[1]) - (s2[1] - s1[1]) * (px - s1[0])
                e1 = (s0[0] - s2[0]) * (py - s2[1]) - (s0[1] - s2[1]) * (px - s2[0])
                e2 = (s1[0] - s0[0]) * (py - s0[1]) - (s1[1] - s0[1]) * (px - s0[0])

                if (denom < 0 and e0 <= 0 and e1 <= 0 and e2 <= 0) or (
                    denom > 0 and e0 >= 0 and e1 >= 0 and e2 >= 0
                ):
                    w0 = e0 * inv_denom
                    w1 = e1 * inv_denom
                    w2 = e2 * inv_denom
                    z = w0 * s0[2] + w1 * s1[2] + w2 * s2[2]
                    idx = row_offset + x
                    if z > zbuf[idx]:
                        zbuf[idx] = z
                        pidx = idx * 4
                        pix[pidx] = cr
                        pix[pidx + 1] = cg
                        pix[pidx + 2] = cb
                        pix[pidx + 3] = 255

    img = Image.frombytes("RGBA", (W, H), bytes(pix))
    final = img.resize((256, 152), Image.Resampling.LANCZOS)
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    final.save(out_path)


def generate_all_cards():
    """Renders all 66 cards into assets/cards/ and builds the contact sheet."""
    start_time = time.time()
    print(f"Starting generation of {len(CARDS)} cards...")
    rendered_cards = []

    for i, card_name in enumerate(CARDS):
        t0 = time.time()
        glb_path = resolve_model_path(card_name)
        out_png = f"assets/cards/{card_name}.png"
        render_glb_card(glb_path, out_png)
        dt = time.time() - t0
        print(f"[{i+1:02d}/{len(CARDS):02d}] {card_name} -> {out_png} ({dt:.2f}s)")
        rendered_cards.append((card_name, out_png))

    total_time = time.time() - start_time
    print(f"Rendered all {len(CARDS)} cards in {total_time:.2f}s.")

    # Build Contact Sheet: 6 columns x 11 rows = 66 cards
    cols = 6
    rows = (len(CARDS) + cols - 1) // cols
    card_w, card_h = 256, 152
    cell_pad_x = 20
    cell_pad_y = 36  # extra vertical room for card label
    cell_w = card_w + cell_pad_x
    cell_h = card_h + cell_pad_y
    margin = 30

    sheet_w = cols * cell_w + margin * 2
    sheet_h = rows * cell_h + margin * 2

    # Clean dark background for contact sheet
    sheet = Image.new("RGBA", (sheet_w, sheet_h), (24, 28, 36, 255))
    draw = ImageDraw.Draw(sheet)

    font = ImageFont.load_default()

    for idx, (name, path) in enumerate(rendered_cards):
        col_idx = idx % cols
        row_idx = idx // cols
        x = margin + col_idx * cell_w + cell_pad_x // 2
        y = margin + row_idx * cell_h + 8

        # Draw subtle card slot border
        draw.rectangle(
            [x - 2, y - 2, x + card_w + 1, y + card_h + 1],
            outline=(60, 68, 84, 255),
            fill=(18, 22, 28, 255),
        )

        card_img = Image.open(path).convert("RGBA")
        sheet.alpha_composite(card_img, (x, y))

        # Text label below card
        label = name
        if len(label) > 34:
            label = label[:32] + ".."
        draw.text(
            (x + 4, y + card_h + 6),
            label,
            fill=(200, 210, 225, 255),
            font=font,
        )

    # Save contact sheets
    sheet_path = "docs/captures/all_new_cards_contact_sheet.png"
    sample_path = "docs/captures/cards_preview_sample.png"
    sheet.save(sheet_path)
    sheet.save(sample_path)
    print(f"Saved contact sheet to {sheet_path} and {sample_path} ({sheet_w}x{sheet_h})")


if __name__ == "__main__":
    generate_all_cards()
