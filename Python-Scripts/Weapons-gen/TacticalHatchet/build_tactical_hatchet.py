"""
TacticalHatchet builder for Blender 5.2 (headless).

    blender -b -P build_tactical_hatchet.py                    # reference proportions
    blender -b -P build_tactical_hatchet.py -- --fit bounds    # force [0.32, 2.35, 0.95]
    add --no-render to skip the preview

Axes: +Y blade/front, +Z up, +X right. 1 unit = 1 stud. Origin = centre of the grip.
Every outline below is traced in pixels of the reference sheet (at 2576 x 1449).
"""
import json
import math
import struct
import sys
import zlib
from pathlib import Path

import bpy  # must precede bmesh when run as the bpy module
import bmesh
import numpy as np
from mathutils import Vector
from mathutils.geometry import tessellate_polygon

HERE = Path(__file__).resolve().parent
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
WEAPON_ID = "TacticalHatchet"

# "reference": uniform scale, silhouette matches the sheet (about 0.23 x 2.35 x 1.37 studs)
# "bounds":    non-uniform scale to exactly TARGET_SIZE (narrower head, thicker body)
FIT_MODE = ARGS[ARGS.index("--fit") + 1] if "--fit" in ARGS else "reference"
RENDER = "--no-render" not in ARGS
SINGLE_MATERIAL_GLB = True    # True: collapse to one slot in the GLB (all slots share one atlas)

TARGET_SIZE = (0.32, 2.35, 0.95)   # Roblox X, Y(up), Z
BLADE_LENGTH_STUDS = 2.15          # gameplay value from the spec, recorded as given
SPEC_ATTACH = {"BladeBaseAttachment": (0.0, 1.35, 0.0),
               "BladeTipAttachment": (0.0, 2.15, -0.45)}

# Pixel datum: grip centre, and the drawing's top and bottom extremes
U0, V0 = 854.0, 992.0
V_TOP, V_BOT = 124.0, 1350.0
S = TARGET_SIZE[1] / (V_BOT - V_TOP)

# name: (hex, metallic, roughness)
MATS = {
    "MatteBlackMetal":     ("#1C1E22", 0.85, 0.62),
    "DarkCharcoalCeramic": ("#24272D", 0.05, 0.58),
    "DarkGunmetal":        ("#2B2F36", 0.90, 0.48),
    "WovenBlackLeather":   ("#16171A", 0.00, 0.85),
    "DarkBrushedSteel":    ("#5A606B", 0.95, 0.35),
}
MAT_NAMES = list(MATS)
BLACK, CERAMIC, GUNMETAL, LEATHER, STEEL = range(5)


def H(x, y):
    """Point in the 2x head close-up -> sheet pixels."""
    return (500 + x / 2, 90 + y / 2)


def G(x, y):
    """Point in the 2x grip close-up -> sheet pixels."""
    return (700 + x / 2, 600 + y / 2)


def P(x, u, v):
    """Half-thickness x (px) and side-view pixel (u, v) -> Blender studs."""
    return Vector((x * S, (u - U0) * S, (V0 - v) * S))


def lerp_table(table, t):
    xs = [r[0] for r in table]
    return [float(np.interp(t, xs, [r[i] for r in table])) for i in range(1, len(table[0]))]


# --------------------------------------------------------------------------- mesh helpers
parts = {}


def add_shell(part, verts, faces, mats):
    """One closed shell. mats is an int or one int per face."""
    bm = parts.setdefault(part, bmesh.new())
    bv = [bm.verts.new(v) for v in verts]
    new = []
    for i, f in enumerate(faces):
        face = bm.faces.new([bv[k] for k in f])
        face.material_index = mats if isinstance(mats, int) else mats[i]
        new.append(face)
    bmesh.ops.recalc_face_normals(bm, faces=new)


