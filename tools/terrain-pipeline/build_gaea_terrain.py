"""
Generate an authentic Gaea 2.3.1.0 .terrain project file importing South Jakarta DEM (jaksel_pre_gaea_2k.png),
execute Gaea.Swarm.exe headlessly at 2048x2048 resolution to produce hydraulic Erosion2 (Height, Flow, Wear, Deposits)
and Slope masks, then engineer graded OpenStreetMap road corridors, POI foundation pads, 9-material Roblox biome map,
shaded cartographic inspection preview, and src/shared/survival/JakartaTerrainData.luau.
"""

from __future__ import annotations

import json
import math
import os
import subprocess
from pathlib import Path

import numpy as np

from fetch_jakarta_dem_osm import (
    GRID_RES,
    HALF_STUDS,
    HEIGHT_MAX_STUDS,
    HEIGHT_MIN_STUDS,
    HEIGHT_SPAN_STUDS,
    OUT_DIR,
    VOLCANO_CX,
    VOLCANO_CZ,
    VOXEL_STUDS,
    WATER_LEVEL_STUDS,
    WORLD_STUDS,
    fbm_noise_2d,
    gaussian_blur_2d,
    px_to_world,
    read_png_bytes,
    write_png_u8,
    write_png_u16,
)

GAEA_SWARM_EXE = Path(os.environ.get("ProgramFiles", "/Program Files")) / "QuadSpinner" / "Gaea 2" / "Gaea.Swarm.exe"
REPO_ROOT = Path(__file__).resolve().parents[2]
LUAU_OUT_PATH = REPO_ROOT / "src" / "shared" / "survival" / "JakartaTerrainData.luau"
SERVER_GRID_LUAU_OUT_PATH = REPO_ROOT / "src" / "server" / "survival" / "JakartaTerrainGrid.luau"

MAT_GRASS = 1
MAT_LEAFY_GRASS = 2
MAT_GROUND = 3
MAT_MUD = 4
MAT_ASPHALT = 5
MAT_COBBLESTONE = 6
MAT_ROCK = 7
MAT_BASALT = 8
MAT_CRACKED_LAVA = 9


def write_gaea_project(terrain_path: Path, input_png_path: Path) -> None:
    """Author a Gaea 2.3.1.0 .terrain graph: File(2K DEM) -> Erosion2 (exports Out/Flow/Wear/Deposits) -> Slope."""
    abs_input = str(input_png_path.resolve())
    graph = {
        "$id": "1",
        "Assets": {
            "$id": "2",
            "$values": [
                {
                    "$id": "3",
                    "Terrain": {
                        "$id": "4",
                        "Id": "8f4b21c0-5e72-4c9a-9f12-77a14e29b001",
                        "Metadata": {
                            "$id": "5",
                            "Name": "JakartaSelatan_Ciliwung_2K",
                            "Description": "Beyond the Wall 1:1 South Jakarta & Ciliwung Valley",
                            "Version": "2.2.0.0",
                            "DateCreated": "2026-12-07 06:30:00Z",
                            "DateLastBuilt": "2026-12-07 06:30:00Z",
                            "DateLastSaved": "2026-12-07 06:30:00Z",
                            "ModifiedVersion": "2.2.0.0",
                        },
                        "Nodes": {
                            "$id": "6",
                            "101": {
                                "$id": "7",
                                "$type": "QuadSpinner.Gaea.Nodes.File, Gaea.Nodes",
                                "FileName": abs_input,
                                "RelativePath": False,
                                "IsRGB": False,
                                "EnforceLinearGamma": True,
                                "Id": 101,
                                "Name": "JakartaDEMInput",
                                "Position": {"$id": "8", "X": 26500.0, "Y": 26100.0},
                                "Ports": {
                                    "$id": "9",
                                    "$values": [
                                        {
                                            "$id": "10",
                                            "Name": "In",
                                            "Type": "PrimaryIn",
                                            "IsExporting": True,
                                            "Parent": {"$ref": "7"},
                                        },
                                        {
                                            "$id": "11",
                                            "Name": "Out",
                                            "Type": "PrimaryOut",
                                            "IsExporting": True,
                                            "Parent": {"$ref": "7"},
                                        },
                                    ],
                                },
                                "Modifiers": {"$id": "12", "$values": []},
                            },
                            "202": {
                                "$id": "13",
                                "$type": "QuadSpinner.Gaea.Nodes.Erosion2, Gaea.Nodes",
                                "Duration": 22.5,
                                "Downcutting": 0.16,
                                "ErosionScale": 165.0,
                                "Seed": 72041,
                                "CoarseSedimentsDischargeAmount": 0.34,
                                "CoarseSedimentsDischargeAngle": 27.0,
                                "Shape": 0.32,
                                "ShapeDetailScale": 0.15,
                                "Id": 202,
                                "Name": "JakartaErosion",
                                "Position": {"$id": "14", "X": 26850.0, "Y": 26100.0},
                                "SaveDefinition": {
                                    "$id": "15",
                                    "Node": 202,
                                    "Filename": "JakartaErosion",
                                    "Format": "PNG16",
                                    "IsEnabled": True,
                                    "DisabledInProfiles": {"$id": "16", "$values": []},
                                },
                                "Ports": {
                                    "$id": "17",
                                    "$values": [
                                        {
                                            "$id": "18",
                                            "Name": "In",
                                            "Type": "PrimaryIn, Required",
                                            "Record": {
                                                "$id": "19",
                                                "From": 101,
                                                "To": 202,
                                                "FromPort": "Out",
                                                "ToPort": "In",
                                                "IsValid": True,
                                            },
                                            "IsExporting": True,
                                            "Parent": {"$ref": "13"},
                                        },
                                        {
                                            "$id": "20",
                                            "Name": "Out",
                                            "Type": "PrimaryOut",
                                            "IsExporting": True,
                                            "Parent": {"$ref": "13"},
                                        },
                                        {
                                            "$id": "21",
                                            "Name": "Flow",
                                            "Type": "Out",
                                            "IsExporting": True,
                                            "Parent": {"$ref": "13"},
                                        },
                                        {
                                            "$id": "22",
                                            "Name": "Wear",
                                            "Type": "Out",
                                            "IsExporting": True,
                                            "Parent": {"$ref": "13"},
                                        },
                                        {
                                            "$id": "23",
                                            "Name": "Deposits",
                                            "Type": "Out",
                                            "IsExporting": True,
                                            "Parent": {"$ref": "13"},
                                        },
                                    ],
                                },
                                "Modifiers": {"$id": "24", "$values": []},
                            },
                            "303": {
                                "$id": "25",
                                "$type": "QuadSpinner.Gaea.Nodes.Slope, Gaea.Nodes",
                                "Falloff": 0.22,
                                "Id": 303,
                                "Name": "JakartaSlope",
                                "Position": {"$id": "26", "X": 27200.0, "Y": 26100.0},
                                "SaveDefinition": {
                                    "$id": "27",
                                    "Node": 303,
                                    "Filename": "JakartaSlope",
                                    "Format": "PNG16",
                                    "IsEnabled": True,
                                    "DisabledInProfiles": {"$id": "28", "$values": []},
                                },
                                "Ports": {
                                    "$id": "29",
                                    "$values": [
                                        {
                                            "$id": "30",
                                            "Name": "In",
                                            "Type": "PrimaryIn, Required",
                                            "Record": {
                                                "$id": "31",
                                                "From": 202,
                                                "To": 303,
                                                "FromPort": "Out",
                                                "ToPort": "In",
                                                "IsValid": True,
                                            },
                                            "IsExporting": True,
                                            "Parent": {"$ref": "25"},
                                        },
                                        {
                                            "$id": "32",
                                            "Name": "Out",
                                            "Type": "PrimaryOut",
                                            "IsExporting": True,
                                            "Parent": {"$ref": "25"},
                                        },
                                    ],
                                },
                                "Modifiers": {"$id": "33", "$values": []},
                            },
                        },
                        "Groups": {"$id": "34"},
                        "Notes": {"$id": "35"},
                        "GraphTabs": {
                            "$id": "36",
                            "$values": [
                                {
                                    "$id": "37",
                                    "Name": "Graph 1",
                                    "Color": "Brass",
                                    "ZoomFactor": 0.8,
                                    "ViewportLocation": {"$id": "38", "X": 26400.0, "Y": 25850.0},
                                }
                            ],
                        },
                        "Width": 2293.76,
                        "Height": 460.0,
                        "Ratio": 0.20054,
                        "Regions": {"$id": "39", "$values": []},
                    },
                    "Automation": {
                        "$id": "40",
                        "Bindings": {"$id": "41", "$values": []},
                        "Expressions": {"$id": "42"},
                        "VariablesEx": {"$id": "43"},
                        "Variables": {"$id": "44"},
                    },
                    "BuildDefinition": {
                        "$id": "45",
                        "Type": "Standard",
                        "Resolution": 2048,
                        "BakeResolution": 2048,
                        "TileResolution": 1024,
                        "BucketResolution": 2048,
                        "NumberOfTiles": 2,
                        "EdgeBlending": 0.25,
                        "TileZeroIndex": True,
                        "TilePattern": "_y%Y%_x%X%",
                        "OrganizeFiles": "None",
                    },
                    "State": {
                        "$id": "46",
                        "BakeResolution": 2048,
                        "PreviewResolution": 1024,
                        "HDResolution": 2048,
                        "SelectedNode": 202,
                        "NodeBookmarks": {"$id": "47", "$values": []},
                    },
                    "BuildProfiles": {"$id": "48"},
                }
            ],
        },
        "Id": "a11b22c3",
        "Branch": 1,
        "Metadata": {
            "$id": "49",
            "Name": "JakartaSelatan_Ciliwung_2K",
            "Description": "Beyond the Wall 1:1 South Jakarta & Ciliwung Valley",
            "Version": "2.3.1.0",
            "Owner": "BeyondTheWall",
            "DateCreated": "2026-12-07 06:30:00Z",
            "DateLastBuilt": "2026-12-07 06:30:00Z",
            "DateLastSaved": "2026-12-07 06:30:00Z",
            "ModifiedVersion": "2.3.1.0",
        },
    }
    terrain_path.write_text(json.dumps(graph, indent=2), encoding="utf-8")


