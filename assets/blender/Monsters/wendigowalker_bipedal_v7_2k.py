import bpy
import bmesh
import math
import os
import random
from mathutils import Vector, Matrix

# ==============================================================================
# PURE BPY GENERATOR: WENDIGO WALKER ABOMINATION V7.0 — ULTRA-DETAIL & 2K PBR
# ==============================================================================
# Upgrade besar dari V6.0:
#   1. GEOMETRI & ANATOMI LEBIH DETAIL (Tetap 23 Part StalkerHound / 25 Part Behemoth):
#      - Tengkorak rusa/elk lebih organik: zygomatic arch tajam, brow ridge, sagittal crest,
#        nasal cleft, coronet/burr tanduk bertekstur + mahkota tanduk 14-cabang dengan
#        palmate webbing berlekuk & taring berlapis + sulur daging/darah di rahang.
#      - Ribcage lebih tajam (hingga 10 pasang rusuk) dengan selaput otot interkostal robek,
#        sternum berbaut hex, tulang belakang mekanis berbuku, dan jambul bulu berlapis.
#      - Tangan super panjang (~7 studs) dengan tulang humerus + radius/ulna terekspos,
#        taji tulang sepanjang lengan bawah, bracer baja berkarat + baut hex + luka cakar,
#        dan cakar 5-jari 3-ruas artikulasi lengkap dengan buku jari & tendon punggung tangan.
#      - Kaki digitigrade dengan pelindung lutut bertaji berbaut, 3-serat tendon radioaktif
#        bercincin penahan, taji tumit ganda, dan cakar kaki berbuku.
#      - Knalpot punggung dengan sangkar heat-shield berventilasi & kubah AcidSac berbisul.
#   2. PRESET POLYCOUNT FLEKSIBEL:
#      - 'ROBLOX_OPTIMAL'  -> ~13.8k tris (Ringan, aman < 20k)
#      - 'ROBLOX_HERO_20K' -> ~18.5k tris (Default: detail maksimal tepat di bawah batas 20k Roblox!)
#      - 'LOOKDEV_ULTRA'   -> ~36k+ tris  (Khusus render Lookdev 1080x1920 / showcase / high-poly)
#   3. SHADER PBR MICRO-DETAIL + AUTO 2K (2048x2048) PBR TEXTURE BAKER:
#      - Menghasilkan 5 peta PBR 2048x2048 siap pakai untuk Blender & Roblox SurfaceAppearance:
#        Color (Albedo + AO, bebas bug metal hitam!), Normal (OpenGL +Y), Roughness,
#        Metalness, dan Emissive.
#      - Opsional otomatis bungkus ke single-material 2K PBR & export clean .GLB!
#
# Tetap 100% kompatibel dengan RIG_SPEC (HipHeight=4.60, UpperTorso Center=(0, 0.50, 2.50))
# dan seluruh script MonsterRigBuilder.luau / BipedAnimLoop.luau / wendigo_lookdev_1080x1920.py!
# ==============================================================================

TARGET_RIG = "StalkerHound"          # Pilihan: "StalkerHound" (23 parts) atau "ArmoredBehemoth" (25 parts)
ASSET_NAME = TARGET_RIG
TARGET_COLLECTION = f"{TARGET_RIG}_WendigoBipedal"
IGNORE_COLLECTIONS = {"MHA_Studio_DoNotExport"}

# Preset Polycount:
#   'ROBLOX_OPTIMAL'  -> ~13.5k - 14.8k tris (Aman jauh di bawah 20k)
#   'ROBLOX_HERO_20K' -> ~17.5k - 19.4k tris (Default: detail tinggi & tetap lolos limit 20k Roblox)
#   'LOOKDEV_ULTRA'   -> ~34k - 42k tris     (Khusus Lookdev Sheet 1080x1920 / High-Poly Showcase)
ROBLOX_PRESET = 'ROBLOX_HERO_20K'

# ==============================================================================
# KONFIGURASI TEXTURE 2K PBR & EXPORT
# ==============================================================================
# 'ATLAS_2K_UNIQUE'    -> Pack semua 23/25 part ke UV Atlas 0..1 non-overlapping khusus 2K PBR Bake
# 'MUTANT_BEAST_TILES' -> Pertahankan sub-tile UV lama (kompatibel atlas MutantBeast lama)
UV_LAYOUT_MODE = 'ATLAS_2K_UNIQUE'

TEXTURE_SIZE = 2048                  # 2048 = 2K PBR (bisa diubah ke 1024 atau 4096)
BAKE_2K_PBR_TEXTURES = True          # True = Otomatis bake 5 map PBR 2K PNG via Cycles setelah model jadi
BAKE_SAMPLES_ALBEDO = 24             # Samples untuk Albedo+AO (24 sudah halus & cepat dengan GPU)
BAKE_SAMPLES_DATA = 8                # Samples untuk Normal / Roughness / Metalness / Emissive
BAKE_MARGIN_PX = 16                  # Padding tepi UV island 2K agar bebas seam saat mipmapping
APPLY_BAKED_2K_TO_VIEWPORT = False   # False = tetap pakai procedural detail di Blender; True = langsung pasang 2K PNG
TRY_GPU_BAKE = True                  # Otomatis aktifkan OPTIX / CUDA / HIP / METAL jika tersedia

AUTO_EXPORT_CLEAN_GLB = False        # Set True untuk otomatis export <ASSET_NAME>_2K.glb (embed 2K PBR)
CUSTOM_OUT_DIR = ""                  # Kosongkan -> otomatis simpan di folder "./WendigoV7_2K_Export/"

BAKE_VERTEX_COLORS = True            # Bake Dirt, Grime & Dried Blood Overlay ke Vertex Color (COLOR_0)
AUTO_SWITCH_VIEWPORT_SHADING = True
EXPLODED_ARMOR_OFFSET = 0.0          # Wajib 0.0 saat export ke game! (Set 0.90 untuk preview Detached Armor)
GREEN_EMISSION_STRENGTH = 16.5
RED_EMISSION_STRENGTH = 19.0
CLEAR_EXISTING_SCENE = True
SETUP_PRESENTATION = True
RANDOM_SEED = 616

