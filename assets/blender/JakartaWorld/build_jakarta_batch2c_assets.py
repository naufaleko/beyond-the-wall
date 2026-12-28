"""
Blender 5.2 headless 3D generator for Beyond the Wall Milestone 2 (Batch 2C):
SmugglerCamp Outlaw Props, Overgrown South Jakarta Tropical Foliage & Ring 3 Scorched Volcanic Shells.
"""

import json
import math
import os
import bpy
import bmesh
from mathutils import Matrix, Vector

OUT_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(OUT_DIR, "..", "..", ".."))
PBR_1K_DIR = os.path.join(REPO_ROOT, "tools", "pbr-pipeline", "generated_1k")

CAMP_REGIONS = {
    "Banyan_Bark":       (0.018, 0.018, 0.315, 0.482),
    "Tropical_Foliage":  (0.018, 0.518, 0.315, 0.982),
    "Smuggler_Tarp":     (0.351, 0.018, 0.648, 0.482),
    "Contraband_Wood":   (0.351, 0.518, 0.648, 0.982),
    "Scorched_Concrete": (0.684, 0.018, 0.982, 0.482),
    "Charred_OilDrum":   (0.684, 0.518, 0.825, 0.982),
    "Bounty_NoticeZinc": (0.842, 0.518, 0.982, 0.982),
}


def load_pbr_family_material(family: str) -> tuple[bpy.types.Material, bpy.types.Image]:
    fam_dir = os.path.join(PBR_1K_DIR, family)
    img_alb = bpy.data.images.load(os.path.join(fam_dir, f"{family}_Albedo.png"))
    img_alb.colorspace_settings.name = "sRGB"
    img_nrm = bpy.data.images.load(os.path.join(fam_dir, f"{family}_Normal.png"))
    img_nrm.colorspace_settings.name = "Non-Color"
    img_met = bpy.data.images.load(os.path.join(fam_dir, f"{family}_Metalness.png"))
    img_met.colorspace_settings.name = "Non-Color"
    img_rgh = bpy.data.images.load(os.path.join(fam_dir, f"{family}_Roughness.png"))
    img_rgh.colorspace_settings.name = "Non-Color"

    mat = bpy.data.materials.new(f"{family}_PBR")
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    n_alb = nt.nodes.new("ShaderNodeTexImage")
    n_alb.image = img_alb
    nt.links.new(n_alb.outputs["Color"], bsdf.inputs["Base Color"])

    n_met = nt.nodes.new("ShaderNodeTexImage")
    n_met.image = img_met
    nt.links.new(n_met.outputs["Color"], bsdf.inputs["Metallic"])

    n_rgh = nt.nodes.new("ShaderNodeTexImage")
    n_rgh.image = img_rgh
    nt.links.new(n_rgh.outputs["Color"], bsdf.inputs["Roughness"])

    n_nrm = nt.nodes.new("ShaderNodeTexImage")
    n_nrm.image = img_nrm
    n_map = nt.nodes.new("ShaderNodeNormalMap")
    n_map.inputs["Strength"].default_value = 1.0
    nt.links.new(n_nrm.outputs["Color"], n_map.inputs["Color"])
    nt.links.new(n_map.outputs["Normal"], bsdf.inputs["Normal"])

    return mat, img_alb


def make_lightweight_export_material(name: str, src_alb: bpy.types.Image) -> bpy.types.Material:
    small = src_alb.copy()
    small.name = f"{name}_Export512"
    small.scale(512, 512)
    small.pack()

    mat = bpy.data.materials.new(f"{name}_GLB")
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = 0.82
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = small
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    return mat


def assign_uvs(bm: bmesh.types.BMesh, regions_map: dict, region: str, faces):
    uv_layer = bm.loops.layers.uv.verify()
    u0, v0, u1, v1 = regions_map[region]
    pad_u = (u1 - u0) * 0.03
    pad_v = (v1 - v0) * 0.03
    u0 += pad_u
    u1 -= pad_u
    v0 += pad_v
    v1 -= pad_v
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


def add_box(bm, rmap, size, center, region, bevel=0.04, rot=(0.0, 0.0, 0.0)):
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
    return nf