def inset(poly, d):
    """Mitred inward offset of a simple 2D polygon."""
    n = len(poly)
    area = sum(poly[i][0] * poly[(i + 1) % n][1] - poly[(i + 1) % n][0] * poly[i][1] for i in range(n))
    sign = 1.0 if area > 0 else -1.0
    out = []
    for i in range(n):
        p = Vector(poly[i])
        e1 = (p - Vector(poly[i - 1])).normalized()
        e2 = (Vector(poly[(i + 1) % n]) - p).normalized()
        n1 = Vector((-e1.y, e1.x)) * sign
        n2 = Vector((-e2.y, e2.x)) * sign
        m = (n1 + n2) / max(1.0 + n1.dot(n2), 0.5)
        out.append(tuple(p + m * d))
    return out


class Builder:
    def __init__(self):
        self.v, self.f, self.m = [], [], []

    def ring(self, x, pts):
        start = len(self.v)
        self.v += [P(x, u, v) for u, v in pts]
        return list(range(start, len(self.v)))

    def band(self, a, b, mat):
        for i in range(len(a)):
            j = (i + 1) % len(a)
            self.f.append((a[i], a[j], b[j], b[i]))
            self.m.append(mat)

    def cap(self, loops2d, rings, mat):
        flat = [i for r in rings for i in r]
        tris = tessellate_polygon([[Vector((u, v, 0)) for u, v in lp] for lp in loops2d])
        for t in tris:
            self.f.append(tuple(flat[k] for k in t))
            self.m.append(mat)


def slab(part, outline, half, chamfer, mat, holes=(), depth=0, floor_mat=BLACK):
    """Symmetric plate, chamfered on both faces, with optional recessed windows on both faces."""
    b = Builder()
    face = inset(outline, chamfer)
    edge_rings = {}
    for s in (1, -1):
        cap_ring = b.ring(s * half, face)
        edge_rings[s] = b.ring(s * (half - chamfer), outline)
        b.band(cap_ring, edge_rings[s], mat)
        hole_rings = []
        for h in holes:
            top = b.ring(s * half, h)
            bottom_pts = inset(h, 5.0)
            bottom = b.ring(s * (half - depth), bottom_pts)
            b.band(top, bottom, mat)
            b.cap([bottom_pts], [bottom], floor_mat)
            hole_rings.append(top)
        b.cap([face, *holes], [cap_ring, *hole_rings], mat)
    b.band(edge_rings[1], edge_rings[-1], mat)
    add_shell(part, b.v, b.f, b.m)


