import bpy
import bmesh
import math
import random
from mathutils import Vector, Matrix

# ==============================================================================
# PURE BPY GENERATOR: RUKOLURKER V5.0 â€” "BLIND ACOUSTIC ABOMINATION"
# ==============================================================================
# Dirancang 100% mematuhi kontrak RUKOLURKER_DESIGN_SPEC.md + Tema Horror Abomination:
#   - 21 MeshParts Wajib (17 Body Parts + 4 Destructible Components Comp_*), TANPA .001
#   - 4 Referensi Hewan Terpadu:
#       1. Kelelawar Vampir + Aye-Aye: Moncong pesek corong hidung, tanpa mata (tertutup
#          kulit parut & staples besi bedah), daun telinga radar tulang lebar (Comp_AcousticCrest),
#          lengan depan merangkak panjang + 3 jari cakar Aye-Aye bengkok mencengkeram beton.
#       2. Katak Tebu + Siamang: Kantung suara berurat menggembung di bawah rahang/dada
#          (Comp_VocalSac) berpendar hijau lumut pucat (RGB ~ 165, 240, 145).
#       3. Naked Mole Rat: Kulit pucat abu-abu debu beton lembap berkeriput (RGB 98..132,
#          roughness 0.38..0.55), rusuk & tulang belakang gading menonjol, taring tipis mencuat.
#       4. Kucing Liar + Belalang Sembah: Punggung bungkuk rendah (muat pintu ruko), pinggang
#          cekung kelaparan, kaki belakang pegas digitigrade + tendon Achilles teal pucat.
#   - Dimensi Kontrak Presisi (1 Blender Unit = 1 Roblox Stud):
#       * HipHeight = 2.60 | Lantai ground_z = -2.55
#       * Panjang Moncong ke Pangkal Ekor = ~5.52 stud (kontrak: 5.2 - 5.8 stud)
#       * Tinggi Punggung/Bahu dari Lantai = ~3.50 stud (kontrak: 3.2 - 3.6 stud)
#       * Bentang Lebar Comp_AcousticCrest = ~2.44 stud (kontrak: 2.2 - 2.6 stud)
#   - UV otomatis terpetakan ke 3x2 Sub-Tile Atlas "MutantBeast" (kompatibel langsung
#     dengan CloudModelLoader.luau) sekaligus memiliki 11 Shader PBR Prosedural Blender!
# ==============================================================================

ASSET_NAME = "RukoLurker"
TARGET_COLLECTION = "RukoLurker_Abomination"
IGNORE_COLLECTIONS = {"MHA_Studio_DoNotExport"}

# Pilihan Preset Polycount Roblox (Batas keras Roblox 3D Importer = 20,000 tris total):
#   'ROBLOX_ULTRALIGHT' -> ~8.9k tris total (21 parts)
#   'ROBLOX_OPTIMAL'    -> ~10.6k tris total (Default: detail keriput, rusuk & akustik tajam < 20k)
#   'ROBLOX_HERO'       -> ~12.8k tris total
ROBLOX_PRESET = 'ROBLOX_OPTIMAL'

SPLIT_NEON_SUBPARTS = False          # WAJIB False agar tepat 21 MeshPart sesuai kontrak rig
BAKE_VERTEX_COLORS = True            # Bake Concrete Dust, Damp Grime & Dried Blood ke COLOR_0
AUTO_SWITCH_VIEWPORT_SHADING = True  # Otomatis aktifkan Material Preview + Scene World di Blender
EXPLODED_COMP_OFFSET = 0.0           # Wajib 0.0 saat export ke game! (Set 0.65 untuk preview komponen lepas)
AUTO_EXPORT_CLEAN_GLB = True        # Set True jika ingin otomatis menulis RukoLurker.glb saat Run Script
CUSTOM_GLB_OUT_DIR = ""

VOCAL_GREEN_EMISSION = 11.5
TENDON_TEAL_EMISSION = 9.5
CLEAR_EXISTING_SCENE = True
SETUP_PRESENTATION = True
RANDOM_SEED = 727

# ==============================================================================
# KOORDINAT SENDI & KONTRAK DIMENSI RUKOLURKER (1 Unit = 1 Stud, +Y Depan, +Z Atas)
# ==============================================================================
JOINTS = {
    "HipHeight": 2.60,
    "GroundZ":  -2.55,
    # UpperTorso AABB dikunci presisi -> Center Blender: (0.0000, 0.9600, 0.2100)
    "UT_BBox":  (1.2200, -0.3200, 2.2400, -0.5600, 0.9800),
    "Waist":     Vector((0.0, -0.26,  0.04)),
    "Neck":      Vector((0.0,  2.14,  0.14)),
    "TailJoint": Vector((0.0, -2.30,  0.06)),
    # Lengan Depan (Lebih panjang, bahu lebih lebar & tinggi untuk merangkak & mencabik)
    "FL": {
        "Hip":   Vector((-1.26,  1.44,  0.02)),
        "Knee":  Vector((-1.38,  1.08, -1.24)),
        "Ankle": Vector((-1.30,  1.48, -2.22)),
    },
    "FR": {
        "Hip":   Vector(( 1.26,  1.44,  0.02)),
        "Knee":  Vector(( 1.38,  1.08, -1.24)),
        "Ankle": Vector(( 1.30,  1.48, -2.22)),
    },
    # Kaki Belakang (Pegas lompatan Digitigrade menyiku tajam ke belakang)
    "RL": {
        "Hip":   Vector((-1.02, -1.56, -0.10)),
        "Knee":  Vector((-1.12, -0.96, -1.18)),
        "Ankle": Vector((-1.12, -1.76, -2.06)),
    },
    "RR": {
        "Hip":   Vector(( 1.02, -1.56, -0.10)),
        "Knee":  Vector(( 1.12, -0.96, -1.18)),
        "Ankle": Vector(( 1.12, -1.76, -2.06)),
    },
}

CFG = {
    'ROBLOX_ULTRALIGHT': {
        'torso_sides': 8,  'musc_segs': 4, 'musc_sides': 4, 'cable_sub': 1, 'cable_sides': 4,
        'servo_sides': 6,  'ribs': 6, 'tail_segs': 8,  'crest_u': 6, 'crest_v': 5,
        'sac_sides': 8,    'veins': 4
    },
    'ROBLOX_OPTIMAL': {
        'torso_sides': 10, 'musc_segs': 4, 'musc_sides': 4, 'cable_sub': 2, 'cable_sides': 4,
        'servo_sides': 7,  'ribs': 7, 'tail_segs': 10, 'crest_u': 8, 'crest_v': 6,
        'sac_sides': 10,   'veins': 6
    },
    'ROBLOX_HERO': {
        'torso_sides': 12, 'musc_segs': 5, 'musc_sides': 5, 'cable_sub': 2, 'cable_sides': 5,
        'servo_sides': 8,  'ribs': 8, 'tail_segs': 12, 'crest_u': 10, 'crest_v': 7,
        'sac_sides': 12,   'veins': 8
    },
}[ROBLOX_PRESET]

# ==============================================================================
# INDEKS MATERIAL & PALET WARNA SESUAI RUKOLURKER_DESIGN_SPEC.md SECTION 5
# ==============================================================================
MAT_PALE_HIDE    = 0   # Kulit Utama: Abu-abu pucat debu beton lembap (RGB 98..132, rough 0.38..0.55)
MAT_OLD_BONE     = 1   # Tulang / AcousticCrest / Cakar / Spine: Gading kapur kusam (RGB 178,168,152, rough 0.75)
MAT_FLESH        = 2   # Otot Merah Terkelupas di sela rusuk & punggung bungkuk
MAT_DARK_GORE    = 3   # Jaringan Parut Gelap, Lipatan Kulit Dalam & Rongga Hidung
MAT_RUST_STEEL   = 4   # Borgol/Belenggu Eksperimen Ruko Berkarat (Weathered Scrap Steel)
MAT_DARK_IRON    = 5   # Staples Bedah Besi Penutup Mata Buta & Baut Akustik
MAT_CARBON       = 6   # Rangka Dalam Bioteknologi Carbon-Fiber
MAT_CABLE        = 7   # Kabel Sensor Akustik Tipis Menggantung
MAT_CHROME       = 8   # Jarum/Piston Bedah Mikro Hidrolik
MAT_VOCAL_GREEN  = 9   # Comp_VocalSac & OpticVisor: Hijau Lumut Pendar Pucat (RGB 165, 240, 145)
MAT_TENDON_TEAL  = 10  # Comp_Left/RightLegTendon: Urat Kebiruan/Teal Pucat (RGB 115, 212, 198)

# Konversi sRGB -> Linear Blender Viewport agar warna tampil akurat sesuai RGB Spec:
#   RGB(115,107,100) -> ~ (0.17, 0.15, 0.13) linear | RGB(178,168,152) -> ~ (0.45, 0.39, 0.32) linear
#   RGB(165,240,145) -> ~ (0.38, 0.87, 0.28) linear | RGB(115,212,198) -> ~ (0.17, 0.66, 0.57) linear
MAT_VIEWPORT_PROPS = {
    MAT_PALE_HIDE:   ((0.20, 0.18, 0.16, 1.0), 0.00, 0.46),
    MAT_OLD_BONE:    ((0.46, 0.40, 0.33, 1.0), 0.00, 0.75),
    MAT_FLESH:       ((0.34, 0.030, 0.024, 1.0), 0.00, 0.42),
    MAT_DARK_GORE:   ((0.075, 0.045, 0.042, 1.0), 0.00, 0.68),
    MAT_RUST_STEEL:  ((0.24, 0.16, 0.11, 1.0), 0.78, 0.54),
    MAT_DARK_IRON:   ((0.068, 0.070, 0.075, 1.0), 0.88, 0.46),
    MAT_CARBON:      ((0.040, 0.042, 0.046, 1.0), 0.32, 0.56),
    MAT_CABLE:       ((0.024, 0.025, 0.028, 1.0), 0.00, 0.82),
    MAT_CHROME:      ((0.70, 0.73, 0.76, 1.0), 0.96, 0.22),
    MAT_VOCAL_GREEN: ((0.42, 0.90, 0.30, 1.0), 0.00, 0.24),
    MAT_TENDON_TEAL: ((0.20, 0.72, 0.62, 1.0), 0.00, 0.22),
}

