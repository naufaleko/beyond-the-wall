import bpy
import bmesh
import math
import os
import tempfile
from mathutils import Vector, Euler

try:
    import numpy as np
    HAS_NUMPY = True
except ImportError:
    HAS_NUMPY = False

# ==============================================================================
# KONFIGURASI PRODUKSI - TB SIMATUPANG (JORR) MODULAR TOLLWAY ASSETS
# ==============================================================================
# Isi path folder repo BeyondWall lo di sini kalau file .blend belum di-save ke dalam repo
# Contoh: CUSTOM_PROJECT_ROOT = r"D:\Projects\BeyondWall"
CUSTOM_PROJECT_ROOT = None

EXPORT_GLB = True
CLEAR_EXISTING_SCENE = True
SETUP_SHOWCASE_LAYOUT = True  # Jejerkan rapi di viewport setelah export di (0,0,0) selesai

# Indeks Tile pada Atlas 4x4 (1024x1024 -> tiap tile 256x256 px)
MAT_ASPHALT       = 0
MAT_LINE_WHITE    = 1
MAT_LINE_YELLOW   = 2
MAT_CONCRETE      = 3
MAT_CONCRETE_DIRT = 4
MAT_GALV_STEEL    = 5
MAT_RUST_STEEL    = 6
MAT_ACOUSTIC      = 7
MAT_BLUE_SIGN     = 8
MAT_YELLOW_CRASH  = 9
MAT_GLASS_BROKEN  = 10
MAT_EMISSIVE_LAMP = 11
MAT_EMISSIVE_VMS  = 12

# (Nama, RGB, Metalness, Roughness, NoiseAmp)
ATLAS_TILES = {
    0:  ("Asphalt",         (0.10, 0.105, 0.115), 0.00, 0.90, 0.045),
    1:  ("MarkWhite",       (0.86, 0.86,  0.83),  0.00, 0.65, 0.030),
    2:  ("MarkYellow",      (0.93, 0.69,  0.07),  0.00, 0.65, 0.030),
    3:  ("ConcreteClean",   (0.45, 0.45,  0.43),  0.00, 0.84, 0.055),
    4:  ("ConcreteGrime",   (0.22, 0.24,  0.19),  0.00, 0.92, 0.070),
    5:  ("GalvanizedSteel", (0.56, 0.59,  0.62),  0.88, 0.36, 0.040),
    6:  ("RustedSteel",     (0.31, 0.17,  0.11),  0.45, 0.78, 0.065),
    7:  ("AcousticPanel",   (0.25, 0.33,  0.28),  0.15, 0.72, 0.040),
    8:  ("JorrBlue",        (0.05, 0.24,  0.58),  0.10, 0.42, 0.025),
    9:  ("CrashYellow",     (0.95, 0.72,  0.05),  0.05, 0.40, 0.025),
    10: ("BoothGlass",      (0.36, 0.53,  0.56),  0.20, 0.16, 0.015),
    11: ("NightLampLED",    (1.00, 0.90,  0.68),  0.00, 0.18, 0.010),
    12: ("NightVmsLED",     (1.00, 0.32,  0.06),  0.00, 0.22, 0.015),
    13: ("DarkRubber",      (0.07, 0.07,  0.07),  0.00, 0.94, 0.020),
    14: ("MossConcrete",    (0.18, 0.25,  0.16),  0.00, 0.93, 0.060),
    15: ("HazardRed",       (0.76, 0.12,  0.10),  0.08, 0.48, 0.025),
}


# ==============================================================================
# RESOLVE WRITABLE EXPORT PATH (ANTI PERMISSION-ERROR DI WINDOWS)
# ==============================================================================
def _is_dir_writable(base_dir):
    try:
        os.makedirs(base_dir, exist_ok=True)
        probe = os.path.join(base_dir, ".bw_write_test")
        with open(probe, "w", encoding="utf-8") as f:
            f.write("ok")
        os.remove(probe)
        return True
    except Exception:
        return False

def resolve_export_dir():
    candidates = []
    if CUSTOM_PROJECT_ROOT:
        candidates.append(os.path.join(CUSTOM_PROJECT_ROOT, "assets", "blender", "PropsAndWorld"))

    if bpy.data.filepath:
        blend_dir = os.path.dirname(bpy.path.abspath(bpy.data.filepath))
        norm = blend_dir.replace("\\", "/")
        if "/assets/blender" in norm:
            root = blend_dir[:norm.index("/assets/blender")]
            candidates.append(os.path.join(root, "assets", "blender", "PropsAndWorld"))
        else:
            candidates.append(os.path.join(blend_dir, "assets", "blender", "PropsAndWorld"))

    cwd = os.getcwd()
    if "program files" not in cwd.lower() and "windows\\system32" not in cwd.lower():
        candidates.append(os.path.join(cwd, "assets", "blender", "PropsAndWorld"))

    desktop = os.path.join(os.path.expanduser("~"), "Desktop")
    if os.path.isdir(desktop):
        candidates.append(os.path.join(desktop, "BeyondWall_Tollway_Assets", "assets", "blender", "PropsAndWorld"))

    candidates.append(os.path.join(tempfile.gettempdir(), "BeyondWall_Tollway_Assets", "assets", "blender", "PropsAndWorld"))

    for path in candidates:
        if _is_dir_writable(path):
            return path
    return candidates[-1]