def prism(part, outline, half, mat):
    """Plain solid running through the body so that it shows on both flanks.

    half is one number or one per outline point. One shell for the L/R pair costs
    far fewer triangles than two separately closed pieces.
    """
    hs = half if isinstance(half, (list, tuple)) else [half] * len(outline)
    n = len(outline)
    verts = [P(s * h, u, v) for s in (1, -1) for (u, v), h in zip(outline, hs)]
    tris = tessellate_polygon([[Vector((u, v, 0)) for u, v in outline]])
    faces = [tuple(t) for t in tris] + [tuple(n + k for k in t) for t in tris]
    faces += [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    add_shell(part, verts, faces, mat)


def loft(part, rings, mat, tip=None):
    """Skin equal-length 3D rings; close the ends with an n-gon or a single apex."""
    n = len(rings[0])
    verts = [p for r in rings for p in r]
    faces = []
    for k in range(len(rings) - 1):
        a, c = k * n, (k + 1) * n
        faces += [(a + i, a + (i + 1) % n, c + (i + 1) % n, c + i) for i in range(n)]
    faces.append(tuple(range(n)))
    last = (len(rings) - 1) * n
    if tip is None:
        faces.append(tuple(range(last, last + n)))
    else:
        verts.append(tip)
        faces += [(last + i, last + (i + 1) % n, len(verts) - 1) for i in range(n)]
    add_shell(part, verts, faces, mat)


def oct_ring(left, right, half, fx=0.55, fw=0.55):
    """Eight-sided cross-section spanning two side-view points (may be tilted)."""
    (ul, vl), (ur, vr) = left, right
    out = []
    for x, w in ((half, -fw), (half, fw), (half * fx, 1), (-half * fx, 1),
                 (-half, fw), (-half, -fw), (-half * fx, -1), (half * fx, -1)):
        t = (w + 1) / 2
        out.append(P(x, ul + (ur - ul) * t, vl + (vr - vl) * t))
    return out


# --------------------------------------------------------------------------- parts
def build_head():
    outline = [H(*p) for p in (
        (478, 140), (608, 68), (782, 68), (828, 102), (1025, 68), (1368, 100),
        (1400, 190), (1412, 300), (1370, 548), (1320, 670), (1240, 808),
        (1160, 722), (1140, 632), (1088, 540), (946, 490), (878, 522),
        (838, 585), (846, 730), (878, 782), (836, 1065),
        (625, 1065), (620, 900), (590, 762), (540, 632), (545, 400), (478, 352))]
    windows = [[H(*p) for p in w] for w in (
        ((968, 170), (1005, 133), (1222, 135), (1108, 232)),
        ((1140, 262), (1330, 143), (1346, 385), (1182, 306)),
        ((1080, 455), (1172, 364), (1336, 452), (1272, 690), (1198, 620)))]
    slab("AxeHeadBase", outline, 31, 5, GUNMETAL, holes=windows, depth=9, floor_mat=BLACK)


def build_blade():
    inner = [(1355, 101), (1387, 190), (1399, 300), (1390, 420), (1357, 545), (1307, 665), (1228, 803)]
    outer = [(1475, 68), (1502, 195), (1509, 320), (1492, 450), (1452, 580), (1388, 728), (1301, 906)]
    half = [32, 32, 32, 30, 27, 22, 14]
    verts, faces = [], []
    for (iu, iv), (ou, ov), t in zip(inner, outer, half):
        iu_, iv_ = H(iu, iv)
        ou_, ov_ = H(ou, ov)
        mu, mv = iu_ + (ou_ - iu_) * 0.72, iv_ + (ov_ - iv_) * 0.72
        verts += [P(t, iu_, iv_), P(t * 0.45, mu, mv), P(0, ou_, ov_),
                  P(-t * 0.45, mu, mv), P(-t, iu_, iv_)]
    for k in range(len(inner) - 1):
        a, c = 5 * k, 5 * (k + 1)
        faces += [(a + i, a + (i + 1) % 5, c + (i + 1) % 5, c + i) for i in range(5)]
    faces += [(0, 1, 2, 3, 4), tuple(range(len(verts) - 5, len(verts)))]
    add_shell("FrontBevelEdge", verts, faces, STEEL)


def build_cheeks_and_bolts():
    main = [H(*p) for p in ((510, 185), (622, 120), (765, 120), (862, 190), (1040, 226), (1124, 320),
                            (1030, 440), (866, 466), (752, 336), (596, 372), (512, 318))]
    lower = [[H(*p) for p in q] for q in (
        ((606, 402), (722, 368), (838, 492), (790, 558), (630, 480)),
        ((636, 502), (780, 586), (796, 682), (682, 772), (600, 604)),
        ((690, 812), (800, 712), (834, 792), (806, 1022), (698, 950)))]
    slab("CeramicCheekPlates", main, 58, 11, CERAMIC)
    for q in lower:
        slab("CeramicCheekPlates", q, 44, 5, CERAMIC)
    for (x, y), face_x in (((658, 171), 58), ((566, 255), 58), ((1035, 323), 58),
                           ((695, 420), 44), ((662, 600), 44), ((748, 913), 44)):
        hex_bolt(H(x, y), face_x, 12.0)


bolt_centres = []   # (u, v, radius) for the painted socket ring


def hex_bolt(c, face_x, r):
    bolt_centres.append((c[0], c[1], r))
    pts = [(c[0] + r * math.cos(i * math.pi / 3), c[1] + r * math.sin(i * math.pi / 3)) for i in range(6)]
    prism("HexBolts", pts, face_x + 4, GUNMETAL)


def build_spike():
    cy = 252
    stations = [(505, 68, 23), (442, 70, 23), (402, 105, 30), (250, 80, 24)]   # x, half-height, half-width
    rings = []
    for x, h, w in stations:
        ring = []
        for px, k in ((w, -0.5), (w, 0.5), (0, 1.0), (-w, 0.5), (-w, -0.5), (0, -1.0)):
            u, v = H(x, cy + k * h)
            ring.append(P(px, u, v))
        rings.append(ring)
    loft("RearPrySpike", rings, GUNMETAL, tip=P(0, *H(84, cy)))
    panel = [(256, 254), (298, 224), (378, 222), (378, 284), (298, 282)]
    halves = [lerp_table([(250, 24), (402, 30)], x)[0] + 2.5 for x, _ in panel]
    prism("RearPrySpike", [H(*p) for p in panel], halves, BLACK)


def build_haft():
    # (v, rear u, front u, half-thickness)
    st = [(590, 813, 918, 29), (680, 812, 912, 29), (800, 809, 901, 25),
          (1100, 814, 902, 25), (1215, 819, 942, 27)]
    loft("HaftShaft", [oct_ring((l, v), (r, v), h, 0.6, 0.7) for v, l, r, h in st], BLACK)
    panel = [G(*p) for p in ((252, 48), (294, 80), (392, 345), (250, 278))]
    prism("HaftShaft", panel, 32, GUNMETAL)
    collar = [(800, 750), (820, 746), (917, 791), (911, 824), (896, 824), (797, 783)]
    slab("HaftShaft", collar, 39, 5, GUNMETAL)


# Grip edges: (t, rear u, rear v, front u, front v)
GRIP = [(0.00, 802, 785, 915, 822), (0.20, 796, 866, 911, 893), (0.40, 795, 946, 909, 970),
        (0.60, 798, 1028, 913, 1048), (0.80, 803, 1110, 924, 1112), (1.00, 812, 1197, 938, 1170)]
GRIP_HALF = 43


def build_grip():
    wraps = 8
    rings = []
    for k in range(2 * wraps + 1):
        lu, lv, ru, rv = lerp_table(GRIP, k / (2 * wraps))
        d = 0 if k % 2 else 4.5          # groove / ridge
        rings.append(oct_ring((lu + d, lv), (ru - d, rv), GRIP_HALF - d, 0.68, 0.72))
    loft("LeatherGripWrap", rings, LEATHER)
    # opposing straps that cross the wraps on both flanks
    for i in range(7):
        t = 0.10 + i * 0.128
        a = lerp_table(GRIP, min(t + 0.065, 1))
        c = lerp_table(GRIP, max(t - 0.065, 0))
        p0, p1 = Vector((a[0] + 9, a[1])), Vector((c[2] - 9, c[3]))
        d = (p1 - p0).normalized()
        nrm = Vector((-d.y, d.x)) * 7.5
        prism("LeatherGripWrap", [tuple(p) for p in (p0 + nrm, p1 + nrm, p1 - nrm, p0 - nrm)], 45.5, LEATHER)


def build_pommel():
    neck = [G(*p) for p in ((224, 1205), (462, 1165), (515, 1258), (540, 1320), (240, 1300))]
    prism("PommelCap", neck, 33, BLACK)
    cap = [G(*p) for p in ((218, 1278), (430, 1208), (566, 1306), (566, 1346), (466, 1462),
                           (436, 1462), (220, 1336))]
    window = [G(*p) for p in ((430, 1252), (502, 1330), (442, 1394), (402, 1310))]
    slab("PommelCap", cap, 47, 7, GUNMETAL, holes=[window], depth=8)
    ring_out = [G(*p) for p in ((232, 1332), (440, 1438), (442, 1464), (372, 1500), (246, 1440))]
    ring_in = [G(*p) for p in ((280, 1376), (394, 1436), (362, 1456), (286, 1422))]
    lanyard(ring_out, ring_in)
    hex_bolt(G(298, 1308), 47, 10.0)


def lanyard(outer, hole, half=18):
    """Extruded loop with a true through-hole."""
    b = Builder()
    caps = {}
    for s in (1, -1):
        o, i = b.ring(s * half, outer), b.ring(s * half, hole)
        b.cap([outer, hole], [o, i], GUNMETAL)
        caps[s] = (o, i)
    b.band(caps[1][0], caps[-1][0], GUNMETAL)
    b.band(caps[1][1], caps[-1][1], GUNMETAL)
    add_shell("PommelCap", b.v, b.f, b.m)


# --------------------------------------------------------------------------- textures
def write_png(path, rgb):
    h, w, _ = rgb.shape
    raw = b"".join(b"\x00" + rgb[y].tobytes() for y in range(h))

    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))

    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
                     + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def generate_maps(me, scale, size=1024):
    """Rasterise the UV layout with numpy; returns dict of saved map paths."""
    uv = me.uv_layers.active.data
    mat = np.full((size, size), -1, np.int8)
    pos = np.zeros((size, size, 3), np.float32)
    for poly in me.polygons:
        t = np.array([uv[i].uv[:] for i in poly.loop_indices]) * size
        p = np.array([me.vertices[i].co[:] for i in poly.vertices])
        lo = np.clip(np.floor(t.min(0)).astype(int) - 1, 0, size - 1)
        hi = np.clip(np.ceil(t.max(0)).astype(int) + 1, 0, size - 1)
        xs, ys = np.meshgrid(np.arange(lo[0], hi[0] + 1) + 0.5, np.arange(lo[1], hi[1] + 1) + 0.5)
        den = (t[1, 1] - t[2, 1]) * (t[0, 0] - t[2, 0]) + (t[2, 0] - t[1, 0]) * (t[0, 1] - t[2, 1])
        if abs(den) < 1e-9:
            continue
        a = ((t[1, 1] - t[2, 1]) * (xs - t[2, 0]) + (t[2, 0] - t[1, 0]) * (ys - t[2, 1])) / den
        b = ((t[2, 1] - t[0, 1]) * (xs - t[2, 0]) + (t[0, 0] - t[2, 0]) * (ys - t[2, 1])) / den
        c = 1 - a - b
        inside = (a >= -0.02) & (b >= -0.02) & (c >= -0.02)
        yi, xi = (ys[inside] - 0.5).astype(int), (xs[inside] - 0.5).astype(int)
        mat[yi, xi] = poly.material_index
        pos[yi, xi] = np.stack([a[inside], b[inside], c[inside]], 1) @ p

    filled = mat >= 0
    idx = np.where(filled, mat, 0)
    cols = np.array([[int(MATS[n][0][i:i + 2], 16) for i in (1, 3, 5)] for n in MAT_NAMES], np.float32)
    color = cols[idx]
    metal = np.array([MATS[n][1] for n in MAT_NAMES], np.float32)[idx] * 255
    rough = np.array([MATS[n][2] for n in MAT_NAMES], np.float32)[idx] * 255

    # position back in reference pixels, so detail is independent of FIT_MODE
    ref = pos / np.array(scale, np.float32)
    x, u, v = ref[..., 0] / S, ref[..., 1] / S + U0, V0 - ref[..., 2] / S

    def noise(a, b, c, seed):
        n = np.sin(np.floor(a) * 12.9898 + np.floor(b) * 78.233 + np.floor(c) * 37.719 + seed) * 43758.5453
        return (n - np.floor(n)).astype(np.float32) - 0.5

    height = np.zeros((size, size), np.float32)
    leather = idx == LEATHER
    grain = noise(x / 4, u / 4, v / 4, 1.0)
    color[leather] *= (1 + 0.22 * grain[leather])[:, None]
    height[leather] = grain[leather] * 0.9
    strap = leather & (np.abs(x) > 43.6)                                   # crossing straps read lighter
    color[strap] *= 1.6
    steel = idx == STEEL
    brush = noise(v / 1.6, np.zeros_like(v), np.zeros_like(v), 2.0)      # horizontal brushing
    color[steel] *= (1 + 0.16 * brush[steel])[:, None]
    rough[steel] += 28 * brush[steel]
    color[steel & (np.abs(x) < 10)] *= 1.3                                # honed edge
    for cu, cv, r in bolt_centres:
        d = np.hypot(u - cu, v - cv)
        head = (idx == GUNMETAL) & (np.abs(x) > 40)
        color[head & (d < r * 0.62)] *= 0.55
        color[head & (d < r * 0.30)] *= 1.6

    gy, gx = np.gradient(height)
    nrm = np.stack([-gx, -gy, np.ones_like(gx)], 2)
    nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
    maps = {"Color": color, "Normal": (nrm * 0.5 + 0.5) * 255,
            "Metalness": np.repeat(metal[..., None], 3, 2), "Roughness": np.repeat(rough[..., None], 3, 2)}

    out = {}
    for name, img in maps.items():
        img, done = img.copy(), filled.copy()
        for _ in range(8):                                               # island padding
            for axis, step in ((0, 1), (0, -1), (1, 1), (1, -1)):
                grow = ~done & np.roll(done, step, axis)
                img[grow] = np.roll(img, step, axis)[grow]
                done |= grow
        img[~done] = (128, 128, 255) if name == "Normal" else img[filled].mean(0)
        img8 = np.clip(img + 0.5, 0, 255).astype(np.uint8)[::-1].copy()   # PNG is top-down
        out[name] = HERE / f"{WEAPON_ID}_{name}.png"
        write_png(out[name], img8)
        if name == "Color":
            small = img8.reshape(512, 2, 512, 2, 3).mean((1, 3))
            write_png(HERE / f"{WEAPON_ID}_Albedo_512.png", (small + 0.5).astype(np.uint8))
    return out


