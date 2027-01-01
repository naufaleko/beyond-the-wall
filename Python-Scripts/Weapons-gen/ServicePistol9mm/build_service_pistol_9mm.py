"""
ServicePistol9mm - Roblox R15 game prop builder for Blender 5.2 (bpy, bmesh, mathutils, numpy).

    blender -b --factory-startup --python build_service_pistol_9mm.py -- [options]
    python build_service_pistol_9mm.py [options]        # with the `bpy` wheel

Options
    --no-render    skip the EEVEE turnaround
    --fit-bounds   stretch height so bounds are exactly [0.34, 1.32, 1.68]
                   (default keeps the drawing's side proportions: height ~1.214)
    --yaw180       rotate the GLB exports 180 deg, if your importer lands the muzzle on +Z

All outlines are traced from the orthographic left view, in "reference pixels"
(u to the right = toward the rear, v down). See P() for the mapping to studs.
"""
import json
import math
import os
import sys

import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector
from mathutils.geometry import tessellate_polygon

HERE = os.path.dirname(os.path.abspath(__file__))
TEX_DIR = os.path.join(HERE, "textures")
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
RENDER = "--no-render" not in ARGS
FIT_BOUNDS = "--fit-bounds" in ARGS
YAW180 = "--yaw180" in ARGS

TARGET_BOUNDS = (0.34, 1.32, 1.68)          # Roblox X, Y(up), Z(length)
U_TIP, U_REAR = 55.0, 1790.0                # muzzle tip / grip heel
V_TOP, V_BOT, V_BORE = 68.0, 1322.0, 225.0  # sight top / mag floor / bore axis
S = TARGET_BOUNDS[2] / (U_REAR - U_TIP)     # studs per reference pixel
SZ = TARGET_BOUNDS[1] / (V_BOT - V_TOP) if FIT_BOUNDS else S
U0 = U_TIP + 1.32 / S                       # Handle origin: 1.32 behind muzzle
V0 = V_BORE + 0.54 / SZ                     # and 0.54 below the bore


def P(u, v):
    """Reference pixel -> Blender (y, z)."""
    return ((U0 - u) * S, (V0 - v) * SZ)


# name: (hex, metallic, roughness)
MATS = {
    "MatteBlackMetal":     ("#1C1E22", 0.85, 0.62),
    "DarkCharcoalPolymer": ("#24272D", 0.05, 0.65),
    "DarkGunmetal":        ("#2B2F36", 0.90, 0.48),
    "WovenBlackLeather":   ("#16171A", 0.00, 0.85),
    "DarkBrushedSteel":    ("#5A606B", 0.95, 0.35),
}
MI = {n: i for i, n in enumerate(MATS)}
METAL, POLY, GUN, LEATHER, STEEL = (MI[n] for n in MATS)
PARTS = ["LowerFrame", "LeatherPistolGrip", "TriggerGuard", "Trigger", "SlideUpper",
         "CeramicTopRidge", "BarrelInner", "IronSights", "DetachableMag9mm"]


def hex_rgb(h):
    return np.array([int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)], np.float32)


def lin(c):
    return tuple(float(((x + 0.055) / 1.055) ** 2.4 if x > 0.04045 else x / 12.92) for x in c)


# --------------------------------------------------------------------------- geometry
class Part:
    def __init__(self):
        self.bm = bmesh.new()

    def add(self, verts, faces, mat):
        """Append one solid; fix its winding."""
        tmp = bmesh.new()
        vs = [tmp.verts.new(v) for v in verts]
        for f in faces:
            try:
                tmp.faces.new([vs[i] for i in f]).material_index = mat
            except ValueError:
                pass
        bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
        tmp.verts.index_update()
        new = [self.bm.verts.new(v.co) for v in tmp.verts]
        for f in tmp.faces:
            self.bm.faces.new([new[v.index] for v in f.verts]).material_index = f.material_index
        tmp.free()


def inset(poly, dist):
    """Miter offset of a CCW polygon toward its inside; dist[i] belongs to edge i -> i+1."""
    out, n = [], len(poly)
    for i in range(n):
        a, b, c = Vector(poly[i - 1]), Vector(poly[i]), Vector(poly[(i + 1) % n])
        e1, e2 = (b - a).normalized(), (c - b).normalized()
        n1, n2 = Vector((-e1.y, e1.x)), Vector((-e2.y, e2.x))
        d1, d2 = dist[i - 1], dist[i]
        det = n1.x * n2.y - n1.y * n2.x
        if abs(det) < 0.2:                       # nearly straight corner
            o = (n1 + n2).normalized() * max(d1, d2)
        else:
            o = Vector(((d1 * n2.y - d2 * n1.y) / det, (n1.x * d2 - n2.x * d1) / det))
        limit = 1.8 * max(d1, d2)
        if o.length > limit:
            o *= limit / o.length
        out.append(tuple(b + o))
    return out


