"""
Blender 5.0+ headless generator for Beyond the Wall Survival Horror Batch 3:
1. RukoLurker.glb      (Blind hunched indoor mutant: 17 articulated parts + Comp_AcousticCrest + Comp_VocalSac + Comp_Left/RightLegTendon)
2. BanditHeadMask.glb  (Scrap hood + respirator mask for R15 Head, mapped to FrontierFort 1K PBR)
3. BanditChestRig.glb  (Welded scrap plate chest rig + shoulder pauldrons for R15 UpperTorso, mapped to FrontierFort 1K PBR)

Coordinate convention (1 Blender unit = 1 Roblox stud):
- RukoLurker: Pelvis/Root at (0,0,0), feet claws rest at z = -2.55, Blender +Y = Forward (-Z in Roblox)
- Bandit Armor: Local part center (0,0,0), Blender +Y = Forward (-Z in Roblox)
"""

import json
import math
import os
import sys
import bpy
import bmesh
from mathutils import Vector

MONSTER_DIR = os.path.dirname(os.path.abspath(__file__))
WORLD_DIR = os.path.normpath(os.path.join(MONSTER_DIR, "..", "PropsAndWorld"))
sys.path.insert(0, MONSTER_DIR)
sys.path.insert(0, WORLD_DIR)

from build_monsters_hzd import (
    add_box,
    add_organic_loft,
    add_spike,
    build_3seg_mutant_leg,
    build_material,
    export_clean_glb,
    finalize_part,
    generate_mutant_atlas,
)
from build_medical_and_world_p1 import (
    FORT_REGIONS,
    add_box as add_fort_box,
    add_cyl as add_fort_cyl,
    export_single,
    finish_mesh,
    generate_fort_atlas,
    make_mat as make_fort_mat,
)


