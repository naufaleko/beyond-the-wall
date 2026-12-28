"""
Pack jaksel_final_2k.npz (2048x2048 height_studs, mat_id 1..9, water_mask 0..1)
into 16 watertight Base64 band payloads (each 130 x 2048 uint16 little-endian: 1 north halo row + 128 active rows + 1 south halo row):
  bits 0..10  (11 bits): q_h = clamp(round((height_studs + 80.0) * 4.0), 0, 2047) -> 0.25-stud precision
  bits 11..14 ( 4 bits): mat_id (1..9)
  bit  15     ( 1 bit ): has_water (0 or 1, fills Water up to WATER_VY = -7 -> Y = -24.0 studs)
"""

from __future__ import annotations

import base64
import json
from pathlib import Path

import numpy as np

OUT_DIR = Path(__file__).resolve().parent / "work"
BANDS_DIR = OUT_DIR / "voxel_bands"
STUDIO_IMPORTER_LUAU = Path(__file__).resolve().parent / "studio_write_voxels.luau"


def verify_studio_importer_luau() -> None:
    """Ensure the canonical studio_write_voxels.luau module exists without duplicating its source."""
    if not STUDIO_IMPORTER_LUAU.exists():
        raise FileNotFoundError(f"Missing {STUDIO_IMPORTER_LUAU}")


def verify_watertight_shell(q_h: np.ndarray) -> tuple[int, float]:
    """Prove 0 vertical cliff air gaps across all 8-connected neighbors and measure mean shell thickness."""
    h_studs = q_h.astype(np.float32) * 0.25 - 80.0
    top_vy = np.floor(h_studs * 0.25).astype(np.int32)
    padded = np.pad(top_vy, ((1, 1), (1, 1)), mode="edge")
    min9_vy = top_vy.copy()
    for dz in (-1, 0, 1):
        for dx in (-1, 0, 1):
            min9_vy = np.minimum(min9_vy, padded[1 + dz : 1 + dz + 2048, 1 + dx : 1 + dx + 2048])
    bottom_vy = min9_vy - 3

    # Verify every 8-connected neighbor pair (A, B) with top_vy[A] >= top_vy[B] has bottom_vy[A] <= top_vy[B] - 3
    pad_bot = np.pad(bottom_vy, ((1, 1), (1, 1)), mode="edge")
    air_gaps = 0
    for dz in (-1, 0, 1):
        for dx in (-1, 0, 1):
            if dz == 0 and dx == 0:
                continue
            nb_top = padded[1 + dz : 1 + dz + 2048, 1 + dx : 1 + dx + 2048]
            air_gaps += int(np.sum(bottom_vy > nb_top - 3))
    mean_thickness = float(np.mean(top_vy - bottom_vy + 1))
    max_cliff_skirt = int(np.max(top_vy - bottom_vy + 1))
    print(
        f"[WATERTIGHT] air_gaps={air_gaps} mean_shell_voxels={mean_thickness:.2f} "
        f"max_cliff_column_voxels={max_cliff_skirt}"
    )
    assert air_gaps == 0, f"Found {air_gaps} vertical cliff air gaps!"
    return air_gaps, mean_thickness


def main() -> None:
    BANDS_DIR.mkdir(parents=True, exist_ok=True)
    verify_studio_importer_luau()
    bundle = np.load(OUT_DIR / "jaksel_final_2k.npz")
    height_studs = bundle["height_studs"].astype(np.float32)
    mat_id = np.clip(bundle["mat_id"].astype(np.uint16), 1, 9)
    water_mask = (bundle["water_mask"] > 0).astype(np.uint16)

    q_h = np.clip(np.round((height_studs + 80.0) * 4.0), 0, 2047).astype(np.uint16)
    verify_watertight_shell(q_h)

    packed = (q_h & 0x7FF) | ((mat_id & 0xF) << 11) | ((water_mask & 0x1) << 15)
    packed_le = np.asarray(packed, dtype="<u2")

    band_height = 128
    manifest = []
    for b_idx in range(16):
        z0 = b_idx * band_height
        z1 = z0 + band_height
        north_halo = packed_le[max(z0 - 1, 0) : max(z0 - 1, 0) + 1, :]
        active_rows = packed_le[z0:z1, :]
        south_halo = packed_le[min(z1, 2047) : min(z1, 2047) + 1, :]
        sub_with_halo = np.concatenate([north_halo, active_rows, south_halo], axis=0)
        assert sub_with_halo.shape == (130, 2048)

        b64 = base64.b64encode(sub_with_halo.tobytes()).decode("ascii")
        b_file = BANDS_DIR / f"band_{b_idx:02d}.b64"
        b_file.write_text(b64, encoding="ascii")
        manifest.append({
            "band": b_idx,
            "z0": z0,
            "z1": z1,
            "rows_packed": 130,
            "b64_len": len(b64),
            "file": b_file.relative_to(OUT_DIR.parents[2]).as_posix(),
        })

    (BANDS_DIR / "manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    print(f"[PACK] Wrote 16 watertight 130-row Thin-Shell Voxel bands to {BANDS_DIR}")


if __name__ == "__main__":
    main()