# Proporsi Bipedal Towering Wendigo (100% Identik dengan V6.0 & MonsterRigBuilder.luau)
BASE_BIPEDAL_JOINTS = {
    "HipHeight": 4.60,
    "GroundZ": -4.62,
    "UT_BBox": (1.5200, -0.5200, 1.5200, 1.1800, 3.8200),  # Exact UpperTorso Center: (0.0000, 0.5000, 2.5000)
    "Waist": Vector((0.0, 0.18, 1.35)),
    "Neck": Vector((0.0, 1.12, 3.32)),
    "TailJoint": Vector((0.0, -0.52, -0.18)),
    "FL": {
        "Hip":   Vector((-1.42,  0.68,  2.88)),
        "Knee":  Vector((-1.78,  0.28,  0.36)),
        "Ankle": Vector((-1.66,  1.22, -2.32)),
    },
    "FR": {
        "Hip":   Vector(( 1.42,  0.68,  2.88)),
        "Knee":  Vector(( 1.78,  0.28,  0.36)),
        "Ankle": Vector(( 1.66,  1.22, -2.32)),
    },
    "RL": {
        "Hip":   Vector((-0.86, -0.10, -0.05)),
        "Knee":  Vector((-0.96,  0.92, -2.18)),
        "Ankle": Vector((-0.98, -0.38, -3.92)),
    },
    "RR": {
        "Hip":   Vector(( 0.86, -0.10, -0.05)),
        "Knee":  Vector(( 0.96,  0.92, -2.18)),
        "Ankle": Vector(( 0.98, -0.38, -3.92)),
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
    "StalkerHound":    _make_scaled_rig(1.00),
    "ArmoredBehemoth": _make_scaled_rig(1.45),
}

JOINTS = RIG_CONFIGS[TARGET_RIG]

CFG = {
    'ROBLOX_OPTIMAL': {
        'torso_sides': 12, 'musc_segs': 5, 'musc_sides': 5, 'cable_sub': 2, 'cable_sides': 5,
        'servo_sides': 8,  'gear_teeth': 6, 'ribs': 9,  'mane_rows': 14, 'splines': 10,
        'armor_u': 8,  'armor_v': 6, 'antler_sides': 6, 'sac_sides': 12, 'bolts': True,
        'tendrils': 4, 'finger_sides': 5, 'skull_sides': 12
    },
    'ROBLOX_HERO_20K': {
        'torso_sides': 13, 'musc_segs': 5, 'musc_sides': 5, 'cable_sub': 2, 'cable_sides': 5,
        'servo_sides': 8,  'gear_teeth': 6, 'ribs': 9,  'mane_rows': 16, 'splines': 11,
        'armor_u': 9,  'armor_v': 6, 'antler_sides': 7, 'sac_sides': 12, 'bolts': True,
        'tendrils': 6, 'finger_sides': 5, 'skull_sides': 14
    },
    'LOOKDEV_ULTRA': {
        'torso_sides': 20, 'musc_segs': 8, 'musc_sides': 8, 'cable_sub': 3, 'cable_sides': 7,
        'servo_sides': 12, 'gear_teeth': 10,'ribs': 11, 'mane_rows': 26, 'splines': 15,
        'armor_u': 14, 'armor_v': 10,'antler_sides': 10,'sac_sides': 18, 'bolts': True,
        'tendrils': 10,'finger_sides': 7, 'skull_sides': 20
    },
}[ROBLOX_PRESET]

MAT_STEEL        = 0   # Weathered Olive-Grey Steel + Rust, Edge Wear & Blood Splatter
MAT_DARK_ARMOR   = 1   # Forged Heavy Gunmetal Trim, Straps & Hex Bolts
MAT_FLESH        = 2   # Flayed Striated Wet Mutated Flesh & Veins
MAT_DARK_GORE    = 3   # Coagulated Necrotic Hide, Hollow Cavities & Dried Gore
MAT_CARBON       = 4   # Woven Carbon-Fiber Inner Chassis & Exposed Bones
MAT_CABLE        = 5   # Ribbed Exposed Cables & Multiple Wire Splines
MAT_CHROME       = 6   # Oiled Hydraulic Piston Chrome with Micro-Scratches
MAT_BONE         = 7   # Bleached Porous Cervid Wendigo Skull, Antlers, Ribs & Claws
MAT_FUR          = 8   # Tattered Black Synthetic Fur / Fiber Throat & Spine Mane
MAT_GLOW_GREEN   = 9   # Corrupted Radioactive-Green Energy Core / Acid Boils
MAT_GLOW_RED_EYE = 10  # Piercing Crimson-Red Wendigo Eyes & Rear Thermal Spine Slots

MAT_VIEWPORT_PROPS = {
    MAT_STEEL:        ((0.25, 0.24, 0.21, 1.0), 0.86, 0.46),
    MAT_DARK_ARMOR:   ((0.068, 0.072, 0.078, 1.0), 0.90, 0.44),
    MAT_FLESH:        ((0.36, 0.032, 0.024, 1.0), 0.00, 0.42),
    MAT_DARK_GORE:    ((0.082, 0.014, 0.013, 1.0), 0.00, 0.72),
    MAT_CARBON:       ((0.042, 0.045, 0.050, 1.0), 0.36, 0.50),
    MAT_CABLE:        ((0.024, 0.025, 0.028, 1.0), 0.06, 0.78),
    MAT_CHROME:       ((0.72, 0.74, 0.77, 1.0), 0.97, 0.20),
    MAT_BONE:         ((0.66, 0.60, 0.49, 1.0), 0.00, 0.54),
    MAT_FUR:          ((0.020, 0.017, 0.016, 1.0), 0.00, 0.90),
    MAT_GLOW_GREEN:   ((0.24, 1.00, 0.10, 1.0), 0.00, 0.18),
    MAT_GLOW_RED_EYE: ((1.00, 0.09, 0.04, 1.0), 0.00, 0.12),
}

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

def fbm3(x, y, z, octaves=3):
    val, amp, freq = 0.0, 0.5, 1.0
    for _ in range(octaves):
        val += amp * noise3(x * freq, y * freq, z * freq)
        freq *= 2.07; amp *= 0.5
    return val

def ridge3(x, y, z, octaves=2):
    val, amp, freq = 0.0, 0.55, 1.0
    for _ in range(octaves):
        n = 1.0 - abs(noise3(x * freq, y * freq, z * freq))
        val += amp * (n * n)
        freq *= 2.12; amp *= 0.5
    return val


# ==============================================================================
# ULTRA-DETAIL 2K-READY PBR SHADER PALETTE (11 MATERIALS WITH MICRO-SURFACE)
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
    out = nt.nodes.new('ShaderNodeOutputMaterial'); out.location = (860, 0)
    bsdf = nt.nodes.new('ShaderNodeBsdfPrincipled'); bsdf.location = (520, 0)
    nt.links.new(bsdf.outputs['BSDF'], out.inputs['Surface'])
    return mat, nt.nodes, nt.links, bsdf

def build_material_palette():
    mats = []

    # 0. WEATHERED OLIVE-DRAB STEEL + EDGE WEAR + PITTED RUST + DRIED BLOOD
    mat, N, L, bsdf = init_mat("WWB7_WeatheredSteel", MAT_STEEL)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-1250, 0)
    geom = N.new('ShaderNodeNewGeometry'); geom.location = (-1000, 420)
    ao = N.new('ShaderNodeAmbientOcclusion'); ao.location = (-680, 320)
    ao.samples = 12; ao.inputs['Distance'].default_value = 0.55

    # Brushed directional micro-scratches
    mp = N.new('ShaderNodeMapping'); mp.location = (-1020, 140)
    mp.inputs['Scale'].default_value = (1.5, 16.0, 1.5)
    L.new(tc.outputs['Object'], mp.inputs['Vector'])

    n_scr = N.new('ShaderNodeTexNoise'); n_scr.location = (-780, 160)
    n_scr.inputs['Scale'].default_value = 9.5; n_scr.inputs['Detail'].default_value = 14.0
    n_scr.inputs['Roughness'].default_value = 0.80
    L.new(mp.outputs['Vector'], n_scr.inputs['Vector'])

    # Fine metal pitting + rust mottling
    n_pit = N.new('ShaderNodeTexNoise'); n_pit.location = (-780, -30)
    n_pit.inputs['Scale'].default_value = 28.0; n_pit.inputs['Detail'].default_value = 12.0
    n_pit.inputs['Roughness'].default_value = 0.76
    L.new(tc.outputs['Object'], n_pit.inputs['Vector'])

    # Dried blood / heavy rust blotches
    n_blood = N.new('ShaderNodeTexNoise'); n_blood.location = (-780, -230)
    n_blood.inputs['Scale'].default_value = 3.2; n_blood.inputs['Detail'].default_value = 12.0
    n_blood.inputs['Roughness'].default_value = 0.74; n_blood.inputs['Distortion'].default_value = 1.65
    L.new(tc.outputs['Object'], n_blood.inputs['Vector'])

    cr_steel = add_ramp(N, (-480, 180), [
        (0.15, (0.105, 0.115, 0.100, 1.0)),
        (0.52, (0.255, 0.258, 0.220, 1.0)),
        (0.86, (0.470, 0.460, 0.420, 1.0)),
    ])
    L.new(n_scr.outputs['Fac'], cr_steel.inputs['Fac'])

    cr_blood_mask = add_ramp(N, (-480, -200), [(0.47, (0.0, 0.0, 0.0, 1.0)), (0.64, (1.0, 1.0, 1.0, 1.0))])
    L.new(n_blood.outputs['Fac'], cr_blood_mask.inputs['Fac'])

    _, f_r, c1, c2, col_blood = add_mix_rgba(N, L, 'MIX', 0.5, (-190, 100))
    c2.default_value = (0.145, 0.022, 0.010, 1.0)
    L.new(cr_blood_mask.outputs['Color'], f_r); L.new(cr_steel.outputs['Color'], c1)

    # Edge wear metallic highlight
    cr_edge = add_ramp(N, (-680, 460), [(0.525, (0.0, 0.0, 0.0, 1.0)), (0.62, (0.75, 0.75, 0.75, 1.0))])
    L.new(geom.outputs['Pointiness'], cr_edge.inputs['Fac'])
    _, f_ed, ce1, ce2, col_edge = add_mix_rgba(N, L, 'MIX', 0.5, (20, 220))
    ce2.default_value = (0.58, 0.57, 0.54, 1.0)
    L.new(cr_edge.outputs['Color'], f_ed); L.new(col_blood, ce1)

    cr_ao = add_ramp(N, (-380, 320), [(0.20, (0.12, 0.10, 0.08, 1.0)), (0.85, (1.0, 1.0, 1.0, 1.0))])
    L.new(ao.outputs['AO'], cr_ao.inputs['Fac'])
    _, _, ca1, ca2, col_fin = add_mix_rgba(N, L, 'MULTIPLY', 0.90, (240, 180))
    L.new(col_edge, ca1); L.new(cr_ao.outputs['Color'], ca2)
    L.new(col_fin, bsdf.inputs['Base Color'])

    cr_met = add_ramp(N, (-160, -80), [(0.0, (0.94, 0.94, 0.94, 1.0)), (1.0, (0.06, 0.06, 0.06, 1.0))])
    L.new(cr_blood_mask.outputs['Color'], cr_met.inputs['Fac'])
    L.new(cr_met.outputs['Color'], bsdf.inputs['Metallic'])

    _, f_rg, rg1, rg2, rgh_out = add_mix_rgba(N, L, 'MIX', 0.5, (220, -60))
    rg2.default_value = (0.88, 0.88, 0.88, 1.0)
    cr_rgh_base = add_ramp(N, (-160, -250), [(0.18, (0.26, 0.26, 0.26, 1.0)), (0.82, (0.62, 0.62, 0.62, 1.0))])
    L.new(n_scr.outputs['Fac'], cr_rgh_base.inputs['Fac'])
    L.new(cr_blood_mask.outputs['Color'], f_rg); L.new(cr_rgh_base.outputs['Color'], rg1)
    L.new(rgh_out, bsdf.inputs['Roughness'])

    b1 = N.new('ShaderNodeBump'); b1.location = (-20, -380); b1.inputs['Strength'].default_value = 0.26; b1.inputs['Distance'].default_value = 0.015
    b2 = N.new('ShaderNodeBump'); b2.location = (160, -380); b2.inputs['Strength'].default_value = 0.24; b2.inputs['Distance'].default_value = 0.010
    b3 = N.new('ShaderNodeBump'); b3.location = (340, -380); b3.inputs['Strength'].default_value = 0.36; b3.inputs['Distance'].default_value = 0.025
    L.new(n_scr.outputs['Fac'], b1.inputs['Height'])
    L.new(n_pit.outputs['Fac'], b2.inputs['Height']); L.new(b1.outputs['Normal'], b2.inputs['Normal'])
    L.new(n_blood.outputs['Fac'], b3.inputs['Height']); L.new(b2.outputs['Normal'], b3.inputs['Normal'])
    L.new(b3.outputs['Normal'], bsdf.inputs['Normal'])
    mats.append(mat)

    # 1. FORGED GUNMETAL HARDWARE + EDGE SCRAPES
    mat, N, L, bsdf = init_mat("WWB7_DarkGunmetal", MAT_DARK_ARMOR)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-860, 0)
    geom = N.new('ShaderNodeNewGeometry'); geom.location = (-860, 260)
    ao = N.new('ShaderNodeAmbientOcclusion'); ao.location = (-560, 180); ao.inputs['Distance'].default_value = 0.42
    n_cast = N.new('ShaderNodeTexNoise'); n_cast.location = (-560, -20)
    n_cast.inputs['Scale'].default_value = 24.0; n_cast.inputs['Detail'].default_value = 12.0; n_cast.inputs['Roughness'].default_value = 0.78
    L.new(tc.outputs['Object'], n_cast.inputs['Vector'])

    cr_c = add_ramp(N, (-280, 20), [(0.18, (0.030, 0.032, 0.035, 1.0)), (0.85, (0.120, 0.124, 0.130, 1.0))])
    L.new(n_cast.outputs['Fac'], cr_c.inputs['Fac'])

    cr_ed = add_ramp(N, (-560, 320), [(0.53, (0.0, 0.0, 0.0, 1.0)), (0.64, (0.55, 0.55, 0.55, 1.0))])
    L.new(geom.outputs['Pointiness'], cr_ed.inputs['Fac'])
    _, fe, me1, me2, c_ed = add_mix_rgba(N, L, 'MIX', 0.5, (-20, 140))
    me2.default_value = (0.32, 0.33, 0.35, 1.0)
    L.new(cr_ed.outputs['Color'], fe); L.new(cr_c.outputs['Color'], me1)

    _, _, m1, m2, c_out = add_mix_rgba(N, L, 'MULTIPLY', 0.86, (220, 120))
    L.new(c_ed, m1); L.new(ao.outputs['Color'], m2)
    L.new(c_out, bsdf.inputs['Base Color'])

    cr_r = add_ramp(N, (-260, -160), [(0.2, (0.34, 0.34, 0.34, 1.0)), (0.8, (0.72, 0.72, 0.72, 1.0))])
    L.new(n_cast.outputs['Fac'], cr_r.inputs['Fac'])
    L.new(cr_r.outputs['Color'], bsdf.inputs['Roughness'])
    set_sock(bsdf, "Metallic", 0.91)

    bmp = N.new('ShaderNodeBump'); bmp.location = (220, -200); bmp.inputs['Strength'].default_value = 0.30; bmp.inputs['Distance'].default_value = 0.015
    L.new(n_cast.outputs['Fac'], bmp.inputs['Height']); L.new(bmp.outputs['Normal'], bsdf.inputs['Normal'])
    mats.append(mat)

    # 2. FLAYED STRIATED MUTATED FLESH + MICRO-FASCIA & WET GLOSS
    mat, N, L, bsdf = init_mat("WWB7_MutatedFlesh", MAT_FLESH)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-980, 0)
    ao = N.new('ShaderNodeAmbientOcclusion'); ao.location = (-620, 300); ao.inputs['Distance'].default_value = 0.48
    wv = N.new('ShaderNodeTexWave'); wv.location = (-660, 100)
    wv.wave_type = 'BANDS'; wv.inputs['Scale'].default_value = 14.0; wv.inputs['Distortion'].default_value = 7.4; wv.inputs['Detail'].default_value = 11.0
    L.new(tc.outputs['Object'], wv.inputs['Vector'])
    vr = N.new('ShaderNodeTexVoronoi'); vr.location = (-660, -140); vr.inputs['Scale'].default_value = 16.0
    L.new(tc.outputs['Object'], vr.inputs['Vector'])
    n_micro = N.new('ShaderNodeTexNoise'); n_micro.location = (-660, -330)
    n_micro.inputs['Scale'].default_value = 34.0; n_micro.inputs['Detail'].default_value = 10.0
    L.new(tc.outputs['Object'], n_micro.inputs['Vector'])

    _, _, f1, f2, fib_tex = add_mix_rgba(N, L, 'MULTIPLY', 0.45, (-360, 40))
    L.new(wv.outputs['Color'], f1); L.new(vr.outputs['Distance'], f2)

    cr_fl = add_ramp(N, (-110, 90), [
        (0.10, (0.042, 0.003, 0.004, 1.0)),
        (0.44, (0.275, 0.016, 0.014, 1.0)),
        (0.76, (0.500, 0.068, 0.048, 1.0)),
        (0.95, (0.640, 0.250, 0.180, 1.0)),
    ])
    L.new(fib_tex, cr_fl.inputs['Fac'])
    _, _, a1, a2, fl_col = add_mix_rgba(N, L, 'MULTIPLY', 0.90, (200, 150))
    L.new(cr_fl.outputs['Color'], a1); L.new(ao.outputs['Color'], a2)
    L.new(fl_col, bsdf.inputs['Base Color'])

    cr_rgh = add_ramp(N, (-110, -130), [(0.14, (0.20, 0.20, 0.20, 1.0)), (0.86, (0.62, 0.62, 0.62, 1.0))])
    L.new(fib_tex, cr_rgh.inputs['Fac']); L.new(cr_rgh.outputs['Color'], bsdf.inputs['Roughness'])
    set_sock(bsdf, "Metallic", 0.0)
    set_sock(bsdf, ["Specular IOR Level", "Specular"], 0.42)
    set_sock(bsdf, ["Subsurface Weight", "Subsurface"], 0.26)
    set_sock(bsdf, "Subsurface Scale", 0.05)
    set_sock(bsdf, ["Coat Weight", "Clearcoat"], 0.28)
    set_sock(bsdf, ["Coat Roughness", "Clearcoat Roughness"], 0.18)

    b1 = N.new('ShaderNodeBump'); b1.location = (60, -240); b1.inputs['Strength'].default_value = 0.68; b1.inputs['Distance'].default_value = 0.028
    b2 = N.new('ShaderNodeBump'); b2.location = (260, -240); b2.inputs['Strength'].default_value = 0.26; b2.inputs['Distance'].default_value = 0.010
    L.new(fib_tex, b1.inputs['Height'])
    L.new(n_micro.outputs['Fac'], b2.inputs['Height']); L.new(b1.outputs['Normal'], b2.inputs['Normal'])
    L.new(b2.outputs['Normal'], bsdf.inputs['Normal'])
    mats.append(mat)

    # 3. NECROTIC HIDE & HOLLOW SKULL CAVITY GORE
    mat, N, L, bsdf = init_mat("WWB7_DeepGoreHide", MAT_DARK_GORE)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-760, 0)
    vr = N.new('ShaderNodeTexVoronoi'); vr.location = (-500, 60); vr.inputs['Scale'].default_value = 18.0
    ns = N.new('ShaderNodeTexNoise'); ns.location = (-500, -130); ns.inputs['Scale'].default_value = 8.5; ns.inputs['Detail'].default_value = 12.0
    L.new(tc.outputs['Object'], vr.inputs['Vector']); L.new(tc.outputs['Object'], ns.inputs['Vector'])

    _, _, g1, g2, g_mix = add_mix_rgba(N, L, 'MULTIPLY', 0.5, (-250, 20))
    L.new(ns.outputs['Color'], g1); L.new(vr.outputs['Distance'], g2)
    cr_g = add_ramp(N, (-20, 60), [(0.15, (0.016, 0.004, 0.004, 1.0)), (0.85, (0.145, 0.024, 0.018, 1.0))])
    L.new(g_mix, cr_g.inputs['Fac']); L.new(cr_g.outputs['Color'], bsdf.inputs['Base Color'])
    cr_gr = add_ramp(N, (-20, -120), [(0.2, (0.50, 0.50, 0.50, 1.0)), (0.85, (0.88, 0.88, 0.88, 1.0))])
    L.new(g_mix, cr_gr.inputs['Fac']); L.new(cr_gr.outputs['Color'], bsdf.inputs['Roughness'])
    set_sock(bsdf, "Metallic", 0.0); set_sock(bsdf, ["Specular IOR Level", "Specular"], 0.24)

    bmp = N.new('ShaderNodeBump'); bmp.location = (220, -150); bmp.inputs['Strength'].default_value = 0.62; bmp.inputs['Distance'].default_value = 0.022
    L.new(g_mix, bmp.inputs['Height']); L.new(bmp.outputs['Normal'], bsdf.inputs['Normal'])
    mats.append(mat)

    # 4. CARBON FIBER INNER CHASSIS & PANELING (FINE 2K TWILL WEAVE)
    mat, N, L, bsdf = init_mat("WWB7_CarbonFiber", MAT_CARBON)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-780, 0)
    wx = N.new('ShaderNodeTexWave'); wx.location = (-500, 90); wx.bands_direction = 'X'; wx.inputs['Scale'].default_value = 42.0
    wz = N.new('ShaderNodeTexWave'); wz.location = (-500, -90); wz.bands_direction = 'Z'; wz.inputs['Scale'].default_value = 42.0
    L.new(tc.outputs['Object'], wx.inputs['Vector']); L.new(tc.outputs['Object'], wz.inputs['Vector'])

    _, _, w1, w2, weave = add_mix_rgba(N, L, 'MIX', 0.5, (-230, 20))
    L.new(wx.outputs['Color'], w1); L.new(wz.outputs['Color'], w2)
    cr_cb = add_ramp(N, (-10, 60), [(0.2, (0.020, 0.022, 0.025, 1.0)), (0.8, (0.078, 0.082, 0.090, 1.0))])
    L.new(weave, cr_cb.inputs['Fac']); L.new(cr_cb.outputs['Color'], bsdf.inputs['Base Color'])
    cr_cr = add_ramp(N, (-10, -120), [(0.2, (0.32, 0.32, 0.32, 1.0)), (0.8, (0.64, 0.64, 0.64, 1.0))])
    L.new(weave, cr_cr.inputs['Fac']); L.new(cr_cr.outputs['Color'], bsdf.inputs['Roughness'])
    set_sock(bsdf, "Metallic", 0.38)

    bmp = N.new('ShaderNodeBump'); bmp.location = (220, -150); bmp.inputs['Strength'].default_value = 0.34; bmp.inputs['Distance'].default_value = 0.012
    L.new(weave, bmp.inputs['Height']); L.new(bmp.outputs['Normal'], bsdf.inputs['Normal'])
    mats.append(mat)

    # 5. EXPOSED RIBBED CABLES & WIRE SPLINES
    mat, N, L, bsdf = init_mat("WWB7_ExposedCables", MAT_CABLE)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-740, 0)
    wv = N.new('ShaderNodeTexWave'); wv.location = (-470, 60); wv.bands_direction = 'Y'; wv.inputs['Scale'].default_value = 32.0
    ns = N.new('ShaderNodeTexNoise'); ns.location = (-470, -110); ns.inputs['Scale'].default_value = 30.0
    L.new(tc.outputs['Object'], wv.inputs['Vector']); L.new(tc.outputs['Object'], ns.inputs['Vector'])

    cr_rb = add_ramp(N, (-160, 60), [(0.2, (0.014, 0.014, 0.016, 1.0)), (0.8, (0.058, 0.055, 0.050, 1.0))])
    L.new(wv.outputs['Fac'], cr_rb.inputs['Fac']); L.new(cr_rb.outputs['Color'], bsdf.inputs['Base Color'])
    cr_rr = add_ramp(N, (-160, -110), [(0.2, (0.62, 0.62, 0.62, 1.0)), (0.8, (0.88, 0.88, 0.88, 1.0))])
    L.new(ns.outputs['Fac'], cr_rr.inputs['Fac']); L.new(cr_rr.outputs['Color'], bsdf.inputs['Roughness'])
    set_sock(bsdf, "Metallic", 0.08); set_sock(bsdf, ["Specular IOR Level", "Specular"], 0.25)

    bmp = N.new('ShaderNodeBump'); bmp.location = (200, -150); bmp.inputs['Strength'].default_value = 0.62; bmp.inputs['Distance'].default_value = 0.018
    L.new(wv.outputs['Fac'], bmp.inputs['Height']); L.new(bmp.outputs['Normal'], bsdf.inputs['Normal'])
    mats.append(mat)

    # 6. HYDRAULIC PISTON CHROME (OILED + MICRO-SCRATCHES)
    mat, N, L, bsdf = init_mat("WWB7_HydraulicChrome", MAT_CHROME)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-720, 0)
    ns = N.new('ShaderNodeTexNoise'); ns.location = (-450, 0); ns.inputs['Scale'].default_value = 16.0; ns.inputs['Detail'].default_value = 10.0
    L.new(tc.outputs['Object'], ns.inputs['Vector'])
    cr_ch = add_ramp(N, (-160, 60), [(0.15, (0.52, 0.54, 0.57, 1.0)), (0.85, (0.85, 0.87, 0.90, 1.0))])
    L.new(ns.outputs['Fac'], cr_ch.inputs['Fac']); L.new(cr_ch.outputs['Color'], bsdf.inputs['Base Color'])
    cr_crg = add_ramp(N, (-160, -100), [(0.2, (0.12, 0.12, 0.12, 1.0)), (0.85, (0.34, 0.34, 0.34, 1.0))])
    L.new(ns.outputs['Fac'], cr_crg.inputs['Fac']); L.new(cr_crg.outputs['Color'], bsdf.inputs['Roughness'])
    set_sock(bsdf, "Metallic", 0.98)
    bmp = N.new('ShaderNodeBump'); bmp.location = (200, -150); bmp.inputs['Strength'].default_value = 0.09; bmp.inputs['Distance'].default_value = 0.008
    L.new(ns.outputs['Fac'], bmp.inputs['Height']); L.new(bmp.outputs['Normal'], bsdf.inputs['Normal'])
    mats.append(mat)

    # 7. BLEACHED POROUS WENDIGO SKULL, ANTLERS, RIBS & CLAWS + BLOOD CREVICES + CRACKS
    mat, N, L, bsdf = init_mat("WWB7_WendigoSkullBone", MAT_BONE)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-940, 0)
    ao = N.new('ShaderNodeAmbientOcclusion'); ao.location = (-580, 220); ao.samples = 12; ao.inputs['Distance'].default_value = 0.42
    ns = N.new('ShaderNodeTexNoise'); ns.location = (-640, 0); ns.inputs['Scale'].default_value = 11.0; ns.inputs['Detail'].default_value = 12.0; ns.inputs['Roughness'].default_value = 0.74
    vr_cr = N.new('ShaderNodeTexVoronoi'); vr_cr.location = (-640, -210); vr_cr.feature = 'DISTANCE_TO_EDGE'; vr_cr.inputs['Scale'].default_value = 14.0
    L.new(tc.outputs['Object'], ns.inputs['Vector']); L.new(tc.outputs['Object'], vr_cr.inputs['Vector'])

    cr_bn = add_ramp(N, (-320, 40), [
        (0.18, (0.20, 0.042, 0.022, 1.0)),
        (0.46, (0.60, 0.535, 0.425, 1.0)),
        (0.86, (0.83, 0.775, 0.665, 1.0)),
    ])
    L.new(ns.outputs['Fac'], cr_bn.inputs['Fac'])

    cr_crack = add_ramp(N, (-320, -200), [(0.015, (0.14, 0.025, 0.018, 1.0)), (0.065, (1.0, 1.0, 1.0, 1.0))])
    L.new(vr_cr.outputs['Distance'], cr_crack.inputs['Fac'])

    _, _, ck1, ck2, bn_cr = add_mix_rgba(N, L, 'MULTIPLY', 0.85, (-40, 60))
    L.new(cr_bn.outputs['Color'], ck1); L.new(cr_crack.outputs['Color'], ck2)

    cr_bao = add_ramp(N, (-320, 240), [(0.18, (0.16, 0.025, 0.016, 1.0)), (0.78, (1.0, 1.0, 1.0, 1.0))])
    L.new(ao.outputs['AO'], cr_bao.inputs['Fac'])
    _, _, b1, b2, bn_col = add_mix_rgba(N, L, 'MULTIPLY', 0.92, (200, 130))
    L.new(bn_cr, b1); L.new(cr_bao.outputs['Color'], b2)
    L.new(bn_col, bsdf.inputs['Base Color'])

    cr_br = add_ramp(N, (0, -120), [(0.2, (0.40, 0.40, 0.40, 1.0)), (0.85, (0.78, 0.78, 0.78, 1.0))])
    L.new(ns.outputs['Fac'], cr_br.inputs['Fac']); L.new(cr_br.outputs['Color'], bsdf.inputs['Roughness'])
    set_sock(bsdf, "Metallic", 0.0); set_sock(bsdf, ["Specular IOR Level", "Specular"], 0.36)

    bm1 = N.new('ShaderNodeBump'); bm1.location = (80, -280); bm1.inputs['Strength'].default_value = 0.38; bm1.inputs['Distance'].default_value = 0.018
    bm2 = N.new('ShaderNodeBump'); bm2.location = (270, -280); bm2.inputs['Strength'].default_value = 0.45; bm2.inputs['Distance'].default_value = 0.014
    L.new(ns.outputs['Fac'], bm1.inputs['Height'])
    L.new(cr_crack.outputs['Color'], bm2.inputs['Height']); L.new(bm1.outputs['Normal'], bm2.inputs['Normal'])
    L.new(bm2.outputs['Normal'], bsdf.inputs['Normal'])
    mats.append(mat)

    # 8. SYNTHETIC FUR / FIBER TATTERED WENDIGO MANE
    mat, N, L, bsdf = init_mat("WWB7_SyntheticFur", MAT_FUR)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-720, 0)
    wv = N.new('ShaderNodeTexWave'); wv.location = (-460, 0); wv.inputs['Scale'].default_value = 28.0; wv.inputs['Distortion'].default_value = 5.2
    L.new(tc.outputs['Object'], wv.inputs['Vector'])
    cr_fr = add_ramp(N, (-160, 40), [(0.2, (0.010, 0.009, 0.009, 1.0)), (0.85, (0.052, 0.040, 0.034, 1.0))])
    L.new(wv.outputs['Fac'], cr_fr.inputs['Fac']); L.new(cr_fr.outputs['Color'], bsdf.inputs['Base Color'])
    set_sock(bsdf, "Metallic", 0.0); set_sock(bsdf, "Roughness", 0.90); set_sock(bsdf, ["Specular IOR Level", "Specular"], 0.16)
    bmp = N.new('ShaderNodeBump'); bmp.location = (180, -120); bmp.inputs['Strength'].default_value = 0.56; bmp.inputs['Distance'].default_value = 0.020
    L.new(wv.outputs['Fac'], bmp.inputs['Height']); L.new(bmp.outputs['Normal'], bsdf.inputs['Normal'])
    mats.append(mat)

    # 9. CORRUPTED ENERGY CORE (RADIOACTIVE TOXIC GREEN BIO-SPHERES)
    mat, N, L, bsdf = init_mat("WWB7_CorruptedGreenCore", MAT_GLOW_GREEN)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-820, 0)
    lw = N.new('ShaderNodeLayerWeight'); lw.location = (-520, 170); lw.inputs['Blend'].default_value = 0.40
    vr = N.new('ShaderNodeTexVoronoi'); vr.location = (-520, -40); vr.inputs['Scale'].default_value = 8.5
    L.new(tc.outputs['Object'], vr.inputs['Vector'])

    cr_cell = add_ramp(N, (-240, -20), [
        (0.06, (0.72, 1.00, 0.28, 1.0)),
        (0.54, (0.18, 0.98, 0.06, 1.0)),
        (0.90, (0.03, 0.26, 0.02, 1.0)),
    ])
    L.new(vr.outputs['Distance'], cr_cell.inputs['Fac'])
    _, f_gr, gr1, gr2, gr_col = add_mix_rgba(N, L, 'MIX', 0.42, (60, 80))
    gr2.default_value = (0.04, 0.34, 0.02, 1.0)
    L.new(lw.outputs['Facing'], f_gr); L.new(cr_cell.outputs['Color'], gr1)
    L.new(gr_col, bsdf.inputs['Base Color'])
    for em_nm in ("Emission Color", "Emission"):
        if em_nm in bsdf.inputs:
            L.new(gr_col, bsdf.inputs[em_nm]); break
    set_sock(bsdf, "Emission Strength", GREEN_EMISSION_STRENGTH); set_sock(bsdf, "Roughness", 0.20)
    bmp = N.new('ShaderNodeBump'); bmp.location = (200, -140); bmp.inputs['Strength'].default_value = 0.45; bmp.inputs['Distance'].default_value = 0.022
    L.new(vr.outputs['Distance'], bmp.inputs['Height']); L.new(bmp.outputs['Normal'], bsdf.inputs['Normal'])
    mats.append(mat)

    # 10. PIERCING CRIMSON-RED WENDIGO EYES & REAR THERMAL SPINE SLOTS
    mat, N, L, bsdf = init_mat("WWB7_CrimsonWendigoGlow", MAT_GLOW_RED_EYE)
    lw = N.new('ShaderNodeLayerWeight'); lw.location = (-440, 120); lw.inputs['Blend'].default_value = 0.35
    _, f_rd, rd1, rd2, rd_col = add_mix_rgba(N, L, 'MIX', 0.5, (-120, 60))
    rd1.default_value = (1.00, 0.42, 0.10, 1.0); rd2.default_value = (0.94, 0.02, 0.01, 1.0)
    L.new(lw.outputs['Facing'], f_rd); L.new(rd_col, bsdf.inputs['Base Color'])
    for em_nm in ("Emission Color", "Emission"):
        if em_nm in bsdf.inputs:
            L.new(rd_col, bsdf.inputs[em_nm]); break
    set_sock(bsdf, "Emission Strength", RED_EMISSION_STRENGTH); set_sock(bsdf, "Roughness", 0.12)
    mats.append(mat)

    return mats