def prism(part, pts, half, mat, bevel=0.0, x=0.0, flat_u=(), flat_v=(), back=True):
    """Extrude a side-view outline along X, with a 45 deg chamfer on both faces.
    Edges lying on flat_u / flat_v get no chamfer (joins between pieces).
    back=False drops the cap buried inside the parent surface (decals on one side)."""
    pts = list(pts)
    poly = [P(*p) for p in pts]
    area = sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(poly, poly[1:] + poly[:1]))
    if area < 0:
        poly.reverse()
        pts.reverse()
    n = len(poly)
    if bevel > 0:
        dist = []
        for i in range(n):
            (ua, va), (ub, vb) = pts[i], pts[(i + 1) % n]
            flat = (ua == ub and ua in flat_u) or (va == vb and va in flat_v)
            dist.append(0.0 if flat else bevel)
        small = inset(poly, dist)
        rings = [(x - half, small), (x - half + bevel, poly), (x + half - bevel, poly), (x + half, small)]
    else:
        rings = [(x - half, poly), (x + half, poly)]
    verts = [(rx, y, z) for rx, r in rings for y, z in r]
    faces = []
    for k in range(len(rings) - 1):
        for i in range(n):
            j = (i + 1) % n
            faces.append((k * n + i, k * n + j, (k + 1) * n + j, (k + 1) * n + i))
    caps = [0, len(rings) - 1]
    if not back:
        caps.remove(0 if x > 0 else len(rings) - 1)
    for k in caps:
        ring = [Vector((y, z, 0)) for y, z in rings[k][1]]
        for tri in tessellate_polygon([ring]):
            faces.append(tuple(k * n + i for i in tri))
    part.add(verts, faces, mat)


def box(part, u0, v0, u1, v1, half, mat, x=0.0, bevel=0.0, **kw):
    prism(part, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)], half, mat, bevel, x, **kw)


def tube(part, u_front, u_back, v, x, radius, mat, sides=8, bore=0.0, depth=0.0):
    """Cylinder along Y; optional recessed bore on the front face."""
    y0, z = P(u_front, v)
    y1, _ = P(u_back, v)
    ang = [2 * math.pi * (i + 0.5) / sides for i in range(sides)]

    def ring(y, r):
        return [(x + r * math.cos(a), y, z + r * math.sin(a)) for a in ang]

    rings = [ring(y1, radius), ring(y0, radius)]
    if bore:
        rings += [ring(y0, bore), ring(y0 - depth, bore)]
    verts = [p for r in rings for p in r]
    faces = [tuple((k * sides + i, k * sides + (i + 1) % sides,
                    (k + 1) * sides + (i + 1) % sides, (k + 1) * sides + i))
             for k in range(len(rings) - 1) for i in range(sides)]
    faces.append(tuple(range(sides)))
    faces.append(tuple(range((len(rings) - 1) * sides, len(rings) * sides)))
    part.add(verts, faces, mat)


def disc(part, u, v, x0, x1, r, mat, sides=5):
    """Pin / button cylinder along X."""
    y, z = P(u, v)
    ang = [2 * math.pi * i / sides for i in range(sides)]
    verts = [(xx, y + r * math.cos(a), z + r * math.sin(a)) for xx in (x0, x1) for a in ang]
    faces = [(i, (i + 1) % sides, sides + (i + 1) % sides, sides + i) for i in range(sides)]
    faces += [tuple(range(sides)), tuple(range(sides, 2 * sides))]
    part.add(verts, faces, mat)


# Leather wrap rows: (front top v, front bottom v, rear top v, rear bottom v)
BANDS = [(772, 877, 628, 737), (877, 977, 737, 848), (977, 1078, 848, 955), (1078, 1185, 955, 1064)]
FRONT_V, FRONT_U = [700, 780, 880, 975, 1080, 1190], [1150, 1172, 1200, 1228, 1262, 1300]
BACK_V, BACK_U = [620, 700, 800, 900, 1000, 1080, 1190], [1586, 1610, 1655, 1700, 1740, 1765, 1787]


def band_loop(band, frac, x_half, pad):
    """One 12-point ring of a wrap row. frac: 0 = top edge, 1 = bottom edge."""
    vf = band[0] + (band[1] - band[0]) * frac
    vb = band[2] + (band[3] - band[2]) * frac
    # (front->back parameter t, side factor)
    loop = [(0.0, -.45), (.06, -.9), (.28, -1), (.72, -1), (.94, -.9), (1.0, -.45),
            (1.0, .45), (.94, .9), (.72, 1), (.28, 1), (.06, .9), (0.0, .45)]
    out = []
    for t, side in loop:
        v = vf + (vb - vf) * t
        uf = float(np.interp(v, FRONT_V, FRONT_U)) - pad
        ub = float(np.interp(v, BACK_V, BACK_U)) + pad * 0.3
        y, z = P(uf + (ub - uf) * t, v)
        out.append((side * x_half, y, z))
    return out


