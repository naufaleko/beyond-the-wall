#!/usr/bin/env python3
"""Export supported non-toll OSM roads as a compact Luau module."""

from __future__ import annotations

import math
import re
from collections import defaultdict
from pathlib import Path

from fetch_jakarta_dem_osm import HALF_STUDS, VOXEL_STUDS, latlon_to_grid


ROOT = Path(__file__).resolve().parents[2]
OSM_PATH = ROOT / "tools" / "terrain-pipeline" / "work" / "osm_jaksel_ciliwung.json"
RAILWAY_OSM_PATH = ROOT / "tools" / "terrain-pipeline" / "work" / "osm_jaksel_railways.json"
OUTPUT_PATH = ROOT / "src" / "shared" / "survival" / "JakartaRoadNetworkData.luau"

TOLL_CLASSES = {"motorway", "motorway_link"}
RAILWAY_CLASSES = {"rail", "light_rail", "subway"}
# Fallback KRL Tanjung Barat - Lenteng Agung corridor when Overpass railway cache is unavailable
FALLBACK_KRL_CORRIDOR = [
    (-2215.0, -4096.0),
    (-2318.0, -3720.0),
    (-2640.0, -2995.0),
    (-3010.0, -2140.0),
    (-3310.0, -1260.0),
    (-3520.0, -350.0),
    (-3635.0, 480.0),
    (-3715.0, 1135.0),
    (-3805.0, 2216.0),
    (-3975.0, 3180.0),
    (-4096.0, 3860.0),
]
ROAD_CLASSES = {
    "primary",
    "primary_link",
    "secondary",
    "secondary_link",
    "tertiary",
    "tertiary_link",
    "trunk",
    "trunk_link",
    "residential",
}
LOCAL_CLASSES = {"residential", "tertiary", "tertiary_link"}
CLASS_DEFAULT_WIDTH_M = {
    "primary": 6.2,
    "secondary": 6.2,
    "trunk": 6.2,
    "primary_link": 4.8,
    "secondary_link": 4.8,
    "tertiary_link": 4.8,
    "trunk_link": 4.8,
    "tertiary": 5.0,
    "residential": 5.0,
}
MIN_ROAD_WIDTH_M = 4.5
NARROW_RAMP_CLASSES = {"trunk", "trunk_link", "tertiary"}
WIDE_ROAD_WIDTH_M = 5.6
EXTRA_WIDE_ROAD_WIDTH_M = 7.6
JUNCTION_ANGLE_TOLERANCE_DEG = 20.0
MAP_LIMIT = HALF_STUDS


def parse_first_number(value: object) -> float | None:
    match = re.search(r"\d+(?:\.\d+)?", str(value or ""))
    return float(match.group()) if match else None


def parse_lane_count(value: object) -> int:
    counts = [int(item) for item in re.findall(r"\d+", str(value or ""))]
    return min(counts) if counts else 0


def project_node(lat: float, lon: float) -> tuple[float, float]:
    grid_x, grid_z = latlon_to_grid(lat, lon)
    world_x = grid_x * VOXEL_STUDS - HALF_STUDS
    world_z = grid_z * VOXEL_STUDS - HALF_STUDS
    return round(world_x, 1), round(world_z, 1)


def clip_segment(
    start: tuple[float, float], end: tuple[float, float]
) -> tuple[tuple[float, float], tuple[float, float]] | None:
    dx, dz = end[0] - start[0], end[1] - start[1]
    lower, upper = 0.0, 1.0
    for p, q in (
        (-dx, start[0] + MAP_LIMIT),
        (dx, MAP_LIMIT - start[0]),
        (-dz, start[1] + MAP_LIMIT),
        (dz, MAP_LIMIT - start[1]),
    ):
        if abs(p) < 1e-9:
            if q < 0:
                return None
            continue
        ratio = q / p
        if p < 0:
            lower = max(lower, ratio)
        else:
            upper = min(upper, ratio)
        if lower > upper:
            return None

    clipped_start = (start[0] + lower * dx, start[1] + lower * dz)
    clipped_end = (start[0] + upper * dx, start[1] + upper * dz)
    return (
        (round(clipped_start[0], 1), round(clipped_start[1], 1)),
        (round(clipped_end[0], 1), round(clipped_end[1], 1)),
    )


