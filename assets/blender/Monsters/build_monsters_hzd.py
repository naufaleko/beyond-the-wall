"""
Blender 5.0+ headless generator for Beyond the Wall Mutated Gore-Beast + Scrap Armor Monsters:
1. StalkerHound.glb       (Ring 1 Feral Mutated Hellhound + Rusted Scrap Rib-Armor: 17 articulated body parts + 6 Comp_*)
2. ArmoredBehemoth.glb    (Ring 2 Colossal Mutated Gore-Bull/Rhino + Scrap Siege Plates: 17 body parts + 8 Comp_*)

Anatomical Parts Exported per Monster (for Roblox Humanoid + AJU BallSocketConstraint + AnimationConstraint):
- UpperTorso, LowerTorso, Head, OpticVisor, Tail
- FL_UpperLeg, FL_LowerLeg, FL_Foot
- FR_UpperLeg, FR_LowerLeg, FR_Foot
- RL_UpperLeg, RL_LowerLeg, RL_Foot
- RR_UpperLeg, RR_LowerLeg, RR_Foot
- Destructible Components: Comp_*

Coordinate convention (1 Blender unit = 1 Roblox stud):
- Origin (0, 0, 0) = Pelvis / HumanoidRootPart reference height (feet claws rest at z = -2.55 * scale)
- Blender +Y = Forward (maps to Roblox -Z after CFrame.Angles(0, math.pi, 0))
- Blender +Z = Up      (maps to Roblox +Y)
- Blender -X = Left    (maps to Roblox -X)
- Blender +X = Right   (maps to Roblox +X)
"""

import json
import math
import os
import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector

OUT_DIR = os.path.dirname(os.path.abspath(__file__))
TEX_DIR = os.path.join(OUT_DIR, "textures")
os.makedirs(TEX_DIR, exist_ok=True)

# 3x2 UV Atlas regions for Mutated Gore-Beasts + Rusted Scrap Armor:
# Col 0: (0,0) Scarred_Hide (dark muscle & crimson scar striations), (0,1) Gore_Flesh (torn deep crimson muscle/gums)
# Col 1: (1,0) Scrap_Rust (corrugated rusted iron & rebar),          (1,1) Bone_Claw (split: left Pale Blood-Stained Bone, right Dark Leather/Chain)
# Col 2: (2,0) Bio_Organs (split: left Pulsing Crimson Core, right Veined Green Acid Boil),
#        (2,1) Bio_Glow   (split: left Glowing Cyan Sinew Tendon, right Feral Blood-Amber Eyes)
ATLAS_REGIONS = {
    "Scarred_Hide":  (0.018, 0.018, 0.315, 0.482),
    "Gore_Flesh":    (0.018, 0.518, 0.315, 0.982),
    "Scrap_Rust":    (0.351, 0.018, 0.648, 0.482),
    "Pale_Bone":     (0.351, 0.518, 0.492, 0.982),
    "Dark_Chain":    (0.508, 0.518, 0.648, 0.982),
    "Crimson_Core":  (0.684, 0.018, 0.825, 0.482),
    "Acid_Boil":     (0.842, 0.018, 0.982, 0.482),
    "Cyan_Sinew":    (0.684, 0.518, 0.825, 0.982),
    "Feral_Eye":     (0.842, 0.518, 0.982, 0.982),
}


