"""
Blender 5.0+ headless generator for Beyond the Wall Heavy Anti-Materiel Sniper:
- HeavySniper ("APEX .50 BMG", Bolt-Action Anti-Materiel Rifle, MagSize=5, TearPower=85)

Mapped directly to the shared Firearms 1024x1024 4-Map PBR UV Atlas so zero extra
texture uploads are needed and SurfaceAppearance ("Firearms") binds automatically.

Coordinate convention (1 Blender unit = 1 Roblox stud, exact parity with build_firearms_p0.py):
- Origin (0, 0, 0) = center of right-hand pistol grip Handle
- Blender +Y -> Roblox -Z (muzzle forward)
- Blender -Y -> Roblox +Z (skeleton buttstock backward)
- Blender +Z -> Roblox +Y (scope & top rail upward)
- Blender -X -> Roblox +X (right-hand bolt handle & ejection port after Open Cloud Z-mirror + 180Y flip)
"""

import json
import math
import os
import sys
import bpy
import bmesh
from mathutils import Matrix, Vector

OUT_DIR = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, OUT_DIR)

from build_firearms_p0 import (
    ATLAS_REGIONS,
    add_angled_grip_with_wraps,
    add_beveled_box,
    add_cyl,
    add_hex_bolt,
    add_lofted_prism,
    assign_region_uvs,
    build_pbr_material,
    finalize_object,
    generate_firearms_atlas,
    measure_and_export,
)


