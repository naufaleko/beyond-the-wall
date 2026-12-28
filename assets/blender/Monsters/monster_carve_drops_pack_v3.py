import bpy
import bmesh
import math
from mathutils import Vector, Matrix

# ==============================================================================
# PURE BPY GENERATOR: MONSTER CARVE DROPS PACK V3.0 — COMPLETE TIER 1-3 EDITION (6 TROPHIES)
# ==============================================================================
# Paket Lengkap 4 Item Carve Drop Monster "Beyond the Wall" (1 Unit = 1 Stud):
#   1. VocalSac_T1          (Drop Clean-Tear RukoLurker -> Comp_VocalSac)
#      - Kantung suara bioluminesensi hijau-lumut 3-lobus berurat arteri merah,
#        cincin tulang rawan trakea terpotong bersih, klem akustik tembaga karat,
#        staples bedah baja, & tag spesimen kuningan.
#   2. CrawlerBileGland_T2  (Drop Elemental CiliwungCrawler -> Comp_BileSac)
#      - Kelenjar empedu asam korosif multi-lobus + pustula bertekanan, ditutup
#        flensa oktagonal Reinforced Heavy Alloy 8-baut, katup pelepas tekanan
#        kuningan, indikator termal amber, & sisik osteoderm buaya berlunas.
#   3. StalkerSinew_T1      (Drop Tendon StalkerHound / Wendigo Walker)
#      - Pilinan 3 urat tendon Achilles cyan-teal berpendar + serat otot merah,
#        tertancap pada serpihan tulang Wendigo pucat, klem clevis baja gelap,
#        batang mikro-piston hidrolik bengkok, & serabut kabel saraf terurai.
#   4. BehemothCoreShard_T2 (Drop Inti Reaktor ArmoredBehemoth / Mech Taurus)
#      - Pecahan inti bio-reaktor kristal/organik hijau-asam & bara amber panas
#        yang mencuat dari cangkang turbin baja gelap & cincin penahan tembaga,
#        lengkap dengan sirip pendingin reaktor & pipa konduit plasma terputus.
#
# Kompatibilitas Pipeline Roblox:
#   - Masing-masing item adalah 1 MeshPart utuh (Zero Welds, anti-lepas saat
#     jatuh ke tanah sebagai fisik loot pickup maupun di-preview di Inventory).
#   - Seluruh UV otomatis dipetakan presisi ke 9 Sub-Tile Atlas 1K PBR
#     "MonsterCarveDrops" (ReplicatedStorage.Shared.PbrSurfaceAppearances.MonsterCarveDrops)!
#   - Titik pusat geometri (Local AABB Center) tiap item terkunci di (0, 0, 0).
# ==============================================================================

TARGET_COLLECTION = "MonsterCarveDrops_Pack"
IGNORE_COLLECTIONS = {"MCD_Studio_DoNotExport"}

# Pilih item mana saja yang ingin dibangun:
BUILD_ITEMS = {
    "VocalSac_T1":           True,
    "CrawlerBileGland_T2":   True,
    "StalkerSinew_T1":       True,
    "BehemothCoreShard_T2":  True,
    "ApexFurnaceCore_T3":    True,
    "VolcanicSlagBarrel_T3": True,
}

# Pilihan Preset Polycount:
#   'ROBLOX_ULTRALIGHT' -> ~1.1k - 1.5k tris per item (~5.2k total 4 item)
#   'ROBLOX_OPTIMAL'    -> ~1.6k - 2.2k tris per item (~7.6k total 4 item, Default)
#   'ROBLOX_HERO'       -> ~2.2k - 3.0k tris per item (~10.2k total 4 item)
ROBLOX_PRESET = 'ROBLOX_OPTIMAL'

DROP_SCALE_MULTIPLIER = 1.0          # 1.0 = ukuran ideal loot pickup Roblox (~1.2 - 1.65 stud)
SHOWCASE_LINEUP_IN_VIEWPORT = True   # True = jejerkan rapi di sumbu X Blender agar tidak tumpang tindih
AUTO_EXPORT_INDIVIDUAL_GLBS = False  # Set True untuk otomatis menulis 4 file <NamaItem>.glb terpisah di (0,0,0)!
CUSTOM_GLB_OUT_DIR = ""

BAKE_VERTEX_COLORS = True
AUTO_SWITCH_VIEWPORT_SHADING = True
CLEAR_EXISTING_SCENE = True
SETUP_PRESENTATION = True

CFG = {
    'ROBLOX_ULTRALIGHT': {'sac_segs': 10, 'sac_rings': 5, 'tube_sides': 5, 'vein_sub': 1, 'bolt_details': False},
    'ROBLOX_OPTIMAL':    {'sac_segs': 12, 'sac_rings': 6, 'tube_sides': 6, 'vein_sub': 2, 'bolt_details': True},
    'ROBLOX_HERO':       {'sac_segs': 16, 'sac_rings': 7, 'tube_sides': 8, 'vein_sub': 2, 'bolt_details': True},
}[ROBLOX_PRESET]

# ==============================================================================
# 9 SUB-TILE MATERIAL PALETTE — 1:1 PARITY DENGAN build_monster_carve_drops()
# ==============================================================================
MAT_DARK_ALLOY    = 0   # Tile (0,  0): Forged Dark Gunmetal Alloy & Heavy Clamps
MAT_COPPER_RUST   = 1   # Tile (1,  0): Weathered Copper-Bronze Collar & Rusted Pipe
MAT_BRUSHED_STEEL = 2   # Tile (0,  1): Surgical Steel Staples, Pins & Piston Rods
MAT_IVORY_BONE    = 3   # Tile (1L, 1): Calcified Tracheal Bone, Osteoderms & Splinters
MAT_BRASS_GOLD    = 4   # Tile (1R, 1): Brass Pressure Valves & Hazard Specimen Tags
MAT_CRIMSON_FLESH = 5   # Tile (2L, 0): Severed Arterial Veins, Raw Muscle & Ducts
MAT_ACID_GLAND    = 6   # Tile (2R, 0): Bioluminescent Moss/Acid Green-Yellow Sac & Crystal
MAT_CYAN_SINEW    = 7   # Tile (2L, 1): Electric Cyan-Teal Bio-Sinew & Acoustic Nerves
MAT_AMBER_CORE    = 8   # Tile (2R, 1): Superheated Amber-Ember Reactor Core & Thermal Bead

MAT_VIEWPORT_PROPS = {
    MAT_DARK_ALLOY:    ((0.12, 0.14, 0.17, 1.0), 0.86, 0.46),
    MAT_COPPER_RUST:   ((0.46, 0.30, 0.16, 1.0), 0.76, 0.44),
    MAT_BRUSHED_STEEL: ((0.52, 0.57, 0.64, 1.0), 0.92, 0.28),
    MAT_IVORY_BONE:    ((0.64, 0.60, 0.50, 1.0), 0.00, 0.62),
    MAT_BRASS_GOLD:    ((0.74, 0.54, 0.18, 1.0), 0.90, 0.32),
    MAT_CRIMSON_FLESH: ((0.45, 0.04, 0.04, 1.0), 0.00, 0.22),
    MAT_ACID_GLAND:    ((0.36, 0.92, 0.10, 1.0), 0.00, 0.20),
    MAT_CYAN_SINEW:    ((0.12, 0.78, 0.96, 1.0), 0.00, 0.20),
    MAT_AMBER_CORE:    ((1.00, 0.42, 0.06, 1.0), 0.00, 0.18),
}

# Koordinat UV Sub-Tile "MonsterCarveDrops" (10px mipmap-safe inset pada atlas 1024x1024)
CARVE_DROPS_UV_TILES = {
    MAT_DARK_ALLOY:    (0.0098, 0.3232, 0.0098, 0.4902),
    MAT_COPPER_RUST:   (0.3428, 0.6562, 0.0098, 0.4902),
    MAT_BRUSHED_STEEL: (0.0098, 0.3232, 0.5098, 0.9902),
    MAT_IVORY_BONE:    (0.3428, 0.4893, 0.5098, 0.9902),
    MAT_BRASS_GOLD:    (0.5088, 0.6562, 0.5098, 0.9902),
    MAT_CRIMSON_FLESH: (0.6758, 0.8232, 0.0098, 0.4902),
    MAT_ACID_GLAND:    (0.8428, 0.9902, 0.0098, 0.4902),
    MAT_CYAN_SINEW:    (0.6758, 0.8232, 0.5098, 0.9902),
    MAT_AMBER_CORE:    (0.8428, 0.9902, 0.5098, 0.9902),
}


# ==============================================================================
# PURE-PYTHON 3D NOISE & SHADER PALETTE BUILDER
# ==============================================================================
def _hash3(ix, iy, iz):
    n = (ix * 73856093) ^ (iy * 19349663) ^ (iz * 83492791)
    n = (n << 13) ^ n
    return 1.0 - ((n * (n * n * 15731 + 789221) + 1376312589) & 0x7fffffff) / 1073741824.0

def noise3(x, y, z):
    ix, iy, iz = math.floor(x), math.floor(y), math.floor(z)
    fx, fy, fz = x - ix, y - iy, z - iz
    ux, uy, uz = fx * fx * (3.0 - 2.0 * fx), fy * fy * (3.0 - 2.0 * fy), fz * fz * (3.0 - 2.0 * fz)
    c000 = _hash3(ix, iy, iz);         c100 = _hash3(ix + 1, iy, iz)
    c010 = _hash3(ix, iy + 1, iz);     c110 = _hash3(ix + 1, iy + 1, iz)
    c001 = _hash3(ix, iy, iz + 1);     c101 = _hash3(ix + 1, iy, iz + 1)
    c011 = _hash3(ix, iy + 1, iz + 1); c111 = _hash3(ix + 1, iy + 1, iz + 1)
    x00 = c000 + (c100 - c000) * ux;   x10 = c010 + (c110 - c010) * ux
    x01 = c001 + (c101 - c001) * ux;   x11 = c011 + (c111 - c011) * ux
    return (x00 + (x10 - x00) * uy) + ((x01 + (x11 - x01) * uy) - (x00 + (x10 - x00) * uy)) * uz