def build_parts():
    p = {n: Part() for n in PARTS}
    frame, grip, guard, trig = p["LowerFrame"], p["LeatherPistolGrip"], p["TriggerGuard"], p["Trigger"]
    slide, ridge, barrel = p["SlideUpper"], p["CeramicTopRidge"], p["BarrelInner"]
    sights, mag = p["IronSights"], p["DetachableMag9mm"]

    # ---- LowerFrame: dust cover, rail teeth, beavertail, grip core
    prism(frame, [
        (85, 341), (1690, 341), (1757, 388), (1740, 420), (1652, 446), (1597, 492), (1570, 548),
        (1568, 600), (1610, 700), (1655, 800), (1700, 900), (1740, 1000), (1765, 1075), (1762, 1110),
        (1790, 1192), (1735, 1242), (1312, 1245), (1298, 1222), (1312, 1180), (1262, 1070),
        (1205, 920), (1180, 785), (1150, 700), (1096, 605), (1086, 556), (1047, 505),
        (310, 497), (306, 478), (270, 478), (266, 497), (218, 497), (214, 478),
        (178, 478), (174, 497), (120, 497), (92, 470)], 0.122, POLY, 0.016)
    for side in (-1, 1):
        # accessory rail lips and the raised nose of the dust cover
        box(frame, 135, 364, 480, 406, 0.005, POLY, x=side * 0.124)
        prism(frame, [(98, 424), (462, 424), (486, 470), (98, 470)], 0.006, POLY, x=side * 0.125)
        # takedown lever
        prism(frame, [(760, 366), (805, 348), (874, 352), (902, 458), (860, 476), (790, 462)],
              0.006, POLY, x=side * 0.124)
        for u, v in ((985, 378), (956, 442), (1525, 597)):
            disc(frame, u, v, side * 0.118, side * 0.127, 0.015, METAL)
    # left: slide stop + its guard ledge + mag release
    box(frame, 1166, 345, 1272, 405, 0.010, METAL, x=-0.127)
    prism(frame, [(1134, 406), (1160, 406), (1176, 420), (1268, 420), (1284, 406), (1302, 406),
                  (1290, 444), (1148, 444)], 0.006, POLY, x=-0.124)
    prism(frame, [(1148, 664), (1194, 648), (1222, 722), (1176, 736)], 0.011, POLY, x=-0.128)
    # right: flat mag-release plate
    prism(frame, [(1164, 634), (1276, 672), (1256, 732), (1146, 694)], 0.006, POLY, x=0.125)
    # guide rod nose under the muzzle
    tube(frame, 68, 96, 379, 0.0, 0.034, METAL)

    # ---- TriggerGuard
    prism(guard, [
        (606, 498), (706, 500), (700, 560), (702, 672), (722, 712), (768, 733), (990, 735),
        (1048, 720), (1085, 672), (1096, 605), (1150, 700), (1180, 785), (1130, 749), (1076, 757),
        (1000, 778), (668, 766), (641, 746), (642, 525)], 0.098, POLY, 0.008)

    # ---- Trigger (blade, safety tongue, rear spur)
    prism(trig, [(940, 502), (1006, 502), (1046, 506), (1074, 566), (1012, 610), (996, 650), (952, 694), (914, 716),
                 (896, 708), (934, 650), (950, 598), (944, 550)], 0.030, GUN, 0.006)
    prism(trig, [(872, 678), (922, 612), (948, 590), (954, 604), (934, 650), (894, 694)], 0.009, METAL)
    prism(trig, [(1000, 592), (1072, 578), (1064, 604), (1004, 628)], 0.018, GUN)

    # ---- SlideUpper (split around the ejection port, which is open on the right)
    W = 0.117
    prism(slide, [(85, 130), (100, 117), (730, 117), (730, 340), (92, 340), (85, 330)], W, METAL, 0.024, flat_u=(730,))
    box(slide, 730, 243, 1003, 340, W, METAL, bevel=0.024, flat_u=(730, 1003), flat_v=(243,))
    box(slide, 730, 150, 1003, 243, 0.030, METAL, x=-0.087, bevel=0.024, flat_u=(730, 1003), flat_v=(243,))
    prism(slide, [(1003, 118), (1642, 118), (1668, 155), (1700, 290), (1716, 322), (1692, 340),
                  (1003, 340)], W, METAL, 0.024, flat_u=(1003,))
    for side in (-1, 1):
        for i in range(6):                                   # rear cocking serrations
            u = 1272 + 52 * i
            prism(slide, [(u, 164), (u + 24, 164), (u + 86, 332), (u + 62, 332)],
                  0.005, METAL, x=side * (W + 0.001), back=False)
        # angled front flank facet
        prism(slide, [(103, 128), (282, 128), (458, 268), (590, 268), (660, 334), (250, 334),
                      (200, 272), (103, 272)], 0.004, METAL, x=side * W)
    prism(slide, [(985, 298), (1058, 203), (1246, 203), (1270, 298), (1258, 306), (996, 306)],
          0.004, GUN, x=-W)                                  # left window panel
    box(slide, 1012, 178, 1182, 226, 0.006, GUN, x=W)        # right extractor

    # ---- CeramicTopRidge
    prism(ridge, [(1122, 108), (1466, 108), (1452, 124), (1136, 124)], 0.088, GUN, 0.008)

    # ---- BarrelInner: chamber block in the port and the muzzle crown
    prism(barrel, [(732, 125), (1001, 128), (1001, 246), (732, 246)], 0.084, STEEL, 0.012, x=0.026)
    tube(barrel, U_TIP, 120, V_BORE, 0.0, 0.066, STEEL, sides=12, bore=0.040, depth=0.055)

    # ---- IronSights
    prism(sights, [(118, 119), (136, 76), (210, 72), (234, 119)], 0.020, METAL, 0.004)
    prism(sights, [(1488, 120), (1500, 96), (1610, 96), (1622, 120)], 0.092, METAL, 0.006)
    for side in (-1, 1):
        prism(sights, [(1505, 98), (1527, 70), (1594, V_TOP), (1606, 98)], 0.030, METAL, x=side * 0.048)

    # ---- DetachableMag9mm: hidden body, neck, floor plate
    prism(mag, [(1236, 700), (1470, 690), (1668, 1244), (1344, 1244)], 0.080, METAL, 0.008)
    box(mag, 1368, 1238, 1668, 1266, 0.092, METAL)
    prism(mag, [(1327, 1264), (1690, 1264), (1699, 1280), (1699, 1310), (1686, V_BOT),
                (1338, V_BOT), (1325, 1308), (1325, 1278)], 0.128, POLY, 0.014)

    # ---- LeatherPistolGrip: four braided rows (weave detail lives in the textures)
    for band in BANDS:
        rings = [band_loop(band, 0.015, 0.128, 0), band_loop(band, 0.26, 0.170, 11),
                 band_loop(band, 0.74, 0.170, 11), band_loop(band, 0.985, 0.128, 0)]
        verts = [q for r in rings for q in r]
        n = len(rings[0])
        faces = [(k * n + i, k * n + (i + 1) % n, (k + 1) * n + (i + 1) % n, (k + 1) * n + i)
                 for k in range(3) for i in range(n)]
        # open ends sit inside the grip core, so no caps are needed
        grip.add(verts, faces, LEATHER)
    return p


