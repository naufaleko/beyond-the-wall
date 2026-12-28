import bpy
import bmesh
import math
import random
from mathutils import Vector, Matrix

# ==============================================================================
# PURE BPY GENERATOR: CINDERGOLIATH V1.0 — "RING 3 VOLCANIC APEX BOSS"
# ==============================================================================
# Spesifikasi Kontrak Penuh CINDERGOLIATH_DESIGN_SPEC.md & Concept Art Sheet:
#   - 23 MeshParts Wajib (17 Body Parts + 6 Destructible Components Comp_*), TANPA .001
#   - 4 Referensi Terpadu + De-Armored Volcanic Bio-Horror:
#       1. Gorila Silverback Raksasa (Knuckle-Walker):
#          * Bahu super lebar (~8.26 stud), punggung membungkuk masif (~12.62 stud tinggi),
#            lengan depan raksasa bertumpu pada buku jari batu (knuckle-walking fists),
#            tengkorak gorila basalt bermahkota batu bertingkat & rahang kotak bertaring slag.
#       2. Badak / Gajah Purba Berkulit Batu:
#          * Kaki belakang pilar pendek super kekar + telapak kaki gajah/badak berlapis basalt.
#       3. Golem Basalt Heksagonal & Slag Besi Leleh:
#          * Lempengan kerak batu basalt arang heksagonal/patahan tektonik (roughness 0.82-0.92)
#            & pelat slag besi berkarat (metalness 0.55-0.75) yang retak-retak memperlihatkan
#            sungai magma pijar oranye-kuning di dada (Y-fissure), rusuk, & lengan!
#       4. HZD Fireclaw / Thunderjaw Biomechanical Furnace:
#          * Comp_SpineCore (FurnaceReactorCore): Tungku reaktor magma terbuka yang menembus
#            parit tulang belakang atas (8 bilik reaktor dorsal) hingga inti tungku dada!
#          * Comp_LeftArmorPlate & Comp_RightArmorPlate (SlagShoulderPlate L/R): Mantel
#            perisai kerak slag besi & basalt raksasa pelindung bahu & sisi reaktor.
#          * Comp_AcidSac (MagmaVentSac): Katup & kantung tekanan magma cair di bawah leher
#            & dada depan-samping untuk serangan Furnace Vent Eruption.
#          * Comp_LeftLegTendon & Comp_RightLegTendon (BasaltGreavePlate L/R): Pelindung
#            betis kerak basalt anti-peluru + konduit ganda tendon magma di belakang kaki.
#          * Tail: Ekor gada/palu slag besi pendek-tebal dengan 6 ruas Cybernetic/Organic
#            Tail Linkages & Exposed Bio-cables untuk serangan Tail-Club Sweep.
#          * De-Armored Horror Layer: Otot hitam hangus berserat, tulang rusuk tungku terbuka,
#            dan bisul-bisul magma berpendar (molten boils) saat pelat armor hancur!
# ==============================================================================

ASSET_NAME = "CinderGoliath"
TARGET_COLLECTION = "CinderGoliath_ApexBoss"
IGNORE_COLLECTIONS = {"MHA_Studio_DoNotExport"}

# Pilihan Preset Polycount Roblox (Batas keras Roblox 3D Importer = 20,000 tris total):
#   'ROBLOX_ULTRALIGHT' -> ~13.8k tris total (23 parts)
#   'ROBLOX_OPTIMAL'    -> ~16.6k tris total (Default: detail kerak basalt & magma maksimal < 20k)
#   'ROBLOX_HERO'       -> ~18.9k tris total (Showcase jarak dekat, tetap aman < 20k)
ROBLOX_PRESET = 'ROBLOX_OPTIMAL'

SPLIT_NEON_SUBPARTS = False          # WAJIB False agar tepat 23 MeshPart sesuai kontrak rig
BAKE_VERTEX_COLORS = True            # Bake Volcanic Soot, Charred Ash & Magma Glow AO ke COLOR_0
AUTO_SWITCH_VIEWPORT_SHADING = True  # Otomatis aktifkan Material Preview + Scene World di Blender
EXPLODED_COMP_OFFSET = 0.0           # Wajib 0.0 saat export ke game! (Set 1.35 untuk preview De-Armored)
AUTO_EXPORT_CLEAN_GLB = False        # Set True jika ingin otomatis menulis CinderGoliath.glb saat Run Script
CUSTOM_GLB_OUT_DIR = ""

MAGMA_CORE_EMISSION = 18.5
MAGMA_VEIN_EMISSION = 14.0
CLEAR_EXISTING_SCENE = True
SETUP_PRESENTATION = True
RANDOM_SEED = 933

# ==============================================================================
# KOORDINAT SENDI & KONTRAK PROPORSI BOSS SKALA RAKSASA (1 Unit = 1 Stud)
#   +Y = Depan (Roblox -Z) | +Z = Atas (Roblox +Y) | +-X = Samping (Roblox +-X)
#   * HipHeight = 5.70 [Spec: 5.40 - 6.00] | GroundZ = -5.66
#   * Tinggi Total = ~12.62 stud [Spec: 11.5 - 13.5]
#   * Lebar Rentang Bahu/Lengan = ~8.26 stud [Spec: 7.5 - 8.8]
# ==============================================================================
JOINTS = {
    "HipHeight": 5.70,
    "GroundZ":  -5.66,
    # UpperTorso AABB dikunci presisi -> Center Blender: (0.0000, 1.3800, 2.4500)
    "UT_BBox":  (2.7500, -0.6000, 3.3600, -0.3500, 5.2500),
    "Waist":     Vector((0.0, -0.45,  0.45)),
    "Neck":      Vector((0.0,  2.95,  3.25)),
    "TailJoint": Vector((0.0, -3.10, -0.35)),
    # Lengan Depan Raksasa (Gorilla Silverback Knuckle-Walker — Total Span ~8.24 stud!)
    "FL": {
        "Hip":   Vector((-2.62,  2.15,  2.75)),
        "Knee":  Vector((-3.06,  1.85, -0.95)),
        "Ankle": Vector((-2.88,  2.55, -4.55)),
    },
    "FR": {
        "Hip":   Vector(( 2.62,  2.15,  2.75)),
        "Knee":  Vector(( 3.06,  1.85, -0.95)),
        "Ankle": Vector(( 2.88,  2.55, -4.55)),
    },
    # Kaki Belakang Pilar Batu (Rhino / Mammoth Pillar Hindlegs)
    "RL": {
        "Hip":   Vector((-1.92, -2.15, -0.65)),
        "Knee":  Vector((-2.12, -1.65, -2.95)),
        "Ankle": Vector((-2.08, -2.45, -4.85)),
    },
    "RR": {
        "Hip":   Vector(( 1.92, -2.15, -0.65)),
        "Knee":  Vector(( 2.12, -1.65, -2.95)),
        "Ankle": Vector(( 2.08, -2.45, -4.85)),
    },
}

CFG = {
    'ROBLOX_ULTRALIGHT': {
        'torso_sides': 10, 'musc_segs': 4, 'musc_sides': 5, 'cable_sub': 1, 'cable_sides': 4,
        'tail_segs': 10,   'tail_links': 5, 'armor_u': 7,   'armor_v': 6,   'ribs': 5,
        'core_chambers': 6, 'crag_density': 4, 'boil_segs': 7
    },
    'ROBLOX_OPTIMAL': {
        'torso_sides': 12, 'musc_segs': 5, 'musc_sides': 5, 'cable_sub': 2, 'cable_sides': 5,
        'tail_segs': 12,   'tail_links': 6, 'armor_u': 8,   'armor_v': 7,   'ribs': 6,
        'core_chambers': 8, 'crag_density': 6, 'boil_segs': 8
    },
    'ROBLOX_HERO': {
        'torso_sides': 14, 'musc_segs': 5, 'musc_sides': 6, 'cable_sub': 2, 'cable_sides': 5,
        'tail_segs': 14,   'tail_links': 7, 'armor_u': 9,   'armor_v': 8,   'ribs': 7,
        'core_chambers': 9, 'crag_density': 7, 'boil_segs': 10
    },
}[ROBLOX_PRESET]

# ==============================================================================
# INDEKS MATERIAL & PALET WARNA PBR SESUAI CINDERGOLIATH_DESIGN_SPEC.md SECTION 5
# ==============================================================================
MAT_ROUGH_BASALT   = 0   # Kerak Basalt Utama: Hitam arang vulkanik (RGB 28..48, 26..44, 28..46 | rough 0.82..0.92)
MAT_SLAG_IRON      = 1   # Slag Besi Berkarat: Abu-abu metalik gelap bernoda oksida (RGB 76,56,48 | metal 0.55..0.75)
MAT_CARBON_ASH     = 2   # Carbon Ash & Braided Bio-Cables: Abu vulkanik hitam pekat & serat karbon hangus
MAT_CHARRED_FLESH  = 3   # De-Armored Charred Muscle: Otot merah-hitam terbakar di bawah lempeng basalt
MAT_DARK_IRON      = 4   # Klem Baja Tempa, Rangka Reaktor Tungku & Cincin Konduit Ekor
MAT_SCORCHED_BONE  = 5   # Taring Slag-Tulang, Rusuk Hangus & Kuku Pilar Batu
MAT_MOLTEN_ORANGE  = 6   # Retakan Magma, Bisul Lava & Urat Tendon Pijar (RGB 255, 92, 24)
MAT_FURNACE_GOLD   = 7   # Inti Tungku Reaktor, MagmaVentSac & OpticVisor Pijar Terang (RGB 255, 196, 64)

MAT_VIEWPORT_PROPS = {
    MAT_ROUGH_BASALT:  ((0.022, 0.020, 0.022, 1.0), 0.02, 0.88),
    MAT_SLAG_IRON:     ((0.082, 0.050, 0.038, 1.0), 0.66, 0.62),
    MAT_CARBON_ASH:    ((0.014, 0.014, 0.016, 1.0), 0.24, 0.78),
    MAT_CHARRED_FLESH: ((0.140, 0.022, 0.016, 1.0), 0.00, 0.44),
    MAT_DARK_IRON:     ((0.048, 0.050, 0.055, 1.0), 0.88, 0.46),
    MAT_SCORCHED_BONE: ((0.280, 0.220, 0.165, 1.0), 0.15, 0.66),
    MAT_MOLTEN_ORANGE: ((1.000, 0.125, 0.015, 1.0), 0.00, 0.18),
    MAT_FURNACE_GOLD:  ((1.000, 0.480, 0.055, 1.0), 0.00, 0.14),
}

# Pemetaan UV otomatis ke 3x2 Sub-Tile Atlas "MutantBeast" (build_all_pbr_1k.py)
# sehingga langsung klop 100% dengan CloudModelLoader.luau & SurfaceAppearance Roblox!
MUTANT_BEAST_UV_TILES = {
    MAT_ROUGH_BASALT:  (0.0098, 0.3232, 0.0098, 0.4902),  # Col 0,  Row 0: Coarse Matte Dark Basalt/Hide (rough 0.86, met 0.0)
    MAT_CARBON_ASH:    (0.0220, 0.3100, 0.0220, 0.4780),  # Col 0,  Row 0: Deep Charcoal Carbon Ash
    MAT_CHARRED_FLESH: (0.0098, 0.3232, 0.5098, 0.9902),  # Col 0,  Row 1: Scorched Crimson-Dark Muscle
    MAT_SLAG_IRON:     (0.3428, 0.6562, 0.0098, 0.4902),  # Col 1,  Row 0: Pitted Rust-Oxide Slag Iron (met ~0.65)
    MAT_SCORCHED_BONE: (0.3428, 0.4893, 0.5098, 0.9902),  # Col 1L, Row 1: Scorched Striated Tusk/Bone
    MAT_DARK_IRON:     (0.5088, 0.6562, 0.5098, 0.9902),  # Col 1R, Row 1: Dark Forged Iron Clamps/Frame
    MAT_MOLTEN_ORANGE: (0.6758, 0.8232, 0.0098, 0.4902),  # Col 2L, Row 0: Fiery Red-Orange Molten Magma Veins
    MAT_FURNACE_GOLD:  (0.8428, 0.9902, 0.5098, 0.9902),  # Col 2R, Row 1: Incandescent Yellow-Orange Furnace Core!
}


# ==============================================================================
# PURE-PYTHON 3D NOISE (AMAN DI BLENDER 4.x & 5.x)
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


# ==============================================================================
# PBR SHADER PALETTE: RING 3 VOLCANIC BASALT, SLAG IRON & MOLTEN MAGMA (8 MATS)
# ==============================================================================
def set_sock(node, names, val):
    if isinstance(names, str):
        names = [names]
    for nm in names:
        if nm in node.inputs:
            node.inputs[nm].default_value = val
            return node.inputs[nm]
    return None

def add_mix_rgba(nodes, links, blend_type='MIX', fac=0.5, loc=(0, 0)):
    try:
        n = nodes.new('ShaderNodeMix')
        n.data_type = 'RGBA'; n.blend_type = blend_type; n.location = loc
        rgba_in = [s for s in n.inputs if s.type == 'RGBA']
        rgba_out = [s for s in n.outputs if s.type == 'RGBA']
        n.inputs[0].default_value = fac
        return n, n.inputs[0], rgba_in[0], rgba_in[1], rgba_out[0]
    except Exception:
        n = nodes.new('ShaderNodeMixRGB')
        n.blend_type = blend_type; n.location = loc
        n.inputs['Fac'].default_value = fac
        return n, n.inputs['Fac'], n.inputs['Color1'], n.inputs['Color2'], n.outputs['Color']

def add_ramp(N, loc, stops):
    cr = N.new('ShaderNodeValToRGB'); cr.location = loc
    elems = cr.color_ramp.elements
    elems[0].position, elems[0].color = stops[0][0], stops[0][1]
    elems[1].position, elems[1].color = stops[-1][0], stops[-1][1]
    for pos, col in stops[1:-1]:
        e = elems.new(pos); e.color = col
    return cr

def init_mat(name, slot_idx):
    if name in bpy.data.materials:
        bpy.data.materials.remove(bpy.data.materials[name], do_unlink=True)
    mat = bpy.data.materials.new(name=name)
    col, met, rgh = MAT_VIEWPORT_PROPS[slot_idx]
    mat.diffuse_color = col
    mat.metallic = met
    mat.roughness = rgh
    if hasattr(mat, "use_nodes"):
        try:
            mat.use_nodes = True
        except Exception:
            pass
    nt = mat.node_tree; nt.nodes.clear()
    out = nt.nodes.new('ShaderNodeOutputMaterial'); out.location = (760, 0)
    bsdf = nt.nodes.new('ShaderNodeBsdfPrincipled'); bsdf.location = (420, 0)
    nt.links.new(bsdf.outputs['BSDF'], out.inputs['Surface'])
    return mat, nt.nodes, nt.links, bsdf