# Pemetaan UV otomatis ke 3x2 Sub-Tile Atlas "MutantBeast" (build_all_pbr_1k.py)
# sekaligus menjaga paritas 100% dengan preview_rukolurker_only.jpg & CloudModelLoader.luau!
MUTANT_BEAST_UV_TILES = {
    MAT_PALE_HIDE:   (0.3428, 0.4893, 0.5098, 0.9902),  # Col 1L, Row 1: Pale Striated Grey-Bone Hide
    MAT_OLD_BONE:    (0.3520, 0.4820, 0.6200, 0.9850),  # Col 1L, Row 1 (Upper Ivory Tip): Chalky Old Bone
    MAT_FLESH:       (0.0098, 0.3232, 0.5098, 0.9902),  # Col 0,  Row 1: Wet Torn Crimson Muscle
    MAT_DARK_GORE:   (0.0098, 0.3232, 0.0098, 0.4902),  # Col 0,  Row 0: Scarred Necrotic Dark Hide
    MAT_RUST_STEEL:  (0.3428, 0.6562, 0.0098, 0.4902),  # Col 1,  Row 0: Rusted Corrugated Scrap Steel
    MAT_DARK_IRON:   (0.5088, 0.6562, 0.5098, 0.9902),  # Col 1R, Row 1: Dark Iron & Rebar Clamps
    MAT_CARBON:      (0.5150, 0.6500, 0.5150, 0.9850),  # Col 1R, Row 1: Dark Chassis Frame
    MAT_CABLE:       (0.0200, 0.3100, 0.0200, 0.4750),  # Col 0,  Row 0: Matte Dark Cable/Rubber
    MAT_CHROME:      (0.3600, 0.6400, 0.0400, 0.4600),  # Col 1,  Row 0: Glinting Steel Shaft
    MAT_VOCAL_GREEN: (0.8428, 0.9902, 0.0098, 0.4902),  # Col 2R, Row 0: Pale Moss-Green Bio-Organ Boil
    MAT_TENDON_TEAL: (0.6758, 0.8232, 0.5098, 0.9902),  # Col 2L, Row 1: Pale Cyan-Teal Bio-Sinew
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
# PBR SHADER PALETTE: RUKOLURKER BLIND ACOUSTIC HORROR (11 MATERIALS)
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

    # 0. PALE DAMP CONCRETE-DUSTED MOLE-RAT HIDE (RGB ~ 98,92,86 to 132,122,114 | Roughness 0.38 - 0.55)
    mat, N, L, bsdf = init_mat("RLK_PaleConcreteHide", MAT_PALE_HIDE)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-940, 0)
    ao = N.new('ShaderNodeAmbientOcclusion'); ao.location = (-580, 280); ao.inputs['Distance'].default_value = 0.42
    wv = N.new('ShaderNodeTexWave'); wv.location = (-620, 90)
    wv.wave_type = 'BANDS'; wv.bands_direction = 'Y'
    wv.inputs['Scale'].default_value = 13.0; wv.inputs['Distortion'].default_value = 5.5; wv.inputs['Detail'].default_value = 7.0
    L.new(tc.outputs['Object'], wv.inputs['Vector'])
    ns = N.new('ShaderNodeTexNoise'); ns.location = (-620, -130)
    ns.inputs['Scale'].default_value = 9.5; ns.inputs['Detail'].default_value = 10.0; ns.inputs['Roughness'].default_value = 0.68
    L.new(tc.outputs['Object'], ns.inputs['Vector'])

    _, _, h1, h2, wrinkle_tex = add_mix_rgba(N, L, 'MULTIPLY', 0.48, (-340, 40))
    L.new(wv.outputs['Color'], h1); L.new(ns.outputs['Color'], h2)

    # Exact sRGB (98,92,86) -> linear ~(0.122, 0.107, 0.093) up to sRGB (132,122,114) -> linear ~(0.231, 0.195, 0.168)
    cr_hide = add_ramp(N, (-90, 90), [
        (0.14, (0.115, 0.098, 0.088, 1.0)),
        (0.52, (0.175, 0.155, 0.138, 1.0)),
        (0.88, (0.245, 0.210, 0.182, 1.0)),
    ])
    L.new(wrinkle_tex, cr_hide.inputs['Fac'])
    _, _, a1, a2, hide_col = add_mix_rgba(N, L, 'MULTIPLY', 0.85, (160, 140))
    L.new(cr_hide.outputs['Color'], a1); L.new(ao.outputs['Color'], a2)
    L.new(hide_col, bsdf.inputs['Base Color'])

    # Damp indoor slime/sweat roughness strictly 0.38 - 0.55!
    cr_rgh = add_ramp(N, (-90, -120), [(0.15, (0.38, 0.38, 0.38, 1.0)), (0.85, (0.55, 0.55, 0.55, 1.0))])
    L.new(wrinkle_tex, cr_rgh.inputs['Fac']); L.new(cr_rgh.outputs['Color'], bsdf.inputs['Roughness'])
    set_sock(bsdf, "Metallic", 0.0)
    set_sock(bsdf, ["Specular IOR Level", "Specular"], 0.36)
    set_sock(bsdf, ["Subsurface Weight", "Subsurface"], 0.25)
    set_sock(bsdf, "Subsurface Scale", 0.05)

    bmp = N.new('ShaderNodeBump'); bmp.location = (170, -180); bmp.inputs['Strength'].default_value = 0.52
    L.new(wrinkle_tex, bmp.inputs['Height']); L.new(bmp.outputs['Normal'], bsdf.inputs['Normal'])
    mats.append(mat)

    # 1. CHALKY OLD BONE / ACOUSTIC CREST / AYE-AYE CLAWS (RGB ~ 178, 168, 152 | Roughness ~ 0.75)
    mat, N, L, bsdf = init_mat("RLK_ChalkOldBone", MAT_OLD_BONE)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-780, 0)
    ao = N.new('ShaderNodeAmbientOcclusion'); ao.location = (-500, 190); ao.inputs['Distance'].default_value = 0.35
    ns = N.new('ShaderNodeTexNoise'); ns.location = (-500, 0)
    ns.inputs['Scale'].default_value = 10.0; ns.inputs['Detail'].default_value = 10.0; ns.inputs['Roughness'].default_value = 0.74
    L.new(tc.outputs['Object'], ns.inputs['Vector'])

    # sRGB (178, 168, 152) -> linear ~(0.445, 0.392, 0.318)
    cr_bn = add_ramp(N, (-240, 40), [
        (0.18, (0.24,  0.19,  0.15,  1.0)),
        (0.52, (0.445, 0.392, 0.318, 1.0)),
        (0.88, (0.54,  0.49,  0.41,  1.0)),
    ])
    L.new(ns.outputs['Fac'], cr_bn.inputs['Fac'])
    _, _, b1, b2, bn_col = add_mix_rgba(N, L, 'MULTIPLY', 0.88, (40, 110))
    L.new(cr_bn.outputs['Color'], b1); L.new(ao.outputs['Color'], b2)
    L.new(bn_col, bsdf.inputs['Base Color'])

    cr_br = add_ramp(N, (-20, -110), [(0.2, (0.68, 0.68, 0.68, 1.0)), (0.85, (0.82, 0.82, 0.82, 1.0))])
    L.new(ns.outputs['Fac'], cr_br.inputs['Fac']); L.new(cr_br.outputs['Color'], bsdf.inputs['Roughness'])
    set_sock(bsdf, "Metallic", 0.0); set_sock(bsdf, ["Specular IOR Level", "Specular"], 0.28)
    bmp = N.new('ShaderNodeBump'); bmp.location = (180, -150); bmp.inputs['Strength'].default_value = 0.34
    L.new(ns.outputs['Fac'], bmp.inputs['Height']); L.new(bmp.outputs['Normal'], bsdf.inputs['Normal'])
    mats.append(mat)

    # 2. WET FLAYED MUTATED MUSCLE (Exposed dorsal spine bed & rib gaps)
    mat, N, L, bsdf = init_mat("RLK_WetFlayedMuscle", MAT_FLESH)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-780, 0)
    wv = N.new('ShaderNodeTexWave'); wv.location = (-500, 40)
    wv.inputs['Scale'].default_value = 16.0; wv.inputs['Distortion'].default_value = 6.0; wv.inputs['Detail'].default_value = 8.0
    L.new(tc.outputs['Object'], wv.inputs['Vector'])
    cr_fl = add_ramp(N, (-180, 60), [
        (0.15, (0.055, 0.005, 0.006, 1.0)),
        (0.55, (0.28,  0.018, 0.016, 1.0)),
        (0.90, (0.48,  0.070, 0.050, 1.0)),
    ])
    L.new(wv.outputs['Fac'], cr_fl.inputs['Fac']); L.new(cr_fl.outputs['Color'], bsdf.inputs['Base Color'])
    set_sock(bsdf, "Metallic", 0.0); set_sock(bsdf, "Roughness", 0.34)
    bmp = N.new('ShaderNodeBump'); bmp.location = (160, -140); bmp.inputs['Strength'].default_value = 0.58
    L.new(wv.outputs['Fac'], bmp.inputs['Height']); L.new(bmp.outputs['Normal'], bsdf.inputs['Normal'])
    mats.append(mat)

    # 3. SCARRED BLIND-ORBIT TISSUE, VOCAL VEINS & NASAL CAVITY GORE
    mat, N, L, bsdf = init_mat("RLK_ScarredGoreTissue", MAT_DARK_GORE)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-700, 0)
    ns = N.new('ShaderNodeTexNoise'); ns.location = (-450, 0); ns.inputs['Scale'].default_value = 12.0; ns.inputs['Detail'].default_value = 9.0
    L.new(tc.outputs['Object'], ns.inputs['Vector'])
    cr_g = add_ramp(N, (-160, 40), [(0.2, (0.032, 0.014, 0.014, 1.0)), (0.85, (0.14, 0.075, 0.068, 1.0))])
    L.new(ns.outputs['Fac'], cr_g.inputs['Fac']); L.new(cr_g.outputs['Color'], bsdf.inputs['Base Color'])
    set_sock(bsdf, "Metallic", 0.0); set_sock(bsdf, "Roughness", 0.64)
    bmp = N.new('ShaderNodeBump'); bmp.location = (150, -120); bmp.inputs['Strength'].default_value = 0.48
    L.new(ns.outputs['Fac'], bmp.inputs['Height']); L.new(bmp.outputs['Normal'], bsdf.inputs['Normal'])
    mats.append(mat)

    # 4. CORRODED RUKO RESTRAINT SHACKLES & SCRAP STEEL
    mat, N, L, bsdf = init_mat("RLK_RustedRestraintSteel", MAT_RUST_STEEL)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-760, 0)
    ns = N.new('ShaderNodeTexNoise'); ns.location = (-500, 0); ns.inputs['Scale'].default_value = 8.0; ns.inputs['Detail'].default_value = 11.0
    L.new(tc.outputs['Object'], ns.inputs['Vector'])
    cr_rs = add_ramp(N, (-200, 60), [
        (0.20, (0.14, 0.07, 0.045, 1.0)),
        (0.60, (0.28, 0.16, 0.10,  1.0)),
        (0.88, (0.44, 0.43, 0.40,  1.0)),
    ])
    L.new(ns.outputs['Fac'], cr_rs.inputs['Fac']); L.new(cr_rs.outputs['Color'], bsdf.inputs['Base Color'])
    set_sock(bsdf, "Metallic", 0.76); set_sock(bsdf, "Roughness", 0.56)
    bmp = N.new('ShaderNodeBump'); bmp.location = (160, -130); bmp.inputs['Strength'].default_value = 0.36
    L.new(ns.outputs['Fac'], bmp.inputs['Height']); L.new(bmp.outputs['Normal'], bsdf.inputs['Normal'])
    mats.append(mat)

    # 5. SURGICAL IRON STAPLES, BOLTS & ACOUSTIC CLAMPS
    mat, N, L, bsdf = init_mat("RLK_DarkSurgicalIron", MAT_DARK_IRON)
    set_sock(bsdf, "Base Color", (0.065, 0.068, 0.074, 1.0))
    set_sock(bsdf, "Metallic", 0.89); set_sock(bsdf, "Roughness", 0.45)
    mats.append(mat)

    # 6. WOVEN CARBON-FIBER INNER SKELETAL FRAME
    mat, N, L, bsdf = init_mat("RLK_CarbonInnerFrame", MAT_CARBON)
    set_sock(bsdf, "Base Color", (0.038, 0.040, 0.045, 1.0))
    set_sock(bsdf, "Metallic", 0.34); set_sock(bsdf, "Roughness", 0.54)
    mats.append(mat)

    # 7. EXPOSED ACOUSTIC SENSOR CABLES
    mat, N, L, bsdf = init_mat("RLK_AcousticSensorCables", MAT_CABLE)
    set_sock(bsdf, "Base Color", (0.022, 0.023, 0.026, 1.0))
    set_sock(bsdf, "Metallic", 0.04); set_sock(bsdf, "Roughness", 0.82)
    mats.append(mat)

    # 8. OILED SURGICAL MICRO-PISTON CHROME
    mat, N, L, bsdf = init_mat("RLK_SurgicalChrome", MAT_CHROME)
    set_sock(bsdf, "Base Color", (0.72, 0.74, 0.77, 1.0))
    set_sock(bsdf, "Metallic", 0.97); set_sock(bsdf, "Roughness", 0.20)
    mats.append(mat)

    # 9. PALE MOSS-GREEN BIOLUMINESCENCE â€” Comp_VocalSac & OpticVisor (RGB ~ 165, 240, 145)
    mat, N, L, bsdf = init_mat("RLK_MossGreenVocalGlow", MAT_VOCAL_GREEN)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-760, 0)
    lw = N.new('ShaderNodeLayerWeight'); lw.location = (-500, 160); lw.inputs['Blend'].default_value = 0.40
    vr = N.new('ShaderNodeTexVoronoi'); vr.location = (-500, -40); vr.inputs['Scale'].default_value = 7.5
    L.new(tc.outputs['Object'], vr.inputs['Vector'])

    # sRGB (165, 240, 145) -> linear ~(0.38, 0.87, 0.28)
    cr_vg = add_ramp(N, (-240, -20), [
        (0.06, (0.55, 0.96, 0.44, 1.0)),
        (0.55, (0.38, 0.87, 0.28, 1.0)),
        (0.92, (0.10, 0.34, 0.08, 1.0)),
    ])
    L.new(vr.outputs['Distance'], cr_vg.inputs['Fac'])
    _, f_vg, vg1, vg2, vg_col = add_mix_rgba(N, L, 'MIX', 0.38, (40, 80))
    vg2.default_value = (0.12, 0.38, 0.10, 1.0)
    L.new(lw.outputs['Facing'], f_vg); L.new(cr_vg.outputs['Color'], vg1)
    L.new(vg_col, bsdf.inputs['Base Color'])
    for em_nm in ("Emission Color", "Emission"):
        if em_nm in bsdf.inputs:
            L.new(vg_col, bsdf.inputs[em_nm]); break
    set_sock(bsdf, "Emission Strength", VOCAL_GREEN_EMISSION); set_sock(bsdf, "Roughness", 0.26)
    bmp = N.new('ShaderNodeBump'); bmp.location = (170, -140); bmp.inputs['Strength'].default_value = 0.36
    L.new(vr.outputs['Distance'], bmp.inputs['Height']); L.new(bmp.outputs['Normal'], bsdf.inputs['Normal'])
    mats.append(mat)

    # 10. PALE CYAN-TEAL ACHILLES TENDON â€” Comp_Left/RightLegTendon (RGB ~ 115, 212, 198)
    mat, N, L, bsdf = init_mat("RLK_TealAchillesTendon", MAT_TENDON_TEAL)
    lw = N.new('ShaderNodeLayerWeight'); lw.location = (-440, 120); lw.inputs['Blend'].default_value = 0.38
    _, f_tl, tl1, tl2, tl_col = add_mix_rgba(N, L, 'MIX', 0.5, (-120, 60))
    # sRGB (115, 212, 198) -> linear ~(0.17, 0.66, 0.57)
    tl1.default_value = (0.32, 0.82, 0.74, 1.0); tl2.default_value = (0.14, 0.58, 0.50, 1.0)
    L.new(lw.outputs['Facing'], f_tl); L.new(tl_col, bsdf.inputs['Base Color'])
    for em_nm in ("Emission Color", "Emission"):
        if em_nm in bsdf.inputs:
            L.new(tl_col, bsdf.inputs[em_nm]); break
    set_sock(bsdf, "Emission Strength", TENDON_TEAL_EMISSION); set_sock(bsdf, "Roughness", 0.22)
    mats.append(mat)

    return mats


