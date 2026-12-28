"""
Blender 5.2 headless 3D generator for Beyond the Wall Milestone 2 (Batch 2B):
South Jakarta Ruko Raya Pasar Minggu, Permukiman Kampung Pejaten/Condet & RT/RW Gang Portals.

Assets generated (1 Blender unit = 1 Roblox stud, Z-up, X/Y bounding box centered at 0.0):
  Family JakartaKampungRuko (1024x1024 4-map PBR):
    1. RukoRollingDoor_Enterable.glb (20.4w x 25.2d x 30.0h, enterable 13.9h CQB ground shop + front/rear exits)
    2. RukoRowBlock_Closed.glb       (46.4w x 24.8d x 31.6h, merged 3-ruko commercial street row in 1 draw-call)
    3. KampungHouse_Breached.glb     (22.4w x 21.6d x 23.4h, enterable 13.3h CQB house + 4-way breached walls)
    4. KampungClusterBlock.glb       (38.8w x 26.8d x 22.6h, merged 3-house dense kampung residential cluster)
    5. JakartaKampungPortal.glb      (26.0w x 3.6d x 24.4h, 21.6w x 15.2h clear RT/RW hazard portal + utility poles)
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

KAMPUNG_REGIONS = {
    "Damp_Plaster":    (0.018, 0.018, 0.315, 0.482),
    "Exposed_Brick":   (0.018, 0.518, 0.315, 0.982),
    "Rolling_Door":    (0.351, 0.018, 0.648, 0.482),
    "Clay_RoofTile":   (0.351, 0.518, 0.648, 0.982),
    "Corrugated_Zinc": (0.684, 0.018, 0.982, 0.482),
    "Weathered_Wood":  (0.684, 0.518, 0.825, 0.982),
    "Portal_Hazard":   (0.842, 0.518, 0.982, 0.982),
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


def add_cyl(bm, rmap, r1, r2, length, center, region, segs=10, axis="Z", rot=(0.0, 0.0, 0.0)):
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


def add_gable_roof(
    bm,
    rmap,
    cx: float,
    cy: float,
    width_x: float,
    depth_y: float,
    z_eave: float,
    z_ridge: float,
    roof_region: str,
    gable_region: str,
    ridge_along_x: bool = True,
):
    """Build a watertight pitched tropical gable roof with separate roof-slope and triangular gable-wall UV regions."""
    prev = set(bm.faces)
    hx, hy = width_x * 0.5, depth_y * 0.5
    if ridge_along_x:
        v_fl = bm.verts.new((cx - hx, cy + hy, z_eave))
        v_fr = bm.verts.new((cx + hx, cy + hy, z_eave))
        v_bl = bm.verts.new((cx - hx, cy - hy, z_eave))
        v_br = bm.verts.new((cx + hx, cy - hy, z_eave))
        v_rl = bm.verts.new((cx - hx, cy, z_ridge))
        v_rr = bm.verts.new((cx + hx, cy, z_ridge))

        f_front = bm.faces.new([v_fl, v_fr, v_rr, v_rl])
        f_back = bm.faces.new([v_br, v_bl, v_rl, v_rr])
        f_bot = bm.faces.new([v_bl, v_br, v_fr, v_fl])
        f_g1 = bm.faces.new([v_bl, v_fl, v_rl])
        f_g2 = bm.faces.new([v_fr, v_br, v_rr])
        slopes = [f_front, f_back]
        gables = [f_g1, f_g2, f_bot]
    else:
        v_fl = bm.verts.new((cx - hx, cy + hy, z_eave))
        v_fr = bm.verts.new((cx + hx, cy + hy, z_eave))
        v_bl = bm.verts.new((cx - hx, cy - hy, z_eave))
        v_br = bm.verts.new((cx + hx, cy - hy, z_eave))
        v_rf = bm.verts.new((cx, cy + hy, z_ridge))
        v_rb = bm.verts.new((cx, cy - hy, z_ridge))

        f_left = bm.faces.new([v_bl, v_fl, v_rf, v_rb])
        f_right = bm.faces.new([v_fr, v_br, v_rb, v_rf])
        f_bot = bm.faces.new([v_bl, v_br, v_fr, v_fl])
        f_g1 = bm.faces.new([v_fl, v_fr, v_rf])
        f_g2 = bm.faces.new([v_br, v_bl, v_rb])
        slopes = [f_left, f_right]
        gables = [f_g1, f_g2, f_bot]

    nf = [f for f in bm.faces if f not in prev]
    bmesh.ops.recalc_face_normals(bm, faces=nf)
    assign_uvs(bm, rmap, roof_region, slopes)
    assign_uvs(bm, rmap, gable_region, gables)


def finish_mesh(name: str, bm: bmesh.types.BMesh, mat: bpy.types.Material, col: bpy.types.Collection, smooth_deg: float = 28.0) -> bpy.types.Object:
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


def build_ruko_enterable(mat, col) -> bpy.types.Object:
    """1. RukoRollingDoor_Enterable (20w x 22d x 30h, 13.9h clear interior + 11.6w front rolling-door + 8.8w rear exit)."""
    bm = bmesh.new()
    # Deep hillside concrete plinth (Z = -6.5..+0.3) + timber interior shop floor slab
    add_box(bm, KAMPUNG_REGIONS, (20.0, 22.0, 6.6), (0.0, 0.0, -3.2), "Damp_Plaster", bevel=0.10)
    add_box(bm, KAMPUNG_REGIONS, (19.6, 21.6, 0.4), (0.0, 0.0, 0.15), "Weathered_Wood", bevel=0.04)

    # Solid Left & Right ground-floor masonry walls (X = +-9.2, thickness 1.6, Z = +0.3..+14.2)
    for sx in (-9.2, 9.2):
        add_box(bm, KAMPUNG_REGIONS, (1.6, 22.0, 13.9), (sx, 0.0, 7.25), "Damp_Plaster", bevel=0.06)
        add_box(bm, KAMPUNG_REGIONS, (1.68, 7.2, 5.4), (sx, 2.0, 5.2), "Exposed_Brick", bevel=0.04)

    # Front street facade (Y = +10.2): outer concrete piers leaving 11.6w x 11.8h open rolling-door entrance!
    for sx in (-7.1, 7.1):
        add_box(bm, KAMPUNG_REGIONS, (2.6, 1.6, 13.9), (sx, 10.2, 7.25), "Damp_Plaster", bevel=0.06)
    # Jammed half-raised steel rolling-door canister & bent curtain hanging down only to Z = +12.1 (11.8h headroom!)
    add_box(bm, KAMPUNG_REGIONS, (12.2, 1.8, 1.4), (0.0, 10.3, 13.5), "Rolling_Door", bevel=0.06)
    add_box(bm, KAMPUNG_REGIONS, (11.6, 0.35, 1.3), (0.0, 10.3, 12.6), "Rolling_Door", bevel=0.03, rot=(6.0, 0, 0))

    # Rear escape wall (Y = -10.2): masonry piers leaving 8.8w x 11.2h open rear escape doorway + wood lintel
    for sx in (-6.4, 6.4):
        add_box(bm, KAMPUNG_REGIONS, (4.0, 1.6, 13.9), (sx, -10.2, 7.25), "Exposed_Brick", bevel=0.06)
    add_box(bm, KAMPUNG_REGIONS, (9.2, 1.6, 2.7), (0.0, -10.2, 12.85), "Damp_Plaster", bevel=0.05)
    add_box(bm, KAMPUNG_REGIONS, (9.4, 1.75, 0.45), (0.0, -10.2, 11.45), "Weathered_Wood", bevel=0.03)

    # Balanced front & rear corrugated zinc street awnings (Y = +-11.4, keeps cy_b = 0.0!)
    for sy, tilt in ((11.4, 12.0), (-11.4, -12.0)):
        add_box(bm, KAMPUNG_REGIONS, (20.4, 2.4, 0.24), (0.0, sy, 13.8), "Corrugated_Zinc", bevel=0.03, rot=(tilt, 0, 0))

    # 2nd-Floor Slab & Upper Apartment Story (Z = +14.2..+27.8)
    add_box(bm, KAMPUNG_REGIONS, (20.4, 22.4, 1.1), (0.0, 0.0, 14.75), "Damp_Plaster", bevel=0.06)
    add_box(bm, KAMPUNG_REGIONS, (19.8, 21.4, 12.4), (0.0, 0.0, 21.4), "Damp_Plaster", bevel=0.08)
    # Upper exposed brick scars & wooden shuttered windows on front & back
    for sy in (-10.75, 10.75):
        for wx in (-5.2, 0.0, 5.2):
            add_box(bm, KAMPUNG_REGIONS, (3.2, 0.45, 4.6), (wx, sy, 21.2), "Weathered_Wood", bevel=0.03)
    for sx in (-9.95, 9.95):
        add_box(bm, KAMPUNG_REGIONS, (0.28, 9.0, 6.2), (sx, 0.0, 20.8), "Exposed_Brick", bevel=0.03)

    # Commercial fascia signboard band + pitched zinc top cap (Z = +27.6..+30.0)
    add_box(bm, KAMPUNG_REGIONS, (20.4, 22.2, 1.4), (0.0, 0.0, 28.1), "Portal_Hazard", bevel=0.05)
    add_gable_roof(bm, KAMPUNG_REGIONS, 0.0, 0.0, 19.6, 21.0, 28.6, 30.2, "Corrugated_Zinc", "Damp_Plaster", ridge_along_x=True)

    return finish_mesh("RukoRollingDoorEnterableMesh", bm, mat, col)


def build_ruko_row_block(mat, col) -> bpy.types.Object:
    """2. RukoRowBlock_Closed (46.0w x 25.2d x 31.6h, 3 distinct Ruko facades & heights merged in 1 MeshPart)."""
    bm = bmesh.new()
    add_box(bm, KAMPUNG_REGIONS, (46.0, 22.0, 7.2), (0.0, 0.0, -3.4), "Damp_Plaster", bevel=0.12)

    # Unit A (Left, X = -15.3): Low 2-story mossy cream plaster ruko + wide wood shutters + pitched seng roof (Z=27.8)
    sx_l = -15.3
    add_box(bm, KAMPUNG_REGIONS, (15.4, 21.6, 26.0), (sx_l, 0.0, 13.1), "Damp_Plaster", bevel=0.08)
    for sy in (-10.85, 10.85):
        add_box(bm, KAMPUNG_REGIONS, (11.6, 0.35, 11.2), (sx_l, sy, 5.9), "Rolling_Door", bevel=0.03)
        for wx in (sx_l - 3.6, sx_l + 3.6):
            add_box(bm, KAMPUNG_REGIONS, (3.2, 0.42, 4.4), (wx, sy, 19.8), "Weathered_Wood", bevel=0.03)
    for sy, tilt in ((11.4, 11.0), (-11.4, -11.0)):
        add_box(bm, KAMPUNG_REGIONS, (15.4, 2.4, 0.22), (sx_l, sy, 12.5), "Corrugated_Zinc", bevel=0.03, rot=(tilt, 0, 0))
    add_gable_roof(bm, KAMPUNG_REGIONS, sx_l, 0.0, 15.2, 21.2, 26.1, 28.0, "Corrugated_Zinc", "Damp_Plaster", ridge_along_x=True)

    # Unit B (Center, X = 0.0): Tall 2.5-story exposed red-brick ruko + hazard fascia + clay genteng roof (Z=31.6)
    add_box(bm, KAMPUNG_REGIONS, (15.4, 22.2, 29.2), (0.0, 0.0, 14.7), "Exposed_Brick", bevel=0.08)
    add_box(bm, KAMPUNG_REGIONS, (15.6, 22.4, 13.0), (0.0, 0.0, 6.6), "Damp_Plaster", bevel=0.06)
    for sy in (-11.25, 11.25):
        add_box(bm, KAMPUNG_REGIONS, (12.0, 0.35, 11.6), (0.0, sy, 6.2), "Rolling_Door", bevel=0.03)
        add_box(bm, KAMPUNG_REGIONS, (13.4, 0.40, 2.1), (0.0, sy, 14.4), "Portal_Hazard", bevel=0.03)
        for wx in (-3.8, 3.8):
            add_box(bm, KAMPUNG_REGIONS, (3.2, 0.44, 4.8), (wx, sy, 21.8), "Weathered_Wood", bevel=0.03)
    for sy, tilt in ((11.5, 11.0), (-11.5, -11.0)):
        add_box(bm, KAMPUNG_REGIONS, (15.6, 2.2, 0.24), (0.0, sy, 13.0), "Corrugated_Zinc", bevel=0.03, rot=(tilt, 0, 0))
    add_gable_roof(bm, KAMPUNG_REGIONS, 0.0, 0.0, 15.4, 22.0, 29.2, 31.6, "Clay_RoofTile", "Exposed_Brick", ridge_along_x=True)

    # Unit C (Right, X = +15.3): Mid-tall boxy parapet warung ruko + 3 vertical louver windows + brick wainscot (Z=29.8)
    sx_r = 15.3
    add_box(bm, KAMPUNG_REGIONS, (15.4, 21.8, 28.4), (sx_r, 0.0, 14.3), "Damp_Plaster", bevel=0.08)
    add_box(bm, KAMPUNG_REGIONS, (15.5, 22.0, 6.8), (sx_r, 0.0, 3.5), "Exposed_Brick", bevel=0.06)
    add_box(bm, KAMPUNG_REGIONS, (15.5, 22.0, 1.8), (sx_r, 0.0, 28.9), "Corrugated_Zinc", bevel=0.05)
    for sy in (-10.95, 10.95):
        add_box(bm, KAMPUNG_REGIONS, (11.4, 0.35, 11.4), (sx_r, sy, 6.0), "Rolling_Door", bevel=0.03)
        for wx in (sx_r - 4.2, sx_r, sx_r + 4.2):
            add_box(bm, KAMPUNG_REGIONS, (2.1, 0.42, 5.4), (wx, sy, 21.0), "Weathered_Wood", bevel=0.03)
    for sy, tilt in ((11.4, 15.0), (-11.4, -15.0)):
        add_box(bm, KAMPUNG_REGIONS, (15.4, 2.4, 0.22), (sx_r, sy, 13.4), "Clay_RoofTile", bevel=0.03, rot=(tilt, 0, 0))

    return finish_mesh("RukoRowBlockClosedMesh", bm, mat, col)


def build_kampung_house_breached(mat, col) -> bpy.types.Object:
    """3. KampungHouse_Breached (22.8w x 22.4d x 26.4h, 2-story half-loft + 13.3h enterable 4-way breached CQB room)."""
    bm = bmesh.new()
    add_box(bm, KAMPUNG_REGIONS, (22.0, 20.0, 6.6), (0.0, 0.0, -3.2), "Exposed_Brick", bevel=0.10)
    add_box(bm, KAMPUNG_REGIONS, (21.6, 19.6, 0.4), (0.0, 0.0, 0.15), "Weathered_Wood", bevel=0.04)

    # Corner L-piers preserve 4-way front, rear, and side-breach Quick Dodge escape routes
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            reg_fb = "Exposed_Brick" if (sx * sy > 0) else "Damp_Plaster"
            add_box(bm, KAMPUNG_REGIONS, (6.6, 1.5, 13.3), (sx * 7.7, sy * 9.25, 6.95), reg_fb, bevel=0.06)
            add_box(bm, KAMPUNG_REGIONS, (1.5, 4.4, 13.3), (sx * 10.25, sy * 6.4, 6.95), "Damp_Plaster", bevel=0.06)
            add_box(bm, KAMPUNG_REGIONS, (1.6, 1.1, 2.4), (sx * 10.25, sy * 3.8, 1.5), "Exposed_Brick", bevel=0.04)

    for sy in (-9.25, 9.25):
        add_box(bm, KAMPUNG_REGIONS, (9.2, 1.5, 2.3), (0.0, sy, 12.45), "Damp_Plaster", bevel=0.05)
        add_box(bm, KAMPUNG_REGIONS, (9.2, 1.65, 0.42), (0.0, sy, 11.35), "Weathered_Wood", bevel=0.03)
    for sx in (-10.25, 10.25):
        add_box(bm, KAMPUNG_REGIONS, (1.5, 8.8, 2.5), (sx, 0.0, 12.35), "Exposed_Brick", bevel=0.05)

    for sy, tilt in ((10.3, 12.0), (-10.3, -12.0)):
        add_box(bm, KAMPUNG_REGIONS, (22.4, 1.8, 0.20), (0.0, sy, 12.8), "Corrugated_Zinc", bevel=0.02, rot=(tilt, 0, 0))

    # Solid ceiling deck (Z=+13.6..+14.3) + 2nd-story half-loft loteng (15.2w x 15.6d, Z=+14.3..+21.2) + clay genteng roof
    add_box(bm, KAMPUNG_REGIONS, (22.4, 20.4, 0.7), (0.0, 0.0, 13.95), "Weathered_Wood", bevel=0.05)
    add_gable_roof(bm, KAMPUNG_REGIONS, 0.0, 0.0, 22.8, 20.8, 14.3, 18.6, "Corrugated_Zinc", "Damp_Plaster", ridge_along_x=True)
    add_box(bm, KAMPUNG_REGIONS, (14.8, 15.6, 7.2), (0.0, 0.0, 18.0), "Damp_Plaster", bevel=0.06)
    for sy in (-7.85, 7.85):
        for wx in (-3.6, 3.6):
            add_box(bm, KAMPUNG_REGIONS, (2.6, 0.36, 3.2), (wx, sy, 19.0), "Weathered_Wood", bevel=0.03)
    add_gable_roof(bm, KAMPUNG_REGIONS, 0.0, 0.0, 15.8, 16.6, 21.5, 26.4, "Clay_RoofTile", "Exposed_Brick", ridge_along_x=True)

    return finish_mesh("KampungHouseBreachedMesh", bm, mat, col)


def build_kampung_cluster_block(mat, col) -> bpy.types.Object:
    """4. KampungClusterBlock (38.8w x 26.8d x 22.6h, merged 3-house residential cluster for Ring 2 villages)."""
    bm = bmesh.new()
    # Shared deep hillside masonry plinth (Z = -7.0..+0.2)
    add_box(bm, KAMPUNG_REGIONS, (38.0, 25.6, 7.2), (0.0, 0.0, -3.4), "Exposed_Brick", bevel=0.12)

    # Outer twin 1-story clay-roof kampung homes (X = +-12.6, symmetric so cx_b = 0.0!)
    for sx in (-12.6, 12.6):
        add_box(bm, KAMPUNG_REGIONS, (12.6, 24.4, 12.6), (sx, 0.0, 6.4), "Damp_Plaster", bevel=0.08)
        for sy in (-12.25, 12.25):
            add_box(bm, KAMPUNG_REGIONS, (3.2, 0.36, 7.6), (sx, sy, 4.1), "Weathered_Wood", bevel=0.03)
            for wx in (sx - 3.6, sx + 3.6):
                add_box(bm, KAMPUNG_REGIONS, (2.6, 0.36, 3.8), (wx, sy, 6.6), "Weathered_Wood", bevel=0.03)
        add_gable_roof(bm, KAMPUNG_REGIONS, sx, 0.0, 13.2, 25.4, 12.7, 19.2, "Clay_RoofTile", "Damp_Plaster", ridge_along_x=False)

    # Taller 2-story central brick-and-zinc kampung house (X = 0.0, Z = 0..22.6)
    add_box(bm, KAMPUNG_REGIONS, (13.2, 25.8, 18.8), (0.0, 0.0, 9.5), "Exposed_Brick", bevel=0.08)
    add_box(bm, KAMPUNG_REGIONS, (13.4, 26.0, 9.6), (0.0, 0.0, 4.9), "Damp_Plaster", bevel=0.06)
    for sy, tilt in ((13.1, 12.0), (-13.1, -12.0)):
        add_box(bm, KAMPUNG_REGIONS, (13.6, 1.8, 0.22), (0.0, sy, 10.2), "Corrugated_Zinc", bevel=0.02, rot=(tilt, 0, 0))
    for sy in (-12.95, 12.95):
        for wx in (-3.4, 3.4):
            add_box(bm, KAMPUNG_REGIONS, (2.8, 0.38, 3.8), (wx, sy, 14.4), "Weathered_Wood", bevel=0.03)
    add_gable_roof(bm, KAMPUNG_REGIONS, 0.0, 0.0, 13.8, 26.4, 18.9, 22.6, "Corrugated_Zinc", "Exposed_Brick", ridge_along_x=True)

    return finish_mesh("KampungClusterBlockMesh", bm, mat, col)


def build_jakarta_kampung_portal(mat, col) -> bpy.types.Object:
    """5. JakartaKampungPortal (26.0w x 3.6d x 24.4h, 21.6w x 15.2h clear RT/RW gang portal + twin PLN concrete poles)."""
    bm = bmesh.new()
    # Twin concrete plinth bollards + black-yellow Portal_Hazard steel uprights + precast PLN utility poles (X = +-11.6..12.3)
    for sx in (-1.0, 1.0):
        add_box(bm, KAMPUNG_REGIONS, (2.2, 2.6, 5.2), (sx * 11.8, 0.0, -0.9), "Damp_Plaster", bevel=0.08)
        # Black-and-yellow striped portal steel column (X = +-11.3, Z = +1.5..+16.2)
        add_cyl(bm, KAMPUNG_REGIONS, 0.34, 0.32, 14.8, (sx * 11.3, 0.0, 8.9), "Portal_Hazard", segs=10, axis="Z")
        # Precast octagonal concrete PLN utility pole beside portal (X = +-12.35, Z = +1.5..+24.2)
        add_cyl(bm, KAMPUNG_REGIONS, 0.56, 0.36, 22.8, (sx * 12.35, 0.0, 12.9), "Damp_Plaster", segs=8, axis="Z")
        # Steel utility cross-arms & ceramic insulators near pole top
        for arm_z in (21.4, 23.3):
            add_box(bm, KAMPUNG_REGIONS, (0.28, 3.4, 0.28), (sx * 12.35, 0.0, arm_z), "Rolling_Door", bevel=0.02)
            for iy in (-1.4, 0.0, 1.4):
                add_cyl(bm, KAMPUNG_REGIONS, 0.14, 0.10, 0.42, (sx * 12.35, iy, arm_z + 0.32), "Damp_Plaster", segs=8, axis="Z")

    # Overhead black-and-yellow RT/RW Gang Portal crossbar & weathered Gapura header sign (Z = +15.4..+18.2, clear 15.2h!)
    add_cyl(bm, KAMPUNG_REGIONS, 0.28, 0.28, 23.2, (0.0, 0.0, 15.5), "Portal_Hazard", segs=10, axis="X")
    add_cyl(bm, KAMPUNG_REGIONS, 0.22, 0.22, 23.2, (0.0, 0.0, 17.9), "Portal_Hazard", segs=10, axis="X")
    add_box(bm, KAMPUNG_REGIONS, (14.6, 0.42, 2.2), (0.0, 0.0, 16.7), "Corrugated_Zinc", bevel=0.04)
    add_box(bm, KAMPUNG_REGIONS, (15.0, 0.52, 0.32), (0.0, 0.0, 17.85), "Exposed_Brick", bevel=0.03)

    return finish_mesh("JakartaKampungPortalMesh", bm, mat, col)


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
    print("BATCH2B_EXPORT |", json.dumps(info))
    return info


def render_contact_sheet(objs):
    scene = bpy.context.scene
    engines = {e.identifier for e in scene.render.bl_rna.properties["engine"].enum_items}
    scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in engines else "BLENDER_EEVEE"
    scene.render.resolution_x = 1600
    scene.render.resolution_y = 920
    scene.render.image_settings.file_format = "PNG"

    world = bpy.data.worlds.new("JakartaBatch2BStudio")
    scene.world = world
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.078, 0.092, 0.108, 1.0)
    bg.inputs["Strength"].default_value = 1.15

    rig_col = bpy.data.collections.new("RenderRig2B")
    scene.collection.children.link(rig_col)

    def add_sun(name, rot_deg, energy, color):
        ld = bpy.data.lights.new(name, type="SUN")
        ld.energy = energy
        ld.color = color
        lo = bpy.data.objects.new(name, ld)
        rig_col.objects.link(lo)
        lo.rotation_euler = (math.radians(rot_deg[0]), math.radians(rot_deg[1]), math.radians(rot_deg[2]))

    add_sun("KeySun", (50, -28, 34), 4.2, (1.0, 0.95, 0.88))
    add_sun("FillSun", (60, 26, -140), 2.3, (0.76, 0.88, 1.0))

    cam_d = bpy.data.cameras.new("Cam2B")
    cam_d.lens = 32.0
    cam_d.clip_end = 1500.0
    cam = bpy.data.objects.new("Cam2B", cam_d)
    rig_col.objects.link(cam)
    scene.camera = cam

    ruko_ent, ruko_row, kamp_br, kamp_cl, portal = objs
    ruko_row.location = (-36.0, -18.0, 0.0)
    kamp_cl.location = (32.0, -18.0, 0.0)
    ruko_ent.location = (-28.0, 18.0, 0.0)
    ruko_ent.rotation_euler = (0.0, 0.0, math.radians(-18.0))
    kamp_br.location = (28.0, 18.0, 0.0)
    kamp_br.rotation_euler = (0.0, 0.0, math.radians(24.0))
    portal.location = (0.0, 22.0, 0.0)

    cam.location = Vector((0.0, 108.0, 44.0))
    cam.rotation_euler = (Vector((0.0, -2.0, 13.0)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(OUT_DIR, "preview_batch2b_kampung_ruko.png")
    bpy.ops.render.render(write_still=True)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    col = bpy.data.collections.new("JakartaBatch2B")
    bpy.context.scene.collection.children.link(col)

    mat_kr, alb_kr = load_pbr_family_material("JakartaKampungRuko")
    exp_kr = make_lightweight_export_material("JakartaKampungRuko", alb_kr)

    ruko_ent = build_ruko_enterable(mat_kr, col)
    ruko_row = build_ruko_row_block(mat_kr, col)
    kamp_br = build_kampung_house_breached(mat_kr, col)
    kamp_cl = build_kampung_cluster_block(mat_kr, col)
    portal = build_jakarta_kampung_portal(mat_kr, col)

    exports = [
        ("RukoRollingDoor_Enterable", ruko_ent),
        ("RukoRowBlock_Closed", ruko_row),
        ("KampungHouse_Breached", kamp_br),
        ("KampungClusterBlock", kamp_cl),
        ("JakartaKampungPortal", portal),
    ]
    metrics = {}
    for key, obj in exports:
        metrics[key] = export_single(obj, f"{key}.glb", exp_kr)

    with open(os.path.join(OUT_DIR, "jakarta_batch2b_metrics.json"), "w", encoding="utf-8") as fh:
        json.dump(metrics, fh, indent=2)

    render_contact_sheet((ruko_ent, ruko_row, kamp_br, kamp_cl, portal))
    print("BATCH2B_ALL_DONE | 5 GLBs + 1K PBR EEVEE contact sheet rendered.")


if __name__ == "__main__":
    main()
