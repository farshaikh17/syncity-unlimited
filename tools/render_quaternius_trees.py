#!/usr/bin/env python3
"""
Software 3D renderer and mesh builder for Quaternius-style stylized trees.
Generates clean geometric low-poly tree meshes and renders high-resolution
preview captures (close, lineup, play height, far) under matched lighting.
"""

import math
import os
import sys
from PIL import Image, ImageDraw

WIDTH = 1280
HEIGHT = 720

# Colors in sRGB [0, 1]
BROAD = 1.0
EVERGREEN = 0.5
SOLID = 0.0

SPECIES_COLOR = [
    (0.23, 0.34, 0.15, BROAD),       # 0: Broadleaf oak/maple
    (0.30, 0.40, 0.18, BROAD),       # 1: Broadleaf linden/elm
    (0.35, 0.43, 0.21, BROAD),       # 2: Silver birch
    (0.185, 0.26, 0.14, EVERGREEN),   # 3: Pine conifer
    (0.21, 0.30, 0.15, EVERGREEN),    # 4: Columnar cypress
    (0.34, 0.43, 0.20, BROAD),       # 5: Weeping willow
]

BARK = (0.34, 0.27, 0.20, SOLID)
BIRCH_BARK = (0.82, 0.80, 0.74, SOLID)
PINE_BARK = (0.30, 0.22, 0.16, SOLID)


class Mesh:
    def __init__(self):
        self.vertices = []   # list of (x, y, z)
        self.normals = []    # list of (nx, ny, nz)
        self.colors = []     # list of (r, g, b, a)
        self.triangles = []  # list of (i0, i1, i2)

    def add_tri(self, p0, p1, p2, col, n=None):
        idx = len(self.vertices)
        if n is None:
            # compute face normal
            ax, ay, az = p1[0] - p0[0], p1[1] - p0[1], p1[2] - p0[2]
            bx, by, bz = p2[0] - p0[0], p2[1] - p0[1], p2[2] - p0[2]
            nx = ay * bz - az * by
            ny = az * bx - ax * bz
            nz = ax * by - ay * bx
            mag = math.sqrt(nx * nx + ny * ny + nz * nz)
            if mag > 1e-6:
                n = (nx / mag, ny / mag, nz / mag)
            else:
                n = (0.0, 1.0, 0.0)
        self.vertices.extend([p0, p1, p2])
        self.normals.extend([n, n, n])
        self.colors.extend([col, col, col])
        self.triangles.append((idx, idx + 1, idx + 2))

    def add_quad(self, p0, p1, p2, p3, col, n=None):
        self.add_tri(p0, p1, p2, col, n)
        self.add_tri(p0, p2, p3, col, n)


def make_branch(mesh, p_from, p_to, r_bot, r_top, segs, col):
    dx, dy, dz = p_to[0] - p_from[0], p_to[1] - p_from[1], p_to[2] - p_from[2]
    length = math.sqrt(dx * dx + dy * dy + dz * dz)
    if length < 1e-5:
        return
    ax, ay, az = dx / length, dy / length, dz / length
    ref = (0.0, 0.0, 1.0) if abs(az) < 0.9 else (1.0, 0.0, 0.0)
    rx = ay * ref[2] - az * ref[1]
    ry = az * ref[0] - ax * ref[2]
    rz = ax * ref[1] - ay * ref[0]
    rmag = math.sqrt(rx * rx + ry * ry + rz * rz)
    rx, ry, rz = rx / rmag, ry / rmag, rz / rmag
    fx = ay * rz - az * ry
    fy = az * rx - ax * rz
    fz = ax * ry - ay * rx

    for i in range(segs):
        a0 = (i / segs) * math.tau
        a1 = ((i + 1) / segs) * math.tau
        c0, s0 = math.cos(a0), math.sin(a0)
        c1, s1 = math.cos(a1), math.sin(a1)
        n0 = (rx * c0 + fx * s0, ry * c0 + fy * s0, rz * c0 + fz * s0)
        n1 = (rx * c1 + fx * s1, ry * c1 + fy * s1, rz * c1 + fz * s1)
        b0 = (p_from[0] + n0[0] * r_bot, p_from[1] + n0[1] * r_bot, p_from[2] + n0[2] * r_bot)
        b1 = (p_from[0] + n1[0] * r_bot, p_from[1] + n1[1] * r_bot, p_from[2] + n1[2] * r_bot)
        t0 = (p_to[0] + n0[0] * r_top, p_to[1] + n0[1] * r_top, p_to[2] + n0[2] * r_top)
        t1 = (p_to[0] + n1[0] * r_top, p_to[1] + n1[1] * r_top, p_to[2] + n1[2] * r_top)
        mesh.add_tri(b0, b1, t1, col, n1)
        mesh.add_tri(b0, t1, t0, col, n0)


