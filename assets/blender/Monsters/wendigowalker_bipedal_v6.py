import bpy
import bmesh
import math
import random
from mathutils import Vector, Matrix

# ==============================================================================
# PURE BPY GENERATOR: WENDIGO WALKER ABOMINATION V6.0 â€” BIPEDAL LONG-LIMB EDITION
# ==============================================================================
# Dirancang khusus dengan postur BERDIRI & JALAN 2 KAKI (BIPEDAL STALKER):
#   - Postur Tegak Membungkuk Predator (Towering ~10.3 Studs Tall + Antlers!)
#   - TANGAN SUPER PANJANG & MENGERIKAN (FL_* & FR_* = Lengan Panjang ~6.76 Studs
#     menggantung melewati lutut sampai setinggi betis bawah + Tangan Cakar 5-Jari Panjang!)
#   - KAKI 2 PANJANG DIGITIGRADE (RL_* & RR_* = Paha & Betis Rusa/Wendigo Panjang
#     Reverse-Jointed + Tendon Hijau Radioaktif + Cakar Kaki Penopang Lebar!)
#   - Tengkorak Rusa/Elk Putih Berdarah + Mahkota Tanduk Moose 12-Cabang Lebar
#   - Mata Merah Menyala (OpticVisor), Kubah Armor Bahu Karat, Knalpot Punggung Kembar,
#     Twin Corrupted Green Bio-Spheres (Comp_AcidSac) & Ekor Serat Kabel (Wire Splines)
#
# Tetap 100% menggunakan 23 nama MeshPart StalkerHound (atau 25 part ArmoredBehemoth)
# agar seluruh sistem Weakpoint, Armor Detach, Acid Spit & Neon Visor langsung jalan!
# Script ini juga otomatis mencetak tabel JOINT_SPECS Roblox untuk MonsterRigBuilder.luau.
# ==============================================================================

TARGET_RIG = "StalkerHound"          # Pilihan: "StalkerHound" (23 parts) atau "ArmoredBehemoth" (25 parts)
ASSET_NAME = "WendigoWalker"
TARGET_COLLECTION = f"{TARGET_RIG}_WendigoBipedal"
IGNORE_COLLECTIONS = {"MHA_Studio_DoNotExport"}

# Pilihan Preset Polycount Roblox (Batas keras Roblox 3D Importer = 20,000 tris total):
#   'ROBLOX_ULTRALIGHT' -> ~9.2k tris total
#   'ROBLOX_OPTIMAL'    -> ~10.6k tris total (Default: detail tajam & sangat ringan < 20k)
#   'ROBLOX_HERO'       -> ~12.6k tris total
ROBLOX_PRESET = 'ROBLOX_OPTIMAL'

SPLIT_NEON_SUBPARTS = False          # WAJIB False agar jumlah MeshPart presisi sesuai MonsterRigBuilder.luau
BAKE_VERTEX_COLORS = True            # Bake Dirt, Grime & Dried Blood Overlay ke Vertex Color (COLOR_0)
AUTO_SWITCH_VIEWPORT_SHADING = True  # Otomatis aktifkan Material Preview + Scene World di Blender
EXPLODED_ARMOR_OFFSET = 0.0          # Wajib 0.0 saat export ke game! (Set 0.90 untuk preview Detached Armor)
AUTO_EXPORT_CLEAN_GLB = True        # Set True jika ingin otomatis menulis <ASSET_NAME>.glb saat Run Script
CUSTOM_GLB_OUT_DIR = ""

GREEN_EMISSION_STRENGTH = 15.5
RED_EMISSION_STRENGTH = 18.0
CLEAR_EXISTING_SCENE = True
SETUP_PRESENTATION = True
RANDOM_SEED = 616

# Proporsi Bipedal Towering Wendigo:
# Origin (0,0,0) berada di pusat Panggul (Pelvis/HumanoidRootPart).
# +Y = Depan (Roblox -Z), +Z = Atas (Roblox +Y), +X = Kanan (Roblox +X).
# FL / FR = Lengan Kiri & Kanan Super Panjang | RL / RR = Kaki Kiri & Kanan Panjang (Jalan 2 Kaki)
BASE_BIPEDAL_JOINTS = {
    "HipHeight": 4.60,
    "GroundZ": -4.62,
    "UT_BBox": (1.5200, -0.5200, 1.5200, 1.1800, 3.8200),  # Exact UpperTorso Center: (0.0000, 0.5000, 2.5000)
    "Waist": Vector((0.0, 0.18, 1.35)),
    "Neck": Vector((0.0, 1.12, 3.32)),
    "TailJoint": Vector((0.0, -0.52, -0.18)),
    # FL & FR = EXTRA-LONG WENDIGO ARMS (Bahu tinggi -> Siku rendah -> Pergelangan setinggi betis!)
    "FL": {
        "Hip":   Vector((-1.42,  0.68,  2.88)),  # Bahu Kiri
        "Knee":  Vector((-1.78,  0.28,  0.36)),  # Siku Kiri (2.57 studs dari bahu)
        "Ankle": Vector((-1.66,  1.22, -2.32)),  # Pergelangan Tangan Kiri (2.84 studs dari siku!)
    },
    "FR": {
        "Hip":   Vector(( 1.42,  0.68,  2.88)),  # Bahu Kanan
        "Knee":  Vector(( 1.78,  0.28,  0.36)),  # Siku Kanan
        "Ankle": Vector(( 1.66,  1.22, -2.32)),  # Pergelangan Tangan Kanan
    },
    # RL & RR = LONG DIGITIGRADE BIPEDAL LEGS (Panggul -> Lutut maju -> Engsel Hock mundur -> Tapak cakar panjang)
    "RL": {
        "Hip":   Vector((-0.86, -0.10, -0.05)),  # Panggul Kaki Kiri
        "Knee":  Vector((-0.96,  0.92, -2.18)),  # Lutut Kiri (2.36 studs paha panjang)
        "Ankle": Vector((-0.98, -0.38, -3.92)),  # Hock/Ankle Kiri (2.17 studs betis panjang)
    },
    "RR": {
        "Hip":   Vector(( 0.86, -0.10, -0.05)),  # Panggul Kaki Kanan
        "Knee":  Vector(( 0.96,  0.92, -2.18)),  # Lutut Kanan
        "Ankle": Vector(( 0.98, -0.38, -3.92)),  # Hock/Ankle Kanan
    },
}

def _make_scaled_rig(scale_mul: float):
    ub = BASE_BIPEDAL_JOINTS["UT_BBox"]
    out = {
        "ScaleMul": scale_mul,
        "HipHeight": round(BASE_BIPEDAL_JOINTS["HipHeight"] * scale_mul, 4),
        "GroundZ": round(BASE_BIPEDAL_JOINTS["GroundZ"] * scale_mul, 4),
        "UT_BBox": tuple(round(v * scale_mul, 4) for v in ub),
        "Waist": BASE_BIPEDAL_JOINTS["Waist"] * scale_mul,
        "Neck": BASE_BIPEDAL_JOINTS["Neck"] * scale_mul,
        "TailJoint": BASE_BIPEDAL_JOINTS["TailJoint"] * scale_mul,
    }
    for lk in ("FL", "FR", "RL", "RR"):
        out[lk] = {jk: BASE_BIPEDAL_JOINTS[lk][jk] * scale_mul for jk in ("Hip", "Knee", "Ankle")}
    return out

RIG_CONFIGS = {
    "StalkerHound":    _make_scaled_rig(1.00),  # Tinggi total ~10.3 studs (HipHeight = 4.60)
    "ArmoredBehemoth": _make_scaled_rig(1.45),  # Boss Raksasa ~14.9 studs (HipHeight = 6.67)
}

JOINTS = RIG_CONFIGS[TARGET_RIG]

CFG = {
    'ROBLOX_ULTRALIGHT': {
        'torso_sides': 8,  'musc_segs': 4, 'musc_sides': 4, 'cable_sub': 1, 'cable_sides': 4,
        'servo_sides': 6,  'gear_teeth': 0, 'ribs': 7, 'mane_rows': 9,  'splines': 7,
        'armor_u': 6, 'armor_v': 4, 'antler_sides': 5, 'sac_sides': 8
    },
    'ROBLOX_OPTIMAL': {
        'torso_sides': 10, 'musc_segs': 4, 'musc_sides': 4, 'cable_sub': 2, 'cable_sides': 4,
        'servo_sides': 7,  'gear_teeth': 6, 'ribs': 8, 'mane_rows': 12, 'splines': 9,
        'armor_u': 7, 'armor_v': 5, 'antler_sides': 6, 'sac_sides': 10
    },
    'ROBLOX_HERO': {
        'torso_sides': 12, 'musc_segs': 5, 'musc_sides': 5, 'cable_sub': 2, 'cable_sides': 5,
        'servo_sides': 8,  'gear_teeth': 8, 'ribs': 9, 'mane_rows': 16, 'splines': 11,
        'armor_u': 9, 'armor_v': 6, 'antler_sides': 7, 'sac_sides': 12
    },
}[ROBLOX_PRESET]

MAT_STEEL        = 0   # Weathered Olive-Grey Steel + Rust & Blood Splatter
MAT_DARK_ARMOR   = 1   # Forged Heavy Gunmetal Trim & Bolts
MAT_FLESH        = 2   # Flayed Striated Mutated Flesh
MAT_DARK_GORE    = 3   # Coagulated Necrotic Hide, Hollow Cavities & Dried Gore
MAT_CARBON       = 4   # Woven Carbon-Fiber Inner Chassis & Backing
MAT_CABLE        = 5   # Exposed Cables & Multiple Wire Splines
MAT_CHROME       = 6   # Oiled Hydraulic Piston Chrome
MAT_BONE         = 7   # Bleached Cervid Wendigo Skull, Antlers, Ribs & Claws
MAT_FUR          = 8   # Tattered Black Synthetic Fur / Fiber Throat & Spine Mane
MAT_GLOW_GREEN   = 9   # Corrupted Radioactive-Green Energy Core / Acid Boils
MAT_GLOW_RED_EYE = 10  # Piercing Crimson-Red Wendigo Eyes & Rear Thermal Spine Slots

MAT_VIEWPORT_PROPS = {
    MAT_STEEL:        ((0.25, 0.24, 0.21, 1.0), 0.85, 0.48),
    MAT_DARK_ARMOR:   ((0.070, 0.073, 0.078, 1.0), 0.88, 0.46),
    MAT_FLESH:        ((0.35, 0.030, 0.024, 1.0), 0.00, 0.56),
    MAT_DARK_GORE:    ((0.085, 0.014, 0.013, 1.0), 0.00, 0.78),
    MAT_CARBON:       ((0.042, 0.045, 0.048, 1.0), 0.34, 0.54),
    MAT_CABLE:        ((0.024, 0.025, 0.027, 1.0), 0.00, 0.82),
    MAT_CHROME:       ((0.70, 0.72, 0.75, 1.0), 0.96, 0.22),
    MAT_BONE:         ((0.64, 0.58, 0.48, 1.0), 0.00, 0.56),
    MAT_FUR:          ((0.020, 0.017, 0.016, 1.0), 0.00, 0.92),
    MAT_GLOW_GREEN:   ((0.24, 1.00, 0.10, 1.0), 0.00, 0.20),
    MAT_GLOW_RED_EYE: ((1.00, 0.09, 0.04, 1.0), 0.00, 0.14),
}

# Sub-tile UV mapping selaras 100% dengan MutantBeast 1K PBR (build_all_pbr_1k.py)
MUTANT_BEAST_UV_TILES = {
    MAT_DARK_GORE:    (0.0098, 0.3232, 0.0098, 0.4902),
    MAT_FUR:          (0.0250, 0.3050, 0.0250, 0.4700),
    MAT_CABLE:        (0.0200, 0.3100, 0.0200, 0.4750),
    MAT_FLESH:        (0.0098, 0.3232, 0.5098, 0.9902),
    MAT_STEEL:        (0.3428, 0.6562, 0.0098, 0.4902),
    MAT_BONE:         (0.3428, 0.4893, 0.5098, 0.9902),
    MAT_DARK_ARMOR:   (0.5088, 0.6562, 0.5098, 0.9902),
    MAT_CARBON:       (0.5150, 0.6500, 0.5150, 0.9850),
    MAT_CHROME:       (0.3600, 0.6400, 0.0400, 0.4600),
    MAT_GLOW_RED_EYE: (0.6758, 0.8232, 0.0098, 0.4902),
    MAT_GLOW_GREEN:   (0.8428, 0.9902, 0.0098, 0.4902),
}


def S():
    return JOINTS["ScaleMul"]