def upsample_to_2k(arr: np.ndarray) -> np.ndarray:
    if arr.shape == (GRID_RES, GRID_RES):
        return arr
    h, w = arr.shape
    ys = np.linspace(0.0, h - 1.001, GRID_RES, dtype=np.float32)
    xs = np.linspace(0.0, w - 1.001, GRID_RES, dtype=np.float32)
    iy = np.floor(ys).astype(np.int32)
    ix = np.floor(xs).astype(np.int32)
    fy = (ys - iy)[:, None]
    fx = (xs - ix)[None, :]
    fy = fy * fy * (3.0 - 2.0 * fy)
    fx = fx * fx * (3.0 - 2.0 * fx)
    c00 = arr[iy[:, None], ix[None, :]]
    c10 = arr[iy[:, None], ix[None, :] + 1]
    c01 = arr[iy[:, None] + 1, ix[None, :]]
    c11 = arr[iy[:, None] + 1, ix[None, :] + 1]
    return (c00 * (1.0 - fx) + c10 * fx) * (1.0 - fy) + (c01 * (1.0 - fx) + c11 * fx) * fy


def load_norm01_png(path: Path) -> np.ndarray:
    arr = read_png_bytes(path.read_bytes())
    if arr.ndim == 3:
        arr = arr[:, :, 0]
    if arr.dtype == np.uint16:
        out = arr.astype(np.float32) / 65535.0
    else:
        out = arr.astype(np.float32) / 255.0
    return upsample_to_2k(out)


def run_gaea_swarm(terrain_path: Path, build_dir: Path, input_png_path: Path) -> dict[str, Path]:
    import time

    build_dir.mkdir(parents=True, exist_ok=True)
    existing_pngs = sorted(build_dir.rglob("*.png"))
    input_mtime = input_png_path.stat().st_mtime if input_png_path.exists() else 0.0
    if existing_pngs and any(p.stat().st_mtime < input_mtime for p in existing_pngs):
        print("[GAEA] Pre-Gaea DEM updated; clearing stale Gaea outputs for fresh hydraulic build.")
        for p in existing_pngs:
            p.unlink(missing_ok=True)
        existing_pngs = []
    if not existing_pngs and GAEA_SWARM_EXE.exists():
        # Gaea 2.3 Community Edition caps Swarm export at 1024; try 2048 first for Indie/Pro licenses, then 1024
        for res_try in ("2048", "1024"):
            cmd = [
                str(GAEA_SWARM_EXE),
                "--Filename",
                str(terrain_path),
                "--buildpath",
                str(build_dir),
                "--resolution",
                res_try,
                "--ignorecache",
                "--silent",
            ]
            print(f"[GAEA] Executing ({res_try}):", " ".join(f'"{c}"' if " " in c else c for c in cmd))
            popen_kwargs: dict = {"cwd": str(terrain_path.parent)}
            if os.name == "nt":
                si = subprocess.STARTUPINFO()
                si.dwFlags |= subprocess.STARTF_USESHOWWINDOW
                si.wShowWindow = 0
                popen_kwargs["creationflags"] = subprocess.CREATE_NEW_CONSOLE
                popen_kwargs["startupinfo"] = si
            proc = subprocess.Popen(cmd, **popen_kwargs)
            for _ in range(75):
                if proc.poll() is not None:
                    break
                time.sleep(1.0)
            if proc.poll() is None:
                print(f"[GAEA] Build at {res_try} timed out (edition resolution cap); terminating cleanly.")
                proc.terminate()
                time.sleep(1.0)
            else:
                print(f"[GAEA] Finished ({res_try}) with exit code {proc.returncode}")
            produced = sorted(build_dir.rglob("*.png"))
            if produced:
                break
    else:
        print(f"[GAEA] Reusing {len(existing_pngs)} freshly built Gaea 2.3.1.0 outputs in {build_dir}")

    pngs = sorted(build_dir.rglob("*.png"))
    print("[GAEA] Exported files:", [str(p.relative_to(build_dir)) for p in pngs])
    found: dict[str, Path] = {}
    for p in pngs:
        stem = p.stem.lower()
        if stem == "jakartaerosion" or stem.endswith("jakartaerosion_out"):
            found["height"] = p
        elif "flow" in stem:
            found["flow"] = p
        elif "wear" in stem:
            found["wear"] = p
        elif "deposit" in stem:
            found["deposits"] = p
        elif "slope" in stem:
            found["slope"] = p
    return found