def add_cyl(bm, rmap, r1, r2, length, center, region, segs=10, rot=(0.0, 0.0, 0.0)):
    prev = set(bm.faces)
    res = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=length)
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
    assign_uvs(bm, rmap, region, nf)
    return nf


def add_canopy_blob(bm, rmap, scale_xyz, center, region, subdiv=2, seed_phase=0.0):
    prev = set(bm.faces)
    res = bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0)
    verts = res["verts"]
    for v in verts:
        p = v.co
        wobble = 1.0 + 0.13 * math.sin(p.x * 3.7 + seed_phase) * math.cos(p.y * 3.3 - seed_phase) + 0.08 * math.sin(p.z * 4.5 + seed_phase)
        v.co = Vector((p.x * scale_xyz[0] * wobble, p.y * scale_xyz[1] * wobble, p.z * scale_xyz[2] * wobble))
    bmesh.ops.translate(bm, verts=verts, vec=center)
    nf = [f for f in bm.faces if f not in prev]
    bmesh.ops.recalc_face_normals(bm, faces=nf)
    assign_uvs(bm, rmap, region, nf)
    return nf


def finish_mesh(name: str, bm: bmesh.types.BMesh, mat: bpy.types.Material, col: bpy.types.Collection, smooth_deg: float = 32.0) -> bpy.types.Object:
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


def build_smuggler_tarp_canopy(mat, col) -> bpy.types.Object:
    """1. SmugglerTarpCanopy (19.6w x 16.6d x 14.2h, open on all 4 sides with >=11.2-stud walk-under clearance)."""
    bm = bmesh.new()
    for sx in (-8.2, 8.2):
        for sy in (-6.6, 6.6):
            add_box(bm, CAMP_REGIONS, (1.1, 1.1, 2.6), (sx, sy, -0.9), "Scorched_Concrete", bevel=0.06)
            add_cyl(bm, CAMP_REGIONS, 0.28, 0.24, 12.2, (sx, sy, 6.0), "Contraband_Wood", segs=8)
            add_cyl(bm, CAMP_REGIONS, 0.34, 0.34, 0.55, (sx, sy, 11.4), "Charred_OilDrum", segs=8)
            # Corner diagonal knee braces keep the 16.4w x 13.2d walk-through interior clear
            add_box(bm, CAMP_REGIONS, (2.2, 0.22, 0.24), (sx - math.copysign(0.95, sx), sy, 10.7), "Contraband_Wood", bevel=0.02, rot=(0.0, math.copysign(36.0, sx), 0.0))

    for sy in (-6.6, 6.6):
        add_box(bm, CAMP_REGIONS, (17.6, 0.36, 0.42), (0.0, sy, 11.85), "Contraband_Wood", bevel=0.03)
    for sx in (-8.2, 0.0, 8.2):
        add_box(bm, CAMP_REGIONS, (0.36, 14.0, 0.42), (sx, 0.0, 11.85), "Contraband_Wood", bevel=0.03)
    add_cyl(bm, CAMP_REGIONS, 0.24, 0.24, 18.8, (0.0, 0.0, 13.55), "Contraband_Wood", segs=8, rot=(0.0, 90.0, 0.0))

    # Pitched dual-slope canopy sheds monsoon rain visually and avoids flat single-quad shading
    pitch_deg = math.degrees(math.atan2(1.85, 7.6))
    slope_len = math.hypot(7.6, 1.85) + 0.8
    add_box(bm, CAMP_REGIONS, (19.6, slope_len, 0.22), (0.0, 3.85, 12.75), "Smuggler_Tarp", bevel=0.03, rot=(-pitch_deg, 0.0, 0.0))
    add_box(bm, CAMP_REGIONS, (19.6, slope_len, 0.22), (0.0, -3.85, 12.75), "Smuggler_Tarp", bevel=0.03, rot=(pitch_deg, 0.0, 0.0))
    for sy in (-7.95, 7.95):
        add_box(bm, CAMP_REGIONS, (19.4, 0.16, 0.95), (0.0, sy, 11.38), "Smuggler_Tarp", bevel=0.02)
    for sx in (-9.65, 9.65):
        add_box(bm, CAMP_REGIONS, (0.16, 15.8, 0.85), (sx, 0.0, 11.45), "Smuggler_Tarp", bevel=0.02)

    return finish_mesh("SmugglerTarpCanopyMesh", bm, mat, col)


