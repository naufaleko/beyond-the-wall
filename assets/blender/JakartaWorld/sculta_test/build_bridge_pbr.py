"""Sculta -> Blender 5.2 headless test pipeline for CiliwungHighwayBridge.

Usage:
  blender -b --factory-startup -P build_bridge_pbr.py -- [--res 1024] [--skip-render]

Imports the Sculta GLB, builds procedural PBR shaders per surface family, bakes
Albedo/Normal/Metalness/Roughness to UV images with Cycles, exports a GLB that uses
only the baked maps, then renders EEVEE previews with a camera fitted to every vertex.
"""

import argparse
import json
import math
import os
import sys

import bpy
import bmesh
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ASSET_KEY = "CiliwungHighwayBridge"
RAW_GLB = os.path.join(HERE, "sculta_bridge_raw.glb")
OUT_GLB = os.path.join(HERE, f"{ASSET_KEY}.glb")
OUT_BLEND = os.path.join(HERE, f"{ASSET_KEY}_test.blend")
TEX_DIR = os.path.join(HERE, "textures")
RENDER_DIR = os.path.join(HERE, "renders")
UPLOAD_GLB = os.path.join(HERE, f"{ASSET_KEY}_upload.glb")
COLLIDERS = os.path.join(HERE, "collider_boxes.json")
# Concrete covers ~70% of the surface, so it tiles instead of using a unique bake.
CONCRETE_TILE_STUDS = 24.0
METRICS = os.path.join(HERE, "metrics.json")
PARTS = ("Asphalt", "Concrete", "Steel")
MAP_KINDS = ("Albedo", "Normal", "Metalness", "Roughness")


def parse_args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--res", type=int, default=1024)
    ap.add_argument("--skip-render", action="store_true")
    ap.add_argument("--render-samples", type=int, default=64)
    return ap.parse_args(argv)


# ---------- node helpers ----------

class NodeBuilder:
    def __init__(self, mat):
        self.nt = mat.node_tree
        self.nodes = self.nt.nodes
        self.links = self.nt.links
        self.x = -1600

    def node(self, kind, **props):
        n = self.nodes.new(kind)
        n.location = (self.x, 0)
        self.x += 30
        for k, v in props.items():
            setattr(n, k, v)
        return n

    def link(self, out_sock, in_sock):
        self.links.new(out_sock, in_sock)

    @staticmethod
    def sock(sockets, ident):
        for s in sockets:
            if s.identifier == ident or s.name == ident:
                if s.enabled:
                    return s
        for s in sockets:
            if s.identifier == ident or s.name == ident:
                return s
        raise KeyError(ident)

    def feed(self, in_sock, value):
        if hasattr(value, "is_output"):
            self.link(value, in_sock)
        else:
            in_sock.default_value = value

    def math(self, op, a, b=None, clamp=False):
        n = self.node("ShaderNodeMath", operation=op, use_clamp=clamp)
        self.feed(n.inputs[0], a)
        if b is not None:
            self.feed(n.inputs[1], b)
        return n.outputs[0]

    def mix_f(self, fac, a, b):
        n = self.node("ShaderNodeMix", data_type="FLOAT")
        self.feed(self.sock(n.inputs, "Factor_Float"), fac)
        self.feed(self.sock(n.inputs, "A_Float"), a)
        self.feed(self.sock(n.inputs, "B_Float"), b)
        return self.sock(n.outputs, "Result_Float")

    def mix_c(self, fac, a, b, blend="MIX"):
        n = self.node("ShaderNodeMix", data_type="RGBA", blend_type=blend)
        self.feed(self.sock(n.inputs, "Factor_Float"), fac)
        self.feed(self.sock(n.inputs, "A_Color"), a)
        self.feed(self.sock(n.inputs, "B_Color"), b)
        return self.sock(n.outputs, "Result_Color")

    def noise(self, vec, scale, detail=4.0, rough=0.55, distortion=0.0, w=None):
        n = self.node("ShaderNodeTexNoise", noise_dimensions="4D" if w is not None else "3D")
        self.link(vec, n.inputs["Vector"])
        if w is not None:
            self.link(w, n.inputs["W"])
        n.inputs["Scale"].default_value = scale
        n.inputs["Detail"].default_value = detail
        n.inputs["Roughness"].default_value = rough
        n.inputs["Distortion"].default_value = distortion
        return n.outputs["Fac"]

    def voronoi(self, vec, scale, feature="F1", out="Distance", randomness=1.0, w=None):
        n = self.node("ShaderNodeTexVoronoi", voronoi_dimensions="4D" if w is not None else "3D", feature=feature)
        self.link(vec, n.inputs["Vector"])
        if w is not None:
            self.link(w, n.inputs["W"])
        n.inputs["Scale"].default_value = scale
        n.inputs["Randomness"].default_value = randomness
        return n.outputs[out]

    def ramp(self, fac, lo, hi):
        """Smoothstep-style map of fac from [lo, hi] to [0, 1]."""
        n = self.node("ShaderNodeMapRange", interpolation_type="SMOOTHSTEP")
        self.feed(n.inputs["Value"], fac)
        n.inputs["From Min"].default_value = lo
        n.inputs["From Max"].default_value = hi
        return n.outputs["Result"]

    def scale_vec(self, vec, sx, sy, sz):
        n = self.node("ShaderNodeVectorMath", operation="MULTIPLY")
        self.link(vec, n.inputs[0])
        n.inputs[1].default_value = (sx, sy, sz)
        return n.outputs["Vector"]

    def bump(self, height, strength, distance=0.1, normal=None):
        n = self.node("ShaderNodeBump")
        n.inputs["Strength"].default_value = strength
        n.inputs["Distance"].default_value = distance
        self.link(height, n.inputs["Height"])
        if normal is not None:
            self.link(normal, n.inputs["Normal"])
        return n.outputs["Normal"]