def blob_point(center, radii, ring, seg, rings, segs):
    if ring == 0:
        return (center[0], center[1] - radii[1], center[2])
    if ring == rings:
        return (center[0], center[1] + radii[1], center[2])
    up = (ring / rings) * math.pi - math.pi * 0.5
    around = (seg / segs) * math.tau + ring * 0.4
    bump = 0.92 + 0.16 * ((math.sin(ring * 17 + seg * 31 + center[0] * 7.0 + center[1] * 3.0) * 437.58) % 1.0)
    cu = math.cos(up)
    su = math.sin(up)
    ca = math.cos(around)
    sa = math.sin(around)
    return (
        center[0] + cu * ca * radii[0] * bump,
        center[1] + su * radii[1] * bump,
        center[2] + cu * sa * radii[2] * bump
    )


def make_blob(mesh, center, radii, segs, col, rings=4):
    for r_i in range(rings):
        for s_i in range(segs):
            v00 = blob_point(center, radii, r_i, s_i, rings, segs)
            v10 = blob_point(center, radii, r_i, s_i + 1, rings, segs)
            v01 = blob_point(center, radii, r_i + 1, s_i, rings, segs)
            v11 = blob_point(center, radii, r_i + 1, s_i + 1, rings, segs)
            if r_i > 0:
                mesh.add_tri(v00, v10, v11, col)
            if r_i < rings - 1:
                mesh.add_tri(v00, v11, v01, col)


def make_conifer_tier(mesh, y_base, y_top, r_bot, r_top, segs, col):
    for i in range(segs):
        a0 = (i / segs) * math.tau
        a1 = ((i + 1) / segs) * math.tau
        c0, s0 = math.cos(a0), math.sin(a0)
        c1, s1 = math.cos(a1), math.sin(a1)
        b0 = (c0 * r_bot, y_base, s0 * r_bot)
        b1 = (c1 * r_bot, y_base, s1 * r_bot)
        t0 = (c0 * r_top, y_top, s0 * r_top)
        t1 = (c1 * r_top, y_top, s1 * r_top)
        # Side of conical bell
        mesh.add_tri(b0, b1, t1, col)
        mesh.add_tri(b0, t1, t0, col)
        # Underhang skirt
        under_col = (col[0] * 0.72, col[1] * 0.72, col[2] * 0.72, col[3])
        mesh.add_tri(b0, (0.0, y_base + 0.15, 0.0), b1, under_col)


def make_cypress_spindle(mesh, base_y, h, r_max, segs, col):
    levels = [
        (base_y, 0.25),
        (base_y + h * 0.25, r_max * 0.85),
        (base_y + h * 0.55, r_max),
        (base_y + h * 0.82, r_max * 0.65),
        (base_y + h, 0.05),
    ]
    for lev in range(len(levels) - 1):
        y0, r0 = levels[lev]
        y1, r1 = levels[lev + 1]
        for i in range(segs):
            a0 = (i / segs) * math.tau + lev * 0.25
            a1 = ((i + 1) / segs) * math.tau + lev * 0.25
            b0 = (math.cos(a0) * r0, y0, math.sin(a0) * r0)
            b1 = (math.cos(a1) * r0, y0, math.sin(a1) * r0)
            t0 = (math.cos(a0) * r1, y1, math.sin(a0) * r1)
            t1 = (math.cos(a1) * r1, y1, math.sin(a1) * r1)
            mesh.add_tri(b0, b1, t1, col)
            mesh.add_tri(b0, t1, t0, col)