def build_contraband_crate_stack(mat, col) -> bpy.types.Object:
    """2. ContrabandCrateStack (8.6w x 6.4d x 4.9h, waist-to-chest firearm & melee cover cluster)."""
    bm = bmesh.new()
    # Symmetrical shipping pallet plinth (-0.8..+0.35) so uneven bank soil never leaves floating crate corners
    add_box(bm, CAMP_REGIONS, (8.6, 6.4, 1.15), (0.0, 0.0, -0.225), "Contraband_Wood", bevel=0.05)
    add_box(bm, CAMP_REGIONS, (4.1, 4.4, 2.8), (-2.05, 0.0, 1.75), "Contraband_Wood", bevel=0.06, rot=(0.0, 0.0, 3.0))
    add_box(bm, CAMP_REGIONS, (3.9, 4.2, 2.5), (2.10, 0.0, 1.60), "Contraband_Wood", bevel=0.06, rot=(0.0, 0.0, -4.0))
    add_box(bm, CAMP_REGIONS, (3.6, 2.6, 1.55), (-1.45, 0.0, 3.92), "Smuggler_Tarp", bevel=0.05, rot=(0.0, 0.0, -2.0))
    add_box(bm, CAMP_REGIONS, (2.5, 2.4, 1.35), (1.75, 0.0, 3.52), "Contraband_Wood", bevel=0.05, rot=(0.0, 0.0, 6.0))
    add_box(bm, CAMP_REGIONS, (4.4, 4.8, 0.24), (2.05, 0.0, 2.92), "Smuggler_Tarp", bevel=0.04, rot=(0.0, 10.0, 0.0))

    return finish_mesh("ContrabandCrateStackMesh", bm, mat, col)


def build_burning_oil_drum(mat, col) -> bpy.types.Object:
    """3. BurningOilDrum (3.3w x 3.3d x 4.5h, rusted perforated 200L fire barrel with ember bed & logs)."""
    bm = bmesh.new()
    add_cyl(bm, CAMP_REGIONS, 1.65, 1.55, 1.1, (0.0, 0.0, -0.35), "Scorched_Concrete", segs=12)
    add_cyl(bm, CAMP_REGIONS, 1.38, 1.38, 3.8, (0.0, 0.0, 1.95), "Charred_OilDrum", segs=14)
    for hz in (0.75, 1.95, 3.15):
        add_cyl(bm, CAMP_REGIONS, 1.45, 1.45, 0.16, (0.0, 0.0, hz), "Charred_OilDrum", segs=14)
    # Glowing volcanic charcoal bed inside the open barrel mouth + 3 crossed burning firewood billets
    add_cyl(bm, CAMP_REGIONS, 1.24, 1.24, 0.35, (0.0, 0.0, 3.72), "Scorched_Concrete", segs=12)
    add_cyl(bm, CAMP_REGIONS, 0.22, 0.19, 2.3, (0.0, 0.0, 3.95), "Banyan_Bark", segs=7, rot=(58.0, 14.0, 22.0))
    add_cyl(bm, CAMP_REGIONS, 0.20, 0.18, 2.2, (0.0, 0.0, 4.00), "Scorched_Concrete", segs=7, rot=(-54.0, 24.0, -35.0))
    add_cyl(bm, CAMP_REGIONS, 0.19, 0.16, 2.0, (0.0, 0.0, 4.05), "Banyan_Bark", segs=7, rot=(18.0, -56.0, 74.0))

    return finish_mesh("BurningOilDrumMesh", bm, mat, col)


