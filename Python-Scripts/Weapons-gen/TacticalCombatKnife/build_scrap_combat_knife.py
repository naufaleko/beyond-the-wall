"""ScrapCombatKnife - headless Blender 5.2 builder (bpy, bmesh, mathutils, numpy only).

    blender --background --python build_scrap_combat_knife.py -- [--fit reference|bounds] [--separate] [--no-render]
    python build_scrap_combat_knife.py [same flags]        # with the `bpy` pip module

Every dimension below is in PIXELS of the orthographic reference (2576 x 1449 space):
    u = image x in the left-hand view, v = image y (down), x = half-thickness seen in view 2.
Blender: +Y = cutting edge, +Z = blade tip, +X = right.  Roblox = (X, Z, -Y).

--fit reference (default): one uniform scale, total length 1.85 studs, drawn proportions kept
                           (size ~[0.22, 1.85, 0.46], tip ~1.39 above the grip).
--fit bounds:              per-axis scale to exactly [0.20, 1.85, 0.36] (squeezes the width).
"""
import argparse
import json
import math
import sys
from pathlib import Path

import bpy  # must precede bmesh/mathutils under the pip module
import bmesh
import numpy as np
from mathutils import Matrix, Vector
from mathutils.geometry import tessellate_polygon

WEAPON_ID = "ScrapCombatKnife"
OUT = Path(__file__).resolve().parent

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
ap = argparse.ArgumentParser()
ap.add_argument("--fit", choices=("reference", "bounds"), default="reference")
ap.add_argument("--separate", action="store_true", help="export six objects instead of one mesh")
ap.add_argument("--no-render", action="store_true")
ARGS, _ = ap.parse_known_args(argv)

# ---------------------------------------------------------------- reference frame
U0, V0 = 342.0, 1049.0              # knife axis, centre of the leather grip (= origin)
V_TIP, V_BOTTOM = 75.0, 1376.0
TARGET = (0.20, 1.85, 0.36)         # Roblox X, Y, Z
S = TARGET[1] / (V_BOTTOM - V_TIP)
if ARGS.fit == "reference":
    SX = SY = SZ = S
else:
    SX, SY, SZ = TARGET[0] / 152.0, TARGET[2] / 323.0, S


def P(u, v, x=0.0):
    return Vector((x * SX, (U0 - u) * SY, (V0 - v) * SZ))


PARTS = ["LeatherHandle", "PommelRing", "HexCrossguard",
         "ClipPointBlade", "CuttingBevel", "CeramicSpineRidges"]
HANDLE, POMMEL, GUARD, BLADE, BEVEL, RIDGE = range(6)

MATERIALS = {  # name: (hex, metallic, roughness)
    "MatteBlackMetal": ("#1C1E22", 0.85, 0.62),
    "DarkCharcoalCeramic": ("#24272D", 0.05, 0.58),
    "DarkGunmetal": ("#2B2F36", 0.90, 0.48),
    "WovenBlackLeather": ("#16171A", 0.00, 0.85),
    "DarkBrushedSteel": ("#5A606B", 0.95, 0.35),
}
PART_MAT = ["WovenBlackLeather", "DarkGunmetal", "DarkGunmetal",
            "MatteBlackMetal", "DarkBrushedSteel", "DarkCharcoalCeramic"]


# ---------------------------------------------------------------- mesh helpers
class Builder:
    def __init__(self):
        self.bm = bmesh.new()
        self.part = self.bm.faces.layers.int.new("part")

    def v(self, co):
        return self.bm.verts.new(co)

    def face(self, verts, part):
        unique = list(dict.fromkeys(verts))
        if len(unique) < 3:
            return
        f = self.bm.faces.get(unique) or self.bm.faces.new(unique)
        f[self.part] = part

    def loft(self, rings, part, cap_start=True, cap_end=True):
        """Bridge closed rings of equal length (lists of Vector)."""
        vr = [[self.v(c) for c in r] for r in rings]
        n = len(vr[0])
        for a, b in zip(vr, vr[1:]):
            for i in range(n):
                j = (i + 1) % n
                self.face([a[i], a[j], b[j], b[i]], part)
        for on, ring in ((cap_start, vr[0]), (cap_end, vr[-1])):
            if on:
                for tri in tessellate_polygon([[v.co for v in ring]]):
                    self.face([ring[i] for i in tri], part)


