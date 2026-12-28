"""
Fetch real-world 1:1 South Jakarta & Ciliwung Valley (TB Simatupang - Tanjung Barat - Condet)
elevation tiles (AWS Terrarium DEM) and OpenStreetMap road/river vectors (Overpass API),
then build 2048x2048 (1 px = 1 Roblox voxel = 4 studs = 1.12m -> 8192x8192 studs / 2.29km x 2.29km)
16-bit Hybrid Cataclysm base heightmap and raster masks for Gaea 2.3.1.0.
"""

from __future__ import annotations

import json
import math
import os
import struct
import urllib.parse
import urllib.request
import zlib
from pathlib import Path
from typing import Any

import numpy as np

# 1:1 South Jakarta & Ciliwung Horseshoe Box (2,293.76m x 2,293.76m = 8,192 x 8,192 studs)
# Centered on TB Simatupang - Jembatan Ciliwung Tanjung Barat - Balekambang/Condet
GRID_RES = 2048
VOXEL_STUDS = 4.0
STUD_METERS = 0.28
WORLD_STUDS = GRID_RES * VOXEL_STUDS  # 8192.0 studs
HALF_STUDS = WORLD_STUDS * 0.5  # 4096.0 studs
BOX_METERS = WORLD_STUDS * STUD_METERS  # 2293.76 meters

CENTER_LAT = -6.2980
CENTER_LON = 106.8495
LAT_SPAN = BOX_METERS / 110574.0  # ~0.020744 deg
LON_SPAN = BOX_METERS / (111320.0 * math.cos(math.radians(CENTER_LAT)))  # ~0.020731 deg

LAT_MIN = CENTER_LAT - LAT_SPAN * 0.5
LAT_MAX = CENTER_LAT + LAT_SPAN * 0.5
LON_MIN = CENTER_LON - LON_SPAN * 0.5
LON_MAX = CENTER_LON + LON_SPAN * 0.5

# Physical Roblox Y mapping stored inside 16-bit [0..1] heightfield (-80..+380 fits 11-bit q_h 0..2047 @ 0.25 st)
HEIGHT_MIN_STUDS = -80.0
HEIGHT_MAX_STUDS = 380.0
HEIGHT_SPAN_STUDS = HEIGHT_MAX_STUDS - HEIGHT_MIN_STUDS  # 460.0 studs

VOLCANO_CX = -220.0
VOLCANO_CZ = -2620.0
WATER_LEVEL_STUDS = -24.0

OUT_DIR = Path(__file__).resolve().parent / "work"


def write_png_u16(path: Path, arr_u16: np.ndarray) -> None:
    """Write a 2D uint16 numpy array as a valid 16-bit grayscale PNG (big-endian)."""
    h, w = arr_u16.shape
    be = np.asarray(arr_u16, dtype=">u2")
    raw_rows = b"".join(b"\x00" + be[y].tobytes() for y in range(h))

    def chunk(tag: bytes, data: bytes) -> bytes:
        crc = zlib.crc32(tag + data) & 0xFFFFFFFF
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)

    ihdr = struct.pack(">IIBBBBB", w, h, 16, 0, 0, 0, 0)
    idat = zlib.compress(raw_rows, level=6)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b"")
    path.write_bytes(png)


def write_png_u8(path: Path, arr_u8: np.ndarray) -> None:
    """Write a 2D uint8 grayscale or 3D RGB uint8 numpy array as PNG."""
    arr = np.ascontiguousarray(arr_u8, dtype=np.uint8)
    if arr.ndim == 2:
        h, w = arr.shape
        color_type = 0
    else:
        h, w, c = arr.shape
        color_type = 2 if c == 3 else 6
    raw_rows = b"".join(b"\x00" + arr[y].tobytes() for y in range(h))

    def chunk(tag: bytes, data: bytes) -> bytes:
        crc = zlib.crc32(tag + data) & 0xFFFFFFFF
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)

    ihdr = struct.pack(">IIBBBBB", w, h, 8, color_type, 0, 0, 0)
    idat = zlib.compress(raw_rows, level=6)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b"")
    path.write_bytes(png)


