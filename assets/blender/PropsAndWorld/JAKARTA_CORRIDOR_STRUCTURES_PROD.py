# ==============================================================================
# BLENDER 5.2 (bpy) PRODUCTION GENERATOR:
# 7 MODUL STRUKTUR KORIDOR JAKARTA SELATAN (STREET VIEW + DEMNAS 8m AUDIT)
# ==============================================================================
# File       : JAKARTA_CORRIDOR_STRUCTURES_PROD.py
# Target     : Blender 5.2+ -> Export 7x Individual .glb ke assets/blender/PropsAndWorld/
# Skala      : 1.0 Blender Unit = 1.0 Roblox Stud (1:1, ASSET_SCALES = (1, 1, 1))
# Pivot/Base : anchorMode = "Bottom" (WAJIB min Z = 0.000 pada seluruh 7 modul)
# Material   : Single Material "JakartaTollway" (4x4 Color/Albedo Atlas, 18% UV Inset)
#
# Daftar 7 Modul & Child Object Hooks:
#   1. UnderpassPortal_TwinChevron  (110x8x21 core + Voxel Flanges) + [PortalBanner]
#   2. TrenchWall_CurvedPrecast32   (6.9 x 32.0 x 20.0 stud, Road Face = +X)
#   3. TunnelBox_Interior32         (110.0 x 32.0 x 19.5 stud) + [TunnelLight_L, TunnelLight_R]
#   4. CiliwungBridge_Parapet32     (4.2 x 32.0 x 16.5 stud, Road Face = +X) + [LampHead]
#   5. Overpass_CrossGirder_TPier   (128.0 x 28.0 x 24.5 stud, Clearance = 16.8 stud)
#   6. TapalKuda_CurvedRamp_Seg     (22.0 x 32.0 x 15.5 stud, Deck Z = 1.80) + [LampHead]
#   7. TollwayMedian_DualJersey32   (4.4 x 32.0 x 3.8 stud, Dual NJ Barrier + PJU Slot)
# ==============================================================================

import os
import math
import bpy
import bmesh
from mathutils import Vector, Euler, Matrix

COLLECTION_NAME = "JakartaCorridor_Structures"
MATERIAL_NAME = "JakartaTollway"

CLEAR_EXISTING_SCENE = True
EXPORT_GLB_FILES = True
ARRANGE_VIEWPORT_SHOWCASE = True
CUSTOM_EXPORT_DIR = ""  # Kosongkan agar otomatis ke <repo_root>/assets/blender/PropsAndWorld/

# ==============================================================================
# TABEL 16-TILE 4x4 UV ATLAS "JakartaTollway" (col = idx % 4, row = idx // 4)
# ==============================================================================
TILE_ASPHALT          = 0   # (0.10, 0.105, 0.115) Aspal hitam jalan/ramp/overpass
TILE_MARK_WHITE       = 1   # (0.86, 0.86, 0.83)   Marka garis putih, latar spanduk PortalBanner
TILE_MARK_YELLOW      = 2   # (0.93, 0.69, 0.07)   Marka bahu jalan kuning
TILE_CONCRETE_CLEAN   = 3   # (0.45, 0.45, 0.43)   Beton pracetak utama (portal, girder, pier, barrier)
TILE_CONCRETE_GRIME   = 4   # (0.22, 0.24, 0.19)   Beton kotor/lembap kaki dinding, nat panel, drainase
TILE_GALVANIZED_STEEL = 5   # (0.56, 0.59, 0.62)   Pipa guardrail silver, pagar anti-throw, tiang PJU, grill
TILE_RUSTED_STEEL     = 6   # (0.31, 0.17, 0.11)   Braket baja luar, tangga inspeksi karat
TILE_ACOUSTIC_PANEL   = 7   # (0.25, 0.33, 0.28)   Panel hijau tua aksen pagar/pintu darurat
TILE_JORR_BLUE        = 8   # (0.05, 0.24, 0.58)   Rambu biru tol, pelat seksi (CL 02 A / LA 20), pita biru
TILE_CRASH_YELLOW     = 9   # (0.95, 0.72, 0.05)   Kuning cerah chevron & kanstin/parapet belang
TILE_BOOTH_GLASS      = 10  # (0.36, 0.53, 0.56)   Kaca rumah lampu / reflektor
TILE_NIGHT_LAMP_LED   = 11  # (1.00, 0.90, 0.68)   Emissive LampHead & TunnelLight_L/R
TILE_NIGHT_VMS_LED    = 12  # (1.00, 0.32, 0.06)   Emissive LED oranye peringatan
TILE_DARK_RUBBER      = 13  # (0.07, 0.07, 0.07)   Hitam pekat pasangan chevron, kanstin & pipa/stanchion
TILE_MOSS_CONCRETE    = 14  # (0.18, 0.25, 0.16)   Beton berlumut tebing sungai / lereng abutment
TILE_HAZARD_RED       = 15  # (0.76, 0.12, 0.10)   Reflektor merah mata kucing (delineator)

ATLAS_TILES = {
    0:  ("Asphalt",         (0.10, 0.105, 0.115)),
    1:  ("MarkWhite",       (0.86, 0.86,  0.83)),
    2:  ("MarkYellow",      (0.93, 0.69,  0.07)),
    3:  ("ConcreteClean",   (0.45, 0.45,  0.43)),
    4:  ("ConcreteGrime",   (0.22, 0.24,  0.19)),
    5:  ("GalvanizedSteel", (0.56, 0.59,  0.62)),
    6:  ("RustedSteel",     (0.31, 0.17,  0.11)),
    7:  ("AcousticPanel",   (0.25, 0.33,  0.28)),
    8:  ("JorrBlue",        (0.05, 0.24,  0.58)),
    9:  ("CrashYellow",     (0.95, 0.72,  0.05)),
    10: ("BoothGlass",      (0.36, 0.53,  0.56)),
    11: ("NightLampLED",    (1.00, 0.90,  0.68)),
    12: ("NightVmsLED",     (1.00, 0.32,  0.06)),
    13: ("DarkRubber",      (0.07, 0.07,  0.07)),
    14: ("MossConcrete",    (0.18, 0.25,  0.16)),
    15: ("HazardRed",       (0.76, 0.12,  0.10)),
}

UV_STEP = 0.25
UV_PAD  = UV_STEP * 0.18  # 0.045 (18% anti-bleed inset margin)


# ==============================================================================
# MATERIAL & UV ATLAS HELPER (SINGLE MATERIAL "JakartaTollway")
# ==============================================================================
def get_tile_uv_bounds(tile_idx: int) -> tuple[float, float, float, float]:
    idx = int(tile_idx) % 16
    col = idx % 4
    row = idx // 4
    u0 = col * UV_STEP + UV_PAD
    u1 = (col + 1) * UV_STEP - UV_PAD
    v0 = row * UV_STEP + UV_PAD
    v1 = (row + 1) * UV_STEP - UV_PAD
    return u0, u1, v0, v1


def map_face_to_tile(face, uv_layer, tile_idx: int):
    u0, u1, v0, v1 = get_tile_uv_bounds(tile_idx)
    loops = face.loops
    n = len(loops)
    if n == 4:
        uvs = ((u0, v0), (u1, v0), (u1, v1), (u0, v1))
        for lp, uv in zip(loops, uvs):
            lp[uv_layer].uv = uv
    else:
        uc = 0.5 * (u0 + u1)
        vc = 0.5 * (v0 + v1)
        ru = 0.48 * (u1 - u0)
        rv = 0.48 * (v1 - v0)
        for k, lp in enumerate(loops):
            ang = (2.0 * math.pi * k) / max(3, n)
            lp[uv_layer].uv = (uc + ru * math.cos(ang), vc + rv * math.sin(ang))