def render_shaded_preview(
    height_studs: np.ndarray,
    mat_id: np.ndarray,
    water_mask: np.ndarray,
    pois: dict[str, dict[str, float]],
    out_path: Path,
) -> None:
    """Render a crisp 1024x1024 hillshaded cartographic map so we can visually inspect roads, river, crater & pads."""
    palette = {
        MAT_GRASS: np.array([92, 146, 72], dtype=np.float32),
        MAT_LEAFY_GRASS: np.array([56, 108, 52], dtype=np.float32),
        MAT_GROUND: np.array([134, 106, 76], dtype=np.float32),
        MAT_MUD: np.array([94, 72, 54], dtype=np.float32),
        MAT_ASPHALT: np.array([68, 72, 78], dtype=np.float32),
        MAT_COBBLESTONE: np.array([148, 146, 140], dtype=np.float32),
        MAT_ROCK: np.array([112, 108, 102], dtype=np.float32),
        MAT_BASALT: np.array([52, 50, 56], dtype=np.float32),
        MAT_CRACKED_LAVA: np.array([218, 86, 42], dtype=np.float32),
    }
    rgb = np.zeros((GRID_RES, GRID_RES, 3), dtype=np.float32)
    for mid, col in palette.items():
        mask = mat_id == mid
        rgb[mask] = col

    w_idx = water_mask > 0
    rgb[w_idx] = np.array([42, 118, 146], dtype=np.float32)

    # Analytical hillshade from NW sun
    dz_dy, dz_dx = np.gradient(height_studs, VOXEL_STUDS)
    nx = -dz_dx
    ny = np.ones_like(height_studs)
    nz = -dz_dy
    inv_len = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    nx *= inv_len
    ny *= inv_len
    nz *= inv_len
    sun = np.array([-0.52, 0.68, -0.51], dtype=np.float32)
    sun /= np.linalg.norm(sun)
    shade = np.clip(nx * sun[0] + ny * sun[1] + nz * sun[2], 0.22, 1.0)
    rgb = np.clip(rgb * (0.45 + 0.78 * shade[:, :, None]), 0.0, 255.0)

    # Mark POI pads with bright 6px ring dots for visual QA
    for name, info in pois.items():
        px = int(round((info["x"] + HALF_STUDS) / VOXEL_STUDS))
        pz = int(round((info["z"] + HALF_STUDS) / VOXEL_STUDS))
        marker_col = np.array([80, 240, 150]) if name == "SafeShelter" else np.array([255, 215, 70])
        for dy in range(-7, 8):
            for dx in range(-7, 8):
                r2 = dx * dx + dy * dy
                if 16 <= r2 <= 49 and 0 <= pz + dy < GRID_RES and 0 <= px + dx < GRID_RES:
                    rgb[pz + dy, px + dx] = marker_col

    # Downsample 2x to 1024x1024 for fast visual inspection
    rgb_1k = 0.25 * (rgb[0::2, 0::2] + rgb[1::2, 0::2] + rgb[0::2, 1::2] + rgb[1::2, 1::2])
    write_png_u8(out_path, np.round(rgb_1k).astype(np.uint8))