def make_materials(obj, maps):
    images = {}
    for name, path in maps.items():
        images[name] = bpy.data.images.load(str(path))
        if name != "Color":
            images[name].colorspace_settings.name = "Non-Color"
        images[name].pack()
    for slot, name in enumerate(MAT_NAMES):
        m = obj.data.materials[slot]
        m.use_nodes = True
        nt = m.node_tree
        bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        for key, sock in (("Color", "Base Color"), ("Metalness", "Metallic"),
                          ("Roughness", "Roughness"), ("Normal", "Normal")):
            tex = nt.nodes.new("ShaderNodeTexImage")
            tex.image = images[key]
            if key == "Normal":
                nm = nt.nodes.new("ShaderNodeNormalMap")
                nt.links.new(tex.outputs["Color"], nm.inputs["Color"])
                nt.links.new(nm.outputs["Normal"], bsdf.inputs[sock])
            else:
                nt.links.new(tex.outputs["Color"], bsdf.inputs[sock])


# --------------------------------------------------------------------------- assembly
def assemble():
    for fn in (build_head, build_blade, build_cheeks_and_bolts, build_spike,
               build_haft, build_grip, build_pommel):
        fn()
    materials = [bpy.data.materials.new(n) for n in MAT_NAMES]
    for m, n in zip(materials, MAT_NAMES):
        rgb = [int(MATS[n][0][i:i + 2], 16) / 255 for i in (1, 3, 5)]
        m.diffuse_color = (*[c ** 2.2 for c in rgb], 1)
    objs = []
    for name, bm in parts.items():
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        me = bpy.data.meshes.new(name)
        bm.to_mesh(me)
        bm.free()
        for m in materials:
            me.materials.append(m)
        o = bpy.data.objects.new(name, me)
        bpy.context.collection.objects.link(o)
        objs.append(o)
    for o in objs:
        # vertex groups keep the part names selectable after joining
        o.vertex_groups.new(name=o.name).add(range(len(o.data.vertices)), 1.0, "REPLACE")
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.name = obj.data.name = WEAPON_ID
    return obj