def new_procedural_material(name):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.node_tree.nodes.clear()
    nb = NodeBuilder(mat)
    out = nb.node("ShaderNodeOutputMaterial")
    bsdf = nb.node("ShaderNodeBsdfPrincipled")
    nb.link(bsdf.outputs["BSDF"], out.inputs["Surface"])
    tc = nb.node("ShaderNodeTexCoord")
    geo = nb.node("ShaderNodeNewGeometry")
    sep = nb.node("ShaderNodeSeparateXYZ")
    # Object space equals studs because the imported parts keep an identity transform.
    obj_co = tc.outputs["Object"]
    nb.link(obj_co, sep.inputs[0])
    nsep = nb.node("ShaderNodeSeparateXYZ")
    nb.link(geo.outputs["Normal"], nsep.inputs[0])
    ctx = {
        "co": obj_co, "x": sep.outputs[0], "y": sep.outputs[1], "z": sep.outputs[2],
        "nz": nsep.outputs[2], "bsdf": bsdf, "out": out,
    }
    return mat, nb, ctx


def finish(mat, nb, ctx, base_color, metallic, roughness, normal):
    bsdf = ctx["bsdf"]
    nb.feed(bsdf.inputs["Base Color"], base_color)
    nb.feed(bsdf.inputs["Metallic"], metallic)
    nb.feed(bsdf.inputs["Roughness"], roughness)
    nb.feed(bsdf.inputs["Normal"], normal)
    return {"Albedo": base_color, "Metalness": metallic, "Roughness": roughness}


def build_asphalt():
    mat, nb, c = new_procedural_material("Asphalt")
    co = c["co"]
    grain = nb.noise(co, 2.2, detail=6.0, rough=0.7)
    patches = nb.noise(co, 0.06, detail=2.0)
    base = nb.mix_c(nb.ramp(grain, 0.3, 0.75), (0.035, 0.036, 0.04, 1), (0.085, 0.084, 0.082, 1))
    # Large-scale tone shifts read as patched and resurfaced asphalt from gameplay distance.
    base = nb.mix_c(nb.math("MULTIPLY", nb.ramp(patches, 0.45, 0.6), 0.45), base, (0.095, 0.092, 0.088, 1))
    warp = nb.noise(co, 0.35, detail=2.0)
    warped = nb.node("ShaderNodeVectorMath", operation="ADD")
    nb.link(co, warped.inputs[0])
    nb.link(warp, warped.inputs[1])
    cracks_d = nb.voronoi(warped.outputs["Vector"], 0.12, feature="DISTANCE_TO_EDGE")
    crack_gate = nb.ramp(nb.noise(co, 0.09, detail=2.0), 0.48, 0.62)
    crack = nb.math("MULTIPLY", nb.math("SUBTRACT", 1.0, nb.ramp(cracks_d, 0.0, 0.035)), crack_gate)
    base = nb.mix_c(crack, base, (0.012, 0.012, 0.013, 1))

    # Lane paint: solid edge lines at X = +-12.3, dashed centre line at X = 0, top faces only.
    def band(center, half_w):
        d = nb.math("ABSOLUTE", nb.math("SUBTRACT", c["x"], center))
        return nb.math("LESS_THAN", d, half_w)

    edge = nb.math("MAXIMUM", band(12.3, 0.22), band(-12.3, 0.22))
    dash = nb.math("LESS_THAN", nb.math("FRACT", nb.math("DIVIDE", c["y"], 14.0)), 0.5)
    centre = nb.math("MULTIPLY", band(0.0, 0.18), dash)
    paint = nb.math("MAXIMUM", edge, centre)
    paint = nb.math("MULTIPLY", paint, nb.math("GREATER_THAN", c["nz"], 0.5))
    wear = nb.ramp(nb.noise(co, 1.4, detail=5.0), 0.32, 0.55)
    paint = nb.math("MULTIPLY", paint, wear)
    base = nb.mix_c(paint, base, (0.78, 0.76, 0.68, 1))

    rough = nb.mix_f(paint, nb.mix_f(grain, 0.82, 0.95), 0.62)
    rough = nb.mix_f(crack, rough, 0.98)
    height = nb.math("SUBTRACT", nb.math("MULTIPLY", grain, 0.6), nb.math("MULTIPLY", crack, 1.2))
    height = nb.math("ADD", height, nb.math("MULTIPLY", paint, 0.25))
    normal = nb.bump(height, 0.45, 0.05)
    return mat, finish(mat, nb, c, base, 0.0, rough, normal)