# ==============================================================================
# 1K 4-MAP PBR ATLAS GENERATOR ('JakartaTollway' 1024x1024)
# ==============================================================================
def _save_or_create_image(name, size, pixels_flat, is_data, out_dir):
    if name in bpy.data.images:
        bpy.data.images.remove(bpy.data.images[name], do_unlink=True)
    img = bpy.data.images.new(name=name, width=size, height=size, alpha=False, is_data=is_data)
    try:
        img.colorspace_settings.name = 'Non-Color' if is_data else 'sRGB'
    except Exception:
        pass
    img.pixels.foreach_set(pixels_flat)
    png_path = os.path.join(out_dir, f"{name}.png")
    img.filepath_raw = png_path
    img.file_format = 'PNG'
    try:
        img.save()
        img.pack()
    except Exception:
        pass
    return img

def build_jakarta_tollway_pbr_atlas(out_dir, size=1024):
    """Bangun 1 material 'JakartaTollway' lengkap dengan 4-Map PBR 1024x1024."""
    tile_px = size // 4

    if HAS_NUMPY:
        rng = np.random.default_rng(2026)
        albedo = np.zeros((size, size, 4), dtype=np.float32)
        normal = np.zeros((size, size, 4), dtype=np.float32)
        metal  = np.zeros((size, size, 4), dtype=np.float32)
        rough  = np.zeros((size, size, 4), dtype=np.float32)
        albedo[..., 3] = 1.0; normal[..., 3] = 1.0; metal[..., 3] = 1.0; rough[..., 3] = 1.0
        normal[..., 0] = 0.5; normal[..., 1] = 0.5; normal[..., 2] = 1.0

        for idx, (_, rgb, met, rgh, n_amp) in ATLAS_TILES.items():
            col, row = idx % 4, idx // 4
            x0, x1 = col * tile_px, (col + 1) * tile_px
            y0, y1 = row * tile_px, (row + 1) * tile_px

            grain = rng.uniform(-n_amp, n_amp, size=(tile_px, tile_px)).astype(np.float32)
            # Tambah streak hujan/kotoran vertikal halus
            streaks = rng.uniform(-n_amp * 0.6, n_amp * 0.6, size=(1, tile_px)).astype(np.float32)
            tex_var = grain + streaks

            for c in range(3):
                albedo[y0:y1, x0:x1, c] = np.clip(rgb[c] + tex_var, 0.0, 1.0)

            m_val = np.clip(met + grain * 0.25, 0.0, 1.0)
            r_val = np.clip(rgh - grain * 0.35, 0.04, 1.0)
            for c in range(3):
                metal[y0:y1, x0:x1, c] = m_val
                rough[y0:y1, x0:x1, c] = r_val

            # Turunkan normal map dari gradien height grain
            dx = np.roll(grain, -1, axis=1) - grain
            dy = np.roll(grain, -1, axis=0) - grain
            normal[y0:y1, x0:x1, 0] = np.clip(0.5 + dx * 2.2, 0.0, 1.0)
            normal[y0:y1, x0:x1, 1] = np.clip(0.5 + dy * 2.2, 0.0, 1.0)
            normal[y0:y1, x0:x1, 2] = 1.0

        alb_flat = albedo.ravel()
        nrm_flat = normal.ravel()
        met_flat = metal.ravel()
        rgh_flat = rough.ravel()
    else:
        # Fallback murni tanpa numpy
        alb_flat = [0.5, 0.5, 0.5, 1.0] * (size * size)
        nrm_flat = [0.5, 0.5, 1.0, 1.0] * (size * size)
        met_flat = [0.0, 0.0, 0.0, 1.0] * (size * size)
        rgh_flat = [0.8, 0.8, 0.8, 1.0] * (size * size)

    img_alb = _save_or_create_image("JakartaTollway_Albedo",    size, alb_flat, False, out_dir)
    img_nrm = _save_or_create_image("JakartaTollway_Normal",    size, nrm_flat, True,  out_dir)
    img_met = _save_or_create_image("JakartaTollway_Metalness", size, met_flat, True,  out_dir)
    img_rgh = _save_or_create_image("JakartaTollway_Roughness", size, rgh_flat, True,  out_dir)

    mat_name = "JakartaTollway"
    if mat_name in bpy.data.materials:
        bpy.data.materials.remove(bpy.data.materials[mat_name], do_unlink=True)
    mat = bpy.data.materials.new(name=mat_name)
    if hasattr(mat, "use_nodes"):
        try:
            mat.use_nodes = True
        except Exception:
            pass

    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new('ShaderNodeOutputMaterial'); out.location = (520, 0)
    bsdf = nt.nodes.new('ShaderNodeBsdfPrincipled'); bsdf.location = (220, 0)
    nt.links.new(bsdf.outputs['BSDF'], out.inputs['Surface'])

    n_alb = nt.nodes.new('ShaderNodeTexImage'); n_alb.image = img_alb; n_alb.location = (-360, 260)
    n_met = nt.nodes.new('ShaderNodeTexImage'); n_met.image = img_met; n_met.location = (-360, 40)
    n_rgh = nt.nodes.new('ShaderNodeTexImage'); n_rgh.image = img_rgh; n_rgh.location = (-360, -180)
    n_nrm = nt.nodes.new('ShaderNodeTexImage'); n_nrm.image = img_nrm; n_nrm.location = (-560, -420)
    n_map = nt.nodes.new('ShaderNodeNormalMap'); n_map.location = (-200, -420)

    nt.links.new(n_alb.outputs['Color'], bsdf.inputs['Base Color'])
    if 'Metallic' in bsdf.inputs:
        nt.links.new(n_met.outputs['Color'], bsdf.inputs['Metallic'])
    if 'Roughness' in bsdf.inputs:
        nt.links.new(n_rgh.outputs['Color'], bsdf.inputs['Roughness'])
    nt.links.new(n_nrm.outputs['Color'], n_map.inputs['Color'])
    nt.links.new(n_map.outputs['Normal'], bsdf.inputs['Normal'])

    return mat