def fbm3(x, y, z, octaves=2):
    val, amp, freq = 0.0, 0.5, 1.0
    for _ in range(octaves):
        val += amp * noise3(x * freq, y * freq, z * freq)
        freq *= 2.07; amp *= 0.5
    return val

def set_sock(node, names, val):
    if isinstance(names, str):
        names = [names]
    for nm in names:
        if nm in node.inputs:
            node.inputs[nm].default_value = val
            return node.inputs[nm]
    return None

def add_ramp(N, loc, stops):
    cr = N.new('ShaderNodeValToRGB'); cr.location = loc
    elems = cr.color_ramp.elements
    elems[0].position, elems[0].color = stops[0][0], stops[0][1]
    elems[1].position, elems[1].color = stops[-1][0], stops[-1][1]
    for pos, col in stops[1:-1]:
        e = elems.new(pos); e.color = col
    return cr

def build_material_palette():
    specs = [
        ("MCD_DarkGunmetalAlloy", MAT_DARK_ALLOY,    ((0.08, 0.10, 0.13, 1), (0.22, 0.26, 0.31, 1)), 0.0,  14.0),
        ("MCD_WeatheredCopper",   MAT_COPPER_RUST,   ((0.28, 0.16, 0.08, 1), (0.68, 0.48, 0.26, 1)), 0.0,  10.0),
        ("MCD_SurgicalSteel",     MAT_BRUSHED_STEEL, ((0.36, 0.41, 0.48, 1), (0.72, 0.77, 0.84, 1)), 0.0,  18.0),
        ("MCD_CalcifiedBone",     MAT_IVORY_BONE,    ((0.38, 0.34, 0.27, 1), (0.78, 0.74, 0.63, 1)), 0.0,  12.0),
        ("MCD_HazardBrass",       MAT_BRASS_GOLD,    ((0.46, 0.32, 0.10, 1), (0.88, 0.68, 0.24, 1)), 0.0,  14.0),
        ("MCD_SeveredCrimson",    MAT_CRIMSON_FLESH, ((0.16, 0.015, 0.015, 1), (0.62, 0.08, 0.06, 1)), 1.2, 9.0),
        ("MCD_BiolumAcidGland",   MAT_ACID_GLAND,    ((0.12, 0.36, 0.03, 1), (0.55, 0.98, 0.16, 1)), 11.0,  8.0),
        ("MCD_CyanBioSinew",      MAT_CYAN_SINEW,    ((0.04, 0.24, 0.32, 1), (0.22, 0.90, 1.00, 1)), 10.5, 10.0),
        ("MCD_AmberReactorCore",  MAT_AMBER_CORE,    ((0.36, 0.08, 0.01, 1), (1.00, 0.52, 0.08, 1)), 14.0,  7.0),
    ]
    mats = []
    for nm, idx, (c_lo, c_hi), em_str, n_scale in specs:
        if nm in bpy.data.materials:
            bpy.data.materials.remove(bpy.data.materials[nm], do_unlink=True)
        mat = bpy.data.materials.new(name=nm)
        col, met, rgh = MAT_VIEWPORT_PROPS[idx]
        mat.diffuse_color = col; mat.metallic = met; mat.roughness = rgh
        if hasattr(mat, "use_nodes"):
            try:
                mat.use_nodes = True
            except Exception:
                pass
        nt = mat.node_tree; nt.nodes.clear()
        out = nt.nodes.new('ShaderNodeOutputMaterial'); out.location = (640, 0)
        bsdf = nt.nodes.new('ShaderNodeBsdfPrincipled'); bsdf.location = (320, 0)
        nt.links.new(bsdf.outputs['BSDF'], out.inputs['Surface'])

        tc = nt.nodes.new('ShaderNodeTexCoord'); tc.location = (-620, 0)
        ns = nt.nodes.new('ShaderNodeTexNoise'); ns.location = (-400, 40)
        ns.inputs['Scale'].default_value = n_scale; ns.inputs['Detail'].default_value = 9.0
        nt.links.new(tc.outputs['Object'], ns.inputs['Vector'])

        cr = add_ramp(nt.nodes, (-140, 60), [(0.18, c_lo), (0.84, c_hi)])
        nt.links.new(ns.outputs['Fac'], cr.inputs['Fac'])
        nt.links.new(cr.outputs['Color'], bsdf.inputs['Base Color'])

        set_sock(bsdf, "Metallic", met)
        set_sock(bsdf, "Roughness", rgh)
        if em_str > 0.0:
            for em_nm in ("Emission Color", "Emission"):
                if em_nm in bsdf.inputs:
                    nt.links.new(cr.outputs['Color'], bsdf.inputs[em_nm]); break
            set_sock(bsdf, "Emission Strength", em_str)

        bmp = nt.nodes.new('ShaderNodeBump'); bmp.location = (90, -160)
        bmp.inputs['Strength'].default_value = 0.35
        nt.links.new(ns.outputs['Fac'], bmp.inputs['Height'])
        nt.links.new(bmp.outputs['Normal'], bsdf.inputs['Normal'])
        mats.append(mat)
    return mats


# ==============================================================================
# GEOMETRY PRIMITIVES FOR HIGH-DETAIL BIOMECHANICAL TROPHIES
# ==============================================================================
def safe_ortho(vec):
    v = vec.normalized()
    ref = Vector((0.0, 0.0, 1.0)) if abs(v.z) < 0.92 else Vector((1.0, 0.0, 0.0))
    b = v.cross(ref).normalized()
    return b, b.cross(v).normalized()

def catmull_rom_chain(ctrl_pts, subdivisions=2):
    subdivisions = max(1, int(subdivisions))
    if len(ctrl_pts) < 2 or subdivisions == 1:
        return list(ctrl_pts)
    pts = [ctrl_pts[0]] + list(ctrl_pts) + [ctrl_pts[-1]]
    out = []
    for i in range(1, len(pts) - 2):
        p0, p1, p2, p3 = pts[i - 1], pts[i], pts[i + 1], pts[i + 2]
        steps = subdivisions if i < len(pts) - 3 else subdivisions + 1
        for s in range(steps):
            t = s / float(subdivisions)
            t2, t3 = t * t, t * t * t
            out.append(0.5 * (
                (2.0 * p1) + (-p0 + p2) * t
                + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
                + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
            ))
    return out

def parallel_frames(pts):
    n = len(pts)
    tangents = []
    for i in range(n):
        t = (pts[1] - pts[0]) if i == 0 else ((pts[-1] - pts[-2]) if i == n - 1 else (pts[i + 1] - pts[i - 1]))
        tangents.append(t.normalized() if t.length > 1e-6 else Vector((0.0, 1.0, 0.0)))
    b0, n0 = safe_ortho(tangents[0])
    normals, binormals = [n0], [b0]
    for i in range(1, n):
        tp, tc = tangents[i - 1], tangents[i]
        ax = tp.cross(tc)
        if ax.length < 1e-6:
            nc = normals[-1].copy()
        else:
            ang = math.acos(max(-1.0, min(1.0, tp.dot(tc))))
            nc = (Matrix.Rotation(ang, 3, ax.normalized()) @ normals[-1]).normalized()
        bc = tc.cross(nc).normalized()
        normals.append(bc.cross(tc).normalized())
        binormals.append(bc)
    return tangents, normals, binormals

def add_lofted_tube(
    bm, pts, radii_xz, mat_idx=MAT_DARK_ALLOY, sides=8,
    squareness=0.0, rib_amp=0.0, rib_freq=10.0, boil_amp=0.0,
    smooth=True, cap_start=True, cap_end=True, dome_caps=False, taper_to_tip=False,
    seg_materials=None
):
    uv_lay = bm.loops.layers.uv.verify()
    sides = max(3, int(sides))
    work_pts = list(pts)
    work_rads = list(radii_xz)

    if dome_caps and len(work_pts) >= 2 and not taper_to_tip:
        d0 = (work_pts[0] - work_pts[1]).normalized()
        ext0 = min(work_rads[0]) * 0.34
        if cap_start and ext0 > 1e-3:
            work_pts.insert(0, work_pts[0] + d0 * ext0)
            work_rads.insert(0, (work_rads[0][0] * 0.48, work_rads[0][1] * 0.48))
        d1 = (work_pts[-1] - work_pts[-2]).normalized()
        ext1 = min(work_rads[-1]) * 0.34
        if cap_end and ext1 > 1e-3:
            work_pts.append(work_pts[-1] + d1 * ext1)
            work_rads.append((work_rads[-1][0] * 0.48, work_rads[-1][1] * 0.48))

    tangents, normals, binormals = parallel_frames(work_pts)
    n_pts = len(work_pts)
    n_ring_pts = (n_pts - 1) if taper_to_tip else n_pts
    rings = []

    for i in range(n_ring_pts):
        p = work_pts[i]
        v_c = i / max(1, n_pts - 1)
        rx, rz = work_rads[i]
        B, N = binormals[i], normals[i]
        ring = []
        for j in range(sides):
            th = (2.0 * math.pi * j) / sides
            ct, st = math.cos(th), math.sin(th)
            if squareness > 0.0 and sides >= 4:
                pe = 1.0 - 0.56 * squareness
                ct = math.copysign(abs(ct) ** pe, ct)
                st = math.copysign(abs(st) ** pe, st)
            disp = 1.0
            if rib_amp > 0.0:
                disp += rib_amp * math.sin(v_c * math.pi * rib_freq)
            if boil_amp > 0.0:
                disp += boil_amp * fbm3(p.x * 3.2 + ct, p.y * 3.2, p.z * 3.2 + st, octaves=2)
            ring.append(bm.verts.new(p + B * (rx * disp * ct) + N * (rz * disp * st)))
        rings.append(ring)

    for i in range(len(rings) - 1):
        v0, v1 = i / max(1, n_pts - 1), (i + 1) / max(1, n_pts - 1)
        m_use = seg_materials[i] if (seg_materials and i < len(seg_materials)) else mat_idx
        for j in range(sides):
            jn = (j + 1) % sides
            u0, u1 = j / sides, (j + 1) / sides
            try:
                f = bm.faces.new((rings[i][j], rings[i + 1][j], rings[i + 1][jn], rings[i][jn]))
                f.material_index = m_use; f.smooth = smooth
                for lp, uv in zip(f.loops, ((u0, v0), (u0, v1), (u1, v1), (u1, v0))):
                    lp[uv_lay].uv = uv
            except ValueError:
                pass

    if cap_start and rings:
        try:
            f = bm.faces.new(list(reversed(rings[0])))
            f.material_index = seg_materials[0] if seg_materials else mat_idx
            f.smooth = dome_caps
        except ValueError:
            pass

    if taper_to_tip and rings:
        tip_v = bm.verts.new(work_pts[-1])
        last_r = rings[-1]
        v0 = (n_pts - 2) / max(1, n_pts - 1)
        for j in range(sides):
            jn = (j + 1) % sides
            try:
                f = bm.faces.new((last_r[j], tip_v, last_r[jn]))
                f.material_index = mat_idx; f.smooth = smooth
                for lp, uv in zip(f.loops, ((j / sides, v0), ((j + 0.5) / sides, 1.0), ((j + 1) / sides, v0))):
                    lp[uv_lay].uv = uv
            except ValueError:
                pass
    elif cap_end and rings:
        try:
            f = bm.faces.new(rings[-1])
            f.material_index = seg_materials[-1] if seg_materials else mat_idx
            f.smooth = dome_caps
        except ValueError:
            pass

