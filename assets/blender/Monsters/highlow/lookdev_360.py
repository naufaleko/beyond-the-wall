"""Turntable for look development. Args: model folder, frame folder, first frame, last frame (0..359).

0-143 textured 360, 144-215 lights travel around the still model, 216-359 clay 360 that shows the normal map alone.
"""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent)); sys.dont_write_bytecode = True
from species import NAME, cfg  # noqa: E402

out, frames, first, last = sys.argv[sys.argv.index("--") + 1:][:4]
bpy.ops.wm.open_mainfile(filepath=f"{out}/{NAME}_low.blend")
sc = bpy.context.scene
obs = [o for o in sc.objects if o.type == "MESH"]
table = bpy.data.objects.new("table", None); rig = bpy.data.objects.new("lights", None)
for e in (table, rig):
    sc.collection.objects.link(e)
for o in obs:
    o.parent = table
GROUND = -2.571


def mat(name, color, rough, metal=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*color, 1); b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    return m


bpy.ops.mesh.primitive_plane_add(size=200, location=(0, 0, GROUND)); bpy.context.object.data.materials.append(mat("floor", (.10, .104, .112), .85))
bpy.ops.mesh.primitive_plane_add(size=160, location=(0, -45, 0), rotation=(math.pi / 2, 0, 0)); bpy.context.object.data.materials.append(bpy.data.materials["floor"])
for x, name, c, r, me in ((-1, "ball_grey", (.18, .18, .18), .6, 0), (0, "ball_chrome", (.9, .9, .9), .05, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=24, radius=.34, location=(0, 0, 0))
    b = bpy.context.object; b.data.materials.append(mat(name, c, r, me)); bpy.ops.object.shade_smooth()
    b.location = (4.35 + x * .85, 4.2 + x * .0, GROUND + .34)


def area(loc, size, power, color):
    l = bpy.data.objects.new("l", bpy.data.lights.new("l", "AREA")); l.data.size, l.data.energy, l.data.color = size, power, color
    l.location = loc; l.rotation_euler = (Vector((0, 0, -.6)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    l.parent = rig; sc.collection.objects.link(l)


area((7, 9, 8), 5, 1500, (1, .96, .9)); area((-10, 6, 3.5), 7, 600, (.78, .87, 1)); area((-3, -10, 7), 4, 1300, (.86, .92, 1)); area((9, -6, 4), 4, 500, (1, .9, .8))
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs[0].default_value, bg.inputs[1].default_value = (.13, .135, .15, 1), 1
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.lens, cam.data.clip_end = 60, 500; cam.location = (0, 19.5, 2.9)
cam.rotation_euler = (Vector((0, 0, -.72)) - cam.location).to_track_quat("-Z", "Y").to_euler()
sc.render.engine = "BLENDER_EEVEE"; sc.eevee.taa_render_samples = 24
sc.render.resolution_x, sc.render.resolution_y = 1600, 900
sc.view_settings.view_transform = "Standard"; sc.view_settings.exposure = -.1
full = obs[0].data.materials[0]
clay = full.copy(); nt = clay.node_tree; bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
for key in ("Base Color", "Roughness", "Metallic", "Emission Color"):
    for l in list(bsdf.inputs[key].links):
        nt.links.remove(l)
bsdf.inputs["Base Color"].default_value = (.26, .26, .26, 1); bsdf.inputs["Roughness"].default_value = .55; bsdf.inputs["Metallic"].default_value = 0; bsdf.inputs["Emission Strength"].default_value = 0
START = math.radians(-38)
for f in range(int(first), int(last) + 1):
    path = Path(frames) / f"{f:04d}.png"
    if path.exists():
        continue
    step = f % 144 if f < 144 else (f - 216 if f >= 216 else 0)
    table.rotation_euler.z = START + step / 144 * 2 * math.pi
    rig.rotation_euler.z = (f - 144) / 72 * 2 * math.pi if 144 <= f < 216 else 0
    for o in obs:
        o.data.materials[0] = clay if f >= 216 else full
    sc.render.filepath = str(path); bpy.ops.render.render(write_still=True)