def read_png_bytes(data: bytes) -> np.ndarray:
    """Pure-stdlib + numpy PNG reader supporting 8-bit/16-bit grayscale, RGB, and RGBA."""
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError("Invalid PNG header")
    pos = 8
    w = h = bit_depth = color_type = 0
    idat_parts: list[bytes] = []
    while pos < len(data):
        length = struct.unpack(">I", data[pos : pos + 4])[0]
        tag = data[pos + 4 : pos + 8]
        chunk_data = data[pos + 8 : pos + 8 + length]
        pos += 12 + length
        if tag == b"IHDR":
            w, h, bit_depth, color_type, comp, filt, interlace = struct.unpack(">IIBBBBB", chunk_data)
            if interlace != 0:
                raise ValueError("Interlaced PNG unsupported")
        elif tag == b"IDAT":
            idat_parts.append(chunk_data)
        elif tag == b"IEND":
            break

    channels = {0: 1, 2: 3, 4: 2, 6: 4}[color_type]
    bytes_per_sample = 2 if bit_depth == 16 else 1
    bpp = channels * bytes_per_sample
    stride = w * bpp
    raw = zlib.decompress(b"".join(idat_parts))

    out = np.zeros((h, stride), dtype=np.uint8)
    idx = 0
    for y in range(h):
        ftype = raw[idx]
        row = np.frombuffer(raw, dtype=np.uint8, count=stride, offset=idx + 1).copy()
        idx += 1 + stride
        if ftype == 0:
            out[y] = row
        elif ftype == 1:
            for i in range(bpp, stride):
                row[i] = (int(row[i]) + int(row[i - bpp])) & 0xFF
            out[y] = row
        elif ftype == 2:
            prev = out[y - 1] if y > 0 else np.zeros(stride, dtype=np.uint8)
            out[y] = ((row.astype(np.int32) + prev.astype(np.int32)) & 0xFF).astype(np.uint8)
        elif ftype == 3:
            prev = out[y - 1] if y > 0 else np.zeros(stride, dtype=np.uint8)
            for i in range(stride):
                left = int(row[i - bpp]) if i >= bpp else 0
                up = int(prev[i])
                row[i] = (int(row[i]) + ((left + up) >> 1)) & 0xFF
            out[y] = row
        elif ftype == 4:
            prev = out[y - 1] if y > 0 else np.zeros(stride, dtype=np.uint8)
            for i in range(stride):
                a = int(row[i - bpp]) if i >= bpp else 0
                b = int(prev[i])
                c = int(prev[i - bpp]) if i >= bpp else 0
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                pr = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                row[i] = (int(row[i]) + pr) & 0xFF
            out[y] = row
        else:
            raise ValueError(f"Unsupported PNG filter {ftype}")

    if bit_depth == 16:
        arr16 = out.view(">u2").astype(np.uint16)
        return arr16.reshape((h, w)) if channels == 1 else arr16.reshape((h, w, channels))
    return out.reshape((h, w)) if channels == 1 else out.reshape((h, w, channels))


def latlon_to_tile(lat: float, lon: float, zoom: int) -> tuple[float, float]:
    n = 2.0 ** zoom
    xtile = (lon + 180.0) / 360.0 * n
    lat_rad = math.radians(lat)
    ytile = (1.0 - math.asinh(math.tan(lat_rad)) / math.pi) / 2.0 * n
    return xtile, ytile


