import bpy
import bmesh
import math
import random
from mathutils import Vector, Matrix

# ==============================================================================
# PURE BPY GENERATOR: CILIWUNGCRAWLER V8.0 â€” "NECROTIC BIO-HORROR ABOMINATION"
# ==============================================================================
# Edisi Revisi HORROR MAKSIMAL (100% Setema dengan Mech Taurus, Wendigo & RukoLurker):
#   - 22 MeshParts Wajib (17 Body Parts + 5 Destructible Components Comp_*), TANPA .001
#   - Menggabungkan Armor Kreatif Reinforced Heavy-Alloy / Hazard dengan BODY-HORROR BRUTAL:
#       1. Head â€” Half-Flayed Skull & Split-Jaw Nightmare:
#          * Setengah kulit moncong mengelupas memperlihatkan TENGKORAK BUAYA PUTIH BERDARAH
#            & otot merah basah tercabik di tepi luka!
#          * Rahang menganga lebar dengan URAT DAGING PIPI TERBELAH (split-jaw oral sinews),
#            klem moncong besi berduri yang jebol paksa, & 11 pasang taring asimetris panjang
#            (termasuk 2 taring bawah raksasa yang MENEMBUS keluar tulang moncong atas!).
#          * Pelat helm Heavy-Alloy, tutup oktagonal, & pelat moncong Hazard Kuning-Hitam
#            ditancapkan paksa ke tulang tengkorak memakai paku bedah transfixion!
#       2. OpticVisor â€” Asymmetric Parasitic Multi-Eye Cluster (Neon):
#          * Tiap rongga mata ditumbuhi 3 bola mata mutan asimetris (1 mata predator utama +
#            2 mata parasit liar) + retakan saraf optik berpendar hijau-asam di tengkorak!
#       3. Comp_RiverShellPlate â€” "Containment Breach" Mutated Siege Carapace:
#          * Mempertahankan Winged Neck-Gorget, Sayap Pauldron Bergerigi + 3D Hazard Stripes,
#            2 Tutup Reaktor Oktagonal, Twin Hydraulic Pistons, Bio-Cables & Plakat "DANGER",
#            DITAMBAH tanduk tulang Snapping-Turtle berdarah & besi beton (rebar) bengkok
#            yang JEBOL MENEMBUS celah daging merah dari dalam armor + rantai besi putus!
#       4. UpperTorso & LowerTorso â€” Flayed Ribcage, Protruding Spine & Impaled Rebar:
#          * Kulit lumpur robek di kedua sisi rusuk memperlihatkan OTOT MERAH BERSERAT,
#            TULANG RUSUK PUTIH BERDARAH mencuat, duri ruas tulang belakang tajam, staples
#            besi bedah raksasa, & tombak rebar jembatan Ciliwung menancap di bahu!
#       5. Comp_GillThermalCore & Comp_BileSac â€” Visceral Organ Horror:
#          * Kisi tungku insang membara + tentakel insang Axolotl berduri tulang & vena hitam.
#          * Kantung empedu tumor berbisul 7-pustula yang TERCEKIK kawat/sabuk besi berkarat
#            hingga membelah daging merah berurat varises gelap & tertusuk pin bedah!
#       6. Limbs & Tail â€” Exposed Twin-Bones, Ilizarov Torture Gauntlets & Cleaver Tail:
#          * Tulang lengan/betis putih & otot merah terekspos di balik kulit robek; Gauntlet
#            Heavy-Alloy bergaris Hazard ditembus pin tulang ortopedi & bilah gergaji siku;
#            selaput kaki robek bergerigi dengan cakar jagal panjang; ekor berpelana mekanik
#            dengan ruas tulang terbuka & mahkota gergaji sabit tulang + pecahan besi tajam!
# ==============================================================================

ASSET_NAME = "CiliwungCrawler"
TARGET_COLLECTION = "CiliwungCrawler_Abomination"
IGNORE_COLLECTIONS = {"MHA_Studio_DoNotExport"}

# Pilihan Preset Polycount Roblox (Batas keras Roblox 3D Importer = 20,000 tris total):
#   'ROBLOX_ULTRALIGHT' -> ~15.8k tris total (22 parts)
#   'ROBLOX_OPTIMAL'    -> ~17.9k tris total (Default: detail gore & armor maksimal < 20k)
#   'ROBLOX_HERO'       -> ~19.3k tris total (Showcase jarak dekat, tetap aman < 20k)
ROBLOX_PRESET = 'ROBLOX_OPTIMAL'

SPLIT_NEON_SUBPARTS = False          # WAJIB False agar tepat 22 MeshPart sesuai kontrak rig
BAKE_VERTEX_COLORS = True            # Bake Dried Blood, River Silt & Necrotic AO ke COLOR_0
AUTO_SWITCH_VIEWPORT_SHADING = True  # Otomatis aktifkan Material Preview + Scene World di Blender
EXPLODED_COMP_OFFSET = 0.0           # Wajib 0.0 saat export ke game! (Set 0.80 untuk preview Detached Armor)
AUTO_EXPORT_CLEAN_GLB = True        # Set True jika ingin otomatis menulis CiliwungCrawler.glb saat Run Script
CUSTOM_GLB_OUT_DIR = ""

BILE_ACID_EMISSION = 14.5
GILL_EMBER_EMISSION = 17.5
WEBBED_TEAL_EMISSION = 11.0
CLEAR_EXISTING_SCENE = True
SETUP_PRESENTATION = True
RANDOM_SEED = 666

# ==============================================================================
# KOORDINAT SENDI & KONTRAK PROPORSI CILIWUNGCRAWLER (+Y Depan, +Z Atas, +-X Samping)
# ==============================================================================
JOINTS = {
    "HipHeight": 1.90,
    "GroundZ":  -1.88,
    # UpperTorso AABB dikunci presisi -> Center Blender: (0.0000, 0.9400, 0.0400)
    "UT_BBox":  (1.3200, -0.3000, 2.1800, -0.5400, 0.6200),
    "Waist":     Vector((0.0, -0.24, -0.02)),
    "Neck":      Vector((0.0,  2.10,  0.04)),
    "TailJoint": Vector((0.0, -2.60, -0.04)),
    "FL": {
        "Hip":   Vector((-1.24,  1.34, -0.14)),
        "Knee":  Vector((-1.90,  1.10, -0.86)),
        "Ankle": Vector((-1.76,  1.38, -1.58)),
    },
    "FR": {
        "Hip":   Vector(( 1.24,  1.34, -0.14)),
        "Knee":  Vector(( 1.90,  1.10, -0.86)),
        "Ankle": Vector(( 1.76,  1.38, -1.58)),
    },
    "RL": {
        "Hip":   Vector((-1.14, -1.68, -0.16)),
        "Knee":  Vector((-1.82, -1.32, -0.86)),
        "Ankle": Vector((-1.70, -1.84, -1.58)),
    },
    "RR": {
        "Hip":   Vector(( 1.14, -1.68, -0.16)),
        "Knee":  Vector(( 1.82, -1.32, -0.86)),
        "Ankle": Vector(( 1.70, -1.84, -1.58)),
    },
}

CFG = {
    'ROBLOX_ULTRALIGHT': {
        'torso_sides': 10, 'musc_segs': 4, 'musc_sides': 5, 'cable_sub': 1, 'cable_sides': 4,
        'tail_segs': 10,   'shell_u': 7,   'shell_v': 7,    'sac_sides': 8, 'gill_pairs': 3,
        'gill_filaments': 3, 'gill_slats': 5, 'teeth_pairs': 9, 'ribs': 5, 'tail_links': 4, 'chain_links': 3
    },
    'ROBLOX_OPTIMAL': {
        'torso_sides': 12, 'musc_segs': 5, 'musc_sides': 5, 'cable_sub': 2, 'cable_sides': 5,
        'tail_segs': 12,   'shell_u': 8,   'shell_v': 9,    'sac_sides': 10, 'gill_pairs': 3,
        'gill_filaments': 4, 'gill_slats': 6, 'teeth_pairs': 11, 'ribs': 6, 'tail_links': 5, 'chain_links': 4
    },
    'ROBLOX_HERO': {
        'torso_sides': 14, 'musc_segs': 5, 'musc_sides': 6, 'cable_sub': 2, 'cable_sides': 5,
        'tail_segs': 14,   'shell_u': 9,   'shell_v': 9,    'sac_sides': 12, 'gill_pairs': 4,
        'gill_filaments': 4, 'gill_slats': 7, 'teeth_pairs': 12, 'ribs': 7, 'tail_links': 5, 'chain_links': 5
    },
}[ROBLOX_PRESET]

# ==============================================================================
# INDEKS MATERIAL & PALET WARNA BIO-HORROR V8.0 (GRITTY, BLOODY & CORRUPTED)
# ==============================================================================
MAT_MOSS_SCALE    = 0   # Necrotic Swamp-Mud Crocodile Hide (Dark Rotten Moss + Corpse Pallor)
MAT_SLIME_BELLY   = 1   # Ulcerated Bruised Amphibian Underbelly & Torn Webbing
MAT_HEAVY_ALLOY   = 2   # Blood-Splattered Reinforced Heavy Alloy + Acid/Bullet Scars
MAT_DRUM_RUST     = 3   # Corroded Ciliwung Drum-Iron, Barbed Rebar & Meat-Hooks
MAT_RIVER_BONE    = 4   # Blood-Stained Bleached Skull Bone, Exposed Ribs, Fangs & Talons
MAT_RAW_FLESH     = 5   # Wet Flayed Striated Crimson Muscle, Split-Jaw Sinew & Bleeding Wounds
MAT_DARK_IRON     = 6   # Surgical Bone-Pins, Staples, Chains, Bolts & Hydraulic Cylinders
MAT_CARBON        = 7   # Charred Carbon-Fiber Inner Spine & Hazard Black Bars
MAT_MUD_GORE      = 8   # Coagulated Black-Crimson Gore, Varicose Veins & Bio-Cables
MAT_BILE_ACID     = 9   # Comp_BileSac & Multi-Eye OpticVisor: Toxic Acid Yellow-Green
MAT_GILL_EMBER    = 10  # Comp_GillThermalCore & Breach Vents: Superheated Blood-Orange Ember
MAT_WEBBED_TEAL   = 11  # Comp_Left/RightWebbedTendon: Bioluminescent Cyan-Teal Bio-Sinew
MAT_HAZARD_YELLOW = 12  # Blood-Grimed Industrial Amber-Yellow Hazard Warning Stripes

MAT_VIEWPORT_PROPS = {
    MAT_MOSS_SCALE:    ((0.042, 0.058, 0.040, 1.0), 0.00, 0.42),
    MAT_SLIME_BELLY:   ((0.068, 0.076, 0.052, 1.0), 0.00, 0.30),
    MAT_HEAVY_ALLOY:   ((0.155, 0.162, 0.152, 1.0), 0.85, 0.42),
    MAT_DRUM_RUST:     ((0.175, 0.052, 0.025, 1.0), 0.64, 0.78),
    MAT_RIVER_BONE:    ((0.520, 0.460, 0.360, 1.0), 0.00, 0.58),
    MAT_RAW_FLESH:     ((0.360, 0.024, 0.018, 1.0), 0.00, 0.28),
    MAT_DARK_IRON:     ((0.055, 0.058, 0.064, 1.0), 0.90, 0.44),
    MAT_CARBON:        ((0.028, 0.030, 0.034, 1.0), 0.34, 0.54),
    MAT_MUD_GORE:      ((0.055, 0.012, 0.012, 1.0), 0.04, 0.68),
    MAT_BILE_ACID:     ((0.460, 0.880, 0.050, 1.0), 0.00, 0.20),
    MAT_GILL_EMBER:    ((1.000, 0.105, 0.020, 1.0), 0.00, 0.18),
    MAT_WEBBED_TEAL:   ((0.180, 0.780, 0.580, 1.0), 0.00, 0.22),
    MAT_HAZARD_YELLOW: ((0.740, 0.440, 0.030, 1.0), 0.18, 0.50),
}