def build_material_palette():
    mats = []

    # 0. ROUGH VOLCANIC BASALT CRUST (RGB 28,26,28 .. 48,44,46 | Roughness 0.82 - 0.92)
    mat, N, L, bsdf = init_mat("CGL_RoughVolcanicBasalt", MAT_ROUGH_BASALT)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-940, 0)
    ao = N.new('ShaderNodeAmbientOcclusion'); ao.location = (-580, 280); ao.inputs['Distance'].default_value = 0.65
    vr = N.new('ShaderNodeTexVoronoi'); vr.location = (-620, 90); vr.feature = 'DISTANCE_TO_EDGE'; vr.inputs['Scale'].default_value = 5.5
    L.new(tc.outputs['Object'], vr.inputs['Vector'])
    ns = N.new('ShaderNodeTexNoise'); ns.location = (-620, -130)
    ns.inputs['Scale'].default_value = 8.5; ns.inputs['Detail'].default_value = 12.0; ns.inputs['Roughness'].default_value = 0.78
    L.new(tc.outputs['Object'], ns.inputs['Vector'])

    _, _, b1, b2, rock_tex = add_mix_rgba(N, L, 'MULTIPLY', 0.55, (-340, 40))
    L.new(vr.outputs['Distance'], b1); L.new(ns.outputs['Color'], b2)
    cr_bas = add_ramp(N, (-90, 90), [
        (0.10, (0.011, 0.010, 0.011, 1.0)),  # sRGB ~(28, 26, 28)
        (0.55, (0.020, 0.018, 0.019, 1.0)),
        (0.90, (0.032, 0.028, 0.030, 1.0)),  # sRGB ~(48, 44, 46)
    ])
    L.new(rock_tex, cr_bas.inputs['Fac'])
    _, _, a1, a2, bas_col = add_mix_rgba(N, L, 'MULTIPLY', 0.88, (160, 140))
    L.new(cr_bas.outputs['Color'], a1); L.new(ao.outputs['Color'], a2)
    L.new(bas_col, bsdf.inputs['Base Color'])

    cr_rgh = add_ramp(N, (-90, -120), [(0.15, (0.82, 0.82, 0.82, 1.0)), (0.85, (0.92, 0.92, 0.92, 1.0))])
    L.new(rock_tex, cr_rgh.inputs['Fac']); L.new(cr_rgh.outputs['Color'], bsdf.inputs['Roughness'])
    set_sock(bsdf, "Metallic", 0.02)
    bmp = N.new('ShaderNodeBump'); bmp.location = (170, -180); bmp.inputs['Strength'].default_value = 0.72
    L.new(rock_tex, bmp.inputs['Height']); L.new(bmp.outputs['Normal'], bsdf.inputs['Normal'])
    mats.append(mat)

    # 1. MOLTEN-PITTED SLAG IRON (RGB ~ 76, 56, 48 | Metalness 0.55 - 0.75)
    mat, N, L, bsdf = init_mat("CGL_RustSlagIron", MAT_SLAG_IRON)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-860, 0)
    ns = N.new('ShaderNodeTexNoise'); ns.location = (-560, 60)
    ns.inputs['Scale'].default_value = 6.5; ns.inputs['Detail'].default_value = 12.0; ns.inputs['Roughness'].default_value = 0.76
    L.new(tc.outputs['Object'], ns.inputs['Vector'])
    cr_sl = add_ramp(N, (-260, 80), [
        (0.18, (0.042, 0.032, 0.028, 1.0)),
        (0.55, (0.075, 0.045, 0.035, 1.0)),  # sRGB ~(76, 56, 48)
        (0.88, (0.165, 0.078, 0.042, 1.0)),
    ])
    L.new(ns.outputs['Fac'], cr_sl.inputs['Fac']); L.new(cr_sl.outputs['Color'], bsdf.inputs['Base Color'])
    cr_sm = add_ramp(N, (-260, -90), [(0.2, (0.55, 0.55, 0.55, 1.0)), (0.85, (0.75, 0.75, 0.75, 1.0))])
    L.new(ns.outputs['Fac'], cr_sm.inputs['Fac']); L.new(cr_sm.outputs['Color'], bsdf.inputs['Metallic'])
    set_sock(bsdf, "Roughness", 0.60)
    bmp = N.new('ShaderNodeBump'); bmp.location = (160, -150); bmp.inputs['Strength'].default_value = 0.55
    L.new(ns.outputs['Fac'], bmp.inputs['Height']); L.new(bmp.outputs['Normal'], bsdf.inputs['Normal'])
    mats.append(mat)

    # 2. CARBON ASH & BRAIDED BIO-CABLES
    mat, N, L, bsdf = init_mat("CGL_CarbonAshWeave", MAT_CARBON_ASH)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-720, 0)
    wv = N.new('ShaderNodeTexWave'); wv.location = (-460, 0); wv.inputs['Scale'].default_value = 22.0; wv.inputs['Distortion'].default_value = 3.0
    L.new(tc.outputs['Object'], wv.inputs['Vector'])
    cr_ca = add_ramp(N, (-180, 40), [(0.2, (0.008, 0.008, 0.010, 1.0)), (0.85, (0.028, 0.028, 0.032, 1.0))])
    L.new(wv.outputs['Fac'], cr_ca.inputs['Fac']); L.new(cr_ca.outputs['Color'], bsdf.inputs['Base Color'])
    set_sock(bsdf, "Metallic", 0.24); set_sock(bsdf, "Roughness", 0.78)
    bmp = N.new('ShaderNodeBump'); bmp.location = (150, -120); bmp.inputs['Strength'].default_value = 0.35
    L.new(wv.outputs['Fac'], bmp.inputs['Height']); L.new(bmp.outputs['Normal'], bsdf.inputs['Normal'])
    mats.append(mat)

    # 3. DE-ARMORED SCORCHED VOLCANIC MUSCLE
    mat, N, L, bsdf = init_mat("CGL_ScorchedMuscle", MAT_CHARRED_FLESH)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-720, 0)
    wv = N.new('ShaderNodeTexWave'); wv.location = (-460, 0); wv.inputs['Scale'].default_value = 15.0; wv.inputs['Distortion'].default_value = 5.5
    L.new(tc.outputs['Object'], wv.inputs['Vector'])
    cr_fl = add_ramp(N, (-180, 40), [(0.18, (0.035, 0.006, 0.005, 1.0)), (0.82, (0.240, 0.028, 0.016, 1.0))])
    L.new(wv.outputs['Fac'], cr_fl.inputs['Fac']); L.new(cr_fl.outputs['Color'], bsdf.inputs['Base Color'])
    set_sock(bsdf, "Metallic", 0.0); set_sock(bsdf, "Roughness", 0.42)
    mats.append(mat)

    # 4. FORGED DARK IRON REACTOR CAGES & CLAMPS
    mat, N, L, bsdf = init_mat("CGL_DarkReactorIron", MAT_DARK_IRON)
    set_sock(bsdf, "Base Color", (0.045, 0.048, 0.054, 1.0))
    set_sock(bsdf, "Metallic", 0.88); set_sock(bsdf, "Roughness", 0.45)
    mats.append(mat)

    # 5. SCORCHED SLAG-TUSKS, RIBS & STONE CLAWS
    mat, N, L, bsdf = init_mat("CGL_ScorchedSlagBone", MAT_SCORCHED_BONE)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-700, 0)
    ns = N.new('ShaderNodeTexNoise'); ns.location = (-440, 0); ns.inputs['Scale'].default_value = 9.0; ns.inputs['Detail'].default_value = 9.0
    L.new(tc.outputs['Object'], ns.inputs['Vector'])
    cr_bn = add_ramp(N, (-160, 40), [(0.2, (0.09, 0.06, 0.04, 1.0)), (0.85, (0.42, 0.34, 0.25, 1.0))])
    L.new(ns.outputs['Fac'], cr_bn.inputs['Fac']); L.new(cr_bn.outputs['Color'], bsdf.inputs['Base Color'])
    set_sock(bsdf, "Metallic", 0.16); set_sock(bsdf, "Roughness", 0.64)
    mats.append(mat)

    # 6. MOLTEN MAGMA FISSURES, LAVA BOILS & TENDONS (RGB ~ 255, 92, 24)
    mat, N, L, bsdf = init_mat("CGL_MoltenMagmaVeins", MAT_MOLTEN_ORANGE)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-740, 0)
    vr = N.new('ShaderNodeTexVoronoi'); vr.location = (-480, 0); vr.inputs['Scale'].default_value = 6.5
    L.new(tc.outputs['Object'], vr.inputs['Vector'])
    cr_mg = add_ramp(N, (-200, 40), [
        (0.08, (1.00, 0.38, 0.04, 1.0)),
        (0.55, (1.00, 0.11, 0.01, 1.0)),  # sRGB ~(255, 92, 24)
        (0.92, (0.28, 0.02, 0.005, 1.0)),
    ])
    L.new(vr.outputs['Distance'], cr_mg.inputs['Fac']); L.new(cr_mg.outputs['Color'], bsdf.inputs['Base Color'])
    for em_nm in ("Emission Color", "Emission"):
        if em_nm in bsdf.inputs:
            L.new(cr_mg.outputs['Color'], bsdf.inputs[em_nm]); break
    set_sock(bsdf, "Emission Strength", MAGMA_VEIN_EMISSION); set_sock(bsdf, "Roughness", 0.20)
    mats.append(mat)

    # 7. INCANDESCENT FURNACE REACTOR CORE, VENT SAC & OPTIC VISOR (RGB ~ 255, 196, 64)
    mat, N, L, bsdf = init_mat("CGL_FurnaceCoreGold", MAT_FURNACE_GOLD)
    lw = N.new('ShaderNodeLayerWeight'); lw.location = (-440, 120); lw.inputs['Blend'].default_value = 0.38
    _, f_fc, fc1, fc2, fc_col = add_mix_rgba(N, L, 'MIX', 0.5, (-120, 60))
    fc1.default_value = (1.00, 0.65, 0.10, 1.0); fc2.default_value = (1.00, 0.18, 0.02, 1.0)
    L.new(lw.outputs['Facing'], f_fc); L.new(fc_col, bsdf.inputs['Base Color'])
    for em_nm in ("Emission Color", "Emission"):
        if em_nm in bsdf.inputs:
            L.new(fc_col, bsdf.inputs[em_nm]); break
    set_sock(bsdf, "Emission Strength", MAGMA_CORE_EMISSION); set_sock(bsdf, "Roughness", 0.14)
    mats.append(mat)

    return mats


# ==============================================================================
# BMESH SCULPTING HELPERS: HEXAGONAL BASALT COLUMNS, MAGMA BOILS & SLAG PLATES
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

def add_lofted_form(
    bm, pts, radii_xz, mat_idx=MAT_ROUGH_BASALT, sides=8,
    keel=0.0, squareness=0.0, dorsal_excavate=0.0, ventral_mat_idx=None,
    striation_amp=0.0, striation_freq=8.0,
    boil_amp=0.0, rib_amp=0.0, rib_freq=12.0,
    smooth=True, cap_start=True, cap_end=True, dome_caps=False, taper_to_tip=False,
    seg_materials=None, end_mat_idx=None
):
    uv_lay = bm.loops.layers.uv.verify()
    sides = max(3, int(sides))
    work_pts = list(pts)
    work_rads = list(radii_xz)

    if dome_caps and len(work_pts) >= 2 and not taper_to_tip:
        d0 = (work_pts[0] - work_pts[1]).normalized()
        ext0 = min(work_rads[0]) * 0.35
        if cap_start and ext0 > 1e-3:
            work_pts.insert(0, work_pts[0] + d0 * ext0)
            work_rads.insert(0, (work_rads[0][0] * 0.48, work_rads[0][1] * 0.48))
        d1 = (work_pts[-1] - work_pts[-2]).normalized()
        ext1 = min(work_rads[-1]) * 0.35
        if cap_end and ext1 > 1e-3:
            work_pts.append(work_pts[-1] + d1 * ext1)
            work_rads.append((work_rads[-1][0] * 0.48, work_rads[-1][1] * 0.48))

    tangents, normals, binormals = parallel_frames(work_pts)
    n_pts = len(work_pts)
    n_ring_pts = (n_pts - 1) if taper_to_tip else n_pts
    rings = []

    for i in range(n_ring_pts):
        p = work_pts[i]
        v_coord = i / max(1, n_pts - 1)
        rx, rz = work_rads[i]
        B, N = binormals[i], normals[i]
        sin_v = math.sin(math.pi * v_coord)
        p_ns = noise3(p.x * 0.8, p.y * 0.8, p.z * 0.8) if striation_amp > 0.0 else 0.0
        ring = []
        for j in range(sides):
            th = (2.0 * math.pi * j) / sides
            ct, st = math.cos(th), math.sin(th)
            if squareness > 0.0 and sides >= 4:
                pe = 1.0 - 0.56 * squareness
                ct = math.copysign(abs(ct) ** pe, ct)
                st = math.copysign(abs(st) ** pe, st)

            lrx = rx * (1.0 + keel * (0.32 * st))
            lrz = rz * (1.0 - (0.20 * keel if st < 0 else 0.0))

            if dorsal_excavate > 0.0 and st > 0.18:
                bay_mask = math.sin(math.pi * v_coord) ** 1.15
                lrz *= (1.0 - dorsal_excavate * bay_mask * (st ** 1.35))

            disp = 1.0
            if striation_amp > 0.0:
                disp += striation_amp * math.sin(th * striation_freq + 1.8 * p_ns) * sin_v
            if boil_amp > 0.0:
                disp += boil_amp * fbm3(p.x * 1.1 + ct, p.y * 1.1, p.z * 1.1 + st, octaves=2)
            if rib_amp > 0.0:
                disp += rib_amp * math.sin(v_coord * math.pi * rib_freq)

            ring.append(bm.verts.new(p + B * (lrx * disp * ct) + N * (lrz * disp * st)))
        rings.append(ring)

    for i in range(len(rings) - 1):
        v0, v1 = i / max(1, n_pts - 1), (i + 1) / max(1, n_pts - 1)
        if seg_materials is not None and i < len(seg_materials):
            m_base = seg_materials[i]
        elif end_mat_idx is not None and (i == 0 or i == len(rings) - 2):
            m_base = end_mat_idx
        else:
            m_base = mat_idx
        for j in range(sides):
            jn = (j + 1) % sides
            th_mid = (2.0 * math.pi * (j + 0.5)) / sides
            m_use = ventral_mat_idx if (ventral_mat_idx is not None and math.sin(th_mid) < -0.25) else m_base
            u0, u1 = j / sides, (j + 1) / sides
            try:
                f = bm.faces.new((rings[i][j], rings[i + 1][j], rings[i + 1][jn], rings[i][jn]))
                f.material_index = m_use; f.smooth = smooth
                for lp, uv in zip(f.loops, ((u0, v0), (u0, v1), (u1, v1), (u1, v0))):
                    lp[uv_lay].uv = uv
            except ValueError:
                pass

    if cap_start and rings:
        if dome_caps:
            c0 = bm.verts.new(work_pts[0] - tangents[0] * (min(work_rads[0]) * 0.28))
            for j in range(sides):
                jn = (j + 1) % sides
                try:
                    f = bm.faces.new((rings[0][jn], rings[0][j], c0))
                    f.material_index = mat_idx; f.smooth = smooth
                    for lp, uv in zip(f.loops, (((j + 1) / sides, 0.04), (j / sides, 0.04), ((j + 0.5) / sides, 0.0))):
                        lp[uv_lay].uv = uv
                except ValueError:
                    pass
        else:
            try:
                f = bm.faces.new(list(reversed(rings[0])))
                f.material_index = seg_materials[0] if seg_materials else mat_idx
                f.smooth = False
            except ValueError:
                pass

    if taper_to_tip and rings:
        tip_v = bm.verts.new(work_pts[-1])
        last_ring = rings[-1]
        v0 = (n_pts - 2) / max(1, n_pts - 1)
        for j in range(sides):
            jn = (j + 1) % sides
            try:
                f = bm.faces.new((last_ring[j], tip_v, last_ring[jn]))
                f.material_index = mat_idx; f.smooth = smooth
                for lp, uv in zip(f.loops, ((j / sides, v0), ((j + 0.5) / sides, 1.0), ((j + 1) / sides, v0))):
                    lp[uv_lay].uv = uv
            except ValueError:
                pass
    elif cap_end and rings:
        if dome_caps:
            c1 = bm.verts.new(work_pts[-1] + tangents[-1] * (min(work_rads[-1]) * 0.28))
            for j in range(sides):
                jn = (j + 1) % sides
                try:
                    f = bm.faces.new((rings[-1][j], rings[-1][jn], c1))
                    f.material_index = mat_idx; f.smooth = smooth
                    for lp, uv in zip(f.loops, ((j / sides, 0.96), ((j + 1) / sides, 0.96), ((j + 0.5) / sides, 1.0))):
                        lp[uv_lay].uv = uv
                except ValueError:
                    pass
        else:
            try:
                f = bm.faces.new(rings[-1])
                f.material_index = seg_materials[-1] if seg_materials else mat_idx
                f.smooth = False
            except ValueError:
                pass