def fetch_terrarium_dem(zoom: int = 15) -> np.ndarray:
    """Download AWS Terrarium elevation tiles covering our South Jakarta box and resample to 2048x2048 meters."""
    x0f, y0f = latlon_to_tile(LAT_MAX, LON_MIN, zoom)
    x1f, y1f = latlon_to_tile(LAT_MIN, LON_MAX, zoom)
    tx0, tx1 = int(math.floor(x0f)), int(math.floor(x1f))
    ty0, ty1 = int(math.floor(y0f)), int(math.floor(y1f))

    tiles_w = (tx1 - tx0 + 1) * 256
    tiles_h = (ty1 - ty0 + 1) * 256
    mosaic = np.zeros((tiles_h, tiles_w), dtype=np.float32)

    cache_dir = OUT_DIR / "tile_cache"
    cache_dir.mkdir(parents=True, exist_ok=True)

    fetched = 0
    for ty in range(ty0, ty1 + 1):
        for tx in range(tx0, tx1 + 1):
            cache_file = cache_dir / f"terrarium_{zoom}_{tx}_{ty}.png"
            if cache_file.exists():
                raw = cache_file.read_bytes()
            else:
                url = f"https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{zoom}/{tx}/{ty}.png"
                req = urllib.request.Request(url, headers={"User-Agent": "BeyondTheWall-TerrainPipeline/1.0"})
                with urllib.request.urlopen(req, timeout=20) as resp:
                    raw = resp.read()
                cache_file.write_bytes(raw)
            fetched += 1
            rgb = read_png_bytes(raw)[:, :, :3].astype(np.float32)
            elev_m = (rgb[:, :, 0] * 256.0 + rgb[:, :, 1] + rgb[:, :, 2] / 256.0) - 32768.0
            oy = (ty - ty0) * 256
            ox = (tx - tx0) * 256
            mosaic[oy : oy + 256, ox : ox + 256] = elev_m

    print(f"[DEM] Loaded {fetched} Terrarium z{zoom} tiles ({tiles_w}x{tiles_h} px), elev={mosaic.min():.1f}..{mosaic.max():.1f} m")

    # Bilinear sample exact [LAT_MAX..LAT_MIN] x [LON_MIN..LON_MAX] onto 2048x2048 grid
    lats = np.linspace(LAT_MAX, LAT_MIN, GRID_RES, dtype=np.float64)
    lons = np.linspace(LON_MIN, LON_MAX, GRID_RES, dtype=np.float64)
    n = 2.0 ** zoom
    px_x = ((lons + 180.0) / 360.0 * n - tx0) * 256.0
    lat_rads = np.radians(lats)
    px_y = ((1.0 - np.arcsinh(np.tan(lat_rads)) / math.pi) / 2.0 * n - ty0) * 256.0

    px_x = np.clip(px_x, 0.0, tiles_w - 1.001)
    px_y = np.clip(px_y, 0.0, tiles_h - 1.001)

    ix = np.floor(px_x).astype(np.int32)
    iy = np.floor(px_y).astype(np.int32)
    fx = (px_x - ix).astype(np.float32)[None, :]
    fy = (px_y - iy).astype(np.float32)[:, None]

    c00 = mosaic[iy[:, None], ix[None, :]]
    c10 = mosaic[iy[:, None], ix[None, :] + 1]
    c01 = mosaic[iy[:, None] + 1, ix[None, :]]
    c11 = mosaic[iy[:, None] + 1, ix[None, :] + 1]
    dem = (c00 * (1 - fx) + c10 * fx) * (1 - fy) + (c01 * (1 - fx) + c11 * fx) * fy

    # Smooth 30m DEM quantization staircases with separable Gaussian blur (sigma ~ 5 px = 20 studs)
    dem = gaussian_blur_2d(dem, sigma=5.5)
    return dem


def gaussian_blur_2d(arr: np.ndarray, sigma: float) -> np.ndarray:
    radius = max(1, int(math.ceil(sigma * 3.0)))
    xs = np.arange(-radius, radius + 1, dtype=np.float32)
    kernel = np.exp(-(xs * xs) / (2.0 * sigma * sigma))
    kernel /= kernel.sum()

    padded_x = np.pad(arr, ((0, 0), (radius, radius)), mode="edge")
    tmp = np.zeros_like(arr, dtype=np.float32)
    for k_i, w in enumerate(kernel):
        tmp += padded_x[:, k_i : k_i + arr.shape[1]] * w

    padded_y = np.pad(tmp, ((radius, radius), (0, 0)), mode="edge")
    out = np.zeros_like(arr, dtype=np.float32)
    for k_i, w in enumerate(kernel):
        out += padded_y[k_i : k_i + arr.shape[0], :] * w
    return out


def fetch_osm_vectors() -> dict[str, Any]:
    """Fetch real OpenStreetMap roads and Ciliwung river inside our South Jakarta bbox."""
    cache_path = OUT_DIR / "osm_jaksel_ciliwung.json"
    if cache_path.exists():
        return json.loads(cache_path.read_text(encoding="utf-8"))

    query = f"""
    [out:json][timeout:45];
    (
      way["highway"~"^(motorway|motorway_link|trunk|trunk_link|primary|primary_link|secondary|tertiary|residential)$"]({LAT_MIN:.6f},{LON_MIN:.6f},{LAT_MAX:.6f},{LON_MAX:.6f});
      way["waterway"~"^(river|canal|stream)$"]({LAT_MIN:.6f},{LON_MIN:.6f},{LAT_MAX:.6f},{LON_MAX:.6f});
    );
    out body;
    >;
    out skel qt;
    """
    endpoints = [
        "https://overpass-api.de/api/interpreter",
        "https://overpass.kumi.systems/api/interpreter",
    ]
    last_err: Exception | None = None
    for ep in endpoints:
        try:
            body = urllib.parse.urlencode({"data": query}).encode("utf-8")
            req = urllib.request.Request(ep, data=body, headers={"User-Agent": "BeyondTheWall-TerrainPipeline/1.0"})
            with urllib.request.urlopen(req, timeout=50) as resp:
                payload = json.loads(resp.read().decode("utf-8"))
            cache_path.write_text(json.dumps(payload), encoding="utf-8")
            print(f"[OSM] Downloaded {len(payload.get('elements', []))} elements from {ep}")
            return payload
        except Exception as exc:  # noqa: BLE001
            print(f"[OSM] Mirror {ep} failed: {exc}")
            last_err = exc
    raise RuntimeError(f"All Overpass mirrors failed: {last_err}")


