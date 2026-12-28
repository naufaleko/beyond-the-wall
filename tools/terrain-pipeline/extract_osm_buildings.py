"""
Extract real OpenStreetMap building footprints for the 2.3 km x 2.3 km South Jakarta & Ciliwung bbox,
programmatically solve all dual-carriageway & smuggler 3D Ciliwung bridge spans, cluster buildings and
arterial street cover with oriented 2D footprint exclusion assertions, export Batch 2A + reserved Batch 2B
slots to src/shared/survival/JakartaCityLayout.luau, and render jaksel_city_batch2a_preview.png.
"""

from __future__ import annotations

import json
import math
import re
import urllib.parse
import urllib.request
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

from fetch_jakarta_dem_osm import (
    GRID_RES,
    HALF_STUDS,
    LAT_MAX,
    LAT_MIN,
    LON_MAX,
    LON_MIN,
    OUT_DIR,
    VOLCANO_CX,
    VOLCANO_CZ,
    VOXEL_STUDS,
    latlon_to_grid,
    px_to_world,
    world_to_px,
)

REPO_ROOT = Path(__file__).resolve().parents[2]
CITY_LUAU_OUT = REPO_ROOT / "src" / "server" / "survival" / "JakartaCityLayout.luau"
SPLINE_LUAU_PATH = REPO_ROOT / "src" / "shared" / "survival" / "HighwaySplineData.luau"
CITY_JSON_OUT = OUT_DIR / "jaksel_city_plan.json"
OSM_BLDG_CACHE = OUT_DIR / "osm_jaksel_buildings.json"
CITY_PREVIEW_PNG = OUT_DIR / "jaksel_city_batch2a_preview.png"

# Exact ConvoyStop anchors AND physical ConvoyDropOffBoard offsets from SandboxWorldBuilder.luau
CONVOY_EXCLUSIONS = [
    (0.0, 2632.0, 36.0),
    (14.0, 2620.0, 30.0),
    (0.0, 1820.0, 34.0),
    (15.0, 1820.0, 30.0),
    (-220.0, 220.0, 34.0),
    (-204.0, 220.0, 30.0),
    (2192.0, 576.0, 44.0),
    (2206.0, 576.0, 34.0),
    (2204.0, 640.0, 38.0),
    (-220.0, -1920.0, 42.0),
    (-204.0, -1920.0, 32.0),
    # Functional Shop & Civic Houses + 4 Iron Wall Gates inside Expanded Safe Shelter
    (-1272.5, 2758.0, 46.0),
    (-1252.0, 2796.0, 28.0),
    (78.0, 3128.0, 46.0),
    (-1748.0, 3532.0, 46.0),
    (-390.0, 2920.0, 28.0),
    (-620.0, 3090.0, 28.0),
    (-970.0, 2970.0, 28.0),
    (-1280.0, 2910.0, 28.0),
    (-1410.0, 3180.0, 28.0),
    (-840.0, 3380.0, 28.0),
    (-310.0, 3440.0, 28.0),
    (-600.0, 3710.0, 28.0),
    (-190.0, 3100.0, 28.0),
]

SAFE_SHELTER_POLY = [
    (130.0, 2650.0),
    (-130.0, 2650.0),
    (-130.0, 2838.0),
    (-760.0, 2802.0),
    (-1235.0, 2758.0),
    (-1310.0, 2758.0),
    (-1655.0, 2746.0),
    (-2005.0, 3122.0),
    (-1748.0, 3532.0),
    (-1156.0, 3874.0),
    (-1124.0, 3906.0),
    (-1120.0, 3948.0),
    (-1140.0, 4008.0),
    (-1168.0, 4072.0),
    (-225.0, 4062.0),
    (-15.0, 4020.0),
    (52.0, 3695.0),
    (168.0, 3490.0),
    (52.0, 3345.0),
    (104.0, 2910.0),
    (130.0, 2910.0),
]


def is_inside_safe_shelter_poly(wx: float, wz: float) -> bool:
    if wx < -2010.0 or wx > 175.0 or wz < 2645.0 or wz > 4078.0:
        return False
    inside = False
    n = len(SAFE_SHELTER_POLY)
    j = n - 1
    for i in range(n):
        xi, zi = SAFE_SHELTER_POLY[i]
        xj, zj = SAFE_SHELTER_POLY[j]
        if ((zi > wz) != (zj > wz)) and (wx < (xj - xi) * (wz - zi) / (zj - zi) + xi):
            inside = not inside
        j = i
    return inside


def dist_to_safe_shelter_wall(wx: float, wz: float) -> float:
    if wx < -2120.0 or wx > 280.0 or wz < 2540.0 or wz > 4096.0:
        return 1e9
    best = 1e9
    n = len(SAFE_SHELTER_POLY)
    for i in range(n):
        ax, az = SAFE_SHELTER_POLY[i]
        bx, bz = SAFE_SHELTER_POLY[(i + 1) % n]
        dx, dz = bx - ax, bz - az
        lsq = dx * dx + dz * dz
        t = 0.0 if lsq < 1e-6 else max(0.0, min(1.0, ((wx - ax) * dx + (wz - az) * dz) / lsq))
        d = math.hypot(wx - (ax + t * dx), wz - (az + t * dz))
        if d < best:
            best = d
    return best

MONSTER_AND_NPC_EXCLUSIONS = [
    (-58.0, 2496.0, 30.0),
    (62.0, 2492.0, 30.0),
    (42.0, 1756.0, 32.0),
    (-218.0, 146.0, 34.0),
    (968.0, -396.0, 34.0),
    (28.0, 2608.0, 28.0),
    (0.0, 2610.0, 34.0),
]


def fetch_osm_buildings() -> dict:
    if OSM_BLDG_CACHE.exists() and OSM_BLDG_CACHE.stat().st_size > 2048:
        print(f"[OSM-BLDG] Reusing cached {OSM_BLDG_CACHE.name} ({OSM_BLDG_CACHE.stat().st_size // 1024} KB)")
        return json.loads(OSM_BLDG_CACHE.read_text(encoding="utf-8"))

    query = (
        f"[out:json][timeout:45];"
        f'way["building"]({LAT_MIN:.6f},{LON_MIN:.6f},{LAT_MAX:.6f},{LON_MAX:.6f});'
        f"out geom qt;"
    )
    mirrors = [
        "https://overpass.private.coffee/api/interpreter",
        "https://maps.mail.ru/osm/tools/overpass/api/interpreter",
        "https://overpass-api.de/api/interpreter",
        "https://overpass.kumi.systems/api/interpreter",
    ]
    encoded = urllib.parse.urlencode({"data": query}).encode("utf-8")
    last_err = ""
    for url in mirrors:
        try:
            req = urllib.request.Request(
                url,
                data=encoded,
                headers={"User-Agent": "BeyondTheWall-JakartaCityPopulator/1.0"},
                method="POST",
            )
            with urllib.request.urlopen(req, timeout=65) as resp:
                raw = resp.read().decode("utf-8")
            parsed = json.loads(raw)
            if parsed.get("elements"):
                OSM_BLDG_CACHE.write_text(raw, encoding="utf-8")
                return parsed
        except Exception as exc:
            last_err = str(exc)
    raise RuntimeError(f"All Overpass mirrors failed: {last_err}")


def sample_grid(arr: np.ndarray, wx: float, wz: float) -> float:
    px, pz = world_to_px(wx, wz)
    ix = int(np.clip(round(px), 0, GRID_RES - 1))
    iz = int(np.clip(round(pz), 0, GRID_RES - 1))
    return float(arr[iz, ix])


def footprint_sample_points(wx: float, wz: float, half_w: float, half_d: float, yaw_deg: float) -> list[tuple[float, float]]:
    rad = math.radians(yaw_deg)
    ca, sa = math.cos(rad), math.sin(rad)
    pts = [(wx, wz)]
    for lx, lz in (
        (-half_w, -half_d),
        (half_w, -half_d),
        (half_w, half_d),
        (-half_w, half_d),
        (0.0, -half_d),
        (0.0, half_d),
        (-half_w, 0.0),
        (half_w, 0.0),
    ):
        pts.append((wx + lx * ca + lz * sa, wz - lx * sa + lz * ca))
    return pts


def sample_foundation_bounds(
    h_grid: np.ndarray, wx: float, wz: float, half_w: float, half_d: float, yaw_deg: float
) -> tuple[float, float, float]:
    ys = [sample_grid(h_grid, px, pz) for px, pz in footprint_sample_points(wx, wz, half_w, half_d, yaw_deg)]
    min_y, max_y = min(ys), max(ys)
    return min_y, max_y, max_y - min_y