def inset_polygon(pts, d):
    """Mitred 2D inset of a simple polygon given as [(u, v), ...]."""
    n = len(pts)
    area = sum(pts[i][0] * pts[(i + 1) % n][1] - pts[(i + 1) % n][0] * pts[i][1] for i in range(n))
    sign = 1.0 if area > 0 else -1.0
    out = []
    for i in range(n):
        p0, p1, p2 = Vector(pts[i - 1]), Vector(pts[i]), Vector(pts[(i + 1) % n])
        e0, e1 = (p1 - p0).normalized(), (p2 - p1).normalized()
        n0 = Vector((-e0.y, e0.x)) * sign
        n1 = Vector((-e1.y, e1.x)) * sign
        m = (n0 + n1) / max(1.0 + n0.dot(n1), 0.35)
        out.append(tuple(p1 + m * d))
    return out


def interp(table, v):
    a = np.array(table, dtype=float)
    return float(np.interp(v, a[:, 0], a[:, 1]))


# ---------------------------------------------------------------- traced profiles  (v, u)
EDGE = [(75, 370), (107, 337), (150, 303), (200, 277), (247, 257), (287, 245), (327, 239),
        (377, 237), (443, 241), (560, 253), (620, 250), (677, 245), (726, 236)]
GRIND = [(75, 370), (103, 365), (127, 343), (167, 317), (217, 290), (260, 270), (320, 255),
         (427, 253), (560, 264), (643, 258), (720, 252), (730, 249)]
SWEDGE = [(75, 370), (127, 363), (187, 358), (240, 357), (277, 367), (327, 380),
          (377, 397), (430, 421)]
SPINE = [(75, 370), (103, 370.5), (143, 372), (193, 377), (240, 383), (280, 393),
         (323, 403), (353, 413), (380, 422), (808, 422)]
RICASSO = [(730, 249), (743, 258), (760, 267), (775, 268), (808, 268)]

# blade stations: v, outer-edge u, grind u, swedge u, spine u
STATIONS = [75, 107, 150, 200, 260, 327, 380, 430, 560, 660, 726]

RIDGE_OUTLINE = [  # (u, v) comb plate, clockwise from its peak
    (373, 375), (393, 423), (400, 432), (433, 460), (433, 502), (392, 475), (392, 498),
    (433, 527), (433, 565), (392, 538), (392, 562), (433, 588), (433, 640), (392, 613),
    (392, 637), (433, 663), (433, 705), (392, 678), (392, 702), (433, 730), (433, 789),
    (420, 782), (370, 743), (370, 727), (351, 710), (351, 655), (370, 640), (370, 623),
    (351, 607), (351, 557), (370, 543), (370, 515), (351, 498), (351, 395)]

GUARD_PLAN = [(29, 161.5), (76, 91), (76, -91), (29, -161.5),   # (x, u - U0)
              (-29, -161.5), (-76, -91), (-76, 91), (-29, 161.5)]

HANDLE_HALF_U = [(880, 66), (912, 64), (950, 67), (1000, 70), (1040, 71), (1100, 68.5),
                 (1150, 65), (1186, 63.5), (1190, 66), (1218, 65)]


def blade_half_thickness(v):
    return 17.0 if v >= 235 else max(17.0 * ((v - V_TIP) / 160.0) ** 0.75, 0.0)


# ---------------------------------------------------------------- parts
def build_blade(b):
    rows = []
    for v in STATIONS:
        t = blade_half_thickness(v)
        ue = interp(EDGE, v)
        ug = interp(GRIND, v) if v < 726 else 249.0
        vg = v if v < 726 else 730.0
        uw = interp(SWEDGE, v) if v <= 430 else interp(SPINE, v)
        us = interp(SPINE, v)
        ts = t * 0.3 if v < 430 else t
        row = {
            "edge": b.v(P(ue, v)),
            "g+": b.v(P(ug, vg, t)), "g-": b.v(P(ug, vg, -t)),
            "w+": b.v(P(uw, v, t)), "w-": b.v(P(uw, v, -t)),
            "s+": b.v(P(us, v, ts)), "s-": b.v(P(us, v, -ts)),
        }
        rows.append(row)
    for a, c in zip(rows, rows[1:]):
        for k in ("+", "-"):
            b.face([a["g" + k], a["edge"], c["edge"], c["g" + k]], BEVEL)
            b.face([a["g" + k], c["g" + k], c["w" + k], a["w" + k]], BLADE)
            b.face([a["w" + k], c["w" + k], c["s" + k], a["s" + k]], BLADE)
        b.face([a["s+"], c["s+"], c["s-"], a["s-"]], BLADE)
    heel = rows[-1]
    b.face([heel["edge"], heel["g+"], heel["g-"]], BEVEL)          # close the bevel heel
    # ricasso: from the heel down into the crossguard
    prev = (heel["g+"], heel["g-"], heel["s+"], heel["s-"])
    for v, u in RICASSO[1:]:
        cur = (b.v(P(u, v, 17)), b.v(P(u, v, -17)),
               b.v(P(422, v, 17)), b.v(P(422, v, -17)))
        b.face([prev[0], cur[0], cur[2], prev[2]], BLADE)
        b.face([prev[1], prev[3], cur[3], cur[1]], BLADE)
        b.face([prev[0], prev[1], cur[1], cur[0]], BLADE)
        b.face([prev[2], cur[2], cur[3], prev[3]], BLADE)
        prev = cur
    b.face([prev[0], prev[1], prev[3], prev[2]], BLADE)


