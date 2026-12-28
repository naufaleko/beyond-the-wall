"""
Blender 5.0+ headless generator for Beyond the Wall Batch 3 (P1 Medical Items & Frontier Landmarks):
Medical Items (MedicalGear_Albedo.png):
1. Bandage.glb             (Sterile woven tactical gauze roll + red medical band + metal clip)
2. Splint.glb              (Perforated aluminum + wood orthopedic leg/arm splint with 3 olive straps)
3. FieldMedkit.glb         (Rugged olive-drab tactical hardcase medkit + steel latches + raised red/white cross)

Frontier Landmarks (FrontierFort_Albedo.png):
4. IronWallGate.glb        (66-stud fortified perimeter wall + 18-stud open roadway + slid-open blast doors + overhead truss arch + flank guard barricades)
5. WatchtowerPost_Gate.glb (21-stud cross-braced steel lattice sentry watchtower + armored deck + pitched roof + frontier searchlight)

Coordinate convention (1 Blender unit = 1 Roblox stud):
- Blender +Y = Forward / Frontier (-Z in Roblox after CFrame.Angles(0, math.pi, 0))
- Blender +Z = Up (+Y in Roblox)
- Blender +X = Right (+X in Roblox)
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

MED_REGIONS = {
    "Gauze_White":   (0.018, 0.018, 0.315, 0.482),
    "Olive_Case":    (0.018, 0.518, 0.315, 0.982),
    "Medic_Crimson": (0.351, 0.018, 0.648, 0.482),
    "Splint_Wood":   (0.351, 0.518, 0.648, 0.982),
    "Alloy_Latch":   (0.684, 0.018, 0.982, 0.482),
    "Dark_Strap":    (0.684, 0.518, 0.982, 0.982),
}

FORT_REGIONS = {
    "Corrugated_Iron": (0.018, 0.018, 0.315, 0.482),
    "Dark_Girder":     (0.018, 0.518, 0.315, 0.982),
    "Rust_BlastDoor":  (0.351, 0.018, 0.648, 0.482),
    "Concrete_Base":   (0.351, 0.518, 0.648, 0.982),
    "Deck_Timber":     (0.684, 0.018, 0.982, 0.482),
    "Hazard_Stripe":   (0.684, 0.518, 0.825, 0.982),
    "Searchlight":     (0.842, 0.518, 0.982, 0.982),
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
        0.55 * _value_noise(h, w, 36, seed)
        + 0.30 * _value_noise(h, w, 14, seed + 17)
        + 0.15 * _value_noise(h, w, 5, seed + 41),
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


def generate_medical_atlas(size: int = 512):
    albedo = np.ones((size, size, 4), dtype=np.float32)
    rough = np.full((size, size, 4), 0.65, dtype=np.float32)
    metal = np.zeros((size, size, 4), dtype=np.float32)
    metal[:, :, 3] = 1.0

    cw, rh = size // 3, size // 2

    def tile(x0, x1, y0, y1, b_rgb, v_rgb, r_val, m_val, pat: str, seed: int):
        th, tw = y1 - y0, x1 - x0
        n = _fbm(th, tw, seed)
        yy = np.linspace(0.0, 1.0, th, dtype=np.float32)[:, None]
        xx = np.linspace(0.0, 1.0, tw, dtype=np.float32)[None, :]
        if pat == "gauze":
            weave = (np.sin(xx * 54.0 * math.pi) ** 2 + np.sin(yy * 54.0 * math.pi) ** 2) * 0.25
            mix_t = np.clip(n * 0.45 + weave + 0.25, 0.0, 1.0)
        elif pat == "wood":
            grain = np.sin((yy * 18.0 + n * 2.0) * math.pi) * 0.5 + 0.5
            mix_t = np.clip(grain * 0.65 + n * 0.35, 0.0, 1.0)
        elif pat == "metal":
            aniso = _value_noise(th, max(2, tw // 5), 10, seed + 9)
            aniso = np.repeat(aniso, int(math.ceil(tw / aniso.shape[1])), axis=1)[:th, :tw]
            mix_t = np.clip(aniso * 0.65 + n * 0.35, 0.0, 1.0)
        else:
            mix_t = n
        b = np.array(b_rgb, dtype=np.float32)[None, None, :]
        v = np.array(v_rgb, dtype=np.float32)[None, None, :]
        albedo[y0:y1, x0:x1, :3] = np.clip(b + (v - b) * mix_t[:, :, None], 0.0, 1.0)
        rough[y0:y1, x0:x1, :3] = r_val
        metal[y0:y1, x0:x1, :3] = m_val

    tile(0, cw, 0, rh, (0.76, 0.75, 0.70), (0.95, 0.94, 0.90), 0.85, 0.0, "gauze", 11)
    tile(0, cw, rh, size, (0.19, 0.25, 0.18), (0.32, 0.40, 0.29), 0.58, 0.08, "case", 22)
    tile(cw, 2 * cw, 0, rh, (0.58, 0.11, 0.12), (0.86, 0.18, 0.19), 0.48, 0.04, "red", 33)
    tile(cw, 2 * cw, rh, size, (0.48, 0.34, 0.20), (0.72, 0.54, 0.34), 0.74, 0.0, "wood", 44)
    tile(2 * cw, size, 0, rh, (0.56, 0.60, 0.65), (0.86, 0.90, 0.95), 0.30, 0.88, "metal", 55)
    tile(2 * cw, size, rh, size, (0.11, 0.12, 0.14), (0.22, 0.24, 0.27), 0.82, 0.05, "strap", 66)

    orm = np.ones((size, size, 4), dtype=np.float32)
    orm[:, :, 1] = rough[:, :, 0]
    orm[:, :, 2] = metal[:, :, 0]
    img_alb = _save_png(os.path.join(TEX_DIR, "MedicalGear_Albedo.png"), albedo, "sRGB")
    img_orm = _save_png(os.path.join(TEX_DIR, "MedicalGear_ORM.png"), orm, "Non-Color")
    return img_alb, img_orm


def generate_fort_atlas(size: int = 512):
    albedo = np.ones((size, size, 4), dtype=np.float32)
    rough = np.full((size, size, 4), 0.65, dtype=np.float32)
    metal = np.zeros((size, size, 4), dtype=np.float32)
    metal[:, :, 3] = 1.0

    cw, rh = size // 3, size // 2
    mid_c2 = 2 * cw + (size - 2 * cw) // 2

    def tile(x0, x1, y0, y1, b_rgb, v_rgb, r_val, m_val, pat: str, seed: int):
        th, tw = y1 - y0, x1 - x0
        n = _fbm(th, tw, seed)
        yy = np.linspace(0.0, 1.0, th, dtype=np.float32)[:, None]
        xx = np.linspace(0.0, 1.0, tw, dtype=np.float32)[None, :]
        if pat == "corrugated":
            ribs = np.sin(xx * 26.0 * math.pi) * 0.5 + 0.5
            grime = 0.68 + 0.32 * yy
            mix_t = np.clip((ribs * 0.58 + n * 0.42) * grime, 0.0, 1.0)
        elif pat == "rust":
            flakes = np.clip((n - 0.36) * 2.0, 0.0, 1.0)
            mix_t = flakes
        elif pat == "concrete":
            pock = _value_noise(th, tw, 6, seed + 5)
            mix_t = np.clip(n * 0.60 + pock * 0.40, 0.0, 1.0)
        elif pat == "timber":
            planks = np.sin(yy * 12.0 * math.pi) ** 2
            mix_t = np.clip(n * 0.55 + planks * 0.45, 0.0, 1.0)
        elif pat == "hazard":
            stripes = (np.sin((xx + yy) * 12.0 * math.pi) > 0.0).astype(np.float32)
            mix_t = np.clip(stripes * 0.85 + n * 0.15, 0.0, 1.0)
        else:
            mix_t = np.clip(0.35 + 0.65 * np.clip(np.sin(xx * math.pi), 0.0, 1.0), 0.0, 1.0)
        b = np.array(b_rgb, dtype=np.float32)[None, None, :]
        v = np.array(v_rgb, dtype=np.float32)[None, None, :]
        albedo[y0:y1, x0:x1, :3] = np.clip(b + (v - b) * mix_t[:, :, None], 0.0, 1.0)
        rough[y0:y1, x0:x1, :3] = r_val
        metal[y0:y1, x0:x1, :3] = m_val

    tile(0, cw, 0, rh, (0.22, 0.25, 0.29), (0.42, 0.46, 0.52), 0.52, 0.82, "corrugated", 101)
    tile(0, cw, rh, size, (0.12, 0.14, 0.17), (0.24, 0.27, 0.32), 0.48, 0.86, "girder", 202)
    tile(cw, 2 * cw, 0, rh, (0.28, 0.16, 0.11), (0.52, 0.28, 0.17), 0.68, 0.58, "rust", 303)
    tile(cw, 2 * cw, rh, size, (0.34, 0.35, 0.34), (0.54, 0.55, 0.53), 0.88, 0.02, "concrete", 404)
    tile(2 * cw, size, 0, rh, (0.30, 0.20, 0.12), (0.48, 0.33, 0.20), 0.80, 0.0, "timber", 505)
    tile(2 * cw, mid_c2, rh, size, (0.12, 0.12, 0.12), (0.86, 0.64, 0.16), 0.54, 0.25, "hazard", 606)
    tile(mid_c2, size, rh, size, (0.72, 0.66, 0.48), (1.00, 0.96, 0.82), 0.18, 0.10, "lens", 656)

    orm = np.ones((size, size, 4), dtype=np.float32)
    orm[:, :, 1] = rough[:, :, 0]
    orm[:, :, 2] = metal[:, :, 0]
    img_alb = _save_png(os.path.join(TEX_DIR, "FrontierFort_Albedo.png"), albedo, "sRGB")
    img_orm = _save_png(os.path.join(TEX_DIR, "FrontierFort_ORM.png"), orm, "Non-Color")
    return img_alb, img_orm


def make_mat(name: str, img_alb, img_orm) -> bpy.types.Material:
    mat = bpy.data.materials.new(name)
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    na = nt.nodes.new("ShaderNodeTexImage")
    na.image = img_alb
    no = nt.nodes.new("ShaderNodeTexImage")
    no.image = img_orm
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(na.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(no.outputs["Color"], sep.inputs["Color"])
    nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])
    return mat


def assign_uvs(bm, regions_map: dict, region: str, faces):
    uv_layer = bm.loops.layers.uv.verify()
    u0, v0, u1, v1 = regions_map[region]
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
            if ax >= ay and ax >= az:
                lu, lv = (co.y - my0) / sy, (co.z - mz0) / sz
            elif ay >= ax and ay >= az:
                lu, lv = (co.x - mx0) / sx, (co.z - mz0) / sz
            else:
                lu, lv = (co.x - mx0) / sx, (co.y - my0) / sy
            loop[uv_layer].uv = (u0 + lu * du, v0 + lv * dv)


def add_box(bm, rmap, size, center, region, bevel=0.02, rot=(0.0, 0.0, 0.0)):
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
    assign_uvs(bm, rmap, region, nf)


def add_cyl(bm, rmap, r1, r2, length, center, region, segs=12, axis="Z", rot=(0.0, 0.0, 0.0)):
    prev = set(bm.faces)
    res = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=length)
    verts = res["verts"]
    if axis == "Y":
        bmesh.ops.rotate(bm, verts=verts, cent=(0, 0, 0), matrix=Matrix.Rotation(-math.pi * 0.5, 4, "X"))
    elif axis == "X":
        bmesh.ops.rotate(bm, verts=verts, cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi * 0.5, 4, "Y"))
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
    assign_uvs(bm, rmap, region, nf)


def finish_mesh(name: str, bm: bmesh.types.BMesh, mat, col) -> bpy.types.Object:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    col.objects.link(obj)
    obj.data.materials.append(mat)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    try:
        bpy.ops.object.shade_auto_smooth(use_auto_smooth=True, angle=math.radians(32.0))
    except Exception:
        bpy.ops.object.shade_smooth()
    obj.select_set(False)
    return obj


# ---------------------------------------------------------------------------
# A. 3 P1 Medical Items (Bandage, Splint, FieldMedkit)
# ---------------------------------------------------------------------------
def build_medical_items(mat, col):
    # 1. Bandage: thick woven sterile gauze roll + crimson sterile seal band + metal fastener clip + trailing tail flap
    bm_b = bmesh.new()
    add_cyl(bm_b, MED_REGIONS, 0.34, 0.34, 0.56, (0.0, 0.0, 0.0), "Gauze_White", segs=16, axis="Z")
    add_cyl(bm_b, MED_REGIONS, 0.14, 0.14, 0.58, (0.0, 0.0, 0.0), "Dark_Strap", segs=12, axis="Z")  # Inner cardboard core
    add_cyl(bm_b, MED_REGIONS, 0.352, 0.352, 0.14, (0.0, 0.0, 0.0), "Medic_Crimson", segs=16, axis="Z")
    add_box(bm_b, MED_REGIONS, (0.06, 0.38, 0.52), (0.33, 0.14, 0.0), "Gauze_White", bevel=0.012, rot=(0, 0, -24))
    add_box(bm_b, MED_REGIONS, (0.08, 0.10, 0.24), (0.35, -0.02, 0.0), "Alloy_Latch", bevel=0.010)
    bandage = finish_mesh("BandageMesh", bm_b, mat, col)

    # 2. Splint: twin wooden + perforated aluminum orthopedic brace slats + foam liner + 3 olive Velcro straps + buckles
    bm_s = bmesh.new()
    add_box(bm_s, MED_REGIONS, (0.44, 1.48, 0.08), (0.0, 0.0, -0.06), "Splint_Wood", bevel=0.018)
    add_box(bm_s, MED_REGIONS, (0.38, 1.42, 0.05), (0.0, 0.0, 0.0), "Dark_Strap", bevel=0.012)  # Foam pad
    add_box(bm_s, MED_REGIONS, (0.07, 1.46, 0.18), (-0.21, 0.0, 0.03), "Alloy_Latch", bevel=0.012)
    add_box(bm_s, MED_REGIONS, (0.07, 1.46, 0.18), ( 0.21, 0.0, 0.03), "Alloy_Latch", bevel=0.012)
    for sy in (-0.48, 0.0, 0.48):
        add_box(bm_s, MED_REGIONS, (0.50, 0.16, 0.24), (0.0, sy, 0.04), "Olive_Case", bevel=0.016)
        add_box(bm_s, MED_REGIONS, (0.12, 0.18, 0.06), (0.0, sy, 0.17), "Alloy_Latch", bevel=0.010)
    splint = finish_mesh("SplintMesh", bm_s, mat, col)

    # 3. FieldMedkit: rugged tactical olive-drab hardcase + clam-shell seam + twin steel latches + folding handle + raised red cross badge
    bm_m = bmesh.new()
    add_box(bm_m, MED_REGIONS, (1.28, 0.96, 0.46), (0.0, 0.0, 0.0), "Olive_Case", bevel=0.05)
    add_box(bm_m, MED_REGIONS, (1.31, 0.99, 0.06), (0.0, 0.0, 0.02), "Dark_Strap", bevel=0.01)  # Weatherproof gasket seam
    # Corner bumpers
    for sx in (-0.58, 0.58):
        for sy in (-0.42, 0.42):
            add_box(bm_m, MED_REGIONS, (0.18, 0.18, 0.49), (sx, sy, 0.0), "Dark_Strap", bevel=0.02)
    # Twin front steel latches + top carry handle
    for sx in (-0.34, 0.34):
        add_box(bm_m, MED_REGIONS, (0.16, 0.08, 0.22), (sx, 0.49, 0.02), "Alloy_Latch", bevel=0.012)
    add_box(bm_m, MED_REGIONS, (0.54, 0.08, 0.08), (0.0, 0.56, 0.0), "Dark_Strap", bevel=0.016)
    add_box(bm_m, MED_REGIONS, (0.08, 0.12, 0.08), (-0.22, 0.50, 0.0), "Alloy_Latch", bevel=0.01)
    add_box(bm_m, MED_REGIONS, (0.08, 0.12, 0.08), ( 0.22, 0.50, 0.0), "Alloy_Latch", bevel=0.01)
    # White emblem backing + raised crimson medical cross on top lid
    add_box(bm_m, MED_REGIONS, (0.56, 0.56, 0.05), (0.0, 0.0, 0.24), "Gauze_White", bevel=0.015)
    add_box(bm_m, MED_REGIONS, (0.40, 0.14, 0.06), (0.0, 0.0, 0.27), "Medic_Crimson", bevel=0.010)
    add_box(bm_m, MED_REGIONS, (0.14, 0.40, 0.06), (0.0, 0.0, 0.27), "Medic_Crimson", bevel=0.010)
    medkit = finish_mesh("FieldMedkitMesh", bm_m, mat, col)

    return bandage, splint, medkit


# ---------------------------------------------------------------------------
# B. 2 P1 Frontier Landmarks (IronWallGate & WatchtowerPost_Gate)
# ---------------------------------------------------------------------------
def build_frontier_landmarks(mat, col):
    # 1. IronWallGate (Total width 66 studs: Left Wing X=-33..-9, Open Archway X=-9..+9, Right Wing X=+9..+33, Height 19.5 studs)
    bm_g = bmesh.new()

    for sign in (-1.0, 1.0):
        wx = sign * 21.0
        # Heavy concrete Jersey foundation plinth (24w x 5.2d x 3.2h)
        add_box(bm_g, FORT_REGIONS, (24.2, 5.2, 3.2), (wx, 0.0, 1.6), "Concrete_Base", bevel=0.22)
        # Main corrugated iron perimeter wall (24w x 3.6d x 14.8h, z=3.0..17.8)
        add_box(bm_g, FORT_REGIONS, (24.0, 3.6, 14.8), (wx, 0.0, 10.4), "Corrugated_Iron", bevel=0.14)
        # Upper walkway parapet lip + rusted armor plates
        add_box(bm_g, FORT_REGIONS, (24.4, 4.4, 1.4), (wx, 0.0, 18.1), "Dark_Girder", bevel=0.10)
        add_box(bm_g, FORT_REGIONS, (22.0, 4.0, 4.2), (wx, 0.0, 7.2), "Rust_BlastDoor", bevel=0.10)

        # Vertical riveted I-beam buttresses along both Shelter (-Y) and Frontier (+Y) faces
        for bx in (sign * 10.2, sign * 15.6, sign * 21.0, sign * 26.4, sign * 31.8):
            add_box(bm_g, FORT_REGIONS, (1.15, 4.6, 18.4), (bx, 0.0, 9.2), "Dark_Girder", bevel=0.08)
            add_box(bm_g, FORT_REGIONS, (1.35, 6.2, 4.5), (bx, 0.0, 2.25), "Concrete_Base", bevel=0.12)

        # Inner gatehouse concrete/girder pier framing the 18-stud roadway at X = +/-9.6
        add_box(bm_g, FORT_REGIONS, (2.2, 5.8, 19.2), (sign * 9.8, 0.0, 9.6), "Dark_Girder", bevel=0.14)

        # Heavy Blast-Door Leaf slid & angled open beside each pier (leaves X=-8.8..+8.8 100% clear!)
        add_box(
            bm_g,
            FORT_REGIONS,
            (7.8, 1.15, 13.8),
            (sign * 13.2, -2.85, 6.9),
            "Rust_BlastDoor",
            bevel=0.12,
            rot=(0, 0, -sign * 8),
        )
        add_box(
            bm_g,
            FORT_REGIONS,
            (7.4, 1.25, 1.6),
            (sign * 13.2, -2.85, 6.9),
            "Hazard_Stripe",
            bevel=0.06,
            rot=(0, 0, -sign * 8),
        )

        # Frontier-side (+Y) Checkpoint Sandbag/Concrete & Scrap Barricade flanking the road (at X = +/-13.5, Y = +5.2)
        add_box(bm_g, FORT_REGIONS, (6.4, 1.8, 3.2), (sign * 13.8, 5.4, 1.6), "Concrete_Base", bevel=0.16, rot=(0, 0, sign * 16))
        add_box(bm_g, FORT_REGIONS, (5.8, 0.6, 1.6), (sign * 13.8, 5.6, 3.6), "Hazard_Stripe", bevel=0.06, rot=(0, 0, sign * 16))

    # Colossal Overhead Gate Archway Bridge & Truss Lintel (X = -11..+11, clear height Z = 14.2..19.2)
    add_box(bm_g, FORT_REGIONS, (22.4, 5.2, 3.6), (0.0, 0.0, 16.2), "Rust_BlastDoor", bevel=0.16)
    add_box(bm_g, FORT_REGIONS, (23.2, 5.8, 1.1), (0.0, 0.0, 18.4), "Dark_Girder", bevel=0.10)
    add_box(bm_g, FORT_REGIONS, (18.4, 5.4, 0.9), (0.0, 0.0, 14.3), "Hazard_Stripe", bevel=0.06)
    # Twin overhead frontier floodlights pointing +Y
    for lx in (-5.5, 5.5):
        add_box(bm_g, FORT_REGIONS, (1.6, 1.2, 1.1), (lx, 2.8, 17.2), "Dark_Girder", bevel=0.06, rot=(18, 0, 0))
        add_box(bm_g, FORT_REGIONS, (1.3, 0.3, 0.8), (lx, 3.35, 17.05), "Searchlight", bevel=0.03, rot=(18, 0, 0))

    gate_obj = finish_mesh("IronWallGateMesh", bm_g, mat, col)

    # 2. WatchtowerPost_Gate (Base Z=0..21.4, Footprint ~6.8x6.8, Sentry Cabin + Ladder + Searchlight)
    bm_w = bmesh.new()
    leg_xy = 2.65
    # 4 corner concrete footings + angled steel tower columns (Z = 0..13.6)
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            add_box(bm_w, FORT_REGIONS, (1.4, 1.4, 1.6), (sx * leg_xy, sy * leg_xy, 0.8), "Concrete_Base", bevel=0.10)
            add_box(bm_w, FORT_REGIONS, (0.65, 0.65, 13.2), (sx * 2.35, sy * 2.35, 7.2), "Dark_Girder", bevel=0.05)

    # X-brace horizontal & diagonal steel struts across 2 tiers
    for z_tier in (4.8, 9.4, 13.4):
        add_box(bm_w, FORT_REGIONS, (5.4, 0.45, 0.45), (0.0, -2.35, z_tier), "Dark_Girder", bevel=0.03)
        add_box(bm_w, FORT_REGIONS, (5.4, 0.45, 0.45), (0.0,  2.35, z_tier), "Dark_Girder", bevel=0.03)
        add_box(bm_w, FORT_REGIONS, (0.45, 5.4, 0.45), (-2.35, 0.0, z_tier), "Dark_Girder", bevel=0.03)
        add_box(bm_w, FORT_REGIONS, (0.45, 5.4, 0.45), ( 2.35, 0.0, z_tier), "Dark_Girder", bevel=0.03)
    for z_mid in (2.8, 7.1, 11.4):
        for sy in (-2.35, 2.35):
            add_box(bm_w, FORT_REGIONS, (5.8, 0.28, 0.28), (0.0, sy, z_mid), "Rust_BlastDoor", bevel=0.02, rot=(0, 38, 0))
        for sx in (-2.35, 2.35):
            add_box(bm_w, FORT_REGIONS, (0.28, 5.8, 0.28), (sx, 0.0, z_mid), "Rust_BlastDoor", bevel=0.02, rot=(38, 0, 0))

    # Side access steel ladder on -X side (Z = 0.5..14.2)
    for rail_y in (-0.55, 0.55):
        add_box(bm_w, FORT_REGIONS, (0.18, 0.18, 14.0), (-2.85, rail_y, 7.2), "Dark_Girder", bevel=0.02)
    for r_idx in range(11):
        add_box(bm_w, FORT_REGIONS, (0.16, 1.15, 0.14), (-2.85, 0.0, 1.2 + r_idx * 1.22), "Hazard_Stripe", bevel=0.02)

    # Elevated Timber Sentry Platform Deck (Z = 13.6..14.2, 7.4x7.4) + Corrugated Parapet Guard Walls
    add_box(bm_w, FORT_REGIONS, (7.4, 7.4, 0.65), (0.0, 0.0, 13.85), "Deck_Timber", bevel=0.08)
    add_box(bm_w, FORT_REGIONS, (7.5, 0.45, 3.2), (0.0,  3.5, 15.6), "Corrugated_Iron", bevel=0.06)
    add_box(bm_w, FORT_REGIONS, (7.5, 0.45, 3.2), (0.0, -3.5, 15.6), "Corrugated_Iron", bevel=0.06)
    add_box(bm_w, FORT_REGIONS, (0.45, 7.5, 3.2), ( 3.5, 0.0, 15.6), "Corrugated_Iron", bevel=0.06)
    add_box(bm_w, FORT_REGIONS, (0.45, 4.6, 3.2), (-3.5, 1.4, 15.6), "Corrugated_Iron", bevel=0.06)  # Gap for ladder entry!

    # Cabin corner posts + Sloped Corrugated Sheet-Metal Roof (Z = 19.4..20.8) + Radio Mast + Frontier Searchlight
    for sx in (-3.3, 3.3):
        for sy in (-3.3, 3.3):
            add_box(bm_w, FORT_REGIONS, (0.42, 0.42, 5.6), (sx, sy, 16.8), "Dark_Girder", bevel=0.04)
    add_box(bm_w, FORT_REGIONS, (8.4, 8.6, 0.48), (0.0, 0.0, 19.8), "Rust_BlastDoor", bevel=0.08, rot=(7, 0, 0))
    add_cyl(bm_w, FORT_REGIONS, 0.12, 0.06, 3.4, (2.6, -2.6, 21.4), "Dark_Girder", segs=8, axis="Z")
    # Frontier Searchlight mounted on +Y railing
    add_cyl(bm_w, FORT_REGIONS, 0.62, 0.52, 1.05, (0.0, 4.05, 17.35), "Dark_Girder", segs=10, axis="Y", rot=(20, 0, 0))
    add_cyl(bm_w, FORT_REGIONS, 0.54, 0.54, 0.16, (0.0, 4.55, 17.16), "Searchlight", segs=10, axis="Y", rot=(20, 0, 0))

    tower_obj = finish_mesh("WatchtowerMesh", bm_w, mat, col)
    return gate_obj, tower_obj


def export_single(obj: bpy.types.Object, filename: str) -> dict:
    obj.data.calc_loop_triangles()
    coords = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
    min_v = Vector((min(v.x for v in coords), min(v.y for v in coords), min(v.z for v in coords)))
    max_v = Vector((max(v.x for v in coords), max(v.y for v in coords), max(v.z for v in coords)))
    center = (min_v + max_v) * 0.5
    dims = max_v - min_v

    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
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
    obj.select_set(False)
    info = {
        "file": filename,
        "verts": len(obj.data.vertices),
        "tris": len(obj.data.loop_triangles),
        "sizeStuds": [round(dims.x, 3), round(dims.z, 3), round(dims.y, 3)],
        "robloxCenterOffsetFromGroundOrigin": [round(center.x, 3), round(center.z, 3), -round(center.y, 3)],
    }
    print("BATCH3_EXPORT |", json.dumps(info))
    return info


def render_batch3_previews(bandage, splint, medkit, gate_obj, tower_obj):
    scene = bpy.context.scene
    engines = {e.identifier for e in scene.render.bl_rna.properties["engine"].enum_items}
    scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in engines else "BLENDER_EEVEE"
    scene.render.resolution_x = 1600
    scene.render.resolution_y = 900
    scene.render.image_settings.file_format = "PNG"

    world = bpy.data.worlds.new("Batch3Studio")
    scene.world = world
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.048, 0.056, 0.068, 1.0)
    bg.inputs["Strength"].default_value = 1.0

    rig_col = bpy.data.collections.new("RenderRig")
    scene.collection.children.link(rig_col)

    def add_sun(name, rot_deg, energy, color):
        ld = bpy.data.lights.new(name, type="SUN")
        ld.energy = energy
        ld.color = color
        lo = bpy.data.objects.new(name, ld)
        rig_col.objects.link(lo)
        lo.rotation_euler = (math.radians(rot_deg[0]), math.radians(rot_deg[1]), math.radians(rot_deg[2]))

    add_sun("KeySun", (48, -22, 35), 3.6, (1.0, 0.96, 0.90))
    add_sun("RimSun", (58, 30, -145), 2.1, (0.74, 0.88, 1.0))

    cam_d = bpy.data.cameras.new("Cam")
    cam_d.lens = 38.0
    cam = bpy.data.objects.new("Cam", cam_d)
    rig_col.objects.link(cam)
    scene.camera = cam

    all_objs = [bandage, splint, medkit, gate_obj, tower_obj]

    # 1. Medical Items Studio Lineup
    for o in all_objs:
        o.hide_render = True
    for o in (bandage, splint, medkit):
        o.hide_render = False
    bandage.location = (-1.45, 0.0, 0.0)
    splint.location = (0.0, 0.0, 0.0)
    medkit.location = (1.55, 0.0, 0.0)
    cam.location = Vector((0.0, 3.8, 2.35))
    cam.rotation_euler = (Vector((0.05, 0.0, 0.0)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(OUT_DIR, "preview_medical_p1.png")
    bpy.ops.render.render(write_still=True)
    for o in (bandage, splint, medkit):
        o.location = (0.0, 0.0, 0.0)

    # 2. Frontier Landmarks Showcase (IronWallGate + WatchtowerPost_Gate together!)
    for o in all_objs:
        o.hide_render = True
    gate_obj.hide_render = False
    tower_obj.hide_render = False
    tower_obj.location = (20.0, 12.0, 0.0)  # Exact relative offset from Gate in ZoneConfig!
    cam_d.lens = 32.0
    cam.location = Vector((-24.0, 48.0, 22.0))
    cam.rotation_euler = (Vector((2.0, 2.0, 9.5)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(OUT_DIR, "preview_frontier_landmarks.png")
    bpy.ops.render.render(write_still=True)
    tower_obj.location = (0.0, 0.0, 0.0)
    for o in all_objs:
        o.hide_render = False


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0

    med_alb, med_orm = generate_medical_atlas(512)
    fort_alb, fort_orm = generate_fort_atlas(512)
    med_mat = make_mat("MedicalGear_PBR", med_alb, med_orm)
    fort_mat = make_mat("FrontierFort_PBR", fort_alb, fort_orm)

    med_col = bpy.data.collections.new("MedicalP1")
    fort_col = bpy.data.collections.new("FrontierLandmarksP1")
    scene.collection.children.link(med_col)
    scene.collection.children.link(fort_col)

    bandage, splint, medkit = build_medical_items(med_mat, med_col)
    gate_obj, tower_obj = build_frontier_landmarks(fort_mat, fort_col)

    metrics = {
        "Bandage": export_single(bandage, "Bandage.glb"),
        "Splint": export_single(splint, "Splint.glb"),
        "FieldMedkit": export_single(medkit, "FieldMedkit.glb"),
        "IronWallGate": export_single(gate_obj, "IronWallGate.glb"),
        "WatchtowerPost_Gate": export_single(tower_obj, "WatchtowerPost_Gate.glb"),
    }
    with open(os.path.join(OUT_DIR, "batch3_metrics.json"), "w", encoding="utf-8") as fh:
        json.dump(metrics, fh, indent=2)

    render_batch3_previews(bandage, splint, medkit, gate_obj, tower_obj)

    blend_path = os.path.join(OUT_DIR, "PropsAndWorldP1.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print("BATCH3_DONE |", blend_path)


if __name__ == "__main__":
    main()