def add_organ_ellipsoid(
    bm, center, rx, ry, rz, up_dir=Vector((0, 0, 1)),
    rings_n=6, segs=12, mat_idx=MAT_ACID_GLAND, boil_amp=0.08, facet_amp=0.0, smooth=True
):
    """Membangun kelenjar organik utuh maupun kristal inti reaktor berfaset."""
    uv_lay = bm.loops.layers.uv.verify()
    z_ax = up_dir.normalized()
    x_ax, y_ax = safe_ortho(z_ax)

    bot_v = bm.verts.new(center - z_ax * rz)
    lat_rings = []
    for r_i in range(1, rings_n):
        v_t = r_i / float(rings_n)
        phi = -0.5 * math.pi + v_t * math.pi
        cp, sp = math.cos(phi), math.sin(phi)
        ring = []
        for j in range(segs):
            th = (2.0 * math.pi * j) / segs
            ct, st = math.cos(th), math.sin(th)
            off = x_ax * (rx * cp * ct) + y_ax * (ry * cp * st) + z_ax * (rz * sp)
            disp = 1.0
            if boil_amp > 0.0:
                disp += boil_amp * fbm3((center.x + off.x) * 3.4, (center.y + off.y) * 3.4, (center.z + off.z) * 3.4, 2)
            if facet_amp > 0.0:
                disp += facet_amp * (1.0 if ((r_i + j) % 2 == 0) else -0.8)
            ring.append(bm.verts.new(center + off * disp))
        lat_rings.append(ring)
    top_v = bm.verts.new(center + z_ax * rz)

    for j in range(segs):
        jn = (j + 1) % segs
        try:
            f = bm.faces.new((bot_v, lat_rings[0][jn], lat_rings[0][j]))
            f.material_index = mat_idx; f.smooth = smooth
            for lp, uv in zip(f.loops, (((j + 0.5) / segs, 0.0), ((j + 1) / segs, 0.12), (j / segs, 0.12))):
                lp[uv_lay].uv = uv
        except ValueError:
            pass
    for r_i in range(len(lat_rings) - 1):
        v0, v1 = (r_i + 1) / rings_n, (r_i + 2) / rings_n
        for j in range(segs):
            jn = (j + 1) % segs
            try:
                f = bm.faces.new((lat_rings[r_i][j], lat_rings[r_i][jn], lat_rings[r_i + 1][jn], lat_rings[r_i + 1][j]))
                f.material_index = mat_idx; f.smooth = smooth
                for lp, uv in zip(f.loops, ((j / segs, v0), ((j + 1) / segs, v0), ((j + 1) / segs, v1), (j / segs, v1))):
                    lp[uv_lay].uv = uv
            except ValueError:
                pass
    for j in range(segs):
        jn = (j + 1) % segs
        try:
            f = bm.faces.new((lat_rings[-1][j], lat_rings[-1][jn], top_v))
            f.material_index = mat_idx; f.smooth = smooth
            for lp, uv in zip(f.loops, ((j / segs, 0.88), ((j + 1) / segs, 0.88), ((j + 0.5) / segs, 1.0))):
                lp[uv_lay].uv = uv
        except ValueError:
            pass

def add_crisp_box(bm, center, forward, up_hint, sx, sy, sz, mat_idx=MAT_DARK_ALLOY, skip_bottom=False, top_mat=None):
    uv_lay = bm.loops.layers.uv.verify()
    y_ax = forward.normalized()
    x_ax = y_ax.cross(up_hint)
    if x_ax.length < 1e-6:
        x_ax, _ = safe_ortho(y_ax)
    else:
        x_ax.normalize()
    z_ax = x_ax.cross(y_ax).normalized()
    hx, hy, hz = sx * 0.5, sy * 0.5, sz * 0.5

    vs = [
        bm.verts.new(center - x_ax * hx - y_ax * hy - z_ax * hz),
        bm.verts.new(center + x_ax * hx - y_ax * hy - z_ax * hz),
        bm.verts.new(center + x_ax * hx + y_ax * hy - z_ax * hz),
        bm.verts.new(center - x_ax * hx + y_ax * hy - z_ax * hz),
        bm.verts.new(center - x_ax * hx - y_ax * hy + z_ax * hz),
        bm.verts.new(center + x_ax * hx - y_ax * hy + z_ax * hz),
        bm.verts.new(center + x_ax * hx + y_ax * hy + z_ax * hz),
        bm.verts.new(center - x_ax * hx + y_ax * hy + z_ax * hz),
    ]
    quads = [
        ((vs[4], vs[5], vs[6], vs[7]), top_mat if top_mat is not None else mat_idx),
        ((vs[0], vs[1], vs[5], vs[4]), mat_idx),
        ((vs[1], vs[2], vs[6], vs[5]), mat_idx),
        ((vs[2], vs[3], vs[7], vs[6]), mat_idx),
        ((vs[3], vs[0], vs[4], vs[7]), mat_idx),
    ]
    if not skip_bottom:
        quads.append(((vs[3], vs[2], vs[1], vs[0]), mat_idx))
    q_uvs = ((0.08, 0.08), (0.92, 0.08), (0.92, 0.92), (0.08, 0.92))
    for q, m_i in quads:
        try:
            f = bm.faces.new(q); f.material_index = m_i; f.smooth = False
            for lp, uv in zip(f.loops, q_uvs):
                lp[uv_lay].uv = uv
        except ValueError:
            pass

def add_octagonal_flange_cap(bm, center, axis, radius, height, mat_main=MAT_DARK_ALLOY, mat_bolt=MAT_BRUSHED_STEEL):
    ax = axis.normalized()
    u_ax, v_ax = safe_ortho(ax)
    hh = height * 0.5
    pts = [center - ax * hh, center + ax * (hh * 0.65), center + ax * hh]
    rads = [(radius * 1.04, radius * 1.04), (radius, radius), (radius * 0.78, radius * 0.78)]
    add_lofted_tube(bm, pts, rads, mat_idx=mat_main, sides=8, smooth=False)
    if CFG.get('bolt_details', True):
        b_sz = max(0.024, radius * 0.14)
        for k in range(8):
            ang = (2.0 * math.pi * k) / 8.0 + (math.pi / 8.0)
            bp = center + (u_ax * math.cos(ang) + v_ax * math.sin(ang)) * (radius * 0.84) + ax * (hh * 0.85)
            add_crisp_box(bm, bp, u_ax, ax, b_sz, b_sz, 0.025, mat_bolt, skip_bottom=True)

def add_keeled_osteoderm(bm, center, forward, normal, width, length, height, mat_base=MAT_DARK_ALLOY, mat_keel=MAT_IVORY_BONE):
    uv_lay = bm.loops.layers.uv.verify()
    y_ax = forward.normalized()
    z_ax = normal.normalized()
    x_ax = y_ax.cross(z_ax)
    if x_ax.length < 1e-6:
        x_ax, _ = safe_ortho(y_ax)
    else:
        x_ax.normalize()
    z_ax = x_ax.cross(y_ax).normalized()

    hw, hl = width * 0.5, length * 0.5
    sink = -z_ax * (height * 0.20)
    bf  = bm.verts.new(center + y_ax * hl + sink)
    bfr = bm.verts.new(center + x_ax * hw + y_ax * (hl * 0.4) + sink)
    brr = bm.verts.new(center + x_ax * (hw * 0.9) - y_ax * (hl * 0.45) + sink)
    br  = bm.verts.new(center - y_ax * hl + sink)
    brl = bm.verts.new(center - x_ax * (hw * 0.9) - y_ax * (hl * 0.45) + sink)
    bfl = bm.verts.new(center - x_ax * hw + y_ax * (hl * 0.4) + sink)

    kf = bm.verts.new(center + y_ax * (hl * 0.42) + z_ax * (height * 0.62))
    kp = bm.verts.new(center - y_ax * (hl * 0.12) + z_ax * height)
    kr = bm.verts.new(center - y_ax * (hl * 0.66) + z_ax * (height * 0.52))

    specs = [
        ((bf, bfr, kf),       mat_base, ((0.5, 0.95), (0.95, 0.7), (0.5, 0.65))),
        ((bfr, brr, kp, kf),  mat_keel, ((0.95, 0.7), (0.9, 0.3), (0.5, 0.45), (0.5, 0.65))),
        ((brr, br, kr, kp),   mat_keel, ((0.9, 0.3), (0.5, 0.05), (0.5, 0.2), (0.5, 0.45))),
        ((br, brl, kp, kr),   mat_keel, ((0.5, 0.05), (0.1, 0.3), (0.5, 0.45), (0.5, 0.2))),
        ((brl, bfl, kf, kp),  mat_keel, ((0.1, 0.3), (0.05, 0.7), (0.5, 0.65), (0.5, 0.45))),
        ((bfl, bf, kf),       mat_base, ((0.05, 0.7), (0.5, 0.95), (0.5, 0.65))),
    ]
    for vs, m_i, uvs in specs:
        try:
            f = bm.faces.new(vs); f.material_index = m_i; f.smooth = False
            for lp, uv in zip(f.loops, uvs):
                lp[uv_lay].uv = uv
        except ValueError:
            pass