def build_ruko_lurker(mat, col) -> tuple[list[bpy.types.Object], dict]:
    p = "RL"
    objs = []
    ground_z = -2.55

    # Exact joint pivots matching MonsterRigBuilder JOINT_SPECS.RukoLurker
    waist_pt = (0.0, -0.18, 0.08)
    neck_pt = (0.0, 2.02, 0.42)
    tail_pt = (0.0, -2.05, 0.04)
    fl_hip, fl_knee, fl_ankle = (-1.16, 1.38, -0.12), (-1.24, 1.24, -1.24), (-1.22, 1.50, -2.14)
    fr_hip, fr_knee, fr_ankle = ( 1.16, 1.38, -0.12), ( 1.24, 1.24, -1.24), ( 1.22, 1.50, -2.14)
    rl_hip, rl_knee, rl_ankle = (-1.04, -1.36, -0.10), (-1.08, -0.96, -1.18), (-1.08, -1.52, -2.06)
    rr_hip, rr_knee, rr_ankle = ( 1.04, -1.36, -0.10), ( 1.08, -0.96, -1.18), ( 1.08, -1.52, -2.06)

    # A. UpperTorso (hunched pale-necrotic torso with protruding shoulder blades & spine ridge)
    bm_ut = bmesh.new()
    ut_stations = [
        (0.0, -0.22, 0.08, 0.72, 0.56),
        (0.0,  0.42, 0.24, 0.94, 0.72),
        (0.0,  1.22, 0.38, 1.06, 0.80),
        (0.0,  1.88, 0.40, 0.82, 0.64),
        (0.0,  2.14, 0.42, 0.54, 0.48),
    ]
    add_organic_loft(bm_ut, ut_stations, "Pale_Bone", segs=10, axis="Y")
    # Torn dorsal muscle groove & protruding rib arcs
    add_box(bm_ut, (0.78, 1.80, 0.34), (0.0, 0.88, 0.96), "Gore_Flesh", bevel=0.07)
    for ry in (0.18, 0.64, 1.10, 1.52):
        for sx in (-1.0, 1.0):
            add_box(bm_ut, (0.16, 0.13, 0.88), (sx * 0.92, ry, 0.22), "Pale_Bone", bevel=0.03, rot=(12, sx * 24, 0))
    for sy, sh in ((0.10, 0.52), (0.72, 0.68), (1.36, 0.64)):
        add_spike(bm_ut, 0.10, 0.015, sh, (0.0, sy, 1.14), "Pale_Bone", rot=(-28, 0, 0))
    objs.append(finalize_part(p, "UpperTorso", bm_ut, mat, col))

    # B. LowerTorso (gaunt stalker pelvis)
    bm_lt = bmesh.new()
    lt_stations = [
        (0.0, -2.10, 0.02, 0.52, 0.44),
        (0.0, -1.46, 0.00, 0.80, 0.62),
        (0.0, -0.78, -0.02, 0.62, 0.50),
        (0.0, -0.14, 0.08, 0.70, 0.54),
    ]
    add_organic_loft(bm_lt, lt_stations, "Scarred_Hide", segs=10, axis="Y")
    for sx in (-1.0, 1.0):
        add_box(bm_lt, (0.28, 0.72, 0.38), (sx * 0.70, -1.36, 0.26), "Pale_Bone", bevel=0.05, rot=(8, sx * -16, 0))
    objs.append(finalize_part(p, "LowerTorso", bm_lt, mat, col))

    # C. Head (eyeless pale blind skull + gaping acoustic jaw)
    bm_hd = bmesh.new()
    hd_stations = [
        (0.0, 2.02, 0.40, 0.54, 0.50),
        (0.0, 2.52, 0.48, 0.66, 0.62),
        (0.0, 3.04, 0.46, 0.50, 0.52),
        (0.0, 3.42, 0.36, 0.32, 0.36),
    ]
    add_organic_loft(bm_hd, hd_stations, "Pale_Bone", segs=10, axis="Y")
    # Scarred eyeless brow socket plate (visually blind!)
    add_box(bm_hd, (0.86, 0.42, 0.28), (0.0, 2.86, 0.64), "Gore_Flesh", bevel=0.05, rot=(-16, 0, 0))
    # Lower jaw with jagged teeth
    add_box(bm_hd, (0.64, 0.82, 0.24), (0.0, 2.94, 0.14), "Pale_Bone", bevel=0.04, rot=(14, 0, 0))
    for tx in (-0.24, -0.08, 0.08, 0.24):
        add_spike(bm_hd, 0.055, 0.010, 0.24, (tx, 3.22, 0.26), "Pale_Bone", rot=(172, 0, 0))
        add_spike(bm_hd, 0.050, 0.010, 0.20, (tx, 3.18, 0.20), "Pale_Bone", rot=(-10, 0, 0))
    objs.append(finalize_part(p, "Head", bm_hd, mat, col))

    # D. OpticVisor (replaced visually with glowing recessed acoustic sensory slit on forehead)
    bm_vs = bmesh.new()
    add_box(bm_vs, (0.66, 0.14, 0.12), (0.0, 2.98, 0.62), "Cyan_Sinew", bevel=0.02, rot=(-12, 0, 0))
    objs.append(finalize_part(p, "OpticVisor", bm_vs, mat, col))

    # E. Tail (stunted exposed spine tail)
    bm_tl = bmesh.new()
    tl_stations = [
        (0.0, -2.02, 0.04, 0.22, 0.22),
        (0.0, -2.64, -0.04, 0.14, 0.14),
        (0.0, -3.18, -0.10, 0.07, 0.07),
    ]
    add_organic_loft(bm_tl, tl_stations, "Pale_Bone", segs=8, axis="Y")
    objs.append(finalize_part(p, "Tail", bm_tl, mat, col))

    # F. 4 Articulated Legs (long-clawed forelimbs + digitigrade rear legs with tendons)
    objs.extend(build_3seg_mutant_leg(p, "FL", -1.0, False, fl_hip, fl_knee, fl_ankle, ground_z, 0.96, mat, col, None))
    objs.extend(build_3seg_mutant_leg(p, "FR",  1.0, False, fr_hip, fr_knee, fr_ankle, ground_z, 0.96, mat, col, None))
    objs.extend(build_3seg_mutant_leg(p, "RL", -1.0, True,  rl_hip, rl_knee, rl_ankle, ground_z, 0.90, mat, col, "Comp_LeftLegTendon"))
    objs.extend(build_3seg_mutant_leg(p, "RR",  1.0, True,  rr_hip, rr_knee, rr_ankle, ground_z, 0.90, mat, col, "Comp_RightLegTendon"))

    # G. Destructible Comp_AcousticCrest (wide flared sonar bone-ear plates on sides & crown of Head -> ArmorPlate)
    bm_ac = bmesh.new()
    for sx in (-1.0, 1.0):
        add_box(bm_ac, (0.20, 0.86, 0.92), (sx * 0.68, 2.66, 0.72), "Scrap_Rust", bevel=0.04, rot=(14, sx * 34, sx * -18))
        add_spike(bm_ac, 0.11, 0.02, 0.56, (sx * 0.82, 2.48, 1.08), "Pale_Bone", rot=(-24, sx * 38, 0))
    add_box(bm_ac, (0.98, 0.52, 0.20), (0.0, 2.58, 0.98), "Scrap_Rust", bevel=0.04, rot=(-16, 0, 0))
    objs.append(finalize_part(p, "Comp_AcousticCrest", bm_ac, mat, col))

    # H. Destructible Comp_VocalSac (throbbing pale-green resonant throat gland -> ElementalSac -> drops VocalSac_T1!)
    bm_vsac = bmesh.new()
    sac_stations = [
        (0.0, 1.98, 0.16, 0.44, 0.34),
        (0.0, 2.38, 0.04, 0.64, 0.50),
        (0.0, 2.74, 0.06, 0.48, 0.38),
    ]
    add_organic_loft(bm_vsac, sac_stations, "Acid_Boil", segs=10, axis="Y")
    for sx in (-0.36, 0.36):
        add_box(bm_vsac, (0.14, 0.58, 0.16), (sx, 2.36, 0.04), "Gore_Flesh", bevel=0.03)
    objs.append(finalize_part(p, "Comp_VocalSac", bm_vsac, mat, col))

    metrics = {
        "Species": "RukoLurker",
        "Parts": len(objs),
        "HipHeight": 2.60,
        "UpperTorsoCenter": [round(float(objs[0].location.x), 4), round(float(objs[0].location.y), 4), round(float(objs[0].location.z), 4)],
        "Joints": {
            "Waist": list(waist_pt),
            "Neck": list(neck_pt),
            "Tail": list(tail_pt),
            "FL": {"Hip": list(fl_hip), "Knee": list(fl_knee), "Ankle": list(fl_ankle)},
            "FR": {"Hip": list(fr_hip), "Knee": list(fr_knee), "Ankle": list(fr_ankle)},
            "RL": {"Hip": list(rl_hip), "Knee": list(rl_knee), "Ankle": list(rl_ankle)},
            "RR": {"Hip": list(rr_hip), "Knee": list(rr_knee), "Ankle": list(rr_ankle)},
        },
    }
    return objs, metrics


