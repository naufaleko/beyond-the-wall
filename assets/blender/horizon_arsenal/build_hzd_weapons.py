"""
Blender 5.2.1 LTS headless builder for 4 Hard-Surface Horizon Zero Dawn Weapons.
Every weapon is built upright along Blender +Z (handle center at Z=0, blade/head pointing +Z, edge facing -Y forward)
so Roblox GLB import (export_yup=True) maps straight to +Y up, -Z forward!

Sub-objects are grouped by material for crisp Roblox PBR + Neon energy accents:
  - hzd_solaris_blade.glb   (Solaris Blade - Carja Greatsword, Solar Gold #FFB336)
  - hzd_forgebreaker.glb    (Forgebreaker - Blaze Warhammer, Molten Blaze #FF561A)
  - hzd_tempest_lance.glb   (Tempest Lance - Stormbird Halberd, Arc Cyan #28E8FF)
  - hzd_override_katana.glb (Override Twins - Override Curved Katana, Astral Violet #B84CFF)
  - preview_weapons_hzd.png (4-weapon EEVEE studio hero showcase render)
"""
import math
import os
import bpy
import bmesh
from mathutils import Matrix, Vector

OUT_DIR = r"C:\Users\ASUS\Documents\Code\Roblox Development\Test-map\assets\blender\horizon_arsenal"
os.makedirs(OUT_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, rgb, metallic=0.0, roughness=0.4, emission_strength=0.0):
    mat = bpy.data.materials.get(name)
    if mat:
        return mat
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (rgb[0], rgb[1], rgb[2], 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = (rgb[0], rgb[1], rgb[2], 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def mat_palette():
    return {
        "ceramic":  make_mat("HZD_Ceramic",  (0.84, 0.85, 0.88), metallic=0.08, roughness=0.28),
        "obsidian": make_mat("HZD_Obsidian", (0.10, 0.11, 0.14), metallic=0.65, roughness=0.24),
        "gunmetal": make_mat("HZD_Gunmetal", (0.20, 0.22, 0.26), metallic=0.88, roughness=0.34),
        "bronze":   make_mat("HZD_Bronze",   (0.76, 0.50, 0.22), metallic=0.92, roughness=0.30),
        "copper":   make_mat("HZD_Copper",   (0.80, 0.40, 0.20), metallic=0.94, roughness=0.28),
        "leather":  make_mat("HZD_Leather",  (0.24, 0.14, 0.09), metallic=0.0,  roughness=0.78),
        "steel":    make_mat("HZD_Steel",    (0.74, 0.78, 0.83), metallic=0.96, roughness=0.18),
        "glow_gold":   make_mat("HZD_GlowGold",   (1.00, 0.68, 0.16), metallic=0.0, roughness=0.1, emission_strength=6.0),
        "glow_blaze":  make_mat("HZD_GlowBlaze",  (1.00, 0.34, 0.10), metallic=0.0, roughness=0.1, emission_strength=6.5),
        "glow_cyan":   make_mat("HZD_GlowCyan",   (0.16, 0.91, 1.00), metallic=0.0, roughness=0.1, emission_strength=6.5),
        "glow_violet": make_mat("HZD_GlowViolet", (0.72, 0.30, 1.00), metallic=0.0, roughness=0.1, emission_strength=6.5),
    }


def add_bm_box(bm, sx, sy, sz, loc=(0, 0, 0), rot=(0, 0, 0), bevel=0.006, segs=2):
    sub = bmesh.new()
    bmesh.ops.create_cube(sub, size=1.0)
    bmesh.ops.scale(sub, vec=(sx, sy, sz), verts=sub.verts[:])
    if bevel > 0.0:
        bmesh.ops.bevel(sub, geom=sub.edges[:], offset=bevel, segments=segs, affect="EDGES", clamp_overlap=True)
    xf = Matrix.Translation(loc) @ Matrix.Rotation(rot[2], 4, "Z") @ Matrix.Rotation(rot[1], 4, "Y") @ Matrix.Rotation(rot[0], 4, "X")
    bmesh.ops.transform(sub, matrix=xf, verts=sub.verts[:])
    me = bpy.data.meshes.new("_tmp")
    sub.to_mesh(me); sub.free()
    bm.from_mesh(me); bpy.data.meshes.remove(me)


def add_bm_cyl(bm, r_bot, r_top, depth, segs=16, loc=(0, 0, 0), rot=(0, 0, 0), bevel=0.004):
    sub = bmesh.new()
    bmesh.ops.create_cone(sub, cap_ends=True, cap_tris=False, segments=segs, radius1=r_bot, radius2=r_top, depth=depth)
    if bevel > 0.0:
        rims = [e for e in sub.edges if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > math.radians(55)]
        if rims:
            bmesh.ops.bevel(sub, geom=rims, offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
    xf = Matrix.Translation(loc) @ Matrix.Rotation(rot[2], 4, "Z") @ Matrix.Rotation(rot[1], 4, "Y") @ Matrix.Rotation(rot[0], 4, "X")
    bmesh.ops.transform(sub, matrix=xf, verts=sub.verts[:])
    me = bpy.data.meshes.new("_tmp")
    sub.to_mesh(me); sub.free()
    bm.from_mesh(me); bpy.data.meshes.remove(me)


def add_bm_loft_blade(bm, sections):
    """Loft closed sharp diamond/hex blade cross-sections: [(z, w_x_pos, w_x_neg, thick_y, y_offset)]."""
    rings = []
    for z, wx_p, wx_n, ty, yo in sections:
        # 6-point hexagonal/beveled blade cross section: sharp front/back edges (+X/-X), flat bevel spine
        ring = [
            bm.verts.new((wx_p, yo, z)),                      # sharp edge +X
            bm.verts.new((wx_p * 0.42, yo + ty, z)),          # bevel shoulder +Y
            bm.verts.new((-wx_n * 0.42, yo + ty, z)),         # bevel shoulder -X+Y
            bm.verts.new((-wx_n, yo, z)),                     # edge -X
            bm.verts.new((-wx_n * 0.42, yo - ty, z)),         # bevel shoulder -X-Y
            bm.verts.new((wx_p * 0.42, yo - ty, z)),          # bevel shoulder +X-Y
        ]
        rings.append(ring)
    for i in range(len(rings) - 1):
        a, b = rings[i], rings[i + 1]
        for j in range(6):
            nj = (j + 1) % 6
            bm.faces.new((a[j], a[nj], b[nj], b[j]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])


def add_bm_cord_wrap(bm, radius, z0, z1, count=9, tube_r=0.011, segs=14):
    """Stacked diagonal leather/cord handle grip bands."""
    dz = (z1 - z0) / max(1, count)
    for i in range(count):
        zc = z0 + dz * (i + 0.5)
        tilt = math.radians(10 if i % 2 == 0 else -10)
        add_bm_cyl(bm, radius, radius * 0.96, dz * 0.72, segs=segs, loc=(0, 0, zc), rot=(tilt, 0, 0), bevel=0.003)


def finish_group_obj(name, bm, mat, smooth=False, parent=None):
    if len(bm.verts) == 0:
        bm.free()
        return None
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new(name + "Mesh")
    bm.to_mesh(me)
    bm.free()
    for poly in me.polygons:
        poly.use_smooth = smooth
    obj = bpy.data.objects.new(name, me)
    obj.data.materials.append(mat)
    bpy.context.scene.collection.objects.link(obj)
    if parent:
        obj.parent = parent
    return obj


def export_glb(objs, filename):
    bpy.ops.object.select_all(action="DESELECT")
    tris = 0
    for o in objs:
        o.select_set(True)
        me = o.data
        me.calc_loop_triangles()
        tris += len(me.loop_triangles)
    bpy.context.view_layer.objects.active = objs[0]
    path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
        export_texcoords=True,
        export_normals=True,
    )
    print(f"EXPORTED {filename}: parts={len(objs)} tris={tris}")
    return path


# =============================================================================
# 1. SOLARIS BLADE (Horizon Carja Greatsword — Solar Gold)
#    Total height ~1.95m (approx 7.0 studs in Roblox!)
# =============================================================================
def build_solaris_blade(P):
    b_gun = bmesh.new()
    b_cer = bmesh.new()
    b_brz = bmesh.new()
    b_lth = bmesh.new()
    b_stl = bmesh.new()
    b_glw = bmesh.new()

    # Pommel & braided handle (grip center Z = 0.0)
    add_bm_cyl(b_brz, 0.052, 0.036, 0.075, segs=8, loc=(0, 0, -0.29))
    add_bm_box(b_gun, 0.058, 0.048, 0.07, loc=(0, 0, -0.34), rot=(0, math.radians(45), 0), bevel=0.008)
    add_bm_cyl(b_glw, 0.028, 0.028, 0.026, segs=8, loc=(0, 0, -0.34), rot=(math.radians(90), 0, 0), bevel=0.002)
    add_bm_cyl(b_gun, 0.030, 0.032, 0.50, segs=12, loc=(0, 0, 0.0), bevel=0.002)
    add_bm_cord_wrap(b_lth, 0.036, -0.23, 0.22, count=10, segs=12)
    add_bm_cyl(b_brz, 0.044, 0.050, 0.045, segs=10, loc=(0, 0, 0.25))

    # Mechanical winged Carja crossguard + circular Solar coil reactor
    add_bm_box(b_gun, 0.44, 0.095, 0.125, loc=(0, 0, 0.34), bevel=0.012)
    add_bm_cyl(b_brz, 0.095, 0.095, 0.115, segs=16, loc=(0, 0, 0.34), rot=(math.radians(90), 0, 0), bevel=0.006)
    add_bm_cyl(b_glw, 0.068, 0.068, 0.126, segs=16, loc=(0, 0, 0.34), rot=(math.radians(90), 0, 0), bevel=0.004)
    # Crossed mechanical retaining rings across reactor
    add_bm_box(b_brz, 0.17, 0.132, 0.020, loc=(0, 0, 0.34), rot=(0, math.radians(45), 0), bevel=0.003)
    add_bm_box(b_brz, 0.17, 0.132, 0.020, loc=(0, 0, 0.34), rot=(0, math.radians(-45), 0), bevel=0.003)

    for s in (-1, 1):
        # Swept ceramic wing shoulders
        add_bm_box(b_cer, 0.26, 0.082, 0.078, loc=(s * 0.26, 0, 0.365), rot=(0, math.radians(-s * 18), 0), bevel=0.010)
        add_bm_box(b_brz, 0.16, 0.060, 0.042, loc=(s * 0.36, 0, 0.425), rot=(0, math.radians(-s * 34), 0), bevel=0.006)
        add_bm_box(b_glw, 0.12, 0.090, 0.018, loc=(s * 0.25, 0, 0.355), rot=(0, math.radians(-s * 18), 0), bevel=0.002)
        # Blade clamp cheek plates
        add_bm_box(b_cer, 0.085, 0.095, 0.32, loc=(s * 0.115, 0, 0.56), rot=(0, math.radians(s * 6), 0), bevel=0.008)

    # Wide steel cleaver blade core (tapered split-edge Horizon silhouette!)
    blade_sections = [
        (0.40, 0.165, 0.165, 0.026, 0.0),
        (0.62, 0.215, 0.215, 0.025, 0.0),
        (0.95, 0.185, 0.185, 0.022, 0.0),
        (1.28, 0.200, 0.200, 0.020, 0.0),
        (1.56, 0.145, 0.145, 0.016, 0.0),
        (1.76, 0.018, 0.018, 0.005, 0.0),
    ]
    add_bm_loft_blade(b_stl, blade_sections)

    # Overlapping Carja white ceramic armor spine panels flanking the glowing channel
    for i, (zp, wx, h) in enumerate([(0.66, 0.072, 0.28), (0.98, 0.066, 0.26), (1.28, 0.058, 0.24)]):
        for s in (-1, 1):
            add_bm_box(b_cer, 0.048, 0.072, h, loc=(s * wx, 0, zp), rot=(0, math.radians(-s * 2.5), 0), bevel=0.006)
            add_bm_box(b_brz, 0.056, 0.078, 0.022, loc=(s * wx, 0, zp + h * 0.44), bevel=0.003)

    # Dark gunmetal inner spine bridge ribs
    for zp in (0.50, 0.82, 1.13, 1.42):
        add_bm_box(b_gun, 0.125, 0.064, 0.042, loc=(0, 0, zp), bevel=0.005)

    # Central Solar Plasma energy core channel + continuous flush tip edge rails
    add_bm_box(b_glw, 0.032, 0.068, 1.08, loc=(0, 0, 1.00), bevel=0.004)
    for s in (-1, 1):
        # Continuous lofted plasma bevel hugging exact steel blade shoulders
        for i in range(len(blade_sections) - 1):
            z0, wx0, _, _, _ = blade_sections[i]
            z1, wx1, _, _, _ = blade_sections[i + 1]
            x0, x1 = s * (wx0 * 0.94), s * (wx1 * 0.94)
            dx, dz = x1 - x0, z1 - z0
            seg_l = math.sqrt(dx * dx + dz * dz)
            ang = math.atan2(dx, dz)
            add_bm_box(b_glw, 0.018, 0.018, seg_l * 1.04, loc=((x0 + x1) * 0.5, 0, (z0 + z1) * 0.5), rot=(0, ang, 0), bevel=0.002)

    objs = [
        finish_group_obj("SolarisBlade_Gunmetal", b_gun, P["gunmetal"], False),
        finish_group_obj("SolarisBlade_Ceramic",  b_cer, P["ceramic"],  False),
        finish_group_obj("SolarisBlade_Bronze",   b_brz, P["bronze"],   False),
        finish_group_obj("SolarisBlade_Leather",  b_lth, P["leather"],  True),
        finish_group_obj("SolarisBlade_Steel",    b_stl, P["steel"],    False),
        finish_group_obj("SolarisBlade_Glow",     b_glw, P["glow_gold"], False),
    ]
    return [o for o in objs if o]


# =============================================================================
# 2. FORGEBREAKER (Horizon Blaze Warhammer — Molten Ember)
#    Total height ~1.98m (~7.1 studs)
# =============================================================================
def build_forgebreaker(P):
    b_gun = bmesh.new()
    b_cer = bmesh.new()
    b_brz = bmesh.new()
    b_lth = bmesh.new()
    b_stl = bmesh.new()
    b_glw = bmesh.new()

    # Heavy reinforced steel/gunmetal shaft (grip center Z = 0.0)
    add_bm_cyl(b_brz, 0.056, 0.044, 0.095, segs=8, loc=(0, 0, -0.44))
    add_bm_box(b_gun, 0.072, 0.072, 0.06, loc=(0, 0, -0.49), rot=(0, 0, math.radians(45)), bevel=0.008)
    add_bm_cyl(b_gun, 0.032, 0.036, 1.98, segs=12, loc=(0, 0, 0.56), bevel=0.003)
    add_bm_cord_wrap(b_lth, 0.041, -0.24, 0.24, count=10, segs=12)
    add_bm_cord_wrap(b_lth, 0.042, 0.62, 0.86, count=5, segs=12)
    # Bronze locking collars & rear thruster conduit pipe
    for zc in (-0.30, 0.28, 0.56, 0.94, 1.18):
        add_bm_cyl(b_brz, 0.050, 0.050, 0.045, segs=12, loc=(0, 0, zc), bevel=0.005)
    add_bm_cyl(b_glw, 0.015, 0.015, 0.92, segs=8, loc=(0, 0.055, 0.84), bevel=0.002)

    # Massive angled Horizon industrial warhammer head centered at Z = 1.44
    hz = 1.44
    add_bm_box(b_gun, 0.54, 0.34, 0.34, loc=(0, 0, hz), bevel=0.024)
    # Chamfered crown cap + spike finial
    add_bm_box(b_cer, 0.30, 0.28, 0.09, loc=(0, 0, hz + 0.20), bevel=0.014)
    add_bm_cyl(b_steel := b_stl, 0.08, 0.018, 0.14, segs=8, loc=(0, 0, hz + 0.30), bevel=0.003)
    # Glowing furnace vent bars top & bottom
    for s in (-1, 1):
        add_bm_box(b_glw, 0.38, 0.30, 0.026, loc=(0, 0, hz + s * 0.175), bevel=0.003)

    # Heavy left & right white-ceramic armored anvil jaws + steel strike rams
    for s in (-1, 1):
        add_bm_box(b_cer, 0.18, 0.38, 0.38, loc=(s * 0.34, 0, hz), bevel=0.022)
        add_bm_box(b_stl, 0.075, 0.34, 0.34, loc=(s * 0.455, 0, hz), bevel=0.014)
        add_bm_box(b_brz, 0.04, 0.40, 0.40, loc=(s * 0.24, 0, hz), bevel=0.006)
        # Dual twin-ribbed hydraulic rams
        for yo in (-0.11, 0.11):
            add_bm_cyl(b_gun, 0.036, 0.036, 0.20, segs=10, loc=(s * 0.34, yo, hz - 0.19), rot=(0, math.radians(s * 22), 0))
        # Pressurized Blaze fuel canisters mounted on BOTH front & back sides (Horizon signature!)
        for yd in (-1, 1):
            cy = yd * 0.21
            add_bm_cyl(b_brz, 0.078, 0.078, 0.045, segs=14, loc=(s * 0.22, cy, hz), rot=(0, math.radians(90), 0), bevel=0.004)
            add_bm_cyl(b_glw, 0.068, 0.068, 0.16, segs=14, loc=(s * 0.31, cy, hz), rot=(0, math.radians(90), 0), bevel=0.004)
            add_bm_cyl(b_gun, 0.082, 0.082, 0.032, segs=14, loc=(s * 0.31, cy, hz), rot=(0, math.radians(90), 0), bevel=0.003)
            add_bm_cyl(b_gun, 0.076, 0.056, 0.048, segs=14, loc=(s * 0.41, cy, hz), rot=(0, math.radians(90), 0), bevel=0.004)

    # Diagonal ceramic armor braces tying shaft collar into hammer cheeks
    for s in (-1, 1):
        add_bm_box(b_cer, 0.065, 0.14, 0.30, loc=(s * 0.15, 0, hz - 0.22), rot=(0, math.radians(s * 38), 0), bevel=0.008)

    objs = [
        finish_group_obj("Forgebreaker_Gunmetal", b_gun, P["gunmetal"], False),
        finish_group_obj("Forgebreaker_Ceramic",  b_cer, P["ceramic"],  False),
        finish_group_obj("Forgebreaker_Bronze",   b_brz, P["bronze"],   False),
        finish_group_obj("Forgebreaker_Leather",  b_lth, P["leather"],  True),
        finish_group_obj("Forgebreaker_Steel",    b_stl, P["steel"],    False),
        finish_group_obj("Forgebreaker_Glow",     b_glw, P["glow_blaze"], False),
    ]
    return [o for o in objs if o]


# =============================================================================
# 3. TEMPEST LANCE (Horizon Stormbird Halberd — Arc Cyan)
#    Total height ~2.38m (~8.5 studs)
# =============================================================================
def build_tempest_lance(P):
    b_gun = bmesh.new()
    b_cer = bmesh.new()
    b_cop = bmesh.new()
    b_lth = bmesh.new()
    b_stl = bmesh.new()
    b_glw = bmesh.new()

    # Long sleek carbon-graphite pole (grip center Z = 0.0, butt Z = -0.68, tip Z = +1.98)
    add_bm_cyl(b_stl, 0.012, 0.036, 0.14, segs=8, loc=(0, 0, -0.66))
    add_bm_cyl(b_gun, 0.025, 0.027, 2.28, segs=12, loc=(0, 0, 0.54), bevel=0.002)
    add_bm_cord_wrap(b_lth, 0.033, -0.22, 0.22, count=9, segs=12)
    add_bm_cord_wrap(b_lth, 0.033, 0.55, 0.79, count=5, segs=12)
    for zc in (-0.54, -0.26, 0.26, 0.52, 0.84):
        add_bm_cyl(b_cop, 0.038, 0.038, 0.036, segs=12, loc=(0, 0, zc), bevel=0.004)

    # Stormbird copper + cyan arc capacitor coil housing below head (Z = 0.94..1.28)
    for i in range(4):
        zc = 0.94 + i * 0.095
        r = 0.072 - i * 0.004
        add_bm_cyl(b_cop, r, r, 0.034, segs=16, loc=(0, 0, zc), bevel=0.004)
        if i < 3:
            add_bm_cyl(b_glw, r * 0.86, r * 0.86, 0.042, segs=16, loc=(0, 0, zc + 0.047), bevel=0.002)
    # 3 slim vertical ceramic insulator fins around coil
    for k in range(3):
        a = k * (math.pi * 2 / 3)
        add_bm_box(b_cer, 0.022, 0.046, 0.36, loc=(math.cos(a) * 0.072, math.sin(a) * 0.072, 1.09), rot=(0, 0, a + math.pi / 2), bevel=0.004)

    # Head core collar block (Z = 1.44)
    hz = 1.46
    add_bm_box(b_gun, 0.14, 0.088, 0.32, loc=(0, 0, hz), bevel=0.010)
    add_bm_cyl(b_glw, 0.048, 0.048, 0.104, segs=12, loc=(0, 0, hz), rot=(math.radians(90), 0, 0), bevel=0.003)

    # Sweeping crescent Stormbird axe wing (+X side) + flush lofted plasma edge
    axe_secs = [
        (hz - 0.34, 0.22, 0.06, 0.016, 0.0),
        (hz - 0.18, 0.42, 0.06, 0.020, 0.0),
        (hz + 0.02, 0.48, 0.06, 0.022, 0.0),
        (hz + 0.22, 0.38, 0.06, 0.018, 0.0),
        (hz + 0.36, 0.18, 0.06, 0.012, 0.0),
    ]
    add_bm_loft_blade(b_stl, axe_secs)
    # Ceramic chevron armor cheek mounted flush over axe root
    add_bm_box(b_cer, 0.24, 0.068, 0.22, loc=(0.18, 0, hz), rot=(0, math.radians(-8), 0), bevel=0.008)
    add_bm_box(b_cop, 0.18, 0.074, 0.024, loc=(0.16, 0, hz + 0.08), rot=(0, math.radians(-18), 0), bevel=0.003)
    add_bm_box(b_cop, 0.18, 0.074, 0.024, loc=(0.16, 0, hz - 0.08), rot=(0, math.radians(18), 0), bevel=0.003)
    # Exact segment-by-segment plasma razor edge welded flush onto +X axe_secs contour (0.000 gap!)
    for i in range(len(axe_secs) - 1):
        z0, x0, _, _, _ = axe_secs[i]
        z1, x1, _, _, _ = axe_secs[i + 1]
        dx, dz = x1 - x0, z1 - z0
        seg_l = math.sqrt(dx * dx + dz * dz)
        ang = math.atan2(dx, dz)
        add_bm_box(b_glw, 0.022, 0.026, seg_l * 1.06, loc=((x0 + x1) * 0.5, 0, (z0 + z1) * 0.5), rot=(0, ang, 0), bevel=0.003)

    # Aggressive mechanical rear shock beak (-X side) with flush spine glow
    add_bm_box(b_gun, 0.22, 0.056, 0.10, loc=(-0.15, 0, hz + 0.03), rot=(0, math.radians(12), 0), bevel=0.006)
    add_bm_box(b_stl, 0.22, 0.036, 0.052, loc=(-0.29, 0, hz - 0.00), rot=(0, math.radians(18), 0), bevel=0.004)
    add_bm_box(b_glw, 0.18, 0.042, 0.018, loc=(-0.25, 0, hz + 0.025), rot=(0, math.radians(16), 0), bevel=0.002)

    # Long razor spearhead soaring to Z = 2.12
    spear_secs = [
        (hz + 0.14, 0.088, 0.088, 0.024, 0.0),
        (hz + 0.30, 0.105, 0.105, 0.022, 0.0),
        (hz + 0.56, 0.056, 0.056, 0.014, 0.0),
        (hz + 0.72, 0.012, 0.012, 0.004, 0.0),
    ]
    add_bm_loft_blade(b_stl, spear_secs)
    add_bm_box(b_glw, 0.024, 0.052, 0.44, loc=(0, 0, hz + 0.40), bevel=0.003)

    objs = [
        finish_group_obj("TempestLance_Gunmetal", b_gun, P["gunmetal"], False),
        finish_group_obj("TempestLance_Ceramic",  b_cer, P["ceramic"],  False),
        finish_group_obj("TempestLance_Copper",   b_cop, P["copper"],   False),
        finish_group_obj("TempestLance_Leather",  b_lth, P["leather"],  True),
        finish_group_obj("TempestLance_Steel",    b_stl, P["steel"],    False),
        finish_group_obj("TempestLance_Glow",     b_glw, P["glow_cyan"], False),
    ]
    return [o for o in objs if o]


# =============================================================================
# 4. OVERRIDE TWINS (Horizon Machine Override Curved Katana — Astral Violet)
#    Total height ~1.36m (~4.85 studs) — dual wielded cleanly on R & L hands
# =============================================================================
def build_override_katana(P):
    b_gun = bmesh.new()
    b_cer = bmesh.new()
    b_obs = bmesh.new()
    b_lth = bmesh.new()
    b_stl = bmesh.new()
    b_glw = bmesh.new()

    # Sleek diamond-section tsuka handle + override ring pommel
    add_bm_cyl(b_gun, 0.026, 0.022, 0.05, segs=8, loc=(0, 0, -0.19))
    add_bm_cyl(b_glw, 0.018, 0.018, 0.054, segs=8, loc=(0, 0, -0.22), rot=(math.radians(90), 0, 0), bevel=0.002)
    add_bm_box(b_obs, 0.044, 0.032, 0.36, loc=(0, 0, -0.01), bevel=0.005)
    add_bm_cord_wrap(b_lth, 0.028, -0.16, 0.14, count=8, segs=10)

    # Angular octagonal mechanical tsuba guard with glowing override halo ring
    add_bm_cyl(b_obs, 0.088, 0.088, 0.026, segs=8, loc=(0, 0, 0.185), bevel=0.004)
    add_bm_cyl(b_glw, 0.064, 0.064, 0.030, segs=8, loc=(0, 0, 0.185), bevel=0.002)
    add_bm_box(b_cer, 0.066, 0.048, 0.062, loc=(0, 0, 0.228), bevel=0.006)

    # Gently curved single-edge katana blade (slight -X spine curve, sharp +X plasma edge)
    pts = [
        (0.24, 0.000, 0.048),
        (0.42, 0.006, 0.046),
        (0.62, 0.020, 0.043),
        (0.84, 0.046, 0.039),
        (1.04, 0.080, 0.031),
        (1.18, 0.114, 0.010),
    ]
    # Build curved obsidian spine + steel cutting edge + continuous violet plasma bevel
    def loft_curve(bm, x_shift, half_w, thick_y, z_scale=1.0):
        rings = []
        for z, cx, w in pts:
            hw = w * half_w
            x_c = cx + x_shift * w
            rings.append([
                bm.verts.new((x_c + hw, 0.0, z * z_scale)),
                bm.verts.new((x_c + hw * 0.2, thick_y, z * z_scale)),
                bm.verts.new((x_c - hw * 0.9, thick_y * 0.85, z * z_scale)),
                bm.verts.new((x_c - hw, 0.0, z * z_scale)),
                bm.verts.new((x_c - hw * 0.9, -thick_y * 0.85, z * z_scale)),
                bm.verts.new((x_c + hw * 0.2, -thick_y, z * z_scale)),
            ])
        for i in range(len(rings) - 1):
            a, b = rings[i], rings[i + 1]
            for j in range(6):
                nj = (j + 1) % 6
                bm.faces.new((a[j], a[nj], b[nj], b[j]))
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])

    loft_curve(b_obs, -0.32, 0.58, 0.016)
    loft_curve(b_stl,  0.34, 0.62, 0.009)
    # Segmented ceramic spine armor plates along the back curve
    for i in range(len(pts) - 2):
        z0, c0, _ = pts[i]
        z1, c1, _ = pts[i + 1]
        tilt = math.atan2(c1 - c0, z1 - z0)
        add_bm_box(b_cer, 0.022, 0.036, (z1 - z0) * 0.72, loc=((c0 + c1) * 0.5 - 0.022, 0, (z0 + z1) * 0.5), rot=(0, tilt, 0), bevel=0.004)
    # Continuous glowing Override plasma edge along sharp front edge
    for i in range(len(pts) - 1):
        z0, c0, w0 = pts[i]
        z1, c1, w1 = pts[i + 1]
        x0, x1 = c0 + w0 * 0.85, c1 + w1 * 0.85
        dx, dz = x1 - x0, z1 - z0
        seg_l = math.sqrt(dx * dx + dz * dz)
        ang = math.atan2(dx, dz)
        add_bm_box(b_glw, 0.012, 0.014, seg_l * 1.04, loc=((x0 + x1) * 0.5, 0, (z0 + z1) * 0.5), rot=(0, ang, 0), bevel=0.002)

    objs = [
        finish_group_obj("OverrideKatana_Gunmetal", b_gun, P["gunmetal"], False),
        finish_group_obj("OverrideKatana_Ceramic",  b_cer, P["ceramic"],  False),
        finish_group_obj("OverrideKatana_Obsidian", b_obs, P["obsidian"], False),
        finish_group_obj("OverrideKatana_Leather",  b_lth, P["leather"],  True),
        finish_group_obj("OverrideKatana_Steel",    b_stl, P["steel"],    False),
        finish_group_obj("OverrideKatana_Glow",     b_glw, P["glow_violet"], False),
    ]
    return [o for o in objs if o]