def build_ridges(b):
    inner = inset_polygon(RIDGE_OUTLINE, 4.5)
    rings = [[P(u, v, x) for u, v in pts] for pts, x in
             ((inner, 28), (RIDGE_OUTLINE, 20), (RIDGE_OUTLINE, -20), (inner, -28))]
    b.loft(rings, RIDGE)


def build_guard(b):
    def ring(v, inset):
        return [P(U0 + du - math.copysign(inset, du), v, x - math.copysign(inset, x))
                for x, du in GUARD_PLAN]
    b.loft([ring(808, 7), ring(815, 0), ring(849, 0), ring(856, 7)], GUARD)

    def collar(v, hu, hx):
        return [P(U0 + du, v, x) for x, du in
                ((hx * .55, hu), (hx, hu * .6), (hx, -hu * .6), (hx * .55, -hu),
                 (-hx * .55, -hu), (-hx, -hu * .6), (-hx, hu * .6), (-hx * .55, hu))]
    b.loft([collar(854, 80, 49), collar(882, 67, 41)], GUARD)


def build_handle(b):
    levels = [880, 912, 946, 981, 1016, 1054, 1094, 1133, 1171, 1188]
    profile = []                                    # (v, groove depth)
    for i, v in enumerate(levels[:-1]):
        profile.append((v, 3.0))
        profile.append(((v + levels[i + 1]) / 2, 0.0))
    profile += [(1188, 3.0), (1192, -0.5), (1219, 0.5)]
    sides = 10
    rings = []
    for v, groove in profile:
        hu = interp(HANDLE_HALF_U, v) - groove
        hx = 45.0 * hu / 68.0
        rings.append([P(U0 + hu * math.cos(2 * math.pi * i / sides), v,
                        hx * math.sin(2 * math.pi * i / sides) / math.sin(2 * math.pi * 3 / sides))
                      for i in range(sides)])
    b.loft(rings, HANDLE)


def build_pommel(b):
    def cap(v, hu, hx):
        return [P(U0 + du, v, x) for x, du in
                ((hx * .5, hu), (hx, hu * .62), (hx, -hu * .62), (hx * .5, -hu),
                 (-hx * .5, -hu), (-hx, -hu * .62), (-hx, hu * .62), (-hx * .5, hu))]
    b.loft([cap(1217, 65, 40), cap(1238, 71, 46), cap(1248, 71, 46), cap(1275, 40, 28)], POMMEL)

    outer = [(249, 1305), (300, 1376), (384, 1376), (434, 1305), (407, 1252), (277, 1252)]
    inner = [(289, 1302), (315, 1341), (369, 1341), (396, 1302), (377, 1267), (307, 1267)]
    o_in, i_out = inset_polygon(outer, 6), inset_polygon(inner, -5)
    loops = [(outer, 15), (o_in, 21.5), (i_out, 21.5), (inner, 15),
             (inner, -15), (i_out, -21.5), (o_in, -21.5), (outer, -15)]
    vl = [[b.v(P(u, v, x)) for u, v in pts] for pts, x in loops]
    for k in range(len(vl)):
        a, c = vl[k], vl[(k + 1) % len(vl)]
        for i in range(6):
            j = (i + 1) % 6
            b.face([a[i], a[j], c[j], c[i]], POMMEL)


