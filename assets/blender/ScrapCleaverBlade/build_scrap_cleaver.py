"""
Blender 5.2.1 LTS headless generator for ScrapCleaverBlade (Scrap-Modern + Stylized Low-Poly).

Coordinate convention (1 Blender unit = 1 Roblox stud):
- Origin (0, 0, 0) = center of closed-fist Handle grip
- Blender +Z -> Roblox +Y (upward along blade, ~3.0 studs blade length)
- Blender +Y -> Roblox -Z (forward sharp cutting edge)
- Blender -Y -> Roblox +Z (backward thick forged spine)
- Blender +X -> Roblox +X (blade thickness right/left)
"""

import math
import os
import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector

OUT_DIR = os.path.dirname(os.path.abspath(__file__))
TEX_DIR = os.path.join(OUT_DIR, "textures")
os.makedirs(TEX_DIR, exist_ok=True)


# ---------------------------------------------------------------------------
# 1. Procedural Stylized PBR Atlas (1024x1024, 3x2 tiled regions with padding)
# ---------------------------------------------------------------------------
# Region UV bounds (u0, v0, u1, v1) with safe inset for zero mipmap bleeding:
# Col 0 (0.00..0.333): Row 0 = Steel_Edge,   Row 1 = Blade_Body
# Col 1 (0.333..0.666): Row 0 = Scrap_Rust,  Row 1 = Leather_Wrap
# Col 2 (0.666..1.000): Row 0 = Dark_Strap,  Row 1 = Brass_Bolts
ATLAS_REGIONS = {
    "Steel_Edge":   (0.015, 0.015, 0.318, 0.485),
    "Blade_Body":   (0.015, 0.515, 0.318, 0.985),
    "Scrap_Rust":   (0.348, 0.015, 0.652, 0.485),
    "Leather_Wrap": (0.348, 0.515, 0.652, 0.985),
    "Dark_Strap":   (0.682, 0.015, 0.985, 0.485),
    "Brass_Bolts":  (0.682, 0.515, 0.985, 0.985),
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
        0.55 * _value_noise(h, w, 48, seed)
        + 0.30 * _value_noise(h, w, 18, seed + 17)
        + 0.15 * _value_noise(h, w, 7, seed + 41)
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


def generate_pbr_atlas(size: int = 512):
    albedo = np.zeros((size, size, 4), dtype=np.float32)
    albedo[:, :, 3] = 1.0
    rough = np.ones((size, size, 4), dtype=np.float32)
    metal = np.zeros((size, size, 4), dtype=np.float32)
    metal[:, :, 3] = 1.0
    height = np.full((size, size), 0.5, dtype=np.float32)

    col_w = size // 3
    row_h = size // 2

    def fill_tile(col: int, row: int, base_rgb, var_rgb, rough_base, rough_var, met_base, met_var, pattern: str, seed: int):
        x0 = col * col_w
        x1 = size if col == 2 else (col + 1) * col_w
        y0 = row * row_h
        y1 = size if row == 1 else (row + 1) * row_h
        th, tw = y1 - y0, x1 - x0

        n = _fbm(th, tw, seed)
        yy = np.linspace(0.0, 1.0, th, dtype=np.float32)[:, None]
        xx = np.linspace(0.0, 1.0, tw, dtype=np.float32)[None, :]

        if pattern == "grind":
            # Honed razor steel bevel: fine diagonal whetstone sharpening streaks + bright keen edge sheen
            diag = (xx * 2.4 + yy * 5.5) * 42.0
            fine = np.sin((diag + n * 1.8) * math.pi) * 0.5 + 0.5
            streak = _value_noise(max(2, th // 6), tw, 12, seed + 3)
            streak = np.repeat(streak, int(math.ceil(th / streak.shape[0])), axis=0)[:th, :tw]
            mix_t = np.clip(0.35 + streak * 0.30 + fine * 0.20 + (1.0 - xx) * 0.15, 0.0, 1.0)
            h_tile = 0.50 + (fine - 0.5) * 0.05 + (streak - 0.5) * 0.04
        elif pattern == "forged":
            # Stylized brushed dark forged gunmetal: directional steel grain + subtle hand-forged tonal bands (no blurry blobs)
            aniso = _value_noise(th, max(2, tw // 5), 14, seed + 5)
            aniso = np.repeat(aniso, int(math.ceil(tw / aniso.shape[1])), axis=1)[:th, :tw]
            fine_brush = _value_noise(th, max(2, tw // 8), 5, seed + 19)
            fine_brush = np.repeat(fine_brush, int(math.ceil(tw / fine_brush.shape[1])), axis=1)[:th, :tw]
            vert_grad = 0.78 + 0.34 * np.sin(yy * math.pi)
            mix_t = np.clip((aniso * 0.52 + fine_brush * 0.30 + n * 0.18) * vert_grad, 0.0, 1.0)
            h_tile = 0.50 + (fine_brush - 0.5) * 0.10 + (aniso - 0.5) * 0.08
        elif pattern == "rust":
            # Weathered dark oxidized scrap iron with brushed metallic scratches (deep industrial iron-rust, not flat orange)
            aniso = _value_noise(th, max(2, tw // 4), 10, seed + 13)
            aniso = np.repeat(aniso, int(math.ceil(tw / aniso.shape[1])), axis=1)[:th, :tw]
            flakes = np.clip((n - 0.42) * 2.1, 0.0, 1.0)
            mix_t = np.clip(flakes * 0.55 + aniso * 0.45, 0.0, 1.0)
            h_tile = 0.49 + (aniso - 0.5) * 0.12 + (flakes - 0.5) * 0.08
        elif pattern == "leather":
            # Stylized worn leather/cloth grip wrap: crisp woven crosshatch + darker stitched edges for chunky depth
            weave = (np.sin(xx * 56.0 * math.pi) * np.sin(yy * 56.0 * math.pi)) * 0.5 + 0.5
            edge_ao = 1.0 - 0.38 * (np.abs(yy - 0.5) * 2.0) ** 2.0
            mix_t = np.clip((n * 0.58 + weave * 0.42) * edge_ao, 0.0, 1.0)
            h_tile = 0.50 + (weave - 0.5) * 0.12 + (n - 0.5) * 0.09
        elif pattern == "strap":
            # Dark weathered grip core / leather tie
            grain = _value_noise(th, tw, 12, seed + 21)
            mix_t = np.clip(n * 0.55 + grain * 0.45, 0.0, 1.0)
            h_tile = 0.50 + (grain - 0.5) * 0.09
        else:
            # Weathered antique brass hardware with subtle brushed sheen
            brush = _value_noise(th, max(2, tw // 4), 12, seed + 31)
            brush = np.repeat(brush, int(math.ceil(tw / brush.shape[1])), axis=1)[:th, :tw]
            mix_t = np.clip(n * 0.35 + brush * 0.65, 0.0, 1.0)
            h_tile = 0.50 + (brush - 0.5) * 0.07

        b_rgb = np.array(base_rgb, dtype=np.float32)[None, None, :]
        v_rgb = np.array(var_rgb, dtype=np.float32)[None, None, :]
        tile_rgb = np.clip(b_rgb + (v_rgb - b_rgb) * mix_t[:, :, None], 0.0, 1.0)
        tile_r = np.clip(rough_base + (mix_t - 0.5) * rough_var, 0.10, 0.94)
        tile_m = np.clip(met_base + (mix_t - 0.5) * met_var, 0.0, 1.0)

        albedo[y0:y1, x0:x1, :3] = tile_rgb
        rough[y0:y1, x0:x1, :3] = tile_r[:, :, None]
        metal[y0:y1, x0:x1, :3] = tile_m[:, :, None]
        height[y0:y1, x0:x1] = h_tile

    # Populate all 6 stylized Scrap-Modern regions (clean, high-contrast AAA stylized palette)
    fill_tile(0, 0, (0.78, 0.82, 0.88), (0.95, 0.97, 1.00), 0.21, 0.10, 0.94, 0.04, "grind", 101)
    fill_tile(0, 1, (0.14, 0.16, 0.19), (0.28, 0.31, 0.36), 0.44, 0.18, 0.86, 0.10, "forged", 202)
    fill_tile(1, 0, (0.24, 0.13, 0.09), (0.44, 0.23, 0.14), 0.62, 0.20, 0.58, 0.26, "rust", 303)
    fill_tile(1, 1, (0.26, 0.16, 0.10), (0.44, 0.29, 0.19), 0.82, 0.14, 0.00, 0.00, "leather", 404)
    fill_tile(2, 0, (0.10, 0.09, 0.08), (0.20, 0.17, 0.15), 0.86, 0.12, 0.02, 0.02, "strap", 505)
    fill_tile(2, 1, (0.58, 0.43, 0.18), (0.86, 0.69, 0.32), 0.34, 0.14, 0.90, 0.08, "brass", 606)

    # Convert height buffer into clean subtle OpenGL tangent-space Normal Map
    gy, gx = np.gradient(height)
    strength = 1.35
    nx = -gx * strength
    ny = -gy * strength
    nz = np.ones_like(height)
    inv_len = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz)
    normal = np.ones((size, size, 4), dtype=np.float32)
    normal[:, :, 0] = np.clip(nx * inv_len * 0.5 + 0.5, 0.0, 1.0)
    normal[:, :, 1] = np.clip(ny * inv_len * 0.5 + 0.5, 0.0, 1.0)
    normal[:, :, 2] = np.clip(nz * inv_len * 0.5 + 0.5, 0.0, 1.0)

    # glTF 2.0 standard packed ORM texture (R=1.0 AO, G=Roughness, B=Metallic) eliminates multi-sampler warnings
    orm = np.ones((size, size, 4), dtype=np.float32)
    orm[:, :, 0] = 1.0
    orm[:, :, 1] = rough[:, :, 0]
    orm[:, :, 2] = metal[:, :, 0]

    img_albedo = _save_png(os.path.join(TEX_DIR, "ScrapCleaverBlade_Albedo.png"), albedo, "sRGB")
    _save_png(os.path.join(TEX_DIR, "ScrapCleaverBlade_Roughness.png"), rough, "Non-Color")
    _save_png(os.path.join(TEX_DIR, "ScrapCleaverBlade_Metallic.png"), metal, "Non-Color")
    img_orm = _save_png(os.path.join(TEX_DIR, "ScrapCleaverBlade_ORM.png"), orm, "Non-Color")
    img_normal = _save_png(os.path.join(TEX_DIR, "ScrapCleaverBlade_Normal.png"), normal, "Non-Color")
    return img_albedo, img_orm, img_normal


def build_pbr_material(img_albedo, img_orm, img_normal) -> bpy.types.Material:
    mat = bpy.data.materials.new("ScrapCleaver_PBR")
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (540, 0)

    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (200, 0)
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    def add_tex(img, y_pos: int):
        n = nt.nodes.new("ShaderNodeTexImage")
        n.image = img
        n.location = (-420, y_pos)
        return n

    n_alb = add_tex(img_albedo, 280)
    n_orm = add_tex(img_orm, -20)
    n_nrm = add_tex(img_normal, -340)

    n_sep = nt.nodes.new("ShaderNodeSeparateColor")
    n_sep.location = (-100, -20)

    n_nmap = nt.nodes.new("ShaderNodeNormalMap")
    n_nmap.location = (-80, -340)
    n_nmap.inputs["Strength"].default_value = 0.42

    nt.links.new(n_alb.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(n_orm.outputs["Color"], n_sep.inputs["Color"])
    nt.links.new(n_sep.outputs["Green"], bsdf.inputs["Roughness"])
    nt.links.new(n_sep.outputs["Blue"], bsdf.inputs["Metallic"])
    nt.links.new(n_nrm.outputs["Color"], n_nmap.inputs["Color"])
    nt.links.new(n_nmap.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


# ---------------------------------------------------------------------------
# 2. BMesh Utilities (clean box-projected UVs mapped into target atlas tile)
# ---------------------------------------------------------------------------
def assign_region_uvs(bm: bmesh.types.BMesh, region_name: str, faces=None):
    uv_layer = bm.loops.layers.uv.verify()
    u0, v0, u1, v1 = ATLAS_REGIONS[region_name]
    du = u1 - u0
    dv = v1 - v0

    target_faces = list(bm.faces) if faces is None else list(faces)
    if not target_faces:
        return

    # Compute local bounds so UVs spread neatly across the atlas region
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
                lu = (co.y - min_y) / sy
                lv = (co.z - min_z) / sz
            elif ay >= ax and ay >= az:
                lu = (co.x - min_x) / sx
                lv = (co.z - min_z) / sz
            else:
                lu = (co.x - min_x) / sx
                lv = (co.y - min_y) / sy
            loop[uv_layer].uv = (u0 + lu * du, v0 + lv * dv)


def create_mesh_object(name: str, bm: bmesh.types.BMesh, mat: bpy.types.Material, collection, auto_smooth_deg: float = 34.0):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    obj.data.materials.append(mat)

    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.shade_auto_smooth(use_auto_smooth=True, angle=math.radians(auto_smooth_deg))
    obj.select_set(False)
    return obj


def add_hex_bolt(bm: bmesh.types.BMesh, center: Vector, axis_x: float, radius: float, height: float, region_name: str):
    """Stylized chamfered hex bolt head oriented along +/-X (axis_x = +1 or -1)."""
    prev_faces = set(bm.faces)
    res = bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=6,
        radius1=radius,
        radius2=radius * 0.86,
        depth=height,
    )
    verts = res["verts"]
    rot = Matrix.Rotation(math.pi * 0.5 * axis_x, 4, "Y")
    bmesh.ops.rotate(bm, verts=verts, cent=(0, 0, 0), matrix=rot)
    bmesh.ops.translate(bm, verts=verts, vec=center)
    new_faces = [f for f in bm.faces if f not in prev_faces]
    assign_region_uvs(bm, region_name, new_faces)


# ---------------------------------------------------------------------------
# 3. Weapon Geometry Builders (Scrap-Modern + Stylized Low-Poly)
# ---------------------------------------------------------------------------
def build_handle(mat, col):
    """Octagonal ergonomic handle core with slight palm swell (Handle origin = 0,0,0)."""
    bm = bmesh.new()
    # Profile stations: (z, rx, ry, y_offset)
    stations = [
        (-0.58, 0.095, 0.125, -0.015),
        (-0.42, 0.112, 0.145, -0.006),
        (-0.12, 0.120, 0.155, 0.004),
        (0.18, 0.116, 0.148, 0.008),
        (0.46, 0.106, 0.136, 0.002),
        (0.56, 0.110, 0.142, 0.000),
    ]
    rings = []
    segs = 8
    for z, rx, ry, y_off in stations:
        ring = []
        for i in range(segs):
            ang = (i + 0.5) * (2.0 * math.pi / segs)
            v = bm.verts.new((math.cos(ang) * rx, math.sin(ang) * ry + y_off, z))
            ring.append(v)
        rings.append(ring)

    for r_idx in range(len(rings) - 1):
        r0, r1 = rings[r_idx], rings[r_idx + 1]
        for i in range(segs):
            ni = (i + 1) % segs
            bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    assign_region_uvs(bm, "Dark_Strap")
    return create_mesh_object("Handle", bm, mat, col, 32.0)


def build_grip_wrap(mat, col):
    """Chunky stylized overlapping spiral leather/cloth wrap bands + collar tie."""
    bm = bmesh.new()
    segs = 10
    band_count = 7
    z_start = -0.46
    z_end = 0.44
    step = (z_end - z_start) / band_count

    for b in range(band_count):
        prev_faces = set(bm.faces)
        zc = z_start + (b + 0.5) * step
        tilt = math.radians(10.5 if (b % 2 == 0) else 8.5)
        thick_bonus = 0.018 + (0.006 if (b % 2 == 0) else 0.0)
        rx_outer = 0.126 + thick_bonus - abs(zc) * 0.015
        ry_outer = 0.160 + thick_bonus - abs(zc) * 0.018
        band_h = step * 1.18

        r_bot, r_mid, r_top = [], [], []
        for i in range(segs):
            ang = i * (2.0 * math.pi / segs)
            cx = math.cos(ang)
            cy = math.sin(ang)
            z_tilt = cy * math.sin(tilt) * 0.15
            # Slight lip chamfer at top & bottom of each chunky leather strip
            r_bot.append(bm.verts.new((cx * (rx_outer - 0.014), cy * (ry_outer - 0.014), zc - band_h * 0.50 + z_tilt)))
            r_mid.append(bm.verts.new((cx * rx_outer, cy * ry_outer, zc + z_tilt)))
            r_top.append(bm.verts.new((cx * (rx_outer - 0.014), cy * (ry_outer - 0.014), zc + band_h * 0.50 + z_tilt)))

        for i in range(segs):
            ni = (i + 1) % segs
            bm.faces.new((r_bot[i], r_bot[ni], r_mid[ni], r_mid[i]))
            bm.faces.new((r_mid[i], r_mid[ni], r_top[ni], r_top[i]))
        bm.faces.new(list(reversed(r_bot)))
        bm.faces.new(r_top)

        new_faces = [f for f in bm.faces if f not in prev_faces]
        region = "Leather_Wrap" if (b != 0 and b != band_count - 1) else "Dark_Strap"
        bmesh.ops.recalc_face_normals(bm, faces=new_faces)
        assign_region_uvs(bm, region, new_faces)

    return create_mesh_object("GripWrap", bm, mat, col, 35.0)


def build_pommel(mat, col):
    """Heavy beveled hex scrap pommel + lanyard ring + brass cross-pin."""
    bm = bmesh.new()

    # Main chunky flared octagonal pommel cap
    stations = [
        (-0.54, 0.120, 0.155, -0.010),
        (-0.59, 0.165, 0.205, -0.015),
        (-0.71, 0.175, 0.215, -0.020),
        (-0.77, 0.125, 0.155, -0.022),
    ]
    rings = []
    segs = 8
    for z, rx, ry, y_off in stations:
        ring = []
        for i in range(segs):
            ang = (i + 0.5) * (2.0 * math.pi / segs)
            ring.append(bm.verts.new((math.cos(ang) * rx, math.sin(ang) * ry + y_off, z)))
        rings.append(ring)

    for idx in range(len(rings) - 1):
        r0, r1 = rings[idx], rings[idx + 1]
        for i in range(segs):
            ni = (i + 1) % segs
            bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    assign_region_uvs(bm, "Blade_Body")

    # Side hex rivets in brass
    add_hex_bolt(bm, Vector((0.172, -0.018, -0.65)), 1.0, 0.044, 0.032, "Brass_Bolts")
    add_hex_bolt(bm, Vector((-0.172, -0.018, -0.65)), -1.0, 0.044, 0.032, "Brass_Bolts")

    # Chunky octagonal lanyard ring hanging below pommel
    prev_faces = set(bm.faces)
    major_r = 0.085
    minor_r = 0.024
    ring_segs = 10
    tube_segs = 6
    torus_rings = []
    for i in range(ring_segs):
        theta = i * (2.0 * math.pi / ring_segs)
        cy = math.cos(theta) * major_r
        cz = math.sin(theta) * major_r
        t_ring = []
        for j in range(tube_segs):
            phi = j * (2.0 * math.pi / tube_segs)
            px = math.sin(phi) * minor_r
            rad_off = math.cos(phi) * minor_r
            py = cy + math.cos(theta) * rad_off - 0.022
            pz = cz + math.sin(theta) * rad_off - 0.835
            t_ring.append(bm.verts.new((px, py, pz)))
        torus_rings.append(t_ring)
    for i in range(ring_segs):
        ni = (i + 1) % ring_segs
        r0, r1 = torus_rings[i], torus_rings[ni]
        for j in range(tube_segs):
            nj = (j + 1) % tube_segs
            bm.faces.new((r0[j], r1[j], r1[nj], r0[nj]))
    ring_faces = [f for f in bm.faces if f not in prev_faces]
    bmesh.ops.recalc_face_normals(bm, faces=ring_faces)
    assign_region_uvs(bm, "Brass_Bolts", ring_faces)

    return create_mesh_object("Pommel", bm, mat, col, 30.0)


def build_guard(mat, col):
    """Asymmetric Scrap-Modern forged crossguard with knuckle spur & bolted side clamps."""
    bm = bmesh.new()

    # Crossguard profile along Y-Z plane (swept forward-down on +Y edge side as knuckle spur)
    # Points ordered CCW in (y, z) plane:
    yz_profile = [
        (-0.34, 0.56),   # Rear spine quillon bottom
        (0.18, 0.54),    # Center underside
        (0.42, 0.44),    # Aggressive forward knuckle-guard spur tip bottom
        (0.50, 0.50),    # Spur front bevel tip
        (0.44, 0.64),    # Front upper shoulder
        (0.16, 0.70),    # Blade seat front
        (-0.24, 0.72),   # Blade seat back
        (-0.38, 0.66),   # Rear spine quillon top bevel
    ]
    half_x = 0.165
    bevel_x = 0.195

    # Extrude 3-slice beveled plate along X (-bevel_x -> -half_x ... +half_x -> +bevel_x)
    # Inner face smaller than middle for crisp stylized chamfer!
    def ring_at(x_val: float, shrink: float):
        cy = sum(p[0] for p in yz_profile) / len(yz_profile)
        cz = sum(p[1] for p in yz_profile) / len(yz_profile)
        pts = []
        for py, pz in yz_profile:
            sy = cy + (py - cy) * shrink
            sz = cz + (pz - cz) * shrink
            pts.append(bm.verts.new((x_val, sy, sz)))
        return pts

    r_l0 = ring_at(-bevel_x, 0.86)
    r_l1 = ring_at(-half_x, 1.00)
    r_r1 = ring_at(half_x, 1.00)
    r_r0 = ring_at(bevel_x, 0.86)

    n = len(yz_profile)
    for ra, rb in ((r_l0, r_l1), (r_l1, r_r1), (r_r1, r_r0)):
        for i in range(n):
            ni = (i + 1) % n
            bm.faces.new((ra[i], ra[ni], rb[ni], rb[i]))
    bm.faces.new(list(reversed(r_l0)))
    bm.faces.new(r_r0)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    assign_region_uvs(bm, "Blade_Body")

    # Bolted rust-iron scrap reinforcement collar gripping the base of the blade cleanly
    prev_faces = set(bm.faces)
    res = bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, verts=res["verts"], vec=(0.22, 0.50, 0.14))
    bmesh.ops.translate(bm, verts=res["verts"], vec=(0.0, -0.01, 0.70))
    bmesh.ops.bevel(
        bm,
        geom=[e for e in bm.edges if all(v in res["verts"] for v in e.verts)],
        offset=0.022,
        segments=1,
        affect="EDGES",
        clamp_overlap=True,
    )
    clamp_faces = [f for f in bm.faces if f not in prev_faces]
    bmesh.ops.recalc_face_normals(bm, faces=clamp_faces)
    assign_region_uvs(bm, "Scrap_Rust", clamp_faces)

    # Stylized oversized hex bolts securing the guard & ricasso clamp
    add_hex_bolt(bm, Vector((0.196, 0.06, 0.61)), 1.0, 0.048, 0.036, "Brass_Bolts")
    add_hex_bolt(bm, Vector((-0.196, 0.06, 0.61)), -1.0, 0.048, 0.036, "Brass_Bolts")
    add_hex_bolt(bm, Vector((0.116, -0.14, 0.71)), 1.0, 0.036, 0.028, "Brass_Bolts")
    add_hex_bolt(bm, Vector((-0.116, -0.14, 0.71)), -1.0, 0.036, 0.028, "Brass_Bolts")
    add_hex_bolt(bm, Vector((0.116, 0.12, 0.71)), 1.0, 0.036, 0.028, "Brass_Bolts")
    add_hex_bolt(bm, Vector((-0.116, 0.12, 0.71)), -1.0, 0.036, 0.028, "Brass_Bolts")

    return create_mesh_object("Guard", bm, mat, col, 28.0)


def build_blade(mat, col):
    """
    Sculpted Scrap-Modern Cleaver Blade (z = 0.68..3.68, ~3.00 studs length):
    - True wedge cross-section: thick forged spine (-Y) -> fuller groove -> honed bevel -> razor edge (+Y)
    - Contoured expanding cleaver belly + sharpening choil + brutal angled clip-point tip
    - Carved scrap spine notches + clean pierced octagonal cleaver hole + bolted spine reinforcement bracket
    """
    bm = bmesh.new()

    # Lofted stations: (z, y_spine, y_bevel_shoulder, y_edge, half_x_spine, half_x_mid, fuller_depth)
    # Sharp edge = +Y (Roblox -Z), Spine = -Y (Roblox +Z)
    stations = [
        # Ricasso base seated inside guard
        (0.68, -0.22,  0.14,  0.22, 0.060, 0.056, 0.000),
        # Finger/sharpening choil notch right above guard
        (0.84, -0.23,  0.10,  0.16, 0.060, 0.056, 0.000),
        (0.96, -0.24,  0.16,  0.28, 0.058, 0.054, 0.004),
        # Expanding heavy cleaver belly with forged fuller & spine notches
        (1.24, -0.26,  0.18,  0.32, 0.056, 0.052, 0.015),
        (1.56, -0.28,  0.20,  0.35, 0.055, 0.050, 0.018),
        # Spine notch 1
        (1.66, -0.21,  0.21,  0.36, 0.054, 0.050, 0.018),
        (1.74, -0.29,  0.22,  0.37, 0.054, 0.050, 0.018),
        # Spine notch 2
        (1.92, -0.30,  0.23,  0.39, 0.053, 0.049, 0.018),
        (2.01, -0.22,  0.24,  0.40, 0.052, 0.048, 0.018),
        (2.09, -0.31,  0.24,  0.41, 0.052, 0.048, 0.018),
        # Spine notch 3
        (2.28, -0.32,  0.25,  0.42, 0.050, 0.047, 0.017),
        (2.36, -0.24,  0.25,  0.43, 0.050, 0.046, 0.016),
        (2.44, -0.33,  0.26,  0.44, 0.049, 0.046, 0.014),
        # Upper heavy butcher-cleaver flare (before tip)
        (2.74, -0.35,  0.27,  0.46, 0.048, 0.044, 0.008),
        (3.04, -0.36,  0.27,  0.46, 0.046, 0.042, 0.000),
        # Brutal clip-point cleaver tip sweeping forward to lethal thrust point
        (3.32, -0.14,  0.25,  0.43, 0.036, 0.032, 0.000),
        (3.52,  0.10,  0.24,  0.39, 0.024, 0.022, 0.000),
        (3.66,  0.30,  0.31,  0.35, 0.010, 0.008, 0.000),
    ]

    # Each cross-section ring has 10 vertices around perimeter (CCW viewed from +Z):
    # 0: Spine Center-Back (0, y_spine, z)
    # 1: Spine Right Bevel (+hx_sp*0.72, y_spine + 0.025, z)
    # 2: Upper Fuller Right (+hx_mid, y_fuller_back, z)
    # 3: Fuller Groove Right (+hx_mid - f_dep, y_fuller_mid, z)
    # 4: Bevel Shoulder Right (+hx_mid*0.82, y_bevel, z)
    # 5: Razor Cutting Edge (+0.004, y_edge, z)  -- welded to crisp thin edge!
    # 6: Bevel Shoulder Left (-hx_mid*0.82, y_bevel, z)
    # 7: Fuller Groove Left (-hx_mid + f_dep, y_fuller_mid, z)
    # 8: Upper Fuller Left (-hx_mid, y_fuller_back, z)
    # 9: Spine Left Bevel (-hx_sp*0.72, y_spine + 0.025, z)
    rings = []
    for z, y_sp, y_bev, y_edg, hx_sp, hx_mid, f_dep in stations:
        y_fback = y_sp + (y_bev - y_sp) * 0.28
        y_fmid = y_sp + (y_bev - y_sp) * 0.56
        sp_in = min(0.030, (y_bev - y_sp) * 0.12)
        ring = [
            bm.verts.new((0.0, y_sp, z)),
            bm.verts.new((hx_sp * 0.78, y_sp + sp_in, z)),
            bm.verts.new((hx_mid, y_fback, z)),
            bm.verts.new((max(0.006, hx_mid - f_dep), y_fmid, z)),
            bm.verts.new((hx_mid * 0.84, y_bev, z)),
            bm.verts.new((0.0, y_edg, z)),
            bm.verts.new((-hx_mid * 0.84, y_bev, z)),
            bm.verts.new((-max(0.006, hx_mid - f_dep), y_fmid, z)),
            bm.verts.new((-hx_mid, y_fback, z)),
            bm.verts.new((-hx_sp * 0.78, y_sp + sp_in, z)),
        ]
        rings.append(ring)

    edge_faces = []
    spine_faces = []
    body_faces = []

    n = 10
    for s_idx in range(len(rings) - 1):
        r0, r1 = rings[s_idx], rings[s_idx + 1]
        for i in range(n):
            ni = (i + 1) % n
            f = bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))
            if i in (4, 5):
                edge_faces.append(f)
            elif i in (0, 9):
                spine_faces.append(f)
            else:
                body_faces.append(f)

    # Bottom cap (hidden inside guard) & sharp top tip cap
    f_bot = bm.faces.new(list(reversed(rings[0])))
    f_top = bm.faces.new(rings[-1])
    body_faces.append(f_bot)
    edge_faces.append(f_top)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    assign_region_uvs(bm, "Steel_Edge", edge_faces)
    assign_region_uvs(bm, "Scrap_Rust", spine_faces)
    assign_region_uvs(bm, "Blade_Body", body_faces)

    # Create primary blade mesh object
    blade_obj = create_mesh_object("Blade", bm, mat, col, 30.0)

    # Pierce iconic stylized octagonal cleaver hanging hole near upper tip via clean Boolean Difference!
    bm_cut = bmesh.new()
    res = bmesh.ops.create_cone(
        bm_cut,
        cap_ends=True,
        cap_tris=False,
        segments=8,
        radius1=0.095,
        radius2=0.095,
        depth=0.40,
    )
    bmesh.ops.rotate(bm_cut, verts=res["verts"], cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi * 0.5, 4, "Y"))
    bmesh.ops.translate(bm_cut, verts=res["verts"], vec=(0.0, -0.05, 2.94))
    mesh_cut = bpy.data.meshes.new("HoleCutter")
    bm_cut.to_mesh(mesh_cut)
    bm_cut.free()
    cutter_obj = bpy.data.objects.new("HoleCutter", mesh_cut)
    col.objects.link(cutter_obj)

    bool_mod = blade_obj.modifiers.new("CleaverHole", "BOOLEAN")
    bool_mod.operation = "DIFFERENCE"
    bool_mod.solver = "EXACT"
    bool_mod.object = cutter_obj

    bpy.context.view_layer.objects.active = blade_obj
    blade_obj.select_set(True)
    bpy.ops.object.modifier_apply(modifier=bool_mod.name)
    bpy.ops.object.shade_auto_smooth(use_auto_smooth=True, angle=math.radians(30.0))
    blade_obj.select_set(False)

    # Remove temporary boolean cutter
    bpy.data.objects.remove(cutter_obj, do_unlink=True)
    bpy.data.meshes.remove(mesh_cut, do_unlink=True)

    # Re-assign clean UVs on inner boolean hole rim so it gets Scrap_Rust patina
    bm_post = bmesh.new()
    bm_post.from_mesh(blade_obj.data)
    hole_faces = [
        f for f in bm_post.faces
        if (f.calc_center_median() - Vector((0.0, -0.05, 2.94))).length < 0.125 and abs(f.normal.x) < 0.5
    ]
    if hole_faces:
        assign_region_uvs(bm_post, "Scrap_Rust", hole_faces)
    # Triangulate any n-gon produced around boolean hole cleanly for Roblox FBX/GLB compatibility
    ngons = [f for f in bm_post.faces if len(f.verts) > 4]
    if ngons:
        bmesh.ops.triangulate(bm_post, faces=ngons)
    bmesh.ops.recalc_face_normals(bm_post, faces=bm_post.faces)
    bm_post.to_mesh(blade_obj.data)
    bm_post.free()

    return blade_obj


def build_scrap_hardware(mat, col):
    """Bolted oxidized scrap-steel reinforcement strap hugging the lower blade spine + stylized hex rivets."""
    bm = bmesh.new()

    # Spine reinforcement strap hugging z = 0.78..1.38 along -Y spine
    strap_stations = [
        (0.76, -0.25, -0.02, 0.082),
        (0.96, -0.27, -0.03, 0.082),
        (1.22, -0.29, -0.05, 0.078),
        (1.42, -0.30, -0.12, 0.070),
    ]
    rings = []
    for z, y_back, y_front, hx in strap_stations:
        ring = [
            bm.verts.new((0.0, y_back - 0.02, z)),
            bm.verts.new((hx, y_back + 0.02, z)),
            bm.verts.new((hx * 0.92, y_front, z)),
            bm.verts.new((-hx * 0.92, y_front, z)),
            bm.verts.new((-hx, y_back + 0.02, z)),
        ]
        rings.append(ring)

    for idx in range(len(rings) - 1):
        r0, r1 = rings[idx], rings[idx + 1]
        for i in range(5):
            ni = (i + 1) % 5
            bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    assign_region_uvs(bm, "Scrap_Rust")

    # Brass rivets along the spine reinforcement strap
    for rz, ry in ((0.94, -0.14), (1.14, -0.16), (1.32, -0.19)):
        add_hex_bolt(bm, Vector((0.082, ry, rz)), 1.0, 0.034, 0.024, "Brass_Bolts")
        add_hex_bolt(bm, Vector((-0.082, ry, rz)), -1.0, 0.034, 0.024, "Brass_Bolts")

    # Small brass collar grommet rim around the upper cleaver hole for high-contrast detail
    prev_faces = set(bm.faces)
    res_l = bmesh.ops.create_cone(bm, cap_ends=False, segments=8, radius1=0.115, radius2=0.105, depth=0.016)
    bmesh.ops.rotate(bm, verts=res_l["verts"], cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi * 0.5, 4, "Y"))
    bmesh.ops.translate(bm, verts=res_l["verts"], vec=(0.044, -0.05, 2.94))
    res_r = bmesh.ops.create_cone(bm, cap_ends=False, segments=8, radius1=0.105, radius2=0.115, depth=0.016)
    bmesh.ops.rotate(bm, verts=res_r["verts"], cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi * 0.5, 4, "Y"))
    bmesh.ops.translate(bm, verts=res_r["verts"], vec=(-0.044, -0.05, 2.94))
    grom_faces = [f for f in bm.faces if f not in prev_faces]
    bmesh.ops.recalc_face_normals(bm, faces=grom_faces)
    assign_region_uvs(bm, "Brass_Bolts", grom_faces)

    return create_mesh_object("ScrapHardware", bm, mat, col, 28.0)


# ---------------------------------------------------------------------------
# 4. Studio Lighting & Lightweight EEVEE Preview Renderer
# ---------------------------------------------------------------------------
def setup_studio_and_render(weapon_objs):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.eevee.taa_render_samples = 24
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "AgX"

    # Clean dark charcoal studio background so bright steel edge pops
    world = bpy.data.worlds.new("StudioWorld")
    scene.world = world
    wnt = world.node_tree
    bg = [n for n in wnt.nodes if n.type == "BACKGROUND"][0]
    bg.inputs["Color"].default_value = (0.045, 0.052, 0.065, 1.0)
    bg.inputs["Strength"].default_value = 0.85

    studio_col = bpy.data.collections.new("StudioRig")
    scene.collection.children.link(studio_col)

    def add_area(name, loc, target, energy, size, color):
        ldata = bpy.data.lights.new(name, type="AREA")
        ldata.energy = energy
        ldata.size = size
        ldata.color = color
        lobj = bpy.data.objects.new(name, ldata)
        studio_col.objects.link(lobj)
        lobj.location = loc
        direction = Vector(target) - Vector(loc)
        lobj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        return lobj

    center = Vector((0.0, 0.05, 1.45))
    # Key warm-white light, cool steel rim light, subtle bottom fill
    add_area("KeyLight", (3.6, 2.8, 3.8), center, 240.0, 2.6, (1.0, 0.96, 0.90))
    add_area("RimLight", (-3.4, -2.2, 3.2), center, 280.0, 2.2, (0.72, 0.86, 1.0))
    add_area("FillLight", (2.6, -2.8, 0.4), center, 95.0, 3.4, (0.95, 0.82, 0.72))
    add_area("EdgeGlint", (0.4, 3.5, 2.4), center, 130.0, 1.8, (0.90, 0.95, 1.0))

    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    studio_col.objects.link(cam_obj)
    scene.camera = cam_obj

    def shoot(filepath: str, loc, target, lens: float = 50.0, roll_deg: float = 0.0, res=(1280, 720)):
        scene.render.resolution_x = res[0]
        scene.render.resolution_y = res[1]
        cam_data.lens = lens
        cam_obj.location = Vector(loc)
        direction = Vector(target) - Vector(loc)
        quat = direction.to_track_quat("-Z", "Y")
        if abs(roll_deg) > 0.01:
            quat = quat @ Matrix.Rotation(math.radians(roll_deg), 3, "Z").to_quaternion()
        cam_obj.rotation_euler = quat.to_euler()
        scene.render.filepath = filepath
        bpy.ops.render.render(write_still=True)

    # 1. Full weapon hero 3/4 diagonal showcase (fits ENTIRE 4.6-stud sword from pommel ring to tip cleanly in 16:9!)
    shoot(os.path.join(OUT_DIR, "preview_hero.png"), (6.8, 3.2, 2.3), (0.0, 0.05, 1.38), lens=44.0, roll_deg=54.0)
    # 2. Full vertical profile (tall portrait framing showing 100% silhouette from lanyard ring to cleaver tip!)
    shoot(os.path.join(OUT_DIR, "preview_profile.png"), (7.8, 0.06, 1.36), (0.0, 0.06, 1.36), lens=48.0, res=(720, 1280))
    # 3. Close-up blade tip, octagonal hole, brass grommet & notched spine
    shoot(os.path.join(OUT_DIR, "preview_tip.png"), (2.6, 1.15, 2.95), (0.0, 0.05, 2.65), lens=50.0)
    # 4. Close-up hilt, bolted crossguard, spiral leather wrap & hex pommel + lanyard ring
    shoot(os.path.join(OUT_DIR, "preview_detail.png"), (2.5, 1.15, 0.10), (0.0, 0.02, -0.05), lens=50.0)

    return studio_col


# ---------------------------------------------------------------------------
# 5. Main Build + Export Pipeline
# ---------------------------------------------------------------------------
def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0

    img_alb, img_orm, img_nrm = generate_pbr_atlas(512)
    pbr_mat = build_pbr_material(img_alb, img_orm, img_nrm)

    weapon_col = bpy.data.collections.new("ScrapCleaverBlade")
    scene.collection.children.link(weapon_col)

    objs = [
        build_handle(pbr_mat, weapon_col),
        build_grip_wrap(pbr_mat, weapon_col),
        build_pommel(pbr_mat, weapon_col),
        build_guard(pbr_mat, weapon_col),
        build_blade(pbr_mat, weapon_col),
        build_scrap_hardware(pbr_mat, weapon_col),
    ]

    # Measure polycount & exact bounding box
    total_verts = 0
    total_tris = 0
    min_pt = Vector((1e9, 1e9, 1e9))
    max_pt = Vector((-1e9, -1e9, -1e9))
    for o in objs:
        o.data.calc_loop_triangles()
        total_verts += len(o.data.vertices)
        total_tris += len(o.data.loop_triangles)
        for corner in o.bound_box:
            wc = o.matrix_world @ Vector(corner)
            min_pt = Vector((min(min_pt.x, wc.x), min(min_pt.y, wc.y), min(min_pt.z, wc.z)))
            max_pt = Vector((max(max_pt.x, wc.x), max(max_pt.y, wc.y), max(max_pt.z, wc.z)))
    dims = max_pt - min_pt
    print(f"METRICS | Parts={len(objs)} Verts={total_verts} Tris={total_tris} Size=({dims.x:.3f}, {dims.y:.3f}, {dims.z:.3f}) ZRange=[{min_pt.z:.3f}, {max_pt.z:.3f}]")

    # Export multi-part FBX & GLB (only weapon meshes, clean origin at 0,0,0)
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]

    glb_multi_path = os.path.join(OUT_DIR, "ScrapCleaverBlade_Parts.glb")
    bpy.ops.export_scene.gltf(
        filepath=glb_multi_path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_texcoords=True,
        export_normals=True,
    )

    fbx_path = os.path.join(OUT_DIR, "ScrapCleaverBlade.fbx")
    bpy.ops.export_scene.fbx(
        filepath=fbx_path,
        use_selection=True,
        global_scale=1.0,
        apply_unit_scale=True,
        apply_scale_options="FBX_SCALE_ALL",
        axis_forward="Z",
        axis_up="Y",
        object_types={"MESH"},
        use_mesh_modifiers=True,
        mesh_smooth_type="FACE",
        path_mode="COPY",
        embed_textures=True,
    )

    # Create a single-mesh unified copy (recommended 1-MeshPart Roblox Tool Handle with baked PBR atlas!)
    unified_copies = []
    for o in objs:
        c = o.copy()
        c.data = o.data.copy()
        weapon_col.objects.link(c)
        unified_copies.append(c)
    bpy.ops.object.select_all(action="DESELECT")
    for c in unified_copies:
        c.select_set(True)
    bpy.context.view_layer.objects.active = unified_copies[0]
    bpy.ops.object.join()
    unified_obj = bpy.context.view_layer.objects.active
    unified_obj.name = "CleaverMesh"
    unified_obj.data.name = "CleaverMesh"
    unified_obj.location = (0.0, 0.0, 0.0)

    glb_single_path = os.path.join(OUT_DIR, "ScrapCleaverBlade.glb")
    bpy.ops.export_scene.gltf(
        filepath=glb_single_path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_texcoords=True,
        export_normals=True,
    )

    # Remove unified duplicate before rendering & saving clean editable .blend
    unified_mesh = unified_obj.data
    bpy.data.objects.remove(unified_obj, do_unlink=True)
    bpy.data.meshes.remove(unified_mesh, do_unlink=True)

    # Render multi-angle studio previews
    setup_studio_and_render(objs)

    # Save master editable Blender 5.2 project file
    blend_path = os.path.join(OUT_DIR, "ScrapCleaverBlade.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print("EXPORT_DONE:", glb_single_path, glb_multi_path, fbx_path, blend_path)


if __name__ == "__main__":
    main()
