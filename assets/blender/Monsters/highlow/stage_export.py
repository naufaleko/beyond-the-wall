"""Stage 4: join the light shapes into the 23 game parts, mirror, export GLB and blend files."""
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE)); sys.dont_write_bytecode = True
import hound  # noqa: E402

work, out = map(Path, sys.argv[sys.argv.index("--") + 1:][:2])
bpy.ops.wm.open_mainfile(filepath=str(work / "low.blend"))
sc = bpy.context.scene


def material(full):
    m = bpy.data.materials.new("StalkerHound_PBR"); m.use_nodes = True
    nt = m.node_tree; bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    def tex(name, data, res=None):
        im = bpy.data.images.load(str(out / f"StalkerHound_{name}{'_2K' if full else ''}.png"), check_existing=False)
        im.colorspace_settings.name = "Non-Color" if data else "sRGB"
        if res:
            im.scale(res, res)
        n = nt.nodes.new("ShaderNodeTexImage"); n.image = im
        return n.outputs[0]
    nt.links.new(tex("Albedo", False, None if full else 1024), bsdf.inputs["Base Color"])
    if not full:
        # The GLB stays small; the game assigns the other maps itself.
        bsdf.inputs["Metallic"].default_value, bsdf.inputs["Roughness"].default_value = 0, .6
        return m
    nt.links.new(tex("Roughness", True), bsdf.inputs["Roughness"]); nt.links.new(tex("Metalness", True), bsdf.inputs["Metallic"])
    nm = nt.nodes.new("ShaderNodeNormalMap"); nm.name = "NM"; nt.links.new(tex("Normal", True), nm.inputs["Color"]); nt.links.new(nm.outputs[0], bsdf.inputs["Normal"])
    nt.links.new(tex("Emissive", False), bsdf.inputs["Emission Color"]); bsdf.inputs["Emission Strength"].default_value = 1.6
    return m


parts = {}
for i, p in enumerate(hound.PIECES):
    ob = bpy.data.objects[f"{i:03d}"]
    limb = p["part"].startswith(("FL_", "RL_", "Comp_Left"))
    other = p["part"].replace("FL_", "FR_").replace("RL_", "RR_").replace("Comp_Left", "Comp_Right") if limb else p["part"]
    parts.setdefault(p["part"], []).append(ob)
    if p["mirror"]:
        c = ob.copy(); c.data = ob.data.copy(); sc.collection.objects.link(c)
        bm = bmesh.new(); bm.from_mesh(c.data)
        for v in bm.verts:
            v.co.x = -v.co.x
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
        bm.to_mesh(c.data); bm.free()
        parts.setdefault(other, []).append(c)
objs = []
for name, obs in sorted(parts.items()):
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    if len(obs) > 1:
        bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.name = o.data.name = name
    o.data.materials.clear(); objs.append(o)
light = material(False)
for o in objs:
    o.data.materials.append(light)
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=str(out / "StalkerHound_low.glb"), export_format="GLB", use_selection=True, export_apply=True, export_yup=True,
                          export_texcoords=True, export_normals=True, export_materials="EXPORT")
full = material(True)
for o in objs:
    o.data.materials[0] = full
bpy.data.materials.remove(light)
full.name = "StalkerHound_PBR"
bpy.ops.wm.save_as_mainfile(filepath=str(out / "StalkerHound_low.blend"), compress=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(out / "StalkerHound_low.glb"))
ms = [o for o in bpy.data.objects if o.type == "MESH"]
tri = 0
for o in ms:
    o.data.calc_loop_triangles(); tri += len(o.data.loop_triangles)
co = np.array([o.matrix_world @ v.co for o in ms for v in o.data.vertices])
print("S glb parts", len(ms), "tris", tri, "materials", {len(o.data.materials) for o in ms}, "bounds", co.min(0).round(3), co.max(0).round(3))
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(HERE.parent / "StalkerHound.glb"))
old = [o for o in bpy.data.objects if o.type == "MESH"]
print("S same part names", sorted(o.name for o in old) == sorted(parts), "old bounds", *(f(np.array([o.matrix_world @ v.co for o in old for v in o.data.vertices]), 0).round(3) for f in (np.min, np.max)))