def add_crisp_box(bm, center, forward, up_hint, sx, sy, sz, mat_idx=MAT_ROUGH_BASALT, skip_bottom=False, top_mat=None):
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

def add_hex_basalt_slab(
    bm, center, forward, normal, rx, ry, height,
    mat_top=MAT_ROUGH_BASALT, mat_side=MAT_ROUGH_BASALT, magma_skirt=False
):
    """
    Membangun Lempengan Batu Basalt Heksagonal Patahan Tektonik (6-sided fractured prism):
    - Jika magma_skirt=True, pangkal celah batu berpendar pijar MOLTEN MAGMA sehingga
      terlihat persis seperti kerak basalt retak di atas sungai lava!
    """
    z_ax = normal.normalized()
    y_ax = forward - z_ax * forward.dot(z_ax)
    if y_ax.length < 1e-6:
        y_ax, _ = safe_ortho(z_ax)
    else:
        y_ax.normalize()
    x_ax = y_ax.cross(z_ax).normalized()

    uv_lay = bm.loops.layers.uv.verify()
    rings = []
    tiers = [(-0.22, 1.06, MAT_MOLTEN_ORANGE if magma_skirt else mat_side),
             ( 0.16, 1.00, mat_side),
             ( 0.78, 0.86, mat_side),
             ( 1.00, 0.64, mat_top)]
    for h_f, r_f, _ in tiers:
        ring = []
        for k in range(6):
            ang = (2.0 * math.pi * k) / 6.0 + 0.25
            jit = 1.0 + 0.12 * noise3(center.x + math.cos(ang) * 2.0, center.y + math.sin(ang) * 2.0, center.z + h_f)
            pt = (center
                  + x_ax * (rx * r_f * jit * math.cos(ang))
                  + y_ax * (ry * r_f * jit * math.sin(ang))
                  + z_ax * (height * h_f))
            ring.append(bm.verts.new(pt))
        rings.append(ring)

    for t_i in range(len(rings) - 1):
        m_wall = tiers[t_i][2]
        for k in range(6):
            kn = (k + 1) % 6
            try:
                f = bm.faces.new((rings[t_i][k], rings[t_i][kn], rings[t_i + 1][kn], rings[t_i + 1][k]))
                f.material_index = m_wall; f.smooth = False
                for lp, uv in zip(f.loops, ((k / 6, t_i / 3), ((k + 1) / 6, t_i / 3), ((k + 1) / 6, (t_i + 1) / 3), (k / 6, (t_i + 1) / 3))):
                    lp[uv_lay].uv = uv
            except ValueError:
                pass
    try:
        ft = bm.faces.new(rings[-1]); ft.material_index = mat_top; ft.smooth = False
        for k, lp in enumerate(ft.loops):
            ang = (2.0 * math.pi * k) / 6.0
            lp[uv_lay].uv = (0.5 + 0.42 * math.cos(ang), 0.5 + 0.42 * math.sin(ang))
    except ValueError:
        pass

def add_magma_boil(bm, center, radius, normal, mat_idx=MAT_MOLTEN_ORANGE, rim_mat=MAT_CHARRED_FLESH):
    """Membangun bisul magma vulkanik berpendar (De-Armored Skeletal/Volcanic Mutation View!)."""
    z_ax = normal.normalized()
    pts = [
        center - z_ax * (radius * 0.25),
        center + z_ax * (radius * 0.15),
        center + z_ax * (radius * 0.52),
        center + z_ax * (radius * 0.72),
    ]
    rads = [
        (radius * 1.18, radius * 1.18),
        (radius * 1.00, radius * 1.00),
        (radius * 0.72, radius * 0.72),
        (radius * 0.28, radius * 0.28),
    ]
    add_lofted_form(
        bm, pts, rads, mat_idx=mat_idx,
        seg_materials=[rim_mat, mat_idx, MAT_FURNACE_GOLD],
        sides=CFG['boil_segs'], cap_start=False, cap_end=True, smooth=True
    )

def add_joint_socket_cuff(bm, center, axis, rx, rz, length=0.52, mat_outer=MAT_ROUGH_BASALT, mat_fissure=MAT_MOLTEN_ORANGE):
    """Manset sendi batu-magma bundar sehingga rotasi Motor6D mulus & menyala bara di lipatan sendi!"""
    ax = axis.normalized()
    hl = length * 0.5
    pts = [
        center - ax * hl,
        center - ax * (hl * 0.32),
        center,
        center + ax * (hl * 0.32),
        center + ax * hl,
    ]
    rads = [
        (rx * 0.78, rz * 0.78),
        (rx * 1.05, rz * 1.05),
        (rx * 0.90, rz * 0.90),
        (rx * 1.05, rz * 1.05),
        (rx * 0.78, rz * 0.78),
    ]
    add_lofted_form(
        bm, pts, rads, mat_idx=mat_outer, sides=8,
        seg_materials=[mat_outer, mat_fissure, mat_fissure, mat_outer],
        cap_start=True, cap_end=True, smooth=True
    )

def add_muscle_bundle(bm, p_a, p_b, bow_vec, rx_mid, rz_mid, mat_idx=MAT_CHARRED_FLESH, end_mat=MAT_CARBON_ASH):
    segs, sides = CFG['musc_segs'], CFG['musc_sides']
    pts, rads = [], []
    for i in range(segs):
        t = i / (segs - 1)
        bell = math.sin(math.pi * t) ** 0.68
        pts.append(p_a.lerp(p_b, t) + bow_vec * (math.sin(math.pi * t) ** 1.08))
        rs = 0.28 + 0.72 * bell
        rads.append((rx_mid * rs, rz_mid * rs))
    add_lofted_form(bm, pts, rads, mat_idx=mat_idx, sides=sides,
                    striation_amp=0.12, striation_freq=5.0, smooth=True,
                    cap_start=False, cap_end=False, end_mat_idx=end_mat)

def add_slag_spike(bm, base_pos, dir_vec, bend_vec, length, rx_base, rz_base, mat_idx=MAT_SLAG_IRON, segs=3, sides=5, magma_root=False):
    d, b = dir_vec.normalized(), bend_vec.normalized()
    if magma_root:
        add_lofted_form(bm, [base_pos - d * (length * 0.12), base_pos + d * (length * 0.12)],
                        [(rx_base * 1.38, rz_base * 1.38), (rx_base * 1.12, rz_base * 1.12)],
                        mat_idx=MAT_MOLTEN_ORANGE, sides=sides, cap_start=False, cap_end=True, smooth=True)
    pts, rads = [], []
    for i in range(segs):
        t = i / (segs - 1)
        pts.append(base_pos + d * (length * t) + b * (length * 0.24 * (t * t)))
        tp = (1.0 - t) ** 0.76
        rads.append((max(0.01, rx_base * tp), max(0.01, rz_base * tp)))
    add_lofted_form(bm, pts, rads, mat_idx=mat_idx, sides=sides,
                    cap_start=False, taper_to_tip=True, smooth=False)

