"""
Blender 5.2 headless builder for Beyond the Wall:
14 Sculta-generated South Jakarta Prop Variants (Trees, Bushes, Houses, Buildings).

Imports `prop_variants_raw.glb`, assigns 1K PBR atlas UVs from existing JakartaWorld families,
exports compact 512x512 GLBs, records `prop_variants_metrics.json`, and renders EEVEE contact sheets.

Run:
  blender -b --factory-startup -P build_prop_variants.py
"""

import json
import math
import os

import bmesh
import bpy
from mathutils import Vector


HERE = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))
PBR_1K_DIR = os.path.join(REPO_ROOT, "tools", "pbr-pipeline", "generated_1k")
RAW_GLB = os.path.join(HERE, "prop_variants_raw.glb")
METRICS_PATH = os.path.join(HERE, "prop_variants_metrics.json")

CAMP_REGIONS = {
    "Banyan_Bark":       (0.018, 0.018, 0.315, 0.482),
    "Tropical_Foliage":  (0.018, 0.518, 0.315, 0.982),
    "Smuggler_Tarp":     (0.351, 0.018, 0.648, 0.482),
    "Contraband_Wood":   (0.351, 0.518, 0.648, 0.982),
    "Scorched_Concrete": (0.684, 0.018, 0.982, 0.482),
    "Charred_OilDrum":   (0.684, 0.518, 0.825, 0.982),
    "Bounty_NoticeZinc": (0.842, 0.518, 0.982, 0.982),
}

KAMPUNG_REGIONS = {
    "Damp_Plaster":    (0.018, 0.018, 0.315, 0.482),
    "Exposed_Brick":   (0.018, 0.518, 0.315, 0.982),
    "Rolling_Door":    (0.351, 0.018, 0.648, 0.482),
    "Clay_RoofTile":   (0.351, 0.518, 0.648, 0.982),
    "Corrugated_Zinc": (0.684, 0.018, 0.982, 0.482),
    "Weathered_Wood":  (0.684, 0.518, 0.825, 0.982),
    "Portal_Hazard":   (0.842, 0.518, 0.982, 0.982),
}

HIGHRISE_REGIONS = {
    "Curtain_Glass":  (0.018, 0.018, 0.315, 0.482),
    "Mossy_Concrete": (0.018, 0.518, 0.315, 0.982),
    "Sun_Louvre":     (0.351, 0.018, 0.648, 0.482),
    "Lobby_Granite":  (0.351, 0.518, 0.648, 0.982),
    "Rooftop_Mech":   (0.684, 0.018, 0.982, 0.482),
    "Exposed_Rebar":  (0.684, 0.518, 0.825, 0.982),
    "Accent_Band":    (0.842, 0.518, 0.982, 0.982),
}

ASSET_SPECS = [
    ("TropicalBanyanTree_V2", "JakartaFoliageAndCamp", CAMP_REGIONS),
    ("TropicalTrembesi_V3", "JakartaFoliageAndCamp", CAMP_REGIONS),
    ("TropicalKapokPalm_V4", "JakartaFoliageAndCamp", CAMP_REGIONS),
    ("TropicalUnderbrush_V2", "JakartaFoliageAndCamp", CAMP_REGIONS),
    ("TropicalUnderbrush_V3", "JakartaFoliageAndCamp", CAMP_REGIONS),
    ("TropicalUnderbrush_V4", "JakartaFoliageAndCamp", CAMP_REGIONS),
    ("KampungHouse_V2", "JakartaKampungRuko", KAMPUNG_REGIONS),
    ("KampungHouse_V3", "JakartaKampungRuko", KAMPUNG_REGIONS),
    ("KampungHouse_V4", "JakartaKampungRuko", KAMPUNG_REGIONS),
    ("Ruko_V2", "JakartaKampungRuko", KAMPUNG_REGIONS),
    ("SimatupangTower_V2", "JakartaHighrise", HIGHRISE_REGIONS),
    ("SimatupangTower_V3", "JakartaHighrise", HIGHRISE_REGIONS),
    ("SimatupangMidOffice_V2", "JakartaHighrise", HIGHRISE_REGIONS),
    ("SimatupangMidOffice_V3", "JakartaHighrise", HIGHRISE_REGIONS),
]


