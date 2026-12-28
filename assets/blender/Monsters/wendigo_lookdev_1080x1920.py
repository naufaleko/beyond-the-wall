"""
Monster Lookdev Studio & 1080x1920 Vertical Sheet Generator (Blender 4.2 / 5.x)
==============================================================================
Menghasilkan Lookdev Sheet vertikal 1080x1920 bergaya studio profesional:
  - 3 Kondisi Lighting: NEUTRAL IBL | KEY LIGHT | RIM LIGHT
    (lengkap dengan Chrome Ball, 18% Diffuse Grey Ball, & 24-Patch Macbeth ColorChecker in-scene!)
  - FULL BODY (Front & Back turnaround)
  - CLOSE UPS (4 detail crop otomatis: Head, Torso/Core, Armor/Shoulder, Claws/Tendon)
  - 6 MATERIAL SWATCH BALLS (diambil langsung dari material monster di scene)
  - ASSET INFO (Polycount Tris/Verts, jumlah part, shader, dan metadata otomatis)
  - Opsional: Render hero 1080x1920 terpisah per lighting pass untuk Reels/TikTok/Portfolio!

Aman 100% di Blender GUI maupun Headless CLI (-b) di Blender 4.2 - 5.2!

Cara Pakai:
  1. Buka file .blend monster lu (atau run wendigowalker_bipedal_v6.py dulu),
     ATAU isi IMPORT_MODEL_PATH di bawah dengan path file .glb/.fbx/.blend.
  2. Tab Scripting -> Open / Paste script ini -> Run Script, ATAU via CLI:
     "C:/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b monster.blend -P wendigo_lookdev_1080x1920.py
"""

import math
import os
import bmesh
import bpy
from mathutils import Euler, Vector

# ===========================================================================
# 1. USER CONFIGURATION
# ===========================================================================
ASSET_TITLE = "WENDIGO WALKER V6.0"
ASSET_SUBTITLE = "HERO MONSTER ASSET  •  BEYONDWALL"
TARGET_ENGINE = "Roblox Studio (PBR / BeyondWall)"

# Kosongkan ("") untuk merender monster yang sudah ada di scene aktif.
# Atau isi path file .glb / .gltf / .fbx / .blend untuk auto-import.
IMPORT_MODEL_PATH = "C:/Users/ASUS/Documents/Code/Roblox Development/Test-map/assets/blender/Monsters/WendigoWalker.glb"

# Folder output (default: folder "lookdev_1080x1920" di sebelah .blend atau Desktop)
OUTPUT_DIR = "C:/Users/ASUS/Documents/Code/Roblox Development/Test-map/assets/blender/Monsters/preview/lookdev_1080x1920"
TEXTURE_2K_DIR = "C:/Users/ASUS/Documents/Code/Roblox Development/Test-map/assets/blender/Monsters/textures_v4_1_2k"
SAVE_BLEND_ONLY = True

# Engine & Kualitas Render
USE_CYCLES = True          # True = Cycles (paling akurat untuk lookdev), False = EEVEE
CYCLES_SAMPLES = 48        # 48-64 sudah sangat bersih dengan OpenImageDenoise
USE_DENOISER = True
TRY_GPU = True

# Export juga 3 render solo 1080x1920 (Neutral / Key / Rim) selain Lookdev Sheet utama
EXPORT_INDIVIDUAL_9x16_HEROES = True

# Arah depan model di Blender ("AUTO", "+Y", "-Y", "+X", "-X")
# WendigoWalker V6.0 & CinderGoliath di Blender menghadap "+Y".
MONSTER_FRONT_AXIS = "AUTO"

# Prefix nama mesh monster (dipakai otomatis jika ada di scene; kalau tidak ada, ambil semua mesh valid)
MONSTER_PREFIXES = (
    "UpperTorso", "LowerTorso", "Head", "OpticVisor", "Tail",
    "FL_", "FR_", "RL_", "RR_", "Comp_",
)
IGNORE_COLLECTIONS = ("MHA_Studio_DoNotExport", "Lookdev_Rig_Temp", "Lookdev_Sheet_Temp")

# ===========================================================================
# 2. MACBETH 24-PATCH COLORCHECKER (Linear RGB values, 4 rows x 6 cols)
# ===========================================================================
def _srgb_to_linear(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

def _rgb255(r: int, g: int, b: int):
    return (_srgb_to_linear(r / 255.0), _srgb_to_linear(g / 255.0), _srgb_to_linear(b / 255.0), 1.0)

MACBETH_24 = [
    # Row 0 (top): Natural colors
    _rgb255(115, 82, 68),   _rgb255(194, 150, 130), _rgb255(98, 122, 157),
    _rgb255(87, 108, 67),   _rgb255(133, 128, 177), _rgb255(103, 189, 170),
    # Row 1: Chromatic
    _rgb255(214, 126, 44),  _rgb255(80, 91, 166),   _rgb255(193, 90, 99),
    _rgb255(94, 60, 108),   _rgb255(157, 188, 64),  _rgb255(224, 163, 46),
    # Row 2: Primaries & Secondaries
    _rgb255(56, 61, 150),   _rgb255(70, 148, 73),   _rgb255(175, 54, 60),
    _rgb255(231, 199, 31),  _rgb255(187, 86, 149),  _rgb255(8, 133, 161),
    # Row 3 (bottom): Neutral grayscale ramp
    _rgb255(243, 243, 242), _rgb255(200, 200, 200), _rgb255(160, 160, 160),
    _rgb255(122, 122, 121), _rgb255(85, 85, 85),    _rgb255(52, 52, 52),
]

# ===========================================================================
# 3. BLENDER 4.x / 5.x SAFE HELPERS & CONTEXT-FREE MESH BUILDERS
# ===========================================================================
def resolve_output_dir() -> str:
    if OUTPUT_DIR.strip():
        out = os.path.abspath(OUTPUT_DIR.strip())
    elif bpy.data.filepath:
        out = os.path.join(os.path.dirname(bpy.data.filepath), "lookdev_1080x1920")
    else:
        out = os.path.join(os.path.expanduser("~"), "Desktop", "lookdev_1080x1920")
    os.makedirs(out, exist_ok=True)
    return out


def set_sock(node, names, val):
    if isinstance(names, str):
        names = [names]
    for nm in names:
        if nm in node.inputs:
            node.inputs[nm].default_value = val
            return node.inputs[nm]
    return None


def enable_nodes(id_block):
    if hasattr(id_block, "use_nodes"):
        try:
            id_block.use_nodes = True
        except Exception:
            pass


def render_scene_to_file(scene, filepath: str):
    scene.render.filepath = filepath
    bpy.ops.render.render(write_still=True, scene=scene.name)


def make_uv_plane(col, name: str, width: float, height: float, location, mat=None):
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm = bmesh.new()
    hw, hh = width * 0.5, height * 0.5
    v0 = bm.verts.new((-hw, -hh, 0.0))
    v1 = bm.verts.new((hw, -hh, 0.0))
    v2 = bm.verts.new((hw, hh, 0.0))
    v3 = bm.verts.new((-hw, hh, 0.0))
    face = bm.faces.new((v0, v1, v2, v3))
    uv_layer = bm.loops.layers.uv.new("UVMap")
    uvs = ((0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0))
    for loop, uv in zip(face.loops, uvs):
        loop[uv_layer].uv = uv
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(location)
    if mat:
        obj.data.materials.append(mat)
    col.objects.link(obj)
    return obj


def make_uv_sphere(col, name: str, radius: float, location, segments: int = 48, rings: int = 24, mat=None):
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segments, v_segments=rings, radius=radius, calc_uvs=True)
    for f in bm.faces:
        f.smooth = True
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(location)
    if mat:
        obj.data.materials.append(mat)
    col.objects.link(obj)
    return obj