# ==============================================================================
# UV SUB-TILE MAPPER, VERTEX COLOR BAKER & CENTERED PART FINALIZER
# ==============================================================================
def _tri_wave01(val):
    m = val % 2.0
    return (2.0 - m) if m > 1.0 else m

def remap_bmesh_uvs_to_carve_drops(bm):
    uv_lay = bm.loops.layers.uv.verify()
    for f in bm.faces:
        u0, u1, v0, v1 = CARVE_DROPS_UV_TILES.get(f.material_index, CARVE_DROPS_UV_TILES[MAT_DARK_ALLOY])
        us = [lp[uv_lay].uv[0] for lp in f.loops]
        vs = [lp[uv_lay].uv[1] for lp in f.loops]
        if (max(us) - min(us) if us else 0.0) < 1e-4 and (max(vs) - min(vs) if vs else 0.0) < 1e-4:
            nx, ny, nz = abs(f.normal.x), abs(f.normal.y), abs(f.normal.z)
            for lp in f.loops:
                co = lp.vert.co
                if nz >= nx and nz >= ny:
                    ru, rv = co.x * 1.1, co.y * 1.1
                elif nx >= ny and nx >= nz:
                    ru, rv = co.y * 1.1, co.z * 1.1
                else:
                    ru, rv = co.x * 1.1, co.z * 1.1
                lp[uv_lay].uv = (u0 + _tri_wave01(ru) * (u1 - u0), v0 + _tri_wave01(rv) * (v1 - v0))
        else:
            for lp in f.loops:
                raw_u, raw_v = lp[uv_lay].uv[0], lp[uv_lay].uv[1]
                tu = raw_u if (0.0 <= raw_u <= 1.0) else _tri_wave01(raw_u)
                tv = raw_v if (0.0 <= raw_v <= 1.0) else _tri_wave01(raw_v)
                lp[uv_lay].uv = (u0 + tu * (u1 - u0), v0 + tv * (v1 - v0))

def center_and_scale_bmesh(bm, scale_mul=1.0):
    """Memastikan AABB mesh tepat berpusat di (0, 0, 0) agar Pivot MeshPart di Roblox 100% stabil!"""
    if not bm.verts:
        return
    xs = [v.co.x for v in bm.verts]
    ys = [v.co.y for v in bm.verts]
    zs = [v.co.z for v in bm.verts]
    center = Vector((0.5 * (min(xs) + max(xs)), 0.5 * (min(ys) + max(ys)), 0.5 * (min(zs) + max(zs))))
    for v in bm.verts:
        v.co = (v.co - center) * scale_mul

def bake_roblox_vertex_colors(me):
    if not BAKE_VERTEX_COLORS or len(me.polygons) == 0:
        return
    try:
        ca = me.color_attributes.new(name="Col", type='BYTE_COLOR', domain='CORNER')
        verts = me.vertices
        for poly in me.polygons:
            m_idx = poly.material_index
            (br, bg, bb, ba), _, _ = MAT_VIEWPORT_PROPS.get(m_idx, ((0.5, 0.5, 0.5, 1.0), 0.0, 0.5))
            is_glow = m_idx in (MAT_ACID_GLAND, MAT_CYAN_SINEW, MAT_AMBER_CORE)
            for l_idx in poly.loop_indices:
                v = verts[me.loops[l_idx].vertex_index]
                if is_glow:
                    pulse = 0.88 + 0.12 * noise3(v.co.x * 4.5, v.co.y * 4.5, v.co.z * 4.5)
                    ca.data[l_idx].color = (min(1.0, br * pulse), min(1.0, bg * pulse), min(1.0, bb * pulse), ba)
                else:
                    grime = fbm3(v.co.x * 3.5, v.co.y * 3.5, v.co.z * 3.5, octaves=2)
                    ao = max(0.56, min(1.16, 0.90 + 0.15 * v.normal.z + 0.16 * grime))
                    blood = 0.075 if (m_idx in (MAT_IVORY_BONE, MAT_DARK_ALLOY, MAT_BRUSHED_STEEL) and grime < -0.10) else 0.0
                    ca.data[l_idx].color = (min(1.0, br * ao + blood), min(1.0, bg * ao * (0.78 if blood > 0 else 1.0)), min(1.0, bb * ao * (0.78 if blood > 0 else 1.0)), ba)
    except Exception:
        pass

def finalize_drop_object(name, bm, collection, materials, showcase_x=0.0, out_list=None):
    center_and_scale_bmesh(bm, DROP_SCALE_MULTIPLIER)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    remap_bmesh_uvs_to_carve_drops(bm)

    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for m in materials:
        me.materials.append(m)
    bake_roblox_vertex_colors(me)

    obj = bpy.data.objects.new(name, me)
    if SHOWCASE_LINEUP_IN_VIEWPORT:
        obj.location = Vector((showcase_x * DROP_SCALE_MULTIPLIER, 0.0, 0.0))
    collection.objects.link(obj)
    if out_list is not None:
        out_list.append(obj)
    return obj


# ==============================================================================
# 1. VocalSac_T1 — RUKOLURKER CLEAN-TEAR ACOUSTIC VOCAL POUCH TROPHY
# ==============================================================================
def build_vocal_sac_t1(col, mats, out_list, showcase_x=-3.3):
    bm = bmesh.new()

    # 1. Main Translucent Moss-Green Acoustic Resonance Bladder + Twin Siamang Cheek Lobes
    add_organ_ellipsoid(bm, Vector((0.0, 0.0, -0.14)), rx=0.44, ry=0.40, rz=0.48,
                        rings_n=CFG['sac_rings'], segs=CFG['sac_segs'],
                        mat_idx=MAT_ACID_GLAND, boil_amp=0.08)
    for s in (-1.0, 1.0):
        add_organ_ellipsoid(bm, Vector((0.28 * s, 0.06, -0.08)), rx=0.25, ry=0.26, rz=0.30,
                            up_dir=Vector((0.35 * s, 0.1, 0.93)),
                            rings_n=max(4, CFG['sac_rings'] - 1), segs=max(8, CFG['sac_segs'] - 2),
                            mat_idx=MAT_ACID_GLAND, boil_amp=0.07)

    # 2. Severed Tracheal Neck & 3 Calcified Ivory Larynx Cartilage Rings (Clean-Tear Cut!)
    neck_pts = [Vector((0.0, -0.02, 0.24)), Vector((0.0, -0.03, 0.44)), Vector((0.0, -0.04, 0.62))]
    add_lofted_tube(bm, neck_pts, [(0.24, 0.22), (0.20, 0.19), (0.22, 0.20)],
                    mat_idx=MAT_CRIMSON_FLESH, sides=10, smooth=True)
    # Recessed dark crimson severed tracheal lumen at top cut
    add_organ_ellipsoid(bm, Vector((0.0, -0.04, 0.61)), rx=0.15, ry=0.14, rz=0.04,
                        rings_n=3, segs=8, mat_idx=MAT_CRIMSON_FLESH, boil_amp=0.0)

    for zr in (0.34, 0.46, 0.57):
        ring_arch = [
            Vector((-0.21,  0.10, zr)),
            Vector((-0.24, -0.06, zr)),
            Vector(( 0.00, -0.23, zr)),
            Vector(( 0.24, -0.06, zr)),
            Vector(( 0.21,  0.10, zr)),
        ]
        add_lofted_tube(bm, ring_arch, [(0.036, 0.028)] * 5,
                        mat_idx=MAT_IVORY_BONE, sides=5, dome_caps=True, smooth=True)

    # 3. Weathered Copper-Bronze Surgical Resonator Collar + Surgical Staples + Brass Tag "RL-04"
    add_lofted_tube(bm, [Vector((0.0, -0.02, 0.20)), Vector((0.0, -0.02, 0.30))],
                    [(0.30, 0.28), (0.28, 0.26)], mat_idx=MAT_COPPER_RUST,
                    sides=10, squareness=0.25, smooth=False)
    add_crisp_box(bm, Vector((0.0, 0.28, 0.25)), Vector((1, 0, 0)), Vector((0, 1, 0)),
                  0.14, 0.22, 0.10, MAT_DARK_ALLOY)
    # Hanging Brass Specimen Tag
    add_crisp_box(bm, Vector((0.25, 0.22, 0.16)), Vector((0.6, -0.8, 0)), Vector((0.7, 0.6, 0.3)),
                  0.024, 0.18, 0.11, MAT_BRASS_GOLD)

    # 4 Surgical Steel Staples along Clean-Tear Seam
    for st_i in range(4):
        ang = -0.9 + st_i * 0.6
        sp = Vector((0.28 * math.sin(ang), 0.26 * math.cos(ang), 0.19))
        add_crisp_box(bm, sp, Vector((math.cos(ang), -math.sin(ang), 0.2)),
                      Vector((math.sin(ang), math.cos(ang), 0.0)),
                      0.020, 0.075, 0.024, MAT_BRUSHED_STEEL)

    # 4. Raised Pulsing Arterial Veins & Twin Glowing Cyan Acoustic Nerve Cords!
    for v_i in range(6):
        ang = (2.0 * math.pi * v_i) / 6.0 + 0.3
        ca, sa = math.cos(ang), math.sin(ang)
        is_nerve = (v_i in (1, 4))
        v_pts = catmull_rom_chain([
            Vector((0.22 * ca, 0.20 * sa,  0.22)),
            Vector((0.46 * ca, 0.42 * sa, -0.06)),
            Vector((0.38 * ca, 0.35 * sa, -0.38)),
            Vector((0.10 * ca, 0.10 * sa, -0.59)),
        ], subdivisions=CFG['vein_sub'])
        r_v = 0.022 if is_nerve else 0.026
        add_lofted_tube(bm, v_pts, [(r_v * (1.0 - 0.35 * (k / len(v_pts))), r_v * (1.0 - 0.35 * (k / len(v_pts))))
                                    for k in range(len(v_pts))],
                        mat_idx=(MAT_CYAN_SINEW if is_nerve else MAT_CRIMSON_FLESH),
                        sides=CFG['tube_sides'], dome_caps=True, smooth=True)

    # V2.0 Bio-Horror Upgrade: Jagged Splintered Tracheal Bone Shards, Torn Flesh Flap & Severed Nerve Roots!
    for sp_s in (-1.0, 1.0):
        add_lofted_tube(
            bm,
            [Vector((0.14 * sp_s, -0.06, 0.56)), Vector((0.22 * sp_s, -0.10, 0.72)), Vector((0.18 * sp_s, -0.14, 0.84))],
            [(0.048, 0.036), (0.032, 0.024), (0.005, 0.005)],
            mat_idx=MAT_IVORY_BONE, sides=4, taper_to_tip=True, smooth=False
        )
        nrv_pts = catmull_rom_chain([
            Vector((0.16 * sp_s, 0.06, 0.58)),
            Vector((0.32 * sp_s, 0.16, 0.68)),
            Vector((0.40 * sp_s, 0.22, 0.56)),
        ], subdivisions=2)
        add_lofted_tube(bm, nrv_pts, [(0.020, 0.020)] * (len(nrv_pts) - 1) + [(0.004, 0.004)],
                        mat_idx=MAT_CYAN_SINEW, sides=4, taper_to_tip=True, smooth=True)

    return finalize_drop_object("VocalSac_T1", bm, col, mats, showcase_x=showcase_x, out_list=out_list)