def periodic_coords(nb, u, v, ru, rv):
    """Map the unit UV square onto a 4D torus so 4D noise tiles seamlessly in U and V."""
    tau = 2.0 * math.pi
    au = nb.math("MULTIPLY", u, tau)
    av = nb.math("MULTIPLY", v, tau)
    comb = nb.node("ShaderNodeCombineXYZ")
    nb.link(nb.math("MULTIPLY", nb.math("COSINE", au), ru), comb.inputs[0])
    nb.link(nb.math("MULTIPLY", nb.math("SINE", au), ru), comb.inputs[1])
    nb.link(nb.math("MULTIPLY", nb.math("COSINE", av), rv), comb.inputs[2])
    return comb.outputs[0], nb.math("MULTIPLY", nb.math("SINE", av), rv)


def build_concrete():
    """Seamless 24-stud concrete tile. Radius tile/2pi keeps noise scale in studs, as in the world-space shaders."""
    mat, nb, c = new_procedural_material("Concrete")
    tc = next(n for n in mat.node_tree.nodes if n.type == "TEX_COORD")
    uvsep = nb.node("ShaderNodeSeparateXYZ")
    nb.link(tc.outputs["UV"], uvsep.inputs[0])
    u, v = uvsep.outputs[0], uvsep.outputs[1]
    r = CONCRETE_TILE_STUDS / (2.0 * math.pi)
    co, w = periodic_coords(nb, u, v, r, r)
    # Streak coordinates squash V so grime runs down the face (V follows world Z on walls).
    sco, sw = periodic_coords(nb, u, v, r * 1.8, r * 0.07)

    fine = nb.noise(co, 1.6, detail=6.0, rough=0.6, w=w)
    broad = nb.noise(co, 0.12, detail=3.0, w=w)
    base = nb.mix_c(nb.ramp(fine, 0.25, 0.8), (0.27, 0.265, 0.25, 1), (0.39, 0.38, 0.355, 1))
    base = nb.mix_c(nb.ramp(broad, 0.35, 0.65), nb.mix_c(0.5, base, (0.25, 0.245, 0.23, 1)), base)

    streak = nb.ramp(nb.noise(sco, 1.0, detail=3.0, w=sw), 0.5, 0.7)
    base = nb.mix_c(nb.math("MULTIPLY", streak, 0.55), base, (0.21, 0.205, 0.19, 1))

    # Formwork lift lines every 4 studs (tile is a multiple of 4, so lines stay continuous).
    lift = nb.math("LESS_THAN", nb.math("FRACT", nb.math("MULTIPLY", v, CONCRETE_TILE_STUDS / 4.0)), 0.02)
    base = nb.mix_c(nb.math("MULTIPLY", lift, 0.45), base, (0.22, 0.215, 0.2, 1))

    # Small pores and spalled patches give close-up detail the 4 px/stud bake could not hold.
    pores = nb.voronoi(co, 9.0, feature="F1", out="Distance", w=w)
    pore = nb.ramp(pores, 0.12, 0.04)
    spall_d = nb.voronoi(co, 0.35, feature="F1", out="Distance", w=w)
    spall = nb.math("MULTIPLY", nb.ramp(spall_d, 0.22, 0.12), nb.ramp(nb.noise(co, 0.2, w=w), 0.55, 0.62))
    base = nb.mix_c(spall, base, (0.24, 0.235, 0.22, 1))
    base = nb.mix_c(nb.math("MULTIPLY", pore, 0.5), base, (0.16, 0.155, 0.145, 1))

    rough = nb.mix_f(fine, 0.8, 0.95)
    height = nb.math("SUBTRACT", nb.math("MULTIPLY", fine, 0.5), nb.math("MULTIPLY", spall, 1.0))
    height = nb.math("SUBTRACT", height, nb.math("MULTIPLY", lift, 0.6))
    height = nb.math("SUBTRACT", height, nb.math("MULTIPLY", pore, 0.35))
    normal = nb.bump(height, 0.4, 0.06)
    return mat, finish(mat, nb, c, base, 0.0, rough, normal)


def build_steel():
    mat, nb, c = new_procedural_material("RustSteel")
    co = c["co"]
    rust_n = nb.noise(co, 0.9, detail=6.0, rough=0.65, distortion=0.4)
    chip_n = nb.noise(co, 3.5, detail=3.0)
    # Rust creeps up from low, wet members, so bias the mask toward lower Z.
    low_bias = nb.ramp(c["z"], 3.0, -4.0)
    rust = nb.ramp(nb.math("ADD", rust_n, nb.math("MULTIPLY", low_bias, 0.18)), 0.46, 0.6)
    bare = nb.math("MULTIPLY", nb.ramp(chip_n, 0.66, 0.72), nb.math("SUBTRACT", 1.0, rust))

    paint = nb.mix_c(nb.ramp(nb.noise(co, 0.3), 0.3, 0.7), (0.19, 0.25, 0.25, 1), (0.27, 0.33, 0.32, 1))
    rust_col = nb.mix_c(nb.ramp(rust_n, 0.5, 0.75), (0.36, 0.15, 0.05, 1), (0.16, 0.065, 0.03, 1))
    base = nb.mix_c(rust, paint, rust_col)
    base = nb.mix_c(bare, base, (0.56, 0.56, 0.55, 1))

    metal = nb.mix_f(bare, nb.mix_f(rust, 0.15, 0.0), 1.0)
    rough = nb.mix_f(rust, 0.5, 0.92)
    rough = nb.mix_f(bare, rough, 0.32)
    height = nb.math("ADD", nb.math("MULTIPLY", rust, nb.math("MULTIPLY", rust_n, 0.8)), nb.math("MULTIPLY", bare, -0.3))
    normal = nb.bump(height, 0.5, 0.04)
    return mat, finish(mat, nb, c, base, metal, rough, normal)