# ==============================================================================
# ULTRA-LEAN BMESH SCULPTING & ORGANIC-HORROR HELPERS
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
    bm, pts, radii_xz, mat_idx=MAT_PALE_HIDE, sides=8,
    keel=0.0, squareness=0.0, striation_amp=0.0, striation_freq=8.0,
    boil_amp=0.0, rib_amp=0.0, rib_freq=12.0, smooth=True,
    cap_start=True, cap_end=True, taper_to_tip=False,
    seg_materials=None, end_mat_idx=None
):
    uv_lay = bm.loops.layers.uv.verify()
    sides = max(3, int(sides))
    _, normals, binormals = parallel_frames(pts)
    n_pts = len(pts)
    n_ring_pts = (n_pts - 1) if taper_to_tip else n_pts
    rings = []

    for i in range(n_ring_pts):
        p = pts[i]
        v_coord = i / max(1, n_pts - 1)
        rx, rz = radii_xz[i]
        B, N = binormals[i], normals[i]
        sin_v = math.sin(math.pi * v_coord)
        p_ns = noise3(p.x * 1.4, p.y * 1.4, p.z * 1.4) if striation_amp > 0.0 else 0.0
        ring = []
        for j in range(sides):
            th = (2.0 * math.pi * j) / sides
            ct, st = math.cos(th), math.sin(th)
            if squareness > 0.0 and sides >= 4:
                pe = 1.0 - 0.56 * squareness
                ct = math.copysign(abs(ct) ** pe, ct)
                st = math.copysign(abs(st) ** pe, st)

            lrx = rx * (1.0 + keel * (0.35 * st))
            lrz = rz * (1.0 - (0.22 * keel if st < 0 else 0.0))

            disp = 1.0
            if striation_amp > 0.0:
                disp += striation_amp * math.sin(th * striation_freq + 1.8 * p_ns) * sin_v
            if boil_amp > 0.0:
                disp += boil_amp * fbm3(p.x * 2.2 + ct, p.y * 2.2, p.z * 2.2 + st, octaves=2)
            if rib_amp > 0.0:
                disp += rib_amp * math.sin(v_coord * math.pi * rib_freq)

            ring.append(bm.verts.new(p + B * (lrx * disp * ct) + N * (lrz * disp * st)))
        rings.append(ring)

    for i in range(len(rings) - 1):
        v0, v1 = i / max(1, n_pts - 1), (i + 1) / max(1, n_pts - 1)
        if seg_materials is not None and i < len(seg_materials):
            m_use = seg_materials[i]
        elif end_mat_idx is not None and (i == 0 or i == len(rings) - 2):
            m_use = end_mat_idx
        else:
            m_use = mat_idx
        sm_use = smooth if seg_materials is None else (m_use in (MAT_PALE_HIDE, MAT_VOCAL_GREEN, MAT_TENDON_TEAL, MAT_FLESH, MAT_OLD_BONE))
        for j in range(sides):
            jn = (j + 1) % sides
            u0, u1 = j / sides, (j + 1) / sides
            try:
                f = bm.faces.new((rings[i][j], rings[i + 1][j], rings[i + 1][jn], rings[i][jn]))
                f.material_index = m_use; f.smooth = sm_use
                for lp, uv in zip(f.loops, ((u0, v0), (u0, v1), (u1, v1), (u1, v0))):
                    lp[uv_lay].uv = uv
            except ValueError:
                pass

    if cap_start and rings:
        try:
            f = bm.faces.new(list(reversed(rings[0])))
            f.material_index = seg_materials[0] if seg_materials else (end_mat_idx if end_mat_idx is not None else mat_idx)
            f.smooth = False
        except ValueError:
            pass

    if taper_to_tip and rings:
        tip_v = bm.verts.new(pts[-1])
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
        try:
            f = bm.faces.new(rings[-1])
            f.material_index = seg_materials[-1] if seg_materials else (end_mat_idx if end_mat_idx is not None else mat_idx)
            f.smooth = False
        except ValueError:
            pass

def add_bio_dome_lobe(bm, center, rx, ry, rz, up_dir=Vector((0, 0, -1)), rings_n=5, segs=10, mat_idx=MAT_VOCAL_GREEN, boil_amp=0.09):
    uv_lay = bm.loops.layers.uv.verify()
    z_ax = up_dir.normalized()
    x_ax, y_ax = safe_ortho(z_ax)

    bot_v = bm.verts.new(center - z_ax * (rz * 0.65))
    lat_rings = []
    for r_i in range(1, rings_n):
        v_t = r_i / float(rings_n)
        phi = -0.32 * math.pi + v_t * (0.82 * math.pi)
        cp, sp = math.cos(phi), math.sin(phi)
        ring = []
        for j in range(segs):
            th = (2.0 * math.pi * j) / segs
            ct, st = math.cos(th), math.sin(th)
            offset = x_ax * (rx * cp * ct) + y_ax * (ry * cp * st) + z_ax * (rz * sp)
            p = center + offset
            if boil_amp > 0.0:
                disp = 1.0 + boil_amp * fbm3(p.x * 2.4, p.y * 2.4, p.z * 2.4, octaves=2)
                p = center + offset * disp
            ring.append(bm.verts.new(p))
        lat_rings.append(ring)
    top_v = bm.verts.new(center + z_ax * (rz * 1.03))

    for j in range(segs):
        jn = (j + 1) % segs
        try:
            f = bm.faces.new((bot_v, lat_rings[0][jn], lat_rings[0][j]))
            f.material_index = mat_idx; f.smooth = True
        except ValueError:
            pass
    for r_i in range(len(lat_rings) - 1):
        v0, v1 = r_i / len(lat_rings), (r_i + 1) / len(lat_rings)
        for j in range(segs):
            jn = (j + 1) % segs
            try:
                f = bm.faces.new((lat_rings[r_i][j], lat_rings[r_i][jn], lat_rings[r_i + 1][jn], lat_rings[r_i + 1][j]))
                f.material_index = mat_idx; f.smooth = True
                for lp, uv in zip(f.loops, ((j / segs, v0), ((j + 1) / segs, v0), ((j + 1) / segs, v1), (j / segs, v1))):
                    lp[uv_lay].uv = uv
            except ValueError:
                pass
    for j in range(segs):
        jn = (j + 1) % segs
        try:
            f = bm.faces.new((lat_rings[-1][j], lat_rings[-1][jn], top_v))
            f.material_index = mat_idx; f.smooth = True
        except ValueError:
            pass

def add_crisp_box(bm, center, forward, up_hint, sx, sy, sz, mat_idx=MAT_DARK_IRON, skip_bottom=False, top_mat=None):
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
    for q, m_i in quads:
        try:
            f = bm.faces.new(q); f.material_index = m_i; f.smooth = False
        except ValueError:
            pass

def add_rusted_shackle_cuff(bm, center, axis, radius, height, mat_band=MAT_RUST_STEEL, mat_bolt=MAT_DARK_IRON):
    """Membangun borgol/gelang besi eksperimen ruko berkarat di pergelangan tangan & kaki RukoLurker."""
    ax = axis.normalized()
    u_vec, v_vec = safe_ortho(ax)
    hh = height * 0.5
    pts = [center - ax * hh, center - ax * (hh * 0.65), center + ax * (hh * 0.65), center + ax * hh]
    rads = [(radius * 0.94, radius * 0.94), (radius * 1.06, radius * 1.06),
            (radius * 1.06, radius * 1.06), (radius * 0.94, radius * 0.94)]
    add_lofted_form(bm, pts, rads, mat_idx=mat_band, sides=CFG['servo_sides'],
                    squareness=0.35, smooth=False)
    # 2 Heavy Lock Lugs / Broken Chain Brackets on the sides of the shackle
    for s in (-1.0, 1.0):
        lug_p = center + u_vec * (radius * 1.05 * s)
        add_crisp_box(bm, lug_p, ax, u_vec * s, height * 0.55, height * 0.80, radius * 0.34, mat_bolt)

def add_hydraulic_piston(bm, p_a, p_b, radius=0.042):
    vec = p_b - p_a
    if vec.length < 1e-4:
        return
    d = vec.normalized()
    u_vec, _ = safe_ortho(d)
    split = p_a.lerp(p_b, 0.56)
    sides = max(5, CFG['cable_sides'] + 1)

    add_crisp_box(bm, p_a, d, u_vec, radius * 1.7, radius * 1.7, radius * 1.4, MAT_DARK_IRON)
    add_crisp_box(bm, p_b, d, u_vec, radius * 1.5, radius * 1.5, radius * 1.2, MAT_DARK_IRON)
    pts = [p_a + d * (radius * 0.4), split - d * (radius * 0.35), split, split + d * (radius * 0.25), p_b - d * (radius * 0.4)]
    rads = [(radius, radius), (radius, radius), (radius * 1.26, radius * 1.26), (radius * 0.54, radius * 0.54), (radius * 0.54, radius * 0.54)]
    add_lofted_form(bm, pts, rads, sides=sides,
                    seg_materials=[MAT_RUST_STEEL, MAT_DARK_IRON, MAT_DARK_IRON, MAT_CHROME],
                    cap_start=False, cap_end=False, smooth=True)