def _value_noise(h: int, w: int, scale: int, seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    gh = max(2, h // scale + 2)
    gw = max(2, w // scale + 2)
    grid = rng.random((gh, gw), dtype=np.float32)
    yy = np.linspace(0, gh - 2, h, dtype=np.float32)
    xx = np.linspace(0, gw - 2, w, dtype=np.float32)
    y0 = np.floor(yy).astype(np.int32)
    x0 = np.floor(xx).astype(np.int32)
    fy = (yy - y0)[:, None]
    fx = (xx - x0)[None, :]
    fy = fy * fy * (3.0 - 2.0 * fy)
    fx = fx * fx * (3.0 - 2.0 * fx)
    v00 = grid[y0[:, None], x0[None, :]]
    v10 = grid[y0[:, None], (x0 + 1)[None, :]]
    v01 = grid[(y0 + 1)[:, None], x0[None, :]]
    v11 = grid[(y0 + 1)[:, None], (x0 + 1)[None, :]]
    return (v00 * (1 - fx) + v10 * fx) * (1 - fy) + (v01 * (1 - fx) + v11 * fx) * fy


def _fbm(h: int, w: int, seed: int) -> np.ndarray:
    return np.clip(
        0.52 * _value_noise(h, w, 34, seed)
        + 0.32 * _value_noise(h, w, 13, seed + 19)
        + 0.16 * _value_noise(h, w, 5, seed + 47),
        0.0,
        1.0,
    )


def _save_png(path: str, arr_rgba: np.ndarray, colorspace: str = "sRGB") -> bpy.types.Image:
    h, w, _ = arr_rgba.shape
    img = bpy.data.images.new(os.path.basename(path), width=w, height=h, alpha=False, float_buffer=False)
    img.colorspace_settings.name = colorspace
    img.pixels.foreach_set(arr_rgba.ravel())
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    img.pack()
    return img


def generate_mutant_atlas(size: int = 512):
    albedo = np.ones((size, size, 4), dtype=np.float32)
    rough = np.full((size, size, 4), 0.65, dtype=np.float32)
    metal = np.zeros((size, size, 4), dtype=np.float32)
    metal[:, :, 3] = 1.0
    emissive = np.zeros((size, size, 4), dtype=np.float32)
    emissive[:, :, 3] = 1.0

    cw, rh = size // 3, size // 2
    mid_c1 = cw + cw // 2
    mid_c2 = 2 * cw + (size - 2 * cw) // 2

    def fill(x0, x1, y0, y1, b_rgb, v_rgb, r_val, m_val, pat: str, seed: int, emit: float = 0.0):
        th, tw = y1 - y0, x1 - x0
        n = _fbm(th, tw, seed)
        yy = np.linspace(0.0, 1.0, th, dtype=np.float32)[:, None]
        xx = np.linspace(0.0, 1.0, tw, dtype=np.float32)[None, :]

        if pat == "hide":
            # Striated dark necrotic muscle fibers + jagged crimson slash scars
            fibers = np.sin((yy * 28.0 + n * 3.2) * math.pi) * 0.5 + 0.5
            scar_band = np.exp(-(((xx * 1.4 - yy + 0.2) * 7.5) ** 2.0))
            mix_t = np.clip(n * 0.45 + fibers * 0.35 + scar_band * 0.45, 0.0, 1.0)
        elif pat == "flesh":
            # Wet sinewy raw crimson muscle bundles
            sinew = np.sin((xx * 22.0 + n * 2.8) * math.pi) * 0.5 + 0.5
            mix_t = np.clip(sinew * 0.60 + n * 0.40, 0.0, 1.0)
        elif pat == "rust":
            # Heavy pitted oxidized scrap iron + corrugated ribs + dark edge soot
            ribs = np.sin(xx * 20.0 * math.pi) * 0.5 + 0.5
            flakes = np.clip((n - 0.34) * 2.1, 0.0, 1.0)
            edge = 0.72 + 0.28 * np.clip(np.sin(yy * math.pi), 0.0, 1.0)
            mix_t = np.clip((flakes * 0.65 + ribs * 0.35) * edge, 0.0, 1.0)
        elif pat == "bone":
            # Weathered pale bone/ivory stained dark crimson-brown at the roots!
            striations = np.sin((yy * 36.0 + n * 1.8) * math.pi) * 0.5 + 0.5
            blood_root = np.clip(yy * 1.15, 0.0, 1.0)
            mix_t = np.clip((0.30 + striations * 0.35 + n * 0.35) * blood_root, 0.0, 1.0)
        elif pat == "boil":
            # Organic veined glowing boil / pulsing organ sac (dark fleshy veins over bright bioluminescent center)
            veins = np.abs(np.sin((xx * 10.0 + n * 3.6) * math.pi)) * np.abs(np.sin((yy * 10.0 + n * 3.2) * math.pi))
            glow_dome = np.clip(np.sin(xx * math.pi), 0.0, 1.0) ** 0.55
            mix_t = np.clip(veins * glow_dome * 0.90 + n * 0.18, 0.0, 1.0)
        else:
            links = (np.sin(xx * 32.0 * math.pi) ** 2.0) * (np.sin(yy * 32.0 * math.pi) ** 2.0)
            mix_t = np.clip(n * 0.55 + links * 0.45, 0.0, 1.0)

        b = np.array(b_rgb, dtype=np.float32)[None, None, :]
        v = np.array(v_rgb, dtype=np.float32)[None, None, :]
        rgb = np.clip(b + (v - b) * mix_t[:, :, None], 0.0, 1.0)
        albedo[y0:y1, x0:x1, :3] = rgb
        rough[y0:y1, x0:x1, :3] = r_val
        metal[y0:y1, x0:x1, :3] = m_val
        if emit > 0.0:
            emissive[y0:y1, x0:x1, :3] = rgb * (mix_t[:, :, None] * emit)

    # Col 0: Scarred Dark Beast Hide & Wet Torn Crimson Flesh
    fill(0, cw, 0, rh, (0.09, 0.07, 0.08), (0.26, 0.12, 0.13), 0.72, 0.04, "hide", 101)
    fill(0, cw, rh, size, (0.24, 0.05, 0.06), (0.56, 0.13, 0.12), 0.36, 0.02, "flesh", 202)
    # Col 1: Rusted Corrugated Scrap Iron + Blood-Stained Pale Bone + Dark Iron Chain/Strap
    fill(cw, 2 * cw, 0, rh, (0.22, 0.13, 0.09), (0.54, 0.30, 0.18), 0.62, 0.72, "rust", 303)
    fill(cw, mid_c1, rh, size, (0.36, 0.18, 0.15), (0.88, 0.84, 0.74), 0.48, 0.05, "bone", 404)
    fill(mid_c1, 2 * cw, rh, size, (0.14, 0.13, 0.13), (0.38, 0.36, 0.34), 0.46, 0.78, "chain", 454)
    # Col 2: Pulsing Bio-Organs & Glowing Sinew / Predator Eyes
    fill(2 * cw, mid_c2, 0, rh, (0.26, 0.04, 0.05), (1.00, 0.24, 0.18), 0.24, 0.05, "boil", 505, 0.90)
    fill(mid_c2, size, 0, rh, (0.12, 0.22, 0.04), (0.68, 0.98, 0.18), 0.22, 0.02, "boil", 555, 0.90)
    fill(2 * cw, mid_c2, rh, size, (0.06, 0.16, 0.24), (0.24, 0.82, 1.00), 0.24, 0.05, "boil", 606, 0.90)
    fill(mid_c2, size, rh, size, (0.35, 0.10, 0.04), (1.00, 0.62, 0.14), 0.16, 0.02, "boil", 656, 1.00)

    orm = np.ones((size, size, 4), dtype=np.float32)
    orm[:, :, 1] = rough[:, :, 0]
    orm[:, :, 2] = metal[:, :, 0]

    img_alb = _save_png(os.path.join(TEX_DIR, "MutantBeast_Albedo.png"), albedo, "sRGB")
    img_orm = _save_png(os.path.join(TEX_DIR, "MutantBeast_ORM.png"), orm, "Non-Color")
    img_emi = _save_png(os.path.join(TEX_DIR, "MutantBeast_Emissive.png"), emissive, "sRGB")
    return img_alb, img_orm, img_emi


def build_material(img_alb, img_orm, img_emi) -> bpy.types.Material:
    mat = bpy.data.materials.new("MutantBeast_PBR")
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    def tnode(img):
        n = nt.nodes.new("ShaderNodeTexImage")
        n.image = img
        return n

    na, no, ne = tnode(img_alb), tnode(img_orm), tnode(img_emi)
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(na.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(no.outputs["Color"], sep.inputs["Color"])
    nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])
    if "Emission Color" in bsdf.inputs:
        nt.links.new(ne.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 1.35
    return mat


# ---------------------------------------------------------------------------
# Organic & Scrap BMesh Sculpting Helpers
# ---------------------------------------------------------------------------
def assign_uvs(bm: bmesh.types.BMesh, region: str, faces, bone_tip_axis: str = ""):
    uv_layer = bm.loops.layers.uv.verify()
    u0, v0, u1, v1 = ATLAS_REGIONS[region]
    du, dv = u1 - u0, v1 - v0
    flist = list(faces)
    if not flist:
        return
    coords = [v.co for f in flist for v in f.verts]
    xs, ys, zs = [c.x for c in coords], [c.y for c in coords], [c.z for c in coords]
    mx0, mx1 = min(xs), max(xs)
    my0, my1 = min(ys), max(ys)
    mz0, mz1 = min(zs), max(zs)
    sx, sy, sz = max(mx1 - mx0, 1e-4), max(my1 - my0, 1e-4), max(mz1 - mz0, 1e-4)
    for f in flist:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            co = loop.vert.co
            if bone_tip_axis == "+Z":
                lu, lv = (co.x - mx0) / sx, (co.z - mz0) / sz
            elif bone_tip_axis == "-Z":
                lu, lv = (co.x - mx0) / sx, 1.0 - (co.z - mz0) / sz
            elif bone_tip_axis == "+Y":
                lu, lv = (co.x - mx0) / sx, (co.y - my0) / sy
            elif ax >= ay and ax >= az:
                lu, lv = (co.y - my0) / sy, (co.z - mz0) / sz
            elif ay >= ax and ay >= az:
                lu, lv = (co.x - mx0) / sx, (co.z - mz0) / sz
            else:
                lu, lv = (co.x - mx0) / sx, (co.y - my0) / sy
            loop[uv_layer].uv = (u0 + lu * du, v0 + lv * dv)


def add_organic_loft(
    bm: bmesh.types.BMesh,
    stations: list[tuple[float, float, float, float, float]],
    region: str,
    segs: int = 8,
    axis: str = "Y",
    tip_grad: str = "",
):
    """
    Lofts an organic muscular or bony tube through 3D stations:
    - If axis == 'Y': each station = (cx, cy, cz, rx, rz) cross-section in X-Z plane along Y!
    - If axis == 'Z': each station = (cx, cy, cz, rx, ry) cross-section in X-Y plane along Z!
    """
    prev = set(bm.faces)
    rings = []
    for cx, cy, cz, r_a, r_b in stations:
        ring = []
        for k in range(segs):
            ang = (k + 0.5) * (2.0 * math.pi / segs)
            ca, sa = math.cos(ang), math.sin(ang)
            if axis == "Y":
                ring.append(bm.verts.new((cx + ca * r_a, cy, cz + sa * r_b)))
            else:
                ring.append(bm.verts.new((cx + ca * r_a, cy + sa * r_b, cz)))
        rings.append(ring)

    for idx in range(len(rings) - 1):
        r0, r1 = rings[idx], rings[idx + 1]
        for k in range(segs):
            nk = (k + 1) % segs
            if axis == "Y":
                bm.faces.new((r0[k], r1[k], r1[nk], r0[nk]))
            else:
                bm.faces.new((r0[k], r0[nk], r1[nk], r1[k]))
    if axis == "Y":
        bm.faces.new(rings[0])
        bm.faces.new(list(reversed(rings[-1])))
    else:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])

    nf = [f for f in bm.faces if f not in prev]
    bmesh.ops.recalc_face_normals(bm, faces=nf)
    assign_uvs(bm, region, nf, tip_grad)


def add_box(bm, size, center, region, bevel=0.03, rot=(0.0, 0.0, 0.0)):
    prev = set(bm.faces)
    res = bmesh.ops.create_cube(bm, size=1.0)
    verts = res["verts"]
    bmesh.ops.scale(bm, verts=verts, vec=size)
    if bevel > 0.0:
        edges = [e for e in bm.edges if all(v in verts for v in e.verts)]
        bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
        verts = list({v for f in bm.faces if f not in prev for v in f.verts})
    if any(abs(a) > 1e-4 for a in rot):
        rm = (
            Matrix.Rotation(math.radians(rot[2]), 4, "Z")
            @ Matrix.Rotation(math.radians(rot[1]), 4, "Y")
            @ Matrix.Rotation(math.radians(rot[0]), 4, "X")
        )
        bmesh.ops.rotate(bm, verts=verts, cent=(0, 0, 0), matrix=rm)
    bmesh.ops.translate(bm, verts=verts, vec=center)
    nf = [f for f in bm.faces if f not in prev]
    bmesh.ops.recalc_face_normals(bm, faces=nf)
    assign_uvs(bm, region, nf)


def add_spike(bm, base_r, tip_r, length, center, region, segs=6, rot=(0.0, 0.0, 0.0), tip_grad="+Z"):
    prev = set(bm.faces)
    res = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=base_r, radius2=tip_r, depth=length)
    verts = res["verts"]
    if any(abs(a) > 1e-4 for a in rot):
        rm = (
            Matrix.Rotation(math.radians(rot[2]), 4, "Z")
            @ Matrix.Rotation(math.radians(rot[1]), 4, "Y")
            @ Matrix.Rotation(math.radians(rot[0]), 4, "X")
        )
        bmesh.ops.rotate(bm, verts=verts, cent=(0, 0, 0), matrix=rm)
    bmesh.ops.translate(bm, verts=verts, vec=center)
    nf = [f for f in bm.faces if f not in prev]
    bmesh.ops.recalc_face_normals(bm, faces=nf)
    assign_uvs(bm, region, nf, tip_grad)


