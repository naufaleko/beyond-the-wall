"""Generate a native 4096x4096 Semi-3D Geologic Topographic Tactical Map + 4x4 (16x 1024px) Roblox tiles."""

from pathlib import Path
import numpy as np
from PIL import Image

WORK_DIR = Path(__file__).resolve().parent / "work"
TILES_DIR = WORK_DIR / "map_tiles_4k"
OUT_FULL = WORK_DIR / "jaksel_geologic_tactical_4k.png"


def load_gray_norm(path: Path, size: int = 4096) -> np.ndarray:
    img = Image.open(path)
    arr = np.asarray(img, dtype=np.float32)
    if arr.ndim == 3:
        arr = arr[:, :, 0]
    max_v = 65535.0 if arr.max() > 255.0 else 255.0
    norm = np.clip(arr / max_v, 0.0, 1.0)
    if arr.shape[0] != size or arr.shape[1] != size:
        pil_f = Image.fromarray((norm * 65535.0).astype(np.uint16))
        pil_r = pil_f.resize((size, size), Image.Resampling.BICUBIC)
        norm = np.asarray(pil_r, dtype=np.float32) / 65535.0
    return norm


def load_mask(path: Path, size: int = 4096) -> np.ndarray:
    if not path.exists():
        return np.zeros((size, size), dtype=np.float32)
    img = Image.open(path).convert("L")
    if img.size != (size, size):
        img = img.resize((size, size), Image.Resampling.BICUBIC)
    arr = np.asarray(img, dtype=np.float32) / 255.0
    # Slight contrast sharpen after bicubic upscale so roads & river edges stay razor crisp at 4K
    return np.clip((arr - 0.15) * 1.35, 0.0, 1.0)


def hypsometric_color(h: np.ndarray) -> np.ndarray:
    stops = np.array([0.00, 0.14, 0.28, 0.44, 0.62, 0.78, 0.92, 1.00], dtype=np.float32)
    colors = np.array([
        [13, 29, 43],     # deep river gorge / caldera floor
        [20, 34, 44],     # low valley basalt
        [30, 44, 52],     # urban basin slate
        [44, 58, 60],     # mid terrace olive-slate
        [66, 70, 60],     # highland ridge
        [100, 80, 56],    # upper slopes ochre
        [146, 84, 50],    # volcanic rim
        [190, 106, 60],   # stratovolcano peak
    ], dtype=np.float32)

    out = np.zeros((*h.shape, 3), dtype=np.float32)
    for ch in range(3):
        out[:, :, ch] = np.interp(h, stops, colors[:, ch])
    return out


def compute_hillshade(h: np.ndarray, azimuth_deg: float, altitude_deg: float, z_factor: float) -> np.ndarray:
    gy, gx = np.gradient(h * z_factor)
    slope = np.pi / 2.0 - np.arctan(np.hypot(gx, gy))
    aspect = np.arctan2(-gx, gy)
    az = np.radians(azimuth_deg)
    alt = np.radians(altitude_deg)
    shaded = np.sin(alt) * np.sin(slope) + np.cos(alt) * np.cos(slope) * np.cos(az - aspect)
    return np.clip(shaded, 0.0, 1.0)


def main() -> None:
    size = 4096
    TILES_DIR.mkdir(parents=True, exist_ok=True)
    h_path = WORK_DIR / "jaksel_final_height_2k.png"
    h = load_gray_norm(h_path, size=size)

    water = load_mask(WORK_DIR / "mask_ciliwung_water_2k.png", size=size)
    major_roads = load_mask(WORK_DIR / "mask_major_roads_2k.png", size=size)
    minor_roads = load_mask(WORK_DIR / "mask_minor_roads_2k.png", size=size)

    # Dual-angle directional hillshade at native 4K for ultra-crisp semi-3D relief
    hs_main = compute_hillshade(h, azimuth_deg=315.0, altitude_deg=40.0, z_factor=500.0)
    hs_fill = compute_hillshade(h, azimuth_deg=110.0, altitude_deg=55.0, z_factor=300.0)
    relief = 0.72 * hs_main + 0.28 * hs_fill

    rgb = hypsometric_color(h)
    shade_mult = 0.56 + 0.84 * relief
    rgb = rgb * shade_mult[:, :, None]

    # Razor-sharp 4K topographic contour lines (fine isolines + bolder index contours)
    contour_levels = h * 48.0
    frac = np.abs(contour_levels - np.round(contour_levels))
    grad_mag = np.hypot(*np.gradient(contour_levels)) + 1e-4
    line_dist = frac / np.clip(grad_mag, 0.015, 2.0)
    fine_contour = np.clip(1.0 - line_dist / 0.60, 0.0, 1.0) * 0.22

    index_levels = h * 12.0
    frac_idx = np.abs(index_levels - np.round(index_levels))
    grad_idx = np.hypot(*np.gradient(index_levels)) + 1e-4
    idx_dist = frac_idx / np.clip(grad_idx, 0.01, 2.0)
    index_contour = np.clip(1.0 - idx_dist / 0.75, 0.0, 1.0) * 0.44

    contour_col = np.array([154.0, 186.0, 210.0], dtype=np.float32)
    c_alpha = np.clip(fine_contour + index_contour, 0.0, 0.54)[:, :, None]
    rgb = rgb * (1.0 - c_alpha) + contour_col * c_alpha

    # Ciliwung river with glowing tactical cyan rim
    water_bin = np.clip(water * 1.4, 0.0, 1.0)
    wy, wx = np.gradient(water_bin)
    water_edge = np.clip(np.hypot(wx, wy) * 5.2, 0.0, 1.0)
    water_col = np.array([20.0, 106.0, 144.0], dtype=np.float32)
    edge_col = np.array([86.0, 212.0, 255.0], dtype=np.float32)
    rgb = rgb * (1.0 - water_bin[:, :, None] * 0.85) + water_col * (water_bin[:, :, None] * 0.85)
    rgb = rgb * (1.0 - water_edge[:, :, None] * 0.62) + edge_col * (water_edge[:, :, None] * 0.62)

    # Crisp 4K road network
    minor_a = np.clip(minor_roads * 0.56, 0.0, 0.56)[:, :, None]
    minor_col = np.array([110.0, 134.0, 154.0], dtype=np.float32)
    rgb = rgb * (1.0 - minor_a) + minor_col * minor_a

    major_a = np.clip(major_roads * 0.92, 0.0, 0.92)[:, :, None]
    major_col = np.array([238.0, 152.0, 68.0], dtype=np.float32)
    rgb = rgb * (1.0 - major_a) + major_col * major_a

    out_img = Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), mode="RGB")
    out_img.save(OUT_FULL, format="PNG")
    print(f"SAVED 4K FULL: {OUT_FULL} ({OUT_FULL.stat().st_size} bytes)")

    # Slice into 4x4 grid of 1024x1024 seamless tiles (r0c0..r3c3)
    tile_sz = size // 4
    for r in range(4):
        for c in range(4):
            box = (c * tile_sz, r * tile_sz, (c + 1) * tile_sz, (r + 1) * tile_sz)
            tp = TILES_DIR / f"r{r}c{c}.png"
            out_img.crop(box).save(tp, format="PNG")
    print(f"SAVED 16 TILES (1024x1024 each) in {TILES_DIR}")


if __name__ == "__main__":
    main()