def apply_fit(obj):
    co = np.array([v.co[:] for v in obj.data.vertices])
    size = co.max(0) - co.min(0)            # Blender X, Y, Z
    if FIT_MODE == "bounds":
        scale = (TARGET_SIZE[0] / size[0], TARGET_SIZE[2] / size[1], TARGET_SIZE[1] / size[2])
    elif FIT_MODE == "reference":
        scale = (TARGET_SIZE[1] / size[2],) * 3
    else:
        raise SystemExit(f"unknown --fit {FIT_MODE!r}")
    for v in obj.data.vertices:
        v.co = Vector((v.co.x * scale[0], v.co.y * scale[1], v.co.z * scale[2]))
    obj.data.update()
    return scale


def unwrap(obj):
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.008)
    bpy.ops.object.mode_set(mode="OBJECT")


def validate(obj):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    stats = {"verts": len(bm.verts), "tris": len(bm.faces),
             "nonManifoldEdges": sum(not e.is_manifold for e in bm.edges),
             "looseVerts": sum(not v.link_faces for v in bm.verts),
             "degenerateFaces": sum(f.calc_area() < 1e-9 for f in bm.faces)}
    bm.free()
    assert stats["nonManifoldEdges"] == 0, stats
    assert stats["looseVerts"] == 0, stats
    assert 900 <= stats["tris"] <= 1400, stats
    return stats