def make_materials():
    mats = []
    for name, (hx, met, rough) in MATS.items():
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*lin(hex_rgb(hx)), 1)
        b.inputs["Metallic"].default_value = met
        b.inputs["Roughness"].default_value = rough
        b.inputs["Emission Strength"].default_value = 0.0
        mats.append(m)
    return mats


def make_objects(parts, mats):
    col = bpy.data.collections.new("ServicePistol9mm")
    bpy.context.scene.collection.children.link(col)
    objs = {}
    for name, part in parts.items():
        bmesh.ops.triangulate(part.bm, faces=part.bm.faces)
        me = bpy.data.meshes.new(name)
        part.bm.to_mesh(me)
        part.bm.free()
        for m in mats:
            me.materials.append(m)
        ob = bpy.data.objects.new(name, me)
        col.objects.link(ob)
        objs[name] = ob
    return objs, col


def select_only(obs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]


def unwrap(obs):
    select_only(obs)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.004, area_weight=0.0)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(margin=0.004, rotate=True)
    bpy.ops.object.mode_set(mode="OBJECT")


# --------------------------------------------------------------------------- textures
def rasterize(obs, size):
    """Per-texel 3D position, face normal and material id, straight from the UVs."""
    pos = np.zeros((size, size, 3), np.float32)
    nor = np.zeros((size, size, 3), np.float32)
    mid = np.full((size, size), -1, np.int8)
    for ob in obs:
        me = ob.data
        uvs = me.uv_layers.active.data
        for poly in me.polygons:
            t = np.array([uvs[i].uv for i in poly.loop_indices], np.float64) * size - 0.5
            q = np.array([me.vertices[i].co for i in poly.vertices], np.float64)
            lo = np.maximum(np.floor(t.min(0)).astype(int) - 1, 0)
            hi = np.minimum(np.ceil(t.max(0)).astype(int) + 1, size - 1)
            d = (t[1, 1] - t[2, 1]) * (t[0, 0] - t[2, 0]) + (t[2, 0] - t[1, 0]) * (t[0, 1] - t[2, 1])
            if abs(d) < 1e-9 or np.any(hi < lo):
                continue
            gx, gy = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1))
            a = ((t[1, 1] - t[2, 1]) * (gx - t[2, 0]) + (t[2, 0] - t[1, 0]) * (gy - t[2, 1])) / d
            b = ((t[2, 1] - t[0, 1]) * (gx - t[2, 0]) + (t[0, 0] - t[2, 0]) * (gy - t[2, 1])) / d
            c = 1 - a - b
            m = (a >= -0.02) & (b >= -0.02) & (c >= -0.02)
            w = np.stack([a[m], b[m], c[m]], 1)
            pos[gy[m], gx[m]] = w @ q
            nor[gy[m], gx[m]] = poly.normal
            mid[gy[m], gx[m]] = poly.material_index
    return pos, nor, mid


def dilate(img, mask, steps=8):
    img, mask = img.copy(), mask.copy()
    for _ in range(steps):
        for shift, axis in ((1, 0), (-1, 0), (1, 1), (-1, 1)):
            m = np.roll(mask, shift, axis) & ~mask
            img[m] = np.roll(img, shift, axis)[m]
            mask |= m
    return img


def seg_dist(u, v, line):
    d = np.full(u.shape, 1e9, np.float32)
    for (ax, ay), (bx, by) in zip(line, line[1:]):
        dx, dy = bx - ax, by - ay
        t = np.clip(((u - ax) * dx + (v - ay) * dy) / (dx * dx + dy * dy), 0, 1)
        d = np.minimum(d, np.hypot(u - ax - t * dx, v - ay - t * dy))
    return d


