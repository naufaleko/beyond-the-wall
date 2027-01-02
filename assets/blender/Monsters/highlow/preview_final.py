"""Lit renders of the textured light model. Args: output folder of the model, png prefix."""
import sys
from pathlib import Path
import bpy
import numpy as np
from mathutils import Euler, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent)); sys.dont_write_bytecode = True
from species import NAME, cfg  # noqa: E402

out, png = sys.argv[sys.argv.index("--") + 1:][:2]
bpy.ops.wm.open_mainfile(filepath=f"{out}/{NAME}_low.blend")
sc = bpy.context.scene
sc.render.engine = "BLENDER_EEVEE"
sc.eevee.taa_render_samples = 32
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (.42, .45, .5, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .9
for rot, e, c in (((50, 0, 150), 3.2, (1, .95, .88)), ((60, 0, -60), 1.5, (.8, .88, 1)), ((40, 0, 40), 1.4, (1, 1, 1))):
    l = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN")); l.data.energy, l.data.color, l.data.angle = e, c, .1
    l.rotation_euler = [np.radians(a) for a in rot]; sc.collection.objects.link(l)
sc.view_settings.view_transform = "Standard"
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.type, cam.data.clip_end = "ORTHO", 500
sc.render.resolution_x, sc.render.resolution_y = 1500, 900
nm = bpy.data.materials[f"{NAME}_PBR"].node_tree.nodes["NM"]
V = dict(side=((90, 0, -90), 9.9, (0, -.2, -.7)), q=((74, 0, 142), 8.8, (0, -.2, -.8)), rear=((70, 0, -35), 8.8, (0, -.4, -.7)), head=((80, 0, -125), 3.6, (0, cfg("HEAD_Y", 3.2), .15 if cfg("HEAD_Y", 0) else .3)),
         leg=((82, 0, -115), 3.6, (-1.1, -1.3, -1.2)), front=((90, 0, 180), 6.2, (0, 0, -.6)))
for name, (rot, size, mid) in V.items():
    e = Euler([np.radians(a) for a in rot]); cam.rotation_euler = e
    cam.location = Vector(mid) + e.to_matrix() @ Vector((0, 0, 60)); cam.data.ortho_scale = size
    for k in ((1, 0) if name in ("q", "head") else (1,)):
        nm.inputs["Strength"].default_value = k
        sc.render.filepath = f"{png}_{name}{'' if k else '_flat'}.png"; bpy.ops.render.render(write_still=True)