def clip_polyline(points: list[tuple[float, float]]) -> list[list[tuple[float, float]]]:
    fragments: list[list[tuple[float, float]]] = []
    current: list[tuple[float, float]] = []
    for start, end in zip(points, points[1:]):
        clipped = clip_segment(start, end)
        if clipped is None:
            if len(current) >= 2:
                fragments.append(current)
            current = []
            continue
        clipped_start, clipped_end = clipped
        if current and math.dist(current[-1], clipped_start) <= 0.15:
            if math.dist(current[-1], clipped_end) > 0.15:
                current.append(clipped_end)
        else:
            if len(current) >= 2:
                fragments.append(current)
            current = [clipped_start, clipped_end]
    if len(current) >= 2:
        fragments.append(current)
    return fragments


def is_inside_map(point: tuple[float, float]) -> bool:
    return -MAP_LIMIT <= point[0] <= MAP_LIMIT and -MAP_LIMIT <= point[1] <= MAP_LIMIT


def is_bridge(tags: dict[str, object]) -> bool:
    return str(tags.get("bridge", "no")).lower() not in {"", "no", "false", "0"}


def is_tunnel(tags: dict[str, object]) -> bool:
    return str(tags.get("tunnel", "no")).lower() not in {"", "no", "false", "0"}


def parse_toll_layer(tags: dict[str, object]) -> int:
    raw_layer = tags.get("layer")
    if raw_layer is not None:
        match = re.search(r"-?\d+", str(raw_layer))
        if match:
            return int(match.group())
    if is_tunnel(tags):
        return -1
    if is_bridge(tags):
        return 1
    return 0


def supported_width_m(tags: dict[str, object], highway: str) -> float | None:
    width = parse_first_number(tags.get("width") or tags.get("est_width"))
    if width is None:
        if highway in LOCAL_CLASSES and parse_lane_count(tags.get("lanes")) < 2:
            if highway == "tertiary":
                return 3.4
            return None
        width = CLASS_DEFAULT_WIDTH_M[highway]
    if width < MIN_ROAD_WIDTH_M:
        if highway in NARROW_RAMP_CLASSES and width >= 3.0:
            return width
        return None
    return width


def lua_number(value: float) -> str:
    return f"{value:.1f}"