def rrect(u0, v0, u1, v1, c=10):
    return [(u0 + c, v0), (u1 - c, v0), (u1, v0 + c), (u1, v1 - c), (u1 - c, v1), (u0 + c, v1),
            (u0, v1 - c), (u0, v0 + c), (u0 + c, v0)]


# Engraved lines of the drawing: (side or 0 for both, polyline in reference pixels)
LINES = [
    (0, [(282, 119), (455, 200), (1050, 200)]), (0, [(103, 130), (282, 128), (455, 268), (590, 270), (662, 336)]),
    (0, [(455, 268), (940, 268), (1050, 175), (1270, 175)]), (0, [(103, 196), (140, 160), (282, 128)]),
    (-1, rrect(972, 205, 1272, 310, 24)),
    (1, [(1190, 165), (1010, 165), (985, 205), (1012, 228), (1180, 228)]),
    (1, rrect(770, 243, 1270, 308, 20)),
    (0, [(95, 352), (480, 352), (505, 400), (505, 470)]), (0, [(96, 414), (480, 414)]),
    (0, [(530, 362), (760, 432)]), (0, [(520, 440), (770, 452), (830, 476), (1090, 488), (1180, 560)]),
    (-1, [(1110, 475), (1390, 478), (1440, 560), (1345, 600), (1210, 620), (1300, 628)]),
    (1, rrect(1140, 392, 1480, 443, 16)), (1, [(1400, 478), (1150, 480), (1105, 560), (1215, 610), (1330, 628)]),
    (1, rrect(1262, 645, 1465, 700, 14)),
    (-1, [(1470, 640), (1300, 690), (1255, 750)]),
    (0, rrect(1400, 1100, 1665, 1212, 16)), (0, [(1620, 390), (1540, 470), (1520, 560)]),
    (-1, [(805, 380), (822, 450)]), (1, [(832, 380), (815, 450)]),
    (0, [(760, 366), (805, 348), (874, 352), (902, 458), (860, 476), (790, 462), (760, 366)]),
    (-1, [(1148, 664), (1194, 648), (1222, 722), (1176, 736), (1148, 664)]),
    (1, [(1164, 634), (1276, 672), (1256, 732), (1146, 694), (1164, 634)]),
    (-1, [(1166, 345), (1272, 345), (1272, 405), (1166, 405), (1166, 345)]),
]
# two trigger pins
LINES += [(0, [(u + 7 * math.cos(a * math.pi / 4), v + 7 * math.sin(a * math.pi / 4)) for a in range(9)])
          for u, v in ((985, 550), (976, 609))]
# cocking serrations: dark slot behind each raised rib
LINES += [(0, [(1272 + 52 * i + 40, 170), (1272 + 52 * i + 100, 330)]) for i in range(6)]
# Short ribbed pads: (side, u0, u1, v rows)
RIBS = [(-1, 1155, 1215, range(668, 728, 13)), (-1, 1172, 1265, range(362, 400, 11)),
        (0, 642, 668, range(580, 690, 14)), (0, 1720, 1765, range(1120, 1180, 14))]


def braid(u, v, x, y_u):
    """Return (height 0..1, inside-row mask) for the woven leather."""
    u_eff = u + np.abs(x) / S * 0.35
    t = np.clip((u - np.interp(v, FRONT_V, FRONT_U)) /
                np.maximum(np.interp(v, BACK_V, BACK_U) - np.interp(v, FRONT_V, FRONT_U), 1), 0, 1)
    h = np.zeros(u.shape, np.float32)
    inside = np.zeros(u.shape, bool)
    for a, b, c, d in BANDS:
        top, bot = a + (c - a) * t, b + (d - b) * t
        k = (v - top) / (bot - top)
        m = (k >= 0) & (k < 1)
        half = np.abs(k - 0.5) * 2                       # 0 at centre line, 1 at row edge
        phase = ((u_eff + half * 74 + np.where(k < 0.5, 0, 33)) / 66) % 1.0
        strand = np.sin(np.pi * phase) ** 0.6            # rounded strand, narrow dark gap
        strand *= np.clip(k * (1 - k) * 7, 0, 1) ** 0.5
        strand *= np.clip(np.abs(k - 0.5 - 0.07 * np.sin(2 * np.pi * phase)) * 16, 0.2, 1)
        strand *= 0.85 + 0.15 * np.sin(phase * np.pi * 6) ** 2   # leather fibre
        h[m] = strand[m]
        inside |= m
    return h, inside