def build_heavy_sniper(mat: bpy.types.Material, col: bpy.types.Collection) -> tuple[bpy.types.Object, tuple[float, float, float]]:
    bm = bmesh.new()

    # 1. Ergonomic wrapped tactical sniper pistol grip centered at Handle (0, 0, 0)
    add_angled_grip_with_wraps(bm, top_z=0.35, bot_z=-0.46, rx=0.135, ry=0.195, rake_y=-0.15, bands=4)
    add_beveled_box(bm, (0.30, 0.42, 0.09), (0.0, -0.08, -0.49), "Dark_Polymer", bevel_w=0.016)

    # 2. Skeletonized Anti-Materiel Chassis Buttstock + Adjustable Cheek Rest + Rear Monopod (y = -0.14 .. -1.08)
    # Upper & lower structural chassis struts
    add_beveled_box(bm, (0.32, 0.94, 0.14), (0.0, -0.58, 0.44), "Forged_Gunmetal", bevel_w=0.022)
    add_cyl(bm, 0.046, 0.042, 0.84, (0.0, -0.58, 0.12), "Honed_Steel", segs=10, axis="Y", rot_deg=(-8.0, 0.0, 0.0))
    # Rear vertical buttplate tower + thick ribbed recoil rubber pad
    add_beveled_box(bm, (0.34, 0.16, 0.58), (0.0, -0.98, 0.28), "Forged_Gunmetal", bevel_w=0.020)
    add_beveled_box(bm, (0.36, 0.11, 0.62), (0.0, -1.07, 0.28), "Dark_Polymer", bevel_w=0.022)
    # Raised polymer sniper cheek-weld riser + brass thumbwheel screws
    add_beveled_box(bm, (0.35, 0.52, 0.13), (0.0, -0.62, 0.58), "Dark_Polymer", bevel_w=0.024)
    for cy in (-0.48, -0.76):
        add_cyl(bm, 0.036, 0.036, 0.12, (0.0, cy, 0.50), "Honed_Steel", segs=8, axis="Z")
        add_hex_bolt(bm, (-0.18, cy, 0.44), -1.0, 0.034, 0.022)
    # Rear precision elevation monopod foot
    add_cyl(bm, 0.048, 0.044, 0.24, (0.0, -0.88, -0.02), "Forged_Gunmetal", segs=10, axis="Z")
    add_cyl(bm, 0.068, 0.068, 0.06, (0.0, -0.88, -0.14), "Brass_Hardware", segs=10, axis="Z")

    # 3. Heavy Machined .50 BMG Upper & Lower Receiver Chassis (y = -0.16 .. +1.12)
    add_beveled_box(bm, (0.44, 1.28, 0.42), (0.0, 0.48, 0.50), "Forged_Gunmetal", bevel_w=0.036)
    add_beveled_box(bm, (0.38, 0.92, 0.22), (0.0, 0.46, 0.24), "Forged_Gunmetal", bevel_w=0.024)
    # Trigger guard + match straight trigger
    add_beveled_box(bm, (0.12, 0.36, 0.05), (0.0, 0.24, 0.10), "Forged_Gunmetal", bevel_w=0.010)
    add_beveled_box(bm, (0.12, 0.06, 0.18), (0.0, 0.40, 0.18), "Forged_Gunmetal", bevel_w=0.010, rot_deg=(12.0, 0.0, 0.0))
    add_beveled_box(bm, (0.055, 0.055, 0.16), (0.0, 0.21, 0.21), "Brass_Hardware", bevel_w=0.008, rot_deg=(10.0, 0.0, 0.0))

    # Right-side (-X in Blender -> +X right side in Roblox) .50 ejection port + spiral fluted bolt + tactical bolt knob
    add_beveled_box(bm, (0.06, 0.54, 0.17), (-0.20, 0.50, 0.54), "Honed_Steel", bevel_w=0.008)
    add_beveled_box(bm, (0.07, 0.14, 0.16), (-0.21, 0.22, 0.54), "Brass_Hardware", bevel_w=0.008)
    # Swept bolt handle arm & oversized knurled tactical cone knob
    add_cyl(bm, 0.034, 0.030, 0.20, (-0.27, 0.18, 0.49), "Honed_Steel", segs=10, axis="X", rot_deg=(0.0, 22.0, -14.0))
    add_cyl(bm, 0.064, 0.048, 0.13, (-0.36, 0.15, 0.44), "Dark_Polymer", segs=10, axis="X", rot_deg=(0.0, 22.0, -14.0))

    # 4. Detachable 5-Round .50 BMG Ribbed Steel Box Magazine (y = 0.48 .. 1.06, z = -0.44 .. +0.20)
    add_beveled_box(bm, (0.34, 0.62, 0.20), (0.0, 0.76, 0.20), "Scrap_Rust", bevel_w=0.018)  # Magwell collar
    add_hex_bolt(bm, (0.18, 0.76, 0.22), 1.0, 0.030, 0.020)
    add_hex_bolt(bm, (-0.18, 0.76, 0.22), -1.0, 0.030, 0.020)
    add_beveled_box(bm, (0.27, 0.56, 0.58), (0.0, 0.77, -0.14), "Forged_Gunmetal", bevel_w=0.020, rot_deg=(4.0, 0.0, 0.0))
    add_beveled_box(bm, (0.30, 0.60, 0.08), (0.0, 0.79, -0.44), "Dark_Polymer", bevel_w=0.016, rot_deg=(4.0, 0.0, 0.0))
    for rz in (-0.02, -0.16, -0.30):
        add_beveled_box(bm, (0.285, 0.46, 0.038), (0.0, 0.77, rz), "Honed_Steel", bevel_w=0.006, rot_deg=(4.0, 0.0, 0.0))

    # 5. Long Slotted Anti-Materiel Handguard / Forend (y = 1.10 .. 2.28, cradled by LeftHand IK at y ~ 1.58)
    add_beveled_box(bm, (0.42, 1.22, 0.36), (0.0, 1.68, 0.48), "Forged_Gunmetal", bevel_w=0.032)
    add_beveled_box(bm, (0.34, 1.14, 0.10), (0.0, 1.66, 0.30), "Wood_Leather", bevel_w=0.020)  # Wrapped under-forend grip pad
    # Side cooling M-LOK / ventilation slots along handguard
    for i in range(4):
        sy = 1.26 + i * 0.27
        add_beveled_box(bm, (0.445, 0.16, 0.09), (0.0, sy, 0.50), "Dark_Polymer", bevel_w=0.006)
    # Scrap-rust front reinforce band + carry handle folding bracket
    add_beveled_box(bm, (0.45, 0.18, 0.39), (0.0, 2.18, 0.48), "Scrap_Rust", bevel_w=0.018)
    add_hex_bolt(bm, (0.23, 2.18, 0.48), 1.0, 0.032, 0.020)
    add_hex_bolt(bm, (-0.23, 2.18, 0.48), -1.0, 0.032, 0.020)

    # Full-length monolithic Picatinny top rail (y = -0.10 .. 2.24, z = 0.73)
    add_beveled_box(bm, (0.22, 2.34, 0.06), (0.0, 1.07, 0.73), "Honed_Steel", bevel_w=0.010)
    for i in range(12):
        ry = -0.02 + i * 0.19
        add_beveled_box(bm, (0.23, 0.055, 0.035), (0.0, ry, 0.77), "Dark_Polymer", bevel_w=0.004)

    # 6. Folded Twin Tactical Bipod Assembly under front of handguard (y = 1.54 .. 2.26, z = 0.16)
    add_beveled_box(bm, (0.26, 0.18, 0.12), (0.0, 2.18, 0.24), "Forged_Gunmetal", bevel_w=0.014)
    for sx in (-1.0, 1.0):
        # Folded backward spring-loaded legs hugging under the handguard cleanly
        add_cyl(bm, 0.034, 0.030, 0.68, (sx * 0.16, 1.82, 0.17), "Honed_Steel", segs=8, axis="Y")
        add_cyl(bm, 0.044, 0.040, 0.12, (sx * 0.16, 1.46, 0.17), "Dark_Polymer", segs=8, axis="Y")
        add_hex_bolt(bm, (sx * 0.15, 2.18, 0.22), sx, 0.028, 0.018)

    # 7. Heavy Free-Float Fluted .50 BMG Barrel + Iconic V-Swept 2-Chamber Arrowhead Muzzle Brake (y = 2.26 .. 3.42)
    add_cyl(bm, 0.108, 0.094, 1.02, (0.0, 2.76, 0.53), "Honed_Steel", segs=12, axis="Y")
    # Barrel fluting dark grooves
    for ang_deg in (35, 145, 215, 325):
        rad = math.radians(ang_deg)
        fx = math.cos(rad) * 0.096
        fz = 0.53 + math.sin(rad) * 0.096
        add_beveled_box(bm, (0.024, 0.76, 0.024), (fx, 2.74, fz), "Dark_Polymer", bevel_w=0.003)

    # Iconic Barrett-style Arrowhead Dual-Baffle .50 BMG Muzzle Brake (y = 3.22 .. 3.54)
    add_beveled_box(bm, (0.36, 0.32, 0.24), (0.0, 3.37, 0.53), "Scrap_Rust", bevel_w=0.024)
    # Swept V-baffle side gill vents
    for by in (3.31, 3.43):
        add_beveled_box(bm, (0.38, 0.065, 0.15), (0.0, by, 0.53), "Dark_Polymer", bevel_w=0.006, rot_deg=(0.0, 0.0, 18.0))
        add_beveled_box(bm, (0.38, 0.065, 0.15), (0.0, by, 0.53), "Dark_Polymer", bevel_w=0.006, rot_deg=(0.0, 0.0, -18.0))
    add_cyl(bm, 0.068, 0.068, 0.08, (0.0, 3.53, 0.53), "Dark_Polymer", segs=10, axis="Y")  # .50 bore exit

    # 8. Long-Range SHD 6x-12x Tactical Ballistic Scope + Dual Cantilever Rings + Sunshade (z = 0.96)
    scope_z = 0.98
    for ry in (0.18, 0.84):
        add_beveled_box(bm, (0.24, 0.14, 0.22), (0.0, ry, 0.85), "Forged_Gunmetal", bevel_w=0.014)
        add_cyl(bm, 0.132, 0.132, 0.14, (0.0, ry, scope_z), "Forged_Gunmetal", segs=12, axis="Y")
        add_hex_bolt(bm, (-0.125, ry, 0.83), -1.0, 0.026, 0.016)
    # Main 34mm optic tube
    add_cyl(bm, 0.105, 0.105, 0.96, (0.0, 0.52, scope_z), "Dark_Polymer", segs=12, axis="Y")
    # Rear ocular bell + throw lever (y = -0.22 .. +0.06)
    add_cyl(bm, 0.145, 0.112, 0.28, (0.0, -0.08, scope_z), "Forged_Gunmetal", segs=14, axis="Y")
    add_cyl(bm, 0.126, 0.126, 0.025, (0.0, -0.22, scope_z), "Crimson_Shell", segs=12, axis="Y")  # Coated ocular lens
    # Front 56mm objective bell + extended honeycomb sunshade (y = +0.98 .. +1.52)
    add_cyl(bm, 0.112, 0.182, 0.26, (0.0, 1.11, scope_z), "Forged_Gunmetal", segs=14, axis="Y")
    add_cyl(bm, 0.184, 0.184, 0.30, (0.0, 1.38, scope_z), "Dark_Polymer", segs=14, axis="Y")
    add_cyl(bm, 0.162, 0.162, 0.025, (0.0, 1.52, scope_z), "Crimson_Shell", segs=12, axis="Y")  # Ruby anti-glare objective lens
    # Elevation, windage & parallax turrets with brass zero-stop caps
    add_cyl(bm, 0.072, 0.068, 0.13, (0.0, 0.50, scope_z + 0.14), "Forged_Gunmetal", segs=10, axis="Z")
    add_cyl(bm, 0.056, 0.056, 0.03, (0.0, 0.50, scope_z + 0.21), "Brass_Hardware", segs=10, axis="Z")
    add_cyl(bm, 0.068, 0.064, 0.12, (-0.14, 0.50, scope_z), "Forged_Gunmetal", segs=10, axis="X")
    add_cyl(bm, 0.052, 0.052, 0.03, (-0.20, 0.50, scope_z), "Brass_Hardware", segs=10, axis="X")
    add_cyl(bm, 0.064, 0.060, 0.11, (0.14, 0.50, scope_z), "Dark_Polymer", segs=10, axis="X")

    obj = finalize_object("HeavySniperMesh", bm, mat, col)
    muzzle_blender = (0.0, 3.56, 0.53)
    return obj, muzzle_blender