def load_pbr_family_material(family: str):
    fam_dir = os.path.join(PBR_1K_DIR, family)
    img_alb = bpy.data.images.load(os.path.join(fam_dir, f"{family}_Albedo.png"))
    img_alb.colorspace_settings.name = "sRGB"
    img_nrm = bpy.data.images.load(os.path.join(fam_dir, f"{family}_Normal.png"))
    img_nrm.colorspace_settings.name = "Non-Color"
    img_met = bpy.data.images.load(os.path.join(fam_dir, f"{family}_Metalness.png"))
    img_met.colorspace_settings.name = "Non-Color"
    img_rgh = bpy.data.images.load(os.path.join(fam_dir, f"{family}_Roughness.png"))
    img_rgh.colorspace_settings.name = "Non-Color"

    mat = bpy.data.materials.new(f"{family}_PBR")
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    n_alb = nt.nodes.new("ShaderNodeTexImage")
    n_alb.image = img_alb
    nt.links.new(n_alb.outputs["Color"], bsdf.inputs["Base Color"])

    n_met = nt.nodes.new("ShaderNodeTexImage")
    n_met.image = img_met
    nt.links.new(n_met.outputs["Color"], bsdf.inputs["Metallic"])

    n_rgh = nt.nodes.new("ShaderNodeTexImage")
    n_rgh.image = img_rgh
    nt.links.new(n_rgh.outputs["Color"], bsdf.inputs["Roughness"])

    n_nrm = nt.nodes.new("ShaderNodeTexImage")
    n_nrm.image = img_nrm
    n_map = nt.nodes.new("ShaderNodeNormalMap")
    n_map.inputs["Strength"].default_value = 1.0
    nt.links.new(n_nrm.outputs["Color"], n_map.inputs["Color"])
    nt.links.new(n_map.outputs["Normal"], bsdf.inputs["Normal"])

    return mat, img_alb


def make_lightweight_export_material(name: str, src_alb: bpy.types.Image) -> bpy.types.Material:
    small = src_alb.copy()
    small.name = f"{name}_Export512"
    small.scale(512, 512)
    small.pack()

    mat = bpy.data.materials.new(f"{name}_GLB")
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = 0.82
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = small
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    return mat


def assign_box_uvs_to_mesh(mesh: bpy.types.Mesh, regions_map: dict, region: str):
    bm = bmesh.new()
    bm.from_mesh(mesh)
    uv_layer = bm.loops.layers.uv.verify()
    u0, v0, u1, v1 = regions_map[region]
    pad_u = (u1 - u0) * 0.03
    pad_v = (v1 - v0) * 0.03
    u0 += pad_u
    u1 -= pad_u
    v0 += pad_v
    v1 -= pad_v
    du, dv = u1 - u0, v1 - v0

    verts = list(bm.verts)
    if verts:
        min_x = min(v.co.x for v in verts)
        max_x = max(v.co.x for v in verts)
        min_y = min(v.co.y for v in verts)
        max_y = max(v.co.y for v in verts)
        min_z = min(v.co.z for v in verts)
        max_z = max(v.co.z for v in verts)
        rx = max(max_x - min_x, 0.01)
        ry = max(max_y - min_y, 0.01)
        rz = max(max_z - min_z, 0.01)

        for f in bm.faces:
            n = f.normal
            ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
            for loop in f.loops:
                co = loop.vert.co
                if az >= ax and az >= ay:
                    lu = (co.x - min_x) / rx
                    lv = (co.y - min_y) / ry
                elif ax >= ay:
                    lu = (co.y - min_y) / ry
                    lv = (co.z - min_z) / rz
                else:
                    lu = (co.x - min_x) / rx
                    lv = (co.z - min_z) / rz
                loop[uv_layer].uv = (u0 + lu * du, v0 + lv * dv)

    bm.to_mesh(mesh)
    bm.free()


