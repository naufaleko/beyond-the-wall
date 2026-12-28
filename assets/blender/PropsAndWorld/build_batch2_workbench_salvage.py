"""
Blender 5.0+ headless generator for Beyond the Wall Survival Horror Batch 2:
1. ArtisanWorkbench.glb (8.4 x 3.4 x 6.6 stud Gunsmith & Bio-Specimen Field Forge mapped to FrontierFort 1K PBR)
2. SalvageCrate.glb     (3.4 x 2.3 x 1.95 stud Padlocked Tactical Salvage Cache mapped to FrontierFort 1K PBR)

Coordinate convention (1 Blender unit = 1 Roblox stud):
- Origin (0, 0, 0) = Ground center under prop
- Blender +Y = Front (-Z in Roblox after CFrame.Angles(0, math.pi, 0))
- Blender +Z = Up (+Y in Roblox)
- Blender +X = Right (+X in Roblox)
"""

import json
import math
import os
import sys
import bpy
import bmesh
from mathutils import Vector

OUT_DIR = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, OUT_DIR)

from build_medical_and_world_p1 import (
    FORT_REGIONS,
    add_box,
    add_cyl,
    export_single,
    finish_mesh,
    generate_fort_atlas,
    make_mat,
)


def build_artisan_workbench(mat: bpy.types.Material, col: bpy.types.Collection) -> bpy.types.Object:
    bm = bmesh.new()

    # 1. Heavy welded steel legs, anchor footplates, lower corrugated shelf, and side cross-braces
    leg_xs = (-3.75, 3.75)
    leg_ys = (-1.32, 1.32)
    for lx in leg_xs:
        for ly in leg_ys:
            add_box(bm, FORT_REGIONS, (0.34, 0.34, 0.10), (lx, ly, 0.05), "Concrete_Base", bevel=0.015)
            add_box(bm, FORT_REGIONS, (0.24, 0.24, 2.86), (lx, ly, 1.48), "Dark_Girder", bevel=0.018)
        # Side horizontal tie-bars & diagonal brace
        add_box(bm, FORT_REGIONS, (0.18, 2.52, 0.18), (lx, 0.0, 0.62), "Dark_Girder", bevel=0.012)
        add_box(bm, FORT_REGIONS, (0.18, 2.52, 0.18), (lx, 0.0, 2.74), "Dark_Girder", bevel=0.012)
        add_box(bm, FORT_REGIONS, (0.10, 2.75, 0.12), (lx, 0.0, 1.68), "Rust_BlastDoor", bevel=0.010, rot=(36.0, 0.0, 0.0))

    # Lower storage shelf + stacked spare steel stock & ammo tin under table
    add_box(bm, FORT_REGIONS, (7.36, 2.48, 0.12), (0.0, 0.0, 0.64), "Corrugated_Iron", bevel=0.015)
    add_box(bm, FORT_REGIONS, (7.56, 0.16, 0.20), (0.0, 1.24, 0.66), "Dark_Girder", bevel=0.012)
    add_box(bm, FORT_REGIONS, (7.56, 0.16, 0.20), (0.0, -1.24, 0.66), "Dark_Girder", bevel=0.012)
    add_box(bm, FORT_REGIONS, (1.85, 1.25, 0.86), (-2.10, -0.15, 1.13), "Rust_BlastDoor", bevel=0.024)
    add_box(bm, FORT_REGIONS, (1.90, 1.30, 0.12), (-2.10, -0.15, 1.58), "Dark_Girder", bevel=0.016)
    add_box(bm, FORT_REGIONS, (1.50, 1.10, 0.64), (1.80, 0.10, 1.02), "Deck_Timber", bevel=0.020, rot=(0.0, 0.0, -7.0))
    add_box(bm, FORT_REGIONS, (1.54, 0.18, 0.66), (1.80, 0.10, 1.02), "Hazard_Stripe", bevel=0.010, rot=(0.0, 0.0, -7.0))

    # 2. Thick meranti timber butcher-block tabletop + riveted angle-iron frame & hazard front strip
    for idx in range(5):
        py = -1.24 + idx * 0.62
        add_box(bm, FORT_REGIONS, (8.06, 0.59, 0.24), (0.0, py, 2.98), "Deck_Timber", bevel=0.018)
    add_box(bm, FORT_REGIONS, (8.24, 0.14, 0.28), (0.0, 1.56, 2.97), "Dark_Girder", bevel=0.014)
    add_box(bm, FORT_REGIONS, (7.80, 0.05, 0.12), (0.0, 1.63, 2.97), "Hazard_Stripe", bevel=0.006)
    add_box(bm, FORT_REGIONS, (8.24, 0.14, 0.28), (0.0, -1.56, 2.97), "Dark_Girder", bevel=0.014)
    add_box(bm, FORT_REGIONS, (0.14, 3.24, 0.28), (-4.08, 0.0, 2.97), "Dark_Girder", bevel=0.014)
    add_box(bm, FORT_REGIONS, (0.14, 3.24, 0.28), (4.08, 0.0, 2.97), "Dark_Girder", bevel=0.014)

    # 3. Left station: Heavy Cast-Iron Gunsmith Vise + clamped milled firearm receiver
    vx, vy = -2.85, 1.18
    add_box(bm, FORT_REGIONS, (0.76, 0.82, 0.16), (vx, vy - 0.12, 3.18), "Dark_Girder", bevel=0.018)
    add_box(bm, FORT_REGIONS, (0.64, 0.26, 0.52), (vx, vy - 0.34, 3.46), "Dark_Girder", bevel=0.020)
    add_box(bm, FORT_REGIONS, (0.64, 0.24, 0.50), (vx, vy + 0.16, 3.45), "Rust_BlastDoor", bevel=0.020)
    add_cyl(bm, FORT_REGIONS, 0.065, 0.065, 0.92, (vx, vy + 0.08, 3.36), "Corrugated_Iron", segs=10, axis="Y")
    add_cyl(bm, FORT_REGIONS, 0.036, 0.036, 0.62, (vx, vy + 0.52, 3.36), "Corrugated_Iron", segs=8, axis="X", rot=(0.0, 18.0, 0.0))
    # Clamped weapon barrel & upper receiver blank inside vise jaws
    add_box(bm, FORT_REGIONS, (1.15, 0.18, 0.22), (vx + 0.15, vy - 0.09, 3.62), "Corrugated_Iron", bevel=0.014)
    add_cyl(bm, FORT_REGIONS, 0.055, 0.050, 1.35, (vx + 0.95, vy - 0.09, 3.65), "Dark_Girder", segs=10, axis="X")

    # 4. Center-right station: Dual-Wheel Bench Grinder + Bio-Organ Clean-Tear Dissection Tray
    gx, gy = 0.65, -0.78
    add_box(bm, FORT_REGIONS, (0.72, 0.56, 0.14), (gx, gy, 3.17), "Dark_Girder", bevel=0.015)
    add_cyl(bm, FORT_REGIONS, 0.24, 0.24, 0.58, (gx, gy, 3.46), "Rust_BlastDoor", segs=12, axis="X")
    for sx in (-0.42, 0.42):
        add_cyl(bm, FORT_REGIONS, 0.34, 0.34, 0.14, (gx + sx, gy, 3.46), "Concrete_Base", segs=14, axis="X")
        add_box(bm, FORT_REGIONS, (0.20, 0.44, 0.42), (gx + sx, gy - 0.12, 3.54), "Dark_Girder", bevel=0.016)

    # Stainless / corrugated surgical tray holding harvested bio-specimen canisters on right front
    tx, ty = 2.55, 0.52
    add_box(bm, FORT_REGIONS, (1.76, 1.18, 0.08), (tx, ty, 3.14), "Corrugated_Iron", bevel=0.012, rot=(0.0, 0.0, 5.0))
    add_box(bm, FORT_REGIONS, (1.82, 0.08, 0.16), (tx, ty + 0.56, 3.19), "Dark_Girder", bevel=0.008)
    add_box(bm, FORT_REGIONS, (1.82, 0.08, 0.16), (tx, ty - 0.56, 3.19), "Dark_Girder", bevel=0.008)
    add_cyl(bm, FORT_REGIONS, 0.22, 0.22, 0.52, (tx - 0.36, ty - 0.06, 3.42), "Searchlight", segs=12, axis="Z")
    add_cyl(bm, FORT_REGIONS, 0.24, 0.24, 0.10, (tx - 0.36, ty - 0.06, 3.70), "Dark_Girder", segs=12, axis="Z")
    add_cyl(bm, FORT_REGIONS, 0.17, 0.17, 0.40, (tx + 0.32, ty + 0.12, 3.36), "Rust_BlastDoor", segs=10, axis="Z")

    # 5. Tall Welder Oxy-Gas Cylinder strapped to right flank (+X = 4.38)
    cx, cy = 4.42, -0.78
    add_cyl(bm, FORT_REGIONS, 0.42, 0.42, 3.40, (cx, cy, 1.72), "Rust_BlastDoor", segs=14, axis="Z")
    add_cyl(bm, FORT_REGIONS, 0.42, 0.14, 0.46, (cx, cy, 3.64), "Rust_BlastDoor", segs=14, axis="Z")
    add_cyl(bm, FORT_REGIONS, 0.11, 0.11, 0.32, (cx, cy, 3.98), "Corrugated_Iron", segs=10, axis="Z")
    add_cyl(bm, FORT_REGIONS, 0.13, 0.13, 0.08, (cx - 0.14, cy + 0.14, 4.02), "Searchlight", segs=10, axis="Y")
    add_box(bm, FORT_REGIONS, (0.96, 0.54, 0.12), (cx - 0.12, cy, 2.38), "Hazard_Stripe", bevel=0.010)

    # 6. Rear Pegboard Tool Rack, Top Parts Shelf & Overhead Work-Lamp Hood
    for px in (-3.85, 0.0, 3.85):
        add_box(bm, FORT_REGIONS, (0.20, 0.20, 2.86), (px, -1.48, 4.50), "Dark_Girder", bevel=0.015)
    add_box(bm, FORT_REGIONS, (7.74, 0.12, 2.36), (0.0, -1.46, 4.46), "Corrugated_Iron", bevel=0.015)
    add_box(bm, FORT_REGIONS, (8.04, 0.72, 0.14), (0.0, -1.24, 5.74), "Deck_Timber", bevel=0.016)
    add_box(bm, FORT_REGIONS, (8.12, 0.10, 0.18), (0.0, -0.88, 5.76), "Hazard_Stripe", bevel=0.008)

    # Mounted hand tools on pegboard (wrenches, hammer, saw frame)
    for wx in (-2.75, -2.25, -1.75):
        add_box(bm, FORT_REGIONS, (0.12, 0.08, 0.96), (wx, -1.36, 4.56), "Dark_Girder", bevel=0.010)
        add_box(bm, FORT_REGIONS, (0.26, 0.08, 0.18), (wx, -1.36, 5.04), "Dark_Girder", bevel=0.010)
    # Hammer & hacksaw on pegboard
    add_box(bm, FORT_REGIONS, (0.10, 0.08, 1.05), (-0.85, -1.36, 4.48), "Deck_Timber", bevel=0.010, rot=(0.0, 12.0, 0.0))
    add_box(bm, FORT_REGIONS, (0.46, 0.14, 0.20), (-0.75, -1.36, 4.96), "Dark_Girder", bevel=0.012, rot=(0.0, 12.0, 0.0))
    add_box(bm, FORT_REGIONS, (1.35, 0.08, 0.56), (2.25, -1.36, 4.66), "Rust_BlastDoor", bevel=0.012)

    # Overhead industrial lamp arm projecting forward over the tabletop
    add_box(bm, FORT_REGIONS, (0.18, 0.18, 0.82), (-0.40, -1.46, 6.16), "Dark_Girder", bevel=0.012)
    add_box(bm, FORT_REGIONS, (0.16, 1.75, 0.16), (-0.40, -0.64, 6.50), "Dark_Girder", bevel=0.012, rot=(-8.0, 0.0, 0.0))
    add_cyl(bm, FORT_REGIONS, 0.58, 0.22, 0.34, (-0.40, 0.18, 6.24), "Dark_Girder", segs=12, axis="Z")
    add_cyl(bm, FORT_REGIONS, 0.48, 0.48, 0.08, (-0.40, 0.18, 6.06), "Searchlight", segs=12, axis="Z")

    return finish_mesh("ArtisanWorkbenchMesh", bm, mat, col)