# ==============================================================================
# 2. CrawlerBileGland_T2 — CILIWUNGCRAWLER CORROSIVE BILE GLAND & VALVE TROPHY
# ==============================================================================
def build_crawler_bile_gland_t2(col, mats, out_list, showcase_x=-1.1):
    bm = bmesh.new()

    # 1. Heavy Asymmetric Corrosive Bile Reservoir + Pressurized Acid Pustules
    add_organ_ellipsoid(bm, Vector((-0.03, 0.0, -0.16)), rx=0.46, ry=0.42, rz=0.50,
                        up_dir=Vector((-0.12, 0.0, 0.99)),
                        rings_n=CFG['sac_rings'], segs=CFG['sac_segs'],
                        mat_idx=MAT_ACID_GLAND, boil_amp=0.09)
    pustules = [
        (Vector(( 0.32,  0.14, -0.10)), 0.24, 0.22, 0.28),
        (Vector((-0.34, -0.12, -0.22)), 0.22, 0.20, 0.25),
        (Vector(( 0.14, -0.32, -0.26)), 0.20, 0.18, 0.22),
        (Vector((-0.16,  0.30, -0.04)), 0.18, 0.18, 0.20),
    ]
    for pc, rx, ry, rz in pustules:
        add_organ_ellipsoid(bm, pc, rx, ry, rz, rings_n=4, segs=8, mat_idx=MAT_ACID_GLAND, boil_amp=0.08)

    # 2. Twin Severed Muscular Bile Sphincter Ducts + Octagonal Heavy-Alloy Containment Cap!
    for s in (-1.0, 1.0):
        d_pts = [Vector((0.14 * s, 0.0, 0.22)), Vector((0.10 * s, 0.0, 0.44))]
        add_lofted_tube(bm, d_pts, [(0.14, 0.13), (0.11, 0.11)],
                        mat_idx=MAT_CRIMSON_FLESH, sides=7, smooth=True)

    # Heavy-Alloy Octagonal Top Containment Cap + Copper-Bronze Pipe Collar
    add_lofted_tube(bm, [Vector((0.0, 0.0, 0.26)), Vector((0.0, 0.0, 0.38))],
                    [(0.34, 0.32), (0.33, 0.31)], mat_idx=MAT_COPPER_RUST, sides=8, smooth=False)
    add_octagonal_flange_cap(bm, Vector((0.0, 0.0, 0.46)), Vector((0, 0, 1)),
                             radius=0.32, height=0.14, mat_main=MAT_DARK_ALLOY, mat_bolt=MAT_BRUSHED_STEEL)

    # Side-Mounted Brass Pressure-Bleed Valve Wheel + Glowing Amber Thermal Gauge Bead!
    v_stem_a = Vector((0.28, 0.08, 0.34))
    v_stem_b = Vector((0.46, 0.12, 0.38))
    add_lofted_tube(bm, [v_stem_a, v_stem_b], [(0.055, 0.055), (0.045, 0.045)],
                    mat_idx=MAT_BRUSHED_STEEL, sides=6, smooth=False)
    add_octagonal_flange_cap(bm, v_stem_b, v_stem_b - v_stem_a,
                             radius=0.14, height=0.045, mat_main=MAT_BRASS_GOLD, mat_bolt=MAT_DARK_ALLOY)
    add_organ_ellipsoid(bm, Vector((0.0, 0.33, 0.33)), rx=0.065, ry=0.045, rz=0.065,
                        rings_n=4, segs=7, mat_idx=MAT_AMBER_CORE, boil_amp=0.0)

    # Hazard-Gold Warning Clamp Band around Upper Gland Waist
    add_crisp_box(bm, Vector((-0.31, 0.14, 0.22)), Vector((0.4, 0.9, 0)), Vector((-0.85, 0.4, 0.3)),
                  0.10, 0.26, 0.045, MAT_BRASS_GOLD, top_mat=MAT_DARK_ALLOY)

    # 3. 3 Attached Crocodilian Keeled Osteoderm Scale Flaps on Lower/Posterior Rind!
    scutes = [
        (Vector(( 0.00, -0.41, -0.06)), Vector((0, 0, 1)),  Vector(( 0.0, -0.96,  0.25))),
        (Vector(( 0.34, -0.26, -0.36)), Vector((0, 0, 1)),  Vector(( 0.72, -0.52, -0.45))),
        (Vector((-0.34, -0.24, -0.38)), Vector((0, 0, 1)),  Vector((-0.72, -0.50, -0.48))),
    ]
    for sc_p, sc_f, sc_n in scutes:
        add_keeled_osteoderm(bm, sc_p, sc_f, sc_n, width=0.22, length=0.32, height=0.11,
                             mat_base=MAT_DARK_ALLOY, mat_keel=MAT_IVORY_BONE)

    # 4. 5 Ribbed Vascular Bile Ducts hugging the sac
    for k in range(5):
        ang = -0.8 + k * 0.65
        ca, sa = math.cos(ang), math.sin(ang)
        d_pts = catmull_rom_chain([
            Vector((0.26 * ca, 0.26 * sa,  0.24)),
            Vector((0.49 * ca, 0.46 * sa, -0.08)),
            Vector((0.38 * ca, 0.36 * sa, -0.44)),
            Vector((0.08 * ca, 0.08 * sa, -0.64)),
        ], subdivisions=CFG['vein_sub'])
        add_lofted_tube(bm, d_pts, [(0.028, 0.028) for _ in d_pts],
                        mat_idx=MAT_CRIMSON_FLESH, sides=CFG['tube_sides'],
                        rib_amp=0.14, rib_freq=10.0, dome_caps=True, smooth=True)

    # V2.0 Bio-Horror Upgrade: Strangling Rusted Barbed-Wire Ring, Surgical Transfixion Pin & Severed Cervical Bone Shard!
    wire_ring = [
        Vector((-0.44,  0.00, -0.02)),
        Vector(( 0.00,  0.42, -0.06)),
        Vector(( 0.44,  0.00, -0.02)),
        Vector(( 0.00, -0.42,  0.02)),
        Vector((-0.44,  0.00, -0.02)),
    ]
    add_lofted_tube(bm, wire_ring, [(0.032, 0.026)] * 5, mat_idx=MAT_COPPER_RUST, sides=4, smooth=False)

    p_in, p_out = Vector((-0.52, -0.18, -0.14)), Vector((0.52, 0.22, 0.04))
    add_lofted_tube(bm, [p_in, p_out], [(0.022, 0.022), (0.018, 0.018)], mat_idx=MAT_BRUSHED_STEEL, sides=5, smooth=False)
    for w_t in (0.14, 0.86):
        wp = p_in.lerp(p_out, w_t)
        add_organ_ellipsoid(bm, wp, rx=0.055, ry=0.055, rz=0.045, rings_n=3, segs=6, mat_idx=MAT_CRIMSON_FLESH, boil_amp=0.0)

    add_organ_ellipsoid(bm, Vector((-0.14, -0.16, 0.46)), rx=0.22, ry=0.18, rz=0.12,
                        rings_n=4, segs=7, mat_idx=MAT_CRIMSON_FLESH, boil_amp=0.12)
    add_lofted_tube(
        bm,
        [Vector((-0.14, -0.18, 0.48)), Vector((-0.24, -0.26, 0.68)), Vector((-0.20, -0.32, 0.82))],
        [(0.085, 0.068), (0.056, 0.045), (0.006, 0.006)],
        mat_idx=MAT_IVORY_BONE, sides=4, squareness=0.35, taper_to_tip=True, smooth=False
    )

    return finalize_drop_object("CrawlerBileGland_T2", bm, col, mats, showcase_x=showcase_x, out_list=out_list)


