#!/usr/bin/env python3
"""Generate a self-contained static HTML map inspector for Jakarta roads and tollways."""

from __future__ import annotations

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ROAD_DATA_PATH = ROOT / "src" / "shared" / "survival" / "JakartaRoadNetworkData.luau"
SPLINE_DATA_PATH = ROOT / "src" / "shared" / "survival" / "HighwaySplineData.luau"
CITY_PLAN_PATH = ROOT / "tools" / "terrain-pipeline" / "work" / "jaksel_city_plan.json"
MONSTER_CONFIG_PATH = ROOT / "src" / "shared" / "survival" / "MonsterConfig.luau"
OUTPUT_HTML_PATH = ROOT / "tools" / "terrain-pipeline" / "work" / "jakarta_road_inspector.html"


def parse_road_network_luau(source: str) -> dict[str, object]:
    roads: list[dict[str, object]] = []
    road_block_re = re.compile(
        r"WayId\s*=\s*(\d+),\s*Highway\s*=\s*\"([^\"]+)\",\s*WidthStuds\s*=\s*(\d+),\s*(?:IsBridge\s*=\s*(true|false),\s*)?Points\s*=\s*table\.freeze\(\{(.*?)\}\)",
        re.DOTALL,
    )
    vec2_re = re.compile(r"Vector2\.new\(\s*(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)\s*\)")

    for way_id, highway, width_studs, is_bridge, pts_body in road_block_re.findall(source):
        points = [[float(x), float(z)] for x, z in vec2_re.findall(pts_body)]
        if len(points) >= 2:
            roads.append(
                {
                    "id": int(way_id),
                    "hw": highway,
                    "w": int(width_studs),
                    "bridge": is_bridge == "true",
                    "pts": points,
                }
            )

    railways: list[dict[str, object]] = []
    rail_block_re = re.compile(
        r"WayId\s*=\s*(\d+),\s*Railway\s*=\s*\"([^\"]+)\",\s*Points\s*=\s*table\.freeze\(\{(.*?)\}\)",
        re.DOTALL,
    )
    for way_id, rail_type, pts_body in rail_block_re.findall(source):
        points = [[float(x), float(z)] for x, z in vec2_re.findall(pts_body)]
        if len(points) >= 2:
            railways.append(
                {
                    "id": int(way_id),
                    "type": rail_type,
                    "pts": points,
                }
            )

    toll_re = re.compile(
        r"A\s*=\s*Vector2\.new\(\s*(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)\s*\),\s*"
        r"B\s*=\s*Vector2\.new\(\s*(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)\s*\)"
        r"(?:,\s*Layer\s*=\s*(-?\d+))?"
    )
    toll_segments = [
        {
            "a": [float(ax), float(az)],
            "b": [float(bx), float(bz)],
            "layer": int(layer) if layer else 0,
        }
        for ax, az, bx, bz, layer in toll_re.findall(source)
    ]

    junctions: list[list[float]] = []
    junctions_match = re.search(r"FourWayJunctions\s*=\s*table\.freeze\(\{(.*?)\}\)", source, re.DOTALL)
    if junctions_match:
        junctions = [[float(x), float(z)] for x, z in vec2_re.findall(junctions_match.group(1))]

    return {
        "roads": roads,
        "railways": railways,
        "tollSegments": toll_segments,
        "junctions": junctions,
    }


def parse_highway_splines_luau(source: str) -> list[dict[str, object]]:
    seg_re = re.compile(
        r"Pos\s*=\s*Vector3\.new\(\s*(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)\s*\).*?"
        r"YawRad\s*=\s*(-?\d+(?:\.\d+)?).*?"
        r"Length\s*=\s*(-?\d+(?:\.\d+)?).*?"
        r"Layer\s*=\s*(-?\d+).*?"
        r"IsBridge\s*=\s*(true|false).*?"
        r"IsLink\s*=\s*(true|false)"
    )
    segments: list[dict[str, object]] = []
    for idx, (x, y, z, yaw, length, layer, is_bridge, is_link) in enumerate(seg_re.findall(source), start=1):
        segments.append(
            {
                "idx": idx,
                "x": float(x),
                "y": float(y),
                "z": float(z),
                "yaw": float(yaw),
                "len": float(length),
                "layer": int(layer),
                "bridge": is_bridge == "true",
                "link": is_link == "true",
            }
        )
    return segments