def write_luau_terrain_data(height_studs: np.ndarray, meta: dict) -> None:
    """Export compact 129x129 bilinear height table + POI definitions to src/shared/survival/JakartaTerrainData.luau."""
    step = 16  # 2048 / 16 = 128 intervals (129 samples, 64 studs spacing)
    idx = np.minimum(np.arange(0, GRID_RES + 1, step), GRID_RES - 1)
    coarse = height_studs[np.ix_(idx, idx)]  # 129 x 129
    q_heights = [round(float(v), 1) for v in coarse.ravel()]

    rows_str = []
    per_line = 26
    for i in range(0, len(q_heights), per_line):
        chunk = ", ".join(f"{v:.1f}" for v in q_heights[i : i + per_line])
        rows_str.append("\t" + chunk + ",")

    pois = meta["pois"]
    poi_lines = []
    for key, p in pois.items():
        poi_lines.append(
            f"\t{key} = table.freeze({{ X = {p['x']:.1f}, Y = {p['y']:.1f}, Z = {p['z']:.1f}, Radius = {p['radius_studs']:.1f} }}),"
        )

    ss = pois["SafeShelter"]
    gp = pois["GatePlaza"]
    r1 = pois["Ring1Checkpoint"]
    r2 = pois["Ring2KampungWest"]
    sc = pois["SmugglerCamp"]
    r3 = pois["Ring3CraterRim"]

    luau = f"""--!strict

-- Auto-generated by tools/terrain-pipeline/build_gaea_terrain.py
-- 1:1 South Jakarta & Ciliwung Valley (TB Simatupang - Tanjung Barat - Condet) 8,192 x 8,192 stud terrain registry
local JakartaTerrainData = {{}}

JakartaTerrainData.WorldSizeStuds = 8192.0
JakartaTerrainData.HalfSizeStuds = 4096.0
JakartaTerrainData.VoxelSizeStuds = 4.0
JakartaTerrainData.WaterLevelStuds = {WATER_LEVEL_STUDS:.1f}
JakartaTerrainData.CoarseGridCount = 129
JakartaTerrainData.CoarseStepStuds = 64.0

JakartaTerrainData.Anchors = table.freeze({{
{chr(10).join(poi_lines)}
}})

JakartaTerrainData.ConvoyStops = table.freeze({{
\ttable.freeze({{
\t\tId = "SafeShelterGate",
\t\tDisplayName = "Safe Shelter North Gate",
\t\tZoneLabel = "SAFE SHELTER",
\t\tDescription = "Tanjung Barat fortified compound & medical triage base",
\t\tPosition = Vector3.new({gp['x']:.1f}, {gp['y'] + 0.5:.1f}, {gp['z'] + 42.0:.1f}),
\t\tLookAt = Vector3.new({gp['x']:.1f}, {gp['y'] + 0.5:.1f}, {gp['z'] - 40.0:.1f}),
\t}}),
\ttable.freeze({{
\t\tId = "Ring1Checkpoint",
\t\tDisplayName = "TB Simatupang Arterial Checkpoint",
\t\tZoneLabel = "RING 1: PERIMETER",
\t\tDescription = "Overgrown highway corridor & Stalker Hound hunting ground",
\t\tPosition = Vector3.new({r1['x']:.1f}, {r1['y'] + 0.5:.1f}, {r1['z']:.1f}),
\t\tLookAt = Vector3.new({r1['x']:.1f}, {r1['y'] + 0.5:.1f}, {r1['z'] - 80.0:.1f}),
\t}}),
\ttable.freeze({{
\t\tId = "Ring2KampungWest",
\t\tDisplayName = "Pejaten Abandoned Kampung",
\t\tZoneLabel = "RING 2: LAWLESS",
\t\tDescription = "Ruined residential blocks & Armored Behemoth territory",
\t\tPosition = Vector3.new({r2['x']:.1f}, {r2['y'] + 0.5:.1f}, {r2['z']:.1f}),
\t\tLookAt = Vector3.new({r2['x']:.1f}, {r2['y'] + 0.5:.1f}, {r2['z'] - 80.0:.1f}),
\t}}),
\ttable.freeze({{
\t\tId = "SmugglerCamp",
\t\tDisplayName = "Condet Ciliwung Smuggler Gorge",
\t\tZoneLabel = "SMUGGLER CAMP",
\t\tDescription = "Hidden eastern riverbend haven shielded from Watchtowers",
\t\tPosition = Vector3.new({sc['x']:.1f}, {sc['y'] + 0.5:.1f}, {sc['z']:.1f}),
\t\tLookAt = Vector3.new({sc['x'] - 40.0:.1f}, {sc['y'] + 0.5:.1f}, {sc['z']:.1f}),
\t}}),
\ttable.freeze({{
\t\tId = "Ring3CraterRim",
\t\tDisplayName = "Ground Zero Volcano Breach",
\t\tZoneLabel = "RING 3: GROUND ZERO",
\t\tDescription = "Breached stratovolcano saddle overlooking the dry magma caldera",
\t\tPosition = Vector3.new({r3['x']:.1f}, {r3['y'] + 0.5:.1f}, {r3['z']:.1f}),
		LookAt = Vector3.new({VOLCANO_CX:.1f}, -16.0, {VOLCANO_CZ:.1f}),
	}}),
}})
"""

    grid_luau = f"""--!strict

-- Auto-generated server-only 129x129 terrain height grid (keeps ReplicatedStorage slim on 3-4 GB RAM mobile devices)
local JakartaTerrainGrid = {{}}

local COARSE_HEIGHTS: {{ number }} = {{
{chr(10).join(rows_str)}
}}

-- Fast O(1) bilinear terrain height lookup for unloaded streaming chunks & server fallbacks
function JakartaTerrainGrid.SampleHeight(worldX: number, worldZ: number): number
\tlocal gx = math.clamp((worldX + 4096.0) / 64.0, 0.0, 128.0)
\tlocal gz = math.clamp((worldZ + 4096.0) / 64.0, 0.0, 128.0)
\tlocal ix = math.min(math.floor(gx), 127)
\tlocal iz = math.min(math.floor(gz), 127)
\tlocal fx = gx - ix
\tlocal fz = gz - iz

\tlocal row0 = iz * 129
\tlocal row1 = (iz + 1) * 129
\tlocal h00 = COARSE_HEIGHTS[row0 + ix + 1] or 40.0
\tlocal h10 = COARSE_HEIGHTS[row0 + ix + 2] or 40.0
\tlocal h01 = COARSE_HEIGHTS[row1 + ix + 1] or 40.0
\tlocal h11 = COARSE_HEIGHTS[row1 + ix + 2] or 40.0

\tlocal top = h00 + (h10 - h00) * fx
\tlocal bot = h01 + (h11 - h01) * fx
\treturn top + (bot - top) * fz
end

return table.freeze(JakartaTerrainGrid)
"""
    SERVER_GRID_LUAU_OUT_PATH.write_text(grid_luau, encoding="utf-8")

    luau_tail = """
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

type ServerTerrainGrid = {
\tSampleHeight: (worldX: number, worldZ: number) -> number,
}
local cachedServerGrid: ServerTerrainGrid? = nil

function JakartaTerrainData.SampleHeight(worldX: number, worldZ: number): number
\tif RunService:IsServer() then
\t\tif not cachedServerGrid then
\t\t\tlocal srv = ServerScriptService:FindFirstChild("Server")
\t\t\tlocal surv = if srv then srv:FindFirstChild("survival") else nil
\t\t\tlocal mod = if surv then surv:FindFirstChild("JakartaTerrainGrid") else nil
\t\t\tif mod and mod:IsA("ModuleScript") then
\t\t\t\tcachedServerGrid = require(mod) :: ServerTerrainGrid
\t\t\tend
\t\tend
\t\tif cachedServerGrid then
\t\t\treturn cachedServerGrid.SampleHeight(worldX, worldZ)
\t\tend
\tend
\treturn 40.0
end

return table.freeze(JakartaTerrainData)
"""
    LUAU_OUT_PATH.write_text(luau + luau_tail, encoding="utf-8")
    print(f"[LUAU] Generated {LUAU_OUT_PATH} & {SERVER_GRID_LUAU_OUT_PATH} ({len(q_heights)} height samples)")


