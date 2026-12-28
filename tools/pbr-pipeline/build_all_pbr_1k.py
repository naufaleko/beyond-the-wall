"""
Generates 40 1024x1024 24-bit RGB PBR maps (Albedo, Normal, Metalness, Roughness) across all 10 Beyond the Wall
texture families with exact OpenGL/Blender bottom-up UV sub-tile parity and renders a GGX PBR comparison sheet.
"""

import json
import math
import pathlib
import numpy as np
from PIL import Image, ImageDraw

REPO_ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT_DIR = pathlib.Path(__file__).resolve().parent / "generated_1k"
SHOWCASE_PATH = pathlib.Path(__file__).resolve().parent / "preview_pbr_1k_showcase.png"
METRICS_PATH = pathlib.Path(__file__).resolve().parent / "pbr_1k_metrics.json"

SIZE = 1024


def value_noise(h: int, w: int, scale: int, seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    gh = max(2, h // max(1, scale) + 2)
    gw = max(2, w // max(1, scale) + 2)
    grid = rng.random((gh, gw), dtype=np.float32)
    yy = np.linspace(0, gh - 2, h, dtype=np.float32)
    xx = np.linspace(0, gw - 2, w, dtype=np.float32)
    y0 = np.floor(yy).astype(np.int32)
    x0 = np.floor(xx).astype(np.int32)
    fy = (yy - y0)[:, None]
    fx = (xx - x0)[None, :]
    fy = fy * fy * (3.0 - 2.0 * fy)
    fx = fx * fx * (3.0 - 2.0 * fx)
    v00 = grid[y0[:, None], x0[None, :]]
    v10 = grid[y0[:, None], (x0 + 1)[None, :]]
    v01 = grid[(y0 + 1)[:, None], x0[None, :]]
    v11 = grid[(y0 + 1)[:, None], (x0 + 1)[None, :]]
    return (v00 * (1.0 - fx) + v10 * fx) * (1.0 - fy) + (v01 * (1.0 - fx) + v11 * fx) * fy


def fbm_rich(h: int, w: int, seed: int) -> tuple[np.ndarray, np.ndarray]:
    # Macro + micro octaves keep base tile colors faithful while adding crisp 1024px surface grain
    macro = (
        0.52 * value_noise(h, w, 68, seed)
        + 0.31 * value_noise(h, w, 26, seed + 17)
        + 0.17 * value_noise(h, w, 10, seed + 41)
    )
    micro = (
        0.58 * value_noise(h, w, 4, seed + 83)
        + 0.42 * value_noise(h, w, 2, seed + 131)
    )
    return np.clip(macro, 0.0, 1.0), np.clip(micro, 0.0, 1.0)


def aniso_noise(h: int, w: int, streak_div: int, scale_y: int, seed: int) -> np.ndarray:
    base = value_noise(h, max(2, w // streak_div), scale_y, seed)
    return np.repeat(base, int(math.ceil(w / base.shape[1])), axis=1)[:h, :w]


def height_to_normal_tile(h_tile: np.ndarray, strength: float) -> np.ndarray:
    # Scale per-pixel height derivative for 1024px resolution so tangent normals span crisp BC5-resilient relief
    gy, gx = np.gradient(h_tile.astype(np.float32))
    eff_strength = strength * 7.5
    nx = -gx * eff_strength
    ny = -gy * eff_strength
    nz = np.ones_like(h_tile, dtype=np.float32)
    inv = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz)
    nrm = np.empty((h_tile.shape[0], h_tile.shape[1], 3), dtype=np.float32)
    nrm[:, :, 0] = np.clip(nx * inv * 0.5 + 0.5, 0.0, 1.0)
    nrm[:, :, 1] = np.clip(ny * inv * 0.5 + 0.5, 0.0, 1.0)
    nrm[:, :, 2] = np.clip(nz * inv * 0.5 + 0.5, 0.0, 1.0)
    return nrm


def alloc_buffers(size: int = SIZE):
    albedo = np.zeros((size, size, 3), dtype=np.float32)
    normal = np.dstack([
        np.full((size, size), 0.5, dtype=np.float32),
        np.full((size, size), 0.5, dtype=np.float32),
        np.ones((size, size), dtype=np.float32),
    ])
    metal = np.zeros((size, size), dtype=np.float32)
    rough = np.full((size, size), 0.85, dtype=np.float32)
    return albedo, normal, metal, rough


def write_tile(
    bufs,
    x0: int,
    x1: int,
    y0: int,
    y1: int,
    rgb: np.ndarray,
    h_tile: np.ndarray,
    nrm_strength: float,
    r_tile: np.ndarray,
    m_tile: np.ndarray,
):
    albedo, normal, metal, rough = bufs
    albedo[y0:y1, x0:x1] = np.clip(rgb, 0.0, 1.0)
    normal[y0:y1, x0:x1] = height_to_normal_tile(h_tile, nrm_strength)
    rough[y0:y1, x0:x1] = np.clip(r_tile, 0.06, 0.98)
    metal[y0:y1, x0:x1] = np.clip(m_tile, 0.0, 1.0)


def lerp_rgb(base_rgb, var_rgb, mix_t: np.ndarray) -> np.ndarray:
    b = np.array(base_rgb, dtype=np.float32)[None, None, :]
    v = np.array(var_rgb, dtype=np.float32)[None, None, :]
    return np.clip(b + (v - b) * mix_t[:, :, None], 0.0, 1.0)


def save_family_maps(family: str, bufs) -> dict[str, str]:
    albedo, normal, metal, rough = bufs
    fam_dir = OUT_DIR / family
    fam_dir.mkdir(parents=True, exist_ok=True)

    # Flip vertically to match Blender bpy.data.images bottom-up V=0 orientation baked into all .glb UVs
    alb_u8 = np.clip(np.flipud(albedo) * 255.0 + 0.5, 0, 255).astype(np.uint8)
    nrm_u8 = np.clip(np.flipud(normal) * 255.0 + 0.5, 0, 255).astype(np.uint8)
    met_1d = np.clip(np.flipud(metal) * 255.0 + 0.5, 0, 255).astype(np.uint8)
    rgh_1d = np.clip(np.flipud(rough) * 255.0 + 0.5, 0, 255).astype(np.uint8)
    # Save grayscale maps as 24-bit RGB (R=G=B) so Open Cloud Decal upload and Roblox R-channel sampling agree
    met_u8 = np.dstack([met_1d, met_1d, met_1d])
    rgh_u8 = np.dstack([rgh_1d, rgh_1d, rgh_1d])

    paths = {
        "Albedo": (fam_dir / f"{family}_Albedo.png").relative_to(REPO_ROOT).as_posix(),
        "Normal": (fam_dir / f"{family}_Normal.png").relative_to(REPO_ROOT).as_posix(),
        "Metalness": (fam_dir / f"{family}_Metalness.png").relative_to(REPO_ROOT).as_posix(),
        "Roughness": (fam_dir / f"{family}_Roughness.png").relative_to(REPO_ROOT).as_posix(),
    }
    Image.fromarray(alb_u8, mode="RGB").save(REPO_ROOT / paths["Albedo"], optimize=True)
    Image.fromarray(nrm_u8, mode="RGB").save(REPO_ROOT / paths["Normal"], optimize=True)
    Image.fromarray(met_u8, mode="RGB").save(REPO_ROOT / paths["Metalness"], optimize=True)
    Image.fromarray(rgh_u8, mode="RGB").save(REPO_ROOT / paths["Roughness"], optimize=True)
    return paths


def craft_rust_with_edge_wear(
    th: int, tw: int, base_rgb, var_rgb, seed: int, ribs_freq: float = 0.0
) -> tuple[np.ndarray, np.ndarray, np.ndarray, np.ndarray]:
    n, micro = fbm_rich(th, tw, seed)
    yy = np.linspace(0.0, 1.0, th, dtype=np.float32)[:, None]
    xx = np.linspace(0.0, 1.0, tw, dtype=np.float32)[None, :]
    scratch_raw = aniso_noise(th, tw, 12, 6, seed + 19)
    bare_scratches = np.clip((scratch_raw - 0.77) * 5.2, 0.0, 1.0)
    flakes = np.clip((n - 0.37) * 2.1, 0.0, 1.0)
    if ribs_freq > 0.0:
        ribs = np.sin(xx * ribs_freq * math.pi) * 0.5 + 0.5
        edge = 0.72 + 0.28 * np.clip(np.sin(yy * math.pi), 0.0, 1.0)
        mix_t = np.clip((flakes * 0.62 + ribs * 0.38) * edge, 0.0, 1.0)
        h_base = ribs * 0.16
    else:
        brush = aniso_noise(th, tw, 5, 12, seed + 11)
        mix_t = np.clip(flakes * 0.58 + brush * 0.42, 0.0, 1.0)
        h_base = brush * 0.08

    rgb = lerp_rgb(base_rgb, var_rgb, mix_t)
    # Exposed bare steel scratches glint against oxidized matte iron-oxide pits
    steel_glint = np.array([0.62, 0.65, 0.70], dtype=np.float32)[None, None, :]
    rgb = rgb * (1.0 - bare_scratches[:, :, None] * 0.35) + steel_glint * (bare_scratches[:, :, None] * 0.35)
    h_tile = 0.50 + h_base - flakes * 0.18 + micro * 0.07 + bare_scratches * 0.10
    r_tile = 0.76 - bare_scratches * 0.48 + (flakes - 0.5) * 0.14 + (micro - 0.5) * 0.08
    m_tile = 0.36 + (1.0 - flakes) * 0.24 + bare_scratches * 0.58
    return rgb, h_tile, r_tile, m_tile


def build_scrap_cleaver() -> dict[str, str]:
    bufs = alloc_buffers()
    cw, rh = SIZE // 3, SIZE // 2

    # (0,0) Honed razor bevel
    th, tw = rh, cw
    n, micro = fbm_rich(th, tw, 101)
    yy = np.linspace(0.0, 1.0, th, dtype=np.float32)[:, None]
    xx = np.linspace(0.0, 1.0, tw, dtype=np.float32)[None, :]
    fine = np.sin(((xx * 2.4 + yy * 5.5) * 64.0 + n * 1.8) * math.pi) * 0.5 + 0.5
    streak = np.repeat(value_noise(max(2, th // 8), tw, 16, 104), 12, axis=0)[:th, :tw]
    mix_t = np.clip(0.35 + streak * 0.30 + fine * 0.20 + (1.0 - xx) * 0.15, 0.0, 1.0)
    rgb = lerp_rgb((0.78, 0.82, 0.88), (0.95, 0.97, 1.00), mix_t)
    h_tile = 0.50 + (fine - 0.5) * 0.09 + (streak - 0.5) * 0.07 + (micro - 0.5) * 0.03
    write_tile(bufs, 0, cw, 0, rh, rgb, h_tile, 2.8, 0.20 + (1.0 - fine) * 0.09, np.full((th, tw), 0.96, dtype=np.float32))

    # (0,1) Dark forged gunmetal flat
    n, micro = fbm_rich(SIZE - rh, cw, 202)
    th, tw = SIZE - rh, cw
    yy = np.linspace(0.0, 1.0, th, dtype=np.float32)[:, None]
    aniso = aniso_noise(th, tw, 6, 18, 207)
    fine_b = aniso_noise(th, tw, 10, 6, 221)
    dimples = value_noise(th, tw, 22, 233)
    mix_t = np.clip((aniso * 0.52 + fine_b * 0.30 + n * 0.18) * (0.78 + 0.34 * np.sin(yy * math.pi)), 0.0, 1.0)
    rgb = lerp_rgb((0.14, 0.16, 0.19), (0.28, 0.31, 0.36), mix_t)
    h_tile = 0.50 + (fine_b - 0.5) * 0.12 + (dimples - 0.5) * 0.11 + (micro - 0.5) * 0.04
    write_tile(bufs, 0, cw, rh, SIZE, rgb, h_tile, 3.1, 0.42 + (1.0 - mix_t) * 0.18, 0.86 + mix_t * 0.08)

    # (1,0) Pitted scrap rust + bare edge scratches
    rgb, h_tile, r_tile, m_tile = craft_rust_with_edge_wear(rh, cw, (0.24, 0.13, 0.09), (0.44, 0.23, 0.14), 303)
    write_tile(bufs, cw, 2 * cw, 0, rh, rgb, h_tile, 3.4, r_tile, m_tile)

    # (1,1) Dead-matte woven leather grip wrap
    th, tw = SIZE - rh, cw
    n, micro = fbm_rich(th, tw, 404)
    yy = np.linspace(0.0, 1.0, th, dtype=np.float32)[:, None]
    xx = np.linspace(0.0, 1.0, tw, dtype=np.float32)[None, :]
    weave = (np.sin(xx * 68.0 * math.pi) * np.sin(yy * 68.0 * math.pi)) * 0.5 + 0.5
    edge_ao = 1.0 - 0.38 * (np.abs(yy - 0.5) * 2.0) ** 2.0
    mix_t = np.clip((n * 0.56 + weave * 0.44) * edge_ao, 0.0, 1.0)
    rgb = lerp_rgb((0.26, 0.16, 0.10), (0.44, 0.29, 0.19), mix_t)
    h_tile = 0.50 + (weave - 0.5) * 0.18 + (micro - 0.5) * 0.08 + (n - 0.5) * 0.08
    write_tile(bufs, cw, 2 * cw, rh, SIZE, rgb, h_tile, 3.3, 0.88 + (1.0 - weave) * 0.07, np.zeros((th, tw), dtype=np.float32))

    # (2,0) Matte dark rawhide strap
    th, tw = rh, SIZE - 2 * cw
    n, micro = fbm_rich(th, tw, 505)
    grain = value_noise(th, tw, 14, 526)
    mix_t = np.clip(n * 0.55 + grain * 0.45, 0.0, 1.0)
    rgb = lerp_rgb((0.10, 0.09, 0.08), (0.20, 0.17, 0.15), mix_t)
    h_tile = 0.50 + (grain - 0.5) * 0.13 + (micro - 0.5) * 0.08
    write_tile(bufs, 2 * cw, SIZE, 0, rh, rgb, h_tile, 3.0, 0.90 + (micro - 0.5) * 0.06, np.zeros((th, tw), dtype=np.float32))

    # (2,1) Tarnished antique brass rivets
    th, tw = SIZE - rh, SIZE - 2 * cw
    n, micro = fbm_rich(th, tw, 606)
    brush = aniso_noise(th, tw, 5, 14, 637)
    mix_t = np.clip(n * 0.35 + brush * 0.65, 0.0, 1.0)
    rgb = lerp_rgb((0.58, 0.43, 0.18), (0.86, 0.69, 0.32), mix_t)
    h_tile = 0.50 + (brush - 0.5) * 0.10 + (micro - 0.5) * 0.04
    write_tile(bufs, 2 * cw, SIZE, rh, SIZE, rgb, h_tile, 2.6, 0.30 + (1.0 - mix_t) * 0.18, np.full((th, tw), 0.91, dtype=np.float32))

    return save_family_maps("ScrapCleaverBlade", bufs)


def build_firearms() -> dict[str, str]:
    bufs = alloc_buffers()
    cw, rh = SIZE // 3, SIZE // 2
    mid_c2 = 2 * cw + (SIZE - 2 * cw) // 2

    # Col 0 Row 0: Brushed barrel/slide steel
    th, tw = rh, cw
    n, micro = fbm_rich(th, tw, 101)
    yy = np.linspace(0.0, 1.0, th, dtype=np.float32)[:, None]
    xx = np.linspace(0.0, 1.0, tw, dtype=np.float32)[None, :]
    diag = np.sin((xx * 3.0 + yy * 5.0 + n * 0.8) * 40.0 * math.pi) * 0.5 + 0.5
    mix_t = np.clip((n * 0.45 + diag * 0.35 + (1.0 - xx) * 0.20) * (0.72 + 0.28 * np.sin(yy * math.pi)), 0.0, 1.0)
    rgb = lerp_rgb((0.68, 0.73, 0.79), (0.93, 0.96, 1.00), mix_t)
    h_tile = 0.50 + (diag - 0.5) * 0.09 + (micro - 0.5) * 0.04
    write_tile(bufs, 0, cw, 0, rh, rgb, h_tile, 2.7, 0.23 + (1.0 - mix_t) * 0.12, np.full((th, tw), 0.94, dtype=np.float32))

    # Col 0 Row 1: Milled parkerized gunmetal receiver
    th, tw = SIZE - rh, cw
    n, micro = fbm_rich(th, tw, 202)
    yy = np.linspace(0.0, 1.0, th, dtype=np.float32)[:, None]
    aniso = aniso_noise(th, tw, 7, 12, 207)
    wear = np.clip((aniso - 0.74) * 3.8, 0.0, 1.0)
    mix_t = np.clip((aniso * 0.62 + n * 0.38) * (0.74 + 0.32 * np.sin(yy * math.pi)), 0.0, 1.0)
    rgb = lerp_rgb((0.14, 0.16, 0.20), (0.29, 0.33, 0.39), mix_t)
    h_tile = 0.50 + (aniso - 0.5) * 0.11 + (micro - 0.5) * 0.06
    write_tile(bufs, 0, cw, rh, SIZE, rgb, h_tile, 3.0, 0.46 - wear * 0.20 + (micro - 0.5) * 0.06, 0.84 + wear * 0.12)

    # Col 1 Row 0: Scrap rust reinforcement
    rgb, h_tile, r_tile, m_tile = craft_rust_with_edge_wear(rh, cw, (0.25, 0.14, 0.10), (0.47, 0.25, 0.15), 303)
    write_tile(bufs, cw, 2 * cw, 0, rh, rgb, h_tile, 3.3, r_tile, m_tile)

    # Col 1 Row 1: Matte walnut wood stock & grip checkering
    th, tw = SIZE - rh, cw
    n, micro = fbm_rich(th, tw, 404)
    yy = np.linspace(0.0, 1.0, th, dtype=np.float32)[:, None]
    xx = np.linspace(0.0, 1.0, tw, dtype=np.float32)[None, :]
    grain = np.sin((yy * 26.0 + n * 2.6) * math.pi) * 0.5 + 0.5
    pores = aniso_noise(th, tw, 9, 4, 419)
    edge_ao = 1.0 - 0.32 * (np.abs(yy - 0.5) * 2.0) ** 2.0
    mix_t = np.clip((grain * 0.52 + pores * 0.22 + n * 0.26) * edge_ao, 0.0, 1.0)
    rgb = lerp_rgb((0.28, 0.17, 0.10), (0.49, 0.31, 0.19), mix_t)
    h_tile = 0.50 + (grain - 0.5) * 0.12 + (pores - 0.5) * 0.10 + (micro - 0.5) * 0.05
    write_tile(bufs, cw, 2 * cw, rh, SIZE, rgb, h_tile, 3.1, 0.82 + (1.0 - pores) * 0.10, np.zeros((th, tw), dtype=np.float32))

    # Col 2L Row 0: Stippled tactical polymer (matte dielectric, never glossy plastic)
    th, tw = rh, mid_c2 - 2 * cw
    n, micro = fbm_rich(th, tw, 505)
    stipple = value_noise(th, tw, 3, 528)
    mix_t = np.clip(n * 0.50 + stipple * 0.50, 0.0, 1.0)
    rgb = lerp_rgb((0.09, 0.10, 0.12), (0.19, 0.21, 0.24), mix_t)
    h_tile = 0.50 + (stipple - 0.5) * 0.16 + (micro - 0.5) * 0.09
    write_tile(bufs, 2 * cw, mid_c2, 0, rh, rgb, h_tile, 3.4, 0.88 + (1.0 - stipple) * 0.07, np.zeros((th, tw), dtype=np.float32))

    # Col 2R Row 0: Ribbed 12ga shotgun shell hull
    th, tw = rh, SIZE - mid_c2
    n, micro = fbm_rich(th, tw, 555)
    xx = np.linspace(0.0, 1.0, tw, dtype=np.float32)[None, :]
    ribs = np.sin(xx * 48.0 * math.pi) * 0.5 + 0.5
    mix_t = np.clip(n * 0.55 + ribs * 0.45, 0.0, 1.0)
    rgb = lerp_rgb((0.52, 0.11, 0.12), (0.82, 0.20, 0.18), mix_t)
    h_tile = 0.50 + (ribs - 0.5) * 0.14 + (micro - 0.5) * 0.04
    write_tile(bufs, mid_c2, SIZE, 0, rh, rgb, h_tile, 2.8, 0.64 + (1.0 - ribs) * 0.12, np.zeros((th, tw), dtype=np.float32))

    # Col 2 Row 1: Brass cartridge/hardware
    th, tw = SIZE - rh, SIZE - 2 * cw
    n, micro = fbm_rich(th, tw, 606)
    brush = aniso_noise(th, tw, 5, 12, 637)
    mix_t = np.clip(n * 0.35 + brush * 0.65, 0.0, 1.0)
    rgb = lerp_rgb((0.58, 0.43, 0.17), (0.88, 0.71, 0.33), mix_t)
    h_tile = 0.50 + (brush - 0.5) * 0.09 + (micro - 0.5) * 0.04
    write_tile(bufs, 2 * cw, SIZE, rh, SIZE, rgb, h_tile, 2.5, 0.28 + (1.0 - mix_t) * 0.14, np.full((th, tw), 0.92, dtype=np.float32))

    return save_family_maps("Firearms", bufs)


def build_mutant_beast() -> dict[str, str]:
    bufs = alloc_buffers()
    cw, rh = SIZE // 3, SIZE // 2
    mid_c1 = cw + cw // 2
    mid_c2 = 2 * cw + (SIZE - 2 * cw) // 2

    # Col 0 Row 0: Scarred necrotic hide (coarse matte dermal pores + raised claw scars)
    th, tw = rh, cw
    n, micro = fbm_rich(th, tw, 101)
    yy = np.linspace(0.0, 1.0, th, dtype=np.float32)[:, None]
    xx = np.linspace(0.0, 1.0, tw, dtype=np.float32)[None, :]
    fibers = np.sin((yy * 34.0 + n * 3.2) * math.pi) * 0.5 + 0.5
    pores = value_noise(th, tw, 5, 113)
    scar = np.exp(-(((xx * 1.4 - yy + 0.2) * 7.5) ** 2.0))
    mix_t = np.clip(n * 0.45 + fibers * 0.35 + scar * 0.45, 0.0, 1.0)
    rgb = lerp_rgb((0.09, 0.07, 0.08), (0.26, 0.12, 0.13), mix_t)
    h_tile = 0.50 + (pores - 0.5) * 0.15 + (fibers - 0.5) * 0.08 + scar * 0.18 + (micro - 0.5) * 0.07
    write_tile(bufs, 0, cw, 0, rh, rgb, h_tile, 3.6, 0.80 - scar * 0.24 + (1.0 - pores) * 0.10, np.zeros((th, tw), dtype=np.float32))

    # Col 0 Row 1: Wet torn crimson muscle bundles (glossy wet organic sheen, zero metalness)
    th, tw = SIZE - rh, cw
    n, micro = fbm_rich(th, tw, 202)
    xx = np.linspace(0.0, 1.0, tw, dtype=np.float32)[None, :]
    sinew = np.sin((xx * 28.0 + n * 2.8) * math.pi) * 0.5 + 0.5
    fine_s = np.sin((xx * 84.0 + micro * 1.4) * math.pi) * 0.5 + 0.5
    mix_t = np.clip(sinew * 0.60 + n * 0.40, 0.0, 1.0)
    rgb = lerp_rgb((0.24, 0.05, 0.06), (0.56, 0.13, 0.12), mix_t)
    h_tile = 0.50 + (sinew - 0.5) * 0.20 + (fine_s - 0.5) * 0.07
    write_tile(bufs, 0, cw, rh, SIZE, rgb, h_tile, 3.5, 0.20 + (1.0 - sinew) * 0.14, np.zeros((th, tw), dtype=np.float32))

    # Col 1 Row 0: Rusted corrugated scrap armor + bare edge scratches
    rgb, h_tile, r_tile, m_tile = craft_rust_with_edge_wear(rh, cw, (0.22, 0.13, 0.09), (0.54, 0.30, 0.18), 303, ribs_freq=22.0)
    write_tile(bufs, cw, 2 * cw, 0, rh, rgb, h_tile, 3.6, r_tile, m_tile)

    # Col 1L Row 1: Striated blood-stained mutant bone/horn
    th, tw = SIZE - rh, mid_c1 - cw
    n, micro = fbm_rich(th, tw, 404)
    yy = np.linspace(0.0, 1.0, th, dtype=np.float32)[:, None]
    striations = np.sin((yy * 46.0 + n * 1.8) * math.pi) * 0.5 + 0.5
    blood_root = np.clip(yy * 1.15, 0.0, 1.0)
    mix_t = np.clip((0.30 + striations * 0.35 + n * 0.35) * blood_root, 0.0, 1.0)
    rgb = lerp_rgb((0.36, 0.18, 0.15), (0.88, 0.84, 0.74), mix_t)
    h_tile = 0.50 + (striations - 0.5) * 0.16 + (micro - 0.5) * 0.07
    write_tile(bufs, cw, mid_c1, rh, SIZE, rgb, h_tile, 3.2, 0.64 + (1.0 - striations) * 0.16, np.zeros((th, tw), dtype=np.float32))

    # Col 1R Row 1: Dark iron chain & rebar clamps
    th, tw = SIZE - rh, 2 * cw - mid_c1
    n, micro = fbm_rich(th, tw, 454)
    yy = np.linspace(0.0, 1.0, th, dtype=np.float32)[:, None]
    xx = np.linspace(0.0, 1.0, tw, dtype=np.float32)[None, :]
    links = (np.sin(xx * 32.0 * math.pi) ** 2.0) * (np.sin(yy * 32.0 * math.pi) ** 2.0)
    mix_t = np.clip(n * 0.55 + links * 0.45, 0.0, 1.0)
    rgb = lerp_rgb((0.14, 0.13, 0.13), (0.38, 0.36, 0.34), mix_t)
    h_tile = 0.50 + (links - 0.5) * 0.22 + (micro - 0.5) * 0.06
    write_tile(bufs, mid_c1, 2 * cw, rh, SIZE, rgb, h_tile, 3.4, 0.42 + (1.0 - links) * 0.22, 0.74 + links * 0.18)

    # Col 2 pulsing wet bio-organs (Crimson Core, Acid Boil, Cyan Sinew, Feral Eye)
    organ_specs = [
        (2 * cw, mid_c2, 0, rh, (0.26, 0.04, 0.05), (1.00, 0.24, 0.18), 0.18, 505),
        (mid_c2, SIZE, 0, rh, (0.12, 0.22, 0.04), (0.68, 0.98, 0.18), 0.16, 555),
        (2 * cw, mid_c2, rh, SIZE, (0.06, 0.16, 0.24), (0.24, 0.82, 1.00), 0.18, 606),
        (mid_c2, SIZE, rh, SIZE, (0.35, 0.10, 0.04), (1.00, 0.62, 0.14), 0.12, 656),
    ]
    for x0, x1, y0, y1, b_rgb, v_rgb, r_base, seed in organ_specs:
        th, tw = y1 - y0, x1 - x0
        n, micro = fbm_rich(th, tw, seed)
        yy = np.linspace(0.0, 1.0, th, dtype=np.float32)[:, None]
        xx = np.linspace(0.0, 1.0, tw, dtype=np.float32)[None, :]
        veins = np.abs(np.sin((xx * 10.0 + n * 3.6) * math.pi)) * np.abs(np.sin((yy * 10.0 + n * 3.2) * math.pi))
        glow_dome = np.clip(np.sin(xx * math.pi), 0.0, 1.0) ** 0.55
        mix_t = np.clip(veins * glow_dome * 0.90 + n * 0.18, 0.0, 1.0)
        rgb = lerp_rgb(b_rgb, v_rgb, mix_t)
        h_tile = 0.50 + (1.0 - veins) * 0.18 + (micro - 0.5) * 0.04
        write_tile(bufs, x0, x1, y0, y1, rgb, h_tile, 3.2, r_base + veins * 0.10, np.zeros((th, tw), dtype=np.float32))

    return save_family_maps("MutantBeast", bufs)


def build_monster_carve_drops() -> dict[str, str]:
    # Exact 8-subtile parity with original Monsters_Albedo.png used by StalkerSinew_T1 & BehemothCoreShard_T2
    bufs = alloc_buffers()
    cw, rh = SIZE // 3, SIZE // 2
    mid_c1 = cw + cw // 2
    mid_c2 = 2 * cw + (SIZE - 2 * cw) // 2

    # bpy y=0..rh (PIL_row1): DarkAlloy (c0), CopperFrame (c1), CrimsonCore (c2L), AcidGland (c2R)
    th, tw = rh, cw
    n, micro = fbm_rich(th, tw, 801)
    aniso = aniso_noise(th, tw, 6, 12, 809)
    mix_t = np.clip(aniso * 0.6 + n * 0.4, 0.0, 1.0)
    write_tile(bufs, 0, cw, 0, rh, lerp_rgb((0.11, 0.14, 0.17), (0.23, 0.27, 0.32), mix_t), 0.5 + (aniso - 0.5) * 0.12 + (micro - 0.5) * 0.05, 2.9, 0.44 + (1.0 - mix_t) * 0.14, np.full((th, tw), 0.86, dtype=np.float32))

    n, micro = fbm_rich(th, cw, 811)
    brush = aniso_noise(th, cw, 5, 10, 819)
    mix_t = np.clip(brush * 0.58 + n * 0.42, 0.0, 1.0)
    write_tile(bufs, cw, 2 * cw, 0, rh, lerp_rgb((0.44, 0.32, 0.18), (0.74, 0.57, 0.35), mix_t), 0.5 + (brush - 0.5) * 0.12 + (micro - 0.5) * 0.05, 2.9, 0.40 + (1.0 - mix_t) * 0.16, np.full((th, cw), 0.76, dtype=np.float32))

    # bpy y=rh..SIZE (PIL_row0): BrushedSteel (c0), IvoryChitin (c1L), Brass (c1R), CyanSinew (c2L), AmberOptic (c2R)
    th2 = SIZE - rh
    n, micro = fbm_rich(th2, cw, 821)
    aniso = aniso_noise(th2, cw, 7, 14, 829)
    mix_t = np.clip(aniso * 0.6 + n * 0.4, 0.0, 1.0)
    write_tile(bufs, 0, cw, rh, SIZE, lerp_rgb((0.38, 0.43, 0.49), (0.63, 0.68, 0.75), mix_t), 0.5 + (aniso - 0.5) * 0.10 + (micro - 0.5) * 0.04, 2.8, 0.28 + (1.0 - mix_t) * 0.12, np.full((th2, cw), 0.92, dtype=np.float32))

    tw_1l = mid_c1 - cw
    n, micro = fbm_rich(th2, tw_1l, 831)
    yy = np.linspace(0.0, 1.0, th2, dtype=np.float32)[:, None]
    stri = np.sin((yy * 38.0 + n * 1.8) * math.pi) * 0.5 + 0.5
    mix_t = np.clip(stri * 0.55 + n * 0.45, 0.0, 1.0)
    write_tile(bufs, cw, mid_c1, rh, SIZE, lerp_rgb((0.58, 0.55, 0.48), (0.85, 0.82, 0.73), mix_t), 0.5 + (stri - 0.5) * 0.15 + (micro - 0.5) * 0.06, 3.1, 0.58 + (1.0 - stri) * 0.16, np.zeros((th2, tw_1l), dtype=np.float32))

    tw_1r = 2 * cw - mid_c1
    n, micro = fbm_rich(th2, tw_1r, 841)
    brush = aniso_noise(th2, tw_1r, 5, 12, 849)
    mix_t = np.clip(brush * 0.6 + n * 0.4, 0.0, 1.0)
    write_tile(bufs, mid_c1, 2 * cw, rh, SIZE, lerp_rgb((0.55, 0.41, 0.15), (0.86, 0.67, 0.30), mix_t), 0.5 + (brush - 0.5) * 0.10 + (micro - 0.5) * 0.04, 2.6, 0.30 + (1.0 - mix_t) * 0.14, np.full((th2, tw_1r), 0.90, dtype=np.float32))

    organ_drops = [
        (2 * cw, mid_c2, 0, rh, (0.28, 0.06, 0.06), (0.94, 0.25, 0.20), 0.18, 851),
        (mid_c2, SIZE, 0, rh, (0.15, 0.24, 0.05), (0.66, 0.95, 0.20), 0.18, 861),
        (2 * cw, mid_c2, rh, SIZE, (0.06, 0.18, 0.26), (0.25, 0.82, 1.00), 0.18, 871),
        (mid_c2, SIZE, rh, SIZE, (0.32, 0.16, 0.04), (0.94, 0.62, 0.16), 0.15, 881),
    ]
    for x0, x1, y0, y1, b_rgb, v_rgb, r_base, seed in organ_drops:
        th_o, tw_o = y1 - y0, x1 - x0
        n, micro = fbm_rich(th_o, tw_o, seed)
        yy = np.linspace(0.0, 1.0, th_o, dtype=np.float32)[:, None]
        xx = np.linspace(0.0, 1.0, tw_o, dtype=np.float32)[None, :]
        facets = np.abs(np.sin((xx * 11.0 + n * 3.2) * math.pi)) * np.abs(np.sin((yy * 11.0 + n * 3.0) * math.pi))
        dome = np.clip(np.sin(xx * math.pi), 0.0, 1.0) ** 0.55
        mix_t = np.clip(facets * dome * 0.88 + n * 0.18, 0.0, 1.0)
        write_tile(bufs, x0, x1, y0, y1, lerp_rgb(b_rgb, v_rgb, mix_t), 0.5 + (facets - 0.5) * 0.20 + (micro - 0.5) * 0.05, 3.3, r_base + (1.0 - facets) * 0.10, np.zeros((th_o, tw_o), dtype=np.float32))

    return save_family_maps("MonsterCarveDrops", bufs)


def build_medical_gear() -> dict[str, str]:
    bufs = alloc_buffers()
    cw, rh = SIZE // 3, SIZE // 2

    # (0,0) Dead-matte woven cotton medical gauze
    th, tw = rh, cw
    n, micro = fbm_rich(th, tw, 11)
    yy = np.linspace(0.0, 1.0, th, dtype=np.float32)[:, None]
    xx = np.linspace(0.0, 1.0, tw, dtype=np.float32)[None, :]
    weave = (np.sin(xx * 88.0 * math.pi) ** 2 + np.sin(yy * 88.0 * math.pi) ** 2) * 0.25
    mix_t = np.clip(n * 0.45 + weave + 0.25, 0.0, 1.0)
    write_tile(bufs, 0, cw, 0, rh, lerp_rgb((0.76, 0.75, 0.70), (0.95, 0.94, 0.90), mix_t), 0.5 + weave * 0.34 + (micro - 0.5) * 0.09, 3.4, 0.93 + (0.5 - weave) * 0.05, np.zeros((th, tw), dtype=np.float32))

    # (0,1) Olive powder-coated metal medkit case with chipped edge scratches
    th2 = SIZE - rh
    n, micro = fbm_rich(th2, cw, 22)
    coat = value_noise(th2, cw, 5, 29)
    scratch = np.clip((aniso_noise(th2, cw, 10, 5, 37) - 0.79) * 5.0, 0.0, 1.0)
    rgb = lerp_rgb((0.19, 0.25, 0.18), (0.32, 0.40, 0.29), n)
    rgb = rgb * (1.0 - scratch[:, :, None] * 0.30) + np.array([0.58, 0.62, 0.65], dtype=np.float32)[None, None, :] * (scratch[:, :, None] * 0.30)
    write_tile(bufs, 0, cw, rh, SIZE, rgb, 0.5 + (coat - 0.5) * 0.11 + scratch * 0.09 + (micro - 0.5) * 0.06, 3.0, 0.72 - scratch * 0.42 + (micro - 0.5) * 0.08, 0.10 + scratch * 0.80)

    # (1,0) Matte painted red cross insignia
    n, micro = fbm_rich(rh, cw, 33)
    coat = value_noise(rh, cw, 6, 39)
    write_tile(bufs, cw, 2 * cw, 0, rh, lerp_rgb((0.58, 0.11, 0.12), (0.86, 0.18, 0.19), n), 0.5 + (coat - 0.5) * 0.09 + (micro - 0.5) * 0.05, 2.5, 0.68 + (micro - 0.5) * 0.10, np.zeros((rh, cw), dtype=np.float32))

    # (1,1) Splint natural timber slats
    n, micro = fbm_rich(th2, cw, 44)
    yy = np.linspace(0.0, 1.0, th2, dtype=np.float32)[:, None]
    grain = np.sin((yy * 24.0 + n * 2.0) * math.pi) * 0.5 + 0.5
    fibers = aniso_noise(th2, cw, 8, 4, 49)
    mix_t = np.clip(grain * 0.65 + n * 0.35, 0.0, 1.0)
    write_tile(bufs, cw, 2 * cw, rh, SIZE, lerp_rgb((0.48, 0.34, 0.20), (0.72, 0.54, 0.34), mix_t), 0.5 + (grain - 0.5) * 0.14 + (fibers - 0.5) * 0.10 + (micro - 0.5) * 0.05, 3.2, 0.85 + (1.0 - grain) * 0.09, np.zeros((th2, cw), dtype=np.float32))

    # (2,0) Brushed stainless alloy latches
    tw3 = SIZE - 2 * cw
    n, micro = fbm_rich(rh, tw3, 55)
    aniso = aniso_noise(rh, tw3, 6, 12, 64)
    mix_t = np.clip(aniso * 0.65 + n * 0.35, 0.0, 1.0)
    write_tile(bufs, 2 * cw, SIZE, 0, rh, lerp_rgb((0.56, 0.60, 0.65), (0.86, 0.90, 0.95), mix_t), 0.5 + (aniso - 0.5) * 0.10 + (micro - 0.5) * 0.04, 2.6, 0.26 + (1.0 - mix_t) * 0.12, np.full((rh, tw3), 0.92, dtype=np.float32))

    # (2,1) Woven nylon webbing strap
    n, micro = fbm_rich(th2, tw3, 66)
    yy = np.linspace(0.0, 1.0, th2, dtype=np.float32)[:, None]
    ribs = np.sin(yy * 96.0 * math.pi) * 0.5 + 0.5
    write_tile(bufs, 2 * cw, SIZE, rh, SIZE, lerp_rgb((0.11, 0.12, 0.14), (0.22, 0.24, 0.27), n), 0.5 + (ribs - 0.5) * 0.16 + (micro - 0.5) * 0.06, 3.2, 0.88 + (1.0 - ribs) * 0.06, np.zeros((th2, tw3), dtype=np.float32))

    return save_family_maps("MedicalGear", bufs)


def build_frontier_fort() -> dict[str, str]:
    bufs = alloc_buffers()
    cw, rh = SIZE // 3, SIZE // 2
    mid_c2 = 2 * cw + (SIZE - 2 * cw) // 2

    # (0,0) Corrugated galvanized wall steel with lower grime
    th, tw = rh, cw
    n, micro = fbm_rich(th, tw, 101)
    yy = np.linspace(0.0, 1.0, th, dtype=np.float32)[:, None]
    xx = np.linspace(0.0, 1.0, tw, dtype=np.float32)[None, :]
    ribs = np.sin(xx * 26.0 * math.pi) * 0.5 + 0.5
    grime = 0.68 + 0.32 * yy
    mix_t = np.clip((ribs * 0.58 + n * 0.42) * grime, 0.0, 1.0)
    write_tile(bufs, 0, cw, 0, rh, lerp_rgb((0.22, 0.25, 0.29), (0.42, 0.46, 0.52), mix_t), 0.5 + (ribs - 0.5) * 0.24 + (micro - 0.5) * 0.06, 3.5, 0.46 + (1.0 - grime) * 0.28 + (micro - 0.5) * 0.08, 0.84 - (1.0 - grime) * 0.25)

    # (0,1) Heavy structural I-beam dark girder steel
    th2 = SIZE - rh
    n, micro = fbm_rich(th2, cw, 202)
    aniso = aniso_noise(th2, cw, 6, 10, 213)
    wear = np.clip((aniso - 0.76) * 4.2, 0.0, 1.0)
    write_tile(bufs, 0, cw, rh, SIZE, lerp_rgb((0.12, 0.14, 0.17), (0.24, 0.27, 0.32), np.clip(n * 0.6 + aniso * 0.4, 0.0, 1.0)), 0.5 + (aniso - 0.5) * 0.11 + (micro - 0.5) * 0.06, 3.0, 0.52 - wear * 0.22, 0.86 + wear * 0.10)

    # (1,0) Rusted blast-door plate + edge scratches
    rgb, h_tile, r_tile, m_tile = craft_rust_with_edge_wear(rh, cw, (0.28, 0.16, 0.11), (0.52, 0.28, 0.17), 303)
    write_tile(bufs, cw, 2 * cw, 0, rh, rgb, h_tile, 3.5, r_tile, m_tile)

    # (1,1) Dead-matte poured bunker concrete with aggregate pockmarks
    n, micro = fbm_rich(th2, cw, 404)
    pock = value_noise(th2, cw, 8, 409)
    cracks = np.clip(1.0 - np.abs(n - 0.48) * 14.0, 0.0, 1.0)
    mix_t = np.clip(n * 0.60 + pock * 0.40, 0.0, 1.0)
    write_tile(bufs, cw, 2 * cw, rh, SIZE, lerp_rgb((0.34, 0.35, 0.34), (0.54, 0.55, 0.53), mix_t) * (1.0 - cracks[:, :, None] * 0.18), 0.5 + (pock - 0.5) * 0.16 - cracks * 0.16 + (micro - 0.5) * 0.10, 3.5, 0.92 + (micro - 0.5) * 0.05, np.zeros((th2, cw), dtype=np.float32))

    # (2,0) Rough sawn deck timber planks
    tw3 = SIZE - 2 * cw
    n, micro = fbm_rich(rh, tw3, 505)
    yy = np.linspace(0.0, 1.0, rh, dtype=np.float32)[:, None]
    planks = np.sin(yy * 12.0 * math.pi) ** 2
    grain = aniso_noise(rh, tw3, 9, 4, 517)
    mix_t = np.clip(n * 0.55 + planks * 0.45, 0.0, 1.0)
    write_tile(bufs, 2 * cw, SIZE, 0, rh, lerp_rgb((0.30, 0.20, 0.12), (0.48, 0.33, 0.20), mix_t), 0.5 + (planks - 0.5) * 0.18 + (grain - 0.5) * 0.11 + (micro - 0.5) * 0.05, 3.3, 0.86 + (1.0 - planks) * 0.08, np.zeros((rh, tw3), dtype=np.float32))

    # (2L,1) Chipped hazard stripe paint over steel curb
    tw_2l = mid_c2 - 2 * cw
    n, micro = fbm_rich(th2, tw_2l, 606)
    yy = np.linspace(0.0, 1.0, th2, dtype=np.float32)[:, None]
    xx = np.linspace(0.0, 1.0, tw_2l, dtype=np.float32)[None, :]
    stripes = (np.sin((xx + yy) * 12.0 * math.pi) > 0.0).astype(np.float32)
    chips = np.clip((n - 0.68) * 4.0, 0.0, 1.0)
    mix_t = np.clip(stripes * (1.0 - chips * 0.6) * 0.85 + n * 0.15, 0.0, 1.0)
    write_tile(bufs, 2 * cw, mid_c2, rh, SIZE, lerp_rgb((0.12, 0.12, 0.12), (0.86, 0.64, 0.16), mix_t), 0.5 + stripes * 0.06 - chips * 0.12 + (micro - 0.5) * 0.06, 2.9, 0.62 + chips * 0.18, 0.15 + chips * 0.70)

    # (2R,1) Searchlight glass lens
    tw_2r = SIZE - mid_c2
    n, micro = fbm_rich(th2, tw_2r, 656)
    xx = np.linspace(0.0, 1.0, tw_2r, dtype=np.float32)[None, :]
    fres = np.sin(xx * 24.0 * math.pi) * 0.5 + 0.5
    mix_t = np.clip(0.35 + 0.65 * np.clip(np.sin(xx * math.pi), 0.0, 1.0) + (n - 0.5) * 0.05, 0.0, 1.0)
    write_tile(bufs, mid_c2, SIZE, rh, SIZE, lerp_rgb((0.72, 0.66, 0.48), (1.00, 0.96, 0.82), mix_t), 0.5 + (fres - 0.5) * 0.08 + (micro - 0.5) * 0.02, 2.2, np.full((th2, tw_2r), 0.14, dtype=np.float32), np.full((th2, tw_2r), 0.08, dtype=np.float32))

    return save_family_maps("FrontierFort", bufs)


def build_jakarta_rock() -> dict[str, str]:
    bufs = alloc_buffers()
    cw, rh = SIZE // 3, SIZE // 2
    mid_c2 = 2 * cw + (SIZE - 2 * cw) // 2

    # (0,0) Ciliwung river cliff sedimentary/andesite stone
    th, tw = rh, cw
    n, micro = fbm_rich(th, tw, 711)
    yy = np.linspace(0.0, 1.0, th, dtype=np.float32)[:, None]
    bands = np.sin((yy * 16.0 + n * 2.2) * math.pi) * 0.5 + 0.5
    cracks = np.clip(1.0 - np.abs(value_noise(th, tw, 14, 719) - 0.50) * 12.0, 0.0, 1.0)
    mix_t = np.clip(bands * 0.55 + n * 0.45, 0.0, 1.0)
    write_tile(bufs, 0, cw, 0, rh, lerp_rgb((0.28, 0.24, 0.20), (0.49, 0.44, 0.37), mix_t) * (1.0 - cracks[:, :, None] * 0.24), 0.5 + (bands - 0.5) * 0.18 - cracks * 0.20 + (micro - 0.5) * 0.10, 3.6, 0.90 + (micro - 0.5) * 0.06, np.zeros((th, tw), dtype=np.float32))

    # (0,1) Tropical moss & jungle lichen
    th2 = SIZE - rh
    n, micro = fbm_rich(th2, cw, 722)
    clumps = np.clip((n - 0.30) * 1.8, 0.0, 1.0)
    tufts = value_noise(th2, cw, 5, 729)
    write_tile(bufs, 0, cw, rh, SIZE, lerp_rgb((0.16, 0.28, 0.14), (0.34, 0.48, 0.24), clumps), 0.5 + clumps * 0.16 + (tufts - 0.5) * 0.14 + (micro - 0.5) * 0.09, 3.5, 0.94 + (micro - 0.5) * 0.04, np.zeros((th2, cw), dtype=np.float32))

    # (1,0) Ring 3 Ground Zero fractured volcanic basalt columns
    n, micro = fbm_rich(rh, cw, 733)
    xx = np.linspace(0.0, 1.0, cw, dtype=np.float32)[None, :]
    cols = np.abs(np.sin(xx * 18.0 * math.pi))
    mix_t = np.clip(cols * 0.48 + n * 0.52, 0.0, 1.0)
    write_tile(bufs, cw, 2 * cw, 0, rh, lerp_rgb((0.11, 0.11, 0.13), (0.25, 0.25, 0.29), mix_t), 0.5 + (cols - 0.5) * 0.22 + (n - 0.5) * 0.12 + (micro - 0.5) * 0.08, 3.6, 0.80 + (1.0 - cols) * 0.12, np.full((rh, cw), 0.06, dtype=np.float32))

    # (1,1) Cracked cooling magma fissures
    n, micro = fbm_rich(th2, cw, 744)
    cracks = np.clip(1.0 - np.abs(n - 0.50) * 7.5, 0.0, 1.0)
    write_tile(bufs, cw, 2 * cw, rh, SIZE, lerp_rgb((0.18, 0.12, 0.10), (0.96, 0.36, 0.12), cracks), 0.5 - cracks * 0.22 + (micro - 0.5) * 0.10, 3.5, 0.84 - cracks * 0.46, np.zeros((th2, cw), dtype=np.float32))

    # (2,0) DuelTestDummy coarse jute burlap weave (dead-matte zero plastic!)
    tw3 = SIZE - 2 * cw
    n, micro = fbm_rich(rh, tw3, 755)
    yy = np.linspace(0.0, 1.0, rh, dtype=np.float32)[:, None]
    xx = np.linspace(0.0, 1.0, tw3, dtype=np.float32)[None, :]
    weave = (np.sin(xx * 72.0 * math.pi) ** 2 + np.sin(yy * 72.0 * math.pi) ** 2) * 0.28
    mix_t = np.clip(weave + n * 0.52, 0.0, 1.0)
    write_tile(bufs, 2 * cw, SIZE, 0, rh, lerp_rgb((0.48, 0.39, 0.26), (0.68, 0.58, 0.42), mix_t), 0.5 + weave * 0.36 + (micro - 0.5) * 0.10, 3.6, 0.95 + (0.5 - weave) * 0.04, np.zeros((rh, tw3), dtype=np.float32))

    # (2L,1) Dummy splintered timber post
    tw_2l = mid_c2 - 2 * cw
    n, micro = fbm_rich(th2, tw_2l, 766)
    yy = np.linspace(0.0, 1.0, th2, dtype=np.float32)[:, None]
    planks = np.sin((yy * 18.0 + n * 1.2) * math.pi) ** 2
    grain = aniso_noise(th2, tw_2l, 8, 4, 771)
    mix_t = np.clip(planks * 0.5 + n * 0.5, 0.0, 1.0)
    write_tile(bufs, 2 * cw, mid_c2, rh, SIZE, lerp_rgb((0.32, 0.21, 0.12), (0.52, 0.36, 0.22), mix_t), 0.5 + (planks - 0.5) * 0.16 + (grain - 0.5) * 0.11 + (micro - 0.5) * 0.05, 3.3, 0.87 + (1.0 - planks) * 0.08, np.zeros((th2, tw_2l), dtype=np.float32))

    # (2R,1) Dummy bullseye painted scrap iron target plate with sword slash gouges
    tw_2r = SIZE - mid_c2
    n, micro = fbm_rich(th2, tw_2r, 777)
    yy = np.linspace(0.0, 1.0, th2, dtype=np.float32)[:, None]
    xx = np.linspace(0.0, 1.0, tw_2r, dtype=np.float32)[None, :]
    ring = np.hypot(xx - 0.5, yy - 0.5)
    bullseye = (np.sin(ring * 18.0 * math.pi) > 0.0).astype(np.float32)
    gouge = np.clip((aniso_noise(th2, tw_2r, 11, 5, 789) - 0.78) * 5.0, 0.0, 1.0)
    mix_t = np.clip(bullseye * 0.72 + n * 0.28, 0.0, 1.0)
    rgb = lerp_rgb((0.28, 0.26, 0.25), (0.78, 0.20, 0.16), mix_t)
    rgb = rgb * (1.0 - gouge[:, :, None] * 0.35) + np.array([0.65, 0.67, 0.72], dtype=np.float32)[None, None, :] * (gouge[:, :, None] * 0.35)
    write_tile(bufs, mid_c2, SIZE, rh, SIZE, rgb, 0.5 + bullseye * 0.05 - gouge * 0.14 + (micro - 0.5) * 0.07, 3.2, 0.68 - gouge * 0.40, 0.30 + (1.0 - bullseye) * 0.35 + gouge * 0.62)

    return save_family_maps("JakartaRock", bufs)


def build_jakarta_highrise() -> dict[str, str]:
    bufs = alloc_buffers()
    cw, rh = SIZE // 3, SIZE // 2
    mid_c2 = 2 * cw + (SIZE - 2 * cw) // 2

    # (0,0) Architectural dark-teal curtain-wall glass panes + aluminum mullions + shattered void panes
    th, tw = rh, cw
    n, micro = fbm_rich(th, tw, 811)
    yy = np.linspace(0.0, 1.0, th, dtype=np.float32)[:, None]
    xx = np.linspace(0.0, 1.0, tw, dtype=np.float32)[None, :]
    mull_x = (np.abs(np.sin(xx * 6.0 * math.pi)) < 0.085).astype(np.float32)
    mull_y = (np.abs(np.sin(yy * 8.0 * math.pi)) < 0.075).astype(np.float32)
    mull = np.maximum(mull_x, mull_y)
    pane_ix = np.floor(xx * 6.0).astype(np.int32)
    pane_iy = np.floor(yy * 8.0).astype(np.int32)
    pane_hash = ((pane_ix * 73 + pane_iy * 137 + 19) % 17).astype(np.float32) / 17.0
    broken_pane = ((pane_hash > 0.80) & (mull < 0.5)).astype(np.float32)
    sheen = np.clip(0.5 + 0.5 * np.sin((xx * 1.4 + yy * 0.9) * math.pi * 2.0), 0.0, 1.0)
    grime = np.clip(n * 0.45 + (1.0 - yy) * 0.30 + sheen * 0.25, 0.0, 1.0)
    glass_rgb = lerp_rgb((0.07, 0.13, 0.16), (0.17, 0.27, 0.32), grime) * (0.85 + 0.30 * pane_hash[:, :, None])
    void_rgb = lerp_rgb((0.03, 0.04, 0.05), (0.08, 0.09, 0.10), micro)
    glass_rgb = glass_rgb * (1.0 - broken_pane[:, :, None]) + void_rgb * broken_pane[:, :, None]
    frame_rgb = lerp_rgb((0.20, 0.22, 0.25), (0.38, 0.41, 0.45), n)
    rgb = np.clip(glass_rgb * (1.0 - mull[:, :, None]) + frame_rgb * mull[:, :, None], 0.0, 1.0)
    h_tile = 0.5 + mull * 0.22 - broken_pane * 0.20 + (micro - 0.5) * 0.02
    r_tile = np.where(mull > 0.5, 0.40, np.where(broken_pane > 0.5, 0.88, np.clip(0.11 + n * 0.14, 0.08, 0.32)))
    m_tile = np.where(mull > 0.5, 0.86, np.where(broken_pane > 0.5, 0.0, 0.34))
    write_tile(bufs, 0, cw, 0, rh, rgb, h_tile, 3.0, r_tile, m_tile)

    # (0,1) Brutalist poured concrete facade with tropical rain streaks and damp moss
    th2 = SIZE - rh
    n, micro = fbm_rich(th2, cw, 822)
    yy = np.linspace(0.0, 1.0, th2, dtype=np.float32)[:, None]
    drips = aniso_noise(th2, cw, 10, 18, 827)
    moss = np.clip((n * 0.65 + (1.0 - yy) * 0.45 - 0.52) * 2.6, 0.0, 1.0)
    conc_rgb = lerp_rgb((0.36, 0.37, 0.36), (0.58, 0.59, 0.57), np.clip(n * 0.6 + drips * 0.4, 0.0, 1.0))
    moss_rgb = lerp_rgb((0.18, 0.27, 0.15), (0.29, 0.39, 0.21), n)
    rgb = conc_rgb * (1.0 - moss[:, :, None] * 0.78) + moss_rgb * (moss[:, :, None] * 0.78)
    write_tile(bufs, 0, cw, rh, SIZE, rgb, 0.5 + (drips - 0.5) * 0.12 + moss * 0.10 + (micro - 0.5) * 0.10, 3.4, 0.90 + moss * 0.06, np.zeros((th2, cw), dtype=np.float32))

    # (1,0) Dark bronze anodized sun-louvre & structural steel trim
    n, micro = fbm_rich(rh, cw, 833)
    yy = np.linspace(0.0, 1.0, rh, dtype=np.float32)[:, None]
    slats = np.sin(yy * 28.0 * math.pi) * 0.5 + 0.5
    aniso = aniso_noise(rh, cw, 6, 10, 839)
    mix_t = np.clip(slats * 0.55 + aniso * 0.45, 0.0, 1.0)
    write_tile(bufs, cw, 2 * cw, 0, rh, lerp_rgb((0.14, 0.13, 0.12), (0.30, 0.27, 0.24), mix_t), 0.5 + (slats - 0.5) * 0.24 + (micro - 0.5) * 0.05, 3.3, 0.38 + (1.0 - slats) * 0.18, np.full((rh, cw), 0.84, dtype=np.float32))

    # (1,1) Weathered dark granite lobby drop-off pillars & stone tiles
    n, micro = fbm_rich(th2, cw, 844)
    yy = np.linspace(0.0, 1.0, th2, dtype=np.float32)[:, None]
    xx = np.linspace(0.0, 1.0, cw, dtype=np.float32)[None, :]
    grout = np.maximum((np.abs(np.sin(xx * 4.0 * math.pi)) < 0.05).astype(np.float32), (np.abs(np.sin(yy * 4.0 * math.pi)) < 0.05).astype(np.float32))
    dust = np.clip((n - 0.45) * 1.8, 0.0, 1.0)
    stone_rgb = lerp_rgb((0.16, 0.17, 0.19), (0.34, 0.35, 0.37), np.clip(n * 0.7 + micro * 0.3, 0.0, 1.0))
    rgb = stone_rgb * (1.0 - grout[:, :, None] * 0.35)
    write_tile(bufs, cw, 2 * cw, rh, SIZE, rgb, 0.5 - grout * 0.18 + (micro - 0.5) * 0.07, 3.0, np.clip(0.38 + dust * 0.42 + grout * 0.48, 0.30, 0.94), np.zeros((th2, cw), dtype=np.float32))

    # (2,0) Rooftop HVAC mechanical ribbed galvanized steel
    tw3 = SIZE - 2 * cw
    rgb, h_tile, r_tile, m_tile = craft_rust_with_edge_wear(rh, tw3, (0.28, 0.31, 0.34), (0.46, 0.42, 0.38), 855, ribs_freq=22.0)
    write_tile(bufs, 2 * cw, SIZE, 0, rh, rgb, h_tile, 3.4, r_tile, m_tile)

    # (2L,1) Spalled column concrete with exposed rusted rebar grid
    tw_2l = mid_c2 - 2 * cw
    n, micro = fbm_rich(th2, tw_2l, 866)
    yy = np.linspace(0.0, 1.0, th2, dtype=np.float32)[:, None]
    xx = np.linspace(0.0, 1.0, tw_2l, dtype=np.float32)[None, :]
    spall = (n > 0.54).astype(np.float32)
    bars = np.maximum((np.abs(np.sin(xx * 10.0 * math.pi)) < 0.14).astype(np.float32), (np.abs(np.sin(yy * 14.0 * math.pi)) < 0.12).astype(np.float32)) * spall
    c_rgb = lerp_rgb((0.32, 0.33, 0.32), (0.50, 0.50, 0.48), n)
    b_rgb = lerp_rgb((0.32, 0.17, 0.11), (0.52, 0.27, 0.16), micro)
    rgb = c_rgb * (1.0 - bars[:, :, None]) + b_rgb * bars[:, :, None]
    write_tile(bufs, 2 * cw, mid_c2, rh, SIZE, rgb, 0.5 - spall * 0.14 + bars * 0.20 + (micro - 0.5) * 0.09, 3.6, np.where(bars > 0.5, 0.58, 0.92), np.where(bars > 0.5, 0.74, 0.0))

    # (2R,1) Faded warm-terracotta Jakarta commercial spandrel cladding
    tw_2r = SIZE - mid_c2
    n, micro = fbm_rich(th2, tw_2r, 877)
    drips = aniso_noise(th2, tw_2r, 8, 12, 881)
    mix_t = np.clip(n * 0.65 + drips * 0.35, 0.0, 1.0)
    write_tile(bufs, mid_c2, SIZE, rh, SIZE, lerp_rgb((0.46, 0.24, 0.16), (0.68, 0.38, 0.24), mix_t), 0.5 + (drips - 0.5) * 0.09 + (micro - 0.5) * 0.07, 2.8, 0.72 + (1.0 - mix_t) * 0.16, np.full((th2, tw_2r), 0.08, dtype=np.float32))

    return save_family_maps("JakartaHighrise", bufs)


def build_jakarta_infrastructure() -> dict[str, str]:
    bufs = alloc_buffers()
    cw, rh = SIZE // 3, SIZE // 2
    mid_c2 = 2 * cw + (SIZE - 2 * cw) // 2

    # (0,0) Coarse aggregate highway bridge asphalt deck + thermal expansion joints + faded lane edge paint
    th, tw = rh, cw
    n, micro = fbm_rich(th, tw, 911)
    yy = np.linspace(0.0, 1.0, th, dtype=np.float32)[:, None]
    xx = np.linspace(0.0, 1.0, tw, dtype=np.float32)[None, :]
    joint = (np.abs(np.sin(yy * 3.0 * math.pi)) < 0.035).astype(np.float32)
    tire_wear = np.exp(-(((xx - 0.32) / 0.11) ** 2.0)) + np.exp(-(((xx - 0.68) / 0.11) ** 2.0))
    lane_line = ((np.abs(xx - 0.10) < 0.024) | (np.abs(xx - 0.90) < 0.024)).astype(np.float32) * np.clip((n - 0.24) * 1.8, 0.0, 1.0)
    asph_rgb = lerp_rgb((0.14, 0.15, 0.17), (0.27, 0.28, 0.30), np.clip(n * 0.35 + micro * 0.65, 0.0, 1.0))
    asph_rgb = asph_rgb * (1.0 - tire_wear[:, :, None] * 0.14) * (1.0 - joint[:, :, None] * 0.45)
    paint_rgb = np.array([0.82, 0.78, 0.66], dtype=np.float32)[None, None, :]
    rgb = asph_rgb * (1.0 - lane_line[:, :, None]) + paint_rgb * lane_line[:, :, None]
    write_tile(bufs, 0, cw, 0, rh, rgb, 0.5 + (micro - 0.5) * 0.22 - joint * 0.24 + lane_line * 0.04, 3.6, np.clip(0.93 - tire_wear * 0.08 - lane_line * 0.12, 0.72, 0.97), np.zeros((th, tw), dtype=np.float32))

    # (0,1) Heavy weathered bridge pier & Jersey barrier concrete with tire scuffs
    th2 = SIZE - rh
    n, micro = fbm_rich(th2, cw, 922)
    yy = np.linspace(0.0, 1.0, th2, dtype=np.float32)[:, None]
    scuff = np.exp(-(((yy - 0.28) / 0.12) ** 2.0)) * np.clip((n - 0.35) * 2.0, 0.0, 1.0)
    pock = value_noise(th2, cw, 7, 929)
    rgb = lerp_rgb((0.38, 0.39, 0.37), (0.58, 0.58, 0.55), np.clip(n * 0.6 + pock * 0.4, 0.0, 1.0)) * (1.0 - scuff[:, :, None] * 0.52)
    write_tile(bufs, 0, cw, rh, SIZE, rgb, 0.5 + (pock - 0.5) * 0.16 + (micro - 0.5) * 0.10, 3.5, np.full((th2, cw), 0.92, dtype=np.float32), np.zeros((th2, cw), dtype=np.float32))

    # (1,0) Jasa Marga / JORR reflective green highway signboard with white border & rust chips
    n, micro = fbm_rich(rh, cw, 933)
    yy = np.linspace(0.0, 1.0, rh, dtype=np.float32)[:, None]
    xx = np.linspace(0.0, 1.0, cw, dtype=np.float32)[None, :]
    border = ((xx < 0.055) | (xx > 0.945) | (yy < 0.075) | (yy > 0.925)).astype(np.float32)
    arrow_bars = (((yy > 0.32) & (yy < 0.40) & (xx > 0.16) & (xx < 0.72)) | ((yy > 0.56) & (yy < 0.63) & (xx > 0.16) & (xx < 0.58))).astype(np.float32)
    white_mask = np.maximum(border, arrow_bars)
    rust_chips = np.clip((n - 0.72) * 4.5, 0.0, 1.0)
    sign_rgb = lerp_rgb((0.05, 0.28, 0.17), (0.09, 0.40, 0.25), n)
    sign_rgb = sign_rgb * (1.0 - white_mask[:, :, None]) + np.array([0.86, 0.88, 0.86], dtype=np.float32)[None, None, :] * white_mask[:, :, None]
    rust_rgb = lerp_rgb((0.30, 0.16, 0.10), (0.48, 0.25, 0.14), micro)
    rgb = sign_rgb * (1.0 - rust_chips[:, :, None]) + rust_rgb * rust_chips[:, :, None]
    write_tile(bufs, cw, 2 * cw, 0, rh, rgb, 0.5 + white_mask * 0.04 - rust_chips * 0.14 + (micro - 0.5) * 0.05, 2.8, 0.42 + rust_chips * 0.42, 0.24 + rust_chips * 0.48)

    # (1,1) Burned/rusted Jakarta Angkot sky-blue & tactical vehicle body sheet metal
    n, micro = fbm_rich(th2, cw, 944)
    scratches = np.clip((aniso_noise(th2, cw, 11, 5, 949) - 0.76) * 5.0, 0.0, 1.0)
    soot = np.clip((n - 0.56) * 2.5, 0.0, 1.0)
    paint_rgb = lerp_rgb((0.14, 0.34, 0.48), (0.24, 0.50, 0.66), n)
    soot_rgb = lerp_rgb((0.12, 0.11, 0.11), (0.28, 0.17, 0.12), micro)
    rgb = paint_rgb * (1.0 - soot[:, :, None] * 0.78) + soot_rgb * (soot[:, :, None] * 0.78)
    rgb = rgb * (1.0 - scratches[:, :, None] * 0.45) + np.array([0.66, 0.69, 0.74], dtype=np.float32)[None, None, :] * (scratches[:, :, None] * 0.45)
    write_tile(bufs, cw, 2 * cw, rh, SIZE, rgb, 0.5 - soot * 0.10 - scratches * 0.12 + (micro - 0.5) * 0.06, 3.1, np.clip(0.40 + soot * 0.46 - scratches * 0.20, 0.20, 0.92), np.clip(0.55 - soot * 0.38 + scratches * 0.38, 0.10, 0.94))

    # (2,0) Suspension bridge weathered tropical ironwood planks
    tw3 = SIZE - 2 * cw
    n, micro = fbm_rich(rh, tw3, 955)
    yy = np.linspace(0.0, 1.0, rh, dtype=np.float32)[:, None]
    planks = np.sin(yy * 14.0 * math.pi) ** 2
    grain = aniso_noise(rh, tw3, 9, 4, 959)
    mix_t = np.clip(planks * 0.48 + n * 0.52, 0.0, 1.0)
    write_tile(bufs, 2 * cw, SIZE, 0, rh, lerp_rgb((0.26, 0.18, 0.12), (0.45, 0.32, 0.21), mix_t), 0.5 + (planks - 0.5) * 0.18 + (grain - 0.5) * 0.11 + (micro - 0.5) * 0.05, 3.4, 0.88 + (1.0 - planks) * 0.07, np.zeros((rh, tw3), dtype=np.float32))

    # (2L,1) Heavy rusted structural steel truss, gantry pipes, and vehicle chassis
    tw_2l = mid_c2 - 2 * cw
    rgb, h_tile, r_tile, m_tile = craft_rust_with_edge_wear(th2, tw_2l, (0.20, 0.14, 0.11), (0.44, 0.25, 0.15), 966)
    write_tile(bufs, 2 * cw, mid_c2, rh, SIZE, rgb, h_tile, 3.4, r_tile, m_tile)

    # (2R,1) Dead-matte tire rubber & dark smoky vehicle trim
    tw_2r = SIZE - mid_c2
    n, micro = fbm_rich(th2, tw_2r, 977)
    yy = np.linspace(0.0, 1.0, th2, dtype=np.float32)[:, None]
    treads = np.sin(yy * 32.0 * math.pi) * 0.5 + 0.5
    write_tile(bufs, mid_c2, SIZE, rh, SIZE, lerp_rgb((0.08, 0.08, 0.09), (0.17, 0.17, 0.19), np.clip(treads * 0.4 + n * 0.6, 0.0, 1.0)), 0.5 + (treads - 0.5) * 0.18 + (micro - 0.5) * 0.06, 3.3, np.full((th2, tw_2r), 0.92, dtype=np.float32), np.zeros((th2, tw_2r), dtype=np.float32))

    return save_family_maps("JakartaInfrastructure", bufs)


def build_jakarta_kampung_ruko() -> dict[str, str]:
    bufs = alloc_buffers()
    cw, rh = SIZE // 3, SIZE // 2
    mid_c2 = 2 * cw + (SIZE - 2 * cw) // 2

    # (0,0) Damp rain-streaked Jaksel cream/off-white cement wall plaster with tropical moss base
    th, tw = rh, cw
    n, micro = fbm_rich(th, tw, 1011)
    yy = np.linspace(0.0, 1.0, th, dtype=np.float32)[:, None]
    drips = aniso_noise(th, tw, 7, 15, 1015)
    moss = np.clip((1.0 - yy) * 0.72 + (n - 0.44) * 1.65, 0.0, 1.0)
    plaster_rgb = lerp_rgb((0.56, 0.53, 0.46), (0.78, 0.75, 0.68), np.clip(n * 0.62 + drips * 0.38, 0.0, 1.0))
    moss_rgb = lerp_rgb((0.19, 0.28, 0.15), (0.31, 0.40, 0.22), micro)
    rgb = plaster_rgb * (1.0 - moss[:, :, None] * 0.68) + moss_rgb * (moss[:, :, None] * 0.68)
    write_tile(bufs, 0, cw, 0, rh, rgb, 0.5 + (drips - 0.5) * 0.10 + moss * 0.09 + (micro - 0.5) * 0.12, 3.2, np.clip(0.89 + moss * 0.07, 0.84, 0.97), np.zeros((th, tw), dtype=np.float32))

    # (0,1) Staggered Indonesian terracotta red-clay brickwork with recessed gray mortar & peeling plaster patches
    th2 = SIZE - rh
    n, micro = fbm_rich(th2, cw, 1022)
    yy = np.linspace(0.0, 1.0, th2, dtype=np.float32)[:, None]
    xx = np.linspace(0.0, 1.0, cw, dtype=np.float32)[None, :]
    row_idx = np.floor(yy * 12.0)
    stag_x = (xx * 5.0 + (row_idx % 2.0) * 0.5) % 1.0
    brick_y = (yy * 12.0) % 1.0
    mortar = ((brick_y < 0.11) | (brick_y > 0.92) | (stag_x < 0.065) | (stag_x > 0.955)).astype(np.float32)
    plaster_rem = (n > 0.74).astype(np.float32)
    brick_rgb = lerp_rgb((0.44, 0.19, 0.12), (0.66, 0.30, 0.19), np.clip(n * 0.65 + micro * 0.35, 0.0, 1.0))
    mortar_rgb = lerp_rgb((0.36, 0.36, 0.34), (0.48, 0.47, 0.44), micro)
    rem_rgb = lerp_rgb((0.62, 0.60, 0.54), (0.74, 0.72, 0.66), n)
    rgb = brick_rgb * (1.0 - mortar[:, :, None]) + mortar_rgb * mortar[:, :, None]
    rgb = rgb * (1.0 - plaster_rem[:, :, None] * 0.85) + rem_rgb * (plaster_rem[:, :, None] * 0.85)
    write_tile(bufs, 0, cw, rh, SIZE, rgb, 0.5 - mortar * 0.24 + plaster_rem * 0.14 + (micro - 0.5) * 0.10, 3.8, np.full((th2, cw), 0.91, dtype=np.float32), np.zeros((th2, cw), dtype=np.float32))

    # (1,0) Horizontal-ribbed galvanized & faded-teal Ruko rolling-door steel with lower rust splash
    n, micro = fbm_rich(rh, cw, 1033)
    yy = np.linspace(0.0, 1.0, rh, dtype=np.float32)[:, None]
    xx = np.linspace(0.0, 1.0, cw, dtype=np.float32)[None, :]
    slats = np.sin(yy * 24.0 * math.pi) * 0.5 + 0.5
    guide_seam = ((xx < 0.045) | (xx > 0.955) | (np.abs(xx - 0.50) < 0.016)).astype(np.float32)
    rust_mask = np.clip((1.0 - yy) * 0.65 + (n - 0.48) * 2.1, 0.0, 1.0)
    door_rgb = lerp_rgb((0.20, 0.28, 0.31), (0.42, 0.49, 0.52), np.clip(slats * 0.62 + n * 0.38, 0.0, 1.0))
    rust_rgb = lerp_rgb((0.28, 0.15, 0.09), (0.49, 0.26, 0.15), micro)
    rgb = door_rgb * (1.0 - rust_mask[:, :, None] * 0.76) + rust_rgb * (rust_mask[:, :, None] * 0.76)
    rgb = rgb * (1.0 - guide_seam[:, :, None] * 0.35)
    write_tile(bufs, cw, 2 * cw, 0, rh, rgb, 0.5 + (slats - 0.5) * 0.26 + guide_seam * 0.14 - rust_mask * 0.08 + (micro - 0.5) * 0.06, 3.6, np.clip(0.42 + rust_mask * 0.44, 0.34, 0.92), np.clip(0.84 - rust_mask * 0.48, 0.22, 0.90))

    # (1,1) Scalloped terracotta clay genteng roof tiles with mossy troughs
    n, micro = fbm_rich(th2, cw, 1044)
    yy = np.linspace(0.0, 1.0, th2, dtype=np.float32)[:, None]
    xx = np.linspace(0.0, 1.0, cw, dtype=np.float32)[None, :]
    wave_x = np.sin(xx * 11.0 * math.pi) ** 2
    lap_y = ((yy * 10.0) % 1.0 < 0.13).astype(np.float32)
    moss_trough = np.clip((1.0 - wave_x) * 0.55 + (n - 0.52) * 1.6, 0.0, 1.0)
    tile_rgb = lerp_rgb((0.38, 0.18, 0.11), (0.64, 0.32, 0.19), np.clip(wave_x * 0.58 + n * 0.42, 0.0, 1.0))
    tile_rgb = tile_rgb * (1.0 - lap_y[:, :, None] * 0.38)
    moss_c = lerp_rgb((0.16, 0.22, 0.13), (0.25, 0.32, 0.18), micro)
    rgb = tile_rgb * (1.0 - moss_trough[:, :, None] * 0.52) + moss_c * (moss_trough[:, :, None] * 0.52)
    write_tile(bufs, cw, 2 * cw, rh, SIZE, rgb, 0.5 + (wave_x - 0.5) * 0.26 - lap_y * 0.20 + (micro - 0.5) * 0.07, 3.7, np.clip(0.78 + moss_trough * 0.16, 0.72, 0.95), np.zeros((th2, cw), dtype=np.float32))

    # (2,0) Rusted corrugated zinc seng awning & kampung roof sheets
    tw3 = SIZE - 2 * cw
    rgb, h_tile, r_tile, m_tile = craft_rust_with_edge_wear(rh, tw3, (0.30, 0.33, 0.36), (0.50, 0.28, 0.17), 1055, ribs_freq=26.0)
    write_tile(bufs, 2 * cw, SIZE, 0, rh, rgb, h_tile, 3.5, r_tile, m_tile)

    # (2L,1) Weathered tropical meranti/teak wood frames, shutters & interior planks
    tw_2l = mid_c2 - 2 * cw
    n, micro = fbm_rich(th2, tw_2l, 1066)
    yy = np.linspace(0.0, 1.0, th2, dtype=np.float32)[:, None]
    planks = np.sin(yy * 12.0 * math.pi) ** 2
    grain = aniso_noise(th2, tw_2l, 10, 4, 1069)
    mix_t = np.clip(planks * 0.42 + grain * 0.34 + n * 0.24, 0.0, 1.0)
    write_tile(bufs, 2 * cw, mid_c2, rh, SIZE, lerp_rgb((0.22, 0.15, 0.10), (0.42, 0.29, 0.19), mix_t), 0.5 + (planks - 0.5) * 0.16 + (grain - 0.5) * 0.12 + (micro - 0.5) * 0.05, 3.3, 0.85 + (1.0 - planks) * 0.08, np.zeros((th2, tw_2l), dtype=np.float32))

    # (2R,1) Black-and-yellow diagonal Indonesian RT/RW Gang Portal steel hazard paint with rust chips
    tw_2r = SIZE - mid_c2
    n, micro = fbm_rich(th2, tw_2r, 1077)
    yy = np.linspace(0.0, 1.0, th2, dtype=np.float32)[:, None]
    xx = np.linspace(0.0, 1.0, tw_2r, dtype=np.float32)[None, :]
    stripes = (np.sin((xx + yy) * 10.0 * math.pi) > 0.0).astype(np.float32)
    chips = np.clip((n - 0.68) * 4.2, 0.0, 1.0)
    haz_rgb = lerp_rgb((0.10, 0.10, 0.11), (0.86, 0.65, 0.14), stripes)
    rust_c = lerp_rgb((0.32, 0.18, 0.11), (0.54, 0.32, 0.18), micro)
    rgb = haz_rgb * (1.0 - chips[:, :, None]) + rust_c * chips[:, :, None]
    write_tile(bufs, mid_c2, SIZE, rh, SIZE, rgb, 0.5 - chips * 0.15 + (micro - 0.5) * 0.06, 3.1, np.clip(0.46 + chips * 0.38, 0.38, 0.90), np.clip(0.42 + chips * 0.38, 0.30, 0.86))

    return save_family_maps("JakartaKampungRuko", bufs)


def build_jakarta_foliage_and_camp() -> dict[str, str]:
    bufs = alloc_buffers()
    cw, rh = SIZE // 3, SIZE // 2
    mid_c2 = 2 * cw + (SIZE - 2 * cw) // 2

    # (0,0) Deeply furrowed tropical Ficus/Banyan tree bark with humid green moss in vertical crevices
    th, tw = rh, cw
    n, micro = fbm_rich(th, tw, 1111)
    xx = np.linspace(0.0, 1.0, tw, dtype=np.float32)[None, :]
    furrows = aniso_noise(th, tw, 16, 5, 1115)
    ridges = np.sin(xx * 18.0 * math.pi + furrows * 3.4) * 0.5 + 0.5
    moss = np.clip((0.52 - ridges) * 1.45 + (n - 0.50) * 1.55, 0.0, 1.0)
    bark_rgb = lerp_rgb((0.18, 0.14, 0.11), (0.38, 0.31, 0.24), np.clip(ridges * 0.58 + n * 0.42, 0.0, 1.0))
    moss_rgb = lerp_rgb((0.14, 0.25, 0.11), (0.26, 0.39, 0.17), micro)
    rgb = bark_rgb * (1.0 - moss[:, :, None] * 0.62) + moss_rgb * (moss[:, :, None] * 0.62)
    write_tile(bufs, 0, cw, 0, rh, rgb, 0.5 + (ridges - 0.5) * 0.28 + (furrows - 0.5) * 0.14 + (micro - 0.5) * 0.08, 3.8, np.clip(0.90 + moss * 0.06, 0.85, 0.97), np.zeros((th, tw), dtype=np.float32))

    # (0,1) Lush multi-toned tropical Banyan & wild Banana/Fern foliage with herringbone leaf veins & waxy sheen
    th2 = SIZE - rh
    n, micro = fbm_rich(th2, cw, 1122)
    yy = np.linspace(0.0, 1.0, th2, dtype=np.float32)[:, None]
    xx = np.linspace(0.0, 1.0, cw, dtype=np.float32)[None, :]
    midrib = np.exp(-(((xx - 0.50) / 0.045) ** 2.0))
    veins = np.sin((yy * 15.0 - np.abs(xx - 0.50) * 9.0) * math.pi) ** 2
    leaf_clusters = value_noise(th2, cw, 9, 1127)
    leaf_t = np.clip(leaf_clusters * 0.52 + n * 0.34 + veins * 0.14, 0.0, 1.0)
    leaf_rgb = lerp_rgb((0.09, 0.22, 0.08), (0.27, 0.48, 0.16), leaf_t)
    rib_rgb = np.array([0.36, 0.54, 0.21], dtype=np.float32)[None, None, :]
    rgb = leaf_rgb * (1.0 - midrib[:, :, None] * 0.45) + rib_rgb * (midrib[:, :, None] * 0.45)
    write_tile(bufs, 0, cw, rh, SIZE, rgb, 0.5 + midrib * 0.18 + (veins - 0.5) * 0.16 + (leaf_clusters - 0.5) * 0.14 + (micro - 0.5) * 0.06, 3.4, np.clip(0.58 + (1.0 - leaf_t) * 0.18, 0.50, 0.78), np.zeros((th2, cw), dtype=np.float32))

    # (1,0) Weathered cross-weave ripstop Smuggler tarp canvas (olive-slate & faded blue patch) with stitched seams
    n, micro = fbm_rich(rh, cw, 1133)
    yy = np.linspace(0.0, 1.0, rh, dtype=np.float32)[:, None]
    xx = np.linspace(0.0, 1.0, cw, dtype=np.float32)[None, :]
    weave = (np.sin(xx * 68.0 * math.pi) * np.sin(yy * 68.0 * math.pi)) * 0.5 + 0.5
    seams = ((np.abs(yy - 0.34) < 0.016) | (np.abs(yy - 0.68) < 0.016) | (np.abs(xx - 0.50) < 0.014)).astype(np.float32)
    blue_patch = ((yy > 0.34) & (yy < 0.68) & (xx > 0.50)).astype(np.float32)
    grime = np.clip((n - 0.46) * 1.85, 0.0, 1.0)
    olive_c = lerp_rgb((0.20, 0.24, 0.17), (0.35, 0.39, 0.28), np.clip(n * 0.7 + weave * 0.3, 0.0, 1.0))
    blue_c = lerp_rgb((0.14, 0.25, 0.35), (0.24, 0.39, 0.52), np.clip(n * 0.7 + weave * 0.3, 0.0, 1.0))
    rgb = olive_c * (1.0 - blue_patch[:, :, None]) + blue_c * blue_patch[:, :, None]
    rgb = rgb * (1.0 - grime[:, :, None] * 0.36) * (1.0 - seams[:, :, None] * 0.28)
    write_tile(bufs, cw, 2 * cw, 0, rh, rgb, 0.5 + (weave - 0.5) * 0.14 + seams * 0.18 + (n - 0.5) * 0.12, 3.3, np.clip(0.80 + grime * 0.12, 0.74, 0.94), np.zeros((rh, cw), dtype=np.float32))

    # (1,1) Contraband shipping crate & bounty-frame timber planks with dark iron corner strapping & cargo stencil
    n, micro = fbm_rich(th2, cw, 1144)
    yy = np.linspace(0.0, 1.0, th2, dtype=np.float32)[:, None]
    xx = np.linspace(0.0, 1.0, cw, dtype=np.float32)[None, :]
    planks = np.sin(yy * 9.0 * math.pi) ** 2
    grain = aniso_noise(th2, cw, 11, 4, 1148)
    strap = ((xx < 0.075) | (xx > 0.925) | (yy < 0.075) | (yy > 0.925)).astype(np.float32)
    stencil = (((yy > 0.43) & (yy < 0.52) & (xx > 0.24) & (xx < 0.74)) & (n > 0.32)).astype(np.float32)
    wood_c = lerp_rgb((0.26, 0.18, 0.11), (0.48, 0.34, 0.21), np.clip(planks * 0.44 + grain * 0.34 + n * 0.22, 0.0, 1.0))
    wood_c = wood_c * (1.0 - stencil[:, :, None] * 0.65) + np.array([0.84, 0.74, 0.46], dtype=np.float32)[None, None, :] * (stencil[:, :, None] * 0.65)
    strap_c = lerp_rgb((0.14, 0.14, 0.15), (0.26, 0.24, 0.23), micro)
    rgb = wood_c * (1.0 - strap[:, :, None]) + strap_c * strap[:, :, None]
    write_tile(bufs, cw, 2 * cw, rh, SIZE, rgb, 0.5 + (planks - 0.5) * 0.18 + (grain - 0.5) * 0.10 + strap * 0.18, 3.5, 0.86 * (1.0 - strap) + 0.46 * strap, 0.80 * strap)

    # (2,0) Ring 3 volcanic scorched concrete & basaltic ash crust with thin glowing orange ember fissures
    tw3 = SIZE - 2 * cw
    n, micro = fbm_rich(rh, tw3, 1155)
    cracks_a = np.abs(value_noise(rh, tw3, 10, 1158) - 0.5)
    cracks_b = np.abs(value_noise(rh, tw3, 18, 1161) - 0.5)
    ember = np.clip((0.036 - np.minimum(cracks_a, cracks_b * 1.15)) / 0.036, 0.0, 1.0) ** 1.6
    char_rgb = lerp_rgb((0.07, 0.07, 0.08), (0.20, 0.19, 0.18), np.clip(n * 0.62 + micro * 0.38, 0.0, 1.0))
    ember_rgb = lerp_rgb((0.86, 0.26, 0.04), (1.00, 0.58, 0.12), micro)
    rgb = char_rgb * (1.0 - ember[:, :, None]) + ember_rgb * ember[:, :, None]
    write_tile(bufs, 2 * cw, SIZE, 0, rh, rgb, 0.5 + (n - 0.5) * 0.18 + (micro - 0.5) * 0.14 - ember * 0.24, 3.9, np.clip(0.93 - ember * 0.52, 0.34, 0.96), np.zeros((rh, tw3), dtype=np.float32))

    # (2L,1) Fire-blackened & rusted 200L oil drum steel with hoop ribs & glowing ember vent slots
    tw_2l = mid_c2 - 2 * cw
    rgb_r, h_r, r_r, m_r = craft_rust_with_edge_wear(th2, tw_2l, (0.12, 0.10, 0.10), (0.38, 0.20, 0.12), 1166, ribs_freq=6.0)
    yy = np.linspace(0.0, 1.0, th2, dtype=np.float32)[:, None]
    xx = np.linspace(0.0, 1.0, tw_2l, dtype=np.float32)[None, :]
    slot_x = (np.sin(xx * 8.0 * math.pi) > 0.58).astype(np.float32)
    slot_y = (((yy > 0.32) & (yy < 0.44)) | ((yy > 0.56) & (yy < 0.67))).astype(np.float32)
    vents = slot_x * slot_y
    glow_c = np.array([0.98, 0.44, 0.08], dtype=np.float32)[None, None, :]
    rgb = rgb_r * (1.0 - vents[:, :, None] * 0.92) + glow_c * (vents[:, :, None] * 0.92)
    write_tile(bufs, 2 * cw, mid_c2, rh, SIZE, rgb, h_r - vents * 0.24, 3.6, np.clip(r_r * (1.0 - vents) + 0.32 * vents, 0.24, 0.95), m_r * (1.0 - vents))

    # (2R,1) Outlaw Bounty Board corrugated zinc backing pinned with weathered Wanted flyers & red hazard headers
    tw_2r = SIZE - mid_c2
    n, micro = fbm_rich(th2, tw_2r, 1177)
    yy = np.linspace(0.0, 1.0, th2, dtype=np.float32)[:, None]
    xx = np.linspace(0.0, 1.0, tw_2r, dtype=np.float32)[None, :]
    zinc_ribs = np.sin(xx * 18.0 * math.pi) * 0.5 + 0.5
    p1 = ((xx > 0.10) & (xx < 0.46) & (yy > 0.14) & (yy < 0.62)).astype(np.float32)
    p2 = ((xx > 0.54) & (xx < 0.90) & (yy > 0.22) & (yy < 0.74)).astype(np.float32)
    p3 = ((xx > 0.24) & (xx < 0.64) & (yy > 0.66) & (yy < 0.92)).astype(np.float32)
    paper = np.clip(p1 + p2 + p3, 0.0, 1.0)
    hdr = (((xx > 0.10) & (xx < 0.46) & (yy > 0.14) & (yy < 0.23)) | ((xx > 0.54) & (xx < 0.90) & (yy > 0.22) & (yy < 0.31))).astype(np.float32)
    zinc_c = lerp_rgb((0.26, 0.28, 0.30), (0.44, 0.45, 0.47), np.clip(zinc_ribs * 0.55 + n * 0.45, 0.0, 1.0))
    paper_c = lerp_rgb((0.68, 0.61, 0.46), (0.86, 0.79, 0.64), n)
    hdr_c = np.array([0.68, 0.18, 0.12], dtype=np.float32)[None, None, :]
    rgb = zinc_c * (1.0 - paper[:, :, None]) + paper_c * paper[:, :, None]
    rgb = rgb * (1.0 - hdr[:, :, None]) + hdr_c * hdr[:, :, None]
    write_tile(bufs, mid_c2, SIZE, rh, SIZE, rgb, 0.5 + (zinc_ribs - 0.5) * 0.18 * (1.0 - paper) + paper * 0.08 + (micro - 0.5) * 0.05, 3.3, 0.52 * (1.0 - paper) + 0.88 * paper, 0.74 * (1.0 - paper))

    return save_family_maps("JakartaFoliageAndCamp", bufs)


def verify_uv_subtile_parity(generated: dict[str, dict[str, str]]) -> dict[str, float]:
    ref_map = {
        "ScrapCleaverBlade": REPO_ROOT / "assets/blender/ScrapCleaverBlade/textures/ScrapCleaverBlade_Albedo.png",
        "Firearms": REPO_ROOT / "assets/blender/Firearms/textures/Firearms_Albedo.png",
        "MutantBeast": REPO_ROOT / "assets/blender/Monsters/textures/MutantBeast_Albedo.png",
        "MonsterCarveDrops": REPO_ROOT / "assets/blender/Monsters/textures/Monsters_Albedo.png",
        "MedicalGear": REPO_ROOT / "assets/blender/PropsAndWorld/textures/MedicalGear_Albedo.png",
        "FrontierFort": REPO_ROOT / "assets/blender/JakartaWorld/textures/FrontierFort_Albedo.png",
        "JakartaRock": REPO_ROOT / "assets/blender/JakartaWorld/textures/JakartaRock_Albedo.png",
    }
    max_diffs: dict[str, float] = {}
    for fam, ref_path in ref_map.items():
        ref = np.array(Image.open(ref_path).resize((SIZE, SIZE), Image.Resampling.BILINEAR), dtype=np.float32)
        new = np.array(Image.open(REPO_ROOT / generated[fam]["Albedo"]), dtype=np.float32)
        assert new.shape == (SIZE, SIZE, 3), f"{fam} bad shape {new.shape}"
        cw, rh = SIZE // 3, SIZE // 2
        worst = 0.0
        for r in range(2):
            for c in range(3):
                x0, x1 = c * cw, (c + 1) * cw if c < 2 else SIZE
                xm = x0 + (x1 - x0) // 2
                for sx0, sx1 in ((x0, xm), (xm, x1)):
                    y0, y1 = r * rh, (r + 1) * rh
                    d = float(np.abs(ref[y0:y1, sx0:sx1].mean(axis=(0, 1)) - new[y0:y1, sx0:sx1].mean(axis=(0, 1))).max())
                    worst = max(worst, d)
        assert worst < 22.0, f"UV sub-tile parity failed on {fam}: max mean channel diff = {worst:.2f}"
        max_diffs[fam] = round(worst, 2)
    return max_diffs


def render_sphere_swatch(
    alb_patch: np.ndarray,
    nrm_patch: np.ndarray,
    met_patch: np.ndarray,
    rgh_patch: np.ndarray,
    plastic_mode: bool,
    res: int = 164,
) -> np.ndarray:
    yy, xx = np.mgrid[-1.0:1.0:complex(0, res), -1.0:1.0:complex(0, res)].astype(np.float32)
    rr2 = xx * xx + yy * yy
    mask = rr2 <= 0.92
    zz = np.sqrt(np.clip(0.92 - rr2, 0.0, 1.0))
    n_geom = np.dstack([xx, -yy, zz])
    n_geom /= np.maximum(1e-5, np.linalg.norm(n_geom, axis=-1, keepdims=True))

    # Sample center crop of tile with spherical UV wrap
    u = np.clip((np.arctan2(xx, np.maximum(0.08, zz)) / 1.9 + 0.5), 0.04, 0.96)
    v = np.clip((yy / 1.85 + 0.5), 0.04, 0.96)
    ph, pw, _ = alb_patch.shape
    ui = np.clip((u * (pw - 1)).astype(np.int32), 0, pw - 1)
    vi = np.clip((v * (ph - 1)).astype(np.int32), 0, ph - 1)

    base = (alb_patch[vi, ui] / 255.0) ** 2.2
    if plastic_mode:
        N = n_geom
        metal = np.zeros((res, res), dtype=np.float32)
        rough = np.full((res, res), 0.36, dtype=np.float32)
    else:
        tn = (nrm_patch[vi, ui] / 255.0) * 2.0 - 1.0
        # Build tangent basis on sphere
        T = np.dstack([zz, np.zeros_like(zz), -xx])
        T /= np.maximum(1e-5, np.linalg.norm(T, axis=-1, keepdims=True))
        B = np.cross(n_geom, T)
        N = T * tn[:, :, 0:1] + B * (-tn[:, :, 1:2]) + n_geom * tn[:, :, 2:3]
        N /= np.maximum(1e-5, np.linalg.norm(N, axis=-1, keepdims=True))
        metal = met_patch[vi, ui, 0] / 255.0
        rough = np.clip(rgh_patch[vi, ui, 0] / 255.0, 0.08, 0.99)

    L = np.array([0.46, 0.52, 0.72], dtype=np.float32)
    L /= np.linalg.norm(L)
    V = np.array([0.0, 0.0, 1.0], dtype=np.float32)
    H = (L + V) / np.linalg.norm(L + V)

    ndotl = np.clip(np.sum(N * L, axis=-1), 0.0, 1.0)
    ndotv = np.clip(np.sum(N * V, axis=-1), 0.001, 1.0)
    ndoth = np.clip(np.sum(N * H, axis=-1), 0.0, 1.0)
    vdoth = float(np.clip(np.dot(V, H), 0.0, 1.0))

    f0 = 0.04 * (1.0 - metal[:, :, None]) + base * metal[:, :, None]
    alpha = rough * rough
    a2 = alpha * alpha
    denom = ndoth * ndoth * (a2 - 1.0) + 1.0
    D = a2 / np.maximum(1e-5, math.pi * denom * denom)
    F = f0 + (1.0 - f0) * ((1.0 - vdoth) ** 5.0)
    k = ((rough + 1.0) ** 2.0) / 8.0
    G = (ndotv / (ndotv * (1.0 - k) + k)) * (ndotl / (ndotl * (1.0 - k) + k))
    spec = (D[:, :, None] * G[:, :, None] * F) / np.maximum(1e-4, 4.0 * ndotv[:, :, None] * np.maximum(0.05, ndotl[:, :, None]))

    kd = (1.0 - F) * (1.0 - metal[:, :, None])
    sun_col = np.array([1.35, 1.28, 1.18], dtype=np.float32)[None, None, :]
    direct = (kd * base / math.pi + spec) * ndotl[:, :, None] * sun_col

    # Sky/ground IBL reflection so metallic vs dead-matte contrast reads immediately
    R = 2.0 * np.sum(N * V, axis=-1, keepdims=True) * N - V
    sky_t = np.clip(R[:, :, 1] * 0.5 + 0.5, 0.0, 1.0)[:, :, None]
    env_sky = np.array([0.36, 0.45, 0.58], dtype=np.float32)[None, None, :]
    env_gnd = np.array([0.08, 0.07, 0.06], dtype=np.float32)[None, None, :]
    horizon = np.exp(-((R[:, :, 1] * 4.5) ** 2.0))[:, :, None] * np.array([0.85, 0.78, 0.68], dtype=np.float32)[None, None, :]
    env_spec = (env_gnd * (1.0 - sky_t) + env_sky * sky_t + horizon * (1.0 - rough[:, :, None]) ** 1.5) * (1.0 - rough[:, :, None] * 0.72)
    f_env = f0 + (np.maximum(1.0 - rough[:, :, None], f0) - f0) * ((1.0 - ndotv[:, :, None]) ** 5.0)
    ibl = kd * base * np.array([0.22, 0.24, 0.28], dtype=np.float32)[None, None, :] + env_spec * f_env

    col = direct + ibl
    col = col / (col + 1.0)
    srgb = np.clip((col ** (1.0 / 2.2)) * 255.0, 0, 255).astype(np.uint8)
    bg = np.full((res, res, 3), 24, dtype=np.uint8)
    bg[mask] = srgb[mask]
    return bg


def render_showcase(generated: dict[str, dict[str, str]]):
    # Pick 8 signature material sub-tiles comparing Legacy SmoothPlastic vs New 1024px 4-Map PBR
    cw, rh = SIZE // 3, SIZE // 2
    samples = [
        ("Cleaver Forged Steel", "ScrapCleaverBlade", (0, cw, 0, rh)),
        ("Cleaver Rusted Scrap", "ScrapCleaverBlade", (cw, 2 * cw, rh, SIZE)),
        ("Firearm Walnut Wood", "Firearms", (cw, 2 * cw, 0, rh)),
        ("Mutant Wet Muscle", "MutantBeast", (0, cw, 0, rh)),
        ("Mutant Scarred Hide", "MutantBeast", (0, cw, rh, SIZE)),
        ("Medical Cotton Gauze", "MedicalGear", (0, cw, rh, SIZE)),
        ("Fort Corrugated Iron", "FrontierFort", (0, cw, rh, SIZE)),
        ("Dummy Jute Burlap", "JakartaRock", (2 * cw, SIZE, rh, SIZE)),
    ]
    cell_w, cell_h = 370, 226
    canvas = Image.new("RGB", (cell_w * 4, cell_h * 2 + 54), (18, 20, 24))
    draw = ImageDraw.Draw(canvas)
    draw.text((18, 16), "BEYOND THE WALL - 1024x1024 4-MAP PBR OVERHAUL (LEFT: OLD SMOOTHPLASTIC | RIGHT: NEW 4-MAP GGX PBR + NORMAL/ROUGH/METAL)", fill=(235, 238, 244))

    for idx, (label, fam, (x0, x1, y0, y1)) in enumerate(samples):
        gx, gy = (idx % 4) * cell_w, 50 + (idx // 4) * cell_h
        alb = np.array(Image.open(REPO_ROOT / generated[fam]["Albedo"]))[y0:y1, x0:x1]
        nrm = np.array(Image.open(REPO_ROOT / generated[fam]["Normal"]))[y0:y1, x0:x1]
        met = np.array(Image.open(REPO_ROOT / generated[fam]["Metalness"]))[y0:y1, x0:x1]
        rgh = np.array(Image.open(REPO_ROOT / generated[fam]["Roughness"]))[y0:y1, x0:x1]

        sp_old = render_sphere_swatch(alb, nrm, met, rgh, plastic_mode=True, res=148)
        sp_new = render_sphere_swatch(alb, nrm, met, rgh, plastic_mode=False, res=148)
        canvas.paste(Image.fromarray(sp_old), (gx + 14, gy + 28))
        canvas.paste(Image.fromarray(sp_new), (gx + 172, gy + 28))

        # Mini normal/rough/metal diagnostic strips on right edge
        canvas.paste(Image.fromarray(nrm).resize((34, 46)), (gx + 326, gy + 30))
        canvas.paste(Image.fromarray(rgh).resize((34, 46)), (gx + 326, gy + 80))
        canvas.paste(Image.fromarray(met).resize((34, 46)), (gx + 326, gy + 130))

        mr = rgh[:, :, 0].mean() / 255.0
        mm = met[:, :, 0].mean() / 255.0
        draw.text((gx + 16, gy + 8), f"{label} (R={mr:.2f} M={mm:.2f})", fill=(220, 225, 235))
        draw.text((gx + 46, gy + 180), "Old Plastic", fill=(150, 155, 165))
        draw.text((gx + 206, gy + 180), "New 1K PBR", fill=(255, 165, 70))

    canvas.save(SHOWCASE_PATH, optimize=True)


def main():
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    generated = {
        "ScrapCleaverBlade": build_scrap_cleaver(),
        "Firearms": build_firearms(),
        "MutantBeast": build_mutant_beast(),
        "MonsterCarveDrops": build_monster_carve_drops(),
        "MedicalGear": build_medical_gear(),
        "FrontierFort": build_frontier_fort(),
        "JakartaRock": build_jakarta_rock(),
        "JakartaHighrise": build_jakarta_highrise(),
        "JakartaInfrastructure": build_jakarta_infrastructure(),
        "JakartaKampungRuko": build_jakarta_kampung_ruko(),
        "JakartaFoliageAndCamp": build_jakarta_foliage_and_camp(),
    }
    parity_diffs = verify_uv_subtile_parity(generated)
    render_showcase(generated)
    metrics = {
        "resolution": f"{SIZE}x{SIZE}",
        "family_count": len(generated),
        "total_maps": sum(len(v) for v in generated.values()),
        "uv_subtile_max_rgb_diff": parity_diffs,
        "families": generated,
    }
    METRICS_PATH.write_text(json.dumps(metrics, indent=2), encoding="utf-8")
    print(f"PBR_1K_BUILD_OK | families={len(generated)} maps={sum(len(v) for v in generated.values())} parity={parity_diffs}")


if __name__ == "__main__":
    main()