def make_box(col, name: str, sx: float, sy: float, sz: float, location, mat=None):
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0, calc_uvs=True)
    for v in bm.verts:
        v.co.x *= sx
        v.co.y *= sy
        v.co.z *= sz
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(location)
    if mat:
        obj.data.materials.append(mat)
    col.objects.link(obj)
    return obj


def make_cylinder(col, name: str, radius: float, depth: float, location, segments: int = 64, mat=None):
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm, cap_ends=True, cap_tris=False, segments=segments,
        radius1=radius, radius2=radius, depth=depth, calc_uvs=True
    )
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(location)
    if mat:
        obj.data.materials.append(mat)
    col.objects.link(obj)
    return obj


def get_or_create_collection(scene, name: str):
    col = bpy.data.collections.get(name)
    if col is None:
        col = bpy.data.collections.new(name)
    if col.name not in scene.collection.children:
        scene.collection.children.link(col)
    return col


def purge_collection(name: str):
    col = bpy.data.collections.get(name)
    if not col:
        return
    for obj in list(col.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for sc in bpy.data.scenes:
        if col.name in sc.collection.children:
            sc.collection.children.unlink(col)
    bpy.data.collections.remove(col, do_unlink=True)


def configure_render_engine(scene, is_2d_compositor: bool = False):
    available_engines = [e.identifier for e in scene.render.bl_rna.properties["engine"].enum_items]
    if is_2d_compositor:
        if "BLENDER_EEVEE_NEXT" in available_engines:
            scene.render.engine = "BLENDER_EEVEE_NEXT"
        elif "BLENDER_EEVEE" in available_engines:
            scene.render.engine = "BLENDER_EEVEE"
        else:
            scene.render.engine = "CYCLES"
        if scene.render.engine == "CYCLES":
            scene.cycles.samples = 16
        elif hasattr(scene.eevee, "taa_render_samples"):
            scene.eevee.taa_render_samples = 16
        # Penting: Standard view transform agar panel PNG tidak kena double tone-mapping!
        scene.view_settings.view_transform = "Standard"
        scene.view_settings.look = "None"
        scene.view_settings.exposure = 0.0
        scene.view_settings.gamma = 1.0
    else:
        if USE_CYCLES and "CYCLES" in available_engines:
            scene.render.engine = "CYCLES"
            scene.cycles.samples = CYCLES_SAMPLES
            scene.cycles.use_adaptive_sampling = True
            scene.cycles.adaptive_threshold = 0.02
            scene.cycles.use_denoising = USE_DENOISER
            if USE_DENOISER and hasattr(scene.cycles, "denoiser"):
                try:
                    scene.cycles.denoiser = "OPENIMAGEDENOISE"
                except Exception:
                    pass
            scene.cycles.max_bounces = 6
            scene.cycles.diffuse_bounces = 3
            scene.cycles.glossy_bounces = 4
            if TRY_GPU:
                try:
                    prefs = bpy.context.preferences.addons["cycles"].preferences
                    for backend in ("OPTIX", "CUDA", "HIP", "METAL", "ONEAPI"):
                        try:
                            prefs.compute_device_type = backend
                            prefs.get_devices()
                            active_gpu = False
                            for dev in prefs.devices:
                                if dev.type == backend:
                                    dev.use = True
                                    active_gpu = True
                            if active_gpu:
                                scene.cycles.device = "GPU"
                                break
                        except Exception:
                            continue
                except Exception:
                    pass
        else:
            scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in available_engines else "BLENDER_EEVEE"
            if hasattr(scene.eevee, "taa_render_samples"):
                scene.eevee.taa_render_samples = max(32, CYCLES_SAMPLES)

        # Cinematic Lookdev Color Management (AgX untuk Blender 4.2/5.x)
        try:
            scene.view_settings.view_transform = "AgX"
            try:
                scene.view_settings.look = "AgX - Punchy"
            except Exception:
                scene.view_settings.look = "None"
        except Exception:
            scene.view_settings.view_transform = "Filmic"
            scene.view_settings.look = "None"
        scene.view_settings.exposure = 0.0

    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = False


def import_model_if_requested():
    path = IMPORT_MODEL_PATH.strip()
    if not path:
        return
    if not os.path.exists(path):
        raise FileNotFoundError(f"IMPORT_MODEL_PATH tidak ditemukan: {path}")
    ext = os.path.splitext(path)[1].lower()
    if ext in (".glb", ".gltf"):
        bpy.ops.import_scene.gltf(filepath=path)
    elif ext == ".fbx":
        bpy.ops.import_scene.fbx(filepath=path)
    elif ext == ".blend":
        with bpy.data.libraries.load(path, link=False) as (data_from, data_to):
            data_to.objects = list(data_from.objects)
        for obj in data_to.objects:
            if obj is not None:
                bpy.context.scene.collection.objects.link(obj)


def collect_monster_meshes(scene):
    ignored = set()
    for cname in IGNORE_COLLECTIONS:
        col = bpy.data.collections.get(cname)
        if col:
            for o in col.all_objects:
                ignored.add(o)

    all_meshes = [
        o for o in scene.objects
        if o.type == "MESH" and o not in ignored and not o.hide_render
    ]
    preferred = [
        o for o in all_meshes
        if any(o.name == p or o.name.startswith(p) for p in MONSTER_PREFIXES)
    ]
    targets = preferred if preferred else all_meshes
    if not targets:
        raise RuntimeError(
            "Tidak ada mesh monster ditemukan di scene! "
            "Buka .blend monster dulu atau isi IMPORT_MODEL_PATH."
        )
    return targets


def apply_wendigo_2k_pbr_maps(objects):
    maps = {
        "Albedo": ("WendigoWalker_Albedo_2K.png", "sRGB"),
        "Emissive": ("WendigoWalker_Emissive_2K.png", "sRGB"),
        "Metalness": ("WendigoWalker_Metalness_2K.png", "Non-Color"),
        "Normal": ("WendigoWalker_Normal_2K.png", "Non-Color"),
        "Roughness": ("WendigoWalker_Roughness_2K.png", "Non-Color"),
    }
    image_by_key = {}
    for key, (filename, color_space) in maps.items():
        path = os.path.join(TEXTURE_2K_DIR, filename)
        if not os.path.isfile(path):
            raise FileNotFoundError(f"2K texture map is missing: {path}")
        image = bpy.data.images.load(path, check_existing=True)
        image.colorspace_settings.name = color_space
        image.pack()
        image_by_key[key] = image

    materials = {
        slot.material
        for obj in objects
        for slot in obj.material_slots
        if slot.material and slot.material.use_nodes and slot.material.node_tree
    }
    if not materials:
        raise RuntimeError("The Wendigo GLB has no node-based material to upgrade.")

    for mat in materials:
        nodes = mat.node_tree.nodes
        links = mat.node_tree.links
        bsdf = next((node for node in nodes if node.type == "BSDF_PRINCIPLED"), None)
        if bsdf is None:
            raise RuntimeError(f"Material '{mat.name}' has no Principled BSDF.")

        albedo_node = next(
            (node for node in nodes if node.type == "TEX_IMAGE" and node.image),
            None,
        )
        if albedo_node is None:
            albedo_node = nodes.new("ShaderNodeTexImage")
        albedo_node.name = "Wendigo_2K_Albedo"
        albedo_node.label = "Wendigo 2K Albedo"
        albedo_node.image = image_by_key["Albedo"]
        albedo_node.interpolation = "Linear"

        def image_node(key):
            node = nodes.new("ShaderNodeTexImage")
            node.name = "Wendigo_2K_" + key
            node.label = "Wendigo 2K " + key
            node.image = image_by_key[key]
            node.interpolation = "Linear"
            return node

        emission_node = image_node("Emissive")
        metallic_node = image_node("Metalness")
        normal_node = image_node("Normal")
        roughness_node = image_node("Roughness")

        emission_input = bsdf.inputs.get("Emission Color") or bsdf.inputs.get("Emission")
        metallic_input = bsdf.inputs.get("Metallic")
        roughness_input = bsdf.inputs.get("Roughness")
        normal_input = bsdf.inputs.get("Normal")
        if emission_input is not None:
            links.new(emission_node.outputs["Color"], emission_input)
            strength_input = bsdf.inputs.get("Emission Strength")
            if strength_input is not None:
                strength_input.default_value = 1.8
        if metallic_input is not None:
            links.new(metallic_node.outputs["Color"], metallic_input)
        if roughness_input is not None:
            links.new(roughness_node.outputs["Color"], roughness_input)
        if normal_input is not None:
            normal_map = nodes.new("ShaderNodeNormalMap")
            normal_map.name = "Wendigo_2K_NormalMap"
            normal_map.label = "Wendigo 2K Normal Map"
            links.new(normal_node.outputs["Color"], normal_map.inputs["Color"])
            links.new(normal_map.outputs["Normal"], normal_input)


def compute_world_bounds(objects):
    bmin = Vector((1e9, 1e9, 1e9))
    bmax = Vector((-1e9, -1e9, -1e9))
    for obj in objects:
        for corner in obj.bound_box:
            wc = obj.matrix_world @ Vector(corner)
            bmin.x = min(bmin.x, wc.x)
            bmin.y = min(bmin.y, wc.y)
            bmin.z = min(bmin.z, wc.z)
            bmax.x = max(bmax.x, wc.x)
            bmax.y = max(bmax.y, wc.y)
            bmax.z = max(bmax.z, wc.z)
    center = (bmin + bmax) * 0.5
    size = bmax - bmin
    return bmin, bmax, center, size


def detect_front_vector(objects) -> Vector:
    axis_map = {
        "+Y": Vector((0.0, 1.0, 0.0)),
        "-Y": Vector((0.0, -1.0, 0.0)),
        "+X": Vector((1.0, 0.0, 0.0)),
        "-X": Vector((-1.0, 0.0, 0.0)),
    }
    if MONSTER_FRONT_AXIS in axis_map:
        return axis_map[MONSTER_FRONT_AXIS]

    by_base = {o.name.split(".")[0]: o for o in objects}
    head = by_base.get("OpticVisor") or by_base.get("Head")
    tail = by_base.get("Tail") or by_base.get("LowerTorso")
    if head and tail:
        hc = sum((head.matrix_world @ Vector(c) for c in head.bound_box), Vector()) / 8.0
        tc = sum((tail.matrix_world @ Vector(c) for c in tail.bound_box), Vector()) / 8.0
        delta = Vector((hc.x - tc.x, hc.y - tc.y, 0.0))
        if delta.length > 0.05:
            if abs(delta.y) >= abs(delta.x):
                return Vector((0.0, 1.0 if delta.y >= 0 else -1.0, 0.0))
            return Vector((1.0 if delta.x >= 0 else -1.0, 0.0, 0.0))
    return Vector((0.0, 1.0, 0.0))


def compute_asset_stats(objects):
    depsgraph = bpy.context.evaluated_depsgraph_get()
    total_verts = 0
    total_tris = 0
    mat_counts = {}
    tex_names = set()
    for obj in objects:
        eval_obj = obj.evaluated_get(depsgraph)
        me = eval_obj.to_mesh()
        try:
            me.calc_loop_triangles()
            total_verts += len(me.vertices)
            total_tris += len(me.loop_triangles)
        finally:
            eval_obj.to_mesh_clear()
        for slot in obj.material_slots:
            m = slot.material
            if m:
                mat_counts[m] = mat_counts.get(m, 0) + 1
                if m.node_tree:
                    for nd in m.node_tree.nodes:
                        if nd.type == "TEX_IMAGE" and nd.image:
                            tex_names.add(nd.image.name)
    unique_mats = [m for m, _ in sorted(mat_counts.items(), key=lambda kv: -kv[1])]
    return {
        "verts": total_verts,
        "tris": total_tris,
        "parts": len(objects),
        "materials": unique_mats,
        "textures": len(tex_names),
    }


# ===========================================================================
# 4. STUDIO WORLD SHADER (PROCEDURAL HDRI SOFTBOXES + CLEAN DARK BACKDROP)
# ===========================================================================
def build_lookdev_world(scene):
    world = bpy.data.worlds.new("Lookdev_Studio_World")
    scene.world = world
    enable_nodes(world)
    N = world.node_tree.nodes
    L = world.node_tree.links
    N.clear()

    out = N.new("ShaderNodeOutputWorld"); out.location = (820, 0)

    # 1. Camera ray background: deep studio charcoal with subtle vertical studio falloff
    tc_cam = N.new("ShaderNodeTexCoord"); tc_cam.location = (-520, -240)
    sep_cam = N.new("ShaderNodeSeparateXYZ"); sep_cam.location = (-320, -240)
    ramp_cam = N.new("ShaderNodeValToRGB"); ramp_cam.location = (-100, -240)
    ramp_cam.color_ramp.elements[0].position = 0.0
    ramp_cam.color_ramp.elements[0].color = (0.008, 0.010, 0.013, 1.0)
    e_mid = ramp_cam.color_ramp.elements.new(0.45)
    e_mid.color = (0.018, 0.022, 0.028, 1.0)
    ramp_cam.color_ramp.elements[1].position = 1.0
    ramp_cam.color_ramp.elements[1].color = (0.006, 0.008, 0.011, 1.0)
    L.new(tc_cam.outputs["Window"], sep_cam.inputs["Vector"])
    L.new(sep_cam.outputs["Y"], ramp_cam.inputs["Fac"])

    bg_cam = N.new("ShaderNodeBackground"); bg_cam.location = (240, -200)
    bg_cam.name = "BG_Camera"
    bg_cam.inputs["Strength"].default_value = 1.0
    L.new(ramp_cam.outputs["Color"], bg_cam.inputs["Color"])

    # 2. Lighting / Reflection Dome: Procedural Studio Softboxes (for crisp Chrome Ball reflections)
    tc_env = N.new("ShaderNodeTexCoord"); tc_env.location = (-860, 180)
    sep_env = N.new("ShaderNodeSeparateXYZ"); sep_env.location = (-640, 180)
    L.new(tc_env.outputs["Generated"], sep_env.inputs["Vector"])

    wave_h = N.new("ShaderNodeTexWave"); wave_h.location = (-640, 360)
    wave_h.wave_type = "BANDS"
    wave_h.bands_direction = "X"
    wave_h.inputs["Scale"].default_value = 1.6
    wave_h.inputs["Distortion"].default_value = 0.0
    L.new(tc_env.outputs["Generated"], wave_h.inputs["Vector"])

    ramp_zen = N.new("ShaderNodeValToRGB"); ramp_zen.location = (-380, 140)
    e = ramp_zen.color_ramp.elements
    e[0].position, e[0].color = 0.00, (0.04, 0.045, 0.052, 1.0)
    e1 = e.new(0.46); e1.color = (0.08, 0.085, 0.095, 1.0)
    e2 = e.new(0.54); e2.color = (0.55, 0.56, 0.58, 1.0)
    e3 = e.new(0.72); e3.color = (0.20, 0.21, 0.23, 1.0)
    e[1].position, e[1].color = 0.90, (0.95, 0.96, 0.98, 1.0)
    L.new(sep_env.outputs["Z"], ramp_zen.inputs["Fac"])

    ramp_box = N.new("ShaderNodeValToRGB"); ramp_box.location = (-380, 380)
    ramp_box.color_ramp.elements[0].position = 0.62
    ramp_box.color_ramp.elements[0].color = (0.0, 0.0, 0.0, 1.0)
    ramp_box.color_ramp.elements[1].position = 0.80
    ramp_box.color_ramp.elements[1].color = (1.6, 1.62, 1.65, 1.0)
    L.new(wave_h.outputs["Fac"], ramp_box.inputs["Fac"])

    map_z = N.new("ShaderNodeMapRange"); map_z.location = (-380, -40)
    map_z.inputs["From Min"].default_value = 0.45
    map_z.inputs["From Max"].default_value = 0.72
    L.new(sep_env.outputs["Z"], map_z.inputs["Value"])

    mix_env = N.new("ShaderNodeMix"); mix_env.data_type = "RGBA"; mix_env.blend_type = "ADD"
    mix_env.location = (-40, 220)
    rgba_in = [s for s in mix_env.inputs if s.type == "RGBA"]
    rgba_out = [s for s in mix_env.outputs if s.type == "RGBA"][0]
    L.new(map_z.outputs["Result"], mix_env.inputs[0])
    L.new(ramp_zen.outputs["Color"], rgba_in[0])
    L.new(ramp_box.outputs["Color"], rgba_in[1])

    bg_env = N.new("ShaderNodeBackground"); bg_env.location = (240, 200)
    bg_env.name = "BG_IBL"
    bg_env.inputs["Strength"].default_value = 1.25
    L.new(rgba_out, bg_env.inputs["Color"])

    lp = N.new("ShaderNodeLightPath"); lp.location = (240, 400)
    mix_sh = N.new("ShaderNodeMixShader"); mix_sh.location = (540, 60)
    L.new(lp.outputs["Is Camera Ray"], mix_sh.inputs["Fac"])
    L.new(bg_env.outputs["Background"], mix_sh.inputs[1])
    L.new(bg_cam.outputs["Background"], mix_sh.inputs[2])
    L.new(mix_sh.outputs["Shader"], out.inputs["Surface"])

    return world, bg_env, bg_cam


# ===========================================================================
# 5. STUDIO FLOOR, 3 LIGHTING PRESETS & IN-CAMERA CALIBRATION RIG
# ===========================================================================
def create_studio_floor(col, center_xy: Vector, floor_z: float, radius: float):
    mat = bpy.data.materials.new("Lookdev_FloorMat")
    enable_nodes(mat)
    N, L = mat.node_tree.nodes, mat.node_tree.links
    N.clear()
    out = N.new("ShaderNodeOutputMaterial"); out.location = (420, 0)
    bsdf = N.new("ShaderNodeBsdfPrincipled"); bsdf.location = (120, 0)
    set_sock(bsdf, "Base Color", (0.018, 0.020, 0.025, 1.0))
    set_sock(bsdf, "Roughness", 0.58)
    set_sock(bsdf, "Specular IOR Level", 0.35)
    L.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return make_cylinder(col, "Lookdev_StudioFloor", radius, 0.1, (center_xy.x, center_xy.y, floor_z - 0.05), 64, mat)


def _make_simple_mat(name: str, color, metallic: float = 0.0, roughness: float = 0.5):
    mat = bpy.data.materials.new(name)
    enable_nodes(mat)
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        set_sock(bsdf, "Base Color", color)
        set_sock(bsdf, "Metallic", metallic)
        set_sock(bsdf, "Roughness", roughness)
    return mat


def disable_shadow_casting(obj):
    for attr in ("visible_shadow", "visible_diffuse", "visible_glossy"):
        if hasattr(obj, attr):
            setattr(obj, attr, False)


def create_calibration_rig(col, camera_obj):
    """
    Chrome Ball + 18% Mid-Grey Ball + 24-Patch Macbeth ColorChecker
    terpasang rapi di sudut kiri-atas kamera (tidak melempar bayangan ke monster).
    """
    rig_empty = bpy.data.objects.new("Lookdev_CalibRig", None)
    col.objects.link(rig_empty)
    rig_empty.parent = camera_obj
    rig_empty.location = Vector((-0.42, 0.56, -2.4))
    rig_empty.rotation_euler = Euler((0.0, 0.0, 0.0), "XYZ")

    chrome = make_uv_sphere(
        col, "Lookdev_ChromeBall", 0.088, (0.0, 0.12, 0.0), 48, 24,
        _make_simple_mat("Lookdev_ChromeMat", (0.96, 0.96, 0.96, 1.0), metallic=1.0, roughness=0.018)
    )
    chrome.parent = rig_empty
    disable_shadow_casting(chrome)

    grey = make_uv_sphere(
        col, "Lookdev_GreyBall", 0.088, (0.0, -0.09, 0.0), 48, 24,
        _make_simple_mat("Lookdev_Grey18Mat", (0.18, 0.18, 0.18, 1.0), metallic=0.0, roughness=0.58)
    )
    grey.parent = rig_empty
    disable_shadow_casting(grey)

    board_w, board_h = 0.175, 0.125
    board = make_box(
        col, "Lookdev_ColorCheckerBoard", board_w, board_h, 0.008, (0.0, -0.295, -0.005),
        _make_simple_mat("Lookdev_CheckerFrameMat", (0.015, 0.015, 0.015, 1.0), 0.0, 0.85)
    )
    board.parent = rig_empty
    disable_shadow_casting(board)

    cols, rows = 6, 4
    pad = 0.010
    cell_w = (board_w - pad * 2) / cols
    cell_h = (board_h - pad * 2) / rows
    swatch_w = cell_w * 0.82
    swatch_h = cell_h * 0.82

    for r in range(rows):
        for c_idx in range(cols):
            idx = r * cols + c_idx
            sx = -board_w * 0.5 + pad + (c_idx + 0.5) * cell_w
            sy = -0.295 + board_h * 0.5 - pad - (r + 0.5) * cell_h
            sw = make_uv_plane(
                col, f"Lookdev_Patch_{idx:02d}", swatch_w, swatch_h, (sx, sy, 0.001),
                _make_simple_mat(f"Lookdev_Macbeth_{idx:02d}", MACBETH_24[idx], 0.0, 0.78)
            )
            sw.parent = rig_empty
            disable_shadow_casting(sw)

    return rig_empty


def align_calibration_rig(rig_empty, camera_obj, res_x: int, res_y: int, visible: bool):
    rig_empty.hide_render = not visible
    for child in rig_empty.children:
        child.hide_render = not visible
    if not visible:
        return

    z_dist = 2.4
    lens = camera_obj.data.lens
    sensor_w = camera_obj.data.sensor_width
    aspect = res_x / float(res_y)
    if res_x >= res_y:
        vis_w = z_dist * (sensor_w / lens)
        vis_h = vis_w / aspect
    else:
        vis_h = z_dist * (sensor_w / lens)
        vis_w = vis_h * aspect

    scale_factor = min(vis_w, vis_h) * 0.62
    rig_empty.scale = Vector((scale_factor, scale_factor, scale_factor))
    rig_empty.location = Vector((-vis_w * 0.355, vis_h * 0.335, -z_dist))


def create_lighting_rig(col, center: Vector, size: Vector, front_vec: Vector):
    """3 Preset Studio Lighting: Neutral IBL, Directional Key Light, Strong Rim Light."""
    up = Vector((0.0, 0.0, 1.0))
    fwd = front_vec.normalized()
    cam_right = -fwd.cross(up).normalized()
    rad = max(size.x, size.y, size.z) * 1.45
    power_scale = (rad / 6.0) ** 2

    def make_area(name, loc, energy, color, sz, spread_deg=110.0):
        ld = bpy.data.lights.new(name, type="AREA")
        ld.energy = energy * power_scale
        ld.color = color
        ld.shape = "RECTANGLE"
        ld.size = sz * (rad / 6.0)
        ld.size_y = sz * 1.25 * (rad / 6.0)
        if hasattr(ld, "spread"):
            ld.spread = math.radians(spread_deg)
        lo = bpy.data.objects.new(name, ld)
        lo.location = loc
        lo.rotation_euler = (center - loc).to_track_quat("-Z", "Y").to_euler()
        col.objects.link(lo)
        return lo

    return {
        "neutral_top": make_area(
            "LD_NeutralTop",
            center + fwd * (rad * 0.55) + up * (rad * 1.35),
            650.0, (0.99, 0.99, 1.00), 6.5, 130.0
        ),
        "neutral_front": make_area(
            "LD_NeutralFront",
            center + fwd * (rad * 1.45) + up * (rad * 0.25),
            420.0, (1.00, 0.99, 0.98), 7.0, 135.0
        ),
        "key_main": make_area(
            "LD_KeyMain",
            center + fwd * (rad * 1.15) - cam_right * (rad * 1.05) + up * (rad * 0.95),
            2450.0, (1.00, 0.93, 0.85), 3.6, 72.0
        ),
        "key_fill": make_area(
            "LD_KeyBounceFill",
            center + fwd * (rad * 1.05) + cam_right * (rad * 1.20) + up * (rad * 0.15),
            340.0, (0.68, 0.78, 0.96), 5.8, 120.0
        ),
        "rim_right": make_area(
            "LD_RimBackRight",
            center - fwd * (rad * 1.05) + cam_right * (rad * 0.92) + up * (rad * 0.65),
            4200.0, (0.76, 0.88, 1.00), 2.8, 65.0
        ),
        "rim_left": make_area(
            "LD_RimBackLeft",
            center - fwd * (rad * 0.95) - cam_right * (rad * 0.88) + up * (rad * 1.05),
            2600.0, (0.94, 0.96, 1.00), 2.6, 70.0
        ),
        "rim_front_read": make_area(
            "LD_RimFrontRead",
            center + fwd * (rad * 1.35) - cam_right * (rad * 0.45) + up * (rad * 0.35),
            460.0, (0.95, 0.94, 0.92), 5.2, 115.0
        ),
    }


def apply_lighting_condition(condition: str, bg_env, lights: dict):
    for lo in lights.values():
        lo.hide_render = True
        lo.hide_viewport = True

    if condition == "NEUTRAL_IBL":
        bg_env.inputs["Strength"].default_value = 1.35
        for k in ("neutral_top", "neutral_front"):
            lights[k].hide_render = False
            lights[k].hide_viewport = False
    elif condition == "KEY_LIGHT":
        bg_env.inputs["Strength"].default_value = 0.24
        for k in ("key_main", "key_fill"):
            lights[k].hide_render = False
            lights[k].hide_viewport = False
    elif condition == "RIM_LIGHT":
        bg_env.inputs["Strength"].default_value = 0.14
        for k in ("rim_right", "rim_left", "rim_front_read"):
            lights[k].hide_render = False
            lights[k].hide_viewport = False
    elif condition == "CLOSEUP":
        bg_env.inputs["Strength"].default_value = 0.45
        for k in ("key_main", "key_fill", "rim_right"):
            lights[k].hide_render = False
            lights[k].hide_viewport = False


# ===========================================================================
# 6. CAMERA FRAMING & CLOSE-UP TARGET FINDER
# ===========================================================================
def frame_camera(cam_obj, target: Vector, dir_from_target: Vector, span_w: float, span_h: float, res_x: int, res_y: int, lens: float = 55.0, margin: float = 1.18):
    cam_obj.data.lens = lens
    cam_obj.data.sensor_width = 36.0
    cam_obj.data.sensor_fit = "AUTO"
    cam_obj.data.clip_start = 0.05
    cam_obj.data.clip_end = 500.0
    aspect = res_x / float(res_y)
    if res_x >= res_y:
        fov_h = 2.0 * math.atan((36.0 * 0.5) / lens)
        fov_v = 2.0 * math.atan(math.tan(fov_h * 0.5) / aspect)
    else:
        fov_v = 2.0 * math.atan((36.0 * 0.5) / lens)
        fov_h = 2.0 * math.atan(math.tan(fov_v * 0.5) * aspect)

    dist_v = (span_h * 0.5 * margin) / max(1e-4, math.tan(fov_v * 0.5))
    dist_h = (span_w * 0.5 * margin) / max(1e-4, math.tan(fov_h * 0.5))
    dist = max(dist_v, dist_h, 0.8)

    pos = target + dir_from_target.normalized() * dist
    cam_obj.location = pos
    cam_obj.rotation_euler = (target - pos).to_track_quat("-Z", "Y").to_euler()


def pick_closeup_targets(monster_objs, bmin: Vector, bmax: Vector, center: Vector, size: Vector, front_vec: Vector):
    by_base = {o.name.split(".")[0]: o for o in monster_objs}
    up = Vector((0.0, 0.0, 1.0))
    fwd = front_vec.normalized()
    cam_right = -fwd.cross(up).normalized()

    def obj_box(names, fallback_center, fallback_span):
        for nm in names:
            o = by_base.get(nm)
            if o:
                _, _, oc, osz = compute_world_bounds([o])
                return oc, max(osz.x, osz.y, osz.z)
        return fallback_center, fallback_span

    h_pos, h_sp = obj_box(["Head", "OpticVisor"], Vector((center.x, center.y, bmin.z + size.z * 0.84)), size.z * 0.24)
    c_pos, c_sp = obj_box(["Comp_SpineCore", "Comp_ReactorCore", "UpperTorso"], Vector((center.x, center.y, bmin.z + size.z * 0.65)), size.z * 0.26)
    a_pos, a_sp = obj_box(["Comp_LeftArmorPlate", "Comp_FrontLeftPlate", "Comp_HeadPlate"], Vector((center.x - size.x * 0.25, center.y, bmin.z + size.z * 0.72)), size.z * 0.20)
    cl_pos, cl_sp = obj_box(["FL_Foot", "Comp_LeftLegTendon", "RL_Foot"], Vector((center.x - size.x * 0.28, center.y, bmin.z + size.z * 0.20)), size.z * 0.24)

    return [
        ("HEAD / SKULL",   h_pos,  (fwd * 0.92 + cam_right * 0.28 + up * 0.14), max(h_sp * 0.95, 1.4)),
        ("TORSO / CORE",   c_pos,  (fwd * 0.88 - cam_right * 0.38 + up * 0.12), max(c_sp * 0.90, 1.6)),
        ("ARMOR DETAIL",   a_pos,  (fwd * 0.70 - cam_right * 0.65 + up * 0.24), max(a_sp * 1.10, 1.3)),
        ("CLAWS / TENDON", cl_pos, (fwd * 0.80 - cam_right * 0.55 + up * 0.10), max(cl_sp * 1.00, 1.5)),
    ]


# ===========================================================================
# 7. MATERIAL SWATCH SPHERE RENDERER (6 Material Asli dari Monster)
# ===========================================================================
def render_material_swatches(materials, out_dir: str):
    sw_scene = bpy.data.scenes.new("Lookdev_Swatch_Scene")
    configure_render_engine(sw_scene, is_2d_compositor=False)
    sw_scene.render.resolution_x = 320
    sw_scene.render.resolution_y = 240
    if sw_scene.render.engine == "CYCLES":
        sw_scene.cycles.samples = min(36, CYCLES_SAMPLES)

    world, bg_env, _ = build_lookdev_world(sw_scene)
    bg_env.inputs["Strength"].default_value = 0.55

    def add_l(nm, loc, energy, col_rgb, sz):
        ld = bpy.data.lights.new(nm, type="AREA")
        ld.energy, ld.color, ld.size = energy, col_rgb, sz
        lo = bpy.data.objects.new(nm, ld)
        lo.location = Vector(loc)
        lo.rotation_euler = (Vector((0, 0, 0)) - lo.location).to_track_quat("-Z", "Y").to_euler()
        sw_scene.collection.objects.link(lo)

    add_l("SW_Key", (-2.2, 2.5, 2.2), 140.0, (1.0, 0.96, 0.92), 2.2)
    add_l("SW_Rim", (2.2, -2.0, 1.6), 190.0, (0.78, 0.88, 1.0), 1.8)

    cam_d = bpy.data.cameras.new("SW_Cam")
    cam_d.lens = 65.0
    cam_o = bpy.data.objects.new("SW_Cam", cam_d)
    cam_o.location = Vector((0.0, 3.25, 0.35))
    cam_o.rotation_euler = (Vector((0, 0, 0)) - cam_o.location).to_track_quat("-Z", "Y").to_euler()
    sw_scene.collection.objects.link(cam_o)
    sw_scene.camera = cam_o

    ball = make_uv_sphere(sw_scene.collection, "SW_ShaderBall", 0.76, (0.0, 0.0, 0.0), 64, 32)

    swatch_paths = []
    chosen = list(materials[:6])
    while len(chosen) < 6:
        idx = len(chosen) + 1
        chosen.append(_make_simple_mat(f"Slot_{idx:02d}", (0.08, 0.09, 0.10, 1.0), 0.1, 0.6))

    for i, mat in enumerate(chosen):
        ball.data.materials.clear()
        ball.data.materials.append(mat)
        fp = os.path.join(out_dir, f"_tmp_swatch_{i:02d}.png")
        render_scene_to_file(sw_scene, fp)
        clean_label = mat.name.replace("CGL_", "").replace("WW_", "").replace("_", " ")[:18]
        swatch_paths.append((clean_label, fp))

    bpy.data.scenes.remove(sw_scene)
    bpy.data.worlds.remove(world, do_unlink=True)
    return swatch_paths


# ===========================================================================
# 8. 1080x1920 VERTICAL LOOKDEV SHEET COMPOSITOR (NATIVE VECTOR FONT + PANELS)
# ===========================================================================
def _find_clean_font():
    for p in (
        "C:/Windows/Fonts/segoeuib.ttf",
        "C:/Windows/Fonts/seguisb.ttf",
        "C:/Windows/Fonts/arialbd.ttf",
        "C:/Windows/Fonts/arial.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        "/System/Library/Fonts/Helvetica.ttc",
    ):
        if os.path.exists(p):
            try:
                return bpy.data.fonts.load(p)
            except Exception:
                continue
    return None


def _find_regular_font():
    for p in (
        "C:/Windows/Fonts/segoeui.ttf",
        "C:/Windows/Fonts/arial.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
        "/System/Library/Fonts/Helvetica.ttc",
    ):
        if os.path.exists(p):
            try:
                return bpy.data.fonts.load(p)
            except Exception:
                continue
    return None


def compose_vertical_sheet_1080x1920(
    out_path: str,
    pass_imgs: dict,
    closeup_imgs: list,
    swatch_imgs: list,
    stats: dict,
):
    """
    Merakit Lookdev Sheet 1080x1920 di scene ortografik terpisah (zero external dependencies).
    Skala: 100 px = 1.0 unit Blender. Kanvas: X in [0..1080], Y in [0 top..1920 bottom].
    """
    comp_scene = bpy.data.scenes.new("Lookdev_Sheet_1080x1920")
    configure_render_engine(comp_scene, is_2d_compositor=True)
    comp_scene.render.resolution_x = 1080
    comp_scene.render.resolution_y = 1920

    world = bpy.data.worlds.new("Sheet_BG_World")
    comp_scene.world = world
    enable_nodes(world)
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = _rgb255(11, 13, 17)
        bg.inputs[1].default_value = 1.0

    cam_d = bpy.data.cameras.new("Sheet_OrthoCam")
    cam_d.type = "ORTHO"
    cam_d.sensor_fit = "VERTICAL"
    cam_d.ortho_scale = 19.20
    cam_o = bpy.data.objects.new("Sheet_OrthoCam", cam_d)
    cam_o.location = Vector((5.40, -9.60, 10.0))
    cam_o.rotation_euler = Euler((0.0, 0.0, 0.0), "XYZ")
    comp_scene.collection.objects.link(cam_o)
    comp_scene.camera = cam_o

    font_bold = _find_clean_font()
    font_reg = _find_regular_font() or font_bold

    def px_to_xy(px_x: float, px_y: float):
        return (px_x / 100.0, -px_y / 100.0)

    def make_emit_mat(name: str, rgb255_tuple):
        mat = bpy.data.materials.new(name)
        enable_nodes(mat)
        N, L = mat.node_tree.nodes, mat.node_tree.links
        N.clear()
        out = N.new("ShaderNodeOutputMaterial")
        em = N.new("ShaderNodeEmission")
        em.inputs["Color"].default_value = _rgb255(*rgb255_tuple)
        em.inputs["Strength"].default_value = 1.0
        L.new(em.outputs["Emission"], out.inputs["Surface"])
        return mat

    mat_panel = make_emit_mat("UI_Panel", (18, 21, 27))
    mat_border = make_emit_mat("UI_Border", (48, 55, 68))
    mat_accent = make_emit_mat("UI_Accent", (224, 98, 52))
    mat_white = make_emit_mat("UI_TextWhite", (238, 241, 246))
    mat_sub = make_emit_mat("UI_TextSub", (156, 166, 182))
    mat_muted = make_emit_mat("UI_TextMuted", (126, 136, 152))

    def add_rect(x0, y0, w, h, z, mat):
        cx, cy = px_to_xy(x0 + w * 0.5, y0 + h * 0.5)
        return make_uv_plane(comp_scene.collection, "UI_Rect", w / 100.0, h / 100.0, (cx, cy, z), mat)

    def add_bordered_panel(x0, y0, w, h, z=0.0):
        add_rect(x0 - 1.5, y0 - 1.5, w + 3.0, h + 3.0, z, mat_border)
        add_rect(x0, y0, w, h, z + 0.02, mat_panel)

    def add_image_quad(x0, y0, w, h, img_path, z=0.06):
        cx, cy = px_to_xy(x0 + w * 0.5, y0 + h * 0.5)
        mat = bpy.data.materials.new(f"UI_Img_{os.path.basename(img_path)}")
        enable_nodes(mat)
        N, L = mat.node_tree.nodes, mat.node_tree.links
        N.clear()
        out = N.new("ShaderNodeOutputMaterial")
        em = N.new("ShaderNodeEmission")
        tex = N.new("ShaderNodeTexImage")
        img = bpy.data.images.load(img_path, check_existing=False)
        try:
            img.colorspace_settings.name = "sRGB"
        except Exception:
            pass
        tex.image = img
        tex.extension = "CLIP"
        L.new(tex.outputs["Color"], em.inputs["Color"])
        L.new(em.outputs["Emission"], out.inputs["Surface"])
        return make_uv_plane(comp_scene.collection, "UI_ImgQuad", w / 100.0, h / 100.0, (cx, cy, z), mat)

    def add_text(text_str, x_px, y_px, size_px, mat, bold=False, align_x="LEFT", z=0.14):
        cx, cy = px_to_xy(x_px, y_px)
        cd = bpy.data.curves.new(name="UI_Txt", type="FONT")
        cd.body = text_str
        cd.size = size_px / 100.0
        cd.align_x = align_x
        cd.align_y = "TOP"
        if bold and font_bold:
            cd.font = font_bold
        elif font_reg:
            cd.font = font_reg
        to = bpy.data.objects.new("UI_Txt", cd)
        to.location = Vector((cx, cy, z))
        to.data.materials.append(mat)
        comp_scene.collection.objects.link(to)
        return to

    # --- ROW 1: HEADER (Y: 30 .. 146) ---
    add_text("LOOKDEV SHEET", 36, 30, 40, mat_white, bold=True)
    add_text("LIGHTING CONDITIONS", 36, 76, 26, mat_sub, bold=False)
    add_text(f"{ASSET_TITLE}  •  {ASSET_SUBTITLE}", 36, 114, 15, mat_accent, bold=True)
    engine_tag = "CYCLES  •  AgX" if USE_CYCLES else "EEVEE  •  AgX"
    add_text(f"1080 × 1920  |  {engine_tag}", 1044, 42, 15, mat_muted, bold=False, align_x="RIGHT")
    add_rect(36, 144, 1008, 2, 0.05, mat_border)

    # --- ROW 2: 3 LIGHTING CONDITION COLUMNS (Y: 162 .. 942, H=780) ---
    col_specs = [
        (
            "NEUTRAL IBL",
            "Studio - Neutral Environment",
            pass_imgs["NEUTRAL_IBL"],
            [
                "• Even, soft lighting from all directions",
                "• No strong shadows or color bias",
                "• Used for material & base lookdev",
            ],
        ),
        (
            "KEY LIGHT",
            "Directional Key Light",
            pass_imgs["KEY_LIGHT"],
            [
                "• Primary light defines form and depth",
                "• Establishes mood and readability",
                "• Base for additional lighting setup",
            ],
        ),
        (
            "RIM LIGHT",
            "Strong Back / Rim Light",
            pass_imgs["RIM_LIGHT"],
            [
                "• Strong rim light for separation",
                "• Highlights silhouette & edge detail",
                "• Used for dramatic emphasis",
            ],
        ),
    ]
    card_w = 325.33
    gap = 16.0
    for idx, (title, sub, img_p, bullets) in enumerate(col_specs):
        x0 = 36.0 + idx * (card_w + gap)
        y0 = 162.0
        add_bordered_panel(x0, y0, card_w, 780.0)
        add_text(title, x0 + card_w * 0.5, y0 + 16, 21, mat_white, bold=True, align_x="CENTER")
        add_text(sub, x0 + card_w * 0.5, y0 + 44, 13, mat_sub, bold=False, align_x="CENTER")
        add_image_quad(x0 + 4, y0 + 70, card_w - 8, 578.0, img_p)
        for bi, btxt in enumerate(bullets):
            add_text(btxt, x0 + 14, y0 + 668 + bi * 26, 12.5, mat_sub, bold=False)

    # --- ROW 3: FULL BODY (Left) + CLOSE UPS (Right) (Y: 960 .. 1580, H=620) ---
    fb_x, fb_y, fb_w, fb_h = 36.0, 960.0, 496.0, 620.0
    add_bordered_panel(fb_x, fb_y, fb_w, fb_h)
    add_text("FULL BODY  (FRONT / BACK)", fb_x + 16, fb_y + 12, 16, mat_white, bold=True)
    add_image_quad(fb_x + 8, fb_y + 42, 236.0, 568.0, pass_imgs["FULL_FRONT"])
    add_image_quad(fb_x + 252, fb_y + 42, 236.0, 568.0, pass_imgs["FULL_BACK"])

    cu_x, cu_y, cu_w, cu_h = 548.0, 960.0, 496.0, 620.0
    add_bordered_panel(cu_x, cu_y, cu_w, cu_h)
    add_text("CLOSE UPS", cu_x + 16, cu_y + 12, 16, mat_white, bold=True)
    cell_w, cell_h = 236.0, 278.0
    for ci, (clabel, cpath) in enumerate(closeup_imgs[:4]):
        cr = ci // 2
        cc = ci % 2
        cx0 = cu_x + 8 + cc * (cell_w + 8)
        cy0 = cu_y + 42 + cr * (cell_h + 12)
        add_image_quad(cx0, cy0, cell_w, cell_h - 22, cpath)
        add_text(clabel, cx0 + 4, cy0 + cell_h - 18, 11.5, mat_muted, bold=True)

    # --- ROW 4: 6 MATERIAL SWATCH BALLS (Y: 1598 .. 1776, H=178) ---
    sw_x, sw_y, sw_w, sw_h = 36.0, 1598.0, 1008.0, 178.0
    add_bordered_panel(sw_x, sw_y, sw_w, sw_h)
    add_text("MATERIAL SWATCHES", sw_x + 16, sw_y + 10, 14, mat_white, bold=True)
    s_cell = 160.0
    for si, (slabel, spath) in enumerate(swatch_imgs[:6]):
        sx0 = sw_x + 14 + si * (s_cell + 4)
        add_image_quad(sx0, sw_y + 34, s_cell, 118.0, spath)
        add_text(slabel, sx0 + s_cell * 0.5, sw_y + 156, 10.5, mat_sub, bold=False, align_x="CENTER")

    # --- ROW 5: ASSET INFO FOOTER (Y: 1790 .. 1892, H=102) ---
    ai_x, ai_y, ai_w, ai_h = 36.0, 1790.0, 1008.0, 102.0
    add_bordered_panel(ai_x, ai_y, ai_w, ai_h)
    add_text("ASSET INFO", ai_x + 18, ai_y + 12, 15, mat_white, bold=True)
    add_text(
        f"POLYCOUNT: {stats['tris']:,} Tris  ({stats['verts']:,} Verts)   •   MESHPARTS: {stats['parts']}",
        ai_x + 18, ai_y + 38, 13.5, mat_sub
    )
    add_text(
        f"SHADERS: {len(stats['materials'])} Materials ({stats['textures']} Textures)   •   MAPS: Albedo, Roughness, Normal, AO, Metallic, Emission",
        ai_x + 18, ai_y + 60, 13.5, mat_sub
    )
    add_text(
        f"ENGINE: {TARGET_ENGINE}",
        ai_x + 18, ai_y + 81, 13.0, mat_accent, bold=True
    )

    render_scene_to_file(comp_scene, out_path)

    bpy.data.scenes.remove(comp_scene)
    bpy.data.worlds.remove(world, do_unlink=True)


# ===========================================================================
# 9. MAIN PIPELINE
# ===========================================================================
def run_lookdev_pipeline():
    import_model_if_requested()
    main_scene = bpy.context.scene
    out_dir = resolve_output_dir()

    # Backup scene state asli user
    orig_world = main_scene.world
    orig_camera = main_scene.camera
    orig_res_x, orig_res_y = main_scene.render.resolution_x, main_scene.render.resolution_y
    orig_hidden_lights = []
    for o in main_scene.objects:
        if o.type == "LIGHT" and not o.hide_render:
            orig_hidden_lights.append(o)
            o.hide_render = True

    monster_objs = collect_monster_meshes(main_scene)
    hidden_non_monster_meshes = []
    monster_obj_set = set(monster_objs)
    for obj in main_scene.objects:
        if obj.type == "MESH" and obj not in monster_obj_set and not obj.hide_render:
            obj.hide_render = True
            hidden_non_monster_meshes.append(obj)

    apply_wendigo_2k_pbr_maps(monster_objs)
    bmin, bmax, center, size = compute_world_bounds(monster_objs)
    front_vec = detect_front_vector(monster_objs)
    stats = compute_asset_stats(monster_objs)

    print(
        f"[Lookdev] Target: {stats['parts']} parts | {stats['tris']:,} tris | "
        f"Height={size.z:.2f} | Front={tuple(round(v, 2) for v in front_vec)}",
        flush=True
    )
    print(f"[Lookdev] Output dir: {out_dir}", flush=True)

    purge_collection("Lookdev_Rig_Temp")
    rig_col = get_or_create_collection(main_scene, "Lookdev_Rig_Temp")

    configure_render_engine(main_scene, is_2d_compositor=False)
    ld_world, bg_env, _ = build_lookdev_world(main_scene)

    floor_radius = max(size.x, size.y, size.z) * 3.2
    create_studio_floor(rig_col, center, bmin.z, floor_radius)

    lights = create_lighting_rig(rig_col, center, size, front_vec)
    cam_d = bpy.data.cameras.new("Lookdev_MainCam")
    cam_o = bpy.data.objects.new("Lookdev_MainCam", cam_d)
    rig_col.objects.link(cam_o)
    main_scene.camera = cam_o

    calib_rig = create_calibration_rig(rig_col, cam_o)

    up = Vector((0.0, 0.0, 1.0))
    fwd = front_vec.normalized()
    cam_right = -fwd.cross(up).normalized()
    span_w = max(size.x, size.y) * 1.10
    span_h = size.z * 1.06
    hero_dir = (fwd * 0.96 + cam_right * 0.24 + up * 0.05).normalized()

    if SAVE_BLEND_ONLY:
        apply_lighting_condition("NEUTRAL_IBL", bg_env, lights)
        main_scene.render.engine = "CYCLES"
        main_scene.cycles.samples = CYCLES_SAMPLES
        main_scene.cycles.use_adaptive_sampling = True
        main_scene.cycles.use_denoising = USE_DENOISER
        main_scene.render.resolution_x = 1080
        main_scene.render.resolution_y = 1920
        main_scene.render.resolution_percentage = 100
        main_scene.render.fps = 60
        main_scene.render.image_settings.file_format = "PNG"
        main_scene.render.image_settings.color_mode = "RGBA"
        main_scene.render.filepath = os.path.join(out_dir, "WENDIGO_LOOKDEV_2K_")
        frame_camera(
            cam_o,
            center + Vector((0, 0, size.z * 0.03)),
            hero_dir,
            span_w,
            span_h,
            1080,
            1920,
            lens=58.0,
            margin=1.22,
        )
        align_calibration_rig(calib_rig, cam_o, 1080, 1920, visible=False)
        blend_path = os.path.join(out_dir, "WENDIGO_WALKER_LOOKDEV_2K.blend")
        bpy.ops.file.pack_all()
        bpy.ops.wm.save_as_mainfile(filepath=blend_path)
        print(f"[DONE] Packed 2K LookDev scene -> {blend_path}", flush=True)
        print("[INFO] Scene ready for manual render; no render was started.", flush=True)
        return

    pass_imgs = {}

    # 1. Render 3 Lighting Condition Cards (2x supersampled untuk panel 321x578 = 642x1156)
    for cond in ("NEUTRAL_IBL", "KEY_LIGHT", "RIM_LIGHT"):
        apply_lighting_condition(cond, bg_env, lights)

        main_scene.render.resolution_x = 642
        main_scene.render.resolution_y = 1156
        frame_camera(cam_o, center + Vector((0, 0, size.z * 0.03)), hero_dir, span_w, span_h, 642, 1156, lens=58.0, margin=1.22)
        align_calibration_rig(calib_rig, cam_o, 642, 1156, visible=True)
        fp_panel = os.path.join(out_dir, f"_tmp_{cond}.png")
        render_scene_to_file(main_scene, fp_panel)
        pass_imgs[cond] = fp_panel
        print(f"  [OK] Panel {cond}", flush=True)

        # Opsional: render solo 1080x1920 per lighting pass
        if EXPORT_INDIVIDUAL_9x16_HEROES:
            main_scene.render.resolution_x = 1080
            main_scene.render.resolution_y = 1920
            frame_camera(cam_o, center + Vector((0, 0, size.z * 0.03)), hero_dir, span_w, span_h, 1080, 1920, lens=58.0, margin=1.22)
            align_calibration_rig(calib_rig, cam_o, 1080, 1920, visible=True)
            fp_solo = os.path.join(out_dir, f"HERO_{cond}_1080x1920.png")
            render_scene_to_file(main_scene, fp_solo)
            print(f"  [OK] Solo 1080x1920 -> {os.path.basename(fp_solo)}", flush=True)

    # 2. Render Full Body Front & Back (Neutral IBL, tanpa bola kalibrasi)
    apply_lighting_condition("NEUTRAL_IBL", bg_env, lights)
    align_calibration_rig(calib_rig, cam_o, 472, 1136, visible=False)
    main_scene.render.resolution_x = 472
    main_scene.render.resolution_y = 1136

    for tag, fdir in (("FULL_FRONT", fwd), ("FULL_BACK", -fwd)):
        frame_camera(cam_o, center + Vector((0, 0, size.z * 0.02)), fdir, span_w * 0.92, span_h, 472, 1136, lens=65.0, margin=1.14)
        fp = os.path.join(out_dir, f"_tmp_{tag}.png")
        render_scene_to_file(main_scene, fp)
        pass_imgs[tag] = fp
        print(f"  [OK] {tag}", flush=True)

    # 3. Render 4 Close-Up Crops (Key + Rim)
    apply_lighting_condition("CLOSEUP", bg_env, lights)
    main_scene.render.resolution_x = 472
    main_scene.render.resolution_y = 512
    align_calibration_rig(calib_rig, cam_o, 472, 512, visible=False)

    closeup_targets = pick_closeup_targets(monster_objs, bmin, bmax, center, size, front_vec)
    closeup_imgs = []
    for ci, (clabel, ctgt, cdir, cspan) in enumerate(closeup_targets):
        frame_camera(cam_o, ctgt, cdir, cspan, cspan, 472, 512, lens=75.0, margin=1.12)
        fp = os.path.join(out_dir, f"_tmp_closeup_{ci:02d}.png")
        render_scene_to_file(main_scene, fp)
        closeup_imgs.append((clabel, fp))
        print(f"  [OK] Close-Up: {clabel}", flush=True)

    # 4. Render 6 Material Swatch Balls
    swatch_imgs = render_material_swatches(stats["materials"], out_dir)
    print("  [OK] 6 Material Swatches rendered", flush=True)

    # 5. Compose Final 1080x1920 Vertical Lookdev Sheet
    final_sheet = os.path.join(out_dir, "LOOKDEV_SHEET_1080x1920.png")
    compose_vertical_sheet_1080x1920(final_sheet, pass_imgs, closeup_imgs, swatch_imgs, stats)
    print(f"\n[DONE] LOOKDEV SHEET READY -> {final_sheet}", flush=True)

    # 6. Restore scene asli & bersihkan file sementara
    main_scene.world = orig_world
    main_scene.camera = orig_camera
    main_scene.render.resolution_x = orig_res_x
    main_scene.render.resolution_y = orig_res_y
    for o in orig_hidden_lights:
        o.hide_render = False
    for o in hidden_non_monster_meshes:
        o.hide_render = False
    purge_collection("Lookdev_Rig_Temp")
    bpy.data.worlds.remove(ld_world, do_unlink=True)

    for fn in os.listdir(out_dir):
        if fn.startswith("_tmp_"):
            try:
                os.remove(os.path.join(out_dir, fn))
            except Exception:
                pass


if __name__ == "__main__":
    run_lookdev_pipeline()