def add_cable_or_vein(bm, ctrl_pts, radius=0.032, mat_idx=MAT_CABLE, ribs=False):
    pts = catmull_rom_chain(ctrl_pts, subdivisions=CFG['cable_sub'])
    rads = [(radius, radius) for _ in pts]
    add_lofted_form(bm, pts, rads, mat_idx=mat_idx, sides=CFG['cable_sides'],
                    rib_amp=(0.14 if ribs else 0.0), rib_freq=max(8.0, len(pts) * 1.1),
                    cap_start=False, cap_end=False, smooth=True)

def add_muscle_bundle(bm, p_a, p_b, bow_vec, rx_mid, rz_mid, mat_idx=MAT_PALE_HIDE, end_mat=MAT_DARK_GORE):
    segs, sides = CFG['musc_segs'], CFG['musc_sides']
    pts, rads = [], []
    for i in range(segs):
        t = i / (segs - 1)
        bell = math.sin(math.pi * t) ** 0.68
        pts.append(p_a.lerp(p_b, t) + bow_vec * (math.sin(math.pi * t) ** 1.08))
        rs = 0.22 + 0.78 * bell
        rads.append((rx_mid * rs, rz_mid * rs))
    add_lofted_form(bm, pts, rads, mat_idx=mat_idx, sides=sides,
                    striation_amp=0.14, striation_freq=5.0, smooth=True,
                    cap_start=False, cap_end=False, end_mat_idx=end_mat)

def add_razor_spike(bm, base_pos, dir_vec, bend_vec, length, rx_base, rz_base, mat_idx=MAT_OLD_BONE, segs=3, sides=3):
    d, b = dir_vec.normalized(), bend_vec.normalized()
    pts, rads = [], []
    for i in range(segs):
        t = i / (segs - 1)
        pts.append(base_pos + d * (length * t) + b * (length * 0.28 * (t * t)))
        tp = (1.0 - t) ** 0.80
        rads.append((max(0.002, rx_base * tp), max(0.002, rz_base * tp)))
    add_lofted_form(bm, pts, rads, mat_idx=mat_idx, sides=sides,
                    cap_start=False, taper_to_tip=True, smooth=False)

def add_curved_shell_plate(
    bm, grid, outward_hint, thickness=0.065, mat_outer=MAT_OLD_BONE, mat_inner=MAT_DARK_GORE,
    rib_cols=(), seam_rows=(), solid_back=True
):
    """Membangun pelat tulang daun telinga akustik / pelat bahu dengan rusuk gelombang radar."""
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
            th = thickness * (0.42 if is_border else 1.0)
            if not is_border:
                if j in rib_cols:
                    th *= 1.55
                elif i in seam_rows:
                    th *= 0.52
            outer_v[i][j] = bm.verts.new(p + n * th)
            if solid_back or is_border:
                inner_v[i][j] = bm.verts.new(p)

    for i in range(nu - 1):
        for j in range(nv - 1):
            uvs = ((i / (nu - 1), j / (nv - 1)), ((i + 1) / (nu - 1), j / (nv - 1)),
                   ((i + 1) / (nu - 1), (j + 1) / (nv - 1)), (i / (nu - 1), (j + 1) / (nv - 1)))
            try:
                fo = bm.faces.new((outer_v[i][j], outer_v[i + 1][j], outer_v[i + 1][j + 1], outer_v[i][j + 1]))
                fo.material_index = mat_outer; fo.smooth = True
                for lp, uv in zip(fo.loops, uvs):
                    lp[uv_lay].uv = uv
            except ValueError:
                pass
            if solid_back:
                try:
                    fi = bm.faces.new((inner_v[i][j], inner_v[i][j + 1], inner_v[i + 1][j + 1], inner_v[i + 1][j]))
                    fi.material_index = mat_inner; fi.smooth = True
                except ValueError:
                    pass

    for j in range(nv - 1):
        for vs in ((outer_v[0][j], outer_v[0][j + 1], inner_v[0][j + 1], inner_v[0][j]),
                   (outer_v[-1][j + 1], outer_v[-1][j], inner_v[-1][j], inner_v[-1][j + 1])):
            try:
                f = bm.faces.new(vs); f.material_index = mat_outer; f.smooth = False
            except ValueError:
                pass
    for i in range(nu - 1):
        for vs in ((outer_v[i + 1][0], outer_v[i][0], inner_v[i][0], inner_v[i + 1][0]),
                   (outer_v[i][nv - 1], outer_v[i + 1][nv - 1], inner_v[i + 1][nv - 1], inner_v[i][nv - 1])):
            try:
                f = bm.faces.new(vs); f.material_index = mat_outer; f.smooth = False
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
# SUB-TILE UV MAPPER, VERTEX COLOR CONCRETE-DUST BAKER & PART FINALIZER
# ==============================================================================
def _tri_wave01(val):
    m = val % 2.0
    return (2.0 - m) if m > 1.0 else m

def remap_bmesh_uvs_to_mutant_beast(bm):
    uv_lay = bm.loops.layers.uv.verify()
    for f in bm.faces:
        u0, u1, v0, v1 = MUTANT_BEAST_UV_TILES.get(f.material_index, MUTANT_BEAST_UV_TILES[MAT_PALE_HIDE])
        us = [lp[uv_lay].uv[0] for lp in f.loops]
        vs = [lp[uv_lay].uv[1] for lp in f.loops]
        if (max(us) - min(us) if us else 0.0) < 1e-4 and (max(vs) - min(vs) if vs else 0.0) < 1e-4:
            nx, ny, nz = abs(f.normal.x), abs(f.normal.y), abs(f.normal.z)
            for lp in f.loops:
                co = lp.vert.co
                if nz >= nx and nz >= ny:
                    ru, rv = co.x * 0.68, co.y * 0.68
                elif nx >= ny and nx >= nz:
                    ru, rv = co.y * 0.68, co.z * 0.68
                else:
                    ru, rv = co.x * 0.68, co.z * 0.68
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
            is_glow = m_idx in (MAT_VOCAL_GREEN, MAT_TENDON_TEAL)
            for l_idx in poly.loop_indices:
                v = verts[me.loops[l_idx].vertex_index]
                if is_glow:
                    pulse = 0.88 + 0.12 * noise3(v.co.x * 3.0, v.co.y * 3.0, v.co.z * 3.0)
                    ca.data[l_idx].color = (min(1.0, br * pulse), min(1.0, bg * pulse), min(1.0, bb * pulse), ba)
                else:
                    dust = fbm3(v.co.x * 2.4, v.co.y * 2.4, v.co.z * 2.4, octaves=2)
                    ao = max(0.55, min(1.16, 0.90 + 0.14 * v.normal.z + 0.18 * dust))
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
# PEMBANGUN 21 MESHPARTS RUKOLURKER (17 BODY PARTS + 4 COMP_* DESTRUCTIBLES)
# ==============================================================================
def build_upper_torso(col, mats, out_list):
    """
    1. UpperTorso:
    - Dada & bahu lebar serta lebih tinggi dari pinggul, miring menunduk rendah ke arah leher/kepala
      (tinggi total dari ground_z = -2.55 ke puncak spine Z = +0.97 adalah 3.52 stud -> muat pintu ruko!).
    - Kulit pucat abu-abu keriput (Naked Mole Rat), tulang belikat (scapula), tulang rusuk gading,
      dan punuk ruas tulang belakang menonjol tajam di atas jaringan otot merah terkelupas!
    """
    bm = bmesh.new()

    # 1. Hunched Pale Wrinkled Mole-Rat Thorax Core (tilted down toward Neck at Z=0.14)
    core_st = [
        (Vector((0.0, -0.30, 0.05)), (0.50, 0.40)),  # Narrow tucked waist transition
        (Vector((0.0,  0.32, 0.22)), (0.74, 0.56)),
        (Vector((0.0,  0.98, 0.34)), (0.94, 0.68)),  # Broad hunched ribcage
        (Vector((0.0,  1.54, 0.32)), (0.98, 0.66)),  # Wide Vampire-Bat shoulder girdle
        (Vector((0.0,  1.96, 0.22)), (0.68, 0.50)),  # Forward-drooping neck slope
        (Vector((0.0,  2.22, 0.14)), (0.44, 0.38)),  # Low-hung Neck socket
    ]
    c_pts = catmull_rom_chain([s[0] for s in core_st], 2)
    c_rads = []
    for idx in range(len(c_pts)):
        u = idx / (len(c_pts) - 1) * (len(core_st) - 1)
        i0 = min(len(core_st) - 2, int(u)); f = u - i0
        c_rads.append((core_st[i0][1][0] * (1 - f) + core_st[i0 + 1][1][0] * f,
                       core_st[i0][1][1] * (1 - f) + core_st[i0 + 1][1][1] * f))
    add_lofted_form(
        bm, c_pts, c_rads, mat_idx=MAT_PALE_HIDE, sides=CFG['torso_sides'],
        keel=0.55, rib_amp=0.045, rib_freq=15.0,
        striation_amp=0.06, striation_freq=8.0, boil_amp=0.06, smooth=True
    )

    # 2. Flayed Crimson Dorsal Spine Split + 6 Sharp Protruding Chalk-Bone Vertebrae Spikes!
    spine_bed_pts = [Vector((0.0, 0.02, 0.56)), Vector((0.0, 0.92, 0.76)), Vector((0.0, 1.76, 0.68))]
    add_lofted_form(bm, spine_bed_pts, [(0.22, 0.10), (0.32, 0.15), (0.22, 0.10)],
                    mat_idx=MAT_FLESH, sides=6, striation_amp=0.10, striation_freq=6.0, smooth=True)

    for sp_i in range(6):
        u_sp = sp_i / 5.0
        y_sp = 0.08 + u_sp * 1.66
        z_sp = 0.60 + 0.18 * math.sin(math.pi * u_sp)
        # Vertebral bone knuckle + sharp swept-back dorsal spinous process (peaking at Z <= 0.97!)
        add_crisp_box(bm, Vector((0.0, y_sp, z_sp)), Vector((0, 1, 0)), Vector((0, 0, 1)),
                      0.22, 0.15, 0.11, MAT_OLD_BONE)
        add_razor_spike(bm, Vector((0.0, y_sp, z_sp + 0.04)),
                        Vector((0.0, -0.68, 0.73)), Vector((0.0, -0.5, 0.85)),
                        length=0.26, rx_base=0.048, rz_base=0.066, mat_idx=MAT_OLD_BONE, segs=3)

    # 3. Prominent Protruding Bone Scapula Blades (Tulang Belikat Menonjol Tajam!) & Exposed Ribcage
    n_ribs = CFG['ribs']
    for r_idx in range(n_ribs):
        t = r_idx / max(1, n_ribs - 1)
        y_rib = 0.02 + t * 1.72
        w_rib = 0.76 + 0.28 * math.sin(math.pi * (t * 0.82 + 0.12))
        z_top = 0.56 + 0.20 * math.sin(math.pi * t)
        z_bot = -0.36 - 0.14 * math.sin(math.pi * t)
        for s in (-1.0, 1.0):
            rib_pts = [
                Vector((0.18 * s, y_rib - 0.04, z_top)),
                Vector((w_rib * 0.90 * s, y_rib + 0.06, (z_top + z_bot) * 0.58)),
                Vector((w_rib * 1.05 * s, y_rib + 0.02, (z_top + z_bot) * 0.16)),
                Vector((w_rib * 0.62 * s, y_rib - 0.08, z_bot + 0.05)),
                Vector((0.16 * s, y_rib - 0.12, z_bot)),
            ]
            add_lofted_form(bm, rib_pts, [(0.052, 0.038)] * 5,
                            mat_idx=MAT_OLD_BONE, sides=4, cap_start=False, cap_end=False, smooth=False)

    # Ventral Carbon/Iron Sternum Keel
    for k in range(3):
        add_crisp_box(bm, Vector((0.0, 0.35 + k * 0.58, -0.45)), Vector((0, 1, 0)), Vector((0, 0, -1)),
                      0.34, 0.40, 0.10, MAT_CARBON, top_mat=MAT_DARK_IRON)

    for s in (-1.0, 1.0):
        # Sharp Angular Bat Scapula Bone Ridge jutting up above each shoulder!
        scap_pts = [
            Vector((0.36 * s, 0.88, 0.68)),
            Vector((0.76 * s, 1.38, 0.86)),
            Vector((1.06 * s, 1.56, 0.44)),
        ]
        add_lofted_form(bm, scap_pts, [(0.08, 0.05), (0.16, 0.10), (0.11, 0.06)],
                        mat_idx=MAT_OLD_BONE, sides=4, squareness=0.55, smooth=False)
        add_razor_spike(bm, Vector((0.76 * s, 1.38, 0.84)), Vector((0.45 * s, -0.55, 0.70)),
                        Vector((0.2 * s, -0.4, 0.9)), length=0.19, rx_base=0.052, rz_base=0.038, mat_idx=MAT_OLD_BONE)

        # Dry Sinewy Shoulder & Pectoral Strands + Rusted Lab Harness Collar & Hanging Sensor Cables
        add_muscle_bundle(bm, Vector((0.24 * s, 0.65, 0.64)), Vector((1.08 * s, 1.46, 0.20)),
                          Vector((0.14 * s, 0.0, 0.18)), 0.22, 0.16, mat_idx=MAT_PALE_HIDE)
        add_muscle_bundle(bm, Vector((0.30 * s, 1.88, 0.34)), Vector((1.12 * s, 1.44, 0.06)),
                          Vector((0.14 * s, 0.12, 0.10)), 0.19, 0.15, mat_idx=MAT_FLESH)

        add_rusted_shackle_cuff(bm, Vector((1.10 * s, 1.44, 0.02)), Vector((s, 0.0, 0.0)),
                                radius=0.25, height=0.22, mat_band=MAT_RUST_STEEL)
        add_hydraulic_piston(bm, Vector((0.74 * s, 0.66, 0.24)), Vector((1.06 * s, 1.40, 0.14)), radius=0.042)

        add_cable_or_vein(bm, [
            Vector((0.34 * s, 2.08, 0.12)),
            Vector((0.86 * s, 1.56, -0.26)),
            Vector((0.72 * s, 0.72, -0.42)),
            Vector((0.48 * s, -0.10, -0.14)),
        ], radius=0.032, mat_idx=MAT_CABLE, ribs=True)

    # Lock exact AABB so Center = (0.0000, 0.9600, 0.2100) and dorsal height <= +0.98 (3.53 studs from -2.55!)
    xh, ymin, ymax, zmin, zmax = JOINTS["UT_BBox"]
    lock_exact_bbox(bm, x_half=xh, y_min=ymin, y_max=ymax, z_min=zmin, z_max=zmax)

    return finalize_part_object("UpperTorso", bm, col, mats, out_list)


