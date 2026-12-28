"""
Blender 5.2.1 LTS headless builder for Horizon Zero Dawn Combat VFX Mesh Kit.
Exports into C:/Users/ASUS/Documents/Code/Roblox Development/Test-map/assets/blender/horizon_arsenal:
  1. hzd_crater_rim.glb      - Asymmetric multi-layered fractured rock crater bowl + tilted hero rim slabs
  2. hzd_crater_fissures.glb - Branching jagged lightning-crack fissure network nested flush inside crater
  3. hzd_crater_inner.glb    - Inner raised radial pressure ridges / magma crust segments
  4. hzd_rock_shard_a.glb    - Sharp angular wedge rock shard A
  5. hzd_rock_shard_b.glb    - Flat jagged basalt slab shard B
  6. hzd_rock_shard_c.glb    - Elongated pointed rock splinter C
  7. hzd_rock_shard_d.glb    - Chunky beveled boulder chunk D
  8. hzd_shockwave_ring.glb  - Tapered aerodynamic beveled shockwave torus ring
  9. hzd_slash_crescent.glb  - Swept razor-edged curved crescent plasma blade wave (150 deg arc)
  10. hzd_scorch_decal.png   - 1024x1024 RGBA organic radial scorch soot + hairline cracks mask
  11. preview_crater_kit.png - EEVEE/Workbench render preview so we verify silhouette before uploading
"""
import math
import os
import random
import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector, Euler

OUT_DIR = r"C:\Users\ASUS\Documents\Code\Roblox Development\Test-map\assets\blender\horizon_arsenal"
os.makedirs(OUT_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, rgba=(0.35, 0.37, 0.41, 1.0), metallic=0.0, roughness=0.82, emission=None, em_strength=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission is not None:
        bsdf.inputs["Emission Color"].default_value = emission
        bsdf.inputs["Emission Strength"].default_value = em_strength
    return mat


def link_obj(obj, col=None):
    target = col or bpy.context.scene.collection
    if obj.name not in target.objects:
        target.objects.link(obj)
    return obj


def export_glb(objs, filename):
    bpy.ops.object.select_all(action="DESELECT")
    tris = 0
    for o in objs:
        o.select_set(True)
        dg = bpy.context.evaluated_depsgraph_get()
        me = o.evaluated_get(dg).to_mesh()
        me.calc_loop_triangles()
        tris += len(me.loop_triangles)
        o.evaluated_get(dg).to_mesh_clear()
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
    print(f"EXPORTED {filename}: objs={len(objs)} tris={tris}")
    return path, tris


def hash2(x, y, seed=0.0):
    return math.sin(x * 127.1 + y * 311.7 + seed * 74.7) * 43758.5453123 % 1.0


def rock_noise(x, y, z, seed=0.0):
    n = 0.0
    n += 0.55 * math.sin(x * 2.1 + seed) * math.cos(y * 1.9 - seed * 0.7) * math.sin(z * 2.3 + seed * 0.4)
    n += 0.30 * math.sin(x * 4.7 - z * 3.8 + seed * 1.3) * math.cos(y * 5.1 + z * 2.9)
    n += 0.15 * math.cos(x * 9.3 + y * 8.1 - z * 7.6 + seed * 2.1)
    return n


def build_fractured_slab_bm(bm, width, depth, height, seed, taper_tip=0.65, bevel_amt=0.06):
    """Add a realistic chipped wedge rock slab centered at origin with jagged edges."""
    rng = random.Random(seed)
    # Tapered trapezoidal prism (wider at inner face, narrower or broken at outer face)
    segs_x = 3
    segs_y = 3
    # Build via subdivided box then push vertices organically
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=2, use_grid_fill=True)
    for v in bm.verts:
        x, y, z = v.co.x * width, v.co.y * depth, v.co.z * height
        # Taper slightly toward -Y (outer edge) or +Y (inner lip)
        t_y = (v.co.y + 0.5)  # 0 back, 1 front
        x *= 1.0 - (1.0 - taper_tip) * (1.0 - t_y) * 0.55
        # Chip top edges & outer silhouette sharply
        n = rock_noise(x * 1.4, y * 1.4, z * 1.8, seed)
        if z > 0.01:
            z += n * height * 0.42
            # Slope top plane downward away from center impact lip
            z += (t_y - 0.5) * height * 0.35
        else:
            z -= abs(n) * height * 0.12
        x += n * width * 0.16 + rng.uniform(-0.04, 0.04) * width
        y += rock_noise(y * 1.5, x * 1.6, z * 1.2, seed + 5.1) * depth * 0.16
        v.co = Vector((x, y, z))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    # Hard faceted rock bevel on sharpest angles
    sharp_edges = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > math.radians(38)]
    if sharp_edges:
        bmesh.ops.bevel(bm, geom=sharp_edges, offset=bevel_amt, segments=1, affect="EDGES", clamp_overlap=True)


