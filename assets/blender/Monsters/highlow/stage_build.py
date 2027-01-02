"""Stage 1: build both versions of every shape, unwrap the light one, save arrays for texturing."""
import math
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.dont_write_bytecode = True
from species import NAME, cfg, model as hound  # noqa: E402

WORK = Path(sys.argv[sys.argv.index("--") + 1])
WORK.mkdir(parents=True, exist_ok=True)


def mesh_object(name, v, f, cut, soft):
    me = bpy.data.meshes.new(name)
    me.from_pydata((v * (-1, 1, 1)).tolist(), [], f)
    bm = bmesh.new(); bm.from_mesh(me)
    for e in bm.edges:
        # One lengthwise cut lets a tube unroll into a single strip.
        e.seam = bool(cut[e.verts[0].index] and cut[e.verts[1].index])
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.002)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for face in bm.faces:
        face.smooth = True
    for e in bm.edges:
        angle = math.degrees(e.calc_face_angle(0)) if len(e.link_faces) == 2 else 0
        e.smooth = angle < (75 if soft else 38)
        e.seam = e.seam or angle > 75
    bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def detailed(ob, soft):
    """High version: rounded corners, then cut into small triangles that the sheet detail can push around."""
    bm = bmesh.new()
    if soft == "round":
        # Flesh: Catmull-Clark takes the facets of the light mesh out of the normal map.
        crease = ob.data.attributes.new("crease_edge", "FLOAT", "EDGE")
        bm.from_mesh(ob.data)
        lay = bm.edges.layers.float["crease_edge"]
        for e in bm.edges:
            e[lay] = .9 if len(e.link_faces) == 2 and e.calc_face_angle(0) > math.radians(72) else 0
        bm.to_mesh(ob.data); bm.clear()
        m = ob.modifiers.new("s", "SUBSURF"); m.levels = m.render_levels = 3
        bm.from_mesh(bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get())))
        ob.modifiers.remove(m); ob.data.attributes.remove(ob.data.attributes["crease_edge"])
    else:
        bm.from_mesh(ob.data)
    size = np.ptp(np.array([v.co for v in bm.verts]), axis=0)
    w = min(.03 if soft else .008, .16 * float(np.median(size)))
    edges = [] if soft == "round" else [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > math.radians(cfg("BEVEL_FROM", 12))]
    if edges:
        bmesh.ops.bevel(bm, geom=edges, offset=w, offset_type="OFFSET", segments=3 if soft else 2, profile=.5, affect="EDGES", clamp_overlap=True)
    for _ in range(9):
        bmesh.ops.triangulate(bm, faces=bm.faces)
        long = [e for e in bm.edges if e.calc_length() > FINE]
        if not long:
            break
        bmesh.ops.subdivide_edges(bm, edges=long, cuts=1)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.normal_update()
    bm.verts.index_update()
    nor = np.array([v.normal for v in bm.verts], "f4")
    if cfg("ROUND", False):
        # Halves meet at x = 0: a normal that leans sideways there would show as a seam.
        mid = np.array([v.is_boundary and abs(v.co.x) < 2e-3 for v in bm.verts])
        nor[mid, 0] = 0; nor[mid] /= np.maximum(np.linalg.norm(nor[mid], axis=1, keepdims=True), 1e-6)
    out = (np.array([v.co for v in bm.verts], "f4"), nor, np.array([[v.index for v in f.verts] for f in bm.faces]))
    bm.free()
    return out


FINE = .026
bpy.ops.wm.read_factory_settings(use_empty=True)
out, lows = {}, []
for i, p in enumerate(hound.PIECES):
    ob = mesh_object(f"{i:03d}", *p["lo"], p["soft"])
    lows.append(ob)
    src, kind = ob, "round" if p["soft"] and cfg("ROUND", False) else p["soft"]
    if p.get("hi") is not None:
        src, kind = mesh_object("hi", *p["hi"], False), False
    out[f"{i}_co"], out[f"{i}_no"], out[f"{i}_tri"] = detailed(src, kind)
    if src is not ob:
        bpy.data.objects.remove(src)