def finalize_part(prefix: str, clean_name: str, bm: bmesh.types.BMesh, mat, col) -> bpy.types.Object:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(f"{prefix}_{clean_name}")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(f"{prefix}_{clean_name}", mesh)
    obj["clean_name"] = clean_name
    col.objects.link(obj)
    obj.data.materials.append(mat)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    try:
        bpy.ops.object.shade_auto_smooth(use_auto_smooth=True, angle=math.radians(36.0))
    except Exception:
        bpy.ops.object.shade_smooth()
    obj.select_set(False)
    return obj


# ---------------------------------------------------------------------------
# 3-Segment Mutated Beast Leg Builder (UpperLeg -> LowerLeg -> Clawed Foot)
# ---------------------------------------------------------------------------
def build_3seg_mutant_leg(
    prefix: str,
    leg_tag: str,
    sign_x: float,
    is_rear: bool,
    hip_pt: tuple[float, float, float],
    knee_pt: tuple[float, float, float],
    ankle_pt: tuple[float, float, float],
    ground_z: float,
    thick_s: float,
    mat,
    col,
    tendon_comp_name: str | None = None,
) -> list[bpy.types.Object]:
    parts = []
    hx, hy, hz = hip_pt
    kx, ky, kz = knee_pt
    ax, ay, az = ankle_pt

    # 1. UpperLeg (bulging scarred muscle thigh/shoulder + torn crimson muscle strip + bone spur)
    bm_u = bmesh.new()
    u_stations = [
        (hx, hy, hz + 0.16 * thick_s, 0.36 * thick_s, 0.42 * thick_s),
        ((hx * 0.7 + kx * 0.3), (hy * 0.7 + ky * 0.3), (hz * 0.7 + kz * 0.3), 0.46 * thick_s, 0.54 * thick_s),
        ((hx * 0.3 + kx * 0.7), (hy * 0.3 + ky * 0.7), (hz * 0.3 + kz * 0.7), 0.38 * thick_s, 0.42 * thick_s),
        (kx, ky, kz - 0.08 * thick_s, 0.28 * thick_s, 0.30 * thick_s),
    ]
    add_organic_loft(bm_u, u_stations, "Scarred_Hide", segs=8, axis="Z")
    # Exposed raw muscle gash on outer thigh + protruding shoulder/hip bone spike
    mid_u = ((hx + kx) * 0.5 + sign_x * 0.26 * thick_s, (hy + ky) * 0.5, (hz + kz) * 0.5)
    add_box(bm_u, (0.18 * thick_s, 0.34 * thick_s, 0.62 * thick_s), mid_u, "Gore_Flesh", bevel=0.04, rot=(12, sign_x * 10, 0))
    add_spike(bm_u, 0.14 * thick_s, 0.02 * thick_s, 0.52 * thick_s, (hx + sign_x * 0.28 * thick_s, hy - 0.08 * thick_s, hz + 0.22 * thick_s), "Pale_Bone", rot=(-18, sign_x * 32, 0))
    parts.append(finalize_part(prefix, f"{leg_tag}_UpperLeg", bm_u, mat, col))

    # 2. LowerLeg (sinewy forearm / backward digitigrade hock + bolted rusted iron shackle + elbow/hock bone spur!)
    bm_l = bmesh.new()
    l_stations = [
        (kx, ky, kz + 0.08 * thick_s, 0.29 * thick_s, 0.31 * thick_s),
        ((kx + ax) * 0.5, (ky + ay) * 0.5, (kz + az) * 0.5, 0.24 * thick_s, 0.27 * thick_s),
        (ax, ay, az - 0.06 * thick_s, 0.20 * thick_s, 0.22 * thick_s),
    ]
    add_organic_loft(bm_l, l_stations, "Scarred_Hide", segs=8, axis="Z")
    # Jagged hock/elbow calcaneus bone spur jutting backward!
    spur_pt = (ax, ay - 0.24 * thick_s, az + 0.18 * thick_s) if is_rear else (kx, ky - 0.24 * thick_s, kz + 0.10 * thick_s)
    add_spike(bm_l, 0.12 * thick_s, 0.02 * thick_s, 0.48 * thick_s, spur_pt, "Pale_Bone", rot=(65, 0, 0))
    # Bolted rusted scrap iron cuff shackle around shin
    cuff_pt = ((kx + ax) * 0.5, (ky + ay) * 0.5, (kz + az) * 0.5)
    add_box(bm_l, (0.56 * thick_s, 0.58 * thick_s, 0.26 * thick_s), cuff_pt, "Scrap_Rust", bevel=0.04, rot=(-12 if is_rear else 8, 0, 0))
    parts.append(finalize_part(prefix, f"{leg_tag}_LowerLeg", bm_l, mat, col))

    # Optional Destructible Mutated Glowing Tendon Sinew stretched behind rear LowerLeg!
    if tendon_comp_name:
        bm_t = bmesh.new()
        tx = (kx + ax) * 0.5
        ty = (ky + ay) * 0.5 - 0.34 * thick_s
        tz = (kz + az) * 0.5 + 0.06 * thick_s
        add_spike(bm_t, 0.17 * thick_s, 0.15 * thick_s, 0.92 * thick_s, (tx, ty, tz), "Cyan_Sinew", segs=8, rot=(-22, 0, 0))
        add_box(bm_t, (0.38 * thick_s, 0.28 * thick_s, 0.16 * thick_s), (tx, ty + 0.12 * thick_s, tz + 0.38 * thick_s), "Gore_Flesh", bevel=0.03)
        add_box(bm_t, (0.38 * thick_s, 0.28 * thick_s, 0.16 * thick_s), (tx, ty - 0.12 * thick_s, tz - 0.38 * thick_s), "Gore_Flesh", bevel=0.03)
        parts.append(finalize_part(prefix, tendon_comp_name, bm_t, mat, col))

    # 3. Foot (gnarled splayed beast paw + 3 wicked curved blood-stained claws resting at ground_z!)
    bm_f = bmesh.new()
    paw_z = (az + ground_z) * 0.5
    paw_h = max(0.24 * thick_s, az - ground_z)
    add_box(bm_f, (0.64 * thick_s, 0.92 * thick_s, paw_h), (ax, ay + 0.22 * thick_s, paw_z), "Scarred_Hide", bevel=0.06)
    for cx_off, yaw_d in ((-0.21 * thick_s, 10), (0.0, 0), (0.21 * thick_s, -10)):
        add_spike(
            bm_f,
            0.10 * thick_s,
            0.015 * thick_s,
            0.54 * thick_s,
            (ax + cx_off, ay + 0.78 * thick_s, ground_z + 0.14 * thick_s),
            "Pale_Bone",
            segs=6,
            rot=(-76, 0, yaw_d),
            tip_grad="+Y",
        )
    # Rear dewclaw
    add_spike(bm_f, 0.07 * thick_s, 0.015 * thick_s, 0.32 * thick_s, (ax, ay - 0.26 * thick_s, ground_z + 0.22 * thick_s), "Pale_Bone", rot=(68, 0, 0))
    parts.append(finalize_part(prefix, f"{leg_tag}_Foot", bm_f, mat, col))
    return parts