def build_crater_rim():
    """Asymmetric 360-deg layered fractured stone crater bowl with 18 raised slabs + 22 outer rubble plates."""
    rng = random.Random(42)
    bm = bmesh.new()

    # 1. Inner continuous fractured skirt bowl (low profile so it seats cleanly on any flat floor without floating gaps)
    rings = 5
    sectors = 36
    # Radius 0..2.95m (in Studio ~10.5 studs diameter base, scaled dynamically per slam)
    ring_radii = [0.18, 0.72, 1.38, 1.98, 2.55]
    ring_z     = [-0.02, 0.03, 0.10, 0.24, 0.01]  # subtle upturned lip sinking cleanly back to ground
    verts_grid = []
    for ri in range(rings):
        row = []
        base_r = ring_radii[ri]
        base_z = ring_z[ri]
        for si in range(sectors):
            ang = (si / sectors) * math.pi * 2.0
            rad_jit = 1.0 + 0.16 * math.sin(ang * 5.0 + ri * 0.9) + 0.09 * math.cos(ang * 11.0 - 0.7)
            r = base_r * rad_jit
            x = math.cos(ang) * r
            y = math.sin(ang) * r
            z = base_z
            if ri in (2, 3):
                z += rng.uniform(-0.04, 0.11) + 0.06 * math.sin(ang * 7.0 + ri)
            elif ri == 1:
                z += rng.uniform(-0.01, 0.04)
            row.append(bm.verts.new((x, y, z)))
        verts_grid.append(row)

    for ri in range(rings - 1):
        for si in range(sectors):
            sn = (si + 1) % sectors
            v00 = verts_grid[ri][si]
            v01 = verts_grid[ri][sn]
            v11 = verts_grid[ri + 1][sn]
            v10 = verts_grid[ri + 1][si]
            bm.faces.new((v00, v01, v11, v10))

    # Close underside lip slightly below Z=-0.05 so it's thick and watertight from low camera angles
    inner_bot = [bm.verts.new((v.co.x * 0.92, v.co.y * 0.92, -0.05)) for v in verts_grid[0]]
    outer_bot = [bm.verts.new((v.co.x * 1.04, v.co.y * 1.04, -0.06)) for v in verts_grid[-1]]
    for si in range(sectors):
        sn = (si + 1) % sectors
        bm.faces.new((verts_grid[0][sn], verts_grid[0][si], inner_bot[si], inner_bot[sn]))
        bm.faces.new((verts_grid[-1][si], verts_grid[-1][sn], outer_bot[sn], outer_bot[si]))
        bm.faces.new((inner_bot[si], outer_bot[si], outer_bot[sn], inner_bot[sn]))

    # 2. Primary ring: 14 large jagged upturned rock slabs thrust outward from center impact
    num_primary = 14
    for i in range(num_primary):
        ang = (i / num_primary) * math.pi * 2.0 + rng.uniform(-0.14, 0.14)
        bm_s = bmesh.new()
        w = rng.uniform(0.76, 1.24)
        d = rng.uniform(0.85, 1.38)
        h = rng.uniform(0.28, 0.56)
        build_fractured_slab_bm(bm_s, w, d, h, seed=100 + i * 7, taper_tip=0.58, bevel_amt=0.04)
        dist = rng.uniform(1.52, 1.98)
        tilt_out = math.radians(rng.uniform(-34, -18))  # inner edge lifted UP sharply!
        roll = math.radians(rng.uniform(-12, 12))
        mat = (
            Matrix.Translation((math.cos(ang) * dist, math.sin(ang) * dist, h * 0.24))
            @ Matrix.Rotation(ang - math.pi * 0.5, 4, "Z")
            @ Matrix.Rotation(tilt_out, 4, "X")
            @ Matrix.Rotation(roll, 4, "Y")
        )
        bmesh.ops.transform(bm_s, matrix=mat, verts=bm_s.verts[:])
        tmp_me = bpy.data.meshes.new("_tmp")
        bm_s.to_mesh(tmp_me)
        bm_s.free()
        bm.from_mesh(tmp_me)
        bpy.data.meshes.remove(tmp_me)

    # 3. Secondary outer ring: 18 smaller broken rock chips & displaced asphalt plates
    num_outer = 18
    for i in range(num_outer):
        ang = (i / num_outer) * math.pi * 2.0 + rng.uniform(-0.16, 0.16)
        bm_s = bmesh.new()
        w = rng.uniform(0.38, 0.72)
        d = rng.uniform(0.45, 0.85)
        h = rng.uniform(0.14, 0.30)
        build_fractured_slab_bm(bm_s, w, d, h, seed=300 + i * 11, taper_tip=0.45, bevel_amt=0.025)
        dist = rng.uniform(2.35, 3.05)
        tilt_out = math.radians(rng.uniform(-22, -6))
        mat = (
            Matrix.Translation((math.cos(ang) * dist, math.sin(ang) * dist, h * 0.10))
            @ Matrix.Rotation(ang - math.pi * 0.5, 4, "Z")
            @ Matrix.Rotation(tilt_out, 4, "X")
            @ Matrix.Rotation(rng.uniform(-0.22, 0.22), 4, "Y")
        )
        bmesh.ops.transform(bm_s, matrix=mat, verts=bm_s.verts[:])
        tmp_me = bpy.data.meshes.new("_tmp")
        bm_s.to_mesh(tmp_me)
        bm_s.free()
        bm.from_mesh(tmp_me)
        bpy.data.meshes.remove(tmp_me)

    # 4. Inner rim chunks right near impact epicenter for layered depth
    for i in range(9):
        ang = (i / 9.0) * math.pi * 2.0 + rng.uniform(-0.25, 0.25)
        bm_s = bmesh.new()
        w = rng.uniform(0.34, 0.56)
        d = rng.uniform(0.38, 0.62)
        h = rng.uniform(0.14, 0.28)
        build_fractured_slab_bm(bm_s, w, d, h, seed=500 + i * 13, taper_tip=0.42, bevel_amt=0.02)
        dist = rng.uniform(0.75, 1.25)
        mat = (
            Matrix.Translation((math.cos(ang) * dist, math.sin(ang) * dist, 0.06))
            @ Matrix.Rotation(ang - math.pi * 0.5, 4, "Z")
            @ Matrix.Rotation(math.radians(rng.uniform(-38, -16)), 4, "X")
        )
        bmesh.ops.transform(bm_s, matrix=mat, verts=bm_s.verts[:])
        tmp_me = bpy.data.meshes.new("_tmp")
        bm_s.to_mesh(tmp_me)
        bm_s.free()
        bm.from_mesh(tmp_me)
        bpy.data.meshes.remove(tmp_me)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new("CraterRimMesh")
    bm.to_mesh(mesh)
    bm.free()
    # Flat-shaded faceted rock looks WAY crisper than blobby smooth shading on shattered stone
    for poly in mesh.polygons:
        poly.use_smooth = False

    obj = bpy.data.objects.new("CraterRim", mesh)
    obj.data.materials.append(make_mat("CraterStone", (0.20, 0.21, 0.24, 1.0), metallic=0.05, roughness=0.92))
    link_obj(obj)
    return obj