def _build_tollway_keepout_grid() -> np.ndarray:
    """Builds a 2048x2048 float32 distance-from-tollway-corridor grid (in studs) using pure NumPy."""
    xs_1d = (np.arange(GRID_RES, dtype=np.float32) + 0.5) * VOXEL_STUDS - HALF_STUDS
    zs_1d = (np.arange(GRID_RES, dtype=np.float32) + 0.5) * VOXEL_STUDS - HALF_STUDS
    gx, gz = np.meshgrid(xs_1d, zs_1d)
    dist_sq = np.full((GRID_RES, GRID_RES), 1e10, dtype=np.float32)

    if SPLINE_LUAU_PATH.exists():
        txt = SPLINE_LUAU_PATH.read_text(encoding="utf-8")
        pts = [
            (float(m.group(1)), float(m.group(2)))
            for m in re.finditer(r"Pos\s*=\s*Vector3\.new\(\s*([-\d.]+)\s*,\s*[-\d.]+\s*,\s*([-\d.]+)\s*\)", txt)
        ]
        # Subsample every 2nd segment (~64-stud centers) with exact bounding window for <0.1s evaluation
        for wx, wz in pts:
            px, pz = world_to_px(wx, wz)
            ix0, ix1 = max(0, int(px) - 36), min(GRID_RES, int(px) + 37)
            iz0, iz1 = max(0, int(pz) - 36), min(GRID_RES, int(pz) + 37)
            d2 = (gx[iz0:iz1, ix0:ix1] - wx) ** 2 + (gz[iz0:iz1, ix0:ix1] - wz) ** 2
            np.minimum(dist_sq[iz0:iz1, ix0:ix1], d2, out=dist_sq[iz0:iz1, ix0:ix1])

    dist = np.sqrt(dist_sq)
    for x0, x1, z0, z1 in (
        (125.0, 865.0, 2375.0, 2625.0),
        (-3835.0, -3365.0, 1825.0, 2195.0),
        (-2390.0, -2300.0, -4045.0, -3595.0),
    ):
        dx = np.maximum(0.0, np.maximum(x0 - gx, gx - x1))
        dz = np.maximum(0.0, np.maximum(z0 - gz, gz - z1))
        np.minimum(dist, np.hypot(dx, dz), out=dist)
    return dist


TOLLWAY_DIST_STUDS = _build_tollway_keepout_grid()


def is_in_protected_zone(wx: float, wz: float, extra_pad: float = 0.0) -> bool:
    if abs(wx) <= (152.0 + extra_pad) and (2585.0 - extra_pad) <= wz <= (2935.0 + extra_pad):
        return True
    z_lim = 4025.0 if is_inside_safe_shelter_poly(wx, wz) else 3960.0
    if abs(wx) > (3960.0 - extra_pad) or wz < (-3960.0 + extra_pad) or wz > (z_lim - extra_pad):
        return True
    if dist_to_safe_shelter_wall(wx, wz) < (16.5 + extra_pad):
        return True
    if sample_grid(TOLLWAY_DIST_STUDS, wx, wz) < (38.0 + extra_pad):
        return True
    for ex, ez, er in CONVOY_EXCLUSIONS:
        if math.hypot(wx - ex, wz - ez) < (er + extra_pad):
            return True
    for mx, mz, mr in MONSTER_AND_NPC_EXCLUSIONS:
        if math.hypot(wx - mx, wz - mz) < (mr + extra_pad):
            return True
    return False


def district_id_for(wx: float, wz: float) -> str:
    dx = int(np.clip(math.floor((wx + HALF_STUDS) / 512.0), 0, 15))
    dz = int(np.clip(math.floor((wz + HALF_STUDS) / 512.0), 0, 15))
    return f"D_{dx:02d}_{dz:02d}"


def compute_road_tangent_yaw(dm: np.ndarray, wx: float, wz: float, window_px: int = 24) -> float:
    px, pz = world_to_px(wx, wz)
    ix, iz = int(round(px)), int(round(pz))
    z0, z1 = max(0, iz - window_px), min(GRID_RES, iz + window_px + 1)
    x0, x1 = max(0, ix - window_px), min(GRID_RES, ix + window_px + 1)
    sub_z, sub_x = np.where(dm[z0:z1, x0:x1] <= 1.8)
    if len(sub_x) < 6:
        sub_z, sub_x = np.where(dm[z0:z1, x0:x1] <= 3.0)
    if len(sub_x) < 6:
        return -88.0
    pts = np.column_stack([sub_x - np.mean(sub_x), sub_z - np.mean(sub_z)]).astype(np.float32)
    _, eigvecs = np.linalg.eigh(pts.T @ pts)
    vx, vz = float(eigvecs[0, 1]), float(eigvecs[1, 1])
    yaw = math.degrees(math.atan2(vx, vz))
    return yaw - 180.0 if yaw > 0.0 else yaw


def compute_face_road_yaw(grad_x: np.ndarray, grad_z: np.ndarray, wx: float, wz: float, poly_yaw_deg: float) -> float:
    gx = -sample_grid(grad_x, wx, wz)
    gz = -sample_grid(grad_z, wx, wz)
    if math.hypot(gx, gz) < 1e-4:
        return poly_yaw_deg
    # Blender +Y maps to GroundCF -Z (LookVector = (-sin(yaw), 0, -cos(yaw))), so point -Z toward the nearest street
    road_dir_deg = math.degrees(math.atan2(-gx, -gz))
    best_yaw = road_dir_deg
    best_diff = 999.0
    for k in range(4):
        cand = poly_yaw_deg + k * 90.0
        diff = abs(((cand - road_dir_deg + 180.0) % 360.0) - 180.0)
        if diff < best_diff:
            best_diff = diff
            best_yaw = ((cand + 180.0) % 360.0) - 180.0
    return round(best_yaw, 1)


def solve_ciliwung_bridges(h_grid: np.ndarray, w_grid: np.ndarray, dm_grid: np.ndarray) -> list[dict]:
    """Programmatically solve all highway carriageway spans and the Condet Smuggler suspension span across Ciliwung."""
    wet_road_z, wet_road_x = np.where((w_grid > 0) & (dm_grid <= 1.25))
    visited = np.zeros(len(wet_road_x), dtype=bool)
    clusters: list[tuple[float, float]] = []
    pts_world = [px_to_world(float(wet_road_x[i]), float(wet_road_z[i])) for i in range(len(wet_road_x))]

    # Cluster individual carriageway-over-water pixel groups (radius 26 studs separates divided highway lanes cleanly)
    for i in range(len(pts_world)):
        if visited[i]:
            continue
        queue = [i]
        visited[i] = True
        group = [pts_world[i]]
        while queue:
            cur = queue.pop()
            cx, cz = pts_world[cur]
            for j in range(len(pts_world)):
                if not visited[j] and math.hypot(pts_world[j][0] - cx, pts_world[j][1] - cz) <= 26.0:
                    visited[j] = True
                    queue.append(j)
                    group.append(pts_world[j])
        if len(group) >= 4:
            mx = float(np.mean([p[0] for p in group]))
            mz = float(np.mean([p[1] for p in group]))
            if abs(mx) <= 3850.0 and abs(mz) <= 3850.0:
                clusters.append((mx, mz))

    clusters.sort(key=lambda c: (round(c[1] / 400.0), c[1]))
    bridges: list[dict] = []
    for idx, (cx, cz) in enumerate(clusters):
        yaw_deg = round(compute_road_tangent_yaw(dm_grid, cx, cz, window_px=20), 1)
        yaw = math.radians(yaw_deg)
        dx, dz = math.sin(yaw), math.cos(yaw)

        # Recenter longitudinally on the river channel midpoint so both banks get symmetric overhang
        wet_s = [s for s in range(-120, 121, 4) if sample_grid(w_grid, cx + dx * s, cz + dz * s) > 0]
        s_shift = 0.5 * (min(wet_s) + max(wet_s)) if wet_s else 0.0
        bx = cx + dx * s_shift
        bz = cz + dz * s_shift

        nx, nz = math.cos(yaw), -math.sin(yaw)
        max_inner_y = max(
            sample_grid(h_grid, bx + dx * s + nx * lat, bz + dz * s + nz * lat)
            for s in range(-136, 137, 4)
            for lat in (-15.0, 0.0, 15.0)
        )
        # Add 3.2-stud clearance so 3D Terrain Decoration grass blades on bank crests never poke through asphalt
        deck_y = round(max_inner_y + 3.2, 1)
        bank_neg_y = round(sample_grid(h_grid, bx - dx * 182.0, bz - dz * 182.0), 1)
        bank_pos_y = round(sample_grid(h_grid, bx + dx * 182.0, bz + dz * 182.0), 1)

        corridor = "Simatupang_TanjungBarat" if bz < 2400.0 else "LentengAgung"
        lane_tag = f"Lane{idx + 1}"
        bridges.append({
            "Id": f"Bridge_{corridor}_{lane_tag}",
            "Key": "CiliwungHighwayBridge",
            "X": round(bx, 1),
            "Y": deck_y,
            "Z": round(bz, 1),
            "YawDeg": yaw_deg,
            "BankNegY": bank_neg_y,
            "BankPosY": bank_pos_y,
            "DistrictId": district_id_for(bx, bz),
        })

    # Programmatically solve narrowest perpendicular dry-to-dry river gorge crossing adjacent to SmugglerCamp (2204, 640)
    best_susp = None
    for cz in range(460, 820, 8):
        for cx in range(1980, 2220, 8):
            if sample_grid(w_grid, float(cx), float(cz)) == 0:
                continue
            for yaw_deg in range(-135, -45, 3):
                yaw = math.radians(yaw_deg)
                dx, dz = math.sin(yaw), math.cos(yaw)
                wet_s = [s for s in range(-64, 65, 4) if sample_grid(w_grid, cx + dx * s, cz + dz * s) > 0]
                if not wet_s:
                    continue
                s_min, s_max = min(wet_s), max(wet_s)
                if (s_max - s_min) >= 24 and s_min >= -40 and s_max <= 40 and abs(s_min + s_max) <= 8:
                    if sample_grid(w_grid, cx - dx * 56.0, cz - dz * 56.0) == 0 and sample_grid(w_grid, cx + dx * 56.0, cz + dz * 56.0) == 0:
                        hn = sample_grid(h_grid, cx - dx * 56.0, cz - dz * 56.0)
                        hp = sample_grid(h_grid, cx + dx * 56.0, cz + dz * 56.0)
                        score = math.hypot(cx - 2204.0, cz - 640.0) + abs(hn - hp) * 3.0
                        if best_susp is None or score < best_susp[0]:
                            best_susp = (score, float(cx), float(cz), float(yaw_deg), hn, hp)

    assert best_susp is not None, "Failed to solve Condet Smuggler suspension bridge!"
    _, scx, scz, syaw, shn, shp = best_susp
    s_rad = math.radians(syaw)
    sdx, sdz = math.sin(s_rad), math.cos(s_rad)
    s_deck_y = round(max(shn, shp) + 0.3, 1)
    bridges.append({
        "Id": "Bridge_Condet_SmugglerSuspension",
        "Key": "CondetSuspensionFootbridge",
        "X": round(scx, 1),
        "Y": s_deck_y,
        "Z": round(scz, 1),
        "YawDeg": round(syaw, 1),
        "BankNegY": round(sample_grid(h_grid, scx - sdx * 62.0, scz - sdz * 62.0), 1),
        "BankPosY": round(sample_grid(h_grid, scx + sdx * 62.0, scz + sdz * 62.0), 1),
        "DistrictId": district_id_for(scx, scz),
    })
    return bridges