# ---------------------------------------------------------------- scene objects
def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def build_knife():
    b = Builder()
    for fn in (build_blade, build_ridges, build_guard, build_handle, build_pommel):
        fn(b)
    bm = b.bm
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-6)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    for f in bm.faces:
        part = f[b.part]
        f.smooth = part == HANDLE
    for e in bm.edges:
        e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(0.0) < math.radians(42)

    me = bpy.data.meshes.new(WEAPON_ID)
    bm.to_mesh(me)
    bm.free()
    mats = list(MATERIALS)
    for name in mats:
        me.materials.append(bpy.data.materials.new(name))
    ids = np.zeros(len(me.polygons), dtype=np.int32)
    me.attributes["part"].data.foreach_get("value", ids)
    for poly, pid in zip(me.polygons, ids):
        poly.material_index = mats.index(PART_MAT[pid])
    obj = bpy.data.objects.new(WEAPON_ID, me)
    bpy.context.collection.objects.link(obj)
    for pid, name in enumerate(PARTS):
        verts = sorted({v for p, i in zip(me.polygons, ids) if i == pid for v in p.vertices})
        obj.vertex_groups.new(name=name).add(verts, 1.0, "REPLACE")
    select_only([obj])
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return obj


def select_only(objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]


def unwrap(obj):
    select_only([obj])
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.006,
                             area_weight=0.0, correct_aspect=True, scale_to_bounds=False)
    bpy.ops.object.mode_set(mode="OBJECT")


# ---------------------------------------------------------------- texture bake (numpy)
def rasterize(obj, size):
    """Per-texel 3D position, normal, tangent frame, part id and distance to hard edges."""
    me = obj.data
    me.calc_tangents()
    uvs = me.uv_layers.active.data
    ids = np.zeros(len(me.polygons), dtype=np.int32)
    me.attributes["part"].data.foreach_get("value", ids)

    edge_faces = {}
    for p in me.polygons:
        for key in p.edge_keys:
            edge_faces.setdefault(key, []).append(p.normal.copy())
    hard = {k for k, n in edge_faces.items()
            if len(n) == 2 and n[0].angle(n[1], 0.0) > math.radians(24)}

    g = {k: np.zeros((size, size, 3)) for k in ("pos", "nrm", "tan", "bit", "fn")}
    g["part"] = np.full((size, size), -1, dtype=np.int32)
    g["edge"] = np.full((size, size), 1e9)
    for p in me.polygons:
        loops = list(p.loop_indices)
        uv = np.array([uvs[i].uv for i in loops]) * size
        co = np.array([me.vertices[me.loops[i].vertex_index].co for i in loops])
        cn = np.array([me.corner_normals[i].vector for i in loops])
        ct = np.array([me.loops[i].tangent for i in loops])
        cb = np.array([me.loops[i].bitangent_sign * me.corner_normals[i].vector.cross(me.loops[i].tangent)
                       for i in loops])
        lo = np.clip(np.floor(uv.min(0)).astype(int) - 1, 0, size - 1)
        hi = np.clip(np.ceil(uv.max(0)).astype(int) + 1, 0, size - 1)
        xs, ys = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1))
        a, b_, c = uv
        den = (b_[1] - c[1]) * (a[0] - c[0]) + (c[0] - b_[0]) * (a[1] - c[1])
        if abs(den) < 1e-9:
            continue
        px, py = xs + 0.5, ys + 0.5
        w0 = ((b_[1] - c[1]) * (px - c[0]) + (c[0] - b_[0]) * (py - c[1])) / den
        w1 = ((c[1] - a[1]) * (px - c[0]) + (a[0] - c[0]) * (py - c[1])) / den
        w = np.stack([w0, w1, 1 - w0 - w1], -1)
        inside = (w >= -0.002).all(-1)
        if not inside.any():
            continue
        yi, xi, w = ys[inside], xs[inside], w[inside]
        pos = w @ co
        g["pos"][yi, xi] = pos
        g["nrm"][yi, xi] = w @ cn
        g["tan"][yi, xi] = w @ ct
        g["bit"][yi, xi] = w @ cb
        g["fn"][yi, xi] = np.array(p.normal)
        g["part"][yi, xi] = ids[p.index]
        dist = np.full(len(pos), 1e9)
        vi = list(p.vertices)
        for i in range(3):
            if tuple(sorted((vi[i], vi[(i + 1) % 3]))) in hard:
                s0 = co[i]
                d = co[(i + 1) % 3] - s0
                t = np.clip((pos - s0) @ d / max(d @ d, 1e-12), 0, 1)
                dist = np.minimum(dist, np.linalg.norm(pos - s0 - t[:, None] * d, axis=1))
        g["edge"][yi, xi] = dist
    me.free_tangents()
    return g