# ---------------------------------------------------------------------------
# 1. STALKER HOUND (Scale = 1.0, Feral Starving Hellhound + Scrap Rib-Plates)
# ---------------------------------------------------------------------------
def build_stalker_hound(mat, col) -> tuple[list[bpy.types.Object], dict]:
    p = "SH"
    objs = []
    ground_z = -2.55

    # Joint pivots in Blender world space (1:1 studs)
    waist_pt = (0.0, -0.25, 0.05)
    neck_pt = (0.0, 2.28, 0.32)
    tail_pt = (0.0, -2.28, 0.08)
    fl_hip, fl_knee, fl_ankle = (-1.18, 1.48, -0.14), (-1.22, 1.24, -1.26), (-1.22, 1.56, -2.14)
    fr_hip, fr_knee, fr_ankle = ( 1.18, 1.48, -0.14), ( 1.22, 1.24, -1.26), ( 1.22, 1.56, -2.14)
    rl_hip, rl_knee, rl_ankle = (-1.12, -1.52, -0.12), (-1.16, -1.08, -1.22), (-1.16, -1.68, -2.08)
    rr_hip, rr_knee, rr_ankle = ( 1.12, -1.52, -0.12), ( 1.16, -1.08, -1.22), ( 1.16, -1.68, -2.08)

    # A. UpperTorso (hunched ribcage + exposed curved bone ribs + dorsal spine spikes + iron chain wrap)
    bm_ut = bmesh.new()
    ut_stations = [
        (0.0, -0.30, 0.06, 0.78, 0.62),
        (0.0,  0.45, 0.16, 1.02, 0.78),
        (0.0,  1.35, 0.22, 1.08, 0.84),
        (0.0,  2.15, 0.26, 0.84, 0.68),
        (0.0,  2.42, 0.30, 0.58, 0.52),
    ]
    add_organic_loft(bm_ut, ut_stations, "Scarred_Hide", segs=10, axis="Y")
    # Torn raw crimson muscle cavity along upper spine
    add_box(bm_ut, (0.86, 2.05, 0.36), (0.0, 0.92, 0.76), "Gore_Flesh", bevel=0.08)
    # 5 pairs of pale blood-stained ribs bursting out of the beast's chest flanks!
    for ry in (0.15, 0.58, 1.02, 1.45, 1.85):
        for sx in (-1.0, 1.0):
            add_box(bm_ut, (0.18, 0.14, 0.96), (sx * 0.98, ry, 0.10), "Pale_Bone", bevel=0.03, rot=(10, sx * 22, 0))
    # Jagged dorsal vertebrae bone spikes + rusted iron chest chain
    for sy, sh in ((0.05, 0.48), (0.65, 0.62), (1.28, 0.70), (1.88, 0.56)):
        add_spike(bm_ut, 0.11, 0.015, sh, (0.0, sy, 0.98), "Pale_Bone", rot=(-24, 0, 0))
    add_box(bm_ut, (2.18, 0.24, 1.56), (0.0, 1.58, 0.18), "Dark_Chain", bevel=0.04, rot=(14, 0, 0))
    objs.append(finalize_part(p, "UpperTorso", bm_ut, mat, col))

    # B. LowerTorso (gaunt starving predator waist + iliac hip bones + lumbar spikes)
    bm_lt = bmesh.new()
    lt_stations = [
        (0.0, -2.35, 0.04, 0.56, 0.48),
        (0.0, -1.65, 0.02, 0.86, 0.68),
        (0.0, -0.88, -0.02, 0.68, 0.54),
        (0.0, -0.18, 0.05, 0.76, 0.60),
    ]
    add_organic_loft(bm_lt, lt_stations, "Scarred_Hide", segs=10, axis="Y")
    for sx in (-0.82, 0.82):
        add_spike(bm_lt, 0.13, 0.03, 0.46, (sx, -1.55, 0.56), "Pale_Bone", rot=(-18, sx * 26, 0))
    for sy in (-1.95, -1.35, -0.75):
        add_spike(bm_lt, 0.09, 0.015, 0.42, (0.0, sy, 0.64), "Pale_Bone", rot=(-28, 0, 0))
    add_box(bm_lt, (1.68, 0.22, 1.24), (0.0, -1.45, 0.04), "Dark_Chain", bevel=0.04)
    objs.append(finalize_part(p, "LowerTorso", bm_lt, mat, col))

    # C. Head (terrifying snarling mutated wolf-skull + wide gaping fanged maw + swept bone horns) + OpticVisor
    bm_hd = bmesh.new()
    # Muscular scarred neck + upper skull + exposed bone snout bridge
    add_organic_loft(
        bm_hd,
        [
            (0.0, 2.22, 0.30, 0.56, 0.52),
            (0.0, 2.85, 0.46, 0.68, 0.56),
            (0.0, 3.65, 0.48, 0.52, 0.42),
            (0.0, 4.48, 0.36, 0.32, 0.26),
        ],
        "Scarred_Hide",
        segs=8,
        axis="Y",
    )
    # Jagged protruding bone nasal ridge spikes (feral skull crest instead of flat box!) + bloody upper palate
    for ny, nh in ((3.35, 0.30), (3.78, 0.34), (4.18, 0.38)):
        add_spike(bm_hd, 0.13, 0.02, nh, (0.0, ny, 0.64), "Pale_Bone", rot=(-22, 0, 0))
    add_box(bm_hd, (0.68, 1.32, 0.16), (0.0, 3.74, 0.20), "Gore_Flesh", bevel=0.03)  # Bloody upper palate
    # Hinged-open snarling lower jaw (-22 deg gape!)
    add_box(bm_hd, (0.66, 1.52, 0.24), (0.0, 3.58, -0.12), "Scarred_Hide", bevel=0.05, rot=(-22, 0, 0))
    add_box(bm_hd, (0.50, 1.28, 0.14), (0.0, 3.64, -0.02), "Gore_Flesh", bevel=0.03, rot=(-22, 0, 0))
    # Oversized curved saber canine fangs + serrated jaw teeth!
    for fy, fz_u, fz_l, fr, flen in ((4.36, 0.16, -0.16, 0.088, 0.42), (4.02, 0.19, -0.11, 0.062, 0.30), (3.68, 0.21, -0.05, 0.054, 0.26)):
        for sx in (-0.25, 0.25):
            add_spike(bm_hd, fr, 0.008, flen, (sx, fy, fz_u), "Pale_Bone", rot=(174, 0, 0), tip_grad="-Z")
            add_spike(bm_hd, fr * 0.88, 0.008, flen * 0.88, (sx * 0.86, fy - 0.06, fz_l), "Pale_Bone", rot=(-16, 0, 0), tip_grad="+Z")
    # Swept-back mutated bone horns + scrap iron collar around neck
    for sx in (-1.0, 1.0):
        add_spike(bm_hd, 0.14, 0.02, 1.15, (sx * 0.56, 2.68, 0.88), "Pale_Bone", rot=(58, sx * 22, 0))
    add_box(bm_hd, (1.28, 0.28, 1.18), (0.0, 2.52, 0.36), "Scrap_Rust", bevel=0.04, rot=(-12, 0, 0))
    objs.append(finalize_part(p, "Head", bm_hd, mat, col))

    # 4 sunken glowing feral predator eyes!
    bm_vis = bmesh.new()
    for sx in (-1.0, 1.0):
        add_box(bm_vis, (0.14, 0.28, 0.12), (sx * 0.48, 3.46, 0.60), "Feral_Eye", bevel=0.02, rot=(10, sx * 18, -sx * 14))
        add_box(bm_vis, (0.10, 0.20, 0.09), (sx * 0.54, 3.16, 0.66), "Feral_Eye", bevel=0.02, rot=(10, sx * 18, -sx * 14))
    objs.append(finalize_part(p, "OpticVisor", bm_vis, mat, col))

    # D. Tail (bony barbed whip-spine + scrap shackle rings)
    bm_tl = bmesh.new()
    add_organic_loft(
        bm_tl,
        [
            (0.0, -2.28, 0.08, 0.26, 0.24),
            (0.0, -3.15, 0.18, 0.20, 0.19),
            (0.0, -4.10, 0.34, 0.14, 0.14),
            (0.0, -4.95, 0.52, 0.06, 0.06),
        ],
        "Scarred_Hide",
        segs=8,
        axis="Y",
    )
    for ty, tz in ((-2.85, 0.24), (-3.55, 0.34), (-4.25, 0.46), (-4.82, 0.56)):
        add_spike(bm_tl, 0.08, 0.01, 0.36, (0.0, ty, tz), "Pale_Bone", rot=(42, 0, 0))
    add_box(bm_tl, (0.44, 0.20, 0.42), (0.0, -2.65, 0.12), "Scrap_Rust", bevel=0.03)
    objs.append(finalize_part(p, "Tail", bm_tl, mat, col))

    # E. 4 x 3-Segment Clawed Mutant Legs (+ 2 Rear Tendons)
    objs.extend(build_3seg_mutant_leg(p, "FL", -1.0, False, fl_hip, fl_knee, fl_ankle, ground_z, 0.92, mat, col))
    objs.extend(build_3seg_mutant_leg(p, "FR",  1.0, False, fr_hip, fr_knee, fr_ankle, ground_z, 0.92, mat, col))
    objs.extend(build_3seg_mutant_leg(p, "RL", -1.0, True,  rl_hip, rl_knee, rl_ankle, ground_z, 1.00, mat, col, "Comp_LeftLegTendon"))
    objs.extend(build_3seg_mutant_leg(p, "RR",  1.0, True,  rr_hip, rr_knee, rr_ankle, ground_z, 1.00, mat, col, "Comp_RightLegTendon"))

    # F. Torso Destructible Scrap Armor & Mutated Organs
    # Comp_SpineCore: throbbing crimson mutated spine heart caged in rusted rebar
    bm_sc = bmesh.new()
    add_organic_loft(
        bm_sc,
        [(0.0, 0.05, 0.72, 0.34, 0.28), (0.0, 0.95, 0.82, 0.48, 0.38), (0.0, 1.85, 0.74, 0.34, 0.28)],
        "Crimson_Core",
        segs=8,
        axis="Y",
    )
    for cy in (0.35, 0.95, 1.55):
        add_box(bm_sc, (1.02, 0.14, 0.62), (0.0, cy, 0.78), "Scrap_Rust", bevel=0.02)
    objs.append(finalize_part(p, "Comp_SpineCore", bm_sc, mat, col))

    # Comp_LeftArmorPlate & Comp_RightArmorPlate: jagged bolted corrugated scrap shields + rebar spikes!
    for cname, sx in (("Comp_LeftArmorPlate", -1.0), ("Comp_RightArmorPlate", 1.0)):
        bm_ap = bmesh.new()
        add_box(bm_ap, (0.28, 2.35, 1.38), (sx * 1.12, 0.95, 0.34), "Scrap_Rust", bevel=0.06, rot=(6, sx * 20, 0))
        add_box(bm_ap, (0.34, 1.65, 0.52), (sx * 1.22, 1.05, 0.58), "Dark_Chain", bevel=0.04, rot=(6, sx * 20, 0))
        for ry in (0.25, 0.98, 1.70):
            add_spike(bm_ap, 0.08, 0.015, 0.48, (sx * 1.34, ry, 0.62), "Scrap_Rust", rot=(0, sx * 58, 0))
        objs.append(finalize_part(p, cname, bm_ap, mat, col))

    # Comp_AcidSac: grotesque clustered bioluminescent green venom boils on LowerTorso + barbed strap
    bm_as = bmesh.new()
    for bx, by, bz, br in ((-0.32, -1.35, 0.68, 0.44), (0.32, -1.30, 0.70, 0.46), (0.0, -1.82, 0.62, 0.40), (0.0, -0.92, 0.64, 0.38)):
        add_organic_loft(
            bm_as,
            [(bx, by - br * 0.8, bz, br * 0.6, br * 0.5), (bx, by, bz + 0.08, br, br * 0.88), (bx, by + br * 0.8, bz, br * 0.6, br * 0.5)],
            "Acid_Boil",
            segs=8,
            axis="Y",
        )
    add_box(bm_as, (1.36, 0.18, 0.78), (0.0, -1.38, 0.58), "Scrap_Rust", bevel=0.03)
    objs.append(finalize_part(p, "Comp_AcidSac", bm_as, mat, col))

    joints = {
        "HipHeight": 2.55,
        "Waist": waist_pt,
        "Neck": neck_pt,
        "TailJoint": tail_pt,
        "FL": {"Hip": fl_hip, "Knee": fl_knee, "Ankle": fl_ankle},
        "FR": {"Hip": fr_hip, "Knee": fr_knee, "Ankle": fr_ankle},
        "RL": {"Hip": rl_hip, "Knee": rl_knee, "Ankle": rl_ankle},
        "RR": {"Hip": rr_hip, "Knee": rr_knee, "Ankle": rr_ankle},
    }
    return objs, joints