# ==============================================================================
# BMESH GEOMETRY HELPERS + ZERO-OVERLAP ATLAS UV PACKER
# ==============================================================================
def get_tile_layer(bm):
    return bm.faces.layers.int.get("tile_id") or bm.faces.layers.int.new("tile_id")

def add_box(bm, center, size, tile_idx=MAT_CONCRETE, rot_euler=(0.0, 0.0, 0.0), skip_bottom=False):
    t_lay = get_tile_layer(bm)
    hx, hy, hz = size[0] * 0.5, size[1] * 0.5, size[2] * 0.5
    rot = Euler(rot_euler, 'XYZ').to_matrix()
    c = Vector(center)

    local_v = [
        Vector((-hx, -hy, -hz)), Vector(( hx, -hy, -hz)),
        Vector(( hx,  hy, -hz)), Vector((-hx,  hy, -hz)),
        Vector((-hx, -hy,  hz)), Vector(( hx, -hy,  hz)),
        Vector(( hx,  hy,  hz)), Vector((-hx,  hy,  hz)),
    ]
    vs = [bm.verts.new(c + (rot @ v)) for v in local_v]

    faces_def = [
        (vs[4], vs[5], vs[6], vs[7]),  # +Z
        (vs[0], vs[1], vs[5], vs[4]),  # -Y
        (vs[1], vs[2], vs[6], vs[5]),  # +X
        (vs[2], vs[3], vs[7], vs[6]),  # +Y
        (vs[3], vs[0], vs[4], vs[7]),  # -X
    ]
    if not skip_bottom:
        faces_def.append((vs[3], vs[2], vs[1], vs[0]))  # -Z

    for q in faces_def:
        try:
            f = bm.faces.new(q)
            f.material_index = 0
            f[t_lay] = tile_idx
        except ValueError:
            pass

def add_ramp_slab(bm, start_pos, end_pos, width, thickness=0.45, tile_idx=MAT_GALV_STEEL):
    """Pelat tangga/ramp miring walkable mulus tanpa degenerate face."""
    t_lay = get_tile_layer(bm)
    p0, p1 = Vector(start_pos), Vector(end_pos)
    horiz = Vector((p1.x - p0.x, p1.y - p0.y, 0.0))
    fwd = horiz.normalized() if horiz.length > 1e-5 else Vector((1.0, 0.0, 0.0))
    side = Vector((-fwd.y, fwd.x, 0.0)) * (width * 0.5)
    drop = Vector((0.0, 0.0, thickness))

    v0 = bm.verts.new(p0 - side - drop)
    v1 = bm.verts.new(p0 + side - drop)
    v2 = bm.verts.new(p1 + side - drop)
    v3 = bm.verts.new(p1 - side - drop)
    v4 = bm.verts.new(p0 - side)
    v5 = bm.verts.new(p0 + side)
    v6 = bm.verts.new(p1 + side)
    v7 = bm.verts.new(p1 - side)

    faces_def = [
        (v4, v5, v6, v7),  # Top walkable slope
        (v3, v2, v1, v0),  # Bottom underside
        (v1, v2, v6, v5),  # Right side
        (v3, v0, v4, v7),  # Left side
        (v2, v3, v7, v6),  # End cap
        (v0, v1, v5, v4),  # Start cap
    ]
    for q in faces_def:
        try:
            f = bm.faces.new(q)
            f.material_index = 0
            f[t_lay] = tile_idx
        except ValueError:
            pass

def add_cylinder_seg(bm, p_a, p_b, r_a, r_b, sides=8, tile_idx=MAT_GALV_STEEL, cap_start=True, cap_end=True):
    t_lay = get_tile_layer(bm)
    pa, pb = Vector(p_a), Vector(p_b)
    axis = pb - pa
    if axis.length < 1e-5:
        return
    d = axis.normalized()
    ref = Vector((0.0, 0.0, 1.0)) if abs(d.z) < 0.92 else Vector((1.0, 0.0, 0.0))
    u = d.cross(ref).normalized()
    v = d.cross(u).normalized()

    ring_a, ring_b = [], []
    for i in range(sides):
        th = (2.0 * math.pi * i) / sides
        dir_r = u * math.cos(th) + v * math.sin(th)
        ring_a.append(bm.verts.new(pa + dir_r * r_a))
        ring_b.append(bm.verts.new(pb + dir_r * r_b))

    for i in range(sides):
        inext = (i + 1) % sides
        try:
            f = bm.faces.new((ring_a[i], ring_b[i], ring_b[inext], ring_a[inext]))
            f.material_index = 0
            f[t_lay] = tile_idx
        except ValueError:
            pass

    if cap_start:
        try:
            f = bm.faces.new(list(reversed(ring_a)))
            f.material_index = 0
            f[t_lay] = tile_idx
        except ValueError:
            pass
    if cap_end:
        try:
            f = bm.faces.new(ring_b)
            f.material_index = 0
            f[t_lay] = tile_idx
        except ValueError:
            pass