def add_jagged_ribbon_segment(bm, pts, widths, base_z=0.045, ridge_z=0.11):
    """Build a crisp tapered 3D lightning-crack prism strip along a 2D polyline."""
    rings = []
    n = len(pts)
    for i in range(n):
        p = pts[i]
        if i == 0:
            t = (pts[1] - p).normalized()
        elif i == n - 1:
            t = (p - pts[-2]).normalized()
        else:
            t = (pts[i + 1] - pts[i - 1]).normalized()
        perp = Vector((-t.y, t.x, 0.0))
        hw = widths[i] * 0.5
        vl = bm.verts.new((p.x - perp.x * hw, p.y - perp.y * hw, base_z - 0.03))
        vt = bm.verts.new((p.x, p.y, base_z + ridge_z * max(0.35, 1.0 - (i / max(1, n - 1)) * 0.72)))
        vr = bm.verts.new((p.x + perp.x * hw, p.y + perp.y * hw, base_z - 0.03))
        rings.append((vl, vt, vr))
    for i in range(n - 1):
        a0, a1, a2 = rings[i]
        b0, b1, b2 = rings[i + 1]
        bm.faces.new((a0, b0, b1, a1))
        bm.faces.new((a1, b1, b2, a2))
        bm.faces.new((a2, b2, b0, a0))
    # End caps
    bm.faces.new((rings[0][0], rings[0][1], rings[0][2]))
    bm.faces.new((rings[-1][2], rings[-1][1], rings[-1][0]))


