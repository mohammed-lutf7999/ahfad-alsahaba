"""Asset pipeline for Plan 13 v2 («طاولة القائد 2.5D» — Conquest Map).

Processes raw high-resolution preview assets from `assets_raw/conquest_preview/`
into production-ready compressed WebP assets under `assets/images/conquest/`:

  1. Edge-connected BFS flood-fill background removal (ONLY removes exterior
     background connected to outer borders — NEVER erodes dark interior shadows
     inside the citadel or treasure chest!) with soft alpha feathering &
     color-spill decontamination to eliminate dark fringes.
  2. Lossy/lossless WebP optimization keeping `ch1_hijaz_biome.webp <= 220 KB`
     and total `assets/images/conquest/` well under `2 MB`.
  3. Built-in `seamless_vertical_blend()` helper ready to feather-stitch future
     Chapter 2, 3, and 4 biome strips automatically once generated.
"""

from __future__ import annotations

from collections import deque
import math
from pathlib import Path
import sys
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
RAW_DIR = ROOT / "assets_raw" / "conquest_preview"
OUT_DIR = ROOT / "assets" / "images" / "conquest"


def _sample_corner_bg(img: Image.Image) -> tuple[float, float, float]:
    rgb = img.convert("RGB")
    w, h = rgb.size
    pts = [(4, 4), (w - 5, 4), (4, h - 5), (w - 5, h - 5)]
    rs, gs, bs = zip(*(rgb.getpixel(p) for p in pts))
    return (sum(rs) / 4.0, sum(gs) / 4.0, sum(bs) / 4.0)


def _color_dist(c: tuple[int, int, int], bg: tuple[float, float, float]) -> float:
    return math.sqrt(
        (c[0] - bg[0]) ** 2 + (c[1] - bg[1]) ** 2 + (c[2] - bg[2]) ** 2
    )


def remove_exterior_bg_edge_connected(
    img: Image.Image,
    *,
    hard_threshold: float = 24.0,
    soft_threshold: float = 64.0,
    fringe_rings: int = 3,
    pad_ratio: float = 0.04,
) -> Image.Image:
    """Removes uniform exterior background via edge-connected BFS flood-fill.

    Interior dark shadows remain 100% intact because BFS only traverses pixels
    connected to the outer border of the canvas.
    """
    rgba = img.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()
    bg = _sample_corner_bg(rgba)

    visited = bytearray(w * h)
    is_bg = bytearray(w * h)
    q: deque[tuple[int, int]] = deque()

    def try_seed(x: int, y: int) -> None:
        idx = y * w + x
        if visited[idx]:
            return
        r, g, b, _ = px[x, y]
        if _color_dist((r, g, b), bg) <= hard_threshold:
            visited[idx] = 1
            is_bg[idx] = 1
            q.append((x, y))

    for x in range(w):
        try_seed(x, 0)
        try_seed(x, h - 1)
    for y in range(h):
        try_seed(0, y)
        try_seed(w - 1, y)

    while q:
        cx, cy = q.popleft()
        for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
            if 0 <= nx < w and 0 <= ny < h:
                nidx = ny * w + nx
                if not visited[nidx]:
                    r, g, b, _ = px[nx, ny]
                    if _color_dist((r, g, b), bg) <= hard_threshold:
                        visited[nidx] = 1
                        is_bg[nidx] = 1
                        q.append((nx, ny))

    # Build alpha map: exterior bg = 0, object interior = 255
    alpha = [0 if is_bg[i] else 255 for i in range(w * h)]

    # Soft feather & dark-halo decontamination strictly on outer fringe rings
    frontier = set()
    for y in range(h):
        row = y * w
        for x in range(w):
            if is_bg[row + x]:
                continue
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if 0 <= nx < w and 0 <= ny < h and is_bg[ny * w + nx]:
                    frontier.add((x, y))
                    break

    processed_fringe = set()
    current_ring = frontier
    for _ in range(fringe_rings):
        next_ring = set()
        for x, y in current_ring:
            if (x, y) in processed_fringe:
                continue
            processed_fringe.add((x, y))
            r, g, b, _ = px[x, y]
            d = _color_dist((r, g, b), bg)
            if d < soft_threshold:
                a_norm = max(0.0, min(1.0, (d - hard_threshold) / max(1.0, soft_threshold - hard_threshold)))
                alpha[y * w + x] = int(round(a_norm * 255))
                if a_norm > 0.08:
                    # Decontaminate exterior background spill from anti-aliased edge
                    dr = int(max(0, min(255, round((r - (1.0 - a_norm) * bg[0]) / a_norm))))
                    dg = int(max(0, min(255, round((g - (1.0 - a_norm) * bg[1]) / a_norm))))
                    db = int(max(0, min(255, round((b - (1.0 - a_norm) * bg[2]) / a_norm))))
                    px[x, y] = (dr, dg, db, alpha[y * w + x])
                else:
                    px[x, y] = (0, 0, 0, 0)
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if 0 <= nx < w and 0 <= ny < h and not is_bg[ny * w + nx] and (nx, ny) not in processed_fringe:
                        next_ring.add((nx, ny))
        current_ring = next_ring

    for y in range(h):
        row = y * w
        for x in range(w):
            if is_bg[row + x]:
                px[x, y] = (0, 0, 0, 0)

    # Subtle alpha anti-aliasing pass only on alpha channel
    a_band = rgba.getchannel("A").filter(ImageFilter.SMOOTH)
    # Re-zero guaranteed exterior pixels so smooth never leaks back into empty space
    a_px = a_band.load()
    for y in range(h):
        row = y * w
        for x in range(w):
            if is_bg[row + x]:
                a_px[x, y] = 0
    rgba.putalpha(a_band)

    bbox = rgba.getbbox()
    if bbox:
        cropped = rgba.crop(bbox)
        cw, ch = cropped.size
        pad = max(8, int(max(cw, ch) * pad_ratio))
        canvas = Image.new("RGBA", (cw + pad * 2, ch + pad * 2), (0, 0, 0, 0))
        canvas.paste(cropped, (pad, pad))
        return canvas
    return rgba


