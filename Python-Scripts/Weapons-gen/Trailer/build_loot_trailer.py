"""LootTrailer builder (headless Blender 5.2+).

    blender --background --python build_loot_trailer.py

1 BU = 1 stud.  Blender +X right, +Y front (Roblox -Z), +Z up (Roblox +Y).
Origin = TrailerChassis.CFrame centre.
"""
import json
import math
import os
import random

import bmesh
import bpy
import numpy as np
from mathutils import Vector

OUT = os.path.dirname(os.path.abspath(__file__))

# True = GLBs carry one atlas material instead of five named ones.
SINGLE_MATERIAL_GLB = False

# ---------------------------------------------------------------- contract
ATTACH_ROBLOX = {
    "TrailerCouplerAtt": (0.0, -0.15, -8.80),
    "WheelMountAtt_TL": (-3.45, -0.35, 1.25),
    "WheelMountAtt_TR": (3.45, -0.35, 1.25),
    "TrailerBrakeLight_L": (-2.40, 0.45, 5.68),
    "TrailerBrakeLight_R": (2.40, 0.45, 5.68),
    "TailgatePromptAtt": (0.0, 1.60, 5.65),
}


def rbx_to_bl(p):
    return Vector((p[0], -p[2], p[1]))


CARGO_MIN = (-2.75, -5.20, 0.60)
CARGO_MAX = (2.75, 5.20, 3.60)
WHEEL_R = 1.65
WHEEL_W = 1.10
WHEEL_X = 3.45
WHEEL_Y = -1.25
WHEEL_Z = -0.35
SUSPENSION_UP = 0.40  # assumed upward travel used for the clearance check

# ---------------------------------------------------------------- materials
MATS = [  # name, hex, metallic, roughness
    ("MatteBlackArmor", "#1C1E22", 0.85, 0.62),
    ("DarkCharcoalCeramic", "#24272D", 0.08, 0.58),
    ("DarkGunmetalExo", "#2B2F36", 0.90, 0.48),
    ("DarkBrushedSteel", "#5A606B", 0.95, 0.35),
    ("TireRubber", "#141618", 0.00, 0.88),
]
ARMOR, CERAMIC, EXO, STEEL, RUBBER = range(5)
ATLAS = 1024
COLS, ROWS = 3, 2
REGION_STUDS = 11.5  # studs covered by the short side of one atlas region


def hex_rgb(h):
    return np.array([int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)], np.float32)


def srgb_to_linear(c):
    return [v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in c]


