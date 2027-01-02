"""Quick colour-by-material look at the detailed and light shapes. Args: work folder, lo|hi, output png, optional blend file to save."""
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Euler

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE)); sys.dont_write_bytecode = True
from species import NAME, cfg, model as hound  # noqa: E402

args = sys.argv[sys.argv.index("--") + 1:]
work, kind, png = args[:3]
COL = dict(muscle=(.42, .05, .04), dark=(.07, .08, .10), grey=(.22, .24, .27), plate2=(.13, .15, .19), black=(.015, .015, .02), bone=(.75, .66, .48),
           bonegrey=(.45, .42, .36), flesh=(.55, .2, .17), cable=(.03, .03, .035), chrome=(.6, .62, .66), cyan=(.02, .75, .85), lampY=(1, .6, .02),
           servoC=(.02, .55, .65), servoY=(.85, .5, .03), sac=(.75, .62, .03), tendon=(.72, .55, .1)) | cfg("CLAY", {})
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
d = np.load(Path(work) / "stage1.npz")
obs = []
for i, p in enumerate(hound.PIECES):
    if kind == "hi":
        v, t = d[f"{i}_co"], d[f"{i}_tri"]
    else:
        v, t = d[f"{i}_ltri_co"].reshape(-1, 3), np.arange(len(d[f"{i}_ltri_co"]) * 3).reshape(-1, 3)
    me = bpy.data.meshes.new("m")
    me.vertices.add(len(v)); me.vertices.foreach_set("co", v.astype("f4").ravel())
    me.loops.add(t.size); me.loops.foreach_set("vertex_index", t.astype("i4").ravel())
    me.polygons.add(len(t)); me.polygons.foreach_set("loop_start", np.arange(0, t.size, 3, dtype="i4"))
    me.update(calc_edges=True)
    if kind == "hi":
        me.polygons.foreach_set("use_smooth", np.ones(len(t), bool))
    for s in ((1, -1) if p["mirror"] else (1,)):
        o = bpy.data.objects.new("o", me); o.scale.x = s; o.color = (*COL[p["mat"]], 1); sc.collection.objects.link(o); obs.append(o)
sh = sc.display.shading
sc.render.engine = "BLENDER_WORKBENCH"
sh.light, sh.studio_light, sh.color_type, sh.show_cavity = "STUDIO", "Default", "OBJECT", True
sh.cavity_type = "BOTH"
sc.view_settings.view_transform = "Standard"
sc.world = bpy.data.worlds.new("w"); sc.world.color = (.3, .3, .3)
if len(args) > 3:
    for o, (i, s) in zip(obs, [(i, s) for i, p in enumerate(hound.PIECES) for s in ((1, -1) if p["mirror"] else (1,))]):
        o.name = f"{hound.PIECES[i]['part']}_{hound.PIECES[i]['name']}{'_mirror' if s < 0 else ''}"
    bpy.ops.wm.save_as_mainfile(filepath=args[3], compress=True)
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.type, cam.data.clip_end = "ORTHO", 500
sc.render.resolution_x, sc.render.resolution_y = 1500, 900
from mathutils import Vector
for name, rot, size, mid in (("side", (90, 0, -90), 9.9, (0, -.2, -.7)), ("q", (74, 0, 142), 8.6, (0, -.2, -.6)), ("front", (90, 0, 180), 6.2, (0, 0, -.6)), ("rear", (70, 0, -35), 8.6, (0, -.4, -.6)),
                             ("head", (80, 0, -125), 3.6, (0, 3.2, .3))):
    e = Euler([np.radians(a) for a in rot]); cam.rotation_euler = e
    cam.location = Vector(mid) + e.to_matrix() @ Vector((0, 0, 60)); cam.data.ortho_scale = size
    sc.render.filepath = png.replace(".png", f"_{name}.png"); bpy.ops.render.render(write_still=True)