def build_module(
    osm: dict[str, object],
    railway_osm: dict[str, object] | None = None,
    use_fallback_rail: bool = True,
) -> tuple[str, dict[str, int | float]]:
    elements = osm.get("elements", [])
    nodes: dict[int, tuple[float, float]] = {}
    source_ways: list[dict[str, object]] = []

    for element in elements:
        if element.get("type") == "node":
            nodes[int(element["id"])] = project_node(float(element["lat"]), float(element["lon"]))
        elif element.get("type") == "way":
            source_ways.append(element)

    roads: list[dict[str, object]] = []
    railways: list[dict[str, object]] = []
    toll_segments: list[tuple[float, float, float, float, int]] = []
    incident_directions: dict[int, list[tuple[float, float, float]]] = defaultdict(list)
    bridge_way_count = 0
    bridge_length_studs = 0.0
    unsupported_width_ways: set[int] = set()
    unsupported_width_studs = 0.0
    included_length_studs = 0.0

    def polyline_length(fragments: list[list[tuple[float, float]]]) -> float:
        return sum(
            math.hypot(b[0] - a[0], b[1] - a[1])
            for fragment in fragments
            for a, b in zip(fragment, fragment[1:])
        )

    for way in source_ways:
        tags = way.get("tags", {})
        highway = str(tags.get("highway", ""))
        refs = [int(ref) for ref in way.get("nodes", []) if int(ref) in nodes]
        points = [nodes[ref] for ref in refs]
        if len(points) < 2:
            continue
        fragments = clip_polyline(points)
        if not fragments:
            continue

        if highway in TOLL_CLASSES:
            layer = parse_toll_layer(tags)
            for fragment in fragments:
                toll_segments.extend(
                    (a[0], a[1], b[0], b[1], layer) for a, b in zip(fragment, fragment[1:])
                )
            continue

        if highway not in ROAD_CLASSES:
            continue

        bridge_flag = is_bridge(tags)
        if bridge_flag:
            bridge_way_count += 1
            bridge_length_studs += polyline_length(fragments)

        width_m = supported_width_m(tags, highway)
        if width_m is None:
            if not bridge_flag:
                unsupported_width_ways.add(int(way["id"]))
                unsupported_width_studs += polyline_length(fragments)
                continue
            width_m = CLASS_DEFAULT_WIDTH_M.get(highway, 5.0)
        if width_m >= EXTRA_WIDE_ROAD_WIDTH_M:
            width_studs = 32
        elif width_m >= WIDE_ROAD_WIDTH_M:
            width_studs = 24
        elif width_m >= MIN_ROAD_WIDTH_M:
            width_studs = 18
        else:
            width_studs = 12
        for fragment in fragments:
            roads.append(
                {
                    "way_id": int(way["id"]),
                    "highway": highway,
                    "width_studs": width_studs,
                    "is_bridge": bridge_flag,
                    "points": fragment,
                }
            )
            included_length_studs += polyline_length([fragment])

        for index, node_id in enumerate(refs):
            if not is_inside_map(nodes[node_id]):
                continue
            neighbor_indices = []
            if index > 0:
                neighbor_indices.append(index - 1)
            if index + 1 < len(refs):
                neighbor_indices.append(index + 1)
            x, z = points[index]
            for neighbor_index in neighbor_indices:
                nx, nz = points[neighbor_index]
                dx, dz = nx - x, nz - z
                magnitude = math.hypot(dx, dz)
                if magnitude > 0.01:
                    incident_directions[node_id].append(
                        (dx / magnitude, dz / magnitude, float(width_studs))
                    )

    junctions: list[tuple[float, float]] = []
    mixed_four_way: list[tuple[float, float, float, float]] = []
    three_way_junctions: list[tuple[float, float, float, float, float, float, int, int]] = []
    y_branches: list[tuple[float, float, float, float, float, float, int, int]] = []
    cos_tolerance = math.cos(math.radians(JUNCTION_ANGLE_TOLERANCE_DEG))
    y_acute_cos = math.cos(math.radians(65.0))
    for node_id, candidates in incident_directions.items():
        unique: list[tuple[float, float, float]] = []
        for candidate in candidates:
            if not any(candidate[0] * other[0] + candidate[1] * other[1] >= cos_tolerance for other in unique):
                unique.append(candidate)
        if len(unique) == 3:
            # Check acute Y-branch/merge first (two arms within 65 deg)
            best_acute_pair: tuple[int, int, int] | None = None
            max_dot = -1.0
            best_pair: tuple[int, int, int] | None = None
            best_dot = 1.0
            for i in range(3):
                for j in range(i + 1, 3):
                    dot = unique[i][0] * unique[j][0] + unique[i][1] * unique[j][1]
                    if dot > max_dot:
                        max_dot = dot
                        best_acute_pair = (i, j, 3 - i - j)
                    if dot < best_dot:
                        best_dot = dot
                        best_pair = (i, j, 3 - i - j)
            if best_acute_pair is not None and max_dot > y_acute_cos:
                f1, f2, stem = best_acute_pair
                main_dir_x, main_dir_z = -unique[stem][0], -unique[stem][1]
                dot1 = main_dir_x * unique[f1][0] + main_dir_z * unique[f1][1]
                dot2 = main_dir_x * unique[f2][0] + main_dir_z * unique[f2][1]
                # Whichever fork arm aligns more with stem->forward is main; the other is the diverging branch
                if dot1 >= dot2:
                    branch_arm = unique[f2]
                    main_w = int(max(unique[stem][2], unique[f1][2]))
                else:
                    branch_arm = unique[f1]
                    main_w = int(max(unique[stem][2], unique[f2][2]))
                branch_w = int(branch_arm[2])
                if main_w >= 18 and branch_w >= 18:
                    nx, nz = nodes[node_id]
                    y_branches.append(
                        (nx, nz, main_dir_x, main_dir_z, branch_arm[0], branch_arm[1], main_w, branch_w)
                    )
            elif best_pair is not None and best_dot <= -0.75:
                i, j, k = best_pair
                main_w = int(min(unique[i][2], unique[j][2]))
                branch_w = int(unique[k][2])
                if main_w >= 18:
                    mx = unique[i][0] - unique[j][0]
                    mz = unique[i][1] - unique[j][1]
                    mlen = math.hypot(mx, mz)
                    if mlen > 0.01:
                        nx, nz = nodes[node_id]
                        three_way_junctions.append(
                            (nx, nz, mx / mlen, mz / mlen, unique[k][0], unique[k][1], main_w, branch_w)
                        )
            continue
        if len(unique) != 4 or any(width < 18 for _, _, width in unique):
            continue
        angles = sorted(math.degrees(math.atan2(dz, dx)) % 360.0 for dx, dz, _ in unique)
        gaps = [
            (angles[(index + 1) % len(angles)] - angles[index]) % 360.0
            for index in range(len(angles))
        ]
        if all(abs(gap - 90.0) <= JUNCTION_ANGLE_TOLERANCE_DEG for gap in gaps):
            if all(width >= 24 for _, _, width in unique):
                junctions.append(nodes[node_id])
            else:
                wide_arms = [u for u in unique if u[2] >= 24]
                if len(wide_arms) >= 2:
                    mx, mz = wide_arms[0][0], wide_arms[0][1]
                else:
                    mx, mz = unique[0][0], unique[0][1]
                nx, nz = nodes[node_id]
                mixed_four_way.append((nx, nz, mx, mz))

    rail_elements = (railway_osm or {}).get("elements", [])
    rail_nodes: dict[int, tuple[float, float]] = dict(nodes)
    for element in rail_elements:
        if element.get("type") == "node":
            rail_nodes[int(element["id"])] = project_node(float(element["lat"]), float(element["lon"]))
    for element in rail_elements + source_ways:
        if element.get("type") != "way":
            continue
        tags = element.get("tags", {})
        rail_type = str(tags.get("railway", ""))
        if rail_type not in RAILWAY_CLASSES:
            continue
        refs = [int(ref) for ref in element.get("nodes", []) if int(ref) in rail_nodes]
        points = [rail_nodes[ref] for ref in refs]
        if len(points) < 2:
            continue
        for fragment in clip_polyline(points):
            railways.append(
                {
                    "way_id": int(element["id"]),
                    "railway": rail_type,
                    "points": fragment,
                }
            )

    if not railways and use_fallback_rail:
        for fragment in clip_polyline(FALLBACK_KRL_CORRIDOR):
            railways.append(
                {
                    "way_id": 99000001,
                    "railway": "rail_krl_corridor",
                    "points": fragment,
                }
            )

    roads.sort(key=lambda road: int(road["way_id"]))
    railways.sort(key=lambda rail: int(rail["way_id"]))
    junctions = sorted(set(junctions))
    mixed_four_way = sorted(set(mixed_four_way))
    three_way_junctions = sorted(set(three_way_junctions))
    y_branches = sorted(set(y_branches))
    lines = [
        "--!strict",
        "",
        "-- Generated by tools/terrain-pipeline/export_jakarta_road_network.py.",
        "-- Coordinates use the same OSM projection as fetch_jakarta_dem_osm.py.",
        "export type RoadRecord = { WayId: number, Highway: string, WidthStuds: number, IsBridge: boolean, Points: { Vector2 } }",
        "export type RailwayRecord = { WayId: number, Railway: string, Points: { Vector2 } }",
        "export type TollwaySegment = { A: Vector2, B: Vector2, Layer: number }",
        "export type ThreeWayJunction = { Pos: Vector2, MainDir: Vector2, BranchDir: Vector2, MainWidth: number, BranchWidth: number }",
        "export type MixedFourWayJunction = { Pos: Vector2, MainDir: Vector2 }",
        "export type RoadNetworkData = { Roads: { RoadRecord }, Railways: { RailwayRecord }, TollwaySegments: { TollwaySegment }, FourWayJunctions: { Vector2 }, MixedFourWayJunctions: { MixedFourWayJunction }, ThreeWayJunctions: { ThreeWayJunction }, YBranches: { ThreeWayJunction } }",
        "",
        "local JakartaRoadNetworkData: RoadNetworkData = {",
        "",
        "\tRoads = table.freeze({",
    ]
    for road in roads:
        is_bridge_str = "true" if road["is_bridge"] else "false"
        lines.extend(
            [
                "\t\ttable.freeze({",
                f'\t\t\tWayId = {road["way_id"]},',
                f'\t\t\tHighway = "{road["highway"]}",',
                f'\t\t\tWidthStuds = {road["width_studs"]},',
                f"\t\t\tIsBridge = {is_bridge_str},",
                "\t\t\tPoints = table.freeze({",
            ]
        )
        for x, z in road["points"]:
            lines.append(f"\t\t\t\tVector2.new({lua_number(x)}, {lua_number(z)}),")
        lines.extend(["\t\t\t}),", "\t\t}),"])
    lines.extend(["\t}),", "", "\tRailways = table.freeze({"])
    for rail in railways:
        lines.extend(
            [
                "\t\ttable.freeze({",
                f'\t\t\tWayId = {rail["way_id"]},',
                f'\t\t\tRailway = "{rail["railway"]}",',
                "\t\t\tPoints = table.freeze({",
            ]
        )
        for x, z in rail["points"]:
            lines.append(f"\t\t\t\tVector2.new({lua_number(x)}, {lua_number(z)}),")
        lines.extend(["\t\t\t}),", "\t\t}),"])
    lines.extend(["\t}),", "", "\tTollwaySegments = table.freeze({"])
    for ax, az, bx, bz, layer in toll_segments:
        lines.append(
            "\t\ttable.freeze({ "
            f"A = Vector2.new({lua_number(ax)}, {lua_number(az)}), "
            f"B = Vector2.new({lua_number(bx)}, {lua_number(bz)}), "
            f"Layer = {layer}"
            " }),"
        )
    lines.extend(["\t}),", "", "\tFourWayJunctions = table.freeze({"])
    for x, z in junctions:
        lines.append(f"\t\tVector2.new({lua_number(x)}, {lua_number(z)}),")
    lines.extend(["\t}),", "", "\tMixedFourWayJunctions = table.freeze({"])
    for x, z, mx, mz in mixed_four_way:
        lines.append(
            "\t\ttable.freeze({ "
            f"Pos = Vector2.new({lua_number(x)}, {lua_number(z)}), "
            f"MainDir = Vector2.new({mx:.4f}, {mz:.4f})"
            " }),"
        )
    lines.extend(["\t}),", "", "\tThreeWayJunctions = table.freeze({"])
    for x, z, mx, mz, bx, bz, mw, bw in three_way_junctions:
        lines.append(
            "\t\ttable.freeze({ "
            f"Pos = Vector2.new({lua_number(x)}, {lua_number(z)}), "
            f"MainDir = Vector2.new({mx:.4f}, {mz:.4f}), "
            f"BranchDir = Vector2.new({bx:.4f}, {bz:.4f}), "
            f"MainWidth = {mw}, "
            f"BranchWidth = {bw}"
            " }),"
        )
    lines.extend(["\t}),", "", "\tYBranches = table.freeze({"])
    for x, z, mx, mz, bx, bz, mw, bw in y_branches:
        lines.append(
            "\t\ttable.freeze({ "
            f"Pos = Vector2.new({lua_number(x)}, {lua_number(z)}), "
            f"MainDir = Vector2.new({mx:.4f}, {mz:.4f}), "
            f"BranchDir = Vector2.new({bx:.4f}, {bz:.4f}), "
            f"MainWidth = {mw}, "
            f"BranchWidth = {bw}"
            " }),"
        )
    lines.extend(["\t}),", "}", "", "return table.freeze(JakartaRoadNetworkData)", ""])

    metrics: dict[str, int | float] = {
        "source_ways": len(source_ways),
        "included_ways": len({int(road["way_id"]) for road in roads}),
        "road_fragments": len(roads),
        "included_km": round(included_length_studs * 0.28 / 1000.0, 2),
        "railway_fragments": len(railways),
        "tollway_segments": len(toll_segments),
        "bridge_ways": bridge_way_count,
        "bridge_km": round(bridge_length_studs * 0.28 / 1000.0, 2),
        "unsupported_width_ways": len(unsupported_width_ways),
        "unsupported_width_km": round(unsupported_width_studs * 0.28 / 1000.0, 2),
        "four_way_junctions": len(junctions),
    }
    return "\n".join(lines), metrics