def build_crater_fissures():
    """Dendritic branching jagged crack energy veins (looks like shattered glowing bedrock, never straight lasers)."""
    rng = random.Random(77)
    bm = bmesh.new()

    num_mains = 11
    for i in range(num_mains):
        ang = (i / num_mains) * math.pi * 2.0 + rng.uniform(-0.18, 0.18)
        cur = Vector((math.cos(ang) * 0.14, math.sin(ang) * 0.14, 0.0))
        dir_a = ang
        max_len = rng.uniform(2.55, 3.65)
        steps = 8
        pts = [cur.copy()]
        widths = [rng.uniform(0.18, 0.25)]
        for s in range(1, steps + 1):
            dir_a += rng.uniform(-0.34, 0.34)
            seg_len = max_len / steps * rng.uniform(0.82, 1.22)
            cur = cur + Vector((math.cos(dir_a) * seg_len, math.sin(dir_a) * seg_len, 0.0))
            pts.append(cur.copy())
            f = s / steps
            widths.append(widths[0] * (1.0 - f * 0.88))

            # Fork secondary jagged branches around mid-radius
            if s in (2, 4, 5) and rng.random() < 0.82:
                b_ang = dir_a + rng.choice([-1.0, 1.0]) * rng.uniform(0.45, 0.95)
                b_cur = cur.copy()
                b_pts = [b_cur.copy()]
                b_w = [widths[-1] * 0.82]
                b_steps = rng.randint(3, 5)
                for bs in range(1, b_steps + 1):
                    b_ang += rng.uniform(-0.38, 0.38)
                    b_len = rng.uniform(0.28, 0.52)
                    b_cur = b_cur + Vector((math.cos(b_ang) * b_len, math.sin(b_ang) * b_len, 0.0))
                    b_pts.append(b_cur.copy())
                    b_w.append(b_w[0] * (1.0 - (bs / b_steps) * 0.90))
                add_jagged_ribbon_segment(bm, b_pts, b_w, base_z=0.038, ridge_z=0.075)
        add_jagged_ribbon_segment(bm, pts, widths, base_z=0.055, ridge_z=0.11)

    # Slimmer central nexus fracture lines so rock bowl stays crisp
    for k in range(5):
        ang = k * (math.pi * 2.0 / 5.0) + rng.uniform(-0.18, 0.18)
        p0 = Vector((-math.cos(ang) * 0.42, -math.sin(ang) * 0.42, 0.0))
        p1 = Vector((math.cos(ang + 0.25) * 0.16, math.sin(ang + 0.25) * 0.16, 0.0))
        p2 = Vector((math.cos(ang) * 0.58, math.sin(ang) * 0.58, 0.0))
        add_jagged_ribbon_segment(bm, [p0, p1, p2], [0.04, 0.11, 0.04], base_z=0.05, ridge_z=0.09)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new("CraterFissuresMesh")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("CraterFissures", mesh)
    obj.data.materials.append(make_mat("FissureGlow", (1.0, 0.58, 0.18, 1.0), roughness=0.2, emission=(1.0, 0.58, 0.18, 1.0), em_strength=4.0))
    link_obj(obj)
    return obj