def render_sniper_contact_sheet(sniper_obj: bpy.types.Object):
    scene = bpy.context.scene
    engines = {e.identifier for e in scene.render.bl_rna.properties["engine"].enum_items}
    scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in engines else "BLENDER_EEVEE"
    scene.render.resolution_x = 1360
    scene.render.resolution_y = 760
    scene.render.image_settings.file_format = "PNG"

    world = bpy.data.worlds.new("SniperStudio")
    scene.world = world
    world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.045, 0.052, 0.065, 1.0)
    bg.inputs["Strength"].default_value = 1.0

    showcase_col = bpy.data.collections.new("SniperShowcase")
    scene.collection.children.link(showcase_col)

    # Top copy: right-side 3/4 view (showing bolt handle, ejection port, turrets, muzzle brake)
    c_top = sniper_obj.copy()
    c_top.location = Vector((0.0, -1.15, 0.95))
    c_top.rotation_euler = (0.0, 0.0, math.radians(14.0))
    showcase_col.objects.link(c_top)

    # Bottom copy: flipped 180Z so left-side profile + objective ruby lens + bipod are visible simultaneously!
    c_bot = sniper_obj.copy()
    c_bot.location = Vector((0.0, 1.25, -1.05))
    c_bot.rotation_euler = (0.0, math.radians(-8.0), math.radians(196.0))
    showcase_col.objects.link(c_bot)

    sniper_obj.hide_render = True

    def add_light(name, loc, target, energy, size, color):
        ld = bpy.data.lights.new(name, type="AREA")
        ld.energy = energy
        ld.size = size
        ld.color = color
        lo = bpy.data.objects.new(name, ld)
        showcase_col.objects.link(lo)
        lo.location = loc
        lo.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()

    center = Vector((0.0, 0.05, 0.10))
    add_light("Key", (-6.2, -1.6, 4.2), center, 480.0, 4.2, (1.0, 0.96, 0.90))
    add_light("Rim", (5.8, 3.2, 3.2), center, 420.0, 3.6, (0.72, 0.86, 1.0))
    add_light("Fill", (-5.2, 2.8, -2.0), center, 230.0, 4.4, (0.95, 0.86, 0.78))

    cam_d = bpy.data.cameras.new("SniperCam")
    cam_d.lens = 42.0
    cam = bpy.data.objects.new("SniperCam", cam_d)
    showcase_col.objects.link(cam)
    scene.camera = cam

    cam.location = Vector((-7.6, -0.35, 0.32))
    cam.rotation_euler = (center - cam.location).to_track_quat("-Z", "Y").to_euler()

    preview_path = os.path.join(OUT_DIR, "preview_heavy_sniper.png")
    scene.render.filepath = preview_path
    bpy.ops.render.render(write_still=True)

    bpy.data.objects.remove(c_top, do_unlink=True)
    bpy.data.objects.remove(c_bot, do_unlink=True)
    sniper_obj.hide_render = False
    print("SNIPER_PREVIEW_RENDERED |", preview_path)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0

    img_alb, img_orm, img_nrm = generate_firearms_atlas(512)
    mat = build_pbr_material("Firearms_PBR", img_alb, img_orm, img_nrm)

    col = bpy.data.collections.new("HeavySniperCol")
    scene.collection.children.link(col)

    sniper_obj, sniper_muz = build_heavy_sniper(mat, col)
    info = measure_and_export(sniper_obj, "HeavySniper", sniper_muz)

    metrics_path = os.path.join(OUT_DIR, "heavy_sniper_metrics.json")
    with open(metrics_path, "w", encoding="utf-8") as fh:
        json.dump({"HeavySniper": info}, fh, indent=2)

    render_sniper_contact_sheet(sniper_obj)
    print("HEAVY_SNIPER_DONE |", info["glbFile"])


if __name__ == "__main__":
    main()