def export_single(obj: bpy.types.Object, filename: str, export_mat: bpy.types.Material) -> dict:
    bpy.ops.object.select_all(action="DESELECT")
    orig_loc = obj.location.copy()
    orig_rot = obj.rotation_euler.copy()
    orig_mat = obj.data.materials[0]

    obj.location = (0.0, 0.0, 0.0)
    obj.rotation_euler = (0.0, 0.0, 0.0)
    obj.data.materials[0] = export_mat
    bpy.context.view_layer.update()

    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    glb_path = os.path.join(HERE, filename)
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
    )

    obj.data.materials[0] = orig_mat
    obj.data.calc_loop_triangles()
    coords = [v.co for v in obj.data.vertices]
    min_v = Vector((min(c.x for c in coords), min(c.y for c in coords), min(c.z for c in coords)))
    max_v = Vector((max(c.x for c in coords), max(c.y for c in coords), max(c.z for c in coords)))
    dims = max_v - min_v
    center = (min_v + max_v) * 0.5

    obj.location = orig_loc
    obj.rotation_euler = orig_rot
    obj.select_set(False)

    info = {
        "file": filename,
        "fileBytes": os.path.getsize(glb_path),
        "verts": len(obj.data.vertices),
        "tris": len(obj.data.loop_triangles),
        "sizeStuds": [round(dims.x, 3), round(dims.z, 3), round(dims.y, 3)],
        "robloxCenterOffsetFromOrigin": [round(center.x, 3), round(center.z, 3), -round(center.y, 3)],
    }
    print("PROPVAR_EXPORT |", json.dumps(info))
    return info