def V(x, y, z):
    m = JOINTS["ScaleMul"]
    return Vector((x * m, y * m, z * m))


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
# PBR SHADER PALETTE: WENDIGO WALKER ABOMINATION (11 MATERIALS)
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

    # 0. WEATHERED OLIVE-DRAB STEEL + BLOOD & RUST
    mat, N, L, bsdf = init_mat("WWB_WeatheredSteel", MAT_STEEL)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-1050, 0)
    ao = N.new('ShaderNodeAmbientOcclusion'); ao.location = (-580, 320)
    ao.samples = 8; ao.inputs['Distance'].default_value = 0.50

    mp = N.new('ShaderNodeMapping'); mp.location = (-840, 140)
    mp.inputs['Scale'].default_value = (1.2, 11.0, 1.2)
    L.new(tc.outputs['Object'], mp.inputs['Vector'])

    n_scr = N.new('ShaderNodeTexNoise'); n_scr.location = (-620, 140)
    n_scr.inputs['Scale'].default_value = 7.5; n_scr.inputs['Detail'].default_value = 12.0
    n_scr.inputs['Roughness'].default_value = 0.78
    L.new(mp.outputs['Vector'], n_scr.inputs['Vector'])

    n_blood = N.new('ShaderNodeTexNoise'); n_blood.location = (-620, -140)
    n_blood.inputs['Scale'].default_value = 2.8; n_blood.inputs['Detail'].default_value = 11.0
    n_blood.inputs['Roughness'].default_value = 0.72; n_blood.inputs['Distortion'].default_value = 1.5
    L.new(tc.outputs['Object'], n_blood.inputs['Vector'])

    cr_steel = add_ramp(N, (-350, 150), [
        (0.16, (0.11, 0.12, 0.105, 1.0)),
        (0.54, (0.26, 0.26, 0.225, 1.0)),
        (0.86, (0.46, 0.45, 0.410, 1.0)),
    ])
    L.new(n_scr.outputs['Fac'], cr_steel.inputs['Fac'])

    cr_blood_mask = add_ramp(N, (-350, -120), [(0.46, (0.0, 0.0, 0.0, 1.0)), (0.65, (1.0, 1.0, 1.0, 1.0))])
    L.new(n_blood.outputs['Fac'], cr_blood_mask.inputs['Fac'])

    _, f_r, c1, c2, col_blood = add_mix_rgba(N, L, 'MIX', 0.5, (-80, 110))
    c2.default_value = (0.155, 0.018, 0.010, 1.0)
    L.new(cr_blood_mask.outputs['Color'], f_r); L.new(cr_steel.outputs['Color'], c1)

    cr_ao = add_ramp(N, (-350, 320), [(0.22, (0.14, 0.11, 0.09, 1.0)), (0.85, (1.0, 1.0, 1.0, 1.0))])
    L.new(ao.outputs['AO'], cr_ao.inputs['Fac'])
    _, _, ca1, ca2, col_fin = add_mix_rgba(N, L, 'MULTIPLY', 0.88, (140, 160))
    L.new(col_blood, ca1); L.new(cr_ao.outputs['Color'], ca2)
    L.new(col_fin, bsdf.inputs['Base Color'])

    cr_met = add_ramp(N, (-80, -70), [(0.0, (0.93, 0.93, 0.93, 1.0)), (1.0, (0.05, 0.05, 0.05, 1.0))])
    L.new(cr_blood_mask.outputs['Color'], cr_met.inputs['Fac'])
    L.new(cr_met.outputs['Color'], bsdf.inputs['Metallic'])

    _, f_rg, rg1, rg2, rgh_out = add_mix_rgba(N, L, 'MIX', 0.5, (140, -60))
    rg2.default_value = (0.88, 0.88, 0.88, 1.0)
    cr_rgh_base = add_ramp(N, (-80, -240), [(0.2, (0.30, 0.30, 0.30, 1.0)), (0.8, (0.64, 0.64, 0.64, 1.0))])
    L.new(n_scr.outputs['Fac'], cr_rgh_base.inputs['Fac'])
    L.new(cr_blood_mask.outputs['Color'], f_rg); L.new(cr_rgh_base.outputs['Color'], rg1)
    L.new(rgh_out, bsdf.inputs['Roughness'])

    b1 = N.new('ShaderNodeBump'); b1.location = (40, -340); b1.inputs['Strength'].default_value = 0.24
    b2 = N.new('ShaderNodeBump'); b2.location = (220, -340); b2.inputs['Strength'].default_value = 0.38
    L.new(n_scr.outputs['Fac'], b1.inputs['Height'])
    L.new(n_blood.outputs['Fac'], b2.inputs['Height'])
    L.new(b1.outputs['Normal'], b2.inputs['Normal'])
    L.new(b2.outputs['Normal'], bsdf.inputs['Normal'])
    mats.append(mat)

    # 1. FORGED GUNMETAL HARDWARE
    mat, N, L, bsdf = init_mat("WWB_DarkGunmetal", MAT_DARK_ARMOR)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-780, 0)
    ao = N.new('ShaderNodeAmbientOcclusion'); ao.location = (-520, 200); ao.inputs['Distance'].default_value = 0.40
    n_cast = N.new('ShaderNodeTexNoise'); n_cast.location = (-520, 0)
    n_cast.inputs['Scale'].default_value = 18.0; n_cast.inputs['Detail'].default_value = 10.0; n_cast.inputs['Roughness'].default_value = 0.75
    L.new(tc.outputs['Object'], n_cast.inputs['Vector'])

    cr_c = add_ramp(N, (-260, 40), [(0.2, (0.035, 0.036, 0.038, 1.0)), (0.85, (0.115, 0.118, 0.122, 1.0))])
    L.new(n_cast.outputs['Fac'], cr_c.inputs['Fac'])
    _, _, m1, m2, c_out = add_mix_rgba(N, L, 'MULTIPLY', 0.84, (20, 100))
    L.new(cr_c.outputs['Color'], m1); L.new(ao.outputs['Color'], m2)
    L.new(c_out, bsdf.inputs['Base Color'])

    cr_r = add_ramp(N, (-260, -140), [(0.2, (0.38, 0.38, 0.38, 1.0)), (0.8, (0.74, 0.74, 0.74, 1.0))])
    L.new(n_cast.outputs['Fac'], cr_r.inputs['Fac'])
    L.new(cr_r.outputs['Color'], bsdf.inputs['Roughness'])
    set_sock(bsdf, "Metallic", 0.89)

    bmp = N.new('ShaderNodeBump'); bmp.location = (160, -180); bmp.inputs['Strength'].default_value = 0.26
    L.new(n_cast.outputs['Fac'], bmp.inputs['Height']); L.new(bmp.outputs['Normal'], bsdf.inputs['Normal'])
    mats.append(mat)

    # 2. MUTATED FLESH (FLAYED WENDIGO SINEW & MUSCLE)
    mat, N, L, bsdf = init_mat("WWB_MutatedFlesh", MAT_FLESH)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-880, 0)
    ao = N.new('ShaderNodeAmbientOcclusion'); ao.location = (-560, 280); ao.inputs['Distance'].default_value = 0.45
    wv = N.new('ShaderNodeTexWave'); wv.location = (-580, 90)
    wv.wave_type = 'BANDS'; wv.inputs['Scale'].default_value = 10.0; wv.inputs['Distortion'].default_value = 6.8; wv.inputs['Detail'].default_value = 9.0
    L.new(tc.outputs['Object'], wv.inputs['Vector'])
    vr = N.new('ShaderNodeTexVoronoi'); vr.location = (-580, -140); vr.inputs['Scale'].default_value = 11.0
    L.new(tc.outputs['Object'], vr.inputs['Vector'])

    _, _, f1, f2, fib_tex = add_mix_rgba(N, L, 'MULTIPLY', 0.42, (-320, 40))
    L.new(wv.outputs['Color'], f1); L.new(vr.outputs['Distance'], f2)

    cr_fl = add_ramp(N, (-90, 90), [
        (0.12, (0.048, 0.004, 0.005, 1.0)),
        (0.46, (0.27,  0.017, 0.014, 1.0)),
        (0.78, (0.48,  0.065, 0.045, 1.0)),
        (0.95, (0.60,  0.22,  0.16,  1.0)),
    ])
    L.new(fib_tex, cr_fl.inputs['Fac'])
    _, _, a1, a2, fl_col = add_mix_rgba(N, L, 'MULTIPLY', 0.88, (160, 140))
    L.new(cr_fl.outputs['Color'], a1); L.new(ao.outputs['Color'], a2)
    L.new(fl_col, bsdf.inputs['Base Color'])

    cr_rgh = add_ramp(N, (-90, -120), [(0.15, (0.28, 0.28, 0.28, 1.0)), (0.85, (0.72, 0.72, 0.72, 1.0))])
    L.new(fib_tex, cr_rgh.inputs['Fac']); L.new(cr_rgh.outputs['Color'], bsdf.inputs['Roughness'])
    set_sock(bsdf, "Metallic", 0.0)
    set_sock(bsdf, ["Specular IOR Level", "Specular"], 0.34)
    set_sock(bsdf, ["Subsurface Weight", "Subsurface"], 0.22)
    set_sock(bsdf, "Subsurface Scale", 0.06)
    set_sock(bsdf, ["Coat Weight", "Clearcoat"], 0.0)

    bmp = N.new('ShaderNodeBump'); bmp.location = (170, -180); bmp.inputs['Strength'].default_value = 0.65
    L.new(fib_tex, bmp.inputs['Height']); L.new(bmp.outputs['Normal'], bsdf.inputs['Normal'])
    mats.append(mat)

    # 3. NECROTIC HIDE & HOLLOW SKULL CAVITY GORE
    mat, N, L, bsdf = init_mat("WWB_DeepGoreHide", MAT_DARK_GORE)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-720, 0)
    vr = N.new('ShaderNodeTexVoronoi'); vr.location = (-480, 60); vr.inputs['Scale'].default_value = 14.0
    ns = N.new('ShaderNodeTexNoise'); ns.location = (-480, -130); ns.inputs['Scale'].default_value = 6.0; ns.inputs['Detail'].default_value = 10.0
    L.new(tc.outputs['Object'], vr.inputs['Vector']); L.new(tc.outputs['Object'], ns.inputs['Vector'])

    _, _, g1, g2, g_mix = add_mix_rgba(N, L, 'MULTIPLY', 0.5, (-240, 20))
    L.new(ns.outputs['Color'], g1); L.new(vr.outputs['Distance'], g2)
    cr_g = add_ramp(N, (-30, 60), [(0.15, (0.018, 0.005, 0.005, 1.0)), (0.85, (0.14, 0.024, 0.018, 1.0))])
    L.new(g_mix, cr_g.inputs['Fac']); L.new(cr_g.outputs['Color'], bsdf.inputs['Base Color'])
    cr_gr = add_ramp(N, (-30, -120), [(0.2, (0.58, 0.58, 0.58, 1.0)), (0.85, (0.90, 0.90, 0.90, 1.0))])
    L.new(g_mix, cr_gr.inputs['Fac']); L.new(cr_gr.outputs['Color'], bsdf.inputs['Roughness'])
    set_sock(bsdf, "Metallic", 0.0); set_sock(bsdf, ["Specular IOR Level", "Specular"], 0.22)

    bmp = N.new('ShaderNodeBump'); bmp.location = (180, -150); bmp.inputs['Strength'].default_value = 0.55
    L.new(g_mix, bmp.inputs['Height']); L.new(bmp.outputs['Normal'], bsdf.inputs['Normal'])
    mats.append(mat)

    # 4. CARBON FIBER INNER CHASSIS & PANELING
    mat, N, L, bsdf = init_mat("WWB_CarbonFiber", MAT_CARBON)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-740, 0)
    wx = N.new('ShaderNodeTexWave'); wx.location = (-480, 90); wx.bands_direction = 'X'; wx.inputs['Scale'].default_value = 30.0
    wz = N.new('ShaderNodeTexWave'); wz.location = (-480, -90); wz.bands_direction = 'Z'; wz.inputs['Scale'].default_value = 30.0
    L.new(tc.outputs['Object'], wx.inputs['Vector']); L.new(tc.outputs['Object'], wz.inputs['Vector'])

    _, _, w1, w2, weave = add_mix_rgba(N, L, 'MIX', 0.5, (-230, 20))
    L.new(wx.outputs['Color'], w1); L.new(wz.outputs['Color'], w2)
    cr_cb = add_ramp(N, (-20, 60), [(0.2, (0.022, 0.024, 0.026, 1.0)), (0.8, (0.072, 0.076, 0.082, 1.0))])
    L.new(weave, cr_cb.inputs['Fac']); L.new(cr_cb.outputs['Color'], bsdf.inputs['Base Color'])
    cr_cr = add_ramp(N, (-20, -120), [(0.2, (0.36, 0.36, 0.36, 1.0)), (0.8, (0.68, 0.68, 0.68, 1.0))])
    L.new(weave, cr_cr.inputs['Fac']); L.new(cr_cr.outputs['Color'], bsdf.inputs['Roughness'])
    set_sock(bsdf, "Metallic", 0.34)

    bmp = N.new('ShaderNodeBump'); bmp.location = (180, -150); bmp.inputs['Strength'].default_value = 0.30
    L.new(weave, bmp.inputs['Height']); L.new(bmp.outputs['Normal'], bsdf.inputs['Normal'])
    mats.append(mat)

    # 5. EXPOSED CABLES & WIRE SPLINES
    mat, N, L, bsdf = init_mat("WWB_ExposedCables", MAT_CABLE)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-720, 0)
    wv = N.new('ShaderNodeTexWave'); wv.location = (-460, 60); wv.bands_direction = 'Y'; wv.inputs['Scale'].default_value = 22.0
    ns = N.new('ShaderNodeTexNoise'); ns.location = (-460, -110); ns.inputs['Scale'].default_value = 24.0
    L.new(tc.outputs['Object'], wv.inputs['Vector']); L.new(tc.outputs['Object'], ns.inputs['Vector'])

    cr_rb = add_ramp(N, (-160, 60), [(0.2, (0.015, 0.015, 0.017, 1.0)), (0.8, (0.055, 0.052, 0.048, 1.0))])
    L.new(wv.outputs['Fac'], cr_rb.inputs['Fac']); L.new(cr_rb.outputs['Color'], bsdf.inputs['Base Color'])
    cr_rr = add_ramp(N, (-160, -110), [(0.2, (0.68, 0.68, 0.68, 1.0)), (0.8, (0.90, 0.90, 0.90, 1.0))])
    L.new(ns.outputs['Fac'], cr_rr.inputs['Fac']); L.new(cr_rr.outputs['Color'], bsdf.inputs['Roughness'])
    set_sock(bsdf, "Metallic", 0.05); set_sock(bsdf, ["Specular IOR Level", "Specular"], 0.22)

    bmp = N.new('ShaderNodeBump'); bmp.location = (150, -150); bmp.inputs['Strength'].default_value = 0.56
    L.new(wv.outputs['Fac'], bmp.inputs['Height']); L.new(bmp.outputs['Normal'], bsdf.inputs['Normal'])
    mats.append(mat)

    # 6. HYDRAULIC PISTON CHROME
    mat, N, L, bsdf = init_mat("WWB_HydraulicChrome", MAT_CHROME)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-660, 0)
    ns = N.new('ShaderNodeTexNoise'); ns.location = (-420, 0); ns.inputs['Scale'].default_value = 10.0; ns.inputs['Detail'].default_value = 8.0
    L.new(tc.outputs['Object'], ns.inputs['Vector'])
    cr_ch = add_ramp(N, (-160, 60), [(0.15, (0.50, 0.52, 0.55, 1.0)), (0.85, (0.82, 0.84, 0.87, 1.0))])
    L.new(ns.outputs['Fac'], cr_ch.inputs['Fac']); L.new(cr_ch.outputs['Color'], bsdf.inputs['Base Color'])
    cr_crg = add_ramp(N, (-160, -100), [(0.2, (0.14, 0.14, 0.14, 1.0)), (0.85, (0.36, 0.36, 0.36, 1.0))])
    L.new(ns.outputs['Fac'], cr_crg.inputs['Fac']); L.new(cr_crg.outputs['Color'], bsdf.inputs['Roughness'])
    set_sock(bsdf, "Metallic", 0.97)
    mats.append(mat)

    # 7. BLEACHED WENDIGO CERVID SKULL, ANTLERS, RIBS & RAKE CLAWS
    mat, N, L, bsdf = init_mat("WWB_WendigoSkullBone", MAT_BONE)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-780, 0)
    ao = N.new('ShaderNodeAmbientOcclusion'); ao.location = (-500, 190); ao.inputs['Distance'].default_value = 0.38
    ns = N.new('ShaderNodeTexNoise'); ns.location = (-500, 0); ns.inputs['Scale'].default_value = 8.5; ns.inputs['Detail'].default_value = 10.0; ns.inputs['Roughness'].default_value = 0.72
    L.new(tc.outputs['Object'], ns.inputs['Vector'])

    cr_bn = add_ramp(N, (-240, 40), [
        (0.18, (0.22, 0.045, 0.026, 1.0)),
        (0.48, (0.58, 0.52,  0.42,  1.0)),
        (0.86, (0.80, 0.75,  0.64,  1.0)),
    ])
    L.new(ns.outputs['Fac'], cr_bn.inputs['Fac'])
    cr_bao = add_ramp(N, (-240, 210), [(0.2, (0.18, 0.03, 0.02, 1.0)), (0.78, (1.0, 1.0, 1.0, 1.0))])
    L.new(ao.outputs['AO'], cr_bao.inputs['Fac'])
    _, _, b1, b2, bn_col = add_mix_rgba(N, L, 'MULTIPLY', 0.9, (40, 110))
    L.new(cr_bn.outputs['Color'], b1); L.new(cr_bao.outputs['Color'], b2)
    L.new(bn_col, bsdf.inputs['Base Color'])

    cr_br = add_ramp(N, (-20, -110), [(0.2, (0.44, 0.44, 0.44, 1.0)), (0.85, (0.78, 0.78, 0.78, 1.0))])
    L.new(ns.outputs['Fac'], cr_br.inputs['Fac']); L.new(cr_br.outputs['Color'], bsdf.inputs['Roughness'])
    set_sock(bsdf, "Metallic", 0.0); set_sock(bsdf, ["Specular IOR Level", "Specular"], 0.34)

    bmp = N.new('ShaderNodeBump'); bmp.location = (180, -150); bmp.inputs['Strength'].default_value = 0.34
    L.new(ns.outputs['Fac'], bmp.inputs['Height']); L.new(bmp.outputs['Normal'], bsdf.inputs['Normal'])
    mats.append(mat)

    # 8. SYNTHETIC FUR / FIBER TATTERED WENDIGO MANE
    mat, N, L, bsdf = init_mat("WWB_SyntheticFur", MAT_FUR)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-680, 0)
    wv = N.new('ShaderNodeTexWave'); wv.location = (-430, 0); wv.inputs['Scale'].default_value = 20.0; wv.inputs['Distortion'].default_value = 4.0
    L.new(tc.outputs['Object'], wv.inputs['Vector'])
    cr_fr = add_ramp(N, (-160, 40), [(0.2, (0.011, 0.010, 0.010, 1.0)), (0.85, (0.048, 0.038, 0.032, 1.0))])
    L.new(wv.outputs['Fac'], cr_fr.inputs['Fac']); L.new(cr_fr.outputs['Color'], bsdf.inputs['Base Color'])
    set_sock(bsdf, "Metallic", 0.0); set_sock(bsdf, "Roughness", 0.91); set_sock(bsdf, ["Specular IOR Level", "Specular"], 0.15)
    bmp = N.new('ShaderNodeBump'); bmp.location = (140, -120); bmp.inputs['Strength'].default_value = 0.48
    L.new(wv.outputs['Fac'], bmp.inputs['Height']); L.new(bmp.outputs['Normal'], bsdf.inputs['Normal'])
    mats.append(mat)

    # 9. CORRUPTED ENERGY CORE (RADIOACTIVE TOXIC GREEN BIO-SPHERES)
    mat, N, L, bsdf = init_mat("WWB_CorruptedGreenCore", MAT_GLOW_GREEN)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-760, 0)
    lw = N.new('ShaderNodeLayerWeight'); lw.location = (-500, 160); lw.inputs['Blend'].default_value = 0.42
    vr = N.new('ShaderNodeTexVoronoi'); vr.location = (-500, -40); vr.inputs['Scale'].default_value = 6.5
    L.new(tc.outputs['Object'], vr.inputs['Vector'])

    cr_cell = add_ramp(N, (-240, -20), [
        (0.06, (0.68, 1.00, 0.25, 1.0)),
        (0.54, (0.18, 0.96, 0.06, 1.0)),
        (0.90, (0.03, 0.24, 0.02, 1.0)),
    ])
    L.new(vr.outputs['Distance'], cr_cell.inputs['Fac'])
    _, f_gr, gr1, gr2, gr_col = add_mix_rgba(N, L, 'MIX', 0.42, (40, 80))
    gr2.default_value = (0.04, 0.32, 0.02, 1.0)
    L.new(lw.outputs['Facing'], f_gr); L.new(cr_cell.outputs['Color'], gr1)
    L.new(gr_col, bsdf.inputs['Base Color'])
    for em_nm in ("Emission Color", "Emission"):
        if em_nm in bsdf.inputs:
            L.new(gr_col, bsdf.inputs[em_nm]); break
    set_sock(bsdf, "Emission Strength", GREEN_EMISSION_STRENGTH); set_sock(bsdf, "Roughness", 0.22)
    bmp = N.new('ShaderNodeBump'); bmp.location = (170, -140); bmp.inputs['Strength'].default_value = 0.38
    L.new(vr.outputs['Distance'], bmp.inputs['Height']); L.new(bmp.outputs['Normal'], bsdf.inputs['Normal'])
    mats.append(mat)

    # 10. PIERCING CRIMSON-RED WENDIGO EYES & REAR THERMAL SPINE SLOTS
    mat, N, L, bsdf = init_mat("WWB_CrimsonWendigoGlow", MAT_GLOW_RED_EYE)
    lw = N.new('ShaderNodeLayerWeight'); lw.location = (-440, 120); lw.inputs['Blend'].default_value = 0.35
    _, f_rd, rd1, rd2, rd_col = add_mix_rgba(N, L, 'MIX', 0.5, (-120, 60))
    rd1.default_value = (1.00, 0.40, 0.10, 1.0); rd2.default_value = (0.92, 0.02, 0.01, 1.0)
    L.new(lw.outputs['Facing'], f_rd); L.new(rd_col, bsdf.inputs['Base Color'])
    for em_nm in ("Emission Color", "Emission"):
        if em_nm in bsdf.inputs:
            L.new(rd_col, bsdf.inputs[em_nm]); break
    set_sock(bsdf, "Emission Strength", RED_EMISSION_STRENGTH); set_sock(bsdf, "Roughness", 0.12)
    mats.append(mat)

    return mats