def build_salvage_crate(mat: bpy.types.Material, col: bpy.types.Collection) -> bpy.types.Object:
    bm = bmesh.new()

    # 1. Bottom skid runners so crate sits proudly off wet Ruko / Kampung floors
    for sx in (-1.28, 0.0, 1.28):
        add_box(bm, FORT_REGIONS, (0.28, 2.24, 0.16), (sx, 0.0, 0.08), "Dark_Girder", bevel=0.014)

    # 2. Weathered timber body chest + corrugated steel side panels
    add_box(bm, FORT_REGIONS, (3.24, 2.08, 1.32), (0.0, 0.0, 0.82), "Deck_Timber", bevel=0.024)
    add_box(bm, FORT_REGIONS, (2.76, 2.14, 0.92), (0.0, 0.0, 0.84), "Corrugated_Iron", bevel=0.016)
    add_box(bm, FORT_REGIONS, (3.30, 1.62, 0.92), (0.0, 0.0, 0.84), "Corrugated_Iron", bevel=0.016)

    # 3. Corner steel L-ribs & hazard stencil identification band
    for cx in (-1.58, 1.58):
        for cy in (-1.00, 1.00):
            add_box(bm, FORT_REGIONS, (0.20, 0.20, 1.42), (cx, cy, 0.84), "Dark_Girder", bevel=0.014)
    add_box(bm, FORT_REGIONS, (3.32, 2.16, 0.22), (0.0, 0.0, 1.06), "Hazard_Stripe", bevel=0.010)

    # 4. Domed / beveled armored lid + top reinforcement ribs + acoustic transponder lens
    add_box(bm, FORT_REGIONS, (3.42, 2.26, 0.24), (0.0, 0.0, 1.58), "Rust_BlastDoor", bevel=0.022)
    add_box(bm, FORT_REGIONS, (3.16, 1.96, 0.16), (0.0, 0.0, 1.76), "Corrugated_Iron", bevel=0.020)
    for rx in (-1.12, 0.0, 1.12):
        add_box(bm, FORT_REGIONS, (0.22, 2.30, 0.30), (rx, 0.0, 1.68), "Dark_Girder", bevel=0.014)
    add_cyl(bm, FORT_REGIONS, 0.16, 0.18, 0.10, (0.56, 0.42, 1.87), "Searchlight", segs=10, axis="Z")

    # 5. Front heavy hasp latches + padlock + side carry handles
    for lx in (-0.86, 0.86):
        add_box(bm, FORT_REGIONS, (0.24, 0.14, 0.44), (lx, 1.11, 1.38), "Dark_Girder", bevel=0.012)
        add_box(bm, FORT_REGIONS, (0.18, 0.16, 0.22), (lx, 1.14, 1.16), "Rust_BlastDoor", bevel=0.010)
    # Center padlock
    add_box(bm, FORT_REGIONS, (0.26, 0.14, 0.30), (0.0, 1.16, 1.24), "Rust_BlastDoor", bevel=0.012)
    add_cyl(bm, FORT_REGIONS, 0.09, 0.09, 0.10, (0.0, 1.16, 1.42), "Corrugated_Iron", segs=10, axis="Y")
    # Side handles
    for hx in (-1.68, 1.68):
        add_box(bm, FORT_REGIONS, (0.10, 0.72, 0.12), (hx, 0.0, 0.96), "Dark_Girder", bevel=0.010)

    return finish_mesh("SalvageCrateMesh", bm, mat, col)


