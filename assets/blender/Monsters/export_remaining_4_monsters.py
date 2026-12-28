"""
Headless Blender 5.2 Cycles UV-Atlas 5-Map 1024x1024 PBR + Emissive Baker & Single-Material GLB Exporter
for RukoLurker (21 MeshParts), CiliwungCrawler (22 MeshParts), WendigoWalker (23 MeshParts),
and CinderGoliath (23 MeshParts) - matching StalkerHound & ArmoredBehemoth 1:1.

Run one monster per process to keep RAM footprint low:
  blender --background --python assets/blender/Monsters/export_remaining_4_monsters.py -- RukoLurker
"""

import json
import math
import os
import runpy
import struct
import sys
import bpy

OUT_DIR = os.path.dirname(os.path.abspath(__file__))
TEX_DIR = os.path.join(OUT_DIR, "textures_v4_1")
os.makedirs(TEX_DIR, exist_ok=True)

MONSTER_JOBS = {
    "RukoLurker": {
        "script": os.path.join(OUT_DIR, "rukolurker_abomination_v5.py"),
        "entry": "build_rukolurker_abomination_v5",
        "collection": "RukoLurker_Abomination",
        "parts": 21,
        "preview": "preview_rukolurker_baked.png",
    },
    "CiliwungCrawler": {
        "script": os.path.join(OUT_DIR, "ciliwungcrawler_biohorror_v8.py"),
        "entry": "build_ciliwungcrawler_biohorror_v8",
        "collection": "CiliwungCrawler_Abomination",
        "parts": 22,
        "preview": "preview_ciliwung_crawler_baked.png",
    },
    "WendigoWalker": {
        "script": os.path.join(OUT_DIR, "wendigowalker_bipedal_v6.py"),
        "entry": "build_wendigo_walker_bipedal_v6",
        "collection": "StalkerHound_WendigoBipedal",
        "parts": 23,
        "preview": "preview_wendigo_walker_baked.png",
    },
    "CinderGoliath": {
        "script": os.path.join(OUT_DIR, "cindergoliath_apex_boss_v1.py"),
        "entry": "build_cindergoliath_apex_boss_v1",
        "collection": "CinderGoliath_ApexBoss",
        "parts": 23,
        "preview": "preview_cinder_goliath_baked.png",
    },
}


def call_op_safe(op_func, **kwargs):
    valid_props = set(op_func.get_rna_type().properties.keys())
    filtered = {k: v for k, v in kwargs.items() if k in valid_props}
    return op_func(**filtered)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def validate_glb(glb_path, expected_names):
    with open(glb_path, "rb") as fh:
        data = fh.read()
    magic, _version, _length = struct.unpack_from("<III", data, 0)
    if magic != 0x46546C67:
        raise RuntimeError(f"{glb_path}: not a GLB file")
    chunk_len, _chunk_type = struct.unpack_from("<II", data, 12)
    gltf = json.loads(data[20:20 + chunk_len].decode("utf-8"))
    meshes = gltf.get("meshes", [])
    nodes = gltf.get("nodes", [])
    multi = [m.get("name") for m in meshes if len(m.get("primitives", [])) != 1]
    node_names = sorted(n.get("name", "") for n in nodes if "mesh" in n)
    missing = sorted(set(expected_names) - set(node_names))
    extra = sorted(set(node_names) - set(expected_names))
    images_cnt = len(gltf.get("images", []))
    print(
        f"GLB_CHECK | {os.path.basename(glb_path)} | mesh_nodes={len(node_names)} "
        f"multi_primitive={multi} materials={len(gltf.get('materials', []))} "
        f"images={images_cnt} missing={missing} extra={extra}",
        flush=True,
    )
    if multi or missing or extra or images_cnt < 1:
        raise RuntimeError(f"GLB validation failed for {glb_path}")


def enable_cycles_gpu_if_available(scn):
    try:
        prefs = bpy.context.preferences.addons["cycles"].preferences
        for backend in ("OPTIX", "CUDA", "HIP", "ONEAPI", "METAL"):
            try:
                prefs.compute_device_type = backend
                prefs.get_devices()
                has_hw = False
                for d in prefs.devices:
                    d.use = True
                    if d.type != "CPU":
                        has_hw = True
                if has_hw:
                    scn.cycles.device = "GPU"
                    return f"GPU ({backend})"
            except Exception:
                continue
    except Exception:
        pass
    scn.cycles.device = "CPU"
    return "CPU"