def seamless_vertical_blend(
    top_img: Image.Image,
    bottom_img: Image.Image,
    *,
    overlap_px: int = 96,
) -> Image.Image:
    """Feathers two vertically adjacent chapter biome strips seamlessly."""
    t_rgb = top_img.convert("RGB")
    b_rgb = bottom_img.convert("RGB")
    target_w = min(t_rgb.width, b_rgb.width)
    if t_rgb.width != target_w:
        t_rgb = t_rgb.resize((target_w, int(t_rgb.height * target_w / t_rgb.width)), Image.Resampling.LANCZOS)
    if b_rgb.width != target_w:
        b_rgb = b_rgb.resize((target_w, int(b_rgb.height * target_w / b_rgb.width)), Image.Resampling.LANCZOS)

    ov = max(16, min(overlap_px, t_rgb.height // 4, b_rgb.height // 4))
    out_h = t_rgb.height + b_rgb.height - ov
    out = Image.new("RGB", (target_w, out_h))
    out.paste(t_rgb, (0, 0))
    out.paste(b_rgb, (0, t_rgb.height - ov))

    # Linear alpha feather over the overlap seam
    top_strip = t_rgb.crop((0, t_rgb.height - ov, target_w, t_rgb.height))
    bot_strip = b_rgb.crop((0, 0, target_w, ov))
    mask = Image.new("L", (target_w, ov))
    m_px = mask.load()
    for y in range(ov):
        val = int(round(255 * (y / max(1, ov - 1))))
        for x in range(target_w):
            m_px[x, y] = val
    blended = Image.composite(bot_strip, top_strip, mask)
    out.paste(blended, (0, t_rgb.height - ov))
    return out


def _resize_biome(img: Image.Image, max_width: int = 720) -> Image.Image:
    rgb = img.convert("RGB")
    if rgb.width > max_width:
        new_h = int(round(rgb.height * max_width / rgb.width))
        rgb = rgb.resize((max_width, new_h), Image.Resampling.LANCZOS)
    return rgb


def feather_adjacent_seam(
    lower_chapter: Image.Image,
    upper_chapter: Image.Image,
    *,
    band_px: int = 48,
) -> tuple[Image.Image, Image.Image]:
    """Softly harmonizes the touching boundary between two stacked chapter tiles.

    In the Portrait Conquest Map, Chapter N sits below Chapter N+1, so
    `lower_chapter`'s TOP edge meets `upper_chapter`'s BOTTOM edge.
    We blend each edge toward their shared midpoint strip (`alpha 0 -> 0.5`) so
    the vertical scroll transition has zero harsh seam line while preserving
    each tile's exact height and aspect ratio.
    """
    low = lower_chapter.copy()
    up = upper_chapter.copy()
    w = min(low.width, up.width)
    band = max(12, min(band_px, low.height // 8, up.height // 8))

    low_top = low.crop((0, 0, w, band))
    up_bot = up.crop((0, up.height - band, w, up.height))
    # Mirror-align the opposing seam rows to build a smooth meeting average
    mid = Image.blend(low_top, up_bot, 0.5)

    # For lower chapter top edge (y=0 meets seam -> 0.5 blend, fades to 0 at y=band)
    mask_low = Image.new("L", (w, band))
    ml = mask_low.load()
    for y in range(band):
        t = 1.0 - (y / max(1, band - 1))
        val = int(round(255 * t))
        for x in range(w):
            ml[x, y] = val
    low.paste(Image.composite(mid, low_top, mask_low), (0, 0))

    # For upper chapter bottom edge (y=band-1 meets seam -> 0.5 blend, fades to 0 at y=0)
    mask_up = Image.new("L", (w, band))
    mu = mask_up.load()
    for y in range(band):
        t = y / max(1, band - 1)
        val = int(round(255 * t))
        for x in range(w):
            mu[x, y] = val
    up.paste(Image.composite(mid, up_bot, mask_up), (0, up.height - band))
    return low, up


def save_biome_image_webp(img: Image.Image, dst: Path, *, max_kb: int = 220) -> int:
    for quality in (84, 80, 76, 72, 68, 62):
        img.save(dst, format="WEBP", quality=quality, method=6)
        size = dst.stat().st_size
        if size <= max_kb * 1024:
            return size
    return dst.stat().st_size


def save_biome_webp(src: Path, dst: Path, *, max_width: int = 720, max_kb: int = 220) -> int:
    img = _resize_biome(Image.open(src), max_width=max_width)
    return save_biome_image_webp(img, dst, max_kb=max_kb)


def save_icon_webp(
    src: Path,
    dst: Path,
    *,
    max_dim: int = 384,
    hard_threshold: float = 24.0,
    soft_threshold: float = 64.0,
) -> int:
    img = Image.open(src)
    cutout = remove_exterior_bg_edge_connected(
        img,
        hard_threshold=hard_threshold,
        soft_threshold=soft_threshold,
    )
    if max(cutout.size) > max_dim:
        cutout.thumbnail((max_dim, max_dim), Image.Resampling.LANCZOS)
    cutout.save(dst, format="WEBP", quality=88, method=6)
    return dst.stat().st_size


def main() -> int:
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    biome_specs = [
        ("ch1_hijaz_biome_9x16.jpg", "ch1_hijaz_biome.webp"),
        ("ch2_levant_iraq_biome_9x16.jpg", "ch2_levant_iraq_biome.webp"),
        ("ch3_egypt_maghreb_biome_9x16.jpg", "ch3_egypt_maghreb_biome.webp"),
        ("ch4_andalus_biome_9x16.jpg", "ch4_andalus_biome.webp"),
    ]

    loaded_biomes: list[tuple[str, Image.Image]] = []
    for raw_name, out_name in biome_specs:
        src = RAW_DIR / raw_name
        if src.exists():
            loaded_biomes.append((out_name, _resize_biome(Image.open(src), max_width=720)))

    if not loaded_biomes:
        print(f"Missing biome sources in: {RAW_DIR}", file=sys.stderr)
        return 1

    # Harmonize adjacent chapter seams seamlessly (Ch1 top <-> Ch2 bottom, etc.)
    for i in range(len(loaded_biomes) - 1):
        low_name, low_img = loaded_biomes[i]
        up_name, up_img = loaded_biomes[i + 1]
        low_img, up_img = feather_adjacent_seam(low_img, up_img, band_px=42)
        loaded_biomes[i] = (low_name, low_img)
        loaded_biomes[i + 1] = (up_name, up_img)

    sizes: dict[str, int] = {}
    for out_name, img in loaded_biomes:
        sizes[out_name] = save_biome_image_webp(img, OUT_DIR / out_name, max_kb=220)

    icon_specs = [
        ("icon_citadel_25d.jpg", "icon_citadel_25d.webp", 384, 24.0, 62.0),
        ("icon_treasure_chest.jpg", "icon_treasure_chest.webp", 320, 24.0, 62.0),
        ("icon_boss_shield.png", "icon_boss_shield.webp", 320, 28.0, 72.0),
        ("icon_chapter_banner.png", "icon_chapter_banner.webp", 640, 28.0, 72.0),
    ]
    for src_name, dst_name, max_dim, hard_t, soft_t in icon_specs:
        src_path = RAW_DIR / src_name
        if not src_path.exists():
            print(f"Missing icon source: {src_path}", file=sys.stderr)
            return 1
        sizes[dst_name] = save_icon_webp(
            src_path,
            OUT_DIR / dst_name,
            max_dim=max_dim,
            hard_threshold=hard_t,
            soft_threshold=soft_t,
        )

    total = sum(sizes.values())
    print("Processed Conquest Map WebP assets:")
    for name, sz in sizes.items():
        print(f"  - {name}: {sz / 1024:.1f} KB ({sz} bytes)")
    print(f"TOTAL assets/images/conquest/: {total / 1024:.1f} KB ({total / (1024*1024):.3f} MB)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