# -------------------------------------------------------------
# 6 Species + Street Tree Builders
# -------------------------------------------------------------

def build_broadleaf(leaf_col, h, rad, seed_offset=0):
    m = Mesh()
    # Trunk
    fork = (0.04, h * 0.38, -0.02)
    make_branch(m, (0.0, 0.0, 0.0), (0.0, h * 0.15, 0.0), 0.32, 0.22, 6, BARK)
    make_branch(m, (0.0, h * 0.15, 0.0), fork, 0.22, 0.18, 6, BARK)

    # 4 Primary limbs
    limbs = [
        fork,
        (fork[0] + rad * 0.45, h * 0.56, fork[2] + rad * 0.25),
        (fork[0] - rad * 0.40, h * 0.54, fork[2] + rad * 0.35),
        (fork[0] + rad * 0.20, h * 0.58, fork[2] - rad * 0.42),
        (fork[0] - rad * 0.35, h * 0.55, fork[2] - rad * 0.28),
    ]
    for tip in limbs[1:]:
        make_branch(m, fork, tip, 0.12, 0.06, 5, BARK)

    # Volumetric low-poly puffy lobes
    # Central dome
    make_blob(m, (0.0, h * 0.68, 0.0), (rad * 0.85, rad * 0.65, rad * 0.85), 6, leaf_col, 4)
    # Perimeter puffs around each limb tip
    puffs = [
        ((rad * 0.60, h * 0.58, rad * 0.32), (rad * 0.55, rad * 0.48, rad * 0.55)),
        ((-rad * 0.55, h * 0.56, rad * 0.42), (rad * 0.52, rad * 0.46, rad * 0.52)),
        ((rad * 0.28, h * 0.62, -rad * 0.56), (rad * 0.54, rad * 0.48, rad * 0.54)),
        ((-rad * 0.48, h * 0.58, -rad * 0.38), (rad * 0.50, rad * 0.44, rad * 0.50)),
        ((0.0, h * 0.85, 0.0), (rad * 0.62, rad * 0.48, rad * 0.62)),
    ]
    for pos, sz in puffs:
        # Subtle tint variation per puff
        p_col = (
            min(1.0, leaf_col[0] * 1.05),
            min(1.0, leaf_col[1] * 1.03),
            min(1.0, leaf_col[2] * 0.98),
            leaf_col[3]
        )
        make_blob(m, pos, sz, 6, p_col, 3)
    return m


def build_birch(leaf_col):
    m = Mesh()
    # Slender curved trunk
    p0 = (0.0, 0.0, 0.0)
    p1 = (0.08, 2.2, -0.06)
    p2 = (0.16, 4.2, 0.08)
    p3 = (0.06, 6.0, -0.04)
    make_branch(m, p0, p1, 0.18, 0.13, 6, BIRCH_BARK)
    make_branch(m, p1, p2, 0.13, 0.09, 5, BIRCH_BARK)
    make_branch(m, p2, p3, 0.09, 0.04, 5, BIRCH_BARK)

    # 2 side branches
    b1 = (0.75, 4.3, 0.45)
    b2 = (-0.65, 4.6, -0.40)
    make_branch(m, p1, b1, 0.07, 0.03, 4, BIRCH_BARK)
    make_branch(m, p2, b2, 0.06, 0.03, 4, BIRCH_BARK)

    # Airy foliage puffs
    puffs = [
        ((0.10, 4.8, 0.05), (1.15, 0.95, 1.15)),
        ((0.85, 4.4, 0.50), (0.85, 0.75, 0.85)),
        ((-0.75, 4.7, -0.45), (0.85, 0.75, 0.85)),
        ((0.25, 5.8, -0.20), (0.95, 0.85, 0.95)),
        ((0.06, 6.4, 0.0), (0.75, 0.65, 0.75)),
    ]
    for pos, sz in puffs:
        make_blob(m, pos, sz, 5, leaf_col, 3)
    return m