# ---------------------------------------------------------------- mesh kit
class Builder:
    """Collects closed solids into one mesh; each face remembers material/part."""

    def __init__(self):
        self.verts, self.faces, self.fmat, self.fpart = [], [], [], []
        self.part = "misc"

    def solid(self, verts, faces, mat, recalc=True):
        bm = bmesh.new()
        bv = [bm.verts.new(v) for v in verts]
        for f in faces:
            bm.faces.new([bv[i] for i in f])
        if recalc:
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        bm.verts.index_update()
        base = len(self.verts)
        self.verts += [v.co.copy() for v in bm.verts]
        for f in bm.faces:
            self.faces.append([base + v.index for v in f.verts])
            self.fmat.append(mat)
            self.fpart.append(self.part)
        bm.free()

    def loft(self, a, b, mat, cap_a=True, cap_b=True):
        n = len(a)
        faces = [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]
        if cap_a:
            faces.append(list(range(n))[::-1])
        if cap_b:
            faces.append([n + i for i in range(n)])
        self.solid(list(a) + list(b), faces, mat)

    def prism(self, pts, axis, d0, d1, mat):
        """Extrude 2D polygon. axis x: pts=(y,z); y: pts=(x,z); z: pts=(x,y)."""
        def P(p, d):
            if axis == "x":
                return (d, p[0], p[1])
            if axis == "y":
                return (p[0], d, p[1])
            return (p[0], p[1], d)
        self.loft([P(p, d0) for p in pts], [P(p, d1) for p in pts], mat)

    def box(self, x0, x1, y0, y1, z0, z1, mat):
        self.prism([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], "z", z0, z1, mat)

    def plate(self, pts3, normal, height, mat, chamfer=0.07):
        """Chamfered armour plate standing on a planar polygon."""
        pts = [Vector(p) for p in pts3]
        n = Vector(normal).normalized()
        c = sum(pts, Vector()) / len(pts)
        top = []
        for p in pts:
            d = c - p
            top.append(p + d * min(0.45, chamfer / max(d.length, 1e-6)) + n * height)
        self.loft(pts, top, mat, cap_a=False)

    def bar(self, p0, p1, w, h, mat, up=(0, 0, 1)):
        p0, p1 = Vector(p0), Vector(p1)
        d = (p1 - p0).normalized()
        u = Vector(up)
        if abs(d.dot(u)) > 0.99:
            u = Vector((0, 1, 0))
        s = d.cross(u).normalized()
        t = s.cross(d).normalized()
        ring = lambda p: [p + s * a * w / 2 + t * b * h / 2
                          for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        self.loft(ring(p0), ring(p1), mat)

    def cyl(self, c, axis, r, depth, n, mat, r2=None, back=True, phase=0.0):
        c, a = Vector(c), Vector(axis).normalized()
        u = a.orthogonal().normalized()
        v = a.cross(u)
        r2 = r if r2 is None else r2
        ring = lambda o, rr: [o + (u * math.cos(t) + v * math.sin(t)) * rr
                              for t in (phase + 2 * math.pi * i / n for i in range(n))]
        self.loft(ring(c - a * depth / 2, r), ring(c + a * depth / 2, r2), mat,
                  cap_a=back)

    def bolt(self, p, normal, r=0.065, h=0.035):
        n = Vector(normal).normalized()
        self.cyl(Vector(p) + n * h / 2, n, r, h, 6, STEEL, r2=r * 0.75, back=False)

    def hull(self, pts, mat):
        bm = bmesh.new()
        for p in pts:
            bm.verts.new(p)
        bmesh.ops.convex_hull(bm, input=bm.verts[:])
        bm.verts.index_update()
        verts = [v.co.copy() for v in bm.verts]
        faces = [[v.index for v in f.verts] for f in bm.faces]
        bm.free()
        self.solid(verts, faces, mat)

    def make_object(self, name, materials):
        me = bpy.data.meshes.new(name)
        me.from_pydata(self.verts, [], self.faces)
        for m in materials:
            me.materials.append(m)
        me.polygons.foreach_set("material_index", self.fmat)
        me.update()
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        box_uv(me, self.fpart)
        groups = {}
        for f, part in zip(self.faces, self.fpart):
            groups.setdefault(part, set()).update(f)
        for part, ids in groups.items():
            ob.vertex_groups.new(name=part).add(sorted(ids), 1.0, "REPLACE")
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        bm.to_mesh(me)
        bm.free()
        return ob


def box_uv(me, parts):
    """Planar-project each face into its atlas region at even texel density."""
    uv = me.uv_layers.new(name="UVMap").data
    rng = random.Random(7)
    pad = 8 / ATLAS
    rw, rh = 1 / COLS - 2 * pad, 1 / ROWS - 2 * pad
    per_stud = min(rw, rh) / REGION_STUDS
    for poly, part in zip(me.polygons, parts):
        region = 5 if part == "DiamondPlateBedFloor" else poly.material_index
        n = poly.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        i, j = [(1, 2), (0, 2), (0, 1)][ax]
        pts = [(me.vertices[v].co[i], me.vertices[v].co[j]) for v in poly.vertices]
        mu, mv = min(p[0] for p in pts), min(p[1] for p in pts)
        du = max(p[0] for p in pts) - mu
        dv = max(p[1] for p in pts) - mv
        s = min(per_stud, rw / max(du, 1e-6), rh / max(dv, 1e-6))
        ou = (region % COLS) / COLS + pad + rng.random() * max(0.0, rw - du * s)
        ov = (region // COLS) / ROWS + pad + rng.random() * max(0.0, rh - dv * s)
        for li, p in zip(poly.loop_indices, pts):
            uv[li].uv = (ou + (p[0] - mu) * s, ov + (p[1] - mv) * s)


# ---------------------------------------------------------------- textures
def noise(rng, h, w, cell):
    g = rng.random((h // cell + 2, w // cell + 2)).astype(np.float32)
    y, x = np.arange(h) / cell, np.arange(w) / cell
    yi, xi = y.astype(int), x.astype(int)
    fy, fx = (y - yi)[:, None], (x - xi)[None, :]
    a, b = g[yi][:, xi], g[yi][:, xi + 1]
    c, d = g[yi + 1][:, xi], g[yi + 1][:, xi + 1]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy - 0.5


def save_image(name, rgb, non_color=False, filename=None):
    h, w = rgb.shape[:2]
    img = bpy.data.images.new(name, w, h, alpha=False)
    if non_color:
        img.colorspace_settings.name = "Non-Color"
    rgba = np.ones((h, w, 4), np.float32)
    rgba[..., :3] = np.clip(rgb, 0, 1)
    img.pixels.foreach_set(rgba.ravel())
    img.filepath_raw = os.path.join(OUT, filename or name + ".png")
    img.file_format = "PNG"
    img.save()
    img.pack()
    return img


def build_atlas():
    rng = np.random.default_rng(11)
    color = np.zeros((ATLAS, ATLAS, 3), np.float32)
    height = np.zeros((ATLAS, ATLAS), np.float32)
    metal = np.zeros((ATLAS, ATLAS), np.float32)
    rough = np.zeros((ATLAS, ATLAS), np.float32)
    for region in range(COLS * ROWS):
        x0, x1 = region % COLS * ATLAS // COLS, (region % COLS + 1) * ATLAS // COLS
        y0, y1 = region // COLS * ATLAS // ROWS, (region // COLS + 1) * ATLAS // ROWS
        h, w = y1 - y0, x1 - x0
        mat = EXO if region == 5 else region  # region 5 = diamond plate
        _, hx, m, r = MATS[mat]
        grain = noise(rng, h, w, 2)
        blotch = noise(rng, h, w, 48)
        if mat == STEEL:  # horizontal brushing
            grain = np.repeat(rng.random((h, 1)) - 0.5, w, 1).astype(np.float32)
        amp = 0.010 if mat == RUBBER else 0.014
        color[y0:y1, x0:x1] = hex_rgb(hx) + (blotch * amp * 1.5 + grain * amp)[..., None]
        height[y0:y1, x0:x1] = grain * (0.9 if mat == RUBBER else 0.35)
        metal[y0:y1, x0:x1] = m
        rough[y0:y1, x0:x1] = r + blotch * 0.08 + grain * 0.03
        if region == 5:
            yy, xx = np.mgrid[0:h, 0:w]
            cx, cy = xx % 32 - 16, yy % 32 - 16
            flip = ((xx // 32 + yy // 32) % 2).astype(bool)
            u, v = np.where(flip, cy, cx), np.where(flip, cx, cy)
            lug = np.clip(1.5 - ((u / 12.0) ** 2 + (v / 4.0) ** 2) * 1.5, 0, 1)
            height[y0:y1, x0:x1] += lug * 3.0
            color[y0:y1, x0:x1] += (lug * 0.05)[..., None]
    gy, gx = np.gradient(height)
    nrm = np.dstack((-gx, -gy, np.ones_like(gx)))
    nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
    grey = lambda a: np.repeat(a[..., None], 3, 2)
    maps = {
        "color": save_image("LootTrailer_Atlas_Color", color),
        "normal": save_image("LootTrailer_Atlas_Normal", nrm * 0.5 + 0.5, True),
        "metal": save_image("LootTrailer_Atlas_Metalness", grey(metal), True),
        "rough": save_image("LootTrailer_Atlas_Roughness", grey(rough), True),
    }
    save_image("LootTrailer_Albedo_512", color.reshape(512, 2, 512, 2, 3).mean((1, 3)))
    return maps


def make_material(name, hx, metallic, roughness, maps):
    mat = bpy.data.materials.new(name)
    if mat.node_tree is None:
        mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    lin = srgb_to_linear(hex_rgb(hx).tolist())
    bsdf.inputs["Base Color"].default_value = (*lin, 1)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Emission Strength"].default_value = 0.0
    mat.diffuse_color = (*lin, 1)

    def tex(img):
        node = nt.nodes.new("ShaderNodeTexImage")
        node.image = img
        return node

    nt.links.new(tex(maps["color"]).outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tex(maps["metal"]).outputs["Color"], bsdf.inputs["Metallic"])
    nt.links.new(tex(maps["rough"]).outputs["Color"], bsdf.inputs["Roughness"])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nm.inputs["Strength"].default_value = 0.6
    nt.links.new(tex(maps["normal"]).outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


# ---------------------------------------------------------------- body
def chassis(b):
    b.part = "TrailerChassisFrame"
    for s in (-1, 1):
        b.box(s * 2.10, s * 2.42, -5.45, 5.45, -0.15, 0.40, EXO)
    for y in (-5.25, -3.2, -1.25, 1.6, 3.4):
        b.box(-2.12, 2.12, y - 0.14, y + 0.14, -0.10, 0.30, EXO)
    b.box(-2.42, 2.42, 4.90, 5.45, -0.35, 0.12, EXO)      # front frame member
    # axle, spring packs and hangers (axle ends stop at the tyre inner face)
    b.cyl((0, WHEEL_Y, WHEEL_Z), (1, 0, 0), 0.16, 5.80, 8, EXO)
    for s in (-1, 1):
        x = s * 2.28
        for p, q in (((-2.95, 0.00), (-1.95, -0.58)), ((-1.95, -0.58), (-0.55, -0.58)),
                     ((-0.55, -0.58), (0.45, 0.00))):
            b.bar((x, p[0], p[1]), (x, q[0], q[1]), 0.26, 0.12, EXO)
        b.box(x - 0.20, x + 0.20, WHEEL_Y - 0.25, WHEEL_Y + 0.25, -0.70, -0.45, EXO)
        for y in (-2.95, 0.45):
            b.box(x - 0.17, x + 0.17, y - 0.13, y + 0.13, -0.14, 0.05, STEEL)
    # rear skid box with three slats
    b.prism([(-1.55, -0.12), (1.55, -0.12), (1.20, -0.55), (-1.20, -0.55)],
            "y", -5.30, -4.55, CERAMIC)
    for x in (-0.65, 0.0, 0.65):
        b.box(x - 0.12, x + 0.12, -5.38, -5.30, -0.52, -0.18, EXO)


def bed_floor(b):
    b.part = "DiamondPlateBedFloor"
    b.box(-2.79, 2.79, -5.40, 5.24, 0.38, 0.56, EXO)
    nx, ny = 10, 19
    for i in range(nx):
        for j in range(ny):
            cx = -2.43 + i * 4.86 / (nx - 1)
            cy = -4.90 + j * 9.80 / (ny - 1)
            a, c = (0.17, 0.055) if (i + j) % 2 else (0.055, 0.17)
            v = [(cx - a, cy, 0.56), (cx, cy - c, 0.56), (cx + a, cy, 0.56),
                 (cx, cy + c, 0.56), (cx, cy, 0.60)]
            b.solid(v, [[0, 1, 4], [1, 2, 4], [2, 3, 4], [3, 0, 4]], STEEL, recalc=False)


def front_wall(b):
    b.part = "SlopedArmoredFrontWall"
    T, M, B, R = 2.42, 0.60, -0.10, 1.35
    # Keep yu == yb so the hull back face stays strictly vertical at y = 5.22 (clear of cargo bay y <= 5.20).
    yb, yr, yu = 5.22, 5.55, 5.22
    pts = []
    for s in (-1, 1):
        pts += [(s * 2.98, yb, T), (s * 2.98, yb, M), (s * 2.30, yu, B), (s * 1.70, yr, R)]
    b.hull(pts, ARMOR)
    b.box(-2.98, 2.98, 5.21, 5.25, 0.38, T, ARMOR)
    facets = [  # polygon, outward normal
        ([(-2.98, yb, T), (2.98, yb, T), (1.70, yr, R), (-1.70, yr, R)],
         (0, T - R, yr - yb)),
        ([(-1.70, yr, R), (1.70, yr, R), (2.30, yu, B), (-2.30, yu, B)],
         (0, R - B, -(yr - yu))),
    ]
    for s in (-1, 1):
        tri = [(s * 2.98, yb, T), (s * 2.98, yb, M), (s * 1.70, yr, R)]
        n = (Vector(tri[1]) - Vector(tri[0])).cross(Vector(tri[2]) - Vector(tri[0]))
        if n.y < 0:
            n = -n
        facets.append((tri, n))
    for poly, n in facets:
        pts = [Vector(p) for p in poly]
        n = Vector(n).normalized()
        c = sum(pts, Vector()) / len(pts)
        inner = [c + (p - c) * (0.80 if len(pts) == 4 else 0.70) for p in pts]
        b.plate([p + n * 0.004 for p in inner], n, 0.06, CERAMIC)
        for p in inner:
            b.bolt(p + (c - p) * 0.14 + n * 0.064, n, r=0.055, h=0.025)
    # tow-chain loops under the nose
    for x in (-1.6, 1.6):
        b.box(x - 0.14, x + 0.14, 5.30, 5.52, -0.12, 0.10, STEEL)
        for dx in (-0.17, 0.17):
            b.bar((x + dx, 5.50, 0.02), (x + dx, 5.52, -0.36), 0.08, 0.08, STEEL)
        b.bar((x - 0.21, 5.52, -0.36), (x + 0.21, 5.52, -0.36), 0.08, 0.08, STEEL)


def side_walls(b):
    wall = [(5.22, 2.42), (-5.38, 2.42), (-5.38, 1.00), (-4.75, 0.25),
            (4.95, 0.25), (5.22, 0.60)]
    for s in (-1, 1):
        n = (s, 0, 0)
        X = lambda x: s * x
        b.part = "FacetedSideWallsLR"
        b.prism(wall, "x", X(2.77), X(2.86), ARMOR)
        b.box(X(2.77), X(3.00), -5.38, 5.22, 2.22, 2.42, ARMOR)        # top cap
        b.box(X(2.86), X(2.98), 0.95, 5.15, 0.22, 0.42, EXO)           # sill (front)
        b.box(X(2.86), X(2.98), -4.70, -3.50, 0.22, 0.42, EXO)         # sill (rear)
        b.box(X(2.75), X(2.77), -5.15, 5.15, 1.45, 1.62, ARMOR)        # inner rib
        b.box(X(2.75), X(2.77), -5.15, 5.15, 2.05, 2.16, ARMOR)

        b.part = "CeramicSideArmorPlates"

        def plate(yz, x=2.86, h=0.08, bolts=True):
            pts = [(X(x), y, z) for y, z in yz]
            b.plate(pts, n, h, CERAMIC, chamfer=0.09)
            if bolts:
                c = sum((Vector(p) for p in pts), Vector()) / len(pts)
                for p in pts:
                    p = Vector(p)
                    q = p + (c - p).normalized() * 0.24
                    b.bolt((X(x + h), q.y, q.z), n)

        # front storage door, rear hex plate, strip above the wheel arch
        plate([(4.85, 2.12), (2.05, 2.12), (1.25, 1.45), (2.15, 0.52), (4.85, 0.52)])
        plate([(-3.30, 2.12), (-4.95, 2.12), (-4.95, 1.18), (-4.45, 0.55),
               (-3.55, 0.55), (-2.95, 1.55)])
        plate([(0.80, 2.19), (-2.90, 2.19), (-2.55, 2.00), (0.45, 2.00)], h=0.06,
              bolts=False)
        for y in (0.40, -2.50):
            b.bolt((X(2.92), y, 2.095), n, r=0.05)
        # door hinges / latches
        for z in (0.85, 1.72):
            b.box(X(2.94), X(3.02), 4.74, 4.98, z - 0.20, z + 0.20, STEEL)
            b.box(X(2.94), X(3.07), 4.20, 4.80, z - 0.09, z + 0.09, EXO)
            b.box(X(3.07), X(3.09), 4.25, 4.45, z - 0.05, z + 0.05, STEEL)
        # D-rings
        for y in (3.0, -4.0):
            b.box(X(3.00), X(3.05), y - 0.32, y + 0.32, 2.20, 2.42, STEEL)
            b.box(X(3.05), X(3.16), y - 0.12, y + 0.12, 2.18, 2.36, EXO)
            ring = [(y - 0.10, 2.24), (y - 0.22, 2.05), (y - 0.18, 1.82),
                    (y + 0.18, 1.82), (y + 0.22, 2.05), (y + 0.10, 2.24)]
            for p, q in zip(ring, ring[1:]):
                b.bar((X(3.11), p[0], p[1]), (X(3.11), q[0], q[1]), 0.08, 0.08,
                      STEEL, up=(1, 0, 0))


def exo_rails(b):
    b.part = "HexPerimeterExoRails"
    top = 2.625  # rail centre; 0.15 section puts the top at 2.70
    for s in (-1, 1):
        x = s * 2.90
        path = [(x, -5.02, 2.44), (x, -4.55, top), (x, 4.40, top), (x, 4.95, 2.44)]
        for p, q in zip(path, path[1:]):
            b.bar(p, q, 0.15, 0.15, EXO, up=(1, 0, 0))
        b.bar((x, -0.1, 2.42), (x, -0.1, top), 0.15, 0.17, EXO, up=(1, 0, 0))
        for y in (-5.05, -0.1, 4.98):
            b.box(x - 0.12, x + 0.13 * 1.0, y - 0.21, y + 0.21, 2.42, 2.50, STEEL)
            for dy in (-0.11, 0.11):
                b.bolt((x + s * 0.12, y + dy, 2.46), (s, 0, 0), r=0.04, h=0.02)
        b.box(x - 0.09, x + 0.09, 5.00, 5.20, 2.42, 2.70, EXO)      # corner post
    path = [(-2.45, 5.32, 2.42), (-1.95, 5.32, 2.63), (1.95, 5.32, 2.63), (2.45, 5.32, 2.42)]
    for p, q in zip(path, path[1:]):
        b.bar(p, q, 0.14, 0.14, EXO, up=(0, 1, 0))


def tailgate(b):
    b.part = "ReinforcedArmoredTailgate"
    b.box(-2.96, 2.96, -5.52, -5.38, 0.44, 2.42, ARMOR)
    for x in (-1.9, -1.15, -0.4, 0.4, 1.15, 1.9):                    # inner ribs
        b.box(x - 0.16, x + 0.16, -5.38, -5.32, 0.75, 2.20, ARMOR)

    def plate(xz):
        b.plate([(x, -5.52, z) for x, z in xz], (0, -1, 0), 0.06, CERAMIC, chamfer=0.09)

    for s in (-1, 1):
        plate([(s * 2.70, 2.25), (s * 1.70, 2.25), (s * 1.05, 1.50), (s * 1.05, 1.36),
               (s * 1.70, 0.64), (s * 2.70, 0.64)])
    plate([(-1.35, 2.25), (1.35, 2.25), (0.80, 1.73), (-0.80, 1.73)])
    plate([(-0.80, 1.17), (0.80, 1.17), (1.35, 0.64), (-1.35, 0.64)])
    for s in (-1, 1):
        # top over-centre latches
        b.box(s * 2.62, s * 2.86, -5.62, -5.52, 1.92, 2.30, STEEL)
        b.box(s * 1.90, s * 2.72, -5.64, -5.58, 2.05, 2.17, EXO)
        b.cyl((s * 2.62, -5.60, 2.11), (0, 0, 1), 0.06, 0.34, 6, STEEL)
        # bottom hinges
        b.box(s * 1.38 - 0.11, s * 1.38 + 0.11, -5.62, -5.52, 0.44, 0.90, EXO)
        b.cyl((s * 1.38, -5.58, 0.44), (1, 0, 0), 0.08, 0.55, 8, STEEL)


def drawbar(b):
    b.part = "ReinforcedVFrameDrawbar"
    z = -0.15
    for s in (-1, 1):
        b.bar((s * 2.05, 5.05, z), (s * 0.20, 8.15, z), 0.36, 0.36, EXO)
        b.box(s * 1.80, s * 2.35, 4.90, 5.50, -0.38, 0.10, EXO)     # root gusset
    b.box(-1.20, 1.20, 6.42, 6.66, -0.28, -0.04, EXO)
    b.part = "CouplerHead"
    b.box(-0.36, 0.36, 7.90, 8.45, -0.40, 0.14, STEEL)
    for s in (-1, 1):
        for y in (8.02, 8.33):
            b.bolt((s * 0.36, y, z), (s, 0, 0), r=0.08, h=0.05)
    b.prism([(-0.22, 8.45), (0.22, 8.45), (0.20, 8.72), (-0.20, 8.72)],
            "z", -0.29, -0.01, STEEL)
    b.cyl((0, 8.80, -0.15), (0, 0, 1), 0.28, 0.30, 16, STEEL)
    profile = [(0.21, 0.00), (0.18, 0.11), (0.11, 0.18)]           # ball dome
    ring = lambda r, h: [(r * math.cos(t), 8.80 + r * math.sin(t), h)
                         for t in (2 * math.pi * i / 12 for i in range(12))]
    for (r0, h0), (r1, h1) in zip(profile, profile[1:]):
        b.loft(ring(r0, h0), ring(r1, h1), STEEL, cap_a=False,
               cap_b=(r1, h1) == profile[-1])
    for p, q in (((8.00, 0.12), (8.12, 0.38)), ((8.12, 0.38), (8.55, 0.40)),
                 ((8.55, 0.40), (8.62, 0.26))):
        b.bar((0, p[0], p[1]), (0, q[0], q[1]), 0.14, 0.09, EXO, up=(1, 0, 0))


def wheel_cowls(b):
    b.part = "ArmoredWheelArchCowlsLR"
    # (y offset from axle, z) pairs: underside and top of the trapezoid arch
    inner = [(2.10, 0.42), (0.95, 1.75), (-0.95, 1.75), (-2.10, 0.42)]
    outer = [(2.45, 0.42), (1.08, 1.99), (-1.08, 1.99), (-2.45, 0.42)]
    for s in (-1, 1):
        def section(i):
            (yi, zi), (yo, zo) = inner[i], outer[i]
            ym, zm = yi + (yo - yi) * 0.6, zi + (zo - zi) * 0.6
            return [(s * 2.86, WHEEL_Y + yi, zi), (s * 3.50, WHEEL_Y + yi, zi),
                    (s * 3.50, WHEEL_Y + ym, zm), (s * 3.34, WHEEL_Y + yo, zo),
                    (s * 2.86, WHEEL_Y + yo, zo)]
        for i in range(3):
            b.loft(section(i), section(i + 1), EXO)
        # diamond step ahead of the arch
        y0 = WHEEL_Y + 2.30
        b.prism([(s * 2.86, y0), (s * 3.42, y0), (s * 3.42, y0 + 1.55),
                 (s * 3.18, y0 + 1.80), (s * 2.86, y0 + 1.80)], "z", 0.16, 0.34, EXO)
        for i in range(2):
            for j in range(6):
                cx, cy = s * (3.00 + i * 0.26), y0 + 0.22 + j * 0.26
                a, c = (0.09, 0.03) if (i + j) % 2 else (0.03, 0.09)
                v = [(cx - a, cy, 0.34), (cx, cy - c, 0.34), (cx + a, cy, 0.34),
                     (cx, cy + c, 0.34), (cx, cy, 0.37)]
                b.solid(v, [[0, 1, 4], [1, 2, 4], [2, 3, 4], [3, 0, 4]], STEEL,
                        recalc=False)


def rear_bumper(b):
    b.part = "ArmoredRearBumper"
    b.prism([(-3.00, 0.36), (3.00, 0.36), (3.00, -0.05), (1.75, -0.32), (1.20, -0.32),
             (0.90, -0.05), (-0.90, -0.05), (-1.20, -0.32), (-1.75, -0.32),
             (-3.00, -0.05)], "y", -5.62, -5.30, EXO)
    for s in (-1, 1):                                                # recovery shackles
        x = s * 1.45
        b.box(x - 0.10, x + 0.10, -5.69, -5.60, 0.08, 0.30, STEEL)
        for p, q in (((-0.15, 0.14), (-0.13, -0.14)), ((-0.13, -0.14), (0.13, -0.14)),
                     ((0.13, -0.14), (0.15, 0.14))):
            b.bar((x + p[0], -5.68, p[1]), (x + q[0], -5.68, q[1]), 0.08, 0.08,
                  STEEL, up=(0, 1, 0))
    b.part = "TaillightHousingsLR"
    for s in (-1, 1):
        b.prism([(s * 1.82, 0.20), (s * 3.02, 0.12), (s * 3.02, 0.70), (s * 2.00, 0.70)],
                "y", -5.64, -5.30, ARMOR)
        for x0, x1 in ((2.02, 2.26), (2.28, 2.52), (2.54, 2.84)):    # unlit lenses
            b.box(s * x0, s * x1, -5.68, -5.64, 0.33, 0.57, STEEL)


def build_body(materials):
    b = Builder()
    for fn in (chassis, bed_floor, front_wall, side_walls, exo_rails, tailgate,
               drawbar, wheel_cowls, rear_bumper):
        fn(b)
    return b.make_object("LootTrailer_Body", materials)


# ---------------------------------------------------------------- wheel
def build_wheel(materials):
    """Axis = X, beadlock face on +X, radius 1.65, width 1.10, centred."""
    b = Builder()

    def pol(x, r, a):
        return (x, r * math.cos(a), r * math.sin(a))

    def revolve(profile, n, mat):
        verts = [pol(x, r, 2 * math.pi * i / n) for x, r in profile for i in range(n)]
        faces = []
        for k in range(len(profile) - 1):
            for i in range(n):
                j = (i + 1) % n
                faces.append([k * n + i, k * n + j, (k + 1) * n + j, (k + 1) * n + i])
        b.solid(verts, faces, mat)

    b.part = "Tire"
    revolve([(-0.36, 1.05), (-0.50, 1.25), (-0.42, 1.54),
             (0.42, 1.54), (0.50, 1.25), (0.36, 1.05)], 16, RUBBER)
    N = 12  # multiple of 4 so cardinal lugs hit exact +-1.65 bounds while staying under 1000 tris
    step = 2 * math.pi / N
    # staggered tread lugs; row A has a mid vertex so the OD is exactly 3.30
    for k in range(N):
        for x0, x1, off, mid in ((0.04, 0.55, 0.0, True), (-0.55, -0.04, 0.5, False)):
            c = (k + off) * step
            angs = [c - step * 0.36, c, c + step * 0.36] if mid else \
                   [c - step * 0.36, c + step * 0.36]
            sec = lambda a: [pol(x0, 1.50, a), pol(x1, 1.42, a),
                             pol(x1, 1.56 if x1 > 0.5 else WHEEL_R, a),
                             pol(x0, WHEEL_R if x1 > 0.5 else 1.56, a)]
            for i in range(len(angs) - 1):
                a_ring, b_ring = sec(angs[i]), sec(angs[i + 1])
                # Omit the bottom quad (0-1) buried inside the tire carcass to save 72 hidden tris.
                faces = [[1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]
                if i == 0:
                    faces.append([3, 2, 1, 0])
                if i == len(angs) - 2:
                    faces.append([4, 5, 6, 7])
                b.solid(a_ring + b_ring, faces, RUBBER)

    b.part = "Rim"
    revolve([(-0.36, 1.05), (-0.30, 0.90), (0.20, 0.90), (0.36, 1.05)], 12, EXO)
    revolve([(0.36, 1.05), (0.47, 1.02), (0.47, 0.84), (0.34, 0.80)], 12, STEEL)
    b.cyl((-0.20, 0, 0), (1, 0, 0), 0.93, 0.06, 12, ARMOR)          # inner disc
    for k in range(12):                                             # beadlock bolts
        a = 2 * math.pi * (k + 0.5) / 12
        b.cyl(pol(0.49, 0.93, a), (1, 0, 0), 0.06, 0.05, 4, STEEL, back=False, phase=math.pi / 4)
    for k in range(6):                                              # hex spokes
        a = 2 * math.pi * k / 6
        inner = [pol(0.22, 0.28, a - 0.42), pol(0.22, 0.86, a - 0.19),
                 pol(0.22, 0.86, a + 0.19), pol(0.22, 0.28, a + 0.42)]
        outer = [(0.34, p[1], p[2]) for p in inner]
        b.loft(inner, outer, EXO, cap_a=False)
    b.cyl((0.34, 0, 0), (1, 0, 0), 0.40, 0.14, 6, EXO, back=False)
    b.cyl((0.46, 0, 0), (1, 0, 0), 0.19, 0.14, 8, STEEL, r2=0.14, back=False)
    for k in range(6):
        a = 2 * math.pi * (k + 0.5) / 6
        b.cyl(pol(0.43, 0.29, a), (1, 0, 0), 0.05, 0.05, 6, STEEL, back=False)
    return b.make_object("LootTrailer_Wheel", materials)


# ---------------------------------------------------------------- checks
def triangles(ob):
    me = ob.data
    part_names = [g.name for g in ob.vertex_groups]
    for p in me.polygons:
        groups = None
        for v in p.vertices:
            g = {e.group for e in me.vertices[v].groups}
            groups = g if groups is None else groups & g
        yield ([np.array(me.vertices[v].co) for v in p.vertices],
               {part_names[i] for i in groups})


def tri_hits_box(tri, lo, hi):
    """Separating-axis triangle/AABB test (touching does not count)."""
    c, h = (lo + hi) / 2, (hi - lo) / 2
    v = [p - c for p in tri]
    axes = list(np.eye(3))
    edges = [v[1] - v[0], v[2] - v[1], v[0] - v[2]]
    axes.append(np.cross(edges[0], edges[1]))
    axes += [np.cross(a, e) for a in np.eye(3) for e in edges]
    for a in axes:
        if np.dot(a, a) < 1e-12:
            continue
        d = [np.dot(a, p) for p in v]
        r = np.dot(np.abs(a), h)
        if min(d) >= r or max(d) <= -r:
            return False
    return True


def wheel_clearance(ob, samples=24):
    """Smallest radial gap between body and tyre envelope over the up-travel."""
    bary = np.array([(i, j, samples - i - j) for i in range(samples + 1)
                     for j in range(samples + 1 - i)]) / samples
    best = 99.0
    inner = WHEEL_X - WHEEL_W / 2
    for tri, parts in triangles(ob):
        if "TrailerChassisFrame" in parts and max(abs(p[0]) for p in tri) <= inner + 1e-3:
            continue  # axle stub meets the hub by design
        pts = bary @ np.array(tri)
        pts = pts[np.abs(pts[:, 0]) > inner + 1e-4]
        if not len(pts):
            continue
        z = np.clip(pts[:, 2], WHEEL_Z, WHEEL_Z + SUSPENSION_UP)
        gap = np.hypot(pts[:, 1] - WHEEL_Y, pts[:, 2] - z) - WHEEL_R
        best = min(best, float(gap.min()))
    return best


def bounds(ob):
    co = np.array([v.co for v in ob.data.vertices])
    return co.min(0), co.max(0)


def metrics(body, wheel):
    out = {"blender_version": bpy.app.version_string}
    for key, ob in (("body", body), ("wheel", wheel)):
        lo, hi = bounds(ob)
        size = hi - lo
        out[key] = {
            "triangles": len(ob.data.polygons),
            "bounds_min_blender": [round(float(v), 4) for v in lo],
            "bounds_max_blender": [round(float(v), 4) for v in hi],
            "size_roblox_xyz": [round(float(size[i]), 4) for i in (0, 2, 1)],
        }
    lo, hi = np.array(CARGO_MIN), np.array(CARGO_MAX)
    out["cargo_volume_intrusions"] = sum(
        tri_hits_box(t, lo + 1e-4, hi - 1e-4) for t, _ in triangles(body))
    out["wheel_min_gap_studs_over_travel"] = round(wheel_clearance(body), 3)
    out["assumed_suspension_up_travel"] = SUSPENSION_UP
    out["wheel_inner_face_side_gap_studs"] = round(WHEEL_X - WHEEL_W / 2 - 2.86, 3)
    out["attachments_roblox"] = ATTACH_ROBLOX
    out["checks"] = {
        "body_tris_2800_4800": 2800 <= out["body"]["triangles"] <= 4800,
        "wheel_tris_650_1000": 650 <= out["wheel"]["triangles"] <= 1000,
        "body_size_7.0x3.4x14.8": bool(np.allclose(
            out["body"]["size_roblox_xyz"], (7.0, 3.4, 14.8), atol=0.02)),
        "wheel_size_1.1x3.3x3.3": bool(np.allclose(
            out["wheel"]["size_roblox_xyz"], (1.1, 3.3, 3.3), atol=0.002)),
        "cargo_bay_clear": out["cargo_volume_intrusions"] == 0,
        "wheels_clear": out["wheel_min_gap_studs_over_travel"] > 0,
    }
    with open(os.path.join(OUT, "LootTrailer_metrics.json"), "w") as f:
        json.dump(out, f, indent=2)
    return out


# ---------------------------------------------------------------- export
def export_glb(ob, filename):
    saved = None
    if SINGLE_MATERIAL_GLB:
        me = ob.data
        saved = (list(me.materials), [p.material_index for p in me.polygons])
        atlas = saved[0][0].copy()
        atlas.name = "LootTrailer_Atlas"
        me.materials.clear()
        me.materials.append(atlas)
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, filename), export_format="GLB",
                              use_selection=True, export_apply=True, export_yup=True)
    if saved:
        me.materials.clear()
        for m in saved[0]:
            me.materials.append(m)
        me.polygons.foreach_set("material_index", saved[1])


# ---------------------------------------------------------------- preview
def flat_material(name, rgb):
    m = bpy.data.materials.new(name)
    if m.node_tree is None:
        m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*srgb_to_linear(rgb), 1)
    bsdf.inputs["Roughness"].default_value = 0.8
    return m


def preview_scene(wheel):
    temp = []
    scene = bpy.context.scene
    for name in ("WheelMountAtt_TL", "WheelMountAtt_TR"):
        o = wheel.copy()
        o.name = "Preview_" + name
        o.location = rbx_to_bl(ATTACH_ROBLOX[name])
        if name.endswith("TL"):
            o.rotation_euler.z = math.pi
        scene.collection.objects.link(o)
        temp.append(o)
    # blocky R15-proportioned dummy (~5.2 studs) standing on the wheel ground plane
    skin = flat_material("DummyMat", (0.86, 0.62, 0.24))
    g, dx, dy = WHEEL_Z - WHEEL_R, -4.6, -7.0
    for cx, cz, sx, sy, sz in ((-0.5, 1.0, 0.92, 0.9, 2.0), (0.5, 1.0, 0.92, 0.9, 2.0),
                               (0, 3.0, 2.0, 1.0, 1.96), (-1.5, 3.0, 0.92, 0.9, 1.96),
                               (1.5, 3.0, 0.92, 0.9, 1.96), (0, 4.62, 1.2, 1.2, 1.2)):
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1)
        bmesh.ops.scale(bm, vec=(sx, sy, sz), verts=bm.verts)
        bmesh.ops.translate(bm, vec=(dx + cx, dy, g + cz), verts=bm.verts)
        me = bpy.data.meshes.new("R15Dummy")
        bm.to_mesh(me)
        bm.free()
        me.materials.append(skin)
        o = bpy.data.objects.new("Preview_R15Dummy", me)
        scene.collection.objects.link(o)
        temp.append(o)
    return temp


def render_turnaround(body, wheel):
    scene = bpy.context.scene
    temp = preview_scene(wheel)
    wheel.hide_render = True
    scene.render.engine = "BLENDER_EEVEE"
    W, H = 1280, 800
    scene.render.resolution_x, scene.render.resolution_y = W, H
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("PreviewWorld")
    scene.world = world
    if world.node_tree is None:
        world.use_nodes = True
    nt = world.node_tree
    bg = next(n for n in nt.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.55, 0.57, 0.60, 1)
    bg.inputs["Strength"].default_value = 1.0
    # camera rays see a flat light grey so the black armour reads
    out = next(n for n in nt.nodes if n.type == "OUTPUT_WORLD")
    back = nt.nodes.new("ShaderNodeBackground")
    back.inputs["Color"].default_value = (0.36, 0.36, 0.36, 1)
    path = nt.nodes.new("ShaderNodeLightPath")
    mix = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(path.outputs["Is Camera Ray"], mix.inputs["Fac"])
    nt.links.new(bg.outputs[0], mix.inputs[1])
    nt.links.new(back.outputs[0], mix.inputs[2])
    nt.links.new(mix.outputs[0], out.inputs["Surface"])
    for name, energy, rot in (("Key", 3.5, (38, -28, 0)), ("Fill", 1.6, (62, 50, 0)),
                              ("Rim", 2.0, (-55, 15, 0))):
        light = bpy.data.lights.new(name, "SUN")
        light.energy = energy
        o = bpy.data.objects.new(name, light)
        o.rotation_euler = [math.radians(a) for a in rot]
        scene.collection.objects.link(o)
        temp.append(o)
    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.type = "ORTHO"
    cam = bpy.data.objects.new("PreviewCam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    temp.append(cam)
    bpy.context.view_layer.update()
    corners = [o.matrix_world @ Vector(c)
               for o in [body] + [t for t in temp if t.type == "MESH"]
               for c in ([v.co for v in o.data.vertices])]

    # top-left front, top-right left side, bottom-left rear, bottom-right 3/4
    views = [(0, 1, 0.0), (-1, 0, 0.0), (0, -1, 0.0), (-0.75, 0.85, 0.75)]
    tiles = []
    for i, d in enumerate(views):
        d = Vector(d).normalized()
        q = (-d).to_track_quat("-Z", "Y")
        right, up = q @ Vector((1, 0, 0)), q @ Vector((0, 1, 0))
        us, vs = [p.dot(right) for p in corners], [p.dot(up) for p in corners]
        centre = right * (max(us) + min(us)) / 2 + up * (max(vs) + min(vs)) / 2
        cam.location = centre + d * 60
        cam.rotation_euler = q.to_euler()
        cam_data.ortho_scale = 1.10 * max(max(us) - min(us), (max(vs) - min(vs)) * W / H)
        scene.render.filepath = os.path.join(OUT, f"_view{i}.png")
        bpy.ops.render.render(write_still=True)
        img = bpy.data.images.load(scene.render.filepath)
        px = np.empty(W * H * 4, np.float32)
        img.pixels.foreach_get(px)
        tiles.append(px.reshape(H, W, 4)[..., :3].copy())
        bpy.data.images.remove(img)
        os.remove(scene.render.filepath)
    sheet = np.concatenate((np.concatenate(tiles[2:], 1),      # image rows are bottom-up
                            np.concatenate(tiles[:2], 1)), 0)
    img = save_image("preview_loot_trailer", sheet)
    bpy.data.images.remove(img)
    for o in temp:
        bpy.data.objects.remove(o)
    wheel.hide_render = False


# ---------------------------------------------------------------- main
def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    maps = build_atlas()
    materials = [make_material(*m, maps) for m in MATS]
    body = build_body(materials)
    wheel = build_wheel(materials)
    for ob in (body, wheel):  # geometry is authored in place: transforms are identity
        assert ob.location.length == 0 and tuple(ob.scale) == (1, 1, 1)

    report = metrics(body, wheel)
    export_glb(body, "LootTrailer_Body.glb")
    export_glb(wheel, "LootTrailer_Wheel.glb")
    render_turnaround(body, wheel)

    for name, pos in ATTACH_ROBLOX.items():
        e = bpy.data.objects.new(name, None)
        e.location = rbx_to_bl(pos)
        e.empty_display_size = 0.25
        bpy.context.scene.collection.objects.link(e)
    wheel.hide_set(True)  # parked at the origin; hidden so the .blend reads cleanly
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "LootTrailer.blend"))
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