# ---------- scene setup ----------

def import_parts():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=RAW_GLB)
    objs = {}
    for ob in list(bpy.data.objects):
        if ob.type != "MESH":
            continue
        key = next((p for p in PARTS if ob.name.startswith(p)), None)
        if key is None:
            raise RuntimeError(f"Unexpected mesh in Sculta GLB: {ob.name}")
        mw = ob.matrix_world.copy()
        ob.parent = None
        ob.matrix_world = mw
        ob.data.transform(ob.matrix_world)
        ob.matrix_world = Matrix.Identity(4)
        ob.name = f"{ASSET_KEY}_{key}"
        ob.data.name = ob.name
        objs[key] = ob
    for ob in list(bpy.data.objects):
        if ob.type != "MESH":
            bpy.data.objects.remove(ob)
    missing = [p for p in PARTS if p not in objs]
    if missing:
        raise RuntimeError(f"Missing parts from Sculta GLB: {missing}")
    return objs


def clean_and_unwrap(ob, tile=None):
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    if ob.name.endswith("Asphalt"):
        # Underside faces sit flush on the concrete slab and would waste UV space.
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.normal.z < -0.9], context="FACES")
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    bm.to_mesh(ob.data)
    bm.free()
    if hasattr(ob.data, "has_custom_normals") and ob.data.has_custom_normals:
        with bpy.context.temp_override(object=ob, active_object=ob, selected_objects=[ob]):
            bpy.ops.mesh.customdata_custom_splitnormals_clear()
    for p in ob.data.polygons:
        p.use_smooth = False
    while ob.data.uv_layers:
        ob.data.uv_layers.remove(ob.data.uv_layers[0])
    ob.data.uv_layers.new(name="UVMap")

    if tile:
        box_project_uv(ob, tile)
        return
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.004, area_weight=0.0,
                             correct_aspect=True, scale_to_bounds=False)
    bpy.ops.uv.pack_islands(rotate=True, margin=0.004)
    bpy.ops.object.mode_set(mode="OBJECT")
    ob.select_set(False)