def pack_non_overlapping_atlas_uvs(bm):
    """Petakan tiap face ke sub-island eksklusif di dalam tile material 4x4 (0% UV overlap!)."""
    uv_lay = bm.loops.layers.uv.get("UVMap") or bm.loops.layers.uv.new("UVMap")
    t_lay = get_tile_layer(bm)

    by_tile = {}
    for f in bm.faces:
        tid = f[t_lay]
        by_tile.setdefault(tid, []).append(f)

    tile_pad = 6.0 / 1024.0  # Margin aman anti mipmap-bleed
    tile_span = 0.25 - 2.0 * tile_pad

    for tid, faces in by_tile.items():
        col, row = tid % 4, tid // 4
        u_origin = col * 0.25 + tile_pad
        v_origin = row * 0.25 + tile_pad

        grid_n = max(1, math.ceil(math.sqrt(len(faces))))
        cell_sz = tile_span / grid_n
        inner_pad = cell_sz * 0.10
        usable = max(1e-5, cell_sz - 2.0 * inner_pad)

        for idx, f in enumerate(faces):
            sc, sr = idx % grid_n, idx // grid_n
            u0 = u_origin + sc * cell_sz + inner_pad
            v0 = v_origin + sr * cell_sz + inner_pad

            n_loops = len(f.loops)
            if n_loops == 4:
                coords = ((u0, v0), (u0 + usable, v0), (u0 + usable, v0 + usable), (u0, v0 + usable))
                for lp, uv in zip(f.loops, coords):
                    lp[uv_lay].uv = uv
            else:
                cx, cy = u0 + usable * 0.5, v0 + usable * 0.5
                rad = usable * 0.48
                for li, lp in enumerate(f.loops):
                    ang = (2.0 * math.pi * li) / n_loops
                    lp[uv_lay].uv = (cx + math.cos(ang) * rad, cy + math.sin(ang) * rad)

def finalize_asset(name, bm, col, atlas_mat, export_queue=None):
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    pack_non_overlapping_atlas_uvs(bm)

    if name in bpy.data.objects:
        bpy.data.objects.remove(bpy.data.objects[name], do_unlink=True)
    if name in bpy.data.meshes:
        bpy.data.meshes.remove(bpy.data.meshes[name], do_unlink=True)

    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()

    while len(me.uv_layers) > 1:
        me.uv_layers.remove(me.uv_layers[-1])
    if len(me.uv_layers) == 0:
        me.uv_layers.new(name="UVMap")
    else:
        me.uv_layers[0].name = "UVMap"

    me.materials.append(atlas_mat)

    obj = bpy.data.objects.new(name, me)
    col.objects.link(obj)
    obj.location = (0.0, 0.0, 0.0)
    obj.rotation_euler = (0.0, 0.0, 0.0)
    obj.scale = (1.0, 1.0, 1.0)

    if export_queue is not None:
        export_queue.append(obj)
    return obj


# ==============================================================================
# 1. TollwayDeck_Straight32 (28.0 x 32.0 x 1.6 | Z: -1.6 -> 0.0)
# ==============================================================================
def build_tollway_deck_32(col, mat, q):
    bm = bmesh.new()
    # Badan dek aspal utama (permukaan atas aspal tepat Z = 0.0)
    add_box(bm, (0.0, 0.0, -0.55), (26.8, 32.0, 1.10), MAT_ASPHALT)
    # 3 Box girder beton di bawah dek (Z: -1.60 -> -1.10)
    for gx in (-9.2, 0.0, 9.2):
        add_box(bm, (gx, 0.0, -1.35), (1.8, 32.0, 0.50), MAT_CONCRETE)

    # Kanstin beton tipis tepi kiri & kanan (total lebar 28.0 stud) + garis bahu kuning menerus
    for sx in (-1.0, 1.0):
        add_box(bm, (sx * 13.7, 0.0, -0.72), (0.60, 32.0, 1.76), MAT_CONCRETE)
        add_box(bm, (sx * 11.8, 0.0, 0.015), (0.35, 32.0, 0.03), MAT_LINE_YELLOW, skip_bottom=True)

    # Marka garis putih putus-putus pembagi 3 lajur
    for lx in (-4.0, 4.0):
        for dy in (-12.0, -4.0, 4.0, 12.0):
            add_box(bm, (lx, dy, 0.015), (0.30, 4.2, 0.03), MAT_LINE_WHITE, skip_bottom=True)

    return finalize_asset("TollwayDeck_Straight32", bm, col, mat, q)


# ==============================================================================
# 2. TollwayElevated_PierT (26.0 x 5.0 x 24.0 | Z: -24.0 -> 0.0, Pivot di atas)
# ==============================================================================
def build_tollway_pier_t(col, mat, q):
    bm = bmesh.new()
    # Pier Head atas (permukaan tumpu tepat Z = 0.0)
    add_box(bm, (0.0, 0.0, -1.10), (26.0, 4.6, 2.20), MAT_CONCRETE)
    for sx in (-1.0, 1.0):
        add_box(bm, (sx * 7.8, 0.0, -2.55), (10.2, 4.2, 1.40), MAT_CONCRETE, rot_euler=(0.0, sx * -0.18, 0.0))

    # Kolom segi delapan (chamfered) + sabuk noda rembesan air hujan
    add_cylinder_seg(bm, (0.0, 0.0, -22.5), (0.0, 0.0, -2.1), 3.10, 2.90, sides=8, tile_idx=MAT_CONCRETE)
    add_cylinder_seg(bm, (0.0, 0.0, -5.4),  (0.0, 0.0, -2.2), 3.16, 2.96, sides=8, tile_idx=MAT_CONCRETE_DIRT, cap_start=False, cap_end=False)

    # Pile cap pondasi bawah (Z: -24.0 -> -22.5)
    add_box(bm, (0.0, 0.0, -23.25), (8.5, 5.0, 1.50), MAT_CONCRETE_DIRT)

    return finalize_asset("TollwayElevated_PierT", bm, col, mat, q)