def add_clamped_biocable(bm, ctrl_pts, radius=0.085, mat_cable=MAT_CARBON_ASH, mat_clamp=MAT_DARK_IRON):
    pts = catmull_rom_chain(ctrl_pts, subdivisions=CFG['cable_sub'])
    n = len(pts)
    rads, seg_mats = [], []
    clamp_ids = {1, n // 2, max(1, n - 2)} if n >= 5 else set()
    for i in range(n):
        is_c = i in clamp_ids
        r = radius * (1.32 if is_c else 1.0)
        rads.append((r, r))
        if i < n - 1:
            seg_mats.append(mat_clamp if is_c else mat_cable)
    add_lofted_form(
        bm, pts, rads, mat_idx=mat_cable, sides=CFG['cable_sides'],
        rib_amp=0.16, rib_freq=max(10.0, n * 1.4),
        seg_materials=(seg_mats if clamp_ids else None),
        cap_start=False, cap_end=False, smooth=True
    )

def add_magma_vein(bm, ctrl_pts, radius=0.068, mat_idx=MAT_MOLTEN_ORANGE):
    pts = catmull_rom_chain(ctrl_pts, subdivisions=CFG['cable_sub'])
    n = len(pts)
    rads = [(radius * (0.65 + 0.45 * math.sin(math.pi * (i / max(1, n - 1)))),
             radius * (0.65 + 0.45 * math.sin(math.pi * (i / max(1, n - 1)))))
            for i in range(n)]
    add_lofted_form(bm, pts, rads, mat_idx=mat_idx, sides=5, cap_start=False, cap_end=False, smooth=True)

def add_tectonic_shell_plate(
    bm, grid, outward_hint, thickness=0.22, mat_outer=MAT_SLAG_IRON, mat_inner=MAT_CARBON_ASH,
    ridge_rows=(), magma_seam_cols=(), crag_seed=1
):
    """Membangun Mantel Pelat Kerak Slag Besi & Basalt Raksasa dengan Alur Retakan Magma Pijar!"""
    uv_lay = bm.loops.layers.uv.verify()
    nu, nv = len(grid), len(grid[0])

    ci, cj = nu // 2, nv // 2
    du = grid[min(nu - 1, ci + 1)][cj] - grid[max(0, ci - 1)][cj]
    dv = grid[ci][min(nv - 1, cj + 1)] - grid[ci][max(0, cj - 1)]
    if du.cross(dv).dot(outward_hint) < 0:
        grid = [list(reversed(row)) for row in grid]

    normals = [[Vector((0, 0, 1)) for _ in range(nv)] for _ in range(nu)]
    for i in range(nu):
        for j in range(nv):
            v_u = grid[min(nu - 1, i + 1)][j] - grid[max(0, i - 1)][j]
            v_v = grid[i][min(nv - 1, j + 1)] - grid[i][max(0, j - 1)]
            n = v_u.cross(v_v)
            normals[i][j] = n.normalized() if n.length > 1e-6 else outward_hint.normalized()

    inner_v = [[None] * nv for _ in range(nu)]
    outer_v = [[None] * nv for _ in range(nu)]

    for i in range(nu):
        for j in range(nv):
            p, n = grid[i][j], normals[i][j]
            is_border = (i == 0 or i == nu - 1 or j == 0 or j == nv - 1)
            crag = 1.0 + 0.28 * fbm3(p.x * 0.9 + crag_seed, p.y * 0.9, p.z * 0.9, octaves=2)
            th = thickness * (0.45 if is_border else crag)
            if not is_border:
                if i in ridge_rows:
                    th *= 1.48
                elif j in magma_seam_cols:
                    th *= 0.42
            outer_v[i][j] = bm.verts.new(p + n * th)
            inner_v[i][j] = bm.verts.new(p)

    for i in range(nu - 1):
        for j in range(nv - 1):
            is_magma_seam = (j in magma_seam_cols)
            uvs = ((i / (nu - 1), j / (nv - 1)), ((i + 1) / (nu - 1), j / (nv - 1)),
                   ((i + 1) / (nu - 1), (j + 1) / (nv - 1)), (i / (nu - 1), (j + 1) / (nv - 1)))
            m_face = MAT_MOLTEN_ORANGE if is_magma_seam else (MAT_ROUGH_BASALT if (i + j) % 3 == 0 else mat_outer)
            try:
                fo = bm.faces.new((outer_v[i][j], outer_v[i + 1][j], outer_v[i + 1][j + 1], outer_v[i][j + 1]))
                fo.material_index = m_face; fo.smooth = False
                for lp, uv in zip(fo.loops, uvs):
                    lp[uv_lay].uv = uv
            except ValueError:
                pass
            try:
                fi = bm.faces.new((inner_v[i][j], inner_v[i][j + 1], inner_v[i + 1][j + 1], inner_v[i + 1][j]))
                fi.material_index = mat_inner; fi.smooth = False
                for lp, uv in zip(fi.loops, uvs):
                    lp[uv_lay].uv = uv
            except ValueError:
                pass

    for j in range(nv - 1):
        for vs in ((outer_v[0][j], outer_v[0][j + 1], inner_v[0][j + 1], inner_v[0][j]),
                   (outer_v[-1][j + 1], outer_v[-1][j], inner_v[-1][j], inner_v[-1][j + 1])):
            try:
                f = bm.faces.new(vs); f.material_index = MAT_SLAG_IRON; f.smooth = False
            except ValueError:
                pass
    for i in range(nu - 1):
        for vs in ((outer_v[i + 1][0], outer_v[i][0], inner_v[i][0], inner_v[i + 1][0]),
                   (outer_v[i][nv - 1], outer_v[i + 1][nv - 1], inner_v[i + 1][nv - 1], inner_v[i][nv - 1])):
            try:
                f = bm.faces.new(vs); f.material_index = MAT_SLAG_IRON; f.smooth = False
            except ValueError:
                pass

def lock_exact_bbox(bm, x_half, y_min, y_max, z_min, z_max):
    if not bm.verts:
        return
    for v in bm.verts:
        v.co.x = max(-x_half, min(x_half, v.co.x))
        v.co.y = max(y_min, min(y_max, v.co.y))
        v.co.z = max(z_min, min(z_max, v.co.z))

    min(bm.verts, key=lambda v: v.co.x).co.x = -x_half
    max(bm.verts, key=lambda v: v.co.x).co.x =  x_half
    min(bm.verts, key=lambda v: v.co.y).co.y =  y_min
    max(bm.verts, key=lambda v: v.co.y).co.y =  y_max
    min(bm.verts, key=lambda v: v.co.z).co.z =  z_min
    max(bm.verts, key=lambda v: v.co.z).co.z =  z_max


# ==============================================================================
# SUB-TILE UV MAPPER, VOLCANIC ASH VERTEX BAKER & PART FINALIZER
# ==============================================================================
def _tri_wave01(val):
    m = val % 2.0
    return (2.0 - m) if m > 1.0 else m

def remap_bmesh_uvs_to_mutant_beast(bm):
    uv_lay = bm.loops.layers.uv.verify()
    for f in bm.faces:
        u0, u1, v0, v1 = MUTANT_BEAST_UV_TILES.get(f.material_index, MUTANT_BEAST_UV_TILES[MAT_ROUGH_BASALT])
        us = [lp[uv_lay].uv[0] for lp in f.loops]
        vs = [lp[uv_lay].uv[1] for lp in f.loops]
        if (max(us) - min(us) if us else 0.0) < 1e-4 and (max(vs) - min(vs) if vs else 0.0) < 1e-4:
            nx, ny, nz = abs(f.normal.x), abs(f.normal.y), abs(f.normal.z)
            for lp in f.loops:
                co = lp.vert.co
                if nz >= nx and nz >= ny:
                    ru, rv = co.x * 0.35, co.y * 0.35
                elif nx >= ny and nx >= nz:
                    ru, rv = co.y * 0.35, co.z * 0.35
                else:
                    ru, rv = co.x * 0.35, co.z * 0.35
                lp[uv_lay].uv = (u0 + _tri_wave01(ru) * (u1 - u0), v0 + _tri_wave01(rv) * (v1 - v0))
        else:
            for lp in f.loops:
                raw_u, raw_v = lp[uv_lay].uv[0], lp[uv_lay].uv[1]
                tu = raw_u if (0.0 <= raw_u <= 1.0) else _tri_wave01(raw_u)
                tv = raw_v if (0.0 <= raw_v <= 1.0) else _tri_wave01(raw_v)
                lp[uv_lay].uv = (u0 + tu * (u1 - u0), v0 + tv * (v1 - v0))

def bake_roblox_vertex_colors(me):
    if not BAKE_VERTEX_COLORS or len(me.polygons) == 0:
        return
    try:
        ca = me.color_attributes.new(name="Col", type='BYTE_COLOR', domain='CORNER')
        verts = me.vertices
        for poly in me.polygons:
            m_idx = poly.material_index
            (br, bg, bb, ba), _, _ = MAT_VIEWPORT_PROPS.get(m_idx, ((0.5, 0.5, 0.5, 1.0), 0.0, 0.5))
            is_glow = m_idx in (MAT_MOLTEN_ORANGE, MAT_FURNACE_GOLD)
            for l_idx in poly.loop_indices:
                v = verts[me.loops[l_idx].vertex_index]
                if is_glow:
                    pulse = 0.88 + 0.12 * noise3(v.co.x * 1.6, v.co.y * 1.6, v.co.z * 1.6)
                    ca.data[l_idx].color = (min(1.0, br * pulse), min(1.0, bg * pulse), min(1.0, bb * pulse), ba)
                else:
                    ash = fbm3(v.co.x * 1.1, v.co.y * 1.1, v.co.z * 1.1, octaves=2)
                    ao = max(0.50, min(1.18, 0.88 + 0.16 * v.normal.z + 0.20 * ash))
                    ca.data[l_idx].color = (min(1.0, br * ao), min(1.0, bg * ao), min(1.0, bb * ao), ba)
    except Exception:
        pass

def finalize_part_object(name, bm, collection, materials, out_list=None):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    remap_bmesh_uvs_to_mutant_beast(bm)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for m in materials:
        me.materials.append(m)
    bake_roblox_vertex_colors(me)
    obj = bpy.data.objects.new(name, me)
    collection.objects.link(obj)
    if out_list is not None:
        out_list.append(obj)
    return obj


# ==============================================================================
# PEMBANGUN 23 MESHPARTS CINDERGOLIATH V1.0 (RING 3 VOLCANIC APEX BOSS)
# ==============================================================================
def build_upper_torso(col, mats, out_list):
    """
    1. UpperTorso (Colossal Hunched Silverback Gorilla Volcano Thorax):
    - Membentang miring 40 derajat dari Waist (0, -0.45, 0.45) naik ke punuk bahu raksasa (Z = 5.25)!
    - FRONT VIEW: Lempeng dada pektoral basalt heksagonal yang terbelah oleh SUNGAI RETAKAN MAGMA
      BENTUK-Y (Blazing Y-Shaped Sternal Magma Fissure) + tulang rusuk tungku hangus berpendar!
    - DE-ARMORED VIEW: Otot hitam-merah terbakar, rusuk tungku terbuka, bisul-bisul magma (molten
      boils) di bahu/rusuk, & parit dorsal terbuka untuk Comp_SpineCore (FurnaceReactorCore)!
    """
    bm = bmesh.new()

    # 1. Massive Silverback Gorilla Thorax Core (scorched volcanic muscle & molten sub-crust)
    core_st = [
        (Vector((0.0, -0.52,  0.40)), (1.95, 1.45)),
        (Vector((0.0,  0.35,  1.55)), (2.55, 1.88)),
        (Vector((0.0,  1.35,  2.65)), (2.98, 2.15)),  # Colossal silverback chest & shoulder barrel!
        (Vector((0.0,  2.25,  3.35)), (2.78, 1.92)),
        (Vector((0.0,  3.05,  3.35)), (1.72, 1.32)),  # Forward-set gorilla neck socket
    ]
    c_pts = catmull_rom_chain([s[0] for s in core_st], 2)
    c_rads = []
    for idx in range(len(c_pts)):
        u = idx / (len(c_pts) - 1) * (len(core_st) - 1)
        i0 = min(len(core_st) - 2, int(u)); f = u - i0
        c_rads.append((core_st[i0][1][0] * (1 - f) + core_st[i0 + 1][1][0] * f,
                       core_st[i0][1][1] * (1 - f) + core_st[i0 + 1][1][1] * f))
    add_lofted_form(
        bm, c_pts, c_rads, mat_idx=MAT_CHARRED_FLESH, ventral_mat_idx=MAT_MOLTEN_ORANGE,
        sides=CFG['torso_sides'], squareness=0.32, dorsal_excavate=0.38,
        striation_amp=0.07, striation_freq=10.0, boil_amp=0.06, dome_caps=True, smooth=True
    )

    add_joint_socket_cuff(bm, JOINTS["Neck"], Vector((0, 0.92, 0.38)), rx=1.48, rz=1.18, length=0.58)

    # 2. BLAZING Y-SHAPED CHEST MAGMA RIVER + FRACTURED BASALT PECTORAL & ABDOMINAL PLATES (FRONT VIEW 1:1!)
    # Central blazing golden-orange magma sternum channel
    add_magma_vein(bm, [
        Vector((0.0, 0.15, -0.18)),
        Vector((0.0, 1.25,  0.48)),
        Vector((0.0, 2.35,  1.45)),
    ], radius=0.24, mat_idx=MAT_FURNACE_GOLD)

    for s in (-1.0, 1.0):
        # Upper Y-branches of molten magma splitting around the gorilla collarbones toward shoulders!
        add_magma_vein(bm, [
            Vector((0.0,      2.10, 1.25)),
            Vector((1.05 * s, 2.68, 2.02)),
            Vector((2.25 * s, 2.65, 2.65)),
        ], radius=0.16, mat_idx=MAT_FURNACE_GOLD)

        # Massive Fractured Hexagonal Basalt Pectoral Slab (framing the glowing Y-magma river!)
        add_hex_basalt_slab(
            bm, Vector((1.18 * s, 2.38, 1.48)),
            Vector((0.15 * s, 0.70, 0.70)), Vector((0.42 * s, 0.72, -0.55)),
            rx=0.96, ry=0.84, height=0.36, mat_top=MAT_ROUGH_BASALT, magma_skirt=True
        )
        # Upper Clavicle / Traps Basalt Slab
        add_hex_basalt_slab(
            bm, Vector((1.65 * s, 2.48, 3.05)),
            Vector((0.35 * s, 0.85, 0.35)), Vector((0.48 * s, 0.52, 0.70)),
            rx=0.78, ry=0.66, height=0.32, mat_top=MAT_ROUGH_BASALT, magma_skirt=True
        )
        # Lower Thoracic / Rib Basalt Plates with glowing magma cracks between them
        for rb_k in range(2):
            add_hex_basalt_slab(
                bm, Vector(((1.12 + 0.35 * rb_k) * s, 1.18 - 0.52 * rb_k, 0.42 + 0.25 * rb_k)),
                Vector((0, 0.72, 0.68)), Vector((0.62 * s, 0.55, -0.55)),
                rx=0.72, ry=0.58, height=0.28, mat_top=MAT_ROUGH_BASALT, magma_skirt=True
            )

        # 3. DE-ARMORED HORROR LAYER: Exposed Scorched Ribcage Bars & Glowing Magma Boils under Shoulder Armor!
        n_ribs = CFG['ribs']
        for r_i in range(n_ribs):
            ur = r_i / max(1, n_ribs - 1)
            yr = -0.10 + ur * 2.35
            zr = 1.15 + ur * 1.45
            w_r = 2.35 + 0.48 * math.sin(math.pi * (0.15 + 0.75 * ur))
            rib_pts = [
                Vector((0.75 * s, yr - 0.10, zr + 1.35)),
                Vector((w_r * 0.96 * s, yr + 0.08, zr + 0.45)),
                Vector((w_r * 1.02 * s, yr + 0.14, zr - 0.55)),
                Vector((1.35 * s, yr + 0.05, zr - 1.25)),
            ]
            add_lofted_form(bm, rib_pts, [(0.11, 0.08), (0.13, 0.09), (0.12, 0.08), (0.09, 0.07)],
                            mat_idx=MAT_SCORCHED_BONE, sides=4, cap_start=False, cap_end=False, smooth=False)

        # Glowing Molten Lava Boils / Blisters across upper lateral ribcage & dorsal shoulder muscle (DE-ARMORED VIEW!)
        for bx, by, bz, br in (
            (2.25 * s, 1.45, 3.65, 0.34),
            (2.58 * s, 0.65, 2.55, 0.30),
            (2.10 * s, 2.05, 4.15, 0.28),
        ):
            add_magma_boil(bm, Vector((bx, by, bz)), radius=br, normal=Vector((0.78 * s, 0.15, 0.60)))

        # Colossal Shoulder Musculature & Socket Cuff into FL_Hip / FR_Hip
        sh_pt = JOINTS["FR"]["Hip"] if s > 0 else JOINTS["FL"]["Hip"]
        add_joint_socket_cuff(bm, sh_pt, Vector((s, -0.10, -0.65)), rx=0.92, rz=0.88, length=0.62)
        add_muscle_bundle(bm, Vector((0.95 * s, 1.05, 4.35)), sh_pt + Vector((-0.10 * s, 0.0, 0.25)),
                          Vector((0.45 * s, -0.15, 0.45)), 0.72, 0.54, mat_idx=MAT_CHARRED_FLESH)

        # Exposed Dorsal Braided Bio-Cables flanking the central furnace trench (REAR VIEW!)
        add_clamped_biocable(bm, [
            Vector((0.78 * s, 2.45, 4.45)),
            Vector((0.96 * s, 1.05, 3.85)),
            Vector((0.82 * s, -0.42, 2.65)),
        ], radius=0.11)

    xh, ymin, ymax, zmin, zmax = JOINTS["UT_BBox"]
    lock_exact_bbox(bm, x_half=xh, y_min=ymin, y_max=ymax, z_min=zmin, z_max=zmax)

    return finalize_part_object("UpperTorso", bm, col, mats, out_list)


def build_lower_torso(col, mats, out_list):
    """
    2. LowerTorso (Volcanic Silverback Lumbar & Pelvis):
    - Pinggang & panggul raksasa berlapis sabuk batu basalt vulkanik retak dengan pendaran magma,
      serta parit 'Exposed Boxed Bio-Cables' di punggung bawah menuju pangkal ekor gada!
    """
    bm = bmesh.new()

    stations = [
        (Vector((0.0, -0.32,  0.52)), (1.92, 1.42)),
        (Vector((0.0, -1.25,  0.10)), (2.08, 1.52)),
        (Vector((0.0, -2.18, -0.22)), (2.32, 1.58)),  # Massive gorilla/rhino pelvic girdle
        (Vector((0.0, -2.85, -0.32)), (1.75, 1.24)),
        (Vector((0.0, -3.28, -0.36)), (1.18, 0.92)),
    ]
    pts = catmull_rom_chain([s[0] for s in stations], 2)
    rads = []
    for idx in range(len(pts)):
        u = idx / (len(pts) - 1) * (len(stations) - 1)
        i0 = min(len(stations) - 2, int(u)); f = u - i0
        rads.append((stations[i0][1][0] * (1 - f) + stations[i0 + 1][1][0] * f,
                     stations[i0][1][1] * (1 - f) + stations[i0 + 1][1][1] * f))
    add_lofted_form(
        bm, pts, rads, mat_idx=MAT_ROUGH_BASALT, ventral_mat_idx=MAT_CHARRED_FLESH,
        sides=CFG['torso_sides'], squareness=0.34,
        striation_amp=0.06, striation_freq=8.0, boil_amp=0.06, dome_caps=True, smooth=True
    )

    add_joint_socket_cuff(bm, JOINTS["Waist"], Vector((0, 0.85, 0.52)), rx=1.75, rz=1.32, length=0.52)
    add_joint_socket_cuff(bm, JOINTS["TailJoint"], Vector((0, -0.92, -0.38)), rx=1.08, rz=0.86, length=0.48)

    # Dorsal Lumbar Basalt Vertebra Saddles + Glowing Magma Spine Seams (REAR VIEW!)
    for k_b in range(3):
        yb = -0.95 - k_b * 0.78
        zb = 1.48 - k_b * 0.42
        add_hex_basalt_slab(
            bm, Vector((0.0, yb, zb)), Vector((0, 1, -0.45)), Vector((0, 0.42, 0.91)),
            rx=0.88 - 0.10 * k_b, ry=0.44, height=0.30, mat_top=MAT_ROUGH_BASALT, magma_skirt=True
        )

    for s in (-1.0, 1.0):
        # Exposed Braided Bio-Cables snaking down rear lumbar trench into Tail ('Exposed Bio-cables' REAR VIEW!)
        add_clamped_biocable(bm, [
            Vector((0.76 * s, -0.48, 1.85)),
            Vector((0.84 * s, -1.65, 1.15)),
            Vector((0.62 * s, -2.95, 0.25)),
        ], radius=0.10)
        add_magma_vein(bm, [
            Vector((0.48 * s, -0.55, 1.72)),
            Vector((0.55 * s, -1.75, 1.02)),
            Vector((0.42 * s, -2.92, 0.18)),
        ], radius=0.065)

        # Massive Fractured Basalt Hip / Belly Plates + De-Armored Magma Boils
        add_hex_basalt_slab(
            bm, Vector((1.78 * s, -1.45, 0.35)), Vector((0, 1, -0.2)), Vector((0.88 * s, -0.15, 0.45)),
            rx=0.72, ry=0.68, height=0.28, mat_top=MAT_ROUGH_BASALT, magma_skirt=True
        )
        add_magma_boil(bm, Vector((1.95 * s, -2.05, 0.55)), radius=0.26, normal=Vector((0.88 * s, -0.2, 0.42)))

        hip_pt = JOINTS["RR"]["Hip"] if s > 0 else JOINTS["RL"]["Hip"]
        add_joint_socket_cuff(bm, hip_pt, Vector((0.35 * s, 0.15, -0.92)), rx=0.84, rz=0.80, length=0.52)

    return finalize_part_object("LowerTorso", bm, col, mats, out_list)


def build_head(col, mats, out_list):
    """
    3. Head (Silverback Gorilla Basalt Skull + Stepped Crown Crest + Molten Slag Fangs):
    - 1:1 FRONT VIEW & DETACHED HEAD ARMOR:
      * Tengkorak gorila berat berahang kotak dengan 3 tingkat Mahkota Batu Basalt Sagittal Crest!
      * Alis batu basalt tebal menaungi celah mata OpticVisor, hidung gorila lebar berlubang besar,
        pelat pipi slag besi, retakan magma di pelipis, & taring bawah/atas slag besi berpendar!
    """
    bm = bmesh.new()

    # 1. Broad Silverback Gorilla Cranium & Muzzle Block
    skull_st = [
        (Vector((0.0, 2.75, 3.25)), (1.32, 1.10)),  # Thick gorilla neck root
        (Vector((0.0, 3.45, 3.55)), (1.52, 1.28)),  # Wide temporal cheek / jaw hinge
        (Vector((0.0, 4.18, 3.48)), (1.34, 1.12)),  # Supraorbital brow plane
        (Vector((0.0, 4.82, 3.10)), (1.06, 0.84)),  # Broad prognathic gorilla snout
        (Vector((0.0, 5.24, 2.92)), (0.82, 0.64)),  # Square upper lip / nostril muzzle
    ]
    s_pts = catmull_rom_chain([s[0] for s in skull_st], 2)
    s_rads = []
    for idx in range(len(s_pts)):
        u = idx / (len(s_pts) - 1) * (len(skull_st) - 1)
        i0 = min(len(skull_st) - 2, int(u)); f = u - i0
        s_rads.append((skull_st[i0][1][0] * (1 - f) + skull_st[i0 + 1][1][0] * f,
                       skull_st[i0][1][1] * (1 - f) + skull_st[i0 + 1][1][1] * f))
    add_lofted_form(bm, s_pts, s_rads, mat_idx=MAT_ROUGH_BASALT, sides=10,
                    squareness=0.46, boil_amp=0.06, dome_caps=True, smooth=False)

    # 2. ICONIC 3-TIER STEPPED SILVERBACK SAGITTAL BASALT CROWN CREST ('DETACHED HEAD ARMOR' + FRONT VIEW!)
    crown_tiers = [
        (Vector((0.0, 3.48, 4.78)), 1.04, 0.92, 0.46),
        (Vector((0.0, 3.58, 5.22)), 0.78, 0.74, 0.42),
        (Vector((0.0, 3.64, 5.60)), 0.52, 0.54, 0.36),
    ]
    for c_pos, rx, ry, h_c in crown_tiers:
        add_hex_basalt_slab(bm, c_pos, Vector((0, 1, -0.15)), Vector((0, 0.15, 0.99)),
                            rx=rx, ry=ry, height=h_c, mat_top=MAT_ROUGH_BASALT,
                            mat_side=MAT_SLAG_IRON, magma_skirt=True)

    # Heavy Overhanging Scowling Gorilla Basalt Brow Ridge (frames top of OpticVisor!)
    brow_arch = [
        Vector((-1.16, 4.18, 3.92)),
        Vector((-0.58, 4.46, 4.08)),
        Vector(( 0.00, 4.54, 4.02)),
        Vector(( 0.58, 4.46, 4.08)),
        Vector(( 1.16, 4.18, 3.92)),
    ]
    add_lofted_form(bm, brow_arch, [(0.26, 0.22), (0.30, 0.25), (0.28, 0.24), (0.30, 0.25), (0.26, 0.22)],
                    mat_idx=MAT_ROUGH_BASALT, sides=6, squareness=0.55, dome_caps=True, smooth=False)
    # Recessed Dark Iron Orbital Visor Cavity right below the brow!
    add_crisp_box(bm, Vector((0.0, 4.42, 3.68)), Vector((0, 1, 0)), Vector((0, 0, 1)),
                  1.58, 0.36, 0.34, MAT_CARBON_ASH)

    # Gorilla Broad Flared Nostrils Hood on Upper Snout (FRONT VIEW 1:1!)
    for s in (-1.0, 1.0):
        n_c = Vector((0.26 * s, 5.08, 3.24))
        add_lofted_form(bm, [n_c - Vector((0, 0.22, 0.05)), n_c + Vector((0, 0.10, -0.04))],
                        [(0.24, 0.26), (0.20, 0.22)], mat_idx=MAT_ROUGH_BASALT,
                        end_mat_idx=MAT_CARBON_ASH, sides=6, smooth=False)

        # Craggy Slag-Iron Cheek / Jaw-Guard Armor Plates ('DETACHED HEAD ARMOR') + Temple Magma Cracks!
        add_hex_basalt_slab(
            bm, Vector((1.38 * s, 3.72, 3.32)), Vector((0, 1, -0.2)), Vector((0.92 * s, 0.20, 0.32)),
            rx=0.58, ry=0.66, height=0.28, mat_top=MAT_SLAG_IRON, magma_skirt=True
        )
        add_magma_boil(bm, Vector((1.22 * s, 3.35, 4.12)), radius=0.18, normal=Vector((0.82 * s, 0.1, 0.55)))

    # 3. Massive Square Gorilla Basalt Lower Jaw (Mandible) + Molten-Slag Underbite Tusks & Fangs!
    j_pts = [
        Vector((0.0, 3.25, 2.55)),
        Vector((0.0, 4.05, 2.22)),
        Vector((0.0, 4.86, 2.15)),
        Vector((0.0, 5.34, 2.24)),
    ]
    j_rads = [(1.28, 0.48), (1.22, 0.50), (1.02, 0.46), (0.86, 0.42)]
    add_lofted_form(bm, j_pts, j_rads, mat_idx=MAT_ROUGH_BASALT, ventral_mat_idx=MAT_SLAG_IRON,
                    sides=8, squareness=0.58, dome_caps=True, smooth=False)
    # Glowing Molten Throat / Inner Mouth Magma Maw!
    add_lofted_form(bm, [Vector((0.0, 3.65, 2.58)), Vector((0.0, 4.65, 2.52)), Vector((0.0, 5.15, 2.48))],
                    [(0.82, 0.16), (0.72, 0.14), (0.54, 0.10)],
                    mat_idx=MAT_MOLTEN_ORANGE, sides=6, dome_caps=True, smooth=True)

    for s in (-1.0, 1.0):
        # Colossal Lower Gorilla Underbite Slag-Iron Canine Tusks jutting outside upper lip!
        add_slag_spike(bm, Vector((0.66 * s, 5.10, 2.38)),
                       Vector((0.14 * s, 0.22, 0.96)), Vector((-0.08 * s, -0.25, 0.0)),
                       length=0.62, rx_base=0.13, rz_base=0.15, mat_idx=MAT_SCORCHED_BONE, segs=4, magma_root=True)
        # Upper Canine Slag Fangs + 3 Inner Jagged Incisors
        add_slag_spike(bm, Vector((0.56 * s, 5.02, 2.74)),
                       Vector((0.10 * s, 0.16, -0.98)), Vector((0.0, -0.22, 0.0)),
                       length=0.48, rx_base=0.11, rz_base=0.13, mat_idx=MAT_SCORCHED_BONE, segs=4, magma_root=True)
        for inc_i in range(3):
            xi = (0.12 + inc_i * 0.15) * s
            add_slag_spike(bm, Vector((xi, 5.25 - 0.03 * inc_i, 2.36)), Vector((0.0, 0.15, 0.98)), Vector((0, -0.1, 0)),
                           length=0.28, rx_base=0.062, rz_base=0.072, mat_idx=MAT_SCORCHED_BONE, segs=3)
            add_slag_spike(bm, Vector((xi, 5.19 - 0.03 * inc_i, 2.76)), Vector((0.0, 0.15, -0.98)), Vector((0, -0.1, 0)),
                           length=0.25, rx_base=0.058, rz_base=0.068, mat_idx=MAT_SCORCHED_BONE, segs=3)
        # Rear Molar Jagged Slag Teeth along Jaw Sides (visible in De-Armored Roaring Profile!)
        for mol_i in range(3):
            ym = 4.15 + mol_i * 0.30
            add_slag_spike(bm, Vector((0.78 * s, ym, 2.34)), Vector((0.12 * s, 0.08, 0.98)), Vector((0, -0.1, 0)),
                           length=0.30, rx_base=0.075, rz_base=0.085, mat_idx=MAT_SCORCHED_BONE, segs=3)
            add_slag_spike(bm, Vector((0.76 * s, ym + 0.08, 2.78)), Vector((0.10 * s, 0.08, -0.98)), Vector((0, -0.1, 0)),
                           length=0.28, rx_base=0.070, rz_base=0.080, mat_idx=MAT_SCORCHED_BONE, segs=3)

    return finalize_part_object("Head", bm, col, mats, out_list)


def build_optic_visor(col, mats, out_list):
    """
    4. OpticVisor (Blazing Furnace-Slit Gorilla Visor — Otomatis Enum.Material.Neon di Roblox!):
    - Celah mata bara api menyala merah-oranye-emas terang menyatu tajam dalam bentuk V-datar
      di bawah alis batu dahi (1:1 FRONT VIEW Concept Art!) + 2 celah bara pelipis!
    """
    bm = bmesh.new()

    visor_pts = [
        Vector((-0.78, 4.34, 3.74)),
        Vector((-0.42, 4.54, 3.68)),
        Vector(( 0.00, 4.60, 3.65)),
        Vector(( 0.42, 4.54, 3.68)),
        Vector(( 0.78, 4.34, 3.74)),
    ]
    visor_rads = [(0.045, 0.038), (0.095, 0.076), (0.072, 0.056), (0.095, 0.076), (0.045, 0.038)]
    add_lofted_form(bm, visor_pts, visor_rads, mat_idx=MAT_FURNACE_GOLD, sides=6,
                    squareness=0.45, dome_caps=True, smooth=True)

    # Secondary Temple Furnace Slits (visible on De-Armored / Side Skull!)
    for s in (-1.0, 1.0):
        t_pts = [Vector((0.96 * s, 4.10, 3.76)), Vector((1.18 * s, 3.78, 3.82))]
        add_lofted_form(bm, t_pts, [(0.045, 0.035), (0.032, 0.026)],
                        mat_idx=MAT_FURNACE_GOLD, sides=5, dome_caps=True, smooth=True)

    return finalize_part_object("OpticVisor", bm, col, mats, out_list)


def build_tail(col, mats, out_list):
    """
    5. Tail (Heavy Articulated Basalt-Slag War-Club / Mace Tail):
    - 1:1 REAR VIEW & TOP VIEW + Spec Section 4A/6B ('Tail-Club Sweep'):
      * Ekor pendek-tebal berotot dengan 6 ruas pelana 'Cybernetic/Organic Tail Linkages',
        2 kabel bio-ash samping, celah bara magma, & ujung GADA/PALU BATU SLAG BESI BERDURI!
    """
    bm = bmesh.new()
    base = JOINTS["TailJoint"]  # (0.0, -3.10, -0.35)

    ctrl = [
        base + Vector((0.0, 0.12, 0.0)),
        Vector((0.0, -4.15, -1.10)),
        Vector((0.0, -5.25, -1.95)),
        Vector((0.0, -6.25, -2.55)),
        Vector((0.0, -6.95, -2.75)),
    ]
    pts = catmull_rom_chain(ctrl, subdivisions=max(2, CFG['tail_segs'] // 4))
    n_p = len(pts)
    rads = []
    for i in range(n_p):
        t = i / max(1, n_p - 1)
        # Tapers slightly mid-shaft then swells into a heavy slag-stone mace club at t = 0.82..0.95!
        club_swell = 0.36 * math.exp(-(((t - 0.84) / 0.12) ** 2.0))
        rx = max(0.14, 0.96 * ((1.0 - t * 0.62) ** 0.75) + club_swell)
        rz = max(0.14, 0.82 * ((1.0 - t * 0.62) ** 0.75) + club_swell * 0.88)
        rads.append((rx, rz))

    add_lofted_form(
        bm, pts, rads, mat_idx=MAT_CHARRED_FLESH, ventral_mat_idx=MAT_MOLTEN_ORANGE,
        sides=10, squareness=0.34, rib_amp=0.06, rib_freq=14.0,
        cap_start=True, dome_caps=True, taper_to_tip=True, smooth=True
    )

    # 1. 6 Articulated Dorsal Basalt & Slag-Iron Tail Linkage Saddles ('Cybernetic/Organic Tail Linkages'!)
    n_links = CFG['tail_links']
    cable_l, cable_r = [], []
    for lk_i in range(n_links):
        ul = 0.06 + (lk_i / max(1, n_links - 1)) * 0.64
        idx = min(n_p - 2, int(ul * (n_p - 1)))
        p_c = pts[idx]
        rx_c, rz_c = rads[idx]
        t_dir = (pts[idx + 1] - pts[max(0, idx - 1)]).normalized()
        up_n = Vector((0, -t_dir.z, t_dir.y)).normalized()

        add_hex_basalt_slab(
            bm, p_c + up_n * (rz_c * 0.88), -t_dir, up_n,
            rx=rx_c * 1.02, ry=0.36, height=0.24,
            mat_top=MAT_ROUGH_BASALT, mat_side=MAT_SLAG_IRON, magma_skirt=True
        )
        cable_l.append(p_c + Vector((-rx_c * 0.95, 0.0, 0.08)))
        cable_r.append(p_c + Vector(( rx_c * 0.95, 0.0, 0.08)))

    add_clamped_biocable(bm, cable_l, radius=0.072)
    add_clamped_biocable(bm, cable_r, radius=0.072)

    # 2. Heavy Slag-Iron & Basalt Anvil Mace-Head at Distal Tail Tip (t ~ 0.84)
    club_idx = min(n_p - 2, int(0.84 * (n_p - 1)))
    club_c = pts[club_idx]
    t_ax = (pts[min(n_p - 1, club_idx + 1)] - pts[max(0, club_idx - 1)]).normalized()
    u_ax, v_ax = safe_ortho(t_ax)
    for k_sp in range(6):
        ang = (2.0 * math.pi * k_sp) / 6.0
        rad_dir = (u_ax * math.cos(ang) + v_ax * math.sin(ang)).normalized()
        add_hex_basalt_slab(
            bm, club_c + rad_dir * 0.72, t_ax, rad_dir,
            rx=0.44, ry=0.48, height=0.36,
            mat_top=MAT_SLAG_IRON, mat_side=MAT_ROUGH_BASALT, magma_skirt=True
        )

    return finalize_part_object("Tail", bm, col, mats, out_list)


def build_gorilla_upper_arm(col, mats, out_list, leg_key):
    """
    6 & 7. FL_UpperLeg / FR_UpperLeg (Colossal Gorilla Bicep/Deltoid + Cracked Basalt & Magma Veins):
    """
    bm = bmesh.new()
    hip, knee = JOINTS[leg_key]["Hip"], JOINTS[leg_key]["Knee"]
    s = 1.0 if hip.x > 0 else -1.0
    limb_ax = (knee - hip).normalized()

    add_joint_socket_cuff(bm, hip, limb_ax, rx=0.88, rz=0.84, length=0.54)
    add_joint_socket_cuff(bm, knee, limb_ax, rx=0.78, rz=0.76, length=0.48)

    # Colossal Gorilla Upper Arm Muscle Core + Blazing Magma Crevice Arteries
    add_muscle_bundle(bm, hip, knee, Vector(( 0.42 * s,  0.38, 0.15)), 0.96, 0.92, mat_idx=MAT_CHARRED_FLESH)
    add_muscle_bundle(bm, hip, knee, Vector(( 0.46 * s, -0.36, 0.05)), 0.88, 0.84, mat_idx=MAT_ROUGH_BASALT)
    add_muscle_bundle(bm, hip, knee, Vector((-0.24 * s,  0.04, -0.10)), 0.74, 0.70, mat_idx=MAT_CHARRED_FLESH)

    # Glowing Molten Magma River snaking down outer bicep crevices (FRONT VIEW & DE-ARMORED VIEW!)
    add_magma_vein(bm, [
        hip + Vector((0.55 * s, 0.35, -0.25)),
        hip.lerp(knee, 0.50) + Vector((0.88 * s, 0.48, 0.0)),
        knee + Vector((0.58 * s, 0.32, 0.20)),
    ], radius=0.11, mat_idx=MAT_MOLTEN_ORANGE)

    # 4 Interlocking Hexagonal Basalt Boulder Plates + De-Armored Lava Boils!
    for k in range(4):
        uk = 0.18 + k * 0.22
        ang_off = 0.35 if (k % 2 == 0) else -0.32
        nrm = Vector((0.86 * s, ang_off, 0.24)).normalized()
        p_slab = hip.lerp(knee, uk) + nrm * 0.68
        add_hex_basalt_slab(bm, p_slab, limb_ax, nrm, rx=0.62, ry=0.54, height=0.28,
                            mat_top=(MAT_SLAG_IRON if k == 1 else MAT_ROUGH_BASALT), magma_skirt=True)

    add_magma_boil(bm, hip.lerp(knee, 0.36) + Vector((0.74 * s, 0.52, 0.12)),
                   radius=0.24, normal=Vector((0.75 * s, 0.62, 0.15)))

    return finalize_part_object(f"{leg_key}_UpperLeg", bm, col, mats, out_list)


def build_gorilla_forearm(col, mats, out_list, leg_key):
    """
    8 & 9. FL_LowerLeg / FR_LowerLeg (Massive Crusher Forearm + Jagged Slag-Basalt Siege Bracers):
    """
    bm = bmesh.new()
    knee, ankle = JOINTS[leg_key]["Knee"], JOINTS[leg_key]["Ankle"]
    s = 1.0 if knee.x > 0 else -1.0
    limb_ax = (ankle - knee).normalized()

    add_joint_socket_cuff(bm, knee, limb_ax, rx=0.78, rz=0.75, length=0.46)
    add_joint_socket_cuff(bm, ankle, limb_ax, rx=0.82, rz=0.78, length=0.46)

    # Silverback Forearms are WIDER & HEAVIER than biceps for seismic Ground Slam!
    add_muscle_bundle(bm, knee, ankle, Vector(( 0.36 * s,  0.42, 0.05)), 1.02, 0.96, mat_idx=MAT_ROUGH_BASALT)
    add_muscle_bundle(bm, knee, ankle, Vector(( 0.32 * s, -0.38, 0.00)), 0.92, 0.88, mat_idx=MAT_CHARRED_FLESH)
    add_muscle_bundle(bm, knee, ankle, Vector((-0.26 * s,  0.06, 0.00)), 0.78, 0.74, mat_idx=MAT_ROUGH_BASALT)

    # Blazing Vertical Magma Fissure down the Front-Outer Forearm Bracer (FRONT VIEW 1:1!)
    add_magma_vein(bm, [
        knee + Vector((0.52 * s, 0.45, -0.20)),
        knee.lerp(ankle, 0.52) + Vector((0.76 * s, 0.66, 0.0)),
        ankle + Vector((0.56 * s, 0.50, 0.18)),
    ], radius=0.12, mat_idx=MAT_FURNACE_GOLD)

    # Heavy Overlapping Tectonic Basalt & Slag-Iron Gauntlet Crags + Jagged Elbow Spire!
    for k in range(4):
        uk = 0.20 + k * 0.22
        for side_y in (-0.48, 0.52):
            nrm = Vector((0.78 * s, side_y, 0.10)).normalized()
            add_hex_basalt_slab(
                bm, knee.lerp(ankle, uk) + nrm * 0.72, limb_ax, nrm,
                rx=0.56, ry=0.50, height=0.30,
                mat_top=(MAT_SLAG_IRON if (k + (1 if side_y > 0 else 0)) % 2 == 0 else MAT_ROUGH_BASALT),
                magma_skirt=True
            )

    # Swept-Back Volcanic Slag Elbow Spike
    add_slag_spike(bm, knee + Vector((0.35 * s, -0.58, 0.18)),
                   Vector((0.32 * s, -0.82, 0.46)), Vector((0, -0.5, 0.8)),
                   length=0.85, rx_base=0.26, rz_base=0.32, mat_idx=MAT_SLAG_IRON, segs=4, magma_root=True)

    return finalize_part_object(f"{leg_key}_LowerLeg", bm, col, mats, out_list)


def build_knuckle_walker_fist(col, mats, out_list, leg_key):
    """
    10 & 11. FL_Foot / FR_Foot (Colossal Curled Gorilla Knuckle-Walking Stone Fist):
    - 1:1 FRONT VIEW & BOTTOM WIREFRAME:
      * Kepalan tangan gorila raksasa bertumpu pada 4 buku jari batu basalt tebal yang
        melengkung ke dalam di atas tanah (GroundZ = -5.66) + ibu jari batu di sisi dalam,
        dengan pendaran magma di sela buku-buku jari!
    """
    bm = bmesh.new()
    ankle = JOINTS[leg_key]["Ankle"]
    s = 1.0 if ankle.x > 0 else -1.0
    ground_z = JOINTS["GroundZ"]  # -5.66

    # Massive Metacarpal Back-of-Hand Block pitching forward from wrist
    hand_c = Vector((ankle.x, ankle.y + 0.32, ground_z + 0.62))
    add_lofted_form(bm, [ankle, hand_c], [(0.78, 0.68), (0.98, 0.54)],
                    mat_idx=MAT_ROUGH_BASALT, sides=8, squareness=0.55, dome_caps=True, smooth=False)
    add_hex_basalt_slab(bm, hand_c + Vector((0.08 * s, 0.12, 0.34)),
                        Vector((0, 1, -0.25)), Vector((0.15 * s, 0.32, 0.93)),
                        rx=0.84, ry=0.62, height=0.26, mat_top=MAT_SLAG_IRON, magma_skirt=True)

    # 4 Curled Knuckle-Walking Gorilla Fingers (Proximal Phalanx -> Grounded Middle Knuckle Block -> Curled Under Tip!)
    for f_i, x_off in enumerate((-0.66, -0.22, 0.22, 0.66)):
        y_reach = 0.64 + (0.12 if f_i in (1, 2) else 0.0)
        k_top = Vector((ankle.x + x_off * 0.92, hand_c.y + y_reach * 0.55, ground_z + 0.64))
        k_mid = Vector((ankle.x + x_off,        hand_c.y + y_reach,        ground_z + 0.24))  # Weight-bearing knuckle!
        k_tuck = Vector((ankle.x + x_off * 0.95, hand_c.y + 0.16,          ground_z + 0.10))  # Curled under palm!

        add_lofted_form(
            bm, [k_top, k_mid, k_tuck],
            [(0.22, 0.22), (0.25, 0.24), (0.18, 0.16)],
            mat_idx=MAT_ROUGH_BASALT, seg_materials=[MAT_ROUGH_BASALT, MAT_SLAG_IRON],
            sides=6, squareness=0.52, dome_caps=True, smooth=False
        )
        # Heavy Basalt Knuckle Armor Cap resting right down onto GroundZ = -5.66!
        add_crisp_box(bm, Vector((k_mid.x, k_mid.y, ground_z + 0.16)),
                      Vector((0, 1, 0)), Vector((0, 0, 1)),
                      0.40, 0.46, 0.32, MAT_ROUGH_BASALT, top_mat=MAT_MOLTEN_ORANGE)

    # Heavy Lateral Tucked Gorilla Thumb on Inner Side (-s)
    th_root = hand_c + Vector((-0.82 * s, -0.05, -0.10))
    th_tip  = Vector((ankle.x - 1.02 * s, hand_c.y + 0.34, ground_z + 0.14))
    add_lofted_form(bm, [th_root, th_tip], [(0.26, 0.24), (0.20, 0.18)],
                    mat_idx=MAT_ROUGH_BASALT, sides=6, squareness=0.45, dome_caps=True, smooth=False)
    add_slag_spike(bm, th_tip, Vector((-0.25 * s, 0.85, -0.45)), Vector((0, 0, -1)),
                   length=0.32, rx_base=0.14, rz_base=0.12, mat_idx=MAT_SCORCHED_BONE, segs=3)

    for v in bm.verts:
        if v.co.z < ground_z:
            v.co.z = ground_z
    min(bm.verts, key=lambda v: v.co.z).co.z = ground_z

    return finalize_part_object(f"{leg_key}_Foot", bm, col, mats, out_list)


def build_pillar_rear_thigh(col, mats, out_list, leg_key):
    """
    12 & 13. RL_UpperLeg / RR_UpperLeg (Short Ultra-Thick Rhino/Mammoth Stone Pillar Thigh):
    """
    bm = bmesh.new()
    hip, knee = JOINTS[leg_key]["Hip"], JOINTS[leg_key]["Knee"]
    s = 1.0 if hip.x > 0 else -1.0
    limb_ax = (knee - hip).normalized()

    add_joint_socket_cuff(bm, hip, limb_ax, rx=0.82, rz=0.78, length=0.48)
    add_joint_socket_cuff(bm, knee, limb_ax, rx=0.74, rz=0.72, length=0.44)

    add_muscle_bundle(bm, hip, knee, Vector(( 0.34 * s,  0.34, 0.08)), 0.92, 0.90, mat_idx=MAT_ROUGH_BASALT)
    add_muscle_bundle(bm, hip, knee, Vector(( 0.36 * s, -0.34, 0.02)), 0.86, 0.84, mat_idx=MAT_CHARRED_FLESH)

    add_magma_vein(bm, [
        hip + Vector((0.48 * s, -0.15, -0.15)),
        hip.lerp(knee, 0.5) + Vector((0.78 * s, 0.10, 0.0)),
        knee + Vector((0.45 * s, 0.25, 0.12)),
    ], radius=0.095, mat_idx=MAT_MOLTEN_ORANGE)

    for k in range(3):
        uk = 0.24 + k * 0.26
        nrm = Vector((0.88 * s, 0.25 - 0.25 * k, 0.18)).normalized()
        add_hex_basalt_slab(bm, hip.lerp(knee, uk) + nrm * 0.64, limb_ax, nrm,
                            rx=0.58, ry=0.52, height=0.26, mat_top=MAT_ROUGH_BASALT, magma_skirt=True)

    return finalize_part_object(f"{leg_key}_UpperLeg", bm, col, mats, out_list)


def build_pillar_rear_shin(col, mats, out_list, leg_key):
    """
    14 & 15. RL_LowerLeg / RR_LowerLeg (Stone Pillar Calf + Internal Magma Artery for De-Armored State):
    """
    bm = bmesh.new()
    knee, ankle = JOINTS[leg_key]["Knee"], JOINTS[leg_key]["Ankle"]
    s = 1.0 if knee.x > 0 else -1.0
    limb_ax = (ankle - knee).normalized()

    add_joint_socket_cuff(bm, knee, limb_ax, rx=0.72, rz=0.70, length=0.42)
    add_joint_socket_cuff(bm, ankle, limb_ax, rx=0.74, rz=0.72, length=0.42)

    add_muscle_bundle(bm, knee, ankle, Vector(( 0.26 * s,  0.28, 0.0)), 0.82, 0.80, mat_idx=MAT_ROUGH_BASALT)
    add_muscle_bundle(bm, knee, ankle, Vector((-0.20 * s, -0.24, 0.0)), 0.74, 0.72, mat_idx=MAT_CHARRED_FLESH)

    # Exposed Internal Glowing Magma Calf Artery (revealed brightly when BasaltGreavePlate shatters!)
    add_magma_vein(bm, [
        knee + Vector((0.10 * s, -0.42, -0.10)),
        knee.lerp(ankle, 0.5) + Vector((0.16 * s, -0.52, 0.0)),
        ankle + Vector((0.10 * s, -0.44, 0.10)),
    ], radius=0.095, mat_idx=MAT_FURNACE_GOLD)

    # Front Kneecap / Shin Basalt Slab
    f_nrm = Vector((0.35 * s, 0.92, 0.10)).normalized()
    add_hex_basalt_slab(bm, knee.lerp(ankle, 0.45) + f_nrm * 0.58, limb_ax, f_nrm,
                        rx=0.52, ry=0.58, height=0.24, mat_top=MAT_ROUGH_BASALT, magma_skirt=True)

    return finalize_part_object(f"{leg_key}_LowerLeg", bm, col, mats, out_list)


def build_pillar_rear_foot(col, mats, out_list, leg_key):
    """
    16 & 17. RL_Foot / RR_Foot (Broad Elephant / Rhino Volcanic Stone Pillar Foot at GroundZ = -5.66):
    """
    bm = bmesh.new()
    ankle = JOINTS[leg_key]["Ankle"]
    s = 1.0 if ankle.x > 0 else -1.0
    ground_z = JOINTS["GroundZ"]  # -5.66

    foot_base = Vector((ankle.x, ankle.y + 0.28, ground_z + 0.22))
    add_lofted_form(bm, [ankle, foot_base], [(0.76, 0.74), (0.98, 0.92)],
                    mat_idx=MAT_ROUGH_BASALT, sides=10, squareness=0.38, dome_caps=True, smooth=False)

    # Flat Heavy Basalt Pillar Sole Pad at GroundZ = -5.66
    add_crisp_box(bm, Vector((foot_base.x, foot_base.y, ground_z + 0.12)),
                  Vector((0, 1, 0)), Vector((0, 0, 1)),
                  1.76, 1.84, 0.24, MAT_ROUGH_BASALT, top_mat=MAT_MOLTEN_ORANGE)

    # Craggy Dorsal Instep Basalt Armor Slab + Glowing Magma Ankle Crack!
    add_hex_basalt_slab(bm, foot_base + Vector((0.0, 0.25, 0.42)), Vector((0, 1, -0.3)), Vector((0.1 * s, 0.35, 0.93)),
                        rx=0.72, ry=0.58, height=0.24, mat_top=MAT_ROUGH_BASALT, mat_side=MAT_SLAG_IRON, magma_skirt=True)
    # 4 Thick Blunt Rhino/Elephant Slag-Stone Toenail Hooves around the Front Arc!
    for t_i, ang in enumerate((-0.72, -0.24, 0.24, 0.72)):
        tx = foot_base.x + math.sin(ang) * 0.84
        ty = foot_base.y + math.cos(ang) * 0.88
        t_pos = Vector((tx, ty, ground_z + 0.22))
        t_fwd = Vector((math.sin(ang), math.cos(ang), -0.35)).normalized()
        add_crisp_box(bm, t_pos, t_fwd, Vector((0, 0, 1)),
                      0.36, 0.42, 0.34, MAT_SCORCHED_BONE, top_mat=MAT_SLAG_IRON)

    for v in bm.verts:
        if v.co.z < ground_z:
            v.co.z = ground_z
    min(bm.verts, key=lambda v: v.co.z).co.z = ground_z

    return finalize_part_object(f"{leg_key}_Foot", bm, col, mats, out_list)


def build_slag_shoulder_plate(col, mats, out_list, is_right=False):
    """
    18 & 19. Comp_LeftArmorPlate & Comp_RightArmorPlate ('SlagShoulderPlate L/R' — Anti-Bullet Armor!):
    - 1:1 TOP VIEW (DORSAL), FRONT/REAR VIEW & DETACHED ARMOR PLATING:
      * Mantel perisai kerak slag besi & lempeng basalt heksagonal raksasa di bahu kiri & kanan!
      * Sengaja berjarak di X = ±0.58 pada garis punggung atas sehingga parit tengah Comp_SpineCore
        (FurnaceReactorCore) menyala terang di antaranya, sementara bahu luar menjulang sampai
        Z = +6.94 (Total Height = 12.60 stud) & melebar ke X = ±4.13 (Shoulder Span = 8.26 stud)!
    """
    bm = bmesh.new()
    s = 1.0 if is_right else -1.0
    exp_v = Vector((s * EXPLODED_COMP_OFFSET * 0.95, 0.0, EXPLODED_COMP_OFFSET * 0.75))

    nu, nv = CFG['armor_u'], CFG['armor_v']
    grid = []
    for i in range(nu):
        u = i / (nu - 1)
        y = -0.55 + u * 3.85  # Spans Y = -0.55 to +3.30 over entire massive gorilla shoulder & upper back!
        arch_u = math.sin(math.pi * (0.12 + 0.78 * u))
        row = []
        for j in range(nv):
            v = j / (nv - 1)  # 0 = inner dorsal spine rim (X = ±0.56), 1 = outer lateral shoulder skirt (X = ±3.52)
            x_mag = 0.56 + v * (2.54 + 0.42 * arch_u)
            # Peaks high over the silverback trapezius/deltoid crest (Z up to ~6.65 + crags -> 6.94!), then drapes down outer shoulder!
            crest_curve = math.sin(math.pi * min(1.0, v * 0.92 + 0.12))
            z = 4.55 + 1.45 * arch_u * crest_curve - (v ** 1.75) * 2.15
            row.append(Vector((s * x_mag, y, z)) + exp_v)
        grid.append(row)

    add_tectonic_shell_plate(
        bm, grid, outward_hint=Vector((0.52 * s, 0.05, 0.85)), thickness=0.30,
        mat_outer=MAT_SLAG_IRON, mat_inner=MAT_CARBON_ASH,
        ridge_rows=(1, nu // 2, nu - 2), magma_seam_cols=(nv // 2,),
        crag_seed=(17 if is_right else 31)
    )

    # Superimposed Craggy Hexagonal Basalt & Slag Crown Spires peaking at Z = +6.94 (12.60 studs from -5.66!)
    spires = [
        (Vector((1.55 * s, 1.85, 6.22)), Vector((0.32 * s, 0.05, 0.94)), 0.88, 0.82, 0.68),
        (Vector((2.28 * s, 1.35, 5.72)), Vector((0.55 * s, 0.00, 0.83)), 0.82, 0.76, 0.56),
        (Vector((1.42 * s, 0.45, 5.68)), Vector((0.35 * s, -0.20, 0.91)), 0.76, 0.70, 0.50),
        (Vector((2.88 * s, 2.05, 4.35)), Vector((0.86 * s, 0.15, 0.48)), 0.68, 0.64, 0.40),
        (Vector((2.65 * s, 0.65, 4.45)), Vector((0.82 * s, -0.15, 0.55)), 0.66, 0.62, 0.38),
    ]
    for sp_c, sp_n, rx, ry, h_s in spires:
        add_hex_basalt_slab(bm, sp_c + exp_v, Vector((0, 1, 0)), sp_n,
                            rx=rx, ry=ry, height=h_s,
                            mat_top=MAT_ROUGH_BASALT, mat_side=MAT_SLAG_IRON, magma_skirt=True)

    # Dark Forged Iron Anchor Clamps along the inner dorsal spine border
    for yc in (0.15, 1.25, 2.35):
        add_crisp_box(bm, Vector((0.66 * s, yc, 5.25)) + exp_v, Vector((0, 1, 0)), Vector((0.2 * s, 0, 1)),
                      0.26, 0.42, 0.24, MAT_DARK_IRON)

    name = "Comp_RightArmorPlate" if is_right else "Comp_LeftArmorPlate"
    return finalize_part_object(name, bm, col, mats, out_list)


def build_furnace_spine_core(col, mats, out_list):
    """
    20. Comp_SpineCore ('FurnaceReactorCore' — Tier 3 Primary Weakpoint -> Drops ApexFurnaceCore_T3):
    - 1:1 REAR VIEW, TOP VIEW (DORSAL) & HZD Fireclaw Chest/Back Furnace Spec:
      * Kolom Reaktor Tungku Magma Pijar (RGB ~ 255, 196, 64) sepanjang parit tengah punggung atas
        (Y = -0.35 s/d +2.55, Z = 4.45 s/d 6.15) yang dikurung 8 sekat rusuk baja tungku hitam,
        TERHUBUNG menembus ke Inti Jantung Tungku Dada sehingga begitu SlagShoulderPlate hancur,
        inti tungku ini terbuka lebar dari depan-samping maupun punggung atas!
    """
    bm = bmesh.new()
    exp_v = Vector((0.0, 0.0, EXPLODED_COMP_OFFSET * 0.55))

    # 1. Blazing Dorsal Spine Reactor Column (1:1 Rear View & Top Dorsal View!)
    dorsal_pts = [
        Vector((0.0, -0.38, 3.65)) + exp_v,
        Vector((0.0,  0.55, 4.85)) + exp_v,
        Vector((0.0,  1.58, 5.62)) + exp_v,
        Vector((0.0,  2.55, 5.45)) + exp_v,
    ]
    add_lofted_form(
        bm, dorsal_pts, [(0.36, 0.34), (0.48, 0.46), (0.50, 0.48), (0.36, 0.34)],
        mat_idx=MAT_FURNACE_GOLD, sides=8, rib_amp=0.14, rib_freq=14.0, dome_caps=True, smooth=True
    )

    # Segmented Dark-Iron Reactor Containment Ribs & Glowing Furnace Chambers along Dorsal Trench!
    n_ch = CFG['core_chambers']
    d_dense = catmull_rom_chain(dorsal_pts, subdivisions=3)
    for k in range(n_ch):
        uk = (k + 0.5) / n_ch
        idx = min(len(d_dense) - 2, int(uk * (len(d_dense) - 1)))
        pc = d_dense[idx]
        t_dir = (d_dense[idx + 1] - d_dense[max(0, idx - 1)]).normalized()
        up_n = Vector((0, -t_dir.z, t_dir.y)).normalized()

        # Blazing golden-white magma blister node
        add_magma_boil(bm, pc + up_n * 0.22, radius=0.28, normal=up_n,
                       mat_idx=MAT_FURNACE_GOLD, rim_mat=MAT_MOLTEN_ORANGE)
        # Forged Dark-Iron Reactor Rib Arch framing each magma chamber
        add_crisp_box(bm, pc + up_n * 0.14, t_dir, up_n,
                      0.96, 0.12, 0.46, MAT_DARK_IRON)

    # 2. Connected Deep Sternal Chest-Furnace Heart Core (HZD Fireclaw Open Chest Reactor!)
    chest_core = Vector((0.0, 2.05, 1.95)) + exp_v
    add_lofted_form(
        bm,
        [Vector((0.0, 1.35, 1.05)) + exp_v, chest_core, Vector((0.0, 2.45, 2.75)) + exp_v],
        [(0.42, 0.32), (0.64, 0.48), (0.44, 0.34)],
        mat_idx=MAT_FURNACE_GOLD, sides=8, rib_amp=0.12, rib_freq=8.0, dome_caps=True, smooth=True
    )
    for z_grill in (1.45, 1.95, 2.42):
        add_crisp_box(bm, Vector((0.0, 2.42, z_grill)) + exp_v, Vector((1, 0, 0)), Vector((0, 0.85, -0.52)),
                      0.09, 1.05, 0.11, MAT_DARK_IRON)

    return finalize_part_object("Comp_SpineCore", bm, col, mats, out_list)


def build_magma_vent_sac(col, mats, out_list):
    """
    21. Comp_AcidSac ('MagmaVentSac' — Thermal Vent Valves & Magma Sacs at Lower Throat / Upper Lateral Chest):
    - 1:1 FRONT VIEW 'Comp_AcidSac' Callout + Spec Section 4B/6B ('Furnace Vent Eruption'):
      * Kantung & katup tekanan magma cair berpendar di bawah leher & pangkal dada samping kiri-kanan
        yang menyemburkan hujan proyektil slag panas!
    """
    bm = bmesh.new()
    exp_v = Vector((0.0, EXPLODED_COMP_OFFSET * 0.75, -EXPLODED_COMP_OFFSET * 0.35))

    # Central Sub-Gular Magma Manifold Chamber under the Gorilla Throat (Y ~ 2.75..3.35, Z ~ 2.15..2.65)
    gular_pts = [
        Vector((-0.95, 2.82, 2.28)) + exp_v,
        Vector(( 0.00, 3.16, 2.12)) + exp_v,
        Vector(( 0.95, 2.82, 2.28)) + exp_v,
    ]
    add_lofted_form(bm, gular_pts, [(0.32, 0.28), (0.46, 0.38), (0.32, 0.28)],
                    mat_idx=MAT_MOLTEN_ORANGE, sides=8, rib_amp=0.14, rib_freq=8.0, dome_caps=True, smooth=True)

    # Twin Lateral Pressurized Magma Vent Sacs & Slag-Iron Mortar Nozzles on Upper-Side Chest!
    for s in (-1.0, 1.0):
        sac_c = Vector((1.72 * s, 2.52, 2.18)) + exp_v
        nrm_s = Vector((0.65 * s, 0.68, -0.32)).normalized()
        add_magma_boil(bm, sac_c, radius=0.46, normal=nrm_s,
                       mat_idx=MAT_FURNACE_GOLD, rim_mat=MAT_MOLTEN_ORANGE)
        add_magma_boil(bm, Vector((1.22 * s, 2.86, 2.02)) + exp_v, radius=0.34,
                       normal=Vector((0.42 * s, 0.84, -0.34)),
                       mat_idx=MAT_MOLTEN_ORANGE, rim_mat=MAT_CHARRED_FLESH)

        # Slag-Iron Pressure Valve Collar & Vent Nozzle Ring framing each magma sac
        nozzle_a = sac_c + nrm_s * 0.10
        nozzle_b = sac_c + nrm_s * 0.34
        add_lofted_form(
            bm, [nozzle_a, nozzle_b],
            [(0.44, 0.44), (0.34, 0.34)],
            mat_idx=MAT_SLAG_IRON, end_mat_idx=MAT_FURNACE_GOLD, sides=7, smooth=False
        )
        # Braided Carbon-Ash Feed Hose connecting throat manifold to lateral vent sac
        add_clamped_biocable(bm, [
            Vector((0.45 * s, 3.08, 2.05)) + exp_v,
            Vector((1.15 * s, 2.88, 1.85)) + exp_v,
            Vector((1.76 * s, 2.46, 1.92)) + exp_v,
        ], radius=0.075)

    return finalize_part_object("Comp_AcidSac", bm, col, mats, out_list)


def build_basalt_greave_tendon(col, mats, out_list, is_right=False):
    """
    22 & 23. Comp_LeftLegTendon & Comp_RightLegTendon ('BasaltGreavePlate L/R' — Anti-Bullet Leg Armor!):
    - 1:1 REAR VIEW, DE-ARMORED VIEW & Spec Section 4B/6A/6C:
      * Pelindung kerak batu basalt & slag besi tebal yang membungkus betis belakang/samping
        (memantulkan peluru biasa sampai dilunakkan Acid Vial + Heavy Tear), menyatu dengan
        konduit ganda urat tendon magma pijar di bagian belakang betis!
    """
    bm = bmesh.new()
    leg_key = "RR" if is_right else "RL"
    knee, ankle = JOINTS[leg_key]["Knee"], JOINTS[leg_key]["Ankle"]
    s = 1.0 if is_right else -1.0
    exp_v = Vector((s * EXPLODED_COMP_OFFSET * 0.65, -EXPLODED_COMP_OFFSET * 0.75, 0.0))

    limb_ax = (ankle - knee).normalized()

    # 1. Heavy Curved Basalt & Slag-Iron Greave Shield wrapping Outer & Rear Calf!
    g_nu, g_nv = 5, 5
    g_grid = []
    for i in range(g_nu):
        u = i / (g_nu - 1)
        p_spine = knee.lerp(ankle, 0.08 + u * 0.84)
        flare = 1.0 + 0.16 * math.sin(math.pi * u)
        row = []
        for j in range(g_nv):
            # Wraps from outer-front flank (ang = 0.25*pi) around outer side to rear Achilles (ang = 1.15*pi)
            ang = 0.20 * math.pi + (j / (g_nv - 1)) * (0.98 * math.pi)
            rx_g = 0.88 * flare
            ry_g = 0.86 * flare
            px = p_spine.x + s * math.sin(ang) * rx_g
            py = p_spine.y + math.cos(ang) * ry_g
            row.append(Vector((px, py, p_spine.z)) + exp_v)
        g_grid.append(row)

    add_tectonic_shell_plate(
        bm, g_grid, outward_hint=Vector((0.75 * s, -0.65, 0.0)), thickness=0.22,
        mat_outer=MAT_ROUGH_BASALT, mat_inner=MAT_SLAG_IRON,
        ridge_rows=(1, 3), magma_seam_cols=(2,), crag_seed=(41 if is_right else 53)
    )

    # Stacked Craggy Hexagonal Basalt Knee-Spur & Outer Greave Slabs
    for uk, sz_f in ((0.22, 1.05), (0.56, 0.95)):
        nrm = Vector((0.82 * s, -0.55, 0.12)).normalized()
        add_hex_basalt_slab(
            bm, knee.lerp(ankle, uk) + nrm * 0.92 + exp_v, limb_ax, nrm,
            rx=0.54 * sz_f, ry=0.48 * sz_f, height=0.26,
            mat_top=MAT_ROUGH_BASALT, mat_side=MAT_SLAG_IRON, magma_skirt=True
        )

    # 2. Twin Taut Glowing Molten-Magma Achilles Tendon Cords locked in Rear Iron Clevises!
    p_top = knee + Vector((0.0, -0.78, -0.12)) + exp_v
    p_bot = ankle + Vector((0.0, -0.76,  0.14)) + exp_v
    t_dir = (p_bot - p_top).normalized()

    add_crisp_box(bm, p_top, t_dir, Vector((0, -1, 0)), 0.56, 0.24, 0.34, MAT_DARK_IRON)
    add_crisp_box(bm, p_bot, t_dir, Vector((0, -1, 0)), 0.52, 0.24, 0.32, MAT_DARK_IRON)

    for x_off in (-0.15, 0.15):
        c_pts = [p_top.lerp(p_bot, k / 5.0) + Vector((x_off, -0.06 * math.sin(math.pi * (k / 5.0)), 0.0)) for k in range(6)]
        c_rads = [(0.11, 0.13) if k in (0, 5) else (0.14, 0.16) for k in range(6)]
        add_lofted_form(bm, c_pts, c_rads, mat_idx=MAT_FURNACE_GOLD, sides=6,
                        cap_start=False, cap_end=False, smooth=True)

    name = "Comp_RightLegTendon" if is_right else "Comp_LeftLegTendon"
    return finalize_part_object(name, bm, col, mats, out_list)


# ==============================================================================
# OPTIONAL CLEAN .GLB EXPORTER + RING 3 VOLCANIC CRATER LIGHTING
# ==============================================================================
def export_clean_mutant_beast_glb(created_objs, asset_name):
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
    glb_path = os.path.join(out_dir, f"{asset_name}.glb")

    if bpy.context.mode != 'OBJECT':
        try:
            bpy.ops.object.mode_set(mode='OBJECT')
        except Exception:
            pass

    scn = bpy.context.scene
    tmp_col = bpy.data.collections.new("_TMP_GLB_EXPORT")
    scn.collection.children.link(tmp_col)
    placeholder_mat = bpy.data.materials.new(name="MutantBeast_Slot")

    orig_names, dups = {}, []
    try:
        for src in created_objs:
            orig_names[src] = src.name
            src.name = f"_SRC_{src.name}"
        bpy.ops.object.select_all(action='DESELECT')
        for src, clean_nm in orig_names.items():
            dup = src.copy()
            dup.data = src.data.copy()
            dup.name = clean_nm
            if len(dup.data.uv_layers) > 0:
                dup.data.uv_layers[0].name = "UVMap"
            dup.data.materials.clear()
            dup.data.materials.append(placeholder_mat)
            tmp_col.objects.link(dup)
            dup.select_set(True)
            dups.append(dup)
        bpy.context.view_layer.objects.active = dups[0]
        op = bpy.ops.export_scene.gltf
        valid_props = set(op.get_rna_type().properties.keys())
        kw = {
            "filepath": glb_path, "export_format": 'GLB', "use_selection": True,
            "export_apply": True, "export_yup": True, "export_texcoords": True,
            "export_normals": True, "export_materials": 'EXPORT',
        }
        op(**{k: v for k, v in kw.items() if k in valid_props})
        print(f"  [GLB READY] {glb_path}")
    finally:
        for dup in dups:
            me_d = dup.data
            bpy.data.objects.remove(dup, do_unlink=True)
            if me_d and me_d.users == 0:
                bpy.data.meshes.remove(me_d)
        for src, clean_nm in orig_names.items():
            src.name = clean_nm
        bpy.data.collections.remove(tmp_col)
        if placeholder_mat.users == 0:
            bpy.data.materials.remove(placeholder_mat, do_unlink=True)
    return glb_path


def setup_ring3_volcanic_studio():
    st_name = "MHA_Studio_DoNotExport"
    st_col = bpy.data.collections.get(st_name) or bpy.data.collections.new(st_name)
    if st_name not in bpy.context.scene.collection.children:
        bpy.context.scene.collection.children.link(st_col)

    lights = [
        ("CGL_AshSkyKey",       'AREA', ( 11.5,  13.5, 11.0), 1850.0, (1.00, 0.94, 0.88), 6.5),
        ("CGL_CraterMagmaUp",   'AREA', (  3.5,   9.5, -4.8), 1150.0, (1.00, 0.36, 0.08), 5.5),
        ("CGL_FurnaceRimLeft",  'AREA', (-12.5,  -9.5,  7.5), 1400.0, (1.00, 0.45, 0.12), 5.2),
        ("CGL_SmokyBlueFill",   'AREA', (-11.0,  11.0,  4.0),  680.0, (0.52, 0.62, 0.78), 6.8),
    ]
    target = Vector((0.0, 0.85, 0.85))
    for nm, ltype, pos, energy, color, sz in lights:
        ld = bpy.data.lights.new(nm, type=ltype)
        ld.energy = energy; ld.color = color; ld.size = sz
        lo = bpy.data.objects.new(nm, ld); lo.location = Vector(pos)
        lo.rotation_euler = (target - lo.location).to_track_quat('-Z', 'Y').to_euler()
        st_col.objects.link(lo)

    cam_d = bpy.data.cameras.new("CGL_Camera"); cam_d.lens = 40.0
    cam_o = bpy.data.objects.new("CGL_Camera", cam_d)
    cam_o.location = Vector((-12.5, 15.2, 3.8))
    cam_o.rotation_euler = (Vector((0.0, 0.9, 0.6)) - cam_o.location).to_track_quat('-Z', 'Y').to_euler()
    st_col.objects.link(cam_o)
    scn = bpy.context.scene
    scn.camera = cam_o

    world = scn.world or bpy.data.worlds.new("CGL_World")
    scn.world = world
    if hasattr(world, "use_nodes"):
        try:
            world.use_nodes = True
        except Exception:
            pass
    if world.node_tree:
        wn = world.node_tree.nodes; wl = world.node_tree.links
        wn.clear()
        w_out = wn.new('ShaderNodeOutputWorld'); w_out.location = (620, 0)
        bg_cam = wn.new('ShaderNodeBackground'); bg_cam.location = (180, -100)
        bg_cam.inputs[0].default_value = (0.018, 0.014, 0.014, 1.0); bg_cam.inputs[1].default_value = 1.0

        bg_ref = wn.new('ShaderNodeBackground'); bg_ref.location = (180, 120); bg_ref.inputs[1].default_value = 1.75
        tc = wn.new('ShaderNodeTexCoord'); tc.location = (-680, 120)
        sep = wn.new('ShaderNodeSeparateXYZ'); sep.location = (-460, 120)
        m_add = wn.new('ShaderNodeMath'); m_add.operation = 'MULTIPLY_ADD'; m_add.location = (-260, 120)
        m_add.inputs[1].default_value = 0.5; m_add.inputs[2].default_value = 0.5
        cr_env = add_ramp(wn, (-60, 150), [
            (0.00, (0.085, 0.022, 0.006, 1.0)),
            (0.46, (0.032, 0.020, 0.018, 1.0)),
            (0.52, (0.240, 0.140, 0.105, 1.0)),
            (0.76, (0.042, 0.038, 0.042, 1.0)),
            (0.92, (0.360, 0.340, 0.330, 1.0)),
        ])
        wl.new(tc.outputs['Generated'], sep.inputs['Vector'])
        wl.new(sep.outputs['Z'], m_add.inputs[0])
        wl.new(m_add.outputs['Value'], cr_env.inputs['Fac'])
        wl.new(cr_env.outputs['Color'], bg_ref.inputs[0])

        lp = wn.new('ShaderNodeLightPath'); lp.location = (180, 280)
        mix_s = wn.new('ShaderNodeMixShader'); mix_s.location = (410, 40)
        wl.new(lp.outputs['Is Camera Ray'], mix_s.inputs['Fac'])
        wl.new(bg_ref.outputs['Background'], mix_s.inputs[1])
        wl.new(bg_cam.outputs['Background'], mix_s.inputs[2])
        wl.new(mix_s.outputs['Shader'], w_out.inputs['Surface'])

    if AUTO_SWITCH_VIEWPORT_SHADING and bpy.context.screen:
        try:
            for area in bpy.context.screen.areas:
                if area.type == 'VIEW_3D':
                    for sp in area.spaces:
                        if sp.type == 'VIEW_3D':
                            sp.shading.type = 'MATERIAL'
                            sp.shading.use_scene_lights = True
                            sp.shading.use_scene_world = True
        except Exception:
            pass


def _rbx_vec_str(v_bl: Vector) -> str:
    return f"Vector3.new({v_bl.x:.4f}, {v_bl.z:.4f}, {-v_bl.y:.4f})"


# ==============================================================================
# ENTRY POINT + KONTRAK 23-PART & PROPORSI CINDERGOLIATH APEX BOSS AUDITOR
# ==============================================================================
def build_cindergoliath_apex_boss_v1():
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

    # A. 17 Body Parts Wajib
    ut_obj = build_upper_torso(col, mats, created)
    build_lower_torso(col, mats, created)
    build_head(col, mats, created)
    build_optic_visor(col, mats, created)
    build_tail(col, mats, created)

    for fk in ("FL", "FR"):
        build_gorilla_upper_arm(col, mats, created, fk)
        build_gorilla_forearm(col, mats, created, fk)
        build_knuckle_walker_fist(col, mats, created, fk)

    for rk in ("RL", "RR"):
        build_pillar_rear_thigh(col, mats, created, rk)
        build_pillar_rear_shin(col, mats, created, rk)
        build_pillar_rear_foot(col, mats, created, rk)

    # B. 6 Destructible Components (Comp_*) Wajib
    build_slag_shoulder_plate(col, mats, created, is_right=False)
    build_slag_shoulder_plate(col, mats, created, is_right=True)
    build_furnace_spine_core(col, mats, created)
    build_magma_vent_sac(col, mats, created)
    build_basalt_greave_tendon(col, mats, created, is_right=False)
    build_basalt_greave_tendon(col, mats, created, is_right=True)

    if SETUP_PRESENTATION:
        setup_ring3_volcanic_studio()

    total_verts, total_tris = 0, 0
    max_part_name, max_part_tris = "", 0
    all_xs, all_zs = [], []
    print("\n" + "=" * 80)
    print(f" ROBLOX 23-PART APEX BOSS AUDIT: CINDERGOLIATH V1.0 [{ROBLOX_PRESET}]")
    print("=" * 80)
    for o in created:
        v_cnt = len(o.data.vertices)
        t_cnt = sum(len(p.vertices) - 2 for p in o.data.polygons)
        total_verts += v_cnt; total_tris += t_cnt
        if t_cnt > max_part_tris:
            max_part_tris, max_part_name = t_cnt, o.name
        all_xs.extend(v.co.x for v in o.data.vertices)
        all_zs.extend(v.co.z for v in o.data.vertices)
        print(f"  {o.name:<28} | {v_cnt:>5,} verts | {t_cnt:>5,} tris")

    total_height = max(all_zs) - min(all_zs)
    shoulder_span = max(all_xs) - min(all_xs)

    ut_vs = [v.co for v in ut_obj.data.vertices]
    cx = 0.5 * (min(v.x for v in ut_vs) + max(v.x for v in ut_vs))
    cy = 0.5 * (min(v.y for v in ut_vs) + max(v.y for v in ut_vs))
    cz = 0.5 * (min(v.z for v in ut_vs) + max(v.z for v in ut_vs))

    print("-" * 80)
    print(f"  TOTAL ({len(created)} MeshParts)        | {total_verts:>5,} verts | {total_tris:>5,} tris")
    print(f"  HEAVIEST PART                : {max_part_name} ({max_part_tris:,} tris)")
    print(f"  HipHeight / GroundZ          : {JOINTS['HipHeight']:.2f} / {JOINTS['GroundZ']:.2f} studs [Spec: 5.40 - 6.00]")
    print(f"  Total Standing Boss Height   : {total_height:.2f} studs  [Spec: 11.50 - 13.50]")
    print(f"  Shoulder / Forelimb Width    : {shoulder_span:.2f} studs  [Spec: 7.50 - 8.80]")
    print(f"  UpperTorso Center (Blender)  : ({cx:.4f}, {cy:.4f}, {cz:.4f})")
    print(f"  UpperTorso Center (Roblox)   : {_rbx_vec_str(Vector((cx, cy, cz)))}")
    print("=" * 80 + "\n")

    if AUTO_EXPORT_CLEAN_GLB:
        try:
            export_clean_mutant_beast_glb(created, ASSET_NAME)
        except Exception as exc:
            print(f"  [GLB Export Skipped/Error] {exc}")

    return created


if __name__ == "__main__":
    build_cindergoliath_apex_boss_v1()