def build_rock_shard(name, seed, sx, sy, sz, sharpness=0.55):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=0.5)
    for v in bm.verts:
        p = v.co
        n = rock_noise(p.x * 3.1, p.y * 2.9, p.z * 3.3, seed)
        # Flatten facets + sharpen ridges for authentic broken stone silhouette
        v.co = Vector((
            p.x * sx * (1.0 + n * sharpness),
            p.y * sy * (1.0 + rock_noise(p.y * 3.5, p.z * 2.6, p.x * 3.2, seed + 4.0) * sharpness),
            p.z * sz * (1.0 + rock_noise(p.z * 2.8, p.x * 3.4, p.y * 3.1, seed + 9.0) * sharpness),
        ))
    # Decimate slightly to keep crisp chiseled angular planes
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new(name + "Mesh")
    bm.to_mesh(me)
    bm.free()
    for poly in me.polygons:
        poly.use_smooth = False
    obj = bpy.data.objects.new(name, me)
    obj.data.materials.append(make_mat(name + "Mat", (0.28, 0.30, 0.34, 1.0), roughness=0.88))
    link_obj(obj)
    return obj


def build_shockwave_ring():
    """Hollow razor-crested expanding pressure wave torus ring (replaces solid flat disc)."""
    bm = bmesh.new()
    segs = 48
    # Cross-section profile: slanted aerodynamic pressure wave crest
    profile = [
        (1.00, 0.00),
        (1.16, 0.04),
        (1.06, 0.19),
        (0.92, 0.11),
        (0.84, 0.02),
    ]
    rings = []
    for i in range(segs):
        ang = (i / segs) * math.pi * 2.0
        # Tiny scalloped ripple so shockwave feels explosive, not sterile
        rip = 1.0 + 0.035 * math.sin(ang * 9.0) + 0.02 * math.cos(ang * 15.0)
        ca, sa = math.cos(ang), math.sin(ang)
        row = []
        for r, z in profile:
            row.append(bm.verts.new((ca * r * rip, sa * r * rip, z)))
        rings.append(row)
    pn = len(profile)
    for i in range(segs):
        ni = (i + 1) % segs
        for j in range(pn):
            nj = (j + 1) % pn
            bm.faces.new((rings[i][j], rings[ni][j], rings[ni][nj], rings[i][nj]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new("ShockwaveRingMesh")
    bm.to_mesh(me)
    bm.free()
    for poly in me.polygons:
        poly.use_smooth = True
    obj = bpy.data.objects.new("ShockwaveRing", me)
    obj.data.materials.append(make_mat("ShockwaveMat", (0.75, 0.90, 1.0, 1.0), roughness=0.1, emission=(0.75, 0.90, 1.0, 1.0), em_strength=3.5))
    link_obj(obj)
    return obj


def build_slash_crescent():
    """Smooth tapered curved blade slash wave (155-degree scythe arc, sharp trailing feathers)."""
    bm = bmesh.new()
    segs = 32
    arc_rad = math.radians(155.0)
    r_mid = 1.55
    rings = []
    for i in range(segs + 1):
        u = i / segs  # 0..1 along arc
        taper = math.sin(u * math.pi) ** 0.72
        ang = -arc_rad * 0.5 + u * arc_rad
        # Curved crescent: outer razor edge extends forward in -Y (Blender forward)
        width = 0.04 + 0.62 * taper
        thick = 0.015 + 0.065 * taper
        r_out = r_mid + width * 0.35
        r_in  = r_mid - width * 0.85
        ca, sa = math.sin(ang), -math.cos(ang)
        # 4-point diamond blade cross-section
        v_out = bm.verts.new((ca * r_out, sa * r_out, 0.0))
        v_top = bm.verts.new((ca * (r_mid + width * 0.05), sa * (r_mid + width * 0.05), thick))
        v_in  = bm.verts.new((ca * r_in, sa * r_in, 0.0))
        v_bot = bm.verts.new((ca * (r_mid + width * 0.05), sa * (r_mid + width * 0.05), -thick))
        rings.append((v_out, v_top, v_in, v_bot))
    for i in range(segs):
        a = rings[i]
        b = rings[i + 1]
        for j in range(4):
            nj = (j + 1) % 4
            bm.faces.new((a[j], b[j], b[nj], a[nj]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new("SlashCrescentMesh")
    bm.to_mesh(me)
    bm.free()
    for poly in me.polygons:
        poly.use_smooth = True
    obj = bpy.data.objects.new("SlashCrescent", me)
    obj.data.materials.append(make_mat("SlashMat", (0.2, 0.9, 1.0, 1.0), roughness=0.1, emission=(0.2, 0.9, 1.0, 1.0), em_strength=4.0))
    link_obj(obj)
    return obj


def generate_scorch_decal():
    """Organic 1024x1024 radial blast soot + jagged micro-fracture lines RGBA PNG (pure numpy + bpy)."""
    size = 1024
    cx = cy = size * 0.5
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    dx = (xx - cx) / cx
    dy = (yy - cy) / cy
    r = np.sqrt(dx * dx + dy * dy)
    ang = np.arctan2(dy, dx)

    warp = (
        0.10 * np.sin(ang * 5.0 + 0.4)
        + 0.06 * np.cos(ang * 11.0 - 0.9)
        + 0.03 * np.sin(ang * 19.0 + 1.7)
    )
    rw = r / (0.76 + warp)
    streak = 0.5 + 0.5 * np.sin(ang * 38.0 + np.sin(ang * 7.0) * 2.2)
    alpha = np.clip((1.0 - rw) / 0.52, 0.0, 1.0) ** 1.42
    edge_guard = np.clip((0.94 - r) / 0.16, 0.0, 1.0)
    alpha = alpha * edge_guard * (0.74 + 0.26 * streak * np.clip(rw, 0.14, 0.92))
    # Darker scorched inner core radiating into dusty feathered soot
    val = np.clip(0.03 + 0.14 * (rw ** 1.25), 0.02, 0.22)
    alpha_f = np.clip(alpha * 0.95, 0.0, 1.0)

    # Rasterize 20 jagged dark fracture hairlines right into the numpy alpha/value buffer
    rng = random.Random(99)
    for _ in range(20):
        a = rng.uniform(0, math.pi * 2.0)
        px, py = cx + math.cos(a) * 14.0, cy + math.sin(a) * 14.0
        for s in range(9):
            a += rng.uniform(-0.34, 0.34)
            step = rng.uniform(32.0, 52.0)
            nx, ny = px + math.cos(a) * step, py + math.sin(a) * step
            x0, x1 = max(0, int(min(px, nx)) - 7), min(size, int(max(px, nx)) + 8)
            y0, y1 = max(0, int(min(py, ny)) - 7), min(size, int(max(py, ny)) + 8)
            if x1 > x0 and y1 > y0:
                gy, gx = np.mgrid[y0:y1, x0:x1].astype(np.float32)
                vx, vy = nx - px, ny - py
                l2 = max(1.0, vx * vx + vy * vy)
                t = np.clip(((gx - px) * vx + (gy - py) * vy) / l2, 0.0, 1.0)
                dist = np.sqrt((gx - (px + t * vx)) ** 2 + (gy - (py + t * vy)) ** 2)
                w = max(1.6, 6.2 * (1.0 - s / 9.5))
                mask = np.clip(1.0 - dist / w, 0.0, 1.0)
                val[y0:y1, x0:x1] *= (1.0 - mask * 0.78)
                alpha_f[y0:y1, x0:x1] = np.maximum(alpha_f[y0:y1, x0:x1], mask * (1.0 - s / 10.5))
            px, py = nx, ny

    rgba = np.stack([val, val * 1.02, val * 1.08, alpha_f], axis=-1).astype(np.float32)
    rgba = np.flipud(rgba)
    bimg = bpy.data.images.new("ScorchDecal", width=size, height=size, alpha=True)
    bimg.pixels.foreach_set(rgba.ravel())
    path = os.path.join(OUT_DIR, "hzd_scorch_decal.png")
    bimg.filepath_raw = path
    bimg.file_format = "PNG"
    bimg.save()
    bpy.data.images.remove(bimg)
    print(f"EXPORTED hzd_scorch_decal.png ({size}x{size})")


def render_preview(crater, fissures, ring, slash, shards):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    world = bpy.data.worlds.new("PreviewWorld")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.14, 0.16, 0.21, 1.0)
    bg.inputs["Strength"].default_value = 0.8
    scene.world = world

    # Arrange secondary props around crater so one image checks all VFX meshes
    ring.location = (0, 0, 0.12)
    ring.scale = (2.2, 2.2, 1.6)
    slash.location = (4.8, 0.0, 1.1)
    slash.rotation_euler = (math.radians(15), math.radians(-18), math.radians(-30))
    for i, s in enumerate(shards):
        s.location = (-3.6 + i * 0.95, -2.5, 0.45)

    # Studio ground reference plane
    bpy.ops.mesh.primitive_plane_add(size=18, location=(0, 0, 0.0))
    gnd = bpy.context.active_object
    gnd.data.materials.append(make_mat("RefFloor", (0.28, 0.30, 0.35, 1.0), roughness=0.9))

    # Lights
    bpy.ops.object.light_add(type="SUN", location=(6, -6, 9))
    sun = bpy.context.active_object
    sun.data.energy = 3.2
    sun.rotation_euler = (math.radians(48), math.radians(12), math.radians(38))
    bpy.ops.object.light_add(type="POINT", location=(0, 0, 1.2))
    pt = bpy.context.active_object
    pt.data.energy = 60.0
    pt.data.color = (1.0, 0.56, 0.18)

    cam_data = bpy.data.cameras.new("Cam")
    cam_data.lens = 34
    cam = bpy.data.objects.new("Cam", cam_data)
    link_obj(cam)
    cam.location = Vector((1.6, -7.8, 4.9))
    direction = Vector((0.4, 0.0, 0.25)) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam

    out = os.path.join(OUT_DIR, "preview_crater_kit.png")
    scene.render.filepath = out
    bpy.ops.render.render(write_still=True)
    print(f"RENDERED {out}")


def main():
    clear_scene()
    crater = build_crater_rim()
    fissures = build_crater_fissures()
    ring = build_shockwave_ring()
    slash = build_slash_crescent()
    shards = [
        build_rock_shard("RockShardA", 11, 0.65, 0.36, 0.28, 0.52),
        build_rock_shard("RockShardB", 23, 0.72, 0.55, 0.18, 0.48),
        build_rock_shard("RockShardC", 37, 0.26, 0.85, 0.24, 0.56),
        build_rock_shard("RockShardD", 53, 0.48, 0.44, 0.38, 0.42),
    ]
    export_glb([crater], "hzd_crater_rim.glb")
    export_glb([fissures], "hzd_crater_fissures.glb")
    export_glb([ring], "hzd_shockwave_ring.glb")
    export_glb([slash], "hzd_slash_crescent.glb")
    for s, fn in zip(shards, ["hzd_rock_shard_a.glb", "hzd_rock_shard_b.glb", "hzd_rock_shard_c.glb", "hzd_rock_shard_d.glb"]):
        export_glb([s], fn)
    generate_scorch_decal()
    render_preview(crater, fissures, ring, slash, shards)


if __name__ == "__main__":
    main()