def value_noise(p, seed):
    i = np.floor(p).astype(np.int64)
    f = p - i
    f = f * f * (3 - 2 * f)
    out = 0.0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                h = ((i[:, 0] + dx) * 374761393 + (i[:, 1] + dy) * 668265263
                     + (i[:, 2] + dz) * 1442695041 + seed * 2246822519)
                h = (h ^ (h >> 13)) * 1274126177
                r = ((h ^ (h >> 16)) & 0xFFFF) / 65535.0
                out += (r * (f[:, 0] if dx else 1 - f[:, 0]) * (f[:, 1] if dy else 1 - f[:, 1])
                        * (f[:, 2] if dz else 1 - f[:, 2]))
    return out


def polyline_dist(u, v, pts):
    best = np.full(u.shape, 1e9)
    for (au, av), (bu, bv) in zip(pts, pts[1:]):
        du, dv = bu - au, bv - av
        t = np.clip(((u - au) * du + (v - av) * dv) / (du * du + dv * dv), 0, 1)
        best = np.minimum(best, np.hypot(u - au - t * du, v - av - t * dv))
    return best


def groove(dist, width):
    return np.clip(1.0 - dist / width, 0, 1)


FULLER = [(357, 240), (337, 277), (328, 320), (326, 360), (326, 700), (322, 720),
          (316, 740), (296, 755), (268, 766)]
ENGRAVE = [[(393, 423), (367, 447), (367, 488), (378, 498)],
           [(378, 555), (367, 566), (367, 592), (378, 601)],
           [(378, 655), (367, 666), (367, 703), (383, 723), (383, 752)]]
GUARD_NOTCH = [(292, 816), (305, 832), (380, 832), (393, 816)]


def shade(pos, fn, part):
    """Surface art in reference-pixel space. Returns colour multiplier and height (px)."""
    x, u, v = pos[:, 0] / SX, U0 - pos[:, 1] / SY, V0 - pos[:, 2] / SZ
    mul = np.ones(len(pos))
    height = np.zeros(len(pos))
    face_x = np.abs(fn[:, 0]) > 0.7

    def line(mask, dist, width=2.6, depth=1.6, dark=0.45):
        g_ = groove(dist, width) * mask
        mul[:] *= 1 - (1 - dark) * np.clip(g_ * 1.8, 0, 1)
        height[:] -= depth * g_

    m = (part == BLADE)
    side = m & (np.abs(fn[:, 0]) > 0.5)
    fu = np.interp(v, [p[1] for p in FULLER[:-3]], [p[0] for p in FULLER[:-3]])
    swu = np.interp(v, [p[0] for p in SWEDGE], [p[1] for p in SWEDGE])
    mul[side & (u < fu) & (v < 740)] *= 1.22
    mul[side & (u < fu) & (v < 300 + (u - 257) * 0.49)] *= 1.3
    mul[side & (v < 430) & (u > swu + 0.5)] *= 0.78
    line(side, polyline_dist(u, v, FULLER))

    m = (part == BEVEL)
    mul[m & (v < 300 + (u - 245) * 0.49)] *= 1.55
    brushed = value_noise(np.stack([u * 0.9, v * 0.06, x * 0.2], 1), 7)
    mul[m] *= 0.9 + 0.2 * brushed[m]

    m = (part == RIDGE)
    for pts in ENGRAVE:
        line(m & face_x, polyline_dist(u, v, pts))
    rivet = np.hypot(u - 369, v - 410)
    line(m & face_x, np.maximum(rivet - 3.0, 0), 2.6, 2.0, 0.4)

    m = (part == GUARD)
    line(m & face_x & (v < 857), polyline_dist(u, v, GUARD_NOTCH), 3.0, 2.0)
    du = np.abs(u - U0)
    line(m & face_x & (v < 857), np.abs(du - 91), 1.8, 0.8, 0.55)
    top = m & (fn[:, 2] > 0.8)                        # inset hex border on the top face
    border = np.minimum.reduce([64 - np.abs(x), 148 - du,
                                (64 * 70 + 150 * 47 - np.abs(x) * 70 - du * 47) / 84.3 - 8])
    line(top, np.abs(border), 2.5, 1.2, 0.55)

    m = (part == HANDLE)
    a = np.where(np.abs(fn[:, 0]) >= np.abs(fn[:, 1]), u - U0, x * 1.25)
    w = 37.0
    zig = 17.0 * (2 * np.abs(2 * ((v / w) % 1.0) - 1) - 1)    # over/under interlock
    left = a < zig
    q = np.where(left, (v - 880 - 0.46 * a) / w, (v - 880 + 0.46 * a) / w + 0.5)
    frac = q % 1.0
    d_strap = np.minimum(frac, 1 - frac) * w
    d_cross = np.abs(a - zig) * 0.75
    d = np.minimum(d_strap, d_cross)
    band = v > 1188
    d = np.where(band, np.minimum(np.abs(v - 1190), np.abs(v - 1217)), d)
    bulge = np.sqrt(np.clip(d / 9.0, 0, 1))
    grain = value_noise(np.stack([a * 0.28, v * 0.55, x * 0.28], 1), 3)
    height[m] = (4.5 * bulge + 0.9 * grain)[m]
    mul[m] *= (0.18 + 0.82 * np.clip(d / 3.2, 0, 1))[m]
    mul[m] *= np.where(band, 1.05, np.where(left, 1.28, 0.9))[m]     # separate the two strap sets
    mul[m] *= (0.86 + 0.28 * grain + 0.14 * bulge)[m]

    mul *= 0.96 + 0.08 * value_noise(np.stack([x, u, v], 1) * 0.11, 11)
    return mul, height