# ==============================================================================
# 3. TollwayRetainingWall_32 (2.4 x 32.0 x 18.0 | Z: 0.0 -> +18.0)
# ==============================================================================
def build_retaining_wall_32(col, mat, q):
    bm = bmesh.new()
    add_box(bm, (0.0, 0.0, 9.0), (1.80, 32.0, 18.0), MAT_CONCRETE)
    # Lumut lembap di kaki dinding underpass
    add_box(bm, (0.0, 0.0, 2.1), (1.88, 32.0, 4.2), 14, skip_bottom=True)
    # Koping beton atas
    add_box(bm, (0.0, 0.0, 17.6), (2.40, 32.0, 0.8), MAT_CONCRETE)

    # Rib vertikal + pipa drainase (weep holes)
    for idx, y in enumerate((-14.0, -10.0, -6.0, -2.0, 2.0, 6.0, 10.0, 14.0)):
        add_box(bm, (0.0, y, 8.6), (2.25, 0.55, 17.2), MAT_CONCRETE)
        if idx % 2 == 0:
            add_cylinder_seg(bm, (-1.08, y, 2.4), (1.08, y, 2.4), 0.18, 0.18, sides=6, tile_idx=MAT_RUST_STEEL)

    return finalize_asset("TollwayRetainingWall_32", bm, col, mat, q)


# ==============================================================================
# 4. TollwaySoundBarrier_16 (0.6 x 16.0 x 9.0 | Z: 0.0 -> +9.0)
# ==============================================================================
def build_sound_barrier_16(col, mat, q):
    bm = bmesh.new()
    add_box(bm, (0.0, 0.0, 0.6), (0.60, 16.0, 1.2), MAT_CONCRETE)

    # Tiang H-Beam tiap 4.0 stud
    for py in (-7.85, -4.0, 0.0, 4.0, 7.85):
        add_box(bm, (0.0, py, 4.5), (0.48, 0.28, 9.0), MAT_GALV_STEEL)
        add_box(bm, (0.0, py, 4.5), (0.14, 0.44, 9.0), MAT_RUST_STEEL)

    # 4 Bay panel akustik (bay 1 bolong atas & bay 2 miring berkarat untuk celah tembak)
    for b_idx, by in enumerate((-5.925, -2.0, 2.0, 5.925)):
        add_box(bm, (0.0, by, 2.4), (0.22, 3.72, 2.35), MAT_ACOUSTIC)
        if b_idx == 2:
            add_box(bm, (0.08, by, 4.7), (0.22, 3.65, 2.25), MAT_RUST_STEEL, rot_euler=(0.05, 0.12, 0.04))
        else:
            add_box(bm, (0.0, by, 4.8), (0.22, 3.72, 2.35), MAT_ACOUSTIC)
        if b_idx != 1:
            add_box(bm, (-0.12, by, 7.45), (0.20, 3.72, 2.75), MAT_ACOUSTIC, rot_euler=(0.0, -0.14, 0.0))

    return finalize_asset("TollwaySoundBarrier_16", bm, col, mat, q)


# ==============================================================================
# 5. TollwayTwinLamp_PJU (10.0 x 1.6 x 18.0 | Z: 0.0 -> +18.0 + LampHead Hook)
# ==============================================================================
def build_twin_lamp_pju(col, mat, q):
    bm = bmesh.new()
    add_box(bm, (0.0, 0.0, 0.65), (1.5, 1.5, 1.3), MAT_CONCRETE)
    add_box(bm, (0.0, 0.0, 1.35), (1.1, 1.1, 0.15), MAT_RUST_STEEL)

    add_cylinder_seg(bm, (0.0, 0.0, 1.3),  (0.0, 0.0, 16.2), 0.34, 0.18, sides=8, tile_idx=MAT_GALV_STEEL)
    add_cylinder_seg(bm, (0.0, 0.0, 16.2), (0.0, 0.0, 16.7), 0.22, 0.12, sides=8, tile_idx=MAT_RUST_STEEL)

    for sx in (-1.0, 1.0):
        p0 = Vector((0.0, 0.0, 15.2))
        p1 = Vector((sx * 2.2, 0.0, 16.8))
        p2 = Vector((sx * 4.3, 0.0, 17.65))
        add_cylinder_seg(bm, p0, p1, 0.11, 0.09, sides=6, tile_idx=MAT_GALV_STEEL)
        add_cylinder_seg(bm, p1, p2, 0.09, 0.08, sides=6, tile_idx=MAT_GALV_STEEL)
        add_cylinder_seg(bm, (0.0, 0.0, 13.8), p1, 0.05, 0.05, sides=5, tile_idx=MAT_RUST_STEEL)
        add_box(bm, (sx * 4.45, 0.0, 17.75), (1.10, 0.68, 0.24), MAT_GALV_STEEL)

    main_obj = finalize_asset("TollwayTwinLamp_PJU", bm, col, mat, q)

    # Night Hook: child part 'LampHead' untuk SpotLight Malam 7 Menit
    bm_lamp = bmesh.new()
    for sx in (-1.0, 1.0):
        add_box(bm_lamp, (sx * 4.45, 0.0, 17.60), (0.94, 0.52, 0.08), MAT_EMISSIVE_LAMP)
    lamp_head = finalize_asset("LampHead", bm_lamp, col, mat, export_queue=None)
    lamp_head.parent = main_obj

    return main_obj