# ==============================================================================
# ULTRA-LEAN BMESH SCULPTING & BIOMECHANICAL KITBASH HELPERS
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
    bm, pts, radii_xz, mat_idx=MAT_FLESH, sides=8,
    keel=0.0, squareness=0.0, dorsal_excavate=0.0,
    striation_amp=0.0, striation_freq=8.0,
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
        p_ns = noise3(p.x * 1.2, p.y * 1.2, p.z * 1.2) if striation_amp > 0.0 else 0.0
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

            if dorsal_excavate > 0.0 and st > 0.15:
                bay_mask = math.sin(math.pi * v_coord) ** 1.2
                lrz *= (1.0 - dorsal_excavate * bay_mask * (st ** 1.4))

            disp = 1.0
            if striation_amp > 0.0:
                disp += striation_amp * math.sin(th * striation_freq + 1.8 * p_ns) * sin_v
            if boil_amp > 0.0:
                disp += boil_amp * fbm3(p.x * 2.0 + ct, p.y * 2.0, p.z * 2.0 + st, octaves=2)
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
        sm_use = smooth if seg_materials is None else (m_use in (MAT_STEEL, MAT_GLOW_GREEN, MAT_GLOW_RED_EYE, MAT_FLESH, MAT_BONE))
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

def add_bio_dome_lobe(bm, center, rx, ry, rz, up_dir=Vector((0, 0, 1)), rings_n=5, segs=10, mat_idx=MAT_GLOW_GREEN, boil_amp=0.09):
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
                disp = 1.0 + boil_amp * fbm3(p.x * 2.2, p.y * 2.2, p.z * 2.2, octaves=2)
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

def add_crisp_box(bm, center, forward, up_hint, sx, sy, sz, mat_idx=MAT_DARK_ARMOR, skip_bottom=False, top_mat=None):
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

def add_glowing_inlay_strip(bm, p_a, p_b, normal, width=0.055, height=0.025, glow_mat=MAT_GLOW_RED_EYE):
    fwd = p_b - p_a
    length = fwd.length
    if length < 1e-4:
        return
    y_ax = fwd.normalized()
    z_ax = normal.normalized()
    x_ax = y_ax.cross(z_ax)
    if x_ax.length < 1e-6:
        x_ax, _ = safe_ortho(y_ax)
    else:
        x_ax.normalize()
    z_ax = x_ax.cross(y_ax).normalized()

    c = (p_a + p_b) * 0.5
    bx, by = width * 0.72, length * 0.54
    tx, ty = width * 0.42, max(0.008, length * 0.44)

    b0 = bm.verts.new(c - x_ax * bx - y_ax * by)
    b1 = bm.verts.new(c + x_ax * bx - y_ax * by)
    b2 = bm.verts.new(c + x_ax * bx + y_ax * by)
    b3 = bm.verts.new(c - x_ax * bx + y_ax * by)

    ct = c + z_ax * height
    t0 = bm.verts.new(ct - x_ax * tx - y_ax * ty)
    t1 = bm.verts.new(ct + x_ax * tx - y_ax * ty)
    t2 = bm.verts.new(ct + x_ax * tx + y_ax * ty)
    t3 = bm.verts.new(ct - x_ax * tx + y_ax * ty)

    for q in ((b0, b1, t1, t0), (b1, b2, t2, t1), (b2, b3, t3, t2), (b3, b0, t0, t3)):
        try:
            f = bm.faces.new(q); f.material_index = MAT_DARK_ARMOR; f.smooth = False
        except ValueError:
            pass
    try:
        fg = bm.faces.new((t0, t1, t2, t3)); fg.material_index = glow_mat; fg.smooth = False
    except ValueError:
        pass

def add_gear_servo_drum(bm, center, axis, radius, width, mat_main=MAT_STEEL, glow_mat=MAT_DARK_ARMOR, teeth=None):
    ax = axis.normalized()
    u_vec, v_vec = safe_ortho(ax)
    hw = width * 0.5
    sides = CFG['servo_sides'] if radius >= 0.16 else max(5, CFG['servo_sides'] - 1)
    if teeth is None:
        teeth = CFG['gear_teeth'] if radius >= 0.24 * S() else 0

    g_m = glow_mat if glow_mat is not None else MAT_DARK_ARMOR
    pts = [
        center - ax * hw,
        center + ax * (hw * 0.84),
        center + ax * (hw * 1.00),
        center + ax * (hw * 1.08),
        center + ax * (hw * 1.20),
    ]
    rads = [
        (radius * 0.88, radius * 0.88),
        (radius, radius),
        (radius * 0.72, radius * 0.72),
        (radius * 0.48, radius * 0.48),
        (radius * 0.28, radius * 0.28),
    ]
    add_lofted_form(bm, pts, rads, mat_idx=mat_main, sides=sides,
                    seg_materials=[mat_main, MAT_DARK_ARMOR, g_m, mat_main], smooth=False)

    if teeth > 0:
        n_seg = teeth * 2
        g_rings = []
        for z_mul, r_hi in ((-0.34, 0.96), (0.0, 1.11), (0.34, 0.96)):
            ring = []
            for j in range(n_seg):
                ang = (2.0 * math.pi * j) / n_seg
                rt = radius * (r_hi if (j % 2 == 0) else 0.96)
                ring.append(bm.verts.new(center + ax * (hw * z_mul) + (u_vec * math.cos(ang) + v_vec * math.sin(ang)) * rt))
            g_rings.append(ring)
        for r_i in range(2):
            for j in range(n_seg):
                jn = (j + 1) % n_seg
                try:
                    f = bm.faces.new((g_rings[r_i][j], g_rings[r_i + 1][j], g_rings[r_i + 1][jn], g_rings[r_i][jn]))
                    f.material_index = MAT_DARK_ARMOR; f.smooth = False
                except ValueError:
                    pass

def add_hydraulic_piston(bm, p_a, p_b, radius=0.055, with_spring=False, glow_collar=None):
    vec = p_b - p_a
    if vec.length < 1e-4:
        return
    d = vec.normalized()
    u_vec, _ = safe_ortho(d)
    split = p_a.lerp(p_b, 0.55)
    sides = max(5, CFG['cable_sides'] + 1)

    add_crisp_box(bm, p_a, d, u_vec, radius * 1.8, radius * 1.8, radius * 1.5, MAT_DARK_ARMOR)
    add_crisp_box(bm, p_b, d, u_vec, radius * 1.6, radius * 1.6, radius * 1.3, MAT_DARK_ARMOR)

    col_m = glow_collar if glow_collar is not None else MAT_DARK_ARMOR
    pts = [
        p_a + d * (radius * 0.5),
        split - d * (radius * 0.45),
        split,
        split + d * (radius * 0.30),
        p_b - d * (radius * 0.5),
    ]
    rads = [
        (radius, radius),
        (radius, radius),
        (radius * 1.30, radius * 1.30),
        (radius * 0.54, radius * 0.54),
        (radius * 0.54, radius * 0.54),
    ]
    add_lofted_form(bm, pts, rads, sides=sides,
                    seg_materials=[MAT_STEEL, col_m, MAT_DARK_ARMOR, MAT_CHROME],
                    cap_start=False, cap_end=False, smooth=True)

    if with_spring:
        sp_pts = [p_a.lerp(p_b, 0.24 + 0.60 * (k / 6.0)) for k in range(7)]
        sp_rads = [(radius * (1.40 if k % 2 == 0 else 0.90), radius * (1.40 if k % 2 == 0 else 0.90)) for k in range(7)]
        add_lofted_form(bm, sp_pts, sp_rads, mat_idx=MAT_DARK_ARMOR, sides=sides,
                        cap_start=True, cap_end=True, smooth=False)