def parse_monster_spawns_luau(source: str) -> list[dict[str, object]]:
    spawns: list[dict[str, object]] = []
    block_re = re.compile(
        r'Id\s*=\s*"([^"]+)",\s*SpeciesId\s*=\s*"([^"]+)",.*?WorldPos\s*=\s*Vector3\.new\(\s*(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)\s*\),\s*PatrolRadius\s*=\s*(-?\d+(?:\.\d+)?)',
        re.DOTALL,
    )
    for sp_id, species, x, _y, z, radius in block_re.findall(source):
        spawns.append(
            {
                "id": sp_id,
                "species": species,
                "x": float(x),
                "z": float(z),
                "r": float(radius),
            }
        )
    return spawns


def load_city_structures() -> list[dict[str, object]]:
    if not CITY_PLAN_PATH.exists():
        return []
    plan = json.loads(CITY_PLAN_PATH.read_text(encoding="utf-8"))
    out: list[dict[str, object]] = []
    for s in plan.get("structures", []):
        out.append(
            {
                "k": s["Key"],
                "x": float(s["X"]),
                "z": float(s["Z"]),
                "d": s.get("DistrictId", ""),
            }
        )
    return out


def build_html(
    road_data: dict[str, object],
    spline_segments: list[dict[str, object]],
    city_structures: list[dict[str, object]] | None = None,
    monster_spawns: list[dict[str, object]] | None = None,
) -> str:
    payload_json = json.dumps(
        {
            "roads": road_data["roads"],
            "railways": road_data.get("railways", []),
            "tollSegments": road_data["tollSegments"],
            "junctions": road_data["junctions"],
            "splines": spline_segments,
            "structures": city_structures or [],
            "monsterSpawns": monster_spawns or [],
            "shelterPoly": [
                [130.0, 2650.0], [-130.0, 2650.0], [-130.0, 2838.0], [-760.0, 2802.0],
                [-1235.0, 2758.0], [-1310.0, 2758.0], [-1655.0, 2746.0], [-2005.0, 3122.0],
                [-1748.0, 3532.0], [-1156.0, 3874.0], [-1124.0, 3906.0], [-1120.0, 3948.0],
                [-1140.0, 4008.0], [-1168.0, 4072.0], [-225.0, 4062.0], [-15.0, 4020.0],
                [52.0, 3695.0], [168.0, 3490.0], [52.0, 3345.0], [104.0, 2910.0], [130.0, 2910.0],
            ],
            "shelterShops": [
                {"name": "Iron Wall Munitions Shop", "x": -390.0, "z": 2920.0},
                {"name": "Tactical Ordnance & Grenadier", "x": -620.0, "z": 3090.0},
                {"name": "Salvage & Trophy Exchange", "x": -970.0, "z": 2970.0},
                {"name": "West Avenue Triage Clinic", "x": -1280.0, "z": 2910.0},
                {"name": "South Bazaar Apothecary", "x": -600.0, "z": 3710.0},
                {"name": "West District Weaponsmith", "x": -1410.0, "z": 3180.0},
                {"name": "Central Market Forge", "x": -840.0, "z": 3380.0},
                {"name": "SHD Tactical Armory", "x": -310.0, "z": 3440.0},
                {"name": "Wall Warden Garrison HQ", "x": -190.0, "z": 3100.0},
                {"name": "West Gate Convoy Dispatch", "x": -1252.0, "z": 2796.0},
            ],
            "customFlyovers": [
                {"name": "Site 3 Overpass (Jl. Kesehatan)", "x": 3631.85, "z": 2995.9},
                {"name": "Site 4 Tapal Kuda (Lenteng Agung)", "x": -3595.0, "z": 2010.0},
            ],
        },
        separators=(",", ":"),
    )

    return f"""<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Jakarta Road and Tollway Map Inspector</title>
<style>
  :root {{
    --bg: #0f1419;
    --panel: #161c24;
    --border: #28323e;
    --text: #e6edf3;
    --muted: #9aa7b4;
    --accent: #3b82f6;
  }}
  * {{ box-sizing: border-box; }}
  html, body {{ margin: 0; padding: 0; height: 100%; background: var(--bg); color: var(--text); font-family: system-ui, -apple-system, Segoe UI, Roboto, sans-serif; font-size: 14px; line-height: 1.45; }}
  .layout {{ display: flex; height: 100vh; width: 100vw; overflow: hidden; }}
  .sidebar {{ width: 320px; flex-shrink: 0; background: var(--panel); border-right: 1px solid var(--border); padding: 18px; display: flex; flex-direction: column; gap: 16px; overflow-y: auto; }}
  .title {{ font-size: 18px; font-weight: 700; margin: 0; }}
  .subtitle {{ color: var(--muted); font-size: 14px; margin: 4px 0 0; }}
  .card {{ background: #11161d; border: 1px solid var(--border); border-radius: 8px; padding: 12px; display: flex; flex-direction: column; gap: 10px; }}
  label {{ display: block; font-weight: 600; margin-bottom: 6px; font-size: 14px; }}
  input[type="text"] {{ width: 100%; min-height: 44px; padding: 8px 12px; border-radius: 6px; border: 1px solid var(--border); background: var(--bg); color: var(--text); font-size: 14px; }}
  input[type="text"]:focus-visible, button:focus-visible {{ outline: 2px solid var(--accent); outline-offset: 2px; }}
  .btn-row {{ display: flex; gap: 8px; }}
  button {{ min-height: 44px; padding: 8px 14px; border-radius: 6px; border: 1px solid var(--border); background: #1e2631; color: var(--text); font-size: 14px; font-weight: 600; cursor: pointer; flex: 1; }}
  button.primary {{ background: var(--accent); border-color: var(--accent); color: #ffffff; }}
  button:hover {{ filter: brightness(1.1); }}
  .toggle {{ display: flex; align-items: center; gap: 10px; min-height: 36px; cursor: pointer; font-weight: 500; margin: 0; }}
  .toggle input {{ width: 18px; height: 18px; accent-color: var(--accent); }}
  .swatch {{ width: 12px; height: 12px; border-radius: 3px; flex-shrink: 0; }}
  .stats {{ font-size: 14px; color: var(--muted); display: grid; grid-template-columns: 1fr auto; gap: 4px 8px; }}
  .stats strong {{ color: var(--text); text-align: right; }}
  .canvas-wrap {{ position: relative; flex: 1; overflow: hidden; }}
  canvas {{ display: block; width: 100%; height: 100%; cursor: grab; }}
  canvas:active {{ cursor: grabbing; }}
  .hud {{ position: absolute; left: 16px; bottom: 16px; background: rgba(22, 28, 36, 0.92); border: 1px solid var(--border); border-radius: 8px; padding: 10px 14px; pointer-events: none; min-width: 240px; }}
  .hud-line {{ font-size: 14px; color: var(--text); }}
  .hud-muted {{ font-size: 13px; color: var(--muted); }}
  @media (max-width: 768px) {{
    .layout {{ flex-direction: column; }}
    .sidebar {{ width: 100%; height: 42vh; border-right: 0; border-bottom: 1px solid var(--border); }}
  }}
</style>
</head>
<body>
<div class="layout">
  <aside class="sidebar">
    <div>
      <h1 class="title">Jakarta Road Inspector</h1>
      <p class="subtitle">Static 1:1 preview (8192 x 8192 studs)</p>
    </div>

    <div class="card">
      <div>
        <label for="searchWay">Find WayId or Highway</label>
        <input id="searchWay" type="text" placeholder="Example: 10700805 or primary">
      </div>
      <div class="btn-row">
        <button id="btnSearch" class="primary" type="button">Focus Match</button>
        <button id="btnClear" type="button">Clear</button>
      </div>
    </div>

    <div class="card">
      <label class="toggle"><input type="checkbox" id="chkSurface24" checked><span class="swatch" style="background:#94a3b8"></span>Surface Roads 24st</label>
      <label class="toggle"><input type="checkbox" id="chkSurface18" checked><span class="swatch" style="background:#475569"></span>Surface Roads 18st</label>
      <label class="toggle"><input type="checkbox" id="chkFlyovers" checked><span class="swatch" style="background:#ec4899"></span>Non-Toll Flyovers (Bridge)</label>
      <label class="toggle"><input type="checkbox" id="chkRailways" checked><span class="swatch" style="background:#ef4444"></span>Railways (KRL Corridor)</label>
      <label class="toggle"><input type="checkbox" id="chkToll0" checked><span class="swatch" style="background:#f59e0b"></span>Tollway Layer 0 (At-Grade)</label>
      <label class="toggle"><input type="checkbox" id="chkToll1" checked><span class="swatch" style="background:#06b6d4"></span>Tollway Layer 1+ (Elevated)</label>
      <label class="toggle"><input type="checkbox" id="chkTollNeg" checked><span class="swatch" style="background:#a855f7"></span>Tollway Layer -1 (Tunnel)</label>
      <label class="toggle"><input type="checkbox" id="chkClearance" checked><span class="swatch" style="background:rgba(245,158,11,0.35)"></span>30st At-Grade Clearance</label>
      <label class="toggle"><input type="checkbox" id="chkJunctions" checked><span class="swatch" style="background:#22c55e"></span>Four-Way Junctions</label>
      <label class="toggle"><input type="checkbox" id="chkBuildings" checked><span class="swatch" style="background:#fb923c"></span>Buildings &amp; Houses</label>
      <label class="toggle"><input type="checkbox" id="chkNature" checked><span class="swatch" style="background:#4ade80"></span>Trees &amp; Bushes</label>
      <label class="toggle"><input type="checkbox" id="chkProps" checked><span class="swatch" style="background:#cbd5e1"></span>Street Cover &amp; Portals</label>
      <label class="toggle"><input type="checkbox" id="chkMonsters" checked><span class="swatch" style="background:#f43f5e"></span>Monster Spawn Points</label>
      <label class="toggle"><input type="checkbox" id="chkZones" checked><span class="swatch" style="background:#64748b"></span>Ring Zone Boundaries</label>
    </div>

    <div class="card">
      <div class="btn-row">
        <button id="btnZoomIn" type="button">Zoom In</button>
        <button id="btnZoomOut" type="button">Zoom Out</button>
        <button id="btnReset" type="button">Reset View</button>
      </div>
      <div class="stats" id="statsBox"></div>
    </div>
  </aside>

  <main class="canvas-wrap">
    <canvas id="mapCanvas"></canvas>
    <div class="hud" id="hudBox">
      <div class="hud-line" id="hudCoord">Cursor: (0.0, 0.0) studs</div>
      <div class="hud-muted" id="hudHover">Hover near any road, tollway, or junction</div>
    </div>
  </main>
</div>

<script>
const DATA = {payload_json};
const canvas = document.getElementById("mapCanvas");
const ctx = canvas.getContext("2d");
const hudCoord = document.getElementById("hudCoord");
const hudHover = document.getElementById("hudHover");
const statsBox = document.getElementById("statsBox");
const searchInput = document.getElementById("searchWay");

const checks = {{
  s24: document.getElementById("chkSurface24"),
  s18: document.getElementById("chkSurface18"),
  fly: document.getElementById("chkFlyovers"),
  rail: document.getElementById("chkRailways"),
  t0: document.getElementById("chkToll0"),
  t1: document.getElementById("chkToll1"),
  tNeg: document.getElementById("chkTollNeg"),
  clr: document.getElementById("chkClearance"),
  junc: document.getElementById("chkJunctions"),
  bldg: document.getElementById("chkBuildings"),
  nat: document.getElementById("chkNature"),
  prop: document.getElementById("chkProps"),
  mon: document.getElementById("chkMonsters"),
  zon: document.getElementById("chkZones"),
}};

let camX = 0;
let camZ = 0;
let zoom = 0.085;
let highlightedIds = new Set();
let dragging = false;
let lastMouse = {{ x: 0, y: 0 }};

function worldToScreen(wx, wz) {{
  return {{
    x: canvas.width * 0.5 + (wx - camX) * zoom,
    y: canvas.height * 0.5 + (wz - camZ) * zoom,
  }};
}}

function screenToWorld(sx, sy) {{
  return {{
    x: (sx - canvas.width * 0.5) / zoom + camX,
    z: (sy - canvas.height * 0.5) / zoom + camZ,
  }};
}}

function distPointToSeg(px, pz, ax, az, bx, bz) {{
  const dx = bx - ax;
  const dz = bz - az;
  const lenSq = dx * dx + dz * dz;
  if (lenSq < 1e-6) return Math.hypot(px - ax, pz - az);
  const t = Math.max(0, Math.min(1, ((px - ax) * dx + (pz - az) * dz) / lenSq));
  return Math.hypot(px - (ax + t * dx), pz - (az + t * dz));
}}

function resize() {{
  const rect = canvas.parentElement.getBoundingClientRect();
  canvas.width = Math.max(1, Math.floor(rect.width));
  canvas.height = Math.max(1, Math.floor(rect.height));
  draw();
}}

function draw() {{
  ctx.fillStyle = "#0f1419";
  ctx.fillRect(0, 0, canvas.width, canvas.height);

  // Gridlines every 1024 studs
  ctx.strokeStyle = "#1b242e";
  ctx.lineWidth = 1;
  for (let g = -4096; g <= 4096; g += 1024) {{
    const p1 = worldToScreen(g, -4096);
    const p2 = worldToScreen(g, 4096);
    ctx.beginPath(); ctx.moveTo(p1.x, p1.y); ctx.lineTo(p2.x, p2.y); ctx.stroke();
    const q1 = worldToScreen(-4096, g);
    const q2 = worldToScreen(4096, g);
    ctx.beginPath(); ctx.moveTo(q1.x, q1.y); ctx.lineTo(q2.x, q2.y); ctx.stroke();
  }}

  // World bounds
  const tl = worldToScreen(-4096, -4096);
  const br = worldToScreen(4096, 4096);
  ctx.strokeStyle = "#334155";
  ctx.lineWidth = 2;
  ctx.strokeRect(tl.x, tl.y, br.x - tl.x, br.y - tl.y);

  // Ring zone boundaries
  if (checks.zon.checked) {{
    ctx.save();
    ctx.strokeStyle = "rgba(148, 163, 184, 0.45)";
    ctx.lineWidth = 1.5;
    ctx.setLineDash([8, 6]);
    for (const zLine of [750, -1400]) {{
      const p1 = worldToScreen(-4096, zLine);
      const p2 = worldToScreen(4096, zLine);
      ctx.beginPath(); ctx.moveTo(p1.x, p1.y); ctx.lineTo(p2.x, p2.y); ctx.stroke();
    }}
    ctx.setLineDash([]);
    if (DATA.shelterPoly && DATA.shelterPoly.length > 2) {{
      ctx.strokeStyle = "#38bdf8";
      ctx.lineWidth = 2.8;
      ctx.beginPath();
      DATA.shelterPoly.forEach((pt, idx) => {{
        const sp = worldToScreen(pt[0], pt[1]);
        if (idx === 0) ctx.moveTo(sp.x, sp.y);
        else ctx.lineTo(sp.x, sp.y);
      }});
      ctx.closePath();
      ctx.stroke();
    }}
    if (DATA.shelterShops) {{
      ctx.fillStyle = "#facc15";
      for (const sh of DATA.shelterShops) {{
        const sp = worldToScreen(sh.x, sh.z);
        const sz = Math.max(4.5, 14 * zoom);
        ctx.fillRect(sp.x - sz * 0.5, sp.y - sz * 0.5, sz, sz);
      }}
    }}
    const smTL = worldToScreen(2022, 406);
    const smBR = worldToScreen(2362, 746);
    ctx.strokeStyle = "#f59e0b";
    ctx.strokeRect(smTL.x, smTL.y, smBR.x - smTL.x, smBR.y - smTL.y);
    ctx.restore();
  }}

  // At-grade 30st clearance band
  if (checks.clr.checked && checks.t0.checked) {{
    ctx.strokeStyle = "rgba(245, 158, 11, 0.22)";
    ctx.lineCap = "round";
    ctx.lineWidth = Math.max(2, 60 * zoom);
    for (const seg of DATA.tollSegments) {{
      if (seg.layer !== 0) continue;
      const a = worldToScreen(seg.a[0], seg.a[1]);
      const b = worldToScreen(seg.b[0], seg.b[1]);
      ctx.beginPath(); ctx.moveTo(a.x, a.y); ctx.lineTo(b.x, b.y); ctx.stroke();
    }}
  }}

  // Surface roads (ground)
  ctx.lineCap = "round";
  ctx.lineJoin = "round";
  for (const r of DATA.roads) {{
    if (r.bridge) continue;
    const isWide = r.w >= 24;
    if (isWide && !checks.s24.checked) continue;
    if (!isWide && !checks.s18.checked) continue;
    const isHit = highlightedIds.has(r.id);
    ctx.strokeStyle = isHit ? "#3b82f6" : (isWide ? "#94a3b8" : "#475569");
    ctx.lineWidth = Math.max(isHit ? 3.5 : 1.2, r.w * zoom * (isHit ? 1.4 : 0.75));
    ctx.beginPath();
    r.pts.forEach((pt, idx) => {{
      const s = worldToScreen(pt[0], pt[1]);
      if (idx === 0) ctx.moveTo(s.x, s.y);
      else ctx.lineTo(s.x, s.y);
    }});
    ctx.stroke();
  }}

  // Railways (KRL tracks)
  if (checks.rail.checked) {{
    ctx.save();
    ctx.strokeStyle = "#ef4444";
    ctx.lineWidth = Math.max(2.0, 10 * zoom);
    ctx.setLineDash([6, 4]);
    for (const rail of DATA.railways) {{
      ctx.beginPath();
      rail.pts.forEach((pt, idx) => {{
        const s = worldToScreen(pt[0], pt[1]);
        if (idx === 0) ctx.moveTo(s.x, s.y);
        else ctx.lineTo(s.x, s.y);
      }});
      ctx.stroke();
    }}
    ctx.restore();
  }}

  // Non-toll flyovers (bridge=yes) + Site 3 / Site 4 custom flyovers
  if (checks.fly.checked) {{
    for (const r of DATA.roads) {{
      if (!r.bridge) continue;
      const isHit = highlightedIds.has(r.id);
      ctx.strokeStyle = isHit ? "#3b82f6" : "#ec4899";
      ctx.lineWidth = Math.max(2.6, r.w * zoom * 0.9);
      ctx.beginPath();
      r.pts.forEach((pt, idx) => {{
        const s = worldToScreen(pt[0], pt[1]);
        if (idx === 0) ctx.moveTo(s.x, s.y);
        else ctx.lineTo(s.x, s.y);
      }});
      ctx.stroke();
    }}
    ctx.fillStyle = "#ec4899";
    for (const cf of DATA.customFlyovers) {{
      const p = worldToScreen(cf.x, cf.z);
      const rad = Math.max(5, 14 * zoom);
      ctx.beginPath(); ctx.arc(p.x, p.y, rad, 0, Math.PI * 2); ctx.fill();
    }}
  }}

  // Tollway segments from RoadNetworkData
  for (const seg of DATA.tollSegments) {{
    if (seg.layer === 0 && !checks.t0.checked) continue;
    if (seg.layer >= 1 && !checks.t1.checked) continue;
    if (seg.layer <= -1 && !checks.tNeg.checked) continue;
    ctx.strokeStyle = seg.layer >= 1 ? "#06b6d4" : (seg.layer <= -1 ? "#a855f7" : "#f59e0b");
    ctx.lineWidth = Math.max(2.2, 24 * zoom);
    const a = worldToScreen(seg.a[0], seg.a[1]);
    const b = worldToScreen(seg.b[0], seg.b[1]);
    ctx.beginPath(); ctx.moveTo(a.x, a.y); ctx.lineTo(b.x, b.y); ctx.stroke();
  }}

  // Elevated pier markers from HighwaySplineData
  if (checks.t1.checked) {{
    ctx.fillStyle = "#67e8f9";
    for (const sp of DATA.splines) {{
      if ((sp.layer >= 1 || sp.bridge) && sp.idx % 2 === 0) {{
        const p = worldToScreen(sp.x, sp.z);
        const rad = Math.max(2, 6 * zoom);
        ctx.beginPath(); ctx.arc(p.x, p.y, rad, 0, Math.PI * 2); ctx.fill();
      }}
    }}
  }}

  // Four-way junctions
  if (checks.junc.checked) {{
    ctx.fillStyle = "#22c55e";
    for (const j of DATA.junctions) {{
      const p = worldToScreen(j[0], j[1]);
      const sz = Math.max(5, 16 * zoom);
      ctx.fillRect(p.x - sz * 0.5, p.y - sz * 0.5, sz, sz);
    }}
  }}

  // City structures (buildings, nature, street cover)
  const BUILDING_COLORS = {{
    SimatupangGlassTower: "#38bdf8",
    SimatupangTower_V2: "#38bdf8",
    SimatupangTower_V3: "#38bdf8",
    SimatupangMidOffice: "#60a5fa",
    SimatupangMidOffice_V2: "#60a5fa",
    SimatupangMidOffice_V3: "#60a5fa",
    RukoRollingDoor_Enterable: "#f59e0b",
    Ruko_V2: "#f59e0b",
    RukoRowBlock_Closed: "#d97706",
    KampungHouse_Breached: "#fb923c",
    KampungHouse_V2: "#fb923c",
    KampungHouse_V3: "#fb923c",
    KampungHouse_V4: "#fb923c",
    KampungClusterBlock: "#ea580c",
    Ring3ScorchedShell: "#b91c1c",
  }};
  const NATURE_KEYS = new Set(["TropicalBanyanTree", "TropicalBanyanTree_V2", "TropicalTrembesi_V3", "TropicalKapokPalm_V4", "TropicalUnderbrushCluster", "TropicalUnderbrush_V2", "TropicalUnderbrush_V3", "TropicalUnderbrush_V4"]);
  for (const s of DATA.structures) {{
    const isNat = NATURE_KEYS.has(s.k);
    const bColor = BUILDING_COLORS[s.k];
    if (isNat && !checks.nat.checked) continue;
    if (bColor && !checks.bldg.checked) continue;
    if (!isNat && !bColor && !checks.prop.checked) continue;
    const p = worldToScreen(s.x, s.z);
    if (isNat) {{
      ctx.fillStyle = s.k === "TropicalBanyanTree" ? "#22c55e" : "#15803d";
      const rad = Math.max(1.8, (s.k === "TropicalBanyanTree" ? 5 : 4) * zoom);
      ctx.beginPath(); ctx.arc(p.x, p.y, rad, 0, Math.PI * 2); ctx.fill();
    }} else if (bColor) {{
      ctx.fillStyle = bColor;
      const sz = Math.max(2.6, (s.k.startsWith("Simatupang") ? 20 : 13) * zoom);
      ctx.fillRect(p.x - sz * 0.5, p.y - sz * 0.5, sz, sz);
    }} else {{
      ctx.fillStyle = "#cbd5e1";
      const sz = Math.max(1.6, 7 * zoom);
      ctx.fillRect(p.x - sz * 0.5, p.y - sz * 0.5, sz, sz);
    }}
  }}

  // Monster spawn points
  if (checks.mon.checked) {{
    if (DATA.shelterShops) {{
    for (const sh of DATA.shelterShops) {{
      const d = Math.hypot(w.x - sh.x, w.z - sh.z);
      if (d < bestDist * 1.4) {{
        bestDist = d;
        bestText = `Shelter Shop: ${{sh.name}} (${{sh.x.toFixed(0)}}, ${{sh.z.toFixed(0)}})`;
      }}
    }}
  }}
  for (const m of DATA.monsterSpawns) {{
      const p = worldToScreen(m.x, m.z);
      ctx.strokeStyle = "rgba(244, 63, 94, 0.45)";
      ctx.lineWidth = 1.2;
      ctx.beginPath(); ctx.arc(p.x, p.y, Math.max(5, m.r * zoom), 0, Math.PI * 2); ctx.stroke();
      ctx.fillStyle = "#f43f5e";
      ctx.beginPath(); ctx.arc(p.x, p.y, Math.max(3.5, 9 * zoom), 0, Math.PI * 2); ctx.fill();
    }}
  }}
}}

function updateStats() {{
  const flyCount = DATA.roads.filter((r) => r.bridge).length + DATA.customFlyovers.length;
  const natCount = DATA.structures.filter((s) => s.k.startsWith("Tropical")).length;
  const bldgCount = DATA.structures.filter((s) => s.k.startsWith("Simatupang") || s.k.startsWith("Ruko") || s.k.startsWith("Kampung") || s.k === "Ring3ScorchedShell").length;
  const propCount = DATA.structures.length - natCount - bldgCount;
  statsBox.innerHTML = `
    <span>Surface Roads</span><strong>${{DATA.roads.length}}</strong>
    <span>Non-Toll Flyovers</span><strong>${{flyCount}}</strong>
    <span>Railways</span><strong>${{DATA.railways.length}}</strong>
    <span>Toll Segments</span><strong>${{DATA.tollSegments.length}}</strong>
    <span>4-Way Junctions</span><strong>${{DATA.junctions.length}}</strong>
    <span>Buildings &amp; Houses</span><strong>${{bldgCount}}</strong>
    <span>Trees &amp; Bushes</span><strong>${{natCount}}</strong>
    <span>Street Cover &amp; Props</span><strong>${{propCount}}</strong>
    <span>Monster Spawns</span><strong>${{DATA.monsterSpawns.length}}</strong>
  `;
}}

function runSearch() {{
  const q = searchInput.value.trim().toLowerCase();
  highlightedIds.clear();
  if (!q) {{ draw(); return; }}
  let sumX = 0, sumZ = 0, count = 0;
  for (const r of DATA.roads) {{
    if (String(r.id) === q || r.hw.toLowerCase().includes(q)) {{
      highlightedIds.add(r.id);
      for (const pt of r.pts) {{ sumX += pt[0]; sumZ += pt[1]; count++; }}
    }}
  }}
  if (count > 0) {{
    camX = sumX / count;
    camZ = sumZ / count;
    if (highlightedIds.size <= 3) zoom = Math.max(zoom, 0.45);
  }}
  draw();
}}

canvas.addEventListener("mousedown", (e) => {{
  dragging = true;
  lastMouse = {{ x: e.clientX, y: e.clientY }};
}});
window.addEventListener("mouseup", () => {{ dragging = false; }});
window.addEventListener("mousemove", (e) => {{
  const rect = canvas.getBoundingClientRect();
  const sx = e.clientX - rect.left;
  const sy = e.clientY - rect.top;
  if (dragging) {{
    camX -= (e.clientX - lastMouse.x) / zoom;
    camZ -= (e.clientY - lastMouse.y) / zoom;
    lastMouse = {{ x: e.clientX, y: e.clientY }};
    draw();
  }}
  const w = screenToWorld(sx, sy);
  hudCoord.textContent = `Cursor: (${{w.x.toFixed(1)}}, ${{w.z.toFixed(1)}}) studs`;

  const tol = Math.max(18, 12 / zoom);
  let bestText = "Hover near any road, tollway, or junction";
  let bestDist = tol;
  for (const j of DATA.junctions) {{
    const d = Math.hypot(w.x - j[0], w.z - j[1]);
    if (d < bestDist) {{
      bestDist = d;
      bestText = `4-Way Junction at (${{j[0].toFixed(1)}}, ${{j[1].toFixed(1)}})`;
    }}
  }}
  for (const seg of DATA.tollSegments) {{
    const d = distPointToSeg(w.x, w.z, seg.a[0], seg.a[1], seg.b[0], seg.b[1]);
    if (d < bestDist) {{
      bestDist = d;
      bestText = `Tollway Segment | Layer ${{seg.layer}}`;
    }}
  }}
  for (const cf of DATA.customFlyovers) {{
    const d = Math.hypot(w.x - cf.x, w.z - cf.z);
    if (d < bestDist * 1.5) {{
      bestDist = d;
      bestText = cf.name;
    }}
  }}
  for (const rail of DATA.railways) {{
    for (let i = 0; i < rail.pts.length - 1; i++) {{
      const d = distPointToSeg(w.x, w.z, rail.pts[i][0], rail.pts[i][1], rail.pts[i + 1][0], rail.pts[i + 1][1]);
      if (d < bestDist) {{
        bestDist = d;
        bestText = `Railway ${{rail.id}} | ${{rail.type}}`;
      }}
    }}
  }}
  for (const r of DATA.roads) {{
    for (let i = 0; i < r.pts.length - 1; i++) {{
      const d = distPointToSeg(w.x, w.z, r.pts[i][0], r.pts[i][1], r.pts[i + 1][0], r.pts[i + 1][1]);
      if (d < bestDist) {{
        bestDist = d;
        bestText = `${{r.bridge ? "Flyover" : "Road"}} ${{r.id}} | ${{r.hw}} | ${{r.w}} studs`;
      }}
    }}
  }}
  if (DATA.shelterShops) {{
    for (const sh of DATA.shelterShops) {{
      const d = Math.hypot(w.x - sh.x, w.z - sh.z);
      if (d < bestDist * 1.4) {{
        bestDist = d;
        bestText = `Shelter Shop: ${{sh.name}} (${{sh.x.toFixed(0)}}, ${{sh.z.toFixed(0)}})`;
      }}
    }}
  }}
  for (const m of DATA.monsterSpawns) {{
    const d = Math.hypot(w.x - m.x, w.z - m.z);
    if (d < bestDist * 1.4) {{
      bestDist = d;
      bestText = `Monster Spawn: ${{m.species}} (${{m.id}})`;
    }}
  }}
  for (const s of DATA.structures) {{
    const d = Math.hypot(w.x - s.x, w.z - s.z);
    if (d < bestDist) {{
      bestDist = d;
      bestText = `${{s.k}} [${{s.d}}] (${{s.x.toFixed(0)}}, ${{s.z.toFixed(0)}})`;
    }}
  }}
  hudHover.textContent = bestText;
}});

canvas.addEventListener("wheel", (e) => {{
  e.preventDefault();
  const factor = e.deltaY < 0 ? 1.18 : 0.85;
  zoom = Math.max(0.03, Math.min(4.0, zoom * factor));
  draw();
}}, {{ passive: false }});

document.getElementById("btnZoomIn").onclick = () => {{ zoom = Math.min(4.0, zoom * 1.35); draw(); }};
document.getElementById("btnZoomOut").onclick = () => {{ zoom = Math.max(0.03, zoom * 0.74); draw(); }};
document.getElementById("btnReset").onclick = () => {{ camX = 0; camZ = 0; zoom = 0.085; draw(); }};
document.getElementById("btnSearch").onclick = runSearch;
document.getElementById("btnClear").onclick = () => {{ searchInput.value = ""; highlightedIds.clear(); draw(); }};
searchInput.addEventListener("keydown", (e) => {{ if (e.key === "Enter") runSearch(); }});
Object.values(checks).forEach((el) => el.addEventListener("change", draw));
window.addEventListener("resize", resize);

updateStats();
resize();
</script>
</body>
</html>
"""