def build_bandit_outfit(mat, col) -> tuple[bpy.types.Object, bpy.types.Object]:
    # 1. BanditHeadMask (R15 Head armor: rugged hood cowl + respirator mask + amber goggles)
    bm_h = bmesh.new()
    add_fort_box(bm_h, FORT_REGIONS, (1.28, 1.24, 0.24), (0.0, -0.04, 0.54), "Dark_Girder", bevel=0.03)
    add_fort_box(bm_h, FORT_REGIONS, (1.30, 0.38, 1.06), (0.0, -0.52, 0.08), "Dark_Girder", bevel=0.03)
    for sx in (-0.58, 0.58):
        add_fort_box(bm_h, FORT_REGIONS, (0.16, 1.02, 1.02), (sx, -0.06, 0.06), "Dark_Girder", bevel=0.025)
    # Armored face respirator + twin filter canisters + dark visor strip
    add_fort_box(bm_h, FORT_REGIONS, (0.94, 0.36, 0.54), (0.0, 0.54, -0.20), "Rust_BlastDoor", bevel=0.03)
    add_fort_cyl(bm_h, FORT_REGIONS, 0.16, 0.16, 0.30, (-0.32, 0.68, -0.26), "Corrugated_Iron", segs=10, axis="Y", rot=(0, 0, -24))
    add_fort_cyl(bm_h, FORT_REGIONS, 0.16, 0.16, 0.30, (0.32, 0.68, -0.26), "Corrugated_Iron", segs=10, axis="Y", rot=(0, 0, 24))
    add_fort_box(bm_h, FORT_REGIONS, (0.98, 0.18, 0.24), (0.0, 0.58, 0.14), "Hazard_Stripe", bevel=0.018)
    head_mask = finish_mesh("BanditHeadMaskMesh", bm_h, mat, col)

    # 2. BanditChestRig (R15 UpperTorso armor: welded chest plate + ammo pouches + left scrap pauldron)
    bm_c = bmesh.new()
    add_fort_box(bm_c, FORT_REGIONS, (2.14, 1.18, 1.56), (0.0, 0.0, 0.0), "Dark_Girder", bevel=0.04)
    add_fort_box(bm_c, FORT_REGIONS, (1.76, 0.22, 1.18), (0.0, 0.58, 0.06), "Rust_BlastDoor", bevel=0.03)
    add_fort_box(bm_c, FORT_REGIONS, (1.64, 0.22, 1.12), (0.0, -0.58, 0.04), "Corrugated_Iron", bevel=0.03)
    # Chest magazine pouches & hazard strap
    for px in (-0.48, 0.0, 0.48):
        add_fort_box(bm_c, FORT_REGIONS, (0.36, 0.22, 0.52), (px, 0.68, -0.24), "Deck_Timber", bevel=0.02)
    add_fort_box(bm_c, FORT_REGIONS, (1.84, 0.08, 0.16), (0.0, 0.69, 0.36), "Hazard_Stripe", bevel=0.01)
    # Asymmetric left scrap shoulder guard
    add_fort_box(bm_c, FORT_REGIONS, (0.76, 1.10, 0.34), (-1.18, 0.0, 0.72), "Rust_BlastDoor", bevel=0.03, rot=(0.0, -18.0, 0.0))
    chest_rig = finish_mesh("BanditChestRigMesh", bm_c, mat, col)

    return head_mask, chest_rig