MUTANT_BEAST_UV_TILES = {
    MAT_MOSS_SCALE:    (0.0098, 0.3232, 0.0098, 0.4902),
    MAT_SLIME_BELLY:   (0.0250, 0.3050, 0.0250, 0.4700),
    MAT_MUD_GORE:      (0.0200, 0.3100, 0.0200, 0.4750),
    MAT_RAW_FLESH:     (0.0098, 0.3232, 0.5098, 0.9902),
    MAT_HEAVY_ALLOY:   (0.5088, 0.6562, 0.5098, 0.9902),
    MAT_DRUM_RUST:     (0.3428, 0.6562, 0.0098, 0.4902),
    MAT_RIVER_BONE:    (0.3428, 0.4893, 0.5098, 0.9902),
    MAT_DARK_IRON:     (0.5180, 0.6480, 0.5200, 0.9800),
    MAT_CARBON:        (0.5150, 0.6500, 0.5150, 0.9850),
    MAT_GILL_EMBER:    (0.6758, 0.8232, 0.0098, 0.4902),
    MAT_BILE_ACID:     (0.8428, 0.9902, 0.0098, 0.4902),
    MAT_WEBBED_TEAL:   (0.6758, 0.8232, 0.5098, 0.9902),
    MAT_HAZARD_YELLOW: (0.8428, 0.9902, 0.5098, 0.9902),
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
# PBR SHADER PALETTE: CILIWUNG HEAVY-ALLOY & AMPHIBIOUS HORROR (13 MATERIALS)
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

    # 0. MUTATED MUDDY CROCODILE SCALES (RGB 46,58,48 .. 72,82,68 | Roughness 0.32 - 0.48)
    mat, N, L, bsdf = init_mat("CLC_MossyCrocScales", MAT_MOSS_SCALE)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-940, 0)
    ao = N.new('ShaderNodeAmbientOcclusion'); ao.location = (-580, 280); ao.inputs['Distance'].default_value = 0.45
    vr = N.new('ShaderNodeTexVoronoi'); vr.location = (-620, 90); vr.inputs['Scale'].default_value = 16.0
    L.new(tc.outputs['Object'], vr.inputs['Vector'])
    ns = N.new('ShaderNodeTexNoise'); ns.location = (-620, -130)
    ns.inputs['Scale'].default_value = 6.0; ns.inputs['Detail'].default_value = 11.0; ns.inputs['Roughness'].default_value = 0.74
    L.new(tc.outputs['Object'], ns.inputs['Vector'])

    _, _, sc1, sc2, scale_tex = add_mix_rgba(N, L, 'MULTIPLY', 0.45, (-340, 40))
    L.new(vr.outputs['Distance'], sc1); L.new(ns.outputs['Color'], sc2)
    cr_hide = add_ramp(N, (-90, 90), [
        (0.12, (0.026, 0.040, 0.028, 1.0)),
        (0.55, (0.048, 0.066, 0.044, 1.0)),
        (0.88, (0.072, 0.092, 0.060, 1.0)),
    ])
    L.new(scale_tex, cr_hide.inputs['Fac'])
    _, _, a1, a2, hide_col = add_mix_rgba(N, L, 'MULTIPLY', 0.86, (160, 140))
    L.new(cr_hide.outputs['Color'], a1); L.new(ao.outputs['Color'], a2)
    L.new(hide_col, bsdf.inputs['Base Color'])
    cr_rgh = add_ramp(N, (-90, -120), [(0.15, (0.32, 0.32, 0.32, 1.0)), (0.85, (0.48, 0.48, 0.48, 1.0))])
    L.new(scale_tex, cr_rgh.inputs['Fac']); L.new(cr_rgh.outputs['Color'], bsdf.inputs['Roughness'])
    set_sock(bsdf, "Metallic", 0.0); set_sock(bsdf, ["Specular IOR Level", "Specular"], 0.42)
    bmp = N.new('ShaderNodeBump'); bmp.location = (170, -180); bmp.inputs['Strength'].default_value = 0.65
    L.new(vr.outputs['Distance'], bmp.inputs['Height']); L.new(bmp.outputs['Normal'], bsdf.inputs['Normal'])
    mats.append(mat)

    # 1. SLIMY SALAMANDER UNDERBELLY & SCALLOPED WEBBING
    mat, N, L, bsdf = init_mat("CLC_SlimyAmphibianBelly", MAT_SLIME_BELLY)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-740, 0)
    wv = N.new('ShaderNodeTexWave'); wv.location = (-480, 40); wv.inputs['Scale'].default_value = 11.0; wv.inputs['Distortion'].default_value = 4.5
    L.new(tc.outputs['Object'], wv.inputs['Vector'])
    cr_bl = add_ramp(N, (-180, 50), [(0.20, (0.048, 0.058, 0.038, 1.0)), (0.85, (0.105, 0.118, 0.078, 1.0))])
    L.new(wv.outputs['Fac'], cr_bl.inputs['Fac']); L.new(cr_bl.outputs['Color'], bsdf.inputs['Base Color'])
    set_sock(bsdf, "Metallic", 0.0); set_sock(bsdf, "Roughness", 0.28); set_sock(bsdf, ["Subsurface Weight", "Subsurface"], 0.28)
    bmp = N.new('ShaderNodeBump'); bmp.location = (160, -130); bmp.inputs['Strength'].default_value = 0.34
    L.new(wv.outputs['Fac'], bmp.inputs['Height']); L.new(bmp.outputs['Normal'], bsdf.inputs['Normal'])
    mats.append(mat)

    # 2. REINFORCED HEAVY ALLOY (Brushed Industrial Gunmetal-Olive + River Rust Crevices & Scratches)
    mat, N, L, bsdf = init_mat("CLC_ReinforcedHeavyAlloy", MAT_HEAVY_ALLOY)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-1040, 0)
    ao = N.new('ShaderNodeAmbientOcclusion'); ao.location = (-580, 310); ao.inputs['Distance'].default_value = 0.48
    mp = N.new('ShaderNodeMapping'); mp.location = (-830, 130); mp.inputs['Scale'].default_value = (1.5, 11.0, 1.5)
    L.new(tc.outputs['Object'], mp.inputs['Vector'])
    n_br = N.new('ShaderNodeTexNoise'); n_br.location = (-610, 130)
    n_br.inputs['Scale'].default_value = 7.5; n_br.inputs['Detail'].default_value = 12.0; n_br.inputs['Roughness'].default_value = 0.76
    L.new(mp.outputs['Vector'], n_br.inputs['Vector'])
    n_gr = N.new('ShaderNodeTexNoise'); n_gr.location = (-610, -130)
    n_gr.inputs['Scale'].default_value = 3.6; n_gr.inputs['Detail'].default_value = 10.0; n_gr.inputs['Distortion'].default_value = 1.2
    L.new(tc.outputs['Object'], n_gr.inputs['Vector'])

    cr_al = add_ramp(N, (-340, 140), [
        (0.16, (0.095, 0.105, 0.098, 1.0)),
        (0.55, (0.185, 0.198, 0.184, 1.0)),
        (0.88, (0.360, 0.375, 0.355, 1.0)),
    ])
    L.new(n_br.outputs['Fac'], cr_al.inputs['Fac'])
    cr_patina = add_ramp(N, (-340, -110), [(0.52, (0.0, 0.0, 0.0, 1.0)), (0.72, (1.0, 1.0, 1.0, 1.0))])
    L.new(n_gr.outputs['Fac'], cr_patina.inputs['Fac'])
    _, f_pt, p1, p2, col_pat = add_mix_rgba(N, L, 'MIX', 0.5, (-80, 100))
    p2.default_value = (0.155, 0.018, 0.012, 1.0)  # Coagulated dried blood & rust splatter on Heavy Alloy!
    L.new(cr_patina.outputs['Color'], f_pt); L.new(cr_al.outputs['Color'], p1)
    _, _, aa1, aa2, col_fin = add_mix_rgba(N, L, 'MULTIPLY', 0.88, (150, 150))
    L.new(col_pat, aa1); L.new(ao.outputs['Color'], aa2)
    L.new(col_fin, bsdf.inputs['Base Color'])

    cr_met = add_ramp(N, (-80, -80), [(0.0, (0.90, 0.90, 0.90, 1.0)), (1.0, (0.35, 0.35, 0.35, 1.0))])
    L.new(cr_patina.outputs['Color'], cr_met.inputs['Fac']); L.new(cr_met.outputs['Color'], bsdf.inputs['Metallic'])
    cr_rg = add_ramp(N, (140, -80), [(0.2, (0.28, 0.28, 0.28, 1.0)), (0.85, (0.56, 0.56, 0.56, 1.0))])
    L.new(n_br.outputs['Fac'], cr_rg.inputs['Fac']); L.new(cr_rg.outputs['Color'], bsdf.inputs['Roughness'])
    bmp = N.new('ShaderNodeBump'); bmp.location = (170, -240); bmp.inputs['Strength'].default_value = 0.30
    L.new(n_br.outputs['Fac'], bmp.inputs['Height']); L.new(bmp.outputs['Normal'], bsdf.inputs['Normal'])
    mats.append(mat)

    # 3. WEATHERED CILIWUNG RUSTED STEEL UNDER-TRIM & HARNESS STRAPS
    mat, N, L, bsdf = init_mat("CLC_RustedRiverTrim", MAT_DRUM_RUST)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-820, 0)
    ns_r = N.new('ShaderNodeTexNoise'); ns_r.location = (-540, 60)
    ns_r.inputs['Scale'].default_value = 5.2; ns_r.inputs['Detail'].default_value = 11.0; ns_r.inputs['Roughness'].default_value = 0.76
    L.new(tc.outputs['Object'], ns_r.inputs['Vector'])
    cr_rust = add_ramp(N, (-240, 60), [
        (0.18, (0.082, 0.030, 0.016, 1.0)),
        (0.55, (0.165, 0.055, 0.026, 1.0)),
        (0.88, (0.295, 0.105, 0.042, 1.0)),
    ])
    L.new(ns_r.outputs['Fac'], cr_rust.inputs['Fac']); L.new(cr_rust.outputs['Color'], bsdf.inputs['Base Color'])
    set_sock(bsdf, "Metallic", 0.62); set_sock(bsdf, "Roughness", 0.76)
    bmp = N.new('ShaderNodeBump'); bmp.location = (160, -140); bmp.inputs['Strength'].default_value = 0.44
    L.new(ns_r.outputs['Fac'], bmp.inputs['Height']); L.new(bmp.outputs['Normal'], bsdf.inputs['Normal'])
    mats.append(mat)

    # 4. CROCODILE FANGS, KEELED OSTEODERMS & WEBBED CLAWS
    mat, N, L, bsdf = init_mat("CLC_RiverBoneFangs", MAT_RIVER_BONE)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-720, 0)
    ao = N.new('ShaderNodeAmbientOcclusion'); ao.location = (-460, 180); ao.inputs['Distance'].default_value = 0.35
    ns = N.new('ShaderNodeTexNoise'); ns.location = (-460, 0); ns.inputs['Scale'].default_value = 8.5; ns.inputs['Detail'].default_value = 9.0
    L.new(tc.outputs['Object'], ns.inputs['Vector'])
    cr_bn = add_ramp(N, (-180, 40), [(0.20, (0.22, 0.035, 0.022, 1.0)), (0.52, (0.48, 0.42, 0.32, 1.0)), (0.88, (0.72, 0.67, 0.56, 1.0))])
    L.new(ns.outputs['Fac'], cr_bn.inputs['Fac'])
    _, _, ba1, ba2, bn_col = add_mix_rgba(N, L, 'MULTIPLY', 0.88, (40, 90))
    L.new(cr_bn.outputs['Color'], ba1); L.new(ao.outputs['Color'], ba2)
    L.new(bn_col, bsdf.inputs['Base Color'])
    set_sock(bsdf, "Metallic", 0.0); set_sock(bsdf, "Roughness", 0.62)
    bmp = N.new('ShaderNodeBump'); bmp.location = (150, -120); bmp.inputs['Strength'].default_value = 0.34
    L.new(ns.outputs['Fac'], bmp.inputs['Height']); L.new(bmp.outputs['Normal'], bsdf.inputs['Normal'])
    mats.append(mat)

    # 5. RAW JAW GUMS, TONGUE & GILL TISSUE
    mat, N, L, bsdf = init_mat("CLC_RawGillFlesh", MAT_RAW_FLESH)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-700, 0)
    wv = N.new('ShaderNodeTexWave'); wv.location = (-440, 0); wv.inputs['Scale'].default_value = 14.0; wv.inputs['Distortion'].default_value = 5.0
    L.new(tc.outputs['Object'], wv.inputs['Vector'])
    cr_fl = add_ramp(N, (-160, 40), [(0.15, (0.10, 0.008, 0.008, 1.0)), (0.75, (0.36, 0.032, 0.024, 1.0))])
    L.new(wv.outputs['Fac'], cr_fl.inputs['Fac']); L.new(cr_fl.outputs['Color'], bsdf.inputs['Base Color'])
    set_sock(bsdf, "Metallic", 0.0); set_sock(bsdf, "Roughness", 0.32)
    mats.append(mat)

    # 6. FORGED DARK IRON BOLTS, HYDRAULIC PISTONS & CLAMPS
    mat, N, L, bsdf = init_mat("CLC_DarkForgedIron", MAT_DARK_IRON)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-680, 0)
    ns = N.new('ShaderNodeTexNoise'); ns.location = (-440, 0); ns.inputs['Scale'].default_value = 16.0; ns.inputs['Detail'].default_value = 9.0
    L.new(tc.outputs['Object'], ns.inputs['Vector'])
    cr_ir = add_ramp(N, (-160, 40), [(0.2, (0.034, 0.036, 0.040, 1.0)), (0.85, (0.105, 0.112, 0.120, 1.0))])
    L.new(ns.outputs['Fac'], cr_ir.inputs['Fac']); L.new(cr_ir.outputs['Color'], bsdf.inputs['Base Color'])
    set_sock(bsdf, "Metallic", 0.90); set_sock(bsdf, "Roughness", 0.44)
    mats.append(mat)

    # 7. WOVEN CARBON-FIBER BACKING & ARMOR INLAYS
    mat, N, L, bsdf = init_mat("CLC_WovenCarbonFiber", MAT_CARBON)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-740, 0)
    wx = N.new('ShaderNodeTexWave'); wx.location = (-480, 90); wx.bands_direction = 'X'; wx.inputs['Scale'].default_value = 28.0
    wz = N.new('ShaderNodeTexWave'); wz.location = (-480, -90); wz.bands_direction = 'Z'; wz.inputs['Scale'].default_value = 28.0
    L.new(tc.outputs['Object'], wx.inputs['Vector']); L.new(tc.outputs['Object'], wz.inputs['Vector'])
    _, _, w1, w2, weave = add_mix_rgba(N, L, 'MIX', 0.5, (-220, 20))
    L.new(wx.outputs['Color'], w1); L.new(wz.outputs['Color'], w2)
    cr_cb = add_ramp(N, (-20, 50), [(0.2, (0.018, 0.020, 0.024, 1.0)), (0.8, (0.058, 0.062, 0.068, 1.0))])
    L.new(weave, cr_cb.inputs['Fac']); L.new(cr_cb.outputs['Color'], bsdf.inputs['Base Color'])
    set_sock(bsdf, "Metallic", 0.34); set_sock(bsdf, "Roughness", 0.52)
    bmp = N.new('ShaderNodeBump'); bmp.location = (170, -140); bmp.inputs['Strength'].default_value = 0.30
    L.new(weave, bmp.inputs['Height']); L.new(bmp.outputs['Normal'], bsdf.inputs['Normal'])
    mats.append(mat)

    # 8. BRAIDED BIO-CABLES & VASCULAR BILE VEINS
    mat, N, L, bsdf = init_mat("CLC_BraidedBioCables", MAT_MUD_GORE)
    set_sock(bsdf, "Base Color", (0.024, 0.024, 0.022, 1.0))
    set_sock(bsdf, "Metallic", 0.06); set_sock(bsdf, "Roughness", 0.74)
    mats.append(mat)

    # 9. CORROSIVE ADHESIVE BILE & AMPHIBIAN EYES â€” Comp_BileSac & OpticVisor (RGB ~ 175, 235, 55)
    mat, N, L, bsdf = init_mat("CLC_CorrosiveBileGlow", MAT_BILE_ACID)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-760, 0)
    lw = N.new('ShaderNodeLayerWeight'); lw.location = (-500, 160); lw.inputs['Blend'].default_value = 0.40
    vr = N.new('ShaderNodeTexVoronoi'); vr.location = (-500, -40); vr.inputs['Scale'].default_value = 7.0
    L.new(tc.outputs['Object'], vr.inputs['Vector'])
    cr_ba = add_ramp(N, (-240, -20), [(0.06, (0.62, 0.98, 0.14, 1.0)), (0.55, (0.43, 0.83, 0.04, 1.0)), (0.92, (0.14, 0.30, 0.01, 1.0))])
    L.new(vr.outputs['Distance'], cr_ba.inputs['Fac'])
    _, f_ba, ba1, ba2, ba_col = add_mix_rgba(N, L, 'MIX', 0.38, (40, 80))
    ba2.default_value = (0.16, 0.36, 0.02, 1.0)
    L.new(lw.outputs['Facing'], f_ba); L.new(cr_ba.outputs['Color'], ba1)
    L.new(ba_col, bsdf.inputs['Base Color'])
    for em_nm in ("Emission Color", "Emission"):
        if em_nm in bsdf.inputs:
            L.new(ba_col, bsdf.inputs[em_nm]); break
    set_sock(bsdf, "Emission Strength", BILE_ACID_EMISSION); set_sock(bsdf, "Roughness", 0.22)
    mats.append(mat)

    # 10. SUPERHEATED THERMAL INSANG CORE â€” Comp_GillThermalCore (RGB ~ 255, 86, 38)
    mat, N, L, bsdf = init_mat("CLC_GillThermalEmber", MAT_GILL_EMBER)
    lw = N.new('ShaderNodeLayerWeight'); lw.location = (-440, 120); lw.inputs['Blend'].default_value = 0.36
    _, f_ge, ge1, ge2, ge_col = add_mix_rgba(N, L, 'MIX', 0.5, (-120, 60))
    ge1.default_value = (1.00, 0.32, 0.06, 1.0); ge2.default_value = (0.95, 0.07, 0.015, 1.0)
    L.new(lw.outputs['Facing'], f_ge); L.new(ge_col, bsdf.inputs['Base Color'])
    for em_nm in ("Emission Color", "Emission"):
        if em_nm in bsdf.inputs:
            L.new(ge_col, bsdf.inputs[em_nm]); break
    set_sock(bsdf, "Emission Strength", GILL_EMBER_EMISSION); set_sock(bsdf, "Roughness", 0.18)
    mats.append(mat)

    # 11. PALE CYAN-TEAL WEBBED LEG TENDON â€” Comp_Left/RightWebbedTendon
    mat, N, L, bsdf = init_mat("CLC_WebbedCyanGreenTendon", MAT_WEBBED_TEAL)
    lw = N.new('ShaderNodeLayerWeight'); lw.location = (-440, 120); lw.inputs['Blend'].default_value = 0.38
    _, f_wt, wt1, wt2, wt_col = add_mix_rgba(N, L, 'MIX', 0.5, (-120, 60))
    wt1.default_value = (0.34, 0.88, 0.68, 1.0); wt2.default_value = (0.14, 0.60, 0.44, 1.0)
    L.new(lw.outputs['Facing'], f_wt); L.new(wt_col, bsdf.inputs['Base Color'])
    for em_nm in ("Emission Color", "Emission"):
        if em_nm in bsdf.inputs:
            L.new(wt_col, bsdf.inputs[em_nm]); break
    set_sock(bsdf, "Emission Strength", WEBBED_TEAL_EMISSION); set_sock(bsdf, "Roughness", 0.24)
    mats.append(mat)

    # 12. CHIPPED INDUSTRIAL AMBER-YELLOW HAZARD WARNING PAINT
    mat, N, L, bsdf = init_mat("CLC_HazardWarningYellow", MAT_HAZARD_YELLOW)
    tc = N.new('ShaderNodeTexCoord'); tc.location = (-720, 0)
    ns = N.new('ShaderNodeTexNoise'); ns.location = (-460, 0); ns.inputs['Scale'].default_value = 12.0; ns.inputs['Detail'].default_value = 10.0
    L.new(tc.outputs['Object'], ns.inputs['Vector'])
    cr_hz = add_ramp(N, (-180, 40), [
        (0.22, (0.38, 0.20, 0.02, 1.0)),
        (0.58, (0.85, 0.52, 0.03, 1.0)),
        (0.90, (0.96, 0.66, 0.06, 1.0)),
    ])
    L.new(ns.outputs['Fac'], cr_hz.inputs['Fac']); L.new(cr_hz.outputs['Color'], bsdf.inputs['Base Color'])
    set_sock(bsdf, "Metallic", 0.15); set_sock(bsdf, "Roughness", 0.48)
    mats.append(mat)

    return mats


# ==============================================================================
# HIGH-CRAFTSMANSHIP BMESH SCULPTING & INDUSTRIAL BIO-ARMOR HELPERS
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
    bm, pts, radii_xz, mat_idx=MAT_MOSS_SCALE, sides=8,
    keel=0.0, squareness=0.0, dorsal_excavate=0.0, belly_mat_idx=None,
    striation_amp=0.0, striation_freq=8.0,
    boil_amp=0.0, rib_amp=0.0, rib_freq=12.0, chevron_amp=0.0, chevron_freq=10.0,
    smooth=True, cap_start=True, cap_end=True, dome_caps=False, taper_to_tip=False,
    seg_materials=None, end_mat_idx=None
):
    uv_lay = bm.loops.layers.uv.verify()
    sides = max(3, int(sides))

    work_pts = list(pts)
    work_rads = list(radii_xz)
    if dome_caps and len(work_pts) >= 2 and not taper_to_tip:
        d_start = (work_pts[0] - work_pts[1]).normalized()
        r0x, r0z = work_rads[0]
        ext0 = min(r0x, r0z) * 0.36
        if cap_start and ext0 > 1e-3:
            work_pts.insert(0, work_pts[0] + d_start * ext0)
            work_rads.insert(0, (r0x * 0.48, r0z * 0.48))
        d_end = (work_pts[-1] - work_pts[-2]).normalized()
        r1x, r1z = work_rads[-1]
        ext1 = min(r1x, r1z) * 0.36
        if cap_end and ext1 > 1e-3:
            work_pts.append(work_pts[-1] + d_end * ext1)
            work_rads.append((r1x * 0.48, r1z * 0.48))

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
                bay_mask = math.sin(math.pi * v_coord) ** 1.15
                lrz *= (1.0 - dorsal_excavate * bay_mask * (st ** 1.4))

            disp = 1.0
            if striation_amp > 0.0:
                disp += striation_amp * math.sin(th * striation_freq + 1.8 * p_ns) * sin_v
            if boil_amp > 0.0:
                disp += boil_amp * fbm3(p.x * 2.0 + ct, p.y * 2.0, p.z * 2.0 + st, octaves=2)
            if rib_amp > 0.0:
                disp += rib_amp * math.sin(v_coord * math.pi * rib_freq)
            if chevron_amp > 0.0:
                disp += chevron_amp * math.cos((v_coord * chevron_freq - abs(st) * 0.85) * math.pi * 2.0) * abs(ct)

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
            m_use = belly_mat_idx if (belly_mat_idx is not None and math.sin(th_mid) < -0.22) else m_base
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
                f.material_index = seg_materials[0] if seg_materials else (end_mat_idx if end_mat_idx is not None else mat_idx)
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
                f.material_index = seg_materials[-1] if seg_materials else (end_mat_idx if end_mat_idx is not None else mat_idx)
                f.smooth = False
            except ValueError:
                pass