# ---------------------------------------------------------------------------
# 2. ARMORED BEHEMOTH (Scale = 1.65, Colossal Mutated Gore-Bull/Rhino + Scrap Siege Armor)
# ---------------------------------------------------------------------------
def build_armored_behemoth(mat, col) -> tuple[list[bpy.types.Object], dict]:
    s = 1.65
    p = "BH"
    objs = []
    ground_z = -2.55 * s

    waist_pt = (0.0, -0.32 * s, 0.06 * s)
    neck_pt = (0.0, 2.55 * s, 0.28 * s)
    tail_pt = (0.0, -2.58 * s, 0.08 * s)
    fl_hip, fl_knee, fl_ankle = (-1.72 * s, 1.68 * s, -0.16 * s), (-1.78 * s, 1.42 * s, -1.28 * s), (-1.78 * s, 1.66 * s, -2.12 * s)
    fr_hip, fr_knee, fr_ankle = ( 1.72 * s, 1.68 * s, -0.16 * s), ( 1.78 * s, 1.42 * s, -1.28 * s), ( 1.78 * s, 1.66 * s, -2.12 * s)
    rl_hip, rl_knee, rl_ankle = (-1.62 * s, -1.68 * s, -0.14 * s), (-1.68 * s, -1.24 * s, -1.24 * s), (-1.68 * s, -1.74 * s, -2.06 * s)
    rr_hip, rr_knee, rr_ankle = ( 1.62 * s, -1.68 * s, -0.14 * s), ( 1.68 * s, -1.24 * s, -1.24 * s), ( 1.68 * s, -1.74 * s, -2.06 * s)

    # A. UpperTorso (colossal hunched muscle hump + torn ribcage + giant bone spikes + heavy chains)
    bm_ut = bmesh.new()
    ut_stations = [
        (0.0, -0.38 * s, 0.08 * s, 1.38 * s, 1.02 * s),
        (0.0,  0.55 * s, 0.28 * s, 1.78 * s, 1.34 * s),
        (0.0,  1.55 * s, 0.34 * s, 1.84 * s, 1.38 * s),
        (0.0,  2.42 * s, 0.24 * s, 1.36 * s, 1.04 * s),
        (0.0,  2.72 * s, 0.26 * s, 0.96 * s, 0.82 * s),
    ]
    add_organic_loft(bm_ut, ut_stations, "Scarred_Hide", segs=10, axis="Y")
    add_box(bm_ut, (1.62 * s, 2.25 * s, 0.55 * s), (0.0, 1.05 * s, 1.22 * s), "Gore_Flesh", bevel=0.10 * s)
    for ry in (0.15 * s, 0.78 * s, 1.42 * s, 2.02 * s):
        for sx in (-1.0, 1.0):
            add_box(bm_ut, (0.28 * s, 0.24 * s, 1.45 * s), (sx * 1.68 * s, ry, 0.16 * s), "Pale_Bone", bevel=0.05 * s, rot=(8, sx * 20, 0))
            add_spike(bm_ut, 0.16 * s, 0.03 * s, 0.72 * s, (sx * 1.25 * s, ry, 1.38 * s), "Pale_Bone", rot=(-20, sx * 28, 0))
    add_box(bm_ut, (3.65 * s, 0.36 * s, 2.35 * s), (0.0, 1.85 * s, 0.24 * s), "Dark_Chain", bevel=0.06 * s, rot=(10, 0, 0))
    objs.append(finalize_part(p, "UpperTorso", bm_ut, mat, col))

    # B. LowerTorso (thick scarred bull haunches + pelvic bone spurs + iron straps)
    bm_lt = bmesh.new()
    lt_stations = [
        (0.0, -2.65 * s, 0.06 * s, 0.96 * s, 0.78 * s),
        (0.0, -1.78 * s, 0.10 * s, 1.54 * s, 1.12 * s),
        (0.0, -0.95 * s, 0.08 * s, 1.36 * s, 0.98 * s),
        (0.0, -0.24 * s, 0.08 * s, 1.38 * s, 1.02 * s),
    ]
    add_organic_loft(bm_lt, lt_stations, "Scarred_Hide", segs=10, axis="Y")
    for sx in (-1.35 * s, 1.35 * s):
        add_spike(bm_lt, 0.20 * s, 0.04 * s, 0.68 * s, (sx, -1.68 * s, 0.98 * s), "Pale_Bone", rot=(-15, (1 if sx > 0 else -1) * 28, 0))
    add_box(bm_lt, (2.95 * s, 0.32 * s, 1.92 * s), (0.0, -1.65 * s, 0.10 * s), "Dark_Chain", bevel=0.06 * s)
    objs.append(finalize_part(p, "LowerTorso", bm_lt, mat, col))

    # C. Head (monstrous scarred gore-bull/rhino skull + giant lower boar tusks + gaping fang jaw + iron nose-ring) + OpticVisor
    bm_hd = bmesh.new()
    add_organic_loft(
        bm_hd,
        [
            (0.0, 2.50 * s, 0.28 * s, 0.96 * s, 0.86 * s),
            (0.0, 3.35 * s, 0.36 * s, 1.12 * s, 0.92 * s),
            (0.0, 4.28 * s, 0.28 * s, 0.92 * s, 0.74 * s),
            (0.0, 4.95 * s, 0.18 * s, 0.68 * s, 0.54 * s),
        ],
        "Scarred_Hide",
        segs=8,
        axis="Y",
    )
    # Heavy underbite crushing jaw + bloody gums + twin giant curved lower tusks!
    add_box(bm_hd, (1.36 * s, 1.78 * s, 0.44 * s), (0.0, 4.18 * s, -0.34 * s), "Scarred_Hide", bevel=0.08 * s, rot=(-16, 0, 0))
    add_box(bm_hd, (1.12 * s, 1.48 * s, 0.22 * s), (0.0, 4.22 * s, -0.14 * s), "Gore_Flesh", bevel=0.05 * s, rot=(-16, 0, 0))
    for sx in (-1.0, 1.0):
        add_spike(bm_hd, 0.18 * s, 0.025 * s, 1.15 * s, (sx * 0.68 * s, 4.92 * s, 0.02 * s), "Pale_Bone", rot=(-34, -sx * 16, 0))
        add_spike(bm_hd, 0.10 * s, 0.015 * s, 0.42 * s, (sx * 0.38 * s, 4.78 * s, -0.04 * s), "Pale_Bone", rot=(-16, 0, 0))
    # Brutal rusted iron nose-ring!
    add_box(bm_hd, (0.62 * s, 0.14 * s, 0.48 * s), (0.0, 5.06 * s, -0.02 * s), "Scrap_Rust", bevel=0.04 * s, rot=(22, 0, 0))
    objs.append(finalize_part(p, "Head", bm_hd, mat, col))

    bm_vis = bmesh.new()
    for sx in (-1.0, 1.0):
        add_box(bm_vis, (0.20 * s, 0.42 * s, 0.18 * s), (sx * 0.88 * s, 3.92 * s, 0.52 * s), "Feral_Eye", bevel=0.03 * s, rot=(8, sx * 20, -sx * 12))
        add_box(bm_vis, (0.14 * s, 0.28 * s, 0.14 * s), (sx * 0.94 * s, 3.48 * s, 0.62 * s), "Feral_Eye", bevel=0.03 * s, rot=(8, sx * 20, -sx * 12))
    objs.append(finalize_part(p, "OpticVisor", bm_vis, mat, col))

    # D. Comp_HeadPlate: welded rusted scrap executioner face-shield + TWIN MASSIVE CURVED BONE & REBAR RAM HORNS!
    bm_hp = bmesh.new()
    add_box(bm_hp, (2.25 * s, 2.15 * s, 0.56 * s), (0.0, 3.85 * s, 0.96 * s), "Scrap_Rust", bevel=0.10 * s, rot=(16, 0, 0))
    add_box(bm_hp, (1.15 * s, 1.85 * s, 0.28 * s), (0.0, 4.05 * s, 1.24 * s), "Dark_Chain", bevel=0.05 * s, rot=(16, 0, 0))
    for sign in (-1.0, 1.0):
        # Sweeping 6-station mutated bone ram horn clamped with scrap iron bands!
        h_stations = [
            (sign * 0.98 * s, 3.85 * s, 1.02 * s, 0.38 * s, 0.38 * s),
            (sign * 1.52 * s, 4.25 * s, 0.96 * s, 0.33 * s, 0.33 * s),
            (sign * 1.82 * s, 4.92 * s, 0.72 * s, 0.28 * s, 0.28 * s),
            (sign * 1.74 * s, 5.68 * s, 0.52 * s, 0.21 * s, 0.21 * s),
            (sign * 1.44 * s, 6.35 * s, 0.54 * s, 0.14 * s, 0.14 * s),
            (sign * 1.12 * s, 6.88 * s, 0.70 * s, 0.035 * s, 0.035 * s),
        ]
        add_organic_loft(bm_hp, h_stations, "Pale_Bone", segs=8, axis="Y", tip_grad="+Y")
        # Rusted iron reinforcement clamp band mid-horn!
        add_box(bm_hp, (0.68 * s, 0.32 * s, 0.68 * s), (sign * 1.76 * s, 5.15 * s, 0.66 * s), "Scrap_Rust", bevel=0.04 * s, rot=(18, 0, -sign * 14))
    objs.append(finalize_part(p, "Comp_HeadPlate", bm_hp, mat, col))

    # E. Tail (muscular tail + colossal spiked bone & scrap mace club!)
    bm_tl = bmesh.new()
    add_organic_loft(
        bm_tl,
        [
            (0.0, -2.58 * s, 0.08 * s, 0.46 * s, 0.42 * s),
            (0.0, -3.65 * s, 0.16 * s, 0.36 * s, 0.34 * s),
            (0.0, -4.75 * s, 0.28 * s, 0.58 * s, 0.54 * s),
            (0.0, -5.45 * s, 0.34 * s, 0.32 * s, 0.30 * s),
        ],
        "Scarred_Hide",
        segs=8,
        axis="Y",
    )
    add_box(bm_tl, (1.18 * s, 1.12 * s, 0.92 * s), (0.0, -4.95 * s, 0.30 * s), "Scrap_Rust", bevel=0.10 * s)
    for sx in (-1.0, 1.0):
        add_spike(bm_tl, 0.20 * s, 0.02 * s, 0.78 * s, (sx * 0.78 * s, -4.95 * s, 0.30 * s), "Pale_Bone", rot=(0, sx * 90, 0))
    add_spike(bm_tl, 0.18 * s, 0.02 * s, 0.72 * s, (0.0, -4.95 * s, 0.96 * s), "Pale_Bone")
    objs.append(finalize_part(p, "Tail", bm_tl, mat, col))

    # F. 4 x 3-Segment Heavy Pillar Mutant Legs (+ 2 Rear Tendons)
    objs.extend(build_3seg_mutant_leg(p, "FL", -1.0, False, fl_hip, fl_knee, fl_ankle, ground_z, 1.45 * s, mat, col))
    objs.extend(build_3seg_mutant_leg(p, "FR",  1.0, False, fr_hip, fr_knee, fr_ankle, ground_z, 1.45 * s, mat, col))
    objs.extend(build_3seg_mutant_leg(p, "RL", -1.0, True,  rl_hip, rl_knee, rl_ankle, ground_z, 1.52 * s, mat, col, "Comp_LeftLegTendon"))
    objs.extend(build_3seg_mutant_leg(p, "RR",  1.0, True,  rr_hip, rr_knee, rr_ankle, ground_z, 1.52 * s, mat, col, "Comp_RightLegTendon"))

    # G. Torso Destructible Scrap Plates & Mutated Organs
    bm_rc = bmesh.new()
    add_organic_loft(
        bm_rc,
        [(0.0, 0.25 * s, 0.72 * s, 0.72 * s, 0.58 * s), (0.0, 1.15 * s, 0.86 * s, 0.92 * s, 0.74 * s), (0.0, 2.05 * s, 0.74 * s, 0.68 * s, 0.54 * s)],
        "Crimson_Core",
        segs=10,
        axis="Y",
    )
    for cy in (0.55 * s, 1.15 * s, 1.75 * s):
        add_box(bm_rc, (1.88 * s, 0.20 * s, 1.18 * s), (0.0, cy, 0.82 * s), "Scrap_Rust", bevel=0.04 * s)
    objs.append(finalize_part(p, "Comp_ReactorCore", bm_rc, mat, col))

    for cname, sx in (("Comp_FrontLeftPlate", -1.0), ("Comp_FrontRightPlate", 1.0)):
        bm_fp = bmesh.new()
        add_box(bm_fp, (0.52 * s, 2.38 * s, 2.05 * s), (sx * 1.92 * s, 1.25 * s, 0.42 * s), "Scrap_Rust", bevel=0.10 * s, rot=(8, sx * 18, -sx * 12))
        add_box(bm_fp, (0.62 * s, 1.82 * s, 0.52 * s), (sx * 2.02 * s, 1.28 * s, 0.58 * s), "Dark_Chain", bevel=0.05 * s, rot=(8, sx * 18, -sx * 12))
        for ry in (0.55 * s, 1.25 * s, 1.95 * s):
            add_spike(bm_fp, 0.14 * s, 0.02 * s, 0.75 * s, (sx * 2.28 * s, ry, 0.68 * s), "Scrap_Rust", rot=(0, sx * 62, 0))
        objs.append(finalize_part(p, cname, bm_fp, mat, col))

    bm_bp = bmesh.new()
    add_box(bm_bp, (2.92 * s, 2.68 * s, 0.48 * s), (0.0, 0.95 * s, 1.62 * s), "Scrap_Rust", bevel=0.12 * s, rot=(6, 0, 0))
    for sx in (-0.92 * s, 0.0, 0.92 * s):
        add_box(bm_bp, (0.28 * s, 2.45 * s, 0.28 * s), (sx, 0.95 * s, 1.88 * s), "Dark_Chain", bevel=0.04 * s, rot=(6, 0, 0))
        add_spike(bm_bp, 0.12 * s, 0.02 * s, 0.68 * s, (sx, 0.45 * s, 2.12 * s), "Scrap_Rust", rot=(-26, 0, 0))
        add_spike(bm_bp, 0.12 * s, 0.02 * s, 0.68 * s, (sx, 1.45 * s, 2.18 * s), "Scrap_Rust", rot=(-26, 0, 0))
    objs.append(finalize_part(p, "Comp_BackPlate", bm_bp, mat, col))

    bm_as = bmesh.new()
    for bx, by, bz, br in ((-0.56 * s, -1.55 * s, 1.24 * s, 0.68 * s), (0.56 * s, -1.50 * s, 1.26 * s, 0.70 * s), (0.0, -2.15 * s, 1.12 * s, 0.58 * s)):
        add_organic_loft(
            bm_as,
            [(bx, by - br * 0.8, bz, br * 0.6, br * 0.5), (bx, by, bz + 0.12 * s, br, br * 0.88), (bx, by + br * 0.8, bz, br * 0.6, br * 0.5)],
            "Acid_Boil",
            segs=8,
            axis="Y",
        )
    add_box(bm_as, (2.28 * s, 0.26 * s, 1.18 * s), (0.0, -1.62 * s, 1.12 * s), "Scrap_Rust", bevel=0.05 * s)
    objs.append(finalize_part(p, "Comp_AcidSac", bm_as, mat, col))

    joints = {
        "HipHeight": round(2.55 * s, 4),
        "Waist": [round(c, 4) for c in waist_pt],
        "Neck": [round(c, 4) for c in neck_pt],
        "TailJoint": [round(c, 4) for c in tail_pt],
        "FL": {"Hip": [round(c, 4) for c in fl_hip], "Knee": [round(c, 4) for c in fl_knee], "Ankle": [round(c, 4) for c in fl_ankle]},
        "FR": {"Hip": [round(c, 4) for c in fr_hip], "Knee": [round(c, 4) for c in fr_knee], "Ankle": [round(c, 4) for c in fr_ankle]},
        "RL": {"Hip": [round(c, 4) for c in rl_hip], "Knee": [round(c, 4) for c in rl_knee], "Ankle": [round(c, 4) for c in rl_ankle]},
        "RR": {"Hip": [round(c, 4) for c in rr_hip], "Knee": [round(c, 4) for c in rr_knee], "Ankle": [round(c, 4) for c in rr_ankle]},
    }
    return objs, joints