# ==============================================================================
# 6. TollwayGuardrail_WBeam16 (0.8 x 16.0 x 2.6 | Z: 0.0 -> +2.6)
# ==============================================================================
def build_guardrail_wbeam_16(col, mat, q):
    bm = bmesh.new()
    for py in (-7.6, -3.8, 0.0, 3.8, 7.6):
        add_box(bm, (-0.10, py, 1.25), (0.32, 0.26, 2.50), MAT_GALV_STEEL)
        add_box(bm, ( 0.14, py, 1.85), (0.18, 0.24, 0.75), MAT_RUST_STEEL)
        # Reflektor mata kucing
        add_box(bm, ( 0.26, py, 2.46), (0.08, 0.22, 0.22), 15)

    for wx, wz, wh in ((0.30, 2.18, 0.14), (0.20, 2.02, 0.12), (0.32, 1.85, 0.16), (0.20, 1.68, 0.12), (0.30, 1.52, 0.14)):
        add_box(bm, (wx, 0.0, wz), (0.10, 16.0, wh), MAT_GALV_STEEL)

    return finalize_asset("TollwayGuardrail_WBeam16", bm, col, mat, q)


# ==============================================================================
# 7. TollwayTollGate_GTO (42.0 x 18.0 x 20.0 | Kolong 14.5 >= 13.5 stud)
# ==============================================================================
def build_tollgate_gto(col, mat, q):
    bm = bmesh.new()
    for idx, ix in enumerate((-13.0, 0.0, 13.0)):
        add_box(bm, (ix, 0.0, 0.65), (2.8, 16.0, 1.30), MAT_CONCRETE)
        add_cylinder_seg(bm, (ix, -8.0, 0.0), (ix, -8.0, 1.35), 1.4, 1.3, sides=8, tile_idx=MAT_YELLOW_CRASH)
        add_cylinder_seg(bm, (ix,  8.0, 0.0), (ix,  8.0, 1.35), 1.4, 1.3, sides=8, tile_idx=MAT_YELLOW_CRASH)

        # Bilik gardu kaca pecah + mesin tap GTO
        add_box(bm, (ix, 0.5, 5.2), (2.3, 6.2, 7.8), MAT_CONCRETE)
        add_box(bm, (ix, 0.5, 6.2), (2.38, 4.4, 3.2), MAT_GLASS_BROKEN)
        add_box(bm, (ix + 1.55, -2.6, 2.7), (0.7, 0.9, 2.8), MAT_BLUE_SIGN)
        add_box(bm, (ix + 1.85, -2.6, 3.3), (0.2, 0.6, 0.8), MAT_YELLOW_CRASH)

        # Palang otomatis patah di 2 lajur
        if idx < 2:
            add_box(bm, (ix + 1.5, 3.4, 2.5), (0.8, 0.8, 2.4), MAT_YELLOW_CRASH)
            add_box(bm, (ix + 3.4, 3.4, 3.1), (3.8, 0.16, 0.22), 15, rot_euler=(0.0, 0.38, 0.05))
            add_box(bm, (ix + 5.6, 3.5, 1.6), (2.4, 0.16, 0.22), MAT_LINE_WHITE, rot_euler=(0.0, 1.15, -0.12))

        add_box(bm, (ix, -4.5, 7.25), (1.6, 1.6, 14.5), MAT_GALV_STEEL)
        add_box(bm, (ix,  4.5, 7.25), (1.6, 1.6, 14.5), MAT_GALV_STEEL)

    # Kanopi Trapesium JORR (Z bawah = 14.5 >= 13.5 stud clearance WendigoWalker)
    add_box(bm, (0.0, 0.0, 15.2),  (42.0, 18.0, 1.4), MAT_CONCRETE)
    add_box(bm, (0.0, 0.0, 17.6),  (39.5, 16.2, 3.4), MAT_BLUE_SIGN)
    add_box(bm, (0.0, 0.0, 19.65), (37.0, 14.8, 0.7), MAT_YELLOW_CRASH)

    # Papan jalur "e-Toll Only / Truk"
    for lx, t_id in ((-6.5, MAT_BLUE_SIGN), (6.5, MAT_YELLOW_CRASH)):
        add_box(bm, (lx, -8.85, 16.6), (7.6, 0.30, 2.2), t_id)
        add_box(bm, (lx, -9.02, 16.6), (6.6, 0.08, 0.45), MAT_LINE_WHITE)

    return finalize_asset("TollwayTollGate_GTO", bm, col, mat, q)