def build_lower_torso(col, mats, out_list):
    """
    2. LowerTorso:
    - Pinggang sangat cekung/ramping (tucked feline/mantis waist) berkeriput pucat,
      melebar sedikit ke arah panggul belakang dengan tonjolan tulang panggul (iliac crest) gading!
    """
    bm = bmesh.new()

    stations = [
        (Vector((0.0, -0.18,  0.05)), (0.48, 0.38)),
        (Vector((0.0, -0.82,  0.06)), (0.34, 0.28)),  # Deeply tucked starved mantis/feline waist!
        (Vector((0.0, -1.42,  0.10)), (0.64, 0.46)),
        (Vector((0.0, -1.94,  0.08)), (0.62, 0.44)),
        (Vector((0.0, -2.32,  0.06)), (0.36, 0.28)),  # Pangkal ekor di Y = -2.30!
    ]
    pts = catmull_rom_chain([s[0] for s in stations], 2)
    rads = []
    for idx in range(len(pts)):
        u = idx / (len(pts) - 1) * (len(stations) - 1)
        i0 = min(len(stations) - 2, int(u)); f = u - i0
        rads.append((stations[i0][1][0] * (1 - f) + stations[i0 + 1][1][0] * f,
                     stations[i0][1][1] * (1 - f) + stations[i0 + 1][1][1] * f))
    add_lofted_form(bm, pts, rads, mat_idx=MAT_PALE_HIDE, sides=8,
                    rib_amp=0.055, rib_freq=12.0, striation_amp=0.08, striation_freq=7.0, smooth=True)

    # Exposed Lumbar Spine Knuckles along the tucked waist
    for y_l in (-0.52, -0.96, -1.40, -1.84):
        add_crisp_box(bm, Vector((0.0, y_l, 0.38)), Vector((0, 1, 0)), Vector((0, 0, 1)),
                      0.18, 0.20, 0.14, MAT_OLD_BONE)
        add_razor_spike(bm, Vector((0.0, y_l, 0.43)), Vector((0, -0.65, 0.75)), Vector((0, -0.4, 0.9)),
                        length=0.16, rx_base=0.036, rz_base=0.048, mat_idx=MAT_OLD_BONE)

    for s in (-1.0, 1.0):
        # Sharp Angular Bone Iliac Pelvis Crests (visible in preview_rukolurker_only.jpg, upgraded to sculpted bone!)
        ic_a, ic_b = Vector((0.52 * s, -1.24, 0.28)), Vector((0.88 * s, -1.78, 0.24))
        add_crisp_box(bm, (ic_a + ic_b) * 0.5, ic_b - ic_a, Vector((0.45 * s, 0, 1)),
                      0.14, (ic_b - ic_a).length, 0.22, MAT_OLD_BONE)

        # Rusted Hip Restraint Collar & Stretched Flank Tendon
        add_rusted_shackle_cuff(bm, Vector((0.88 * s, -1.56, -0.10)), Vector((s, 0.0, 0.0)),
                                radius=0.24, height=0.20, mat_band=MAT_RUST_STEEL)
        add_muscle_bundle(bm, Vector((0.36 * s, -0.24, 0.10)), Vector((0.78 * s, -1.48, 0.12)),
                          Vector((0.08 * s, 0.0, 0.06)), 0.15, 0.13, mat_idx=MAT_FLESH)

    return finalize_part_object("LowerTorso", bm, col, mats, out_list)


def build_head(col, mats, out_list):
    """
    3. Head:
    - Tengkorak pendek lebar, moncong pesek/tumpul (Vampire Bat + Naked Mole Rat),
      TANPA RONGGA MATA (tertutup kulit pucat keriput, jaringan parut & staples bedah besi!),
      lubang hidung corong kelelawar besar menghadap depan (+Y sampai Y = +3.22 -> total panjang 5.52 stud!)
      dan 2 taring depan tipis tajam!
    """
    bm = bmesh.new()

    # 1. Short, Wide, Blunt Eyeless Bat/Mole-Rat Cranium (Y = 2.06 to 3.18)
    skull_st = [
        (Vector((0.0, 2.06,  0.14)), (0.42, 0.36)),  # Wrinkled neck base
        (Vector((0.0, 2.42,  0.22)), (0.58, 0.44)),  # Broad temporal skull dome
        (Vector((0.0, 2.78,  0.20)), (0.54, 0.40)),  # Eyeless scarred orbital dome
        (Vector((0.0, 3.04,  0.12)), (0.42, 0.30)),  # Short pug bat-muzzle
        (Vector((0.0, 3.20,  0.08)), (0.30, 0.22)),  # Blunt leaf-nose pad!
    ]
    s_pts = catmull_rom_chain([s[0] for s in skull_st], 2)
    s_rads = []
    for idx in range(len(s_pts)):
        u = idx / (len(s_pts) - 1) * (len(skull_st) - 1)
        i0 = min(len(skull_st) - 2, int(u)); f = u - i0
        s_rads.append((skull_st[i0][1][0] * (1 - f) + skull_st[i0 + 1][1][0] * f,
                       skull_st[i0][1][1] * (1 - f) + skull_st[i0 + 1][1][1] * f))
    add_lofted_form(bm, s_pts, s_rads, mat_idx=MAT_PALE_HIDE, sides=10,
                    squareness=0.32, rib_amp=0.05, rib_freq=10.0, boil_amp=0.05, smooth=True)

    # 2. Vampire-Bat Horseshoe Leaf-Nose Funnel & Twin Large Forward-Facing Nostrils (+Y at Y = 3.22!)
    add_crisp_box(bm, Vector((0.0, 3.20, 0.12)), Vector((0, 1, 0)), Vector((0, 0, 1)),
                  0.46, 0.10, 0.28, MAT_DARK_GORE)
    # Pointed upper bat nose-leaf spear tip
    add_razor_spike(bm, Vector((0.0, 3.21, 0.22)), Vector((0.0, 0.25, 0.96)), Vector((0.0, -0.3, 0.9)),
                    length=0.22, rx_base=0.11, rz_base=0.04, mat_idx=MAT_PALE_HIDE, segs=3)
    for s in (-1.0, 1.0):
        # Deep flared forward-facing nostril funnels
        n_c = Vector((0.13 * s, 3.22, 0.11))
        add_lofted_form(bm, [n_c - Vector((0, 0.08, 0)), n_c], [(0.085, 0.105), (0.095, 0.115)],
                        mat_idx=MAT_DARK_GORE, sides=6, cap_start=False, cap_end=True, smooth=True)

    # 3. BLIND EYELESS SCAR TISSUE + SURGICAL IRON STAPLES (Zero eyeballs â€” sealed pale skin scars!)
    for s in (-1.0, 1.0):
        scar_a = Vector((0.24 * s, 2.94, 0.28))
        scar_b = Vector((0.50 * s, 2.66, 0.22))
        add_cable_or_vein(bm, [scar_a, (scar_a + scar_b) * 0.5 + Vector((0.03 * s, 0.03, 0.02)), scar_b],
                          radius=0.028, mat_idx=MAT_DARK_GORE)
        # 3 Surgical Iron Staples stitching the blind eye-skin shut!
        for st_i in range(3):
            p_st = scar_a.lerp(scar_b, 0.22 + st_i * 0.28) + Vector((0.02 * s, 0.02, 0.015))
            add_crisp_box(bm, p_st, Vector((-0.6 * s, 0.6, 0.5)), Vector((0.5 * s, 0.5, 0.7)),
                          0.022, 0.085, 0.024, MAT_DARK_IRON)

        # Acoustic Nerve Implant Bolts on Temples (mounting sockets for Comp_AcousticCrest)
        add_crisp_box(bm, Vector((0.52 * s, 2.58, 0.34)), Vector((s, 0.1, 0.3)), Vector((0, 0, 1)),
                      0.14, 0.14, 0.12, MAT_DARK_IRON)

    # 4. Short Wide Lower Jaw + 2 Thin Needle Vampire-Bat / Mole-Rat Front Fangs!
    j_pts = [Vector((0.0, 2.30, -0.06)), Vector((0.0, 2.76, -0.18)), Vector((0.0, 3.12, -0.16))]
    j_rads = [(0.42, 0.14), (0.34, 0.12), (0.22, 0.10)]
    add_lofted_form(bm, j_pts, j_rads, mat_idx=MAT_PALE_HIDE, sides=8, squareness=0.38, smooth=True)
    add_lofted_form(bm, [p + Vector((0, 0, 0.05)) for p in j_pts], [(r[0] * 0.78, 0.06) for r in j_rads],
                    mat_idx=MAT_DARK_GORE, sides=6, smooth=True)

    for s in (-1.0, 1.0):
        # 2 Thin, Razor-Sharp Front Vampire Fangs + smaller inner incisors
        add_razor_spike(bm, Vector((0.15 * s, 3.12, 0.00)), Vector((0.02 * s, 0.16, -0.98)),
                        Vector((0.0, -0.28, 0.0)), length=0.26, rx_base=0.028, rz_base=0.036, mat_idx=MAT_OLD_BONE, segs=4)
        add_razor_spike(bm, Vector((0.05 * s, 3.16, -0.01)), Vector((0.0, 0.20, -0.98)),
                        Vector((0.0, -0.20, 0.0)), length=0.15, rx_base=0.020, rz_base=0.024, mat_idx=MAT_OLD_BONE, segs=3)
        add_razor_spike(bm, Vector((0.11 * s, 3.06, -0.14)), Vector((0.02 * s, 0.22, 0.96)),
                        Vector((0.0, -0.18, 0.0)), length=0.16, rx_base=0.022, rz_base=0.028, mat_idx=MAT_OLD_BONE, segs=3)

    return finalize_part_object("Head", bm, col, mats, out_list)