def hex_rgb(h):
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (1, 3, 5)])


def dilate(img, filled, steps=12):
    img, filled = img.copy(), filled.copy()
    for _ in range(steps):
        for axis, shift in ((0, 1), (0, -1), (1, 1), (1, -1)):
            src = np.roll(filled, shift, axis) & ~filled
            img[src] = np.roll(img, shift, axis)[src]
            filled |= src
    return img


def save_png(name, rgb, non_color=False):
    h, w = rgb.shape[:2]
    img = bpy.data.images.new(name, w, h, alpha=False)
    if non_color:
        img.colorspace_settings.name = "Non-Color"
    rgba = np.ones((h, w, 4), dtype=np.float32)
    rgba[..., :3] = np.clip(rgb, 0, 1)
    img.pixels.foreach_set(rgba.ravel())
    img.filepath_raw = str(OUT / f"{name}.png")
    img.file_format = "PNG"
    img.save()
    return img


def bake_textures(obj, size=1024):
    g = rasterize(obj, size)
    filled = g["part"] >= 0
    pos, fn, part = g["pos"][filled], g["fn"][filled], g["part"][filled]
    mul, h = shade(pos, fn, part)

    def unit(a):
        return a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-9)

    N, T, B = (unit(g[k][filled]) for k in ("nrm", "tan", "bit"))
    eps = 0.8 * S
    grad = np.stack([(shade(pos + d, fn, part)[1] - shade(pos - d, fn, part)[1]) / (2 * 0.8)
                     for d in np.eye(3) * eps], 1)          # px height per px travelled
    nts = unit(np.stack([-(grad * T).sum(1) * 0.55, -(grad * B).sum(1) * 0.55,
                         np.ones(len(pos))], 1))

    base = np.stack([hex_rgb(MATERIALS[PART_MAT[i]][0]) for i in range(6)])[part]
    metal = np.array([MATERIALS[PART_MAT[i]][1] for i in range(6)])[part]
    rough = np.array([MATERIALS[PART_MAT[i]][2] for i in range(6)])[part]
    wear = groove(g["edge"][filled] / S, 3.2) * (part != HANDLE)     # crisp bevel highlight
    color = base * mul[:, None] * (1 + 0.55 * wear[:, None])
    rough = np.clip(rough - 0.10 * wear, 0, 1)

    def full(values, fill):
        out = np.empty((size, size, 3))
        out[:] = fill
        out[filled] = values if values.ndim == 2 else values[:, None]
        return dilate(out, filled)

    color_map = full(color, hex_rgb("#1C1E22"))
    maps = {
        "color": save_png(f"{WEAPON_ID}_ColorMap", color_map),
        "normal": save_png(f"{WEAPON_ID}_NormalMap", full(nts * 0.5 + 0.5, (0.5, 0.5, 1.0)), True),
        "rough": save_png(f"{WEAPON_ID}_RoughnessMap", full(rough, 0.6), True),
        "metal": save_png(f"{WEAPON_ID}_MetalnessMap", full(metal, 0.0), True),
    }
    half = color_map.reshape(size // 2, 2, size // 2, 2, 3).mean((1, 3))
    save_png(f"{WEAPON_ID}_Albedo_512", half)
    return maps


def wire_material(mat, maps):
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    def tex(key):
        n = nt.nodes.new("ShaderNodeTexImage")
        n.image = maps[key]
        return n.outputs["Color"]

    nt.links.new(tex("color"), bsdf.inputs["Base Color"])
    nt.links.new(tex("rough"), bsdf.inputs["Roughness"])
    nt.links.new(tex("metal"), bsdf.inputs["Metallic"])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(tex("normal"), nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])