def latlon_to_grid(lat: float, lon: float) -> tuple[float, float]:
    gx = (lon - LON_MIN) / (LON_MAX - LON_MIN) * (GRID_RES - 1)
    gz = (LAT_MAX - lat) / (LAT_MAX - LAT_MIN) * (GRID_RES - 1)
    return gx, gz


def rasterize_polylines_distance(
    polylines: list[list[tuple[float, float]]],
    max_dist_px: float,
) -> np.ndarray:
    """Compute unsigned pixel distance field (clamped to max_dist_px) from a set of polylines."""
    dist = np.full((GRID_RES, GRID_RES), max_dist_px, dtype=np.float32)
    margin = int(math.ceil(max_dist_px)) + 2
    for line in polylines:
        for i in range(len(line) - 1):
            x0, y0 = line[i]
            x1, y1 = line[i + 1]
            xmin = max(0, int(math.floor(min(x0, x1))) - margin)
            xmax = min(GRID_RES - 1, int(math.ceil(max(x0, x1))) + margin)
            ymin = max(0, int(math.floor(min(y0, y1))) - margin)
            ymax = min(GRID_RES - 1, int(math.ceil(max(y0, y1))) + margin)
            if xmin > xmax or ymin > ymax:
                continue

            xs = np.arange(xmin, xmax + 1, dtype=np.float32)[None, :]
            ys = np.arange(ymin, ymax + 1, dtype=np.float32)[:, None]
            dx = x1 - x0
            dy = y1 - y0
            seg_len2 = dx * dx + dy * dy
            if seg_len2 < 1e-6:
                d = np.hypot(xs - x0, ys - y0)
            else:
                t = np.clip(((xs - x0) * dx + (ys - y0) * dy) / seg_len2, 0.0, 1.0)
                px = x0 + t * dx
                py = y0 + t * dy
                d = np.hypot(xs - px, ys - py)
            sub = dist[ymin : ymax + 1, xmin : xmax + 1]
            np.minimum(sub, d, out=sub)
    return dist


def fbm_noise_2d(seed: int, octaves: list[tuple[int, float]]) -> np.ndarray:
    """Fast multi-octave smooth value/gradient noise on 2048x2048 using numpy bicubic upsampling."""
    rng = np.random.default_rng(seed)
    acc = np.zeros((GRID_RES, GRID_RES), dtype=np.float32)
    ys_full = np.linspace(0.0, 1.0, GRID_RES, dtype=np.float32)
    xs_full = np.linspace(0.0, 1.0, GRID_RES, dtype=np.float32)

    for freq, amp in octaves:
        grid = rng.uniform(-1.0, 1.0, size=(freq + 1, freq + 1)).astype(np.float32)
        gx = xs_full * freq
        gy = ys_full * freq
        ix = np.minimum(np.floor(gx).astype(np.int32), freq - 1)
        iy = np.minimum(np.floor(gy).astype(np.int32), freq - 1)
        fx = gx - ix
        fy = gy - iy
        sx = (fx * fx * (3.0 - 2.0 * fx))[None, :]
        sy = (fy * fy * (3.0 - 2.0 * fy))[:, None]
        c00 = grid[iy[:, None], ix[None, :]]
        c10 = grid[iy[:, None], ix[None, :] + 1]
        c01 = grid[iy[:, None] + 1, ix[None, :]]
        c11 = grid[iy[:, None] + 1, ix[None, :] + 1]
        layer = (c00 * (1 - sx) + c10 * sx) * (1 - sy) + (c01 * (1 - sx) + c11 * sx) * sy
        acc += layer * amp
    return acc


