"""The R15 avatar of Mr_MirAcle72 as a Blender rig, a stand-in for prompt-to-animation's make_person.py.

    blender -b --factory-startup -P make_person.py -- person.blend [options]

    --studs            1 unit = 1 stud. Without it the body is 1.8 units tall
    --no-jacket  --no-pants  --no-shoes  --no-hair      leave that layer out
    --obj PATH         Studio export that holds 4_Body_FullOutfit (default: export/avatar_full.obj beside this file)
    --preview PATH     also render front, 3/4 and side views into one PNG

The 15 body parts are separate objects, each parented to its own bone. Faces Studio hides under clothes are masked here too, and come back
when that layer is hidden with its viewport or render icon. It faces -Y with +Z up; every bone has the local axes of a Roblox CFrame, as in
R15CombatRig, so clips from that rig play on this one."""
import json
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

HERE = os.path.dirname(os.path.abspath(__file__))
HEIGHT_M = 1.8
# Where the floor under each exported model sits in the place file.
ORIGIN_FULL = np.array([0.2132854, 92.0, 2780.8171387])
ORIGIN_JACKET_ONLY = np.array([0.2132854, 92.0, 2787.8171387])
HEAD_GROUP = "4bodyfulloutfit3"
LAYERS = {
    "jacket": {"Jacket": "Handle5"},
    "pants": {"Pants": "Handle1"},
    "shoes": {"RightShoe": "Handle3", "LeftShoe": "Handle4"},
    "hair": {"Hair": "Handle2"},
}
# Both sneakers share one texture set in the export.
TEXTURES = {"Head": HEAD_GROUP, "Jacket": "Handle5", "Pants": "Handle1", "RightShoe": "Handle3", "LeftShoe": "Handle3", "Hair": "Handle2"}
# Heights above the bare soles, in studs.
SHOE_TOP = 0.6
CROTCH = 2.5


def parse_args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    flags = {"studs"} | {"no-" + k for k in LAYERS}
    opts, words, i = {}, [], 0
    while i < len(argv):
        key = argv[i][2:]
        if not argv[i].startswith("--"):
            words.append(argv[i])
        elif key in flags:
            opts[key] = True
        elif key in ("obj", "preview") and i + 1 < len(argv):
            opts[key] = argv[i + 1]
            i += 1
        else:
            raise SystemExit(f"Unknown option or missing value: {argv[i]}")
        i += 1
    return opts, words


def to_blender(p):
    """Roblox (right, up, back) to Blender (left, back, up): a half turn, not a mirror."""
    p = np.asarray(p, float)
    return np.stack([-p[..., 0], p[..., 2], p[..., 1]], -1)


def smoothstep(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def read_obj(path):
    """{group: (corner positions, uvs, normals)}, each (faces, 3, n)."""
    v, vt, vn, groups, name = [], [], [], {}, None
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            w = line.split()
            if not w:
                continue
            if w[0] == "v":
                v.append([float(x) for x in w[1:4]])
            elif w[0] == "vt":
                vt.append([float(x) for x in w[1:3]])
            elif w[0] == "vn":
                vn.append([float(x) for x in w[1:4]])
            elif w[0] == "g":
                name = w[1]
                groups[name] = []
            elif w[0] == "f":
                groups[name].append([[int(i) - 1 for i in c.split("/")] for c in w[1:4]])
    v, vt, vn = np.array(v), np.array(vt), np.array(vn)
    out = {}
    for k, f in groups.items():
        if f:
            f = np.array(f)
            out[k] = (v[f[..., 0]], vt[f[..., 1]], vn[f[..., 2]])
    return out


def mesh_from_corners(name, corners, uv, normals, weld):
    """Studio splits every vertex at UV seams; welding gives skinning one connected surface."""
    flat = corners.reshape(-1, 3)
    if weld:
        _, first, index = np.unique(np.round(flat, 3), axis=0, return_index=True, return_inverse=True)
        verts, faces = flat[first], index.reshape(-1, 3)
        ok = (faces[:, 0] != faces[:, 1]) & (faces[:, 1] != faces[:, 2]) & (faces[:, 0] != faces[:, 2])
        faces, uv, normals = faces[ok], uv[ok], normals[ok]
    else:
        verts, faces = flat, np.arange(len(flat)).reshape(-1, 3)
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts.tolist(), [], faces.tolist())
    me.uv_layers.new(name="UVMap").data.foreach_set("uv", uv.reshape(-1).astype(np.float32))
    me.polygons.foreach_set("use_smooth", [True] * len(faces))
    n = normals.reshape(-1, 3)
    n = n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    # The export rounds depth to 0.01 stud, so its own normals shade better than ones from the rounded surface.
    me.normals_split_custom_set(n.tolist())
    me.update()
    return me


