"""Render the light model in the same layout as the sheets. Args: work folder, model folder, flat|lit|clay [sheet keys]."""
import json
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent)); sys.dont_write_bytecode = True
from species import NAME, cfg  # noqa: E402

work, out, mode, *keys = sys.argv[sys.argv.index("--") + 1:]
lay = json.loads((Path(work) / "layout.json").read_text())
bpy.ops.wm.open_mainfile(filepath=f"{out}/{NAME}_low.blend")
sc = bpy.context.scene
obs = {o.name: o for o in sc.objects if o.type == "MESH"}
for o in obs.values():
    o.hide_render = True
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.type, cam.data.clip_end, cam.rotation_euler = "ORTHO", 500, (np.pi / 2, 0, 0)
sc.view_settings.view_transform = "Standard"
if mode == "lit":
    sc.render.engine = "BLENDER_EEVEE"; sc.eevee.taa_render_samples = 24
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (.21, .21, .21, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 1
    for rot, e in (((45, 0, -25), 2.6), ((60, 0, 60), 1.2)):
        l = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN")); l.data.energy = e; l.rotation_euler = [np.radians(a) for a in rot]; sc.collection.objects.link(l)
else:
    sc.render.engine = "BLENDER_WORKBENCH"; sh = sc.display.shading
    sh.light, sh.color_type = ("FLAT", "TEXTURE") if mode == "flat" else ("STUDIO", "SINGLE")
    sh.background_type, sh.background_color = "VIEWPORT", (.216, .216, .216)
    for m in bpy.data.materials:
        for n in m.node_tree.nodes:
            if n.type == "TEX_IMAGE" and "Albedo" in n.image.filepath:
                m.node_tree.nodes.active = n
for key, L in lay.items():
    if keys and key[:2] not in keys:
        continue
    made = []
    for v in L["views"]:
        M = Matrix([[*r, t] for r, t in zip(v["R"], v["t"])] + [[0, 0, 0, 1]])
        for n in L["parts"]:
            c = obs[n].copy(); c.hide_render = False; c.matrix_world = M; sc.collection.objects.link(c); made.append(c)
    rx, ry = L["res"]
    sc.render.resolution_x, sc.render.resolution_y = rx, ry
    cam.data.ortho_scale = rx / L["k"]
    cam.location = ((rx / 2 - L["off"][0]) / L["k"], -200, (L["off"][1] - ry / 2) / L["k"])
    sc.render.filepath = f"{work}/s_{mode}_{key}.png"; bpy.ops.render.render(write_still=True)
    for c in made:
        bpy.data.objects.remove(c)