def build_outlaw_bounty_board(mat, col) -> bpy.types.Object:
    """4. OutlawBountyBoard (11.2w x 3.6d x 10.6h, diegetic Wanted/Bounty landmark at SmugglerCamp)."""
    bm = bmesh.new()
    for sx in (-4.6, 4.6):
        add_box(bm, CAMP_REGIONS, (1.4, 2.8, 2.2), (sx, 0.0, -0.9), "Scorched_Concrete", bevel=0.06)
        add_box(bm, CAMP_REGIONS, (0.68, 0.68, 9.8), (sx, 0.0, 4.8), "Contraband_Wood", bevel=0.04)
        for sy in (-1.05, 1.05):
            add_box(bm, CAMP_REGIONS, (0.38, 1.8, 0.38), (sx, sy * 0.55, 1.4), "Contraband_Wood", bevel=0.02, rot=(math.copysign(38.0, sy), 0.0, 0.0))

    # Framed corrugated zinc bounty board + raised 3D outlaw notice plaques on both faces + dual-slope tarp hood
    add_box(bm, CAMP_REGIONS, (9.8, 0.72, 0.52), (0.0, 0.0, 3.0), "Contraband_Wood", bevel=0.03)
    add_box(bm, CAMP_REGIONS, (9.8, 0.72, 0.56), (0.0, 0.0, 8.9), "Contraband_Wood", bevel=0.03)
    add_box(bm, CAMP_REGIONS, (8.6, 0.44, 5.5), (0.0, 0.0, 5.95), "Bounty_NoticeZinc", bevel=0.03)
    for sy in (-0.28, 0.28):
        add_box(bm, CAMP_REGIONS, (2.3, 0.08, 2.7), (-2.2, sy, 6.2), "Bounty_NoticeZinc", bevel=0.01, rot=(0.0, 4.0, 0.0))
        add_box(bm, CAMP_REGIONS, (2.4, 0.08, 2.8), (2.0, sy, 5.8), "Bounty_NoticeZinc", bevel=0.01, rot=(0.0, -5.0, 0.0))
    for sy, tilt in ((0.92, -16.0), (-0.92, 16.0)):
        add_box(bm, CAMP_REGIONS, (11.2, 2.0, 0.22), (0.0, sy, 9.95), "Smuggler_Tarp", bevel=0.03, rot=(tilt, 0.0, 0.0))
    add_cyl(bm, CAMP_REGIONS, 0.20, 0.20, 11.4, (0.0, 0.0, 10.35), "Charred_OilDrum", segs=8, rot=(0.0, 90.0, 0.0))

    return finish_mesh("OutlawBountyBoardMesh", bm, mat, col)


def build_tropical_banyan_tree(mat, col) -> bpy.types.Object:
    """5. TropicalBanyanTree (28.4w x 28.4d x 31.6h, buttressed South Jakarta Beringin tree + aerial roots)."""
    bm = bmesh.new()
    # Deep root sinker + buttressed primary trunk
    add_cyl(bm, CAMP_REGIONS, 2.45, 1.68, 15.2, (0.0, 0.0, 4.1), "Banyan_Bark", segs=12)
    for k in range(4):
        ang = math.radians(45.0 + k * 90.0)
        dx, dy = math.cos(ang), math.sin(ang)
        # Symmetrical buttress roots & spreading primary boughs keep X/Y bounding box centered at (0, 0)
        add_box(bm, CAMP_REGIONS, (0.85, 3.8, 5.4), (dx * 1.9, dy * 1.9, 1.2), "Banyan_Bark", bevel=0.14, rot=(-24.0 * dy, 24.0 * dx, math.degrees(ang) - 90.0))
        add_cyl(bm, CAMP_REGIONS, 0.96, 0.56, 11.4, (dx * 4.4, dy * 4.4, 14.4), "Banyan_Bark", segs=8, rot=(-44.0 * dy, 44.0 * dx, 0.0))
        # Hanging Banyan aerial roots (akar gantung) terminating at Z=+5.8 so R15 heads walk cleanly past the outer crown
        add_cyl(bm, CAMP_REGIONS, 0.16, 0.11, 8.6, (dx * 6.4, dy * 6.4, 10.2), "Banyan_Bark", segs=6)

    # Multi-layered umbrella foliage crown (symmetrical pairs keep center.x == 0 and center.y == 0)
    add_canopy_blob(bm, CAMP_REGIONS, (9.4, 9.4, 6.2), (0.0, 0.0, 24.6), "Tropical_Foliage", subdiv=2, seed_phase=0.4)
    for sx, sy, sz, rad_xy, rad_z, ph in (
        (-6.6, 0.0, 19.6, 6.8, 4.6, 1.1),
        (6.6, 0.0, 19.6, 6.8, 4.6, 1.1),
        (0.0, -6.6, 20.2, 6.8, 4.5, 2.2),
        (0.0, 6.6, 20.2, 6.8, 4.5, 2.2),
        (-4.6, -4.6, 22.8, 6.0, 4.4, 3.0),
        (4.6, 4.6, 22.8, 6.0, 4.4, 3.0),
    ):
        add_canopy_blob(bm, CAMP_REGIONS, (rad_xy, rad_xy, rad_z), (sx, sy, sz), "Tropical_Foliage", subdiv=2, seed_phase=ph)

    return finish_mesh("TropicalBanyanTreeMesh", bm, mat, col, smooth_deg=48.0)