# ==============================================================================
# 8. TollwayPedestrianJPO_Bridge (66.0 x 5.5 x 22.0 | Dek Z=14.5, Walkable Stairs)
# ==============================================================================
def build_pedestrian_jpo(col, mat, q):
    bm = bmesh.new()
    deck_z = 14.5
    span_x = 40.0  # X: -20.0 -> +20.0 (kolong bebas 39 stud, tinggi bebas 13.9 >= 13.5 stud!)

    # Dek lantai utama JPO
    add_box(bm, (0.0, 0.0, deck_z - 0.30), (span_x, 4.4, 0.60), MAT_CONCRETE)

    # Sangkar kawat baja biru-karat atas
    for sy in (-2.1, 2.1):
        add_box(bm, (0.0, sy, deck_z + 3.6), (span_x, 0.25, 0.35), MAT_BLUE_SIGN)
        for i in range(11):
            px = -20.0 + i * 4.0
            t_post = MAT_RUST_STEEL if i % 3 == 0 else MAT_BLUE_SIGN
            add_box(bm, (px, sy, deck_z + 1.8), (0.24, 0.24, 3.6), t_post)
            if i < 10:
                for hz in (1.0, 2.0, 3.0):
                    add_box(bm, (px + 2.0, sy, deck_z + hz), (4.0, 0.08, 0.12), MAT_RUST_STEEL)

    # Atap JPO & papan spanduk/rambu atas (Z puncak = 22.0, lebar Y = 5.5)
    add_box(bm, (0.0, 0.0, 18.45), (span_x + 0.8, 5.5, 0.35), MAT_GALV_STEEL)
    add_box(bm, (0.0, -2.55, 20.3), (24.0, 0.40, 3.4), MAT_BLUE_SIGN)

    # Pilar & Tangga Switchback 2-Flight Walkable (presisi di dalam footprint 66.0 x 5.5!)
    for sx in (-1.0, 1.0):
        for sy in (-1.9, 1.9):
            add_box(bm, (sx * 19.6, sy, deck_z * 0.5), (1.1, 1.1, deck_z), MAT_CONCRETE)

        # Mid-landing di X = +-30.2 .. +-33.0 (total bentang X = 66.0 stud), Z = 7.25
        add_box(bm, (sx * 31.6, 0.0, 7.05), (2.8, 5.0, 0.45), MAT_CONCRETE)
        for sy in (-2.1, 2.1):
            add_box(bm, (sx * 32.6, sy, 3.55), (0.8, 0.8, 7.10), MAT_CONCRETE)

        # Flight Atas (Y = -1.25, kemiringan 35.4 derajat mulus walkable)
        add_ramp_slab(bm, (sx * 20.0, -1.25, deck_z), (sx * 30.2, -1.25, 7.25), 2.1, 0.42, MAT_GALV_STEEL)
        add_box(bm, (sx * 25.1, -2.35, 11.9), (12.4, 0.14, 0.22), MAT_BLUE_SIGN, rot_euler=(0.0, sx * 0.62, 0.0))

        # Flight Bawah (Y = +1.25, putar balik turun ke Z = 0.0 trotoar)
        add_ramp_slab(bm, (sx * 30.2, 1.25, 7.25), (sx * 20.0, 1.25, 0.0), 2.1, 0.42, MAT_GALV_STEEL)
        add_box(bm, (sx * 25.1, 2.35, 4.65), (12.4, 0.14, 0.22), MAT_RUST_STEEL, rot_euler=(0.0, -sx * 0.62, 0.0))

        # Pagar pengaman ujung landing luar
        add_box(bm, (sx * 32.9, 0.0, 8.4), (0.18, 5.0, 2.3), MAT_BLUE_SIGN)

    return finalize_asset("TollwayPedestrianJPO_Bridge", bm, col, mat, q)


# ==============================================================================
# 9A. TollwayVMS_Gantry (Lebar 22.0, Kolong 14.2 >= 13.5 + VmsScreen Night Hook)
# ==============================================================================
def build_vms_gantry(col, mat, q):
    bm = bmesh.new()
    add_box(bm, (-9.9, 0.0, 0.6), (2.2, 2.2, 1.2), MAT_CONCRETE)
    add_cylinder_seg(bm, (-9.9, 0.0, 1.2), (-9.9, 0.0, 17.8), 0.72, 0.58, sides=8, tile_idx=MAT_GALV_STEEL)

    for z_beam in (14.6, 17.2):
        add_cylinder_seg(bm, (-9.9, 0.0, z_beam), (11.0, 0.0, z_beam), 0.26, 0.22, sides=6, tile_idx=MAT_GALV_STEEL)
    for tx in (-6.5, -2.5, 1.5, 5.5, 9.5):
        add_cylinder_seg(bm, (tx, 0.0, 14.6), (tx, 0.0, 17.2), 0.14, 0.14, sides=5, tile_idx=MAT_RUST_STEEL)

    # Box housing VMS (Z bawah = 14.2 >= 13.5 stud clearance)
    add_box(bm, (2.6, 0.0, 15.9), (13.6, 1.1, 3.4), 13)
    add_box(bm, (2.6, -0.58, 17.65), (13.8, 0.35, 0.20), MAT_GALV_STEEL)

    main_obj = finalize_asset("TollwayVMS_Gantry", bm, col, mat, q)

    # Night Hook: child part 'VmsScreen' untuk SurfaceGui teks evakuasi
    bm_vms = bmesh.new()
    add_box(bm_vms, (2.6, -0.56, 15.9), (12.8, 0.08, 2.8), MAT_EMISSIVE_VMS)
    vms_screen = finalize_asset("VmsScreen", bm_vms, col, mat, export_queue=None)
    vms_screen.parent = main_obj

    return main_obj


# ==============================================================================
# 9B. TollwayKM_Post (1.0 x 0.4 x 2.8 + Yellow Crash Barrel Percabangan Ramp)
# ==============================================================================
def build_km_post_and_barrel(col, mat, q):
    bm = bmesh.new()
    # Patok KM Tol Biru Jasa Marga (1.0 x 0.4 x 2.8)
    add_box(bm, (0.0, 0.0, 0.25), (1.00, 0.40, 0.50), MAT_CONCRETE)
    add_box(bm, (0.0, 0.0, 1.58), (0.82, 0.24, 2.26), MAT_BLUE_SIGN)
    add_box(bm, (0.0, 0.0, 2.75), (0.86, 0.28, 0.10), MAT_LINE_WHITE)
    add_box(bm, (0.0, -0.13, 1.95), (0.64, 0.04, 0.85), MAT_LINE_WHITE)

    # Yellow Crash Barrel percabangan ramp
    add_cylinder_seg(bm, (1.35, 0.0, 0.0),  (1.35, 0.0, 2.25), 0.78, 0.72, sides=10, tile_idx=MAT_YELLOW_CRASH)
    add_cylinder_seg(bm, (1.35, 0.0, 1.50), (1.35, 0.0, 1.82), 0.76, 0.75, sides=10, tile_idx=MAT_LINE_WHITE, cap_start=False, cap_end=False)
    add_cylinder_seg(bm, (1.35, 0.0, 2.25), (1.35, 0.0, 2.35), 0.74, 0.68, sides=10, tile_idx=13)

    return finalize_asset("TollwayKM_Post", bm, col, mat, q)


