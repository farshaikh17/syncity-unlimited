#!/usr/bin/env python3
"""Builds assets/textures/foliage_atlas_512.png (512x512 RGBA, 2x2 dense spray atlas)
from the repository's existing CC0 ambientCG leaf cutouts (leaf_cutout_01 & leaf_cutout_02)
plus procedural conifer needles.

Quadrants:
  (0, 0) top-left:     Dense broadleaf/maple leaf spray (leaf_cutout_01)
  (1, 0) top-right:    Dense birch/serrated leaf spray (leaf_cutout_02)
  (0, 1) bottom-left:  Dense conifer/pine needle bough (procedural)
  (1, 1) bottom-right: Drooping willow frond spray (derived from leaf_cutout_02)

All output stays CC0 1.0. Transparent pixels are RGB-dilated from neighboring
opaque pixels to eliminate dark/white mipmap halos at distance.
"""

from pathlib import Path
import math
import random
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
LEAF_01_PATH = ROOT / "assets/textures/leaf_cutout_01/color_alpha.png"
LEAF_02_PATH = ROOT / "assets/textures/leaf_cutout_02/color_alpha.png"
OUT_PATH = ROOT / "assets/textures/foliage_atlas_512.png"

CELL = 256


def extract_trimmed_leaves(path: Path, cols: int, rows: int) -> list[Image.Image]:
    """Slice a grid leaf cutout sheet and trim each leaf to its tight alpha bounding box."""
    sheet = Image.open(path).convert("RGBA")
    cw = sheet.width // cols
    ch = sheet.height // rows
    leaves: list[Image.Image] = []
    for r in range(rows):
        for c in range(cols):
            crop = sheet.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch))
            alpha = crop.getchannel("A")
            bbox = alpha.getbbox()
            if bbox:
                crop = crop.crop(bbox)
            leaves.append(crop)
    return leaves


def tint_and_grade(img: Image.Image, brightness: float, saturation: float, warmth: float = 0.0) -> Image.Image:
    """Slightly grade a single RGBA leaf without losing alpha."""
    r, g, b, a = img.split()
    rgb = Image.merge("RGB", (r, g, b))
    rgb = ImageEnhance.Color(rgb).enhance(saturation)
    rgb = ImageEnhance.Brightness(rgb).enhance(brightness)
    if abs(warmth) > 1e-3:
        rr, gg, bb = rgb.split()
        rr = rr.point(lambda v: max(0, min(255, int(v * (1.0 + warmth * 0.14)))))
        bb = bb.point(lambda v: max(0, min(255, int(v * (1.0 - warmth * 0.14)))))
        rgb = Image.merge("RGB", (rr, gg, bb))
    out = rgb.convert("RGBA")
    out.putalpha(a)
    return out


def paste_rotated(canvas: Image.Image, leaf: Image.Image, cx: float, cy: float, size: float, angle_deg: float, brightness: float, sat: float, warmth: float = 0.0) -> None:
    scale = size / max(leaf.width, leaf.height)
    nw = max(4, int(round(leaf.width * scale)))
    nh = max(4, int(round(leaf.height * scale)))
    scaled = leaf.resize((nw, nh), Image.Resampling.LANCZOS)
    graded = tint_and_grade(scaled, brightness, sat, warmth)
    rot = graded.rotate(angle_deg, resample=Image.Resampling.BICUBIC, expand=True)
    canvas.alpha_composite(rot, (int(round(cx - rot.width * 0.5)), int(round(cy - rot.height * 0.5))))


def draw_twigs(canvas: Image.Image, branches: list[tuple[float, float, float, float, float, tuple[int, int, int, int]]]) -> None:
    d = ImageDraw.Draw(canvas, "RGBA")
    for x0, y0, x1, y1, width, col in branches:
        d.line([(x0, y0), (x1, y1)], fill=col, width=max(1, int(round(width))))