def world_to_px(wx: float, wz: float) -> tuple[float, float]:
    return (wx + HALF_STUDS) / VOXEL_STUDS, (wz + HALF_STUDS) / VOXEL_STUDS


def px_to_world(px: float, pz: float) -> tuple[float, float]:
    return px * VOXEL_STUDS - HALF_STUDS, pz * VOXEL_STUDS - HALF_STUDS


def divert_river_around_volcano(
    polylines: list[list[tuple[float, float]]],
    volc_cx: float = VOLCANO_CX,
    volc_cz: float = VOLCANO_CZ,
    clear_radius_studs: float = 1520.0,
) -> list[list[tuple[float, float]]]:
    """Preserve real Tanjung Barat & Condet bends 1:1 while routing the northern segment around the Eastern volcano foothills."""
    diverted: list[list[tuple[float, float]]] = []
    for line in polylines:
        w_pts = [px_to_world(gx, gz) for gx, gz in line]
        # Detect the northern segment (Way 55) that enters near (2019, -2910) and loops west across the volcano
        starts_north_east = w_pts[0][1] < -2500.0 and w_pts[0][0] > 1500.0
        if starts_north_east:
            sx, sz = w_pts[0]
            # Natural meandering Eastern foothill canyon exiting cleanly past Z = -4350 (zero border-clamping bars!)
            ctrl = [
                (sx, sz),
                (1840.0, -3140.0),
                (1520.0, -3460.0),
                (1440.0, -3820.0),
                (1660.0, -4180.0),
                (1820.0, -4480.0),
            ]
            smooth_north: list[tuple[float, float]] = []
            for i in range(len(ctrl) - 1):
                x0, z0 = ctrl[i]
                x1, z1 = ctrl[i + 1]
                for s in range(16):
                    t = s / 16.0
                    # Subtle sinusoidal river meander so the northern foothill channel feels organic
                    meander = math.sin((i + t) * math.pi * 1.2) * 38.0 * t
                    wx = x0 + (x1 - x0) * t + meander
                    wz = z0 + (z1 - z0) * t
                    smooth_north.append(world_to_px(wx, wz))
            smooth_north.append(world_to_px(*ctrl[-1]))
            diverted.append(smooth_north)
            continue

        # Keep full out-of-bounds coordinates un-clamped so rasterize_polylines_distance never draws border bars
        kept: list[tuple[float, float]] = []
        for wx, wz in w_pts:
            dx, dz = wx - volc_cx, wz - volc_cz
            r = math.hypot(dx, dz)
            if r < clear_radius_studs:
                ang = math.atan2(dz, max(dx, 220.0))
                wx = volc_cx + math.cos(ang) * clear_radius_studs
                wz = volc_cz + math.sin(ang) * clear_radius_studs
            kept.append(world_to_px(wx, wz))
        diverted.append(kept)
    return diverted