# ==============================================================================
# 3. StalkerSinew_T1 — WENDIGO / STALKERHOUND BRAIDED BIO-SINEW & PISTON TROPHY
# ==============================================================================
def build_stalker_sinew_t1(col, mats, out_list, showcase_x=1.1):
    bm = bmesh.new()

    p_bot = Vector((-0.08, -0.56, -0.46))
    p_top = Vector(( 0.08,  0.56,  0.46))
    axis = (p_top - p_bot).normalized()
    u_ax, v_ax = safe_ortho(axis)

    # 1. Triple Helical Braided Bioluminescent Cyan-Teal Bio-Sinew Tendon Cords!
    n_steps = 11
    for strand_i in range(3):
        phase = (2.0 * math.pi * strand_i) / 3.0
        s_pts = []
        s_rads = []
        for k in range(n_steps):
            t = k / (n_steps - 1)
            twist = phase + t * math.pi * 2.2
            rad_orbit = 0.078 * math.sin(math.pi * (0.12 + 0.76 * t))
            pt = p_bot.lerp(p_top, t) + (u_ax * math.cos(twist) + v_ax * math.sin(twist)) * rad_orbit
            r_c = 0.068 * (0.78 + 0.34 * math.sin(math.pi * t))
            s_pts.append(pt)
            s_rads.append((r_c, r_c * 0.90))
        add_lofted_tube(bm, s_pts, s_rads, mat_idx=MAT_CYAN_SINEW,
                        sides=CFG['tube_sides'], rib_amp=0.08, rib_freq=12.0, dome_caps=True, smooth=True)

    # 2. Twin Raw Torn Crimson Striated Muscle Bellies flanking the Cyan Sinew Core
    for s in (-1.0, 1.0):
        m_pts = catmull_rom_chain([
            p_bot.lerp(p_top, 0.14) + u_ax * (0.07 * s),
            p_bot.lerp(p_top, 0.50) + u_ax * (0.17 * s) + v_ax * (0.04 * s),
            p_bot.lerp(p_top, 0.86) + u_ax * (0.07 * s),
        ], subdivisions=2)
        m_rads = [(0.04, 0.04)] + [(0.085, 0.072)] * (len(m_pts) - 2) + [(0.04, 0.04)]
        add_lofted_tube(bm, m_pts, m_rads, mat_idx=MAT_CRIMSON_FLESH,
                        sides=CFG['tube_sides'], dome_caps=True, smooth=True)

    # 3. Upper & Lower Forged Dark-Alloy Clevis Brackets + Jagged Severed Wendigo Bone Anchors!
    for end_pt, dir_sign in ((p_top, 1.0), (p_bot, -1.0)):
        add_crisp_box(bm, end_pt, axis, u_ax, 0.30, 0.20, 0.24, MAT_DARK_ALLOY)
        # Brushed Steel Clevis Hinge Pin
        add_lofted_tube(bm, [end_pt - u_ax * 0.18, end_pt + u_ax * 0.18],
                        [(0.045, 0.045), (0.045, 0.045)], mat_idx=MAT_BRUSHED_STEEL, sides=6, smooth=False)
        # Jagged Severed Wendigo Calcaneus/Tibia Bone Splinter jutting past the clevis!
        b_tip = end_pt + axis * (0.28 * dir_sign) + v_ax * (0.07 * dir_sign)
        add_lofted_tube(bm, [end_pt + axis * (0.06 * dir_sign), end_pt.lerp(b_tip, 0.55), b_tip],
                        [(0.11, 0.09), (0.075, 0.065), (0.01, 0.01)],
                        mat_idx=MAT_IVORY_BONE, sides=5, squareness=0.35, taper_to_tip=True, smooth=False)

    # 4. Snapped Parallel Hydraulic Micro-Piston Assembly + Frayed Copper/Cyan Nerve Splines
    pist_a = p_bot + v_ax * 0.16 + axis * 0.10
    pist_b = p_bot.lerp(p_top, 0.68) + v_ax * 0.21
    pist_mid = pist_a.lerp(pist_b, 0.58)
    add_lofted_tube(bm, [pist_a, pist_mid, pist_mid + axis * 0.03, pist_b],
                    [(0.056, 0.056), (0.056, 0.056), (0.032, 0.032), (0.030, 0.030)],
                    mat_idx=MAT_DARK_ALLOY, seg_materials=[MAT_DARK_ALLOY, MAT_COPPER_RUST, MAT_BRUSHED_STEEL],
                    sides=6, smooth=True)

    # Mid-span Brass Restraint Strap clamping piston to sinew bundle
    mid_clamp = p_bot.lerp(p_top, 0.45) + v_ax * 0.07
    add_crisp_box(bm, mid_clamp, axis, v_ax, 0.26, 0.10, 0.28, MAT_BRASS_GOLD, top_mat=MAT_DARK_ALLOY)

    for w_s in (-1.0, 1.0):
        w_pts = catmull_rom_chain([
            mid_clamp + u_ax * (0.10 * w_s),
            p_bot.lerp(p_top, 0.72) + u_ax * (0.22 * w_s) - v_ax * 0.08,
            p_bot.lerp(p_top, 0.92) + u_ax * (0.28 * w_s) - v_ax * 0.16,
        ], subdivisions=2)
        add_lofted_tube(bm, w_pts, [(0.018, 0.018)] * (len(w_pts) - 1) + [(0.005, 0.005)],
                        mat_idx=MAT_COPPER_RUST, sides=4, taper_to_tip=True, smooth=True)

    # V2.0 Bio-Horror Upgrade: Barbed Surgical Bone-Pin skewering the torn tendon & jagged bone spur!
    add_lofted_tube(bm, [p_bot.lerp(p_top, 0.28) - u_ax * 0.24, p_bot.lerp(p_top, 0.34) + u_ax * 0.26],
                    [(0.020, 0.020), (0.016, 0.016)], mat_idx=MAT_BRUSHED_STEEL, sides=5, smooth=False)
    return finalize_drop_object("StalkerSinew_T1", bm, col, mats, showcase_x=showcase_x, out_list=out_list)


# ==============================================================================
# 4. BehemothCoreShard_T2 — MECH TAURUS RUPTURED BIO-REACTOR CORE SHARD TROPHY
# ==============================================================================
def build_behemoth_core_shard_t2(col, mats, out_list, showcase_x=3.3):
    bm = bmesh.new()

    # 1. Jagged Multi-Faceted Corrupted Green Reactor Crystal/Organ Core + Blazing Amber Inner Fissure!
    core_up = Vector((0.18, -0.10, 0.98)).normalized()
    add_organ_ellipsoid(bm, Vector((0.02, 0.02, 0.06)), rx=0.38, ry=0.36, rz=0.58,
                        up_dir=core_up, rings_n=6, segs=10,
                        mat_idx=MAT_ACID_GLAND, boil_amp=0.04, facet_amp=0.11, smooth=False)

    # Superheated Amber-Ember Inner Plasma Fissure Nodes bursting through the ruptured front face!
    for ec, er in (
        (Vector(( 0.16,  0.22,  0.14)), 0.22),
        (Vector((-0.14,  0.24, -0.06)), 0.18),
        (Vector(( 0.05,  0.16,  0.36)), 0.16),
    ):
        add_organ_ellipsoid(bm, ec, rx=er, ry=er * 0.88, rz=er * 1.25,
                            up_dir=core_up, rings_n=4, segs=7,
                            mat_idx=MAT_AMBER_CORE, boil_amp=0.03, facet_amp=0.12, smooth=False)

    # Raw Mutated Biomechanical Tissue Roots fusing the crystal core into the metal housing
    add_organ_ellipsoid(bm, Vector((0.0, -0.04, -0.34)), rx=0.36, ry=0.34, rz=0.22,
                        rings_n=4, segs=9, mat_idx=MAT_CRIMSON_FLESH, boil_amp=0.10, smooth=True)

    # 2. Heavy Shattered Octagonal Dark-Alloy Reactor Base & Dorsal Casing Backplate
    add_octagonal_flange_cap(bm, Vector((0.0, -0.02, -0.48)), Vector((0, 0, -1)),
                             radius=0.46, height=0.18, mat_main=MAT_DARK_ALLOY, mat_bolt=MAT_BRUSHED_STEEL)

    # Curved Intact Back-Half Turbine Shroud (broken open in front to expose the glowing core!)
    for k_rib in range(4):
        zk = -0.32 + k_rib * 0.24
        rk = 0.50 - abs(k_rib - 1.5) * 0.04
        rib_arch = [
            Vector((-rk * 0.95,  0.12, zk)),
            Vector((-rk * 0.72, -0.36, zk)),
            Vector(( 0.00,      -0.52, zk)),
            Vector(( rk * 0.72, -0.36, zk)),
            Vector(( rk * 0.95,  0.12, zk)),
        ]
        m_rib = MAT_COPPER_RUST if (k_rib % 2 == 1) else MAT_DARK_ALLOY
        add_lofted_tube(bm, rib_arch, [(0.068, 0.052)] * 5,
                        mat_idx=m_rib, sides=4, squareness=0.68, smooth=False)

    # 3 Radial Dark-Alloy & Brass Reactor Cooling Fins on the intact posterior spine
    for f_ang in (-0.55, 0.0, 0.55):
        fx, fy = -math.sin(f_ang), -math.cos(f_ang)
        f_pos = Vector((fx * 0.50, fy * 0.50, 0.04))
        add_crisp_box(bm, f_pos, Vector((0, 0, 1)), Vector((fx, fy, 0)),
                      0.065, 0.76, 0.18, MAT_DARK_ALLOY, top_mat=MAT_BRASS_GOLD)

    # 3. Twin Severed Plasma Coolant Conduit Stubs with Brushed-Steel Flanges & Cyan Glow Bore!
    for s in (-1.0, 1.0):
        c_a = Vector((0.34 * s, -0.18, -0.26))
        c_b = Vector((0.58 * s, -0.08, -0.14))
        add_lofted_tube(bm, [c_a, c_b], [(0.095, 0.095), (0.088, 0.088)],
                        mat_idx=MAT_BRUSHED_STEEL, sides=7, smooth=True)
        add_organ_ellipsoid(bm, c_b, rx=0.062, ry=0.062, rz=0.035,
                            up_dir=(c_b - c_a), rings_n=3, segs=7, mat_idx=MAT_CYAN_SINEW, boil_amp=0.0)

    # V2.0 Bio-Horror Upgrade: Writhing Severed Crimson Meat-Tendrils & Jagged Bone-Shrapnel fused to the Reactor Core!
    for s_t in (-1.0, 1.0):
        td_pts = catmull_rom_chain([
            Vector((0.20 * s_t, 0.14, -0.24)),
            Vector((0.42 * s_t, 0.34, -0.10)),
            Vector((0.36 * s_t, 0.48,  0.12)),
        ], subdivisions=2)
        add_lofted_tube(bm, td_pts, [(0.048, 0.042)] + [(0.032, 0.028)] * (len(td_pts) - 2) + [(0.005, 0.005)],
                        mat_idx=MAT_CRIMSON_FLESH, sides=5, taper_to_tip=True, smooth=True)
    return finalize_drop_object("BehemothCoreShard_T2", bm, col, mats, showcase_x=showcase_x, out_list=out_list)