def to_roblox(v):
    return [round(float(v[0]), 4), round(float(v[2]), 4), round(float(-v[1]), 4) + 0.0]


def attachments_and_metrics(obj, scale, stats):
    # Base is the spec value. Tip is the real top cutting corner, so it sits on the mesh.
    tip = P(0, *H(1475, 68))
    points = {"BladeBaseAttachment": Vector((0, -SPEC_ATTACH["BladeBaseAttachment"][2],
                                             SPEC_ATTACH["BladeBaseAttachment"][1])),
              "BladeTipAttachment": Vector((0, tip.y * scale[1], tip.z * scale[2]))}
    empties = []
    for name, loc in points.items():
        e = bpy.data.objects.new(name, None)
        e.empty_display_size = 0.08
        e.location = loc
        bpy.context.collection.objects.link(e)
        e.parent = obj
        empties.append(e)
    co = np.array([v.co[:] for v in obj.data.vertices])
    lo, hi = co.min(0), co.max(0)
    size, centre = hi - lo, (hi + lo) / 2
    data = {
        "weaponId": WEAPON_ID,
        "fitMode": FIT_MODE,
        "verts": stats["verts"],
        "tris": stats["tris"],
        "sizeStuds": [round(float(size[i]), 4) for i in (0, 2, 1)],
        "robloxMeshOffsetFromHandle": to_roblox(centre),
        "bladeLengthStuds": BLADE_LENGTH_STUDS,
        "attachments": {k: to_roblox(p) for k, p in points.items()},
        "specAttachments": {k: list(v) for k, v in SPEC_ATTACH.items()},
    }
    (HERE / f"{WEAPON_ID}_metrics.json").write_text(json.dumps(data, indent=2))
    return data, empties