def add_crisp_box(bm, center, forward, up_hint, sx, sy, sz, mat_idx=MAT_DARK_IRON, skip_bottom=False, top_mat=None):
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

def add_bolted_alloy_plate(
    bm, center, forward, normal, sx, sy, sz,
    mat_plate=MAT_HEAVY_ALLOY, mat_inlay=None, mat_bolt=MAT_DARK_IRON, bolts=True
):
    """Membangun pelat armor Reinforced Heavy Alloy ber-bevel dengan opsi Carbon-Fiber Inlay & 4 Baut 3D!"""
    y_ax = forward.normalized()
    z_ax = normal.normalized()
    x_ax = y_ax.cross(z_ax)
    if x_ax.length < 1e-6:
        x_ax, _ = safe_ortho(y_ax)
    else:
        x_ax.normalize()
    z_ax = x_ax.cross(y_ax).normalized()

    add_crisp_box(bm, center, y_ax, z_ax, sx, sy, sz, mat_plate)
    if mat_inlay is not None:
        add_crisp_box(bm, center + z_ax * (sz * 0.52), y_ax, z_ax,
                      sx * 0.68, sy * 0.68, sz * 0.24, mat_inlay, skip_bottom=True)
    if bolts:
        b_sz = min(0.052, min(sx, sy) * 0.14)
        for rx_s in (-0.38, 0.38):
            for ry_s in (-0.38, 0.38):
                bp = center + x_ax * (sx * rx_s) + y_ax * (sy * ry_s) + z_ax * (sz * 0.56)
                add_crisp_box(bm, bp, y_ax, z_ax, b_sz, b_sz, 0.032, mat_bolt, skip_bottom=True)

def add_octagonal_alloy_hatch(bm, center, forward, normal, radius, thickness=0.07, mat_plate=MAT_HEAVY_ALLOY, mat_rim=MAT_DARK_IRON):
    """Membangun Pelat Tutup Baja Oktagonal Ber-Bevel + 8 Baut Perimeter (1:1 Swatch REINFORCED HEAVY ALLOY!)."""
    y_ax = forward.normalized()
    z_ax = normal.normalized()
    x_ax = y_ax.cross(z_ax)
    if x_ax.length < 1e-6:
        x_ax, _ = safe_ortho(y_ax)
    else:
        x_ax.normalize()
    z_ax = x_ax.cross(y_ax).normalized()

    pts = [center - z_ax * (thickness * 0.3), center + z_ax * (thickness * 0.55), center + z_ax * thickness]
    rads = [(radius * 1.04, radius * 1.04), (radius, radius), (radius * 0.78, radius * 0.78)]
    add_lofted_form(bm, pts, rads, mat_idx=mat_plate, seg_materials=[mat_rim, mat_plate],
                    sides=8, cap_start=False, cap_end=True, smooth=False)
    b_sz = max(0.028, radius * 0.14)
    for k in range(8):
        ang = (2.0 * math.pi * k) / 8.0 + (math.pi / 8.0)
        bp = center + (x_ax * math.cos(ang) + y_ax * math.sin(ang)) * (radius * 0.84) + z_ax * (thickness * 0.82)
        add_crisp_box(bm, bp, y_ax, z_ax, b_sz, b_sz, 0.028, mat_rim, skip_bottom=True)

def add_hazard_stripe_badge(bm, center, forward, normal, width, length, height=0.036, n_stripes=5):
    """
    Membangun Panel Garis Peringatan Industri Diagonal 3D (Kuning-Amber & Hitam Carbon):
    - Sesuai referensi baru pada pauldron bahu, karapaks, armor moncong, & gauntlet lengan depan!
    """
    y_ax = forward.normalized()
    z_ax = normal.normalized()
    x_ax = y_ax.cross(z_ax)
    if x_ax.length < 1e-6:
        x_ax, _ = safe_ortho(y_ax)
    else:
        x_ax.normalize()
    z_ax = x_ax.cross(y_ax).normalized()

    # Dark Iron/Carbon Recessed Backing Frame
    add_crisp_box(bm, center, y_ax, z_ax, width * 1.08, length * 1.08, height * 0.65, MAT_DARK_IRON, top_mat=MAT_CARBON)

    # Diagonal 45-deg raised alternating Yellow & Carbon-Black hazard bars
    diag_dir = (y_ax * 0.82 + x_ax * 0.57).normalized()
    step = length / float(n_stripes)
    bar_w = step * 0.56
    for k in range(n_stripes):
        off_y = ((k + 0.5) / n_stripes - 0.5) * (length * 0.86)
        bar_c = center + y_ax * off_y + z_ax * (height * 0.42)
        m_bar = MAT_HAZARD_YELLOW if (k % 2 == 0) else MAT_CARBON
        add_crisp_box(bm, bar_c, diag_dir, z_ax, width * 0.82, bar_w, height * 0.45, m_bar, skip_bottom=True)

def add_hydraulic_piston(bm, p_a, p_b, radius=0.068, mat_outer=MAT_DARK_IRON, mat_rod=MAT_HEAVY_ALLOY):
    """Membangun Silinder Piston Hidrolik Mekanik Berat ('Hydraulic Pistons' pada Rear/Top View!)."""
    vec = p_b - p_a
    if vec.length < 1e-4:
        return
    d = vec.normalized()
    u_ax, _ = safe_ortho(d)
    mid = p_a.lerp(p_b, 0.56)

    # Clevis Mounting Brackets at Both Ends
    add_crisp_box(bm, p_a, d, u_ax, radius * 2.1, radius * 1.8, radius * 1.7, MAT_DARK_IRON)
    add_crisp_box(bm, p_b, d, u_ax, radius * 1.8, radius * 1.6, radius * 1.5, MAT_DARK_IRON)

    # Stepped Outer Cylinder + Wiper Collar + Inner Alloy Piston Shaft
    pts = [
        p_a + d * (radius * 0.4),
        mid - d * (radius * 0.35),
        mid,
        mid + d * (radius * 0.25),
        p_b - d * (radius * 0.4),
    ]
    rads = [
        (radius, radius),
        (radius, radius),
        (radius * 1.28, radius * 1.28),
        (radius * 0.58, radius * 0.58),
        (radius * 0.58, radius * 0.58),
    ]
    add_lofted_form(
        bm, pts, rads, sides=6,
        seg_materials=[mat_outer, MAT_DRUM_RUST, MAT_DARK_IRON, mat_rod],
        cap_start=False, cap_end=False, smooth=True
    )

def add_clamped_biocable(bm, ctrl_pts, radius=0.042, mat_cable=MAT_MUD_GORE, mat_clamp=MAT_DARK_IRON):
    """Membangun Kabel Bio-Mekanik Berurat ('Exposed Bio-cables') dengan Cincin Pengikat Besi!"""
    pts = catmull_rom_chain(ctrl_pts, subdivisions=CFG['cable_sub'])
    n = len(pts)
    rads, seg_mats = [], []
    clamp_ids = {1, n // 2, max(1, n - 2)} if n >= 5 else set()
    for i in range(n):
        is_c = i in clamp_ids
        r = radius * (1.34 if is_c else 1.0)
        rads.append((r, r))
        if i < n - 1:
            seg_mats.append(mat_clamp if (i in clamp_ids) else mat_cable)
    add_lofted_form(
        bm, pts, rads, mat_idx=mat_cable, sides=CFG['cable_sides'],
        rib_amp=0.16, rib_freq=max(10.0, n * 1.4),
        seg_materials=(seg_mats if clamp_ids else None),
        cap_start=False, cap_end=False, smooth=True
    )

def add_keeled_osteoderm(
    bm, center, forward, normal, width, length, height,
    mat_base=MAT_MOSS_SCALE, mat_keel=MAT_RIVER_BONE
):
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
    sink = -z_ax * (height * 0.22)
    b_front = bm.verts.new(center + y_ax * hl + sink)
    b_fr    = bm.verts.new(center + x_ax * hw + y_ax * (hl * 0.42) + sink)
    b_rr    = bm.verts.new(center + x_ax * (hw * 0.92) - y_ax * (hl * 0.46) + sink)
    b_rear  = bm.verts.new(center - y_ax * hl + sink)
    b_rl    = bm.verts.new(center - x_ax * (hw * 0.92) - y_ax * (hl * 0.46) + sink)
    b_fl    = bm.verts.new(center - x_ax * hw + y_ax * (hl * 0.42) + sink)

    k_front = bm.verts.new(center + y_ax * (hl * 0.44) + z_ax * (height * 0.62))
    k_peak  = bm.verts.new(center - y_ax * (hl * 0.14) + z_ax * height)
    k_rear  = bm.verts.new(center - y_ax * (hl * 0.68) + z_ax * (height * 0.54))

    faces_spec = [
        ((b_front, b_fr, k_front),          mat_base, ((0.5, 0.95), (0.95, 0.72), (0.5, 0.68))),
        ((b_fr, b_rr, k_peak, k_front),     mat_keel, ((0.95, 0.72), (0.92, 0.28), (0.5, 0.45), (0.5, 0.68))),
        ((b_rr, b_rear, k_rear, k_peak),    mat_keel, ((0.92, 0.28), (0.5, 0.05), (0.5, 0.20), (0.5, 0.45))),
        ((b_rear, b_rl, k_peak, k_rear),    mat_keel, ((0.5, 0.05), (0.08, 0.28), (0.5, 0.45), (0.5, 0.20))),
        ((b_rl, b_fl, k_front, k_peak),     mat_keel, ((0.08, 0.28), (0.05, 0.72), (0.5, 0.68), (0.5, 0.45))),
        ((b_fl, b_front, k_front),          mat_base, ((0.05, 0.72), (0.5, 0.95), (0.5, 0.68))),
    ]
    for vs, m_i, uvs in faces_spec:
        try:
            f = bm.faces.new(vs); f.material_index = m_i; f.smooth = False
            for lp, uv in zip(f.loops, uvs):
                lp[uv_lay].uv = uv
        except ValueError:
            pass

def add_joint_socket_cuff(bm, center, axis, rx, rz, length=0.24, mat_outer=MAT_MOSS_SCALE, mat_fold=MAT_SLIME_BELLY):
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
        (rx * 0.76, rz * 0.76),
        (rx * 1.06, rz * 1.06),
        (rx * 0.91, rz * 0.91),
        (rx * 1.05, rz * 1.05),
        (rx * 0.76, rz * 0.76),
    ]
    add_lofted_form(
        bm, pts, rads, mat_idx=mat_outer, sides=7,
        seg_materials=[mat_outer, mat_fold, mat_fold, mat_outer],
        cap_start=True, cap_end=True, smooth=True
    )

def add_bio_dome_lobe(bm, center, rx, ry, rz, up_dir=Vector((0, 0, -1)), rings_n=5, segs=10, mat_idx=MAT_BILE_ACID, boil_amp=0.09):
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

def add_muscle_bundle(bm, p_a, p_b, bow_vec, rx_mid, rz_mid, mat_idx=MAT_MOSS_SCALE, end_mat=MAT_MUD_GORE):
    segs, sides = CFG['musc_segs'], CFG['musc_sides']
    pts, rads = [], []
    for i in range(segs):
        t = i / (segs - 1)
        bell = math.sin(math.pi * t) ** 0.68
        pts.append(p_a.lerp(p_b, t) + bow_vec * (math.sin(math.pi * t) ** 1.08))
        rs = 0.26 + 0.74 * bell
        rads.append((rx_mid * rs, rz_mid * rs))
    add_lofted_form(bm, pts, rads, mat_idx=mat_idx, sides=sides,
                    striation_amp=0.12, striation_freq=5.0, smooth=True,
                    cap_start=False, cap_end=False, end_mat_idx=end_mat)

def add_razor_spike(bm, base_pos, dir_vec, bend_vec, length, rx_base, rz_base, mat_idx=MAT_RIVER_BONE, segs=3, sides=4, with_socket=False, socket_mat=MAT_RAW_FLESH):
    d, b = dir_vec.normalized(), bend_vec.normalized()
    if with_socket:
        add_lofted_form(bm, [base_pos - d * (length * 0.12), base_pos + d * (length * 0.10)],
                        [(rx_base * 1.42, rz_base * 1.42), (rx_base * 1.15, rz_base * 1.15)],
                        mat_idx=socket_mat, sides=max(5, sides + 1), cap_start=False, cap_end=True, smooth=True)
    pts, rads = [], []
    for i in range(segs):
        t = i / (segs - 1)
        pts.append(base_pos + d * (length * t) + b * (length * 0.26 * (t * t)))
        tp = (1.0 - t) ** 0.78
        rads.append((max(0.003, rx_base * tp), max(0.003, rz_base * tp)))
    add_lofted_form(bm, pts, rads, mat_idx=mat_idx, sides=sides,
                    cap_start=False, taper_to_tip=True, smooth=False)

def add_cable_or_vein(bm, ctrl_pts, radius=0.028, mat_idx=MAT_MUD_GORE, ribs=False):
    pts = catmull_rom_chain(ctrl_pts, subdivisions=CFG['cable_sub'])
    rads = [(radius, radius) for _ in pts]
    add_lofted_form(bm, pts, rads, mat_idx=mat_idx, sides=CFG['cable_sides'],
                    rib_amp=(0.14 if ribs else 0.0), rib_freq=max(8.0, len(pts) * 1.1),
                    cap_start=False, cap_end=False, smooth=True)