# ==============================================================================
# 5. ApexFurnaceCore_T3 — CINDERGOLIATH RING 3 VOLCANIC FURNACE HEART TROPHY
# ==============================================================================
def build_apex_furnace_core_t3(col, mats, out_list, showcase_x=5.5):
    bm = bmesh.new()

    # 1. Incandescent Molten Magma Core Heart (Amber-Gold Reactor Core + Pulsing Crimson Magma Veins)
    add_organ_ellipsoid(bm, Vector((0.0, 0.0, 0.04)), rx=0.46, ry=0.44, rz=0.56,
                        rings_n=CFG['sac_rings'], segs=CFG['sac_segs'],
                        mat_idx=MAT_AMBER_CORE, boil_amp=0.06, facet_amp=0.08, smooth=False)
    for z_bl in (-0.24, 0.06, 0.34):
        for s in (-1.0, 1.0):
            add_organ_ellipsoid(bm, Vector((0.36 * s, 0.22 * s, z_bl)), rx=0.16, ry=0.15, rz=0.18,
                                rings_n=4, segs=7, mat_idx=MAT_AMBER_CORE, boil_amp=0.05)

    # 2. Heavy Forged Dark-Alloy & Copper-Slag Furnace Rib Cage (4 Interlocking Containment Rings)
    for k_r, z_r in enumerate((-0.34, -0.10, 0.16, 0.40)):
        rad_r = 0.52 - abs(k_r - 1.5) * 0.05
        rib_arch = [
            Vector((-rad_r,  0.14, z_r)),
            Vector((-rad_r * 0.72, -0.44, z_r)),
            Vector(( 0.00,  -0.56, z_r)),
            Vector(( rad_r * 0.72, -0.44, z_r)),
            Vector(( rad_r,  0.14, z_r)),
        ]
        add_lofted_tube(bm, rib_arch, [(0.068, 0.054)] * 5,
                        mat_idx=(MAT_COPPER_RUST if k_r % 2 == 1 else MAT_DARK_ALLOY),
                        sides=5, squareness=0.65, smooth=False)

    # Top & Bottom Octagonal Heavy-Alloy Reactor End-Caps with 8 Steel Bolts
    add_octagonal_flange_cap(bm, Vector((0.0, 0.0, -0.54)), Vector((0, 0, -1)),
                             radius=0.48, height=0.18, mat_main=MAT_DARK_ALLOY, mat_bolt=MAT_BRUSHED_STEEL)
    add_octagonal_flange_cap(bm, Vector((0.0, 0.0,  0.60)), Vector((0, 0,  1)),
                             radius=0.40, height=0.16, mat_main=MAT_DARK_ALLOY, mat_bolt=MAT_BRASS_GOLD)

    # 3. Craggy Fractured Volcanic Basalt & Slag-Bone Shards fused around the Ruptured Furnace Shell!
    crags = [
        (Vector(( 0.50, -0.16,  0.02)), Vector((0, 0, 1)), Vector(( 0.92, -0.35,  0.12))),
        (Vector((-0.50, -0.16,  0.02)), Vector((0, 0, 1)), Vector((-0.92, -0.35,  0.12))),
        (Vector(( 0.00, -0.54,  0.04)), Vector((0, 0, 1)), Vector(( 0.00, -0.98,  0.15))),
        (Vector(( 0.32,  0.38, -0.32)), Vector((0, 0, 1)), Vector(( 0.65,  0.68, -0.34))),
    ]
    for cp, cf, cn in crags:
        add_keeled_osteoderm(bm, cp, cf, cn, width=0.28, length=0.48, height=0.18,
                             mat_base=MAT_DARK_ALLOY, mat_keel=MAT_COPPER_RUST)

    # Severed Scorched Gorilla Rib-Bone Splinters & Torn Crimson Tissue Roots
    for s in (-1.0, 1.0):
        b_pts = [Vector((0.28 * s, 0.10, 0.54)), Vector((0.46 * s, 0.18, 0.76)), Vector((0.40 * s, 0.24, 0.92))]
        add_lofted_tube(bm, b_pts, [(0.075, 0.058), (0.048, 0.038), (0.006, 0.006)],
                        mat_idx=MAT_IVORY_BONE, sides=4, squareness=0.35, taper_to_tip=True, smooth=False)
        v_pts = catmull_rom_chain([
            Vector((0.22 * s, 0.34,  0.36)),
            Vector((0.44 * s, 0.44,  0.04)),
            Vector((0.24 * s, 0.36, -0.34)),
        ], subdivisions=CFG['vein_sub'])
        add_lofted_tube(bm, v_pts, [(0.034, 0.034) for _ in v_pts],
                        mat_idx=MAT_CRIMSON_FLESH, sides=CFG['tube_sides'], rib_amp=0.14, dome_caps=True, smooth=True)

    return finalize_drop_object("ApexFurnaceCore_T3", bm, col, mats, showcase_x=showcase_x, out_list=out_list)


# ==============================================================================
# 6. VolcanicSlagBarrel_T3 — CINDERGOLIATH TIER 3 ARTISAN WEAPON BARREL TROPHY
# ==============================================================================
def build_volcanic_slag_barrel_t3(col, mats, out_list, showcase_x=7.7):
    bm = bmesh.new()

    p_breech = Vector((0.0, -0.74, -0.22))
    p_muzzle = Vector((0.0,  0.74,  0.22))
    ax = (p_muzzle - p_breech).normalized()
    u_ax, v_ax = safe_ortho(ax)

    # 1. Heavy Fluted Brushed-Steel & Dark-Alloy High-Caliber Barrel Core + Glowing Molten Rifling Bore!
    b_pts = [p_breech, p_breech.lerp(p_muzzle, 0.32), p_breech.lerp(p_muzzle, 0.78), p_muzzle]
    b_rads = [(0.22, 0.22), (0.18, 0.18), (0.16, 0.16), (0.20, 0.20)]
    add_lofted_tube(bm, b_pts, b_rads, mat_idx=MAT_DARK_ALLOY,
                    seg_materials=[MAT_DARK_ALLOY, MAT_BRUSHED_STEEL, MAT_DARK_ALLOY],
                    sides=8, squareness=0.28, smooth=False)

    # Incandescent Molten-Amber Bore Core glowing inside Muzzle & Breech + Vent Slots!
    inner_pts = [p_breech + ax * 0.04, p_muzzle - ax * 0.02]
    add_lofted_tube(bm, inner_pts, [(0.11, 0.11), (0.11, 0.11)],
                    mat_idx=MAT_AMBER_CORE, sides=7, smooth=True)

    # Slotted Heavy Muzzle Brake Crown + Octagonal Breech Locking Collar
    add_octagonal_flange_cap(bm, p_breech + ax * 0.08, -ax, radius=0.28, height=0.16,
                             mat_main=MAT_DARK_ALLOY, mat_bolt=MAT_BRASS_GOLD)
    add_octagonal_flange_cap(bm, p_muzzle - ax * 0.08, ax, radius=0.24, height=0.18,
                             mat_main=MAT_BRUSHED_STEEL, mat_bolt=MAT_DARK_ALLOY)

    # 2. Encrusted Volcanic Basalt & Weathered Slag-Copper Heat-Shroud fused asymmetrically onto the Barrel!
    for k_s in range(4):
        uk = 0.22 + k_s * 0.18
        ang = k_s * 1.65 + 0.4
        nrm = (u_ax * math.cos(ang) + v_ax * math.sin(ang)).normalized()
        c_pos = p_breech.lerp(p_muzzle, uk) + nrm * 0.19
        add_keeled_osteoderm(bm, c_pos, ax, nrm, width=0.24, length=0.38, height=0.14,
                             mat_base=MAT_COPPER_RUST, mat_keel=MAT_DARK_ALLOY)

    # 3. Under-Barrel Molten Gas-Block Cylinder + Brass Pressure Regulator & Scorched Bone Sight Fin!
    gas_a = p_breech.lerp(p_muzzle, 0.18) - v_ax * 0.22
    gas_b = p_breech.lerp(p_muzzle, 0.72) - v_ax * 0.22
    add_lofted_tube(bm, [gas_a, gas_b], [(0.078, 0.078), (0.068, 0.068)],
                    mat_idx=MAT_COPPER_RUST, sides=6, smooth=True)
    for clamp_t in (0.28, 0.64):
        cp = p_breech.lerp(p_muzzle, clamp_t) - v_ax * 0.10
        add_crisp_box(bm, cp, ax, v_ax, 0.26, 0.09, 0.34, MAT_BRASS_GOLD, top_mat=MAT_DARK_ALLOY)

    # Spiraling Molten-Crimson Magma Vein & Scorched Bone Dorsal Heat-Spike
    vein_pts = [
        p_breech.lerp(p_muzzle, 0.15) + u_ax * 0.18,
        p_breech.lerp(p_muzzle, 0.45) + v_ax * 0.20,
        p_breech.lerp(p_muzzle, 0.76) - u_ax * 0.18,
    ]
    add_lofted_tube(bm, catmull_rom_chain(vein_pts, subdivisions=2),
                    [(0.030, 0.030)] * 5, mat_idx=MAT_AMBER_CORE, sides=5, dome_caps=True, smooth=True)
    add_keeled_osteoderm(bm, p_breech.lerp(p_muzzle, 0.42) + v_ax * 0.22, ax, v_ax,
                         width=0.14, length=0.42, height=0.16, mat_base=MAT_DARK_ALLOY, mat_keel=MAT_IVORY_BONE)

    return finalize_drop_object("VolcanicSlagBarrel_T3", bm, col, mats, showcase_x=showcase_x, out_list=out_list)