def load_demnas_geotiff(demnas_dir: Path) -> np.ndarray | None:
    """Load BIG DEMNAS (~8m) GeoTIFF tiles from demnas_dir and bilinear-resample to our 2048x2048 box."""
    demnas_dir.mkdir(parents=True, exist_ok=True)
    tif_files = sorted(list(demnas_dir.glob("*.tif")) + list(demnas_dir.glob("*.tiff")))
    if not tif_files:
        return None

    from PIL import Image

    Image.MAX_IMAGE_PIXELS = None
    lats = np.linspace(LAT_MAX, LAT_MIN, GRID_RES, dtype=np.float64)
    lons = np.linspace(LON_MIN, LON_MAX, GRID_RES, dtype=np.float64)
    lon_grid, lat_grid = np.meshgrid(lons, lats)

    out = np.full((GRID_RES, GRID_RES), np.nan, dtype=np.float64)
    loaded = 0
    for tif_path in tif_files:
        with Image.open(tif_path) as img:
            tags = getattr(img, "tag_v2", {})
            scale = tags.get(33550)
            tie = tags.get(33922)
            if not scale or not tie or len(scale) < 2 or len(tie) < 6:
                print(f"[DEMNAS] Skipping {tif_path.name}: missing GeoTIFF ModelPixelScale/ModelTiepoint tags")
                continue
            dx, dy = float(scale[0]), float(scale[1])
            tie_i, tie_j, tie_lon, tie_lat = float(tie[0]), float(tie[1]), float(tie[3]), float(tie[4])
            lon0 = tie_lon - tie_i * dx
            lat0 = tie_lat + tie_j * dy
            arr = np.asarray(img, dtype=np.float64)
            h, w = arr.shape

        px = (lon_grid - lon0) / dx
        py = (lat0 - lat_grid) / dy
        inside = (px >= 0.0) & (px <= w - 1.001) & (py >= 0.0) & (py <= h - 1.001)
        if not np.any(inside):
            continue

        x0 = np.floor(px[inside]).astype(np.int32)
        y0 = np.floor(py[inside]).astype(np.int32)
        fx = px[inside] - x0
        fy = py[inside] - y0
        v00 = arr[y0, x0]
        v10 = arr[y0, x0 + 1]
        v01 = arr[y0 + 1, x0]
        v11 = arr[y0 + 1, x0 + 1]
        valid = (v00 > -100.0) & (v10 > -100.0) & (v01 > -100.0) & (v11 > -100.0) & (v00 < 5000.0) & (v10 < 5000.0) & (v01 < 5000.0) & (v11 < 5000.0)
        interp = (v00 * (1.0 - fx) + v10 * fx) * (1.0 - fy) + (v01 * (1.0 - fx) + v11 * fx) * fy
        sub = out[inside]
        fill_mask = np.isnan(sub) & valid
        sub[fill_mask] = interp[fill_mask]
        out[inside] = sub
        loaded += 1
        print(f"[DEMNAS] Merged {tif_path.name} ({w}x{h})")

    if loaded == 0 or np.all(np.isnan(out)):
        return None
    if np.any(np.isnan(out)):
        fallback = fetch_terrarium_dem(zoom=15)
        nan_mask = np.isnan(out)
        out[nan_mask] = fallback[nan_mask]
    print(f"[DEMNAS] Final 2048x2048 elevation range: {out.min():.1f}..{out.max():.1f} m")
    return out.astype(np.float32)


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    demnas_dir = OUT_DIR / "demnas"
    dem_m = load_demnas_geotiff(demnas_dir)
    if dem_m is None:
        dem_m = fetch_terrarium_dem(zoom=15)
    osm = fetch_osm_vectors()

    nodes: dict[int, tuple[float, float]] = {}
    major_roads: list[list[tuple[float, float]]] = []
    minor_roads: list[list[tuple[float, float]]] = []
    ciliwung_lines: list[list[tuple[float, float]]] = []
    streams_lines: list[list[tuple[float, float]]] = []

    for el in osm.get("elements", []):
        if el.get("type") == "node":
            nodes[el["id"]] = latlon_to_grid(el["lat"], el["lon"])

    for el in osm.get("elements", []):
        if el.get("type") != "way":
            continue
        tags = el.get("tags", {})
        pts = [nodes[nid] for nid in el.get("nodes", []) if nid in nodes]
        if len(pts) < 2:
            continue
        hw = tags.get("highway")
        ww = tags.get("waterway")
        if hw in ("motorway", "motorway_link", "trunk", "trunk_link", "primary", "primary_link", "secondary"):
            major_roads.append(pts)
        elif hw in ("tertiary", "residential"):
            minor_roads.append(pts)
        elif ww == "river":
            ciliwung_lines.append(pts)
        elif ww == "stream" or ww == "canal":
            streams_lines.append(pts)

    ciliwung_lines = divert_river_around_volcano(ciliwung_lines)

    print(
        f"[OSM] Parsed major_roads={len(major_roads)}, minor_roads={len(minor_roads)}, "
        f"ciliwung_diverted_segments={len(ciliwung_lines)}, streams={len(streams_lines)}"
    )

    dist_ciliwung = rasterize_polylines_distance(ciliwung_lines, max_dist_px=85.0)
    dist_major = rasterize_polylines_distance(major_roads, max_dist_px=36.0)
    dist_minor = rasterize_polylines_distance(minor_roads, max_dist_px=22.0)

    # Amplify gentle lowland DEM around regional median (~31m) so tropical valley ridges read clearly at 1:1 scale
    med_m = float(np.median(dem_m))
    base_studs = 34.0 + ((dem_m - med_m) / STUD_METERS) * 1.45

    xs_world = (np.arange(GRID_RES, dtype=np.float32) * VOXEL_STUDS - HALF_STUDS)[None, :]
    zs_world = (np.arange(GRID_RES, dtype=np.float32) * VOXEL_STUDS - HALF_STUDS)[:, None]

    # Hybrid Cataclysm South Jakarta macro features (fed INTO Gaea 2.3 Erosion2):
    # 1. Natural South Tanjung Barat plateau & outer perimeter cliff rim framing the 2.3km basin
    edge_x = np.clip((np.abs(xs_world) - 2950.0) / 1100.0, 0.0, 1.0)
    edge_z_south = np.clip((zs_world - 2850.0) / 1200.0, 0.0, 1.0)
    perimeter_uplift = (edge_x * edge_x * 92.0) + (edge_z_south * edge_z_south * 78.0)

    # 2. Tropical jungle ridges & subsidence bowls (attenuated near major arterial highway & SafeShelter)
    ridge_noise = fbm_noise_2d(72041, [(6, 1.0), (14, 0.55), (30, 0.28), (64, 0.14)])
    ridged_hills = (1.0 - np.abs(ridge_noise)) ** 2.0 * 62.0 - 16.0
    road_corridor_shield = np.clip(dist_major / 24.0, 0.0, 1.0)
    cataclysm_hills = ridged_hills * (0.28 + 0.72 * road_corridor_shield)

    height_studs = np.maximum(base_studs + perimeter_uplift + cataclysm_hills, 16.0)

    # 3. Pre-entrench deep Ciliwung River Gorge (-42 studs riverbed, +24..+68 stud gorge walls)
    ciliwung_t = np.clip((dist_ciliwung - 6.0) / 34.0, 0.0, 1.0)
    ciliwung_smooth = ciliwung_t * ciliwung_t * (3.0 - 2.0 * ciliwung_t)
    gorge_shoulder = np.exp(-(((dist_ciliwung - 26.0) / 14.0) ** 2.0)) * 22.0
    river_bed_target = -42.0 + 3.0 * np.clip(zs_world / 4096.0, -1.0, 1.0)
    height_studs = (height_studs + gorge_shoulder) * ciliwung_smooth + river_bed_target * (1.0 - ciliwung_smooth)

    # 4. Ring 3: Ground Zero Towering Breached Stratovolcano (Center X=-220, Z=-2620, Summit +315 studs)
    vd_x = xs_world - VOLCANO_CX
    vd_z = zs_world - VOLCANO_CZ
    volc_r = np.hypot(vd_x, vd_z)
    volc_theta = np.arctan2(vd_z, vd_x)
    radial_ribs = (
        0.50 * np.sin(volc_theta * 7.0 + 0.6)
        + 0.32 * np.sin(volc_theta * 13.0 - 1.1)
        + 0.18 * np.sin(volc_theta * 21.0 + 2.0)
    )
    volc_turb = fbm_noise_2d(88321, [(10, 0.11), (24, 0.06), (52, 0.03)])
    r_eff = volc_r * (1.0 + volc_turb + radial_ribs * 0.045)

    r_rim = 430.0
    r_base = 1440.0
    t_cone = np.clip((r_base - r_eff) / (r_base - r_rim), 0.0, 1.0)
    cone_elev = 22.0 + (t_cone ** 1.42) * 282.0 + np.clip(t_cone, 0.0, 1.0) ** 2.2 * (radial_ribs * 22.0)

    # South eruption breach creates a drivable <16 deg basalt ridge pass up to Ring3CraterRim (-220, -1960)
    ang_south = np.arctan2(np.abs(vd_x), np.maximum(vd_z, 1.0))
    south_breach = np.exp(-((ang_south / 0.36) ** 2.0)) * np.clip((vd_z - 140.0) / 340.0, 0.0, 1.0)
    cone_elev = cone_elev * (1.0 - south_breach * 0.48) + (34.0 + t_cone * 114.0) * (south_breach * 0.48)

    # Deep dry inner magma caldera plunging from +310 stud rim down to -16 stud CrackedLava cauldron
    caldera_wall_t = np.clip((r_eff - 250.0) / (r_rim - 250.0), 0.0, 1.0)
    caldera_wall_s = caldera_wall_t * caldera_wall_t * (3.0 - 2.0 * caldera_wall_t)
    central_dome = np.exp(-((volc_r / 96.0) ** 2.0)) * 28.0
    caldera_floor = -16.0 + central_dome + volc_turb * 18.0
    volc_profile = np.where(r_eff >= r_rim, cone_elev, caldera_floor * (1.0 - caldera_wall_s) + cone_elev * caldera_wall_s)

    volc_blend = np.clip((r_base - r_eff) / 240.0, 0.0, 1.0)
    volc_blend = volc_blend * volc_blend * (3.0 - 2.0 * volc_blend)
    height_studs = height_studs * (1.0 - volc_blend) + np.maximum(height_studs, volc_profile) * volc_blend
    # Inside inner caldera bowl (r_eff < r_rim), carve down cleanly to the -16 stud magma floor
    inner_bowl = np.clip((r_rim - r_eff) / 55.0, 0.0, 1.0)
    height_studs = height_studs * (1.0 - inner_bowl) + volc_profile * inner_bowl

    height_studs = np.clip(height_studs, HEIGHT_MIN_STUDS + 2.0, HEIGHT_MAX_STUDS - 2.0)

    norm01 = np.clip((height_studs - HEIGHT_MIN_STUDS) / HEIGHT_SPAN_STUDS, 0.0, 1.0)
    u16_pre_gaea = np.round(norm01 * 65535.0).astype(np.uint16)
    pre_gaea_path = OUT_DIR / "jaksel_pre_gaea_2k.png"
    write_png_u16(pre_gaea_path, u16_pre_gaea)

    road_major_mask = np.clip(1.0 - (dist_major - 3.5) / 4.5, 0.0, 1.0)
    road_minor_mask = np.clip(1.0 - (dist_minor - 2.0) / 3.0, 0.0, 1.0)
    river_water_mask = np.clip(1.0 - (dist_ciliwung - 3.8) / 2.5, 0.0, 1.0)

    write_png_u8(OUT_DIR / "mask_major_roads_2k.png", np.round(road_major_mask * 255.0).astype(np.uint8))
    write_png_u8(OUT_DIR / "mask_minor_roads_2k.png", np.round(road_minor_mask * 255.0).astype(np.uint8))
    write_png_u8(OUT_DIR / "mask_ciliwung_water_2k.png", np.round(river_water_mask * 255.0).astype(np.uint8))
    np.savez_compressed(
        OUT_DIR / "osm_distance_fields.npz",
        dist_major=dist_major.astype(np.float16),
        dist_minor=dist_minor.astype(np.float16),
        dist_ciliwung=dist_ciliwung.astype(np.float16),
    )

    poi_meta = {
        "grid_res": GRID_RES,
        "voxel_studs": VOXEL_STUDS,
        "world_studs": WORLD_STUDS,
        "height_min_studs": HEIGHT_MIN_STUDS,
        "height_max_studs": HEIGHT_MAX_STUDS,
        "bbox_wgs84": {
            "lat_min": LAT_MIN,
            "lat_max": LAT_MAX,
            "lon_min": LON_MIN,
            "lon_max": LON_MAX,
            "center_lat": CENTER_LAT,
            "center_lon": CENTER_LON,
        },
        "pois": {
            "SafeShelter": {"x": 0.0, "z": 2780.0, "y": 82.0, "radius_studs": 148.0, "skirt_studs": 135.0},
            "GatePlaza": {"x": 0.0, "z": 2590.0, "y": 82.0, "radius_studs": 108.0, "skirt_studs": 135.0},
            "Ring1Checkpoint": {"x": 0.0, "z": 1820.0, "y": 30.0, "radius_studs": 92.0, "skirt_studs": 115.0},
            "Ring2KampungWest": {"x": -220.0, "z": 220.0, "y": 48.0, "radius_studs": 120.0, "skirt_studs": 110.0},
            "Ring2KampungEast": {"x": 980.0, "z": -340.0, "y": 18.0, "radius_studs": 115.0, "skirt_studs": 110.0},
            "SmugglerCamp": {"x": 2192.0, "z": 576.0, "y": -12.0, "radius_studs": 82.0, "skirt_studs": 64.0},
            "Ring3CraterRim": {"x": VOLCANO_CX, "z": -1920.0, "y": 154.0, "radius_studs": 68.0, "skirt_studs": 88.0},
            "Ring3CraterCenter": {"x": VOLCANO_CX, "z": VOLCANO_CZ, "y": -16.0, "radius_studs": 120.0, "skirt_studs": 80.0},
        },
    }
    (OUT_DIR / "poi_anchors.json").write_text(json.dumps(poi_meta, indent=2), encoding="utf-8")
    print(f"[DONE] Wrote {pre_gaea_path} (studs range {height_studs.min():.1f}..{height_studs.max():.1f}) and POI metadata.")


if __name__ == "__main__":
    main()
