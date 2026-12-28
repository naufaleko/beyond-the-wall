"""
Blender 5.2 headless generator for 7 seamless 1K (1024x1024) South Jakarta Terrain PBR sets:
  1. Grass       (tropical turf with muted olive-emerald blades & soil undertones)
  2. LeafyGrass  (dense overgrown undergrowth & fallen tropical leaf litter)
  3. Ground      (compacted laterite roadside dirt, gravel & pebble shoulder)
  4. Rock        (layered Ciliwung andesite/limestone cliff rock with moss flecks)
  5. Basalt      (Ring 3 Ground Zero charred vesicular volcanic basalt)
  6. Mud         (Ciliwung wet alluvial clay with damp glossy micro-puddles)
  7. CrackedLava (Ring 3 volcanic fissure crust with glowing magma seams)

Outputs 21 PNGs (Albedo, Normal, Roughness x 7) + EEVEE contact sheet `preview_terrain_pbr.png`.

Run:
  blender -b --factory-startup -P build_terrain_pbr.py -- [--res 1024]
"""

import argparse
import json
import math
import os

import bpy
import numpy as np
from mathutils import Vector


HERE = os.path.dirname(os.path.abspath(__file__))
TEX_DIR = os.path.join(HERE, "textures")
os.makedirs(TEX_DIR, exist_ok=True)


def parse_args():
    argv = __import__("sys").argv
    argv = argv[argv.index("--") + 1:] if "--" in argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument("--res", type=int, default=1024)
    return parser.parse_args(argv)