def build_broadleaf_spray(leaves: list[Image.Image], seed: int, is_birch: bool = False) -> Image.Image:
    rng = random.Random(seed)
    canvas = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    cx, cy = CELL * 0.5, CELL * 0.52

    # Fine interior woody twigs (subtle, peeking between leaves).
    twig_col = (84, 72, 54, 255) if not is_birch else (126, 118, 102, 255)
    twigs = [(cx, CELL - 34, cx + rng.uniform(-6, 6), 68, 4.0, twig_col)]
    for i in range(6):
        ang = math.radians(-155 + i * 26 + rng.uniform(-8, 8))
        bx = cx + rng.uniform(-6, 6)
        by = cy + rng.uniform(-24, 34)
        length = rng.uniform(50, 74)
        twigs.append((bx, by, bx + math.cos(ang) * length, by + math.sin(ang) * length, 2.2, twig_col))
    draw_twigs(canvas, twigs)

    # Layer 1: Dark inner core leaves for lush opacity (no see-through stick gaps).
    count_back = 24
    for i in range(count_back):
        r = rng.uniform(6.0, 58.0)
        ang = (i / count_back) * math.tau + rng.uniform(-0.35, 0.35)
        px = cx + math.cos(ang) * r
        py = cy + math.sin(ang) * r * 0.92
        leaf = rng.choice(leaves)
        size = rng.uniform(48, 66) if not is_birch else rng.uniform(42, 58)
        rot = -math.degrees(ang) - 90 + rng.uniform(-45, 45)
        paste_rotated(canvas, leaf, px, py, size, rot, rng.uniform(0.54, 0.70), rng.uniform(0.68, 0.85), rng.uniform(-0.2, 0.3))

    # Layer 2: Mid-crown overlapping leaves breaking into natural clumps.
    count_mid = 30
    for i in range(count_mid):
        r = rng.uniform(18.0, 82.0)
        ang = (i / count_mid) * math.tau + rng.uniform(-0.30, 0.30)
        px = cx + math.cos(ang) * r
        py = cy + math.sin(ang) * r * 0.90
        leaf = rng.choice(leaves)
        size = rng.uniform(42, 60) if not is_birch else rng.uniform(36, 52)
        rot = -math.degrees(ang) - 90 + rng.uniform(-55, 55)
        paste_rotated(canvas, leaf, px, py, size, rot, rng.uniform(0.76, 0.94), rng.uniform(0.70, 0.88), rng.uniform(-0.3, 0.4))

    # Layer 3: Outer sun-kissed leaves framing the jagged organic silhouette.
    count_front = 22
    for i in range(count_front):
        r = rng.uniform(8.0, 74.0)
        ang = rng.uniform(0, math.tau)
        px = cx + math.cos(ang) * r
        py = cy - 4 + math.sin(ang) * r * 0.86
        leaf = rng.choice(leaves)
        size = rng.uniform(36, 52) if not is_birch else rng.uniform(30, 44)
        rot = rng.uniform(0, 360)
        paste_rotated(canvas, leaf, px, py, size, rot, rng.uniform(0.92, 1.12), rng.uniform(0.66, 0.84), rng.uniform(-0.2, 0.5))

    return canvas


def build_conifer_bough(seed: int) -> Image.Image:
    """Dense evergreen pine/spruce needle bough with tapered sharp needles and layered depth."""
    rng = random.Random(seed)
    canvas = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    d = ImageDraw.Draw(canvas, "RGBA")

    def draw_needle(bx: float, by: float, ang: float, length: float, half_w: float, col: tuple[int, int, int, int]) -> None:
        ca, sa = math.cos(ang), math.sin(ang)
        px, py = -sa, ca
        tip_x = bx + ca * length
        tip_y = by + sa * length
        d.polygon([
            (bx + px * half_w, by + py * half_w),
            (tip_x, tip_y),
            (bx - px * half_w, by - py * half_w),
        ], fill=col)

    cx = CELL * 0.5
    shoots: list[tuple[float, float, float, float]] = []
    d.line([(cx, CELL - 18), (cx, 26)], fill=(54, 42, 30, 255), width=5)
    for i in range(11):
        t = i / 10.0
        sy = (CELL - 30) - t * (CELL - 66)
        span = (1.0 - t * 0.68) * 90.0 * rng.uniform(0.88, 1.08)
        for side in (-1.0, 1.0):
            ex = cx + side * span * rng.uniform(0.80, 1.08)
            ey = sy - span * rng.uniform(0.26, 0.52)
            d.line([(cx, sy), (ex, ey)], fill=(58, 46, 33, 255), width=max(1, int(3 - t * 1.5)))
            shoots.append((cx, sy, ex, ey))

    for layer in range(3):
        for x0, y0, x1, y1 in shoots:
            steps = 22 if layer == 0 else 18
            dx = x1 - x0
            dy = y1 - y0
            base_ang = math.atan2(dy, dx)
            for s in range(steps):
                u = (s + rng.uniform(0.0, 0.9)) / steps
                bx = x0 + dx * u
                by = y0 + dy * u
                for side in (-1.0, 1.0):
                    n_ang = base_ang + side * rng.uniform(0.32, 1.05)
                    n_len = rng.uniform(14.0, 28.0) * (1.0 - u * 0.22)
                    if layer == 0:
                        col = (rng.randint(28, 42), rng.randint(46, 62), rng.randint(25, 36), 255)
                        hw = 2.6
                    elif layer == 1:
                        col = (rng.randint(44, 64), rng.randint(70, 94), rng.randint(34, 48), 255)
                        hw = 1.9
                    else:
                        col = (rng.randint(66, 92), rng.randint(98, 128), rng.randint(44, 62), 255)
                        hw = 1.2
                    draw_needle(bx, by, n_ang, n_len, hw, col)

    for _ in range(56):
        sy = rng.uniform(28, CELL - 28)
        sx = cx + rng.uniform(-22, 22)
        n_ang = rng.uniform(0, math.tau)
        n_len = rng.uniform(12, 24)
        col = (rng.randint(46, 78), rng.randint(72, 108), rng.randint(36, 54), 255)
        draw_needle(sx, sy, n_ang, n_len, 1.6, col)

    return canvas