# ---------------------------------------------------------------- split / metrics / export
def split_parts(obj):
    out = []
    for pid, name in enumerate(PARTS):
        me = obj.data.copy()
        bm = bmesh.new()
        bm.from_mesh(me)
        layer = bm.faces.layers.int["part"]
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[layer] != pid], context="FACES")
        bm.to_mesh(me)
        bm.free()
        o = bpy.data.objects.new(name, me)
        o.name = me.name = name
        bpy.context.collection.objects.link(o)
        out.append(o)
    bpy.data.objects.remove(obj)
    return out


def roblox(v):
    return [round(v.x, 4) + 0.0, round(v.z, 4) + 0.0, round(-v.y, 4) + 0.0]


def add_attachments():
    points = {
        "Handle": Vector((0, 0, 0)),
        "BladeBaseAttachment": Vector((0, 0, P(U0, 808).z)),
        "BladeTipAttachment": P(370, V_TIP),
    }
    empties = []
    for name, co in points.items():
        e = bpy.data.objects.new(name, None)
        e.location = co
        e.empty_display_size = 0.06
        bpy.context.collection.objects.link(e)
        empties.append(e)
    return empties, points


def write_metrics(objs, points):
    cos = np.array([o.matrix_world @ v.co for o in objs for v in o.data.vertices])
    lo, hi = cos.min(0), cos.max(0)
    size, ctr = hi - lo, Vector((hi + lo) / 2)
    tris = sum(len(o.data.polygons) for o in objs)
    data = {
        "weaponId": WEAPON_ID,
        "verts": sum(len(o.data.vertices) for o in objs),
        "tris": tris,
        "sizeStuds": [round(float(size[i]), 4) for i in (0, 2, 1)],
        "robloxMeshOffsetFromHandle": roblox(ctr),
        "attachments": {k: roblox(v) for k, v in points.items() if k != "Handle"},
        "bladeLengthStuds": round(points["BladeTipAttachment"].z, 4),
        "fitMode": ARGS.fit,
        "targetSizeStuds": list(TARGET),
    }
    (OUT / f"{WEAPON_ID}_metrics.json").write_text(json.dumps(data, indent=2))
    print(json.dumps(data, indent=2))
    if not 700 <= tris <= 1100:
        raise RuntimeError(f"Triangle budget violated: {tris}")
    return data


def export(objs, empties, maps):
    """GLB carries one atlas material so Roblox imports one MeshPart per object."""
    atlas = bpy.data.materials.new(f"{WEAPON_ID}_Atlas")
    wire_material(atlas, maps)
    originals = [[s.material for s in o.material_slots] for o in objs]
    indices = []
    for o in objs:
        idx = np.zeros(len(o.data.polygons), dtype=np.int32)
        o.data.polygons.foreach_get("material_index", idx)
        indices.append(idx)
        o.data.materials.clear()
        o.data.materials.append(atlas)
    select_only(objs + empties)
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"{WEAPON_ID}.glb"), export_format="GLB",
                              use_selection=True, export_yup=True, export_tangents=True,
                              export_apply=True, export_animations=False)
    for o, mats, idx in zip(objs, originals, indices):
        o.data.materials.clear()
        for m in mats:
            o.data.materials.append(m)
        o.data.polygons.foreach_set("material_index", idx)
    bpy.data.materials.remove(atlas)


# ---------------------------------------------------------------- preview render
def flat_material(name, rgb):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*[c ** 2.2 for c in rgb], 1)
    bsdf.inputs["Roughness"].default_value = 0.8
    return mat