def build_pine(leaf_col):
    m = Mesh()
    h = 8.2
    # Straight tapered trunk
    make_branch(m, (0.0, 0.0, 0.0), (0.0, 2.5, 0.0), 0.26, 0.18, 6, PINE_BARK)
    make_branch(m, (0.0, 2.5, 0.0), (0.0, h - 0.5, 0.0), 0.18, 0.04, 5, PINE_BARK)

    # 5 Tiered conical skirts (Quaternius evergreen style)
    tiers = [
        (1.6, 3.2, 2.75, 0.40),
        (3.0, 4.6, 2.25, 0.35),
        (4.4, 5.9, 1.75, 0.30),
        (5.7, 7.0, 1.25, 0.25),
        (6.8, 8.2, 0.75, 0.02),
    ]
    for y_base, y_top, r_bot, r_top in tiers:
        make_conifer_tier(m, y_base, y_top, r_bot, r_top, 6, leaf_col)
    return m


def build_cypress(leaf_col):
    m = Mesh()
    h = 8.8
    # Short trunk
    make_branch(m, (0.0, 0.0, 0.0), (0.0, 1.8, 0.0), 0.20, 0.13, 6, PINE_BARK)
    # Sleek flame spindle
    make_cypress_spindle(m, 1.6, h - 1.6, 1.10, 6, leaf_col)
    return m


def build_willow(leaf_col):
    m = Mesh()
    # Trunk & arching limbs
    fork = (0.04, 2.2, -0.03)
    make_branch(m, (0.0, 0.0, 0.0), (0.0, 1.0, 0.0), 0.36, 0.26, 6, BARK)
    make_branch(m, (0.0, 1.0, 0.0), fork, 0.26, 0.20, 6, BARK)

    limbs = [
        (1.4, 3.2, 0.8),
        (-1.3, 3.1, 0.9),
        (0.7, 3.3, -1.3),
        (-1.0, 3.0, -1.1),
    ]
    for tip in limbs:
        make_branch(m, fork, tip, 0.13, 0.06, 5, BARK)

    # Broad dome
    make_blob(m, (0.0, 3.8, 0.0), (2.2, 1.2, 2.2), 6, leaf_col, 4)

    # Cascading drooping lobes
    for tip in limbs:
        droop_center = (tip[0] * 1.15, 2.2, tip[2] * 1.15)
        make_blob(m, droop_center, (0.75, 1.45, 0.75), 5, leaf_col, 3)
    return m


def build_street_tree():
    m = Mesh()
    leaf = SPECIES_COLOR[1]
    # Clean clearance trunk (2.8m)
    fork = (0.0, 2.7, 0.0)
    make_branch(m, (0.0, 0.0, 0.0), (0.0, 1.4, 0.0), 0.18, 0.14, 6, BARK)
    make_branch(m, (0.0, 1.4, 0.0), fork, 0.14, 0.11, 6, BARK)

    # Small fork boughs
    boughs = [
        (0.65, 3.6, 0.35),
        (-0.60, 3.5, 0.40),
        (0.30, 3.7, -0.65),
        (-0.45, 3.5, -0.50),
    ]
    for tip in boughs:
        make_branch(m, fork, tip, 0.08, 0.04, 4, BARK)

    # Neat rounded crown
    make_blob(m, (0.0, 4.1, 0.0), (1.45, 1.25, 1.45), 6, leaf, 4)
    for tip in boughs:
        make_blob(m, tip, (0.70, 0.60, 0.70), 5, leaf, 3)
    return m


def get_mesh(idx):
    if idx == 0:
        return build_broadleaf(SPECIES_COLOR[0], 6.8, 2.55, 1)
    elif idx == 1:
        return build_broadleaf(SPECIES_COLOR[1], 6.2, 2.35, 2)
    elif idx == 2:
        return build_birch(SPECIES_COLOR[2])
    elif idx == 3:
        return build_pine(SPECIES_COLOR[3])
    elif idx == 4:
        return build_cypress(SPECIES_COLOR[4])
    elif idx == 5:
        return build_willow(SPECIES_COLOR[5])
    return build_street_tree()


# -------------------------------------------------------------
# Software Rasterizer / Renderer
# -------------------------------------------------------------