def srgb_to_linear(hex_color):
    c = [int(hex_color[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4 for x in c) + (1.0,)


def plain_material(name, color, roughness):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.diffuse_color = color
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Roughness"].default_value = roughness
    return mat, bsdf


def textured_material(name, folder, prefix, base, one_sided=False):
    mat, bsdf = plain_material(name, base, .7)
    nt = mat.node_tree

    def image(kind, data):
        path = os.path.join(folder, f"{prefix}_{kind}.png")
        if not os.path.exists(path):
            return None
        node = nt.nodes.new("ShaderNodeTexImage")
        node.image = bpy.data.images.load(path, check_existing=True)
        node.image.colorspace_settings.name = "Non-Color" if data else "sRGB"
        node.image.pack()
        return node

    color = image("diff", False)
    if color is None:
        raise SystemExit(f"Texture missing: {prefix}_diff.png must sit beside the .obj")
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.inputs[6].default_value = base
    nt.links.new(color.outputs["Alpha"], mix.inputs[0])
    nt.links.new(color.outputs["Color"], mix.inputs[7])
    nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
    packed = image("spec", True)
    if packed:
        split = nt.nodes.new("ShaderNodeSeparateColor")
        nt.links.new(packed.outputs["Color"], split.inputs[0])
        nt.links.new(split.outputs["Red"], bsdf.inputs["Metallic"])
        nt.links.new(split.outputs["Green"], bsdf.inputs["Roughness"])
    bump = image("nmap", True)
    if bump:
        normal = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(bump.outputs["Color"], normal.inputs["Color"])
        nt.links.new(normal.outputs["Normal"], bsdf.inputs["Normal"])
    if one_sided:
        side, clear, pick = (nt.nodes.new(k) for k in ("ShaderNodeNewGeometry", "ShaderNodeBsdfTransparent", "ShaderNodeMixShader"))
        nt.links.new(side.outputs["Backfacing"], pick.inputs[0])
        nt.links.new(bsdf.outputs[0], pick.inputs[1])
        nt.links.new(clear.outputs[0], pick.inputs[2])
        nt.links.new(pick.outputs[0], next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL").inputs["Surface"])
    return mat


def build_armature(joints, lift, scale):
    data = bpy.data.armatures.new("Person")
    arm = bpy.data.objects.new("Person", data)
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for j in joints:
        e = data.edit_bones.new(j["name"])
        e.head = Vector(((to_blender(j["pos"]) + [0, 0, lift]) * scale).tolist())
        e.tail = e.head + Vector((0, 0, .3 * scale))
        # Half a turn makes the local axes right, up, back while the body faces -Y.
        e.roll = math.pi
        if j.get("parent"):
            e.parent = data.edit_bones[j["parent"]]
    bpy.ops.object.mode_set(mode="OBJECT")
    for b in arm.pose.bones:
        b.rotation_mode = "QUATERNION"
    data.display_type = "STICK"
    arm.show_in_front = True
    return arm


def parent_to_bone(ob, arm, bone):
    b = arm.data.bones[bone]
    ob.parent, ob.parent_type, ob.parent_bone = arm, "BONE", bone
    ob.matrix_parent_inverse = (b.matrix_local @ Matrix.Translation((0, b.length, 0))).inverted()


def add_object(name, me, col, mat, lift, scale):
    me.transform(Matrix.Scale(scale, 4) @ Matrix.Translation((0, 0, lift)))
    me.materials.append(mat)
    ob = bpy.data.objects.new(name, me)
    col.objects.link(ob)
    return ob


class Skinner:
    """Weights for clothes, worked out in studs. Jacket and jeans share the same waist and hip falloff, so they bend together where they overlap."""

    def __init__(self, parts, joints):
        self.j = {x["name"]: to_blender(x["pos"]) for x in joints}
        self.trees = {}
        for region, names in {"torso": ["UpperTorso", "LowerTorso"], "armL": ["LeftUpperArm", "LeftLowerArm", "LeftHand"], "armR": ["RightUpperArm", "RightLowerArm", "RightHand"]}.items():
            v, f = [], []
            for n in names:
                f += [tuple(i + len(v) for i in q) for q in parts[n]["faces"]]
                v += [tuple(p) for p in to_blender(parts[n]["verts"])]
            self.trees[region] = BVHTree.FromPolygons(v, f)

    def regions(self, me, names, rounds):
        """Which limb a piece of cloth wraps: the first body surface straight behind it. The nearest one would give the inner sleeve to the torso."""
        P = np.array([v.co for v in me.vertices])
        W = np.zeros((len(P), len(names)))
        for v in me.vertices:
            n = v.normal
            hits = []
            for k, name in enumerate(names):
                h = self.trees[name].ray_cast(v.co + n * .03, -n, .5)
                if h[0] is not None:
                    hits.append((h[3], k))
            if not hits:
                hits = [(self.trees[name].find_nearest(v.co)[3], k) for k, name in enumerate(names)]
            W[v.index, min(hits)[1]] = 1
        E = np.array([e.vertices for e in me.edges])
        count = np.maximum(np.bincount(E.ravel(), minlength=len(P)), 1)[:, None]
        for _ in range(rounds):
            S = np.zeros_like(W)
            np.add.at(S, E[:, 0], W[E[:, 1]])
            np.add.at(S, E[:, 1], W[E[:, 0]])
            W = .4 * W + .6 * S / count
        return P, W / W.sum(1, keepdims=True)

    def bend(self, P, a, b, c, width):
        """0 above joint b, 1 below it, across the plane that halves the angle a-b-c."""
        a, b, c = (self.j[x] for x in (a, b, c))
        u, l = (b - a) / np.linalg.norm(b - a), (c - b) / np.linalg.norm(c - b)
        n = (u + l) / np.linalg.norm(u + l)
        return smoothstep((P - b) @ n, -width, width)

    def trunk(self, P, left):
        waist, hip = self.j["UpperTorso"][2], self.j["LeftUpperLeg"][2]
        upper = smoothstep(P[:, 2], waist - .3, waist + .35)
        leg = 1 - smoothstep(P[:, 2], hip - .6, hip + .15)
        return {"UpperTorso": upper, "LowerTorso": (1 - upper) * (1 - leg), "LeftUpperLeg": (1 - upper) * leg * left, "RightUpperLeg": (1 - upper) * leg * (1 - left)}

    def jacket(self, me):
        P, W = self.regions(me, ["torso", "armL", "armR"], 10)
        out = {k: w * W[:, 0] for k, w in self.trunk(P, smoothstep(P[:, 0], -.25, .25)).items()}
        for k, side in ((1, "Left"), (2, "Right")):
            low = self.bend(P, side + "UpperArm", side + "LowerArm", side + "Hand", .3)
            out[side + "UpperArm"], out[side + "LowerArm"] = W[:, k] * (1 - low), W[:, k] * low
        return out

    def pants(self, me):
        P = np.array([v.co for v in me.vertices])
        # Below the crotch the legs are two loose tubes whose hems touch, so only the mesh itself tells them apart.
        root = list(range(len(P)))

        def find(i):
            while root[i] != i:
                root[i] = root[root[i]]
                i = root[i]
            return i

        for e in me.edges:
            i, k = e.vertices
            if max(P[i, 2], P[k, 2]) < CROTCH:
                root[find(i)] = find(k)
        tube = np.array([find(i) for i in range(len(P))])
        side_of = {t: float(P[tube == t, 0].mean() > 0) for t in set(tube.tolist())}
        high = smoothstep(P[:, 2], CROTCH - .4, CROTCH)
        left = high * smoothstep(P[:, 0], -.15, .15) + (1 - high) * np.array([side_of[t] for t in tube.tolist()])
        out = self.trunk(P, left)
        for side in ("Left", "Right"):
            low = self.bend(P, side + "UpperLeg", side + "LowerLeg", side + "Foot", .35)
            out[side + "LowerLeg"] = out[side + "UpperLeg"] * low
            out[side + "UpperLeg"] = out[side + "UpperLeg"] * (1 - low)
        return out


def bind(ob, arm, weights):
    names = list(weights)
    W = np.stack([weights[n] for n in names], 1)
    # Roblox and most engines allow four bones a vertex.
    W[W < np.sort(W, 1)[:, -4:-3]] = 0
    W[W < .01] = 0
    W /= W.sum(1, keepdims=True)
    for k, n in enumerate(names):
        g = ob.vertex_groups.new(name=n)
        for i in np.nonzero(W[:, k])[0]:
            g.add([int(i)], float(W[i, k]), "REPLACE")
    ob.parent = arm
    ob.modifiers.new("Armature", "ARMATURE").object = arm


def seen_faces(groups, prefix, origin):
    C = np.concatenate([c.mean(1) for k, (c, _, _) in groups.items() if k.startswith(prefix)]) - origin
    tree = KDTree(len(C))
    for i, c in enumerate(C):
        tree.insert(c, i)
    tree.balance()
    return tree


def covered(name, part, only_jacket, full):
    """{layer: vertices of this part that Studio leaves out because that layer hides them}."""
    V, F = np.array(part["verts"]), np.array(part["faces"])
    C = V[F].mean(1)
    gone = lambda tree: np.array([tree.find(c)[2] > .02 for c in C])
    gone_full, gone_jacket = gone(full), gone(only_jacket)
    lower = name == "LowerTorso" or "Leg" in name or "Foot" in name
    # The upper torso reaches below the waistband and would cut through the jeans once the jacket is off.
    sets = {
        "jacket": gone_jacket & (not lower or name == "LowerTorso"),
        "pants": gone_full & (lower | (name == "UpperTorso")) & (("Leg" in name) | (C[:, 1] < 3.62)) & (("Foot" not in name) | (C[:, 1] >= SHOE_TOP)),
        "shoes": gone_full & ("Foot" in name) & (C[:, 1] < SHOE_TOP),
    }
    out = {}
    for layer, hidden in sets.items():
        keep = np.ones(len(V), bool)
        keep[F[hidden].ravel()] = False
        keep[F[~hidden].ravel()] = True
        if not keep.all():
            out[layer] = np.nonzero(~keep)[0].tolist()
    return out


def mask(ob, layer, verts, cloth):
    g = ob.vertex_groups.new(name="under_" + layer)
    g.add(verts, 1, "REPLACE")
    m = ob.modifiers.new("Under " + layer, "MASK")
    m.vertex_group, m.invert_vertex_group = g.name, True
    for prop, source in (("show_viewport", "hide_viewport"), ("show_render", "hide_render")):
        d = m.driver_add(prop).driver
        var = d.variables.new()
        var.name = "hidden"
        var.targets[0].id, var.targets[0].data_path = cloth, source
        d.expression = "1 - hidden"


def render_preview(path, top):
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    sc.view_settings.view_transform = "Standard"
    sc.render.resolution_x, sc.render.resolution_y = 700, 1100
    sc.world = bpy.data.worlds.new("Preview")
    sc.world.use_nodes = True
    next(n for n in sc.world.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = (.42, .44, .48, 1)
    cam = bpy.data.objects.new("PreviewCam", bpy.data.cameras.new("PreviewCam"))
    cam.data.type, cam.data.ortho_scale, cam.data.clip_end = "ORTHO", top * 1.12, 1e3
    sun = bpy.data.objects.new("PreviewSun", bpy.data.lights.new("PreviewSun", "SUN"))
    sun.data.energy, sun.data.angle = 3.5, .3
    for o in (cam, sun):
        sc.collection.objects.link(o)
    sc.camera = cam
    shots = []
    for az in (0, 40, 90):
        a = math.radians(az)
        way = Vector((math.sin(a), -math.cos(a), .06)).normalized()
        cam.location = Vector((0, 0, top / 2)) + way * top * 4
        cam.rotation_euler = way.to_track_quat("Z", "Y").to_euler()
        sun.rotation_euler = (way + Vector((math.cos(a) * -.6, math.sin(a) * -.6, .8))).to_track_quat("Z", "Y").to_euler()
        sc.render.filepath = path + ".part.png"
        bpy.ops.render.render(write_still=True)
        im = bpy.data.images.load(sc.render.filepath, check_existing=False)
        px = np.empty(len(im.pixels), np.float32)
        im.pixels.foreach_get(px)
        shots.append(px.reshape(im.size[1], im.size[0], 4))
        bpy.data.images.remove(im)
        os.remove(sc.render.filepath)
    sheet = np.concatenate(shots, 1)
    im = bpy.data.images.new("Preview", sheet.shape[1], sheet.shape[0])
    im.pixels.foreach_set(sheet.ravel())
    im.filepath_raw, im.file_format = path, "PNG"
    im.save()


def main():
    opts, words = parse_args()
    obj = os.path.abspath(opts.get("obj", os.path.join(HERE, "export", "avatar_full.obj")))
    if not os.path.exists(obj):
        raise SystemExit(f"Studio export not found: {obj}")
    with open(os.path.join(HERE, "avatar_meshes.json"), encoding="utf-8") as f:
        data = json.load(f)
    groups = read_obj(obj)
    wanted = [HEAD_GROUP] + [g for layer in LAYERS.values() for g in layer.values()]
    if any(g not in groups for g in wanted):
        raise SystemExit(f"The export lacks {[g for g in wanted if g not in groups]}. Studio numbers its groups anew on every export, so check HEAD_GROUP and LAYERS.")
    on = [k for k in LAYERS if not opts.get("no-" + k)]
    parts, joints = data["parts"], data["joints"]
    scale = 1.0 if opts.get("studs") else HEIGHT_M / data["meta"]["totalHeightStuds"]
    # The soles reach below the bare feet, so the whole body stands higher in shoes.
    lift = -min((groups[g][0][..., 1].min() - ORIGIN_FULL[1]) for g in LAYERS["shoes"].values()) if "shoes" in on else 0.0

    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.fps = 60
    arm = build_armature(joints, lift, scale)
    cols = {}
    for name in ["Body"] + [k.capitalize() for k in on]:
        cols[name] = bpy.data.collections.new(name)
        sc.collection.children.link(cols[name])

    skin_color = srgb_to_linear(data["meta"]["skinHex"])
    skin, _ = plain_material("Skin", skin_color, .65)
    folder = os.path.dirname(obj)

    def exported(name, group, weld):
        c, uv, n = groups[group]
        return mesh_from_corners(name, to_blender(c - ORIGIN_FULL), uv, to_blender(n), weld)

    body = {}
    for name, p in parts.items():
        if name == "Head":
            # The UGC head carries a black inward-facing shell that Roblox never draws from outside.
            me, mat = exported("Head", HEAD_GROUP, True), textured_material("Head", folder, TEXTURES["Head"], skin_color, one_sided=True)
        else:
            me, mat = bpy.data.meshes.new(name), skin
            me.from_pydata(to_blender(p["verts"]).tolist(), [], p["faces"])
            me.shade_smooth()
            me.set_sharp_from_angle(angle=math.radians(40))
        body[name] = add_object(name, me, cols["Body"], mat, lift, scale)
        parent_to_bone(body[name], arm, name)

    skinner, clothes = Skinner(parts, joints), {}
    for layer in on:
        for name, group in LAYERS[layer].items():
            me = exported(name, group, layer != "hair")
            weights = {"jacket": skinner.jacket, "pants": skinner.pants}[layer](me) if layer in ("jacket", "pants") else None
            base = (0, 0, 0, 1)
            ob = clothes[layer] = add_object(name, me, cols[layer.capitalize()], textured_material(name, folder, TEXTURES[name], base), lift, scale)
            if weights:
                bind(ob, arm, weights)
            elif layer == "shoes":
                parent_to_bone(ob, arm, name.replace("Shoe", "Foot"))
            else:
                # Hung on the head mesh, not the bone: body_points.py puts its head point by the size of all that rides on that bone.
                ob.parent = body["Head"]

    only_jacket = seen_faces(groups, "2bodyjacketonly", ORIGIN_JACKET_ONLY)
    full = seen_faces(groups, "4bodyfulloutfit", ORIGIN_FULL)
    for name, p in parts.items():
        if name != "Head":
            for layer, verts in covered(name, p, only_jacket, full).items():
                if layer in clothes:
                    mask(body[name], layer, verts, clothes[layer])

    out = os.path.abspath(words[0] if words else os.path.join(HERE, "person.blend"))
    os.makedirs(os.path.dirname(out), exist_ok=True)
    bpy.context.view_layer.update()
    bpy.ops.wm.save_as_mainfile(filepath=out)
    print("PERSON", out, len(arm.data.bones), "bones,", len(body), "body parts, layers:", ", ".join(on) or "none", "| scale", round(scale, 4), flush=True)
    if opts.get("preview"):
        render_preview(os.path.abspath(opts["preview"]), (7.45 + lift) * scale)


main()