# ==============================================================================
# ENHANCED BMESH SCULPTING & BIOMECHANICAL KITBASH HELPERS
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

            if dorsal_excavate > 0.0 and st > 0.15:
                bay_mask = math.sin(math.pi * v_coord) ** 1.2
                lrz *= (1.0 - dorsal_excavate * bay_mask * (st ** 1.4))

            disp = 1.0
            if striation_amp > 0.0:
                disp += striation_amp * math.sin(th * striation_freq + 1.9 * p_ns) * sin_v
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

def add_hex_bolt(bm, center, normal, radius=0.030, height=0.022, mat_idx=MAT_DARK_ARMOR):
    if not CFG['bolts']:
        return
    n = normal.normalized()
    pts = [center - n * (height * 0.2), center + n * height]
    rads = [(radius, radius), (radius * 0.82, radius * 0.82)]
    add_lofted_form(bm, pts, rads, mat_idx=mat_idx, sides=6, cap_start=False, cap_end=True, smooth=False)

def add_gore_tendril(bm, p_start, length, drift_vec, base_r=0.032, mat_idx=MAT_FLESH):
    segs = 5 if ROBLOX_PRESET != 'LOOKDEV_ULTRA' else 7
    pts, rads = [], []
    for i in range(segs):
        t = i / (segs - 1)
        sway = Vector((
            math.sin(t * 5.0 + p_start.y * 2.3) * 0.045 * t * S() + drift_vec.x * (t ** 1.2),
            drift_vec.y * (t ** 1.3),
            -length * t + drift_vec.z * t
        ))
        r = base_r * (1.0 - 0.78 * t)
        if i == segs - 2:
            r = base_r * 0.44
        pts.append(p_start + sway)
        rads.append((max(0.004 * S(), r), max(0.004 * S(), r)))
    add_lofted_form(bm, pts, rads, mat_idx=mat_idx, sides=4, boil_amp=0.10, cap_start=False, taper_to_tip=True, smooth=True)

def add_bio_dome_lobe(bm, center, rx, ry, rz, up_dir=Vector((0, 0, 1)), rings_n=6, segs=12, mat_idx=MAT_GLOW_GREEN, boil_amp=0.11):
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
                disp = 1.0 + boil_amp * fbm3(p.x * 2.5, p.y * 2.5, p.z * 2.5, octaves=3)
                p = center + offset * disp
            ring.append(bm.verts.new(p))
        lat_rings.append(ring)
    top_v = bm.verts.new(center + z_ax * (rz * 1.04))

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

def add_gear_servo_drum(bm, center, axis, radius, width, mat_main=MAT_STEEL, glow_mat=MAT_DARK_ARMOR, teeth=None, bolts=0):
    ax = axis.normalized()
    u_vec, v_vec = safe_ortho(ax)
    hw = width * 0.5
    sides = CFG['servo_sides'] if radius >= 0.16 else max(5, CFG['servo_sides'] - 2)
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
        for z_mul, r_hi in ((-0.34, 0.96), (0.0, 1.12), (0.34, 0.96)):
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

    if bolts > 0 and CFG['bolts']:
        face_c = center + ax * (hw * 0.92)
        for b_i in range(bolts):
            ang = (2.0 * math.pi * b_i) / bolts
            bp = face_c + (u_vec * math.cos(ang) + v_vec * math.sin(ang)) * (radius * 0.76)
            add_hex_bolt(bm, bp, ax, radius=radius * 0.12, height=width * 0.08, mat_idx=MAT_DARK_ARMOR)

def add_hydraulic_piston(bm, p_a, p_b, radius=0.055, with_spring=False, glow_collar=None):
    vec = p_b - p_a
    if vec.length < 1e-4:
        return
    d = vec.normalized()
    u_vec, _ = safe_ortho(d)
    split = p_a.lerp(p_b, 0.55)
    sides = max(5, CFG['cable_sides'] + 1)

    add_crisp_box(bm, p_a, d, u_vec, radius * 1.85, radius * 1.85, radius * 1.55, MAT_DARK_ARMOR)
    add_crisp_box(bm, p_b, d, u_vec, radius * 1.65, radius * 1.65, radius * 1.35, MAT_DARK_ARMOR)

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
        (radius * 1.34, radius * 1.34),
        (radius * 0.54, radius * 0.54),
        (radius * 0.54, radius * 0.54),
    ]
    add_lofted_form(bm, pts, rads, sides=sides,
                    seg_materials=[MAT_STEEL, col_m, MAT_DARK_ARMOR, MAT_CHROME],
                    cap_start=False, cap_end=False, smooth=True)

    if with_spring:
        sp_n = 7 if ROBLOX_PRESET != 'LOOKDEV_ULTRA' else 11
        sp_pts = [p_a.lerp(p_b, 0.22 + 0.62 * (k / (sp_n - 1))) for k in range(sp_n)]
        sp_rads = [(radius * (1.42 if k % 2 == 0 else 0.88), radius * (1.42 if k % 2 == 0 else 0.88)) for k in range(sp_n)]
        add_lofted_form(bm, sp_pts, sp_rads, mat_idx=MAT_DARK_ARMOR, sides=sides,
                        cap_start=True, cap_end=True, smooth=False)