def parse_osm_footprints(osm_data: dict) -> list[dict]:
    nodes: dict[int, tuple[float, float]] = {}
    for el in osm_data.get("elements", []):
        if el.get("type") == "node":
            gx, gz = latlon_to_grid(el["lat"], el["lon"])
            nodes[el["id"]] = px_to_world(gx, gz)

    footprints: list[dict] = []
    for el in osm_data.get("elements", []):
        if el.get("type") != "way":
            continue
        tags = el.get("tags", {})
        if "building" not in tags:
            continue
        if "geometry" in el:
            pts = [px_to_world(*latlon_to_grid(g["lat"], g["lon"])) for g in el["geometry"]]
        else:
            pts = [nodes[nid] for nid in el.get("nodes", []) if nid in nodes]
        if len(pts) < 4:
            continue
        xs = np.array([p[0] for p in pts[:-1]], dtype=np.float32)
        zs = np.array([p[1] for p in pts[:-1]], dtype=np.float32)
        cx = float(np.mean(xs))
        cz = float(np.mean(zs))
        if abs(cx) > 3940.0 or abs(cz) > 3940.0:
            continue

        best_len = -1.0
        edge_yaw = 0.0
        for i in range(len(pts) - 1):
            dx = pts[i + 1][0] - pts[i][0]
            dz = pts[i + 1][1] - pts[i][1]
            elen = math.hypot(dx, dz)
            if elen > best_len:
                best_len = elen
                edge_yaw = math.degrees(math.atan2(dx, dz))

        rad = math.radians(-edge_yaw)
        ca, sa = math.cos(rad), math.sin(rad)
        rx = (xs - cx) * ca - (zs - cz) * sa
        rz = (xs - cx) * sa + (zs - cz) * ca
        w_st = float(np.max(rx) - np.min(rx))
        d_st = float(np.max(rz) - np.min(rz))
        area = w_st * d_st
        if w_st < 10.0 or d_st < 10.0 or area < 140.0:
            continue

        btype = str(tags.get("building", "yes")).lower()
        raw_lvl = str(tags.get("building:levels", "")).strip()
        levels = int(raw_lvl) if raw_lvl.isdigit() else 0
        footprints.append({
            "cx": cx,
            "cz": cz,
            "w": w_st,
            "d": d_st,
            "area": area,
            "poly_yaw": edge_yaw,
            "btype": btype,
            "levels": levels,
        })
    print(f"[OSM-BLDG] Parsed {len(footprints)} valid in-bounds South Jakarta building polygons")
    return footprints