def build_optic_visor(col, mats, out_list):
    """
    4. OpticVisor:
    - Celah sensorik tipis bentuk V / Y terbalik di dahi & pelipis TANPA BOLA MATA.
    - Berwarna hijau lumut pendar pucat (RGB ~ 165, 240, 145) dan otomatis menjadi Enum.Material.Neon di Roblox!
    """
    bm = bmesh.new()

    apex = Vector((0.0, 2.94, 0.44))
    crown_stem = Vector((0.0, 2.66, 0.54))
    # Batang atas Y-terbalik di tengah dahi
    add_lofted_form(bm, [crown_stem, apex], [(0.018, 0.016), (0.030, 0.024)],
                    mat_idx=MAT_VOCAL_GREEN, sides=5, smooth=True)

    # Dua cabang celah sensorik tipis menyapu dari dahi ke pelipis kiri & kanan (Inverted-V/Y)
    for s in (-1.0, 1.0):
        slit_pts = [
            apex,
            Vector((0.18 * s, 2.96, 0.40)),
            Vector((0.36 * s, 2.86, 0.36)),
            Vector((0.50 * s, 2.70, 0.34)),
        ]
        slit_rads = [(0.028, 0.022), (0.026, 0.020), (0.022, 0.018), (0.012, 0.010)]
        add_lofted_form(bm, slit_pts, slit_rads, mat_idx=MAT_VOCAL_GREEN, sides=5, smooth=True)

    return finalize_part_object("OpticVisor", bm, col, mats, out_list)


def build_acoustic_crest(col, mats, out_list):
    """
    18. Comp_AcousticCrest (Destructible):
    - Sepasang pelat tulang daun telinga kelelawar raksasa seperti parabola radar akustik
      di mahkota & sisi Head, melebar ke +-X (rentang total 2.44 stud, kontrak: 2.2 - 2.6 stud!)
      dan melengkung sedikit ke belakang (-Y).
    """
    bm = bmesh.new()
    exp_v = Vector((0.0, -EXPLODED_COMP_OFFSET * 0.35, EXPLODED_COMP_OFFSET * 0.65))

    # Central Cranial Bone Bridge uniting left & right acoustic dishes across the skull crown
    bridge_pts = [Vector((-0.34, 2.58, 0.48)) + exp_v, Vector((0.0, 2.62, 0.56)) + exp_v, Vector((0.34, 2.58, 0.48)) + exp_v]
    add_lofted_form(bm, bridge_pts, [(0.11, 0.06), (0.14, 0.07), (0.11, 0.06)],
                    mat_idx=MAT_OLD_BONE, sides=5, squareness=0.45, smooth=False)

    nu, nv = CFG['crest_u'], CFG['crest_v']
    for s in (-1.0, 1.0):
        # Parabolic Scalloped Bat-Ear Bone Dish flaring from X = Â±0.30 out to X = Â±1.21 (total span = 2.44 studs!)
        grid = []
        for i in range(nu):
            u = i / (nu - 1)  # 0 = inner skull root, 1 = outer lateral parabolic wingtip
            row = []
            for j in range(nv):
                v = j / (nv - 1)  # 0 = lower anterior tragus rim, 1 = upper dorsal pinna crest
                # Scalloped bat-wing acoustic ridges between bone struts
                scallop = 0.045 * math.sin(v * math.pi * 3.0) * (u ** 0.8)
                span_profile = math.sin(math.pi * (0.12 + 0.76 * v))
                x = s * (0.28 + u * (0.91 * (0.68 + 0.32 * span_profile)))
                # Concave forward-facing parabolic dish curving back (-Y) toward outer tip
                dish_cup = 0.16 * math.sin(math.pi * u) * math.sin(math.pi * v)
                y = 2.74 - (u ** 1.18) * 0.66 - (1.0 - span_profile) * 0.18 - dish_cup + scallop
                z = 0.24 + v * (0.34 + 0.38 * (u ** 0.85)) + 0.08 * math.sin(math.pi * u)
                row.append(Vector((x, y, z)) + exp_v)
            grid.append(row)

        rib_c = tuple(k for k in range(1, nv - 1, 2))
        add_curved_shell_plate(
            bm, grid, outward_hint=Vector((-0.25 * s, -0.85, 0.45)),
            thickness=0.055, mat_outer=MAT_OLD_BONE, mat_inner=MAT_DARK_GORE,
            rib_cols=rib_c, solid_back=True
        )

        # Sharp Calcified Bone Pinna Tips & Inner Tragus Acoustic Horn Spike
        add_razor_spike(bm, Vector((1.14 * s, 2.08, 0.86)) + exp_v,
                        Vector((0.55 * s, -0.45, 0.70)), Vector((0.2 * s, -0.5, 0.8)),
                        length=0.22, rx_base=0.048, rz_base=0.036, mat_idx=MAT_OLD_BONE, segs=3)
        add_razor_spike(bm, Vector((0.46 * s, 2.72, 0.26)) + exp_v,
                        Vector((0.42 * s, 0.55, 0.72)), Vector((0.0, -0.2, 1.0)),
                        length=0.20, rx_base=0.036, rz_base=0.028, mat_idx=MAT_OLD_BONE, segs=3)

        # Rusted Surgical Acoustic Hinge Clamp at Ear Root
        add_crisp_box(bm, Vector((0.36 * s, 2.58, 0.40)) + exp_v, Vector((s, -0.2, 0.3)), Vector((0, 0, 1)),
                      0.14, 0.24, 0.16, MAT_RUST_STEEL)

    # Kunci rentang X tepat di [-1.22, +1.22] -> Total Span = 2.44 stud (100% di dalam 2.2 - 2.6 stud!)
    for v in bm.verts:
        v.co.x = max(-1.22, min(1.22, v.co.x))
    min(bm.verts, key=lambda v: v.co.x).co.x = -1.22
    max(bm.verts, key=lambda v: v.co.x).co.x =  1.22

    return finalize_part_object("Comp_AcousticCrest", bm, col, mats, out_list)


def build_vocal_sac(col, mats, out_list):
    """
    19. Comp_VocalSac (Destructible -> Drops VocalSac_T1 on Clean Tear):
    - Kantung suara Katak Tebu / Siamang yang kenyal, menggembung besar & berurat di bawah rahang
      hingga dada atas (+Y, -Z dari kepala), berpendar hijau lumut pucat (RGB ~ 165, 240, 145)!
    """
    bm = bmesh.new()
    exp_v = Vector((0.0, EXPLODED_COMP_OFFSET * 0.45, -EXPLODED_COMP_OFFSET * 0.55))

    # Fleshy Wrinkled Throat Collar Seam + Surgical Resonator Ring attaching to underside of jaw/neck
    collar_pts = [Vector((0.0, 1.62, 0.02)) + exp_v, Vector((0.0, 2.18, -0.04)) + exp_v, Vector((0.0, 2.74, -0.10)) + exp_v]
    add_lofted_form(bm, collar_pts, [(0.34, 0.12), (0.48, 0.15), (0.30, 0.10)],
                    mat_idx=MAT_PALE_HIDE, sides=8, smooth=True)

    # Main Distended Siamang / Cane-Toad Bioluminescent Gular Vocal Pouch!
    sac_center = Vector((0.0, 2.20, -0.34)) + exp_v
    add_bio_dome_lobe(
        bm, sac_center, rx=0.50, ry=0.62, rz=0.44,
        up_dir=Vector((0.0, 0.35, -0.94)),
        rings_n=5, segs=CFG['sac_sides'], mat_idx=MAT_VOCAL_GREEN, boil_amp=0.08
    )

    # Secondary Lateral Acoustic Resonance Chambers (gives an organic frog/siamang double-cheek bulge!)
    for s in (-1.0, 1.0):
        add_bio_dome_lobe(
            bm, Vector((0.28 * s, 2.26, -0.28)) + exp_v, rx=0.28, ry=0.38, rz=0.30,
            up_dir=Vector((0.45 * s, 0.30, -0.84)),
            rings_n=4, segs=8, mat_idx=MAT_VOCAL_GREEN, boil_amp=0.07
        )

    # Raised Pulsing Organic Blood-Vessels / Veins wrapping around the translucent green vocal sac!
    n_veins = CFG['veins']
    for v_i in range(n_veins):
        ang = -1.15 + (2.30 * v_i) / max(1, n_veins - 1)
        sx = math.sin(ang)
        cy = math.cos(ang)
        vein_pts = [
            Vector((0.36 * sx, 2.18 + 0.44 * cy, -0.04)) + exp_v,
            Vector((0.53 * sx, 2.22 + 0.58 * cy, -0.30)) + exp_v,
            Vector((0.34 * sx, 2.24 + 0.46 * cy, -0.58)) + exp_v,
            Vector((0.06 * sx, 2.20 + 0.18 * cy, -0.74)) + exp_v,
        ]
        add_cable_or_vein(bm, vein_pts, radius=0.024, mat_idx=MAT_DARK_GORE, ribs=False)

    return finalize_part_object("Comp_VocalSac", bm, col, mats, out_list)