def build_tropical_underbrush_cluster(mat, col) -> bpy.types.Object:
    """6. TropicalUnderbrushCluster (11.2w x 11.2d x 6.8h, lush wild banana leaves & fern clump, CanCollide=false)."""
    bm = bmesh.new()
    add_cyl(bm, CAMP_REGIONS, 0.62, 0.38, 3.6, (0.0, 0.0, 0.5), "Banyan_Bark", segs=8)
    # Symmetrical low fern & elephant-ear foliage cushions fill the ground silhouette organically
    add_canopy_blob(bm, CAMP_REGIONS, (3.4, 3.4, 1.85), (0.0, 0.0, 1.45), "Tropical_Foliage", subdiv=2, seed_phase=0.7)
    for sx, sy, ph in ((-2.1, -1.8, 1.4), (2.1, 1.8, 1.4), (-1.8, 2.1, 2.5), (1.8, -2.1, 2.5)):
        add_canopy_blob(bm, CAMP_REGIONS, (2.2, 2.2, 1.35), (sx, sy, 1.05), "Tropical_Foliage", subdiv=1, seed_phase=ph)

    for k in range(8):
        ang_deg = k * 45.0
        rad = math.radians(ang_deg)
        dx, dy = math.cos(rad), math.sin(rad)
        is_tall = (k % 2 == 0)
        z_mid = 3.6 if is_tall else 2.35
        leaf_len = 4.4 if is_tall else 3.5
        leaf_w = 2.05 if is_tall else 1.65
        pitch = 32.0 if is_tall else 52.0
        add_box(
            bm,
            CAMP_REGIONS,
            (leaf_w, leaf_len, 0.14),
            (dx * 2.55, dy * 2.55, z_mid),
            "Tropical_Foliage",
            bevel=0.03,
            rot=(-pitch * dy, pitch * dx, ang_deg - 90.0),
        )
        add_box(
            bm,
            CAMP_REGIONS,
            (leaf_w * 0.72, leaf_len * 0.56, 0.11),
            (dx * 4.35, dy * 4.35, z_mid - 0.55),
            "Tropical_Foliage",
            bevel=0.02,
            rot=(-(pitch + 24.0) * dy, (pitch + 24.0) * dx, ang_deg - 90.0),
        )

    return finish_mesh("TropicalUnderbrushClusterMesh", bm, mat, col, smooth_deg=44.0)


