"""
Blender 5.2 headless 3D generator for Beyond the Wall Milestone 2 (Batch 2A):
South Jakarta Ciliwung 3D Bridges, TB Simatupang High-Rise Towers & Arterial Street Cover.

Assets generated (1 Blender unit = 1 Roblox stud, Z-up, X/Y centered at 0.0):
  Family JakartaInfrastructure (1024x1024 4-map PBR):
    1. CiliwungHighwayBridge.glb      (32.0w x 288.0L, deck top Z=+0.35, twin H-frame piers to Z=-78.0)
    2. CondetSuspensionFootbridge.glb (11.2w x 116.0L, timber deck Z=+0.30, 4 steel A-pylons to Z=+16.5)
    5. JakartaHighwaySignGantry.glb   (43.0w x 5.2L x 24.8h, 37.2w x 17.8h clear drive-through + Jasa Marga green signs)
    6. WreckedTacticalPickup.glb      (8.6w x 19.2L x 6.9h, burned double-cab pickup + open cargo bed + rollbar)
    7. WreckedJakartaMinibus.glb      (7.8w x 16.4L x 7.4h, iconic sky-blue Jaksel Angkot microbus + roof rack)
    8. JakartaJerseyBarrier.glb       (2.8w x 11.6L x 3.85h, flared concrete median barrier + exposed rebar chip)

  Family JakartaHighrise (1024x1024 4-map PBR):
    3. SimatupangGlassTower.glb       (52.0w x 40.0d x 118.0h, -8.5 plinth + 16.4h 360-deg walk-under pillared lobby)
    4. SimatupangMidOffice.glb        (38.0w x 28.0d x 58.0h, -7.0 plinth + 13.4h open dual-frontage arcade + sun louvres)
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

HIGHRISE_REGIONS = {
    "Curtain_Glass":  (0.018, 0.018, 0.315, 0.482),
    "Mossy_Concrete": (0.018, 0.518, 0.315, 0.982),
    "Sun_Louvre":     (0.351, 0.018, 0.648, 0.482),
    "Lobby_Granite":  (0.351, 0.518, 0.648, 0.982),
    "Rooftop_Mech":   (0.684, 0.018, 0.982, 0.482),
    "Exposed_Rebar":  (0.684, 0.518, 0.825, 0.982),
    "Accent_Band":    (0.842, 0.518, 0.982, 0.982),
}

INFRA_REGIONS = {
    "Bridge_Asphalt":     (0.018, 0.018, 0.315, 0.482),
    "Bridge_Concrete":    (0.018, 0.518, 0.315, 0.982),
    "TollSign_Green":     (0.351, 0.018, 0.648, 0.482),
    "Vehicle_AngkotBlue": (0.351, 0.518, 0.648, 0.982),
    "Bridge_Timber":      (0.684, 0.018, 0.982, 0.482),
    "Rust_Girder":        (0.684, 0.518, 0.825, 0.982),
    "Dead_RubberGlass":   (0.842, 0.518, 0.982, 0.982),
}


def load_pbr_family_material(family: str) -> tuple[bpy.types.Material, bpy.types.Image]:
    fam_dir = os.path.join(PBR_1K_DIR, family)
    alb_path = os.path.join(fam_dir, f"{family}_Albedo.png")
    nrm_path = os.path.join(fam_dir, f"{family}_Normal.png")
    met_path = os.path.join(fam_dir, f"{family}_Metalness.png")
    rgh_path = os.path.join(fam_dir, f"{family}_Roughness.png")

    img_alb = bpy.data.images.load(alb_path)
    img_alb.colorspace_settings.name = "sRGB"
    img_nrm = bpy.data.images.load(nrm_path)
    img_nrm.colorspace_settings.name = "Non-Color"
    img_met = bpy.data.images.load(met_path)
    img_met.colorspace_settings.name = "Non-Color"
    img_rgh = bpy.data.images.load(rgh_path)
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
    # Keep exported .glb compact (512x512 RGB Albedo only) since CloudModelLoader mounts 1K 4-map SurfaceAppearance
    small = src_alb.copy()
    small.name = f"{name}_Export512"
    small.scale(512, 512)
    small.pack()

    mat = bpy.data.materials.new(f"{name}_GLB")
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = 0.75
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = small
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    return mat


def assign_uvs(bm: bmesh.types.BMesh, regions_map: dict, region: str, faces):
    uv_layer = bm.loops.layers.uv.verify()
    u0, v0, u1, v1 = regions_map[region]
    # Inset slightly inside sub-tile padding so mipmaps never bleed across atlas borders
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
    return nf


def add_extruded_profile_along_y(bm, rmap, xz_pts: list[tuple[float, float]], y0: float, y1: float, region: str):
    """Extrude a closed 2D (x, z) cross-section along Y from y0 to y1."""
    prev = set(bm.faces)
    n = len(xz_pts)
    v_front = [bm.verts.new((x, y0, z)) for x, z in xz_pts]
    v_back = [bm.verts.new((x, y1, z)) for x, z in xz_pts]
    bm.faces.new(list(reversed(v_front)))
    bm.faces.new(v_back)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new([v_front[i], v_front[j], v_back[j], v_back[i]])
    nf = [f for f in bm.faces if f not in prev]
    bmesh.ops.recalc_face_normals(bm, faces=nf)
    assign_uvs(bm, rmap, region, nf)
    return nf


def add_ramp_wedge_y(bm, rmap, width_x: float, y_inner: float, y_outer: float, z_top_inner: float, z_top_outer: float, z_bot: float, region_top: str, region_body: str):
    """Build a watertight bridge approach ramp tapering from z_top_inner at y_inner to z_top_outer at y_outer."""
    prev = set(bm.faces)
    hx = width_x * 0.5
    ya, yb = (y_inner, y_outer) if y_inner < y_outer else (y_outer, y_inner)
    za, zb = (z_top_inner, z_top_outer) if y_inner < y_outer else (z_top_outer, z_top_inner)

    v00b = bm.verts.new((-hx, ya, z_bot))
    v10b = bm.verts.new((hx, ya, z_bot))
    v11b = bm.verts.new((hx, yb, z_bot))
    v01b = bm.verts.new((-hx, yb, z_bot))

    v00t = bm.verts.new((-hx, ya, za))
    v10t = bm.verts.new((hx, ya, za))
    v11t = bm.verts.new((hx, yb, zb))
    v01t = bm.verts.new((-hx, yb, zb))

    f_top = bm.faces.new([v00t, v10t, v11t, v01t])
    bm.faces.new([v01b, v11b, v10b, v00b])
    bm.faces.new([v00b, v10b, v10t, v00t])
    bm.faces.new([v10b, v11b, v11t, v10t])
    bm.faces.new([v11b, v01b, v01t, v11t])
    bm.faces.new([v01b, v00b, v00t, v01t])

    nf = [f for f in bm.faces if f not in prev]
    bmesh.ops.recalc_face_normals(bm, faces=nf)
    assign_uvs(bm, rmap, region_body, [f for f in nf if f != f_top])
    assign_uvs(bm, rmap, region_top, [f_top])


def add_strut_between(bm, rmap, p0: tuple[float, float, float], p1: tuple[float, float, float], radius: float, region: str, segs: int = 8):
    v0, v1 = Vector(p0), Vector(p1)
    diff = v1 - v0
    length = diff.length
    if length < 1e-3:
        return
    mid = (v0 + v1) * 0.5
    prev = set(bm.faces)
    res = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=radius, radius2=radius, depth=length)
    verts = res["verts"]
    rot_q = diff.normalized().to_track_quat("Z", "Y")
    bmesh.ops.rotate(bm, verts=verts, cent=(0, 0, 0), matrix=rot_q.to_matrix().to_4x4())
    bmesh.ops.translate(bm, verts=verts, vec=mid)
    nf = [f for f in bm.faces if f not in prev]
    bmesh.ops.recalc_face_normals(bm, faces=nf)
    assign_uvs(bm, rmap, region, nf)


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


def build_ciliwung_highway_bridge(mat_infra, col) -> bpy.types.Object:
    """1. CiliwungHighwayBridge (32.0w x 288.0L, deck top Z=+0.35, twin H-piers down to Z=-78.0)."""
    bm = bmesh.new()
    # 6 precast 42-stud main asphalt deck spans (Y in [-126..+126]) with steel thermal expansion joints
    for i in range(6):
        yc = -105.0 + i * 42.0
        f_seg = add_box(bm, INFRA_REGIONS, (27.6, 41.65, 1.45), (0.0, yc, -0.375), "Bridge_Concrete", bevel=0.06)
        top_f = [f for f in f_seg if f.normal.z > 0.7]
        assign_uvs(bm, INFRA_REGIONS, "Bridge_Asphalt", top_f)

    for y_joint in (-126.0, -84.0, -42.0, 0.0, 42.0, 84.0, 126.0):
        add_box(bm, INFRA_REGIONS, (27.8, 0.45, 0.16), (0.0, y_joint, 0.31), "Rust_Girder", bevel=0.02)

    # Feather approach aprons (Y in [-144..-126] and [+126..+144]) sloping down to Z=-1.65 into terrain roadbed
    add_ramp_wedge_y(bm, INFRA_REGIONS, 27.6, -126.0, -144.0, 0.35, -1.65, -2.6, "Bridge_Asphalt", "Bridge_Concrete")
    add_ramp_wedge_y(bm, INFRA_REGIONS, 27.6, 126.0, 144.0, 0.35, -1.65, -2.6, "Bridge_Asphalt", "Bridge_Concrete")

    # Raised concrete sidewalks + flared Jersey parapets + steel crash rails on X = +-14.6
    jersey_pts_r = [(13.3, 0.35), (16.0, 0.35), (16.0, 1.15), (15.35, 2.05), (15.25, 3.95), (14.15, 3.95), (14.0, 2.05), (13.3, 1.15)]
    jersey_pts_l = [(-x, z) for x, z in reversed(jersey_pts_r)]
    for seg_y0, seg_y1 in ((-138.0, -64.0), (-58.0, 58.0), (64.0, 138.0)):
        add_extruded_profile_along_y(bm, INFRA_REGIONS, jersey_pts_r, seg_y0, seg_y1, "Bridge_Concrete")
        add_extruded_profile_along_y(bm, INFRA_REGIONS, jersey_pts_l, seg_y0, seg_y1, "Bridge_Concrete")
        for sx in (-14.7, 14.7):
            add_box(bm, INFRA_REGIONS, (0.32, (seg_y1 - seg_y0) - 1.2, 0.28), (sx, (seg_y0 + seg_y1) * 0.5, 4.48), "Rust_Girder", bevel=0.03)
    # Battle-damaged parapet gaps at Y = +-61 with exposed rebar rods
    for sy in (-61.0, 61.0):
        for sx in (-14.7, 14.7):
            for dy in (-2.2, 0.0, 2.2):
                add_cyl(bm, INFRA_REGIONS, 0.09, 0.08, 4.8, (sx, sy + dy, 2.2), "Rust_Girder", segs=6, axis="Y", rot=(8, 0, 12))
        for post_y in (sy - 3.4, sy + 3.4):
            for sx in (-14.7, 14.7):
                add_box(bm, INFRA_REGIONS, (0.55, 0.55, 1.0), (sx, post_y, 4.25), "Rust_Girder", bevel=0.03)

    # Twin continuous concrete box-girders + rusted steel cross-diaphragms underneath deck
    for gx in (-8.4, 8.4):
        add_box(bm, INFRA_REGIONS, (5.4, 260.0, 3.4), (gx, 0.0, -2.65), "Bridge_Concrete", bevel=0.10)
    for dy in range(-120, 121, 24):
        add_box(bm, INFRA_REGIONS, (23.0, 0.85, 2.5), (0.0, float(dy), -2.55), "Rust_Girder", bevel=0.04)

    # Twin massive H-frame river-gorge concrete piers at Y = -58 and Y = +58 descending to Z = -78.0
    for py in (-58.0, 58.0):
        # Hammerhead pier cap beam
        add_box(bm, INFRA_REGIONS, (28.4, 7.6, 4.4), (0.0, py, -6.2), "Bridge_Concrete", bevel=0.16)
        for px in (-8.8, 8.8):
            add_box(bm, INFRA_REGIONS, (5.2, 6.4, 70.0), (px, py, -43.0), "Bridge_Concrete", bevel=0.18)
            add_box(bm, INFRA_REGIONS, (7.6, 9.2, 6.0), (px, py, -75.0), "Bridge_Concrete", bevel=0.16)
        # Mid-height seismic tie struts
        for tz in (-26.0, -52.0):
            add_box(bm, INFRA_REGIONS, (16.4, 4.2, 3.6), (0.0, py, tz), "Bridge_Concrete", bevel=0.12)
    # Abutment anchor walls at Y = +-124
    for ay in (-124.0, 124.0):
        add_box(bm, INFRA_REGIONS, (29.2, 6.8, 22.0), (0.0, ay, -12.2), "Bridge_Concrete", bevel=0.14)

    return finish_mesh("CiliwungHighwayBridgeMesh", bm, mat_infra, col, smooth_deg=28.0)


def build_condet_suspension_footbridge(mat_infra, col) -> bpy.types.Object:
    """2. CondetSuspensionFootbridge (11.2w x 116.0L, timber deck top Z=+0.30, 4 steel A-pylons)."""
    bm = bmesh.new()
    # Twin longitudinal rusted steel stringers (Y in [-46..+46]) + transverse cross-beams
    for sx in (-4.1, 4.1):
        add_box(bm, INFRA_REGIONS, (0.55, 93.0, 0.85), (sx, 0.0, -0.35), "Rust_Girder", bevel=0.03)
    for yc in (-34.5, -11.5, 11.5, 34.5):
        add_box(bm, INFRA_REGIONS, (8.8, 22.7, 0.36), (0.0, yc, 0.12), "Bridge_Timber", bevel=0.03)
    for dy in range(-44, 45, 4):
        add_box(bm, INFRA_REGIONS, (9.4, 0.35, 0.45), (0.0, float(dy), -0.42), "Rust_Girder", bevel=0.02)

    # Sloped approach ramps (Y in [-58..-46] and [+46..+58]) dipping down to Z=-3.4 into both riverbanks
    add_ramp_wedge_y(bm, INFRA_REGIONS, 8.8, -46.0, -58.0, 0.30, -3.40, -4.30, "Bridge_Timber", "Bridge_Concrete")
    add_ramp_wedge_y(bm, INFRA_REGIONS, 8.8, 46.0, 58.0, 0.30, -3.40, -4.30, "Bridge_Timber", "Bridge_Concrete")

    # 4 Steel A-frame suspension pylons at Y = +-42.0, X = +-5.0 (Z = -16.0 .. +16.5)
    for py in (-42.0, 42.0):
        add_box(bm, INFRA_REGIONS, (11.2, 5.2, 16.0), (0.0, py, -8.5), "Bridge_Concrete", bevel=0.12)
        for sx in (-4.9, 4.9):
            add_strut_between(bm, INFRA_REGIONS, (sx, py - 1.9, -1.0), (sx, py, 16.4), 0.34, "Rust_Girder", segs=8)
            add_strut_between(bm, INFRA_REGIONS, (sx, py + 1.9, -1.0), (sx, py, 16.4), 0.34, "Rust_Girder", segs=8)
        # Overhead portal cross-beams + diagonal X-brace
        add_box(bm, INFRA_REGIONS, (10.6, 0.75, 0.75), (0.0, py, 15.9), "Rust_Girder", bevel=0.04)
        add_box(bm, INFRA_REGIONS, (10.2, 0.55, 0.55), (0.0, py, 10.6), "Rust_Girder", bevel=0.03)
        add_strut_between(bm, INFRA_REGIONS, (-4.8, py, 10.6), (4.8, py, 15.8), 0.16, "Rust_Girder", segs=6)
        add_strut_between(bm, INFRA_REGIONS, (4.8, py, 10.6), (-4.8, py, 15.8), 0.16, "Rust_Girder", segs=6)

    # Cable anchor concrete deadmen at Y = +-56.5 + segmented parabolic catenary cables & vertical hangers
    def cable_z(y_val: float) -> float:
        t = abs(y_val) / 42.0
        return 4.3 + 11.9 * (t * t)

    for ay in (-56.5, 56.5):
        for sx in (-4.9, 4.9):
            add_box(bm, INFRA_REGIONS, (1.8, 2.8, 3.6), (sx, ay, -2.6), "Bridge_Concrete", bevel=0.08)

    ys = list(range(-42, 43, 6))
    for sx in (-4.9, 4.9):
        for i in range(len(ys) - 1):
            y0, y1 = float(ys[i]), float(ys[i + 1])
            add_strut_between(bm, INFRA_REGIONS, (sx, y0, cable_z(y0)), (sx, y1, cable_z(y1)), 0.14, "Rust_Girder", segs=8)
        add_strut_between(bm, INFRA_REGIONS, (sx, -42.0, 16.2), (sx, -56.5, -1.4), 0.14, "Rust_Girder", segs=8)
        add_strut_between(bm, INFRA_REGIONS, (sx, 42.0, 16.2), (sx, 56.5, -1.4), 0.14, "Rust_Girder", segs=8)
        for yh in range(-36, 37, 6):
            add_strut_between(bm, INFRA_REGIONS, (sx, float(yh), 0.1), (sx, float(yh), cable_z(float(yh))), 0.06, "Rust_Girder", segs=6)

        # Waist-high steel handrails + mid-rail + vertical stanchions along X = +-4.55
        rx = 4.55 if sx > 0 else -4.55
        add_box(bm, INFRA_REGIONS, (0.18, 92.0, 0.18), (rx, 0.0, 3.75), "Rust_Girder", bevel=0.02)
        add_box(bm, INFRA_REGIONS, (0.14, 92.0, 0.14), (rx, 0.0, 2.05), "Rust_Girder", bevel=0.02)
        for yp in range(-44, 45, 8):
            add_box(bm, INFRA_REGIONS, (0.22, 0.22, 3.8), (rx, float(yp), 1.9), "Rust_Girder", bevel=0.02)

    return finish_mesh("CondetSuspensionFootbridgeMesh", bm, mat_infra, col, smooth_deg=28.0)


def build_simatupang_glass_tower(mat_hr, col) -> bpy.types.Object:
    """3. SimatupangGlassTower (52.0w x 40.0d x 118.0h, 16.4-stud walk-under 360-deg pillared lobby)."""
    bm = bmesh.new()
    # Deep hillside foundation plinth (Z=-8.5..+0.2) + stepped granite lobby terrace so sloped lots never float
    add_box(bm, HIGHRISE_REGIONS, (52.0, 40.0, 8.2), (0.0, 0.0, -4.1), "Mossy_Concrete", bevel=0.14)
    add_box(bm, HIGHRISE_REGIONS, (52.4, 40.4, 0.5), (0.0, 0.0, 0.05), "Lobby_Granite", bevel=0.06)
    add_box(bm, HIGHRISE_REGIONS, (54.4, 42.4, 1.2), (0.0, 0.0, -0.8), "Lobby_Granite", bevel=0.06)

    # Open 360-deg walk-under ground-floor colonnade (Z=+0.3..+16.6): 8 granite/rebar perimeter pillars + central core
    col_positions = [
        (-22.5, -16.5), (-8.5, -16.5), (8.5, -16.5), (22.5, -16.5),
        (-22.5, 16.5), (-8.5, 16.5), (8.5, 16.5), (22.5, 16.5),
    ]
    for idx, (cx, cy) in enumerate(col_positions):
        reg = "Exposed_Rebar" if idx in (1, 6) else "Lobby_Granite"
        add_box(bm, HIGHRISE_REGIONS, (3.8, 3.8, 16.4), (cx, cy, 8.4), reg, bevel=0.08)
        add_box(bm, HIGHRISE_REGIONS, (4.4, 4.4, 1.4), (cx, cy, 0.9), "Mossy_Concrete", bevel=0.06)

    # Central structural elevator & lobby core (18.0w x 12.0d) leaving spacious 14..17-stud clear passages on all 4 sides
    add_box(bm, HIGHRISE_REGIONS, (18.0, 12.0, 16.4), (0.0, 0.0, 8.4), "Lobby_Granite", bevel=0.08)
    add_box(bm, HIGHRISE_REGIONS, (10.4, 12.3, 10.5), (0.0, 0.0, 5.5), "Curtain_Glass", bevel=0.04)
    add_box(bm, HIGHRISE_REGIONS, (18.4, 12.4, 1.1), (0.0, 0.0, 11.4), "Accent_Band", bevel=0.04)

    # Projecting drop-off soffit slab & terracotta fascia at Z = 16.6..19.4 (clear headroom = 16.4 studs!)
    add_box(bm, HIGHRISE_REGIONS, (53.2, 43.2, 2.2), (0.0, 0.0, 17.7), "Mossy_Concrete", bevel=0.10)
    add_box(bm, HIGHRISE_REGIONS, (53.6, 43.6, 0.8), (0.0, 0.0, 19.0), "Accent_Band", bevel=0.05)

    # Main Curtain-Wall Office Shaft (Z = 19.4..86.0) built in 2 vertical UV tiers for crisp 1:1 floor scale
    add_box(bm, HIGHRISE_REGIONS, (50.4, 38.4, 33.4), (0.0, 0.0, 36.1), "Curtain_Glass", bevel=0.08)
    add_box(bm, HIGHRISE_REGIONS, (50.4, 38.4, 33.2), (0.0, 0.0, 69.4), "Curtain_Glass", bevel=0.08)

    # Brutalist corner mega-columns + spandrel bands + bronze vertical Sun_Louvre mullions
    for sx in (-25.0, 25.0):
        for sy in (-19.0, 19.0):
            add_box(bm, HIGHRISE_REGIONS, (3.4, 3.4, 67.0), (sx, sy, 52.9), "Mossy_Concrete", bevel=0.08)
    for fz in (30.5, 41.6, 52.8, 64.0, 75.1, 86.0):
        add_box(bm, HIGHRISE_REGIONS, (51.6, 39.6, 1.35), (0.0, 0.0, fz), "Mossy_Concrete", bevel=0.05)
    for lx in range(-18, 19, 6):
        for sy in (-19.4, 19.4):
            add_box(bm, HIGHRISE_REGIONS, (0.55, 1.1, 66.4), (float(lx), sy, 52.7), "Sun_Louvre", bevel=0.02)

    # Cataclysmic spalled rebar scar bands on mid-facade (symmetric to preserve exact 0,0 centroid)
    for sx in (-25.4, 25.4):
        add_box(bm, HIGHRISE_REGIONS, (0.8, 11.0, 8.5), (sx, 0.0, 58.0), "Exposed_Rebar", bevel=0.05)

    # Upper Architectural Crown Setback Tier (Z = 86.0..108.0, 42.0w x 31.0d)
    add_box(bm, HIGHRISE_REGIONS, (42.0, 31.0, 21.6), (0.0, 0.0, 97.0), "Curtain_Glass", bevel=0.08)
    for sx in (-20.8, 20.8):
        for sy in (-15.3, 15.3):
            add_box(bm, HIGHRISE_REGIONS, (2.8, 2.8, 22.0), (sx, sy, 97.0), "Mossy_Concrete", bevel=0.06)
    add_box(bm, HIGHRISE_REGIONS, (43.4, 32.4, 1.5), (0.0, 0.0, 107.6), "Accent_Band", bevel=0.06)

    # Rooftop Mechanical Penthouse + Twin Symmetrical Telecom Spires (Z = 108.0..118.0)
    add_box(bm, HIGHRISE_REGIONS, (24.0, 16.0, 6.2), (0.0, 0.0, 111.4), "Rooftop_Mech", bevel=0.08)
    for mx in (-7.5, 7.5):
        add_cyl(bm, HIGHRISE_REGIONS, 0.42, 0.16, 4.2, (mx, 0.0, 116.2), "Sun_Louvre", segs=8, axis="Z")

    return finish_mesh("SimatupangGlassTowerMesh", bm, mat_hr, col, smooth_deg=26.0)


def build_simatupang_mid_office(mat_hr, col) -> bpy.types.Object:
    """4. SimatupangMidOffice (38.0w x 28.0d x 58.0h, 13.4-stud dual-frontage covered arcade + sun-breakers)."""
    bm = bmesh.new()
    # Deep hillside concrete foundation plinth (Z=-7.0..+0.2)
    add_box(bm, HIGHRISE_REGIONS, (38.0, 28.0, 7.0), (0.0, 0.0, -3.4), "Mossy_Concrete", bevel=0.12)
    add_box(bm, HIGHRISE_REGIONS, (38.4, 28.4, 0.45), (0.0, 0.0, 0.05), "Lobby_Granite", bevel=0.05)

    # Open ground-floor dual-frontage arcade (Z=+0.25..+13.6): recessed 28.0w x 14.0d core + 8 arcade columns
    add_box(bm, HIGHRISE_REGIONS, (28.0, 14.0, 13.4), (0.0, 0.0, 6.95), "Lobby_Granite", bevel=0.08)
    add_box(bm, HIGHRISE_REGIONS, (22.0, 14.3, 9.6), (0.0, 0.0, 5.2), "Curtain_Glass", bevel=0.04)
    for cx in (-17.2, -6.0, 6.0, 17.2):
        for cy in (-12.2, 12.2):
            reg = "Exposed_Rebar" if (abs(cx) > 15 and cy > 0) else "Mossy_Concrete"
            add_box(bm, HIGHRISE_REGIONS, (2.6, 2.6, 13.4), (cx, cy, 6.95), reg, bevel=0.06)

    # Cantilevered 2nd-floor concrete soffit + terracotta signage band (Z = 13.6..15.6)
    add_box(bm, HIGHRISE_REGIONS, (38.6, 28.6, 1.4), (0.0, 0.0, 14.3), "Mossy_Concrete", bevel=0.08)
    add_box(bm, HIGHRISE_REGIONS, (38.8, 28.8, 0.8), (0.0, 0.0, 15.3), "Accent_Band", bevel=0.04)

    # Upper 4 Office Floors (Z = 15.6..52.4) with deep tropical brutalist egg-crate brise-soleil
    add_box(bm, HIGHRISE_REGIONS, (36.4, 26.2, 36.8), (0.0, 0.0, 34.0), "Curtain_Glass", bevel=0.08)
    # Solid mossy shear end-walls on +-X
    for sx in (-18.1, 18.1):
        add_box(bm, HIGHRISE_REGIONS, (1.8, 27.6, 37.0), (sx, 0.0, 34.1), "Mossy_Concrete", bevel=0.08)
    # Deep projecting concrete horizontal sun-hoods + vertical Sun_Louvre fins on +-Y street facades
    for fz in (24.6, 33.8, 43.0, 52.0):
        add_box(bm, HIGHRISE_REGIONS, (38.4, 28.6, 1.25), (0.0, 0.0, fz), "Mossy_Concrete", bevel=0.05)
    for lx in range(-14, 15, 4):
        for sy in (-13.6, 13.6):
            add_box(bm, HIGHRISE_REGIONS, (0.48, 1.3, 36.4), (float(lx), sy, 33.8), "Sun_Louvre", bevel=0.02)

    # Roof parapet + terracotta cap + rooftop HVAC chiller enclosure (Z = 52.4..58.0)
    add_box(bm, HIGHRISE_REGIONS, (38.6, 28.6, 1.1), (0.0, 0.0, 52.8), "Accent_Band", bevel=0.05)
    add_box(bm, HIGHRISE_REGIONS, (16.4, 10.6, 4.8), (0.0, 0.0, 55.6), "Rooftop_Mech", bevel=0.06)

    return finish_mesh("SimatupangMidOfficeMesh", bm, mat_hr, col, smooth_deg=26.0)


def build_highway_sign_gantry(mat_infra, col) -> bpy.types.Object:
    """5. JakartaHighwaySignGantry (43.0w x 5.2d x 24.8h, 37.2w x 17.8h clear drive-through + green Jasa Marga boards)."""
    bm = bmesh.new()
    # Twin concrete crash plinths anchored deep at X = +-20.2 (Z = -3.5..+3.2)
    for sx in (-20.2, 20.2):
        add_box(bm, INFRA_REGIONS, (3.2, 4.4, 6.7), (sx, 0.0, -0.15), "Bridge_Concrete", bevel=0.10)
        for py in (-1.15, 1.15):
            add_cyl(bm, INFRA_REGIONS, 0.42, 0.38, 21.0, (sx, py, 13.5), "Rust_Girder", segs=10, axis="Z")
        for z_brace in range(4, 23, 4):
            add_box(bm, INFRA_REGIONS, (0.32, 2.4, 0.32), (sx, 0.0, float(z_brace)), "Rust_Girder", bevel=0.02)
            if z_brace < 20:
                add_strut_between(bm, INFRA_REGIONS, (sx, -1.1, float(z_brace)), (sx, 1.1, float(z_brace + 4)), 0.14, "Rust_Girder", segs=6)

    # Overhead 3D space-frame box truss spanning X in [-21.0..+21.0] at Z = 19.0..22.8
    for py in (-1.15, 1.15):
        for tz in (19.0, 22.8):
            add_cyl(bm, INFRA_REGIONS, 0.28, 0.28, 42.4, (0.0, py, tz), "Rust_Girder", segs=8, axis="X")
        for x_b in range(-18, 19, 4):
            add_box(bm, INFRA_REGIONS, (0.24, 0.24, 3.8), (float(x_b), py, 20.9), "Rust_Girder", bevel=0.02)
            if x_b < 18:
                add_strut_between(bm, INFRA_REGIONS, (float(x_b), py, 19.0), (float(x_b + 4), py, 22.8), 0.12, "Rust_Girder", segs=6)
    for tz in (19.0, 22.8):
        for x_b in range(-20, 21, 4):
            add_box(bm, INFRA_REGIONS, (0.24, 2.3, 0.24), (float(x_b), 0.0, tz), "Rust_Girder", bevel=0.02)

    # Dual symmetrical green Jasa Marga / JORR highway directional boards on BOTH +Y and -Y faces (Z = 17.8..23.8)
    for sy in (-1.42, 1.42):
        tilt = -4.0 if sy > 0 else 4.0
        for bx, bw in ((-8.6, 13.8), (8.6, 13.8)):
            add_box(bm, INFRA_REGIONS, (bw + 0.5, 0.22, 6.2), (bx, sy, 20.9), "Bridge_Concrete", bevel=0.03, rot=(tilt, 0, 0))
            add_box(bm, INFRA_REGIONS, (bw, 0.26, 5.7), (bx, sy + (0.05 if sy > 0 else -0.05), 20.9), "TollSign_Green", bevel=0.02, rot=(tilt, 0, 0))
            # Overhead maintenance lamp hoods
            for lx in (bx - 3.6, bx + 3.6):
                add_box(bm, INFRA_REGIONS, (0.9, 1.3, 0.24), (lx, sy * 1.45, 24.2), "Rust_Girder", bevel=0.02)

    return finish_mesh("JakartaHighwaySignGantryMesh", bm, mat_infra, col, smooth_deg=28.0)


def build_wrecked_tactical_pickup(mat_infra, col) -> bpy.types.Object:
    """6. WreckedTacticalPickup (8.6w x 19.2L x 6.9h, Y in [-9.6..+9.6], X/Y centered at 0.0)."""
    bm = bmesh.new()
    # Heavy ladder chassis + rocker sills (Y in [-9.0..+9.0], Z = 1.2..2.2)
    add_box(bm, INFRA_REGIONS, (7.4, 17.8, 1.0), (0.0, 0.0, 1.7), "Rust_Girder", bevel=0.06)

    # Raked front hood & rusted engine panel provide chest-high firearm crouch cover
    add_box(bm, INFRA_REGIONS, (8.2, 5.8, 2.3), (0.0, 6.1, 2.95), "Vehicle_AngkotBlue", bevel=0.18, rot=(4.0, 0, 0))
    add_box(bm, INFRA_REGIONS, (6.4, 4.8, 0.35), (0.0, 6.0, 4.12), "Rust_Girder", bevel=0.08, rot=(5.0, 0, 0))
    # Symmetric front bullbar and rear step bumper keep Y bounding-box center at 0.0
    add_box(bm, INFRA_REGIONS, (8.4, 0.55, 1.35), (0.0, 9.32, 2.25), "Rust_Girder", bevel=0.08)
    add_box(bm, INFRA_REGIONS, (8.4, 0.55, 1.10), (0.0, -9.32, 2.05), "Rust_Girder", bevel=0.08)
    add_box(bm, INFRA_REGIONS, (5.6, 0.35, 1.25), (0.0, 9.10, 3.15), "Dead_RubberGlass", bevel=0.04)

    # Double-cab lower doors (Y = -2.4..+3.4, Z = 1.8..4.25) + upper glass greenhouse + roof (Z = 4.2..6.75)
    add_box(bm, INFRA_REGIONS, (8.3, 5.9, 2.45), (0.0, 0.5, 3.05), "Vehicle_AngkotBlue", bevel=0.14)
    add_box(bm, INFRA_REGIONS, (7.3, 5.1, 2.15), (0.0, 0.35, 5.25), "Dead_RubberGlass", bevel=0.10)
    add_box(bm, INFRA_REGIONS, (7.5, 4.8, 0.42), (0.0, 0.25, 6.52), "Vehicle_AngkotBlue", bevel=0.10)
    # Crisp A, B, C cab roof pillars
    for px in (-3.68, 3.68):
        add_strut_between(bm, INFRA_REGIONS, (px, 3.1, 4.15), (px * 0.96, 2.35, 6.48), 0.22, "Vehicle_AngkotBlue", segs=6)
        add_box(bm, INFRA_REGIONS, (0.36, 0.42, 2.3), (px, 0.35, 5.35), "Vehicle_AngkotBlue", bevel=0.04)
        add_box(bm, INFRA_REGIONS, (0.40, 0.52, 2.3), (px, -2.05, 5.35), "Vehicle_AngkotBlue", bevel=0.04)

    # Hollow open rear pickup cargo bed (Y = -9.1..-2.4): floor at Z=2.3, left/right bed walls & tailgate up to Z=4.35
    add_box(bm, INFRA_REGIONS, (7.8, 6.7, 0.45), (0.0, -5.75, 2.25), "Rust_Girder", bevel=0.04)
    for sx in (-3.85, 3.85):
        add_box(bm, INFRA_REGIONS, (0.62, 6.7, 2.25), (sx, -5.75, 3.28), "Vehicle_AngkotBlue", bevel=0.08)
    add_box(bm, INFRA_REGIONS, (7.8, 0.58, 2.20), (0.0, -8.85, 3.25), "Rust_Girder", bevel=0.06)

    # Tubular steel tactical rollbar behind cab (Y = -2.85, Z = 4.3..6.85)
    for sx in (-3.45, 3.45):
        add_cyl(bm, INFRA_REGIONS, 0.18, 0.18, 2.55, (sx, -2.85, 5.55), "Rust_Girder", segs=8, axis="Z")
        add_strut_between(bm, INFRA_REGIONS, (sx, -2.85, 6.65), (sx, -5.8, 4.25), 0.15, "Rust_Girder", segs=8)
    add_cyl(bm, INFRA_REGIONS, 0.18, 0.18, 7.1, (0.0, -2.85, 6.78), "Rust_Girder", segs=8, axis="X")

    # Flared wheel-arch trims + 4 slumped deflated tires (X = +-3.85, Y = +-5.85, bottom Z = -0.35)
    for sx in (-3.85, 3.85):
        for wy in (-5.85, 5.85):
            add_cyl(bm, INFRA_REGIONS, 1.65, 1.65, 1.25, (sx, wy, 1.30), "Dead_RubberGlass", segs=14, axis="X")
            add_cyl(bm, INFRA_REGIONS, 0.95, 0.95, 1.32, (sx, wy, 1.30), "Rust_Girder", segs=10, axis="X")

    return finish_mesh("WreckedTacticalPickupMesh", bm, mat_infra, col, smooth_deg=30.0)


def build_wrecked_jakarta_minibus(mat_infra, col) -> bpy.types.Object:
    """7. WreckedJakartaMinibus (7.8w x 16.4L x 7.4h, iconic sky-blue Jaksel Angkot microbus)."""
    bm = bmesh.new()
    # Underbody chassis + front/rear bumpers at Y = +-8.05 (keeps cy_b = 0.0!)
    add_box(bm, INFRA_REGIONS, (6.8, 15.4, 0.95), (0.0, 0.0, 1.55), "Rust_Girder", bevel=0.06)
    add_box(bm, INFRA_REGIONS, (7.7, 0.50, 0.95), (0.0, 7.95, 1.75), "Rust_Girder", bevel=0.08)
    add_box(bm, INFRA_REGIONS, (7.7, 0.50, 0.95), (0.0, -7.95, 1.75), "Rust_Girder", bevel=0.08)

    # Lower sky-blue Angkot body tub (Y = -7.8..+7.8, Z = 1.6..4.05) + grille & headlamps on front (+Y)
    add_box(bm, INFRA_REGIONS, (7.6, 15.5, 2.45), (0.0, 0.0, 2.85), "Vehicle_AngkotBlue", bevel=0.18)
    add_box(bm, INFRA_REGIONS, (5.4, 0.28, 1.05), (0.0, 7.72, 2.85), "Dead_RubberGlass", bevel=0.04)
    for hx in (-2.75, 2.75):
        add_box(bm, INFRA_REGIONS, (1.05, 0.30, 0.68), (hx, 7.74, 3.05), "Bridge_Concrete", bevel=0.04)

    # Recessed dark shattered window greenhouse (Z = 4.0..6.45) + window pillars + recessed open side doorway
    add_box(bm, INFRA_REGIONS, (7.05, 14.5, 2.40), (0.0, -0.1, 5.20), "Dead_RubberGlass", bevel=0.12)
    # Recessed dark open passenger sliding-door bay on -X side (balanced by spare-wheel carrier/trim so cx_b stays ~0)
    add_box(bm, INFRA_REGIONS, (0.35, 3.8, 4.1), (-3.68, 0.4, 3.85), "Dead_RubberGlass", bevel=0.03)
    add_box(bm, INFRA_REGIONS, (0.35, 3.8, 1.8), (3.68, 0.4, 3.05), "Rust_Girder", bevel=0.03)

    # Sky-blue window pillars around perimeter
    for py in (-7.1, -3.6, 0.0, 3.6, 7.0):
        for sx in (-3.56, 3.56):
            add_box(bm, INFRA_REGIONS, (0.36, 0.46, 2.42), (sx, py, 5.20), "Vehicle_AngkotBlue", bevel=0.04)
    for sx in (-2.4, 2.4):
        add_box(bm, INFRA_REGIONS, (0.36, 0.36, 2.42), (sx, -7.22, 5.20), "Vehicle_AngkotBlue", bevel=0.04)

    # Weathered white/concrete domed Angkot roof cap (Z = 6.35..6.92) + rusted steel roof luggage rack (Z = 6.9..7.4)
    add_box(bm, INFRA_REGIONS, (7.25, 14.7, 0.56), (0.0, -0.05, 6.62), "Bridge_Concrete", bevel=0.16)
    for sx in (-3.1, 3.1):
        add_cyl(bm, INFRA_REGIONS, 0.09, 0.09, 11.4, (sx, -0.4, 7.22), "Rust_Girder", segs=8, axis="Y")
    for ry in (-5.8, -2.2, 1.4, 5.0):
        add_cyl(bm, INFRA_REGIONS, 0.08, 0.08, 6.3, (0.0, ry, 7.22), "Rust_Girder", segs=8, axis="X")
        for sx in (-3.1, 3.1):
            add_box(bm, INFRA_REGIONS, (0.14, 0.14, 0.36), (sx, ry, 7.04), "Rust_Girder", bevel=0.01)

    # 4 deflated microbus wheels (X = +-3.45, Y = +-4.85, bottom Z = -0.35)
    for sx in (-3.45, 3.45):
        for wy in (-4.85, 4.85):
            add_cyl(bm, INFRA_REGIONS, 1.48, 1.48, 1.05, (sx, wy, 1.13), "Dead_RubberGlass", segs=14, axis="X")
            add_cyl(bm, INFRA_REGIONS, 0.85, 0.85, 1.12, (sx, wy, 1.13), "Rust_Girder", segs=10, axis="X")

    return finish_mesh("WreckedJakartaMinibusMesh", bm, mat_infra, col, smooth_deg=30.0)


def build_jakarta_jersey_barrier(mat_infra, col) -> bpy.types.Object:
    """8. JakartaJerseyBarrier (2.8w x 11.6L x 3.85h flared precast concrete median barrier + exposed rebar)."""
    bm = bmesh.new()
    profile = [
        (-1.40, -0.45), (1.40, -0.45),
        (1.40, 0.65), (0.68, 1.70), (0.54, 3.85),
        (-0.54, 3.85), (-0.68, 1.70), (-1.40, 0.65),
    ]
    add_extruded_profile_along_y(bm, INFRA_REGIONS, profile, -5.65, 5.65, "Bridge_Concrete")

    # Twin dark drainage scupper indents at base + interlocking tongue keys at Y = +-5.72
    for sy in (-2.6, 2.6):
        add_box(bm, INFRA_REGIONS, (2.84, 1.35, 0.36), (0.0, sy, 0.14), "Dead_RubberGlass", bevel=0.02)
    for sy in (-5.72, 5.72):
        add_box(bm, INFRA_REGIONS, (0.48, 0.22, 2.2), (0.0, sy, 1.75), "Rust_Girder", bevel=0.02)

    # Battle-chipped top rebar patch (symmetric around center Y=0 so cy_b=0.0)
    add_box(bm, INFRA_REGIONS, (1.14, 1.9, 0.55), (0.0, 0.0, 3.60), "Rust_Girder", bevel=0.03)
    for ry in (-0.65, 0.0, 0.65):
        add_cyl(bm, INFRA_REGIONS, 0.06, 0.05, 0.85, (0.0, ry, 4.02), "Rust_Girder", segs=6, axis="Z", rot=(10, -8, 0))

    return finish_mesh("JakartaJerseyBarrierMesh", bm, mat_infra, col, smooth_deg=24.0)


def export_single(obj: bpy.types.Object, filename: str, export_mat: bpy.types.Material) -> dict:
    orig_mat = obj.data.materials[0]
    obj.data.materials[0] = export_mat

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
    obj.data.materials[0] = orig_mat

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
    print("BATCH2A_EXPORT |", json.dumps(info))
    return info


def render_contact_sheets(structures_group, street_group):
    scene = bpy.context.scene
    engines = {e.identifier for e in scene.render.bl_rna.properties["engine"].enum_items}
    scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in engines else "BLENDER_EEVEE"
    scene.render.resolution_x = 1600
    scene.render.resolution_y = 920
    scene.render.image_settings.file_format = "PNG"

    world = bpy.data.worlds.new("JakartaBatch2AStudio")
    scene.world = world
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.075, 0.090, 0.110, 1.0)
    bg.inputs["Strength"].default_value = 1.15

    rig_col = bpy.data.collections.new("RenderRig2A")
    scene.collection.children.link(rig_col)

    def add_sun(name, rot_deg, energy, color):
        ld = bpy.data.lights.new(name, type="SUN")
        ld.energy = energy
        ld.color = color
        lo = bpy.data.objects.new(name, ld)
        rig_col.objects.link(lo)
        lo.rotation_euler = (math.radians(rot_deg[0]), math.radians(rot_deg[1]), math.radians(rot_deg[2]))

    add_sun("KeySun", (52, -26, 36), 4.2, (1.0, 0.96, 0.90))
    add_sun("FillSun", (62, 24, -138), 2.4, (0.76, 0.88, 1.0))

    cam_d = bpy.data.cameras.new("Cam2A")
    cam_d.lens = 32.0
    cam_d.clip_end = 2500.0
    cam = bpy.data.objects.new("Cam2A", cam_d)
    rig_col.objects.link(cam)
    scene.camera = cam

    all_objs = list(structures_group) + list(street_group)

    # Sheet 1: Mega Structures (Glass Tower, Mid Office, Highway Bridge, Condet Suspension Footbridge)
    for o in all_objs:
        o.hide_render = True
        o.location = (0.0, 0.0, 0.0)
        o.rotation_euler = (0.0, 0.0, 0.0)

    hwy_bridge, susp_bridge, glass_tower, mid_office = structures_group
    for o in structures_group:
        o.hide_render = False

    glass_tower.location = (-115.0, -25.0, 0.0)
    mid_office.location = (-45.0, -20.0, 0.0)
    susp_bridge.location = (35.0, -10.0, 18.0)
    susp_bridge.rotation_euler = (0.0, 0.0, math.radians(65.0))
    hwy_bridge.location = (65.0, -110.0, 62.0)
    hwy_bridge.rotation_euler = (0.0, 0.0, math.radians(82.0))

    cam.location = Vector((-15.0, 215.0, 96.0))
    cam.rotation_euler = (Vector((-10.0, -35.0, 38.0)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(OUT_DIR, "preview_batch2a_structures.png")
    bpy.ops.render.render(write_still=True)

    # Sheet 2: Arterial Street Infrastructure & Cover (Highway Sign Gantry, Tactical Pickup, Angkot Minibus, Jersey Barrier)
    for o in all_objs:
        o.hide_render = True
        o.location = (0.0, 0.0, 0.0)
        o.rotation_euler = (0.0, 0.0, 0.0)

    gantry, pickup, minibus, barrier = street_group
    for o in street_group:
        o.hide_render = False

    gantry.location = (0.0, -8.0, 0.0)
    pickup.location = (-12.5, 6.0, 0.35)
    pickup.rotation_euler = (0.0, 0.0, math.radians(-22.0))
    minibus.location = (11.5, 6.5, 0.35)
    minibus.rotation_euler = (0.0, 0.0, math.radians(24.0))
    barrier.location = (0.0, 13.0, 0.45)
    barrier.rotation_euler = (0.0, 0.0, math.radians(78.0))

    cam.location = Vector((0.0, 48.0, 18.5))
    cam.rotation_euler = (Vector((0.0, 2.0, 8.5)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(OUT_DIR, "preview_batch2a_street.png")
    bpy.ops.render.render(write_still=True)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    col = bpy.data.collections.new("JakartaBatch2A")
    bpy.context.scene.collection.children.link(col)

    mat_hr, alb_hr = load_pbr_family_material("JakartaHighrise")
    mat_infra, alb_infra = load_pbr_family_material("JakartaInfrastructure")

    exp_hr = make_lightweight_export_material("JakartaHighrise", alb_hr)
    exp_infra = make_lightweight_export_material("JakartaInfrastructure", alb_infra)

    hwy_bridge = build_ciliwung_highway_bridge(mat_infra, col)
    susp_bridge = build_condet_suspension_footbridge(mat_infra, col)
    glass_tower = build_simatupang_glass_tower(mat_hr, col)
    mid_office = build_simatupang_mid_office(mat_hr, col)
    gantry = build_highway_sign_gantry(mat_infra, col)
    pickup = build_wrecked_tactical_pickup(mat_infra, col)
    minibus = build_wrecked_jakarta_minibus(mat_infra, col)
    barrier = build_jakarta_jersey_barrier(mat_infra, col)

    exports = [
        ("CiliwungHighwayBridge", hwy_bridge, exp_infra),
        ("CondetSuspensionFootbridge", susp_bridge, exp_infra),
        ("SimatupangGlassTower", glass_tower, exp_hr),
        ("SimatupangMidOffice", mid_office, exp_hr),
        ("JakartaHighwaySignGantry", gantry, exp_infra),
        ("WreckedTacticalPickup", pickup, exp_infra),
        ("WreckedJakartaMinibus", minibus, exp_infra),
        ("JakartaJerseyBarrier", barrier, exp_infra),
    ]

    metrics = {}
    for key, obj, emat in exports:
        metrics[key] = export_single(obj, f"{key}.glb", emat)

    with open(os.path.join(OUT_DIR, "jakarta_batch2a_metrics.json"), "w", encoding="utf-8") as fh:
        json.dump(metrics, fh, indent=2)

    render_contact_sheets(
        (hwy_bridge, susp_bridge, glass_tower, mid_office),
        (gantry, pickup, minibus, barrier),
    )
    print("BATCH2A_ALL_DONE | 8 GLBs + 2 EEVEE 1K PBR contact sheets rendered.")


if __name__ == "__main__":
    main()