def export_clean_glb(objs: list[bpy.types.Object], filename: str) -> dict:
    # Temporarily assign exact clean un-prefixed object/mesh names during .glb export so zero .001 suffixes occur!
    saved_names = []
    bpy.ops.object.select_all(action="DESELECT")
    verts, tris = 0, 0
    part_centers = {}

    for o in objs:
        saved_names.append((o, o.name, o.data.name))
        cname = o["clean_name"]
        o.name = cname
        o.data.name = cname
        o.data.calc_loop_triangles()
        verts += len(o.data.vertices)
        tris += len(o.data.loop_triangles)
        coords = [o.matrix_world @ Vector(c) for c in o.bound_box]
        min_v = Vector((min(v.x for v in coords), min(v.y for v in coords), min(v.z for v in coords)))
        max_v = Vector((max(v.x for v in coords), max(v.y for v in coords), max(v.z for v in coords)))
        ctr = (min_v + max_v) * 0.5
        part_centers[cname] = [round(ctr.x, 4), round(ctr.y, 4), round(ctr.z, 4)]
        o.select_set(True)

    bpy.context.view_layer.objects.active = objs[0]
    glb_path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_texcoords=True,
        export_normals=True,
    )
    bpy.ops.object.select_all(action="DESELECT")

    for o, old_oname, old_mname in saved_names:
        o.name = old_oname
        o.data.name = old_mname

    info = {"file": filename, "objects": len(objs), "verts": verts, "tris": tris, "partBBoxCentersBlender": part_centers}
    print(f"MUTANT_EXPORT | file={filename} objects={len(objs)} verts={verts} tris={tris}")
    return info


