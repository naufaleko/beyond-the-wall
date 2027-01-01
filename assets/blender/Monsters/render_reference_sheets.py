"""Render four-view reference sheets of the current monster models for image-to-image prompts.

Run: blender -b --factory-startup -P render_reference_sheets.py -- <Species> [...]
"""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parent
OUT = ROOT / "preview" / "nano_banana_refs"
GAP = 0.12


def groups(names):
    front = [n for n in names if n.startswith("FL_")]
    hind = [n for n in names if n.startswith("RL_") or (n.startswith("Comp_Left") and n.endswith("Tendon"))]
    right_hind = [n for n in names if n.startswith("RR_") or (n.startswith("Comp_Right") and n.endswith("Tendon"))]
    comps = [n for n in names if n.startswith("Comp_") and n not in hind and n not in right_hind]
    weak = [n for n in comps if any(k in n for k in ("Core", "Sac"))]
    return {
        "00_full": list(names),
        "01_head": ["Head", "OpticVisor"],
        "02_torso": ["UpperTorso", "LowerTorso"],
        "03_front_limb": front,
        "04_hind_leg": hind,
        "05_tail": ["Tail"],
        "06_armor": [n for n in comps if n not in weak],
        "07_weakpoints": weak,
    }


def points(obs, matrix):
    return [matrix @ ob.matrix_world @ v.co for ob in obs for v in ob.data.vertices]


def render_sheet(scene, obs, flip, path):
    base = points(obs, Matrix())
    center = sum(base, Vector()) / len(base)
    yaws = (0.0, -90.0, 180.0, -38.0)
    views, x = [], 0.0
    size = max((max(p[i] for p in base) - min(p[i] for p in base)) for i in range(3))
    for i, yaw in enumerate(yaws):
        # The camera looks along +Y, so a model facing +Y is turned half a circle first.
        m = Matrix.Rotation(math.radians(yaw + flip), 4, "Z") @ Matrix.Translation(-center)
        if i == 3:
            m = Matrix.Rotation(math.radians(16), 4, "X") @ m
        pts = points(obs, m)
        lo, hi = min(p.x for p in pts), max(p.x for p in pts)
        shift = Vector((x - lo, 0, -min(p.z for p in pts)))
        views.append(Matrix.Translation(shift) @ m)
        x += hi - lo + GAP * size
    width = x - GAP * size
    height = max(max(p.z for p in points(obs, m)) for m in views)
    copies = []
    for m in views:
        for ob in obs:
            c = ob.copy()
            c.parent = None
            c.matrix_world = m @ ob.matrix_world
            scene.collection.objects.link(c)
            c.hide_render = False
            copies.append(c)
    cam = scene.camera
    frame_w, frame_h = width + 0.16 * size, height + 0.16 * size
    scene.render.resolution_x = 2400
    scene.render.resolution_y = max(700, min(1600, int(2400 * frame_h / frame_w)))
    aspect = scene.render.resolution_x / scene.render.resolution_y
    cam.data.ortho_scale = max(frame_w, frame_h * aspect)
    cam.location = (width / 2, -200, height / 2)
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
    for c in copies:
        bpy.data.objects.remove(c)


def run(species):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(ROOT / f"{species}.glb"))
    scene = bpy.context.scene
    obs = {o.name: o for o in scene.objects if o.type == "MESH"}
    bpy.context.view_layer.update()
    def mid(o):
        return sum((o.matrix_world @ Vector(c) for c in o.bound_box), Vector()) / 8
    flip = 180.0 if mid(obs["Head"]).y > mid(obs["LowerTorso"]).y else 0.0
    print("INFO", species, "flip", flip, "FL x", round(mid(obs["FL_UpperLeg"]).x, 2),
          "tris", sum(len(p.vertices) - 2 for o in obs.values() for p in o.data.polygons))
    for o in obs.values():
        o.hide_render = True
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    cam.data.type = "ORTHO"
    cam.data.clip_end = 500
    cam.rotation_euler = (math.radians(90), 0, 0)
    scene.collection.objects.link(cam)
    scene.camera = cam
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.render_aa = "8"
    sh = scene.display.shading
    sh.light, sh.color_type = "STUDIO", "TEXTURE"
    sh.show_cavity, sh.cavity_type = True, "BOTH"
    sh.show_specular_highlight = False
    sh.background_type, sh.background_color = "VIEWPORT", (0.108, 0.108, 0.108)
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.exposure = 1.0
    out = OUT / species
    out.mkdir(parents=True, exist_ok=True)
    for key, names in groups(obs).items():
        chosen = [obs[n] for n in names if n in obs]
        if chosen:
            render_sheet(scene, chosen, flip, out / f"{species}_{key}.png")


for name in sys.argv[sys.argv.index("--") + 1:]:
    run(name)
