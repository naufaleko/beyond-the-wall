"""
Headless Blender 5.2 Cycles UV-Atlas 4-Map 1024x1024 PBR Baker & Single-Material GLB Exporter
for StalkerHound v4.1 (23 MeshParts) and ArmoredBehemoth v5 Mech Taurus (25 MeshParts).

Consolidates all 11 procedural materials per monster into 1 shared 1024x1024 4-map PBR atlas
so every MeshPart exports as exactly 1 glTF primitive (zero dropped sub-primitives in Roblox).
"""

import json
import math
import os
import runpy
import struct
import bpy

OUT_DIR = os.path.dirname(os.path.abspath(__file__))
TEX_DIR = os.path.join(OUT_DIR, "textures_v4_1")
os.makedirs(TEX_DIR, exist_ok=True)


def call_op_safe(op_func, **kwargs):
    valid_props = set(op_func.get_rna_type().properties.keys())
    filtered = {k: v for k, v in kwargs.items() if k in valid_props}
    return op_func(**filtered)


def clear_scene():
    # Full reset: leftover materials/images/collections from the previous monster leaked into the next bake
    bpy.ops.wm.read_factory_settings(use_empty=True)


EXPECTED_PARTS = {
    "StalkerHound": 23,
    "ArmoredBehemoth": 25,
}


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
    print(
        f"GLB_CHECK | {os.path.basename(glb_path)} | mesh_nodes={len(node_names)} "
        f"multi_primitive={multi} materials={len(gltf.get('materials', []))} "
        f"images={len(gltf.get('images', []))} missing={missing} extra={extra}",
        flush=True,
    )
    if multi or missing or extra:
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
        elif mode == "METALNESS":
            v = float(getattr(mat, "metallic", 0.0))
            emit_n.inputs["Color"].default_value = (v, v, v, 1.0)
        else:
            v = float(getattr(mat, "roughness", 0.5))
            emit_n.inputs["Color"].default_value = (v, v, v, 1.0)
        L.new(emit_n.outputs["Emission"], out_n.inputs["Surface"])
        return

    if mode == "COLOR":
        base_s = get_sock(bsdf, "Base Color")
        em_col_s = get_sock(bsdf, ["Emission Color", "Emission"])
        em_str_s = get_sock(bsdf, "Emission Strength")
        has_glow = em_col_s is not None and em_str_s is not None and (
            em_str_s.is_linked or em_str_s.default_value > 0.01
        )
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
    is_non_color = mode in ("NORMAL", "METALNESS", "ROUGHNESS")
    if img_name in bpy.data.images:
        bpy.data.images.remove(bpy.data.images[img_name], do_unlink=True)
    img = bpy.data.images.new(img_name, width=tex_size, height=tex_size, alpha=False, float_buffer=False)
    img.colorspace_settings.name = "Non-Color" if is_non_color else "sRGB"

    for tm in temp_mats:
        route_material_for_pass(tm, img, mode)

    scn.cycles.samples = 6 if mode in ("NORMAL", "COLOR") else 1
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
    nrm_map = N.new("ShaderNodeNormalMap")

    L.new(t_col.outputs["Color"], bsdf.inputs["Base Color"])
    L.new(t_met.outputs["Color"], bsdf.inputs["Metallic"])
    L.new(t_rgh.outputs["Color"], bsdf.inputs["Roughness"])
    L.new(t_nrm.outputs["Color"], nrm_map.inputs["Color"])
    L.new(nrm_map.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def make_lightweight_glb_mat(name, color_img):
    # Lightweight 512x512 Albedo-only GLB avoids flaky Open Cloud SurfaceAppearance TexturePack generation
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


def bake_and_export_monster(asset_name: str, script_path: str, target_col_name: str, preview_name: str):
    clear_scene()
    runpy.run_path(script_path, run_name="__main__")

    col = bpy.data.collections[target_col_name]
    src_objs = [o for o in col.all_objects if o.type == "MESH" and len(o.data.polygons) > 0]
    print(f"[MonsterBake] {asset_name}: found {len(src_objs)} MeshParts in '{target_col_name}'", flush=True)
    expected_count = EXPECTED_PARTS.get(asset_name)
    if expected_count is not None and len(src_objs) != expected_count:
        raise RuntimeError(f"{asset_name}: expected {expected_count} parts, got {len(src_objs)}")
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
    }
    temp_mats = list(mat_clone_map.values())
    baked_imgs = {}
    for mode in ("COLOR", "METALNESS", "ROUGHNESS", "NORMAL"):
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

    # Render EEVEE verification preview using ONLY the single baked 1K 4-map PBR atlas
    for _, dup in dup_objs:
        dup.data.materials[0] = preview_mat
    engines = {e.identifier for e in scn.render.bl_rna.properties["engine"].enum_items}
    scn.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in engines else "BLENDER_EEVEE"
    scn.render.resolution_x = 1280
    scn.render.resolution_y = 720
    scn.render.image_settings.file_format = "PNG"
    preview_path = os.path.join(OUT_DIR, preview_name)
    scn.render.filepath = preview_path
    if scn.camera:
        bpy.ops.render.render(write_still=True)
        print(f"RENDERED_BAKED_PREVIEW | {preview_path}", flush=True)


def main():
    bake_and_export_monster(
        "StalkerHound",
        r"c:\Users\ASUS\Downloads\stalkerhound_v4_1_model_only.py",
        "MechHound_Abomination",
        "preview_stalker_hound_baked.png",
    )
    bake_and_export_monster(
        "ArmoredBehemoth",
        r"c:\Users\ASUS\Downloads\armoredbehemoth_mech_taurus_v5.py",
        "ArmoredBehemoth_Abomination",
        "preview_armored_behemoth_baked.png",
    )
    print("MONSTERS_V4_1_BAKE_AND_EXPORT_OK", flush=True)


if __name__ == "__main__":
    main()