# ==============================================================================
# INDIVIDUAL .GLB EXPORTER (DEAD-CENTERED AT 0,0,0 PER ITEM) & STUDIO LIGHTING
# ==============================================================================
def export_individual_carve_drop_glbs(created_objs):
    """Mengekspor setiap item carve drop menjadi file <NamaItem>.glb terpisah dengan pivot tepat di (0,0,0)."""
    import os
    if CUSTOM_GLB_OUT_DIR:
        out_dir = CUSTOM_GLB_OUT_DIR
    elif "__file__" in globals() and os.path.isfile(globals()["__file__"]):
        out_dir = os.path.dirname(os.path.abspath(globals()["__file__"]))
    elif bpy.data.filepath:
        out_dir = os.path.dirname(bpy.data.filepath)
    else:
        out_dir = os.path.join(os.path.expanduser("~"), "Desktop")
    os.makedirs(out_dir, exist_ok=True)

    if bpy.context.mode != 'OBJECT':
        try:
            bpy.ops.object.mode_set(mode='OBJECT')
        except Exception:
            pass

    scn = bpy.context.scene
    tmp_col = bpy.data.collections.new("_TMP_DROP_GLB")
    scn.collection.children.link(tmp_col)
    placeholder_mat = bpy.data.materials.new(name="MonsterCarveDrops_Slot")

    op = bpy.ops.export_scene.gltf
    valid_props = set(op.get_rna_type().properties.keys())

    try:
        for src in created_objs:
            clean_nm = src.name
            glb_path = os.path.join(out_dir, f"{clean_nm}.glb")
            src.name = f"_SRC_{clean_nm}"

            bpy.ops.object.select_all(action='DESELECT')
            dup = src.copy()
            dup.data = src.data.copy()
            dup.name = clean_nm
            dup.location = Vector((0.0, 0.0, 0.0))  # Reset showcase offset so Roblox origin is (0,0,0)!
            if len(dup.data.uv_layers) > 0:
                dup.data.uv_layers[0].name = "UVMap"
            dup.data.materials.clear()
            dup.data.materials.append(placeholder_mat)
            tmp_col.objects.link(dup)
            dup.select_set(True)
            bpy.context.view_layer.objects.active = dup

            kw = {
                "filepath": glb_path, "export_format": 'GLB', "use_selection": True,
                "export_apply": True, "export_yup": True, "export_texcoords": True,
                "export_normals": True, "export_materials": 'EXPORT',
            }
            op(**{k: v for k, v in kw.items() if k in valid_props})
            print(f"  [CARVE DROP GLB READY] {glb_path}")

            me_d = dup.data
            bpy.data.objects.remove(dup, do_unlink=True)
            if me_d and me_d.users == 0:
                bpy.data.meshes.remove(me_d)
            src.name = clean_nm
    finally:
        bpy.data.collections.remove(tmp_col)
        if placeholder_mat.users == 0:
            bpy.data.materials.remove(placeholder_mat, do_unlink=True)


def setup_trophy_showcase_studio():
    st_name = "MCD_Studio_DoNotExport"
    st_col = bpy.data.collections.get(st_name) or bpy.data.collections.new(st_name)
    if st_name not in bpy.context.scene.collection.children:
        bpy.context.scene.collection.children.link(st_col)

    lights = [
        ("MCD_KeyLight",    'AREA', ( 3.5,  5.5,  4.2), 380.0, (1.00, 0.97, 0.92), 3.6),
        ("MCD_BioGreenRim", 'AREA', (-4.8, -4.5,  2.6), 280.0, (0.45, 1.00, 0.30), 3.2),
        ("MCD_AmberRim",    'AREA', ( 4.8, -4.2,  2.2), 260.0, (1.00, 0.45, 0.16), 3.0),
        ("MCD_CyanFill",    'AREA', (-3.2,  4.8, -1.4), 150.0, (0.35, 0.88, 1.00), 3.4),
    ]
    target = Vector((0.0, 0.0, 0.0))
    for nm, ltype, pos, energy, color, sz in lights:
        ld = bpy.data.lights.new(nm, type=ltype)
        ld.energy = energy; ld.color = color; ld.size = sz
        lo = bpy.data.objects.new(nm, ld); lo.location = Vector(pos)
        lo.rotation_euler = (target - lo.location).to_track_quat('-Z', 'Y').to_euler()
        st_col.objects.link(lo)

    cam_d = bpy.data.cameras.new("MCD_Camera"); cam_d.lens = 46.0
    cam_o = bpy.data.objects.new("MCD_Camera", cam_d)
    cam_o.location = Vector((0.0, 11.2 * DROP_SCALE_MULTIPLIER, 2.8 * DROP_SCALE_MULTIPLIER))
    cam_o.rotation_euler = (target - cam_o.location).to_track_quat('-Z', 'Y').to_euler()
    st_col.objects.link(cam_o)
    scn = bpy.context.scene
    scn.camera = cam_o

    if AUTO_SWITCH_VIEWPORT_SHADING and bpy.context.screen:
        try:
            for area in bpy.context.screen.areas:
                if area.type == 'VIEW_3D':
                    for sp in area.spaces:
                        if sp.type == 'VIEW_3D':
                            sp.shading.type = 'MATERIAL'
                            sp.shading.use_scene_lights = True
        except Exception:
            pass


# ==============================================================================
# ENTRY POINT + 4-ITEM CARVE DROP PACK AUDITOR
# ==============================================================================
def build_monster_carve_drops_pack_v3():
    if CLEAR_EXISTING_SCENE:
        for obj in list(bpy.data.objects):
            bpy.data.objects.remove(obj, do_unlink=True)
        for me in list(bpy.data.meshes):
            if me.users == 0:
                bpy.data.meshes.remove(me)

    col = bpy.data.collections.get(TARGET_COLLECTION) or bpy.data.collections.new(TARGET_COLLECTION)
    if TARGET_COLLECTION not in bpy.context.scene.collection.children:
        bpy.context.scene.collection.children.link(col)

    mats = build_material_palette()
    created = []

    builders = [
        ("VocalSac_T1",           build_vocal_sac_t1,           -5.25),
        ("CrawlerBileGland_T2",   build_crawler_bile_gland_t2,  -3.15),
        ("StalkerSinew_T1",       build_stalker_sinew_t1,       -1.05),
        ("BehemothCoreShard_T2",  build_behemoth_core_shard_t2,  1.05),
        ("ApexFurnaceCore_T3",    build_apex_furnace_core_t3,    3.15),
        ("VolcanicSlagBarrel_T3", build_volcanic_slag_barrel_t3, 5.25),
    ]
    for key, fn, sx in builders:
        if BUILD_ITEMS.get(key, True):
            fn(col, mats, created, showcase_x=sx)

    if SETUP_PRESENTATION:
        setup_trophy_showcase_studio()

    total_verts, total_tris = 0, 0
    print("\n" + "=" * 82)
    print(f" ROBLOX MONSTER CARVE DROPS PACK AUDIT V3.0 (ALL 6 TIER 1-3 DROPS) [{ROBLOX_PRESET}] (PBR: MonsterCarveDrops)")
    print("=" * 82)
    for o in created:
        vs = [v.co for v in o.data.vertices]
        v_cnt = len(vs)
        t_cnt = sum(len(p.vertices) - 2 for p in o.data.polygons)
        total_verts += v_cnt; total_tris += t_cnt
        dx = max(v.x for v in vs) - min(v.x for v in vs)
        dy = max(v.y for v in vs) - min(v.y for v in vs)
        dz = max(v.z for v in vs) - min(v.z for v in vs)
        cx = 0.5 * (min(v.x for v in vs) + max(v.x for v in vs))
        cy = 0.5 * (min(v.y for v in vs) + max(v.y for v in vs))
        cz = 0.5 * (min(v.z for v in vs) + max(v.z for v in vs))
        print(f"  {o.name:<22} | {v_cnt:>5,} verts | {t_cnt:>5,} tris | Size=({dx:.2f}x{dy:.2f}x{dz:.2f}) | Pivot=({cx:.3f},{cy:.3f},{cz:.3f})")
    print("-" * 82)
    print(f"  TOTAL ({len(created)} Drop Items)   | {total_verts:>5,} verts | {total_tris:>5,} tris")
    print("=" * 82 + "\n")

    if AUTO_EXPORT_INDIVIDUAL_GLBS:
        try:
            export_individual_carve_drop_glbs(created)
        except Exception as exc:
            print(f"  [GLB Export Skipped/Error] {exc}")

    return created


if __name__ == "__main__":
    build_monster_carve_drops_pack_v3()
