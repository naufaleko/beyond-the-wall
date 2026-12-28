"""
Blender 5.0+ headless generator for Beyond the Wall P1 Firearm:
- FrontierRifle (.308 Heavy Semi-Auto Frontier Battle Rifle, MagSize=8, TearPower=28)

Mapped directly to the shared Firearms 1024x1024 4-Map PBR UV Atlas so zero extra
texture uploads are needed and SurfaceAppearance ("Firearms") binds automatically.

Coordinate convention (1 Blender unit = 1 Roblox stud, exact parity with build_firearms_p0.py):
- Origin (0, 0, 0) = center of right-hand pistol grip Handle
- Blender +Y -> Roblox -Z (muzzle forward)
- Blender -Y -> Roblox +Z (buttstock backward)
- Blender +Z -> Roblox +Y (iron sights / rail upward)
- Blender -X -> Roblox +X (right-hand charging handle & ejection port after Open Cloud Z-mirror + 180Y flip)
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

from build_firearms_p0 import (
    add_angled_grip_with_wraps,
    add_beveled_box,
    add_cyl,
    add_hex_bolt,
    build_pbr_material,
    finalize_object,
    generate_firearms_atlas,
    measure_and_export,
)


def build_frontier_rifle(mat: bpy.types.Material, col: bpy.types.Collection) -> tuple[bpy.types.Object, tuple[float, float, float]]:
    bm = bmesh.new()

    # 1. Wrapped Frontier Pistol Grip centered at Handle (0, 0, 0)
    add_angled_grip_with_wraps(bm, top_z=0.33, bot_z=-0.43, rx=0.125, ry=0.185, rake_y=-0.14, bands=4)
    add_beveled_box(bm, (0.27, 0.38, 0.08), (0.0, -0.07, -0.45), "Dark_Polymer", bevel_w=0.014)

    # 2. Hardwood & Steel-Strapped Frontier Buttstock (y = -0.15 .. -1.04)
    add_beveled_box(bm, (0.26, 0.34, 0.24), (0.0, -0.28, 0.38), "Forged_Gunmetal", bevel_w=0.018)
    add_beveled_box(bm, (0.24, 0.72, 0.34), (0.0, -0.68, 0.33), "Wood_Leather", bevel_w=0.028, rot_deg=(-5.0, 0.0, 0.0))
    add_beveled_box(bm, (0.26, 0.14, 0.38), (0.0, -0.96, 0.30), "Scrap_Rust", bevel_w=0.018)
    add_beveled_box(bm, (0.28, 0.09, 0.44), (0.0, -1.04, 0.30), "Dark_Polymer", bevel_w=0.018)
    add_hex_bolt(bm, (-0.14, -0.94, 0.38), -1.0, 0.026, 0.016)
    add_hex_bolt(bm, (0.14, -0.94, 0.22), 1.0, 0.026, 0.016)

    # 3. Stamped Steel .308 Receiver + Dust Cover + Charging Handle (y = -0.16 .. +0.96)
    add_beveled_box(bm, (0.36, 1.12, 0.36), (0.0, 0.40, 0.46), "Forged_Gunmetal", bevel_w=0.030)
    add_beveled_box(bm, (0.32, 0.82, 0.18), (0.0, 0.40, 0.24), "Forged_Gunmetal", bevel_w=0.020)
    # Ribbed top dust cover
    add_beveled_box(bm, (0.30, 0.96, 0.10), (0.0, 0.38, 0.65), "Honed_Steel", bevel_w=0.022)
    # Trigger guard + curved trigger
    add_beveled_box(bm, (0.11, 0.32, 0.045), (0.0, 0.22, 0.10), "Forged_Gunmetal", bevel_w=0.009)
    add_beveled_box(bm, (0.11, 0.055, 0.16), (0.0, 0.36, 0.17), "Forged_Gunmetal", bevel_w=0.009, rot_deg=(12.0, 0.0, 0.0))
    add_beveled_box(bm, (0.048, 0.048, 0.14), (0.0, 0.20, 0.19), "Brass_Hardware", bevel_w=0.006, rot_deg=(12.0, 0.0, 0.0))

    # Right-side (-X in Blender -> +X right side in Roblox) ejection port + reciprocating charging handle
    add_beveled_box(bm, (0.05, 0.40, 0.13), (-0.17, 0.48, 0.50), "Honed_Steel", bevel_w=0.007)
    add_beveled_box(bm, (0.055, 0.12, 0.12), (-0.175, 0.34, 0.50), "Brass_Hardware", bevel_w=0.006)
    add_cyl(bm, 0.030, 0.028, 0.15, (-0.23, 0.46, 0.50), "Honed_Steel", segs=10, axis="X")
    add_cyl(bm, 0.046, 0.042, 0.08, (-0.29, 0.46, 0.50), "Dark_Polymer", segs=10, axis="X")

    # 4. Detachable 8-Round .308 Steel Box Magazine (y = 0.46 .. 0.88, z = -0.34 .. +0.20)
    add_beveled_box(bm, (0.28, 0.46, 0.16), (0.0, 0.67, 0.20), "Scrap_Rust", bevel_w=0.015)
    add_beveled_box(bm, (0.22, 0.40, 0.48), (0.0, 0.68, -0.09), "Forged_Gunmetal", bevel_w=0.016, rot_deg=(6.0, 0.0, 0.0))
    add_beveled_box(bm, (0.25, 0.44, 0.06), (0.0, 0.70, -0.34), "Dark_Polymer", bevel_w=0.012, rot_deg=(6.0, 0.0, 0.0))
    for rz in (-0.01, -0.14):
        add_beveled_box(bm, (0.235, 0.32, 0.032), (0.0, 0.68, rz), "Honed_Steel", bevel_w=0.005, rot_deg=(6.0, 0.0, 0.0))

    # 5. Wood & Heat-Shielded Frontier Forend / Handguard (y = 0.94 .. 1.88, cradled by LeftHand IK at y ~ 1.44)
    add_beveled_box(bm, (0.34, 0.94, 0.28), (0.0, 1.41, 0.43), "Wood_Leather", bevel_w=0.028)
    add_beveled_box(bm, (0.36, 0.86, 0.12), (0.0, 1.41, 0.54), "Forged_Gunmetal", bevel_w=0.016)
    for i in range(4):
        vy = 1.12 + i * 0.19
        add_beveled_box(bm, (0.375, 0.09, 0.055), (0.0, vy, 0.54), "Dark_Polymer", bevel_w=0.005)
    # Front steel barrel band + sling loop stud
    add_beveled_box(bm, (0.37, 0.14, 0.32), (0.0, 1.84, 0.45), "Scrap_Rust", bevel_w=0.016)
    add_hex_bolt(bm, (0.19, 1.84, 0.45), 1.0, 0.026, 0.016)
    add_hex_bolt(bm, (-0.19, 1.84, 0.45), -1.0, 0.026, 0.016)

    # 6. Compact Scout Picatinny Rail + Ghost-Ring Iron Sights (z = 0.72)
    add_beveled_box(bm, (0.18, 0.92, 0.05), (0.0, 0.50, 0.72), "Honed_Steel", bevel_w=0.008)
    for i in range(6):
        ry = 0.12 + i * 0.15
        add_beveled_box(bm, (0.19, 0.045, 0.03), (0.0, ry, 0.755), "Dark_Polymer", bevel_w=0.003)
    # Rear aperture sight + front hooded post sight
    add_beveled_box(bm, (0.14, 0.09, 0.12), (0.0, -0.02, 0.76), "Forged_Gunmetal", bevel_w=0.010)
    add_beveled_box(bm, (0.10, 0.10, 0.14), (0.0, 2.26, 0.62), "Forged_Gunmetal", bevel_w=0.010)
    add_beveled_box(bm, (0.035, 0.04, 0.08), (0.0, 2.26, 0.70), "Brass_Hardware", bevel_w=0.004)

    # 7. Gas Tube, Heavy .308 Barrel & Slotted Flash Hider (y = 1.86 .. 2.72)
    add_cyl(bm, 0.054, 0.050, 0.48, (0.0, 2.08, 0.60), "Honed_Steel", segs=10, axis="Y")
    add_beveled_box(bm, (0.16, 0.16, 0.22), (0.0, 2.26, 0.54), "Scrap_Rust", bevel_w=0.014)  # Gas block
    add_cyl(bm, 0.082, 0.072, 0.72, (0.0, 2.22, 0.48), "Honed_Steel", segs=12, axis="Y")
    # Slotted compensator / flash hider (y = 2.54 .. 2.74)
    add_cyl(bm, 0.096, 0.092, 0.22, (0.0, 2.63, 0.48), "Forged_Gunmetal", segs=12, axis="Y")
    add_cyl(bm, 0.052, 0.052, 0.06, (0.0, 2.73, 0.48), "Dark_Polymer", segs=10, axis="Y")

    muzzle_blender = (0.0, 2.74, 0.48)
    obj = finalize_object("FrontierRifle", bm, mat, col)
    return obj, muzzle_blender


def render_frontier_rifle_sheet(rifle_obj: bpy.types.Object):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720

    world = bpy.data.worlds.get("World") or bpy.data.worlds.new("World")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.09, 0.10, 0.12, 1.0)
        bg.inputs[1].default_value = 0.85

    def add_light(name: str, ltype: str, loc, rot_deg, energy: float, color=(1, 1, 1), size=3.0):
        ldata = bpy.data.lights.new(name, type=ltype)
        ldata.energy = energy
        ldata.color = color
        if hasattr(ldata, "size"):
            ldata.size = size
        lobj = bpy.data.objects.new(name, ldata)
        lobj.location = loc
        lobj.rotation_euler = tuple(math.radians(a) for a in rot_deg)
        bpy.context.scene.collection.objects.link(lobj)

    add_light("KeyLight", "AREA", (-2.6, 2.2, 2.6), (52, 0, -135), 110.0, (1.0, 0.96, 0.90), 3.0)
    add_light("FillLight", "AREA", (2.8, 0.5, 1.4), (72, 0, 110), 55.0, (0.76, 0.86, 1.0), 4.0)
    add_light("RimLight", "AREA", (0.2, 3.6, 2.0), (112, 0, 175), 80.0, (1.0, 0.82, 0.62), 2.5)

    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 45.0
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    bpy.context.scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    target = Vector((0.0, 0.85, 0.35))
    cam_pos = Vector((-3.8, 1.15, 0.85))
    direction = target - cam_pos
    cam_obj.location = cam_pos
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    out_png = os.path.join(OUT_DIR, "preview_frontier_rifle.png")
    scene.render.filepath = out_png
    bpy.ops.render.render(write_still=True)
    print(f"Rendered {out_png}")


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    col = bpy.data.collections.new("FrontierRifleP1")
    bpy.context.scene.collection.children.link(col)

    img_alb, img_orm, img_nrm = generate_firearms_atlas(512)
    mat = build_pbr_material("Firearms_PBR", img_alb, img_orm, img_nrm)

    rifle_obj, muzzle_blender = build_frontier_rifle(mat, col)
    metrics = {"FrontierRifle": measure_and_export(rifle_obj, "FrontierRifle", muzzle_blender)}

    metrics_path = os.path.join(OUT_DIR, "frontier_rifle_metrics.json")
    with open(metrics_path, "w", encoding="utf-8") as f:
        json.dump(metrics, f, indent=2)
    print(f"Wrote {metrics_path}")

    render_frontier_rifle_sheet(rifle_obj)


if __name__ == "__main__":
    main()