def render_weapons_preview(groups):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 1440
    scene.render.resolution_y = 780
    world = bpy.data.worlds.new("WWorld")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.09, 0.11, 0.15, 1.0)
    bg.inputs["Strength"].default_value = 0.75
    scene.world = world

    xs = [-1.45, -0.45, 0.58, 1.48]
    for grp, x in zip(groups, xs):
        for o in grp:
            o.location = (x, 0.0, 0.0)

    bpy.ops.object.light_add(type="SUN", location=(5, -5, 8))
    sun = bpy.context.active_object
    sun.data.energy = 3.0
    sun.rotation_euler = (math.radians(52), math.radians(10), math.radians(30))
    bpy.ops.object.light_add(type="AREA", location=(-3, -4, 3))
    fill = bpy.context.active_object
    fill.data.energy = 120.0
    fill.data.color = (0.75, 0.85, 1.0)
    fill.rotation_euler = (math.radians(65), 0, math.radians(-30))

    cam_d = bpy.data.cameras.new("WCam")
    cam_d.lens = 38
    cam = bpy.data.objects.new("WCam", cam_d)
    scene.collection.objects.link(cam)
    cam.location = Vector((0.0, -4.6, 0.85))
    direction = Vector((0.0, 0.0, 0.72)) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam

    out = os.path.join(OUT_DIR, "preview_weapons_hzd.png")
    scene.render.filepath = out
    bpy.ops.render.render(write_still=True)
    print(f"RENDERED {out}")


def main():
    clear_scene()
    P = mat_palette()
    w1 = build_solaris_blade(P)
    export_glb(w1, "hzd_solaris_blade.glb")
    w2 = build_forgebreaker(P)
    export_glb(w2, "hzd_forgebreaker.glb")
    w3 = build_tempest_lance(P)
    export_glb(w3, "hzd_tempest_lance.glb")
    w4 = build_override_katana(P)
    export_glb(w4, "hzd_override_katana.glb")
    render_weapons_preview([w1, w2, w3, w4])


if __name__ == "__main__":
    main()
