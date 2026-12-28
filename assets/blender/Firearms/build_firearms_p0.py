"""
Blender 5.0+ headless generator for Beyond the Wall Batch 1 Firearms (P0):
- BlockPistol  (Semi-Auto Scrap-Tactical Sidearm, MagSize=12)
- BlockShotgun (Full-Stock Heavy Breacher Pump Shotgun + 4-Shell Saddle, MagSize=6, TearPower=35)
- BlockSMG     (Compact Box-Receiver Full-Auto SMG + Curved Mag + Foregrip + Skeleton Stock, MagSize=28)

Coordinate convention (1 Blender unit = 1 Roblox stud, exact parity with ScrapCleaverBlade):
- Origin (0, 0, 0) = center of right-hand grip Handle
- Blender +Y -> Roblox -Z (muzzle forward)
- Blender -Y -> Roblox +Z (buttstock / rear tang backward)
- Blender +Z -> Roblox +Y (iron sights upward)
- Blender -X -> Roblox +X (right-hand ejection port side after Open Cloud Z-mirror + 180Y flip)
"""

import json
import math
import os
import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector

OUT_DIR = os.path.dirname(os.path.abspath(__file__))
TEX_DIR = os.path.join(OUT_DIR, "textures")
os.makedirs(TEX_DIR, exist_ok=True)

# 3x2 UV Atlas regions with safe padding against mipmap bleed:
# Col 0: (0,0) Honed_Steel,      (0,1) Forged_Gunmetal
# Col 1: (1,0) Scrap_Rust,       (1,1) Wood_Leather
# Col 2: (2,0) Dark_Polymer / Crimson_Shell, (2,1) Brass_Hardware
ATLAS_REGIONS = {
    "Honed_Steel":     (0.018, 0.018, 0.315, 0.482),
    "Forged_Gunmetal": (0.018, 0.518, 0.315, 0.982),
    "Scrap_Rust":      (0.351, 0.018, 0.648, 0.482),
    "Wood_Leather":    (0.351, 0.518, 0.648, 0.982),
    "Dark_Polymer":    (0.684, 0.018, 0.825, 0.482),
    "Crimson_Shell":   (0.842, 0.018, 0.982, 0.482),
    "Brass_Hardware":  (0.684, 0.518, 0.982, 0.982),
}