def box_project_uv(ob, tile):
    """World-scale box projection with a right-handed (T, B, N) frame per face so tangent normals are not mirrored."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    uv_layer = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        axis_n = Vector([0.0, 0.0, 0.0])
        axis_n[ax] = 1.0 if n[ax] >= 0 else -1.0
        b = Vector((0, 1, 0)) if ax == 2 else Vector((0, 0, 1))
        t = b.cross(axis_n)
        for loop in f.loops:
            p = loop.vert.co
            loop[uv_layer].uv = (p.dot(t) / tile, p.dot(b) / tile)
    bm.to_mesh(ob.data)
    bm.free()


def uv_texel_density(ob, res):
    area3d = sum(p.area for p in ob.data.polygons)
    uv = ob.data.uv_layers.active.data
    area_uv = 0.0
    for p in ob.data.polygons:
        pts = [uv[i].uv for i in p.loop_indices]
        s = 0.0
        for i in range(len(pts)):
            a, b = pts[i], pts[(i + 1) % len(pts)]
            s += a.x * b.y - b.x * a.y
        area_uv += abs(s) * 0.5
    return math.sqrt(area_uv * res * res / area3d) if area3d > 0 else 0.0


# ---------- baking ----------

def new_image(name, res, non_color):
    img = bpy.data.images.get(name)
    if img:
        bpy.data.images.remove(img)
    img = bpy.data.images.new(name, res, res, alpha=False, float_buffer=False)
    img.colorspace_settings.name = "Non-Color" if non_color else "sRGB"
    return img


def bake_part(ob, mat, sources, res, use_ao=True):
    nt = mat.node_tree
    nodes, links = nt.nodes, nt.links
    out = next(n for n in nodes if n.type == "OUTPUT_MATERIAL")
    bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    tex_node = nodes.new("ShaderNodeTexImage")
    emit = nodes.new("ShaderNodeEmission")
    nodes.active = tex_node
    for n in nodes:
        n.select = False
    tex_node.select = True

    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    scene = bpy.context.scene
    scene.render.bake.margin = 4
    scene.render.bake.use_clear = True

    images = {}
    part = ob.name.split("_")[-1]
    for kind in ("Albedo", "Metalness", "Roughness"):
        img = new_image(f"{ASSET_KEY}_{part}_{kind}", res, non_color=(kind != "Albedo"))
        tex_node.image = img
        src = sources[kind]
        for l in list(emit.inputs["Color"].links):
            links.remove(l)
        if hasattr(src, "is_output"):
            links.new(src, emit.inputs["Color"])
        else:
            emit.inputs["Color"].default_value = (src, src, src, 1.0)
        links.new(emit.outputs["Emission"], out.inputs["Surface"])
        scene.cycles.samples = 4
        bpy.ops.object.bake(type="EMIT")
        images[kind] = img

    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    img = new_image(f"{ASSET_KEY}_{part}_Normal", res, non_color=True)
    tex_node.image = img
    scene.render.bake.normal_space = "TANGENT"
    scene.cycles.samples = 4
    bpy.ops.object.bake(type="NORMAL")
    images["Normal"] = img

    # AO is multiplied into Albedo because SurfaceAppearance has no occlusion slot.
    if not use_ao:
        return _finish_bake(ob, nodes, tex_node, emit, images)
    ao = new_image(f"_ao_{part}", res, non_color=True)
    tex_node.image = ao
    scene.cycles.samples = 48
    bpy.ops.object.bake(type="AO")
    import numpy as np
    n_px = res * res * 4
    alb = np.empty(n_px, dtype=np.float32)
    aop = np.empty(n_px, dtype=np.float32)
    images["Albedo"].pixels.foreach_get(alb)
    ao.pixels.foreach_get(aop)
    occ = 0.55 + 0.45 * aop.reshape(-1, 4)[:, 0]
    a = alb.reshape(-1, 4)
    a[:, :3] *= occ[:, None]
    images["Albedo"].pixels.foreach_set(a.ravel())
    bpy.data.images.remove(ao)

    return _finish_bake(ob, nodes, tex_node, emit, images)


def _finish_bake(ob, nodes, tex_node, emit, images):
    nodes.remove(tex_node)
    nodes.remove(emit)
    ob.select_set(False)
    os.makedirs(TEX_DIR, exist_ok=True)
    for kind, img in images.items():
        img.filepath_raw = os.path.join(TEX_DIR, f"{img.name}.png")
        img.file_format = "PNG"
        img.save()
    return images


def baked_material(name, images):
    mat = bpy.data.materials.new(f"{name}_Baked")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    def tex(kind):
        n = nt.nodes.new("ShaderNodeTexImage")
        n.image = images[kind]
        n.interpolation = "Linear"
        return n

    nt.links.new(tex("Albedo").outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tex("Metalness").outputs["Color"], bsdf.inputs["Metallic"])
    nt.links.new(tex("Roughness").outputs["Color"], bsdf.inputs["Roughness"])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(tex("Normal").outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


# ---------- export + verification ----------

def export_glb(objs):
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objs.values():
        ob.select_set(True)
    bpy.context.view_layer.objects.active = objs["Concrete"]
    bpy.ops.export_scene.gltf(filepath=OUT_GLB, export_format="GLB", use_selection=True,
                              export_apply=True, export_yup=True, export_image_format="AUTO",
                              export_materials="EXPORT")
    # Upload copy skips embedded textures: Open Cloud TexturePacks stall, maps go up as separate Images.
    bpy.ops.export_scene.gltf(filepath=UPLOAD_GLB, export_format="GLB", use_selection=True,
                              export_apply=True, export_yup=True, export_materials="NONE")
    bpy.ops.object.select_all(action="DESELECT")


def collider_boxes():
    """Simple walk/block volumes in Blender space (studs). rotXDeg tilts the ramp slabs."""
    boxes = [{"name": "Deck", "center": [0, 0, -0.375], "size": [27.6, 252, 1.45], "rotXDeg": 0.0}]
    run, drop, thick = 18.0, 2.0, 1.0
    length = math.hypot(run, drop)
    for s, tag in ((1, "S"), (-1, "N")):
        a = -s * math.atan2(drop, run)
        normal = Vector((0, -math.sin(a), math.cos(a)))
        mid = Vector((0, s * (126 + run / 2), 0.35 - drop / 2))
        c = mid - normal * (thick / 2)
        boxes.append({"name": f"Ramp{tag}", "center": list(c), "size": [27.6, length, thick], "rotXDeg": math.degrees(a)})
    for y0, y1 in ((-126, -64), (-58, 58), (64, 126)):
        for sx, tag in ((-1, "L"), (1, "R")):
            boxes.append({"name": f"Parapet{tag}_{y0}_{y1}", "center": [sx * 14.65, (y0 + y1) / 2, 2.485],
                          "size": [2.7, y1 - y0, 4.27], "rotXDeg": 0.0})
    for sx in (-1, 1):
        boxes.append({"name": f"Girder{sx:+d}", "center": [sx * 8.4, 0, -2.8], "size": [5.4, 260, 3.4], "rotXDeg": 0.0})
    for py in (-58, 58):
        boxes.append({"name": f"PierCap{py:+d}", "center": [0, py, -6.7], "size": [28.4, 7.6, 4.4], "rotXDeg": 0.0})
        for tz in (-26, -52):
            boxes.append({"name": f"Strut{py:+d}{tz}", "center": [0, py, tz], "size": [12.6, 4.2, 3.6], "rotXDeg": 0.0})
        for px in (-8.8, 8.8):
            boxes.append({"name": f"Column{py:+d}{px:+.1f}", "center": [px, py, -40.45], "size": [5.2, 6.4, 63.1], "rotXDeg": 0.0})
            boxes.append({"name": f"Footing{py:+d}{px:+.1f}", "center": [px, py, -75], "size": [7.6, 9.2, 6], "rotXDeg": 0.0})
    for ay in (-124, 124):
        boxes.append({"name": f"Abutment{ay:+d}", "center": [0, ay, -12.2], "size": [29.2, 6.8, 22], "rotXDeg": 0.0})
    for b in boxes:
        b["center"] = [round(float(v), 4) for v in b["center"]]
        b["size"] = [round(float(v), 4) for v in b["size"]]
        b["rotXDeg"] = round(b["rotXDeg"], 4)
    return boxes


def add_collider_preview(boxes):
    mat = bpy.data.materials.new("ColliderWire")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = (1.0, 0.12, 0.05, 1)
    em.inputs["Strength"].default_value = 3.0
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(em.outputs[0], out.inputs["Surface"])
    obs = []
    for b in boxes:
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=b["center"], rotation=(math.radians(b["rotXDeg"]), 0, 0))
        o = bpy.context.active_object
        o.scale = b["size"]
        # Wireframe thickness is in local space, so bake the scale in first.
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        o.name = f"_Collider_{b['name']}"
        o.data.materials.append(mat)
        mod = o.modifiers.new("wire", "WIREFRAME")
        mod.thickness = 0.3
        mod.use_relative_offset = False
        o.hide_render = True
        obs.append(o)
    return obs


def measure_glb(path):
    """Re-import the written GLB so metrics describe the real file, then discard the copy."""
    before = {c: set(getattr(bpy.data, c)) for c in ("objects", "meshes", "materials", "images")}
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before["objects"]]
    verts = tris = 0
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    for o in new:
        if o.type != "MESH":
            continue
        me = o.data
        me.calc_loop_triangles()
        verts += len(me.vertices)
        tris += len(me.loop_triangles)
        for v in me.vertices:
            w = o.matrix_world @ v.co
            lo = Vector(map(min, lo, w))
            hi = Vector(map(max, hi, w))
    mats = sorted(m.name for m in bpy.data.materials if m not in before["materials"])
    n_images = len([i for i in bpy.data.images if i not in before["images"]])
    for o in new:
        bpy.data.objects.remove(o, do_unlink=True)
    for coll in ("meshes", "materials", "images"):
        for block in [b for b in getattr(bpy.data, coll) if b not in before[coll]]:
            getattr(bpy.data, coll).remove(block)
    return {"verts": verts, "tris": tris, "minBlender": list(lo), "maxBlender": list(hi),
            "materials": mats, "embeddedImages": n_images}


# ---------- rendering ----------

def setup_render_scene(samples):
    scene = bpy.context.scene
    engines = {e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items}
    scene.render.engine = "BLENDER_EEVEE" if "BLENDER_EEVEE" in engines else "BLENDER_EEVEE_NEXT"
    scene.eevee.taa_render_samples = samples
    if hasattr(scene.eevee, "use_shadows"):
        scene.eevee.use_shadows = True
    if hasattr(scene.eevee, "use_raytracing"):
        scene.eevee.use_raytracing = True
    scene.render.film_transparent = False
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"

    world = scene.world or bpy.data.worlds.new("World")
    scene.world = world
    world.use_nodes = True
    wn = world.node_tree.nodes
    wn.clear()
    bg = wn.new("ShaderNodeBackground")
    sky = wn.new("ShaderNodeTexGradient")
    tc = wn.new("ShaderNodeTexCoord")
    sep = wn.new("ShaderNodeSeparateXYZ")
    ramp = wn.new("ShaderNodeValToRGB")
    wo = wn.new("ShaderNodeOutputWorld")
    world.node_tree.links.new(tc.outputs["Generated"], sep.inputs[0])
    world.node_tree.links.new(sep.outputs["Z"], ramp.inputs["Fac"])
    ramp.color_ramp.elements[0].position = 0.45
    ramp.color_ramp.elements[0].color = (0.42, 0.45, 0.48, 1)
    ramp.color_ramp.elements[1].position = 0.75
    ramp.color_ramp.elements[1].color = (0.55, 0.68, 0.85, 1)
    world.node_tree.links.new(ramp.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = 0.9
    world.node_tree.links.new(bg.outputs["Background"], wo.inputs["Surface"])
    del sky

    sun_data = bpy.data.lights.new("Sun", "SUN")
    sun_data.energy = 4.2
    sun_data.angle = math.radians(2.5)
    sun_data.color = (1.0, 0.96, 0.9)
    sun = bpy.data.objects.new("Sun", sun_data)
    sun.rotation_euler = (math.radians(48), math.radians(8), math.radians(35))
    scene.collection.objects.link(sun)

    ground_mat = bpy.data.materials.new("Ground")
    ground_mat.use_nodes = True
    gb = ground_mat.node_tree.nodes["Principled BSDF"]
    gb.inputs["Base Color"].default_value = (0.26, 0.25, 0.22, 1)
    gb.inputs["Roughness"].default_value = 0.95
    bpy.ops.mesh.primitive_plane_add(size=3000, location=(0, 0, -78.02))
    ground = bpy.context.active_object
    ground.name = "_Ground"
    ground.data.materials.append(ground_mat)
    return scene


def add_scale_dummy():
    """Blocky R15-sized dummy (about 5.2 studs tall) standing in the left lane."""
    mat = bpy.data.materials.new("DummyGrey")
    mat.use_nodes = True
    mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.75, 0.42, 0.12, 1)
    base = Vector((-6.5, -100.0, 0.35))
    pieces = [
        ((0.95, 0.95, 2.0), (-0.5, 0, 1.0)), ((0.95, 0.95, 2.0), (0.5, 0, 1.0)),
        ((2.0, 1.0, 2.0), (0, 0, 3.0)), ((0.95, 0.95, 2.0), (-1.5, 0, 3.0)),
        ((0.95, 0.95, 2.0), (1.5, 0, 3.0)), ((1.15, 1.15, 1.15), (0, 0, 4.6)),
    ]
    obs = []
    for size, off in pieces:
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=base + Vector(off))
        o = bpy.context.active_object
        o.scale = size
        o.data.materials.append(mat)
        o.name = "_ScaleDummy"
        obs.append(o)
    return obs


def world_points(objs):
    pts = []
    for o in objs:
        mw = o.matrix_world
        pts.extend(mw @ v.co for v in o.data.vertices)
    return pts


def _minimize_convex(f, lo, hi, iters=80):
    for _ in range(iters):
        m1 = lo + (hi - lo) / 3
        m2 = hi - (hi - lo) / 3
        if f(m1) < f(m2):
            hi = m2
        else:
            lo = m1
    return (lo + hi) * 0.5


def _centre_shift(vals, zs, d, lo, hi):
    def g(s):
        r = [(v - s) / (d - z) for v, z in zip(vals, zs)]
        return max(r) + min(r)
    for _ in range(80):
        mid = (lo + hi) * 0.5
        if g(mid) > 0:
            lo = mid
        else:
            hi = mid
    return (lo + hi) * 0.5


def fit_camera(cam, rot, pts, margin, ortho, lens=35.0):
    """Place cam so every point lands inside the frame with `margin` (fraction per side).

    Perspective: depth d must satisfy d >= z_i + |x_i - s| / tan_half for every point,
    which is convex in the lateral shift s, so each axis is solved exactly by ternary search.
    """
    scene = bpy.context.scene
    W, H = scene.render.resolution_x, scene.render.resolution_y
    aspect = W / H
    R = rot.to_matrix()
    Rt = R.transposed()
    centre = sum(pts, Vector()) / len(pts)
    q = [Rt @ (p - centre) for p in pts]
    xs = [v.x for v in q]
    ys = [v.y for v in q]
    zs = [v.z for v in q]
    cam.data.sensor_fit = "HORIZONTAL"
    cam.data.shift_x = cam.data.shift_y = 0.0
    usable = 1.0 - 2.0 * margin
    if ortho:
        cam.data.type = "ORTHO"
        w = max(xs) - min(xs)
        h = max(ys) - min(ys)
        cam.data.ortho_scale = max(w, h * aspect) / usable
        sx = (max(xs) + min(xs)) * 0.5
        sy = (max(ys) + min(ys)) * 0.5
        d = max(zs) + 50.0
        depth = max(zs) - min(zs)
        cam.data.clip_start = 1.0
        cam.data.clip_end = depth + 100.0
    else:
        cam.data.type = "PERSP"
        cam.data.lens = lens
        tx = (cam.data.sensor_width * 0.5 / lens) * usable
        ty = tx / aspect
        fx = lambda s: max(z + abs(x - s) / tx for x, z in zip(xs, zs))
        fy = lambda s: max(z + abs(y - s) / ty for y, z in zip(ys, zs))
        sx = _minimize_convex(fx, min(xs), max(xs))
        sy = _minimize_convex(fy, min(ys), max(ys))
        d = max(fx(sx), fy(sy))
        # The non-binding axis has slack; centre it so the margins match on both sides.
        sx = _centre_shift(xs, zs, d, min(xs), max(xs))
        sy = _centre_shift(ys, zs, d, min(ys), max(ys))
        cam.data.clip_start = max(0.1, (d - max(zs)) * 0.5)
        cam.data.clip_end = d - min(zs) + 100.0
    cam.rotation_mode = "QUATERNION"
    cam.rotation_quaternion = rot
    cam.location = centre + R @ Vector((sx, sy, d))
    bpy.context.view_layer.update()

    # Independent check with Blender's own projection.
    nd = [world_to_camera_view(scene, cam, p) for p in pts]
    u0 = min(v.x for v in nd); u1 = max(v.x for v in nd)
    v0 = min(v.y for v in nd); v1 = max(v.y for v in nd)
    inside = u0 >= 0 and u1 <= 1 and v0 >= 0 and v1 <= 1 and min(v.z for v in nd) > cam.data.clip_start
    return {"ndcX": [round(u0, 4), round(u1, 4)], "ndcY": [round(v0, 4), round(v1, 4)], "allInside": inside}


def look_rot(direction, up=Vector((0, 0, 1))):
    """Quaternion for a camera looking along `direction` (camera -Z) with world `up` kept up."""
    return direction.normalized().to_track_quat("-Z", "Y") if abs(direction.normalized().dot(up)) < 0.999 else None


def render_views(objs, samples, boxes):
    scene = setup_render_scene(samples)
    dummy = add_scale_dummy()
    colliders = add_collider_preview(boxes)
    os.makedirs(RENDER_DIR, exist_ok=True)
    cam_data = bpy.data.cameras.new("PreviewCam")
    cam = bpy.data.objects.new("PreviewCam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    scene.render.resolution_x, scene.render.resolution_y = 1600, 900
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"

    bridge_pts = world_points(objs.values())
    region = [Vector((x, y, z)) for x in (-16, 16) for y in (-110, -90) for z in (-1.0, 6.0)]
    views = [
        ("front", look_rot(Vector((0, 1, 0))), bridge_pts, True, 35.0),
        ("side", look_rot(Vector((-1, 0, 0))), bridge_pts, True, 35.0),
        ("top", (Matrix.Rotation(math.radians(90), 4, "Z")).to_quaternion(), bridge_pts, True, 35.0),
        ("three_quarter", look_rot(Vector((-0.75, 1.0, -0.55))), bridge_pts, False, 35.0),
        ("scale_r15", look_rot(Vector((0.55, 1.0, -0.32))), region + world_points(dummy), False, 30.0),
        ("collider", look_rot(Vector((-0.75, 1.0, -0.55))), bridge_pts, False, 35.0),
        ("concrete_closeup", look_rot(Vector((-1.0, 0.35, -0.2))), [Vector((x, y, z)) for x in (8, 17) for y in (-66, -50) for z in (-14, 4.8)], False, 35.0),
    ]
    report = {}
    for name, rot, pts, ortho, lens in views:
        for d in dummy:
            d.hide_render = name in ("front", "side", "top", "collider")
        for o in colliders:
            o.hide_render = name != "collider"
        fit = fit_camera(cam, rot, pts, margin=0.06, ortho=ortho, lens=lens)
        scene.render.filepath = os.path.join(RENDER_DIR, f"view_{name}.png")
        bpy.ops.render.render(write_still=True)
        fit["projection"] = "ortho" if ortho else f"persp {lens}mm"
        report[name] = fit
        print(f"[render] {name}: {fit}")
    return report


def main():
    args = parse_args()
    objs = import_parts()
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    world = bpy.data.worlds.new("BakeWorld")
    scene.world = world
    world.light_settings.distance = 6.0

    builders = {"Asphalt": build_asphalt, "Concrete": build_concrete, "Steel": build_steel}
    metrics = {"parts": {}}
    for key in PARTS:
        ob = objs[key]
        tiled = key == "Concrete"
        clean_and_unwrap(ob, tile=CONCRETE_TILE_STUDS if tiled else None)
        mat, sources = builders[key]()
        print(f"[bake] {key} ({'tile' if tiled else 'unique'}) ...", flush=True)
        if tiled:
            bpy.ops.mesh.primitive_plane_add(size=1.0)
            baker = bpy.context.active_object
            baker.name = f"TileBaker_{key}"
            baker.data.materials.append(mat)
            images = bake_part(baker, mat, sources, args.res, use_ao=False)
            bpy.data.objects.remove(baker, do_unlink=True)
        else:
            ob.data.materials.clear()
            ob.data.materials.append(mat)
            images = bake_part(ob, mat, sources, args.res)
        ob.data.materials.clear()
        ob.data.materials.append(baked_material(mat.name, images))
        metrics["parts"][key] = {
            "pxPerStud": round(uv_texel_density(ob, args.res), 2),
            "uvMode": f"tiling {CONCRETE_TILE_STUDS:g} studs" if tiled else "unique bake",
            "maps": {k: os.path.relpath(images[k].filepath_raw, HERE) for k in MAP_KINDS},
        }

    export_glb(objs)
    info = measure_glb(OUT_GLB)
    lo, hi = Vector(info["minBlender"]), Vector(info["maxBlender"])
    size = hi - lo
    centre = (hi + lo) * 0.5
    metrics.update({
        "asset": ASSET_KEY,
        "file": os.path.basename(OUT_GLB),
        "fileBytes": os.path.getsize(OUT_GLB),
        "verts": info["verts"],
        "tris": info["tris"],
        "minBlender": [round(v, 4) for v in lo],
        "maxBlender": [round(v, 4) for v in hi],
        # Roblox order: X width, Y height (Blender Z), Z length (Blender Y).
        "sizeStuds": [round(size.x, 4), round(size.z, 4), round(size.y, 4)],
        "pivotOffsetStuds": [round(centre.x, 4), round(centre.z, 4), round(-centre.y, 4)],
        "materials": info["materials"],
        "embeddedImages": info["embeddedImages"],
        "textureRes": args.res,
        "specSizeStuds": [32, 82.75, 288],
    })

    boxes = collider_boxes()
    with open(COLLIDERS, "w", encoding="utf-8") as f:
        json.dump({"space": "Blender Z-up studs, same origin as the GLB", "boxes": boxes}, f, indent=2)
    metrics["colliderBoxes"] = len(boxes)
    metrics["uploadFile"] = os.path.basename(UPLOAD_GLB)

    if not args.skip_render:
        metrics["renders"] = render_views(objs, args.render_samples, boxes)

    with open(METRICS, "w", encoding="utf-8") as f:
        json.dump(metrics, f, indent=2)
    bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND, compress=True)
    print("[done]", json.dumps({k: metrics[k] for k in ("sizeStuds", "verts", "tris", "pivotOffsetStuds")}))


if __name__ == "__main__":
    main()