def periodic_noise(res: int, cells: int, seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    grid = rng.random((cells, cells)).astype(np.float32)
    coord = np.arange(res, dtype=np.float32) * (cells / res)
    base = np.floor(coord).astype(np.int32)
    frac = coord - base
    frac = frac * frac * (3.0 - 2.0 * frac)
    x0 = base % cells
    x1 = (x0 + 1) % cells
    y0 = base % cells
    y1 = (y0 + 1) % cells
    tx = frac[None, :]
    ty = frac[:, None]
    a = grid[y0[:, None], x0[None, :]]
    b = grid[y0[:, None], x1[None, :]]
    c = grid[y1[:, None], x0[None, :]]
    d = grid[y1[:, None], x1[None, :]]
    return (a * (1.0 - tx) + b * tx) * (1.0 - ty) + (c * (1.0 - tx) + d * tx) * ty


def periodic_fbm(res: int, octaves: list[tuple[int, float]], seed_base: int) -> np.ndarray:
    acc = np.zeros((res, res), dtype=np.float32)
    weight_sum = 0.0
    for idx, (cells, w) in enumerate(octaves):
        acc += periodic_noise(res, cells, seed_base + idx * 17) * w
        weight_sum += w
    return acc / max(weight_sum, 1e-6)


def periodic_voronoi_edges(res: int, cells: int, seed: int, warp_amp: float = 0.35) -> np.ndarray:
    """Compute tileable, domain-warped F2 - F1 Voronoi edge distance field."""
    rng = np.random.default_rng(seed)
    pts_x = rng.random((cells, cells)).astype(np.float32)
    pts_y = rng.random((cells, cells)).astype(np.float32)

    warp_x = (periodic_fbm(res, [(cells, 0.6), (cells * 3, 0.4)], seed + 101) - 0.5) * warp_amp
    warp_y = (periodic_fbm(res, [(cells, 0.6), (cells * 3, 0.4)], seed + 203) - 0.5) * warp_amp

    coord = np.arange(res, dtype=np.float32) * (cells / res)
    gx = (coord[None, :] + warp_x) % cells
    gy = (coord[:, None] + warp_y) % cells
    cx = np.floor(gx).astype(np.int32)
    cy = np.floor(gy).astype(np.int32)

    d1 = np.full((res, res), 1e9, dtype=np.float32)
    d2 = np.full((res, res), 1e9, dtype=np.float32)

    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            nx = (cx + dx) % cells
            ny = (cy + dy) % cells
            px = (cx + dx) + pts_x[ny, nx]
            py = (cy + dy) + pts_y[ny, nx]
            dist = np.sqrt((gx - px) ** 2 + (gy - py) ** 2)
            closer_1 = dist < d1
            d2 = np.where(closer_1, d1, np.minimum(d2, dist))
            d1 = np.where(closer_1, dist, d1)

    return np.clip(d2 - d1, 0.0, 1.0)


def normal_from_height(height: np.ndarray, strength: float) -> np.ndarray:
    dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * strength
    dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * strength
    nx = -dx
    ny = -dy
    nz = np.ones_like(height)
    length = np.sqrt(nx * nx + ny * ny + nz * nz)
    return np.stack((nx / length, ny / length, nz / length), axis=-1) * 0.5 + 0.5


def linear_to_srgb(linear: np.ndarray) -> np.ndarray:
    linear = np.clip(linear, 0.0, 1.0)
    return np.where(linear <= 0.0031308, linear * 12.92, 1.055 * np.power(linear, 1.0 / 2.4) - 0.055)


def build_material_maps(kind: str, res: int) -> dict[str, np.ndarray]:
    if kind == "Grass":
        broad = periodic_fbm(res, [(4, 0.5), (12, 0.35), (32, 0.15)], 101)
        blades = periodic_fbm(res, [(96, 0.55), (256, 0.45)], 141)
        height = broad * 0.45 + blades * 0.55
        soil = np.clip((0.36 - broad) * 2.2, 0.0, 0.45)
        r = (0.11 + blades * 0.08 + broad * 0.04) * (1.0 - soil) + 0.18 * soil
        g = (0.21 + blades * 0.11 + broad * 0.07) * (1.0 - soil) + 0.14 * soil
        b = (0.06 + blades * 0.03 + broad * 0.02) * (1.0 - soil) + 0.08 * soil
        albedo = np.stack((r, g, b), axis=-1)
        rough = 0.80 + (1.0 - blades) * 0.14
        normal = normal_from_height(height, 6.0)

    elif kind == "LeafyGrass":
        broad = periodic_fbm(res, [(5, 0.5), (16, 0.35), (48, 0.15)], 201)
        leaves = periodic_fbm(res, [(64, 0.5), (192, 0.5)], 241)
        litter = np.clip((leaves - 0.62) * 3.0, 0.0, 0.65)
        height = broad * 0.40 + leaves * 0.60
        r = (0.08 + leaves * 0.06) * (1.0 - litter) + 0.20 * litter
        g = (0.17 + broad * 0.09 + leaves * 0.06) * (1.0 - litter) + 0.15 * litter
        b = (0.04 + leaves * 0.03) * (1.0 - litter) + 0.07 * litter
        albedo = np.stack((r, g, b), axis=-1)
        rough = 0.76 + broad * 0.16
        normal = normal_from_height(height, 7.5)

    elif kind == "Ground":
        broad = periodic_fbm(res, [(6, 0.5), (20, 0.3), (64, 0.2)], 301)
        gravel = periodic_fbm(res, [(128, 0.5), (320, 0.5)], 341)
        pebbles = np.clip((gravel - 0.66) * 3.5, 0.0, 1.0)
        height = broad * 0.50 + gravel * 0.35 + pebbles * 0.15
        base = 0.18 + broad * 0.09 + gravel * 0.05
        r = base * 1.18 + pebbles * 0.07
        g = base * 0.96 + pebbles * 0.06
        b = base * 0.74 + pebbles * 0.05
        albedo = np.stack((r, g, b), axis=-1)
        rough = 0.84 + (1.0 - pebbles) * 0.10
        normal = normal_from_height(height, 8.5)

    elif kind == "Rock":
        strata = periodic_fbm(res, [(3, 0.45), (9, 0.35), (27, 0.2)], 401)
        cracks = periodic_voronoi_edges(res, 4, 421, warp_amp=0.55)
        crack_mask = np.clip(1.0 - cracks * 11.0, 0.0, 1.0) * 0.55
        fine = periodic_fbm(res, [(64, 0.5), (192, 0.5)], 441)
        height = strata * 0.55 + fine * 0.30 + (1.0 - crack_mask) * 0.15
        moss = np.clip((strata - 0.60) * 1.8, 0.0, 0.35)
        val = (0.19 + strata * 0.09 + fine * 0.06) * (1.0 - crack_mask * 0.45)
        r = val * 1.02 * (1.0 - moss) + 0.09 * moss
        g = val * 1.00 * (1.0 - moss) + 0.15 * moss
        b = val * 0.95 * (1.0 - moss) + 0.07 * moss
        albedo = np.stack((r, g, b), axis=-1)
        rough = 0.78 + crack_mask * 0.14 + fine * 0.05
        normal = normal_from_height(height, 10.0)

    elif kind == "Basalt":
        broad = periodic_fbm(res, [(4, 0.5), (12, 0.35), (36, 0.15)], 501)
        pores = periodic_fbm(res, [(96, 0.5), (256, 0.5)], 541)
        cracks = periodic_voronoi_edges(res, 4, 561, warp_amp=0.60)
        crack_mask = np.clip(1.0 - cracks * 12.0, 0.0, 1.0) * 0.55
        height = broad * 0.50 + pores * 0.35 + (1.0 - crack_mask) * 0.15
        val = (0.070 + broad * 0.040 + pores * 0.025) * (1.0 - crack_mask * 0.45)
        albedo = np.stack((val * 1.04, val * 0.98, val * 0.95), axis=-1)
        rough = 0.84 + pores * 0.12
        normal = normal_from_height(height, 10.5)

    elif kind == "Mud":
        broad = periodic_fbm(res, [(4, 0.45), (12, 0.35), (36, 0.20)], 601)
        fine = periodic_fbm(res, [(80, 0.5), (224, 0.5)], 641)
        puddle = np.clip((0.44 - broad) * 1.6, 0.0, 0.55)
        height = broad * 0.55 + fine * 0.45 * (1.0 - puddle * 0.70)
        val = 0.095 + broad * 0.035 + fine * 0.025
        r = val * 1.24 * (1.0 - puddle * 0.18)
        g = val * 0.98 * (1.0 - puddle * 0.18)
        b = val * 0.72 * (1.0 - puddle * 0.18)
        albedo = np.stack((r, g, b), axis=-1)
        rough = 0.72 * (1.0 - puddle) + 0.24 * puddle
        normal = normal_from_height(height, 6.5)

    elif kind == "CrackedLava":
        crust = periodic_fbm(res, [(4, 0.5), (16, 0.3), (64, 0.2)], 701)
        cracks = periodic_voronoi_edges(res, 4, 721, warp_amp=0.50)
        magma = np.clip(1.0 - cracks * 12.0, 0.0, 1.0)
        hot_core = np.clip(1.0 - cracks * 22.0, 0.0, 1.0)
        height = (1.0 - magma) * (0.45 + crust * 0.55)
        dark = 0.050 + crust * 0.035
        r = dark * (1.0 - magma) + 0.85 * magma + 0.15 * hot_core
        g = dark * (1.0 - magma) + 0.24 * magma + 0.48 * hot_core
        b = dark * (1.0 - magma) + 0.03 * magma + 0.08 * hot_core
        albedo = np.stack((r, g, b), axis=-1)
        rough = 0.88 * (1.0 - magma) + 0.35 * magma
        normal = normal_from_height(height, 12.0)

    else:
        raise ValueError(f"Unknown terrain kind: {kind}")

    return {
        "Albedo": np.clip(albedo, 0.0, 1.0),
        "Normal": np.clip(normal, 0.0, 1.0),
        "Roughness": np.clip(rough, 0.0, 1.0),
    }


def save_image(name: str, pixels: np.ndarray, res: int, non_color: bool, filepath: str):
    img = bpy.data.images.new(name, width=res, height=res, alpha=False, float_buffer=False)
    img.colorspace_settings.name = "Non-Color" if non_color else "sRGB"
    rgb = np.repeat(pixels[:, :, None], 3, axis=2) if pixels.ndim == 2 else pixels
    if not non_color:
        rgb = linear_to_srgb(rgb)
    rgba = np.concatenate((rgb, np.ones((res, res, 1), dtype=np.float32)), axis=2).astype(np.float32)
    img.pixels.foreach_set(rgba.ravel())
    img.filepath_raw = filepath
    img.file_format = "PNG"
    img.save()
    return img


def make_preview_material(name: str, imgs: dict[str, bpy.types.Image], emissive_lava: bool = False):
    mat = bpy.data.materials.new(name)
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.inputs["Scale"].default_value = (2.0, 2.0, 1.0)
    nt.links.new(tex_coord.outputs["UV"], mapping.inputs["Vector"])

    n_alb = nt.nodes.new("ShaderNodeTexImage")
    n_alb.image = imgs["Albedo"]
    nt.links.new(mapping.outputs["Vector"], n_alb.inputs["Vector"])
    nt.links.new(n_alb.outputs["Color"], bsdf.inputs["Base Color"])

    if emissive_lava:
        nt.links.new(n_alb.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 0.6

    n_rgh = nt.nodes.new("ShaderNodeTexImage")
    n_rgh.image = imgs["Roughness"]
    nt.links.new(mapping.outputs["Vector"], n_rgh.inputs["Vector"])
    nt.links.new(n_rgh.outputs["Color"], bsdf.inputs["Roughness"])

    n_nrm = nt.nodes.new("ShaderNodeTexImage")
    n_nrm.image = imgs["Normal"]
    nt.links.new(mapping.outputs["Vector"], n_nrm.inputs["Vector"])
    n_map = nt.nodes.new("ShaderNodeNormalMap")
    n_map.inputs["Strength"].default_value = 1.0
    nt.links.new(n_nrm.outputs["Color"], n_map.inputs["Color"])
    nt.links.new(n_map.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def main():
    args = parse_args()
    res = args.res
    bpy.ops.wm.read_factory_settings(use_empty=True)

    kinds = ("Grass", "LeafyGrass", "Ground", "Rock", "Basalt", "Mud", "CrackedLava")
    mats = {}
    summary = {}

    for kind in kinds:
        maps = build_material_maps(kind, res)
        imgs = {}
        for map_kind in ("Albedo", "Normal", "Roughness"):
            fname = f"JakartaTerrain_{kind}_{map_kind}.png"
            fpath = os.path.join(TEX_DIR, fname)
            imgs[map_kind] = save_image(
                f"{kind}_{map_kind}",
                maps[map_kind],
                res,
                non_color=(map_kind != "Albedo"),
                filepath=fpath,
            )
            summary[fname] = os.path.getsize(fpath)
        mats[kind] = make_preview_material(f"Mat_{kind}", imgs, emissive_lava=(kind == "CrackedLava"))

    # Render EEVEE material swatch grid (4 top + 3 bottom)
    scene = bpy.context.scene
    engines = {e.identifier for e in scene.render.bl_rna.properties["engine"].enum_items}
    scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in engines else "BLENDER_EEVEE"
    scene.render.resolution_x = 1600
    scene.render.resolution_y = 900
    scene.render.image_settings.file_format = "PNG"

    world = bpy.data.worlds.new("TerrainPBRWorld")
    scene.world = world
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.075, 0.088, 0.105, 1.0)
    bg.inputs["Strength"].default_value = 1.2

    for sname, rot_deg, energy, color in (
        ("KeySun", (48, -32, 30), 4.2, (1.0, 0.96, 0.90)),
        ("FillSun", (60, 28, -140), 2.2, (0.76, 0.88, 1.0)),
    ):
        ld = bpy.data.lights.new(sname, type="SUN")
        ld.energy = energy
        ld.color = color
        lo = bpy.data.objects.new(sname, ld)
        scene.collection.children[0].objects.link(lo) if scene.collection.children else scene.collection.objects.link(lo)
        lo.rotation_euler = tuple(math.radians(a) for a in rot_deg)

    positions = [
        (-4.5, 1.6, 0.0),
        (-1.5, 1.6, 0.0),
        (1.5, 1.6, 0.0),
        (4.5, 1.6, 0.0),
        (-3.0, -1.6, 0.0),
        (0.0, -1.6, 0.0),
        (3.0, -1.6, 0.0),
    ]
    for kind, pos in zip(kinds, positions):
        bpy.ops.mesh.primitive_plane_add(size=2.4, location=pos)
        obj = bpy.context.active_object
        obj.name = f"Swatch_{kind}"
        obj.data.materials.append(mats[kind])

    cam_d = bpy.data.cameras.new("TerrainCam")
    cam_d.lens = 35.0
    cam = bpy.data.objects.new("TerrainCam", cam_d)
    scene.collection.objects.link(cam)
    cam.location = Vector((0.0, -5.2, 8.8))
    cam.rotation_euler = (Vector((0.0, 0.0, 0.0)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam

    preview_path = os.path.join(HERE, "preview_terrain_pbr.png")
    scene.render.filepath = preview_path
    bpy.ops.render.render(write_still=True)

    with open(os.path.join(HERE, "terrain_pbr_metrics.json"), "w", encoding="utf-8") as fh:
        json.dump(summary, fh, indent=2)
    print(f"TERRAIN_PBR_DONE | 21 PNGs + preview_terrain_pbr.png rendered.")


if __name__ == "__main__":
    main()