# ==============================================================================
# VERSION-SAFE GLB EXPORTER & BUILD ORCHESTRATOR
# ==============================================================================
def export_single_asset_glb(obj, out_dir):
    os.makedirs(out_dir, exist_ok=True)
    filepath = os.path.join(out_dir, f"{obj.name}.glb")

    saved_loc = obj.location.copy()
    obj.location = (0.0, 0.0, 0.0)

    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    for child in obj.children:
        child.select_set(True)
    bpy.context.view_layer.objects.active = obj

    desired_kwargs = {
        "filepath": filepath,
        "export_format": "GLB",
        "use_selection": True,
        "export_apply": True,
        "export_yup": True,
        "export_texcoords": True,
        "export_normals": True,
        "export_materials": "EXPORT",
    }
    valid_props = set(bpy.ops.export_scene.gltf.get_rna_type().properties.keys())
    safe_kwargs = {k: v for k, v in desired_kwargs.items() if k in valid_props}
    bpy.ops.export_scene.gltf(**safe_kwargs)

    obj.location = saved_loc
    return filepath

def build_all_simatupang_tollway_assets():
    if bpy.context.active_object and bpy.context.mode != 'OBJECT':
        try:
            bpy.ops.object.mode_set(mode='OBJECT')
        except Exception:
            pass

    out_dir = resolve_export_dir()

    if CLEAR_EXISTING_SCENE:
        for obj in list(bpy.data.objects):
            bpy.data.objects.remove(obj, do_unlink=True)
        for me in list(bpy.data.meshes):
            if me.users == 0:
                bpy.data.meshes.remove(me)

    col_name = "TB_Simatupang_JORR_Batch2B"
    col = bpy.data.collections.get(col_name) or bpy.data.collections.new(col_name)
    if col_name not in bpy.context.scene.collection.children:
        bpy.context.scene.collection.children.link(col)

    atlas_mat = build_jakarta_tollway_pbr_atlas(out_dir, size=1024)
    assets = []

    build_tollway_deck_32(col, atlas_mat, assets)
    build_tollway_pier_t(col, atlas_mat, assets)
    build_retaining_wall_32(col, atlas_mat, assets)
    build_sound_barrier_16(col, atlas_mat, assets)
    build_twin_lamp_pju(col, atlas_mat, assets)
    build_guardrail_wbeam_16(col, atlas_mat, assets)
    build_tollgate_gto(col, atlas_mat, assets)
    build_pedestrian_jpo(col, atlas_mat, assets)
    build_vms_gantry(col, atlas_mat, assets)
    build_km_post_and_barrel(col, atlas_mat, assets)

    if EXPORT_GLB:
        for obj in assets:
            export_single_asset_glb(obj, out_dir)

    if SETUP_SHOWCASE_LAYOUT:
        showcase_offsets = [
            (  0.0, 0.0,  0.0),  # TollwayDeck_Straight32
            ( 35.0, 0.0, 24.0),  # TollwayElevated_PierT
            ( 58.0, 0.0,  0.0),  # TollwayRetainingWall_32
            ( 72.0, 0.0,  0.0),  # TollwaySoundBarrier_16
            ( 88.0, 0.0,  0.0),  # TollwayTwinLamp_PJU
            (102.0, 0.0,  0.0),  # TollwayGuardrail_WBeam16
            (132.0, 0.0,  0.0),  # TollwayTollGate_GTO
            (196.0, 0.0,  0.0),  # TollwayPedestrianJPO_Bridge
            (250.0, 0.0,  0.0),  # TollwayVMS_Gantry
            (272.0, 0.0,  0.0),  # TollwayKM_Post
        ]
        for obj, pos in zip(assets, showcase_offsets):
            obj.location = pos

    print("\n" + "=" * 74)
    print(" TB SIMATUPANG (JORR) - ROBLOX 3D ASSET PRODUCTION AUDIT")
    print("=" * 74)
    for o in assets:
        tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
        for ch in o.children:
            tris += sum(len(p.vertices) - 2 for p in ch.data.polygons)
        limit = 8500 if o.name in ("TollwayTollGate_GTO", "TollwayPedestrianJPO_Bridge") else 4000
        status = "OK" if tris <= limit else "OVER BUDGET!"
        print(f"  {o.name:<30} | {tris:>5,} / {limit:,} tris | [{status}]")
    print("-" * 74)
    print(f"  Output Folder (10 .glb + 4 PBR 1K PNG) -> {out_dir}")
    print("=" * 74 + "\n")

    # Tampilkan popup konfirmasi langsung di layar Blender supaya lokasi export langsung kelihatan
    if not bpy.app.background and bpy.context.window_manager:
        def _draw_done(self, _ctx):
            self.layout.label(text=f"10 .glb + 4 PBR 1K PNG berhasil dibuat!")
            self.layout.label(text=f"Folder: {out_dir}")
        try:
            bpy.context.window_manager.popup_menu(_draw_done, title="TB Simatupang JORR Assets Ready", icon='CHECKMARK')
        except Exception:
            pass

if __name__ == "__main__":
    build_all_simatupang_tollway_assets()