def build_tail(col, mats, out_list):
    """
    5. Tail:
    - Ekor ramping beruas-ruas keras (segmented ossified vertebrae) dengan ujung runcing seperti
      tulang ekor untuk penyeimbang lompatan indoor!
    """
    bm = bmesh.new()
    base = JOINTS["TailJoint"]  # (0.0, -2.30, 0.06)

    ctrl = [
        base,
        Vector((0.0, -2.86, -0.06)),
        Vector((0.0, -3.48, -0.10)),
        Vector((0.0, -4.12,  0.04)),
        Vector((0.0, -4.72,  0.26)),
    ]
    pts = catmull_rom_chain(ctrl, subdivisions=max(2, CFG['tail_segs'] // 4))
    n_p = len(pts)
    rads = []
    seg_mats = []
    for i in range(n_p):
        t = i / max(1, n_p - 1)
        tp = (1.0 - t) ** 0.72
        # Segmented bony nodule swellings along the slender tail!
        knuckle = 1.0 + 0.24 * math.cos(t * math.pi * CFG['tail_segs'])
        r = max(0.012, 0.16 * tp * knuckle)
        rads.append((r, r * 0.90))
        if i < n_p - 1:
            seg_mats.append(MAT_OLD_BONE if (i % 2 == 1 or t > 0.76) else MAT_PALE_HIDE)

    add_lofted_form(bm, pts, rads, mat_idx=MAT_OLD_BONE, sides=6,
                    squareness=0.35, seg_materials=seg_mats,
                    cap_start=True, taper_to_tip=True, smooth=False)

    # Sharp Segmented Caudal Vertebrae Barbs along the top of the tail + Ossified Bone Stinger Tip!
    for k in range(1, min(6, n_p - 2), 2):
        t_dir = (pts[k + 1] - pts[k - 1]).normalized()
        add_razor_spike(bm, pts[k] + Vector((0, 0, 0.05)), (Vector((0, 0, 1)) + t_dir * 0.6), t_dir,
                        length=0.14, rx_base=0.026, rz_base=0.036, mat_idx=MAT_OLD_BONE, segs=3)

    tip_dir = (pts[-1] - pts[-2]).normalized()
    add_razor_spike(bm, pts[-2], tip_dir, Vector((0, 0, 0.35)),
                    length=0.34, rx_base=0.045, rz_base=0.055, mat_idx=MAT_OLD_BONE, segs=3, sides=4)

    return finalize_part_object("Tail", bm, col, mats, out_list)


def build_front_upper_arm(col, mats, out_list, leg_key):
    """
    6 & 9. FL_UpperLeg / FR_UpperLeg:
    - Lengan atas berotot kering berkeriput pucat, bahu menonjol keluar (+-X).
    """
    bm = bmesh.new()
    hip, knee = JOINTS[leg_key]["Hip"], JOINTS[leg_key]["Knee"]
    s = 1.0 if hip.x > 0 else -1.0

    # Inner Bony/Carbon Humerus Core + Dry Striated Muscle Bundles
    add_crisp_box(bm, (hip + knee) * 0.5, knee - hip, Vector((1, 0, 0)),
                  0.16, (knee - hip).length * 0.90, 0.16, MAT_CARBON)

    add_muscle_bundle(bm, hip, knee, Vector(( 0.10 * s,  0.14, 0.04)), 0.24, 0.27, mat_idx=MAT_PALE_HIDE)
    add_muscle_bundle(bm, hip, knee, Vector(( 0.12 * s, -0.14, 0.02)), 0.20, 0.23, mat_idx=MAT_FLESH)
    add_muscle_bundle(bm, hip, knee, Vector((-0.07 * s,  0.03, 0.02)), 0.17, 0.19, mat_idx=MAT_DARK_GORE)

    # Protruding Bony Deltoid / Shoulder Spur (+-X)
    add_razor_spike(bm, hip + Vector((0.12 * s, 0.04, 0.08)), Vector((0.65 * s, -0.35, 0.68)),
                    Vector((0.2 * s, -0.4, 0.9)), length=0.22, rx_base=0.065, rz_base=0.052, mat_idx=MAT_OLD_BONE)

    return finalize_part_object(f"{leg_key}_UpperLeg", bm, col, mats, out_list)


def build_front_lower_arm(col, mats, out_list, leg_key):
    """
    7 & 10. FL_LowerLeg / FR_LowerLeg:
    - Lengan bawah ramping panjang dengan SIRIP TULANG TIPIS DI SIKU (kontrak Section 4A!)
      dan gelang borgol besi berkarat di pergelangan.
    """
    bm = bmesh.new()
    knee, ankle = JOINTS[leg_key]["Knee"], JOINTS[leg_key]["Ankle"]
    s = 1.0 if knee.x > 0 else -1.0

    # Twin Slender Radius & Ulna Forearm Bones + Dry Tendons
    for y_off in (-0.055, 0.055):
        p0 = knee + Vector((0.0, y_off, 0.0))
        p1 = ankle + Vector((0.0, y_off * 0.82, 0.0))
        add_crisp_box(bm, (p0 + p1) * 0.5, p1 - p0, Vector((1, 0, 0)),
                      0.09, (p1 - p0).length * 0.94, 0.085, MAT_OLD_BONE)

    add_muscle_bundle(bm, knee, ankle, Vector((0.05 * s, -0.06, 0.02)), 0.14, 0.16, mat_idx=MAT_PALE_HIDE)
    add_muscle_bundle(bm, knee, ankle, Vector((-0.04 * s, 0.05, 0.0)), 0.11, 0.12, mat_idx=MAT_FLESH)

    # SIRIP TULANG TIPIS DI SIKU (Thin Triangular Bat/Mantis Bone Elbow Fin sweeping back!)
    fin_grid = [
        [
            knee + Vector((0.04 * s, -0.06,  0.06)),
            knee.lerp(ankle, 0.24) + Vector((0.04 * s, -0.05, 0.0)),
            knee.lerp(ankle, 0.52) + Vector((0.03 * s, -0.04, 0.0)),
        ],
        [
            knee + Vector((0.12 * s, -0.44,  0.14)),
            knee.lerp(ankle, 0.22) + Vector((0.10 * s, -0.36, -0.02)),
            knee.lerp(ankle, 0.52) + Vector((0.05 * s, -0.10, 0.0)),
        ],
    ]
    add_curved_shell_plate(bm, fin_grid, Vector((s, -0.2, 0.1)), thickness=0.028,
                           mat_outer=MAT_OLD_BONE, mat_inner=MAT_OLD_BONE, solid_back=True)

    # Broken Rusted Lab Restraint Cuff above the wrist (matches & upgrades preview_rukolurker_only.jpg!)
    cuff_p = knee.lerp(ankle, 0.68)
    add_rusted_shackle_cuff(bm, cuff_p, ankle - knee, radius=0.165, height=0.18, mat_band=MAT_RUST_STEEL)

    return finalize_part_object(f"{leg_key}_LowerLeg", bm, col, mats, out_list)


def build_front_aye_aye_hand(col, mats, out_list, leg_key):
    """
    8 & 11. FL_Foot / FR_Foot:
    - Cakar depan panjang gaya Aye-Aye: 3 jari tulang panjang bengkok mencengkeram lantai beton
      presisi di ground_z = -2.55 (jari tengah ketuk akustik ekstra panjang!).
    """
    bm = bmesh.new()
    ankle = JOINTS[leg_key]["Ankle"]
    s = 1.0 if ankle.x > 0 else -1.0
    ground_z = JOINTS["GroundZ"]  # -2.55

    palm_center = Vector((ankle.x, ankle.y + 0.22, ground_z + 0.12))
    add_lofted_form(bm, [ankle, palm_center], [(0.13, 0.11), (0.20, 0.08)],
                    mat_idx=MAT_PALE_HIDE, sides=6, squareness=0.45, smooth=True)
    add_crisp_box(bm, Vector((ankle.x, ankle.y + 0.18, ground_z + 0.045)),
                  Vector((0, 1, 0)), Vector((0, 0, 1)), 0.30, 0.28, 0.075, MAT_DARK_GORE)

    # 3 Bent Aye-Aye Skeletal Fingers + Hooked Concrete-Gripping Talons (middle finger extra long & thin!)
    finger_specs = [
        # (dx, reach_y, arch_z, r_thick)
        (-0.18, 0.46, 0.19, 0.044),
        ( 0.00, 0.62, 0.23, 0.036),  # Iconic ultra-elongated slender middle Aye-Aye acoustic tap-finger!
        ( 0.18, 0.46, 0.19, 0.044),
    ]
    for dx, ry, az, rt in finger_specs:
        k0 = palm_center + Vector((dx * 0.55, 0.05, 0.0))
        k1 = Vector((ankle.x + dx * 0.88, palm_center.y + ry * 0.54, ground_z + az))  # High bent spider-knuckle!
        k2 = Vector((ankle.x + dx,        palm_center.y + ry,        ground_z + 0.065))

        add_lofted_form(bm, [k0, k1, k2], [(rt, rt * 0.9), (rt * 0.92, rt * 0.88), (rt * 0.75, rt * 0.72)],
                        mat_idx=MAT_OLD_BONE, sides=4, squareness=0.35,
                        seg_materials=[MAT_PALE_HIDE, MAT_OLD_BONE], cap_start=False, smooth=False)
        # Hooked claw tip gripping down onto ground_z = -2.55
        claw_tip = Vector((ankle.x + dx * 1.05, palm_center.y + ry + 0.22, ground_z))
        add_lofted_form(bm, [k2, k2.lerp(claw_tip, 0.5) + Vector((0, 0, 0.025)), claw_tip],
                        [(rt * 0.82, rt * 0.95), (rt * 0.50, rt * 0.60), (0.004, 0.004)],
                        mat_idx=MAT_OLD_BONE, sides=4, cap_start=False, taper_to_tip=True, smooth=False)

    # Kunci tapak tepat menyentuh lantai ground_z = -2.55!
    for v in bm.verts:
        if v.co.z < ground_z:
            v.co.z = ground_z
    min(bm.verts, key=lambda v: v.co.z).co.z = ground_z

    return finalize_part_object(f"{leg_key}_Foot", bm, col, mats, out_list)


def build_rear_thigh(col, mats, out_list, leg_key):
    """
    12 & 15. RL_UpperLeg / RR_UpperLeg:
    - Paha belakang pegas kucing/belalang ramping menghadap miring ke depan-bawah.
    """
    bm = bmesh.new()
    hip, knee = JOINTS[leg_key]["Hip"], JOINTS[leg_key]["Knee"]
    s = 1.0 if hip.x > 0 else -1.0

    add_crisp_box(bm, (hip + knee) * 0.5, knee - hip, Vector((1, 0, 0)),
                  0.17, (knee - hip).length * 0.90, 0.17, MAT_CARBON)

    add_muscle_bundle(bm, hip, knee, Vector(( 0.11 * s,  0.16, 0.05)), 0.27, 0.32, mat_idx=MAT_PALE_HIDE)
    add_muscle_bundle(bm, hip, knee, Vector(( 0.13 * s, -0.18, 0.02)), 0.23, 0.28, mat_idx=MAT_FLESH)
    add_muscle_bundle(bm, hip, knee, Vector((-0.08 * s,  0.04, 0.02)), 0.19, 0.22, mat_idx=MAT_DARK_GORE)

    # Sharp Bone Knee-Patella Spur (visible in preview_rukolurker_only.jpg)
    add_razor_spike(bm, knee + Vector((0.03 * s, 0.12, 0.08)), Vector((0.15 * s, 0.78, 0.60)),
                    Vector((0.0, 0.4, 0.9)), length=0.22, rx_base=0.052, rz_base=0.062, mat_idx=MAT_OLD_BONE)

    return finalize_part_object(f"{leg_key}_UpperLeg", bm, col, mats, out_list)


def build_rear_digitigrade_shin(col, mats, out_list, leg_key):
    """
    13 & 16. RL_LowerLeg / RR_LowerLeg:
    - Betis digitigrade menyiku tajam ke belakang (-Y), lengkap dengan pengait tumit untuk
      tendon Achilles teal di belakangnya serta borgol besi berkarat di pergelangan.
    """
    bm = bmesh.new()
    knee, ankle = JOINTS[leg_key]["Knee"], JOINTS[leg_key]["Ankle"]
    s = 1.0 if knee.x > 0 else -1.0

    for y_off in (-0.05, 0.06):
        p0 = knee + Vector((0.0, y_off, 0.0))
        p1 = ankle + Vector((0.0, y_off * 0.82, 0.0))
        add_crisp_box(bm, (p0 + p1) * 0.5, p1 - p0, Vector((1, 0, 0)),
                      0.095, (p1 - p0).length * 0.92, 0.09, MAT_OLD_BONE)

    add_muscle_bundle(bm, knee, ankle, Vector((0.05 * s, 0.06, 0.02)), 0.13, 0.15, mat_idx=MAT_PALE_HIDE)

    # Rear Surgical Clevis Spurs anchoring Comp_Left/RightLegTendon cleanly behind (-Y) the shin!
    knee_clevis = knee + Vector((0.0, -0.28, -0.04))
    heel_clevis = ankle + Vector((0.0, -0.30,  0.04))
    add_crisp_box(bm, (knee + knee_clevis) * 0.5, knee_clevis - knee, Vector((0, 0, 1)),
                  0.13, (knee_clevis - knee).length, 0.09, MAT_DARK_IRON)
    add_crisp_box(bm, (ankle + heel_clevis) * 0.5, heel_clevis - ankle, Vector((0, 0, 1)),
                  0.13, (heel_clevis - ankle).length, 0.09, MAT_DARK_IRON)

    # Rusted Ankle Restraint Shackle Cuff
    add_rusted_shackle_cuff(bm, knee.lerp(ankle, 0.72), ankle - knee, radius=0.16, height=0.17, mat_band=MAT_RUST_STEEL)

    return finalize_part_object(f"{leg_key}_LowerLeg", bm, col, mats, out_list)


def build_hind_leg_tendon(col, mats, out_list, is_right=False):
    """
    20 & 21. Comp_LeftLegTendon / Comp_RightLegTendon (Destructible):
    - Kabel tendon Achilles tebal berwarna urat kebiruan/teal pucat (RGB ~ 115, 212, 198)
      yang menempel tegang di belakang (-Y) dari RL_LowerLeg & RR_LowerLeg!
    """
    bm = bmesh.new()
    leg_key = "RR" if is_right else "RL"
    knee, ankle = JOINTS[leg_key]["Knee"], JOINTS[leg_key]["Ankle"]
    s = 1.0 if is_right else -1.0
    exp_v = Vector((s * EXPLODED_COMP_OFFSET * 0.25, -EXPLODED_COMP_OFFSET * 0.55, 0.0))

    p_top = knee + Vector((0.0, -0.31, -0.04)) + exp_v
    p_bot = ankle + Vector((0.0, -0.33,  0.04)) + exp_v
    t_dir = (p_bot - p_top).normalized()

    # Upper & Lower Crimson/Iron Tendon Clamp Brackets
    add_crisp_box(bm, p_top + t_dir * 0.05, t_dir, Vector((0, -1, 0)), 0.22, 0.10, 0.16, MAT_FLESH, top_mat=MAT_DARK_IRON)
    add_crisp_box(bm, p_bot - t_dir * 0.05, t_dir, Vector((0, -1, 0)), 0.20, 0.10, 0.15, MAT_FLESH, top_mat=MAT_DARK_IRON)

    # Central Thick Pale-Teal Achilles Tendon Cable + Twin Lateral Elastic Tendon Strands!
    core_pts = [p_top.lerp(p_bot, k / 6.0) for k in range(7)]
    core_rads = [((0.068, 0.078) if k in (0, 6) else ((0.092, 0.104) if k % 2 == 1 else (0.074, 0.084))) for k in range(7)]
    add_lofted_form(bm, core_pts, core_rads, mat_idx=MAT_TENDON_TEAL, sides=6,
                    cap_start=False, cap_end=False, smooth=True)

    for x_off in (-0.095, 0.095):
        add_muscle_bundle(
            bm,
            p_top + Vector((x_off * 0.85, 0.02, -0.03)),
            p_bot + Vector((x_off * 0.75, 0.02,  0.03)),
            Vector((x_off * 0.30, -0.06, 0.0)),
            rx_mid=0.042, rz_mid=0.052, mat_idx=MAT_TENDON_TEAL, end_mat=MAT_FLESH
        )

    add_crisp_box(bm, (p_top + p_bot) * 0.5, t_dir, Vector((0, -1, 0)), 0.23, 0.07, 0.16, MAT_RUST_STEEL)

    name = "Comp_RightLegTendon" if is_right else "Comp_LeftLegTendon"
    return finalize_part_object(name, bm, col, mats, out_list)


def build_rear_digitigrade_foot(col, mats, out_list, leg_key):
    """
    14 & 17. RL_Foot / RR_Foot:
    - Telapak sempit memanjang ke depan (+Y) dari hock digitigrade dengan 3 cakar tulang penahan
      menapak presisi di ground_z = -2.55!
    """
    bm = bmesh.new()
    ankle = JOINTS[leg_key]["Ankle"]
    ground_z = JOINTS["GroundZ"]  # -2.55

    # Narrow Elongated Metatarsal Bridge pitching forward-down onto the floor pad
    pad_center = Vector((ankle.x, ankle.y + 0.46, ground_z + 0.10))
    add_lofted_form(bm, [ankle, pad_center], [(0.13, 0.12), (0.17, 0.09)],
                    mat_idx=MAT_PALE_HIDE, sides=6, squareness=0.52, smooth=True)

    # Narrow Plantar Pad on ground_z = -2.55
    add_crisp_box(bm, Vector((ankle.x, pad_center.y - 0.04, ground_z + 0.045)),
                  Vector((0, 1, 0)), Vector((0, 0, 1)), 0.28, 0.42, 0.09, MAT_DARK_GORE)

    # Calcaneus Heel Spur jutting backward at the hock
    add_razor_spike(bm, ankle + Vector((0.0, -0.08, 0.02)), Vector((0.0, -0.92, 0.38)),
                    Vector((0.0, -0.5, 0.8)), length=0.18, rx_base=0.042, rz_base=0.052, mat_idx=MAT_OLD_BONE)

    # 3 Sharp Forward-Gripping Pounce Claws anchored at ground_z = -2.55!
    for dx, ry in ((-0.10, 0.28), (0.0, 0.36), (0.10, 0.28)):
        t_base = Vector((ankle.x + dx * 0.85, pad_center.y + 0.14, ground_z + 0.065))
        t_tip  = Vector((ankle.x + dx,        pad_center.y + 0.14 + ry, ground_z))
        add_lofted_form(bm, [t_base, t_base.lerp(t_tip, 0.5) + Vector((0, 0, 0.02)), t_tip],
                        [(0.040, 0.048), (0.026, 0.032), (0.004, 0.004)],
                        mat_idx=MAT_OLD_BONE, sides=4, cap_start=True, taper_to_tip=True, smooth=False)

    for v in bm.verts:
        if v.co.z < ground_z:
            v.co.z = ground_z
    min(bm.verts, key=lambda v: v.co.z).co.z = ground_z

    return finalize_part_object(f"{leg_key}_Foot", bm, col, mats, out_list)


# ==============================================================================
# OPTIONAL CLEAN .GLB EXPORTER + DAMP RUKO INDOOR HORROR LIGHTING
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


def setup_ruko_horror_studio():
    st_name = "MHA_Studio_DoNotExport"
    st_col = bpy.data.collections.get(st_name) or bpy.data.collections.new(st_name)
    if st_name not in bpy.context.scene.collection.children:
        bpy.context.scene.collection.children.link(st_col)

    lights = [
        ("RLK_FlashlightKey",  'AREA', ( 4.6,  5.6,  3.8), 480.0, (0.96, 0.98, 1.00), 2.4),
        ("RLK_MossVocalGlow",  'AREA', ( 2.5,  4.5, -1.8), 220.0, (0.55, 1.00, 0.45), 2.2),
        ("RLK_TealTendonRim",  'AREA', (-5.0, -4.8,  2.2), 340.0, (0.35, 0.90, 0.82), 2.5),
        ("RLK_DampRukoFill",   'AREA', (-4.6,  3.8,  1.0), 140.0, (0.58, 0.64, 0.72), 3.2),
    ]
    target = Vector((0.0, 0.55, -0.45))
    for nm, ltype, pos, energy, color, sz in lights:
        ld = bpy.data.lights.new(nm, type=ltype)
        ld.energy = energy; ld.color = color; ld.size = sz
        lo = bpy.data.objects.new(nm, ld); lo.location = Vector(pos)
        lo.rotation_euler = (target - lo.location).to_track_quat('-Z', 'Y').to_euler()
        st_col.objects.link(lo)

    cam_d = bpy.data.cameras.new("RLK_Camera"); cam_d.lens = 44.0
    cam_o = bpy.data.objects.new("RLK_Camera", cam_d)
    cam_o.location = Vector((-5.1, 6.1, 0.95))
    cam_o.rotation_euler = (Vector((0.0, 0.65, -0.55)) - cam_o.location).to_track_quat('-Z', 'Y').to_euler()
    st_col.objects.link(cam_o)
    scn = bpy.context.scene
    scn.camera = cam_o

    world = scn.world or bpy.data.worlds.new("RLK_World")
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
        bg_cam.inputs[0].default_value = (0.015, 0.017, 0.019, 1.0); bg_cam.inputs[1].default_value = 1.0

        bg_ref = wn.new('ShaderNodeBackground'); bg_ref.location = (180, 120); bg_ref.inputs[1].default_value = 1.55
        tc = wn.new('ShaderNodeTexCoord'); tc.location = (-680, 120)
        sep = wn.new('ShaderNodeSeparateXYZ'); sep.location = (-460, 120)
        m_add = wn.new('ShaderNodeMath'); m_add.operation = 'MULTIPLY_ADD'; m_add.location = (-260, 120)
        m_add.inputs[1].default_value = 0.5; m_add.inputs[2].default_value = 0.5
        cr_env = add_ramp(wn, (-60, 150), [
            (0.00, (0.014, 0.014, 0.013, 1.0)),
            (0.47, (0.016, 0.020, 0.022, 1.0)),
            (0.52, (0.14,  0.18,  0.19,  1.0)),
            (0.76, (0.026, 0.032, 0.035, 1.0)),
            (0.92, (0.30,  0.32,  0.33,  1.0)),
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
# ENTRY POINT + KONTRAK 21-PART & DIMENSI RUKOLURKER AUDITOR
# ==============================================================================
def build_rukolurker_abomination_v5():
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
    ut_obj   = build_upper_torso(col, mats, created)
    lt_obj   = build_lower_torso(col, mats, created)
    head_obj = build_head(col, mats, created)
    build_optic_visor(col, mats, created)
    build_tail(col, mats, created)

    for fk in ("FL", "FR"):
        build_front_upper_arm(col, mats, created, fk)
        build_front_lower_arm(col, mats, created, fk)
        build_front_aye_aye_hand(col, mats, created, fk)

    for rk in ("RL", "RR"):
        build_rear_thigh(col, mats, created, rk)
        build_rear_digitigrade_shin(col, mats, created, rk)
        build_rear_digitigrade_foot(col, mats, created, rk)

    # B. 4 Destructible Components (Comp_*) Wajib
    crest_obj = build_acoustic_crest(col, mats, created)
    build_vocal_sac(col, mats, created)
    build_hind_leg_tendon(col, mats, created, is_right=False)
    build_hind_leg_tendon(col, mats, created, is_right=True)

    if SETUP_PRESENTATION:
        setup_ruko_horror_studio()

    total_verts, total_tris = 0, 0
    max_part_name, max_part_tris = "", 0
    print("\n" + "=" * 76)
    print(f" ROBLOX 21-PART RIG & SPEC AUDIT: RUKOLURKER V5.0 [{ROBLOX_PRESET}]")
    print("=" * 76)
    for o in created:
        v_cnt = len(o.data.vertices)
        t_cnt = sum(len(p.vertices) - 2 for p in o.data.polygons)
        total_verts += v_cnt; total_tris += t_cnt
        if t_cnt > max_part_tris:
            max_part_tris, max_part_name = t_cnt, o.name
        print(f"  {o.name:<28} | {v_cnt:>5,} verts | {t_cnt:>5,} tris")

    # Audit Kontrak Dimensi RUKOLURKER_DESIGN_SPEC.md Section 3
    snout_y = max(v.co.y for v in head_obj.data.vertices)
    tail_base_y = JOINTS["TailJoint"].y
    body_len = snout_y - tail_base_y

    back_top_z = max(v.co.z for v in ut_obj.data.vertices)
    back_height = back_top_z - JOINTS["GroundZ"]

    crest_xs = [v.co.x for v in crest_obj.data.vertices]
    crest_span = max(crest_xs) - min(crest_xs)

    ut_vs = [v.co for v in ut_obj.data.vertices]
    cx = 0.5 * (min(v.x for v in ut_vs) + max(v.x for v in ut_vs))
    cy = 0.5 * (min(v.y for v in ut_vs) + max(v.y for v in ut_vs))
    cz = 0.5 * (min(v.z for v in ut_vs) + max(v.z for v in ut_vs))

    print("-" * 76)
    print(f"  TOTAL ({len(created)} MeshParts)        | {total_verts:>5,} verts | {total_tris:>5,} tris")
    print(f"  HEAVIEST PART                : {max_part_name} ({max_part_tris:,} tris)")
    print(f"  Snout-to-TailBase Length     : {body_len:.2f} studs  [Spec: 5.20 - 5.80]")
    print(f"  Dorsal Back Height (fr -2.55): {back_height:.2f} studs  [Spec: 3.20 - 3.60]")
    print(f"  Comp_AcousticCrest Span      : {crest_span:.2f} studs  [Spec: 2.20 - 2.60]")
    print(f"  UpperTorso Center (Blender)  : ({cx:.4f}, {cy:.4f}, {cz:.4f})")
    print(f"  UpperTorso Center (Roblox)   : {_rbx_vec_str(Vector((cx, cy, cz)))}")
    print("=" * 76 + "\n")

    if AUTO_EXPORT_CLEAN_GLB:
        try:
            export_clean_mutant_beast_glb(created, ASSET_NAME)
        except Exception as exc:
            print(f"  [GLB Export Skipped/Error] {exc}")

    return created


if __name__ == "__main__":
    build_rukolurker_abomination_v5()