def project(pt, cam_pos, cam_target, fov_deg, w, h):
    # Camera matrix
    cx, cy, cz = cam_pos
    tx, ty, tz = cam_target
    fx, fy, fz = tx - cx, ty - cy, tz - cz
    f_len = math.sqrt(fx * fx + fy * fy + fz * fz)
    fx, fy, fz = fx / f_len, fy / f_len, fz / f_len

    # Up vector
    ux, uy, uz = 0.0, 1.0, 0.0
    rx = fy * uz - fz * uy
    ry = fz * ux - fx * uz
    rz = fx * uy - fy * ux
    r_len = math.sqrt(rx * rx + ry * ry + rz * rz)
    rx, ry, rz = rx / r_len, ry / r_len, rz / r_len
    ux = ry * fz - rz * fy
    uy = rz * fx - rx * fz
    uz = rx * fy - ry * fx

    # Vector from cam to pt
    px, py, pz = pt[0] - cx, pt[1] - cy, pt[2] - cz
    z_view = px * fx + py * fy + pz * fz
    if z_view < 0.1:
        return None

    x_view = px * rx + py * ry + pz * rz
    y_view = px * ux + py * uy + pz * uz

    aspect = w / h
    focal = 1.0 / math.tan(math.radians(fov_deg) * 0.5)

    x_ndc = (x_view * focal / aspect) / z_view
    y_ndc = (y_view * focal) / z_view

    x_screen = (x_ndc * 0.5 + 0.5) * w
    y_screen = (1.0 - (y_ndc * 0.5 + 0.5)) * h
    return (x_screen, y_screen, z_view)