def render_mutant_previews(hound_objs, behemoth_objs):
    scene = bpy.context.scene
    engines = {e.identifier for e in scene.render.bl_rna.properties["engine"].enum_items}
    scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in engines else "BLENDER_EEVEE"
    scene.render.resolution_x = 1600
    scene.render.resolution_y = 900
    scene.render.image_settings.file_format = "PNG"

    world = bpy.data.worlds.new("MutantStudio")
    scene.world = world
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.042, 0.046, 0.056, 1.0)
    bg.inputs["Strength"].default_value = 0.95

    rig_col = bpy.data.collections.new("StudioLights")
    scene.collection.children.link(rig_col)

    def add_sun(name, rot_deg, energy, color):
        ld = bpy.data.lights.new(name, type="SUN")
        ld.energy = energy
        ld.color = color
        lo = bpy.data.objects.new(name, ld)
        rig_col.objects.link(lo)
        lo.rotation_euler = (math.radians(rot_deg[0]), math.radians(rot_deg[1]), math.radians(rot_deg[2]))

    add_sun("WarmKey", (50, -25, 138), 3.8, (1.0, 0.93, 0.86))
    add_sun("ColdRim", (56, 28, -42), 2.4, (0.68, 0.84, 1.0))
    add_sun("UnderFill", (112, 0, 180), 0.9, (0.90, 0.65, 0.58))

    cam_d = bpy.data.cameras.new("Cam")
    cam = bpy.data.objects.new("Cam", cam_d)
    rig_col.objects.link(cam)
    scene.camera = cam

    all_objs = hound_objs + behemoth_objs

    # 1. StalkerHound Feral Gore-Beast 3/4 Front-Side Hero Shot
    for o in all_objs:
        o.hide_render = True
    for o in hound_objs:
        o.hide_render = False
    cam_d.lens = 38.0
    cam.location = Vector((-6.8, 7.6, 2.5))
    cam.rotation_euler = (Vector((0.0, 0.35, -0.35)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(OUT_DIR, "preview_stalker_hound.png")
    bpy.ops.render.render(write_still=True)

    # 2. ArmoredBehemoth Colossal Gore-Bull/Rhino 3/4 Hero Shot
    for o in all_objs:
        o.hide_render = True
    for o in behemoth_objs:
        o.hide_render = False
    cam_d.lens = 34.0
    cam.location = Vector((-15.8, 17.4, 5.4))
    cam.rotation_euler = (Vector((0.0, 0.45, -0.55)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(OUT_DIR, "preview_armored_behemoth.png")
    bpy.ops.render.render(write_still=True)

    for o in all_objs:
        o.hide_render = False


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0

    img_alb, img_orm, img_emi = generate_mutant_atlas(512)
    mat = build_material(img_alb, img_orm, img_emi)

    sh_col = bpy.data.collections.new("StalkerHound_Mutant")
    bh_col = bpy.data.collections.new("ArmoredBehemoth_Mutant")
    scene.collection.children.link(sh_col)
    scene.collection.children.link(bh_col)

    hound_objs, hound_joints = build_stalker_hound(mat, sh_col)
    behemoth_objs, behemoth_joints = build_armored_behemoth(mat, bh_col)

    metrics = {
        "StalkerHound": {
            "export": export_clean_glb(hound_objs, "StalkerHound.glb"),
            "jointsBlender": hound_joints,
        },
        "ArmoredBehemoth": {
            "export": export_clean_glb(behemoth_objs, "ArmoredBehemoth.glb"),
            "jointsBlender": behemoth_joints,
        },
    }
    with open(os.path.join(OUT_DIR, "monsters_metrics.json"), "w", encoding="utf-8") as fh:
        json.dump(metrics, fh, indent=2)

    render_mutant_previews(hound_objs, behemoth_objs)

    blend_path = os.path.join(OUT_DIR, "MonstersHZD.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print("MUTANT_MONSTERS_DONE |", blend_path)


if __name__ == "__main__":
    main()