def render_sheet(name: str, placements: list, cam_loc: Vector, cam_target: Vector):
    scene = bpy.context.scene
    engines = {e.identifier for e in scene.render.bl_rna.properties["engine"].enum_items}
    scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in engines else "BLENDER_EEVEE"
    scene.render.resolution_x = 1600
    scene.render.resolution_y = 920
    scene.render.image_settings.file_format = "PNG"

    if not scene.world:
        world = bpy.data.worlds.new("PropVarStudio")
        scene.world = world
        bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
        bg.inputs["Color"].default_value = (0.072, 0.088, 0.104, 1.0)
        bg.inputs["Strength"].default_value = 1.25

    rig_col = bpy.data.collections.get("RenderRigPropVar")
    if not rig_col:
        rig_col = bpy.data.collections.new("RenderRigPropVar")
        scene.collection.children.link(rig_col)
        for sname, rot_deg, energy, color in (
            ("KeySun", (50, -30, 32), 4.3, (1.0, 0.95, 0.88)),
            ("FillSun", (60, 26, -142), 2.3, (0.76, 0.88, 1.0)),
        ):
            ld = bpy.data.lights.new(sname, type="SUN")
            ld.energy = energy
            ld.color = color
            lo = bpy.data.objects.new(sname, ld)
            rig_col.objects.link(lo)
            lo.rotation_euler = tuple(math.radians(a) for a in rot_deg)

    cam_obj = bpy.data.objects.get("PropVarCam")
    if not cam_obj:
        cam_d = bpy.data.cameras.new("PropVarCam")
        cam_d.lens = 32.0
        cam_d.clip_end = 1500.0
        cam_obj = bpy.data.objects.new("PropVarCam", cam_d)
        rig_col.objects.link(cam_obj)
    scene.camera = cam_obj

    # Hide all asset meshes first, then show only those in placements
    for obj in bpy.data.objects:
        if obj.type == "MESH":
            obj.hide_render = True

    for obj, loc, yaw in placements:
        obj.hide_render = False
        obj.location = loc
        obj.rotation_euler = (0.0, 0.0, math.radians(yaw))

    cam_obj.location = cam_loc
    cam_obj.rotation_euler = (cam_target - cam_loc).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(HERE, name)
    bpy.ops.render.render(write_still=True)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=RAW_GLB)

    # Apply world transforms to every imported mesh so Z-up / stud scale is baked in
    bpy.ops.object.select_all(action="DESELECT")
    mesh_objs = [o for o in bpy.data.objects if o.type == "MESH"]
    for o in mesh_objs:
        o.parent = None
        o.matrix_world = o.matrix_world
    bpy.context.view_layer.update()
    for o in mesh_objs:
        if o.data.users > 1:
            o.data = o.data.copy()
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # Remove empty parent nodes left over from glTF import
    for o in list(bpy.data.objects):
        if o.type != "MESH":
            bpy.data.objects.remove(o, do_unlink=True)

    fam_mats = {}
    exp_mats = {}
    for fam in ("JakartaFoliageAndCamp", "JakartaKampungRuko", "JakartaHighrise"):
        pbr_mat, alb = load_pbr_family_material(fam)
        fam_mats[fam] = pbr_mat
        exp_mats[fam] = make_lightweight_export_material(fam, alb)

    built = {}
    metrics = {}
    for asset_key, fam, regions_map in ASSET_SPECS:
        prefix = f"{asset_key}__"
        parts = [o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith(prefix)]
        if not parts:
            raise RuntimeError(f"Missing Sculta parts for {asset_key}")

        for p in parts:
            region = p.name[len(prefix):]
            if region not in regions_map:
                raise RuntimeError(f"Unknown UV region {region} on {p.name}")
            assign_box_uvs_to_mesh(p.data, regions_map, region)
            p.data.materials.clear()
            p.data.materials.append(fam_mats[fam])

        bpy.ops.object.select_all(action="DESELECT")
        for p in parts:
            p.select_set(True)
        bpy.context.view_layer.objects.active = parts[0]
        if len(parts) > 1:
            bpy.ops.object.join()

        joined = bpy.context.view_layer.objects.active
        joined.name = f"{asset_key}Mesh"
        joined.data.name = f"{asset_key}Mesh"
        built[asset_key] = joined
        metrics[asset_key] = export_single(joined, f"{asset_key}.glb", exp_mats[fam])

    with open(METRICS_PATH, "w", encoding="utf-8") as fh:
        json.dump(metrics, fh, indent=2)

    render_sheet(
        "preview_foliage_bushes.png",
        [
            (built["TropicalBanyanTree_V2"], (-26.0, -8.0, 0.0), 0.0),
            (built["TropicalTrembesi_V3"], (0.0, -10.0, 0.0), 15.0),
            (built["TropicalKapokPalm_V4"], (26.0, -8.0, 0.0), -10.0),
            (built["TropicalUnderbrush_V2"], (-18.0, 18.0, 0.0), 0.0),
            (built["TropicalUnderbrush_V3"], (0.0, 18.0, 0.0), 10.0),
            (built["TropicalUnderbrush_V4"], (18.0, 18.0, 0.0), -15.0),
        ],
        Vector((0.0, 68.0, 26.0)),
        Vector((0.0, 2.0, 12.0)),
    )

    render_sheet(
        "preview_houses_buildings.png",
        [
            (built["SimatupangTower_V2"], (-66.0, 42.0, 0.0), -18.0),
            (built["SimatupangTower_V3"], (0.0, 46.0, 0.0), 0.0),
            (built["SimatupangMidOffice_V2"], (64.0, 34.0, 0.0), 18.0),
            (built["SimatupangMidOffice_V3"], (112.0, 28.0, 0.0), -12.0),
            (built["KampungHouse_V2"], (-54.0, -24.0, 0.0), 12.0),
            (built["KampungHouse_V3"], (-18.0, -26.0, 0.0), -8.0),
            (built["KampungHouse_V4"], (16.0, -26.0, 0.0), 10.0),
            (built["Ruko_V2"], (52.0, -24.0, 0.0), -10.0),
        ],
        Vector((18.0, -210.0, 82.0)),
        Vector((14.0, 8.0, 38.0)),
    )

    print("PROPVAR_ALL_DONE | 14 GLBs + 2 EEVEE contact sheets rendered.")


if __name__ == "__main__":
    main()