def render_scene(instances, cam_pos, cam_target, fov, w, h, bg_top=(130, 185, 235), bg_bot=(195, 218, 235)):
    img = Image.new("RGB", (w, h))
    draw = ImageDraw.Draw(img)

    # Calculate horizon line on screen
    # Cam forward vector
    cx, cy, cz = cam_pos
    tx, ty, tz = cam_target
    fx, fy, fz = tx - cx, ty - cy, tz - cz
    f_len = math.sqrt(fx * fx + fy * fy + fz * fz)
    fx, fy, fz = fx / f_len, fy / f_len, fz / f_len

    # Camera pitch: angle between forward vector and horizontal plane
    f_xz = math.sqrt(fx * fx + fz * fz)
    if f_xz < 1e-4:
        horizon_y = 0 if fy < 0 else h
    else:
        focal = 1.0 / math.tan(math.radians(fov) * 0.5)
        y_ndc_horizon = (-fy / f_xz) * focal
        horizon_y = int((1.0 - (y_ndc_horizon * 0.5 + 0.5)) * h)
        horizon_y = max(0, min(h, horizon_y))

    # Sky gradient above horizon
    for y in range(horizon_y):
        t = y / max(1, horizon_y)
        r = int(bg_top[0] * (1 - t) + bg_bot[0] * t)
        g = int(bg_top[1] * (1 - t) + bg_bot[1] * t)
        b = int(bg_top[2] * (1 - t) + bg_bot[2] * t)
        draw.line([(0, y), (w, y)], fill=(r, g, b))

    # Vibrant Quaternius grass ground below horizon
    ground_top = (118, 168, 76)
    ground_bot = (92, 142, 58)
    for y in range(horizon_y, h):
        t = (y - horizon_y) / max(1, h - horizon_y)
        r = int(ground_top[0] * (1 - t) + ground_bot[0] * t)
        g = int(ground_top[1] * (1 - t) + ground_bot[1] * t)
        b = int(ground_top[2] * (1 - t) + ground_bot[2] * t)
        draw.line([(0, y), (w, y)], fill=(r, g, b))

    # Asphalt avenue road strip and pavements when in view
    road_pts = []
    # Project road strip along X = -28
    for z in range(-200, 200, 4):
        pr = project((-28.0, 0.04, float(z)), cam_pos, cam_target, fov, w, h)
        if pr and 0 <= pr[0] <= w and 0 <= pr[1] <= h:
            road_pts.append(pr)

    # Sun direction & colors
    sun_dir = (-0.56, 0.72, -0.41)
    slen = math.sqrt(sun_dir[0]**2 + sun_dir[1]**2 + sun_dir[2]**2)
    sun_dir = (sun_dir[0]/slen, sun_dir[1]/slen, sun_dir[2]/slen)
    all_tris = []

    # Asphalt street strip at X = -28
    road_col = (0.32, 0.34, 0.36, 0.0)
    rx0, rx1 = -32.5, -23.5
    pave_col = (0.72, 0.70, 0.66, 0.0)

    for z in range(-200, 200, 10):
        z0, z1 = float(z), float(z + 10)
        all_tris.append((((rx0, 0.02, z0), (rx1, 0.02, z0), (rx1, 0.02, z1)), (0.0, 1.0, 0.0), road_col, 0.0))
        all_tris.append((((rx0, 0.02, z0), (rx1, 0.02, z1), (rx0, 0.02, z1)), (0.0, 1.0, 0.0), road_col, 0.0))
        for px0, px1 in [(-35.5, -32.5), (-23.5, -20.5)]:
            all_tris.append((((px0, 0.04, z0), (px1, 0.04, z0), (px1, 0.04, z1)), (0.0, 1.0, 0.0), pave_col, 0.0))
            all_tris.append((((px0, 0.04, z0), (px1, 0.04, z1), (px0, 0.04, z1)), (0.0, 1.0, 0.0), pave_col, 0.0))

    # Projected ground shadows (elliptical dark patch on ground)
    shadow_col = (0.28, 0.38, 0.18, 0.0)
    for mesh, (tx, ty, tz), scale, rot_y in instances:
        # Simple circular/oval shadow disc on grass
        s_rad = 1.8 * scale
        segs = 10
        # Offset slightly along sun direction
        sx = tx + 0.9 * scale
        sz = tz + 0.9 * scale
        for i in range(segs):
            a0 = (i / segs) * math.tau
            a1 = ((i + 1) / segs) * math.tau
            p0 = (sx, 0.01, sz)
            p1 = (sx + math.cos(a0) * s_rad * 1.3, 0.01, sz + math.sin(a0) * s_rad * 0.9)
            p2 = (sx + math.cos(a1) * s_rad * 1.3, 0.01, sz + math.sin(a1) * s_rad * 0.9)
            all_tris.append(((p0, p1, p2), (0.0, 1.0, 0.0), shadow_col, 0.0))

    # Instances
    for mesh, (tx, ty, tz), scale, rot_y in instances:
        cy = math.cos(rot_y)
        sy = math.sin(rot_y)
        for i0, i1, i2 in mesh.triangles:
            p0 = mesh.vertices[i0]
            p1 = mesh.vertices[i1]
            p2 = mesh.vertices[i2]
            n = mesh.normals[i0]
            col = mesh.colors[i0]

            def transform(p):
                x = (p[0] * cy - p[2] * sy) * scale + tx
                y = p[1] * scale + ty
                z = (p[0] * sy + p[2] * cy) * scale + tz
                return (x, y, z)

            def xform_n(norm):
                nx = norm[0] * cy - norm[2] * sy
                ny = norm[1]
                nz = norm[0] * sy + norm[2] * cy
                return (nx, ny, nz)

            wp0 = transform(p0)
            wp1 = transform(p1)
            wp2 = transform(p2)
            wn = xform_n(n)
            all_tris.append(((wp0, wp1, wp2), wn, col, col[3]))

    # Project and depth sort
    projected_tris = []
    for (p0, p1, p2), norm, col, kind in all_tris:
        pr0 = project(p0, cam_pos, cam_target, fov, w, h)
        pr1 = project(p1, cam_pos, cam_target, fov, w, h)
        pr2 = project(p2, cam_pos, cam_target, fov, w, h)
        if pr0 is None or pr1 is None or pr2 is None:
            continue

        # Backface culling
        cross = (pr1[0] - pr0[0]) * (pr2[1] - pr0[1]) - (pr1[1] - pr0[1]) * (pr2[0] - pr0[0])
        if cross <= 0:
            continue

        z_depth = (pr0[2] + pr1[2] + pr2[2]) / 3.0

        # Lighting calculation (warm sun + cool sky ambient + top-down height gradient)
        dot_l = max(0.0, norm[0] * sun_dir[0] + norm[1] * sun_dir[1] + norm[2] * sun_dir[2])
        up_factor = norm[1] * 0.5 + 0.5
        ambient = 0.42 + 0.26 * up_factor

        # Stylized lighting
        light = ambient + 0.55 * dot_l

        # Quaternius stylized saturation boost
        r = int(min(255, max(0, col[0] * light * 255)))
        g = int(min(255, max(0, col[1] * light * 255)))
        b = int(min(255, max(0, col[2] * light * 255)))

        projected_tris.append((z_depth, [(pr0[0], pr0[1]), (pr1[0], pr1[1]), (pr2[0], pr2[1])], (r, g, b)))

    # Sort back to front
    projected_tris.sort(key=lambda item: item[0], reverse=True)

    for depth, poly, color in projected_tris:
        draw.polygon(poly, fill=color)

    return img