def build_ring3_scorched_shell(mat, col) -> bpy.types.Object:
    """7. Ring3ScorchedShell (24.0w x 20.0d x 24.4h, charred volcanic concrete building skeleton with 4-way cover)."""
    bm = bmesh.new()
    # Deep -7.5-stud plinth prevents floating corners on steep Ring 3 volcanic lahars
    add_box(bm, CAMP_REGIONS, (24.0, 20.0, 7.85), (0.0, 0.0, -3.575), "Scorched_Concrete", bevel=0.10)

    col_heights = {
        (-10.6, -8.6): 22.8,
        (10.6, -8.6): 19.6,
        (-10.6, 8.6): 19.6,
        (10.6, 8.6): 22.8,
        (0.0, -8.6): 17.4,
        (0.0, 8.6): 17.4,
    }
    for (cx, cy), h in col_heights.items():
        add_box(bm, CAMP_REGIONS, (2.6, 2.6, h), (cx, cy, 0.35 + h * 0.5), "Scorched_Concrete", bevel=0.08)
        for rx, ry, tilt in ((-0.45, -0.35, 12.0), (0.45, 0.35, -14.0)):
            add_cyl(bm, CAMP_REGIONS, 0.09, 0.07, 2.6, (cx + rx, cy + ry, 0.35 + h + 1.0), "Charred_OilDrum", segs=6, rot=(tilt, -tilt, 0.0))

    # Waist-to-chest charred spandrel walls leaving wide 9.4w front/rear & 8.8w side breaches for Behemoth Charge cover
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            add_box(bm, CAMP_REGIONS, (4.8, 1.6, 4.4), (sx * 7.1, sy * 8.6, 2.55), "Scorched_Concrete", bevel=0.06)
            add_box(bm, CAMP_REGIONS, (1.6, 3.6, 4.2), (sx * 10.6, sy * 5.6, 2.45), "Scorched_Concrete", bevel=0.06)

    # Upper Ring-Beam & Shattered 2nd-Story Slab Remnant (Z = +14.0..+15.1, keeping >=13.6-stud ground-floor headroom!)
    for sy in (-8.6, 8.6):
        add_box(bm, CAMP_REGIONS, (23.8, 2.2, 1.6), (0.0, sy, 14.5), "Scorched_Concrete", bevel=0.06)
    for sx in (-10.6, 10.6):
        add_box(bm, CAMP_REGIONS, (2.2, 19.8, 1.6), (sx, 0.0, 14.5), "Scorched_Concrete", bevel=0.06)
    for sx, sy in ((-5.6, -4.4), (5.6, 4.4)):
        add_box(bm, CAMP_REGIONS, (11.8, 9.8, 1.1), (sx, sy, 14.55), "Scorched_Concrete", bevel=0.06)

    return finish_mesh("Ring3ScorchedShellMesh", bm, mat, col)


def export_single(obj: bpy.types.Object, filename: str, export_mat: bpy.types.Material) -> dict:
    bpy.ops.object.select_all(action="DESELECT")
    orig_loc = obj.location.copy()
    orig_rot = obj.rotation_euler.copy()
    orig_mat = obj.data.materials[0]

    obj.location = (0.0, 0.0, 0.0)
    obj.rotation_euler = (0.0, 0.0, 0.0)
    obj.data.materials[0] = export_mat
    bpy.context.view_layer.update()

    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    glb_path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
    )

    obj.data.materials[0] = orig_mat
    obj.data.calc_loop_triangles()
    coords = [v.co for v in obj.data.vertices]
    min_v = Vector((min(c.x for c in coords), min(c.y for c in coords), min(c.z for c in coords)))
    max_v = Vector((max(c.x for c in coords), max(c.y for c in coords), max(c.z for c in coords)))
    dims = max_v - min_v
    center = (min_v + max_v) * 0.5

    obj.location = orig_loc
    obj.rotation_euler = orig_rot
    obj.select_set(False)

    info = {
        "file": filename,
        "fileBytes": os.path.getsize(glb_path),
        "verts": len(obj.data.vertices),
        "tris": len(obj.data.loop_triangles),
        "minBlender": [round(min_v.x, 3), round(min_v.y, 3), round(min_v.z, 3)],
        "maxBlender": [round(max_v.x, 3), round(max_v.y, 3), round(max_v.z, 3)],
        "sizeStuds": [round(dims.x, 3), round(dims.z, 3), round(dims.y, 3)],
        "robloxCenterOffsetFromOrigin": [round(center.x, 3), round(center.z, 3), -round(center.y, 3)],
    }
    print("BATCH2C_EXPORT |", json.dumps(info))
    return info