def find_shader_and_output(nt):
    bsdf, fallback_shader, out_n = None, None, None
    for n in nt.nodes:
        if n.type == "BSDF_PRINCIPLED" and bsdf is None:
            bsdf = n
        elif n.type in ("EMISSION", "BSDF_DIFFUSE", "BSDF_GLOSSY") and fallback_shader is None:
            fallback_shader = n
        elif n.type == "OUTPUT_MATERIAL" and n.is_active_output:
            out_n = n
    if out_n is None:
        for n in nt.nodes:
            if n.type == "OUTPUT_MATERIAL":
                out_n = n
                break
    return bsdf, fallback_shader, out_n


def get_sock(node, names):
    if isinstance(names, str):
        names = [names]
    for nm in names:
        if nm in node.inputs:
            return node.inputs[nm]
    return None


def route_material_for_pass(mat, target_img, mode):
    nt = mat.node_tree
    N, L = nt.nodes, nt.links
    bsdf, alt_shader, out_n = find_shader_and_output(nt)
    if out_n is None:
        out_n = N.new("ShaderNodeOutputMaterial")

    for old_n in [n for n in N if n.name.startswith("_RBX_TMP_")]:
        N.remove(old_n)

    tex_n = N.new("ShaderNodeTexImage")
    tex_n.name = "_RBX_TMP_TARGET"
    tex_n.image = target_img
    for n in N:
        n.select = False
    tex_n.select = True
    N.active = tex_n

    if mode == "NORMAL":
        if bsdf is not None:
            L.new(bsdf.outputs["BSDF"], out_n.inputs["Surface"])
        elif alt_shader is not None and len(alt_shader.outputs) > 0:
            L.new(alt_shader.outputs[0], out_n.inputs["Surface"])
        return

    emit_n = N.new("ShaderNodeEmission")
    emit_n.name = "_RBX_TMP_EMIT"
    emit_n.inputs["Strength"].default_value = 1.0

    if bsdf is None:
        d = mat.diffuse_color
        if mode == "COLOR":
            emit_n.inputs["Color"].default_value = (d[0], d[1], d[2], 1.0)
        elif mode == "EMISSIVE":
            v = 1.0 if (alt_shader is not None and alt_shader.type == "EMISSION") else 0.0
            emit_n.inputs["Color"].default_value = (v, v, v, 1.0)
        elif mode == "METALNESS":
            v = float(getattr(mat, "metallic", 0.0))
            emit_n.inputs["Color"].default_value = (v, v, v, 1.0)
        else:
            v = float(getattr(mat, "roughness", 0.5))
            emit_n.inputs["Color"].default_value = (v, v, v, 1.0)
        L.new(emit_n.outputs["Emission"], out_n.inputs["Surface"])
        return

    em_col_s = get_sock(bsdf, ["Emission Color", "Emission"])
    em_str_s = get_sock(bsdf, "Emission Strength")
    has_glow = em_col_s is not None and em_str_s is not None and (
        em_str_s.is_linked or em_str_s.default_value > 0.01
    )

    if mode == "EMISSIVE":
        if has_glow:
            # Output clean grayscale mask (0.45..1.0 across glowing veins/boils) while non-glow materials output 0.0
            sep_n = N.new("ShaderNodeSeparateColor")
            sep_n.name = "_RBX_TMP_SEP"
            if em_col_s.is_linked:
                L.new(em_col_s.links[0].from_socket, sep_n.inputs["Color"])
            else:
                sep_n.inputs["Color"].default_value = em_col_s.default_value
            mx1 = N.new("ShaderNodeMath"); mx1.name = "_RBX_TMP_MX1"; mx1.operation = "MAXIMUM"
            mx2 = N.new("ShaderNodeMath"); mx2.name = "_RBX_TMP_MX2"; mx2.operation = "MAXIMUM"
            L.new(sep_n.outputs[0], mx1.inputs[0])
            L.new(sep_n.outputs[1], mx1.inputs[1])
            L.new(mx1.outputs[0], mx2.inputs[0])
            L.new(sep_n.outputs[2], mx2.inputs[1])
            rmp = N.new("ShaderNodeMapRange"); rmp.name = "_RBX_TMP_RMP"; rmp.clamp = True
            rmp.inputs["From Min"].default_value = 0.02
            rmp.inputs["From Max"].default_value = 0.85
            rmp.inputs["To Min"].default_value = 0.45
            rmp.inputs["To Max"].default_value = 1.00
            L.new(mx2.outputs[0], rmp.inputs["Value"])
            cmb = N.new("ShaderNodeCombineColor"); cmb.name = "_RBX_TMP_CMB"
            L.new(rmp.outputs["Result"], cmb.inputs[0])
            L.new(rmp.outputs["Result"], cmb.inputs[1])
            L.new(rmp.outputs["Result"], cmb.inputs[2])
            L.new(cmb.outputs["Color"], emit_n.inputs["Color"])
        else:
            emit_n.inputs["Color"].default_value = (0.0, 0.0, 0.0, 1.0)
    elif mode == "COLOR":
        base_s = get_sock(bsdf, "Base Color")
        if has_glow:
            mix_n = N.new("ShaderNodeMix")
            mix_n.name = "_RBX_TMP_MIX"
            mix_n.data_type = "RGBA"
            mix_n.blend_type = "LIGHTEN"
            mix_n.clamp_result = True
            rgba_in = [s for s in mix_n.inputs if s.type == "RGBA"]
            rgba_out = [s for s in mix_n.outputs if s.type == "RGBA"][0]
            mix_n.inputs[0].default_value = 1.0
            if base_s.is_linked:
                L.new(base_s.links[0].from_socket, rgba_in[0])
            else:
                rgba_in[0].default_value = base_s.default_value
            if em_col_s.is_linked:
                L.new(em_col_s.links[0].from_socket, rgba_in[1])
            else:
                rgba_in[1].default_value = em_col_s.default_value
            L.new(rgba_out, emit_n.inputs["Color"])
        else:
            if base_s.is_linked:
                L.new(base_s.links[0].from_socket, emit_n.inputs["Color"])
            else:
                emit_n.inputs["Color"].default_value = base_s.default_value
    else:
        sock_name = "Metallic" if mode == "METALNESS" else "Roughness"
        s_in = get_sock(bsdf, sock_name)
        if s_in is not None:
            if s_in.is_linked:
                L.new(s_in.links[0].from_socket, emit_n.inputs["Color"])
            else:
                v = float(s_in.default_value)
                emit_n.inputs["Color"].default_value = (v, v, v, 1.0)

    L.new(emit_n.outputs["Emission"], out_n.inputs["Surface"])