def paint(obs, size=1024):
    pos, nor, mid = rasterize(obs, size)
    mask = mid >= 0
    x, y, z = pos[..., 0], pos[..., 1], pos[..., 2]
    u, v = U0 - y / S, V0 - z / SZ
    base = np.zeros((size, size, 3), np.float32)
    rough = np.zeros((size, size), np.float32)
    metal = np.zeros((size, size), np.float32)
    height = np.zeros((size, size), np.float32)
    for i, (hx, met, rg) in enumerate(MATS.values()):
        m = mid == i
        base[m], metal[m], rough[m] = hex_rgb(hx), met, rg

    rng = np.random.default_rng(9)
    grain = rng.random((size, size)).astype(np.float32) - 0.5
    base *= (1 + grain * 0.06)[..., None]
    base[mid == STEEL] *= (1 + 0.05 * np.sin(v[mid == STEEL] * 0.11))[:, None]
    # soft form shading: up-facing bevels lighter, matching the flat-shaded drawing
    base *= (1 + 0.14 * np.clip(nor[..., 2], -0.6, 1) * (mid != LEATHER))[..., None]

    side_face = mask & (np.abs(nor[..., 0]) > 0.7) & (mid != LEATHER)
    for side, line in LINES:
        m = side_face if side == 0 else side_face & (nor[..., 0] * side > 0)
        d = seg_dist(u[m], v[m], line)
        hi = seg_dist(u[m], v[m] - 6, line)
        groove = np.clip(1 - d / 4.5, 0, 1)
        lip = np.clip(1 - hi / 3.5, 0, 1) * (1 - groove)
        base[m] *= (1 - 0.55 * groove + 0.35 * lip)[:, None]
        height[m] -= groove
    for side, u0, u1, rows in RIBS:
        m = side_face if side == 0 else side_face & (nor[..., 0] * side > 0)
        for rv in rows:
            r = m & (u >= u0) & (u <= u1) & (np.abs(v - rv) < 3.5)
            base[r] *= 0.55
            height[r] -= 0.8

    lm = mid == LEATHER
    h, inside = braid(u[lm], v[lm], x[lm], y[lm])
    base[lm] *= (0.30 + 1.40 * h)[:, None]
    rough[lm] -= 0.10 * h
    height[lm] = 2.2 * h

    # normal map from the height field (tangent space, +Y up as Blender / Roblox expect)
    hd = dilate(height, mask, 4)
    hd = (hd * 2 + np.roll(hd, 1, 0) + np.roll(hd, -1, 0) + np.roll(hd, 1, 1) + np.roll(hd, -1, 1)) / 6
    dx = (np.roll(hd, -1, 1) - np.roll(hd, 1, 1)) * 0.9
    dy = (np.roll(hd, -1, 0) - np.roll(hd, 1, 0)) * 0.9
    n = np.stack([-dx, -dy, np.ones_like(dx)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    normal = n * 0.5 + 0.5
    normal[~mask] = (0.5, 0.5, 1)

    out = {"BaseColor": np.clip(dilate(base, mask), 0, 1),
           "Normal": dilate(normal, mask),
           "Roughness": np.clip(dilate(rough, mask), 0, 1),
           "Metallic": np.clip(dilate(metal, mask), 0, 1)}
    return out


def save_png(name, arr, noncolor):
    size = arr.shape[0]
    if arr.ndim == 2:
        arr = np.repeat(arr[..., None], 3, 2)
    img = bpy.data.images.new(name, size, size, alpha=False)
    if noncolor:
        img.colorspace_settings.name = "Non-Color"
    rgba = np.ones((size, size, 4), np.float32)
    rgba[..., :3] = arr
    img.pixels.foreach_set(rgba.ravel())
    img.filepath_raw = os.path.join(TEX_DIR, name + ".png")
    img.file_format = "PNG"
    img.save()
    img.pack()
    return img


def textures(obs, mats):
    os.makedirs(TEX_DIR, exist_ok=True)
    maps = paint(obs)
    imgs = {k: save_png("ServicePistol9mm_" + k, a, k != "BaseColor") for k, a in maps.items()}
    half = maps["BaseColor"].reshape(512, 2, 512, 2, 3).mean((1, 3))
    save_png("ServicePistol9mm_Albedo_512", half, False)
    for m in mats:
        nt = m.node_tree
        b = nt.nodes["Principled BSDF"]
        for key, sock in (("BaseColor", "Base Color"), ("Roughness", "Roughness"), ("Metallic", "Metallic")):
            t = nt.nodes.new("ShaderNodeTexImage")
            t.image = imgs[key]
            nt.links.new(t.outputs["Color"], b.inputs[sock])
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = imgs["Normal"]
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(t.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])


# --------------------------------------------------------------------------- attachments, metrics, export
def rbx(v):
    """Blender (x, y, z) -> Roblox (x, z, -y)."""
    return [round(float(v[0]), 4) + 0.0, round(float(v[2]), 4) + 0.0, round(float(-v[1]), 4) + 0.0]


def rbx_rot(deg):
    """Roblox Orientation (YXZ order) -> Blender rotation matrix."""
    x, y, z = map(math.radians, deg)
    r = Matrix.Rotation(y, 3, "Y") @ Matrix.Rotation(x, 3, "X") @ Matrix.Rotation(z, 3, "Z")
    c = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))     # Blender -> Roblox
    return c.inverted() @ r @ c


def bounds(obs):
    co = np.array([v.co for o in obs for v in o.data.vertices])
    return co.min(0), co.max(0)


def attachments(objs, col):
    tip = np.array([v.co for v in objs["BarrelInner"].data.vertices])
    tip = tip[tip[:, 1] > tip[:, 1].max() - 1e-5]
    muzzle = (tip.max(0) + tip.min(0)) / 2
    ey, ez = P((730 + 1003) / 2, (130 + 243) / 2)
    my, mz = P((1312 + 1735) / 2, 1244)
    pts = {
        "MuzzleAttachment": (Vector(muzzle), (0, 0, 0)),
        "LeftGripAttachment": (Vector((-0.06, 0.22, -0.22)), (0, -18, 6)),
        "MagWellAttachment": (Vector((0, my, mz)), (0, 0, 0)),
        "EjectionAttachment": (Vector((0.117, ey, ez)), (0, 0, 0)),
    }
    empties = []
    for name, (p, rot) in pts.items():
        e = bpy.data.objects.new(name, None)
        e.empty_display_size = 0.08
        e.empty_display_type = "ARROWS"
        e.location = p
        e.rotation_euler = rbx_rot(rot).to_euler()
        col.objects.link(e)
        empties.append(e)
    meta = {n: {"position": rbx(p), "rotDeg": list(r)} for n, (p, r) in pts.items()}
    return empties, meta