def export(obj, empties):
    bpy.ops.object.select_all(action="DESELECT")
    for o in (obj, *empties):
        o.select_set(True)
    bpy.context.view_layer.objects.active = obj
    original = list(obj.data.materials)
    indices = [p.material_index for p in obj.data.polygons]
    if SINGLE_MATERIAL_GLB:
        for p in obj.data.polygons:
            p.material_index = 0
        while len(obj.data.materials) > 1:
            obj.data.materials.pop()
    bpy.ops.export_scene.gltf(filepath=str(HERE / f"{WEAPON_ID}.glb"), export_format="GLB",
                              use_selection=True, export_yup=True, export_apply=True)
    if SINGLE_MATERIAL_GLB:
        for m in original[1:]:
            obj.data.materials.append(m)
        for p, i in zip(obj.data.polygons, indices):
            p.material_index = i
    bpy.ops.wm.save_as_mainfile(filepath=str(HERE / f"{WEAPON_ID}.blend"))


# --------------------------------------------------------------------------- preview
def flat_material(name, rgb):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*rgb, 1)
    b.inputs["Roughness"].default_value = 0.8
    return m


def box(name, centre, size, mat):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2])) + Vector(centre)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat)
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    return o


def render_preview(obj):
    """Views: blade-on, right side, spike-on, left side, then an R15-sized holder."""
    scene = bpy.context.scene
    for o in list(scene.collection.all_objects):
        o.hide_render = True
    for y, turn in ((-3.9, -90), (-2.5, 0), (-1.1, 90), (0.3, 180)):
        c = obj.copy()
        scene.collection.objects.link(c)
        c.hide_render = False
        c.location = (0, y, 0)
        c.rotation_euler = (0, 0, math.radians(turn))

    # Blocky R15 proportions (about 5.3 studs), facing +Y, right forearm forward
    skin = flat_material("DummySkin", (0.42, 0.42, 0.45))
    cloth = flat_material("DummyBody", (0.12, 0.14, 0.18))
    base_y = 3.4
    held = obj.copy()
    scene.collection.objects.link(held)
    held.hide_render = False
    held.location = (0, base_y, 0)
    by = base_y - 1.0        # body centre line; hand is 1 stud in front
    box("Hand", (-0.02, base_y - 0.02, 0.0), (0.5, 0.42, 0.34), skin)
    box("LowerArm", (-0.02, by + 0.46, 0.02), (0.62, 0.66, 0.5), skin)
    box("UpperArm", (-0.02, by, 0.55), (0.8, 0.7, 1.2), cloth)
    box("UpperTorso", (-1.45, by, 0.5), (2.0, 1.0, 1.6), cloth)
    box("LowerTorso", (-1.45, by, -0.52), (2.0, 1.0, 0.4), cloth)
    box("Head", (-1.45, by, 1.9), (1.2, 1.2, 1.2), skin)
    for x in (-0.95, -1.95):
        box("Leg", (x, by, -1.72), (0.95, 1.0, 2.0), cloth)

    cam_data = bpy.data.cameras.new("Cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 10.2
    cam = bpy.data.objects.new("Cam", cam_data)
    scene.collection.objects.link(cam)
    cam.location = (20, -0.2, -0.1)
    cam.rotation_euler = (math.radians(90), 0, math.radians(90))
    scene.camera = cam
    for name, energy, rot in (("Key", 4.0, (50, 0, 60)), ("Fill", 1.5, (65, 0, 130)), ("Rim", 2.0, (-40, 0, 90))):
        light = bpy.data.lights.new(name, "SUN")
        light.energy = energy
        o = bpy.data.objects.new(name, light)
        o.rotation_euler = [math.radians(a) for a in rot]
        scene.collection.objects.link(o)
    world = bpy.data.worlds.new("Grey")
    scene.world = world
    world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.216, 0.216, 0.216, 1)    # #808080 on screen
    scene.render.engine = "BLENDER_EEVEE"
    scene.view_settings.view_transform = "Standard"
    scene.render.resolution_x, scene.render.resolution_y = 2560, 1440
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = str(HERE / "preview_tactical_hatchet.png")
    bpy.ops.render.render(write_still=True)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    obj = assemble()
    scale = apply_fit(obj)          # geometry is authored in world space: transforms stay identity
    unwrap(obj)
    stats = validate(obj)
    make_materials(obj, generate_maps(obj.data, scale))
    data, empties = attachments_and_metrics(obj, scale, stats)
    export(obj, empties)
    if RENDER:
        render_preview(obj)         # after save/export, so preview props never leak into them
    print(json.dumps({**data, **stats}, indent=2))


if __name__ == "__main__":
    main()