def bake_single_map(scn, temp_mats, img_name, out_path, mode, tex_size=1024, margin=6):
    is_non_color = mode in ("NORMAL", "METALNESS", "ROUGHNESS", "EMISSIVE")
    if img_name in bpy.data.images:
        bpy.data.images.remove(bpy.data.images[img_name], do_unlink=True)
    img = bpy.data.images.new(img_name, width=tex_size, height=tex_size, alpha=False, float_buffer=False)
    img.colorspace_settings.name = "Non-Color" if is_non_color else "sRGB"

    for tm in temp_mats:
        route_material_for_pass(tm, img, mode)

    scn.cycles.samples = 4 if mode in ("NORMAL", "COLOR") else 1
    bake_type = "NORMAL" if mode == "NORMAL" else "EMIT"
    print(f"[MonsterBake] Baking {img_name} ({tex_size}x{tex_size}) ...", flush=True)
    call_op_safe(
        bpy.ops.object.bake,
        type=bake_type,
        margin=margin,
        use_clear=True,
        normal_space="TANGENT",
        normal_r="POS_X",
        normal_g="POS_Y",
        normal_b="POS_Z",
    )
    img.filepath_raw = out_path
    img.file_format = "PNG"
    img.save()
    return img


def make_full_pbr_preview_mat(name, imgs):
    mat = bpy.data.materials.new(name=f"{name}_PreviewPBR")
    N, L = mat.node_tree.nodes, mat.node_tree.links
    N.clear()
    out_n = N.new("ShaderNodeOutputMaterial")
    bsdf = N.new("ShaderNodeBsdfPrincipled")
    L.new(bsdf.outputs["BSDF"], out_n.inputs["Surface"])

    t_col = N.new("ShaderNodeTexImage"); t_col.image = imgs["COLOR"]
    t_met = N.new("ShaderNodeTexImage"); t_met.image = imgs["METALNESS"]
    t_rgh = N.new("ShaderNodeTexImage"); t_rgh.image = imgs["ROUGHNESS"]
    t_nrm = N.new("ShaderNodeTexImage"); t_nrm.image = imgs["NORMAL"]
    t_emi = N.new("ShaderNodeTexImage"); t_emi.image = imgs["EMISSIVE"]
    nrm_map = N.new("ShaderNodeNormalMap")

    L.new(t_col.outputs["Color"], bsdf.inputs["Base Color"])
    L.new(t_met.outputs["Color"], bsdf.inputs["Metallic"])
    L.new(t_rgh.outputs["Color"], bsdf.inputs["Roughness"])
    L.new(t_nrm.outputs["Color"], nrm_map.inputs["Color"])
    L.new(nrm_map.outputs["Normal"], bsdf.inputs["Normal"])

    em_col_s = get_sock(bsdf, ["Emission Color", "Emission"])
    em_str_s = get_sock(bsdf, "Emission Strength")
    if em_col_s is not None and em_str_s is not None:
        L.new(t_col.outputs["Color"], em_col_s)
        mul_n = N.new("ShaderNodeMath"); mul_n.operation = "MULTIPLY"; mul_n.inputs[1].default_value = 3.2
        L.new(t_emi.outputs["Color"], mul_n.inputs[0])
        L.new(mul_n.outputs[0], em_str_s)
    return mat