def main() -> None:
    import json

    if not OSM_PATH.exists():
        raise FileNotFoundError(f"OSM source does not exist: {OSM_PATH}")
    railway_osm = (
        json.loads(RAILWAY_OSM_PATH.read_text(encoding="utf-8"))
        if RAILWAY_OSM_PATH.exists()
        else None
    )
    with OSM_PATH.open(encoding="utf-8") as source:
        module, metrics = build_module(json.load(source), railway_osm=railway_osm)
    OUTPUT_PATH.write_text(module, encoding="utf-8", newline="\n")
    print(f"Wrote {OUTPUT_PATH.relative_to(ROOT)}")
    print(
        "Road export: "
        f'{metrics["included_ways"]} ways, {metrics["included_km"]} km, '
        f'{metrics["four_way_junctions"]} supported four-way junctions; '
        f'{metrics["bridge_ways"]} non-toll bridge ways '
        f'({metrics["bridge_km"]} km) included, '
        f'{metrics["railway_fragments"]} railway tracks, '
        f'{metrics["unsupported_width_ways"]} narrow/unknown-width ways '
        f'({metrics["unsupported_width_km"]} km) excluded, '
        f'{metrics["tollway_segments"]} tollway segments reserved.'
    )


if __name__ == "__main__":
    main()