def add_curved_shell_plate(
    bm, grid, outward_hint, thickness=0.08, mat_outer=MAT_HEAVY_ALLOY, mat_inner=MAT_CARBON,
    hoop_rows=(), seam_cols=(), carbon_inset_rect=None, scars=(), solid_back=True, smooth_faces=False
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
            th = thickness * (0.44 if is_border else 1.0)
            if not is_border:
                if carbon_inset_rect is not None:
                    i0, i1, j0, j1 = carbon_inset_rect
                    if i0 <= i <= i1 and j0 <= j <= j1:
                        th *= 0.64
                if i in hoop_rows:
                    th *= 1.54
                elif j in seam_cols:
                    th *= 0.48
            for (su0, sv0, su1, sv1, s_depth) in scars:
                ax, ay = su1 - su0, sv1 - sv0
                bx, by = u_t - su0, v_t - sv0
                proj = max(0.0, min(1.0, (ax * bx + ay * by) / (ax * ax + ay * ay + 1e-8)))
                d_seg = math.hypot(bx - ax * proj, by - ay * proj)
                if d_seg < 0.09:
                    th -= thickness * s_depth * ((1.0 - d_seg / 0.09) ** 1.4) * math.sin(math.pi * proj)

            outer_v[i][j] = bm.verts.new(p + n * th)
            if solid_back or is_border:
                inner_v[i][j] = bm.verts.new(p)

    for i in range(nu - 1):
        for j in range(nv - 1):
            is_seam = (j in seam_cols or (j + 1) in seam_cols)
            is_carbon = False
            if carbon_inset_rect is not None:
                i0, i1, j0, j1 = carbon_inset_rect
                is_carbon = (i0 <= i and (i + 1) <= i1 and j0 <= j and (j + 1) <= j1)
            uvs = ((i / (nu - 1), j / (nv - 1)), ((i + 1) / (nu - 1), j / (nv - 1)),
                   ((i + 1) / (nu - 1), (j + 1) / (nv - 1)), (i / (nu - 1), (j + 1) / (nv - 1)))
            try:
                fo = bm.faces.new((outer_v[i][j], outer_v[i + 1][j], outer_v[i + 1][j + 1], outer_v[i][j + 1]))
                fo.material_index = MAT_CARBON if is_carbon else (MAT_DARK_IRON if is_seam else mat_outer)
                fo.smooth = smooth_faces
                for lp, uv in zip(fo.loops, uvs):
                    lp[uv_lay].uv = uv
            except ValueError:
                pass
            if solid_back:
                try:
                    fi = bm.faces.new((inner_v[i][j], inner_v[i][j + 1], inner_v[i + 1][j + 1], inner_v[i + 1][j]))
                    fi.material_index = mat_inner; fi.smooth = smooth_faces
                    for lp, uv in zip(fi.loops, uvs):
                        lp[uv_lay].uv = uv
                except ValueError:
                    pass

    for j in range(nv - 1):
        for vs in ((outer_v[0][j], outer_v[0][j + 1], inner_v[0][j + 1], inner_v[0][j]),
                   (outer_v[-1][j + 1], outer_v[-1][j], inner_v[-1][j], inner_v[-1][j + 1])):
            try:
                f = bm.faces.new(vs); f.material_index = MAT_DARK_IRON; f.smooth = False
            except ValueError:
                pass
    for i in range(nu - 1):
        for vs in ((outer_v[i + 1][0], outer_v[i][0], inner_v[i][0], inner_v[i + 1][0]),
                   (outer_v[i][nv - 1], outer_v[i + 1][nv - 1], inner_v[i + 1][nv - 1], inner_v[i][nv - 1])):
            try:
                f = bm.faces.new(vs); f.material_index = MAT_DARK_IRON; f.smooth = False
            except ValueError:
                pass

def add_rayed_swimming_fin(
    bm, root_pts, tip_pts, outward_hint, ray_r=0.022, web_thick=0.018,
    mat_ray=MAT_RIVER_BONE, mat_web=MAT_SLIME_BELLY
):
    n_rays = min(len(root_pts), len(tip_pts))
    for k in range(n_rays):
        r_p, t_p = root_pts[k], tip_pts[k]
        mid_p = r_p.lerp(t_p, 0.55) + outward_hint.normalized() * 0.012
        add_lofted_form(bm, [r_p, mid_p, t_p], [(ray_r, ray_r), (ray_r * 0.72, ray_r * 0.72), (0.004, 0.004)],
                        mat_idx=mat_ray, sides=4, cap_start=True, taper_to_tip=True, smooth=True)
        if k < n_rays - 1:
            r_a, t_a = root_pts[k], tip_pts[k]
            r_b, t_b = root_pts[k + 1], tip_pts[k + 1]
            edge_mid = ((t_a + t_b) * 0.5).lerp((r_a + r_b) * 0.5, 0.22)
            mid_root = (r_a + r_b) * 0.5
            web_grid = [
                [r_a, mid_root, r_b],
                [r_a.lerp(t_a, 0.52), mid_root.lerp(edge_mid, 0.55), r_b.lerp(t_b, 0.52)],
                [r_a.lerp(t_a, 0.94), edge_mid, r_b.lerp(t_b, 0.94)],
            ]
            add_curved_shell_plate(bm, web_grid, outward_hint, thickness=web_thick,
                                   mat_outer=mat_web, mat_inner=mat_web, solid_back=True, smooth_faces=True)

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
# SUB-TILE UV MAPPER, VERTEX COLOR BAKER & PART FINALIZER
# ==============================================================================
def _tri_wave01(val):
    m = val % 2.0
    return (2.0 - m) if m > 1.0 else m

def remap_bmesh_uvs_to_mutant_beast(bm):
    uv_lay = bm.loops.layers.uv.verify()
    for f in bm.faces:
        u0, u1, v0, v1 = MUTANT_BEAST_UV_TILES.get(f.material_index, MUTANT_BEAST_UV_TILES[MAT_MOSS_SCALE])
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
            is_glow = m_idx in (MAT_BILE_ACID, MAT_GILL_EMBER, MAT_WEBBED_TEAL)
            for l_idx in poly.loop_indices:
                v = verts[me.loops[l_idx].vertex_index]
                if is_glow:
                    pulse = 0.88 + 0.12 * noise3(v.co.x * 2.6, v.co.y * 2.6, v.co.z * 2.6)
                    ca.data[l_idx].color = (min(1.0, br * pulse), min(1.0, bg * pulse), min(1.0, bb * pulse), ba)
                else:
                    mud = fbm3(v.co.x * 2.0, v.co.y * 2.0, v.co.z * 2.0, octaves=2)
                    ao = max(0.55, min(1.18, 0.90 + 0.15 * v.normal.z + 0.18 * mud))
                    blood = 0.065 if (m_idx in (MAT_HEAVY_ALLOY, MAT_RIVER_BONE, MAT_HAZARD_YELLOW) and mud < -0.11) else 0.0
                    ca.data[l_idx].color = (min(1.0, br * ao + blood), min(1.0, bg * ao * (0.82 if blood > 0 else 1.0)), min(1.0, bb * ao * (0.82 if blood > 0 else 1.0)), ba)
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




def add_rusted_chain_lashing(bm, ctrl_pts, link_count=4, link_r=0.064, tube_r=0.020, mat_idx=MAT_DARK_IRON):
    """Membangun untaian rantai besi belenggu yang putus / melilit paksa di tubuh & armor."""
    uv_lay = bm.loops.layers.uv.verify()
    dense = catmull_rom_chain(ctrl_pts, subdivisions=4)
    if len(dense) < 2:
        return
    for k in range(link_count):
        u = (k + 0.5) / link_count
        idx = min(len(dense) - 2, int(u * (len(dense) - 1)))
        c = dense[idx]
        t_ax = (dense[idx + 1] - dense[max(0, idx - 1)]).normalized()
        b_ax, n_ax = safe_ortho(t_ax)
        lat_ax = b_ax if (k % 2 == 0) else n_ax
        nrm_ax = n_ax if (k % 2 == 0) else b_ax
        maj_segs, min_segs = 5, 3
        rings = []
        for i in range(maj_segs):
            phi = (2.0 * math.pi * i) / maj_segs
            cp, sp = math.cos(phi), math.sin(phi)
            r_dir = (t_ax * (cp * 1.35) + lat_ax * (sp * 0.82)).normalized()
            l_pt = c + t_ax * (cp * link_r * 1.35) + lat_ax * (sp * link_r * 0.82)
            ring = [bm.verts.new(l_pt + r_dir * (tube_r * math.cos((2.0 * math.pi * j) / min_segs)) + nrm_ax * (tube_r * math.sin((2.0 * math.pi * j) / min_segs))) for j in range(min_segs)]
            rings.append(ring)
        for i in range(maj_segs):
            inext = (i + 1) % maj_segs
            for j in range(min_segs):
                jnext = (j + 1) % min_segs
                try:
                    f = bm.faces.new((rings[i][j], rings[inext][j], rings[inext][jnext], rings[i][jnext]))
                    f.material_index = mat_idx; f.smooth = False
                    for lp, uv in zip(f.loops, ((0.1, 0.1), (0.9, 0.1), (0.9, 0.9), (0.1, 0.9))):
                        lp[uv_lay].uv = uv
                except ValueError:
                    pass

def add_surgical_transfixion_pin(bm, entry_pt, exit_pt, radius=0.022, mat_pin=MAT_DARK_IRON, mat_wound=MAT_RAW_FLESH):
    """Membangun paku/pin bedah ortopedi yang menembus tulang & daging lengkap dengan cincin luka berdarah!"""
    vec = exit_pt - entry_pt
    if vec.length < 1e-4:
        return
    d = vec.normalized()
    add_lofted_form(bm, [entry_pt, exit_pt], [(radius, radius), (radius * 0.85, radius * 0.85)],
                    mat_idx=mat_pin, sides=5, smooth=False)
    # Bloody swollen wound collars where the metal pin skewers the flesh
    for w_pt in (entry_pt.lerp(exit_pt, 0.16), entry_pt.lerp(exit_pt, 0.84)):
        add_lofted_form(bm, [w_pt - d * 0.03, w_pt + d * 0.03],
                        [(radius * 2.1, radius * 2.1), (radius * 1.9, radius * 1.9)],
                        mat_idx=mat_wound, sides=5, smooth=True)


# ==============================================================================
# PEMBANGUN 22 MESHPARTS CILIWUNGCRAWLER V8.0 (VISCERAL BIO-HORROR ABOMINATION)
# ==============================================================================
def build_upper_torso(col, mats, out_list):
    """
    1. UpperTorso (V8.0 Bio-Horror):
    - Kulit lumpur robek besar di kedua sisi dada/rusuk memperlihatkan OTOT MERAH BERSERAT BASAH,
      TULANG RUSUK PUTIH BERDARAH yang mencuat keluar, serta duri tulang belakang yang membelah daging!
    - Harness dada Heavy-Alloy & besi karat amblas menyakitkan ke dalam daging merah, dijahit
      staples besi raksasa, ditambah tombak rebar jembatan Ciliwung bengkok yang menancap di bahu!
    """
    bm = bmesh.new()

    # 1. Gaunt, Rib-Strained Thorax Core with Torn Flayed Muscle Flanks
    core_st = [
        (Vector((0.0, -0.26, -0.02)), (0.84, 0.42)),
        (Vector((0.0,  0.38,  0.04)), (1.14, 0.50)),
        (Vector((0.0,  1.08,  0.08)), (1.26, 0.54)),
        (Vector((0.0,  1.68,  0.06)), (1.10, 0.48)),
        (Vector((0.0,  2.12,  0.04)), (0.76, 0.37)),
    ]
    c_pts = catmull_rom_chain([s[0] for s in core_st], 2)
    c_rads = []
    for idx in range(len(c_pts)):
        u = idx / (len(c_pts) - 1) * (len(core_st) - 1)
        i0 = min(len(core_st) - 2, int(u)); f = u - i0
        c_rads.append((core_st[i0][1][0] * (1 - f) + core_st[i0 + 1][1][0] * f,
                       core_st[i0][1][1] * (1 - f) + core_st[i0 + 1][1][1] * f))
    add_lofted_form(
        bm, c_pts, c_rads, mat_idx=MAT_MOSS_SCALE, belly_mat_idx=MAT_SLIME_BELLY,
        sides=CFG['torso_sides'], squareness=0.34, dorsal_excavate=0.36,
        striation_amp=0.07, striation_freq=9.0, boil_amp=0.06, dome_caps=True, smooth=True
    )

    add_joint_socket_cuff(bm, JOINTS["Neck"], Vector((0, 1, 0)), rx=0.74, rz=0.36, length=0.24,
                          mat_outer=MAT_RAW_FLESH, mat_fold=MAT_MUD_GORE)
    # Torturous Spiked Iron Neck-Restraint Collar biting into raw neck muscle!
    add_lofted_form(bm, [Vector((0.0, 1.98, 0.04)), Vector((0.0, 2.09, 0.04))],
                    [(0.83, 0.43), (0.80, 0.41)], mat_idx=MAT_DARK_IRON, end_mat_idx=MAT_DRUM_RUST,
                    sides=10, squareness=0.32, smooth=False)

    # Ruptured Dorsal Cybernetic Spine Track + Jagged Protruding Bone Vertebrae Spikes (exposed when shell shatters!)
    add_crisp_box(bm, Vector((0.0, 0.92, 0.43)), Vector((0, 1, 0)), Vector((0, 0, 1)),
                  0.34, 2.12, 0.13, MAT_CARBON, top_mat=MAT_RAW_FLESH)
    for sp_i in range(5):
        ys = 0.08 + sp_i * 0.43
        add_razor_spike(bm, Vector((0.0, ys, 0.47)), Vector((0.04 * (1 if sp_i % 2 == 0 else -1), -0.62, 0.78)),
                        Vector((0, -0.5, 0.85)), length=0.22, rx_base=0.046, rz_base=0.065,
                        mat_idx=MAT_RIVER_BONE, segs=3, with_socket=True)

    # Ulcerated Ventral Belly Scutes + Sunken Bloody Chest-Harness Cradle
    for k in range(4):
        yk = -0.04 + k * 0.46
        add_crisp_box(bm, Vector((0.0, yk, -0.46)), Vector((0, 1, 0)), Vector((0, 0, -1)),
                      0.74, 0.35, 0.08, MAT_SLIME_BELLY, top_mat=MAT_MUD_GORE)

    harness_arch = [
        Vector((-1.16, 1.16,  0.22)),
        Vector((-1.12, 1.32, -0.26)),
        Vector((-0.68, 1.48, -0.48)),
        Vector(( 0.00, 1.54, -0.52)),
        Vector(( 0.68, 1.48, -0.48)),
        Vector(( 1.12, 1.32, -0.26)),
        Vector(( 1.16, 1.16,  0.22)),
    ]
    add_lofted_form(bm, harness_arch, [(0.11, 0.075)] * len(harness_arch),
                    mat_idx=MAT_DRUM_RUST, end_mat_idx=MAT_DARK_IRON, sides=4, squareness=0.65, smooth=False)

    # EXPOSED BLOODY RIBCAGE, FLAYED LATERAL MUSCLE SLABS & IMPALED BRIDGE REBAR!
    n_ribs = CFG['ribs']
    for s in (-1.0, 1.0):
        sh_pt = JOINTS["FR"]["Hip"] if s > 0 else JOINTS["FL"]["Hip"]
        add_joint_socket_cuff(bm, sh_pt, Vector((s, -0.15, -0.45)), rx=0.30, rz=0.28, length=0.26,
                              mat_outer=MAT_RAW_FLESH, mat_fold=MAT_MOSS_SCALE)

        # Raw Flayed Striated Crimson Shoulder & Rib Muscle Bundles bursting out of torn hide!
        add_muscle_bundle(bm, Vector((0.40 * s, 0.22, 0.30)), Vector((1.16 * s, 1.32, 0.08)),
                          Vector((0.22 * s, -0.06, 0.14)), 0.24, 0.18, mat_idx=MAT_RAW_FLESH, end_mat=MAT_MUD_GORE)
        add_muscle_bundle(bm, Vector((0.38 * s, 1.88, 0.16)), sh_pt + Vector((0.02 * s, 0.05, 0.02)),
                          Vector((0.18 * s, 0.14, 0.06)), 0.23, 0.16, mat_idx=MAT_RAW_FLESH, end_mat=MAT_MUD_GORE)

        # Protruding Curved Blood-Stained Bone Ribs jutting outside the flayed lateral muscle!
        for r_i in range(n_ribs):
            ur = r_i / max(1, n_ribs - 1)
            yr = -0.05 + ur * 1.78
            w_r = 1.04 + 0.22 * math.sin(math.pi * (0.15 + 0.75 * ur))
            rib_pts = [
                Vector((0.46 * s, yr - 0.04, 0.42)),
                Vector((w_r * 0.96 * s, yr + 0.05, 0.18)),
                Vector((w_r * 1.03 * s, yr + 0.02, -0.14)),
                Vector((0.72 * s, yr - 0.06, -0.42)),
            ]
            add_lofted_form(bm, rib_pts, [(0.052, 0.038), (0.058, 0.042), (0.054, 0.038), (0.040, 0.030)],
                            mat_idx=MAT_RIVER_BONE, sides=4, cap_start=False, cap_end=False, smooth=False)

        # Bolted Lateral Harness Buckle + Giant Surgical Iron Staples stitching torn skin to metal!
        add_bolted_alloy_plate(
            bm, Vector((0.94 * s, 1.58, -0.26)),
            Vector((-0.3 * s, 0.92, 0.2)), Vector((0.82 * s, 0.28, -0.48)),
            0.34, 0.46, 0.09, mat_plate=MAT_HEAVY_ALLOY, mat_inlay=MAT_DRUM_RUST
        )
        for st_k in range(3):
            add_crisp_box(bm, Vector((1.16 * s, 0.25 + st_k * 0.48, 0.24)),
                          Vector((0, 1, 0.2)), Vector((s, 0, 0.4)),
                          0.032, 0.14, 0.045, MAT_DARK_IRON)

        # Bent Rusted Bridge Rebar Impaling the Anterior Shoulder Hump!
        add_surgical_transfixion_pin(
            bm, Vector((0.74 * s, 1.62, -0.28)), Vector((1.26 * s, 1.52, 0.56)),
            radius=0.034, mat_pin=MAT_DRUM_RUST, mat_wound=MAT_RAW_FLESH
        )

    xh, ymin, ymax, zmin, zmax = JOINTS["UT_BBox"]
    lock_exact_bbox(bm, x_half=xh, y_min=ymin, y_max=ymax, z_min=zmin, z_max=zmax)

    return finalize_part_object("UpperTorso", bm, col, mats, out_list)


def build_lower_torso(col, mats, out_list):
    """
    2. LowerTorso (V8.0 Bio-Horror):
    - Perut cekung penuh lesi & luka terkelupas di sela panggul, tulang panggul (iliac bone horns)
      mencuat menembus kulit, duri tulang belakang mencuat di sela Boxed Bio-Cables, dan kabel
      organik robek menjuntai di kolong perut!
    """
    bm = bmesh.new()

    stations = [
        (Vector((0.0, -0.20, -0.02)), (0.84, 0.42)),
        (Vector((0.0, -0.84, -0.08)), (0.94, 0.48)),
        (Vector((0.0, -1.52, -0.08)), (1.06, 0.49)),
        (Vector((0.0, -2.14, -0.06)), (0.80, 0.41)),
        (Vector((0.0, -2.60, -0.04)), (0.54, 0.36)),
    ]
    pts = catmull_rom_chain([s[0] for s in stations], 2)
    rads = []
    for idx in range(len(pts)):
        u = idx / (len(pts) - 1) * (len(stations) - 1)
        i0 = min(len(stations) - 2, int(u)); f = u - i0
        rads.append((stations[i0][1][0] * (1 - f) + stations[i0 + 1][1][0] * f,
                     stations[i0][1][1] * (1 - f) + stations[i0 + 1][1][1] * f))
    add_lofted_form(
        bm, pts, rads, mat_idx=MAT_MOSS_SCALE, belly_mat_idx=MAT_SLIME_BELLY,
        sides=CFG['torso_sides'], squareness=0.32,
        striation_amp=0.08, striation_freq=8.0, boil_amp=0.06, dome_caps=True, smooth=True
    )

    add_joint_socket_cuff(bm, JOINTS["Waist"], Vector((0, 1, 0)), rx=0.84, rz=0.42, length=0.22,
                          mat_outer=MAT_RAW_FLESH, mat_fold=MAT_MOSS_SCALE)
    add_joint_socket_cuff(bm, JOINTS["TailJoint"], Vector((0, -1, 0)), rx=0.52, rz=0.35, length=0.22)

    # Boxed Bio-Cables interrupted by Jagged Erupting Lumbar Bone Spikes & Torn Flesh!
    for k_b in range(3):
        yb = -0.76 - k_b * 0.68
        zb = 0.41 - k_b * 0.045
        add_bolted_alloy_plate(bm, Vector((0.0, yb, zb)), Vector((0, 1, 0)), Vector((0, 0, 1)),
                               0.46 - 0.05 * k_b, 0.36, 0.14,
                               mat_plate=MAT_HEAVY_ALLOY, mat_inlay=MAT_CARBON, bolts=False)
        # Crooked bone vertebra bursting up between conduit boxes!
        add_razor_spike(bm, Vector((0.0, yb - 0.32, zb + 0.02)),
                        Vector((0.08 * (1 if k_b % 2 == 0 else -1), -0.68, 0.72)), Vector((0, -0.5, 0.85)),
                        length=0.26, rx_base=0.052, rz_base=0.072, mat_idx=MAT_RIVER_BONE, segs=3, with_socket=True)

    for s in (-1.0, 1.0):
        add_clamped_biocable(bm, [
            Vector((0.25 * s, -0.34, 0.41)),
            Vector((0.32 * s, -1.35, 0.37)),
            Vector((0.23 * s, -2.52, 0.28)),
        ], radius=0.042)

        # Exposed Bloody Lumbar Ribs & Protruding Iliac Pelvis Bone Horns!
        for lr_i in range(3):
            yl = -0.52 - lr_i * 0.36
            add_lofted_form(
                bm, [Vector((0.36 * s, yl, 0.34)), Vector((0.94 * s, yl + 0.04, 0.14)), Vector((0.88 * s, yl, -0.24))],
                [(0.046, 0.036), (0.052, 0.040), (0.038, 0.028)],
                mat_idx=MAT_RIVER_BONE, sides=4, cap_start=False, cap_end=False, smooth=False
            )

        # Jagged Pelvic Bone Horn tearing through raw red haunch muscle!
        add_razor_spike(bm, Vector((0.76 * s, -1.56, 0.28)),
                        Vector((0.62 * s, -0.45, 0.64)), Vector((0.2 * s, -0.5, 0.8)),
                        length=0.30, rx_base=0.085, rz_base=0.068, mat_idx=MAT_RIVER_BONE, segs=3, with_socket=True)

        hip_pt = JOINTS["RR"]["Hip"] if s > 0 else JOINTS["RL"]["Hip"]
        add_joint_socket_cuff(bm, hip_pt, Vector((s, 0.15, -0.45)), rx=0.30, rz=0.28, length=0.26,
                              mat_outer=MAT_RAW_FLESH, mat_fold=MAT_MOSS_SCALE)
        add_muscle_bundle(bm, Vector((0.40 * s, -1.16, 0.18)), hip_pt + Vector((0.02 * s, 0.0, 0.08)),
                          Vector((0.18 * s, 0.0, 0.14)), 0.26, 0.19, mat_idx=MAT_RAW_FLESH, end_mat=MAT_MUD_GORE)

        # Drooping Ruptured Belly Cable/Gut Loop under the groin
        add_clamped_biocable(bm, [
            Vector((0.62 * s, -0.68, -0.34)),
            Vector((0.54 * s, -1.32, -0.56)),
            Vector((0.72 * s, -1.86, -0.30)),
        ], radius=0.034)

    return finalize_part_object("LowerTorso", bm, col, mats, out_list)


def build_head(col, mats, out_list):
    """
    3. Head (V8.0 PURE NIGHTMARE HALF-SKULL & SPLIT-JAW GHARIAL-CROC HORROR):
    - Bagian depan & punggung moncong TERKELUPAS menjadi TENGKORAK TULANG PUTIH BERDARAH
      dengan rongga hidung tengkorak hitam & pinggiran daging merah tercabik!
    - Rahang bawah menganga lebih buas dengan URAT DAGING PIPI TERBELAH (split-jaw oral tendons)
      yang merentang basah di sudut mulut + klem besi moncong berduri yang jebol paksa!
    - 11 pasang taring asimetris panjang seperti jarum piranha/anglerfish/buaya muara, termasuk
      2 TARING BAWAH RAKSASA yang menembus bolong ujung moncong tulang atas!
    - Pelat helm Heavy-Alloy, tutup oktagonal & pelat Hazard ditancapkan paksa dengan paku bedah!
    """
    bm = bmesh.new()

    # 1. Posterior Rotting Hide -> Anterior Exposed Bleached Bloody Crocodilian Bone Skull!
    skull_st = [
        (Vector((0.0, 2.04,  0.08)), (0.74, 0.33)),
        (Vector((0.0, 2.52,  0.15)), (0.84, 0.32)),
        (Vector((0.0, 2.96,  0.13)), (0.56, 0.24)),
        (Vector((0.0, 3.46,  0.11)), (0.47, 0.19)),
        (Vector((0.0, 3.92,  0.10)), (0.43, 0.18)),
        (Vector((0.0, 4.22,  0.07)), (0.28, 0.13)),
    ]
    s_pts = catmull_rom_chain([s[0] for s in skull_st], 2)
    s_rads, s_mats = [], []
    for idx in range(len(s_pts)):
        u = idx / (len(s_pts) - 1)
        uf = u * (len(skull_st) - 1)
        i0 = min(len(skull_st) - 2, int(uf)); f = uf - i0
        s_rads.append((skull_st[i0][1][0] * (1 - f) + skull_st[i0 + 1][1][0] * f,
                       skull_st[i0][1][1] * (1 - f) + skull_st[i0 + 1][1][1] * f))
        if idx < len(s_pts) - 1:
            # Transition: Rotting mossy hide (rear) -> Torn bleeding flesh seam -> Exposed white skull bone (front)!
            if u < 0.34:
                s_mats.append(MAT_MOSS_SCALE)
            elif u < 0.48:
                s_mats.append(MAT_RAW_FLESH)
            else:
                s_mats.append(MAT_RIVER_BONE)

    add_lofted_form(bm, s_pts, s_rads, mat_idx=MAT_RIVER_BONE, seg_materials=s_mats,
                    sides=12, squareness=0.42, dorsal_excavate=0.15,
                    striation_amp=0.06, striation_freq=10.0, boil_amp=0.04, dome_caps=True, smooth=True)

    # Hollow Black Skeletal Nasal Bone Cavity at Exposed Skull Tip + Torn Flesh Flaps
    add_crisp_box(bm, Vector((0.0, 4.02, 0.19)), Vector((0, 1, -0.15)), Vector((0, 0.15, 1)),
                  0.24, 0.28, 0.10, MAT_MUD_GORE)
    add_lofted_form(bm, [Vector((0.0, 2.50, 0.00)), Vector((0.0, 3.35, -0.01)), Vector((0.0, 4.12, -0.01))],
                    [(0.52, 0.065), (0.39, 0.055), (0.22, 0.042)],
                    mat_idx=MAT_RAW_FLESH, sides=8, rib_amp=0.14, rib_freq=14.0, dome_caps=True, smooth=True)

    # === BRUTAL GRAFTED HEAVY-ALLOY CRANIAL HELMET + TRANSFIXION BONE PINS ===
    add_bolted_alloy_plate(
        bm, Vector((0.0, 2.44, 0.44)),
        Vector((0, 1, -0.05)), Vector((0, 0.05, 1.0)),
        0.68, 0.58, 0.09, mat_plate=MAT_HEAVY_ALLOY, mat_inlay=MAT_CARBON, bolts=True
    )
    add_octagonal_alloy_hatch(bm, Vector((0.0, 2.44, 0.49)), Vector((0, 1, 0)), Vector((0, 0.05, 1.0)),
                              radius=0.21, thickness=0.055)

    # Torn Snapped Iron Muzzle-Clamp Band + Hazard Bridge Plate riveted straight onto bare skull bone!
    add_bolted_alloy_plate(
        bm, Vector((0.0, 3.16, 0.31)),
        Vector((0, 1, -0.11)), Vector((0, 0.11, 0.99)),
        0.38, 0.46, 0.07, mat_plate=MAT_HEAVY_ALLOY, bolts=True
    )
    add_hazard_stripe_badge(
        bm, Vector((0.0, 3.18, 0.355)),
        Vector((0, 1, -0.11)), Vector((0, 0.11, 0.99)),
        width=0.20, length=0.28, height=0.028, n_stripes=4
    )

    for s in (-1.0, 1.0):
        # Snapped Rusted Muzzle Shackle Straps hanging broken off the bare bone snout!
        add_crisp_box(bm, Vector((0.44 * s, 3.56, 0.06)), Vector((0, 0.2, -1)), Vector((s, 0.1, 0.2)),
                      0.14, 0.26, 0.065, MAT_DRUM_RUST, top_mat=MAT_DARK_IRON)

        # Surgical Transfixion Bone-Pins skewered diagonally into the skull temples!
        add_surgical_transfixion_pin(
            bm, Vector((0.36 * s, 2.38, 0.36)), Vector((0.74 * s, 2.24, 0.62)),
            radius=0.024, mat_pin=MAT_DARK_IRON
        )

        # Jagged Bone & Alloy Brow Spikes over the Mutant Multi-Eye Socket
        add_bolted_alloy_plate(
            bm, Vector((0.37 * s, 2.72, 0.45)),
            Vector((0.12 * s, 1.0, -0.08)), Vector((0.45 * s, 0.06, 0.89)),
            0.22, 0.44, 0.075, mat_plate=MAT_HEAVY_ALLOY, bolts=False
        )
        add_bolted_alloy_plate(
            bm, Vector((0.78 * s, 2.46, 0.14)),
            Vector((-0.18 * s, 0.98, 0.0)), Vector((0.92 * s, 0.18, 0.34)),
            0.28, 0.44, 0.075, mat_plate=MAT_HEAVY_ALLOY, mat_inlay=MAT_DRUM_RUST, bolts=True
        )

    # 2. WRENCHED-OPEN SPLIT-BONE LOWER MANDIBLE + STRETCHED ORAL GORE TENDONS!
    j_pts = [
        Vector((0.0, 2.08, -0.14)),
        Vector((0.0, 2.64, -0.30)),
        Vector((0.0, 3.28, -0.36)),
        Vector((0.0, 3.86, -0.35)),
        Vector((0.0, 4.16, -0.28)),
    ]
    j_rads = [(0.70, 0.18), (0.72, 0.18), (0.45, 0.13), (0.38, 0.12), (0.23, 0.09)]
    j_mats = [MAT_MOSS_SCALE, MAT_RAW_FLESH, MAT_RIVER_BONE, MAT_RIVER_BONE]
    add_lofted_form(bm, j_pts, j_rads, mat_idx=MAT_RIVER_BONE, seg_materials=j_mats,
                    sides=10, squareness=0.40, rib_amp=0.05, rib_freq=12.0, dome_caps=True, smooth=True)
    add_lofted_form(bm, [p + Vector((0, 0, 0.065)) for p in j_pts[1:]],
                    [(r[0] * 0.80, 0.055) for r in j_rads[1:]],
                    mat_idx=MAT_RAW_FLESH, sides=8, dome_caps=True, smooth=True)

    # Writhing Parasitic Forked Tongue whipping upward out of the gullet!
    add_lofted_form(bm, [Vector((0.0, 2.38, -0.18)), Vector((0.0, 3.15, -0.22)), Vector((0.0, 3.72, -0.18))],
                    [(0.32, 0.07), (0.22, 0.06), (0.10, 0.04)],
                    mat_idx=MAT_RAW_FLESH, sides=6, dome_caps=True, smooth=True)
    for s in (-1.0, 1.0):
        add_razor_spike(bm, Vector((0.04 * s, 3.68, -0.18)), Vector((0.24 * s, 0.95, 0.18)),
                        Vector((0.35 * s, 0.3, -0.2)), length=0.42, rx_base=0.044, rz_base=0.025,
                        mat_idx=MAT_RAW_FLESH, segs=3)

        # VISCERAL SPLIT-JAW CHEEK SINEW STRANDS (3 stretched bloody flesh tendons bridging upper & lower jaw!)
        for st_y, st_r in ((2.58, 0.055), (2.82, 0.038), (3.04, 0.026)):
            xw = (0.64 - (st_y - 2.58) * 0.36) * s
            add_muscle_bundle(
                bm, Vector((xw, st_y, 0.03)), Vector((xw * 0.94, st_y - 0.04, -0.26)),
                Vector((-0.07 * s, -0.06, 0.0)), st_r, st_r * 1.15,
                mat_idx=MAT_RAW_FLESH, end_mat=MAT_RAW_FLESH
            )

    # 3. BLEEDING CHEEK GILL LACERATIONS + HYPER-ELONGATED ASYMMETRIC NEEDLE-FANG MASSACRE!
    n_teeth = CFG['teeth_pairs']
    for s in (-1.0, 1.0):
        for g_i in range(3):
            yg = 2.10 + g_i * 0.12
            add_razor_spike(bm, Vector((0.75 * s, yg, 0.02)), Vector((0.48 * s, -0.86, 0.14)),
                            Vector((0, -0.5, 0)), length=0.18, rx_base=0.032, rz_base=0.024,
                            mat_idx=MAT_GILL_EMBER, segs=3, sides=3, with_socket=True)

        for t_i in range(n_teeth):
            ut = t_i / max(1, n_teeth - 1)
            yt = 2.74 + ut * 1.38
            wx = 0.51 * (1.0 - 0.45 * ut) + 0.045 * math.sin(ut * math.pi * 2.5)
            # Chaotic crooked snaggletooth splay angle!
            splay = 0.14 + 0.16 * ((t_i * 7) % 3 - 1) * 0.5
            is_giant_upper = (t_i in (1, 4, 7, n_teeth - 2))
            is_giant_lower = (t_i in (0, 3, 6, n_teeth - 1))

            u_len = 0.34 if is_giant_upper else 0.20
            u_rad = 0.038 if is_giant_upper else 0.024
            add_razor_spike(
                bm, Vector((wx * s, yt, 0.01)),
                Vector((splay * s, 0.10, -0.97)), Vector((-0.08 * s, -0.24, 0.0)),
                length=u_len, rx_base=u_rad, rz_base=u_rad * 1.15,
                mat_idx=MAT_RIVER_BONE, segs=3, sides=4, with_socket=is_giant_upper
            )

            # Giant Anterior Lower Tusk literally PIERCES UP THROUGH THE BARE SNOUT BONE!
            yt_low = yt - 0.06
            is_snout_piercer = (t_i == n_teeth - 1)
            l_len = 0.48 if is_snout_piercer else (0.34 if is_giant_lower else 0.19)
            l_rad = 0.042 if is_snout_piercer else (0.038 if is_giant_lower else 0.023)
            add_razor_spike(
                bm, Vector(((wx - 0.02) * s, yt_low, -0.26)),
                Vector(((splay * 0.8) * s, 0.12, 0.98)), Vector((-0.06 * s, -0.14, 0.0)),
                length=l_len, rx_base=l_rad, rz_base=l_rad * 1.12,
                mat_idx=MAT_RIVER_BONE, segs=3, sides=4, with_socket=is_giant_lower
            )

    return finalize_part_object("Head", bm, col, mats, out_list)


def build_optic_visor(col, mats, out_list):
    """
    4. OpticVisor (V8.0 PARASITIC MULTI-EYE ABOMINATION CLUSTER â€” Neon):
    - Tiap sisi tengkorak ditumbuhi 3 BOLA MATA MUTAN ASIMETRIS (1 mata predator utama +
      2 mata tumor parasit liar yang menonjol tidak beraturan) + alur saraf optik menyala
      di sepanjang retakan tulang moncong!
    """
    bm = bmesh.new()

    for s in (-1.0, 1.0):
        # 1. Main Sunken Feral Predator Slit-Eye
        eye_pts = [
            Vector((0.30 * s, 2.86, 0.32)),
            Vector((0.42 * s, 2.75, 0.38)),
            Vector((0.46 * s, 2.63, 0.37)),
            Vector((0.35 * s, 2.53, 0.31)),
        ]
        add_lofted_form(bm, eye_pts, [(0.024, 0.020), (0.086, 0.070), (0.084, 0.068), (0.022, 0.018)],
                        mat_idx=MAT_BILE_ACID, sides=7, dome_caps=True, smooth=True)

        # 2. Two Asymmetric Parasitic Tumor-Eyes sprouting erratically around the orbital scar!
        p_eye1 = Vector((0.36 * s, 3.01, 0.28 + (0.02 if s > 0 else -0.01)))
        p_eye2 = Vector((0.50 * s, 2.52, 0.30 + (-0.02 if s > 0 else 0.025)))
        for pc, pr in ((p_eye1, 0.048), (p_eye2, 0.040)):
            add_bio_dome_lobe(bm, pc, rx=pr, ry=pr * 1.1, rz=pr * 0.9,
                              up_dir=Vector((0.82 * s, 0.35, 0.45)), rings_n=3, segs=6,
                              mat_idx=MAT_BILE_ACID, boil_amp=0.0)

        # 3. Jagged Glowing Cranial Nerve Fissure leaking acid-light along the exposed skull snout
        fiss_pts = [
            Vector((0.26 * s, 3.16, 0.24)),
            Vector((0.22 * s, 3.52, 0.21)),
            Vector((0.17 * s, 3.88, 0.18)),
        ]
        add_lofted_form(bm, fiss_pts, [(0.020, 0.016), (0.024, 0.018), (0.014, 0.012)],
                        mat_idx=MAT_BILE_ACID, sides=4, dome_caps=True, smooth=True)

    return finalize_part_object("OpticVisor", bm, col, mats, out_list)


def build_tail(col, mats, out_list):
    """
    5. Tail (V8.0 Flayed Cyber-Linkages & Executioner Saw-Cleaver Crest):
    - 5 pelana mekanik Heavy-Alloy dengan daging merah & ruas tulang putih terekspos di selanya,
      disambung deretan KAIT TULANG SABIT & PECAHAN PARANG BESI BERKARAT bergerigi di ujung ekor!
    """
    bm = bmesh.new()
    base = JOINTS["TailJoint"]

    ctrl = [
        base + Vector((0.0, 0.08, 0.0)),
        Vector(( 0.06, -3.45, -0.10)),
        Vector((-0.07, -4.44, -0.12)),
        Vector(( 0.05, -5.44, -0.06)),
        Vector(( 0.00, -6.42,  0.04)),
    ]
    pts = catmull_rom_chain(ctrl, subdivisions=max(2, CFG['tail_segs'] // 4))
    n_p = len(pts)
    rads, seg_mats = [], []
    for i in range(n_p):
        t = i / max(1, n_p - 1)
        rx = max(0.016, 0.50 * ((1.0 - t) ** 1.15))
        paddle_flare = 1.0 + 0.64 * math.sin(math.pi * min(1.0, t * 1.15))
        rz = max(0.028, 0.36 * ((1.0 - t * 0.80) ** 0.52) * paddle_flare)
        rads.append((rx, rz))
        if i < n_p - 1:
            # Alternating torn bloody myomere muscle gashes along the tail!
            seg_mats.append(MAT_RAW_FLESH if (i % 3 == 1 and t < 0.65) else MAT_MOSS_SCALE)

    add_lofted_form(
        bm, pts, rads, mat_idx=MAT_MOSS_SCALE, seg_materials=seg_mats, belly_mat_idx=MAT_SLIME_BELLY,
        sides=10, squareness=0.26, rib_amp=0.06, rib_freq=16.0,
        chevron_amp=0.09, chevron_freq=9.0,
        cap_start=True, dome_caps=True, taper_to_tip=True, smooth=True
    )

    # 1. 5 Cybernetic Heavy-Alloy Tail Linkages + Exposed Lateral Vertebral Bone Transverse Spikes!
    n_links = CFG['tail_links']
    cable_l, cable_r = [], []
    for lk_i in range(n_links):
        ul = 0.06 + (lk_i / max(1, n_links - 1)) * 0.44
        idx = min(n_p - 2, int(ul * (n_p - 1)))
        p_c = pts[idx]
        rx_c, rz_c = rads[idx]
        t_dir = (pts[idx + 1] - pts[max(0, idx - 1)]).normalized()

        saddle_arch = [
            p_c + Vector((-rx_c * 1.04, 0.0,  0.04)),
            p_c + Vector((-rx_c * 0.82, 0.0,  rz_c * 0.94)),
            p_c + Vector(( 0.0,         0.0,  rz_c * 1.12)),
            p_c + Vector(( rx_c * 0.82, 0.0,  rz_c * 0.94)),
            p_c + Vector(( rx_c * 1.04, 0.0,  0.04)),
        ]
        add_lofted_form(bm, saddle_arch, [(0.13 * (1.0 - 0.3 * ul), 0.065)] * 5,
                        mat_idx=MAT_HEAVY_ALLOY, end_mat_idx=MAT_DARK_IRON,
                        sides=4, squareness=0.68, smooth=False)
        add_crisp_box(bm, p_c + Vector((0, 0, rz_c * 1.14)), t_dir, Vector((0, 0, 1)),
                      rx_c * 0.70, 0.20, 0.08, MAT_CARBON, top_mat=MAT_HEAVY_ALLOY)

        # Lateral Bone Transverse Spikes piercing horizontally out of the tail flanks!
        for s in (-1.0, 1.0):
            add_razor_spike(bm, p_c + Vector((rx_c * 0.90 * s, 0.0, -0.02)),
                            Vector((0.88 * s, -0.45, 0.12)), Vector((0, -0.6, 0.2)),
                            length=0.24 * (1.0 - 0.3 * ul), rx_base=0.045, rz_base=0.036,
                            mat_idx=MAT_RIVER_BONE, segs=3)

        cable_l.append(p_c + Vector((-rx_c * 0.86, 0.0, rz_c * 0.78)))
        cable_r.append(p_c + Vector(( rx_c * 0.86, 0.0, rz_c * 0.78)))

    add_clamped_biocable(bm, cable_l, radius=0.032)
    add_clamped_biocable(bm, cable_r, radius=0.032)

    # 2. Wicked Executioner Saw-Cleaver & Hooked Bone-Scythe Dorsal Tail Crest!
    fin_roots, fin_tips = [], []
    for f_i in range(7):
        uf = 0.50 + f_i * 0.072
        idx = min(n_p - 2, int(uf * (n_p - 1)))
        p_f = pts[idx]
        rz_f = rads[idx][1]
        t_dir = (pts[idx + 1] - pts[max(0, idx - 1)]).normalized()
        root_p = p_f + Vector((0.0, 0.0, rz_f * 0.74))
        h_fin = 0.44 * math.sin(math.pi * (0.16 + 0.74 * (f_i / 6.0)))
        tip_p = root_p + Vector((0.0, 0.0, h_fin)) + t_dir * (h_fin * 0.52)
        fin_roots.append(root_p)
        fin_tips.append(tip_p)

        if f_i % 2 == 1:
            # Jagged Rusted Scrap-Cleaver Shrapnel Fin bolted into the tail blade!
            add_crisp_box(bm, root_p.lerp(tip_p, 0.52), t_dir, Vector((1, 0, 0)),
                          0.048, 0.26, h_fin * 0.92, MAT_DRUM_RUST, top_mat=MAT_DARK_IRON)

    add_rayed_swimming_fin(bm, fin_roots, fin_tips, Vector((1, 0, 0)),
                           ray_r=0.036, web_thick=0.020, mat_ray=MAT_RIVER_BONE, mat_web=MAT_RAW_FLESH)

    # Ventral Barbed Bone Hooks under the tail blade
    for v_i in range(4):
        uv = 0.34 + v_i * 0.15
        idx = min(n_p - 2, int(uv * (n_p - 1)))
        p_v = pts[idx]
        t_dir = (pts[idx + 1] - pts[max(0, idx - 1)]).normalized()
        add_razor_spike(bm, p_v - Vector((0.0, 0.0, rads[idx][1] * 0.80)),
                        (Vector((0.0, 0.0, -0.85)) + t_dir * 0.52), t_dir,
                        length=0.20, rx_base=0.032, rz_base=0.085, mat_idx=MAT_RIVER_BONE, segs=3)

    return finalize_part_object("Tail", bm, col, mats, out_list)


def build_sprawled_upper_leg(col, mats, out_list, leg_key, is_front=True):
    """
    6-9. FL/FR/RL/RR_UpperLeg (V8.0 Flayed Muscle, Bone Spurs & Impaled Alloy Pauldron):
    """
    bm = bmesh.new()
    hip, knee = JOINTS[leg_key]["Hip"], JOINTS[leg_key]["Knee"]
    s = 1.0 if hip.x > 0 else -1.0
    limb_ax = (knee - hip).normalized()

    # Exposed White Humerus / Femur Bone Core visible between flayed muscle strands!
    add_crisp_box(bm, (hip + knee) * 0.5, limb_ax, Vector((0, 0, 1)),
                  0.14, (knee - hip).length * 0.90, 0.14, MAT_RIVER_BONE)

    add_joint_socket_cuff(bm, hip, limb_ax, rx=0.24, rz=0.22, length=0.20, mat_outer=MAT_RAW_FLESH)
    add_joint_socket_cuff(bm, knee, limb_ax, rx=0.21, rz=0.20, length=0.18, mat_outer=MAT_RAW_FLESH)

    rx_m = 0.25 if is_front else 0.28
    rz_m = 0.23 if is_front else 0.26
    # Outer hide torn open to expose raw crimson muscle bundles!
    add_muscle_bundle(bm, hip, knee, Vector((0.10 * s,  0.15, 0.10)), rx_m, rz_m, mat_idx=MAT_MOSS_SCALE)
    add_muscle_bundle(bm, hip, knee, Vector((0.12 * s, -0.15, 0.04)), rx_m * 0.84, rz_m * 0.84, mat_idx=MAT_RAW_FLESH)
    add_muscle_bundle(bm, hip, knee, Vector((0.00,      0.00, -0.09)), rx_m * 0.72, rz_m * 0.72, mat_idx=MAT_SLIME_BELLY)

    # Bolted Heavy-Alloy Pauldron + Hazard Badge + Protruding Bone Elbow/Knee Spike!
    mid_p = hip.lerp(knee, 0.52) + Vector((0.12 * s, 0.02, 0.13))
    nrm_p = Vector((0.68 * s, 0.10 if is_front else -0.10, 0.72)).normalized()
    add_bolted_alloy_plate(
        bm, mid_p, limb_ax, nrm_p,
        0.30, (knee - hip).length * 0.56, 0.075,
        mat_plate=MAT_HEAVY_ALLOY, mat_inlay=MAT_CARBON, bolts=True
    )
    if is_front:
        add_hazard_stripe_badge(
            bm, mid_p + nrm_p * 0.048, limb_ax, nrm_p,
            width=0.14, length=0.24, height=0.026, n_stripes=3
        )
    # Jagged Bone Olecranon / Patella Spur bursting out of the joint!
    add_razor_spike(bm, knee + Vector((0.04 * s, -0.12 if is_front else 0.14, 0.08)),
                    Vector((0.28 * s, -0.78 if is_front else 0.78, 0.55)), Vector((0, 0, 1)),
                    length=0.28, rx_base=0.058, rz_base=0.068, mat_idx=MAT_RIVER_BONE, segs=3, with_socket=True)

    return finalize_part_object(f"{leg_key}_UpperLeg", bm, col, mats, out_list)


def build_sprawled_lower_leg(col, mats, out_list, leg_key, is_front=True):
    """
    10-13. FL/FR/RL/RR_LowerLeg (V8.0 Ilizarov Bone-Pinned Siege Gauntlets & Exposed Twin Bones):
    - Sepasang tulang putih (Radius/Ulna & Tibia/Fibula) terekspos di sela otot merah terkelupas!
    - Gauntlet Heavy-Alloy bergaris Hazard pada kaki depan kini ditembus PIN PAKU TULANG ORTOPEDI
      (transfixion pins) & bilah gergaji besi karat untuk mencabik mangsa!
    """
    bm = bmesh.new()
    knee, ankle = JOINTS[leg_key]["Knee"], JOINTS[leg_key]["Ankle"]
    s = 1.0 if knee.x > 0 else -1.0
    limb_ax = (ankle - knee).normalized()
    seg_len = (ankle - knee).length

    add_joint_socket_cuff(bm, knee, limb_ax, rx=0.20, rz=0.19, length=0.16, mat_outer=MAT_RAW_FLESH)
    add_joint_socket_cuff(bm, ankle, limb_ax, rx=0.18, rz=0.17, length=0.15, mat_outer=MAT_RAW_FLESH)

    # Twin Exposed Pale Forearm / Shin Bones + Striated Raw Crimson Tendons!
    for y_off in (-0.06, 0.06):
        p0, p1 = knee + Vector((0, y_off, 0)), ankle + Vector((0, y_off * 0.85, 0))
        add_crisp_box(bm, (p0 + p1) * 0.5, p1 - p0, Vector((1, 0, 0)),
                      0.082, (p1 - p0).length * 0.92, 0.082, MAT_RIVER_BONE)

    add_muscle_bundle(bm, knee, ankle, Vector(( 0.07 * s,  0.08, 0.02)), 0.18, 0.18, mat_idx=MAT_RAW_FLESH)
    add_muscle_bundle(bm, knee, ankle, Vector((-0.05 * s, -0.06, 0.00)), 0.16, 0.16, mat_idx=MAT_MOSS_SCALE)

    if is_front:
        g_mid = knee.lerp(ankle, 0.52)
        out_nrm = Vector((0.62 * s, 0.78, 0.08)).normalized()
        side_nrm = Vector((0.92 * s, -0.38, 0.05)).normalized()

        add_bolted_alloy_plate(
            bm, g_mid + out_nrm * 0.16, limb_ax, out_nrm,
            0.31, seg_len * 0.74, 0.09, mat_plate=MAT_HEAVY_ALLOY, bolts=True
        )
        add_hazard_stripe_badge(
            bm, g_mid + out_nrm * 0.212, limb_ax, out_nrm,
            width=0.15, length=seg_len * 0.50, height=0.032, n_stripes=5
        )
        add_bolted_alloy_plate(
            bm, g_mid + side_nrm * 0.17, limb_ax, side_nrm,
            0.23, seg_len * 0.66, 0.07, mat_plate=MAT_HEAVY_ALLOY, mat_inlay=MAT_CARBON, bolts=False
        )
        # Ilizarov External Bone-Transfixion Pins skewered straight through the gauntlet & forearm bone!
        for u_pin in (0.28, 0.74):
            p_c = knee.lerp(ankle, u_pin)
            add_surgical_transfixion_pin(
                bm, p_c - out_nrm * 0.12, p_c + out_nrm * 0.28,
                radius=0.021, mat_pin=MAT_DARK_IRON
            )
        # Jagged Rusted Ripper Saw-Blade sweeping backward/forward from the gauntlet!
        add_razor_spike(bm, g_mid + side_nrm * 0.14, Vector((0.28 * s, -0.86, -0.42)), limb_ax,
                        length=0.28, rx_base=0.036, rz_base=0.11, mat_idx=MAT_DRUM_RUST, segs=3)
    else:
        s_mid = knee.lerp(ankle, 0.50)
        h_nrm = Vector((0.84 * s, 0.52, 0.10)).normalized()
        add_bolted_alloy_plate(
            bm, s_mid + h_nrm * 0.15, limb_ax, h_nrm,
            0.23, seg_len * 0.56, 0.07, mat_plate=MAT_HEAVY_ALLOY, mat_inlay=MAT_CARBON, bolts=True
        )
        for u_c in (0.24, 0.76):
            add_lofted_form(
                bm, [knee.lerp(ankle, u_c - 0.05), knee.lerp(ankle, u_c + 0.05)],
                [(0.21, 0.20), (0.21, 0.20)],
                mat_idx=MAT_DRUM_RUST, end_mat_idx=MAT_DARK_IRON, sides=8, smooth=False
            )
        for pt_c in (knee + Vector((0.0, -0.22, -0.04)), ankle + Vector((0.0, -0.20, 0.06))):
            add_crisp_box(bm, pt_c, Vector((0, -1, 0)), Vector((0, 0, 1)),
                          0.16, 0.22, 0.10, MAT_RAW_FLESH, top_mat=MAT_DARK_IRON)

    # Tattered 3-Rayed Bone & Bloody-Membrane Posterior Fin
    ray_roots = [knee.lerp(ankle, 0.18 + 0.30 * r_i) + Vector((0.02 * s, -0.09, 0.0)) for r_i in range(3)]
    ray_tips = [rt + Vector((0.07 * s, -sp, 0.02)) for rt, sp in zip(ray_roots, (0.36, 0.45, 0.30))]
    add_rayed_swimming_fin(bm, ray_roots, ray_tips, Vector((s, -0.25, 0.1)),
                           ray_r=0.022, web_thick=0.016, mat_ray=MAT_RIVER_BONE, mat_web=MAT_RAW_FLESH)

    return finalize_part_object(f"{leg_key}_LowerLeg", bm, col, mats, out_list)


def build_webbed_amphibian_foot(col, mats, out_list, leg_key, is_front=True):
    """
    14-17. FL/FR/RL/RR_Foot (V8.0 Skeletal Phalanges, Tattered Webbing & Hooked Butcher Talons):
    - Jari-jari tulang amfibi menonjol kering dengan selaput renang robek cekung, taji tumit
      belakang, dan 4 CAKAR JAGAL TEBAL PANJANG bernoda darah di GroundZ = -1.88!
    """
    bm = bmesh.new()
    ankle = JOINTS[leg_key]["Ankle"]
    s = 1.0 if ankle.x > 0 else -1.0
    ground_z = JOINTS["GroundZ"]  # -1.88

    palm_y = ankle.y + (0.20 if is_front else 0.24)
    palm_c = Vector((ankle.x + 0.04 * s, palm_y, ground_z + 0.11))
    add_lofted_form(bm, [ankle, palm_c], [(0.18, 0.14), (0.28, 0.09)],
                    mat_idx=MAT_RAW_FLESH, belly_mat_idx=MAT_SLIME_BELLY,
                    sides=8, squareness=0.42, dome_caps=True, smooth=True)

    if is_front:
        add_bolted_alloy_plate(
            bm, palm_c + Vector((0.0, 0.02, 0.085)),
            Vector((0, 1, -0.22)), Vector((0, 0.22, 0.97)),
            0.29, 0.23, 0.05, mat_plate=MAT_HEAVY_ALLOY, bolts=False
        )
    # Rear Dewclaw / Calcaneus Bone Hook Spur!
    add_razor_spike(bm, Vector((ankle.x, ankle.y - 0.10, ground_z + 0.10)),
                    Vector((-0.15 * s, -0.92, -0.35)), Vector((0, -0.3, -0.6)),
                    length=0.22, rx_base=0.044, rz_base=0.052, mat_idx=MAT_RIVER_BONE, segs=3)

    toe_offsets = [
        (-0.22 * s, 0.36),
        (-0.04 * s, 0.47),
        ( 0.13 * s, 0.45),
        ( 0.25 * s, 0.31),
    ]
    if s < 0:
        toe_offsets = list(reversed(toe_offsets))

    toe_roots, toe_tips = [], []
    for dx, dy in toe_offsets:
        k0 = palm_c + Vector((dx * 0.36, 0.04, -0.01))
        k1 = Vector((palm_c.x + dx * 0.68, palm_c.y + dy * 0.52, ground_z + 0.125))  # Higher spidery arched bone knuckle!
        k2 = Vector((palm_c.x + dx,        palm_c.y + dy,        ground_z + 0.058))
        toe_roots.append(k0)
        toe_tips.append(k2)

        # Exposed Bony Phalanges Digits!
        add_lofted_form(bm, [k0, k1, k2], [(0.056, 0.048), (0.062, 0.054), (0.050, 0.044)],
                        mat_idx=MAT_RIVER_BONE, seg_materials=[MAT_RAW_FLESH, MAT_RIVER_BONE],
                        sides=5, dome_caps=True, smooth=False)

        # Wickedly Hooked, Longer Blood-Stained Butcher Claws gripping GroundZ = -1.88!
        c_dir = Vector((dx * 0.42, dy, -0.22)).normalized()
        c_tip = k2 + Vector((c_dir.x * 0.25, c_dir.y * 0.25, -0.058))
        add_lofted_form(bm, [k2, k2.lerp(c_tip, 0.48) + Vector((0, 0, 0.024)), c_tip],
                        [(0.062, 0.058), (0.046, 0.044), (0.006, 0.006)],
                        mat_idx=MAT_RIVER_BONE, sides=4, cap_start=True, taper_to_tip=True, smooth=False)

    # Deeply Notched, Tattered Slimy Webbing stretched between the bony toes
    for w_i in range(3):
        r_a, t_a = toe_roots[w_i], toe_tips[w_i]
        r_b, t_b = toe_roots[w_i + 1], toe_tips[w_i + 1]
        rim_mid = ((t_a + t_b) * 0.5).lerp((r_a + r_b) * 0.5, 0.34)  # Deeper ragged tear notch!
        rim_mid.z = ground_z + 0.045
        mid_r = (r_a + r_b) * 0.5
        w_grid = [
            [Vector((r_a.x, r_a.y, ground_z + 0.075)), Vector((mid_r.x, mid_r.y, ground_z + 0.075)), Vector((r_b.x, r_b.y, ground_z + 0.075))],
            [Vector((r_a.lerp(t_a, 0.50).x, r_a.lerp(t_a, 0.50).y, ground_z + 0.060)),
             Vector((mid_r.lerp(rim_mid, 0.55).x, mid_r.lerp(rim_mid, 0.55).y, ground_z + 0.052)),
             Vector((r_b.lerp(t_b, 0.50).x, r_b.lerp(t_b, 0.50).y, ground_z + 0.060))],
            [Vector((t_a.x, t_a.y, ground_z + 0.048)), rim_mid, Vector((t_b.x, t_b.y, ground_z + 0.048))],
        ]
        add_curved_shell_plate(bm, w_grid, Vector((0, 0, 1)), thickness=0.018,
                               mat_outer=MAT_SLIME_BELLY, mat_inner=MAT_RAW_FLESH,
                               solid_back=True, smooth_faces=True)

    for v in bm.verts:
        if v.co.z < ground_z:
            v.co.z = ground_z
    min(bm.verts, key=lambda v: v.co.z).co.z = ground_z

    return finalize_part_object(f"{leg_key}_Foot", bm, col, mats, out_list)


def build_river_shell_plate(col, mats, out_list):
    """
    18. Comp_RiverShellPlate (V8.0 "CONTAINMENT BREACH" MUTATED HEAVY-ALLOY & BONE-HORN CARAPACE):
    - Mempertahankan 100% arsitektur armor kreatif V7.0 (Winged Neck-Gorget, Multi-Tiered Heavy-Alloy
      & Carbon Deck, Jagged Wing-Flank Pauldrons + 3D Hazard Stripes & Thermal Louvers, 2 Octagonal
      Reactor Hatches, Twin Hydraulic Pistons, 4 Braided Bio-Cables, & Plakat "DANGER"),
    - DITAMBAH ELEMEN HORROR "CONTAINMENT BREACH":
      * Tanduk Tulang Snapping-Turtle Raksasa Berdarah & Besi Beton (Rebar) Bengkok yang JEBOL
        menembus keluar dari celah tumor daging merah di antara pelat armor!
      * Rantai besi belenggu putus (3D Broken Shackle Chains) & kait daging berkarat menggantung
        di sayap pauldron bahu!
    """
    bm = bmesh.new()
    exp_v = Vector((0.0, 0.0, EXPLODED_COMP_OFFSET * 0.85))

    # 1. Main Sculpted Multi-Ribbed Dorsal Carapace with Lateral Gill-Window Cutouts
    nu, nv = CFG['shell_u'], CFG['shell_v']
    grid = []
    for i in range(nu):
        u = i / (nu - 1)
        y = -0.52 + u * 2.52
        gill_window_indent = 0.24 * math.exp(-(((u - 0.62) / 0.20) ** 2.0))
        arch_len = math.sin(math.pi * (0.10 + 0.80 * u))
        row = []
        for j in range(nv):
            v = (j / (nv - 1)) * 2.0 - 1.0
            half_w = 1.12 + 0.24 * arch_len - gill_window_indent
            z_arch = 0.98 + 0.14 * arch_len - (v * v) * (0.44 - 0.12 * gill_window_indent)
            row.append(Vector((v * half_w, y, z_arch)) + exp_v)
        grid.append(row)

    add_curved_shell_plate(
        bm, grid, outward_hint=Vector((0.0, 0.0, 1.0)), thickness=0.11,
        mat_outer=MAT_HEAVY_ALLOY, mat_inner=MAT_CARBON,
        hoop_rows=(1, nu // 2, nu - 2), carbon_inset_rect=(1, nu - 2, 2, nv - 3),
        scars=((0.16, 0.20, 0.84, 0.80, 0.88), (0.76, 0.18, 0.24, 0.82, 0.82)), solid_back=True
    )

    # 2. High Flared Winged Neck-Gorget Bastion + Glowing Slatted Thermal Vents
    g_nu, g_nv = 5, 7
    gorget_grid = []
    for i in range(g_nu):
        u = i / (g_nu - 1)
        y = 1.48 + u * 0.90
        flare_u = 1.0 + 0.18 * u
        row = []
        for j in range(g_nv):
            v = (j / (g_nv - 1)) * 2.0 - 1.0
            wing_lift = 0.16 * (abs(v) ** 1.5)
            saw_y = (0.10 * math.cos(v * math.pi * 3.0)) if i == g_nu - 1 else 0.0
            row.append(Vector((v * (1.06 * flare_u), y + saw_y, 1.12 + u * 0.14 - (v * v) * 0.34 + wing_lift)) + exp_v)
        gorget_grid.append(row)

    add_curved_shell_plate(
        bm, gorget_grid, outward_hint=Vector((0.0, 0.25, 0.96)), thickness=0.10,
        mat_outer=MAT_HEAVY_ALLOY, mat_inner=MAT_CARBON,
        hoop_rows=(g_nu - 2,), seam_cols=(g_nv // 2,), solid_back=True
    )

    for s in (-1.0, 1.0):
        vent_c = Vector((0.46 * s, 1.94, 1.18)) + exp_v
        add_crisp_box(bm, vent_c, Vector((0, 1, 0.15)), Vector((0.35 * s, -0.15, 0.92)),
                      0.34, 0.42, 0.06, MAT_DARK_IRON, top_mat=MAT_GILL_EMBER)
        for sl_i in range(3):
            add_crisp_box(bm, vent_c + Vector((0, (sl_i - 1) * 0.12, 0.04)), Vector((0, 1, 0)),
                          Vector((0.35 * s, -0.35, 0.86)), 0.30, 0.045, 0.035, MAT_HEAVY_ALLOY)

    # 3. Jagged Wing-Flank Shoulder Pauldrons + 3D Hazard Stripes + Louvers + BROKEN CHAINS & BONE HORNS!
    for s in (-1.0, 1.0):
        wing_grid = []
        for i in range(5):
            u = i / 4.0
            y = 0.02 + u * 1.62
            row = []
            for j in range(4):
                v = j / 3.0
                saw_edge = (0.13 * (1.0 if (i % 2 == 0) else -0.65)) if j == 3 else 0.0
                row.append(Vector((s * (0.92 + v * 0.68 + saw_edge), y, 1.00 - v * 0.42 + 0.08 * math.sin(math.pi * u))) + exp_v)
            wing_grid.append(row)

        add_curved_shell_plate(
            bm, wing_grid, outward_hint=Vector((0.55 * s, 0.0, 0.83)), thickness=0.09,
            mat_outer=MAT_HEAVY_ALLOY, mat_inner=MAT_DRUM_RUST,
            carbon_inset_rect=(1, 3, 1, 2), solid_back=True
        )

        w_nrm = Vector((0.55 * s, 0.05, 0.83)).normalized()
        add_hazard_stripe_badge(bm, Vector((1.26 * s, 1.30, 0.86)) + exp_v,
                                Vector((0, 1, 0)), w_nrm, width=0.24, length=0.38, height=0.036, n_stripes=4)
        add_hazard_stripe_badge(bm, Vector((1.22 * s, 0.32, 0.84)) + exp_v,
                                Vector((0, 1, 0)), w_nrm, width=0.22, length=0.34, height=0.034, n_stripes=4)

        louver_c = Vector((1.24 * s, 0.82, 0.86)) + exp_v
        add_crisp_box(bm, louver_c, Vector((0, 1, 0)), w_nrm, 0.24, 0.40, 0.045, MAT_DARK_IRON, top_mat=MAT_GILL_EMBER)
        for lv_i in range(3):
            add_crisp_box(bm, louver_c + Vector((0, (lv_i - 1) * 0.11, 0.025)),
                          Vector((0, 1, 0)), w_nrm, 0.22, 0.042, 0.032, MAT_HEAVY_ALLOY)

        # CONTAINMENT BREACH HORROR: Mutated Tumor Flesh + Giant Crooked Bone Horn bursting through Armor Seam!
        for yh, h_len in ((0.18, 0.42), (0.94, 0.48), (1.64, 0.38)):
            breach_pt = Vector((0.86 * s, yh, 1.06)) + exp_v
            add_razor_spike(
                bm, breach_pt,
                Vector((0.46 * s, -0.58, 0.67)), Vector((0.15 * s, -0.5, 0.85)),
                length=h_len, rx_base=0.095, rz_base=0.115,
                mat_idx=MAT_RIVER_BONE, segs=4, sides=4, with_socket=True, socket_mat=MAT_RAW_FLESH
            )

        # Broken Rusted Restraint Chain dangling from Outer Shoulder Wing!
        add_rusted_chain_lashing(
            bm, [
                Vector((1.52 * s, 0.78, 0.66)) + exp_v,
                Vector((1.62 * s, 0.72, 0.42)) + exp_v,
                Vector((1.56 * s, 0.64, 0.16)) + exp_v,
            ], link_count=CFG['chain_links'], link_r=0.058, tube_r=0.018
        )

    # 4. Dorsal Spine-Locks, Twin Hydraulic Pistons, Braided Bio-Cables, Octagonal Hatches & Rear DANGER Gate
    for k_sp, y_sp in enumerate((-0.24, 0.44, 1.12, 1.78)):
        z_sp = 1.16 + (0.06 if k_sp in (1, 2) else 0.0)
        add_bolted_alloy_plate(bm, Vector((0.0, y_sp, z_sp)) + exp_v,
                               Vector((0, 1, 0)), Vector((0, 0, 1)),
                               0.44, 0.40, 0.14, mat_plate=MAT_HEAVY_ALLOY, mat_inlay=MAT_CARBON, bolts=True)

    for s in (-1.0, 1.0):
        add_hydraulic_piston(bm, Vector((0.24 * s, 0.92, 1.22)) + exp_v, Vector((1.06 * s, 0.28, 0.90)) + exp_v, radius=0.072)
        add_hydraulic_piston(bm, Vector((0.26 * s, 1.66, 1.22)) + exp_v, Vector((0.98 * s, 1.24, 0.96)) + exp_v, radius=0.054)
        add_clamped_biocable(bm, [
            Vector((0.34 * s, 2.24, 1.18)) + exp_v,
            Vector((0.64 * s, 1.38, 1.08)) + exp_v,
            Vector((0.58 * s, 0.42, 1.06)) + exp_v,
            Vector((0.38 * s, -0.46, 0.96)) + exp_v,
        ], radius=0.048)

    for y_oct, r_oct in ((0.78, 0.31), (1.45, 0.27)):
        add_octagonal_alloy_hatch(bm, Vector((0.0, y_oct, 1.24)) + exp_v,
                                  Vector((0, 1, 0)), Vector((0, 0, 1)), radius=r_oct, thickness=0.065)

    rear_gate = Vector((0.0, -0.54, 0.96)) + exp_v
    gate_nrm = Vector((0, -0.92, 0.38)).normalized()
    add_bolted_alloy_plate(bm, rear_gate, Vector((0, 0.38, 0.92)), gate_nrm,
                           0.72, 0.36, 0.095, mat_plate=MAT_HEAVY_ALLOY, mat_inlay=MAT_CARBON, bolts=True)
    add_crisp_box(bm, rear_gate + gate_nrm * 0.06, Vector((0, 0.38, 0.92)), gate_nrm,
                  0.30, 0.16, 0.035, MAT_DARK_IRON, top_mat=MAT_GILL_EMBER)
    for s in (-1.0, 1.0):
        add_crisp_box(bm, rear_gate + Vector((0.24 * s, 0, 0)) + gate_nrm * 0.055,
                      Vector((0, 0.38, 0.92)), gate_nrm, 0.10, 0.18, 0.030, MAT_HAZARD_YELLOW)

    return finalize_part_object("Comp_RiverShellPlate", bm, col, mats, out_list)


def build_gill_thermal_core(col, mats, out_list):
    """
    19. Comp_GillThermalCore (V8.0 Blazing Rib-Furnace & Barbed Parasitic Gill-Tentacles):
    """
    bm = bmesh.new()
    exp_v = Vector((0.0, 0.0, EXPLODED_COMP_OFFSET * 0.35))

    core_pts = [Vector((0.0, 0.24, 0.54)) + exp_v, Vector((0.0, 1.18, 0.62)) + exp_v, Vector((0.0, 2.02, 0.50)) + exp_v]
    add_lofted_form(bm, core_pts, [(0.44, 0.20), (0.68, 0.26), (0.46, 0.20)],
                    mat_idx=MAT_GILL_EMBER, sides=10, rib_amp=0.14, rib_freq=10.0, boil_amp=0.06, dome_caps=True, smooth=True)

    n_slats = CFG['gill_slats']
    for s in (-1.0, 1.0):
        bed_pts = [
            Vector((0.72 * s, 0.32, 0.34)) + exp_v,
            Vector((0.94 * s, 0.96, 0.40)) + exp_v,
            Vector((0.86 * s, 1.66, 0.36)) + exp_v,
        ]
        add_lofted_form(bm, bed_pts, [(0.24, 0.20), (0.33, 0.26), (0.24, 0.20)],
                        mat_idx=MAT_GILL_EMBER, sides=7, dome_caps=True, smooth=True)

        for sl_i in range(n_slats):
            us = sl_i / max(1, n_slats - 1)
            ys = 0.42 + us * 1.18
            xs = (0.99 + 0.12 * math.sin(math.pi * us)) * s
            zs = 0.38 + 0.05 * math.sin(math.pi * us)
            slat_fwd = Vector((0.25 * s, -0.22, 0.94)).normalized()
            slat_nrm = Vector((0.88 * s, 0.35, -0.30)).normalized()
            add_crisp_box(bm, Vector((xs, ys, zs)) + exp_v, slat_fwd, slat_nrm, 0.075, 0.44, 0.16, MAT_GILL_EMBER)
            if sl_i < n_slats - 1:
                add_crisp_box(bm, Vector((xs * 1.03, ys + 0.09, zs)) + exp_v, slat_fwd, slat_nrm, 0.045, 0.48, 0.18, MAT_DARK_IRON)

        # Writhing Barbed Parasitic Axolotl Gill-Tentacles erupting from raw neck wounds!
        n_pairs = CFG['gill_pairs']
        n_fil = CFG['gill_filaments']
        for g_idx in range(n_pairs):
            u = g_idx / max(1, n_pairs - 1)
            y_root = 1.46 + u * 0.56
            z_root = 0.46 - u * 0.06
            root_p = Vector((0.56 * s, y_root, z_root)) + exp_v
            mid_p  = Vector((1.06 * s, y_root - 0.14, z_root + 0.04)) + exp_v
            tip_p  = Vector((1.48 * s, y_root - 0.38, z_root - 0.06)) + exp_v

            stalk_pts = catmull_rom_chain([root_p, mid_p, tip_p], subdivisions=2)
            s_rads = [(max(0.014, 0.092 * ((1.0 - k / (len(stalk_pts) - 1)) ** 0.65)),
                       max(0.012, 0.074 * ((1.0 - k / (len(stalk_pts) - 1)) ** 0.65)))
                      for k in range(len(stalk_pts))]
            add_lofted_form(bm, stalk_pts, s_rads, mat_idx=MAT_GILL_EMBER, sides=5,
                            end_mat_idx=MAT_RAW_FLESH, cap_start=True, taper_to_tip=True, smooth=True)

            for f_i in range(n_fil):
                tf = 0.22 + 0.62 * (f_i / max(1, n_fil - 1))
                b_pt = root_p.lerp(tip_p, tf)
                f_dir = Vector((0.55 * s, -0.76, 0.36 if (f_i % 2 == 0) else -0.32)).normalized()
                add_razor_spike(bm, b_pt, f_dir, Vector((0.15 * s, -0.6, 0.3)),
                                length=0.26 * (1.0 - 0.25 * tf), rx_base=0.030, rz_base=0.022,
                                mat_idx=(MAT_RIVER_BONE if f_i == n_fil - 1 else MAT_GILL_EMBER), segs=3, sides=3)

    return finalize_part_object("Comp_GillThermalCore", bm, col, mats, out_list)


def build_bile_sac(col, mats, out_list):
    """
    20. Comp_BileSac (V8.0 WIRE-STRANGLED ULCERATED ACID-TUMOR SAC -> Drops CrawlerBileGland_T2):
    - Kantung tumor asam berbisul asimetris yang TERCEKIK sabuk kawat besi berkarat hingga
      membelah jaringan daging merah, dibelit pembuluh varises hitam/merah & pin bedah!
    """
    bm = bmesh.new()
    exp_v = Vector((0.0, EXPLODED_COMP_OFFSET * 0.35, -EXPLODED_COMP_OFFSET * 0.65))

    collar_pts = [Vector((0.0, 1.18, -0.32)) + exp_v, Vector((0.0, 1.94, -0.24)) + exp_v, Vector((0.0, 2.70, -0.18)) + exp_v]
    add_lofted_form(bm, collar_pts, [(0.44, 0.13), (0.62, 0.16), (0.40, 0.11)],
                    mat_idx=MAT_RAW_FLESH, sides=10, rib_amp=0.10, rib_freq=12.0, dome_caps=True, smooth=True)

    # Strangling Rusted-Iron Barbed Wire Ring pinching a deep bloody waist into the glowing tumor sac!
    wire_arch = [
        Vector((-0.52, 1.54, -0.36)) + exp_v,
        Vector((-0.58, 1.96, -0.44)) + exp_v,
        Vector(( 0.00, 2.48, -0.42)) + exp_v,
        Vector(( 0.58, 1.96, -0.44)) + exp_v,
        Vector(( 0.52, 1.54, -0.36)) + exp_v,
    ]
    add_lofted_form(bm, wire_arch, [(0.038, 0.032)] * 5,
                    mat_idx=MAT_DRUM_RUST, end_mat_idx=MAT_DARK_IRON, sides=4, smooth=False)

    # Central Distended Acid-Tumor Sac + 6 Asymmetric Weeping Ulcer Boils!
    add_bio_dome_lobe(
        bm, Vector((0.0, 1.96, -0.52)) + exp_v,
        rx=0.58, ry=0.76, rz=0.42,
        up_dir=Vector((0.0, 0.22, -0.97)),
        rings_n=5, segs=CFG['sac_sides'], mat_idx=MAT_BILE_ACID, boil_amp=0.12
    )

    lobe_specs = [
        ( 0.44, 2.06, -0.46, 0.32, 0.40, 0.28),
        (-0.42, 1.92, -0.48, 0.34, 0.42, 0.29),
        ( 0.28, 1.54, -0.50, 0.25, 0.30, 0.23),
        (-0.30, 2.38, -0.40, 0.24, 0.28, 0.21),
        ( 0.14, 2.32, -0.66, 0.22, 0.26, 0.20),
    ]
    for lx, ly, lz, rx, ry, rz in lobe_specs:
        s_dir = 1.0 if lx >= 0 else -1.0
        add_bio_dome_lobe(
            bm, Vector((lx, ly, lz)) + exp_v, rx=rx, ry=ry, rz=rz,
            up_dir=Vector((0.58 * s_dir, 0.22, -0.78)),
            rings_n=4, segs=8, mat_idx=MAT_BILE_ACID, boil_amp=0.10
        )

    for s in (-1.0, 1.0):
        # Swollen Varicose Gore & Crimson Arteries + Surgical Drainage Pin skewering the sac!
        for idx_v, v_off in enumerate((-0.32, 0.00, 0.30)):
            add_cable_or_vein(bm, [
                Vector((0.46 * s, 1.96 + v_off, -0.22)) + exp_v,
                Vector((0.66 * s, 2.00 + v_off * 1.05, -0.48)) + exp_v,
                Vector((0.38 * s, 2.02 + v_off, -0.78)) + exp_v,
                Vector((0.05 * s, 1.98 + v_off * 0.5, -0.92)) + exp_v,
            ], radius=0.028, mat_idx=(MAT_RAW_FLESH if idx_v == 1 else MAT_MUD_GORE), ribs=True)

    return finalize_part_object("Comp_BileSac", bm, col, mats, out_list)


def build_webbed_leg_tendon(col, mats, out_list, is_right=False):
    """
    21 & 22. Comp_LeftWebbedTendon & Comp_RightWebbedTendon (V8.0 Barbed Bio-Sinew & Torn Membrane):
    """
    bm = bmesh.new()
    leg_key = "RR" if is_right else "RL"
    knee, ankle = JOINTS[leg_key]["Knee"], JOINTS[leg_key]["Ankle"]
    s = 1.0 if is_right else -1.0
    exp_v = Vector((s * EXPLODED_COMP_OFFSET * 0.25, -EXPLODED_COMP_OFFSET * 0.55, 0.0))

    p_top = knee + Vector((0.0, -0.24, -0.04)) + exp_v
    p_bot = ankle + Vector((0.0, -0.22,  0.06)) + exp_v
    t_dir = (p_bot - p_top).normalized()

    add_joint_socket_cuff(bm, p_top + t_dir * 0.04, t_dir, rx=0.11, rz=0.10, length=0.12,
                          mat_outer=MAT_RAW_FLESH, mat_fold=MAT_DARK_IRON)
    add_joint_socket_cuff(bm, p_bot - t_dir * 0.04, t_dir, rx=0.10, rz=0.09, length=0.12,
                          mat_outer=MAT_RAW_FLESH, mat_fold=MAT_DARK_IRON)

    core_pts = [p_top.lerp(p_bot, k / 6.0) for k in range(7)]
    core_rads = [((0.058, 0.068) if k in (0, 6) else ((0.092, 0.104) if k % 2 == 1 else (0.072, 0.082))) for k in range(7)]
    add_lofted_form(bm, core_pts, core_rads, mat_idx=MAT_WEBBED_TEAL, sides=6, dome_caps=True, smooth=True)

    for x_off in (-0.075, 0.075):
        add_muscle_bundle(
            bm, p_top + Vector((x_off, 0.02, -0.02)), p_bot + Vector((x_off * 0.85, 0.02, 0.02)),
            Vector((x_off * 0.4, -0.06, 0.0)), rx_mid=0.038, rz_mid=0.046,
            mat_idx=MAT_RAW_FLESH, end_mat=MAT_MUD_GORE
        )

    ray_roots = [p_top.lerp(p_bot, 0.15), p_top.lerp(p_bot, 0.50), p_top.lerp(p_bot, 0.85)]
    ray_tips = [
        ray_roots[0] + Vector((0.04 * s, -0.24, -0.02)),
        ray_roots[1] + Vector((0.06 * s, -0.32,  0.00)),
        ray_roots[2] + Vector((0.03 * s, -0.20,  0.02)),
    ]
    add_rayed_swimming_fin(bm, ray_roots, ray_tips, Vector((s, -0.25, 0.1)),
                           ray_r=0.020, web_thick=0.016, mat_ray=MAT_RIVER_BONE, mat_web=MAT_WEBBED_TEAL)

    name = "Comp_RightWebbedTendon" if is_right else "Comp_LeftWebbedTendon"
    return finalize_part_object(name, bm, col, mats, out_list)

# ==============================================================================
# OPTIONAL CLEAN .GLB EXPORTER + CILIWUNG UNDERBRIDGE MURKY LIGHTING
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


def setup_ciliwung_river_studio():
    st_name = "MHA_Studio_DoNotExport"
    st_col = bpy.data.collections.get(st_name) or bpy.data.collections.new(st_name)
    if st_name not in bpy.context.scene.collection.children:
        bpy.context.scene.collection.children.link(st_col)

    lights = [
        ("CLC_BridgeSunKey",    'AREA', ( 5.8,  6.8,  4.6), 680.0, (0.98, 0.96, 0.90), 3.0),
        ("CLC_AcidBileBounce",  'AREA', ( 2.8,  5.2, -1.5), 270.0, (0.68, 1.00, 0.25), 2.5),
        ("CLC_ThermalGillRim",  'AREA', (-5.5,  1.5,  3.2), 450.0, (1.00, 0.38, 0.16), 2.6),
        ("CLC_MurkyWaterFill",  'AREA', (-5.4, -6.0,  2.0), 300.0, (0.42, 0.72, 0.66), 3.6),
    ]
    target = Vector((0.0, 0.45, -0.30))
    for nm, ltype, pos, energy, color, sz in lights:
        ld = bpy.data.lights.new(nm, type=ltype)
        ld.energy = energy; ld.color = color; ld.size = sz
        lo = bpy.data.objects.new(nm, ld); lo.location = Vector(pos)
        lo.rotation_euler = (target - lo.location).to_track_quat('-Z', 'Y').to_euler()
        st_col.objects.link(lo)

    cam_d = bpy.data.cameras.new("CLC_Camera"); cam_d.lens = 42.0
    cam_o = bpy.data.objects.new("CLC_Camera", cam_d)
    cam_o.location = Vector((-6.5, 7.3, 1.55))
    cam_o.rotation_euler = (Vector((0.0, 0.45, -0.35)) - cam_o.location).to_track_quat('-Z', 'Y').to_euler()
    st_col.objects.link(cam_o)
    scn = bpy.context.scene
    scn.camera = cam_o

    world = scn.world or bpy.data.worlds.new("CLC_World")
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
        bg_cam.inputs[0].default_value = (0.014, 0.018, 0.016, 1.0); bg_cam.inputs[1].default_value = 1.0

        bg_ref = wn.new('ShaderNodeBackground'); bg_ref.location = (180, 120); bg_ref.inputs[1].default_value = 1.65
        tc = wn.new('ShaderNodeTexCoord'); tc.location = (-680, 120)
        sep = wn.new('ShaderNodeSeparateXYZ'); sep.location = (-460, 120)
        m_add = wn.new('ShaderNodeMath'); m_add.operation = 'MULTIPLY_ADD'; m_add.location = (-260, 120)
        m_add.inputs[1].default_value = 0.5; m_add.inputs[2].default_value = 0.5
        cr_env = add_ramp(wn, (-60, 150), [
            (0.00, (0.016, 0.015, 0.011, 1.0)),
            (0.47, (0.016, 0.024, 0.019, 1.0)),
            (0.52, (0.16,  0.21,  0.18,  1.0)),
            (0.76, (0.028, 0.036, 0.032, 1.0)),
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
# ENTRY POINT + KONTRAK 22-PART & PROPORSI CILIWUNGCRAWLER V8.0 (BIO-HORROR) AUDITOR
# ==============================================================================
def build_ciliwungcrawler_biohorror_v8():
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
    build_lower_torso(col, mats, created)
    head_obj = build_head(col, mats, created)
    build_optic_visor(col, mats, created)
    tail_obj = build_tail(col, mats, created)

    for fk in ("FL", "FR"):
        build_sprawled_upper_leg(col, mats, created, fk, is_front=True)
        build_sprawled_lower_leg(col, mats, created, fk, is_front=True)
        build_webbed_amphibian_foot(col, mats, created, fk, is_front=True)

    for rk in ("RL", "RR"):
        build_sprawled_upper_leg(col, mats, created, rk, is_front=False)
        build_sprawled_lower_leg(col, mats, created, rk, is_front=False)
        build_webbed_amphibian_foot(col, mats, created, rk, is_front=False)

    # B. 5 Destructible Components (Comp_*) dari 4 Kategori HZD Spec
    build_river_shell_plate(col, mats, created)
    build_gill_thermal_core(col, mats, created)
    build_bile_sac(col, mats, created)
    build_webbed_leg_tendon(col, mats, created, is_right=False)
    build_webbed_leg_tendon(col, mats, created, is_right=True)

    if SETUP_PRESENTATION:
        setup_ciliwung_river_studio()

    total_verts, total_tris = 0, 0
    max_part_name, max_part_tris = "", 0
    all_xs = []
    print("\n" + "=" * 78)
    print(f" ROBLOX 22-PART RIG & SPEC AUDIT: CILIWUNGCRAWLER V8.0 (BIO-HORROR) [{ROBLOX_PRESET}]")
    print("=" * 78)
    for o in created:
        v_cnt = len(o.data.vertices)
        t_cnt = sum(len(p.vertices) - 2 for p in o.data.polygons)
        total_verts += v_cnt; total_tris += t_cnt
        if t_cnt > max_part_tris:
            max_part_tris, max_part_name = t_cnt, o.name
        all_xs.extend(v.co.x for v in o.data.vertices)
        print(f"  {o.name:<28} | {v_cnt:>5,} verts | {t_cnt:>5,} tris")

    snout_y = max(v.co.y for v in head_obj.data.vertices)
    tail_base_y = JOINTS["TailJoint"].y
    body_len = snout_y - tail_base_y

    tail_ys = [v.co.y for v in tail_obj.data.vertices]
    tail_len = tail_base_y - min(tail_ys)

    stance_width = max(all_xs) - min(all_xs)

    ut_vs = [v.co for v in ut_obj.data.vertices]
    cx = 0.5 * (min(v.x for v in ut_vs) + max(v.x for v in ut_vs))
    cy = 0.5 * (min(v.y for v in ut_vs) + max(v.y for v in ut_vs))
    cz = 0.5 * (min(v.z for v in ut_vs) + max(v.z for v in ut_vs))

    print("-" * 78)
    print(f"  TOTAL ({len(created)} MeshParts)        | {total_verts:>5,} verts | {total_tris:>5,} tris")
    print(f"  HEAVIEST PART                : {max_part_name} ({max_part_tris:,} tris)")
    print(f"  HipHeight / GroundZ          : {JOINTS['HipHeight']:.2f} / {JOINTS['GroundZ']:.2f} studs [Spec: 1.80 - 2.00]")
    print(f"  Snout-to-TailBase Length     : {body_len:.2f} studs  [Spec: 6.40 - 7.20]")
    print(f"  Tail Length                  : {tail_len:.2f} studs  [Spec: 3.50 - 4.00]")
    print(f"  Sprawled Stance Width        : {stance_width:.2f} studs  [Spec: 3.80 - 4.40]")
    print(f"  UpperTorso Center (Blender)  : ({cx:.4f}, {cy:.4f}, {cz:.4f})")
    print(f"  UpperTorso Center (Roblox)   : {_rbx_vec_str(Vector((cx, cy, cz)))}")
    print("=" * 78 + "\n")

    if AUTO_EXPORT_CLEAN_GLB:
        try:
            export_clean_mutant_beast_glb(created, ASSET_NAME)
        except Exception as exc:
            print(f"  [GLB Export Skipped/Error] {exc}")

    return created


if __name__ == "__main__":
    build_ciliwungcrawler_biohorror_v8()