def make_lightweight_glb_mat(name, color_img):
    small = color_img.copy()
    small.name = f"{name}_GLB512"
    small.scale(512, 512)
    small.pack()

    mat = bpy.data.materials.new(name=f"{name}_GLB")
    N, L = mat.node_tree.nodes, mat.node_tree.links
    N.clear()
    out_n = N.new("ShaderNodeOutputMaterial")
    bsdf = N.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = 0.72
    L.new(bsdf.outputs["BSDF"], out_n.inputs["Surface"])
    tex = N.new("ShaderNodeTexImage")
    tex.image = small
    L.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    return mat


def bake_and_export_one(asset_name: str):
    job = MONSTER_JOBS[asset_name]
    clear_scene()
    mod = runpy.run_path(job["script"], run_name="_bake_import")
    mod["AUTO_EXPORT_CLEAN_GLB"] = False
    mod["AUTO_SWITCH_VIEWPORT_SHADING"] = False
    mod[job["entry"]]()

    col = bpy.data.collections[job["collection"]]
    src_objs = [o for o in col.all_objects if o.type == "MESH" and len(o.data.polygons) > 0]
    print(f"[MonsterBake] {asset_name}: found {len(src_objs)} MeshParts in '{job['collection']}'", flush=True)
    if len(src_objs) != job["parts"]:
        raise RuntimeError(f"{asset_name}: expected {job['parts']} parts, got {len(src_objs)}")
    part_names = [o.name for o in src_objs]

    scn = bpy.context.scene
    depsgraph = bpy.context.evaluated_depsgraph_get()
    for o in scn.objects:
        if o.type == "MESH":
            o.hide_render = True

    tmp_col = bpy.data.collections.new(f"_TMP_{asset_name}")
    scn.collection.children.link(tmp_col)
    dup_objs = []
    mat_clone_map = {}

    for src in src_objs:
        eval_obj = src.evaluated_get(depsgraph)
        me_copy = bpy.data.meshes.new_from_object(eval_obj, preserve_all_data_layers=True, depsgraph=depsgraph)
        dup = bpy.data.objects.new(f"_TMP_{src.name}", me_copy)
        dup.matrix_world = src.matrix_world.copy()
        dup.hide_render = False
        dup.hide_viewport = False
        tmp_col.objects.link(dup)

        for slot in dup.material_slots:
            src_m = slot.material
            if src_m not in mat_clone_map:
                m_copy = src_m.copy()
                m_copy.name = f"_TMP_MAT_{src_m.name}"
                mat_clone_map[src_m] = m_copy
            slot.material = mat_clone_map[src_m]

        uvs = dup.data.uv_layers
        if len(uvs) == 0:
            uvs.new(name="ProceduralUV")
        uvs[0].active_render = True
        atlas_uv = uvs.new(name="RobloxAtlasUV")
        atlas_uv.active = True
        dup_objs.append((src.name, dup))

    bpy.context.view_layer.update()
    bpy.ops.object.select_all(action="DESELECT")
    for _, dup in dup_objs:
        dup.select_set(True)
    bpy.context.view_layer.objects.active = dup_objs[0][1]

    call_op_safe(bpy.ops.object.transform_apply, location=False, rotation=True, scale=True)

    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    call_op_safe(bpy.ops.uv.smart_project, angle_limit=math.radians(66.0), island_margin=0.005)
    try:
        call_op_safe(bpy.ops.uv.pack_islands, margin=0.005)
    except Exception:
        pass
    bpy.ops.object.mode_set(mode="OBJECT")

    scn.render.engine = "CYCLES"
    scn.cycles.use_denoising = False
    dev = enable_cycles_gpu_if_available(scn)
    print(f"[MonsterBake] {asset_name} Cycles device: {dev}", flush=True)

    paths = {
        "COLOR": os.path.join(TEX_DIR, f"{asset_name}_Albedo.png"),
        "NORMAL": os.path.join(TEX_DIR, f"{asset_name}_Normal.png"),
        "METALNESS": os.path.join(TEX_DIR, f"{asset_name}_Metalness.png"),
        "ROUGHNESS": os.path.join(TEX_DIR, f"{asset_name}_Roughness.png"),
        "EMISSIVE": os.path.join(TEX_DIR, f"{asset_name}_Emissive.png"),
    }
    temp_mats = list(mat_clone_map.values())
    baked_imgs = {}
    for mode in ("COLOR", "METALNESS", "ROUGHNESS", "NORMAL", "EMISSIVE"):
        baked_imgs[mode] = bake_single_map(scn, temp_mats, f"{asset_name}_{mode}", paths[mode], mode, tex_size=1024, margin=6)

    preview_mat = make_full_pbr_preview_mat(asset_name, baked_imgs)
    glb_mat = make_lightweight_glb_mat(asset_name, baked_imgs["COLOR"])

    for src in src_objs:
        src.name = f"_ORIG_{src.name}"

    bpy.ops.object.select_all(action="DESELECT")
    for clean_name, dup in dup_objs:
        dup.name = clean_name
        uvs = dup.data.uv_layers
        for uv in list(uvs):
            if uv.name != "RobloxAtlasUV":
                uvs.remove(uv)
        uvs[0].name = "UVMap"
        uvs[0].active = True
        uvs[0].active_render = True
        dup.data.materials.clear()
        dup.data.materials.append(glb_mat)
        dup.select_set(True)
    bpy.context.view_layer.objects.active = dup_objs[0][1]

    glb_path = os.path.join(OUT_DIR, f"{asset_name}.glb")
    call_op_safe(
        bpy.ops.export_scene.gltf,
        filepath=glb_path,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
    )
    print(f"EXPORTED_SINGLE_MAT_GLB | {glb_path} ({os.path.getsize(glb_path)} bytes)", flush=True)
    validate_glb(glb_path, part_names)

    for _, dup in dup_objs:
        dup.data.materials[0] = preview_mat
    engines = {e.identifier for e in scn.render.bl_rna.properties["engine"].enum_items}
    scn.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in engines else "BLENDER_EEVEE"
    scn.render.resolution_x = 1280
    scn.render.resolution_y = 720
    scn.render.image_settings.file_format = "PNG"
    preview_path = os.path.join(OUT_DIR, job["preview"])
    scn.render.filepath = preview_path
    if scn.camera:
        bpy.ops.render.render(write_still=True)
        print(f"RENDERED_BAKED_PREVIEW | {preview_path}", flush=True)


def main():
    argv = sys.argv
    targets = list(MONSTER_JOBS.keys())
    if "--" in argv:
        extra = [a for a in argv[argv.index("--") + 1:] if a in MONSTER_JOBS]
        if extra:
            targets = extra
    for t in targets:
        bake_and_export_one(t)
    print("BAKE_EXPORT_DONE |", ",".join(targets), flush=True)


if __name__ == "__main__":
    main()