def _value_noise(h: int, w: int, scale: int, seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    gh = max(2, h // scale + 2)
    gw = max(2, w // scale + 2)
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
    return (v00 * (1 - fx) + v10 * fx) * (1 - fy) + (v01 * (1 - fx) + v11 * fx) * fy


def _fbm(h: int, w: int, seed: int) -> np.ndarray:
    n = (
        0.55 * _value_noise(h, w, 40, seed)
        + 0.30 * _value_noise(h, w, 16, seed + 17)
        + 0.15 * _value_noise(h, w, 6, seed + 41)
    )
    return np.clip(n, 0.0, 1.0)


def _save_png(path: str, arr_rgba: np.ndarray, colorspace: str = "sRGB") -> bpy.types.Image:
    h, w, _ = arr_rgba.shape
    img = bpy.data.images.new(os.path.basename(path), width=w, height=h, alpha=False, float_buffer=False)
    img.colorspace_settings.name = colorspace
    img.pixels.foreach_set(arr_rgba.ravel())
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    img.pack()
    return img


def generate_firearms_atlas(size: int = 512):
    albedo = np.zeros((size, size, 4), dtype=np.float32)
    albedo[:, :, 3] = 1.0
    rough = np.full((size, size, 4), 0.5, dtype=np.float32)
    rough[:, :, 3] = 1.0
    metal = np.zeros((size, size, 4), dtype=np.float32)
    metal[:, :, 3] = 1.0
    height = np.full((size, size), 0.5, dtype=np.float32)

    col_w = size // 3
    row_h = size // 2

    def fill_rect(x0, x1, y0, y1, base_rgb, var_rgb, r_base, m_base, mode: str, seed: int):
        th, tw = y1 - y0, x1 - x0
        n = _fbm(th, tw, seed)
        yy = np.linspace(0.0, 1.0, th, dtype=np.float32)[:, None]
        xx = np.linspace(0.0, 1.0, tw, dtype=np.float32)[None, :]

        if mode == "steel":
            diag = np.sin((xx * 3.0 + yy * 5.0 + n * 0.8) * 28.0 * math.pi) * 0.5 + 0.5
            edge_glow = 0.72 + 0.28 * np.sin(yy * math.pi)
            mix_t = np.clip((n * 0.45 + diag * 0.35 + (1.0 - xx) * 0.20) * edge_glow, 0.0, 1.0)
            h_tile = 0.50 + (diag - 0.5) * 0.05
        elif mode == "gunmetal":
            aniso = _value_noise(th, max(2, tw // 6), 10, seed + 5)
            aniso = np.repeat(aniso, int(math.ceil(tw / aniso.shape[1])), axis=1)[:th, :tw]
            edge_ao = 0.74 + 0.32 * np.sin(yy * math.pi)
            mix_t = np.clip((aniso * 0.62 + n * 0.38) * edge_ao, 0.0, 1.0)
            h_tile = 0.50 + (aniso - 0.5) * 0.08
        elif mode == "rust":
            flakes = np.clip((n - 0.38) * 2.1, 0.0, 1.0)
            scratch = _value_noise(th, max(2, tw // 5), 8, seed + 11)
            scratch = np.repeat(scratch, int(math.ceil(tw / scratch.shape[1])), axis=1)[:th, :tw]
            mix_t = np.clip(flakes * 0.60 + scratch * 0.40, 0.0, 1.0)
            h_tile = 0.50 + (flakes - 0.5) * 0.11
        elif mode == "wood_leather":
            grain = np.sin((yy * 18.0 + n * 2.4) * math.pi) * 0.5 + 0.5
            weave = (np.sin(xx * 42.0 * math.pi) * np.sin(yy * 42.0 * math.pi)) * 0.5 + 0.5
            edge_ao = 1.0 - 0.32 * (np.abs(yy - 0.5) * 2.0) ** 2.0
            mix_t = np.clip((grain * 0.48 + weave * 0.24 + n * 0.28) * edge_ao, 0.0, 1.0)
            h_tile = 0.50 + (grain - 0.5) * 0.08 + (weave - 0.5) * 0.06
        elif mode == "polymer":
            stipple = _value_noise(th, tw, 4, seed + 23)
            mix_t = np.clip(n * 0.50 + stipple * 0.50, 0.0, 1.0)
            h_tile = 0.50 + (stipple - 0.5) * 0.09
        elif mode == "shell":
            ribs = np.sin(xx * 36.0 * math.pi) * 0.5 + 0.5
            mix_t = np.clip(n * 0.55 + ribs * 0.45, 0.0, 1.0)
            h_tile = 0.50 + (ribs - 0.5) * 0.06
        else:
            brush = _value_noise(th, max(2, tw // 4), 10, seed + 31)
            brush = np.repeat(brush, int(math.ceil(tw / brush.shape[1])), axis=1)[:th, :tw]
            mix_t = np.clip(n * 0.35 + brush * 0.65, 0.0, 1.0)
            h_tile = 0.50 + (brush - 0.5) * 0.06

        b_rgb = np.array(base_rgb, dtype=np.float32)[None, None, :]
        v_rgb = np.array(var_rgb, dtype=np.float32)[None, None, :]
        albedo[y0:y1, x0:x1, :3] = np.clip(b_rgb + (v_rgb - b_rgb) * mix_t[:, :, None], 0.0, 1.0)
        rough[y0:y1, x0:x1, :3] = np.clip(r_base + (mix_t - 0.5) * 0.16, 0.12, 0.94)[:, :, None]
        metal[y0:y1, x0:x1, :3] = m_base
        height[y0:y1, x0:x1] = h_tile

    # Col 0: Steel & Gunmetal
    fill_rect(0, col_w, 0, row_h, (0.68, 0.73, 0.79), (0.93, 0.96, 1.00), 0.24, 0.92, "steel", 101)
    fill_rect(0, col_w, row_h, size, (0.14, 0.16, 0.20), (0.29, 0.33, 0.39), 0.42, 0.86, "gunmetal", 202)
    # Col 1: Scrap Rust & Worn Wood/Leather
    fill_rect(col_w, 2 * col_w, 0, row_h, (0.25, 0.14, 0.10), (0.47, 0.25, 0.15), 0.66, 0.55, "rust", 303)
    fill_rect(col_w, 2 * col_w, row_h, size, (0.28, 0.17, 0.10), (0.49, 0.31, 0.19), 0.78, 0.02, "wood_leather", 404)
    # Col 2 Row 0 split: Dark Polymer + Crimson 12ga Shell
    mid_c2 = 2 * col_w + (size - 2 * col_w) // 2
    fill_rect(2 * col_w, mid_c2, 0, row_h, (0.09, 0.10, 0.12), (0.19, 0.21, 0.24), 0.84, 0.05, "polymer", 505)
    fill_rect(mid_c2, size, 0, row_h, (0.52, 0.11, 0.12), (0.82, 0.20, 0.18), 0.52, 0.04, "shell", 555)
    # Col 2 Row 1: Brass Hardware
    fill_rect(2 * col_w, size, row_h, size, (0.58, 0.43, 0.17), (0.88, 0.71, 0.33), 0.32, 0.90, "brass", 606)

    gy, gx = np.gradient(height)
    nx, ny = -gx * 1.3, -gy * 1.3
    nz = np.ones_like(height)
    inv = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz)
    normal = np.ones((size, size, 4), dtype=np.float32)
    normal[:, :, 0] = np.clip(nx * inv * 0.5 + 0.5, 0.0, 1.0)
    normal[:, :, 1] = np.clip(ny * inv * 0.5 + 0.5, 0.0, 1.0)
    normal[:, :, 2] = np.clip(nz * inv * 0.5 + 0.5, 0.0, 1.0)

    orm = np.ones((size, size, 4), dtype=np.float32)
    orm[:, :, 1] = rough[:, :, 0]
    orm[:, :, 2] = metal[:, :, 0]

    img_albedo = _save_png(os.path.join(TEX_DIR, "Firearms_Albedo.png"), albedo, "sRGB")
    img_orm = _save_png(os.path.join(TEX_DIR, "Firearms_ORM.png"), orm, "Non-Color")
    img_normal = _save_png(os.path.join(TEX_DIR, "Firearms_Normal.png"), normal, "Non-Color")
    return img_albedo, img_orm, img_normal


def build_pbr_material(name: str, img_albedo, img_orm, img_normal) -> bpy.types.Material:
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    def tex_node(img):
        n = nt.nodes.new("ShaderNodeTexImage")
        n.image = img
        return n

    n_alb = tex_node(img_albedo)
    n_orm = tex_node(img_orm)
    n_nrm = tex_node(img_normal)
    n_sep = nt.nodes.new("ShaderNodeSeparateColor")
    n_nmap = nt.nodes.new("ShaderNodeNormalMap")
    n_nmap.inputs["Strength"].default_value = 0.40

    nt.links.new(n_alb.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(n_orm.outputs["Color"], n_sep.inputs["Color"])
    nt.links.new(n_sep.outputs["Green"], bsdf.inputs["Roughness"])
    nt.links.new(n_sep.outputs["Blue"], bsdf.inputs["Metallic"])
    nt.links.new(n_nrm.outputs["Color"], n_nmap.inputs["Color"])
    nt.links.new(n_nmap.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


# ---------------------------------------------------------------------------
# BMesh Modular Modeling Helpers
# ---------------------------------------------------------------------------
def assign_region_uvs(bm: bmesh.types.BMesh, region_name: str, faces=None):
    uv_layer = bm.loops.layers.uv.verify()
    u0, v0, u1, v1 = ATLAS_REGIONS[region_name]
    du, dv = u1 - u0, v1 - v0
    target_faces = list(bm.faces) if faces is None else list(faces)
    if not target_faces:
        return

    coords = [v.co for f in target_faces for v in f.verts]
    xs = [c.x for c in coords]
    ys = [c.y for c in coords]
    zs = [c.z for c in coords]
    min_x, max_x = min(xs), max(xs)
    min_y, max_y = min(ys), max(ys)
    min_z, max_z = min(zs), max(zs)
    sx = max(max_x - min_x, 1e-4)
    sy = max(max_y - min_y, 1e-4)
    sz = max(max_z - min_z, 1e-4)

    for f in target_faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            co = loop.vert.co
            if ax >= ay and ax >= az:
                lu, lv = (co.y - min_y) / sy, (co.z - min_z) / sz
            elif ay >= ax and ay >= az:
                lu, lv = (co.x - min_x) / sx, (co.z - min_z) / sz
            else:
                lu, lv = (co.x - min_x) / sx, (co.y - min_y) / sy
            loop[uv_layer].uv = (u0 + lu * du, v0 + lv * dv)


def add_beveled_box(
    bm: bmesh.types.BMesh,
    size: tuple[float, float, float],
    center: tuple[float, float, float],
    region: str,
    bevel_w: float = 0.018,
    rot_deg: tuple[float, float, float] = (0.0, 0.0, 0.0),
):
    prev = set(bm.faces)
    res = bmesh.ops.create_cube(bm, size=1.0)
    verts = res["verts"]
    bmesh.ops.scale(bm, verts=verts, vec=size)
    if bevel_w > 0.0:
        edges = [e for e in bm.edges if all(v in verts for v in e.verts)]
        bmesh.ops.bevel(bm, geom=edges, offset=bevel_w, segments=1, affect="EDGES", clamp_overlap=True)
        verts = list({v for f in bm.faces if f not in prev for v in f.verts})
    if any(abs(a) > 1e-4 for a in rot_deg):
        rmat = (
            Matrix.Rotation(math.radians(rot_deg[2]), 4, "Z")
            @ Matrix.Rotation(math.radians(rot_deg[1]), 4, "Y")
            @ Matrix.Rotation(math.radians(rot_deg[0]), 4, "X")
        )
        bmesh.ops.rotate(bm, verts=verts, cent=(0, 0, 0), matrix=rmat)
    bmesh.ops.translate(bm, verts=verts, vec=center)
    new_faces = [f for f in bm.faces if f not in prev]
    bmesh.ops.recalc_face_normals(bm, faces=new_faces)
    assign_region_uvs(bm, region, new_faces)
    return new_faces


def add_cyl(
    bm: bmesh.types.BMesh,
    r1: float,
    r2: float,
    length: float,
    center: tuple[float, float, float],
    region: str,
    segs: int = 12,
    axis: str = "Y",
    rot_deg: tuple[float, float, float] = (0.0, 0.0, 0.0),
):
    prev = set(bm.faces)
    res = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=length)
    verts = res["verts"]
    if axis == "Y":
        bmesh.ops.rotate(bm, verts=verts, cent=(0, 0, 0), matrix=Matrix.Rotation(-math.pi * 0.5, 4, "X"))
    elif axis == "X":
        bmesh.ops.rotate(bm, verts=verts, cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi * 0.5, 4, "Y"))
    if any(abs(a) > 1e-4 for a in rot_deg):
        rmat = (
            Matrix.Rotation(math.radians(rot_deg[2]), 4, "Z")
            @ Matrix.Rotation(math.radians(rot_deg[1]), 4, "Y")
            @ Matrix.Rotation(math.radians(rot_deg[0]), 4, "X")
        )
        bmesh.ops.rotate(bm, verts=verts, cent=(0, 0, 0), matrix=rmat)
    bmesh.ops.translate(bm, verts=verts, vec=center)
    new_faces = [f for f in bm.faces if f not in prev]
    bmesh.ops.recalc_face_normals(bm, faces=new_faces)
    assign_region_uvs(bm, region, new_faces)
    return new_faces


def add_hex_bolt(bm: bmesh.types.BMesh, pos: tuple[float, float, float], sign_x: float, r: float = 0.032, h: float = 0.022):
    add_cyl(bm, r, r * 0.85, h, pos, "Brass_Hardware", segs=6, axis="X", rot_deg=(0, 0 if sign_x > 0 else 180, 0))


def add_lofted_prism(
    bm: bmesh.types.BMesh,
    stations: list[tuple[float, float, float, float, float]],
    region: str,
    segs: int = 8,
):
    """
    Smooth lofted octagonal/rounded-rect prism through stations:
    each station = (cx, cy, cz, rx, ry_or_rz) extruded along main curve.
    Here stations are cross-sections in X-Y plane at (cx, cy, cz) with half-widths (rx, ry).
    """
    prev = set(bm.faces)
    rings = []
    for cx, cy, cz, rx, ry in stations:
        ring = []
        for s in range(segs):
            ang = (s + 0.5) * (2.0 * math.pi / segs)
            ring.append(bm.verts.new((cx + math.cos(ang) * rx, cy + math.sin(ang) * ry, cz)))
        rings.append(ring)
    for idx in range(len(rings) - 1):
        r0, r1 = rings[idx], rings[idx + 1]
        for s in range(segs):
            ns = (s + 1) % segs
            bm.faces.new((r0[s], r0[ns], r1[ns], r1[s]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    new_faces = [f for f in bm.faces if f not in prev]
    bmesh.ops.recalc_face_normals(bm, faces=new_faces)
    assign_region_uvs(bm, region, new_faces)
    return new_faces


def add_angled_grip_with_wraps(
    bm: bmesh.types.BMesh,
    top_z: float = 0.36,
    bot_z: float = -0.46,
    rx: float = 0.130,
    ry: float = 0.195,
    rake_y: float = -0.15,
    bands: int = 5,
):
    # Core octagonal grip column centered around (0, 0, 0)
    core_stations = []
    for i in range(6):
        t = i / 5.0
        z = bot_z + (top_z - bot_z) * t
        y_off = rake_y * (0.5 - t)
        swell = 1.0 + 0.08 * math.sin(t * math.pi)
        core_stations.append((0.0, y_off, z, rx * swell, ry * swell))
    add_lofted_prism(bm, core_stations, "Dark_Polymer", segs=8)

    # Contoured chamfered spiral leather wrap bands hugging the grip cleanly
    z0, z1 = bot_z + 0.09, top_z - 0.09
    step = (z1 - z0) / bands
    segs = 10
    for b in range(bands):
        prev = set(bm.faces)
        zc = z0 + (b + 0.5) * step
        t = (zc - bot_z) / (top_z - bot_z)
        y_off = rake_y * (0.5 - t)
        tilt = (1.0 if b % 2 == 0 else -1.0) * 0.024
        wx = rx * 1.13
        wy = ry * 1.11
        bh = step * 0.92
        r_bot, r_mid, r_top = [], [], []
        for s in range(segs):
            ang = s * (2.0 * math.pi / segs)
            csx, sn = math.cos(ang), math.sin(ang)
            zt = sn * tilt
            r_bot.append(bm.verts.new((csx * (wx - 0.012), sn * (wy - 0.012) + y_off, zc - bh * 0.5 + zt)))
            r_mid.append(bm.verts.new((csx * wx, sn * wy + y_off, zc + zt)))
            r_top.append(bm.verts.new((csx * (wx - 0.012), sn * (wy - 0.012) + y_off, zc + bh * 0.5 + zt)))
        for s in range(segs):
            ns = (s + 1) % segs
            bm.faces.new((r_bot[s], r_bot[ns], r_mid[ns], r_mid[s]))
            bm.faces.new((r_mid[s], r_mid[ns], r_top[ns], r_top[s]))
        bm.faces.new(list(reversed(r_bot)))
        bm.faces.new(r_top)
        new_faces = [f for f in bm.faces if f not in prev]
        bmesh.ops.recalc_face_normals(bm, faces=new_faces)
        assign_region_uvs(bm, "Wood_Leather", new_faces)


def finalize_object(name: str, bm: bmesh.types.BMesh, mat: bpy.types.Material, col) -> bpy.types.Object:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    col.objects.link(obj)
    obj.data.materials.append(mat)

    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    try:
        bpy.ops.object.shade_auto_smooth(use_auto_smooth=True, angle=math.radians(32.0))
    except Exception:
        bpy.ops.object.shade_smooth()
    obj.select_set(False)
    return obj


# ---------------------------------------------------------------------------
# 1. BlockPistol (Semi-Auto Scrap-Tactical Sidearm, MagSize = 12)
# ---------------------------------------------------------------------------
def build_block_pistol(mat, col) -> tuple[bpy.types.Object, tuple[float, float, float]]:
    bm = bmesh.new()

    # Angled grip + leather wraps + tactical magwell + 12-rd extended baseplate
    add_angled_grip_with_wraps(bm, top_z=0.36, bot_z=-0.45, rx=0.13, ry=0.19, rake_y=-0.16, bands=4)
    add_beveled_box(bm, (0.31, 0.44, 0.11), (0.0, -0.09, -0.47), "Forged_Gunmetal", bevel_w=0.020)
    add_beveled_box(bm, (0.25, 0.39, 0.11), (0.0, -0.10, -0.55), "Dark_Polymer", bevel_w=0.018)
    add_hex_bolt(bm, (0.14, -0.09, -0.47), 1.0, 0.026, 0.018)
    add_hex_bolt(bm, (-0.14, -0.09, -0.47), -1.0, 0.026, 0.018)

    # Lower receiver dust-cover frame + Picatinny accessory notches + rear beavertail
    add_beveled_box(bm, (0.30, 1.34, 0.20), (0.0, 0.44, 0.39), "Forged_Gunmetal", bevel_w=0.024)
    add_beveled_box(bm, (0.28, 0.24, 0.11), (0.0, -0.24, 0.36), "Forged_Gunmetal", bevel_w=0.020, rot_deg=(-14, 0, 0))
    for i in range(3):
        add_beveled_box(bm, (0.24, 0.08, 0.05), (0.0, 0.72 + i * 0.14, 0.28), "Dark_Polymer", bevel_w=0.008)

    # Trigger guard + curved steel trigger
    add_beveled_box(bm, (0.11, 0.38, 0.05), (0.0, 0.31, 0.13), "Forged_Gunmetal", bevel_w=0.010)
    add_beveled_box(bm, (0.11, 0.06, 0.22), (0.0, 0.48, 0.23), "Forged_Gunmetal", bevel_w=0.010, rot_deg=(12, 0, 0))
    add_beveled_box(bm, (0.06, 0.06, 0.16), (0.0, 0.27, 0.24), "Honed_Steel", bevel_w=0.008, rot_deg=(20, 0, 0))

    # Heavy chamfered gunmetal slide + bright honed steel upper flat + cocking serrations
    add_beveled_box(bm, (0.33, 1.42, 0.28), (0.0, 0.44, 0.58), "Forged_Gunmetal", bevel_w=0.036)
    add_beveled_box(bm, (0.24, 1.36, 0.06), (0.0, 0.44, 0.72), "Honed_Steel", bevel_w=0.014)
    # Ejection port brass hood on -X (lands on +X right side in Roblox!)
    add_beveled_box(bm, (0.06, 0.34, 0.13), (-0.155, 0.36, 0.62), "Brass_Hardware", bevel_w=0.008)
    # Rear & front slide serration ribs
    for sy in (-0.14, -0.06, 0.02, 0.88, 0.96, 1.04):
        add_beveled_box(bm, (0.345, 0.032, 0.18), (0.0, sy, 0.57), "Honed_Steel", bevel_w=0.005)

    # Skeletonized external hammer + slide release lever
    add_beveled_box(bm, (0.08, 0.14, 0.15), (0.0, -0.29, 0.56), "Honed_Steel", bevel_w=0.010, rot_deg=(-28, 0, 0))

    # Scrap-Rust bolted front muzzle compensator + steel inner barrel + recoil guide rod
    add_beveled_box(bm, (0.35, 0.28, 0.31), (0.0, 1.25, 0.56), "Scrap_Rust", bevel_w=0.026)
    add_beveled_box(bm, (0.18, 0.14, 0.06), (0.0, 1.25, 0.72), "Dark_Polymer", bevel_w=0.006)
    add_cyl(bm, 0.085, 0.085, 0.16, (0.0, 1.36, 0.58), "Honed_Steel", segs=10, axis="Y")
    add_cyl(bm, 0.048, 0.048, 0.14, (0.0, 1.34, 0.45), "Brass_Hardware", segs=8, axis="Y")
    add_hex_bolt(bm, (0.18, 1.24, 0.48), 1.0, 0.030, 0.020)
    add_hex_bolt(bm, (-0.18, 1.24, 0.48), -1.0, 0.030, 0.020)

    # Tactical rear notch sights + crimson front post sight
    add_beveled_box(bm, (0.07, 0.12, 0.08), (-0.08, -0.18, 0.77), "Dark_Polymer", bevel_w=0.008)
    add_beveled_box(bm, (0.07, 0.12, 0.08), (0.08, -0.18, 0.77), "Dark_Polymer", bevel_w=0.008)
    add_beveled_box(bm, (0.055, 0.11, 0.09), (0.0, 1.08, 0.77), "Crimson_Shell", bevel_w=0.008)

    obj = finalize_object("PistolMesh", bm, mat, col)
    muzzle_blender = (0.0, 1.44, 0.58)
    return obj, muzzle_blender


# ---------------------------------------------------------------------------
# 2. BlockShotgun (Full-Stock Heavy Scrap Breacher Pump-Action, TearPower = 35)
# ---------------------------------------------------------------------------
def build_block_shotgun(mat, col) -> tuple[bpy.types.Object, tuple[float, float, float]]:
    bm = bmesh.new()

    # Pistol-style shotgun grip at (0,0,0) + full weathered walnut buttstock (-Y)
    add_angled_grip_with_wraps(bm, top_z=0.34, bot_z=-0.42, rx=0.14, ry=0.20, rake_y=-0.18, bands=4)

    # Sculpted full wooden buttstock lofted smoothly backward along -Y (y = -0.14..-1.34)
    prev_st = set(bm.faces)
    stock_stations = [
        # (y_pos, z_center, half_x, half_z)
        (-0.14, 0.36, 0.155, 0.155),
        (-0.36, 0.28, 0.150, 0.145),
        (-0.62, 0.24, 0.162, 0.195),
        (-0.98, 0.19, 0.172, 0.250),
        (-1.28, 0.16, 0.176, 0.285),
    ]
    st_rings = []
    for sy, szc, shx, shz in stock_stations:
        ring = [
            bm.verts.new((0.0, sy, szc + shz)),
            bm.verts.new((shx * 0.82, sy, szc + shz * 0.78)),
            bm.verts.new((shx, sy, szc)),
            bm.verts.new((shx * 0.84, sy, szc - shz * 0.82)),
            bm.verts.new((0.0, sy, szc - shz)),
            bm.verts.new((-shx * 0.84, sy, szc - shz * 0.82)),
            bm.verts.new((-shx, sy, szc)),
            bm.verts.new((-shx * 0.82, sy, szc + shz * 0.78)),
        ]
        st_rings.append(ring)
    for idx in range(len(st_rings) - 1):
        r0, r1 = st_rings[idx], st_rings[idx + 1]
        for s in range(8):
            ns = (s + 1) % 8
            bm.faces.new((r0[s], r1[s], r1[ns], r0[ns]))
    bm.faces.new(st_rings[0])
    bm.faces.new(list(reversed(st_rings[-1])))
    st_faces = [f for f in bm.faces if f not in prev_st]
    bmesh.ops.recalc_face_normals(bm, faces=st_faces)
    assign_region_uvs(bm, "Wood_Leather", st_faces)

    # Dark rubber buttpad + scrap-rust cheek/heel reinforcement plate + brass bolts
    add_beveled_box(bm, (0.36, 0.11, 0.58), (0.0, -1.33, 0.16), "Dark_Polymer", bevel_w=0.020)
    add_beveled_box(bm, (0.36, 0.36, 0.14), (0.0, -0.84, 0.40), "Scrap_Rust", bevel_w=0.016)
    for by in (-0.74, -0.94):
        add_hex_bolt(bm, (0.185, by, 0.39), 1.0, 0.030, 0.020)
        add_hex_bolt(bm, (-0.185, by, 0.39), -1.0, 0.030, 0.020)

    # Heavy receiver block + trigger guard + top rail + ghost-ring sight
    add_beveled_box(bm, (0.40, 1.32, 0.44), (0.0, 0.44, 0.48), "Forged_Gunmetal", bevel_w=0.036)
    add_beveled_box(bm, (0.06, 0.44, 0.16), (-0.185, 0.52, 0.52), "Honed_Steel", bevel_w=0.008)  # Bolt carrier in port
    add_beveled_box(bm, (0.18, 0.86, 0.06), (0.0, 0.36, 0.72), "Honed_Steel", bevel_w=0.010)
    add_cyl(bm, 0.08, 0.08, 0.08, (0.0, 0.02, 0.78), "Dark_Polymer", segs=10, axis="Y")
    add_beveled_box(bm, (0.12, 0.38, 0.05), (0.0, 0.24, 0.16), "Forged_Gunmetal", bevel_w=0.010)
    add_beveled_box(bm, (0.12, 0.06, 0.20), (0.0, 0.41, 0.24), "Forged_Gunmetal", bevel_w=0.010, rot_deg=(14, 0, 0))
    add_beveled_box(bm, (0.06, 0.06, 0.15), (0.0, 0.20, 0.26), "Brass_Hardware", bevel_w=0.008, rot_deg=(18, 0, 0))

    # Left-side (+X in Blender -> left side in Roblox) 4-Shell 12-Gauge Saddle Carrier!
    add_beveled_box(bm, (0.06, 0.68, 0.26), (0.215, 0.42, 0.47), "Dark_Polymer", bevel_w=0.010)
    for i in range(4):
        sy = 0.18 + i * 0.16
        add_cyl(bm, 0.052, 0.052, 0.24, (0.245, sy, 0.49), "Crimson_Shell", segs=8, axis="Z")
        add_cyl(bm, 0.056, 0.056, 0.08, (0.245, sy, 0.36), "Brass_Hardware", segs=8, axis="Z")

    # Heavy upper 12ga barrel + lower 6-shell magazine tube
    add_cyl(bm, 0.115, 0.112, 2.22, (0.0, 2.12, 0.59), "Honed_Steel", segs=12, axis="Y")
    add_cyl(bm, 0.102, 0.102, 1.92, (0.0, 1.98, 0.36), "Forged_Gunmetal", segs=10, axis="Y")
    add_cyl(bm, 0.112, 0.108, 0.14, (0.0, 2.96, 0.36), "Brass_Hardware", segs=10, axis="Y")  # Mag cap

    # Scrap-Rust perforated barrel heat-shield shroud + twin barrel clamp
    add_beveled_box(bm, (0.28, 1.38, 0.16), (0.0, 1.78, 0.65), "Scrap_Rust", bevel_w=0.024)
    for i in range(5):
        add_beveled_box(bm, (0.30, 0.12, 0.06), (0.0, 1.24 + i * 0.26, 0.68), "Dark_Polymer", bevel_w=0.006)
    add_beveled_box(bm, (0.27, 0.16, 0.44), (0.0, 2.74, 0.48), "Scrap_Rust", bevel_w=0.018)
    add_hex_bolt(bm, (0.145, 2.74, 0.48), 1.0, 0.034, 0.022)
    add_hex_bolt(bm, (-0.145, 2.74, 0.48), -1.0, 0.034, 0.022)

    # Ribbed wooden pump-action forend + dark leather tie strap
    add_beveled_box(bm, (0.38, 0.98, 0.30), (0.0, 1.82, 0.32), "Wood_Leather", bevel_w=0.034)
    for i in range(5):
        add_beveled_box(bm, (0.40, 0.05, 0.24), (0.0, 1.46 + i * 0.18, 0.31), "Dark_Polymer", bevel_w=0.008)

    # Toothed Heavy Breacher Muzzle Brake + front blade sight
    add_cyl(bm, 0.155, 0.145, 0.30, (0.0, 3.24, 0.59), "Scrap_Rust", segs=8, axis="Y")
    for ang_deg in (0, 90, 180, 270):
        rad = math.radians(ang_deg + 45)
        tx = math.cos(rad) * 0.11
        tz = 0.59 + math.sin(rad) * 0.11
        add_beveled_box(bm, (0.05, 0.10, 0.05), (tx, 3.39, tz), "Honed_Steel", bevel_w=0.006)
    add_beveled_box(bm, (0.06, 0.12, 0.12), (0.0, 3.12, 0.74), "Crimson_Shell", bevel_w=0.008)

    obj = finalize_object("ShotgunMesh", bm, mat, col)
    muzzle_blender = (0.0, 3.44, 0.59)
    return obj, muzzle_blender


# ---------------------------------------------------------------------------
# 3. BlockSMG (Compact Box-Receiver Full-Auto SMG, MagSize = 28)
# ---------------------------------------------------------------------------
def build_block_smg(mat, col) -> tuple[bpy.types.Object, tuple[float, float, float]]:
    bm = bmesh.new()

    # Ergonomic wrapped pistol grip at (0,0,0)
    add_angled_grip_with_wraps(bm, top_z=0.34, bot_z=-0.44, rx=0.13, ry=0.19, rake_y=-0.14, bands=4)

    # Stamped industrial upper & lower box receiver + Scrap-Rust riveted collar
    add_beveled_box(bm, (0.38, 1.56, 0.38), (0.0, 0.50, 0.52), "Forged_Gunmetal", bevel_w=0.032)
    add_beveled_box(bm, (0.24, 1.38, 0.07), (0.0, 0.48, 0.73), "Honed_Steel", bevel_w=0.012)
    for i in range(6):
        add_beveled_box(bm, (0.25, 0.06, 0.04), (0.0, -0.05 + i * 0.22, 0.77), "Dark_Polymer", bevel_w=0.005)
    # Welded scrap reinforcement bracket around magwell/front receiver
    add_beveled_box(bm, (0.41, 0.42, 0.40), (0.0, 0.80, 0.48), "Scrap_Rust", bevel_w=0.022)
    for bz in (0.36, 0.60):
        add_hex_bolt(bm, (0.215, 0.80, bz), 1.0, 0.030, 0.020)
        add_hex_bolt(bm, (-0.215, 0.80, bz), -1.0, 0.030, 0.020)

    # Ejection port (-X) + left-side (+X) angled charging handle knob
    add_beveled_box(bm, (0.06, 0.36, 0.14), (-0.18, 0.62, 0.56), "Brass_Hardware", bevel_w=0.008)
    add_cyl(bm, 0.048, 0.042, 0.18, (0.25, 1.02, 0.60), "Honed_Steel", segs=8, axis="X")

    # Trigger guard + fire-selector lever
    add_beveled_box(bm, (0.11, 0.36, 0.05), (0.0, 0.28, 0.15), "Forged_Gunmetal", bevel_w=0.010)
    add_beveled_box(bm, (0.11, 0.06, 0.20), (0.0, 0.44, 0.24), "Forged_Gunmetal", bevel_w=0.010)
    add_beveled_box(bm, (0.06, 0.06, 0.15), (0.0, 0.24, 0.25), "Honed_Steel", bevel_w=0.008, rot_deg=(18, 0, 0))
    add_beveled_box(bm, (0.05, 0.14, 0.05), (0.20, 0.04, 0.38), "Crimson_Shell", bevel_w=0.006, rot_deg=(-22, 0, 0))

    # Smooth Lofted Forward-Curved 28-Round Box Magazine (seamless MP5/UMP arc!)
    add_beveled_box(bm, (0.28, 0.34, 0.20), (0.0, 0.78, 0.25), "Forged_Gunmetal", bevel_w=0.018)
    mag_curve = [
        (0.0, 0.78,  0.18, 0.112, 0.138),
        (0.0, 0.79, -0.02, 0.110, 0.136),
        (0.0, 0.82, -0.22, 0.110, 0.136),
        (0.0, 0.88, -0.42, 0.110, 0.135),
        (0.0, 0.96, -0.60, 0.108, 0.134),
        (0.0, 1.04, -0.72, 0.108, 0.134),
    ]
    add_lofted_prism(bm, mag_curve, "Dark_Polymer", segs=8)
    add_beveled_box(bm, (0.24, 0.31, 0.08), (0.0, 1.06, -0.75), "Brass_Hardware", bevel_w=0.014, rot_deg=(24, 0, 0))
    for rz, ry in ((-0.12, 0.80), (-0.34, 0.85), (-0.54, 0.93)):
        add_beveled_box(bm, (0.235, 0.26, 0.045), (0.0, ry, rz), "Forged_Gunmetal", bevel_w=0.006, rot_deg=(16, 0, 0))

    # Vertical Front Tactical Foregrip wrapped in leather
    add_cyl(bm, 0.105, 0.095, 0.52, (0.0, 1.24, 0.06), "Wood_Leather", segs=8, axis="Z", rot_deg=(-5, 0, 0))
    add_beveled_box(bm, (0.24, 0.24, 0.10), (0.0, 1.22, 0.30), "Scrap_Rust", bevel_w=0.014)

    # Perforated Barrel Shroud / Heavy Compensator Muzzle
    add_cyl(bm, 0.135, 0.135, 0.62, (0.0, 1.56, 0.54), "Scrap_Rust", segs=10, axis="Y")
    add_cyl(bm, 0.095, 0.095, 0.22, (0.0, 1.92, 0.54), "Honed_Steel", segs=10, axis="Y")
    for sy in (1.40, 1.56, 1.72):
        add_beveled_box(bm, (0.29, 0.07, 0.07), (0.0, sy, 0.58), "Dark_Polymer", bevel_w=0.005)

    # Rear Skeleton Twin-Strut Tubular Steel Buttstock (y = -0.26..-0.88)
    add_beveled_box(bm, (0.34, 0.14, 0.28), (0.0, -0.31, 0.50), "Scrap_Rust", bevel_w=0.018)
    add_cyl(bm, 0.038, 0.038, 0.56, (0.09, -0.58, 0.56), "Honed_Steel", segs=8, axis="Y")
    add_cyl(bm, 0.038, 0.038, 0.56, (-0.09, -0.58, 0.42), "Honed_Steel", segs=8, axis="Y")
    add_beveled_box(bm, (0.26, 0.10, 0.44), (0.0, -0.86, 0.46), "Dark_Polymer", bevel_w=0.018)

    # Hooded front post & rear drum sight
    add_cyl(bm, 0.075, 0.075, 0.10, (0.0, -0.14, 0.80), "Forged_Gunmetal", segs=10, axis="Y")
    add_cyl(bm, 0.075, 0.075, 0.08, (0.0, 1.18, 0.80), "Forged_Gunmetal", segs=10, axis="Y")
    add_beveled_box(bm, (0.04, 0.06, 0.08), (0.0, 1.18, 0.80), "Crimson_Shell", bevel_w=0.004)

    obj = finalize_object("SmgMesh", bm, mat, col)
    muzzle_blender = (0.0, 2.04, 0.54)
    return obj, muzzle_blender


# ---------------------------------------------------------------------------
# Export & Studio Contact Sheet Renderer
# ---------------------------------------------------------------------------
def measure_and_export(obj: bpy.types.Object, weapon_id: str, muzzle_b: tuple[float, float, float]) -> dict:
    obj.data.calc_loop_triangles()
    verts = len(obj.data.vertices)
    tris = len(obj.data.loop_triangles)
    coords = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
    min_v = Vector((min(v.x for v in coords), min(v.y for v in coords), min(v.z for v in coords)))
    max_v = Vector((max(v.x for v in coords), max(v.y for v in coords), max(v.z for v in coords)))
    center = (min_v + max_v) * 0.5
    dims = max_v - min_v

    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj

    glb_path = os.path.join(OUT_DIR, f"{weapon_id}.glb")
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_texcoords=True,
        export_normals=True,
    )
    obj.select_set(False)

    # Exact Roblox Tool Handle offset after Open Cloud Z-mirror + CFrame.Angles(0, math.pi, 0):
    # Blender (bx, by, bz) -> Roblox (-bx, +bz, -by)
    rbx_mesh_offset = [-round(center.x, 4), round(center.z, 4), -round(center.y, 4)]
    rbx_muzzle_pos = [-round(muzzle_b[0], 4), round(muzzle_b[2], 4), -round(muzzle_b[1], 4)]

    info = {
        "weaponId": weapon_id,
        "meshName": obj.name,
        "verts": verts,
        "tris": tris,
        "sizeStuds": [round(dims.x, 3), round(dims.z, 3), round(dims.y, 3)],
        "robloxMeshOffsetFromHandle": rbx_mesh_offset,
        "robloxMuzzleFromHandle": rbx_muzzle_pos,
        "glbFile": glb_path,
    }
    print(f"FIREARM_METRIC | {json.dumps(info)}")
    return info


def render_showcase(pistol_obj, shotgun_obj, smg_obj):
    scene = bpy.context.scene
    # Check available EEVEE engine name across Blender 4.2 / 5.0+
    engines = {e.identifier for e in scene.render.bl_rna.properties["engine"].enum_items}
    scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in engines else "BLENDER_EEVEE"
    scene.render.resolution_x = 1600
    scene.render.resolution_y = 900
    scene.render.image_settings.file_format = "PNG"

    world = bpy.data.worlds.new("FirearmsStudio")
    scene.world = world
    world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.048, 0.055, 0.068, 1.0)
    bg.inputs["Strength"].default_value = 0.95

    # Arrange copies vertically in a studio rack for 1-glance inspection!
    showcase_col = bpy.data.collections.new("Showcase")
    scene.collection.children.link(showcase_col)

    placements = [
        (shotgun_obj, Vector((0.0, -0.95,  2.15))),
        (smg_obj,     Vector((0.0, -0.35, -0.05))),
        (pistol_obj,  Vector((0.0, -0.15, -2.15))),
    ]
    copies = []
    for src, pos in placements:
        c = src.copy()
        c.location = pos
        showcase_col.objects.link(c)
        copies.append(c)
        src.hide_render = True

    def add_light(name, loc, target, energy, size, color):
        ld = bpy.data.lights.new(name, type="AREA")
        ld.energy = energy
        ld.size = size
        ld.color = color
        lo = bpy.data.objects.new(name, ld)
        showcase_col.objects.link(lo)
        lo.location = loc
        lo.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()

    center = Vector((0.0, 0.35, 0.15))
    add_light("Key", (-6.8, -2.2, 4.4), center, 520.0, 4.5, (1.0, 0.96, 0.90))
    add_light("Rim", (6.2, 3.6, 3.4), center, 460.0, 3.8, (0.72, 0.86, 1.0))
    add_light("Fill", (-5.5, 3.5, -2.2), center, 240.0, 4.8, (0.95, 0.85, 0.76))

    cam_d = bpy.data.cameras.new("Cam")
    cam_d.lens = 36.0
    cam = bpy.data.objects.new("Cam", cam_d)
    showcase_col.objects.link(cam)
    scene.camera = cam

    # 3/4 Ejection-port right-side view (-X in Blender)
    cam.location = Vector((-9.4, -2.10, 0.35))
    cam.rotation_euler = (Vector((0.0, 0.35, 0.15)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    preview_34 = os.path.join(OUT_DIR, "preview_firearms_p0.png")
    scene.render.filepath = preview_34
    bpy.ops.render.render(write_still=True)

    # Left-side view (+X in Blender, showing Shotgun 4-shell saddle & SMG charging handle!)
    cam.location = Vector((9.4, -1.90, 0.35))
    cam.rotation_euler = (Vector((0.0, 0.35, 0.15)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    preview_left = os.path.join(OUT_DIR, "preview_firearms_left.png")
    scene.render.filepath = preview_left
    bpy.ops.render.render(write_still=True)

    for c in copies:
        bpy.data.objects.remove(c, do_unlink=True)
    for src, _ in placements:
        src.hide_render = False


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0

    img_alb, img_orm, img_nrm = generate_firearms_atlas(512)
    mat = build_pbr_material("Firearms_PBR", img_alb, img_orm, img_nrm)

    col = bpy.data.collections.new("FirearmsP0")
    scene.collection.children.link(col)

    pistol_obj, pistol_muz = build_block_pistol(mat, col)
    shotgun_obj, shotgun_muz = build_block_shotgun(mat, col)
    smg_obj, smg_muz = build_block_smg(mat, col)

    metrics = {
        "BlockPistol": measure_and_export(pistol_obj, "BlockPistol", pistol_muz),
        "BlockShotgun": measure_and_export(shotgun_obj, "BlockShotgun", shotgun_muz),
        "BlockSMG": measure_and_export(smg_obj, "BlockSMG", smg_muz),
    }
    with open(os.path.join(OUT_DIR, "firearms_metrics.json"), "w", encoding="utf-8") as fh:
        json.dump(metrics, fh, indent=2)

    render_showcase(pistol_obj, shotgun_obj, smg_obj)

    blend_path = os.path.join(OUT_DIR, "FirearmsP0.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print("BATCH1_FIREARMS_DONE |", blend_path)


if __name__ == "__main__":
    main()