def render_contact_sheet(objs):
    scene = bpy.context.scene
    engines = {e.identifier for e in scene.render.bl_rna.properties["engine"].enum_items}
    scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in engines else "BLENDER_EEVEE"
    scene.render.resolution_x = 1600
    scene.render.resolution_y = 920
    scene.render.image_settings.file_format = "PNG"

    world = bpy.data.worlds.new("JakartaBatch2CStudio")
    scene.world = world
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.072, 0.088, 0.104, 1.0)
    bg.inputs["Strength"].default_value = 1.2

    rig_col = bpy.data.collections.new("RenderRig2C")
    scene.collection.children.link(rig_col)

    def add_sun(name, rot_deg, energy, color):
        ld = bpy.data.lights.new(name, type="SUN")
        ld.energy = energy
        ld.color = color
        lo = bpy.data.objects.new(name, ld)
        rig_col.objects.link(lo)
        lo.rotation_euler = (math.radians(rot_deg[0]), math.radians(rot_deg[1]), math.radians(rot_deg[2]))

    add_sun("KeySun", (50, -30, 32), 4.3, (1.0, 0.95, 0.88))
    add_sun("FillSun", (60, 26, -142), 2.3, (0.76, 0.88, 1.0))

    cam_d = bpy.data.cameras.new("Cam2C")
    cam_d.lens = 32.0
    cam_d.clip_end = 1500.0
    cam = bpy.data.objects.new("Cam2C", cam_d)
    rig_col.objects.link(cam)
    scene.camera = cam

    tarp, crates, drum, bounty, banyan, brush, shell = objs
    banyan.location = (-34.0, -14.0, 0.0)
    shell.location = (34.0, -10.0, 0.0)
    shell.rotation_euler = (0.0, 0.0, math.radians(-20.0))
    tarp.location = (0.0, -4.0, 0.0)
    bounty.location = (-20.0, 18.0, 0.0)
    bounty.rotation_euler = (0.0, 0.0, math.radians(16.0))
    crates.location = (-4.0, 20.0, 0.0)
    drum.location = (6.0, 22.0, 0.0)
    brush.location = (20.0, 20.0, 0.0)

    cam.location = Vector((0.0, 96.0, 38.0))
    cam.rotation_euler = (Vector((0.0, 2.0, 11.0)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(OUT_DIR, "preview_batch2c_foliage_camp_ring3.png")
    bpy.ops.render.render(write_still=True)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    col = bpy.data.collections.new("JakartaBatch2C")
    bpy.context.scene.collection.children.link(col)

    mat_fc, alb_fc = load_pbr_family_material("JakartaFoliageAndCamp")
    exp_fc = make_lightweight_export_material("JakartaFoliageAndCamp", alb_fc)

    tarp = build_smuggler_tarp_canopy(mat_fc, col)
    crates = build_contraband_crate_stack(mat_fc, col)
    drum = build_burning_oil_drum(mat_fc, col)
    bounty = build_outlaw_bounty_board(mat_fc, col)
    banyan = build_tropical_banyan_tree(mat_fc, col)
    brush = build_tropical_underbrush_cluster(mat_fc, col)
    shell = build_ring3_scorched_shell(mat_fc, col)

    exports = [
        ("SmugglerTarpCanopy", tarp),
        ("ContrabandCrateStack", crates),
        ("BurningOilDrum", drum),
        ("OutlawBountyBoard", bounty),
        ("TropicalBanyanTree", banyan),
        ("TropicalUnderbrushCluster", brush),
        ("Ring3ScorchedShell", shell),
    ]
    metrics = {}
    for key, obj in exports:
        metrics[key] = export_single(obj, f"{key}.glb", exp_fc)

    with open(os.path.join(OUT_DIR, "jakarta_batch2c_metrics.json"), "w", encoding="utf-8") as fh:
        json.dump(metrics, fh, indent=2)

    render_contact_sheet((tarp, crates, drum, bounty, banyan, brush, shell))
    print("BATCH2C_ALL_DONE | 7 GLBs + 1K PBR EEVEE contact sheet rendered.")


if __name__ == "__main__":
    main()