def setup_stage():
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.view_settings.view_transform = "Standard"
    scene.render.film_transparent = True            # grey backdrop is composited afterwards
    world = bpy.data.worlds.new("PreviewWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.55, 0.57, 0.6, 1)
    bg.inputs["Strength"].default_value = 0.9
    for name, direction, energy in (("Key", (-1, 0.5, 0.8), 3.0), ("Fill", (-0.6, -0.8, 0.2), 1.4),
                                    ("Rim", (0.7, 0.4, 0.6), 2.0)):
        light = bpy.data.lights.new(name, "SUN")
        light.energy = energy
        o = bpy.data.objects.new(name, light)
        o.rotation_euler = Vector(direction).to_track_quat("Z", "Y").to_euler()
        scene.collection.objects.link(o)
    cam = bpy.data.cameras.new("PreviewCam")
    cam.type = "ORTHO"
    co = bpy.data.objects.new("PreviewCam", cam)
    scene.collection.objects.link(co)
    scene.camera = co
    return scene, co


def render_panel(scene, cam, position, target, ortho, w, h, name):
    cam.location = position
    cam.rotation_euler = (Vector(position) - Vector(target)).to_track_quat("Z", "Y").to_euler()
    cam.data.ortho_scale = ortho
    scene.render.resolution_x, scene.render.resolution_y = w, h
    path = OUT / f"_{name}.png"
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
    img = bpy.data.images.load(str(path))
    px = np.zeros(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(px)
    px = px.reshape(h, w, 4)
    bpy.data.images.remove(img)
    path.unlink()
    return px[..., :3] * px[..., 3:] + 0.53 * (1 - px[..., 3:])


def render_preview(objs):
    scene, cam = setup_stage()
    for o in objs:
        o.hide_render = True
    copies = []

    def instance(matrix):
        for o in objs:
            c = o.copy()
            c.hide_render = False
            c.matrix_world = matrix
            scene.collection.objects.link(c)
            copies.append(c)

    rz = lambda d: Matrix.Rotation(math.radians(d), 4, "Z")
    views = [rz(0), rz(-90), rz(180), Matrix.Rotation(math.radians(-18), 4, "Y") @ rz(-32)]
    zc = P(U0, (V_TIP + V_BOTTOM) / 2).z
    for i, rot in enumerate(views):                 # screen-right is -Y
        offset = Vector((0, (1.5 - i) * 0.72, 0))
        instance(Matrix.Translation(offset + Vector((0, 0, zc))) @ rot @ Matrix.Translation((0, 0, -zc)))
    turn = render_panel(scene, cam, (-10, 0, zc), (0, 0, zc), 2.96, 1600, 1100, "turn")

    for c in copies:
        bpy.data.objects.remove(c)
    copies.clear()

    # R15 block dummy (~5.2 studs), facing +Y, holding the knife in its right hand
    skin, shirt, legs = (flat_material("DummySkin", (0.78, 0.72, 0.6)),
                         flat_material("DummyShirt", (0.3, 0.45, 0.65)),
                         flat_material("DummyLegs", (0.3, 0.33, 0.36)))
    boxes = [("Head", (0, 0, 4.6), (1.2, 1.2, 1.2), skin), ("Torso", (0, 0, 3.0), (2, 1, 2), shirt),
             ("LeftArm", (-1.52, 0, 3.0), (1, 1, 2), skin), ("RightArm", (1.52, 0, 3.0), (1, 1, 2), skin),
             ("LeftLeg", (-0.51, 0, 1.0), (1, 1, 2), legs), ("RightLeg", (0.51, 0, 1.0), (1, 1, 2), legs)]
    dummy = []
    for name, loc, dim, mat in boxes:
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1)
        bmesh.ops.scale(bm, vec=dim, verts=bm.verts)
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.08, segments=2, affect="EDGES")
        me = bpy.data.meshes.new("Dummy" + name)
        bm.to_mesh(me)
        bm.free()
        me.materials.append(mat)
        o = bpy.data.objects.new(me.name, me)
        o.location = loc
        scene.collection.objects.link(o)
        dummy.append(o)
    instance(Matrix.Translation((1.52, 0.5, 2.1)))
    target = Vector((0.2, 0, 2.65))
    scale = render_panel(scene, cam, target + Vector((6, 8, 1.5)), target, 5.8, 800, 1100, "dummy")

    save_png("preview_scrap_combat_knife", np.concatenate([turn, scale], axis=1))
    for o in copies + dummy + [cam] + [x for x in scene.collection.objects if x.type == "LIGHT"]:
        bpy.data.objects.remove(o)
    for o in objs:
        o.hide_render = False


def main():
    reset_scene()
    obj = build_knife()
    unwrap(obj)
    maps = bake_textures(obj)
    for mat in obj.data.materials:
        wire_material(mat, maps)
    empties, points = add_attachments()
    bpy.context.view_layer.update()
    # measure on the welded mesh, before any optional split
    write_metrics([obj], points)
    objs = split_parts(obj) if ARGS.separate else [obj]
    export(objs, empties, maps)
    for img in maps.values():
        img.pack()
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT / f"{WEAPON_ID}.blend"))
    if not ARGS.no_render:
        render_preview(objs)


if __name__ == "__main__":
    main()