def build_jakarta_tollway_material():
    """Membangun material tunggal JakartaTollway beserta preview atlas 4x4 di Blender."""
    img_name = "JakartaTollway_PreviewAtlas"
    if img_name in bpy.data.images:
        bpy.data.images.remove(bpy.data.images[img_name], do_unlink=True)

    res = 256
    cell = res // 4
    img = bpy.data.images.new(img_name, width=res, height=res, alpha=False)
    pixels = [1.0] * (res * res * 4)

    for py in range(res):
        row = min(3, py // cell)
        for px in range(res):
            col = min(3, px // cell)
            t_idx = row * 4 + col
            r, g, b = ATLAS_TILES[t_idx][1]
            # Variasi grain halus +/-2% di dalam tile agar permukaan beton/aspal hidup di viewport
            grain = (((px * 73856093) ^ (py * 19349663)) & 255) / 255.0
            f = 0.97 + 0.06 * grain
            base = (py * res + px) * 4
            pixels[base]     = min(1.0, r * f)
            pixels[base + 1] = min(1.0, g * f)
            pixels[base + 2] = min(1.0, b * f)
            pixels[base + 3] = 1.0

    try:
        img.pixels.foreach_set(pixels)
    except Exception:
        img.pixels = pixels
    try:
        img.pack()
    except Exception:
        pass

    if MATERIAL_NAME in bpy.data.materials:
        bpy.data.materials.remove(bpy.data.materials[MATERIAL_NAME], do_unlink=True)

    mat = bpy.data.materials.new(name=MATERIAL_NAME)
    mat.diffuse_color = (0.45, 0.45, 0.43, 1.0)
    mat.roughness = 0.72
    mat.metallic = 0.05
    if hasattr(mat, "use_nodes"):
        try:
            mat.use_nodes = True
        except Exception:
            pass

    if getattr(mat, "node_tree", None):
        nt = mat.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        out.location = (420, 0)
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
        bsdf.location = (120, 0)
        if "Roughness" in bsdf.inputs:
            bsdf.inputs["Roughness"].default_value = 0.72
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.location = (-240, 0)
        tex.image = img
        if hasattr(tex, "interpolation"):
            tex.interpolation = "Closest"
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    return mat


# ==============================================================================
# MANIFOLD BMESH GEOMETRY PRIMITIVES (BLENDER 5.2 SAFE — ZERO Matrix_Euler_Deprecated!)
# ==============================================================================
def euler_to_mat4(rot_euler: tuple[float, float, float]) -> Matrix:
    """Blender 5.2 safe Euler -> 4x4 Matrix (TANPA Matrix_Euler_Deprecated!)."""
    return Euler(rot_euler, 'XYZ').to_matrix().to_4x4()


def add_box(
    bm,
    x0: float, x1: float,
    y0: float, y1: float,
    z0: float, z1: float,
    tile_idx: int,
    face_tiles: dict[str, int] | None = None,
):
    """Menambahkan balok manifold tertutup presisi [x0..x1] x [y0..y1] x [z0..z1]."""
    if x1 < x0:
        x0, x1 = x1, x0
    if y1 < y0:
        y0, y1 = y1, y0
    if z1 < z0:
        z0, z1 = z1, z0
    if (x1 - x0) < 1e-5 or (y1 - y0) < 1e-5 or (z1 - z0) < 1e-5:
        return

    uv_lay = bm.loops.layers.uv.verify()
    v000 = bm.verts.new((x0, y0, z0))
    v100 = bm.verts.new((x1, y0, z0))
    v110 = bm.verts.new((x1, y1, z0))
    v010 = bm.verts.new((x0, y1, z0))
    v001 = bm.verts.new((x0, y0, z1))
    v101 = bm.verts.new((x1, y0, z1))
    v111 = bm.verts.new((x1, y1, z1))
    v011 = bm.verts.new((x0, y1, z1))

    ft = face_tiles or {}
    specs = (
        ("-Z", (v000, v010, v110, v100)),
        ("+Z", (v001, v101, v111, v011)),
        ("-Y", (v000, v100, v101, v001)),
        ("+Y", (v110, v010, v011, v111)),
        ("-X", (v010, v000, v001, v011)),
        ("+X", (v100, v110, v111, v101)),
    )
    for key, quad in specs:
        f = bm.faces.new(quad)
        f.smooth = False
        map_face_to_tile(f, uv_lay, ft.get(key, tile_idx))


def add_oriented_box(
    bm,
    center: tuple[float, float, float],
    size: tuple[float, float, float],
    rot_euler: tuple[float, float, float],
    tile_idx: int,
    face_tiles: dict[str, int] | None = None,
):
    """Menambahkan balok terotasi menggunakan Euler(...).to_matrix().to_4x4() (Blender 5.2 safe)."""
    hx, hy, hz = size[0] * 0.5, size[1] * 0.5, size[2] * 0.5
    if hx < 1e-5 or hy < 1e-5 or hz < 1e-5:
        return
    rot_m = euler_to_mat4(rot_euler)
    c_vec = Vector(center)
    uv_lay = bm.loops.layers.uv.verify()

    local_corners = (
        Vector((-hx, -hy, -hz)),
        Vector(( hx, -hy, -hz)),
        Vector(( hx,  hy, -hz)),
        Vector((-hx,  hy, -hz)),
        Vector((-hx, -hy,  hz)),
        Vector(( hx, -hy,  hz)),
        Vector(( hx,  hy,  hz)),
        Vector((-hx,  hy,  hz)),
    )
    vs = []
    for lc in local_corners:
        wc = c_vec + (rot_m @ lc)
        vs.append(bm.verts.new((wc.x, wc.y, max(0.0, wc.z))))

    ft = face_tiles or {}
    specs = (
        ("-Z", (vs[0], vs[3], vs[2], vs[1])),
        ("+Z", (vs[4], vs[5], vs[6], vs[7])),
        ("-Y", (vs[0], vs[1], vs[5], vs[4])),
        ("+Y", (vs[2], vs[3], vs[7], vs[6])),
        ("-X", (vs[3], vs[0], vs[4], vs[7])),
        ("+X", (vs[1], vs[2], vs[6], vs[5])),
    )
    for key, quad in specs:
        f = bm.faces.new(quad)
        f.smooth = False
        map_face_to_tile(f, uv_lay, ft.get(key, tile_idx))


def _signed_area_2d(poly: list[tuple[float, float]]) -> float:
    area = 0.0
    n = len(poly)
    for i in range(n):
        x0, y0 = poly[i]
        x1, y1 = poly[(i + 1) % n]
        area += x0 * y1 - x1 * y0
    return 0.5 * area


def add_prism_extrude_y(
    bm,
    profile_xz: list[tuple[float, float]],
    y0: float,
    y1: float,
    tile_idx: int,
    side_tiles: dict[int, int] | None = None,
    cap_tile: int | None = None,
):
    """Mengekstrusi poligon 2D (X, Z) sepanjang sumbu Y [y0..y1] secara 2-manifold tertutup."""
    if len(profile_xz) < 3 or abs(y1 - y0) < 1e-5:
        return
    if y1 < y0:
        y0, y1 = y1, y0

    pts = [(float(x), max(0.0, float(z))) for x, z in profile_xz]
    if _signed_area_2d(pts) < 0.0:
        pts = list(reversed(pts))

    uv_lay = bm.loops.layers.uv.verify()
    ring0 = [bm.verts.new((x, y0, z)) for x, z in pts]
    ring1 = [bm.verts.new((x, y1, z)) for x, z in pts]
    n = len(pts)
    st = side_tiles or {}
    c_tile = tile_idx if cap_tile is None else cap_tile

    # Di koordinat tangan-kanan (X, Y, Z), poligon CCW di (X, Z) memiliki normal (X x Z) = -Y!
    f_front = bm.faces.new(ring0)
    f_front.smooth = False
    map_face_to_tile(f_front, uv_lay, c_tile)

    f_back = bm.faces.new(list(reversed(ring1)))
    f_back.smooth = False
    map_face_to_tile(f_back, uv_lay, c_tile)

    for i in range(n):
        inext = (i + 1) % n
        f_side = bm.faces.new((ring0[inext], ring0[i], ring1[i], ring1[inext]))
        f_side.smooth = False
        map_face_to_tile(f_side, uv_lay, st.get(i, tile_idx))


def add_prism_extrude_x(
    bm,
    profile_yz: list[tuple[float, float]],
    x0: float,
    x1: float,
    tile_idx: int,
    side_tiles: dict[int, int] | None = None,
):
    """Mengekstrusi poligon 2D (Y, Z) sepanjang sumbu X [x0..x1] secara 2-manifold tertutup."""
    if len(profile_yz) < 3 or abs(x1 - x0) < 1e-5:
        return
    if x1 < x0:
        x0, x1 = x1, x0

    pts = [(float(y), max(0.0, float(z))) for y, z in profile_yz]
    if _signed_area_2d(pts) < 0.0:
        pts = list(reversed(pts))

    uv_lay = bm.loops.layers.uv.verify()
    ring0 = [bm.verts.new((x0, y, z)) for y, z in pts]
    ring1 = [bm.verts.new((x1, y, z)) for y, z in pts]
    n = len(pts)
    st = side_tiles or {}

    # Poligon CCW di (Y, Z) memiliki normal (Y x Z) = +X!
    f_pos = bm.faces.new(ring1)
    f_pos.smooth = False
    map_face_to_tile(f_pos, uv_lay, tile_idx)

    f_neg = bm.faces.new(list(reversed(ring0)))
    f_neg.smooth = False
    map_face_to_tile(f_neg, uv_lay, tile_idx)

    for i in range(n):
        inext = (i + 1) % n
        f_side = bm.faces.new((ring0[i], ring0[inext], ring1[inext], ring1[i]))
        f_side.smooth = False
        map_face_to_tile(f_side, uv_lay, st.get(i, tile_idx))


def _clip_poly_halfplane(
    poly: list[tuple[float, float]],
    a: float, b: float, c: float,
) -> list[tuple[float, float]]:
    """Sutherland-Hodgman 2D clip untuk garis a*x + b*z >= c."""
    if not poly:
        return []
    out: list[tuple[float, float]] = []
    n = len(poly)
    for i in range(n):
        x1, z1 = poly[i]
        x2, z2 = poly[(i + 1) % n]
        d1 = a * x1 + b * z1 - c
        d2 = a * x2 + b * z2 - c
        in1 = d1 >= -1e-7
        in2 = d2 >= -1e-7
        if in1 and in2:
            out.append((x2, z2))
        elif in1 and not in2:
            denom = d1 - d2
            t = d1 / denom if abs(denom) > 1e-12 else 0.0
            out.append((x1 + t * (x2 - x1), z1 + t * (z2 - z1)))
        elif not in1 and in2:
            denom = d1 - d2
            t = d1 / denom if abs(denom) > 1e-12 else 0.0
            out.append((x1 + t * (x2 - x1), z1 + t * (z2 - z1)))
            out.append((x2, z2))
    # Deduplicate near-identical consecutive vertices so bmesh stays 100% clean
    cleaned: list[tuple[float, float]] = []
    for pt in out:
        if not cleaned or math.hypot(pt[0] - cleaned[-1][0], pt[1] - cleaned[-1][1]) > 1e-4:
            cleaned.append(pt)
    if len(cleaned) >= 2 and math.hypot(cleaned[0][0] - cleaned[-1][0], cleaned[0][1] - cleaned[-1][1]) <= 1e-4:
        cleaned.pop()
    return cleaned if len(cleaned) >= 3 else []


def add_clipped_chevron_stripes_xz(
    bm,
    x0: float, x1: float,
    z0: float, z1: float,
    y0: float, y1: float,
    slope_dz_dx: float,
    band_pitch: float,
    phase_offset: float = 0.0,
):
    """
    Membuat deretan bilah miring 3D kuning-hitam (TILE_CRASH_YELLOW & TILE_DARK_RUBBER)
    yang terpotong rapi (flush-clipped) tepat di dalam kotak [x0..x1] x [z0..z1]
    dan menonjol sepanjang [y0..y1], 100% manifold tanpa boolean modifier!
    """
    base_rect = [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]
    corners_u = [z - slope_dz_dx * x for (x, z) in base_rect]
    u_min, u_max = min(corners_u), max(corners_u)

    k_start = math.floor((u_min - phase_offset) / band_pitch) - 1
    k_end = math.ceil((u_max - phase_offset) / band_pitch) + 1

    for k in range(k_start, k_end):
        ua = phase_offset + k * band_pitch
        ub = ua + band_pitch
        # Clip a*x + b*z >= c untuk z - slope*x >= ua  -> (-slope)*x + 1.0*z >= ua
        poly = _clip_poly_halfplane(base_rect, -slope_dz_dx, 1.0, ua)
        # Clip z - slope*x <= ub -> (+slope)*x - 1.0*z >= -ub
        poly = _clip_poly_halfplane(poly, slope_dz_dx, -1.0, -ub)
        if len(poly) >= 3 and abs(_signed_area_2d(poly)) > 1e-4:
            tile = TILE_CRASH_YELLOW if (k % 2 == 0) else TILE_DARK_RUBBER
            add_prism_extrude_y(bm, poly, y0, y1, tile)


def add_lofted_pipe(
    bm,
    pts: list[Vector],
    radii: list[float],
    sides: int,
    tile_idx: int,
    smooth: bool = True,
):
    """Membangun pipa bulat / tiang PJU lengkung 2-manifold tertutup dengan tutup ujung."""
    if len(pts) < 2:
        return
    sides = max(4, int(sides))
    uv_lay = bm.loops.layers.uv.verify()

    tangents: list[Vector] = []
    n_pts = len(pts)
    for i in range(n_pts):
        if i == 0:
            t = pts[1] - pts[0]
        elif i == n_pts - 1:
            t = pts[-1] - pts[-2]
        else:
            t = pts[i + 1] - pts[i - 1]
        tangents.append(t.normalized() if t.length > 1e-6 else Vector((0.0, 0.0, 1.0)))

    t0 = tangents[0]
    ref = Vector((0.0, 1.0, 0.0)) if abs(t0.y) < 0.9 else Vector((1.0, 0.0, 0.0))
    b_cur = t0.cross(ref).normalized()
    n_cur = b_cur.cross(t0).normalized()

    rings = []
    for i in range(n_pts):
        if i > 0:
            tp, tc = tangents[i - 1], tangents[i]
            ax = tp.cross(tc)
            if ax.length > 1e-6:
                ang = math.acos(max(-1.0, min(1.0, tp.dot(tc))))
                rot_m = Matrix.Rotation(ang, 3, ax.normalized())
                n_cur = (rot_m @ n_cur).normalized()
                b_cur = tc.cross(n_cur).normalized()
                n_cur = b_cur.cross(tc).normalized()

        p = pts[i]
        r = radii[i]
        ring = []
        for j in range(sides):
            th = (2.0 * math.pi * j) / sides
            wp = p + b_cur * (r * math.cos(th)) + n_cur * (r * math.sin(th))
            ring.append(bm.verts.new((wp.x, wp.y, max(0.0, wp.z))))
        rings.append(ring)

    for i in range(n_pts - 1):
        for j in range(sides):
            jn = (j + 1) % sides
            f = bm.faces.new((rings[i][j], rings[i][jn], rings[i + 1][jn], rings[i + 1][j]))
            f.smooth = smooth
            map_face_to_tile(f, uv_lay, tile_idx)

    f_start = bm.faces.new(list(reversed(rings[0])))
    f_start.smooth = False
    map_face_to_tile(f_start, uv_lay, tile_idx)

    f_end = bm.faces.new(rings[-1])
    f_end.smooth = False
    map_face_to_tile(f_end, uv_lay, tile_idx)


def finalize_mesh_object(name: str, bm, collection, material, parent_obj=None):
    """Recalculate normals, konversi bmesh -> Mesh Object, pasang material & parent."""
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if name in bpy.data.meshes:
        old_me = bpy.data.meshes[name]
        if old_me.users == 0:
            bpy.data.meshes.remove(old_me)

    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()

    if len(me.uv_layers) > 0:
        me.uv_layers[0].name = "UVMap"
    me.materials.clear()
    me.materials.append(material)

    obj = bpy.data.objects.new(name, me)
    obj.location = Vector((0.0, 0.0, 0.0))
    collection.objects.link(obj)

    if parent_obj is not None:
        obj.parent = parent_obj
        obj.matrix_parent_inverse = Matrix.Identity(4)

    return obj


# ==============================================================================
# MODUL 1: UnderpassPortal_TwinChevron + Child [PortalBanner]
# ==============================================================================
def build_underpass_portal_twin_chevron(col, mat):
    bm = bmesh.new()

    # 1. Pilar Pembagi Tengah (X = -2.2..+2.2, Y = -4.0..+4.0, Z = 0.9..16.2)
    add_box(bm, -2.2, 2.2, -4.0, 4.0, 0.90, 16.20, TILE_CONCRETE_CLEAN)
    # Kanstin kaki pilar tengah kuning-hitam (Z = 0.0..0.9, 4 segmen @ 2.0 stud sepanjang Y)
    for k in range(4):
        ya = -4.0 + k * 2.0
        yb = ya + 2.0
        t_curb = TILE_CRASH_YELLOW if (k % 2 == 0) else TILE_DARK_RUBBER
        add_box(bm, -2.45, 2.45, ya, yb, 0.0, 0.90, t_curb)

    # 2. Dinding Pilaster Luar Kiri (X = -55.0..-51.4) & Kanan (X = +51.4..+55.0), Z = 0.0..16.2
    for s in (-1.0, 1.0):
        xa, xb = (51.4 * s, 55.0 * s) if s > 0 else (-55.0, -51.4)
        add_box(bm, xa, xb, -4.0, 4.0, 0.0, 2.20, TILE_CONCRETE_GRIME)
        add_box(bm, xa, xb, -4.0, 4.0, 2.20, 16.20, TILE_CONCRETE_CLEAN)
        # Kanstin pengaman kaki pilaster dalam lorong
        c_xa, c_xb = (50.85, 51.4) if s > 0 else (-51.4, -50.85)
        for k in range(4):
            ya = -4.0 + k * 2.0
            t_curb = TILE_CRASH_YELLOW if (k % 2 == 1) else TILE_DARK_RUBBER
            add_box(bm, c_xa, c_xb, ya, ya + 2.0, 0.0, 0.90, t_curb)

    # 3. Balok Dahi Portal (Brow Beam) + Sayap Penutup Voxel (X = -58.0..+58.0, Z = 16.2..20.2)
    add_box(bm, -58.0, 58.0, -4.0, 4.0, 16.20, 20.20, TILE_CONCRETE_CLEAN)
    # Lis Parapet Penahan Tanah Atas (Z = 20.2..21.0, tile 4)
    add_box(bm, -58.0, 58.0, -4.0, 4.0, 20.20, 21.00, TILE_CONCRETE_GRIME)
    # Sayap Topi Belakang Penutup Voxel & Jalan U-Turn Atas (Y = +4.0..+7.5, Z = 19.2..20.4)
    add_box(
        bm, -58.0, 58.0, 4.0, 7.5, 19.20, 20.40,
        TILE_CONCRETE_CLEAN, {"+Z": TILE_CONCRETE_GRIME}
    )

    # Lis beton penahan bilah chevron bawah dahi (Z = 15.3..16.2 di tepi muka depan & belakang)
    for x_l, x_r in ((-51.4, -2.2), (2.2, 51.4)):
        add_box(bm, x_l, x_r, -4.00, -3.72, 15.30, 16.20, TILE_CONCRETE_GRIME)
        add_box(bm, x_l, x_r,  3.72,  4.00, 15.30, 16.20, TILE_CONCRETE_GRIME)

    # 4. Geometri 3D Chevron Kuning-Hitam pada Wajah Depan (Y ~ -4.05) & Belakang (Y ~ +4.05)
    for y_a, y_b in ((-4.09, -4.00), (4.00, 4.09)):
        # a) Muka Pilar Tengah: V-Chevron simetris (Z = 1.0..15.3)
        add_clipped_chevron_stripes_xz(bm, -2.18,  0.00, 1.00, 15.30, y_a, y_b,  1.05, 1.35)
        add_clipped_chevron_stripes_xz(bm,  0.00,  2.18, 1.00, 15.30, y_a, y_b, -1.05, 1.35)

        # b) Muka Pilaster Luar Kiri & Kanan (Z = 1.0..15.3)
        add_clipped_chevron_stripes_xz(bm, -54.90, -51.42, 1.00, 15.30, y_a, y_b, -0.95, 1.45)
        add_clipped_chevron_stripes_xz(bm,  51.42,  54.90, 1.00, 15.30, y_a, y_b,  0.95, 1.45)

        # c) Lis Bawah Balok Dahi (Z = 15.3..16.6 sepanjang X = -52.0..+52.0, chevron mengarah keluar)
        add_clipped_chevron_stripes_xz(bm, -52.00,  0.00, 15.30, 16.60, y_a, y_b,  1.00, 2.20)
        add_clipped_chevron_stripes_xz(bm,   0.00, 52.00, 15.30, 16.60, y_a, y_b, -1.00, 2.20)

    # Kotak Rambu Biru Panah Lajur Kecil (2.6 x 0.15 x 2.2) di atas masing-masing lorong (wajah -Y)
    for x_sign in (-37.5, -29.5, 29.5, 37.5):
        add_box(bm, x_sign - 1.30, x_sign + 1.30, -4.15, -4.00, 17.10, 19.30, TILE_JORR_BLUE)
        # Panah putih 3D menunjuk ke bawah lajur (batang + kepala segitiga V)
        add_box(bm, x_sign - 0.16, x_sign + 0.16, -4.20, -4.15, 17.95, 18.95, TILE_MARK_WHITE)
        arrow_head = [
            (x_sign - 0.58, 18.05),
            (x_sign + 0.58, 18.05),
            (x_sign,        17.42),
        ]
        add_prism_extrude_y(bm, arrow_head, -4.20, -4.15, TILE_MARK_WHITE)

    main_obj = finalize_mesh_object("UnderpassPortal_TwinChevron", bm, col, mat)

    # 5. Child Hook: PortalBanner (X = -24.0..+24.0, Y center = -4.12, Z = 16.9..19.8, tebal 0.12, tile 1)
    bm_banner = bmesh.new()
    add_box(bm_banner, -24.0, 24.0, -4.18, -4.06, 16.90, 19.80, TILE_MARK_WHITE)
    finalize_mesh_object("PortalBanner", bm_banner, col, mat, parent_obj=main_obj)

    return main_obj


# ==============================================================================
# MODUL 2: TrenchWall_CurvedPrecast32 (6.9 x 32.0 x 20.0 stud, Wajah Aspal = +X)
# ==============================================================================
def build_trench_wall_curved_precast32(col, mat):
    bm = bmesh.new()

    # 1. Sepatu Beton Bawah & 16 Blok Kanstin Miring Kuning-Hitam (Z = 0.0..1.2, X = -1.8..+1.4)
    add_box(bm, -1.80, 0.20, -16.0, 16.0, 0.0, 1.20, TILE_CONCRETE_GRIME)
    curb_profile = [
        (0.20, 0.00),
        (1.40, 0.00),
        (1.40, 0.62),
        (0.58, 1.20),
        (0.20, 1.20),
    ]
    for k in range(16):
        ya = -16.0 + k * 2.0
        yb = ya + 2.0
        t_curb = TILE_CRASH_YELLOW if (k % 2 == 0) else TILE_DARK_RUBBER
        add_prism_extrude_y(bm, curb_profile, ya, yb, t_curb)

    # 2. Badan Dinding Penahan Tanah Belakang + Nat Sambungan Gelap (X = -1.80..+0.23, Z = 1.20..18.60)
    add_box(bm, -1.80, 0.23, -16.0, 16.0, 1.20, 18.60, TILE_CONCRETE_GRIME)

    # 4 Segmen Panel Pracetak Lengkung Halus tiap 8.0 stud (celah nat vertikal 0.12 stud tile 4)
    curved_panel_xz = [
        (0.23,  3.00),
        (0.35,  3.00),
        (0.29,  8.20),
        (0.28, 13.50),
        (0.35, 18.60),
        (0.23, 18.60),
    ]
    for seg_i in range(4):
        y_seg0 = -16.0 + seg_i * 8.0
        y_seg1 = y_seg0 + 8.0
        ya = y_seg0 + 0.06
        yb = y_seg1 - 0.06

        # Sabuk grime lembap bawah (Z = 1.20..3.00)
        add_box(bm, 0.23, 0.35, ya, yb, 1.20, 3.00, TILE_CONCRETE_GRIME)
        # Panel pracetak lengkung utama (Z = 3.00..18.60)
        add_prism_extrude_y(bm, curved_panel_xz, ya, yb, TILE_CONCRETE_CLEAN)

        # Pita dekoratif biru pudar tipis (tile 8, tinggi 0.45 stud di Z = 13.5)
        add_box(bm, 0.27, 0.35, ya, yb, 13.275, 13.725, TILE_JORR_BLUE)

        # 4 Titik Tie-Rod Cap per panel (0.35 x 0.10 x 0.35, tile 4)
        for dy in (2.10, 5.90):
            yc = y_seg0 + dy
            for zc in (6.20, 11.40):
                add_box(bm, 0.25, 0.35, yc - 0.175, yc + 0.175, zc - 0.175, zc + 0.175, TILE_CONCRETE_GRIME)

    # 3. Topi Beton Lebar Penutup Voxel (X = -5.50..+0.55, Z = 18.60..19.70) + Pipa Pengaman Z = 20.00
    add_box(
        bm, -5.50, 0.55, -16.0, 16.0, 18.60, 19.70,
        TILE_CONCRETE_CLEAN, {"+Z": TILE_CONCRETE_GRIME}
    )
    # Pipa besi pengaman tipis di X = +0.20, puncak tepat Z = 20.000 (tile 5)
    add_box(bm, 0.13, 0.27, -16.0, 16.0, 19.86, 20.00, TILE_GALVANIZED_STEEL)
    for y_post in (-14.0, -6.0, 2.0, 10.0, 14.0):
        add_box(bm, 0.14, 0.26, y_post - 0.10, y_post + 0.10, 19.70, 19.86, TILE_GALVANIZED_STEEL)

    return finalize_mesh_object("TrenchWall_CurvedPrecast32", bm, col, mat)


# ==============================================================================
# MODUL 3: TunnelBox_Interior32 + Children [TunnelLight_L, TunnelLight_R]
# ==============================================================================
def build_tunnel_box_interior32(col, mat):
    bm = bmesh.new()

    # 1. Dinding Luar Kiri (X = -55.0..-51.4) & Kanan (X = +51.4..+55.0), Z = 0.0..16.2
    add_box(bm, -55.0, -51.4, -16.0, 16.0, 0.0, 2.20, TILE_CONCRETE_GRIME)
    add_box(bm, -55.0, -51.4, -16.0, 16.0, 2.20, 16.20, TILE_CONCRETE_CLEAN)
    add_box(bm,  51.4,  55.0, -16.0, 16.0, 0.0, 2.20, TILE_CONCRETE_GRIME)
    add_box(bm,  51.4,  55.0, -16.0, 16.0, 2.20, 16.20, TILE_CONCRETE_CLEAN)

    # Dinding Pembagi Tengah (X = -2.2..+2.2) dengan Pintu Darurat (Y = -2.5..+2.5, Z = 0.8..8.5)
    add_box(bm, -2.2, 2.2, -16.0, -2.5, 0.0, 16.20, TILE_CONCRETE_CLEAN)
    add_box(bm, -2.2, 2.2,   2.5, 16.0, 0.0, 16.20, TILE_CONCRETE_CLEAN)
    add_box(bm, -2.2, 2.2,  -2.5,  2.5, 0.0,  0.80, TILE_CONCRETE_GRIME)
    add_box(bm, -2.2, 2.2,  -2.5,  2.5, 8.50, 16.20, TILE_CONCRETE_CLEAN)
    # Kusen baja & rambu hijau pintu darurat
    add_box(bm, -2.26, 2.26, -2.50, -2.25, 0.80, 8.50, TILE_GALVANIZED_STEEL)
    add_box(bm, -2.26, 2.26,  2.25,  2.50, 0.80, 8.50, TILE_GALVANIZED_STEEL)
    add_box(bm, -2.28, 2.28, -1.60,  1.60, 8.65, 9.45, TILE_ACOUSTIC_PANEL)

    # 2. Rusuk Vertikal Tiap 4.0 Stud & Keempat Sudut Haunch 45 Derajat (Z = 14.3..16.2)
    for y_rib in (-14.0, -10.0, -6.0, -2.0, 2.0, 6.0, 10.0, 14.0):
        # Rusuk dinding luar kiri & kanan
        add_box(bm, -51.40, -51.22, y_rib - 0.22, y_rib + 0.22, 0.80, 14.30, TILE_CONCRETE_GRIME)
        add_box(bm,  51.22,  51.40, y_rib - 0.22, y_rib + 0.22, 0.80, 14.30, TILE_CONCRETE_GRIME)
        # Rusuk dinding tengah (skip area pintu darurat Y = -2.5..+2.5)
        if abs(y_rib) > 3.0:
            add_box(bm, -2.36, -2.20, y_rib - 0.20, y_rib + 0.20, 0.80, 14.30, TILE_CONCRETE_GRIME)
            add_box(bm,  2.20,  2.36, y_rib - 0.20, y_rib + 0.20, 0.80, 14.30, TILE_CONCRETE_GRIME)

    haunches = (
        [(-51.4, 14.3), (-49.5, 16.2), (-51.4, 16.2)],
        [( -2.2, 14.3), ( -2.2, 16.2), ( -4.1, 16.2)],
        [(  2.2, 14.3), (  4.1, 16.2), (  2.2, 16.2)],
        [( 51.4, 14.3), ( 51.4, 16.2), ( 49.5, 16.2)],
    )
    for h_prof in haunches:
        add_prism_extrude_y(bm, h_prof, -16.0, 16.0, TILE_CONCRETE_CLEAN)

    # 3. Plafon Box Beton (X = -55.0..+55.0, Z = 16.2..19.5), Kanstin Kuning-Hitam & Grill Drainase
    add_box(
        bm, -55.0, 55.0, -16.0, 16.0, 16.20, 19.50,
        TILE_CONCRETE_GRIME, {"-Z": TILE_CONCRETE_CLEAN}
    )

    for k in range(16):
        ya = -16.0 + k * 2.0
        yb = ya + 2.0
        t_c = TILE_CRASH_YELLOW if (k % 2 == 0) else TILE_DARK_RUBBER
        add_box(bm, -51.40, -50.55, ya, yb, 0.0, 0.80, t_c)
        add_box(bm,  50.55,  51.40, ya, yb, 0.0, 0.80, t_c)
        if yb <= -2.5 or ya >= 2.5:
            add_box(bm, -2.95, -2.20, ya, yb, 0.0, 0.80, t_c)
            add_box(bm,  2.20,  2.95, ya, yb, 0.0, 0.80, t_c)

    # Strip Grill Besi Drainase Melintang di kedua lorong (Y = -15.6..-14.4, Z = 0.0..0.12, tile 5)
    add_box(bm, -50.55, -2.95, -15.60, -14.40, 0.0, 0.12, TILE_GALVANIZED_STEEL)
    add_box(bm,   2.95, 50.55, -15.60, -14.40, 0.0, 0.12, TILE_GALVANIZED_STEEL)

    main_obj = finalize_mesh_object("TunnelBox_Interior32", bm, col, mat)

    # 4. Child Hooks: TunnelLight_L & TunnelLight_R (0.6 x 12.0 x 0.45 stud, tile 11, di sudut haunch Z = 15.6)
    bm_ll = bmesh.new()
    add_box(bm_ll, -3.75, -3.15, -6.0, 6.0, 15.375, 15.825, TILE_NIGHT_LAMP_LED)
    finalize_mesh_object("TunnelLight_L", bm_ll, col, mat, parent_obj=main_obj)

    bm_lr = bmesh.new()
    add_box(bm_lr, 3.15, 3.75, -6.0, 6.0, 15.375, 15.825, TILE_NIGHT_LAMP_LED)
    finalize_mesh_object("TunnelLight_R", bm_lr, col, mat, parent_obj=main_obj)

    return main_obj


# ==============================================================================
# MODUL 4: CiliwungBridge_Parapet32 + Child [LampHead]
# ==============================================================================
def build_ciliwung_bridge_parapet32(col, mat):
    bm = bmesh.new()

    # Lis beton luar menghadap jurang/sungai (X = -2.4..-1.6, Z = 0.0..3.35, tile 14 MossConcrete)
    add_box(bm, -2.40, -1.60, -16.0, 16.0, 0.0, 3.35, TILE_MOSS_CONCRETE)

    # Pelat trotoar tengah di belakang kanstin (X = -1.60..+0.60, Z = 0.0..0.85)
    add_box(bm, -1.60, 0.60, -16.0, 16.0, 0.0, 0.85, TILE_CONCRETE_CLEAN, {"+Z": TILE_CONCRETE_GRIME})

    # 1 & 2. Kanstin Bawah (X = +0.60..+1.80, Z = 0.0..0.85) & Parapet Jersey Miring (X = -1.60..-0.20, Z = 0.85..3.35)
    jersey_parapet_xz = [
        (-1.60, 0.85),
        (-0.20, 0.85),
        (-0.20, 1.35),
        (-0.62, 2.05),
        (-0.82, 3.35),
        (-1.60, 3.35),
    ]
    for k in range(16):
        ya = -16.0 + k * 2.0
        yb = ya + 2.0
        t_c = TILE_CRASH_YELLOW if (k % 2 == 0) else TILE_DARK_RUBBER
        add_box(bm, 0.60, 1.80, ya, yb, 0.0, 0.85, t_c)
        add_prism_extrude_y(bm, jersey_parapet_xz, ya, yb, t_c)

    # 3. Pagar 2-Pipa Besi Galvanis (Z = 3.35..5.15): Stanchion hitam tiap 4.0 stud + 2 pipa bulat silver
    for y_st in (-14.0, -10.0, -6.0, -2.0, 2.0, 6.0, 10.0, 14.0):
        add_box(bm, -1.24, -0.96, y_st - 0.11, y_st + 0.11, 3.35, 5.15, TILE_DARK_RUBBER)

    for z_pipe in (4.25, 5.05):
        add_lofted_pipe(
            bm,
            [Vector((-1.10, -16.0, z_pipe)), Vector((-1.10, 16.0, z_pipe))],
            [0.08, 0.08],
            sides=8,
            tile_idx=TILE_GALVANIZED_STEEL,
        )

    # 4. Tiang Lampu Lengkung Tunggal (Y = 0.0, X = -1.1 -> Z = 14.0 -> melengkung ke X = +1.6, Z = 16.5)
    add_box(bm, -1.42, -0.78, -0.32, 0.32, 3.35, 3.55, TILE_DARK_RUBBER)
    pole_pts = [
        Vector((-1.10, 0.0,  3.55)),
        Vector((-1.10, 0.0, 12.20)),
        Vector((-0.92, 0.0, 14.00)),
        Vector((-0.30, 0.0, 15.45)),
        Vector(( 0.60, 0.0, 16.18)),
        Vector(( 1.32, 0.0, 16.36)),
    ]
    pole_rads = [0.16, 0.13, 0.11, 0.095, 0.085, 0.075]
    add_lofted_pipe(bm, pole_pts, pole_rads, sides=8, tile_idx=TILE_GALVANIZED_STEEL)
    # Kap rumah lampu jalan (puncak tepat Z = 16.500, X <= 1.800)
    add_box(bm, 1.08, 1.80, -0.26, 0.26, 16.28, 16.50, TILE_GALVANIZED_STEEL, {"-Z": TILE_BOOTH_GLASS})

    main_obj = finalize_mesh_object("CiliwungBridge_Parapet32", bm, col, mat)

    # Child Hook: LampHead (tile 11 NightLampLED)
    bm_lamp = bmesh.new()
    add_box(bm_lamp, 1.15, 1.76, -0.20, 0.20, 16.16, 16.28, TILE_NIGHT_LAMP_LED)
    finalize_mesh_object("LampHead", bm_lamp, col, mat, parent_obj=main_obj)

    return main_obj


# ==============================================================================
# MODUL 5: Overpass_CrossGirder_TPier (128.0 x 28.0 x 24.5 stud)
# ==============================================================================
def build_overpass_cross_girder_tpier(col, mat):
    bm = bmesh.new()

    # 1. Pilar Tengah Tunggal T-Pier (X = 0.0: Kolom 4.0 x 11.0, Z = 0.0..13.8 + Hammerhead Cap X = -7.5..+7.5, Z = 13.8..16.8)
    add_box(bm, -2.25, 2.25, -5.75, 5.75, 0.0, 1.30, TILE_CONCRETE_GRIME)
    add_box(bm, -2.00, 2.00, -5.50, 5.50, 1.30, 13.80, TILE_CONCRETE_CLEAN)

    hammerhead_xz = [
        (-2.00, 13.80),
        ( 2.00, 13.80),
        ( 7.50, 15.50),
        ( 7.50, 16.80),
        (-7.50, 16.80),
        (-7.50, 15.50),
    ]
    add_prism_extrude_y(bm, hammerhead_xz, -12.20, 12.20, TILE_CONCRETE_CLEAN)

    # 2. Abutment Miring Samping (X = +-56.0..+-64.0, Y = -14.0..+14.0, Z = 4.0..18.8)
    for s in (-1.0, 1.0):
        if s < 0:
            abut_xz = [
                (-64.0,  4.00),
                (-56.0,  4.00),
                (-61.5, 15.60),
                (-61.5, 16.80),
                (-62.8, 16.80),
                (-62.8, 18.55),
                (-64.0, 18.55),
            ]
            side_map = {1: TILE_MOSS_CONCRETE}
        else:
            abut_xz = [
                ( 56.0,  4.00),
                ( 64.0,  4.00),
                ( 64.0, 18.55),
                ( 62.8, 18.55),
                ( 62.8, 16.80),
                ( 61.5, 16.80),
                ( 61.5, 15.60),
            ]
            side_map = {6: TILE_MOSS_CONCRETE}
        add_prism_extrude_y(bm, abut_xz, -14.0, 14.0, TILE_CONCRETE_CLEAN, side_tiles=side_map)

    # 3. 4 I-Girder Sepanjang X = -62.8..+62.8 (Clearance Tol Z = 16.80) + Dek Aspal 2 Lajur (Z = 16.8..19.2)
    for y_g in (-9.60, -3.20, 3.20, 9.60):
        igirder_yz = [
            (y_g - 0.72, 16.80),
            (y_g + 0.72, 16.80),
            (y_g + 0.72, 17.12),
            (y_g + 0.24, 17.28),
            (y_g + 0.24, 18.22),
            (y_g + 0.80, 18.35),
            (y_g + 0.80, 18.55),
            (y_g - 0.80, 18.55),
            (y_g - 0.80, 18.35),
            (y_g - 0.24, 18.22),
            (y_g - 0.24, 17.28),
            (y_g - 0.72, 17.12),
        ]
        add_prism_extrude_x(bm, igirder_yz, -62.8, 62.8, TILE_CONCRETE_CLEAN)
        # Bantalan elastomer hitam di atas T-Pier
        add_box(bm, -6.8, -5.6, y_g - 0.55, y_g + 0.55, 16.72, 16.82, TILE_DARK_RUBBER)
        add_box(bm,  5.6,  6.8, y_g - 0.55, y_g + 0.55, 16.72, 16.82, TILE_DARK_RUBBER)

    # Diafragma melintang pengaku girder
    for x_d in (-42.0, -21.0, 0.0, 21.0, 42.0):
        add_box(bm, x_d - 0.35, x_d + 0.35, -9.60, 9.60, 17.20, 18.45, TILE_CONCRETE_GRIME)

    # Pelat struktur dek beton & lapisan aspal jalan lokal 2 lajur
    add_box(
        bm, -64.0, 64.0, -14.0, 14.0, 18.55, 19.04,
        TILE_CONCRETE_CLEAN, {"-Y": TILE_CONCRETE_GRIME, "+Y": TILE_CONCRETE_GRIME}
    )
    add_box(bm, -64.0, 64.0, -11.50, 11.50, 19.04, 19.20, TILE_ASPHALT)

    # Marka garis putus tengah & garis tepi putih + trotoar samping
    for k_m in range(16):
        xm0 = -62.0 + k_m * 8.0
        add_box(bm, xm0, xm0 + 4.2, -0.14, 0.14, 19.20, 19.22, TILE_MARK_WHITE)
    add_box(bm, -64.0, 64.0, -11.20, -10.95, 19.20, 19.22, TILE_MARK_WHITE)
    add_box(bm, -64.0, 64.0,  10.95,  11.20, 19.20, 19.22, TILE_MARK_WHITE)

    add_box(bm, -64.0, 64.0, -13.40, -11.50, 19.04, 19.45, TILE_CONCRETE_CLEAN)
    add_box(bm, -64.0, 64.0,  11.50,  13.40, 19.04, 19.45, TILE_CONCRETE_CLEAN)

    # 4. Parapet Beton (Z = 19.04..21.0) & Pagar Kawat Tinggi Anti-Throw (Z = 21.0..24.5, Y = +-13.8)
    for s in (-1.0, 1.0):
        ya, yb = (-14.0, -13.40) if s < 0 else (13.40, 14.0)
        yc = -13.75 if s < 0 else 13.75
        add_box(bm, -64.0, 64.0, ya, yb, 19.04, 21.00, TILE_CONCRETE_CLEAN)

        # Rel horizontal bawah, tengah & puncak pagar anti-throw (puncak tepat Z = 24.500)
        for z_ra, z_rb in ((21.05, 21.17), (22.72, 22.84), (24.36, 24.50)):
            add_box(bm, -64.0, 64.0, yc - 0.07, yc + 0.07, z_ra, z_rb, TILE_GALVANIZED_STEEL)

        # Tiang utama pagar tiap 8.0 stud + kisi-kisi vertikal tiap 4.0 stud
        for p_i in range(33):
            xp = -64.0 + p_i * 4.0
            is_main = (p_i % 2 == 0)
            hw = 0.11 if is_main else 0.045
            x_min = max(-64.0, xp - hw)
            x_max = min( 64.0, xp + hw)
            add_box(bm, x_min, x_max, yc - hw, yc + hw, 21.00, 24.50, TILE_GALVANIZED_STEEL)

        # Plang rambu hijau/biru identitas flyover di bentang tengah
        y_pl0, y_pl1 = (-14.0, -13.88) if s < 0 else (13.88, 14.0)
        add_box(bm, -11.0, 11.0, y_pl0, y_pl1, 18.65, 20.65, TILE_JORR_BLUE)
        add_box(bm, -10.4, 10.4, y_pl0, y_pl1, 18.85, 20.45, TILE_ACOUSTIC_PANEL)

    return finalize_mesh_object("Overpass_CrossGirder_TPier", bm, col, mat)


# ==============================================================================
# MODUL 6: TapalKuda_CurvedRamp_Seg + Child [LampHead]
# ==============================================================================
def build_tapal_kuda_curved_ramp_seg(col, mat):
    bm = bmesh.new()

    # 1. Box-Girder Trapesium (Dasar Z = 0.0 X = -7.5..+7.5, Sayap Atas X = -11.0..+11.0 Z = 1.45..1.75)
    box_girder_xz = [
        ( -7.50, 0.00),
        (  7.50, 0.00),
        (  9.05, 1.45),
        ( 11.00, 1.45),
        ( 11.00, 1.75),
        (-11.00, 1.75),
        (-11.00, 1.45),
        ( -9.05, 1.45),
    ]
    add_prism_extrude_y(
        bm, box_girder_xz, -16.0, 16.0, TILE_CONCRETE_CLEAN,
        side_tiles={0: TILE_CONCRETE_GRIME}
    )

    # Dek Aspal 2 Lajur tepat di Z = 1.80 (tile 0) + Marka Putih Tengah & Kuning Dalam
    add_box(bm, -9.80, 9.80, -16.0, 16.0, 1.75, 1.80, TILE_ASPHALT)
    for ym in (-12.5, -2.5, 7.5):
        add_box(bm, -0.13, 0.13, ym, ym + 5.0, 1.80, 1.82, TILE_MARK_WHITE)
    add_box(bm, -9.25, -9.00, -16.0, 16.0, 1.80, 1.82, TILE_MARK_YELLOW)
    add_box(bm,  9.00,  9.25, -16.0, 16.0, 1.80, 1.82, TILE_MARK_WHITE)

    # 2a. Sisi -X (Dalam Lengkungan): Parapet Beton Penuh Tinggi (Z = 1.75..5.00) + Reflektor Merah (tile 15)
    inner_parapet_xz = [
        (-11.00, 1.75),
        ( -9.80, 1.75),
        ( -9.80, 2.30),
        (-10.18, 3.15),
        (-10.32, 5.00),
        (-11.00, 5.00),
    ]
    add_prism_extrude_y(bm, inner_parapet_xz, -16.0, 16.0, TILE_CONCRETE_CLEAN)
    for y_ref in (-12.0, -4.0, 4.0, 12.0):
        add_box(bm, -10.30, -10.12, y_ref - 0.22, y_ref + 0.22, 3.35, 3.60, TILE_HAZARD_RED)

    # 2b. Sisi +X (Luar Lengkungan): Kanstin Beton Rendah (Z = 1.75..3.10) + Pagar 2-Pipa Hitam + Braket Karat
    add_box(bm, 9.80, 11.00, -16.0, 16.0, 1.75, 3.10, TILE_CONCRETE_CLEAN)
    for y_st in (-14.0, -10.0, -6.0, -2.0, 2.0, 6.0, 10.0, 14.0):
        add_box(bm, 10.28, 10.54, y_st - 0.10, y_st + 0.10, 3.10, 4.70, TILE_DARK_RUBBER)

    for z_p in (3.88, 4.62):
        add_lofted_pipe(
            bm,
            [Vector((10.41, -16.0, z_p)), Vector((10.41, 16.0, z_p))],
            [0.075, 0.075],
            sides=8,
            tile_idx=TILE_DARK_RUBBER,
        )

    # Braket baja inspeksi/utilitas luar di bawah sayap kantilever (tile 6 RustedSteel, X <= 10.95)
    for y_br in (-12.0, -4.0, 4.0, 12.0):
        bracket_xz = [
            ( 8.65, 0.85),
            (10.85, 1.32),
            (10.85, 1.45),
            ( 8.55, 1.45),
        ]
        add_prism_extrude_y(bm, bracket_xz, y_br - 0.18, y_br + 0.18, TILE_RUSTED_STEEL)

    # 3. Tiang Lampu Ramp Tunggal (X = +10.4, Y = 0.0 -> melengkung ke X = +7.6, Z = 15.5)
    add_box(bm, 10.08, 10.72, -0.32, 0.32, 3.10, 3.30, TILE_DARK_RUBBER)
    ramp_pole_pts = [
        Vector((10.40, 0.0,  3.30)),
        Vector((10.40, 0.0, 11.60)),
        Vector((10.18, 0.0, 13.30)),
        Vector(( 9.48, 0.0, 14.65)),
        Vector(( 8.55, 0.0, 15.22)),
        Vector(( 7.85, 0.0, 15.36)),
    ]
    ramp_pole_rads = [0.15, 0.125, 0.105, 0.09, 0.08, 0.07]
    add_lofted_pipe(bm, ramp_pole_pts, ramp_pole_rads, sides=8, tile_idx=TILE_GALVANIZED_STEEL)
    add_box(bm, 7.28, 8.02, -0.26, 0.26, 15.28, 15.50, TILE_GALVANIZED_STEEL, {"-Z": TILE_BOOTH_GLASS})

    main_obj = finalize_mesh_object("TapalKuda_CurvedRamp_Seg", bm, col, mat)

    # Child Hook: LampHead_1 (di scene bernama LampHead_1 agar bebas .001, di-export sbg LampHead)
    bm_lamp = bmesh.new()
    add_box(bm_lamp, 7.34, 7.94, -0.20, 0.20, 15.16, 15.28, TILE_NIGHT_LAMP_LED)
    finalize_mesh_object("LampHead_1", bm_lamp, col, mat, parent_obj=main_obj)

    return main_obj


# ==============================================================================
# MODUL 7: TollwayMedian_DualJersey32 (4.4 x 32.0 x 3.8 stud)
# ==============================================================================
def build_tollway_median_dual_jersey32(col, mat):
    bm = bmesh.new()

    # Profil New Jersey Barrier Atas (Z = 0.28..3.60) Kiri (X = -2.2..-0.65) & Kanan (X = +0.65..+2.2)
    nj_left_upper = [
        (-2.20, 0.28),
        (-0.65, 0.28),
        (-0.88, 1.15),
        (-1.12, 3.60),
        (-1.73, 3.60),
        (-1.97, 1.15),
    ]
    nj_right_upper = [
        ( 0.65, 0.28),
        ( 2.20, 0.28),
        ( 1.97, 1.15),
        ( 1.73, 3.60),
        ( 1.12, 3.60),
        ( 0.88, 1.15),
    ]
    add_prism_extrude_y(bm, nj_left_upper,  -16.0, 16.0, TILE_CONCRETE_CLEAN)
    add_prism_extrude_y(bm, nj_right_upper, -16.0, 16.0, TILE_CONCRETE_CLEAN)

    # Sepatu Kaki Barrier (Z = 0.0..0.28, tile 4) dengan 4 Lubang Scupper Air Hujan tiap 8.0 stud (Y = -12,-4,+4,+12)
    toe_spans = (
        (-16.0, -12.55),
        (-11.45, -4.55),
        ( -3.45,  3.45),
        (  4.55, 11.45),
        ( 12.55, 16.0),
    )
    for ya, yb in toe_spans:
        add_box(bm, -2.20, -0.65, ya, yb, 0.0, 0.28, TILE_CONCRETE_GRIME)
        add_box(bm,  0.65,  2.20, ya, yb, 0.0, 0.28, TILE_CONCRETE_GRIME)
        # Lantai saluran tengah di sela scupper
        add_box(bm, -0.65,  0.65, ya, yb, 0.0, 0.22, TILE_CONCRETE_GRIME)

    # Bantalan Dudukan Kaki PJU Tengah di Y = 0.0 (X = -0.65..+0.65)
    add_box(bm, -0.65, 0.65, -1.75, 1.75, 0.22, 1.32, TILE_CONCRETE_CLEAN)
    add_box(bm, -0.46, 0.46, -0.46, 0.46, 1.32, 1.44, TILE_GALVANIZED_STEEL)

    # 2. Pelat Kode Seksi (CL 02 A / LA 20) di Z = 3.60..3.80 (Y = +-8.0) & Reflektor Mata Kucing Kuning
    for y_pl in (-8.0, 8.0):
        for xc in (-1.425, 1.425):
            add_box(bm, xc - 0.07, xc + 0.07, y_pl - 0.55, y_pl + 0.55, 3.60, 3.80, TILE_JORR_BLUE)
            add_box(bm, xc - 0.085, xc + 0.085, y_pl - 0.36, y_pl + 0.36, 3.64, 3.76, TILE_MARK_WHITE)

    # Mata kucing kuning (tile 9 CrashYellow) tiap 8.0 stud di dinding luar kedua barrier
    for y_cat in (-12.0, -4.0, 4.0, 12.0):
        add_box(bm, -1.94, -1.80, y_cat - 0.18, y_cat + 0.18, 2.25, 2.50, TILE_CRASH_YELLOW)
        add_box(bm,  1.80,  1.94, y_cat - 0.18, y_cat + 0.18, 2.25, 2.50, TILE_CRASH_YELLOW)

    return finalize_mesh_object("TollwayMedian_DualJersey32", bm, col, mat)


# ==============================================================================
# SAFE BLENDER 5.2 GLTF (.GLB) EXPORTER & AUDIT REPORTER
# ==============================================================================
def resolve_export_dir() -> str:
    if CUSTOM_EXPORT_DIR:
        out = os.path.abspath(CUSTOM_EXPORT_DIR)
        os.makedirs(out, exist_ok=True)
        return out

    candidates = []
    if "__file__" in globals() and globals()["__file__"]:
        candidates.append(os.path.dirname(os.path.abspath(globals()["__file__"])))
    if getattr(bpy.data, "filepath", ""):
        candidates.append(os.path.dirname(os.path.abspath(bpy.data.filepath)))
    candidates.append(os.getcwd())

    for start in candidates:
        cur = start
        for _ in range(6):
            if (
                os.path.isdir(os.path.join(cur, "assets", "blender"))
                or os.path.isfile(os.path.join(cur, "default.project.json"))
                or os.path.isdir(os.path.join(cur, ".git"))
            ):
                target = os.path.join(cur, "assets", "blender", "PropsAndWorld")
                os.makedirs(target, exist_ok=True)
                return target
            parent = os.path.dirname(cur)
            if parent == cur:
                break
            cur = parent

    fallback = os.path.abspath(os.path.join("assets", "blender", "PropsAndWorld"))
    os.makedirs(fallback, exist_ok=True)
    return fallback


def compute_hierarchy_stats(root_obj):
    all_objs = [root_obj] + list(root_obj.children)
    min_v = Vector(( 1e9,  1e9,  1e9))
    max_v = Vector((-1e9, -1e9, -1e9))
    total_verts = 0
    total_tris = 0

    for o in all_objs:
        if not getattr(o, "data", None):
            continue
        total_verts += len(o.data.vertices)
        total_tris += sum(max(0, len(p.vertices) - 2) for p in o.data.polygons)
        for v in o.data.vertices:
            co = v.co
            if co.x < min_v.x: min_v.x = co.x
            if co.y < min_v.y: min_v.y = co.y
            if co.z < min_v.z: min_v.z = co.z
            if co.x > max_v.x: max_v.x = co.x
            if co.y > max_v.y: max_v.y = co.y
            if co.z > max_v.z: max_v.z = co.z

    return total_verts, total_tris, min_v, max_v


def export_single_asset_glb(obj, export_dir: str) -> str:
    if getattr(bpy.context, "mode", "OBJECT") != "OBJECT":
        try:
            bpy.ops.object.mode_set(mode="OBJECT")
        except Exception:
            pass

    glb_path = os.path.join(export_dir, f"{obj.name}.glb")

    # Simpan posisi showcase, reset ke (0, 0, 0) sebelum export sesuai kontrak Section 1
    saved_loc = obj.location.copy()
    obj.location = Vector((0.0, 0.0, 0.0))

    # Jika child bernama LampHead_1 dan tidak bentrok di dalam GLB tunggal, boleh diekspor bersih sbg LampHead
    renamed_children = []
    other_lamp = bpy.data.objects.get("LampHead")
    for ch in obj.children:
        if ch.name == "LampHead_1":
            if other_lamp and other_lamp not in obj.children:
                other_lamp.name = "_HOLD_LampHead"
            renamed_children.append((ch, ch.name, other_lamp))
            ch.name = "LampHead"

    try:
        for o in bpy.data.objects:
            o.select_set(False)

        obj.select_set(True)
        for ch in obj.children:
            ch.select_set(True)

        if getattr(bpy.context, "view_layer", None):
            bpy.context.view_layer.objects.active = obj
            try:
                bpy.context.view_layer.update()
            except Exception:
                pass

        gltf_op = bpy.ops.export_scene.gltf
        valid_props = set(gltf_op.get_rna_type().properties.keys())
        raw_kwargs = {
            "filepath": glb_path,
            "export_format": "GLB",
            "use_selection": True,
            "export_apply": True,
            "export_yup": True,
            "export_texcoords": True,
            "export_normals": True,
            "export_materials": "EXPORT",
        }
        safe_kwargs = {k: v for k, v in raw_kwargs.items() if k in valid_props}
        gltf_op(**safe_kwargs)
    finally:
        for ch, orig_nm, held in renamed_children:
            ch.name = orig_nm
            if held:
                held.name = "LampHead"
        obj.location = saved_loc
        if getattr(bpy.context, "view_layer", None):
            try:
                bpy.context.view_layer.update()
            except Exception:
                pass

    return glb_path


def build_all_jakarta_corridor_structures():
    if CLEAR_EXISTING_SCENE:
        for obj in list(bpy.data.objects):
            bpy.data.objects.remove(obj, do_unlink=True)
        for me in list(bpy.data.meshes):
            if me.users == 0:
                bpy.data.meshes.remove(me)

    col = bpy.data.collections.get(COLLECTION_NAME) or bpy.data.collections.new(COLLECTION_NAME)
    if COLLECTION_NAME not in bpy.context.scene.collection.children:
        bpy.context.scene.collection.children.link(col)

    mat = build_jakarta_tollway_material()

    builders = [
        (build_underpass_portal_twin_chevron, 5500, Vector((   0.0,   0.0, 0.0))),
        (build_trench_wall_curved_precast32,  2500, Vector(( -82.0,  52.0, 0.0))),
        (build_tunnel_box_interior32,         2500, Vector((   0.0,  52.0, 0.0))),
        (build_ciliwung_bridge_parapet32,     2500, Vector((  75.0,  52.0, 0.0))),
        (build_overpass_cross_girder_tpier,   5500, Vector((   0.0, 112.0, 0.0))),
        (build_tapal_kuda_curved_ramp_seg,    2500, Vector(( -45.0, 168.0, 0.0))),
        (build_tollway_median_dual_jersey32,  2500, Vector((  25.0, 168.0, 0.0))),
    ]

    built_roots = []
    print("\n" + "=" * 100)
    print(" BLENDER 5.2 AUDIT: 7 MODUL STRUKTUR KORIDOR JAKARTA SELATAN (1:1 ROBLOX STUD)")
    print("=" * 100)

    for build_fn, tri_budget, showcase_pos in builders:
        root_obj = build_fn(col, mat)
        verts, tris, vmin, vmax = compute_hierarchy_stats(root_obj)
        size_v = vmax - vmin
        hooks = [ch.name for ch in root_obj.children]
        hook_str = ",".join(hooks) if hooks else "-"
        status = "OK" if (tris <= tri_budget and abs(vmin.z) < 1e-4) else "WARN"
        print(
            f"  [{status}] {root_obj.name:<30} | {tris:>4}/{tri_budget:<4} tris | "
            f"Size=({size_v.x:>6.2f} x {size_v.y:>5.2f} x {size_v.z:>5.2f}) | "
            f"minZ={vmin.z:>6.3f} | Hooks=[{hook_str}]"
        )
        if ARRANGE_VIEWPORT_SHOWCASE:
            root_obj.location = showcase_pos.copy()
        built_roots.append(root_obj)

    print("-" * 100)

    if EXPORT_GLB_FILES:
        export_dir = resolve_export_dir()
        print(f"  Exporting 7 .glb modules -> {export_dir}")
        for root_obj in built_roots:
            out_glb = export_single_asset_glb(root_obj, export_dir)
            print(f"    -> Saved: {out_glb}")

    print("=" * 100 + "\n")
    return built_roots


if __name__ == "__main__":
    build_all_jakarta_corridor_structures()