def run_all_captures(out_dir):
    os.makedirs(out_dir, exist_ok=True)

    # 1. Close-up hero broadleaf
    hero_mesh = get_mesh(0)
    inst_close = [
        (hero_mesh, (0.0, 0.0, 0.0), 1.0, 0.0),
        (get_mesh(3), (5.2, 0.0, -7.0), 1.0, 0.4),
        (get_mesh(4), (8.2, 0.0, -8.0), 1.0, 0.0),
        (get_mesh(2), (-5.8, 0.0, -6.5), 1.0, 0.3),
        (get_mesh(5), (-8.8, 0.0, -8.5), 1.0, 0.6),
    ]
    img_close = render_scene(inst_close, (5.2, 2.8, 9.5), (0.0, 3.1, 0.0), 44.0, WIDTH, HEIGHT)
    img_close.save(os.path.join(out_dir, "after_close.png"))
    print("Saved after_close.png")

    # 2. Species lineup: all 6 species + street tree
    # Spacing so all 7 fit beautifully in camera view
    lineup_x = [-16.5, -11.0, -5.5, 0.0, 5.5, 11.0, 16.5]
    inst_lineup = []
    for sp in range(6):
        inst_lineup.append((get_mesh(sp), (lineup_x[sp], 0.0, -38.0), 1.0, 0.0))
    inst_lineup.append((get_mesh(6), (lineup_x[6], 0.0, -38.0), 1.0, 0.0))
    img_lineup = render_scene(inst_lineup, (0.0, 4.8, -12.0), (0.0, 3.3, -38.0), 50.0, WIDTH, HEIGHT)
    img_lineup.save(os.path.join(out_dir, "after_lineup.png"))
    print("Saved after_lineup.png")

    # 3. Play height view: street tree avenue + mixed woodland
    inst_play = []
    # Avenue
    st_mesh = get_mesh(6)
    for i in range(-8, 9):
        z = float(i) * 11.0
        inst_play.append((st_mesh, (-28.0 - 6.0, 0.0, z), 1.0, i * 1.1))
        inst_play.append((st_mesh, (-28.0 + 6.0, 0.0, z), 1.0, i * 2.3))
    # Woodland
    import random
    rng = random.Random(4242)
    for i in range(380):
        angle = rng.random() * math.tau
        radius = 16.0 + math.sqrt(rng.random()) * 150.0
        wx = 28.0 + math.cos(angle) * radius
        wz = -20.0 + math.sin(angle) * radius
        if wx < -16.0:  # Don't place on avenue
            continue
        sp = rng.randint(0, 5)
        sc = rng.uniform(0.85, 1.25)
        rot = rng.random() * math.tau
        inst_play.append((get_mesh(sp), (wx, 0.0, wz), sc, rot))

    img_play = render_scene(inst_play, (-48.0, 42.0, 62.0), (2.0, 2.0, -24.0), 44.0, WIDTH, HEIGHT)
    img_play.save(os.path.join(out_dir, "after_play_height.png"))
    print("Saved after_play_height.png")

    # 4. Far view
    img_far = render_scene(inst_play, (-65.0, 128.0, 175.0), (35.0, 0.0, -35.0), 44.0, WIDTH, HEIGHT)
    img_far.save(os.path.join(out_dir, "after_far.png"))
    print("Saved after_far.png")


if __name__ == "__main__":
    out = "docs/captures/V3-815"
    if len(sys.argv) > 1:
        out = sys.argv[1]
    run_all_captures(out)