def render_contact_sheet(workbench_obj: bpy.types.Object, crate_obj: bpy.types.Object) -> str:
    scene = bpy.context.scene
    engines = {e.identifier for e in scene.render.bl_rna.properties["engine"].enum_items}
    scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in engines else "BLENDER_EEVEE"
    scene.render.resolution_x = 1600
    scene.render.resolution_y = 900
    scene.render.image_settings.file_format = "PNG"

    world = bpy.data.worlds.new("Batch2CraftingStudio")
    scene.world = world
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.052, 0.062, 0.078, 1.0)
    bg.inputs["Strength"].default_value = 1.15

    rig_col = bpy.data.collections.new("Batch2RenderRig")
    scene.collection.children.link(rig_col)

    def add_sun(name, rot_deg, energy, color):
        ld = bpy.data.lights.new(name, type="SUN")
        ld.energy = energy
        ld.color = color
        lo = bpy.data.objects.new(name, ld)
        rig_col.objects.link(lo)
        lo.rotation_euler = (
            math.radians(rot_deg[0]),
            math.radians(rot_deg[1]),
            math.radians(rot_deg[2]),
        )

    add_sun("KeySun", (52, -24, 34), 3.8, (1.0, 0.95, 0.88))
    add_sun("RimSun", (58, 28, -142), 2.3, (0.72, 0.86, 1.0))
    add_sun("FillSun", (74, 10, 15), 1.4, (0.90, 0.92, 0.98))

    # Stage side-by-side 3/4 front + rear views so every angle is visually inspected before upload
    wb_rear = workbench_obj.copy()
    wb_rear.data = workbench_obj.data
    rig_col.objects.link(wb_rear)

    cr_rear = crate_obj.copy()
    cr_rear.data = crate_obj.data
    rig_col.objects.link(cr_rear)

    workbench_obj.location = (-4.4, 0.0, 0.0)
    wb_rear.location = (4.8, -1.6, 0.0)
    wb_rear.rotation_euler = (0.0, 0.0, math.radians(158.0))

    crate_obj.location = (-2.6, 4.3, 0.0)
    cr_rear.location = (2.2, 4.3, 0.0)
    cr_rear.rotation_euler = (0.0, 0.0, math.radians(-142.0))

    cam_d = bpy.data.cameras.new("Batch2Cam")
    cam_d.lens = 35.0
    cam = bpy.data.objects.new("Batch2Cam", cam_d)
    rig_col.objects.link(cam)
    scene.camera = cam

    target = Vector((0.1, 1.2, 2.4))
    cam.location = Vector((-1.4, 14.2, 6.8))
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()

    preview_path = os.path.join(OUT_DIR, "preview_batch2_workbench_salvage.png")
    scene.render.filepath = preview_path
    bpy.ops.render.render(write_still=True)

    bpy.data.objects.remove(wb_rear, do_unlink=True)
    bpy.data.objects.remove(cr_rear, do_unlink=True)
    workbench_obj.location = (0.0, 0.0, 0.0)
    crate_obj.location = (0.0, 0.0, 0.0)
    print("BATCH2_PREVIEW_RENDERED |", preview_path)
    return preview_path


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0

    fort_alb, fort_orm = generate_fort_atlas(512)
    fort_mat = make_mat("FrontierFort_PBR", fort_alb, fort_orm)

    col = bpy.data.collections.new("Batch2CraftingProps")
    scene.collection.children.link(col)

    workbench_obj = build_artisan_workbench(fort_mat, col)
    crate_obj = build_salvage_crate(fort_mat, col)

    metrics = {
        "ArtisanWorkbench": export_single(workbench_obj, "ArtisanWorkbench.glb"),
        "SalvageCrate": export_single(crate_obj, "SalvageCrate.glb"),
    }
    metrics_path = os.path.join(OUT_DIR, "batch2_workbench_metrics.json")
    with open(metrics_path, "w", encoding="utf-8") as fh:
        json.dump(metrics, fh, indent=2)

    render_contact_sheet(workbench_obj, crate_obj)
    print("BATCH2_BLENDER_DONE |", metrics_path)


if __name__ == "__main__":
    main()