def main() -> None:
    osm_bldg = fetch_osm_buildings()
    footprints = parse_osm_footprints(osm_bldg)

    fin = np.load(OUT_DIR / "jaksel_final_2k.npz")
    osm_df = np.load(OUT_DIR / "osm_distance_fields.npz")
    h_grid = fin["height_studs"].astype(np.float32)
    w_grid = fin["water_mask"].astype(np.uint8)
    dc_grid = osm_df["dist_ciliwung"].astype(np.float32)
    dm_grid = osm_df["dist_major"].astype(np.float32)
    dn_grid = osm_df["dist_minor"].astype(np.float32)

    dz_dy, dz_dx = np.gradient(h_grid, VOXEL_STUDS)
    slope_grid = np.degrees(np.arctan(np.hypot(dz_dx, dz_dy)))

    nearest_road = np.minimum(dm_grid, dn_grid)
    rd_gz, rd_gx = np.gradient(nearest_road, 1.0)

    bridges = solve_ciliwung_bridges(h_grid, w_grid, dm_grid)

    def near_any_bridge(wx: float, wz: float, pad: float) -> bool:
        for b in bridges:
            lim = (176.0 if b["Key"] == "CiliwungHighwayBridge" else 76.0) + pad
            if math.hypot(wx - b["X"], wz - b["Z"]) < lim:
                return True
        return False

    placed_structures: list[dict] = []
    occupied_circles: list[tuple[float, float, float]] = []

    def footprint_clear(
        wx: float,
        wz: float,
        half_w: float,
        half_d: float,
        yaw_deg: float,
        radius: float,
        min_dm_px: float,
        min_dn_px: float,
        min_dc_px: float,
        min_volcano_dist: float = 1440.0,
    ) -> bool:
        if is_in_protected_zone(wx, wz, radius) or near_any_bridge(wx, wz, radius):
            return False
        if math.hypot(wx - VOLCANO_CX, wz - VOLCANO_CZ) < (min_volcano_dist + radius):
            return False
        for ox, oz, orad in occupied_circles:
            if math.hypot(wx - ox, wz - oz) < (radius + orad):
                return False
        for px, pz in footprint_sample_points(wx, wz, half_w, half_d, yaw_deg):
            if is_in_protected_zone(px, pz, 2.0):
                return False
            # Keep the graded +-28-stud South Breach vehicle trail up to Ring3CraterRim unobstructed
            if pz <= -950.0 and abs(px - VOLCANO_CX) < 36.0:
                return False
            if sample_grid(w_grid, px, pz) > 0:
                return False
            if sample_grid(dc_grid, px, pz) < min_dc_px:
                return False
            if sample_grid(dm_grid, px, pz) < min_dm_px:
                return False
            if sample_grid(dn_grid, px, pz) < min_dn_px:
                return False
            if sample_grid(slope_grid, px, pz) > 19.5:
                return False
        return True

    def place_building_class(
        candidates: list[dict],
        key: str,
        target_count: int,
        half_w: float,
        half_d: float,
        occ_radius: float,
        max_relief: float,
        min_dm_px: float,
        min_dn_px: float,
        min_dc_px: float,
    ) -> int:
        count = 0
        for fp in candidates:
            if count >= target_count:
                break
            wx, wz = round(fp["cx"], 1), round(fp["cz"], 1)
            yaw = compute_face_road_yaw(rd_gx, rd_gz, wx, wz, fp["poly_yaw"])
            if not footprint_clear(wx, wz, half_w, half_d, yaw, occ_radius * 0.88, min_dm_px, min_dn_px, min_dc_px):
                continue
            min_y, max_y, relief = sample_foundation_bounds(h_grid, wx, wz, half_w, half_d, yaw)
            # Anchor lobby slab at uphill max_y so walk-under lobby headroom stays >=13..16 studs while deep plinth buries downhill
            if relief > max_relief or min_y < 4.0:
                continue
            placed_structures.append({
                "Key": key,
                "X": round(wx, 1),
                "Y": round(max_y - 0.2, 1),
                "Z": round(wz, 1),
                "YawDeg": yaw,
                "DistrictId": district_id_for(wx, wz),
            })
            occupied_circles.append((wx, wz, occ_radius))
            count += 1
        return count

    tower_candidates = sorted(
        [
            fp for fp in footprints
            if not is_inside_safe_shelter_poly(fp["cx"], fp["cz"])
            and (fp["area"] >= 820.0 or fp["levels"] >= 5 or fp["btype"] in ("commercial", "office", "apartments", "public", "industrial", "retail"))
            and 10.0 <= sample_grid(dm_grid, fp["cx"], fp["cz"]) <= 75.0
        ],
        key=lambda f: (0 if 1500.0 <= f["cz"] <= 2880.0 else 1, -f["area"], sample_grid(dm_grid, f["cx"], f["cz"])),
    )
    towers_placed = place_building_class(
        tower_candidates, "SimatupangGlassTower", 60, 26.2, 20.2, 52.0, 8.0, min_dm_px=5.5, min_dn_px=3.0, min_dc_px=24.0
    )

    office_candidates = sorted(
        [
            fp for fp in footprints
            if not is_inside_safe_shelter_poly(fp["cx"], fp["cz"])
            and fp["area"] >= 460.0
            and (8.5 <= sample_grid(dm_grid, fp["cx"], fp["cz"]) <= 88.0 or 5.5 <= sample_grid(dn_grid, fp["cx"], fp["cz"]) <= 22.0)
        ],
        key=lambda f: (0 if (1450.0 <= f["cz"] <= 2880.0 and abs(f["cx"]) <= 2500.0) else 1, sample_grid(dm_grid, f["cx"], f["cz"]), -f["area"]),
    )
    offices_placed = place_building_class(
        office_candidates, "SimatupangMidOffice", 110, 19.2, 14.2, 39.0, 6.6, min_dm_px=5.2, min_dn_px=2.8, min_dc_px=22.0
    )

    # Overhead Highway Sign Gantries: verify both outer truss leg footprints sit off major AND minor asphalt
    gantries_placed = 0
    gantry_pts: list[tuple[float, float]] = []
    road_pz, road_px = np.where((dm_grid <= 0.8) & (dc_grid >= 38.0))
    rng = np.random.default_rng(20261207)
    for idx in rng.permutation(len(road_px)):
        if gantries_placed >= 20:
            break
        wx, wz = px_to_world(float(road_px[idx]), float(road_pz[idx]))
        if is_in_protected_zone(wx, wz, 55.0) or near_any_bridge(wx, wz, 95.0):
            continue
        if math.hypot(wx - VOLCANO_CX, wz - VOLCANO_CZ) < 1560.0:
            continue
        if any(math.hypot(wx - gx, wz - gz) < 280.0 for gx, gz in gantry_pts):
            continue
        if any(math.hypot(wx - ox, wz - oz) < (26.0 + orad) for ox, oz, orad in occupied_circles):
            continue
        yaw = compute_road_tangent_yaw(dm_grid, wx, wz, window_px=22)
        rad = math.radians(yaw)
        perp_x, perp_z = math.cos(rad), -math.sin(rad)
        legs_ok = True
        leg_ys = []
        for sgn in (-1.0, 1.0):
            lx, lz = wx + sgn * perp_x * 20.2, wz + sgn * perp_z * 20.2
            for px, pz in footprint_sample_points(lx, lz, 1.8, 2.4, yaw):
                if sample_grid(dm_grid, px, pz) < 4.55 or sample_grid(dn_grid, px, pz) < 2.8 or sample_grid(w_grid, px, pz) > 0:
                    legs_ok = False
                    break
            if not legs_ok:
                break
            leg_ys.append(sample_grid(h_grid, lx, lz))
        if not legs_ok or abs(leg_ys[0] - leg_ys[1]) > 3.2:
            continue

        placed_structures.append({
            "Key": "JakartaHighwaySignGantry",
            "X": round(wx, 1),
            "Y": round(max(leg_ys) - 0.3, 1),
            "Z": round(wz, 1),
            "YawDeg": round(yaw, 1),
            "DistrictId": district_id_for(wx, wz),
        })
        gantry_pts.append((wx, wz))
        occupied_circles.append((wx, wz, 26.0))
        gantries_placed += 1

    # Tactical Street Cover along road shoulders (clear central carriageway AND 0 minor cross-street blockage)
    cover_dims = {
        "WreckedTacticalPickup": (4.4, 9.6),
        "WreckedJakartaMinibus": (4.0, 8.2),
        "JakartaJerseyBarrier": (1.5, 5.9),
    }
    cover_pts: list[tuple[float, float]] = []
    pickups_placed = 0
    minibuses_placed = 0
    barriers_placed = 0

    def try_add_cover(c_key: str, cx: float, cz: float, cyaw: float, min_dm_corner: float = 2.5) -> bool:
        cx, cz = round(cx, 1), round(cz, 1)
        cyaw = round(((cyaw + 180.0) % 360.0) - 180.0, 1)
        hw, hd = cover_dims[c_key]
        if is_inside_safe_shelter_poly(cx, cz):
            return False
        if is_in_protected_zone(cx, cz, 12.0) or near_any_bridge(cx, cz, 26.0):
            return False
        if math.hypot(cx - VOLCANO_CX, cz - VOLCANO_CZ) < 1480.0:
            return False
        if any(math.hypot(cx - ox, cz - oz) < (14.0 + orad) for ox, oz, orad in occupied_circles):
            return False
        if any(math.hypot(cx - px, cz - pz) < 22.0 for px, pz in cover_pts):
            return False
        for px, pz in footprint_sample_points(cx, cz, hw, hd, cyaw):
            if is_in_protected_zone(px, pz, 2.0) or sample_grid(w_grid, px, pz) > 0:
                return False
            if sample_grid(dn_grid, px, pz) < 2.6 or sample_grid(dm_grid, px, pz) < min_dm_corner:
                return False
            if sample_grid(slope_grid, px, pz) > 14.5:
                return False
        _, max_y, relief = sample_foundation_bounds(h_grid, cx, cz, hw, hd, cyaw)
        if relief > 2.6:
            return False
        placed_structures.append({
            "Key": c_key,
            "X": round(cx, 1),
            "Y": round(max_y - 0.15, 1),
            "Z": round(cz, 1),
            "YawDeg": round(((cyaw + 180.0) % 360.0) - 180.0, 1),
            "DistrictId": district_id_for(cx, cz),
        })
        cover_pts.append((cx, cz))
        return True

    curated_cover = [
        ("JakartaJerseyBarrier", -22.0, 2548.0, 12.0),
        ("JakartaJerseyBarrier", 22.0, 2544.0, -14.0),
        ("WreckedTacticalPickup", -26.0, 2524.0, 28.0),
        ("WreckedJakartaMinibus", 28.0, 2528.0, -155.0),
        ("JakartaJerseyBarrier", -22.0, 1858.0, 8.0),
        ("JakartaJerseyBarrier", 22.0, 1782.0, -6.0),
        ("WreckedTacticalPickup", -26.0, 1838.0, 42.0),
        ("WreckedJakartaMinibus", 28.0, 1800.0, -132.0),
    ]
    for c_key, cx, cz, cyaw in curated_cover:
        if try_add_cover(c_key, cx, cz, cyaw, min_dm_corner=1.8):
            if c_key == "WreckedTacticalPickup":
                pickups_placed += 1
            elif c_key == "WreckedJakartaMinibus":
                minibuses_placed += 1
            else:
                barriers_placed += 1

    shoulder_pz, shoulder_px = np.where((3.8 <= dm_grid) & (dm_grid <= 6.2) & (dn_grid >= 4.0) & (dc_grid >= 30.0))
    for idx in rng.permutation(len(shoulder_px)):
        if pickups_placed >= 85 and minibuses_placed >= 75 and barriers_placed >= 160:
            break
        wx, wz = px_to_world(float(shoulder_px[idx]), float(shoulder_pz[idx]))
        road_yaw = compute_road_tangent_yaw(dm_grid, wx, wz, window_px=16)
        roll = float(rng.random())
        if roll < 0.28 and pickups_placed < 85:
            c_key = "WreckedTacticalPickup"
            cyaw = road_yaw + float(rng.uniform(-20.0, 20.0))
        elif roll < 0.54 and minibuses_placed < 75:
            c_key = "WreckedJakartaMinibus"
            cyaw = road_yaw + float(rng.uniform(-18.0, 18.0))
        elif barriers_placed < 160:
            c_key = "JakartaJerseyBarrier"
            cyaw = road_yaw + float(rng.choice([0.0, 6.0, -6.0]))
        else:
            continue
        if try_add_cover(c_key, wx, wz, cyaw, min_dm_corner=2.5):
            if c_key == "WreckedTacticalPickup":
                pickups_placed += 1
            elif c_key == "WreckedJakartaMinibus":
                minibuses_placed += 1
            else:
                barriers_placed += 1

    # Batch 2B: Populate Ring 1 & Ring 2 Ruko Shophouses, Ring 2 Breached CQB Kampung Houses, Merged Blocks & Gang Portals
    # Exclude Ring3GroundZero (cz < -1380) so intact residential/commercial blocks stay out of the volcanic wasteland
    fp_r1_r2 = [
        footprints[i]
        for i in rng.permutation(len(footprints))
        if footprints[i]["cz"] >= -1380.0
    ]

    ruko_ent_candidates = [
        fp for fp in fp_r1_r2
        if (6.0 <= sample_grid(dm_grid, fp["cx"], fp["cz"]) <= 28.0 or 4.0 <= sample_grid(dn_grid, fp["cx"], fp["cz"]) <= 11.0)
    ]
    ruko_ent_placed = place_building_class(
        ruko_ent_candidates, "RukoRollingDoor_Enterable", 180, 10.3, 12.6, 22.0, 6.2, min_dm_px=5.2, min_dn_px=2.8, min_dc_px=22.0
    )

    ruko_row_candidates = [
        fp for fp in fp_r1_r2
        if fp["area"] >= 280.0
        and (7.5 <= sample_grid(dm_grid, fp["cx"], fp["cz"]) <= 44.0 or 5.0 <= sample_grid(dn_grid, fp["cx"], fp["cz"]) <= 14.0)
    ]
    ruko_row_placed = place_building_class(
        ruko_row_candidates, "RukoRowBlock_Closed", 220, 23.1, 12.6, 31.5, 6.8, min_dm_px=5.2, min_dn_px=2.8, min_dc_px=22.0
    )

    # Place KampungHouse_Breached CQB arenas across Ring 2 & outer Ring 1 residential blocks (-1380 <= cz <= 2350)
    kamp_br_candidates = [
        fp for fp in fp_r1_r2
        if -1380.0 <= fp["cz"] <= 2350.0 and sample_grid(dm_grid, fp["cx"], fp["cz"]) >= 10.5
    ]
    kamp_br_placed = place_building_class(
        kamp_br_candidates, "KampungHouse_Breached", 210, 11.4, 11.2, 20.5, 6.2, min_dm_px=5.2, min_dn_px=2.7, min_dc_px=21.0
    )

    kamp_cl_placed = place_building_class(
        fp_r1_r2, "KampungClusterBlock", 520, 19.2, 14.0, 26.8, 6.8, min_dm_px=5.2, min_dn_px=2.7, min_dc_px=21.0
    )

    # Dense Safe Shelter Walled Town Pass: line the brown-road blocks inside SafeShelterPolygon with lively shophouses & homes
    town_candidates: list[dict] = [
        fp for fp in footprints
        if is_inside_safe_shelter_poly(fp["cx"], fp["cz"])
    ]
    for tx_i in range(-1960, 145, 28):
        for tz_i in range(2760, 4035, 28):
            if is_inside_safe_shelter_poly(float(tx_i), float(tz_i)):
                dn_v = sample_grid(dn_grid, float(tx_i), float(tz_i))
                if 3.6 <= dn_v <= 16.0:
                    town_candidates.append({"cx": float(tx_i), "cz": float(tz_i), "poly_yaw": 0.0, "area": 320.0})
    town_ruko_cands = [c for c in town_candidates if 3.8 <= sample_grid(dn_grid, c["cx"], c["cz"]) <= 7.8]
    rng.shuffle(town_ruko_cands)
    rng.shuffle(town_candidates)
    ruko_ent_placed += place_building_class(
        town_ruko_cands, "RukoRollingDoor_Enterable", 58, 10.3, 12.6, 20.0, 6.2, min_dm_px=5.2, min_dn_px=2.8, min_dc_px=20.0
    )
    ruko_row_placed += place_building_class(
        town_ruko_cands, "RukoRowBlock_Closed", 28, 23.1, 12.6, 29.0, 6.8, min_dm_px=5.2, min_dn_px=2.8, min_dc_px=20.0
    )
    kamp_br_placed += place_building_class(
        town_candidates, "KampungHouse_Breached", 92, 11.4, 11.2, 19.0, 6.2, min_dm_px=5.2, min_dn_px=2.7, min_dc_px=20.0
    )
    kamp_cl_placed += place_building_class(
        town_candidates, "KampungClusterBlock", 48, 19.2, 14.0, 25.5, 6.8, min_dm_px=5.2, min_dn_px=2.7, min_dc_px=20.0
    )

    # RT/RW Black-Yellow Gang Portals placed specifically at Major-to-Minor Gang Entrances & 3+/4-Way Minor Intersections
    def count_minor_branches(ix: int, iz: int, r_px: int = 7) -> int:
        ring = []
        for k in range(20):
            ang = 2.0 * math.pi * k / 20.0
            rx = int(np.clip(round(ix + math.cos(ang) * r_px), 0, GRID_RES - 1))
            rz = int(np.clip(round(iz + math.sin(ang) * r_px), 0, GRID_RES - 1))
            ring.append(1 if dn_grid[rz, rx] <= 1.35 else 0)
        if all(v == 1 for v in ring):
            return 0
        return sum(1 for k in range(20) if ring[k] == 1 and ring[(k - 1) % 20] == 0)

    portals_placed = 0
    portal_pts: list[tuple[float, float]] = []
    ent_pz, ent_px = np.where((dn_grid <= 0.65) & (5.0 <= dm_grid) & (dm_grid <= 14.5) & (dc_grid >= 26.0))
    jct_pz, jct_px = np.where((dn_grid <= 0.65) & (dm_grid > 14.5) & (dc_grid >= 26.0))
    jct_keep = [i for i in rng.permutation(len(jct_px)) if count_minor_branches(int(jct_px[i]), int(jct_pz[i])) >= 3]
    ordered_portal_pixels = (
        [(int(ent_px[i]), int(ent_pz[i])) for i in rng.permutation(len(ent_px))]
        + [(int(jct_px[i]), int(jct_pz[i])) for i in jct_keep]
    )

    for px_i, pz_i in ordered_portal_pixels:
        if portals_placed >= 96:
            break
        wx, wz = px_to_world(float(px_i), float(pz_i))
        if wz < -1380.0:
            continue
        if is_in_protected_zone(wx, wz, 32.0) or near_any_bridge(wx, wz, 56.0):
            continue
        if math.hypot(wx - VOLCANO_CX, wz - VOLCANO_CZ) < 1500.0:
            continue
        if any(math.hypot(wx - px, wz - pz) < 130.0 for px, pz in portal_pts):
            continue
        if any(math.hypot(wx - ox, wz - oz) < (14.5 + orad) for ox, oz, orad in occupied_circles):
            continue

        yaw = compute_road_tangent_yaw(dn_grid, wx, wz, window_px=12)
        rad = math.radians(yaw)
        perp_x, perp_z = math.cos(rad), -math.sin(rad)
        legs_ok = True
        leg_ys = []
        for sgn in (-1.0, 1.0):
            lx, lz = wx + sgn * perp_x * 11.8, wz + sgn * perp_z * 11.8
            for px, pz in footprint_sample_points(lx, lz, 1.5, 1.8, yaw):
                if sample_grid(dn_grid, px, pz) < 2.20 or sample_grid(dm_grid, px, pz) < 4.55 or sample_grid(w_grid, px, pz) > 0:
                    legs_ok = False
                    break
            if not legs_ok:
                break
            leg_ys.append(sample_grid(h_grid, lx, lz))
        if not legs_ok or abs(leg_ys[0] - leg_ys[1]) > 2.8:
            continue

        placed_structures.append({
            "Key": "JakartaKampungPortal",
            "X": round(wx, 1),
            "Y": round(max(leg_ys) - 0.25, 1),
            "Z": round(wz, 1),
            "YawDeg": round(yaw, 1),
            "DistrictId": district_id_for(wx, wz),
        })
        portal_pts.append((wx, wz))
        occupied_circles.append((wx, wz, 15.5))
        portals_placed += 1

    # Single source of truth for Batch 2C SmugglerCamp & outpost prop half-extents and plinth tolerances
    camp_prop_dims: dict[str, tuple[float, float, float]] = {
        "SmugglerTarpCanopy": (9.2, 7.6, 2.2),
        "OutlawBountyBoard": (5.5, 1.9, 2.0),
        "ContrabandCrateStack": (4.3, 3.2, 0.9),
        "BurningOilDrum": (1.7, 1.7, 0.9),
    }
    smuggler_local_exclusions = [
        (2192.0, 576.0, 14.5),
        (2206.0, 576.0, 11.5),
        (2204.0, 640.0, 10.5),
        (2242.0, 546.0, 17.5),
        (2236.0, 608.0, 17.5),
    ]
    camp_props_occupied: list[tuple[float, float, float]] = []

    def smuggler_spot_valid(key: str, cx: float, cz: float, yaw: float, sep_rad: float, sink: float) -> tuple[bool, float]:
        hw, hd, max_plinth = camp_prop_dims[key]
        # Keep suspension footbridge walkway landing corridor (Z=644, X=2088..2212) completely unobstructed
        if 2086.0 <= cx <= 2213.0 and abs(cz - 644.0) < (9.5 + max(hw, hd)):
            return False, 0.0
        for ex, ez, er in smuggler_local_exclusions:
            if math.hypot(cx - ex, cz - ez) < (er + max(hw, hd) * 0.5):
                return False, 0.0
        for ox, oz, orad in camp_props_occupied:
            if math.hypot(cx - ox, cz - oz) < (sep_rad + orad):
                return False, 0.0
        for px, pz in footprint_sample_points(cx, cz, hw, hd, yaw):
            if sample_grid(w_grid, px, pz) > 0 or sample_grid(slope_grid, px, pz) > 16.5:
                return False, 0.0
        min_y, max_y, relief = sample_foundation_bounds(h_grid, cx, cz, hw, hd, yaw)
        if (max_y - sink - min_y) > max_plinth or relief > (max_plinth + sink):
            return False, 0.0
        return True, max_y

    terrace_grid_pts = [
        (float(tx), float(tz))
        for tx in range(2162, 2234, 3)
        for tz in range(512, 682, 3)
        if sample_grid(w_grid, float(tx), float(tz)) == 0 and sample_grid(h_grid, float(tx), float(tz)) <= 6.0
    ]

    def place_camp_asset(key: str, sep_rad: float, preferred: list[tuple[float, float, float]], sink: float = 0.15) -> int:
        placed = 0
        for px0, pz0, pyaw in preferred:
            chosen = None
            ok, my = smuggler_spot_valid(key, px0, pz0, pyaw, sep_rad, sink)
            if ok:
                chosen = (px0, my - sink, pz0, pyaw)
            else:
                nearest = sorted(terrace_grid_pts, key=lambda pt: math.hypot(pt[0] - px0, pt[1] - pz0))
                for tx, tz in nearest:
                    ok2, my2 = smuggler_spot_valid(key, tx, tz, pyaw, sep_rad, sink)
                    if ok2:
                        chosen = (tx, my2 - sink, tz, pyaw)
                        break
            if chosen:
                cx, cy, cz, cyaw = chosen
                placed_structures.append({
                    "Key": key,
                    "X": round(cx, 1),
                    "Y": round(cy, 1),
                    "Z": round(cz, 1),
                    "YawDeg": round(cyaw, 1),
                    "DistrictId": district_id_for(cx, cz),
                })
                camp_props_occupied.append((cx, cz, sep_rad))
                occupied_circles.append((cx, cz, sep_rad))
                placed += 1
        return placed

    tarps_placed = place_camp_asset(
        "SmugglerTarpCanopy",
        11.5,
        [
            (2192.0, 544.0, -90.0),
            (2214.0, 600.0, -84.0),
            (2186.0, 616.0, -12.0),
        ],
        sink=0.2,
    )
    bounty_placed = place_camp_asset(
        "OutlawBountyBoard",
        6.5,
        [(2180.0, 586.0, -135.0)],
        sink=0.2,
    )
    crates_placed = place_camp_asset(
        "ContrabandCrateStack",
        5.6,
        [
            (2182.0, 556.0, 18.0),
            (2204.0, 550.0, -34.0),
            (2218.0, 584.0, 76.0),
            (2200.0, 618.0, -110.0),
            (2198.0, 658.0, -8.0),
        ],
        sink=0.15,
    )

    # Guarantee 2 ContrabandCrateStacks at dry bridgeheads (West suspension landing + Tanjung Barat highway bridge shoulder)
    bridge_crates_placed = 0
    crate_hw, crate_hd, crate_max_plinth = camp_prop_dims["ContrabandCrateStack"]

    def try_place_world_prop(key: str, wx: float, wz: float, yaw: float, sep_rad: float, sink: float) -> bool:
        hw, hd, max_plinth = camp_prop_dims[key]
        if is_in_protected_zone(wx, wz, sep_rad):
            return False
        if any(math.hypot(wx - ox, wz - oz) < (sep_rad + orad) for ox, oz, orad in occupied_circles):
            return False
        for px, pz in footprint_sample_points(wx, wz, hw, hd, yaw):
            if is_in_protected_zone(px, pz, 1.0) or sample_grid(w_grid, px, pz) > 0:
                return False
            if pz <= -950.0 and abs(px - VOLCANO_CX) < 36.0:
                return False
            if sample_grid(dm_grid, px, pz) < 4.55 or sample_grid(dn_grid, px, pz) < 2.50:
                return False
        min_y, max_y, _ = sample_foundation_bounds(h_grid, wx, wz, hw, hd, yaw)
        iy = round(max_y - sink, 1)
        if (iy - min_y) > max_plinth:
            return False
        placed_structures.append({
            "Key": key,
            "X": round(wx, 1),
            "Y": iy,
            "Z": round(wz, 1),
            "YawDeg": round(yaw, 1),
            "DistrictId": district_id_for(wx, wz),
        })
        occupied_circles.append((wx, wz, sep_rad))
        return True

    for wx_try in range(2084, 1980, -4):
        placed_west = False
        for wz_try in (626.0, 662.0, 618.0, 670.0, 608.0, 680.0):
            if try_place_world_prop("ContrabandCrateStack", float(wx_try), wz_try, 85.0, 5.6, 0.15):
                crates_placed += 1
                bridge_crates_placed += 1
                placed_west = True
                break
        if placed_west:
            break

    hb0 = bridges[0]
    for dx_b in range(-210, 215, 10):
        placed_hwy = False
        for dz_b in (-42.0, 42.0, -54.0, 54.0):
            if math.hypot(dx_b, dz_b) < 48.0:
                continue
            if try_place_world_prop("ContrabandCrateStack", hb0["X"] + dx_b, hb0["Z"] + dz_b, hb0["YawDeg"], 5.6, 0.15):
                crates_placed += 1
                bridge_crates_placed += 1
                placed_hwy = True
                break
        if placed_hwy:
            break
    assert bridge_crates_placed >= 2, f"Expected >=2 bridgehead ContrabandCrateStacks, got {bridge_crates_placed}"

    drums_placed = place_camp_asset(
        "BurningOilDrum",
        4.0,
        [
            (2184.0, 572.0, 0.0),
            (2202.0, 594.0, 40.0),
            (2196.0, 632.0, -25.0),
        ],
        sink=0.15,
    )
    # Place 2 outpost fire drums along dry shoulders outside the +-28-stud graded South Breach trail
    for ox_base, oz_base in ((-282.0, -1180.0), (-158.0, -1420.0), (-184.0, 196.0), (54.0, 1792.0)):
        if drums_placed >= 5:
            break
        for dx_o in (0.0, -12.0, 12.0, -24.0, 24.0):
            if try_place_world_prop("BurningOilDrum", ox_base + dx_o, oz_base, 0.0, 4.5, 0.15):
                drums_placed += 1
                break

    # Populate Ring3ScorchedShell across the full Ring 3 wasteland (-3920..3920, -3920..-1000) while prioritizing South Breach flanks
    shells_placed = 0
    shells_flanking_breach = 0
    r3_candidates = [
        {"cx": fp["cx"], "cz": fp["cz"], "poly_yaw": fp["poly_yaw"]}
        for fp in footprints
        if fp["cz"] <= -1000.0
        and math.hypot(fp["cx"] - VOLCANO_CX, fp["cz"] - VOLCANO_CZ) >= 760.0
    ]
    for gx_i in range(-1060, 640, 44):
        for gz_i in range(-1830, -1005, 48):
            if 760.0 <= math.hypot(gx_i - VOLCANO_CX, gz_i - VOLCANO_CZ) <= 1660.0 and abs(gx_i - VOLCANO_CX) >= 52.0:
                r3_candidates.append({"cx": float(gx_i), "cz": float(gz_i), "poly_yaw": float(rng.uniform(-180.0, 180.0))})
    for gx_i in range(-3880, 3881, 110):
        for gz_i in range(-3880, -1280, 110):
            if math.hypot(gx_i - VOLCANO_CX, gz_i - VOLCANO_CZ) >= 780.0 and abs(gx_i - VOLCANO_CX) >= 52.0:
                r3_candidates.append({"cx": float(gx_i), "cz": float(gz_i), "poly_yaw": float(rng.uniform(-180.0, 180.0))})

    # Prioritize positions flanking the South Breach climb (|X - VOLCANO_CX| <= 460) first, then spread across Ring 3
    r3_candidates.sort(key=lambda c: (0 if (-1120.0 <= c["cx"] <= 680.0 and -1840.0 <= c["cz"] <= -1000.0 and abs(c["cx"] - VOLCANO_CX) <= 460.0) else 1, float(rng.uniform(0.0, 1000.0))))

    for cand in r3_candidates:
        if shells_placed >= 140:
            break
        wx, wz = round(cand["cx"], 1), round(cand["cz"], 1)
        yaw = compute_face_road_yaw(rd_gx, rd_gz, wx, wz, cand["poly_yaw"])
        if not footprint_clear(wx, wz, 12.0, 10.0, yaw, 32.0, min_dm_px=5.0, min_dn_px=2.7, min_dc_px=18.0, min_volcano_dist=740.0):
            continue
        min_y, max_y, relief = sample_foundation_bounds(h_grid, wx, wz, 12.0, 10.0, yaw)
        if relief > 7.1 or min_y < 4.0:
            continue
        placed_structures.append({
            "Key": "Ring3ScorchedShell",
            "X": round(wx, 1),
            "Y": round(max_y - 0.2, 1),
            "Z": round(wz, 1),
            "YawDeg": yaw,
            "DistrictId": district_id_for(wx, wz),
        })
        occupied_circles.append((wx, wz, 32.0))
        shells_placed += 1
        if abs(wx - VOLCANO_CX) <= 480.0 and -1840.0 <= wz <= -1000.0:
            shells_flanking_breach += 1
    assert shells_placed >= 60 and shells_flanking_breach >= 10, (
        f"Ring3ScorchedShell Ring 3 coverage insufficient: total={shells_placed}, breach={shells_flanking_breach}"
    )

    trees_placed = 0
    tree_pts: list[tuple[float, float]] = []
    tree_pz, tree_px = np.where(
        (w_grid == 0)
        & (slope_grid <= 14.5)
        & (dc_grid >= 15.0)
        & (((4.8 <= dm_grid) & (dm_grid <= 24.0) & (dn_grid >= 3.2)) | ((3.4 <= dn_grid) & (dn_grid <= 16.0) & (dm_grid >= 5.0)))
    )
    for idx in rng.permutation(len(tree_px)):
        if trees_placed >= 520:
            break
        wx, wz = px_to_world(float(tree_px[idx]), float(tree_pz[idx]))
        if wz < -1550.0 or math.hypot(wx - VOLCANO_CX, wz - VOLCANO_CZ) < 1350.0:
            continue
        if is_in_protected_zone(wx, wz, 14.0) or near_any_bridge(wx, wz, 34.0):
            continue
        if any(math.hypot(wx - tx, wz - tz) < 24.0 for tx, tz in tree_pts):
            continue
        if any(math.hypot(wx - ox, wz - oz) < (9.5 + orad) for ox, oz, orad in occupied_circles):
            continue
        tyaw = round(float(rng.uniform(-180.0, 180.0)), 1)
        trunk_ok = True
        for px, pz in footprint_sample_points(wx, wz, 2.3, 2.3, tyaw):
            if sample_grid(w_grid, px, pz) > 0 or sample_grid(dm_grid, px, pz) < 4.5 or sample_grid(dn_grid, px, pz) < 2.6:
                trunk_ok = False
                break
        if not trunk_ok:
            continue
        min_y, max_y, relief = sample_foundation_bounds(h_grid, wx, wz, 2.3, 2.3, tyaw)
        if relief > 2.6 or min_y < -8.0:
            continue
        placed_structures.append({
            "Key": "TropicalBanyanTree",
            "X": round(wx, 1),
            "Y": round(max_y - 0.2, 1),
            "Z": round(wz, 1),
            "YawDeg": tyaw,
            "DistrictId": district_id_for(wx, wz),
        })
        tree_pts.append((wx, wz))
        occupied_circles.append((wx, wz, 8.5))
        trees_placed += 1

    # Test full 5.6x5.1 half-extents of TropicalUnderbrushCluster against >=4.55 major & >=2.50 minor road margins
    brush_placed = 0
    brush_pts: list[tuple[float, float]] = []
    brush_pz, brush_px = np.where(
        (w_grid == 0)
        & (slope_grid <= 13.5)
        & (dc_grid >= 10.0)
        & (((5.8 <= dm_grid) & (dm_grid <= 24.0) & (dn_grid >= 3.8)) | ((4.0 <= dn_grid) & (dn_grid <= 16.0) & (dm_grid >= 6.0)))
    )
    for idx in rng.permutation(len(brush_px)):
        if brush_placed >= 720:
            break
        wx, wz = px_to_world(float(brush_px[idx]), float(brush_pz[idx]))
        if wz < -1550.0 or math.hypot(wx - VOLCANO_CX, wz - VOLCANO_CZ) < 1320.0:
            continue
        if is_in_protected_zone(wx, wz, 12.0) or near_any_bridge(wx, wz, 28.0):
            continue
        if any(math.hypot(wx - bx, wz - bz) < 12.5 for bx, bz in brush_pts):
            continue
        if any(math.hypot(wx - ox, wz - oz) < (6.0 + orad) for ox, oz, orad in occupied_circles):
            continue
        byaw = round(float(rng.uniform(-180.0, 180.0)), 1)
        bush_ok = True
        for px, pz in footprint_sample_points(wx, wz, 5.6, 5.1, byaw):
            if is_in_protected_zone(px, pz, 1.0) or sample_grid(w_grid, px, pz) > 0:
                bush_ok = False
                break
            if sample_grid(dm_grid, px, pz) < 4.55 or sample_grid(dn_grid, px, pz) < 2.50:
                bush_ok = False
                break
        if not bush_ok:
            continue
        min_y, max_y, _ = sample_foundation_bounds(h_grid, wx, wz, 5.6, 5.1, byaw)
        iy_b = round(max_y - 0.35, 1)
        if (iy_b - min_y) > 1.3:
            continue
        placed_structures.append({
            "Key": "TropicalUnderbrushCluster",
            "X": round(wx, 1),
            "Y": iy_b,
            "Z": round(wz, 1),
            "YawDeg": byaw,
            "DistrictId": district_id_for(wx, wz),
        })
        brush_pts.append((wx, wz))
        brush_placed += 1

    # Comprehensive Oriented-2D Safety Assertions across ALL Bridges and ALL Batch 2A + 2B + 2C Structures
    footprint_sizes = {
        "SimatupangGlassTower": (26.2, 20.2, 5.4, 2.9, 8.2),
        "SimatupangTower_V2": (24.2, 19.2, 5.4, 2.9, 8.2),
        "SimatupangTower_V3": (27.2, 18.2, 5.4, 2.9, 8.2),
        "SimatupangMidOffice": (19.2, 14.2, 5.1, 2.7, 6.8),
        "SimatupangMidOffice_V2": (18.2, 14.2, 5.1, 2.7, 6.8),
        "SimatupangMidOffice_V3": (20.2, 18.2, 5.1, 2.7, 6.8),
        "WreckedTacticalPickup": (4.4, 9.6, 1.7, 2.5, 3.0),
        "WreckedJakartaMinibus": (4.0, 8.2, 1.7, 2.5, 3.0),
        "JakartaJerseyBarrier": (1.5, 5.9, 1.7, 2.5, 3.0),
        "RukoRollingDoor_Enterable": (10.3, 12.6, 5.0, 2.7, 6.5),
        "Ruko_V2": (10.2, 12.6, 5.0, 2.7, 6.5),
        "RukoRowBlock_Closed": (23.1, 12.6, 5.0, 2.7, 7.0),
        "KampungHouse_Breached": (11.4, 11.2, 5.0, 2.6, 6.5),
        "KampungHouse_V2": (11.2, 10.2, 5.0, 2.6, 6.5),
        "KampungHouse_V3": (9.2, 11.2, 5.0, 2.6, 6.5),
        "KampungHouse_V4": (9.2, 8.2, 5.0, 2.6, 6.5),
        "KampungClusterBlock": (19.2, 14.0, 5.0, 2.6, 7.0),
        "Ring3ScorchedShell": (12.0, 10.0, 4.9, 2.6, 7.5),
        "TropicalBanyanTree": (2.3, 2.3, 4.45, 2.5, 3.5),
        "TropicalBanyanTree_V2": (2.3, 2.3, 4.45, 2.5, 3.5),
        "TropicalTrembesi_V3": (2.3, 2.3, 4.45, 2.5, 3.5),
        "TropicalKapokPalm_V4": (2.3, 2.3, 4.45, 2.5, 3.5),
        "TropicalUnderbrushCluster": (5.6, 5.1, 4.5, 2.45, 1.35),
        "TropicalUnderbrush_V2": (5.6, 5.1, 4.5, 2.45, 1.35),
        "TropicalUnderbrush_V3": (5.6, 5.1, 4.5, 2.45, 1.35),
        "TropicalUnderbrush_V4": (5.6, 5.1, 4.5, 2.45, 1.35),
        "ContrabandCrateStack": (4.3, 3.2, 4.5, 2.45, 0.95),
        "BurningOilDrum": (1.7, 1.7, 4.5, 2.45, 0.95),
    }

    def variant_fits(item: dict, cand_key: str) -> bool:
        hw, hd, min_dm, min_dn, max_plinth = footprint_sizes[cand_key]
        ix, iy, iz, iyaw = item["X"], item["Y"], item["Z"], item["YawDeg"]
        min_y, max_y, _ = sample_foundation_bounds(h_grid, ix, iz, hw, hd, iyaw)
        if (max_y - iy) > 0.6 or (iy - min_y) > max_plinth:
            return False
        for sx, sz in footprint_sample_points(ix, iz, hw, hd, iyaw):
            if sample_grid(w_grid, sx, sz) != 0:
                return False
            if sample_grid(dm_grid, sx, sz) < min_dm or sample_grid(dn_grid, sx, sz) < min_dn:
                return False
            if (sz <= -950.0 and abs(sx - VOLCANO_CX) < 34.0) or is_in_protected_zone(sx, sz, 0.0):
                return False
        return True

    # Distribute Sculta+Blender prop variants deterministically across placed trees, bushes, houses, and buildings
    _variant_pools = {
        "TropicalBanyanTree": ("TropicalBanyanTree", "TropicalBanyanTree_V2", "TropicalTrembesi_V3", "TropicalKapokPalm_V4"),
        "TropicalUnderbrushCluster": ("TropicalUnderbrushCluster", "TropicalUnderbrush_V2", "TropicalUnderbrush_V3", "TropicalUnderbrush_V4"),
        "SimatupangGlassTower": ("SimatupangGlassTower", "SimatupangTower_V2", "SimatupangTower_V3"),
        "SimatupangMidOffice": ("SimatupangMidOffice", "SimatupangMidOffice_V2", "SimatupangMidOffice_V3"),
        "KampungHouse_Breached": ("KampungHouse_Breached", "KampungHouse_V2", "KampungHouse_V3", "KampungHouse_V4"),
        "RukoRollingDoor_Enterable": ("RukoRollingDoor_Enterable", "Ruko_V2"),
    }
    _vc = {k: 0 for k in _variant_pools}
    for item in placed_structures:
        k = item["Key"]
        pool = _variant_pools.get(k)
        if not pool:
            continue
        start_idx = _vc[k]
        _vc[k] += 1
        for offset in range(len(pool)):
            cand = pool[(start_idx + offset) % len(pool)]
            if cand == k or variant_fits(item, cand):
                item["Key"] = cand
                break
    for item in placed_structures:
        ix, iy, iz, iyaw = item["X"], item["Y"], item["Z"], item["YawDeg"]
        key = item["Key"]
        in_smuggler_terrace = (key in camp_prop_dims) and (2155.0 <= ix <= 2240.0 and 505.0 <= iz <= 688.0)
        if in_smuggler_terrace:
            chw, chd, c_plinth = camp_prop_dims[key]
            c_min_y, c_max_y, _ = sample_foundation_bounds(h_grid, ix, iz, chw, chd, iyaw)
            assert (c_max_y - iy) <= 0.6 and (iy - c_min_y) <= (c_plinth + 0.1), f"{key} bad plinth in SmugglerCamp"
            for sx, sz in footprint_sample_points(ix, iz, chw, chd, iyaw):
                assert sample_grid(w_grid, sx, sz) == 0, f"{key} touches Ciliwung water at ({sx},{sz})"
            continue
        if key == "JakartaHighwaySignGantry":
            rad = math.radians(iyaw)
            px_n, pz_n = math.cos(rad), -math.sin(rad)
            for sgn in (-1.0, 1.0):
                lx, lz = ix + sgn * px_n * 20.2, iz + sgn * pz_n * 20.2
                for sx, sz in footprint_sample_points(lx, lz, 1.7, 2.2, iyaw):
                    assert sample_grid(w_grid, sx, sz) == 0, f"Gantry post touches water at ({sx},{sz})"
                    assert sample_grid(dm_grid, sx, sz) >= 4.45, f"Gantry post intrudes major road at ({sx},{sz})"
                    assert sample_grid(dn_grid, sx, sz) >= 2.6, f"Gantry post blocks minor road at ({sx},{sz})"
        elif key == "JakartaKampungPortal":
            rad = math.radians(iyaw)
            px_n, pz_n = math.cos(rad), -math.sin(rad)
            for sgn in (-1.0, 1.0):
                lx, lz = ix + sgn * px_n * 11.8, iz + sgn * pz_n * 11.8
                for sx, sz in footprint_sample_points(lx, lz, 1.5, 1.8, iyaw):
                    assert sample_grid(w_grid, sx, sz) == 0, f"Portal post touches water at ({sx},{sz})"
                    assert sample_grid(dm_grid, sx, sz) >= 4.5, f"Portal post intrudes major road at ({sx},{sz})"
                    assert sample_grid(dn_grid, sx, sz) >= 2.15, f"Portal post blocks minor road at ({sx},{sz})"
        else:
            hw, hd, min_dm, min_dn, max_plinth = footprint_sizes[key]
            min_y, max_y, _ = sample_foundation_bounds(h_grid, ix, iz, hw, hd, iyaw)
            assert (max_y - iy) <= 0.6, f"{key} buried on uphill corner (max_y={max_y}, iy={iy})!"
            assert (iy - min_y) <= max_plinth, f"{key} plinth floats on downhill corner (min_y={min_y}, iy={iy})!"
            for sx, sz in footprint_sample_points(ix, iz, hw, hd, iyaw):
                assert sample_grid(w_grid, sx, sz) == 0, f"{key} overlaps Ciliwung water at ({sx},{sz})"
                assert sample_grid(dm_grid, sx, sz) >= min_dm, f"{key} intrudes major road at ({sx},{sz})"
                assert sample_grid(dn_grid, sx, sz) >= min_dn, f"{key} blocks minor road at ({sx},{sz})"
                assert not (sz <= -950.0 and abs(sx - VOLCANO_CX) < 34.0), f"{key} blocks South Breach trail at ({sx},{sz})"
                assert not is_in_protected_zone(sx, sz, 0.0), f"{key} intrudes protected zone at ({sx},{sz})"

    print(
        f"[CITY-M2-FULL] Bridges={len(bridges)} GlassTowers={towers_placed} MidOffices={offices_placed} "
        f"Gantries={gantries_placed} Pickups={pickups_placed} Minibuses={minibuses_placed} Barriers={barriers_placed} | "
        f"RukoEnterable={ruko_ent_placed} RukoRow={ruko_row_placed} KampungBreached={kamp_br_placed} "
        f"KampungCluster={kamp_cl_placed} Portals={portals_placed} | "
        f"SmugglerTarps={tarps_placed} BountyBoard={bounty_placed} Crates={crates_placed} FireDrums={drums_placed} "
        f"Ring3Shells={shells_placed} BanyanTrees={trees_placed} Underbrush={brush_placed} "
        f"(Grand Total Structures={len(bridges) + len(placed_structures)})"
    )

    CITY_JSON_OUT.write_text(
        json.dumps({"bridges": bridges, "structures": placed_structures}, indent=2),
        encoding="utf-8",
    )

    bridge_lines = [
        f'\ttable.freeze({{ Id = "{b["Id"]}", Key = "{b["Key"]}", '
        f'Pos = Vector3.new({b["X"]:.1f}, {b["Y"]:.1f}, {b["Z"]:.1f}), '
        f'YawDeg = {b["YawDeg"]:.1f}, BankNegY = {b["BankNegY"]:.1f}, BankPosY = {b["BankPosY"]:.1f}, '
        f'DistrictId = "{b["DistrictId"]}" }}),'
        for b in bridges
    ]
    prop_lines = [
        f'\ttable.freeze({{ Key = "{p["Key"]}", '
        f'Pos = Vector3.new({p["X"]:.1f}, {p["Y"]:.1f}, {p["Z"]:.1f}), '
        f'YawDeg = {p["YawDeg"]:.1f}, DistrictId = "{p["DistrictId"]}" }}),'
        for p in placed_structures
    ]

    luau_code = f"""--!strict

-- Pre-baked offline from real OSM South Jakarta footprints because runtime Overpass queries cannot run in Roblox servers
export type CityBridgeKey = "CiliwungHighwayBridge" | "CondetSuspensionFootbridge"

export type CityStructureKey =
\t"SimatupangGlassTower"
\t| "SimatupangTower_V2"
\t| "SimatupangTower_V3"
\t| "SimatupangMidOffice"
\t| "SimatupangMidOffice_V2"
\t| "SimatupangMidOffice_V3"
\t| "JakartaHighwaySignGantry"
\t| "WreckedTacticalPickup"
\t| "WreckedJakartaMinibus"
\t| "JakartaJerseyBarrier"
\t| "RukoRollingDoor_Enterable"
\t| "Ruko_V2"
\t| "RukoRowBlock_Closed"
\t| "KampungHouse_Breached"
\t| "KampungHouse_V2"
\t| "KampungHouse_V3"
\t| "KampungHouse_V4"
\t| "KampungClusterBlock"
\t| "JakartaKampungPortal"
\t| "SmugglerTarpCanopy"
\t| "ContrabandCrateStack"
\t| "BurningOilDrum"
\t| "OutlawBountyBoard"
\t| "TropicalBanyanTree"
\t| "TropicalBanyanTree_V2"
\t| "TropicalTrembesi_V3"
\t| "TropicalKapokPalm_V4"
\t| "TropicalUnderbrushCluster"
\t| "TropicalUnderbrush_V2"
\t| "TropicalUnderbrush_V3"
\t| "TropicalUnderbrush_V4"
\t| "Ring3ScorchedShell"

export type CityBridgeEntry = {{
\tId: string,
\tKey: CityBridgeKey,
\tPos: Vector3,
\tYawDeg: number,
\tBankNegY: number,
\tBankPosY: number,
\tDistrictId: string,
}}

export type CityStructureEntry = {{
\tKey: CityStructureKey,
\tPos: Vector3,
\tYawDeg: number,
\tDistrictId: string,
}}

local JakartaCityLayout = {{}}

JakartaCityLayout.DistrictSizeStuds = 512.0

JakartaCityLayout.Bridges = table.freeze({{
{chr(10).join(bridge_lines)}
}}) :: {{ CityBridgeEntry }}

JakartaCityLayout.Structures = table.freeze({{
{chr(10).join(prop_lines)}
}}) :: {{ CityStructureEntry }}

return table.freeze(JakartaCityLayout)
"""
    CITY_LUAU_OUT.write_text(luau_code, encoding="utf-8")
    print(f"[CITY-LUAU] Wrote {CITY_LUAU_OUT}")

    base_img = Image.open(OUT_DIR / "jaksel_gaea_preview_1k.png").convert("RGB")
    draw = ImageDraw.Draw(base_img)

    def w2img(wx: float, wz: float) -> tuple[int, int]:
        px, pz = world_to_px(wx, wz)
        return int(round(px * 0.5)), int(round(pz * 0.5))

    for p in placed_structures:
        ix, iz = w2img(p["X"], p["Z"])
        k = p["Key"]
        if k in ("SimatupangGlassTower", "SimatupangTower_V2", "SimatupangTower_V3"):
            draw.rectangle([ix - 4, iz - 4, ix + 4, iz + 4], fill=(70, 210, 255), outline=(15, 35, 55))
        elif k in ("SimatupangMidOffice", "SimatupangMidOffice_V2", "SimatupangMidOffice_V3"):
            draw.rectangle([ix - 3, iz - 3, ix + 3, iz + 3], fill=(235, 210, 95), outline=(45, 35, 15))
        elif k in ("RukoRollingDoor_Enterable", "Ruko_V2", "RukoRowBlock_Closed"):
            draw.rectangle([ix - 2, iz - 2, ix + 2, iz + 2], fill=(240, 145, 55))
        elif k in ("KampungHouse_Breached", "KampungHouse_V2", "KampungHouse_V3", "KampungHouse_V4", "KampungClusterBlock"):
            draw.rectangle([ix - 2, iz - 2, ix + 2, iz + 2], fill=(210, 105, 85))
        elif k == "Ring3ScorchedShell":
            draw.rectangle([ix - 3, iz - 3, ix + 3, iz + 3], fill=(255, 85, 35), outline=(30, 15, 10))
        elif k in ("TropicalBanyanTree", "TropicalBanyanTree_V2", "TropicalTrembesi_V3", "TropicalKapokPalm_V4"):
            draw.ellipse([ix - 2, iz - 2, ix + 2, iz + 2], fill=(40, 175, 65))
        elif k in ("TropicalUnderbrushCluster", "TropicalUnderbrush_V2", "TropicalUnderbrush_V3", "TropicalUnderbrush_V4"):
            draw.point((ix, iz), fill=(95, 220, 95))
        elif k in ("SmugglerTarpCanopy", "OutlawBountyBoard", "ContrabandCrateStack", "BurningOilDrum"):
            draw.rectangle([ix - 2, iz - 2, ix + 2, iz + 2], fill=(255, 220, 40))
        elif k in ("JakartaHighwaySignGantry", "JakartaKampungPortal"):
            draw.ellipse([ix - 2, iz - 2, ix + 2, iz + 2], fill=(70, 235, 130))
        else:
            draw.rectangle([ix - 1, iz - 1, ix + 1, iz + 1], fill=(255, 200, 140))

    for b in bridges:
        ix, iz = w2img(b["X"], b["Z"])
        rad = math.radians(b["YawDeg"])
        half_len = 16 if b["Key"] == "CiliwungHighwayBridge" else 8
        x0 = int(round(ix - math.sin(rad) * half_len))
        z0 = int(round(iz - math.cos(rad) * half_len))
        x1 = int(round(ix + math.sin(rad) * half_len))
        z1 = int(round(iz + math.cos(rad) * half_len))
        draw.line([x0, z0, x1, z1], fill=(255, 60, 220), width=4)

    base_img.save(CITY_PREVIEW_PNG)
    print(f"[CITY-PREVIEW] Saved {CITY_PREVIEW_PNG}")


if __name__ == "__main__":
    main()
