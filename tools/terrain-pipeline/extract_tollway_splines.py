from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import numpy as np

PIPE_DIR = Path(__file__).resolve().parent
REPO_ROOT = PIPE_DIR.parents[1]
sys.path.insert(0, str(PIPE_DIR))

from fetch_jakarta_dem_osm import (  # noqa: E402
    HALF_STUDS,
    OUT_DIR,
    latlon_to_grid,
    px_to_world,
)

OSM_CACHE = OUT_DIR / "osm_jaksel_ciliwung.json"
HEIGHT_NPZ = OUT_DIR / "jaksel_final_2k.npz"
OUT_LUAU = REPO_ROOT / "src" / "shared" / "survival" / "HighwaySplineData.luau"

STEP_STUDS = 32.0
WORLD_BOUND = HALF_STUDS - 64.0


def load_height_sampler():
    data = np.load(HEIGHT_NPZ)
    # Inspect available array keys cleanly
    key = "height" if "height" in data else ("heights" if "heights" in data else list(data.keys())[0])
    arr = data[key].astype(np.float64)
    res_z, res_x = arr.shape

    def sample_y(wx: float, wz: float) -> float:
        u = np.clip((wx + HALF_STUDS) / (2.0 * HALF_STUDS), 0.0, 1.0) * (res_x - 1)
        v = np.clip((wz + HALF_STUDS) / (2.0 * HALF_STUDS), 0.0, 1.0) * (res_z - 1)
        ix = int(round(float(u)))
        iz = int(round(float(v)))
        return float(arr[iz, ix])

    return sample_y


def layer_offset(layer: int, is_bridge: bool) -> float:
    if layer >= 1 or is_bridge:
        return 21.0
    return 0.6


S1_AX, S1_AZ = 319.2, 2492.2
S1_DX, S1_DZ = 678.0 - S1_AX, 2508.5 - S1_AZ
S1_LEN = math.hypot(S1_DX, S1_DZ)
S1_UX, S1_UZ = S1_DX / S1_LEN, S1_DZ / S1_LEN
S1_VX, S1_VZ = -S1_UZ, S1_UX


def site1_uv(wx: float, wz: float) -> tuple[float, float]:
    u = (wx - S1_AX) * S1_UX + (wz - S1_AZ) * S1_UZ
    v = (wx - S1_AX) * S1_VX + (wz - S1_AZ) * S1_VZ
    return u, v


def sample_corridor_y(wx: float, wz: float, sample_y, y_off: float, is_link: bool) -> float:
    """Sample roadbed Y, routing main tollway bores underneath Site 1's earth-covered tunnel cap."""
    if not is_link:
        u, v = site1_uv(wx, wz)
        if -2.0 <= u <= S1_LEN + 2.0 and abs(v) <= 55.0:
            t = max(0.0, min(1.0, u / S1_LEN))
            return (25.5 * (1.0 - t) + 23.0 * t) + 0.6
    return sample_y(wx, wz) + y_off


def smooth_way_elevations(
    nodes_xz: list[tuple[float, float]],
    sample_y,
    y_off: float,
    is_bridge: bool,
    layer: int,
    is_link: bool,
) -> list[float]:
    """Build a smooth road-grade elevation profile along one way without DEM pixel bumps or valley dips."""
    raw = [sample_corridor_y(x, z, sample_y, y_off, is_link) for x, z in nodes_xz]
    n = len(raw)
    if n <= 1:
        return raw

    # Keep elevated bridges spanning cleanly over river valleys instead of dipping to the riverbed
    if is_bridge or layer >= 1:
        y_start, y_end = raw[0], raw[-1]
        total_d = sum(math.hypot(nodes_xz[i + 1][0] - nodes_xz[i][0], nodes_xz[i + 1][1] - nodes_xz[i][1]) for i in range(n - 1))
        if total_d > 1.0:
            acc = 0.0
            for i in range(n):
                if i > 0:
                    acc += math.hypot(nodes_xz[i][0] - nodes_xz[i - 1][0], nodes_xz[i][1] - nodes_xz[i - 1][1])
                t = acc / total_d
                deck_line = y_start * (1.0 - t) + y_end * t
                raw[i] = max(raw[i], deck_line)

    # Multi-pass weighted smoothing to remove coarse 30m DEM stair-stepping
    smoothed = list(raw)
    for _ in range(4):
        nxt = list(smoothed)
        for i in range(1, n - 1):
            nxt[i] = 0.25 * smoothed[i - 1] + 0.5 * smoothed[i] + 0.25 * smoothed[i + 1]
        smoothed = nxt

    # Enforce realistic highway longitudinal grade limit (<= ~8 deg)
    max_grade = 0.14
    for i in range(1, n):
        seg_d = math.hypot(nodes_xz[i][0] - nodes_xz[i - 1][0], nodes_xz[i][1] - nodes_xz[i - 1][1])
        max_dy = max_grade * max(1.0, seg_d)
        dy = smoothed[i] - smoothed[i - 1]
        if dy > max_dy:
            smoothed[i] = smoothed[i - 1] + max_dy
        elif dy < -max_dy:
            smoothed[i] = smoothed[i - 1] - max_dy

    return smoothed