def main() -> None:
    meta = json.loads((OUT_DIR / "poi_anchors.json").read_text(encoding="utf-8"))
    terrain_file = OUT_DIR / "jakarta_ciliwung.terrain"
    gaea_build_dir = OUT_DIR / "gaea_out"

    pre_gaea_png = OUT_DIR / "jaksel_pre_gaea_2k.png"
    write_gaea_project(terrain_file, pre_gaea_png)
    outputs = run_gaea_swarm(terrain_file, gaea_build_dir, pre_gaea_png)

    if "height" not in outputs:
        raise RuntimeError(f"Gaea.Swarm did not produce JakartaErosion height PNG in {gaea_build_dir}")

    # Load Gaea 2.3.1.0 hydraulic erosion outputs & restore physical stud range (-80..+380 studs)
    eroded_norm = load_norm01_png(outputs["height"])
    pre_norm = load_norm01_png(pre_gaea_png)
    pre_studs = HEIGHT_MIN_STUDS + pre_norm * HEIGHT_SPAN_STUDS

    # Match Gaea mainland quantiles on the non-volcano basin so South Jakarta stays at natural +24..+95 st
    # while the Ring 3 Stratovolcano soars +235..+285 studs higher than SafeShelter & TB Simatupang!
    xs_tmp = (np.arange(GRID_RES, dtype=np.float32) * VOXEL_STUDS - HALF_STUDS)[None, :]
    zs_tmp = (np.arange(GRID_RES, dtype=np.float32) * VOXEL_STUDS - HALF_STUDS)[:, None]
    mainland_q_mask = np.hypot(xs_tmp - VOLCANO_CX, zs_tmp - VOLCANO_CZ) > 1520.0
    e_lo, e_hi = float(np.percentile(eroded_norm[mainland_q_mask], 2.0)), float(np.percentile(eroded_norm[mainland_q_mask], 98.0))
    p_lo, p_hi = float(np.percentile(pre_studs[mainland_q_mask], 2.0)), float(np.percentile(pre_studs[mainland_q_mask], 98.0))
    eroded_remapped = p_lo + ((eroded_norm - e_lo) / max(e_hi - e_lo, 1e-4)) * (p_hi - p_lo)
    # Preserve true 8m DEMNAS valleys/embankments while layering Gaea's high-frequency hydraulic gullies
    gaea_hf_detail = eroded_remapped - gaussian_blur_2d(eroded_remapped, sigma=10.0)
    height_studs = pre_studs * 0.84 + eroded_remapped * 0.16 + gaea_hf_detail * 0.38

    flow_map = load_norm01_png(outputs["flow"]) if "flow" in outputs else np.zeros_like(eroded_norm)
    wear_map = load_norm01_png(outputs["wear"]) if "wear" in outputs else np.zeros_like(eroded_norm)
    dep_map = load_norm01_png(outputs["deposits"]) if "deposits" in outputs else np.zeros_like(eroded_norm)

    osm_npz = np.load(OUT_DIR / "osm_distance_fields.npz")
    dist_major = osm_npz["dist_major"].astype(np.float32)
    dist_minor = osm_npz["dist_minor"].astype(np.float32)
    dist_ciliwung = osm_npz["dist_ciliwung"].astype(np.float32)

    xs_world = (np.arange(GRID_RES, dtype=np.float32) * VOXEL_STUDS - HALF_STUDS)[None, :]
    zs_world = (np.arange(GRID_RES, dtype=np.float32) * VOXEL_STUDS - HALF_STUDS)[:, None]

    # 1. Restore Towering Ring 3 Breached Stratovolcano (+295..+330 st) while preserving Gaea's carved radial gullies!
    vd_x = xs_world - VOLCANO_CX
    vd_z = zs_world - VOLCANO_CZ
    raw_volc_r = np.hypot(vd_x, vd_z)
    volc_theta = np.arctan2(vd_z, vd_x)
    radial_ribs = (
        0.50 * np.sin(volc_theta * 7.0 + 0.6)
        + 0.32 * np.sin(volc_theta * 13.0 - 1.1)
        + 0.18 * np.sin(volc_theta * 21.0 + 2.0)
    )
    volc_turb = fbm_noise_2d(88321, [(10, 0.11), (24, 0.06), (52, 0.03)])
    r_eff = raw_volc_r * (1.0 + volc_turb + radial_ribs * 0.045)
    r_rim = 430.0
    r_base = 1440.0

    # High-frequency Gaea hydraulic gully relief keeps volcanic flanks furrowed with eroded lava/ash chutes
    gaea_gully_detail = eroded_remapped - gaussian_blur_2d(eroded_remapped, sigma=14.0)
    volc_cone_w = np.clip((r_base - r_eff) / 220.0, 0.0, 1.0)
    volc_cone_w = volc_cone_w * volc_cone_w * (3.0 - 2.0 * volc_cone_w)
    volc_restored = pre_studs + gaea_gully_detail * 1.15 - flow_map * 14.0
    height_studs = height_studs * (1.0 - volc_cone_w) + volc_restored * volc_cone_w

    # Re-lock crisp dry inner magma caldera floor at Y = -16.0 studs (+ central lava dome)
    inner_caldera_mask = np.clip((r_rim - 35.0 - r_eff) / 55.0, 0.0, 1.0)
    central_dome = np.exp(-((raw_volc_r / 96.0) ** 2.0)) * 26.0
    caldera_floor_y = -16.0 + central_dome + volc_turb * 14.0 - flow_map * 4.0
    height_studs = height_studs * (1.0 - inner_caldera_mask) + caldera_floor_y * inner_caldera_mask

    outside_volcano = np.clip((r_eff - (r_base - 80.0)) / 180.0, 0.0, 1.0)

    # 2. Enforce Strict Mainland Freeboard (land >= +14.0 studs = +38 studs above WATER_LEVEL_STUDS = -24.0!)
    # outside the volcano inner caldera before incising the Ciliwung gorge so zero riverbank can ever sit below water.
    outside_caldera = r_eff >= (r_rim - 15.0)
    height_studs = np.where(outside_caldera, np.maximum(height_studs, 14.0), height_studs)

    # Grade only the immediate asphalt roadbed (<=14 st) so roadside DEMNAS cliffs & valley cuts stay crisp
    not_in_gorge = np.clip((dist_ciliwung - 26.0) / 8.0, 0.0, 1.0)
    smooth_road_deck = gaussian_blur_2d(np.maximum(height_studs, 20.0), sigma=12.5)
    major_blend = np.clip(1.0 - (dist_major - 4.5) / 2.6, 0.0, 1.0)
    major_blend = (major_blend * major_blend * (3.0 - 2.0 * major_blend)) * outside_volcano * not_in_gorge

    smooth_minor_deck = gaussian_blur_2d(np.maximum(height_studs, 18.0), sigma=7.0)
    minor_blend = np.clip(1.0 - (dist_minor - 2.0) / 2.2, 0.0, 1.0)
    minor_blend = (minor_blend * minor_blend * (3.0 - 2.0 * minor_blend)) * 0.78 * outside_volcano * not_in_gorge

    height_studs = height_studs * (1.0 - minor_blend) + smooth_minor_deck * minor_blend
    height_studs = height_studs * (1.0 - major_blend) + smooth_road_deck * major_blend

    sc_wx, sc_wz = 2192.0, 592.0
    best_sc = -1e9
    for pz in range(840, 1260, 4):
        for px in range(1380, 1880, 4):
            dc_val = float(dist_ciliwung[pz, px])
            dm_val = float(dist_major[pz, px])
            if 13.0 <= dc_val <= 18.0 and dm_val > 24.0:
                sc_score = (px - 1350) * 0.4 - abs(pz - 1040) * 0.3
                if sc_score > best_sc:
                    best_sc = sc_score
                    sc_wx, sc_wz = px_to_world(float(px), float(pz))

    rim_px = int(round((VOLCANO_CX + HALF_STUDS) / VOXEL_STUDS))
    rim_pz = int(round((-1920.0 + HALF_STUDS) / VOXEL_STUDS))
    rim_overlook_y = float(np.clip(round(float(height_studs[rim_pz, rim_px]) / 2.0) * 2.0, 128.0, 168.0))

    meta["pois"] = {
        "SafeShelter": {"x": 0.0, "z": 2780.0, "y": 88.0, "radius_studs": 148.0, "skirt_studs": 105.0, "auto_y": True},
        "GatePlaza": {"x": 0.0, "z": 2590.0, "y": 64.0, "radius_studs": 76.0, "skirt_studs": 68.0, "auto_y": True},
        "Ring1Checkpoint": {"x": 0.0, "z": 1820.0, "y": 44.0, "radius_studs": 92.0, "skirt_studs": 135.0, "auto_y": True},
        "Ring2KampungWest": {"x": -220.0, "z": 220.0, "y": 64.0, "radius_studs": 120.0, "skirt_studs": 125.0, "auto_y": True},
        "Ring2KampungEast": {"x": 980.0, "z": -340.0, "y": 46.0, "radius_studs": 115.0, "skirt_studs": 125.0, "auto_y": True},
        "SmugglerCamp": {"x": round(sc_wx, 1), "z": round(sc_wz, 1), "y": -12.0, "radius_studs": 82.0, "skirt_studs": 64.0, "auto_y": False},
        "Ring3CraterRim": {"x": VOLCANO_CX, "z": -1920.0, "y": rim_overlook_y, "radius_studs": 68.0, "skirt_studs": 88.0, "auto_y": False},
        "Ring3CraterCenter": {"x": VOLCANO_CX, "z": VOLCANO_CZ, "y": -16.0, "radius_studs": 120.0, "skirt_studs": 80.0, "auto_y": False},
    }

    for name, p in meta["pois"].items():
        if p.get("auto_y"):
            r = np.hypot(xs_world - p["x"], zs_world - p["z"])
            local_vals = height_studs[r <= p["radius_studs"] * 0.85]
            if local_vals.size > 0:
                p["y"] = max(18.0, float(round(float(np.median(local_vals)) / 2.0) * 2.0))
    # Keep GatePlaza on its natural DEMNAS terrace rather than forcing SafeShelter's hilltop elevation onto TB Simatupang

    pad_cobble_mask = np.zeros((GRID_RES, GRID_RES), dtype=np.float32)
    for name, p in meta["pois"].items():
        if name in ("Ring3CraterCenter", "SmugglerCamp"):
            continue
        r = np.hypot(xs_world - p["x"], zs_world - p["z"])
        rad = float(p["radius_studs"])
        skirt = float(p["skirt_studs"])
        t = np.clip(1.0 - (r - rad) / max(skirt, 1.0), 0.0, 1.0)
        w = 0.5 - 0.5 * np.cos(math.pi * t)
        height_studs = height_studs * (1.0 - w) + float(p["y"]) * w
        if name in ("SafeShelter", "GatePlaza"):
            pad_cobble_mask = np.maximum(pad_cobble_mask, (r <= rad * 0.90).astype(np.float32))

    # Grade a continuous < 11 deg South Breach ridge ramp from Z = -820 up to the Ring3CraterRim pad edge (Z = -1852)
    foot_pz = int(round((-820.0 + HALF_STUDS) / VOXEL_STUDS))
    ramp_foot_y = float(np.median(height_studs[foot_pz - 3 : foot_pz + 4, rim_px - 8 : rim_px + 9]))
    u_ramp = np.clip((-820.0 - zs_world) / (-820.0 - (-1852.0)), 0.0, 1.0)
    s_ramp = 0.45 * u_ramp + 0.55 * (u_ramp * u_ramp * (3.0 - 2.0 * u_ramp))
    ramp_target_y = ramp_foot_y + (rim_overlook_y - ramp_foot_y) * s_ramp
    lat_t = np.clip(1.0 - (np.abs(vd_x) - 28.0) / 120.0, 0.0, 1.0)
    long_t = np.clip((zs_world - (-1916.0)) / 48.0, 0.0, 1.0) * np.clip((-760.0 - zs_world) / 80.0, 0.0, 1.0)
    w_ramp = (0.5 - 0.5 * np.cos(math.pi * lat_t)) * (0.5 - 0.5 * np.cos(math.pi * long_t))
    height_studs = height_studs * (1.0 - w_ramp) + ramp_target_y * w_ramp

    # Re-smooth only narrow road centerlines after POI pad stamping so pad-to-highway transitions stay < 16 deg
    post_pad_deck = gaussian_blur_2d(height_studs, sigma=12.0)
    post_major_w = np.clip(1.0 - (dist_major - 4.5) / 2.5, 0.0, 1.0) * outside_volcano * not_in_gorge
    height_studs = height_studs * (1.0 - post_major_w) + post_pad_deck * post_major_w

    # Incise Ciliwung gorge continuously South-to-North without road dams (future 3D bridges span across the gorge)
    gorge_rim_shoulder = np.exp(-(((dist_ciliwung - 25.0) / 11.0) ** 2.0)) * 18.0
    land_with_rim = np.where(outside_caldera, np.maximum(height_studs + gorge_rim_shoulder, 16.0), height_studs)

    river_bed_y = -42.0 + 2.5 * np.clip(zs_world / 4096.0, -1.0, 1.0) - flow_map * 2.0
    t_inner = np.clip((dist_ciliwung - 5.2) / 3.8, 0.0, 1.0)
    s_inner = t_inner * t_inner * (3.0 - 2.0 * t_inner)
    shelf_y = WATER_LEVEL_STUDS + 8.5

    t_cliff = np.clip((dist_ciliwung - 9.0) / 18.5, 0.0, 1.0)
    s_cliff = t_cliff * t_cliff * (3.0 - 2.0 * t_cliff)
    gorge_profile = np.where(
        dist_ciliwung <= 9.0,
        river_bed_y * (1.0 - s_inner) + shelf_y * s_inner,
        shelf_y * (1.0 - s_cliff) + land_with_rim * s_cliff,
    )
    in_gorge_zone = np.clip((30.0 - dist_ciliwung) / 6.0, 0.0, 1.0) * np.clip((raw_volc_r - 1380.0) / 90.0, 0.0, 1.0)
    height_studs = land_with_rim * (1.0 - in_gorge_zone) + np.minimum(land_with_rim, gorge_profile) * in_gorge_zone

    # Recessed SmugglerCamp riverbend terrace sits +12 studs above water while remaining hidden inside the gorge
    sc_p = meta["pois"]["SmugglerCamp"]
    r_sc = np.hypot(xs_world - sc_p["x"], zs_world - sc_p["z"])
    t_sc = np.clip(1.0 - (r_sc - float(sc_p["radius_studs"])) / float(sc_p["skirt_studs"]), 0.0, 1.0)
    w_sc = (0.5 - 0.5 * np.cos(math.pi * t_sc)) * np.clip((dist_ciliwung - 9.4) / 2.6, 0.0, 1.0)
    height_studs = height_studs * (1.0 - w_sc) + float(sc_p["y"]) * w_sc

    # Level transverse cross-slope inside the immediate roadbed before relaxation so adjacent cliffs don't re-tilt it
    cross_level = gaussian_blur_2d(height_studs, sigma=2.0)
    cross_mask = np.clip(1.0 - (np.minimum(dist_major - 3.0, dist_minor - 2.0)) / 1.5, 0.0, 1.0)
    cross_mask = cross_mask * outside_volcano * not_in_gorge
    height_studs = height_studs * (1.0 - cross_mask) + cross_level * cross_mask

    # Relax any remaining local kinks on drivable highways, minor roads, and the South Breach trail below 16 deg
    south_ramp_road = (np.abs(vd_x) <= 28.0) & (zs_world >= -1900.0) & (zs_world <= -840.0)
    # Only relax inside the flat roadbed so adjacent DEMNAS cliff walls don't tilt the road sideways
    road_active = (
        (((dist_major <= 4.5) | (dist_minor <= 3.0)) & (dist_ciliwung >= 29.0) & (raw_volc_r >= 1490.0))
        | south_ramp_road
    )
    max_step = VOXEL_STUDS * math.tan(math.radians(8.0))
    for _ in range(80):
        hL = np.pad(height_studs[:, :-1], ((0, 0), (1, 0)), mode="edge")
        hR = np.pad(height_studs[:, 1:], ((0, 0), (0, 1)), mode="edge")
        hU = np.pad(height_studs[:-1, :], ((1, 0), (0, 0)), mode="edge")
        hD = np.pad(height_studs[1:, :], ((0, 1), (0, 0)), mode="edge")
        avg4 = 0.25 * (hL + hR + hU + hD)
        # Check 1-sided neighbor step so local 1-pixel DEMNAS roof/canopy peaks on roads also relax
        max_diff4 = np.maximum(
            np.maximum(np.abs(height_studs - hL), np.abs(height_studs - hR)),
            np.maximum(np.abs(height_studs - hU), np.abs(height_studs - hD)),
        )
        steep_road = road_active & (max_diff4 > max_step)
        if not np.any(steep_road):
            break
        height_studs = np.where(steep_road, 0.25 * height_studs + 0.75 * avg4, height_studs)

    meta["pois"]["Ring3CraterRim"]["y"] = round(float(height_studs[rim_pz, rim_px]), 1)

    # Sculpt watertight sunken approach trenches & solid >=27.5-stud earth-bridge hills for Site 1 & Site 6 underpasses
    # Site 1: Underpass Rancho Indah / Tanjung Barat (West Portal (319.2, 2492.2) -> East Portal (678.0, 2508.5))
    s1_ax, s1_az = 319.2, 2492.2
    s1_dx, s1_dz = 678.0 - s1_ax, 2508.5 - s1_az
    s1_len = math.hypot(s1_dx, s1_dz)
    s1_ux, s1_uz = s1_dx / s1_len, s1_dz / s1_len
    s1_vx, s1_vz = -s1_uz, s1_ux
    u1 = (xs_world - s1_ax) * s1_ux + (zs_world - s1_az) * s1_uz
    v1 = (xs_world - s1_ax) * s1_vx + (zs_world - s1_az) * s1_vz
    abs_v1 = np.abs(v1)

    t_u1 = np.clip(u1 / s1_len, 0.0, 1.0)
    y_floor1 = 25.5 * (1.0 - t_u1) + 23.0 * t_u1
    lat_trench1 = np.clip(1.0 - (abs_v1 - 53.0) / 8.0, 0.0, 1.0)
    lat_trench1 = lat_trench1 * lat_trench1 * (3.0 - 2.0 * lat_trench1)

    # West sunken approach ramp (u1 in [-210, 0)) & East sunken approach ramp (u1 in (s1_len, s1_len + 170])
    tw1 = np.clip((u1 + 210.0) / 210.0, 0.0, 1.0)
    sw1 = tw1 * tw1 * (3.0 - 2.0 * tw1)
    west_ramp1 = (u1 >= -210.0) & (u1 < 0.0)
    w_west1 = np.where(west_ramp1, sw1 * lat_trench1, 0.0)
    height_studs = height_studs * (1.0 - w_west1) + np.minimum(height_studs, 51.0 * (1.0 - sw1) + 25.5 * sw1) * w_west1

    te1 = np.clip(1.0 - (u1 - s1_len) / 170.0, 0.0, 1.0)
    se1 = te1 * te1 * (3.0 - 2.0 * te1)
    east_ramp1 = (u1 > s1_len) & (u1 <= s1_len + 170.0)
    w_east1 = np.where(east_ramp1, se1 * lat_trench1, 0.0)
    height_studs = height_studs * (1.0 - w_east1) + np.minimum(height_studs, 23.0 * se1 + height_studs * (1.0 - se1)) * w_east1

    # Solid earth-bridge cap over Site 1 twin tunnel (u1 in [0, s1_len]): >= +27.5 st above floor (~3 solid voxel layers over bore)
    lat_cap1 = np.clip(1.0 - (abs_v1 - 54.0) / 22.0, 0.0, 1.0)
    lat_cap1 = lat_cap1 * lat_cap1 * (3.0 - 2.0 * lat_cap1)
    in_cap1 = (u1 >= 0.0) & (u1 <= s1_len) & (lat_cap1 > 0.0)
    cap_target1 = y_floor1 + 27.5 + 3.5 * np.clip(1.0 - abs_v1 / 64.0, 0.0, 1.0)
    height_studs = np.where(in_cap1, np.maximum(height_studs, height_studs * (1.0 - lat_cap1) + cap_target1 * lat_cap1), height_studs)

    # Reinforce flanking North/South arterial banks right beside portals so TrenchWall_CurvedPrecast32 seats against real earth
    bank_zone1 = (u1 >= -150.0) & (u1 <= s1_len + 110.0) & (abs_v1 >= 58.0) & (abs_v1 <= 92.0)
    bank_w1 = np.clip(1.0 - np.abs(abs_v1 - 72.0) / 18.0, 0.0, 1.0) * np.clip(1.0 - np.maximum(-15.0 - u1, u1 - (s1_len + 15.0)) / 120.0, 0.0, 1.0)
    height_studs = np.where(bank_zone1, np.maximum(height_studs, height_studs * (1.0 - bank_w1) + (y_floor1 + 21.0) * bank_w1), height_studs)

    # Site 6: Underpass Pasar Minggu Raya (wx ~ -2345, Boxes [-4015..-3948] & [-3905..-3755], open trench & ramps)
    v6 = np.abs(xs_world - (-2345.0))
    lat_trench6 = np.clip(1.0 - (v6 - 18.0) / 7.0, 0.0, 1.0)
    lat_trench6 = lat_trench6 * lat_trench6 * (3.0 - 2.0 * lat_trench6)
    y_floor6 = 10.0

    # Open mid-plaza trench (-3948 < wz < -3905), North ramp (-4092 <= wz < -4015), South exit ramp (-3755 < wz <= -3575)
    mid_open6 = (zs_world > -3948.0) & (zs_world < -3905.0)
    height_studs = np.where(mid_open6, height_studs * (1.0 - lat_trench6) + y_floor6 * lat_trench6, height_studs)

    tn6 = np.clip((zs_world - (-4092.0)) / 77.0, 0.0, 1.0)
    sn6 = tn6 * tn6 * (3.0 - 2.0 * tn6)
    north_ramp6 = (zs_world >= -4092.0) & (zs_world < -4015.0)
    w_north6 = np.where(north_ramp6, sn6 * lat_trench6, 0.0)
    height_studs = height_studs * (1.0 - w_north6) + (34.0 * (1.0 - sn6) + y_floor6 * sn6) * w_north6

    ts6 = np.clip(1.0 - (zs_world - (-3755.0)) / 180.0, 0.0, 1.0)
    ss6 = ts6 * ts6 * (3.0 - 2.0 * ts6)
    south_ramp6 = (zs_world > -3755.0) & (zs_world <= -3575.0)
    w_south6 = np.where(south_ramp6, ss6 * lat_trench6, 0.0)
    height_studs = height_studs * (1.0 - w_south6) + (36.0 * (1.0 - ss6) + y_floor6 * ss6) * w_south6

    lat_cap6 = np.clip(1.0 - (v6 - 22.0) / 16.0, 0.0, 1.0)
    lat_cap6 = lat_cap6 * lat_cap6 * (3.0 - 2.0 * lat_cap6)
    in_cap6 = (((zs_world >= -4015.0) & (zs_world <= -3948.0)) | ((zs_world >= -3905.0) & (zs_world <= -3755.0))) & (lat_cap6 > 0.0)
    height_studs = np.where(in_cap6, np.maximum(height_studs, height_studs * (1.0 - lat_cap6) + (y_floor6 + 27.5) * lat_cap6), height_studs)

    underpass_sculpt_mask = (
        ((u1 >= -220.0) & (u1 <= s1_len + 180.0) & (abs_v1 <= 68.0))
        | ((zs_world >= -4096.0) & (zs_world <= -3565.0) & (v6 <= 32.0))
    )

    # Align wet vs dry heights strictly across voxel boundary Y = -28/-24 so WATER_VY = -7 never drops cells or leaks blobs
    water_mask = ((dist_ciliwung <= 7.2) & (raw_volc_r > 1380.0)).astype(np.uint8)
    height_studs = np.where(water_mask > 0, np.minimum(height_studs, -30.0), height_studs)
    height_studs = np.where((water_mask == 0) & (r_eff >= 415.0), np.maximum(height_studs, -22.5), height_studs)
    height_studs = np.clip(height_studs, HEIGHT_MIN_STUDS + 2.0, HEIGHT_MAX_STUDS - 2.0)

    major_road_paint = np.clip(1.0 - (dist_major - 3.2) / 2.2, 0.0, 1.0) * outside_volcano * not_in_gorge
    (OUT_DIR / "poi_anchors.json").write_text(json.dumps(meta, indent=2), encoding="utf-8")

    dz_dy, dz_dx = np.gradient(height_studs, VOXEL_STUDS)
    slope_deg = np.degrees(np.arctan(np.hypot(dz_dx, dz_dy)))

    volc_water_cells = int(np.sum((water_mask > 0) & (raw_volc_r <= 1380.0)))
    dropped_voxel_water = int(np.sum((water_mask > 0) & (np.floor(height_studs * 0.25) >= -7)))
    w_bool = water_mask > 0
    dilated = w_bool.copy()
    for dy_s in (-1, 0, 1):
        for dx_s in (-1, 0, 1):
            if dy_s == 0 and dx_s == 0:
                continue
            dilated |= np.roll(np.roll(w_bool, dy_s, axis=0), dx_s, axis=1)
    shore_ring = dilated & (~w_bool)
    shore_ring[0, :] = shore_ring[-1, :] = shore_ring[:, 0] = shore_ring[:, -1] = False
    exposed_blob_edges = int(np.sum(shore_ring & (height_studs < WATER_LEVEL_STUDS)))
    dry_z_rows = int(np.sum(np.sum(w_bool, axis=1) == 0))

    volcano_peak = float(height_studs[raw_volc_r < 1450.0].max())
    caldera_min = float(height_studs[raw_volc_r < 320.0].min())
    major_road_eval = (dist_major <= 3.0) & (dist_ciliwung >= 32.0) & (raw_volc_r >= 1520.0) & (~underpass_sculpt_mask)
    breach_trail_eval = (np.abs(vd_x) <= 22.0) & (zs_world >= -1890.0) & (zs_world <= -860.0)
    major_road_p99 = float(np.percentile(slope_deg[major_road_eval], 99.0))
    south_breach_p99 = float(np.percentile(slope_deg[breach_trail_eval], 99.0))

    print(
        f"[HYDROSTATIC] water_voxels={int(water_mask.sum())} volc_water={volc_water_cells} "
        f"dropped_voxel_water={dropped_voxel_water} exposed_blob_edges={exposed_blob_edges} dry_z_rows={dry_z_rows}"
    )
    print(
        f"[GEOLOGY_SPEC] volcano_peak={volcano_peak:.1f} st caldera_min={caldera_min:.1f} st "
        f"major_road_p99={major_road_p99:.2f} deg south_breach_p99={south_breach_p99:.2f} deg"
    )
    assert volc_water_cells == 0, f"Found {volc_water_cells} water cells inside volcano domain!"
    assert dropped_voxel_water == 0, f"Found {dropped_voxel_water} water columns >= WATER_VY (-28 studs)!"
    assert exposed_blob_edges == 0, f"Found {exposed_blob_edges} shore pixels below WATER_LEVEL_STUDS (-24.0)!"
    assert dry_z_rows == 0, f"River dammed across {dry_z_rows} Z-rows!"
    assert volcano_peak >= 295.0, f"Volcano peak {volcano_peak:.1f} < 295.0 studs!"
    assert caldera_min <= -14.0, f"Caldera floor {caldera_min:.1f} > -14.0 studs!"
    assert major_road_p99 < 16.0, f"Major road P99 slope {major_road_p99:.2f} >= 16.0 deg!"
    assert south_breach_p99 < 16.0, f"South Breach trail P99 slope {south_breach_p99:.2f} >= 16.0 deg!"

    canopy_noise = fbm_noise_2d(31827, [(10, 0.65), (26, 0.35)])
    mat_id = np.where((canopy_noise > 0.14) & (flow_map < 0.18), MAT_GRASS, MAT_LEAFY_GRASS).astype(np.uint8)

    minor_paint = (dist_minor <= 2.3) & (outside_volcano > 0.5) & (dist_ciliwung > 13.0)
    mat_id = np.where((dep_map > 0.36) | minor_paint, MAT_GROUND, mat_id)
    mat_id = np.where((flow_map > 0.22) | ((dist_ciliwung <= 13.5) & (height_studs < -6.0)), MAT_MUD, mat_id)
    mat_id = np.where((slope_deg >= 25.0) | (wear_map > 0.44), MAT_ROCK, mat_id)

    in_volcano = r_eff <= 1360.0
    mat_id = np.where(in_volcano & ((height_studs > 52.0) | (slope_deg >= 18.0) | (r_eff <= 860.0)), MAT_BASALT, mat_id)
    lava_veins = (
        ((r_eff <= 350.0) & ((flow_map > 0.16) | (volc_turb > 0.025) | (raw_volc_r <= 115.0)))
        | ((r_eff <= 980.0) & (flow_map > 0.30) & (wear_map > 0.36))
    )
    mat_id = np.where(lava_veins, MAT_CRACKED_LAVA, mat_id)
    # Keep grass/foliage on the tunnel earth roof except at the West/East U-turn cross-roads (u1 in [16..58] and [298..340])
    s1_uturn_cross = ((u1 >= 16.0) & (u1 <= 58.0)) | ((u1 >= 298.0) & (u1 <= 340.0))
    s1_roof_green = (u1 >= 4.0) & (u1 <= s1_len - 4.0) & (abs_v1 <= 52.0) & (~s1_uturn_cross)
    mat_id = np.where((major_road_paint > 0.45) & (~s1_roof_green), MAT_ASPHALT, mat_id)
    mat_id = np.where(s1_uturn_cross & (abs_v1 <= 62.0), MAT_ASPHALT, mat_id)
    mat_id = np.where(pad_cobble_mask > 0.5, MAT_COBBLESTONE, mat_id)

    final_norm = np.clip((height_studs - HEIGHT_MIN_STUDS) / HEIGHT_SPAN_STUDS, 0.0, 1.0)
    write_png_u16(OUT_DIR / "jaksel_final_height_2k.png", np.round(final_norm * 65535.0).astype(np.uint16))
    write_png_u8(OUT_DIR / "jaksel_final_matid_2k.png", mat_id)
    np.savez_compressed(
        OUT_DIR / "jaksel_final_2k.npz",
        height_studs=height_studs.astype(np.float32),
        mat_id=mat_id,
        water_mask=water_mask,
    )

    preview_path = OUT_DIR / "jaksel_gaea_preview_1k.png"
    render_shaded_preview(height_studs, mat_id, water_mask, meta["pois"], preview_path)
    write_luau_terrain_data(height_studs, meta)

    unique_mats, mat_counts = np.unique(mat_id, return_counts=True)
    pct = {int(k): round(float(c) * 100.0 / (GRID_RES * GRID_RES), 2) for k, c in zip(unique_mats, mat_counts)}
    print(f"[FINAL] Studs min={height_studs.min():.1f} max={height_studs.max():.1f}, max_slope={slope_deg.max():.1f} deg")
    print(f"[FINAL] Material distribution (%): {pct}, water_voxels={int(water_mask.sum())}")
    print(f"[FINAL] Preview written to {preview_path}")


if __name__ == "__main__":
    main()