def main() -> None:
    if not ROAD_DATA_PATH.exists():
        raise FileNotFoundError(f"Missing road data module: {ROAD_DATA_PATH}")
    road_data = parse_road_network_luau(ROAD_DATA_PATH.read_text(encoding="utf-8"))
    spline_segments = (
        parse_highway_splines_luau(SPLINE_DATA_PATH.read_text(encoding="utf-8"))
        if SPLINE_DATA_PATH.exists()
        else []
    )
    city_structures = load_city_structures()
    monster_spawns = (
        parse_monster_spawns_luau(MONSTER_CONFIG_PATH.read_text(encoding="utf-8"))
        if MONSTER_CONFIG_PATH.exists()
        else []
    )
    OUTPUT_HTML_PATH.parent.mkdir(parents=True, exist_ok=True)
    OUTPUT_HTML_PATH.write_text(
        build_html(road_data, spline_segments, city_structures, monster_spawns),
        encoding="utf-8",
        newline="\n",
    )
    print(
        f"Wrote {OUTPUT_HTML_PATH.relative_to(ROOT)} "
        f'({len(road_data["roads"])} roads, {len(road_data["tollSegments"])} toll segments, '
        f'{len(spline_segments)} splines, {len(road_data["junctions"])} junctions, '
        f'{len(city_structures)} structures, {len(monster_spawns)} monster spawns)'
    )


if __name__ == "__main__":
    main()