def render_contact_sheet(lurker_objs: list[bpy.types.Object], head_mask: bpy.types.Object, chest_rig: bpy.types.Object) -> str:
    scene = bpy.context.scene
    engines = {e.identifier for e in scene.render.bl_rna.properties["engine"].enum_items}
    scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in engines else "BLENDER_EEVEE"
    scene.render.resolution_x = 1600
    scene.render.resolution_y = 900
    scene.render.image_settings.file_format = "PNG"

    world = bpy.data.worlds.new("Batch3MonsterStudio")
    scene.world = world
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.048, 0.054, 0.066, 1.0)
    bg.inputs["Strength"].default_value = 1.15

    rig_col = bpy.data.collections.new("Batch3RenderRig")
    scene.collection.children.link(rig_col)

    def add_sun(name, rot_deg, energy, color):
        ld = bpy.data.lights.new(name, type="SUN")
        ld.energy = energy
        ld.color = color
        lo = bpy.data.objects.new(name, ld)
        rig_col.objects.link(lo)
        lo.rotation_euler = (math.radians(rot_deg[0]), math.radians(rot_deg[1]), math.radians(rot_deg[2]))

    add_sun("KeySun", (48, -22, 36), 3.9, (1.0, 0.96, 0.90))
    add_sun("RimSun", (60, 28, -145), 2.3, (0.72, 0.86, 1.0))

    # Position Bandit pieces beside RukoLurker for 1 clean overview contact sheet
    head_mask.location = (4.2, 0.5, 1.4)
    chest_rig.location = (4.2, 0.5, -0.6)

    cam_d = bpy.data.cameras.new("Batch3Cam")
    cam_d.lens = 35.0
    cam = bpy.data.objects.new("Batch3Cam", cam_d)
    rig_col.objects.link(cam)
    scene.camera = cam

    target = Vector((1.2, 0.4, -0.2))
    cam.location = Vector((-6.4, 9.8, 3.6))
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()

    preview_path = os.path.join(MONSTER_DIR, "preview_batch3_rukolurker_bandit.png")
    scene.render.filepath = preview_path
    bpy.ops.render.render(write_still=True)

    head_mask.location = (0.0, 0.0, 0.0)
    chest_rig.location = (0.0, 0.0, 0.0)
    print("BATCH3_MONSTER_PREVIEW_RENDERED |", preview_path)
    return preview_path


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0

    mut_alb, mut_orm, mut_ems = generate_mutant_atlas(512)
    mut_mat = build_material(mut_alb, mut_orm, mut_ems)

    fort_alb, fort_orm = generate_fort_atlas(512)
    fort_mat = make_fort_mat("FrontierFort_PBR", fort_alb, fort_orm)

    col_m = bpy.data.collections.new("RukoLurkerCol")
    col_b = bpy.data.collections.new("BanditOutfitCol")
    scene.collection.children.link(col_m)
    scene.collection.children.link(col_b)

    lurker_objs, lurker_metrics = build_ruko_lurker(mut_mat, col_m)
    head_mask, chest_rig = build_bandit_outfit(fort_mat, col_b)

    # Export RukoLurker.glb in Monster folder and Bandit pieces in PropsAndWorld
    lurker_glb = export_clean_glb(lurker_objs, "RukoLurker.glb")
    head_info = export_single(head_mask, "BanditHeadMask.glb")
    chest_info = export_single(chest_rig, "BanditChestRig.glb")

    metrics_path = os.path.join(MONSTER_DIR, "batch3_monster_metrics.json")
    with open(metrics_path, "w", encoding="utf-8") as fh:
        json.dump(
            {
                "RukoLurker": lurker_metrics,
                "RukoLurkerGlb": lurker_glb,
                "BanditHeadMask": head_info,
                "BanditChestRig": chest_info,
            },
            fh,
            indent=2,
        )

    render_contact_sheet(lurker_objs, head_mask, chest_rig)
    print("BATCH3_BLENDER_ASSETS_DONE |", metrics_path)


if __name__ == "__main__":
    main()