def main():
    osm = json.loads(OSM_CACHE.read_text(encoding="utf-8"))
    sample_y = load_height_sampler()

    node_map = {
        el["id"]: (el["lat"], el["lon"])
        for el in osm.get("elements", [])
        if el.get("type") == "node" and "lat" in el and "lon" in el
    }

    segments = []
    gto_candidates = []
    jpo_candidates = []

    raw_ways = []
    ground_endpoints: list[tuple[float, float]] = []

    for el in osm.get("elements", []):
        if el.get("type") != "way":
            continue
        tags = el.get("tags", {})
        hw = tags.get("highway", "")
        if hw not in ("motorway", "motorway_link"):
            continue
        node_ids = el.get("nodes", [])
        if len(node_ids) < 2:
            continue

        try:
            layer = int(str(tags.get("layer", "0")).strip())
        except ValueError:
            layer = 0
        is_bridge = tags.get("bridge") == "yes"
        is_link = hw == "motorway_link"
        y_off = layer_offset(layer, is_bridge)

        # Convert lat/lon vertices to world space
        pts = []
        for nid in node_ids:
            if nid not in node_map:
                continue
            lat, lon = node_map[nid]
            gx, gz = latlon_to_grid(lat, lon)
            wx, wz = px_to_world(gx, gz)
            if abs(wx) <= WORLD_BOUND and abs(wz) <= WORLD_BOUND:
                pts.append((wx, wz))
        if len(pts) < 2:
            continue

        # Resample polyline into ~32-stud modular segments first, then smooth road grade across the whole way
        way_steps = []
        for i in range(len(pts) - 1):
            x0, z0 = pts[i]
            x1, z1 = pts[i + 1]
            dx = x1 - x0
            dz = z1 - z0
            dist = math.hypot(dx, dz)
            if dist < 6.0:
                continue

            # Skip exact CiliwungHighwayBridge span where twin 3D bridges already exist (X ~ 1830..2030, Z ~ 1760..1880)
            midx = 0.5 * (x0 + x1)
            midz = 0.5 * (z0 + z1)
            if 1825.0 <= midx <= 2035.0 and 1755.0 <= midz <= 1885.0:
                continue

            n_steps = max(1, int(round(dist / STEP_STUDS)))
            ux = dx / dist
            uz = dz / dist
            # Blender +Y = Forward, in Roblox +Z -> Yaw around Y so Forward (-Z in Roblox) aligns with (ux, uz)
            yaw_rad = math.atan2(-ux, -uz)

            for s in range(n_steps):
                t0 = s / n_steps
                t1 = (s + 1) / n_steps
                ax = x0 + dx * t0
                az = z0 + dz * t0
                bx = x0 + dx * t1
                bz = z0 + dz * t1
                way_steps.append((ax, az, bx, bz, yaw_rad))

        if not way_steps:
            continue

        way_nodes = [(way_steps[0][0], way_steps[0][1])] + [(st[2], st[3]) for st in way_steps]
        if layer <= 0 and not is_bridge:
            ground_endpoints.append(way_nodes[0])
            ground_endpoints.append(way_nodes[-1])
        raw_ways.append((layer, is_bridge, is_link, y_off, way_steps, way_nodes))

    def has_ground_connection(pt: tuple[float, float]) -> bool:
        return any(math.hypot(pt[0] - gp[0], pt[1] - gp[1]) <= 10.0 for gp in ground_endpoints)

    for layer, is_bridge, is_link, y_off, way_steps, way_nodes in raw_ways:
        smooth_y = smooth_way_elevations(way_nodes, sample_y, y_off, is_bridge, layer, is_link)
        if is_bridge or layer >= 1:
            taper_dist = 220.0
            n_nodes = len(way_nodes)
            cum_d = [0.0] * n_nodes
            for idx in range(1, n_nodes):
                cum_d[idx] = cum_d[idx - 1] + math.hypot(
                    way_nodes[idx][0] - way_nodes[idx - 1][0],
                    way_nodes[idx][1] - way_nodes[idx - 1][1],
                )
            total_len = cum_d[-1]
            taper_start = has_ground_connection(way_nodes[0])
            taper_end = has_ground_connection(way_nodes[-1])
            if (taper_start or taper_end) and total_len > 1.0:
                for idx in range(n_nodes):
                    w = 1.0
                    if taper_start and cum_d[idx] < taper_dist:
                        u = cum_d[idx] / taper_dist
                        w = min(w, u * u * (3.0 - 2.0 * u))
                    if taper_end and (total_len - cum_d[idx]) < taper_dist:
                        u = (total_len - cum_d[idx]) / taper_dist
                        w = min(w, u * u * (3.0 - 2.0 * u))
                    if w < 1.0:
                        g_y = sample_corridor_y(way_nodes[idx][0], way_nodes[idx][1], sample_y, 0.6, is_link)
                        smooth_y[idx] = g_y * (1.0 - w) + smooth_y[idx] * w

        for k, (ax, az, bx, bz, yaw_rad) in enumerate(way_steps):
            mx = 0.5 * (ax + bx)
            mz = 0.5 * (az + bz)
            seg_len = math.hypot(bx - ax, bz - az)
            ya = smooth_y[k]
            yb = smooth_y[k + 1]
            my = 0.5 * (ya + yb)
            pitch_rad = math.atan2(yb - ya, max(0.5, seg_len))
            u_mid, v_mid = site1_uv(mx, mz)
            eff_layer = -1 if (not is_link and -4.0 <= u_mid <= S1_LEN + 4.0 and abs(v_mid) <= 55.0) else layer

            dx_idx = int(math.floor((mx + HALF_STUDS) / 512.0))
            dz_idx = int(math.floor((mz + HALF_STUDS) / 512.0))
            dist_id = f"D_{dx_idx:02d}_{dz_idx:02d}"

            segments.append({
                "mx": mx, "my": my, "mz": mz,
                "yaw": yaw_rad, "pitch": pitch_rad,
                "len": seg_len,
                "layer": eff_layer,
                "bridge": is_bridge,
                "link": is_link,
                "dist_id": dist_id,
            })

            # Record GTO candidate near Ring1Checkpoint (X ~ 0, Z ~ 1800..1950)
            if not is_link and layer == 0 and -120.0 <= mx <= 120.0:
                gto_candidates.append((abs(mx), mx, my, mz, yaw_rad))

            # Record JPO candidates spaced along level/underpass corridor
            if not is_link and layer <= 0 and abs(mx) > 220.0:
                jpo_candidates.append((mx, my, mz, yaw_rad))

    # Pick 1 GTO landmark nearest X=0 and up to 4 well-spaced JPO bridges
    gto_list = []
    if gto_candidates:
        gto_candidates.sort(key=lambda t: t[0])
        _, gx, gy, gz, gyaw = gto_candidates[0]
        gto_list.append((gx, gy, gz, gyaw))

    jpo_list = []
    jpo_candidates.sort(key=lambda t: t[0])
    for cand in jpo_candidates:
        cx, cy, cz, cyaw = cand
        if all(math.hypot(cx - j[0], cz - j[2]) > 750.0 for j in jpo_list):
            jpo_list.append((cx, cy, cz, cyaw))
            if len(jpo_list) >= 4:
                break

    lines = [
        "--!strict",
        "",
        "-- Auto-generated from tools/terrain-pipeline/extract_tollway_splines.py (OSM TB Simatupang JORR)",
        "export type TollwaySegment = {",
        "\tPos: Vector3,",
        "\tYawRad: number,",
        "\tPitchRad: number,",
        "\tLength: number,",
        "\tLayer: number,",
        "\tIsBridge: boolean,",
        "\tIsLink: boolean,",
        "\tDistrictId: string,",
        "}",
        "",
        "export type TollwayLandmark = {",
        "\tPos: Vector3,",
        "\tYawRad: number,",
        "}",
        "",
        "local HighwaySplineData = {}",
        "",
        "HighwaySplineData.Segments = table.freeze({",
    ]

    for seg in segments:
        lines.append(
            f"\ttable.freeze({{ Pos = Vector3.new({seg['mx']:.2f}, {seg['my']:.2f}, {seg['mz']:.2f}), "
            f"YawRad = {seg['yaw']:.4f}, PitchRad = {seg['pitch']:.4f}, Length = {seg['len']:.2f}, "
            f"Layer = {seg['layer']}, IsBridge = {'true' if seg['bridge'] else 'false'}, "
            f"IsLink = {'true' if seg['link'] else 'false'}, DistrictId = \"{seg['dist_id']}\" }}) :: TollwaySegment,"
        )

    lines.append("}) :: { TollwaySegment }")
    lines.append("")
    lines.append("HighwaySplineData.GtoLocations = table.freeze({")
    for gx, gy, gz, gyaw in gto_list:
        lines.append(f"\ttable.freeze({{ Pos = Vector3.new({gx:.2f}, {gy:.2f}, {gz:.2f}), YawRad = {gyaw:.4f} }}) :: TollwayLandmark,")
    lines.append("}) :: { TollwayLandmark }")
    lines.append("")
    lines.append("HighwaySplineData.JpoLocations = table.freeze({")
    for jx, jy, jz, jyaw in jpo_list:
        lines.append(f"\ttable.freeze({{ Pos = Vector3.new({jx:.2f}, {jy:.2f}, {jz:.2f}), YawRad = {jyaw:.4f} }}) :: TollwayLandmark,")
    lines.append("}) :: { TollwayLandmark }")
    lines.append("")
    lines.append("return table.freeze(HighwaySplineData)")

    OUT_LUAU.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"GENERATED {OUT_LUAU} | Segments={len(segments)} GTO={len(gto_list)} JPO={len(jpo_list)}")


if __name__ == "__main__":
    main()