def drop_hidden(objs, mirrored):
    """Delete light faces that cannot be seen from any side, looking only at their own part."""
    vs, fs, n = [], [], 0
    for o, m in zip(objs, mirrored):
        # Bent quads must be split the same way here and in the test below.
        bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.triangulate(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free()
        for sx in ((1, -1) if m else (1,)):
            base = [(v.co.x * sx, v.co.y, v.co.z) for v in o.data.vertices]
            vs += base
            fs += [[i + n for i in f.vertices] for f in o.data.polygons]
            n += len(base)
    tree = BVHTree.FromPolygons(vs, fs)
    k = np.arange(96) + .5
    phi, zz = k * 2.399963, 1 - 2 * k / 96
    dirs = [Vector((np.cos(a) * np.sqrt(1 - z * z), np.sin(a) * np.sqrt(1 - z * z), z)) for a, z in zip(phi, zz)]
    gone = 0
    for o in objs:
        bm = bmesh.new(); bm.from_mesh(o.data)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        dead = []
        for f in bm.faces:
            a, b, c = (v.co for v in f.verts)
            seen = False
            for w in ((1/3, 1/3, 1/3), (.9, .05, .05), (.05, .9, .05), (.05, .05, .9), (.48, .48, .04), (.48, .04, .48), (.04, .48, .48)):
                p = a * w[0] + b * w[1] + c * w[2] + f.normal * 2e-3
                if any(d.dot(f.normal) > .03 and tree.ray_cast(p, d)[0] is None for d in dirs):
                    seen = True; break
            if not seen:
                dead.append(f)
        gone += len(dead)
        bmesh.ops.delete(bm, geom=dead, context="FACES")
        bm.to_mesh(o.data); bm.free()
    return gone


groups = {}
for o, p in zip(lows, hound.PIECES):
    groups.setdefault(p["part"], []).append((o, p["mirror"] and not p["part"].startswith(("FL_", "RL_", "Comp_Left"))))
print("S hidden faces removed", sum(drop_hidden(*zip(*g)) for g in groups.values()))

bpy.ops.object.select_all(action="DESELECT")
for o in lows:
    o.data.uv_layers.new(name="UVMap")
    o.select_set(True)
bpy.context.view_layer.objects.active = lows[0]
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.unwrap(method="ANGLE_BASED", margin=0.0)
bpy.ops.uv.select_all(action="SELECT")
bpy.ops.uv.average_islands_scale()
bpy.ops.object.mode_set(mode="OBJECT")


def island_budget():
    """Surfaces buried inside the whole animal get less texture space, the face gets more."""
    vs, fs, n = [], [], 0
    for o, p in zip(lows, hound.PIECES):
        for sx in ((1, -1) if p["mirror"] else (1,)):
            vs += [(v.co.x * sx, v.co.y, v.co.z) for v in o.data.vertices]
            fs += [[i + n for i in f.vertices] for f in o.data.polygons]
            n += len(o.data.vertices)
    tree = BVHTree.FromPolygons(vs, fs)
    k = np.arange(64) + .5
    dirs = [Vector((np.cos(a) * np.sqrt(1 - z * z), np.sin(a) * np.sqrt(1 - z * z), z)) for a, z in zip(k * 2.399963, 1 - k / 32)]
    for o, p in zip(lows, hound.PIECES):
        bm = bmesh.new(); bm.from_mesh(o.data); bm.faces.ensure_lookup_table()
        lay, todo = bm.loops.layers.uv.active, set(bm.faces)
        while todo:
            stack, isle = [todo.pop()], []
            while stack:
                f = stack.pop(); isle.append(f)
                for e in f.edges:
                    for g in e.link_faces:
                        if g in todo and not e.seam:
                            todo.discard(g); stack.append(g)
            seen = area = 0
            for f in isle:
                c, front = f.calc_center_median() + f.normal * 3e-3, [d for d in dirs if d.dot(f.normal) > .1]
                # Views from below count a third: players rarely see them.
                w = [1 if d.z > -.35 else .33 for d in front]
                seen += f.calc_area() * sum(q for d, q in zip(front, w) if tree.ray_cast(c, d)[0] is None) / max(len(front), 1); area += f.calc_area()
            k2 = np.clip(.26 + 1.7 * seen / max(area, 1e-9), .55 if p["part"] == "Tail" else .28, 1.0) * (1.25 if p["part"] in ("Head", "OpticVisor") and not cfg("density", None) else 1)
            k2 *= cfg("density", None)(p) if cfg("density", None) else (2.7 if p["name"] in ("knee", "elbow", "ankle", "jaw_servo") else 1.9) if p["mat"].startswith("servo") else 1.25 if p["mat"] in ("cyan", "lampY", "cable") or p["name"] in ("metatarsal", "dew_arm", "dew_joint", "side_lamp_frame") else 1
            for f in isle:
                for l in f.loops:
                    l[lay].uv *= k2
        bm.to_mesh(o.data); bm.free()


island_budget()
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.select_all(action="SELECT")
bpy.ops.uv.pack_islands(margin=0.0015, rotate=True, scale=True, shape_method="CONCAVE")
bpy.ops.object.mode_set(mode="OBJECT")
tris = {}
for i, (o, p) in enumerate(zip(lows, hound.PIECES)):
    me = o.data
    me.calc_loop_triangles()
    if not len(me.polygons):
        raise SystemExit(f"S Error: {p['part']}/{p['name']} is completely hidden")
    me.calc_tangents(uvmap="UVMap")
    tg = np.empty(len(me.loops) * 3); me.loops.foreach_get("tangent", tg)
    sg = np.empty(len(me.loops)); me.loops.foreach_get("bitangent_sign", sg)
    lt = np.empty(len(me.loop_triangles) * 3, int); me.loop_triangles.foreach_get("loops", lt)
    uv = np.empty(len(me.loops) * 2); me.uv_layers[0].data.foreach_get("uv", uv)
    li = np.empty(len(me.loops), int); me.loops.foreach_get("vertex_index", li)
    co = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", co)
    cn = np.empty(len(me.loops) * 3); me.corner_normals.foreach_get("vector", cn)
    out[f"{i}_ltri_co"] = co.reshape(-1, 3)[li[lt]].reshape(-1, 3, 3)
    out[f"{i}_ltri_uv"] = uv.reshape(-1, 2)[lt].reshape(-1, 3, 2)
    out[f"{i}_ltri_no"] = cn.reshape(-1, 3)[lt].reshape(-1, 3, 3)
    out[f"{i}_ltri_tan"] = tg.reshape(-1, 3)[lt].reshape(-1, 3, 3)
    out[f"{i}_ltri_sgn"] = sg[lt].reshape(-1, 3)
    tris[p["part"]] = tris.get(p["part"], 0) + len(me.loop_triangles) * (2 if p["mirror"] else 1)
bpy.ops.wm.save_as_mainfile(filepath=str(WORK / "low.blend"))
np.savez(WORK / "stage1.npz", **out)
area = sum(np.abs(np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])).sum() / 2 for t in (out[f"{i}_ltri_uv"] for i in range(len(lows))))
st = []
for i in range(len(lows)):
    u, c = out[f"{i}_ltri_uv"], out[f"{i}_ltri_co"]
    au = np.abs(np.cross(u[:, 1] - u[:, 0], u[:, 2] - u[:, 0])); ac = np.linalg.norm(np.cross(c[:, 1] - c[:, 0], c[:, 2] - c[:, 0]), axis=1)
    st.append(np.sqrt(au.sum() / ac.sum()) * 1024)
print("S texels per stud at 1024: min/median/max", np.round(np.percentile(st, (0, 50, 100)), 1))
print("S uv used", round(float(area), 3))
print("S tris", {k: (v // 2 if k[:3] in ("FL_", "RL_") or k.startswith("Comp_Left") else v) for k, v in tris.items()}, "total", sum(tris.values()))
print("S hi tris left side", sum(len(out[f"{i}_tri"]) for i in range(len(lows))), "pieces", len(lows))
for part in sorted(tris):
    c = np.vstack([out[f"{i}_co"] for i, p in enumerate(hound.PIECES) if p["part"] == part])
    print("S", part, np.round(c.min(0), 3), np.round(c.max(0), 3))