# ---- R15 pose (Blender axes, torso-local)
SHOULDER = {"R": Vector((0.834, 0.0, 0.728)), "L": Vector((-0.834, 0.0, 0.728))}
UPPER, FORE, HAND_ATT = 1.066, 1.005, 0.175
HANDLE_POS = Vector((0.16, 1.45, 0.74))           # aim pose used for the reach check / dummy
LEFT_LOCAL = Vector((-0.06, 0.22, -0.22))


def arm(side):
    """Two-bone IK: returns shoulder, elbow, wrist, reach info."""
    s = SHOULDER[side]
    target = HANDLE_POS + (LEFT_LOCAL if side == "L" else Vector((0, 0, 0)))
    wrist = target + (s - target).normalized() * HAND_ATT
    d = wrist - s
    dist = min(d.length, UPPER + FORE - 1e-4)
    a = (UPPER ** 2 - FORE ** 2 + dist ** 2) / (2 * dist)
    h = math.sqrt(max(UPPER ** 2 - a * a, 0))
    axis = d.normalized()
    pole = Vector((0.35 if side == "R" else -0.6, 0, -1))
    pole = (pole - axis * pole.dot(axis)).normalized()
    elbow = s + axis * a + pole * h
    return s, elbow, wrist, {"shoulderToWrist": round(d.length, 4), "maxReach": round(UPPER + FORE, 4),
                             "reachable": d.length <= UPPER + FORE}


def metrics(objs, attach):
    lo, hi = bounds(objs.values())
    size = [round(float(a), 4) for a in (hi - lo)[[0, 2, 1]]]
    tris = {n: len(o.data.polygons) for n, o in objs.items()}
    data = {
        "name": "ServicePistol9mm",
        "units": "Roblox studs, Handle local space (+Y up, -Z forward)",
        "boundsSize": size,
        "targetBounds": list(TARGET_BOUNDS),
        "boundsDelta": [round(s - t, 4) for s, t in zip(size, TARGET_BOUNDS)],
        "boundsMin": rbx((lo[0], hi[1], lo[2])),
        "boundsMax": rbx((hi[0], lo[1], hi[2])),
        "proportionMode": "fit-bounds" if FIT_BOUNDS else "reference-drawing",
        "triangles": {"total": sum(tris.values()), **tris},
        "attachments": attach,
        "toolGrip": {"position": [0.0, -0.22, -0.18]},
        "r15": {"handleInTorsoSpace": rbx(HANDLE_POS), "rightArm": arm("R")[3], "leftArm": arm("L")[3],
                "gripAttachment": {"position": [0, -HAND_ATT, 0], "rotDeg": [-90, 0, 0]}},
        "gltfYaw180": YAW180,
    }
    with open(os.path.join(HERE, "ServicePistol9mm_metrics.json"), "w") as f:
        json.dump(data, f, indent=2)
    return data


def export_glb(path, obs):
    turn = Matrix.Rotation(math.pi, 4, "Z")
    roots = list(obs)
    if YAW180:
        for o in roots:
            if o.type == "MESH":
                o.data.transform(turn)
            else:
                o.matrix_world = turn @ o.matrix_world
        bpy.context.view_layer.update()
    select_only(roots)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True,
                              export_apply=True, export_materials="EXPORT", export_animations=False)
    if YAW180:
        for o in roots:
            if o.type == "MESH":
                o.data.transform(turn)
            else:
                o.matrix_world = turn @ o.matrix_world


# --------------------------------------------------------------------------- render
def flat_mat(name, rgb):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*lin(rgb), 1)
    b.inputs["Roughness"].default_value = 0.8
    return m


def limb(col, name, a, b, w, mat):
    d = b - a
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    bmesh.ops.scale(bm, verts=bm.verts, vec=(w, w, d.length))
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat)
    o = bpy.data.objects.new(name, me)
    o.location = (a + b) / 2
    o.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    col.objects.link(o)
    return o


def dummy(objs):
    col = bpy.data.collections.new("R15_ScaleDummy")
    bpy.context.scene.collection.children.link(col)
    skin, shirt, pants = flat_mat("DummySkin", (.72, .66, .55)), flat_mat("DummyShirt", (.30, .42, .55)), \
        flat_mat("DummyPants", (.25, .30, .26))
    V = Vector
    out = [limb(col, "UpperTorso", V((0, 0, -0.55)), V((0, 0, 1.05)), 1.0, shirt),
           limb(col, "Head", V((0, 0, 1.12)), V((0, 0, 2.2)), 1.05, skin),
           limb(col, "LowerTorso", V((0, 0, -0.95)), V((0, 0, -0.57)), 1.0, pants)]
    out[0].scale.x = 1.2
    out[2].scale.x = 1.2
    for sx in (-0.36, 0.36):
        out.append(limb(col, "Leg", V((sx, 0, -3.0)), V((sx, 0, -0.97)), 0.55, pants))
    for side in "RL":
        s, e, w, _ = arm(side)
        out.append(limb(col, side + "Upper", s, e, 0.42, shirt))
        out.append(limb(col, side + "Fore", e, w, 0.38, skin))
    copies = []
    for o in objs.values():
        c = o.copy()
        c.location = HANDLE_POS
        col.objects.link(c)
        copies.append(c)
    return out + copies


