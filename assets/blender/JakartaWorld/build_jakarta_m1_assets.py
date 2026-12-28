"""
Blender 5.2 headless 3D generator for Beyond the Wall Milestone 1 (Paket 1A + 1B):
South Jakarta & Ciliwung Valley 2.3 km World Assets + SafeShelter Compound + Stations + Dummy Kit.

Paket 1A - Hero Rock & Cliff Meshes (JakartaRock_Albedo.png -> JakartaRock_AlbedoDecal):
1. CiliwungCliffWall.glb     (36w x 11d x 26h studs: stratified tropical river-gorge bluff + mossy crown + muddy undercut)
2. TropicalRockOutcrop.glb   (13w x 10d x 7.8h studs: mossy volcanic/limestone jungle boulder cluster)
3. CraterBasaltSpire.glb     (9.6w x 8.8d x 21h studs: tilted columnar basalt spire + glowing scorched fissure base)

Paket 1B - SafeShelter Compound, Interactive Stations & Convoy Board (FrontierFort_Albedo.png -> FrontierFort_AlbedoDecal 79381155418985):
4. IronWall_Segment.glb      (32.0w x 5.2d x 18.8h studs: exact curtain-wall match to IronWallGate 103633704192120)
5. IronWall_CornerBastion.glb(9.8w x 9.8d x 21.6h studs: reinforced octagonal corner turret + searchlight)
6. ShelterMedicalStation.glb (8.2w x 4.0d x 7.6h studs: steel/timber field-triage table Z=2.8 + overhead light gantry + cross backboard)
7. PerkBench.glb             (7.8w x 3.8d x 7.2h studs: weaponsmith & mastery workbench + machinist vise + tool pegboard + lockers)
8. ConvoyDropOffBoard.glb    (6.8w x 2.6d x 8.4h studs: A-frame tactical route dispatch board + rain canopy + radio mast)

Paket 1B - R15 AJU DuelTestDummy Armor Kit (JakartaRock_Albedo.png -> JakartaRock_AlbedoDecal):
9. DummyHeadSack.glb         (1.36w x 1.36d x 1.44h studs: stitched burlap sack hood + iron neck ring, origin at Head center)
10. DummyTorsoPad.glb        (2.26w x 1.32d x 2.24h studs: burlap & timber-slat training vest + scrap bullseye plate, origin at UpperTorso center)

Coordinate convention (1 Blender unit = 1 Roblox stud):
- Blender +Y = Forward / Front (-Z in Roblox after CFrame.Angles(0, math.pi, 0))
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

# Exact match to PropsAndWorld/build_medical_and_world_p1.py so IronWall_Segment shares FrontierFort_AlbedoDecal (79381155418985)
FORT_REGIONS = {
    "Corrugated_Iron": (0.018, 0.018, 0.315, 0.482),
    "Dark_Girder":     (0.018, 0.518, 0.315, 0.982),
    "Rust_BlastDoor":  (0.351, 0.018, 0.648, 0.482),
    "Concrete_Base":   (0.351, 0.518, 0.648, 0.982),
    "Deck_Timber":     (0.684, 0.018, 0.982, 0.482),
    "Hazard_Stripe":   (0.684, 0.518, 0.825, 0.982),
    "Searchlight":     (0.842, 0.518, 0.982, 0.982),
}

# Dedicated 512x512 RGB Atlas for South Jakarta Cliffs, Crater Basalt, Medical Cross & Burlap Dummy Kit
ROCK_REGIONS = {
    "Ciliwung_Stone":  (0.018, 0.018, 0.315, 0.482),
    "Tropical_Moss":   (0.018, 0.518, 0.315, 0.982),
    "Crater_Basalt":   (0.351, 0.018, 0.648, 0.482),
    "Magma_Fissure":   (0.351, 0.518, 0.648, 0.982),
    "Dummy_Burlap":    (0.684, 0.018, 0.982, 0.482),
    "Dummy_Timber":    (0.684, 0.518, 0.825, 0.982),
    "Scrap_TargetRed": (0.842, 0.518, 0.982, 0.982),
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


def _save_rgb_png(path: str, arr_rgba: np.ndarray, colorspace: str = "sRGB") -> bpy.types.Image:
    h, w, _ = arr_rgba.shape
    img = bpy.data.images.new(os.path.basename(path), width=w, height=h, alpha=False, float_buffer=False)
    img.colorspace_settings.name = colorspace
    img.pixels.foreach_set(arr_rgba.ravel())
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    img.pack()
    return img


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
            mix_t = np.clip((n - 0.36) * 2.0, 0.0, 1.0)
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
    img_alb = _save_rgb_png(os.path.join(TEX_DIR, "FrontierFort_Albedo.png"), albedo, "sRGB")
    img_orm = _save_rgb_png(os.path.join(TEX_DIR, "FrontierFort_ORM.png"), orm, "Non-Color")
    return img_alb, img_orm


def generate_rock_and_dummy_atlas(size: int = 512):
    albedo = np.ones((size, size, 4), dtype=np.float32)
    rough = np.full((size, size, 4), 0.82, dtype=np.float32)
    metal = np.zeros((size, size, 4), dtype=np.float32)
    metal[:, :, 3] = 1.0

    cw, rh = size // 3, size // 2
    mid_c2 = 2 * cw + (size - 2 * cw) // 2

    def tile(x0, x1, y0, y1, b_rgb, v_rgb, r_val, m_val, pat: str, seed: int):
        th, tw = y1 - y0, x1 - x0
        n = _fbm(th, tw, seed)
        yy = np.linspace(0.0, 1.0, th, dtype=np.float32)[:, None]
        xx = np.linspace(0.0, 1.0, tw, dtype=np.float32)[None, :]
        if pat == "strata":
            bands = np.sin((yy * 16.0 + n * 2.2) * math.pi) * 0.5 + 0.5
            mix_t = np.clip(bands * 0.55 + n * 0.45, 0.0, 1.0)
        elif pat == "moss":
            clumps = np.clip((n - 0.30) * 1.8, 0.0, 1.0)
            mix_t = clumps
        elif pat == "basalt":
            cols = np.abs(np.sin(xx * 18.0 * math.pi))
            mix_t = np.clip(cols * 0.48 + n * 0.52, 0.0, 1.0)
        elif pat == "magma":
            cracks = np.clip(1.0 - np.abs(n - 0.50) * 7.5, 0.0, 1.0)
            mix_t = cracks
        elif pat == "burlap":
            weave = (np.sin(xx * 48.0 * math.pi) ** 2 + np.sin(yy * 48.0 * math.pi) ** 2) * 0.28
            mix_t = np.clip(weave + n * 0.52, 0.0, 1.0)
        elif pat == "timber":
            planks = np.sin((yy * 14.0 + n * 1.2) * math.pi) ** 2
            mix_t = np.clip(planks * 0.5 + n * 0.5, 0.0, 1.0)
        else:
            # Target crimson iron plate
            ring = np.hypot(xx - 0.5, yy - 0.5)
            bullseye = ((np.sin(ring * 18.0 * math.pi) > 0.0)).astype(np.float32)
            mix_t = np.clip(bullseye * 0.72 + n * 0.28, 0.0, 1.0)
        b = np.array(b_rgb, dtype=np.float32)[None, None, :]
        v = np.array(v_rgb, dtype=np.float32)[None, None, :]
        albedo[y0:y1, x0:x1, :3] = np.clip(b + (v - b) * mix_t[:, :, None], 0.0, 1.0)
        rough[y0:y1, x0:x1, :3] = r_val
        metal[y0:y1, x0:x1, :3] = m_val

    tile(0, cw, 0, rh, (0.28, 0.24, 0.20), (0.49, 0.44, 0.37), 0.88, 0.02, "strata", 711)
    tile(0, cw, rh, size, (0.16, 0.28, 0.14), (0.34, 0.48, 0.24), 0.90, 0.0, "moss", 722)
    tile(cw, 2 * cw, 0, rh, (0.11, 0.11, 0.13), (0.25, 0.25, 0.29), 0.76, 0.10, "basalt", 733)
    tile(cw, 2 * cw, rh, size, (0.18, 0.12, 0.10), (0.96, 0.36, 0.12), 0.52, 0.05, "magma", 744)
    tile(2 * cw, size, 0, rh, (0.48, 0.39, 0.26), (0.68, 0.58, 0.42), 0.92, 0.0, "burlap", 755)
    tile(2 * cw, mid_c2, rh, size, (0.32, 0.21, 0.12), (0.52, 0.36, 0.22), 0.82, 0.0, "timber", 766)
    tile(mid_c2, size, rh, size, (0.28, 0.26, 0.25), (0.78, 0.20, 0.16), 0.58, 0.45, "target", 777)

    orm = np.ones((size, size, 4), dtype=np.float32)
    orm[:, :, 1] = rough[:, :, 0]
    orm[:, :, 2] = metal[:, :, 0]
    img_alb = _save_rgb_png(os.path.join(TEX_DIR, "JakartaRock_Albedo.png"), albedo, "sRGB")
    img_orm = _save_rgb_png(os.path.join(TEX_DIR, "JakartaRock_ORM.png"), orm, "Non-Color")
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


def add_sculpted_rock_lobe(
    bm,
    rmap,
    radii: tuple[float, float, float],
    center: tuple[float, float, float],
    region_rock: str,
    region_top: str | None,
    seed: int,
    subdiv: int = 2,
    rot=(0.0, 0.0, 0.0),
):
    """Build a crisp faceted geological rock mass using perturbed icosphere facets."""
    prev = set(bm.faces)
    res = bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0)
    verts = res["verts"]
    rng = np.random.default_rng(seed)
    for v in verts:
        p = v.co.copy()
        # Deterministic directional planar ridge faceting
        ridge = 0.82 + 0.28 * math.sin(p.x * 3.1 + seed) * math.cos(p.z * 2.7)
        jitter = float(rng.uniform(0.88, 1.12))
        v.co.x = p.x * radii[0] * ridge * jitter
        v.co.y = p.y * radii[1] * ridge * jitter
        # Flatten bottom slightly so rock sits solidly into Voxel terrain
        z_scaled = p.z * radii[2] * jitter
        if z_scaled < -radii[2] * 0.65:
            z_scaled = -radii[2] * 0.65
        v.co.z = z_scaled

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

    if region_top:
        top_faces = [f for f in nf if f.normal.z > 0.58]
        side_faces = [f for f in nf if f.normal.z <= 0.58]
        assign_uvs(bm, rmap, region_rock, side_faces)
        assign_uvs(bm, rmap, region_top, top_faces)
    else:
        assign_uvs(bm, rmap, region_rock, nf)


def finish_mesh(name: str, bm: bmesh.types.BMesh, mat, col, smooth_deg: float = 34.0) -> bpy.types.Object:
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
        bpy.ops.object.shade_auto_smooth(use_auto_smooth=True, angle=math.radians(smooth_deg))
    except Exception:
        bpy.ops.object.shade_smooth()
    obj.select_set(False)
    return obj


# Paket 1A: 3 Hero Rock & Cliff Meshes
def build_hero_rocks(mat_rock, col):
    # 1. CiliwungCliffWall (36w x 11d x 26h studs, Z=0..26)
    bm_c = bmesh.new()
    lobe_specs = [
        ((-11.5, 0.0, 9.5), (8.2, 4.8, 10.5), 101, (4, -6, 8)),
        ((0.0, -0.4, 12.0), (10.4, 5.4, 13.0), 102, (-3, 4, -5)),
        ((11.5, 0.2, 9.0), (8.0, 4.6, 10.0), 103, (5, 5, -12)),
        ((-6.2, 1.4, 19.5), (7.6, 4.2, 7.2), 104, (-6, 2, 10)),
        ((6.4, 1.0, 18.8), (7.4, 4.0, 7.0), 105, (4, -4, -9)),
        ((0.0, 2.2, 3.2), (14.5, 5.2, 3.8), 106, (0, 0, 3)),
    ]
    for pos, rad, seed, rot in lobe_specs:
        add_sculpted_rock_lobe(bm_c, ROCK_REGIONS, rad, pos, "Ciliwung_Stone", "Tropical_Moss", seed, subdiv=2, rot=rot)
    cliff = finish_mesh("CiliwungCliffWallMesh", bm_c, mat_rock, col, smooth_deg=26.0)

    # 2. TropicalRockOutcrop (13w x 10d x 7.8h studs, Z=0..7.8)
    bm_o = bmesh.new()
    outcrop_specs = [
        ((0.0, 0.0, 3.6), (4.6, 3.8, 4.2), 201, (5, -8, 14)),
        ((-3.8, 0.8, 2.2), (3.1, 2.6, 2.6), 202, (-8, 10, -22)),
        ((3.6, -0.7, 2.5), (3.3, 2.8, 2.9), 203, (6, 6, 30)),
        ((0.6, 2.6, 1.6), (2.5, 2.2, 1.9), 204, (0, -5, 12)),
    ]
    for pos, rad, seed, rot in outcrop_specs:
        add_sculpted_rock_lobe(bm_o, ROCK_REGIONS, rad, pos, "Ciliwung_Stone", "Tropical_Moss", seed, subdiv=2, rot=rot)
    outcrop = finish_mesh("TropicalRockOutcropMesh", bm_o, mat_rock, col, smooth_deg=28.0)

    # 3. CraterBasaltSpire (9.6w x 8.8d x 21h studs, Z=0..21: tilted hexagonal basalt columns + magma fissure base)
    bm_s = bmesh.new()
    add_sculpted_rock_lobe(bm_s, ROCK_REGIONS, (4.6, 4.2, 2.8), (0.0, 0.0, 1.6), "Magma_Fissure", None, 301, subdiv=2)
    cols = [
        ((0.0, 0.0, 10.5), 1.9, 0.85, 19.5, (8, -6, 15)),
        ((-2.1, 0.7, 7.2), 1.45, 0.75, 13.5, (11, -9, 35)),
        ((2.0, -0.6, 8.0), 1.5, 0.80, 15.0, (6, -4, -20)),
        ((0.4, 2.0, 5.4), 1.3, 0.75, 9.8, (14, 3, 50)),
        ((-1.2, -1.9, 6.0), 1.35, 0.70, 11.2, (5, -10, -40)),
    ]
    for pos, r1, r2, h, rot in cols:
        add_cyl(bm_s, ROCK_REGIONS, r1, r2, h, pos, "Crater_Basalt", segs=6, axis="Z", rot=rot)
    spire = finish_mesh("CraterBasaltSpireMesh", bm_s, mat_rock, col, smooth_deg=22.0)

    return cliff, outcrop, spire


# Paket 1B: SafeShelter Compound Walls, Stations & Convoy Board
def build_shelter_architecture(mat_fort, col):
    # 4. IronWall_Segment (32.0w x 5.2d x 18.8h studs, Z=0..18.8 - exact profile match to IronWallGate)
    bm_w = bmesh.new()
    add_box(bm_w, FORT_REGIONS, (32.2, 5.2, 3.2), (0.0, 0.0, 1.6), "Concrete_Base", bevel=0.20)
    add_box(bm_w, FORT_REGIONS, (32.0, 3.6, 14.8), (0.0, 0.0, 10.4), "Corrugated_Iron", bevel=0.12)
    add_box(bm_w, FORT_REGIONS, (32.2, 4.4, 1.4), (0.0, 0.0, 18.1), "Dark_Girder", bevel=0.10)
    add_box(bm_w, FORT_REGIONS, (30.4, 4.0, 4.2), (0.0, 0.0, 7.2), "Rust_BlastDoor", bevel=0.10)
    add_box(bm_w, FORT_REGIONS, (30.6, 4.1, 0.85), (0.0, 0.0, 3.6), "Hazard_Stripe", bevel=0.04)
    for bx in (-12.8, -6.4, 0.0, 6.4, 12.8):
        add_box(bm_w, FORT_REGIONS, (1.15, 4.6, 18.4), (bx, 0.0, 9.2), "Dark_Girder", bevel=0.08)
        add_box(bm_w, FORT_REGIONS, (1.35, 6.0, 4.5), (bx, 0.0, 2.25), "Concrete_Base", bevel=0.12)
    wall_seg = finish_mesh("IronWallSegmentMesh", bm_w, mat_fort, col)

    # 5. IronWall_CornerBastion (9.8w x 9.8d x 21.6h studs, Z=0..21.6 octagonal corner turret)
    bm_b = bmesh.new()
    add_cyl(bm_b, FORT_REGIONS, 5.2, 4.8, 4.2, (0.0, 0.0, 2.1), "Concrete_Base", segs=8, axis="Z")
    add_cyl(bm_b, FORT_REGIONS, 4.6, 4.4, 15.2, (0.0, 0.0, 11.6), "Corrugated_Iron", segs=8, axis="Z")
    add_cyl(bm_b, FORT_REGIONS, 4.9, 4.9, 1.6, (0.0, 0.0, 19.6), "Dark_Girder", segs=8, axis="Z")
    add_cyl(bm_b, FORT_REGIONS, 4.75, 4.75, 2.4, (0.0, 0.0, 8.2), "Rust_BlastDoor", segs=8, axis="Z")
    add_cyl(bm_b, FORT_REGIONS, 4.78, 4.78, 0.8, (0.0, 0.0, 4.5), "Hazard_Stripe", segs=8, axis="Z")
    for ang_deg in range(0, 360, 90):
        rad = math.radians(ang_deg + 45)
        px, py = math.cos(rad) * 4.5, math.sin(rad) * 4.5
        add_box(bm_b, FORT_REGIONS, (0.95, 0.95, 20.4), (px, py, 10.2), "Dark_Girder", bevel=0.06, rot=(0, 0, ang_deg + 45))
    # Top searchlight beacon
    add_cyl(bm_b, FORT_REGIONS, 0.55, 0.45, 1.0, (0.0, 2.6, 20.9), "Dark_Girder", segs=10, axis="Y", rot=(16, 0, 0))
    add_cyl(bm_b, FORT_REGIONS, 0.48, 0.48, 0.16, (0.0, 3.08, 20.75), "Searchlight", segs=10, axis="Y", rot=(16, 0, 0))
    bastion = finish_mesh("IronWallCornerBastionMesh", bm_b, mat_fort, col)

    # 6. ShelterMedicalStation (8.2w x 4.0d x 7.6h studs, tabletop strictly at Z = 2.80 so existing display props rest cleanly!)
    bm_m = bmesh.new()
    # 4 heavy steel legs + lower storage shelf
    for sx in (-3.6, 3.6):
        for sy in (-1.4, 1.4):
            add_box(bm_m, FORT_REGIONS, (0.34, 0.34, 2.68), (sx, sy, 1.34), "Dark_Girder", bevel=0.03)
    add_box(bm_m, FORT_REGIONS, (7.4, 2.9, 0.22), (0.0, 0.0, 0.72), "Corrugated_Iron", bevel=0.03)
    # Supply crates under shelf
    add_box(bm_m, FORT_REGIONS, (2.2, 2.1, 1.25), (-2.1, 0.0, 1.46), "Rust_BlastDoor", bevel=0.05)
    add_box(bm_m, FORT_REGIONS, (2.4, 2.0, 1.15), (1.8, 0.05, 1.41), "Concrete_Base", bevel=0.05, rot=(0, 0, -6))
    # Main Timber & Steel Tabletop (top surface Z = 2.80!)
    add_box(bm_m, FORT_REGIONS, (8.0, 3.4, 0.32), (0.0, 0.0, 2.64), "Deck_Timber", bevel=0.05)
    add_box(bm_m, FORT_REGIONS, (8.12, 3.52, 0.12), (0.0, 0.0, 2.54), "Dark_Girder", bevel=0.02)
    # Rear upright triage backboard + overhead twin work-lamp gantry (Z=2.8..7.5)
    for sx in (-3.7, 3.7):
        add_box(bm_m, FORT_REGIONS, (0.30, 0.30, 4.7), (sx, -1.55, 5.15), "Dark_Girder", bevel=0.03)
        add_box(bm_m, FORT_REGIONS, (0.28, 1.65, 0.26), (sx, -0.82, 7.38), "Dark_Girder", bevel=0.03)
    add_box(bm_m, FORT_REGIONS, (7.6, 0.28, 0.28), (0.0, -0.05, 7.42), "Dark_Girder", bevel=0.03)
    add_box(bm_m, FORT_REGIONS, (7.2, 0.22, 2.5), (0.0, -1.55, 4.45), "Corrugated_Iron", bevel=0.04)
    # Medical Cross emblem on backboard (bright lens white + rust-red cross bars)
    add_box(bm_m, FORT_REGIONS, (1.75, 0.12, 1.75), (0.0, -1.42, 4.48), "Concrete_Base", bevel=0.03)
    add_box(bm_m, FORT_REGIONS, (1.25, 0.14, 0.42), (0.0, -1.36, 4.48), "Hazard_Stripe", bevel=0.02)
    add_box(bm_m, FORT_REGIONS, (0.42, 0.14, 1.25), (0.0, -1.36, 4.48), "Hazard_Stripe", bevel=0.02)
    # Twin overhead work lamps aimed down at triage tabletop
    for lx in (-2.0, 2.0):
        add_box(bm_m, FORT_REGIONS, (1.05, 0.72, 0.34), (lx, -0.05, 7.16), "Dark_Girder", bevel=0.03)
        add_box(bm_m, FORT_REGIONS, (0.88, 0.56, 0.10), (lx, -0.05, 6.96), "Searchlight", bevel=0.02)
    med_station = finish_mesh("ShelterMedicalStationMesh", bm_m, mat_fort, col)

    # 7. PerkBench (7.8w x 3.8d x 7.2h studs: Mastery & Weaponsmith Workbench + Machinist Vise + Tool Pegboard)
    bm_p = bmesh.new()
    # Heavy steel workbench legs + dual steel tool drawers
    for sx in (-3.4, 3.4):
        for sy in (-1.35, 1.35):
            add_box(bm_p, FORT_REGIONS, (0.38, 0.38, 2.75), (sx, sy, 1.375), "Dark_Girder", bevel=0.03)
    add_box(bm_p, FORT_REGIONS, (2.6, 2.6, 2.1), (-1.9, 0.0, 1.45), "Rust_BlastDoor", bevel=0.05)
    for dz in (0.95, 1.55, 2.12):
        add_box(bm_p, FORT_REGIONS, (2.3, 0.12, 0.44), (-1.9, 1.32, dz), "Corrugated_Iron", bevel=0.02)
        add_box(bm_p, FORT_REGIONS, (0.75, 0.16, 0.10), (-1.9, 1.40, dz), "Hazard_Stripe", bevel=0.01)
    # Lower ammo/parts crate on right side
    add_box(bm_p, FORT_REGIONS, (2.7, 2.4, 0.22), (1.8, 0.0, 0.58), "Dark_Girder", bevel=0.02)
    add_box(bm_p, FORT_REGIONS, (2.2, 1.8, 1.15), (1.8, 0.0, 1.26), "Concrete_Base", bevel=0.04)
    # Thick timber butcher-block top (Z=2.85) + steel edge band
    add_box(bm_p, FORT_REGIONS, (7.6, 3.2, 0.38), (0.0, 0.0, 2.86), "Deck_Timber", bevel=0.05)
    add_box(bm_p, FORT_REGIONS, (7.72, 3.32, 0.12), (0.0, 0.0, 2.72), "Hazard_Stripe", bevel=0.02)
    # Cast-iron Machinist Vise mounted front-right (+X, +Y)
    add_box(bm_p, FORT_REGIONS, (0.82, 0.96, 0.56), (2.65, 1.22, 3.30), "Dark_Girder", bevel=0.04)
    add_box(bm_p, FORT_REGIONS, (0.86, 0.24, 0.68), (2.65, 1.62, 3.38), "Corrugated_Iron", bevel=0.03)
    add_cyl(bm_p, FORT_REGIONS, 0.08, 0.08, 0.85, (2.65, 1.88, 3.32), "Searchlight", segs=8, axis="Y")
    add_cyl(bm_p, FORT_REGIONS, 0.05, 0.05, 0.95, (2.65, 2.22, 3.32), "Hazard_Stripe", segs=8, axis="X")
    # Anvil / sharpening block on left tabletop
    add_box(bm_p, FORT_REGIONS, (1.35, 0.72, 0.44), (-2.1, 0.35, 3.26), "Dark_Girder", bevel=0.04)
    # Rear tool pegboard & weapon rack frame (Z=3.05..6.85)
    for sx in (-3.5, 3.5):
        add_box(bm_p, FORT_REGIONS, (0.30, 0.30, 4.1), (sx, -1.45, 5.05), "Dark_Girder", bevel=0.03)
    add_box(bm_p, FORT_REGIONS, (6.8, 0.18, 3.1), (0.0, -1.45, 4.75), "Corrugated_Iron", bevel=0.03)
    add_box(bm_p, FORT_REGIONS, (7.2, 0.32, 0.30), (0.0, -1.45, 6.85), "Rust_BlastDoor", bevel=0.03)
    # Hanging wrench/bar tool silhouettes on pegboard + overhead lamp
    for tx, th in ((-2.2, 1.4), (-1.2, 1.8), (0.0, 1.5), (1.2, 1.9), (2.2, 1.2)):
        add_box(bm_p, FORT_REGIONS, (0.20, 0.12, th), (tx, -1.32, 4.85), "Dark_Girder", bevel=0.02)
    add_box(bm_p, FORT_REGIONS, (1.8, 0.95, 0.24), (0.0, -0.85, 7.02), "Dark_Girder", bevel=0.03)
    add_box(bm_p, FORT_REGIONS, (1.5, 0.65, 0.10), (0.0, -0.78, 6.88), "Searchlight", bevel=0.02)
    perk_bench = finish_mesh("PerkBenchMesh", bm_p, mat_fort, col)

    # 8. ConvoyDropOffBoard (6.8w x 2.6d x 8.4h studs: A-frame Tactical Dispatch Map Board + Corrugated Rain Canopy + Radio Mast)
    bm_cb = bmesh.new()
    # Twin concrete plinth blocks + A-frame steel legs
    for sx in (-2.75, 2.75):
        add_box(bm_cb, FORT_REGIONS, (1.1, 2.2, 0.75), (sx, 0.0, 0.375), "Concrete_Base", bevel=0.06)
        add_box(bm_cb, FORT_REGIONS, (0.36, 0.36, 6.8), (sx, -0.35, 3.95), "Dark_Girder", bevel=0.03, rot=(5, 0, 0))
        add_box(bm_cb, FORT_REGIONS, (0.30, 0.30, 6.6), (sx, 0.35, 3.85), "Dark_Girder", bevel=0.03, rot=(-5, 0, 0))
    # Lower hazard bumper bar
    add_box(bm_cb, FORT_REGIONS, (5.8, 0.28, 0.42), (0.0, 0.22, 1.65), "Hazard_Stripe", bevel=0.03)
    # Main tactical display cabinet (Z = 2.6..6.2, front face at Y = +0.28 ready for SurfaceGui!)
    add_box(bm_cb, FORT_REGIONS, (5.8, 0.48, 3.6), (0.0, 0.0, 4.4), "Dark_Girder", bevel=0.05)
    add_box(bm_cb, FORT_REGIONS, (5.2, 0.10, 3.05), (0.0, 0.26, 4.4), "Deck_Timber", bevel=0.02)
    # Pitched corrugated iron rain canopy (Z = 6.95) + top beacon floodlight + side radio antenna mast
    add_box(bm_cb, FORT_REGIONS, (6.8, 2.55, 0.26), (0.0, 0.15, 7.05), "Corrugated_Iron", bevel=0.04, rot=(10, 0, 0))
    add_box(bm_cb, FORT_REGIONS, (6.9, 0.32, 0.28), (0.0, 1.32, 6.82), "Rust_BlastDoor", bevel=0.03)
    add_box(bm_cb, FORT_REGIONS, (1.2, 0.65, 0.28), (0.0, 1.10, 6.62), "Dark_Girder", bevel=0.02)
    add_box(bm_cb, FORT_REGIONS, (0.98, 0.42, 0.10), (0.0, 1.12, 6.46), "Searchlight", bevel=0.02)
    add_cyl(bm_cb, FORT_REGIONS, 0.10, 0.05, 3.2, (2.82, -0.35, 8.2), "Dark_Girder", segs=8, axis="Z")
    add_cyl(bm_cb, FORT_REGIONS, 0.16, 0.16, 0.22, (2.82, -0.35, 9.75), "Hazard_Stripe", segs=8, axis="Z")
    convoy_board = finish_mesh("ConvoyDropOffBoardMesh", bm_cb, mat_fort, col)

    return wall_seg, bastion, med_station, perk_bench, convoy_board


# Paket 1B: R15 AJU DuelTestDummy Armor Kit (Centered on Part Origin)
def build_dummy_kit(mat_rock, col):
    # 9. DummyHeadSack (Centered at (0,0,0) matching R15 Head ~1.2x1.2x1.2 studs)
    bm_h = bmesh.new()
    add_box(bm_h, ROCK_REGIONS, (1.30, 1.32, 1.34), (0.0, 0.0, 0.04), "Dummy_Burlap", bevel=0.22)
    # Tied burlap top knot + iron collar band + stitched target patch on front (+Y)
    add_box(bm_h, ROCK_REGIONS, (0.48, 0.36, 0.34), (-0.18, -0.15, 0.80), "Dummy_Burlap", bevel=0.08, rot=(12, -18, 15))
    add_cyl(bm_h, ROCK_REGIONS, 0.56, 0.60, 0.20, (0.0, 0.0, -0.58), "Crater_Basalt", segs=12, axis="Z")
    add_box(bm_h, ROCK_REGIONS, (0.72, 0.08, 0.72), (0.0, 0.66, 0.06), "Scrap_TargetRed", bevel=0.03)
    head_sack = finish_mesh("DummyHeadSackMesh", bm_h, mat_rock, col)

    # 10. DummyTorsoPad (Centered at (0,0,0) matching R15 UpperTorso ~2.0x1.0x1.6 studs)
    bm_t = bmesh.new()
    add_box(bm_t, ROCK_REGIONS, (2.14, 1.18, 1.72), (0.0, 0.0, 0.0), "Dummy_Burlap", bevel=0.14)
    # Vertical wooden training slats on back & flanks + iron bullseye plate strapped across chest (+Y)
    for sx in (-0.72, 0.0, 0.72):
        add_box(bm_t, ROCK_REGIONS, (0.38, 0.12, 1.66), (sx, -0.60, 0.0), "Dummy_Timber", bevel=0.03)
    for sz in (-0.48, 0.48):
        add_box(bm_t, ROCK_REGIONS, (2.22, 1.26, 0.18), (0.0, 0.0, sz), "Crater_Basalt", bevel=0.02)
    add_cyl(bm_t, ROCK_REGIONS, 0.62, 0.62, 0.12, (0.0, 0.62, 0.04), "Scrap_TargetRed", segs=12, axis="Y")
    torso_pad = finish_mesh("DummyTorsoPadMesh", bm_t, mat_rock, col)

    return head_sack, torso_pad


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
        "robloxCenterOffsetFromOrigin": [round(center.x, 3), round(center.z, 3), -round(center.y, 3)],
    }
    print("JAKARTA_M1_EXPORT |", json.dumps(info))
    return info


def render_m1_contact_sheets(rocks, shelter, dummy):
    scene = bpy.context.scene
    engines = {e.identifier for e in scene.render.bl_rna.properties["engine"].enum_items}
    scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in engines else "BLENDER_EEVEE"
    scene.render.resolution_x = 1600
    scene.render.resolution_y = 900
    scene.render.image_settings.file_format = "PNG"

    world = bpy.data.worlds.new("JakartaM1Studio")
    scene.world = world
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.055, 0.065, 0.078, 1.0)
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

    add_sun("KeySun", (48, -24, 34), 3.8, (1.0, 0.96, 0.90))
    add_sun("RimSun", (58, 28, -142), 2.2, (0.74, 0.88, 1.0))

    cam_d = bpy.data.cameras.new("Cam")
    cam_d.lens = 35.0
    cam = bpy.data.objects.new("Cam", cam_d)
    rig_col.objects.link(cam)
    scene.camera = cam

    all_objs = list(rocks) + list(shelter) + list(dummy)

    # Sheet 1: Rocks + Dummy Kit
    for o in all_objs:
        o.hide_render = True
    cliff, outcrop, spire = rocks
    head_sack, torso_pad = dummy
    for o in (cliff, outcrop, spire, head_sack, torso_pad):
        o.hide_render = False
    cliff.location = (-18.0, -4.0, 0.0)
    outcrop.location = (6.0, 2.0, 0.0)
    spire.location = (22.0, -2.0, 0.0)
    torso_pad.location = (13.5, 8.0, 2.8)
    head_sack.location = (13.5, 8.0, 4.45)
    cam.location = Vector((2.0, 46.0, 21.0))
    cam.rotation_euler = (Vector((1.0, 0.0, 9.5)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(OUT_DIR, "preview_jakarta_m1_rocks_dummy.png")
    bpy.ops.render.render(write_still=True)

    # Sheet 2: SafeShelter Wall, Bastion, MedicalStation, PerkBench & ConvoyDropOffBoard
    for o in all_objs:
        o.hide_render = True
        o.location = (0.0, 0.0, 0.0)
    wall_seg, bastion, med_station, perk_bench, convoy_board = shelter
    for o in shelter:
        o.hide_render = False
    wall_seg.location = (-8.0, -10.0, 0.0)
    bastion.location = (13.0, -10.0, 0.0)
    med_station.location = (-14.0, 3.5, 0.0)
    perk_bench.location = (-2.0, 3.5, 0.0)
    convoy_board.location = (10.0, 3.5, 0.0)
    cam.location = Vector((-1.0, 34.0, 16.5))
    cam.rotation_euler = (Vector((-1.0, -2.0, 6.2)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(OUT_DIR, "preview_jakarta_m1_shelter_stations.png")
    bpy.ops.render.render(write_still=True)

    for o in all_objs:
        o.location = (0.0, 0.0, 0.0)
        o.hide_render = False


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0

    fort_alb, fort_orm = generate_fort_atlas(512)
    rock_alb, rock_orm = generate_rock_and_dummy_atlas(512)
    mat_fort = make_mat("FrontierFort_PBR", fort_alb, fort_orm)
    mat_rock = make_mat("JakartaRock_PBR", rock_alb, rock_orm)

    col_m1 = bpy.data.collections.new("JakartaWorldM1")
    scene.collection.children.link(col_m1)

    rocks = build_hero_rocks(mat_rock, col_m1)
    shelter = build_shelter_architecture(mat_fort, col_m1)
    dummy = build_dummy_kit(mat_rock, col_m1)

    export_map = {
        "CiliwungCliffWall": (rocks[0], "CiliwungCliffWall.glb"),
        "TropicalRockOutcrop": (rocks[1], "TropicalRockOutcrop.glb"),
        "CraterBasaltSpire": (rocks[2], "CraterBasaltSpire.glb"),
        "IronWall_Segment": (shelter[0], "IronWall_Segment.glb"),
        "IronWall_CornerBastion": (shelter[1], "IronWall_CornerBastion.glb"),
        "ShelterMedicalStation": (shelter[2], "ShelterMedicalStation.glb"),
        "PerkBench": (shelter[3], "PerkBench.glb"),
        "ConvoyDropOffBoard": (shelter[4], "ConvoyDropOffBoard.glb"),
        "DummyHeadSack": (dummy[0], "DummyHeadSack.glb"),
        "DummyTorsoPad": (dummy[1], "DummyTorsoPad.glb"),
    }

    metrics = {}
    for key, (obj, fname) in export_map.items():
        metrics[key] = export_single(obj, fname)

    with open(os.path.join(OUT_DIR, "jakarta_m1_metrics.json"), "w", encoding="utf-8") as fh:
        json.dump(metrics, fh, indent=2)

    render_m1_contact_sheets(rocks, shelter, dummy)
    blend_path = os.path.join(OUT_DIR, "JakartaWorldM1.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print("JAKARTA_M1_DONE |", blend_path)


if __name__ == "__main__":
    main()