def add_cable_or_conduit(bm, ctrl_pts, radius=0.040, mat_idx=MAT_CABLE, ribs=True, collar_mat=None):
    pts = catmull_rom_chain(ctrl_pts, subdivisions=CFG['cable_sub'])
    n = len(pts)
    rads, seg_mats = [], []
    for i in range(n):
        is_collar = (collar_mat is not None) and (i in (1, n // 2, n - 2)) and n >= 5
        r = radius * (1.34 if is_collar else 1.0)
        rads.append((r, r))
        if i < n - 1:
            next_col = (collar_mat is not None) and ((i + 1) in (1, n // 2, n - 2)) and n >= 5
            seg_mats.append(collar_mat if (is_collar and next_col) else mat_idx)

    add_lofted_form(
        bm, pts, rads, mat_idx=mat_idx, sides=CFG['cable_sides'],
        rib_amp=(0.16 if ribs else 0.0), rib_freq=max(9.0, n * 1.25),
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
        striation_amp=0.15, striation_freq=6.0, smooth=True,
        cap_start=False, cap_end=False,
        end_mat_idx=(MAT_DARK_GORE if mat_idx == MAT_FLESH else None)
    )

def add_razor_spike(bm, base_pos, dir_vec, bend_vec, length, rx_base, rz_base, mat_idx=MAT_BONE, segs=4, sides=4):
    d, b = dir_vec.normalized(), bend_vec.normalized()
    pts, rads = [], []
    for i in range(segs):
        t = i / (segs - 1)
        pts.append(base_pos + d * (length * t) + b * (length * 0.28 * (t * t)))
        tp = (1.0 - t) ** 0.80
        rads.append((max(0.002, rx_base * tp), max(0.002, rz_base * tp)))
    add_lofted_form(bm, pts, rads, mat_idx=mat_idx, sides=sides,
                    cap_start=False, taper_to_tip=True, smooth=False)

def add_curved_armor_plate(
    bm, grid, outward_hint, thickness=0.08, mat_outer=MAT_STEEL, mat_inner=MAT_CARBON,
    seam_rows=(), seam_cols=(), rib_rows=(), carbon_inset_rect=None, scars=(),
    bolt_coords=(), solid_back=False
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
    outer_p = [[None] * nv for _ in range(nu)]

    for i in range(nu):
        u_t = i / max(1, nu - 1)
        for j in range(nv):
            v_t = j / max(1, nv - 1)
            p, n = grid[i][j], normals[i][j]
            is_border = (i == 0 or i == nu - 1 or j == 0 or j == nv - 1)
            th = thickness * (0.36 if is_border else 1.0)

            if not is_border:
                if carbon_inset_rect is not None:
                    i0, i1, j0, j1 = carbon_inset_rect
                    if i0 <= i <= i1 and j0 <= j <= j1:
                        th *= 0.60
                if i in seam_rows or j in seam_cols:
                    th *= 0.42
                elif i in rib_rows:
                    th *= 1.38
                # Subtle battle-warped steel irregularity
                th += thickness * 0.08 * noise3(p.x * 3.8, p.y * 3.8, p.z * 3.8)

            for (su0, sv0, su1, sv1, s_depth) in scars:
                ax, ay = su1 - su0, sv1 - sv0
                bx, by = u_t - su0, v_t - sv0
                proj = max(0.0, min(1.0, (ax * bx + ay * by) / (ax * ax + ay * ay + 1e-8)))
                d_seg = math.hypot(bx - ax * proj, by - ay * proj)
                if d_seg < 0.075:
                    th -= thickness * s_depth * ((1.0 - d_seg / 0.075) ** 1.45) * math.sin(math.pi * proj)

            p_out = p + n * th
            outer_p[i][j] = p_out
            outer_v[i][j] = bm.verts.new(p_out)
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

    for (bi, bj) in bolt_coords:
        ii = max(0, min(nu - 1, bi))
        jj = max(0, min(nv - 1, bj))
        add_hex_bolt(bm, outer_p[ii][jj], normals[ii][jj], radius=0.028 * S(), height=0.020 * S(), mat_idx=MAT_DARK_ARMOR)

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
# UV MAPPER, VERTEX COLOR BAKER & PART FINALIZER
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
                    grime = fbm3(v.co.x * 2.0, v.co.y * 2.0, v.co.z * 2.0, octaves=3)
                    ao = max(0.48, min(1.18, 0.88 + 0.18 * v.normal.z + 0.22 * grime))
                    blood = 0.060 if (m_idx in (MAT_STEEL, MAT_BONE) and grime < -0.10) else 0.0
                    ca.data[l_idx].color = (min(1.0, br * ao + blood), min(1.0, bg * ao), min(1.0, bb * ao), ba)
    except Exception:
        pass

def finalize_part_object(name, bm, collection, materials, out_list=None):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if UV_LAYOUT_MODE == 'MUTANT_BEAST_TILES':
        remap_bmesh_uvs_to_mutant_beast(bm)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    if len(me.uv_layers) == 0:
        me.uv_layers.new(name="UVMap")
    else:
        me.uv_layers[0].name = "UVMap"
    for m in materials:
        me.materials.append(m)
    bake_roblox_vertex_colors(me)
    obj = bpy.data.objects.new(name, me)
    collection.objects.link(obj)
    if out_list is not None:
        out_list.append(obj)
    return obj


# ==============================================================================
# PEMBANGUN ANATOMI BIPEDAL WENDIGO WALKER V7.0 (ULTRA-DETAIL)
# ==============================================================================
def _add_wendigo_palmate_antlers(bm, exp_vec=Vector((0.0, 0.0, 0.0))):
    """Mahkota Tanduk Rusa/Moose 14-Cabang Berburr & Berpalmate Organik!"""
    sm = S()
    a_sides = CFG['antler_sides']

    for s in (-1.0, 1.0):
        ped_a = V(0.24 * s, 1.62, 3.70) + exp_vec
        ped_b = V(0.38 * s, 1.56, 3.84) + exp_vec
        # Knobby Antler Burr / Coronet Ring (ciri khas tengkorak rusa asli)
        add_gear_servo_drum(bm, ped_b, ped_b - ped_a, radius=0.140 * sm, width=0.12 * sm,
                            mat_main=MAT_BONE, glow_mat=MAT_DARK_GORE, teeth=6)

        beam_ctrl = [
            ped_b,
            V(0.86 * s, 1.42, 3.96) + exp_vec,
            V(1.50 * s, 1.29, 4.24) + exp_vec,
            V(1.98 * s, 1.38, 4.74) + exp_vec,
            V(2.19 * s, 1.58, 5.24) + exp_vec,
            V(1.94 * s, 1.76, 5.66) + exp_vec,
        ]
        b_pts = catmull_rom_chain(beam_ctrl, subdivisions=2 if ROBLOX_PRESET != 'LOOKDEV_ULTRA' else 3)
        n_bp = len(b_pts)
        b_rads, b_mats = [], []
        for idx in range(n_bp):
            t = idx / max(1, n_bp - 1)
            palm_widen = 1.0 + 0.72 * math.sin(math.pi * min(1.0, max(0.0, (t - 0.14) / 0.68)))
            tp = (1.0 - t) ** 0.66
            rx = max(0.010 * sm, 0.100 * sm * tp * palm_widen)
            rz = max(0.010 * sm, 0.074 * sm * tp)
            b_rads.append((rx, rz))
            if idx < n_bp - 1:
                b_mats.append(MAT_DARK_GORE if t > 0.85 else MAT_BONE)

        add_lofted_form(bm, b_pts, b_rads, mat_idx=MAT_BONE, sides=a_sides,
                        striation_amp=0.08, striation_freq=6.0,
                        seg_materials=b_mats, cap_start=True, taper_to_tip=True, smooth=True)

        # Organic Palmate Moose-Antler Bone Webbing with carved scallops
        web_grid = [
            [V(0.92 * s, 1.44, 3.98) + exp_vec, V(1.36 * s, 1.33, 4.18) + exp_vec, V(1.82 * s, 1.36, 4.52) + exp_vec],
            [V(0.98 * s, 1.50, 4.12) + exp_vec, V(1.42 * s, 1.44, 4.35) + exp_vec, V(1.86 * s, 1.46, 4.72) + exp_vec],
            [V(1.04 * s, 1.56, 4.24) + exp_vec, V(1.46 * s, 1.50, 4.48) + exp_vec, V(1.78 * s, 1.54, 4.82) + exp_vec],
        ]
        add_curved_armor_plate(bm, web_grid, Vector((0.0, 1.0, 0.35)), thickness=0.044 * sm,
                               mat_outer=MAT_BONE, mat_inner=MAT_BONE, solid_back=True)

        # 6 Branching Razor Tines per Side (14-Point Towering Crown!)
        tine_specs = [
            (V(0.56 * s, 1.52, 3.86), Vector((0.16 * s, 0.84, 0.52)), Vector((-0.24 * s, 0.28, 0.92)), 0.68, 0.064),
            (V(0.92 * s, 1.44, 4.04), Vector((0.06 * s, 0.38, 0.92)), Vector((-0.34 * s, 0.16, 0.88)), 0.80, 0.064),
            (V(1.32 * s, 1.40, 4.24), Vector((0.08 * s, 0.24, 0.96)), Vector((-0.32 * s, 0.12, 0.88)), 0.94, 0.068),
            (V(1.68 * s, 1.40, 4.50), Vector((0.12 * s, 0.20, 0.96)), Vector((-0.38 * s, 0.10, 0.85)), 0.98, 0.066),
            (V(2.04 * s, 1.50, 4.96), Vector((0.20 * s, 0.16, 0.96)), Vector((-0.44 * s, 0.10, 0.82)), 0.78, 0.054),
            (V(1.52 * s, 1.28, 4.24), Vector((0.36 * s, -0.80, 0.48)), Vector((-0.10 * s, -0.30, 0.95)), 0.74, 0.056),
        ]
        for b_pos, d_v, bnd_v, l_b, r_b in tine_specs:
            add_razor_spike(bm, b_pos + exp_vec, d_v, bnd_v,
                            length=l_b * sm, rx_base=r_b * sm, rz_base=r_b * 0.86 * sm,
                            mat_idx=MAT_BONE, segs=4, sides=max(4, a_sides - 1))


def build_upper_torso(col, mats, out_list):
    bm = bmesh.new()
    sm = S()

    # 1. Segmented Carbon/Gunmetal Sternum Breastplate + Hex Bolts
    for k in range(5):
        tk = k / 4.0
        yk = 0.58 + tk * 0.60
        zk = 1.56 + tk * 1.42
        c_st = V(0.0, yk, zk)
        add_crisp_box(bm, c_st, Vector((0, 0.38, 0.92)), Vector((0, 1, -0.38)),
                      0.40 * sm, 0.36 * sm, 0.12 * sm, MAT_DARK_ARMOR, top_mat=MAT_CARBON)
        add_hex_bolt(bm, c_st + V(-0.14, 0.07, 0.0), Vector((0, 1, -0.3)), 0.024 * sm, 0.018 * sm)
        add_hex_bolt(bm, c_st + V( 0.14, 0.07, 0.0), Vector((0, 1, -0.3)), 0.024 * sm, 0.018 * sm)

    # Exposed Jagged Collarbones (Clavicles) bridging Sternum to Shoulders
    for s in (-1.0, 1.0):
        sh_pt = JOINTS["FR"]["Hip"] if s > 0 else JOINTS["FL"]["Hip"]
        clav_pts = [V(0.16 * s, 1.10, 2.98), V(0.76 * s, 1.04, 3.04), sh_pt + V(-0.10 * s, 0.14, 0.08)]
        add_lofted_form(bm, clav_pts, [(0.072 * sm, 0.056 * sm), (0.064 * sm, 0.050 * sm), (0.078 * sm, 0.062 * sm)],
                        mat_idx=MAT_BONE, sides=5, cap_start=False, cap_end=False, smooth=True)

    # Internal Pulsing Corrupted-Green Heart/Lung Core visible behind gaunt ribs
    add_bio_dome_lobe(bm, V(0.0, 0.56, 2.40), 0.46 * sm, 0.38 * sm, 0.68 * sm,
                      up_dir=Vector((0, 0.25, 0.96)), rings_n=5, segs=10, mat_idx=MAT_GLOW_GREEN, boil_amp=0.11)

    # Carbon-Fiber Inner Skeletal Spine Struts
    for x_ch in (-0.26, 0.26):
        p_bot, p_top = V(x_ch, -0.04, 1.32), V(x_ch, 0.72, 3.42)
        add_crisp_box(bm, (p_bot + p_top) * 0.5, p_top - p_bot, Vector((0, -1, 0.35)),
                      0.12 * sm, (p_top - p_bot).length, 0.14 * sm, MAT_CARBON)

    # 2. Prominent Starved Bipedal Bone Ribcage (9-11 Ribs) + Torn Intercostal Flesh Strips
    n_ribs = CFG['ribs']
    for r_idx in range(n_ribs):
        t = r_idx / max(1, n_ribs - 1)
        sp_y = 0.04 + (t ** 1.25) * 0.74
        sp_z = 1.44 + t * 1.80
        st_y = 0.56 + t * 0.58
        st_z = 1.38 + t * 1.56
        w_rib = 0.68 + 0.38 * math.sin(math.pi * (t * 0.82 + 0.14))
        for s in (-1.0, 1.0):
            rib_pts = [
                V(0.16 * s, sp_y, sp_z),
                V(w_rib * 0.88 * s, (sp_y + st_y) * 0.42 - 0.10, (sp_z + st_z) * 0.54 + 0.06),
                V(w_rib * 1.08 * s, (sp_y + st_y) * 0.58,        (sp_z + st_z) * 0.50),
                V(w_rib * 0.66 * s, st_y + 0.08,                  st_z + 0.02),
                V(0.16 * s, st_y, st_z),
            ]
            add_lofted_form(bm, rib_pts, [(0.058 * sm, 0.042 * sm)] * 5,
                            mat_idx=MAT_BONE, sides=5, cap_start=False, cap_end=False, smooth=False)
            # Flayed muscle strips torn between alternating ribs
            if r_idx % 2 == 1 and r_idx < n_ribs - 1:
                add_muscle_bundle(bm, rib_pts[2], rib_pts[2] + V(-0.04 * s, 0.04, 0.22),
                                  V(0.05 * s, 0.04, 0.0), 0.042 * sm, 0.036 * sm, mat_idx=MAT_FLESH)

    # 3. Hunched Upright Emaciated Wendigo Thorax Core
    core_st = [
        (V(0.0, 0.16, 1.26), (0.44 * sm, 0.36 * sm)),
        (V(0.0, 0.30, 1.82), (0.68 * sm, 0.52 * sm)),
        (V(0.0, 0.52, 2.45), (0.90 * sm, 0.66 * sm)),
        (V(0.0, 0.76, 2.98), (0.96 * sm, 0.68 * sm)),
        (V(0.0, 0.98, 3.26), (0.64 * sm, 0.50 * sm)),
        (V(0.0, 1.16, 3.40), (0.44 * sm, 0.38 * sm)),
    ]
    c_pts = catmull_rom_chain([s[0] for s in core_st], 2)
    c_rads = []
    for idx in range(len(c_pts)):
        u = idx / (len(c_pts) - 1) * (len(core_st) - 1)
        i0 = min(len(core_st) - 2, int(u)); f = u - i0
        c_rads.append((core_st[i0][1][0] * (1 - f) + core_st[i0 + 1][1][0] * f,
                       core_st[i0][1][1] * (1 - f) + core_st[i0 + 1][1][1] * f))
    add_lofted_form(bm, c_pts, c_rads, mat_idx=MAT_DARK_GORE, sides=CFG['torso_sides'],
                    striation_amp=0.12, striation_freq=10.0, boil_amp=0.09, smooth=True)

    # Jagged Bony Wendigo Dorsal Spine Spikes + Mechanical Clamps along hunched back
    for sp_i in range(7):
        u_sp = sp_i / 6.0
        y_sp = -0.14 + (u_sp ** 1.3) * 0.70
        z_sp = 1.54 + u_sp * 1.90
        add_crisp_box(bm, V(0.0, y_sp + 0.04, z_sp), Vector((0, 0.35, 0.94)), Vector((0, -1, 0.35)),
                      0.20 * sm, 0.14 * sm, 0.10 * sm, MAT_DARK_ARMOR)
        add_razor_spike(bm, V(0.0, y_sp, z_sp), Vector((0.0, -0.78, 0.62)), Vector((0.0, -0.5, 0.85)),
                        length=(0.40 + 0.08 * math.sin(math.pi * u_sp)) * sm,
                        rx_base=0.056 * sm, rz_base=0.082 * sm, mat_idx=MAT_BONE, segs=4, sides=4)

    # 4. Broad Clavicles, Layered Pectoral/Lat/Deltoid Muscle Strands, Bolted Shoulder Servos & Cables
    for s in (-1.0, 1.0):
        sh_pt = JOINTS["FR"]["Hip"] if s > 0 else JOINTS["FL"]["Hip"]
        add_muscle_bundle(bm, V(0.20 * s, 0.92, 3.12), sh_pt, V(0.12 * s, 0.24, 0.14), 0.23 * sm, 0.19 * sm)
        add_muscle_bundle(bm, V(0.22 * s, 0.28, 2.95), sh_pt, V(0.16 * s, -0.22, 0.24), 0.27 * sm, 0.21 * sm)
        add_muscle_bundle(bm, V(0.36 * s, 0.18, 1.48), sh_pt + V(-0.14 * s, -0.10, -0.15),
                          V(0.22 * s, -0.14, 0.08), 0.22 * sm, 0.18 * sm)
        add_muscle_bundle(bm, V(0.18 * s, 0.85, 2.38), sh_pt + V(-0.10 * s, 0.05, -0.10),
                          V(0.16 * s, 0.26, -0.08), 0.23 * sm, 0.18 * sm)
        # Neck Sternocleidomastoid tension sinew
        add_muscle_bundle(bm, V(0.28 * s, 0.94, 2.86), V(0.26 * s, 1.18, 3.44),
                          V(0.12 * s, 0.10, 0.02), 0.12 * sm, 0.11 * sm)

        drum_c = sh_pt - V(0.16 * s, 0.0, 0.0)
        add_gear_servo_drum(bm, drum_c, Vector((s, 0.0, 0.0)),
                            radius=0.35 * sm, width=0.30 * sm, mat_main=MAT_STEEL, glow_mat=MAT_DARK_ARMOR, bolts=5)
        add_hydraulic_piston(bm, V(0.68 * s, 0.26, 1.82), drum_c + V(0.0, -0.08, -0.16),
                             radius=0.056 * sm, with_spring=True)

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

    # 5. Shaggy Black Synthetic Fur Hunched Neck Mane & Dripping Ribcage Gore Tendrils
    random.seed(RANDOM_SEED)
    n_mane = CFG['mane_rows']
    for k in range(n_mane):
        u = k / max(1, n_mane - 1)
        y_f = 0.38 + u * 0.80
        z_f = 2.92 + u * 0.64
        for s in (-1.0, 0.0, 1.0):
            if s == 0.0 and k % 2 == 1:
                continue
            x_f = s * (0.20 + 0.18 * random.random())
            add_razor_spike(bm, V(x_f, y_f, z_f - abs(x_f) * 0.18),
                            Vector((s * 0.30, -0.62, 0.72)), Vector((0.0, -0.35, 0.90)),
                            length=(0.46 + 0.14 * random.random()) * sm,
                            rx_base=0.072 * sm, rz_base=0.042 * sm, mat_idx=MAT_FUR, segs=3, sides=4)

    for g_i in range(CFG['tendrils']):
        xg = ((g_i / max(1, CFG['tendrils'] - 1)) - 0.5) * 0.90
        add_gore_tendril(bm, V(xg, 0.52 + abs(xg) * 0.15, 1.46),
                         length=(0.24 + 0.12 * (g_i % 2)) * sm,
                         drift_vec=V(xg * 0.12, -0.08, 0.0), base_r=0.032 * sm)

    xh, ymin, ymax, zmin, zmax = JOINTS["UT_BBox"]
    lock_exact_bbox(bm, x_half=xh, y_min=ymin, y_max=ymax, z_min=zmin, z_max=zmax)
    return finalize_part_object("UpperTorso", bm, col, mats, out_list)


def build_lower_torso(col, mats, out_list):
    bm = bmesh.new()
    sm = S()

    stations = [
        (V(0.0,  0.18,  1.40), (0.44 * sm, 0.36 * sm)),
        (V(0.0,  0.06,  0.86), (0.37 * sm, 0.29 * sm)),
        (V(0.0, -0.04,  0.34), (0.58 * sm, 0.42 * sm)),
        (V(0.0, -0.10, -0.08), (0.76 * sm, 0.50 * sm)),
        (V(0.0, -0.16, -0.44), (0.42 * sm, 0.34 * sm)),
    ]
    pts = catmull_rom_chain([s[0] for s in stations], 2)
    rads = []
    for idx in range(len(pts)):
        u = idx / (len(pts) - 1) * (len(stations) - 1)
        i0 = min(len(stations) - 2, int(u)); f = u - i0
        rads.append((stations[i0][1][0] * (1 - f) + stations[i0 + 1][1][0] * f,
                     stations[i0][1][1] * (1 - f) + stations[i0 + 1][1][1] * f))
    add_lofted_form(bm, pts, rads, mat_idx=MAT_FLESH, sides=10,
                    striation_amp=0.14, striation_freq=9.0, smooth=True)

    # Weathered-Steel Bipedal Pelvis Girdle + Exposed Iliac Bone Crests
    pelvis_pts = [V(0.0, -0.04, 0.36), V(0.0, -0.10, 0.02), V(0.0, -0.14, -0.26), V(0.0, -0.18, -0.46)]
    add_lofted_form(
        bm, pelvis_pts,
        [(0.64 * sm, 0.44 * sm), (0.85 * sm, 0.54 * sm), (0.68 * sm, 0.46 * sm), (0.40 * sm, 0.32 * sm)],
        mat_idx=MAT_STEEL, sides=10, squareness=0.68, end_mat_idx=MAT_CARBON, smooth=False
    )

    for lz in (0.42, 0.72, 1.02, 1.28):
        add_crisp_box(bm, V(0.0, -0.18 + lz * 0.12, lz), Vector((0, 0.15, 1)), Vector((0, -1, 0.15)),
                      0.34 * sm, 0.20 * sm, 0.20 * sm, MAT_CARBON)
        add_razor_spike(bm, V(0.0, -0.28 + lz * 0.12, lz), Vector((0, -0.92, 0.35)), Vector((0, -0.5, 0.8)),
                        0.22 * sm, 0.040 * sm, 0.056 * sm, MAT_BONE, segs=3, sides=4)

    for s in (-1.0, 1.0):
        hip_pt = JOINTS["RR"]["Hip"] if s > 0 else JOINTS["RL"]["Hip"]
        drum_c = hip_pt - V(0.16 * s, 0.0, 0.0)
        add_gear_servo_drum(bm, drum_c, Vector((s, 0.0, 0.0)),
                            radius=0.34 * sm, width=0.28 * sm, mat_main=MAT_STEEL, glow_mat=MAT_DARK_ARMOR, bolts=5)

        # Exposed Iliac Pelvic Bone Ridge peeking above hip joint
        add_lofted_form(bm, [V(0.42 * s, 0.16, 0.36), V(0.76 * s, 0.04, 0.24), V(0.68 * s, -0.22, 0.10)],
                        [(0.068 * sm, 0.052 * sm), (0.082 * sm, 0.060 * sm), (0.060 * sm, 0.046 * sm)],
                        mat_idx=MAT_BONE, sides=5, smooth=True)

        add_muscle_bundle(bm, V(0.36 * s, 0.14, 1.32), V(0.68 * s, -0.04, 0.14),
                          V(0.10 * s, 0.04, 0.0), 0.17 * sm, 0.15 * sm)
        add_hydraulic_piston(bm, V(0.34 * s, 0.22, 1.24), V(0.62 * s, 0.14, 0.16),
                             radius=0.046 * sm, with_spring=True)

        add_cable_or_conduit(bm, [
            V(0.42 * s, 0.08, 1.18),
            V(0.58 * s, -0.24, 0.52),
            V(0.76 * s, -0.28, -0.12),
            V(0.32 * s, -0.44, -0.26),
        ], radius=0.040 * sm, mat_idx=MAT_CABLE, ribs=True, collar_mat=MAT_STEEL)

    return finalize_part_object("LowerTorso", bm, col, mats, out_list)


def build_head(col, mats, out_list):
    bm = bmesh.new()
    sm = S()

    # 1. Muscular Hunched Neck + Hanging Black Throat Fur + Exposed Neck Tendons
    neck_pts = [V(0.0, 1.06, 3.28), V(0.0, 1.32, 3.40), V(0.0, 1.62, 3.44)]
    add_lofted_form(bm, neck_pts, [(0.42 * sm, 0.38 * sm), (0.47 * sm, 0.41 * sm), (0.38 * sm, 0.34 * sm)],
                    mat_idx=MAT_FLESH, sides=10, striation_amp=0.13, striation_freq=8.0, smooth=True)

    for kf in range(8):
        xf = ((kf / 7.0) - 0.5) * 0.58
        add_razor_spike(bm, V(xf, 1.30 + (kf % 2) * 0.26, 3.12), Vector((xf * 0.25, 0.10, -0.98)),
                        Vector((0.0, -0.35, -0.9)), length=(0.64 + 0.10 * (kf % 2)) * sm,
                        rx_base=0.074 * sm, rz_base=0.044 * sm, mat_idx=MAT_FUR, segs=3, sides=4)

    # 2. BLEACHED CERVID WENDIGO SKULL (Sculpted Sagittal Crest, Brow Ridges, Cheekbones & Nasal Cleft)
    skull_st = [
        (V(0.0, 1.46, 3.54), (0.48 * sm, 0.40 * sm)),
        (V(0.0, 1.86, 3.63), (0.57 * sm, 0.43 * sm)),
        (V(0.0, 2.26, 3.53), (0.46 * sm, 0.34 * sm)),
        (V(0.0, 2.64, 3.36), (0.29 * sm, 0.24 * sm)),
        (V(0.0, 3.06, 3.20), (0.23 * sm, 0.20 * sm)),
        (V(0.0, 3.44, 3.05), (0.16 * sm, 0.14 * sm)),
    ]
    s_pts = catmull_rom_chain([s[0] for s in skull_st], 2)
    s_rads = []
    for idx in range(len(s_pts)):
        u = idx / (len(s_pts) - 1) * (len(skull_st) - 1)
        i0 = min(len(skull_st) - 2, int(u)); f = u - i0
        s_rads.append((skull_st[i0][1][0] * (1 - f) + skull_st[i0 + 1][1][0] * f,
                       skull_st[i0][1][1] * (1 - f) + skull_st[i0 + 1][1][1] * f))
    add_lofted_form(bm, s_pts, s_rads, mat_idx=MAT_BONE, sides=CFG['skull_sides'],
                    squareness=0.26, striation_amp=0.07, striation_freq=7.0, smooth=True)

    # Prominent Sagittal Crest & Nasal Bridge Bone Ridge
    add_lofted_form(bm, [V(0.0, 1.56, 3.94), V(0.0, 2.04, 3.98), V(0.0, 2.66, 3.58), V(0.0, 3.16, 3.34)],
                    [(0.065 * sm, 0.055 * sm), (0.085 * sm, 0.068 * sm), (0.052 * sm, 0.044 * sm), (0.032 * sm, 0.030 * sm)],
                    mat_idx=MAT_BONE, sides=5, smooth=False)

    # Hollow Dark Triangular Nasal Cavity Aperture + Upper Palate Gore
    add_crisp_box(bm, V(0.0, 3.30, 3.14), Vector((0, 1, -0.34)), Vector((0, 0.34, 1)),
                  0.17 * sm, 0.40 * sm, 0.15 * sm, MAT_DARK_GORE)

    # 3. Screaming Hinged Lower Bone Mandible + Torn Tongue & Dripping Saliva/Gore Strands
    j_pts = [V(0.0, 1.62, 3.14), V(0.0, 2.12, 2.82), V(0.0, 2.68, 2.54), V(0.0, 3.20, 2.37)]
    j_rads = [(0.40 * sm, 0.14 * sm), (0.31 * sm, 0.12 * sm), (0.22 * sm, 0.11 * sm), (0.14 * sm, 0.09 * sm)]
    add_lofted_form(bm, j_pts, j_rads, mat_idx=MAT_BONE, sides=8, squareness=0.46, smooth=False)
    add_lofted_form(bm, [p + V(0, 0, 0.06) for p in j_pts], [(r[0] * 0.78, 0.065 * sm) for r in j_rads],
                    mat_idx=MAT_DARK_GORE, sides=6, smooth=True)
    add_lofted_form(bm, [V(0.0, 1.98, 2.98), V(0.0, 2.62, 2.75), V(0.03, 3.20, 2.54)],
                    [(0.13 * sm, 0.048 * sm), (0.10 * sm, 0.040 * sm), (0.01 * sm, 0.01 * sm)],
                    mat_idx=MAT_FLESH, sides=6, cap_start=False, taper_to_tip=True, smooth=True)

    # Dripping gore/saliva strands stretched between upper jaw & screaming mandible
    for d_i in range(4):
        xd = ((d_i % 2) * 2 - 1) * (0.12 + 0.04 * (d_i // 2))
        yd = 2.68 + d_i * 0.14
        add_gore_tendril(bm, V(xd, yd, 3.16 - d_i * 0.05), length=0.46 * sm,
                         drift_vec=V(0.0, -0.05, 0.0), base_r=0.018 * sm)

    for s in (-1.0, 1.0):
        # Deep Recessed Orbital Eye Socket + Sculpted Supraorbital Brow Ridge!
        gaze_dir = Vector((0.34 * s, 0.90, -0.22)).normalized()
        add_gear_servo_drum(bm, V(0.33 * s, 2.22, 3.52), gaze_dir,
                            radius=0.148 * sm, width=0.10 * sm, mat_main=MAT_DARK_GORE, glow_mat=None, teeth=0)
        brow_pts = [V(0.24 * s, 2.48, 3.60), V(0.45 * s, 2.24, 3.72), V(0.54 * s, 1.96, 3.66)]
        add_lofted_form(bm, brow_pts, [(0.055 * sm, 0.042 * sm), (0.072 * sm, 0.056 * sm), (0.050 * sm, 0.040 * sm)],
                        mat_idx=MAT_BONE, sides=5, smooth=False)

        # Cheek Zygomatic Arch + Jaw Hinge Rotor + Torn Masseter Muscle Strands
        c_a, c_b = V(0.54 * s, 1.82, 3.36), V(0.29 * s, 2.56, 3.24)
        add_crisp_box(bm, (c_a + c_b) * 0.5, c_b - c_a, Vector((0.25 * s, 0, 1)),
                      0.105 * sm, (c_b - c_a).length, 0.088 * sm, MAT_BONE)
        add_gear_servo_drum(bm, V(0.46 * s, 1.84, 3.18), Vector((s, 0.0, 0.0)),
                            radius=0.11 * sm, width=0.10 * sm, mat_main=MAT_DARK_ARMOR, glow_mat=MAT_STEEL, teeth=0)
        add_muscle_bundle(bm, V(0.43 * s, 1.90, 3.30), V(0.30 * s, 2.28, 2.78),
                          V(0.08 * s, -0.05, 0.0), 0.092 * sm, 0.070 * sm, mat_idx=MAT_FLESH)
        add_muscle_bundle(bm, V(0.38 * s, 2.22, 3.26), V(0.26 * s, 2.54, 2.66),
                          V(0.06 * s, -0.03, 0.0), 0.055 * sm, 0.048 * sm, mat_idx=MAT_DARK_GORE)

        # Tattered Cervid Ears
        ear_pts = [V(0.40 * s, 1.62, 3.64), V(0.74 * s, 1.38, 3.60), V(1.02 * s, 1.20, 3.50)]
        add_lofted_form(bm, ear_pts, [(0.115 * sm, 0.068 * sm), (0.092 * sm, 0.052 * sm), (0.015 * sm, 0.015 * sm)],
                        mat_idx=MAT_DARK_GORE, sides=5, cap_start=False, taper_to_tip=True, smooth=True)

        # Giant Upper & Lower Canine Fangs + 5 Jagged Carnassial Teeth per Side
        add_razor_spike(bm, V(0.16 * s, 3.24, 3.00), Vector((0.04 * s, 0.06, -1.0)), Vector((0, -0.3, 0)),
                        0.36 * sm, 0.050 * sm, 0.062 * sm, MAT_BONE, 4, 4)
        add_razor_spike(bm, V(0.13 * s, 3.08, 2.46), Vector((0.05 * s, 0.22, 0.96)), Vector((0, -0.2, 0)),
                        0.32 * sm, 0.044 * sm, 0.054 * sm, MAT_BONE, 4, 4)
        for t_i in range(5):
            yt = 2.22 + t_i * 0.19
            zt_u = 3.28 - t_i * 0.055
            zt_l = 2.75 - t_i * 0.072
            add_razor_spike(bm, V((0.265 - t_i * 0.020) * s, yt, zt_u), Vector((0, 0.04, -1)), Vector((0, -0.2, 0)),
                            (0.18 + 0.03 * (t_i % 2)) * sm, 0.032 * sm, 0.042 * sm, MAT_BONE, 3, 4)
            add_razor_spike(bm, V((0.215 - t_i * 0.016) * s, yt, zt_l), Vector((0, 0.12, 1)), Vector((0, -0.2, 0)),
                            (0.16 + 0.02 * ((t_i + 1) % 2)) * sm, 0.028 * sm, 0.036 * sm, MAT_BONE, 3, 4)

    if TARGET_RIG == "StalkerHound":
        _add_wendigo_palmate_antlers(bm)

    return finalize_part_object("Head", bm, col, mats, out_list)


def build_head_plate_behemoth_only(col, mats, out_list):
    bm = bmesh.new()
    sm = S()
    exp_vec = V(0.0, EXPLODED_ARMOR_OFFSET * 0.35, EXPLODED_ARMOR_OFFSET * 0.50)

    c_grid = [
        [V(((j / 4.0) * 2.0 - 1.0) * wb, yb, zc - (((j / 4.0) * 2.0 - 1.0) ** 2) * 0.14) + exp_vec for j in range(5)]
        for (yb, wb, zc) in ((1.48, 0.48, 3.88), (1.88, 0.54, 3.94), (2.30, 0.38, 3.82), (2.72, 0.22, 3.62))
    ]
    add_curved_armor_plate(bm, c_grid, Vector((0.0, 0.35, 0.94)), thickness=0.08 * sm,
                           mat_outer=MAT_STEEL, mat_inner=MAT_CARBON,
                           bolt_coords=((1, 1), (1, 3), (2, 1), (2, 3)), solid_back=True)
    _add_wendigo_palmate_antlers(bm, exp_vec=exp_vec)
    return finalize_part_object("Comp_HeadPlate", bm, col, mats, out_list)


def build_optic_visor(col, mats, out_list):
    bm = bmesh.new()
    sm = S()

    for s in (-1.0, 1.0):
        eye_pts = [
            V(0.22 * s, 2.38, 3.46),
            V(0.32 * s, 2.38, 3.50),
            V(0.41 * s, 2.30, 3.54),
            V(0.49 * s, 2.16, 3.57),
        ]
        eye_rads = [(0.020 * sm, 0.018 * sm), (0.072 * sm, 0.060 * sm),
                    (0.074 * sm, 0.062 * sm), (0.018 * sm, 0.016 * sm)]
        add_lofted_form(bm, eye_pts, eye_rads, mat_idx=MAT_GLOW_RED_EYE, sides=8, smooth=True)

    return finalize_part_object("OpticVisor", bm, col, mats, out_list)


def build_spine_or_reactor_core(col, mats, out_list):
    bm = bmesh.new()
    sm = S()

    # Internal Corrupted-Green Spinal Reactor Core
    add_lofted_form(
        bm, [V(0.0, -0.08, 1.68), V(0.0, 0.14, 2.42), V(0.0, 0.44, 3.12)],
        [(0.24 * sm, 0.18 * sm), (0.38 * sm, 0.28 * sm), (0.26 * sm, 0.20 * sm)],
        mat_idx=MAT_GLOW_GREEN, sides=10, rib_amp=0.14, rib_freq=9.0, smooth=True
    )

    p_bot, p_top = V(0.0, -0.18, 1.72), V(0.0, 0.36, 3.16)
    add_crisp_box(bm, (p_bot + p_top) * 0.5, p_top - p_bot, Vector((0, -1, 0.35)),
                  0.66 * sm, (p_top - p_bot).length, 0.34 * sm, MAT_DARK_ARMOR, top_mat=MAT_CARBON)

    for s in (-1.0, 1.0):
        # Twin Vertical Glowing Crimson-Red Thermal Slots
        add_glowing_inlay_strip(
            bm, V(0.19 * s, -0.22, 1.96), V(0.21 * s, 0.10, 2.86),
            Vector((0.20 * s, -0.92, 0.34)), width=0.078 * sm, height=0.036 * sm, glow_mat=MAT_GLOW_RED_EYE
        )

        # Twin Tall Dorsal Exhaust Chimneys + Vented Heat-Shield Collar Rings!
        v_base = V(0.42 * s, 0.18, 2.84)
        v_dir = Vector((0.32 * s, -0.58, 0.75)).normalized()
        v_top = v_base + v_dir * (0.88 * sm)
        add_lofted_form(bm, [v_base, v_base.lerp(v_top, 0.35), v_base.lerp(v_top, 0.72), v_top],
                        [(0.16 * sm, 0.16 * sm), (0.22 * sm, 0.22 * sm), (0.20 * sm, 0.20 * sm), (0.17 * sm, 0.17 * sm)],
                        mat_idx=MAT_STEEL, sides=8, seg_materials=[MAT_DARK_ARMOR, MAT_STEEL, MAT_DARK_ARMOR],
                        cap_start=False, cap_end=False, smooth=False)
        add_gear_servo_drum(bm, v_top, v_dir, radius=0.172 * sm, width=0.08 * sm,
                            mat_main=MAT_DARK_ARMOR, glow_mat=MAT_GLOW_RED_EYE, teeth=0, bolts=4)

    if TARGET_RIG == "StalkerHound":
        exp_v = V(0.0, -EXPLODED_ARMOR_OFFSET * 0.7, EXPLODED_ARMOR_OFFSET * 0.5)
        nu, nv = 6, 6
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
        add_curved_armor_plate(bm, d_grid, Vector((0, -0.92, 0.38)), thickness=0.078 * sm,
                               carbon_inset_rect=(1, 4, 1, 4),
                               bolt_coords=((1, 1), (1, 4), (4, 1), (4, 4)), solid_back=True)

    part_name = "Comp_ReactorCore" if TARGET_RIG == "ArmoredBehemoth" else "Comp_SpineCore"
    return finalize_part_object(part_name, bm, col, mats, out_list)


def build_back_plate_behemoth_only(col, mats, out_list):
    bm = bmesh.new()
    sm = S()
    exp_v = V(0.0, -EXPLODED_ARMOR_OFFSET * 0.85, EXPLODED_ARMOR_OFFSET * 0.55)

    nu, nv = 7, 7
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
                           carbon_inset_rect=(1, 5, 1, 5), scars=((0.2, 0.2, 0.8, 0.8, 0.8),),
                           bolt_coords=((1, 1), (1, 5), (3, 1), (3, 5), (5, 1), (5, 5)), solid_back=True)
    return finalize_part_object("Comp_BackPlate", bm, col, mats, out_list)


def build_side_armor_plate(col, mats, out_list, is_right=False):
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
            ang = 0.22 + v * 1.36
            rx = 0.56 + 0.22 * dome
            rz = 0.68 + 0.18 * dome
            px = (sh_pt.x / sm) + s * (-0.18 + rx * math.sin(ang))
            pz = (sh_pt.z / sm) - 0.14 + rz * math.cos(ang)
            row.append(V(px, y, pz) + exp_vec)
        grid.append(row)

    scars = ((0.16, 0.20, 0.82, 0.80, 0.86), (0.35, 0.14, 0.78, 0.48, 0.64)) if is_right else \
            ((0.22, 0.78, 0.82, 0.22, 0.84),)
    add_curved_armor_plate(
        bm, grid, Vector((s, 0.0, 0.48)), thickness=0.090 * sm,
        seam_rows=(nu // 2,), rib_rows=(nu // 3,),
        carbon_inset_rect=(1, nu - 2, 1, nv - 2),
        scars=scars,
        bolt_coords=((1, 1), (1, nv - 2), (nu // 2, 1), (nu // 2, nv - 2), (nu - 2, 1), (nu - 2, nv - 2)),
        solid_back=True
    )

    # Secondary Layered Lower Pauldron Tier + Shoulder Guard Spike
    p_grid = []
    for i in range(5):
        u = i / 4.0
        y = (sh_pt.y / sm) - 0.44 + u * 0.90
        row = []
        for j in range(5):
            v = j / 4.0
            ang = 0.65 + v * 0.92
            px = (sh_pt.x / sm) + s * (-0.08 + 0.72 * math.sin(ang))
            pz = (sh_pt.z / sm) - 0.22 + 0.72 * math.cos(ang)
            row.append(V(px, y, pz) + exp_vec * 1.15)
        p_grid.append(row)
    add_curved_armor_plate(bm, p_grid, Vector((s, 0.05, 0.35)), thickness=0.074 * sm,
                           seam_rows=(2,), bolt_coords=((1, 1), (1, 3), (3, 1), (3, 3)), solid_back=True)

    # Jagged Steel Pauldron Ridge Spur
    add_razor_spike(bm, sh_pt + V(0.54 * s, -0.05, 0.42) + exp_vec,
                    Vector((0.68 * s, -0.35, 0.64)), Vector((0.2 * s, -0.4, 0.85)),
                    0.34 * sm, 0.068 * sm, 0.088 * sm, MAT_DARK_ARMOR, segs=3, sides=4)

    if TARGET_RIG == "ArmoredBehemoth":
        name = "Comp_FrontRightPlate" if is_right else "Comp_FrontLeftPlate"
    else:
        name = "Comp_RightArmorPlate" if is_right else "Comp_LeftArmorPlate"
    return finalize_part_object(name, bm, col, mats, out_list)


def build_acid_sac(col, mats, out_list):
    bm = bmesh.new()
    sm = S()
    out_dir = Vector((0.0, -0.94, 0.34)).normalized()

    rim_pts = [V(0.0, -0.18, 1.18), V(0.0, -0.26, 0.62), V(0.0, -0.30, 0.06)]
    add_lofted_form(bm, rim_pts, [(0.46 * sm, 0.16 * sm), (0.80 * sm, 0.24 * sm), (0.42 * sm, 0.14 * sm)],
                    mat_idx=MAT_STEEL, sides=10, squareness=0.52, end_mat_idx=MAT_DARK_GORE, smooth=False)

    for s in (-1.0, 1.0):
        add_bio_dome_lobe(
            bm, V(0.36 * s, -0.48, 0.64),
            rx=0.42 * sm, ry=0.48 * sm, rz=0.46 * sm, up_dir=out_dir,
            rings_n=6, segs=CFG['sac_sides'], mat_idx=MAT_GLOW_GREEN, boil_amp=0.12
        )
        # Secondary erupting toxic pustule blisters
        add_bio_dome_lobe(
            bm, V(0.56 * s, -0.72, 0.84),
            rx=0.14 * sm, ry=0.15 * sm, rz=0.16 * sm, up_dir=Vector((0.35 * s, -0.85, 0.38)),
            rings_n=4, segs=8, mat_idx=MAT_GLOW_GREEN, boil_amp=0.06
        )

    add_bio_dome_lobe(
        bm, V(0.0, -0.56, 0.72),
        rx=0.44 * sm, ry=0.48 * sm, rz=0.44 * sm, up_dir=out_dir,
        rings_n=5, segs=CFG['sac_sides'], mat_idx=MAT_GLOW_GREEN, boil_amp=0.09
    )

    for z_st in (0.36, 0.64, 0.92):
        strap_pts = [
            V(-0.74, -0.18, z_st), V(-0.56, -0.80, z_st + 0.08),
            V( 0.00, -1.00, z_st + 0.12),
            V( 0.56, -0.80, z_st + 0.08), V( 0.74, -0.18, z_st),
        ]
        add_lofted_form(bm, strap_pts, [(0.050 * sm, 0.028 * sm)] * 5,
                        mat_idx=MAT_DARK_ARMOR, sides=4, squareness=0.72, cap_start=False, cap_end=False, smooth=False)

    return finalize_part_object("Comp_AcidSac", bm, col, mats, out_list)


def build_abomination_tail(col, mats, out_list):
    bm = bmesh.new()
    sm = S()
    base = JOINTS["TailJoint"]

    add_gear_servo_drum(bm, base, Vector((0.0, -0.75, -0.66)), radius=0.25 * sm, width=0.22 * sm,
                        mat_main=MAT_STEEL, glow_mat=MAT_DARK_ARMOR, bolts=4)

    stub_end = base + V(0.0, -0.44, -0.48)
    add_lofted_form(bm, [base, stub_end], [(0.19 * sm, 0.19 * sm), (0.14 * sm, 0.14 * sm)],
                    mat_idx=MAT_DARK_ARMOR, sides=8, rib_amp=0.16, rib_freq=7.0, smooth=False)

    n_splines = CFG['splines']
    for w_i in range(n_splines):
        ang = (2.0 * math.pi * w_i) / n_splines + 0.25
        ca, sa = math.cos(ang), math.sin(ang)
        reach = (1.58 + (w_i % 3) * 0.28) * sm
        spread = (0.28 + (w_i % 3) * 0.12) * sm
        ctrl = [
            stub_end,
            stub_end + Vector((ca * spread * 0.38, -reach * 0.34, -reach * 0.42 + sa * spread * 0.20)),
            stub_end + Vector((ca * spread * 0.88, -reach * 0.72, -reach * 0.82 + sa * spread * 0.40)),
            stub_end + Vector((ca * spread * 1.16, -reach * 1.06, -reach * 0.96 + sa * spread * 0.30)),
        ]
        pts = catmull_rom_chain(ctrl, subdivisions=2)
        rw = (0.036 if w_i % 2 == 0 else 0.026) * sm
        rads = [(max(0.004 * sm, rw * ((1.0 - idx / (len(pts) - 1)) ** 0.72)),
                 max(0.004 * sm, rw * ((1.0 - idx / (len(pts) - 1)) ** 0.72))) for idx in range(len(pts))]
        m_sp = MAT_FLESH if (w_i % 4 == 0) else MAT_CABLE
        add_lofted_form(bm, pts, rads, mat_idx=m_sp, sides=5,
                        cap_start=False, taper_to_tip=True, smooth=True)

        if w_i % 3 == 0:
            tip_d = (pts[-1] - pts[-2]).normalized()
            add_lofted_form(bm, [pts[-1], pts[-1] + tip_d * (0.15 * sm)],
                            [(rw * 0.9, rw * 0.9), (0.002 * sm, 0.002 * sm)],
                            mat_idx=MAT_GLOW_GREEN, sides=4, cap_start=False, taper_to_tip=True, smooth=True)

    return finalize_part_object("Tail", bm, col, mats, out_list)


def build_long_wendigo_upper_arm(col, mats, out_list, arm_key):
    bm = bmesh.new()
    sm = S()
    sh, elb = JOINTS[arm_key]["Hip"], JOINTS[arm_key]["Knee"]
    s = 1.0 if sh.x > 0 else -1.0

    # Long Exposed Carbon-Fiber Humerus Bone Shaft + Flared Elbow Condyle
    add_crisp_box(bm, (sh + elb) * 0.5, elb - sh, Vector((1, 0, 0)),
                  0.17 * sm, (elb - sh).length * 0.94, 0.17 * sm, MAT_CARBON)

    add_muscle_bundle(bm, sh, elb, V( 0.09 * s,  0.16, 0.04), 0.23 * sm, 0.26 * sm)
    add_muscle_bundle(bm, sh, elb, V( 0.12 * s, -0.16, 0.02), 0.20 * sm, 0.23 * sm)
    add_muscle_bundle(bm, sh, elb, V(-0.08 * s,  0.04, 0.02), 0.16 * sm, 0.18 * sm, mat_idx=MAT_DARK_GORE)

    nu, nv = 6, 5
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
    add_curved_armor_plate(bm, grid, Vector((s, 0.10, 0.05)), thickness=0.052 * sm,
                           seam_rows=(2, 4), scars=((0.15, 0.20, 0.85, 0.80, 0.78),),
                           bolt_coords=((1, 1), (1, 3), (4, 1), (4, 3)), solid_back=False)

    add_gear_servo_drum(bm, sh, Vector((s, 0.0, 0.0)), radius=0.26 * sm, width=0.26 * sm,
                        mat_main=MAT_STEEL, glow_mat=MAT_DARK_ARMOR, bolts=4)
    add_hydraulic_piston(bm, sh + V(0.18 * s, -0.18, -0.14), elb + V(0.16 * s, -0.16, 0.18),
                         radius=0.045 * sm, with_spring=True)

    # Twin Wicked Jagged Bone Olecranon Elbow Spurs
    add_razor_spike(bm, elb + V(0.04 * s, -0.14, 0.04), Vector((0.18 * s, -0.88, -0.42)),
                    Vector((0.0, -0.5, 0.85)), length=0.44 * sm, rx_base=0.064 * sm, rz_base=0.084 * sm,
                    mat_idx=MAT_BONE, segs=4, sides=4)
    add_razor_spike(bm, elb + V(0.10 * s, -0.10, 0.22), Vector((0.28 * s, -0.84, 0.44)),
                    Vector((0.0, -0.4, 0.90)), length=0.28 * sm, rx_base=0.046 * sm, rz_base=0.058 * sm,
                    mat_idx=MAT_BONE, segs=3, sides=4)

    return finalize_part_object(f"{arm_key}_UpperLeg", bm, col, mats, out_list)


def build_long_wendigo_forearm(col, mats, out_list, arm_key):
    bm = bmesh.new()
    sm = S()
    elb, wrs = JOINTS[arm_key]["Knee"], JOINTS[arm_key]["Ankle"]
    s = 1.0 if elb.x > 0 else -1.0
    f_dir = (wrs - elb).normalized()
    u_ortho, v_ortho = safe_ortho(f_dir)

    add_gear_servo_drum(bm, elb, Vector((s, 0.0, 0.0)), radius=0.20 * sm, width=0.24 * sm,
                        mat_main=MAT_STEEL, glow_mat=MAT_DARK_ARMOR, teeth=0, bolts=4)

    for off_mul in (-0.075, 0.075):
        p0 = elb + v_ortho * (off_mul * sm)
        p1 = wrs + v_ortho * (off_mul * 0.82 * sm)
        add_crisp_box(bm, (p0 + p1) * 0.5, p1 - p0, u_ortho,
                      0.095 * sm, (p1 - p0).length * 0.95, 0.095 * sm, MAT_CARBON)

    add_muscle_bundle(bm, elb, wrs, V(-0.04 * s, -0.10, 0.04), 0.145 * sm, 0.165 * sm)
    add_muscle_bundle(bm, elb, wrs, V( 0.06 * s,  0.08, 0.02), 0.115 * sm, 0.130 * sm, mat_idx=MAT_DARK_GORE)

    add_hydraulic_piston(bm, elb + V(0.14 * s, -0.16, -0.10), wrs + V(0.12 * s, -0.14, 0.16),
                         radius=0.042 * sm, with_spring=True)
    add_cable_or_conduit(bm, [
        elb + V(0.06 * s, -0.18, -0.05),
        elb.lerp(wrs, 0.48) + V(0.16 * s, -0.26, -0.04),
        wrs + V(0.05 * s, -0.14, 0.06),
    ], radius=0.032 * sm, mat_idx=MAT_CABLE, ribs=True, collar_mat=MAT_STEEL)

    # Outer Vambrace Steel Splint + 3 Serrated Bone Ulna Spurs along Forearm Edge!
    nu, nv = 6, 5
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
    add_curved_armor_plate(bm, grid, Vector((s, 0.25, 0.1)), thickness=0.048 * sm,
                           seam_rows=(2, 4), bolt_coords=((1, 1), (1, 3), (4, 2)), solid_back=False)

    for sp_t in (0.30, 0.54, 0.76):
        sp_p = elb.lerp(wrs, sp_t) + V(0.12 * s, -0.10, 0.0)
        add_razor_spike(bm, sp_p, Vector((0.36 * s, -0.78, 0.48)), Vector((0.1 * s, -0.4, 0.85)),
                        (0.24 - 0.05 * sp_t) * sm, 0.040 * sm, 0.052 * sm, MAT_BONE, segs=3, sides=4)

    return finalize_part_object(f"{arm_key}_LowerLeg", bm, col, mats, out_list)


def build_long_wendigo_claw_hand(col, mats, out_list, arm_key):
    bm = bmesh.new()
    sm = S()
    wrs = JOINTS[arm_key]["Ankle"]
    s = 1.0 if wrs.x > 0 else -1.0

    add_gear_servo_drum(bm, wrs, Vector((s, 0.0, 0.0)), radius=0.150 * sm, width=0.20 * sm,
                        mat_main=MAT_STEEL, glow_mat=MAT_DARK_ARMOR, teeth=0, bolts=4)

    palm_end = wrs + V(0.02 * s, 0.18, -0.44)
    add_lofted_form(bm, [wrs, palm_end], [(0.13 * sm, 0.10 * sm), (0.24 * sm, 0.09 * sm)],
                    mat_idx=MAT_DARK_ARMOR, sides=8, squareness=0.55, smooth=False)
    add_crisp_box(bm, (wrs + palm_end) * 0.5 + V(0.04 * s, 0.05, 0.0), palm_end - wrs, Vector((s, 0.3, 0)),
                  0.07 * sm, (palm_end - wrs).length * 0.88, 0.26 * sm, MAT_STEEL)

    # 4 Extra-Long Articulated 3-Phalanx Wendigo Rake Fingers + Knuckle Nodes + Scythe Talons!
    finger_specs = [
        (-0.19, 0.16, 0.90),
        (-0.06, 0.24, 1.08),
        ( 0.07, 0.24, 1.05),
        ( 0.20, 0.14, 0.86),
    ]
    fsides = CFG['finger_sides']
    for fx, fy, l_mul in finger_specs:
        k0 = palm_end + V(fx * 0.72, fy * 0.22, 0.02)
        k1 = palm_end + V(fx * 1.05 + 0.06 * s, fy * 0.82, -0.34 * l_mul)
        k2 = palm_end + V(fx * 0.95 + 0.02 * s, fy * 0.98, -0.66 * l_mul)

        # Exposed dorsal metacarpal tendon running from wrist to knuckle
        add_lofted_form(bm, [wrs + V(fx * 0.42, 0.04, -0.04), k0],
                        [(0.022 * sm, 0.020 * sm), (0.028 * sm, 0.024 * sm)],
                        mat_idx=MAT_BONE, sides=4, cap_start=False, cap_end=False, smooth=False)

        # Knobby Finger Joint Nodes
        add_gear_servo_drum(bm, k1, Vector((1.0, 0.0, 0.0)), radius=0.052 * sm, width=0.075 * sm,
                            mat_main=MAT_DARK_ARMOR, glow_mat=MAT_BONE, teeth=0)

        add_lofted_form(
            bm, [k0, k1, k2],
            [(0.052 * sm, 0.048 * sm), (0.048 * sm, 0.046 * sm), (0.040 * sm, 0.038 * sm)],
            mat_idx=MAT_BONE, sides=fsides, squareness=0.40,
            seg_materials=[MAT_DARK_ARMOR, MAT_BONE], cap_start=False, smooth=False
        )
        add_razor_spike(
            bm, k2,
            Vector((-0.14 * s + fx * 0.25, 0.22, -0.96)),
            Vector((-0.45 * s, -0.55, -0.50)),
            length=0.62 * l_mul * sm, rx_base=0.044 * sm, rz_base=0.060 * sm,
            mat_idx=MAT_BONE, segs=4, sides=fsides
        )

    th_0 = wrs.lerp(palm_end, 0.55) + V(-0.18 * s, 0.14, -0.04)
    th_1 = th_0 + V(-0.16 * s, 0.24, -0.30)
    add_lofted_form(bm, [th_0, th_1], [(0.054 * sm, 0.050 * sm), (0.042 * sm, 0.040 * sm)],
                    mat_idx=MAT_BONE, sides=fsides, cap_start=False, smooth=False)
    add_razor_spike(bm, th_1, Vector((-0.20 * s, 0.36, -0.90)), Vector((0.55 * s, -0.35, -0.50)),
                    length=0.48 * sm, rx_base=0.042 * sm, rz_base=0.056 * sm, mat_idx=MAT_BONE, segs=4, sides=fsides)

    return finalize_part_object(f"{arm_key}_Foot", bm, col, mats, out_list)


def build_long_bipedal_thigh(col, mats, out_list, leg_key):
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

    nu, nv = 6, 5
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
    add_curved_armor_plate(bm, grid, Vector((s, 0.20, 0.1)), thickness=0.058 * sm,
                           seam_rows=(2, 4), scars=((0.15, 0.20, 0.85, 0.80, 0.78),),
                           bolt_coords=((1, 1), (1, 3), (4, 1), (4, 3)), solid_back=False)

    add_gear_servo_drum(bm, hip, Vector((s, 0.0, 0.0)), radius=0.27 * sm, width=0.26 * sm,
                        mat_main=MAT_STEEL, glow_mat=MAT_DARK_ARMOR, bolts=4)
    add_hydraulic_piston(bm, hip + V(0.18 * s, 0.22, -0.12), knee + V(0.16 * s, 0.18, 0.14),
                         radius=0.048 * sm, with_spring=True)

    return finalize_part_object(f"{leg_key}_UpperLeg", bm, col, mats, out_list)


def build_long_bipedal_shin(col, mats, out_list, leg_key):
    bm = bmesh.new()
    sm = S()
    knee, ankle = JOINTS[leg_key]["Knee"], JOINTS[leg_key]["Ankle"]
    s = 1.0 if knee.x > 0 else -1.0

    add_gear_servo_drum(bm, knee, Vector((s, 0.0, 0.0)), radius=0.21 * sm, width=0.24 * sm,
                        mat_main=MAT_STEEL, glow_mat=MAT_DARK_ARMOR, teeth=0, bolts=4)

    # Armored Spiked Patella Knee-Cap Guard + Bolt
    add_crisp_box(bm, knee + V(0.0, 0.14, 0.02), Vector((0, 0.94, 0.34)), Vector((0, 0.34, -0.94)),
                  0.24 * sm, 0.14 * sm, 0.26 * sm, MAT_STEEL)
    add_razor_spike(bm, knee + V(0.0, 0.18, 0.04), Vector((0.0, 0.94, 0.34)), Vector((0.0, 0.5, 0.85)),
                    length=0.38 * sm, rx_base=0.084 * sm, rz_base=0.098 * sm, mat_idx=MAT_STEEL, segs=4, sides=4)

    for y_off in (-0.07, 0.08):
        p0 = knee + V(0.0, y_off, 0.0)
        p1 = ankle + V(0.0, y_off * 0.82, 0.0)
        add_crisp_box(bm, (p0 + p1) * 0.5, p1 - p0, Vector((1, 0, 0)),
                      0.115 * sm, (p1 - p0).length * 0.94, 0.105 * sm, MAT_CARBON)

    add_muscle_bundle(bm, knee, ankle, V(-0.04 * s, 0.06, 0.04), 0.15 * sm, 0.17 * sm)

    knee_clevis = knee + V(0.0, -0.36, -0.06)
    heel_clevis = ankle + V(0.0, -0.38,  0.08)
    add_crisp_box(bm, (knee + knee_clevis) * 0.5, knee_clevis - knee, Vector((0, 0, 1)),
                  0.15 * sm, (knee_clevis - knee).length, 0.11 * sm, MAT_DARK_ARMOR)
    add_crisp_box(bm, (ankle + heel_clevis) * 0.5, heel_clevis - ankle, Vector((0, 0, 1)),
                  0.15 * sm, (heel_clevis - ankle).length, 0.11 * sm, MAT_DARK_ARMOR)

    add_hydraulic_piston(bm, knee + V(0.17 * s, -0.14, -0.08), ankle + V(0.16 * s, -0.12, 0.10),
                         radius=0.045 * sm, with_spring=True)

    nu, nv = 6, 5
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
    add_curved_armor_plate(bm, grid, Vector((0.3 * s, 1.0, 0.0)), thickness=0.050 * sm,
                           seam_rows=(2, 4), bolt_coords=((1, 1), (1, 3), (4, 2)), solid_back=False)

    return finalize_part_object(f"{leg_key}_LowerLeg", bm, col, mats, out_list)


def build_hind_leg_tendon(col, mats, out_list, is_right=False):
    bm = bmesh.new()
    sm = S()
    leg_key = "RR" if is_right else "RL"
    knee, ankle = JOINTS[leg_key]["Knee"], JOINTS[leg_key]["Ankle"]

    p_top = knee + V(0.0, -0.40, -0.06)
    p_bot = ankle + V(0.0, -0.42,  0.08)
    t_dir = (p_bot - p_top).normalized()

    add_crisp_box(bm, p_top + t_dir * (0.06 * sm), t_dir, Vector((0, -1, 0)), 0.26 * sm, 0.12 * sm, 0.19 * sm, MAT_DARK_ARMOR)
    add_crisp_box(bm, p_bot - t_dir * (0.06 * sm), t_dir, Vector((0, -1, 0)), 0.24 * sm, 0.12 * sm, 0.17 * sm, MAT_DARK_ARMOR)

    core_pts = [p_top.lerp(p_bot, k / 8.0) for k in range(9)]
    core_rads = [((0.075 * sm, 0.085 * sm) if k in (0, 8) else ((0.110 * sm, 0.122 * sm) if k % 2 == 1 else (0.082 * sm, 0.092 * sm)))
                 for k in range(9)]
    add_lofted_form(bm, core_pts, core_rads, mat_idx=MAT_GLOW_GREEN, sides=8,
                    cap_start=False, cap_end=False, smooth=True)

    for x_off in (-0.11, 0.11):
        add_muscle_bundle(
            bm,
            p_top + V(x_off * 0.85, 0.02, -0.04),
            p_bot + V(x_off * 0.75, 0.02,  0.04),
            V(x_off * 0.32, -0.08, 0.0),
            rx_mid=0.052 * sm, rz_mid=0.062 * sm, mat_idx=MAT_GLOW_GREEN
        )

    for ring_t in (0.32, 0.68):
        add_crisp_box(bm, p_top.lerp(p_bot, ring_t), t_dir, Vector((0, -1, 0)),
                      0.27 * sm, 0.075 * sm, 0.19 * sm, MAT_CARBON)

    name = "Comp_RightLegTendon" if is_right else "Comp_LeftLegTendon"
    return finalize_part_object(name, bm, col, mats, out_list)


def build_bipedal_wendigo_foot(col, mats, out_list, leg_key):
    bm = bmesh.new()
    sm = S()
    ankle = JOINTS[leg_key]["Ankle"]
    s = 1.0 if ankle.x > 0 else -1.0
    ground_z = JOINTS["GroundZ"]

    add_gear_servo_drum(bm, ankle, Vector((s, 0.0, 0.0)), radius=0.165 * sm, width=0.22 * sm,
                        mat_main=MAT_STEEL, glow_mat=MAT_DARK_ARMOR, teeth=0, bolts=4)

    ball_y = ankle.y + 0.62 * sm
    ball_center = Vector((ankle.x, ball_y, ground_z + 0.16 * sm))
    add_lofted_form(bm, [ankle, ball_center], [(0.16 * sm, 0.14 * sm), (0.26 * sm, 0.12 * sm)],
                    mat_idx=MAT_STEEL, sides=8, squareness=0.58, smooth=False)
    add_hydraulic_piston(bm, ankle + V(0.0, 0.12, 0.08), ball_center + V(0.0, 0.08, 0.08), radius=0.032 * sm)

    add_crisp_box(bm, Vector((ankle.x, ball_y - 0.12 * sm, ground_z + 0.055 * sm)),
                  Vector((0, 1, 0)), Vector((0, 0, 1)), 0.45 * sm, 0.58 * sm, 0.09 * sm, MAT_CARBON)

    # Dual Rear Stabilizing Heel Spur Talons
    heel_base = Vector((ankle.x, ball_y - 0.36 * sm, ground_z + 0.12 * sm))
    add_razor_spike(bm, heel_base, Vector((0.0, -0.94, -0.28)), Vector((0.0, -0.3, -0.6)),
                    length=0.46 * sm, rx_base=0.060 * sm, rz_base=0.074 * sm, mat_idx=MAT_BONE, segs=4, sides=4)
    add_razor_spike(bm, ankle + V(0.0, -0.14, -0.06), Vector((0.0, -0.88, -0.46)), Vector((0.0, -0.3, -0.7)),
                    length=0.28 * sm, rx_base=0.044 * sm, rz_base=0.054 * sm, mat_idx=MAT_BONE, segs=3, sides=4)

    spread_x = [-0.28, -0.095, 0.095, 0.28]
    reach_y  = [ 0.44,  0.59,  0.59,  0.44]
    fsides = CFG['finger_sides']
    for tx, ty in zip(spread_x, reach_y):
        dx, dy = tx * sm, ty * sm
        k_base = ball_center + Vector((dx * 0.68, 0.08 * sm, -0.01 * sm))
        k_arch = Vector((ankle.x + dx * 0.90, ball_y + dy * 0.56, ground_z + 0.19 * sm))
        k_tip  = Vector((ankle.x + dx,        ball_y + dy,        ground_z + 0.085 * sm))

        add_gear_servo_drum(bm, k_arch, Vector((1.0, 0.0, 0.0)), radius=0.054 * sm, width=0.082 * sm,
                            mat_main=MAT_DARK_ARMOR, glow_mat=MAT_BONE, teeth=0)
        add_lofted_form(bm, [k_base, k_arch, k_tip],
                        [(0.058 * sm, 0.054 * sm), (0.062 * sm, 0.056 * sm), (0.048 * sm, 0.044 * sm)],
                        mat_idx=MAT_BONE, sides=fsides, squareness=0.44,
                        seg_materials=[MAT_DARK_ARMOR, MAT_BONE], cap_start=False, smooth=False)

        add_razor_spike(
            bm, k_tip + Vector((0.0, 0.01 * sm, 0.005 * sm)),
            Vector((tx * 0.18, 0.95, -0.24)),
            Vector((0.0, -0.15, -0.58)),
            length=0.36 * sm, rx_base=0.050 * sm, rz_base=0.066 * sm,
            mat_idx=MAT_BONE, segs=4, sides=fsides
        )

    for v in bm.verts:
        if v.co.z < ground_z:
            v.co.z = ground_z

    return finalize_part_object(f"{leg_key}_Foot", bm, col, mats, out_list)


# ==============================================================================
# TRUE 2K (2048x2048) PBR ATLAS UNWRAPPER & CYCLES TEXTURE BAKER
# ==============================================================================
def resolve_export_dir() -> str:
    if CUSTOM_OUT_DIR.strip():
        out_dir = os.path.abspath(CUSTOM_OUT_DIR.strip())
    elif "__file__" in globals() and os.path.isfile(globals()["__file__"]):
        out_dir = os.path.join(os.path.dirname(os.path.abspath(globals()["__file__"])), "WendigoV7_2K_Export")
    elif bpy.data.filepath:
        out_dir = os.path.join(os.path.dirname(bpy.data.filepath), "WendigoV7_2K_Export")
    else:
        out_dir = os.path.join(os.path.expanduser("~"), "Desktop", "WendigoV7_2K_Export")
    os.makedirs(out_dir, exist_ok=True)
    return out_dir


def unwrap_shared_2k_atlas(created_objs):
    """Packs seluruh 23/25 part ke dalam 1 UV Atlas 0..1 non-overlapping siap bake 2048x2048."""
    if bpy.context.mode != 'OBJECT':
        try:
            bpy.ops.object.mode_set(mode='OBJECT')
        except Exception:
            pass
    bpy.ops.object.select_all(action='DESELECT')
    for obj in created_objs:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = created_objs[0]

    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    try:
        bpy.ops.uv.smart_project(angle_limit=math.radians(66.0), island_margin=0.004, area_weight=1.0, correct_aspect=True)
    except Exception:
        bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.004)
    try:
        bpy.ops.uv.pack_islands(margin=0.0035, rotate=True)
    except Exception:
        pass
    bpy.ops.object.mode_set(mode='OBJECT')
    print(f"  [UV ATLAS OK] Packed {len(created_objs)} MeshParts into shared 0..1 2K UV Atlas.")


def _configure_cycles_for_bake(scene, samples: int):
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = samples
    scene.cycles.use_adaptive_sampling = False
    scene.cycles.use_denoising = False
    scene.cycles.max_bounces = 2
    scene.render.bake.margin = BAKE_MARGIN_PX
    scene.render.bake.use_clear = False
    scene.render.bake.use_selected_to_active = False

    if TRY_GPU_BAKE:
        try:
            prefs = bpy.context.preferences.addons["cycles"].preferences
            for backend in ("OPTIX", "CUDA", "HIP", "METAL", "ONEAPI"):
                try:
                    prefs.compute_device_type = backend
                    prefs.get_devices()
                    found = False
                    for dev in prefs.devices:
                        if dev.type == backend:
                            dev.use = True
                            found = True
                    if found:
                        scene.cycles.device = 'GPU'
                        break
                except Exception:
                    continue
        except Exception:
            pass


def _create_bake_image(name: str, width: int, height: int, is_data: bool = False):
    if name in bpy.data.images:
        bpy.data.images.remove(bpy.data.images[name], do_unlink=True)
    img = bpy.data.images.new(name=name, width=width, height=height, alpha=False, float_buffer=False)
    try:
        img.colorspace_settings.name = 'Non-Color' if is_data else 'sRGB'
    except Exception:
        pass
    if is_data and "Normal" in name:
        # Neutral OpenGL tangent normal (0.5, 0.5, 1.0)
        img.generated_color = (0.5, 0.5, 1.0, 1.0)
    else:
        img.generated_color = (0.0, 0.0, 0.0, 1.0)
    return img


def _set_active_bake_image_on_mats(mats, img):
    temp_nodes = []
    for m in mats:
        nt = m.node_tree
        tex = nt.nodes.get("_TMP_BAKE_TARGET")
        if tex is None:
            tex = nt.nodes.new('ShaderNodeTexImage')
            tex.name = "_TMP_BAKE_TARGET"
            tex.location = (960, -320)
        tex.image = img
        for n in nt.nodes:
            n.select = False
        tex.select = True
        nt.nodes.active = tex
        temp_nodes.append((m, tex))
    return temp_nodes


def _reroute_socket_to_emission(mats, socket_name: str, default_rgb=(0.0, 0.0, 0.0, 1.0)):
    """
    Temporarily pipes a Principled BSDF input (Base Color / Roughness / Metallic) into an
    Emission shader so Cycles bakes pure metallic-safe Albedo, Metallic, and Roughness maps
    with ZERO black-metal artifacts!
    """
    saved_links = []
    for m in mats:
        nt = m.node_tree
        out = next((n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL'), None)
        bsdf = next((n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'), None)
        if not out or not bsdf:
            continue
        orig_from = out.inputs['Surface'].links[0].from_socket if out.inputs['Surface'].is_linked else None
        em = nt.nodes.new('ShaderNodeEmission')
        em.name = "_TMP_BAKE_EMIT"
        em.location = (660, 260)
        em.inputs['Strength'].default_value = 1.0

        sock = bsdf.inputs.get(socket_name)
        if sock is not None and sock.is_linked:
            nt.links.new(sock.links[0].from_socket, em.inputs['Color'])
        elif sock is not None:
            val = sock.default_value
            if isinstance(val, (float, int)):
                em.inputs['Color'].default_value = (float(val), float(val), float(val), 1.0)
            else:
                em.inputs['Color'].default_value = tuple(val)
        else:
            em.inputs['Color'].default_value = default_rgb

        nt.links.new(em.outputs['Emission'], out.inputs['Surface'])
        saved_links.append((m, out, orig_from, em))
    return saved_links


def _restore_emission_reroute(saved_links):
    for m, out, orig_from, em in saved_links:
        nt = m.node_tree
        if orig_from is not None:
            nt.links.new(orig_from, out.inputs['Surface'])
        if em and em.name in nt.nodes:
            nt.nodes.remove(em)


def bake_all_2k_pbr_maps(created_objs, mats, asset_name: str, out_dir: str):
    """
    Bakes 5 peta 2048x2048 PBR (Color, Normal OpenGL +Y, Roughness, Metalness, Emissive)
    seluruh 23/25 MeshPart ke folder output.
    """
    scene = bpy.context.scene
    orig_engine = scene.render.engine
    orig_samples = scene.cycles.samples if hasattr(scene, "cycles") else 32
    orig_vt = scene.view_settings.view_transform

    # Pastikan hasil bake PNG linear/sRGB murni tanpa double AgX tonemap
    scene.view_settings.view_transform = 'Standard'
    try:
        scene.view_settings.look = 'None'
    except Exception:
        pass

    bpy.ops.object.select_all(action='DESELECT')
    for obj in created_objs:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = created_objs[0]

    sz = TEXTURE_SIZE
    baked_paths = {}

    passes = [
        ("Color",     False, BAKE_SAMPLES_ALBEDO, "REROUTE", "Base Color"),
        ("Normal",    True,  BAKE_SAMPLES_DATA,   "NORMAL",  None),
        ("Roughness", True,  BAKE_SAMPLES_DATA,   "REROUTE", "Roughness"),
        ("Metalness", True,  BAKE_SAMPLES_DATA,   "REROUTE", "Metallic"),
        ("Emissive",  False, BAKE_SAMPLES_DATA,   "EMIT",    None),
    ]

    print(f"\n[2K PBR BAKER] Starting {sz}x{sz} bake for {len(created_objs)} parts -> {out_dir}", flush=True)
    for tag, is_data, smp, mode, sock_name in passes:
        img = _create_bake_image(f"{asset_name}_2K_{tag}", sz, sz, is_data=is_data)
        _set_active_bake_image_on_mats(mats, img)
        _configure_cycles_for_bake(scene, smp)

        saved = []
        try:
            if mode == "REROUTE":
                saved = _reroute_socket_to_emission(mats, sock_name)
                bpy.ops.object.bake(type='EMIT', use_clear=True)
            elif mode == "NORMAL":
                # OpenGL +Y tangent normal map (standar Roblox Studio SurfaceAppearance)
                bpy.ops.object.bake(
                    type='NORMAL',
                    normal_space='TANGENT',
                    normal_r='POS_X', normal_g='POS_Y', normal_b='POS_Z',
                    use_clear=True
                )
            elif mode == "EMIT":
                # Normalize Emission Strength to 1.0 during 8-bit PNG bake so green/red colors stay rich (no white clip!)
                saved_em = []
                for m in mats:
                    bsdf = next((n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'), None)
                    if bsdf and "Emission Strength" in bsdf.inputs:
                        es = bsdf.inputs["Emission Strength"]
                        if not es.is_linked and es.default_value > 1.0:
                            saved_em.append((es, es.default_value))
                            es.default_value = 1.0
                try:
                    bpy.ops.object.bake(type='EMIT', use_clear=True)
                finally:
                    for es, orig_val in saved_em:
                        es.default_value = orig_val
        finally:
            if saved:
                _restore_emission_reroute(saved)

        out_png = os.path.join(out_dir, f"{asset_name}_2K_{tag}.png")
        img.filepath_raw = out_png
        img.file_format = 'PNG'
        img.save()
        baked_paths[tag] = out_png
        print(f"  [BAKED {sz}x{sz}] {os.path.basename(out_png)}", flush=True)

    # Cleanup temporary bake target nodes
    for m in mats:
        tn = m.node_tree.nodes.get("_TMP_BAKE_TARGET")
        if tn:
            m.node_tree.nodes.remove(tn)

    scene.render.engine = orig_engine
    if hasattr(scene, "cycles"):
        scene.cycles.samples = orig_samples
    scene.view_settings.view_transform = orig_vt

    return baked_paths


def build_baked_2k_pbr_material(asset_name: str, baked_paths: dict):
    mat_name = f"{asset_name}_Baked2K_PBR"
    if mat_name in bpy.data.materials:
        bpy.data.materials.remove(bpy.data.materials[mat_name], do_unlink=True)
    mat = bpy.data.materials.new(mat_name)
    if hasattr(mat, "use_nodes"):
        mat.use_nodes = True
    N, L = mat.node_tree.nodes, mat.node_tree.links
    N.clear()

    out = N.new('ShaderNodeOutputMaterial'); out.location = (640, 0)
    bsdf = N.new('ShaderNodeBsdfPrincipled'); bsdf.location = (280, 0)
    L.new(bsdf.outputs['BSDF'], out.inputs['Surface'])

    def load_tex(tag, loc, is_data=False):
        p = baked_paths.get(tag)
        if not p or not os.path.exists(p):
            return None
        tex = N.new('ShaderNodeTexImage'); tex.location = loc
        img = bpy.data.images.load(p, check_existing=True)
        try:
            img.colorspace_settings.name = 'Non-Color' if is_data else 'sRGB'
        except Exception:
            pass
        tex.image = img
        return tex

    t_col = load_tex("Color",     (-340,  320), False)
    t_met = load_tex("Metalness", (-340,   60), True)
    t_rgh = load_tex("Roughness", (-340, -180), True)
    t_nrm = load_tex("Normal",    (-340, -440), True)
    t_emi = load_tex("Emissive",  (-340, -700), False)

    if t_col:
        L.new(t_col.outputs['Color'], bsdf.inputs['Base Color'])
    if t_met:
        L.new(t_met.outputs['Color'], bsdf.inputs['Metallic'])
    if t_rgh:
        L.new(t_rgh.outputs['Color'], bsdf.inputs['Roughness'])
    if t_nrm:
        nmap = N.new('ShaderNodeNormalMap'); nmap.location = (0, -440)
        nmap.inputs['Strength'].default_value = 1.0
        L.new(t_nrm.outputs['Color'], nmap.inputs['Color'])
        L.new(nmap.outputs['Normal'], bsdf.inputs['Normal'])
    if t_emi:
        for em_nm in ("Emission Color", "Emission"):
            if em_nm in bsdf.inputs:
                L.new(t_emi.outputs['Color'], bsdf.inputs[em_nm])
                set_sock(bsdf, "Emission Strength", 1.8)
                break

    return mat


def export_clean_2k_glb(created_objs, asset_name: str, out_dir: str, baked_mat=None):
    glb_path = os.path.join(out_dir, f"{asset_name}_V7_2K.glb")
    if bpy.context.mode != 'OBJECT':
        try:
            bpy.ops.object.mode_set(mode='OBJECT')
        except Exception:
            pass

    scn = bpy.context.scene
    tmp_col = bpy.data.collections.new("_TMP_GLB_EXPORT")
    scn.collection.children.link(tmp_col)
    use_mat = baked_mat if baked_mat is not None else bpy.data.materials.new(name="MutantBeast_2K_Slot")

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
            dup.data.materials.append(use_mat)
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
            "export_image_format": 'AUTO',
        }
        op(**{k: v for k, v in kw.items() if k in valid_props})
        print(f"  [GLB 2K READY] {glb_path}", flush=True)
    finally:
        for dup in dups:
            me_d = dup.data
            bpy.data.objects.remove(dup, do_unlink=True)
            if me_d and me_d.users == 0:
                bpy.data.meshes.remove(me_d)
        for src, clean_nm in orig_names.items():
            src.name = clean_nm
        bpy.data.collections.remove(tmp_col)
        if baked_mat is None and use_mat.users == 0:
            bpy.data.materials.remove(use_mat, do_unlink=True)
    return glb_path


# ==============================================================================
# STUDIO LIGHTING & PRESENTATION
# ==============================================================================
def setup_biohazard_studio():
    st_name = "MHA_Studio_DoNotExport"
    st_col = bpy.data.collections.get(st_name) or bpy.data.collections.new(st_name)
    if st_name not in bpy.context.scene.collection.children:
        bpy.context.scene.collection.children.link(st_col)

    sm = S()
    e_mul = sm * sm
    lights = [
        ("WWB7_KeyLight",      'AREA', ( 8.5 * sm,  10.5 * sm, 7.5 * sm), 1350.0 * e_mul, (1.00, 0.96, 0.90), 4.5 * sm),
        ("WWB7_ToxicGreenRim", 'AREA', (-8.8 * sm,  -8.5 * sm, 5.5 * sm),  960.0 * e_mul, (0.28, 1.00, 0.22), 4.2 * sm),
        ("WWB7_CrimsonFill",   'AREA', ( 7.5 * sm,   8.5 * sm, 0.5 * sm),  540.0 * e_mul, (1.00, 0.24, 0.16), 4.0 * sm),
        ("WWB7_MoonBackFill",  'AREA', (-8.5 * sm,   7.5 * sm, 1.5 * sm),  420.0 * e_mul, (0.62, 0.74, 0.88), 5.0 * sm),
    ]
    target = V(0.0, 0.65, 0.55)
    for nm, ltype, pos, energy, color, sz in lights:
        ld = bpy.data.lights.new(nm, type=ltype)
        ld.energy = energy; ld.color = color; ld.size = sz
        lo = bpy.data.objects.new(nm, ld); lo.location = Vector(pos)
        lo.rotation_euler = (target - lo.location).to_track_quat('-Z', 'Y').to_euler()
        st_col.objects.link(lo)

    cam_d = bpy.data.cameras.new("WWB7_Camera"); cam_d.lens = 42.0
    cam_o = bpy.data.objects.new("WWB7_Camera", cam_d)
    cam_o.location = Vector((-9.8 * sm, 12.8 * sm, 1.25 * sm))
    cam_o.rotation_euler = (V(0.0, 0.65, 0.45) - cam_o.location).to_track_quat('-Z', 'Y').to_euler()
    st_col.objects.link(cam_o)
    scn = bpy.context.scene
    scn.camera = cam_o

    world = scn.world or bpy.data.worlds.new("WWB7_World")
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
    return f"Vector3.new({v_bl.x:.4f}, {v_bl.z:.4f}, {-v_bl.y:.4f})"


# ==============================================================================
# ENTRY POINT BUILDER + 2K BAKE PIPELINE + ROBLOX RIG AUDITOR
# ==============================================================================
def build_wendigo_walker_bipedal_v7():
    global JOINTS, ASSET_NAME, TARGET_COLLECTION
    JOINTS = RIG_CONFIGS[TARGET_RIG]
    ASSET_NAME = TARGET_RIG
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

    for arm_k in ("FL", "FR"):
        build_long_wendigo_upper_arm(col, mats, created, arm_k)
        build_long_wendigo_forearm(col, mats, created, arm_k)
        build_long_wendigo_claw_hand(col, mats, created, arm_k)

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

    # Pack shared 2K UV Atlas if requested
    if UV_LAYOUT_MODE == 'ATLAS_2K_UNIQUE':
        unwrap_shared_2k_atlas(created)

    out_dir = resolve_export_dir()
    baked_mat = None
    if BAKE_2K_PBR_TEXTURES:
        if UV_LAYOUT_MODE != 'ATLAS_2K_UNIQUE':
            print("  [NOTE] Mengaktifkan ATLAS_2K_UNIQUE UV pack otomatis sebelum 2K bake...")
            unwrap_shared_2k_atlas(created)
        baked_paths = bake_all_2k_pbr_maps(created, mats, ASSET_NAME, out_dir)
        baked_mat = build_baked_2k_pbr_material(ASSET_NAME, baked_paths)
        if APPLY_BAKED_2K_TO_VIEWPORT:
            for o in created:
                o.data.materials.clear()
                o.data.materials.append(baked_mat)

    if SETUP_PRESENTATION:
        setup_biohazard_studio()

    total_verts, total_tris = 0, 0
    max_part_name, max_part_tris = "", 0
    all_z_min, all_z_max = 1e9, -1e9
    print("\n" + "=" * 78)
    print(f" ROBLOX BIPEDAL RIG AUDIT: WENDIGO WALKER V7.0 -> {TARGET_RIG} [{ROBLOX_PRESET}]")
    print("=" * 78)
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

    status_tag = "SAFE < 20,000 TRIS (ROBLOX READY)" if total_tris <= 20000 else "HIGH-POLY LOOKDEV / SHOWCASE"
    print("-" * 78)
    print(f"  TOTAL ({len(created)} MeshParts)        | {total_verts:>5,} verts | {total_tris:>5,} tris  [{status_tag}]")
    print(f"  HEAVIEST PART                : {max_part_name} ({max_part_tris:,} tris)")
    print(f"  TOTAL STANDING HEIGHT        : {all_z_max - all_z_min:.2f} studs (Z: {all_z_min:.2f} -> +{all_z_max:.2f})")
    print(f"  UpperTorso Center (Blender)  : ({cx:.4f}, {cy:.4f}, {cz:.4f})")
    print(f"  UpperTorso Center (Roblox)   : {_rbx_vec_str(Vector((cx, cy, cz)))}")
    print(f"  Roblox HipHeight             : {JOINTS['HipHeight']:.2f}")
    print(f"  UV / 2K PBR Output           : {UV_LAYOUT_MODE} | {TEXTURE_SIZE}x{TEXTURE_SIZE} -> {out_dir}")
    print("=" * 78 + "\n")

    if AUTO_EXPORT_CLEAN_GLB:
        try:
            export_clean_2k_glb(created, ASSET_NAME, out_dir, baked_mat=baked_mat)
        except Exception as exc:
            print(f"  [GLB Export Skipped/Error] {exc}")

    return created


if __name__ == "__main__":
    build_wendigo_walker_bipedal_v7()