def add_cable_or_conduit(bm, ctrl_pts, radius=0.040, mat_idx=MAT_CABLE, ribs=True, collar_mat=None):
    pts = catmull_rom_chain(ctrl_pts, subdivisions=CFG['cable_sub'])
    n = len(pts)
    rads, seg_mats = [], []
    for i in range(n):
        is_collar = (collar_mat is not None) and (i in (1, n // 2, n - 2)) and n >= 5
        r = radius * (1.32 if is_collar else 1.0)
        rads.append((r, r))
        if i < n - 1:
            next_col = (collar_mat is not None) and ((i + 1) in (1, n // 2, n - 2)) and n >= 5
            seg_mats.append(collar_mat if (is_collar and next_col) else mat_idx)

    add_lofted_form(
        bm, pts, rads, mat_idx=mat_idx, sides=CFG['cable_sides'],
        rib_amp=(0.15 if ribs else 0.0), rib_freq=max(8.0, n * 1.1),
        cap_start=False, cap_end=False, seg_materials=(seg_mats if collar_mat else None), smooth=True
    )

def add_muscle_bundle(bm, p_a, p_b, bow_vec, rx_mid, rz_mid, mat_idx=MAT_FLESH):
    segs, sides = CFG['musc_segs'], CFG['musc_sides']
    pts, rads = [], []
    for i in range(segs):
        t = i / (segs - 1)
        bell = math.sin(math.pi * t) ** 0.68
        pts.append(p_a.lerp(p_b, t) + bow_vec * (math.sin(math.pi * t) ** 1.08))
        rs = 0.20 + 0.80 * bell
        rads.append((rx_mid * rs, rz_mid * rs))
    add_lofted_form(
        bm, pts, rads, mat_idx=mat_idx, sides=sides,
        striation_amp=0.14, striation_freq=5.0, smooth=True,
        cap_start=False, cap_end=False,
        end_mat_idx=(MAT_DARK_GORE if mat_idx == MAT_FLESH else None)
    )

def add_razor_spike(bm, base_pos, dir_vec, bend_vec, length, rx_base, rz_base, mat_idx=MAT_BONE, segs=3, sides=3):
    d, b = dir_vec.normalized(), bend_vec.normalized()
    pts, rads = [], []
    for i in range(segs):
        t = i / (segs - 1)
        pts.append(base_pos + d * (length * t) + b * (length * 0.28 * (t * t)))
        tp = (1.0 - t) ** 0.82
        rads.append((max(0.002, rx_base * tp), max(0.002, rz_base * tp)))
    add_lofted_form(bm, pts, rads, mat_idx=mat_idx, sides=sides,
                    cap_start=False, taper_to_tip=True, smooth=False)

def add_curved_armor_plate(
    bm, grid, outward_hint, thickness=0.08, mat_outer=MAT_STEEL, mat_inner=MAT_CARBON,
    seam_rows=(), seam_cols=(), rib_rows=(), carbon_inset_rect=None, scars=(), solid_back=False
):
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
        u_t = i / max(1, nu - 1)
        for j in range(nv):
            v_t = j / max(1, nv - 1)
            p, n = grid[i][j], normals[i][j]
            is_border = (i == 0 or i == nu - 1 or j == 0 or j == nv - 1)
            th = thickness * (0.38 if is_border else 1.0)

            if not is_border:
                if carbon_inset_rect is not None:
                    i0, i1, j0, j1 = carbon_inset_rect
                    if i0 <= i <= i1 and j0 <= j <= j1:
                        th *= 0.62
                if i in seam_rows or j in seam_cols:
                    th *= 0.44
                elif i in rib_rows:
                    th *= 1.35

            for (su0, sv0, su1, sv1, s_depth) in scars:
                ax, ay = su1 - su0, sv1 - sv0
                bx, by = u_t - su0, v_t - sv0
                proj = max(0.0, min(1.0, (ax * bx + ay * by) / (ax * ax + ay * ay + 1e-8)))
                d_seg = math.hypot(bx - ax * proj, by - ay * proj)
                if d_seg < 0.08:
                    th -= thickness * s_depth * ((1.0 - d_seg / 0.08) ** 1.4) * math.sin(math.pi * proj)

            outer_v[i][j] = bm.verts.new(p + n * th)
            if solid_back or is_border:
                inner_v[i][j] = bm.verts.new(p)

    for i in range(nu - 1):
        for j in range(nv - 1):
            is_seam = (i in seam_rows or (i + 1) in seam_rows or j in seam_cols or (j + 1) in seam_cols)
            is_carbon = False
            if carbon_inset_rect is not None:
                i0, i1, j0, j1 = carbon_inset_rect
                is_carbon = (i0 <= i and (i + 1) <= i1 and j0 <= j and (j + 1) <= j1)
            uvs = ((i / (nu - 1), j / (nv - 1)), ((i + 1) / (nu - 1), j / (nv - 1)),
                   ((i + 1) / (nu - 1), (j + 1) / (nv - 1)), (i / (nu - 1), (j + 1) / (nv - 1)))
            try:
                fo = bm.faces.new((outer_v[i][j], outer_v[i + 1][j], outer_v[i + 1][j + 1], outer_v[i][j + 1]))
                fo.material_index = MAT_CARBON if is_carbon else (MAT_DARK_ARMOR if is_seam else mat_outer)
                fo.smooth = False
                for lp, uv in zip(fo.loops, uvs):
                    lp[uv_lay].uv = uv
            except ValueError:
                pass
            if solid_back:
                try:
                    fi = bm.faces.new((inner_v[i][j], inner_v[i][j + 1], inner_v[i + 1][j + 1], inner_v[i + 1][j]))
                    fi.material_index = mat_inner; fi.smooth = False
                except ValueError:
                    pass

    for j in range(nv - 1):
        for vs in ((outer_v[0][j], outer_v[0][j + 1], inner_v[0][j + 1], inner_v[0][j]),
                   (outer_v[-1][j + 1], outer_v[-1][j], inner_v[-1][j], inner_v[-1][j + 1])):
            try:
                f = bm.faces.new(vs); f.material_index = MAT_DARK_ARMOR; f.smooth = False
            except ValueError:
                pass
    for i in range(nu - 1):
        for vs in ((outer_v[i + 1][0], outer_v[i][0], inner_v[i][0], inner_v[i + 1][0]),
                   (outer_v[i][nv - 1], outer_v[i + 1][nv - 1], inner_v[i + 1][nv - 1], inner_v[i][nv - 1])):
            try:
                f = bm.faces.new(vs); f.material_index = MAT_DARK_ARMOR; f.smooth = False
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
# SUB-TILE UV MAPPER, VERTEX COLOR DIRT/GRIME BAKER & PART FINALIZER
# ==============================================================================
def _tri_wave01(val):
    m = val % 2.0
    return (2.0 - m) if m > 1.0 else m

def remap_bmesh_uvs_to_mutant_beast(bm):
    uv_lay = bm.loops.layers.uv.verify()
    for f in bm.faces:
        u0, u1, v0, v1 = MUTANT_BEAST_UV_TILES.get(f.material_index, MUTANT_BEAST_UV_TILES[MAT_STEEL])
        us = [lp[uv_lay].uv[0] for lp in f.loops]
        vs = [lp[uv_lay].uv[1] for lp in f.loops]
        if (max(us) - min(us) if us else 0.0) < 1e-4 and (max(vs) - min(vs) if vs else 0.0) < 1e-4:
            nx, ny, nz = abs(f.normal.x), abs(f.normal.y), abs(f.normal.z)
            for lp in f.loops:
                co = lp.vert.co
                if nz >= nx and nz >= ny:
                    ru, rv = co.x * 0.58, co.y * 0.58
                elif nx >= ny and nx >= nz:
                    ru, rv = co.y * 0.58, co.z * 0.58
                else:
                    ru, rv = co.x * 0.58, co.z * 0.58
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
            is_glow = m_idx in (MAT_GLOW_GREEN, MAT_GLOW_RED_EYE)
            for l_idx in poly.loop_indices:
                v = verts[me.loops[l_idx].vertex_index]
                if is_glow:
                    pulse = 0.86 + 0.14 * noise3(v.co.x * 2.5, v.co.y * 2.5, v.co.z * 2.5)
                    ca.data[l_idx].color = (min(1.0, br * pulse), min(1.0, bg * pulse), min(1.0, bb * pulse), ba)
                else:
                    grime = fbm3(v.co.x * 1.8, v.co.y * 1.8, v.co.z * 1.8, octaves=2)
                    ao = max(0.52, min(1.16, 0.88 + 0.16 * v.normal.z + 0.20 * grime))
                    blood = 0.055 if (m_idx in (MAT_STEEL, MAT_BONE) and grime < -0.10) else 0.0
                    ca.data[l_idx].color = (min(1.0, br * ao + blood), min(1.0, bg * ao), min(1.0, bb * ao), ba)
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
# PEMBANGUN ANATOMI BIPEDAL WENDIGO WALKER (JALAN 2 KAKI + TANGAN & KAKI PANJANG)
# ==============================================================================
def _add_wendigo_palmate_antlers(bm, exp_vec=Vector((0.0, 0.0, 0.0))):
    """Mahkota Tanduk Rusa/Moose 12-Cabang Menjulang Tinggi di Atas Kepala Bipedal Wendigo!"""
    sm = S()
    a_sides = CFG['antler_sides']

    for s in (-1.0, 1.0):
        ped_a = V(0.24 * s, 1.62, 3.70) + exp_vec
        ped_b = V(0.38 * s, 1.56, 3.84) + exp_vec
        add_gear_servo_drum(bm, ped_b, ped_b - ped_a, radius=0.125 * sm, width=0.11 * sm,
                            mat_main=MAT_BONE, glow_mat=MAT_DARK_GORE, teeth=0)

        # Sweeping Palmate Antler Beam towering up to Z = 5.65!
        beam_ctrl = [
            ped_b,
            V(0.88 * s, 1.42, 3.96) + exp_vec,
            V(1.52 * s, 1.30, 4.24) + exp_vec,
            V(1.98 * s, 1.38, 4.72) + exp_vec,
            V(2.18 * s, 1.56, 5.22) + exp_vec,
            V(1.94 * s, 1.74, 5.64) + exp_vec,
        ]
        b_pts = catmull_rom_chain(beam_ctrl, subdivisions=2)
        n_bp = len(b_pts)
        b_rads, b_mats = [], []
        for idx in range(n_bp):
            t = idx / max(1, n_bp - 1)
            palm_widen = 1.0 + 0.68 * math.sin(math.pi * min(1.0, max(0.0, (t - 0.15) / 0.65)))
            tp = (1.0 - t) ** 0.68
            rx = max(0.010 * sm, 0.096 * sm * tp * palm_widen)
            rz = max(0.010 * sm, 0.072 * sm * tp)
            b_rads.append((rx, rz))
            if idx < n_bp - 1:
                b_mats.append(MAT_DARK_GORE if t > 0.86 else MAT_BONE)

        add_lofted_form(bm, b_pts, b_rads, mat_idx=MAT_BONE, sides=a_sides,
                        seg_materials=b_mats, cap_start=True, taper_to_tip=True, smooth=True)

        # Palmate Moose-Antler Bone Webbing
        web_grid = [
            [V(0.96 * s, 1.42, 4.00) + exp_vec, V(1.38 * s, 1.34, 4.18) + exp_vec, V(1.80 * s, 1.36, 4.50) + exp_vec],
            [V(1.02 * s, 1.54, 4.20) + exp_vec, V(1.44 * s, 1.48, 4.44) + exp_vec, V(1.78 * s, 1.50, 4.74) + exp_vec],
        ]
        add_curved_armor_plate(bm, web_grid, Vector((0.0, 1.0, 0.35)), thickness=0.040 * sm,
                               mat_outer=MAT_BONE, mat_inner=MAT_BONE, solid_back=True)

        # 5 Branching Razor Tines per Side (12-Point Crown)
        tine_specs = [
            (V(0.64 * s, 1.50, 3.88), Vector((0.18 * s, 0.78, 0.60)), Vector((-0.25 * s, 0.30, 0.90)), 0.66, 0.062),
            (V(1.06 * s, 1.42, 4.10), Vector((0.04 * s, 0.24, 0.96)), Vector((-0.36 * s, 0.15, 0.85)), 0.82, 0.064),
            (V(1.46 * s, 1.40, 4.32), Vector((0.10 * s, 0.28, 0.95)), Vector((-0.32 * s, 0.10, 0.88)), 0.94, 0.068),
            (V(1.82 * s, 1.42, 4.62), Vector((0.14 * s, 0.20, 0.96)), Vector((-0.38 * s, 0.12, 0.85)), 0.86, 0.060),
            (V(1.56 * s, 1.28, 4.26), Vector((0.36 * s, -0.80, 0.48)), Vector((-0.10 * s, -0.30, 0.95)), 0.72, 0.056),
        ]
        for b_pos, d_v, bnd_v, l_b, r_b in tine_specs:
            add_razor_spike(bm, b_pos + exp_vec, d_v, bnd_v,
                            length=l_b * sm, rx_base=r_b * sm, rz_base=r_b * 0.86 * sm,
                            mat_idx=MAT_BONE, segs=4, sides=max(4, a_sides - 1))


def build_upper_torso(col, mats, out_list):
    """
    UpperTorso â€” Postur Tegak Membungkuk Predator (Bipedal Hunched Wendigo Thorax):
    - Naik dari pinggang ramping Waist (0, 0.18, 1.35) membungkuk ke bahu lebar (Â±1.42, 0.68, 2.88)
      dan leher Neck (0, 1.12, 3.32)!
    - Penuh tulang rusuk mencuat ke depan dada, duri tulang belakang tajam, bulu hitam menggantung,
      rangka dalam Carbon-Fiber, drum servo bahu, dan kabel perut menggantung!
    """
    bm = bmesh.new()
    sm = S()

    # 1. Segmented Carbon/Gunmetal Sternum Breastplate down the Front of the Upright Chest
    for k in range(4):
        tk = k / 3.0
        yk = 0.62 + tk * 0.56
        zk = 1.62 + tk * 1.32
        add_crisp_box(bm, V(0.0, yk, zk), Vector((0, 0.38, 0.92)), Vector((0, 1, -0.38)),
                      0.40 * sm, 0.44 * sm, 0.12 * sm, MAT_DARK_ARMOR, top_mat=MAT_CARBON)

    # Internal Pulsing Corrupted-Green Heart/Core visible behind the gaunt ribs
    add_lofted_form(
        bm, [V(0.0, 0.34, 1.72), V(0.0, 0.56, 2.42), V(0.0, 0.80, 3.02)],
        [(0.30 * sm, 0.24 * sm), (0.46 * sm, 0.36 * sm), (0.32 * sm, 0.24 * sm)],
        mat_idx=MAT_GLOW_GREEN, sides=6, smooth=True
    )

    # Carbon-Fiber Inner Skeletal Spine Struts running vertically up the arched back
    for x_ch in (-0.26, 0.26):
        p_bot, p_top = V(x_ch, -0.04, 1.32), V(x_ch, 0.72, 3.42)
        add_crisp_box(bm, (p_bot + p_top) * 0.5, p_top - p_bot, Vector((0, -1, 0.35)),
                      0.12 * sm, (p_top - p_bot).length, 0.14 * sm, MAT_CARBON)

    # 2. Prominent Starved Bipedal Bone Ribcage wrapping forward from Dorsal Spine to Front Sternum!
    n_ribs = CFG['ribs']
    for r_idx in range(n_ribs):
        t = r_idx / max(1, n_ribs - 1)
        sp_y = 0.04 + (t ** 1.25) * 0.74
        sp_z = 1.48 + t * 1.76
        st_y = 0.58 + t * 0.56
        st_z = 1.42 + t * 1.54
        w_rib = 0.68 + 0.36 * math.sin(math.pi * (t * 0.82 + 0.14))
        for s in (-1.0, 1.0):
            rib_pts = [
                V(0.16 * s, sp_y, sp_z),
                V(w_rib * 0.88 * s, (sp_y + st_y) * 0.42 - 0.10, (sp_z + st_z) * 0.54 + 0.06),
                V(w_rib * 1.06 * s, (sp_y + st_y) * 0.58,        (sp_z + st_z) * 0.50),
                V(w_rib * 0.64 * s, st_y + 0.06,                  st_z + 0.02),
                V(0.16 * s, st_y, st_z),
            ]
            add_lofted_form(bm, rib_pts, [(0.058 * sm, 0.042 * sm)] * 5,
                            mat_idx=MAT_BONE, sides=4, cap_start=False, cap_end=False, smooth=False)

    # 3. Hunched Upright Emaciated Wendigo Thorax Core
    core_st = [
        (V(0.0, 0.16, 1.26), (0.44 * sm, 0.36 * sm)),  # Narrow starved waist base
        (V(0.0, 0.30, 1.82), (0.68 * sm, 0.52 * sm)),
        (V(0.0, 0.52, 2.45), (0.90 * sm, 0.66 * sm)),  # Broad upper ribcage
        (V(0.0, 0.76, 2.98), (0.96 * sm, 0.68 * sm)),  # Hunched shoulder-withers mass
        (V(0.0, 0.98, 3.26), (0.64 * sm, 0.50 * sm)),
        (V(0.0, 1.16, 3.40), (0.44 * sm, 0.38 * sm)),  # Forward-jutting Neck socket
    ]
    c_pts = catmull_rom_chain([s[0] for s in core_st], 2)
    c_rads = []
    for idx in range(len(c_pts)):
        u = idx / (len(c_pts) - 1) * (len(core_st) - 1)
        i0 = min(len(core_st) - 2, int(u)); f = u - i0
        c_rads.append((core_st[i0][1][0] * (1 - f) + core_st[i0 + 1][1][0] * f,
                       core_st[i0][1][1] * (1 - f) + core_st[i0 + 1][1][1] * f))
    add_lofted_form(bm, c_pts, c_rads, mat_idx=MAT_DARK_GORE, sides=CFG['torso_sides'],
                    striation_amp=0.10, striation_freq=9.0, boil_amp=0.08, smooth=True)

    # Jagged Bony Wendigo Dorsal Spine Spikes jutting backward & upward along the hunched back!
    for sp_i in range(6):
        u_sp = sp_i / 5.0
        y_sp = -0.14 + (u_sp ** 1.3) * 0.68
        z_sp = 1.56 + u_sp * 1.86
        add_razor_spike(bm, V(0.0, y_sp, z_sp), Vector((0.0, -0.78, 0.62)), Vector((0.0, -0.5, 0.85)),
                        length=0.38 * sm, rx_base=0.052 * sm, rz_base=0.078 * sm, mat_idx=MAT_BONE, segs=3)

    # 4. Broad Bipedal Clavicles, Stretched Pectoral/Lat Muscle Strands, Shoulder Servos & Hanging Cables
    for s in (-1.0, 1.0):
        sh_pt = JOINTS["FR"]["Hip"] if s > 0 else JOINTS["FL"]["Hip"]
        # Clavicle & Scapula Muscle Strands
        add_muscle_bundle(bm, V(0.20 * s, 0.92, 3.12), sh_pt, V(0.12 * s, 0.24, 0.14), 0.22 * sm, 0.18 * sm)
        add_muscle_bundle(bm, V(0.22 * s, 0.28, 2.95), sh_pt, V(0.16 * s, -0.22, 0.24), 0.26 * sm, 0.20 * sm)
        add_muscle_bundle(bm, V(0.36 * s, 0.18, 1.48), sh_pt + V(-0.14 * s, -0.10, -0.15),
                          V(0.22 * s, -0.14, 0.08), 0.22 * sm, 0.18 * sm)
        add_muscle_bundle(bm, V(0.18 * s, 0.85, 2.38), sh_pt + V(-0.10 * s, 0.05, -0.10),
                          V(0.16 * s, 0.26, -0.08), 0.23 * sm, 0.18 * sm)

        # Circular Shoulder Gear-Servo Drum anchoring the super-long arms!
        drum_c = sh_pt - V(0.16 * s, 0.0, 0.0)
        add_gear_servo_drum(bm, drum_c, Vector((s, 0.0, 0.0)),
                            radius=0.34 * sm, width=0.30 * sm, mat_main=MAT_STEEL, glow_mat=MAT_DARK_ARMOR)
        add_hydraulic_piston(bm, V(0.68 * s, 0.26, 1.82), drum_c + V(0.0, -0.08, -0.16),
                             radius=0.056 * sm, with_spring=True)

        # Hanging "Exposed Cables" Loops under the upright ribcage & armpits
        add_cable_or_conduit(bm, [
            sh_pt + V(-0.18 * s, -0.05, -0.22),
            V(0.98 * s, 0.36, 1.95),
            V(0.62 * s, 0.26, 1.38),
            V(0.38 * s, 0.16, 1.32),
        ], radius=0.044 * sm, mat_idx=MAT_CABLE, ribs=True, collar_mat=MAT_STEEL)

        add_cable_or_conduit(bm, [
            V(0.34 * s, 1.02, 3.24),
            V(0.92 * s, 0.78, 2.72),
            V(0.76 * s, 0.56, 1.96),
            V(0.42 * s, 0.30, 1.40),
        ], radius=0.036 * sm, mat_idx=MAT_CABLE, ribs=True, collar_mat=MAT_DARK_ARMOR)

    # 5. Shaggy Black "Synthetic Fur / Fiber" Hunched Neck Mane & Tattered Chest Fur
    random.seed(RANDOM_SEED)
    n_mane = CFG['mane_rows']
    for k in range(n_mane):
        u = k / max(1, n_mane - 1)
        y_f = 0.42 + u * 0.76
        z_f = 2.95 + u * 0.62
        for s in (-1.0, 0.0, 1.0):
            if s == 0.0 and k % 2 == 1:
                continue
            x_f = s * (0.22 + 0.16 * random.random())
            add_razor_spike(bm, V(x_f, y_f, z_f - abs(x_f) * 0.18),
                            Vector((s * 0.28, -0.62, 0.74)), Vector((0.0, -0.35, 0.90)),
                            length=(0.44 + 0.12 * random.random()) * sm,
                            rx_base=0.072 * sm, rz_base=0.042 * sm, mat_idx=MAT_FUR, segs=3)

    # Kunci AABB UpperTorso presisi di (0.0000, 0.5000*S, 2.5000*S)
    xh, ymin, ymax, zmin, zmax = JOINTS["UT_BBox"]
    lock_exact_bbox(bm, x_half=xh, y_min=ymin, y_max=ymax, z_min=zmin, z_max=zmax)

    return finalize_part_object("UpperTorso", bm, col, mats, out_list)


def build_lower_torso(col, mats, out_list):
    """
    LowerTorso â€” Perut Cekung Kelaparan Vertikal & Panggul Bipedal (Z = -0.45 s/d +1.42):
    - Menghubungkan pinggang sempit Waist (0, 0.18, 1.35) ke engsel paha RL/RR_Hip (Â±0.86, -0.10, -0.05)
      dan pangkal ekor TailJoint (0, -0.52, -0.18).
    """
    bm = bmesh.new()
    sm = S()

    stations = [
        (V(0.0,  0.18,  1.40), (0.44 * sm, 0.36 * sm)),  # Connects cleanly into UpperTorso waist
        (V(0.0,  0.06,  0.86), (0.37 * sm, 0.29 * sm)),  # Hollow starved Wendigo midriff!
        (V(0.0, -0.04,  0.34), (0.58 * sm, 0.42 * sm)),
        (V(0.0, -0.10, -0.08), (0.76 * sm, 0.50 * sm)),  # Bipedal iliac pelvis breadth
        (V(0.0, -0.16, -0.44), (0.42 * sm, 0.34 * sm)),  # Groin / pelvic floor
    ]
    pts = catmull_rom_chain([s[0] for s in stations], 2)
    rads = []
    for idx in range(len(pts)):
        u = idx / (len(pts) - 1) * (len(stations) - 1)
        i0 = min(len(stations) - 2, int(u)); f = u - i0
        rads.append((stations[i0][1][0] * (1 - f) + stations[i0 + 1][1][0] * f,
                     stations[i0][1][1] * (1 - f) + stations[i0 + 1][1][1] * f))
    add_lofted_form(bm, pts, rads, mat_idx=MAT_FLESH, sides=8,
                    striation_amp=0.12, striation_freq=8.0, smooth=True)

    # Vertical Carbon-Fiber Lumbar Spine & Weathered-Steel Bipedal Pelvis Girdle
    pelvis_pts = [V(0.0, -0.04, 0.36), V(0.0, -0.10, 0.02), V(0.0, -0.14, -0.26), V(0.0, -0.18, -0.46)]
    add_lofted_form(
        bm, pelvis_pts,
        [(0.64 * sm, 0.44 * sm), (0.84 * sm, 0.54 * sm), (0.68 * sm, 0.46 * sm), (0.40 * sm, 0.32 * sm)],
        mat_idx=MAT_STEEL, sides=8, squareness=0.70, end_mat_idx=MAT_CARBON, smooth=False
    )

    # Lumbar vertebrae blocks up the narrow waist
    for lz in (0.48, 0.80, 1.12):
        add_crisp_box(bm, V(0.0, -0.18 + lz * 0.12, lz), Vector((0, 0.15, 1)), Vector((0, -1, 0.15)),
                      0.34 * sm, 0.24 * sm, 0.22 * sm, MAT_CARBON)

    for s in (-1.0, 1.0):
        hip_pt = JOINTS["RR"]["Hip"] if s > 0 else JOINTS["RL"]["Hip"]
        drum_c = hip_pt - V(0.16 * s, 0.0, 0.0)
        add_gear_servo_drum(bm, drum_c, Vector((s, 0.0, 0.0)),
                            radius=0.33 * sm, width=0.28 * sm, mat_main=MAT_STEEL, glow_mat=MAT_DARK_ARMOR)

        # Vertical abdominal obliquus tendons & hydraulic waist stabilizers
        add_muscle_bundle(bm, V(0.36 * s, 0.14, 1.32), V(0.68 * s, -0.04, 0.14),
                          V(0.10 * s, 0.04, 0.0), 0.16 * sm, 0.14 * sm)
        add_hydraulic_piston(bm, V(0.34 * s, 0.22, 1.24), V(0.62 * s, 0.14, 0.16),
                             radius=0.046 * sm, with_spring=True)

        # Hanging groin/hip Exposed Cables
        add_cable_or_conduit(bm, [
            V(0.42 * s, 0.08, 1.18),
            V(0.58 * s, -0.24, 0.52),
            V(0.76 * s, -0.28, -0.12),
            V(0.32 * s, -0.44, -0.26),
        ], radius=0.040 * sm, mat_idx=MAT_CABLE, ribs=True, collar_mat=MAT_STEEL)

    return finalize_part_object("LowerTorso", bm, col, mats, out_list)


def build_head(col, mats, out_list):
    """
    Head â€” Tengkorak Rusa/Elk Wendigo Putih Berdarah Menjulur dari Leher Bungkuk + Tanduk 12-Cabang!
    """
    bm = bmesh.new()
    sm = S()

    # 1. Hunched Forward-Jutting Muscular Wendigo Neck & Hanging Black Throat Fur
    neck_pts = [V(0.0, 1.06, 3.28), V(0.0, 1.32, 3.40), V(0.0, 1.62, 3.44)]
    add_lofted_form(bm, neck_pts, [(0.42 * sm, 0.38 * sm), (0.46 * sm, 0.40 * sm), (0.38 * sm, 0.34 * sm)],
                    mat_idx=MAT_FLESH, sides=8, striation_amp=0.11, striation_freq=7.0, smooth=True)

    for kf in range(6):
        xf = ((kf / 5.0) - 0.5) * 0.54
        add_razor_spike(bm, V(xf, 1.32 + (kf % 2) * 0.24, 3.12), Vector((xf * 0.25, 0.10, -0.98)),
                        Vector((0.0, -0.35, -0.9)), length=0.62 * sm,
                        rx_base=0.076 * sm, rz_base=0.046 * sm, mat_idx=MAT_FUR, segs=3)

    # 2. BLEACHED CERVID WENDIGO SKULL (angled ~18 deg downward in a terrifying bipedal predator stare!)
    skull_st = [
        (V(0.0, 1.46, 3.54), (0.48 * sm, 0.40 * sm)),
        (V(0.0, 1.86, 3.62), (0.56 * sm, 0.42 * sm)),
        (V(0.0, 2.26, 3.52), (0.45 * sm, 0.33 * sm)),
        (V(0.0, 2.62, 3.36), (0.29 * sm, 0.24 * sm)),
        (V(0.0, 3.04, 3.20), (0.23 * sm, 0.20 * sm)),
        (V(0.0, 3.42, 3.06), (0.17 * sm, 0.15 * sm)),
    ]
    s_pts = catmull_rom_chain([s[0] for s in skull_st], 2)
    s_rads = []
    for idx in range(len(s_pts)):
        u = idx / (len(s_pts) - 1) * (len(skull_st) - 1)
        i0 = min(len(skull_st) - 2, int(u)); f = u - i0
        s_rads.append((skull_st[i0][1][0] * (1 - f) + skull_st[i0 + 1][1][0] * f,
                       skull_st[i0][1][1] * (1 - f) + skull_st[i0 + 1][1][1] * f))
    add_lofted_form(bm, s_pts, s_rads, mat_idx=MAT_BONE, sides=10,
                    squareness=0.28, striation_amp=0.06, striation_freq=6.0, smooth=True)

    # Hollow Dark Triangular Nasal Cavity Aperture
    add_crisp_box(bm, V(0.0, 3.30, 3.14), Vector((0, 1, -0.34)), Vector((0, 0.34, 1)),
                  0.17 * sm, 0.38 * sm, 0.14 * sm, MAT_DARK_GORE)

    # 3. Screaming Hinged Lower Bone Mandible dropping wide open!
    j_pts = [V(0.0, 1.62, 3.14), V(0.0, 2.12, 2.82), V(0.0, 2.68, 2.54), V(0.0, 3.18, 2.38)]
    j_rads = [(0.39 * sm, 0.14 * sm), (0.30 * sm, 0.12 * sm), (0.21 * sm, 0.11 * sm), (0.14 * sm, 0.09 * sm)]
    add_lofted_form(bm, j_pts, j_rads, mat_idx=MAT_BONE, sides=8, squareness=0.48, smooth=False)
    add_lofted_form(bm, [p + V(0, 0, 0.06) for p in j_pts], [(r[0] * 0.78, 0.065 * sm) for r in j_rads],
                    mat_idx=MAT_DARK_GORE, sides=6, smooth=True)
    add_lofted_form(bm, [V(0.0, 1.98, 2.98), V(0.0, 2.60, 2.76), V(0.02, 3.16, 2.56)],
                    [(0.13 * sm, 0.045 * sm), (0.10 * sm, 0.038 * sm), (0.01 * sm, 0.01 * sm)],
                    mat_idx=MAT_FLESH, sides=5, cap_start=False, taper_to_tip=True, smooth=True)

    for s in (-1.0, 1.0):
        gaze_dir = Vector((0.34 * s, 0.90, -0.22)).normalized()
        add_gear_servo_drum(bm, V(0.33 * s, 2.22, 3.52), gaze_dir,
                            radius=0.14 * sm, width=0.09 * sm, mat_main=MAT_DARK_GORE, glow_mat=None, teeth=0)

        c_a, c_b = V(0.52 * s, 1.82, 3.36), V(0.29 * s, 2.54, 3.24)
        add_crisp_box(bm, (c_a + c_b) * 0.5, c_b - c_a, Vector((0.25 * s, 0, 1)),
                      0.10 * sm, (c_b - c_a).length, 0.088 * sm, MAT_BONE)
        add_muscle_bundle(bm, V(0.43 * s, 1.90, 3.30), V(0.30 * s, 2.28, 2.78),
                          V(0.08 * s, -0.05, 0.0), 0.088 * sm, 0.068 * sm, mat_idx=MAT_FLESH)

        ear_pts = [V(0.40 * s, 1.62, 3.64), V(0.72 * s, 1.38, 3.60), V(0.98 * s, 1.22, 3.52)]
        add_lofted_form(bm, ear_pts, [(0.11 * sm, 0.065 * sm), (0.09 * sm, 0.05 * sm), (0.015 * sm, 0.015 * sm)],
                        mat_idx=MAT_DARK_GORE, sides=4, cap_start=False, taper_to_tip=True, smooth=True)

        # Carnivore Fangs & Jagged Cheek Teeth
        add_razor_spike(bm, V(0.16 * s, 3.22, 3.00), Vector((0.04 * s, 0.06, -1.0)), Vector((0, -0.3, 0)),
                        0.34 * sm, 0.048 * sm, 0.060 * sm, MAT_BONE, 4)
        add_razor_spike(bm, V(0.13 * s, 3.06, 2.46), Vector((0.05 * s, 0.22, 0.96)), Vector((0, -0.2, 0)),
                        0.30 * sm, 0.042 * sm, 0.052 * sm, MAT_BONE, 4)
        for t_i in range(4):
            yt = 2.28 + t_i * 0.21
            zt_u = 3.28 - t_i * 0.06
            zt_l = 2.74 - t_i * 0.08
            add_razor_spike(bm, V((0.26 - t_i * 0.022) * s, yt, zt_u), Vector((0, 0.04, -1)), Vector((0, -0.2, 0)),
                            0.18 * sm, 0.032 * sm, 0.042 * sm, MAT_BONE, 3)
            add_razor_spike(bm, V((0.21 - t_i * 0.018) * s, yt, zt_l), Vector((0, 0.12, 1)), Vector((0, -0.2, 0)),
                            0.16 * sm, 0.028 * sm, 0.036 * sm, MAT_BONE, 3)

    if TARGET_RIG == "StalkerHound":
        _add_wendigo_palmate_antlers(bm)

    return finalize_part_object("Head", bm, col, mats, out_list)


def build_head_plate_behemoth_only(col, mats, out_list):
    """Comp_HeadPlate (khusus mode 25-part ArmoredBehemoth): Pelat Tengkorak + Tanduk 12-Cabang."""
    bm = bmesh.new()
    sm = S()
    exp_vec = V(0.0, EXPLODED_ARMOR_OFFSET * 0.35, EXPLODED_ARMOR_OFFSET * 0.50)

    c_grid = [
        [V(((j / 4.0) * 2.0 - 1.0) * wb, yb, zc - (((j / 4.0) * 2.0 - 1.0) ** 2) * 0.14) + exp_vec for j in range(5)]
        for (yb, wb, zc) in ((1.48, 0.48, 3.88), (1.88, 0.54, 3.94), (2.30, 0.38, 3.82), (2.72, 0.22, 3.62))
    ]
    add_curved_armor_plate(bm, c_grid, Vector((0.0, 0.35, 0.94)), thickness=0.08 * sm,
                           mat_outer=MAT_STEEL, mat_inner=MAT_CARBON, solid_back=True)
    _add_wendigo_palmate_antlers(bm, exp_vec=exp_vec)

    return finalize_part_object("Comp_HeadPlate", bm, col, mats, out_list)


def build_optic_visor(col, mats, out_list):
    """OpticVisor â€” Sepasang Mata Merah Menyala Tajam di Dalam Soket Tengkorak Rusa!"""
    bm = bmesh.new()
    sm = S()

    for s in (-1.0, 1.0):
        eye_pts = [
            V(0.22 * s, 2.38, 3.46),
            V(0.32 * s, 2.38, 3.50),
            V(0.41 * s, 2.30, 3.54),
            V(0.49 * s, 2.16, 3.57),
        ]
        eye_rads = [(0.020 * sm, 0.018 * sm), (0.070 * sm, 0.058 * sm),
                    (0.072 * sm, 0.060 * sm), (0.018 * sm, 0.016 * sm)]
        add_lofted_form(bm, eye_pts, eye_rads, mat_idx=MAT_GLOW_RED_EYE, sides=6, smooth=True)

    return finalize_part_object("OpticVisor", bm, col, mats, out_list)


def build_spine_or_reactor_core(col, mats, out_list):
    """
    Comp_SpineCore / Comp_ReactorCore â€” Punggung Atas Bipedal:
    - Inti Reaktor Corrupted Green + Celah Termal Merah Menyala + Sepasang Cerobong Knalpot Punggung
      yang Menjulang dari Belikat!
    """
    bm = bmesh.new()
    sm = S()

    # Internal Corrupted-Green Spinal Reactor Core following the hunched upper back
    add_lofted_form(
        bm, [V(0.0, -0.08, 1.68), V(0.0, 0.14, 2.42), V(0.0, 0.44, 3.12)],
        [(0.24 * sm, 0.18 * sm), (0.38 * sm, 0.28 * sm), (0.26 * sm, 0.20 * sm)],
        mat_idx=MAT_GLOW_GREEN, sides=8, rib_amp=0.12, rib_freq=8.0, smooth=True
    )

    p_bot, p_top = V(0.0, -0.18, 1.72), V(0.0, 0.36, 3.16)
    add_crisp_box(bm, (p_bot + p_top) * 0.5, p_top - p_bot, Vector((0, -1, 0.35)),
                  0.66 * sm, (p_top - p_bot).length, 0.34 * sm, MAT_DARK_ARMOR, top_mat=MAT_CARBON)

    for s in (-1.0, 1.0):
        # Twin Vertical Glowing Crimson-Red Thermal Slots on the Upper Back!
        add_glowing_inlay_strip(
            bm, V(0.19 * s, -0.22, 1.96), V(0.21 * s, 0.10, 2.86),
            Vector((0.20 * s, -0.92, 0.34)), width=0.078 * sm, height=0.034 * sm, glow_mat=MAT_GLOW_RED_EYE
        )

        # Twin Tall Dorsal Exhaust Chimneys jutting up and back behind the shoulders!
        v_base = V(0.42 * s, 0.18, 2.84)
        v_dir = Vector((0.32 * s, -0.58, 0.75)).normalized()
        v_top = v_base + v_dir * (0.86 * sm)
        add_lofted_form(bm, [v_base, v_base.lerp(v_top, 0.68), v_top],
                        [(0.16 * sm, 0.16 * sm), (0.20 * sm, 0.20 * sm), (0.17 * sm, 0.17 * sm)],
                        mat_idx=MAT_STEEL, sides=7, cap_start=False, cap_end=False, smooth=False)
        add_gear_servo_drum(bm, v_top, v_dir, radius=0.165 * sm, width=0.07 * sm,
                            mat_main=MAT_DARK_ARMOR, glow_mat=MAT_GLOW_RED_EYE, teeth=0)

    if TARGET_RIG == "StalkerHound":
        exp_v = V(0.0, -EXPLODED_ARMOR_OFFSET * 0.7, EXPLODED_ARMOR_OFFSET * 0.5)
        nu, nv = 5, 5
        d_grid = []
        for i in range(nu):
            u = i / (nu - 1)
            yc = -0.36 + (u ** 1.2) * 0.58 - 0.16 * math.sin(math.pi * u)
            zc = 1.62 + u * 1.62
            row = []
            for j in range(nv):
                v = (j / (nv - 1)) * 2.0 - 1.0
                w = 0.68 + 0.16 * math.sin(math.pi * u)
                row.append(V(v * w, yc + (v * v) * 0.24, zc) + exp_v)
            d_grid.append(row)
        add_curved_armor_plate(bm, d_grid, Vector((0, -0.92, 0.38)), thickness=0.076 * sm,
                               carbon_inset_rect=(1, 3, 1, 3), solid_back=True)

    part_name = "Comp_ReactorCore" if TARGET_RIG == "ArmoredBehemoth" else "Comp_SpineCore"
    return finalize_part_object(part_name, bm, col, mats, out_list)


def build_back_plate_behemoth_only(col, mats, out_list):
    """Comp_BackPlate (khusus mode 25-part ArmoredBehemoth): Karapaks Punggung Atas Bipedal."""
    bm = bmesh.new()
    sm = S()
    exp_v = V(0.0, -EXPLODED_ARMOR_OFFSET * 0.85, EXPLODED_ARMOR_OFFSET * 0.55)

    nu, nv = 6, 6
    d_grid = []
    for i in range(nu):
        u = i / (nu - 1)
        yc = -0.44 + (u ** 1.2) * 0.68 - 0.18 * math.sin(math.pi * u)
        zc = 1.56 + u * 1.74
        row = []
        for j in range(nv):
            v = (j / (nv - 1)) * 2.0 - 1.0
            w = 0.88 + 0.18 * math.sin(math.pi * u)
            row.append(V(v * w, yc + (v * v) * 0.28, zc) + exp_v)
        d_grid.append(row)

    add_curved_armor_plate(bm, d_grid, Vector((0, -0.92, 0.38)), thickness=0.095 * sm,
                           carbon_inset_rect=(1, 4, 1, 4), scars=((0.2, 0.2, 0.8, 0.8, 0.8),), solid_back=True)
    return finalize_part_object("Comp_BackPlate", bm, col, mats, out_list)


def build_side_armor_plate(col, mats, out_list, is_right=False):
    """
    Comp_Left/RightArmorPlate â€” Kubah Perisai Bahu Baja Karat Olive-Drab pada Bahu Tinggi Bipedal!
    """
    bm = bmesh.new()
    sm = S()
    s = 1.0 if is_right else -1.0
    sh_pt = JOINTS["FR"]["Hip"] if is_right else JOINTS["FL"]["Hip"]
    exp_vec = V(s * EXPLODED_ARMOR_OFFSET * 0.85, 0.0, EXPLODED_ARMOR_OFFSET * 0.45)

    nu, nv = CFG['armor_u'], CFG['armor_v']
    grid = []
    for i in range(nu):
        u = i / (nu - 1)
        y = (sh_pt.y / sm) - 0.62 + u * 1.24
        dome = math.sin(math.pi * u)
        row = []
        for j in range(nv):
            v = j / (nv - 1)
            ang = 0.22 + v * 1.36  # Wraps from upper trapezius down over the outer shoulder joint!
            rx = 0.56 + 0.22 * dome
            rz = 0.68 + 0.18 * dome
            px = (sh_pt.x / sm) + s * (-0.18 + rx * math.sin(ang))
            pz = (sh_pt.z / sm) - 0.14 + rz * math.cos(ang)
            row.append(V(px, y, pz) + exp_vec)
        grid.append(row)

    scars = ((0.16, 0.20, 0.82, 0.80, 0.82),) if is_right else ((0.22, 0.78, 0.82, 0.22, 0.80),)
    add_curved_armor_plate(
        bm, grid, Vector((s, 0.0, 0.48)), thickness=0.088 * sm,
        seam_rows=(nu // 2,), carbon_inset_rect=(1, nu - 2, 1, nv - 2),
        scars=scars, solid_back=True
    )

    # Secondary Lower Pauldron Rim Tier
    p_grid = []
    for i in range(4):
        u = i / 3.0
        y = (sh_pt.y / sm) - 0.44 + u * 0.90
        row = []
        for j in range(4):
            v = j / 3.0
            ang = 0.65 + v * 0.92
            px = (sh_pt.x / sm) + s * (-0.08 + 0.72 * math.sin(ang))
            pz = (sh_pt.z / sm) - 0.22 + 0.72 * math.cos(ang)
            row.append(V(px, y, pz) + exp_vec * 1.15)
        p_grid.append(row)
    add_curved_armor_plate(bm, p_grid, Vector((s, 0.05, 0.35)), thickness=0.072 * sm, seam_rows=(2,), solid_back=True)

    if TARGET_RIG == "ArmoredBehemoth":
        name = "Comp_FrontRightPlate" if is_right else "Comp_FrontLeftPlate"
    else:
        name = "Comp_RightArmorPlate" if is_right else "Comp_LeftArmorPlate"
    return finalize_part_object(name, bm, col, mats, out_list)


def build_acid_sac(col, mats, out_list):
    """
    Comp_AcidSac â€” Twin Radioactive-Green Corrupted Bio-Spheres menonjol di Punggung Bawah Bipedal!
    """
    bm = bmesh.new()
    sm = S()
    out_dir = Vector((0.0, -0.94, 0.34)).normalized()

    # Ruptured Steel & Necrotic Flesh Crater Rim on the Lower Back
    rim_pts = [V(0.0, -0.18, 1.18), V(0.0, -0.26, 0.62), V(0.0, -0.30, 0.06)]
    add_lofted_form(bm, rim_pts, [(0.46 * sm, 0.16 * sm), (0.78 * sm, 0.24 * sm), (0.42 * sm, 0.14 * sm)],
                    mat_idx=MAT_STEEL, sides=8, squareness=0.52, end_mat_idx=MAT_DARK_GORE, smooth=False)

    # Twin Side-by-Side Pulsing Green Bio-Spheres bulging out of the lower spine!
    for s in (-1.0, 1.0):
        add_bio_dome_lobe(
            bm, V(0.36 * s, -0.48, 0.64),
            rx=0.42 * sm, ry=0.48 * sm, rz=0.46 * sm, up_dir=out_dir,
            rings_n=5, segs=CFG['sac_sides'], mat_idx=MAT_GLOW_GREEN, boil_amp=0.10
        )

    add_bio_dome_lobe(
        bm, V(0.0, -0.56, 0.72),
        rx=0.44 * sm, ry=0.48 * sm, rz=0.44 * sm, up_dir=out_dir,
        rings_n=4, segs=CFG['sac_sides'], mat_idx=MAT_GLOW_GREEN, boil_amp=0.08
    )

    # Dark Gunmetal Containment Straps cinching the green domes
    for z_st in (0.38, 0.90):
        strap_pts = [
            V(-0.72, -0.18, z_st), V(-0.56, -0.78, z_st + 0.08),
            V( 0.00, -0.98, z_st + 0.12),
            V( 0.56, -0.78, z_st + 0.08), V( 0.72, -0.18, z_st),
        ]
        add_lofted_form(bm, strap_pts, [(0.052 * sm, 0.030 * sm)] * 5,
                        mat_idx=MAT_DARK_ARMOR, sides=4, squareness=0.72, cap_start=False, cap_end=False, smooth=False)

    return finalize_part_object("Comp_AcidSac", bm, col, mats, out_list)


def build_abomination_tail(col, mats, out_list):
    """Tail â€” Ekor Serat Kabel Terurai (Multiple Wire Splines) menjuntai di belakang panggul bipedal!"""
    bm = bmesh.new()
    sm = S()
    base = JOINTS["TailJoint"]

    add_gear_servo_drum(bm, base, Vector((0.0, -0.75, -0.66)), radius=0.24 * sm, width=0.22 * sm,
                        mat_main=MAT_STEEL, glow_mat=MAT_DARK_ARMOR)

    stub_end = base + V(0.0, -0.44, -0.48)
    add_lofted_form(bm, [base, stub_end], [(0.19 * sm, 0.19 * sm), (0.14 * sm, 0.14 * sm)],
                    mat_idx=MAT_DARK_ARMOR, sides=7, rib_amp=0.14, rib_freq=6.0, smooth=False)

    n_splines = CFG['splines']
    for w_i in range(n_splines):
        ang = (2.0 * math.pi * w_i) / n_splines + 0.25
        ca, sa = math.cos(ang), math.sin(ang)
        reach = (1.55 + (w_i % 3) * 0.28) * sm
        spread = (0.28 + (w_i % 3) * 0.12) * sm
        ctrl = [
            stub_end,
            stub_end + Vector((ca * spread * 0.38, -reach * 0.34, -reach * 0.42 + sa * spread * 0.20)),
            stub_end + Vector((ca * spread * 0.88, -reach * 0.72, -reach * 0.82 + sa * spread * 0.40)),
            stub_end + Vector((ca * spread * 1.15, -reach * 1.05, -reach * 0.96 + sa * spread * 0.30)),
        ]
        pts = catmull_rom_chain(ctrl, subdivisions=2)
        rw = (0.036 if w_i % 2 == 0 else 0.026) * sm
        rads = [(max(0.004 * sm, rw * ((1.0 - idx / (len(pts) - 1)) ** 0.72)),
                 max(0.004 * sm, rw * ((1.0 - idx / (len(pts) - 1)) ** 0.72))) for idx in range(len(pts))]
        m_sp = MAT_FLESH if (w_i % 4 == 0) else MAT_CABLE
        add_lofted_form(bm, pts, rads, mat_idx=m_sp, sides=4,
                        cap_start=False, taper_to_tip=True, smooth=True)

        if w_i % 3 == 0:
            tip_d = (pts[-1] - pts[-2]).normalized()
            add_lofted_form(bm, [pts[-1], pts[-1] + tip_d * (0.14 * sm)],
                            [(rw * 0.9, rw * 0.9), (0.002 * sm, 0.002 * sm)],
                            mat_idx=MAT_GLOW_GREEN, sides=4, cap_start=False, taper_to_tip=True, smooth=True)

    return finalize_part_object("Tail", bm, col, mats, out_list)


def build_long_wendigo_upper_arm(col, mats, out_list, arm_key):
    """
    FL_UpperLeg / FR_UpperLeg â€” LENGAN ATAS WENDIGO SUPER PANJANG (2.57 Studs!):
    - Tulang Humerus Carbon-Fiber terekspos, otot merah terkelupas memanjang kurus,
      pelat besi lengan berkarat, piston hidrolik, & duri tulang siku tajam!
    """
    bm = bmesh.new()
    sm = S()
    sh, elb = JOINTS[arm_key]["Hip"], JOINTS[arm_key]["Knee"]
    s = 1.0 if sh.x > 0 else -1.0

    # Long Exposed Carbon-Fiber Humerus Bone Shaft
    add_crisp_box(bm, (sh + elb) * 0.5, elb - sh, Vector((1, 0, 0)),
                  0.17 * sm, (elb - sh).length * 0.94, 0.17 * sm, MAT_CARBON)

    # Long, Gaunt, Stretched Bicep / Tricep / Deltoid Wendigo Sinew Bundles
    add_muscle_bundle(bm, sh, elb, V( 0.09 * s,  0.16, 0.04), 0.23 * sm, 0.26 * sm)
    add_muscle_bundle(bm, sh, elb, V( 0.12 * s, -0.16, 0.02), 0.20 * sm, 0.23 * sm)
    add_muscle_bundle(bm, sh, elb, V(-0.08 * s,  0.04, 0.02), 0.16 * sm, 0.18 * sm, mat_idx=MAT_DARK_GORE)

    # Scarred Outer Steel Humerus Splint Armor
    nu, nv = 5, 4
    grid = []
    for i in range(nu):
        u = i / (nu - 1)
        c = sh.lerp(elb, 0.10 + u * 0.78)
        bulge = 1.0 + 0.16 * math.sin(math.pi * u)
        row = []
        for j in range(nv):
            ang = ((j / (nv - 1)) * 2.0 - 1.0) * 0.82
            row.append(c + Vector((s * 0.26 * sm * bulge * math.cos(ang),
                                   0.28 * sm * bulge * math.sin(ang), 0.0)))
        grid.append(row)
    add_curved_armor_plate(bm, grid, Vector((s, 0.10, 0.05)), thickness=0.050 * sm,
                           seam_rows=(2,), scars=((0.15, 0.20, 0.85, 0.80, 0.75),), solid_back=False)

    add_gear_servo_drum(bm, sh, Vector((s, 0.0, 0.0)), radius=0.25 * sm, width=0.26 * sm,
                        mat_main=MAT_STEEL, glow_mat=MAT_DARK_ARMOR)
    add_hydraulic_piston(bm, sh + V(0.18 * s, -0.18, -0.14), elb + V(0.16 * s, -0.16, 0.18),
                         radius=0.045 * sm, with_spring=True)

    # Wicked Jagged Bone Olecranon Elbow Spur jutting backward!
    add_razor_spike(bm, elb + V(0.04 * s, -0.14, 0.04), Vector((0.18 * s, -0.88, -0.42)),
                    Vector((0.0, -0.5, 0.85)), length=0.42 * sm, rx_base=0.062 * sm, rz_base=0.082 * sm,
                    mat_idx=MAT_BONE, segs=3)

    return finalize_part_object(f"{arm_key}_UpperLeg", bm, col, mats, out_list)


def build_long_wendigo_forearm(col, mats, out_list, arm_key):
    """
    FL_LowerLeg / FR_LowerLeg â€” LENGAN BAWAH WENDIGO SUPER PANJANG (2.84 Studs!):
    - Sepasang tulang Radius & Ulna Carbon-Fiber terekspos panjang, otot lengan bawah berurat,
      piston hidrolik eksternal, kabel melilit, & bracer baja berkarat!
    """
    bm = bmesh.new()
    sm = S()
    elb, wrs = JOINTS[arm_key]["Knee"], JOINTS[arm_key]["Ankle"]
    s = 1.0 if elb.x > 0 else -1.0
    f_dir = (wrs - elb).normalized()
    u_ortho, v_ortho = safe_ortho(f_dir)

    add_gear_servo_drum(bm, elb, Vector((s, 0.0, 0.0)), radius=0.19 * sm, width=0.24 * sm,
                        mat_main=MAT_STEEL, glow_mat=MAT_DARK_ARMOR, teeth=0)

    # Twin Long Exposed Radius & Ulna Carbon-Fiber Forearm Bones!
    for off_mul in (-0.075, 0.075):
        p0 = elb + v_ortho * (off_mul * sm)
        p1 = wrs + v_ortho * (off_mul * 0.82 * sm)
        add_crisp_box(bm, (p0 + p1) * 0.5, p1 - p0, u_ortho,
                      0.095 * sm, (p1 - p0).length * 0.95, 0.095 * sm, MAT_CARBON)

    # Stretched Forearm Flexor Tendons & Sinew
    add_muscle_bundle(bm, elb, wrs, V(-0.04 * s, -0.10, 0.04), 0.145 * sm, 0.165 * sm)
    add_muscle_bundle(bm, elb, wrs, V( 0.06 * s,  0.08, 0.02), 0.115 * sm, 0.130 * sm, mat_idx=MAT_DARK_GORE)

    # External Forearm Hydraulic Piston + Hanging Cable Conduit
    add_hydraulic_piston(bm, elb + V(0.14 * s, -0.16, -0.10), wrs + V(0.12 * s, -0.14, 0.16),
                         radius=0.042 * sm, with_spring=True)
    add_cable_or_conduit(bm, [
        elb + V(0.06 * s, -0.18, -0.05),
        elb.lerp(wrs, 0.48) + V(0.16 * s, -0.26, -0.04),
        wrs + V(0.05 * s, -0.14, 0.06),
    ], radius=0.032 * sm, mat_idx=MAT_CABLE, ribs=True, collar_mat=MAT_STEEL)

    # Elongated Weathered-Steel Forearm Vambrace Splint
    nu, nv = 5, 4
    grid = []
    for i in range(nu):
        u = i / (nu - 1)
        c = elb.lerp(wrs, 0.10 + u * 0.82)
        tp = 1.0 - 0.24 * u
        row = []
        for j in range(nv):
            ang = ((j / (nv - 1)) * 2.0 - 1.0) * 0.82
            row.append(c + u_ortho * (s * 0.175 * sm * tp * math.cos(ang)) + v_ortho * (0.185 * sm * tp * math.sin(ang)))
        grid.append(row)
    add_curved_armor_plate(bm, grid, Vector((s, 0.25, 0.1)), thickness=0.045 * sm, seam_rows=(2,), solid_back=False)

    return finalize_part_object(f"{arm_key}_LowerLeg", bm, col, mats, out_list)


def build_long_wendigo_claw_hand(col, mats, out_list, arm_key):
    """
    FL_Foot / FR_Foot â€” TANGAN CAKAR WENDIGO RAKSASA 5-JARI MENGGANTUNG (1.56 Studs Panjang!):
    - Menggantung dari pergelangan tangan (Z = -2.32) sampai Z = -3.88 (setinggi betis bawah!),
      dengan telapak metacarpal kurus berurat, 4 jari laba-laba panjang + 1 ibu jari taring dalam,
      masing-masing berujung cakar tulang melengkung tajam 0.62 stud!
    """
    bm = bmesh.new()
    sm = S()
    wrs = JOINTS[arm_key]["Ankle"]
    s = 1.0 if wrs.x > 0 else -1.0

    add_gear_servo_drum(bm, wrs, Vector((s, 0.0, 0.0)), radius=0.145 * sm, width=0.20 * sm,
                        mat_main=MAT_STEEL, glow_mat=MAT_DARK_ARMOR, teeth=0)

    # Elongated Gaunt Metacarpal Hand Palm hanging downward & slightly forward
    palm_end = wrs + V(0.02 * s, 0.18, -0.44)
    add_lofted_form(bm, [wrs, palm_end], [(0.13 * sm, 0.10 * sm), (0.24 * sm, 0.09 * sm)],
                    mat_idx=MAT_DARK_ARMOR, sides=6, squareness=0.55, smooth=False)
    add_crisp_box(bm, (wrs + palm_end) * 0.5 + V(0.04 * s, 0.05, 0.0), palm_end - wrs, Vector((s, 0.3, 0)),
                  0.07 * sm, (palm_end - wrs).length * 0.88, 0.26 * sm, MAT_STEEL)

    # 4 Extra-Long Multi-Jointed Wendigo Rake Fingers curving inward in a menacing grasping pose!
    finger_specs = [
        # (x_local, y_fwd, len_mul)
        (-0.19, 0.16, 0.90),
        (-0.06, 0.24, 1.06),
        ( 0.07, 0.24, 1.04),
        ( 0.20, 0.14, 0.86),
    ]
    for fx, fy, l_mul in finger_specs:
        k0 = palm_end + V(fx * 0.72, fy * 0.22, 0.02)
        k1 = palm_end + V(fx * 1.05 + 0.06 * s, fy * 0.82, -0.34 * l_mul)
        k2 = palm_end + V(fx * 0.95 + 0.02 * s, fy * 0.98, -0.66 * l_mul)

        add_lofted_form(
            bm, [k0, k1, k2],
            [(0.050 * sm, 0.046 * sm), (0.046 * sm, 0.044 * sm), (0.038 * sm, 0.036 * sm)],
            mat_idx=MAT_BONE, sides=4, squareness=0.42,
            seg_materials=[MAT_DARK_ARMOR, MAT_BONE], cap_start=False, smooth=False
        )
        # Wickedly Long Curved Wendigo Scythe Talon (curling inward & back toward prey!)
        add_razor_spike(
            bm, k2,
            Vector((-0.14 * s + fx * 0.25, 0.22, -0.96)),
            Vector((-0.45 * s, -0.55, -0.50)),
            length=0.60 * l_mul * sm, rx_base=0.042 * sm, rz_base=0.058 * sm,
            mat_idx=MAT_BONE, segs=4
        )

    # 5th Digit: Wicked Inner Opposable Wendigo Thumb-Claw!
    th_0 = wrs.lerp(palm_end, 0.55) + V(-0.18 * s, 0.14, -0.04)
    th_1 = th_0 + V(-0.16 * s, 0.24, -0.30)
    add_lofted_form(bm, [th_0, th_1], [(0.052 * sm, 0.048 * sm), (0.040 * sm, 0.038 * sm)],
                    mat_idx=MAT_BONE, sides=4, cap_start=False, smooth=False)
    add_razor_spike(bm, th_1, Vector((-0.20 * s, 0.36, -0.90)), Vector((0.55 * s, -0.35, -0.50)),
                    length=0.46 * sm, rx_base=0.040 * sm, rz_base=0.054 * sm, mat_idx=MAT_BONE, segs=4)

    return finalize_part_object(f"{arm_key}_Foot", bm, col, mats, out_list)


def build_long_bipedal_thigh(col, mats, out_list, leg_key):
    """
    RL_UpperLeg / RR_UpperLeg â€” PAHA BIPEDAL PANJANG & BEROTOT KURUS (2.36 Studs!):
    """
    bm = bmesh.new()
    sm = S()
    hip, knee = JOINTS[leg_key]["Hip"], JOINTS[leg_key]["Knee"]
    s = 1.0 if hip.x > 0 else -1.0

    add_crisp_box(bm, (hip + knee) * 0.5, knee - hip, Vector((1, 0, 0)),
                  0.21 * sm, (knee - hip).length * 0.92, 0.21 * sm, MAT_CARBON)

    add_muscle_bundle(bm, hip, knee, V( 0.10 * s,  0.22, 0.08), 0.31 * sm, 0.37 * sm)
    add_muscle_bundle(bm, hip, knee, V( 0.14 * s, -0.22, 0.02), 0.27 * sm, 0.32 * sm)
    add_muscle_bundle(bm, hip, knee, V(-0.10 * s,  0.04, 0.02), 0.22 * sm, 0.26 * sm, mat_idx=MAT_DARK_GORE)
    add_muscle_bundle(bm, hip + V(0, -0.18, 0.08), knee + V(0, -0.10, 0.14),
                      V(0.16 * s, -0.24, 0.04), 0.23 * sm, 0.28 * sm)

    nu, nv = 5, 4
    grid = []
    for i in range(nu):
        u = i / (nu - 1)
        c = hip.lerp(knee, 0.08 + u * 0.82)
        bulge = 1.0 + 0.20 * math.sin(math.pi * u)
        row = []
        for j in range(nv):
            ang = ((j / (nv - 1)) * 2.0 - 1.0) * 0.86
            row.append(c + Vector((s * 0.34 * sm * bulge * math.cos(ang),
                                   0.36 * sm * bulge * math.sin(ang), 0.0)))
        grid.append(row)
    add_curved_armor_plate(bm, grid, Vector((s, 0.20, 0.1)), thickness=0.056 * sm,
                           seam_rows=(2,), scars=((0.15, 0.20, 0.85, 0.80, 0.75),), solid_back=False)

    add_gear_servo_drum(bm, hip, Vector((s, 0.0, 0.0)), radius=0.26 * sm, width=0.26 * sm,
                        mat_main=MAT_STEEL, glow_mat=MAT_DARK_ARMOR)
    add_hydraulic_piston(bm, hip + V(0.18 * s, 0.22, -0.12), knee + V(0.16 * s, 0.18, 0.14),
                         radius=0.048 * sm, with_spring=True)

    return finalize_part_object(f"{leg_key}_UpperLeg", bm, col, mats, out_list)


def build_long_bipedal_shin(col, mats, out_list, leg_key):
    """
    RL_LowerLeg / RR_LowerLeg â€” BETIS PANJANG DIGITIGRADE REVERSE-JOINTED (2.17 Studs!):
    """
    bm = bmesh.new()
    sm = S()
    knee, ankle = JOINTS[leg_key]["Knee"], JOINTS[leg_key]["Ankle"]
    s = 1.0 if knee.x > 0 else -1.0

    add_gear_servo_drum(bm, knee, Vector((s, 0.0, 0.0)), radius=0.20 * sm, width=0.24 * sm,
                        mat_main=MAT_STEEL, glow_mat=MAT_DARK_ARMOR, teeth=0)

    # Pointed Bone/Steel Knee-Cap Spur jutting forward at the bipedal knee!
    add_razor_spike(bm, knee + V(0.0, 0.16, 0.02), Vector((0.0, 0.94, 0.34)), Vector((0.0, 0.5, 0.85)),
                    length=0.34 * sm, rx_base=0.082 * sm, rz_base=0.095 * sm, mat_idx=MAT_STEEL, segs=3, sides=4)

    for y_off in (-0.07, 0.08):
        p0 = knee + V(0.0, y_off, 0.0)
        p1 = ankle + V(0.0, y_off * 0.82, 0.0)
        add_crisp_box(bm, (p0 + p1) * 0.5, p1 - p0, Vector((1, 0, 0)),
                      0.115 * sm, (p1 - p0).length * 0.94, 0.105 * sm, MAT_CARBON)

    add_muscle_bundle(bm, knee, ankle, V(-0.04 * s, 0.06, 0.04), 0.15 * sm, 0.17 * sm)

    # Rear Clevis Anchors for Comp_Left/RightLegTendon + External Hydraulic Piston
    knee_clevis = knee + V(0.0, -0.36, -0.06)
    heel_clevis = ankle + V(0.0, -0.38,  0.08)
    add_crisp_box(bm, (knee + knee_clevis) * 0.5, knee_clevis - knee, Vector((0, 0, 1)),
                  0.15 * sm, (knee_clevis - knee).length, 0.11 * sm, MAT_DARK_ARMOR)
    add_crisp_box(bm, (ankle + heel_clevis) * 0.5, heel_clevis - ankle, Vector((0, 0, 1)),
                  0.15 * sm, (heel_clevis - ankle).length, 0.11 * sm, MAT_DARK_ARMOR)

    add_hydraulic_piston(bm, knee + V(0.17 * s, -0.14, -0.08), ankle + V(0.16 * s, -0.12, 0.10),
                         radius=0.045 * sm, with_spring=True)

    nu, nv = 5, 4
    grid = []
    for i in range(nu):
        u = i / (nu - 1)
        c = knee.lerp(ankle, 0.08 + u * 0.84)
        tp = 1.0 - 0.22 * u
        row = []
        for j in range(nv):
            ang = ((j / (nv - 1)) * 2.0 - 1.0) * 0.84
            row.append(c + Vector((s * 0.18 * sm * tp * math.sin(ang + 0.5 * s),
                                   0.20 * sm * tp * math.cos(ang), 0.0)))
        grid.append(row)
    add_curved_armor_plate(bm, grid, Vector((0.3 * s, 1.0, 0.0)), thickness=0.048 * sm, seam_rows=(2,), solid_back=False)

    return finalize_part_object(f"{leg_key}_LowerLeg", bm, col, mats, out_list)


def build_hind_leg_tendon(col, mats, out_list, is_right=False):
    """Comp_LeftLegTendon / Comp_RightLegTendon â€” Tendon Hijau Radioaktif di Belakang Betis Bipedal!"""
    bm = bmesh.new()
    sm = S()
    leg_key = "RR" if is_right else "RL"
    knee, ankle = JOINTS[leg_key]["Knee"], JOINTS[leg_key]["Ankle"]

    p_top = knee + V(0.0, -0.40, -0.06)
    p_bot = ankle + V(0.0, -0.42,  0.08)
    t_dir = (p_bot - p_top).normalized()

    add_crisp_box(bm, p_top + t_dir * (0.06 * sm), t_dir, Vector((0, -1, 0)), 0.25 * sm, 0.12 * sm, 0.18 * sm, MAT_DARK_ARMOR)
    add_crisp_box(bm, p_bot - t_dir * (0.06 * sm), t_dir, Vector((0, -1, 0)), 0.23 * sm, 0.12 * sm, 0.16 * sm, MAT_DARK_ARMOR)

    core_pts = [p_top.lerp(p_bot, k / 6.0) for k in range(7)]
    core_rads = [((0.075 * sm, 0.085 * sm) if k in (0, 6) else ((0.105 * sm, 0.118 * sm) if k % 2 == 1 else (0.082 * sm, 0.092 * sm)))
                 for k in range(7)]
    add_lofted_form(bm, core_pts, core_rads, mat_idx=MAT_GLOW_GREEN, sides=6,
                    cap_start=False, cap_end=False, smooth=True)

    for x_off in (-0.11, 0.11):
        add_muscle_bundle(
            bm,
            p_top + V(x_off * 0.85, 0.02, -0.04),
            p_bot + V(x_off * 0.75, 0.02,  0.04),
            V(x_off * 0.32, -0.08, 0.0),
            rx_mid=0.050 * sm, rz_mid=0.060 * sm, mat_idx=MAT_GLOW_GREEN
        )

    add_crisp_box(bm, (p_top + p_bot) * 0.5, t_dir, Vector((0, -1, 0)), 0.26 * sm, 0.08 * sm, 0.18 * sm, MAT_CARBON)

    name = "Comp_RightLegTendon" if is_right else "Comp_LeftLegTendon"
    return finalize_part_object(name, bm, col, mats, out_list)


def build_bipedal_wendigo_foot(col, mats, out_list, leg_key):
    """
    RL_Foot / RR_Foot â€” KAKI PENOPANG BIPEDAL DIGITIGRADE + 4 CAKAR PANJANG & TAJI TUMIT:
    - Turun dari engsel Hock tinggi (Z = -3.92, Y = -0.38) ke bantalan tapak kaki kokoh di tanah
      (GroundZ = -4.62) dengan cakar depan panjang + taji tumit belakang agar seimbang berdiri 2 kaki!
    """
    bm = bmesh.new()
    sm = S()
    ankle = JOINTS[leg_key]["Ankle"]
    s = 1.0 if ankle.x > 0 else -1.0
    ground_z = JOINTS["GroundZ"]

    add_gear_servo_drum(bm, ankle, Vector((s, 0.0, 0.0)), radius=0.16 * sm, width=0.22 * sm,
                        mat_main=MAT_STEEL, glow_mat=MAT_DARK_ARMOR, teeth=0)

    # Long Digitigrade Metatarsal Bridge descending from Hock (-3.92) down-forward to Plantar Ball (-4.46)
    ball_y = ankle.y + 0.62 * sm
    ball_center = Vector((ankle.x, ball_y, ground_z + 0.16 * sm))
    add_lofted_form(bm, [ankle, ball_center], [(0.16 * sm, 0.14 * sm), (0.26 * sm, 0.12 * sm)],
                    mat_idx=MAT_STEEL, sides=6, squareness=0.60, smooth=False)

    # Broad Carbon-Fiber Bipedal Sole Pad + Long Rear Stabilizing Heel Spur Talon!
    add_crisp_box(bm, Vector((ankle.x, ball_y - 0.12 * sm, ground_z + 0.055 * sm)),
                  Vector((0, 1, 0)), Vector((0, 0, 1)), 0.44 * sm, 0.56 * sm, 0.09 * sm, MAT_CARBON)
    heel_base = Vector((ankle.x, ball_y - 0.36 * sm, ground_z + 0.12 * sm))
    add_razor_spike(bm, heel_base, Vector((0.0, -0.94, -0.28)), Vector((0.0, -0.3, -0.6)),
                    length=0.44 * sm, rx_base=0.058 * sm, rz_base=0.072 * sm, mat_idx=MAT_BONE, segs=3)

    # 4 Long Splayed Bipedal Wendigo Foot Toes + Curved Ground-Gripping Razor Talons!
    spread_x = [-0.28, -0.095, 0.095, 0.28]
    reach_y  = [ 0.44,  0.58,  0.58,  0.44]
    for tx, ty in zip(spread_x, reach_y):
        dx, dy = tx * sm, ty * sm
        k_base = ball_center + Vector((dx * 0.68, 0.08 * sm, -0.01 * sm))
        k_arch = Vector((ankle.x + dx * 0.90, ball_y + dy * 0.56, ground_z + 0.19 * sm))
        k_tip  = Vector((ankle.x + dx,        ball_y + dy,        ground_z + 0.085 * sm))

        add_lofted_form(bm, [k_base, k_arch, k_tip],
                        [(0.056 * sm, 0.052 * sm), (0.060 * sm, 0.054 * sm), (0.046 * sm, 0.042 * sm)],
                        mat_idx=MAT_BONE, sides=4, squareness=0.45,
                        seg_materials=[MAT_DARK_ARMOR, MAT_BONE], cap_start=False, smooth=False)

        add_razor_spike(
            bm, k_tip + Vector((0.0, 0.01 * sm, 0.005 * sm)),
            Vector((tx * 0.18, 0.95, -0.24)),
            Vector((0.0, -0.15, -0.58)),
            length=0.34 * sm, rx_base=0.048 * sm, rz_base=0.064 * sm,
            mat_idx=MAT_BONE, segs=4
        )

    for v in bm.verts:
        if v.co.z < ground_z:
            v.co.z = ground_z

    return finalize_part_object(f"{leg_key}_Foot", bm, col, mats, out_list)


# ==============================================================================
# OPTIONAL CLEAN .GLB EXPORTER + TALL BIPEDAL STUDIO LIGHTING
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


def setup_biohazard_studio():
    st_name = "MHA_Studio_DoNotExport"
    st_col = bpy.data.collections.get(st_name) or bpy.data.collections.new(st_name)
    if st_name not in bpy.context.scene.collection.children:
        bpy.context.scene.collection.children.link(st_col)

    sm = S()
    e_mul = sm * sm
    lights = [
        ("WWB_KeyLight",       'AREA', ( 8.5 * sm,  10.5 * sm, 7.5 * sm), 1350.0 * e_mul, (1.00, 0.96, 0.90), 4.5 * sm),
        ("WWB_ToxicGreenRim",  'AREA', (-8.8 * sm,  -8.5 * sm, 5.5 * sm),  960.0 * e_mul, (0.28, 1.00, 0.22), 4.2 * sm),
        ("WWB_CrimsonFill",    'AREA', ( 7.5 * sm,   8.5 * sm, 0.5 * sm),  540.0 * e_mul, (1.00, 0.24, 0.16), 4.0 * sm),
        ("WWB_MoonBackFill",   'AREA', (-8.5 * sm,   7.5 * sm, 1.5 * sm),  420.0 * e_mul, (0.62, 0.74, 0.88), 5.0 * sm),
    ]
    target = V(0.0, 0.65, 0.55)
    for nm, ltype, pos, energy, color, sz in lights:
        ld = bpy.data.lights.new(nm, type=ltype)
        ld.energy = energy; ld.color = color; ld.size = sz
        lo = bpy.data.objects.new(nm, ld); lo.location = Vector(pos)
        lo.rotation_euler = (target - lo.location).to_track_quat('-Z', 'Y').to_euler()
        st_col.objects.link(lo)

    cam_d = bpy.data.cameras.new("WWB_Camera"); cam_d.lens = 40.0
    cam_o = bpy.data.objects.new("WWB_Camera", cam_d)
    cam_o.location = Vector((-9.8 * sm, 12.8 * sm, 1.25 * sm))
    cam_o.rotation_euler = (V(0.0, 0.65, 0.45) - cam_o.location).to_track_quat('-Z', 'Y').to_euler()
    st_col.objects.link(cam_o)
    scn = bpy.context.scene
    scn.camera = cam_o

    world = scn.world or bpy.data.worlds.new("WWB_World")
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
        bg_cam.inputs[0].default_value = (0.014, 0.016, 0.015, 1.0); bg_cam.inputs[1].default_value = 1.0

        bg_ref = wn.new('ShaderNodeBackground'); bg_ref.location = (180, 120); bg_ref.inputs[1].default_value = 1.65
        tc = wn.new('ShaderNodeTexCoord'); tc.location = (-680, 120)
        sep = wn.new('ShaderNodeSeparateXYZ'); sep.location = (-460, 120)
        m_add = wn.new('ShaderNodeMath'); m_add.operation = 'MULTIPLY_ADD'; m_add.location = (-260, 120)
        m_add.inputs[1].default_value = 0.5; m_add.inputs[2].default_value = 0.5
        cr_env = add_ramp(wn, (-60, 150), [
            (0.00, (0.015, 0.012, 0.010, 1.0)),
            (0.47, (0.013, 0.017, 0.015, 1.0)),
            (0.52, (0.15,  0.19,  0.17,  1.0)),
            (0.76, (0.025, 0.032, 0.028, 1.0)),
            (0.92, (0.35,  0.37,  0.34,  1.0)),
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
    # Blender (+X Right, +Y Forward, +Z Up) -> glTF/Roblox (+X Right, +Y Up, -Z Forward)
    return f"Vector3.new({v_bl.x:.4f}, {v_bl.z:.4f}, {-v_bl.y:.4f})"


# ==============================================================================
# ENTRY POINT + ROBLOX BIPEDAL RIG & JOINT_SPECS AUDITOR
# ==============================================================================
def build_wendigo_walker_bipedal_v6():
    global JOINTS, ASSET_NAME, TARGET_COLLECTION
    JOINTS = RIG_CONFIGS[TARGET_RIG]
    ASSET_NAME = "WendigoWalker"
    TARGET_COLLECTION = f"{TARGET_RIG}_WendigoBipedal"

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

    ut_obj = build_upper_torso(col, mats, created)
    build_lower_torso(col, mats, created)
    build_head(col, mats, created)
    build_optic_visor(col, mats, created)
    if TARGET_RIG == "ArmoredBehemoth":
        build_head_plate_behemoth_only(col, mats, created)
    build_abomination_tail(col, mats, created)

    # FL & FR = EXTRA-LONG WENDIGO ARMS
    for arm_k in ("FL", "FR"):
        build_long_wendigo_upper_arm(col, mats, created, arm_k)
        build_long_wendigo_forearm(col, mats, created, arm_k)
        build_long_wendigo_claw_hand(col, mats, created, arm_k)

    # RL & RR = LONG DIGITIGRADE BIPEDAL LEGS
    for leg_k in ("RL", "RR"):
        build_long_bipedal_thigh(col, mats, created, leg_k)
        build_long_bipedal_shin(col, mats, created, leg_k)
        build_hind_leg_tendon(col, mats, created, is_right=(leg_k == "RR"))
        build_bipedal_wendigo_foot(col, mats, created, leg_k)

    build_spine_or_reactor_core(col, mats, created)
    build_side_armor_plate(col, mats, created, is_right=False)
    build_side_armor_plate(col, mats, created, is_right=True)
    if TARGET_RIG == "ArmoredBehemoth":
        build_back_plate_behemoth_only(col, mats, created)
    build_acid_sac(col, mats, created)

    if SETUP_PRESENTATION:
        setup_biohazard_studio()

    total_verts, total_tris = 0, 0
    max_part_name, max_part_tris = "", 0
    all_z_min, all_z_max = 1e9, -1e9
    print("\n" + "=" * 76)
    print(f" ROBLOX BIPEDAL RIG AUDIT: WENDIGO WALKER V6.0 -> {TARGET_RIG} [{ROBLOX_PRESET}]")
    print("=" * 76)
    for o in created:
        v_cnt = len(o.data.vertices)
        t_cnt = sum(len(p.vertices) - 2 for p in o.data.polygons)
        total_verts += v_cnt; total_tris += t_cnt
        if t_cnt > max_part_tris:
            max_part_tris, max_part_name = t_cnt, o.name
        zs = [v.co.z for v in o.data.vertices]
        all_z_min = min(all_z_min, min(zs))
        all_z_max = max(all_z_max, max(zs))
        print(f"  {o.name:<28} | {v_cnt:>5,} verts | {t_cnt:>5,} tris")

    ut_vs = [v.co for v in ut_obj.data.vertices]
    cx = 0.5 * (min(v.x for v in ut_vs) + max(v.x for v in ut_vs))
    cy = 0.5 * (min(v.y for v in ut_vs) + max(v.y for v in ut_vs))
    cz = 0.5 * (min(v.z for v in ut_vs) + max(v.z for v in ut_vs))

    print("-" * 76)
    print(f"  TOTAL ({len(created)} MeshParts)        | {total_verts:>5,} verts | {total_tris:>5,} tris")
    print(f"  HEAVIEST PART                : {max_part_name} ({max_part_tris:,} tris)")
    print(f"  TOTAL STANDING HEIGHT        : {all_z_max - all_z_min:.2f} studs (Z: {all_z_min:.2f} -> +{all_z_max:.2f})")
    print(f"  UpperTorso Center (Blender)  : ({cx:.4f}, {cy:.4f}, {cz:.4f})")
    print(f"  UpperTorso Center (Roblox)   : {_rbx_vec_str(Vector((cx, cy, cz)))}")
    print(f"  Roblox HipHeight             : {JOINTS['HipHeight']:.2f}")
    print(f"  Waist / Neck / Tail (Roblox) : {_rbx_vec_str(JOINTS['Waist'])} | {_rbx_vec_str(JOINTS['Neck'])} | {_rbx_vec_str(JOINTS['TailJoint'])}")
    print("=" * 76 + "\n")

    if AUTO_EXPORT_CLEAN_GLB:
        try:
            export_clean_mutant_beast_glb(created, ASSET_NAME)
        except Exception as exc:
            print(f"  [GLB Export Skipped/Error] {exc}")

    return created


if __name__ == "__main__":
    build_wendigo_walker_bipedal_v6()