def build_willow_spray(leaves: list[Image.Image], seed: int) -> Image.Image:
    """Cascading weeping willow curtain built from stretched real CC0 leaves along drooping stems."""
    rng = random.Random(seed)
    canvas = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    d = ImageDraw.Draw(canvas, "RGBA")

    # Prepare narrow lanceolate willow-shaped leaves from leaf_cutout_02.
    narrow_leaves: list[Image.Image] = []
    for lf in leaves:
        nw = max(8, int(lf.width * 0.28))
        narrow_leaves.append(lf.resize((nw, lf.height), Image.Resampling.LANCZOS))

    strand_xs = [46, 78, 108, 134, 162, 192, 212]
    for sx in strand_xs:
        sway = rng.uniform(-12, 12)
        top_y = rng.uniform(12, 30)
        bot_y = rng.uniform(CELL - 52, CELL - 16)
        pts = []
        for k in range(10):
            t = k / 9.0
            px = sx + math.sin(t * math.pi) * sway * 0.65
            py = top_y + (bot_y - top_y) * t
            pts.append((px, py))
        d.line(pts, fill=(96, 102, 62, 255), width=2)

        for k in range(12):
            t = k / 11.5
            px = sx + math.sin(t * math.pi) * sway * 0.65
            py = top_y + (bot_y - top_y) * t
            for side in (-1.0, 1.0):
                lf = rng.choice(narrow_leaves)
                ang = side * rng.uniform(12, 32) + 180
                size = rng.uniform(34, 52) * (1.0 - 0.22 * t)
                br = rng.uniform(0.76, 1.06) * (0.82 + 0.24 * (1.0 - t))
                paste_rotated(canvas, lf, px + side * rng.uniform(6, 14), py + 6, size, ang, br, 0.78, rng.uniform(-0.1, 0.4))

    return canvas


def dilate_rgb(img: Image.Image, passes: int = 8) -> Image.Image:
    """Bleed opaque edge colors into transparent pixels so mipmaps never get dark/white fringes."""
    base = img.copy()
    alpha = base.getchannel("A")
    cur = base.convert("RGB")
    cur_mask = alpha.point(lambda a: 255 if a > 128 else 0)
    for _ in range(passes):
        blurred = cur.filter(ImageFilter.BoxBlur(1))
        # Replace only previously empty pixels with the blurred neighbor colors.
        cur = Image.composite(cur, blurred, cur_mask)
        cur_mask = cur_mask.filter(ImageFilter.MaxFilter(3))
    out = cur.convert("RGBA")
    out.putalpha(alpha)
    return out


def pad_and_clamp(cell_img: Image.Image, margin: int = 8) -> Image.Image:
    """Keep a clean transparent margin inside each quadrant to prevent atlas bleeding."""
    inner = cell_img.resize((CELL - margin * 2, CELL - margin * 2), Image.Resampling.LANCZOS)
    out = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    out.alpha_composite(inner, (margin, margin))
    return out


def main() -> None:
    leaves_01 = extract_trimmed_leaves(LEAF_01_PATH, 2, 2)
    leaves_02 = extract_trimmed_leaves(LEAF_02_PATH, 3, 2)

    q_maple = pad_and_clamp(build_broadleaf_spray(leaves_01, seed=101, is_birch=False), 6)
    q_birch = pad_and_clamp(build_broadleaf_spray(leaves_02, seed=202, is_birch=True), 6)
    q_pine = pad_and_clamp(build_conifer_bough(seed=303), 6)
    q_willow = pad_and_clamp(build_willow_spray(leaves_02, seed=404), 6)

    atlas = Image.new("RGBA", (CELL * 2, CELL * 2), (0, 0, 0, 0))
    atlas.alpha_composite(q_maple, (0, 0))
    atlas.alpha_composite(q_birch, (CELL, 0))
    atlas.alpha_composite(q_pine, (0, CELL))
    atlas.alpha_composite(q_willow, (CELL, CELL))

    atlas = dilate_rgb(atlas, passes=10)
    atlas.save(OUT_PATH, optimize=True)
    print(f"Wrote {OUT_PATH} ({atlas.width}x{atlas.height}, {OUT_PATH.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