def render(objs, col):
    scn = bpy.context.scene
    scn.render.engine = "BLENDER_EEVEE"
    scn.view_settings.view_transform = "Standard"
    scn.render.film_transparent = True
    scn.render.image_settings.file_format = "PNG"
    scn.render.image_settings.color_mode = "RGBA"
    world = bpy.data.worlds.new("W")
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (*lin((0.62, 0.64, 0.68)), 1)
    bg.inputs["Strength"].default_value = 1.0
    scn.world = world
    cam_data = bpy.data.cameras.new("Cam")
    cam_data.type = "ORTHO"
    cam = bpy.data.objects.new("Cam", cam_data)
    scn.collection.objects.link(cam)
    scn.camera = cam
    suns = []
    for energy, offset in ((2.6, (-0.5, 0.35, 0.8)), (1.2, (0.7, -0.5, 0.45))):
        light = bpy.data.lights.new("Sun", "SUN")
        light.energy = energy
        o = bpy.data.objects.new("Sun", light)
        scn.collection.objects.link(o)
        suns.append((o, Vector(offset).normalized()))

    lo, hi = bounds(objs.values())
    center = Vector(((lo + hi) / 2).tolist())

    def shot(direction, target, scale, w, h, up="Z"):
        d = Vector(direction).normalized()
        cam.location = target + d * 12
        if up == "Y_side":                      # top view, muzzle to the left
            cam.rotation_euler = (0, 0, -math.pi / 2)
        else:
            cam.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
        rot = cam.rotation_euler.to_matrix()
        for sun, off in suns:                   # lights follow the camera
            sun.rotation_euler = (rot @ off).to_track_quat("Z", "Y").to_euler()
        cam_data.ortho_scale = scale
        scn.render.resolution_x, scn.render.resolution_y = w, h
        tmp = os.path.join(HERE, "_view.png")
        scn.render.filepath = tmp
        bpy.ops.render.render(write_still=True)
        img = bpy.data.images.load(tmp)
        px = np.empty(w * h * 4, np.float32)
        img.pixels.foreach_get(px)
        bpy.data.images.remove(img)
        os.remove(tmp)
        return px.reshape(h, w, 4)

    W, H = 1100, 850
    sheet = np.ones((H * 2, W * 2, 4), np.float32)
    sheet[..., :3] = 0.512

    def over(img, x, y):                        # (x, y) = lower-left corner
        h, w = img.shape[:2]
        a = img[..., 3:]
        sheet[y:y + h, x:x + w, :3] = img[..., :3] * a + sheet[y:y + h, x:x + w, :3] * (1 - a)

    over(shot((-1, 0, 0), center, 1.86, W, H), 0, H)                      # left
    over(shot((1, 0, 0), center, 1.86, W, H), W, H)                       # right
    over(shot((0, 0, 1), center, 1.86, W, H, up="Y_side"), 0, 0)          # top
    over(shot((-0.72, 0.62, 0.34), center, 2.05, W, H), W, 0)             # 3/4
    extra = dummy(objs)
    for o in col.objects:
        o.hide_render = True
    over(shot((-0.75, 0.6, 0.28), Vector((0, 0.5, -0.3)), 5.6, 300, 360), W + 4, 0)
    for o in col.objects:
        o.hide_render = False
    for o in extra:
        bpy.data.objects.remove(o)
    sheet[H - 2:H + 1, :, :3] = 0.38
    sheet[:, W - 2:W + 1, :3] = 0.38
    img = bpy.data.images.new("preview", W * 2, H * 2, alpha=False)
    img.pixels.foreach_set(sheet.ravel())
    img.filepath_raw = os.path.join(HERE, "preview_service_pistol_9mm.png")
    img.file_format = "PNG"
    img.save()


# --------------------------------------------------------------------------- main
def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = "NONE"
    mats = make_materials()
    objs, col = make_objects(build_parts(), mats)
    meshes = list(objs.values())
    unwrap(meshes)
    textures(meshes, mats)
    empties, attach = attachments(objs, col)
    bpy.context.view_layer.update()
    data = metrics(objs, attach)

    export_glb(os.path.join(HERE, "ServicePistol9mm.glb"), meshes + empties)
    export_glb(os.path.join(HERE, "Mag_ServicePistol9mm.glb"), [objs["DetachableMag9mm"]])
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "ServicePistol9mm.blend"), compress=True)

    print("BOUNDS", data["boundsSize"], "TRIS", data["triangles"]["total"])
    if not 1300 <= data["triangles"]["total"] <= 1800:
        print("WARNING: triangle count outside 1300-1800")
    if RENDER:
        render(objs, col)


main()
